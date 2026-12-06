extends RefCounted

# ==============================================================================
# Pixelfx3D 100x Knight Cloak, Layered Shoulder Mantle, Cowl Collar & Surcoat
# ==============================================================================
# Modular geometry builder owned by `cloth-geo`:
#   1. append_cloak_geo(b_cloak, is_enemy, lod)
#      Emits into a single CloakPivot-LOCAL bucket (1 draw call):
#        - Deep-pleated primary billowing cape with asymmetric battle-torn
#          swallowtail (Caster) or wolf-tooth war-cloak (Enemy) hem
#        - Second layered sculpted scalloped shoulder mantle (UV.y in [0.02..0.36],
#          offset strictly +0.020..0.038m outward so zero z-fighting & 1:1 wind sync)
#        - Thick double-rolled sculpted neck shawl / folded cowl collar framing
#          the gorget & shoulder clasps (UV.y in [0.0..0.055], rigidly pinned &
#          immune to GPU capsule declip push-out)
#   2. append_surcoat_geo(buckets, bone_name, is_enemy, lod)
#      Emits into `buckets["cloth"]` and `buckets["trim"]` in canonical world
#      rest-pose coordinates from U.knight_pose(is_enemy):
#        - "torso": Fitted twin draped heraldic shoulder stoles peeking cleanly
#          between cuirass, V-filigree & pauldrons with gilded chevron finials
#        - "pelvis": Physically thick sculpted front & rear split heraldic tabard
#          panels hanging cleanly between tassets & clear of thighs/cloak, with
#          3D gold trim borders, battle-frayed hem tips, and soft 2-bone skinning
#          on lower corners to hip_l (11) / hip_r (14).
#
# Winding & Shader Contracts:
#   - 100% CW outward normals (Godot 4 front-face convention), 0 NaN/Inf, 0 degen tris.
#   - Desktop vertex COLOR = (r=AO [0.25..1], g=ridge sheen/wear [0..1], b=trim/filigree [0..1], a=1).
#   - Cloak UV.x in [0..1] left-to-right, UV.y in [0..1] shoulder-to-hem.
#   - Cloak lowest rest-pose world_y >= 0.105 (Enemy) / 0.125 (Caster) -> local y >= -1.335 / -1.315.
# ==============================================================================

const U = preload("res://addons/pixelfx3d/core/knight_geo_utils_3d.gd")

const BONE_HIP_L := 11
const BONE_HIP_R := 14


# ==============================================================================
# Public API 1: Multi-Layered Sculpted Cloak, Mantle & Cowl Collar (CloakPivot Local)
# ==============================================================================

static func append_cloak_geo(b_cloak: Dictionary, is_enemy: bool, lod: int = U.LOD_HIGH) -> void:
	var pose := U.knight_pose(is_enemy)
	var cloak_origin: Vector3 = pose["cloak_origin"]
	var v_start := (b_cloak["v"] as PackedVector3Array).size()

	# 1. Primary deep-pleated billowing cape (24x22 desktop / 14x14 web / 8x8 ghost)
	_append_primary_cape(b_cloak, pose, is_enemy, lod)

	# 2. Second overlapping sculpted shoulder mantle / scalloped capelet (UV.y in [0.02..0.36])
	_append_shoulder_mantle(b_cloak, pose, is_enemy, lod)

	# 3. Thick 3D sculpted neck shawl / double folded cowl collar (UV.y in [0.0..0.055])
	_append_neck_cowl_collar(b_cloak, pose, is_enemy, lod)

	# Convert newly appended world-rest vertices into CloakPivot LOCAL space
	var verts: PackedVector3Array = b_cloak["v"]
	for i in range(v_start, verts.size()):
		verts[i] -= cloak_origin
	b_cloak["v"] = verts


# ==============================================================================
# Public API 2: Torso Heraldic Stoles & Pelvis Split Tabard (Canonical World Pose)
# ==============================================================================

static func append_surcoat_geo(
	buckets: Dictionary,
	bone_name: String,
	is_enemy: bool,
	lod: int = U.LOD_HIGH
) -> void:
	if not buckets.has("cloth"):
		return
	var b_cloth: Dictionary = buckets["cloth"]
	var b_trim: Dictionary = buckets["trim"] if buckets.has("trim") else b_cloth
	var pose := U.knight_pose(is_enemy)

	if bone_name == "torso":
		_append_torso_stoles(b_cloth, b_trim, pose, is_enemy, lod)
	elif bone_name == "pelvis":
		_append_pelvis_tabards(b_cloth, b_trim, pose, is_enemy, lod)


# ==============================================================================
# Cloak Surface Evaluators (Shared by Primary Cape & Mantle for Zero Z-Fighting)
# ==============================================================================

static func _eval_cloak_hem_notch(u: float, is_enemy: bool) -> float:
	# Always >= 0.0 so lowest rest-pose vertex never dips below bot_y,
	# while lowest twin/wolf-tooth tips graze cleanly down near bot_y (0.105..0.125m).
	var s := (u - 0.5) * 2.0  # -1..+1
	var edge_lift := pow(maxf(0.0, absf(s) - 0.42) / 0.58, 2.0) * (0.088 if is_enemy else 0.072)
	if not is_enemy:
		# Caster: noble twin-tailed swallowtail cleft (peaks low at u~0.28 & 0.72) + subtle battle fray
		var cleft := exp(-pow((u - 0.51) * 6.8, 2.0)) * 0.135
		var fray_a := exp(-pow((u - 0.16) * 20.0, 2.0)) * 0.044
		var fray_b := exp(-pow((u - 0.37) * 24.0, 2.0)) * 0.024
		var fray_c := exp(-pow((u - 0.64) * 22.0, 2.0)) * 0.034
		var fray_d := exp(-pow((u - 0.85) * 20.0, 2.0)) * 0.046
		return edge_lift + cleft + fray_a + fray_b + fray_c + fray_d
	# Enemy: dramatic deeply jagged / tattered wolf-tooth war-cloak (tips dipping low at u~0.17, 0.40, 0.63, 0.84)
	var rent_c := exp(-pow((u - 0.52) * 9.5, 2.0)) * 0.175
	var rent_l := exp(-pow((u - 0.28) * 14.0, 2.0)) * 0.150
	var rent_r := exp(-pow((u - 0.74) * 13.5, 2.0)) * 0.162
	var rent_fl := exp(-pow((u - 0.08) * 18.0, 2.0)) * 0.084
	var rent_fr := exp(-pow((u - 0.92) * 17.0, 2.0)) * 0.092
	var saw := pow(maxf(0.0, sin(u * PI * 9.0 + 0.25)), 2.0) * 0.032
	return edge_lift + rent_c + rent_l + rent_r + rent_fl + rent_fr + saw


