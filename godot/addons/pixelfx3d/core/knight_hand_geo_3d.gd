extends RefCounted

# ==============================================================================
# Pixelfx3D 100x Master Sculpted Gauntlets & Articulated Hands Module
# ==============================================================================
# Dedicated geometry builder for both articulated hand bones in canonical world
# rest-pose coordinates from knight_geo_utils_3d.gd (U.knight_pose(is_enemy)):
#   - hand_r (side > 0.0, bone 5, soft-skinned wrist/cuff to elbow_r = bone 4):
#       Anatomical handshake/sabre grip around U.sword_frame(is_enemy), with
#       zero grip/riser penetration across ALL LODs, 4 individually proportioned
#       3-phalanx fingers wrapping clockwise (+s -> -u -> -s), 3-segment opposing
#       thumb wrapping counter-clockwise (+u -> -s), and a 248-deg dorsal/lateral
#       vaulted Gothic cuff with rounded arched palmar wrist notch clearing hilt.
#   - hand_l (side < 0.0, bone 9, soft-skinned wrist/cuff to elbow_l = bone 8):
#       Heroic 3/4 semi-pronated ready/combat grasp with naturally staggered
#       3-phalanx curled fingers + opposing 3-segment thumb, looking museum-
#       grade both unshielded (Caster) and behind the Crucible shield (Enemy,
#       >100 mm shield clearance).
#
# Strict Lookdev, Winding & Budget Guarantees:
#   - 100% CW-outward winding on BOTH side=+1 and side=-1, 0 degen tris, 0 NaN.
#   - Plain steel lames & metacarpals remapped to UV.y in [0.58..0.76] (wrist
#     lames [0.62..0.72]) so BOTH Desktop _SHADER_ARMOR_PBR (UV.y in [0.2..0.8])
#     AND WebGL2 _SHADER_ARMOR_PBR_WEB (fract(UV.y * 2.2) in [0.276..0.672])
#     have 0% border-filigree / orange rune stripe pollution!
#   - Leather palm/finger cores remapped to UV.y in [0.10..0.30] (after *2.6 ->
#     [0.26..0.78], stitch-free); wrist straps use [0.0..0.385] for crisp
#     saddle-stitching along strap borders.
#   - Recessed isotropic 4-in-1 chainmail wrist collar matching forearm rings.
#   - Soft 2-bone skinning (w_hand: 0.0 back rim -> 0.36 wrist -> 1.0 palm)
#     guarantees positive vambrace clearance at rest AND at 20.4 deg flexion.
# ==============================================================================

const U = preload("res://addons/pixelfx3d/core/knight_geo_utils_3d.gd")

const BONE_ELBOW_R := 4
const BONE_ELBOW_L := 8


# ==============================================================================
# Public API
# ==============================================================================

static func append_hand_geo(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	var sc: float = pose["bulk"]
	var elbow_p: Vector3 = pose["elbow_r"] if side > 0.0 else pose["elbow_l"]
	var wrist_p: Vector3 = pose["wrist_r"] if side > 0.0 else pose["wrist_l"]
	var hand_p: Vector3 = pose["hand_r"] if side > 0.0 else pose["hand_l"]
	var elbow_bone := BONE_ELBOW_R if side > 0.0 else BONE_ELBOW_L

	# Forearm orthonormal right-handed frame: f_lat.cross(fore_dir) == f_up
	var fore_dir := (wrist_p - elbow_p).normalized()
	var f_lat := fore_dir.cross(Vector3.UP).normalized()
	var f_up := f_lat.cross(fore_dir).normalized()

	# Capped strictly forward of the frac=0.72 vambrace leather strap on both arms
	# (Left 34.5mm*sc leaves generous >= +4.5mm axial margin ahead of strap even with rim!)
	var cuff_depth := (0.056 if side > 0.0 else 0.0345) * sc
	var sf := U.sword_frame(is_enemy) if side > 0.0 else {}

	# 1. Double-walled fluted Gothic / Crucible hourglass cuff + strap + recessed mail collar
	_build_cuff_and_wrist(
		buckets, wrist_p, fore_dir, f_lat, f_up,
		side, sc, cuff_depth, elbow_bone, is_enemy, lod, sf
	)

	# 2. Hand core, articulated wrist lames, metacarpal plate, knuckles, fingers & thumb
	if side > 0.0:
		_build_right_sword_hand(
			buckets, wrist_p, fore_dir, f_lat, f_up,
			sc, cuff_depth, elbow_bone, is_enemy, lod, sf
		)
	else:
		_build_left_heroic_hand(
			buckets, wrist_p, hand_p, fore_dir, f_lat, f_up,
			sc, cuff_depth, elbow_bone, is_enemy, lod
		)


# ==============================================================================
# Helpers: Sword Grip Clearance Envelope, UV Remap, Rivets, Shells & Skinning
# ==============================================================================

static func _sword_grip_radii_exact(d_val: float, is_enemy: bool) -> Vector2:
	var d0 := -0.156 if is_enemy else -0.146
	var d1 := 0.136
	var rs := 0.0
	var ru := 0.0

	if d_val >= d0 - 0.004 and d_val <= d1 + 0.004:
		var t := clampf((d_val - d0) / (d1 - d0), 0.0, 1.0)
		var waist := (
			1.0 + 0.14 * sin(t * PI) - 0.06 * sin(t * TAU)
			if is_enemy else
			0.96 + 0.18 * sin(t * PI) + 0.07 * sin((t - 0.35) * PI)
		)
		var end_pinch := 1.0 - 0.12 * pow(absf(t * 2.0 - 1.0), 3.0)
		var rib_max := 0.0022 * sin(t * PI)
		rs = (0.0195 if is_enemy else 0.0175) * waist * end_pinch + rib_max
		ru = (0.0245 if is_enemy else 0.0220) * waist * end_pinch + rib_max

	if is_enemy:
		for sd_v in [0.114, 0.006, -0.086]:
			var dd := absf(d_val - float(sd_v))
			if dd <= 0.0115:
				var f := clampf(1.0 - dd / 0.0105, 0.0, 1.0)
				var s_rs := lerpf(0.0235, 0.0270, f)
				var s_ru := lerpf(0.0285, 0.0320, f)
				if dd <= 0.0045:
					s_rs = maxf(s_rs, 0.0278)
					s_ru = maxf(s_ru, 0.0328)
				rs = maxf(rs, s_rs)
				ru = maxf(ru, s_ru)
	else:
		var risers := [
			[0.118, 0.0225, 0.0265, 0.016, 0.0035],
			[0.004, 0.0225, 0.0272, 0.015, 0.0042],
			[-0.078, 0.0210, 0.0252, 0.014, 0.0038],
		]
		for r_spec in risers:
			var dd := absf(d_val - float(r_spec[0]))
			var hh := float(r_spec[3]) * 0.5 + 0.0015
			if dd <= hh:
				var f := clampf(1.0 - dd / hh, 0.0, 1.0)
				var bd := float(r_spec[4]) * sqrt(f)
				rs = maxf(rs, float(r_spec[1]) + bd)
				ru = maxf(ru, float(r_spec[2]) + bd)

	return Vector2(rs, ru)


static func _sword_grip_radii(d_val: float, is_enemy: bool, span: float = 0.007) -> Vector2:
	var r_c := _sword_grip_radii_exact(d_val, is_enemy)
	var r_m := _sword_grip_radii_exact(d_val - span, is_enemy)
	var r_p := _sword_grip_radii_exact(d_val + span, is_enemy)
	return Vector2(
		maxf(r_c.x, maxf(r_m.x, r_p.x)),
		maxf(r_c.y, maxf(r_m.y, r_p.y))
	)


static func _grip_pt(
	sf: Dictionary,
	is_enemy: bool,
	d_val: float,
	theta: float,
	dr_s: float,
	dr_u: float,
	span: float = 0.007
) -> Vector3:
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var s: Vector3 = sf["side"]
	var u: Vector3 = sf["up"]
	var gr := _sword_grip_radii(d_val, is_enemy, span)
	return o + d * d_val + s * (cos(theta) * (gr.x + dr_s)) + u * (sin(theta) * (gr.y + dr_u))


static func _push_clear_of_sword(
	pt: Vector3,
	sf: Dictionary,
	is_enemy: bool,
	min_clear: float
) -> Vector3:
	if sf.is_empty():
		return pt
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var s: Vector3 = sf["side"]
	var u: Vector3 = sf["up"]
	var rel := pt - o
	var dv := rel.dot(d)
	var d0 := -0.162 if is_enemy else -0.152
	var d1 := 0.142
	if dv < d0 or dv > d1:
		return pt
	var sv := rel.dot(s)
	var uv := rel.dot(u)
	var gr := _sword_grip_radii(dv, is_enemy, 0.005)
	var rx := gr.x + min_clear
	var ry := gr.y + min_clear
	if rx <= 1e-4 or ry <= 1e-4:
		return pt
	var rho_sq := (sv / rx) * (sv / rx) + (uv / ry) * (uv / ry)
	if rho_sq >= 1.0:
		return pt
	var rho := sqrt(maxf(rho_sq, 1e-8))
	return o + d * dv + s * (sv / rho) + u * (uv / rho)


static func _remap_uv(
	b: Dictionary,
	v_start: int,
	u_scale: float,
	v_min: float,
	v_max: float
) -> void:
	var uvs: PackedVector2Array = b["uv"]
	var n := uvs.size()
	for i in range(v_start, n):
		var uv := uvs[i]
		uvs[i] = Vector2(uv.x * u_scale, lerpf(v_min, v_max, clampf(uv.y, 0.0, 1.0)))
	b["uv"] = uvs


static func _apply_cuff_soft_skin(
	b: Dictionary,
	v_start: int,
	wrist_p: Vector3,
	fore_dir: Vector3,
	cuff_depth: float,
	sc: float,
	elbow_bone: int
) -> void:
	var verts: PackedVector3Array = b["v"]
	var n := verts.size()
	for vi in range(v_start, n):
		var s_fore := (verts[vi] - wrist_p).dot(fore_dir)
		var w_hand := 1.0
		if s_fore <= 0.0:
			var t := clampf((s_fore + cuff_depth) / maxf(0.01, cuff_depth), 0.0, 1.0)
			var u := clampf((t - 0.24) / 0.76, 0.0, 1.0)
			w_hand = 0.36 * u * u
		else:
			var f := clampf(s_fore / (0.036 * sc), 0.0, 1.0)
			w_hand = lerpf(0.36, 1.0, smoothstep(0.0, 1.0, f))
		U.set_soft_skin_vertex(b, vi, elbow_bone, w_hand)


static func _enforce_sword_clearance_range(
	b: Dictionary,
	v_start: int,
	sf: Dictionary,
	is_enemy: bool,
	min_clear: float
) -> void:
	if sf.is_empty():
		return
	var verts: PackedVector3Array = b["v"]
	var n := verts.size()
	for vi in range(v_start, n):
		verts[vi] = _push_clear_of_sword(verts[vi], sf, is_enemy, min_clear)
	b["v"] = verts


static func _append_outer_beveled_shell(
	b: Dictionary,
	grid: Array,
	thickness: float,
	bevel: float,
	outer_col: Color,
	rim_col: Color
) -> void:
	# Compact LOD_WEB curved plate seated over a solid leather/mail core:
	# builds smooth outer face + all 4 beveled thickness perimeter skirts (omitting
	# the occluded inner backface buried inside the core -> 35% fewer tris at full curvature!).
	var n_r := grid.size()
	if n_r < 2:
		return
	var n_c := (grid[0] as PackedVector3Array).size()
	if n_c < 2:
		return

	var g_norms: Array = []
	for r in n_r:
		var row_n := PackedVector3Array()
		row_n.resize(n_c)
		var rm := maxi(0, r - 1)
		var rp := mini(n_r - 1, r + 1)
		var row_cur: PackedVector3Array = grid[r]
		var row_m: PackedVector3Array = grid[rm]
		var row_p: PackedVector3Array = grid[rp]
		for c in n_c:
			var cm := maxi(0, c - 1)
			var cp := mini(n_c - 1, c + 1)
			var nn := (row_p[c] - row_m[c]).cross(row_cur[cp] - row_cur[cm])
			row_n[c] = nn.normalized() if nn.length_squared() > 1e-10 else Vector3.UP
		g_norms.append(row_n)

	var half_t := maxf(0.001, thickness * 0.5)
	var outer_pts: Array = []
	var inner_pts: Array = []
	for r in n_r:
		var orow := PackedVector3Array()
		var irow := PackedVector3Array()
		orow.resize(n_c)
		irow.resize(n_c)
		var row_cur: PackedVector3Array = grid[r]
		var nrow_cur: PackedVector3Array = g_norms[r]
		for c in n_c:
			var p := row_cur[c]
			var nn := nrow_cur[c]
			var bev_in := Vector3.ZERO
			if bevel > 1e-5 and (r == 0 or r == n_r - 1 or c == 0 or c == n_c - 1):
				var dr_in := Vector3.ZERO
				if r == 0:
					dr_in = (grid[1] as PackedVector3Array)[c] - p
				elif r == n_r - 1:
					dr_in = (grid[n_r - 2] as PackedVector3Array)[c] - p
				var dc_in := Vector3.ZERO
				if c == 0:
					dc_in = row_cur[1] - p
				elif c == n_c - 1:
					dc_in = row_cur[n_c - 2] - p
				var dir_in := dr_in + dc_in
				if dir_in.length_squared() > 1e-10:
					bev_in = dir_in.normalized() * bevel
			orow[c] = p + nn * half_t + bev_in
			irow[c] = p - nn * half_t
		outer_pts.append(orow)
		inner_pts.append(irow)

	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]

	var count := n_r * n_c
	var o_base := verts.size()
	verts.resize(o_base + count)
	norms.resize(o_base + count)
	uvs.resize(o_base + count)
	cols.resize(o_base + count)

	var inv_r := 1.0 / float(n_r - 1)
	var inv_c := 1.0 / float(n_c - 1)
	for r in n_r:
		var orow: PackedVector3Array = outer_pts[r]
		var nrow: PackedVector3Array = g_norms[r]
		var vv := float(r) * inv_r
		var is_r_edge := (r == 0 or r == n_r - 1)
		for c in n_c:
			var k := r * n_c + c
			var is_edge := is_r_edge or (c == 0 or c == n_c - 1)
			verts[o_base + k] = orow[c]
			norms[o_base + k] = nrow[c]
			uvs[o_base + k] = Vector2(float(c) * inv_c, vv)
			cols[o_base + k] = rim_col if is_edge else outer_col

	for r in range(n_r - 1):
		for c in range(n_c - 1):
			var oa := o_base + r * n_c + c
			var ob := oa + 1
			var oc := oa + n_c
			var od := oc + 1
			indices.append(oa); indices.append(ob); indices.append(oc)
			indices.append(ob); indices.append(od); indices.append(oc)

	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols; b["idx"] = indices

	# 4 beveled perimeter thickness skirts (100% CW outward!)
	for c in range(n_c - 1):
		var o0: Vector3 = (outer_pts[0] as PackedVector3Array)[c]
		var o1: Vector3 = (outer_pts[0] as PackedVector3Array)[c + 1]
		var i0: Vector3 = (inner_pts[0] as PackedVector3Array)[c]
		var i1: Vector3 = (inner_pts[0] as PackedVector3Array)[c + 1]
		var u0 := float(c) * inv_c
		var u1 := float(c + 1) * inv_c
		U.push_flat_quad(b, o0, i0, i1, o1, Vector2(u0, 0.0), Vector2(u0, 0.08), Vector2(u1, 0.08), Vector2(u1, 0.0), rim_col)
	var last_r := n_r - 1
	for c in range(n_c - 1):
		var o0: Vector3 = (outer_pts[last_r] as PackedVector3Array)[c]
		var o1: Vector3 = (outer_pts[last_r] as PackedVector3Array)[c + 1]
		var i0: Vector3 = (inner_pts[last_r] as PackedVector3Array)[c]
		var i1: Vector3 = (inner_pts[last_r] as PackedVector3Array)[c + 1]
		var u0 := float(c) * inv_c
		var u1 := float(c + 1) * inv_c
		U.push_flat_quad(b, o0, o1, i1, i0, Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.92), Vector2(u0, 0.92), rim_col)
	for r in range(n_r - 1):
		var o0: Vector3 = (outer_pts[r] as PackedVector3Array)[0]
		var o1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[0]
		var i0: Vector3 = (inner_pts[r] as PackedVector3Array)[0]
		var i1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[0]
		var v0 := float(r) * inv_r
		var v1 := float(r + 1) * inv_r
		U.push_flat_quad(b, o0, o1, i1, i0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(0.08, v1), Vector2(0.08, v0), rim_col)
	var last_c := n_c - 1
	for r in range(n_r - 1):
		var o0: Vector3 = (outer_pts[r] as PackedVector3Array)[last_c]
		var o1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[last_c]
		var i0: Vector3 = (inner_pts[r] as PackedVector3Array)[last_c]
		var i1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[last_c]
		var v0 := float(r) * inv_r
		var v1 := float(r + 1) * inv_r
		U.push_flat_quad(b, o0, i0, i1, o1, Vector2(1.0, v0), Vector2(0.92, v0), Vector2(0.92, v1), Vector2(1.0, v1), rim_col)


