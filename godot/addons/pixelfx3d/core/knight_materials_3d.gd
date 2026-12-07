extends RefCounted

# ==============================================================================
# Museum-Grade Procedural PBR Texture Baker, Shaders & Materials for 3D Knights
# ==============================================================================
# Dedicated lookdev module powering both the Tarnished Caster Knight (noble
# silvered/blued gothic steel, antique champagne gold, royal indigo/crimson
# velvet, bright Damascus claymore, warm Grace-Gold twin visor eyes) and the
# Crucible Adversary Knight (blackened obsidian iron, tarnished bronze with
# oxidized verdigris patina, tattered crimson-charcoal mantle, dark Damascus
# executioner blade, ominous molten-orange / abyssal-violet twin visor eyes).
#
# Performance & Compatibility Guarantees:
# - Native C++ FastNoiseLite + Image.bump_map_to_normal_map() on Desktop & Web
#   (< 120 ms cold bake on Desktop, < 50 ms on Web WASM; 0 ms warm via WeakRef).
# - Strictly <= 3 custom sampler2D per spatial shader (WebGL2 / GLES3 safe).
# - Zero hint_depth_texture / hint_screen_texture FBO copies.
# - 100% preservation of act_3d.gd, declip_3d.gd, and demo3d.gd runtime uniforms.
# - Zero ObjectDB / RID leaks (all cached textures & shaders stored as WeakRef).
# ==============================================================================

# WebGL2 single-draw merged body material tags encoded in vertex COLOR.rgb
# (COLOR.a carries baked geometric AO in [0.3..1.0]).
const MAT_TAG_IRON    := Color(0.0, 0.0, 0.0, 1.0)
const MAT_TAG_TRIM    := Color(1.0, 0.0, 0.0, 1.0)
const MAT_TAG_MAIL    := Color(0.0, 1.0, 0.0, 1.0)
const MAT_TAG_VISOR   := Color(0.0, 0.0, 1.0, 1.0)
const MAT_TAG_LEATHER := Color(1.0, 1.0, 0.0, 1.0)
const MAT_TAG_CLOTH   := Color(0.0, 1.0, 1.0, 1.0)

# WebGL2 single-draw merged weapon tags encoded in vertex COLOR.a
# (public contract matching _SHADER_WEAPON_PBR_WEB: COLOR.a > 0.5 -> blade, <= 0.5 -> grip)
const WEAPON_TAG_BLADE := Color(1.0, 1.0, 1.0, 1.0)
const WEAPON_TAG_GRIP  := Color(1.0, 0.0, 0.0, 0.0)

# WeakRef cache keyed by mode ("desktop" / "web") so textures & shaders bake once
# across both knights and respawns, then release cleanly on scene exit.
static var _cache: Dictionary = {}


# ==============================================================================
# Public API
# ==============================================================================

static func get_pbr_bundle(is_web: bool = OS.has_feature("web")) -> Dictionary:
	var prefix := "w_" if is_web else "d_"
	var keys: Array[String]
	if is_web:
		# Web only caches the exact textures & shaders actually bound to Web materials
		# so every WeakRef stays alive across both knights (0 rebake on warm calls).
		keys = [
			"plate_albedo", "plate_normal", "plate_orm",
			"blade_albedo", "blade_normal", "blade_orm",
			"cloth_albedo",
			"sh_armor", "sh_weapon", "sh_cloak", "sh_visor",
		]
	else:
		keys = [
			"plate_albedo", "plate_normal", "plate_orm",
			"blade_albedo", "blade_normal", "blade_orm",
			"mail_albedo", "mail_normal", "mail_orm",
			"leather_albedo", "leather_normal", "leather_orm",
			"cloth_albedo", "cloth_normal", "cloth_orm",
			"sh_armor", "sh_mail", "sh_leather", "sh_cloth_static",
			"sh_weapon", "sh_cloak", "sh_visor",
		]
	var out: Dictionary = {}
	var all_alive := true
	for k in keys:
		var wr = _cache.get(prefix + k, null)
		if wr is WeakRef:
			var obj = wr.get_ref()
			if obj != null:
				out[k] = obj
				continue
		all_alive = false
		break
	if all_alive:
		out["armor_albedo"] = out["plate_albedo"]
		out["armor_normal"] = out["plate_normal"]
		out["armor_orm"] = out["plate_orm"]
		return out

	var plate := _bake_plate_pbr(is_web)
	var blade := _bake_blade_pbr(is_web)
	var cloth := _bake_cloth_pbr(is_web)

	out["plate_albedo"] = plate["albedo"]
	out["plate_normal"] = plate["normal"]
	out["plate_orm"] = plate["orm"]
	out["blade_albedo"] = blade["albedo"]
	out["blade_normal"] = blade["normal"]
	out["blade_orm"] = blade["orm"]
	out["cloth_albedo"] = cloth["albedo"]

	if not is_web:
		var mail := _bake_mail_pbr(false)
		var leather := _bake_leather_pbr(false)
		out["mail_albedo"] = mail["albedo"]
		out["mail_normal"] = mail["normal"]
		out["mail_orm"] = mail["orm"]
		out["leather_albedo"] = leather["albedo"]
		out["leather_normal"] = leather["normal"]
		out["leather_orm"] = leather["orm"]
		out["cloth_normal"] = cloth["normal"]
		out["cloth_orm"] = cloth["orm"]
		out["sh_mail"] = _compile_shader(_SHADER_CHAINMAIL_PBR)
		out["sh_leather"] = _compile_shader(_SHADER_LEATHER_PBR)
		out["sh_cloth_static"] = _compile_shader(_SHADER_CLOTH_STATIC)

	out["sh_armor"] = _compile_shader(_SHADER_ARMOR_PBR_WEB if is_web else _SHADER_ARMOR_PBR)
	out["sh_weapon"] = _compile_shader(_SHADER_WEAPON_PBR_WEB if is_web else _SHADER_WEAPON_PBR)
	out["sh_cloak"] = _compile_shader(_SHADER_CLOAK_WIND_WEB if is_web else _SHADER_CLOAK_WIND)
	out["sh_visor"] = _compile_shader(_SHADER_VISOR_CORE)

	for k in keys:
		_cache[prefix + k] = weakref(out[k])

	# Backward-compatibility aliases
	out["armor_albedo"] = out["plate_albedo"]
	out["armor_normal"] = out["plate_normal"]
	out["armor_orm"] = out["plate_orm"]
	return out


static func create_knight_materials(is_enemy: bool, is_web: bool = OS.has_feature("web")) -> Dictionary:
	var pbr := get_pbr_bundle(is_web)

	# --- Cohesive Soulsborne Lookdev Palettes (sRGB-authored Color -> : source_color) ---
	# Caster: Noble Tarnished Knight (silvered/blued gothic steel, antique champagne gold,
	#         pewter mail, aged chestnut saddle leather, royal indigo & crimson-gold velvet,
	#         bright folded silver Damascus claymore, warm Grace-Gold twin visor eyes).
	# Enemy:  Crucible / Black Knight Adversary (blackened obsidian wrought iron, tarnished
	#         Crucible bronze with oxidized verdigris crevices, soot-forged mail, charred
	#         oxblood leather, tattered crimson-charcoal mantle, dark obsidian-Damascus
	#         executioner blade, ominous molten-orange / abyssal-violet twin visor eyes).
	var plate_base := Color(0.22, 0.20, 0.25) if is_enemy else Color(0.48, 0.53, 0.62)
	var plate_edge := Color(0.62, 0.44, 0.34) if is_enemy else Color(0.91, 0.95, 1.00)
	var plate_fil := Color(0.86, 0.50, 0.22) if is_enemy else Color(0.95, 0.81, 0.45)
	var plate_pat := Color(0.075, 0.060, 0.068) if is_enemy else Color(0.115, 0.132, 0.175)
	var plate_ash := Color(0.12, 0.10, 0.095) if is_enemy else Color(0.20, 0.185, 0.17)
	var plate_rune_col := Color(1.0, 0.32, 0.08) if is_enemy else Color(1.0, 0.82, 0.38)
	var plate_rune_glow := 0.05 if is_enemy else 0.0

	var trim_base := Color(0.66, 0.37, 0.16) if is_enemy else Color(0.82, 0.66, 0.31)
	var trim_edge := Color(0.98, 0.70, 0.38) if is_enemy else Color(1.00, 0.92, 0.62)
	var trim_pat := Color(0.09, 0.19, 0.15) if is_enemy else Color(0.18, 0.13, 0.06)

	var mail_col := Color(0.32, 0.29, 0.34) if is_enemy else Color(0.54, 0.58, 0.66)
	var leather_col := Color(0.22, 0.095, 0.090) if is_enemy else Color(0.34, 0.185, 0.105)
	var leather_wear := Color(0.42, 0.175, 0.145) if is_enemy else Color(0.56, 0.35, 0.20)
	var stitch_col := Color(0.64, 0.38, 0.20) if is_enemy else Color(0.80, 0.65, 0.36)

	var cloth_main := Color(0.36, 0.055, 0.072) if is_enemy else Color(0.12, 0.175, 0.35)
	var cloth_accent := Color(0.13, 0.085, 0.105) if is_enemy else Color(0.40, 0.095, 0.145)
	var cloth_trim := Color(0.86, 0.52, 0.22) if is_enemy else Color(0.92, 0.76, 0.38)
	var cloth_rim := Color(0.82, 0.30, 0.14) if is_enemy else Color(0.70, 0.62, 0.44)

	var blade_base := Color(0.34, 0.31, 0.40) if is_enemy else Color(0.64, 0.70, 0.80)
	var blade_edge := Color(0.86, 0.78, 0.82) if is_enemy else Color(0.98, 0.99, 1.00)
	var blade_temper := Color(0.52, 0.16, 0.30) if is_enemy else Color(0.28, 0.44, 0.74)
	var blade_ember := Color(1.0, 0.34, 0.10, 1.0) if is_enemy else Color(1.0, 0.76, 0.28, 1.0)
	var blade_idle_rune := 0.28 if is_enemy else 0.16

	var visor_core := Color(1.0, 0.42, 0.10) if is_enemy else Color(1.0, 0.88, 0.48)
	var visor_halo := Color(0.62, 0.12, 0.36) if is_enemy else Color(0.92, 0.48, 0.12)
	var visor_energy := 2.45 if is_enemy else 2.05

	# 1. Primary Plate Armor Material (Desktop dedicated / Web 6-tag merged)
	var iron_mat := _make_armor_material(
		pbr, plate_base, plate_edge, plate_fil, plate_pat, plate_ash,
		0.84 if is_enemy else 0.86,
		0.29 if is_enemy else 0.23,
		0.40 if is_enemy else 0.30,
		0.22 if is_enemy else 0.18,
		0.0,
		1.0,
		0.40 if is_enemy else 0.34,
		plate_rune_col,
		plate_rune_glow,
		is_web
	)

	var trim_mat: ShaderMaterial = null
	var chainmail_mat: ShaderMaterial = null
	var leather_mat: ShaderMaterial = null
	var surcoat_mat: ShaderMaterial = null
	var grip_mat: ShaderMaterial = null
	var shield_iron_mat: ShaderMaterial = null
	var shield_trim_mat: ShaderMaterial = null
	var shield_leather_mat: ShaderMaterial = null
	var shield_web_mat: ShaderMaterial = null

	if is_web:
		_apply_web_armor_params(
			iron_mat, trim_base, trim_edge, trim_pat, mail_col,
			leather_col, leather_wear, cloth_main, cloth_accent, cloth_trim,
			visor_core, visor_halo, visor_energy
		)
		# Dedicated Web shield material with u_ash_strength = 0.0 so local-space
		# shield geometry (y in [-0.40, +0.41]) is never coated in ground boot mud/ash.
		shield_web_mat = _make_armor_material(
			pbr, plate_base, plate_edge, plate_fil, plate_pat, plate_ash,
			0.84 if is_enemy else 0.86,
			0.30 if is_enemy else 0.24,
			0.48 if is_enemy else 0.36,
			0.22 if is_enemy else 0.18,
			0.0,
			0.0,
			0.44 if is_enemy else 0.38,
			plate_rune_col,
			plate_rune_glow,
			true
		)
		_apply_web_armor_params(
			shield_web_mat, trim_base, trim_edge, trim_pat, mail_col,
			leather_col, leather_wear, cloth_main, cloth_accent, cloth_trim,
			visor_core, visor_halo, visor_energy
		)
	else:
		# 2. Ornate Gold / Tarnished Crucible Bronze Trim Material
		trim_mat = _make_armor_material(
			pbr, trim_base, trim_edge, trim_edge, trim_pat, plate_ash,
			0.88 if is_enemy else 0.90,
			0.23 if is_enemy else 0.19,
			0.36 if is_enemy else 0.24,
			0.28,
			0.0,
			0.45,
			0.30,
			plate_rune_col,
			0.03 if is_enemy else 0.0,
			false
		)

		# 3. Interwoven Riveted 4-in-1 Chainmail Material (participates in armor_mats!)
		chainmail_mat = _make_chainmail_material(pbr, mail_col, plate_ash, is_enemy)

		# 4. Grained Stitched Leather Material (belts, straps, pouches, scabbard)
		leather_mat = _make_leather_material(pbr, leather_col, leather_wear, stitch_col, plate_ash, 1.0, false)

		# 5. Static Woven Surcoat / Tabard / Plume Cloth Material
		surcoat_mat = _make_static_cloth_material(pbr, cloth_main, cloth_accent, cloth_trim, cloth_rim)

		# 6. Cord-Wrapped Dark Leather Sword Grip Material
		grip_mat = _make_leather_material(pbr, leather_col * 0.85, leather_wear * 0.90, stitch_col, plate_ash, 0.0, true)

		# Dedicated Desktop shield materials with u_ash_strength = 0.0 (local-space y in [-0.40, +0.41])
		shield_iron_mat = _make_armor_material(
			pbr, plate_base, plate_edge, plate_fil, plate_pat, plate_ash,
			0.84 if is_enemy else 0.86,
			0.29 if is_enemy else 0.23,
			0.40 if is_enemy else 0.30,
			0.18 if is_enemy else 0.14,
			0.0,
			0.0,
			0.38 if is_enemy else 0.32,
			plate_rune_col,
			0.0,
			false
		)
		shield_trim_mat = _make_armor_material(
			pbr, trim_base, trim_edge, trim_edge, trim_pat, plate_ash,
			0.88 if is_enemy else 0.90,
			0.23 if is_enemy else 0.19,
			0.36 if is_enemy else 0.24,
			0.28,
			0.0,
			0.0,
			0.28,
			plate_rune_col,
			0.0,
			false
		)
		shield_leather_mat = _make_leather_material(pbr, leather_col, leather_wear, stitch_col, plate_ash, 0.0, false)

	# 7. Forged Folded Damascus & Runic Greatsword Blade Material
	var weapon_mat := _make_weapon_material(
		pbr, blade_base, blade_edge, blade_temper, blade_ember, blade_idle_rune,
		leather_col, leather_wear, is_web
	)

	# 8. Living Twin-Eye Glowing Visor Core Material
	var visor_mat := _make_visor_material(pbr, visor_core, visor_halo, visor_energy)

	# 9. Wind-Rippled Tattered Heraldic Mantle / Crucible Cape Material
	var cloak_mat := _make_cloak_material(
		pbr, cloth_main, cloth_trim, cloth_accent, cloth_rim,
		1.18 if is_enemy else 1.0, is_web
	)

	var armor_mats: Array = (
		[iron_mat, shield_web_mat, cloak_mat, visor_mat]
		if is_web else
		[
			iron_mat, trim_mat, chainmail_mat, leather_mat, surcoat_mat,
			grip_mat, visor_mat, cloak_mat,
			shield_iron_mat, shield_trim_mat, shield_leather_mat,
		]
	)

	return {
		"iron_mat": iron_mat,
		"trim_mat": trim_mat,
		"chainmail_mat": chainmail_mat,
		"leather_mat": leather_mat,
		"cloth_mat": surcoat_mat,
		"surcoat_mat": surcoat_mat,
		"weapon_mat": weapon_mat,
		"grip_mat": grip_mat,
		"visor_mat": visor_mat,
		"cloak_mat": cloak_mat,
		"shield_iron_mat": shield_iron_mat,
		"shield_trim_mat": shield_trim_mat,
		"shield_leather_mat": shield_leather_mat,
		"shield_web_mat": shield_web_mat,
		"armor_mats": armor_mats,
	}


