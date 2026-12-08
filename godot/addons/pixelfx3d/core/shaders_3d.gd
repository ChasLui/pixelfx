extends RefCounted

const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")

const _ATLAS_SIZE := 256
const _VORONOI_GRID := 8

static var _noise_atlas_ref: WeakRef = null


static func get_noise_atlas() -> ImageTexture:
	if _noise_atlas_ref != null:
		var cached: Variant = _noise_atlas_ref.get_ref()
		if cached is ImageTexture:
			return cached
	var tex := _build_noise_atlas()
	_noise_atlas_ref = weakref(tex)
	return tex


static func _build_noise_atlas() -> ImageTexture:
	# Pre-bake a cached, mipmapped, 100% seamless RGBA8 procedural VFX noise atlas ONCE:
	#   R: seamless billowing FBM cloud/smoke density (smooth gradients for 3D normals)
	#   G: seamless periodic Voronoi distance-to-edge (fissures, facets, caustics)
	#   B: seamless 4:1 anisotropic domain-warped curl / calligraphic flame-tongue streak
	#   A: seamless fine ridged grit / micro-spark / Damascus & rune micro-detail
	var is_web := OS.has_feature("web")
	var sz := 64 if is_web else _ATLAS_SIZE
	var freq_scale := float(_ATLAS_SIZE) / float(sz)

	if is_web:
		# Fast WebGL2/WASM seamless 64x64 RGBA8 noise atlas (no domain-warp overhead, 10x faster startup)
		var fn_r := FastNoiseLite.new()
		fn_r.seed = 1337
		fn_r.noise_type = FastNoiseLite.TYPE_SIMPLEX
		fn_r.fractal_type = FastNoiseLite.FRACTAL_FBM
		fn_r.fractal_octaves = 3
		fn_r.fractal_lacunarity = 2.04
		fn_r.fractal_gain = 0.52
		fn_r.frequency = 0.024 * freq_scale
		var data_r := fn_r.get_seamless_image(sz, sz, false, false, 0.25, true).get_data()

		var b1_w := sz >> 2
		var b1_mask := b1_w - 1
		var fn_b1 := FastNoiseLite.new()
		fn_b1.seed = 4201
		fn_b1.noise_type = FastNoiseLite.TYPE_SIMPLEX
		fn_b1.fractal_type = FastNoiseLite.FRACTAL_FBM
		fn_b1.fractal_octaves = 2
		fn_b1.fractal_lacunarity = 2.12
		fn_b1.fractal_gain = 0.54
		fn_b1.frequency = 0.046 * freq_scale
		var data_b1 := fn_b1.get_seamless_image(b1_w, sz, false, false, 0.25, true).get_data()

		var fn_g := FastNoiseLite.new()
		fn_g.seed = 42077
		fn_g.noise_type = FastNoiseLite.TYPE_CELLULAR
		fn_g.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN_SQUARED
		fn_g.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		fn_g.cellular_jitter = 0.72
		fn_g.frequency = float(_VORONOI_GRID) / float(sz)
		var data_g := fn_g.get_seamless_image(sz, sz, false, false, 0.25, true).get_data()

		var fn_a := FastNoiseLite.new()
		fn_a.seed = 9001
		fn_a.noise_type = FastNoiseLite.TYPE_SIMPLEX
		fn_a.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		fn_a.fractal_octaves = 2
		fn_a.fractal_lacunarity = 2.18
		fn_a.fractal_gain = 0.56
		fn_a.frequency = 0.135 * freq_scale
		var data_a := fn_a.get_seamless_image(sz, sz, false, false, 0.25, true).get_data()

		var bytes_w := PackedByteArray()
		bytes_w.resize(sz * sz * 4)
		var idx_bw := 0
		var idx_1w := 0
		const INV255_W := 1.0 / 255.0
		for y in sz:
			var row_b1 := y * b1_w
			for x in sz:
				var rv := float(data_r[idx_1w]) * INV255_W
				var billow := 1.0 - absf(rv * 2.0 - 1.0)
				var r_final := clampf(((rv * 0.84 + billow * 0.16) - 0.12) * 1.30, 0.0, 1.0)
				var g_final := clampf(float(data_g[idx_1w]) * INV255_W * 1.45, 0.0, 1.0)

				var x1_0 := x >> 2
				var x1_1 := (x1_0 + 1) & b1_mask
				var t1 := float(x & 3) * 0.25
				var b_final := clampf(lerpf(float(data_b1[row_b1 + x1_0]), float(data_b1[row_b1 + x1_1]), t1) * INV255_W * 0.80 + rv * 0.20, 0.0, 1.0)

				var av := float(data_a[idx_1w]) * INV255_W
				var h_sp := ((x * 73856093) ^ (y * 19349663)) & 1023
				var spark_imp := 1.0 if h_sp > 996 else (0.78 if h_sp > 974 else 0.0)
				var a_final := clampf(av * 0.78 + spark_imp * 0.42, 0.0, 1.0)

				bytes_w[idx_bw] = clampi(int(r_final * 255.0 + 0.5), 0, 255)
				bytes_w[idx_bw + 1] = clampi(int(g_final * 255.0 + 0.5), 0, 255)
				bytes_w[idx_bw + 2] = clampi(int(b_final * 255.0 + 0.5), 0, 255)
				bytes_w[idx_bw + 3] = clampi(int(a_final * 255.0 + 0.5), 0, 255)
				idx_bw += 4
				idx_1w += 1
		var img_w := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes_w)
		img_w.generate_mipmaps()
		return ImageTexture.create_from_image(img_w)

	# Channel R: billowing multi-octave seamless FBM
	var fn_r := FastNoiseLite.new()
	fn_r.seed = 1337
	fn_r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn_r.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn_r.fractal_octaves = 4 if is_web else 5
	fn_r.fractal_lacunarity = 2.04
	fn_r.fractal_gain = 0.52
	fn_r.frequency = 0.024 * freq_scale
	fn_r.domain_warp_enabled = true
	fn_r.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	fn_r.domain_warp_amplitude = 16.0 / freq_scale
	fn_r.domain_warp_frequency = 0.018 * freq_scale
	var img_r := fn_r.get_seamless_image(sz, sz, false, false, 0.25, true)
	var data_r := img_r.get_data()

	# Channel B: 4:1 anisotropic wispy curl / calligraphic flame-tongue streak
	var b1_w := sz >> 2
	var b2_w := sz >> 1
	var fn_b1 := FastNoiseLite.new()
	fn_b1.seed = 4201
	fn_b1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn_b1.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn_b1.fractal_octaves = 3 if is_web else 4
	fn_b1.fractal_lacunarity = 2.12
	fn_b1.fractal_gain = 0.54
	fn_b1.frequency = 0.042 * freq_scale
	fn_b1.domain_warp_enabled = true
	fn_b1.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	fn_b1.domain_warp_amplitude = 34.0 / freq_scale
	fn_b1.domain_warp_frequency = 0.028 * freq_scale
	var img_b1 := fn_b1.get_seamless_image(b1_w, sz, false, false, 0.25, true)
	var data_b1 := img_b1.get_data()

	var fn_b2 := FastNoiseLite.new()
	fn_b2.seed = 6789
	fn_b2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn_b2.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	fn_b2.fractal_octaves = 3
	fn_b2.fractal_lacunarity = 2.10
	fn_b2.fractal_gain = 0.50
	fn_b2.frequency = 0.056 * freq_scale
	fn_b2.domain_warp_enabled = true
	fn_b2.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	fn_b2.domain_warp_amplitude = 20.0 / freq_scale
	fn_b2.domain_warp_frequency = 0.036 * freq_scale
	var img_b2 := fn_b2.get_seamless_image(b2_w, sz, false, false, 0.25, true)
	var data_b2 := img_b2.get_data()

	# Channel A: seamless fine ridged grit / micro-spark / Damascus detail
	var fn_a := FastNoiseLite.new()
	fn_a.seed = 9001
	fn_a.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn_a.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	fn_a.fractal_octaves = 3 if is_web else 4
	fn_a.fractal_lacunarity = 2.18
	fn_a.fractal_gain = 0.56
	fn_a.frequency = 0.135 * freq_scale
	var img_a := fn_a.get_seamless_image(sz, sz, false, false, 0.25, true)
	var data_a := img_a.get_data()

	var bytes := PackedByteArray()
	bytes.resize(sz * sz * 4)
	var idx_b := 0
	var idx_1 := 0
	var b1_mask := b1_w - 1
	var b2_mask := b2_w - 1

	if is_web:
		# On Web WASM, compute seamless Voronoi distance-to-edge in native C++ FastNoiseLite
		# (avoids 589k-iteration pure-GDScript 3x3 Voronoi loop during startup!)
		var fn_g := FastNoiseLite.new()
		fn_g.seed = 42077
		fn_g.noise_type = FastNoiseLite.TYPE_CELLULAR
		fn_g.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		fn_g.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		fn_g.cellular_jitter = 0.72
		fn_g.frequency = float(_VORONOI_GRID) / float(sz)
		var img_g := fn_g.get_seamless_image(sz, sz, false, false, 0.25, true)
		var data_g := img_g.get_data()
		const INV255 := 1.0 / 255.0
		for y in sz:
			var row_b1 := y * b1_w
			var row_b2 := y * b2_w
			for x in sz:
				var rv := float(data_r[idx_1]) * INV255
				var billow := 1.0 - absf(rv * 2.0 - 1.0)
				var r_final := clampf(((rv * 0.84 + billow * 0.16) - 0.12) * 1.30, 0.0, 1.0)
				var g_final := clampf(float(data_g[idx_1]) * INV255 * 1.35, 0.0, 1.0)

				var x1_0 := x >> 2
				var x1_1 := (x1_0 + 1) & b1_mask
				var t1 := float(x & 3) * 0.25
				var b1_v := lerpf(float(data_b1[row_b1 + x1_0]), float(data_b1[row_b1 + x1_1]), t1) * INV255
				var x2_0 := x >> 1
				var x2_1 := (x2_0 + 1) & b2_mask
				var t2 := float(x & 1) * 0.5
				var b2_v := lerpf(float(data_b2[row_b2 + x2_0]), float(data_b2[row_b2 + x2_1]), t2) * INV255
				var b_final := clampf(b1_v * 0.68 + b2_v * 0.32, 0.0, 1.0)

				var av := float(data_a[idx_1]) * INV255
				var h_sp := ((x * 73856093) ^ (y * 19349663)) & 1023
				var spark_imp := 1.0 if h_sp > 998 else (0.78 if h_sp > 978 else 0.0)
				var a_final := clampf(av * 0.78 + spark_imp * 0.42, 0.0, 1.0)

				bytes[idx_b] = clampi(int(r_final * 255.0 + 0.5), 0, 255)
				bytes[idx_b + 1] = clampi(int(g_final * 255.0 + 0.5), 0, 255)
				bytes[idx_b + 2] = clampi(int(b_final * 255.0 + 0.5), 0, 255)
				bytes[idx_b + 3] = clampi(int(a_final * 255.0 + 0.5), 0, 255)
				idx_b += 4
				idx_1 += 1
	else:
		# Desktop: exact periodic 8x8 toroidal Voronoi bisector distance-to-edge (zero seam, constant crack width)
		var grid := _VORONOI_GRID
		var grid_mask := grid - 1
		var pts_x := PackedFloat32Array()
		var pts_y := PackedFloat32Array()
		pts_x.resize(grid * grid)
		pts_y.resize(grid * grid)
		var rng := RandomNumberGenerator.new()
		rng.seed = 42077
		for i in grid * grid:
			pts_x[i] = 0.14 + rng.randf() * 0.72
			pts_y[i] = 0.14 + rng.randf() * 0.72

		var inv_cell := float(grid) / float(sz)
		for y in sz:
			var fy := (float(y) + 0.5) * inv_cell
			var cy := y >> 5
			var row_b1 := y << 6
			var row_b2 := y << 7
			for x in sz:
				var rv := float(data_r[idx_1]) * (1.0 / 255.0)
				var billow := 1.0 - absf(rv * 2.0 - 1.0)
				var r_mix := rv * 0.84 + billow * 0.16
				var r_final := clampf((r_mix - 0.12) * 1.30, 0.0, 1.0)

				var fx := (float(x) + 0.5) * inv_cell
				var cx := x >> 5
				var f1 := 10.0
				var f2 := 10.0
				var f3 := 10.0
				var mr_x := 0.0
				var mr_y := 0.0
				var r2_x := 0.0
				var r2_y := 0.0
				var r3_x := 0.0
				var r3_y := 0.0
				for dy in range(-1, 2):
					var ny := (cy + dy) & grid_mask
					var gy := float(cy + dy)
					var row_off := ny << 3
					for dx in range(-1, 2):
						var nx := (cx + dx) & grid_mask
						var ci := row_off | nx
						var rx := float(cx + dx) + pts_x[ci] - fx
						var ry := gy + pts_y[ci] - fy
						var d2 := rx * rx + ry * ry
						if d2 < f1:
							f3 = f2; r3_x = r2_x; r3_y = r2_y
							f2 = f1; r2_x = mr_x; r2_y = mr_y
							f1 = d2; mr_x = rx; mr_y = ry
						elif d2 < f2:
							f3 = f2; r3_x = r2_x; r3_y = r2_y
							f2 = d2; r2_x = rx; r2_y = ry
						elif d2 < f3:
							f3 = d2; r3_x = rx; r3_y = ry
				var ed := 1.0
				var d2x := r2_x - mr_x
				var d2y := r2_y - mr_y
				var dl2 := sqrt(d2x * d2x + d2y * d2y)
				if dl2 > 0.0001:
					var e2 := ((mr_x + r2_x) * 0.5 * d2x + (mr_y + r2_y) * 0.5 * d2y) / dl2
					if e2 < ed:
						ed = e2
				var d3x := r3_x - mr_x
				var d3y := r3_y - mr_y
				var dl3 := sqrt(d3x * d3x + d3y * d3y)
				if dl3 > 0.0001:
					var e3 := ((mr_x + r3_x) * 0.5 * d3x + (mr_y + r3_y) * 0.5 * d3y) / dl3
					if e3 < ed:
						ed = e3
				var g_final := clampf(ed * 1.45, 0.0, 1.0)

				var x1_0 := x >> 2
				var x1_1 := (x1_0 + 1) & 63
				var t1 := float(x & 3) * 0.25
				var b1_v := lerpf(float(data_b1[row_b1 + x1_0]), float(data_b1[row_b1 + x1_1]), t1) * (1.0 / 255.0)
				var x2_0 := x >> 1
				var x2_1 := (x2_0 + 1) & 127
				var t2 := float(x & 1) * 0.5
				var b2_v := lerpf(float(data_b2[row_b2 + x2_0]), float(data_b2[row_b2 + x2_1]), t2) * (1.0 / 255.0)
				var b_final := clampf(b1_v * 0.68 + b2_v * 0.32, 0.0, 1.0)

				var av := float(data_a[idx_1]) * (1.0 / 255.0)
				var h_sp := ((x * 73856093) ^ (y * 19349663)) & 1023
				var spark_imp := 1.0 if h_sp > 998 else (0.78 if h_sp > 978 else 0.0)
				var a_final := clampf(av * 0.78 + spark_imp * 0.42, 0.0, 1.0)

				bytes[idx_b] = clampi(int(r_final * 255.0 + 0.5), 0, 255)
				bytes[idx_b + 1] = clampi(int(g_final * 255.0 + 0.5), 0, 255)
				bytes[idx_b + 2] = clampi(int(b_final * 255.0 + 0.5), 0, 255)
				bytes[idx_b + 3] = clampi(int(a_final * 255.0 + 0.5), 0, 255)
				idx_b += 4
				idx_1 += 1

	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func create_all() -> Array[ShaderMaterial]:
	var atlas := get_noise_atlas()
	var is_web := OS.has_feature("web")
	var mats: Array[ShaderMaterial] = []
	mats.resize(SCHEMA.BATCH_COUNT)
	mats[SCHEMA.BATCH_SHELL_SOLID] = _make(_SHADER_SHELL_SOLID_WEB if is_web else _SHADER_SHELL_SOLID, 0, atlas)
	mats[SCHEMA.BATCH_SHELL_ADD] = _make(_SHADER_SHELL_ADD_WEB if is_web else _SHADER_SHELL_ADD, 1, atlas)
	mats[SCHEMA.BATCH_GROUND_DECAL] = _make(_SHADER_GROUND_DECAL_WEB if is_web else _SHADER_GROUND_DECAL, 2, atlas)
	mats[SCHEMA.BATCH_PARTICLE_ALPHA] = _make(_SHADER_PARTICLE_ALPHA_WEB if is_web else _SHADER_PARTICLE_ALPHA, 3, atlas)
	mats[SCHEMA.BATCH_SLASH_RIBBON] = _make(_SHADER_SLASH_RIBBON_WEB if is_web else _SHADER_SLASH_RIBBON, 4, atlas)
	mats[SCHEMA.BATCH_BEAM_CYL] = _make(_SHADER_BEAM_CYL_WEB if is_web else _SHADER_BEAM_CYL, 5, atlas)
	mats[SCHEMA.BATCH_PARTICLE_ADD] = _make(_SHADER_PARTICLE_ADD_WEB if is_web else _SHADER_PARTICLE_ADD, 6, atlas)
	return mats


static func create_fungal_material() -> ShaderMaterial:
	var atlas := get_noise_atlas()
	var is_web := OS.has_feature("web")
	return _make(_SHADER_FUNGAL_SOLID_WEB if is_web else _SHADER_FUNGAL_SOLID, 0, atlas)


static func create_ice_spire_material() -> ShaderMaterial:
	var atlas := get_noise_atlas()
	var is_web := OS.has_feature("web")
	return _make(_SHADER_ICE_SPIRE_SOLID_WEB if is_web else _SHADER_ICE_SPIRE_SOLID, 0, atlas)


static func _make(code: String, priority: int = 0, atlas: ImageTexture = null) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = priority
	if atlas != null:
		mat.set_shader_parameter("noise_atlas", atlas)
	return mat


# Batch 0: PARTICLE_ADD (Blackbody Wispy Fire/Ember Streaks, Chromatic Anamorphic Flares, Rotating Elden Glyphs, 6-Fold Dendritic Snowflakes)
const _SHADER_PARTICLE_ADD := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying float v_world_y;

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

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

vec3 blackbody_ramp(vec3 lin_rgb, float heat, float hot) {
	float h = clamp(heat, 0.0, 1.0);
	float cool_bias = smoothstep(0.06, 0.44, lin_rgb.b - lin_rgb.r);
	float luma = max(dot(lin_rgb, vec3(0.299, 0.587, 0.114)), 0.001);
	// Warm physical blackbody: deep crimson ember -> blazing orange -> incandescent gold -> white-hot pinpoint
	vec3 warm_crimson = pow(max(lin_rgb, vec3(0.0)), vec3(1.42)) * vec3(1.18, 0.46, 0.24);
	vec3 warm_ember = lin_rgb * vec3(1.24, 0.88, 0.52) + vec3(0.10, 0.025, 0.0) * luma;
	vec3 warm_gold = mix(lin_rgb * vec3(1.22, 1.12, 0.78), vec3(1.0, 0.84, 0.46), 0.44);
	// Cool arcane/frost blackbody: deep sapphire/void -> electric cyan/violet -> glacial ice-white
	vec3 cool_deep = pow(max(lin_rgb, vec3(0.0)), vec3(1.36)) * vec3(0.68, 0.86, 1.22);
	vec3 cool_mid = lin_rgb * vec3(0.84, 1.08, 1.24) + vec3(0.0, 0.04, 0.10) * lin_rgb.b;
	vec3 cool_bright = mix(lin_rgb * vec3(0.92, 1.14, 1.22), vec3(0.76, 0.95, 1.0), 0.40);

	vec3 low_col = mix(warm_crimson, cool_deep, cool_bias);
	vec3 mid_col = mix(warm_ember, cool_mid, cool_bias);
	vec3 hi_col = mix(warm_gold, cool_bright, cool_bias);
	vec3 body = mix(low_col, mid_col, smoothstep(0.05, 0.48, h));
	body = mix(body, hi_col, smoothstep(0.45, 0.90, h));

	vec3 incand = mix(vec3(1.0, 0.96, 0.84), vec3(0.92, 0.98, 1.0), cool_bias);
	float cw = pow(clamp(hot, 0.0, 1.0), 2.35) * 0.72;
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
	v_world_y = (MODEL_MATRIX[3].xyz + wr * VERTEX.x + wu * VERTEX.y + wf * VERTEX.z).y;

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
	if (r > 1.0) {
		discard;
	}
	int style = int(floor(v_custom.y + 0.5));
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.25);

	float mask = 0.0;
	float heat = 0.0;
	float hot = 0.0;
	vec3 chroma_mod = vec3(1.0);

	if (style == 1) {
		// Fluid wispy calligraphic fire/ember comet streak driven by noise_atlas.b & .a
		float tail_w = smoothstep(0.36, -0.88, p.y);
		vec4 n_flow = texture(noise_atlas, vec2(p.y * 0.45 - age * 1.65, p.x * 0.65 + 0.23));
		float px = p.x + (n_flow.b - 0.5) * 0.28 * tail_w;
		float sharpness = mix(46.0, 16.0, smoothstep(-0.88, 0.44, p.y));
		float core_x = exp(-px * px * sharpness);
		float halo_x = exp(-px * px * 6.8);
		vec4 n_tail = texture(noise_atlas, vec2(p.y * 0.85 - age * 2.4 + n_flow.r * 0.25, px * 1.35));
		float wisp_erode = smoothstep(0.22, 0.78, n_tail.b * 0.75 + n_tail.r * 0.25 + smoothstep(-0.82, 0.22, p.y) * 0.50);
		float sparks = smoothstep(0.70, 0.94, n_tail.a) * exp(-px * px * 10.0) * tail_w;
		float taper = smoothstep(-1.0, -0.06, p.y) * smoothstep(1.0, 0.24, p.y);
		float dy_head = p.y - 0.28;
		float head = exp(-(p.x * p.x * 28.0 + dy_head * dy_head * 11.5));
		float body_m = (core_x * 1.32 + halo_x * 0.38) * mix(1.0, wisp_erode, tail_w * 0.86) + sparks * 0.85;
		mask = (body_m + head * 1.05) * taper;
		heat = clamp(core_x * 0.78 + head * 1.0 + n_tail.b * 0.32 + sparks * 0.5, 0.0, 1.0);
		hot = clamp(head * 1.15 + core_x * exp(-dy_head * dy_head * 4.8) * 0.88 + sparks * 0.55, 0.0, 1.0);
	} else if (style == 2) {
		// Crisp Soulsborne Site of Grace / Parry chromatic anamorphic cross-flare
		float grit = texture(noise_atlas, p * 0.65 + vec2(age * 0.35, -age * 0.25)).a;
		float shimmer = 0.90 + 0.16 * sin(age * 16.0 + grit * 9.0);
		float h_needle = exp(-abs(p.y) * 34.0) * exp(-abs(p.x) * 1.55) * 1.48;
		float h_anam = exp(-abs(p.y) * 10.5) * exp(-abs(p.x) * 2.2) * 0.38;
		float v_needle = exp(-abs(p.x) * 30.0) * exp(-abs(p.y) * 2.35) * 1.15;
		vec2 dp = vec2(p.x + p.y, p.x - p.y) * 0.70710678;
		float diag = (exp(-abs(dp.y) * 38.0) * exp(-abs(dp.x) * 4.5)
			+ exp(-abs(dp.x) * 38.0) * exp(-abs(dp.y) * 4.5)) * 0.52;
		float ring_out = smoothstep(0.028, 0.004, abs(r - 0.48)) * 0.62;
		float ring_in = smoothstep(0.020, 0.003, abs(r - 0.23)) * 0.34;
		float core = exp(-r * r * 28.0) * 1.42;
		float halo = exp(-r * r * 4.2) * 0.26;
		float clip_r = smoothstep(1.0, 0.82, r);
		mask = (h_needle + h_anam + v_needle + diag + ring_out + ring_in + core + halo) * shimmer * clip_r;
		heat = clamp(core + (h_needle + v_needle) * 0.68 + ring_out * 0.55, 0.0, 1.0);
		hot = clamp(core * 1.18 + (h_needle + v_needle) * 0.58, 0.0, 1.0);
		// Optical chromatic dispersion on diffraction rings & horizontal anamorphic wings
		float edge_r = smoothstep(0.14, 0.78, r);
		float r_ring = smoothstep(0.026, 0.004, abs(r - 0.505)) * 0.46;
		float b_ring = smoothstep(0.026, 0.004, abs(r - 0.455)) * 0.46;
		float anam_split = exp(-abs(p.y) * 20.0) * smoothstep(0.20, 0.82, abs(p.x)) * 0.36;
		chroma_mod = mix(vec3(1.0), vec3(1.18, 0.98, 0.84), edge_r * 0.48);
		chroma_mod += vec3(r_ring + anam_split * 0.65, 0.0, b_ring + anam_split * 0.85);
	} else if (style == 3) {
		// Rotating Elden Ring / Carian engraved micro-glyph
		float rot_a = age * 2.4;
		vec2 rp1 = rot2(p, rot_a);
		vec2 rp2 = rot2(p, -rot_a * 1.4);
		float ang1 = r > 1e-5 ? atan(rp1.y, rp1.x) : 0.0;
		float ang2 = r > 1e-5 ? atan(rp2.y, rp2.x) : 0.0;
		float etch = 0.82 + 0.32 * texture(noise_atlas, rp1 * 0.85 + vec2(0.17, 0.41)).a;
		float ring_o = smoothstep(0.032, 0.006, abs(r - 0.80)) * 1.22;
		float ring_m = smoothstep(0.024, 0.005, abs(r - 0.66)) * 0.72;
		float ring_i = smoothstep(0.028, 0.006, abs(r - 0.50)) * 0.98;
		float band = smoothstep(0.52, 0.56, r) * smoothstep(0.78, 0.74, r);
		float seg_arcs = smoothstep(0.22, 0.80, sin(ang2 * 6.0)) * smoothstep(0.028, 0.006, abs(r - 0.65)) * 1.12;
		float ticks = smoothstep(0.78, 0.96, cos(ang1 * 12.0)) * band * 0.88;
		float sq1 = max(abs(rp1.x), abs(rp1.y));
		vec2 rq45 = rot2(rp1, 0.785398);
		float sq2 = max(abs(rq45.x), abs(rq45.y));
		float star_sq = (smoothstep(0.028, 0.005, abs(sq1 - 0.35)) + smoothstep(0.028, 0.005, abs(sq2 - 0.35))) * 0.92;
		float stave = smoothstep(0.024, 0.005, abs(rp2.x)) * smoothstep(0.46, 0.36, abs(rp2.y)) * 0.85;
		float center_pip = exp(-r * r * 38.0) * 1.38;
		float glow = exp(-r * r * 4.6) * 0.32;
		float clip_r = smoothstep(1.0, 0.86, r);
		mask = ((ring_o + ring_m + ring_i + seg_arcs + ticks + star_sq + stave) * etch + center_pip + glow) * clip_r;
		heat = clamp(ring_o * 0.75 + star_sq * 0.72 + center_pip, 0.0, 1.0);
		hot = clamp(center_pip * 1.10 + (ring_o + star_sq + stave) * 0.52, 0.0, 1.0);
	} else if (style == 7) {
		// Crisp 6-fold dendritic crystalline snowflake with 3-tier 60-deg barbs & faceted prism glint
		float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
		float a6 = abs(mod(ang + 3.1415926, 1.0471975) - 0.5235987);
		vec2 fp = vec2(cos(a6), sin(a6)) * r;
		float spine_w = mix(0.036, 0.012, clamp(fp.x, 0.0, 1.0));
		float spine = smoothstep(spine_w, 0.004, fp.y) * smoothstep(0.94, 0.84, fp.x) * smoothstep(0.0, 0.05, fp.x);
		float b1_d = abs((fp.x - 0.27) * 0.866025 - fp.y * 0.5);
		float b1_l = (fp.x - 0.27) * 0.5 + fp.y * 0.866025;
		float barb1 = smoothstep(0.024, 0.004, b1_d) * smoothstep(0.0, 0.035, b1_l) * smoothstep(0.34, 0.25, b1_l);
		float b2_d = abs((fp.x - 0.50) * 0.866025 - fp.y * 0.5);
		float b2_l = (fp.x - 0.50) * 0.5 + fp.y * 0.866025;
		float barb2 = smoothstep(0.022, 0.004, b2_d) * smoothstep(0.0, 0.035, b2_l) * smoothstep(0.25, 0.18, b2_l);
		float b3_d = abs((fp.x - 0.71) * 0.866025 - fp.y * 0.5);
		float b3_l = (fp.x - 0.71) * 0.5 + fp.y * 0.866025;
		float barb3 = smoothstep(0.018, 0.004, b3_d) * smoothstep(0.0, 0.025, b3_l) * smoothstep(0.16, 0.10, b3_l);
		float hex_r = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866025);
		float hex_rim = smoothstep(0.028, 0.005, abs(hex_r - 0.25)) * 1.10;
		float facet = texture(noise_atlas, p * 0.9 + vec2(age * 0.2, -age * 0.15)).g;
		float glint = (0.68 + 0.32 * cos(ang * 6.0 + age * 11.0 + facet * 5.0)) * exp(-r * r * 12.0);
		float core = exp(-r * r * 28.0) * 1.22;
		float aura = exp(-r * r * 4.5) * 0.26;
		mask = (spine * 1.26 + (barb1 + barb2 * 0.94 + barb3 * 0.82) * 0.98 + hex_rim + glint * 0.62 + core + aura) * smoothstep(1.0, 0.86, r);
		heat = clamp(spine * 0.82 + hex_rim * 0.78 + core, 0.0, 1.0);
		hot = clamp(core + glint * 0.80 + spine * 0.58, 0.0, 1.0);
	} else if (style == 8) {
		// Style 8 (PARTICLE_SPORE): Delicate bioluminescent fungal spore orb with eccentric nucleus & firefly twinkle
		vec4 sp_n = texture(noise_atlas, p * 0.75 + vec2(age * 0.28, -age * 0.22));
		float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
		float cilia = 0.94 + 0.06 * cos(ang * 5.0 + sp_n.r * 5.0 + age * 3.5);
		float rw = r / cilia;
		float nucleus = exp(-dot(p - vec2(0.06, -0.05), p - vec2(0.06, -0.05)) * 42.0) * 1.50;
		float cell = exp(-rw * rw * 9.5) * 0.78;
		float membrane = smoothstep(0.08, 0.015, abs(rw - 0.36)) * 0.34;
		float soft_halo = pow(max(0.0, 1.0 - r), 2.5) * 0.36;
		float twinkle = 0.62 + 0.52 * pow(max(0.0, 0.5 + 0.5 * sin(TIME * 6.2 + age * 21.0 + sp_n.a * 16.0)), 2.4);
		float clip_r = smoothstep(1.0, 0.80, r);
		mask = (nucleus + cell + membrane + soft_halo) * twinkle * clip_r;
		heat = clamp(nucleus * 0.95 + cell * 0.60 + membrane * 0.45, 0.0, 1.0);
		hot = clamp(nucleus * 1.18 + membrane * 0.28, 0.0, 1.0);
		chroma_mod = mix(vec3(0.92, 1.14, 1.08), vec3(1.10, 0.98, 1.14), smoothstep(0.28, 0.85, r) * 0.36);
	} else {
		// Style 0 (default): Fluid wispy curling flame/ember plasma + white-hot pinpoint core + micro-sparks
		vec4 ns1 = texture(noise_atlas, vec2(p.y * 0.52 - age * 0.95, p.x * 0.52 + age * 0.35));
		vec4 ns2 = texture(noise_atlas, p * 0.95 + vec2(ns1.b - 0.5, -age * 1.35) * 0.45);
		float wisp = ns1.b * 0.62 + ns2.r * 0.38;
		float rw = r + (wisp - 0.5) * 0.28 * smoothstep(0.05, 0.62, r);
		float core = exp(-r * r * 30.0) * 1.36;
		float plasma = exp(-rw * rw * 5.4) * (0.58 + 0.64 * wisp);
		float aura = pow(max(0.0, 1.0 - r), 2.4) * 0.32;
		float spark_x = exp(-abs(p.y) * 28.0) * exp(-abs(p.x) * 4.4);
		float spark_y = exp(-abs(p.x) * 28.0) * exp(-abs(p.y) * 4.4);
		float sparkle = (spark_x + spark_y) * 0.28 * (0.70 + 0.30 * sin(age * 20.0 + ns2.a * 8.0));
		float grit_flecks = smoothstep(0.76, 0.95, ns2.a) * exp(-r * r * 3.8) * 0.42;
		float flicker = 0.88 + 0.16 * sin(age * 18.0 + wisp * 9.0);
		mask = (core + plasma + aura + sparkle + grit_flecks) * flicker * smoothstep(1.0, 0.84, r);
		heat = clamp(core * 1.0 + plasma * 0.88 + grit_flecks * 0.6, 0.0, 1.0);
		hot = clamp(core * 1.12 + sparkle * 0.78 + grit_flecks * 0.65, 0.0, 1.0);
		chroma_mod = mix(vec3(1.0), vec3(1.12, 0.96, 0.86), smoothstep(0.24, 0.84, r) * 0.38);
	}

	float raw_depth = textureLod(depth_tex, SCREEN_UV, 0.0).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_soft = smoothstep(0.0, 0.24, scene_z - frag_z);
	float floor_soft = smoothstep(-0.04, 0.10, v_world_y);
	float a = clamp(mask * v_color.a * depth_soft * floor_soft, 0.0, 1.0);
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

