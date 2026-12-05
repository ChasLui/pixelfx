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

# Batch 0: PARTICLE_ADD (Blackbody Orbs, Comet Streaks, Anamorphic Cross-Flares, Sacred Runes, Dendritic Frost Stars)
const _SHADER_PARTICLE_ADD := """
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

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.05 + vec2(7.3, 13.1);
		a *= 0.48;
	}
	return v;
}

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

vec3 blackbody_ramp(vec3 lin_rgb, float heat, float hot) {
	float h = clamp(heat, 0.0, 1.0);
	float cool_bias = smoothstep(0.08, 0.48, lin_rgb.b - lin_rgb.r);
	vec3 deep = pow(max(lin_rgb, vec3(0.0)), vec3(1.22)) * 0.88;
	vec3 warm_shift = lin_rgb * vec3(1.16, 1.02, 0.80) + vec3(0.08, 0.03, 0.0) * dot(lin_rgb, vec3(0.55, 0.35, 0.10));
	vec3 cool_shift = lin_rgb * vec3(0.86, 1.06, 1.18) + vec3(0.0, 0.04, 0.08) * lin_rgb.b;
	vec3 mid_col = mix(warm_shift, cool_shift, cool_bias);
	vec3 body = mix(deep, mid_col, smoothstep(0.04, 0.72, h));
	vec3 incand = mix(vec3(1.0, 0.95, 0.82), vec3(0.92, 0.98, 1.0), cool_bias);
	float cw = pow(clamp(hot, 0.0, 1.0), 2.5) * 0.62;
	return mix(body, incand, cw);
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
	int style = int(floor(v_custom.y + 0.5));
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.25);

	float mask = 0.0;
	float heat = 0.0;
	float hot = 0.0;
	vec3 chroma_mod = vec3(1.0);

	if (style == 1) {
		// Velocity-stretched comet streak with domain-warped crackling ember tail + bright leading head
		float tail_w = smoothstep(0.32, -0.88, p.y);
		float n_warp = vnoise(vec2(p.y * 7.5 - age * 14.0, p.x * 4.5));
		float px = p.x + (n_warp - 0.5) * 0.22 * tail_w;
		float sharpness = mix(42.0, 17.0, smoothstep(-0.85, 0.42, p.y));
		float core_x = exp(-px * px * sharpness);
		float halo_x = exp(-px * px * 7.2);
		float n_crackle = fbm2(vec2(p.y * 12.0 - age * 18.0, px * 6.5));
		float ember_break = smoothstep(0.24, 0.78, n_crackle + smoothstep(-0.78, 0.18, p.y) * 0.52);
		float taper = smoothstep(-1.0, -0.08, p.y) * smoothstep(1.0, 0.26, p.y);
		float dy_head = p.y - 0.26;
		float head = exp(-(p.x * p.x * 24.0 + dy_head * dy_head * 10.5));
		float body_m = (core_x * 1.25 + halo_x * 0.40) * mix(1.0, ember_break, tail_w * 0.85);
		mask = (body_m + head * 0.92) * taper;
		heat = clamp(core_x * 0.80 + head * 0.95 + n_crackle * 0.25, 0.0, 1.0);
		hot = clamp(head * 1.05 + core_x * exp(-dy_head * dy_head * 4.5) * 0.82, 0.0, 1.0);
	} else if (style == 2) {
		// Soulsborne parry / Site of Grace anamorphic cross-flare with chromatic edge split
		float h_needle = exp(-abs(p.y) * 28.0) * exp(-abs(p.x) * 1.75) * 1.38;
		float h_anam = exp(-abs(p.y) * 9.5) * exp(-abs(p.x) * 2.6) * 0.34;
		float v_needle = exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 2.55) * 1.08;
		vec2 dp = vec2(p.x + p.y, p.x - p.y) * 0.70710678;
		float diag = (exp(-abs(dp.y) * 34.0) * exp(-abs(dp.x) * 4.8)
			+ exp(-abs(dp.x) * 34.0) * exp(-abs(dp.y) * 4.8)) * 0.46;
		float ring_out = smoothstep(0.032, 0.005, abs(r - 0.46)) * 0.56;
		float ring_in = smoothstep(0.022, 0.004, abs(r - 0.22)) * 0.28;
		float core = exp(-r * r * 24.0) * 1.32;
		float halo = exp(-r * r * 4.2) * 0.26;
		float clip_r = smoothstep(1.0, 0.80, r);
		mask = (h_needle + h_anam + v_needle + diag + ring_out + ring_in + core + halo) * clip_r;
		heat = clamp(core + (h_needle + v_needle) * 0.65 + ring_out * 0.5, 0.0, 1.0);
		hot = clamp(core * 1.10 + (h_needle + v_needle) * 0.52, 0.0, 1.0);
		// Subtle warm anamorphic chromatic split on outer needles & halo ring
		float edge_r = smoothstep(0.18, 0.78, r);
		chroma_mod = mix(vec3(1.0), vec3(1.16, 0.99, 0.84), edge_r * 0.55);
		float r_shift = smoothstep(0.030, 0.005, abs(r - 0.48)) * 0.35;
		float b_shift = smoothstep(0.030, 0.005, abs(r - 0.44)) * 0.35;
		chroma_mod += vec3(r_shift, 0.0, b_shift);
	} else if (style == 3) {
		// Intricate rotating Elden Ring / Carian micro-glyph
		float rot_a = age * 2.4;
		vec2 rp1 = rot2(p, rot_a);
		vec2 rp2 = rot2(p, -rot_a * 1.35);
		float ang1 = r > 1e-5 ? atan(rp1.y, rp1.x) : 0.0;
		float ang2 = r > 1e-5 ? atan(rp2.y, rp2.x) : 0.0;
		float ring_o = smoothstep(0.036, 0.008, abs(r - 0.78)) * 1.15;
		float ring_i = smoothstep(0.030, 0.007, abs(r - 0.52)) * 0.95;
		// Segmented arc runes between concentric rings
		float band = smoothstep(0.54, 0.58, r) * smoothstep(0.76, 0.72, r);
		float seg_arcs = smoothstep(0.25, 0.78, sin(ang2 * 6.0)) * smoothstep(0.032, 0.008, abs(r - 0.65)) * 1.05;
		float ticks = smoothstep(0.76, 0.95, cos(ang1 * 8.0)) * band * 0.85;
		// Inscribed rotated square + diamond (8-point sacred star)
		float sq1 = max(abs(rp1.x), abs(rp1.y));
		vec2 rq45 = rot2(rp1, 0.785398);
		float sq2 = max(abs(rq45.x), abs(rq45.y));
		float star_sq = (smoothstep(0.032, 0.007, abs(sq1 - 0.36)) + smoothstep(0.032, 0.007, abs(sq2 - 0.36))) * 0.85;
		float center_pip = exp(-r * r * 36.0) * 1.35;
		float glow = exp(-r * r * 4.8) * 0.34;
		float clip_r = smoothstep(1.0, 0.86, r);
		mask = (ring_o + ring_i + seg_arcs + ticks + star_sq + center_pip + glow) * clip_r;
		heat = clamp(ring_o * 0.75 + star_sq * 0.7 + center_pip, 0.0, 1.0);
		hot = clamp(center_pip * 1.05 + (ring_o + star_sq) * 0.55, 0.0, 1.0);
	} else if (style == 7) {
		// True 6-fold dendritic crystalline snowflake with branched secondary barbs & hex prism
		float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
		float a6 = abs(mod(ang + 3.1415926, 1.0471975) - 0.5235987);
		vec2 fp = vec2(cos(a6), sin(a6)) * r;
		float spine_w = mix(0.040, 0.014, clamp(fp.x, 0.0, 1.0));
		float spine = smoothstep(spine_w, 0.005, fp.y) * smoothstep(0.92, 0.82, fp.x) * smoothstep(0.0, 0.06, fp.x);
		// Crystallographic 60-degree branched barbs at 3 tiers
		float b1_d = abs((fp.x - 0.28) * 0.866025 - fp.y * 0.5);
		float b1_l = (fp.x - 0.28) * 0.5 + fp.y * 0.866025;
		float barb1 = smoothstep(0.026, 0.005, b1_d) * smoothstep(0.0, 0.04, b1_l) * smoothstep(0.32, 0.24, b1_l);
		float b2_d = abs((fp.x - 0.50) * 0.866025 - fp.y * 0.5);
		float b2_l = (fp.x - 0.50) * 0.5 + fp.y * 0.866025;
		float barb2 = smoothstep(0.024, 0.005, b2_d) * smoothstep(0.0, 0.04, b2_l) * smoothstep(0.24, 0.18, b2_l);
		float b3_d = abs((fp.x - 0.70) * 0.866025 - fp.y * 0.5);
		float b3_l = (fp.x - 0.70) * 0.5 + fp.y * 0.866025;
		float barb3 = smoothstep(0.020, 0.004, b3_d) * smoothstep(0.0, 0.03, b3_l) * smoothstep(0.15, 0.10, b3_l);
		// Inner hexagonal facet prism + icy specular glint
		float hex_r = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866025);
		float hex_rim = smoothstep(0.032, 0.006, abs(hex_r - 0.26)) * 1.05;
		float glint = (0.72 + 0.28 * cos(ang * 6.0 + age * 10.0)) * exp(-r * r * 14.0);
		float core = exp(-r * r * 26.0) * 1.15;
		float aura = exp(-r * r * 4.5) * 0.28;
		mask = (spine * 1.22 + (barb1 + barb2 * 0.92 + barb3 * 0.80) * 0.95 + hex_rim + glint * 0.55 + core + aura) * smoothstep(1.0, 0.86, r);
		heat = clamp(spine * 0.8 + hex_rim * 0.75 + core, 0.0, 1.0);
		hot = clamp(core + glint * 0.75 + spine * 0.55, 0.0, 1.0);
	} else {
		// Style 0 (default): turbulent flickering cinder plasma + pinpoint core + chromatic aura + sparkle cross
		float n = fbm2(p * 3.1 + vec2(age * 2.5, -age * 3.8));
		float rw = r + (n - 0.5) * 0.22 * smoothstep(0.06, 0.58, r);
		float core = exp(-r * r * 26.0) * 1.25;
		float plasma = exp(-rw * rw * 5.8) * (0.64 + 0.52 * n);
		float aura = pow(max(0.0, 1.0 - r), 2.5) * 0.34;
		float spark_x = exp(-abs(p.y) * 26.0) * exp(-abs(p.x) * 4.6);
		float spark_y = exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 4.6);
		float sparkle = (spark_x + spark_y) * 0.26 * (0.72 + 0.28 * sin(age * 22.0 + n * 6.0));
		float flicker = 0.90 + 0.14 * sin(age * 18.0 + n * 9.0);
		mask = (core + plasma + aura + sparkle) * flicker * smoothstep(1.0, 0.86, r);
		heat = clamp(core * 0.95 + plasma * 0.85, 0.0, 1.0);
		hot = clamp(core * 1.05 + sparkle * 0.75, 0.0, 1.0);
		chroma_mod = mix(vec3(1.0), vec3(1.10, 0.97, 0.88), smoothstep(0.25, 0.85, r) * 0.35);
	}

	float a = clamp(mask * v_color.a, 0.0, 1.0);
	if (a < 0.002) {
		discard;
	}
	float gain = 0.55 + log2(1.0 + hdr) * 0.72;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 col = blackbody_ramp(lin_rgb, heat, hot) * chroma_mod;
	ALBEDO = col * gain;
	ALPHA = a;
}
"""