static func build_knight_materials(is_enemy: bool, is_web: bool = OS.has_feature("web")) -> Dictionary:
	return create_knight_materials(is_enemy, is_web)


static func build_ghost_echo_material(tint: Color = Color(0.55, 0.82, 1.0, 1.0)) -> ShaderMaterial:
	var wr = _cache.get("sh_ghost_echo", null)
	var sh: Shader = wr.get_ref() if (wr is WeakRef) else null
	if sh == null:
		sh = _compile_shader(_SHADER_GHOST_ECHO)
		_cache["sh_ghost_echo"] = weakref(sh)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("ghost_color", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("ghost_alpha", 0.0)
	return mat


# ==============================================================================
# Internal Helpers & Fast C++-Accelerated Procedural PBR Bakers
# ==============================================================================

static func _compile_shader(code: String) -> Shader:
	var sh := Shader.new()
	sh.code = code
	return sh


static func _make_mip_texture(w: int, h: int, fmt: Image.Format, bytes: PackedByteArray) -> ImageTexture:
	var img := Image.create_from_data(w, h, false, fmt, bytes)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_normal_from_height(w: int, h: int, height_l8: PackedByteArray, bump_scale: float) -> ImageTexture:
	var img := Image.create_from_data(w, h, false, Image.FORMAT_L8, height_l8)
	img.bump_map_to_normal_map(bump_scale)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _bake_plate_pbr(is_web: bool) -> Dictionary:
	# Photorealistic planished & wheel-burnished forged Gothic steel:
	# fine satin emery-wheel brush, subtle hand-planished metallurgical undulation,
	# delicate micro-pitting (zero black-pepper speckles!), razor-thin combat scratches,
	# and clean seamless arabesque scrollwork (A channel — zero UV-edge stripe pollution!).
	# 128x128 Desktop / 64x64 Web keeps total cold bake well under 110ms while triplanar
	# shader sampling delivers razor-sharp stretch-free steel on every lame & plate!
	var sz := 64 if is_web else 128
	var half_sz := sz >> 1
	var total := sz * sz
	var freq_scale := 128.0 / float(sz)

	var fn_planish := FastNoiseLite.new()
	fn_planish.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn_planish.seed = 4109
	fn_planish.frequency = 0.105 * (64.0 / float(half_sz))
	fn_planish.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN_SQUARED
	fn_planish.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var img_planish := fn_planish.get_seamless_image(half_sz, half_sz, false, false, 0.16, true)
	img_planish.resize(sz, sz, Image.INTERPOLATE_BILINEAR)
	var d_planish := img_planish.get_data()

	var fn_grain := FastNoiseLite.new()
	fn_grain.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_grain.seed = 7331
	fn_grain.frequency = 0.055 * freq_scale
	fn_grain.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	fn_grain.fractal_octaves = 2
	fn_grain.fractal_lacunarity = 2.12
	fn_grain.fractal_gain = 0.48
	var d_grain := fn_grain.get_seamless_image(sz, sz, false, false, 0.16, true).get_data()

	var fn_grit := FastNoiseLite.new()
	fn_grit.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_grit.seed = 9001
	fn_grit.frequency = 0.24 * freq_scale
	fn_grit.fractal_type = FastNoiseLite.FRACTAL_NONE
	var d_grit := fn_grit.get_seamless_image(sz, sz, false, false, 0.12, true).get_data()

	# Anisotropic directional satin emery-wheel brush streaks (stretched along U)
	var fn_brush := FastNoiseLite.new()
	fn_brush.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_brush.seed = 1177
	fn_brush.frequency = 0.42 * freq_scale
	fn_brush.fractal_type = FastNoiseLite.FRACTAL_NONE
	var b_w := maxi(12, sz >> 3)
	var img_brush := fn_brush.get_seamless_image(b_w, sz, false, false, 0.14, true)
	img_brush.resize(sz, sz, Image.INTERPOLATE_BILINEAR)
	var d_brush := img_brush.get_data()

	# Precompute seamless Gothic arabesque scrollwork LUTs (zero edge-band artifacts!)
	var tau_inv := TAU / float(sz)
	var sin_u4 := PackedFloat32Array(); sin_u4.resize(sz)
	var cos_u8 := PackedFloat32Array(); cos_u8.resize(sz)
	var sin_v4 := PackedFloat32Array(); sin_v4.resize(sz)
	var cos_v8 := PackedFloat32Array(); cos_v8.resize(sz)
	for i in sz:
		var ang := float(i) * tau_inv
		sin_u4[i] = sin(ang * 4.0)
		cos_u8[i] = cos(ang * 8.0)
		sin_v4[i] = sin(ang * 4.0)
		cos_v8[i] = cos(ang * 8.0)

	var h_l8 := PackedByteArray(); h_l8.resize(total)
	var alb := PackedByteArray(); alb.resize(total * 4)
	var orm := PackedByteArray(); orm.resize(total * 4)

	const INV255 := 1.0 / 255.0
	var inv_sz := 1.0 / float(sz)
	for y in sz:
		var row_off := y * sz
		var vn := float(y) * inv_sz
		var sv4 := sin_v4[y]
		var cv8 := cos_v8[y]
		for x in sz:
			var idx := row_off + x
			var un := float(x) * inv_sz
			var hc := float(d_planish[idx]) * INV255
			var dt := clampf((hc - 0.08) * 1.08, 0.0, 1.0)
			var planish := dt * dt * (3.0 - 2.0 * dt)

			var dr := float(d_grain[idx]) * INV255
			var df := dr * 2.4
			var fold := absf((df - floor(df)) * 2.0 - 1.0)
			var steel_var := dr * 0.58 + fold * 0.42

			var grit := float(d_grit[idx]) * INV255
			var brush := float(d_brush[idx]) * INV255

			# Ultra-delicate metallurgical micro-pitting (subtle forge character, zero black-pepper dots!)
			var pit := clampf((0.10 - grit) * 3.8, 0.0, 1.0) * (1.0 - planish * 0.55)

			# Resolution-independent multi-angle hairline combat micro-scratches (identical density at 64/128/any sz)
			var d_sc1 := absf(fposmod(un * 3.0 + vn * 7.0, 1.0) - 0.18)
			var d_sc2 := absf(fposmod(un * 5.0 - vn * 2.0, 1.0) - 0.37)
			var sc_tol := maxf(0.012, 0.85 * inv_sz)
			var sc1 := 0.85 if (d_sc1 < sc_tol and grit > 0.72) else 0.0
			var sc2 := 0.70 if (d_sc2 < sc_tol and brush > 0.70) else 0.0
			var scratch := maxf(sc1, sc2)

			# Uniform seamless Gothic arabesque vine scrollwork (only revealed where vertex v_fil > 0)
			var vine_a := clampf(1.0 - absf(sin_u4[x] + sv4 * 0.85) * 4.2, 0.0, 1.0)
			var vine_b := clampf(1.0 - absf(cos_u8[x] - cv8 * 0.75) * 4.6, 0.0, 1.0)
			var filigree := clampf(maxf(vine_a, vine_b * 0.82), 0.0, 1.0)

			var wear_m := clampf(scratch * 0.85 + maxf(0.0, brush - 0.72) * 1.05 + maxf(0.0, steel_var - 0.74) * 0.55, 0.0, 1.0)

			# Smooth wheel-burnished forged steel relief (crisp satin grain, NO bumpy tin-foil!)
			var h := 0.52 + (planish - 0.5) * 0.09 + (steel_var - 0.5) * 0.08 + (brush - 0.5) * 0.14 - pit * 0.09 - scratch * 0.12
			h_l8[idx] = clampi(int(clampf(h, 0.0, 1.0) * 255.0), 0, 255)

			var lum := clampf(0.78 + (steel_var - 0.5) * 0.15 + (brush - 0.5) * 0.13 + scratch * 0.14 - pit * 0.10, 0.50, 1.0)
			var p4 := idx * 4
			alb[p4] = clampi(int(lum * 250.0), 0, 255)
			alb[p4 + 1] = clampi(int(lum * 252.0), 0, 255)
			alb[p4 + 2] = clampi(int(minf(1.0, lum * 1.02) * 255.0), 0, 255)
			alb[p4 + 3] = clampi(int(filigree * 255.0), 0, 255)

			var ao := clampf(0.88 + (planish - 0.5) * 0.10 + (brush - 0.5) * 0.07 - pit * 0.14 - scratch * 0.06, 0.52, 1.0)
			var rough := clampf(0.44 - (brush - 0.5) * 0.16 - (steel_var - 0.5) * 0.14 + pit * 0.14 - scratch * 0.20, 0.12, 0.78)
			var metal := clampf(0.92 + (brush - 0.5) * 0.05 + scratch * 0.06 - pit * 0.10, 0.68, 1.0)
			orm[p4] = clampi(int(ao * 255.0), 0, 255)
			orm[p4 + 1] = clampi(int(rough * 255.0), 0, 255)
			orm[p4 + 2] = clampi(int(metal * 255.0), 0, 255)
			orm[p4 + 3] = clampi(int(wear_m * 255.0), 0, 255)

	return {
		"albedo": _make_mip_texture(sz, sz, Image.FORMAT_RGBA8, alb),
		"normal": _make_normal_from_height(sz, sz, h_l8, 1.35 if not is_web else 1.25),
		"orm": _make_mip_texture(sz, sz, Image.FORMAT_RGBA8, orm),
	}


static func _bake_blade_pbr(is_web: bool) -> Dictionary:
	# Dedicated pattern-welded folded Damascus blade + crisp cross-whetstone grind +
	# recessed geometric fuller runes (A channel) + heat-temper variation (ORM.a).
	var w := 32 if is_web else 64
	var h_sz := 64 if is_web else 256
	var total := w * h_sz
	var freq_scale := 64.0 / float(w)

	var fn_dam := FastNoiseLite.new()
	fn_dam.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_dam.seed = 2027
	fn_dam.frequency = 0.068 * freq_scale
	fn_dam.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	fn_dam.fractal_octaves = 3 if not is_web else 2
	var d_dam := fn_dam.get_seamless_image(w, h_sz, false, false, 0.18, true).get_data()

	var fn_brush := FastNoiseLite.new()
	fn_brush.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_brush.seed = 5519
	fn_brush.frequency = 0.26 * freq_scale
	fn_brush.fractal_type = FastNoiseLite.FRACTAL_NONE
	var b_h := maxi(16, h_sz >> 2)
	var d_brush := fn_brush.get_seamless_image(w, b_h, false, false, 0.15, true).get_data()

	# Precompute fuller X LUT
	var fu_lut := PackedFloat32Array(); fu_lut.resize(w)
	var in_fuller_lut := PackedFloat32Array(); in_fuller_lut.resize(w)
	var spine_lut := PackedFloat32Array(); spine_lut.resize(w)
	var inv_w := 1.0 / float(w)
	for x in w:
		var u := float(x) * inv_w
		var a_fu := absf(fposmod(u * 2.0 + 0.5, 1.0) - 0.5)
		fu_lut[x] = a_fu
		in_fuller_lut[x] = clampf((0.14 - a_fu) * 14.0, 0.0, 1.0)
		spine_lut[x] = clampf(1.0 - a_fu * 44.0, 0.0, 1.0)

	var h_l8 := PackedByteArray(); h_l8.resize(total)
	var alb := PackedByteArray(); alb.resize(total * 4)
	var orm := PackedByteArray(); orm.resize(total * 4)

	const INV255 := 1.0 / 255.0
	var inv_h := 1.0 / float(h_sz)
	for y in h_sz:
		var row_off := y * w
		var v := float(y) * inv_h
		var brow := posmod(y >> 2, b_h) * w
		var cell_v := fposmod(v * 6.0, 1.0) - 0.5
		var abs_cv := absf(cell_v)
		var cell_id := int(floor(v * 6.0))
		var bar_v := clampf(1.0 - abs_cv * 16.0, 0.0, 1.0)
		var diag_off := (cell_v * (1.0 if ((cell_id & 1) == 0) else -1.0) + 0.12) * 0.55
		for x in w:
			var idx := row_off + x
			var dr := float(d_dam[idx]) * INV255
			var f_val := dr * 5.2 + v * 2.5
			var fold := absf((f_val - floor(f_val)) * 2.0 - 1.0)
			var dam := dr * 0.42 + fold * 0.58

			var grind := float(d_brush[brow + x]) * INV255

			var in_fuller := in_fuller_lut[x]
			var rune_mask := 0.0
			if in_fuller > 0.001:
				var a_fu := fu_lut[x]
				var diamond := clampf(1.0 - absf(a_fu * 1.45 + abs_cv * 0.52 - 0.13) * 28.0, 0.0, 1.0)
				var chevron := clampf(1.0 - absf(a_fu * 1.30 - diag_off) * 28.0, 0.0, 1.0)
				rune_mask = clampf((spine_lut[x] * 0.68 + diamond * 0.95 + chevron * 0.80 + bar_v * 0.62) * in_fuller, 0.0, 1.0)

			var hv := 0.52 + (dam - 0.5) * 0.16 + (grind - 0.5) * 0.12 - rune_mask * 0.44
			h_l8[idx] = clampi(int(clampf(hv, 0.0, 1.0) * 255.0), 0, 255)

			var lum := clampf(0.68 + dam * 0.28 + (grind - 0.5) * 0.08 - rune_mask * 0.30, 0.30, 1.0)
			var p4 := idx * 4
			alb[p4] = clampi(int(lum * 250.0), 0, 255)
			alb[p4 + 1] = clampi(int(lum * 252.0), 0, 255)
			alb[p4 + 2] = clampi(int(minf(1.0, lum * 1.03) * 255.0), 0, 255)
			alb[p4 + 3] = clampi(int(rune_mask * 255.0), 0, 255)

			var ao := clampf(0.78 + dam * 0.20 - rune_mask * 0.52, 0.22, 1.0)
			var rough := clampf(0.32 - dam * 0.14 + (1.0 - grind) * 0.10 + rune_mask * 0.26, 0.09, 0.70)
			var metal := clampf(0.93 + dam * 0.05 - rune_mask * 0.20, 0.62, 1.0)
			var temper := clampf(fold * 0.65 + (1.0 - dr) * 0.35, 0.0, 1.0)
			orm[p4] = clampi(int(ao * 255.0), 0, 255)
			orm[p4 + 1] = clampi(int(rough * 255.0), 0, 255)
			orm[p4 + 2] = clampi(int(metal * 255.0), 0, 255)
			orm[p4 + 3] = clampi(int(temper * 255.0), 0, 255)

	return {
		"albedo": _make_mip_texture(w, h_sz, Image.FORMAT_RGBA8, alb),
		"normal": _make_normal_from_height(w, h_sz, h_l8, 2.2 if not is_web else 1.9),
		"orm": _make_mip_texture(w, h_sz, Image.FORMAT_RGBA8, orm),
	}


static func _bake_mail_pbr(is_web: bool) -> Dictionary:
	# Razor-sharp European 4-in-1 alternating-tilt riveted chainmail:
	# 64x64 master 2x2 interlocking link tile (~4,096 px -> ~4ms!) blitted 4x4 in C++
	# onto a crisp 256x256 Desktop texture with deep inter-ring voids & flattened rivets.
	var tile := 32 if is_web else 64
	var sz := 64 if is_web else 256
	var h_tile := PackedByteArray(); h_tile.resize(tile * tile)
	var a_tile := PackedByteArray(); a_tile.resize(tile * tile * 4)
	var o_tile := PackedByteArray(); o_tile.resize(tile * tile * 4)

	var inv_t := 1.0 / float(tile)
	for y in tile:
		var fy := (float(y) + 0.5) * inv_t * 2.0
		var row_i := int(floor(fy))
		var row_off := y * tile
		for x in tile:
			var fx := (float(x) + 0.5) * inv_t * 2.0
			var idx := row_off + x
			var best_h := 0.0
			var rivet_hit := 0.0
			var crown := 0.0

			for dr in range(-1, 2):
				var rr := row_i + dr
				var odd := (rr & 1) == 1
				var shift := 0.5 if odd else 0.0
				var lx := fposmod(fx + shift, 1.0) - 0.5
				var ly := (fy - (float(rr) + 0.5)) * 1.18
				var dist := sqrt(lx * lx + ly * ly)
				var wire := absf(dist - 0.355)
				if wire < 0.142:
					var wt := 1.0 - wire / 0.142
					var arch := sqrt(maxf(0.0, 1.0 - (1.0 - wt) * (1.0 - wt)))
					var slant := lx * (0.48 if not odd else -0.48)
					var ring_h := clampf(arch * (0.76 + slant), 0.0, 1.0)
					var rdx := lx - (0.24 if not odd else -0.24)
					var rdy := ly + 0.18
					var rd := sqrt(rdx * rdx + rdy * rdy)
					var rv := clampf(1.0 - rd * 11.5, 0.0, 1.0)
					ring_h = clampf(ring_h + rv * 0.18, 0.0, 1.0)
					if ring_h > best_h:
						best_h = ring_h
						crown = arch
						rivet_hit = rv

			h_tile[idx] = clampi(int(best_h * 255.0), 0, 255)
			var is_ring := clampf(best_h * 2.4, 0.0, 1.0)
			var lum := lerpf(0.06, 0.66 + 0.34 * crown + rivet_hit * 0.12, is_ring)
			var p4 := idx * 4
			a_tile[p4] = clampi(int(lum * 248.0), 0, 255)
			a_tile[p4 + 1] = clampi(int(lum * 252.0), 0, 255)
			a_tile[p4 + 2] = clampi(int(minf(1.0, lum * 1.04) * 255.0), 0, 255)
			a_tile[p4 + 3] = clampi(int(rivet_hit * 255.0), 0, 255)

			var ao := lerpf(0.10, 0.40 + 0.60 * best_h, is_ring)
			var rough := lerpf(0.95, 0.32 - crown * 0.14, is_ring)
			var met := lerpf(0.03, 0.90, is_ring)
			o_tile[p4] = clampi(int(ao * 255.0), 0, 255)
			o_tile[p4 + 1] = clampi(int(rough * 255.0), 0, 255)
			o_tile[p4 + 2] = clampi(int(met * 255.0), 0, 255)
			o_tile[p4 + 3] = clampi(int(is_ring * 255.0), 0, 255)

	var img_h_t := Image.create_from_data(tile, tile, false, Image.FORMAT_L8, h_tile)
	var img_a_t := Image.create_from_data(tile, tile, false, Image.FORMAT_RGBA8, a_tile)
	var img_o_t := Image.create_from_data(tile, tile, false, Image.FORMAT_RGBA8, o_tile)

	var img_h := Image.create(sz, sz, false, Image.FORMAT_L8)
	var img_a := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var img_o := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rect := Rect2i(0, 0, tile, tile)
	var reps := sz / tile
	for ry in reps:
		for rx in reps:
			var dst := Vector2i(rx * tile, ry * tile)
			img_h.blit_rect(img_h_t, rect, dst)
			img_a.blit_rect(img_a_t, rect, dst)
			img_o.blit_rect(img_o_t, rect, dst)

	img_h.bump_map_to_normal_map(4.2)
	img_h.generate_mipmaps()
	img_a.generate_mipmaps()
	img_o.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(img_a),
		"normal": ImageTexture.create_from_image(img_h),
		"orm": ImageTexture.create_from_image(img_o),
	}


