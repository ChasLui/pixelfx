extends RefCounted

const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")

static func create_all() -> Array[ShaderMaterial]:
	var mats: Array[ShaderMaterial] = []
	mats.resize(SCHEMA.BATCH_COUNT)
	mats[SCHEMA.BATCH_PARTICLE_ADD] = _make(_SHADER_PARTICLE_ADD, 6)
	mats[SCHEMA.BATCH_PARTICLE_ALPHA] = _make(_SHADER_PARTICLE_ALPHA, 2)
	mats[SCHEMA.BATCH_SLASH_RIBBON] = _make(_SHADER_SLASH_RIBBON, 3)
	mats[SCHEMA.BATCH_SHELL_ADD] = _make(_SHADER_SHELL_ADD, 5)
	mats[SCHEMA.BATCH_SHELL_SOLID] = _make(_SHADER_SHELL_SOLID, 0)
	mats[SCHEMA.BATCH_BEAM_CYL] = _make(_SHADER_BEAM_CYL, 4)
	mats[SCHEMA.BATCH_GROUND_DECAL] = _make(_SHADER_GROUND_DECAL, 1)
	return mats

static func _make(code: String, priority: int = 0) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = priority
	return mat

# Batch 0: PARTICLE_ADD (Orbs, Streaks, Elden Cross-Flares, Runes, Frost Stars)
const _SHADER_PARTICLE_ADD := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

varying vec4 v_color;
varying vec4 v_custom;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	vec3 bx = MODEL_MATRIX[0].xyz;
	vec3 by = MODEL_MATRIX[1].xyz;
	vec3 bz = MODEL_MATRIX[2].xyz;
	float sx = length(bx);
	float sy = length(by);
	float sz = max(length(bz), 0.001);

	vec2 right2 = vec2(1.0, 0.0);
	vec2 up2 = vec2(0.0, 1.0);
	if (abs(bx.z) < 0.0005 && abs(by.z) < 0.0005) {
		if (sx > 0.0001) {
			right2 = bx.xy / sx;
		}
		if (sy > 0.0001) {
			up2 = by.xy / sy;
		}
	} else {
		vec2 vy = (VIEW_MATRIX * vec4(by, 0.0)).xy;
		float lvy = length(vy);
		if (lvy > 0.0005) {
			up2 = vy / lvy;
			right2 = vec2(up2.y, -up2.x);
		}
	}

	vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
	vec3 cam_f = INV_VIEW_MATRIX[2].xyz;
	vec3 wr = (cam_r * right2.x + cam_u * right2.y) * sx;
	vec3 wu = (cam_r * up2.x + cam_u * up2.y) * sy;
	vec3 wf = cam_f * sz;

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(wr, 0.0),
		vec4(wu, 0.0),
		vec4(wf, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	int style = int(floor(v_custom.y + 0.5));
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.25);

	float mask = 0.0;
	float hot = 0.0;

	if (style == 1) {
		// Velocity-stretched razor spark / ember streak along +Y
		float core_x = exp(-p.x * p.x * 26.0);
		float halo_x = exp(-p.x * p.x * 6.0);
		float taper = smoothstep(-1.0, -0.15, p.y) * smoothstep(1.0, 0.25, p.y);
		float dy_tip = p.y - 0.18;
		float tip = exp(-(dy_tip * dy_tip) * 5.0);
		mask = (core_x * 1.15 + halo_x * 0.42) * taper;
		hot = core_x * tip * taper;
	} else if (style == 2) {
		// 4-point Elden Ring golden cross-flare
		float h_arm = exp(-abs(p.y) * 16.0) * exp(-abs(p.x) * 2.2);
		float v_arm = exp(-abs(p.x) * 16.0) * exp(-abs(p.y) * 2.2);
		vec2 dp = vec2(p.x + p.y, p.x - p.y) * 0.7071;
		float diag = (exp(-abs(dp.y) * 22.0) * exp(-abs(dp.x) * 4.5)
			+ exp(-abs(dp.x) * 22.0) * exp(-abs(dp.y) * 4.5)) * 0.42;
		float core = exp(-r * r * 14.0);
		float halo = exp(-r * r * 3.8) * 0.35;
		mask = (h_arm + v_arm + diag + core + halo) * smoothstep(1.0, 0.78, r);
		hot = clamp(core * 1.1 + (h_arm + v_arm) * 0.55, 0.0, 1.0);
	} else if (style == 3) {
		// Engraved rune diamond mote
		float d = abs(p.x) + abs(p.y);
		float outer = smoothstep(0.92, 0.76, d);
		float rim = smoothstep(0.14, 0.02, abs(d - 0.62)) * 1.25;
		float inner = smoothstep(0.08, 0.015, abs(d - 0.30)) * 0.85;
		float cross_g = (smoothstep(0.07, 0.015, abs(p.x)) + smoothstep(0.07, 0.015, abs(p.y))) * smoothstep(0.65, 0.1, d) * 0.65;
		float glow = exp(-d * d * 4.5) * 0.55;
		mask = (rim + inner + cross_g + glow) * outer;
		hot = clamp(rim * 0.75 + exp(-r * r * 18.0), 0.0, 1.0);
	} else if (style == 7) {
		// 6-point crystalline frost star
		float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
		float rays = pow(max(0.0, cos(ang * 3.0)), 8.0);
		float needles = rays * exp(-r * 2.8) * 1.15;
		float hex_r = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866);
		float hex_rim = smoothstep(0.08, 0.015, abs(hex_r - 0.38)) * 0.9;
		float core = exp(-r * r * 16.0);
		mask = (needles + hex_rim + core + exp(-r * r * 4.2) * 0.35) * smoothstep(1.0, 0.82, r);
		hot = clamp(core + needles * 0.65, 0.0, 1.0);
	} else {
		// Style 0 (default): hot radial orb with incandescent pinpoint core
		float core = exp(-r * r * 18.0);
		float mid = exp(-r * r * 5.2) * 0.78;
		float aura = pow(max(0.0, 1.0 - r), 2.4) * 0.38;
		float shimmer = 0.92 + 0.08 * sin(age * 16.0 + r * 8.0);
		mask = (core + mid + aura) * shimmer * smoothstep(1.0, 0.88, r);
		hot = core;
	}

	float a = clamp(mask * v_color.a, 0.0, 1.0);
	if (a < 0.002) {
		discard;
	}
	float gain = 0.55 + log2(1.0 + hdr) * 0.72;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float core_w = pow(clamp(hot, 0.0, 1.0), 2.8) * 0.45;
	vec3 col = mix(lin_rgb, vec3(1.0, 0.96, 0.86), core_w);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""