# WebGL2-optimized Batch 0: PARTICLE_ADD (zero hint_depth_texture FBO copy, analytical world-floor soft cushion)
const _SHADER_PARTICLE_ADD_WEB := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying float v_world_y;

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

vec3 blackbody_ramp(vec3 lin_rgb, float heat, float hot) {
	float h = clamp(heat, 0.0, 1.0);
	float cool_bias = smoothstep(0.06, 0.44, lin_rgb.b - lin_rgb.r);
	float luma = max(dot(lin_rgb, vec3(0.299, 0.587, 0.114)), 0.001);
	vec3 warm_crimson = pow(max(lin_rgb, vec3(0.0)), vec3(1.42)) * vec3(1.18, 0.46, 0.24);
	vec3 warm_ember = lin_rgb * vec3(1.24, 0.88, 0.52) + vec3(0.10, 0.025, 0.0) * luma;
	vec3 warm_gold = mix(lin_rgb * vec3(1.22, 1.12, 0.78), vec3(1.0, 0.84, 0.46), 0.44);
	vec3 cool_deep = pow(max(lin_rgb, vec3(0.0)), vec3(1.36)) * vec3(0.68, 0.86, 1.22);
	vec3 cool_mid = lin_rgb * vec3(0.84, 1.08, 1.24) + vec3(0.0, 0.04, 0.10) * lin_rgb.b;
	vec3 cool_bright = mix(lin_rgb * vec3(0.92, 1.14, 1.22), vec3(0.76, 0.95, 1.0), 0.40);
	vec3 low_col = mix(warm_crimson, cool_deep, cool_bias);
	vec3 mid_col = mix(warm_ember, cool_mid, cool_bias);
	vec3 hi_col = mix(warm_gold, cool_bright, cool_bias);
	vec3 body = mix(low_col, mid_col, smoothstep(0.05, 0.48, h));
	body = mix(body, hi_col, smoothstep(0.45, 0.90, h));
	vec3 incand = mix(vec3(1.0, 0.96, 0.84), vec3(0.92, 0.98, 1.0), cool_bias);
	float cw = pow(clamp(hot, 0.0, 1.0), 2.35) * 0.72;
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
		if (sx > 0.0001) { right2 = bx.xy / sx; }
		if (sy > 0.0001) { up2 = by.xy / sy; }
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
	v_world_y = (MODEL_MATRIX[3].xyz + wr * VERTEX.x + wu * VERTEX.y + wf * VERTEX.z).y;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(wr, 0.0), vec4(wu, 0.0), vec4(wf, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	int style = int(floor(v_custom.y + 0.5));
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.25);
	float mask = 0.0;
	float heat = 0.0;
	float hot = 0.0;
	vec3 chroma_mod = vec3(1.0);
	if (style == 1) {
		float tail_w = smoothstep(0.36, -0.88, p.y);
		vec4 n_flow = texture(noise_atlas, vec2(p.y * 0.45 - age * 1.65, p.x * 0.65 + 0.23));
		float px = p.x + (n_flow.b - 0.5) * 0.28 * tail_w;
		float sharpness = mix(46.0, 16.0, smoothstep(-0.88, 0.44, p.y));
		float core_x = exp(-px * px * sharpness);
		float halo_x = exp(-px * px * 6.8);
		vec4 n_tail = texture(noise_atlas, vec2(p.y * 0.85 - age * 2.4 + n_flow.r * 0.25, px * 1.35));
		float wisp_erode = smoothstep(0.22, 0.78, n_tail.b * 0.75 + n_tail.r * 0.25 + smoothstep(-0.82, 0.22, p.y) * 0.50);
		float sparks = smoothstep(0.70, 0.94, n_tail.a) * exp(-px * px * 10.0) * tail_w;
		float taper = smoothstep(-1.0, -0.06, p.y) * smoothstep(1.0, 0.24, p.y);
		float dy_head = p.y - 0.28;
		float head = exp(-(p.x * p.x * 28.0 + dy_head * dy_head * 11.5));
		mask = ((core_x * 1.32 + halo_x * 0.38) * mix(1.0, wisp_erode, tail_w * 0.86) + sparks * 0.85 + head * 1.05) * taper;
		heat = clamp(core_x * 0.78 + head * 1.0 + n_tail.b * 0.32 + sparks * 0.5, 0.0, 1.0);
		hot = clamp(head * 1.15 + core_x * exp(-dy_head * dy_head * 4.8) * 0.88 + sparks * 0.55, 0.0, 1.0);
	} else if (style == 2) {
		float grit = texture(noise_atlas, p * 0.65 + vec2(age * 0.35, -age * 0.25)).a;
		float shimmer = 0.90 + 0.16 * sin(age * 16.0 + grit * 9.0);
		float h_needle = exp(-abs(p.y) * 34.0) * exp(-abs(p.x) * 1.55) * 1.48;
		float h_anam = exp(-abs(p.y) * 10.5) * exp(-abs(p.x) * 2.2) * 0.38;
		float v_needle = exp(-abs(p.x) * 30.0) * exp(-abs(p.y) * 2.35) * 1.15;
		vec2 dp = vec2(p.x + p.y, p.x - p.y) * 0.70710678;
		float diag = (exp(-abs(dp.y) * 38.0) * exp(-abs(dp.x) * 4.5) + exp(-abs(dp.x) * 38.0) * exp(-abs(dp.y) * 4.5)) * 0.52;
		float ring_out = smoothstep(0.028, 0.004, abs(r - 0.48)) * 0.62;
		float ring_in = smoothstep(0.020, 0.003, abs(r - 0.23)) * 0.34;
		float core = exp(-r * r * 28.0) * 1.42;
		float halo = exp(-r * r * 4.2) * 0.26;
		mask = (h_needle + h_anam + v_needle + diag + ring_out + ring_in + core + halo) * shimmer * smoothstep(1.0, 0.82, r);
		heat = clamp(core + (h_needle + v_needle) * 0.68 + ring_out * 0.55, 0.0, 1.0);
		hot = clamp(core * 1.18 + (h_needle + v_needle) * 0.58, 0.0, 1.0);
		float edge_r = smoothstep(0.14, 0.78, r);
		chroma_mod = mix(vec3(1.0), vec3(1.18, 0.98, 0.84), edge_r * 0.48);
	} else if (style == 3) {
		float rot_a = age * 2.4;
		vec2 rp1 = rot2(p, rot_a);
		vec2 rp2 = rot2(p, -rot_a * 1.4);
		float ang1 = r > 1e-5 ? atan(rp1.y, rp1.x) : 0.0;
		float ang2 = r > 1e-5 ? atan(rp2.y, rp2.x) : 0.0;
		float etch = 0.82 + 0.32 * texture(noise_atlas, rp1 * 0.85 + vec2(0.17, 0.41)).a;
		float ring_o = smoothstep(0.032, 0.006, abs(r - 0.80)) * 1.22;
		float ring_m = smoothstep(0.024, 0.005, abs(r - 0.66)) * 0.72;
		float ring_i = smoothstep(0.028, 0.006, abs(r - 0.50)) * 0.98;
		float band = smoothstep(0.52, 0.56, r) * smoothstep(0.78, 0.74, r);
		float seg_arcs = smoothstep(0.22, 0.80, sin(ang2 * 6.0)) * smoothstep(0.028, 0.006, abs(r - 0.65)) * 1.12;
		float ticks = smoothstep(0.78, 0.96, cos(ang1 * 12.0)) * band * 0.88;
		float sq1 = max(abs(rp1.x), abs(rp1.y));
		vec2 rq45 = rot2(rp1, 0.785398);
		float sq2 = max(abs(rq45.x), abs(rq45.y));
		float star_sq = (smoothstep(0.028, 0.005, abs(sq1 - 0.35)) + smoothstep(0.028, 0.005, abs(sq2 - 0.35))) * 0.92;
		float stave = smoothstep(0.024, 0.005, abs(rp2.x)) * smoothstep(0.46, 0.36, abs(rp2.y)) * 0.85;
		float center_pip = exp(-r * r * 38.0) * 1.38;
		float glow = exp(-r * r * 4.6) * 0.32;
		mask = ((ring_o + ring_m + ring_i + seg_arcs + ticks + star_sq + stave) * etch + center_pip + glow) * smoothstep(1.0, 0.86, r);
		heat = clamp(ring_o * 0.75 + star_sq * 0.72 + center_pip, 0.0, 1.0);
		hot = clamp(center_pip * 1.10 + (ring_o + star_sq + stave) * 0.52, 0.0, 1.0);
	} else if (style == 7) {
		float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
		float a6 = abs(mod(ang + 3.1415926, 1.0471975) - 0.5235987);
		vec2 fp = vec2(cos(a6), sin(a6)) * r;
		float spine_w = mix(0.036, 0.012, clamp(fp.x, 0.0, 1.0));
		float spine = smoothstep(spine_w, 0.004, fp.y) * smoothstep(0.94, 0.84, fp.x) * smoothstep(0.0, 0.05, fp.x);
		float b1_d = abs((fp.x - 0.27) * 0.866025 - fp.y * 0.5);
		float b1_l = (fp.x - 0.27) * 0.5 + fp.y * 0.866025;
		float barb1 = smoothstep(0.024, 0.004, b1_d) * smoothstep(0.0, 0.035, b1_l) * smoothstep(0.34, 0.25, b1_l);
		float b2_d = abs((fp.x - 0.50) * 0.866025 - fp.y * 0.5);
		float b2_l = (fp.x - 0.50) * 0.5 + fp.y * 0.866025;
		float barb2 = smoothstep(0.022, 0.004, b2_d) * smoothstep(0.0, 0.035, b2_l) * smoothstep(0.25, 0.18, b2_l);
		float hex_r = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866025);
		float hex_rim = smoothstep(0.028, 0.005, abs(hex_r - 0.25)) * 1.10;
		float core = exp(-r * r * 28.0) * 1.22;
		float aura = exp(-r * r * 4.5) * 0.26;
		mask = (spine * 1.26 + (barb1 + barb2 * 0.94) * 0.98 + hex_rim + core + aura) * smoothstep(1.0, 0.86, r);
		heat = clamp(spine * 0.82 + hex_rim * 0.78 + core, 0.0, 1.0);
		hot = clamp(core + spine * 0.58, 0.0, 1.0);
	} else if (style == 8) {
		vec4 sp_n = texture(noise_atlas, p * 0.75 + vec2(age * 0.28, -age * 0.22));
		float nucleus = exp(-dot(p - vec2(0.08, -0.06), p - vec2(0.08, -0.06)) * 34.0) * 1.45;
		float cell = exp(-r * r * 6.8) * 0.88;
		float membrane = smoothstep(0.11, 0.02, abs(r - 0.44)) * 0.52;
		float soft_halo = pow(max(0.0, 1.0 - r), 2.1) * 0.42;
		float twinkle = 0.62 + 0.52 * pow(max(0.0, 0.5 + 0.5 * sin(TIME * 6.2 + age * 21.0 + sp_n.a * 16.0)), 2.4);
		mask = (nucleus + cell + membrane + soft_halo) * twinkle * smoothstep(1.0, 0.80, r);
		heat = clamp(nucleus * 0.92 + cell * 0.62 + membrane * 0.55, 0.0, 1.0);
		hot = clamp(nucleus * 1.15 + membrane * 0.35, 0.0, 1.0);
		chroma_mod = mix(vec3(0.92, 1.14, 1.08), vec3(1.12, 0.98, 1.16), smoothstep(0.28, 0.85, r) * 0.42);
	} else {
		vec4 ns1 = texture(noise_atlas, vec2(p.y * 0.52 - age * 0.95, p.x * 0.52 + age * 0.35));
		vec4 ns2 = texture(noise_atlas, p * 0.95 + vec2(ns1.b - 0.5, -age * 1.35) * 0.45);
		float wisp = ns1.b * 0.62 + ns2.r * 0.38;
		float rw = r + (wisp - 0.5) * 0.28 * smoothstep(0.05, 0.62, r);
		float core = exp(-r * r * 30.0) * 1.36;
		float plasma = exp(-rw * rw * 5.4) * (0.58 + 0.64 * wisp);
		float aura = pow(max(0.0, 1.0 - r), 2.4) * 0.32;
		float sparkle = (exp(-abs(p.y) * 28.0) * exp(-abs(p.x) * 4.4) + exp(-abs(p.x) * 28.0) * exp(-abs(p.y) * 4.4)) * 0.28;
		float grit_flecks = smoothstep(0.76, 0.95, ns2.a) * exp(-r * r * 3.8) * 0.42;
		mask = (core + plasma + aura + sparkle + grit_flecks) * (0.88 + 0.16 * sin(age * 18.0 + wisp * 9.0)) * smoothstep(1.0, 0.84, r);
		heat = clamp(core * 1.0 + plasma * 0.88 + grit_flecks * 0.6, 0.0, 1.0);
		hot = clamp(core * 1.12 + sparkle * 0.78 + grit_flecks * 0.65, 0.0, 1.0);
		chroma_mod = mix(vec3(1.0), vec3(1.12, 0.96, 0.86), smoothstep(0.24, 0.84, r) * 0.38);
	}
	float floor_soft = smoothstep(-0.04, 0.10, v_world_y);
	float a = clamp(mask * v_color.a * floor_soft, 0.0, 1.0);
	if (a < 0.002) { discard; }
	float gain = 0.55 + log2(1.0 + hdr) * 0.72;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = blackbody_ramp(lin_rgb, heat, hot) * chroma_mod * gain;
	ALPHA = a;
}
"""


# Batch 1: PARTICLE_ALPHA (True 3D Finite-Difference Normal-Mapped Volumetric Smoke, Veined Erdtree Leaves, Glossy Blood, Glacial Vapour)
const _SHADER_PARTICLE_ALPHA := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec2 v_light2;

float cloud_height(vec2 p, float age) {
	vec2 drift = vec2(age * 0.24, -age * 0.36);
	vec4 w = texture(noise_atlas, p * 0.26 + drift * 0.75);
	vec2 warp = vec2(w.r - 0.5, w.b - 0.5) * 0.24;
	vec4 n1 = texture(noise_atlas, p * 0.38 + warp + drift);
	vec4 n2 = texture(noise_atlas, p * 0.82 - warp * 0.85 + drift * 1.45 + vec2(0.37, 0.61));
	return clamp(n1.r * 0.68 + n2.r * 0.24 + n2.b * 0.08, 0.0, 1.0);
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

	// Project warm sunlit Erdtree key light (0.6, 0.8) into billboard UV space (quad UV.y=0 is +Y up)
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

	float raw_depth = textureLod(depth_tex, SCREEN_UV, 0.0).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_diff = scene_z - frag_z;

	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 col = lin_rgb;
	float mask = 0.0;
	float depth_fade = smoothstep(0.0, 0.55, depth_diff);

	vec3 key_l = normalize(vec3(v_light2.x, -v_light2.y, 0.64));

	if (style == 5) {
		// Razor veined golden Erdtree leaf / charred ash ember with glowing scorch burn-front
		depth_fade = smoothstep(0.0, 0.16, depth_diff);
		vec4 nl = texture(noise_atlas, p * 0.55 + vec2(age * 0.12, -age * 0.10));
		float curve = sin(p.y * 2.65) * 0.12;
		float lx = p.x - curve;
		float ly = p.y;
		float tip_env = pow(max(0.0, 1.0 - ly * ly * 1.24), 0.68) * (0.49 - 0.11 * ly);
		float serrate = (nl.a - 0.5) * 0.095 + sin(ly * 26.0) * 0.012;
		float leaf_sdf = abs(lx) - (tip_env + serrate);
		float base_mask = smoothstep(0.055, -0.018, leaf_sdf) * smoothstep(0.93, 0.80, abs(ly));
		// Razor central midrib + arched pinnate lateral veins + subtle leaf fiber grain
		float midrib = smoothstep(0.036, 0.006, abs(lx)) * smoothstep(0.86, 0.08, abs(ly));
		float vein_phase = ly * 20.0 - pow(abs(lx) + 0.01, 0.85) * 24.0;
		float lateral = smoothstep(0.76, 0.97, sin(vein_phase)) * smoothstep(0.44, 0.04, abs(lx)) * 0.34;
		float fiber = (nl.b - 0.5) * 0.14;
		// Curled 3D leaf normal & golden metallic ridge specular
		vec3 leaf_n = normalize(vec3(lx * 1.35 + midrib * sign(lx) * 0.25, -ly * 0.45, 0.82));
		float ndl_l = clamp(dot(leaf_n, key_l) * 0.6 + 0.48, 0.18, 1.25);
		vec3 half_l = normalize(key_l + vec3(0.0, 0.0, 1.0));
		float gold_spec = pow(max(0.0, dot(leaf_n, half_l)), 28.0) * (0.45 + 0.65 * midrib);
		// Advancing glowing scorch burn-front driven by noise_atlas.r + .a
		float burn_val = nl.r * 0.58 + nl.a * 0.14 + (ly * 0.5 + 0.5) * 0.32;
		float burn_line = clamp(age * 0.88 - 0.06, 0.0, 0.88);
		float burn_clip = smoothstep(burn_line - 0.035, burn_line + 0.055, burn_val);
		float char_band = smoothstep(burn_line + 0.19, burn_line + 0.04, burn_val) * burn_clip;
		float scorch_front = smoothstep(burn_line + 0.10, burn_line + 0.01, burn_val) * burn_clip;
		float rim_ember = smoothstep(-0.07, 0.025, leaf_sdf) * base_mask;
		mask = base_mask * mix(1.0, burn_clip, smoothstep(0.30, 0.95, age));
		vec3 leaf_lit = lin_rgb * (0.58 + 0.56 * ndl_l + midrib * 0.42 + lateral + fiber)
			+ mix(lin_rgb, vec3(1.0, 0.93, 0.68), 0.55) * gold_spec * 0.48;
		vec3 charred = mix(leaf_lit, vec3(0.032, 0.022, 0.020), char_band * 0.68);
		vec3 ember_glow = mix(vec3(1.15, 0.42, 0.10), vec3(1.0, 0.92, 0.62), scorch_front)
			* (0.85 + max(0.0, hdr - 0.5) * 1.15);
		col = charred + ember_glow * (scorch_front * 1.25 + rim_ember * max(0.0, hdr - 0.75) * 0.60);
	} else if (style == 6) {
		// Glossy wet arterial blood spray with finite-difference liquid dome normals & micro-spatter
		depth_fade = smoothstep(0.0, 0.18, depth_diff);
		vec4 nb = texture(noise_atlas, p * 0.48 + vec2(age * 0.14, -age * 0.22));
		vec4 nb_x = texture(noise_atlas, (p + vec2(0.05, 0.0)) * 0.48 + vec2(age * 0.14, -age * 0.22));
		vec4 nb_y = texture(noise_atlas, (p + vec2(0.0, 0.05)) * 0.48 + vec2(age * 0.14, -age * 0.22));
		float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
		float streak_warp = sin(ang * 5.0 + nb.b * 4.2) * 0.11 + (nb.r - 0.5) * 0.24;
		float d_main = length(p * vec2(1.22, 0.82) + vec2(0.0, 0.05)) + streak_warp;
		float d_s1 = length(p - vec2(0.46, -0.32)) * 2.50 + (nb.r - 0.5) * 0.16;
		float d_s2 = length(p - vec2(-0.42, -0.44)) * 3.00;
		float d_s3 = length(p - vec2(0.30, 0.48)) * 3.40;
		float d_s4 = length(p - vec2(-0.52, 0.22)) * 3.80;
		float d_s5 = length(p - vec2(0.14, -0.58)) * 4.10;
		float shape = min(min(d_main, d_s1), min(min(d_s2, d_s3), min(d_s4, d_s5)));
		mask = smoothstep(0.64, 0.40, shape) * smoothstep(1.0, 0.84, r);
		vec2 ripple = vec2(nb.r - nb_x.r, nb_y.r - nb.r) * 3.8;
		vec2 grad_p = p * 1.32 + ripple;
		float nz = sqrt(max(0.08, 1.0 - clamp(dot(grad_p, grad_p), 0.0, 0.92)));
		vec3 bn = normalize(vec3(grad_p.x, -grad_p.y, nz));
		vec3 h_dir = normalize(key_l + vec3(0.0, 0.0, 1.0));
		float wet_spec = pow(max(0.0, dot(bn, h_dir)), 64.0);
		float broad_gloss = pow(max(0.0, dot(bn, h_dir)), 14.0) * 0.24;
		float rim_trans = smoothstep(0.26, 0.56, shape) * 0.44;
		vec3 arterial = lin_rgb * (0.20 + 0.56 * max(0.0, dot(bn, key_l)) + rim_trans);
		col = arterial + mix(lin_rgb * vec3(1.3, 0.5, 0.4), vec3(1.0, 0.90, 0.86), 0.62)
			* (wet_spec * 0.72 + broad_gloss) * (0.55 + hdr * 0.24);
	} else if (style == 7) {
		// Curling glacial vapour with finite-difference 3D normals & twinkling diamond-dust glint
		float eps = 0.045;
		float d0 = cloud_height(p * 1.12, age);
		float dx = cloud_height((p + vec2(eps, 0.0)) * 1.12, age);
		float dy = cloud_height((p + vec2(0.0, eps)) * 1.12, age);
		float curl = texture(noise_atlas, vec2(p.x * 0.5 + age * 0.28, p.y * 0.5 - age * 0.34)).b;
		float radial = smoothstep(1.0, 0.14, r);
		float cloud = radial * (0.34 + 0.74 * d0 + 0.24 * curl);
		float thresh = 0.10 + age * 0.48;
		mask = smoothstep(thresh, thresh + 0.34, cloud) * smoothstep(1.0, 0.76, r);
		vec3 n_vap = normalize(vec3(p.x * 0.55 + (d0 - dx) * 5.2, -p.y * 0.55 + (dy - d0) * 5.2, 0.78));
		float ndl_v = clamp(dot(n_vap, key_l) * 0.55 + 0.48, 0.0, 1.0);
		vec3 shadow_c = lin_rgb * vec3(0.36, 0.48, 0.70);
		vec3 crest_c = lin_rgb * vec3(1.06, 1.16, 1.26);
		float rim_ice = smoothstep(thresh + 0.24, thresh + 0.02, cloud) * mask;
		// Twinkling diamond-dust suspended micro-sparkles from noise_atlas.a
		float dust_a = texture(noise_atlas, p * 1.35 + vec2(age * 0.22, -age * 0.18)).a;
		float dust_b = texture(noise_atlas, p * 2.10 + vec2(-age * 0.15, age * 0.26)).a;
		float twinkle = pow(max(0.0, 0.5 + 0.5 * sin(TIME * 8.5 + dust_a * 28.0 + age * 14.0)), 6.0);
		float sparkle = smoothstep(0.76, 0.94, dust_a * 0.65 + dust_b * 0.35) * twinkle;
		col = mix(shadow_c, crest_c, smoothstep(0.08, 0.92, ndl_v))
			+ vec3(0.76, 0.94, 1.0) * (rim_ice * 0.28 + sparkle * (1.15 + hdr * 0.75));
	} else if (style == 8) {
		// Style 8 (PARTICLE_SPORE): Silky internally-backlit bioluminescent fungal spore plume with soft 3D normals & twinkling micro-spores
		depth_fade = smoothstep(0.0, 0.48, depth_diff);
		float eps = 0.065;
		float d0 = cloud_height(p * 0.88, age);
		float dx = cloud_height((p + vec2(eps, 0.0)) * 0.88, age);
		float dy = cloud_height((p + vec2(0.0, eps)) * 0.88, age);
		float radial = pow(smoothstep(1.0, 0.08, r), 1.15);
		float edge_erode = radial * (0.38 + 0.86 * d0);
		float thresh = 0.12 + age * 0.44;
		mask = smoothstep(thresh, thresh + 0.46, edge_erode) * smoothstep(1.0, 0.72, r);

		float sphere_z = sqrt(max(0.18, 1.0 - clamp(r * r * 0.74, 0.0, 0.82)));
		vec3 raw_n = vec3(p.x * 0.56 + (d0 - dx) * 2.4, -p.y * 0.56 + (dy - d0) * 2.4, sphere_z * 0.94);
		vec3 n_cl = length(raw_n) > 1e-4 ? normalize(raw_n) : vec3(0.0, 0.0, 1.0);
		float ndl = dot(n_cl, key_l);
		float sun_key = smoothstep(-0.38, 0.82, ndl);
		float core_lume = smoothstep(0.32, 0.88, d0) * smoothstep(0.84, 0.10, r) * (1.0 - age * 0.38);

		// Deep mystical abyssal-teal shadow belly -> silky viridian-aqua mist -> luminous backlit spore heart
		vec3 deep_belly = lin_rgb * vec3(0.18, 0.28, 0.42);
		vec3 lit_plume = lin_rgb * vec3(0.88, 1.08, 1.04);
		vec3 inner_bio = mix(lin_rgb * vec3(0.75, 1.24, 1.16), vec3(0.42, 0.88, 0.78), 0.30);
		vec3 shaded = mix(deep_belly, lit_plume, sun_key);
		shaded = mix(shaded, inner_bio, core_lume * clamp(0.26 + hdr * 0.22, 0.22, 0.65));

		float thin_rim = smoothstep(thresh + 0.34, thresh + 0.03, edge_erode) * mask;
		float rim_view = pow(clamp(1.0 - max(n_cl.z, 0.0), 0.0, 1.0), 1.6);
		vec3 rim_glow = mix(inner_bio, vec3(0.76, 0.98, 0.92), 0.32) * (0.20 + rim_view * 0.26 + max(0.0, hdr - 0.5) * 0.32);

		// Delicate twinkling suspended micro-spores glinting inside the volumetric vapour
		float sp_a = texture(noise_atlas, p * 1.45 + vec2(age * 0.20, -age * 0.28)).a;
		float sp_b = texture(noise_atlas, p * 2.25 + vec2(-age * 0.16, age * 0.22)).a;
		float twk = pow(max(0.0, 0.5 + 0.5 * sin(TIME * 7.2 + sp_a * 26.0 + age * 14.0)), 4.5);
		float motes = smoothstep(0.76, 0.94, sp_a * 0.62 + sp_b * 0.38) * twk * smoothstep(0.90, 0.15, r);
		col = shaded + rim_glow * thin_rim + mix(inner_bio, vec3(0.95, 1.0, 0.96), 0.55) * motes * (1.10 + hdr * 0.72);
	} else {
		// Style 4 (default): True finite-difference 3D normal-mapped billowing volumetric smoke
		// Lambertian sunlit Erdtree key + cool twilight belly shadow + warm rim backscatter + deep ink/charcoal core
		float eps = 0.052;
		float d0 = cloud_height(p, age);
		float dx = cloud_height(p + vec2(eps, 0.0), age);
		float dy = cloud_height(p + vec2(0.0, eps), age);
		float grit = texture(noise_atlas, p * 1.4 + vec2(age * 0.18, -age * 0.26)).a;

		float radial = smoothstep(1.0, 0.10, r);
		float edge_erode = radial * (0.30 + 1.02 * d0);
		float thresh = 0.14 + age * 0.50;
		mask = smoothstep(thresh, thresh + 0.30, edge_erode) * smoothstep(1.0, 0.80, r);

		// True 3D volumetric puff normal: macro sphere dome + smooth finite-difference billowing height gradient
		float sphere_z = sqrt(max(0.12, 1.0 - clamp(r * r * 0.80, 0.0, 0.88)));
		vec3 raw_n = vec3(
			p.x * 0.68 + (d0 - dx) * 4.2,
			-p.y * 0.68 + (dy - d0) * 4.2,
			sphere_z * 0.92
		);
		vec3 n_smoke = length(raw_n) > 1e-4 ? normalize(raw_n) : vec3(0.0, 0.0, 1.0);

		// Multi-lobe volumetric lighting
		float ndl = dot(n_smoke, key_l);
		float sun_key = smoothstep(-0.38, 0.86, ndl);
		float upper_crest = pow(max(0.0, ndl), 2.1) * (0.62 + 0.38 * d0);
		float belly_ao = smoothstep(0.28, -0.78, ndl) * (0.45 + 0.55 * (1.0 - d0));
		float core_thick = smoothstep(0.44, 0.90, d0) * smoothstep(0.88, 0.14, r);

		vec3 twilight_belly = lin_rgb * vec3(0.22, 0.26, 0.38);
		vec3 erdtree_sun = lin_rgb * vec3(1.32, 1.14, 0.88);
		vec3 charcoal_core = lin_rgb * vec3(0.13, 0.12, 0.15);

		vec3 shaded = mix(twilight_belly, erdtree_sun, sun_key);
		shaded += erdtree_sun * upper_crest * 0.28;
		shaded = mix(shaded, twilight_belly * 0.76, belly_ao * 0.32);
		shaded = mix(shaded, charcoal_core, core_thick * 0.44 * (1.0 - sun_key * 0.56));
		shaded *= (0.94 + 0.12 * grit);

		// Warm rim backscatter / silver-lining along thin eroded margins
		float thin_rim = smoothstep(thresh + 0.26, thresh + 0.02, edge_erode) * mask;
		float rim_view = pow(clamp(1.0 - max(n_smoke.z, 0.0), 0.0, 1.0), 1.6);
		float ember_amt = clamp(hdr - 0.55, 0.0, 2.8);
		vec3 rim_warm = mix(erdtree_sun, lin_rgb * vec3(1.42, 0.86, 0.48) + vec3(0.22, 0.07, 0.015) * dot(lin_rgb, vec3(0.6, 0.3, 0.1)), 0.55);
		col = shaded + rim_warm * thin_rim * (0.20 + rim_view * 0.24 + ember_amt * 0.72);
	}

	float a = clamp(mask * v_color.a * depth_fade, 0.0, 0.96);
	if (a < 0.004) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
"""