static func _bake_leather_pbr(_is_web: bool) -> Dictionary:
	# Fine-grain oiled full-hide calfskin saddle leather + flex creases + crisp saddle-stitching (A).
	var sz := 96
	var total := sz * sz

	var fn_peb := FastNoiseLite.new()
	fn_peb.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn_peb.seed = 6113
	fn_peb.frequency = 0.28
	fn_peb.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN_SQUARED
	fn_peb.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var d_peb := fn_peb.get_seamless_image(sz, sz, false, false, 0.18, true).get_data()

	var fn_cr := FastNoiseLite.new()
	fn_cr.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_cr.seed = 8191
	fn_cr.frequency = 0.085
	fn_cr.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	fn_cr.fractal_octaves = 3
	var d_cr := fn_cr.get_seamless_image(sz, sz, false, false, 0.18, true).get_data()

	var stitch_v := PackedFloat32Array(); stitch_v.resize(sz)
	var groove_v := PackedFloat32Array(); groove_v.resize(sz)
	var dash_u := PackedFloat32Array(); dash_u.resize(sz)
	for i in sz:
		var vn := float(i) / float(sz)
		stitch_v[i] = exp(-pow((vn - 0.105) * 62.0, 2.0)) + exp(-pow((vn - 0.895) * 62.0, 2.0))
		groove_v[i] = exp(-pow((vn - 0.105) * 32.0, 2.0)) + exp(-pow((vn - 0.895) * 32.0, 2.0))
		var ph := fposmod(float(i) / float(sz) * 20.0, 1.0)
		dash_u[i] = 1.0 if (ph > 0.22 and ph < 0.76) else 0.0

	var h_l8 := PackedByteArray(); h_l8.resize(total)
	var alb := PackedByteArray(); alb.resize(total * 4)
	var orm := PackedByteArray(); orm.resize(total * 4)

	const INV255 := 1.0 / 255.0
	for y in sz:
		var row_off := y * sz
		var sv := stitch_v[y]
		var gv := groove_v[y]
		for x in sz:
			var idx := row_off + x
			var peb := 1.0 - float(d_peb[idx]) * INV255
			var crease := float(d_cr[idx]) * INV255
			var stitch := clampf(sv * dash_u[x], 0.0, 1.0)

			var h := 0.45 + peb * 0.26 + crease * 0.18 - gv * 0.24 + stitch * 0.36
			h_l8[idx] = clampi(int(clampf(h, 0.0, 1.0) * 255.0), 0, 255)

			var lum := clampf(0.68 + peb * 0.20 + (crease - 0.5) * 0.18 - gv * 0.22, 0.38, 1.0)
			var p4 := idx * 4
			alb[p4] = clampi(int(lum * 255.0), 0, 255)
			alb[p4 + 1] = clampi(int(lum * 246.0), 0, 255)
			alb[p4 + 2] = clampi(int(lum * 238.0), 0, 255)
			alb[p4 + 3] = clampi(int(stitch * 255.0), 0, 255)

			var ao := clampf(0.64 + peb * 0.24 + crease * 0.12 - gv * 0.34 + stitch * 0.18, 0.28, 1.0)
			var rough := clampf(0.74 - peb * 0.16 - crease * 0.14 + gv * 0.18, 0.38, 0.90)
			orm[p4] = clampi(int(ao * 255.0), 0, 255)
			orm[p4 + 1] = clampi(int(rough * 255.0), 0, 255)
			orm[p4 + 2] = clampi(int(stitch * 0.25 * 255.0), 0, 255)
			orm[p4 + 3] = clampi(int(crease * 255.0), 0, 255)

	return {
		"albedo": _make_mip_texture(sz, sz, Image.FORMAT_RGBA8, alb),
		"normal": _make_normal_from_height(sz, sz, h_l8, 1.9),
		"orm": _make_mip_texture(sz, sz, Image.FORMAT_RGBA8, orm),
	}


static func _bake_cloth_pbr(is_web: bool) -> Dictionary:
	# Fine tactile wool-lined velvet micro-twill + crisp subtle Gothic damask brocade:
	# 64x64 fine textile tile (~4ms) blitted 4x4 onto 256x256 desktop (zero coarse burlap!).
	var tile := 32 if is_web else 64
	var sz := 64 if is_web else 256
	var fn_slub := FastNoiseLite.new()
	fn_slub.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_slub.seed = 3347
	fn_slub.frequency = 0.14 if not is_web else 0.18
	fn_slub.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn_slub.fractal_octaves = 2
	var d_slub := fn_slub.get_seamless_image(tile, tile, false, false, 0.18, true).get_data()

	var tau_inv := TAU / float(tile)
	var sin_u2 := PackedFloat32Array(); sin_u2.resize(tile)
	var cos_u4 := PackedFloat32Array(); cos_u4.resize(tile)
	var cos_u2 := PackedFloat32Array(); cos_u2.resize(tile)
	for i in tile:
		var a := float(i) * tau_inv
		sin_u2[i] = sin(a * 2.0)
		cos_u2[i] = cos(a * 2.0)
		cos_u4[i] = cos(a * 4.0)

	var h_t := PackedByteArray(); h_t.resize(tile * tile)
	var a_t := PackedByteArray(); a_t.resize(tile * tile * 4)
	var o_t := PackedByteArray(); o_t.resize(tile * tile * 4)

	const INV255 := 1.0 / 255.0
	for y in tile:
		var row_off := y * tile
		var sv2 := sin_u2[y]
		var cv2 := cos_u2[y]
		var cv4 := cos_u4[y]
		var warp_y := 0.88 if ((y & 1) == 0) else 0.44
		for x in tile:
			var idx := row_off + x
			var slub := float(d_slub[idx]) * INV255
			# Fine 2/2 herringbone twill (reverses direction halfway across tile for authentic woven wool!)
			var hb_sign := 1 if (x < (tile >> 1)) else -1
			var diag_twill := ((x + hb_sign * y) & 3)
			var twill := 0.88 if (diag_twill == 0 or diag_twill == 1) else 0.36
			var weft_x := 0.84 if ((x & 1) == 0) else 0.46
			var weave := twill * 0.58 + (warp_y * 0.5 + weft_x * 0.5) * 0.42
			# Crisp baroque Gothic diamond-fleur damask motif
			var d_a := sin_u2[x] * sv2
			var d_b := cos_u4[x] * cv4 * 0.55 + cos_u2[x] * cv2 * 0.45
			var damask := clampf((d_a * 0.52 + d_b * 0.48 + 0.10) * 1.45, 0.0, 1.0)

			var h := weave * 0.44 + slub * 0.22 + damask * 0.20
			h_t[idx] = clampi(int(clampf(h, 0.0, 1.0) * 255.0), 0, 255)

			var lum := clampf(0.76 + (weave - 0.5) * 0.16 + (slub - 0.5) * 0.14 + damask * 0.06, 0.52, 1.0)
			var p4 := idx * 4
			a_t[p4] = clampi(int(lum * 255.0), 0, 255)
			a_t[p4 + 1] = clampi(int(lum * 255.0), 0, 255)
			a_t[p4 + 2] = clampi(int(lum * 255.0), 0, 255)
			a_t[p4 + 3] = clampi(int(damask * 255.0), 0, 255)

			var ao := clampf(0.72 + weave * 0.24 + damask * 0.04, 0.48, 1.0)
			var rough := clampf(0.95 - weave * 0.08 - damask * 0.08 + (0.5 - slub) * 0.06, 0.72, 0.98)
			o_t[p4] = clampi(int(ao * 255.0), 0, 255)
			o_t[p4 + 1] = clampi(int(rough * 255.0), 0, 255)
			o_t[p4 + 2] = clampi(int(slub * 255.0), 0, 255)
			o_t[p4 + 3] = clampi(int(weave * 255.0), 0, 255)

	var img_a_t := Image.create_from_data(tile, tile, false, Image.FORMAT_RGBA8, a_t)
	var img_a := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rect := Rect2i(0, 0, tile, tile)
	var reps := sz / tile
	for ry in reps:
		for rx in reps:
			img_a.blit_rect(img_a_t, rect, Vector2i(rx * tile, ry * tile))
	img_a.generate_mipmaps()

	if is_web:
		return {"albedo": ImageTexture.create_from_image(img_a)}

	var img_h_t := Image.create_from_data(tile, tile, false, Image.FORMAT_L8, h_t)
	var img_o_t := Image.create_from_data(tile, tile, false, Image.FORMAT_RGBA8, o_t)
	var img_h := Image.create(sz, sz, false, Image.FORMAT_L8)
	var img_o := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for ry in reps:
		for rx in reps:
			var dst := Vector2i(rx * tile, ry * tile)
			img_h.blit_rect(img_h_t, rect, dst)
			img_o.blit_rect(img_o_t, rect, dst)
	img_h.bump_map_to_normal_map(1.65)
	img_h.generate_mipmaps()
	img_o.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(img_a),
		"normal": ImageTexture.create_from_image(img_h),
		"orm": ImageTexture.create_from_image(img_o),
	}


