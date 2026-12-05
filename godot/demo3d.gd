extends Node3D

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const MANAGER_PATH := "res://addons/pixelfx3d/manager_3d.gd"
const LIB_PATH := "res://addons/pixelfx3d/core/library_3d.gd"
const MESHES_PATH := "res://addons/pixelfx3d/core/meshes_3d.gd"

const ERDTREE_ANG := -1.48
const ERDTREE_DIST := 105.0

var _manager = null
var _lib = null
var _ids: Array[String] = []
var _categories: Array[String] = []
var _cur_idx: int = 0
var _cur_handle: int = -1
var _stress_mode: bool = false
var _stress_slots: Array[Dictionary] = []
var _brazier_lights: Array[Dictionary] = []

var _cam: Camera3D
var _cam_yaw: float = 0.42
var _cam_pitch: float = 0.28
var _cam_dist: float = 7.4
var _cam_target: Vector3 = Vector3(1.1, 1.15, 0.0)
var _dragging: bool = false
var _panning: bool = false

var _hud_layer: CanvasLayer
var _hud_panel: PanelContainer
var _hud_title: Label
var _hud_meta: Label
var _hud_stats: Label
var _hud_controls: Label
var _hud_controls_bar: PanelContainer

var _fps_smooth: float = 60.0
var _frame_ms_smooth: float = 16.6
var _sim_ms_smooth: float = 0.0
var _replay_timer: float = 0.0
var _cur_duration: float = 1.0
var _cur_loop: bool = false
var _shake_phase: float = 0.0
var _env_time: float = 0.0

var _capture_mode: bool = false
var _capture_dir: String = ""
var _capture_fx: Array[String] = []
var _capture_stress: bool = false
var _capture_no_hud: bool = false


func _ready() -> void:
	_parse_cli_args()
	_build_environment()
	_build_arena()
	_build_dummies()
	_build_camera()
	_build_manager()
	_build_hud()
	_load_library()

	if _capture_mode:
		_run_capture_sequence()
	else:
		if not _ids.is_empty():
			_play_index(0)


func _parse_cli_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a := args[i]
		if a == "--capture" and i + 1 < args.size():
			_capture_mode = true
			_capture_dir = args[i + 1]
			i += 2
			continue
		elif a == "--fx" and i + 1 < args.size():
			for part in args[i + 1].split(",", false):
				var trimmed := part.strip_edges()
				if not trimmed.is_empty():
					_capture_fx.append(trimmed)
			i += 2
			continue
		elif a == "--stress":
			_capture_stress = true
			i += 1
			continue
		elif a == "--no-hud":
			_capture_no_hud = true
			i += 1
			continue
		i += 1


func _make_twilight_sky_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type sky;

float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.73));
	p += dot(p, p + 34.57);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.04 + vec2(1.7, 3.1);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float ey = dir.y;

	// Deep obsidian-indigo zenith (#05060D) -> moody burnished twilight amber-ash horizon (#261912)
	// Tight vertical ramp so hero-shot sky band (ey = 0.05..0.20) shows rich indigo twilight above amber horizon!
	vec3 zenith_col = vec3(0.004, 0.006, 0.020);
	vec3 mid_col = vec3(0.014, 0.017, 0.042);
	vec3 horizon_col = vec3(0.068, 0.036, 0.022);
	vec3 ground_col = vec3(0.007, 0.006, 0.011);

	float h_band = pow(max(0.0, 1.0 - clamp(ey * 2.2, 0.0, 1.0)), 3.2);
	float z_band = smoothstep(0.03, 0.24, ey);
	vec3 col = mix(mid_col, zenith_col, z_band);
	col = mix(col, horizon_col, h_band);

	if (ey < 0.0) {
		float g_fade = smoothstep(0.0, -0.16, ey);
		col = mix(horizon_col * 0.65, ground_col, g_fade);
	}

	// Focused moody golden atmospheric glow behind the distant Erdtree (ang ~ -1.48)
	vec3 erdtree_dir = normalize(vec3(0.090, 0.095, -0.991));
	float erd_dot = max(0.0, dot(dir, erdtree_dir));
	float erd_wide = pow(erd_dot, 8.0) * smoothstep(-0.06, 0.16, ey);
	float erd_core = pow(erd_dot, 28.0) * smoothstep(-0.02, 0.14, ey);
	float erd_band = pow(max(0.0, dot(normalize(vec2(dir.x, dir.z) + vec2(1e-5, 0.0)), normalize(vec2(0.090, -0.991)))), 4.0);
	col += vec3(0.13, 0.068, 0.020) * erd_wide * 0.65;
	col += vec3(0.42, 0.24, 0.060) * erd_core * 0.58;
	col += vec3(0.095, 0.048, 0.018) * erd_band * pow(max(0.0, 1.0 - abs(ey) * 5.2), 2.5) * 0.45;

	// Layered drifting procedural storm clouds lit from underneath by Erdtree gold
	float cloud_alpha = 0.0;
	if (ey > 0.004) {
		vec2 dome_uv = dir.xz / (ey + 0.16);
		float horizon_mask = smoothstep(0.004, 0.050, ey) * smoothstep(0.80, 0.18, ey);

		vec2 uv1 = dome_uv * 0.46 + vec2(TIME * 0.007, -TIME * 0.004);
		float warp1 = fbm(uv1 * 0.85 + vec2(2.1, -1.4));
		float c1 = fbm(uv1 + vec2(warp1 * 0.95, -warp1 * 0.65));

		vec2 uv2 = dome_uv * 1.02 + vec2(-TIME * 0.011, TIME * 0.006);
		float c2 = fbm(uv2 + vec2(c1 * 0.70, 1.3));

		float density1 = smoothstep(0.40, 0.74, c1);
		float density2 = smoothstep(0.46, 0.80, c2) * 0.65;
		float clouds = clamp(density1 + density2 * (1.0 - density1 * 0.45), 0.0, 1.0) * horizon_mask;
		cloud_alpha = clouds;

		// Dramatic burnished gold under-lighting on storm cloud undersides facing Erdtree
		vec2 to_erd = normalize(erdtree_dir.xz) * 0.24;
		float c_lit = fbm(uv1 + to_erd + vec2(warp1 * 0.95, -warp1 * 0.65));
		float under_rim = clamp((c1 - c_lit) * 2.8 + 0.26, 0.0, 1.0);
		float erd_facing = 0.18 + 0.82 * pow(max(0.0, dot(dir, erdtree_dir)), 2.4);

		vec3 cloud_dark = vec3(0.010, 0.013, 0.028);
		vec3 cloud_mid = vec3(0.030, 0.030, 0.052);
		vec3 cloud_gold = vec3(0.42, 0.22, 0.068);

		vec3 cloud_col = mix(cloud_dark, cloud_mid, density2);
		float gold_kiss = under_rim * erd_facing * (0.24 + 0.76 * (1.0 - smoothstep(0.04, 0.26, ey)));
		cloud_col = mix(cloud_col, cloud_gold, clamp(gold_kiss * 0.56, 0.0, 0.72));

		col = mix(col, cloud_col, clouds * 0.88);
	}

	// Faint scattered starfield high above (skipped in cubemap IBL pass for clean reflections)
	if (!AT_CUBEMAP_PASS && ey > 0.05) {
		vec2 sky_proj = dir.xz / (ey + 0.28);
		vec2 cell_uv = sky_proj * 98.0;
		vec2 cid = floor(cell_uv);
		vec2 cf = fract(cell_uv) - 0.5;
		float rnd = hash21(cid);
		if (rnd > 0.942) {
			vec2 jitter = vec2(hash21(cid + 17.3) - 0.5, hash21(cid + 43.1) - 0.5) * 0.56;
			float d = length(cf - jitter);
			float star = smoothstep(0.11, 0.015, d);
			float twinkle = 0.74 + 0.26 * sin(TIME * (1.4 + fract(rnd * 37.0) * 2.4) + rnd * 90.0);
			float alt_fade = smoothstep(0.05, 0.16, ey);
			vec3 star_tint = mix(vec3(0.76, 0.84, 1.0), vec3(1.0, 0.88, 0.68), fract(rnd * 113.0));
			col += star_tint * star * twinkle * alt_fade * (1.0 - cloud_alpha * 0.85) * 0.95;
		}
	}

	// Pale tarnished crescent moon perched cleanly in open indigo twilight sky between HUD & Erdtree
	vec3 moon_dir = normalize(vec3(-0.215, 0.095, -0.972));
	float m_dot = dot(dir, moon_dir);
	if (m_dot > 0.84) {
		vec3 m_right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
		vec3 m_up = normalize(cross(moon_dir, m_right));
		vec3 delta = dir - moon_dir * m_dot;
		vec2 mp = vec2(dot(delta, m_right), dot(delta, m_up));
		float md = length(mp);

		// Soft pale moonlit halo
		float halo = exp(-md * 18.0) * 0.22 + exp(-md * 5.8) * 0.05;
		col += vec3(0.42, 0.52, 0.72) * halo * (1.0 - cloud_alpha * 0.50);

		if (!AT_CUBEMAP_PASS) {
			float r_moon = 0.025;
			float disc = smoothstep(r_moon, r_moon - 0.0018, md);
			if (disc > 0.001) {
				float shadow_d = length(mp - vec2(0.0112, 0.0068));
				float crescent = disc * smoothstep(r_moon * 0.84, r_moon * 0.96, shadow_d);
				float maria = vnoise(mp * 110.0 + vec2(3.2, -1.7));
				vec3 moon_col = mix(vec3(0.78, 0.76, 0.70), vec3(1.00, 0.96, 0.86), maria * 0.48 + 0.52);
				vec3 dark_limb = vec3(0.020, 0.026, 0.048);
				float vis = 1.0 - cloud_alpha * 0.45;
				col = mix(col, dark_limb, disc * 0.55 * vis);
				col += moon_col * crescent * 1.35 * vis;
			}
		}
	}

	COLOR = max(col, vec3(0.0));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	sky.sky_material = _make_twilight_sky_material()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.62
	env.ambient_light_color = Color(0.14, 0.13, 0.15)
	env.ambient_light_energy = 0.36

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 8.5

	env.glow_enabled = true
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.18
	env.glow_hdr_scale = 2.0
	env.glow_intensity = 0.52
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.45)
	env.set_glow_level(2, 0.75)
	env.set_glow_level(3, 0.52)
	env.set_glow_level(4, 0.26)

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.085, 0.062, 0.058)
	env.fog_light_energy = 0.40
	env.fog_sun_scatter = 0.05
	env.fog_density = 0.0095
	env.fog_aerial_perspective = 0.65

	we.environment = env
	add_child(we)

	# Low-angle golden Erdtree rim DirectionalLight3D (angled cleanly so it rims knights without blinding floor glare)
	var rim := DirectionalLight3D.new()
	rim.name = "ErdtreeRimLight"
	rim.light_color = Color(1.0, 0.78, 0.45)
	rim.light_energy = 0.76
	rim.shadow_enabled = true
	rim.shadow_blur = 2.4
	rim.shadow_bias = 0.04
	rim.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	rim.directional_shadow_max_distance = 72.0
	var rim_ang := ERDTREE_ANG + 0.34
	var rim_dir := Vector3(-cos(rim_ang), -0.44, -sin(rim_ang)).normalized()
	rim.basis = Basis.looking_at(rim_dir, Vector3.UP)
	add_child(rim)

	# Cool moonlit indigo fill DirectionalLight3D modeling dark armor shadow planes
	var fill := DirectionalLight3D.new()
	fill.name = "MoonIndigoFillLight"
	fill.light_color = Color(0.44, 0.56, 0.86)
	fill.light_energy = 0.38
	fill.shadow_enabled = false
	var fill_dir := Vector3(0.56, -0.58, 0.59).normalized()
	fill.basis = Basis.looking_at(fill_dir, Vector3.UP)
	add_child(fill)