# Batch 2: SLASH_RIBBON (Soulsborne Ash of War Calligraphic Blade Crescent + Pitch-Black Destined Death / Blackflame Core)
const _SHADER_SLASH_RIBBON := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying float v_world_y;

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
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wp.y < 0.028 && abs(determinant(MODEL_MATRIX)) > 1e-8) {
		wp.y = 0.028;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
	v_world_y = wp.y;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float sweep = clamp(v_custom.x, 0.0, 1.0);
	float tail_param = v_custom.y > 0.02 ? v_custom.y : 0.48;
	float hdr = max(v_custom.z, 1.0);
	bool dark_core = v_custom.w < -0.5;
	float turb = dark_core ? 0.45 : clamp(v_custom.w, 0.0, 1.5);

	float tail_len = clamp(tail_param * 1.45 + 0.22, 0.35, 1.25);
	float head = sweep * (1.0 + tail_len * 0.55) + 0.10;
	float along = (u - (head - tail_len)) / max(tail_len, 0.05);

	// Silky Ash of War calligraphic brush strokes driven by noise_atlas.b (anisotropic) + .r (billow warp)
	vec2 flow_uv = vec2(u * 1.45 - sweep * 1.15, v * 0.85);
	vec4 w_s = texture(noise_atlas, flow_uv);
	vec2 warp = vec2(w_s.r - 0.5, w_s.b - 0.5) * (0.22 + turb * 0.14);

	vec4 brush_lo = texture(noise_atlas, vec2(u * 2.15 - sweep * 1.65 + warp.x, v * 1.35 + warp.y * 0.75));
	vec4 brush_hi = texture(noise_atlas, vec2(u * 4.40 - sweep * 2.85 + warp.y * 0.85, v * 2.80 - warp.x * 0.5));
	float calligraphy = brush_lo.b * 0.62 + brush_hi.b * 0.26 + brush_lo.r * 0.12;

	// Tapered brushed-steel sheen lines sweeping along the vaulted crescent spine
	float sheen_phase = (v + (w_s.r - 0.5) * 0.13) * 34.0 + brush_lo.b * 3.8;
	float speed_lines = pow(max(0.0, 0.5 + 0.5 * sin(sheen_phase)), 4.2)
		* smoothstep(0.14, 0.88, v) * smoothstep(0.99, 0.74, v);
	float steel_sheen = smoothstep(0.32, 0.86, calligraphy) * smoothstep(0.20, 0.90, v) * smoothstep(0.98, 0.76, v);
	float streak = calligraphy * 0.64 + steel_sheen * 0.30 + speed_lines * 0.34;

	float lead_mask = smoothstep(1.03, 0.89, along);
	float trail_mask = smoothstep(-0.08, 0.52, along - (1.0 - v) * 0.25 - (calligraphy - 0.5) * (0.36 + turb * 0.24));
	float tip_fade = smoothstep(0.0, 0.065, u) * smoothstep(1.0, 0.935, u);

	// Blazing outer razor edge (v = 0.88..0.985) + bevel gleam
	float outer_razor = smoothstep(0.87, 0.952, v) * smoothstep(1.0, 0.978, v);
	float outer_bevel = smoothstep(0.76, 0.91, v) * smoothstep(0.96, 0.86, v) * (0.65 + 0.55 * brush_hi.b);
	float outer_glow = smoothstep(0.64, 0.94, v) * smoothstep(1.0, 0.955, v);
	float body = smoothstep(0.05 + (1.0 - clamp(along, 0.0, 1.0)) * 0.32, 0.84, v + (calligraphy - 0.46) * 0.40);

	// Wispy ink-ember wake detaching along inner & trailing margin
	float wake_zone = smoothstep(0.01, 0.44, v) * smoothstep(0.86, 0.22, v) * smoothstep(0.88, 0.08, along);
	float wake_wisps = smoothstep(0.54, 0.86, brush_hi.b * 0.65 + brush_lo.r * 0.35) * wake_zone;
	float wake_sparks = smoothstep(0.70, 0.94, brush_hi.a) * wake_zone * 1.15;
	float wake_embers = clamp(wake_wisps * 0.85 + wake_sparks, 0.0, 1.35);

	float raw_depth = textureLod(depth_tex, SCREEN_UV, 0.0).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_soft = smoothstep(0.0, 0.20, scene_z - frag_z);
	float floor_soft = smoothstep(0.02, 0.11, v_world_y);
	float shape = (body * 0.72 + outer_glow * 0.84 + outer_bevel * 0.55 + outer_razor * 1.24 + speed_lines * 0.38 + wake_embers * 0.88)
		* lead_mask * trail_mask * tip_fade * depth_soft * floor_soft;
	float a = clamp(shape * v_color.a, 0.0, 1.0);
	if (a < 0.004) {
		discard;
	}

	vec3 col;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float gain = 0.60 + log2(1.0 + hdr) * 0.72;
	if (dark_core) {
		// Maliketh Destined Death / Godskin Blackflame:
		// Pitch-black obsidian void core with razor Voronoi crackling plasma teeth on both edges
		vec4 teeth_s = texture(noise_atlas, vec2(u * 3.4 - sweep * 2.2 + warp.x * 1.4, v * 2.2 + warp.y * 1.2));
		float teeth_n = teeth_s.b * 0.58 + (1.0 - teeth_s.g) * 0.42;
		float v_jagged = v + (teeth_n - 0.5) * 0.28;
		float core_raw = smoothstep(0.15, 0.34, v_jagged) * smoothstep(0.87, 0.65, v_jagged) * smoothstep(0.04, 0.26, along);
		float core_solid = smoothstep(0.16, 0.66, core_raw);
		float inner_teeth = smoothstep(0.32, 0.07, v_jagged) * smoothstep(0.02, 0.16, v) * smoothstep(0.34, 0.78, teeth_n);
		float outer_teeth = smoothstep(0.68, 0.93, v_jagged) * smoothstep(1.0, 0.96, v);
		// Razor Voronoi plasma fissures splitting through the obsidian core
		float crack_vein = smoothstep(0.14, 0.025, teeth_s.g) * core_solid * (0.55 + 0.55 * brush_hi.b);
		float rim_fire = clamp(outer_razor * 1.65 + outer_teeth * 1.22 + inner_teeth * 1.22 + wake_embers * 1.30 + crack_vein * 1.35, 0.0, 2.0);
		vec3 obsidian = vec3(0.002, 0.001, 0.004);
		vec3 blaze = mix(lin_rgb, vec3(1.0, 0.93, 0.86), pow(clamp(outer_razor + crack_vein * 0.6, 0.0, 1.0), 2.4) * 0.48) * gain * 1.42;
		float void_mix = clamp(core_solid * (1.0 - clamp(outer_razor * 1.18 + crack_vein * 1.05, 0.0, 1.0)), 0.0, 1.0);
		col = mix(blaze * rim_fire, obsidian, void_mix);
		a = clamp(max(a, (core_solid * 0.98 + inner_teeth * 0.85) * lead_mask * trail_mask * tip_fade * depth_soft * floor_soft * v_color.a), 0.0, 0.98);
	} else {
		float hot = clamp(outer_razor * 1.05 + outer_bevel * 0.48 + outer_glow * 0.34 + speed_lines * 0.34 + wake_sparks * 0.65, 0.0, 1.0);
		// Subtle chromatic blade fringe: cool-steel inner body -> warm-blazing outer bevel -> white-hot razor
		float cool_bias = smoothstep(0.08, 0.48, lin_rgb.b - lin_rgb.r);
		vec3 inner_fringe = mix(lin_rgb * vec3(0.86, 0.94, 1.14), lin_rgb * vec3(0.82, 0.96, 1.18), cool_bias);
		vec3 outer_fringe = mix(lin_rgb * vec3(1.18, 1.02, 0.86), lin_rgb * vec3(0.98, 1.12, 1.16), cool_bias);
		vec3 chroma_edge = mix(inner_fringe, outer_fringe, smoothstep(0.30, 0.92, v));
		vec3 incand = mix(vec3(1.0, 0.97, 0.88), vec3(0.92, 0.99, 1.0), cool_bias);
		vec3 base = mix(chroma_edge * (0.64 + 0.62 * streak), incand, pow(hot, 2.6) * 0.54);
		col = base * gain * (0.68 + outer_razor * 1.05 + outer_bevel * 0.52 + outer_glow * 0.42 + wake_embers * 0.52);
	}

	ALBEDO = col;
	ALPHA = a;
}
"""


# Batch 3: SHELL_ADD (Physically Grounded Screen-Space Refraction / Gravitational Heat-Haze + Additive Caustic Rim & Contact Glow)
const _SHADER_SHELL_ADD := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_local;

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
	float turb = clamp(v_custom.w, 0.0, 1.6);

	vec3 n_v = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_v = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_v, v_v)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.7);
	float fresnel_lens = pow(max(0.0, 1.0 - ndv), 1.45);

	// Depth-texture contact intersection rim highlight against floor, ruins & knights
	float raw_depth = textureLod(depth_tex, SCREEN_UV, 0.0).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_diff = scene_z - frag_z;
	float contact = exp(-abs(depth_diff) * 4.5);

	// Seamless spherical atlas UV (integer X tiling prevents longitude seam)
	vec2 suv = vec2(UV.x * 2.0, UV.y * 1.5 - age * 0.55 - TIME * 0.14);
	vec4 w_tap = texture(noise_atlas, suv * 0.5 + vec2(age * 0.25, -age * 0.30));
	vec2 warp = vec2(w_tap.r - 0.5, w_tap.b - 0.5) * 0.18;

	vec4 c_tap = texture(noise_atlas, suv + warp);
	// Smooth mip-filtered gradient for silky optical heat-haze / gravitational lensing (no blocky ripple)
	float r_c0 = textureLod(noise_atlas, suv + warp, 1.4).g;
	float r_dx = textureLod(noise_atlas, suv + warp + vec2(0.032, 0.0), 1.4).g;
	float r_dy = textureLod(noise_atlas, suv + warp + vec2(0.0, 0.032), 1.4).g;
	float caustic_web = smoothstep(0.22, 0.03, c_tap.g);
	float caustic_web2 = smoothstep(0.18, 0.02, texture(noise_atlas, suv * 1.5 - warp + vec2(0.31, age * 0.35)).g);
	float caustic = clamp(caustic_web * 0.78 + caustic_web2 * 0.45, 0.0, 1.25);
	float plasma = c_tap.b * 0.62 + c_tap.r * 0.38;

	// Screen-space refraction / gravitational lensing & heat-haze ripple (front face only, silky edge feather)
	float edge_feather = pow(smoothstep(0.02, 0.38, ndv), 1.25);
	float env_refract = edge_feather * smoothstep(0.04, 0.28, v_color.a) * (1.0 - age * 0.42);
	vec2 caustic_grad = vec2(r_c0 - r_dx, r_c0 - r_dy);
	vec2 lens_dir = n_v.xy * (0.016 + 0.030 * fresnel_lens) + caustic_grad * (0.024 + 0.018 * turb);
	vec2 raw_off = clamp(lens_dir * env_refract, vec2(-0.048), vec2(0.048));

	// Foreground-safe depth guard so knights/pillars in front of the shell never smear onto it
	vec2 test_uv = clamp(SCREEN_UV + raw_off, vec2(0.002), vec2(0.998));
	float test_z = linearize_depth(textureLod(depth_tex, test_uv, 0.0).x, test_uv, INV_PROJECTION_MATRIX);
	float fg_safe = smoothstep(-0.08, 0.12, test_z - frag_z);
	vec2 safe_off = FRONT_FACING ? (raw_off * fg_safe) : vec2(0.0);

	// Subtle chromatic dispersion across refracted background
	float ref_lod = FRONT_FACING ? (0.15 + fresnel * 0.45) : 0.0;
	vec2 uv_r = clamp(SCREEN_UV + safe_off * 1.12, vec2(0.002), vec2(0.998));
	vec2 uv_g = clamp(SCREEN_UV + safe_off, vec2(0.002), vec2(0.998));
	vec2 uv_b = clamp(SCREEN_UV + safe_off * 0.88, vec2(0.002), vec2(0.998));
	vec3 bg_sample = vec3(
		textureLod(screen_tex, uv_r, ref_lod).r,
		textureLod(screen_tex, uv_g, ref_lod).g,
		textureLod(screen_tex, uv_b, ref_lod).b
	);
	bg_sample = clamp(max(bg_sample, vec3(0.0)), vec3(0.0), vec3(16.0));

	// Additive energy shell pattern: crisp Fresnel rim + Voronoi caustic web + contact intersection ring
	float flash = smoothstep(0.16, 0.0, age) * 0.14;
	float pattern = fresnel * 1.04 + caustic * (0.12 + 0.48 * fresnel) + contact * (1.08 + 0.35 * plasma) + flash * (0.12 + 0.88 * fresnel);

	if (style == 1) {
		// Hexagonal energy force-field lattice + traveling harmonic scan band
		float hd = sd_hex_grid(vec2(UV.x * 16.0, UV.y * 10.0));
		float hex_line = smoothstep(0.072, 0.012, hd);
		float bands = smoothstep(0.80, 0.98, abs(sin(v_local.y * 14.0 - age * 10.0 - TIME * 2.5)));
		pattern += (hex_line * 0.58 + bands * 0.32) * (0.22 + 0.78 * fresnel + contact * 0.50);
	}

	float erode = smoothstep(age * 0.70, age * 0.70 + 0.32, plasma + fresnel * 0.65 + contact * 0.85);
	float face_scale = FRONT_FACING ? 1.0 : 0.58;
	float alpha_cap = mix(0.62, 0.88, contact);
	float energy_a = clamp(pattern * erode * v_color.a * 0.58 * face_scale, 0.0, alpha_cap);
	float refract_w = FRONT_FACING ? clamp(env_refract * erode * (0.36 + 0.38 * fresnel_lens + 0.14 * caustic_web), 0.0, 0.68) : 0.0;

	float out_alpha = clamp(max(refract_w, energy_a), 0.0, 0.94);
	if (out_alpha < 0.003) {
		discard;
	}

	float gain = 0.40 + log2(1.0 + hdr) * 0.48;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float hot = clamp(fresnel * 0.65 + caustic * 0.34 + contact * 0.95 + flash * 0.45, 0.0, 1.0);
	vec3 incand = mix(vec3(1.0, 0.96, 0.88), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	vec3 energy_col = mix(lin_rgb, incand, pow(hot, 3.0) * 0.38) * gain;

	// Exact energy-preserving blend_mix composition:
	// ALBEDO * out_alpha + dst * (1 - out_alpha) == mix(dst, bg_sample, out_alpha) + energy_col * energy_a
	// Since out_alpha >= energy_a, energy_ratio is strictly in [0, 1] (zero division blowup).
	float energy_ratio = energy_a / max(out_alpha, 0.003);
	vec3 tinted_bg = mix(bg_sample, bg_sample * (0.97 + lin_rgb * 0.10), refract_w * 0.14);
	ALBEDO = tinted_bg + energy_col * energy_ratio;
	ALPHA = out_alpha;
}
"""


