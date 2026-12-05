extends Node3D

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const MANAGER_PATH := "res://addons/pixelfx3d/manager_3d.gd"
const LIB_PATH := "res://addons/pixelfx3d/core/library_3d.gd"
const MESHES_PATH := "res://addons/pixelfx3d/core/meshes_3d.gd"

var _manager = null
var _lib = null
var _ids: Array[String] = []
var _categories: Array[String] = []
var _cur_idx: int = 0
var _cur_handle: int = -1
var _stress_mode: bool = false
var _stress_slots: Array[Dictionary] = []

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

var _fps_smooth: float = 60.0
var _frame_ms_smooth: float = 16.6
var _sim_ms_smooth: float = 0.0
var _replay_timer: float = 0.0
var _cur_duration: float = 1.0
var _cur_loop: bool = false
var _shake_phase: float = 0.0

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


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#07080E")
	sky_mat.sky_horizon_color = Color("#1C1512")
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = Color("#060507")
	sky_mat.ground_horizon_color = Color("#18120F")
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.22
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.16, 0.13, 0.12)
	env.ambient_light_energy = 0.38

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 8.0

	env.glow_enabled = true
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.22
	env.glow_hdr_scale = 2.0
	env.glow_intensity = 0.48
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.45)
	env.set_glow_level(2, 0.72)
	env.set_glow_level(3, 0.50)
	env.set_glow_level(4, 0.25)

	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.09, 0.08)
	env.fog_light_energy = 0.55
	env.fog_density = 0.014
	env.fog_aerial_perspective = 0.55

	we.environment = env
	add_child(we)

	var rim := DirectionalLight3D.new()
	rim.name = "RimSunLight"
	rim.light_color = Color(0.96, 0.78, 0.52)
	rim.light_energy = 0.82
	rim.shadow_enabled = true
	rim.shadow_blur = 2.0
	rim.rotation_degrees = Vector3(-28.0, -142.0, 0.0)
	add_child(rim)

	var fill := DirectionalLight3D.new()
	fill.name = "MoonFillLight"
	fill.light_color = Color(0.45, 0.56, 0.78)
	fill.light_energy = 0.24
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-42.0, 48.0, 0.0)
	add_child(fill)