# Batch 1: PARTICLE_ALPHA (Smoke, Ash/Leaves, Blood Splatter, Frost Vapour)
const _SHADER_PARTICLE_ALPHA := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

varying vec4 v_color;
varying vec4 v_custom;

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
	float amp = 0.54;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = p * 2.07 + vec2(11.3, 7.1);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	vec3 bx = MODEL_MATRIX[0].xyz;
	vec3 by = MODEL_MATRIX[1].xyz;
	vec3 bz = MODEL_MATRIX[2].xyz;
	float sx = length(bx);
	float sy = length(by);
	float sz = max(length(bz), 0.001);

	vec2 right2 = vec2(1.0, 0.0);
	vec2 up2 = vec2(0.0, 1.0);
	if (abs(bx.z) < 0.0005 && abs(by.z) < 0.0005) {
		if (sx > 0.0001) {
			right2 = bx.xy / sx;
		}
		if (sy > 0.0001) {
			up2 = by.xy / sy;
		}
	} else {
		vec2 vy = (VIEW_MATRIX * vec4(by, 0.0)).xy;
		float lvy = length(vy);
		if (lvy > 0.0005) {
			up2 = vy / lvy;
			right2 = vec2(up2.y, -up2.x);
		}
	}

	vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
	vec3 cam_f = INV_VIEW_MATRIX[2].xyz;
	vec3 wr = (cam_r * right2.x + cam_u * right2.y) * sx;
	vec3 wu = (cam_r * up2.x + cam_u * up2.y) * sy;
	vec3 wf = cam_f * sz;

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(wr, 0.0),
		vec4(wu, 0.0),
		vec4(wf, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);

	float n = fbm(p * 2.6 + vec2(age * 0.9, -age * 1.4));
	float mask = 0.0;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 col = lin_rgb;

	if (style == 5) {
		// Floating ash flake / Erdtree leaf
		vec2 q = p;
		float leaf = length(vec2(q.x * 1.45, q.y * 0.85)) + (n - 0.5) * 0.35;
		mask = smoothstep(0.72, 0.42, leaf);
		float edge_ember = smoothstep(0.42, 0.68, leaf) * mask;
		col = lin_rgb * (0.85 + 0.45 * n) + lin_rgb * edge_ember * max(0.0, hdr - 0.8);
	} else if (style == 6) {
		// Crimson blood splash drop + micro-spatter
		float d_main = length(p * vec2(1.15, 0.88) + vec2(0.0, 0.08)) + (n - 0.5) * 0.28;
		float d_sat1 = length(p - vec2(0.42, 0.36)) * 2.6;
		float d_sat2 = length(p - vec2(-0.38, 0.45)) * 3.1;
		float shape = min(d_main, min(d_sat1, d_sat2));
		mask = smoothstep(0.68, 0.46, shape) * smoothstep(1.0, 0.82, r);
		float sheen = smoothstep(0.45, 0.15, length(p - vec2(-0.14, 0.18)));
		col = lin_rgb * (0.48 + 0.55 * n) + lin_rgb * sheen * hdr * 0.45;
	} else if (style == 7) {
		// Glacial frost vapour
		float cloud = (1.0 - r * r) * (0.55 + 0.75 * n);
		float erode = smoothstep(age * 0.55, age * 0.55 + 0.42, cloud);
		mask = erode * smoothstep(1.0, 0.70, r);
		float sparkle = smoothstep(0.76, 0.88, fbm(p * 7.5 + vec2(age * 2.0)));
		col = lin_rgb * (0.75 + 0.35 * n) + vec3(0.75, 0.92, 1.0) * sparkle * hdr * 0.7;
	} else {
		// Style 4 (default): dense dark-coal billowing smoke with subtle ember rim
		float radial = smoothstep(1.0, 0.18, r);
		float cloud = radial * (0.42 + 0.88 * n);
		float thresh = 0.14 + age * 0.52;
		mask = smoothstep(thresh, thresh + 0.34, cloud);
		float rim = smoothstep(thresh + 0.22, thresh + 0.02, cloud) * mask;
		float core_shade = 0.55 + 0.45 * clamp(n + 0.2 - r * 0.3, 0.0, 1.0);
		col = lin_rgb * core_shade + lin_rgb * rim * clamp(hdr - 0.6, 0.0, 2.5) * 0.55;
	}

	float a = clamp(mask * v_color.a, 0.0, 0.96);
	if (a < 0.004) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