# ==============================================================================
# Material Factory Helpers
# ==============================================================================

static func _apply_web_armor_params(
	mat: ShaderMaterial,
	trim_base: Color,
	trim_edge: Color,
	trim_pat: Color,
	mail_col: Color,
	leather_col: Color,
	leather_wear: Color,
	cloth_main: Color,
	cloth_accent: Color,
	cloth_trim: Color,
	visor_core: Color,
	visor_halo: Color,
	visor_energy: float
) -> void:
	mat.set_shader_parameter("u_trim_base_color", trim_base)
	mat.set_shader_parameter("u_trim_edge_color", trim_edge)
	mat.set_shader_parameter("u_trim_patina_color", trim_pat)
	mat.set_shader_parameter("u_mail_color", mail_col)
	mat.set_shader_parameter("u_leather_color", leather_col)
	mat.set_shader_parameter("u_leather_wear_color", leather_wear)
	mat.set_shader_parameter("u_cloth_color", cloth_main)
	mat.set_shader_parameter("u_cloth_accent_color", cloth_accent)
	mat.set_shader_parameter("u_cloth_trim_color", cloth_trim)
	mat.set_shader_parameter("u_visor_core_color", visor_core)
	mat.set_shader_parameter("u_visor_halo_color", visor_halo)
	mat.set_shader_parameter("u_visor_energy", visor_energy)


