extends RefCounted

# ==============================================================================
# Pixelfx3D Knight Geometry, Pose, Frame & Sculpted Primitive Kernel
# ==============================================================================
# Single source of truth shared by all modular knight geometry builders:
#   - knight_body_geo_3d.gd    (cuirass, gorget, pauldrons, arms, gauntlets, legs, belt)
#   - knight_head_geo_3d.gd    (armet/sallet/Crucible helm, visor, crown, plume, horns)
#   - knight_weapons_geo_3d.gd (greatswords, shields, scabbard/dagger)
#   - knight_cloth_geo_3d.gd   (tattered cape, layered shoulder mantle, surcoat/tabard)
#   - meshes_3d.gd             (thin orchestrator + Skeleton3D / WebGL2 batching)
#
# Winding & Frame Convention (STRICT):
#   - Local knight frame: +X = forward, +Y = up, +Z = knight's right, -Z = left.
#   - Godot 4 front faces use CW winding: outward normal = (c - a).cross(b - a).
#   - Loft rings advance along +ax_y with ring points ordered +ax_x -> +ax_z -> -ax_x -> -ax_z
#     where ax_x.cross(ax_y) == ax_z (right-handed).
#   - Curved plate grids [r][c] have outward normal along (d_r).cross(d_c).
#
# Desktop Vertex COLOR Contract (locked with knight_materials_3d.gd):
#   - COLOR.r = baked cavity AO        [0.25 .. 1.00] (1.0 = exposed, 0.35 = deep crevice)
#   - COLOR.g = baked bevel/ridge wear [0.00 .. 1.00] (0.0 = flat, 0.85 = sharp edge/crest)
#   - COLOR.b = filigree/ornament mask [0.00 .. 1.00] (0.0 = plain, 0.90 = raised scrollwork)
#   - COLOR.a = accent / aux           [0.00 .. 1.00] (default 1.0)
#   - Neutral default: Color(1.0, 0.0, 0.0, 1.0).
#   - Geometry builders NEVER encode Web material IDs; meshes_3d.gd remaps buckets
#     for WebGL2 via merge_buckets_to_skinned_arrays() / merge_buckets_to_mesh().
# ==============================================================================

const LOD_GHOST := 0
const LOD_WEB := 1
const LOD_HIGH := 2

# Canonical Skeleton3D bone indices (single source of truth locked 1:1 with meshes_3d.gd bone_specs)
const BONE_PELVIS     := 0
const BONE_TORSO      := 1
const BONE_HEAD       := 2
const BONE_SHOULDER_R := 3
const BONE_ELBOW_R    := 4
const BONE_HAND_R     := 5
const BONE_WEAPON     := 6
const BONE_SHOULDER_L := 7
const BONE_ELBOW_L    := 8
const BONE_HAND_L     := 9
const BONE_OFFHAND    := 10
const BONE_HIP_L      := 11
const BONE_KNEE_L     := 12
const BONE_FOOT_L     := 13
const BONE_HIP_R      := 14
const BONE_KNEE_R     := 15
const BONE_FOOT_R     := 16
const BONE_COUNT      := 17

const PHYS_UV_FREQ_PLATE := 3.4
const PHYS_UV_FREQ_MAIL  := 12.5

const COL_DEFAULT := Color(1.0, 0.0, 0.0, 1.0)
const BUCKET_NAMES := ["iron", "trim", "mail", "leather", "cloth", "visor"]


# ==============================================================================
# LOD & Vertex Color Helpers
# ==============================================================================

static func lod_seg(desktop_n: int, web_n: int, lod: int = LOD_HIGH, ghost_n: int = -1) -> int:
	if lod >= LOD_HIGH:
		return maxi(3, desktop_n)
	if lod == LOD_WEB:
		return maxi(3, web_n)
	if ghost_n >= 3:
		return ghost_n
	return maxi(3, int(round(float(web_n) * 0.72)))


static func col_v(ao: float = 1.0, wear: float = 0.0, filigree: float = 0.0, accent: float = 1.0) -> Color:
	return Color(
		clampf(ao, 0.25, 1.0),
		clampf(wear, 0.0, 1.0),
		clampf(filigree, 0.0, 1.0),
		clampf(accent, 0.0, 1.0)
	)


static func ortho_frame_from_up(up_in: Vector3, ref_hint: Vector3 = Vector3.ZERO) -> Array[Vector3]:
	# Returns right-handed orthonormal [ax_x, ax_y, ax_z] where ax_x.cross(ax_y) == ax_z
	var ax_y := up_in.normalized() if up_in.length_squared() > 1e-10 else Vector3.UP
	var ref := ref_hint
	if ref.length_squared() < 1e-8 or absf(ax_y.dot(ref.normalized())) > 0.96:
		ref = Vector3(0.0, 0.0, 1.0) if absf(ax_y.z) < 0.9 else Vector3(1.0, 0.0, 0.0)
	var ax_x := ax_y.cross(ref).normalized()
	var ax_z := ax_x.cross(ax_y).normalized()
	return [ax_x, ax_y, ax_z]


# ==============================================================================
# Single Source of Truth: Knight Pose, Weapon Frame, Shield Frame, Cuirass Surface
# ==============================================================================

static func knight_pose(is_enemy: bool) -> Dictionary:
	# Preserves exact anchor coordinates & declip_3d envelopes (ankle y == 0.10!)
	if is_enemy:
		return {
			"torso_origin": Vector3(0.0, 0.99, 0.0),
			"hip_l": Vector3(0.03, 0.96, -0.132),
			"hip_r": Vector3(-0.04, 0.96, 0.132),
			"knee_l": Vector3(0.14, 0.51, -0.172),
			"knee_r": Vector3(-0.05, 0.50, 0.180),
			"ankle_l": Vector3(0.10, 0.10, -0.185),
			"ankle_r": Vector3(-0.17, 0.10, 0.195),
			"shld_l": Vector3(0.045, 1.46, -0.282),
			"shld_r": Vector3(-0.025, 1.46, 0.282),
			"elbow_l": Vector3(0.05, 1.17, -0.365),
			"elbow_r": Vector3(-0.06, 1.17, 0.370),
			"wrist_l": Vector3(0.24, 1.09, -0.285),
			"wrist_r": Vector3(0.24, 1.14, 0.300),
			"hand_l": Vector3(0.30, 1.08, -0.245),
			"hand_r": Vector3(0.31, 1.15, 0.280),
			"head_y": 0.055,
			"neck_origin": Vector3(0.02, 1.595, 0.0),
			"cloak_origin": Vector3(-0.14, 1.44, 0.0),
			"bulk": 1.08,
		}
	return {
		"torso_origin": Vector3(0.0, 0.95, 0.0),
		"hip_l": Vector3(0.04, 0.93, -0.115),
		"hip_r": Vector3(-0.04, 0.93, 0.115),
		"knee_l": Vector3(0.17, 0.50, -0.148),
		"knee_r": Vector3(-0.03, 0.49, 0.160),
		"ankle_l": Vector3(0.13, 0.10, -0.158),
		"ankle_r": Vector3(-0.16, 0.10, 0.172),
		"shld_l": Vector3(0.068, 1.41, -0.248),
		"shld_r": Vector3(-0.032, 1.41, 0.252),
		"elbow_l": Vector3(0.05, 1.15, -0.330),
		"elbow_r": Vector3(-0.06, 1.14, 0.338),
		"wrist_l": Vector3(0.25, 1.11, -0.248),
		"wrist_r": Vector3(0.24, 1.09, 0.275),
		"hand_l": Vector3(0.31, 1.12, -0.208),
		"hand_r": Vector3(0.30, 1.10, 0.252),
		"head_y": 0.0,
		"neck_origin": Vector3(0.02, 1.54, 0.0),
		"cloak_origin": Vector3(-0.14, 1.44, 0.0),
		"bulk": 1.0,
	}


static func sword_frame(is_enemy: bool) -> Dictionary:
	# Preserves exact blade_start / blade_len / blade_tip contract for trails & declip_3d
	var pose := knight_pose(is_enemy)
	var origin: Vector3 = pose["hand_r"]
	var dir := (Vector3(0.84, 0.51, -0.18) if is_enemy else Vector3(0.90, 0.40, -0.16)).normalized()
	var up_ref := (Vector3(-0.28, 0.92, 0.26) if is_enemy else Vector3(-0.22, 0.94, 0.25)).normalized()
	var side := dir.cross(up_ref).normalized()
	var blade_up := side.cross(dir).normalized()
	var blade_len := 1.38 if is_enemy else 1.20
	var blade_start := origin + dir * 0.16
	var blade_tip := blade_start + dir * blade_len
	return {
		"origin": origin,
		"dir": dir,
		"up": blade_up,
		"side": side,
		"blade_start": blade_start,
		"blade_len": blade_len,
		"blade_tip": blade_tip,
	}


static func shield_frame(is_enemy: bool) -> Dictionary:
	# Exact 1:1 Gothic Heater Shield frame matching demo3d.gd & declip_3d.gd constants
	var sc := 1.08 if is_enemy else 0.94
	var center := Vector3(-0.072, -0.025, -0.118 if is_enemy else -0.105)
	var sh_out := Vector3(0.42, 0.05, -0.905).normalized()
	var up_raw := Vector3(0.04, 1.0, 0.04)
	var sh_up := (up_raw - sh_out * sh_out.dot(up_raw)).normalized()
	# Right-handed frame (ax_x = sh_out, ax_y = sh_up, ax_z = sh_lat = sh_out x sh_up)
	var sh_lat := sh_out.cross(sh_up).normalized()
	return {
		"center": center,
		"out": sh_out,
		"up": sh_up,
		"lat": sh_lat,
		"half_h": 0.365 * sc,
		"width": 0.455 * sc,
		"thick": 0.026 * sc,
		"curve_d": 0.058 * sc,
		"keel": 0.024 * sc,
		"scale": sc,
	}