func _make_arena_floor_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 world_pos;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);
	float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;

	float ring_id = floor(r / 1.85);
	float ring_f = fract(r / 1.85);
	float segs = max(8.0, floor(6.28318 * max(1.0, ring_id) * 0.72));
	float seg_ang = (ang + 3.14159265) / 6.2831853 * segs + ring_id * 0.37;
	float seg_id = floor(seg_ang);
	float seg_f = fract(seg_ang);

	float stone_h = hash21(vec2(ring_id, seg_id));
	float n_fine = fbm(p * 0.65);
	float n_micro = fbm(p * 3.1);

	float seam_r = smoothstep(0.0, 0.045, ring_f) * smoothstep(0.0, 0.045, 1.0 - ring_f);
	float seam_a = smoothstep(0.0, 0.04, seg_f) * smoothstep(0.0, 0.04, 1.0 - seg_f);
	float mortar = seam_r * seam_a;

	vec3 basalt = mix(vec3(0.055, 0.053, 0.060), vec3(0.105, 0.098, 0.094), stone_h * 0.65 + n_fine * 0.35);
	vec3 ash = vec3(0.14, 0.125, 0.11);
	vec3 moss = vec3(0.055, 0.082, 0.058);

	float ash_mask = smoothstep(0.52, 0.85, fbm(p * 0.18 + vec2(4.1, 2.7)));
	float moss_mask = smoothstep(0.58, 0.86, fbm(p * 0.25 + vec2(-7.3, 5.2))) * smoothstep(5.0, 18.0, r);

	vec3 col = mix(basalt, ash, ash_mask * 0.36);
	col = mix(col, moss, moss_mask * 0.30);
	col *= mix(0.42, 1.0, mortar);
	col *= 0.86 + 0.28 * n_micro;

	float gold_ring1 = smoothstep(0.09, 0.0, abs(r - 5.5));
	float gold_ring2 = smoothstep(0.11, 0.0, abs(r - 15.0));
	float gold_inlay = max(gold_ring1, gold_ring2) * (0.45 + 0.55 * n_micro);
	vec3 gold_col = vec3(0.46, 0.34, 0.14);
	col = mix(col, gold_col, gold_inlay * 0.55);

	float edge_fade = smoothstep(32.0, 29.0, r);
	col *= mix(0.55, 1.0, edge_fade);

	ALBEDO = col;
	METALLIC = mix(0.08, 0.42, gold_inlay);
	ROUGHNESS = clamp(0.44 + (1.0 - mortar) * 0.38 + ash_mask * 0.22 - n_micro * 0.14 - gold_inlay * 0.22, 0.25, 0.92);
	SPECULAR = 0.58;
	EMISSION = gold_col * gold_inlay * 0.18;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _build_arena() -> void:
	var arena := Node3D.new()
	arena.name = "BossArena"
	add_child(arena)

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "ArenaFloor"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 32.0
	cyl.bottom_radius = 33.6
	cyl.height = 1.4
	cyl.radial_segments = 64
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0.0, -0.7, 0.0)
	floor_mi.material_override = _make_arena_floor_material()
	arena.add_child(floor_mi)

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.08, 0.075, 0.072)
	rim_mat.roughness = 0.88
	rim_mat.metallic = 0.05

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.095, 0.088, 0.084)
	pillar_mat.roughness = 0.84
	pillar_mat.metallic = 0.08

	var pillar_cap_mat := StandardMaterial3D.new()
	pillar_cap_mat.albedo_color = Color(0.13, 0.115, 0.10)
	pillar_cap_mat.roughness = 0.78

	var rng := RandomNumberGenerator.new()
	rng.seed = 421973

	var pillar_count := 18
	for i in pillar_count:
		var ang := float(i) / float(pillar_count) * TAU + 0.18
		var dist := rng.randf_range(21.5, 27.0)
		var px := cos(ang) * dist
		var pz := sin(ang) * dist
		var h := rng.randf_range(3.2, 9.8)
		var r := rng.randf_range(0.62, 0.95)

		var p_root := Node3D.new()
		p_root.position = Vector3(px, 0.0, pz)
		p_root.rotation.y = -ang
		arena.add_child(p_root)

		var base := MeshInstance3D.new()
		var base_box := BoxMesh.new()
		base_box.size = Vector3(r * 2.4, 0.75, r * 2.4)
		base.mesh = base_box
		base.position = Vector3(0.0, 0.375, 0.0)
		base.material_override = pillar_cap_mat
		p_root.add_child(base)

		var shaft := MeshInstance3D.new()
		var shaft_cyl := CylinderMesh.new()
		shaft_cyl.top_radius = r * 0.88
		shaft_cyl.bottom_radius = r
		shaft_cyl.height = h
		shaft_cyl.radial_segments = 10
		shaft.mesh = shaft_cyl
		shaft.position = Vector3(0.0, 0.75 + h * 0.5, 0.0)
		shaft.rotation.z = rng.randf_range(-0.04, 0.04)
		shaft.material_override = pillar_mat
		p_root.add_child(shaft)

		if i % 3 == 0:
			var slab := MeshInstance3D.new()
			var slab_box := BoxMesh.new()
			slab_box.size = Vector3(r * 2.8, 0.55, r * 1.4)
			slab.mesh = slab_box
			slab.position = Vector3(rng.randf_range(-1.8, 1.8), 0.25, rng.randf_range(1.4, 2.6))
			slab.rotation = Vector3(rng.randf_range(-0.18, 0.18), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12))
			slab.material_override = rim_mat
			p_root.add_child(slab)

	var obelisk_mat := StandardMaterial3D.new()
	obelisk_mat.albedo_color = Color(0.06, 0.055, 0.058)
	obelisk_mat.roughness = 0.92
	obelisk_mat.metallic = 0.05

	var erdtree_mat := StandardMaterial3D.new()
	erdtree_mat.albedo_color = Color(0.16, 0.11, 0.05)
	erdtree_mat.roughness = 0.75
	erdtree_mat.emission_enabled = true
	erdtree_mat.emission = Color(0.88, 0.62, 0.20)
	erdtree_mat.emission_energy_multiplier = 0.85

	var monolith_angles := [-2.35, -1.92, -1.57, -1.18, -0.78, 2.45, 0.72]
	for mi_idx in monolith_angles.size():
		var ang: float = monolith_angles[mi_idx]
		var is_erdtree := (mi_idx == 2)
		var dist := 118.0 if is_erdtree else 76.0
		var mh := 64.0 if is_erdtree else rng.randf_range(14.0, 26.0)
		var mw := 3.6 if is_erdtree else rng.randf_range(1.2, 2.1)

		var mono := MeshInstance3D.new()
		var m_cyl := CylinderMesh.new()
		m_cyl.top_radius = mw * 0.22
		m_cyl.bottom_radius = mw
		m_cyl.height = mh
		m_cyl.radial_segments = 10
		mono.mesh = m_cyl
		mono.position = Vector3(cos(ang) * dist, mh * 0.45 - 3.0, sin(ang) * dist)
		mono.material_override = erdtree_mat if is_erdtree else obelisk_mat
		arena.add_child(mono)

		if is_erdtree:
			var canopy := MeshInstance3D.new()
			var c_sp := SphereMesh.new()
			c_sp.radius = 18.0
			c_sp.height = 24.0
			c_sp.radial_segments = 16
			c_sp.rings = 10
			canopy.mesh = c_sp
			canopy.position = Vector3(cos(ang) * dist, mh * 0.86, sin(ang) * dist)
			var canopy_mat := StandardMaterial3D.new()
			canopy_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			canopy_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			canopy_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			canopy_mat.albedo_color = Color(0.82, 0.56, 0.16, 0.14)
			canopy_mat.emission_enabled = true
			canopy_mat.emission = Color(0.92, 0.66, 0.22)
			canopy_mat.emission_energy_multiplier = 0.95
			canopy.material_override = canopy_mat
			arena.add_child(canopy)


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