# Batch 4: SHELL_SOLID (Internal Crystal Parallax & Micro-Facets, Parallax Molten Magma Basalt, Damascus Runed Blades, Abyssal Event-Horizon Core)
const _SHADER_SHELL_SOLID := """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying vec3 v_local_p;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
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

	vec2 surf_uv = UV * vec2(1.6, 2.0) + vec2(v_local_p.x * 0.45, v_local_p.y * 0.45);
	vec4 surf_s = texture(noise_atlas, surf_uv + vec2(age * 0.12));

	// Organic ash-ember alpha erosion dissolve when alpha drops below 0.96
	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float d_noise = textureLod(noise_atlas, UV * vec2(1.1, 1.4) + vec2(v_local_p.x * 0.3, v_local_p.y * 0.3), 0.0).r * 0.72 + surf_s.a * 0.28;
		float cut = 1.0 - v_color.a;
		if (d_noise < cut) {
			discard;
		}
		dissolve_edge = smoothstep(cut + 0.16, cut, d_noise);
	}

	// Build orthonormal world tangent frame & tangent-space view vector for true internal parallax
	vec3 base_n = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	vec3 ref_up = abs(base_n.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t_raw = cross(ref_up, base_n);
	vec3 tang = length(t_raw) > 1e-4 ? normalize(t_raw) : vec3(1.0, 0.0, 0.0);
	vec3 bitang = cross(base_n, tang);

	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_view, v_view)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.55);

	vec3 view_raw = (INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz;
	vec3 view_w = length(view_raw) > 1e-4 ? normalize(view_raw) : vec3(0.0, 0.0, 1.0);
	vec3 view_ts = vec3(dot(view_w, tang), dot(view_w, bitang), max(abs(dot(view_w, base_n)), 0.26));
	vec2 p_dir = clamp(view_ts.xy / view_ts.z, vec2(-1.6), vec2(1.6));

	// Fast mipmapped Voronoi micro-facet normal perturbation from noise_atlas.g
	vec2 vor_uv = (style == 3)
		? (UV * vec2(1.6, 2.0) + vec2(v_local_p.x * 0.65, v_local_p.z * 0.65))
		: (UV * vec2(1.4, 1.9) + vec2(0.0, dark_core ? -age * 0.45 : 0.0));
	vec4 vor0 = texture(noise_atlas, vor_uv);
	float hx = texture(noise_atlas, vor_uv + vec2(0.018, 0.0)).g;
	float hy = texture(noise_atlas, vor_uv + vec2(0.0, 0.018)).g;
	vec2 v_grad = clamp(vec2(vor0.g - hx, vor0.g - hy) * 10.0, vec2(-0.75), vec2(0.75));

	float bump_str = (style == 3) ? 0.38 : ((style == 2) ? 0.14 : 0.28);
	vec3 n_pert = base_n + (tang * v_grad.x + bitang * v_grad.y) * bump_str;
	vec3 nrm = length(n_pert) > 1e-4 ? normalize(n_pert) : base_n;

	vec3 key_dir = normalize(vec3(0.45, 0.82, 0.35));
	vec3 fill_dir = normalize(vec3(-0.62, 0.22, -0.75));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);

	vec3 half_raw = key_dir + view_w;
	vec3 half_v = length(half_raw) > 1e-4 ? normalize(half_raw) : key_dir;
	float spec = pow(max(dot(nrm, half_v), 0.0), 38.0);
	float facet_glint = pow(max(0.0, dot(nrm, half_v)), 72.0) * (0.55 + 0.95 * vor0.r);

	vec3 col;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float rim_gain = 0.55 + log2(1.0 + hdr) * 0.68;

	if (dark_core) {
		// Abyssal void core: pitch-black singularity with parallax-sunken swirling fissures & blazing event-horizon rim
		vec2 swirl_uv = vec2(UV.x * 1.5 + UV.y * 0.6 - age * 0.65, UV.y * 1.8 - age * 0.45);
		float s0 = texture(noise_atlas, swirl_uv).g;
		float s1 = texture(noise_atlas, swirl_uv - p_dir * 0.055 + vec2(0.11, -age * 0.2)).g;
		float w_curl = texture(noise_atlas, swirl_uv * 1.3).b;
		float seams_top = smoothstep(0.14, 0.018, s0) * (0.55 + 0.55 * w_curl);
		float seams_deep = smoothstep(0.12, 0.014, s1) * 0.85;
		vec3 obsidian = vec3(0.004, 0.002, 0.009) + vec3(0.025, 0.015, 0.045) * spec;
		vec3 seam_col = mix(lin_rgb, vec3(1.0, 0.92, 0.86), smoothstep(0.055, 0.010, min(s0, s1)) * 0.52);
		vec3 horizon_rim = mix(lin_rgb, vec3(1.0, 0.94, 0.88), pow(max(0.0, 1.0 - ndv), 5.0) * 0.42)
			* rim_gain * (pow(max(0.0, 1.0 - ndv), 2.75) * 2.45 + dissolve_edge * 1.9);
		col = obsidian + horizon_rim + seam_col * rim_gain * (seams_top * 1.15 + seams_deep * 0.95);
	} else if (style == 3) {
		// Volcanic basalt / meteor: craggy dark stone + 3-layer parallax-sunken molten magma veins
		float v_top = vor0.g;
		float v_mid = texture(noise_atlas, vor_uv - p_dir * 0.042).g;
		float v_deep = texture(noise_atlas, vor_uv - p_dir * 0.088).g;
		float magma_flow = texture(noise_atlas, vor_uv * 1.4 - p_dir * 0.088 + vec2(age * 0.25, -age * 0.35)).b;
		float rock_grit = 0.76 + 0.34 * surf_s.a;
		float basalt_shade = (0.14 + 0.48 * ndl + 0.14 * fill) * (0.64 + 0.46 * vor0.r) * rock_grit;
		vec3 stone = mix(vec3(0.045, 0.040, 0.042), lin_rgb * 0.65, 0.62) * basalt_shade + vec3(0.18, 0.16, 0.15) * spec * 0.38;
		float crack_lip = smoothstep(0.18, 0.04, v_top);
		float crack_wall = smoothstep(0.14, 0.025, v_mid);
		float crack_core = smoothstep(0.085, 0.012, v_deep) * (0.72 + 0.48 * magma_flow);
		vec3 magma_deep = mix(lin_rgb * vec3(1.30, 0.52, 0.18), vec3(1.0, 0.92, 0.58), crack_core * 0.78);
		vec3 magma_lip = lin_rgb * vec3(1.15, 0.45, 0.16);
		col = stone
			+ magma_lip * rim_gain * (crack_lip * 0.68 + fresnel * 0.32)
			+ magma_deep * rim_gain * (crack_wall * 0.72 + crack_core * 1.25 + dissolve_edge * 1.55);
	} else if (style == 2) {
		// Runed forged Damascus steel / spectral blade with folded wave grain & glowing Carian/Golden runes
		vec4 d_warp = texture(noise_atlas, vec2(UV.x * 1.8, UV.y * 0.9));
		float damascus_wave = sin((UV.x * 28.0 + d_warp.b * 8.5 + d_warp.r * 5.0)) * 0.5 + 0.5;
		float damascus_grain = texture(noise_atlas, vec2(UV.x * 5.0 + d_warp.b * 0.35, UV.y * 1.4)).a;
		float damascus = mix(damascus_wave, damascus_grain, 0.45);
		float blade_spec = pow(max(dot(nrm, half_v), 0.0), 62.0);
		// Shimmering engraved rune band running along blade fuller
		float rune_band = smoothstep(0.14, 0.028, abs(fract(UV.x * 2.0) - 0.5));
		float rune_step = floor(UV.y * 16.0);
		float rune_bit = step(0.30, hash21(vec2(rune_step, 3.7)));
		float rune_bars = smoothstep(0.048, 0.008, abs(fract(UV.y * 16.0) - 0.5)) * rune_bit;
		float rune_chev = smoothstep(0.075, 0.012, abs(abs(fract(UV.x * 2.0) - 0.5) * 2.2 - fract(UV.y * 8.0) * 0.45));
		float runes = rune_band * clamp(rune_bars + rune_chev * 0.78, 0.0, 1.0) * (0.72 + 0.28 * sin(TIME * 5.2 - UV.y * 12.0));
		float tip_glow = smoothstep(0.42, 1.0, UV.y);
		vec3 steel_dark = lin_rgb * vec3(0.72, 0.76, 0.84);
		vec3 steel_bright = lin_rgb * vec3(1.16, 1.18, 1.24);
		vec3 metal = mix(steel_dark, steel_bright, damascus) * (0.28 + 0.62 * ndl + 0.24 * fill)
			+ vec3(1.0, 0.98, 0.95) * (blade_spec * 1.32 + facet_glint * 0.55);
		vec3 rune_col = mix(lin_rgb, vec3(1.0, 0.96, 0.86), 0.50) * rim_gain * runes * 1.28;
		col = metal + rune_col + lin_rgb * rim_gain * (fresnel * 1.18 + tip_glow * 0.58 + dissolve_edge * 1.65);
	} else {
		// Style 0/4: Glintstone / Zamor ice crystal with TRUE 2-layer internal parallax depth + Voronoi micro-faceted specular
		vec4 inner1 = texture(noise_atlas, vor_uv - p_dir * 0.048 + vec2(0.13, 0.27));
		vec4 inner2 = texture(noise_atlas, vor_uv * 1.35 - p_dir * 0.105 + vec2(0.57, 0.19));
		float plane1 = smoothstep(0.24, 0.025, inner1.g);
		float plane2 = smoothstep(0.20, 0.020, inner2.g);
		float inclusions = smoothstep(0.72, 0.94, inner1.a * 0.55 + inner2.a * 0.45) * (0.65 + 0.35 * sin(TIME * 4.5 + inner2.r * 16.0));
		float sss = pow(max(0.0, dot(view_w, -key_dir)), 2.8) * (0.45 + 0.55 * (1.0 - ndl));
		float surf_caustic = smoothstep(0.20, 0.025, vor0.g) * 0.35;

		vec3 deep_interior = lin_rgb * vec3(0.45, 0.78, 1.18) * (plane1 * 0.55 + plane2 * 0.75);
		vec3 facet = lin_rgb * (0.24 + 0.56 * ndl + 0.22 * fill) * (0.78 + 0.34 * vor0.r)
			+ vec3(1.0, 0.98, 0.97) * (spec * 0.92 + facet_glint * 1.15);
		vec3 prism_rim = lin_rgb * vec3(0.92, 1.06, 1.18) * fresnel * 1.32;
		float tip = smoothstep(0.48, 1.0, UV.y) * 0.48;
		vec3 ember_dissolve = mix(lin_rgb, vec3(1.0, 0.93, 0.80), 0.52) * dissolve_edge * 1.75;
		col = facet + (deep_interior + vec3(0.86, 0.96, 1.0) * inclusions * 0.85 + prism_rim + lin_rgb * (sss * 0.88 + surf_caustic + tip) + ember_dissolve) * rim_gain;
	}

	ALBEDO = col;
	ALPHA = 1.0;
}
"""