func _make_arena_floor_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

float inlay_pattern(vec2 p, float r, float ang) {
	// Outer sanctuary double ring (r = 15.0 & 14.62)
	float outer1 = smoothstep(0.095, 0.015, abs(r - 15.0));
	float outer2 = smoothstep(0.060, 0.010, abs(r - 14.62));

	// Dueling circle double ring (r = 5.50 & 5.16)
	float duel1 = smoothstep(0.085, 0.014, abs(r - 5.50));
	float duel2 = smoothstep(0.055, 0.010, abs(r - 5.16));

	// Inner sanctum ring (r = 2.45)
	float inner1 = smoothstep(0.055, 0.010, abs(r - 2.45));

	// Engraved compass serifs along dueling band (24 ticks) & outer band (36 ticks)
	float tick_a24 = abs(fract((ang + 3.14159265) / 6.2831853 * 24.0 + 0.5) - 0.5);
	float duel_ticks = smoothstep(0.06, 0.012, tick_a24) * smoothstep(0.18, 0.04, abs(r - 5.33));

	float tick_a36 = abs(fract((ang + 3.14159265) / 6.2831853 * 36.0 + 0.5) - 0.5);
	float outer_ticks = smoothstep(0.05, 0.010, tick_a36) * smoothstep(0.20, 0.04, abs(r - 14.81));

	// 8 radial masonry sanctuary ribs between dueling circle and outer sanctuary ring
	float rib_a = abs(fract((ang + 3.14159265) / 6.2831853 * 8.0 + 0.5) - 0.5) * max(r, 1.0) * 0.7854;
	float radial_ribs = smoothstep(0.052, 0.012, rib_a) * smoothstep(5.45, 5.75, r) * smoothstep(14.70, 14.40, r);

	// Subtle geometric Great Rune interlocking arcs inside the dueling circle (r <= 5.15)
	float inside_duel = smoothstep(5.20, 5.05, r);
	float gr1 = smoothstep(0.052, 0.010, abs(length(p - vec2(0.0, -1.05)) - 2.35));
	float gr2 = smoothstep(0.052, 0.010, abs(length(p - vec2(-0.92, 0.78)) - 2.25));
	float gr3 = smoothstep(0.052, 0.010, abs(length(p - vec2(0.92, 0.78)) - 2.25));
	// Lower basin arc & vertical Rune spine bar
	float gr_arc = smoothstep(0.050, 0.010, abs(length(p - vec2(0.0, 2.35)) - 2.95)) * smoothstep(0.4, 2.2, p.y);
	float gr_spine = smoothstep(0.048, 0.010, abs(p.x)) * smoothstep(4.65, 4.35, abs(p.y));
	float great_rune = max(max(gr1, max(gr2, gr3)), max(gr_arc, gr_spine)) * inside_duel * 0.82;

	float gold = max(max(outer1, outer2), max(duel1, duel2));
	gold = max(gold, max(inner1, max(duel_ticks, outer_ticks)));
	gold = max(gold, max(radial_ribs * 0.78, great_rune));
	return clamp(gold, 0.0, 1.0);
}

float floor_height(vec2 p, out float out_mortar, out float out_stone_h, out float out_crack, out float out_gold) {
	float r = length(p);
	float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;

	float ring_id = floor(r / 1.85);
	float ring_f = fract(r / 1.85);
	float segs = max(8.0, floor(6.28318 * max(1.0, ring_id) * 0.72));
	float seg_ang = (ang + 3.14159265) / 6.2831853 * segs + ring_id * 0.37;
	float seg_id = floor(seg_ang);
	float seg_f = fract(seg_ang);

	out_stone_h = hash21(vec2(ring_id, seg_id));

	// Chiseled beveled flagstone joints
	float seam_r = smoothstep(0.0, 0.048, ring_f) * smoothstep(0.0, 0.048, 1.0 - ring_f);
	float seam_a = smoothstep(0.0, 0.042, seg_f) * smoothstep(0.0, 0.042, 1.0 - seg_f);
	out_mortar = seam_r * seam_a;

	// Subtle weathered stone pitting & fine angular micro-fissures (no embossed contour loops)
	float micro_pit = vnoise(p * 3.4) * 0.55 + vnoise(p * 8.2) * 0.45;
	float fissure_n = abs(vnoise(p * 2.9 + vec2(vnoise(p * 6.5) * 0.8, -vnoise(p * 6.5 + 3.1) * 0.8)) * 2.0 - 1.0);
	out_crack = (1.0 - smoothstep(0.006, 0.026, fissure_n)) * smoothstep(0.55, 0.85, vnoise(p * 0.42 + vec2(5.1, 1.9))) * out_mortar;

	// Chisel micro-grain
	float grain = micro_pit * 0.65 + vnoise(p * 14.5) * 0.35;

	// Gold inlay sits flush with subtle chiseled edge
	out_gold = inlay_pattern(p, r, ang);

	float h = out_mortar * (0.58 + 0.16 * out_stone_h)
		+ (grain - 0.5) * 0.11 * out_mortar
		- out_crack * 0.025
		+ out_gold * 0.045;
	return h;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);

	float mortar = 1.0;
	float stone_h = 0.5;
	float crack = 0.0;
	float gold_raw = 0.0;
	float h0 = floor_height(p, mortar, stone_h, crack, gold_raw);

	// Analytical finite-difference normal mapping across flagstones, seams, cracks & chisel grain
	float eps = 0.018;
	float d1; float d2; float d3; float d4;
	float hx = floor_height(p + vec2(eps, 0.0), d1, d2, d3, d4);
	float hz = floor_height(p + vec2(0.0, eps), d1, d2, d3, d4);
	vec2 grad = vec2(hx - h0, hz - h0) / eps;

	float n_fine = fbm(p * 0.55);
	float n_micro = fbm(p * 2.9);

	// Damp weathered puddle basins (localized pockets that reflect VFX & Erdtree cleanly without glare blowout)
	float basin_n = fbm(p * 0.22 + vec2(-2.7, 3.9));
	float puddle_raw = smoothstep(0.57, 0.70, basin_n - stone_h * 0.08);
	float puddle_ring_bias = smoothstep(1.2, 2.8, r) * smoothstep(29.0, 22.0, r);
	float puddle = clamp(puddle_raw * puddle_ring_bias * (1.0 - gold_raw * 0.70), 0.0, 1.0);

	// Drifted volcanic ash piles & outer mossy seams
	float ash_n = fbm(p * 0.19 + vec2(4.1, 2.7));
	float ash_mask = smoothstep(0.50, 0.82, ash_n) * (1.0 - puddle * 0.92);
	float moss_n = fbm(p * 0.26 + vec2(-7.3, 5.2));
	float moss_seam = mix(1.0, 0.30, mortar);
	float moss_mask = smoothstep(0.46, 0.80, moss_n) * smoothstep(5.8, 17.5, r) * moss_seam * (1.0 - puddle * 0.8);

	// Weathered dark basalt stone albedo
	vec3 basalt_dark = vec3(0.044, 0.044, 0.052);
	vec3 basalt_light = vec3(0.098, 0.092, 0.088);
	vec3 col = mix(basalt_dark, basalt_light, stone_h * 0.56 + n_fine * 0.44);
	vec3 ash_col = vec3(0.155, 0.140, 0.124);
	vec3 moss_col = vec3(0.044, 0.074, 0.046);

	col = mix(col, ash_col, ash_mask * 0.38);
	col = mix(col, moss_col, moss_mask * 0.42);
	col *= mix(0.38, 1.0, mortar);
	col *= mix(1.0, 0.58, clamp(crack, 0.0, 1.0));
	col *= 0.86 + 0.28 * n_micro;

	// Tarnished-gold Elden Ring sanctuary medallion inlay
	float patina = 0.48 + 0.52 * n_micro;
	float gold_inlay = gold_raw * patina * (1.0 - ash_mask * 0.40);
	vec3 gold_col = mix(vec3(0.38, 0.27, 0.10), vec3(0.72, 0.53, 0.21), n_micro);
	col = mix(col, gold_col, clamp(gold_inlay * 0.82, 0.0, 0.88));

	// Wet basalt darkening inside puddles
	col *= mix(1.0, 0.52, puddle);

	// Outer arena cliff drop vignette
	float edge_fade = smoothstep(32.0, 28.5, r);
	col *= mix(0.45, 1.0, edge_fade);

	// Flatten normal inside standing rainwater puddles; crisp chiseled relief on dry basalt
	float top_mask = smoothstep(0.60, 0.95, world_norm.y);
	vec2 eff_grad = mix(grad * 0.085, vec2(0.0), puddle * 0.90);
	vec3 n_top = normalize(vec3(-eff_grad.x, 1.0, -eff_grad.y));
	vec3 n_world = normalize(mix(world_norm, n_top, top_mask));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	float dry_rough = clamp(0.56 + (1.0 - mortar) * 0.30 + ash_mask * 0.22 + crack * 0.14 - n_micro * 0.12 - gold_inlay * 0.24, 0.30, 0.95);
	float wet_rough = mix(0.18, 0.12, puddle);

	ALBEDO = col;
	METALLIC = mix(mix(0.05, 0.76, gold_inlay), 0.10, puddle * 0.65);
	ROUGHNESS = mix(dry_rough, wet_rough, puddle);
	SPECULAR = mix(0.46, 0.80, puddle);
	EMISSION = gold_col * gold_inlay * 0.14;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_gothic_stone_material(base_tint: Color, moss_strength := 0.35) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