"""

# Batch 2: SLASH_RIBBON (Curved Crescent Slash + Destined Death / Blackflame Dark Core)
const _SHADER_SLASH_RIBBON := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

varying vec4 v_color;
varying vec4 v_custom;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float sweep = clamp(v_custom.x, 0.0, 1.0);
	float tail_param = v_custom.y > 0.02 ? v_custom.y : 0.48;
	float hdr = max(v_custom.z, 1.0);
	bool dark_core = v_custom.w < -0.5;
	float turb = dark_core ? 0.35 : clamp(v_custom.w, 0.0, 1.5);

	float tail_len = clamp(tail_param * 1.45 + 0.22, 0.35, 1.25);
	float head = sweep * (1.0 + tail_len * 0.55) + 0.10;
	float along = (u - (head - tail_len)) / tail_len;

	float n1 = vnoise(vec2(u * 10.0 - sweep * 5.0, v * 4.2));
	float n2 = vnoise(vec2(u * 22.0 - sweep * 9.0, v * 8.0));
	float streak = n1 * 0.65 + n2 * 0.35;

	float lead_mask = smoothstep(1.03, 0.90, along);
	float trail_mask = smoothstep(-0.05, 0.52, along - (1.0 - v) * 0.24 - (streak - 0.5) * (0.28 + turb * 0.22));
	float tip_fade = smoothstep(0.0, 0.07, u) * smoothstep(1.0, 0.93, u);

	// Razor outer crescent rim (v near 1.0) + ragged inner wake
	float outer_edge = smoothstep(0.70, 0.95, v) * smoothstep(1.0, 0.965, v);
	float body = smoothstep(0.06 + (1.0 - along) * 0.30, 0.80, v + (streak - 0.45) * 0.34);
	float wake_embers = smoothstep(0.70, 0.90, n2) * smoothstep(0.02, 0.45, v) * smoothstep(0.85, 0.25, v);

	float shape = (body * 0.78 + outer_edge * 1.25 + wake_embers * 0.65) * lead_mask * trail_mask * tip_fade;
	float a = clamp(shape * v_color.a, 0.0, 1.0);
	if (a < 0.004) {
		discard;
	}

	vec3 col;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float gain = 0.60 + log2(1.0 + hdr) * 0.72;
	if (dark_core) {
		// Obsidian void core with scorching Destined Death / Blackflame rim
		float core_zone = smoothstep(0.16, 0.48, v) * smoothstep(0.86, 0.56, v) * smoothstep(0.12, 0.62, along);
		float rim_fire = clamp(outer_edge * 1.45 + wake_embers * 1.05 + smoothstep(0.62, 0.85, streak) * 0.40, 0.0, 1.6);
		vec3 obsidian = vec3(0.008, 0.003, 0.012);
		vec3 blaze = mix(lin_rgb, vec3(1.0, 0.90, 0.84), pow(outer_edge, 2.6) * 0.36) * gain * 1.35;
		col = mix(blaze * rim_fire, obsidian, clamp(core_zone * (1.0 - outer_edge * 0.88), 0.0, 0.96));
		a = clamp(max(a, core_zone * lead_mask * trail_mask * tip_fade * 0.94 * v_color.a), 0.0, 0.98);
	} else {
		float hot = clamp(outer_edge * 0.88 + wake_embers * 0.35, 0.0, 1.0);
		vec3 base = mix(lin_rgb * (0.72 + 0.52 * streak), vec3(1.0, 0.97, 0.90), pow(hot, 3.0) * 0.38);
		col = base * gain * (0.70 + outer_edge * 0.90 + wake_embers * 0.40);
	}

	ALBEDO = col;
	ALPHA = a;
}
"""

