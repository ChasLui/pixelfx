extends RefCounted

# ==============================================================================
# Pixelfx3D 100x Weapons & Shields Sculpture Module
# ==============================================================================
# High-craft Soulsborne procedural geometry for:
#   - Caster Noble Gothic Claymore Greatsword (1.20m) & Heater Shield (0.94x)
#   - Enemy Crucible Executioner Greatsword (1.38m) & Greatshield (1.08x)
#
# Strict Coordinate & Contract Guarantees:
#   - Blade starts at sf["blade_start"] and terminates cleanly at sf["blade_tip"].
#   - Blade UV.x maps central fuller to 0.0 / 0.5 and razor cutting edges to 0.25 / 0.75;
#     UV.y spans [0.0 .. 1.0] from ricasso to blade tip for Damascus & runic fuller alignment.
#   - Shield geometry sits in HeaterShield local space (U.shield_frame(is_enemy)) with
#     every vertex strictly inside SHIELD_HALF_EXTENTS <= (0.32, 0.44, 0.08).
#   - 100% CW-outward winding, 0 degenerate tris, 0 NaN/Inf, rich vertex COLOR =
#     (ao, wear, filigree, 1.0) baked on every bevel, fuller, rivet & strap.
# ==============================================================================

const U = preload("res://addons/pixelfx3d/core/knight_geo_utils_3d.gd")

const SHIELD_MAX_LAT := 0.316
const SHIELD_MAX_UP := 0.436
const SHIELD_MAX_OUT := 0.078


# ==============================================================================
# 1. Public API: Greatsword Blade Geometry (World Rest-Pose Space)
# ==============================================================================

static func append_weapon_blade_geo(
	b_blade: Dictionary,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	var sf := U.sword_frame(is_enemy)
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]
	var start: Vector3 = sf["blade_start"]
	var blade_len: float = sf["blade_len"]
	var tip_pt: Vector3 = sf["blade_tip"]

	var sides := 16 if lod >= U.LOD_HIGH else (12 if lod == U.LOD_WEB else 8)
	var base_w := 0.070 if is_enemy else 0.052

	# Station tuple: [frac, hw_pos_u, hw_neg_u, half_thick, fuller_depth, sec_groove_depth, fuller_w_frac]
	# Keeps exact [0.0 .. 1.0] span so blade starts at sf["blade_start"] and ends at sf["blade_tip"].
	var stations: Array = []
	if is_enemy:
		if lod >= U.LOD_HIGH:
			stations = [
				# Broad chamfered ricasso
				[0.000, base_w * 0.90, base_w * 0.90, 0.0195, 0.0085, 0.0018, 0.34],
				[0.080, base_w * 0.92, base_w * 0.92, 0.0190, 0.0095, 0.0022, 0.35],
				[0.145, base_w * 0.98, base_w * 0.98, 0.0185, 0.0098, 0.0020, 0.35],
				# Flared twin parrying shoulders
				[0.185, base_w * 1.46, base_w * 1.46, 0.0180, 0.0092, 0.0016, 0.28],
				[0.215, base_w * 1.50, base_w * 1.50, 0.0175, 0.0090, 0.0014, 0.27],
				[0.255, base_w * 1.00, base_w * 1.00, 0.0168, 0.0092, 0.0022, 0.34],
				# Broad executioner waist & belly
				[0.390, base_w * 0.95, base_w * 0.95, 0.0156, 0.0086, 0.0020, 0.34],
				[0.520, base_w * 0.90, base_w * 0.90, 0.0144, 0.0078, 0.0016, 0.33],
				# Wicked serrated executioner upper blade notches (4 asymmetric hook teeth)
				[0.575, base_w * 0.98, base_w * 0.87, 0.0138, 0.0070, 0.0012, 0.32],
				[0.600, base_w * 0.72, base_w * 0.85, 0.0134, 0.0064, 0.0010, 0.31],
				[0.648, base_w * 0.94, base_w * 0.80, 0.0128, 0.0056, 0.0006, 0.30],
				[0.672, base_w * 0.67, base_w * 0.78, 0.0124, 0.0048, 0.0004, 0.29],
				[0.720, base_w * 0.88, base_w * 0.66, 0.0118, 0.0036, 0.0000, 0.28],
				[0.744, base_w * 0.60, base_w * 0.72, 0.0114, 0.0022, 0.0000, 0.27],
				[0.790, base_w * 0.78, base_w * 0.64, 0.0106, 0.0008, 0.0000, 0.26],
				[0.814, base_w * 0.52, base_w * 0.60, 0.0100, 0.0000, 0.0000, 0.25],
				# Heavy diamond bevel taper to brutal tip
				[0.875, base_w * 0.56, base_w * 0.52, 0.0086, 0.0000, 0.0000, 0.25],
				[0.945, base_w * 0.28, base_w * 0.28, 0.0058, 0.0000, 0.0000, 0.24],
			]
		elif lod == U.LOD_WEB:
			stations = [
				[0.000, base_w * 0.90, base_w * 0.90, 0.0195, 0.0085, 0.0015, 0.34],
				[0.145, base_w * 0.98, base_w * 0.98, 0.0185, 0.0095, 0.0015, 0.35],
				[0.205, base_w * 1.48, base_w * 1.48, 0.0176, 0.0090, 0.0012, 0.28],
				[0.260, base_w * 1.00, base_w * 1.00, 0.0168, 0.0090, 0.0016, 0.34],
				[0.520, base_w * 0.90, base_w * 0.90, 0.0144, 0.0076, 0.0012, 0.33],
				[0.605, base_w * 0.96, base_w * 0.84, 0.0134, 0.0060, 0.0006, 0.31],
				[0.640, base_w * 0.68, base_w * 0.80, 0.0128, 0.0050, 0.0004, 0.30],
				[0.720, base_w * 0.86, base_w * 0.72, 0.0118, 0.0032, 0.0000, 0.28],
				[0.755, base_w * 0.58, base_w * 0.66, 0.0110, 0.0014, 0.0000, 0.27],
				[0.860, base_w * 0.58, base_w * 0.54, 0.0088, 0.0000, 0.0000, 0.25],
				[0.945, base_w * 0.28, base_w * 0.28, 0.0058, 0.0000, 0.0000, 0.24],
			]
		else:
			stations = [
				[0.000, base_w * 0.92, base_w * 0.92, 0.0190, 0.0085, 0.0, 0.34],
				[0.140, base_w * 0.96, base_w * 0.96, 0.0180, 0.0090, 0.0, 0.34],
				[0.210, base_w * 1.48, base_w * 1.48, 0.0175, 0.0085, 0.0, 0.28],
				[0.270, base_w * 0.98, base_w * 0.98, 0.0165, 0.0085, 0.0, 0.34],
				[0.560, base_w * 0.90, base_w * 0.90, 0.0140, 0.0070, 0.0, 0.32],
				[0.800, base_w * 0.70, base_w * 0.68, 0.0105, 0.0005, 0.0, 0.26],
				[0.940, base_w * 0.30, base_w * 0.30, 0.0060, 0.0000, 0.0, 0.24],
			]
	else:
		if lod >= U.LOD_HIGH:
			stations = [
				# Chamfered noble Gothic ricasso with subtle pinch before blade shoulders
				[0.000, base_w * 0.92, base_w * 0.92, 0.0172, 0.0078, 0.0018, 0.34],
				[0.055, base_w * 0.88, base_w * 0.88, 0.0170, 0.0086, 0.0022, 0.35],
				[0.125, base_w * 0.90, base_w * 0.90, 0.0166, 0.0088, 0.0024, 0.35],
				# Graceful Gothic shoulder flare transitioning into cutting bevels
				[0.165, base_w * 1.06, base_w * 1.06, 0.0162, 0.0086, 0.0026, 0.33],
				[0.220, base_w * 1.01, base_w * 1.01, 0.0156, 0.0084, 0.0025, 0.34],
				[0.320, base_w * 0.94, base_w * 0.94, 0.0148, 0.0080, 0.0023, 0.34],
				[0.440, base_w * 0.86, base_w * 0.86, 0.0138, 0.0074, 0.0019, 0.34],
				[0.560, base_w * 0.78, base_w * 0.78, 0.0128, 0.0064, 0.0012, 0.33],
				[0.670, base_w * 0.69, base_w * 0.69, 0.0118, 0.0044, 0.0004, 0.32],
				# Fuller terminates cleanly into sharp diamond central keel
				[0.760, base_w * 0.59, base_w * 0.59, 0.0106, 0.0010, 0.0000, 0.30],
				[0.840, base_w * 0.47, base_w * 0.47, 0.0092, 0.0000, 0.0000, 0.28],
				[0.910, base_w * 0.32, base_w * 0.32, 0.0074, 0.0000, 0.0000, 0.26],
				[0.960, base_w * 0.16, base_w * 0.16, 0.0048, 0.0000, 0.0000, 0.24],
			]
		elif lod == U.LOD_WEB:
			stations = [
				[0.000, base_w * 0.92, base_w * 0.92, 0.0172, 0.0078, 0.0016, 0.34],
				[0.125, base_w * 0.90, base_w * 0.90, 0.0166, 0.0086, 0.0020, 0.35],
				[0.175, base_w * 1.05, base_w * 1.05, 0.0160, 0.0084, 0.0022, 0.33],
				[0.340, base_w * 0.93, base_w * 0.93, 0.0146, 0.0078, 0.0018, 0.34],
				[0.540, base_w * 0.79, base_w * 0.79, 0.0130, 0.0064, 0.0010, 0.33],
				[0.720, base_w * 0.64, base_w * 0.64, 0.0112, 0.0026, 0.0000, 0.30],
				[0.855, base_w * 0.45, base_w * 0.45, 0.0088, 0.0000, 0.0000, 0.28],
				[0.950, base_w * 0.20, base_w * 0.20, 0.0052, 0.0000, 0.0000, 0.24],
			]
		else:
			stations = [
				[0.000, base_w * 0.94, base_w * 0.94, 0.0168, 0.0076, 0.0, 0.34],
				[0.165, base_w * 1.04, base_w * 1.04, 0.0160, 0.0082, 0.0, 0.34],
				[0.420, base_w * 0.88, base_w * 0.88, 0.0140, 0.0072, 0.0, 0.34],
				[0.690, base_w * 0.67, base_w * 0.67, 0.0115, 0.0028, 0.0, 0.30],
				[0.865, base_w * 0.44, base_w * 0.44, 0.0085, 0.0000, 0.0, 0.26],
				[0.955, base_w * 0.19, base_w * 0.19, 0.0050, 0.0000, 0.0, 0.24],
			]

	var rings: Array = []
	var uv_vs: Array[float] = []
	var pvc_list: Array = []

	for st in stations:
		var frac: float = st[0]
		var hw_p: float = st[1]
		var hw_n: float = st[2]
		var ht: float = st[3]
		var f_dep: float = st[4]
		var g_dep: float = st[5]
		var fw_f: float = st[6]
		var c := start + d * (frac * blade_len)
		var ring_pair := _make_blade_ring(c, s, u, hw_p, hw_n, ht, f_dep, g_dep, fw_f, sides, frac, is_enemy)
		rings.append(ring_pair[0])
		pvc_list.append(ring_pair[1])
		uv_vs.append(frac)

	# Flat-faceted loft gives razor-sharp specular diamond bevels & fuller creases.
	# Bot cap sits exactly at blade_start (0.0); top cap meets tip_pt (blade_len) cleanly.
	U.append_loft(
		b_blade, rings, uv_vs,
		false, true, true,
		start, tip_pt,
		U.col_v(0.95, 0.90, 0.0, 1.0), [], pvc_list
	)