static func shield_half_width(v: float, full_w: float) -> float:
	# Authentic Gothic heater contour: sharp pointed bottom tip swelling into broad upper cheeks
	var vc := clampf(v, 0.0, 1.0)
	if vc < 0.22:
		return lerpf(0.055, 0.265, vc / 0.22) * full_w
	elif vc < 0.50:
		return lerpf(0.265, 0.435, (vc - 0.22) / 0.28) * full_w
	elif vc < 0.78:
		return lerpf(0.435, 0.500, (vc - 0.50) / 0.28) * full_w
	elif vc < 0.94:
		return 0.500 * full_w
	return lerpf(0.500, 0.468, (vc - 0.94) / 0.06) * full_w


static func shield_surface_pt(sf: Dictionary, v: float, u_lat: float, out_extra: float = 0.0) -> Vector3:
	var center: Vector3 = sf["center"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var half_h: float = sf["half_h"]
	var full_w: float = sf["width"]
	var thick: float = sf["thick"]
	var curve_d: float = sf["curve_d"]
	var keel: float = sf["keel"]
	var y_loc := lerpf(-half_h * 0.92, half_h, v)
	var hw := shield_half_width(v, full_w)
	var wrap := -curve_d * (u_lat * u_lat)
	var front := thick * 0.55 + keel * (1.0 - absf(u_lat)) + wrap + out_extra
	return center + sh_up * y_loc + sh_lat * (u_lat * hw) + sh_out * front


static func shield_surface_normal(sf: Dictionary, v: float, u_lat: float) -> Vector3:
	var eps := 0.02
	var u0 := clampf(u_lat - eps, -1.0, 1.0)
	var u1 := clampf(u_lat + eps, -1.0, 1.0)
	var v0 := clampf(v - eps, 0.0, 1.0)
	var v1 := clampf(v + eps, 0.0, 1.0)
	var du := shield_surface_pt(sf, v, u1) - shield_surface_pt(sf, v, u0)
	var dv := shield_surface_pt(sf, v1, u_lat) - shield_surface_pt(sf, v0, u_lat)
	var n := dv.cross(du)
	if n.length_squared() < 1e-10:
		return sf["out"]
	n = n.normalized()
	if n.dot(sf["out"] as Vector3) < 0.0:
		n = -n
	return n


static func cuirass_levels(pose: Dictionary) -> Array:
	var bulk: float = pose["bulk"]
	var hy: float = pose["head_y"] * 0.55
	return [
		# [y, x_off, rx, rz, keel, flute]
		[0.95 + hy * 0.2, 0.005, 0.136 * bulk, 0.170 * bulk, 0.016, 0.004],
		[1.06 + hy * 0.4, 0.012, 0.150 * bulk, 0.192 * bulk, 0.030, 0.008],
		[1.19 + hy * 0.6, 0.018, 0.176 * bulk, 0.234 * bulk, 0.046, 0.011],
		[1.31 + hy * 0.7, 0.018, 0.190 * bulk, 0.264 * bulk, 0.054, 0.012],
		[1.42 + hy * 0.8, 0.010, 0.168 * bulk, 0.264 * bulk, 0.036, 0.008],
		[1.49 + hy * 0.9, 0.008, 0.120 * bulk, 0.166 * bulk, 0.014, 0.003],
	]


static func cuirass_front_pt(level_idx: int, ang: float, pose: Dictionary) -> Vector3:
	var levels := cuirass_levels(pose)
	var lv: Array = levels[clampi(level_idx, 0, levels.size() - 1)]
	return _eval_cuirass_lv(lv, ang, 0.0)


static func cuirass_point(v_norm: float, ang: float, pose: Dictionary, extra_out: float = 0.0) -> Vector3:
	# Smoothly interpolates cuirass_levels(pose) at continuous height v_norm in [0..1]
	var levels := cuirass_levels(pose)
	var n := levels.size()
	var f := clampf(v_norm, 0.0, 1.0) * float(n - 1)
	var i0 := clampi(int(floor(f)), 0, n - 1)
	var i1 := mini(n - 1, i0 + 1)
	var t := f - float(i0)
	var a: Array = levels[i0]
	var b: Array = levels[i1]
	var lv := [
		lerpf(float(a[0]), float(b[0]), t),
		lerpf(float(a[1]), float(b[1]), t),
		lerpf(float(a[2]), float(b[2]), t),
		lerpf(float(a[3]), float(b[3]), t),
		lerpf(float(a[4]), float(b[4]), t),
		lerpf(float(a[5]), float(b[5]), t),
	]
	return _eval_cuirass_lv(lv, ang, extra_out)


static func _eval_cuirass_lv(lv: Array, ang: float, extra_out: float) -> Vector3:
	var y: float = lv[0]
	var x_off: float = lv[1]
	var rx: float = lv[2] + extra_out
	var rz: float = lv[3] + extra_out
	var keel: float = lv[4]
	var flute: float = lv[5]
	var ca := cos(ang)
	var sa := sin(ang)
	var front := maxf(0.0, ca)
	var back := maxf(0.0, -ca)
	var ridge := pow(front, 2.8) * keel
	var groove := sin(ang * 6.0) * flute * (0.3 + 0.7 * front)
	var x := x_off + ca * rx + ridge - back * 0.018 + ca * groove
	var z := sa * rz * (1.0 - 0.08 * back) + sa * groove
	return Vector3(x, y, z)


# ==============================================================================
# GeoBuckets Container & Skinning / Mesh Builders
# ==============================================================================

static func make_bucket() -> Dictionary:
	return {
		"v": PackedVector3Array(),
		"n": PackedVector3Array(),
		"uv": PackedVector2Array(),
		"col": PackedColorArray(),
		"idx": PackedInt32Array(),
		"b1": PackedInt32Array(),
		"w0": PackedFloat32Array(),
	}


static func make_buckets() -> Dictionary:
	return {
		"iron": make_bucket(),
		"trim": make_bucket(),
		"mail": make_bucket(),
		"leather": make_bucket(),
		"cloth": make_bucket(),
		"visor": make_bucket(),
	}


static func _ensure_soft_skin_arrays(b: Dictionary) -> void:
	var vc := (b["v"] as PackedVector3Array).size()
	var b1: PackedInt32Array = b["b1"]
	var w0: PackedFloat32Array = b["w0"]
	var old_n := b1.size()
	if old_n < vc:
		b1.resize(vc)
		w0.resize(vc)
		for i in range(old_n, vc):
			b1[i] = 0
			w0[i] = 1.0
		b["b1"] = b1
		b["w0"] = w0


static func set_soft_skin_range(
	b: Dictionary,
	v_start: int,
	v_end: int,
	bone1_idx: int,
	primary_weight: float
) -> void:
	if bone1_idx < 0 or bone1_idx >= BONE_COUNT:
		push_error("knight_geo_utils_3d: invalid bone1_idx %d (must be in 0..%d)" % [bone1_idx, BONE_COUNT - 1])
		return
	var vc := (b["v"] as PackedVector3Array).size()
	var s := clampi(v_start, 0, vc)
	var e := clampi(v_end, s, vc)
	if s >= e:
		return
	_ensure_soft_skin_arrays(b)
	var b1: PackedInt32Array = b["b1"]
	var w0: PackedFloat32Array = b["w0"]
	var w := clampf(primary_weight, 0.0, 1.0)
	for i in range(s, e):
		b1[i] = bone1_idx
		w0[i] = w
	b["b1"] = b1
	b["w0"] = w0


static func set_soft_skin_vertex(
	b: Dictionary,
	vi: int,
	bone1_idx: int,
	primary_weight: float
) -> void:
	if bone1_idx < 0 or bone1_idx >= BONE_COUNT:
		push_error("knight_geo_utils_3d: invalid bone1_idx %d (must be in 0..%d)" % [bone1_idx, BONE_COUNT - 1])
		return
	var vc := (b["v"] as PackedVector3Array).size()
	if vi < 0 or vi >= vc:
		return
	_ensure_soft_skin_arrays(b)
	var b1: PackedInt32Array = b["b1"]
	var w0: PackedFloat32Array = b["w0"]
	b1[vi] = bone1_idx
	w0[vi] = clampf(primary_weight, 0.0, 1.0)
	b["b1"] = b1
	b["w0"] = w0


static func offset_verts(verts: PackedVector3Array, delta: Vector3) -> void:
	if delta == Vector3.ZERO:
		return
	for i in verts.size():
		verts[i] += delta


static func offset_bucket(b: Dictionary, delta: Vector3) -> void:
	if delta == Vector3.ZERO:
		return
	var v: PackedVector3Array = b["v"]
	for i in v.size():
		v[i] += delta
	b["v"] = v


static func append_bucket(dst: Dictionary, src: Dictionary, offset: Vector3 = Vector3.ZERO) -> void:
	var sv: PackedVector3Array = src["v"]
	var svc := sv.size()
	if svc == 0:
		return
	var sn: PackedVector3Array = src["n"]
	var suv: PackedVector2Array = src["uv"]
	var scol: PackedColorArray = src["col"]
	var sidx: PackedInt32Array = src["idx"]
	var sb1: PackedInt32Array = src["b1"]
	var sw0: PackedFloat32Array = src["w0"]

	var dv: PackedVector3Array = dst["v"]
	var dn: PackedVector3Array = dst["n"]
	var duv: PackedVector2Array = dst["uv"]
	var dcol: PackedColorArray = dst["col"]
	var didx: PackedInt32Array = dst["idx"]
	var base_v := dv.size()

	var dst_has_soft := (dst["b1"] as PackedInt32Array).size() > 0
	var src_has_soft := sb1.size() > 0

	dv.resize(base_v + svc)
	dn.resize(base_v + svc)
	duv.resize(base_v + svc)
	dcol.resize(base_v + svc)
	var has_scol := scol.size() == svc
	var do_off := offset != Vector3.ZERO
	for i in svc:
		dv[base_v + i] = (sv[i] + offset) if do_off else sv[i]
		dn[base_v + i] = sn[i]
		duv[base_v + i] = suv[i]
		dcol[base_v + i] = scol[i] if has_scol else COL_DEFAULT

	var base_i := didx.size()
	var sic := sidx.size()
	didx.resize(base_i + sic)
	for i in sic:
		didx[base_i + i] = base_v + sidx[i]

	dst["v"] = dv
	dst["n"] = dn
	dst["uv"] = duv
	dst["col"] = dcol
	dst["idx"] = didx

	if dst_has_soft or src_has_soft:
		_ensure_soft_skin_arrays(dst)
		var db1: PackedInt32Array = dst["b1"]
		var dw0: PackedFloat32Array = dst["w0"]
		var s_len := sb1.size()
		for i in svc:
			if i < s_len:
				db1[base_v + i] = sb1[i]
				dw0[base_v + i] = sw0[i]
			else:
				db1[base_v + i] = 0
				dw0[base_v + i] = 1.0
		dst["b1"] = db1
		dst["w0"] = dw0


static func _phys_uv_freq_for_tag(tag_key: String) -> float:
	if tag_key == "iron" or tag_key == "trim":
		return PHYS_UV_FREQ_PLATE
	if tag_key == "mail":
		return PHYS_UV_FREQ_MAIL
	return 0.0


static func normalize_physical_uvs(
	sv: PackedVector3Array,
	suv: PackedVector2Array,
	sidx: PackedInt32Array,
	tiles_per_meter: float
) -> PackedVector2Array:
	# Re-scales per-island UVs to uniform physical rest-pose meters * tiles_per_meter.
	# Eliminates horizontal stretching on gorgets/faulds/lames/mail sleeves, guarantees
	# ZERO post-skinning texture swimming or 45-deg triplanar pops, and aligns 1:1 with
	# compute_tangents() for exact tangent-space normal mapping on Desktop & WebGL2!
	var svc := sv.size()
	if svc == 0 or tiles_per_meter <= 0.0 or suv.size() != svc:
		return suv

	var parent := PackedInt32Array()
	parent.resize(svc)
	for i in svc:
		parent[i] = i

	var ic := sidx.size()
	var ti := 0
	while ti + 2 < ic:
		var a := sidx[ti]
		var b := sidx[ti + 1]
		var c := sidx[ti + 2]
		while parent[a] != a:
			parent[a] = parent[parent[a]]
			a = parent[a]
		while parent[b] != b:
			parent[b] = parent[parent[b]]
			b = parent[b]
		if a != b:
			parent[b] = a
		while parent[c] != c:
			parent[c] = parent[parent[c]]
			c = parent[c]
		if a != c:
			parent[c] = a
		ti += 3

	for i in svc:
		var r := i
		while parent[r] != r:
			r = parent[r]
		parent[i] = r

	var sum_u := PackedFloat32Array(); sum_u.resize(svc)
	var sum_v := PackedFloat32Array(); sum_v.resize(svc)
	var sum_a := PackedFloat32Array(); sum_a.resize(svc)
	var min_u := PackedFloat32Array(); min_u.resize(svc)
	var max_u := PackedFloat32Array(); max_u.resize(svc)
	for i in svc:
		min_u[i] = 1e9
		max_u[i] = -1e9

	for i in svc:
		var r := parent[i]
		var ux := suv[i].x
		if ux < min_u[r]:
			min_u[r] = ux
		if ux > max_u[r]:
			max_u[r] = ux

	ti = 0
	while ti + 2 < ic:
		var i0 := sidx[ti]
		var i1 := sidx[ti + 1]
		var i2 := sidx[ti + 2]
		var e1 := sv[i1] - sv[i0]
		var e2 := sv[i2] - sv[i0]
		var area := e1.cross(e2).length() * 0.5
		if area > 1e-10:
			var w0 := suv[i0]
			var w1 := suv[i1]
			var w2 := suv[i2]
			var du1 := w1.x - w0.x
			var dv1 := w1.y - w0.y
			var du2 := w2.x - w0.x
			var dv2 := w2.y - w0.y
			var det := du1 * dv2 - du2 * dv1
			if absf(det) > 1e-8:
				var inv_d := 1.0 / det
				var lu := (e1 * dv2 - e2 * dv1).length() * absf(inv_d)
				var lv := (e2 * du1 - e1 * du2).length() * absf(inv_d)
				if is_finite(lu) and is_finite(lv) and lu < 20.0 and lv < 20.0:
					var r := parent[i0]
					sum_u[r] += lu * area
					sum_v[r] += lv * area
					sum_a[r] += area
		ti += 3

	var scale_u := PackedFloat32Array(); scale_u.resize(svc)
	var scale_v := PackedFloat32Array(); scale_v.resize(svc)
	for i in svc:
		if parent[i] != i:
			continue
		var a_tot := sum_a[i]
		if a_tot > 1e-10:
			var raw_su := (sum_u[i] / a_tot) * tiles_per_meter
			var raw_sv := (sum_v[i] / a_tot) * tiles_per_meter
			# Snap periodic [0..1] U-wrapped rings/lofts to an exact integer tile count for 100% seamless wrap
			var u_wraps := min_u[i] >= -0.02 and min_u[i] <= 0.02 and max_u[i] >= 0.98 and max_u[i] <= 1.02
			scale_u[i] = maxf(1.0, round(clampf(raw_su, 0.5, 24.0))) if u_wraps else clampf(raw_su, 0.25, 24.0)
			scale_v[i] = clampf(raw_sv, 0.08, 24.0)
		else:
			scale_u[i] = 1.0
			scale_v[i] = 1.0

	var out := PackedVector2Array()
	out.resize(svc)
	for i in svc:
		var r := parent[i]
		out[i] = Vector2(suv[i].x * scale_u[r], suv[i].y * scale_v[r])
	return out


static func build_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	with_tangents: bool = false,
	colors: PackedColorArray = PackedColorArray(),
	uv2s: PackedVector2Array = PackedVector2Array()
) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	if uv2s.size() == verts.size() and verts.size() > 0:
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	if colors.size() == verts.size() and verts.size() > 0:
		arrays[Mesh.ARRAY_COLOR] = colors
	if with_tangents and verts.size() > 0:
		arrays[Mesh.ARRAY_TANGENT] = compute_tangents(verts, norms, uvs, indices)
	var mesh := ArrayMesh.new()
	if verts.size() > 0 and indices.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func build_bucket_mesh(
	b: Dictionary,
	offset: Vector3 = Vector3.ZERO,
	with_tangents: bool = true,
	with_colors: bool = true,
	phys_uv_freq: float = 0.0
) -> ArrayMesh:
	var v: PackedVector3Array = b["v"]
	if v.is_empty():
		return ArrayMesh.new()
	var v_out := v.duplicate() if offset != Vector3.ZERO else v
	if offset != Vector3.ZERO:
		offset_verts(v_out, offset)
	var uv_out: PackedVector2Array = (
		normalize_physical_uvs(v, b["uv"], b["idx"], phys_uv_freq)
		if phys_uv_freq > 0.0 else b["uv"]
	)
	var uv2_out := PackedVector2Array()
	uv2_out.resize(v_out.size())
	for i in v_out.size():
		uv2_out[i] = Vector2(v_out[i].y, 0.0)
	var col_out: PackedColorArray = b["col"] if with_colors else PackedColorArray()
	return build_mesh(v_out, b["n"], uv_out, b["idx"], with_tangents, col_out, uv2_out)