uniform vec3 base_tint = vec3(0.11, 0.10, 0.095);
uniform float moss_strength = 0.35;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.09;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 tri_uv = abs(world_norm.y) > 0.7 ? world_pos.xz : vec2(world_pos.x + world_pos.z, world_pos.y);
	float course = smoothstep(0.0, 0.06, fract(world_pos.y * 1.15)) * smoothstep(0.0, 0.06, 1.0 - fract(world_pos.y * 1.15));
	float n1 = fbm(tri_uv * 0.85);
	float n2 = vnoise(tri_uv * 4.2);

	vec3 stone = base_tint * (0.72 + 0.56 * n1) * (0.88 + 0.24 * n2);
	stone *= mix(0.68, 1.0, course);

	// Drifted volcanic ash on upward-facing carved ledges
	float ash_top = smoothstep(0.55, 0.92, world_norm.y) * smoothstep(0.35, 0.78, n1);
	stone = mix(stone, vec3(0.17, 0.155, 0.138), ash_top * 0.45);

	// Moss creeping near column bases
	float moss = smoothstep(1.8, 0.15, world_pos.y) * smoothstep(0.40, 0.78, n1) * moss_strength;
	stone = mix(stone, vec3(0.045, 0.072, 0.045), moss);

	ALBEDO = stone;
	METALLIC = 0.06;
	ROUGHNESS = clamp(0.84 - n2 * 0.14 + ash_top * 0.10, 0.58, 0.96);
	SPECULAR = 0.42;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_tint", Vector3(base_tint.r, base_tint.g, base_tint.b))
	mat.set_shader_parameter("moss_strength", moss_strength)
	return mat


func _make_erdtree_trunk_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 29.7);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Vertical spiral bark striations & luminous golden sap veins
	vec2 bark_uv = vec2(UV.x * 16.0 + UV.y * 1.8, UV.y * 4.5);
	float stria = vnoise(bark_uv * vec2(1.0, 0.55)) * 0.65 + vnoise(bark_uv * vec2(2.6, 1.2)) * 0.35;
	float sap_vein = smoothstep(0.62, 0.88, stria);

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.2);

	// Gentle living golden pulse
	float pulse = 0.90 + 0.10 * sin(TIME * 0.95 + world_pos.y * 0.22);

	// Soft mist blend at the roots so it rises organically from the misty twilight chasm
	float root_mist = smoothstep(-4.8, 3.6, world_pos.y);

	vec3 wood_col = mix(vec3(0.18, 0.095, 0.022), vec3(0.46, 0.26, 0.060), stria);
	vec3 mist_col = vec3(0.065, 0.042, 0.034);
	vec3 glow_col = mix(vec3(0.95, 0.54, 0.10), vec3(1.45, 1.02, 0.34), sap_vein * 0.65 + fresnel * 0.55);

	ALBEDO = mix(mist_col, wood_col, root_mist);
	ROUGHNESS = 0.70;
	METALLIC = 0.12;
	float emit_str = (0.55 + 0.58 * sap_vein + 0.95 * fresnel) * pulse * smoothstep(-3.8, 2.8, world_pos.y);
	EMISSION = glow_col * emit_str;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_erdtree_canopy_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 31.7);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Dense drooping golden-leaf canopy boughs + fine dappled leaf clusters (never hollow rings)
	vec2 frond_uv = vec2((world_pos.x + world_pos.z * 0.6) * 0.55, world_pos.y * 0.24 - TIME * 0.022);
	float foliage = fbm(frond_uv * 1.65);
	float leaf_fine = vnoise(frond_uv * 5.8 + vec2(1.7, TIME * 0.06));

	float edge_soft = smoothstep(0.04, 0.42, ndv);
	float rim_glow = pow(max(0.0, 1.0 - ndv), 2.1);
	float pulse = 0.93 + 0.07 * sin(TIME * 0.85 + world_pos.x * 0.12 + world_pos.y * 0.15);

	vec3 amber_deep = vec3(0.58, 0.28, 0.045);
	vec3 gold_bright = vec3(1.25, 0.78, 0.19);
	vec3 crown_hot = vec3(1.58, 1.16, 0.44);

	float height_t = smoothstep(7.0, 20.5, world_pos.y);
	vec3 col = mix(amber_deep, gold_bright, clamp(foliage * 0.68 + height_t * 0.38, 0.0, 1.0));
	col = mix(col, crown_hot, clamp(rim_glow * 0.48 + smoothstep(0.60, 0.90, leaf_fine) * 0.42, 0.0, 1.0));

	float density = mix(0.68, 1.0, smoothstep(0.18, 0.65, foliage));
	float alpha = edge_soft * density * 0.86;
	ALBEDO = col * pulse;
	ALPHA = clamp(alpha, 0.0, 0.88);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_erdtree_aura_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float bell = pow(ndv, 2.35);
	float pulse = 0.90 + 0.10 * sin(TIME * 0.75 + world_pos.y * 0.10);
	vec3 aura_col = vec3(0.95, 0.62, 0.17);
	ALBEDO = aura_col * bell * pulse * 0.34;
	ALPHA = clamp(bell * 0.42, 0.0, 0.45);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_distant_crag_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 world_pos;
varying vec3 world_norm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 erd_dir = normalize(vec3(0.090, 0.22, -0.97));
	float rim = pow(max(0.0, dot(world_norm, erd_dir)), 2.2);
	float mist_h = smoothstep(-5.0, 14.0, world_pos.y);

	vec3 rock = vec3(0.040, 0.036, 0.044);
	vec3 mist = vec3(0.115, 0.078, 0.058);
	vec3 col = mix(mist, rock, mist_h);

	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.04;
	EMISSION = vec3(0.42, 0.24, 0.08) * rim * mist_h * 0.35;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_ember_coal_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.9);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = local_pos.xz * 7.5;
	float n1 = vnoise(p);
	float n2 = vnoise(p * 2.3 + vec2(TIME * 0.25, -TIME * 0.18));
	float crack = 1.0 - smoothstep(0.18, 0.56, n1);
	float breathe = 0.78 + 0.22 * sin(TIME * 3.4 + n1 * 6.28318);
	float radial = smoothstep(0.48, 0.06, length(local_pos.xz));

	vec3 char_col = vec3(0.04, 0.032, 0.030);
	vec3 ember_hot = mix(vec3(1.15, 0.32, 0.04), vec3(1.75, 0.92, 0.24), n2);
	float glow = clamp((crack * 0.85 + 0.22) * radial * breathe, 0.0, 1.0);

	ALBEDO = char_col;
	ROUGHNESS = 0.88;
	EMISSION = ember_hot * glow * 1.45;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_brazier_flame_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 33.1);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y;
	float x_c = (uv.x - 0.5) * 2.0;

	float sway = sin(TIME * 5.2 + y * 4.5) * 0.14 * y;
	float n1 = vnoise(vec2((uv.x + sway) * 3.8, y * 4.2 - TIME * 2.6));
	float n2 = vnoise(vec2((uv.x - sway * 0.5) * 7.2, y * 7.0 - TIME * 4.1));
	float turb = n1 * 0.65 + n2 * 0.35;

	float width = mix(0.82, 0.08, pow(max(0.0, y), 0.72));
	float shape = smoothstep(width, width * 0.12, abs(x_c + sway + (turb - 0.5) * 0.45 * y));
	float v_mask = smoothstep(0.0, 0.16, y) * smoothstep(1.0, 0.25, y);
	float flame = shape * v_mask * smoothstep(0.20, 0.78, turb + (1.0 - y) * 0.35);

	vec3 col = mix(vec3(1.10, 0.26, 0.03), vec3(1.55, 0.78, 0.18), smoothstep(0.25, 0.78, flame));
	col = mix(col, vec3(1.75, 1.25, 0.55), smoothstep(0.68, 0.96, flame * (1.0 - y * 0.6)));

	ALBEDO = col * flame * 0.95;
	ALPHA = clamp(flame * 0.85, 0.0, 0.90);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


# --- Procedural CW-Outward Architectural & Sculpted Mesh Helpers ---