static func _append_micro_rivets(
	b: Dictionary,
	positions: Array[Vector3],
	normals: Array[Vector3],
	radius: float,
	height: float,
	col_crown: Color = Color(0.99, 0.92, 0.80, 1.0)
) -> void:
	var base_c := U.col_v(0.54, 0.22, col_crown.b * 0.45, 1.0)
	var n := mini(positions.size(), normals.size())
	for i in n:
		var p := positions[i]
		var nn := normals[i]
		if nn.length_squared() < 1e-10:
			continue
		var fr := U.ortho_frame_from_up(nn.normalized())
		var ax_x: Vector3 = fr[0]
		var ax_y: Vector3 = fr[1]
		var ax_z: Vector3 = fr[2]
		var r0 := p + ax_x * radius
		var r1 := p + ax_z * radius
		var r2 := p - ax_x * radius
		var r3 := p - ax_z * radius
		var apex := p + ax_y * height
		U.push_flat_tri(b, apex, r0, r1, Vector2(0.5, 0.66), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_crown, base_c, base_c)
		U.push_flat_tri(b, apex, r1, r2, Vector2(0.5, 0.66), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_crown, base_c, base_c)
		U.push_flat_tri(b, apex, r2, r3, Vector2(0.5, 0.66), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_crown, base_c, base_c)
		U.push_flat_tri(b, apex, r3, r0, Vector2(0.5, 0.66), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_crown, base_c, base_c)


static func _append_pyramid_spur(
	b: Dictionary,
	base_p: Vector3,
	out_dir: Vector3,
	axis_x: Vector3,
	half_w: float,
	half_d: float,
	height: float,
	col_tip: Color
) -> void:
	var y_n := out_dir.normalized()
	var x_n := (axis_x - y_n * y_n.dot(axis_x)).normalized()
	var z_n := x_n.cross(y_n).normalized()
	var r0 := base_p + x_n * half_w
	var r1 := base_p + z_n * half_d
	var r2 := base_p - x_n * half_w
	var r3 := base_p - z_n * half_d
	var apex := base_p + y_n * height
	var base_c := U.col_v(0.62, 0.35, col_tip.b * 0.5, 1.0)
	U.push_flat_tri(b, apex, r0, r1, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)
	U.push_flat_tri(b, apex, r1, r2, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)
	U.push_flat_tri(b, apex, r2, r3, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)
	U.push_flat_tri(b, apex, r3, r0, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)


# ==============================================================================
# 1. Double-Walled Fluted Hourglass Cuff + Wrist Strap + Recessed Mail Collar
# ==============================================================================