# Batch 3: SHELL_ADD (Expanding Shock Domes, Barriers, Plasma Spheres)
const _SHADER_SHELL_ADD := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_local;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
	v_local = VERTEX;

	float age = v_custom.x;
	float turb = clamp(v_custom.w, 0.0, 1.6);
	float phase = age * 9.0 + TIME * 3.5;
	float wave = sin(VERTEX.x * 5.0 + phase) * cos(VERTEX.y * 5.0 - phase * 0.8) * sin(VERTEX.z * 5.0 + phase * 0.6);
	VERTEX += NORMAL * (wave * turb * 0.14);
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.8);

	vec2 suv = vec2(UV.x * 6.0, UV.y * 4.0 - age * 2.2);
	float n1 = vnoise(suv);
	float n2 = vnoise(suv * 2.3 + vec2(age * 3.0, -age * 4.0));
	float plasma = n1 * 0.6 + n2 * 0.4;
	float veins = pow(clamp(1.0 - abs(plasma * 2.0 - 1.0), 0.0, 1.0), 3.6);

	float flash = smoothstep(0.16, 0.0, age) * 0.14;
	float pattern = fresnel * 0.95 + veins * (0.14 + 0.34 * fresnel) + flash * (0.15 + 0.85 * fresnel);
	if (style == 1) {
		float bands = smoothstep(0.78, 0.98, abs(sin(v_local.y * 14.0 - age * 10.0)));
		pattern += bands * 0.30 * (0.18 + 0.82 * fresnel);
	}
	float erode = smoothstep(age * 0.72, age * 0.72 + 0.32, plasma + fresnel * 0.65);
	float a = clamp(pattern * erode * v_color.a * 0.58, 0.0, 0.62);
	if (a < 0.003) {
		discard;
	}

	float gain = 0.38 + log2(1.0 + hdr) * 0.44;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float hot = clamp(fresnel * 0.68 + veins * 0.32 + flash * 0.5, 0.0, 1.0);
	vec3 col = mix(lin_rgb, vec3(1.0, 0.97, 0.92), pow(hot, 3.8) * 0.22);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""