# Batch 5: BEAM_CYL (Seamless Double-Helix Plasma/Flame/Water/Lightning Columns + Soft Ground-Intersection Depth Feathering)
const _SHADER_BEAM_CYL := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;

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

	// Preserve soft ground-intersection depth feathering so diagonal light shafts never show hard pipe rings
	float raw_depth = textureLod(depth_tex, SCREEN_UV, 0.0).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_diff = scene_z - frag_z;
	float depth_soft = (style == 0)
		? smoothstep(0.0, 0.42, depth_diff)
		: smoothstep(0.0, 0.14, depth_diff);
	float contact = smoothstep(0.0, 0.10, depth_diff) * exp(-max(0.0, depth_diff) * 3.8);

	float scroll = age * 1.65 + TIME * 0.78;
	float tau_u = UV.x * 6.2831853;
	// Seamless integer-tiled cylinder lookup (swap .yx for channel B so calligraphic streaks flow vertically along UV.y!)
	vec4 w_s = texture(noise_atlas, vec2(UV.y * 0.75 - scroll * 0.45, UV.x * 2.0));
	float u_warp = (w_s.r - 0.5) * 0.22;
	vec4 s_main = texture(noise_atlas, vec2(UV.y * 1.15 - scroll, UV.x * 2.0 + UV.y * swirl * 0.25 + u_warp));
	vec4 s_fine = texture(noise_atlas, vec2(UV.y * 2.40 - scroll * 1.65, UV.x * 3.0 + UV.y * swirl * 0.35 - u_warp * 0.7));

	// Seamless double-helix counter-intertwined energy ribbons modulated by noise_atlas.b
	float h1 = pow(max(0.0, 0.5 + 0.5 * cos(tau_u * 2.0 + UV.y * (7.5 + swirl * 2.5) - scroll * 7.2 + s_main.b * 2.6)), 4.6);
	float h2 = pow(max(0.0, 0.5 + 0.5 * cos(tau_u * 2.0 - UV.y * (6.2 + swirl * 1.8) - scroll * 5.8 - s_fine.b * 2.2)), 4.6);
	float helix = clamp(h1 + h2 * 0.82, 0.0, 1.38);

	float v_fade = smoothstep(0.0, 0.24, UV.y) * smoothstep(1.0, 0.72, UV.y);
	float mask = 0.0;
	float hot = core_axis;
	float alpha_mul = 0.52;

	if (style == 3) {
		// Lightning bolt: searing plasma core + jagged electric Voronoi corona filaments (noise_atlas.g & .b)
		v_fade = smoothstep(0.0, 0.04, UV.y) * smoothstep(1.0, 0.96, UV.y);
		float jag_fil = smoothstep(0.14, 0.018, s_fine.g) * pow(ndv, 0.88);
		float jag_sub = smoothstep(0.16, 0.025, s_main.g) * pow(ndv, 1.05) * 0.72;
		float crackle = smoothstep(0.42, 0.88, s_fine.b) * pow(ndv, 0.95);
		float corona = smoothstep(0.38, 0.92, helix) * pow(ndv, 1.10) * 0.70;
		mask = (pow(ndv, 1.32) * 1.08 + jag_fil * 0.92 + jag_sub + crackle * 0.48 + corona + contact * 0.48 * ndv) * v_fade;
		hot = clamp(pow(ndv, 2.1) * (0.72 + 0.28 * s_fine.b) + jag_fil * 0.85, 0.0, 1.0);
		alpha_mul = 0.76;
	} else if (style == 5) {
		// Focused harmonic laser: tight razor core + high-speed counter-helix plasma ribbons
		v_fade = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.94, UV.y);
		float rings = pow(max(0.0, 0.5 + 0.5 * sin(UV.y * 36.0 - scroll * 22.0)), 4.2) * edge_soft;
		float plasma_fil = smoothstep(0.18, 0.03, s_main.g) * edge_soft * 0.42;
		mask = (pow(ndv, 2.6) * 1.28 + edge_soft * 0.44 + helix * 0.52 * edge_soft + rings * 0.38 + plasma_fil + contact * 0.55 * edge_soft) * v_fade;
		hot = clamp(pow(ndv, 3.0) * 1.15 + rings * 0.48 + helix * 0.35, 0.0, 1.0);
		alpha_mul = 0.66;
	} else if (style == 1) {
		// Flame column: licking calligraphic flame tongues (noise_atlas.b) + billowing heat + double-helix fire ribbons
		float flame_b = s_main.b * 0.64 + s_fine.b * 0.24 + s_main.r * 0.12;
		float tongues = smoothstep(0.22 + UV.y * 0.34, 0.80, flame_b + helix * 0.40 + core_axis * 0.44);
		float embers = smoothstep(0.74, 0.95, s_fine.a) * edge_soft * 0.72;
		mask = (tongues * edge_soft * 1.20 + helix * 0.42 * core_axis + embers + contact * 0.50 * edge_soft) * v_fade;
		hot = clamp(core_axis * smoothstep(0.28, 0.88, flame_b + helix * 0.38) + embers * 0.5, 0.0, 1.0);
		alpha_mul = 0.60;
	} else if (style == 2) {
		// Tornado funnel: spiraling tornadic wind curtains + Voronoi dust eddies + whirling debris flecks
		v_fade = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.74, UV.y);
		vec4 wind_s = texture(noise_atlas, vec2(UV.y * 1.35 - scroll * 0.85, UV.x * 2.0 + UV.y * 1.5 - scroll * 0.6));
		float wind_sheet = smoothstep(0.26, 0.82, wind_s.b * 0.68 + wind_s.r * 0.32);
		float eddies = smoothstep(0.22, 0.04, wind_s.g) * edge_soft * 0.38;
		float debris = smoothstep(0.72, 0.93, s_fine.a) * ndv * 0.55;
		mask = (edge_soft * 0.30 + wind_sheet * 0.68 * edge_soft + helix * 0.56 * edge_soft + eddies + debris + contact * 0.55 * edge_soft) * v_fade;
		hot = clamp(core_axis * 0.42 + helix * 0.48, 0.0, 1.0);
		alpha_mul = 0.56;
	} else if (style == 4) {
		// Cascading aerated white-water foam column (downward scroll) with Voronoi foam webs
		float w_scroll = -(age * 1.9 + TIME * 1.05);
		vec4 w_s1 = texture(noise_atlas, vec2(UV.y * 1.65 - w_scroll, UV.x * 2.0 + u_warp * 0.7));
		vec4 w_s2 = texture(noise_atlas, vec2(UV.y * 2.85 - w_scroll * 1.4, UV.x * 3.0 - u_warp * 0.5));
		float foam_web = smoothstep(0.22, 0.03, w_s1.g) * 0.55 + smoothstep(0.20, 0.03, w_s2.g) * 0.32;
		float cascade = w_s1.b * 0.62 + w_s2.r * 0.38;
		float spray = smoothstep(0.70, 0.93, w_s2.a) * ndv * 0.48;
		float splash_base = contact * (0.68 + 0.45 * w_s2.a) * edge_soft;
		mask = (edge_soft * 0.38 + cascade * 0.56 * edge_soft + foam_web * ndv * 0.62 + spray + splash_base) * v_fade;
		hot = clamp(foam_web * 0.78 + splash_base * 0.85, 0.0, 1.0);
		alpha_mul = 0.56;
	} else {
		// Style 0: Ethereal striated Erdtree light shaft with ascending micro-dust shimmer & ultra-soft ground feathering
		float stria = 0.50 + 0.50 * sin(tau_u * 6.0 + s_main.b * 2.8) * cos(tau_u * 3.0 - UV.y * 2.2);
		float curtain = s_main.b * 0.55 + stria * 0.45;
		float dust = smoothstep(0.76, 0.94, s_fine.a) * edge_soft;
		mask = (core_axis * 0.44 + curtain * 0.50 * edge_soft + helix * 0.36 * edge_soft + dust * 0.72 + contact * 0.52 * edge_soft) * v_fade;
		hot = clamp(core_axis * 0.48 + helix * 0.38 + dust * 0.78 + contact * 0.45, 0.0, 1.0);
		alpha_mul = 0.50;
	}

	float a = clamp(mask * v_color.a * alpha_mul * depth_soft, 0.0, 0.78);
	if (a < 0.003) {
		discard;
	}
	float gain = (style == 3)
		? (0.54 + log2(1.0 + hdr) * 0.64)
		: (0.42 + log2(1.0 + hdr) * 0.50);
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 incand = mix(vec3(1.0, 0.96, 0.86), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	vec3 col = mix(lin_rgb, incand, pow(clamp(hot, 0.0, 1.0), 3.4) * 0.32);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""


# Batch 6: GROUND_DECAL (Parallax-Occluded Molten Fissures, 24-Glyph Elden Great Rune Mandala, Hoarfrost Ferns, Caustic Water, Scorch Craters, Hex Circuits)
const _SHADER_GROUND_DECAL := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_view_ts;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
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
	// Ultra-crisp ancient Elden/Carian geometric rune inside [-1, 1]^2
	float h1 = hash21(vec2(cell_id, 1.3));
	float h2 = hash21(vec2(cell_id, 4.7));
	float h3 = hash21(vec2(cell_id, 9.1));
	float h4 = hash21(vec2(cell_id, 13.7));
	float d = sd_seg(q, vec2(0.0, -0.72), vec2(0.0, 0.72));
	if (h1 > 0.35) {
		float s1 = h1 > 0.68 ? 1.0 : -1.0;
		d = min(d, sd_seg(q, vec2(0.0, 0.26), vec2(0.54 * s1, 0.68)));
	}
	if (h2 > 0.30) {
		float s2 = h2 > 0.65 ? 1.0 : -1.0;
		d = min(d, sd_seg(q, vec2(0.0, -0.10), vec2(0.54 * s2, -0.60)));
	}
	if (h3 > 0.45) {
		d = min(d, sd_seg(q, vec2(-0.48, 0.08), vec2(0.48, 0.08)));
	}
	if (h4 > 0.55) {
		d = min(d, sd_seg(q, vec2(-0.44, 0.56), vec2(0.44, -0.36)));
	}
	return smoothstep(0.145, 0.032, d);
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	// Tangent-space view vector + world-space distance-adaptive anti-Z-fighting micro-lift
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 to_cam = cam_pos - world_pos;
	float lift = clamp(length(to_cam) * 0.00055, 0.0, 0.022);
	if (abs(determinant(MODEL_MATRIX)) > 1e-8) {
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos + vec3(0.0, lift, 0.0), 1.0)).xyz;
	}
	vec3 lx = MODEL_MATRIX[0].xyz;
	vec3 ly = MODEL_MATRIX[1].xyz;
	vec3 lz = MODEL_MATRIX[2].xyz;
	lx = length(lx) > 1e-4 ? normalize(lx) : vec3(1.0, 0.0, 0.0);
	ly = length(ly) > 1e-4 ? normalize(ly) : vec3(0.0, 1.0, 0.0);
	lz = length(lz) > 1e-4 ? normalize(lz) : vec3(0.0, 0.0, 1.0);
	v_view_ts = vec3(dot(to_cam, lx), dot(to_cam, lz), dot(to_cam, ly));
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

	vec3 v_ts = length(v_view_ts) > 1e-4 ? normalize(v_view_ts) : vec3(0.0, 0.0, 1.0);
	vec2 p_off = clamp(v_ts.xy / max(abs(v_ts.z), 0.34), vec2(-1.6), vec2(1.6));

	float mask = 0.0;
	float hot = 0.0;
	vec3 tint_mod = vec3(1.0);

	if (style == 0) {
		// 0 (DECAL_GLOW): Velvety chromatic floor light pool with subtle heat shimmer
		float shim = texture(noise_atlas, p * 0.65 + vec2(age * 0.32, -age * 0.26)).r;
		float rw = r + (shim - 0.5) * 0.08;
		mask = exp(-rw * rw * 4.8) * (0.32 + 0.07 * shim) * outer_clip;
		hot = exp(-r * r * 14.0) * 0.24;
	} else if (style == 1) {
		// 1 (DECAL_RUNE): Ultra-crisp 24-glyph Elden Great Rune mandala
		float etch = 0.84 + 0.28 * texture(noise_atlas, p * 1.45 + vec2(age * 0.08, -age * 0.06)).a;
		float aura_curl = texture(noise_atlas, vec2(ang * 0.31831 + age * 0.15, r * 0.85 - age * 0.20)).b;

		float r1 = smoothstep(0.022, 0.004, abs(r - 0.93)) * 1.22;
		float r2 = smoothstep(0.018, 0.004, abs(r - 0.83)) * 0.98;
		float r3 = smoothstep(0.020, 0.004, abs(r - 0.65)) * 1.04;
		float r4 = smoothstep(0.016, 0.0035, abs(r - 0.38)) * 0.88;

		float a_cw = ang + age * 1.1;
		float a_ccw = ang - age * 1.5;
		float tick_band = smoothstep(0.835, 0.852, r) * smoothstep(0.925, 0.908, r);
		float ticks_maj = smoothstep(0.90, 0.992, cos(a_cw * 24.0)) * tick_band * 1.02;
		float ticks_min = smoothstep(0.94, 0.996, cos(a_cw * 48.0)) * smoothstep(0.86, 0.878, r) * smoothstep(0.92, 0.902, r) * 0.48;

		// 24 crisp procedural geometric rune glyphs around the outer band (r = 0.67..0.81)
		float glyph_band = smoothstep(0.66, 0.688, r) * smoothstep(0.82, 0.792, r);
		float u_ang = mod(a_ccw + 3.1415926, 6.2831853) / 6.2831853 * 24.0;
		float cell_id = floor(u_ang);
		vec2 glyph_q = vec2((fract(u_ang) - 0.5) * 2.1, ((r - 0.74) / 0.068));
		float glyphs = rune_glyph(glyph_q, cell_id) * glyph_band * 1.16;

		// Inscribed 8-point sacred star (dual rotated squares)
		vec2 q1 = rot2(p, age * 0.75);
		vec2 q2 = rot2(p, age * 0.75 + 0.785398);
		float sq1 = max(abs(q1.x), abs(q1.y));
		float sq2 = max(abs(q2.x), abs(q2.y));
		float star8 = (smoothstep(0.018, 0.0035, abs(sq1 - 0.44)) + smoothstep(0.018, 0.0035, abs(sq2 - 0.44))) * 0.98;

		// Iconic Great Rune interlocking overlapping arcs + central Elden stave + cross-arc
		vec2 gp = rot2(p, -age * 0.35);
		float arc_top = smoothstep(0.020, 0.004, abs(length(gp - vec2(0.0, 0.16)) - 0.30));
		float arc_bot = smoothstep(0.020, 0.004, abs(length(gp - vec2(0.0, -0.16)) - 0.30));
		float arc_l = smoothstep(0.018, 0.004, abs(length(gp - vec2(-0.18, 0.0)) - 0.27));
		float arc_r = smoothstep(0.018, 0.004, abs(length(gp - vec2(0.18, 0.0)) - 0.27));
		float stave = smoothstep(0.016, 0.0035, sd_seg(gp, vec2(0.0, -0.57), vec2(0.0, 0.57))) * 1.22;
		float cross_arc = smoothstep(0.018, 0.004, abs(length(gp - vec2(0.0, 0.52)) - 0.36)) * smoothstep(0.46, 0.34, abs(gp.x)) * smoothstep(0.32, 0.14, gp.y);
		float great_rune = clamp(arc_top + arc_bot + arc_l * 0.88 + arc_r * 0.88 + stave + cross_arc * 1.15, 0.0, 1.58) * smoothstep(0.66, 0.56, r);

		float core_glow = exp(-r * r * 5.6) * (0.24 + 0.14 * aura_curl);
		mask = ((r1 + r2 + r3 + r4 + ticks_maj + ticks_min + glyphs + star8 + great_rune) * etch + core_glow) * outer_clip;
		hot = clamp((r1 + great_rune + glyphs * 0.82 + star8 * 0.62) * 0.58, 0.0, 1.0);
	} else if (style == 2) {
		// 2 (DECAL_RING): Mach shockwave blast ring + radial calligraphic blast rays & scorched crater lip
		float dr_front = r - 0.85;
		float mach = exp(-max(0.0, dr_front) * 68.0) * exp(-max(0.0, -dr_front) * 14.0) * smoothstep(0.95, 0.87, r);
		float echo = smoothstep(0.046, 0.008, abs(r - 0.58)) * 0.65;
		vec4 blast_s = texture(noise_atlas, vec2(r * 0.85 - age * 0.75, ang * 0.63662));
		float streaks = smoothstep(0.46, 0.88, blast_s.b) * smoothstep(0.24, 0.84, r) * smoothstep(0.93, 0.78, r);
		float scorch_cracks = smoothstep(0.14, 0.02, blast_s.g) * smoothstep(0.86, 0.30, r) * 0.48;
		float dust_sparks = smoothstep(0.72, 0.94, blast_s.a) * smoothstep(0.38, 0.85, r) * smoothstep(0.95, 0.82, r) * 0.92;
		mask = (mach * 1.42 + echo + streaks * 0.76 + scorch_cracks + dust_sparks) * outer_clip;
		hot = clamp(mach * 0.98 + echo * 0.48 + dust_sparks * 0.5, 0.0, 1.0);
	} else if (style == 3) {
		// 3 (DECAL_CRACKS): True 4-layer parallax-occluded sunken molten lava fissures using noise_atlas.g + VIEW tangent offset
		vec4 w_tap = texture(noise_atlas, p * 0.45 + vec2(0.17, 0.31));
		vec2 wp = p * 0.58 + (vec2(w_tap.r, w_tap.b) - 0.5) * 0.095;
		float radial_fade = smoothstep(0.96, 0.24, r);

		// 4 stepped parallax depths down into the fractured basalt crust
		vec2 uv0 = wp;
		vec2 uv1 = wp - p_off * 0.022;
		vec2 uv2 = wp - p_off * 0.048;
		vec2 uv3 = wp - p_off * 0.078;

		float v0 = texture(noise_atlas, uv0).g;
		float v1 = texture(noise_atlas, uv1).g;
		float v2 = texture(noise_atlas, uv2).g;
		float v3 = texture(noise_atlas, uv3).g;
		// Secondary branching spiderweb cracks
		float v_sub = texture(noise_atlas, uv1 * 1.85 + vec2(0.41, 0.23)).g;
		// Flowing molten magma convection inside the deepest trench
		float magma_flow = texture(noise_atlas, uv3 * 1.6 + vec2(age * 0.28, -age * 0.22)).b;

		// Occlusion-stepped fissure layers: surface basalt rim -> glowing trench walls -> incandescent lava floor
		float lip0 = smoothstep(0.145, 0.032, v0) * radial_fade;
		float wall1 = smoothstep(0.115, 0.022, v1) * radial_fade;
		float wall2 = smoothstep(0.092, 0.016, v2) * radial_fade;
		float floor3 = smoothstep(0.072, 0.010, v3) * radial_fade * (0.72 + 0.52 * magma_flow);
		float sub_cracks = smoothstep(0.088, 0.014, v_sub) * smoothstep(0.86, 0.18, r) * 0.72;

		// Sunken fractured central magma caldera
		float r_deep = length(p - p_off * 0.055);
		float crater = exp(-r_deep * r_deep * 10.5) * (0.78 + 0.48 * smoothstep(0.16, 0.02, v2));
		float crater_rim = smoothstep(0.062, 0.010, abs(r - 0.34 + (w_tap.r - 0.5) * 0.14)) * 0.68;

		float magma_depth = clamp(floor3 * 1.25 + wall2 * 0.55 + crater * 0.85, 0.0, 1.0);
		mask = (lip0 * 0.48 + wall1 * 0.65 + wall2 * 0.85 + floor3 * 1.35 + sub_cracks + crater + crater_rim) * outer_clip;
		hot = clamp(floor3 * 1.18 + crater * 0.88 + wall2 * 0.45 + sub_cracks * 0.38, 0.0, 1.0);
		tint_mod = mix(vec3(1.24, 0.56, 0.26), vec3(1.04, 0.96, 0.80), magma_depth);
	} else if (style == 4) {
		// 4 (DECAL_FROST): Zamor 6-fold branching hoarfrost ferns + Voronoi ice-glaze cracks + diamond-dust glints
		float a6 = abs(mod(ang + 3.1415926, 1.0471975) - 0.5235987);
		vec2 fp = vec2(cos(a6), sin(a6)) * r;
		float spine = smoothstep(0.024, 0.0045, fp.y) * smoothstep(0.94, 0.06, fp.x);
		float b1_d = abs((fp.x - 0.24) * 0.866025 - fp.y * 0.5);
		float b1_l = (fp.x - 0.24) * 0.5 + fp.y * 0.866025;
		float barb1 = smoothstep(0.020, 0.0038, b1_d) * smoothstep(0.0, 0.03, b1_l) * smoothstep(0.37, 0.26, b1_l);
		float b2_d = abs((fp.x - 0.48) * 0.866025 - fp.y * 0.5);
		float b2_l = (fp.x - 0.48) * 0.5 + fp.y * 0.866025;
		float barb2 = smoothstep(0.018, 0.0038, b2_d) * smoothstep(0.0, 0.03, b2_l) * smoothstep(0.29, 0.20, b2_l);
		float b3_d = abs((fp.x - 0.70) * 0.866025 - fp.y * 0.5);
		float b3_l = (fp.x - 0.70) * 0.5 + fp.y * 0.866025;
		float barb3 = smoothstep(0.016, 0.0035, b3_d) * smoothstep(0.0, 0.025, b3_l) * smoothstep(0.19, 0.12, b3_l);
		float sub_d = abs((b1_l - 0.14) * 0.866025 - b1_d * 0.5);
		float sub_barb = smoothstep(0.015, 0.0035, sub_d) * smoothstep(0.01, 0.04, b1_d) * smoothstep(0.12, 0.07, b1_d) * smoothstep(0.30, 0.12, b1_l);
		float hex_d = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866025);
		float hex_in = smoothstep(0.022, 0.0045, abs(hex_d - 0.36)) * 0.98;
		float hex_out = smoothstep(0.018, 0.0045, abs(hex_d - 0.72)) * 0.82;
		vec4 frost_s = texture(noise_atlas, p * 0.82 + vec2(0.19, 0.43));
		float glaze = smoothstep(0.12, 0.018, frost_s.g) * smoothstep(0.92, 0.18, r) * 0.65;
		float dust = texture(noise_atlas, p * 1.95 + vec2(0.37, 0.11)).a;
		float sparkle = smoothstep(0.75, 0.94, dust) * (0.45 + 0.55 * sin(TIME * 7.5 + dust * 36.0 + age * 10.0)) * smoothstep(0.92, 0.14, r);
		mask = (spine * 1.28 + barb1 * 0.98 + barb2 * 0.90 + barb3 * 0.80 + sub_barb * 0.68 + hex_in + hex_out + glaze + sparkle * 1.05) * outer_clip;
		hot = clamp((spine + hex_in + sparkle) * 0.74, 0.0, 1.0);
	} else if (style == 5) {
		// 5 (DECAL_RIPPLE): Interfering capillary water ripples + dual-layer glistening Voronoi caustic web
		float w1 = 0.5 + 0.5 * sin(r * 26.0 - age * 13.0);
		float w2 = 0.5 + 0.5 * sin(length(p - vec2(0.14, -0.10)) * 34.0 - age * 16.0);
		float cap = 0.5 + 0.5 * sin(r * 52.0 - age * 20.0 + ang * 2.0);
		float crests = (pow(max(0.0, w1), 3.2) * 0.74 + pow(max(0.0, w2), 4.0) * 0.36 + pow(max(0.0, cap), 4.5) * 0.24)
			* smoothstep(0.04, 0.16, r) * smoothstep(0.98, 0.22, r);
		vec2 c_drift = vec2(cos(age * 3.0), sin(age * 3.0)) * 0.09;
		float c1 = texture(noise_atlas, p * 0.85 + c_drift).g;
		float c2 = texture(noise_atlas, p * 1.25 - c_drift * 1.3 + vec2(0.33, 0.61)).g;
		float caustics = (smoothstep(0.15, 0.018, c1) * 0.72 + smoothstep(0.13, 0.016, c2) * 0.52)
			* smoothstep(0.94, 0.16, r) * (0.48 + 0.52 * w1);
		float ring_out = smoothstep(0.034, 0.007, abs(r - 0.86)) * 0.72;
		mask = (crests * 1.08 + caustics * 0.88 + ring_out) * outer_clip;
		hot = clamp(crests * 0.64 + caustics * 0.82, 0.0, 1.0);
	} else if (style == 6) {
		// 6 (DECAL_ABYSS / Scorch Crater & Rot Sigil): Sunken scorched crater basin + creeping tendrils + fractured ritual halo
		vec4 q_s = texture(noise_atlas, p * 0.52 + vec2(age * 0.14, -age * 0.11));
		float warp_r = r + (q_s.r - 0.5) * 0.26;
		float t1 = smoothstep(0.082, 0.014, abs(sin((ang + q_s.b * 2.5) * 4.0))) * smoothstep(0.96, 0.14, r);
		float t2 = smoothstep(0.068, 0.012, abs(sin((ang * 7.0 - q_s.r * 3.2 + r * 3.5)))) * smoothstep(0.88, 0.24, r) * 0.78;
		float scorch_fiss = smoothstep(0.12, 0.018, texture(noise_atlas, p * 0.78 - p_off * 0.032).g) * smoothstep(0.84, 0.16, r) * 0.65;
		float break_m = smoothstep(0.26, 0.64, q_s.b);
		float halo = smoothstep(0.044, 0.008, abs(warp_r - 0.68)) * (0.46 + 0.78 * break_m);
		float spores = smoothstep(0.72, 0.94, texture(noise_atlas, p * 1.35 + (vec2(q_s.r, q_s.b) - 0.5) * 0.25).a)
			* (0.55 + 0.45 * sin(age * 9.0 + q_s.r * 24.0)) * smoothstep(0.92, 0.10, r);
		mask = (t1 * 0.90 + t2 + scorch_fiss + halo * 1.15 + spores * 1.25 + exp(-r * r * 5.0) * 0.42) * outer_clip;
		hot = clamp(halo * 0.58 + spores * 0.90 + scorch_fiss * 0.55, 0.0, 1.0);
	} else if (style == 8) {
		// 8 (DECAL_MYCELIUM): Organic branching bioluminescent mycelial rhizomorph web, nutrient pulse & fairy-ring spore nodules
		vec4 w_m = texture(noise_atlas, p * 0.55 + vec2(0.13, -0.27));
		vec2 mp = p * 0.72 + (vec2(w_m.r, w_m.b) - 0.5) * 0.14;
		float grow_r = smoothstep(0.98, 0.10, r);
		// Primary & secondary Voronoi rhizomorph hyphae web
		float hypha1 = smoothstep(0.115, 0.015, texture(noise_atlas, mp * 1.15).g) * grow_r;
		float hypha2 = smoothstep(0.095, 0.014, texture(noise_atlas, mp * 2.10 + vec2(0.37, 0.61)).g) * smoothstep(0.88, 0.18, r) * 0.72;
		// Organic radial root tendrils creeping outward from the toadstool cluster
		float tendrils = smoothstep(0.088, 0.014, abs(sin((ang + w_m.b * 1.65) * 5.0 + r * 2.4))) * smoothstep(0.94, 0.08, r) * 0.78;
		// Bioluminescent nutrient pulse racing outward along the hyphae veins
		float pulse_wave = 0.55 + 0.55 * pow(max(0.0, 0.5 + 0.5 * sin(r * 13.0 - age * 11.5 - TIME * 2.8)), 2.6);
		// Fairy-ring perimeter halo & twinkling spore nodules
		float fairy_r = r + (w_m.r - 0.5) * 0.14;
		float fairy_ring = smoothstep(0.042, 0.008, abs(fairy_r - 0.72)) * (0.42 + 0.68 * smoothstep(0.28, 0.72, w_m.b));
		float nod_s = texture(noise_atlas, p * 1.85 + vec2(w_m.r * 0.18, -w_m.b * 0.18)).a;
		float nodules = smoothstep(0.72, 0.93, nod_s) * (0.50 + 0.50 * sin(TIME * 6.0 + age * 10.0 + nod_s * 24.0)) * smoothstep(0.94, 0.12, r);
		float root_bed = exp(-r * r * 6.5) * (0.24 + 0.16 * w_m.r);
		float veins = (hypha1 * 0.96 + hypha2 * 0.82 + tendrils * 0.72) * pulse_wave;
		mask = (veins + fairy_ring * 0.72 + nodules * 1.25 + root_bed) * outer_clip;
		hot = clamp(veins * 0.42 + nodules * 0.90 + root_bed * 0.28, 0.0, 1.0);
		tint_mod = mix(vec3(0.86, 1.12, 1.04), vec3(1.18, 0.82, 0.94), smoothstep(0.56, 0.88, fairy_r) * 0.32);
	} else if (style == 9) {
		// 9 (DECAL_FROST_RIME): Organic parallax-occluded glacial frost fissures + jagged hoarfrost rime needles + diamond glints
		vec4 w_f = texture(noise_atlas, p * 0.48 + vec2(0.21, -0.17));
		vec2 fp = p * 0.66 + (vec2(w_f.r, w_f.b) - 0.5) * 0.11;
		float rad_fade = smoothstep(0.98, 0.18, r);
		// 3-layer parallax sunken glacial fractures glowing abyssal sapphire -> electric cyan
		float c0 = texture(noise_atlas, fp * 1.05).g;
		float c1 = texture(noise_atlas, fp * 1.05 - p_off * 0.028).g;
		float c2 = texture(noise_atlas, fp * 1.05 - p_off * 0.062).g;
		float c_sub = texture(noise_atlas, fp * 2.15 + vec2(0.43, 0.19)).g;
		float f_lip = smoothstep(0.145, 0.024, c0) * rad_fade;
		float f_wall = smoothstep(0.112, 0.018, c1) * rad_fade;
		float f_core = smoothstep(0.080, 0.010, c2) * rad_fade;
		float f_micro = smoothstep(0.095, 0.014, c_sub) * smoothstep(0.88, 0.14, r) * 0.68;
		// Jagged radial frost-fern rime needles crystallizing outward
		float needles = smoothstep(0.082, 0.012, abs(sin((ang + w_f.b * 0.72) * 7.0 + r * 3.2))) * smoothstep(0.94, 0.12, r) * (0.55 + 0.55 * w_f.r);
		float rime_bed = exp(-r * r * 3.8) * (0.34 + 0.32 * w_f.r);
		// Crisp frost crystallization freeze-wave + twinkling diamond dust glints
		float wave_r = fract(age * 0.95) * 0.88;
		float freeze_front = smoothstep(0.09, 0.012, abs(r - wave_r)) * smoothstep(0.65, 0.0, age) * 0.85;
		float gl_s = texture(noise_atlas, p * 2.20 + vec2(w_f.r * 0.14, -w_f.b * 0.14)).a;
		float glints = smoothstep(0.74, 0.94, gl_s) * (0.45 + 0.55 * sin(TIME * 8.5 + gl_s * 34.0 + age * 12.0)) * smoothstep(0.94, 0.08, r);
		float cracks = f_lip * 0.58 + f_wall * 0.80 + f_core * 1.32 + f_micro;
		mask = (cracks + needles * 0.66 + rime_bed + freeze_front + glints * 1.35) * outer_clip;
		hot = clamp(f_core * 0.92 + f_wall * 0.42 + freeze_front * 0.85 + glints * 0.95, 0.0, 1.0);
		tint_mod = mix(vec3(0.45, 0.84, 1.32), vec3(0.92, 1.04, 1.12), clamp(f_core * 0.72 + needles * 0.42 + glints * 0.6, 0.0, 1.0));
	} else {
		// 7 (DECAL_HEX): Crisp Nokron astrolabe hex circuits + animated circuit pulses + rotating vernier ring
		float hd = sd_hex_grid(p * 5.4);
		float grid = smoothstep(0.056, 0.011, hd) * smoothstep(0.90, 0.28, r);
		float circuit_pulse = texture(noise_atlas, p * 1.1 + vec2(age * 0.28, -age * 0.20)).a;
		float scan_r = fract(age * 1.45) * 0.90;
		float scan = smoothstep(0.052, 0.008, abs(r - scan_r));
		float cell_lit = smoothstep(0.15, 0.0, abs(r - scan_r)) * grid * (0.75 + 0.55 * circuit_pulse);
		float a_rot = ang + age * 1.6;
		float outer_r = smoothstep(0.022, 0.0045, abs(r - 0.92)) * 1.18;
		float vernier_r = smoothstep(0.017, 0.0038, abs(r - 0.82)) * 0.88;
		float v_ticks = smoothstep(0.86, 0.985, cos(a_rot * 36.0)) * smoothstep(0.825, 0.845, r) * smoothstep(0.915, 0.895, r) * 0.94;
		float v_arcs = smoothstep(0.35, 0.82, sin((ang - age * 2.1) * 4.0)) * smoothstep(0.025, 0.0055, abs(r - 0.87)) * 0.98;
		float inner_orb = smoothstep(0.019, 0.0045, abs(r - 0.34)) * 0.84;
		mask = (grid * (0.74 + 0.36 * circuit_pulse) + cell_lit + scan * 1.28 + outer_r + vernier_r + v_ticks + v_arcs + inner_orb) * outer_clip;
		hot = clamp(scan * 0.92 + outer_r * 0.58 + v_arcs * 0.58 + cell_lit * 0.45, 0.0, 1.0);
	}

	float a = clamp(mask * v_color.a * 0.84, 0.0, 0.92);
	if (a < 0.003) {
		discard;
	}
	float gain = 0.58 + log2(1.0 + hdr) * 0.70;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2)) * tint_mod;
	vec3 incand = mix(vec3(1.0, 0.96, 0.86), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	vec3 col = mix(lin_rgb, incand, pow(clamp(hot, 0.0, 1.0), 3.0) * 0.36);
	ALBEDO = col * gain;
	ALPHA = a;
}
"""


# WebGL2-optimized Batch 1: PARTICLE_ALPHA (eliminates hint_depth_texture FBO copy & cuts smoke taps 11->2)
const _SHADER_PARTICLE_ALPHA_WEB := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec2 v_light2;
varying float v_world_y;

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
		if (sx > 0.0001) { right2 = bx.xy / sx; }
		if (sy > 0.0001) { up2 = by.xy / sy; }
	} else {
		vec2 vy = (VIEW_MATRIX * vec4(by, 0.0)).xy;
		float lvy = length(vy);
		if (lvy > 0.0005) {
			up2 = vy / lvy;
			right2 = vec2(up2.y, -up2.x);
		}
	}

	vec2 key2 = vec2(0.6, 0.8);
	v_light2 = vec2(dot(key2, right2), dot(key2, -up2));

	vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
	vec3 cam_f = INV_VIEW_MATRIX[2].xyz;
	vec3 wr = (cam_r * right2.x + cam_u * right2.y) * sx;
	vec3 wu = (cam_r * up2.x + cam_u * up2.y) * sy;
	vec3 wf = cam_f * sz;
	v_world_y = (MODEL_MATRIX[3].xyz + wr * VERTEX.x + wu * VERTEX.y + wf * VERTEX.z).y;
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
	if (r > 1.0) { discard; }
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);

	// WebGL2 gl_compatibility renders directly in sRGB; avoid double-gamma crushing smoke/dust midtones to black
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(1.15));
	vec3 col = lin_rgb;
	float mask = 0.0;
	vec3 key_l = normalize(vec3(v_light2.x, -v_light2.y, 0.64));

	if (style == 5) {
		vec4 nl = texture(noise_atlas, p * 0.55 + vec2(age * 0.12, -age * 0.10));
		float lx = p.x - sin(p.y * 2.65) * 0.12;
		float ly = p.y;
		float tip_env = pow(max(0.0, 1.0 - ly * ly * 1.24), 0.68) * (0.49 - 0.11 * ly);
		float leaf_sdf = abs(lx) - (tip_env + (nl.a - 0.5) * 0.095);
		float base_mask = smoothstep(0.055, -0.018, leaf_sdf) * smoothstep(0.93, 0.80, abs(ly));
		float midrib = smoothstep(0.036, 0.006, abs(lx)) * smoothstep(0.86, 0.08, abs(ly));
		vec3 leaf_n = normalize(vec3(lx * 1.35, -ly * 0.45, 0.82));
		float ndl_l = clamp(dot(leaf_n, key_l) * 0.6 + 0.48, 0.18, 1.25);
		float burn_val = nl.r * 0.58 + nl.a * 0.14 + (ly * 0.5 + 0.5) * 0.32;
		float burn_line = clamp(age * 0.88 - 0.06, 0.0, 0.88);
		float burn_clip = smoothstep(burn_line - 0.035, burn_line + 0.055, burn_val);
		float scorch_front = smoothstep(burn_line + 0.10, burn_line + 0.01, burn_val) * burn_clip;
		mask = base_mask * mix(1.0, burn_clip, smoothstep(0.30, 0.95, age));
		col = lin_rgb * (0.58 + 0.56 * ndl_l + midrib * 0.42) + vec3(1.15, 0.52, 0.14) * scorch_front * 1.2;
	} else if (style == 6) {
		vec4 nb = texture(noise_atlas, p * 0.48 + vec2(age * 0.14, -age * 0.22));
		float d_main = length(p * vec2(1.22, 0.82) + vec2(0.0, 0.05)) + (nb.r - 0.5) * 0.26;
		float d_s1 = length(p - vec2(0.46, -0.32)) * 2.50;
		float d_s2 = length(p - vec2(-0.42, -0.44)) * 3.00;
		float shape = min(d_main, min(d_s1, d_s2));
		mask = smoothstep(0.64, 0.40, shape) * smoothstep(1.0, 0.84, r);
		vec3 bn = normalize(vec3(p.x * 1.3, -p.y * 1.3, sqrt(max(0.08, 1.0 - min(r * r * 1.5, 0.92)))));
		vec3 h_dir = normalize(key_l + vec3(0.0, 0.0, 1.0));
		float wet_spec = pow(max(0.0, dot(bn, h_dir)), 48.0);
		col = lin_rgb * (0.24 + 0.56 * max(0.0, dot(bn, key_l))) + vec3(1.0, 0.88, 0.84) * wet_spec * 0.72;
	} else if (style == 7) {
		vec2 drift = vec2(age * 0.24, -age * 0.36);
		vec4 n1 = texture(noise_atlas, p * 0.44 + drift);
		vec4 n2 = texture(noise_atlas, p * 0.96 - drift * 1.2 + vec2(0.37, 0.61));
		float d0 = clamp(n1.r * 0.70 + n2.r * 0.30, 0.0, 1.0);
		float cloud = smoothstep(1.0, 0.14, r) * (0.34 + 0.74 * d0 + 0.22 * n1.b);
		float thresh = 0.10 + age * 0.48;
		mask = smoothstep(thresh, thresh + 0.34, cloud) * smoothstep(1.0, 0.76, r);
		vec3 n_vap = normalize(vec3(p.x * 0.65 + (n1.r - n2.r) * 1.2, -p.y * 0.65 + (n1.b - 0.5) * 1.2, 0.78));
		float ndl_v = clamp(dot(n_vap, key_l) * 0.55 + 0.48, 0.0, 1.0);
		float rim_ice = smoothstep(thresh + 0.24, thresh + 0.02, cloud) * mask;
		float sparkle = smoothstep(0.80, 0.96, n2.a) * pow(max(0.0, 0.5 + 0.5 * sin(TIME * 8.5 + n2.a * 28.0)), 4.0);
		col = mix(lin_rgb * vec3(0.36, 0.48, 0.70), lin_rgb * vec3(1.06, 1.16, 1.26), ndl_v)
			+ vec3(0.76, 0.94, 1.0) * (rim_ice * 0.28 + sparkle * (1.1 + hdr * 0.65));
	} else if (style == 8) {
		vec2 drift = vec2(age * 0.22, -age * 0.32);
		vec4 n1 = texture(noise_atlas, p * 0.38 + drift);
		vec2 warp = vec2(n1.r - 0.5, n1.b - 0.5) * 0.20;
		vec4 n2 = texture(noise_atlas, p * 0.82 + warp + drift * 1.3 + vec2(0.37, 0.61));
		float d0 = clamp(n1.r * 0.66 + n2.r * 0.26 + n2.b * 0.08, 0.0, 1.0);
		float edge_erode = smoothstep(1.0, 0.10, r) * (0.34 + 0.96 * d0);
		float thresh = 0.11 + age * 0.46;
		mask = smoothstep(thresh, thresh + 0.32, edge_erode) * smoothstep(1.0, 0.78, r);
		float sphere_z = sqrt(max(0.14, 1.0 - clamp(r * r * 0.78, 0.0, 0.86)));
		vec3 n_cl = normalize(vec3(p.x * 0.62 + (n1.r - n2.r) * 1.35, -p.y * 0.62 + (n1.b - 0.5) * 1.35, sphere_z * 0.92));
		float sun_key = smoothstep(-0.36, 0.84, dot(n_cl, key_l));
		float core_lume = smoothstep(0.28, 0.86, d0) * smoothstep(0.88, 0.12, r) * (1.0 - age * 0.35);
		vec3 inner_bio = mix(lin_rgb * vec3(0.95, 1.38, 1.28), vec3(0.62, 1.0, 0.90), 0.32);
		vec3 shaded = mix(lin_rgb * vec3(0.22, 0.32, 0.44), lin_rgb * vec3(1.12, 1.24, 1.18), sun_key);
		shaded = mix(shaded, inner_bio, core_lume * clamp(0.32 + hdr * 0.24, 0.25, 0.78));
		float thin_rim = smoothstep(thresh + 0.28, thresh + 0.02, edge_erode) * mask;
		float motes = smoothstep(0.78, 0.95, n2.a) * pow(max(0.0, 0.5 + 0.5 * sin(TIME * 7.2 + n2.a * 26.0)), 4.0);
		col = shaded + inner_bio * thin_rim * (0.32 + max(0.0, hdr - 0.5) * 0.45) + vec3(0.90, 1.0, 0.95) * motes * (1.1 + hdr * 0.75);
	} else {
		vec2 drift = vec2(age * 0.24, -age * 0.36);
		vec4 n1 = texture(noise_atlas, p * 0.36 + drift);
		vec2 warp = vec2(n1.r - 0.5, n1.b - 0.5) * 0.22;
		vec4 n2 = texture(noise_atlas, p * 0.78 + warp + drift * 1.35 + vec2(0.37, 0.61));
		float d0 = clamp(n1.r * 0.66 + n2.r * 0.26 + n2.b * 0.08, 0.0, 1.0);
		float edge_erode = smoothstep(1.0, 0.10, r) * (0.30 + 1.02 * d0);
		float thresh = 0.14 + age * 0.50;
		mask = smoothstep(thresh, thresh + 0.30, edge_erode) * smoothstep(1.0, 0.80, r);
		float sphere_z = sqrt(max(0.12, 1.0 - clamp(r * r * 0.80, 0.0, 0.88)));
		vec3 n_smoke = normalize(vec3(p.x * 0.68 + (n1.r - n2.r) * 1.35, -p.y * 0.68 + (n1.b - 0.5) * 1.35, sphere_z * 0.92));
		float ndl = dot(n_smoke, key_l);
		float sun_key = smoothstep(-0.38, 0.86, ndl);
		vec3 twilight_belly = lin_rgb * vec3(0.22, 0.26, 0.38);
		vec3 erdtree_sun = lin_rgb * vec3(1.32, 1.14, 0.88);
		vec3 shaded = mix(twilight_belly, erdtree_sun, sun_key);
		shaded = mix(shaded, lin_rgb * vec3(0.13, 0.12, 0.15), smoothstep(0.44, 0.90, d0) * smoothstep(0.88, 0.14, r) * 0.42 * (1.0 - sun_key * 0.56));
		float thin_rim = smoothstep(thresh + 0.26, thresh + 0.02, edge_erode) * mask;
		float ember_amt = clamp(hdr - 0.55, 0.0, 2.8);
		col = shaded + erdtree_sun * thin_rim * (0.24 + ember_amt * 0.72);
	}

	float a = clamp(mask * v_color.a * smoothstep(-0.04, 0.16, v_world_y), 0.0, 0.96);
	if (a < 0.004) { discard; }
	ALBEDO = col;
	ALPHA = a;
}
"""


