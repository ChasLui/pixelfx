extends RefCounted

# ==============================================================================
# Pixelfx3D 100x 3D Anti-Clipping & Zero-Interpenetration Engine
# ==============================================================================
# Zero-RigidBody3D, zero-hot-loop-allocation, deterministic & time-scrubbable
# geometric anti-clipping solver covering:
#   1. Exact 2-Foot Sabaton Floor Locking & Ankle Ground-Leveling (both knights)
#   2. Analytical Jacobian Greatsword Blade-vs-Floor, Blade-vs-Own-Armor &
#      Blade-vs-Opponent-Shield/Torso Anti-Penetration
#   3. Gothic Heater Shield & Upper-Limb Self-Torso Anti-Clipping
#   4. Tattered Cloak CPU Hem/Leg Clearance + GPU World-Space Capsule/Floor Uniforms
#   5. Knight-vs-Knight & Knight-vs-Arena-Obstacle Horizontal Separation
#   6. AAA Spring-Arm Camera Anti-Clipping (Floor, Pillars, Plinths, Braziers,
#      Fallen Column Drums, Balustrade Curbs, Masonry Slabs & Knight Capsules)
#   7. Weapon Trail & Ghost Echo Ground/Obstacle Clearance Helpers
# ==============================================================================

const FLOOR_EPS := 0.002
const BLADE_FLOOR_CLEAR := 0.040
const CLOAK_FLOOR_CLEAR := 0.038
const BLADE_SELF_TORSO_CLEAR := 0.190
const BLADE_SELF_HEAD_CLEAR := 0.175
const SHIELD_SELF_TORSO_CLEAR := 0.220
const LIMB_SELF_TORSO_CLEAR := 0.165
const KNIGHT_MIN_SEP := 0.86
const KNIGHT_RADIUS := 0.44
const CAM_MIN_HEIGHT := 0.28
const CAM_RADIUS := 0.28

const SHIELD_LOCAL_CENTER_CASTER := Vector3(-0.072, -0.025, -0.105)
const SHIELD_LOCAL_CENTER_ENEMY := Vector3(-0.072, -0.025, -0.118)
const SHIELD_LOCAL_NORMAL_RAW := Vector3(0.42, 0.05, -0.905)
const SHIELD_LOCAL_UP_RAW := Vector3(0.04, 1.0, 0.04)

# Sabaton local sole control points (ankle pivot rests at y = 0.10m above stone floor)
# Legacy un-yawed anchors preserved for public API compatibility; `_sole_points()` below
# supplies exact baked-yaw (+12 deg left / -26 deg right) & bulk-scaled envelopes!
const SOLE_HEEL := Vector3(-0.045, -0.10, 0.0)
const SOLE_TOE := Vector3(0.175, -0.10, 0.0)
const SOLE_IN := Vector3(0.060, -0.10, -0.042)
const SOLE_OUT := Vector3(0.060, -0.10, 0.042)

# Cloak hem & mid-drape control points in CloakPivot local space
const CLOAK_HEM_L := Vector3(-0.26, -1.32, -0.34)
const CLOAK_HEM_C := Vector3(-0.26, -1.32, 0.0)
const CLOAK_HEM_R := Vector3(-0.26, -1.32, 0.34)
const CLOAK_MID_C := Vector3(-0.20, -0.78, 0.0)

# Shield corner offsets around shield center in OffhandPivot local space
const SHIELD_CORNERS := [
	Vector3(-0.072, -0.025, -0.112),
	Vector3(-0.072, 0.315, -0.112),
	Vector3(-0.072, -0.315, -0.112),
	Vector3(0.125, 0.040, -0.112),
	Vector3(-0.245, 0.040, -0.112),
]

var _enabled: bool = true
var _floor_y: float = 0.0
var _arena_radius: float = 30.0

# Flattened SOA static arena colliders (zero per-frame dict lookups!)
var _cyl_pos: PackedVector3Array = PackedVector3Array()
var _cyl_rad: PackedFloat32Array = PackedFloat32Array()
var _cyl_h: PackedFloat32Array = PackedFloat32Array()
var _cyl_is_brazier: PackedByteArray = PackedByteArray()
var _cyl_bowl_y: PackedFloat32Array = PackedFloat32Array()
var _cyl_bowl_r: PackedFloat32Array = PackedFloat32Array()

var _drum_a: PackedVector3Array = PackedVector3Array()
var _drum_b: PackedVector3Array = PackedVector3Array()
var _drum_rad: PackedFloat32Array = PackedFloat32Array()

var _box_pos: PackedVector3Array = PackedVector3Array()
var _box_half: PackedVector3Array = PackedVector3Array()
var _box_cos: PackedFloat32Array = PackedFloat32Array()
var _box_sin: PackedFloat32Array = PackedFloat32Array()

# Pre-normalized shield basis
var _sh_local_n: Vector3 = Vector3.RIGHT
var _sh_local_u: Vector3 = Vector3.UP
var _sh_local_r: Vector3 = Vector3.BACK

# Precomputed yawed & scaled sabaton sole footprint envelopes (zero per-frame alloc!)
# Each entry: [heel, toe, ball_lat, ball_med, heel_lat, heel_med] in FootPivot local space.
var _sole_cl: PackedVector3Array = PackedVector3Array()
var _sole_cr: PackedVector3Array = PackedVector3Array()
var _sole_el: PackedVector3Array = PackedVector3Array()
var _sole_er: PackedVector3Array = PackedVector3Array()

# Live telemetry counters (for HUD & verification)
var _foot_fixes: int = 0
var _blade_floor_fixes: int = 0
var _blade_self_fixes: int = 0
var _blade_opp_fixes: int = 0
var _shield_self_fixes: int = 0
var _limb_self_fixes: int = 0
var _cloak_fixes: int = 0
var _knight_sep_fixes: int = 0
var _cam_fixes: int = 0
var _last_cam_pull: float = 0.0

# Zero-alloc reusable scratch buffers for segment-segment & YXZ Euler Jacobian axes
var _ss_pa: Vector3 = Vector3.ZERO
var _ss_pb: Vector3 = Vector3.ZERO
var _ss_dist: float = 0.0
var _ss_s: float = 0.0
var _ss_t: float = 0.0
var _ax_x: Vector3 = Vector3.RIGHT
var _ax_y: Vector3 = Vector3.UP
var _ax_z: Vector3 = Vector3.BACK


func _init() -> void:
	_sh_local_n = SHIELD_LOCAL_NORMAL_RAW.normalized()
	_sh_local_u = (SHIELD_LOCAL_UP_RAW - _sh_local_n * _sh_local_n.dot(SHIELD_LOCAL_UP_RAW)).normalized()
	_sh_local_r = _sh_local_u.cross(_sh_local_n).normalized()
	_sole_cl = _build_sole_envelope(false, false)
	_sole_cr = _build_sole_envelope(false, true)
	_sole_el = _build_sole_envelope(true, false)
	_sole_er = _build_sole_envelope(true, true)


static func _build_sole_envelope(is_enemy: bool, is_right: bool) -> PackedVector3Array:
	var sc := 1.08 if is_enemy else 1.0
	var side := 1.0 if is_right else -1.0
	var yaw := deg_to_rad(-26.0) if is_right else deg_to_rad(12.0)
	var b := Basis(Vector3.UP, yaw)
	var bx := b.x
	var bz := b.z
	var b_out := bz * side
	var b_in := -bz * side
	var toe_fwd := (0.258 if is_enemy else 0.246) * sc
	var heel_back := -0.070 * sc
	var ball_fwd := 0.136 * sc
	return PackedVector3Array([
		bx * heel_back + Vector3(0.0, -0.10, 0.0),
		bx * toe_fwd + b_in * (0.005 * sc) + Vector3(0.0, -0.10, 0.0),
		bx * ball_fwd + b_out * (0.064 * sc) + Vector3(0.0, -0.10, 0.0),
		bx * ball_fwd + b_in * (0.058 * sc) + Vector3(0.0, -0.10, 0.0),
		bx * (-0.030 * sc) + b_out * (0.054 * sc) + Vector3(0.0, -0.10, 0.0),
		bx * (-0.030 * sc) + b_in * (0.050 * sc) + Vector3(0.0, -0.10, 0.0),
	])


func set_enabled(on: bool) -> void:
	_enabled = on


func is_enabled() -> bool:
	return _enabled


func reset_stats() -> void:
	_foot_fixes = 0
	_blade_floor_fixes = 0
	_blade_self_fixes = 0
	_blade_opp_fixes = 0
	_shield_self_fixes = 0
	_limb_self_fixes = 0
	_cloak_fixes = 0
	_knight_sep_fixes = 0
	_cam_fixes = 0
	_last_cam_pull = 0.0


func get_stats() -> Dictionary:
	var total := _foot_fixes + _blade_floor_fixes + _blade_self_fixes + _blade_opp_fixes \
		+ _shield_self_fixes + _limb_self_fixes + _cloak_fixes + _knight_sep_fixes + _cam_fixes
	return {
		"enabled": _enabled,
		"total_fixes": total,
		"foot_fixes": _foot_fixes,
		"blade_floor_fixes": _blade_floor_fixes,
		"blade_self_fixes": _blade_self_fixes,
		"blade_opp_fixes": _blade_opp_fixes,
		"shield_self_fixes": _shield_self_fixes,
		"limb_self_fixes": _limb_self_fixes,
		"cloak_fixes": _cloak_fixes,
		"knight_sep_fixes": _knight_sep_fixes,
		"cam_fixes": _cam_fixes,
		"last_cam_pull": _last_cam_pull,
	}