static func merge_buckets_to_mesh(
	entries: Array,
	web_tag_map: Dictionary = {},
	offset: Vector3 = Vector3.ZERO,
	with_tangents: bool = true,
	weapon_alpha_mode: bool = false
) -> ArrayMesh:
	# entries: Array of [bucket: Dictionary, tag_key: String]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var use_web_tags := not web_tag_map.is_empty()
	var do_off := offset != Vector3.ZERO

	for entry in entries:
		var src: Dictionary = entry[0]
		var tag_key: String = str(entry[1]) if entry.size() >= 2 else "iron"
		var sv: PackedVector3Array = src["v"]
		var svc := sv.size()
		if svc == 0:
			continue
		var sn: PackedVector3Array = src["n"]
		var sidx: PackedInt32Array = src["idx"]
		var phys_freq := 0.0 if weapon_alpha_mode else _phys_uv_freq_for_tag(tag_key)
		var suv: PackedVector2Array = (
			normalize_physical_uvs(sv, src["uv"], sidx, phys_freq)
			if phys_freq > 0.0 else src["uv"]
		)
		var scol: PackedColorArray = src["col"]
		var has_scol := scol.size() == svc

		var base_v := verts.size()
		verts.resize(base_v + svc)
		norms.resize(base_v + svc)
		uvs.resize(base_v + svc)
		uv2s.resize(base_v + svc)
		colors.resize(base_v + svc)

		var tag_c: Color = web_tag_map.get(tag_key, Color(0.0, 0.0, 0.0, 1.0)) if use_web_tags else COL_DEFAULT
		var wp_a := 1.0 if tag_key == "blade" else 0.0

		for i in svc:
			var vp := (sv[i] + offset) if do_off else sv[i]
			verts[base_v + i] = vp
			norms[base_v + i] = sn[i]
			uvs[base_v + i] = suv[i]
			uv2s[base_v + i] = Vector2(vp.y, 0.0)
			var c_in := scol[i] if has_scol else COL_DEFAULT
			if weapon_alpha_mode:
				colors[base_v + i] = Color(c_in.r, c_in.g, c_in.b, wp_a)
			elif use_web_tags:
				colors[base_v + i] = Color(tag_c.r, tag_c.g, tag_c.b, clampf(c_in.r, 0.3, 1.0))
			else:
				colors[base_v + i] = c_in

		var base_i := indices.size()
		var sic := sidx.size()
		indices.resize(base_i + sic)
		for i in sic:
			indices[base_i + i] = base_v + sidx[i]

	return build_mesh(verts, norms, uvs, indices, with_tangents, colors, uv2s)


