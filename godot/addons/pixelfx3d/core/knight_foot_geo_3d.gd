extends RefCounted

# ==============================================================================
# Pixelfx3D 100x Master Sculpted Sabatons, Sollerets & Articulated Ankle Joints
# ==============================================================================
# Dedicated geometry builder for both articulated foot/ankle complexes in
# canonical world rest-pose coordinates from knight_geo_utils_3d.gd
# (U.knight_pose(is_enemy)):
#   - append_greave_ankle_geo(buckets, pose, side, is_enemy, lod)
#       Built onto knee_l (bone 12) / knee_r (bone 15):
#         * Double-walled flared Gothic / Crucible greave ankle bell with front
#           dorsiflexion arch cutout, rear Achilles scallop cutout, dropped
#           malleolus ear tabs, rolled gilded/bronze border rim, & brass rivets.
#         * Recessed 2-bone soft-skinned 4-in-1 chainmail ankle stocking +
#           dark quilted leather ankle flex gusset sealing extreme +36/-28 deg
#           articulation with zero gaps or bright flat discs.
#   - append_foot_geo(buckets, pose, side, is_enemy, lod)
#       Built onto foot_l (bone 13, soft-skinned to knee_l=12) /
#       foot_r (bone 16, soft-skinned to knee_r=15):
#         * 3-lame anterior telescoping ankle-flex accordion plates + 2-lame
#           posterior Achilles guard plates with progressive 2-bone soft skinning.
#         * Anatomically asymmetric bilateral malleolus pivot hinge housings
#           (medial higher/anterior, lateral lower/posterior) 50/50 bisector
#           soft-skinned with chased bezels, turning pins & Crucible wing-tabs.
#         * Sculpted double-walled calcaneal heel counter cup with rolled lip,
#           reinforcement keel rib & side hinge strap lugs.
#         * Multi-layer welted anatomical leather sole (strictly flat at y=0.0
#           with carved medial arch cutaway waist, stacked riding heel block,
#           forged iron heel horseshoe/toe-iron rim & stitched leather welt).
#         * 7 anatomically asymmetric overlapping curved Gothic / Crucible
#           instep & metatarsal lames with ogee cusps / dorsal spine teeth,
#           flush curved gilt centerline crest, lateral brass sliding rivets,
#           and distinct Caster fluted solleret vs Enemy beaked talon toe cap.
#         * Complete functional stitched leather spur & instep harness (dorsal
#           instep strap, under-arch stirrup strap, lateral buckle, keeper loop,
#           chaped strap tongue) mated to a master-crafted 3D forged rowel spur
#           (pierced figure-8 yoke terminals, S-curved shank, forked clevis box,
#           transverse axle pin & faceted 8-point star / thorn rowel wheel).
#
# Strict Lookdev, Declip, Winding & Budget Guarantees:
#   - Preserves exact 17-bone skeleton, ankle pivot y=0.10, baked yaw
#     (+12 deg left / -26 deg right), and declip_3d ground footprint envelopes.
#   - Foot soles strictly y >= 0.000 (iron heel horseshoe y >= 0.0007, hobnails
#     y >= 0.0061, steel instep/toe lames y >= 0.008, rowel spurs y >= 0.042).
#   - 100% CW-outward winding on BOTH side=-1 and side=+1, 0 degen tris, 0 NaN.
#   - Dual-safe Desktop + WebGL2 UVs (leather cores stitch-free [0.10..0.30],
#     straps/welt saddle-stitched [0.0..0.385]; iron/trim auto-normalized).
# ==============================================================================

const U = preload("res://addons/pixelfx3d/core/knight_geo_utils_3d.gd")


# ==============================================================================
# Public API
# ==============================================================================