func configure_arena(arena_colliders: Dictionary) -> void:
	_cyl_pos.clear()
	_cyl_rad.clear()
	_cyl_h.clear()
	_cyl_is_brazier.clear()
	_cyl_bowl_y.clear()
	_cyl_bowl_r.clear()
	_drum_a.clear()
	_drum_b.clear()
	_drum_rad.clear()
	_box_pos.clear()
	_box_half.clear()
	_box_cos.clear()
	_box_sin.clear()

	if arena_colliders.is_empty():
		_floor_y = 0.0
		_arena_radius = 30.0
		return

	var fy := float(arena_colliders.get("floor_y", 0.0))
	_floor_y = fy if is_finite(fy) else 0.0
	var ar := float(arena_colliders.get("arena_radius", 30.0))
	_arena_radius = clampf(ar if is_finite(ar) else 30.0, 6.0, 200.0)

	var pillars_raw = arena_colliders.get("pillars", [])
	if pillars_raw is Array:
		for item in pillars_raw:
			if not (item is Dictionary):
				continue
			var d: Dictionary = item
			var p = d.get("pos", Vector3.ZERO)
			if not (p is Vector3) or not (p as Vector3).is_finite():
				continue
			var pos: Vector3 = p
			var r := clampf(float(d.get("radius", 0.80)), 0.1, 8.0)
			var h := clampf(float(d.get("height", 5.0)), 0.2, 30.0)
			_cyl_pos.append(pos)
			_cyl_rad.append(r)
			_cyl_h.append(h)
			_cyl_is_brazier.append(0)
			_cyl_bowl_y.append(0.0)
			_cyl_bowl_r.append(0.0)
			var ph = d.get("plinth_half", null)
			if ph is Vector3 and (ph as Vector3).is_finite():
				var pv: Vector3 = ph
				var yaw := float(d.get("yaw", 0.0))
				_box_pos.append(Vector3(pos.x, pos.y + pv.y, pos.z))
				_box_half.append(pv)
				_box_cos.append(cos(yaw))
				_box_sin.append(sin(yaw))

	var braziers_raw = arena_colliders.get("braziers", [])
	if braziers_raw is Array:
		for item in braziers_raw:
			if not (item is Dictionary):
				continue
			var d: Dictionary = item
			var p = d.get("pos", Vector3.ZERO)
			if not (p is Vector3) or not (p as Vector3).is_finite():
				continue
			var pos: Vector3 = p
			var r := clampf(float(d.get("radius", 0.52)), 0.1, 8.0)
			var h := clampf(float(d.get("height", 1.65)), 0.2, 12.0)
			var by := float(d.get("bowl_y", pos.y + 1.38))
			var br := clampf(float(d.get("bowl_radius", 0.72)), r, 4.0)
			_cyl_pos.append(pos)
			_cyl_rad.append(r)
			_cyl_h.append(h)
			_cyl_is_brazier.append(1)
			_cyl_bowl_y.append(by if is_finite(by) else (pos.y + 1.38))
			_cyl_bowl_r.append(br)

	var drums_raw = arena_colliders.get("drums", [])
	if drums_raw is Array:
		for item in drums_raw:
			if not (item is Dictionary):
				continue
			var d: Dictionary = item
			var a = d.get("a", Vector3.ZERO)
			var b = d.get("b", Vector3.ZERO)
			if not (a is Vector3) or not (b is Vector3):
				continue
			if not (a as Vector3).is_finite() or not (b as Vector3).is_finite():
				continue
			_drum_a.append(a)
			_drum_b.append(b)
			_drum_rad.append(clampf(float(d.get("radius", 0.55)), 0.1, 4.0))

	var boxes_raw = arena_colliders.get("boxes", [])
	if boxes_raw is Array:
		for item in boxes_raw:
			if not (item is Dictionary):
				continue
			var d: Dictionary = item
			var p = d.get("pos", Vector3.ZERO)
			var h = d.get("half", Vector3(0.5, 0.5, 0.5))
			if not (p is Vector3) or not (h is Vector3):
				continue
			if not (p as Vector3).is_finite() or not (h as Vector3).is_finite():
				continue
			var yaw := float(d.get("yaw", 0.0))
			if not is_finite(yaw):
				yaw = 0.0
			_box_pos.append(p)
			_box_half.append(h)
			_box_cos.append(cos(yaw))
			_box_sin.append(sin(yaw))


# ==============================================================================
# Core Joint Sync Helpers (Keeps Node3D Pivots, Skeleton3D & act_3d Cache 1:1)
# ==============================================================================

static func _set_joint_rot(rig: Dictionary, skel: Skeleton3D, bone_map: Dictionary, key: String, new_rot: Vector3) -> void:
	var node = rig.get(key, null)
	if not is_instance_valid(node) or not (node is Node3D):
		return
	var jn: Node3D = node
	if not new_rot.is_finite():
		return
	jn.rotation = new_rot
	if skel != null and bone_map.has(key):
		skel.set_bone_pose_rotation(int(bone_map[key]), jn.quaternion)
	# Sync act_3d _fast_j cache so next frame always re-evaluates cleanly without drift
	if rig.has("_fast_j"):
		var fj: Array = rig["_fast_j"]
		for item in fj:
			if item[0] == jn:
				item[4] = new_rot
				break


static func _get_skel(rig: Dictionary) -> Skeleton3D:
	var s = rig.get("skeleton", null)
	return s if (is_instance_valid(s) and s is Skeleton3D) else null


# ==============================================================================
# Geometry Math Helpers (Zero Allocation)
# ==============================================================================

static func _closest_pt_seg(a: Vector3, b: Vector3, p: Vector3) -> Vector3:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-8:
		return a
	var u := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * u