static func _make_blade_ring(
	c: Vector3,
	s: Vector3,
	u: Vector3,
	hw_p: float,
	hw_n: float,
	ht: float,
	f_dep: float,
	g_dep: float,
	fw_f: float,
	sides: int,
	frac: float,
	is_enemy: bool
) -> Array:
	# Generates CW ring ordered +s -> +u -> -s -> -u (UV.x = 0.0/+s fuller, 0.25/+u edge,
	# 0.50/-s fuller, 0.75/-u edge) + matching per-vertex COLOR(ao, wear, filigree, 1.0).
	var has_fuller := f_dep > 0.0005
	var f_thick := maxf(0.0032, ht - f_dep)
	var ridge_t := ht * (1.06 if has_fuller else 1.0)
	var rune_fil := (0.58 if is_enemy else 0.36) if (has_fuller and frac < 0.76) else 0.0

	var col_trough := U.col_v(0.36 if is_enemy else 0.44, 0.06, rune_fil, 1.0) if has_fuller else U.col_v(0.96, 0.86, 0.0, 1.0)
	var col_rim := U.col_v(0.95, 0.82 if has_fuller else 0.62, rune_fil * 0.35, 1.0)
	var col_groove := U.col_v(0.60 if g_dep > 0.0004 else 0.88, 0.16 if g_dep > 0.0004 else 0.44, 0.0, 1.0)
	var col_bevel := U.col_v(0.94, 0.56, 0.0, 1.0)
	var col_edge := U.col_v(1.00, 0.96, 0.0, 1.0)

	var ring := PackedVector3Array()
	var cols := PackedColorArray()

	if sides == 16:
		# 4 points per quadrant: fuller center, raised fuller lip, secondary groove, outer bevel, razor edge
		var y1_p := hw_p * fw_f * 0.82
		var y2_p := hw_p * minf(0.64, fw_f * 1.48)
		var y3_p := hw_p * 0.78
		var y1_n := hw_n * fw_f * 0.82
		var y2_n := hw_n * minf(0.64, fw_f * 1.48)
		var y3_n := hw_n * 0.78
		var t_mid := maxf(0.0030, ht * 0.76 - g_dep)
		var t_out := maxf(0.0020, ht * 0.44)

		ring = PackedVector3Array([
			c + s * f_thick,                      # 0: +s fuller center (UV.x = 0.0000)
			c + s * ridge_t + u * y1_p,           # 1: +s upper fuller lip
			c + s * t_mid + u * y2_p,             # 2: +s upper secondary groove
			c + s * t_out + u * y3_p,             # 3: +s upper outer bevel
			c + u * hw_p,                         # 4: +u razor cutting edge (UV.x = 0.2500)
			c - s * t_out + u * y3_p,             # 5: -s upper outer bevel
			c - s * t_mid + u * y2_p,             # 6: -s upper secondary groove
			c - s * ridge_t + u * y1_p,           # 7: -s upper fuller lip
			c - s * f_thick,                      # 8: -s fuller center (UV.x = 0.5000)
			c - s * ridge_t - u * y1_n,           # 9: -s lower fuller lip
			c - s * t_mid - u * y2_n,             # 10: -s lower secondary groove
			c - s * t_out - u * y3_n,             # 11: -s lower outer bevel
			c - u * hw_n,                         # 12: -u razor cutting edge (UV.x = 0.7500)
			c + s * t_out - u * y3_n,             # 13: +s lower outer bevel
			c + s * t_mid - u * y2_n,             # 14: +s lower secondary groove
			c + s * ridge_t - u * y1_n,           # 15: +s lower fuller lip
		])
		cols = PackedColorArray([
			col_trough, col_rim, col_groove, col_bevel,
			col_edge, col_bevel, col_groove, col_rim,
			col_trough, col_rim, col_groove, col_bevel,
			col_edge, col_bevel, col_groove, col_rim,
		])
	elif sides == 12:
		# 3 points per quadrant: fuller center, fuller lip, outer bevel, razor edge
		var y1_p := hw_p * fw_f * 0.90
		var y2_p := hw_p * 0.70
		var y1_n := hw_n * fw_f * 0.90
		var y2_n := hw_n * 0.70
		var t_out := maxf(0.0024, ht * 0.54 - g_dep * 0.5)

		ring = PackedVector3Array([
			c + s * f_thick,                      # 0: +s fuller (UV.x = 0.00)
			c + s * ridge_t + u * y1_p,           # 1: +s upper fuller lip
			c + s * t_out + u * y2_p,             # 2: +s upper bevel
			c + u * hw_p,                         # 3: +u razor edge (UV.x = 0.25)
			c - s * t_out + u * y2_p,             # 4: -s upper bevel
			c - s * ridge_t + u * y1_p,           # 5: -s upper fuller lip
			c - s * f_thick,                      # 6: -s fuller (UV.x = 0.50)
			c - s * ridge_t - u * y1_n,           # 7: -s lower fuller lip
			c - s * t_out - u * y2_n,             # 8: -s lower bevel
			c - u * hw_n,                         # 9: -u razor edge (UV.x = 0.75)
			c + s * t_out - u * y2_n,             # 10: +s lower bevel
			c + s * ridge_t - u * y1_n,           # 11: +s lower fuller lip
		])
		cols = PackedColorArray([
			col_trough, col_rim, col_bevel,
			col_edge, col_bevel, col_rim,
			col_trough, col_rim, col_bevel,
			col_edge, col_bevel, col_rim,
		])
	else:
		# 8-vertex ghost/low-LOD fuller cross-section (UV.x = 0.0, 0.25, 0.50, 0.75 exact)
		var y1_p := hw_p * fw_f
		var y1_n := hw_n * fw_f
		ring = PackedVector3Array([
			c + s * f_thick,                      # 0: +s fuller (0.00)
			c + s * ridge_t + u * y1_p,           # 1: +s upper lip
			c + u * hw_p,                         # 2: +u edge (0.25)
			c - s * ridge_t + u * y1_p,           # 3: -s upper lip
			c - s * f_thick,                      # 4: -s fuller (0.50)
			c - s * ridge_t - u * y1_n,           # 5: -s lower lip
			c - u * hw_n,                         # 6: -u edge (0.75)
			c + s * ridge_t - u * y1_n,           # 7: +s lower lip
		])
		cols = PackedColorArray([
			col_trough, col_rim, col_edge, col_rim,
			col_trough, col_rim, col_edge, col_rim,
		])

	return [ring, cols]


# ==============================================================================
# 2. Public API: Greatsword Cord/Leather Grip Geometry (World Rest-Pose Space)
# ==============================================================================

static func append_weapon_grip_geo(
	b_grip: Dictionary,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	var sf := U.sword_frame(is_enemy)
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]

	var sides := U.lod_seg(14, 10, lod, 8)
	var segs := 20 if lod >= U.LOD_HIGH else (10 if lod == U.LOD_WEB else 4)
	var d0 := -0.156 if is_enemy else -0.146
	var d1 := 0.136

	var rings: Array = []
	var uv_vs: Array[float] = []
	var rcols: Array = []

	var rib_freq := 14.0 if is_enemy else 18.0
	var rib_amp := 0.0022 if lod >= U.LOD_HIGH else (0.0014 if lod == U.LOD_WEB else 0.0)

	for k in range(segs + 1):
		var t := float(k) / float(segs)
		var pos_d := lerpf(d0, d1, t)
		var c := o + d * pos_d

		# Ergonomically waisted two-handed bottle grip: full upper palm, narrow lower waist
		var waist := 0.0
		if is_enemy:
			waist = 1.0 + 0.14 * sin(t * PI) - 0.06 * sin(t * TAU)
		else:
			waist = 0.96 + 0.18 * sin(t * PI) + 0.07 * sin((t - 0.35) * PI)

		var base_rs := (0.0195 if is_enemy else 0.0175) * waist
		var base_ru := (0.0245 if is_enemy else 0.0220) * waist

		# Taper subtly into pommel collar & crossguard seat
		var end_pinch := 1.0 - 0.12 * pow(absf(t * 2.0 - 1.0), 3.0)
		base_rs *= end_pinch
		base_ru *= end_pinch

		# Sculpted cord-wrap / leather-riser ribbing
		var cord_wave := sin(t * rib_freq * PI)
		var rib := cord_wave * rib_amp * sin(t * PI)

		# Subtle recess notches where the 3 metallic riser/spacer rings clamp the grip
		var ao := lerpf(0.58, 0.92, cord_wave * 0.5 + 0.5)
		var wear := lerpf(0.08, 0.44, maxf(0.0, cord_wave))
		if k == 0 or k == segs:
			ao *= 0.72

		rings.append(U.ellipse_ring(c, s, u, base_rs + rib, base_ru + rib, sides))
		uv_vs.append(t)
		rcols.append(U.col_v(ao, wear, 0.0, 1.0))

	U.append_loft(b_grip, rings, uv_vs, true, true, true, null, null, U.col_v(0.8, 0.2, 0.0, 1.0), rcols)


# ==============================================================================
# 3. Public API: Greatsword Crossguard, Languet, Risers, Lugs & Pommel
# ==============================================================================