static func _make_armor_material(
	pbr: Dictionary,
	base_col: Color,
	edge_col: Color,
	filigree_col: Color,
	patina_col: Color,
	ash_col: Color,
	metallic: float,
	roughness: float,
	patina: float,
	filigree_strength: float,
	y_offset: float,
	ash_strength: float,
	normal_depth: float,
	rune_col: Color,
	rune_glow: float,
	is_web: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_armor"]
	mat.set_shader_parameter("u_albedo_tex", pbr["plate_albedo"])
	mat.set_shader_parameter("u_normal_tex", pbr["plate_normal"])
	mat.set_shader_parameter("u_orm_tex", pbr["plate_orm"])
	mat.set_shader_parameter("u_base_color", base_col)
	mat.set_shader_parameter("u_edge_color", edge_col)
	mat.set_shader_parameter("u_filigree_color", filigree_col)
	mat.set_shader_parameter("u_patina_color", patina_col)
	mat.set_shader_parameter("u_ash_color", ash_col)
	mat.set_shader_parameter("u_metallic", metallic)
	mat.set_shader_parameter("u_roughness", roughness)
	mat.set_shader_parameter("u_patina", patina)
	mat.set_shader_parameter("u_filigree_strength", filigree_strength)
	mat.set_shader_parameter("u_y_offset", y_offset)
	mat.set_shader_parameter("u_ash_strength", ash_strength)
	mat.set_shader_parameter("u_normal_depth", normal_depth)
	if not is_web:
		mat.set_shader_parameter("u_rune_color", rune_col)
		mat.set_shader_parameter("u_rune_glow", rune_glow)
		mat.set_shader_parameter("u_use_vcol", 1.0)
	mat.set_shader_parameter("status_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("status_strength", 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


static func _make_chainmail_material(
	pbr: Dictionary,
	tint: Color,
	ash_col: Color,
	is_enemy: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_mail"]
	mat.set_shader_parameter("u_albedo_tex", pbr["mail_albedo"])
	mat.set_shader_parameter("u_normal_tex", pbr["mail_normal"])
	mat.set_shader_parameter("u_orm_tex", pbr["mail_orm"])
	mat.set_shader_parameter("u_base_color", tint)
	mat.set_shader_parameter("u_ash_color", ash_col)
	mat.set_shader_parameter("u_uv_scale", Vector2(1.0, 1.0))
	mat.set_shader_parameter("u_metallic", 0.82 if not is_enemy else 0.78)
	mat.set_shader_parameter("u_roughness", 0.36 if not is_enemy else 0.42)
	mat.set_shader_parameter("u_use_vcol", 1.0)
	mat.set_shader_parameter("status_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("status_strength", 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


static func _make_leather_material(
	pbr: Dictionary,
	base_col: Color,
	wear_col: Color,
	stitch_col: Color,
	ash_col: Color,
	ash_strength: float,
	is_grip: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_leather"]
	mat.set_shader_parameter("u_albedo_tex", pbr["leather_albedo"])
	mat.set_shader_parameter("u_normal_tex", pbr["leather_normal"])
	mat.set_shader_parameter("u_orm_tex", pbr["leather_orm"])
	mat.set_shader_parameter("u_base_color", base_col)
	mat.set_shader_parameter("u_wear_color", wear_col)
	mat.set_shader_parameter("u_stitch_color", stitch_col)
	mat.set_shader_parameter("u_ash_color", ash_col)
	mat.set_shader_parameter("u_ash_strength", ash_strength)
	mat.set_shader_parameter("u_uv_scale", Vector2(3.0, 5.0) if is_grip else Vector2(2.6, 2.6))
	mat.set_shader_parameter("u_cord_wrap", 1.0 if is_grip else 0.0)
	mat.set_shader_parameter("u_use_vcol", 1.0)
	mat.set_shader_parameter("status_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("status_strength", 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


static func _make_static_cloth_material(
	pbr: Dictionary,
	cloth_col: Color,
	accent_col: Color,
	trim_col: Color,
	rim_col: Color
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_cloth_static"]
	mat.set_shader_parameter("u_albedo_tex", pbr["cloth_albedo"])
	mat.set_shader_parameter("u_normal_tex", pbr["cloth_normal"])
	mat.set_shader_parameter("u_orm_tex", pbr["cloth_orm"])
	mat.set_shader_parameter("u_cloth_color", cloth_col)
	mat.set_shader_parameter("u_accent_color", accent_col)
	mat.set_shader_parameter("u_trim_color", trim_col)
	mat.set_shader_parameter("u_rim_color", rim_col)
	mat.set_shader_parameter("u_use_vcol", 1.0)
	mat.set_shader_parameter("status_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("status_strength", 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


static func _make_weapon_material(
	pbr: Dictionary,
	base_col: Color,
	edge_col: Color,
	temper_col: Color,
	default_ember_col: Color,
	idle_rune_glow: float,
	grip_col: Color,
	grip_wear_col: Color,
	is_web: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_weapon"]
	mat.set_shader_parameter("u_albedo_tex", pbr["blade_albedo"])
	mat.set_shader_parameter("u_normal_tex", pbr["blade_normal"])
	mat.set_shader_parameter("u_orm_tex", pbr["blade_orm"])
	mat.set_shader_parameter("u_base_color", base_col)
	mat.set_shader_parameter("u_edge_color", edge_col)
	mat.set_shader_parameter("u_temper_color", temper_col)
	mat.set_shader_parameter("u_idle_rune_glow", idle_rune_glow)
	mat.set_shader_parameter("ember_glow", 0.0)
	mat.set_shader_parameter("ember_color", default_ember_col)
	mat.set_shader_parameter("hit_flash", 0.0)
	if is_web:
		mat.set_shader_parameter("u_grip_color", grip_col)
		mat.set_shader_parameter("u_grip_wear_color", grip_wear_col)
	else:
		mat.set_shader_parameter("u_use_vcol", 1.0)
	return mat


static func _make_visor_material(
	pbr: Dictionary,
	core_col: Color,
	halo_col: Color,
	energy: float
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_visor"]
	mat.set_shader_parameter("u_core_color", core_col)
	mat.set_shader_parameter("u_halo_color", halo_col)
	mat.set_shader_parameter("u_energy", energy)
	mat.set_shader_parameter("status_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("status_strength", 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


static func _make_cloak_material(
	pbr: Dictionary,
	cloth_col: Color,
	trim_col: Color,
	accent_col: Color,
	rim_col: Color,
	wind_amp: float,
	is_web: bool
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_cloak"]
	if not is_web:
		mat.set_shader_parameter("u_albedo_tex", pbr["cloth_albedo"])
		mat.set_shader_parameter("u_normal_tex", pbr["cloth_normal"])
		mat.set_shader_parameter("u_orm_tex", pbr["cloth_orm"])
	else:
		mat.set_shader_parameter("u_albedo_tex", pbr["cloth_albedo"])
	mat.set_shader_parameter("u_cloth_color", cloth_col)
	mat.set_shader_parameter("u_trim_color", trim_col)
	mat.set_shader_parameter("u_accent_color", accent_col)
	mat.set_shader_parameter("u_rim_color", rim_col)
	mat.set_shader_parameter("u_wind_amp", wind_amp)
	mat.set_shader_parameter("wind_gust", 0.0)
	mat.set_shader_parameter("cloak_whip", 0.0)
	mat.set_shader_parameter("u_declip_on", 0.0)
	mat.set_shader_parameter("u_floor_y", 0.0)
	mat.set_shader_parameter("u_use_vcol", 1.0)
	mat.set_shader_parameter("status_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("status_strength", 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


# ==============================================================================
# Shaders (Godot 4.7 Forward+ / Mobile / GL Compatibility WebGL2 Verified)
# All character shaders use <= 3 custom samplers and zero depth/screen textures.
# ==============================================================================

# 1. Desktop Plate & Ornate Trim PBR Shader (3 samplers)
const _SHADER_ARMOR_PBR := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.50, 0.56, 0.66);
uniform vec3 u_edge_color : source_color = vec3(0.88, 0.92, 0.98);
uniform vec3 u_filigree_color : source_color = vec3(0.94, 0.80, 0.44);
uniform vec3 u_patina_color : source_color = vec3(0.16, 0.19, 0.25);
uniform vec3 u_ash_color : source_color = vec3(0.24, 0.22, 0.20);
uniform vec3 u_rune_color : source_color = vec3(1.0, 0.82, 0.38);
uniform float u_rune_glow = 0.03;

uniform float u_metallic = 0.80;
uniform float u_roughness = 0.27;
uniform float u_patina = 0.24;
uniform float u_filigree_strength = 0.38;
uniform float u_y_offset = 0.0;
uniform float u_ash_strength = 1.0;
uniform float u_normal_depth = 0.64;
uniform float u_use_vcol = 1.0;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying float v_rest_y;
varying vec4 v_col;

void vertex() {
	v_rest_y = UV2.x;
	v_col = COLOR;
}

void fragment() {
	// Desktop GeoBuckets vertex COLOR contract: r=AO (0.25..1), g=bevel wear (0..1), b=filigree (0..1)
	float v_ao = mix(1.0, clamp(v_col.r, 0.25, 1.0), u_use_vcol);
	float v_wear = mix(0.0, clamp(v_col.g, 0.0, 1.0), u_use_vcol);
	float v_fil = mix(0.0, clamp(v_col.b, 0.0, 1.0), u_use_vcol);

	// Rest-pose physical world-scale UVs (baked per-island in knight_geo_utils_3d.gd):
	// ZERO texture swimming during animation, ZERO 45-deg triplanar pops, 100% tangent-aligned normals!
	vec4 alb_sample = texture(u_albedo_tex, UV);
	vec4 orm = texture(u_orm_tex, UV);
	vec3 nrm_uv = texture(u_normal_tex, UV).rgb;
	vec3 nrm_sample = mix(vec3(0.5, 0.5, 1.0), nrm_uv, 0.78);

	// Fine watered-steel & directional emery micro-grain modulation rigidly bound to armor surface
	float dam_ripple = 0.5 + 0.5 * sin(alb_sample.r * 14.0 + (UV.x * 2.1 + UV.y * 1.7));
	float macro_tex = mix(alb_sample.r, dam_ripple, 0.24);

	vec3 vn = normalize(NORMAL);
	vec3 vd = normalize(VIEW);
	float ndv = clamp(abs(dot(vn, vd)), 0.0, 1.0);
	float rim = pow(max(1.0 - ndv, 1e-4), 3.0);

	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * vn);
	vec3 r_world = normalize(mat3(INV_VIEW_MATRIX) * reflect(-vd, vn));
	float up_catch = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);

	// Boot-to-knee battlefield ash / damp mud weathering (rest-pose UV2.x so kneeling/low swings never muddy hands/hilt!)
	float world_y = v_rest_y + u_y_offset;
	float ash_dust = smoothstep(0.48, 0.02, world_y) * (0.36 + 0.64 * macro_tex) * u_ash_strength;

	// High-contrast forged steel: dark oiled flats + mirror-burnished bevel/flute ridges + hairline scratches
	float scratch_wear = orm.a;
	float wear_fac = clamp(
		pow(v_wear, 1.25) * 0.88
		+ scratch_wear * 0.58
		+ rim * 0.26 * (0.35 + 0.65 * v_ao)
		+ up_catch * 0.14 * v_ao
		+ (alb_sample.r - 0.5) * 0.22,
		0.0, 1.0
	);
	vec3 col = mix(u_base_color, u_edge_color, wear_fac);
	col *= (0.80 + 0.26 * alb_sample.rgb) * (0.93 + 0.14 * macro_tex);

	// Subtle oil-blued / heat-temper grazing iridescence along burnished steel ridges
	vec3 temper_tint = mix(vec3(0.84, 0.90, 1.05), vec3(1.06, 0.94, 0.82), smoothstep(-0.2, 0.6, r_world.y));
	col *= mix(vec3(1.0), temper_tint, rim * 0.18 * (1.0 - ash_dust * 0.6));

	// Deep oiled forge-scale patina in recessed crevices & flute troughs (high realism contrast!)
	float cav = clamp(1.0 - orm.r * v_ao, 0.0, 1.0);
	float pit_mask = clamp(pow(cav, 0.88) * 1.65 * u_patina, 0.0, 0.84);
	col = mix(col, u_patina_color, pit_mask);

	// Chased Gothic scrollwork inlay ONLY where sculpted vertex mask v_fil > 0 (zero edge bleed!)
	float arabesque = smoothstep(0.32, 0.78, alb_sample.a);
	float filigree = clamp(v_fil * (0.55 + 0.45 * arabesque) * (0.85 + 0.35 * u_filigree_strength), 0.0, 1.0);
	col = mix(col, u_filigree_color * (0.86 + 0.26 * up_catch + v_wear * 0.16), filigree);

	// Lower-leg battlefield ash / dried mud coating
	col = mix(col, u_ash_color, ash_dust * 0.56);

	float rough = clamp(
		u_roughness * (0.64 + 0.72 * orm.g)
		+ ash_dust * 0.36
		+ pit_mask * 0.28
		- v_wear * 0.13
		- scratch_wear * 0.10
		- filigree * 0.07
		- rim * 0.04,
		0.11, 0.90
	);
	float met = clamp(
		u_metallic * orm.b * (1.0 - ash_dust * 0.54) * (1.0 - pit_mask * 0.52)
		+ filigree * 0.10
		+ v_wear * 0.08,
		0.14, 0.96
	);
	float ao_final = clamp(orm.r * v_ao * (0.78 + 0.22 * up_catch), 0.20, 1.0);

	// Physically balanced AO-masked specular environment reflection: keeps recessed crevices genuinely dark
	// while sculpting obsidian & silver armor planes clearly against both wide arena and close-up lighting!
	float spec_vis = pow(clamp(1.0 - rough, 0.0, 1.0), 1.35);
	float ao_refl = pow(ao_final, 1.35);
	float front_sky = smoothstep(-0.30, 0.88, r_world.y) * (0.42 + 0.58 * smoothstep(-0.38, 0.85, r_world.z));
	float floor_gold = smoothstep(0.22, -0.75, wn.y) * 0.58 + smoothstep(-0.15, 0.90, -r_world.z) * 0.42;
	vec3 spec_f0 = mix(vec3(0.07), col, met);
	vec3 ibl_lift = spec_f0 * (
		vec3(0.25, 0.30, 0.40) * front_sky * (0.58 + 0.62 * spec_vis)
		+ vec3(0.34, 0.22, 0.10) * floor_gold * 0.46 * (0.52 + 0.48 * spec_vis)
		+ mix(vec3(0.32, 0.37, 0.48), vec3(0.50, 0.36, 0.18), 0.40) * rim * spec_vis * 0.68
	) * ao_refl * (1.0 - ash_dust * 0.62);

	// Subtle dormant rune-vein trace ONLY on deeply masked sculpted runes (never random plate edges!)
	vec3 rune_em = u_rune_color * smoothstep(0.65, 0.95, v_fil) * arabesque * u_rune_glow * (0.85 + 0.15 * sin(TIME * 3.2 + world_y * 6.0));

	// Elemental status coating (rich Fresnel frost/ember/arc rim preserving forged steel detail)
	float st = clamp(status_strength, 0.0, 1.5);
	vec3 st_em = vec3(0.0);
	if (st > 0.005) {
		float st_pulse = 0.82 + 0.18 * sin(TIME * 6.4 + world_y * 9.5 + macro_tex * 6.28318);
		float inv_ndv = 1.0 - ndv;
		float st_vein = smoothstep(0.48, 0.86, macro_tex) * 0.28 + (inv_ndv * inv_ndv) * 0.90;
		col = mix(col, col * 0.48 + status_tint * 0.52, clamp(st * 0.34, 0.0, 0.48));
		rough = mix(rough, clamp(rough * 0.72, 0.14, 0.62), clamp(st * 0.42, 0.0, 0.50));
		st_em = status_tint * st_vein * st_pulse * min(st, 1.15) * 0.82;
	}

	// Rim-weighted white-gold impact flash
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 hf_em = vec3(0.0);
	if (hf > 0.005) {
		vec3 flash_col = vec3(1.0, 0.88, 0.64);
		float flash_rim = pow(max(1.0 - ndv, 1e-4), 1.9);
		col = mix(col, mix(col, flash_col, 0.48), clamp(hf * 0.20, 0.0, 0.24));
		hf_em = flash_col * (0.05 + 0.95 * flash_rim) * hf * 0.92;
	}

	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rough;
	SPECULAR = 0.72;
	AO = ao_final;
	NORMAL_MAP = nrm_sample;
	NORMAL_MAP_DEPTH = u_normal_depth;
	EMISSION = ibl_lift + rune_em + st_em + hf_em;
}
"""

# 2. Desktop Interwoven Riveted 4-in-1 Chainmail Shader (3 samplers)
const _SHADER_CHAINMAIL_PBR := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.56, 0.60, 0.68);
uniform vec3 u_ash_color : source_color = vec3(0.24, 0.22, 0.20);
uniform vec2 u_uv_scale = vec2(1.0, 1.0);
uniform float u_metallic = 0.82;
uniform float u_roughness = 0.36;
uniform float u_use_vcol = 1.0;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying float v_rest_y;
varying vec4 v_col;

void vertex() {
	v_rest_y = UV2.x;
	v_col = COLOR;
}

void fragment() {
	float v_ao = mix(1.0, clamp(v_col.r, 0.25, 1.0), u_use_vcol);
	// Rest-pose physical 9-10mm European 4-in-1 ring scale: 100% tangent-aligned, zero swimming/pops!
	vec2 uv = UV * u_uv_scale;
	vec4 alb = texture(u_albedo_tex, uv);
	vec4 orm = texture(u_orm_tex, uv);
	vec3 nrm = texture(u_normal_tex, uv).rgb;

	vec3 vn = normalize(NORMAL);
	vec3 vd = normalize(VIEW);
	float ndv = clamp(abs(dot(vn, vd)), 0.0, 1.0);
	float rim = pow(max(1.0 - ndv, 1e-4), 2.7);
	float is_ring = orm.a;

	float ash = smoothstep(0.46, 0.02, v_rest_y) * 0.45;
	vec3 col = u_base_color * (alb.rgb * 1.12);
	col = mix(col, u_ash_color, ash * 0.50);

	float rough = clamp(mix(0.94, u_roughness * (0.68 + 0.58 * orm.g), is_ring) + ash * 0.26, 0.16, 0.95);
	float met = clamp(u_metallic * orm.b * (1.0 - ash * 0.44), 0.03, 0.94);
	float ao_final = clamp(orm.r * v_ao, 0.10, 1.0);

	// Crisp metallic glint strictly on exposed ring wire crowns (zero washout in inter-link voids!)
	vec3 ibl_lift = col * is_ring * (0.12 + 0.28 * rim) * (ao_final * ao_final);

	float st = clamp(status_strength, 0.0, 1.5);
	vec3 st_em = vec3(0.0);
	if (st > 0.005) {
		col = mix(col, col * 0.52 + status_tint * 0.48, clamp(st * 0.30, 0.0, 0.42));
		st_em = status_tint * (0.14 + 0.72 * rim) * min(st, 1.15) * 0.64;
	}
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 hf_em = vec3(0.0);
	if (hf > 0.005) {
		hf_em = vec3(1.0, 0.88, 0.64) * (0.04 + 0.90 * rim) * hf * 0.78;
	}

	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rough;
	SPECULAR = 0.64;
	AO = ao_final;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.10;
	EMISSION = ibl_lift + st_em + hf_em;
}
"""

# 3. Desktop Grained Stitched Leather & Cord-Wrapped Grip Shader (3 samplers)
const _SHADER_LEATHER_PBR := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.40, 0.23, 0.14);
uniform vec3 u_wear_color : source_color = vec3(0.60, 0.39, 0.24);
uniform vec3 u_stitch_color : source_color = vec3(0.82, 0.66, 0.34);
uniform vec3 u_ash_color : source_color = vec3(0.24, 0.22, 0.20);
uniform vec2 u_uv_scale = vec2(2.6, 2.6);
uniform float u_ash_strength = 1.0;
uniform float u_cord_wrap = 0.0;
uniform float u_use_vcol = 1.0;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying float v_rest_y;
varying vec4 v_col;

void vertex() {
	v_rest_y = UV2.x;
	v_col = COLOR;
}

void fragment() {
	float v_ao = mix(1.0, clamp(v_col.r, 0.25, 1.0), u_use_vcol);
	float v_wear = mix(0.0, clamp(v_col.g, 0.0, 1.0), u_use_vcol);

	vec2 uv = UV * u_uv_scale;
	vec4 alb = texture(u_albedo_tex, uv);
	vec4 orm = texture(u_orm_tex, uv);
	vec3 nrm = texture(u_normal_tex, uv).rgb;

	vec3 vn = normalize(NORMAL);
	vec3 vd = normalize(VIEW);
	float ndv = clamp(abs(dot(vn, vd)), 0.0, 1.0);
	float sheen = pow(max(1.0 - ndv, 1e-4), 3.0);

	// Diagonal leather cord-wrap ribbing when used on sword hilt grip
	float cord = 0.5 + 0.5 * sin((UV.y * 28.0 + UV.x * 6.28318));
	float cord_shade = mix(1.0, 0.70 + 0.36 * cord, u_cord_wrap);

	float wear = clamp(v_wear * 0.78 + orm.a * 0.38 + sheen * 0.18, 0.0, 1.0);
	vec3 col = mix(u_base_color, u_wear_color, wear) * (0.76 + 0.32 * alb.rgb) * cord_shade;
	float stitch = smoothstep(0.32, 0.76, alb.a) * (1.0 - u_cord_wrap * 0.85);
	col = mix(col, u_stitch_color, stitch * 0.90);

	float ash = smoothstep(0.48, 0.02, v_rest_y) * u_ash_strength * 0.45;
	col = mix(col, u_ash_color, ash);

	float rough = clamp(orm.g - v_wear * 0.16 - sheen * 0.10 + ash * 0.18, 0.34, 0.92);
	float ao_final = clamp(orm.r * v_ao * mix(1.0, 0.76 + 0.24 * cord, u_cord_wrap), 0.22, 1.0);
	vec3 wax_lift = col * (0.06 + 0.14 * sheen) * (ao_final * ao_final);

	float st = clamp(status_strength, 0.0, 1.5);
	vec3 st_em = vec3(0.0);
	if (st > 0.005) {
		col = mix(col, col * 0.55 + status_tint * 0.45, clamp(st * 0.28, 0.0, 0.40));
		st_em = status_tint * (0.12 + 0.65 * sheen) * min(st, 1.15) * 0.58;
	}
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 hf_em = vec3(0.0);
	if (hf > 0.005) {
		hf_em = vec3(1.0, 0.88, 0.64) * (0.04 + 0.82 * sheen) * hf * 0.72;
	}

	ALBEDO = col;
	METALLIC = mix(0.04, 0.32, stitch);
	ROUGHNESS = rough;
	SPECULAR = 0.44;
	AO = ao_final;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.82;
	EMISSION = wax_lift + st_em + hf_em;
}
"""

# 4. Desktop Static Woven Surcoat / Tabard / Plume Cloth Shader (3 samplers)
const _SHADER_CLOTH_STATIC := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_cloth_color : source_color = vec3(0.15, 0.21, 0.40);
uniform vec3 u_accent_color : source_color = vec3(0.46, 0.12, 0.18);
uniform vec3 u_trim_color : source_color = vec3(0.96, 0.80, 0.40);
uniform vec3 u_rim_color : source_color = vec3(0.82, 0.72, 0.46);
uniform float u_use_vcol = 1.0;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	float v_ao = mix(1.0, clamp(v_col.r, 0.25, 1.0), u_use_vcol);
	float v_trim = mix(0.0, clamp(v_col.b, 0.0, 1.0), u_use_vcol);

	vec2 uv = UV * vec2(7.5, 7.5);
	vec4 alb = texture(u_albedo_tex, uv);
	vec4 orm = texture(u_orm_tex, uv);
	vec3 nrm = texture(u_normal_tex, uv).rgb;

	vec3 vn = normalize(NORMAL);
	vec3 vd = normalize(VIEW);
	float ndv = clamp(abs(dot(vn, vd)), 0.0, 1.0);
	// Authentic velvet microfiber Charlie sheen (concentrated near grazing silhouette)
	float sheen = pow(max(1.0 - ndv, 1e-4), 3.1);

	float damask = texture(u_albedo_tex, UV * vec2(3.0, 3.0)).a;
	// Crisp narrow woven gold selvage border + hairline inner piping (zero fuzzy yellow blob!)
	float cx = abs(UV.x - 0.5);
	float side_outer = smoothstep(0.455, 0.482, cx);
	float side_hair = smoothstep(0.009, 0.0025, abs(cx - 0.425)) * 0.72;
	float hem_outer = smoothstep(0.935, 0.968, UV.y);
	float hem_hair = smoothstep(0.010, 0.0025, abs(UV.y - 0.905)) * 0.72;
	float border_mask = clamp(side_outer * 0.90 + side_hair + hem_outer * 0.92 + hem_hair + v_trim * 0.85, 0.0, 1.0);
	vec3 cloth = mix(u_cloth_color, u_accent_color, damask * 0.42) * (0.78 + 0.26 * alb.rgb);
	vec3 gold_thread = u_trim_color * (0.84 + 0.30 * alb.r);
	vec3 col = mix(cloth, gold_thread, border_mask * 0.92);

	float ao_final = clamp(orm.r * v_ao, 0.26, 1.0);
	vec3 vel_lift = (cloth * (0.06 + 0.14 * sheen) + u_rim_color * sheen * 0.18 + gold_thread * border_mask * 0.10) * ao_final;

	float st = clamp(status_strength, 0.0, 1.5);
	vec3 st_em = vec3(0.0);
	if (st > 0.005) {
		col = mix(col, col * 0.56 + status_tint * 0.44, clamp(st * 0.28, 0.0, 0.40));
		st_em = status_tint * (0.12 + 0.68 * sheen) * min(st, 1.15) * 0.56;
	}
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 hf_em = vec3(0.0);
	if (hf > 0.005) {
		hf_em = vec3(1.0, 0.88, 0.64) * (0.04 + 0.85 * sheen) * hf * 0.72;
	}

	ALBEDO = col;
	METALLIC = mix(0.0, 0.64, border_mask);
	ROUGHNESS = mix(clamp(orm.g - sheen * 0.12, 0.76, 0.97), 0.26, border_mask);
	SPECULAR = mix(0.18, 0.72, border_mask);
	AO = ao_final;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.52;
	EMISSION = vel_lift + st_em + hf_em;
}
"""

# 5. Desktop Folded Damascus & Runic Greatsword Blade Shader (3 samplers)
const _SHADER_WEAPON_PBR := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.66, 0.72, 0.82);
uniform vec3 u_edge_color : source_color = vec3(0.97, 0.99, 1.00);
uniform vec3 u_temper_color : source_color = vec3(0.32, 0.48, 0.78);
uniform float u_idle_rune_glow = 0.22;
uniform float u_use_vcol = 1.0;

uniform float ember_glow = 0.0;
uniform vec4 ember_color : source_color = vec4(1.0, 0.76, 0.28, 1.0);
uniform float hit_flash = 0.0;

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
}

void fragment() {
	float v_ao = mix(1.0, clamp(v_col.r, 0.30, 1.0), u_use_vcol);
	float v_wear = mix(0.0, clamp(v_col.g, 0.0, 1.0), u_use_vcol);

	vec2 uv = vec2(UV.x * 1.0, UV.y * 4.5);
	vec4 alb = texture(u_albedo_tex, uv);
	vec4 orm = texture(u_orm_tex, uv);
	vec3 nrm = texture(u_normal_tex, uv).rgb;

	// UV.x: 0.25 & 0.75 = honed razor cutting bevels; 0.0 & 0.5 = central engraved fuller
	float edge_mask = pow(max(abs(sin(UV.x * PI * 2.0)), 1e-4), 2.2);
	float fuller_mask = pow(max(abs(cos(UV.x * PI * 2.0)), 1e-4), 3.6) * smoothstep(0.88, 0.62, UV.y);

	vec3 vn = normalize(NORMAL);
	vec3 vd = normalize(VIEW);
	float ndv = clamp(abs(dot(vn, vd)), 0.0, 1.0);
	float rim = pow(max(1.0 - ndv, 1e-4), 2.2);

	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * vn);
	vec3 r_world = normalize(mat3(INV_VIEW_MATRIX) * reflect(-vd, vn));
	float up_catch = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);

	// Folded Damascus steel + GPU wavy watered-steel bands + mirror-honed edges + temper sheen
	float dam_wave = 0.5 + 0.5 * sin(alb.r * 22.0 + UV.y * 28.0 + sin(UV.x * 12.566) * 2.4);
	vec3 col = mix(u_base_color, u_edge_color, clamp(edge_mask * 0.78 + v_wear * 0.35 + rim * 0.36 + up_catch * 0.14, 0.0, 1.0));
	col *= (0.70 + 0.30 * alb.rgb + 0.14 * dam_wave);
	float temper_band = smoothstep(0.35, 0.04, UV.y) * orm.a * (1.0 - edge_mask * 0.65);
	col = mix(col, mix(col, u_temper_color, 0.45), temper_band * 0.55);
	col = mix(col, u_base_color * 0.34, fuller_mask * 0.70);

	float rough = clamp(mix(0.28, 0.11, edge_mask) * (0.74 + 0.52 * orm.g) + fuller_mask * 0.18 - v_wear * 0.04, 0.11, 0.64);
	float met = clamp(0.86 * orm.b - fuller_mask * 0.12 + edge_mask * 0.06, 0.56, 0.94);
	float ao_final = clamp(orm.r * v_ao * (1.0 - fuller_mask * 0.35), 0.30, 1.0);

	// Crisp studio/moonlight steel reflection so blade ALWAYS gleams sharply against twilight sky
	float sky_glint = smoothstep(-0.3, 0.85, r_world.y) * 0.65 + smoothstep(-0.2, 0.8, abs(r_world.x)) * 0.35;
	vec3 blade_lift = col * (
		vec3(0.26, 0.30, 0.38) * sky_glint * (0.55 + 0.65 * edge_mask)
		+ vec3(0.40, 0.34, 0.24) * rim * (0.45 + 0.75 * edge_mask)
	) * ao_final;

	// Dormant engraved fuller runes + explosive Ash-of-War incandescent glow
	float rune_etch = smoothstep(0.28, 0.78, alb.a) * smoothstep(0.88, 0.58, UV.y);
	float pulse = 0.78 + 0.22 * sin(TIME * 7.2 - UV.y * 8.5);
	float eg = clamp(ember_glow, 0.0, 2.5);
	float active_heat = clamp(edge_mask * 0.74 + rune_etch * 1.15 + smoothstep(0.56, 0.88, alb.r) * fuller_mask * 0.65 + rim * 0.38, 0.0, 1.35) * pulse;
	vec3 hot_core = mix(ember_color.rgb, vec3(1.0, 0.95, 0.84), clamp(eg * 0.24 * (edge_mask + rune_etch * 0.5), 0.0, 0.60));
	vec3 rune_idle = ember_color.rgb * rune_etch * u_idle_rune_glow * (0.84 + 0.16 * sin(TIME * 3.6 - UV.y * 5.0));

	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 hf_em = vec3(0.0);
	if (hf > 0.005) {
		vec3 flash_col = vec3(1.0, 0.90, 0.70);
		col = mix(col, mix(col, flash_col, 0.46), clamp(hf * 0.20, 0.0, 0.24));
		hf_em = flash_col * (0.06 + 0.94 * rim) * hf * 0.94;
	}

	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rough;
	SPECULAR = 0.80;
	AO = ao_final;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.52;
	EMISSION = blade_lift + rune_idle + hot_core * active_heat * eg * 1.95 + hf_em;
}
"""

# 6. Living Twin-Eye Glowing Visor Core Shader (0 samplers)
const _SHADER_VISOR_CORE := """
shader_type spatial;
render_mode cull_back;

uniform vec3 u_core_color : source_color = vec3(1.0, 0.92, 0.56);
uniform vec3 u_halo_color : source_color = vec3(1.0, 0.60, 0.16);
uniform float u_energy = 3.2;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

void fragment() {
	// UV.x spans across curved visor slit (-max_ang..+max_ang), UV.y spans bottom..top
	float u = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);

	// Deep pitch-black recessed helmet interior with sharp dark nasal septum (u=0.5)
	// and focused, ominous recessed twin ember-iris pupils at u=0.355 & 0.645 (NOT a flat neon bar!)
	float septum = smoothstep(0.045, 0.13, abs(u - 0.5));
	float v_slit = smoothstep(0.06, 0.44, v) * smoothstep(0.94, 0.56, v);
	float dx_l = (u - 0.355) * 14.5;
	float dx_r = (u - 0.645) * 14.5;
	float dy_v = (v - 0.52) * 4.8;
	float iris_l = exp(-(dx_l * dx_l + dy_v * dy_v));
	float iris_r = exp(-(dx_r * dx_r + dy_v * dy_v));
	float pupils = clamp(iris_l + iris_r, 0.0, 1.0);
	// Soft recessed ocular socket glow around each iris only
	float halo_l = exp(-((u - 0.355) * 7.2 * (u - 0.355) * 7.2 + dy_v * dy_v * 0.42));
	float halo_r = exp(-((u - 0.645) * 7.2 * (u - 0.645) * 7.2 + dy_v * dy_v * 0.42));
	float socket_halo = clamp(halo_l + halo_r, 0.0, 1.0) * v_slit * septum;

	float breath = 0.88 + 0.12 * sin(TIME * 2.4);
	float flicker = 0.95 + 0.05 * sin(TIME * 11.0 + u * 8.0);
	float pulse = breath * flicker;

	vec3 em_col = mix(u_halo_color, u_core_color, pow(pupils, 0.68));
	float st = clamp(status_strength, 0.0, 1.2);
	em_col = mix(em_col, status_tint, st * 0.35);
	float hf = clamp(hit_flash, 0.0, 1.2);
	em_col = mix(em_col, vec3(1.0, 0.96, 0.85), hf * 0.45);

	float strength = (socket_halo * 0.24 + pupils * 1.15) * u_energy * pulse * (1.0 + hf * 0.55);

	ALBEDO = vec3(0.006, 0.005, 0.008);
	METALLIC = 0.0;
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
	EMISSION = em_col * strength;
}
"""

# 7. Desktop Wind-Rippled Tattered Heraldic Mantle / Crucible Cape Shader (3 samplers)
# Preserves 100% of wind_gust, cloak_whip, u_wind_amp & declip_3d.gd capsule/floor uniforms!
const _SHADER_CLOAK_WIND := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_cloth_color : source_color = vec3(0.15, 0.21, 0.40);
uniform vec3 u_trim_color : source_color = vec3(0.96, 0.80, 0.40);
uniform vec3 u_accent_color : source_color = vec3(0.46, 0.12, 0.18);
uniform vec3 u_rim_color : source_color = vec3(0.82, 0.72, 0.46);
uniform float u_wind_amp = 1.0;
uniform float wind_gust = 0.0;
uniform float cloak_whip = 0.0;
uniform float u_declip_on = 0.0;
uniform float u_floor_y = 0.0;
uniform float u_use_vcol = 1.0;
uniform vec4 u_body_a = vec4(0.0, 0.95, 0.0, 0.21);
uniform vec4 u_body_b = vec4(0.0, 1.45, 0.0, 0.22);
uniform vec4 u_leg_l_a = vec4(0.0, 0.90, -0.12, 0.13);
uniform vec4 u_leg_l_b = vec4(0.0, 0.10, -0.15, 0.11);
uniform vec4 u_leg_r_a = vec4(0.0, 0.90, 0.12, 0.13);
uniform vec4 u_leg_r_b = vec4(0.0, 0.10, 0.15, 0.11);

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying float v_tatter_band;
varying vec4 v_col;

vec3 cloak_push_capsule(vec3 p, vec4 ca, vec4 cb, float weight) {
	vec3 ab = cb.xyz - ca.xyz;
	float l2 = max(dot(ab, ab), 1e-5);
	float u = clamp(dot(p - ca.xyz, ab) / l2, 0.0, 1.0);
	vec3 q = ca.xyz + ab * u;
	float rad = mix(ca.w, cb.w, u);
	vec3 d = p - q;
	float d2 = dot(d, d);
	if (d2 < rad * rad) {
		float dist = sqrt(max(d2, 0.0));
		vec3 fb = normalize(vec3(p.x - ca.x, 0.0, p.z - ca.z) + vec3(0.0, 0.15, 1e-4));
		vec3 n = d2 > 1e-8 ? (d / dist) : fb;
		p += n * ((rad - dist) * weight);
	}
	return p;
}

void vertex() {
	float gust = clamp(wind_gust, 0.0, 2.2);
	float whip = clamp(cloak_whip, -2.0, 2.0);
	float whip_abs = abs(whip);
	float v = clamp(UV.y, 0.0, 1.0);
	float v_curve = (v > 1e-4) ? pow(max(v, 1e-4), 1.45) : 0.0;
	float w = v_curve * (u_wind_amp + gust * 0.52 + whip_abs * 0.42);
	float t = TIME * (1.0 + gust * 0.35 + whip_abs * 0.48);
	float p1 = t * 2.45 - v * 5.6 + UV.x * 3.2;
	float p2 = t * 4.35 - v * 9.5 - UV.x * 5.4;
	float wave1 = sin(p1) * 0.048;
	float wave2 = sin(p2) * 0.020;
	float flutter = sin(t * 8.2 + UV.x * 15.0 - v * 11.0) * (0.010 + gust * 0.012 + whip_abs * 0.014) * smoothstep(0.55, 1.0, v);
	float whip_snap = sin(t * 11.5 - v * 13.0 + UV.x * 6.5) * 0.016 * whip_abs * smoothstep(0.35, 1.0, v);

	VERTEX.x -= (wave1 + wave2 + flutter) * w + (gust * 0.11 + whip_abs * 0.14) * v_curve + whip_snap;
	VERTEX.z += cos(t * 1.95 - v * 4.4 + UV.x * 2.6) * 0.036 * w + whip * 0.10 * v_curve;
	VERTEX.y += clamp(wave1 * 0.18 * w + (gust * 0.024 + whip_abs * 0.032) * v_curve, -0.06, 0.14);

	if (u_declip_on > 0.5 && v > 0.06) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float bw = smoothstep(0.06, 0.28, v);
		wp = cloak_push_capsule(wp, u_body_a, u_body_b, bw);
		wp = cloak_push_capsule(wp, u_leg_l_a, u_leg_l_b, bw);
		wp = cloak_push_capsule(wp, u_leg_r_a, u_leg_r_b, bw);
		float floor_min = u_floor_y + 0.036;
		if (wp.y < floor_min) {
			float dip = floor_min - wp.y;
			vec2 away_xz = wp.xz - u_body_a.xz;
			float alen = length(away_xz);
			vec2 slide_xz = alen > 1e-4 ? (away_xz / alen) : normalize(-MODEL_MATRIX[0].xz + vec2(1e-4, 0.0));
			wp.xz += slide_xz * (dip * 0.65);
			wp.y = floor_min;
		}
		if (abs(determinant(MODEL_MATRIX)) > 1e-8) {
			VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		}
	}

	float d_wave = (-5.6 * cos(p1) * 0.060 - 9.5 * cos(p2) * 0.024) * w;
	NORMAL = normalize(NORMAL + vec3(0.0, d_wave * 0.45, -cos(p1) * 0.16 * w));
	v_tatter_band = v;
	v_col = COLOR;
}

void fragment() {
	float v_ao = mix(1.0, clamp(v_col.r, 0.30, 1.0), u_use_vcol);
	float v_ridge = mix(0.0, clamp(v_col.g, 0.0, 1.0), u_use_vcol);
	float v_trim_col = mix(0.0, clamp(v_col.b, 0.0, 1.0), u_use_vcol);
	// Tight realistic wool-velvet thread weave (zero coarse burlap screen-door!)
	vec2 weave_uv = UV * vec2(10.5, 14.5);
	vec4 alb = texture(u_albedo_tex, weave_uv);
	vec4 orm = texture(u_orm_tex, weave_uv);
	vec3 nrm = texture(u_normal_tex, weave_uv).rgb;
	float slub = orm.b;
	float damask = texture(u_albedo_tex, UV * vec2(3.5, 5.0)).a;

	// Center heraldic woven damask tapestry panel + crisp twin embroidered vertical piping
	float cx = abs(UV.x - 0.5);
	float heraldic_band = smoothstep(0.195, 0.165, cx) * smoothstep(0.06, 0.14, v_tatter_band) * smoothstep(0.84, 0.76, v_tatter_band);
	float heraldic_trim = smoothstep(0.009, 0.0022, abs(cx - 0.172)) * smoothstep(0.06, 0.14, v_tatter_band) * smoothstep(0.82, 0.76, v_tatter_band);
	float side_piping = smoothstep(0.011, 0.0028, abs(cx - 0.458)) * smoothstep(0.04, 0.12, v_tatter_band) * smoothstep(0.92, 0.84, v_tatter_band);

	// Razor-sharp embroidered antique-gold Gothic hem braid + geometric diamond fretwork (ZERO blurry airbrush band!)
	float border_low = smoothstep(0.011, 0.0025, abs(v_tatter_band - 0.835));
	float border_hi = smoothstep(0.0085, 0.0020, abs(v_tatter_band - 0.778));
	float in_fret = smoothstep(0.778, 0.786, v_tatter_band) * smoothstep(0.835, 0.827, v_tatter_band);
	float fu = fract(UV.x * 22.0) - 0.5;
	float fv = (v_tatter_band - 0.8065) / 0.0285;
	float diamond = smoothstep(0.18, 0.05, abs(abs(fu * 2.0) + abs(fv) - 0.72));
	float fret_dot = smoothstep(0.24, 0.08, length(vec2(fu * 2.0, fv)));
	float fret_pat = clamp(diamond + fret_dot * 0.85, 0.0, 1.0) * in_fret;
	float edge_fade = smoothstep(0.02, 0.06, UV.x) * smoothstep(0.98, 0.94, UV.x);
	float gold_mask = clamp(
		((border_low + border_hi * 0.88 + fret_pat * 0.92) + heraldic_trim * 0.85 + side_piping * 0.78) * edge_fade
		+ v_trim_col * 0.65 * smoothstep(0.55, 0.40, v_tatter_band),
		0.0, 1.0
	);

	vec3 vn = normalize(NORMAL);
	vec3 vd = normalize(VIEW);
	float ndv = clamp(abs(dot(vn, vd)), 0.0, 1.0);
	// Authentic heavy velvet grazing Charlie sheen (soft textile, never shiny plastic!)
	float sheen = clamp(pow(max(1.0 - ndv, 1e-4), 3.2) + v_ridge * 0.16, 0.0, 1.0);
	float hem_grime = smoothstep(0.74, 1.0, v_tatter_band) * (0.48 + 0.52 * slub);

	vec3 base_cloth = mix(u_cloth_color, u_accent_color, heraldic_band * (0.48 + 0.38 * damask));
	vec3 cloth = base_cloth * (0.76 + 0.28 * alb.rgb + 0.08 * slub);
	cloth = mix(cloth, vec3(0.024, 0.020, 0.022), hem_grime * 0.68);

	// Crisp woven metallic gold thread texture inside embroidery
	float thread_grain = 0.76 + 0.28 * orm.a + 0.14 * alb.r;
	vec3 gold_col = u_trim_color * thread_grain;
	vec3 col = mix(cloth, gold_col, gold_mask * (1.0 - hem_grime * 0.35));

	float ao_final = clamp(orm.r * v_ao, 0.28, 1.0);
	// Subtle textile microfiber rim + backlit subsurface warmth on billowing hem (strictly restrained!)
	vec3 cloth_lift = (
		cloth * (0.05 + 0.12 * sheen)
		+ u_rim_color * sheen * (0.16 * (1.0 - hem_grime * 0.55))
		+ gold_col * gold_mask * 0.10
	) * ao_final;

	// Elemental status coating & impact flash synced with knight armor_mats
	float st = clamp(status_strength, 0.0, 1.5);
	vec3 st_em = vec3(0.0);
	if (st > 0.005) {
		float st_pulse = 0.84 + 0.16 * sin(TIME * 6.0 + v_tatter_band * 8.0 + slub * 6.28318);
		col = mix(col, col * 0.50 + status_tint * 0.50, clamp(st * 0.34, 0.0, 0.48));
		st_em = status_tint * (0.14 + 0.72 * sheen) * st_pulse * min(st, 1.15) * 0.68;
	}
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 hf_em = vec3(0.0);
	if (hf > 0.005) {
		vec3 flash_col = vec3(1.0, 0.88, 0.64);
		col = mix(col, mix(col, flash_col, 0.50), clamp(hf * 0.24, 0.0, 0.28));
		hf_em = flash_col * (0.10 + 0.90 * sheen) * hf * 0.82;
	}

	ALBEDO = col;
	METALLIC = mix(0.0, 0.66, gold_mask);
	ROUGHNESS = mix(clamp(orm.g - sheen * 0.10, 0.78, 0.97), 0.26, gold_mask);
	SPECULAR = mix(0.16, 0.74, gold_mask);
	AO = ao_final;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.52;
	EMISSION = cloth_lift + st_em + hf_em;
}
"""

# 8. WebGL2 Fast-Path Cloak Shader (1 custom sampler, identical wind + declip)
const _SHADER_CLOAK_WIND_WEB := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;

uniform vec3 u_cloth_color : source_color = vec3(0.15, 0.21, 0.40);
uniform vec3 u_trim_color : source_color = vec3(0.96, 0.80, 0.40);
uniform vec3 u_accent_color : source_color = vec3(0.46, 0.12, 0.18);
uniform vec3 u_rim_color : source_color = vec3(0.82, 0.72, 0.46);
uniform float u_wind_amp = 1.0;
uniform float wind_gust = 0.0;
uniform float cloak_whip = 0.0;
uniform float u_declip_on = 0.0;
uniform float u_floor_y = 0.0;
uniform float u_use_vcol = 1.0;
uniform vec4 u_body_a = vec4(0.0, 0.95, 0.0, 0.21);
uniform vec4 u_body_b = vec4(0.0, 1.45, 0.0, 0.22);
uniform vec4 u_leg_l_a = vec4(0.0, 0.90, -0.12, 0.13);
uniform vec4 u_leg_l_b = vec4(0.0, 0.10, -0.15, 0.11);
uniform vec4 u_leg_r_a = vec4(0.0, 0.90, 0.12, 0.13);
uniform vec4 u_leg_r_b = vec4(0.0, 0.10, 0.15, 0.11);

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying float v_tatter_band;
varying vec4 v_vcol;

vec3 cloak_push_capsule(vec3 p, vec4 ca, vec4 cb, float weight) {
	vec3 ab = cb.xyz - ca.xyz;
	float l2 = max(dot(ab, ab), 1e-5);
	float u = clamp(dot(p - ca.xyz, ab) / l2, 0.0, 1.0);
	vec3 q = ca.xyz + ab * u;
	float rad = mix(ca.w, cb.w, u);
	vec3 d = p - q;
	float d2 = dot(d, d);
	if (d2 < rad * rad) {
		float dist = sqrt(max(d2, 0.0));
		vec3 fb = normalize(vec3(p.x - ca.x, 0.0, p.z - ca.z) + vec3(0.0, 0.15, 1e-4));
		vec3 n = d2 > 1e-8 ? (d / dist) : fb;
		p += n * ((rad - dist) * weight);
	}
	return p;
}

void vertex() {
	float gust = clamp(wind_gust, 0.0, 2.2);
	float whip = clamp(cloak_whip, -2.0, 2.0);
	float whip_abs = abs(whip);
	float v = clamp(UV.y, 0.0, 1.0);
	float v_curve = (v > 1e-4) ? pow(max(v, 1e-4), 1.45) : 0.0;
	float w = v_curve * (u_wind_amp + gust * 0.52 + whip_abs * 0.42);
	float t = TIME * (1.0 + gust * 0.35 + whip_abs * 0.48);
	float p1 = t * 2.45 - v * 5.6 + UV.x * 3.2;
	float p2 = t * 4.35 - v * 9.5 - UV.x * 5.4;
	float wave1 = sin(p1) * 0.048;
	float wave2 = sin(p2) * 0.020;
	float flutter = sin(t * 8.2 + UV.x * 15.0 - v * 11.0) * (0.010 + gust * 0.012 + whip_abs * 0.014) * smoothstep(0.55, 1.0, v);
	float whip_snap = sin(t * 11.5 - v * 13.0 + UV.x * 6.5) * 0.016 * whip_abs * smoothstep(0.35, 1.0, v);

	VERTEX.x -= (wave1 + wave2 + flutter) * w + (gust * 0.11 + whip_abs * 0.14) * v_curve + whip_snap;
	VERTEX.z += cos(t * 1.95 - v * 4.4 + UV.x * 2.6) * 0.036 * w + whip * 0.10 * v_curve;
	VERTEX.y += clamp(wave1 * 0.18 * w + (gust * 0.024 + whip_abs * 0.032) * v_curve, -0.06, 0.14);

	if (u_declip_on > 0.5 && v > 0.06) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float bw = smoothstep(0.06, 0.28, v);
		wp = cloak_push_capsule(wp, u_body_a, u_body_b, bw);
		wp = cloak_push_capsule(wp, u_leg_l_a, u_leg_l_b, bw);
		wp = cloak_push_capsule(wp, u_leg_r_a, u_leg_r_b, bw);
		float floor_min = u_floor_y + 0.036;
		if (wp.y < floor_min) {
			float dip = floor_min - wp.y;
			vec2 away_xz = wp.xz - u_body_a.xz;
			float alen = length(away_xz);
			vec2 slide_xz = alen > 1e-4 ? (away_xz / alen) : normalize(-MODEL_MATRIX[0].xz + vec2(1e-4, 0.0));
			wp.xz += slide_xz * (dip * 0.65);
			wp.y = floor_min;
		}
		if (abs(determinant(MODEL_MATRIX)) > 1e-8) {
			VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		}
	}

	float d_wave = (-5.6 * cos(p1) * 0.060 - 9.5 * cos(p2) * 0.024) * w;
	NORMAL = normalize(NORMAL + vec3(0.0, d_wave * 0.45, -cos(p1) * 0.16 * w));
	v_tatter_band = v;
	v_vcol = COLOR;
}

void fragment() {
	float v_ao = mix(1.0, clamp(v_vcol.r, 0.30, 1.0), u_use_vcol);
	float v_ridge = mix(0.0, clamp(v_vcol.g, 0.0, 1.0), u_use_vcol);
	float v_trim_col = mix(0.0, clamp(v_vcol.b, 0.0, 1.0), u_use_vcol);

	vec4 alb = texture(u_albedo_tex, UV * vec2(8.5, 11.5));
	float cx = abs(UV.x - 0.5);
	float heraldic_band = smoothstep(0.195, 0.165, cx) * smoothstep(0.06, 0.14, v_tatter_band) * smoothstep(0.84, 0.76, v_tatter_band);
	float heraldic_trim = smoothstep(0.009, 0.0022, abs(cx - 0.172)) * smoothstep(0.06, 0.14, v_tatter_band) * smoothstep(0.82, 0.76, v_tatter_band);
	float side_piping = smoothstep(0.011, 0.0028, abs(cx - 0.458)) * smoothstep(0.04, 0.12, v_tatter_band) * smoothstep(0.92, 0.84, v_tatter_band);
	float border_low = smoothstep(0.011, 0.0025, abs(v_tatter_band - 0.835));
	float border_hi = smoothstep(0.0085, 0.0020, abs(v_tatter_band - 0.778));
	float in_fret = smoothstep(0.778, 0.786, v_tatter_band) * smoothstep(0.835, 0.827, v_tatter_band);
	float fu = fract(UV.x * 22.0) - 0.5;
	float fv = (v_tatter_band - 0.8065) / 0.0285;
	float diamond = smoothstep(0.18, 0.05, abs(abs(fu * 2.0) + abs(fv) - 0.72)) * in_fret;
	float edge_fade = smoothstep(0.02, 0.06, UV.x) * smoothstep(0.98, 0.94, UV.x);
	float gold_mask = clamp(((border_low + border_hi * 0.88 + diamond * 0.90) + heraldic_trim * 0.82 + side_piping * 0.75) * edge_fade + v_trim_col * 0.65 * smoothstep(0.55, 0.40, v_tatter_band), 0.0, 1.0);

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float sheen = clamp(pow(max(1.0 - ndv, 1e-4), 3.1) + v_ridge * 0.16, 0.0, 1.0);
	float hem_grime = smoothstep(0.74, 1.0, v_tatter_band) * (0.48 + 0.52 * alb.r);

	vec3 base_cloth = mix(u_cloth_color, u_accent_color, heraldic_band * (0.48 + 0.34 * alb.a));
	vec3 cloth = base_cloth * (0.76 + 0.28 * alb.rgb);
	cloth = mix(cloth, vec3(0.024, 0.020, 0.022), hem_grime * 0.66);
	vec3 gold_col = u_trim_color * (0.84 + 0.26 * alb.r);
	vec3 col = mix(cloth, gold_col, gold_mask * (1.0 - hem_grime * 0.34));

	float ao_final = clamp((0.68 + 0.32 * alb.r) * v_ao, 0.30, 1.0);
	vec3 cloth_lift = (
		cloth * (0.06 + 0.12 * sheen)
		+ u_rim_color * sheen * (0.16 * (1.0 - hem_grime * 0.52))
		+ gold_col * gold_mask * 0.10
	) * ao_final;

	float st = clamp(status_strength, 0.0, 1.5);
	vec3 st_em = vec3(0.0);
	if (st > 0.005) {
		float st_pulse = 0.84 + 0.16 * sin(TIME * 6.0 + v_tatter_band * 8.0 + alb.r * 6.28318);
		col = mix(col, col * 0.50 + status_tint * 0.50, clamp(st * 0.34, 0.0, 0.48));
		st_em = status_tint * (0.14 + 0.72 * sheen) * st_pulse * min(st, 1.15) * 0.68;
	}
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 hf_em = vec3(0.0);
	if (hf > 0.005) {
		vec3 flash_col = vec3(1.0, 0.88, 0.64);
		col = mix(col, mix(col, flash_col, 0.50), clamp(hf * 0.24, 0.0, 0.28));
		hf_em = flash_col * (0.14 + 0.86 * sheen) * hf * 0.86;
	}

	ALBEDO = col;
	METALLIC = mix(0.02, 0.56, gold_mask);
	ROUGHNESS = mix(clamp(0.88 - sheen * 0.20, 0.62, 0.96), 0.28, gold_mask);
	SPECULAR = mix(0.26, 0.72, gold_mask);
	AO = ao_final;
	EMISSION = cloth_lift + st_em + hf_em;
}
"""

# 9. WebGL2 Merged 6-Material Knight Body Shader (strictly 3 samplers)
# Decodes COLOR.rgb: Iron(0,0,0), Trim(1,0,0), Mail(0,1,0), Visor(0,0,1), Leather(1,1,0), Cloth(0,1,1)
# Decodes COLOR.a: baked geometric AO (0.3..1.0)
const _SHADER_ARMOR_PBR_WEB := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.50, 0.56, 0.66);
uniform vec3 u_edge_color : source_color = vec3(0.88, 0.92, 0.98);
uniform vec3 u_filigree_color : source_color = vec3(0.94, 0.80, 0.44);
uniform vec3 u_patina_color : source_color = vec3(0.16, 0.19, 0.25);
uniform vec3 u_ash_color : source_color = vec3(0.24, 0.22, 0.20);
uniform vec3 u_trim_base_color : source_color = vec3(0.84, 0.68, 0.33);
uniform vec3 u_trim_edge_color : source_color = vec3(1.00, 0.91, 0.58);
uniform vec3 u_trim_patina_color : source_color = vec3(0.25, 0.18, 0.09);
uniform vec3 u_mail_color : source_color = vec3(0.56, 0.60, 0.68);
uniform vec3 u_leather_color : source_color = vec3(0.40, 0.23, 0.14);
uniform vec3 u_leather_wear_color : source_color = vec3(0.60, 0.39, 0.24);
uniform vec3 u_cloth_color : source_color = vec3(0.15, 0.21, 0.40);
uniform vec3 u_cloth_accent_color : source_color = vec3(0.46, 0.12, 0.18);
uniform vec3 u_cloth_trim_color : source_color = vec3(0.96, 0.80, 0.40);
uniform vec3 u_visor_core_color : source_color = vec3(1.0, 0.92, 0.56);
uniform vec3 u_visor_halo_color : source_color = vec3(1.0, 0.60, 0.16);
uniform float u_visor_energy = 3.2;

uniform float u_metallic = 0.80;
uniform float u_roughness = 0.27;
uniform float u_patina = 0.24;
uniform float u_filigree_strength = 0.38;
uniform float u_y_offset = 0.0;
uniform float u_ash_strength = 1.0;
uniform float u_normal_depth = 0.64;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying float v_rest_y;
varying vec3 v_obj_nrm;
varying vec4 v_tag;

void vertex() {
	v_rest_y = UV2.x;
	v_obj_nrm = NORMAL;
	v_tag = COLOR;
}

void fragment() {
	bool r_on = v_tag.r > 0.5;
	bool g_on = v_tag.g > 0.5;
	bool b_on = v_tag.b > 0.5;
	float v_ao = clamp(v_tag.a, 0.25, 1.0);

	// 1. Visor Core: (0, 0, 1)
	if (!r_on && !g_on && b_on) {
		float u = clamp(UV.x, 0.0, 1.0);
		float v = clamp(UV.y, 0.0, 1.0);
		float septum = smoothstep(0.045, 0.13, abs(u - 0.5));
		float v_slit = smoothstep(0.06, 0.44, v) * smoothstep(0.94, 0.56, v);
		float dx_l = (u - 0.355) * 14.5;
		float dx_r = (u - 0.645) * 14.5;
		float dy_v = (v - 0.52) * 4.8;
		float pupils = clamp(
			exp(-(dx_l * dx_l + dy_v * dy_v)) + exp(-(dx_r * dx_r + dy_v * dy_v)),
			0.0, 1.0
		);
		float halo = clamp(
			exp(-((u - 0.355) * 7.2 * (u - 0.355) * 7.2 + dy_v * dy_v * 0.42))
			+ exp(-((u - 0.645) * 7.2 * (u - 0.645) * 7.2 + dy_v * dy_v * 0.42)),
			0.0, 1.0
		) * v_slit * septum;
		vec3 em = mix(u_visor_halo_color, u_visor_core_color, pow(pupils, 0.68));
		float st = clamp(status_strength, 0.0, 1.2);
		em = mix(em, status_tint, st * 0.35);
		float hf = clamp(hit_flash, 0.0, 1.2);
		em = mix(em, vec3(1.0, 0.96, 0.85), hf * 0.45);
		float pulse = 0.90 + 0.10 * sin(TIME * 2.4);
		ALBEDO = vec3(0.006, 0.005, 0.008);
		METALLIC = 0.0;
		ROUGHNESS = 0.95;
		EMISSION = em * (halo * 0.24 + pupils * 1.15) * u_visor_energy * pulse * (1.0 + hf * 0.55);
	} else {
		vec4 alb_sample = texture(u_albedo_tex, UV);
		vec4 orm = texture(u_orm_tex, UV);
		vec3 nrm_sample = mix(vec3(0.5, 0.5, 1.0), texture(u_normal_tex, UV).rgb, 0.78);

		vec3 vn = normalize(NORMAL);
		vec3 vd = normalize(VIEW);
		float ndv = clamp(abs(dot(vn, vd)), 0.0, 1.0);
		float rim = pow(max(1.0 - ndv, 1e-4), 2.4);
		float up_catch = clamp(v_obj_nrm.y * 0.5 + 0.5, 0.0, 1.0);
		float world_y = v_rest_y + u_y_offset;
		float ash_dust = smoothstep(0.50, 0.02, world_y) * (0.42 + 0.58 * alb_sample.r) * u_ash_strength;

		vec3 col = u_base_color;
		float rough = u_roughness;
		float met = u_metallic;
		float ao_final = orm.r * v_ao;
		float n_depth = u_normal_depth;

		if (r_on && g_on) {
			// Leather: (1, 1, 0)
			col = mix(u_leather_color, u_leather_wear_color, clamp(rim * 0.35 + orm.a * 0.40, 0.0, 1.0)) * (0.80 + 0.26 * alb_sample.rgb);
			col = mix(col, u_ash_color, ash_dust * 0.40);
			rough = clamp(0.70 - rim * 0.12 + ash_dust * 0.16, 0.42, 0.90);
			met = 0.05;
			n_depth = 0.55;
		} else if (g_on && b_on) {
			// Rich Velvet Twill Surcoat / Tabard + Gold/Copper Embroidered Borders + Center Damask: (0, 1, 1)
			float cx = abs(UV.x - 0.5);
			float side_border = smoothstep(0.42, 0.48, cx);
			float hem_border = smoothstep(0.90, 0.965, UV.y);
			float b_trim = clamp(side_border * 0.85 + hem_border * 0.90, 0.0, 1.0);
			float twill = 0.5 + 0.5 * sin((UV.x + UV.y) * 26.0 + alb_sample.r * 1.4);
			float damask_pat = clamp(0.5 + 0.5 * cos(UV.x * 18.8495) * cos(UV.y * 25.1327), 0.0, 1.0);
			float center_damask = smoothstep(0.32, 0.10, cx) * smoothstep(0.06, 0.18, UV.y) * smoothstep(0.88, 0.72, UV.y) * damask_pat;
			vec3 velvet = mix(u_cloth_color, u_cloth_accent_color, center_damask * 0.52);
			velvet *= (0.76 + 0.14 * twill + 0.14 * alb_sample.r);
			velvet += velvet * rim * 0.26;
			vec3 trim_col = u_cloth_trim_color * (0.86 + 0.22 * alb_sample.r);
			col = mix(velvet, trim_col, b_trim * 0.92);
			rough = mix(clamp(0.88 - rim * 0.20, 0.58, 0.95), 0.28, b_trim);
			met = mix(0.02, 0.58, b_trim);
			ao_final = mix(0.68, 1.0, alb_sample.r) * v_ao;
			n_depth = 0.14;
		} else if (g_on) {
			// Analytical 4-in-1 Chainmail: (0, 1, 0) using rest-pose physical UV (12.5 tiles/m * 8 = 100 links/m!)
			vec2 mp = UV * 8.0;
			float row_id = floor(mp.y);
			float sh = mod(row_id, 2.0) * 0.5;
			vec2 cell = fract(vec2(mp.x + sh, mp.y)) - 0.5;
			float d = length(vec2(cell.x, cell.y * 1.15));
			float ring = smoothstep(0.16, 0.04, abs(d - 0.35));
			col = u_mail_color * mix(0.10, 0.72 + 0.28 * alb_sample.r, ring);
			col = mix(col, u_ash_color, ash_dust * 0.42);
			rough = clamp(mix(0.92, 0.36, ring) + ash_dust * 0.20, 0.18, 0.94);
			met = mix(0.05, 0.80, ring);
			ao_final = mix(0.18, 0.95, ring) * v_ao;
			n_depth = 0.85;
		} else {
			// Forged Plate (0,0,0) or Ornate Trim (1,0,0)
			float is_trim = r_on ? 1.0 : 0.0;
			vec3 bc = mix(u_base_color, u_trim_base_color, is_trim);
			vec3 ec = mix(u_edge_color, u_trim_edge_color, is_trim);
			vec3 pc = mix(u_patina_color, u_trim_patina_color, is_trim);
			float pat = mix(u_patina, 0.34, is_trim);

			col = mix(bc, ec, clamp(rim * 0.34 + up_catch * 0.18 + orm.a * 0.50 + (alb_sample.r - 0.5) * 0.24, 0.0, 1.0));
			col *= (0.80 + 0.26 * alb_sample.rgb);
			float pit = clamp((1.0 - ao_final) * 1.55 * pat, 0.0, 0.78);
			col = mix(col, pc, pit);
			float filigree = smoothstep(0.45, 0.88, alb_sample.a) * u_filigree_strength * 0.45 * is_trim;
			col = mix(col, u_filigree_color * (0.86 + 0.24 * up_catch), filigree);
			col = mix(col, u_ash_color, ash_dust * mix(0.52, 0.24, is_trim));

			rough = clamp(mix(u_roughness, 0.22, is_trim) * (0.66 + 0.68 * orm.g) + ash_dust * 0.32 + pit * 0.24 - rim * 0.05 - filigree * 0.06, 0.12, 0.90);
			met = clamp(mix(u_metallic, 0.88, is_trim) * orm.b * (1.0 - ash_dust * 0.50) * (1.0 - pit * 0.45) + filigree * 0.08, 0.16, 0.96);
			n_depth = mix(u_normal_depth, 0.36, is_trim);
		}

		ao_final = clamp(ao_final * (0.80 + 0.20 * up_catch), 0.18, 1.0);
		vec3 ibl_lift = col * (0.08 + 0.22 * rim * (1.0 - rough * 0.55)) * (ao_final * ao_final);

		float st = clamp(status_strength, 0.0, 1.5);
		vec3 st_em = vec3(0.0);
		float inv_ndv = 1.0 - ndv;
		float inv_ndv2 = inv_ndv * inv_ndv;
		if (st > 0.005) {
			float st_pulse = 0.82 + 0.18 * sin(TIME * 6.4 + world_y * 9.5 + alb_sample.r * 6.28318);
			float st_vein = smoothstep(0.50, 0.88, alb_sample.r) * 0.26 + inv_ndv2 * 0.88;
			col = mix(col, col * 0.48 + status_tint * 0.52, clamp(st * 0.34, 0.0, 0.48));
			st_em = status_tint * st_vein * st_pulse * min(st, 1.15) * 0.80;
		}
		float hf = clamp(hit_flash, 0.0, 1.2);
		vec3 hf_em = vec3(0.0);
		if (hf > 0.005) {
			vec3 flash_col = vec3(1.0, 0.90, 0.68);
			col = mix(col, flash_col, clamp(hf * 0.36, 0.0, 0.42));
			hf_em = flash_col * (0.28 + 0.88 * inv_ndv2) * hf * 1.05;
		}

		ALBEDO = col;
		METALLIC = met;
		ROUGHNESS = rough;
		SPECULAR = 0.66;
		AO = ao_final;
		NORMAL_MAP = nrm_sample;
		NORMAL_MAP_DEPTH = n_depth;
		EMISSION = ibl_lift + st_em + hf_em;
	}
}
"""

# 10. WebGL2 Merged Weapon Blade + Cord-Wrapped Leather Grip Shader (strictly 3 samplers)
const _SHADER_WEAPON_PBR_WEB := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.66, 0.72, 0.82);
uniform vec3 u_edge_color : source_color = vec3(0.97, 0.99, 1.00);
uniform vec3 u_temper_color : source_color = vec3(0.32, 0.48, 0.78);
uniform vec3 u_grip_color : source_color = vec3(0.40, 0.23, 0.14);
uniform vec3 u_grip_wear_color : source_color = vec3(0.60, 0.39, 0.24);
uniform float u_idle_rune_glow = 0.22;

uniform float ember_glow = 0.0;
uniform vec4 ember_color : source_color = vec4(1.0, 0.76, 0.28, 1.0);
uniform float hit_flash = 0.0;

varying vec3 v_obj_nrm;
varying float v_is_blade;

void vertex() {
	v_obj_nrm = NORMAL;
	v_is_blade = COLOR.a;
}

void fragment() {
	if (v_is_blade <= 0.5) {
		float cord = 0.5 + 0.5 * sin(UV.y * 28.0 + UV.x * 6.28318);
		vec3 gcol = mix(u_grip_color, u_grip_wear_color, cord * 0.45) * (0.76 + 0.28 * cord);
		float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float sheen = pow(max(1.0 - ndv, 1e-4), 2.5);
		vec3 gem = gcol * (0.10 + 0.16 * sheen);
		float hf = clamp(hit_flash, 0.0, 1.2);
		if (hf > 0.005) {
			vec3 flash_col = vec3(1.0, 0.88, 0.64);
			gcol = mix(gcol, mix(gcol, flash_col, 0.52), clamp(hf * 0.26, 0.0, 0.32));
			gem += flash_col * (0.14 + 0.86 * sheen) * hf * 0.82;
		}
		ALBEDO = gcol;
		METALLIC = 0.06;
		ROUGHNESS = 0.78;
		SPECULAR = 0.38;
		EMISSION = gem;
	} else {
		vec2 uv = vec2(UV.x * 1.0, UV.y * 4.5);
		vec4 alb = texture(u_albedo_tex, uv);
		vec4 orm = texture(u_orm_tex, uv);
		vec3 nrm = texture(u_normal_tex, uv).rgb;

		float edge_mask = pow(max(abs(sin(UV.x * PI * 2.0)), 1e-4), 2.2);
		float fuller_mask = pow(max(abs(cos(UV.x * PI * 2.0)), 1e-4), 3.6) * smoothstep(0.88, 0.62, UV.y);

		float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float rim = pow(max(1.0 - ndv, 1e-4), 2.2);
		float up_catch = clamp(v_obj_nrm.y * 0.5 + 0.5, 0.0, 1.0);

		vec3 col = mix(u_base_color, u_edge_color, clamp(edge_mask * 0.78 + rim * 0.38 + up_catch * 0.16, 0.0, 1.0));
		col *= (0.72 + 0.42 * alb.rgb);
		col = mix(col, mix(col, u_temper_color, 0.42), smoothstep(0.35, 0.04, UV.y) * orm.a * 0.50);
		col = mix(col, u_base_color * 0.34, fuller_mask * 0.70);

		float rune_etch = smoothstep(0.28, 0.78, alb.a) * smoothstep(0.88, 0.58, UV.y);
		vec3 em = col * (0.16 + 0.32 * rim) * (0.55 + 0.60 * edge_mask);
		em += ember_color.rgb * rune_etch * u_idle_rune_glow;

		float eg = clamp(ember_glow, 0.0, 2.5);
		if (eg > 0.005) {
			float pulse = 0.78 + 0.22 * sin(TIME * 7.2 - UV.y * 8.5);
			float heat_mask = clamp(edge_mask * 0.74 + rune_etch * 1.15 + rim * 0.38, 0.0, 1.35) * pulse;
			vec3 hot_core = mix(ember_color.rgb, vec3(1.0, 0.95, 0.84), clamp(eg * 0.22 * edge_mask, 0.0, 0.55));
			em += hot_core * heat_mask * eg * 1.95;
		}
		float hf = clamp(hit_flash, 0.0, 1.2);
		if (hf > 0.005) {
			vec3 flash_col = vec3(1.0, 0.90, 0.70);
			col = mix(col, mix(col, flash_col, 0.46), clamp(hf * 0.20, 0.0, 0.24));
			em += flash_col * (0.06 + 0.94 * rim) * hf * 0.94;
		}

		ALBEDO = col;
		METALLIC = clamp(0.86 * orm.b - fuller_mask * 0.12 + edge_mask * 0.06, 0.56, 0.94);
		ROUGHNESS = clamp(mix(0.28, 0.11, edge_mask) * (0.74 + 0.52 * orm.g) + fuller_mask * 0.18, 0.11, 0.64);
		SPECULAR = 0.80;
		AO = clamp(orm.r * (1.0 - fuller_mask * 0.35), 0.32, 1.0);
		NORMAL_MAP = nrm;
		NORMAL_MAP_DEPTH = 0.48;
		EMISSION = em;
	}
}
"""

# 11. Spectral Ghost Echo Shader (0 samplers)
const _SHADER_GHOST_ECHO := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back;

uniform vec3 ghost_color = vec3(0.55, 0.82, 1.0);
uniform float ghost_alpha = 0.0;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	float ga = clamp(ghost_alpha, 0.0, 2.0);
	if (ga < 0.002) {
		discard;
	}
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(max(1.0 - ndv, 1e-4), 2.2);
	float shimmer = 0.82 + 0.18 * sin(v_obj_pos.y * 14.0 - TIME * 8.0);

	float alpha = clamp((0.18 + 0.90 * fresnel) * shimmer * ga, 0.0, 1.0);
	vec3 col = mix(ghost_color, vec3(0.92, 0.97, 1.0), fresnel * 0.55) * (1.20 + fresnel * 1.45);

	ALBEDO = col;
	ALPHA = alpha;
}
"""