func _build_array_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _append_curved_limb(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	pts: Array[Vector3],
	radii: Array[float],
	radial_segs: int,
	flute_count: int = 0,
	flute_amp: float = 0.0
) -> void:
	var n_pts := pts.size()
	if n_pts < 2 or radii.size() != n_pts:
		return

	var base_v := verts.size()
	var stride := radial_segs + 1

	var prev_t := (pts[1] - pts[0]).normalized()
	var ref_up := Vector3.RIGHT if absf(prev_t.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var cur_r := prev_t.cross(ref_up).normalized()
	var cur_f := cur_r.cross(prev_t).normalized()

	for k in n_pts:
		var t_vec: Vector3
		if k == 0:
			t_vec = (pts[1] - pts[0]).normalized()
		elif k == n_pts - 1:
			t_vec = (pts[k] - pts[k - 1]).normalized()
		else:
			t_vec = (pts[k + 1] - pts[k - 1]).normalized()
		if t_vec.length_squared() < 1e-6:
			t_vec = prev_t

		# Parallel transport frame to avoid twisting along curved limbs
		var axis := prev_t.cross(t_vec)
		var sin_a := axis.length()
		if sin_a > 1e-5:
			var cos_a := clampf(prev_t.dot(t_vec), -1.0, 1.0)
			var rot_b := Basis(axis / sin_a, atan2(sin_a, cos_a))
			cur_r = (rot_b * cur_r).normalized()
			cur_f = cur_r.cross(t_vec).normalized()
			cur_r = t_vec.cross(cur_f).normalized()
		prev_t = t_vec

		var v_coord := float(k) / float(n_pts - 1)
		var rad_base := radii[k]
		var center := pts[k]

		for j in range(radial_segs + 1):
			var u := float(j) / float(radial_segs)
			var theta := u * TAU
			var radial_dir := (cur_r * cos(theta) + cur_f * sin(theta)).normalized()
			var r_mod := 1.0
			if flute_count > 0 and flute_amp > 0.0:
				r_mod += flute_amp * cos(theta * float(flute_count) + v_coord * 2.2)
			var pos := center + radial_dir * (rad_base * r_mod)
			verts.append(pos)
			norms.append(radial_dir)
			uvs.append(Vector2(u, v_coord))

	# CW outward winding verified: (a, d, c) and (a, c, b)
	for k in range(n_pts - 1):
		var row0 := base_v + k * stride
		var row1 := base_v + (k + 1) * stride
		for j in range(radial_segs):
			var a := row0 + j
			var b := row1 + j
			var c := row1 + j + 1
			var d := row0 + j + 1
			indices.append(a); indices.append(d); indices.append(c)
			indices.append(a); indices.append(c); indices.append(b)


func _build_fluted_pillar_mesh(r_bot: float, r_top: float, height: float, broken: bool, seed_val: int) -> ArrayMesh:
	var segs := 36
	var rings := 10
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var break_dir := rng.randf_range(0.0, TAU)
	var break_tilt := rng.randf_range(0.22, 0.52) if broken else 0.0

	var stride := segs + 1
	for i in range(rings + 1):
		var vf := float(i) / float(rings)
		var base_r := lerpf(r_bot, r_top, vf)
		for j in range(segs + 1):
			var uf := float(j) / float(segs)
			var theta := uf * TAU
			# 12 carved concave Gothic flutes
			var flute := 1.0 - 0.075 * pow(maxf(0.0, sin(theta * 6.0)), 2.0)
			# Subtle carved mid-shaft banding collar
			var band := 0.0
			if absf(vf - 0.50) < 0.06:
				band = 0.055 * cos((vf - 0.50) / 0.06 * PI * 0.5)
			var rad := base_r * (flute + band)
			var y := vf * height
			if broken and i == rings:
				var jag := sin(theta - break_dir) * break_tilt + cos(theta * 3.0 + break_dir * 2.0) * 0.14
				y = maxf(height * 0.62, y + jag)
			var nx := cos(theta)
			var nz := sin(theta)
			verts.append(Vector3(nx * rad, y, nz * rad))
			norms.append(Vector3(nx, 0.0, nz))
			uvs.append(Vector2(uf, vf))

	for i in range(rings):
		var row0 := i * stride
		var row1 := (i + 1) * stride
		for j in range(segs):
			var a := row0 + j
			var b := row1 + j
			var c := row1 + j + 1
			var d := row0 + j + 1
			indices.append(a); indices.append(d); indices.append(c)
			indices.append(a); indices.append(c); indices.append(b)

	# Top cap closing the shattered or intact top face (CW outward looking from +Y)
	var top_center_y := height
	if broken:
		top_center_y = height - 0.12
	var center_idx := verts.size()
	verts.append(Vector3(0.0, top_center_y, 0.0))
	norms.append(Vector3.UP)
	uvs.append(Vector2(0.5, 0.5))

	var top_row_start := rings * stride
	for j in range(segs):
		var p0 := verts[top_row_start + j]
		var p1 := verts[top_row_start + j + 1]
		var vi0 := verts.size()
		verts.append(p0); norms.append(Vector3.UP); uvs.append(Vector2(0.0, 0.0))
		verts.append(p1); norms.append(Vector3.UP); uvs.append(Vector2(1.0, 0.0))
		# Viewed from +Y: theta increases from +X toward +Z (CW), so (center, p0, p1) is CW outward +Y
		indices.append(center_idx); indices.append(vi0); indices.append(vi0 + 1)

	return _build_array_mesh(verts, norms, uvs, indices)


func _build_arch_rib_mesh(span: float, rise: float, width: float, thickness: float, frac: float = 1.0) -> ArrayMesh:
	# Pointed Gothic stone arch rib springing from (0, 0, 0) toward (span, 0, 0)
	var steps := maxi(4, int(round(14.0 * clampf(frac, 0.25, 1.0))))
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	for i in range(steps + 1):
		var t := (float(i) / float(steps)) * clampf(frac, 0.25, 1.0)
		var x := t * span
		# Pointed Gothic arch profile (sharp apex at t = 0.5)
		var s := 1.0 - absf(t * 2.0 - 1.0)
		var y := rise * pow(maxf(0.0, s), 0.72)
		pts.append(Vector3(x, y, 0.0))
		var taper := 1.0 - 0.18 * (1.0 - absf(t * 2.0 - 1.0))
		radii.append(maxf(width, thickness) * 0.5 * taper)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	_append_curved_limb(verts, norms, uvs, indices, pts, radii, 6, 0, 0.0)
	return _build_array_mesh(verts, norms, uvs, indices)


func _build_crag_mesh(base_r: float, height: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# Compose 3 jagged volcanic rock spires into a rugged Farum Azula crag massif
	var spire_specs := [
		{"off": Vector3(0.0, 0.0, 0.0), "r": base_r, "h": height},
		{"off": Vector3(base_r * 0.72, -1.5, base_r * 0.22), "r": base_r * 0.68, "h": height * rng.randf_range(0.55, 0.78)},
		{"off": Vector3(-base_r * 0.65, -2.0, -base_r * 0.28), "r": base_r * 0.60, "h": height * rng.randf_range(0.42, 0.68)},
	]

	for sp in spire_specs:
		var off: Vector3 = sp["off"]
		var sr: float = float(sp["r"])
		var sh: float = float(sp["h"])
		var pts: Array[Vector3] = [
			off + Vector3(0.0, 0.0, 0.0),
			off + Vector3(rng.randf_range(-0.8, 0.8), sh * 0.38, rng.randf_range(-0.8, 0.8)),
			off + Vector3(rng.randf_range(-1.4, 1.4), sh * 0.76, rng.randf_range(-1.4, 1.4)),
			off + Vector3(rng.randf_range(-1.8, 1.8), sh, rng.randf_range(-1.8, 1.8)),
		]
		var rads: Array[float] = [sr, sr * 0.68, sr * 0.34, sr * 0.04]
		_append_curved_limb(verts, norms, uvs, indices, pts, rads, 7, 5, 0.22)

	return _build_array_mesh(verts, norms, uvs, indices)


func _build_erdtree(arena: Node3D) -> void:
	var erd_root := Node3D.new()
	erd_root.name = "DistantErdtree"
	erd_root.position = Vector3(cos(ERDTREE_ANG) * ERDTREE_DIST, -4.5, sin(ERDTREE_ANG) * ERDTREE_DIST)
	# Orient gracefully so wide sweeping boughs frame the arena camera
	erd_root.rotation.y = -ERDTREE_ANG + PI * 0.5
	arena.add_child(erd_root)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# 1. Monumental twisted golden trunk (proportioned so entire trunk + boughs + crown sit in hero frame!)
	var trunk_pts: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.45, 3.6, 0.20),
		Vector3(-0.30, 7.6, -0.15),
		Vector3(0.18, 11.4, 0.12),
		Vector3(-0.10, 14.8, 0.0),
		Vector3(0.08, 17.8, -0.08),
	]
	var trunk_rad: Array[float] = [4.4, 2.8, 2.15, 1.65, 1.10, 0.48]
	_append_curved_limb(verts, norms, uvs, indices, trunk_pts, trunk_rad, 16, 7, 0.10)

	# 2. 5 Flared buttress roots sweeping down into the valley mist
	for r_idx in 5:
		var ra := float(r_idx) / 5.0 * TAU + 0.35
		var ca := cos(ra)
		var sa := sin(ra)
		var root_pts: Array[Vector3] = [
			Vector3(ca * 1.5, 5.2, sa * 1.5),
			Vector3(ca * 3.5, 2.4, sa * 3.5),
			Vector3(ca * 6.0, 0.2, sa * 6.0),
			Vector3(ca * 8.2, -1.8, sa * 8.2),
		]
		var root_rad: Array[float] = [1.45, 1.12, 0.78, 0.40]
		_append_curved_limb(verts, norms, uvs, indices, root_pts, root_rad, 8, 4, 0.08)

	# 3. 8 Sweeping primary diverging boughs forming the iconic broad Erdtree crown
	var bough_defs := [
		{"a": 0.08, "y0": 10.2, "reach": 14.2, "top": 18.8, "r0": 1.25},
		{"a": 3.06, "y0": 10.4, "reach": 14.6, "top": 19.2, "r0": 1.28},
		{"a": 0.72, "y0": 11.8, "reach": 11.8, "top": 21.2, "r0": 1.08},
		{"a": 2.42, "y0": 12.0, "reach": 12.0, "top": 21.5, "r0": 1.10},
		{"a": -0.68, "y0": 11.2, "reach": 11.4, "top": 20.4, "r0": 1.02},
		{"a": -2.46, "y0": 11.4, "reach": 11.6, "top": 20.8, "r0": 1.05},
		{"a": 1.48, "y0": 13.0, "reach": 8.6, "top": 22.8, "r0": 0.88},
		{"a": -1.58, "y0": 12.8, "reach": 8.8, "top": 22.4, "r0": 0.88},
	]
	for bd in bough_defs:
		var a: float = float(bd["a"])
		var y0: float = float(bd["y0"])
		var reach: float = float(bd["reach"])
		var top: float = float(bd["top"])
		var r0: float = float(bd["r0"])
		var dir2 := Vector3(cos(a), 0.0, sin(a))
		var side2 := Vector3(-sin(a), 0.0, cos(a))

		var b_pts: Array[Vector3] = [
			Vector3(0.0, y0, 0.0) + dir2 * 0.7,
			dir2 * (reach * 0.34) + side2 * 0.65 + Vector3(0.0, lerpf(y0, top, 0.34), 0.0),
			dir2 * (reach * 0.72) - side2 * 0.35 + Vector3(0.0, lerpf(y0, top, 0.72), 0.0),
			dir2 * reach + Vector3(0.0, top, 0.0),
		]
		var b_rad: Array[float] = [r0, r0 * 0.72, r0 * 0.44, r0 * 0.16]
		_append_curved_limb(verts, norms, uvs, indices, b_pts, b_rad, 9, 4, 0.06)

		# Forked secondary upper branchlet
		var fork_start := b_pts[1]
		var fork_dir := (dir2 * 0.75 + side2 * 0.55).normalized()
		var f_pts: Array[Vector3] = [
			fork_start,
			fork_start + fork_dir * (reach * 0.30) + Vector3(0.0, 2.8, 0.0),
			fork_start + fork_dir * (reach * 0.54) + Vector3(0.0, 5.2, 0.0),
		]
		var f_rad: Array[float] = [r0 * 0.50, r0 * 0.28, r0 * 0.10]
		_append_curved_limb(verts, norms, uvs, indices, f_pts, f_rad, 6, 0, 0.0)

	var trunk_mi := MeshInstance3D.new()
	trunk_mi.name = "ErdtreeTrunkAndBoughs"
	trunk_mi.mesh = _build_array_mesh(verts, norms, uvs, indices)
	trunk_mi.material_override = _make_erdtree_trunk_material()
	trunk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	erd_root.add_child(trunk_mi)

	# 4. Layered translucent golden-amber volumetric canopy fronds nestled along boughs (regal Erdtree dome)
	var canopy_mat := _make_erdtree_canopy_material()
	var canopy_clusters := [
		# Sweeping lower weeping fronds
		{"pos": Vector3(-11.4, 16.4, 0.6), "scale": Vector3(6.8, 4.4, 5.8)},
		{"pos": Vector3(11.2, 16.6, -0.5), "scale": Vector3(6.8, 4.5, 5.8)},
		{"pos": Vector3(-8.2, 18.6, 4.2), "scale": Vector3(6.8, 4.8, 6.0)},
		{"pos": Vector3(8.2, 18.8, 3.8), "scale": Vector3(6.8, 4.8, 5.8)},
		{"pos": Vector3(-8.0, 18.4, -4.4), "scale": Vector3(6.6, 4.6, 5.8)},
		{"pos": Vector3(8.2, 18.6, -4.2), "scale": Vector3(6.6, 4.8, 5.8)},
		# Broad radiant mid-crown
		{"pos": Vector3(-4.6, 20.4, 1.2), "scale": Vector3(7.6, 5.2, 6.8)},
		{"pos": Vector3(4.8, 20.6, -1.0), "scale": Vector3(7.6, 5.2, 6.8)},
		{"pos": Vector3(0.0, 19.6, 5.4), "scale": Vector3(7.2, 4.8, 6.2)},
		{"pos": Vector3(0.0, 19.4, -5.4), "scale": Vector3(7.2, 4.8, 6.2)},
		# Majestic glowing apex crown
		{"pos": Vector3(0.0, 22.8, 0.0), "scale": Vector3(8.8, 5.4, 7.6)},
		{"pos": Vector3(-3.4, 22.2, -1.5), "scale": Vector3(6.4, 4.4, 5.6)},
		{"pos": Vector3(3.4, 22.4, 1.5), "scale": Vector3(6.4, 4.4, 5.6)},
	]
	var sp_mesh := SphereMesh.new()
	sp_mesh.radius = 1.0
	sp_mesh.height = 2.0
	sp_mesh.radial_segments = 20
	sp_mesh.rings = 12

	for idx in canopy_clusters.size():
		var cc: Dictionary = canopy_clusters[idx]
		var c_mi := MeshInstance3D.new()
		c_mi.name = "ErdtreeCanopy_%d" % idx
		c_mi.mesh = sp_mesh
		c_mi.position = cc["pos"]
		c_mi.scale = cc["scale"]
		c_mi.material_override = canopy_mat
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		erd_root.add_child(c_mi)

	# 5. Soft outer additive golden-amber aura veil enveloping the crown
	var aura_mat := _make_erdtree_aura_material()
	var aura_crown := MeshInstance3D.new()
	aura_crown.name = "ErdtreeAuraCrown"
	aura_crown.mesh = sp_mesh
	aura_crown.position = Vector3(0.0, 19.6, 0.0)
	aura_crown.scale = Vector3(21.0, 11.8, 16.5)
	aura_crown.material_override = aura_mat
	aura_crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	erd_root.add_child(aura_crown)

	var aura_trunk := MeshInstance3D.new()
	aura_trunk.name = "ErdtreeAuraTrunk"
	aura_trunk.mesh = sp_mesh
	aura_trunk.position = Vector3(0.0, 10.0, 0.0)
	aura_trunk.scale = Vector3(7.4, 10.5, 7.4)
	aura_trunk.material_override = aura_mat
	aura_trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	erd_root.add_child(aura_trunk)