static func merge_buckets_to_skinned_arrays(
	entries: Array,
	web_tag_map: Dictionary = {},
	with_tangents: bool = true
) -> ArrayMesh:
	# entries: Array of [bucket: Dictionary, bone_idx: int, tag_key: String]
	# Supports rigid 1-bone AND soft 2-bone skinning (via bucket["b1"] / bucket["w0"]).
	# Encodes rest-pose height in UV2.x and world-scale physical UVs for iron/trim/mail!
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var use_web_tags := not web_tag_map.is_empty()

	for entry in entries:
		var src: Dictionary = entry[0]
		var bone_idx: int = int(entry[1])
		var tag_key: String = str(entry[2]) if entry.size() >= 3 else "iron"
		var sv: PackedVector3Array = src["v"]
		var svc := sv.size()
		if svc == 0:
			continue
		var sn: PackedVector3Array = src["n"]
		var sidx: PackedInt32Array = src["idx"]
		var phys_freq := _phys_uv_freq_for_tag(tag_key)
		var suv: PackedVector2Array = (
			normalize_physical_uvs(sv, src["uv"], sidx, phys_freq)
			if phys_freq > 0.0 else src["uv"]
		)
		var scol: PackedColorArray = src["col"]
		var sb1: PackedInt32Array = src["b1"]
		var sw0: PackedFloat32Array = src["w0"]
		var has_scol := scol.size() == svc
		var soft_n := sb1.size()

		var base_v := verts.size()
		verts.resize(base_v + svc)
		norms.resize(base_v + svc)
		uvs.resize(base_v + svc)
		uv2s.resize(base_v + svc)
		colors.resize(base_v + svc)

		var tag_c: Color = web_tag_map.get(tag_key, Color(0.0, 0.0, 0.0, 1.0)) if use_web_tags else COL_DEFAULT
		for i in svc:
			verts[base_v + i] = sv[i]
			norms[base_v + i] = sn[i]
			uvs[base_v + i] = suv[i]
			uv2s[base_v + i] = Vector2(sv[i].y, 0.0)
			var c_in := scol[i] if has_scol else COL_DEFAULT
			if use_web_tags:
				colors[base_v + i] = Color(tag_c.r, tag_c.g, tag_c.b, clampf(c_in.r, 0.3, 1.0))
			else:
				colors[base_v + i] = c_in

		var base_b := bones.size()
		bones.resize(base_b + svc * 4)
		weights.resize(base_b + svc * 4)
		for i in svc:
			var o := base_b + i * 4
			if i < soft_n and sw0[i] < 0.999:
				var w_prim := clampf(sw0[i], 0.0, 1.0)
				bones[o] = bone_idx
				bones[o + 1] = sb1[i]
				bones[o + 2] = 0
				bones[o + 3] = 0
				weights[o] = w_prim
				weights[o + 1] = 1.0 - w_prim
				weights[o + 2] = 0.0
				weights[o + 3] = 0.0
			else:
				bones[o] = bone_idx
				bones[o + 1] = 0
				bones[o + 2] = 0
				bones[o + 3] = 0
				weights[o] = 1.0
				weights[o + 1] = 0.0
				weights[o + 2] = 0.0
				weights[o + 3] = 0.0

		var base_i := indices.size()
		var sic := sidx.size()
		indices.resize(base_i + sic)
		for i in sic:
			indices[base_i + i] = base_v + sidx[i]

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	if with_tangents and verts.size() > 0:
		arrays[Mesh.ARRAY_TANGENT] = compute_tangents(verts, norms, uvs, indices)
	var mesh := ArrayMesh.new()
	if verts.size() > 0 and indices.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func compute_tangents(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> PackedFloat32Array:
	var n_verts := verts.size()
	var tan1 := PackedVector3Array()
	var tan2 := PackedVector3Array()
	tan1.resize(n_verts)
	tan2.resize(n_verts)
	for i in n_verts:
		tan1[i] = Vector3.ZERO
		tan2[i] = Vector3.ZERO

	var ti := 0
	var ic := indices.size()
	while ti + 2 < ic:
		var i0 := indices[ti]
		var i1 := indices[ti + 1]
		var i2 := indices[ti + 2]
		var v0 := verts[i0]
		var v1 := verts[i1]
		var v2 := verts[i2]
		var w0 := uvs[i0]
		var w1 := uvs[i1]
		var w2 := uvs[i2]
		var e1 := v1 - v0
		var e2 := v2 - v0
		var du1 := w1.x - w0.x
		var dv1 := w1.y - w0.y
		var du2 := w2.x - w0.x
		var dv2 := w2.y - w0.y
		var det := du1 * dv2 - du2 * dv1
		if absf(det) > 1e-8:
			var inv_d := 1.0 / det
			var sdir := (e1 * dv2 - e2 * dv1) * inv_d
			var tdir := (e2 * du1 - e1 * du2) * inv_d
			tan1[i0] += sdir; tan1[i1] += sdir; tan1[i2] += sdir
			tan2[i0] += tdir; tan2[i1] += tdir; tan2[i2] += tdir
		ti += 3

	var tangents := PackedFloat32Array()
	tangents.resize(n_verts * 4)
	for i in n_verts:
		var n := norms[i]
		var t := tan1[i]
		var t_orth := t - n * n.dot(t)
		var lsq := t_orth.length_squared()
		if lsq > 1e-10:
			t_orth = t_orth / sqrt(lsq)
		else:
			var ref := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
			t_orth = ref.cross(n).normalized()
		var handed := -1.0 if n.cross(t_orth).dot(tan2[i]) < 0.0 else 1.0
		var base := i * 4
		tangents[base] = t_orth.x
		tangents[base + 1] = t_orth.y
		tangents[base + 2] = t_orth.z
		tangents[base + 3] = handed
	return tangents


# ==============================================================================
# Core Ring & Triangle Primitives (100% CW Outward, Zero Degenerate Tris)
# ==============================================================================

static func ellipse_ring(
	center: Vector3,
	ax_x: Vector3,
	ax_z: Vector3,
	rx: float,
	rz: float,
	sides: int,
	phase: float = 0.0
) -> PackedVector3Array:
	var ring := PackedVector3Array()
	ring.resize(sides)
	var step := TAU / float(sides)
	for i in sides:
		var ang := phase + float(i) * step
		ring[i] = center + ax_x * (cos(ang) * rx) + ax_z * (sin(ang) * rz)
	return ring


static func ring_centroid(ring: PackedVector3Array) -> Vector3:
	var s := Vector3.ZERO
	for p in ring:
		s += p
	return s / float(maxi(1, ring.size()))


static func push_flat_tri(
	b: Dictionary,
	a: Vector3,
	b_pt: Vector3,
	c: Vector3,
	ua: Vector2,
	ub: Vector2,
	uc: Vector2,
	ca: Color = COL_DEFAULT,
	cb: Color = COL_DEFAULT,
	cc: Color = COL_DEFAULT
) -> void:
	# Godot 4 front-face winding is CW; outward normal is (c - a).cross(b - a).
	var n := (c - a).cross(b_pt - a)
	var lsq := n.length_squared()
	if lsq < 1e-12:
		return
	n = n / sqrt(lsq)
	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]
	var idx := verts.size()
	verts.append(a); verts.append(b_pt); verts.append(c)
	norms.append(n); norms.append(n); norms.append(n)
	uvs.append(ua); uvs.append(ub); uvs.append(uc)
	cols.append(ca); cols.append(cb); cols.append(cc)
	indices.append(idx); indices.append(idx + 1); indices.append(idx + 2)
	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols; b["idx"] = indices


static func push_flat_quad(
	b: Dictionary,
	a: Vector3,
	b_pt: Vector3,
	c: Vector3,
	d: Vector3,
	ua: Vector2,
	ub: Vector2,
	uc: Vector2,
	ud: Vector2,
	col: Color = COL_DEFAULT
) -> void:
	# Compact 4-vertex indexed flat quad (CW outward: (c - a).cross(b - a))
	var n1 := (c - a).cross(b_pt - a)
	var n2 := (d - a).cross(c - a)
	var n := n1 + n2
	var lsq := n.length_squared()
	if lsq < 1e-12:
		return
	n = n / sqrt(lsq)
	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]
	var idx := verts.size()
	verts.append(a); verts.append(b_pt); verts.append(c); verts.append(d)
	norms.append(n); norms.append(n); norms.append(n); norms.append(n)
	uvs.append(ua); uvs.append(ub); uvs.append(uc); uvs.append(ud)
	cols.append(col); cols.append(col); cols.append(col); cols.append(col)
	if n1.length_squared() > 1e-12:
		indices.append(idx); indices.append(idx + 1); indices.append(idx + 2)
	if n2.length_squared() > 1e-12:
		indices.append(idx); indices.append(idx + 2); indices.append(idx + 3)
	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols; b["idx"] = indices


static func _append_cap_fan(
	b: Dictionary,
	ring: PackedVector3Array,
	apex: Vector3,
	v_ring: float,
	v_apex: float,
	is_top: bool,
	ring_col_fn: PackedColorArray,
	apex_col: Color
) -> void:
	# Indexed cap fan (only sides+1 verts for flat cap, or flat facets for pointed apexes!)
	var sides := ring.size()
	if sides < 3:
		return
	var centroid := ring_centroid(ring)
	var is_pointed := apex.distance_squared_to(centroid) > 1e-6

	if is_pointed:
		# Pointed cone/pyramidal apex needs per-face normals so facets catch crisp glints
		for i in sides:
			var j := (i + 1) % sides
			var u0 := float(i) / float(sides)
			var u1 := float(i + 1) / float(sides)
			var ci := ring_col_fn[i] if i < ring_col_fn.size() else apex_col
			var cj := ring_col_fn[j] if j < ring_col_fn.size() else apex_col
			if is_top:
				push_flat_tri(b, apex, ring[i], ring[j],
					Vector2(0.5 * (u0 + u1), v_apex), Vector2(u0, v_ring), Vector2(u1, v_ring),
					apex_col, ci, cj)
			else:
				push_flat_tri(b, apex, ring[j], ring[i],
					Vector2(0.5 * (u0 + u1), v_apex), Vector2(u1, v_ring), Vector2(u0, v_ring),
					apex_col, cj, ci)
		return

	# Flat cap: compute single cap normal and share all sides+1 vertices!
	var n_acc := Vector3.ZERO
	for i in sides:
		var j := (i + 1) % sides
		if is_top:
			n_acc += (ring[j] - apex).cross(ring[i] - apex)
		else:
			n_acc += (ring[i] - apex).cross(ring[j] - apex)
	var lsq := n_acc.length_squared()
	if lsq < 1e-12:
		return
	var cap_n := n_acc / sqrt(lsq)

	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]
	var c_idx := verts.size()
	verts.resize(c_idx + sides + 1)
	norms.resize(c_idx + sides + 1)
	uvs.resize(c_idx + sides + 1)
	cols.resize(c_idx + sides + 1)

	verts[c_idx] = apex
	norms[c_idx] = cap_n
	uvs[c_idx] = Vector2(0.5, v_apex)
	cols[c_idx] = apex_col
	for i in sides:
		var vi := c_idx + 1 + i
		verts[vi] = ring[i]
		norms[vi] = cap_n
		uvs[vi] = Vector2(float(i) / float(sides), v_ring)
		cols[vi] = ring_col_fn[i] if i < ring_col_fn.size() else apex_col

	for i in sides:
		var j := (i + 1) % sides
		var vi := c_idx + 1 + i
		var vj := c_idx + 1 + j
		var area_v := (ring[j] - apex).cross(ring[i] - apex)
		if area_v.length_squared() < 1e-12:
			continue
		if is_top:
			indices.append(c_idx); indices.append(vi); indices.append(vj)
		else:
			indices.append(c_idx); indices.append(vj); indices.append(vi)

	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols; b["idx"] = indices