# Batch 4: SHELL_SOLID (Faceted Crystals, Rocks, Blades, Destined Death Obsidian Cores)
const _SHADER_SHELL_SOLID := """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
	vec3 wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_world_n = normalize(wn + vec3(0.0, 0.0001, 0.0));
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);
	bool dark_core = v_custom.w > 0.5 || style == 1;

	float n = vnoise(UV * vec2(8.0, 10.0) + vec2(age * 0.5));
	// Alpha erosion dissolve as alpha drops below 0.96
	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float cut = 1.0 - v_color.a;
		if (n < cut) {
			discard;
		}
		dissolve_edge = smoothstep(cut + 0.14, cut, n);
	}

	vec3 nrm = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	vec3 key_dir = normalize(vec3(0.45, 0.82, 0.35));
	vec3 fill_dir = normalize(vec3(-0.62, 0.22, -0.75));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.55);

	vec3 view_raw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 view_w = length(view_raw) > 1e-4 ? normalize(view_raw) : vec3(0.0, 0.0, 1.0);
	vec3 half_raw = key_dir + view_w;
	vec3 half_v = length(half_raw) > 1e-4 ? normalize(half_raw) : key_dir;
	float spec = pow(max(dot(nrm, half_v), 0.0), 28.0);

	vec3 col;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float rim_gain = 0.55 + log2(1.0 + hdr) * 0.68;
	if (dark_core) {
		// Obsidian black core (#07040A) with scorching colored Fresnel rim
		vec3 obsidian = vec3(0.008, 0.004, 0.012) + vec3(0.04, 0.03, 0.06) * spec;
		float crack = smoothstep(0.80, 0.94, n) * 0.42;
		vec3 rim = lin_rgb * rim_gain * (pow(max(0.0, 1.0 - ndv), 3.0) * 2.1 + crack + dissolve_edge * 1.8);
		col = obsidian + rim;
	} else if (style == 3) {
		// Weathered dark basalt/earth rock with glowing fissures
		vec3 stone = lin_rgb * (0.24 + 0.52 * ndl + 0.16 * fill) * (0.78 + 0.36 * n);
		float magma = smoothstep(0.76, 0.90, n) * (0.55 + fresnel * 0.8);
		col = stone + lin_rgb * rim_gain * (magma * 0.70 + fresnel * 0.40 + dissolve_edge * 1.4);
	} else if (style == 2) {
		// Forged spectral blade / spike
		float tip_glow = smoothstep(0.45, 1.0, UV.y);
		vec3 metal = lin_rgb * (0.35 + 0.65 * ndl + 0.25 * fill) + vec3(1.0) * spec * 0.85;
		col = metal + lin_rgb * rim_gain * (fresnel * 1.05 + tip_glow * 0.55 + dissolve_edge * 1.5);
	} else {
		// Faceted arcane crystal / shard
		vec3 facet = lin_rgb * (0.30 + 0.62 * ndl + 0.22 * fill) + vec3(1.0, 0.98, 0.96) * spec * 0.85;
		float tip = smoothstep(0.55, 1.0, UV.y) * 0.42;
		col = facet + lin_rgb * rim_gain * (fresnel * 1.15 + tip + dissolve_edge * 1.5);
	}

	ALBEDO = col;
	ALPHA = 1.0;
}
"""

# Batch 5: BEAM_CYL (Pillars, Flames, Tornadoes, Lightning Bolts, Water Jets, Lasers)
const _SHADER_BEAM_CYL := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