func _build_distant_silhouettes(arena: Node3D) -> void:
	var crag_mat := _make_distant_crag_material()
	var bridge_mat := _make_gothic_stone_material(Color(0.068, 0.062, 0.065), 0.12)

	# Flanking Farum Azula / Leyndell gothic mountain crags (leaving clean framing vista around Erdtree)
	var crag_specs := [
		{"ang": -2.42, "dist": 88.0, "r": 7.5, "h": 27.0, "seed": 701},
		{"ang": -2.02, "dist": 96.0, "r": 8.4, "h": 31.0, "seed": 702},
		{"ang": -1.80, "dist": 102.0, "r": 5.8, "h": 19.5, "seed": 703},
		{"ang": -1.14, "dist": 98.0, "r": 6.4, "h": 22.0, "seed": 704},
		{"ang": -0.82, "dist": 90.0, "r": 8.2, "h": 28.5, "seed": 705},
		{"ang": -0.35, "dist": 86.0, "r": 7.0, "h": 23.0, "seed": 706},
		{"ang": 0.72, "dist": 92.0, "r": 7.8, "h": 25.0, "seed": 707},
		{"ang": 2.38, "dist": 90.0, "r": 8.0, "h": 26.5, "seed": 708},
		{"ang": 2.88, "dist": 94.0, "r": 6.8, "h": 21.0, "seed": 709},
	]
	for idx in crag_specs.size():
		var cs: Dictionary = crag_specs[idx]
		var ang: float = float(cs["ang"])
		var dist: float = float(cs["dist"])
		var crag := MeshInstance3D.new()
		crag.name = "DistantCrag_%d" % idx
		crag.mesh = _build_crag_mesh(float(cs["r"]), float(cs["h"]), int(cs["seed"]))
		crag.position = Vector3(cos(ang) * dist, -5.5, sin(ang) * dist)
		crag.rotation.y = -ang + float(idx) * 0.45
		crag.material_override = crag_mat
		crag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arena.add_child(crag)

	# 3 Broken Gothic Viaduct / Bridge Arch Spans fading into twilight mist
	var bridge_specs := [
		{"ang": -2.14, "dist": 58.0, "yaw": 0.42, "span": 8.4, "pier_h": 11.2},
		{"ang": -0.96, "dist": 62.0, "yaw": -0.52, "span": 8.2, "pier_h": 11.5},
		{"ang": 2.52, "dist": 64.0, "yaw": 0.85, "span": 8.4, "pier_h": 11.0},
	]
	for b_idx in bridge_specs.size():
		var bs: Dictionary = bridge_specs[b_idx]
		var ang: float = float(bs["ang"])
		var dist: float = float(bs["dist"])
		var span: float = float(bs["span"])
		var pier_h: float = float(bs["pier_h"])

		var b_root := Node3D.new()
		b_root.name = "BrokenBridge_%d" % b_idx
		b_root.position = Vector3(cos(ang) * dist, -6.0, sin(ang) * dist)
		b_root.rotation.y = float(bs["yaw"])
		arena.add_child(b_root)

		var pier_box := BoxMesh.new()
		pier_box.size = Vector3(2.2, pier_h, 2.8)
		for p_i in 3:
			var pier := MeshInstance3D.new()
			pier.mesh = pier_box
			var ph_scale := 1.0 if p_i < 2 else 0.72
			pier.scale = Vector3(1.0, ph_scale, 1.0)
			pier.position = Vector3(float(p_i - 1) * span, pier_h * 0.5 * ph_scale, 0.0)
			pier.material_override = bridge_mat
			pier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b_root.add_child(pier)

		# Intact Gothic arch between pier 0 and pier 1
		var arch_full := MeshInstance3D.new()
		arch_full.mesh = _build_arch_rib_mesh(span, 4.4, 1.35, 1.15, 1.0)
		arch_full.position = Vector3(-span, pier_h - 3.6, 0.0)
		arch_full.material_override = bridge_mat
		arch_full.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(arch_full)

		# Broken crumbling arch stub extending from pier 1 toward collapsed pier 2
		var arch_broken := MeshInstance3D.new()
		arch_broken.mesh = _build_arch_rib_mesh(span, 4.4, 1.35, 1.15, 0.58)
		arch_broken.position = Vector3(0.0, pier_h - 3.6, 0.0)
		arch_broken.material_override = bridge_mat
		arch_broken.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(arch_broken)

		# Fractured roadway parapet deck atop intact span
		var deck := MeshInstance3D.new()
		var deck_box := BoxMesh.new()
		deck_box.size = Vector3(span * 1.48, 1.05, 3.2)
		deck.mesh = deck_box
		deck.position = Vector3(-span * 0.34, pier_h + 0.55, 0.0)
		deck.material_override = bridge_mat
		deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(deck)


func _build_iron_braziers(arena: Node3D) -> void:
	_brazier_lights.clear()

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.085, 0.082, 0.088)
	iron_mat.metallic = 0.86
	iron_mat.roughness = 0.42

	var bronze_trim := StandardMaterial3D.new()
	bronze_trim.albedo_color = Color(0.36, 0.27, 0.14)
	bronze_trim.metallic = 0.84
	bronze_trim.roughness = 0.36

	var stone_ped_mat := _make_gothic_stone_material(Color(0.095, 0.090, 0.088), 0.25)
	var coal_mat := _make_ember_coal_material()
	var flame_mat := _make_brazier_flame_material()

	# 4 standing wrought-iron braziers cleanly framing the dueling circle at r = 10.5m
	var brazier_angles := [-2.35, -0.78, 0.78, 2.35]
	var brazier_dist := 10.5

	var ped_mesh := CylinderMesh.new()
	ped_mesh.top_radius = 0.56
	ped_mesh.bottom_radius = 0.68
	ped_mesh.height = 0.26
	ped_mesh.radial_segments = 8

	var leg_mesh := CylinderMesh.new()
	leg_mesh.top_radius = 0.042
	leg_mesh.bottom_radius = 0.055
	leg_mesh.height = 1.08
	leg_mesh.radial_segments = 6

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.36
	ring_mesh.outer_radius = 0.43
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8

	var bowl_mesh := CylinderMesh.new()
	bowl_mesh.top_radius = 0.56
	bowl_mesh.bottom_radius = 0.26
	bowl_mesh.height = 0.38
	bowl_mesh.radial_segments = 12

	var coal_mesh := SphereMesh.new()
	coal_mesh.radius = 0.44
	coal_mesh.height = 0.32
	coal_mesh.radial_segments = 14
	coal_mesh.rings = 8

	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.008
	spike_mesh.bottom_radius = 0.032
	spike_mesh.height = 0.22
	spike_mesh.radial_segments = 5

	var flame_quad := QuadMesh.new()
	flame_quad.size = Vector2(0.76, 0.88)

	for i in brazier_angles.size():
		var ang: float = brazier_angles[i]
		var b_root := Node3D.new()
		b_root.name = "IronBrazier_%d" % i
		b_root.position = Vector3(cos(ang) * brazier_dist, 0.0, sin(ang) * brazier_dist)
		b_root.rotation.y = -ang
		arena.add_child(b_root)

		var ped := MeshInstance3D.new()
		ped.mesh = ped_mesh
		ped.position = Vector3(0.0, 0.13, 0.0)
		ped.material_override = stone_ped_mat
		b_root.add_child(ped)

		# 3 angled wrought-iron tripod legs
		for l_i in 3:
			var la := float(l_i) / 3.0 * TAU + 0.5
			var leg := MeshInstance3D.new()
			leg.mesh = leg_mesh
			leg.position = Vector3(cos(la) * 0.32, 0.72, sin(la) * 0.32)
			leg.rotation = Vector3(-sin(la) * 0.16, 0.0, cos(la) * 0.16)
			leg.material_override = iron_mat
			b_root.add_child(leg)

		# Forged iron collar band around legs
		var collar := MeshInstance3D.new()
		collar.mesh = ring_mesh
		collar.position = Vector3(0.0, 0.76, 0.0)
		collar.material_override = bronze_trim
		b_root.add_child(collar)

		# Flared ribbed fire-bowl
		var bowl := MeshInstance3D.new()
		bowl.mesh = bowl_mesh
		bowl.position = Vector3(0.0, 1.24, 0.0)
		bowl.material_override = iron_mat
		b_root.add_child(bowl)

		var bowl_rim := MeshInstance3D.new()
		bowl_rim.mesh = ring_mesh
		bowl_rim.position = Vector3(0.0, 1.42, 0.0)
		bowl_rim.scale = Vector3(1.38, 0.85, 1.38)
		bowl_rim.material_override = bronze_trim
		b_root.add_child(bowl_rim)

		# 8 Gothic finial spikes around brazier crown
		for s_i in 8:
			var sa := float(s_i) / 8.0 * TAU
			var spk := MeshInstance3D.new()
			spk.mesh = spike_mesh
			spk.position = Vector3(cos(sa) * 0.54, 1.50, sin(sa) * 0.54)
			spk.rotation = Vector3(sin(sa) * 0.25, 0.0, -cos(sa) * 0.25)
			spk.material_override = iron_mat
			b_root.add_child(spk)

		# Glowing cracked ember-coal bed
		var coals := MeshInstance3D.new()
		coals.mesh = coal_mesh
		coals.position = Vector3(0.0, 1.39, 0.0)
		coals.material_override = coal_mat
		coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(coals)

		# 2 crossed flickering flame-veil planes inside the bowl
		for f_i in 2:
			var flame := MeshInstance3D.new()
			flame.mesh = flame_quad
			flame.position = Vector3(0.0, 1.78, 0.0)
			flame.rotation.y = float(f_i) * PI * 0.5 + 0.35
			flame.material_override = flame_mat
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b_root.add_child(flame)

		# Warm flickering OmniLight3D casting atmospheric firelight across outer flagstones
		var light := OmniLight3D.new()
		light.name = "BrazierLight_%d" % i
		light.position = Vector3(0.0, 1.72, 0.0)
		light.light_color = Color("#FF8C36")
		light.light_energy = 1.95
		light.omni_range = 8.6
		light.omni_attenuation = 1.55
		light.shadow_enabled = false
		b_root.add_child(light)

		_brazier_lights.append({
			"light": light,
			"base_energy": 1.95,
			"phase": float(i) * 1.93 + 0.4,
		})