static func append_loft(
	b: Dictionary,
	rings: Array,
	uv_vs: Array,
	smooth: bool = true,
	cap_bot: bool = true,
	cap_top: bool = true,
	bot_apex = null,
	top_apex = null,
	base_col: Color = COL_DEFAULT,
	ring_cols: Array = [],
	per_vert_cols: Array = []
) -> void:
	var ring_count := rings.size()
	if ring_count < 2:
		return
	var first_ring: PackedVector3Array = rings[0]
	var sides := first_ring.size()
	if sides < 3:
		return

	var has_pvc := per_vert_cols.size() == ring_count
	var has_rc := ring_cols.size() == ring_count

	if smooth:
		var verts: PackedVector3Array = b["v"]
		var norms: PackedVector3Array = b["n"]
		var uvs: PackedVector2Array = b["uv"]
		var cols: PackedColorArray = b["col"]
		var indices: PackedInt32Array = b["idx"]
		var v_start := verts.size()
		var stride := sides + 1
		var v_total := ring_count * stride
		verts.resize(v_start + v_total)
		norms.resize(v_start + v_total)
		uvs.resize(v_start + v_total)
		cols.resize(v_start + v_total)

		for r in ring_count:
			var ring: PackedVector3Array = rings[r]
			var vv := float(uv_vs[r])
			var r_col: Color = ring_cols[r] if has_rc else base_col
			var r_pvc: PackedColorArray = per_vert_cols[r] if has_pvc else PackedColorArray()
			var row_off := v_start + r * stride
			for i in stride:
				var idx := i % sides
				verts[row_off + i] = ring[idx]
				norms[row_off + i] = Vector3.UP
				uvs[row_off + i] = Vector2(float(i) / float(sides), vv)
				cols[row_off + i] = r_pvc[idx] if (has_pvc and idx < r_pvc.size()) else r_col

		var tri_start := indices.size()
		for r in range(ring_count - 1):
			var row0 := v_start + r * stride
			var row1 := v_start + (r + 1) * stride
			for i in sides:
				var a := row0 + i
				var b_i := row0 + i + 1
				var c := row1 + i
				var d := row1 + i + 1
				if (verts[c] - verts[a]).cross(verts[b_i] - verts[a]).length_squared() > 1e-12:
					indices.append(a); indices.append(b_i); indices.append(c)
				if (verts[c] - verts[b_i]).cross(verts[d] - verts[b_i]).length_squared() > 1e-12:
					indices.append(b_i); indices.append(d); indices.append(c)

		# Smooth area-weighted CW vertex normals with clean wrap-around seam merge
		var acc := PackedVector3Array()
		acc.resize(v_total)
		for k in v_total:
			acc[k] = Vector3.ZERO
		var t := tri_start
		var ic := indices.size()
		while t + 2 < ic:
			var i0 := indices[t]
			var i1 := indices[t + 1]
			var i2 := indices[t + 2]
			var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
			acc[i0 - v_start] += fn
			acc[i1 - v_start] += fn
			acc[i2 - v_start] += fn
			t += 3
		for r in ring_count:
			var s0 := r * stride
			var s1 := s0 + sides
			var merged := acc[s0] + acc[s1]
			acc[s0] = merged
			acc[s1] = merged
		for k in v_total:
			var n := acc[k]
			norms[v_start + k] = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP

		b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols; b["idx"] = indices
	else:
		# Flat-faceted loft using compact 4-vertex quads (4 verts per quad instead of 6 -> 33% fewer verts)
		for r in range(ring_count - 1):
			var r0: PackedVector3Array = rings[r]
			var r1: PackedVector3Array = rings[r + 1]
			var v0 := float(uv_vs[r])
			var v1 := float(uv_vs[r + 1])
			var c0_r: Color = ring_cols[r] if has_rc else base_col
			var c1_r: Color = ring_cols[r + 1] if has_rc else base_col
			var pvc0: PackedColorArray = per_vert_cols[r] if has_pvc else PackedColorArray()
			var pvc1: PackedColorArray = per_vert_cols[r + 1] if has_pvc else PackedColorArray()
			for i in sides:
				var j := (i + 1) % sides
				var u0 := float(i) / float(sides)
				var u1 := float(i + 1) / float(sides)
				var col_q := c0_r.lerp(c1_r, 0.5)
				if has_pvc and i < pvc0.size() and j < pvc0.size() and i < pvc1.size() and j < pvc1.size():
					col_q = (pvc0[i] + pvc0[j] + pvc1[i] + pvc1[j]) * 0.25
				push_flat_quad(b, r0[i], r0[j], r1[j], r1[i],
					Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), col_q)

	if cap_bot:
		var r_bot: PackedVector3Array = rings[0]
		var c_bot: Vector3 = bot_apex if bot_apex is Vector3 else ring_centroid(r_bot)
		var bot_rc: PackedColorArray = per_vert_cols[0] if has_pvc else PackedColorArray()
		var bot_c: Color = ring_cols[0] if has_rc else base_col
		_append_cap_fan(b, r_bot, c_bot, float(uv_vs[0]), 0.0, false, bot_rc, bot_c)

	if cap_top:
		var r_top: PackedVector3Array = rings[ring_count - 1]
		var c_top: Vector3 = top_apex if top_apex is Vector3 else ring_centroid(r_top)
		var top_rc: PackedColorArray = per_vert_cols[ring_count - 1] if has_pvc else PackedColorArray()
		var top_c: Color = ring_cols[ring_count - 1] if has_rc else base_col
		_append_cap_fan(b, r_top, c_top, float(uv_vs[ring_count - 1]), 1.0, true, top_rc, top_c)


# ==============================================================================
# High-Craft Sculpted Armor & Ornament Primitives
# ==============================================================================

