extends RefCounted

# ==============================================================================
# Pixelfx3D 100x Sculpted Body & Limb Armor Geometry Builder
# ==============================================================================
# Owns all 14 articulated body/limb bones in canonical world rest-pose coordinates
# from knight_geo_utils_3d.gd (U.knight_pose(is_enemy)):
#   pelvis, torso, shoulder_r, shoulder_l, elbow_r, elbow_l, hand_r, hand_l,
#   hip_l, hip_r, knee_l, knee_r, foot_l, foot_r.
#
# Emits into GeoBuckets: iron, trim, mail, leather, cloth (never encodes Web tags).
# Desktop vertex COLOR encodes (r=AO 0.25..1.0, g=bevel/ridge wear, b=filigree, a=1.0).
# Preserves exact declip_3d envelopes:
#   - Foot soles strictly y >= 0.0, sabaton trim y >= 0.025, rowel spurs y >= 0.04 (ankle pivot at y = 0.10)
#   - Torso/pelvis gear strictly inside KNIGHT_RADIUS = 0.44 and clear of cloak/shield
#   - Clean front-pelvis gap between front tassets for cloth-geo's heraldic tabard
# ==============================================================================

const U = preload("res://addons/pixelfx3d/core/knight_geo_utils_3d.gd")


static func append_bone_geo(
	bone_name: String,
	buckets: Dictionary,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	var pose := U.knight_pose(is_enemy)
	match bone_name:
		"pelvis":
			_build_pelvis(buckets, pose, is_enemy, lod)
		"torso":
			_build_torso(buckets, pose, is_enemy, lod)
		"shoulder_r":
			_build_shoulder(buckets, pose, 1.0, is_enemy, lod)
		"shoulder_l":
			_build_shoulder(buckets, pose, -1.0, is_enemy, lod)
		"elbow_r":
			_build_elbow(buckets, pose, 1.0, is_enemy, lod)
		"elbow_l":
			_build_elbow(buckets, pose, -1.0, is_enemy, lod)
		"hand_r":
			_build_hand(buckets, pose, 1.0, is_enemy, lod)
		"hand_l":
			_build_hand(buckets, pose, -1.0, is_enemy, lod)
		"hip_l":
			_build_hip(buckets, pose, -1.0, is_enemy, lod)
		"hip_r":
			_build_hip(buckets, pose, 1.0, is_enemy, lod)
		"knee_l":
			_build_knee(buckets, pose, -1.0, is_enemy, lod)
		"knee_r":
			_build_knee(buckets, pose, 1.0, is_enemy, lod)
		"foot_l":
			_build_foot(buckets, pose, -1.0, is_enemy, lod)
		"foot_r":
			_build_foot(buckets, pose, 1.0, is_enemy, lod)


# ==============================================================================
# 1. TORSO: 24x10 Fluted Gothic Cuirass + Plackart + Gorget + Chains + Hardware
# ==============================================================================

static func _build_torso(buckets: Dictionary, pose: Dictionary, is_enemy: bool, lod: int) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var hy: float = pose["head_y"]
	var shld_l: Vector3 = pose["shld_l"]
	var shld_r: Vector3 = pose["shld_r"]

	# 1a. Sculpted Gothic Fluted Breastplate & Backplate with articulated lower plackart step
	var sides := U.lod_seg(24, 16, lod, 12)
	var v_stations: Array = (
		[0.00, 0.14, 0.28, 0.36, 0.39, 0.50, 0.64, 0.78, 0.90, 1.00]
		if lod >= U.LOD_HIGH else
		[0.00, 0.20, 0.36, 0.40, 0.58, 0.76, 0.90, 1.00]
	)
	var rings: Array = []
	var uv_vs: Array[float] = []
	var per_vert_cols: Array = []

	for vi in v_stations.size():
		var vn: float = float(v_stations[vi])
		# Articulated lower plackart overlap step at vn == 0.36..0.39
		var plackart_step := 0.0
		var ring_ao_mul := 1.0
		var ring_wear_add := 0.0
		if vn <= 0.365:
			plackart_step = 0.009 * smoothstep(0.10, 0.36, vn)
			if absf(vn - 0.36) < 0.015:
				ring_wear_add = 0.55
		elif absf(vn - 0.39) < 0.02:
			ring_ao_mul = 0.56
		elif vn >= 0.96 or vn <= 0.03:
			ring_ao_mul = 0.74

		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(sides)
		rcol.resize(sides)

		for i in sides:
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var back := maxf(0.0, -ca)
			var pt := U.cuirass_point(vn, ang, pose, 0.0)

			# Refined anatomical fluting: paired pectoral fan flutes in front, scapula flutes & vertebral ridge in back
			var flute_front := cos(ang * 8.0) * 0.0042 * pow(front, 1.3) * sin(vn * PI)
			var flute_back := cos(ang * 6.0) * 0.0045 * pow(back, 1.5) * sin(vn * PI)
			var spine_ridge := pow(back, 5.0) * 0.012 * sin(vn * PI)
			var tapul_keel := pow(front, 4.5) * (0.014 if is_enemy else 0.010) * smoothstep(0.08, 0.62, vn) * smoothstep(1.0, 0.78, vn)
			var plack_front := plackart_step * (0.35 + 0.65 * front)

			var rad_xz := Vector2(pt.x - 0.01, pt.z)
			var dir_xz := rad_xz.normalized() if rad_xz.length_squared() > 1e-6 else Vector2(ca, sa)
			var extra_r := plack_front + flute_front + flute_back + spine_ridge
			pt.x += dir_xz.x * extra_r + tapul_keel
			pt.z += dir_xz.y * extra_r

			# Baked crevice AO in flutes & plackart step + burnished wear on keel/ridges
			var flute_peak := maxf(0.0, cos(ang * 8.0)) * front + maxf(0.0, cos(ang * 6.0)) * back
			var ao := clampf((0.76 + 0.24 * flute_peak) * ring_ao_mul, 0.36, 1.0)
			var wear := clampf(
				pow(front, 4.0) * 0.68 * sin(vn * PI)
				+ pow(back, 4.5) * 0.55 * sin(vn * PI)
				+ flute_peak * 0.28
				+ ring_wear_add * (0.4 + 0.6 * front),
				0.0, 1.0
			)
			ring[i] = pt
			rcol[i] = U.col_v(ao, wear, 0.0, 1.0)
		rings.append(ring)
		uv_vs.append(vn)
		per_vert_cols.append(rcol)

	U.append_loft(b_iron, rings, uv_vs, true, true, true, null, null, U.COL_DEFAULT, [], per_vert_cols)

	# 1b. Rolled Armhole Gusset Rims framing both shoulder sockets
	if lod >= U.LOD_HIGH:
		var arm_segs := U.lod_seg(12, 8, lod)
		for side_v in [-1.0, 1.0]:
			var s_f: float = side_v
			var sh_p: Vector3 = shld_r if s_f > 0.0 else shld_l
			var gus_c := Vector3(sh_p.x + 0.012, sh_p.y - 0.055, s_f * 0.215 * sc)
			var g_spine: Array[Vector3] = []
			for k in arm_segs + 1:
				var a := float(k) / float(arm_segs) * TAU
				g_spine.append(gus_c + Vector3(cos(a) * 0.098 * sc, sin(a) * 0.118 * sc, s_f * (0.016 - 0.010 * cos(a))))
			U.append_filigree_arch(b_iron, g_spine, 0.012, 0.011, 5,
				U.col_v(0.86, 0.65, 0.15, 1.0), false)

	# 1c. 3-Lame Stepped Fluted Gothic Gorget with rolled gold upper lip & lateral buckles
	var gorg_sides := U.lod_seg(20, 12, lod, 10)
	var gorg_lames := (
		[
			[1.430 + hy * 0.85, 1.472 + hy * 0.88, 0.013, 0.160 * sc, 0.200 * sc, 0.146 * sc, 0.176 * sc, 0.025],
			[1.470 + hy * 0.88, 1.514 + hy * 0.94, 0.017, 0.142 * sc, 0.168 * sc, 0.130 * sc, 0.144 * sc, 0.022],
			[1.512 + hy * 0.94, 1.556 + hy * 1.00, 0.021, 0.128 * sc, 0.138 * sc, 0.118 * sc, 0.118 * sc, 0.018],
		]
		if lod >= U.LOD_HIGH else
		[
			[1.435 + hy * 0.85, 1.495 + hy * 0.92, 0.015, 0.158 * sc, 0.196 * sc, 0.136 * sc, 0.156 * sc, 0.023],
			[1.492 + hy * 0.92, 1.556 + hy * 1.00, 0.021, 0.134 * sc, 0.152 * sc, 0.118 * sc, 0.118 * sc, 0.018],
		]
	)
	for li in gorg_lames.size():
		var gl: Array = gorg_lames[li]
		var g_rings: Array = []
		var g_pvc: Array = []
		var y0: float = gl[0]
		var y1: float = gl[1]
		var xo: float = gl[2]
		var rx0: float = gl[3]; var rz0: float = gl[4]
		var rx1: float = gl[5]; var rz1: float = gl[6]
		var prow_a: float = gl[7]
		for rk in 3:
			var f := float(rk) * 0.5
			var y := lerpf(y0, y1, f)
			var rx := lerpf(rx0, rx1, f) + (0.005 if rk == 1 else 0.0)
			var rz := lerpf(rz0, rz1, f) + (0.004 if rk == 1 else 0.0)
			var ring := PackedVector3Array()
			var rcol := PackedColorArray()
			ring.resize(gorg_sides)
			rcol.resize(gorg_sides)
			for i in gorg_sides:
				var a := float(i) / float(gorg_sides) * TAU
				var ca := cos(a)
				var sa := sin(a)
				var fr := maxf(0.0, ca)
				var prow := pow(fr, 2.5) * prow_a
				var fl := cos(a * 10.0) * 0.0022 * fr
				ring[i] = Vector3(xo + ca * (rx + fl) + prow, y, sa * (rz + fl))
				var ao := 0.56 if rk == 0 else (0.96 if rk == 1 else 0.82)
				var wr := 0.72 if rk == 2 else (0.45 * pow(fr, 2.0))
				rcol[i] = U.col_v(ao, wr, 0.0, 1.0)
			g_rings.append(ring)
			g_pvc.append(rcol)
		U.append_loft(b_iron, g_rings, [0.0, 0.5, 1.0], true, true, true, null, null, U.COL_DEFAULT, [], g_pvc)

	# Rolled gilded upper gorget rim ring
	U.append_ring_band(b_trim, Vector3(0.022, 1.556 + hy, 0.0), 0.123 * sc, 0.119 * sc, 0.022, 0.013,
		U.lod_seg(18, 12, lod, 10), U.col_v(0.98, 0.80, 0.85, 1.0), true)

	# 1d. Gilded Cuirass Keel Spine, V-Collar Filigree, Plackart Arch & Pectoral Heraldry
	var keel_spine: Array[Vector3] = []
	for k in 6:
		var vn := lerpf(0.06, 0.90, float(k) / 5.0)
		var pt := U.cuirass_point(vn, 0.0, pose, 0.011)
		pt.x += 0.012 if (vn > 0.25 and vn < 0.75) else 0.006
		keel_spine.append(pt)
	U.append_filigree_arch(b_trim, keel_spine, 0.012, 0.011, U.lod_seg(6, 4, lod, 4),
		U.col_v(0.98, 0.82, 0.95, 1.0), true)

	# Twin sweeping V-collar filigree arches from mid-chest to shoulder clasps
	for side_v in [-1.0, 1.0]:
		var s_f: float = side_v
		var v_spine: Array[Vector3] = []
		for k in 6:
			var t := float(k) / 5.0
			var vn := lerpf(0.50, 0.86, t)
			var ang := s_f * lerpf(0.04, 0.84, pow(t, 0.88))
			var pt := U.cuirass_point(vn, ang, pose, 0.010)
			pt.x += 0.008 * (1.0 - t * 0.4)
			v_spine.append(pt)
		U.append_filigree_arch(b_trim, v_spine, 0.010, 0.009, U.lod_seg(6, 4, lod, 4),
			U.col_v(0.98, 0.80, 0.92, 1.0), true)

	# Articulated lower plackart curved gilt border arch
	var pl_spine: Array[Vector3] = []
	var pl_n := U.lod_seg(9, 7, lod, 5)
	for k in pl_n:
		var ang := lerpf(-1.25, 1.25, float(k) / float(pl_n - 1))
		var vn := 0.365 + 0.032 * cos(ang)
		var pt := U.cuirass_point(vn, ang, pose, 0.012)
		pl_spine.append(pt)
	U.append_filigree_arch(b_trim, pl_spine, 0.009, 0.008, U.lod_seg(6, 4, lod, 4),
		U.col_v(0.96, 0.78, 0.90, 1.0), true)

	# Embossed Pectoral Heraldic Sigil (Heroic Gothic Cross vs Crucible Sunburst Ribs)
	var chest_c := U.cuirass_point(0.64, 0.0, pose, 0.015) + Vector3(0.012, 0.0, 0.0)
	if is_enemy:
		U.append_medallion(b_trim, chest_c, Vector3(0.96, 0.26, 0.0).normalized(), Vector3.UP,
			0.036 * sc, 0.046 * sc, 0.016, U.col_v(0.98, 0.88, 0.95, 1.0), 6)
		# Crucible radial spiked pectoral ribs
		for side_v in [-1.0, 1.0]:
			var s_f: float = side_v
			for rib_i in 2:
				var vn_end := 0.78 if rib_i == 0 else 0.50
				var p_end := U.cuirass_point(vn_end, s_f * 0.66, pose, 0.011)
				U.append_bevel_strip(b_trim, chest_c + Vector3(-0.004, 0.0, s_f * 0.014), p_end, 0.008, 0.008,
					U.col_v(0.96, 0.84, 0.90, 1.0))
	else:
		U.append_medallion(b_trim, chest_c, Vector3(0.96, 0.24, 0.0).normalized(), Vector3.UP,
			0.028 * sc, 0.036 * sc, 0.014, U.col_v(0.98, 0.86, 0.95, 1.0), 4)
		# Crisp Gothic cross arms framing central sigil
		var cross_l := U.cuirass_point(0.65, -0.34, pose, 0.012)
		var cross_r := U.cuirass_point(0.65, 0.34, pose, 0.012)
		U.append_bevel_strip(b_trim, cross_l, cross_r, 0.007, 0.007, U.col_v(0.98, 0.84, 0.92, 1.0))

	# Twin shoulder mantle clasps (octagonal brooches)
	var clasp_l := U.cuirass_point(0.84, -0.78, pose, 0.013) + Vector3(0.008, 0.015, -0.004)
	var clasp_r := U.cuirass_point(0.84, 0.78, pose, 0.013) + Vector3(0.008, 0.015, 0.004)
	U.append_medallion(b_trim, clasp_l, Vector3(0.75, 0.35, -0.55).normalized(), Vector3.UP,
		0.026 * sc, 0.028 * sc, 0.013, U.col_v(0.98, 0.85, 0.95, 1.0), 8)
	U.append_medallion(b_trim, clasp_r, Vector3(0.75, 0.35, 0.55).normalized(), Vector3.UP,
		0.026 * sc, 0.028 * sc, 0.013, U.col_v(0.98, 0.85, 0.95, 1.0), 8)

	# 1e. 3D Draped Pectoral Mantle Chain + Domed Perimeter Rivets + Side Leather Straps
	if lod >= U.LOD_WEB:
		var chain_pts: Array[Vector3] = []
		var c_steps := 7
		for k in c_steps:
			var t := float(k) / float(c_steps - 1)
			var ang := lerpf(-0.74, 0.74, t)
			var sag := sin(t * PI) * 0.14
			var vn := 0.83 - sag
			var pt := U.cuirass_point(vn, ang, pose, 0.018)
			pt.x += 0.010 * sin(t * PI)
			chain_pts.append(pt)
		if lod >= U.LOD_HIGH:
			U.append_chain_links(b_trim, chain_pts, 0.036, 0.009, 0.0028, 4,
				U.col_v(0.94, 0.78, 0.80, 1.0))
		else:
			U.append_filigree_arch(b_trim, chain_pts, 0.008, 0.008, 4,
				U.col_v(0.94, 0.78, 0.80, 1.0), false)

		if lod >= U.LOD_HIGH:
			# Rivet rows along plackart lip & upper collar
			var riv_p: Array[Vector3] = []
			var riv_n: Array[Vector3] = []
			for k in 9:
				var ang := lerpf(-1.05, 1.05, float(k) / 8.0)
				var vn := 0.355 + 0.026 * cos(ang)
				var p := U.cuirass_point(vn, ang, pose, 0.011)
				riv_p.append(p)
				riv_n.append(Vector3(cos(ang), 0.12, sin(ang)).normalized())
			for side_v in [-1.0, 1.0]:
				var s_f: float = side_v
				for k in 3:
					var vn := lerpf(0.60, 0.82, float(k) / 2.0)
					var ang := s_f * lerpf(0.24, 0.72, float(k) / 2.0)
					riv_p.append(U.cuirass_point(vn, ang, pose, 0.010))
					riv_n.append(Vector3(cos(ang), 0.22, sin(ang)).normalized())
			U.append_rivet_row(b_trim, riv_p, riv_n, 0.0055, 0.0042, 5,
				U.col_v(0.98, 0.88, 0.75, 1.0))

			# Lateral breastplate-to-backplate leather cinch straps + brass buckles & gorget straps
			for side_v in [-1.0, 1.0]:
				var s_f: float = side_v
				for sy_vn in [0.22, 0.44]:
					var sp_c := U.cuirass_point(sy_vn, s_f * PI * 0.5, pose, 0.006)
					U.append_basis_box(b_leath, sp_c, Vector3(0.0, 0.0, s_f), Vector3.UP, Vector3.RIGHT,
						Vector3(0.010, 0.022, 0.085), U.col_v(0.74, 0.14, 0.0, 1.0))
					U.append_buckle(b_trim, sp_c + Vector3(0.010, 0.0, s_f * 0.005),
						Vector3(0.15, 0.0, s_f).normalized(), Vector3.UP, 0.024, 0.026, 0.008,
						U.col_v(0.96, 0.84, 0.75, 1.0))
				# Gorget side buckle
				var g_side := Vector3(0.012, 1.505 + hy * 0.94, s_f * 0.148 * sc)
				U.append_basis_box(b_leath, g_side, Vector3(0.0, 0.0, s_f), Vector3.UP, Vector3.RIGHT,
					Vector3(0.009, 0.018, 0.044), U.col_v(0.72, 0.12, 0.0, 1.0))
				U.append_buckle(b_trim, g_side + Vector3(0.0, 0.0, s_f * 0.005),
					Vector3(0.0, 0.0, s_f), Vector3.UP, 0.018, 0.020, 0.007,
					U.col_v(0.96, 0.84, 0.75, 1.0))

	# 1f. Chainmail Neck Aventail & Armpit Seam-Sealing Gussets
	U.append_fluted_tube(b_mail, Vector3(0.015, 1.46 + hy, 0.0), Vector3(0.025, 1.60 + hy, 0.0),
		[0.092 * sc, 0.086 * sc, 0.082 * sc], [0.092 * sc, 0.086 * sc, 0.082 * sc],
		U.lod_seg(14, 10, lod, 8), 0, 0.0, Vector3.ZERO, 0.0, true, true, 0.64, 0.05)
	if lod >= U.LOD_WEB:
		var g_s := U.lod_seg(10, 8, lod)
		U.append_joint_ellipsoid(b_mail, shld_l + Vector3(0.0, -0.015, 0.030),
			0.084 * sc, 0.082 * sc, 0.072 * sc, g_s, U.col_v(0.55, 0.04, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, shld_r + Vector3(0.0, -0.015, -0.030),
			0.086 * sc, 0.082 * sc, 0.072 * sc, g_s, U.col_v(0.55, 0.04, 0.0, 1.0))


# ==============================================================================
# 2. SHOULDERS: 4-Tier Layered Pauldrons + Haute-Piece + Crucible Wing-Fins
# ==============================================================================

static func _build_shoulder(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var p_sc := 1.13 if is_enemy else 1.02
	var shld_p: Vector3 = pose["shld_r"] if side > 0.0 else pose["shld_l"]
	var elbow_p: Vector3 = pose["elbow_r"] if side > 0.0 else pose["elbow_l"]
	var pivot := shld_p + Vector3(0.0, 0.028, side * 0.020)

	# 2a. Main Vaulted Fluted Gothic Pauldron Dome
	var dome_tilt := Basis(Vector3.RIGHT, side * 0.40)
	var dome_segs := U.lod_seg(20, 14, lod, 10)
	var d_vs: Array[float] = [0.0, 0.24, 0.50, 0.74, 0.90, 1.0]
	var d_hs: Array[float] = [-0.034, 0.010, 0.052, 0.084, 0.102, 0.110]
	var d_rxs: Array[float] = [0.136, 0.134, 0.116, 0.084, 0.046, 0.018]
	var d_rzs: Array[float] = [0.118, 0.116, 0.100, 0.072, 0.040, 0.016]
	var d_rings: Array = []
	var d_pvc: Array = []
	for k in d_vs.size():
		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(dome_segs)
		rcol.resize(dome_segs)
		var hk := d_hs[k] * p_sc
		var rxk := d_rxs[k] * p_sc
		var rzk := d_rzs[k] * p_sc
		var fade := 1.0 - float(k) * 0.15
		for i in dome_segs:
			var ang := float(i) / float(dome_segs) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var dorsal := pow(maxf(0.0, sa * side), 2.4) * 0.018 * p_sc * fade
			var flute := cos(ang * 8.0) * 0.0038 * p_sc * fade * (1.0 - float(k) / 5.0)
			var lp := Vector3(ca * (rxk + flute), hk, sa * (rzk + flute) + side * dorsal)
			ring[i] = pivot + dome_tilt * lp
			var ao := lerpf(0.68, 0.98, 0.5 + 0.5 * cos(ang * 8.0)) * (0.78 if k == 0 else 1.0)
			var wear := clampf(pow(maxf(0.0, sa * side), 2.2) * 0.80 + (0.45 if k == 0 else 0.18), 0.0, 1.0)
			rcol[i] = U.col_v(ao, wear, 0.0, 1.0)
		d_rings.append(ring)
		d_pvc.append(rcol)
	U.append_loft(b_iron, d_rings, d_vs, true, true, true,
		null, pivot + dome_tilt * Vector3(0.0, 0.115 * p_sc, 0.0), U.COL_DEFAULT, [], d_pvc)

	# 2b. 4-Tier Overlapping Curved Beveled Gothic Pauldron Lames (true thickness + rolled lower rims!)
	var n_lames := 4 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var l_rows := 3 if lod >= U.LOD_HIGH else 2
	var l_cols := U.lod_seg(9, 5, lod, 4)
	for li in n_lames:
		var lf := float(li)
		var y_drop := (-0.022 - lf * 0.036) * p_sc
		var z_out := (0.068 + lf * 0.013) * p_sc
		var rx_l := (0.128 - lf * 0.011) * p_sc
		var rad_z := (0.044 - lf * 0.003) * p_sc
		var lame_h := 0.046 * p_sc
		var tilt_l := Basis(Vector3.RIGHT, side * (0.58 + lf * 0.15))
		var l_center := pivot + Vector3(0.0, y_drop, side * z_out)
		var grid: Array = []
		for r in l_rows:
			var vr := float(r) / float(l_rows - 1) # 0 = lower rolled edge, 1 = upper tucked edge
			var row := PackedVector3Array()
			row.resize(l_cols)
			var flare := lerpf(1.05, 0.88, vr)
			var y_r := lerpf(-lame_h * 0.5, lame_h * 0.5, vr)
			for c in l_cols:
				var uc := float(c) / float(l_cols - 1)
				# Sweep front (+X) to back (-X) around outer +side*Z face
				var ang := lerpf(0.22, PI - 0.22, uc)
				var px := cos(ang) * rx_l * flare
				var pz := side * (sin(ang) * rad_z * flare + pow(sin(ang), 2.5) * 0.010 * p_sc)
				var scallop := -sin(uc * PI) * 0.008 * p_sc * (1.0 - vr)
				row[c] = l_center + tilt_l * Vector3(px, y_r + scallop, pz)
			grid.append(row)
		var ao_tier := clampf(0.95 - lf * 0.05, 0.72, 0.98)
		U.append_curved_plate(
			b_iron, grid, 0.009, 0.0022, 0.0042,
			U.col_v(ao_tier, 0.24, 0.0, 1.0),
			U.col_v(0.92, 0.82, 0.30, 1.0),
			U.col_v(0.38, 0.0, 0.0, 1.0),
			side < 0.0
		)
		# Gilded rim accent on bottom lame & middle lame
		if li == n_lames - 1 or (lod >= U.LOD_HIGH and li == 1):
			var rim_pts: Array[Vector3] = []
			var bot_row: PackedVector3Array = grid[0]
			for c in bot_row.size():
				rim_pts.append(bot_row[c] + Vector3(0.0, -0.003, side * 0.006))
			U.append_filigree_arch(b_trim, rim_pts, 0.0065, 0.006, U.lod_seg(5, 4, lod),
				U.col_v(0.98, 0.84, 0.90, 1.0), true)

	# 2c. Sculpted Curved Beveled Gothic Haute-Piece Neck Guard
	var hp_h := (0.128 if is_enemy else 0.092) * p_sc
	var hp_base := shld_p + Vector3(0.0, 0.044, -side * 0.044)
	var hp_rows := 4 if lod >= U.LOD_HIGH else 3
	var hp_cols := 5 if lod >= U.LOD_WEB else 3
	var hp_grid: Array = []
	for r in hp_rows:
		var vr := float(r) / float(hp_rows - 1)
		var row := PackedVector3Array()
		row.resize(hp_cols)
		var half_x := lerpf(0.072, 0.042, vr * vr) * p_sc
		var arch_y := vr * hp_h
		var tilt_z := -side * (vr * 0.028 + vr * vr * 0.012)
		for c in hp_cols:
			var uc := float(c) / float(hp_cols - 1)
			var sx := lerpf(1.0, -1.0, uc) # front to back
			var cup_z := side * (1.0 - sx * sx) * 0.018 * p_sc
			var crown_y := (1.0 - sx * sx) * 0.016 * vr * p_sc
			row[c] = hp_base + Vector3(sx * half_x - vr * 0.014, arch_y + crown_y, tilt_z + cup_z)
		hp_grid.append(row)
	U.append_curved_plate(
		b_iron, hp_grid, 0.011, 0.0025, 0.003,
		U.col_v(0.94, 0.30, 0.0, 1.0),
		U.col_v(0.96, 0.86, 0.35, 1.0),
		U.col_v(0.45, 0.0, 0.0, 1.0),
		side < 0.0
	)
	# Gilded haute-piece upper edge trim
	var hp_top: PackedVector3Array = hp_grid[hp_rows - 1]
	var hp_trim_pts: Array[Vector3] = []
	for c in hp_top.size():
		hp_trim_pts.append(hp_top[c] + Vector3(0.0, 0.004, side * 0.004))
	U.append_filigree_arch(b_trim, hp_trim_pts, 0.006, 0.006, U.lod_seg(5, 4, lod),
		U.col_v(0.98, 0.88, 0.92, 1.0), true)

	# 2d. Pauldron Dorsal Crest Arch, Rivet Row & Retention Straps
	var dorsal_pts: Array[Vector3] = [
		shld_p + Vector3(0.0, 0.128 * p_sc, -side * 0.010),
		shld_p + Vector3(0.0, 0.104 * p_sc, side * 0.062 * p_sc),
		shld_p + Vector3(0.0, 0.048 * p_sc, side * 0.116 * p_sc),
		shld_p + Vector3(0.0, -0.025 * p_sc, side * 0.132 * p_sc),
	]
	U.append_filigree_arch(b_trim, dorsal_pts, 0.011, 0.010, U.lod_seg(6, 4, lod),
		U.col_v(0.98, 0.86, 0.92, 1.0), true)

	if lod >= U.LOD_HIGH:
		var riv_p: Array[Vector3] = []
		var riv_n: Array[Vector3] = []
		for k in 7:
			var ang := lerpf(0.28, PI - 0.28, float(k) / 6.0)
			var lp := Vector3(cos(ang) * 0.128 * p_sc, -0.008 * p_sc, side * sin(ang) * 0.112 * p_sc)
			riv_p.append(pivot + dome_tilt * lp)
			riv_n.append((dome_tilt * Vector3(cos(ang), 0.15, side * sin(ang))).normalized())
		U.append_rivet_row(b_trim, riv_p, riv_n, 0.0052, 0.0040, 5,
			U.col_v(0.98, 0.88, 0.72, 1.0))

		# Leather pauldron retention strap + mini buckle gripping upper arm (contoured outside rerebrace flutes & keel)
		var strap_p := shld_p.lerp(elbow_p, 0.42)
		var sr_out := _append_contoured_limb_strap(
			b_leath, shld_p, elbow_p, 0.42,
			[0.078 * sc, 0.073 * sc, 0.066 * sc, 0.059 * sc],
			[0.074 * sc, 0.069 * sc, 0.062 * sc, 0.056 * sc],
			0.0026 * sc, Vector3(0.0, 0.0, side), 0.005 * sc,
			0.010, 0.011, 16, Vector3(0.0, 0.0, side)
		)
		U.append_buckle(b_trim, strap_p + Vector3(0.0, 0.0, side * (sr_out + 0.003)),
			Vector3(0.0, 0.0, side), Vector3.UP, 0.022, 0.022, 0.007, U.col_v(0.96, 0.84, 0.72, 1.0))

	# 2e. Enemy Boss Variant: Twin-Tiered Swept Crucible Bladed Wing-Fins + Horned Shoulder Spur
	if is_enemy:
		_append_crucible_shoulder_wings(b_iron, b_trim, shld_p, side, p_sc, lod)

	# 2f. Fluted Rerebrace & Seam-Sealing Balls
	U.append_fluted_tube(b_iron, shld_p, elbow_p,
		[0.078 * sc, 0.073 * sc, 0.066 * sc, 0.059 * sc],
		[0.074 * sc, 0.069 * sc, 0.062 * sc, 0.056 * sc],
		U.lod_seg(16, 10, lod, 8), 6, 0.0026 * sc, Vector3(0.0, 0.0, side), 0.005 * sc,
		true, true, 0.92, 0.62)
	if lod >= U.LOD_WEB:
		var js := U.lod_seg(10, 8, lod)
		U.append_joint_ellipsoid(b_iron, shld_p, 0.082 * sc, 0.080 * sc, 0.080 * sc, js, U.col_v(0.72, 0.08, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, shld_p + Vector3(0.0, -0.012, -side * 0.014),
			0.076 * sc, 0.074 * sc, 0.078 * sc, js, U.col_v(0.56, 0.04, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, elbow_p, 0.058 * sc, 0.058 * sc, 0.056 * sc, U.lod_seg(8, 6, lod),
			U.col_v(0.54, 0.04, 0.0, 1.0))


static func _append_crucible_shoulder_wings(
	b_iron: Dictionary,
	b_trim: Dictionary,
	shld_p: Vector3,
	side: float,
	p_sc: float,
	lod: int
) -> void:
	# Primary tall swept Crucible blade-wing + secondary lower feather-wing
	var wing_defs := [
		[
			[
				shld_p + Vector3(0.052, 0.066, side * 0.048),
				shld_p + Vector3(-0.008, 0.132, side * 0.094),
				shld_p + Vector3(-0.082, 0.205, side * 0.142),
				shld_p + Vector3(-0.165, 0.272, side * 0.172),
			],
			[0.046, 0.068, 0.056, 0.015],
			[0.016, 0.015, 0.011, 0.005],
			Vector3(-0.036, 0.032, side * 0.015),
		],
		[
			[
				shld_p + Vector3(0.036, 0.025, side * 0.082),
				shld_p + Vector3(-0.025, 0.064, side * 0.128),
				shld_p + Vector3(-0.096, 0.106, side * 0.162),
				shld_p + Vector3(-0.155, 0.138, side * 0.176),
			],
			[0.032, 0.046, 0.038, 0.011],
			[0.012, 0.011, 0.008, 0.004],
			Vector3(-0.026, 0.018, side * 0.010),
		],
	]
	for wi in wing_defs.size():
		if wi == 1 and lod <= U.LOD_GHOST:
			continue
		var wd: Array = wing_defs[wi]
		var pts: Array = wd[0]
		var ws: Array = wd[1]
		var ts: Array = wd[2]
		var tip_off: Vector3 = wd[3]
		var rings: Array = []
		var uv_vs: Array[float] = [0.0, 0.34, 0.70, 1.0]
		var rcols: Array = []
		for k in 4:
			var p: Vector3 = pts[k]
			var prev_p: Vector3 = pts[maxi(0, k - 1)]
			var next_p: Vector3 = pts[mini(3, k + 1)]
			var tang := (next_p - prev_p).normalized()
			var lat := tang.cross(Vector3.UP).normalized()
			var up_n := lat.cross(tang).normalized()
			var hw: float = ws[k]
			var ht: float = ts[k]
			# 6-vertex forged beveled blade-wing airfoil for clean shading & uniform texel mapping
			rings.append(PackedVector3Array([
				p + lat * ht,
				p + lat * (ht * 0.56) + up_n * (hw * 0.54),
				p + up_n * hw,
				p - lat * (ht * 0.56) + up_n * (hw * 0.54),
				p - lat * ht,
				p - up_n * (hw * 0.42),
			]))
			rcols.append(U.col_v(lerpf(0.75, 1.0, float(k) / 3.0), lerpf(0.35, 0.92, float(k) / 3.0), 0.15, 1.0))
		var v_wing_start := (b_iron["v"] as PackedVector3Array).size()
		U.append_loft(b_iron, rings, uv_vs, false, true, true,
			(pts[0] as Vector3) + Vector3(0.014, -0.014, -side * 0.01),
			(pts[3] as Vector3) + tip_off, U.COL_DEFAULT, rcols)
		# Planar (span, chord) UV projection eliminates horizontal texel stretch on swept Crucible wings
		var wing_root: Vector3 = pts[0]
		var wing_tip: Vector3 = (pts[3] as Vector3) + tip_off
		var span_vec := wing_tip - wing_root
		var span_len := maxf(0.05, span_vec.length())
		var span_dir := span_vec / span_len
		var chord_dir := span_dir.cross(span_dir.cross(Vector3.UP).normalized()).normalized()
		var w_verts: PackedVector3Array = b_iron["v"]
		var w_uvs: PackedVector2Array = b_iron["uv"]
		for vi in range(v_wing_start, w_verts.size()):
			var rel := w_verts[vi] - wing_root
			var u_span := clampf(rel.dot(span_dir) / span_len, 0.0, 1.0)
			var v_chord := clampf(0.5 + rel.dot(chord_dir) / 0.16, 0.0, 1.0)
			w_uvs[vi] = Vector2(u_span * 1.4, v_chord * 0.85)
		b_iron["uv"] = w_uvs
		# Bronze forged spine rib sweeping up the wing crest
		U.append_filigree_arch(b_trim, pts, 0.009 if wi == 0 else 0.006, 0.008 if wi == 0 else 0.005,
			U.lod_seg(5, 4, lod), U.col_v(0.98, 0.88, 0.92, 1.0), true)

	# Forward-outward horned shoulder spur + bronze socket ferrule
	if lod >= U.LOD_WEB:
		var spur_base := shld_p + Vector3(0.088 * p_sc, 0.030 * p_sc, side * 0.072 * p_sc)
		var spur_dir := Vector3(0.72, 0.38, side * 0.58).normalized()
		var sp_fr := U.ortho_frame_from_up(spur_dir)
		U.append_basis_cylinder(b_trim, spur_base - spur_dir * 0.012, spur_base + spur_dir * 0.022,
			sp_fr[1], sp_fr[2], sp_fr[0], 0.022, 0.018, U.lod_seg(8, 6, lod),
			U.col_v(0.96, 0.82, 0.85, 1.0), true)
		var sp_rings: Array = [
			U.ellipse_ring(spur_base + spur_dir * 0.018, sp_fr[0], sp_fr[2], 0.016, 0.014, 6),
			U.ellipse_ring(spur_base + spur_dir * 0.056 + Vector3(0.0, 0.010, 0.0), sp_fr[0], sp_fr[2], 0.010, 0.009, 6),
		]
		U.append_loft(b_iron, sp_rings, [0.0, 0.65], true, false, true, null,
			spur_base + spur_dir * 0.092 + Vector3(0.0, 0.022, 0.0), U.col_v(0.94, 0.80, 0.10, 1.0))


# ==============================================================================
# 3. ELBOWS & VAMBRACES: Fluted Forearm + Winged Gothic Couter + Rondel Fan
# ==============================================================================

static func _build_elbow(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var elbow_p: Vector3 = pose["elbow_r"] if side > 0.0 else pose["elbow_l"]
	var wrist_p: Vector3 = pose["wrist_r"] if side > 0.0 else pose["wrist_l"]

	# 3a. Anatomical Fluted Vambrace with sharp outer ulnar keel & rolled cuff lip
	U.append_fluted_tube(b_iron, elbow_p, wrist_p,
		[0.059 * sc, 0.068 * sc, 0.063 * sc, 0.055 * sc, 0.052 * sc],
		[0.056 * sc, 0.064 * sc, 0.059 * sc, 0.052 * sc, 0.049 * sc],
		U.lod_seg(16, 10, lod, 8), 6, 0.0024 * sc, Vector3(0.0, 0.0, side), 0.006 * sc,
		true, true, 0.94, 0.68)

	# Gilded longitudinal vambrace crest strip
	var vam_dir := (wrist_p - elbow_p).normalized()
	var vam_out := Vector3(-0.18, 0.05, side).normalized()
	U.append_bevel_strip(b_trim,
		elbow_p + vam_dir * 0.05 + vam_out * 0.064 * sc,
		wrist_p - vam_dir * 0.03 + vam_out * 0.054 * sc,
		0.006, 0.006, U.col_v(0.98, 0.84, 0.90, 1.0))

	# 3b. Sculpted Pointed Gothic Elbow Couter Shell + Heart-Shaped Fan-Wing Rondel
	var c_center := elbow_p + Vector3(-0.022, -0.008, side * 0.016 * sc)
	var c_segs := U.lod_seg(14, 10, lod, 8)
	var c_ys: Array[float] = [-0.052 * sc, -0.024 * sc, 0.0, 0.024 * sc, 0.052 * sc]
	var c_rxs: Array[float] = [0.028 * sc, 0.048 * sc, 0.056 * sc, 0.048 * sc, 0.030 * sc]
	var c_rzs: Array[float] = [0.030 * sc, 0.046 * sc, 0.054 * sc, 0.046 * sc, 0.032 * sc]
	var c_rings: Array = []
	var c_pvc: Array = []
	for k in 5:
		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(c_segs)
		rcol.resize(c_segs)
		var peak_k := 1.0 - absf(float(k) - 2.0) * 0.42
		for i in c_segs:
			var a := float(i) / float(c_segs) * TAU
			var ca := cos(a)
			var sa := sin(a)
			var beak := pow(maxf(0.0, -ca), 2.5) * (0.034 if is_enemy else 0.026) * sc * peak_k
			ring[i] = c_center + Vector3(ca * c_rxs[k] - beak, c_ys[k], sa * c_rzs[k] + side * 0.008 * sc)
			var wr := clampf(pow(maxf(0.0, -ca), 2.2) * 0.85 * peak_k + 0.16, 0.0, 1.0)
			rcol[i] = U.col_v(lerpf(0.70, 0.96, peak_k), wr, 0.0, 1.0)
		c_rings.append(ring)
		c_pvc.append(rcol)
	U.append_loft(b_iron, c_rings, [0.0, 0.25, 0.5, 0.75, 1.0], true, true, true,
		null, null, U.COL_DEFAULT, [], c_pvc)

	# Heart-shaped / scalloped lateral elbow fan-wing rondel (true curved beveled plate!)
	if lod >= U.LOD_WEB:
		var fw_rows := 4 if lod >= U.LOD_HIGH else 3
		var fw_cols := 5 if lod >= U.LOD_HIGH else 3
		var fw_grid: Array = []
		var fw_c := elbow_p + Vector3(-0.005, -0.005, side * 0.062 * sc)
		for r in fw_rows:
			var vr := float(r) / float(fw_rows - 1)
			var sy := lerpf(-1.0, 1.0, vr)
			var row := PackedVector3Array()
			row.resize(fw_cols)
			for c in fw_cols:
				var uc := float(c) / float(fw_cols - 1)
				var sx := lerpf(1.0, -1.0, uc) # front to back
				# Heart-wing scallop profile flaring gracefully along forearm & upper arm
				var wing_w := (0.044 + 0.016 * (1.0 - sy * sy)) * sc
				var wing_h := (0.056 - 0.012 * absf(sx)) * sc
				var cup_z := side * (0.014 * (1.0 - sx * sx) + 0.008 * (1.0 - sy * sy)) * sc
				row[c] = fw_c + Vector3(sx * wing_w, sy * wing_h, cup_z)
			fw_grid.append(row)
		U.append_curved_plate(
			b_iron, fw_grid, 0.008, 0.002, 0.002,
			U.col_v(0.94, 0.28, 0.0, 1.0),
			U.col_v(0.96, 0.86, 0.35, 1.0),
			U.col_v(0.42, 0.0, 0.0, 1.0),
			side < 0.0
		)
		# Central gold boss medallion on outer fan wing
		U.append_medallion(b_trim, fw_c + Vector3(0.0, 0.0, side * 0.024 * sc),
			Vector3(0.0, 0.0, side), Vector3.UP, 0.016 * sc, 0.018 * sc, 0.009,
			U.col_v(0.98, 0.88, 0.92, 1.0), 4)

		# Twin vambrace leather cinch straps + brass buckles (Desktop, contoured cleanly outside flutes & keel)
		if lod >= U.LOD_HIGH:
			var v_rxs := [0.059 * sc, 0.068 * sc, 0.063 * sc, 0.055 * sc, 0.052 * sc]
			var v_rzs := [0.056 * sc, 0.064 * sc, 0.059 * sc, 0.052 * sc, 0.049 * sc]
			for frac in [0.34, 0.72]:
				var st_p := elbow_p.lerp(wrist_p, frac)
				var st_r := _append_contoured_limb_strap(
					b_leath, elbow_p, wrist_p, frac, v_rxs, v_rzs,
					0.0024 * sc, Vector3(0.0, 0.0, side), 0.006 * sc,
					0.010, 0.009, 16, Vector3(0.0, 0.0, side)
				)
				U.append_buckle(b_trim, st_p + Vector3(0.0, 0.0, side * (st_r + 0.003)),
					Vector3(0.0, 0.0, side), Vector3.UP, 0.017, 0.019, 0.006, U.col_v(0.96, 0.84, 0.70, 1.0))

	# 3c. Elbow & Wrist Seam Seals
	if lod >= U.LOD_WEB:
		var js := U.lod_seg(10, 8, lod)
		U.append_joint_ellipsoid(b_iron, elbow_p, 0.060 * sc, 0.060 * sc, 0.058 * sc, js, U.col_v(0.74, 0.08, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, elbow_p, 0.056 * sc, 0.056 * sc, 0.054 * sc, U.lod_seg(8, 6, lod), U.col_v(0.54, 0.04, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, wrist_p, 0.050 * sc, 0.048 * sc, 0.048 * sc, U.lod_seg(8, 6, lod), U.col_v(0.56, 0.04, 0.0, 1.0))


# ==============================================================================
# 4. HANDS: Hourglass Gothic Gauntlets + Articulated Fingers, Knuckles & Thumb
# ==============================================================================

static func _build_hand(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var wrist_p: Vector3 = pose["wrist_r"] if side > 0.0 else pose["wrist_l"]
	var hand_p: Vector3 = pose["hand_r"] if side > 0.0 else pose["hand_l"]

	var fwd := (hand_p - wrist_p).normalized()
	var up := Vector3.UP
	var lat := fwd.cross(up).normalized()
	up = lat.cross(fwd).normalized()
	# Right-handed loft advancing along +fwd: ax_x = lat, ax_y = fwd, ax_z = up (lat x fwd == -up? Check!)
	# Verify: fwd.cross(up) == lat -> lat.cross(fwd) == up -> (lat) x (fwd) == (+up)! Exact right-handed!

	var cuff_back := wrist_p - fwd * (0.076 * sc)
	var cuff_mid := wrist_p - fwd * (0.032 * sc)
	var metacarp := hand_p - fwd * (0.008 * sc)
	var knuckle := hand_p + fwd * (0.026 * sc)

	# 4a. Hourglass Flared Gauntlet Cuff & Sculpted Back-of-Hand Shell
	var c_segs := U.lod_seg(16, 10, lod, 8)
	var c_rings: Array = [
		U.ellipse_ring(cuff_back, lat, up, 0.068 * sc, 0.062 * sc, c_segs),
		U.ellipse_ring(cuff_mid, lat, up, 0.056 * sc, 0.051 * sc, c_segs),
		U.ellipse_ring(wrist_p, lat, up, 0.048 * sc, 0.044 * sc, c_segs),
		U.ellipse_ring(metacarp, lat, up, 0.053 * sc, 0.041 * sc, c_segs),
		U.ellipse_ring(knuckle, lat, up, 0.050 * sc, 0.035 * sc, c_segs),
	]
	var c_rcols: Array = [
		U.col_v(0.86, 0.72, 0.20, 1.0),
		U.col_v(0.92, 0.30, 0.0, 1.0),
		U.col_v(0.68, 0.10, 0.0, 1.0),
		U.col_v(0.94, 0.36, 0.0, 1.0),
		U.col_v(0.96, 0.78, 0.15, 1.0),
	]
	U.append_loft(b_iron, c_rings, [0.0, 0.25, 0.48, 0.76, 1.0], true, true, true,
		cuff_back - fwd * 0.006, knuckle + fwd * 0.012, U.COL_DEFAULT, c_rcols)

	# Rolled gilded hourglass cuff rim
	var rim_r0 := U.ellipse_ring(cuff_back - fwd * 0.006, lat, up, 0.067 * sc, 0.061 * sc, c_segs)
	var rim_r1 := U.ellipse_ring(cuff_back + fwd * 0.004, lat, up, 0.072 * sc, 0.066 * sc, c_segs)
	var rim_r2 := U.ellipse_ring(cuff_back + fwd * 0.013, lat, up, 0.065 * sc, 0.059 * sc, c_segs)
	U.append_loft(b_trim, [rim_r0, rim_r1, rim_r2], [0.0, 0.5, 1.0], true, true, true,
		null, null, U.col_v(0.98, 0.86, 0.90, 1.0))

	# Dark inner leather palm lining
	U.append_basis_box(b_leath, hand_p + fwd * (0.008 * sc) - up * (0.014 * sc),
		fwd, up, lat, Vector3(0.058 * sc, 0.022 * sc, 0.076 * sc), U.col_v(0.55, 0.08, 0.0, 1.0))

	# 4b. Overlapping Metacarpal Dorsal Lames & Sculpted 4-Ridge Knuckle Guard
	for mi in 2:
		var m_off := lerpf(-0.004, 0.014, float(mi)) * sc
		U.append_basis_box(b_iron, metacarp + fwd * m_off + up * (0.025 * sc + float(mi) * 0.002),
			fwd, up, lat, Vector3(0.020 * sc, 0.012 * sc, (0.088 - float(mi) * 0.004) * sc),
			U.col_v(0.92, 0.52, 0.0, 1.0))

	# Prominent sculpted 4-ridge Gothic knuckle guard bar (Enemy gets subtle spiky knuckle studs!)
	var kn_bar_c := knuckle + up * (0.026 * sc)
	U.append_bevel_strip(b_trim, kn_bar_c - lat * (0.044 * sc), kn_bar_c + lat * (0.044 * sc),
		0.009 * sc, 0.011 * sc, U.col_v(0.98, 0.88, 0.85, 1.0))
	for fi in 4:
		var f_lat := lerpf(-0.032, 0.032, float(fi) / 3.0) * sc
		var kn_p := knuckle + lat * f_lat + up * (0.028 * sc)
		U.append_medallion(b_iron, kn_p, up, fwd, 0.009 * sc, 0.010 * sc,
			(0.013 if is_enemy else 0.008) * sc, U.col_v(0.98, 0.90, 0.25, 1.0), 4)

	# 4c. 4 Individually Articulated Curled Armored Fingers (2 phalanx segments desktop / 1 web) + Thumb
	if lod >= U.LOD_WEB:
		var f_segs := U.lod_seg(7, 5, lod)
		var f_lens := [0.042, 0.048, 0.045, 0.036]
		var f_rads := [0.0105, 0.0110, 0.0105, 0.0090]
		for fi in 4:
			var frac := float(fi) / 3.0
			var f_lat := lerpf(-0.033, 0.033, frac) * sc
			var flen: float = f_lens[fi] * sc
			var frad: float = f_rads[fi] * sc
			var p_kn := knuckle + lat * f_lat + up * (0.008 * sc)
			var p_mid := p_kn + fwd * (flen * 0.72) - up * (flen * 0.42)
			var p_tip := p_mid + fwd * (flen * 0.22) - up * (flen * 0.68) - fwd * (flen * 0.28)
			if lod >= U.LOD_HIGH:
				U.append_fluted_tube(b_iron, p_kn, p_mid, [frad, frad * 0.94], [frad * 0.88, frad * 0.84],
					f_segs, 0, 0.0, up, 0.003 * sc, true, true, 0.92, 0.72)
				U.append_fluted_tube(b_iron, p_mid, p_tip, [frad * 0.90, frad * 0.68], [frad * 0.82, frad * 0.62],
					f_segs, 0, 0.0, fwd, 0.002 * sc, true, true, 0.86, 0.65)
				U.append_joint_ellipsoid(b_trim, p_mid, frad * 0.95, frad * 0.85, frad * 0.95, 6,
					U.col_v(0.95, 0.85, 0.60, 1.0))
			else:
				U.append_fluted_tube(b_iron, p_kn, p_tip, [frad, frad * 0.90, frad * 0.68], [frad * 0.88, frad * 0.82, frad * 0.62],
					f_segs, 0, 0.0, up, 0.002 * sc, true, true, 0.90, 0.68)

		# Segmented Armored Thumb wrapping the inner/medial side of grip
		var th_sign := -side
		var th0 := hand_p - fwd * (0.004 * sc) + lat * (th_sign * 0.044 * sc) - up * (0.002 * sc)
		var th1 := th0 + fwd * (0.034 * sc) + lat * (th_sign * 0.010 * sc) - up * (0.012 * sc)
		var th2 := th1 + fwd * (0.026 * sc) - lat * (th_sign * 0.018 * sc) - up * (0.016 * sc)
		U.append_fluted_tube(b_iron, th0, th1, [0.013 * sc, 0.012 * sc], [0.012 * sc, 0.011 * sc],
			f_segs, 0, 0.0, up, 0.003 * sc, true, true, 0.92, 0.70)
		U.append_fluted_tube(b_iron, th1, th2, [0.0115 * sc, 0.0085 * sc], [0.0105 * sc, 0.008 * sc],
			f_segs, 0, 0.0, up, 0.002 * sc, true, true, 0.88, 0.68)

		if lod >= U.LOD_HIGH:
			U.append_buckle(b_trim, wrist_p + up * (0.046 * sc), up, fwd, 0.020, 0.018, 0.006,
				U.col_v(0.96, 0.84, 0.72, 1.0))
	else:
		# Ghost LOD: sleek closed armored fist
		var fist_tip := hand_p + fwd * (0.068 * sc) - up * (0.018 * sc)
		U.append_fluted_tube(b_iron, knuckle, fist_tip, [0.048 * sc, 0.032 * sc], [0.036 * sc, 0.026 * sc],
			8, 0, 0.0, Vector3.ZERO, 0.0, true, true, 0.90, 0.40)


# ==============================================================================
# 5. PELVIS: 4 Stepped Faulds + 4 Multi-Lame Tassets + Double Belt + Gear
# ==============================================================================

static func _build_pelvis(buckets: Dictionary, pose: Dictionary, is_enemy: bool, lod: int) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var hy: float = pose["torso_origin"].y

	# 5a. 4 Stepped Scalloped Overlapping Fauld Lames (3 Web / 2 Ghost)
	var f_sides := U.lod_seg(20, 14, lod, 10)
	var fauld_lames: Array = (
		[
			[hy - 0.035, hy + 0.018, 0.160 * sc, 0.194 * sc, 0.150 * sc, 0.184 * sc],
			[hy - 0.095, hy - 0.030, 0.174 * sc, 0.214 * sc, 0.162 * sc, 0.198 * sc],
			[hy - 0.155, hy - 0.088, 0.188 * sc, 0.232 * sc, 0.176 * sc, 0.216 * sc],
			[hy - 0.212, hy - 0.148, 0.200 * sc, 0.248 * sc, 0.190 * sc, 0.234 * sc],
		]
		if lod >= U.LOD_HIGH else
		(
			[
				[hy - 0.062, hy + 0.018, 0.168 * sc, 0.206 * sc, 0.150 * sc, 0.184 * sc],
				[hy - 0.138, hy - 0.056, 0.184 * sc, 0.228 * sc, 0.168 * sc, 0.206 * sc],
				[hy - 0.212, hy - 0.130, 0.200 * sc, 0.248 * sc, 0.184 * sc, 0.228 * sc],
			]
			if lod == U.LOD_WEB else
			[
				[hy - 0.105, hy + 0.015, 0.178 * sc, 0.218 * sc, 0.150 * sc, 0.184 * sc],
				[hy - 0.210, hy - 0.095, 0.200 * sc, 0.248 * sc, 0.178 * sc, 0.218 * sc],
			]
		)
	)
	for li in fauld_lames.size():
		var fl: Array = fauld_lames[li]
		var y0: float = fl[0]; var y1: float = fl[1]
		var rx0: float = fl[2]; var rz0: float = fl[3]
		var rx1: float = fl[4]; var rz1: float = fl[5]
		var f_rings: Array = []
		var f_pvc: Array = []
		var sc_amp := 0.024 + float(li) * 0.010
		for rk in 3:
			var t := float(rk) * 0.5
			var y := lerpf(y0, y1, t)
			var rx := lerpf(rx0, rx1, t) + (0.004 if rk == 0 else 0.0)
			var rz := lerpf(rz0, rz1, t) + (0.004 if rk == 0 else 0.0)
			var ring := PackedVector3Array()
			var rcol := PackedColorArray()
			ring.resize(f_sides)
			rcol.resize(f_sides)
			for i in f_sides:
				var a := float(i) / float(f_sides) * TAU
				var ca := cos(a)
				var sa := sin(a)
				var scallop := 1.0 + sc_amp * cos(a * 8.0) * (1.0 - t)
				var cusp_y := -0.008 * cos(a * 8.0) * (1.0 - t)
				ring[i] = Vector3(0.005 + ca * rx * scallop, y + cusp_y, sa * rz * scallop)
				var ao := 0.90 if rk == 0 else (0.94 if rk == 1 else 0.50)
				var wr := 0.78 if rk == 0 else 0.16
				rcol[i] = U.col_v(ao, wr, 0.0, 1.0)
			f_rings.append(ring)
			f_pvc.append(rcol)
		U.append_loft(b_iron, f_rings, [0.0, 0.5, 1.0], true, true, true, null, null, U.COL_DEFAULT, [], f_pvc)

	# Gilded lower fauld border ring
	U.append_ring_band(b_trim, Vector3(0.004, hy - 0.205, 0.0), 0.198 * sc, 0.246 * sc, 0.018, 0.013,
		U.lod_seg(20, 14, lod, 10), U.col_v(0.98, 0.84, 0.90, 1.0), true)

	# 5b. 4 Articulated Multi-Lame Hanging Tassets (Front-L/R leaving central tabard gap + Side-L/R)
	# Side tassets start cleanly BELOW & OUTSIDE the gold fauld border ring (hy - 0.205, rz = 0.255*sc)
	# bridged by visible leather hanger straps so zero gold/white slivers ever slice across them!
	var front_tasset_len := 0.25 if is_enemy else 0.22
	var side_tasset_len := 0.19 if is_enemy else 0.17
	var tasset_specs := [
		# [anchor_pos, euler_rot, is_front, len_m] — Front tassets spaced at z = ±0.146*sc for clean tabard gap!
		[Vector3(0.158 * sc, hy - 0.218, -0.148 * sc), Vector3(0.05, 0.42, -0.24), true, front_tasset_len],
		[Vector3(0.144 * sc, hy - 0.218, 0.148 * sc), Vector3(-0.05, -0.42, -0.24), true, front_tasset_len],
		[Vector3(0.020, hy - 0.226, -0.270 * sc), Vector3(-0.24, 1.42, -0.06), false, side_tasset_len],
		[Vector3(-0.015, hy - 0.226, 0.270 * sc), Vector3(0.24, -1.42, -0.06), false, side_tasset_len],
	]
	var n_tlames := 3 if lod >= U.LOD_HIGH else 2
	var t_cols := 5 if lod >= U.LOD_HIGH else 3
	for spec in tasset_specs:
		var pos: Vector3 = spec[0]
		var rot: Vector3 = spec[1]
		var is_front_t: bool = bool(spec[2])
		var tasset_len: float = float(spec[3])
		var basis := Basis.from_euler(rot)
		var lame_h := tasset_len / float(n_tlames) * 1.16

		# Twin vertical leather hanger straps + brass buckles suspending tasset cleanly from fauld hem
		if lod >= U.LOD_HIGH:
			var strap_len := 0.062 if is_front_t else 0.088
			var strap_up := 0.024 if is_front_t else 0.036
			for s_off in [-0.036 * sc, 0.036 * sc]:
				var s_f: float = s_off
				var st_c: Vector3 = pos + basis.y * strap_up + basis.z * s_f + basis.x * 0.012
				U.append_basis_box(b_leath, st_c, basis.x, basis.y, basis.z,
					Vector3(0.010, strap_len, 0.016), U.col_v(0.70, 0.12, 0.0, 1.0))
				U.append_buckle(b_trim, st_c + basis.x * 0.006 + basis.y * 0.006,
					basis.x, basis.y, 0.020, 0.020, 0.007, U.col_v(0.96, 0.84, 0.72, 1.0))

		for li in n_tlames:
			var lf := float(li)
			var f_top := lf / float(n_tlames)
			var f_bot := minf(1.0, f_top + lame_h / tasset_len)
			var w_top := lerpf(0.072, 0.058, f_top) * sc
			var w_bot := lerpf(0.082, 0.040, f_bot) * sc
			var grid: Array = []
			for r in 3:
				var vr := float(r) * 0.5 # 0 = bottom, 1 = top
				var f_y := lerpf(f_bot, f_top, vr)
				var hw := lerpf(w_bot, w_top, vr)
				var drop := -f_y * tasset_len
				var out_flare := (0.012 if not is_front_t else 0.006) + f_y * 0.036 + lf * 0.005
				var row := PackedVector3Array()
				row.resize(t_cols)
				for c in t_cols:
					var uc := float(c) / float(t_cols - 1)
					var sz := lerpf(-1.0, 1.0, uc) # -Z to +Z -> d_r(+Y) x d_c(+Z) == +X outward!
					var keel_x := (1.0 - absf(sz)) * 0.014 * sc
					var cup_x := -(sz * sz) * 0.014 * sc
					var point_y := (-(1.0 - absf(sz)) * 0.024 * (1.0 - vr)) if li == n_tlames - 1 else 0.0
					row[c] = pos + basis.y * (drop + point_y) + basis.z * (sz * hw) + basis.x * (out_flare + keel_x + cup_x)
				grid.append(row)
			U.append_curved_plate(
				b_iron, grid, 0.010, 0.0022, 0.0032,
				U.col_v(0.94 - lf * 0.04, 0.28, 0.0, 1.0),
				U.col_v(0.95, 0.84, 0.30, 1.0),
				U.col_v(0.40, 0.0, 0.0, 1.0),
				false
			)
			# Gold border molding along bottom edge of bottom tasset lame
			if li == n_tlames - 1:
				var brow: PackedVector3Array = grid[0]
				var bpts: Array[Vector3] = []
				for c in brow.size():
					bpts.append(brow[c] + basis.x * 0.005)
				U.append_filigree_arch(b_trim, bpts, 0.006, 0.006, U.lod_seg(5, 4, lod),
					U.col_v(0.98, 0.86, 0.90, 1.0), true)

	# 5c. Double-Layered Leather-and-Iron Sword-Belt + Ornate Buckle + Hanging Belt Tongue
	var belt_y := hy + 0.018
	var belt_sides := U.lod_seg(20, 14, lod, 10)
	# Primary horizontal heavy leather waist belt
	U.append_ring_band(b_leath, Vector3(0.006, belt_y, 0.0), 0.162 * sc, 0.196 * sc, 0.056, 0.018,
		belt_sides, U.col_v(0.76, 0.18, 0.0, 1.0), true)
	# Secondary diagonal sword-hanger hip belt dipping subtly toward left hip
	var diag_rings: Array = []
	for rk in 3:
		var dy := lerpf(-0.018, 0.018, float(rk) * 0.5)
		var dr := 0.006 if rk == 1 else 0.0
		var ring := PackedVector3Array()
		ring.resize(belt_sides)
		for i in belt_sides:
			var a := float(i) / float(belt_sides) * TAU
			var dip := -0.044 * maxf(0.0, -sin(a)) - 0.015 * cos(a)
			ring[i] = Vector3(0.006 + cos(a) * (0.172 * sc + dr), belt_y - 0.022 + dip + dy, sin(a) * (0.208 * sc + dr))
		diag_rings.append(ring)
	U.append_loft(b_leath, diag_rings, [0.0, 0.5, 1.0], true, true, true, null, null, U.col_v(0.72, 0.16, 0.0, 1.0))

	# Ornate 3D Gothic Pierced Belt Buckle (front center) + Iron Keeper Loops
	var bkl_p := Vector3(0.176 * sc, belt_y, 0.0)
	U.append_buckle(b_trim, bkl_p, Vector3.RIGHT, Vector3.UP, 0.068 * sc, 0.064 * sc, 0.018,
		U.col_v(0.98, 0.88, 0.94, 1.0))
	U.append_medallion(b_trim, bkl_p + Vector3(0.008, 0.0, 0.0), Vector3.RIGHT, Vector3.UP,
		0.018 * sc, 0.022 * sc, 0.010, U.col_v(1.0, 0.92, 0.98, 1.0), 4)

	# Hanging leather belt tongue + gilded pointed metal chape (tucked on right-front hip)
	if lod >= U.LOD_WEB:
		var t_base := Vector3(0.168 * sc, belt_y - 0.020, 0.056 * sc)
		var t_pts := [
			t_base,
			t_base + Vector3(0.012, -0.065, 0.010),
			t_base + Vector3(0.016, -0.145, 0.016),
			t_base + Vector3(0.012, -0.210, 0.018),
		]
		U.append_filigree_arch(b_leath, t_pts, 0.018 * sc, 0.007, 4, U.col_v(0.74, 0.15, 0.0, 1.0), false)
		# Pointed gilded metal strap-end chape
		var ch_p: Vector3 = t_pts[3]
		U.append_medallion(b_trim, ch_p + Vector3(0.002, -0.016, 0.0), Vector3.DOWN, Vector3.RIGHT,
			0.010, 0.018 * sc, 0.026, U.col_v(0.98, 0.88, 0.90, 1.0), 4)

		# Iron belt keeper loops around waist
		for ka in [-0.62, 0.62, -1.65, 1.65]:
			var kp := Vector3(0.006 + cos(ka) * 0.172 * sc, belt_y, sin(ka) * 0.206 * sc)
			var kout := Vector3(cos(ka), 0.0, sin(ka)).normalized()
			var klat := Vector3.UP.cross(kout).normalized()
			U.append_basis_box(b_iron, kp, kout, Vector3.UP, klat, Vector3(0.018, 0.062, 0.016),
				U.col_v(0.84, 0.60, 0.10, 1.0))

	# 5d. 2 Sculpted Leather Pouches, Hip Reliquary, Draped Belt Chain & Rear-Right Arming Dagger
	if lod >= U.LOD_WEB:
		# Pouch 1 (right-front hip) & Pouch 2 (left-side hip)
		var pouch_specs := [
			[Vector3(0.065 * sc, belt_y - 0.068, 0.214 * sc), Vector3(0.28, 0.0, 0.96).normalized()],
			[Vector3(-0.045 * sc, belt_y - 0.072, -0.216 * sc), Vector3(-0.22, 0.0, -0.97).normalized()],
		]
		for ps in pouch_specs:
			var pc: Vector3 = ps[0]
			var pout: Vector3 = ps[1]
			var plat := Vector3.UP.cross(pout).normalized()
			# Rounded pouch body + overhanging beveled leather lid flap + brass clasp
			U.append_basis_box(b_leath, pc, pout, Vector3.UP, plat,
				Vector3(0.036 * sc, 0.088 * sc, 0.072 * sc), U.col_v(0.72, 0.16, 0.0, 1.0))
			U.append_basis_box(b_leath, pc + Vector3(0.0, 0.022 * sc, 0.0) + pout * (0.006 * sc),
				pout, Vector3.UP, plat, Vector3(0.038 * sc, 0.044 * sc, 0.076 * sc), U.col_v(0.82, 0.24, 0.0, 1.0))
			U.append_medallion(b_trim, pc + pout * (0.024 * sc) + Vector3(0.0, 0.004, 0.0),
				pout, Vector3.UP, 0.011, 0.013, 0.007, U.col_v(0.98, 0.88, 0.85, 1.0), 4)

		# Ornate Hip Reliquary / Alchemical Canister on left-front waist
		var rel_p := Vector3(0.118 * sc, belt_y - 0.078, -0.172 * sc)
		U.append_basis_cylinder(b_trim, rel_p - Vector3(0.0, 0.042, 0.0), rel_p + Vector3(0.0, 0.042, 0.0),
			Vector3.UP, Vector3.BACK, Vector3.RIGHT, 0.018 * sc, 0.016 * sc, 8,
			U.col_v(0.96, 0.86, 0.90, 1.0), false)
		U.append_ring_band(b_iron, rel_p, 0.019 * sc, 0.019 * sc, 0.014, 0.005, 8,
			U.col_v(0.86, 0.62, 0.10, 1.0), false)

		# Draped hip belt chain swag on right waist
		var h_chain: Array[Vector3] = [
			Vector3(0.162 * sc, belt_y - 0.006, 0.075 * sc),
			Vector3(0.148 * sc, belt_y - 0.048, 0.145 * sc),
			Vector3(0.092 * sc, belt_y - 0.030, 0.204 * sc),
		]
		if lod >= U.LOD_HIGH:
			U.append_chain_links(b_trim, h_chain, 0.030, 0.0075, 0.0024, 4,
				U.col_v(0.94, 0.78, 0.80, 1.0))
		else:
			U.append_filigree_arch(b_trim, h_chain, 0.006, 0.006, 4,
				U.col_v(0.94, 0.78, 0.80, 1.0), false)

		# Compact Misericorde / Arming Dagger in Brass-Chaped Scabbard tucked across rear-right hip
		# Strictly inside x in [-0.175, -0.105], z in [-0.02, +0.22] -> clear of cloak (x <= -0.25) & legs!
		var dg_hilt := Vector3(-0.128 * sc, belt_y - 0.010, 0.188 * sc)
		var dg_tip := Vector3(-0.166 * sc, belt_y - 0.088, -0.022 * sc)
		var dg_dir := (dg_tip - dg_hilt).normalized()
		var dg_fr := U.ortho_frame_from_up(dg_dir)
		# Leather scabbard body
		var sc_start := dg_hilt + dg_dir * 0.062
		var sc_end := dg_tip - dg_dir * 0.022
		U.append_fluted_tube(b_leath, sc_start, sc_end, [0.015, 0.012, 0.007], [0.009, 0.008, 0.005],
			U.lod_seg(8, 6, lod), 0, 0.0, Vector3.ZERO, 0.0, true, true, 0.74, 0.15)
		# Brass scabbard throat locket & pointed chape tip
		U.append_basis_cylinder(b_trim, sc_start - dg_dir * 0.004, sc_start + dg_dir * 0.026,
			dg_fr[1], dg_fr[2], dg_fr[0], 0.016, 0.015, 6, U.col_v(0.96, 0.86, 0.88, 1.0), true)
		var ch_rings: Array = [U.ellipse_ring(sc_end, dg_fr[0], dg_fr[2], 0.0085, 0.006, 6),
			U.ellipse_ring(sc_end + dg_dir * 0.014, dg_fr[0], dg_fr[2], 0.0055, 0.004, 6)]
		U.append_loft(b_trim, ch_rings, [0.0, 0.7], true, false, true, null, dg_tip, U.col_v(0.98, 0.90, 0.88, 1.0))
		# Dagger miniature crossguard, wrapped grip & faceted pommel
		U.append_bevel_strip(b_trim, sc_start - dg_fr[0] * 0.044, sc_start + dg_fr[0] * 0.044,
			0.006, 0.006, U.col_v(0.98, 0.86, 0.90, 1.0))
		U.append_basis_cylinder(b_leath, dg_hilt - dg_dir * 0.010, sc_start,
			dg_fr[1], dg_fr[2], dg_fr[0], 0.010, 0.011, 6, U.col_v(0.68, 0.14, 0.0, 1.0), true)
		U.append_medallion(b_trim, dg_hilt - dg_dir * 0.018, -dg_dir, dg_fr[0],
			0.014, 0.014, 0.014, U.col_v(0.98, 0.88, 0.92, 1.0), 6)

	# 5e. Riveted Chainmail Hauberk Skirt & Waist Seam Core
	U.append_fluted_tube(b_mail, Vector3(0.0, hy - 0.24, 0.0), Vector3(0.0, hy + 0.045, 0.0),
		[0.168 * sc, 0.164 * sc, 0.150 * sc], [0.204 * sc, 0.196 * sc, 0.180 * sc],
		U.lod_seg(16, 12, lod, 10), 0, 0.0, Vector3.ZERO, 0.0, true, true, 0.62, 0.05)
	if lod >= U.LOD_WEB:
		U.append_joint_ellipsoid(b_mail, Vector3(0.005, hy + 0.02, 0.0),
			0.132 * sc, 0.078 * sc, 0.162 * sc, U.lod_seg(12, 8, lod), U.col_v(0.54, 0.04, 0.0, 1.0))


# ==============================================================================
# 6. HIPS / CUISSES: Fluted Thigh Armor + Lateral Flange + Thigh Harness Straps
# ==============================================================================

static func _build_hip(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	_is_enemy: bool,
	lod: int
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var hip_p: Vector3 = pose["hip_r"] if side > 0.0 else pose["hip_l"]
	var knee_p: Vector3 = pose["knee_r"] if side > 0.0 else pose["knee_l"]

	# 6a. Fluted Anatomical Thigh Cuisse with forward quadriceps keel ridge
	U.append_fluted_tube(b_iron, knee_p, hip_p,
		[0.073 * sc, 0.091 * sc, 0.102 * sc, 0.095 * sc],
		[0.069 * sc, 0.087 * sc, 0.097 * sc, 0.093 * sc],
		U.lod_seg(18, 12, lod, 8), 8, 0.0028 * sc, Vector3.RIGHT, 0.009 * sc,
		true, true, 0.94, 0.68)

	# Gilded anterior thigh keel ridge & upper rolled trim lip
	var leg_up := (hip_p - knee_p).normalized()
	U.append_bevel_strip(b_trim,
		knee_p.lerp(hip_p, 0.16) + Vector3(0.090 * sc, 0.0, 0.0),
		knee_p.lerp(hip_p, 0.78) + Vector3(0.105 * sc, 0.0, 0.0),
		0.008, 0.008, U.col_v(0.96, 0.82, 0.88, 1.0))

	# 6b. Outer Lateral Deflection Flange Plate + Leather Thigh Straps & Buckles (Desktop & Web)
	if lod >= U.LOD_WEB:
		var fl_grid: Array = []
		var fl_rows := 4 if lod >= U.LOD_HIGH else 3
		for r in fl_rows:
			var vr := float(r) / float(fl_rows - 1)
			var c_y := knee_p.lerp(hip_p, lerpf(0.24, 0.78, vr))
			var row := PackedVector3Array()
			row.resize(3)
			var hw := lerpf(0.036, 0.050, sin(vr * PI)) * sc
			for c in 3:
				var sx := lerpf(1.0, -1.0, float(c) * 0.5)
				var flare_z := side * (0.092 + (1.0 - absf(sx)) * 0.018) * sc
				row[c] = c_y + Vector3(sx * hw, 0.0, flare_z)
			fl_grid.append(row)
		U.append_curved_plate(
			b_iron, fl_grid, 0.008, 0.002, 0.0,
			U.col_v(0.92, 0.25, 0.0, 1.0),
			U.col_v(0.94, 0.80, 0.25, 1.0),
			U.col_v(0.42, 0.0, 0.0, 1.0),
			side < 0.0
		)

		# Twin leather thigh-harness straps + side brass buckles (Desktop)
		# Contoured +0.012m outside max fluted cuisse + anterior keel radius -> ZERO Z-fighting!
		if lod >= U.LOD_HIGH:
			var th_rxs := [0.073 * sc, 0.091 * sc, 0.102 * sc, 0.095 * sc]
			var th_rzs := [0.069 * sc, 0.087 * sc, 0.097 * sc, 0.093 * sc]
			for frac in [0.30, 0.64]:
				var sp := knee_p.lerp(hip_p, frac)
				var bkl_dir := Vector3(-0.2, 0.0, side).normalized()
				var sr := _append_contoured_limb_strap(
					b_leath, knee_p, hip_p, frac, th_rxs, th_rzs,
					0.0028 * sc, Vector3.RIGHT, 0.009 * sc,
					0.012, 0.011, 18, bkl_dir
				)
				U.append_buckle(b_trim, sp + bkl_dir * (sr + 0.003),
					bkl_dir, leg_up, 0.020, 0.022, 0.007,
					U.col_v(0.96, 0.84, 0.70, 1.0))

			# Upper poleyn articulation lame mounted cleanly on lower thigh cuisse (hip bone)
			# so during 110 deg ice/frost-nova kneel it hugs the thigh and NEVER floats off in mid-air!
			var u_grid: Array = []
			var uc_cols := 5
			for r in 2:
				var vr := float(r)
				var y_off: float = lerpf(0.056, 0.090, vr) * sc
				var row := PackedVector3Array()
				row.resize(uc_cols)
				for c in uc_cols:
					var ang := lerpf(-1.05, 1.05, float(c) / float(uc_cols - 1))
					var rr := 0.074 * sc
					row[c] = knee_p + leg_up * y_off + Vector3(cos(ang) * rr + 0.022 * sc, 0.0, sin(ang) * rr + side * 0.004)
				u_grid.append(row)
			U.append_curved_plate(
				b_iron, u_grid, 0.008, 0.002, 0.002,
				U.col_v(0.90, 0.30, 0.0, 1.0),
				U.col_v(0.94, 0.82, 0.28, 1.0),
				U.col_v(0.42, 0.0, 0.0, 1.0),
				false
			)

	# 6c. Hip & Knee Seam-Sealing Balls
	if lod >= U.LOD_WEB:
		var js := U.lod_seg(10, 8, lod)
		U.append_joint_ellipsoid(b_iron, hip_p, 0.096 * sc, 0.092 * sc, 0.094 * sc, js, U.col_v(0.70, 0.06, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, hip_p + Vector3(0.0, 0.012, -side * 0.016),
			0.092 * sc, 0.090 * sc, 0.092 * sc, js, U.col_v(0.54, 0.04, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, knee_p, 0.072 * sc, 0.072 * sc, 0.068 * sc, U.lod_seg(8, 6, lod),
			U.col_v(0.54, 0.04, 0.0, 1.0))


# ==============================================================================
# 7. KNEES & GREAVES: Multi-Lame Winged Gothic Poleyns + Calf-Sculpted Greaves
# ==============================================================================

static func _build_knee(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var knee_p: Vector3 = pose["knee_r"] if side > 0.0 else pose["knee_l"]
	var ankle_p: Vector3 = pose["ankle_r"] if side > 0.0 else pose["ankle_l"]

	# 7a. Anatomically Contoured Calf-Sculpted Fluted Greave with crisp front shin keel
	# Lower ankle bell cuff extends cleanly down to y=0.078 to hood over the dark mail ankle gusset!
	var gr_bot := ankle_p - Vector3(0.0, 0.022, 0.0)
	var gr_rxs := [0.064 * sc, 0.060 * sc, 0.069 * sc, 0.084 * sc, 0.082 * sc, 0.070 * sc]
	var gr_rzs := [0.060 * sc, 0.056 * sc, 0.065 * sc, 0.078 * sc, 0.076 * sc, 0.066 * sc]
	U.append_fluted_tube(b_iron, gr_bot, knee_p,
		gr_rxs, gr_rzs,
		U.lod_seg(18, 12, lod, 8), 6, 0.0024 * sc, Vector3.RIGHT, 0.013 * sc,
		true, true, 0.92, 0.72)

	# Gilded shin keel crest running down greave front
	U.append_bevel_strip(b_trim,
		ankle_p + Vector3(0.068 * sc, 0.050, side * 0.004),
		knee_p + Vector3(0.080 * sc, -0.068, side * 0.006),
		0.009, 0.010, U.col_v(0.98, 0.86, 0.92, 1.0))

	# Sculpted Ankle Malleolus Guard Domes & Greave Straps (Desktop)
	if lod >= U.LOD_HIGH:
		for m_s in [-1.0, 1.0]:
			U.append_medallion(b_iron, ankle_p + Vector3(0.0, 0.010, m_s * 0.058 * sc),
				Vector3(0.0, 0.0, m_s), Vector3.UP, 0.022 * sc, 0.024 * sc, 0.011,
				U.col_v(0.90, 0.55, 0.10, 1.0), 6)

		# Twin greave leather closure straps + lateral buckles (contoured +0.012m outside flutes & shin keel!)
		var g_up := (knee_p - gr_bot).normalized()
		for frac in [0.32, 0.70]:
			var sp := gr_bot.lerp(knee_p, frac)
			var bkl_dir := Vector3(-0.12, 0.0, side).normalized()
			var sr := _append_contoured_limb_strap(
				b_leath, gr_bot, knee_p, frac, gr_rxs, gr_rzs,
				0.0024 * sc, Vector3.RIGHT, 0.013 * sc,
				0.012, 0.009, 18, bkl_dir
			)
			U.append_buckle(b_trim, sp + bkl_dir * (sr + 0.003),
				bkl_dir, g_up, 0.019, 0.020, 0.007,
				U.col_v(0.96, 0.84, 0.72, 1.0))

	# 7b. Multi-Lame Winged Gothic Poleyn (Zero shading pinch!)
	var pol_c := knee_p + Vector3(0.050 * sc, 0.005, side * 0.006)
	var p_segs := U.lod_seg(16, 10, lod, 8)
	var p_ys: Array[float] = [-0.068 * sc, -0.036 * sc, 0.0, 0.036 * sc, 0.068 * sc]
	var p_rxs: Array[float] = [0.034 * sc, 0.058 * sc, 0.068 * sc, 0.058 * sc, 0.036 * sc]
	var p_rzs: Array[float] = [0.048 * sc, 0.068 * sc, 0.076 * sc, 0.068 * sc, 0.050 * sc]
	var p_rings: Array = []
	var p_pvc: Array = []
	for k in 5:
		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(p_segs)
		rcol.resize(p_segs)
		var peak_k := 1.0 - absf(float(k) - 2.0) * 0.42
		for i in p_segs:
			var a := float(i) / float(p_segs) * TAU
			var ca := cos(a)
			var sa := sin(a)
			var prow := pow(maxf(0.0, ca), 2.6) * (0.036 if is_enemy else 0.028) * sc * peak_k
			ring[i] = pol_c + Vector3(ca * p_rxs[k] + prow, p_ys[k], sa * p_rzs[k])
			var wr := clampf(pow(maxf(0.0, ca), 2.4) * 0.88 * peak_k + 0.14, 0.0, 1.0)
			rcol[i] = U.col_v(lerpf(0.72, 0.98, peak_k), wr, 0.0, 1.0)
		p_rings.append(ring)
		p_pvc.append(rcol)
	U.append_loft(b_iron, p_rings, [0.0, 0.25, 0.5, 0.75, 1.0], true, true, true,
		null, null, U.COL_DEFAULT, [], p_pvc)

	# Gilded poleyn vertical medial keel arch
	var pk_pts: Array[Vector3] = [
		pol_c + Vector3(0.046 * sc, -0.064 * sc, 0.0),
		pol_c + Vector3(0.098 * sc, 0.0, 0.0),
		pol_c + Vector3(0.048 * sc, 0.066 * sc, 0.0),
	]
	U.append_filigree_arch(b_trim, pk_pts, 0.011, 0.012, U.lod_seg(6, 4, lod),
		U.col_v(0.98, 0.88, 0.94, 1.0), true)

	# Lower Poleyn Articulation Lame (Desktop; upper lame is emitted on hip bone so kneel never detaches!)
	# + Sculpted Outer Heart-Wing Fan Rondel (Desktop & Web)
	if lod >= U.LOD_WEB:
		if lod >= U.LOD_HIGH:
			var l_grid: Array = []
			var lc_cols := 5
			for r in 2:
				var vr := float(r)
				var y_off: float = -lerpf(0.056, 0.088, 1.0 - vr) * sc
				var row := PackedVector3Array()
				row.resize(lc_cols)
				for c in lc_cols:
					var ang := lerpf(-1.05, 1.05, float(c) / float(lc_cols - 1))
					var rr := 0.066 * sc
					row[c] = knee_p + Vector3(cos(ang) * rr + 0.022 * sc, y_off, sin(ang) * rr + side * 0.004)
				l_grid.append(row)
			U.append_curved_plate(
				b_iron, l_grid, 0.008, 0.002, 0.002,
				U.col_v(0.90, 0.30, 0.0, 1.0),
				U.col_v(0.94, 0.82, 0.28, 1.0),
				U.col_v(0.42, 0.0, 0.0, 1.0),
				false
			)

		# Sculpted Outer Heart-Shaped Fan-Wing Rondel (clean separate curved plate -> 0 shading artifacts!)
		var fan_rows := 4 if lod >= U.LOD_HIGH else 3
		var fan_cols := 5 if lod >= U.LOD_HIGH else 3
		var fan_grid: Array = []
		var fan_c := knee_p + Vector3(0.012 * sc, 0.006, side * 0.082 * sc)
		for r in fan_rows:
			var sy := lerpf(-1.0, 1.0, float(r) / float(fan_rows - 1))
			var row := PackedVector3Array()
			row.resize(fan_cols)
			for c in fan_cols:
				var sx := lerpf(1.0, -1.0, float(c) / float(fan_cols - 1))
				var fw := (0.050 + 0.016 * (1.0 - sy * sy)) * sc
				var fh := (0.066 - 0.012 * absf(sx)) * sc
				var cup_z := side * (0.018 * (1.0 - sx * sx) + 0.010 * (1.0 - sy * sy)) * sc
				row[c] = fan_c + Vector3(sx * fw, sy * fh, cup_z)
			fan_grid.append(row)
		U.append_curved_plate(
			b_iron, fan_grid, 0.009, 0.0022, 0.0025,
			U.col_v(0.94, 0.30, 0.0, 1.0),
			U.col_v(0.96, 0.86, 0.38, 1.0),
			U.col_v(0.42, 0.0, 0.0, 1.0),
			side < 0.0
		)
		U.append_medallion(b_trim, fan_c + Vector3(0.0, 0.0, side * 0.028 * sc),
			Vector3(0.0, 0.0, side), Vector3.UP, 0.020 * sc, 0.022 * sc, 0.010,
			U.col_v(0.98, 0.88, 0.94, 1.0), 4)

		# Rear knee leather hinge strap
		U.append_basis_box(b_leath, knee_p + Vector3(-0.068 * sc, 0.0, 0.0),
			Vector3.LEFT, Vector3.UP, Vector3.BACK, Vector3(0.010, 0.024, 0.112 * sc),
			U.col_v(0.65, 0.10, 0.0, 1.0))

	# 7c. Knee & Ankle Seam Seals
	if lod >= U.LOD_WEB:
		U.append_joint_ellipsoid(b_iron, knee_p, 0.073 * sc, 0.073 * sc, 0.069 * sc, U.lod_seg(10, 8, lod),
			U.col_v(0.74, 0.08, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, knee_p + Vector3(-0.014, 0.0, 0.0),
			0.068 * sc, 0.068 * sc, 0.064 * sc, U.lod_seg(8, 6, lod), U.col_v(0.54, 0.04, 0.0, 1.0))
		U.append_joint_ellipsoid(b_mail, ankle_p, 0.061 * sc, 0.062 * sc, 0.057 * sc, U.lod_seg(10, 8, lod),
			U.col_v(0.28, 0.0, 0.0, 1.0))


# ==============================================================================
# 8. FEET: 6-Lame Articulated Gothic Sabatons + Pointed Solleret + Rowel Spurs
# ==============================================================================

static func _sabaton_arch_ring(
	cb: Vector3,
	by: Vector3,
	bz: Vector3,
	hw: float,
	yt: float,
	keel_h: float,
	base_y: float,
	curved: bool
) -> PackedVector3Array:
	# Sleek Gothic curved sabaton arch cross-section (CW outward advancing along +bx; +bz x +bx == +by!)
	var h := maxf(0.004, yt - base_y)
	if curved:
		return PackedVector3Array([
			cb + bz * hw + by * base_y,
			cb + bz * (hw * 0.96) + by * (base_y + h * 0.38),
			cb + bz * (hw * 0.78) + by * (base_y + h * 0.74),
			cb + bz * (hw * 0.42) + by * (base_y + h * 0.94),
			cb + by * (yt + keel_h),
			cb - bz * (hw * 0.42) + by * (base_y + h * 0.94),
			cb - bz * (hw * 0.78) + by * (base_y + h * 0.74),
			cb - bz * (hw * 0.96) + by * (base_y + h * 0.38),
			cb - bz * hw + by * base_y,
			cb + by * base_y,
		])
	return PackedVector3Array([
		cb + bz * hw + by * base_y,
		cb + bz * (hw * 0.86) + by * (base_y + h * 0.68),
		cb + by * (yt + keel_h),
		cb - bz * (hw * 0.86) + by * (base_y + h * 0.68),
		cb - bz * hw + by * base_y,
		cb + by * base_y,
	])


static func _build_foot(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = pose["bulk"]
	var ankle_p: Vector3 = pose["ankle_r"] if side > 0.0 else pose["ankle_l"]
	var yaw_rad := deg_to_rad(-26.0) if side > 0.0 else deg_to_rad(12.0)

	# 8a. Sculpted Ankle Collar + Dark Chainmail/Leather Ankle Gusset Ball (strictly y >= 0.055)
	# Tapers cleanly inside greave bell cuff with darkened top cap & dark mail gusset ball so
	# extreme rear-foot plantarflexion reveals authentic dark mail/leather with ZERO bright white disc!
	var cuff_segs := U.lod_seg(14, 10, lod, 8)
	var cuff_rings: Array = [
		U.ellipse_ring(Vector3(ankle_p.x, 0.055, ankle_p.z), Vector3.RIGHT, Vector3.BACK, 0.065 * sc, 0.061 * sc, cuff_segs),
		U.ellipse_ring(Vector3(ankle_p.x, 0.088, ankle_p.z), Vector3.RIGHT, Vector3.BACK, 0.064 * sc, 0.060 * sc, cuff_segs),
		U.ellipse_ring(Vector3(ankle_p.x, 0.114, ankle_p.z), Vector3.RIGHT, Vector3.BACK, 0.052 * sc, 0.049 * sc, cuff_segs),
	]
	U.append_loft(b_iron, cuff_rings, [0.0, 0.55, 1.0], true, true, true,
		null, Vector3(ankle_p.x, 0.104, ankle_p.z), U.COL_DEFAULT,
		[U.col_v(0.84, 0.30, 0.0, 1.0), U.col_v(0.88, 0.38, 0.0, 1.0), U.col_v(0.25, 0.0, 0.0, 1.0)])
	# Dark chainmail & leather ankle gusset ball centered at ankle_p (y=0.10) sealing extreme ankle bend
	U.append_joint_ellipsoid(b_mail, ankle_p + Vector3(0.0, 0.004, 0.0),
		0.058 * sc, 0.060 * sc, 0.055 * sc, U.lod_seg(10, 8, lod, 6), U.col_v(0.25, 0.0, 0.0, 1.0))
	U.append_joint_ellipsoid(b_leath, Vector3(ankle_p.x, 0.116, ankle_p.z),
		0.053 * sc, 0.022 * sc, 0.050 * sc, U.lod_seg(10, 8, lod, 6), U.col_v(0.25, 0.0, 0.0, 1.0))

	var basis := Basis(Vector3.UP, yaw_rad)
	var bx := basis.x
	var by := Vector3.UP
	var bz := basis.z
	var heel_base := Vector3(ankle_p.x, 0.0, ankle_p.z) - bx * (0.062 * sc)

	# 8b. Grounded Dark Leather Sole Base + Armored Heel Cup (strictly flat at y == 0.0!)
	var sole_stations := [
		[0.000, 0.015, 0.049 * sc],
		[0.075 * sc, 0.015, 0.058 * sc],
		[0.165 * sc, 0.015, 0.061 * sc],
		[0.240 * sc, 0.014, 0.044 * sc],
		[0.292 * sc, 0.012, 0.018 * sc],
	]
	var s_rings: Array = []
	var s_vs: Array[float] = []
	for si in sole_stations.size():
		var st: Array = sole_stations[si]
		var dx: float = st[0]; var yt: float = st[1]; var hw: float = st[2]
		var cb := heel_base + bx * dx
		# 6-pt CW outward cross-section advancing along +bx (right-handed: +bz x +bx == +by!)
		s_rings.append(PackedVector3Array([
			cb + bz * hw + by * 0.001,
			cb + bz * (hw * 0.92) + by * yt,
			cb + by * (yt + 0.002),
			cb - bz * (hw * 0.92) + by * yt,
			cb - bz * hw + by * 0.001,
			cb + by * 0.000,
		]))
		s_vs.append(float(si) / float(sole_stations.size() - 1))
	U.append_loft(b_leath, s_rings, s_vs, false, true, true,
		heel_base - bx * 0.008 + by * 0.008, heel_base + bx * (0.308 * sc) + by * 0.007,
		U.col_v(0.58, 0.10, 0.0, 1.0))

	# 8c. Armored Heel Counter Cup (y = 0.010 .. 0.115)
	var use_curved := lod >= U.LOD_WEB
	var hc_rings: Array = []
	var hc_stations := [
		[-0.004 * sc, 0.090 * sc, 0.052 * sc],
		[0.032 * sc, 0.114 * sc, 0.062 * sc],
		[0.074 * sc, 0.112 * sc, 0.064 * sc],
	]
	for si in hc_stations.size():
		var st: Array = hc_stations[si]
		var dx: float = st[0]; var yt: float = st[1]; var hw: float = st[2]
		hc_rings.append(_sabaton_arch_ring(heel_base + bx * dx, by, bz, hw, yt, 0.003 * sc, 0.010, use_curved))
	U.append_loft(b_iron, hc_rings, [0.0, 0.5, 1.0], true, true, true,
		heel_base - bx * 0.014 + by * 0.048, null, U.col_v(0.90, 0.35, 0.0, 1.0))

	# 8d. 6 Sleek Curved Overlapping Gothic Instep Lames + Pointed Solleret Toe Cap
	var n_slames := 6 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 3)
	var foot_start := 0.064 * sc
	var foot_end := 0.256 * sc
	for li in n_slames:
		var f0 := float(li) / float(n_slames)
		var f1 := minf(1.0, float(li + 1) / float(n_slames) + 0.045)
		var l_rings: Array = []
		var l_cols: Array = []
		for rk in 3:
			var u_rk := float(rk) * 0.5
			var f := lerpf(f0, f1, u_rk)
			var dx := lerpf(foot_start, foot_end, f)
			# Smooth anatomical instep curve tapering organically from ankle to toe box
			var yt := lerpf(0.114, 0.042, pow(f, 0.80)) * sc
			var hw := lerpf(0.064, 0.040, pow(f, 1.32)) * sc
			# Subtle imbricated Gothic plate overlap step (rear rides smoothly over next lame; zero accordion wedges!)
			var step_h := (0.0024 if rk == 0 else (0.0020 if rk == 1 else -0.0004)) * sc
			var step_w := (0.0020 if rk == 0 else (0.0014 if rk == 1 else 0.0)) * sc
			var keel_h := (0.0045 if rk == 1 else 0.0038) * sc
			l_rings.append(_sabaton_arch_ring(heel_base + bx * dx, by, bz, hw + step_w, yt + step_h, keel_h, 0.010, use_curved))
			var col_k := U.col_v(0.94, 0.72, 0.14, 1.0) if rk == 0 else (U.col_v(0.92, 0.42, 0.0, 1.0) if rk == 1 else U.col_v(0.56, 0.12, 0.0, 1.0))
			l_cols.append(col_k)
		U.append_loft(b_iron, l_rings, [0.0, 0.5, 1.0], true, true, true, null, null, U.COL_DEFAULT, l_cols)

	# Pointed Gothic Solleret Toe Cap (strictly y >= 0.006, smooth curved arch tapering to crisp tip)
	var toe_base := heel_base + bx * (0.244 * sc)
	var toe_tip := heel_base + bx * ((0.324 if is_enemy else 0.312) * sc) + by * 0.014
	var t_r0 := _sabaton_arch_ring(toe_base, by, bz, 0.044 * sc, 0.044 * sc, 0.004 * sc, 0.007, use_curved)
	var t_r1 := _sabaton_arch_ring(toe_base + bx * (0.042 * sc), by, bz, 0.023 * sc, 0.026 * sc, 0.003 * sc, 0.008, use_curved)
	U.append_loft(b_iron, [t_r0, t_r1], [0.0, 0.72], true, true, true, null, toe_tip,
		U.col_v(0.96, 0.85, 0.15, 1.0))

	# Gilded instep ridge strip down sabaton centerline
	U.append_bevel_strip(b_trim,
		heel_base + bx * (0.072 * sc) + by * (0.118 * sc),
		heel_base + bx * (0.278 * sc) + by * (0.034 * sc),
		0.006, 0.006, U.col_v(0.98, 0.88, 0.90, 1.0))

	# 8e. Sculpted Knight Rowel Spur on Heel Cup (strictly y >= 0.042!)
	if lod >= U.LOD_WEB:
		var sp_y := 0.054
		var yoke_pts: Array[Vector3] = [
			heel_base + bx * (0.048 * sc) - bz * (0.058 * sc) + by * sp_y,
			heel_base + bx * (0.002 * sc) - bz * (0.054 * sc) + by * sp_y,
			heel_base - bx * (0.018 * sc) + by * sp_y,
			heel_base + bx * (0.002 * sc) + bz * (0.054 * sc) + by * sp_y,
			heel_base + bx * (0.048 * sc) + bz * (0.058 * sc) + by * sp_y,
		]
		U.append_filigree_arch(b_trim, yoke_pts, 0.0055, 0.0055, 4, U.col_v(0.96, 0.86, 0.85, 1.0), false)
		# Rearward spur neck shank
		var neck0 := heel_base - bx * (0.016 * sc) + by * sp_y
		var neck1 := heel_base - bx * (0.058 * sc) + by * (sp_y + 0.004)
		U.append_basis_cylinder(b_trim, neck0, neck1, -bx, by, bz, 0.006, 0.0045, 6,
			U.col_v(0.96, 0.86, 0.85, 1.0), true)
		# 6-point star rowel wheel (center y = 0.058, radius = 0.015 -> min_y = 0.043 >= 0.04!)
		var rowel_c := neck1 - bx * 0.008
		var n_pts := 6 if lod >= U.LOD_HIGH else 4
		var star_r0 := PackedVector3Array()
		var star_r1 := PackedVector3Array()
		var star_n := n_pts * 2
		star_r0.resize(star_n)
		star_r1.resize(star_n)
		for k in star_n:
			var a := float(k) / float(star_n) * TAU
			var rr := 0.015 if (k % 2 == 0) else 0.0065
			# Advancing along +bz: ax_x = by, ax_y = bz, ax_z = bx -> by x bz == bx (right-handed!)
			var off_rh := by * (cos(a) * rr) + bx * (sin(a) * rr)
			star_r0[k] = rowel_c - bz * 0.0025 + off_rh
			star_r1[k] = rowel_c + bz * 0.0025 + off_rh
		U.append_loft(b_trim, [star_r0, star_r1], [0.0, 1.0], false, true, true,
			rowel_c - bz * 0.004, rowel_c + bz * 0.004, U.col_v(1.0, 0.92, 0.95, 1.0))

		# Instep leather spur strap + side buckle
		U.append_buckle(b_trim, heel_base + bx * (0.052 * sc) + bz * (side * 0.062 * sc) + by * 0.058,
			bz * side, by, 0.016, 0.018, 0.006, U.col_v(0.96, 0.84, 0.72, 1.0))


# ==============================================================================
# Helper: Contoured Fluted-Limb Leather Strap (Guaranteed Positive Clearance!)
# ==============================================================================

static func _append_contoured_limb_strap(
	b_leath: Dictionary,
	p0: Vector3,
	p1: Vector3,
	frac: float,
	rx_list: Array,
	rz_list: Array,
	flute_amp: float,
	keel_dir: Vector3,
	keel_amp: float,
	clearance: float,
	half_h: float,
	sides: int,
	sample_dir: Vector3
) -> float:
	# Evaluates exact fluted limb + anterior keel cross-section at `frac`, then wraps a 3-ring
	# crowned watertight leather band strictly +`clearance` (0.010..0.012m) outside the maximum
	# underlying steel radius -> ZERO Z-fighting anywhere along thighs, greaves, or arms!
	# Returns the outer strap radius along `sample_dir` for flush brass buckle placement.
	var diff := p1 - p0
	var seg_len := diff.length()
	if seg_len < 1e-4 or rx_list.size() < 2:
		return 0.07
	var frame := U.ortho_frame_from_up(diff / seg_len)
	var ax_x: Vector3 = frame[0]
	var ax_y: Vector3 = frame[1]
	var ax_z: Vector3 = frame[2]

	var n_st := rx_list.size()
	var f_idx := clampf(frac, 0.0, 1.0) * float(n_st - 1)
	var i0 := clampi(int(floor(f_idx)), 0, n_st - 1)
	var i1 := mini(n_st - 1, i0 + 1)
	var lt := f_idx - float(i0)
	var rx_base := lerpf(float(rx_list[i0]), float(rx_list[i1]), lt)
	var rz_base := lerpf(float(rz_list[i0]), float(rz_list[i1]), lt)
	var end_fade := sin(clampf(frac, 0.0, 1.0) * PI)
	var max_flute := absf(flute_amp) * (0.25 + 0.75 * end_fade)

	var has_keel := keel_amp > 1e-5 and keel_dir.length_squared() > 1e-8
	var k_local := Vector2.ZERO
	if has_keel:
		var kd := keel_dir - ax_y * ax_y.dot(keel_dir)
		if kd.length_squared() > 1e-8:
			kd = kd.normalized()
			k_local = Vector2(kd.dot(ax_x), kd.dot(ax_z)).normalized()
		else:
			has_keel = false

	var c := p0.lerp(p1, frac)
	var step := TAU / float(sides)
	var rings: Array = []
	var rcols: Array = [
		U.col_v(0.56, 0.08, 0.0, 1.0),
		U.col_v(0.76, 0.22, 0.0, 1.0),
		U.col_v(0.56, 0.08, 0.0, 1.0),
	]
	for rk in 3:
		var dy := lerpf(-half_h, half_h, float(rk) * 0.5)
		var crown := 0.0028 if rk == 1 else 0.0
		var ring := PackedVector3Array()
		ring.resize(sides)
		for i in sides:
			var ang := float(i) * step
			var ca := cos(ang)
			var sa := sin(ang)
			var keel_val := 0.0
			if has_keel:
				var k_dot := maxf(0.0, ca * k_local.x + sa * k_local.y)
				keel_val = pow(k_dot, 2.8) * keel_amp * (0.35 + 0.65 * end_fade)
			var r_add := max_flute + clearance + crown
			var lx := ca * (rx_base + r_add) + (k_local.x * keel_val if has_keel else 0.0)
			var lz := sa * (rz_base + r_add) + (k_local.y * keel_val if has_keel else 0.0)
			ring[i] = c + ax_y * dy + ax_x * lx + ax_z * lz
		rings.append(ring)

	U.append_loft(b_leath, rings, [0.0, 0.5, 1.0], true, true, true, null, null, U.col_v(0.74, 0.16, 0.0, 1.0), rcols)

	# Compute exact outer strap radius along `sample_dir` for flush buckle seating
	var sd := sample_dir - ax_y * ax_y.dot(sample_dir)
	var sd_n := sd.normalized() if sd.length_squared() > 1e-8 else ax_x
	var sc_x := sd_n.dot(ax_x)
	var sc_z := sd_n.dot(ax_z)
	var k_s := pow(maxf(0.0, sc_x * k_local.x + sc_z * k_local.y), 2.8) * keel_amp * (0.35 + 0.65 * end_fade) if has_keel else 0.0
	return Vector2(sc_x * (rx_base + max_flute + clearance + 0.0028), sc_z * (rz_base + max_flute + clearance + 0.0028)).length() + k_s