# Batch 1: PARTICLE_ALPHA (Soft Depth-Faded 5-Octave Self-Shadowed Smoke, Erdtree Leaves, Arterial Blood, Glacial Vapour)
const _SHADER_PARTICLE_ALPHA := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec4 v_color;
varying vec4 v_custom;
varying vec2 v_light2;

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

float fbm5(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	mat2 m = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		v += amp * vnoise(p);
		p = m * p * 2.04 + vec2(11.3, 7.1);
		amp *= 0.50;
	}
	return v;
}

float warped_cloud(vec2 p, float age) {
	vec2 drift = vec2(age * 0.75, -age * 1.15);
	vec2 q = vec2(
		vnoise(p * 1.45 + drift),
		vnoise(p * 1.45 - drift * 0.8 + vec2(5.2, 1.3))
	);
	float f = fbm5(p * 2.25 + (q - 0.5) * 1.15 + drift * 0.6);
	float billow = 1.0 - abs(f * 2.0 - 1.0);
	return mix(f, billow, 0.32);
}

float linearize_depth(float raw_depth, vec2 screen_uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 vp = inv_proj * vec4(ndc, 1.0);
	if (abs(vp.w) < 1e-5) {
		return 1000.0;
	}
	return clamp(-vp.z / vp.w, 0.0, 1000.0);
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

	// Project warm Erdtree key light (0.6, 0.8) into billboard UV space (note quad UV.y=0 is +Y up)
	vec2 key2 = vec2(0.6, 0.8);
	v_light2 = vec2(dot(key2, right2), dot(key2, -up2));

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

	float raw_depth = texture(depth_tex, SCREEN_UV).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_diff = scene_z - frag_z;

	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 col = lin_rgb;
	float mask = 0.0;
	float depth_fade = smoothstep(0.0, 0.55, depth_diff);

	if (style == 5) {
		// Sculpted asymmetric golden Erdtree leaf / charred ash ember with midrib vein & burn-front
		depth_fade = smoothstep(0.0, 0.16, depth_diff);
		float n_leaf = fbm5(p * 3.4 + vec2(age * 0.4, -age * 0.3));
		float curve = sin(p.y * 2.5) * 0.11;
		float lx = p.x - curve;
		float ly = p.y;
		float tip_env = pow(max(0.0, 1.0 - ly * ly * 1.25), 0.70) * (0.48 - 0.10 * ly);
		float serrate = (n_leaf - 0.5) * 0.10;
		float leaf_sdf = abs(lx) - (tip_env + serrate);
		float base_mask = smoothstep(0.07, -0.02, leaf_sdf) * smoothstep(0.92, 0.78, abs(ly));
		// Center midrib vein + delicate lateral pinnate veins
		float midrib = smoothstep(0.042, 0.008, abs(lx)) * smoothstep(0.84, 0.12, abs(ly));
		float lateral = smoothstep(0.72, 0.96, sin(ly * 16.0 - abs(lx) * 20.0)) * smoothstep(0.42, 0.06, abs(lx)) * 0.25;
		// Curled 3D directional lighting across leaf blade
		float curl_l = clamp(0.55 + lx * 0.95 * v_light2.x - ly * 0.35 * v_light2.y, 0.15, 1.25);
		// Advancing glowing burn-front edge as leaf ages or carries ember HDR
		float burn_val = n_leaf * 0.65 + (ly * 0.5 + 0.5) * 0.35;
		float burn_line = clamp(age * 0.85 - 0.08, 0.0, 0.85);
		float burn_clip = smoothstep(burn_line - 0.04, burn_line + 0.06, burn_val);
		float scorch_edge = smoothstep(burn_line + 0.16, burn_line + 0.02, burn_val) * burn_clip;
		float rim_ember = smoothstep(-0.08, 0.03, leaf_sdf) * base_mask;
		mask = base_mask * mix(1.0, burn_clip, smoothstep(0.35, 0.95, age));
		vec3 leaf_lit = lin_rgb * (0.62 + 0.52 * curl_l + midrib * 0.38 + lateral);
		vec3 ember_glow = mix(lin_rgb * vec3(1.35, 0.75, 0.30), vec3(1.0, 0.88, 0.58), 0.45) * (0.65 + max(0.0, hdr - 0.6) * 0.95);
		col = mix(leaf_lit, vec3(0.04, 0.03, 0.03), scorch_edge * 0.45) + ember_glow * (scorch_edge * 0.95 + rim_ember * max(0.0, hdr - 0.8) * 0.55);
	} else if (style == 6) {
		// Arterial Mohg / Bloodflame spray: streaky droplets + wet glossy specular + micro-spatter satellites
		depth_fade = smoothstep(0.0, 0.18, depth_diff);
		float n_b = fbm5(p * 3.8 + vec2(age * 0.35, -age * 0.5));
		float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
		float streak_warp = sin(ang * 5.0 + n_b * 3.5) * 0.11 + (n_b - 0.5) * 0.24;
		float d_main = length(p * vec2(1.20, 0.84) + vec2(0.0, 0.06)) + streak_warp;
		float d_s1 = length(p - vec2(0.46, -0.32)) * 2.55 + (n_b - 0.5) * 0.18;
		float d_s2 = length(p - vec2(-0.42, -0.44)) * 3.05;
		float d_s3 = length(p - vec2(0.30, 0.48)) * 3.45;
		float d_s4 = length(p - vec2(-0.52, 0.22)) * 3.85;
		float shape = min(min(d_main, d_s1), min(d_s2, min(d_s3, d_s4)));
		mask = smoothstep(0.64, 0.42, shape) * smoothstep(1.0, 0.84, r);
		// Analytical dome normal for wet arterial glossy specular
		vec2 grad_p = p * 1.35 + (n_b - 0.5) * 0.30;
		vec3 bn = normalize(vec3(grad_p.x, -grad_p.y, sqrt(max(0.08, 1.0 - clamp(dot(grad_p, grad_p), 0.0, 0.92)))));
		vec3 l_dir = normalize(vec3(v_light2.x, -v_light2.y, 0.72));
		vec3 h_dir = normalize(l_dir + vec3(0.0, 0.0, 1.0));
		float wet_spec = pow(max(0.0, dot(bn, h_dir)), 48.0);
		float rim_trans = smoothstep(0.28, 0.56, shape) * 0.38;
		vec3 deep_blood = lin_rgb * (0.28 + 0.54 * max(0.0, dot(bn, l_dir)) + rim_trans);
		col = deep_blood + mix(lin_rgb, vec3(1.0, 0.86, 0.80), 0.48) * wet_spec * (0.42 + hdr * 0.20);
	} else if (style == 7) {
		// Wispy curling glacial vapour with self-shadowing + twinkling diamond-dust ice sparkles
		float d0 = warped_cloud(p * 1.15, age);
		float d1 = warped_cloud((p + v_light2 * 0.16) * 1.15, age);
		float radial = smoothstep(1.0, 0.16, r);
		float cloud = radial * (0.36 + 0.92 * d0);
		float thresh = 0.10 + age * 0.48;
		mask = smoothstep(thresh, thresh + 0.36, cloud) * smoothstep(1.0, 0.76, r);
		float self_lit = clamp(0.50 + (d0 - d1) * 2.6 + (1.0 - r) * 0.18, 0.0, 1.0);
		vec3 shadow_c = lin_rgb * vec3(0.45, 0.56, 0.76);
		vec3 crest_c = lin_rgb * vec3(1.02, 1.12, 1.20);
		// Twinkling diamond-dust suspended micro-sparkles
		vec2 sp_cell = floor(p * 13.0 + vec2(age * 1.8, -age * 1.2));
		vec2 sp_f = fract(p * 13.0 + vec2(age * 1.8, -age * 1.2)) - 0.5;
		float sp_id = hash21(sp_cell);
		float sp_twinkle = pow(max(0.0, 0.5 + 0.5 * sin(TIME * 8.0 + sp_id * 45.0 + age * 12.0)), 6.0);
		float sparkle = step(0.76, sp_id) * exp(-dot(sp_f, sp_f) * 34.0) * sp_twinkle;
		col = mix(shadow_c, crest_c, self_lit) + vec3(0.82, 0.96, 1.0) * sparkle * (0.95 + hdr * 0.65);
	} else {
		// Style 4 (default): 5-octave domain-warped billowing charcoal-ash clouds with pseudo-3D self-shadowing
		float d0 = warped_cloud(p, age);
		float d1 = warped_cloud(p + v_light2 * 0.17, age);
		float radial = smoothstep(1.0, 0.12, r);
		// Cellular organic ragged silhouette (breaks circular puff shape completely)
		float edge_erode = radial * (0.34 + 0.98 * d0);
		float thresh = 0.14 + age * 0.50;
		mask = smoothstep(thresh, thresh + 0.30, edge_erode) * smoothstep(1.0, 0.80, r);
		// Analytical directional self-shadowing: warm sunlit Erdtree crests vs deep cool bellies
		float light_slope = clamp(0.48 + (d0 - d1) * 3.1 - r * 0.14, 0.0, 1.0);
		vec3 belly_col = lin_rgb * vec3(0.30, 0.32, 0.40);
		vec3 crest_col = lin_rgb * vec3(1.22, 1.08, 0.90);
		vec3 shaded = mix(belly_col, crest_col, smoothstep(0.10, 0.92, light_slope));
		// Backlit ember rim scatter along thin eroded cloud margins when hdr > 0.6
		float thin_rim = smoothstep(thresh + 0.24, thresh + 0.02, edge_erode) * mask;
		float ember_amt = clamp(hdr - 0.6, 0.0, 2.5);
		vec3 scatter_tint = mix(lin_rgb, lin_rgb * vec3(1.35, 0.88, 0.55) + vec3(0.18, 0.06, 0.01) * dot(lin_rgb, vec3(0.6, 0.3, 0.1)), 0.5);
		col = shaded + scatter_tint * thin_rim * ember_amt * 0.65;
	}

	float a = clamp(mask * v_color.a * depth_fade, 0.0, 0.96);
	if (a < 0.004) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
"""

# Batch 2: SLASH_RIBBON (Calligraphic Domain-Warped Ash of War Crescent Slashes + Destined Death / Blackflame)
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

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.08 + vec2(9.1, 4.7);
		a *= 0.48;
	}
	return v;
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
	float turb = dark_core ? 0.42 : clamp(v_custom.w, 0.0, 1.5);

	float tail_len = clamp(tail_param * 1.45 + 0.22, 0.35, 1.25);
	float head = sweep * (1.0 + tail_len * 0.55) + 0.10;
	float along = (u - (head - tail_len)) / max(tail_len, 0.05);

	// Domain-warped calligraphic ink/flame energy brush strokes flowing along UV.x
	vec2 flow_uv = vec2(u * 7.5 - sweep * 4.8, v * 3.6);
	vec2 warp = vec2(
		fbm3(flow_uv),
		fbm3(flow_uv * 1.45 + vec2(4.2, 7.9))
	);
	float brush_main = fbm3(vec2(u * 12.0 - sweep * 6.5 + (warp.x - 0.5) * 1.2, v * 6.0 + (warp.y - 0.5) * 0.9));
	float brush_fine = vnoise(vec2(u * 28.0 - sweep * 12.0 + warp.y * 1.4, v * 12.0));
	// Sculpted inner calligraphic speed-lines
	float speed_lines = pow(max(0.0, 0.5 + 0.5 * sin((v + (warp.y - 0.5) * 0.16) * 32.0 + warp.x * 3.0)), 4.0)
		* smoothstep(0.14, 0.88, v) * smoothstep(0.98, 0.72, v);
	float streak = brush_main * 0.62 + brush_fine * 0.26 + speed_lines * 0.28;

	float lead_mask = smoothstep(1.03, 0.90, along);
	float trail_mask = smoothstep(-0.06, 0.50, along - (1.0 - v) * 0.24 - (brush_main - 0.5) * (0.32 + turb * 0.24));
	float tip_fade = smoothstep(0.0, 0.065, u) * smoothstep(1.0, 0.935, u);

	// Razor-thin incandescent outer blade edge (v = 0.90..0.98) + bevel highlight
	float outer_razor = smoothstep(0.86, 0.945, v) * smoothstep(1.0, 0.976, v);
	float outer_glow = smoothstep(0.68, 0.94, v) * smoothstep(1.0, 0.96, v);
	float body = smoothstep(0.06 + (1.0 - clamp(along, 0.0, 1.0)) * 0.30, 0.82, v + (brush_main - 0.46) * 0.36);

	// Ragged cellular ember islands detaching along the trailing wake
	float ember_noise = vnoise(vec2(u * 34.0 - sweep * 14.0 + warp.x * 2.0, v * 16.0 + warp.y * 2.0));
	float wake_zone = smoothstep(0.02, 0.42, v) * smoothstep(0.84, 0.24, v) * smoothstep(0.85, 0.10, along);
	float wake_embers = smoothstep(0.64, 0.86, ember_noise * 0.7 + brush_fine * 0.3) * wake_zone;

	float shape = (body * 0.74 + outer_glow * 0.85 + outer_razor * 1.15 + speed_lines * 0.35 + wake_embers * 0.85)
		* lead_mask * trail_mask * tip_fade;
	float a = clamp(shape * v_color.a, 0.0, 1.0);
	if (a < 0.004) {
		discard;
	}

	vec3 col;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float gain = 0.60 + log2(1.0 + hdr) * 0.72;
	if (dark_core) {
		// Maliketh Destined Death / Godskin Blackflame: pitch-black obsidian void core + crackling plasma teeth on both edges
		float teeth_n = fbm3(vec2(u * 18.0 - sweep * 9.0, v * 9.0 + warp.x * 2.2));
		float v_jagged = v + (teeth_n - 0.5) * 0.24;
		float core_raw = smoothstep(0.16, 0.34, v_jagged) * smoothstep(0.86, 0.66, v_jagged) * smoothstep(0.04, 0.26, along);
		float core_solid = smoothstep(0.18, 0.68, core_raw);
		float inner_teeth = smoothstep(0.30, 0.08, v_jagged) * smoothstep(0.02, 0.16, v) * smoothstep(0.38, 0.76, teeth_n);
		float outer_teeth = smoothstep(0.70, 0.92, v_jagged) * smoothstep(1.0, 0.96, v);
		float crack_vein = smoothstep(0.84, 0.95, brush_fine * 0.6 + teeth_n * 0.4) * core_solid * 0.75;
		float rim_fire = clamp(outer_razor * 1.55 + outer_teeth * 1.15 + inner_teeth * 1.15 + wake_embers * 1.25 + crack_vein, 0.0, 1.8);
		vec3 obsidian = vec3(0.003, 0.001, 0.006);
		vec3 blaze = mix(lin_rgb, vec3(1.0, 0.92, 0.86), pow(clamp(outer_razor + crack_vein * 0.5, 0.0, 1.0), 2.5) * 0.44) * gain * 1.38;
		float void_mix = clamp(core_solid * (1.0 - clamp(outer_razor * 1.15 + crack_vein * 0.95, 0.0, 1.0)), 0.0, 1.0);
		col = mix(blaze * rim_fire, obsidian, void_mix);
		a = clamp(max(a, (core_solid * 0.98 + inner_teeth * 0.82) * lead_mask * trail_mask * tip_fade * v_color.a), 0.0, 0.98);
	} else {
		float hot = clamp(outer_razor * 0.95 + outer_glow * 0.35 + speed_lines * 0.30 + wake_embers * 0.55, 0.0, 1.0);
		// Subtle chromatic blade fringe: hot warm leading razor, deep rich inner chroma
		vec3 chroma_edge = mix(lin_rgb * vec3(0.92, 0.96, 1.06), lin_rgb * vec3(1.12, 1.02, 0.90), outer_glow);
		vec3 incand = mix(vec3(1.0, 0.97, 0.88), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
		vec3 base = mix(chroma_edge * (0.68 + 0.58 * streak), incand, pow(hot, 2.8) * 0.48);
		col = base * gain * (0.68 + outer_razor * 0.95 + outer_glow * 0.45 + wake_embers * 0.50);
	}

	ALBEDO = col;
	ALPHA = a;
}
"""

# Batch 3: SHELL_ADD (Contact-Lit Volumetric Domes, Caustic Plasma Barriers, Shockwaves)
const _SHADER_SHELL_ADD := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_local;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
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

float voronoi_caustic(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	float edge = sqrt(max(0.0, f2)) - sqrt(max(0.0, f1));
	return clamp(edge, 0.0, 1.0);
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

float linearize_depth(float raw_depth, vec2 screen_uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 vp = inv_proj * vec4(ndc, 1.0);
	if (abs(vp.w) < 1e-5) {
		return 1000.0;
	}
	return clamp(-vp.z / vp.w, 0.0, 1000.0);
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

	vec3 n_v = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_v = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_v, v_v)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.8);

	// Depth-texture contact intersection rim highlight against floor & knights
	float raw_depth = texture(depth_tex, SCREEN_UV).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float contact = exp(-abs(scene_z - frag_z) * 4.5);

	// Domain-warped cellular/caustic energy web
	vec2 suv = vec2(UV.x * 7.0, UV.y * 5.0 - age * 2.2);
	vec2 warp = vec2(
		vnoise(suv * 0.85 + vec2(age * 1.4, -age * 1.8)),
		vnoise(suv * 0.85 + vec2(4.7 - age * 1.2, 2.3 + age * 1.5))
	);
	float c_edge = voronoi_caustic(suv + (warp - 0.5) * 1.25);
	float caustic_web = smoothstep(0.20, 0.025, c_edge);
	float plasma = vnoise(suv * 1.6 + warp * 1.3);

	float flash = smoothstep(0.16, 0.0, age) * 0.14;
	// Clean translucent interior: strong Fresnel rim + caustic energy web + razor contact ring
	float pattern = fresnel * 0.96 + caustic_web * (0.12 + 0.44 * fresnel) + contact * (0.95 + 0.35 * plasma) + flash * (0.12 + 0.88 * fresnel);

	if (style == 1) {
		// Subtle hexagonal energy lattice + traveling harmonic scan band
		float hd = sd_hex_grid(vec2(UV.x * 16.0, UV.y * 10.0));
		float hex_line = smoothstep(0.080, 0.015, hd);
		float bands = smoothstep(0.80, 0.98, abs(sin(v_local.y * 14.0 - age * 10.0)));
		pattern += (hex_line * 0.44 + bands * 0.28) * (0.18 + 0.82 * fresnel + contact * 0.45);
	}

	float erode = smoothstep(age * 0.70, age * 0.70 + 0.32, plasma + fresnel * 0.65 + contact * 0.85);
	float alpha_cap = mix(0.60, 0.88, contact);
	float a = clamp(pattern * erode * v_color.a * 0.56, 0.0, alpha_cap);
	if (a < 0.003) {
		discard;
	}

	float gain = 0.38 + log2(1.0 + hdr) * 0.46;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float hot = clamp(fresnel * 0.62 + caustic_web * 0.32 + contact * 0.92 + flash * 0.45, 0.0, 1.0);
	vec3 incand = mix(vec3(1.0, 0.96, 0.88), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	vec3 col = mix(lin_rgb, incand, pow(hot, 3.2) * 0.36);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""

# Batch 4: SHELL_SOLID (Voronoi Micro-Faceted Crystals, Molten Basalt Rocks, Engraved Spectral Blades, Abyssal Cores)
const _SHADER_SHELL_SOLID := """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying vec3 v_local_p;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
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

vec3 voronoi_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	float cid = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
				cid = o.x;
			}
		}
	}
	float ed = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			vec2 diff = r - mr;
			float dl = length(diff);
			if (dl > 1e-4) {
				ed = min(ed, dot(0.5 * (mr + r), diff / dl));
			}
		}
	}
	return vec3(max(0.0, ed), sqrt(max(0.0, md)), cid);
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
	v_local_p = VERTEX;
	vec3 wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_world_n = length(wn) > 1e-4 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);
	bool dark_core = v_custom.w > 0.5 || style == 1;

	vec2 surf_uv = UV * vec2(7.0, 9.0) + vec2(v_local_p.x * 1.4, v_local_p.y * 1.4);
	float n = vnoise(surf_uv + vec2(age * 0.45));

	// Alpha erosion dissolve as alpha drops below 0.96 (organic ash-ember erosion)
	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float d_noise = vnoise(UV * vec2(3.6, 4.6) + vec2(v_local_p.x * 0.9, v_local_p.y * 0.9)) * 0.72 + n * 0.28;
		float cut = 1.0 - v_color.a;
		if (d_noise < cut) {
			discard;
		}
		dissolve_edge = smoothstep(cut + 0.16, cut, d_noise);
	}

	// Procedural Voronoi micro-normal perturbation & facet ID
	vec2 vor_uv = (style == 3)
		? (UV * vec2(6.5, 8.0) + vec2(v_local_p.x * 2.2, v_local_p.z * 2.2))
		: (UV * vec2(5.5, 7.5) + vec2(0.0, dark_core ? -age * 1.6 : 0.0));
	vec3 vor = voronoi_edge(vor_uv);
	float h0 = vor.x;
	float hx = voronoi_edge(vor_uv + vec2(0.04, 0.0)).x;
	float hy = voronoi_edge(vor_uv + vec2(0.0, 0.04)).x;
	vec2 v_grad = clamp(vec2(h0 - hx, h0 - hy) * 8.0, vec2(-0.65), vec2(0.65));

	vec3 base_n = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	vec3 ref_up = abs(base_n.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t_raw = cross(ref_up, base_n);
	vec3 tang = length(t_raw) > 1e-4 ? normalize(t_raw) : vec3(1.0, 0.0, 0.0);
	vec3 bitang = cross(base_n, tang);
	float bump_str = (style == 3) ? 0.34 : ((style == 2) ? 0.12 : 0.24);
	vec3 n_pert = base_n + (tang * v_grad.x + bitang * v_grad.y) * bump_str;
	vec3 nrm = length(n_pert) > 1e-4 ? normalize(n_pert) : base_n;

	vec3 key_dir = normalize(vec3(0.45, 0.82, 0.35));
	vec3 fill_dir = normalize(vec3(-0.62, 0.22, -0.75));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);

	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_view, v_view)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.55);

	vec3 view_raw = (INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz;
	vec3 view_w = length(view_raw) > 1e-4 ? normalize(view_raw) : vec3(0.0, 0.0, 1.0);
	vec3 half_raw = key_dir + view_w;
	vec3 half_v = length(half_raw) > 1e-4 ? normalize(half_raw) : key_dir;
	float spec = pow(max(dot(nrm, half_v), 0.0), 34.0);
	float facet_glint = pow(max(0.0, dot(nrm, half_v)), 64.0) * (0.55 + 0.90 * vor.z);

	vec3 col;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float rim_gain = 0.55 + log2(1.0 + hdr) * 0.68;

	if (dark_core) {
		// Swirling abyssal event-horizon with incandescent cracked seams & blazing Fresnel rim
		vec2 swirl_uv = vec2(UV.x * 6.0 + UV.y * 2.4 - age * 2.6, UV.y * 7.0 - age * 1.8);
		vec3 avor = voronoi_edge(swirl_uv);
		float seams = smoothstep(0.12, 0.015, avor.x) * (0.65 + 0.55 * n);
		vec3 obsidian = vec3(0.006, 0.003, 0.012) + vec3(0.03, 0.02, 0.05) * spec;
		vec3 seam_col = mix(lin_rgb, vec3(1.0, 0.92, 0.85), smoothstep(0.045, 0.008, avor.x) * 0.45);
		vec3 rim = lin_rgb * rim_gain * (pow(max(0.0, 1.0 - ndv), 2.85) * 2.25 + dissolve_edge * 1.9);
		col = obsidian + rim + seam_col * rim_gain * seams * 1.35;
	} else if (style == 3) {
		// Chiseled dark volcanic basalt with Voronoi fracture crevices glowing with molten magma veins
		float basalt_shade = (0.16 + 0.46 * ndl + 0.14 * fill) * (0.68 + 0.42 * vor.z) * (0.82 + 0.28 * n);
		vec3 stone = mix(vec3(0.05, 0.045, 0.045), lin_rgb * 0.72, 0.68) * basalt_shade + vec3(0.18, 0.16, 0.15) * spec * 0.35;
		float crack_wall = smoothstep(0.16, 0.03, vor.x);
		float crack_core = smoothstep(0.055, 0.010, vor.x);
		vec3 magma_tint = mix(lin_rgb * vec3(1.25, 0.58, 0.22), vec3(1.0, 0.86, 0.48), crack_core * 0.65);
		col = stone + magma_tint * rim_gain * (crack_wall * 0.95 + crack_core * 0.75 + fresnel * 0.35 + dissolve_edge * 1.5);
	} else if (style == 2) {
		// Forged brushed dark-steel / spectral blade with shimmering Carian/Golden engraved rune bands
		float brush = vnoise(vec2(UV.x * 38.0, UV.y * 5.0));
		float blade_spec = pow(max(dot(nrm, half_v), 0.0), 54.0);
		// Shimmering engraved rune band running vertically along blade spine
		float rune_band = smoothstep(0.14, 0.03, abs(fract(UV.x * 2.0) - 0.5));
		float rune_step = floor(UV.y * 16.0);
		float rune_bit = step(0.32, hash21(vec2(rune_step, 3.7)));
		float rune_bars = smoothstep(0.05, 0.01, abs(fract(UV.y * 16.0) - 0.5)) * rune_bit;
		float rune_chev = smoothstep(0.08, 0.015, abs(abs(fract(UV.x * 2.0) - 0.5) * 2.2 - fract(UV.y * 8.0) * 0.45));
		float runes = rune_band * clamp(rune_bars + rune_chev * 0.75, 0.0, 1.0) * (0.72 + 0.28 * sin(TIME * 5.0 - UV.y * 12.0));
		float tip_glow = smoothstep(0.42, 1.0, UV.y);
		vec3 metal = lin_rgb * (0.28 + 0.58 * ndl + 0.24 * fill) * (0.86 + 0.24 * brush) + vec3(1.0, 0.98, 0.95) * (blade_spec * 1.15 + facet_glint * 0.45);
		vec3 rune_col = mix(lin_rgb, vec3(1.0, 0.96, 0.86), 0.45) * rim_gain * runes * 1.15;
		col = metal + rune_col + lin_rgb * rim_gain * (fresnel * 1.15 + tip_glow * 0.55 + dissolve_edge * 1.6);
	} else {
		// Style 0/4: Faceted refractive arcane/ice crystal with subsurface back-glow & prism Fresnel rim
		float sss = pow(max(0.0, dot(view_w, -key_dir)), 3.0) * (0.45 + 0.55 * (1.0 - ndl));
		float internal_caustic = smoothstep(0.22, 0.03, vor.x) * 0.38;
		vec3 facet = lin_rgb * (0.26 + 0.58 * ndl + 0.22 * fill) * (0.82 + 0.30 * vor.z)
			+ vec3(1.0, 0.98, 0.96) * (spec * 0.85 + facet_glint * 0.95);
		// Subtle chromatic prism rim
		vec3 prism_rim = lin_rgb * vec3(0.95, 1.04, 1.14) * fresnel * 1.25;
		float tip = smoothstep(0.50, 1.0, UV.y) * 0.46;
		vec3 ember_dissolve = mix(lin_rgb, vec3(1.0, 0.92, 0.78), 0.5) * dissolve_edge * 1.75;
		col = facet + (prism_rim + lin_rgb * (sss * 0.85 + internal_caustic + tip) + ember_dissolve) * rim_gain;
	}

	ALBEDO = col;
	ALPHA = 1.0;
}
"""

# Batch 5: BEAM_CYL (Contact-Lit Double-Helix Pillars, Flame Columns, Tornadoes, Lightning, Water, Lasers)
const _SHADER_BEAM_CYL := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec4 v_color;
varying vec4 v_custom;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise_wrap(vec2 p, float px) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, px);
	float x1 = mod(i.x + 1.0, px);
	return mix(
		mix(hash21(vec2(x0, i.y)), hash21(vec2(x1, i.y)), u.x),
		mix(hash21(vec2(x0, i.y + 1.0)), hash21(vec2(x1, i.y + 1.0)), u.x),
		u.y
	);
}