static func append_curved_plate(
	b: Dictionary,
	grid: Array,
	thickness: float = 0.012,
	bevel: float = 0.003,
	roll_lip: float = 0.0,
	outer_col: Color = Color(0.95, 0.14, 0.0, 1.0),
	rim_col: Color = Color(0.86, 0.72, 0.22, 1.0),
	inner_col: Color = Color(0.42, 0.0, 0.0, 1.0),
	flip_normal: bool = false
) -> void:
	# Builds a watertight, physically thick curved armor plate from a 2D grid[r][c] of Vector3.
	# Outward normal is along (d_r).cross(d_c) (unless flip_normal=true).
	# Includes smooth outer face, darkened inner backing face, and crisp beveled perimeter rim.
	var n_r := grid.size()
	if n_r < 2:
		return
	var n_c := (grid[0] as PackedVector3Array).size()
	if n_c < 2:
		return

	# 1. Estimate smooth outward normal at every grid vertex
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
			var dr := row_p[c] - row_m[c]
			var dc := row_cur[cp] - row_cur[cm]
			var nn := dr.cross(dc)
			if flip_normal:
				nn = -nn
			row_n[c] = nn.normalized() if nn.length_squared() > 1e-10 else Vector3.UP
		g_norms.append(row_n)

	# 2. Build outer & inner vertex grids (with optional rolled lower lip & perimeter bevel)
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
		var lip_off := 0.0
		if absf(roll_lip) > 1e-5:
			if r == 0:
				lip_off = roll_lip
			elif r == 1:
				lip_off = roll_lip * 0.25
		for c in n_c:
			var p := row_cur[c]
			var nn := nrow_cur[c]
			var bev_in := Vector3.ZERO
			if bevel > 1e-5 and (r == 0 or r == n_r - 1 or c == 0 or c == n_c - 1):
				var dr_in := Vector3.ZERO
				if r == 0:
					dr_in = ((grid[1] as PackedVector3Array)[c] - p)
				elif r == n_r - 1:
					dr_in = ((grid[n_r - 2] as PackedVector3Array)[c] - p)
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
	var i_base := o_base + count
	verts.resize(o_base + count * 2)
	norms.resize(o_base + count * 2)
	uvs.resize(o_base + count * 2)
	cols.resize(o_base + count * 2)

	var inv_r := 1.0 / float(n_r - 1)
	var inv_c := 1.0 / float(n_c - 1)
	for r in n_r:
		var orow: PackedVector3Array = outer_pts[r]
		var irow: PackedVector3Array = inner_pts[r]
		var nrow: PackedVector3Array = g_norms[r]
		var vv := float(r) * inv_r
		var is_r_edge := (r == 0 or r == n_r - 1)
		for c in n_c:
			var k := r * n_c + c
			var uu := float(c) * inv_c
			var is_edge := is_r_edge or (c == 0 or c == n_c - 1)
			verts[o_base + k] = orow[c]
			norms[o_base + k] = nrow[c]
			uvs[o_base + k] = Vector2(uu, vv)
			cols[o_base + k] = rim_col if is_edge else outer_col

			verts[i_base + k] = irow[c]
			norms[i_base + k] = -nrow[c]
			uvs[i_base + k] = Vector2(uu, vv)
			cols[i_base + k] = inner_col

	# Emit outer & inner face indices (respecting flip_normal)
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
			if not flip_normal:
				indices.append(oa); indices.append(ob); indices.append(oc)
				indices.append(ob); indices.append(od); indices.append(oc)
				indices.append(ia); indices.append(ic); indices.append(ib)
				indices.append(ib); indices.append(ic); indices.append(id)
			else:
				indices.append(oa); indices.append(oc); indices.append(ob)
				indices.append(ob); indices.append(oc); indices.append(od)
				indices.append(ia); indices.append(ib); indices.append(ic)
				indices.append(ib); indices.append(id); indices.append(ic)

	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols; b["idx"] = indices

	# 3. Stitch crisp beveled perimeter rim quads (all 4 edges, guaranteed outward!)
	# Bottom rim (r = 0)
	for c in range(n_c - 1):
		var o0: Vector3 = (outer_pts[0] as PackedVector3Array)[c]
		var o1: Vector3 = (outer_pts[0] as PackedVector3Array)[c + 1]
		var i0: Vector3 = (inner_pts[0] as PackedVector3Array)[c]
		var i1: Vector3 = (inner_pts[0] as PackedVector3Array)[c + 1]
		var u0 := float(c) * inv_c
		var u1 := float(c + 1) * inv_c
		if not flip_normal:
			push_flat_quad(b, o0, i0, i1, o1, Vector2(u0, 0.0), Vector2(u0, 0.08), Vector2(u1, 0.08), Vector2(u1, 0.0), rim_col)
		else:
			push_flat_quad(b, o0, o1, i1, i0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.08), Vector2(u0, 0.08), rim_col)

	# Top rim (r = n_r - 1)
	var last_r := n_r - 1
	for c in range(n_c - 1):
		var o0: Vector3 = (outer_pts[last_r] as PackedVector3Array)[c]
		var o1: Vector3 = (outer_pts[last_r] as PackedVector3Array)[c + 1]
		var i0: Vector3 = (inner_pts[last_r] as PackedVector3Array)[c]
		var i1: Vector3 = (inner_pts[last_r] as PackedVector3Array)[c + 1]
		var u0 := float(c) * inv_c
		var u1 := float(c + 1) * inv_c
		if not flip_normal:
			push_flat_quad(b, o0, o1, i1, i0, Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.92), Vector2(u0, 0.92), rim_col)
		else:
			push_flat_quad(b, o0, i0, i1, o1, Vector2(u0, 1.0), Vector2(u0, 0.92), Vector2(u1, 0.92), Vector2(u1, 1.0), rim_col)

	# Left rim (c = 0)
	for r in range(n_r - 1):
		var o0: Vector3 = (outer_pts[r] as PackedVector3Array)[0]
		var o1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[0]
		var i0: Vector3 = (inner_pts[r] as PackedVector3Array)[0]
		var i1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[0]
		var v0 := float(r) * inv_r
		var v1 := float(r + 1) * inv_r
		if not flip_normal:
			push_flat_quad(b, o0, o1, i1, i0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(0.08, v1), Vector2(0.08, v0), rim_col)
		else:
			push_flat_quad(b, o0, i0, i1, o1, Vector2(0.0, v0), Vector2(0.08, v0), Vector2(0.08, v1), Vector2(0.0, v1), rim_col)

	# Right rim (c = n_c - 1)
	var last_c := n_c - 1
	for r in range(n_r - 1):
		var o0: Vector3 = (outer_pts[r] as PackedVector3Array)[last_c]
		var o1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[last_c]
		var i0: Vector3 = (inner_pts[r] as PackedVector3Array)[last_c]
		var i1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[last_c]
		var v0 := float(r) * inv_r
		var v1 := float(r + 1) * inv_r
		if not flip_normal:
			push_flat_quad(b, o0, i0, i1, o1, Vector2(1.0, v0), Vector2(0.92, v0), Vector2(0.92, v1), Vector2(1.0, v1), rim_col)
		else:
			push_flat_quad(b, o0, o1, i1, i0, Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.92, v1), Vector2(0.92, v0), rim_col)


static func append_fluted_tube(
	b: Dictionary,
	p0: Vector3,
	p1: Vector3,
	rx_list: Array,
	rz_list: Array,
	sides: int,
	flute_count: int = 0,
	flute_amp: float = 0.0,
	keel_dir: Vector3 = Vector3.ZERO,
	keel_amp: float = 0.0,
	cap_bot: bool = true,
	cap_top: bool = true,
	base_ao: float = 0.94,
	ridge_wear: float = 0.65
) -> void:
	# Anatomical fluted armor tube with automatic baked crevice AO in flute troughs
	# and burnished edge-wear along flute crests & Gothic keel ridge.
	var diff := p1 - p0
	var seg_len := diff.length()
	if seg_len < 1e-4 or rx_list.size() < 2:
		return
	var frame := ortho_frame_from_up(diff / seg_len)
	var ax_x: Vector3 = frame[0]
	var ax_y: Vector3 = frame[1]
	var ax_z: Vector3 = frame[2]

	# Project keel_dir into local (ax_x, ax_z) plane if provided
	var has_keel := keel_amp > 1e-5 and keel_dir.length_squared() > 1e-8
	var k_local := Vector2.ZERO
	if has_keel:
		var kd := keel_dir - ax_y * ax_y.dot(keel_dir)
		if kd.length_squared() > 1e-8:
			kd = kd.normalized()
			k_local = Vector2(kd.dot(ax_x), kd.dot(ax_z)).normalized()
		else:
			has_keel = false

	var count := rx_list.size()
	var rings: Array = []
	var uv_vs: Array[float] = []
	var per_vert_cols: Array = []
	var step := TAU / float(sides)

	for k in count:
		var t := float(k) / float(count - 1)
		var c := p0.lerp(p1, t)
		var rx := float(rx_list[k])
		var rz := float(rz_list[k])
		var end_fade := sin(t * PI) if (flute_count > 0 or has_keel) else 1.0
		var ring := PackedVector3Array()
		var rcol := PackedColorArray()
		ring.resize(sides)
		rcol.resize(sides)
		for i in sides:
			var ang := float(i) * step
			var ca := cos(ang)
			var sa := sin(ang)
			var flute_val := 0.0
			var wear := 0.08
			var ao := base_ao
			if flute_count > 0 and absf(flute_amp) > 1e-5:
				var f_wave := cos(ang * float(flute_count))
				flute_val = f_wave * flute_amp * (0.25 + 0.75 * end_fade)
				ao = lerpf(base_ao * 0.64, base_ao, f_wave * 0.5 + 0.5)
				wear = maxf(wear, pow(maxf(0.0, f_wave), 2.0) * ridge_wear * (0.3 + 0.7 * end_fade))
			var keel_val := 0.0
			if has_keel:
				var k_dot := maxf(0.0, ca * k_local.x + sa * k_local.y)
				var k_sharp := pow(k_dot, 3.2)
				keel_val = k_sharp * keel_amp * (0.35 + 0.65 * end_fade)
				wear = maxf(wear, k_sharp * maxf(ridge_wear, 0.78))
			# Slightly darken extreme tube ends where joints overlap
			if k == 0 or k == count - 1:
				ao *= 0.84
			var lx := ca * (rx + flute_val) + (k_local.x * keel_val if has_keel else 0.0)
			var lz := sa * (rz + flute_val) + (k_local.y * keel_val if has_keel else 0.0)
			ring[i] = c + ax_x * lx + ax_z * lz
			rcol[i] = col_v(ao, wear, 0.0, 1.0)
		rings.append(ring)
		uv_vs.append(t)
		per_vert_cols.append(rcol)

	append_loft(b, rings, uv_vs, true, cap_bot, cap_top, null, null, COL_DEFAULT, [], per_vert_cols)


static func append_filigree_arch(
	b: Dictionary,
	spine: Array,
	half_w: float,
	half_d: float,
	sides: int = 6,
	col: Color = Color(0.96, 0.75, 0.90, 1.0),
	taper_ends: bool = true
) -> void:
	# Sweeps a smooth beveled molding rib along an arbitrary 3D spline with parallel-transport framing.
	var n := spine.size()
	if n < 2:
		return
	var rings: Array = []
	var uv_vs: Array[float] = []
	var ring_cols: Array = []

	var t0: Vector3 = ((spine[1] as Vector3) - (spine[0] as Vector3))
	if t0.length_squared() < 1e-10:
		return
	var frame := ortho_frame_from_up(t0.normalized())
	var cur_x: Vector3 = frame[0]
	var cur_y: Vector3 = frame[1]
	var cur_z: Vector3 = frame[2]

	for k in n:
		var p: Vector3 = spine[k]
		var prev_p: Vector3 = spine[maxi(0, k - 1)]
		var next_p: Vector3 = spine[mini(n - 1, k + 1)]
		var tang := (next_p - prev_p)
		if tang.length_squared() > 1e-10:
			tang = tang.normalized()
			# Parallel transport previous frame onto new tangent (zero sudden twist flips!)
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
		var tap := (0.48 + 0.52 * sin(frac * PI)) if taper_ends else 1.0
		rings.append(ellipse_ring(p, cur_x, cur_z, half_d * tap, half_w * tap, sides))
		uv_vs.append(frac)
		ring_cols.append(col_v(col.r * (0.85 + 0.15 * tap), col.g, col.b, col.a))

	append_loft(b, rings, uv_vs, true, true, true, null, null, col, ring_cols)