static func _eval_cape_surface(u: float, v: float, pose: Dictionary, is_enemy: bool) -> Array:
	# Returns [pos_world: Vector3, pleat_raw: float in [-1..1]]
	var hy: float = pose["head_y"]
	var top_y := 1.468 + hy * 0.72
	var bot_y := 0.105 if is_enemy else 0.125
	var s_u := (u - 0.5) * 2.0  # -1..+1 (-Z..+Z)

	var half_w := lerpf(0.296 if is_enemy else 0.276, 0.512 if is_enemy else 0.450, pow(v, 0.74))
	# Organic lateral gathering along pleats
	var phase_shift := 0.22 * sin(v * PI * 1.4) + (0.18 if is_enemy else 0.0)
	var f1 := sin((u - 0.5) * PI * (6.0 if is_enemy else 5.0) + phase_shift)
	var f2 := sin((u - 0.5) * PI * 11.0 + 0.65)
	var edge_env := 0.52 + 0.48 * sin(u * PI)
	var pleat_raw := clampf((f1 * 0.72 + f2 * 0.28) * edge_env, -1.0, 1.0)

	var z_gather := cos((u - 0.5) * PI * 5.0 + phase_shift) * 0.011 * pow(v, 0.88) * sin(u * PI)
	var z := s_u * half_w + z_gather

	# Graceful backplate clearance curving into deep heroic billowing drape behind calves:
	# Upper back (v in [0..0.30]) clears cuirass spine ridge & shoulder stoles with positive margin!
	var upper_clr := -0.026 * exp(-pow((v - 0.13) / 0.19, 2.0))
	var base_x := (-0.192 if is_enemy else -0.180) - 0.136 * sin(v * PI * 0.68) - (0.240 if is_enemy else 0.214) * pow(v, 1.24) + upper_clr
	var wrap_x := (1.0 - v) * (1.0 - v) * (s_u * s_u) * (0.044 if is_enemy else 0.040)
	var arch_x := -cos(s_u * PI * 0.5) * 0.018 * pow(v, 0.55)
	var pleat_amp := (0.044 if is_enemy else 0.036) * pow(v, 0.82) * smoothstep(0.06, 0.26, v)
	var tip_curl := -0.014 * pow(v, 2.3)
	var x := base_x + wrap_x + arch_x - pleat_raw * pleat_amp + tip_curl

	var notch := _eval_cloak_hem_notch(u, is_enemy) * smoothstep(0.58, 1.0, v)
	var sh_drop := (1.0 - v) * (s_u * s_u) * 0.024
	var y := lerpf(top_y, bot_y, v) + notch - sh_drop
	# Hard floor-clearance safety invariant
	y = maxf(y, bot_y)

	return [Vector3(x, y, z), pleat_raw]


static func _eval_cape_normal_fast(u: float, v: float, p0: Vector3, pose: Dictionary, is_enemy: bool) -> Vector3:
	var du := 0.018 if u < 0.96 else -0.018
	var dv := 0.018 if v < 0.96 else -0.018
	var pu: Vector3 = _eval_cape_surface(u + du, v, pose, is_enemy)[0]
	var pv: Vector3 = _eval_cape_surface(u, v + dv, pose, is_enemy)[0]
	var dc := (pu - p0) * (1.0 if du > 0.0 else -1.0)
	var dr := (pv - p0) * (1.0 if dv > 0.0 else -1.0)
	var n := dr.cross(dc)
	return n.normalized() if n.length_squared() > 1e-10 else Vector3(-1.0, 0.0, 0.0)


# ==============================================================================
# Cloak Layer 1: Primary Deep-Pleated Cape
# ==============================================================================

static func _append_primary_cape(
	b: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	var cols := U.lod_seg(24, 14, lod, 8)
	var rows := U.lod_seg(22, 14, lod, 8)
	var stride := cols + 1
	var v_count := (rows + 1) * stride

	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols_arr: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]

	var v_start := verts.size()
	verts.resize(v_start + v_count)
	norms.resize(v_start + v_count)
	uvs.resize(v_start + v_count)
	cols_arr.resize(v_start + v_count)

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		# Soft ambient occlusion cast onto primary cape underneath the layered shoulder mantle
		var mantle_shadow := lerpf(0.64, 1.0, smoothstep(0.24, 0.44, v))
		var border_filigree := smoothstep(0.71, 0.80, v) * (1.0 - smoothstep(0.84, 0.93, v))
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var sample := _eval_cape_surface(u, v, pose, is_enemy)
			var pt: Vector3 = sample[0]
			var pleat: float = sample[1]
			var ridge01 := clampf(pleat * 0.5 + 0.5, 0.0, 1.0)
			var ao := clampf(lerpf(0.42, 0.99, pow(ridge01, 0.85)) * mantle_shadow, 0.36, 1.0)
			var sheen := clampf(pow(ridge01, 1.7) * 0.78 * smoothstep(0.06, 0.52, v), 0.0, 0.92)
			var k := v_start + r * stride + c
			verts[k] = pt
			norms[k] = Vector3(-1.0, 0.0, 0.0)
			uvs[k] = Vector2(u, v)
			cols_arr[k] = U.col_v(ao, sheen, border_filigree, 1.0)

	var tri_start := indices.size()
	for r in range(rows):
		for c in range(cols):
			var a := v_start + r * stride + c
			var b_i := a + 1
			var c_i := v_start + (r + 1) * stride + c
			var d := c_i + 1
			# CW outward facing -X (behind knight)
			if (verts[c_i] - verts[a]).cross(verts[b_i] - verts[a]).length_squared() > 1e-12:
				indices.append(a); indices.append(b_i); indices.append(c_i)
			if (verts[c_i] - verts[b_i]).cross(verts[d] - verts[b_i]).length_squared() > 1e-12:
				indices.append(b_i); indices.append(d); indices.append(c_i)

	_bake_smooth_normals(verts, norms, indices, v_start, v_count, tri_start, Vector3(-1.0, 0.0, 0.0))
	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols_arr; b["idx"] = indices


# ==============================================================================
# Cloak Layer 2: Sculpted Scalloped Shoulder Mantle / Capelet (UV.y in [0.02..0.36])
# ==============================================================================

static func _eval_mantle_hem_v(u: float, is_enemy: bool) -> float:
	# Returns scalloped bottom UV.y strictly within [0.25 .. 0.36]
	var s := (u - 0.5) * 2.0
	var shoulder_sweep := pow(absf(s), 1.8) * 0.042
	if not is_enemy:
		# Caster: 5 noble pointed Gothic ogive scallops arching gracefully across back
		var lobe := absf(sin(u * PI * 5.0))
		var scallop := (1.0 - pow(lobe, 0.72)) * 0.052
		return clampf(0.36 - shoulder_sweep - scallop, 0.255, 0.36)
	# Enemy: 7 dramatic sharp spiked wolf-tooth / Crucible bat-wing scallops
	var fang := absf(sin(u * PI * 7.0))
	var cut := pow(fang, 0.62) * 0.082
	return clampf(0.36 - shoulder_sweep * 0.75 - cut, 0.245, 0.36)