varying vec4 v_color;
varying vec4 v_custom;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	float age = v_custom.x;
	int style = int(floor(v_custom.y + 0.5));
	float swirl = v_custom.w;
	float h = UV.y;
	float t = age * 8.0 + TIME * 4.0;

	vec3 pos = VERTEX;
	if (style == 1) {
		// Flame pillar: undulating rising tongues tapering softly at tip
		float taper = mix(1.18, 0.58, h);
		float wob = sin(h * 9.0 - t * 1.8) * 0.14 * h;
		pos.xz = pos.xz * taper + vec2(wob, cos(h * 7.5 - t * 1.5) * 0.12 * h);
	} else if (style == 2) {
		// Tornado funnel: widening cone + helical twist
		float funnel = mix(0.45, 1.65, pow(max(0.0, h), 0.85));
		float ang = h * (3.2 + swirl * 1.2) - t;
		float ca = cos(ang);
		float sa = sin(ang);
		vec2 rxz = vec2(pos.x * ca - pos.z * sa, pos.x * sa + pos.z * ca) * funnel;
		rxz += vec2(sin(h * 5.0 - t), cos(h * 5.0 - t)) * 0.18 * h;
		pos.xz = rxz;
	} else if (style == 3) {
		// Jagged lightning bolt segment
		float j = sin(h * 18.0 + floor(t * 4.0) * 13.7) * 0.22 * sin(h * 3.14159);
		pos.x += j;
		pos.z += cos(h * 15.0 + floor(t * 4.0) * 9.1) * 0.22 * sin(h * 3.14159);
	} else if (style == 4) {
		// Water jet / geyser: cascading swell
		float inv_h = max(0.0, 1.0 - h);
		float flare = 1.0 + 0.28 * (inv_h * inv_h) + 0.12 * sin(h * 12.0 - t * 2.2);
		pos.xz *= flare;
	} else if (style == 5) {
		// Laser: taut beam with crisp high-freq energy pulse
		float pulse = 1.0 + 0.06 * sin(h * 24.0 - t * 6.0);
		pos.xz *= pulse;
	} else {
		// Pillar of grace / light shaft
		float base_flare = 1.0 + 0.22 * pow(max(0.0, 1.0 - h), 2.5);
		pos.xz *= base_flare;
	}
	VERTEX = pos;
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);
	float swirl = v_custom.w;

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge_soft = pow(ndv, 1.75);
	float core_axis = pow(ndv, 2.35);

	float scroll = age * 4.5 + TIME * 2.2;
	float u_twist = UV.x * 6.0 + UV.y * swirl * 1.4;
	float n1 = vnoise(vec2(u_twist, UV.y * 5.0 - scroll));
	float n2 = vnoise(vec2(u_twist * 2.1, UV.y * 11.0 - scroll * 1.7));
	float streaks = n1 * 0.62 + n2 * 0.38;

	float v_fade = smoothstep(0.0, 0.28, UV.y) * smoothstep(1.0, 0.72, UV.y);
	float mask = 0.0;
	float hot = core_axis;
	float alpha_mul = 0.54;

	if (style == 3) {
		// Lightning bolt: searing white-hot axis + electric crackle
		v_fade = smoothstep(0.0, 0.04, UV.y) * smoothstep(1.0, 0.96, UV.y);
		mask = (pow(ndv, 1.15) * 1.05 + smoothstep(0.55, 0.92, n2) * 0.45 * ndv) * v_fade;
		hot = pow(ndv, 1.6);
		alpha_mul = 0.72;
	} else if (style == 5) {
		// Focused arcane laser: crisp core with smooth cylindrical silhouette fade
		v_fade = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.94, UV.y);
		mask = (edge_soft * 1.05 + streaks * 0.35 * pow(ndv, 1.5)) * v_fade;
		hot = pow(ndv, 2.4);
		alpha_mul = 0.64;
	} else if (style == 1) {
		// Rising flame column: volumetric tongues with soft edge & end fade
		float flame = smoothstep(0.24 + UV.y * 0.30, 0.84, streaks + core_axis * 0.50) * core_axis;
		mask = flame * v_fade;
		hot = core_axis * smoothstep(0.38, 0.95, streaks);
		alpha_mul = 0.58;
	} else if (style == 2) {
		// Tornado funnel: swirling translucent vortex
		v_fade = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.76, UV.y);
		mask = (edge_soft * 0.48 + streaks * 0.68 * edge_soft) * v_fade;
		hot = core_axis * (0.45 + 0.45 * streaks);
		alpha_mul = 0.56;
	} else {
		// BEAM_PILLAR (0) / BEAM_WATER (4): soft ethereal light shaft / cascading spray
		mask = (core_axis * 0.55 + streaks * 0.62 * core_axis) * v_fade;
		hot = core_axis * (0.40 + 0.45 * streaks);
		alpha_mul = 0.48;
	}

	float a = clamp(mask * v_color.a * alpha_mul, 0.0, 0.72);
	if (a < 0.003) {
		discard;
	}
	float gain = (style == 3)
		? (0.52 + log2(1.0 + hdr) * 0.62)
		: (0.42 + log2(1.0 + hdr) * 0.48);
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 col = mix(lin_rgb, vec3(1.0, 0.96, 0.88), pow(clamp(hot, 0.0, 1.0), 3.6) * 0.26);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""