static func _build_cuff_and_wrist(
	buckets: Dictionary,
	wrist_p: Vector3,
	fore_dir: Vector3,
	f_lat: Vector3,
	f_up: Vector3,
	side: float,
	sc: float,
	cuff_depth: float,
	elbow_bone: int,
	is_enemy: bool,
	lod: int,
	sf: Dictionary
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]

	# Concentric inner clearance radii:
	#   Right hand: 77x73 -> 65x62mm*sc (+7..+15mm vambrace clearance)
	#   Left hand:  70x68 -> 63x61mm*sc (+5..+10mm vambrace clearance AND >100mm shield clearance!)
	var r_back_lat := (0.077 if side > 0.0 else 0.070) * sc
	var r_back_up := (0.073 if side > 0.0 else 0.068) * sc
	var r_mid_lat := (0.070 if side > 0.0 else 0.066) * sc
	var r_mid_up := (0.067 if side > 0.0 else 0.064) * sc
	var r_wr_lat := (0.065 if side > 0.0 else 0.063) * sc
	var r_wr_up := (0.062 if side > 0.0 else 0.061) * sc

	var stations: Array = (
		[
			[-1.00, r_back_lat, r_back_up],
			[-0.58, r_mid_lat, r_mid_up],
			[-0.18, r_wr_lat, r_wr_up],
			[0.14, r_wr_lat, r_wr_up],
		]
		if lod >= U.LOD_HIGH else
		(
			[
				[-1.00, r_back_lat, r_back_up],
				[-0.35, r_mid_lat, r_mid_up],
				[0.10, r_wr_lat, r_wr_up],
			]
			if lod == U.LOD_WEB else
			[
				[-1.00, r_back_lat, r_back_up],
				[0.06, r_wr_lat, r_wr_up],
			]
		)
	)

	var thick := (0.0044 if is_enemy else 0.0040) * sc
	var half_t := thick * 0.5
	var n_cols := 11 if lod >= U.LOD_HIGH else (7 if lod == U.LOD_WEB else 6)
	var n_rows := stations.size()
	var cusp_scale := 1.0 if side > 0.0 else 0.48

	var cuff_grid: Array = []
	for r in n_rows:
		var st: Array = stations[r]
		var sf_k: float = float(st[0])
		var r_lat: float = float(st[1]) + half_t
		var r_up: float = float(st[2]) + half_t
		var vr := float(r) / float(n_rows - 1)

		var ang_min := 0.0
		var ang_max := 0.0
		if side > 0.0:
			var arch := lerpf(deg_to_rad(124.0), deg_to_rad(108.0), vr)
			ang_min = PI * 0.5 - arch
			ang_max = PI * 0.5 + arch
		else:
			var arch_l := lerpf(deg_to_rad(158.0), deg_to_rad(150.0), vr)
			ang_min = PI * 0.5 - arch_l
			ang_max = PI * 0.5 + arch_l

		var row := PackedVector3Array()
		row.resize(n_cols)
		var back_flare := 1.0 - vr
		for c in n_cols:
			var uc := float(c) / float(n_cols - 1)
			var ang := lerpf(ang_min, ang_max, uc)
			var ca := cos(ang)
			var sa := sin(ang)
			var dorsal := maxf(0.0, sa)
			var edge_prox := maxf(0.0, 1.0 - minf(uc, 1.0 - uc) * 4.5)

			var flute := 0.0
			var rim_axial := 0.0
			if is_enemy:
				var rib_ang := ang - PI * 0.5
				flute = pow(maxf(0.0, cos(rib_ang * 3.0)), 3.0) * 0.0032 * sc * (0.35 + 0.65 * back_flare)
				if r == 0:
					var crown_step := cos(rib_ang * 3.0)
					rim_axial = (-0.0055 if crown_step > 0.35 else 0.0020) * sc * dorsal * cusp_scale
			else:
				var f_ang := ang - PI * 0.5
				flute = cos(f_ang * 8.0) * 0.0020 * sc * (0.25 + 0.75 * back_flare) * (0.35 + 0.65 * dorsal)
				flute += pow(dorsal, 3.0) * 0.0036 * sc * back_flare
				if r == 0:
					rim_axial = -pow(dorsal, 2.4) * 0.0068 * sc * cusp_scale

			# Softly round the lower-palmar undercut corners on hand_r (P2-3)
			if side > 0.0 and r == 0:
				rim_axial += edge_prox * edge_prox * 0.0065 * sc
			elif side > 0.0 and r == n_rows - 1:
				rim_axial -= edge_prox * edge_prox * 0.0045 * sc

			var s_pos := sf_k * cuff_depth + rim_axial
			var pt := (
				wrist_p
				+ fore_dir * s_pos
				+ f_lat * (ca * (r_lat + flute))
				+ f_up * (sa * (r_up + flute))
			)
			if side > 0.0:
				pt = _push_clear_of_sword(pt, sf, is_enemy, half_t + 0.0035)
			row[c] = pt
		cuff_grid.append(row)

	var v_cuff := (b_iron["v"] as PackedVector3Array).size()
	U.append_curved_plate(
		b_iron, cuff_grid, thick, 0.0014 * sc, 0.0022 * sc,
		U.col_v(0.92, 0.28, 0.0, 1.0),
		U.col_v(0.96, 0.84, 0.0 if is_enemy else 0.16, 1.0),
		U.col_v(0.38, 0.0, 0.0, 1.0),
		false
	)
	# Dual-safe Desktop + WebGL2 plain steel UV.y in [0.58..0.76] (0% filigree stripe hits!)
	_remap_uv(b_iron, v_cuff, 0.85, 0.58, 0.76)
	if side > 0.0:
		_enforce_sword_clearance_range(b_iron, v_cuff, sf, is_enemy, 0.0022)
	_apply_cuff_soft_skin(b_iron, v_cuff, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

	# 1b. Rolled Gilded / Forged Bronze Rear Cuff Border + Caster Trefoil Crest / Enemy Spine Ribs
	var back_row: PackedVector3Array = cuff_grid[0]
	var rim_pts: Array[Vector3] = []
	for c in back_row.size():
		var p_r := back_row[c]
		var radial := p_r - (wrist_p - fore_dir * cuff_depth)
		radial = (radial - fore_dir * radial.dot(fore_dir)).normalized()
		var rp := p_r + radial * (half_t + 0.0010 * sc)
		if side > 0.0:
			rp = _push_clear_of_sword(rp, sf, is_enemy, 0.0050)
		rim_pts.append(rp)

	var v_rim := (b_trim["v"] as PackedVector3Array).size()
	var rim_r := (0.0042 if is_enemy else 0.0038) * sc
	U.append_filigree_arch(
		b_trim, rim_pts, rim_r, rim_r * 0.90, 4,
		U.col_v(0.98, 0.88, 0.92, 1.0), false
	)
	if lod >= U.LOD_WEB:
		if is_enemy:
			if lod >= U.LOD_HIGH:
				var rib_cols := [2, n_cols / 2, n_cols - 3] if n_cols >= 7 else [1, n_cols / 2, n_cols - 2]
				for rc_i in rib_cols:
					var gp0: Vector3 = (cuff_grid[0] as PackedVector3Array)[rc_i]
					var gp1: Vector3 = (cuff_grid[n_rows - 1] as PackedVector3Array)[rc_i]
					var g_rad := gp0 - wrist_p
					g_rad = (g_rad - fore_dir * g_rad.dot(fore_dir)).normalized()
					U.append_bevel_strip(
						b_trim,
						gp0 + g_rad * (half_t + 0.0018 * sc),
						gp1 + g_rad * (half_t + 0.0014 * sc),
						0.0036 * sc, 0.0028 * sc,
						U.col_v(0.96, 0.86, 0.88, 1.0)
					)
		else:
			var mid_c := n_cols / 2
			var crest_p := (cuff_grid[0] as PackedVector3Array)[mid_c] + f_up * (half_t + 0.0028 * sc)
			U.append_medallion(
				b_trim, crest_p, f_up, fore_dir, 0.0085 * sc, 0.0105 * sc, 0.0042 * sc,
				U.col_v(0.99, 0.90, 0.95, 1.0), 4
			)
			if lod >= U.LOD_HIGH:
				var out_c := 1 if side > 0.0 else (n_cols - 2)
				var h_p0: Vector3 = (cuff_grid[1] as PackedVector3Array)[out_c]
				var h_p1: Vector3 = (cuff_grid[n_rows - 1] as PackedVector3Array)[out_c]
				var h_out := f_lat * side
				var h_mid := h_p0.lerp(h_p1, 0.45) + h_out * (half_t + 0.0022 * sc)
				U.append_basis_cylinder(
					b_trim, h_mid - fore_dir * (0.010 * sc), h_mid + fore_dir * (0.010 * sc),
					fore_dir, f_up, h_out, 0.0030 * sc, 0.0030 * sc, 5,
					U.col_v(0.96, 0.88, 0.78, 1.0), true
				)

		if lod >= U.LOD_HIGH:
			# Proud micro-rivets (+1.4mm proud so they glint cleanly above hammered steel!)
			var riv_p: Array[Vector3] = []
			var riv_n: Array[Vector3] = []
			var step_c := maxi(1, (n_cols - 1) / 5)
			for c in range(1, n_cols - 1, step_c):
				var rp0: Vector3 = (cuff_grid[0] as PackedVector3Array)[c]
				var rp1: Vector3 = (cuff_grid[1] as PackedVector3Array)[c]
				var p_riv := rp0.lerp(rp1, 0.25)
				var rn := p_riv - wrist_p
				rn = (rn - fore_dir * rn.dot(fore_dir)).normalized()
				riv_p.append(p_riv + rn * (half_t + 0.0014 * sc))
				riv_n.append(rn)
			_append_micro_rivets(b_trim, riv_p, riv_n, 0.0030 * sc, 0.0026 * sc,
				U.col_v(0.98, 0.88, 0.78, 1.0))

	if side > 0.0:
		_enforce_sword_clearance_range(b_trim, v_rim, sf, is_enemy, 0.0022)
	_apply_cuff_soft_skin(b_trim, v_rim, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

	# 1c. Contoured Stitched Leather Wrist Strap(s) + Miniature Brass/Bronze Buckle
	#   - P0-2 Fix: Left strap uses open annular collar (cap_bot=false, cap_top=false) so ZERO
	#     solid end-cap discs ever slice across r=0 inside the hollow cuff/vambrace!
	#   - P0-4 Fix: Match s_cols == n_cols on LOD_WEB & boost clearance (+4.2mm) so strap NEVER dips
	#     under steel cuff facets on WebGL2!
	#   - P1-5 Fix: Taper right strap ends cleanly into cuff flanks with inset brass keeper rivets!
	if lod >= U.LOD_WEB:
		var strap_specs: Array = (
			[[-0.22, 0.0060], [-0.54, 0.0054]] if (is_enemy and lod >= U.LOD_HIGH)
			else [[-0.28, 0.0064]]
		)
		var strap_extra := (0.0022 if lod >= U.LOD_HIGH else (0.0044 if side > 0.0 else 0.0056)) * sc
		for sp_i in strap_specs.size():
			var sp_frac: float = float(strap_specs[sp_i][0])
			var sp_hh: float = float(strap_specs[sp_i][1]) * sc
			var v_str := (b_leath["v"] as PackedVector3Array).size()
			var r_cuff_lat := lerpf(r_wr_lat, r_back_lat, absf(sp_frac)) + thick
			var r_cuff_up := lerpf(r_wr_up, r_back_up, absf(sp_frac)) + thick
			var r_lat_s := r_cuff_lat + strap_extra
			var r_up_s := r_cuff_up + strap_extra
			var s_c := wrist_p + fore_dir * (sp_frac * cuff_depth)
			if side > 0.0:
				var s_cols := n_cols # Exact 1:1 angular alignment with cuff facets (0 dipping on WEB!)
				var s_grid: Array = []
				var end_riv_p: Array[Vector3] = []
				var end_riv_n: Array[Vector3] = []
				for sr in 2:
					var dy := -sp_hh if sr == 0 else sp_hh
					var srow := PackedVector3Array()
					srow.resize(s_cols)
					for sc_i in s_cols:
						var uc := float(sc_i) / float(s_cols - 1)
						var ang := lerpf(deg_to_rad(-18.0), deg_to_rad(198.0), uc)
						# Smoothly seat/taper both ends flush into cuff edge so no chopped square sticks!
						var end_fade := smoothstep(0.0, 0.18, minf(uc, 1.0 - uc))
						var rl := lerpf(r_cuff_lat - 0.0005 * sc, r_lat_s, end_fade)
						var ru := lerpf(r_cuff_up - 0.0005 * sc, r_up_s, end_fade)
						var dy_e := dy * lerpf(0.72, 1.0, end_fade)
						var pt := (
							s_c + fore_dir * dy_e
							+ f_lat * (cos(ang) * rl)
							+ f_up * (sin(ang) * ru)
						)
						srow[sc_i] = _push_clear_of_sword(pt, sf, is_enemy, 0.0040)
					s_grid.append(srow)
				if lod >= U.LOD_HIGH:
					U.append_curved_plate(
						b_leath, s_grid, 0.0032 * sc, 0.0008 * sc, 0.0,
						U.col_v(0.76, 0.24, 0.0, 1.0),
						U.col_v(0.64, 0.16, 0.0, 1.0),
						U.col_v(0.42, 0.04, 0.0, 1.0),
						false
					)
				else:
					_append_outer_beveled_shell(
						b_leath, s_grid, 0.0032 * sc, 0.0006 * sc,
						U.col_v(0.76, 0.24, 0.0, 1.0),
						U.col_v(0.64, 0.16, 0.0, 1.0)
					)
				_remap_uv(b_leath, v_str, 1.0, 0.0, 0.385)
				# Cap both tapered palmar strap ends with inset brass keeper rivets (HIGH)
				if lod >= U.LOD_HIGH:
					var v_er := (b_trim["v"] as PackedVector3Array).size()
					var srow0: PackedVector3Array = s_grid[0]
					var srow1: PackedVector3Array = s_grid[1]
					for end_c in [1, s_cols - 2]:
						var ep := srow0[end_c].lerp(srow1[end_c], 0.5)
						var en := ep - s_c
						en = (en - fore_dir * en.dot(fore_dir)).normalized()
						end_riv_p.append(ep + en * (0.0018 * sc))
						end_riv_n.append(en)
					_append_micro_rivets(b_trim, end_riv_p, end_riv_n, 0.0024 * sc, 0.0020 * sc,
						U.col_v(0.98, 0.88, 0.78, 1.0))
					_apply_cuff_soft_skin(b_trim, v_er, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)
			else:
				# Open annular leather collar seated cleanly onto outer cuff wall (cap_bot=false, cap_top=false!)
				var st_sides := 12 if lod >= U.LOD_HIGH else 10
				var st_rings: Array = [
					U.ellipse_ring(s_c - fore_dir * sp_hh, f_lat, f_up, r_cuff_lat - 0.0004 * sc, r_cuff_up - 0.0004 * sc, st_sides),
					U.ellipse_ring(s_c - fore_dir * (sp_hh * 0.85), f_lat, f_up, r_lat_s, r_up_s, st_sides),
					U.ellipse_ring(s_c + fore_dir * (sp_hh * 0.85), f_lat, f_up, r_lat_s, r_up_s, st_sides),
					U.ellipse_ring(s_c + fore_dir * sp_hh, f_lat, f_up, r_cuff_lat - 0.0004 * sc, r_cuff_up - 0.0004 * sc, st_sides),
				]
				var st_cols: Array = [
					U.col_v(0.50, 0.06, 0.0, 1.0),
					U.col_v(0.76, 0.24, 0.0, 1.0),
					U.col_v(0.76, 0.24, 0.0, 1.0),
					U.col_v(0.50, 0.06, 0.0, 1.0),
				]
				U.append_loft(b_leath, st_rings, [0.0, 0.14, 0.86, 1.0], true, false, false,
					null, null, U.col_v(0.72, 0.20, 0.0, 1.0), st_cols)
				_remap_uv(b_leath, v_str, 1.0, 0.0, 0.385)
			_apply_cuff_soft_skin(b_leath, v_str, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

			if sp_i == 0 and lod >= U.LOD_HIGH:
				var v_bk := (b_trim["v"] as PackedVector3Array).size()
				var bk_ang := deg_to_rad(32.0) if side > 0.0 else deg_to_rad(106.0)
				var bk_dir := (f_lat * cos(bk_ang) + f_up * sin(bk_ang)).normalized()
				var bk_pos := (
					s_c
					+ f_lat * (cos(bk_ang) * (r_lat_s + 0.0036 * sc))
					+ f_up * (sin(bk_ang) * (r_up_s + 0.0036 * sc))
				)
				U.append_buckle(
					b_trim, bk_pos, bk_dir, fore_dir,
					0.0150 * sc, 0.0140 * sc, 0.0044 * sc,
					U.col_v(0.97, 0.86, 0.78, 1.0)
				)
				_apply_cuff_soft_skin(b_trim, v_bk, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

	# 1d. Recessed Isotropic 4-in-1 Chainmail Wrist Collar (tucked snugly inside cuff/wrist!)
	#   - P1-2 / P2-3 Fix: Strictly recessed inside cuff/wrist envelope (zero protruding flap!),
	#     clean open-ended cylinder on left (zero 360-deg rim self-overlap!), and isotropic ring UV!
	if lod >= U.LOD_HIGH:
		var v_ml := (b_mail["v"] as PackedVector3Array).size()
		if side > 0.0:
			var ml_cols := 8
			var ml_grid: Array = []
			var ml_s: Array[float] = [-0.006 * sc, 0.012 * sc]
			var ml_r_lat: Array[float] = [0.052 * sc, 0.044 * sc]
			var ml_r_up: Array[float] = [0.050 * sc, 0.042 * sc]
			for mr in 2:
				var mrow := PackedVector3Array()
				mrow.resize(ml_cols)
				for mc in ml_cols:
					var ang := lerpf(deg_to_rad(-8.0), deg_to_rad(188.0), float(mc) / float(ml_cols - 1))
					var pt := (
						wrist_p + fore_dir * ml_s[mr]
						+ f_lat * (cos(ang) * ml_r_lat[mr])
						+ f_up * (sin(ang) * ml_r_up[mr])
					)
					mrow[mc] = _push_clear_of_sword(pt, sf, is_enemy, 0.0034)
				ml_grid.append(mrow)
			U.append_curved_plate(
				b_mail, ml_grid, 0.0020 * sc, 0.0, 0.0,
				U.col_v(0.50, 0.05, 0.0, 1.0),
				U.col_v(0.44, 0.03, 0.0, 1.0),
				U.col_v(0.36, 0.0, 0.0, 1.0),
				false
			)
			# Arc ~160mm vs axial ~18mm -> isotropic ratio 0.44 x 0.052 -> round rings matching forearm!
			_remap_uv(b_mail, v_ml, 0.44, 0.0, 0.052)
			_enforce_sword_clearance_range(b_mail, v_ml, sf, is_enemy, 0.0022)
		else:
			# Clean closed-circumference recessed mail sleeve (cap_bot=false, cap_top=false)
			var ml_rings: Array = [
				U.ellipse_ring(wrist_p - fore_dir * (0.008 * sc), f_lat, f_up, 0.048 * sc, 0.046 * sc, 12),
				U.ellipse_ring(wrist_p + fore_dir * (0.010 * sc), f_lat, f_up, 0.040 * sc, 0.038 * sc, 12),
			]
			U.append_loft(b_mail, ml_rings, [0.0, 1.0], true, false, false, null, null,
				U.col_v(0.48, 0.04, 0.0, 1.0))
			# Full circ ~275mm vs axial ~18mm -> isotropic ratio 0.76 x 0.052!
			_remap_uv(b_mail, v_ml, 0.76, 0.0, 0.052)
		_apply_cuff_soft_skin(b_mail, v_ml, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)


# ==============================================================================
# 2. RIGHT HAND (hand_r): Anatomical Sword-Grip Sabre Gauntlet (ZERO Clipping!)
# ==============================================================================

static func _build_right_sword_hand(
	buckets: Dictionary,
	wrist_p: Vector3,
	fore_dir: Vector3,
	f_lat: Vector3,
	f_up: Vector3,
	sc: float,
	cuff_depth: float,
	elbow_bone: int,
	is_enemy: bool,
	lod: int,
	sf: Dictionary
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_leath: Dictionary = buckets["leather"]

	var d: Vector3 = sf["dir"]
	var s: Vector3 = sf["side"]
	var u: Vector3 = sf["up"]

	# 2a. Overlapping Curved Articulated Wrist-Pivot Lames (3 HIGH / 2 WEB / 0 GHOST)
	var n_wlames := 3 if lod >= U.LOD_HIGH else (2 if lod == U.LOD_WEB else 0)
	var w_cols := 7 if lod >= U.LOD_HIGH else 5
	for li in n_wlames:
		var lf := float(li + 1) / float(n_wlames + 1)
		var span_half := 0.19 if lod >= U.LOD_HIGH else 0.25
		var s0 := lerpf(0.002, 0.044, lf - span_half) * sc
		var s1 := lerpf(0.002, 0.044, lf + span_half) * sc
		var r_step := float(li) * 0.0012 * sc
		var w_grid: Array = []
		for rr in 2:
			var s_loc := s0 if rr == 0 else s1
			var t_blend := clampf(s_loc / (0.046 * sc), 0.0, 1.0)
			var row := PackedVector3Array()
			row.resize(w_cols)
			for cc in w_cols:
				var uc := float(cc) / float(w_cols - 1)
				var ang_c := lerpf(deg_to_rad(4.0), deg_to_rad(156.0), uc)
				var p_cuff := (
					wrist_p + fore_dir * s_loc
					+ f_lat * (cos(ang_c) * (0.062 * sc + r_step))
					+ f_up * (sin(ang_c) * (0.059 * sc + r_step))
				)
				var d_t := lerpf(-0.032, 0.052, uc) * sc
				var th_t := lerpf(deg_to_rad(16.0), deg_to_rad(108.0), uc)
				var dr_t := (0.0140 + 0.0030 * sin(uc * PI)) * sc + r_step
				var p_meta := _grip_pt(sf, is_enemy, d_t, th_t, dr_t, dr_t)
				var pt := p_cuff.lerp(p_meta, t_blend * 0.78)
				var ridge := sin(uc * PI) * (0.0032 if rr == 1 else 0.0012) * sc
				pt += (f_up * 0.7 + f_lat * 0.7).normalized() * ridge
				row[cc] = _push_clear_of_sword(pt, sf, is_enemy, 0.0055)
			w_grid.append(row)

		var v_wl := (b_iron["v"] as PackedVector3Array).size()
		var wl_outer := U.col_v(lerpf(0.86, 0.94, lf), 0.28, 0.0, 1.0)
		var wl_rim := U.col_v(0.95, 0.80, 0.0 if is_enemy else 0.10, 1.0)
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_iron, w_grid, 0.0034 * sc, 0.0010 * sc, 0.0009 * sc,
				wl_outer, wl_rim, U.col_v(0.40, 0.0, 0.0, 1.0), false
			)
		else:
			_append_outer_beveled_shell(b_iron, w_grid, 0.0034 * sc, 0.0008 * sc, wl_outer, wl_rim)
		# Dual-safe Desktop + WebGL2 isotropic UV.y in [0.62..0.72] (0% filigree hits, 0 stretching!)
		_remap_uv(b_iron, v_wl, 0.75, 0.62, 0.72)
		_enforce_sword_clearance_range(b_iron, v_wl, sf, is_enemy, 0.0024)
		_apply_cuff_soft_skin(b_iron, v_wl, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

		if lod >= U.LOD_HIGH:
			var v_wr := (b_trim["v"] as PackedVector3Array).size()
			var r0_row: PackedVector3Array = w_grid[0]
			var r1_row: PackedVector3Array = w_grid[1]
			var p_side_a := r0_row[0].lerp(r1_row[0], 0.5)
			var p_side_b := r0_row[w_cols - 1].lerp(r1_row[w_cols - 1], 0.5)
			var n_a := (s * 0.92 + u * 0.38).normalized()
			var n_b := (-s * 0.78 + u * 0.62).normalized()
			_append_micro_rivets(b_trim, [p_side_a + n_a * 0.002, p_side_b + n_b * 0.002],
				[n_a, n_b], 0.0024 * sc, 0.0020 * sc, U.col_v(0.98, 0.88, 0.75, 1.0))
			_apply_cuff_soft_skin(b_trim, v_wr, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

	# 2b. Sculpted Anatomical Dark Stitched Leather Palm (p_rows >= 3 on WEB -> 0 mid-riser sagitta!)
	if lod >= U.LOD_WEB:
		var p_rows := 4 if lod >= U.LOD_HIGH else 3
		var p_cols := 5 if lod >= U.LOD_HIGH else 4
		var palm_grid: Array = []
		for r in p_rows:
			var vr := float(r) / float(p_rows - 1)
			# Sample exact riser zone around d = +0.004..0.006 on mid row!
			var d_val := lerpf(-0.025, 0.065, vr) * sc
			if p_rows == 3 and r == 1:
				d_val = 0.005 * sc
			var row := PackedVector3Array()
			row.resize(p_cols)
			for c in p_cols:
				var uc := float(c) / float(p_cols - 1)
				var th := lerpf(deg_to_rad(12.0), deg_to_rad(116.0), uc)
				var thenar := smoothstep(0.45, 0.95, vr) * smoothstep(0.50, 0.92, uc) * 0.0042 * sc
				var hypo := smoothstep(0.50, 0.05, vr) * sin(uc * PI) * 0.0028 * sc
				var web_sag := (0.0018 * sc) if lod == U.LOD_WEB else 0.0
				var mid_pad := 0.0054 * sc + thenar + hypo + web_sag
				row[c] = _grip_pt(sf, is_enemy, d_val, th, mid_pad, mid_pad, 0.010)
			palm_grid.append(row)

		var v_palm := (b_leath["v"] as PackedVector3Array).size()
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_leath, palm_grid, 0.0050 * sc, 0.0010 * sc, 0.0,
				U.col_v(0.58, 0.20, 0.0, 1.0),
				U.col_v(0.46, 0.12, 0.0, 1.0),
				U.col_v(0.38, 0.04, 0.0, 1.0),
				false
			)
		else:
			_append_outer_beveled_shell(
				b_leath, palm_grid, 0.0050 * sc, 0.0008 * sc,
				U.col_v(0.58, 0.20, 0.0, 1.0),
				U.col_v(0.46, 0.12, 0.0, 1.0)
			)
		_remap_uv(b_leath, v_palm, 0.65, 0.10, 0.30)
		_enforce_sword_clearance_range(b_leath, v_palm, sf, is_enemy, 0.0024)

	# 2c. Compound-Curved Fluted Gothic / Crucible Metacarpal Dorsal Plate
	# Distal knuckle edge (c=0) extends smoothly to theta=+6 deg to hood the MCP finger roots!
	var m_rows := 5 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var m_cols := 6 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 3)
	var meta_grid: Array = []
	for r in m_rows:
		var vr := float(r) / float(m_rows - 1)
		var row := PackedVector3Array()
		row.resize(m_cols)
		for c in m_cols:
			var uc := float(c) / float(m_cols - 1)
			var d_lo := lerpf(-0.025, -0.032, uc) * sc
			var d_hi := lerpf(0.066, 0.048, uc) * sc
			var d_val := lerpf(d_lo, d_hi, vr)
			var th := lerpf(deg_to_rad(8.0), deg_to_rad(110.0), uc)
			var dome := (0.0108 + 0.0070 * sin(uc * PI) * (0.55 + 0.45 * sin(vr * PI))) * sc
			var kn_hood := (1.0 - uc) * (1.0 - uc) * 0.0030 * sc
			var wrist_tuck := uc * uc * -0.0018 * sc
			var sculpt := 0.0
			if is_enemy:
				var k_c := 1.0 - absf(uc * 2.0 - 1.0)
				sculpt = k_c * k_c * 0.0036 * sc * (0.4 + 0.6 * sin(vr * PI))
			else:
				sculpt = cos(vr * 3.0 * TAU) * 0.0014 * sc * sin(uc * PI)
			var dr := dome + kn_hood + wrist_tuck + sculpt
			row[c] = _grip_pt(sf, is_enemy, d_val, th, dr, dr)
		meta_grid.append(row)

	var v_meta := (b_iron["v"] as PackedVector3Array).size()
	var meta_rim_col := U.col_v(0.97, 0.86, 0.0 if is_enemy else 0.14, 1.0)
	if lod >= U.LOD_HIGH:
		U.append_curved_plate(
			b_iron, meta_grid, 0.0040 * sc, 0.0012 * sc, 0.0014 * sc,
			U.col_v(0.94, 0.34, 0.0, 1.0),
			meta_rim_col,
			U.col_v(0.42, 0.0, 0.0, 1.0),
			false
		)
	else:
		_append_outer_beveled_shell(
			b_iron, meta_grid, 0.0040 * sc, 0.0010 * sc,
			U.col_v(0.94, 0.34, 0.0, 1.0), meta_rim_col
		)
	_remap_uv(b_iron, v_meta, 0.55, 0.58, 0.76)
	_enforce_sword_clearance_range(b_iron, v_meta, sf, is_enemy, 0.0022)

	# 2d. Dorsal Heraldic Ornamentation seated FLUSH on meta_grid dome (zero hovering!)
	if lod >= U.LOD_WEB:
		var mid_r := m_rows / 2
		var sig_c := maxi(1, (m_cols - 1) / 3)
		var d_center: Vector3 = (meta_grid[mid_r] as PackedVector3Array)[sig_c]
		var th_sig := lerpf(deg_to_rad(8.0), deg_to_rad(110.0), float(sig_c) / float(m_cols - 1))
		var d_norm := (s * cos(th_sig) + u * sin(th_sig)).normalized()
		if is_enemy:
			U.append_medallion(
				b_trim, d_center + d_norm * (0.0020 * sc), d_norm, d,
				0.0102 * sc, 0.0122 * sc, 0.0046 * sc,
				U.col_v(0.98, 0.88, 0.94, 1.0), 6
			)
			if lod >= U.LOD_HIGH:
				for r_idx in [1, mid_r, m_rows - 2]:
					var p0 := d_center + d_norm * (0.0020 * sc)
					var p1: Vector3 = (meta_grid[r_idx] as PackedVector3Array)[0] + (s * 0.98 + u * 0.18).normalized() * (0.0020 * sc)
					U.append_bevel_strip(b_trim, p0, p1, 0.0022 * sc, 0.0018 * sc,
						U.col_v(0.96, 0.86, 0.90, 1.0))
		else:
			U.append_medallion(
				b_trim, d_center + d_norm * (0.0020 * sc), d_norm, d,
				0.0078 * sc, 0.0098 * sc, 0.0038 * sc,
				U.col_v(0.99, 0.90, 0.95, 1.0), 4
			)
			if lod >= U.LOD_HIGH:
				var tip_c := m_cols - 2
				var th_tip := lerpf(deg_to_rad(8.0), deg_to_rad(110.0), float(tip_c) / float(m_cols - 1))
				var n_tip := (s * cos(th_tip) + u * sin(th_tip)).normalized()
				var v_tip: Vector3 = (meta_grid[mid_r] as PackedVector3Array)[tip_c] + n_tip * (0.0018 * sc)
				var v_wa: Vector3 = (meta_grid[1] as PackedVector3Array)[0] + (s * 0.98 + u * 0.18).normalized() * (0.0020 * sc)
				var v_wb: Vector3 = (meta_grid[m_rows - 2] as PackedVector3Array)[0] + (s * 0.98 + u * 0.18).normalized() * (0.0020 * sc)
				U.append_filigree_arch(b_trim, [v_wa, d_center + d_norm * (0.0018 * sc), v_tip],
					0.0020 * sc, 0.0016 * sc, 4, U.col_v(0.98, 0.86, 0.94, 1.0), true)
				U.append_filigree_arch(b_trim, [v_wb, d_center + d_norm * (0.0018 * sc), v_tip],
					0.0020 * sc, 0.0016 * sc, 4, U.col_v(0.98, 0.86, 0.94, 1.0), true)

		if lod >= U.LOD_HIGH:
			var mr_p: Array[Vector3] = []
			var mr_n: Array[Vector3] = []
			for ri in [0, 1, 2, 3, 4]:
				var gp: Vector3 = (meta_grid[ri] as PackedVector3Array)[m_cols - 1]
				var gn := (u * 0.88 - s * 0.28).normalized()
				mr_p.append(gp + gn * (0.0024 * sc))
				mr_n.append(gn)
			_append_micro_rivets(b_trim, mr_p, mr_n, 0.0022 * sc, 0.0018 * sc,
				U.col_v(0.98, 0.88, 0.78, 1.0))

	# 2e. Curved 4-Crest Knuckle Gadling Ridge seated FLUSH on meta_grid distal lip (0 sky slivers!)
	var f_ds: Array[float] = [0.056 * sc, 0.032 * sc, 0.008 * sc, -0.016 * sc]
	var f_rads: Array[float] = [0.0094 * sc, 0.0098 * sc, 0.0094 * sc, 0.0084 * sc]
	var f_th_start: Array[float] = [deg_to_rad(14.0), deg_to_rad(12.0), deg_to_rad(12.0), deg_to_rad(14.0)]
	var f_th_end: Array[float] = [deg_to_rad(-184.0), deg_to_rad(-188.0), deg_to_rad(-184.0), deg_to_rad(-178.0)]

	var kn_bar_pts: Array[Vector3] = []
	for fi in 4:
		var df: float = f_ds[fi]
		var th_k: float = deg_to_rad(11.0) # sits right on meta_grid's distal rolled edge
		var dr_k := 0.0150 * sc + (0.0012 * sc if (fi == 1 or fi == 2) else 0.0)
		var kp := _grip_pt(sf, is_enemy, df, th_k, dr_k, dr_k)
		kn_bar_pts.append(kp)

		if lod >= U.LOD_WEB:
			var kn_out := (s * cos(th_k) + u * sin(th_k)).normalized()
			if is_enemy:
				var sp_h := (0.0128 if (fi == 1 or fi == 2) else 0.0108) * sc
				if lod >= U.LOD_HIGH:
					var v_kb := (b_iron["v"] as PackedVector3Array).size()
					_append_pyramid_spur(b_iron, kp - kn_out * (0.0012 * sc), kn_out, d,
						0.0074 * sc, 0.0080 * sc, 0.0048 * sc, U.col_v(0.86, 0.72, 0.0, 1.0))
					_remap_uv(b_iron, v_kb, 0.40, 0.60, 0.72)
				_append_pyramid_spur(b_trim, kp + kn_out * (0.0014 * sc), kn_out, d,
					0.0056 * sc, 0.0060 * sc, sp_h, U.col_v(0.99, 0.94, 0.90, 1.0))
			else:
				if lod >= U.LOD_HIGH:
					_append_pyramid_spur(b_trim, kp - kn_out * (0.0008 * sc), kn_out, d,
						0.0070 * sc, 0.0078 * sc, 0.0038 * sc, U.col_v(0.98, 0.88, 0.90, 1.0))
				var v_gk := (b_iron["v"] as PackedVector3Array).size()
				_append_pyramid_spur(b_iron, kp + kn_out * (0.0014 * sc), kn_out, d,
					0.0058 * sc, 0.0064 * sc, 0.0054 * sc, U.col_v(0.98, 0.92, 0.16, 1.0))
				_remap_uv(b_iron, v_gk, 0.40, 0.60, 0.72)

	U.append_filigree_arch(
		b_trim, kn_bar_pts, 0.0038 * sc, 0.0034 * sc, 4,
		U.col_v(0.98, 0.88, 0.90, 1.0), false
	)

	# 2f. 4 Articulated 3-Phalanx Fingers Wrapping CLOCKWISE (+s -> -u -> -s) Around Grip
	if lod >= U.LOD_WEB:
		for fi in 4:
			_append_wrapped_sword_finger(
				buckets, sf, f_ds[fi], f_rads[fi], f_th_start[fi], f_th_end[fi],
				sc, is_enemy, lod
			)
	else:
		var g_grid: Array = []
		for gr in 2:
			var df := (-0.020 if gr == 0 else 0.060) * sc
			var row := PackedVector3Array()
			row.resize(5)
			for gc in 5:
				var th := lerpf(deg_to_rad(-180.0), deg_to_rad(14.0), float(gc) / 4.0)
				row[gc] = _grip_pt(sf, is_enemy, df, th, 0.011 * sc, 0.011 * sc)
			g_grid.append(row)
		var v_gm := (b_iron["v"] as PackedVector3Array).size()
		U.append_curved_plate(
			b_iron, g_grid, 0.010 * sc, 0.0015 * sc, 0.0,
			U.col_v(0.92, 0.40, 0.0, 1.0),
			U.col_v(0.95, 0.76, 0.0, 1.0),
			U.col_v(0.42, 0.0, 0.0, 1.0),
			false
		)
		_remap_uv(b_iron, v_gm, 0.45, 0.58, 0.76)
		_enforce_sword_clearance_range(b_iron, v_gm, sf, is_enemy, 0.0022)

	# 2g. 3-Segment Opposing Armored Thumb Wrapping COUNTER-CLOCKWISE (+102 deg -> +186 deg)
	_append_wrapped_sword_thumb(buckets, sf, sc, is_enemy, lod)


static func _append_wrapped_sword_finger(
	buckets: Dictionary,
	sf: Dictionary,
	d_f: float,
	r_base: float,
	th_start: float,
	th_end: float,
	sc: float,
	is_enemy: bool,
	lod: int
) -> void:
	var b_leath: Dictionary = buckets["leather"]
	var s_ax: Vector3 = sf["side"]
	var u_ax: Vector3 = sf["up"]

	var n_pts := 7 if lod >= U.LOD_HIGH else 5
	var spine: Array[Vector3] = []
	var rads_out: Array[float] = []
	var rads_side: Array[float] = []
	var norms_out: Array[Vector3] = []

	for k in n_pts:
		var t := float(k) / float(n_pts - 1)
		var th := lerpf(th_start, th_end, t)
		var taper := lerpf(1.00, 0.68, pow(t, 1.35))
		var r_out := r_base * taper * 0.90
		# Tightened lateral radius (*0.86) eliminates adjacent finger overlap (P1-2)
		var r_sd := r_base * taper * 0.86
		var clear := 0.0028 + r_out
		spine.append(_grip_pt(sf, is_enemy, d_f, th, clear, clear, 0.008))
		rads_out.append(r_out)
		rads_side.append(r_sd)
		norms_out.append((s_ax * cos(th) + u_ax * sin(th)).normalized())

	var tangs: Array[Vector3] = []
	for k in n_pts:
		var prev_p: Vector3 = spine[maxi(0, k - 1)]
		var next_p: Vector3 = spine[mini(n_pts - 1, k + 1)]
		var tg := (next_p - prev_p).normalized()
		var no := (norms_out[k] - tg * tg.dot(norms_out[k])).normalized()
		tangs.append(tg)
		norms_out[k] = no

	# 1. Continuous curved 3-phalanx dark leather inner finger core
	#    Recessed slightly on dorsal side (-0.18*ro) and stopped short of closed distal steel cap (t<=0.92)
	#    so ZERO leather vertices EVER poke through steel lames or fingertips on HIGH or WEB!
	var core_sides := 5 if lod >= U.LOD_HIGH else 4
	var core_rings: Array = []
	var core_vs: Array[float] = []
	var core_cols: Array = []
	for k in n_pts:
		var t := float(k) / float(n_pts - 1)
		var smp := _sample_spine(spine, tangs, norms_out, rads_out, rads_side, t * 0.92)
		var pc: Vector3 = smp[0]
		var no: Vector3 = smp[2]
		var bs: Vector3 = smp[3]
		var ro: float = float(smp[4])
		var rs: float = float(smp[5])
		var core_c := pc - no * (ro * 0.20)
		core_rings.append(U.ellipse_ring(core_c, bs, no, rs * 0.84, ro * 0.76, core_sides))
		core_vs.append(t)
		core_cols.append(U.col_v(lerpf(0.46, 0.56, sin(t * PI)), 0.16, 0.0, 1.0))

	var end_smp := _sample_spine(spine, tangs, norms_out, rads_out, rads_side, 0.92)
	var tip_apex: Vector3 = (end_smp[0] as Vector3) - (end_smp[2] as Vector3) * (float(end_smp[4]) * 0.22) + (end_smp[1] as Vector3) * (float(end_smp[4]) * 0.26)
	var v_core := (b_leath["v"] as PackedVector3Array).size()
	U.append_loft(b_leath, core_rings, core_vs, true, true, true, null, tip_apex,
		U.col_v(0.50, 0.14, 0.0, 1.0), core_cols)
	_remap_uv(b_leath, v_core, 0.55, 0.10, 0.30)
	_enforce_sword_clearance_range(b_leath, v_core, sf, is_enemy, 0.0022)

	# 2. Overlapping Curved Beveled Steel Finger Lames (start at -0.02 tucked cleanly under knuckle lip!)
	var lame_spans: Array = (
		[
			[-0.02, 0.22, 0.0008], # Proximal 1 (tucks under metacarpal knuckle lip -> 0 dark mouth!)
			[0.18, 0.40, 0.0014],  # Proximal 2
			[0.37, 0.57, 0.0009],  # Intermediate 1
			[0.53, 0.73, 0.0015],  # Intermediate 2
			[0.70, 0.99, 0.0010],  # Closed domed distal fingertip armor cap / Enemy talon
		]
		if lod >= U.LOD_HIGH else
		[
			[-0.02, 0.51, 0.0012],
			[0.48, 0.99, 0.0011],
		]
	)
	_append_finger_lames_from_spine(
		buckets, spine, tangs, norms_out, rads_out, rads_side,
		lame_spans, sc, is_enemy, lod, sf
	)


static func _append_wrapped_sword_thumb(
	buckets: Dictionary,
	sf: Dictionary,
	sc: float,
	is_enemy: bool,
	lod: int
) -> void:
	var b_trim: Dictionary = buckets["trim"]
	var b_leath: Dictionary = buckets["leather"]
	var s_ax: Vector3 = sf["side"]
	var u_ax: Vector3 = sf["up"]

	var n_pts := 6 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 3)
	var spine: Array[Vector3] = []
	var rads_out: Array[float] = []
	var rads_side: Array[float] = []
	var norms_out: Array[Vector3] = []

	var r_th := 0.0108 * sc
	for k in n_pts:
		var t := float(k) / float(n_pts - 1)
		var th := lerpf(deg_to_rad(102.0), deg_to_rad(186.0), t)
		var d_t := lerpf(0.020, 0.056, pow(t, 0.85)) * sc
		var taper := lerpf(1.04, 0.70, pow(t, 1.3))
		var r_out := r_th * taper * 0.88
		var r_sd := r_th * taper * 0.94
		var tip_lift := smoothstep(0.55, 1.0, t) * 0.0075 * sc
		var clear := 0.0028 + r_out + tip_lift
		spine.append(_grip_pt(sf, is_enemy, d_t, th, clear, clear, 0.008))
		rads_out.append(r_out)
		rads_side.append(r_sd)
		norms_out.append((s_ax * cos(th) + u_ax * sin(th)).normalized())

	var tangs: Array[Vector3] = []
	for k in n_pts:
		var prev_p: Vector3 = spine[maxi(0, k - 1)]
		var next_p: Vector3 = spine[mini(n_pts - 1, k + 1)]
		var tg := (next_p - prev_p).normalized()
		var no := (norms_out[k] - tg * tg.dot(norms_out[k])).normalized()
		tangs.append(tg)
		norms_out[k] = no

	if lod >= U.LOD_WEB:
		var th_sides := 5 if lod >= U.LOD_HIGH else 4
		var th_rings: Array = []
		var th_vs: Array[float] = []
		var th_cols: Array = []
		for k in n_pts:
			var t := float(k) / float(n_pts - 1)
			var smp := _sample_spine(spine, tangs, norms_out, rads_out, rads_side, t * 0.90)
			var pc: Vector3 = smp[0]
			var no: Vector3 = smp[2]
			var bs: Vector3 = smp[3]
			var ro: float = float(smp[4])
			var rs: float = float(smp[5])
			th_rings.append(U.ellipse_ring(pc - no * (ro * 0.20), bs, no, rs * 0.82, ro * 0.74, th_sides))
			th_vs.append(t)
			th_cols.append(U.col_v(lerpf(0.48, 0.58, sin(t * PI)), 0.16, 0.0, 1.0))

		var end_s := _sample_spine(spine, tangs, norms_out, rads_out, rads_side, 0.90)
		var tip_apex: Vector3 = (end_s[0] as Vector3) - (end_s[2] as Vector3) * (float(end_s[4]) * 0.22) + (end_s[1] as Vector3) * (float(end_s[4]) * 0.24)
		var v_tc := (b_leath["v"] as PackedVector3Array).size()
		U.append_loft(b_leath, th_rings, th_vs, true, true, true, null, tip_apex,
			U.col_v(0.52, 0.14, 0.0, 1.0), th_cols)
		_remap_uv(b_leath, v_tc, 0.55, 0.10, 0.30)
		_enforce_sword_clearance_range(b_leath, v_tc, sf, is_enemy, 0.0022)

	var th_lames: Array = (
		[[0.00, 0.35, 0.0016], [0.31, 0.65, 0.0012], [0.62, 0.99, 0.0010]]
		if lod >= U.LOD_HIGH else
		([[0.00, 0.50, 0.0012], [0.47, 0.99, 0.0010]] if lod == U.LOD_WEB else [[0.04, 0.98, 0.0012]])
	)
	_append_finger_lames_from_spine(
		buckets, spine, tangs, norms_out, rads_out, rads_side,
		th_lames, sc, is_enemy, lod, sf, true
	)

	if lod >= U.LOD_HIGH:
		var rp := spine[0] + norms_out[0] * (rads_out[0] + 0.0040 * sc)
		_append_micro_rivets(b_trim, [rp], [norms_out[0]], 0.0026 * sc, 0.0022 * sc,
			U.col_v(0.98, 0.88, 0.80, 1.0))


# ==============================================================================
# 3. LEFT HAND (hand_l): Heroic 3/4 Semi-Pronated Ready/Combat Grasp
# ==============================================================================

static func _build_left_heroic_hand(
	buckets: Dictionary,
	wrist_p: Vector3,
	hand_p: Vector3,
	fore_dir: Vector3,
	f_lat: Vector3,
	f_up: Vector3,
	sc: float,
	cuff_depth: float,
	elbow_bone: int,
	is_enemy: bool,
	lod: int
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var b_leath: Dictionary = buckets["leather"]

	# Heroic 3/4 semi-pronated left hand frame (right-handed: h_thumb.cross(h_fwd) == h_dorsal)
	var h_fwd := (hand_p - wrist_p).normalized()
	var h_lat_raw := h_fwd.cross(Vector3.UP).normalized() # +Z (inward toward torso = thumb side)
	var h_up_raw := h_lat_raw.cross(h_fwd).normalized()   # +Y
	var roll := deg_to_rad(24.0)
	var h_thumb := (h_lat_raw * cos(roll) + h_up_raw * sin(roll)).normalized()
	var h_dorsal := (h_up_raw * cos(roll) - h_lat_raw * sin(roll)).normalized()

	var meta_base := wrist_p + h_fwd * (0.015 * sc)
	var kn_center := hand_p + h_fwd * (0.018 * sc)

	# 3a. Overlapping Articulated Wrist-Pivot Lames (3 HIGH / 2 WEB / 0 GHOST)
	var n_wlames := 3 if lod >= U.LOD_HIGH else (2 if lod == U.LOD_WEB else 0)
	var w_cols := 7 if lod >= U.LOD_HIGH else 5
	for li in n_wlames:
		var lf := float(li + 1) / float(n_wlames + 1)
		var span_half := 0.19 if lod >= U.LOD_HIGH else 0.25
		var s0 := lerpf(0.002, 0.036, lf - span_half) * sc
		var s1 := lerpf(0.002, 0.036, lf + span_half) * sc
		var r_step := float(li) * 0.0012 * sc
		var w_grid: Array = []
		for rr in 2:
			var s_loc := s0 if rr == 0 else s1
			var t_bl := clampf(s_loc / (0.038 * sc), 0.0, 1.0)
			var row := PackedVector3Array()
			row.resize(w_cols)
			for cc in w_cols:
				var uc := float(cc) / float(w_cols - 1)
				var ang_c := lerpf(deg_to_rad(20.0), deg_to_rad(188.0), uc)
				var p_cuff := (
					wrist_p + fore_dir * s_loc
					+ f_lat * (cos(ang_c) * (0.060 * sc + r_step))
					+ f_up * (sin(ang_c) * (0.058 * sc + r_step))
				)
				var sx := lerpf(1.0, -1.0, uc)
				var th_off := sx * 0.043 * sc
				var d_arch := (0.006 + 0.022 * sqrt(maxf(0.04, 1.0 - sx * sx * 0.88))) * sc + r_step
				var p_hand := meta_base + h_fwd * (s_loc * 0.72) + h_thumb * th_off + h_dorsal * d_arch
				row[cc] = p_cuff.lerp(p_hand, t_bl * 0.80)
			w_grid.append(row)

		var v_wl := (b_iron["v"] as PackedVector3Array).size()
		var wl_outer := U.col_v(lerpf(0.86, 0.94, lf), 0.28, 0.0, 1.0)
		var wl_rim := U.col_v(0.95, 0.80, 0.0 if is_enemy else 0.10, 1.0)
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_iron, w_grid, 0.0034 * sc, 0.0010 * sc, 0.0009 * sc,
				wl_outer, wl_rim, U.col_v(0.40, 0.0, 0.0, 1.0), false
			)
		else:
			_append_outer_beveled_shell(b_iron, w_grid, 0.0034 * sc, 0.0008 * sc, wl_outer, wl_rim)
		_remap_uv(b_iron, v_wl, 0.75, 0.62, 0.72)
		_apply_cuff_soft_skin(b_iron, v_wl, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

		if lod >= U.LOD_HIGH:
			var v_wr := (b_trim["v"] as PackedVector3Array).size()
			var r0_row: PackedVector3Array = w_grid[0]
			var r1_row: PackedVector3Array = w_grid[1]
			var pa := r0_row[0].lerp(r1_row[0], 0.5) + h_thumb * (0.0025 * sc)
			var pb := r0_row[w_cols - 1].lerp(r1_row[w_cols - 1], 0.5) - h_thumb * (0.0025 * sc)
			_append_micro_rivets(b_trim, [pa, pb], [h_thumb, -h_thumb], 0.0024 * sc, 0.0020 * sc,
				U.col_v(0.98, 0.88, 0.75, 1.0))
			_apply_cuff_soft_skin(b_trim, v_wr, wrist_p, fore_dir, cuff_depth, sc, elbow_bone)

	# 3b. Sculpted Anatomical Dark Leather Palm (neatly contoured INSIDE meta_grid side wrap!)
	#   - P1-4 Fix: Narrowed half_w (29..35mm) + upward lateral wrap tuck -> ZERO wooden-paddle overhang!
	#   - Extends proximally to wrist_p + 0.002*sc to seal the cupped palm cleanly over recessed mail!
	if lod >= U.LOD_WEB:
		var p_rows := 4 if lod >= U.LOD_HIGH else 3
		var p_cols := 5 if lod >= U.LOD_HIGH else 4
		var palm_grid: Array = []
		var palm_heel := wrist_p + h_fwd * (0.010 * sc)
		for r in p_rows:
			var vr := float(r) / float(p_rows - 1)
			var row := PackedVector3Array()
			row.resize(p_cols)
			var half_w := lerpf(0.028, 0.035, smoothstep(0.0, 0.85, vr)) * sc
			for c in p_cols:
				var uc := float(c) / float(p_cols - 1)
				var sx := lerpf(-1.0, 1.0, uc)
				var fwd_arch := (0.005 * (1.0 - sx * sx) + 0.004 * sx) * vr * sc
				var hollow := (1.0 - sx * sx) * sin(vr * PI) * 0.0070 * sc
				var thenar := smoothstep(0.15, 0.85, sx) * (1.0 - vr * 0.55) * 0.0065 * sc
				var hypo := smoothstep(-0.15, -0.85, sx) * (1.0 - vr * 0.50) * 0.0045 * sc
				# Curve lateral palm edges smoothly UP inside the vaulted steel side flanges!
				var side_tuck := sx * sx * 0.0065 * sc
				var palm_depth := -0.0085 * sc + hollow - thenar - hypo + side_tuck
				row[c] = (
					palm_heel.lerp(kn_center, vr)
					+ h_fwd * fwd_arch
					+ h_thumb * (sx * half_w)
					+ h_dorsal * palm_depth
				)
			palm_grid.append(row)

		var v_palm := (b_leath["v"] as PackedVector3Array).size()
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_leath, palm_grid, 0.011 * sc, 0.0018 * sc, 0.0,
				U.col_v(0.56, 0.18, 0.0, 1.0),
				U.col_v(0.48, 0.12, 0.0, 1.0),
				U.col_v(0.42, 0.06, 0.0, 1.0),
				false
			)
		else:
			_append_outer_beveled_shell(
				b_leath, palm_grid, 0.011 * sc, 0.0015 * sc,
				U.col_v(0.56, 0.18, 0.0, 1.0),
				U.col_v(0.48, 0.12, 0.0, 1.0)
			)
		_remap_uv(b_leath, v_palm, 0.65, 0.10, 0.30)

	# 3c. Compound-Curved Vaulted Gothic / Crucible Metacarpal Dorsal Plate
	var m_rows := 5 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var m_cols := 7 if lod >= U.LOD_HIGH else (5 if lod == U.LOD_WEB else 3)
	var meta_grid: Array = []
	for r in m_rows:
		var vr := float(r) / float(m_rows - 1)
		var row := PackedVector3Array()
		row.resize(m_cols)
		var half_w := lerpf(0.039, 0.044, smoothstep(0.0, 0.88, vr)) * sc
		for c in m_cols:
			var uc := float(c) / float(m_cols - 1)
			var sx := lerpf(1.0, -1.0, uc)
			var fwd_arch := (0.007 * (1.0 - sx * sx) + 0.004 * sx) * vr * sc
			var side_wrap := sqrt(maxf(0.02, 1.0 - sx * sx * 0.94))
			var wrap_d := (-0.004 + 0.026 * side_wrap) * sc
			var kn_lift := vr * vr * 0.0028 * sc
			var wrist_tuck := (1.0 - vr) * (1.0 - vr) * -0.0020 * sc
			var sculpt := 0.0
			if is_enemy:
				var kc := 1.0 - absf(sx)
				sculpt = kc * kc * 0.0038 * sc * (0.35 + 0.65 * sin(vr * PI))
			else:
				sculpt = cos(sx * 3.0 * PI) * 0.0014 * sc * sin(vr * PI)
			row[c] = (
				meta_base.lerp(kn_center + h_fwd * (0.004 * sc), vr)
				+ h_fwd * fwd_arch
				+ h_thumb * (sx * half_w)
				+ h_dorsal * (wrap_d + kn_lift + wrist_tuck + sculpt)
			)
		meta_grid.append(row)

	var v_meta := (b_iron["v"] as PackedVector3Array).size()
	# P2-2 Fix: filigree=0.0 on Enemy metacarpal rim removes stray warm orange tint!
	var meta_rim_l := U.col_v(0.97, 0.86, 0.0 if is_enemy else 0.14, 1.0)
	if lod >= U.LOD_HIGH:
		U.append_curved_plate(
			b_iron, meta_grid, 0.0040 * sc, 0.0012 * sc, 0.0014 * sc,
			U.col_v(0.94, 0.34, 0.0, 1.0),
			meta_rim_l,
			U.col_v(0.42, 0.0, 0.0, 1.0),
			false
		)
	else:
		_append_outer_beveled_shell(
			b_iron, meta_grid, 0.0040 * sc, 0.0010 * sc,
			U.col_v(0.94, 0.34, 0.0, 1.0), meta_rim_l
		)
	_remap_uv(b_iron, v_meta, 0.55, 0.58, 0.76)

	# 3d. Dorsal Heraldic Ornamentation seated FLUSH on curved meta_grid dome
	if lod >= U.LOD_WEB:
		var mid_r := m_rows / 2
		var mid_c := m_cols / 2
		var dc: Vector3 = (meta_grid[mid_r] as PackedVector3Array)[mid_c]
		if is_enemy:
			U.append_medallion(
				b_trim, dc + h_dorsal * (0.0020 * sc), h_dorsal, h_fwd,
				0.0102 * sc, 0.0122 * sc, 0.0046 * sc,
				U.col_v(0.98, 0.88, 0.94, 1.0), 6
			)
			if lod >= U.LOD_HIGH:
				for ci in [1, mid_c, m_cols - 2]:
					var p0 := dc + h_dorsal * (0.0020 * sc)
					var pm: Vector3 = (meta_grid[mid_r + 1] as PackedVector3Array)[(mid_c + ci) / 2] + h_dorsal * (0.0020 * sc)
					var p1: Vector3 = (meta_grid[m_rows - 1] as PackedVector3Array)[ci] + h_dorsal * (0.0020 * sc)
					U.append_filigree_arch(b_trim, [p0, pm, p1], 0.0022 * sc, 0.0018 * sc, 4,
						U.col_v(0.96, 0.86, 0.90, 1.0), true)
		else:
			U.append_medallion(
				b_trim, dc + h_dorsal * (0.0020 * sc), h_dorsal, h_fwd,
				0.0078 * sc, 0.0098 * sc, 0.0038 * sc,
				U.col_v(0.99, 0.90, 0.95, 1.0), 4
			)
			if lod >= U.LOD_HIGH:
				var v_tip: Vector3 = (meta_grid[0] as PackedVector3Array)[mid_c] + h_dorsal * (0.0018 * sc)
				var v_wa: Vector3 = (meta_grid[m_rows - 1] as PackedVector3Array)[1] + h_dorsal * (0.0020 * sc)
				var v_wb: Vector3 = (meta_grid[m_rows - 1] as PackedVector3Array)[m_cols - 2] + h_dorsal * (0.0020 * sc)
				U.append_filigree_arch(b_trim, [v_wa, dc + h_dorsal * (0.0018 * sc), v_tip],
					0.0020 * sc, 0.0016 * sc, 4, U.col_v(0.98, 0.86, 0.94, 1.0), true)
				U.append_filigree_arch(b_trim, [v_wb, dc + h_dorsal * (0.0018 * sc), v_tip],
					0.0020 * sc, 0.0016 * sc, 4, U.col_v(0.98, 0.86, 0.94, 1.0), true)

		if lod >= U.LOD_HIGH:
			var mr_p: Array[Vector3] = []
			var mr_n: Array[Vector3] = []
			for ci in [1, 2, 3, 4, 5]:
				var gp: Vector3 = (meta_grid[0] as PackedVector3Array)[ci]
				mr_p.append(gp + h_dorsal * (0.0022 * sc))
				mr_n.append(h_dorsal)
			_append_micro_rivets(b_trim, mr_p, mr_n, 0.0022 * sc, 0.0018 * sc,
				U.col_v(0.98, 0.88, 0.78, 1.0))

	# 3e. Curved 4-Crest Knuckle Gadling Ridge seated FLUSH & INSET inside meta_grid (0 pinky overhang!)
	#   - P1-2 Fix: Widened lateral spacing [0.030, 0.010, -0.010, -0.029] + slimmed radii -> 0 core overlap!
	var curl_bias := 12.0 if is_enemy else 0.0
	var finger_specs := [
		[0.030, 0.005, 0.001, 0.0088, 0.032, 0.024, 0.019, 26.0 + curl_bias, 48.0 + curl_bias, 36.0],
		[0.010, 0.008, 0.003, 0.0092, 0.035, 0.026, 0.020, 32.0 + curl_bias, 56.0 + curl_bias, 42.0],
		[-0.010, 0.004, 0.001, 0.0088, 0.032, 0.024, 0.018, 40.0 + curl_bias, 64.0 + curl_bias, 46.0],
		[-0.029, -0.003, -0.002, 0.0078, 0.026, 0.019, 0.015, 48.0 + curl_bias, 70.0 + curl_bias, 50.0],
	]

	var kn_bar_pts: Array[Vector3] = []
	var dist_row: PackedVector3Array = meta_grid[m_rows - 1]
	for fi in 4:
		var fs: Array = finger_specs[fi]
		var mcp_p := (
			kn_center
			+ h_thumb * (float(fs[0]) * sc)
			+ h_fwd * (float(fs[1]) * sc)
			+ h_dorsal * (float(fs[2]) * sc)
		)
		# Sample knuckle bar point directly on meta_grid distal contour (pulled inset from extreme corners!)
		var u_bar := lerpf(0.16, 0.84, float(fi) / 3.0)
		var f_c := u_bar * float(m_cols - 1)
		var ci0 := clampi(int(floor(f_c)), 0, m_cols - 1)
		var ci1 := mini(m_cols - 1, ci0 + 1)
		var kn_cap := dist_row[ci0].lerp(dist_row[ci1], f_c - float(ci0)) + h_dorsal * (0.0022 * sc)
		kn_bar_pts.append(kn_cap)

		if lod >= U.LOD_WEB:
			var kn_out := (h_dorsal * 0.94 + h_fwd * 0.34).normalized()
			if is_enemy:
				var sp_h := (0.0115 if (fi == 1 or fi == 2) else 0.0098) * sc
				if lod >= U.LOD_HIGH:
					var v_kb := (b_iron["v"] as PackedVector3Array).size()
					_append_pyramid_spur(b_iron, kn_cap - kn_out * (0.0012 * sc), kn_out, h_thumb,
						0.0070 * sc, 0.0076 * sc, 0.0044 * sc, U.col_v(0.86, 0.72, 0.0, 1.0))
					_remap_uv(b_iron, v_kb, 0.40, 0.60, 0.72)
				_append_pyramid_spur(b_trim, kn_cap + kn_out * (0.0012 * sc), kn_out, h_thumb,
					0.0052 * sc, 0.0056 * sc, sp_h, U.col_v(0.99, 0.94, 0.90, 1.0))
			else:
				if lod >= U.LOD_HIGH:
					_append_pyramid_spur(b_trim, kn_cap - kn_out * (0.0008 * sc), kn_out, h_thumb,
						0.0068 * sc, 0.0074 * sc, 0.0036 * sc, U.col_v(0.98, 0.88, 0.90, 1.0))
				var v_gk := (b_iron["v"] as PackedVector3Array).size()
				_append_pyramid_spur(b_iron, kn_cap + kn_out * (0.0012 * sc), kn_out, h_thumb,
					0.0054 * sc, 0.0060 * sc, 0.0050 * sc, U.col_v(0.98, 0.92, 0.16, 1.0))
				_remap_uv(b_iron, v_gk, 0.40, 0.60, 0.72)

			var splay := lerpf(0.05, -0.06, float(fi) / 3.0)
			var f_fwd_d := (h_fwd + h_thumb * splay).normalized()
			var f_dor_d := (h_dorsal - f_fwd_d * f_fwd_d.dot(h_dorsal)).normalized()
			_append_posed_heroic_finger(
				buckets, mcp_p + h_dorsal * (0.004 * sc), f_fwd_d, f_dor_d,
				float(fs[3]) * sc, float(fs[4]) * sc, float(fs[5]) * sc, float(fs[6]) * sc,
				deg_to_rad(float(fs[7])), deg_to_rad(float(fs[8])), deg_to_rad(float(fs[9])),
				sc, is_enemy, lod
			)

	U.append_filigree_arch(
		b_trim, kn_bar_pts, 0.0036 * sc, 0.0032 * sc, 4,
		U.col_v(0.98, 0.88, 0.90, 1.0), false
	)

	if lod <= U.LOD_GHOST:
		var g_grid: Array = []
		for gr in 3:
			var vf := float(gr) * 0.5
			var curl := vf * deg_to_rad(108.0)
			var ext := sin(curl) * 0.044 * sc + vf * 0.020 * sc
			var drop := -(1.0 - cos(curl)) * 0.044 * sc
			var row := PackedVector3Array()
			row.resize(3)
			for gc in 3:
				var sx := lerpf(1.0, -1.0, float(gc) * 0.5)
				row[gc] = kn_center + h_fwd * ext + h_dorsal * (0.013 * sc + drop) + h_thumb * (sx * lerpf(0.039, 0.031, vf) * sc)
			g_grid.append(row)
		var v_gm := (b_iron["v"] as PackedVector3Array).size()
		U.append_curved_plate(
			b_iron, g_grid, 0.012 * sc, 0.0015 * sc, 0.0,
			U.col_v(0.92, 0.40, 0.0, 1.0),
			U.col_v(0.95, 0.76, 0.0, 1.0),
			U.col_v(0.42, 0.0, 0.0, 1.0),
			false
		)
		_remap_uv(b_iron, v_gm, 0.45, 0.58, 0.76)

	# 3f. 3-Segment Opposing Armored Thumb on Left Hand
	var th_base := meta_base + h_fwd * (0.012 * sc) + h_thumb * (0.035 * sc) - h_dorsal * (0.004 * sc)
	var th_dir0 := (h_fwd * 0.76 + h_thumb * 0.56 - h_dorsal * 0.32).normalized()
	var th_dor0 := (h_dorsal * 0.62 + h_thumb * 0.78).normalized()
	th_dor0 = (th_dor0 - th_dir0 * th_dir0.dot(th_dor0)).normalized()
	_append_posed_heroic_finger(
		buckets, th_base, th_dir0, th_dor0,
		0.0104 * sc, 0.028 * sc, 0.023 * sc, 0.019 * sc,
		deg_to_rad(14.0), deg_to_rad(34.0), deg_to_rad(28.0),
		sc, is_enemy, lod, true
	)
	if lod >= U.LOD_HIGH:
		var rp := th_base + th_dor0 * (0.0125 * sc)
		_append_micro_rivets(b_trim, [rp], [th_dor0], 0.0026 * sc, 0.0022 * sc,
			U.col_v(0.98, 0.88, 0.80, 1.0))


static func _append_posed_heroic_finger(
	buckets: Dictionary,
	p_mcp: Vector3,
	fwd_in: Vector3,
	dor_in: Vector3,
	r_base: float,
	l_prox: float,
	l_inter: float,
	l_dist: float,
	ang_mcp: float,
	ang_pip: float,
	ang_dip: float,
	sc: float,
	is_enemy: bool,
	lod: int,
	is_thumb: bool = false
) -> void:
	var b_leath: Dictionary = buckets["leather"]
	var d0 := (fwd_in * cos(ang_mcp) - dor_in * sin(ang_mcp)).normalized()
	var n0 := (dor_in * cos(ang_mcp) + fwd_in * sin(ang_mcp)).normalized()

	var a1 := ang_mcp + ang_pip
	var d1 := (fwd_in * cos(a1) - dor_in * sin(a1)).normalized()
	var n1 := (dor_in * cos(a1) + fwd_in * sin(a1)).normalized()

	var a2 := a1 + ang_dip
	var d2 := (fwd_in * cos(a2) - dor_in * sin(a2)).normalized()
	var n2 := (dor_in * cos(a2) + fwd_in * sin(a2)).normalized()

	var p0 := p_mcp
	var p1 := p0 + d0 * l_prox
	var p2 := p1 + d1 * l_inter
	var p3 := p2 + d2 * l_dist

	var raw_pts: Array[Vector3]
	var raw_nrm: Array[Vector3]
	if lod >= U.LOD_HIGH:
		raw_pts = [p0, p0.lerp(p1, 0.50), p1, p1.lerp(p2, 0.50), p2, p2.lerp(p3, 0.52), p3]
		raw_nrm = [n0, n0, (n0 + n1).normalized(), n1, (n1 + n2).normalized(), n2, n2]
	else:
		raw_pts = [p0, p1, p2, p3]
		raw_nrm = [n0, (n0 + n1).normalized(), (n1 + n2).normalized(), n2]

	var n_pts := raw_pts.size()
	var tangs: Array[Vector3] = []
	var norms_out: Array[Vector3] = []
	var rads_out: Array[float] = []
	var rads_side: Array[float] = []

	for k in n_pts:
		var t := float(k) / float(n_pts - 1)
		var prev_p: Vector3 = raw_pts[maxi(0, k - 1)]
		var next_p: Vector3 = raw_pts[mini(n_pts - 1, k + 1)]
		var tg := (next_p - prev_p).normalized()
		var no := (raw_nrm[k] - tg * tg.dot(raw_nrm[k])).normalized()
		tangs.append(tg)
		norms_out.append(no)
		var taper := lerpf(1.02 if is_thumb else 1.00, 0.68, pow(t, 1.35))
		rads_out.append(r_base * taper * 0.88)
		rads_side.append(r_base * taper * (0.94 if is_thumb else 0.85))

	if lod >= U.LOD_WEB:
		var core_sides := 5 if lod >= U.LOD_HIGH else 4
		var core_rings: Array = []
		var core_vs: Array[float] = []
		var core_cols: Array = []
		var max_t := 0.90 if is_thumb else 0.92
		for k in n_pts:
			var t := float(k) / float(n_pts - 1)
			var smp := _sample_spine(raw_pts, tangs, norms_out, rads_out, rads_side, t * max_t)
			var pc: Vector3 = smp[0]
			var no: Vector3 = smp[2]
			var bs: Vector3 = smp[3]
			var ro: float = float(smp[4])
			var rs: float = float(smp[5])
			core_rings.append(U.ellipse_ring(pc - no * (ro * 0.20), bs, no, rs * 0.84, ro * 0.75, core_sides))
			core_vs.append(t)
			core_cols.append(U.col_v(lerpf(0.46, 0.56, sin(t * PI)), 0.16, 0.0, 1.0))

		var end_s := _sample_spine(raw_pts, tangs, norms_out, rads_out, rads_side, max_t)
		var tip_apex: Vector3 = (end_s[0] as Vector3) - (end_s[2] as Vector3) * (float(end_s[4]) * 0.22) + (end_s[1] as Vector3) * (float(end_s[4]) * 0.26)
		var v_core := (b_leath["v"] as PackedVector3Array).size()
		U.append_loft(b_leath, core_rings, core_vs, true, true, true, null, tip_apex,
			U.col_v(0.50, 0.14, 0.0, 1.0), core_cols)
		_remap_uv(b_leath, v_core, 0.55, 0.10, 0.30)

	var lame_spans: Array
	if is_thumb:
		lame_spans = (
			[[0.00, 0.35, 0.0016], [0.31, 0.65, 0.0012], [0.62, 0.99, 0.0010]]
			if lod >= U.LOD_HIGH else
			([[0.00, 0.50, 0.0012], [0.47, 0.99, 0.0010]] if lod == U.LOD_WEB else [[0.04, 0.98, 0.0012]])
		)
	else:
		lame_spans = (
			[
				[-0.02, 0.22, 0.0008],
				[0.18, 0.40, 0.0014],
				[0.37, 0.57, 0.0009],
				[0.53, 0.73, 0.0015],
				[0.70, 0.99, 0.0010],
			]
			if lod >= U.LOD_HIGH else
			[[-0.02, 0.51, 0.0012], [0.48, 0.99, 0.0011]]
		)

	_append_finger_lames_from_spine(
		buckets, raw_pts, tangs, norms_out, rads_out, rads_side,
		lame_spans, sc, is_enemy, lod, {}, is_thumb
	)


# ==============================================================================
# 4. Shared Sculpted Overlapping Finger/Thumb Lame & Crucible Talon Generator
# ==============================================================================

static func _sample_spine(
	pts: Array[Vector3],
	tangs: Array[Vector3],
	norms: Array[Vector3],
	r_outs: Array[float],
	r_sides: Array[float],
	t_in: float
) -> Array:
	var n := pts.size()
	if t_in < 0.0:
		# Smooth linear backward extrapolation so proximal lame 0 tucks cleanly under knuckle lip!
		var tg0 := tangs[0]
		var no0 := norms[0]
		var bs0 := tg0.cross(no0).normalized()
		var seg_l := pts[0].distance_to(pts[1]) * float(n - 1)
		return [pts[0] + tg0 * (t_in * seg_l), tg0, no0, bs0, r_outs[0], r_sides[0]]
	var f := clampf(t_in, 0.0, 1.0) * float(n - 1)
	var i0 := clampi(int(floor(f)), 0, n - 1)
	var i1 := mini(n - 1, i0 + 1)
	var u := f - float(i0)
	var p := pts[i0].lerp(pts[i1], u)
	var tg := tangs[i0].lerp(tangs[i1], u).normalized()
	var no := norms[i0].lerp(norms[i1], u)
	no = (no - tg * tg.dot(no)).normalized()
	var bs := tg.cross(no).normalized()
	var ro := lerpf(r_outs[i0], r_outs[i1], u)
	var rs := lerpf(r_sides[i0], r_sides[i1], u)
	return [p, tg, no, bs, ro, rs]


static func _append_finger_lames_from_spine(
	buckets: Dictionary,
	spine: Array[Vector3],
	tangs: Array[Vector3],
	norms_out: Array[Vector3],
	rads_out: Array[float],
	rads_side: Array[float],
	lame_spans: Array,
	sc: float,
	is_enemy: bool,
	lod: int,
	sf: Dictionary,
	is_thumb: bool = false
) -> void:
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]

	var n_lames := lame_spans.size()
	# 5 cols on HIGH, 4 cols on WEB (with dorsal-recessed leather core -> 0 burst-through & <=1800t!)
	var arch_cols := 5 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 3)
	var thick := (0.0024 if is_enemy else 0.0021) * sc
	var half_t := thick * 0.5
	# Narrowed wrap angle (85 deg fingers / 94 deg thumb) eliminates adjacent finger overlap (P1-2)!
	var max_alpha := deg_to_rad(94.0 if is_thumb else 85.0)

	for li in n_lames:
		var sp: Array = lame_spans[li]
		var t0: float = float(sp[0])
		var t1: float = float(sp[1])
		var step_out: float = (float(sp[2]) + 0.0006) * sc
		var is_distal := (li == n_lames - 1)

		# Use 3 rows on ALL LOD_WEB wrapped lames (eliminating chord-sagitta into sword grip!)
		# and on HIGH distal fingertips/thumb caps (closing them into sleek sculpted almond domes!).
		var l_rows := 3 if (lod == U.LOD_WEB or (is_distal and lod >= U.LOD_HIGH)) else 2
		var l_grid: Array = []
		for rr in l_rows:
			var vr := float(rr) / float(l_rows - 1)
			var tt := lerpf(t0, t1, vr)
			var smp := _sample_spine(spine, tangs, norms_out, rads_out, rads_side, tt)
			var p_c: Vector3 = smp[0]
			var tg: Vector3 = smp[1]
			var no: Vector3 = smp[2]
			var bs: Vector3 = smp[3]
			var ro: float = float(smp[4])
			var rs: float = float(smp[5])

			# Sleek closed-dome distal armor hood (prevents blunt open-cup thumb & leather nub peek!)
			var tip_w_mul := 1.0
			var tip_h_mul := 1.0
			var tip_ext := 0.0
			var tip_dip := 0.0
			if is_distal and vr > 0.48:
				var tf := clampf((vr - 0.48) / 0.52, 0.0, 1.0)
				tip_w_mul = lerpf(1.0, 0.24 if is_enemy else 0.28, tf * tf)
				tip_h_mul = lerpf(1.0, 0.30 if is_enemy else 0.34, tf * tf)
				tip_ext = (0.0058 if is_enemy else 0.0046) * sc * tf
				tip_dip = -ro * 0.24 * tf * tf # curves gently over front of leather tip

			var flare := (0.0007 * vr) * sc
			var row := PackedVector3Array()
			row.resize(arch_cols)
			for cc in arch_cols:
				var uc := float(cc) / float(arch_cols - 1)
				var alpha := lerpf(-max_alpha, max_alpha, uc)
				var ca := cos(alpha)
				var sa := sin(alpha)
				var crest := (0.0018 if is_enemy else 0.0011) * sc * pow(maxf(0.0, ca), 3.0)
				var rad_s := (rs + half_t + step_out + flare) * tip_w_mul
				var rad_o := (ro + half_t + step_out + flare + crest) * tip_h_mul
				row[cc] = p_c + tg * tip_ext - bs * (sa * rad_s) + no * (ca * rad_o + tip_dip)
			l_grid.append(row)

		var v_lm := (b_iron["v"] as PackedVector3Array).size()
		var ao_l := 0.94 if (li % 2 == 1 or is_distal) else 0.88
		var lm_outer := U.col_v(ao_l, 0.32 if not is_distal else 0.48, 0.0, 1.0)
		var lm_rim := U.col_v(0.96, 0.84, 0.0 if is_enemy else 0.10, 1.0)
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_iron, l_grid, thick, 0.0006 * sc, 0.0004 * sc,
				lm_outer, lm_rim, U.col_v(0.40, 0.0, 0.0, 1.0), false
			)
		else:
			# Compact beveled outer shell on LOD_WEB keeps tri count strictly <= 1800t at full 3x5 curvature!
			_append_outer_beveled_shell(b_iron, l_grid, thick, 0.0005 * sc, lm_outer, lm_rim)

		# Dual-safe Desktop + WebGL2 plain steel UV.y in [0.58..0.76]
		_remap_uv(b_iron, v_lm, 0.36, 0.58, 0.76)
		if not sf.is_empty():
			_enforce_sword_clearance_range(b_iron, v_lm, sf, is_enemy, 0.0022)

		# Enemy Crucible wicked tapered forged talon/claw fingertip!
		if is_distal and is_enemy and lod >= U.LOD_WEB:
			var end_s := _sample_spine(spine, tangs, norms_out, rads_out, rads_side, 0.96)
			var ec: Vector3 = end_s[0]
			var etg: Vector3 = end_s[1]
			var eno: Vector3 = end_s[2]
			var ebs: Vector3 = end_s[3]
			var ero: float = float(end_s[4])
			var ers: float = float(end_s[5])
			var claw_dir := (etg * 0.92 + eno * (0.38 if not sf.is_empty() else -0.22)).normalized()
			var claw_len := (0.0135 if is_thumb else 0.0125) * sc
			var claw_base := ec + eno * (ero * 0.40) + etg * (0.003 * sc)
			var v_cl := (b_iron["v"] as PackedVector3Array).size()
			_append_pyramid_spur(
				b_iron, claw_base, claw_dir, ebs,
				ers * 0.50, ero * 0.42, claw_len, U.col_v(0.96, 0.92, 0.0, 1.0)
			)
			_remap_uv(b_iron, v_cl, 0.32, 0.60, 0.74)
			if not sf.is_empty():
				_enforce_sword_clearance_range(b_iron, v_cl, sf, is_enemy, 0.0022)

			if lod >= U.LOD_HIGH and not is_thumb:
				U.append_bevel_strip(
					b_trim,
					claw_base - etg * (0.004 * sc) + eno * (ero * 0.35),
					claw_base + claw_dir * (claw_len * 0.50) + eno * (ero * 0.14),
					0.0016 * sc, 0.0014 * sc, U.col_v(0.98, 0.90, 0.88, 1.0)
				)

	# Miniature brass side-pivot rivets at PIP & DIP joints
	if lod >= U.LOD_HIGH:
		var joint_ts: Array = [0.40, 0.70] if not is_thumb else [0.35, 0.65]
		var riv_p: Array[Vector3] = []
		var riv_n: Array[Vector3] = []
		for jt_v in joint_ts:
			var jt: float = float(jt_v)
			var js := _sample_spine(spine, tangs, norms_out, rads_out, rads_side, jt)
			var jp: Vector3 = js[0]
			var jno: Vector3 = js[2]
			var jbs: Vector3 = js[3]
			var jro: float = float(js[4])
			var jrs: float = float(js[5])
			for sgn in [-1.0, 1.0]:
				var s_f: float = float(sgn)
				var rn := (jbs * s_f * 0.92 + jno * 0.38).normalized()
				var rp := jp + jbs * (s_f * (jrs + 0.0022 * sc)) + jno * (jro * 0.24)
				riv_p.append(rp)
				riv_n.append(rn)
			if is_enemy and absf(jt - 0.40) < 0.05 and not is_thumb:
				var bp_a := jp - jbs * (jrs * 0.72) + jno * (jro * 0.78 + 0.0028 * sc)
				var bp_c := jp + jbs * (jrs * 0.72) + jno * (jro * 0.78 + 0.0028 * sc)
				U.append_bevel_strip(b_trim, bp_a, bp_c, 0.0017 * sc, 0.0017 * sc,
					U.col_v(0.98, 0.88, 0.88, 1.0))

		_append_micro_rivets(b_trim, riv_p, riv_n, 0.0019 * sc, 0.0016 * sc,
			U.col_v(0.98, 0.88, 0.78, 1.0))