# WebGL2-optimized Batch 3: SHELL_ADD (pure blend_add Fresnel + Voronoi caustic energy shell;
# eliminates hint_screen_texture mipmap pyramid copy & depth copy FBO passes!)
const _SHADER_SHELL_ADD_WEB := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_local;
varying float v_world_y;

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
	v_local = VERTEX;
	float age = v_custom.x;
	float turb = clamp(v_custom.w, 0.0, 1.6);
	float phase = age * 9.0 + TIME * 3.5;
	float wave = sin(VERTEX.x * 5.0 + phase) * cos(VERTEX.y * 5.0 - phase * 0.8) * sin(VERTEX.z * 5.0 + phase * 0.6);
	VERTEX += NORMAL * (wave * turb * 0.14);
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);

	vec3 n_v = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_v = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_v, v_v)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.5);

	vec2 suv = vec2(UV.x * 2.0, UV.y * 1.5 - age * 0.55 - TIME * 0.14);
	vec4 c_tap = texture(noise_atlas, suv);
	vec2 warp = vec2(c_tap.r - 0.5, c_tap.b - 0.5) * 0.16;
	vec4 c_tap2 = texture(noise_atlas, suv * 1.45 + warp + vec2(0.31, age * 0.30));
	float caustic = clamp(smoothstep(0.22, 0.03, c_tap.g) * 0.78 + smoothstep(0.18, 0.02, c_tap2.g) * 0.45, 0.0, 1.25);
	float plasma = c_tap.b * 0.62 + c_tap.r * 0.38;

	float flash = smoothstep(0.16, 0.0, age) * 0.16;
	float pattern = fresnel * 1.18 + caustic * (0.16 + 0.52 * fresnel) + flash * (0.14 + 0.86 * fresnel);

	if (style == 1) {
		float hd = sd_hex_grid(vec2(UV.x * 16.0, UV.y * 10.0));
		float hex_line = smoothstep(0.072, 0.012, hd);
		float bands = smoothstep(0.80, 0.98, abs(sin(v_local.y * 14.0 - age * 10.0 - TIME * 2.5)));
		pattern += (hex_line * 0.58 + bands * 0.32) * (0.24 + 0.76 * fresnel);
	}

	float erode = smoothstep(age * 0.70, age * 0.70 + 0.32, plasma + fresnel * 0.72);
	float face_scale = FRONT_FACING ? 1.0 : 0.55;
	float a = clamp(pattern * erode * v_color.a * 0.64 * face_scale * smoothstep(-0.04, 0.14, v_world_y), 0.0, 0.88);
	if (a < 0.003) { discard; }

	float gain = 0.46 + log2(1.0 + hdr) * 0.52;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float hot = clamp(fresnel * 0.72 + caustic * 0.38 + flash * 0.45, 0.0, 1.0);
	vec3 incand = mix(vec3(1.0, 0.96, 0.88), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	ALBEDO = mix(lin_rgb, incand, pow(hot, 2.8) * 0.42) * gain;
	ALPHA = a;
}
"""


# WebGL2-optimized Batch 5: BEAM_CYL (eliminates hint_depth_texture FBO copy)
const _SHADER_BEAM_CYL_WEB := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying float v_world_y;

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
		float taper = mix(1.18, 0.56, h);
		pos.xz = pos.xz * taper + vec2(sin(h * 9.0 - t * 1.8) * 0.14 * h, cos(h * 7.5 - t * 1.5) * 0.12 * h);
	} else if (style == 2) {
		float funnel = mix(0.45, 1.65, pow(max(0.0, h), 0.85));
		float ang = h * (3.2 + swirl * 1.2) - t;
		float ca = cos(ang); float sa = sin(ang);
		pos.xz = vec2(pos.x * ca - pos.z * sa, pos.x * sa + pos.z * ca) * funnel
			+ vec2(sin(h * 5.0 - t), cos(h * 5.0 - t)) * 0.18 * h;
	} else if (style == 3) {
		float s_h = sin(h * 3.14159);
		float ft = floor(t * 4.0);
		pos.x += sin(h * 18.0 + ft * 13.7) * 0.22 * s_h;
		pos.z += cos(h * 15.0 + ft * 9.1) * 0.22 * s_h;
	} else if (style == 4) {
		float inv_h = max(0.0, 1.0 - h);
		pos.xz *= 1.0 + 0.28 * (inv_h * inv_h) + 0.12 * sin(h * 12.0 - t * 2.2);
	} else if (style == 5) {
		pos.xz *= 1.0 + 0.06 * sin(h * 24.0 - t * 6.0);
	} else {
		pos.xz *= 1.0 + 0.22 * pow(max(0.0, 1.0 - h), 2.5);
	}
	VERTEX = pos;
	v_world_y = (MODEL_MATRIX * vec4(pos, 1.0)).y;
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

	float scroll = age * 1.65 + TIME * 0.78;
	float tau_u = UV.x * 6.2831853;
	vec4 s_main = texture(noise_atlas, vec2(UV.y * 1.15 - scroll, UV.x * 2.0 + UV.y * swirl * 0.25));
	vec4 s_fine = texture(noise_atlas, vec2(UV.y * 2.40 - scroll * 1.65, UV.x * 3.0 + UV.y * swirl * 0.35));

	float h1 = pow(max(0.0, 0.5 + 0.5 * cos(tau_u * 2.0 + UV.y * (7.5 + swirl * 2.5) - scroll * 7.2 + s_main.b * 2.6)), 4.6);
	float h2 = pow(max(0.0, 0.5 + 0.5 * cos(tau_u * 2.0 - UV.y * (6.2 + swirl * 1.8) - scroll * 5.8 - s_fine.b * 2.2)), 4.6);
	float helix = clamp(h1 + h2 * 0.82, 0.0, 1.38);

	float v_fade = smoothstep(0.0, 0.24, UV.y) * smoothstep(1.0, 0.72, UV.y);
	float mask = 0.0;
	float hot = core_axis;
	float alpha_mul = 0.52;

	if (style == 3) {
		v_fade = smoothstep(0.0, 0.04, UV.y) * smoothstep(1.0, 0.96, UV.y);
		float jag_fil = smoothstep(0.14, 0.018, s_fine.g) * pow(ndv, 0.88);
		float crackle = smoothstep(0.42, 0.88, s_fine.b) * pow(ndv, 0.95);
		mask = (pow(ndv, 1.32) * 1.08 + jag_fil * 1.12 + crackle * 0.48 + smoothstep(0.38, 0.92, helix) * ndv * 0.65) * v_fade;
		hot = clamp(pow(ndv, 2.1) * (0.72 + 0.28 * s_fine.b) + jag_fil * 0.85, 0.0, 1.0);
		alpha_mul = 0.76;
	} else if (style == 5) {
		v_fade = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.94, UV.y);
		float rings = pow(max(0.0, 0.5 + 0.5 * sin(UV.y * 36.0 - scroll * 22.0)), 4.2) * edge_soft;
		mask = (pow(ndv, 2.6) * 1.28 + edge_soft * 0.44 + helix * 0.52 * edge_soft + rings * 0.38) * v_fade;
		hot = clamp(pow(ndv, 3.0) * 1.15 + rings * 0.48 + helix * 0.35, 0.0, 1.0);
		alpha_mul = 0.66;
	} else if (style == 1) {
		float flame_b = s_main.b * 0.64 + s_fine.b * 0.24 + s_main.r * 0.12;
		float tongues = smoothstep(0.22 + UV.y * 0.34, 0.80, flame_b + helix * 0.40 + core_axis * 0.44);
		float embers = smoothstep(0.74, 0.95, s_fine.a) * edge_soft * 0.72;
		mask = (tongues * edge_soft * 1.20 + helix * 0.42 * core_axis + embers) * v_fade;
		hot = clamp(core_axis * smoothstep(0.28, 0.88, flame_b + helix * 0.38) + embers * 0.5, 0.0, 1.0);
		alpha_mul = 0.60;
	} else if (style == 2) {
		v_fade = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.74, UV.y);
		float wind_sheet = smoothstep(0.26, 0.82, s_main.b * 0.68 + s_main.r * 0.32);
		float debris = smoothstep(0.72, 0.93, s_fine.a) * ndv * 0.55;
		mask = (edge_soft * 0.30 + wind_sheet * 0.68 * edge_soft + helix * 0.56 * edge_soft + debris) * v_fade;
		hot = clamp(core_axis * 0.42 + helix * 0.48, 0.0, 1.0);
		alpha_mul = 0.56;
	} else if (style == 4) {
		float foam_web = smoothstep(0.22, 0.03, s_main.g) * 0.65 + smoothstep(0.20, 0.03, s_fine.g) * 0.32;
		float cascade = s_main.b * 0.62 + s_fine.r * 0.38;
		mask = (edge_soft * 0.38 + cascade * 0.56 * edge_soft + foam_web * ndv * 0.62) * v_fade;
		hot = clamp(foam_web * 0.78, 0.0, 1.0);
		alpha_mul = 0.56;
	} else {
		float stria = 0.50 + 0.50 * sin(tau_u * 6.0 + s_main.b * 2.8) * cos(tau_u * 3.0 - UV.y * 2.2);
		float curtain = s_main.b * 0.55 + stria * 0.45;
		float dust = smoothstep(0.76, 0.94, s_fine.a) * edge_soft;
		mask = (core_axis * 0.44 + curtain * 0.50 * edge_soft + helix * 0.36 * edge_soft + dust * 0.72) * v_fade;
		hot = clamp(core_axis * 0.48 + helix * 0.38 + dust * 0.78, 0.0, 1.0);
		alpha_mul = 0.50;
	}

	float a = clamp(mask * v_color.a * alpha_mul * smoothstep(-0.03, 0.14, v_world_y), 0.0, 0.78);
	if (a < 0.003) { discard; }
	float gain = (style == 3) ? (0.54 + log2(1.0 + hdr) * 0.64) : (0.42 + log2(1.0 + hdr) * 0.50);
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 incand = mix(vec3(1.0, 0.96, 0.86), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	ALBEDO = mix(lin_rgb, incand, pow(clamp(hot, 0.0, 1.0), 3.4) * 0.32) * gain;
	ALPHA = a;
}
"""