static func append_rivet_row(
	b: Dictionary,
	positions: Array,
	normals: Array,
	radius: float = 0.0055,
	height: float = 0.0042,
	sides: int = 6,
	col: Color = Color(0.98, 0.86, 0.60, 1.0)
) -> void:
	# Batch low-poly domed metallic rivets with darkened base contact ring & polished crown.
	var n := mini(positions.size(), normals.size())
	if n <= 0:
		return
	var base_c := col_v(0.48, 0.15, col.b * 0.4, 1.0)
	var mid_c := col_v(0.88, 0.65, col.b * 0.8, 1.0)
	var top_c := col_v(1.0, 0.92, col.b, 1.0)

	for i in n:
		var p: Vector3 = positions[i]
		var nn: Vector3 = (normals[i] as Vector3)
		if nn.length_squared() < 1e-10:
			continue
		var fr := ortho_frame_from_up(nn.normalized())
		var ax_x: Vector3 = fr[0]
		var ax_y: Vector3 = fr[1]
		var ax_z: Vector3 = fr[2]
		var r0 := ellipse_ring(p - ax_y * (height * 0.12), ax_x, ax_z, radius, radius, sides)
		var r1 := ellipse_ring(p + ax_y * (height * 0.58), ax_x, ax_z, radius * 0.68, radius * 0.68, sides)
		var apex := p + ax_y * height
		append_loft(b, [r0, r1], [0.0, 0.65], true, false, true, null, apex, top_c, [base_c, mid_c])


static func append_chain_links(
	b: Dictionary,
	spine: Array,
	link_len: float = 0.024,
	link_rad: float = 0.009,
	wire_r: float = 0.0028,
	segs: int = 5,
	col: Color = Color(0.88, 0.68, 0.30, 1.0)
) -> void:
	# Interlocking 90-deg alternating 3D oval chain links along a 3D spline
	if spine.size() < 2 or link_len < 0.004:
		return
	# Sample cumulative arc length
	var cum: PackedFloat32Array = PackedFloat32Array([0.0])
	var total_len := 0.0
	for k in range(1, spine.size()):
		total_len += (spine[k] as Vector3).distance_to(spine[k - 1] as Vector3)
		cum.append(total_len)
	if total_len < link_len * 0.5:
		return

	var step_dist := link_len * 0.68
	var n_links := maxi(1, int(floor(total_len / step_dist)))
	var ring_steps := maxi(6, segs + 2)
	var tube_sides := maxi(4, segs)

	for li in n_links:
		var s_dist := (float(li) + 0.5) * (total_len / float(n_links))
		# Locate segment on spline
		var seg_i := 0
		while seg_i < cum.size() - 2 and cum[seg_i + 1] < s_dist:
			seg_i += 1
		var seg_span := maxf(1e-5, cum[seg_i + 1] - cum[seg_i])
		var u := clampf((s_dist - cum[seg_i]) / seg_span, 0.0, 1.0)
		var p0: Vector3 = spine[seg_i]
		var p1: Vector3 = spine[seg_i + 1]
		var center := p0.lerp(p1, u)
		var tang := (p1 - p0).normalized()
		var fr := ortho_frame_from_up(tang)
		var ax_a: Vector3 = fr[0] if (li % 2 == 0) else fr[2]
		var ax_b: Vector3 = fr[2] if (li % 2 == 0) else -fr[0]

		# Build closed oval link torus in (tang, ax_a) plane, thickness along ax_b
		var rx := link_len * 0.5
		var rz := link_rad
		var rings: Array = []
		var uv_vs: Array[float] = []
		for k in range(ring_steps + 1):
			var th := float(k) / float(ring_steps) * TAU
			var cth := cos(th)
			var sth := sin(th)
			var lp := center + tang * (cth * rx) + ax_a * (sth * rz)
			var l_tang := (-tang * (sth * rx) + ax_a * (cth * rz)).normalized()
			var l_out := l_tang.cross(ax_b).normalized()
			# Right-handed frame advancing along l_tang: (ax_b) x (l_tang) == -l_out, so (-l_out) x (l_tang) == -ax_b -> l_out x l_tang == ax_b!
			var l_z := l_out.cross(l_tang).normalized()
			rings.append(ellipse_ring(lp, l_out, l_z, wire_r, wire_r, tube_sides))
			uv_vs.append(float(k) / float(ring_steps))
		append_loft(b, rings, uv_vs, true, false, false, null, null, col)


static func append_buckle(
	b: Dictionary,
	center: Vector3,
	ax_out: Vector3,
	ax_up: Vector3,
	width: float,
	height: float,
	thick: float,
	col: Color = Color(0.96, 0.82, 0.72, 1.0)
) -> void:
	# 3D sculpted Gothic buckle frame (4 beveled outer bars + central prong bar)
	var out_n := ax_out.normalized()
	var up_n := (ax_up - out_n * out_n.dot(ax_up)).normalized()
	if up_n.length_squared() < 1e-8:
		var fr := ortho_frame_from_up(out_n)
		up_n = fr[0]
	var lat_n := out_n.cross(up_n).normalized()
	var bar_w := minf(width, height) * 0.22
	var hw := width * 0.5
	var hh := height * 0.5

	# Top & bottom horizontal bars
	append_basis_box(b, center + up_n * (hh - bar_w * 0.5), out_n, up_n, lat_n,
		Vector3(thick, bar_w, width), col)
	append_basis_box(b, center - up_n * (hh - bar_w * 0.5), out_n, up_n, lat_n,
		Vector3(thick, bar_w, width), col)
	# Left & right vertical bars
	var inner_h := maxf(0.002, height - bar_w * 1.8)
	append_basis_box(b, center - lat_n * (hw - bar_w * 0.5), out_n, up_n, lat_n,
		Vector3(thick, inner_h, bar_w), col)
	append_basis_box(b, center + lat_n * (hw - bar_w * 0.5), out_n, up_n, lat_n,
		Vector3(thick, inner_h, bar_w), col)
	# Recessed central prong pin
	append_basis_box(b, center - out_n * (thick * 0.15), out_n, up_n, lat_n,
		Vector3(thick * 0.65, bar_w * 0.65, width * 0.72), col_v(0.72, 0.55, col.b, 1.0))


static func append_medallion(
	b: Dictionary,
	center: Vector3,
	ax_out: Vector3,
	ax_up: Vector3,
	half_w: float,
	half_h: float,
	half_d: float,
	col: Color = Color(0.98, 0.80, 0.92, 1.0),
	sides: int = 4
) -> void:
	# Museum-grade multi-tiered chased Gothic brooch / rosette / diamond cabochon facing +ax_out.
	# Eliminates raw low-poly PS1 flat pyramids with a recessed flanged bezel, stepped shoulder,
	# and smooth-shaded domed crown (keeping 4-sided Gothic lozenge crisp when sides == 4).
	var out_n := ax_out.normalized()
	var up_n := (ax_up - out_n * out_n.dot(ax_up)).normalized()
	if up_n.length_squared() < 1e-8:
		var fr := ortho_frame_from_up(out_n)
		up_n = fr[0]
	var ax_x := out_n.cross(up_n).normalized()
	var ax_z := ax_x.cross(out_n).normalized()

	var eff_sides := maxi(4, sides)
	var use_smooth := eff_sides >= 6

	var base_c := col_v(0.46, 0.18, col.b * 0.55, 1.0)
	var rim_c := col_v(0.94, maxf(col.g, 0.78), col.b, 1.0)
	var groove_c := col_v(0.58, 0.30, col.b * 0.70, 1.0)
	var crown_c := col_v(1.0, maxf(col.g, 0.90), col.b, 1.0)
	if eff_sides >= 8:
		# High-LOD multi-tier chased bezel profile: flanged base -> recessed groove -> shoulder -> domed cabochon
		var r0 := ellipse_ring(center - out_n * (half_d * 0.28), ax_x, ax_z, half_w * 1.04, half_h * 1.04, eff_sides)
		var r1 := ellipse_ring(center + out_n * (half_d * 0.14), ax_x, ax_z, half_w * 0.92, half_h * 0.92, eff_sides)
		var r2 := ellipse_ring(center + out_n * (half_d * 0.30), ax_x, ax_z, half_w * 0.74, half_h * 0.74, eff_sides)
		var r3 := ellipse_ring(center + out_n * (half_d * 0.74), ax_x, ax_z, half_w * 0.42, half_h * 0.42, eff_sides)
		append_loft(b, [r0, r1, r2, r3], [0.0, 0.26, 0.48, 0.80], use_smooth, true, true,
			center - out_n * (half_d * 0.45), center + out_n * half_d, crown_c,
			[base_c, rim_c, groove_c, crown_c])
	else:
		# Compact Web/Ghost/4-sided lozenge profile honoring caller's low-LOD `sides` budget
		var r0 := ellipse_ring(center - out_n * (half_d * 0.26), ax_x, ax_z, half_w * 1.02, half_h * 1.02, eff_sides)
		var r1 := ellipse_ring(center + out_n * (half_d * 0.22), ax_x, ax_z, half_w * 0.84, half_h * 0.84, eff_sides)
		var r2 := ellipse_ring(center + out_n * (half_d * 0.70), ax_x, ax_z, half_w * 0.44, half_h * 0.44, eff_sides)
		append_loft(b, [r0, r1, r2], [0.0, 0.38, 0.78], use_smooth, true, true,
			center - out_n * (half_d * 0.42), center + out_n * half_d, crown_c,
			[base_c, rim_c, crown_c])