func _build_arena() -> void:
	var arena := Node3D.new()
	arena.name = "BossArena"
	add_child(arena)

	# 1. Normal-mapped weathered basalt & inlaid tarnished-gold sanctuary floor
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "ArenaFloor"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 32.0
	cyl.bottom_radius = 33.8
	cyl.height = 1.6
	cyl.radial_segments = 72
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0.0, -0.8, 0.0)
	floor_mi.material_override = _make_arena_floor_material()
	arena.add_child(floor_mi)

	var stone_dark_mat := _make_gothic_stone_material(Color(0.088, 0.083, 0.082), 0.38)
	var stone_trim_mat := _make_gothic_stone_material(Color(0.125, 0.114, 0.102), 0.26)
	var stone_rubble_mat := _make_gothic_stone_material(Color(0.076, 0.072, 0.070), 0.44)

	var rng := RandomNumberGenerator.new()
	rng.seed = 421973

	# 2. Weathered perimeter balustrade curb with ruined broken gaps around r = 30.3m
	var curb_count := 24
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(1.15, 0.72, 6.2)
	var curb_cap_mesh := BoxMesh.new()
	curb_cap_mesh.size = Vector3(1.38, 0.18, 6.35)
	for ci in curb_count:
		var ang := float(ci) / float(curb_count) * TAU + 0.06
		# Keep a clean broken sanctuary threshold & occasional collapsed gaps
		if ci == 18 or ci == 19 or ci == 7 or ci == 13:
			continue
		var c_root := Node3D.new()
		c_root.position = Vector3(cos(ang) * 30.4, 0.0, sin(ang) * 30.4)
		c_root.rotation.y = -ang
		arena.add_child(c_root)

		var c_body := MeshInstance3D.new()
		c_body.mesh = curb_mesh
		var h_sc := rng.randf_range(0.68, 1.12)
		c_body.scale = Vector3(1.0, h_sc, rng.randf_range(0.84, 1.0))
		c_body.position = Vector3(0.0, 0.36 * h_sc, 0.0)
		c_body.material_override = stone_dark_mat
		c_root.add_child(c_body)

		if h_sc > 0.86:
			var c_cap := MeshInstance3D.new()
			c_cap.mesh = curb_cap_mesh
			c_cap.position = Vector3(0.0, 0.72 * h_sc + 0.08, 0.0)
			c_cap.material_override = stone_trim_mat
			c_root.add_child(c_cap)

	# 3. Fluted broken Gothic stone colonnade pillars & broken overhead arch ribs
	var pillar_count := 16
	var pillar_data: Array[Dictionary] = []
	var ring_r := 23.2

	for i in pillar_count:
		var ang := float(i) / float(pillar_count) * TAU + 0.19
		# Leave a grand open vista corridor directly toward the Erdtree (~ -1.48 rad)
		var d_erd := absf(wrapf(ang - ERDTREE_ANG, -PI, PI))
		if d_erd < 0.24:
			pillar_data.append({"present": false})
			continue

		var dist := ring_r + rng.randf_range(-0.65, 0.95)
		var px := cos(ang) * dist
		var pz := sin(ang) * dist
		var is_tall := (i % 3 != 1)
		var h := rng.randf_range(4.6, 6.2) if is_tall else rng.randf_range(2.6, 4.1)
		var r := rng.randf_range(0.68, 0.86)
		var broken := (not is_tall) or (i % 4 == 0)

		var p_root := Node3D.new()
		p_root.name = "GothicPillar_%d" % i
		p_root.position = Vector3(px, 0.0, pz)
		p_root.rotation.y = -ang
		arena.add_child(p_root)

		# 2-tier stepped carved Gothic plinth
		var plinth1 := MeshInstance3D.new()
		var p1_box := BoxMesh.new()
		p1_box.size = Vector3(r * 2.85, 0.46, r * 2.85)
		plinth1.mesh = p1_box
		plinth1.position = Vector3(0.0, 0.23, 0.0)
		plinth1.material_override = stone_dark_mat
		p_root.add_child(plinth1)

		var plinth2 := MeshInstance3D.new()
		var p2_box := BoxMesh.new()
		p2_box.size = Vector3(r * 2.30, 0.42, r * 2.30)
		plinth2.mesh = p2_box
		plinth2.position = Vector3(0.0, 0.67, 0.0)
		plinth2.material_override = stone_trim_mat
		p_root.add_child(plinth2)

		var base_collar := MeshInstance3D.new()
		var bc_torus := TorusMesh.new()
		bc_torus.inner_radius = r * 0.78
		bc_torus.outer_radius = r * 1.12
		bc_torus.rings = 18
		bc_torus.ring_segments = 8
		base_collar.mesh = bc_torus
		base_collar.position = Vector3(0.0, 0.92, 0.0)
		base_collar.material_override = stone_trim_mat
		p_root.add_child(base_collar)

		# Custom fluted Gothic column shaft
		var shaft := MeshInstance3D.new()
		shaft.mesh = _build_fluted_pillar_mesh(r, r * 0.86, h, broken, 9100 + i * 37)
		shaft.position = Vector3(0.0, 0.88, 0.0)
		shaft.rotation.z = rng.randf_range(-0.025, 0.025)
		shaft.material_override = stone_dark_mat
		p_root.add_child(shaft)

		# Carved Gothic capital atop intact tall columns
		if not broken:
			var cap1 := MeshInstance3D.new()
			var c1_box := BoxMesh.new()
			c1_box.size = Vector3(r * 2.15, 0.34, r * 2.15)
			cap1.mesh = c1_box
			cap1.position = Vector3(0.0, 0.88 + h + 0.17, 0.0)
			cap1.material_override = stone_trim_mat
			p_root.add_child(cap1)

			var cap2 := MeshInstance3D.new()
			var c2_box := BoxMesh.new()
			c2_box.size = Vector3(r * 2.55, 0.24, r * 2.55)
			cap2.mesh = c2_box
			cap2.position = Vector3(0.0, 0.88 + h + 0.44, 0.0)
			cap2.material_override = stone_trim_mat
			p_root.add_child(cap2)

		# Scattered fractured masonry slabs & fallen column drums near broken pillars
		if broken or i % 2 == 0:
			var slab := MeshInstance3D.new()
			var slab_box := BoxMesh.new()
			slab_box.size = Vector3(r * 2.4, 0.48, r * 1.35)
			slab.mesh = slab_box
			slab.position = Vector3(rng.randf_range(-2.2, -1.2), 0.22, rng.randf_range(-1.8, 2.2))
			slab.rotation = Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(0.0, TAU), rng.randf_range(-0.14, 0.14))
			slab.material_override = stone_rubble_mat
			p_root.add_child(slab)

		if broken:
			var drum := MeshInstance3D.new()
			var drum_cyl := CylinderMesh.new()
			drum_cyl.top_radius = r * 0.86
			drum_cyl.bottom_radius = r * 0.90
			drum_cyl.height = rng.randf_range(1.2, 2.1)
			drum_cyl.radial_segments = 12
			drum.mesh = drum_cyl
			drum.position = Vector3(rng.randf_range(-2.8, -1.5), r * 0.72, rng.randf_range(-1.6, 1.6))
			drum.rotation = Vector3(PI * 0.5 + rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), 0.0)
			drum.material_override = stone_rubble_mat
			p_root.add_child(drum)

		pillar_data.append({
			"present": true,
			"pos": Vector3(px, 0.0, pz),
			"top_y": 0.88 + h,
			"tall": is_tall,
			"broken": broken,
		})

	# 4. Broken & intact pointed Gothic arch ribs curving overhead across select colonnade bays
	for i in pillar_count:
		var a_d: Dictionary = pillar_data[i]
		var b_d: Dictionary = pillar_data[(i + 1) % pillar_count]
		if not bool(a_d.get("present", false)) or not bool(b_d.get("present", false)):
			continue
		if not bool(a_d.get("tall", false)):
			continue
		var pa: Vector3 = a_d["pos"]
		var pb: Vector3 = b_d["pos"]
		var span := pa.distance_to(pb)
		var spring_y := minf(float(a_d["top_y"]), float(b_d["top_y"])) - 0.35
		var both_tall := bool(b_d.get("tall", false)) and (not bool(a_d.get("broken", false))) and (not bool(b_d.get("broken", false)))
		var arch_frac := 1.0 if both_tall else rng.randf_range(0.42, 0.64)
		var rise := rng.randf_range(2.2, 3.0)

		var arch_mi := MeshInstance3D.new()
		arch_mi.name = "ColonnadeArch_%d" % i
		arch_mi.mesh = _build_arch_rib_mesh(span, rise, 0.78, 0.62, arch_frac)
		arch_mi.position = Vector3(pa.x, spring_y, pa.z)
		var dir_ab := (pb - pa).normalized()
		arch_mi.rotation.y = atan2(-dir_ab.z, dir_ab.x)
		arch_mi.material_override = stone_trim_mat
		arena.add_child(arch_mi)

	# 5. Four wrought-iron standing braziers with flickering firelight
	_build_iron_braziers(arena)

	# 6. Majestic distant Golden Erdtree & flanking Farum Azula crags + broken bridge arches
	_build_erdtree(arena)
	_build_distant_silhouettes(arena)