func _build_dummies() -> void:
	var mlib = load(MESHES_PATH) if ResourceLoader.exists(MESHES_PATH) else null

	var caster := Node3D.new()
	caster.name = "TarnishedCaster"
	caster.position = Vector3(0.0, 0.0, 0.0)
	add_child(caster)
	if mlib != null and mlib.has_method("build_tarnished_dummy"):
		mlib.build_tarnished_dummy(caster)
	else:
		_build_tarnished_fallback(caster, false)

	var enemy := Node3D.new()
	enemy.name = "ArenaEnemyDummy"
	enemy.position = Vector3(3.2, 0.0, 0.0)
	enemy.rotation.y = PI
	add_child(enemy)
	if mlib != null and mlib.has_method("build_tarnished_dummy"):
		mlib.build_tarnished_dummy(enemy)
	else:
		_build_tarnished_fallback(enemy, true)


func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "ArenaCamera"
	_cam.fov = 52.0
	_cam.near = 0.08
	_cam.far = 260.0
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
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	_hud_layer.add_child(margin)

	_hud_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.045, 0.048, 0.78)
	sb.border_color = Color(0.68, 0.52, 0.24, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_hud_panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(_hud_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_hud_panel.add_child(vb)

	_hud_title = Label.new()
	_hud_title.add_theme_font_size_override("font_size", 18)
	_hud_title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.62))
	vb.add_child(_hud_title)

	_hud_meta = Label.new()
	_hud_meta.add_theme_font_size_override("font_size", 13)
	_hud_meta.add_theme_color_override("font_color", Color(0.80, 0.76, 0.70))
	vb.add_child(_hud_meta)

	_hud_stats = Label.new()
	_hud_stats.add_theme_font_size_override("font_size", 13)
	_hud_stats.add_theme_color_override("font_color", Color(0.68, 0.88, 0.84))
	vb.add_child(_hud_stats)

	var bot_margin := MarginContainer.new()
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.add_theme_constant_override("margin_left", 16)
	bot_margin.add_theme_constant_override("margin_bottom", 12)
	_hud_layer.add_child(bot_margin)

	_hud_controls = Label.new()
	_hud_controls.add_theme_font_size_override("font_size", 12)
	_hud_controls.add_theme_color_override("font_color", Color(0.74, 0.70, 0.64, 0.88))
	_hud_controls.text = "[Left/Right/Space] Prev/Next   [Tab] Category   [A] All-244 Arena Stress   [N] Native/GDScript   [R] Replay   [Drag/Wheel] Orbit/Zoom"
	bot_margin.add_child(_hud_controls)

	if _capture_no_hud:
		_hud_layer.visible = false
	elif _capture_mode:
		_hud_controls.visible = false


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


func _process(delta: float) -> void:
	if _capture_mode or _manager == null:
		return

	var dt := minf(delta, 0.05)
	_shake_phase += dt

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