static func _append_shoulder_mantle(
	b: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	var cols := U.lod_seg(24, 14, lod, 8)
	var rows := U.lod_seg(10, 6, lod, 4)
	var add_hem_tuck := lod >= U.LOD_WEB
	var total_rows := rows + (1 if add_hem_tuck else 0)
	var stride := cols + 1
	var v_count := (total_rows + 1) * stride
	var bulk: float = pose["bulk"]

	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols_arr: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]

	var v_start := verts.size()
	verts.resize(v_start + v_count)
	norms.resize(v_start + v_count)
	uvs.resize(v_start + v_count)
	cols_arr.resize(v_start + v_count)

	for r in range(total_rows + 1):
		var is_tuck := add_hem_tuck and (r == total_rows)
		var t_m := 1.0 if is_tuck else (float(r) / float(rows))
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var s_u := (u - 0.5) * 2.0
			var v_end := _eval_mantle_hem_v(u, is_enemy)
			var v := v_end if is_tuck else lerpf(0.020, v_end, t_m)

			var base_sample := _eval_cape_surface(u, v, pose, is_enemy)
			var p_cape: Vector3 = base_sample[0]
			var n_cape := _eval_cape_normal_fast(u, v, p_cape, pose, is_enemy)

			# Dedicated radial mantle folds biased strictly outward (+0.020..+0.038m) -> ZERO z-fighting!
			var m_pleat := 0.5 + 0.5 * sin((u - 0.5) * PI * (9.0 if is_enemy else 7.0))
			var sep := lerpf(0.021, 0.033, pow(t_m, 0.65)) + m_pleat * 0.0085 * pow(t_m, 0.75)
			if is_tuck:
				# Rolled folded wool lip curling downward & slightly inward (still >= +0.022m clear of cape!)
				sep = maxf(0.022, sep - 0.007)

			# Subtle pauldron-hugging lateral flare on upper mantle shoulders
			var sh_flare := s_u * (0.026 * bulk) * smoothstep(0.30, 1.0, absf(s_u)) * (1.0 - 0.25 * t_m)
			var drop_y := -0.009 if is_tuck else (0.004 * (1.0 - t_m))
			var pt := p_cape + n_cape * sep + Vector3(0.0, drop_y, sh_flare)

			# Baked mantle valley AO, collar shadow at top, bright scalloped ridge sheen
			var collar_ao := lerpf(0.68, 1.0, smoothstep(0.0, 0.22, t_m))
			var ao := 0.52 if is_tuck else clampf(lerpf(0.56, 0.99, m_pleat) * collar_ao, 0.44, 1.0)
			var sheen := 0.15 if is_tuck else clampf(pow(m_pleat, 1.5) * 0.72 + (0.22 if r == rows else 0.0), 0.0, 0.95)
			var trim_b := 0.45 if (r >= rows - 1 and not is_tuck) else 0.0

			var k := v_start + r * stride + c
			verts[k] = pt
			norms[k] = n_cape
			uvs[k] = Vector2(u, v)
			cols_arr[k] = U.col_v(ao, sheen, trim_b, 1.0)

	var tri_start := indices.size()
	for r in range(total_rows):
		for c in range(cols):
			var a := v_start + r * stride + c
			var b_i := a + 1
			var c_i := v_start + (r + 1) * stride + c
			var d := c_i + 1
			if (verts[c_i] - verts[a]).cross(verts[b_i] - verts[a]).length_squared() > 1e-12:
				indices.append(a); indices.append(b_i); indices.append(c_i)
			if (verts[c_i] - verts[b_i]).cross(verts[d] - verts[b_i]).length_squared() > 1e-12:
				indices.append(b_i); indices.append(d); indices.append(c_i)

	_bake_smooth_normals(verts, norms, indices, v_start, v_count, tri_start, Vector3(-1.0, 0.0, 0.0))
	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols_arr; b["idx"] = indices


# ==============================================================================
# Cloak Layer 3: Thick Sculpted Neck Shawl / Folded Cowl Collar (UV.y in [0..0.055])
# ==============================================================================