func _build_tarnished_fallback(parent: Node3D, is_enemy: bool) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.11, 0.115, 0.13) if not is_enemy else Color(0.14, 0.09, 0.095)
	iron.metallic = 0.78
	iron.roughness = 0.38

	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.08, 0.06, 0.065) if not is_enemy else Color(0.16, 0.05, 0.06)
	cloth.roughness = 0.9

	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.55, 0.42, 0.18)
	trim.metallic = 0.85
	trim.roughness = 0.32

	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var l_cyl := CylinderMesh.new()
		l_cyl.top_radius = 0.11
		l_cyl.bottom_radius = 0.09
		l_cyl.height = 0.85
		leg.mesh = l_cyl
		leg.position = Vector3(0.0, 0.425, side * 0.14)
		leg.material_override = iron
		parent.add_child(leg)

	var torso := MeshInstance3D.new()
	var t_box := BoxMesh.new()
	t_box.size = Vector3(0.34, 0.62, 0.44)
	torso.mesh = t_box
	torso.position = Vector3(0.0, 1.12, 0.0)
	torso.material_override = iron
	parent.add_child(torso)

	for side in [-1.0, 1.0]:
		var pauldron := MeshInstance3D.new()
		var p_sp := SphereMesh.new()
		p_sp.radius = 0.16
		p_sp.height = 0.24
		pauldron.mesh = p_sp
		pauldron.position = Vector3(0.0, 1.38, side * 0.28)
		pauldron.material_override = iron
		parent.add_child(pauldron)

	var helm := MeshInstance3D.new()
	var h_cyl := CylinderMesh.new()
	h_cyl.top_radius = 0.11
	h_cyl.bottom_radius = 0.14
	h_cyl.height = 0.30
	helm.mesh = h_cyl
	helm.position = Vector3(0.0, 1.62, 0.0)
	helm.material_override = iron
	parent.add_child(helm)

	var crest := MeshInstance3D.new()
	var c_box := BoxMesh.new()
	c_box.size = Vector3(0.24, 0.05, 0.05)
	crest.mesh = c_box
	crest.position = Vector3(0.02, 1.78, 0.0)
	crest.material_override = trim
	parent.add_child(crest)

	var cape := MeshInstance3D.new()
	var cp_box := BoxMesh.new()
	cp_box.size = Vector3(0.06, 1.12, 0.50)
	cape.mesh = cp_box
	cape.position = Vector3(-0.24, 0.88, 0.0)
	cape.rotation.z = -0.14
	cape.material_override = cloth
	parent.add_child(cape)

	var blade := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.08, 1.25, 0.03)
	blade.mesh = b_box
	blade.position = Vector3(0.32, 1.15, 0.34)
	blade.rotation = Vector3(0.18, 0.0, -0.58)
	blade.material_override = iron
	parent.add_child(blade)

	var guard := MeshInstance3D.new()
	var g_box := BoxMesh.new()
	g_box.size = Vector3(0.05, 0.05, 0.30)
	guard.mesh = g_box
	guard.position = Vector3(0.05, 0.78, 0.32)
	guard.material_override = trim
	parent.add_child(guard)


func _spawn_tarnished_dummy(mlib, parent: Node3D, is_enemy: bool) -> void:
	if mlib != null and mlib.has_method("build_tarnished_dummy"):
		var takes_two := false
		for m in mlib.get_script_method_list():
			if str(m.get("name", "")) == "build_tarnished_dummy":
				var args: Array = m.get("args", [])
				if args.size() >= 2:
					takes_two = true
				break
		if takes_two:
			mlib.build_tarnished_dummy(parent, is_enemy)
		else:
			mlib.build_tarnished_dummy(parent)
	else:
		_build_tarnished_fallback(parent, is_enemy)


func _build_dummies() -> void:
	var mlib = load(MESHES_PATH) if ResourceLoader.exists(MESHES_PATH) else null

	var caster := Node3D.new()
	caster.name = "TarnishedCaster"
	caster.position = Vector3(0.0, 0.0, 0.0)
	add_child(caster)
	_spawn_tarnished_dummy(mlib, caster, false)

	var enemy := Node3D.new()
	enemy.name = "ArenaEnemyDummy"
	enemy.position = Vector3(3.2, 0.0, 0.0)
	enemy.rotation.y = PI
	add_child(enemy)
	_spawn_tarnished_dummy(mlib, enemy, true)


func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "ArenaCamera"
	_cam.fov = 52.0
	_cam.near = 0.08
	_cam.far = 320.0
	_cam.current = true
	add_child(_cam)
	_update_camera_transform(0.0)


func _update_camera_transform(shake_amp: float) -> void:
	var cp := cos(_cam_pitch)
	var sp := sin(_cam_pitch)
	var cy := cos(_cam_yaw)
	var sy := sin(_cam_yaw)
	var offset := Vector3(sy * cp, sp, cy * cp) * _cam_dist
	var shake_v := Vector3.ZERO
	if shake_amp > 0.001:
		shake_v = Vector3(
			sin(_shake_phase * 57.3) * 0.12,
			cos(_shake_phase * 71.9) * 0.10,
			sin(_shake_phase * 43.1) * 0.08
		) * minf(1.5, shake_amp)
	_cam.global_position = _cam_target + offset + shake_v
	_cam.look_at(_cam_target + shake_v * 0.35, Vector3.UP)


func _build_manager() -> void:
	if not ResourceLoader.exists(MANAGER_PATH):
		printerr("Pixelfx3DManager missing at %s" % MANAGER_PATH)
		return
	var mgr_script = load(MANAGER_PATH)
	_manager = mgr_script.new()
	_manager.name = "Pixelfx3DManager"
	_manager.use_native = true
	_manager.auto_process = false
	add_child(_manager)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "HUD"
	add_child(_hud_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 16)
	_hud_layer.add_child(margin)

	# Outer Soulsborne antique-gold bordered frame
	_hud_panel = PanelContainer.new()
	var outer_sb := StyleBoxFlat.new()
	outer_sb.bg_color = Color(0.036, 0.032, 0.035, 0.84)
	outer_sb.border_color = Color(0.74, 0.57, 0.28, 0.90)
	outer_sb.set_border_width_all(1)
	outer_sb.set_corner_radius_all(2)
	outer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	outer_sb.shadow_size = 10
	outer_sb.content_margin_left = 3
	outer_sb.content_margin_right = 3
	outer_sb.content_margin_top = 3
	outer_sb.content_margin_bottom = 3
	_hud_panel.add_theme_stylebox_override("panel", outer_sb)
	margin.add_child(_hud_panel)

	# Inner hairline gilded double-border
	var inner_frame := PanelContainer.new()
	var inner_sb := StyleBoxFlat.new()
	inner_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	inner_sb.border_color = Color(0.56, 0.43, 0.21, 0.52)
	inner_sb.set_border_width_all(1)
	inner_sb.set_corner_radius_all(1)
	inner_sb.content_margin_left = 14
	inner_sb.content_margin_right = 16
	inner_sb.content_margin_top = 9
	inner_sb.content_margin_bottom = 9
	inner_frame.add_theme_stylebox_override("panel", inner_sb)
	_hud_panel.add_child(inner_frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	inner_frame.add_child(vb)

	_hud_title = Label.new()
	_hud_title.add_theme_font_size_override("font_size", 18)
	_hud_title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.67))
	vb.add_child(_hud_title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1)
	divider.color = Color(0.68, 0.52, 0.24, 0.42)
	vb.add_child(divider)

	_hud_meta = Label.new()
	_hud_meta.add_theme_font_size_override("font_size", 13)
	_hud_meta.add_theme_color_override("font_color", Color(0.83, 0.78, 0.70))
	vb.add_child(_hud_meta)

	_hud_stats = Label.new()
	_hud_stats.add_theme_font_size_override("font_size", 13)
	_hud_stats.add_theme_color_override("font_color", Color(0.73, 0.87, 0.80))
	vb.add_child(_hud_stats)

	var bot_margin := MarginContainer.new()
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.add_theme_constant_override("margin_left", 18)
	bot_margin.add_theme_constant_override("margin_right", 18)
	bot_margin.add_theme_constant_override("margin_bottom", 12)
	_hud_layer.add_child(bot_margin)

	_hud_controls_bar = PanelContainer.new()
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = Color(0.032, 0.028, 0.032, 0.68)
	bar_sb.border_color = Color(0.60, 0.46, 0.22, 0.45)
	bar_sb.border_width_top = 1
	bar_sb.border_width_bottom = 1
	bar_sb.border_width_left = 1
	bar_sb.border_width_right = 1
	bar_sb.set_corner_radius_all(2)
	bar_sb.content_margin_left = 12
	bar_sb.content_margin_right = 12
	bar_sb.content_margin_top = 5
	bar_sb.content_margin_bottom = 5
	_hud_controls_bar.add_theme_stylebox_override("panel", bar_sb)
	bot_margin.add_child(_hud_controls_bar)

	_hud_controls = Label.new()
	_hud_controls.add_theme_font_size_override("font_size", 12)
	_hud_controls.add_theme_color_override("font_color", Color(0.80, 0.74, 0.64, 0.90))
	_hud_controls.text = "[Left/Right/Space] Prev/Next   [Tab] Category   [A] All-244 Arena Stress   [N] Native/GDScript   [R] Replay   [Drag/Wheel] Orbit/Zoom"
	_hud_controls_bar.add_child(_hud_controls)

	if _capture_no_hud:
		_hud_layer.visible = false
	elif _capture_mode:
		_hud_controls_bar.visible = false


func _load_library() -> void:
	if not ResourceLoader.exists(LIB_PATH):
		printerr("library_3d.gd missing at %s" % LIB_PATH)
		return
	_lib = load(LIB_PATH)
	var raw_ids = _lib.ids()
	_ids.clear()
	var cat_set := {}
	for id in raw_ids:
		var s := str(id)
		_ids.append(s)
		var cat := s.get_slice("/", 0)
		cat_set[cat] = true
	_categories.clear()
	var keys := cat_set.keys()
	keys.sort()
	for k in keys:
		_categories.append(str(k))


func _frame_for_effect(id: String) -> void:
	var cat := id.get_slice("/", 0)
	match cat:
		"weather":
			_cam_target = Vector3(0.0, 2.2, 0.0)
			_cam_dist = 12.5
			_cam_pitch = 0.24
			_cam_yaw = 0.45
		"explosions", "earth", "lightning", "fire":
			_cam_target = Vector3(0.9, 1.35, 0.0)
			_cam_dist = 8.4
			_cam_pitch = 0.28
			_cam_yaw = 0.42
		"ui", "pickups":
			_cam_target = Vector3(0.0, 1.15, 0.0)
			_cam_dist = 5.4
			_cam_pitch = 0.22
			_cam_yaw = 0.35
		"status":
			_cam_target = Vector3(0.0, 1.05, 0.0)
			_cam_dist = 5.2
			_cam_pitch = 0.22
			_cam_yaw = 0.38
		_:
			_cam_target = Vector3(1.1, 1.15, 0.0)
			_cam_dist = 7.4
			_cam_pitch = 0.28
			_cam_yaw = 0.42
	_update_camera_transform(0.0)