static func append_soft_joint_sleeve(
	b: Dictionary,
	p0: Vector3,
	p1: Vector3,
	r0_x: float,
	r0_z: float,
	r_mid_x: float,
	r_mid_z: float,
	r1_x: float,
	r1_z: float,
	sides: int,
	bone1_idx: int,
	w0_start: float,
	w0_end: float,
	col_end: Color = Color(0.42, 0.02, 0.0, 1.0),
	col_mid: Color = Color(0.68, 0.06, 0.0, 1.0),
	p_mid = null
) -> void:
	# Continuous 5-ring 2-bone soft-skinned under-armor chainmail/gambeson joint sleeve.
	# Supports optional quadratic Bezier midpoint `p_mid` (passes exactly through `p_mid` at t=0.5)
	# with parallel-transported ring frames so pre-bent elbows & knees hug anatomy with zero chord shortcut!
	if sides < 3:
		return
	var diff := p1 - p0
	if diff.length_squared() < 1e-8:
		return
	var use_curve := p_mid is Vector3
	var p_ctrl: Vector3 = (p_mid as Vector3) * 2.0 - (p0 + p1) * 0.5 if use_curve else (p0 + p1) * 0.5
	var t0_vec := (p_ctrl - p0) if use_curve else diff
	if t0_vec.length_squared() < 1e-8:
		t0_vec = diff
	var fr := ortho_frame_from_up(t0_vec.normalized())
	var cur_x: Vector3 = fr[0]
	var cur_y: Vector3 = fr[1]
	var cur_z: Vector3 = fr[2]
	var n_rings := 5
	var rings: Array = []
	var uv_vs: Array[float] = []
	var rcols: Array = []
	var weights: Array[float] = []
	for k in n_rings:
		var t := float(k) / float(n_rings - 1)
		var pt: Vector3
		if use_curve:
			var it := 1.0 - t
			pt = p0 * (it * it) + p_ctrl * (2.0 * it * t) + p1 * (t * t)
			var tang := (p_ctrl - p0) * (2.0 * it) + (p1 - p_ctrl) * (2.0 * t)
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
		else:
			pt = p0.lerp(p1, t)
		var belly := sin(t * PI)
		var rx := lerpf(r0_x, r1_x, t) * (1.0 - 0.5 * belly) + r_mid_x * (0.5 * belly)
		var rz := lerpf(r0_z, r1_z, t) * (1.0 - 0.5 * belly) + r_mid_z * (0.5 * belly)
		rings.append(ellipse_ring(pt, cur_x, cur_z, rx, rz, sides))
		uv_vs.append(t)
		rcols.append(col_end.lerp(col_mid, belly))
		var st := t * t * (3.0 - 2.0 * t)
		weights.append(clampf(lerpf(w0_start, w0_end, st), 0.0, 1.0))

	var v_start := (b["v"] as PackedVector3Array).size()
	append_loft(b, rings, uv_vs, true, false, false, null, null, col_mid, rcols)
	var stride := sides + 1
	for k in n_rings:
		var wk := weights[k]
		if wk < 0.999:
			set_soft_skin_range(b, v_start + k * stride, v_start + (k + 1) * stride, bone1_idx, wk)


static func append_diamond_medallion(
	b: Dictionary,
	center: Vector3,
	half_z: float,
	half_y: float,
	half_x: float,
	col: Color = Color(0.98, 0.80, 0.92, 1.0)
) -> void:
	# Convenience +X facing diamond medallion (backward-compatible signature)
	append_medallion(b, center, Vector3.RIGHT, Vector3.UP, half_z, half_y, half_x, col, 4)


static func append_ring_band(
	b: Dictionary,
	center: Vector3,
	rx: float,
	rz: float,
	height: float,
	thick: float,
	sides: int,
	col: Color = Color(0.94, 0.52, 0.40, 1.0),
	rolled: bool = true
) -> void:
	var h2 := height * 0.5
	var rings: Array
	var uv_vs: Array
	var rcols: Array
	if rolled:
		rings = [
			ellipse_ring(center + Vector3(0.0, -h2, 0.0), Vector3.RIGHT, Vector3.BACK, rx, rz, sides),
			ellipse_ring(center + Vector3(0.0, -h2 * 0.52, 0.0), Vector3.RIGHT, Vector3.BACK, rx + thick * 0.55, rz + thick * 0.55, sides),
			ellipse_ring(center + Vector3(0.0, 0.0, 0.0), Vector3.RIGHT, Vector3.BACK, rx + thick * 0.72, rz + thick * 0.72, sides),
			ellipse_ring(center + Vector3(0.0, h2 * 0.52, 0.0), Vector3.RIGHT, Vector3.BACK, rx + thick * 0.55, rz + thick * 0.55, sides),
			ellipse_ring(center + Vector3(0.0, h2, 0.0), Vector3.RIGHT, Vector3.BACK, rx, rz, sides),
		]
		uv_vs = [0.0, 0.24, 0.5, 0.76, 1.0]
		var edge_c := col_v(col.r * 0.68, col.g * 0.35, col.b * 0.6, col.a)
		var sh_c := col_v(col.r * 0.92, col.g * 0.85, col.b * 0.9, col.a)
		var cr_c := col_v(1.0, maxf(col.g, 0.72), col.b, col.a)
		rcols = [edge_c, sh_c, cr_c, sh_c, edge_c]
	else:
		rings = [
			ellipse_ring(center + Vector3(0.0, -h2, 0.0), Vector3.RIGHT, Vector3.BACK, rx, rz, sides),
			ellipse_ring(center + Vector3(0.0, 0.0, 0.0), Vector3.RIGHT, Vector3.BACK, rx + thick * 0.5, rz + thick * 0.5, sides),
			ellipse_ring(center + Vector3(0.0, h2, 0.0), Vector3.RIGHT, Vector3.BACK, rx, rz, sides),
		]
		uv_vs = [0.0, 0.5, 1.0]
		var edge_c2 := col_v(col.r * 0.75, col.g * 0.4, col.b, col.a)
		rcols = [edge_c2, col, edge_c2]
	append_loft(b, rings, uv_vs, true, true, true, null, null, col, rcols)


static func append_bevel_strip(
	b: Dictionary,
	p0: Vector3,
	p1: Vector3,
	half_w: float,
	half_d: float,
	col: Color = Color(0.96, 0.75, 0.70, 1.0)
) -> void:
	var diff := p1 - p0
	var seg_len := diff.length()
	if seg_len < 1e-4:
		return
	var fr := ortho_frame_from_up(diff / seg_len)
	var ax_x: Vector3 = fr[0]
	var ax_z: Vector3 = fr[2]
	var rings: Array = [
		ellipse_ring(p0, ax_x, ax_z, half_d * 0.70, half_w * 0.70, 4),
		ellipse_ring(p0.lerp(p1, 0.5), ax_x, ax_z, half_d, half_w, 4),
		ellipse_ring(p1, ax_x, ax_z, half_d * 0.70, half_w * 0.70, 4),
	]
	var end_c := col_v(col.r * 0.78, col.g * 0.7, col.b, col.a)
	append_loft(b, rings, [0.0, 0.5, 1.0], false, true, true, null, null, col, [end_c, col, end_c])


static func append_joint_ellipsoid(
	b: Dictionary,
	center: Vector3,
	rx: float,
	ry: float,
	rz: float,
	sides: int = 10,
	col: Color = Color(0.68, 0.05, 0.0, 1.0)
) -> void:
	var lat_fracs: Array[float] = [-0.74, -0.34, 0.34, 0.74]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for k in lat_fracs.size():
		var sf := lat_fracs[k]
		var r_ring := sqrt(maxf(0.04, 1.0 - sf * sf))
		rings.append(ellipse_ring(
			center + Vector3(0.0, sf * ry, 0.0),
			Vector3.RIGHT, Vector3.BACK,
			rx * r_ring, rz * r_ring, sides
		))
		uv_vs.append(0.15 + 0.70 * float(k) / float(lat_fracs.size() - 1))
	append_loft(b, rings, uv_vs, true, true, true,
		center - Vector3(0.0, ry, 0.0), center + Vector3(0.0, ry, 0.0), col)


static func append_oriented_box(
	b: Dictionary,
	center: Vector3,
	size: Vector3,
	rot_rad: Vector3,
	col: Color = COL_DEFAULT
) -> void:
	var basis := Basis.from_euler(rot_rad)
	append_basis_box(b, center, basis.x, basis.y, basis.z, size, col)


static func append_basis_box(
	b: Dictionary,
	center: Vector3,
	ax_x: Vector3,
	ax_y: Vector3,
	ax_z: Vector3,
	size: Vector3,
	col: Color = COL_DEFAULT
) -> void:
	var z_rh := ax_z
	if ax_x.cross(ax_y).dot(z_rh) < 0.0:
		z_rh = -z_rh
	var hx := ax_x * (size.x * 0.5)
	var hy := ax_y * (size.y * 0.5)
	var hz := z_rh * (size.z * 0.5)
	var p := [
		center - hx - hy - hz,
		center + hx - hy - hz,
		center + hx + hy - hz,
		center - hx + hy - hz,
		center - hx - hy + hz,
		center + hx - hy + hz,
		center + hx + hy + hz,
		center - hx + hy + hz,
	]
	var uv_k := 2.4
	var faces := [
		[4, 7, 6, 5, size.y * uv_k, size.x * uv_k],
		[1, 2, 3, 0, size.y * uv_k, size.x * uv_k],
		[5, 6, 2, 1, size.y * uv_k, size.z * uv_k],
		[0, 3, 7, 4, size.y * uv_k, size.z * uv_k],
		[7, 3, 2, 6, size.z * uv_k, size.x * uv_k],
		[0, 4, 5, 1, size.z * uv_k, size.x * uv_k],
	]
	for f in faces:
		var su := maxf(0.15, float(f[4]))
		var sv := maxf(0.15, float(f[5]))
		push_flat_quad(b, p[f[0]], p[f[1]], p[f[2]], p[f[3]],
			Vector2(0.0, 0.0), Vector2(su, 0.0), Vector2(su, sv), Vector2(0.0, sv), col)


static func append_basis_cylinder(
	b: Dictionary,
	p0: Vector3,
	p1: Vector3,
	ax_y: Vector3,
	ax_z: Vector3,
	ax_x: Vector3,
	r0: float,
	r1: float,
	sides: int,
	col: Color = COL_DEFAULT,
	smooth: bool = true
) -> void:
	# Right-handedness: ax_x.cross(ax_y) == ax_z
	var y_n := ax_y.normalized()
	var x_n := (ax_x - y_n * y_n.dot(ax_x)).normalized()
	var z_rh := x_n.cross(y_n).normalized()
	if z_rh.length_squared() < 1e-8:
		z_rh = ax_z.normalized()
	var rings: Array = [
		ellipse_ring(p0, x_n, z_rh, r0, r0, sides),
		ellipse_ring(p1, x_n, z_rh, r1, r1, sides),
	]
	append_loft(b, rings, [0.0, 1.0], smooth, true, true, null, null, col)