static func append_weapon_trim_geo(
	buckets: Dictionary,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	var sf := U.sword_frame(is_enemy)
	var b_trim: Dictionary = buckets["trim"]
	var b_iron: Dictionary = buckets["iron"] if buckets.has("iron") else b_trim
	var b_leather: Dictionary = buckets["leather"] if buckets.has("leather") else b_trim

	if is_enemy:
		_append_enemy_weapon_fittings(b_trim, b_iron, sf, lod)
	else:
		_append_caster_weapon_fittings(b_trim, b_leather, sf, lod)


static func _append_caster_weapon_fittings(
	b_trim: Dictionary,
	b_leather: Dictionary,
	sf: Dictionary,
	lod: int
) -> void:
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]
	var blade_start: Vector3 = sf["blade_start"]
	var blade_len: float = sf["blade_len"]

	var guard_pos := o + d * 0.145
	var quillon_span := 0.205
	var q_segs := 8 if lod >= U.LOD_HIGH else (5 if lod == U.LOD_WEB else 3)
	var q_sides := 6 if lod >= U.LOD_HIGH else 4

	var gold_main := U.col_v(0.95, 0.65, 0.85, 1.0)
	var gold_bright := U.col_v(1.00, 0.90, 0.95, 1.0)
	var gold_dark := U.col_v(0.56, 0.20, 0.55, 1.0)

	# 1. Sweeping Gothic S-curve crossguard quillons + pierced quatrefoil finials
	for qside_v in [-1.0, 1.0]:
		var qside: float = qside_v
		var rings: Array = []
		var uv_vs: Array[float] = []
		var rcols: Array = []
		var tip_c := guard_pos
		var tip_tang := u * qside

		for k in range(q_segs + 1):
			var t := float(k) / float(q_segs)
			# Graceful forward Gothic arch with slight S-wave near ecusson
			var sweep := (t * t * 0.068) - sin(t * PI) * 0.010
			var q_c := guard_pos + u * (qside * t * quillon_span) + d * sweep
			var neck_pinch := 1.0 - 0.14 * sin(t * PI)
			var collar_bump := 0.006 if k == q_segs else 0.0
			var w_d := lerpf(0.028, 0.013, t) * neck_pinch + collar_bump
			var w_s := lerpf(0.024, 0.011, t) * neck_pinch + collar_bump * 0.85

			var tang := (u * qside * quillon_span + d * (2.0 * t * 0.068 - cos(t * PI) * PI * 0.010)).normalized()
			var ax_x := (d - tang * tang.dot(d)).normalized()
			var ax_z := ax_x.cross(tang).normalized()
			rings.append(U.ellipse_ring(q_c, ax_x, ax_z, w_d, w_s, q_sides))
			uv_vs.append(t)
			var c_k := gold_bright if (k == q_segs or k == 0) else gold_main
			rcols.append(c_k)
			if k == q_segs:
				tip_c = q_c
				tip_tang = tang

		U.append_loft(b_trim, rings, uv_vs, false, true, true, null, null, gold_main, rcols)

		# Pierced Gothic Quatrefoil Finial at each quillon tip (4 curved clover petals around open hole)
		if lod >= U.LOD_WEB:
			var fin_rad := 0.022
			var fin_c := tip_c + tip_tang * (fin_rad * 0.95)
			var fin_u := tip_tang
			var fin_d := (d - fin_u * fin_u.dot(d)).normalized()
			var fin_n := fin_u.cross(fin_d).normalized() # aligns with +/- s
			var pet_segs := 5 if lod >= U.LOD_HIGH else 3
			var pet_sides := 4
			var wire_r := 0.0046 if lod >= U.LOD_HIGH else 0.0052

			# Collar bead joining quillon shaft to quatrefoil
			var col_x := fin_d
			var col_z := col_x.cross(fin_u).normalized()
			U.append_loft(b_trim, [
				U.ellipse_ring(tip_c - fin_u * 0.004, col_x, col_z, 0.015, 0.013, 6),
				U.ellipse_ring(tip_c + fin_u * 0.004, col_x, col_z, 0.018, 0.016, 6),
				U.ellipse_ring(tip_c + fin_u * 0.010, col_x, col_z, 0.012, 0.011, 6),
			], [0.0, 0.5, 1.0], false, true, true, null, null, gold_bright)

			# 4-lobed pierced Gothic quatrefoil loop (continuous 4-leaf cusp ring)
			var total_pts := 4 * pet_segs
			var q_rings: Array = []
			var q_uvs: Array[float] = []
			var q_cols: Array = []
			for pi in range(total_pts + 1):
				var frac := float(pi) / float(total_pts)
				var th := frac * TAU
				# 4-lobe trefoil/quatrefoil radial modulation: pinched cusps at 45 deg, full lobes at 0/90/180/270
				var lobe := 0.72 + 0.34 * pow(absf(cos(th * 2.0)), 0.75)
				var rr := fin_rad * lobe
				var pt := fin_c + fin_u * (cos(th) * rr) + fin_d * (sin(th) * rr)
				var th_next := th + 0.08
				var lobe_n := 0.72 + 0.34 * pow(absf(cos(th_next * 2.0)), 0.75)
				var pt_n := fin_c + fin_u * (cos(th_next) * fin_rad * lobe_n) + fin_d * (sin(th_next) * fin_rad * lobe_n)
				var lt := (pt_n - pt).normalized()
				var lx := fin_n
				var lz := lx.cross(lt).normalized()
				q_rings.append(U.ellipse_ring(pt, lx, lz, wire_r * 1.15, wire_r, pet_sides))
				q_uvs.append(frac)
				q_cols.append(gold_bright if lobe > 0.90 else gold_main)
			U.append_loft(b_trim, q_rings, q_uvs, true, false, false, null, null, gold_bright, q_cols)

			# Tiny finial tip spear point beyond outer petal
			if lod >= U.LOD_HIGH:
				var sp_base := fin_c + fin_u * (fin_rad * 1.05)
				var sp_r0 := U.ellipse_ring(sp_base, col_x, col_z, 0.007, 0.006, 4)
				U.append_loft(b_trim, [sp_r0, U.ellipse_ring(sp_base + fin_u * 0.008, col_x, col_z, 0.004, 0.0035, 4)],
					[0.0, 0.6], false, true, true, null, sp_base + fin_u * 0.020, gold_bright)
		else:
			# Ghost LOD simple flared tip cap
			var ax_x2 := (d - tip_tang * tip_tang.dot(d)).normalized()
			var ax_z2 := ax_x2.cross(tip_tang).normalized()
			U.append_loft(b_trim, [
				U.ellipse_ring(tip_c, ax_x2, ax_z2, 0.019, 0.015, 4),
				U.ellipse_ring(tip_c + tip_tang * 0.024, ax_x2, ax_z2, 0.012, 0.010, 4),
			], [0.0, 1.0], false, true, true, null, tip_c + tip_tang * 0.036, gold_main)

	# 2. Central Ecusson Housing + Sculpted Diamond Rain-Guard Languet
	var ec_rings: Array = [
		U.ellipse_ring(guard_pos - d * 0.026, s, u, 0.025, 0.044, 6),
		U.ellipse_ring(guard_pos + d * 0.002, s, u, 0.032, 0.062, 6),
		U.ellipse_ring(guard_pos + d * 0.028, s, u, 0.028, 0.056, 6),
		U.ellipse_ring(guard_pos + d * 0.088, s, u, 0.016, 0.022, 6),
	]
	U.append_loft(b_trim, ec_rings, [0.0, 0.30, 0.56, 1.0], false, true, true,
		guard_pos - d * 0.034, guard_pos + d * 0.112, gold_bright,
		[gold_dark, gold_bright, gold_main, gold_bright])

	# Twin faceted Gothic medallions on +/- s faces of ecusson + 2 corner rivets
	for fsign_v in [-1.0, 1.0]:
		var fsign: float = fsign_v
		U.append_medallion(b_trim, guard_pos + s * (fsign * 0.028) + d * 0.006,
			s * fsign, d, 0.016, 0.026, 0.010, gold_bright, 4)
		if lod >= U.LOD_HIGH:
			# Raised gilded runic fuller inlay borders framing the ricasso fuller
			var rail_d0 := blade_start + d * 0.048
			var rail_d1 := blade_start + d * (0.148 * blade_len)
			for side_u_v in [-1.0, 1.0]:
				var su_f: float = side_u_v
				var p0 := rail_d0 + s * (fsign * 0.0168) + u * (su_f * 0.016)
				var p1 := rail_d1 + s * (fsign * 0.0156) + u * (su_f * 0.017)
				U.append_bevel_strip(b_trim, p0, p1, 0.0032, 0.0026, gold_bright)
			U.append_rivet_row(b_trim,
				[guard_pos + s * (fsign * 0.026) + u * 0.040, guard_pos + s * (fsign * 0.026) - u * 0.040],
				[s * fsign, s * fsign], 0.0046, 0.0036, 6, gold_bright)

	# 3. Sculpted Leather Rain-Guard Chappe hugging ricasso mouth under languet
	if lod >= U.LOD_WEB:
		var ch_d0 := guard_pos + d * 0.012
		var ch_d1 := blade_start + d * 0.044
		var ch_col := U.col_v(0.72, 0.35, 0.0, 1.0)
		var ch_dark := U.col_v(0.45, 0.12, 0.0, 1.0)
		var ch_rings: Array = [
			U.ellipse_ring(ch_d0, s, u, 0.024, 0.056, 8),
			U.ellipse_ring(ch_d0.lerp(ch_d1, 0.55), s, u, 0.023, 0.058, 8),
			U.ellipse_ring(ch_d1, s, u, 0.018, 0.050, 8),
		]
		U.append_loft(b_leather, ch_rings, [0.0, 0.55, 1.0], true, true, true, null, null,
			ch_col, [ch_dark, ch_col, ch_col])

	# 4. Three Turned Brass Grip Riser Rings (upper ferrule, palm riser, lower riser)
	var r_sides := U.lod_seg(12, 8, lod, 6)
	var riser_specs := [
		[0.118, 0.0225, 0.0265, 0.016, 0.0035],
		[0.004, 0.0225, 0.0272, 0.015, 0.0042],
		[-0.078, 0.0210, 0.0252, 0.014, 0.0038],
	]
	for rs in riser_specs:
		var rc := o + d * float(rs[0])
		var rx := float(rs[1])
		var rz := float(rs[2])
		var hh := float(rs[3]) * 0.5
		var bd := float(rs[4])
		if lod >= U.LOD_HIGH:
			var tr_rings: Array = [
				U.ellipse_ring(rc - d * hh, s, u, rx, rz, r_sides),
				U.ellipse_ring(rc - d * (hh * 0.45), s, u, rx + bd * 0.72, rz + bd * 0.72, r_sides),
				U.ellipse_ring(rc, s, u, rx + bd, rz + bd, r_sides),
				U.ellipse_ring(rc + d * (hh * 0.45), s, u, rx + bd * 0.72, rz + bd * 0.72, r_sides),
				U.ellipse_ring(rc + d * hh, s, u, rx, rz, r_sides),
			]
			U.append_loft(b_trim, tr_rings, [0.0, 0.25, 0.5, 0.75, 1.0], true, true, true, null, null,
				gold_bright, [gold_dark, gold_main, gold_bright, gold_main, gold_dark])
		else:
			var tr_rings2: Array = [
				U.ellipse_ring(rc - d * hh, s, u, rx, rz, r_sides),
				U.ellipse_ring(rc, s, u, rx + bd, rz + bd, r_sides),
				U.ellipse_ring(rc + d * hh, s, u, rx, rz, r_sides),
			]
			U.append_loft(b_trim, tr_rings2, [0.0, 0.5, 1.0], true, true, true, null, null,
				gold_bright, [gold_dark, gold_bright, gold_dark])

	# 5. Faceted Octagonal Gothic Wheel Pommel + Raised Central Medallions + Peen Block
	# Compact clearance (~1.8 cm trimmed) so pommel clears right gauntlet cuff on steep low cleave!
	var pom_neck := o - d * 0.142
	var pom_center := o - d * 0.186
	var wheel_r := 0.041
	var wheel_t := 0.021

	# Tapered pommel ferrule collar connecting grip to wheel
	U.append_loft(b_trim, [
		U.ellipse_ring(pom_neck + d * 0.007, -s, u, 0.0195, 0.0225, 8),
		U.ellipse_ring(pom_neck - d * 0.011, -s, u, 0.023, 0.027, 8),
	], [0.0, 1.0], false, true, true, null, null, gold_main, [gold_dark, gold_main])

	# Octagonal wheel disc extruded along +/- s axis (wheel axis = s; ax_x = u, ax_y = s, ax_z = u x s = -d)
	var ax_wx := u
	var ax_wz := u.cross(s).normalized() # == -d
	var w_sides := 8
	var w_rings: Array = [
		U.ellipse_ring(pom_center - s * wheel_t, ax_wx, ax_wz, wheel_r * 0.74, wheel_r * 0.74, w_sides, PI / 8.0),
		U.ellipse_ring(pom_center - s * (wheel_t * 0.56), ax_wx, ax_wz, wheel_r, wheel_r, w_sides, PI / 8.0),
		U.ellipse_ring(pom_center + s * (wheel_t * 0.56), ax_wx, ax_wz, wheel_r, wheel_r, w_sides, PI / 8.0),
		U.ellipse_ring(pom_center + s * wheel_t, ax_wx, ax_wz, wheel_r * 0.74, wheel_r * 0.74, w_sides, PI / 8.0),
	]
	U.append_loft(b_trim, w_rings, [0.0, 0.30, 0.70, 1.0], false, true, true, null, null,
		gold_main, [gold_dark, gold_bright, gold_bright, gold_dark])

	# Raised central Gothic octagonal medallions on both +s and -s wheel faces
	if lod >= U.LOD_WEB:
		for fsign_v in [-1.0, 1.0]:
			var fsign: float = fsign_v
			U.append_medallion(b_trim, pom_center + s * (fsign * (wheel_t + 0.002)),
				s * fsign, d, 0.020, 0.020, 0.010, gold_bright, 8 if lod >= U.LOD_HIGH else 6)

	# Faceted Gothic peen block capping the tail of the pommel
	var peen_base := pom_center - d * (wheel_r * 0.90)
	U.append_loft(b_trim, [
		U.ellipse_ring(peen_base, -s, u, 0.012, 0.013, 4, PI * 0.25),
		U.ellipse_ring(peen_base - d * 0.010, -s, u, 0.009, 0.010, 4, PI * 0.25),
	], [0.0, 0.7], false, true, true, null, peen_base - d * 0.019, gold_bright)