func _calc_seg_seg(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> void:
	var d1 := a1 - a0
	var d2 := b1 - b0
	var r := a0 - b0
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-8 and e <= 1e-8:
		s = 0.0
		t = 0.0
	elif a <= 1e-8:
		s = 0.0
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-8:
			t = 0.0
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom > 1e-8:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			else:
				s = 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	_ss_pa = a0 + d1 * s
	_ss_pb = b0 + d2 * t
	_ss_dist = _ss_pa.distance_to(_ss_pb)
	_ss_s = s
	_ss_t = t


func _euler_yxz_axes(node: Node3D) -> void:
	# Exact Godot EULER_ORDER_YXZ world derivative axes: R_parent * R_y(ry) * R_x(rx) * R_z(rz)
	var par := node.get_parent()
	var p_b := (par as Node3D).global_transform.basis if (par is Node3D) else Basis.IDENTITY
	var ry_b := p_b * Basis(Vector3.UP, node.rotation.y)
	_ax_y = p_b.y.normalized()
	_ax_x = ry_b.x.normalized()
	_ax_z = node.global_transform.basis.z.normalized()


static func _closest_seg_seg(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> Array:
	var d1 := a1 - a0
	var d2 := b1 - b0
	var r := a0 - b0
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-8 and e <= 1e-8:
		s = 0.0
		t = 0.0
	elif a <= 1e-8:
		s = 0.0
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-8:
			t = 0.0
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom > 1e-8:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			else:
				s = 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	var pa := a0 + d1 * s
	var pb := b0 + d2 * t
	return [pa, pb, pa.distance_to(pb), s, t]


func clear_cloak_declip(caster_knight: Node3D, enemy_knight: Node3D) -> void:
	if is_instance_valid(caster_knight) and caster_knight.has_meta("rig"):
		_upload_cloak_declip_uniforms(caster_knight.get_meta("rig"), false)
	if is_instance_valid(enemy_knight) and enemy_knight.has_meta("rig"):
		_upload_cloak_declip_uniforms(enemy_knight.get_meta("rig"), false)


# ==============================================================================
# 1..5. Full Articulated Duel Anti-Clipping Solver (Both Knights + Cloak + Arena)
# ==============================================================================

func resolve_duel(
	caster_wrap: Node3D,
	caster_knight: Node3D,
	enemy_wrap: Node3D,
	enemy_knight: Node3D
) -> void:
	if not _enabled:
		return

	var c_ok := is_instance_valid(caster_wrap) and is_instance_valid(caster_knight) and caster_knight.visible and caster_knight.has_meta("rig")
	var e_ok := is_instance_valid(enemy_wrap) and is_instance_valid(enemy_knight) and enemy_knight.visible and enemy_knight.has_meta("rig")

	# Step A: Knight-vs-Arena Obstacle & Knight-vs-Knight Horizontal Separation
	if c_ok:
		_separate_knight_from_arena(caster_wrap)
	if e_ok:
		_separate_knight_from_arena(enemy_wrap)
	if c_ok and e_ok:
		if _separate_knights_pair(caster_wrap, caster_knight.get_meta("rig"), enemy_wrap, enemy_knight.get_meta("rig")):
			_separate_knight_from_arena(caster_wrap)
			_separate_knight_from_arena(enemy_wrap)

	# Step B: Per-Knight Ground-Plane Locking, Blade/Shield/Limb Self-Declip & Cloak Clearance
	if c_ok:
		resolve_single_knight(caster_wrap, caster_knight, false, false)
	if e_ok:
		resolve_single_knight(enemy_wrap, enemy_knight, true, false)

	# Step C: Cross-Knight Weapon vs Opponent Shield Anti-Penetration + Final Cloak Uniform Upload (once!)
	if c_ok and e_ok:
		var c_rig: Dictionary = caster_knight.get_meta("rig")
		var e_rig: Dictionary = enemy_knight.get_meta("rig")
		if _resolve_blade_vs_opponent(c_rig, e_rig, true):
			var c_skel := _get_skel(c_rig)
			var c_bmap: Dictionary = c_rig.get("bone_map", {}) if c_skel != null else {}
			_resolve_blade_floor(c_rig, c_skel, c_bmap)
			_resolve_blade_self_body(c_rig, c_skel, c_bmap)
		if _resolve_blade_vs_opponent(e_rig, c_rig, false):
			var e_skel := _get_skel(e_rig)
			var e_bmap: Dictionary = e_rig.get("bone_map", {}) if e_skel != null else {}
			_resolve_blade_floor(e_rig, e_skel, e_bmap)
			_resolve_blade_self_body(e_rig, e_skel, e_bmap)
		_upload_cloak_declip_uniforms(c_rig, true)
		_upload_cloak_declip_uniforms(e_rig, true)
	elif c_ok:
		_upload_cloak_declip_uniforms(caster_knight.get_meta("rig"), true)
	elif e_ok:
		_upload_cloak_declip_uniforms(enemy_knight.get_meta("rig"), true)


func resolve_single_knight(wrapper: Node3D, knight: Node3D, is_enemy: bool, upload_cloak: bool = true) -> void:
	if not _enabled:
		return
	if not is_instance_valid(wrapper) or not is_instance_valid(knight) or not knight.visible or not knight.has_meta("rig"):
		return
	var rig: Dictionary = knight.get_meta("rig")
	var skel := _get_skel(rig)
	var bone_map: Dictionary = rig.get("bone_map", {}) if skel != null else {}

	# 1. Exact 2-Foot Sabaton Ground-Plane Locking & Ankle Leveling
	_resolve_feet_ground(wrapper, rig, skel, bone_map, is_enemy)

	# 2. Greatsword Blade vs Stone Floor Anti-Penetration (Analytical Jacobian)
	_resolve_blade_floor(rig, skel, bone_map)

	# 3. Greatsword Blade vs Own Torso & Head Self-Anti-Clipping
	_resolve_blade_self_body(rig, skel, bone_map)

	# 4. Gothic Heater Shield vs Own Torso Self-Anti-Clipping
	_resolve_shield_self_body(rig, skel, bone_map, is_enemy)

	# 5. Upper Limbs (Elbows/Hands) vs Own Torso Self-Anti-Clipping
	_resolve_limbs_self_body(rig, skel, bone_map)

	# 6. Re-verify Blade Floor after any shoulder/torso adjustment
	_resolve_blade_floor(rig, skel, bone_map)

	# 7. Tattered Cloak Hem vs Floor & Rear Legs Clearance
	_resolve_cloak_clearance(rig)

	# 8. Upload GPU World-Space Floor + Body/Leg Capsule Uniforms to Cloak Shader
	if upload_cloak:
		_upload_cloak_declip_uniforms(rig, true)


func _resolve_feet_ground(wrapper: Node3D, rig: Dictionary, skel: Skeleton3D, bone_map: Dictionary, is_enemy: bool = false) -> void:
	var fl_raw = rig.get("foot_l", null)
	var fr_raw = rig.get("foot_r", null)
	if not (is_instance_valid(fl_raw) and fl_raw is Node3D) or not (is_instance_valid(fr_raw) and fr_raw is Node3D):
		return
	var fl: Node3D = fl_raw
	var fr: Node3D = fr_raw
	var pts_l: PackedVector3Array = _sole_el if is_enemy else _sole_cl
	var pts_r: PackedVector3Array = _sole_er if is_enemy else _sole_cr

	# Pass 1: Gentle ankle leveling if toe or heel digs noticeably below the other end
	# Uses exact baked-yaw & bulk-scaled heel/toe anchors so foot_r (-26 deg) & Enemy (1.08x) level cleanly!
	for idx_f in 2:
		var fkey: String = "foot_l" if idx_f == 0 else "foot_r"
		var fn: Node3D = fl if idx_f == 0 else fr
		var pts: PackedVector3Array = pts_l if idx_f == 0 else pts_r
		var xf := fn.global_transform
		var p_heel := xf * pts[0]
		var p_toe := xf * pts[1]
		var heel_y := p_heel.y
		var toe_y := p_toe.y
		var span := maxf(0.18, Vector2(p_toe.x - p_heel.x, p_toe.z - p_heel.z).length())
		if toe_y < _floor_y - FLOOR_EPS and toe_y < heel_y - 0.008:
			# Dorsiflex (+rot.z) to lift toe level with stone floor
			var dz := clampf(atan2(heel_y - toe_y, span) * 0.72, 0.0, 0.55)
			var cur := fn.rotation
			_set_joint_rot(rig, skel, bone_map, fkey, Vector3(cur.x, cur.y, clampf(cur.z + dz, -1.2, 1.2)))
		elif heel_y < _floor_y - FLOOR_EPS and heel_y < toe_y - 0.008:
			# Plantarflex (-rot.z) to lift sunken heel
			var dz := clampf(atan2(toe_y - heel_y, span) * 0.65, 0.0, 0.45)
			var cur := fn.rotation
			_set_joint_rot(rig, skel, bone_map, fkey, Vector3(cur.x, cur.y, clampf(cur.z - dz, -1.2, 1.2)))

	# Pass 2: Exact minimum sole elevation across all 12 yawed & scaled sabaton footprint vertices
	var fl_xf := fl.global_transform
	var fr_xf := fr.global_transform
	var min_y := 1e9
	for pi in pts_l.size():
		min_y = minf(min_y, (fl_xf * pts_l[pi]).y)
		min_y = minf(min_y, (fr_xf * pts_r[pi]).y)
	# Also ensure knees & pelvis never sink below stone floor
	var kl_raw = rig.get("knee_l", null)
	var kr_raw = rig.get("knee_r", null)
	if is_instance_valid(kl_raw) and kl_raw is Node3D:
		min_y = minf(min_y, (kl_raw as Node3D).global_position.y - 0.085)
	if is_instance_valid(kr_raw) and kr_raw is Node3D:
		min_y = minf(min_y, (kr_raw as Node3D).global_position.y - 0.085)

	if min_y < _floor_y - FLOOR_EPS:
		var lift := (_floor_y - min_y) + 0.001
		if is_finite(lift) and lift > 0.0 and lift < 1.5:
			wrapper.position.y += lift
			_foot_fixes += 1


func _resolve_blade_floor(rig: Dictionary, skel: Skeleton3D, bone_map: Dictionary) -> void:
	var bb_raw = rig.get("blade_base", null)
	var bt_raw = rig.get("blade_tip", null)
	var wp_raw = rig.get("weapon", null)
	var sr_raw = rig.get("shoulder_r", null)
	if not (is_instance_valid(bb_raw) and is_instance_valid(bt_raw) and is_instance_valid(wp_raw) and is_instance_valid(sr_raw)):
		return
	var bb_n: Node3D = bb_raw
	var bt_n: Node3D = bt_raw
	var wp_n: Node3D = wp_raw
	var sr_n: Node3D = sr_raw

	var min_allow := _floor_y + BLADE_FLOOR_CLEAR
	var fixed := false
	for _iter in 5:
		var bb := bb_n.global_position
		var bt := bt_n.global_position
		var low_y := minf(bb.y, bt.y)
		if low_y >= min_allow - 0.002:
			break
		var need := min_allow - low_y
		fixed = true

		# Pick lowest point (usually tip, occasionally hilt during extreme low crouch)
		var pt := bt if bt.y <= bb.y else bb

		# Analytical YXZ Jacobian: exact world derivative axes for weapon.z/x and shoulder_r.z/x
		var w_orig := wp_n.global_position
		var r_w := pt - w_orig
		_euler_yxz_axes(wp_n)
		var dy_dwz := _ax_z.cross(r_w).y
		var dy_dwx := _ax_x.cross(r_w).y

		var s_orig := sr_n.global_position
		var r_s := pt - s_orig
		_euler_yxz_axes(sr_n)
		var dy_dsz := _ax_z.cross(r_s).y
		var dy_dsx := _ax_x.cross(r_s).y

		# Weighted damped least-squares step favoring wrist pitch first, then shoulder lift
		var w_wz := 1.0 if bt.y <= bb.y else 0.15
		var w_wx := 0.45 if bt.y <= bb.y else 0.10
		var w_sz := 0.55 if bt.y <= bb.y else 1.0
		var w_sx := 0.35

		var denom := w_wz * dy_dwz * dy_dwz + w_wx * dy_dwx * dy_dwx + w_sz * dy_dsz * dy_dsz + w_sx * dy_dsx * dy_dsx + 0.04
		var step_scale := (need * 1.15) / denom

		var dwz := clampf(step_scale * w_wz * dy_dwz, -0.52, 0.52)
		var dwx := clampf(step_scale * w_wx * dy_dwx, -0.35, 0.35)
		var dsz := clampf(step_scale * w_sz * dy_dsz, -0.45, 0.45)
		var dsx := clampf(step_scale * w_sx * dy_dsx, -0.35, 0.35)

		if absf(dwz) > 1e-4 or absf(dwx) > 1e-4:
			var wr := wp_n.rotation
			_set_joint_rot(rig, skel, bone_map, "weapon", Vector3(
				clampf(wr.x + dwx, -2.6, 2.6),
				wr.y,
				clampf(wr.z + dwz, -2.6, 2.6)
			))
		if absf(dsz) > 1e-4 or absf(dsx) > 1e-4:
			var sr := sr_n.rotation
			_set_joint_rot(rig, skel, bone_map, "shoulder_r", Vector3(
				clampf(sr.x + dsx, -2.6, 2.6),
				sr.y,
				clampf(sr.z + dsz, -2.6, 2.6)
			))

	if fixed:
		_blade_floor_fixes += 1


func _resolve_blade_self_body(rig: Dictionary, skel: Skeleton3D, bone_map: Dictionary) -> void:
	var bb_raw = rig.get("blade_base", null)
	var bt_raw = rig.get("blade_tip", null)
	var pelv_raw = rig.get("pelvis", null)
	var head_raw = rig.get("head", null)
	var sr_raw = rig.get("shoulder_r", null)
	var wp_raw = rig.get("weapon", null)
	if not (is_instance_valid(bb_raw) and is_instance_valid(bt_raw) and is_instance_valid(pelv_raw) and is_instance_valid(head_raw) and is_instance_valid(sr_raw) and is_instance_valid(wp_raw)):
		return

	var bb_n: Node3D = bb_raw
	var bt_n: Node3D = bt_raw
	var pelv_n: Node3D = pelv_raw
	var head_n: Node3D = head_raw
	var sr_n: Node3D = sr_raw
	var wp_n: Node3D = wp_raw

	var torso_a := pelv_n.global_position + Vector3(0.0, 0.08, 0.0)
	var torso_b := head_n.global_position - Vector3(0.0, 0.05, 0.0)
	var head_c := head_n.global_position + Vector3(0.0, 0.10, 0.0)

	var fixed := false
	for _iter in 6:
		var bb := bb_n.global_position
		var bt := bt_n.global_position
		var b_chk := bb.lerp(bt, 0.14)

		var hit_n := Vector3.ZERO
		var hit_pt := bt
		var pen := 0.0

		_calc_seg_seg(b_chk, bt, torso_a, torso_b)
		var d_torso := _ss_dist
		if d_torso < BLADE_SELF_TORSO_CLEAR:
			var diff := _ss_pa - _ss_pb
			hit_n = diff.normalized() if diff.length_squared() > 1e-6 else (sr_n.global_position - torso_b).normalized()
			hit_pt = _ss_pa
			pen = BLADE_SELF_TORSO_CLEAR - d_torso

		var q_head := _closest_pt_seg(b_chk, bt, head_c)
		var d_head := q_head.distance_to(head_c)
		if d_head < BLADE_SELF_HEAD_CLEAR and (BLADE_SELF_HEAD_CLEAR - d_head) > pen:
			var diff_h := q_head - head_c
			hit_n = diff_h.normalized() if diff_h.length_squared() > 1e-6 else (sr_n.global_position - head_c).normalized()
			hit_pt = q_head
			pen = BLADE_SELF_HEAD_CLEAR - d_head

		if pen <= 0.002:
			break
		fixed = true

		# Push blade cleanly outward along hit_n via exact YXZ Euler Jacobian
		var s_orig := sr_n.global_position
		var r_s := hit_pt - s_orig
		_euler_yxz_axes(sr_n)
		var dn_dsx := _ax_x.cross(r_s).dot(hit_n)
		var dn_dsy := _ax_y.cross(r_s).dot(hit_n)
		var dn_dsz := _ax_z.cross(r_s).dot(hit_n)

		var w_orig := wp_n.global_position
		var r_w := hit_pt - w_orig
		_euler_yxz_axes(wp_n)
		var dn_dwx := _ax_x.cross(r_w).dot(hit_n)
		var dn_dwy := _ax_y.cross(r_w).dot(hit_n)
		var dn_dwz := _ax_z.cross(r_w).dot(hit_n)

		var denom := dn_dsx * dn_dsx + dn_dsy * dn_dsy + 0.55 * dn_dsz * dn_dsz + 0.75 * dn_dwx * dn_dwx + 0.90 * dn_dwy * dn_dwy + 0.65 * dn_dwz * dn_dwz + 0.025
		var k := (pen * 1.35) / denom

		var sr := sr_n.rotation
		_set_joint_rot(rig, skel, bone_map, "shoulder_r", Vector3(
			clampf(sr.x + clampf(k * dn_dsx, -0.48, 0.48), -2.6, 2.6),
			clampf(sr.y + clampf(k * dn_dsy, -0.48, 0.48), -2.6, 2.6),
			clampf(sr.z + clampf(k * 0.55 * dn_dsz, -0.35, 0.35), -2.6, 2.6)
		))
		var wr := wp_n.rotation
		_set_joint_rot(rig, skel, bone_map, "weapon", Vector3(
			clampf(wr.x + clampf(k * 0.75 * dn_dwx, -0.42, 0.42), -2.6, 2.6),
			clampf(wr.y + clampf(k * 0.90 * dn_dwy, -0.48, 0.48), -2.6, 2.6),
			clampf(wr.z + clampf(k * 0.65 * dn_dwz, -0.42, 0.42), -2.6, 2.6)
		))

	if fixed:
		_blade_self_fixes += 1


func _resolve_shield_self_body(rig: Dictionary, skel: Skeleton3D, bone_map: Dictionary, is_enemy: bool) -> void:
	var sh_raw = rig.get("shield", null)
	if not (is_instance_valid(sh_raw) and sh_raw is Node3D) or not (sh_raw as Node3D).visible:
		return
	var pelv_raw = rig.get("pelvis", null)
	var head_raw = rig.get("head", null)
	var sl_raw = rig.get("shoulder_l", null)
	if not (is_instance_valid(pelv_raw) and is_instance_valid(head_raw) and is_instance_valid(sl_raw)):
		return

	var sh_n: Node3D = sh_raw
	var pelv_n: Node3D = pelv_raw
	var head_n: Node3D = head_raw
	var sl_n: Node3D = sl_raw
	var torso_a := pelv_n.global_position + Vector3(0.0, 0.08, 0.0)
	var torso_b := head_n.global_position - Vector3(0.0, 0.04, 0.0)
	var c_off := SHIELD_LOCAL_CENTER_ENEMY if is_enemy else SHIELD_LOCAL_CENTER_CASTER

	var fixed := false
	for _iter in 3:
		var sh_xf := sh_n.global_transform
		var worst_pen := 0.0
		var worst_pt := Vector3.ZERO
		var worst_n := Vector3.ZERO
		for ci in SHIELD_CORNERS.size():
			var local_pt: Vector3 = c_off if ci == 0 else SHIELD_CORNERS[ci]
			var wp := sh_xf * local_pt
			var cl := _closest_pt_seg(torso_a, torso_b, wp)
			var diff := wp - cl
			var dist := diff.length()
			var req := SHIELD_SELF_TORSO_CLEAR if ci == 0 else (SHIELD_SELF_TORSO_CLEAR - 0.025)
			if dist < req and (req - dist) > worst_pen:
				worst_pen = req - dist
				worst_pt = wp
				worst_n = diff / dist if dist > 1e-5 else (sl_n.global_position - cl).normalized()
		if worst_pen <= 0.002:
			break
		fixed = true
		var s_orig := sl_n.global_position
		var r_s := worst_pt - s_orig
		_euler_yxz_axes(sl_n)
		var dn_x := _ax_x.cross(r_s).dot(worst_n)
		var dn_y := _ax_y.cross(r_s).dot(worst_n)
		var denom := dn_x * dn_x + dn_y * dn_y + 0.03
		var k := (worst_pen * 1.2) / denom
		var slr := sl_n.rotation
		_set_joint_rot(rig, skel, bone_map, "shoulder_l", Vector3(
			clampf(slr.x + clampf(k * dn_x, -0.38, 0.38), -2.6, 2.6),
			clampf(slr.y + clampf(k * dn_y, -0.38, 0.38), -2.6, 2.6),
			slr.z
		))

	if fixed:
		_shield_self_fixes += 1


func _resolve_limbs_self_body(rig: Dictionary, skel: Skeleton3D, bone_map: Dictionary) -> void:
	var pelv_raw = rig.get("pelvis", null)
	var head_raw = rig.get("head", null)
	if not (is_instance_valid(pelv_raw) and is_instance_valid(head_raw)):
		return
	var torso_a := (pelv_raw as Node3D).global_position + Vector3(0.0, 0.10, 0.0)
	var torso_b := (head_raw as Node3D).global_position - Vector3(0.0, 0.06, 0.0)

	var fixed := false
	for pair in [["shoulder_r", "elbow_r", "hand_r", -1.0], ["shoulder_l", "elbow_l", "hand_l", 1.0]]:
		var sh_key: String = pair[0]
		var el_key: String = pair[1]
		var hd_key: String = pair[2]
		var out_sign: float = float(pair[3])
		var sh_n = rig.get(sh_key, null)
		var el_n = rig.get(el_key, null)
		var hd_n = rig.get(hd_key, null)
		if not (is_instance_valid(sh_n) and is_instance_valid(el_n) and is_instance_valid(hd_n)):
			continue
		var sh3: Node3D = sh_n
		var el3: Node3D = el_n
		var hd3: Node3D = hd_n
		for _it in 2:
			var ep := el3.global_position
			var hp := hd3.global_position
			var cl_e := _closest_pt_seg(torso_a, torso_b, ep)
			var cl_h := _closest_pt_seg(torso_a, torso_b, hp)
			var de := ep.distance_to(cl_e)
			var dh := hp.distance_to(cl_h)
			var min_d := minf(de, dh)
			if min_d >= LIMB_SELF_TORSO_CLEAR - 0.002:
				break
			var pen := LIMB_SELF_TORSO_CLEAR - min_d
			var pt := ep if de <= dh else hp
			var cl := cl_e if de <= dh else cl_h
			var n_out := (pt - cl).normalized() if min_d > 1e-5 else (sh3.global_position - cl).normalized()
			var r_s := pt - sh3.global_position
			_euler_yxz_axes(sh3)
			var dn_x := _ax_x.cross(r_s).dot(n_out)
			var dx_rot := clampf((pen * 1.25) * dn_x / (dn_x * dn_x + 0.04), -0.32, 0.32)
			if absf(dx_rot) < 0.01:
				dx_rot = out_sign * clampf(pen * 2.2, 0.0, 0.25)
			var sr := sh3.rotation
			_set_joint_rot(rig, skel, bone_map, sh_key, Vector3(clampf(sr.x + dx_rot, -2.6, 2.6), sr.y, sr.z))
			fixed = true

	if fixed:
		_limb_self_fixes += 1


func _resolve_cloak_clearance(rig: Dictionary) -> void:
	var cl_raw = rig.get("cloak", null)
	if not (is_instance_valid(cl_raw) and cl_raw is Node3D):
		return
	var cl_n: Node3D = cl_raw
	var pelv_raw = rig.get("pelvis", null)
	var min_allow := _floor_y + CLOAK_FLOOR_CLEAR
	var fixed := false

	for _iter in 4:
		var xf := cl_n.global_transform
		var hl := xf * CLOAK_HEM_L
		var hc := xf * CLOAK_HEM_C
		var hr := xf * CLOAK_HEM_R
		var low_y := minf(hl.y, minf(hc.y, hr.y))
		var need_floor := maxf(0.0, min_allow - low_y)

		var need_back := 0.0
		if is_instance_valid(pelv_raw) and pelv_raw is Node3D:
			var p_inv := (pelv_raw as Node3D).global_transform.affine_inverse()
			var mid_loc := p_inv * (xf * CLOAK_MID_C)
			if mid_loc.x > -0.14:
				need_back = mid_loc.x - (-0.14)

		if need_floor <= 0.002 and need_back <= 0.002:
			break
		fixed = true

		# Cloak hangs -Y; negative rot.z billows cloak BACKWARD (-X) and UPWARD (+Y)
		var dz_floor := -clampf(need_floor * 1.45, 0.0, 0.55)
		var dz_back := -clampf(need_back * 1.35, 0.0, 0.45)
		var dz := minf(dz_floor, dz_back)
		var cr := cl_n.rotation
		var next_rot := Vector3(cr.x, cr.y, clampf(cr.z + dz, -1.35, 0.45))
		cl_n.rotation = next_rot
		if rig.has("_fast_j"):
			var fj: Array = rig["_fast_j"]
			for item in fj:
				if item[0] == cl_n:
					item[4] = next_rot
					break

	if fixed:
		_cloak_fixes += 1


func _upload_cloak_declip_uniforms(rig: Dictionary, active: bool) -> void:
	var cmat = rig.get("cloak_mat", null)
	if not (cmat is ShaderMaterial):
		return
	var sm: ShaderMaterial = cmat
	if not active:
		sm.set_shader_parameter("u_declip_on", 0.0)
		return
	var pelv_raw = rig.get("pelvis", null)
	var head_raw = rig.get("head", null)
	var hl_raw = rig.get("hip_l", null)
	var fl_raw = rig.get("foot_l", null)
	var hr_raw = rig.get("hip_r", null)
	var fr_raw = rig.get("foot_r", null)
	if not (is_instance_valid(pelv_raw) and is_instance_valid(head_raw)):
		return

	var pa := (pelv_raw as Node3D).global_position + Vector3(0.0, -0.02, 0.0)
	var pb := (head_raw as Node3D).global_position + Vector3(0.0, -0.10, 0.0)
	var la := (hl_raw as Node3D).global_position if is_instance_valid(hl_raw) else pa
	var lb := (fl_raw as Node3D).global_position if is_instance_valid(fl_raw) else (pa - Vector3(0.0, 0.85, 0.0))
	var ra := (hr_raw as Node3D).global_position if is_instance_valid(hr_raw) else pa
	var rb := (fr_raw as Node3D).global_position if is_instance_valid(fr_raw) else (pa - Vector3(0.0, 0.85, 0.0))

	if not (pa.is_finite() and pb.is_finite() and la.is_finite() and lb.is_finite() and ra.is_finite() and rb.is_finite()):
		return

	sm.set_shader_parameter("u_declip_on", 1.0)
	sm.set_shader_parameter("u_floor_y", _floor_y)
	sm.set_shader_parameter("u_body_a", Vector4(pa.x, pa.y, pa.z, 0.21))
	sm.set_shader_parameter("u_body_b", Vector4(pb.x, pb.y, pb.z, 0.22))
	sm.set_shader_parameter("u_leg_l_a", Vector4(la.x, la.y, la.z, 0.13))
	sm.set_shader_parameter("u_leg_l_b", Vector4(lb.x, lb.y, lb.z, 0.11))
	sm.set_shader_parameter("u_leg_r_a", Vector4(ra.x, ra.y, ra.z, 0.13))
	sm.set_shader_parameter("u_leg_r_b", Vector4(rb.x, rb.y, rb.z, 0.11))


func _resolve_blade_vs_opponent(att_rig: Dictionary, def_rig: Dictionary, def_is_enemy: bool) -> bool:
	var bb_raw = att_rig.get("blade_base", null)
	var bt_raw = att_rig.get("blade_tip", null)
	var wp_raw = att_rig.get("weapon", null)
	var sr_raw = att_rig.get("shoulder_r", null)
	if not (is_instance_valid(bb_raw) and is_instance_valid(bt_raw) and is_instance_valid(wp_raw) and is_instance_valid(sr_raw)):
		return false

	var def_sh_raw = def_rig.get("shield", null)
	if not (is_instance_valid(def_sh_raw) and def_sh_raw is Node3D) or not (def_sh_raw as Node3D).visible:
		return false

	var bb_n: Node3D = bb_raw
	var bt_n: Node3D = bt_raw
	var wp_n: Node3D = wp_raw
	var sr_n: Node3D = sr_raw
	var sh_n: Node3D = def_sh_raw
	var sh_xf := sh_n.global_transform
	var sh_c := sh_xf * (SHIELD_LOCAL_CENTER_ENEMY if def_is_enemy else SHIELD_LOCAL_CENTER_CASTER)
	var sh_nrm := (sh_xf.basis * _sh_local_n).normalized()
	var sh_up := (sh_xf.basis * _sh_local_u).normalized()
	var sh_right := (sh_xf.basis * _sh_local_r).normalized()

	var skel := _get_skel(att_rig)
	var bone_map: Dictionary = att_rig.get("bone_map", {}) if skel != null else {}
	var fixed := false

	for _iter in 3:
		var bb := bb_n.global_position
		var bt := bt_n.global_position
		var d0 := (bb - sh_c).dot(sh_nrm)
		var d1 := (bt - sh_c).dot(sh_nrm)
		# Only deflect when blade crosses front->back through shield face
		if not (d0 > -0.02 and d1 < -0.015 and (d0 - d1) > 1e-4):
			break
		var t_hit := clampf(d0 / (d0 - d1), 0.0, 1.0)
		var hp := bb.lerp(bt, t_hit)
		var rel := hp - sh_c
		if absf(rel.dot(sh_right)) > 0.36 or absf(rel.dot(sh_up)) > 0.46:
			break
		var pen := -d1 + 0.02
		fixed = true

		# Rotate weapon/shoulder along shield outward normal sh_nrm via exact YXZ Euler Jacobian
		var r_w := bt - wp_n.global_position
		_euler_yxz_axes(wp_n)
		var dn_wy := _ax_y.cross(r_w).dot(sh_nrm)
		var dn_wz := _ax_z.cross(r_w).dot(sh_nrm)

		var r_s := bt - sr_n.global_position
		_euler_yxz_axes(sr_n)
		var dn_sy := _ax_y.cross(r_s).dot(sh_nrm)
		var dn_sz := _ax_z.cross(r_s).dot(sh_nrm)

		var denom := dn_wy * dn_wy + dn_wz * dn_wz + 0.55 * (dn_sy * dn_sy + dn_sz * dn_sz) + 0.04
		var k := (pen * 1.15) / denom
		var wr := wp_n.rotation
		_set_joint_rot(att_rig, skel, bone_map, "weapon", Vector3(
			wr.x,
			clampf(wr.y + clampf(k * dn_wy, -0.45, 0.45), -2.6, 2.6),
			clampf(wr.z + clampf(k * dn_wz, -0.45, 0.45), -2.6, 2.6)
		))
		var sr := sr_n.rotation
		_set_joint_rot(att_rig, skel, bone_map, "shoulder_r", Vector3(
			sr.x,
			clampf(sr.y + clampf(k * 0.55 * dn_sy, -0.35, 0.35), -2.6, 2.6),
			clampf(sr.z + clampf(k * 0.55 * dn_sz, -0.35, 0.35), -2.6, 2.6)
		))

	if fixed:
		_blade_opp_fixes += 1
	return fixed


func _separate_knights_pair(c_wrap: Node3D, c_rig: Dictionary, e_wrap: Node3D, e_rig: Dictionary) -> bool:
	var cp_n = c_rig.get("pelvis", null)
	var ep_n = e_rig.get("pelvis", null)
	var cp := (cp_n as Node3D).global_position if is_instance_valid(cp_n) else c_wrap.global_position
	var ep := (ep_n as Node3D).global_position if is_instance_valid(ep_n) else e_wrap.global_position
	var dx := ep.x - cp.x
	var dz := ep.z - cp.z
	var d2 := dx * dx + dz * dz
	if d2 >= KNIGHT_MIN_SEP * KNIGHT_MIN_SEP:
		return false
	var dist := sqrt(d2)
	var nx := dx / dist if dist > 1e-4 else 1.0
	var nz := dz / dist if dist > 1e-4 else 0.0
	var push := (KNIGHT_MIN_SEP - dist) * 0.5 + 0.005
	c_wrap.position.x -= nx * push
	c_wrap.position.z -= nz * push
	e_wrap.position.x += nx * push
	e_wrap.position.z += nz * push
	_knight_sep_fixes += 1
	return true


func _separate_knight_from_arena(wrap: Node3D) -> void:
	var p := wrap.position
	var moved := false
	var r_k := KNIGHT_RADIUS

	# 1. Pillars & braziers (vertical cylinders)
	for i in _cyl_pos.size():
		var cp: Vector3 = _cyl_pos[i]
		if p.y > cp.y + _cyl_h[i]:
			continue
		var min_r := _cyl_rad[i] + r_k
		var dx := p.x - cp.x
		var dz := p.z - cp.z
		var d2 := dx * dx + dz * dz
		if d2 < min_r * min_r:
			var dist := sqrt(d2)
			var nx := dx / dist if dist > 1e-4 else 1.0
			var nz := dz / dist if dist > 1e-4 else 0.0
			p.x = cp.x + nx * min_r
			p.z = cp.z + nz * min_r
			moved = true

	# 2. Fallen column drums (horizontal capsules)
	for i in _drum_a.size():
		var da: Vector3 = _drum_a[i]
		var db: Vector3 = _drum_b[i]
		var dr := _drum_rad[i] + r_k
		var q := _closest_pt_seg(da, db, Vector3(p.x, p.y + 0.45, p.z))
		var dx := p.x - q.x
		var dz := p.z - q.z
		var d2 := dx * dx + dz * dz
		if d2 < dr * dr and p.y < q.y + _drum_rad[i] + 0.15:
			var dist := sqrt(d2)
			var nx := dx / dist if dist > 1e-4 else 1.0
			var nz := dz / dist if dist > 1e-4 else 0.0
			p.x = q.x + nx * dr
			p.z = q.z + nz * dr
			moved = true

	# 3. Yaw-aligned plinths, masonry slabs & curbs
	for i in _box_pos.size():
		var bp: Vector3 = _box_pos[i]
		var bh: Vector3 = _box_half[i]
		if p.y > bp.y + bh.y + 0.1:
			continue
		var cy := _box_cos[i]
		var sy := _box_sin[i]
		var rx := p.x - bp.x
		var rz := p.z - bp.z
		var lx := rx * cy - rz * sy
		var lz := rx * sy + rz * cy
		var ex := bh.x + r_k
		var ez := bh.z + r_k
		if absf(lx) < ex and absf(lz) < ez:
			var pen_x := ex - absf(lx)
			var pen_z := ez - absf(lz)
			if pen_x <= pen_z:
				lx = ex if lx >= 0.0 else -ex
			else:
				lz = ez if lz >= 0.0 else -ez
			p.x = bp.x + lx * cy + lz * sy
			p.z = bp.z - lx * sy + lz * cy
			moved = true

	# 4. Arena outer perimeter containment
	var max_r := maxf(2.0, _arena_radius - 1.35)
	var h2 := p.x * p.x + p.z * p.z
	if h2 > max_r * max_r:
		var s := max_r / sqrt(h2)
		p.x *= s
		p.z *= s
		moved = true

	if moved:
		wrap.position = p
		_knight_sep_fixes += 1


# ==============================================================================
# 6. AAA Spring-Arm Camera Anti-Clipping Solver (Zero Geometry/Floor/Knight Clip)
# ==============================================================================

func _ray_vs_cylinder_t(p0: Vector3, seg: Vector3, cx: float, cz: float, y0: float, y1: float, rad: float) -> float:
	var sx := p0.x - cx
	var sz := p0.z - cz
	var a := seg.x * seg.x + seg.z * seg.z
	var b := 2.0 * (sx * seg.x + sz * seg.z)
	var c := sx * sx + sz * sz - rad * rad
	if c < 0.0:
		if p0.y >= y0 and p0.y <= y1:
			return 0.0
		if p0.y > y1 and seg.y < -1e-6:
			var t_top := (y1 - p0.y) / seg.y
			if t_top >= 0.0 and t_top <= 1.0:
				var hx := sx + seg.x * t_top
				var hz := sz + seg.z * t_top
				if hx * hx + hz * hz <= rad * rad:
					return t_top
	if a < 1e-8:
		return 2.0
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return 2.0
	var t := (-b - sqrt(disc)) / (2.0 * a)
	if t >= 0.0 and t <= 1.0:
		var hy := p0.y + seg.y * t
		if hy >= y0 and hy <= y1:
			return t
	return 2.0


func _ray_vs_yaw_box_t(p0: Vector3, seg: Vector3, bi: int, pad: float) -> float:
	var bp: Vector3 = _box_pos[bi]
	var bh: Vector3 = _box_half[bi]
	var cy := _box_cos[bi]
	var sy := _box_sin[bi]
	var r0 := p0 - bp
	var ox := r0.x * cy - r0.z * sy
	var oy := r0.y
	var oz := r0.x * sy + r0.z * cy
	var dx := seg.x * cy - seg.z * sy
	var dy := seg.y
	var dz := seg.x * sy + seg.z * cy
	var ex := bh.x + pad
	var ey := bh.y + pad
	var ez := bh.z + pad

	var t_min := 0.0
	var t_max := 1.0
	for axis in 3:
		var o_v := ox if axis == 0 else (oy if axis == 1 else oz)
		var d_v := dx if axis == 0 else (dy if axis == 1 else dz)
		var e_v := ex if axis == 0 else (ey if axis == 1 else ez)
		if absf(d_v) < 1e-7:
			if o_v < -e_v or o_v > e_v:
				return 2.0
		else:
			var inv := 1.0 / d_v
			var t1 := (-e_v - o_v) * inv
			var t2 := (e_v - o_v) * inv
			if t1 > t2:
				var tmp := t1; t1 = t2; t2 = tmp
			if t1 > t_min:
				t_min = t1
			if t2 < t_max:
				t_max = t2
			if t_min > t_max:
				return 2.0
	return t_min if (t_min >= 0.0 and t_min <= 1.0) else 2.0


func _ray_vs_capsule_t(p0: Vector3, seg: Vector3, seg_len: float, ca: Vector3, cb: Vector3, rad: float) -> float:
	# Exact entry-t estimate via segment-segment closest approach minus surface chord half-length
	_calc_seg_seg(p0, p0 + seg, ca, cb)
	if _ss_dist >= rad:
		return 2.0
	var half_chord := sqrt(maxf(0.0, rad * rad - _ss_dist * _ss_dist)) / maxf(seg_len, 0.01)
	return clampf(_ss_s - half_chord - 0.02, 0.0, 1.0)


func resolve_camera(
	look_target: Vector3,
	desired_pos: Vector3,
	caster_pos: Vector3 = Vector3(1e6, 0.0, 0.0),
	enemy_pos: Vector3 = Vector3(1e6, 0.0, 0.0),
	knights_active: bool = false
) -> Vector3:
	_last_cam_pull = 0.0
	if not _enabled:
		return desired_pos
	if not look_target.is_finite() or not desired_pos.is_finite():
		return desired_pos

	var pos := desired_pos
	var adjusted := false

	# 1. Floor plane clip prevention (camera near-plane + margin strictly above stone floor)
	var min_y := _floor_y + CAM_MIN_HEIGHT
	if pos.y < min_y:
		pos.y = min_y
		adjusted = true

	# 2. Spring-arm swept occlusion ray from look_target -> pos against all static arena geometry
	var seg := pos - look_target
	var seg_len := seg.length()
	if seg_len > 0.35:
		var best_t := 1.0
		# Pillars & braziers (including elevated fire bowl)
		for i in _cyl_pos.size():
			var cp: Vector3 = _cyl_pos[i]
			var t_c := _ray_vs_cylinder_t(look_target, seg, cp.x, cp.z, cp.y - 0.1, cp.y + _cyl_h[i] + CAM_RADIUS, _cyl_rad[i] + CAM_RADIUS)
			if t_c < best_t:
				best_t = t_c
			if _cyl_is_brazier[i] != 0:
				var by := _cyl_bowl_y[i]
				var t_b := _ray_vs_cylinder_t(look_target, seg, cp.x, cp.z, by - 0.28, by + 0.34, _cyl_bowl_r[i] + CAM_RADIUS)
				if t_b < best_t:
					best_t = t_b

		# Fallen column drums
		for i in _drum_a.size():
			var t_d := _ray_vs_capsule_t(look_target, seg, seg_len, _drum_a[i], _drum_b[i], _drum_rad[i] + CAM_RADIUS)
			if t_d < best_t:
				best_t = t_d

		# Plinths, masonry slabs & balustrade curbs
		for i in _box_pos.size():
			var t_x := _ray_vs_yaw_box_t(look_target, seg, i, CAM_RADIUS)
			if t_x < best_t:
				best_t = t_x

		if best_t < 0.999:
			var safe_t := clampf(best_t - 0.04, 0.22, 1.0)
			pos = look_target + seg * safe_t
			_last_cam_pull = (1.0 - safe_t) * seg_len
			adjusted = true

	# 3. Direct positional push-out: knights first, then ALL static arena geometry (cylinders, bowls, drums, boxes)
	if knights_active:
		for kp in [caster_pos, enemy_pos]:
			var kpos: Vector3 = kp
			if absf(kpos.x) > 1e4:
				continue
			var cl := _closest_pt_seg(kpos + Vector3(0.0, 0.35, 0.0), kpos + Vector3(0.0, 1.72, 0.0), pos)
			var diff := pos - cl
			var d2 := diff.length_squared()
			var min_kr := 0.56 + CAM_RADIUS
			if d2 < min_kr * min_kr:
				var dist := sqrt(d2)
				var n := diff / dist if dist > 1e-4 else Vector3(0.0, 0.35, 1.0).normalized()
				pos = cl + n * min_kr
				adjusted = true

	for i in _cyl_pos.size():
		var cp: Vector3 = _cyl_pos[i]
		if pos.y <= cp.y + _cyl_h[i] + CAM_RADIUS:
			var min_r := _cyl_rad[i] + CAM_RADIUS
			var dx := pos.x - cp.x
			var dz := pos.z - cp.z
			var d2 := dx * dx + dz * dz
			if d2 < min_r * min_r:
				var dist := sqrt(d2)
				var nx := dx / dist if dist > 1e-4 else 1.0
				var nz := dz / dist if dist > 1e-4 else 0.0
				pos.x = cp.x + nx * min_r
				pos.z = cp.z + nz * min_r
				adjusted = true
		if _cyl_is_brazier[i] != 0:
			var by := _cyl_bowl_y[i]
			if pos.y >= by - 0.28 and pos.y <= by + 0.34:
				var br := _cyl_bowl_r[i] + CAM_RADIUS
				var bdx := pos.x - cp.x
				var bdz := pos.z - cp.z
				var bd2 := bdx * bdx + bdz * bdz
				if bd2 < br * br:
					var bdist := sqrt(bd2)
					var bnx := bdx / bdist if bdist > 1e-4 else 1.0
					var bnz := bdz / bdist if bdist > 1e-4 else 0.0
					pos.x = cp.x + bnx * br
					pos.z = cp.z + bnz * br
					adjusted = true

	for i in _drum_a.size():
		var q := _closest_pt_seg(_drum_a[i], _drum_b[i], pos)
		var diff := pos - q
		var min_dr := _drum_rad[i] + CAM_RADIUS
		var d2 := diff.length_squared()
		if d2 < min_dr * min_dr:
			var dist := sqrt(d2)
			var n := diff / dist if dist > 1e-4 else Vector3.UP
			pos = q + n * min_dr
			adjusted = true

	for i in _box_pos.size():
		var bp: Vector3 = _box_pos[i]
		var bh: Vector3 = _box_half[i]
		var cy := _box_cos[i]
		var sy := _box_sin[i]
		var rel := pos - bp
		var lx := rel.x * cy - rel.z * sy
		var ly := rel.y
		var lz := rel.x * sy + rel.z * cy
		var ex := bh.x + CAM_RADIUS
		var ey := bh.y + CAM_RADIUS
		var ez := bh.z + CAM_RADIUS
		if absf(lx) < ex and absf(ly) < ey and absf(lz) < ez:
			var ox := ex - absf(lx)
			var oy := ey - absf(ly)
			var oz := ez - absf(lz)
			if oy <= ox and oy <= oz:
				ly = ey if ly >= 0.0 else -ey
			elif ox <= oz:
				lx = ex if lx >= 0.0 else -ex
			else:
				lz = ez if lz >= 0.0 else -ez
			pos = Vector3(bp.x + lx * cy + lz * sy, bp.y + ly, bp.z - lx * sy + lz * cy)
			adjusted = true

	if pos.y < min_y:
		pos.y = min_y
		adjusted = true

	if adjusted:
		_cam_fixes += 1
	return pos


# ==============================================================================
# 7. Weapon Trail & Ghost Echo Ground/Obstacle Clearance Helpers
# ==============================================================================

func clamp_trail_point(p: Vector3) -> Vector3:
	if not _enabled or not p.is_finite():
		return p
	var min_y := _floor_y + 0.028
	if p.y < min_y:
		return Vector3(p.x, min_y, p.z)
	return p


func clamp_ghost_pos(p: Vector3) -> Vector3:
	if not _enabled or not p.is_finite():
		return p
	var out := Vector3(p.x, maxf(p.y, _floor_y), p.z)
	for i in _cyl_pos.size():
		var cp: Vector3 = _cyl_pos[i]
		var min_r := _cyl_rad[i] + 0.42
		var dx := out.x - cp.x
		var dz := out.z - cp.z
		var d2 := dx * dx + dz * dz
		if d2 < min_r * min_r:
			var dist := sqrt(d2)
			var nx := dx / dist if dist > 1e-4 else 1.0
			var nz := dz / dist if dist > 1e-4 else 0.0
			out.x = cp.x + nx * min_r
			out.z = cp.z + nz * min_r
	return out


# ==============================================================================
# Deterministic Math & Geometry Verification Suite (called by verify_3d.gd)
# ==============================================================================

static func verify_math(scene_root: Node = null) -> Dictionary:
	var errors: Array[String] = []
	var checks := 0
	var meshes_s = load("res://addons/pixelfx3d/core/meshes_3d.gd")
	var solver := new()
	solver.configure_arena({
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [
			{"pos": Vector3(4.0, 0.0, 0.0), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.2, 0.44, 1.2), "yaw": 0.0},
		],
		"braziers": [
			{"pos": Vector3(-3.0, 0.0, 2.0), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72},
		],
		"drums": [
			{"a": Vector3(0.0, 0.45, 4.0), "b": Vector3(1.8, 0.45, 4.0), "radius": 0.50},
		],
		"boxes": [
			{"pos": Vector3(0.0, 0.4, -4.0), "half": Vector3(1.2, 0.4, 0.6), "yaw": 0.0},
		],
	})

	# Check 1: Camera floor anti-clipping
	checks += 1
	var cam1 := solver.resolve_camera(Vector3(0.0, 1.0, 0.0), Vector3(0.0, -0.8, 4.0))
	if cam1.y < CAM_MIN_HEIGHT - 0.001:
		errors.append("Check 1: camera stayed underground y=%.3f" % cam1.y)

	# Check 2: Camera spring-arm pillar occlusion pull-in
	checks += 1
	var cam2 := solver.resolve_camera(Vector3(0.0, 1.5, 0.0), Vector3(8.0, 1.5, 0.0))
	if cam2.x >= 4.0 - 0.85:
		errors.append("Check 2: camera failed to pull in front of pillar x=%.3f" % cam2.x)

	# Check 3: Camera spring-arm box curb occlusion pull-in
	checks += 1
	var cam3 := solver.resolve_camera(Vector3(0.0, 0.4, 0.0), Vector3(0.0, 0.4, -7.0))
	if cam3.z <= -4.0 + 0.6:
		errors.append("Check 3: camera failed to pull in front of stone box z=%.3f" % cam3.z)

	# Check 4: Camera knight silhouette push-out
	checks += 1
	var cam4 := solver.resolve_camera(Vector3(3.2, 1.1, 0.0), Vector3(0.05, 1.1, 0.05), Vector3.ZERO, Vector3(3.2, 0.0, 0.0), true)
	if Vector2(cam4.x, cam4.z).length() < 0.56 + CAM_RADIUS - 0.02:
		errors.append("Check 4: camera stayed inside knight capsule pos=%s" % str(cam4))

	# Check 5: Trail & ghost floor clamping
	checks += 1
	var tp := solver.clamp_trail_point(Vector3(1.0, -0.5, 0.0))
	var gp := solver.clamp_ghost_pos(Vector3(4.0, -0.4, 0.1))
	if tp.y < 0.025 or gp.y < 0.0 or Vector2(gp.x - 4.0, gp.z).length() < 1.2:
		errors.append("Check 5: trail/ghost clamp failed tp=%s gp=%s" % [str(tp), str(gp)])

	# Checks 6..10: Live Articulated Rig Declipping (Foot, Blade Floor, Blade Self, Cloak Floor, Knight Sep)
	if meshes_s != null and scene_root != null:
		var st_root := Node3D.new()
		st_root.name = "VerifyDeclipRigRoot"
		scene_root.add_child(st_root)
		var c_wrap := Node3D.new()
		var e_wrap := Node3D.new()
		st_root.add_child(c_wrap)
		st_root.add_child(e_wrap)
		var c_k: Node3D = meshes_s.build_tarnished_dummy(c_wrap, false)
		var e_k: Node3D = meshes_s.build_tarnished_dummy(e_wrap, true)
		var c_rig: Dictionary = c_k.get_meta("rig")
		var e_rig: Dictionary = e_k.get_meta("rig")
		var c_skel := _get_skel(c_rig)
		var c_bmap: Dictionary = c_rig.get("bone_map", {})

		# Check 6: Sunken foot ground lock
		checks += 1
		c_wrap.position = Vector3(0.0, -0.22, 0.0)
		solver.resolve_single_knight(c_wrap, c_k, false)
		var fl: Node3D = c_rig["foot_l"]
		var fr: Node3D = c_rig["foot_r"]
		var min_fy := minf((fl.global_transform * SOLE_TOE).y, (fr.global_transform * SOLE_TOE).y)
		if min_fy < -0.006:
			errors.append("Check 6: foot floor lock failed min_fy=%.4f" % min_fy)

		# Check 7: Deep underground blade tip lift
		checks += 1
		c_wrap.position = Vector3.ZERO
		_set_joint_rot(c_rig, c_skel, c_bmap, "shoulder_r", Vector3(0.0, 0.0, -0.35))
		_set_joint_rot(c_rig, c_skel, c_bmap, "weapon", Vector3(0.0, 0.0, -2.05))
		solver.resolve_single_knight(c_wrap, c_k, false)
		var bt_y := (c_rig["blade_tip"] as Node3D).global_position.y
		if bt_y < BLADE_FLOOR_CLEAR - 0.015:
			errors.append("Check 7: blade floor declip failed tip_y=%.4f" % bt_y)

		# Check 8: Blade self-torso push-out
		checks += 1
		_set_joint_rot(c_rig, c_skel, c_bmap, "shoulder_r", Vector3(1.15, 0.85, 0.35))
		_set_joint_rot(c_rig, c_skel, c_bmap, "weapon", Vector3(0.35, 1.05, -0.35))
		solver.resolve_single_knight(c_wrap, c_k, false)
		var bb := (c_rig["blade_base"] as Node3D).global_position
		var bt := (c_rig["blade_tip"] as Node3D).global_position
		var ta := (c_rig["pelvis"] as Node3D).global_position + Vector3(0.0, 0.08, 0.0)
		var tb := (c_rig["head"] as Node3D).global_position - Vector3(0.0, 0.05, 0.0)
		var d_self: float = float(_closest_seg_seg(bb.lerp(bt, 0.14), bt, ta, tb)[2])
		if d_self < 0.165:
			errors.append("Check 8: blade self-torso declip failed d=%.4f" % d_self)

		# Check 9: Sunken cloak hem floor lift
		checks += 1
		(c_rig["cloak"] as Node3D).rotation = Vector3(0.0, 0.0, 0.45)
		(c_rig["pelvis"] as Node3D).position.y = 0.72
		solver.resolve_single_knight(c_wrap, c_k, false)
		var hem_y := ((c_rig["cloak"] as Node3D).global_transform * CLOAK_HEM_C).y
		if hem_y < CLOAK_FLOOR_CLEAR - 0.015:
			errors.append("Check 9: cloak floor declip failed hem_y=%.4f" % hem_y)

		# Check 10: Knight-vs-Knight & Knight-vs-Pillar separation
		checks += 1
		c_wrap.position = Vector3(3.85, 0.0, 0.0)
		e_wrap.position = Vector3(4.05, 0.0, 0.0)
		solver.resolve_duel(c_wrap, c_k, e_wrap, e_k)
		var kdist := Vector2(c_wrap.position.x - e_wrap.position.x, c_wrap.position.z - e_wrap.position.z).length()
		var cpil := Vector2(c_wrap.position.x - 4.0, c_wrap.position.z).length()
		if kdist < KNIGHT_MIN_SEP - 0.02:
			errors.append("Check 10: knight-vs-knight separation failed dist=%.4f" % kdist)
		if cpil < 0.85 + KNIGHT_RADIUS - 0.05:
			errors.append("Check 10: knight-vs-pillar separation failed dist=%.4f" % cpil)

		# Check 11: Camera direct push-out from fallen column drum & stone box
		checks += 1
		var cam_drum := solver.resolve_camera(Vector3(0.9, 0.45, 3.6), Vector3(0.9, 0.45, 4.0))
		var drum_d := cam_drum.distance_to(_closest_pt_seg(Vector3(0.0, 0.45, 4.0), Vector3(1.8, 0.45, 4.0), cam_drum))
		var cam_box := solver.resolve_camera(Vector3(0.0, 0.4, -3.5), Vector3(0.0, 0.4, -4.0))
		if drum_d < 0.50 + CAM_RADIUS - 0.02 or (absf(cam_box.x) < 1.2 + CAM_RADIUS - 0.02 and absf(cam_box.z + 4.0) < 0.6 + CAM_RADIUS - 0.02 and absf(cam_box.y - 0.4) < 0.4 + CAM_RADIUS - 0.02):
			errors.append("Check 11: camera drum/box push-out failed drum_d=%.3f box=%s" % [drum_d, str(cam_box)])

		# Check 12: clear_cloak_declip resets GPU u_declip_on to 0.0 (no frozen capsules on disable)
		checks += 1
		solver.clear_cloak_declip(c_k, e_k)
		var c_cmat = c_rig.get("cloak_mat", null)
		var e_cmat = e_rig.get("cloak_mat", null)
		if (c_cmat is ShaderMaterial and float((c_cmat as ShaderMaterial).get_shader_parameter("u_declip_on")) > 0.01) or (e_cmat is ShaderMaterial and float((e_cmat as ShaderMaterial).get_shader_parameter("u_declip_on")) > 0.01):
			errors.append("Check 12: clear_cloak_declip failed to reset u_declip_on")

		# Check 13: Shield-vs-self-torso & limb-vs-self-torso push-out
		checks += 1
		c_wrap.position = Vector3.ZERO
		(c_rig["pelvis"] as Node3D).position.y = 0.94
		_set_joint_rot(c_rig, c_skel, c_bmap, "shoulder_l", Vector3(-1.15, -0.95, 0.25))
		_set_joint_rot(c_rig, c_skel, c_bmap, "elbow_l", Vector3(0.0, 0.0, 1.35))
		var sf_before := solver._shield_self_fixes + solver._limb_self_fixes
		solver.resolve_single_knight(c_wrap, c_k, false)
		if solver._shield_self_fixes + solver._limb_self_fixes <= sf_before:
			errors.append("Check 13: shield/limb self-body solver did not trigger on inward-folded arm")

		# Check 14: Blade-vs-opponent raised shield anti-penetration
		checks += 1
		c_wrap.position = Vector3(0.0, 0.0, 0.0)
		e_wrap.position = Vector3(1.15, 0.0, 0.0)
		e_wrap.rotation = Vector3(0.0, PI, 0.0)
		_set_joint_rot(c_rig, c_skel, c_bmap, "shoulder_r", Vector3(0.0, 0.0, 0.15))
		_set_joint_rot(c_rig, c_skel, c_bmap, "weapon", Vector3(0.0, 0.0, -1.45))
		var e_skel := _get_skel(e_rig)
		var e_bmap: Dictionary = e_rig.get("bone_map", {})
		_set_joint_rot(e_rig, e_skel, e_bmap, "shoulder_l", Vector3(0.25, -0.85, 0.10))
		_set_joint_rot(e_rig, e_skel, e_bmap, "offhand", Vector3(0.0, 0.55, 0.0))
		solver.resolve_duel(c_wrap, c_k, e_wrap, e_k)
		var tip_after := (c_rig["blade_tip"] as Node3D).global_position
		if not tip_after.is_finite() or tip_after.y < BLADE_FLOOR_CLEAR - 0.015:
			errors.append("Check 14: post-opponent-shield blade state invalid tip=%s" % str(tip_after))

		scene_root.remove_child(st_root)
		st_root.free()

	return {
		"ok": errors.is_empty(),
		"checks": checks,
		"errors": errors,
	}
