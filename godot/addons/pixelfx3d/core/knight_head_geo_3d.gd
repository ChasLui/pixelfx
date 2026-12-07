extends RefCounted

# ==============================================================================
# Pixelfx3D Knight Head, Helm, Visor, Crown, Plume & Crucible Horn Sculpture
# ==============================================================================
# Modular 100x character detail builder owned by head-geo.
# World-space rest-pose coordinates match U.knight_pose(is_enemy); meshes_3d.gd
# applies the -neck_origin offset when assembling HeadPivot / KnightSkeleton.
#
# Public API:
#   - append_head_geo(buckets: Dictionary, is_enemy: bool, lod: int = U.LOD_HIGH)
#   - append_visor_geo(b_visor: Dictionary, is_enemy: bool, lod: int = U.LOD_HIGH)
#
# Vertex COLOR Contract (Desktop; never encode Web tags here):
#   COLOR.r = cavity AO [0.25..1.0], COLOR.g = edge wear [0..1],
#   COLOR.b = filigree/trim mask [0..1], COLOR.a = 1.0.
# ==============================================================================

const U = preload("res://addons/pixelfx3d/core/knight_geo_utils_3d.gd")


# ==============================================================================
# Public API
# ==============================================================================

static func append_head_geo(
	buckets: Dictionary,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	var pose := U.knight_pose(is_enemy)
	if is_enemy:
		_build_enemy_head(buckets, pose, lod)
	else:
		_build_caster_head(buckets, pose, lod)


static func append_visor_geo(
	b_visor: Dictionary,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	# Crisp recessed glowing ocular visor ribbon behind the overhanging brow &
	# sparrow-beak / vertical face-bar gap.
	# UV.x spans [0.0 .. 1.0] smoothly left-to-right (-max_ang .. +max_ang) so
	# _SHADER_VISOR_CORE places twin eye cores at UV.x ≈ 0.34, 0.66 and dark
	# nasal septum at UV.x ≈ 0.50. UV.y spans [0.0 .. 1.0] bottom-to-top.
	var pose := U.knight_pose(is_enemy)
	var hy: float = pose["head_y"]
	var h_sc := 1.04 if is_enemy else 1.0

	var segs_u := U.lod_seg(20, 12, lod, 8)
	var segs_v := 2 if lod >= U.LOD_WEB else 1

	var y_eye := (1.706 if is_enemy else 1.703) + hy
	var slit_h := 0.025 if is_enemy else 0.021
	var max_ang := 0.94 if is_enemy else 0.86

	var verts: PackedVector3Array = b_visor["v"]
	var norms: PackedVector3Array = b_visor["n"]
	var uvs: PackedVector2Array = b_visor["uv"]
	var cols: PackedColorArray = b_visor["col"]
	var indices: PackedInt32Array = b_visor["idx"]

	var v_start := verts.size()
	var n_u := segs_u + 1
	var n_v := segs_v + 1
	var total := n_u * n_v
	verts.resize(v_start + total)
	norms.resize(v_start + total)
	uvs.resize(v_start + total)
	cols.resize(v_start + total)

	var v_col := U.col_v(1.0, 0.0, 0.0, 1.0)
	for rv in n_v:
		var v := float(rv) / float(segs_v)
		# Gentle vertical outward camber so the recessed slit catches oblique 3/4 views
		var v_bulge := sin(v * PI) * 0.0028
		for cu in n_u:
			var u := float(cu) / float(segs_u)
			var ang := lerpf(-max_ang, max_ang, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var az := absf(ang) / max_ang
			# Nestled cleanly behind the overhanging brow (~0.175-0.186 x) and
			# enemy vertical cage face-bars (~0.188 x), yet well proud of inner shadow shell
			var prow := (0.044 if is_enemy else 0.040) * pow(maxf(0.0, ca), 2.3)
			var x := 0.026 + ca * (0.118 * h_sc) + prow + v_bulge
			var z := sa * (0.114 * h_sc)
			# Predatory V-dip at nasal bridge, narrowing toward temples
			var y_dip := (-0.011 if is_enemy else -0.007) * (1.0 - az)
			var h_loc := slit_h * (1.0 - 0.44 * az * az)
			var y := y_eye + y_dip + (v - 0.5) * h_loc
			var k := v_start + rv * n_u + cu
			verts[k] = Vector3(x, y, z)
			norms[k] = Vector3(ca, (v - 0.5) * 0.16, sa).normalized()
			uvs[k] = Vector2(u, v)
			cols[k] = v_col

	# Emit CW outward triangles: (r+1, c) - (r, c) ≈ +Y, (r, c+1) - (r, c) ≈ +Z
	# Outward normal = (oc - oa).cross(ob - oa) = (+Y) x (+Z) = +X (forward/outward)
	for rv in segs_v:
		for cu in segs_u:
			var oa := v_start + rv * n_u + cu
			var ob := oa + 1
			var oc := oa + n_u
			var od := oc + 1
			indices.append(oa); indices.append(ob); indices.append(oc)
			indices.append(ob); indices.append(od); indices.append(oc)

	b_visor["v"] = verts
	b_visor["n"] = norms
	b_visor["uv"] = uvs
	b_visor["col"] = cols
	b_visor["idx"] = indices


# ==============================================================================
# CASTER: Heroic Gothic Armet / Sallet with Circlet Crown, Sparrow-Beak Visor,
#         Lobster-Tail Nape, Mail Aventail & Sweeping Horsehair/Silk Plume
# ==============================================================================

static func _build_caster_head(buckets: Dictionary, pose: Dictionary, lod: int) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leather: Dictionary = buckets["leather"]
	var b_cloth: Dictionary = buckets["cloth"]

	_append_caster_skull(b_iron, b_mail, pose, lod)
	_append_caster_comb_and_finial(b_iron, b_trim, pose, lod)
	_append_caster_brow_and_circlet(b_iron, b_trim, pose, lod)
	_append_caster_sparrow_visor(b_iron, b_trim, pose, lod)
	_append_caster_bevor_and_nape(b_iron, b_trim, pose, lod)
	_append_mail_aventail(b_mail, pose, false, lod)
	_append_leather_chin_straps(b_leather, b_trim, pose, false, lod)
	_append_caster_plume(b_cloth, pose, lod)


static func _append_caster_skull(
	b_iron: Dictionary,
	b_mail: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	# 24x11 desktop, 16x8 web, 12x6 ghost anatomically contoured fluted Gothic skull bowl
	var sides := U.lod_seg(24, 16, lod, 12)
	var levels_all := [
		# [y, x_off, rx, rz, brow_fwd, nape_back, flute_amp, keel_amp, ao_base, wear_base]
		[1.652 + hy, 0.008, 0.114, 0.106, 0.000, 0.018, 0.0025, 0.003, 0.50, 0.06],
		[1.682 + hy, 0.014, 0.118, 0.110, 0.004, 0.014, 0.0035, 0.005, 0.56, 0.10],
		[1.708 + hy, 0.018, 0.120, 0.114, 0.014, 0.010, 0.0042, 0.007, 0.52, 0.14],
		[1.728 + hy, 0.022, 0.130, 0.120, 0.036, 0.006, 0.0055, 0.010, 0.84, 0.62],
		[1.748 + hy, 0.020, 0.132, 0.121, 0.030, 0.004, 0.0062, 0.012, 0.94, 0.36],
		[1.772 + hy, 0.014, 0.128, 0.117, 0.020, 0.002, 0.0065, 0.014, 0.96, 0.24],
		[1.798 + hy, 0.008, 0.120, 0.109, 0.012, 0.000, 0.0060, 0.015, 0.97, 0.24],
		[1.822 + hy, 0.002, 0.106, 0.095, 0.006, 0.000, 0.0050, 0.014, 0.98, 0.28],
		[1.844 + hy, -0.002, 0.086, 0.077, 0.003, 0.000, 0.0036, 0.011, 0.98, 0.34],
		[1.862 + hy, -0.005, 0.058, 0.051, 0.001, 0.000, 0.0020, 0.008, 0.99, 0.44],
		[1.874 + hy, -0.007, 0.028, 0.024, 0.000, 0.000, 0.0008, 0.005, 1.00, 0.60],
	]
	var keep_idx: Array[int]
	if lod >= U.LOD_HIGH:
		keep_idx = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	elif lod == U.LOD_WEB:
		keep_idx = [0, 2, 3, 5, 6, 8, 9, 10]
	else:
		keep_idx = [0, 3, 5, 7, 9, 10]

	var rings: Array = []
	var uv_vs: Array[float] = []
	var pvc: Array = []
	var n_lv := keep_idx.size()
	var step := TAU / float(sides)

	for r in n_lv:
		var lv: Array = levels_all[keep_idx[r]]
		var y: float = lv[0]
		var x_off: float = lv[1]
		var rx: float = lv[2]
		var rz: float = lv[3]
		var brow_fwd: float = lv[4]
		var nape_back: float = lv[5]
		var flute_amp: float = lv[6]
		var keel_amp: float = lv[7]
		var ao_b: float = lv[8]
		var wear_b: float = lv[9]

		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(sides)
		rcol.resize(sides)

		for i in sides:
			var ang := float(i) * step
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var back := maxf(0.0, -ca)
			# Crisp medial Gothic keel (front & back spine) + 10 radial flutes on crown sides
			var medial := pow(absf(ca), 5.0)
			var flute_mask := clampf(1.0 - pow(front, 2.0) * 0.72, 0.15, 1.0)
			var flute_wave := cos(ang * 10.0)
			var flute_r := flute_wave * flute_amp * flute_mask
			var x := x_off + ca * (rx + flute_r) + pow(front, 2.6) * brow_fwd - pow(back, 2.2) * nape_back
			var z := sa * (rz + flute_r)
			var y_loc := y + medial * keel_amp * 0.55 - pow(front, 3.0) * (0.008 if (y > 1.71 + hy and y < 1.75 + hy) else 0.0)
			ring[i] = Vector3(x, y_loc, z)

			var trough_ao := lerpf(0.76, 1.0, flute_wave * 0.5 + 0.5)
			var ao := ao_b * trough_ao
			var wear := maxf(wear_b, maxf(pow(maxf(0.0, flute_wave), 2.4) * 0.45 * flute_mask, medial * 0.65))
			# Recessed ocular shadow right beneath the brow
			if y < 1.715 + hy and front > 0.35:
				ao *= 0.58
			rcol[i] = U.col_v(ao, wear, 0.0, 1.0)

		rings.append(ring)
		uv_vs.append(float(r) / float(n_lv - 1))
		pvc.append(rcol)

	U.append_loft(b_iron, rings, uv_vs, true, true, true,
		Vector3(0.010, 1.635 + hy, 0.0), Vector3(-0.008, 1.882 + hy, 0.0),
		U.COL_DEFAULT, [], pvc)

	# Dark inner cranial shadow core behind ocular slit so no light ever leaks through gaps
	if lod >= U.LOD_WEB:
		var inner_sides := U.lod_seg(12, 8, lod)
		U.append_joint_ellipsoid(b_mail, Vector3(0.022, 1.685 + hy, 0.0),
			0.102, 0.094, 0.096, inner_sides, U.col_v(0.28, 0.0, 0.0, 1.0))


static func _append_caster_comb_and_finial(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	# 1. Sharp Gothic medial steel comb sweeping continuously from brow crown to occiput
	var crest_pts := [
		Vector3(0.146, 1.762 + hy, 0.0),
		Vector3(0.108, 1.812 + hy, 0.0),
		Vector3(0.052, 1.856 + hy, 0.0),
		Vector3(-0.008, 1.874 + hy, 0.0),
		Vector3(-0.068, 1.860 + hy, 0.0),
		Vector3(-0.118, 1.814 + hy, 0.0),
		Vector3(-0.142, 1.748 + hy, 0.0),
	]
	var crest_hs := [0.018, 0.036, 0.050, 0.056, 0.048, 0.032, 0.016]
	var crest_ws := [0.007, 0.012, 0.015, 0.016, 0.014, 0.011, 0.006]

	var rings: Array = []
	var uv_vs: Array[float] = []
	var pvc: Array = []
	var ridge_spine: Array[Vector3] = []
	var n := crest_pts.size()

	for k in n:
		var p: Vector3 = crest_pts[k]
		var prev_p: Vector3 = crest_pts[maxi(0, k - 1)]
		var next_p: Vector3 = crest_pts[mini(n - 1, k + 1)]
		var tang := (next_p - prev_p).normalized()
		# tang lies in XY plane going from +X to -X; tang x +Z points UP/OUTWARD!
		var n_up := tang.cross(Vector3.BACK).normalized()
		var h: float = crest_hs[k]
		var w: float = crest_ws[k]
		var top_pt := p + n_up * h
		ridge_spine.append(top_pt + n_up * 0.002)

		# 6-point beveled Gothic comb profile: razor ridge -> beveled shoulders -> flared root
		# Advancing along +tang: ax_x = +n_up, ax_z = +Z -> ax_x x tang = n_up x tang = -Z?
		# Check: tang = (-1, 0, 0), n_up = (0, 1, 0). ax_x x tang = (0,1,0) x (-1,0,0) = (0,0,+1) = +Z!
		# So ring order: +n_up -> +Z -> -n_up -> -Z is CW OUTWARD!
		rings.append(PackedVector3Array([
			top_pt,
			p + n_up * (h * 0.42) + Vector3(0.0, 0.0, w * 0.72),
			p - n_up * 0.018 + Vector3(0.0, 0.0, w),
			p - n_up * 0.028,
			p - n_up * 0.018 - Vector3(0.0, 0.0, w),
			p + n_up * (h * 0.42) - Vector3(0.0, 0.0, w * 0.72),
		]))
		uv_vs.append(float(k) / float(n - 1))
		pvc.append(PackedColorArray([
			U.col_v(1.0, 0.88, 0.0, 1.0),
			U.col_v(0.92, 0.42, 0.0, 1.0),
			U.col_v(0.54, 0.10, 0.0, 1.0),
			U.col_v(0.45, 0.00, 0.0, 1.0),
			U.col_v(0.54, 0.10, 0.0, 1.0),
			U.col_v(0.92, 0.42, 0.0, 1.0),
		]))

	U.append_loft(b_iron, rings, uv_vs, false, true, true, null, null, U.COL_DEFAULT, [], pvc)

	# 2. Engraved gold spine molding riding the comb ridge
	var arch_sides := U.lod_seg(6, 4, lod, 4)
	U.append_filigree_arch(b_trim, ridge_spine, 0.0055, 0.0065, arch_sides,
		U.col_v(0.98, 0.82, 0.92, 1.0), true)

	# 3. Pierced Gothic filigree crest finial & ornate gold plume socket cup
	var sock_base := Vector3(-0.042, 1.884 + hy, 0.0)
	var sock_dir := Vector3(-0.46, 0.89, 0.0).normalized()
	var sock_fr := U.ortho_frame_from_up(sock_dir, Vector3.BACK)
	var sx: Vector3 = sock_fr[0]
	var sy: Vector3 = sock_fr[1]
	var sz: Vector3 = sock_fr[2]
	var sock_sides := U.lod_seg(10, 6, lod, 6)
	var s_rings: Array = [
		U.ellipse_ring(sock_base - sy * 0.012, sx, sz, 0.018, 0.015, sock_sides),
		U.ellipse_ring(sock_base + sy * 0.008, sx, sz, 0.015, 0.013, sock_sides),
		U.ellipse_ring(sock_base + sy * 0.026, sx, sz, 0.024, 0.019, sock_sides),
		U.ellipse_ring(sock_base + sy * 0.042, sx, sz, 0.028, 0.022, sock_sides),
		U.ellipse_ring(sock_base + sy * 0.050, sx, sz, 0.021, 0.017, sock_sides),
	] if lod >= U.LOD_HIGH else [
		U.ellipse_ring(sock_base - sy * 0.010, sx, sz, 0.017, 0.014, sock_sides),
		U.ellipse_ring(sock_base + sy * 0.026, sx, sz, 0.026, 0.020, sock_sides),
		U.ellipse_ring(sock_base + sy * 0.048, sx, sz, 0.021, 0.017, sock_sides),
	]
	var s_uvs: Array = [0.0, 0.25, 0.55, 0.85, 1.0] if lod >= U.LOD_HIGH else [0.0, 0.55, 1.0]
	var s_cols: Array = [
		U.col_v(0.62, 0.25, 0.70, 1.0),
		U.col_v(0.84, 0.55, 0.85, 1.0),
		U.col_v(1.00, 0.88, 0.96, 1.0),
		U.col_v(0.98, 0.84, 0.92, 1.0),
		U.col_v(0.70, 0.40, 0.75, 1.0),
	] if lod >= U.LOD_HIGH else [
		U.col_v(0.66, 0.30, 0.72, 1.0),
		U.col_v(1.00, 0.88, 0.96, 1.0),
		U.col_v(0.74, 0.44, 0.78, 1.0),
	]
	U.append_loft(b_trim, s_rings, s_uvs, true, true, true,
		null, null, U.col_v(0.98, 0.82, 0.90, 1.0), s_cols)

	# Pierced Gothic finial crown spire rising ahead of the plume socket
	if lod >= U.LOD_WEB:
		var fin_base := Vector3(0.018, 1.918 + hy, 0.0)
		var fin_rings: Array = [
			U.ellipse_ring(fin_base - Vector3(0.0, 0.016, 0.0), Vector3.RIGHT, Vector3.BACK, 0.026, 0.009, 6),
			U.ellipse_ring(fin_base + Vector3(-0.004, 0.014, 0.0), Vector3.RIGHT, Vector3.BACK, 0.018, 0.007, 6),
			U.ellipse_ring(fin_base + Vector3(-0.010, 0.036, 0.0), Vector3.RIGHT, Vector3.BACK, 0.009, 0.0045, 6),
		]
		U.append_loft(b_trim, fin_rings, [0.0, 0.5, 1.0], false, true, true,
			null, fin_base + Vector3(-0.014, 0.052, 0.0), U.col_v(1.0, 0.90, 0.95, 1.0))


static func _append_caster_brow_and_circlet(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	# 1. Overhanging sculpted Gothic brow reinforce plate (watertight curved plate)
	var n_c := U.lod_seg(17, 10, lod, 7)
	var n_r := 4 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var max_ang := 1.28
	var grid: Array = []

	for r in n_r:
		var v := float(r) / float(n_r - 1)
		var row := PackedVector3Array()
		row.resize(n_c)
		for c in n_c:
			var u := float(c) / float(n_c - 1)
			var ang := lerpf(-max_ang, max_ang, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			# Swept V-point overhanging the nasal bridge; arches cleanly up at temples
			var v_dip := -0.013 * pow(front, 2.2) * (1.0 - v * 0.45)
			var y := lerpf(1.728, 1.770, v) + hy + v_dip
			var rx := lerpf(0.134, 0.125, v)
			var rz := lerpf(0.124, 0.118, v)
			var prow := lerpf(0.036, 0.016, v) * pow(front, 2.4)
			row[c] = Vector3(0.022 + ca * rx + prow, y, sa * rz)
		grid.append(row)

	U.append_curved_plate(b_iron, grid, 0.011, 0.0025, 0.0035,
		U.col_v(0.95, 0.22, 0.0, 1.0),
		U.col_v(0.92, 0.84, 0.15, 1.0),
		U.col_v(0.36, 0.0, 0.0, 1.0), false)

	# 2. Intricate engraved gold Gothic circlet crown hugging the brow reinforce
	var band_sides := U.lod_seg(24, 14, lod, 10)
	var band_rings: Array = []
	var band_ys := [-0.010, -0.004, 0.004, 0.011] if lod >= U.LOD_HIGH else [-0.010, 0.0, 0.011]
	var band_offs := [0.002, 0.009, 0.009, 0.002] if lod >= U.LOD_HIGH else [0.002, 0.009, 0.002]
	var band_cols := [
		U.col_v(0.66, 0.30, 0.72, 1.0),
		U.col_v(0.98, 0.86, 0.95, 1.0),
		U.col_v(1.00, 0.92, 0.98, 1.0),
		U.col_v(0.72, 0.38, 0.76, 1.0),
	] if lod >= U.LOD_HIGH else [
		U.col_v(0.68, 0.32, 0.74, 1.0),
		U.col_v(1.00, 0.90, 0.96, 1.0),
		U.col_v(0.72, 0.38, 0.76, 1.0),
	]
	for k in band_ys.size():
		var ring := PackedVector3Array()
		ring.resize(band_sides)
		var off: float = band_offs[k]
		for i in band_sides:
			var ang := float(i) / float(band_sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var prow := 0.030 * pow(front, 2.4)
			var y_dip := -0.010 * pow(front, 2.2)
			var x := 0.022 + ca * (0.132 + off) + prow
			var z := sa * (0.123 + off)
			ring[i] = Vector3(x, 1.744 + hy + band_ys[k] + y_dip, z)
		band_rings.append(ring)

	var band_uvs: Array = [0.0, 0.32, 0.68, 1.0] if lod >= U.LOD_HIGH else [0.0, 0.5, 1.0]
	U.append_loft(b_trim, band_rings, band_uvs, true, true, true,
		null, null, U.COL_DEFAULT, band_cols)

	# 3. Sculpted Trefoil / Fleur-de-lis Gothic Crown Spires atop the circlet
	var spire_specs: Array
	if lod >= U.LOD_HIGH:
		spire_specs = [
			[0.00, 0.044, 0.015, true],
			[-0.44, 0.033, 0.012, true],
			[0.44, 0.033, 0.012, true],
			[-0.92, 0.026, 0.010, false],
			[0.92, 0.026, 0.010, false],
			[-1.42, 0.021, 0.009, false],
			[1.42, 0.021, 0.009, false],
		]
	elif lod == U.LOD_WEB:
		spire_specs = [
			[0.00, 0.044, 0.015, true],
			[-0.50, 0.032, 0.012, false],
			[0.50, 0.032, 0.012, false],
			[-1.08, 0.024, 0.010, false],
			[1.08, 0.024, 0.010, false],
		]
	else:
		spire_specs = [
			[0.00, 0.044, 0.015, false],
			[-0.58, 0.030, 0.012, false],
			[0.58, 0.030, 0.012, false],
		]

	for sp in spire_specs:
		var ang: float = sp[0]
		var sp_h: float = sp[1]
		var sp_w: float = sp[2]
		var trefoil: bool = sp[3]
		var ca := cos(ang)
		var sa := sin(ang)
		var front := maxf(0.0, ca)
		var base_p := Vector3(
			0.022 + ca * 0.138 + 0.030 * pow(front, 2.4),
			1.751 + hy - 0.010 * pow(front, 2.2),
			sa * 0.129
		)
		var out_n := Vector3(ca, 0.18, sa).normalized()
		var up_d := (Vector3.UP + out_n * 0.16).normalized()
		var lat_n := out_n.cross(up_d).normalized()
		var ax_d := up_d.cross(lat_n).normalized()

		# Sculpted beveled fleur-de-lis spear blade (6-sided smooth Gothic finial instead of 4-sided pyramid!)
		var sp_sides := 6 if lod >= U.LOD_HIGH else 4
		var sr0 := U.ellipse_ring(base_p - up_d * 0.003, ax_d, lat_n, sp_w * 0.44, sp_w * 0.86, sp_sides)
		var sr1 := U.ellipse_ring(base_p + up_d * (sp_h * 0.44), ax_d, lat_n, sp_w * 0.34, sp_w * 0.62, sp_sides)
		var sr2 := U.ellipse_ring(base_p + up_d * (sp_h * 0.78), ax_d, lat_n, sp_w * 0.20, sp_w * 0.28, sp_sides)
		U.append_loft(b_trim, [sr0, sr1, sr2], [0.0, 0.46, 0.80], lod >= U.LOD_HIGH, false, true,
			null, base_p + up_d * sp_h, U.col_v(1.0, 0.90, 0.96, 1.0))

		# Side trefoil petals on hero front spires
		if trefoil:
			for s_sgn in [-1.0, 1.0]:
				var s_f: float = s_sgn
				var p_dir := (up_d * 0.74 + lat_n * (s_f * 0.66) + ax_d * 0.10).normalized()
				var p_fr := U.ortho_frame_from_up(p_dir, ax_d)
				var pb := base_p + up_d * (sp_h * 0.26) + lat_n * (s_f * sp_w * 0.34)
				var pr0 := U.ellipse_ring(pb, p_fr[0], p_fr[2], sp_w * 0.24, sp_w * 0.36, sp_sides)
				var pr1 := U.ellipse_ring(pb + p_dir * (sp_h * 0.32), p_fr[0], p_fr[2], sp_w * 0.16, sp_w * 0.24, sp_sides)
				U.append_loft(b_trim, [pr0, pr1], [0.0, 0.7], lod >= U.LOD_HIGH, false, true,
					null, pb + p_dir * (sp_h * 0.48), U.col_v(0.98, 0.86, 0.94, 1.0))

	# 4. Domed brass rivets along the circlet brow band
	if lod >= U.LOD_HIGH:
		var riv_n := 9
		var r_pos: Array = []
		var r_nrm: Array = []
		for i in riv_n:
			var ang := lerpf(-1.22, 1.22, float(i) / float(riv_n - 1))
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			r_pos.append(Vector3(
				0.022 + ca * 0.140 + 0.030 * pow(front, 2.4),
				1.744 + hy - 0.010 * pow(front, 2.2),
				sa * 0.131
			))
			r_nrm.append(Vector3(ca, 0.05, sa).normalized())
		U.append_rivet_row(b_trim, r_pos, r_nrm, 0.0046, 0.0038,
			6, U.col_v(1.0, 0.90, 0.88, 1.0))


static func _append_caster_sparrow_visor(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	# 1. Sculpted pointed bellows / sparrow-beak hinged visor (watertight curved plate)
	# Leaves a crisp shadowed ocular slit gap (y ≈ 1.690..1.716) beneath the brow reinforce!
	var n_c := U.lod_seg(19, 11, lod, 7)
	var n_r := 7 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 3)
	var max_ang := 1.24
	var grid: Array = []
	var nasal_spine: Array[Vector3] = []
	var lower_rim_spine: Array[Vector3] = []

	for r in n_r:
		var v := float(r) / float(n_r - 1) # 0 = chin edge (1.608), 1 = upper visor rim (1.690)
		var row := PackedVector3Array()
		row.resize(n_c)
		# Sparrow-beak vertical profile: peaks strongly forward around v = 0.62 (nose tip!)
		var beak_profile := sin(pow(v, 0.82) * PI)
		var prow_v := 0.028 + 0.036 * beak_profile
		for c in n_c:
			var u := float(c) / float(n_c - 1)
			var ang := lerpf(-max_ang, max_ang, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var az := absf(ang) / max_ang

			# Cheek-plates sweep gently upward near pivot hinges; upper nasal lip dips slightly in a V
			var y_base := lerpf(1.610, 1.692, v) + hy
			var y_v := (-0.008 * pow(front, 2.2) if v > 0.75 else -0.012 * pow(front, 2.0) * (1.0 - v))
			var y_cheek := 0.016 * az * az * (1.0 - v * 0.65)
			var y := y_base + y_v + y_cheek

			# Sharp angular sparrow-beak nasal ridge (pow 3.0) + slight faceted bellows contour
			var rx := lerpf(0.115, 0.122, v)
			var rz := lerpf(0.111, 0.120, v)
			var ridge := pow(front, 3.0) * prow_v
			var x := 0.022 + ca * rx + ridge
			var z := sa * rz
			var pt := Vector3(x, y, z)
			row[c] = pt
			if c == n_c / 2:
				nasal_spine.append(pt + Vector3(0.007, 0.0, 0.0))
			if r == 0 and (c % 2 == 0 or c == n_c - 1):
				lower_rim_spine.append(pt + Vector3(ca * 0.006, -0.003, sa * 0.006))
		grid.append(row)

	U.append_curved_plate(b_iron, grid, 0.010, 0.0025, 0.002,
		U.col_v(0.94, 0.24, 0.0, 1.0),
		U.col_v(0.94, 0.86, 0.15, 1.0),
		U.col_v(0.32, 0.0, 0.0, 1.0), false)

	# 2. Angled recessed breathing louver vents on both cheeks of the sparrow-beak
	if lod >= U.LOD_WEB:
		var n_vents := 3 if lod >= U.LOD_HIGH else 2
		for side_v in [-1.0, 1.0]:
			var s_f: float = side_v
			for vi in n_vents:
				var vf := 0.24 + float(vi) * (0.20 if n_vents == 3 else 0.28)
				var v_y := lerpf(1.616, 1.678, vf) + hy
				var a0 := s_f * 0.26
				var a1 := s_f * 0.78
				var p0 := _caster_visor_surface_pt(a0, vf, hy)
				var p1 := _caster_visor_surface_pt(a1, vf + 0.06, hy)
				var pm := p0.lerp(p1, 0.5)
				var out_n := Vector3(cos((a0 + a1) * 0.5), -0.08, sin((a0 + a1) * 0.5)).normalized()
				var vent_len := p0.distance_to(p1)
				var tang := (p1 - p0).normalized()
				var up_n := out_n.cross(tang).normalized()
				if up_n.y < 0.0:
					up_n = -up_n
				# Dark recessed louver slot shadow strip
				U.append_basis_box(b_iron, pm + out_n * 0.0035, out_n, up_n, tang,
					Vector3(0.0045, 0.0055, vent_len), U.col_v(0.28, 0.02, 0.0, 1.0))
				# Crisp raised upper bevel louver hood catching moonlight specular
				U.append_basis_box(b_iron, pm + out_n * 0.0075 + up_n * 0.0045, out_n, up_n, tang,
					Vector3(0.0065, 0.0048, vent_len * 1.04), U.col_v(0.98, 0.82, 0.0, 1.0))
				# Keep variable v_y referenced cleanly (tiny brass pin at outer corner on high LOD)
				if lod >= U.LOD_HIGH and vi == 0:
					var pin_p := Vector3(p1.x, v_y, p1.z) + out_n * 0.007
					U.append_rivet_row(b_trim, [pin_p], [out_n], 0.0035, 0.0028, 4,
						U.col_v(0.96, 0.85, 0.80, 1.0))

	# 3. Gold central nasal keel rib & lower visor trim border
	var trim_sides := U.lod_seg(6, 4, lod, 4)
	U.append_filigree_arch(b_trim, nasal_spine, 0.0052, 0.0060, trim_sides,
		U.col_v(1.0, 0.88, 0.94, 1.0), true)
	if lod >= U.LOD_HIGH:
		U.append_filigree_arch(b_trim, lower_rim_spine, 0.0042, 0.0046, trim_sides,
			U.col_v(0.96, 0.80, 0.90, 1.0), true)

	# 4. Ornate side visor pivot rosettes & hinge rivets on left/right temples
	if lod >= U.LOD_WEB:
		for side_v in [-1.0, 1.0]:
			var s_f: float = side_v
			var piv_c := Vector3(0.010, 1.686 + hy, s_f * 0.125)
			var out_n := Vector3(0.08, 0.02, s_f).normalized()
			U.append_medallion(b_trim, piv_c, out_n, Vector3.UP,
				0.015, 0.015, 0.010, U.col_v(1.0, 0.90, 0.96, 1.0),
				U.lod_seg(8, 5, lod))
			if lod >= U.LOD_HIGH:
				U.append_rivet_row(b_trim, [piv_c + out_n * 0.009], [out_n],
					0.0052, 0.0045, 6, U.col_v(1.0, 0.95, 0.98, 1.0))


static func _caster_visor_surface_pt(ang: float, v: float, hy: float) -> Vector3:
	var ca := cos(ang)
	var sa := sin(ang)
	var front := maxf(0.0, ca)
	var az := absf(ang) / 1.24
	var beak_profile := sin(pow(v, 0.82) * PI)
	var prow_v := 0.028 + 0.036 * beak_profile
	var y_base := lerpf(1.610, 1.692, v) + hy
	var y_v := (-0.008 * pow(front, 2.2) if v > 0.75 else -0.012 * pow(front, 2.0) * (1.0 - v))
	var y_cheek := 0.016 * az * az * (1.0 - v * 0.65)
	var rx := lerpf(0.115, 0.122, v)
	var rz := lerpf(0.111, 0.120, v)
	return Vector3(0.022 + ca * rx + pow(front, 3.0) * prow_v, y_base + y_v + y_cheek, sa * rz)


static func _append_caster_bevor_and_nape(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	# 1. Contoured hinged bevor chin & throat guard cradling cleanly beneath sparrow-beak
	var bev_c := U.lod_seg(15, 9, lod, 6)
	var bev_r := 4 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var bev_grid: Array = []
	for r in bev_r:
		var v := float(r) / float(bev_r - 1)
		var row := PackedVector3Array()
		row.resize(bev_c)
		for c in bev_c:
			var u := float(c) / float(bev_c - 1)
			var ang := lerpf(-1.34, 1.34, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var y := lerpf(1.560, 1.632, v) + hy - 0.008 * pow(front, 2.0) * (1.0 - v)
			var rx := lerpf(0.115, 0.120, v)
			var rz := lerpf(0.108, 0.114, v)
			var chin_prow := lerpf(0.016, 0.030, v) * pow(front, 2.4)
			row[c] = Vector3(0.020 + ca * rx + chin_prow, y, sa * rz)
		bev_grid.append(row)

	U.append_curved_plate(b_iron, bev_grid, 0.0095, 0.0022, 0.003,
		U.col_v(0.86, 0.18, 0.0, 1.0),
		U.col_v(0.88, 0.72, 0.12, 1.0),
		U.col_v(0.36, 0.0, 0.0, 1.0), false)

	# 2. 3-Lame Articulated Lobster-Tail Nape Guard (true overlapping curved plates!)
	var n_lames := 3 if lod >= U.LOD_HIGH else (2 if lod == U.LOD_WEB else 1)
	var nape_c := U.lod_seg(13, 8, lod, 6)
	var nape_r := 3 if lod >= U.LOD_HIGH else 2
	var riv_pos: Array = []
	var riv_nrm: Array = []
	var tail_trim_spine: Array[Vector3] = []

	for li in n_lames:
		var lf := float(li) / float(maxi(1, n_lames - 1)) if n_lames > 1 else 0.5
		var y_top := (1.660 if n_lames == 1 else lerpf(1.664, 1.592, lf)) + hy
		var y_bot := y_top - (0.048 if n_lames == 3 else (0.064 if n_lames == 2 else 0.112))
		var back_flare_top := lerpf(0.012, 0.038, lf)
		var back_flare_bot := lerpf(0.032, 0.066, lf)
		var span := lerpf(1.26, 1.12, lf)
		var rad_step := lf * 0.008

		var l_grid: Array = []
		for r in nape_r:
			var v := float(r) / float(nape_r - 1) # 0 = bottom lip, 1 = top tucked under upper lame
			var row := PackedVector3Array()
			row.resize(nape_c)
			for c in nape_c:
				var u := float(c) / float(nape_c - 1)
				var ang := lerpf(PI - span, PI + span, u)
				var ca := cos(ang)
				var sa := sin(ang)
				var back := maxf(0.0, -ca)
				var y := lerpf(y_bot, y_top, v) - 0.009 * pow(back, 2.0) * (1.0 - v)
				var flare := lerpf(back_flare_bot, back_flare_top, v) * pow(back, 1.8)
				var rx := 0.114 + rad_step + (1.0 - v) * 0.008
				var rz := 0.106 + rad_step + (1.0 - v) * 0.006
				var pt := Vector3(0.010 + ca * rx - flare, y, sa * rz)
				row[c] = pt
				if li == n_lames - 1 and r == 0 and (c % 2 == 0 or c == nape_c - 1):
					tail_trim_spine.append(pt + Vector3(ca * 0.006, -0.002, sa * 0.006))
			l_grid.append(row)

		U.append_curved_plate(b_iron, l_grid, 0.0085, 0.0020, 0.0028,
			U.col_v(0.86 - lf * 0.06, 0.20 + lf * 0.08, 0.0, 1.0),
			U.col_v(0.90, 0.78, 0.14, 1.0),
			U.col_v(0.34, 0.0, 0.0, 1.0), false)

		if lod >= U.LOD_WEB:
			for s_u in [0.16, 0.50, 0.84]:
				var ang := lerpf(PI - span, PI + span, s_u)
				var ca := cos(ang)
				var sa := sin(ang)
				var back := maxf(0.0, -ca)
				var y_r := lerpf(y_bot, y_top, 0.42) - 0.005 * pow(back, 2.0)
				var fl_r := lerpf(back_flare_bot, back_flare_top, 0.42) * pow(back, 1.8)
				var rx := 0.120 + rad_step
				var rz := 0.111 + rad_step
				riv_pos.append(Vector3(0.010 + ca * rx - fl_r, y_r, sa * rz))
				riv_nrm.append(Vector3(ca, 0.12, sa).normalized())

	if not riv_pos.is_empty() and lod >= U.LOD_HIGH:
		U.append_rivet_row(b_trim, riv_pos, riv_nrm, 0.0042, 0.0034,
			6, U.col_v(0.98, 0.86, 0.82, 1.0))

	if lod >= U.LOD_HIGH and tail_trim_spine.size() >= 2:
		U.append_filigree_arch(b_trim, tail_trim_spine, 0.0038, 0.0042,
			5, U.col_v(0.96, 0.82, 0.90, 1.0), true)


static func _append_caster_plume(
	b_cloth: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	# Sweeping multi-ribbon & layered sculpted horsehair + tattered-silk crest plume
	# Rooted in crown finial socket at (-0.045, 1.922 + hy, 0.0); cascades gracefully
	# back & down well clear of the cuirass backplate (x <= -0.14) and cloak top (y=1.47)!
	var hy: float = pose["head_y"]
	var root := Vector3(-0.048, 1.918 + hy, 0.0)

	# 1. Lush cohesive 7-lock cascading horsehair crest plume (tightly bundled emerging from gold cup,
	# fanning organically into silky overlapping S-curved locks — zero stiff separated banana spikes!)
	var lock_specs: Array
	if lod >= U.LOD_HIGH:
		lock_specs = [
			# [z_spread, y_lift, x_reach, y_drop, w_base, h_base, segs, sides]
			[0.000, 0.080, 0.258, 0.345, 0.034, 0.028, 18, 10],
			[-0.024, 0.068, 0.248, 0.330, 0.024, 0.020, 16, 8],
			[0.024, 0.068, 0.248, 0.330, 0.024, 0.020, 16, 8],
			[-0.046, 0.052, 0.232, 0.305, 0.019, 0.016, 14, 8],
			[0.046, 0.052, 0.232, 0.305, 0.019, 0.016, 14, 8],
			[-0.016, 0.042, 0.275, 0.365, 0.016, 0.014, 14, 6],
			[0.016, 0.042, 0.275, 0.365, 0.016, 0.014, 14, 6],
		]
	elif lod == U.LOD_WEB:
		lock_specs = [
			[0.000, 0.078, 0.255, 0.335, 0.036, 0.028, 10, 6],
			[-0.032, 0.056, 0.236, 0.300, 0.022, 0.018, 8, 6],
			[0.032, 0.056, 0.236, 0.300, 0.022, 0.018, 8, 6],
		]
	else:
		lock_specs = [
			[0.000, 0.072, 0.250, 0.320, 0.038, 0.028, 8, 6],
		]

	for ls in lock_specs:
		var z_spr: float = ls[0]
		var y_lift: float = ls[1]
		var x_reach: float = ls[2]
		var y_drop: float = ls[3]
		var w_base: float = ls[4]
		var h_base: float = ls[5]
		var segs: int = ls[6]
		var sides: int = ls[7]

		var spine: Array[Vector3] = []
		for k in range(segs + 1):
			var t := float(k) / float(segs)
			# Graceful S-arch rising cleanly out of crown socket then cascading tightly down behind nape
			var arch := sin(t * PI * 0.90) * y_lift * (1.0 - 0.38 * t)
			var drop := pow(t, 1.50) * y_drop
			var sway := sin(t * PI * 2.1 + z_spr * 28.0) * 0.008 * t
			var x := root.x - (pow(t, 0.80) * x_reach) - sin(t * PI) * 0.024
			var y := root.y + arch - drop
			var z := z_spr * pow(t, 0.82) + sway
			spine.append(Vector3(x, y, z))

		_append_plume_lock_loft(b_cloth, spine, w_base, h_base, sides)

	# 2. Delicate paired silk swallowtail ribbons tucking gracefully along the horsehair plume flanks
	if lod >= U.LOD_WEB:
		var rib_r := 13 if lod >= U.LOD_HIGH else 7
		var rib_c := 4 if lod >= U.LOD_HIGH else 3
		for side_v in [-1.0, 1.0]:
			var s_f: float = side_v
			var r_grid: Array = []
			for r in rib_r:
				var v := float(r) / float(rib_r - 1)
				var arch := sin(v * PI * 0.86) * 0.056
				var drop := pow(v, 1.48) * 0.330
				var cx := root.x - pow(v, 0.78) * 0.278 - sin(v * PI) * 0.020
				var cy := root.y + arch - drop - 0.008 * v
				var cz := s_f * (0.012 + 0.052 * pow(v, 0.78)) + sin(v * PI * 2.2) * 0.008 * s_f * v
				var half_w := lerpf(0.006, 0.018, sin(v * PI * 0.72)) * (1.0 - 0.78 * pow(v, 2.0))
				var row := PackedVector3Array()
				row.resize(rib_c)
				for c in rib_c:
					var u := float(c) / float(rib_c - 1)
					var su := (u - 0.5) * 2.0
					var curl := (1.0 - su * su) * 0.005 * sin(v * PI)
					var tip_notch := 0.014 * (1.0 - absf(su)) * smoothstep(0.74, 1.0, v)
					row[c] = Vector3(cx - curl + tip_notch * 0.4, cy + tip_notch, cz + su * half_w)
				r_grid.append(row)
			_append_plume_ribbon_sheet(b_cloth, r_grid, false)


static func _append_plume_lock_loft(
	b_cloth: Dictionary,
	spine: Array[Vector3],
	w_base: float,
	h_base: float,
	sides: int
) -> void:
	# Parallel-transport sculpted fluted horsehair lock with clean UVs inside
	# _SHADER_CLOTH_STATIC's interior (UV.x in 0.22..0.78, UV.y in 0.05..0.82)
	# so the horsehair stays rich deep midnight-indigo/crimson velvet with subtle gilded tip!
	var n := spine.size()
	if n < 2:
		return
	var t0 := (spine[1] - spine[0]).normalized()
	var fr := U.ortho_frame_from_up(t0, Vector3.BACK)
	var cur_x: Vector3 = fr[0]
	var cur_y: Vector3 = fr[1]
	var cur_z: Vector3 = fr[2]

	var rings: Array = []
	var uv_vs: Array[float] = []
	var pvc: Array = []
	var step := TAU / float(sides)

	for k in range(n - 1):
		var p := spine[k]
		var prev_p := spine[maxi(0, k - 1)]
		var next_p := spine[mini(n - 1, k + 1)]
		var tang := (next_p - prev_p)
		if tang.length_squared() > 1e-10:
			tang = tang.normalized()
			var rot_axis := cur_y.cross(tang)
			var sin_a := rot_axis.length()
			if sin_a > 1e-6:
				var cos_a := clampf(cur_y.dot(tang), -1.0, 1.0)
				var q := Quaternion(rot_axis / sin_a, atan2(sin_a, cos_a))
				cur_x = (q * cur_x).normalized()
				cur_y = tang
				cur_z = cur_x.cross(cur_y).normalized()
				cur_x = cur_y.cross(cur_z).normalized()

		var frac := float(k) / float(n - 1)
		# Swells lushly out of socket, tapers gracefully to fine brush tip
		var env := (0.48 + 0.72 * sin(pow(frac, 0.65) * PI)) * (1.0 - 0.78 * pow(frac, 2.0))
		env = maxf(0.14, env)
		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(sides)
		rcol.resize(sides)
		for i in sides:
			var ang := float(i) * step
			var ca := cos(ang)
			var sa := sin(ang)
			# Subtle horsehair strand fluting along lock circumference
			var strand := 1.0 + 0.14 * cos(ang * 5.0 + frac * 1.4)
			ring[i] = p + cur_x * (ca * h_base * env * strand) + cur_z * (sa * w_base * env * strand)
			var ao := lerpf(0.55, 0.98, clampf(frac * 1.4 + (0.5 + 0.5 * cos(ang * 5.0)) * 0.25, 0.0, 1.0))
			var gold_tip := smoothstep(0.84, 0.98, frac) * 0.45
			rcol[i] = U.col_v(ao, 0.0, gold_tip, 1.0)
		rings.append(ring)
		# Keep UV.y <= 0.84 so _SHADER_CLOTH_STATIC doesn't turn the whole lock solid gold
		uv_vs.append(lerpf(0.06, 0.84, frac))
		pvc.append(rcol)

	var v_before := (b_cloth["v"] as PackedVector3Array).size()
	U.append_loft(b_cloth, rings, uv_vs, true, true, true,
		spine[0] - t0 * 0.008, spine[n - 1], U.COL_DEFAULT, [], pvc)
	# Remap UV.x from [0..1] into [0.22..0.78] so the cloth shader's border_mask stays off the core hair
	var uvs: PackedVector2Array = b_cloth["uv"]
	for vi in range(v_before, uvs.size()):
		uvs[vi].x = lerpf(0.22, 0.78, uvs[vi].x)
	b_cloth["uv"] = uvs


static func _append_plume_ribbon_sheet(
	b_cloth: Dictionary,
	grid: Array,
	flip_winding: bool
) -> void:
	# Closed watertight double-sided thin silk streamer (+/-0.0025m thick):
	# Both front & back faces have CW outward normals matching geometry (zero Z-fighting,
	# positive signed volume, 100% visible & identically shaded under WebGL2 cull_back!).
	var n_r := grid.size()
	if n_r < 2:
		return
	var n_c := (grid[0] as PackedVector3Array).size()
	if n_c < 2:
		return

	var half_t := 0.0025
	var g_norms: Array = []
	var outer_pts: Array = []
	var inner_pts: Array = []
	var uv_grid: Array = []
	var col_grid: Array = []

	for r in n_r:
		var rm := maxi(0, r - 1)
		var rp := mini(n_r - 1, r + 1)
		var row_cur: PackedVector3Array = grid[r]
		var row_m: PackedVector3Array = grid[rm]
		var row_p: PackedVector3Array = grid[rp]
		var vf := float(r) / float(n_r - 1)
		var nrow := PackedVector3Array(); nrow.resize(n_c)
		var orow := PackedVector3Array(); orow.resize(n_c)
		var irow := PackedVector3Array(); irow.resize(n_c)
		var urow := PackedVector2Array(); urow.resize(n_c)
		var crow := PackedColorArray(); crow.resize(n_c)
		for c in n_c:
			var cm := maxi(0, c - 1)
			var cp := mini(n_c - 1, c + 1)
			var dr := row_p[c] - row_m[c]
			var dc := row_cur[cp] - row_cur[cm]
			var nn := dr.cross(dc)
			if flip_winding:
				nn = -nn
			nn = nn.normalized() if nn.length_squared() > 1e-10 else Vector3.UP
			var uf := float(c) / float(n_c - 1)
			nrow[c] = nn
			orow[c] = row_cur[c] + nn * half_t
			irow[c] = row_cur[c] - nn * half_t
			# Allow subtle gilded silk edging near ribbon edges & tail tip!
			urow[c] = Vector2(lerpf(0.08, 0.92, uf), lerpf(0.08, 0.92, vf))
			var edge_gold := 0.55 if (c == 0 or c == n_c - 1 or r == n_r - 1) else 0.0
			crow[c] = U.col_v(lerpf(0.62, 0.96, vf), 0.0, edge_gold, 1.0)
		g_norms.append(nrow)
		outer_pts.append(orow)
		inner_pts.append(irow)
		uv_grid.append(urow)
		col_grid.append(crow)

	var verts: PackedVector3Array = b_cloth["v"]
	var norms: PackedVector3Array = b_cloth["n"]
	var uvs: PackedVector2Array = b_cloth["uv"]
	var cols: PackedColorArray = b_cloth["col"]
	var indices: PackedInt32Array = b_cloth["idx"]

	var count := n_r * n_c
	var o_base := verts.size()
	var i_base := o_base + count
	verts.resize(o_base + count * 2)
	norms.resize(o_base + count * 2)
	uvs.resize(o_base + count * 2)
	cols.resize(o_base + count * 2)

	for r in n_r:
		var orow: PackedVector3Array = outer_pts[r]
		var irow: PackedVector3Array = inner_pts[r]
		var nrow: PackedVector3Array = g_norms[r]
		var urow: PackedVector2Array = uv_grid[r]
		var crow: PackedColorArray = col_grid[r]
		for c in n_c:
			var k := r * n_c + c
			verts[o_base + k] = orow[c]
			norms[o_base + k] = nrow[c]
			uvs[o_base + k] = urow[c]
			cols[o_base + k] = crow[c]

			verts[i_base + k] = irow[c]
			norms[i_base + k] = -nrow[c]
			uvs[i_base + k] = urow[c]
			cols[i_base + k] = U.col_v(crow[c].r * 0.88, 0.0, crow[c].b, 1.0)

	for r in range(n_r - 1):
		for c in range(n_c - 1):
			var oa := o_base + r * n_c + c
			var ob := oa + 1
			var oc := oa + n_c
			var od := oc + 1
			var ia := i_base + r * n_c + c
			var ib := ia + 1
			var ic := ia + n_c
			var id := ic + 1
			if not flip_winding:
				indices.append(oa); indices.append(ob); indices.append(oc)
				indices.append(ob); indices.append(od); indices.append(oc)
				indices.append(ia); indices.append(ic); indices.append(ib)
				indices.append(ib); indices.append(ic); indices.append(id)
			else:
				indices.append(oa); indices.append(oc); indices.append(ob)
				indices.append(ob); indices.append(oc); indices.append(od)
				indices.append(ia); indices.append(ib); indices.append(ic)
				indices.append(ib); indices.append(id); indices.append(ic)

	b_cloth["v"] = verts
	b_cloth["n"] = norms
	b_cloth["uv"] = uvs
	b_cloth["col"] = cols
	b_cloth["idx"] = indices

	# Stitch closed thin perimeter edge strips (CW outward -> watertight positive volume!)
	var lr := n_r - 1
	var lc := n_c - 1
	for c in range(n_c - 1):
		var o0: Vector3 = (outer_pts[0] as PackedVector3Array)[c]
		var o1: Vector3 = (outer_pts[0] as PackedVector3Array)[c + 1]
		var i0: Vector3 = (inner_pts[0] as PackedVector3Array)[c]
		var i1: Vector3 = (inner_pts[0] as PackedVector3Array)[c + 1]
		var u0: Vector2 = (uv_grid[0] as PackedVector2Array)[c]
		var u1: Vector2 = (uv_grid[0] as PackedVector2Array)[c + 1]
		var rc: Color = (col_grid[0] as PackedColorArray)[c]
		if not flip_winding:
			U.push_flat_quad(b_cloth, o0, i0, i1, o1, u0, u0, u1, u1, rc)
		else:
			U.push_flat_quad(b_cloth, o0, o1, i1, i0, u0, u1, u1, u0, rc)

		var bo0: Vector3 = (outer_pts[lr] as PackedVector3Array)[c]
		var bo1: Vector3 = (outer_pts[lr] as PackedVector3Array)[c + 1]
		var bi0: Vector3 = (inner_pts[lr] as PackedVector3Array)[c]
		var bi1: Vector3 = (inner_pts[lr] as PackedVector3Array)[c + 1]
		var bu0: Vector2 = (uv_grid[lr] as PackedVector2Array)[c]
		var bu1: Vector2 = (uv_grid[lr] as PackedVector2Array)[c + 1]
		var brc: Color = (col_grid[lr] as PackedColorArray)[c]
		if not flip_winding:
			U.push_flat_quad(b_cloth, bo0, bo1, bi1, bi0, bu0, bu1, bu1, bu0, brc)
		else:
			U.push_flat_quad(b_cloth, bo0, bi0, bi1, bo1, bu0, bu0, bu1, bu1, brc)

	for r in range(n_r - 1):
		var lo0: Vector3 = (outer_pts[r] as PackedVector3Array)[0]
		var lo1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[0]
		var li0: Vector3 = (inner_pts[r] as PackedVector3Array)[0]
		var li1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[0]
		var lu0: Vector2 = (uv_grid[r] as PackedVector2Array)[0]
		var lu1: Vector2 = (uv_grid[r + 1] as PackedVector2Array)[0]
		var lrc: Color = (col_grid[r] as PackedColorArray)[0]
		if not flip_winding:
			U.push_flat_quad(b_cloth, lo0, lo1, li1, li0, lu0, lu1, lu1, lu0, lrc)
		else:
			U.push_flat_quad(b_cloth, lo0, li0, li1, lo1, lu0, lu0, lu1, lu1, lrc)

		var ro0: Vector3 = (outer_pts[r] as PackedVector3Array)[lc]
		var ro1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[lc]
		var ri0: Vector3 = (inner_pts[r] as PackedVector3Array)[lc]
		var ri1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[lc]
		var ru0: Vector2 = (uv_grid[r] as PackedVector2Array)[lc]
		var ru1: Vector2 = (uv_grid[r + 1] as PackedVector2Array)[lc]
		var rrc: Color = (col_grid[r] as PackedColorArray)[lc]
		if not flip_winding:
			U.push_flat_quad(b_cloth, ro0, ri0, ri1, ro1, ru0, ru0, ru1, ru1, rrc)
		else:
			U.push_flat_quad(b_cloth, ro0, ro1, ri1, ri0, ru0, ru1, ru1, ru0, rrc)


# ==============================================================================
# ENEMY: Horned Crucible Sovereign Greathelm with Predatory Brow Plates,
#        Vertical Forged Iron Face-Bars, Spiked Cheek-Guards, 5-Spike Bronze
#        Diadem, Bladed Dorsal Crest & 14-Segment Spiraled Crucible Horns
# ==============================================================================

static func _build_enemy_head(buckets: Dictionary, pose: Dictionary, lod: int) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leather: Dictionary = buckets["leather"]

	_append_enemy_greathelm(b_iron, b_mail, pose, lod)
	_append_enemy_cage_and_cheeks(b_iron, b_trim, pose, lod)
	_append_enemy_diadem_and_crest(b_iron, b_trim, pose, lod)
	_append_enemy_crucible_horns(b_iron, b_trim, pose, lod)
	_append_enemy_nape_plates(b_iron, b_trim, pose, lod)
	_append_mail_aventail(b_mail, pose, true, lod)
	_append_leather_chin_straps(b_leather, b_trim, pose, true, lod)


static func _append_enemy_greathelm(
	b_iron: Dictionary,
	b_mail: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	var h_sc := 1.04
	# 1. Taller menacing faceted & ridged blackened-iron skull vault
	var sides := U.lod_seg(24, 16, lod, 12)
	var levels_all := [
		# [y, x_off, rx, rz, brow_fwd, back_flare, rib_amp, ao_base, wear_base]
		[1.648 + hy, 0.008, 0.116 * h_sc, 0.108 * h_sc, 0.000, 0.016, 0.004, 0.48, 0.08],
		[1.682 + hy, 0.012, 0.118 * h_sc, 0.112 * h_sc, 0.004, 0.012, 0.005, 0.46, 0.10],
		[1.714 + hy, 0.018, 0.120 * h_sc, 0.114 * h_sc, 0.014, 0.008, 0.006, 0.48, 0.14],
		[1.738 + hy, 0.024, 0.132 * h_sc, 0.122 * h_sc, 0.036, 0.006, 0.009, 0.84, 0.66],
		[1.766 + hy, 0.020, 0.131 * h_sc, 0.122 * h_sc, 0.030, 0.004, 0.010, 0.94, 0.40],
		[1.800 + hy, 0.012, 0.124 * h_sc, 0.116 * h_sc, 0.020, 0.002, 0.010, 0.96, 0.34],
		[1.836 + hy, 0.004, 0.110 * h_sc, 0.102 * h_sc, 0.012, 0.000, 0.009, 0.97, 0.38],
		[1.868 + hy, -0.002, 0.084 * h_sc, 0.078 * h_sc, 0.006, 0.000, 0.007, 0.98, 0.48],
		[1.890 + hy, -0.006, 0.044 * h_sc, 0.040 * h_sc, 0.002, 0.000, 0.004, 1.00, 0.66],
	]
	var keep_idx: Array[int]
	if lod >= U.LOD_HIGH:
		keep_idx = [0, 1, 2, 3, 4, 5, 6, 7, 8]
	elif lod == U.LOD_WEB:
		keep_idx = [0, 2, 3, 5, 7, 8]
	else:
		keep_idx = [0, 3, 5, 7, 8]

	var rings: Array = []
	var uv_vs: Array[float] = []
	var pvc: Array = []
	var n_lv := keep_idx.size()
	var step := TAU / float(sides)

	for r in n_lv:
		var lv: Array = levels_all[keep_idx[r]]
		var y: float = lv[0]
		var x_off: float = lv[1]
		var rx: float = lv[2]
		var rz: float = lv[3]
		var brow_fwd: float = lv[4]
		var back_fl: float = lv[5]
		var rib_amp: float = lv[6]
		var ao_b: float = lv[7]
		var wear_b: float = lv[8]

		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(sides)
		rcol.resize(sides)

		for i in sides:
			var ang := float(i) * step
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var back := maxf(0.0, -ca)
			# Bold 8-rib architectural faceted Crucible ridges (sharp raised ribs, dark channels)
			var rib_w := pow(absf(cos(ang * 4.0)), 1.6) * 2.0 - 1.0
			var rib_r := rib_w * rib_amp
			var x := x_off + ca * (rx + rib_r) + pow(front, 2.2) * brow_fwd - pow(back, 2.0) * back_fl
			var z := sa * (rz + rib_r)
			ring[i] = Vector3(x, y, z)
			var ao := ao_b * lerpf(0.68, 1.0, rib_w * 0.5 + 0.5)
			if y < 1.722 + hy and front > 0.30:
				ao *= 0.52
			var wear := maxf(wear_b, maxf(0.0, rib_w) * 0.68)
			rcol[i] = U.col_v(ao, wear, 0.0, 1.0)

		rings.append(ring)
		uv_vs.append(float(r) / float(n_lv - 1))
		pvc.append(rcol)

	U.append_loft(b_iron, rings, uv_vs, true, true, true,
		Vector3(0.010, 1.630 + hy, 0.0), Vector3(-0.008, 1.906 + hy, 0.0),
		U.COL_DEFAULT, [], pvc)

	# 2. Heavy overhanging predatory V-angled brow plates framing the visor cage
	var brow_c := U.lod_seg(17, 10, lod, 7)
	var brow_r := 4 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var b_grid: Array = []
	for r in brow_r:
		var v := float(r) / float(brow_r - 1)
		var row := PackedVector3Array()
		row.resize(brow_c)
		for c in brow_c:
			var u := float(c) / float(brow_c - 1)
			var ang := lerpf(-1.32, 1.32, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var az := absf(ang) / 1.32
			# Fierce downward predatory V-scowl over nose bridge, sweeping sharply upward at temples!
			var scowl := -0.022 * pow(front, 1.9) * (1.0 - v * 0.35) + 0.016 * az * az
			var y := lerpf(1.734, 1.782, v) + hy + scowl
			var rx := lerpf(0.138, 0.128, v) * h_sc
			var rz := lerpf(0.128, 0.120, v) * h_sc
			var prow := lerpf(0.038, 0.018, v) * pow(front, 2.2)
			row[c] = Vector3(0.022 + ca * rx + prow, y, sa * rz)
		b_grid.append(row)

	U.append_curved_plate(b_iron, b_grid, 0.013, 0.0028, 0.0035,
		U.col_v(0.92, 0.28, 0.0, 1.0),
		U.col_v(0.96, 0.88, 0.15, 1.0),
		U.col_v(0.30, 0.0, 0.0, 1.0), false)

	# Dark inner cranial shadow core behind the recessed molten visor
	if lod >= U.LOD_WEB:
		U.append_joint_ellipsoid(b_mail, Vector3(0.022, 1.690 + hy, 0.0),
			0.106, 0.098, 0.100, U.lod_seg(12, 8, lod), U.col_v(0.25, 0.0, 0.0, 1.0))


static func _append_enemy_cage_and_cheeks(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	var h_sc := 1.04

	# 1. Heavy angular lower mandible faceplate below the visor slit
	var fp_c := U.lod_seg(17, 10, lod, 7)
	var fp_r := 5 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var fp_grid: Array = []
	for r in fp_r:
		var v := float(r) / float(fp_r - 1) # 0 = lower chin keel, 1 = lower visor rim
		var row := PackedVector3Array()
		row.resize(fp_c)
		for c in fp_c:
			var u := float(c) / float(fp_c - 1)
			var ang := lerpf(-1.18, 1.18, u)
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var az := absf(ang) / 1.18
			var y := lerpf(1.572, 1.688, v) + hy - 0.018 * pow(front, 2.0) * (1.0 - v * 0.45) + 0.012 * az * az
			var rx := lerpf(0.115, 0.123, v) * h_sc
			var rz := lerpf(0.110, 0.119, v) * h_sc
			var prow := lerpf(0.030, 0.046, pow(v, 0.7)) * pow(front, 2.4)
			row[c] = Vector3(0.022 + ca * rx + prow, y, sa * rz)
		fp_grid.append(row)

	U.append_curved_plate(b_iron, fp_grid, 0.011, 0.0025, 0.0028,
		U.col_v(0.90, 0.24, 0.0, 1.0),
		U.col_v(0.94, 0.84, 0.12, 1.0),
		U.col_v(0.30, 0.0, 0.0, 1.0), false)

	# 2. Vertical Forged Iron Cage Face-Bars framing the recessed molten ocular slit!
	# Bar U positions carefully avoid the twin eye cores at UV.x = 0.34 and 0.66:
	#   u = 0.50 -> heavy central nasal bar over dark septum
	#   u = 0.16, 0.84 -> inner cage bars framing outside of left/right eyes
	#   u = 0.04, 0.96 -> outer temple cage pillars (desktop/web)
	var bar_us: Array = [0.50, 0.16, 0.84, 0.04, 0.96] if lod >= U.LOD_WEB else [0.50, 0.16, 0.84]
	var max_ang := 0.94
	var riv_pos: Array = []
	var riv_nrm: Array = []

	for bu_v in bar_us:
		var bu: float = bu_v
		var ang := lerpf(-max_ang, max_ang, bu)
		var ca := cos(ang)
		var sa := sin(ang)
		var front := maxf(0.0, ca)
		var az := absf(ang) / max_ang
		var is_center := absf(bu - 0.5) < 0.02
		var prow := 0.050 * pow(front, 2.3)
		var r_out := 0.127 * h_sc
		var out_n := Vector3(ca, 0.0, sa).normalized()

		# Bridge from below the lower visor rim up into the overhanging brow plate
		var y_bot := 1.664 + hy - 0.016 * (1.0 - az)
		var y_top := 1.744 + hy - 0.018 * (1.0 - az)
		var p_bot := Vector3(0.024 + ca * r_out + prow * 0.96, y_bot, sa * (0.122 * h_sc))
		var p_mid := Vector3(0.024 + ca * (r_out + 0.005) + prow * 1.04, (y_bot + y_top) * 0.5, sa * (0.124 * h_sc))
		var p_top := Vector3(0.024 + ca * (r_out + 0.003) + prow * 0.98, y_top, sa * (0.122 * h_sc))

		var hw := 0.0080 if is_center else 0.0054
		var hd := 0.0090 if is_center else 0.0068
		var ax_z := out_n.cross(Vector3.UP).normalized()
		var b_rings: Array = [
			U.ellipse_ring(p_bot, out_n, ax_z, hd * 0.9, hw * 1.15, 4),
			U.ellipse_ring(p_mid, out_n, ax_z, hd * 1.15, hw, 4),
			U.ellipse_ring(p_top, out_n, ax_z, hd * 0.95, hw * 1.15, 4),
		]
		U.append_loft(b_iron, b_rings, [0.0, 0.5, 1.0], false, true, true, null, null,
			U.col_v(0.96, 0.78, 0.0, 1.0))

		if lod >= U.LOD_HIGH:
			riv_pos.append(p_top + out_n * (hd * 0.85))
			riv_nrm.append(out_n)
			riv_pos.append(p_bot + out_n * (hd * 0.85))
			riv_nrm.append(out_n)

	# 3. Recessed vertical Crucible breather slots on lower faceplate cheeks
	if lod >= U.LOD_WEB:
		var n_slots := 3 if lod >= U.LOD_HIGH else 2
		for side_v in [-1.0, 1.0]:
			var s_f: float = side_v
			for si in n_slots:
				var ang := s_f * (0.28 + float(si) * (0.24 if n_slots == 3 else 0.34))
				var ca := cos(ang)
				var sa := sin(ang)
				var front := maxf(0.0, ca)
				var out_n := Vector3(ca, 0.0, sa).normalized()
				var lat := out_n.cross(Vector3.UP).normalized()
				var sx := 0.022 + ca * (0.119 * h_sc) + 0.040 * pow(front, 2.4)
				var sy := 1.630 + hy - 0.010 * front
				var sz := sa * (0.116 * h_sc)
				var sp := Vector3(sx, sy, sz)
				U.append_basis_box(b_iron, sp + out_n * 0.004, out_n, Vector3.UP, lat,
					Vector3(0.006, 0.040, 0.0055), U.col_v(0.26, 0.0, 0.0, 1.0))
				U.append_basis_box(b_trim, sp + out_n * 0.0075 + lat * (s_f * 0.0045), out_n, Vector3.UP, lat,
					Vector3(0.005, 0.044, 0.0038), U.col_v(0.94, 0.82, 0.85, 1.0))

	# 4. Spiked Angular Cheek-Guards flanking lower jaw (menacing flared wing flanges!)
	for side_v in [-1.0, 1.0]:
		var s_f: float = side_v
		var c_pts := [
			Vector3(0.036, 1.716 + hy, s_f * 0.126),
			Vector3(0.048, 1.662 + hy, s_f * 0.136),
			Vector3(0.064, 1.608 + hy, s_f * 0.144),
			Vector3(0.082, 1.568 + hy, s_f * 0.140),
		]
		var c_ws := [0.044, 0.052, 0.040, 0.016]
		var c_ts := [0.010, 0.012, 0.010, 0.006]
		var c_rings: Array = []
		var c_vs: Array[float] = [0.0, 0.35, 0.72, 1.0]
		# Loft advances downward along tang (top -> bottom tip); build right-handed ring!
		for k in c_pts.size():
			var p: Vector3 = c_pts[k]
			var prev_p: Vector3 = c_pts[maxi(0, k - 1)]
			var next_p: Vector3 = c_pts[mini(c_pts.size() - 1, k + 1)]
			var tang := (next_p - prev_p).normalized()
			var out_n := Vector3(0.24, -0.10, s_f).normalized()
			var ax_x := (out_n - tang * tang.dot(out_n)).normalized()
			var ax_z := ax_x.cross(tang).normalized()
			var hw: float = c_ws[k]
			var ht: float = c_ts[k]
			c_rings.append(PackedVector3Array([
				p + ax_x * (ht * 1.3),
				p + ax_z * hw,
				p - ax_x * ht,
				p - ax_z * (hw * 0.72),
			]))
		var spike_tip := Vector3(0.096, 1.546 + hy, s_f * 0.138)
		U.append_loft(b_iron, c_rings, c_vs, false, true, true,
			c_pts[0] + Vector3(-0.008, 0.014, -s_f * 0.006), spike_tip,
			U.col_v(0.92, 0.72, 0.0, 1.0))

		# Bronze trim rib edging the spiked cheek-guard
		if lod >= U.LOD_HIGH:
			var edge_sp: Array[Vector3] = []
			for pt in c_pts:
				edge_sp.append(pt + Vector3(0.012, 0.0, s_f * 0.008))
			edge_sp.append(spike_tip)
			U.append_filigree_arch(b_trim, edge_sp, 0.0045, 0.0045,
				5, U.col_v(0.96, 0.84, 0.90, 1.0), true)

	if not riv_pos.is_empty():
		U.append_rivet_row(b_trim, riv_pos, riv_nrm, 0.0042, 0.0036, 5,
			U.col_v(0.98, 0.88, 0.86, 1.0))


static func _append_enemy_diadem_and_crest(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	var h_sc := 1.04

	# 1. Forged bronze Crucible crown diadem band wrapping the predatory brow
	var band_sides := U.lod_seg(24, 14, lod, 10)
	var b_rings: Array = []
	var b_ys: Array = [-0.013, -0.004, 0.005, 0.014] if lod >= U.LOD_HIGH else [-0.013, 0.0, 0.014]
	var b_offs: Array = [0.003, 0.011, 0.011, 0.004] if lod >= U.LOD_HIGH else [0.003, 0.011, 0.004]
	var b_cols: Array = [
		U.col_v(0.62, 0.28, 0.70, 1.0),
		U.col_v(0.98, 0.86, 0.95, 1.0),
		U.col_v(1.00, 0.92, 0.98, 1.0),
		U.col_v(0.70, 0.36, 0.76, 1.0),
	] if lod >= U.LOD_HIGH else [
		U.col_v(0.66, 0.32, 0.72, 1.0),
		U.col_v(1.00, 0.90, 0.96, 1.0),
		U.col_v(0.70, 0.36, 0.76, 1.0),
	]
	for k in b_ys.size():
		var ring := PackedVector3Array()
		ring.resize(band_sides)
		var off: float = b_offs[k]
		for i in band_sides:
			var ang := float(i) / float(band_sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var prow := 0.036 * pow(front, 2.2)
			var scowl := -0.018 * pow(front, 1.9)
			var x := 0.022 + ca * (0.136 * h_sc + off) + prow
			var z := sa * (0.127 * h_sc + off)
			ring[i] = Vector3(x, 1.752 + hy + float(b_ys[k]) + scowl, z)
		b_rings.append(ring)

	var b_uvs: Array = [0.0, 0.33, 0.67, 1.0] if lod >= U.LOD_HIGH else [0.0, 0.5, 1.0]
	U.append_loft(b_trim, b_rings, b_uvs, true, true, true,
		null, null, U.COL_DEFAULT, b_cols)

	# 2. Jagged 5-Spike Forged Bronze Crucible Crown Spires!
	var spikes: Array
	if lod >= U.LOD_WEB:
		spikes = [
			# [ang, height, half_w, tilt_out, has_barb]
			[0.00, 0.092, 0.022, 0.26, true],
			[-0.52, 0.072, 0.017, 0.30, true],
			[0.52, 0.072, 0.017, 0.30, true],
			[-1.08, 0.056, 0.014, 0.28, false],
			[1.08, 0.056, 0.014, 0.28, false],
		]
	else:
		spikes = [
			[0.00, 0.092, 0.022, 0.26, false],
			[-0.58, 0.068, 0.017, 0.30, false],
			[0.58, 0.068, 0.017, 0.30, false],
		]

	for sp in spikes:
		var ang: float = sp[0]
		var sp_h: float = sp[1]
		var sp_w: float = sp[2]
		var tilt_o: float = sp[3]
		var has_barb: bool = sp[4] and lod >= U.LOD_HIGH
		var ca := cos(ang)
		var sa := sin(ang)
		var front := maxf(0.0, ca)
		var base_p := Vector3(
			0.022 + ca * (0.142 * h_sc) + 0.036 * pow(front, 2.2),
			1.760 + hy - 0.018 * pow(front, 1.9),
			sa * (0.133 * h_sc)
		)
		var out_n := Vector3(ca, 0.0, sa).normalized()
		var up_d := (Vector3.UP + out_n * tilt_o).normalized()
		var lat_n := out_n.cross(up_d).normalized()
		var ax_d := up_d.cross(lat_n).normalized()

		# Sculpted beveled Crucible crown spire (6-sided smooth on Desktop!)
		var esp_sides := 6 if lod >= U.LOD_HIGH else 4
		var sr0 := U.ellipse_ring(base_p - up_d * 0.006, ax_d, lat_n, sp_w * 0.50, sp_w * 0.96, esp_sides)
		var sr1 := U.ellipse_ring(base_p + up_d * (sp_h * 0.36) + ax_d * 0.005, ax_d, lat_n, sp_w * 0.42, sp_w * 0.74, esp_sides)
		var sr2 := U.ellipse_ring(base_p + up_d * (sp_h * 0.72), ax_d, lat_n, sp_w * 0.24, sp_w * 0.36, esp_sides)
		U.append_loft(b_trim, [sr0, sr1, sr2], [0.0, 0.42, 0.76], lod >= U.LOD_HIGH, false, true,
			null, base_p + up_d * sp_h + ax_d * 0.004, U.col_v(1.0, 0.92, 0.96, 1.0))

		# Jagged side barbs on front Crucible spikes (desktop)
		if has_barb:
			for b_sgn in [-1.0, 1.0]:
				var bf: float = b_sgn
				var b_dir := (up_d * 0.62 + lat_n * (bf * 0.76) + ax_d * 0.14).normalized()
				var b_fr := U.ortho_frame_from_up(b_dir, ax_d)
				var bp := base_p + up_d * (sp_h * 0.28) + lat_n * (bf * sp_w * 0.48)
				var br0 := U.ellipse_ring(bp, b_fr[0], b_fr[2], sp_w * 0.22, sp_w * 0.32, esp_sides)
				var br1 := U.ellipse_ring(bp + b_dir * (sp_h * 0.24), b_fr[0], b_fr[2], sp_w * 0.14, sp_w * 0.18, esp_sides)
				U.append_loft(b_trim, [br0, br1], [0.0, 0.7], lod >= U.LOD_HIGH, false, true,
					null, bp + b_dir * (sp_h * 0.38), U.col_v(0.98, 0.88, 0.95, 1.0))

	# 3. Bladed Dorsal Crucible Helmet Crest (tall axe-bladed sovereign fin!)
	var comb_pts := [
		Vector3(0.146, 1.792 + hy, 0.0),
		Vector3(0.088, 1.856 + hy, 0.0),
		Vector3(0.008, 1.894 + hy, 0.0),
		Vector3(-0.076, 1.874 + hy, 0.0),
		Vector3(-0.142, 1.800 + hy, 0.0),
	]
	var comb_hs := [0.022, 0.056, 0.086, 0.074, 0.026]
	var comb_ws := [0.008, 0.015, 0.016, 0.013, 0.007]
	var c_rings: Array = []
	var c_vs: Array[float] = []
	var c_pvc: Array = []
	var blade_spine: Array[Vector3] = []
	var cn := comb_pts.size()

	for k in cn:
		var p: Vector3 = comb_pts[k]
		var prev_p: Vector3 = comb_pts[maxi(0, k - 1)]
		var next_p: Vector3 = comb_pts[mini(cn - 1, k + 1)]
		var tang := (next_p - prev_p).normalized()
		var n_up := tang.cross(Vector3.BACK).normalized()
		var h: float = comb_hs[k]
		var w: float = comb_ws[k]
		var top_pt := p + n_up * h
		blade_spine.append(top_pt + n_up * 0.004)
		c_rings.append(PackedVector3Array([
			top_pt,
			p + n_up * (h * 0.56) + Vector3(0.0, 0.0, w * 0.65),
			p - n_up * 0.018 + Vector3(0.0, 0.0, w),
			p - n_up * 0.028,
			p - n_up * 0.018 - Vector3(0.0, 0.0, w),
			p + n_up * (h * 0.56) - Vector3(0.0, 0.0, w * 0.65),
		]))
		c_vs.append(float(k) / float(cn - 1))
		c_pvc.append(PackedColorArray([
			U.col_v(1.0, 0.94, 0.0, 1.0),
			U.col_v(0.92, 0.50, 0.0, 1.0),
			U.col_v(0.50, 0.10, 0.0, 1.0),
			U.col_v(0.40, 0.00, 0.0, 1.0),
			U.col_v(0.50, 0.10, 0.0, 1.0),
			U.col_v(0.92, 0.50, 0.0, 1.0),
		]))

	U.append_loft(b_iron, c_rings, c_vs, false, true, true, null, null, U.COL_DEFAULT, [], c_pvc)

	# Forged bronze razor blade-crest capping the dorsal comb
	var fin_rings: Array = [
		PackedVector3Array([
			Vector3(0.112, 1.882 + hy, 0.0),
			Vector3(0.006, 1.918 + hy, 0.009),
			Vector3(-0.110, 1.868 + hy, 0.0),
			Vector3(0.006, 1.918 + hy, -0.009),
		]),
		PackedVector3Array([
			Vector3(0.094, 1.956 + hy, 0.0),
			Vector3(-0.014, 1.968 + hy, 0.005),
			Vector3(-0.132, 1.930 + hy, 0.0),
			Vector3(-0.014, 1.968 + hy, -0.005),
		]),
	]
	U.append_loft(b_trim, fin_rings, [0.0, 1.0], false, true, true,
		Vector3(0.002, 1.872 + hy, 0.0), Vector3(-0.036, 2.008 + hy, 0.0),
		U.col_v(1.0, 0.90, 0.94, 1.0))

	if lod >= U.LOD_HIGH:
		U.append_filigree_arch(b_trim, blade_spine, 0.0055, 0.0065,
			6, U.col_v(1.0, 0.90, 0.95, 1.0), true)


static func _append_enemy_crucible_horns(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	# Massive 14-segment (desktop) fluted, spiraled & ringed sweeping twin Crucible horns
	# rooted in ornate chased bronze temple ferrules (dramatic Soulsborne boss silhouette!)
	var hy: float = pose["head_y"]
	var segs := U.lod_seg(14, 9, lod, 6)
	var h_sides := U.lod_seg(12, 8, lod, 6)
	var fer_sides := U.lod_seg(12, 8, lod, 6)

	for side_v in [-1.0, 1.0]:
		var s_f: float = side_v
		var spine: Array[Vector3] = []
		var radii: Array[float] = []

		for k in range(segs + 1):
			var t := float(k) / float(segs)
			# Heroic dramatic forward-outward-then-sweeping-upward-and-inward boss curve
			var x := 0.026 + sin(t * PI * 0.92) * 0.098 - pow(t, 1.85) * 0.175
			var y := 1.772 + hy + t * 0.088 + pow(t, 1.56) * 0.272
			var z := s_f * (0.110 + sin(t * PI * 0.74) * 0.212 + t * 0.044 - pow(t, 3.0) * 0.036)
			spine.append(Vector3(x, y, z))

			# Pronounced periodic organic horn growth rings along the tapering shaft
			var ring_wave := 1.0 + 0.085 * pow(0.5 + 0.5 * sin(t * PI * 11.0), 2.0) * (1.0 - t * 0.65)
			radii.append(lerpf(0.045, 0.0055, pow(t, 0.70)) * ring_wave)

		# Parallel-transport orthonormal frame along the horn spline (0 sudden twist!)
		var t0 := (spine[1] - spine[0]).normalized()
		var fr0 := U.ortho_frame_from_up(t0, Vector3.UP)
		var cur_x: Vector3 = fr0[0]
		var cur_y: Vector3 = fr0[1]
		var cur_z: Vector3 = fr0[2]

		# 1. Ornate chased bronze temple ferrule socket anchoring the horn root
		var fer_p := spine[0]
		var fer_rings: Array = [
			U.ellipse_ring(fer_p - t0 * 0.022, cur_x, cur_z, 0.056, 0.052, fer_sides),
			U.ellipse_ring(fer_p - t0 * 0.006, cur_x, cur_z, 0.058, 0.054, fer_sides),
			U.ellipse_ring(fer_p + t0 * 0.012, cur_x, cur_z, 0.049, 0.045, fer_sides),
			U.ellipse_ring(fer_p + t0 * 0.028, cur_x, cur_z, 0.052, 0.048, fer_sides),
			U.ellipse_ring(fer_p + t0 * 0.044, cur_x, cur_z, 0.043, 0.039, fer_sides),
		] if lod >= U.LOD_HIGH else [
			U.ellipse_ring(fer_p - t0 * 0.018, cur_x, cur_z, 0.056, 0.052, fer_sides),
			U.ellipse_ring(fer_p + t0 * 0.014, cur_x, cur_z, 0.052, 0.048, fer_sides),
			U.ellipse_ring(fer_p + t0 * 0.042, cur_x, cur_z, 0.043, 0.039, fer_sides),
		]
		var fer_uvs: Array = [0.0, 0.22, 0.50, 0.76, 1.0] if lod >= U.LOD_HIGH else [0.0, 0.5, 1.0]
		var fer_cols: Array = [
			U.col_v(0.54, 0.18, 0.65, 1.0),
			U.col_v(0.98, 0.88, 0.96, 1.0),
			U.col_v(0.72, 0.40, 0.80, 1.0),
			U.col_v(1.00, 0.90, 0.96, 1.0),
			U.col_v(0.68, 0.35, 0.75, 1.0),
		] if lod >= U.LOD_HIGH else [
			U.col_v(0.60, 0.24, 0.68, 1.0),
			U.col_v(1.00, 0.90, 0.96, 1.0),
			U.col_v(0.68, 0.35, 0.75, 1.0),
		]
		U.append_loft(b_trim, fer_rings, fer_uvs, true, true, true,
			null, null, U.COL_DEFAULT, fer_cols)

		# 2. Fluted, spiraled & ringed horn body loft
		var rings: Array = []
		var uv_vs: Array[float] = []
		var pvc: Array = []
		var step := TAU / float(h_sides)
		var band_frames: Array = []

		for k in range(segs):
			var p := spine[k]
			var prev_p := spine[maxi(0, k - 1)]
			var next_p := spine[mini(segs, k + 1)]
			var tang := (next_p - prev_p).normalized()
			var rot_axis := cur_y.cross(tang)
			var sin_a := rot_axis.length()
			if sin_a > 1e-6:
				var cos_a := clampf(cur_y.dot(tang), -1.0, 1.0)
				var q := Quaternion(rot_axis / sin_a, atan2(sin_a, cos_a))
				cur_x = (q * cur_x).normalized()
				cur_y = tang
				cur_z = cur_x.cross(cur_y).normalized()
				cur_x = cur_y.cross(cur_z).normalized()

			var frac := float(k) / float(segs)
			var rad: float = radii[k]
			var ring := PackedVector3Array()
			var rcol := PackedColorArray()
			ring.resize(h_sides)
			rcol.resize(h_sides)

			# Record frame for ornate bronze horn bands at lower & mid sweep
			if lod >= U.LOD_WEB and (k == int(round(float(segs) * 0.28)) or (lod >= U.LOD_HIGH and k == int(round(float(segs) * 0.56)))):
				band_frames.append([p, cur_x, cur_y, cur_z, rad])

			for i in h_sides:
				var ang := float(i) * step
				# 6 spiral flutes twisting smoothly along the horn shaft
				var spiral := cos(ang * 6.0 + s_f * frac * 5.4)
				var flute_d := 1.0 + spiral * 0.11 * (1.0 - frac * 0.55)
				var rx_i := rad * flute_d
				var rz_i := rad * 0.84 * flute_d
				ring[i] = p + cur_x * (cos(ang) * rx_i) + cur_z * (sin(ang) * rz_i)
				# Deep AO in spiral grooves, burnished edge-wear on spiral crests & horn tip!
				var ao := lerpf(0.50, 0.96, spiral * 0.5 + 0.5) * lerpf(0.80, 1.0, frac)
				var wear := maxf(pow(maxf(0.0, spiral), 2.2) * 0.58, smoothstep(0.60, 1.0, frac) * 0.85)
				rcol[i] = U.col_v(ao, wear, 0.0, 1.0)

			rings.append(ring)
			uv_vs.append(frac)
			pvc.append(rcol)

		U.append_loft(b_iron, rings, uv_vs, true, true, true,
			spine[0] - t0 * 0.012, spine[segs] + cur_y * 0.012, U.COL_DEFAULT, [], pvc)

		# 3. Chased bronze decorative clasp rings hugging the lower/mid horn shaft
		for bf in band_frames:
			var bp: Vector3 = bf[0]
			var bx: Vector3 = bf[1]
			var by: Vector3 = bf[2]
			var bz: Vector3 = bf[3]
			var br: float = bf[4]
			var br_sides := U.lod_seg(10, 6, lod)
			var br_rings: Array = [
				U.ellipse_ring(bp - by * 0.008, bx, bz, br * 1.04, br * 0.90, br_sides),
				U.ellipse_ring(bp, bx, bz, br * 1.24, br * 1.08, br_sides),
				U.ellipse_ring(bp + by * 0.008, bx, bz, br * 1.04, br * 0.90, br_sides),
			]
			U.append_loft(b_trim, br_rings, [0.0, 0.5, 1.0], true, true, true,
				null, null, U.col_v(0.98, 0.88, 0.94, 1.0))


static func _append_enemy_nape_plates(
	b_iron: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	lod: int
) -> void:
	# Heavy layered angular dark-iron nape plates with jagged V-points & bronze rivets
	var hy: float = pose["head_y"]
	var h_sc := 1.04
	var n_lames := 3 if lod >= U.LOD_HIGH else (2 if lod == U.LOD_WEB else 1)
	var nape_c := U.lod_seg(13, 8, lod, 6)
	var nape_r := 3 if lod >= U.LOD_HIGH else 2
	var riv_pos: Array = []
	var riv_nrm: Array = []

	for li in n_lames:
		var lf := float(li) / float(maxi(1, n_lames - 1)) if n_lames > 1 else 0.5
		var y_top := (1.664 if n_lames == 1 else lerpf(1.668, 1.592, lf)) + hy
		var y_bot := y_top - (0.054 if n_lames == 3 else (0.070 if n_lames == 2 else 0.120))
		var back_fl_top := lerpf(0.016, 0.044, lf)
		var back_fl_bot := lerpf(0.038, 0.074, lf)
		var span := lerpf(1.30, 1.16, lf)
		var rad_step := lf * 0.009

		var l_grid: Array = []
		for r in nape_r:
			var v := float(r) / float(nape_r - 1)
			var row := PackedVector3Array()
			row.resize(nape_c)
			for c in nape_c:
				var u := float(c) / float(nape_c - 1)
				var ang := lerpf(PI - span, PI + span, u)
				var ca := cos(ang)
				var sa := sin(ang)
				var back := maxf(0.0, -ca)
				# Angular Crucible serrated lower V-edge
				var serrate := -0.012 * pow(back, 2.2) * (1.0 - v) - 0.006 * absf(sin(u * PI * 3.0)) * (1.0 - v)
				var y := lerpf(y_bot, y_top, v) + serrate
				var flare := lerpf(back_fl_bot, back_fl_top, v) * pow(back, 1.7)
				var rx := (0.118 + rad_step + (1.0 - v) * 0.009) * h_sc
				var rz := (0.110 + rad_step + (1.0 - v) * 0.007) * h_sc
				row[c] = Vector3(0.010 + ca * rx - flare, y, sa * rz)
			l_grid.append(row)

		U.append_curved_plate(b_iron, l_grid, 0.0105, 0.0025, 0.0032,
			U.col_v(0.84 - lf * 0.06, 0.24 + lf * 0.10, 0.0, 1.0),
			U.col_v(0.92, 0.80, 0.12, 1.0),
			U.col_v(0.30, 0.0, 0.0, 1.0), false)

		if lod >= U.LOD_WEB:
			for s_u in [0.16, 0.50, 0.84]:
				var ang := lerpf(PI - span, PI + span, s_u)
				var ca := cos(ang)
				var sa := sin(ang)
				var back := maxf(0.0, -ca)
				var y_r := lerpf(y_bot, y_top, 0.45) - 0.006 * pow(back, 2.0)
				var fl_r := lerpf(back_fl_bot, back_fl_top, 0.45) * pow(back, 1.7)
				var rx := (0.125 + rad_step) * h_sc
				var rz := (0.116 + rad_step) * h_sc
				riv_pos.append(Vector3(0.010 + ca * rx - fl_r, y_r, sa * rz))
				riv_nrm.append(Vector3(ca, 0.10, sa).normalized())

	if not riv_pos.is_empty() and lod >= U.LOD_HIGH:
		U.append_rivet_row(b_trim, riv_pos, riv_nrm, 0.0048, 0.0040,
			6, U.col_v(0.96, 0.84, 0.84, 1.0))


# ==============================================================================
# Shared Neck Armor: Riveted Mail Aventail & Contoured Leather Chin Straps
# ==============================================================================

static func _append_mail_aventail(
	b_mail: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	# Draped riveted chainmail aventail hanging cleanly from inside helm base
	# down into the gorget throat collar (completely seals neck at all head pitches!)
	var hy: float = pose["head_y"]
	var sc: float = pose["bulk"]
	var sides := U.lod_seg(20, 12, lod, 10)

	# 4 height stations from gorget flare (bottom) up inside the bevor/nape cavity
	# Soft-skinned smoothly from torso (bone 1) at bottom to head (bone 2) at top -> ZERO neck gap!
	var levels := [
		# [y, x_off, rx, rz, drape_wave, ao, w_head]
		[1.508 + hy, 0.014, 0.120 * sc, 0.122 * sc, 0.006, 0.56, 0.14],
		[1.546 + hy, 0.016, 0.112 * sc, 0.114 * sc, 0.005, 0.72, 0.48],
		[1.592 + hy, 0.018, 0.108 * sc, 0.106 * sc, 0.003, 0.80, 0.86],
		[1.648 + hy, 0.018, 0.102 * sc, 0.100 * sc, 0.000, 0.44, 1.00],
	]
	var keep := [0, 1, 2, 3] if lod >= U.LOD_WEB else [0, 2, 3]
	var rings: Array = []
	var uv_vs: Array[float] = []
	var pvc: Array = []
	var w_heads: Array[float] = []
	var step := TAU / float(sides)
	var freq := 7.0 if is_enemy else 8.0

	for r in keep.size():
		var lv: Array = levels[keep[r]]
		var y: float = lv[0]
		var x_off: float = lv[1]
		var rx: float = lv[2]
		var rz: float = lv[3]
		var wave: float = lv[4]
		var ao_b: float = lv[5]
		w_heads.append(float(lv[6]))

		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(sides)
		rcol.resize(sides)
		for i in sides:
			var ang := float(i) * step
			var ca := cos(ang)
			var sa := sin(ang)
			var fold := cos(ang * freq)
			var rad_f := 1.0 + fold * (wave / maxf(0.05, rx))
			var y_hem := (-0.008 * absf(sin(ang * freq * 0.5)) if r == 0 else 0.0)
			ring[i] = Vector3(x_off + ca * rx * rad_f, y + y_hem, sa * rz * rad_f)
			rcol[i] = U.col_v(ao_b * lerpf(0.76, 1.0, fold * 0.5 + 0.5), 0.0, 0.0, 1.0)
		rings.append(ring)
		uv_vs.append(float(r) / float(keep.size() - 1))
		pvc.append(rcol)

	var v_av0 := (b_mail["v"] as PackedVector3Array).size()
	# Open-ended sleeve tucked cleanly inside gorget & helmet cavity (zero pointed-cap skinning shear!)
	U.append_loft(b_mail, rings, uv_vs, true, false, false, null, null,
		U.COL_DEFAULT, [], pvc)
	var stride := sides + 1
	for r in keep.size():
		var wh := w_heads[r]
		if wh < 0.999:
			U.set_soft_skin_range(b_mail, v_av0 + r * stride, v_av0 + (r + 1) * stride, U.BONE_TORSO, wh)


static func _append_leather_chin_straps(
	b_leather: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	# Contoured stitched leather chin/neck straps + leather neck-liner collar + brass/bronze buckles
	if lod <= U.LOD_GHOST:
		return
	var hy: float = pose["head_y"]
	var h_sc := 1.04 if is_enemy else 1.0
	var strap_sides := U.lod_seg(6, 4, lod)

	# 1. Twin side chin/bevor straps running from lower cheek hinge down under the jaw
	for side_v in [-1.0, 1.0]:
		var s_f: float = side_v
		var sp := [
			Vector3(0.016, 1.662 + hy, s_f * 0.118 * h_sc),
			Vector3(0.044, 1.616 + hy, s_f * 0.114 * h_sc),
			Vector3(0.072, 1.576 + hy, s_f * 0.092 * h_sc),
			Vector3(0.092, 1.558 + hy, s_f * 0.042 * h_sc),
		]
		U.append_filigree_arch(b_leather, sp, 0.0095, 0.0045, strap_sides,
			U.col_v(0.82, 0.22, 0.0, 1.0), false)

		# Small sculpted brass/bronze chin-strap buckle on desktop
		if lod >= U.LOD_HIGH:
			var b_pos: Vector3 = sp[2] + Vector3(0.005, 0.0, s_f * 0.006)
			var out_n := Vector3(0.55, -0.20, s_f * 0.80).normalized()
			var up_n := Vector3(-0.35, 0.88, s_f * 0.30).normalized()
			U.append_buckle(b_trim, b_pos, out_n, up_n, 0.018, 0.022, 0.007,
				U.col_v(0.96, 0.84, 0.82, 1.0))

	# 2. Rolled padded leather neck-pad collar tucking between gorget and mail aventail
	U.append_ring_band(b_leather, Vector3(0.016, 1.548 + hy, 0.0),
		0.109 * h_sc, 0.108 * h_sc, 0.020, 0.010,
		U.lod_seg(16, 10, lod), U.col_v(0.76, 0.25, 0.0, 1.0), lod >= U.LOD_HIGH)