static func _append_enemy_weapon_fittings(
	b_trim: Dictionary,
	b_iron: Dictionary,
	sf: Dictionary,
	lod: int
) -> void:
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]
	var blade_start: Vector3 = sf["blade_start"]
	var blade_len: float = sf["blade_len"]

	var guard_pos := o + d * 0.145
	var quillon_span := 0.255
	var q_segs := 10 if lod >= U.LOD_HIGH else (5 if lod == U.LOD_WEB else 3)
	var q_sides := 8 if lod >= U.LOD_HIGH else 4

	var brz_main := U.col_v(0.92, 0.58, 0.85, 1.0)
	var brz_bright := U.col_v(1.00, 0.88, 0.95, 1.0)
	var brz_dark := U.col_v(0.46, 0.16, 0.50, 1.0)
	var iron_dark := U.col_v(0.55, 0.28, 0.0, 1.0)
	var iron_edge := U.col_v(0.92, 0.76, 0.0, 1.0)

	# 1. Sweeping Horned / Bat-Wing Crucible Crossguard Quillons
	for qside_v in [-1.0, 1.0]:
		var qside: float = qside_v
		var rings: Array = []
		var uv_vs: Array[float] = []
		var rcols: Array = []
		var tip_c := guard_pos
		var tip_tang := u * qside
		var mid_c := guard_pos

		for k in range(q_segs + 1):
			var t := float(k) / float(q_segs)
			# Sweeping bat-wing arch: dips back slightly then hooks sharply forward into horned tips
			var sweep := -sin(t * PI) * 0.024 + pow(t, 1.85) * 0.105
			var q_c := guard_pos + u * (qside * t * quillon_span) + d * sweep
			# Bat-wing web swell around mid-span (t = 0.55)
			var wing_bulge := sin(t * PI) * 0.015
			var w_d := lerpf(0.036, 0.012, t) + wing_bulge
			var w_s := lerpf(0.028, 0.010, t) + wing_bulge * 0.35

			var tang := (u * qside * quillon_span + d * (-cos(t * PI) * PI * 0.024 + 1.85 * pow(maxf(0.01, t), 0.85) * 0.105)).normalized()
			var ax_x := (d - tang * tang.dot(d)).normalized()
			var ax_z := ax_x.cross(tang).normalized()
			rings.append(U.ellipse_ring(q_c, ax_x, ax_z, w_d, w_s, q_sides))
			uv_vs.append(t)
			rcols.append(brz_bright if t > 0.72 else brz_main)
			if k == q_segs:
				tip_c = q_c
				tip_tang = tang
			if k == int(q_segs / 2):
				mid_c = q_c

		var horn_apex := tip_c + (tip_tang * 0.55 + d * 0.85).normalized() * 0.048
		U.append_loft(b_trim, rings, uv_vs, lod >= U.LOD_HIGH, true, true, null, horn_apex, brz_main, rcols)

		# Secondary downward/backward bat-wing barb claw spur on each quillon
		if lod >= U.LOD_WEB:
			var barb_dir := (u * (qside * 0.62) - d * 0.78).normalized()
			var bx := (s - barb_dir * barb_dir.dot(s)).normalized()
			var bz := bx.cross(barb_dir).normalized()
			var b0 := mid_c - d * 0.010
			U.append_loft(b_trim, [
				U.ellipse_ring(b0, bx, bz, 0.012, 0.018, 4),
				U.ellipse_ring(b0 + barb_dir * 0.038, bx, bz, 0.007, 0.010, 4),
			], [0.0, 0.65], false, true, true, null, b0 + barb_dir * 0.072, brz_bright)

	# 2. Heavy Blackened-Iron Guard Block + Embossed Bronze Crucible Sunburst Boss & Horned Languet
	var gb_sides := 8 if lod >= U.LOD_HIGH else 6
	var gb_rings: Array = [
		U.ellipse_ring(guard_pos - d * 0.032, s, u, 0.030, 0.056, gb_sides),
		U.ellipse_ring(guard_pos + d * 0.014, s, u, 0.036, 0.074, gb_sides),
		U.ellipse_ring(guard_pos + d * 0.112, s, u, 0.020, 0.028, gb_sides),
	]
	U.append_loft(b_iron, gb_rings, [0.0, 0.38, 1.0], lod >= U.LOD_HIGH, true, true,
		guard_pos - d * 0.042, guard_pos + d * 0.142, iron_edge, [iron_dark, iron_edge, iron_edge])

	# Central embossed Crucible sunburst boss on both +s and -s guard faces
	for fsign_v in [-1.0, 1.0]:
		var fsign: float = fsign_v
		var boss_c := guard_pos + s * (fsign * 0.033) + d * 0.008
		U.append_medallion(b_trim, boss_c, s * fsign, d, 0.024, 0.026, 0.014, brz_bright, 12 if lod >= U.LOD_HIGH else 6)
		if lod >= U.LOD_HIGH:
			# 8 radiating Crucible sunburst rays around the guard boss
			for ri in 8:
				var ang := float(ri) / 8.0 * TAU
				var ray_dir := (d * cos(ang) + u * sin(ang)).normalized()
				var p0 := boss_c + ray_dir * 0.016 - s * (fsign * 0.002)
				var p1 := boss_c + ray_dir * (0.044 if (ri % 2 == 0) else 0.034) - s * (fsign * 0.006)
				U.append_bevel_strip(b_trim, p0, p1, 0.0042, 0.0036, brz_bright)

	# 3. Flared Twin Spiked Parrying Lugs with Domed Bronze Rivets on Ricasso
	var lug_base_d := blade_start + d * (0.200 * blade_len)
	for side_u_v in [-1.0, 1.0]:
		var su_f: float = side_u_v
		# Swept bronze parrying spike projecting from the flared ricasso shoulder
		var lug_root := lug_base_d + u * (su_f * 0.088)
		var lug_dir := (u * (su_f * 0.72) + d * 0.69).normalized()
		var lx := (s - lug_dir * lug_dir.dot(s)).normalized()
		var lz := lx.cross(lug_dir).normalized()
		var lug_len := 0.056 if lod >= U.LOD_WEB else 0.044
		U.append_loft(b_trim, [
			U.ellipse_ring(lug_root - lug_dir * 0.010, lx, lz, 0.015, 0.019, 4),
			U.ellipse_ring(lug_root + lug_dir * (lug_len * 0.55), lx, lz, 0.009, 0.012, 4),
		], [0.0, 0.6], false, true, true, null, lug_root + lug_dir * lug_len, brz_bright)

		# Forged beveled diamond-chamfered iron clamping bolster collar + domed bronze rivets
		if lod >= U.LOD_WEB:
			var clamp_c := lug_base_d + u * (su_f * 0.056)
			# Tapered forged Gothic bolster fairing smoothly into ricasso & swept bronze spike
			# Advancing along +d: right-handed requires ax_x x d == ax_z -> s x d == +u!
			var bol_rings: Array = [
				U.ellipse_ring(clamp_c - d * 0.032, s, u, 0.012, 0.013, 6),
				U.ellipse_ring(clamp_c - d * 0.014, s, u, 0.021, 0.022, 6),
				U.ellipse_ring(clamp_c + d * 0.014, s, u, 0.021, 0.024, 6),
				U.ellipse_ring(clamp_c + d * 0.034, s, u, 0.011, 0.014, 6),
			]
			U.append_loft(b_iron, bol_rings, [0.0, 0.30, 0.70, 1.0], false, true, true,
				clamp_c - d * 0.044, clamp_c + d * 0.046, iron_edge,
				[iron_dark, iron_edge, iron_edge, iron_dark])
			if lod >= U.LOD_HIGH:
				var riv_pts: Array = []
				var riv_nrms: Array = []
				for fsign_v in [-1.0, 1.0]:
					var fs: float = fsign_v
					riv_pts.append(clamp_c + s * (fs * 0.0205) + d * 0.010)
					riv_nrms.append(s * fs)
					riv_pts.append(clamp_c + s * (fs * 0.0205) - d * 0.010)
					riv_nrms.append(s * fs)
				U.append_rivet_row(b_trim, riv_pts, riv_nrms, 0.0048, 0.0040, 6, brz_bright)

	# 4. Heavy Dark Iron Grip Spacer Rings with Bronze Accent Bands
	var r_sides := U.lod_seg(10, 8, lod, 6)
	var spacer_ds := [0.114, 0.006, -0.086]
	for sd_v in spacer_ds:
		var rc := o + d * float(sd_v)
		U.append_loft(b_iron, [
			U.ellipse_ring(rc - d * 0.010, s, u, 0.0235, 0.0285, r_sides),
			U.ellipse_ring(rc, s, u, 0.0270, 0.0320, r_sides),
			U.ellipse_ring(rc + d * 0.010, s, u, 0.0235, 0.0285, r_sides),
		], [0.0, 0.5, 1.0], false, true, true, null, null, iron_edge, [iron_dark, iron_edge, iron_dark])
		if lod >= U.LOD_HIGH:
			U.append_loft(b_trim, [
				U.ellipse_ring(rc - d * 0.003, s, u, 0.0278, 0.0328, r_sides),
				U.ellipse_ring(rc + d * 0.003, s, u, 0.0278, 0.0328, r_sides),
			], [0.0, 1.0], false, true, true, null, null, brz_bright)

	# 5. Brutal Flanged Spiked Mace-Pommel (trimmed ~2 cm for clean gauntlet cuff clearance)
	var pom_start := o - d * 0.152
	var pom_mid := o - d * 0.200
	var pom_end := o - d * 0.238
	var pom_tip := o - d * 0.282

	# Heavy smooth-turned iron mace core (advancing along -d; (-s) x (-d) == +u)
	var pom_sides := 12 if lod >= U.LOD_HIGH else 6
	U.append_loft(b_iron, [
		U.ellipse_ring(pom_start, -s, u, 0.024, 0.026, pom_sides),
		U.ellipse_ring(pom_mid, -s, u, 0.040, 0.040, pom_sides),
		U.ellipse_ring(pom_end, -s, u, 0.024, 0.024, pom_sides),
	], [0.0, 0.55, 1.0], lod >= U.LOD_HIGH, true, true, pom_start + d * 0.008, pom_tip, iron_edge,
		[iron_dark, iron_edge, iron_edge])

	# 6 radial forged bronze mace flanges (4 at web/ghost LOD)
	var n_flanges := 6 if lod >= U.LOD_HIGH else 4
	for fi in n_flanges:
		var ang := float(fi) / float(n_flanges) * TAU
		var rad_dir := (s * cos(ang) + u * sin(ang)).normalized()
		# Advancing outward along +rad_dir with right-handed frame (ax_x = -d, ax_z = ax_x x rad_dir)
		var ax_x := -d
		var ax_z := ax_x.cross(rad_dir).normalized()
		var f_base := pom_mid + rad_dir * 0.026
		var f_out := pom_mid + rad_dir * 0.056
		var f_tip := pom_mid + rad_dir * 0.068 - d * 0.008
		U.append_loft(b_trim, [
			U.ellipse_ring(f_base, ax_x, ax_z, 0.036, 0.009, 4),
			U.ellipse_ring(f_out, ax_x, ax_z, 0.024, 0.0045, 4),
		], [0.0, 0.72], false, true, true, null, f_tip, brz_bright, [brz_dark, brz_bright])