# Batch 6: GROUND_DECAL (8 Procedural Polar-SDF Elden Ring Ground Patterns)
const _SHADER_GROUND_DECAL := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

varying vec4 v_color;
varying vec4 v_custom;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float sd_hex_grid(vec2 p) {
	vec2 r = vec2(1.0, 1.73205);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float d = max(abs(gv.x), abs(gv.x) * 0.5 + abs(gv.y) * 0.866025);
	return 0.5 - d;
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);
	float outer_clip = smoothstep(1.0, 0.90, r);

	float mask = 0.0;
	float hot = 0.0;

	if (style == 0) {
		// 0: Soft HDR ground glow pool (subtle chromatic floor bounce so runes stay crisp)
		mask = exp(-r * r * 5.2) * 0.34 * outer_clip;
		hot = exp(-r * r * 14.0) * 0.20;
	} else if (style == 1) {
		// 1: Erdtree double concentric rune circle with rotating geometric arcs & ticks
		float ring1 = smoothstep(0.032, 0.008, abs(r - 0.90));
		float ring2 = smoothstep(0.028, 0.007, abs(r - 0.74));
		float ring3 = smoothstep(0.024, 0.006, abs(r - 0.44));
		// Rotating ticks between ring1 & ring2
		float a1 = ang + age * 1.4;
		float ticks = smoothstep(0.86, 0.98, cos(a1 * 12.0)) * smoothstep(0.73, 0.76, r) * smoothstep(0.91, 0.88, r);
		// Counter-rotating rune dashes
		float a2 = ang - age * 2.0;
		float dashes = smoothstep(0.35, 0.85, sin(a2 * 6.0)) * smoothstep(0.030, 0.008, abs(r - 0.82));
		// Inscribed 6-point sacred seal star
		float s1 = abs(cos(a1 * 3.0)) * 0.22 + 0.50;
		float star = smoothstep(0.026, 0.006, abs(r - s1)) * smoothstep(0.75, 0.40, r);
		// 4 cardinal cross lines
		float cross_l = (smoothstep(0.022, 0.005, abs(p.x)) + smoothstep(0.022, 0.005, abs(p.y))) * smoothstep(0.90, 0.84, r) * smoothstep(0.18, 0.24, r) * 0.55;
		float core_glow = exp(-r * r * 5.5) * 0.32;
		mask = (ring1 * 1.15 + ring2 * 0.95 + ring3 * 0.85 + ticks * 0.9 + dashes * 0.85 + star * 0.9 + cross_l + core_glow) * outer_clip;
		hot = clamp((ring1 + star + ticks) * 0.55, 0.0, 1.0);
	} else if (style == 2) {
		// 2: Sharp expanding shockwave ring + radial speed streaks
		float main_r = smoothstep(0.09, 0.015, abs(r - 0.84));
		float echo_r = smoothstep(0.06, 0.012, abs(r - 0.62)) * 0.55;
		float streaks = smoothstep(0.62, 0.95, vnoise(vec2(ang * 5.0, r * 4.0 - age * 3.0))) * smoothstep(0.35, 0.84, r) * smoothstep(0.94, 0.80, r);
		mask = (main_r * 1.25 + echo_r + streaks * 0.65) * outer_clip;
		hot = main_r * 0.85;
	} else if (style == 3) {
		// 3: Molten volcanic / basalt radial fissure cracks
		float warp = (vnoise(p * 4.5) - 0.5) * 0.45;
		float sector = abs(sin((ang + warp) * 5.0));
		float crack1 = smoothstep(0.11, 0.015, sector) * smoothstep(0.04, 0.16, r) * smoothstep(0.96, 0.52, r);
		float sector2 = abs(sin((ang * 9.0 - warp * 2.0 + 1.1)));
		float crack2 = smoothstep(0.09, 0.015, sector2) * smoothstep(0.20, 0.35, r) * smoothstep(0.92, 0.48, r) * 0.7;
		float crater = exp(-r * r * 10.0) * 0.95;
		float ember_ring = smoothstep(0.07, 0.015, abs(r - 0.42 + warp * 0.15)) * 0.6;
		mask = (crack1 * 1.25 + crack2 + crater + ember_ring) * outer_clip;
		hot = clamp(crack1 * 0.8 + crater * 0.75, 0.0, 1.0);
	} else if (style == 4) {
		// 4: Frostbite 6-point crystalline rime star
		float a6 = mod(ang + 3.1415926, 1.0471975) - 0.5235987;
		vec2 rp = vec2(cos(a6), abs(sin(a6))) * r;
		float spine = smoothstep(0.032, 0.006, rp.y) * smoothstep(0.92, 0.10, rp.x);
		float barb1 = smoothstep(0.025, 0.006, abs(rp.y - (rp.x - 0.30) * 0.65)) * smoothstep(0.28, 0.34, rp.x) * smoothstep(0.68, 0.58, rp.x);
		float barb2 = smoothstep(0.022, 0.006, abs(rp.y - (rp.x - 0.56) * 0.65)) * smoothstep(0.54, 0.60, rp.x) * smoothstep(0.86, 0.76, rp.x);
		float hex_d = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866);
		float hex_ring = smoothstep(0.028, 0.007, abs(hex_d - 0.42));
		float rime = vnoise(p * 9.0) * exp(-r * r * 3.5) * 0.45;
		mask = (spine * 1.2 + barb1 * 0.9 + barb2 * 0.8 + hex_ring + rime) * outer_clip;
		hot = clamp((spine + hex_ring) * 0.75, 0.0, 1.0);
	} else if (style == 5) {
		// 5: Concentric water ripples
		float wave = 0.5 + 0.5 * sin(r * 26.0 - age * 14.0);
		float crests = pow(max(0.0, wave), 3.2) * smoothstep(0.04, 0.16, r) * smoothstep(0.98, 0.25, r);
		float ring_out = smoothstep(0.045, 0.01, abs(r - 0.86)) * 0.7;
		mask = (crests * 1.05 + ring_out) * outer_clip;
		hot = crests * 0.65;
	} else if (style == 6) {
		// 6: Abyssal / Scarlet Rot pulsing organic sigil
		float n1 = vnoise(p * 3.8 + vec2(cos(age * 4.0), sin(age * 4.0)) * 0.6);
		float n2 = vnoise(p * 8.0 - vec2(age * 1.5));
		float warp_r = r + (n1 - 0.5) * 0.26;
		float tendrils = smoothstep(0.10, 0.015, abs(sin((ang + n1 * 2.2) * 4.0))) * smoothstep(0.95, 0.20, r);
		float ring = smoothstep(0.05, 0.01, abs(warp_r - 0.66));
		float spores = smoothstep(0.72, 0.90, n2) * smoothstep(0.95, 0.15, r);
		mask = (tendrils * 0.95 + ring * 1.1 + spores * 0.75 + exp(-r * r * 5.0) * 0.4) * outer_clip;
		hot = clamp(ring * 0.65 + spores * 0.6, 0.0, 1.0);
	} else {
		// 7: Holographic hex scan grid
		float hd = sd_hex_grid(p * 5.2);
		float grid = smoothstep(0.065, 0.015, hd) * smoothstep(0.94, 0.35, r);
		float scan = smoothstep(0.06, 0.01, abs(r - fract(age * 1.5) * 0.92));
		float outer = smoothstep(0.03, 0.008, abs(r - 0.90));
		mask = (grid * 0.85 + scan * 1.2 + outer * 1.1) * outer_clip;
		hot = clamp(scan * 0.85 + outer * 0.6, 0.0, 1.0);
	}

	float a = clamp(mask * v_color.a * 0.84, 0.0, 0.92);
	if (a < 0.003) {
		discard;
	}
	float gain = 0.58 + log2(1.0 + hdr) * 0.70;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 col = mix(lin_rgb, vec3(1.0, 0.96, 0.88), pow(clamp(hot, 0.0, 1.0), 3.2) * 0.28);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""