float fbm_wrap(vec2 p, float px) {
	float v = 0.0;
	float a = 0.54;
	float per = px;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise_wrap(p, per);
		p = vec2(p.x * 2.0, p.y * 2.05 + 5.7);
		per *= 2.0;
		a *= 0.48;
	}
	return v;
}

float linearize_depth(float raw_depth, vec2 screen_uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 vp = inv_proj * vec4(ndc, 1.0);
	if (abs(vp.w) < 1e-5) {
		return 1000.0;
	}
	return clamp(-vp.z / vp.w, 0.0, 1000.0);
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
		float taper = mix(1.18, 0.56, h);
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

	vec3 n_v = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_v = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_v, v_v)), 0.0, 1.0);
	float edge_soft = pow(ndv, 1.85);
	float core_axis = pow(ndv, 2.50);

	// Soft ground-contact intersection glow + soft depth fade to eliminate hard floor-clip rings
	float raw_depth = texture(depth_tex, SCREEN_UV).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_diff = scene_z - frag_z;
	float depth_soft = (style == 0)
		? smoothstep(0.0, 0.42, depth_diff)
		: smoothstep(0.0, 0.14, depth_diff);
	float contact = smoothstep(0.0, 0.10, depth_diff) * exp(-max(0.0, depth_diff) * 3.8);

	float scroll = age * 4.5 + TIME * 2.2;
	float tau_u = UV.x * 6.2831853;
	// Seamless domain-warped periodic cylinder noise
	float w_n = vnoise_wrap(vec2(UV.x * 6.0, UV.y * 4.0 - scroll * 0.7), 6.0);
	float u_cyl = UV.x * 6.0 + UV.y * swirl * 1.15 + (w_n - 0.5) * 1.1;
	float streaks = fbm_wrap(vec2(u_cyl, UV.y * 5.2 - scroll), 6.0);
	float fine = vnoise_wrap(vec2(UV.x * 12.0 + UV.y * swirl * 1.8, UV.y * 13.0 - scroll * 1.8), 12.0);

	// Double-helix counter-intertwined energy ribbons (100% seamless around cylinder)
	float h1 = pow(max(0.0, 0.5 + 0.5 * cos(tau_u * 2.0 + UV.y * (7.5 + swirl * 2.5) - scroll * 2.6 + w_n * 2.2)), 5.0);
	float h2 = pow(max(0.0, 0.5 + 0.5 * cos(tau_u * 2.0 - UV.y * (6.0 + swirl * 1.8) - scroll * 2.1 - w_n * 1.8)), 5.0);
	float helix = clamp(h1 + h2 * 0.78, 0.0, 1.3);

	float v_fade = smoothstep(0.0, 0.24, UV.y) * smoothstep(1.0, 0.72, UV.y);
	float mask = 0.0;
	float hot = core_axis;
	float alpha_mul = 0.52;

	if (style == 3) {
		// Lightning bolt: searing plasma core + jagged crackling corona filaments
		v_fade = smoothstep(0.0, 0.04, UV.y) * smoothstep(1.0, 0.96, UV.y);
		float crackle = smoothstep(0.46, 0.88, fine) * pow(ndv, 0.95);
		float corona = smoothstep(0.45, 0.92, helix) * pow(ndv, 1.15) * 0.65;
		mask = (pow(ndv, 1.35) * 1.05 + crackle * 0.58 + corona + contact * 0.45 * ndv) * v_fade;
		hot = pow(ndv, 2.2) * (0.72 + 0.28 * fine);
		alpha_mul = 0.74;
	} else if (style == 5) {
		// Focused harmonic laser: tight razor core + high-speed counter-helix rings
		v_fade = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.94, UV.y);
		float rings = pow(max(0.0, 0.5 + 0.5 * sin(UV.y * 34.0 - scroll * 7.5)), 4.0) * edge_soft;
		mask = (pow(ndv, 2.6) * 1.25 + edge_soft * 0.48 + helix * 0.45 * edge_soft + rings * 0.35 + contact * 0.55 * edge_soft) * v_fade;
		hot = clamp(pow(ndv, 3.0) * 1.1 + rings * 0.45, 0.0, 1.0);
		alpha_mul = 0.64;
	} else if (style == 1) {
		// Flame column: licking multi-octave domain-warped flame tongues + double-helix fire ribbons
		float flame_n = fbm_wrap(vec2(UV.x * 6.0 + (w_n - 0.5) * 1.6, UV.y * 6.5 - scroll * 1.6), 6.0);
		float tongues = smoothstep(0.24 + UV.y * 0.34, 0.82, flame_n + helix * 0.38 + core_axis * 0.42);
		mask = (tongues * edge_soft * 1.15 + helix * 0.36 * core_axis + contact * 0.48 * edge_soft) * v_fade;
		hot = clamp(core_axis * smoothstep(0.32, 0.90, flame_n + helix * 0.35), 0.0, 1.0);
		alpha_mul = 0.58;
	} else if (style == 2) {
		// Tornado funnel: spiraling tornadic wind curtains & helical debris bands
		v_fade = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.74, UV.y);
		float wind_sheet = smoothstep(0.28, 0.82, fbm_wrap(vec2(UV.x * 6.0 + UV.y * 7.0 - scroll * 1.2, UV.y * 5.0 - scroll * 0.8), 6.0));
		float debris = smoothstep(0.76, 0.92, vnoise_wrap(vec2(UV.x * 16.0 + UV.y * 12.0 - scroll * 2.5, UV.y * 14.0), 16.0));
		mask = (edge_soft * 0.32 + wind_sheet * 0.65 * edge_soft + helix * 0.52 * edge_soft + debris * 0.45 * ndv + contact * 0.55 * edge_soft) * v_fade;
		hot = clamp(core_axis * 0.42 + helix * 0.45, 0.0, 1.0);
		alpha_mul = 0.56;
	} else if (style == 4) {
		// Cascading aerated white-water foam streams (downward scroll)
		float w_scroll = -(age * 5.5 + TIME * 3.0);
		float cascade = fbm_wrap(vec2(UV.x * 8.0 + (w_n - 0.5) * 0.8, UV.y * 7.5 - w_scroll), 8.0);
		float foam = smoothstep(0.54, 0.86, cascade + fine * 0.32);
		float splash_base = contact * (0.65 + 0.45 * fine) * edge_soft;
		mask = (edge_soft * 0.42 + cascade * 0.58 * edge_soft + foam * 0.48 * ndv + splash_base) * v_fade;
		hot = clamp(foam * 0.78 + splash_base * 0.85, 0.0, 1.0);
		alpha_mul = 0.54;
	} else {
		// Style 0: Ethereal striated Erdtree light shaft with ascending micro-dust shimmer
		float stria = 0.55 + 0.45 * sin(tau_u * 6.0 + w_n * 2.5) * cos(tau_u * 3.0 - UV.y * 2.0);
		float dust = smoothstep(0.80, 0.94, vnoise_wrap(vec2(UV.x * 18.0, UV.y * 22.0 - scroll * 1.4), 18.0)) * edge_soft;
		mask = (core_axis * 0.46 + stria * 0.48 * edge_soft + helix * 0.32 * edge_soft + dust * 0.65 + contact * 0.52 * edge_soft) * v_fade;
		hot = clamp(core_axis * 0.48 + helix * 0.35 + dust * 0.75 + contact * 0.45, 0.0, 1.0);
		alpha_mul = 0.50;
	}

	float a = clamp(mask * v_color.a * alpha_mul * depth_soft, 0.0, 0.76);
	if (a < 0.003) {
		discard;
	}
	float gain = (style == 3)
		? (0.52 + log2(1.0 + hdr) * 0.62)
		: (0.42 + log2(1.0 + hdr) * 0.48);
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 incand = mix(vec3(1.0, 0.96, 0.86), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	vec3 col = mix(lin_rgb, incand, pow(clamp(hot, 0.0, 1.0), 3.6) * 0.28);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""

# Batch 6: GROUND_DECAL (8 Museum-Grade Procedural Elden Ring Ground Patterns)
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

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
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

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.06 + vec2(8.7, 5.3);
		a *= 0.48;
	}
	return v;
}

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float denom = max(dot(ba, ba), 1e-5);
	float h = clamp(dot(pa, ba) / denom, 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_voronoi_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	float ed = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			vec2 diff = r - mr;
			float dl = length(diff);
			if (dl > 1e-4) {
				ed = min(ed, dot(0.5 * (mr + r), diff / dl));
			}
		}
	}
	return max(0.0, ed);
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