# ==============================================================================
# 4. Public API: Gothic Heater Shield & Crucible Greatshield (HeaterShield Local)
# ==============================================================================

static func shield_node_transform(is_enemy: bool) -> Transform3D:
	# Mounts HeaterShield cleanly outside the left forearm, elbow couter & pauldron
	# across all combat stances (_e_guard, _e_brace, _p_shield_brace, _p_parry_deflect):
	# - Spins sh_up forward along forearm to counter-rotate elbow/shoulder guard flexion
	#   so the shield stands heroically upright facing the opponent instead of slicing back
	#   through the left pauldron.
	# - Offsets center outward along sh_out & forward toward the hand so the back enarmes
	#   wrap snugly around the left forearm while the steel plate & rim stay strictly clear.
	# - Applied directly to HeaterShield.transform so demo3d.gd & declip_3d.gd stay 1:1 synced!
	var sf := U.shield_frame(is_enemy)
	var c: Vector3 = sf["center"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var spin_deg := 82.0 if is_enemy else 88.0
	var yaw_deg := -22.0 if is_enemy else -24.0
	var tilt_deg := 15.0 if is_enemy else 18.0
	var shift_out := 0.092 if is_enemy else 0.114
	var shift_up := -0.040
	var shift_lat := 0.115 if is_enemy else 0.122
	var b_spin := Basis(sh_out, deg_to_rad(spin_deg))
	var b_yaw := Basis(sh_up, deg_to_rad(yaw_deg))
	var b_tilt := Basis(sh_lat, deg_to_rad(tilt_deg))
	var rot_b := b_spin * b_yaw * b_tilt
	var new_c := c + sh_out * shift_out + sh_up * shift_up + sh_lat * shift_lat
	return Transform3D(rot_b, new_c - rot_b * c)


static func append_shield_geo(
	buckets: Dictionary,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	var sf := U.shield_frame(is_enemy)
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_leather: Dictionary = buckets["leather"] if buckets.has("leather") else b_iron

	# 1. Main compound-curved watertight beveled shield plate (front + back + beveled rim)
	_append_sculpted_shield_plate(b_iron, sf, is_enemy, lod)

	# 2. Rolled metallic perimeter molding frame + domed rim rivets
	_append_shield_perimeter_frame(b_trim, sf, is_enemy, lod)

	# 3. Embossed heraldic relief & umbo boss (Caster Gothic Cross+Fleur-de-Lis vs Enemy Crucible Sunburst)
	if is_enemy:
		_append_enemy_shield_heraldry(b_trim, b_iron, sf, lod)
	else:
		_append_caster_shield_heraldry(b_trim, sf, lod)

	# 4. Back-face leather/wood lining pad, forearm enarmes, iron grip bar & buckles
	_append_shield_back_harness(b_leather, b_iron, b_trim, sf, is_enemy, lod)


# --- Shield Parametric Surface Evaluators (strictly within SHIELD_HALF_EXTENTS) ---

static func _shield_eval_front(
	sf: Dictionary,
	v: float,
	u_lat: float,
	is_enemy: bool,
	with_notches: bool = true,
	out_extra: float = 0.0
) -> Vector3:
	var center: Vector3 = sf["center"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var half_h: float = sf["half_h"]
	var full_w: float = sf["width"]
	var thick: float = sf["thick"]
	var curve_d: float = sf["curve_d"]
	var keel: float = sf["keel"]
	var sc: float = sf["scale"]

	var vc := clampf(v, 0.0, 1.0)
	var uc := clampf(u_lat, -1.0, 1.0)
	var au := absf(uc)

	# Vertical profile (jagged Gothic crown + barbed upper corners on Enemy Crucible Greatshield)
	var y_loc := lerpf(-half_h * 0.94, half_h, vc)
	if is_enemy:
		# Jagged crown top profile + barbed flared upper cheeks (strictly <= 0.432 < 0.44)
		var top_w := smoothstep(0.76, 1.0, vc)
		var crown_peak := exp(-pow(au * 3.8, 2.0)) * 0.030 * sc
		var crown_dip := -exp(-pow((au - 0.50) * 4.5, 2.0)) * 0.018 * sc
		var corner_barb := smoothstep(0.76, 1.0, au) * 0.032 * sc
		y_loc += top_w * (crown_peak + crown_dip + corner_barb)
	else:
		# Noble subtle arched top crown on Caster Heater Shield
		var top_w := smoothstep(0.84, 1.0, vc)
		y_loc += top_w * (1.0 - au * au) * 0.014 * sc

	# Width profile
	var hw := U.shield_half_width(vc, full_w)
	if vc < 0.04:
		# Crisp chiseled bottom point
		hw = maxf(0.012 * sc, hw * 0.55)
	if is_enemy:
		# Barbed outward flare at top corners (strictly <= 0.29 < 0.32)
		var barb_w := smoothstep(0.82, 1.0, vc) * 0.032 * sc
		hw += barb_w

	# Subtle battle-wear edge notches along outer rim
	var notch_in := 0.0
	if with_notches and au > 0.78:
		var edge_f := smoothstep(0.78, 1.0, au)
		if is_enemy:
			if uc < 0.0:
				notch_in += exp(-pow((vc - 0.72) * 28.0, 2.0)) * 0.014 * edge_f
				notch_in += exp(-pow((vc - 0.36) * 26.0, 2.0)) * 0.011 * edge_f
			else:
				notch_in += exp(-pow((vc - 0.54) * 28.0, 2.0)) * 0.015 * edge_f
		else:
			if uc < 0.0:
				notch_in += exp(-pow((vc - 0.68) * 32.0, 2.0)) * 0.008 * edge_f
			else:
				notch_in += exp(-pow((vc - 0.42) * 32.0, 2.0)) * 0.007 * edge_f
	var lat_coord := uc * maxf(0.006, hw - notch_in)

	# Compound curvature (horizontal cylindrical wrap + subtle vertical camber + sharp vertical keel)
	# Gentler outer-flank wrap keeps back rim compact and clear of elbow couter & pauldron lames,
	# while staying strictly inside SHIELD_HALF_EXTENTS <= (0.32, 0.44, 0.08).
	var center_bias := 0.006 if is_enemy else 0.004
	var wrap := -curve_d * (au * au) * (0.78 if is_enemy else 0.74)
	var v_camber := sin(vc * PI) * (0.009 * sc)
	var keel_profile := keel * pow(maxf(0.0, 1.0 - au), 1.35) * (0.35 + 0.65 * sin(vc * PI))
	var out_coord := center_bias + thick * 0.48 + keel_profile + v_camber + wrap + out_extra

	lat_coord = clampf(lat_coord, -SHIELD_MAX_LAT, SHIELD_MAX_LAT)
	y_loc = clampf(y_loc, -SHIELD_MAX_UP, SHIELD_MAX_UP)
	out_coord = clampf(out_coord, -SHIELD_MAX_OUT, SHIELD_MAX_OUT)
	return center + sh_up * y_loc + sh_lat * lat_coord + sh_out * out_coord


static func _shield_eval_back(
	sf: Dictionary,
	v: float,
	u_lat: float,
	is_enemy: bool,
	with_notches: bool = true,
	back_extra: float = 0.0
) -> Vector3:
	var p_front := _shield_eval_front(sf, v, u_lat, is_enemy, with_notches, 0.0)
	var center: Vector3 = sf["center"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var thick: float = sf["thick"]
	var keel: float = sf["keel"]
	var au := absf(clampf(u_lat, -1.0, 1.0))

	# Rim thickens slightly into a solid forged plate edge while keeping extreme outer back inside -0.074
	var rel := p_front - center
	var lat_c := rel.dot(sh_lat)
	var up_c := rel.dot(sh_up)
	var front_out := rel.dot(sh_out)

	var local_thick := lerpf(thick * 0.92 + keel * 0.55, thick * 0.62, au)
	var back_out := clampf(front_out - local_thick - back_extra, -SHIELD_MAX_OUT + 0.003, front_out - 0.008)
	return center + sh_up * up_c + sh_lat * lat_c + sh_out * back_out


static func _shield_eval_normal(sf: Dictionary, v: float, u_lat: float, is_enemy: bool) -> Vector3:
	var eps := 0.025
	var u0 := clampf(u_lat - eps, -1.0, 1.0)
	var u1 := clampf(u_lat + eps, -1.0, 1.0)
	var v0 := clampf(v - eps, 0.0, 1.0)
	var v1 := clampf(v + eps, 0.0, 1.0)
	var du := _shield_eval_front(sf, v, u1, is_enemy, false) - _shield_eval_front(sf, v, u0, is_enemy, false)
	var dv := _shield_eval_front(sf, v1, u_lat, is_enemy, false) - _shield_eval_front(sf, v0, u_lat, is_enemy, false)
	var n := dv.cross(du)
	if n.length_squared() < 1e-10:
		return sf["out"]
	n = n.normalized()
	if n.dot(sf["out"] as Vector3) < 0.0:
		n = -n
	return n


static func _append_sculpted_shield_plate(
	b_iron: Dictionary,
	sf: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	# Watertight compound-curved Gothic shield plate with crisp split-normal central keel,
	# dark recessed AO behind rim & cross/umbo, bright burnished keel & bevel edge-wear.
	var half_cols := 6 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 3)
	var n_rows := 13 if lod >= U.LOD_HIGH else (9 if lod == U.LOD_WEB else 7)
	var n_cols := half_cols * 2 + 1 # odd so column `half_cols` sits dead-on u_lat = 0.0 keel!
	var use_notches := lod >= U.LOD_WEB

	var front_grid: Array = []
	var back_grid: Array = []
	var front_cols: Array = []
	var back_cols: Array = []

	for r in n_rows:
		var v := float(r) / float(n_rows - 1)
		var frow := PackedVector3Array()
		var brow := PackedVector3Array()
		var fcol_r := PackedColorArray()
		var bcol_r := PackedColorArray()
		frow.resize(n_cols)
		brow.resize(n_cols)
		fcol_r.resize(n_cols)
		bcol_r.resize(n_cols)
		for c in n_cols:
			var u_lat := (float(c) / float(n_cols - 1)) * 2.0 - 1.0
			var au := absf(u_lat)
			frow[c] = _shield_eval_front(sf, v, u_lat, is_enemy, use_notches, 0.0)
			brow[c] = _shield_eval_back(sf, v, u_lat, is_enemy, use_notches, 0.0)

			# Baked front vertex AO & wear: bright keel & outer bevel; darker behind rim & boss
			var rim_ao := lerpf(1.0, 0.58, smoothstep(0.82, 1.0, au))
			rim_ao *= lerpf(1.0, 0.64, smoothstep(0.90, 1.0, v)) * lerpf(0.68, 1.0, smoothstep(0.0, 0.10, v))
			var boss_v := 0.58 if is_enemy else 0.62
			var boss_d := Vector2(u_lat * 0.9, (v - boss_v) * 1.4).length()
			var boss_ao := lerpf(0.48, 1.0, smoothstep(0.08, 0.30, boss_d))
			var keel_wear := pow(maxf(0.0, 1.0 - au * 3.0), 2.0) * 0.85
			var rim_wear := smoothstep(0.88, 1.0, au) * 0.52
			var ao_f := clampf(rim_ao * boss_ao, 0.38, 1.0)
			var wear_f := clampf(maxf(keel_wear, rim_wear), 0.0, 1.0)
			fcol_r[c] = U.col_v(ao_f, wear_f, 0.0, 1.0)
			bcol_r[c] = U.col_v(0.46 + 0.14 * au, 0.08, 0.0, 1.0)
		front_grid.append(frow)
		back_grid.append(brow)
		front_cols.append(fcol_r)
		back_cols.append(bcol_r)

	# Emit front face as TWO crisp halves meeting at column `half_cols` so the central keel
	# maintains a sharp specular ridge crease instead of blurring smooth normals across the keel!
	_emit_shield_face_half(b_iron, front_grid, front_cols, 0, half_cols, n_rows, n_cols, false)
	_emit_shield_face_half(b_iron, front_grid, front_cols, half_cols, n_cols - 1, n_rows, n_cols, false)

	# Emit smooth concave back face (flipped winding so outward normal faces -sh_out)
	_emit_shield_face_half(b_iron, back_grid, back_cols, 0, n_cols - 1, n_rows, n_cols, true)

	# Stitch watertight beveled perimeter rim quads (all 4 borders, guaranteed CW outward!)
	var rim_c := U.col_v(0.84, 0.72, 0.15, 1.0)
	var inv_r := 1.0 / float(n_rows - 1)
	var inv_c := 1.0 / float(n_cols - 1)

	# Bottom border (r = 0)
	var f_bot: PackedVector3Array = front_grid[0]
	var b_bot: PackedVector3Array = back_grid[0]
	for c in range(n_cols - 1):
		var u0 := float(c) * inv_c
		var u1 := float(c + 1) * inv_c
		U.push_flat_quad(b_iron, f_bot[c], b_bot[c], b_bot[c + 1], f_bot[c + 1],
			Vector2(u0, 0.0), Vector2(u0, 0.08), Vector2(u1, 0.08), Vector2(u1, 0.0), rim_c)

	# Top border (r = n_rows - 1)
	var f_top: PackedVector3Array = front_grid[n_rows - 1]
	var b_top: PackedVector3Array = back_grid[n_rows - 1]
	for c in range(n_cols - 1):
		var u0 := float(c) * inv_c
		var u1 := float(c + 1) * inv_c
		U.push_flat_quad(b_iron, f_top[c], f_top[c + 1], b_top[c + 1], b_top[c],
			Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.92), Vector2(u0, 0.92), rim_c)

	# Left flank (c = 0)
	for r in range(n_rows - 1):
		var f0: Vector3 = (front_grid[r] as PackedVector3Array)[0]
		var f1: Vector3 = (front_grid[r + 1] as PackedVector3Array)[0]
		var bk0: Vector3 = (back_grid[r] as PackedVector3Array)[0]
		var bk1: Vector3 = (back_grid[r + 1] as PackedVector3Array)[0]
		var v0 := float(r) * inv_r
		var v1 := float(r + 1) * inv_r
		U.push_flat_quad(b_iron, f0, f1, bk1, bk0,
			Vector2(0.0, v0), Vector2(0.0, v1), Vector2(0.08, v1), Vector2(0.08, v0), rim_c)

	# Right flank (c = n_cols - 1)
	var last_c := n_cols - 1
	for r in range(n_rows - 1):
		var f0: Vector3 = (front_grid[r] as PackedVector3Array)[last_c]
		var f1: Vector3 = (front_grid[r + 1] as PackedVector3Array)[last_c]
		var bk0: Vector3 = (back_grid[r] as PackedVector3Array)[last_c]
		var bk1: Vector3 = (back_grid[r + 1] as PackedVector3Array)[last_c]
		var v0 := float(r) * inv_r
		var v1 := float(r + 1) * inv_r
		U.push_flat_quad(b_iron, f0, bk0, bk1, f1,
			Vector2(1.0, v0), Vector2(0.92, v0), Vector2(0.92, v1), Vector2(1.0, v1), rim_c)


static func _emit_shield_face_half(
	b: Dictionary,
	grid: Array,
	col_grid: Array,
	c_start: int,
	c_end: int,
	n_rows: int,
	total_cols: int,
	flip_winding: bool
) -> void:
	var sub_c := c_end - c_start + 1
	if sub_c < 2 or n_rows < 2:
		return

	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]

	var v_base := verts.size()
	var v_cnt := n_rows * sub_c
	verts.resize(v_base + v_cnt)
	norms.resize(v_base + v_cnt)
	uvs.resize(v_base + v_cnt)
	cols.resize(v_base + v_cnt)

	var inv_r := 1.0 / float(n_rows - 1)
	var inv_tc := 1.0 / float(total_cols - 1)

	for r in n_rows:
		var prow: PackedVector3Array = grid[r]
		var crow: PackedColorArray = col_grid[r]
		var vv := float(r) * inv_r
		var roff := v_base + r * sub_c
		for lc in sub_c:
			var gc := c_start + lc
			verts[roff + lc] = prow[gc]
			norms[roff + lc] = Vector3.ZERO
			uvs[roff + lc] = Vector2(float(gc) * inv_tc, vv)
			cols[roff + lc] = crow[gc]

	var tri_start := indices.size()
	for r in range(n_rows - 1):
		var r0 := v_base + r * sub_c
		var r1 := v_base + (r + 1) * sub_c
		for lc in range(sub_c - 1):
			var oa := r0 + lc
			var ob := oa + 1
			var oc := r1 + lc
			var od := oc + 1
			if not flip_winding:
				if (verts[oc] - verts[oa]).cross(verts[ob] - verts[oa]).length_squared() > 1e-12:
					indices.append(oa); indices.append(ob); indices.append(oc)
				if (verts[oc] - verts[ob]).cross(verts[od] - verts[ob]).length_squared() > 1e-12:
					indices.append(ob); indices.append(od); indices.append(oc)
			else:
				if (verts[ob] - verts[oa]).cross(verts[oc] - verts[oa]).length_squared() > 1e-12:
					indices.append(oa); indices.append(oc); indices.append(ob)
				if (verts[od] - verts[ob]).cross(verts[oc] - verts[ob]).length_squared() > 1e-12:
					indices.append(ob); indices.append(oc); indices.append(od)

	# Smooth area-weighted normals within this half-panel
	var acc := PackedVector3Array()
	acc.resize(v_cnt)
	for k in v_cnt:
		acc[k] = Vector3.ZERO
	var t := tri_start
	var ic := indices.size()
	while t + 2 < ic:
		var i0 := indices[t]
		var i1 := indices[t + 1]
		var i2 := indices[t + 2]
		var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
		acc[i0 - v_base] += fn
		acc[i1 - v_base] += fn
		acc[i2 - v_base] += fn
		t += 3
	for k in v_cnt:
		var n := acc[k]
		norms[v_base + k] = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP

	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols; b["idx"] = indices


static func _append_shield_surface_rib(
	b: Dictionary,
	sf: Dictionary,
	uv_pts: Array,
	half_w: float,
	half_d: float,
	is_enemy: bool,
	sides: int,
	col: Color,
	taper_ends: bool = true,
	out_lift: float = 0.0025,
	closed_loop: bool = false
) -> void:
	# Sweeps a crisp surface-aligned beveled molding along a shield (v, u_lat) spline!
	var n := uv_pts.size()
	if n < 2:
		return

	var pts: Array[Vector3] = []
	var nrms: Array[Vector3] = []
	pts.resize(n)
	nrms.resize(n)
	for k in n:
		var pair: Vector2 = uv_pts[k]
		pts[k] = _shield_eval_front(sf, pair.x, pair.y, is_enemy, false, out_lift)
		nrms[k] = _shield_eval_normal(sf, pair.x, pair.y, is_enemy)

	var rings: Array = []
	var uv_vs: Array[float] = []
	var rcols: Array = []

	for k in n:
		var p := pts[k]
		var p_prev := pts[(k - 1 + n) % n] if closed_loop else pts[maxi(0, k - 1)]
		var p_next := pts[(k + 1) % n] if closed_loop else pts[mini(n - 1, k + 1)]
		var tang := p_next - p_prev
		if tang.length_squared() < 1e-10:
			continue
		tang = tang.normalized()
		var n_surf := nrms[k]
		var ax_x := tang.cross(n_surf)
		if ax_x.length_squared() < 1e-8:
			ax_x = U.ortho_frame_from_up(tang)[0]
		else:
			ax_x = ax_x.normalized()
		var ax_z := ax_x.cross(tang).normalized() # aligned with +n_surf

		var frac := float(k) / float(maxi(1, n - 1))
		var tap := (0.45 + 0.55 * sin(frac * PI)) if (taper_ends and not closed_loop) else 1.0
		var hw := half_w * tap
		var hd := half_d * tap

		var ring := PackedVector3Array()
		ring.resize(sides)
		var step := TAU / float(sides)
		for i in sides:
			var ang := float(i) * step
			var ca := cos(ang)
			var sa := sin(ang)
			# Flatten back slightly so molding beds firmly into shield without floating
			var z_scale := hd if sa >= 0.0 else hd * 0.55
			var pt_w := p + ax_x * (ca * hw) + ax_z * (sa * z_scale)
			# Clamp extreme out projection strictly within SHIELD_MAX_OUT
			ring[i] = _clamp_shield_point(pt_w, sf)

		rings.append(ring)
		uv_vs.append(frac)
		rcols.append(U.col_v(col.r * (0.88 + 0.12 * tap), col.g, col.b, col.a))

	if closed_loop and rings.size() >= 3:
		rings.append((rings[0] as PackedVector3Array).duplicate())
		uv_vs.append(1.0)
		rcols.append(rcols[0])
		U.append_loft(b, rings, uv_vs, sides >= 6, false, false, null, null, col, rcols)
	else:
		U.append_loft(b, rings, uv_vs, sides >= 6, true, true, null, null, col, rcols)


static func _clamp_shield_point(p: Vector3, sf: Dictionary) -> Vector3:
	var center: Vector3 = sf["center"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var rel := p - center
	var l := clampf(rel.dot(sh_lat), -SHIELD_MAX_LAT, SHIELD_MAX_LAT)
	var u := clampf(rel.dot(sh_up), -SHIELD_MAX_UP, SHIELD_MAX_UP)
	var o := clampf(rel.dot(sh_out), -SHIELD_MAX_OUT, SHIELD_MAX_OUT)
	return center + sh_lat * l + sh_up * u + sh_out * o


static func _append_shield_perimeter_frame(
	b_trim: Dictionary,
	sf: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	var sc: float = sf["scale"]
	var trim_col := U.col_v(0.96, 0.84, 0.90, 1.0)
	var rim_sides := 8 if lod >= U.LOD_HIGH else 4
	var rim_w := (0.0135 if is_enemy else 0.0115) * sc
	var rim_d := (0.0125 if is_enemy else 0.0105) * sc

	# Build closed perimeter (v, u_lat) contour around entire Gothic heater / jagged crown shield
	var perim: Array = []
	var flank_steps := 10 if lod >= U.LOD_HIGH else (6 if lod == U.LOD_WEB else 4)
	var top_steps := 8 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 2)

	# Bottom point -> gentle chamfer -> Right flank up to top-right corner
	perim.append(Vector2(0.0, 0.0))
	perim.append(Vector2(0.03, 0.72))
	for i in range(1, flank_steps + 1):
		var fv := lerpf(0.08, 0.99, float(i - 1) / float(maxi(1, flank_steps - 1)))
		perim.append(Vector2(fv, 0.985))
	# Top brow right -> left (captures jagged crown peaks & dips on Enemy!)
	for i in range(1, top_steps):
		var fu := lerpf(0.96, -0.96, float(i) / float(top_steps))
		perim.append(Vector2(1.0, fu))
	# Top-left corner -> Left flank down -> gentle chamfer toward bottom point
	for i in range(flank_steps):
		var fv := lerpf(0.99, 0.08, float(i) / float(maxi(1, flank_steps - 1)))
		perim.append(Vector2(fv, -0.985))
	perim.append(Vector2(0.03, -0.72))

	_append_shield_surface_rib(b_trim, sf, perim, rim_w, rim_d, is_enemy, rim_sides, trim_col, false, 0.001, true)

	# Domed Rim Rivets (18 on Caster Heater Shield, 20 heavy rivets on Enemy Crucible Greatshield)
	if lod >= U.LOD_WEB:
		var riv_pos: Array = []
		var riv_nrm: Array = []
		var riv_sides := 6 if lod >= U.LOD_HIGH else 4
		var riv_r := (0.0068 if is_enemy else 0.0056) * sc
		var riv_h := (0.0052 if is_enemy else 0.0044) * sc

		var flank_rivs: Array[float] = [0.09, 0.21, 0.33, 0.45, 0.57, 0.69, 0.81, 0.93]
		if not is_enemy:
			flank_rivs = [0.10, 0.24, 0.38, 0.52, 0.66, 0.80, 0.93]
		for rv in flank_rivs:
			for su_v in [-1.0, 1.0]:
				var su_f: float = su_v * 0.86
				riv_pos.append(_shield_eval_front(sf, rv, su_f, is_enemy, false, 0.001))
				riv_nrm.append(_shield_eval_normal(sf, rv, su_f, is_enemy))
		# Top brow rivets (4 rivets across top -> 7*2+4 = 18 caster / 8*2+4 = 20 enemy)
		var top_us: Array[float] = [-0.62, -0.22, 0.22, 0.62]
		for tu in top_us:
			riv_pos.append(_shield_eval_front(sf, 0.93, tu, is_enemy, false, 0.001))
			riv_nrm.append(_shield_eval_normal(sf, 0.93, tu, is_enemy))

		U.append_rivet_row(b_trim, riv_pos, riv_nrm, riv_r, riv_h, riv_sides, U.col_v(0.98, 0.90, 0.72, 1.0))


static func _append_caster_shield_heraldry(
	b_trim: Dictionary,
	sf: Dictionary,
	lod: int
) -> void:
	var sc: float = sf["scale"]
	var gold_col := U.col_v(0.98, 0.82, 0.94, 1.0)
	var gold_bright := U.col_v(1.00, 0.94, 0.96, 1.0)
	var rib_sides := 4
	var boss_v := 0.62

	# 1. Vertical Gothic cross spine rib hugging shield keel
	var v_rib: Array = [
		Vector2(0.08, 0.0), Vector2(0.28, 0.0), Vector2(0.46, 0.0),
		Vector2(boss_v, 0.0), Vector2(0.78, 0.0), Vector2(0.92, 0.0),
	]
	_append_shield_surface_rib(b_trim, sf, v_rib, 0.0125 * sc, 0.0110 * sc, false, rib_sides, gold_col, true, 0.002)

	# 2. Horizontal Gothic cross arm hugging compound wrap at v = 0.62
	var h_rib: Array = [
		Vector2(boss_v, -0.82), Vector2(boss_v, -0.45), Vector2(boss_v, 0.0),
		Vector2(boss_v, 0.45), Vector2(boss_v, 0.82),
	]
	_append_shield_surface_rib(b_trim, sf, h_rib, 0.0115 * sc, 0.0105 * sc, false, rib_sides, gold_col, true, 0.002)

	# 3. Four Embossed Gothic Fleur-de-Lis Finials on Cross Arms (Desktop & Web)
	if lod >= U.LOD_WEB:
		# Top, Bottom, Left, Right fleur-de-lis terminals (scaled for consistent world proportions)
		_append_shield_fleur_de_lis(b_trim, sf, Vector2(0.84, 0.0), Vector2(1.0, 0.0), 0.072, 0.16, gold_bright, lod)
		_append_shield_fleur_de_lis(b_trim, sf, Vector2(0.23, 0.0), Vector2(-1.0, 0.0), 0.080, 0.30, gold_bright, lod)
		_append_shield_fleur_de_lis(b_trim, sf, Vector2(boss_v, -0.68), Vector2(0.0, -1.0), 0.062, 0.17, gold_bright, lod)
		_append_shield_fleur_de_lis(b_trim, sf, Vector2(boss_v, 0.68), Vector2(0.0, 1.0), 0.062, 0.17, gold_bright, lod)

	# 4. Diagonal Gothic quadrant filigree spurs radiating from boss (LOD_HIGH)
	if lod >= U.LOD_HIGH:
		var diag_specs := [
			[Vector2(boss_v + 0.03, 0.07), Vector2(boss_v + 0.11, 0.25), Vector2(boss_v + 0.18, 0.42)],
			[Vector2(boss_v + 0.03, -0.07), Vector2(boss_v + 0.11, -0.25), Vector2(boss_v + 0.18, -0.42)],
			[Vector2(boss_v - 0.04, 0.07), Vector2(boss_v - 0.14, 0.26), Vector2(boss_v - 0.24, 0.40)],
			[Vector2(boss_v - 0.04, -0.07), Vector2(boss_v - 0.14, -0.26), Vector2(boss_v - 0.24, -0.40)],
		]
		for ds in diag_specs:
			_append_shield_surface_rib(b_trim, sf, ds, 0.0068 * sc, 0.0062 * sc, false, 4, gold_col, true, 0.0015)

	# 5. Faceted Octagonal Gold Umbo Boss + Collar Plate + 4 Collar Rivets
	var boss_c := _shield_eval_front(sf, boss_v, 0.0, false, false, 0.002)
	var boss_n := _shield_eval_normal(sf, boss_v, 0.0, false)
	var sh_up: Vector3 = sf["up"]
	var sh_out: Vector3 = sf["out"]
	var center: Vector3 = sf["center"]
	var crown_c := boss_c + boss_n * (0.006 * sc)
	var avail_out := SHIELD_MAX_OUT - (crown_c - center).dot(sh_out) - 0.003
	var boss_h := clampf(0.030 * sc, 0.014, maxf(0.014, avail_out))

	# Base collar flange
	U.append_medallion(b_trim, boss_c, boss_n, sh_up, 0.056 * sc, 0.064 * sc, 0.009 * sc, gold_col, 8)
	# Faceted octagonal gold umbo crown
	U.append_medallion(b_trim, crown_c, boss_n, sh_up,
		0.038 * sc, 0.044 * sc, boss_h, gold_bright, 8)

	if lod >= U.LOD_HIGH:
		var br_pts: Array = []
		var br_nrms: Array = []
		for dpair in [Vector2(0.06, 0.14), Vector2(0.06, -0.14), Vector2(-0.06, 0.14), Vector2(-0.06, -0.14)]:
			var dp: Vector2 = dpair
			br_pts.append(_shield_eval_front(sf, boss_v + dp.x, dp.y, false, false, 0.005))
			br_nrms.append(_shield_eval_normal(sf, boss_v + dp.x, dp.y, false))
		U.append_rivet_row(b_trim, br_pts, br_nrms, 0.0046 * sc, 0.0038 * sc, 6, gold_bright)


static func _append_shield_fleur_de_lis(
	b_trim: Dictionary,
	sf: Dictionary,
	base_vu: Vector2,
	dir_vu: Vector2,
	dv_len: float,
	du_span: float,
	col: Color,
	lod: int
) -> void:
	# Sculpted 3-petal Gothic fleur-de-lis in shield (v, u_lat) parametric space
	var sc: float = sf["scale"]
	var perp_vu := Vector2(-dir_vu.y, dir_vu.x)
	var is_horiz := absf(dir_vu.y) > absf(dir_vu.x)
	var step_main := Vector2(dir_vu.x * dv_len, dir_vu.y * du_span)
	var step_side := Vector2(perp_vu.x * (dv_len * 0.62), perp_vu.y * (du_span * 0.78))
	if is_horiz:
		step_main = Vector2(0.0, dir_vu.y * du_span)
		step_side = Vector2(dv_len * 0.85, 0.0)

	# Central spear petal
	var c_pts: Array = [
		base_vu,
		base_vu + step_main * 0.55,
		base_vu + step_main,
	]
	_append_shield_surface_rib(b_trim, sf, c_pts, 0.0085 * sc, 0.0075 * sc, false, 4, col, true, 0.0025)

	# Twin outward-curling side petals (smooth monotonic arc so zero quads twist on tight bends)
	for sgn_v in [-1.0, 1.0]:
		var sgn: float = sgn_v
		var p_pts: Array = [
			base_vu + step_main * 0.14,
			base_vu + step_main * 0.48 + step_side * (sgn * 0.58),
			base_vu + step_main * 0.78 + step_side * (sgn * 1.04),
		]
		if lod >= U.LOD_HIGH:
			p_pts.append(base_vu + step_main * 0.86 + step_side * (sgn * 1.32))
		_append_shield_surface_rib(b_trim, sf, p_pts, 0.0064 * sc, 0.0058 * sc, false, 4, col, true, 0.0022)

	# Horizontal collar bar binding the fleur-de-lis base
	if lod >= U.LOD_HIGH:
		var bar_pts: Array = [
			base_vu + step_main * 0.16 - step_side * 0.52,
			base_vu + step_main * 0.16 + step_side * 0.52,
		]
		_append_shield_surface_rib(b_trim, sf, bar_pts, 0.0058 * sc, 0.0056 * sc, false, 4, col, false, 0.003)


static func _append_enemy_shield_heraldry(
	b_trim: Dictionary,
	b_iron: Dictionary,
	sf: Dictionary,
	lod: int
) -> void:
	var sc: float = sf["scale"]
	var brz_col := U.col_v(0.95, 0.72, 0.92, 1.0)
	var brz_bright := U.col_v(1.00, 0.90, 0.96, 1.0)
	var iron_dark := U.col_v(0.56, 0.36, 0.0, 1.0)
	var boss_v := 0.58

	# 1. Forged Bronze Crucible Tree / Sunburst Central Trunk & Crown Branches
	var trunk: Array = [
		Vector2(0.06, 0.0), Vector2(0.24, 0.0), Vector2(0.42, 0.0),
		Vector2(boss_v, 0.0), Vector2(0.76, 0.0), Vector2(0.94, 0.0),
	]
	_append_shield_surface_rib(b_trim, sf, trunk, 0.015 * sc, 0.0125 * sc, true, 4, brz_col, true, 0.0025)

	# 2. Radial Crucible Sunburst / Tree Bough Ribs (8 rays desktop, 6 web, 4 ghost)
	var ray_specs := [
		# Upper sweeping boughs toward barbed corners
		[Vector2(boss_v + 0.02, 0.04), Vector2(0.76, 0.42), Vector2(0.93, 0.84)],
		[Vector2(boss_v + 0.02, -0.04), Vector2(0.76, -0.42), Vector2(0.93, -0.84)],
		# Wide lateral sunburst rays
		[Vector2(boss_v, 0.06), Vector2(boss_v + 0.02, 0.48), Vector2(boss_v + 0.01, 0.88)],
		[Vector2(boss_v, -0.06), Vector2(boss_v + 0.02, -0.48), Vector2(boss_v + 0.01, -0.88)],
	]
	if lod >= U.LOD_WEB:
		# Lower diagonal crucible roots sweeping down the shield flanks
		ray_specs.append([Vector2(boss_v - 0.03, 0.05), Vector2(0.40, 0.44), Vector2(0.24, 0.78)])
		ray_specs.append([Vector2(boss_v - 0.03, -0.05), Vector2(0.40, -0.44), Vector2(0.24, -0.78)])
	if lod >= U.LOD_HIGH:
		# Upper inner crown twigs framing the jagged peak
		ray_specs.append([Vector2(boss_v + 0.05, 0.03), Vector2(0.80, 0.22), Vector2(0.92, 0.38)])
		ray_specs.append([Vector2(boss_v + 0.05, -0.03), Vector2(0.80, -0.22), Vector2(0.92, -0.38)])

	for rs in ray_specs:
		_append_shield_surface_rib(b_trim, sf, rs, 0.0105 * sc, 0.0095 * sc, true, 4, brz_bright, true, 0.002)

	# 3. Twin Curved Bronze Crucible Crescent Arcs framing the central sunburst (LOD_HIGH)
	if lod >= U.LOD_HIGH:
		for su_v in [-1.0, 1.0]:
			var sgn: float = su_v
			var arc: Array = []
			for k in 7:
				var th := lerpf(-1.05, 1.05, float(k) / 6.0)
				arc.append(Vector2(boss_v + sin(th) * 0.18, sgn * (0.14 + cos(th) * 0.30)))
			_append_shield_surface_rib(b_trim, sf, arc, 0.0085 * sc, 0.0078 * sc, true, 4, brz_col, true, 0.0018)

	# 4. Prominent Spiked Crucible Umbo Boss (iron bolted base + bronze spiked cone, strictly <= SHIELD_MAX_OUT)
	var boss_c := _shield_eval_front(sf, boss_v, 0.0, true, false, 0.002)
	var boss_n := _shield_eval_normal(sf, boss_v, 0.0, true)
	var sh_up: Vector3 = sf["up"]
	var sh_out: Vector3 = sf["out"]
	var center: Vector3 = sf["center"]
	var avail_out := SHIELD_MAX_OUT - (boss_c - center).dot(sh_out) - 0.002
	var spike_h := clampf(0.033 * sc, 0.018, maxf(0.018, avail_out))

	# Heavy smooth-chased circular iron base flange + sculpted stepped bronze Crucible umbo dome
	U.append_medallion(b_iron, boss_c, boss_n, sh_up, 0.068 * sc, 0.072 * sc, 0.010 * sc, iron_dark, 16 if lod >= U.LOD_HIGH else 8)
	var ax_x := boss_n.cross(sh_up).normalized()
	var ax_z := ax_x.cross(boss_n).normalized()
	var b_sides := 16 if lod >= U.LOD_HIGH else 8
	var r0 := U.ellipse_ring(boss_c + boss_n * (0.005 * sc), ax_x, ax_z, 0.050 * sc, 0.054 * sc, b_sides)
	var r1 := U.ellipse_ring(boss_c + boss_n * (spike_h * 0.28), ax_x, ax_z, 0.042 * sc, 0.045 * sc, b_sides)
	var r2 := U.ellipse_ring(boss_c + boss_n * (spike_h * 0.58), ax_x, ax_z, 0.024 * sc, 0.026 * sc, b_sides)
	var r3 := U.ellipse_ring(boss_c + boss_n * (spike_h * 0.82), ax_x, ax_z, 0.010 * sc, 0.011 * sc, b_sides)
	var spike_apex := _clamp_shield_point(boss_c + boss_n * spike_h, sf)
	U.append_loft(b_trim, [r0, r1, r2, r3], [0.0, 0.28, 0.60, 0.85], true, true, true, null, spike_apex, brz_bright,
		[U.col_v(0.56, 0.28, 0.68, 1.0), brz_col, brz_bright, brz_bright])

	# 8 Bronze boss flange bolts (LOD_HIGH)
	if lod >= U.LOD_HIGH:
		var bolt_pts: Array = []
		var bolt_nrms: Array = []
		for bi in 8:
			var ang := float(bi) / 8.0 * TAU + PI / 8.0
			var bv := boss_v + sin(ang) * 0.072
			var bu := cos(ang) * 0.21
			bolt_pts.append(_shield_eval_front(sf, bv, bu, true, false, 0.008))
			bolt_nrms.append(_shield_eval_normal(sf, bv, bu, true))
		U.append_rivet_row(b_trim, bolt_pts, bolt_nrms, 0.0050 * sc, 0.0042 * sc, 6, brz_bright)


static func _append_shield_back_harness(
	b_leather: Dictionary,
	b_iron: Dictionary,
	b_trim: Dictionary,
	sf: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	# Back-face leather/wood lining pad + twin diagonal forearm enarmes + iron grip bar + buckles!
	# Every vertex stays strictly inside SHIELD_HALF_EXTENTS (out >= -SHIELD_MAX_OUT).
	var sc: float = sf["scale"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]

	var pad_col := U.col_v(0.56, 0.16, 0.0, 1.0)
	var pad_rim := U.col_v(0.40, 0.10, 0.0, 1.0)
	var strap_col := U.col_v(0.68, 0.36, 0.0, 1.0)
	var strap_dark := U.col_v(0.38, 0.10, 0.0, 1.0)
	var iron_col := U.col_v(0.68, 0.45, 0.0, 1.0)
	var bkl_col := U.col_v(0.90, 0.76, 0.70, 1.0)

	# 1. Curved Leather/Wood Back-Face Lining Pad (nested cleanly inside concave backplate)
	if lod >= U.LOD_WEB:
		var pr := 5 if lod >= U.LOD_HIGH else 3
		var pc := 5 if lod >= U.LOD_HIGH else 3
		var pad_grid: Array = []
		for r in pr:
			var v := lerpf(0.18, 0.88, float(r) / float(pr - 1))
			var row := PackedVector3Array()
			row.resize(pc)
			for c in pc:
				var u_lat := lerpf(-0.70, 0.70, float(c) / float(pc - 1))
				row[c] = _shield_eval_back(sf, v, u_lat, is_enemy, false, 0.003)
			pad_grid.append(row)
		# flip_normal=true because back-face pad faces -sh_out!
		U.append_curved_plate(b_leather, pad_grid, 0.007 * sc, 0.002, 0.0, pad_col, pad_rim, strap_dark, true)

	# 2. Enemy Extra: Twin Riveted Horizontal Iron Reinforcing Back Straps
	if is_enemy and lod >= U.LOD_WEB:
		for band_v in [0.36, 0.74]:
			var b_pts: Array = []
			for k in 5:
				var u_l := lerpf(-0.76, 0.76, float(k) / 4.0)
				b_pts.append(_clamp_shield_point(_shield_eval_back(sf, band_v, u_l, true, false, 0.008), sf))
			var b_rings: Array = []
			var b_uvs: Array[float] = []
			for k in b_pts.size():
				var p: Vector3 = b_pts[k]
				var p0: Vector3 = b_pts[maxi(0, k - 1)]
				var p1: Vector3 = b_pts[mini(b_pts.size() - 1, k + 1)]
				var tang := (p1 - p0).normalized()
				var ax_x := sh_up
				var ax_z := ax_x.cross(tang).normalized()
				b_rings.append(U.ellipse_ring(p, ax_x, ax_z, 0.015 * sc, 0.005 * sc, 4))
				b_uvs.append(float(k) / float(b_pts.size() - 1))
			U.append_loft(b_iron, b_rings, b_uvs, false, true, true, null, null, iron_col)

	# 3. Twin Diagonal Leather Forearm Enarme Straps straddling the diagonal forearm path
	# (elbow sits near v≈0.22, u_lat≈-0.55; gauntlet hand sits near v≈0.58, u_lat≈+0.02 in mounted frame)
	var enarme_segs := 6 if lod >= U.LOD_HIGH else 4
	var enarme_specs := [
		[Vector2(0.46, -0.56), Vector2(0.24, -0.02), 0.048 * sc],
		[Vector2(0.62, -0.34), Vector2(0.40, 0.22), 0.046 * sc],
	]
	for es in enarme_specs:
		var vu0: Vector2 = es[0]
		var vu1: Vector2 = es[1]
		var arch_d: float = es[2]
		var s_rings: Array = []
		var s_uvs: Array[float] = []
		var s_cols: Array = []
		var s_pts: Array[Vector3] = []
		for k in range(enarme_segs + 1):
			var t := float(k) / float(enarme_segs)
			var vu := vu0.lerp(vu1, t)
			var lift := 0.007 + sin(t * PI) * arch_d
			var p_raw := _shield_eval_back(sf, vu.x, vu.y, is_enemy, false, lift)
			s_pts.append(_clamp_shield_point(p_raw, sf))
		for k in range(enarme_segs + 1):
			var p := s_pts[k]
			var p0 := s_pts[maxi(0, k - 1)]
			var p1 := s_pts[mini(enarme_segs, k + 1)]
			var tang := (p1 - p0).normalized()
			var ax_x := tang.cross(-sh_out).normalized()
			var ax_z := ax_x.cross(tang).normalized()
			var t := float(k) / float(enarme_segs)
			s_rings.append(U.ellipse_ring(p, ax_x, ax_z, 0.018 * sc, 0.0055 * sc, 4))
			s_uvs.append(t)
			s_cols.append(strap_col if (k > 0 and k < enarme_segs) else strap_dark)
		U.append_loft(b_leather, s_rings, s_uvs, false, true, true, null, null, strap_col, s_cols)

		# Buckles securing each enarme strap anchor on Desktop & Web
		if lod >= U.LOD_WEB:
			var bk_c := _clamp_shield_point(_shield_eval_back(sf, vu0.x, vu0.y, is_enemy, false, 0.012), sf)
			U.append_buckle(b_trim, bk_c, -sh_out, sh_up, 0.032 * sc, 0.026 * sc, 0.008 * sc, bkl_col)

	# 4. Forged Iron Hand Grip Bar + Mounting Staples aligned to left gauntlet grasp (v≈0.58, u_lat≈+0.06)
	var g_bot := _clamp_shield_point(_shield_eval_back(sf, 0.46, 0.24, is_enemy, false, 0.044 * sc), sf)
	var g_top := _clamp_shield_point(_shield_eval_back(sf, 0.68, -0.06, is_enemy, false, 0.044 * sc), sf)
	var g_bot_anchor := _clamp_shield_point(_shield_eval_back(sf, 0.44, 0.26, is_enemy, false, 0.004), sf)
	var g_top_anchor := _clamp_shield_point(_shield_eval_back(sf, 0.70, -0.08, is_enemy, false, 0.004), sf)

	var g_dir := (g_top - g_bot).normalized()
	var g_x := g_dir.cross(-sh_out).normalized()
	var g_z := g_x.cross(g_dir).normalized()
	U.append_basis_cylinder(b_iron, g_bot, g_top, g_dir, g_z, g_x, 0.009 * sc, 0.009 * sc,
		U.lod_seg(8, 6, lod, 6), iron_col, true)

	# Grip mounting brackets connecting iron bar back to shield plate
	if lod >= U.LOD_WEB:
		U.append_bevel_strip(b_iron, g_bot_anchor, g_bot, 0.009 * sc, 0.007 * sc, iron_col)
		U.append_bevel_strip(b_iron, g_top_anchor, g_top, 0.009 * sc, 0.007 * sc, iron_col)
		# Leather grip wrap sleeve around center of iron handle
		var gw0 := g_bot.lerp(g_top, 0.18)
		var gw1 := g_bot.lerp(g_top, 0.82)
		U.append_basis_cylinder(b_leather, gw0, gw1, g_dir, g_z, g_x, 0.0115 * sc, 0.0115 * sc,
			U.lod_seg(8, 6, lod, 6), strap_col, true)