func _play_index(idx: int) -> void:
	if _ids.is_empty() or _manager == null:
		return
	_stress_mode = false
	_stress_slots.clear()
	_manager.clear_all()

	_cur_idx = posmod(idx, _ids.size())
	var id := _ids[_cur_idx]
	var meta: Dictionary = _lib.meta_of(id)
	_cur_duration = maxf(0.1, float(meta.get("duration", 1.0)))
	_cur_loop = bool(meta.get("loop", false))
	_replay_timer = 0.0

	var pos := Vector3(0.0, 0.0, 0.0)
	if id.begins_with("impacts/"):
		pos = Vector3(2.8, 0.0, 0.0)
	_cur_handle = _manager.spawn(id, pos, 0.0, 1.0, 1.0, 101 + _cur_idx)
	_frame_for_effect(id)
	_update_hud(0)


func _enter_stress_mode(reset_camera := true) -> void:
	if _ids.is_empty() or _manager == null:
		return
	_stress_mode = true
	_stress_slots.clear()
	_manager.clear_all()

	var rings := [
		{"r": 4.8, "n": 18},
		{"r": 8.4, "n": 30},
		{"r": 12.2, "n": 42},
		{"r": 16.0, "n": 50},
		{"r": 19.8, "n": 52},
		{"r": 23.6, "n": 56},
	]
	var ring_idx := 0
	var slot_in_ring := 0
	for i in _ids.size():
		while ring_idx < rings.size() - 1 and slot_in_ring >= int(rings[ring_idx]["n"]):
			slot_in_ring = 0
			ring_idx += 1
		var rc: Dictionary = rings[ring_idx]
		var rad: float = float(rc["r"])
		var rn: int = int(rc["n"])
		var ang := float(slot_in_ring) / float(rn) * TAU + float(ring_idx) * 0.31
		slot_in_ring += 1

		var id := _ids[i]
		var meta: Dictionary = _lib.meta_of(id)
		var dur := maxf(0.1, float(meta.get("duration", 1.0)))
		var is_loop := bool(meta.get("loop", false))
		var pos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var yaw := -ang + PI * 0.5
		var fx_seed := 1000 + i
		var h: int = _manager.spawn(id, pos, yaw, 1.0, 1.0, fx_seed)
		if h >= 0:
			var t_stagger := dur * (0.22 + fposmod(float(i) * 0.137, 0.50))
			_manager.set_fx_time(h, t_stagger, true)
			_stress_slots.append({
				"handle": h,
				"id": id,
				"pos": pos,
				"yaw": yaw,
				"dur": dur,
				"loop": is_loop,
				"seed": fx_seed,
			})

	if reset_camera:
		_cam_target = Vector3(0.0, 1.8, 0.0)
		_cam_dist = 31.5
		_cam_pitch = 0.46
		_cam_yaw = 0.35
		_update_camera_transform(0.0)
	_update_hud(0)


func _cycle_category() -> void:
	if _categories.is_empty() or _ids.is_empty():
		return
	var cur_cat := _ids[_cur_idx].get_slice("/", 0)
	var ci := _categories.find(cur_cat)
	var next_cat := _categories[(ci + 1) % _categories.size()]
	for i in _ids.size():
		if _ids[i].begins_with(next_cat + "/"):
			_play_index(i)
			return


func _toggle_native() -> void:
	if _manager == null:
		return
	_manager.use_native = not _manager.use_native
	if _stress_mode:
		_enter_stress_mode(false)
	else:
		_play_index(_cur_idx)


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_RIGHT, KEY_SPACE:
				_play_index(_cur_idx + 1)
			KEY_LEFT:
				_play_index(_cur_idx - 1)
			KEY_R:
				if _stress_mode:
					_enter_stress_mode()
				else:
					_play_index(_cur_idx)
			KEY_TAB:
				_cycle_category()
			KEY_A:
				if _stress_mode:
					_play_index(_cur_idx)
				else:
					_enter_stress_mode()
			KEY_N:
				_toggle_native()
			KEY_ESCAPE:
				get_tree().quit(0)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_cam_dist = clampf(_cam_dist * 0.88, 2.5, 58.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_cam_dist = clampf(_cam_dist * 1.14, 2.5, 58.0)
	elif event is InputEventMouseMotion:
		if _dragging:
			_cam_yaw -= event.relative.x * 0.007
			_cam_pitch = clampf(_cam_pitch + event.relative.y * 0.006, 0.05, 1.35)
		elif _panning:
			_cam_target.y = clampf(_cam_target.y + event.relative.y * 0.012, 0.2, 8.0)


func _update_brazier_lights(dt: float) -> void:
	_env_time += dt
	for entry in _brazier_lights:
		var l: OmniLight3D = entry["light"]
		if l == null:
			continue
		var ph: float = float(entry["phase"])
		var base_e: float = float(entry["base_energy"])
		var flicker := 1.0 + 0.11 * sin(_env_time * 5.7 + ph) + 0.06 * sin(_env_time * 13.1 + ph * 2.3) + 0.04 * cos(_env_time * 21.4 + ph * 0.7)
		l.light_energy = base_e * flicker


func _process(delta: float) -> void:
	if _capture_mode or _manager == null:
		return

	var dt := minf(delta, 0.05)
	_shake_phase += dt
	_update_brazier_lights(dt)

	if _stress_mode:
		if not _dragging:
			_cam_yaw += dt * 0.08
		for slot in _stress_slots:
			if not bool(slot["loop"]):
				var h: int = int(slot["handle"])
				if h < 0 or _manager.is_fx_done(h):
					var new_seed: int = int(slot["seed"]) + 1009
					slot["seed"] = new_seed
					slot["handle"] = _manager.spawn(slot["id"], slot["pos"], float(slot["yaw"]), 1.0, 1.0, new_seed)
	elif not _cur_loop:
		_replay_timer += dt
		if _replay_timer > _cur_duration + 0.55:
			_play_index(_cur_idx)

	var t0_us := Time.get_ticks_usec()
	var total_prims: int = _manager.step(dt, _cam.global_position)
	var sim_ms := float(Time.get_ticks_usec() - t0_us) / 1000.0

	var shake: float = float(_manager.get_last_shake()) if not _stress_mode else 0.0
	_update_camera_transform(shake)

	var inst_fps := 1.0 / maxf(0.0001, delta)
	_fps_smooth = lerpf(_fps_smooth, inst_fps, 0.12)
	_frame_ms_smooth = lerpf(_frame_ms_smooth, delta * 1000.0, 0.12)
	_sim_ms_smooth = lerpf(_sim_ms_smooth, sim_ms, 0.15)
	_update_hud(total_prims)


func _update_hud(total_prims: int) -> void:
	if _hud_title == null or _manager == null:
		return
	var backend := "C++17 Native" if _manager.is_using_native() else "GDScript Fallback"
	if _stress_mode:
		_hud_title.text = "ELDEN RING BOSS ARENA — ALL-%d STRESS MODE" % _ids.size()
		_hud_meta.text = "Active Effects: %d   |   Backend: %s" % [_manager.active_count(), backend]
	elif not _ids.is_empty():
		var id := _ids[_cur_idx]
		var meta: Dictionary = _lib.meta_of(id)
		var sp: Dictionary = _lib.spec_of(id)
		var pal_name := str(meta.get("theme", ""))
		if pal_name.is_empty():
			pal_name = str(sp.get("palette", "custom")) if sp.get("palette") is String else "custom"
		var cat := id.get_slice("/", 0)
		var loop_str := "LOOP" if bool(meta.get("loop", false)) else "ONE-SHOT"
		_hud_title.text = "[%d/%d]  %s" % [_cur_idx + 1, _ids.size(), id]
		_hud_meta.text = "Category: %s   |   Theme: %s   |   %.2fs %s   |   Backend: %s" % [cat, pal_name, float(meta.get("duration", 1.0)), loop_str, backend]
	_hud_stats.text = "Primitives: %d   |   FPS: %.0f   |   Frame: %.2f ms   |   Sim: %.3f ms" % [total_prims, _fps_smooth, _frame_ms_smooth, _sim_ms_smooth]


func _run_capture_sequence() -> void:
	if _manager == null or _lib == null:
		printerr("CAPTURE_ERROR missing manager or library")
		get_tree().quit(1)
		return

	DirAccess.make_dir_recursive_absolute(_capture_dir)

	var targets: Array[String] = []
	for id in _capture_fx:
		if _ids.has(id):
			targets.append(id)
		else:
			printerr("CAPTURE_WARN unknown effect id: %s" % id)

	for id in targets:
		_stress_mode = false
		_manager.clear_all()
		var idx := _ids.find(id)
		if idx >= 0:
			_cur_idx = idx
		var meta: Dictionary = _lib.meta_of(id)
		var dur := maxf(0.1, float(meta.get("duration", 1.0)))
		var hit_t := float(meta.get("hit_time", -1.0))
		var t_peak := hit_t if hit_t > 0.0 else dur * 0.42
		var pos := Vector3(2.8, 0.0, 0.0) if id.begins_with("impacts/") else Vector3.ZERO

		_frame_for_effect(id)
		var h: int = _manager.spawn(id, pos, 0.0, 1.0, 1.0, 101 + maxi(0, idx))
		_manager.set_fx_time(h, t_peak, true)
		var t0_us := Time.get_ticks_usec()
		var total_prims: int = _manager.step(0.0001, _cam.global_position)
		_sim_ms_smooth = float(Time.get_ticks_usec() - t0_us) / 1000.0
		_update_hud(total_prims)

		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw

		var img := get_viewport().get_texture().get_image()
		var out_path := _capture_dir.path_join(id.replace("/", "_") + ".png")
		var err := img.save_png(out_path)
		if err != OK:
			printerr("CAPTURE_FAIL %s err=%d" % [out_path, err])
		else:
			print("CAPTURE_OK %s prims=%d t=%.3f" % [out_path, total_prims, t_peak])

	if _capture_stress:
		_enter_stress_mode()
		var t0_us := Time.get_ticks_usec()
		var total_prims: int = _manager.step(0.0001, _cam.global_position)
		_sim_ms_smooth = float(Time.get_ticks_usec() - t0_us) / 1000.0
		_update_hud(total_prims)

		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw

		var img := get_viewport().get_texture().get_image()
		var out_path := _capture_dir.path_join("stress_244.png")
		var err := img.save_png(out_path)
		if err != OK:
			printerr("CAPTURE_FAIL %s err=%d" % [out_path, err])
		else:
			print("CAPTURE_OK %s prims=%d active=%d" % [out_path, total_prims, _manager.active_count()])

	_manager.clear_all()
	get_tree().quit(0)