float rune_glyph(vec2 q, float cell_id) {
	// Procedural ancient Elden/Carian geometric rune inside [-1, 1]^2
	float h1 = hash21(vec2(cell_id, 1.3));
	float h2 = hash21(vec2(cell_id, 4.7));
	float h3 = hash21(vec2(cell_id, 9.1));
	float h4 = hash21(vec2(cell_id, 13.7));
	float d = sd_seg(q, vec2(0.0, -0.70), vec2(0.0, 0.70));
	if (h1 > 0.35) {
		float s1 = h1 > 0.68 ? 1.0 : -1.0;
		d = min(d, sd_seg(q, vec2(0.0, 0.25), vec2(0.52 * s1, 0.65)));
	}
	if (h2 > 0.30) {
		float s2 = h2 > 0.65 ? 1.0 : -1.0;
		d = min(d, sd_seg(q, vec2(0.0, -0.10), vec2(0.52 * s2, -0.58)));
	}
	if (h3 > 0.45) {
		d = min(d, sd_seg(q, vec2(-0.46, 0.08), vec2(0.46, 0.08)));
	}
	if (h4 > 0.55) {
		d = min(d, sd_seg(q, vec2(-0.42, 0.55), vec2(0.42, -0.35)));
	}
	return smoothstep(0.16, 0.04, d);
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
	vec3 tint_mod = vec3(1.0);

	if (style == 0) {
		// 0: Velvety chromatic floor bounce with faint heat shimmer
		float shim = vnoise(p * 5.0 + vec2(age * 2.2, -age * 1.8));
		float rw = r + (shim - 0.5) * 0.08;
		mask = exp(-rw * rw * 4.9) * (0.31 + 0.06 * shim) * outer_clip;
		hot = exp(-r * r * 14.0) * 0.22;
	} else if (style == 1) {
		// 1: Iconic Elden Ring / Carian Great Rune Seal
		// 4 counter-rotating engraved concentric rings
		float r1 = smoothstep(0.024, 0.005, abs(r - 0.93)) * 1.15;
		float r2 = smoothstep(0.020, 0.005, abs(r - 0.83)) * 0.95;
		float r3 = smoothstep(0.022, 0.005, abs(r - 0.65)) * 1.00;
		float r4 = smoothstep(0.018, 0.004, abs(r - 0.38)) * 0.85;

		// Radial serif ticks between r1 & r2 (24 major + 48 minor)
		float a_cw = ang + age * 1.1;
		float a_ccw = ang - age * 1.5;
		float tick_band = smoothstep(0.835, 0.855, r) * smoothstep(0.925, 0.905, r);
		float ticks_maj = smoothstep(0.90, 0.99, cos(a_cw * 24.0)) * tick_band * 0.95;
		float ticks_min = smoothstep(0.94, 0.995, cos(a_cw * 48.0)) * smoothstep(0.86, 0.88, r) * smoothstep(0.92, 0.90, r) * 0.45;

		// 24 procedural geometric rune glyphs around the outer band (r = 0.67..0.81)
		float glyph_band = smoothstep(0.66, 0.69, r) * smoothstep(0.82, 0.79, r);
		float u_ang = mod(a_ccw + 3.1415926, 6.2831853) / 6.2831853 * 24.0;
		float cell_id = floor(u_ang);
		vec2 glyph_q = vec2((fract(u_ang) - 0.5) * 2.1, ((r - 0.74) / 0.068));
		float glyphs = rune_glyph(glyph_q, cell_id) * glyph_band * 1.05;

		// Inscribed 8-point sacred star (dual rotated squares inside r = 0.64)
		vec2 q1 = rot2(p, age * 0.75);
		vec2 q2 = rot2(p, age * 0.75 + 0.785398);
		float sq1 = max(abs(q1.x), abs(q1.y));
		float sq2 = max(abs(q2.x), abs(q2.y));
		float star8 = (smoothstep(0.020, 0.004, abs(sq1 - 0.44)) + smoothstep(0.020, 0.004, abs(sq2 - 0.44))) * 0.92;

		// Iconic Great Rune interlocking overlapping arcs + central Elden stave
		vec2 gp = rot2(p, -age * 0.35);
		float arc_top = smoothstep(0.022, 0.005, abs(length(gp - vec2(0.0, 0.16)) - 0.30));
		float arc_bot = smoothstep(0.022, 0.005, abs(length(gp - vec2(0.0, -0.16)) - 0.30));
		float arc_l = smoothstep(0.020, 0.005, abs(length(gp - vec2(-0.18, 0.0)) - 0.27));
		float arc_r = smoothstep(0.020, 0.005, abs(length(gp - vec2(0.18, 0.0)) - 0.27));
		float stave = smoothstep(0.018, 0.004, sd_seg(gp, vec2(0.0, -0.56), vec2(0.0, 0.56))) * 1.15;
		float cross_arc = smoothstep(0.020, 0.005, abs(length(gp - vec2(0.0, 0.52)) - 0.36)) * smoothstep(0.46, 0.34, abs(gp.x)) * smoothstep(0.32, 0.14, gp.y);
		float great_rune = clamp(arc_top + arc_bot + arc_l * 0.85 + arc_r * 0.85 + stave + cross_arc * 1.1, 0.0, 1.5) * smoothstep(0.66, 0.56, r);

		float core_glow = exp(-r * r * 6.0) * 0.28;
		mask = (r1 + r2 + r3 + r4 + ticks_maj + ticks_min + glyphs + star8 + great_rune + core_glow) * outer_clip;
		hot = clamp((r1 + great_rune + glyphs * 0.75 + star8 * 0.6) * 0.55, 0.0, 1.0);
	} else if (style == 2) {
		// 2: Mach-front shockwave blast ring + turbulent radial dust/ember streaks + echo wave
		float dr_front = r - 0.85;
		// Crisp asymmetric Mach front (razor outside edge, trailing compression wake inside)
		float mach = exp(-max(0.0, dr_front) * 65.0) * exp(-max(0.0, -dr_front) * 14.0) * smoothstep(0.95, 0.87, r);
		float echo = smoothstep(0.048, 0.009, abs(r - 0.58)) * 0.62;
		float warp_a = (vnoise(vec2(ang * 3.0, r * 4.0)) - 0.5) * 0.35;
		float streaks = smoothstep(0.56, 0.92, fbm3(vec2((ang + warp_a) * 8.0, r * 5.0 - age * 4.5)))
			* smoothstep(0.28, 0.82, r) * smoothstep(0.92, 0.78, r);
		float dust_sparks = smoothstep(0.76, 0.94, vnoise(vec2(ang * 18.0, r * 12.0 - age * 6.0)))
			* smoothstep(0.40, 0.84, r) * smoothstep(0.94, 0.82, r) * 0.85;
		mask = (mach * 1.38 + echo + streaks * 0.68 + dust_sparks) * outer_clip;
		hot = clamp(mach * 0.95 + echo * 0.45, 0.0, 1.0);
	} else if (style == 3) {
		// 3: True Voronoi cellular molten basalt fissures + blazing veins + glowing crater
		vec2 warp = vec2(fbm3(p * 3.2), fbm3(p * 3.2 + vec2(5.1, 2.7))) - 0.5;
		vec2 wp = p + warp * 0.18;
		float v1 = sd_voronoi_edge(wp * 3.6 + vec2(1.7, 3.1));
		float v2 = sd_voronoi_edge(wp * 7.2 + vec2(6.3, 1.9));
		float radial_fade = smoothstep(0.96, 0.28, r);
		// Primary glowing molten trenches + white-hot magma core filaments
		float crack1_wall = smoothstep(0.11, 0.022, v1) * radial_fade;
		float crack1_core = smoothstep(0.036, 0.005, v1) * radial_fade;
		float crack2 = smoothstep(0.08, 0.015, v2) * smoothstep(0.86, 0.20, r) * 0.68;
		// Central fractured molten crater
		float crater = exp(-r * r * 11.0) * (0.75 + 0.45 * smoothstep(0.14, 0.02, v2));
		float crater_rim = smoothstep(0.065, 0.012, abs(r - 0.34 + warp.x * 0.14)) * 0.62;
		mask = (crack1_wall * 0.85 + crack1_core * 1.15 + crack2 + crater + crater_rim) * outer_clip;
		hot = clamp(crack1_core * 1.10 + crater * 0.82 + crack2 * 0.45, 0.0, 1.0);
		tint_mod = mix(vec3(1.18, 0.72, 0.42), vec3(1.0, 0.96, 0.86), crack1_core);
	} else if (style == 4) {
		// 4: Zamor 6-fold fractal crystalline frost mandala + double-barbed ferns + Voronoi ice-glaze cracks
		float a6 = abs(mod(ang + 3.1415926, 1.0471975) - 0.5235987);
		vec2 fp = vec2(cos(a6), sin(a6)) * r;
		float spine = smoothstep(0.026, 0.005, fp.y) * smoothstep(0.93, 0.08, fp.x);
		// 60-degree double-barbed frost fern branches
		float b1_d = abs((fp.x - 0.24) * 0.866025 - fp.y * 0.5);
		float b1_l = (fp.x - 0.24) * 0.5 + fp.y * 0.866025;
		float barb1 = smoothstep(0.022, 0.004, b1_d) * smoothstep(0.0, 0.03, b1_l) * smoothstep(0.36, 0.26, b1_l);
		float b2_d = abs((fp.x - 0.48) * 0.866025 - fp.y * 0.5);
		float b2_l = (fp.x - 0.48) * 0.5 + fp.y * 0.866025;
		float barb2 = smoothstep(0.020, 0.004, b2_d) * smoothstep(0.0, 0.03, b2_l) * smoothstep(0.28, 0.20, b2_l);
		float b3_d = abs((fp.x - 0.70) * 0.866025 - fp.y * 0.5);
		float b3_l = (fp.x - 0.70) * 0.5 + fp.y * 0.866025;
		float barb3 = smoothstep(0.018, 0.004, b3_d) * smoothstep(0.0, 0.03, b3_l) * smoothstep(0.18, 0.12, b3_l);
		// Secondary sub-barbs branching off barb1
		float sub_d = abs((b1_l - 0.14) * 0.866025 - b1_d * 0.5);
		float sub_barb = smoothstep(0.016, 0.004, sub_d) * smoothstep(0.01, 0.04, b1_d) * smoothstep(0.12, 0.07, b1_d) * smoothstep(0.30, 0.12, b1_l);
		// Dual hexagonal crystal mandala rings
		float hex_d = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866025);
		float hex_in = smoothstep(0.024, 0.005, abs(hex_d - 0.36)) * 0.95;
		float hex_out = smoothstep(0.020, 0.005, abs(hex_d - 0.72)) * 0.78;
		// Voronoi ice-glaze cracks + twinkling diamond-dust frost sparkles
		float glaze = smoothstep(0.065, 0.012, sd_voronoi_edge(p * 5.0)) * smoothstep(0.92, 0.20, r) * 0.58;
		vec2 sc = floor(p * 16.0);
		vec2 sf = fract(p * 16.0) - 0.5;
		float sid = hash21(sc);
		float sparkle = step(0.78, sid) * exp(-dot(sf, sf) * 36.0) * (0.45 + 0.55 * sin(TIME * 7.0 + sid * 40.0 + age * 10.0)) * smoothstep(0.92, 0.15, r);
		mask = (spine * 1.25 + barb1 * 0.95 + barb2 * 0.88 + barb3 * 0.78 + sub_barb * 0.65 + hex_in + hex_out + glaze + sparkle * 0.95) * outer_clip;
		hot = clamp((spine + hex_in + sparkle) * 0.72, 0.0, 1.0);
	} else if (style == 5) {
		// 5: Multi-frequency interfering capillary water ripples + glistening caustic web
		float w1 = 0.5 + 0.5 * sin(r * 26.0 - age * 13.0);
		float w2 = 0.5 + 0.5 * sin(length(p - vec2(0.14, -0.10)) * 34.0 - age * 16.0);
		float cap = 0.5 + 0.5 * sin(r * 52.0 - age * 20.0 + ang * 2.0);
		float crests = (pow(max(0.0, w1), 3.2) * 0.72 + pow(max(0.0, w2), 4.0) * 0.34 + pow(max(0.0, cap), 4.5) * 0.22)
			* smoothstep(0.04, 0.16, r) * smoothstep(0.98, 0.22, r);
		// Glistening animated Voronoi caustic web
		float c_e = sd_voronoi_edge(p * 5.8 + vec2(cos(age * 3.0), sin(age * 3.0)) * 0.55);
		float caustics = smoothstep(0.12, 0.015, c_e) * smoothstep(0.94, 0.18, r) * (0.45 + 0.55 * w1);
		float ring_out = smoothstep(0.036, 0.008, abs(r - 0.86)) * 0.68;
		mask = (crests * 1.05 + caustics * 0.78 + ring_out) * outer_clip;
		hot = clamp(crests * 0.62 + caustics * 0.75, 0.0, 1.0);
	} else if (style == 6) {
		// 6: Abyss / Scarlet Rot sigil: creeping organic root tendrils + pulsing spore nodes + fractured ritual halo
		vec2 q = vec2(fbm3(p * 3.2 + vec2(age * 0.7, -age * 0.5)), fbm3(p * 3.2 + vec2(4.1, 7.3)));
		float warp_r = r + (q.x - 0.5) * 0.28;
		// Creeping multi-branching root tendrils
		float t1 = smoothstep(0.085, 0.014, abs(sin((ang + q.x * 2.4) * 4.0))) * smoothstep(0.96, 0.14, r);
		float t2 = smoothstep(0.070, 0.012, abs(sin((ang * 7.0 - q.y * 3.2 + r * 3.5)))) * smoothstep(0.88, 0.26, r) * 0.75;
		// Fractured dark ritual halo
		float break_m = smoothstep(0.28, 0.62, fbm3(p * 4.8 - vec2(age * 1.1)));
		float halo = smoothstep(0.046, 0.009, abs(warp_r - 0.68)) * (0.45 + 0.75 * break_m);
		// Pulsing organic spore nodes
		vec2 sp_c = floor(p * 6.5 + (q - 0.5) * 1.2);
		vec2 sp_f = fract(p * 6.5 + (q - 0.5) * 1.2) - 0.5;
		float sp_id = hash21(sp_c);
		float pulse = 0.55 + 0.45 * sin(age * 9.0 + sp_id * 25.0);
		float spores = step(0.62, sp_id) * exp(-dot(sp_f, sp_f) * 24.0) * pulse * smoothstep(0.92, 0.12, r);
		mask = (t1 * 0.92 + t2 + halo * 1.12 + spores * 1.15 + exp(-r * r * 5.2) * 0.38) * outer_clip;
		hot = clamp(halo * 0.55 + spores * 0.88, 0.0, 1.0);
	} else {
		// 7: Nokron Astrolabe Hex: crisp honeycomb + rotating vernier ring + sweeping scan wave
		float hd = sd_hex_grid(p * 5.4);
		float grid = smoothstep(0.058, 0.012, hd) * smoothstep(0.90, 0.30, r);
		float scan_r = fract(age * 1.45) * 0.90;
		float scan = smoothstep(0.055, 0.009, abs(r - scan_r));
		float cell_lit = smoothstep(0.14, 0.0, abs(r - scan_r)) * grid * 0.85;
		// Rotating astrolabe vernier ring & degree ticks
		float a_rot = ang + age * 1.6;
		float outer_r = smoothstep(0.024, 0.005, abs(r - 0.92)) * 1.15;
		float vernier_r = smoothstep(0.018, 0.004, abs(r - 0.82)) * 0.85;
		float v_ticks = smoothstep(0.86, 0.98, cos(a_rot * 36.0)) * smoothstep(0.825, 0.845, r) * smoothstep(0.915, 0.895, r) * 0.90;
		float v_arcs = smoothstep(0.35, 0.80, sin((ang - age * 2.1) * 4.0)) * smoothstep(0.026, 0.006, abs(r - 0.87)) * 0.95;
		float inner_orb = smoothstep(0.020, 0.005, abs(r - 0.34)) * 0.80;
		mask = (grid * 0.82 + cell_lit + scan * 1.25 + outer_r + vernier_r + v_ticks + v_arcs + inner_orb) * outer_clip;
		hot = clamp(scan * 0.90 + outer_r * 0.55 + v_arcs * 0.55, 0.0, 1.0);
	}

	float a = clamp(mask * v_color.a * 0.84, 0.0, 0.92);
	if (a < 0.003) {
		discard;
	}
	float gain = 0.58 + log2(1.0 + hdr) * 0.70;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2)) * tint_mod;
	vec3 incand = mix(vec3(1.0, 0.96, 0.86), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	vec3 col = mix(lin_rgb, incand, pow(clamp(hot, 0.0, 1.0), 3.0) * 0.34);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""