static func _append_neck_cowl_collar(
	b: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	var hy: float = pose["head_y"]
	var bulk: float = pose["bulk"]

	# 1. Broad lower folded wool shawl sweeping around nape (bridging flush over mantle top,
	#    zero nape gap!) and tapering smoothly to tuck directly into the front shoulder clasps.
	var segs_lo := U.lod_seg(24, 14, lod, 10)
	var sides_lo := U.lod_seg(10, 6, lod, 5)
	_append_cowl_roll(
		b,
		Vector3(0.002, 1.464 + hy * 0.78, 0.0),
		0.152 * bulk,
		0.194 * bulk,
		0.228 * bulk,
		0.84,
		0.030 * bulk,
		0.026 * bulk,
		-0.016,
		-0.008,
		0.012,
		0.052,
		segs_lo,
		sides_lo,
		is_enemy
	)

	# 2. Inner higher cowl fold hugging the gorget rim & nape (tucks behind clavicle edges,
	#    zero blunt cylinders protruding over chest; UV.y strictly <= 0.058).
	if lod >= U.LOD_WEB:
		var segs_hi := U.lod_seg(20, 12, lod, 8)
		var sides_hi := U.lod_seg(8, 6, lod, 5)
		_append_cowl_roll(
			b,
			Vector3(0.004, 1.498 + hy * 0.86, 0.0),
			0.128 * bulk,
			0.168 * bulk,
			0.172 * bulk,
			1.12,
			0.024 * bulk,
			0.021 * bulk,
			-0.014,
			-0.006,
			0.004,
			0.036,
			segs_hi,
			sides_hi,
			is_enemy
		)


static func _append_cowl_roll(
	b: Dictionary,
	center: Vector3,
	rx_front: float,
	rx_back: float,
	rz_arc: float,
	front_gap_rad: float,
	tube_rad_r: float,
	tube_rad_y: float,
	front_dip_y: float,
	back_dip_y: float,
	uv_y_min: float,
	uv_y_max: float,
	arc_segs: int,
	tube_sides: int,
	is_enemy: bool
) -> void:
	# Sweeps a closed, organically wrinkled 3D cloth shawl roll from left shoulder clasp
	# (-Z, ang = TAU - front_gap_rad) around the nape (ang = PI) to right shoulder clasp
	# (+Z, ang = front_gap_rad), feather-tapered into the gorget/brooches with UV.y <= 0.058!
	var ang_start := TAU - front_gap_rad
	var ang_end := front_gap_rad
	# Note: ang decreases from (TAU - gap) -> PI (back) -> (+gap), moving -Z -> -X -> +Z!
	var spine: Array[Vector3] = []
	var spine_r: Array[Vector3] = []
	var u_vals: PackedFloat32Array = PackedFloat32Array()

	for k in range(arc_segs + 1):
		var frac := float(k) / float(arc_segs)
		var ang := lerpf(ang_start, ang_end, frac)
		var ca := cos(ang)
		var sa := sin(ang)
		var back_k := maxf(0.0, -ca)
		var front_k := maxf(0.0, ca)
		var rx_local := rx_back if ca < 0.0 else rx_front
		# Fuller drape behind the nape so collar bridges seamlessly over upper mantle (0 nape gap!)
		var back_bulge := back_k * (0.020 if is_enemy else 0.016)
		# Pull front-most tapered tips slightly inward so they tuck flush behind the gold clasps!
		var tip_tuck := (1.0 - sin(frac * PI)) * 0.018 * front_k
		var p := Vector3(
			center.x + ca * (rx_local + back_bulge) - tip_tuck,
			center.y + front_dip_y * front_k + back_dip_y * back_k,
			center.z + sa * rz_arc * (1.0 - 0.06 * (1.0 - sin(frac * PI)))
		)
		spine.append(p)
		var rad_out := Vector3(ca / maxf(0.05, rx_local), 0.0, sa / maxf(0.05, rz_arc)).normalized()
		spine_r.append(rad_out)
		u_vals.append(lerpf(0.04, 0.96, frac))

	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols_arr: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]

	var stride := tube_sides + 1
	var v_start := verts.size()
	var v_count := (arc_segs + 1) * stride
	verts.resize(v_start + v_count)
	norms.resize(v_start + v_count)
	uvs.resize(v_start + v_count)
	cols_arr.resize(v_start + v_count)

	for k in range(arc_segs + 1):
		var frac := float(k) / float(arc_segs)
		var p_prev: Vector3 = spine[maxi(0, k - 1)]
		var p_next: Vector3 = spine[mini(arc_segs, k + 1)]
		var tang := (p_next - p_prev).normalized()
		# Construct right-handed orthonormal frame (ax_x, ax_y=tang, ax_z) where ax_x x tang == ax_z
		var out_hint := spine_r[k]
		var ax_x := (out_hint - tang * tang.dot(out_hint))
		ax_x = ax_x.normalized() if ax_x.length_squared() > 1e-8 else Vector3(-1.0, 0.0, 0.0)
		var ax_z := ax_x.cross(tang).normalized()
		# Feather-taper smoothly into shoulder clasps & gorget crease (zero blunt cylinders!)
		var end_taper := 0.16 + 0.84 * pow(sin(frac * PI), 0.65)
		var rr := tube_rad_r * end_taper
		var ry := tube_rad_y * end_taper

		for i in range(stride):
			var ci := i % tube_sides
			var phi := float(ci) / float(tube_sides) * TAU
			var cph := cos(phi)
			var sph := sin(phi)
			# Diagonal fabric fold creases around the wrapped wool roll
			var wrinkle := sin(frac * PI * 9.0 + phi * 2.0) * 0.0034 * end_taper
			var rad_pt := spine[k] + ax_x * (cph * (rr + wrinkle)) + ax_z * (sph * (ry + wrinkle))
			var out_dir := (ax_x * cph + ax_z * sph).normalized()

			# Map UV.y strictly within [uv_y_min..uv_y_max] (<= 0.058 -> pinned rigid, declip-free!)
			var v_t := 0.5 + 0.5 * (-sph)  # top=0 -> bottom=1
			var uv_y := clampf(lerpf(uv_y_min, uv_y_max, v_t), 0.0, 0.058)

			# Deep AO in tucked gorget crease (inward/bottom), bright sheen on upper outer crown
			var up_exp := clampf(out_dir.y * 0.5 + 0.5, 0.0, 1.0)
			var out_exp := clampf(cph * 0.5 + 0.5, 0.0, 1.0)
			var crease_mod := 0.85 + 0.15 * sin(frac * PI * 9.0 + phi * 2.0)
			var ao := clampf((0.40 + 0.36 * out_exp + 0.24 * up_exp) * crease_mod, 0.36, 1.0)
			var sheen := clampf(pow(out_exp * up_exp, 1.4) * 0.72, 0.0, 0.88)

			var idx_v := v_start + k * stride + i
			verts[idx_v] = rad_pt
			norms[idx_v] = out_dir
			uvs[idx_v] = Vector2(u_vals[k], uv_y)
			cols_arr[idx_v] = U.col_v(ao, sheen, 0.0, 1.0)

	var tri_start := indices.size()
	for k in range(arc_segs):
		var row0 := v_start + k * stride
		var row1 := v_start + (k + 1) * stride
		for i in range(tube_sides):
			var a := row0 + i
			var b_i := row0 + i + 1
			var c_i := row1 + i
			var d := row1 + i + 1
			# Ring advances along +tang with points +ax_x -> +ax_z: CW outward is (a, b_i, c_i), (b_i, d, c_i)
			if (verts[c_i] - verts[a]).cross(verts[b_i] - verts[a]).length_squared() > 1e-12:
				indices.append(a); indices.append(b_i); indices.append(c_i)
			if (verts[c_i] - verts[b_i]).cross(verts[d] - verts[b_i]).length_squared() > 1e-12:
				indices.append(b_i); indices.append(d); indices.append(c_i)

	_bake_smooth_normals(verts, norms, indices, v_start, v_count, tri_start, Vector3(-1.0, 0.2, 0.0), stride, tube_sides)
	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols_arr; b["idx"] = indices

	# Closed tapered tucked caps at both clavicle ends (watertight, UV.y <= uv_y_max)
	var cap_v := clampf((uv_y_min + uv_y_max) * 0.5, 0.0, 0.055)
	var t0 := (spine[1] - spine[0]).normalized()
	var t1 := (spine[arc_segs] - spine[arc_segs - 1]).normalized()
	var apex0 := spine[0] - t0 * (tube_rad_r * 0.16)
	var apex1 := spine[arc_segs] + t1 * (tube_rad_r * 0.16)
	var cap_col := U.col_v(0.50, 0.12, 0.0, 1.0)

	for i in range(tube_sides):
		var j := (i + 1) % tube_sides
		var p0a: Vector3 = verts[v_start + i]
		var p0b: Vector3 = verts[v_start + j]
		U.push_flat_tri(b, apex0, p0b, p0a,
			Vector2(u_vals[0], cap_v), Vector2(u_vals[0], cap_v), Vector2(u_vals[0], cap_v),
			cap_col, cap_col, cap_col)
		var last_off := v_start + arc_segs * stride
		var p1a: Vector3 = verts[last_off + i]
		var p1b: Vector3 = verts[last_off + j]
		U.push_flat_tri(b, apex1, p1a, p1b,
			Vector2(u_vals[arc_segs], cap_v), Vector2(u_vals[arc_segs], cap_v), Vector2(u_vals[arc_segs], cap_v),
			cap_col, cap_col, cap_col)


# ==============================================================================
# Surcoat Part 1: Torso Fitted Heraldic Shoulder Stole Strips
# ==============================================================================