# WebGL2-optimized Batch 2: SLASH_RIBBON (2 texture taps vs 4, identical calligraphic silhouette & dark core)
const _SHADER_SLASH_RIBBON_WEB := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying float v_world_y;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wp.y < 0.028 && abs(determinant(MODEL_MATRIX)) > 1e-8) {
		wp.y = 0.028;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
	v_world_y = wp.y;
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float sweep = clamp(v_custom.x, 0.0, 1.0);
	float tail_param = v_custom.y > 0.02 ? v_custom.y : 0.48;
	float hdr = max(v_custom.z, 1.0);
	bool dark_core = v_custom.w < -0.5;
	float turb = dark_core ? 0.45 : clamp(v_custom.w, 0.0, 1.5);

	float tail_len = clamp(tail_param * 1.45 + 0.22, 0.35, 1.25);
	float head = sweep * (1.0 + tail_len * 0.55) + 0.10;
	float along = (u - (head - tail_len)) / max(tail_len, 0.05);

	vec4 brush_lo = texture(noise_atlas, vec2(u * 2.15 - sweep * 1.65, v * 1.35));
	vec2 warp = vec2(brush_lo.r - 0.5, brush_lo.b - 0.5) * (0.20 + turb * 0.12);
	vec4 brush_hi = texture(noise_atlas, vec2(u * 4.20 - sweep * 2.75 + warp.y * 0.8, v * 2.60 - warp.x * 0.5));
	float calligraphy = brush_lo.b * 0.62 + brush_hi.b * 0.26 + brush_lo.r * 0.12;

	float speed_lines = pow(max(0.0, 0.5 + 0.5 * sin((v + (brush_lo.r - 0.5) * 0.12) * 34.0 + brush_lo.b * 3.8)), 4.0)
		* smoothstep(0.14, 0.88, v) * smoothstep(0.99, 0.74, v);
	float streak = calligraphy * 0.70 + speed_lines * 0.34;

	float lead_mask = smoothstep(1.03, 0.89, along);
	float trail_mask = smoothstep(-0.08, 0.52, along - (1.0 - v) * 0.25 - (calligraphy - 0.5) * (0.36 + turb * 0.24));
	float tip_fade = smoothstep(0.0, 0.065, u) * smoothstep(1.0, 0.935, u);

	float outer_razor = smoothstep(0.87, 0.952, v) * smoothstep(1.0, 0.978, v);
	float outer_bevel = smoothstep(0.76, 0.91, v) * smoothstep(0.96, 0.86, v) * (0.65 + 0.55 * brush_hi.b);
	float outer_glow = smoothstep(0.64, 0.94, v) * smoothstep(1.0, 0.955, v);
	float body = smoothstep(0.05 + (1.0 - clamp(along, 0.0, 1.0)) * 0.32, 0.84, v + (calligraphy - 0.46) * 0.40);

	float wake_zone = smoothstep(0.01, 0.44, v) * smoothstep(0.86, 0.22, v) * smoothstep(0.88, 0.08, along);
	float wake_sparks = smoothstep(0.70, 0.94, brush_hi.a) * wake_zone * 1.15;
	float wake_embers = clamp(smoothstep(0.54, 0.86, brush_hi.b * 0.65 + brush_lo.r * 0.35) * wake_zone * 0.85 + wake_sparks, 0.0, 1.35);

	float floor_soft = smoothstep(0.02, 0.11, v_world_y);
	float shape = (body * 0.72 + outer_glow * 0.84 + outer_bevel * 0.55 + outer_razor * 1.24 + speed_lines * 0.38 + wake_embers * 0.88)
		* lead_mask * trail_mask * tip_fade * floor_soft;
	float a = clamp(shape * v_color.a, 0.0, 1.0);
	if (a < 0.004) { discard; }

	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float gain = 0.60 + log2(1.0 + hdr) * 0.72;
	vec3 col;
	if (dark_core) {
		float teeth_n = brush_hi.b * 0.58 + (1.0 - brush_hi.g) * 0.42;
		float v_jagged = v + (teeth_n - 0.5) * 0.28;
		float core_solid = smoothstep(0.16, 0.66, smoothstep(0.15, 0.34, v_jagged) * smoothstep(0.87, 0.65, v_jagged) * smoothstep(0.04, 0.26, along));
		float inner_teeth = smoothstep(0.32, 0.07, v_jagged) * smoothstep(0.02, 0.16, v) * smoothstep(0.34, 0.78, teeth_n);
		float outer_teeth = smoothstep(0.68, 0.93, v_jagged) * smoothstep(1.0, 0.96, v);
		float crack_vein = smoothstep(0.14, 0.025, brush_hi.g) * core_solid * (0.55 + 0.55 * brush_hi.b);
		float rim_fire = clamp(outer_razor * 1.65 + outer_teeth * 1.22 + inner_teeth * 1.22 + wake_embers * 1.30 + crack_vein * 1.35, 0.0, 2.0);
		vec3 blaze = mix(lin_rgb, vec3(1.0, 0.93, 0.86), pow(clamp(outer_razor + crack_vein * 0.6, 0.0, 1.0), 2.4) * 0.48) * gain * 1.42;
		col = mix(blaze * rim_fire, vec3(0.002, 0.001, 0.004), clamp(core_solid * (1.0 - clamp(outer_razor * 1.18 + crack_vein * 1.05, 0.0, 1.0)), 0.0, 1.0));
		a = clamp(max(a, (core_solid * 0.98 + inner_teeth * 0.85) * lead_mask * trail_mask * tip_fade * floor_soft * v_color.a), 0.0, 0.98);
	} else {
		float hot = clamp(outer_razor * 1.05 + outer_bevel * 0.48 + outer_glow * 0.34 + speed_lines * 0.34 + wake_sparks * 0.65, 0.0, 1.0);
		float cool_bias = smoothstep(0.08, 0.48, lin_rgb.b - lin_rgb.r);
		vec3 chroma_edge = mix(lin_rgb * vec3(0.86, 0.94, 1.14), mix(lin_rgb * vec3(1.18, 1.02, 0.86), lin_rgb * vec3(0.98, 1.12, 1.16), cool_bias), smoothstep(0.30, 0.92, v));
		vec3 incand = mix(vec3(1.0, 0.97, 0.88), vec3(0.92, 0.99, 1.0), cool_bias);
		col = mix(chroma_edge * (0.64 + 0.62 * streak), incand, pow(hot, 2.6) * 0.54) * gain * (0.68 + outer_razor * 1.05 + outer_bevel * 0.52 + outer_glow * 0.42 + wake_embers * 0.52);
	}
	ALBEDO = col;
	ALPHA = a;
}
"""


# WebGL2-optimized Batch 4: SHELL_SOLID (2 texture taps vs 7-8, crisp magma basalt / glintstone / Damascus / abyss)
const _SHADER_SHELL_SOLID_WEB := """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying vec3 v_local_p;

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

	vec2 vor_uv = (style == 3)
		? (UV * vec2(1.6, 2.0) + vec2(v_local_p.x * 0.65, v_local_p.z * 0.65))
		: (UV * vec2(1.4, 1.9) + vec2(0.0, dark_core ? -age * 0.45 : 0.0));
	vec4 vor0 = texture(noise_atlas, vor_uv);

	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float d_noise = vor0.r * 0.72 + vor0.a * 0.28;
		float cut = 1.0 - v_color.a;
		if (d_noise < cut) { discard; }
		dissolve_edge = smoothstep(cut + 0.16, cut, d_noise);
	}

	vec3 nrm = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_view, v_view)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.55);

	vec3 key_dir = normalize(vec3(0.45, 0.82, 0.35));
	vec3 fill_dir = normalize(vec3(-0.62, 0.22, -0.75));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz + vec3(0.0, 0.0, 1e-5));
	vec3 half_v = normalize(key_dir + view_w);
	float spec = pow(max(dot(nrm, half_v), 0.0), 38.0);
	float facet_glint = pow(max(0.0, dot(nrm, half_v)), 64.0) * (0.55 + 0.95 * vor0.r);

	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	float rim_gain = 0.55 + log2(1.0 + hdr) * 0.68;
	vec3 col;

	if (dark_core) {
		vec4 s1 = texture(noise_atlas, vor_uv * 1.25 + vec2(0.11, -age * 0.35));
		float seams = smoothstep(0.14, 0.018, vor0.g) * (0.65 + 0.55 * s1.b) + smoothstep(0.12, 0.014, s1.g) * 0.80;
		vec3 obsidian = vec3(0.004, 0.002, 0.009) + vec3(0.025, 0.015, 0.045) * spec;
		vec3 seam_col = mix(lin_rgb, vec3(1.0, 0.92, 0.86), smoothstep(0.055, 0.010, min(vor0.g, s1.g)) * 0.52);
		vec3 horizon_rim = mix(lin_rgb, vec3(1.0, 0.94, 0.88), pow(max(0.0, 1.0 - ndv), 5.0) * 0.42)
			* rim_gain * (pow(max(0.0, 1.0 - ndv), 2.75) * 2.45 + dissolve_edge * 1.9);
		col = obsidian + horizon_rim + seam_col * rim_gain * seams;
	} else if (style == 3) {
		vec4 v_deep = texture(noise_atlas, vor_uv * 1.35 + vec2(age * 0.22, -age * 0.28));
		float basalt_shade = (0.14 + 0.48 * ndl + 0.14 * fill) * (0.64 + 0.46 * vor0.r) * (0.76 + 0.34 * vor0.a);
		vec3 stone = mix(vec3(0.045, 0.040, 0.042), lin_rgb * 0.65, 0.62) * basalt_shade + vec3(0.18, 0.16, 0.15) * spec * 0.38;
		float crack_lip = smoothstep(0.18, 0.04, vor0.g);
		float crack_core = smoothstep(0.095, 0.014, v_deep.g) * (0.72 + 0.48 * v_deep.b);
		vec3 magma_deep = mix(lin_rgb * vec3(1.30, 0.52, 0.18), vec3(1.0, 0.92, 0.58), crack_core * 0.78);
		col = stone + lin_rgb * vec3(1.15, 0.45, 0.16) * rim_gain * (crack_lip * 0.75 + fresnel * 0.32)
			+ magma_deep * rim_gain * (crack_lip * 0.55 + crack_core * 1.25 + dissolve_edge * 1.55);
	} else if (style == 2) {
		float damascus = mix(sin(UV.x * 28.0 + vor0.b * 8.5 + vor0.r * 5.0) * 0.5 + 0.5, vor0.a, 0.45);
		float blade_spec = pow(max(dot(nrm, half_v), 0.0), 62.0);
		float rune_band = smoothstep(0.14, 0.028, abs(fract(UV.x * 2.0) - 0.5));
		float runes = rune_band * smoothstep(0.075, 0.012, abs(abs(fract(UV.x * 2.0) - 0.5) * 2.2 - fract(UV.y * 8.0) * 0.45)) * (0.72 + 0.28 * sin(TIME * 5.2 - UV.y * 12.0));
		vec3 metal = mix(lin_rgb * vec3(0.72, 0.76, 0.84), lin_rgb * vec3(1.16, 1.18, 1.24), damascus) * (0.28 + 0.62 * ndl + 0.24 * fill)
			+ vec3(1.0, 0.98, 0.95) * (blade_spec * 1.32 + facet_glint * 0.55);
		col = metal + mix(lin_rgb, vec3(1.0, 0.96, 0.86), 0.50) * rim_gain * runes * 1.28
			+ lin_rgb * rim_gain * (fresnel * 1.18 + smoothstep(0.42, 1.0, UV.y) * 0.58 + dissolve_edge * 1.65);
	} else {
		vec4 inner2 = texture(noise_atlas, vor_uv * 1.35 + vec2(0.57, 0.19));
		float planes = smoothstep(0.24, 0.025, vor0.g) * 0.65 + smoothstep(0.20, 0.020, inner2.g) * 0.70;
		float inclusions = smoothstep(0.74, 0.94, inner2.a) * (0.65 + 0.35 * sin(TIME * 4.5 + inner2.r * 16.0));
		float sss = pow(max(0.0, dot(view_w, -key_dir)), 2.8) * (0.45 + 0.55 * (1.0 - ndl));
		vec3 facet = lin_rgb * (0.24 + 0.56 * ndl + 0.22 * fill) * (0.78 + 0.34 * vor0.r)
			+ vec3(1.0, 0.98, 0.97) * (spec * 0.92 + facet_glint * 1.15);
		col = facet + (lin_rgb * vec3(0.45, 0.78, 1.18) * planes + vec3(0.86, 0.96, 1.0) * inclusions * 0.85
			+ lin_rgb * vec3(0.92, 1.06, 1.18) * fresnel * 1.32 + lin_rgb * (sss * 0.88 + smoothstep(0.48, 1.0, UV.y) * 0.48)
			+ mix(lin_rgb, vec3(1.0, 0.93, 0.80), 0.52) * dissolve_edge * 1.75) * rim_gain;
	}
	ALBEDO = col;
}
"""


# WebGL2-optimized Batch 6: GROUND_DECAL (2 taps vs 7 in DECAL_CRACKS, crisp lava/runes/frost/shockwaves)
const _SHADER_GROUND_DECAL_WEB := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_view_ts;

vec2 rot2(vec2 p, float a) {
	float c = cos(a); float s = sin(a);
	return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a; vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_hex_grid(vec2 p) {
	vec2 r = vec2(1.0, 1.73205);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	return 0.5 - max(abs(gv.x), abs(gv.x) * 0.5 + abs(gv.y) * 0.866025);
}

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - world_pos;
	float lift = clamp(length(to_cam) * 0.00055, 0.0, 0.022);
	if (abs(determinant(MODEL_MATRIX)) > 1e-8) {
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos + vec3(0.0, lift, 0.0), 1.0)).xyz;
	}
	vec3 lx = normalize(MODEL_MATRIX[0].xyz + vec3(1e-5, 0.0, 0.0));
	vec3 ly = normalize(MODEL_MATRIX[1].xyz + vec3(0.0, 1e-5, 0.0));
	vec3 lz = normalize(MODEL_MATRIX[2].xyz + vec3(0.0, 0.0, 1e-5));
	v_view_ts = vec3(dot(to_cam, lx), dot(to_cam, lz), dot(to_cam, ly));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;
	float age = clamp(v_custom.x, 0.0, 1.0);
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);
	float outer_clip = smoothstep(1.0, 0.90, r);

	vec3 v_ts = normalize(v_view_ts + vec3(0.0, 0.0, 1e-5));
	vec2 p_off = clamp(v_ts.xy / max(abs(v_ts.z), 0.34), vec2(-1.6), vec2(1.6));

	float mask = 0.0;
	float hot = 0.0;
	vec3 tint_mod = vec3(1.0);

	if (style == 0) {
		float shim = texture(noise_atlas, p * 0.65 + vec2(age * 0.32, -age * 0.26)).r;
		float rw = r + (shim - 0.5) * 0.08;
		mask = exp(-rw * rw * 4.8) * (0.32 + 0.07 * shim) * outer_clip;
		hot = exp(-r * r * 14.0) * 0.24;
	} else if (style == 1) {
		vec4 rs = texture(noise_atlas, p * 1.45 + vec2(age * 0.08, -age * 0.06));
		float etch = 0.84 + 0.28 * rs.a;
		float rings = smoothstep(0.022, 0.004, abs(r - 0.93)) * 1.22 + smoothstep(0.018, 0.004, abs(r - 0.83)) * 0.98
			+ smoothstep(0.020, 0.004, abs(r - 0.65)) * 1.04 + smoothstep(0.016, 0.0035, abs(r - 0.38)) * 0.88;
		float tick_band = smoothstep(0.835, 0.852, r) * smoothstep(0.925, 0.908, r);
		float ticks = smoothstep(0.90, 0.992, cos((ang + age * 1.1) * 24.0)) * tick_band * 1.02;
		float glyph_band = smoothstep(0.66, 0.688, r) * smoothstep(0.82, 0.792, r);
		float glyphs = smoothstep(0.45, 0.85, cos((ang - age * 1.5) * 24.0) * cos(r * 90.0)) * glyph_band * 1.10;
		vec2 q1 = rot2(p, age * 0.75);
		vec2 q2 = rot2(p, age * 0.75 + 0.785398);
		float star8 = (smoothstep(0.018, 0.0035, abs(max(abs(q1.x), abs(q1.y)) - 0.44)) + smoothstep(0.018, 0.0035, abs(max(abs(q2.x), abs(q2.y)) - 0.44))) * 0.98;
		vec2 gp = rot2(p, -age * 0.35);
		float great_rune = clamp(
			smoothstep(0.020, 0.004, abs(length(gp - vec2(0.0, 0.16)) - 0.30))
			+ smoothstep(0.020, 0.004, abs(length(gp - vec2(0.0, -0.16)) - 0.30))
			+ smoothstep(0.016, 0.0035, sd_seg(gp, vec2(0.0, -0.57), vec2(0.0, 0.57))) * 1.22,
			0.0, 1.58) * smoothstep(0.66, 0.56, r);
		mask = ((rings + ticks + glyphs + star8 + great_rune) * etch + exp(-r * r * 5.6) * (0.24 + 0.14 * rs.b)) * outer_clip;
		hot = clamp((rings * 0.4 + great_rune + star8 * 0.62) * 0.58, 0.0, 1.0);
	} else if (style == 2) {
		float dr_front = r - 0.85;
		float mach = exp(-max(0.0, dr_front) * 68.0) * exp(-max(0.0, -dr_front) * 14.0) * smoothstep(0.95, 0.87, r);
		float echo = smoothstep(0.046, 0.008, abs(r - 0.58)) * 0.65;
		vec4 blast_s = texture(noise_atlas, vec2(r * 0.85 - age * 0.75, ang * 0.63662));
		float streaks = smoothstep(0.46, 0.88, blast_s.b) * smoothstep(0.24, 0.84, r) * smoothstep(0.93, 0.78, r);
		float scorch_cracks = smoothstep(0.14, 0.02, blast_s.g) * smoothstep(0.86, 0.30, r) * 0.48;
		float dust_sparks = smoothstep(0.72, 0.94, blast_s.a) * smoothstep(0.38, 0.85, r) * smoothstep(0.95, 0.82, r) * 0.92;
		mask = (mach * 1.42 + echo + streaks * 0.76 + scorch_cracks + dust_sparks) * outer_clip;
		hot = clamp(mach * 0.98 + echo * 0.48 + dust_sparks * 0.5, 0.0, 1.0);
	} else if (style == 3) {
		float radial_fade = smoothstep(0.96, 0.24, r);
		vec4 s0 = texture(noise_atlas, p * 0.58 + vec2(0.17, 0.31));
		vec4 s_deep = texture(noise_atlas, p * 0.58 - p_off * 0.065 + vec2(0.17 + age * 0.14, 0.31 - age * 0.12));
		float lip0 = smoothstep(0.15, 0.032, s0.g) * radial_fade;
		float floor3 = smoothstep(0.088, 0.012, s_deep.g) * radial_fade * (0.72 + 0.52 * s_deep.b);
		float r_deep = length(p - p_off * 0.055);
		float crater = exp(-r_deep * r_deep * 10.5) * (0.78 + 0.48 * smoothstep(0.16, 0.02, s_deep.g));
		float crater_rim = smoothstep(0.062, 0.010, abs(r - 0.34 + (s0.r - 0.5) * 0.14)) * 0.68;
		float magma_depth = clamp(floor3 * 1.25 + lip0 * 0.45 + crater * 0.85, 0.0, 1.0);
		mask = (lip0 * 1.15 + floor3 * 1.55 + crater + crater_rim) * outer_clip;
		hot = clamp(floor3 * 1.18 + crater * 0.88 + lip0 * 0.42, 0.0, 1.0);
		tint_mod = mix(vec3(1.24, 0.56, 0.26), vec3(1.04, 0.96, 0.80), magma_depth);
	} else if (style == 4) {
		float a6 = abs(mod(ang + 3.1415926, 1.0471975) - 0.5235987);
		vec2 fp = vec2(cos(a6), sin(a6)) * r;
		float spine = smoothstep(0.024, 0.0045, fp.y) * smoothstep(0.94, 0.06, fp.x);
		float b1_d = abs((fp.x - 0.24) * 0.866025 - fp.y * 0.5);
		float b1_l = (fp.x - 0.24) * 0.5 + fp.y * 0.866025;
		float barb1 = smoothstep(0.020, 0.0038, b1_d) * smoothstep(0.0, 0.03, b1_l) * smoothstep(0.37, 0.26, b1_l);
		float b2_d = abs((fp.x - 0.52) * 0.866025 - fp.y * 0.5);
		float b2_l = (fp.x - 0.52) * 0.5 + fp.y * 0.866025;
		float barb2 = smoothstep(0.018, 0.0038, b2_d) * smoothstep(0.0, 0.03, b2_l) * smoothstep(0.28, 0.18, b2_l);
		float hex_d = max(abs(p.x), abs(p.x) * 0.5 + abs(p.y) * 0.866025);
		float hex_in = smoothstep(0.022, 0.0045, abs(hex_d - 0.36)) * 0.98 + smoothstep(0.018, 0.0045, abs(hex_d - 0.72)) * 0.82;
		vec4 frost_s = texture(noise_atlas, p * 0.95 + vec2(0.19, 0.43));
		float glaze = smoothstep(0.12, 0.018, frost_s.g) * smoothstep(0.92, 0.18, r) * 0.65;
		float sparkle = smoothstep(0.75, 0.94, frost_s.a) * (0.45 + 0.55 * sin(TIME * 7.5 + frost_s.a * 36.0)) * smoothstep(0.92, 0.14, r);
		mask = (spine * 1.28 + barb1 * 0.98 + barb2 * 0.90 + hex_in + glaze + sparkle * 1.05) * outer_clip;
		hot = clamp((spine + hex_in + sparkle) * 0.74, 0.0, 1.0);
	} else if (style == 5) {
		float w1 = 0.5 + 0.5 * sin(r * 26.0 - age * 13.0);
		float crests = pow(max(0.0, w1), 3.2) * 0.88 * smoothstep(0.04, 0.16, r) * smoothstep(0.98, 0.22, r);
		vec2 c_drift = vec2(cos(age * 3.0), sin(age * 3.0)) * 0.09;
		float c1 = texture(noise_atlas, p * 0.95 + c_drift).g;
		float caustics = smoothstep(0.15, 0.018, c1) * 1.05 * smoothstep(0.94, 0.16, r) * (0.48 + 0.52 * w1);
		float ring_out = smoothstep(0.034, 0.007, abs(r - 0.86)) * 0.72;
		mask = (crests * 1.08 + caustics * 0.88 + ring_out) * outer_clip;
		hot = clamp(crests * 0.64 + caustics * 0.82, 0.0, 1.0);
	} else if (style == 6) {
		vec4 q_s = texture(noise_atlas, p * 0.62 + vec2(age * 0.14, -age * 0.11));
		float warp_r = r + (q_s.r - 0.5) * 0.26;
		float t1 = smoothstep(0.082, 0.014, abs(sin((ang + q_s.b * 2.5) * 4.0))) * smoothstep(0.96, 0.14, r);
		float scorch_fiss = smoothstep(0.12, 0.018, q_s.g) * smoothstep(0.84, 0.16, r) * 0.72;
		float halo = smoothstep(0.044, 0.008, abs(warp_r - 0.68)) * (0.46 + 0.78 * smoothstep(0.26, 0.64, q_s.b));
		float spores = smoothstep(0.72, 0.94, q_s.a) * (0.55 + 0.45 * sin(age * 9.0 + q_s.r * 24.0)) * smoothstep(0.92, 0.10, r);
		mask = (t1 * 0.95 + scorch_fiss + halo * 1.15 + spores * 1.25 + exp(-r * r * 5.0) * 0.42) * outer_clip;
		hot = clamp(halo * 0.58 + spores * 0.90 + scorch_fiss * 0.55, 0.0, 1.0);
	} else if (style == 8) {
		vec4 w_m = texture(noise_atlas, p * 0.65 + vec2(0.13, -0.27));
		vec4 w_m2 = texture(noise_atlas, p * 1.35 + vec2(0.37, 0.61));
		float grow_r = smoothstep(0.98, 0.10, r);
		float hypha = (smoothstep(0.115, 0.015, w_m.g) + smoothstep(0.095, 0.014, w_m2.g) * 0.70) * grow_r;
		float tendrils = smoothstep(0.088, 0.014, abs(sin((ang + w_m.b * 1.65) * 5.0 + r * 2.4))) * smoothstep(0.94, 0.08, r) * 0.78;
		float pulse_wave = 0.55 + 0.55 * pow(max(0.0, 0.5 + 0.5 * sin(r * 13.0 - age * 11.5 - TIME * 2.8)), 2.6);
		float fairy_r = r + (w_m.r - 0.5) * 0.14;
		float fairy_ring = smoothstep(0.042, 0.008, abs(fairy_r - 0.72)) * (0.42 + 0.68 * smoothstep(0.28, 0.72, w_m.b));
		float nodules = smoothstep(0.73, 0.93, w_m2.a) * (0.50 + 0.50 * sin(TIME * 6.0 + age * 10.0 + w_m2.a * 24.0)) * smoothstep(0.94, 0.12, r);
		float root_bed = exp(-r * r * 6.5) * (0.24 + 0.16 * w_m.r);
		float veins = (hypha * 0.92 + tendrils * 0.72) * pulse_wave;
		mask = (veins + fairy_ring * 0.72 + nodules * 1.25 + root_bed) * outer_clip;
		hot = clamp(veins * 0.42 + nodules * 0.90 + root_bed * 0.28, 0.0, 1.0);
		tint_mod = mix(vec3(0.86, 1.12, 1.04), vec3(1.18, 0.82, 0.94), smoothstep(0.56, 0.88, fairy_r) * 0.32);
	} else if (style == 9) {
		vec4 w_f = texture(noise_atlas, p * 0.58 + vec2(0.21, -0.17));
		vec4 w_f2 = texture(noise_atlas, p * 1.15 - p_off * 0.048 + vec2(0.43, 0.19));
		float rad_fade = smoothstep(0.98, 0.18, r);
		float f_lip = smoothstep(0.145, 0.024, w_f.g) * rad_fade;
		float f_core = smoothstep(0.092, 0.012, w_f2.g) * rad_fade;
		float needles = smoothstep(0.082, 0.012, abs(sin((ang + w_f.b * 0.72) * 7.0 + r * 3.2))) * smoothstep(0.94, 0.12, r) * (0.55 + 0.55 * w_f.r);
		float rime_bed = exp(-r * r * 3.8) * (0.34 + 0.32 * w_f.r);
		float glints = smoothstep(0.74, 0.94, w_f2.a) * (0.45 + 0.55 * sin(TIME * 8.5 + w_f2.a * 34.0)) * smoothstep(0.94, 0.08, r);
		mask = (f_lip * 0.78 + f_core * 1.42 + needles * 0.66 + rime_bed + glints * 1.35) * outer_clip;
		hot = clamp(f_core * 0.92 + glints * 0.95, 0.0, 1.0);
		tint_mod = mix(vec3(0.45, 0.84, 1.32), vec3(0.92, 1.04, 1.12), clamp(f_core * 0.72 + needles * 0.42 + glints * 0.6, 0.0, 1.0));
	} else {
		float hd = sd_hex_grid(p * 5.4);
		float grid = smoothstep(0.056, 0.011, hd) * smoothstep(0.90, 0.28, r);
		float circuit_pulse = texture(noise_atlas, p * 1.1 + vec2(age * 0.28, -age * 0.20)).a;
		float scan_r = fract(age * 1.45) * 0.90;
		float scan = smoothstep(0.052, 0.008, abs(r - scan_r));
		float cell_lit = smoothstep(0.15, 0.0, abs(r - scan_r)) * grid * (0.75 + 0.55 * circuit_pulse);
		float outer_r = smoothstep(0.022, 0.0045, abs(r - 0.92)) * 1.18 + smoothstep(0.017, 0.0038, abs(r - 0.82)) * 0.88;
		float inner_orb = smoothstep(0.019, 0.0045, abs(r - 0.34)) * 0.84;
		mask = (grid * (0.74 + 0.36 * circuit_pulse) + cell_lit + scan * 1.28 + outer_r + inner_orb) * outer_clip;
		hot = clamp(scan * 0.92 + outer_r * 0.45 + cell_lit * 0.45, 0.0, 1.0);
	}

	float a = clamp(mask * v_color.a * 0.84, 0.0, 0.92);
	if (a < 0.003) { discard; }
	float gain = 0.58 + log2(1.0 + hdr) * 0.70;
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2)) * tint_mod;
	vec3 incand = mix(vec3(1.0, 0.96, 0.86), vec3(0.92, 0.98, 1.0), smoothstep(0.10, 0.50, lin_rgb.b - lin_rgb.r));
	ALBEDO = mix(lin_rgb, incand, pow(clamp(hot, 0.0, 1.0), 3.0) * 0.36) * gain;
	ALPHA = a;
}
"""


# Dedicated Fungal Solid Batch (SOLID_FUNGAL = 5): Museum-grade sculpted 3D bioluminescent toadstool
# with real-time elastic sprout/swell/tremble/squash-rebound/wilt vertex animation, velvety Amanita spotted cap,
# 36-pleat incandescent bioluminescent gills, translucent pleated annulus veil, fibrous ivory stalk & glowing hyphae roots.
const _SHADER_FUNGAL_SOLID := """
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying vec3 v_local_p;
varying float v_gill_glow;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	float age = clamp(v_custom.x, 0.0, 1.0);
	float u_burst = (v_custom.w > 0.05 && v_custom.w < 0.85) ? v_custom.w : 0.32;

	// Elastic sprout growth with natural outBack overshoot
	float grow_t = clamp(age / 0.14, 0.0, 1.0);
	float grow = grow_t * grow_t * (3.0 - 2.0 * grow_t) + sin(grow_t * 3.1415926) * 0.14;
	// Graceful end-of-life wilt & sink into the mycelial mat
	float wilt = smoothstep(0.80, 1.0, age);
	float sink = wilt * wilt * 0.92;

	// Pre-burst charge inflation & high-frequency pressure tremble -> violent burst squash & harmonic spring rebound
	float charge = smoothstep(0.09, u_burst, age) * (1.0 - smoothstep(u_burst, u_burst + 0.025, age));
	float sx = 1.0;
	float sy = 1.0;
	float tremble = 0.0;
	if (age < u_burst) {
		float k = smoothstep(0.09, u_burst, age);
		tremble = sin(age * 165.0 + VERTEX.x * 7.0) * 0.032 * k * k;
		sx = 1.0 + 0.24 * k + tremble;
		sy = 1.0 + 0.16 * k - tremble * 0.7;
	} else {
		float e = age - u_burst;
		float sp = exp(-e * 11.0) * cos(e * 38.0);
		sx = 1.0 + 0.26 * sp;
		sy = 1.0 - 0.30 * sp;
	}

	// Organic living sway + cap-weighted inflation
	float h_w = clamp(VERTEX.y, 0.0, 1.05);
	float cap_w = smoothstep(0.42, 0.72, UV.y);
	vec3 pos = VERTEX;
	pos.x *= mix(1.0 + (sx - 1.0) * 0.38, sx, cap_w) * (1.0 - wilt * 0.26);
	pos.z *= mix(1.0 + (sx - 1.0) * 0.38, sx, cap_w) * (1.0 - wilt * 0.26);
	pos.y = pos.y * sy * max(0.02, grow) - sink;
	// Subtle wilt cap droop & gentle forest breeze sway
	pos.y -= cap_w * wilt * 0.18;
	pos.x += (sin(TIME * 2.6 + h_w * 2.4 + age * 4.0) * 0.024 + tremble * 0.65) * h_w;
	pos.z += cos(TIME * 2.1 + h_w * 2.0) * 0.018 * h_w;

	VERTEX = pos;
	v_local_p = pos;

	// Bioluminescent gill luminescence envelope: builds throbbing -> blinds at burst -> warm residual pulse
	float pulse_chg = smoothstep(0.06, u_burst, age) * (0.72 + 0.28 * sin(age * (32.0 + 55.0 * charge)));
	float burst_flash = exp(-max(0.0, age - u_burst) * 14.0) * smoothstep(u_burst - 0.03, u_burst, age);
	float post_glow = smoothstep(u_burst, u_burst + 0.04, age) * (1.0 - smoothstep(u_burst + 0.08, 0.92, age)) * (0.58 + 0.20 * sin(age * 16.0));
	v_gill_glow = clamp(pulse_chg * 0.95 + burst_flash * 1.45 + post_glow * 0.68, 0.08, 2.2) * (1.0 - wilt * 0.85);

	vec3 wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_world_n = length(wn) > 1e-4 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.5);
	float u = UV.x;
	float v = UV.y;

	vec4 n_tex = texture(noise_atlas, vec2(u * 3.0, v * 4.5));
	vec4 n_fine = texture(noise_atlas, vec2(u * 6.0 + 0.23, v * 8.0 + 0.41));

	// Organic porous spore-ash dissolve on fade-in / fade-out
	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float d_noise = n_tex.r * 0.68 + n_fine.a * 0.32;
		float cut = 1.0 - v_color.a;
		if (d_noise < cut) {
			discard;
		}
		dissolve_edge = smoothstep(cut + 0.14, cut, d_noise);
	}

	vec3 base_n = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	if (!FRONT_FACING) {
		base_n = -base_n;
	}
	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_view, v_view)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.4);

	// Subtle procedural fungal velvet/fiber micro-bump
	vec3 ref_up = abs(base_n.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 tang = normalize(cross(ref_up, base_n));
	vec3 bitang = cross(base_n, tang);
	vec2 b_uv = vec2(u * 4.0, v * 5.0);
	float bx = texture(noise_atlas, b_uv + vec2(0.015, 0.0)).r - n_tex.r;
	float by = texture(noise_atlas, b_uv + vec2(0.0, 0.015)).r - n_tex.r;
	vec3 nrm = normalize(base_n + (tang * bx + bitang * by) * 1.45);

	// Arena lighting rig (warm golden Erdtree sun + cool twilight fill + upward bioluminescent gill bounce)
	vec3 key_dir = normalize(vec3(0.48, 0.80, 0.36));
	vec3 fill_dir = normalize(vec3(-0.62, 0.24, -0.74));
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz + vec3(0.0, 0.0, 1e-5));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);
	vec3 half_v = normalize(key_dir + view_w);
	float spec_dew = pow(max(dot(nrm, half_v), 0.0), 68.0);
	float spec_velvet = pow(max(dot(nrm, half_v), 0.0), 16.0);

	// Bioluminescent spore tint from instance COLOR (linearized)
	vec3 bio_lin = pow(max(v_color.rgb, vec3(0.02, 0.18, 0.16)), vec3(2.2));
	vec3 bio_hot = mix(bio_lin * vec3(0.82, 1.32, 1.22), vec3(0.78, 1.0, 0.94), 0.36);
	float gain = 0.45 + log2(1.0 + hdr) * 0.50;

	vec3 col = vec3(0.0);
	if (v < 0.11) {
		// Zone 0: Flared mycelial root buttresses & mossy volva base with creeping glowing hyphae
		float h_t = clamp(v / 0.11, 0.0, 1.0);
		float hyphae = smoothstep(0.15, 0.02, n_tex.g) * (0.55 + 0.45 * sin(age * 10.0 - v * 28.0));
		vec3 root_base = mix(vec3(0.024, 0.038, 0.044), vec3(0.10, 0.085, 0.105), h_t) * (0.82 + 0.28 * n_tex.r);
		vec3 lit = root_base * (0.26 + 0.72 * ndl + 0.22 * fill);
		col = lit + bio_lin * (hyphae * (0.72 + 0.75 * v_gill_glow) + fresnel * 0.22) * gain;
	} else if (v < 0.365) {
		// Zone 1: Sculpted fibrous bone-ivory stalk (stipe) with vertical striations & gill bounce light
		float st_t = clamp((v - 0.11) / 0.255, 0.0, 1.0);
		float fiber = 0.86 + 0.18 * sin(u * 36.0 * 6.2831853 + n_tex.b * 2.5) * 0.5 + 0.12 * n_tex.b;
		float ground_ao = mix(0.46, 1.0, smoothstep(0.0, 0.36, st_t));
		float cap_shadow_ao = mix(1.0, 0.52, smoothstep(0.65, 1.0, st_t));
		vec3 ivory = mix(vec3(0.13, 0.105, 0.145), vec3(0.48, 0.42, 0.40), smoothstep(0.0, 0.85, st_t)) * fiber;
		vec3 lit = ivory * (0.24 + 0.76 * ndl + 0.24 * fill) * ground_ao * cap_shadow_ao + vec3(0.75, 0.72, 0.68) * spec_velvet * 0.07;
		// Bioluminescent cyan-emerald bounce light cascading down from the glowing gills above
		float gill_bounce = smoothstep(0.28, 1.0, st_t) * (0.35 + 0.65 * max(0.0, nrm.y * 0.5 + 0.5));
		col = lit + bio_lin * gill_bounce * v_gill_glow * 0.62 * gain + bio_lin * fresnel * v_gill_glow * 0.16;
	} else if (v < 0.458) {
		// Zone 2: Delicate pleated veil skirt (annulus collar) with translucent backlit rim
		float an_t = clamp((v - 0.365) / 0.093, 0.0, 1.0);
		float lace = 0.82 + 0.24 * n_fine.a;
		vec3 veil_c = mix(vec3(0.30, 0.26, 0.32), vec3(0.58, 0.53, 0.50), an_t) * lace;
		float sss = (0.30 + 0.70 * an_t) * (0.40 + 0.60 * fresnel);
		col = veil_c * (0.28 + 0.68 * ndl + 0.24 * fill) + bio_hot * sss * v_gill_glow * 0.52 * gain;
	} else if (v < 0.695) {
		// Zone 3: Deeply fluted 36-pleat bioluminescent underside gills (lamellae)
		float g_t = clamp((v - 0.458) / 0.237, 0.0, 1.0);
		float lam = 0.5 + 0.5 * sin(u * 36.0 * 6.2831853);
		float fine_lam = 0.5 + 0.5 * sin(u * 72.0 * 6.2831853 + n_tex.r * 1.2);
		float rib = pow(lam, 1.55) * 0.80 + fine_lam * 0.20;
		float deep_cleft = 1.0 - rib;
		// Intense jewel-like internal spore bioluminescence radiating from the deep gill recesses
		float radial_hot = smoothstep(1.0, 0.12, g_t) * 0.76 + 0.24;
		vec3 gill_flesh = mix(vec3(0.055, 0.042, 0.085), vec3(0.24, 0.30, 0.32), rib) * (0.28 + 0.48 * ndl + 0.20 * fill);
		vec3 gill_emit = mix(bio_lin * 1.05, bio_hot, clamp(deep_cleft * 0.65 + v_gill_glow * 0.34, 0.0, 1.0));
		float spore_flecks = smoothstep(0.72, 0.93, n_fine.a) * (0.6 + 0.4 * sin(TIME * 8.0 + u * 24.0));
		col = gill_flesh + gill_emit * (0.30 + deep_cleft * 1.05 + spore_flecks * 0.50) * radial_hot * v_gill_glow * gain * 1.18;
	} else if (v < 0.955) {
		// Zone 4: Rich dark-fantasy velvety Amanita plum-crimson cap dome with subtle dew sheen & jewel-like rim SSS
		float c_t = clamp((v - 0.695) / 0.260, 0.0, 1.0);
		float rings = 0.94 + 0.06 * sin(c_t * 24.0 + n_tex.r * 3.0);
		float velvet = 0.88 + 0.18 * n_tex.r - 0.06 * n_fine.a;
		// Deep Soulsborne botanical plum-wine margin -> rich velvety scarlet-burgundy body -> warm crimson crown
		vec3 rim_plum = vec3(0.032, 0.006, 0.028);
		vec3 body_crimson = vec3(0.19, 0.018, 0.056);
		vec3 crown_rose = vec3(0.38, 0.048, 0.092);
		vec3 cap_col = mix(rim_plum, body_crimson, smoothstep(0.0, 0.42, c_t));
		cap_col = mix(cap_col, crown_rose, smoothstep(0.38, 0.96, c_t));
		cap_col *= rings * velvet;

		// Tight jewel-like translucent bioluminescent rim glow ONLY along the thin overhanging lip
		float rim_sss = smoothstep(0.26, 0.0, c_t) * (0.35 + 0.65 * fresnel) * v_gill_glow;
		// Warm backlit velvet crimson subsurface scatter from the golden arena sun
		float sun_sss = pow(max(0.0, dot(view_w, -key_dir)), 2.8) * (0.28 + 0.72 * (1.0 - ndl)) * (1.0 - c_t * 0.35);
		vec3 lit = cap_col * (0.22 + 0.84 * ndl + 0.18 * fill)
			+ vec3(0.55, 0.10, 0.16) * sun_sss * 0.34
			+ vec3(1.0, 0.90, 0.84) * (spec_dew * 0.24 + spec_velvet * 0.07)
			+ vec3(0.68, 0.22, 0.32) * fresnel * 0.22;
		col = lit + bio_hot * rim_sss * 0.46 * gain;
	} else {
		// Zone 5: Sculpted 3D raised warm parchment-ivory Amanita velar spots/scales
		float sp_t = clamp((v - 0.955) / 0.045, 0.0, 1.0);
		float edge_ao = smoothstep(0.0, 0.35, sp_t);
		vec3 spot_c = mix(vec3(0.24, 0.14, 0.18), vec3(0.68, 0.61, 0.54), edge_ao) * (0.92 + 0.12 * n_fine.r);
		col = spot_c * (0.32 + 0.74 * ndl + 0.22 * fill)
			+ vec3(0.95, 0.90, 0.84) * spec_velvet * 0.12
			+ bio_hot * fresnel * v_gill_glow * 0.14 * gain;
	}

	col += bio_hot * dissolve_edge * 1.15 * gain;
	ALBEDO = col;
	ALPHA = 1.0;
}
"""