static func append_greave_ankle_geo(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	# Distal greave ankle bell + soft-skinned chainmail/leather ankle stocking.
	# Attached primarily to knee_l (12) / knee_r (15), soft-blended into foot_l (13) / foot_r (16).
	var fr := _foot_frame(pose, side, is_enemy)
	var foot_bone: int = U.BONE_FOOT_R if side > 0.0 else U.BONE_FOOT_L

	# 1. Recessed 2-bone soft-skinned chainmail ankle stocking + dark leather flex gusset
	_build_ankle_mail_and_gusset(buckets, fr, foot_bone, lod)

	# 2. Sculpted double-walled flared Gothic / Crucible greave ankle bell + gilt rim & rivets
	_build_greave_ankle_bell(buckets, fr, side, is_enemy, lod)


static func append_foot_geo(
	buckets: Dictionary,
	pose: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	# Complete articulated foot & ankle joint complex.
	# Attached primarily to foot_l (13) / foot_r (16), soft-blended into knee_l (12) / knee_r (15).
	var fr := _foot_frame(pose, side, is_enemy)
	var knee_bone: int = U.BONE_KNEE_R if side > 0.0 else U.BONE_KNEE_L

	# 1. Soft-skinned telescoping front ankle-flex lames & rear Achilles guard lames
	_build_ankle_flex_lames(buckets, fr, side, knee_bone, is_enemy, lod)

	# 2. 50/50 bisector soft-skinned bilateral anatomical malleolus pivot hinges
	_build_malleolus_hinges(buckets, fr, side, knee_bone, is_enemy, lod)

	# 3. Grounded multi-layer anatomical welted leather sole + stacked heel + iron sole rims
	_build_anatomical_sole(buckets, fr, side, is_enemy, lod)

	# 4. Sculpted double-walled calcaneal heel counter cup + rear keel & hinge lugs
	_build_heel_counter(buckets, fr, side, is_enemy, lod)

	# 5. Anatomically asymmetric overlapping Gothic / Crucible instep lames + flush crest & rivets
	_build_instep_lames(buckets, fr, side, is_enemy, lod)

	# 6. Sculpted fluted Gothic solleret / Crucible armored talon toe cap
	_build_solleret_toe_cap(buckets, fr, side, is_enemy, lod)

	# 7. Complete stitched leather spur harness + master-crafted forked-clevis rowel spur
	_build_spur_and_harness(buckets, fr, side, is_enemy, lod)


# ==============================================================================
# Single Source of Truth: Foot/Ankle Frame & Anatomical Parametric Contour
# ==============================================================================

static func _foot_frame(pose: Dictionary, side: float, is_enemy: bool) -> Dictionary:
	var s_sign := -1.0 if side < 0.0 else 1.0
	var sc: float = maxf(0.25, float(pose["bulk"]))
	var knee_p: Vector3 = pose["knee_r"] if s_sign > 0.0 else pose["knee_l"]
	var ankle_p: Vector3 = pose["ankle_r"] if s_sign > 0.0 else pose["ankle_l"]
	# Preserves exact baked boot yaw locked with act_3d.gd _legs() roll compensation!
	var yaw_rad := deg_to_rad(-26.0) if s_sign > 0.0 else deg_to_rad(12.0)
	var basis := Basis(Vector3.UP, yaw_rad)
	var bx := basis.x
	var by := Vector3.UP
	var bz := basis.z
	var b_out := bz * s_sign   # Always lateral (outer flank)
	var b_in := -bz * s_sign   # Always medial (inner arch flank)
	var shin_d := knee_p - ankle_p
	var shin_up := shin_d.normalized() if shin_d.length_squared() > 1e-8 else Vector3.UP
	var heel_base := Vector3(ankle_p.x, 0.0, ankle_p.z) - bx * (0.062 * sc)
	var foot_len := (0.324 if is_enemy else 0.312) * sc
	return {
		"sc": sc,
		"side": s_sign,
		"is_enemy": is_enemy,
		"knee_p": knee_p,
		"ankle_p": ankle_p,
		"shin_up": shin_up,
		"yaw_rad": yaw_rad,
		"bx": bx,
		"by": by,
		"bz": bz,
		"b_out": b_out,
		"b_in": b_in,
		"heel_base": heel_base,
		"foot_len": foot_len,
	}


static func _foot_section(dx_s: float, sc: float, is_enemy: bool) -> Array:
	# Evaluates continuous anatomical foot cross-section at canonical unscaled dx_s (m from heel_base):
	# Returns [w_in, w_out, arch_y, hallux_in, arch_waist_lift].
	# Horizontal widths/lengths scale by `sc`, while vertical arch height scales conservatively
	# (`lerpf(1.0, sc, 0.16)`) so Enemy (sc=1.08) respects the fixed ankle_p.y = 0.100 pivot cleanly!
	var max_len := 0.324 if is_enemy else 0.312
	var u := clampf(dx_s / max_len, 0.0, 1.0)
	var w_out_198 := lerpf(0.060, 0.063, sin(PI * 0.72))

	# Piecewise C0-continuous anatomical width curve (meters at sc=1)
	var w_in := 0.052
	var w_out := 0.056
	if dx_s < 0.062:
		var t := clampf(dx_s / 0.062, 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		w_in = lerpf(0.043, 0.055, s)
		w_out = lerpf(0.046, 0.059, s)
	elif dx_s < 0.115:
		var t := (dx_s - 0.062) / (0.115 - 0.062)
		var pinch := sin(t * PI)
		w_in = lerpf(0.055, 0.049, t) - 0.005 * pinch
		w_out = lerpf(0.059, 0.060, t)
	elif dx_s < 0.198:
		var t := (dx_s - 0.115) / (0.198 - 0.115)
		var s := t * t * (3.0 - 2.0 * t)
		w_in = lerpf(0.049, 0.057, s)
		w_out = lerpf(0.060, 0.063, sin(t * PI * 0.72))
	elif dx_s < 0.246:
		var t := (dx_s - 0.198) / (0.246 - 0.198)
		var s := t * t * (3.0 - 2.0 * t)
		w_in = lerpf(0.057, 0.044, s)
		w_out = lerpf(w_out_198, 0.042, s)
	else:
		var t := clampf((dx_s - 0.246) / maxf(0.01, max_len - 0.246), 0.0, 1.0)
		var fall := pow(1.0 - t, 0.88)
		w_in = 0.044 * fall
		w_out = 0.042 * fall

	# Anatomical dorsal arch crown height (stays cleanly below ankle_p.y = 0.100 under greave bell!)
	var arch_y := 0.094
	if dx_s < 0.070:
		var t := clampf(dx_s / 0.070, 0.0, 1.0)
		arch_y = lerpf(0.084, 0.099, t * t * (3.0 - 2.0 * t))
	elif dx_s < 0.246:
		var t := (dx_s - 0.070) / (0.246 - 0.070)
		arch_y = lerpf(0.099, 0.043, pow(t, 0.84))
	else:
		var t := clampf((dx_s - 0.246) / maxf(0.01, max_len - 0.246), 0.0, 1.0)
		arch_y = lerpf(0.043, 0.015, pow(t, 0.92))

	# Subtle anatomical hallux medial curve toward the toe tip (+b_in)
	var hallux_in := smoothstep(0.17, 0.96, u) * 0.0052 * sc

	# Riding-boot arch waist cutaway strictly between heel breast (0.076) and metatarsal ball (0.168)
	var waist_bell := smoothstep(0.072, 0.105, dx_s) * smoothstep(0.172, 0.132, dx_s)
	var arch_waist_lift := waist_bell * 0.0072

	var y_sc := lerpf(1.0, sc, 0.16)
	return [w_in * sc, w_out * sc, arch_y * y_sc, hallux_in, arch_waist_lift]


static func _instep_surface_pt(
	fr: Dictionary,
	dx_s: float,
	s_bz: float,
	extra_out: float = 0.0,
	base_y_in: float = 0.011,
	keel_boost: float = 0.0042
) -> Vector3:
	# Evaluates a C1-smooth point on the anatomically asymmetric Gothic sabaton instep arch
	# at longitudinal coordinate `dx_s` (unscaled m from heel_base) and normalized lateral
	# coordinate `s_bz in [-1.0 .. +1.0]` (+1 = +bz edge, 0 = dorsal ridge, -1 = -bz edge).
	# All lateral/medial asymmetries vanish smoothly at s_bz == 0 -> 0mm ridge jump & 0deg tilt!
	var sc: float = fr["sc"]
	var side: float = fr["side"]
	var is_enemy: bool = fr["is_enemy"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]
	var b_in: Vector3 = fr["b_in"]
	var heel_base: Vector3 = fr["heel_base"]

	var sec := _foot_section(dx_s, sc, is_enemy)
	var w_in: float = float(sec[0])
	var w_out: float = float(sec[1])
	var yt: float = float(sec[2])
	var hallux_in: float = float(sec[3])
	var waist_lift: float = float(sec[4])

	var signed_lat := s_bz * side
	var lat_blend := smoothstep(-0.35, 0.35, signed_lat) # 0=medial, 0.5=ridge, 1=lateral
	var hw := lerpf(w_in, w_out, smoothstep(-0.25, 0.25, signed_lat))
	var a_abs := absf(s_bz) # 0 at dorsal crest, 1 at sole welt border

	# Smooth C1 anatomical arch: medial side rises steeper/higher, lateral slopes gently,
	# both converge identically with zero slope jump across the dorsal ridge (sin_t == 0)!
	var theta := a_abs * (PI * 0.5)
	var sin_t := sin(theta)
	var cos_t := cos(theta)
	var side_asym := (lat_blend - 0.5) * 2.0 * sin_t # -1 medial, 0 (flat deriv) at ridge, +1 lateral
	var fullness := 0.96 - 0.02 * side_asym
	var arch_exp := 0.74 + 0.04 * side_asym
	var lat_r := pow(maxf(0.0, sin_t), 0.84) * (hw + extra_out)
	var base_y := base_y_in + waist_lift * 0.65 * (1.0 - lat_blend) * pow(maxf(0.0, sin_t), 1.25)
	var h := maxf(0.006, yt - base_y)
	var arch_curve := pow(maxf(0.0, cos_t), arch_exp) * fullness
	var keel := pow(maxf(0.0, 1.0 - a_abs * 1.65), 2.2) * keel_boost * sc
	var y_val := base_y + h * arch_curve + keel + cos_t * extra_out

	var z_sign := 1.0 if s_bz >= 0.0 else -1.0
	return (
		heel_base
		+ bx * (dx_s * sc)
		+ b_in * hallux_in
		+ bz * (z_sign * lat_r)
		+ by * y_val
	)


static func _instep_surface_normal(
	fr: Dictionary,
	dx_s: float,
	s_bz: float,
	extra_out: float = 0.0,
	base_y_in: float = 0.011,
	keel_boost: float = 0.0042
) -> Vector3:
	var p_m := _instep_surface_pt(fr, dx_s - 0.005, s_bz, extra_out, base_y_in, keel_boost)
	var p_p := _instep_surface_pt(fr, dx_s + 0.005, s_bz, extra_out, base_y_in, keel_boost)
	var c_m := _instep_surface_pt(fr, dx_s, clampf(s_bz + 0.06, -1.0, 1.0), extra_out, base_y_in, keel_boost)
	var c_p := _instep_surface_pt(fr, dx_s, clampf(s_bz - 0.06, -1.0, 1.0), extra_out, base_y_in, keel_boost)
	var n := (p_p - p_m).cross(c_p - c_m)
	return n.normalized() if n.length_squared() > 1e-10 else Vector3.UP


# ==============================================================================
# Shared Helpers: UV Remap, Compact Web Shells, Micro-Rivets & Spur Pyramids
# ==============================================================================

static func _remap_uv(b: Dictionary, v_start: int, u_scale: float, v_min: float, v_max: float) -> void:
	var uvs: PackedVector2Array = b["uv"]
	var n := uvs.size()
	for i in range(v_start, n):
		var uv := uvs[i]
		uvs[i] = Vector2(uv.x * u_scale, lerpf(v_min, v_max, clampf(uv.y, 0.0, 1.0)))
	b["uv"] = uvs


static func _append_outer_beveled_shell(
	b: Dictionary,
	grid: Array,
	thickness: float,
	bevel: float,
	outer_col: Color,
	rim_col: Color,
	roll_lip: float = 0.0
) -> void:
	# Compact LOD_WEB curved plate seated over a solid core: smooth outer face +
	# 4 beveled perimeter thickness skirts (CW-outward, 35% fewer tris than full double-wall).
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
		var lip_off := roll_lip if r == 0 else (roll_lip * 0.25 if r == 1 else 0.0)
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
			orow[c] = p + nn * (half_t + lip_off) + bev_in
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
	var base_c := U.col_v(0.50, 0.20, col_crown.b * 0.45, 1.0)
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


static func _append_spine_tooth(
	b: Dictionary,
	base_p: Vector3,
	out_dir: Vector3,
	fwd_dir: Vector3,
	half_l: float,
	half_w: float,
	height: float,
	col_tip: Color
) -> void:
	if out_dir.length_squared() < 1e-10:
		return
	var y_n := out_dir.normalized()
	var x_raw := fwd_dir - y_n * y_n.dot(fwd_dir)
	var x_n := x_raw.normalized() if x_raw.length_squared() > 1e-10 else (U.ortho_frame_from_up(y_n)[0] as Vector3)
	var z_raw := x_n.cross(y_n)
	var z_n := z_raw.normalized() if z_raw.length_squared() > 1e-10 else (U.ortho_frame_from_up(y_n)[2] as Vector3)
	var r0 := base_p + x_n * half_l
	var r1 := base_p + z_n * half_w
	var r2 := base_p - x_n * half_l
	var r3 := base_p - z_n * half_w
	var apex := base_p + y_n * height - x_n * (half_l * 0.22)
	var base_c := U.col_v(0.58, 0.30, col_tip.b * 0.5, 1.0)
	U.push_flat_tri(b, apex, r0, r1, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)
	U.push_flat_tri(b, apex, r1, r2, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)
	U.push_flat_tri(b, apex, r2, r3, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)
	U.push_flat_tri(b, apex, r3, r0, Vector2(0.5, 0.68), Vector2(0.3, 0.62), Vector2(0.7, 0.62), col_tip, base_c, base_c)


# ==============================================================================
# A. GREAVE-SIDE ANKLE BELL & SOFT-SKINNED MAIL/LEATHER STOCKING (knee bone)
# ==============================================================================

static func _build_ankle_mail_and_gusset(
	buckets: Dictionary,
	fr: Dictionary,
	foot_bone: int,
	lod: int
) -> void:
	var b_mail: Dictionary = buckets["mail"]
	var b_leath: Dictionary = buckets["leather"]
	var sc: float = fr["sc"]
	var ankle_p: Vector3 = fr["ankle_p"]
	var shin_up: Vector3 = fr["shin_up"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]

	# 1. Continuous 2-bone soft-skinned 4-in-1 chainmail ankle stocking
	#    Aligned cleanly along shin_up through ankle_p so zero inner-fold winding pinch occurs
	#    even on the forward-angled right shin, while strictly recessed inside greave/bell walls!
	var m_sides := U.lod_seg(14, 10, lod, 8)
	var p_top := ankle_p + shin_up * (0.064 * sc)
	var p_bot := ankle_p - shin_up * (0.036 * sc)
	U.append_soft_joint_sleeve(
		b_mail,
		p_top, p_bot,
		0.044 * sc, 0.042 * sc,
		0.048 * sc, 0.045 * sc,
		0.047 * sc, 0.044 * sc,
		m_sides, foot_bone, 0.96, 0.06,
		U.col_v(0.28, 0.02, 0.0, 1.0), U.col_v(0.52, 0.05, 0.0, 1.0),
		null
	)

	# 2. Recessed dark quilted leather ankle-crook bellows ball (50/50 knee/foot soft-skinned)
	#    Closes the deep interior behind the telescoping ankle lames during extreme flexion!
	if lod >= U.LOD_WEB:
		var v_lg := (b_leath["v"] as PackedVector3Array).size()
		var lg_sides := 12 if lod >= U.LOD_HIGH else 8
		var lg_ys: Array[float] = [-0.030 * sc, -0.012 * sc, 0.006 * sc, 0.024 * sc]
		var lg_rxs: Array[float] = [0.048 * sc, 0.052 * sc, 0.051 * sc, 0.046 * sc]
		var lg_rzs: Array[float] = [0.044 * sc, 0.048 * sc, 0.047 * sc, 0.043 * sc]
		var lg_rings: Array = []
		var lg_cols: Array = []
		for k in lg_ys.size():
			var c_pt := ankle_p + by * lg_ys[k] + bx * (0.006 * sc * (1.0 - float(k) * 0.30))
			lg_rings.append(U.ellipse_ring(c_pt, bx, bz, lg_rxs[k], lg_rzs[k], lg_sides))
			lg_cols.append(U.col_v(0.30 if (k == 0 or k == 3) else 0.44, 0.08, 0.0, 1.0))
		U.append_loft(b_leath, lg_rings, [0.0, 0.34, 0.68, 1.0], true, false, false,
			null, null, U.col_v(0.36, 0.06, 0.0, 1.0), lg_cols)
		_remap_uv(b_leath, v_lg, 0.85, 0.12, 0.28)
		U.set_soft_skin_range(b_leath, v_lg, (b_leath["v"] as PackedVector3Array).size(), foot_bone, 0.50)


static func _build_greave_ankle_bell(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	# Sculpted seamless 360-deg double-walled Gothic / Crucible flared lower greave ankle bell.
	# Seamless overlap onto lower greave shaft (y=0.144) flaring down over the ankle
	# with front dorsiflexion arch, rear Achilles scallop & dropped malleolus ear tabs!
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var sc: float = fr["sc"]
	var ankle_p: Vector3 = fr["ankle_p"]
	var shin_up: Vector3 = fr["shin_up"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]

	var sides := 18 if lod >= U.LOD_HIGH else (12 if lod == U.LOD_WEB else 8)
	var thick := (0.0046 if is_enemy else 0.0040) * sc

	# Station helper: [vr, r_wall_off, y_extra, ao, wear, fil]
	# Loops seamlessly around inner top -> inner bottom -> rolled bottom lip -> outer bottom -> outer beveled collar top -> tucked inside greave!
	# The crisp +2.8mm beveled upper collar shoulder eliminates any flute-crossing zig-zag against the greave shaft!
	var stations: Array = (
		[
			[0.98, -thick, 0.000, 0.30, 0.00, 0.0],                                # inner upper wall
			[0.06, -thick * 0.92, 0.001, 0.34, 0.05, 0.0],                         # inner lower wall
			[0.00, 0.0, -0.0022 * sc, 0.90, 0.84, 0.0 if is_enemy else 0.14],      # rolled bottom bell lip
			[0.04, thick * 0.55, 0.000, 0.96, 0.78, 0.0 if is_enemy else 0.12],    # outer lower flare
			[0.44, thick * 0.36, 0.000, 0.92, 0.32, 0.0],                          # outer mid bell
			[0.86, thick * 0.58, 0.000, 0.94, 0.42, 0.0],                          # outer upper collar body
			[0.96, thick * 0.68, 0.001 * sc, 0.98, 0.84, 0.0 if is_enemy else 0.14], # beveled upper collar rim
			[1.00, -0.0018 * sc, 0.003 * sc, 0.42, 0.10, 0.0],                     # tucked cleanly inside greave shaft (0 zig-zag!)
		]
		if lod >= U.LOD_HIGH else (
		[
			[0.72, -thick * 0.95, 0.000, 0.32, 0.00, 0.0],                           # inner bell lining (no cull_back hole on WebGL2!)
			[0.06, -thick * 0.90, 0.001, 0.36, 0.05, 0.0],                           # inner lower wall
			[0.00, 0.0, -0.0020 * sc, 0.92, 0.80, 0.0 if is_enemy else 0.12],        # rolled bottom bell lip
			[0.05, thick * 0.52, 0.000, 0.95, 0.76, 0.0 if is_enemy else 0.12],      # outer lower flare
			[0.52, thick * 0.36, 0.000, 0.91, 0.30, 0.0],                            # outer mid bell
			[0.95, thick * 0.62, 0.001 * sc, 0.96, 0.78, 0.0 if is_enemy else 0.12],
			[1.00, -0.0018 * sc, 0.003 * sc, 0.44, 0.10, 0.0],
		]
		if lod == U.LOD_WEB else
		[
			[0.00, thick * 0.48, -0.0015 * sc, 0.94, 0.78, 0.0 if is_enemy else 0.12],
			[0.48, thick * 0.36, 0.000, 0.91, 0.30, 0.0],
			[0.95, thick * 0.62, 0.001 * sc, 0.96, 0.78, 0.0 if is_enemy else 0.12],
			[1.00, -0.0018 * sc, 0.003 * sc, 0.44, 0.10, 0.0],
		]
		)
	)

	# Seamless shin-to-ankle orientation blend: bottom bell lip lies in horizontal foot frame (bx, by, bz)
	# while upper waist aligns 100% with shin_up so ZERO rear/front step gap occurs against the tilted greave!
	var s_ax_x_raw := bx - shin_up * shin_up.dot(bx)
	var s_ax_x: Vector3 = s_ax_x_raw.normalized() if s_ax_x_raw.length_squared() > 1e-8 else (U.ortho_frame_from_up(shin_up, bz)[0] as Vector3)
	var s_ax_z_raw := s_ax_x.cross(shin_up)
	var s_ax_z: Vector3 = s_ax_z_raw.normalized() if s_ax_z_raw.length_squared() > 1e-8 else bz
	if s_ax_z.dot(bz) < 0.0:
		s_ax_z = -s_ax_z
		var s_x2 := shin_up.cross(s_ax_z)
		s_ax_x = s_x2.normalized() if s_x2.length_squared() > 1e-8 else s_ax_x

	var bell_rings: Array = []
	var bell_uvs: Array[float] = []
	var bell_pvc: Array = []
	var rim_pts: Array[Vector3] = []
	var riv_p: Array[Vector3] = []
	var riv_n: Array[Vector3] = []
	var lip_si := 2 if lod >= U.LOD_WEB else 0

	for si in stations.size():
		var st: Array = stations[si]
		var vr: float = float(st[0])
		var r_off: float = float(st[1])
		var y_ex: float = float(st[2])
		var ao_s: float = float(st[3])
		var wr_s: float = float(st[4])
		var fl_s: float = float(st[5])

		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(sides)
		rcol.resize(sides)
		var flare := pow(1.0 - vr, 1.35)
		var rx := lerpf(0.0665, 0.0615, vr) * sc + r_off
		var rz := lerpf(0.0620, 0.0568, vr) * sc + r_off

		# Smoothly blend ring plane from horizontal foot frame (vr=0) to tilted greave plane (vr=1)
		var tilt_w := vr * vr * (3.0 - 2.0 * vr)
		var ax_x_raw := bx.lerp(s_ax_x, tilt_w)
		var ax_y_raw := by.lerp(shin_up, tilt_w)
		var ax_x := ax_x_raw.normalized() if ax_x_raw.length_squared() > 1e-8 else bx
		var ax_y := ax_y_raw.normalized() if ax_y_raw.length_squared() > 1e-8 else by
		var ax_z_raw := ax_x.cross(ax_y)
		var ax_z := ax_z_raw.normalized() if ax_z_raw.length_squared() > 1e-8 else bz
		ax_x = ax_y.cross(ax_z).normalized()
		var top_center := ankle_p + shin_up * (0.062 * sc)

		for i in sides:
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var back := maxf(0.0, -ca)
			var flank := absf(sa)

			var y_bot := (
				-0.008 * pow(flank, 1.4)
				+ 0.015 * pow(front, 1.6)
				+ 0.004 * pow(back, 1.8)
				+ (0.005 * maxf(0.0, -sa * side))
			) * sc
			var c_bot := ankle_p + by * y_bot
			var c_pt := c_bot.lerp(top_center, vr) + ax_y * y_ex

			var keel := pow(front, 3.0) * (0.009 if is_enemy else 0.007) * sc * (0.35 + 0.65 * vr)
			var ear_flare := pow(flank, 2.2) * 0.0038 * sc * flare
			var flute := cos(ang * 6.0) * 0.0014 * sc * (0.25 + 0.75 * vr)

			var pt := c_pt + ax_x * (ca * (rx + flute) + keel) + ax_z * (sa * (rz + flute + ear_flare))
			ring[i] = pt
			var w_i := clampf(wr_s + pow(front, 2.6) * 0.36, 0.0, 1.0)
			rcol[i] = U.col_v(ao_s, w_i, fl_s, 1.0)

			if si == lip_si:
				var rad_raw := ax_x * ca + ax_z * sa
				var rad_out := rad_raw.normalized() if rad_raw.length_squared() > 1e-8 else ax_x
				rim_pts.append(pt + rad_out * (thick * 0.55 + 0.0010 * sc))
				# Skip rivets directly beneath lateral/medial malleolus rondels (|sa| > 0.85) to prevent burial!
				if lod >= U.LOD_HIGH and (i % 3 == 0) and absf(sa) <= 0.85:
					riv_p.append(pt + ax_y * (0.013 * sc) + rad_out * (thick * 0.58 + 0.0018 * sc))
					riv_n.append(rad_out)

		bell_rings.append(ring)
		bell_uvs.append(float(si) / float(stations.size() - 1))
		bell_pvc.append(rcol)

	U.append_loft(b_iron, bell_rings, bell_uvs, true, false, false, null, null, U.COL_DEFAULT, [], bell_pvc)

	# Closed seamless gilded / Crucible bronze lower ankle bell border molding
	if lod >= U.LOD_WEB and not rim_pts.is_empty():
		rim_pts.append(rim_pts[0])
		var rim_r := (0.0036 if is_enemy else 0.0032) * sc
		U.append_filigree_arch(
			b_trim, rim_pts, rim_r, rim_r * 0.86, 5 if lod >= U.LOD_HIGH else 4,
			U.col_v(0.98, 0.88, 0.92, 1.0), false
		)
		if lod >= U.LOD_HIGH and not riv_p.is_empty():
			_append_micro_rivets(b_trim, riv_p, riv_n, 0.0026 * sc, 0.0020 * sc,
				U.col_v(0.98, 0.88, 0.78, 1.0))


# ==============================================================================
# 1. SOFT-SKINNED TELESCOPING ANKLE-FLEX LAMES (FRONT INSTEP & REAR ACHILLES)
# ==============================================================================

static func _build_ankle_flex_lames(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	knee_bone: int,
	is_enemy: bool,
	lod: int
) -> void:
	# Progressive 2-bone soft-skinned telescoping lames bridging greave ankle bell
	# to instep lames (front) and heel counter (rear) with concentric radial stepping!
	if lod <= U.LOD_GHOST:
		return

	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var sc: float = fr["sc"]
	var ankle_p: Vector3 = fr["ankle_p"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]

	# 1a. Front Anterior Ankle-Flex Accordion Lames (3 HIGH / 2 WEB)
	#     Vertical offsets anchored to ankle_p.y so Caster (sc=1.0) and Enemy (sc=1.08) stay 1:1 with the bell!
	var front_specs: Array = (
		[
			# [dy_top, dy_bot, fwd_top, fwd_bot, rad_extra, w_foot]
			[ 0.020,  0.005, 0.052, 0.058, 0.0000, 0.34],
			[ 0.009, -0.006, 0.056, 0.064, 0.0018, 0.62],
			[-0.002, -0.017, 0.062, 0.071, 0.0034, 0.86],
		]
		if lod >= U.LOD_HIGH else
		[
			[ 0.018, -0.003, 0.053, 0.062, 0.0008, 0.42],
			[ 0.001, -0.017, 0.060, 0.070, 0.0028, 0.80],
		]
	)
	var f_cols := 9 if lod >= U.LOD_HIGH else 5
	var f_rows := 3 if lod >= U.LOD_HIGH else 2

	for li in front_specs.size():
		var sp: Array = front_specs[li]
		var y_top: float = ankle_p.y + float(sp[0]) * sc
		var y_bot: float = ankle_p.y + float(sp[1]) * sc
		var f_top: float = float(sp[2]) * sc
		var f_bot: float = float(sp[3]) * sc
		var r_ex: float = float(sp[4]) * sc
		var w_foot: float = float(sp[5])

		# Build grid with r=0 bottom -> r=last top (+by), c sweeping -78deg -> +78deg (+ang)
		# so (d_r).cross(d_c) is 100% outward!
		var grid: Array = []
		for r in f_rows:
			var vr := float(r) / float(f_rows - 1)
			var row := PackedVector3Array()
			row.resize(f_cols)
			var y_r := lerpf(y_bot, y_top, vr)
			var f_r := lerpf(f_bot, f_top, vr)
			var lat_r := lerpf(0.0565, 0.0535, vr) * sc + r_ex
			for c in f_cols:
				var uc := float(c) / float(f_cols - 1)
				var ang := lerpf(deg_to_rad(-78.0), deg_to_rad(78.0), uc)
				var ca := cos(ang)
				var sa := sin(ang)
				var center_f := pow(maxf(0.0, ca), 2.4)
				# Gothic ogee cusp dipping gracefully down at front center on bottom edge
				var cusp_y := -center_f * (0.0048 if not is_enemy else 0.0036) * sc * (1.0 - vr)
				var keel_x := center_f * (0.0052 if is_enemy else 0.0040) * sc
				# Subtle vertical dip on flanks so lame ends tuck cleanly behind malleolus hinges
				var flank_y := -pow(absf(sa), 2.0) * 0.006 * sc
				row[c] = (
					Vector3(ankle_p.x, 0.0, ankle_p.z)
					+ bx * (ca * f_r + keel_x)
					+ bz * (sa * lat_r)
					+ by * (y_r + cusp_y + flank_y)
				)
			grid.append(row)

		var v_i0 := (b_iron["v"] as PackedVector3Array).size()
		var ao_l := lerpf(0.84, 0.94, float(li) / float(maxi(1, front_specs.size() - 1)))
		var rim_c := U.col_v(0.96, 0.84, 0.0 if is_enemy else 0.14, 1.0)
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_iron, grid, 0.0034 * sc, 0.0009 * sc, 0.0012 * sc,
				U.col_v(ao_l, 0.30, 0.0, 1.0), rim_c, U.col_v(0.36, 0.0, 0.0, 1.0), false
			)
		else:
			_append_outer_beveled_shell(
				b_iron, grid, 0.0034 * sc, 0.0008 * sc,
				U.col_v(ao_l, 0.30, 0.0, 1.0), rim_c, 0.0010 * sc
			)
		U.set_soft_skin_range(b_iron, v_i0, (b_iron["v"] as PackedVector3Array).size(), knee_bone, w_foot)

		# Lateral sliding rivets + Enemy dorsal ridge tooth on ankle accordion lames (HIGH)
		if lod >= U.LOD_HIGH:
			var v_t0 := (b_trim["v"] as PackedVector3Array).size()
			var mid_r: PackedVector3Array = grid[1]
			var pa := mid_r[1]
			var pb := mid_r[f_cols - 2]
			var na := (bx * 0.35 - bz * 0.93).normalized()
			var nb := (bx * 0.35 + bz * 0.93).normalized()
			_append_micro_rivets(b_trim, [pa + na * (0.0020 * sc), pb + nb * (0.0020 * sc)],
				[na, nb], 0.0024 * sc, 0.0020 * sc, U.col_v(0.98, 0.88, 0.78, 1.0))
			if is_enemy:
				var pc := mid_r[f_cols / 2]
				_append_spine_tooth(b_trim, pc + bx * (0.0022 * sc), (bx * 0.86 + by * 0.50).normalized(),
					by, 0.0046 * sc, 0.0038 * sc, 0.0056 * sc, U.col_v(0.98, 0.90, 0.86, 1.0))
			U.set_soft_skin_range(b_trim, v_t0, (b_trim["v"] as PackedVector3Array).size(), knee_bone, w_foot)

	# 1b. Rear Articulated Achilles Tendon Guard Lames (2 HIGH / 1 WEB)
	#     Anchored to ankle_p.y and tucked concentrically INSIDE the flared ankle bell -> ZERO poke-through!
	var rear_specs: Array = (
		[
			[ 0.006, -0.008, 0.0505, 0.0535, 0.42],
			[-0.004, -0.020, 0.0530, 0.0568, 0.78],
		]
		if lod >= U.LOD_HIGH else
		[[ 0.004, -0.018, 0.0515, 0.0560, 0.58]]
	)
	var r_cols := 7 if lod >= U.LOD_HIGH else 5
	for li in rear_specs.size():
		var rsp: Array = rear_specs[li]
		var y_top: float = ankle_p.y + float(rsp[0]) * sc
		var y_bot: float = ankle_p.y + float(rsp[1]) * sc
		var b_top: float = float(rsp[2]) * sc
		var b_bot: float = float(rsp[3]) * sc
		var w_foot: float = float(rsp[4])
		var rgrid: Array = []
		for r in 2:
			var vr := float(r)
			var row := PackedVector3Array()
			row.resize(r_cols)
			var y_r := lerpf(y_bot, y_top, vr)
			var rad_b := lerpf(b_bot, b_top, vr)
			var rad_l := lerpf(0.0535, 0.0505, vr) * sc
			for c in r_cols:
				var uc := float(c) / float(r_cols - 1)
				# Sweep back arc 118 deg -> 242 deg (+ang so d_r(+by) x d_c(+ang) == radial outward!)
				var ang := lerpf(deg_to_rad(118.0), deg_to_rad(242.0), uc)
				var ca := cos(ang)
				var sa := sin(ang)
				var back_f := pow(maxf(0.0, -ca), 2.4)
				var ach_ridge := back_f * 0.0028 * sc
				row[c] = (
					Vector3(ankle_p.x, 0.0, ankle_p.z)
					+ bx * (ca * rad_b - ach_ridge)
					+ bz * (sa * rad_l)
					+ by * (y_r + back_f * 0.0025 * sc * vr)
				)
			rgrid.append(row)

		var v_ri := (b_iron["v"] as PackedVector3Array).size()
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_iron, rgrid, 0.0034 * sc, 0.0009 * sc, 0.0010 * sc,
				U.col_v(0.86, 0.28, 0.0, 1.0),
				U.col_v(0.94, 0.80, 0.0 if is_enemy else 0.12, 1.0),
				U.col_v(0.34, 0.0, 0.0, 1.0), false
			)
		else:
			_append_outer_beveled_shell(
				b_iron, rgrid, 0.0034 * sc, 0.0008 * sc,
				U.col_v(0.86, 0.28, 0.0, 1.0),
				U.col_v(0.94, 0.80, 0.0 if is_enemy else 0.12, 1.0)
			)
		U.set_soft_skin_range(b_iron, v_ri, (b_iron["v"] as PackedVector3Array).size(), knee_bone, w_foot)


# ==============================================================================
# 2. BILATERAL ANATOMICAL MALLEOLUS PIVOT HINGES (50/50 Soft-Skinned!)
# ==============================================================================

static func _build_malleolus_hinges(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	knee_bone: int,
	is_enemy: bool,
	lod: int
) -> void:
	# Replaces the crude faceted "wart" with museum-grade forged ankle hinges:
	#   - Anatomically asymmetric placement (medial higher/anterior, lateral lower/posterior)
	#   - Curved beveled scalloped steel malleolus guard shield
	#   - Chased circular gilded/bronze bezel collar + proud central turning-pin axle rivet
	#   - Crucible Enemy lateral sculpted bronze wing-tab guard
	#   - 100% 50/50 bisector soft-skinned between foot & knee bones!
	if lod <= U.LOD_GHOST:
		return

	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var sc: float = fr["sc"]
	var ankle_p: Vector3 = fr["ankle_p"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]

	var v_i0 := (b_iron["v"] as PackedVector3Array).size()
	var v_t0 := (b_trim["v"] as PackedVector3Array).size()

	# m_s = +1 -> lateral (+b_out), m_s = -1 -> medial (+b_in)
	for m_s_v in [-1.0, 1.0]:
		var is_lat: bool = float(m_s_v) > 0.0
		var out_ax: Vector3 = (fr["b_out"] if is_lat else fr["b_in"])
		var m_r := (0.0628 if is_lat else 0.0598) * sc
		var m_x := (-0.005 if is_lat else 0.006) * sc
		var m_y := (-0.002 if is_lat else 0.007) * sc
		var m_pos := ankle_p + out_ax * m_r + bx * m_x + by * m_y

		# 2a. Sculpted Circular / Scalloped Forged Steel Malleolus Rondel Guard hugging the ankle flank
		#     (Replaces boxy square patch with an authentic multi-tiered circular Gothic ankle rondel!)
		var ron_r := (0.0235 if is_lat else 0.0210) * sc
		if lod >= U.LOD_HIGH:
			U.append_medallion(
				b_iron, m_pos + out_ax * (0.0020 * sc), out_ax, by,
				ron_r, ron_r * 1.05, 0.0068 * sc,
				U.col_v(0.92, 0.58, 0.0 if is_enemy else 0.14, 1.0), 14
			)

		# 2b. Chased gilded / Crucible bronze circular hinge bezel + proud central turning-pin axle
		var bez_sides := 12 if lod >= U.LOD_HIGH else 8
		var bez_r := (0.0150 if is_lat else 0.0132) * sc
		var bez_off := (0.0074 if lod >= U.LOD_HIGH else 0.0040) * sc
		U.append_medallion(
			b_trim, m_pos + out_ax * bez_off, out_ax, by,
			bez_r, bez_r * 1.04, 0.0048 * sc,
			U.col_v(0.98, 0.88, 0.92, 1.0), bez_sides
		)
		if lod >= U.LOD_HIGH:
			# Crisp central turning-pin axle cap
			U.append_basis_cylinder(
				b_iron, m_pos + out_ax * (bez_off + 0.0026 * sc),
				m_pos + out_ax * (bez_off + 0.0062 * sc),
				out_ax, bx, by, 0.0042 * sc, 0.0035 * sc, 6,
				U.col_v(0.96, 0.88, 0.25, 1.0), false
			)
			# Crucible Enemy lateral sculpted bronze ankle wing-fin sweeping slightly aft
			if is_enemy and is_lat:
				var w_pts: Array[Vector3] = [
					m_pos + out_ax * (0.005 * sc) + bx * (0.004 * sc),
					m_pos + out_ax * (0.011 * sc) - bx * (0.015 * sc) + by * (0.005 * sc),
					m_pos + out_ax * (0.014 * sc) - bx * (0.030 * sc) + by * (0.014 * sc),
				]
				U.append_filigree_arch(
					b_trim, w_pts, 0.0050 * sc, 0.0040 * sc, 4,
					U.col_v(0.98, 0.90, 0.94, 1.0), true
				)

	U.set_soft_skin_range(b_iron, v_i0, (b_iron["v"] as PackedVector3Array).size(), knee_bone, 0.50)
	U.set_soft_skin_range(b_trim, v_t0, (b_trim["v"] as PackedVector3Array).size(), knee_bone, 0.50)


# ==============================================================================
# 3. GROUNDED MULTI-LAYER ANATOMICAL WELTED LEATHER SOLE & IRON HEEL-PLATE
# ==============================================================================

static func _build_anatomical_sole(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	# Strictly flat grounded at y == 0.000!
	# Features:
	#   - Anatomically asymmetric footprint (carved medial arch cutaway, fuller lateral border)
	#   - Separate stacked riding heel block (y = 0.000 .. 0.019) with crisp breast step
	#   - Stitched beveled leather welt rim (UV.y in [0.0..0.385])
	#   - Forged iron heel horseshoe guard & forefoot toe-iron bevel (y >= 0.001)
	var b_iron: Dictionary = buckets["iron"]
	var b_leath: Dictionary = buckets["leather"]
	var b_trim: Dictionary = buckets["trim"]
	var sc: float = fr["sc"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]
	var b_in: Vector3 = fr["b_in"]
	var heel_base: Vector3 = fr["heel_base"]
	var max_len := 0.324 if is_enemy else 0.312

	# 3a. Main Full-Length Anatomical Welted Leather Outsole (y = 0.000 flat heel & ball!)
	var sole_xs: Array = (
		[0.002, 0.036, 0.074, 0.112, 0.156, 0.198, 0.242, 0.282, max_len - 0.012]
		if lod >= U.LOD_HIGH else
		[0.002, 0.072, 0.145, 0.215, 0.270, max_len - 0.012]
	)
	var s_rings: Array = []
	var s_vs: Array[float] = []
	var s_cols: Array = []
	for si in sole_xs.size():
		var dx_s: float = float(sole_xs[si])
		var sec := _foot_section(dx_s, sc, is_enemy)
		var w_in: float = float(sec[0]) * 1.03
		var w_out: float = float(sec[1]) * 1.03
		var hallux_in: float = float(sec[3])
		var waist_lift: float = float(sec[4])
		var is_heel := dx_s <= 0.076
		var yt := 0.0185 if is_heel else (0.0155 if dx_s < 0.245 else lerpf(0.0150, 0.0110, (dx_s - 0.245) / maxf(0.01, max_len - 0.245)))
		# Subtle toe-spring at very tip (dx_s > 0.275) + authentic riding-boot arch waist hollow
		# strictly between heel breast & ball so the under-arch spur strap passes cleanly beneath (y >= 0)!
		var toe_spring := smoothstep(0.268, max_len, dx_s) * 0.0055
		var y_bot_lat := toe_spring + waist_lift * 0.44
		var y_bot_med := toe_spring + waist_lift
		var y_bot_c := toe_spring + waist_lift * 0.62

		var w_pos_z := w_out if side > 0.0 else w_in
		var w_neg_z := w_in if side > 0.0 else w_out
		var y_pos_z := y_bot_lat if side > 0.0 else y_bot_med
		var y_neg_z := y_bot_med if side > 0.0 else y_bot_lat

		var cb := heel_base + bx * (dx_s * sc) + b_in * hallux_in
		# 8-pt CW outward cross-section advancing along +bx (+bz -> +by -> -bz -> -by)
		s_rings.append(PackedVector3Array([
			cb + bz * (w_pos_z * 0.94) + by * y_pos_z,
			cb + bz * (w_pos_z * 1.02) + by * (y_pos_z + (yt - y_pos_z) * 0.42),
			cb + bz * (w_pos_z * 0.96) + by * yt,
			cb + by * (yt + 0.002),
			cb - bz * (w_neg_z * 0.96) + by * yt,
			cb - bz * (w_neg_z * 1.02) + by * (y_neg_z + (yt - y_neg_z) * 0.42),
			cb - bz * (w_neg_z * 0.94) + by * y_neg_z,
			cb + by * y_bot_c,
		]))
		s_vs.append(float(si) / float(sole_xs.size() - 1))
		s_cols.append(U.col_v(0.56 if is_heel else 0.62, 0.16, 0.0, 1.0))

	var v_sole := (b_leath["v"] as PackedVector3Array).size()
	U.append_loft(
		b_leath, s_rings, s_vs, false, true, true,
		heel_base - bx * (0.005 * sc) + by * 0.009,
		heel_base + bx * ((max_len - 0.002) * sc) + b_in * (0.0052 * sc) + by * 0.009,
		U.col_v(0.58, 0.14, 0.0, 1.0), s_cols
	)
	# Stitch-free leather sole core (UV.y in [0.10..0.30])
	_remap_uv(b_leath, v_sole, 0.85, 0.10, 0.30)

	# 3b. Forged Iron Heel Horseshoe Rim & Stitched Leather Perimeter Welt (HIGH & WEB)
	if lod >= U.LOD_WEB:
		var h_pts: Array[Vector3] = []
		var h_steps := 9 if lod >= U.LOD_HIGH else 5
		for k in h_steps:
			var ang := lerpf(deg_to_rad(-102.0), deg_to_rad(102.0), float(k) / float(h_steps - 1))
			# Sweeps cleanly around rear of heel (-bx) from -bz to +bz flush with riding heel edge
			var dx_h := 0.044 - cos(ang) * 0.045
			var sec_h := _foot_section(clampf(dx_h, 0.002, 0.075), sc, is_enemy)
			var hw_h := (float(sec_h[1]) if (sin(ang) * side >= 0.0) else float(sec_h[0])) * 1.015
			h_pts.append(heel_base + bx * (dx_h * sc) + bz * (sin(ang) * hw_h) + by * 0.0046)
		U.append_filigree_arch(
			b_iron, h_pts, 0.0036 * sc, 0.0032 * sc, 4,
			U.col_v(0.76, 0.68, 0.0, 1.0), false
		)

		# Continuous stitched leather perimeter welt bead cleanly along sole-to-lame junction (y=0.0110)
		if lod >= U.LOD_HIGH:
			var welt_xs: Array[float] = [0.076, 0.122, 0.172, 0.220, 0.264]
			for s_z in [-1.0, 1.0]:
				var w_pts: Array[Vector3] = []
				for dx_w in welt_xs:
					var sec_w := _foot_section(dx_w, sc, is_enemy)
					var hw_w := (float(sec_w[1]) if (float(s_z) * side >= 0.0) else float(sec_w[0])) * 1.045
					var lift_w := float(sec_w[4]) * (0.0 if (float(s_z) * side >= 0.0) else 0.72)
					w_pts.append(
						heel_base + bx * (dx_w * sc) + b_in * float(sec_w[3])
						+ bz * (float(s_z) * hw_w) + by * (0.0108 + lift_w)
					)
				var v_wl := (b_leath["v"] as PackedVector3Array).size()
				U.append_filigree_arch(b_leath, w_pts, 0.0028 * sc, 0.0026 * sc, 4,
					U.col_v(0.76, 0.24, 0.0, 1.0), false)
				_remap_uv(b_leath, v_wl, 1.2, 0.0, 0.385)

			# Brass sole-welt hobnail studs along lateral & medial forefoot edge
			var hob_p: Array[Vector3] = []
			var hob_n: Array[Vector3] = []
			var hob_xs: Array[float] = [0.022, 0.056, 0.168, 0.214]
			for dx_h in hob_xs:
				var sec_hb := _foot_section(dx_h, sc, is_enemy)
				for s_z in [-1.0, 1.0]:
					var hw_hb := (float(sec_hb[1]) if (float(s_z) * side >= 0.0) else float(sec_hb[0])) * 1.045
					var pt_hb: Vector3 = heel_base + bx * (dx_h * sc) + b_in * float(sec_hb[3]) + bz * (float(s_z) * hw_hb) + by * 0.0085
					hob_p.append(pt_hb)
					hob_n.append(bz * float(s_z))
			_append_micro_rivets(b_trim, hob_p, hob_n, 0.0022 * sc, 0.0018 * sc,
				U.col_v(0.84, 0.72, 0.55, 1.0))


# ==============================================================================
# 4. SCULPTED DOUBLE-WALLED CALCANEAL HEEL COUNTER CUP & REAR KEEL
# ==============================================================================

static func _build_heel_counter(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	# Contoured curved armor shell wrapping 210 deg around the heel & calcaneus
	# (y = 0.014 .. 0.094*sc), with Achilles upper contour, rolled rim & rear keel rib!
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var sc: float = fr["sc"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]
	var heel_base: Vector3 = fr["heel_base"]
	var heel_c := heel_base + bx * (0.054 * sc)

	var h_rows := 4 if lod >= U.LOD_HIGH else (3 if lod == U.LOD_WEB else 2)
	var h_cols := 13 if lod >= U.LOD_HIGH else (9 if lod == U.LOD_WEB else 7)
	var thick := (0.0046 if is_enemy else 0.0040) * sc

	# Build curved plate: r=0 bottom sole seat -> r=last upper rim (+by),
	# c sweeps 64 deg -> 296 deg (+ang in bx*cos + bz*sin -> d_r x d_c == radial outward!)
	# Wraps cleanly forward to dx ~ 0.078*sc so instep lame #0 overlaps with ZERO vertical gap!
	var h_grid: Array = []
	var top_pts: Array[Vector3] = []
	for r in h_rows:
		var vr := float(r) / float(h_rows - 1)
		var row := PackedVector3Array()
		row.resize(h_cols)
		# Anatomical calcaneal bulge mid-heel, gentle Achilles pinch at top
		var belly := sin(vr * PI)
		var rx_b := (0.056 + 0.0046 * belly - 0.0025 * vr * vr) * sc
		var rz_out := (0.0585 + 0.0022 * belly - 0.0034 * vr) * sc
		var rz_in := (0.0555 + 0.0018 * belly - 0.0032 * vr) * sc
		for c in h_cols:
			var uc := float(c) / float(h_cols - 1)
			var ang := lerpf(deg_to_rad(64.0), deg_to_rad(296.0), uc)
			var ca := cos(ang)
			var sa := sin(ang)
			var back_f := maxf(0.0, -ca)
			var fwd_f := maxf(0.0, ca)
			# Subtle inward tuck on forwardmost overlap wings so instep lame #0 glides cleanly over them!
			var tuck := fwd_f * 0.0042 * sc
			var rz_c := (rz_out if (sa * side >= 0.0) else rz_in) - tuck
			# Sculpted upper heel collar contour anchored to ankle_p.y (zero Enemy upward bell collision!)
			var ankle_y: float = (fr["ankle_p"] as Vector3).y
			var y_top := ankle_y + (-0.012 + 0.007 * absf(sa) - 0.004 * pow(back_f, 2.0) - 0.012 * fwd_f) * sc
			var y_bot := 0.014
			var y_loc := lerpf(y_bot, y_top, vr)
			var keel_b := pow(back_f, 3.2) * (0.0055 if is_enemy else 0.0038) * sc * (0.35 + 0.65 * belly)
			var pt := heel_c + bx * (ca * rx_b - keel_b) + bz * (sa * rz_c) + by * y_loc
			row[c] = pt
			if r == h_rows - 1 and c > 0 and c < h_cols - 1:
				var rn := (bx * ca + bz * sa).normalized()
				top_pts.append(pt + rn * (thick * 0.50))
		h_grid.append(row)

	var rim_c := U.col_v(0.95, 0.82, 0.0 if is_enemy else 0.14, 1.0)
	if lod >= U.LOD_HIGH:
		U.append_curved_plate(
			b_iron, h_grid, thick, 0.0012 * sc, 0.0014 * sc,
			U.col_v(0.90, 0.34, 0.0, 1.0), rim_c, U.col_v(0.36, 0.0, 0.0, 1.0), false
		)
	else:
		_append_outer_beveled_shell(
			b_iron, h_grid, thick, 0.0010 * sc,
			U.col_v(0.90, 0.34, 0.0, 1.0), rim_c
		)

	# Rear vertical forged heel reinforcement spine rib + rolled upper heel trim (HIGH & WEB)
	if lod >= U.LOD_WEB:
		var mid_c := h_cols / 2
		var keel_pts: Array[Vector3] = []
		for r in h_rows:
			var p_k: Vector3 = (h_grid[r] as PackedVector3Array)[mid_c]
			keel_pts.append(p_k - bx * (thick * 0.58 + 0.0012 * sc))
		U.append_filigree_arch(
			b_trim, keel_pts, (0.0046 if is_enemy else 0.0038) * sc, 0.0034 * sc, 4,
			U.col_v(0.98, 0.88, 0.92, 1.0), true
		)
		if lod >= U.LOD_HIGH:
			U.append_filigree_arch(
				b_trim, top_pts, 0.0028 * sc, 0.0025 * sc, 4,
				U.col_v(0.96, 0.84, 0.88, 1.0), false
			)


# ==============================================================================
# 5. ARTICULATED ASYMMETRIC GOTHIC / CRUCIBLE INSTEP & METATARSAL LAMES
# ==============================================================================

static func _build_instep_lames(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	# 7 HIGH / 4 WEB / 2 GHOST overlapping double-walled anatomically asymmetric
	# Gothic / Crucible sabaton lames with:
	#   - Genuine stepped beveled overlap cascade & darkened inter-lame crevice AO
	#   - Pointed Gothic ogee centerline cusps (Caster) or heavy ridged keel teeth (Enemy)
	#   - Exact surface-hugging curved gilded instep ridge (0mm float!)
	#   - Lateral & medial sliding brass rivets + Crucible flank reinforcement ribs
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var sc: float = fr["sc"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]

	var n_lames := 7 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 2)
	var l_cols := 11 if lod >= U.LOD_HIGH else (7 if lod == U.LOD_WEB else 5)
	var l_rows := 3 if lod >= U.LOD_HIGH else 2
	var start_x := 0.060
	var end_x := 0.252
	var thick := (0.0042 if is_enemy else 0.0036) * sc

	var crest_pts: Array[Vector3] = []
	var riv_p: Array[Vector3] = []
	var riv_n: Array[Vector3] = []
	var rib_l_pts: Array[Vector3] = []
	var rib_r_pts: Array[Vector3] = []

	for li in n_lames:
		var lf0 := float(li) / float(n_lames)
		var lf1 := minf(1.0, float(li + 1) / float(n_lames) + (0.048 if lod >= U.LOD_HIGH else 0.060))
		var dx0 := lerpf(start_x, end_x, lf0)
		var dx1 := lerpf(start_x, end_x, lf1)
		var l_step := float(li) * 0.0005 * sc # clean telescopic shingle stagger

		# Build grid with r=0 rear -> r=last front (+bx), c sweeping +1.0 (+bz) -> -1.0 (-bz)
		# so (d_r).cross(d_c) is 100% outward across the entire arch for BOTH sides!
		var grid: Array = []
		for r in l_rows:
			var vr := float(r) / float(l_rows - 1)
			var dx_r := lerpf(dx0, dx1, vr)
			# Classic medieval overlapping shingle ramp: rear edge slightly proud (+2.4mm), front edge tucks cleanly under next lame
			var shingle_out := lerpf(0.0026, -0.0004, vr) * sc + l_step
			var row := PackedVector3Array()
			row.resize(l_cols)
			for c in l_cols:
				var uc := float(c) / float(l_cols - 1)
				var s_bz := lerpf(1.0, -1.0, uc)
				var a_abs := absf(s_bz)
				var center_f := pow(maxf(0.0, 1.0 - a_abs * 1.45), 2.0)

				# Gothic ogee cusp pointing gracefully backward/forward on dorsal crest
				var cusp_dx := 0.0
				if r == 0:
					cusp_dx = (-0.0055 if not is_enemy else -0.0040) * center_f
				elif r == l_rows - 1:
					cusp_dx = (0.0042 if not is_enemy else 0.0055) * center_f

				# Paired Gothic fluting on Caster vs bolder beveled ridge flanks on Enemy
				var flute_out := 0.0
				if lod >= U.LOD_HIGH:
					if is_enemy:
						flute_out = pow(maxf(0.0, cos(a_abs * PI * 1.5)), 2.4) * 0.0018 * sc
					else:
						flute_out = cos(a_abs * TAU * 1.5) * 0.0012 * sc * sin(a_abs * PI)

				var keel_h := (0.0056 if is_enemy else 0.0044)
				var pt := _instep_surface_pt(
					fr, dx_r + cusp_dx, s_bz,
					shingle_out + flute_out,
					0.0115, keel_h
				)
				row[c] = pt
			grid.append(row)

		var ao_val := lerpf(0.86, 0.96, float(li) / float(maxi(1, n_lames - 1)))
		var rim_c := U.col_v(0.97, 0.88, 0.0 if is_enemy else 0.16, 1.0)
		if lod >= U.LOD_HIGH:
			U.append_curved_plate(
				b_iron, grid, thick, 0.0010 * sc, 0.0014 * sc,
				U.col_v(ao_val, 0.34, 0.0, 1.0), rim_c, U.col_v(0.36, 0.0, 0.0, 1.0), false
			)
		else:
			_append_outer_beveled_shell(
				b_iron, grid, thick, 0.0008 * sc,
				U.col_v(ao_val, 0.34, 0.0, 1.0), rim_c, 0.0010 * sc
			)

		# Sample exact surface-hugging centerline midpoint for the gilded instep crest on ALL LODs!
		var mid_c := l_cols / 2
		var mid_pt: Vector3 = (
			(grid[1] as PackedVector3Array)[mid_c]
			if l_rows >= 3 else
			(grid[0] as PackedVector3Array)[mid_c].lerp((grid[1] as PackedVector3Array)[mid_c], 0.5)
		)
		var c_dx := lerpf(dx0, dx1, 0.5)
		var c_nrm := _instep_surface_normal(fr, c_dx, 0.0, 0.002 * sc)
		var c_surf := mid_pt + c_nrm * (thick * 0.52 + 0.0008 * sc)
		crest_pts.append(c_surf)
		if li == n_lames - 1:
			var front_nrm := _instep_surface_normal(fr, dx1, 0.0, 0.001 * sc)
			crest_pts.append((grid[l_rows - 1] as PackedVector3Array)[mid_c] + front_nrm * (thick * 0.50 + 0.0006 * sc))

		# Crucible Enemy flanking reinforcement ribs & dorsal keel teeth
		if is_enemy and lod >= U.LOD_WEB:
			if lod >= U.LOD_HIGH:
				var f_idx_a := maxi(1, l_cols / 4)
				var f_idx_b := mini(l_cols - 2, l_cols - 1 - f_idx_a)
				var mid_row: PackedVector3Array = grid[1]
				var na := _instep_surface_normal(fr, c_dx, lerpf(1.0, -1.0, float(f_idx_a) / float(l_cols - 1)))
				var nb := _instep_surface_normal(fr, c_dx, lerpf(1.0, -1.0, float(f_idx_b) / float(l_cols - 1)))
				rib_l_pts.append(mid_row[f_idx_a] + na * (thick * 0.62 + 0.0020 * sc))
				rib_r_pts.append(mid_row[f_idx_b] + nb * (thick * 0.62 + 0.0020 * sc))
			# Skip tooth directly under the dorsal leather spur strap (dx in 0.124..0.156) -> ZERO piercing!
			var clears_strap := c_dx < 0.124 or c_dx > 0.156
			if clears_strap and (li % 2 == 0 or lod >= U.LOD_HIGH):
				_append_spine_tooth(
					b_trim, c_surf, c_nrm, bx,
					0.0056 * sc, 0.0040 * sc, (0.0062 if li < 4 else 0.0048) * sc,
					U.col_v(0.99, 0.92, 0.90, 1.0)
				)

		# Proud brass sliding rivets along medial & lateral lower lame borders (HIGH)
		if lod >= U.LOD_HIGH:
			var mid_row_r: PackedVector3Array = grid[1]
			for c_riv in [1, l_cols - 2]:
				var s_r := lerpf(1.0, -1.0, float(c_riv) / float(l_cols - 1))
				var rn := _instep_surface_normal(fr, c_dx, s_r)
				var rp := mid_row_r[c_riv] + rn * (thick * 0.56 + 0.0014 * sc)
				if rp.y >= 0.022:
					riv_p.append(rp)
					riv_n.append(rn)

	# Surface-hugging curved gilded / bronze instep centerline crest (ZERO floating stick!)
	if crest_pts.size() >= 2:
		U.append_filigree_arch(
			b_trim, crest_pts, (0.0042 if is_enemy else 0.0036) * sc, 0.0034 * sc,
			5 if lod >= U.LOD_HIGH else 4,
			U.col_v(0.99, 0.90, 0.94, 1.0), true
		)

	# Crucible Enemy flanking bronze cheek ribs
	if is_enemy and lod >= U.LOD_HIGH:
		if rib_l_pts.size() >= 2:
			U.append_filigree_arch(b_trim, rib_l_pts, 0.0028 * sc, 0.0024 * sc, 4,
				U.col_v(0.96, 0.86, 0.88, 1.0), true)
		if rib_r_pts.size() >= 2:
			U.append_filigree_arch(b_trim, rib_r_pts, 0.0028 * sc, 0.0024 * sc, 4,
				U.col_v(0.96, 0.86, 0.88, 1.0), true)

	if not riv_p.is_empty():
		_append_micro_rivets(b_trim, riv_p, riv_n, 0.0025 * sc, 0.0021 * sc,
			U.col_v(0.98, 0.88, 0.78, 1.0))


# ==============================================================================
# 6. SCULPTED FLUTED GOTHIC SOLLERET / CRUCIBLE ARMORED TALON TOE CAP
# ==============================================================================

static func _build_solleret_toe_cap(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	# Multi-station compound curved pointed Gothic solleret (Caster) vs aggressive
	# ribbed & beaked Crucible talon toe cap (Enemy). Strictly y >= 0.008!
	var b_iron: Dictionary = buckets["iron"]
	var b_trim: Dictionary = buckets["trim"]
	var sc: float = fr["sc"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]
	var b_in: Vector3 = fr["b_in"]
	var heel_base: Vector3 = fr["heel_base"]
	var max_len := 0.324 if is_enemy else 0.312

	var n_st := 5 if lod >= U.LOD_HIGH else (4 if lod == U.LOD_WEB else 3)
	var n_cols := 11 if lod >= U.LOD_HIGH else (7 if lod == U.LOD_WEB else 5)
	var toe_start := 0.242
	var toe_end := max_len - 0.008

	var rings: Array = []
	var uv_vs: Array[float] = []
	var per_vert_cols: Array = []
	var collar_pts: Array[Vector3] = []
	var ridge_pts: Array[Vector3] = []

	for si in n_st:
		var t := float(si) / float(n_st - 1)
		var dx_s := lerpf(toe_start, toe_end, pow(t, 0.90))
		var base_y := lerpf(0.010, 0.012, t)
		var keel_h := lerpf(0.0052 if is_enemy else 0.0044, 0.0022, t)
		# Loft ring advancing along +bx: sweep +bz -> +by -> -bz -> bottom_center (100% CW outward!)
		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(n_cols + 1)
		rcol.resize(n_cols + 1)

		for c in n_cols:
			var uc := float(c) / float(n_cols - 1)
			var s_bz := lerpf(1.0, -1.0, uc)
			var a_abs := absf(s_bz)
			# Sculpted Gothic fan fluting converging smoothly into the pointed solleret tip!
			var flute := 0.0
			if lod >= U.LOD_WEB:
				var fl_fade := sin(t * PI) * (1.0 - a_abs * 0.35)
				flute = (
					cos(a_abs * PI * 3.0) * 0.0018 * sc * fl_fade
					if not is_enemy else
					pow(maxf(0.0, cos(a_abs * PI * 2.0)), 2.2) * 0.0026 * sc * fl_fade
				)
			var extra := (0.0024 * (1.0 - t) if si == 0 else 0.0) * sc + flute
			var pt := _instep_surface_pt(fr, dx_s, s_bz, extra, base_y, keel_h)
			ring[c] = pt

			var ridge_w := pow(maxf(0.0, 1.0 - a_abs * 1.5), 2.0)
			var ao := lerpf(0.72, 0.98, 1.0 - a_abs * 0.32) * (0.86 if si == 0 else 1.0)
			var wear := clampf(ridge_w * 0.84 + t * 0.32 + (0.42 if si == 0 else 0.0), 0.0, 1.0)
			rcol[c] = U.col_v(ao, wear, 0.0, 1.0)

			if si == 0:
				var cn := _instep_surface_normal(fr, dx_s, s_bz, extra)
				collar_pts.append(pt + cn * (0.0024 * sc))

		# Flat bottom closing vertex strictly inside sole height (y >= 0.008)
		var sec_t := _foot_section(dx_s, sc, is_enemy)
		ring[n_cols] = heel_base + bx * (dx_s * sc) + b_in * float(sec_t[3]) + by * base_y
		rcol[n_cols] = U.col_v(0.36, 0.0, 0.0, 1.0)

		rings.append(ring)
		uv_vs.append(t * 0.88)
		per_vert_cols.append(rcol)
		ridge_pts.append(ring[n_cols / 2] + by * (0.0022 * sc))

	# Crisp sculpted solleret tip (slightly upturned armored prow on Crucible Enemy!)
	var tip_y := 0.0175 if is_enemy else 0.0145
	var tip_pt := heel_base + bx * (max_len * sc) + b_in * (0.0052 * sc) + by * tip_y
	ridge_pts.append(tip_pt + by * (0.0014 * sc))

	U.append_loft(
		b_iron, rings, uv_vs, true, true, true,
		null, tip_pt, U.col_v(0.96, 0.88, 0.16, 1.0), [], per_vert_cols
	)

	# Gilded / Crucible bronze toe-cap collar arch + centerline crest finial
	if lod >= U.LOD_WEB:
		U.append_filigree_arch(
			b_trim, collar_pts, (0.0036 if is_enemy else 0.0030) * sc, 0.0028 * sc, 4,
			U.col_v(0.98, 0.88, 0.92, 1.0), true
		)
		U.append_filigree_arch(
			b_trim, ridge_pts, (0.0040 if is_enemy else 0.0032) * sc, 0.0030 * sc, 4,
			U.col_v(0.99, 0.92, 0.95, 1.0), true
		)
		if lod >= U.LOD_HIGH:
			var finial_p := _instep_surface_pt(fr, toe_start + 0.014, 0.0, 0.0026 * sc, 0.010, 0.0045)
			var finial_n := _instep_surface_normal(fr, toe_start + 0.014, 0.0)
			if is_enemy:
				_append_spine_tooth(
					b_trim, finial_p, finial_n, bx,
					0.0085 * sc, 0.0055 * sc, 0.0072 * sc, U.col_v(1.0, 0.94, 0.94, 1.0)
				)
			else:
				U.append_medallion(
					b_trim, finial_p, finial_n, bx,
					0.0072 * sc, 0.0095 * sc, 0.0034 * sc,
					U.col_v(0.99, 0.92, 0.96, 1.0), 4
				)


# ==============================================================================
# 7. COMPLETE STITCHED LEATHER SPUR HARNESS & MASTER-CRAFTED FORGED ROWEL SPUR
# ==============================================================================

static func _build_spur_and_harness(
	buckets: Dictionary,
	fr: Dictionary,
	side: float,
	is_enemy: bool,
	lod: int
) -> void:
	# Strictly y >= 0.042 for all rowel spur metalwork (declip_3d guarantee!)
	# Fixes the floating-buckle bug with a full functional stitched leather harness:
	#   - Contoured curved heel spur yoke + pierced figure-8 strap terminals
	#   - Dorsal stitched leather instep spur strap + under-arch stirrup strap
	#   - Lateral brass buckle + keeper loop + chaping leather strap tongue
	#   - Sculpted rear spur crest boss + S-curved shank + turned collar
	#   - Forked rowel box (clevis tines) + transverse axle pin + faceted 8-pt rowel!
	if lod <= U.LOD_GHOST:
		return

	var b_trim: Dictionary = buckets["trim"]
	var b_leath: Dictionary = buckets["leather"]
	var b_iron: Dictionary = buckets["iron"]
	var sc: float = fr["sc"]
	var bx: Vector3 = fr["bx"]
	var by: Vector3 = fr["by"]
	var bz: Vector3 = fr["bz"]
	var b_out: Vector3 = fr["b_out"]
	var b_in: Vector3 = fr["b_in"]
	var heel_base: Vector3 = fr["heel_base"]
	var heel_c := heel_base + bx * (0.054 * sc)

	var sp_y := 0.056
	# 7a. Contoured Curved Heel Spur Yoke hugging heel counter (+3.5mm proud of heel steel!)
	var yoke_n := 11 if lod >= U.LOD_HIGH else 7
	var yoke_pts: Array[Vector3] = []
	var term_lat := Vector3.ZERO
	var term_med := Vector3.ZERO
	for k in yoke_n:
		var u := float(k) / float(yoke_n - 1)
		var ang := lerpf(deg_to_rad(88.0), deg_to_rad(272.0), u)
		var ca := cos(ang)
		var sa := sin(ang)
		var back_f := maxf(0.0, -ca)
		var rx_y := (0.0635 + 0.0045 * pow(back_f, 2.2)) * sc
		var rz_y := ((0.0655 if (sa * side >= 0.0) else 0.0625) + 0.0015 * sin(u * PI)) * sc
		# Subtle equestrian dip along the heel flanks toward the strap terminals
		var y_dip := sp_y - 0.005 * pow(absf(sa), 1.6)
		var pt := heel_c + bx * (ca * rx_y) + bz * (sa * rz_y) + by * y_dip
		yoke_pts.append(pt)
		if k == 0:
			if side > 0.0:
				term_lat = pt
			else:
				term_med = pt
		elif k == yoke_n - 1:
			if side > 0.0:
				term_med = pt
			else:
				term_lat = pt

	U.append_filigree_arch(
		b_trim, yoke_pts, 0.0048 * sc, 0.0038 * sc, 5 if lod >= U.LOD_HIGH else 4,
		U.col_v(0.97, 0.88, 0.88, 1.0), false
	)

	# Pierced figure-8 brass strap terminals at both yoke tips (where leather straps attach!)
	if lod >= U.LOD_HIGH:
		for tp_pair in [[term_lat, b_out], [term_med, b_in]]:
			var tp: Vector3 = tp_pair[0]
			var tn: Vector3 = tp_pair[1]
			U.append_medallion(b_trim, tp + tn * (0.0012 * sc), tn, by,
				0.0068 * sc, 0.0085 * sc, 0.0030 * sc,
				U.col_v(0.98, 0.88, 0.85, 1.0), 8)

	# 7b. Stitched Leather Dorsal Instep Spur Strap sweeping 100% VISIBLY OVER the instep arch!
	#     Matches l_cols on LOD_WEB (7 cols) so chord sagitta NEVER clips into instep steel lames!
	var st_cols := 11 if lod >= U.LOD_HIGH else 7
	var web_extra := 0.0 if lod >= U.LOD_HIGH else 0.0016 * sc
	var st_grid: Array = []
	for r in 2:
		var dx_crest := 0.134 if r == 0 else 0.150
		var row := PackedVector3Array()
		row.resize(st_cols)
		for c in st_cols:
			var uc := float(c) / float(st_cols - 1)
			var s_bz := lerpf(1.0, -1.0, uc) # +bz -> -bz, r=0->1 (+bx) => 100% outward!
			var a_abs := absf(s_bz)
			# Sweeps smoothly back along lateral/medial flanks from dorsal arch (dx=0.142) to yoke eyelets (dx=0.058)
			var dx_c := lerpf(dx_crest, dx_crest - 0.072, pow(a_abs, 1.35))
			var clear_r := lerpf(0.0092, 0.0074, a_abs * a_abs) * sc + web_extra
			var pt := _instep_surface_pt(fr, dx_c, s_bz, clear_r, 0.045, 0.0056)
			if a_abs > 0.78:
				var end_t := clampf((a_abs - 0.78) / 0.22, 0.0, 1.0)
				var target_term := term_lat if (s_bz * side >= 0.0) else term_med
				pt = pt.lerp(target_term + bx * ((0.005 if r == 1 else -0.004) * sc), end_t * 0.88)
			row[c] = pt
		st_grid.append(row)

	var v_strap := (b_leath["v"] as PackedVector3Array).size()
	if lod >= U.LOD_HIGH:
		U.append_curved_plate(
			b_leath, st_grid, 0.0034 * sc, 0.0007 * sc, 0.0,
			U.col_v(0.78, 0.26, 0.0, 1.0),
			U.col_v(0.62, 0.14, 0.0, 1.0),
			U.col_v(0.40, 0.04, 0.0, 1.0), false
		)
	else:
		_append_outer_beveled_shell(
			b_leath, st_grid, 0.0034 * sc, 0.0006 * sc,
			U.col_v(0.78, 0.26, 0.0, 1.0), U.col_v(0.62, 0.14, 0.0, 1.0)
		)
	# Crisp saddle-stitching borders along visible dorsal instep strap!
	_remap_uv(b_leath, v_strap, 1.4, 0.0, 0.385)

	# Lateral brass buckle seated FLUSH on actual strap surface normal (0.0 deg mismatch!)
	var bkl_c_idx := (2 if side > 0.0 else st_cols - 3) if lod >= U.LOD_HIGH else (1 if side > 0.0 else st_cols - 2)
	var st_r0: PackedVector3Array = st_grid[0]
	var st_r1: PackedVector3Array = st_grid[1]
	var p_b0: Vector3 = st_r0[bkl_c_idx]
	var p_b1: Vector3 = st_r1[bkl_c_idx]
	var p_cm: Vector3 = st_r0[maxi(0, bkl_c_idx - 1)].lerp(st_r1[maxi(0, bkl_c_idx - 1)], 0.5)
	var p_cp: Vector3 = st_r0[mini(st_cols - 1, bkl_c_idx + 1)].lerp(st_r1[mini(st_cols - 1, bkl_c_idx + 1)], 0.5)
	var bkl_up_raw := p_b1 - p_b0
	var bkl_up := bkl_up_raw.normalized() if bkl_up_raw.length_squared() > 1e-10 else bx
	var bkl_norm_raw := bkl_up.cross(p_cp - p_cm)
	var bkl_norm := bkl_norm_raw.normalized() if bkl_norm_raw.length_squared() > 1e-10 else b_out
	var bkl_center := p_b0.lerp(p_b1, 0.5) + bkl_norm * (0.0030 * sc)
	U.append_buckle(
		b_trim, bkl_center, bkl_norm, bkl_up,
		0.017 * sc, 0.019 * sc, 0.0050 * sc,
		U.col_v(0.98, 0.88, 0.80, 1.0)
	)

	if lod >= U.LOD_HIGH:
		# Authentic flat under-arch stirrup strap routed cleanly THROUGH the riding-boot waist hollow
		# (dx ~ 0.114..0.124, y_bot ~ 0.0018..0.0024, outside sole welt laterally/medially, ZERO twist & ZERO burial!)
		var und_grid: Array = []
		var und_cols := 9
		var sec_w := _foot_section(0.118, sc, is_enemy)
		var w_pos_u: float = (float(sec_w[1]) if side > 0.0 else float(sec_w[0])) * 1.065
		var w_neg_u: float = (float(sec_w[0]) if side > 0.0 else float(sec_w[1])) * 1.065
		var t_pos := term_lat if side > 0.0 else term_med
		var t_neg := term_med if side > 0.0 else term_lat
		var und_profile := [
			# [frac_to_waist, z_pos_or_neg, y_val] sweeping -bz -> bottom -> +bz so d_r(+bx) x d_c == OUTWARD!
			[0.0, -1.00, 0.050],
			[0.45, -1.03, 0.028],
			[0.92, -1.02, 0.011],
			[1.00, -0.78, 0.0026],
			[1.00,  0.00, 0.0020],
			[1.00,  0.78, 0.0026],
			[0.92,  1.02, 0.011],
			[0.45,  1.03, 0.028],
			[0.0,   1.00, 0.050],
		]
		for r in 2:
			var dx_w := 0.112 if r == 0 else 0.123
			var dx_t := (-0.004 if r == 0 else 0.005) * sc
			var row := PackedVector3Array()
			row.resize(und_cols)
			for c in und_cols:
				var up: Array = und_profile[c]
				var fw: float = float(up[0])
				var sz: float = float(up[1])
				var yv: float = float(up[2])
				var hw_u := w_pos_u if sz >= 0.0 else w_neg_u
				var p_waist := heel_base + bx * (dx_w * sc) + b_in * float(sec_w[3]) + bz * (sz * hw_u) + by * yv
				var p_term := (t_pos if sz >= 0.0 else t_neg) + bx * dx_t
				row[c] = p_term.lerp(p_waist, fw)
			und_grid.append(row)
		var v_us := (b_leath["v"] as PackedVector3Array).size()
		U.append_curved_plate(
			b_leath, und_grid, 0.0022 * sc, 0.0005 * sc, 0.0,
			U.col_v(0.68, 0.18, 0.0, 1.0),
			U.col_v(0.56, 0.12, 0.0, 1.0),
			U.col_v(0.38, 0.04, 0.0, 1.0), false
		)
		_remap_uv(b_leath, v_us, 1.2, 0.0, 0.385)

		# Surface-hugging curved leather strap tongue + gilded chape (0mm float, 100% flat on strap!)
		var s_bkl := lerpf(1.0, -1.0, float(bkl_c_idx) / float(st_cols - 1))
		var s_start := s_bkl - side * 0.07
		var s_end := s_bkl - side * 0.30
		var s_hi := maxf(s_start, s_end)
		var s_lo := minf(s_start, s_end)
		var tg_cols := 3
		var tg_grid: Array = []
		for r in 2:
			var row := PackedVector3Array()
			row.resize(tg_cols)
			for c in tg_cols:
				var uc := float(c) / float(tg_cols - 1)
				var s_cur := lerpf(s_hi, s_lo, uc) # Always +bz -> -bz => d_r(+bx) x d_c(-bz) == OUTWARD!
				var tip_t := uc if side > 0.0 else (1.0 - uc) # 0 at buckle exit, 1 at tapered tip
				var half_w_t := lerpf(0.0064, 0.0038, tip_t)
				var dx_crest_t := 0.142 + (-half_w_t if r == 0 else half_w_t)
				var a_abs_t := absf(s_cur)
				var dx_t := lerpf(dx_crest_t, dx_crest_t - 0.072, pow(a_abs_t, 1.35))
				var clear_t := (lerpf(0.0092, 0.0074, a_abs_t * a_abs_t) + lerpf(0.0028, 0.0020, tip_t)) * sc
				row[c] = _instep_surface_pt(fr, dx_t, s_cur, clear_t, 0.045, 0.0056)
			tg_grid.append(row)
		var v_tg := (b_leath["v"] as PackedVector3Array).size()
		U.append_curved_plate(
			b_leath, tg_grid, 0.0022 * sc, 0.0005 * sc, 0.0,
			U.col_v(0.76, 0.24, 0.0, 1.0),
			U.col_v(0.62, 0.14, 0.0, 1.0),
			U.col_v(0.42, 0.04, 0.0, 1.0), false
		)
		_remap_uv(b_leath, v_tg, 0.6, 0.10, 0.30)
		var tip_ci := (tg_cols - 1) if side > 0.0 else 0
		var prev_ci := (tg_cols - 2) if side > 0.0 else 1
		var tip_p0: Vector3 = (tg_grid[0] as PackedVector3Array)[tip_ci]
		var tip_p1: Vector3 = (tg_grid[1] as PackedVector3Array)[tip_ci]
		var tip_c := tip_p0.lerp(tip_p1, 0.5)
		var prev_c := ((tg_grid[0] as PackedVector3Array)[prev_ci]).lerp((tg_grid[1] as PackedVector3Array)[prev_ci], 0.5)
		var tip_tang_raw := tip_c - prev_c
		var tip_tang := tip_tang_raw.normalized() if tip_tang_raw.length_squared() > 1e-10 else b_in
		var tip_nrm := _instep_surface_normal(fr, lerpf(0.142, 0.070, pow(absf(s_end), 1.35)), s_end, 0.011 * sc, 0.045, 0.0056)
		U.append_medallion(b_trim, tip_c + tip_nrm * (0.0014 * sc), tip_nrm, tip_tang,
			0.0044 * sc, 0.0056 * sc, 0.0020 * sc, U.col_v(0.98, 0.88, 0.84, 1.0), 4)

	# 7c. Master-Crafted Rear Spur Crest Boss, S-Curved Neck Shank, Forked Clevis & Rowel Wheel
	var rear_pt: Vector3 = yoke_pts[yoke_n / 2]
	if lod >= U.LOD_HIGH:
		U.append_medallion(
			b_trim, rear_pt - bx * (0.0025 * sc), -bx, by,
			0.0095 * sc, 0.0115 * sc, 0.0048 * sc,
			U.col_v(0.98, 0.90, 0.92, 1.0), 8 if is_enemy else 4
		)

	# Gently S-curved tapered spur neck shank + decorative turned collar ring
	var neck_p0 := rear_pt - bx * (0.003 * sc)
	var neck_p1 := rear_pt - bx * (0.020 * sc) + by * 0.0025
	var neck_p2 := rear_pt - bx * (0.036 * sc) + by * 0.0048
	U.append_filigree_arch(
		b_trim, [neck_p0, neck_p1, neck_p2],
		0.0052 * sc, 0.0044 * sc, 6 if lod >= U.LOD_HIGH else 4,
		U.col_v(0.97, 0.88, 0.88, 1.0), false
	)
	if lod >= U.LOD_HIGH:
		# Turned decorative brass collar bead mid-shank
		U.append_basis_cylinder(
			b_trim, neck_p1 + bx * (0.003 * sc), neck_p1 - bx * (0.003 * sc),
			-bx, by, bz, 0.0068 * sc, 0.0064 * sc, 8,
			U.col_v(1.0, 0.92, 0.94, 1.0), true
		)

	# Forked Rowel Box (Clevis tines wrapping left & right of the rowel wheel + transverse axle pin!)
	var rowel_c := neck_p2 - bx * (0.016 * sc) + by * 0.0012 # y ~ 0.062 -> wheel min_y >= 0.045 >= 0.042!
	var clev_sep := 0.0058 * sc
	if lod >= U.LOD_HIGH:
		for ts in [-1.0, 1.0]:
			var tine_pts: Array[Vector3] = [
				neck_p2 + bz * (float(ts) * 0.0022 * sc),
				neck_p2 - bx * (0.007 * sc) + bz * (float(ts) * clev_sep),
				rowel_c - bx * (0.001 * sc) + bz * (float(ts) * clev_sep),
			]
			U.append_filigree_arch(b_trim, tine_pts, 0.0028 * sc, 0.0022 * sc, 4,
				U.col_v(0.96, 0.86, 0.88, 1.0), false)
		# Transverse forged iron rowel axle pin + end caps
		U.append_basis_cylinder(
			b_iron, rowel_c - bz * (clev_sep + 0.0022 * sc), rowel_c + bz * (clev_sep + 0.0022 * sc),
			bz, bx, by, 0.0024 * sc, 0.0024 * sc, 6,
			U.col_v(0.92, 0.84, 0.20, 1.0), true
		)
	else:
		# Compact neck extension to rowel hub on WEB
		U.append_basis_cylinder(
			b_trim, neck_p2, rowel_c + bx * (0.004 * sc),
			-bx, by, bz, 0.0042 * sc, 0.0034 * sc, 5,
			U.col_v(0.96, 0.86, 0.85, 1.0), true
		)

	# Faceted Star / Crucible Thorn Rowel Wheel (strictly y >= 0.043!)
	var n_pts := 8 if lod >= U.LOD_HIGH else 6
	var r_outer := (0.0165 if is_enemy else 0.0155) * sc
	var r_inner := (0.0058 if is_enemy else 0.0064) * sc
	var star_n := n_pts * 2
	var star_r0 := PackedVector3Array()
	var star_r1 := PackedVector3Array()
	var star_c0 := PackedColorArray()
	var star_c1 := PackedColorArray()
	star_r0.resize(star_n)
	star_r1.resize(star_n)
	star_c0.resize(star_n)
	star_c1.resize(star_n)
	for k in star_n:
		var is_tip := (k % 2 == 0)
		var a := float(k) / float(star_n) * TAU + (0.14 if (is_enemy and is_tip) else 0.0)
		var rr := r_outer if is_tip else r_inner
		# Advancing along +bz: ax_x = by, ax_y = bz, ax_z = bx -> by x bz == bx (100% CW outward!)
		var off_rh := by * (cos(a) * rr) + bx * (sin(a) * rr)
		var half_t := (0.0012 if is_tip else 0.0026) * sc
		star_r0[k] = rowel_c - bz * half_t + off_rh
		star_r1[k] = rowel_c + bz * half_t + off_rh
		var vc := U.col_v(1.0, 0.96, 0.96, 1.0) if is_tip else U.col_v(0.68, 0.45, 0.72, 1.0)
		star_c0[k] = vc
		star_c1[k] = vc

	U.append_loft(
		b_trim, [star_r0, star_r1], [0.0, 1.0], false, true, true,
		rowel_c - bz * (0.0040 * sc), rowel_c + bz * (0.0040 * sc),
		U.col_v(0.98, 0.90, 0.92, 1.0), [], [star_c0, star_c1]
	)