static func _append_torso_stoles(
	b_cloth: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	# Twin symmetric draped heraldic shoulder stoles hugging strictly outside the
	# cuirass (+0.020..0.024m) in the clean valley between V-filigree & pauldrons.
	var rows := U.lod_seg(10, 5, lod, 3)
	var cols := U.lod_seg(4, 2, lod, 1)
	var thick := 0.007 if lod >= U.LOD_WEB else 0.008
	var bulk: float = pose["bulk"]
	var levels := U.cuirass_levels(pose)
	var y_lo: float = levels[0][0]
	var y_hi: float = levels[levels.size() - 1][0]

	for side_i in [-1.0, 1.0]:
		var sgn := float(side_i)
		# Step 1: Sample smooth twist-free centerline & outward cuirass normals
		var centers: Array[Vector3] = []
		var out_ns: Array[Vector3] = []
		var half_ws: PackedFloat32Array = PackedFloat32Array()
		var t_vals: PackedFloat32Array = PackedFloat32Array()

		for r in range(rows + 1):
			var t := float(r) / float(rows)
			t_vals.append(t)
			var v_norm: float
			var ang_c: float
			var hw_m: float
			var extra_out: float
			if t <= 0.30:
				var u0 := t / 0.30
				v_norm = lerpf(0.76, 0.90, sin(u0 * PI * 0.5))
				ang_c = lerpf(2.08, 1.44, u0)
				hw_m = lerpf(0.030, 0.036, u0) * bulk
				extra_out = 0.028
			else:
				var u1 := (t - 0.30) / 0.70
				v_norm = lerpf(0.90, 0.25 if is_enemy else 0.27, u1)
				ang_c = lerpf(1.44, 0.65 if is_enemy else 0.61, pow(u1, 0.85))
				var tip_taper := 1.0 - smoothstep(0.76, 1.0, u1) * 0.55
				hw_m = lerpf(0.036, 0.033, u1) * tip_taper * bulk
				extra_out = lerpf(0.028, 0.026, u1)

			var pc := U.cuirass_point(v_norm, sgn * ang_c, pose, extra_out)
			# Compute local outward normal on cuirass surface (always pointing away from torso core)
			var p_core := Vector3(0.012, pc.y - (0.10 if t < 0.42 else 0.0), 0.0)
			var n_out := (pc - p_core).normalized()
			if t > 0.16 and t < 0.44:
				# Blend smoothly upward over the shoulder crest so stole arches cleanly over clavicle
				var crest := sin(clampf((t - 0.16) / 0.28, 0.0, 1.0) * PI)
				n_out = n_out.lerp(Vector3(0.0, 1.0, sgn * 0.35).normalized(), crest * 0.55).normalized()
			centers.append(pc)
			out_ns.append(n_out)
			half_ws.append(hw_m)

		# Step 2: Construct twist-free ribbon grid using dc = out_n.cross(tang) -> dr x dc == +out_n!
		var grid: Array = []
		var uv_grid: Array = []
		var col_grid: Array = []

		for r in range(rows + 1):
			var t := t_vals[r]
			var p_prev: Vector3 = centers[maxi(0, r - 1)]
			var p_next: Vector3 = centers[mini(rows, r + 1)]
			var tang := (p_next - p_prev).normalized()
			var n_out := out_ns[r]
			# Ensure n_out is orthogonal to tang, then dc = n_out x tang => tang x dc == +n_out!
			var n_orth := (n_out - tang * tang.dot(n_out))
			n_orth = n_orth.normalized() if n_orth.length_squared() > 1e-8 else Vector3.RIGHT
			var lat_dc := n_orth.cross(tang).normalized()
			var hw := half_ws[r]

			var row_pts := PackedVector3Array()
			var row_uvs := PackedVector2Array()
			var row_cols := PackedColorArray()
			row_pts.resize(cols + 1)
			row_uvs.resize(cols + 1)
			row_cols.resize(cols + 1)

			for c in range(cols + 1):
				var u_c := float(c) / float(cols)
				var s_lat := (u_c - 0.5) * 2.0  # -1..+1 along +lat_dc
				var center_ridge := 1.0 - s_lat * s_lat
				# Follow cuirass curvature strictly outside so zero z-fighting with flutes or plackart
				var pt := centers[r] + lat_dc * (s_lat * hw) + n_orth * (0.0055 * center_ridge)
				if t > 0.72:
					var tip_k := smoothstep(0.72, 1.0, t)
					pt += tang * (center_ridge * (0.026 if is_enemy else 0.020) * tip_k)
				# Guarantee every vertex clears cuirass_point by >= +0.014m (so inner face >= +0.010m clear)
				if pt.y < y_hi - 0.010:
					var vn_p := clampf((pt.y - y_lo) / maxf(0.1, y_hi - y_lo), 0.0, 1.0)
					var ang_p := atan2(pt.z, pt.x - 0.012)
					var cp := U.cuirass_point(vn_p, ang_p, pose, 0.0)
					var rad_v := Vector2(pt.x - 0.012, pt.z)
					var r_cur := rad_v.length()
					var r_min := Vector2(cp.x - 0.012, cp.z).length() + 0.014
					if r_cur < r_min and r_cur > 1e-4:
						var scale_r := r_min / r_cur
						pt.x = 0.012 + rad_v.x * scale_r
						pt.z = rad_v.y * scale_r

				var is_edge := absf(s_lat) > 0.72 or t > 0.90
				var ao := lerpf(0.72, 0.98, center_ridge) * lerpf(0.76, 1.0, smoothstep(0.0, 0.28, t))
				var sheen := 0.35 + 0.35 * center_ridge
				var trim_mask := 0.85 if is_edge else 0.0

				row_pts[c] = pt
				row_uvs[c] = Vector2(u_c, t)
				row_cols[c] = U.col_v(ao, sheen, trim_mask, 1.0)

			grid.append(row_pts)
			uv_grid.append(row_uvs)
			col_grid.append(row_cols)

		_append_thick_cloth_sheet(b_cloth, grid, uv_grid, col_grid, thick, U.col_v(0.50, 0.06, 0.0, 1.0))

		# Small gilded Gothic finial medallion at the pointed bottom tip of each front stole
		if lod >= U.LOD_WEB:
			var tip_row: PackedVector3Array = grid[rows]
			var tip_pt: Vector3 = tip_row[cols / 2]
			var out_n := out_ns[rows]
			U.append_medallion(
				b_trim,
				tip_pt + out_n * 0.006,
				out_n,
				Vector3.UP,
				0.014,
				0.019 if is_enemy else 0.017,
				0.006,
				U.col_v(0.98, 0.85, 0.92, 1.0),
				4
			)


# ==============================================================================
# Surcoat Part 2: Pelvis Split Front & Rear Heraldic Tabard Panels (Soft-Skinned)
# ==============================================================================

static func _append_pelvis_tabards(
	b_cloth: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int
) -> void:
	# 1. Front split heraldic tabard hanging cleanly under sword-belt between front tassets
	_append_single_tabard(b_cloth, b_trim, pose, is_enemy, lod, true)

	# 2. Rear split heraldic tabard hanging cleanly behind rear faulds & strictly clear of cloak
	_append_single_tabard(b_cloth, b_trim, pose, is_enemy, lod, false)


static func _eval_tabard_hem_cut(s_lat: float, is_enemy: bool, is_front: bool) -> float:
	# Returns upward cutout >= 0.0 (so 0.0 = lowest point, positive = raised/frayed notch)
	var a := absf(s_lat)
	if not is_enemy:
		# Caster: noble Gothic pointed heraldic pennant / shallow swallowtail with subtle edge fray
		var chevron := pow(a, 1.65) * (0.048 if is_front else 0.055)
		var fray := exp(-pow((s_lat - 0.42) * 8.0, 2.0)) * 0.018 + exp(-pow((s_lat + 0.56) * 9.0, 2.0)) * 0.015
		return chevron + fray
	# Enemy: fierce forked / jagged split war-tabard (center battle-split + jagged tips)
	var split_c := exp(-pow(a * 4.8, 2.0)) * (0.068 if is_front else 0.082)
	var edge_sweep := pow(a, 2.2) * 0.042
	var jag := pow(absf(sin(s_lat * PI * 3.5 + 0.5)), 1.5) * 0.022
	return split_c + edge_sweep + jag


static func _append_single_tabard(
	b_cloth: Dictionary,
	b_trim: Dictionary,
	pose: Dictionary,
	is_enemy: bool,
	lod: int,
	is_front: bool
) -> void:
	var bulk: float = pose["bulk"]
	var hy: float = pose["torso_origin"].y

	var cols := U.lod_seg(6, 4, lod, 2)
	var rows := U.lod_seg(10 if is_front else 8, 5 if is_front else 4, lod, 3)
	var thick := 0.0085 if lod >= U.LOD_WEB else 0.009

	var y_top := hy - 0.018
	var y_bot := (0.565 if is_enemy else 0.575) if is_front else (0.575 if is_enemy else 0.590)

	var grid: Array = []
	var uv_grid: Array = []
	var col_grid: Array = []
	var skin_b1_grid: Array = []
	var skin_w0_grid: Array = []

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		# Width swells gracefully below belt & tassets while staying cleanly between thighs
		var hw := lerpf(0.072 * bulk, (0.114 if is_front else 0.120) * bulk, pow(v, 0.72))

		# X-depth profile strictly clear of faulds, thighs, and primary cloak!
		var base_x: float
		if is_front:
			# Exits snugly under belt buckle (+0.204*bulk), arcs proudly over faulds (+0.232*bulk),
			# drapes cleanly forward of the striding left thigh (+0.238*bulk)
			base_x = (0.204 + 0.032 * sin(v * PI * 0.68) + 0.012 * v) * bulk
		else:
			# Exits under rear belt (-0.212*bulk), clears rear faulds (-0.208*bulk) & stays strictly
			# in front of primary cloak (-0.31..-0.41)
			base_x = (-0.212 - 0.024 * sin(v * PI * 0.75) - 0.016 * v) * bulk

		var row_pts := PackedVector3Array()
		var row_uvs := PackedVector2Array()
		var row_cols := PackedColorArray()
		var row_b1 := PackedInt32Array()
		var row_w0 := PackedFloat32Array()
		row_pts.resize(cols + 1)
		row_uvs.resize(cols + 1)
		row_cols.resize(cols + 1)
		row_b1.resize(cols + 1)
		row_w0.resize(cols + 1)

		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var s_lat := (u - 0.5) * 2.0  # -1..+1 left-to-right when viewed from outside
			# Front (+X outward): viewer left->right runs +Z -> -Z (so dc = -Z, dr x dc = +X!)
			# Rear  (-X outward): viewer left->right runs -Z -> +Z (so dc = +Z, dr x dc = -X!)
			var z := (-s_lat if is_front else s_lat) * hw

			# Gentle wrap curvature hugging pelvis at top + 3 organic vertical cloth drapery pleats below
			var wrap_x := -(s_lat * s_lat) * 0.016 * (1.0 - 0.55 * v)
			var pleat := sin(s_lat * PI * 1.5 + (0.25 if is_enemy else 0.0)) * 0.65 + cos(s_lat * PI * 3.0) * 0.35
			var pleat_d := pleat * 0.0105 * pow(v, 0.85)
			var x_out_sign := 1.0 if is_front else -1.0
			var x := base_x + x_out_sign * (wrap_x + pleat_d)

			var cut := _eval_tabard_hem_cut(s_lat, is_enemy, is_front) * smoothstep(0.62, 1.0, v)
			var y := lerpf(y_top, y_bot, v) + cut

			# Baked AO (dark under belt & in drapery valleys), crest sheen & golden embroidered border mask
			var belt_ao := lerpf(0.56, 1.0, smoothstep(0.0, 0.24, v))
			var ridge01 := clampf(pleat * 0.5 + 0.5, 0.0, 1.0)
			var ao := clampf(lerpf(0.56, 0.99, ridge01) * belt_ao, 0.42, 1.0)
			var sheen := clampf(pow(ridge01, 1.6) * 0.62 * smoothstep(0.10, 0.55, v), 0.0, 0.85)
			var is_border := absf(s_lat) > 0.78 or v > 0.86
			var trim_b := 0.88 if is_border else 0.0

			# Optional soft 2-bone skinning on lower left/right corners to hip_l (11) / hip_r (14)
			var b1_idx := 0
			var w_prim := 1.0
			if v > 0.35:
				var v_blend := smoothstep(0.35, 1.0, v)
				if z < -0.015:
					var lat_k := smoothstep(0.015, hw * 0.92, -z)
					b1_idx = BONE_HIP_L
					w_prim = 1.0 - v_blend * lat_k * 0.36
				elif z > 0.015:
					var lat_k := smoothstep(0.015, hw * 0.92, z)
					b1_idx = BONE_HIP_R
					w_prim = 1.0 - v_blend * lat_k * 0.36

			row_pts[c] = Vector3(x, y, z)
			row_uvs[c] = Vector2(u, v)
			row_cols[c] = U.col_v(ao, sheen, trim_b, 1.0)
			row_b1[c] = b1_idx
			row_w0[c] = clampf(w_prim, 0.60, 1.0)

		grid.append(row_pts)
		uv_grid.append(row_uvs)
		col_grid.append(row_cols)
		skin_b1_grid.append(row_b1)
		skin_w0_grid.append(row_w0)

	_append_thick_cloth_sheet(
		b_cloth, grid, uv_grid, col_grid, thick,
		U.col_v(0.46, 0.05, 0.0, 1.0),
		skin_b1_grid, skin_w0_grid
	)

	# 3D beveled gold-embroidered perimeter piping + hem pendant medallion in `buckets["trim"]`
	if lod >= U.LOD_WEB:
		var out_n := Vector3(1.0 if is_front else -1.0, 0.0, 0.0)
		var border_pts: Array[Vector3] = []
		var border_b1: Array[int] = []
		var border_w0: Array[float] = []

		# Trace left edge down -> across bottom hem -> up right edge (cleanly decimated for lean budget)
		var step_r := 2 if lod >= U.LOD_HIGH else 3
		var step_c := 1 if lod >= U.LOD_HIGH else 2
		var r_idx := 1
		while r_idx < rows:
			border_pts.append((grid[r_idx] as PackedVector3Array)[0] + out_n * (thick * 0.45))
			border_b1.append((skin_b1_grid[r_idx] as PackedInt32Array)[0])
			border_w0.append((skin_w0_grid[r_idx] as PackedFloat32Array)[0])
			r_idx += step_r
		var c_idx := 0
		while c_idx <= cols:
			border_pts.append((grid[rows] as PackedVector3Array)[c_idx] + out_n * (thick * 0.48))
			border_b1.append((skin_b1_grid[rows] as PackedInt32Array)[c_idx])
			border_w0.append((skin_w0_grid[rows] as PackedFloat32Array)[c_idx])
			if c_idx < cols and c_idx + step_c > cols:
				c_idx = cols
			else:
				c_idx += step_c
		r_idx = rows - step_r
		while r_idx >= 1:
			border_pts.append((grid[r_idx] as PackedVector3Array)[cols] + out_n * (thick * 0.45))
			border_b1.append((skin_b1_grid[r_idx] as PackedInt32Array)[cols])
			border_w0.append((skin_w0_grid[r_idx] as PackedFloat32Array)[cols])
			r_idx -= step_r

		_append_soft_skinned_trim_piping(
			b_trim,
			border_pts,
			border_b1,
			border_w0,
			0.0052 if is_front else 0.0046,
			0.0042,
			4,
			U.col_v(0.96, 0.80, 0.90, 1.0)
		)

		# Weighted Gothic bronze/gold heraldic drop medallion at front/rear hem tip (desktop only for rear)
		if is_front or lod >= U.LOD_HIGH:
			var mid_c := cols / 2
			var hem_c: Vector3 = (grid[rows] as PackedVector3Array)[mid_c]
			var med_v0 := (b_trim["v"] as PackedVector3Array).size()
			U.append_medallion(
				b_trim,
				hem_c + out_n * (thick * 0.65) + Vector3(0.0, 0.020, 0.0),
				out_n,
				Vector3.UP,
				0.018,
				0.024 if is_enemy else 0.021,
				0.007,
				U.col_v(0.98, 0.88, 0.94, 1.0),
				4
			)
			var med_v1 := (b_trim["v"] as PackedVector3Array).size()
			var c_b1 := (skin_b1_grid[rows] as PackedInt32Array)[mid_c]
			var c_w0 := (skin_w0_grid[rows] as PackedFloat32Array)[mid_c]
			if c_w0 < 0.999:
				U.set_soft_skin_range(b_trim, med_v0, med_v1, c_b1, c_w0)


# ==============================================================================
# Core Cloth Helpers: Watertight Thick Sheet, Soft-Skinned Piping & Smooth Normals
# ==============================================================================

static func _append_thick_cloth_sheet(
	b: Dictionary,
	grid: Array,
	uv_grid: Array,
	col_grid: Array,
	thickness: float,
	inner_col: Color,
	skin_b1_grid: Array = [],
	skin_w0_grid: Array = []
) -> void:
	# Builds a watertight, physically thick curved cloth panel (front + back + 4 rim edges)
	# with CW outward winding (dr x dc = +N) so it renders solidly under both Desktop
	# cull_disabled AND WebGL2 cull_back merged armor shaders, with exact soft-skinning parity.
	var n_r := grid.size()
	if n_r < 2:
		return
	var n_c := (grid[0] as PackedVector3Array).size()
	if n_c < 2:
		return
	var has_skin := skin_b1_grid.size() == n_r and skin_w0_grid.size() == n_r

	# 1. Smooth surface normals per grid vertex (dr x dc)
	var g_norms: Array = []
	for r in range(n_r):
		var nrow := PackedVector3Array()
		nrow.resize(n_c)
		var rm := maxi(0, r - 1)
		var rp := mini(n_r - 1, r + 1)
		var row_cur: PackedVector3Array = grid[r]
		var row_m: PackedVector3Array = grid[rm]
		var row_p: PackedVector3Array = grid[rp]
		for c in range(n_c):
			var cm := maxi(0, c - 1)
			var cp := mini(n_c - 1, c + 1)
			var dr := row_p[c] - row_m[c]
			var dc := row_cur[cp] - row_cur[cm]
			var nn := dr.cross(dc)
			nrow[c] = nn.normalized() if nn.length_squared() > 1e-10 else Vector3.RIGHT
		g_norms.append(nrow)

	var half_t := maxf(0.001, thickness * 0.5)
	var outer_pts: Array = []
	var inner_pts: Array = []
	for r in range(n_r):
		var orow := PackedVector3Array()
		var irow := PackedVector3Array()
		orow.resize(n_c)
		irow.resize(n_c)
		var row_cur: PackedVector3Array = grid[r]
		var nrow: PackedVector3Array = g_norms[r]
		for c in range(n_c):
			orow[c] = row_cur[c] + nrow[c] * half_t
			irow[c] = row_cur[c] - nrow[c] * half_t
		outer_pts.append(orow)
		inner_pts.append(irow)

	var verts: PackedVector3Array = b["v"]
	var norms: PackedVector3Array = b["n"]
	var uvs: PackedVector2Array = b["uv"]
	var cols_arr: PackedColorArray = b["col"]
	var indices: PackedInt32Array = b["idx"]

	var count := n_r * n_c
	var o_base := verts.size()
	var i_base := o_base + count
	verts.resize(o_base + count * 2)
	norms.resize(o_base + count * 2)
	uvs.resize(o_base + count * 2)
	cols_arr.resize(o_base + count * 2)

	for r in range(n_r):
		var orow: PackedVector3Array = outer_pts[r]
		var irow: PackedVector3Array = inner_pts[r]
		var nrow: PackedVector3Array = g_norms[r]
		var urow: PackedVector2Array = uv_grid[r]
		var crow: PackedColorArray = col_grid[r]
		for c in range(n_c):
			var k := r * n_c + c
			verts[o_base + k] = orow[c]
			norms[o_base + k] = nrow[c]
			uvs[o_base + k] = urow[c]
			cols_arr[o_base + k] = crow[c]

			verts[i_base + k] = irow[c]
			norms[i_base + k] = -nrow[c]
			uvs[i_base + k] = urow[c]
			cols_arr[i_base + k] = inner_col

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
			if (verts[oc] - verts[oa]).cross(verts[ob] - verts[oa]).length_squared() > 1e-12:
				indices.append(oa); indices.append(ob); indices.append(oc)
			if (verts[oc] - verts[ob]).cross(verts[od] - verts[ob]).length_squared() > 1e-12:
				indices.append(ob); indices.append(od); indices.append(oc)
			if (verts[ib] - verts[ia]).cross(verts[ic] - verts[ia]).length_squared() > 1e-12:
				indices.append(ia); indices.append(ic); indices.append(ib)
			if (verts[id] - verts[ib]).cross(verts[ic] - verts[ib]).length_squared() > 1e-12:
				indices.append(ib); indices.append(ic); indices.append(id)

	b["v"] = verts; b["n"] = norms; b["uv"] = uvs; b["col"] = cols_arr; b["idx"] = indices

	if has_skin:
		for r in range(n_r):
			var b1_row: PackedInt32Array = skin_b1_grid[r]
			var w0_row: PackedFloat32Array = skin_w0_grid[r]
			for c in range(n_c):
				var w0 := w0_row[c]
				if w0 < 0.999:
					var k := r * n_c + c
					U.set_soft_skin_vertex(b, o_base + k, b1_row[c], w0)
					U.set_soft_skin_vertex(b, i_base + k, b1_row[c], w0)

	# 2. Stitch closed perimeter edge quads (CW outward, matching vertex skinning)
	# Top edge (r = 0, outward = -dr)
	for c in range(n_c - 1):
		var o0: Vector3 = (outer_pts[0] as PackedVector3Array)[c]
		var o1: Vector3 = (outer_pts[0] as PackedVector3Array)[c + 1]
		var i0: Vector3 = (inner_pts[0] as PackedVector3Array)[c]
		var i1: Vector3 = (inner_pts[0] as PackedVector3Array)[c + 1]
		var u0: Vector2 = (uv_grid[0] as PackedVector2Array)[c]
		var u1: Vector2 = (uv_grid[0] as PackedVector2Array)[c + 1]
		var rc: Color = (col_grid[0] as PackedColorArray)[c]
		_push_skinned_rim_quad(b, o0, i0, i1, o1, u0, u0, u1, u1, rc,
			has_skin,
			(skin_b1_grid[0] as PackedInt32Array)[c] if has_skin else 0,
			(skin_w0_grid[0] as PackedFloat32Array)[c] if has_skin else 1.0,
			(skin_b1_grid[0] as PackedInt32Array)[c + 1] if has_skin else 0,
			(skin_w0_grid[0] as PackedFloat32Array)[c + 1] if has_skin else 1.0)

	# Bottom edge (r = n_r - 1, outward = +dr)
	var lr := n_r - 1
	for c in range(n_c - 1):
		var o0: Vector3 = (outer_pts[lr] as PackedVector3Array)[c]
		var o1: Vector3 = (outer_pts[lr] as PackedVector3Array)[c + 1]
		var i0: Vector3 = (inner_pts[lr] as PackedVector3Array)[c]
		var i1: Vector3 = (inner_pts[lr] as PackedVector3Array)[c + 1]
		var u0: Vector2 = (uv_grid[lr] as PackedVector2Array)[c]
		var u1: Vector2 = (uv_grid[lr] as PackedVector2Array)[c + 1]
		var rc: Color = (col_grid[lr] as PackedColorArray)[c]
		_push_skinned_rim_quad(b, o0, o1, i1, i0, u0, u1, u1, u0, rc,
			has_skin,
			(skin_b1_grid[lr] as PackedInt32Array)[c] if has_skin else 0,
			(skin_w0_grid[lr] as PackedFloat32Array)[c] if has_skin else 1.0,
			(skin_b1_grid[lr] as PackedInt32Array)[c + 1] if has_skin else 0,
			(skin_w0_grid[lr] as PackedFloat32Array)[c + 1] if has_skin else 1.0,
			true)

	# Left edge (c = 0, outward = -dc)
	for r in range(n_r - 1):
		var o0: Vector3 = (outer_pts[r] as PackedVector3Array)[0]
		var o1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[0]
		var i0: Vector3 = (inner_pts[r] as PackedVector3Array)[0]
		var i1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[0]
		var u0: Vector2 = (uv_grid[r] as PackedVector2Array)[0]
		var u1: Vector2 = (uv_grid[r + 1] as PackedVector2Array)[0]
		var rc: Color = (col_grid[r] as PackedColorArray)[0]
		_push_skinned_rim_quad(b, o0, o1, i1, i0, u0, u1, u1, u0, rc,
			has_skin,
			(skin_b1_grid[r] as PackedInt32Array)[0] if has_skin else 0,
			(skin_w0_grid[r] as PackedFloat32Array)[0] if has_skin else 1.0,
			(skin_b1_grid[r + 1] as PackedInt32Array)[0] if has_skin else 0,
			(skin_w0_grid[r + 1] as PackedFloat32Array)[0] if has_skin else 1.0,
			true)

	# Right edge (c = n_c - 1, outward = +dc)
	var lc := n_c - 1
	for r in range(n_r - 1):
		var o0: Vector3 = (outer_pts[r] as PackedVector3Array)[lc]
		var o1: Vector3 = (outer_pts[r + 1] as PackedVector3Array)[lc]
		var i0: Vector3 = (inner_pts[r] as PackedVector3Array)[lc]
		var i1: Vector3 = (inner_pts[r + 1] as PackedVector3Array)[lc]
		var u0: Vector2 = (uv_grid[r] as PackedVector2Array)[lc]
		var u1: Vector2 = (uv_grid[r + 1] as PackedVector2Array)[lc]
		var rc: Color = (col_grid[r] as PackedColorArray)[lc]
		_push_skinned_rim_quad(b, o0, i0, i1, o1, u0, u0, u1, u1, rc,
			has_skin,
			(skin_b1_grid[r] as PackedInt32Array)[lc] if has_skin else 0,
			(skin_w0_grid[r] as PackedFloat32Array)[lc] if has_skin else 1.0,
			(skin_b1_grid[r + 1] as PackedInt32Array)[lc] if has_skin else 0,
			(skin_w0_grid[r + 1] as PackedFloat32Array)[lc] if has_skin else 1.0)


static func _push_skinned_rim_quad(
	b: Dictionary,
	a: Vector3,
	b_pt: Vector3,
	c: Vector3,
	d: Vector3,
	ua: Vector2,
	ub: Vector2,
	uc: Vector2,
	ud: Vector2,
	col: Color,
	has_skin: bool,
	b1_0: int,
	w0_0: float,
	b1_1: int,
	w0_1: float,
	order_0110: bool = false
) -> void:
	var vs := (b["v"] as PackedVector3Array).size()
	U.push_flat_quad(b, a, b_pt, c, d, ua, ub, uc, ud, col)
	var ve := (b["v"] as PackedVector3Array).size()
	if not has_skin or ve != vs + 4:
		return
	if order_0110:
		if w0_0 < 0.999:
			U.set_soft_skin_vertex(b, vs, b1_0, w0_0)
			U.set_soft_skin_vertex(b, vs + 3, b1_0, w0_0)
		if w0_1 < 0.999:
			U.set_soft_skin_vertex(b, vs + 1, b1_1, w0_1)
			U.set_soft_skin_vertex(b, vs + 2, b1_1, w0_1)
	else:
		if w0_0 < 0.999:
			U.set_soft_skin_vertex(b, vs, b1_0, w0_0)
			U.set_soft_skin_vertex(b, vs + 1, b1_0, w0_0)
		if w0_1 < 0.999:
			U.set_soft_skin_vertex(b, vs + 2, b1_1, w0_1)
			U.set_soft_skin_vertex(b, vs + 3, b1_1, w0_1)


static func _append_soft_skinned_trim_piping(
	b: Dictionary,
	spine: Array[Vector3],
	b1_list: Array[int],
	w0_list: Array[float],
	half_w: float,
	half_d: float,
	sides: int,
	col: Color
) -> void:
	# Parallel-transport beveled gold trim molding matching the underlying cloth's
	# soft 2-bone skinning weights ring-for-ring so trim never separates during lunges!
	var n := spine.size()
	if n < 2:
		return
	var v_start := (b["v"] as PackedVector3Array).size()
	U.append_filigree_arch(b, spine, half_w, half_d, sides, col, true)
	var v_end := (b["v"] as PackedVector3Array).size()

	# U.append_filigree_arch emits n rings of (sides + 1) vertices first, then bot cap (sides+1), then top cap (sides+1)
	var stride := sides + 1
	var loft_verts := n * stride
	if v_start + loft_verts > v_end:
		return
	for k in range(n):
		var w0 := w0_list[k]
		if w0 < 0.999:
			U.set_soft_skin_range(b, v_start + k * stride, v_start + (k + 1) * stride, b1_list[k], w0)
	# Match end caps to ring 0 and ring n-1
	var cap_start := v_start + loft_verts
	if cap_start < v_end:
		if w0_list[0] < 0.999:
			U.set_soft_skin_range(b, cap_start, mini(v_end, cap_start + stride), b1_list[0], w0_list[0])
		if cap_start + stride < v_end and w0_list[n - 1] < 0.999:
			U.set_soft_skin_range(b, cap_start + stride, v_end, b1_list[n - 1], w0_list[n - 1])


static func _bake_smooth_normals(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	indices: PackedInt32Array,
	v_start: int,
	v_count: int,
	tri_start: int,
	fallback_n: Vector3,
	wrap_stride: int = 0,
	wrap_sides: int = 0
) -> void:
	var acc := PackedVector3Array()
	acc.resize(v_count)
	for k in range(v_count):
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
	if wrap_stride > 0 and wrap_sides > 0:
		var rows_n := v_count / wrap_stride
		for r in range(rows_n):
			var s0 := r * wrap_stride
			var s1 := s0 + wrap_sides
			var merged := acc[s0] + acc[s1]
			acc[s0] = merged
			acc[s1] = merged
	var fb := fallback_n.normalized()
	for k in range(v_count):
		var nn := acc[k]
		norms[v_start + k] = nn.normalized() if nn.length_squared() > 1e-10 else fb