const _SHADER_FUNGAL_SOLID_WEB := """
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying float v_gill_glow;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	float age = clamp(v_custom.x, 0.0, 1.0);
	float u_burst = (v_custom.w > 0.05 && v_custom.w < 0.85) ? v_custom.w : 0.32;

	float grow_t = clamp(age / 0.14, 0.0, 1.0);
	float grow = grow_t * grow_t * (3.0 - 2.0 * grow_t) + sin(grow_t * 3.1415926) * 0.14;
	float wilt = smoothstep(0.80, 1.0, age);
	float sink = wilt * wilt * 0.92;

	float charge = smoothstep(0.09, u_burst, age) * (1.0 - smoothstep(u_burst, u_burst + 0.025, age));
	float sx = 1.0;
	float sy = 1.0;
	float tremble = 0.0;
	if (age < u_burst) {
		float k = smoothstep(0.09, u_burst, age);
		tremble = sin(age * 165.0 + VERTEX.x * 7.0) * 0.032 * k * k;
		sx = 1.0 + 0.24 * k + tremble;
		sy = 1.0 + 0.16 * k - tremble * 0.7;
	} else {
		float e = age - u_burst;
		float sp = exp(-e * 11.0) * cos(e * 38.0);
		sx = 1.0 + 0.26 * sp;
		sy = 1.0 - 0.30 * sp;
	}

	float h_w = clamp(VERTEX.y, 0.0, 1.05);
	float cap_w = smoothstep(0.42, 0.72, UV.y);
	vec3 pos = VERTEX;
	pos.x *= mix(1.0 + (sx - 1.0) * 0.38, sx, cap_w) * (1.0 - wilt * 0.26);
	pos.z *= mix(1.0 + (sx - 1.0) * 0.38, sx, cap_w) * (1.0 - wilt * 0.26);
	pos.y = pos.y * sy * max(0.02, grow) - sink - cap_w * wilt * 0.18;
	pos.x += (sin(TIME * 2.6 + h_w * 2.4 + age * 4.0) * 0.024 + tremble * 0.65) * h_w;
	VERTEX = pos;

	float pulse_chg = smoothstep(0.06, u_burst, age) * (0.72 + 0.28 * sin(age * (32.0 + 55.0 * charge)));
	float burst_flash = exp(-max(0.0, age - u_burst) * 14.0) * smoothstep(u_burst - 0.03, u_burst, age);
	float post_glow = smoothstep(u_burst, u_burst + 0.04, age) * (1.0 - smoothstep(u_burst + 0.08, 0.92, age)) * (0.58 + 0.20 * sin(age * 16.0));
	v_gill_glow = clamp(pulse_chg * 0.95 + burst_flash * 1.45 + post_glow * 0.68, 0.08, 2.2) * (1.0 - wilt * 0.85);

	vec3 wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_world_n = length(wn) > 1e-4 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.5);
	float u = UV.x;
	float v = UV.y;
	vec4 n_tex = texture(noise_atlas, vec2(u * 3.0, v * 4.5));

	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float d_noise = n_tex.r * 0.72 + n_tex.a * 0.28;
		float cut = 1.0 - v_color.a;
		if (d_noise < cut) { discard; }
		dissolve_edge = smoothstep(cut + 0.14, cut, d_noise);
	}

	vec3 nrm = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	if (!FRONT_FACING) { nrm = -nrm; }
	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - clamp(abs(dot(n_view, v_view)), 0.0, 1.0)), 2.4);

	vec3 key_dir = normalize(vec3(0.48, 0.80, 0.36));
	vec3 fill_dir = normalize(vec3(-0.62, 0.24, -0.74));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz + vec3(0.0, 0.0, 1e-5));
	float spec_dew = pow(max(dot(nrm, normalize(key_dir + view_w)), 0.0), 38.0);

	vec3 bio_lin = pow(max(v_color.rgb, vec3(0.02, 0.18, 0.16)), vec3(1.5));
	vec3 bio_hot = mix(bio_lin * vec3(0.88, 1.32, 1.22), vec3(0.88, 1.0, 0.96), 0.38);
	float gain = 0.55 + log2(1.0 + hdr) * 0.58;

	vec3 col;
	if (v < 0.11) {
		float hyphae = smoothstep(0.16, 0.02, n_tex.g);
		col = mix(vec3(0.06, 0.08, 0.09), vec3(0.22, 0.17, 0.20), v / 0.11) * (0.30 + 0.65 * ndl + 0.22 * fill)
			+ bio_lin * (hyphae * (0.85 + 0.85 * v_gill_glow) + fresnel * 0.35) * gain;
	} else if (v < 0.365) {
		float st_t = clamp((v - 0.11) / 0.255, 0.0, 1.0);
		vec3 ivory = mix(vec3(0.28, 0.24, 0.29), vec3(0.80, 0.74, 0.71), st_t) * (0.86 + 0.18 * n_tex.b);
		col = ivory * (0.28 + 0.68 * ndl + 0.24 * fill) + bio_lin * smoothstep(0.30, 1.0, st_t) * v_gill_glow * 0.75 * gain;
	} else if (v < 0.458) {
		float an_t = clamp((v - 0.365) / 0.093, 0.0, 1.0);
		col = mix(vec3(0.58, 0.52, 0.57), vec3(0.88, 0.84, 0.80), an_t) * (0.32 + 0.62 * ndl + 0.25 * fill)
			+ bio_hot * (0.35 + 0.65 * an_t) * v_gill_glow * 0.68 * gain;
	} else if (v < 0.695) {
		float g_t = clamp((v - 0.458) / 0.237, 0.0, 1.0);
		float rib = 0.5 + 0.5 * sin(u * 20.0 * 6.2831853);
		float deep_cleft = 1.0 - rib;
		col = vec3(0.24, 0.22, 0.28) * (0.30 + 0.45 * ndl)
			+ mix(bio_lin, bio_hot, clamp(deep_cleft * 0.68 + v_gill_glow * 0.35, 0.0, 1.0)) * (0.42 + deep_cleft * 0.88) * (1.0 - g_t * 0.65) * v_gill_glow * gain * 1.25;
	} else if (v < 0.955) {
		float c_t = clamp((v - 0.695) / 0.260, 0.0, 1.0);
		vec3 cap_col = mix(vec3(0.07, 0.015, 0.055), vec3(0.36, 0.045, 0.115), smoothstep(0.0, 0.42, c_t));
		cap_col = mix(cap_col, vec3(0.58, 0.095, 0.175), smoothstep(0.38, 0.96, c_t)) * (0.88 + 0.18 * n_tex.r);
		float rim_sss = smoothstep(0.26, 0.0, c_t) * (0.35 + 0.65 * fresnel) * v_gill_glow;
		col = cap_col * (0.26 + 0.78 * ndl + 0.20 * fill) + vec3(1.0, 0.92, 0.86) * spec_dew * 0.24
			+ vec3(0.72, 0.26, 0.36) * fresnel * 0.22 + bio_hot * rim_sss * 0.46 * gain;
	} else {
		col = vec3(0.80, 0.74, 0.67) * (0.36 + 0.68 * ndl + 0.22 * fill) + bio_hot * fresnel * v_gill_glow * 0.16 * gain;
	}
	col += bio_hot * dissolve_edge * 1.35 * gain;
	ALBEDO = col;
	ALPHA = 1.0;
}
"""


# Dedicated Ice Spire Solid Batch (SOLID_ICE_SPIRE = 6): Museum-grade sculpted 3D Hoarfrost Glacier Blade Cluster
# with kinetic outBack ground eruption punch, harmonic pre-shatter tremor, 2-layer parallax internal crystal fractures,
# deep abyssal sapphire subsurface translucency, frosted basal rime collar, travelling prismatic glint wave,
# and synchronized pre-shatter fracture-vein ignition.
const _SHADER_ICE_SPIRE_SOLID := """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying vec3 v_local_p;
varying float v_birth_flash;
varying float v_shimmer_band;
varying float v_stress;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	float age = clamp(v_custom.x, 0.0, 1.0);
	float shim_t0 = (v_custom.w > 0.05 && v_custom.w < 0.82) ? v_custom.w : 0.44;

	// Act II: Snappy kinetic outBack upward eruption punch out of the stone floor
	float g_u = clamp(age / 0.095, 0.0, 1.0);
	float s1 = g_u - 1.0;
	float grow = max(0.02, 1.0 + 2.75 * s1 * s1 * s1 + 1.75 * s1 * s1);
	// Momentary crisp white freeze-flash right on eruption punch
	v_birth_flash = exp(-age * 36.0) * smoothstep(0.0, 0.012, age + 0.012);

	// Act III: Travelling diagonal prismatic glint wave sweeping up the crystal facets from base to tip
	float shim_prog = (age - shim_t0) / 0.18;
	float shim_active = step(0.0, shim_prog) * step(shim_prog, 1.30);
	float d_shim = abs((UV.y + sin(UV.x * 6.2831853) * 0.09) - clamp(shim_prog, 0.0, 1.15));
	v_shimmer_band = shim_active * exp(-d_shim * d_shim * 18.0) * smoothstep(1.30, 0.92, shim_prog);

	// Act IV: High-frequency harmonic crystalline tremor + pre-shatter fracture stress build
	float stress = smoothstep(0.76, 0.96, age);
	v_stress = stress;
	float h_w = clamp(VERTEX.y, 0.0, 1.15);
	float tremor = sin(age * 245.0 + VERTEX.y * 14.0 + MODEL_MATRIX[3].x * 5.0) * 0.026 * stress * stress;
	float swell = 1.0 + 0.055 * smoothstep(0.86, 0.98, age);

	vec3 pos = VERTEX;
	pos.x = pos.x * swell + tremor * h_w;
	pos.z = pos.z * swell + cos(age * 215.0 + MODEL_MATRIX[3].z * 7.0) * 0.018 * stress * stress * h_w;
	// Anchor buried basal collar below floor while punching blade upward
	pos.y = pos.y * grow - (1.0 - min(grow, 1.0)) * 0.14;

	VERTEX = pos;
	v_local_p = pos;

	vec3 wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_world_n = length(wn) > 1e-4 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.5);
	float u = UV.x;
	float v = UV.y;

	// Vertically elongated diagonal glacial cleavage UVs (natural crystal stress veins, never uniform honeycomb!)
	vec2 vor_uv = vec2(u * 1.35 + v * 0.42 + v_local_p.x * 0.38, v * 1.15 - u * 0.25 + v_local_p.z * 0.35);
	vec4 vor0 = texture(noise_atlas, vor_uv);
	vec4 fine0 = texture(noise_atlas, vec2(u * 2.6 + 0.31, v * 3.4 + 0.57));

	// Crisp crystalline fracture shatter-dissolve at end of life (synchronized with shard storm)
	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float d_noise = vor0.g * 0.55 + fine0.r * 0.45;
		float cut = 1.0 - v_color.a;
		if (d_noise < cut) {
			discard;
		}
		dissolve_edge = smoothstep(cut + 0.14, cut, d_noise);
	}

	// Orthonormal world tangent frame & tangent-space view ray for true internal glacial refraction parallax
	vec3 base_n = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	vec3 ref_up = abs(base_n.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t_raw = cross(ref_up, base_n);
	vec3 tang = length(t_raw) > 1e-4 ? normalize(t_raw) : vec3(1.0, 0.0, 0.0);
	vec3 bitang = cross(base_n, tang);

	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_view, v_view)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.65);
	float razor_rim = pow(max(0.0, 1.0 - ndv), 5.2);

	vec3 view_raw = (INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz;
	vec3 view_w = length(view_raw) > 1e-4 ? normalize(view_raw) : vec3(0.0, 0.0, 1.0);
	vec3 view_ts = vec3(dot(view_w, tang), dot(view_w, bitang), max(abs(dot(view_w, base_n)), 0.24));
	vec2 p_dir = clamp(view_ts.xy / view_ts.z, vec2(-1.5), vec2(1.5));

	// Ultra-subtle glacial polish ripple (preserves razor flat-faceted crystal planes!)
	float hx = texture(noise_atlas, vor_uv + vec2(0.018, 0.0)).b;
	float hy = texture(noise_atlas, vor_uv + vec2(0.0, 0.018)).b;
	vec2 v_grad = clamp(vec2(vor0.b - hx, vor0.b - hy) * 4.5, vec2(-0.35), vec2(0.35));
	vec3 n_pert = base_n + (tang * v_grad.x + bitang * v_grad.y) * 0.12;
	vec3 nrm = length(n_pert) > 1e-4 ? normalize(n_pert) : base_n;

	// Arena key & cool twilight fill lighting with strong facet-to-facet contrast
	vec3 key_dir = normalize(vec3(0.48, 0.80, 0.35));
	vec3 fill_dir = normalize(vec3(-0.66, 0.20, -0.72));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);
	vec3 half_v = normalize(key_dir + view_w);
	float spec_glass = pow(max(dot(nrm, half_v), 0.0), 86.0);
	float spec_broad = pow(max(dot(nrm, half_v), 0.0), 22.0);
	// Secondary sharp arena back-rim specular catchlight
	vec3 half_fill = normalize(fill_dir + view_w);
	float spec_fill = pow(max(dot(nrm, half_fill), 0.0), 42.0);

	// 2-layer view-dependent internal parallax cleavage veins (sparse & organic, NOT honeycomb!)
	vec4 inner1 = texture(noise_atlas, vor_uv - p_dir * 0.065 + vec2(0.17, 0.29));
	vec4 inner2 = texture(noise_atlas, vor_uv * 1.35 - p_dir * 0.145 + vec2(0.53, 0.13));
	float vein_mask = smoothstep(0.38, 0.82, fine0.b * 0.65 + vor0.r * 0.35);
	float cleave1 = smoothstep(0.11, 0.012, inner1.g) * vein_mask;
	float cleave2 = smoothstep(0.10, 0.010, inner2.g) * (0.45 + 0.55 * vein_mask);
	float caustic_cloud = smoothstep(0.32, 0.86, inner1.b * 0.55 + inner2.r * 0.45);
	float bubbles = smoothstep(0.79, 0.96, inner1.a * 0.55 + inner2.a * 0.45) * (0.55 + 0.45 * sin(TIME * 6.5 + inner2.r * 22.0));

	// Subsurface glacial translucency: deep dark-sapphire thick core -> jewel azure mid -> luminous diamond-cyan razor tips
	float tip_thin = smoothstep(0.36, 0.98, v);
	float rime_zone = smoothstep(0.16, 0.03, v);
	float sss_back = pow(max(0.0, dot(view_w, -key_dir)), 2.6) * (0.30 + 0.70 * (1.0 - ndl));
	float edge_thin = clamp(fresnel * 0.76 + tip_thin * 0.58, 0.0, 1.0);

	vec3 abyss_sapphire = vec3(0.006, 0.026, 0.115);
	vec3 deep_glacier = vec3(0.018, 0.115, 0.365);
	vec3 vivid_azure = vec3(0.068, 0.385, 0.780);
	vec3 arctic_cyan = vec3(0.240, 0.820, 1.000);
	vec3 diamond_white = vec3(0.950, 0.992, 1.000);

	// Rich faceted optical shading: dark indigo-sapphire shadow facets contrasted against glowing azure-cyan lit planes
	float facet_light = clamp(0.14 + 0.72 * pow(ndl, 1.15) + 0.18 * fill, 0.0, 1.0);
	vec3 core_col = mix(abyss_sapphire, deep_glacier, smoothstep(0.0, 0.55, facet_light));
	core_col = mix(core_col, vivid_azure, smoothstep(0.42, 1.0, facet_light) * (0.68 + 0.32 * tip_thin));
	// Translucent internal glacial turquoise caustic glow shining from deep inside the crystal
	core_col += mix(deep_glacier, arctic_cyan, 0.62) * caustic_cloud * (0.16 + 0.36 * sss_back + 0.24 * tip_thin);
	core_col = mix(core_col, arctic_cyan, clamp(edge_thin * 0.46 + tip_thin * tip_thin * 0.34, 0.0, 0.74));

	float gain = 0.42 + log2(1.0 + hdr) * 0.42;
	vec3 internal_refract = mix(vivid_azure * 1.40, arctic_cyan * 1.30, 0.58) * (cleave1 * 0.46 + cleave2 * 0.52)
		+ diamond_white * bubbles * 0.82;

	vec3 glass_lit = core_col * (0.90 + 0.16 * vor0.b)
		+ internal_refract * gain * 0.54
		+ arctic_cyan * (fresnel * 0.78 + spec_broad * 0.28 + spec_fill * 0.45) * gain
		+ diamond_white * (spec_glass * 1.65 + razor_rim * 1.15 * gain);

	// Frosted snow-rime basal collar (v < 0.15) anchoring the spire into stone with crisp ground AO
	float ground_ao = mix(0.42, 1.0, smoothstep(0.0, 0.14, v));
	vec3 rime_col = mix(vec3(0.055, 0.145, 0.305), vec3(0.46, 0.72, 0.88), clamp(0.22 + 0.74 * ndl + 0.18 * fill, 0.0, 1.0))
		* (0.86 + 0.24 * fine0.r) * ground_ao
		+ diamond_white * smoothstep(0.78, 0.96, fine0.a) * 0.48;
	vec3 col = mix(glass_lit, rime_col, rime_zone * 0.84);

	// Act II/III/IV signature dynamic luminance (kept crisp & jewel-like, never flat white clipped!):
	//   1) Momentary birth white-cyan freeze punch
	//   2) Sweeping prismatic diamond shimmer wave down the ridge
	//   3) Pre-shatter internal fracture veins igniting cyan -> white through the deep blue crystal
	float stress_veins = smoothstep(0.16, 0.015, min(vor0.g, inner1.g)) * v_stress;
	float pre_flash = pow(smoothstep(0.88, 0.99, age), 2.2);
	col += mix(arctic_cyan, diamond_white, 0.72) * (v_birth_flash * 1.05 + v_shimmer_band * 0.78) * gain;
	col += mix(arctic_cyan, diamond_white, clamp(pre_flash * 0.75 + 0.30, 0.0, 1.0))
		* (stress_veins * 1.15 + pre_flash * 0.65 + dissolve_edge * 1.15) * gain;

	ALBEDO = col;
	ALPHA = 1.0;
}
"""


const _SHADER_ICE_SPIRE_SOLID_WEB := """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying float v_birth_flash;
varying float v_shimmer_band;
varying float v_stress;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	float age = clamp(v_custom.x, 0.0, 1.0);
	float shim_t0 = (v_custom.w > 0.05 && v_custom.w < 0.82) ? v_custom.w : 0.44;

	float g_u = clamp(age / 0.095, 0.0, 1.0);
	float s1 = g_u - 1.0;
	float grow = max(0.02, 1.0 + 2.75 * s1 * s1 * s1 + 1.75 * s1 * s1);
	v_birth_flash = exp(-age * 36.0) * smoothstep(0.0, 0.012, age + 0.012);

	float shim_prog = (age - shim_t0) / 0.18;
	float shim_active = step(0.0, shim_prog) * step(shim_prog, 1.30);
	float d_shim = abs((UV.y + sin(UV.x * 6.2831853) * 0.09) - clamp(shim_prog, 0.0, 1.15));
	v_shimmer_band = shim_active * exp(-d_shim * d_shim * 18.0) * smoothstep(1.30, 0.92, shim_prog);

	float stress = smoothstep(0.76, 0.96, age);
	v_stress = stress;
	float h_w = clamp(VERTEX.y, 0.0, 1.15);
	float tremor = sin(age * 245.0 + VERTEX.y * 14.0 + MODEL_MATRIX[3].x * 5.0) * 0.026 * stress * stress;
	float swell = 1.0 + 0.055 * smoothstep(0.86, 0.98, age);

	vec3 pos = VERTEX;
	pos.x = pos.x * swell + tremor * h_w;
	pos.z = pos.z * swell;
	pos.y = pos.y * grow - (1.0 - min(grow, 1.0)) * 0.14;
	VERTEX = pos;

	vec3 wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_world_n = length(wn) > 1e-4 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float age = clamp(v_custom.x, 0.0, 1.0);
	float hdr = max(v_custom.z, 0.5);
	float v = UV.y;

	vec2 vor_uv = vec2(UV.x * 1.35 + v * 0.42, v * 1.15 - UV.x * 0.25);
	vec4 vor0 = texture(noise_atlas, vor_uv);
	vec4 inner1 = texture(noise_atlas, vor_uv * 1.35 + vec2(0.19, 0.31));

	float dissolve_edge = 0.0;
	if (v_color.a < 0.96) {
		float d_noise = vor0.g * 0.55 + inner1.r * 0.45;
		float cut = 1.0 - v_color.a;
		if (d_noise < cut) { discard; }
		dissolve_edge = smoothstep(cut + 0.14, cut, d_noise);
	}

	vec3 nrm = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_view, v_view)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.65);
	float razor_rim = pow(max(0.0, 1.0 - ndv), 5.2);

	vec3 key_dir = normalize(vec3(0.48, 0.80, 0.35));
	vec3 fill_dir = normalize(vec3(-0.66, 0.20, -0.72));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz + vec3(0.0, 0.0, 1e-5));
	float spec_glass = pow(max(dot(nrm, normalize(key_dir + view_w)), 0.0), 64.0);

	float tip_thin = smoothstep(0.36, 0.98, v);
	float rime_zone = smoothstep(0.16, 0.03, v);
	float vein_mask = smoothstep(0.38, 0.82, inner1.b * 0.65 + vor0.r * 0.35);
	float cleave = smoothstep(0.11, 0.012, vor0.g) * vein_mask * 0.55 + smoothstep(0.10, 0.010, inner1.g) * 0.45;
	float gain = 0.50 + log2(1.0 + hdr) * 0.46;

	vec3 abyss_sapphire = vec3(0.024, 0.068, 0.220);
	vec3 deep_glacier = vec3(0.055, 0.245, 0.580);
	vec3 vivid_azure = vec3(0.145, 0.520, 0.880);
	vec3 arctic_cyan = vec3(0.340, 0.860, 1.000);
	vec3 diamond_white = vec3(0.960, 0.995, 1.000);

	float facet_light = clamp(0.16 + 0.70 * ndl + 0.18 * fill, 0.0, 1.0);
	vec3 core_col = mix(abyss_sapphire, deep_glacier, smoothstep(0.0, 0.55, facet_light));
	core_col = mix(core_col, vivid_azure, smoothstep(0.42, 1.0, facet_light) * (0.68 + 0.32 * tip_thin));
	core_col = mix(core_col, arctic_cyan, clamp((fresnel * 0.72 + tip_thin * 0.52) * 0.48, 0.0, 0.74));
	vec3 glass_lit = core_col * (0.90 + 0.16 * vor0.b)
		+ arctic_cyan * (cleave * 0.46 + fresnel * 0.74) * gain
		+ diamond_white * (spec_glass * 1.45 + razor_rim * 1.08 * gain);

	vec3 rime_col = mix(vec3(0.12, 0.26, 0.46), vec3(0.64, 0.82, 0.94), clamp(0.24 + 0.70 * ndl + 0.20 * fill, 0.0, 1.0)) * (0.88 + 0.18 * inner1.r);
	vec3 col = mix(glass_lit, rime_col, rime_zone * 0.82);

	float stress_veins = smoothstep(0.16, 0.015, min(vor0.g, inner1.g)) * v_stress;
	float pre_flash = pow(smoothstep(0.88, 0.99, age), 2.2);
	col += mix(arctic_cyan, diamond_white, 0.72) * (v_birth_flash * 1.00 + v_shimmer_band * 0.74) * gain;
	col += mix(arctic_cyan, diamond_white, clamp(pre_flash * 0.75 + 0.30, 0.0, 1.0))
		* (stress_veins * 1.10 + pre_flash * 0.62 + dissolve_edge * 1.08) * gain;

	ALBEDO = col;
	ALPHA = 1.0;
}
"""
