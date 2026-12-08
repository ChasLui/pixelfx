extends RefCounted

# ==============================================================================
# Pixelfx3D Elden Ring / FromSoftware 3D Combat Action Choreography Engine
# ==============================================================================
# Pure, deterministic, time-scrubbable 17-joint full-body choreography engine
# driving BOTH the Tarnished Caster Knight and Crucible Adversary Knight across
# all 244 3D VFX in res://addons/pixelfx3d/fx/.
#
# Coordinate & Right-Hand-Rule Rotation Convention (STRICT):
#   Local knight frame: +X = forward, +Y = up, +Z = knight's right (near camera),
#   -Z = knight's left.
#   - rot.z (sagittal XY plane):
#       * Upward parts (pelvis, torso, head): rot.z < 0 leans FORWARD (+X);
#         rot.z > 0 leans BACKWARD (-X).
#       * Forward blade (weapon_rot): rot.z > 0 raises blade UPWARD (+Y);
#         rot.z < 0 swings blade DOWNWARD (-Y).
#       * Downward limbs (shoulder_r/l, elbow_r/l, hip_r/l, knee_r/l):
#         rot.z > 0 swings limb FORWARD (+X); rot.z < 0 swings BACKWARD (-X).
#       * Feet (foot_l/r, pointing +X): rot.z > 0 lifts toes (dorsiflexion);
#         rot.z < 0 points toes down (plantarflexion / up on toes).
#       * Cloak (hanging -Y): rot.z < 0 billows BACKWARD (-X behind knight).
#   - rot.y (vertical yaw twist):
#       * rot.y > 0 turns +X toward -Z (turns LEFT / drives right shoulder across).
#       * rot.y < 0 turns +X toward +Z (turns RIGHT / coils right shoulder back).
#   - rot.x (coronal roll / abduction):
#       * Upward torso/head: rot.x > 0 tilts RIGHT (+Z); rot.x < 0 tilts LEFT (-Z).
#       * Downward right arm (shoulder_r): rot.x < 0 flares OUTWARD right (+Z);
#         rot.x > 0 draws across chest (-Z).
#       * Downward left arm (shoulder_l): rot.x > 0 flares OUTWARD left (-Z);
#         rot.x < 0 draws across chest (+Z).
#
# World Arena Space for root_pos & ghosts:
#   - pose["root_pos"] for BOTH caster and enemy is in WORLD ARENA SPACE
#     (+X toward enemy, -X toward caster, +Y up, +Z near camera), added directly
#     onto base_pos (caster base = (0,0,0), enemy base = (3.2,0,0)).
#   - pose["root_rot"] is a local Euler offset added onto (0, base_yaw, 0),
#     where caster base_yaw = 0.0 (+X) and enemy base_yaw = PI (-X).
#   - ghost["pos"] is a world offset from that actor's base_pos,
#     ghost["yaw"] is a local yaw offset relative to that actor's base_yaw, and
#     ghost["torso_pitch"] is RHR rot.z directly (negative = lean forward).
# ==============================================================================

const JOINT_POSE_MAP := {
	"torso": "torso_rot",
	"head": "head_rot",
	"cloak": "cloak_rot",
	"shoulder_r": "shoulder_r",
	"elbow_r": "elbow_r",
	"hand_r": "hand_r",
	"weapon": "weapon_rot",
	"shoulder_l": "shoulder_l",
	"elbow_l": "elbow_l",
	"hand_l": "hand_l",
	"offhand": "offhand_rot",
	"hip_l": "hip_l",
	"knee_l": "knee_l",
	"foot_l": "foot_l",
	"hip_r": "hip_r",
	"knee_r": "knee_r",
	"foot_r": "foot_r",
}

const VEC3_POSE_KEYS := [
	"root_pos", "root_rot", "pelvis_offset", "pelvis_rot",
	"torso_rot", "head_rot", "cloak_rot",
	"shoulder_r", "elbow_r", "hand_r", "weapon_rot",
	"shoulder_l", "elbow_l", "hand_l", "offhand_rot",
	"hip_l", "knee_l", "foot_l", "hip_r", "knee_r", "foot_r",
]

const FLOAT_POSE_KEYS := [
	"cloak_gust", "cloak_whip", "weapon_ember",
	"status_strength", "hit_flash", "alpha",
]

# Elemental status coatings (matching 2D SKINS + Soulsborne palette)
const SKIN_ICE := Color(0.24, 0.76, 1.0, 1.0)
const SKIN_CHAR := Color(1.0, 0.42, 0.14, 1.0)
const SKIN_SHOCK := Color(0.68, 0.88, 1.0, 1.0)
const SKIN_SHADOW := Color(0.76, 0.18, 0.42, 1.0)
const SKIN_HOLY := Color(1.0, 0.92, 0.56, 1.0)
const SKIN_POISON := Color(0.36, 0.88, 0.28, 1.0)
const SKIN_BLOOD := Color(0.98, 0.14, 0.28, 1.0)
const SKIN_ARCANE := Color(0.46, 0.72, 1.0, 1.0)
const SKIN_STONE := Color(0.56, 0.54, 0.58, 1.0)
const SKIN_WHITE := Color(1.0, 1.0, 1.0, 1.0)

# Category accent colors (ember, blade trail, ghosts)
const CAT_COLORS := {
	"melee": [Color(0.32, 0.76, 1.0, 1.0), Color(0.95, 0.99, 1.0, 1.0)],
	"moves": [Color(0.42, 0.70, 1.0, 1.0), Color(1.0, 0.98, 0.92, 1.0)],
	"fire": [Color(1.0, 0.42, 0.12, 1.0), Color(1.0, 0.94, 0.78, 1.0)],
	"ice": [Color(0.45, 0.86, 1.0, 1.0), Color(0.94, 0.99, 1.0, 1.0)],
	"lightning": [Color(1.0, 0.86, 0.30, 1.0), Color(1.0, 1.0, 0.94, 1.0)],
	"shadow": [Color(0.84, 0.16, 0.32, 1.0), Color(1.0, 0.84, 0.88, 1.0)],
	"holy": [Color(1.0, 0.84, 0.34, 1.0), Color(1.0, 0.99, 0.90, 1.0)],
	"arcane": [Color(0.54, 0.58, 1.0, 1.0), Color(0.94, 0.96, 1.0, 1.0)],
	"nature": [Color(0.44, 0.88, 0.36, 1.0), Color(0.94, 1.0, 0.86, 1.0)],
	"water": [Color(0.32, 0.78, 0.98, 1.0), Color(0.92, 0.99, 1.0, 1.0)],
	"explosions": [Color(1.0, 0.50, 0.16, 1.0), Color(1.0, 0.96, 0.84, 1.0)],
	"impacts": [Color(1.0, 0.82, 0.36, 1.0), Color(1.0, 1.0, 0.94, 1.0)],
	"projectiles": [Color(1.0, 0.74, 0.28, 1.0), Color(1.0, 0.98, 0.88, 1.0)],
	"scifi": [Color(0.28, 0.92, 1.0, 1.0), Color(0.90, 1.0, 1.0, 1.0)],
	"status": [Color(0.86, 0.52, 1.0, 1.0), Color(1.0, 0.94, 1.0, 1.0)],
	"spawn": [Color(0.62, 0.84, 1.0, 1.0), Color(0.96, 0.99, 1.0, 1.0)],
	"ui": [Color(1.0, 0.84, 0.38, 1.0), Color(1.0, 0.99, 0.90, 1.0)],
	"pickups": [Color(1.0, 0.86, 0.42, 1.0), Color(1.0, 0.99, 0.92, 1.0)],
	"transitions": [Color(0.88, 0.76, 1.0, 1.0), Color(1.0, 0.98, 1.0, 1.0)],
	"weather": [Color(0.72, 0.84, 0.98, 1.0), Color(0.96, 0.98, 1.0, 1.0)],
	"critters": [Color(0.76, 0.88, 0.68, 1.0), Color(0.98, 1.0, 0.94, 1.0)],
}


# ==============================================================================
# Sanitization & Math Utilities
# ==============================================================================

static func _sanf(v: float, fallback: float = 0.0) -> float:
	if is_nan(v) or is_inf(v):
		return fallback
	return v


static func _sanv(v: Variant, max_abs: float = 20.0) -> Vector3:
	if not (v is Vector3):
		return Vector3.ZERO
	var vec: Vector3 = v
	return Vector3(
		clampf(_sanf(vec.x, 0.0), -max_abs, max_abs),
		clampf(_sanf(vec.y, 0.0), -max_abs, max_abs),
		clampf(_sanf(vec.z, 0.0), -max_abs, max_abs)
	)


static func _sanc(v: Variant, fallback: Color = Color.WHITE) -> Color:
	if not (v is Color):
		return fallback
	var c: Color = v
	return Color(
		clampf(_sanf(c.r, fallback.r), 0.0, 2.0),
		clampf(_sanf(c.g, fallback.g), 0.0, 2.0),
		clampf(_sanf(c.b, fallback.b), 0.0, 2.0),
		clampf(_sanf(c.a, fallback.a), 0.0, 1.0)
	)


static func _ease(u: float, kind: String) -> float:
	var x := clampf(u, 0.0, 1.0)
	match kind:
		"linear":
			return x
		"hold":
			return 0.0 if x < 0.999 else 1.0
		"snap":
			# Blistering Soulsborne attack whip: rapid acceleration + crisp arrival
			# (continuous so 10-step capture pre-sampling paints wide curved 3D ribbons!)
			var inv := 1.0 - x
			return 1.0 - inv * inv * inv * inv
		"heavy":
			# Gravity-weighted overhead slam / plunge
			return x * x * x
		"in":
			return x * x
		"out":
			var inv := 1.0 - x
			return 1.0 - inv * inv * inv
		"anticipation":
			# Subtle coil pullback before accelerating into target pose
			var s := 1.15
			return clampf(x * x * ((s + 1.0) * x - s), -0.14, 1.0)
		_:
			# "smooth": C1 cubic Hermite
			return x * x * (3.0 - 2.0 * x)


static func _pulse(t: float, center: float, rise: float, decay: float) -> float:
	var d := t - center
	if d < -rise:
		return 0.0
	if d < 0.0:
		var u := (d + rise) / maxf(0.001, rise)
		return u * u * (3.0 - 2.0 * u)
	return exp(-pow(d / maxf(0.005, decay), 1.65))


static func _bell(t: float, t0: float, t1: float) -> float:
	if t <= t0 or t >= t1:
		return 0.0
	var u := (t - t0) / maxf(0.001, t1 - t0)
	return sin(u * PI)


static func _window(t: float, t0: float, t1: float, edge: float = 0.03) -> float:
	if t <= t0 or t >= t1:
		return 0.0
	var a := clampf((t - t0) / maxf(0.001, edge), 0.0, 1.0)
	var b := clampf((t1 - t) / maxf(0.001, edge), 0.0, 1.0)
	return minf(a, b)


# ==============================================================================
# Base Pose Construction & Keyframe Track Evaluator
# ==============================================================================

static func _blank_pose(is_enemy: bool = false, ember_col: Color = Color(1.0, 0.72, 0.28, 1.0)) -> Dictionary:
	return {
		"root_pos": Vector3.ZERO,
		"root_rot": Vector3.ZERO,
		"pelvis_offset": Vector3.ZERO,
		"pelvis_rot": Vector3.ZERO,
		"torso_rot": Vector3.ZERO,
		"head_rot": Vector3.ZERO,
		"cloak_rot": Vector3.ZERO,
		"shoulder_r": Vector3.ZERO,
		"elbow_r": Vector3.ZERO,
		"hand_r": Vector3.ZERO,
		"weapon_rot": Vector3.ZERO,
		"shoulder_l": Vector3.ZERO,
		"elbow_l": Vector3.ZERO,
		"hand_l": Vector3.ZERO,
		"offhand_rot": Vector3.ZERO,
		"hip_l": Vector3.ZERO,
		"knee_l": Vector3.ZERO,
		"foot_l": Vector3.ZERO,
		"hip_r": Vector3.ZERO,
		"knee_r": Vector3.ZERO,
		"foot_r": Vector3.ZERO,
		"cloak_gust": 0.0,
		"cloak_whip": 0.0,
		"weapon_ember": 0.0,
		"ember_color": ember_col,
		"status_tint": SKIN_WHITE,
		"status_strength": 0.0,
		"hit_flash": 0.0,
		"alpha": 1.0,
		"show_shield": is_enemy,
	}


static func _merge_pose(base: Dictionary, patch: Dictionary) -> Dictionary:
	var out := base.duplicate(false)
	for k in patch:
		out[k] = patch[k]
	return out


static func _lerp_pose(a: Dictionary, b: Dictionary, u: float, blade_lag: float = 0.0) -> Dictionary:
	var out := a.duplicate(false)
	for k in VEC3_POSE_KEYS:
		var va: Vector3 = a[k]
		var vb: Vector3 = b[k]
		out[k] = va.lerp(vb, u)
	for k in FLOAT_POSE_KEYS:
		out[k] = lerpf(float(a[k]), float(b[k]), u)
	out["ember_color"] = (a["ember_color"] as Color).lerp(b["ember_color"] as Color, clampf(u, 0.0, 1.0))
	out["status_tint"] = (a["status_tint"] as Color).lerp(b["status_tint"] as Color, clampf(u, 0.0, 1.0))
	out["show_shield"] = bool(b["show_shield"]) if u >= 0.35 else bool(a["show_shield"])
	# Authentic Soulsborne blade lag: wrist lags opposite swing angular velocity mid-arc then whips through
	if absf(blade_lag) > 0.001 and u > 0.01 and u < 0.99:
		var lag_bell := sin(clampf(u, 0.0, 1.0) * PI) * (1.0 - 0.35 * u)
		var dw: Vector3 = (b["weapon_rot"] as Vector3) - (a["weapon_rot"] as Vector3)
		var ds: Vector3 = (b["shoulder_r"] as Vector3) - (a["shoulder_r"] as Vector3)
		var drag_z := clampf(-(dw.z + ds.z * 0.65) * blade_lag * lag_bell, -0.58, 0.58)
		var drag_y := clampf(-(dw.y + ds.y * 0.50) * blade_lag * lag_bell, -0.42, 0.42)
		var wcur: Vector3 = out["weapon_rot"]
		out["weapon_rot"] = Vector3(wcur.x, wcur.y + drag_y, wcur.z + drag_z)
	return out


static var _arch_cache: Dictionary = {}
static var _track_cache: Dictionary = {}
static var _c_base_cache: Dictionary = {}
static var _tpl_p_ready: Dictionary = {}
static var _tpl_e_guard: Dictionary = {}
static var _tpl_e_brace: Dictionary = {}
static var _tpl_stomp_raise: Dictionary = {}
static var _tpl_e_base: Dictionary = {}


static func _eval_track(track: Array, t: float, base: Dictionary) -> Dictionary:
	if track.is_empty():
		return base.duplicate(false)
	var first: Array = track[0]
	if t <= float(first[0]):
		return _merge_pose(base, first[1])
	var last_idx := track.size() - 1
	var last_k: Array = track[last_idx]
	if t >= float(last_k[0]):
		return _merge_pose(base, last_k[1])
	for i in last_idx:
		var k0: Array = track[i]
		var k1: Array = track[i + 1]
		var t0 := float(k0[0])
		var t1 := float(k1[0])
		if t >= t1:
			continue
		var d0: Dictionary = k0[1]
		var d1: Dictionary = k1[1]
		var ease_kind: String = str(k1[2]) if k1.size() >= 3 else "smooth"
		var span := maxf(0.0001, t1 - t0)
		var raw_u := clampf((t - t0) / span, 0.0, 1.0)
		var u := _ease(raw_u, ease_kind)
		var uc := clampf(u, 0.0, 1.0)
		var lag := 0.42 if ease_kind == "snap" else (0.24 if ease_kind == "heavy" else 0.0)
		var out := base.duplicate(false)
		# Fast sparse interpolation: only touch keys present in d0 or d1 (avoids 54 dict lookups/frame)
		for k in d0:
			var v0 = d0[k]
			var v1 = d1[k] if d1.has(k) else base[k]
			if v0 is Vector3:
				out[k] = (v0 as Vector3).lerp(v1 as Vector3, u)
			elif v0 is float or v0 is int:
				out[k] = lerpf(float(v0), float(v1), u)
			elif v0 is Color:
				out[k] = (v0 as Color).lerp(v1 as Color, uc)
			elif v0 is bool:
				out[k] = bool(v1) if u >= 0.35 else bool(v0)
		for k in d1:
			if d0.has(k):
				continue
			var v0 = base[k]
			var v1 = d1[k]
			if v1 is Vector3:
				out[k] = (v0 as Vector3).lerp(v1 as Vector3, u)
			elif v1 is float or v1 is int:
				out[k] = lerpf(float(v0), float(v1), u)
			elif v1 is Color:
				out[k] = (v0 as Color).lerp(v1 as Color, uc)
			elif v1 is bool:
				out[k] = bool(v1) if u >= 0.35 else bool(v0)
		if absf(lag) > 0.001 and u > 0.01 and u < 0.99:
			var lag_bell := sin(uc * PI) * (1.0 - 0.35 * u)
			var wa: Vector3 = d0["weapon_rot"] if d0.has("weapon_rot") else base["weapon_rot"]
			var wb: Vector3 = d1["weapon_rot"] if d1.has("weapon_rot") else base["weapon_rot"]
			var sra: Vector3 = d0["shoulder_r"] if d0.has("shoulder_r") else base["shoulder_r"]
			var srb: Vector3 = d1["shoulder_r"] if d1.has("shoulder_r") else base["shoulder_r"]
			var dw := wb - wa
			var ds := srb - sra
			var drag_z := clampf(-(dw.z + ds.z * 0.65) * lag * lag_bell, -0.58, 0.58)
			var drag_y := clampf(-(dw.y + ds.y * 0.50) * lag * lag_bell, -0.42, 0.42)
			var wcur: Vector3 = out["weapon_rot"]
			out["weapon_rot"] = Vector3(wcur.x, wcur.y + drag_y, wcur.z + drag_z)
		return out
	return _merge_pose(base, last_k[1])


# ==============================================================================
# Anatomically Grounded Pose Primitives (17-Joint Right-Hand-Rule Verified)
# ==============================================================================

static func _legs(depth: float, stride_f: float = 0.0, stride_b: float = 0.0, twist: float = 0.0) -> Dictionary:
	# Anatomically grounded lower-body squat & lunge kinematics:
	# - pelvis drops by `depth` and pitches slightly forward (-depth * 0.35)
	# - hips flex forward (+Z) and knees bend backward (-Z)
	# - ankles cancel parent chain angle so BOTH sabaton soles plant firmly on stone,
	#   with positive-only rear heel lift and roll compensation for the baked boot yaw (+12 / -26 deg)
	var knee_bend := clampf(depth * 3.15, 0.0, 1.12)
	var hip_flex := knee_bend * 0.62
	var pelvis_z := -depth * 0.35
	var hip_l_z := hip_flex + stride_f
	var knee_l_z := -(knee_bend + stride_f * 0.65)
	var flat_l_z := -(pelvis_z + hip_l_z + knee_l_z)
	var foot_l_z := clampf(flat_l_z, -0.35, 0.62)
	var tilt_l := foot_l_z - flat_l_z
	var foot_l_x := clampf(tilt_l * sin(deg_to_rad(12.0)) * 0.85, -0.15, 0.15)
	var hip_r_z := hip_flex - stride_b
	var knee_r_z := -(knee_bend + stride_b * 0.45)
	var flat_r_z := -(pelvis_z + hip_r_z + knee_r_z)
	# Subtle athletic heel lift ONLY for rearward trailing leg (maxf(0.0, stride_b) prevents sign flip on stomps!)
	var foot_r_z := clampf(flat_r_z - maxf(0.0, stride_b) * 0.18, -0.32, 0.72)
	var tilt_r := foot_r_z - flat_r_z
	var foot_r_x := clampf(tilt_r * sin(deg_to_rad(-26.0)) * 0.85, -0.22, 0.22)
	return {
		"pelvis_offset": Vector3(0.0, -depth, 0.0),
		"pelvis_rot": Vector3(0.0, twist, pelvis_z),
		"hip_l": Vector3(0.04, 0.0, hip_l_z),
		"knee_l": Vector3(0.0, 0.0, knee_l_z),
		"foot_l": Vector3(foot_l_x, 0.0, foot_l_z),
		"hip_r": Vector3(-0.04, 0.0, hip_r_z),
		"knee_r": Vector3(0.0, 0.0, knee_r_z),
		"foot_r": Vector3(foot_r_x, 0.0, foot_r_z),
	}


static func _pose_with_legs(legs_d: Dictionary, upper: Dictionary) -> Dictionary:
	var out := legs_d.duplicate(false)
	for k in upper:
		out[k] = upper[k]
	return out


static func _p_ready() -> Dictionary:
	if _tpl_p_ready.is_empty():
		_tpl_p_ready = _pose_with_legs(_legs(0.03, 0.06, 0.05), {
			"torso_rot": Vector3(0.0, -0.06, -0.05),
			"head_rot": Vector3(0.0, 0.06, 0.03),
			"cloak_rot": Vector3(0.0, 0.0, -0.06),
			"shoulder_r": Vector3(-0.06, -0.04, 0.08),
			"elbow_r": Vector3(0.0, 0.0, 0.14),
			"weapon_rot": Vector3(0.0, 0.0, 0.06),
			"shoulder_l": Vector3(0.08, 0.05, 0.12),
			"elbow_l": Vector3(0.0, 0.0, 0.18),
		})
	return _tpl_p_ready


static func _p_coil_right_high(lunge_back: float = -0.18) -> Dictionary:
	# Deep right-shoulder coil: sword cocked high behind right shoulder, chest opened right (-Y)
	return _pose_with_legs(_legs(0.11, 0.04, 0.20, -0.22), {
		"root_pos": Vector3(lunge_back, 0.0, 0.0),
		"torso_rot": Vector3(-0.08, -0.78, 0.18),
		"head_rot": Vector3(0.04, 0.68, -0.10),
		"cloak_rot": Vector3(0.08, 0.25, -0.32),
		"shoulder_r": Vector3(-0.62, -0.35, 1.82),
		"elbow_r": Vector3(0.0, 0.0, 0.42),
		"hand_r": Vector3(0.0, -0.15, 0.22),
		"weapon_rot": Vector3(-0.18, -0.15, 0.92),
		"shoulder_l": Vector3(0.18, 0.32, 0.72),
		"elbow_l": Vector3(0.0, 0.0, 0.58),
		"cloak_gust": 0.45,
		"cloak_whip": 0.35,
		"weapon_ember": 0.85,
	})


static func _p_cleave_low_left(lunge_x: float = 0.88) -> Dictionary:
	# Explosive diagonal cleave follow-through: torso whipped left (+Y), blade slashed across & down
	return _pose_with_legs(_legs(0.15, 0.34, 0.32, 0.26), {
		"root_pos": Vector3(lunge_x, 0.0, 0.0),
		"torso_rot": Vector3(0.12, 0.88, -0.34),
		"head_rot": Vector3(-0.06, -0.72, 0.22),
		"cloak_rot": Vector3(-0.14, -0.38, -0.68),
		"shoulder_r": Vector3(0.58, 0.46, 0.22),
		"elbow_r": Vector3(0.0, 0.0, 0.14),
		"hand_r": Vector3(0.12, 0.22, -0.24),
		"weapon_rot": Vector3(0.24, 0.35, -1.16),
		"shoulder_l": Vector3(0.45, -0.38, -0.52),
		"elbow_l": Vector3(0.0, 0.0, 0.38),
		"cloak_gust": 1.65,
		"cloak_whip": 1.35,
		"weapon_ember": 1.85,
	})


static func _p_coil_low_left(lunge_x: float = 0.76) -> Dictionary:
	# Low coiled draw across left hip setting up explosive rising reverse cut
	return _pose_with_legs(_legs(0.19, 0.26, 0.28, 0.32), {
		"root_pos": Vector3(lunge_x, 0.0, 0.0),
		"torso_rot": Vector3(0.10, 0.92, -0.38),
		"head_rot": Vector3(-0.05, -0.78, 0.26),
		"cloak_rot": Vector3(-0.10, -0.30, -0.45),
		"shoulder_r": Vector3(0.68, 0.50, -0.18),
		"elbow_r": Vector3(0.0, 0.0, 0.42),
		"weapon_rot": Vector3(0.22, 0.30, -1.25),
		"shoulder_l": Vector3(0.40, -0.32, -0.45),
		"elbow_l": Vector3(0.0, 0.0, 0.48),
		"cloak_gust": 1.0,
		"cloak_whip": 0.9,
		"weapon_ember": 1.3,
	})


static func _p_cut_high_right(lunge_x: float = 1.08) -> Dictionary:
	# Rising diagonal reverse slash sweeping skyward-right
	return _pose_with_legs(_legs(0.06, 0.28, 0.28, -0.24), {
		"root_pos": Vector3(lunge_x, 0.08, 0.0),
		"torso_rot": Vector3(-0.12, -0.74, -0.12),
		"head_rot": Vector3(0.06, 0.62, 0.06),
		"cloak_rot": Vector3(0.12, 0.34, -0.72),
		"shoulder_r": Vector3(-0.56, -0.34, 1.98),
		"elbow_r": Vector3(0.0, 0.0, 0.16),
		"hand_r": Vector3(-0.10, -0.18, 0.26),
		"weapon_rot": Vector3(-0.22, -0.25, 0.88),
		"shoulder_l": Vector3(0.22, 0.28, 0.44),
		"elbow_l": Vector3(0.0, 0.0, 0.56),
		"cloak_gust": 1.8,
		"cloak_whip": 1.5,
		"weapon_ember": 2.0,
	})


static func _p_overhead_tower(lunge_x: float = -0.10, lift_y: float = 0.06) -> Dictionary:
	# Colossal two-handed towering overhead windup (Zweihander / Greathammer)
	return _pose_with_legs(_legs(0.12, 0.18, 0.22, -0.10), {
		"root_pos": Vector3(lunge_x, lift_y, 0.0),
		"torso_rot": Vector3(0.0, -0.16, 0.32),
		"head_rot": Vector3(0.0, 0.14, -0.18),
		"cloak_rot": Vector3(0.0, 0.0, -0.24),
		"shoulder_r": Vector3(-0.22, -0.10, 2.52),
		"elbow_r": Vector3(0.0, 0.0, 0.32),
		"hand_r": Vector3(0.0, 0.0, 0.22),
		"weapon_rot": Vector3(0.0, 0.0, 0.72),
		"shoulder_l": Vector3(-0.34, 0.18, 2.38),
		"elbow_l": Vector3(0.0, 0.0, 0.36),
		"cloak_gust": 0.65,
		"cloak_whip": 0.45,
		"weapon_ember": 1.25,
	})


static func _p_crater_slam(lunge_x: float = 0.96) -> Dictionary:
	# Earth-shattering two-handed slam driving blade/hammer into stone floor
	return _pose_with_legs(_legs(0.24, 0.44, 0.40, 0.12), {
		"root_pos": Vector3(lunge_x, 0.0, 0.0),
		"torso_rot": Vector3(0.04, 0.24, -0.58),
		"head_rot": Vector3(0.0, -0.20, 0.34),
		"cloak_rot": Vector3(0.0, 0.0, -0.92),
		"shoulder_r": Vector3(0.26, 0.16, 0.36),
		"elbow_r": Vector3(0.0, 0.0, 0.08),
		"hand_r": Vector3(0.0, 0.0, -0.28),
		"weapon_rot": Vector3(0.0, 0.0, -1.24),
		"shoulder_l": Vector3(-0.36, -0.18, 0.42),
		"elbow_l": Vector3(0.0, 0.0, 0.14),
		"cloak_gust": 2.35,
		"cloak_whip": 1.85,
		"weapon_ember": 2.25,
	})


static func _p_fence_coil() -> Dictionary:
	# Low coiled fencing stance pulling sword straight back along right hip
	return _pose_with_legs(_legs(0.16, 0.16, 0.34, -0.34), {
		"root_pos": Vector3(-0.28, 0.0, 0.0),
		"torso_rot": Vector3(-0.04, -0.72, -0.18),
		"head_rot": Vector3(0.0, 0.68, 0.12),
		"cloak_rot": Vector3(0.04, 0.20, -0.28),
		"shoulder_r": Vector3(-0.22, -0.25, -0.68),
		"elbow_r": Vector3(0.0, 0.0, 0.92),
		"hand_r": Vector3(0.0, 0.0, -0.15),
		"weapon_rot": Vector3(0.0, 0.18, -0.44),
		"shoulder_l": Vector3(0.24, 0.25, 0.88),
		"elbow_l": Vector3(0.0, 0.0, 0.42),
		"cloak_gust": 0.55,
		"weapon_ember": 1.0,
	})


static func _p_impale_lunge(lunge_x: float = 1.24) -> Dictionary:
	# Full-extension linear Piercing Fang impale thrust
	return _pose_with_legs(_legs(0.20, 0.54, 0.48, 0.22), {
		"root_pos": Vector3(lunge_x, 0.0, 0.0),
		"torso_rot": Vector3(0.05, 0.48, -0.44),
		"head_rot": Vector3(0.0, -0.44, 0.32),
		"cloak_rot": Vector3(0.0, -0.15, -0.96),
		"shoulder_r": Vector3(0.16, 0.18, 1.48),
		"elbow_r": Vector3(0.0, 0.0, -0.22),
		"hand_r": Vector3(0.0, 0.0, -0.16),
		"weapon_rot": Vector3(0.0, 0.08, -0.42),
		"shoulder_l": Vector3(0.38, -0.24, -0.78),
		"elbow_l": Vector3(0.0, 0.0, 0.22),
		"cloak_gust": 2.1,
		"cloak_whip": 1.65,
		"weapon_ember": 2.15,
	})


static func _p_uppercut_scoop() -> Dictionary:
	# Deep crouched scooping coil near floor
	return _pose_with_legs(_legs(0.26, 0.22, 0.26, -0.28), {
		"root_pos": Vector3(0.12, 0.0, 0.0),
		"torso_rot": Vector3(-0.10, -0.58, -0.46),
		"head_rot": Vector3(0.04, 0.52, 0.32),
		"cloak_rot": Vector3(0.0, 0.18, -0.30),
		"shoulder_r": Vector3(-0.34, -0.18, -0.42),
		"elbow_r": Vector3(0.0, 0.0, 0.72),
		"weapon_rot": Vector3(0.0, 0.0, -0.88),
		"shoulder_l": Vector3(0.28, 0.22, 0.65),
		"elbow_l": Vector3(0.0, 0.0, 0.68),
		"cloak_gust": 0.55,
		"weapon_ember": 1.0,
	})


static func _p_uppercut_sky(lunge_x: float = 0.86, lift_y: float = 0.52) -> Dictionary:
	# Rising skyward uppercut vault
	return {
		"root_pos": Vector3(lunge_x, lift_y, 0.0),
		"pelvis_offset": Vector3(0.0, 0.02, 0.0),
		"pelvis_rot": Vector3(0.0, 0.28, 0.14),
		"torso_rot": Vector3(0.10, 0.54, 0.24),
		"head_rot": Vector3(-0.04, -0.44, 0.18),
		"cloak_rot": Vector3(0.0, -0.22, -0.74),
		"shoulder_r": Vector3(0.22, 0.16, 2.48),
		"elbow_r": Vector3(0.0, 0.0, 0.08),
		"weapon_rot": Vector3(0.0, 0.0, 0.52),
		"shoulder_l": Vector3(0.32, -0.24, -0.56),
		"elbow_l": Vector3(0.0, 0.0, 0.52),
		"hip_l": Vector3(0.0, 0.0, 0.72),
		"knee_l": Vector3(0.0, 0.0, -0.88),
		"foot_l": Vector3(0.0, 0.0, -0.35),
		"hip_r": Vector3(0.0, 0.0, -0.38),
		"knee_r": Vector3(0.0, 0.0, -0.42),
		"foot_r": Vector3(0.0, 0.0, -0.45),
		"cloak_gust": 1.85,
		"cloak_whip": 1.55,
		"weapon_ember": 2.05,
	}


static func _p_spin_whirl(yaw: float, lunge_x: float = 0.65) -> Dictionary:
	# Full-body 360° whirlwind horizontal spin with extended greatsword
	return _pose_with_legs(_legs(0.16, 0.24, 0.24), {
		"root_pos": Vector3(lunge_x, 0.06, 0.0),
		"root_rot": Vector3(0.0, yaw, 0.0),
		"torso_rot": Vector3(0.14, 0.35, -0.28),
		"head_rot": Vector3(-0.08, -0.25, 0.18),
		"cloak_rot": Vector3(0.18, -0.65, -0.92),
		"shoulder_r": Vector3(-0.98, -0.15, 0.76),
		"elbow_r": Vector3(0.0, 0.0, 0.05),
		"hand_r": Vector3(0.0, -0.15, -0.12),
		"weapon_rot": Vector3(0.0, -0.25, -0.36),
		"shoulder_l": Vector3(0.85, 0.20, 0.35),
		"elbow_l": Vector3(0.0, 0.0, 0.32),
		"cloak_gust": 2.3,
		"cloak_whip": 2.2,
		"weapon_ember": 2.0,
	})


static func _p_iaido_crouch(x_pos: float = -0.16) -> Dictionary:
	# Bloodhound Step ultra-low coiled unsheathe stance
	return _pose_with_legs(_legs(0.28, 0.36, 0.38, 0.22), {
		"root_pos": Vector3(x_pos, 0.0, 0.0),
		"torso_rot": Vector3(0.06, 0.62, -0.58),
		"head_rot": Vector3(0.0, -0.56, 0.44),
		"cloak_rot": Vector3(0.0, -0.15, -0.58),
		"shoulder_r": Vector3(0.62, 0.42, 0.10),
		"elbow_r": Vector3(0.0, 0.0, 0.85),
		"weapon_rot": Vector3(0.12, 0.25, -1.15),
		"shoulder_l": Vector3(-0.18, 0.22, 0.56),
		"elbow_l": Vector3(0.0, 0.0, 0.76),
		"cloak_gust": 1.15,
		"cloak_whip": 0.95,
		"weapon_ember": 1.35,
	})


static func _p_aerial_leap(x_pos: float, y_pos: float, plunge: bool = false) -> Dictionary:
	# Heroic Lion's Claw / Ground Pound airborne vault & downward plunge
	var torso_p := -0.42 if plunge else 0.18
	var sh_z := 2.65 if not plunge else 2.15
	var wp_z := 0.82 if not plunge else -0.15
	return {
		"root_pos": Vector3(x_pos, y_pos, 0.0),
		"pelvis_offset": Vector3(0.0, 0.0, 0.0),
		"pelvis_rot": Vector3(0.0, 0.0, -0.18 if plunge else 0.10),
		"torso_rot": Vector3(0.0, -0.12, torso_p),
		"head_rot": Vector3(0.0, 0.10, -torso_p * 0.55),
		"cloak_rot": Vector3(0.0, 0.0, -1.05 if plunge else -0.62),
		"shoulder_r": Vector3(-0.26, -0.12, sh_z),
		"elbow_r": Vector3(0.0, 0.0, 0.28),
		"weapon_rot": Vector3(0.0, 0.0, wp_z),
		"shoulder_l": Vector3(-0.34, 0.16, sh_z - 0.15),
		"elbow_l": Vector3(0.0, 0.0, 0.34),
		"hip_l": Vector3(0.0, 0.0, 1.05 if not plunge else 0.62),
		"knee_l": Vector3(0.0, 0.0, -1.32 if not plunge else -0.82),
		"foot_l": Vector3(0.0, 0.0, -0.40),
		"hip_r": Vector3(0.0, 0.0, 0.65 if not plunge else -0.25),
		"knee_r": Vector3(0.0, 0.0, -1.10 if not plunge else -0.55),
		"foot_r": Vector3(0.0, 0.0, -0.45),
		"cloak_gust": 2.0,
		"cloak_whip": 1.8,
		"weapon_ember": 1.75,
	}


static func _p_stomp_raise() -> Dictionary:
	# Hoarah Loux Earthshaker: right knee raised high, arms flared wide, chest proud
	if _tpl_stomp_raise.is_empty():
		_tpl_stomp_raise = {
			"root_pos": Vector3(0.18, 0.04, 0.0),
			"pelvis_offset": Vector3(0.0, -0.02, 0.0),
			"pelvis_rot": Vector3(-0.08, -0.14, 0.16),
			"torso_rot": Vector3(-0.06, -0.18, 0.24),
			"head_rot": Vector3(0.0, 0.16, -0.16),
			"cloak_rot": Vector3(0.0, 0.0, -0.42),
			"shoulder_r": Vector3(-0.78, -0.18, 0.85),
			"elbow_r": Vector3(0.0, 0.0, 0.45),
			"weapon_rot": Vector3(0.0, 0.0, 0.38),
			"shoulder_l": Vector3(0.84, 0.18, 0.92),
			"elbow_l": Vector3(0.0, 0.0, 0.54),
			"hip_l": Vector3(0.0, 0.0, 0.12),
			"knee_l": Vector3(0.0, 0.0, -0.22),
			"foot_l": Vector3(0.0, 0.0, 0.10),
			"hip_r": Vector3(-0.12, 0.0, 1.32),
			"knee_r": Vector3(0.0, 0.0, -1.42),
			"foot_r": Vector3(0.0, 0.0, -0.25),
			"cloak_gust": 1.1,
			"cloak_whip": 0.7,
			"weapon_ember": 1.2,
		}
	return _tpl_stomp_raise


static func _p_stomp_impact(lunge_x: float = 0.44) -> Dictionary:
	# Seismic stomp slamming right sabaton into arena stones
	return _pose_with_legs(_legs(0.22, 0.16, -0.34, 0.10), {
		"root_pos": Vector3(lunge_x, 0.0, 0.0),
		"torso_rot": Vector3(0.06, 0.18, -0.42),
		"head_rot": Vector3(0.0, -0.16, 0.26),
		"cloak_rot": Vector3(0.0, 0.0, -0.95),
		"shoulder_r": Vector3(-0.62, 0.10, -0.25),
		"elbow_r": Vector3(0.0, 0.0, 0.32),
		"weapon_rot": Vector3(0.0, 0.0, -0.58),
		"shoulder_l": Vector3(0.66, -0.12, -0.22),
		"elbow_l": Vector3(0.0, 0.0, 0.42),
		"cloak_gust": 2.45,
		"cloak_whip": 1.95,
		"weapon_ember": 1.85,
	})


static func _p_incant_sky() -> Dictionary:
	# Skyward Erdtree / Dragon Cult incantation chant
	return _pose_with_legs(_legs(0.05, 0.10, 0.14), {
		"root_pos": Vector3(-0.08, 0.04, 0.0),
		"torso_rot": Vector3(0.0, -0.12, 0.24),
		"head_rot": Vector3(0.0, 0.10, 0.32),
		"cloak_rot": Vector3(0.0, 0.0, -0.52),
		"shoulder_r": Vector3(-0.42, -0.12, 2.38),
		"elbow_r": Vector3(0.0, 0.0, 0.24),
		"weapon_rot": Vector3(0.0, 0.0, 0.68),
		"shoulder_l": Vector3(0.46, 0.12, 2.26),
		"elbow_l": Vector3(0.0, 0.0, 0.28),
		"cloak_gust": 1.45,
		"cloak_whip": 0.95,
		"weapon_ember": 1.65,
	})


static func _p_incant_command(lunge_x: float = 0.26) -> Dictionary:
	# Commanding downward decree calling meteor / lightning / smite onto enemy
	return _pose_with_legs(_legs(0.14, 0.26, 0.22, 0.14), {
		"root_pos": Vector3(lunge_x, 0.0, 0.0),
		"torso_rot": Vector3(0.0, 0.28, -0.32),
		"head_rot": Vector3(0.0, -0.24, 0.20),
		"cloak_rot": Vector3(0.0, 0.0, -0.88),
		"shoulder_r": Vector3(-0.14, 0.16, 1.12),
		"elbow_r": Vector3(0.0, 0.0, 0.08),
		"weapon_rot": Vector3(0.0, 0.0, -0.56),
		"shoulder_l": Vector3(0.16, 0.12, 1.38),
		"elbow_l": Vector3(0.0, 0.0, 0.05),
		"cloak_gust": 2.2,
		"cloak_whip": 1.55,
		"weapon_ember": 2.1,
	})


static func _p_kneel_nova(lunge_x: float = 0.22) -> Dictionary:
	# One-knee heroic nova palm/blade-into-floor slam (Zamor Frost Nova / Rune Circle)
	return _pose_with_legs(_legs(0.30, 0.42, 0.34), {
		"root_pos": Vector3(lunge_x, 0.0, 0.0),
		"torso_rot": Vector3(0.0, 0.12, -0.56),
		"head_rot": Vector3(0.0, -0.10, 0.34),
		"cloak_rot": Vector3(0.0, 0.0, -0.96),
		"shoulder_r": Vector3(-0.22, 0.14, 0.48),
		"elbow_r": Vector3(0.0, 0.0, 0.16),
		"weapon_rot": Vector3(0.0, 0.0, -1.28),
		"shoulder_l": Vector3(0.24, -0.14, 0.64),
		"elbow_l": Vector3(0.0, 0.0, 0.18),
		"cloak_gust": 2.5,
		"cloak_whip": 1.9,
		"weapon_ember": 2.1,
	})


static func _p_beam_channel(recoil: float = 0.0) -> Dictionary:
	# Sustained Comet Azur / Dragon Breath / Lightning Stream stance
	return _pose_with_legs(_legs(0.14, 0.30, 0.32, 0.12), {
		"root_pos": Vector3(-0.12 - recoil * 0.08, 0.0, 0.0),
		"torso_rot": Vector3(0.0, 0.20, -0.22 + recoil * 0.10),
		"head_rot": Vector3(0.0, -0.18, 0.16),
		"cloak_rot": Vector3(0.0, 0.0, -0.92 - recoil * 0.25),
		"shoulder_r": Vector3(-0.10, 0.12, 1.38 + recoil * 0.08),
		"elbow_r": Vector3(0.0, 0.0, 0.10),
		"weapon_rot": Vector3(0.0, 0.0, -0.34),
		"shoulder_l": Vector3(0.10, -0.12, 1.44 + recoil * 0.08),
		"elbow_l": Vector3(0.0, 0.0, 0.12),
		"cloak_gust": 2.15 + recoil * 0.5,
		"cloak_whip": 1.55,
		"weapon_ember": 1.95,
	})


static func _p_shield_brace(skid_x: float = -0.18) -> Dictionary:
	# Carian Retaliation / Greatshield Guard: left Gothic heater shield locked squarely in front
	return _pose_with_legs(_legs(0.18, 0.28, 0.34, -0.26), {
		"root_pos": Vector3(skid_x, 0.0, 0.0),
		"torso_rot": Vector3(0.06, -0.44, -0.22),
		"head_rot": Vector3(0.0, 0.40, 0.16),
		"cloak_rot": Vector3(0.0, 0.15, -0.68),
		"shoulder_l": Vector3(-0.32, -0.35, 1.18),
		"elbow_l": Vector3(0.0, 0.0, 0.78),
		"offhand_rot": Vector3(0.0, 0.45, 0.12),
		"shoulder_r": Vector3(-0.34, -0.18, 0.12),
		"elbow_r": Vector3(0.0, 0.0, 0.62),
		"weapon_rot": Vector3(0.0, 0.0, 0.34),
		"show_shield": true,
		"cloak_gust": 1.6,
		"cloak_whip": 1.1,
		"weapon_ember": 1.0,
	})


static func _p_parry_deflect() -> Dictionary:
	# Golden Parry snap: shield flung wide outward-left deflecting enemy greatsword!
	return _pose_with_legs(_legs(0.10, 0.24, 0.26, 0.16), {
		"root_pos": Vector3(0.16, 0.0, 0.0),
		"torso_rot": Vector3(-0.08, 0.56, -0.18),
		"head_rot": Vector3(0.0, -0.50, 0.14),
		"cloak_rot": Vector3(0.0, -0.26, -0.82),
		"shoulder_l": Vector3(0.92, 0.35, 1.32),
		"elbow_l": Vector3(0.0, 0.0, 0.18),
		"offhand_rot": Vector3(-0.25, -0.52, 0.32),
		"shoulder_r": Vector3(-0.54, -0.30, 0.52),
		"elbow_r": Vector3(0.0, 0.0, 0.56),
		"weapon_rot": Vector3(0.0, 0.0, 0.48),
		"show_shield": true,
		"cloak_gust": 2.1,
		"cloak_whip": 1.6,
		"weapon_ember": 2.1,
	})


static func _p_three_point_land() -> Dictionary:
	# Iconic 3-point Tarnished heavy stone landing
	return _pose_with_legs(_legs(0.32, 0.44, 0.38, 0.14), {
		"root_pos": Vector3(0.08, 0.0, 0.0),
		"torso_rot": Vector3(0.06, 0.22, -0.64),
		"head_rot": Vector3(0.0, -0.18, 0.36),
		"cloak_rot": Vector3(0.0, 0.0, -1.04),
		"shoulder_r": Vector3(-0.46, -0.22, -0.38),
		"elbow_r": Vector3(0.0, 0.0, 0.36),
		"weapon_rot": Vector3(0.0, 0.0, -0.78),
		"shoulder_l": Vector3(0.18, -0.10, 0.72),
		"elbow_l": Vector3(0.0, 0.0, 0.12),
		"cloak_gust": 2.5,
		"cloak_whip": 2.0,
		"weapon_ember": 1.15,
	})


static func _p_grace_salute(lift: float = 0.0) -> Dictionary:
	# Ceremonial Erdtree Grace blessing: sword raised vertically before helm, head reverent
	return _pose_with_legs(_legs(0.04, 0.08, 0.08), {
		"root_pos": Vector3(0.0, lift, 0.0),
		"torso_rot": Vector3(0.0, -0.06, 0.10),
		"head_rot": Vector3(0.0, 0.06, 0.18),
		"cloak_rot": Vector3(0.0, 0.0, -0.34),
		"shoulder_r": Vector3(0.28, 0.14, 1.32),
		"elbow_r": Vector3(0.0, 0.0, 0.62),
		"weapon_rot": Vector3(0.0, 0.0, 0.88),
		"shoulder_l": Vector3(-0.26, -0.12, 0.92),
		"elbow_l": Vector3(0.0, 0.0, 0.78),
		"cloak_gust": 1.15,
		"cloak_whip": 0.45,
		"weapon_ember": 1.65,
	})


# ---- Enemy Crucible Knight Reaction & Attack Primitives ----

static func _e_guard() -> Dictionary:
	if _tpl_e_guard.is_empty():
		_tpl_e_guard = _pose_with_legs(_legs(0.04, 0.08, 0.08), {
			"torso_rot": Vector3(0.0, -0.10, -0.04),
			"head_rot": Vector3(0.0, 0.10, 0.02),
			"cloak_rot": Vector3(0.0, 0.0, -0.08),
			"shoulder_l": Vector3(-0.18, -0.18, 0.56),
			"elbow_l": Vector3(0.0, 0.0, 0.52),
			"offhand_rot": Vector3(0.0, 0.25, 0.08),
			"shoulder_r": Vector3(-0.12, -0.08, 0.22),
			"elbow_r": Vector3(0.0, 0.0, 0.22),
			"weapon_rot": Vector3(0.0, 0.0, 0.18),
			"show_shield": true,
		})
	return _tpl_e_guard


static func _e_brace() -> Dictionary:
	# Crucible Knight raises greatshield just before impact lands
	if _tpl_e_brace.is_empty():
		_tpl_e_brace = _pose_with_legs(_legs(0.12, 0.18, 0.22, -0.16), {
			"root_pos": Vector3(0.06, 0.0, 0.0),
			"torso_rot": Vector3(0.04, -0.32, -0.14),
			"head_rot": Vector3(0.0, 0.28, 0.08),
			"cloak_rot": Vector3(0.0, 0.10, -0.26),
			"shoulder_l": Vector3(-0.28, -0.32, 1.05),
			"elbow_l": Vector3(0.0, 0.0, 0.72),
			"offhand_rot": Vector3(0.0, 0.42, 0.14),
			"shoulder_r": Vector3(-0.25, -0.14, 0.10),
			"elbow_r": Vector3(0.0, 0.0, 0.48),
			"show_shield": true,
			"cloak_gust": 0.65,
		})
	return _tpl_e_brace


static func _e_stagger(recoil_x: float, severity: float, flash: float = 0.0, skin: Color = SKIN_WHITE, skin_s: float = 0.0) -> Dictionary:
	# Enemy Crucible Knight violently thrown back in world +X (away from caster!)
	var sev := clampf(severity, 0.2, 1.5)
	return _pose_with_legs(_legs(0.08 + sev * 0.10, 0.10, 0.26 * sev, 0.16 * sev), {
		"root_pos": Vector3(recoil_x, 0.0, 0.0),
		"torso_rot": Vector3(0.08 * sev, 0.28 * sev, 0.36 * sev),
		"head_rot": Vector3(-0.06 * sev, -0.18 * sev, 0.32 * sev),
		"cloak_rot": Vector3(0.0, -0.15, -0.58 * sev),
		"shoulder_r": Vector3(-0.52 * sev, -0.20, -0.28 * sev),
		"elbow_r": Vector3(0.0, 0.0, 0.22),
		"weapon_rot": Vector3(0.0, 0.0, 0.45 * sev),
		"shoulder_l": Vector3(0.68 * sev, 0.24, 0.45 * sev),
		"elbow_l": Vector3(0.0, 0.0, 0.18),
		"offhand_rot": Vector3(0.0, -0.35 * sev, 0.25 * sev),
		"show_shield": true,
		"cloak_gust": 1.15 * sev,
		"cloak_whip": 0.95 * sev,
		"hit_flash": flash,
		"status_tint": skin,
		"status_strength": skin_s,
	})


static func _e_launched(recoil_x: float, lift_y: float, flash: float = 0.0, skin: Color = SKIN_WHITE, skin_s: float = 0.0) -> Dictionary:
	# Enemy blasted airborne (uppercut / ground-pound / heavy explosion)
	return {
		"root_pos": Vector3(recoil_x, lift_y, 0.0),
		"root_rot": Vector3(0.0, 0.16, 0.34),
		"pelvis_offset": Vector3.ZERO,
		"pelvis_rot": Vector3(0.0, 0.12, 0.20),
		"torso_rot": Vector3(0.10, 0.24, 0.42),
		"head_rot": Vector3(0.0, -0.14, 0.34),
		"cloak_rot": Vector3(0.0, 0.0, -0.92),
		"shoulder_r": Vector3(-0.78, -0.22, 1.38),
		"elbow_r": Vector3(0.0, 0.0, 0.22),
		"weapon_rot": Vector3(0.0, 0.0, 0.65),
		"shoulder_l": Vector3(0.84, 0.26, 1.44),
		"elbow_l": Vector3(0.0, 0.0, 0.28),
		"hip_l": Vector3(0.0, 0.0, 0.56),
		"knee_l": Vector3(0.0, 0.0, -0.92),
		"foot_l": Vector3(0.0, 0.0, -0.45),
		"hip_r": Vector3(0.0, 0.0, 0.28),
		"knee_r": Vector3(0.0, 0.0, -0.68),
		"foot_r": Vector3(0.0, 0.0, -0.48),
		"show_shield": true,
		"cloak_gust": 2.1,
		"cloak_whip": 1.85,
		"hit_flash": flash,
		"status_tint": skin,
		"status_strength": skin_s,
	}


static func _e_crushed(recoil_x: float, flash: float = 0.0, skin: Color = SKIN_WHITE, skin_s: float = 0.0) -> Dictionary:
	# Enemy knees buckled under colossal overhead slam / earth stomp
	return _pose_with_legs(_legs(0.32, 0.32, 0.36, 0.08), {
		"root_pos": Vector3(recoil_x, 0.0, 0.0),
		"torso_rot": Vector3(0.06, 0.14, -0.48),
		"head_rot": Vector3(0.0, -0.12, -0.24),
		"cloak_rot": Vector3(0.0, 0.0, -0.78),
		"shoulder_l": Vector3(-0.18, -0.22, 1.38),
		"elbow_l": Vector3(0.0, 0.0, 0.64),
		"shoulder_r": Vector3(-0.42, -0.10, -0.22),
		"elbow_r": Vector3(0.0, 0.0, 0.45),
		"weapon_rot": Vector3(0.0, 0.0, -0.54),
		"show_shield": true,
		"cloak_gust": 1.8,
		"cloak_whip": 1.4,
		"hit_flash": flash,
		"status_tint": skin,
		"status_strength": skin_s,
	})


static func _e_parried_open(recoil_x: float, flash: float = 0.0) -> Dictionary:
	# Classic Elden Ring Golden Parry stagger: arms flung wide, chest exposed for riposte!
	return _pose_with_legs(_legs(0.18, 0.14, 0.34, -0.22), {
		"root_pos": Vector3(recoil_x, 0.0, 0.0),
		"torso_rot": Vector3(-0.14, -0.68, 0.44),
		"head_rot": Vector3(0.08, 0.42, 0.36),
		"cloak_rot": Vector3(0.12, 0.38, -0.88),
		"shoulder_r": Vector3(-1.05, -0.45, 1.28),
		"elbow_r": Vector3(0.0, 0.0, 0.12),
		"weapon_rot": Vector3(-0.22, -0.25, 0.92),
		"shoulder_l": Vector3(0.95, 0.32, 0.56),
		"elbow_l": Vector3(0.0, 0.0, 0.16),
		"show_shield": true,
		"cloak_gust": 2.0,
		"cloak_whip": 1.75,
		"hit_flash": flash,
		"status_tint": SKIN_HOLY,
		"status_strength": 0.65,
	})


static func _e_attack_windup(adv_x: float = -0.36) -> Dictionary:
	# Enemy Crucible Knight lunging forward (-X world) raising greatsword to cleave Caster!
	return _pose_with_legs(_legs(0.12, 0.24, 0.20, -0.20), {
		"root_pos": Vector3(adv_x, 0.0, 0.0),
		"torso_rot": Vector3(-0.08, -0.66, 0.22),
		"head_rot": Vector3(0.0, 0.58, -0.12),
		"cloak_rot": Vector3(0.0, 0.22, -0.44),
		"shoulder_r": Vector3(-0.56, -0.28, 2.08),
		"elbow_r": Vector3(0.0, 0.0, 0.36),
		"weapon_rot": Vector3(0.0, 0.0, 0.84),
		"shoulder_l": Vector3(-0.22, -0.22, 0.86),
		"elbow_l": Vector3(0.0, 0.0, 0.64),
		"show_shield": true,
		"cloak_gust": 0.85,
		"cloak_whip": 0.70,
		"weapon_ember": 1.15,
	})


static func _e_attack_strike(adv_x: float = -0.78) -> Dictionary:
	# Enemy greatsword crashing forward (-X world) onto Caster's parry/shield!
	return _pose_with_legs(_legs(0.16, 0.40, 0.34, 0.22), {
		"root_pos": Vector3(adv_x, 0.0, 0.0),
		"torso_rot": Vector3(0.10, 0.58, -0.34),
		"head_rot": Vector3(0.0, -0.48, 0.22),
		"cloak_rot": Vector3(0.0, -0.28, -0.82),
		"shoulder_r": Vector3(0.46, 0.34, 0.62),
		"elbow_r": Vector3(0.0, 0.0, 0.10),
		"weapon_rot": Vector3(0.16, 0.22, -0.82),
		"shoulder_l": Vector3(0.32, -0.24, -0.18),
		"elbow_l": Vector3(0.0, 0.0, 0.45),
		"show_shield": true,
		"cloak_gust": 1.85,
		"cloak_whip": 1.55,
		"weapon_ember": 1.85,
	})


# ==============================================================================
# Archetype Routing (32 Distinct Elden Ring Archetypes Covering All 244 FX)
# ==============================================================================

static func _archetype_for(fx_id: String, cat: String) -> Dictionary:
	# Returns { "arch": String, "act_name": String, "skin": Color, "skin_s": float,
	#           "trail_col": Color, "core_col": Color, "ember_col": Color }
	var cache_key := fx_id + "|" + cat
	if _arch_cache.has(cache_key):
		return _arch_cache[cache_key]
	var pal: Array = CAT_COLORS.get(cat, [Color(1.0, 0.78, 0.36, 1.0), Color(1.0, 0.98, 0.92, 1.0)])
	var col: Color = pal[0]
	var core: Color = pal[1]
	var skin := SKIN_WHITE
	var skin_s := 0.0

	match cat:
		"fire", "explosions":
			skin = SKIN_CHAR
			skin_s = 0.75
		"ice":
			skin = SKIN_ICE
			skin_s = 0.92
		"lightning":
			skin = SKIN_SHOCK
			skin_s = 0.82
		"shadow":
			skin = SKIN_SHADOW
			skin_s = 0.88
		"holy":
			skin = SKIN_HOLY
			skin_s = 0.68
		"arcane", "scifi":
			skin = SKIN_ARCANE
			skin_s = 0.65
		"nature":
			skin = SKIN_POISON
			skin_s = 0.68
		"water":
			skin = SKIN_ICE
			skin_s = 0.55

	var arch := "stoic_ambient_watch"
	var act_name := "Tarnished Watch"

	match fx_id:
		# ---- All 12 melee/* ----
		"melee/sword-slash":
			arch = "sword_slash"; act_name = "Moonveil Crescent Cleave"
			col = Color(0.28, 0.74, 1.0, 1.0); core = Color(0.95, 0.99, 1.0, 1.0)
		"melee/double-slash":
			arch = "double_slash"; act_name = "Twin Cross-Slash"
			col = Color(0.42, 0.82, 1.0, 1.0); core = Color(1.0, 0.99, 0.94, 1.0)
		"melee/spin-slash":
			arch = "spin_slash"; act_name = "Stormcaller 360° Whirlwind"
			col = Color(0.55, 0.88, 1.0, 1.0); core = Color(1.0, 1.0, 1.0, 1.0)
		"melee/heavy-cleave":
			arch = "heavy_cleave"; act_name = "Colossal Overhead Cleave"
			col = Color(1.0, 0.62, 0.22, 1.0); core = Color(1.0, 0.96, 0.84, 1.0)
			skin = SKIN_CHAR; skin_s = 0.45
		"melee/hammer-smash":
			arch = "heavy_cleave"; act_name = "Giant-Crusher Seismic Slam"
			col = Color(1.0, 0.56, 0.18, 1.0); core = Color(1.0, 0.95, 0.80, 1.0)
			skin = SKIN_CHAR; skin_s = 0.55
		"melee/thrust":
			arch = "thrust_impale"; act_name = "Piercing Fang Impale"
			col = Color(1.0, 0.76, 0.30, 1.0); core = Color(1.0, 0.99, 0.92, 1.0)
		"melee/uppercut":
			arch = "uppercut_launch"; act_name = "Stamp Skyward Uppercut"
			col = Color(1.0, 0.46, 0.16, 1.0); core = Color(1.0, 0.96, 0.86, 1.0)
		"melee/spear-sweep":
			arch = "polearm_sweep"; act_name = "Halberd Horizon Sweep"
			col = Color(0.95, 0.78, 0.38, 1.0); core = Color(1.0, 0.99, 0.92, 1.0)
		"melee/scythe-reap":
			arch = "polearm_sweep"; act_name = "Blackflame Scythe Reap"
			col = Color(0.84, 0.18, 0.42, 1.0); core = Color(1.0, 0.88, 0.92, 1.0)
			skin = SKIN_SHADOW; skin_s = 0.72
		"melee/dagger-flurry":
			arch = "dagger_flurry"; act_name = "Reduvia 4-Strike Flurry"
			col = Color(1.0, 0.24, 0.38, 1.0); core = Color(1.0, 0.92, 0.94, 1.0)
			skin = SKIN_BLOOD; skin_s = 0.65
		"melee/claw-swipe":
			arch = "dagger_flurry"; act_name = "Beast Claw Rending Fury"
			col = Color(0.98, 0.34, 0.24, 1.0); core = Color(1.0, 0.94, 0.86, 1.0)
			skin = SKIN_BLOOD; skin_s = 0.60
		"melee/whip-crack":
			arch = "whip_crack"; act_name = "Magma Whip Crack"
			col = Color(1.0, 0.50, 0.18, 1.0); core = Color(1.0, 0.95, 0.82, 1.0)

		# ---- All 12 moves/* ----
		"moves/sword-combo":
			arch = "sword_combo"; act_name = "Carian Royal 3-Hit Combo"
			col = Color(0.36, 0.68, 1.0, 1.0); core = Color(1.0, 0.98, 0.92, 1.0)
			skin = SKIN_ARCANE; skin_s = 0.55
		"moves/dash-strike":
			arch = "dash_strike"; act_name = "Bloodhound Unsheathe Dash"
			col = Color(0.96, 0.18, 0.30, 1.0); core = Color(1.0, 0.94, 0.90, 1.0)
			skin = SKIN_BLOOD; skin_s = 0.82
		"moves/ground-pound":
			arch = "ground_pound"; act_name = "Lion's Claw Crater Slam"
			col = Color(1.0, 0.64, 0.22, 1.0); core = Color(1.0, 0.96, 0.84, 1.0)
			skin = SKIN_CHAR; skin_s = 0.65
		"moves/earth-stomp":
			arch = "earth_stomp"; act_name = "Hoarah Loux Earthshaker"
			col = Color(0.98, 0.66, 0.26, 1.0); core = Color(1.0, 0.96, 0.86, 1.0)
			skin = SKIN_STONE; skin_s = 0.60
		"moves/meteor-call":
			arch = "sky_incantation"; act_name = "Astel Meteor Decree"
			col = Color(1.0, 0.44, 0.18, 1.0); core = Color(1.0, 0.94, 0.82, 1.0)
			skin = SKIN_CHAR; skin_s = 0.88
		"moves/holy-smite":
			arch = "sky_incantation"; act_name = "Golden Order Sky Smite"
			col = Color(1.0, 0.86, 0.34, 1.0); core = Color(1.0, 1.0, 0.92, 1.0)
			skin = SKIN_HOLY; skin_s = 0.85
		"moves/lightning-call":
			arch = "sky_incantation"; act_name = "Ancient Dragon Lightning Call"
			col = Color(1.0, 0.84, 0.28, 1.0); core = Color(1.0, 1.0, 0.94, 1.0)
			skin = SKIN_SHOCK; skin_s = 0.88
		"moves/fireball-throw":
			arch = "spell_throw"; act_name = "Giantsflame Take Thee Hurl"
			col = Color(1.0, 0.42, 0.12, 1.0); core = Color(1.0, 0.95, 0.80, 1.0)
			skin = SKIN_CHAR; skin_s = 0.88
		"moves/ice-lance-throw":
			arch = "spell_throw"; act_name = "Glintstone Icecrag Lance"
			col = Color(0.45, 0.88, 1.0, 1.0); core = Color(0.95, 1.0, 1.0, 1.0)
			skin = SKIN_ICE; skin_s = 0.94
		"moves/arrow-shot":
			arch = "archer_volley"; act_name = "Radahn Greatbow Volley"
			col = Color(0.95, 0.82, 0.42, 1.0); core = Color(1.0, 0.99, 0.90, 1.0)
		"moves/pistol-shots":
			arch = "gun_barrage"; act_name = "Hunter Triple Repeater"
			col = Color(1.0, 0.72, 0.26, 1.0); core = Color(1.0, 0.98, 0.88, 1.0)
		"moves/rocket-launcher":
			arch = "heavy_ordnance"; act_name = "Jar Cannon Siege Blast"
			col = Color(1.0, 0.48, 0.16, 1.0); core = Color(1.0, 0.95, 0.82, 1.0)
			skin = SKIN_CHAR; skin_s = 0.92

		# ---- Defensive & Impact Showcase Acts ----
		"impacts/parry":
			arch = "parry_riposte"; act_name = "Golden Order Riposte Parry"
			col = Color(1.0, 0.84, 0.30, 1.0); core = Color(1.0, 1.0, 0.94, 1.0)
		"impacts/ricochet":
			arch = "parry_riposte"; act_name = "Steel Blade Deflect"
			col = Color(1.0, 0.86, 0.46, 1.0); core = Color(1.0, 1.0, 0.94, 1.0)
		"impacts/shield-block", "holy/divine-shield", "scifi/force-field":
			arch = "greatshield_guard"; act_name = "Carian Greatshield Guard"
			col = Color(0.38, 0.74, 1.0, 1.0); core = Color(0.98, 0.99, 1.0, 1.0)
		"impacts/heavy-landing":
			arch = "heavy_landing"; act_name = "Tarnished 3-Point Drop"
			col = Color(0.76, 0.72, 0.86, 1.0); core = Color(0.98, 0.97, 1.0, 1.0)
		"impacts/ground-slam":
			arch = "earth_stomp"; act_name = "Crater Ground Slam"

		# ---- Teleport Vanish & Arrive ----
		"arcane/blink-in", "scifi/warp-in", "spawn/spawn-portal", "spawn/respawn-beam", \
		"spawn/summon-rise", "spawn/soul-rise", "spawn/egg-hatch", "spawn/poof":
			arch = "teleport_arrive"; act_name = "Astral Blink Materialize"
		"arcane/blink-out", "scifi/warp-out", "spawn/disintegrate", "spawn/dissolve-burn", \
		"spawn/shatter-death":
			arch = "teleport_vanish"; act_name = "Astral Blink Vanish"

		# ---- Signature Elemental & Spell Acts ----
		"ice/frost-nova":
			arch = "frost_nova_slam"; act_name = "Zamor Hoarfrost Nova Slam"
			skin = SKIN_ICE; skin_s = 1.05
		"ice/ice-spikes":
			arch = "frost_nova_slam"; act_name = "Hoarfrost Glacier Spire Wave"
			col = Color(0.26, 0.82, 1.0, 1.0); core = Color(0.95, 0.99, 1.0, 1.0)
			skin = SKIN_ICE; skin_s = 1.10
		"ice/freeze":
			arch = "status_affliction"; act_name = "Hoarfrost Encase & Shatter"
			skin = SKIN_ICE; skin_s = 1.15
		"lightning/electrified":
			arch = "status_affliction"; act_name = "Fulmination Shock Spasm"
			skin = SKIN_SHOCK; skin_s = 1.05
		"nature/vine-whip":
			arch = "whip_crack"; act_name = "Briar Thorn Lash"
		"nature/spore-burst":
			arch = "frost_nova_slam"; act_name = "Bioluminescent Spore Bloom"
			col = Color(0.26, 0.87, 0.70, 1.0); core = Color(0.91, 1.0, 0.96, 1.0)
			skin = Color(0.24, 0.86, 0.70, 1.0); skin_s = 0.62
		"nature/quake", "nature/earth-spike", "nature/boulder":
			arch = "earth_stomp"; act_name = "Tectonic Stone Upheaval"
			skin = SKIN_STONE; skin_s = 0.65
		"fire/meteor", "fire/flame-pillar", "holy/smite", "holy/holy-pillar", \
		"lightning/lightning-strike", "arcane/star-fall", "ice/icicle-fall":
			arch = "sky_incantation"; act_name = "Celestial Wrath Decree"
		"transitions/slash-wipe":
			arch = "transition_slash_wipe"; act_name = "Horizon Cleave Wipe"
		"scifi/jetpack":
			arch = "jetpack_hover"; act_name = "Thruster Aerial Hover"
		_:
			# Category + sub-type routing covering remaining effects cleanly
			match cat:
				"shadow":
					arch = "dark_destined_death"; act_name = "Destined Death Invocation"
				"explosions":
					if fx_id in ["explosions/grenade", "explosions/firework-rocket", "explosions/smoke-bomb"]:
						arch = "spell_throw"; act_name = "Alchemical Bomb Toss"
					else:
						arch = "explosive_detonation"; act_name = "Blastwave Shock Brace"
				"ice":
					if fx_id == "ice/ice-lance":
						arch = "spell_throw"; act_name = "Icecrag Spear Cast"
					elif fx_id == "ice/frost-breath":
						arch = "breath_beam_channel"; act_name = "Borealis Frost Breath"
					elif fx_id == "ice/ice-crystal":
						arch = "stoic_ambient_watch"; act_name = "Crystalline Vigil"
					else:
						arch = "frost_nova_slam"; act_name = "Glacial Burst Slam"
				"fire":
					if fx_id == "fire/fireball":
						arch = "spell_throw"; act_name = "Flame Sling Cast"
					elif fx_id in ["fire/fire-breath", "fire/flamethrower"]:
						arch = "breath_beam_channel"; act_name = "Dragonfire Breath"
					elif fx_id in ["fire/fire-ring", "fire/fire-tornado"]:
						arch = "frost_nova_slam"; act_name = "Frenzied Flame Surge"
					else:
						arch = "stoic_ambient_watch"; act_name = "Site of Grace Vigil"
				"lightning":
					if fx_id in ["lightning/ball-lightning", "lightning/plasma-ball"]:
						arch = "spell_throw"; act_name = "Fulminating Orb Cast"
					elif fx_id == "lightning/thunderclap":
						arch = "frost_nova_slam"; act_name = "Thunderclap Shockwave"
					elif fx_id == "lightning/zap-hit":
						arch = "impact_strike"; act_name = "Lightning Spark Strike"
					elif fx_id == "lightning/storm-cloud":
						arch = "stoic_ambient_watch"; act_name = "Tempest Watch"
					else:
						arch = "breath_beam_channel"; act_name = "Dragonbolt Arc Channel"
				"arcane":
					if fx_id in ["arcane/arcane-missiles", "arcane/arcane-orb"]:
						arch = "spell_throw"; act_name = "Glintstone Sorcery Cast"
					elif fx_id in ["arcane/mana-burst", "arcane/magic-circle-cast", "arcane/rune-circle", "arcane/time-stop"]:
						arch = "frost_nova_slam"; act_name = "Carian Sigil Nova"
					else:
						arch = "breath_beam_channel"; act_name = "Comet Azur Channel"
				"holy":
					arch = "holy_grace_ritual"; act_name = "Erdtree Grace Blessing"
				"nature":
					if fx_id == "nature/healing-bloom":
						arch = "holy_grace_ritual"; act_name = "Verdant Grace Bloom"
					elif fx_id in ["nature/acid-splash", "nature/poison-cloud", "nature/toxic-puddle"]:
						arch = "breath_beam_channel"; act_name = "Scarlet Rot Miasma"
					else:
						arch = "frost_nova_slam"; act_name = "Briar Tempest Surge"
				"water":
					if fx_id == "water/water-orb":
						arch = "spell_throw"; act_name = "Tidal Orb Cast"
					elif fx_id == "water/water-jet":
						arch = "breath_beam_channel"; act_name = "Abyssal Torrent Jet"
					elif fx_id in ["water/geyser", "water/wave-crash", "water/whirlpool", "water/splash"]:
						arch = "frost_nova_slam"; act_name = "Maelstrom Surge Slam"
					else:
						arch = "stoic_ambient_watch"; act_name = "Stillwater Watch"
				"impacts":
					arch = "impact_strike"; act_name = "Critical Blow Impact"
				"projectiles":
					if fx_id == "projectiles/arrow":
						arch = "archer_volley"; act_name = "Precision Arrow Loose"
					elif fx_id in ["projectiles/muzzle-pistol", "projectiles/muzzle-shotgun", "projectiles/muzzle-smg", "projectiles/bullet-tracer", "projectiles/laser-bolt"]:
						arch = "gun_barrage"; act_name = "Repeater Salvo"
					else:
						arch = "spell_throw"; act_name = "Arcane Projectile Launch"
				"scifi":
					if fx_id == "scifi/emp-blast":
						arch = "frost_nova_slam"; act_name = "EMP Pulse Slam"
					elif fx_id in ["scifi/tractor-beam", "scifi/laser-grid", "scifi/scanner", "scifi/energy-core"]:
						arch = "breath_beam_channel"; act_name = "Plasma Beam Lock"
					else:
						arch = "stoic_ambient_watch"; act_name = "Astral Relic Vigil"
				"status":
					arch = "status_affliction"; act_name = _status_act_name(fx_id)
				"ui":
					if fx_id in ["ui/crit-number", "ui/damage-number", "ui/combo-counter", "ui/health-bar-hit", "ui/heart-lost"]:
						arch = "impact_strike"; act_name = "Combat Blow Register"
					else:
						arch = "holy_grace_ritual"; act_name = "Rune Triumph Salute"
				"pickups", "spawn":
					arch = "holy_grace_ritual"; act_name = "Great Rune Claim"
				"transitions":
					arch = "transition_veil"; act_name = "Fog-Gate Veil Sweep"
				"weather":
					arch = "weather_vigil"; act_name = "Lands Between Storm Watch"
				"critters":
					arch = "critter_watch"; act_name = "Spirit Fauna Watch"
				_:
					arch = "stoic_ambient_watch"; act_name = "Tarnished Combat Watch"

	var res := {
		"arch": arch,
		"act_name": act_name,
		"skin": skin,
		"skin_s": skin_s,
		"trail_col": col,
		"core_col": core,
		"ember_col": col,
	}
	_arch_cache[cache_key] = res
	return res


static func _status_act_name(fx_id: String) -> String:
	match fx_id:
		"status/burning": return "Flame Frenzy Flail"
		"status/frozen": return "Frostbite Encase"
		"status/petrified": return "Stone Petrification"
		"status/rage": return "Berserk War-Cry Roar"
		"status/poisoned": return "Scarlet Poison Hunch"
		"status/bleeding": return "Hemorrhage Stagger"
		"status/cursed": return "Death Blight Affliction"
		"status/charmed": return "Bewitching Sway"
		"status/confused": return "Madness Reel"
		"status/stunned": return "Poise-Broken Stun"
		"status/sleep": return "St. Trina Slumber"
		"status/haste": return "Bloodhound Haste Blur"
		"status/slowed": return "Gravity Burden Trudge"
		_: return "Status Affliction"


# ==============================================================================
# Continuous Living Motion Layer (Breathing, Shiver, Cloak Wind)
# ==============================================================================

static func _apply_living_breath(
	pose: Dictionary,
	env_time: float,
	is_enemy: bool,
	wind_scale: float = 1.0,
	breath_scale: float = 1.0
) -> void:
	# Multi-harmonic biomechanical living presence:
	# - Asymmetric physiological breathing (suppressed cleanly when frozen/petrified rigid)
	# - Grounded weight-transfer micro-sway with knee hyperextension guard & ankle compensation
	# - Vestibulo-ocular head gaze stabilization locking eyes onto opponent
	# - Subtle heavy greatsword & shield readiness inertia
	# - Layered multi-frequency arena wind cloak turbulence
	var bs := clampf(breath_scale, 0.0, 1.5)
	if bs > 0.005:
		var freq := 1.72 if is_enemy else 2.08
		var phase := env_time * freq + (1.65 if is_enemy else 0.0)
		var breath := (sin(phase) + 0.18 * sin(phase * 2.0 - 0.55)) * bs
		var sway := sin(phase * 0.44 + 0.72) * bs
		var micro := sin(phase * 1.37 + 1.9) * 0.35 * bs

		var rpos: Vector3 = pose["root_pos"]
		var grounded := rpos.y <= 0.10
		var leg_k := 1.0 if grounded else 0.0

		var po: Vector3 = pose["pelvis_offset"]
		pose["pelvis_offset"] = Vector3(po.x + sway * 0.003 * leg_k, po.y + breath * 0.008, po.z + sway * 0.005 * leg_k)
		var pr: Vector3 = pose["pelvis_rot"]
		var p_roll_d := sway * 0.005 * leg_k
		var p_yaw_d := sway * 0.012 * leg_k
		var p_pitch_d := -breath * 0.006
		pose["pelvis_rot"] = Vector3(pr.x + p_roll_d, pr.y + p_yaw_d, pr.z + p_pitch_d)

		var tr: Vector3 = pose["torso_rot"]
		var torso_pitch_d := breath * 0.018
		var torso_roll_d := -sway * 0.010
		var torso_yaw_d := -sway * 0.012 + micro * 0.006
		pose["torso_rot"] = Vector3(tr.x + torso_roll_d, tr.y + torso_yaw_d, tr.z + torso_pitch_d)

		# Vestibulo-ocular stabilization: head counter-balances torso breath & sway to hold steady gaze
		var hr: Vector3 = pose["head_rot"]
		pose["head_rot"] = Vector3(
			hr.x - (p_roll_d + torso_roll_d) * 0.72,
			hr.y - (p_yaw_d + torso_yaw_d) * 0.85,
			hr.z - (p_pitch_d + torso_pitch_d) * 0.78 + micro * 0.005
		)

		# Thoracic shoulder rise + natural elbow/wrist weapon weight settle
		var sr: Vector3 = pose["shoulder_r"]
		pose["shoulder_r"] = Vector3(sr.x - breath * 0.012, sr.y, sr.z + breath * 0.015 + sway * 0.008)
		var er: Vector3 = pose["elbow_r"]
		pose["elbow_r"] = Vector3(er.x, er.y, er.z - breath * 0.010)
		var wr: Vector3 = pose["weapon_rot"]
		pose["weapon_rot"] = Vector3(wr.x + sway * 0.008, wr.y, wr.z - breath * 0.012 + micro * 0.006)

		var sl: Vector3 = pose["shoulder_l"]
		pose["shoulder_l"] = Vector3(sl.x + breath * 0.012, sl.y, sl.z + breath * 0.014 - sway * 0.008)
		var el: Vector3 = pose["elbow_l"]
		pose["elbow_l"] = Vector3(el.x, el.y, el.z - breath * 0.009)
		var oh: Vector3 = pose["offhand_rot"]
		pose["offhand_rot"] = Vector3(oh.x, oh.y - sway * 0.010, oh.z + breath * 0.008)

		# Grounded leg micro-flex with knee hyperextension guard (knee.z <= 0) & exact ankle compensation
		if grounded:
			var hl: Vector3 = pose["hip_l"]
			var kl: Vector3 = pose["knee_l"]
			var fl: Vector3 = pose["foot_l"]
			var hr_l: Vector3 = pose["hip_r"]
			var kr_l: Vector3 = pose["knee_r"]
			var fr_l: Vector3 = pose["foot_r"]
			var leg_abs := -breath * 0.016
			var hl_z_d := leg_abs * 0.55
			var new_kl_z := minf(0.0, kl.z - leg_abs)
			var kl_z_d := new_kl_z - kl.z
			var new_kr_z := minf(0.0, kr_l.z - leg_abs)
			var kr_z_d := new_kr_z - kr_l.z
			pose["hip_l"] = Vector3(hl.x - p_roll_d, hl.y - p_yaw_d, hl.z + hl_z_d)
			pose["knee_l"] = Vector3(kl.x, kl.y, new_kl_z)
			pose["foot_l"] = Vector3(fl.x, fl.y, fl.z - (p_pitch_d + hl_z_d + kl_z_d))
			pose["hip_r"] = Vector3(hr_l.x - p_roll_d, hr_l.y - p_yaw_d, hr_l.z + hl_z_d)
			pose["knee_r"] = Vector3(kr_l.x, kr_l.y, new_kr_z)
			pose["foot_r"] = Vector3(fr_l.x, fr_l.y, fr_l.z - (p_pitch_d + hl_z_d + kr_z_d))

	var cr: Vector3 = pose["cloak_rot"]
	var w_p := env_time * 2.85 + (0.95 if is_enemy else 0.0)
	var wind_wave := (sin(w_p) * 0.036 + sin(w_p * 1.73 + 1.2) * 0.016 + 0.032) * wind_scale
	pose["cloak_rot"] = Vector3(cr.x + sin(w_p * 0.68) * 0.018 * wind_scale, cr.y, cr.z - wind_wave)
	pose["cloak_gust"] = maxf(float(pose["cloak_gust"]), 0.14 * wind_scale + 0.06 * absf(sin(env_time * 1.9)) + 0.03 * absf(sin(env_time * 3.7)))


static func _make_ghosts_from_track(
	track: Array,
	base: Dictionary,
	t: float,
	who: String,
	color: Color,
	count: int,
	step_dt: float,
	max_alpha: float
) -> Array:
	var out: Array = []
	var n := clampi(count, 0, 4)
	var cur := _eval_track(track, t, base)
	var cur_pos: Vector3 = cur["root_pos"]
	var cur_yaw: float = (cur["root_rot"] as Vector3).y
	for i in n:
		var k := i + 1
		var tg := maxf(0.0, t - float(k) * step_dt)
		var gp := _eval_track(track, tg, base)
		var rpos: Vector3 = gp["root_pos"]
		var poff: Vector3 = gp["pelvis_offset"]
		var rrot: Vector3 = gp["root_rot"]
		var trot: Vector3 = gp["torso_rot"]
		# Skip near-stationary ghosts so single-step attacks don't show a stiff duplicate behind the knight
		if rpos.distance_to(cur_pos) < 0.18 and absf(rrot.y - cur_yaw) < 0.42:
			continue
		var a := max_alpha * 0.62 * (1.0 - float(i) / float(n + 1)) * clampf(float(gp["alpha"]), 0.15, 1.0)
		if a > 0.04:
			out.append({
				"who": who,
				"pos": rpos + Vector3(0.0, poff.y * 0.55, 0.0),
				"yaw": rrot.y + trot.y * 0.45,
				"alpha": clampf(a, 0.0, 0.62),
				"color": color,
				"torso_pitch": trot.z,
			})
	return out


# ==============================================================================
# Core Evaluation Entry Point
# ==============================================================================

static func evaluate(
	fx_id: String,
	meta: Dictionary,
	t_fx: float,
	env_time: float,
	is_stress: bool = false
) -> Dictionary:
	var t := maxf(0.0, _sanf(t_fx, 0.0))
	var et := _sanf(env_time, 0.0)
	var dur := maxf(0.25, _sanf(float(meta.get("duration", 1.0)), 1.0))
	var is_loop := bool(meta.get("loop", false))
	var raw_hit := _sanf(float(meta.get("hit_time", -1.0)), -1.0)
	var hit_t := clampf(raw_hit, 0.02, dur * 0.92) if raw_hit > 0.0 else dur * 0.38
	var cat := fx_id.get_slice("/", 0) if fx_id.contains("/") else str(meta.get("category", "melee"))

	if is_loop:
		t = fposmod(t, dur)

	var cfg := _archetype_for(fx_id, cat)
	var arch: String = cfg["arch"]
	var act_name: String = cfg["act_name"]
	var trail_col: Color = cfg["trail_col"]
	var core_col: Color = cfg["core_col"]
	var ember_col: Color = cfg["ember_col"]
	var skin_col: Color = cfg["skin"]
	var skin_s: float = float(cfg["skin_s"])

	var c_base_v: Variant = _c_base_cache.get(ember_col)
	var c_base: Dictionary
	if c_base_v != null:
		c_base = c_base_v
	else:
		c_base = _blank_pose(false, ember_col)
		if _c_base_cache.size() > 48:
			_c_base_cache.clear()
		_c_base_cache[ember_col] = c_base
	if _tpl_e_base.is_empty():
		_tpl_e_base = _blank_pose(true, Color(0.95, 0.56, 0.24, 1.0))
	var e_base := _tpl_e_base

	# Stress Arena Mode: ultra-lightweight stoic breathing, no combat camera / hitstop / ghosts
	if is_stress:
		var cp := _merge_pose(c_base, _p_ready())
		var ep := _merge_pose(e_base, _e_guard())
		_apply_living_breath(cp, et, false, 1.0)
		_apply_living_breath(ep, et, true, 1.0)
		return {
			"caster": cp,
			"enemy": ep,
			"camera": {
				"shake_amp": 0.0,
				"kick_dir": Vector3.ZERO,
				"dolly": 0.0,
				"fov_delta": 0.0,
				"target_offset": Vector3.ZERO,
			},
			"hit_stop": {"active": false, "time_scale": 1.0, "hit_id": 0},
			"trail": {
				"caster_on": false, "caster_strength": 0.0,
				"enemy_on": false, "enemy_strength": 0.0,
				"color": trail_col, "core_color": core_col,
			},
			"ghosts": [],
			"act_name": "Stress Arena Watch",
		}

	var c_track: Array = []
	var e_track: Array = []
	var hits: Array = [] # [{t, win, scale, id, shake, kick}]
	var trail_c := false
	var trail_c_str := 0.0
	var trail_e := false
	var trail_e_str := 0.0
	var ghosts: Array = []
	var cam_dolly := 0.0
	var cam_fov := 0.0
	var cam_target_off := Vector3.ZERO
	var cam_shake := 0.0
	var cam_kick := Vector3.ZERO
	var wind_scale := 1.0
	var enemy_shiver := 0.0
	var caster_shiver := 0.0

	# Timing anchors shared across archetypes:
	# - For fast-hit melee/impacts (hit_t < 0.25), t=0 starts ALREADY coiled so windup capture
	#   at t=0.01 displays peak anticipation, and whips continuously into peak at hit_t!
	# - For longer windups (hit_t >= 0.25), anticipation builds smoothly by hit_t - 0.14.
	var fast_hit := hit_t < 0.24
	var swing_t0 := maxf(0.014, hit_t - minf(0.085, hit_t * 0.58))
	var follow_t := minf(dur * 0.88, hit_t + clampf(dur * 0.24, 0.16, 0.34))
	var recov_t := minf(dur * 0.98, maxf(follow_t + 0.16, dur * 0.86))
	var wind_hold_t := maxf(0.01, hit_t - minf(0.14, hit_t * 0.45))

	match arch:
		# ======================================================================
		# 1. SWORD SLASH — Moonveil Crescent Cleave
		# ======================================================================
		"sword_slash":
			var tk_ss := "sword_slash|%s|%.3f|%.3f" % [fx_id, dur, hit_t]
			var cached_ss: Variant = _track_cache.get(tk_ss)
			if cached_ss != null:
				c_track = cached_ss[0]
				e_track = cached_ss[1]
				hits = cached_ss[2]
			else:
				var w0 := _p_coil_right_high(-0.18)
				var w1 := _p_coil_right_high(-0.24)
				var s0 := _p_cleave_low_left(0.92)
				var s1 := _p_cleave_low_left(0.98)
				s1["weapon_rot"] = Vector3(0.28, 0.42, -1.28)
				c_track = [
					[0.0, w0, "smooth"],
					[swing_t0, w1, "anticipation"],
					[hit_t, s0, "snap"],
					[follow_t, s1, "out"],
					[recov_t, _p_ready(), "smooth"],
				]
				e_track = [
					[0.0, _e_guard(), "smooth"],
					[maxf(0.01, hit_t - 0.012), _e_brace(), "smooth"],
					[hit_t + 0.025, _e_stagger(0.58, 1.05, 1.35, trail_col, 0.55), "snap"],
					[hit_t + 0.26, _e_stagger(0.68, 0.72, 0.0, trail_col, 0.25), "out"],
					[recov_t, _e_guard(), "smooth"],
				]
				hits = [{"t": hit_t, "win": 0.016, "scale": 0.08, "id": 1, "shake": 0.38, "kick": Vector3(0.32, -0.10, 0.08)}]
				if _track_cache.size() > 64:
					_track_cache.clear()
				_track_cache[tk_ss] = [c_track, e_track, hits]
			trail_c = t >= swing_t0 - 0.02 and t <= hit_t + 0.16
			trail_c_str = 1.65 * _window(t, swing_t0 - 0.02, hit_t + 0.16, 0.03)
			cam_dolly = -0.55 * _pulse(t, hit_t, 0.07, 0.26)
			cam_fov = -2.6 * _pulse(t, hit_t, 0.06, 0.22)
			cam_target_off = Vector3(0.35 * _pulse(t, hit_t, 0.08, 0.28), 0.04, 0.0)

		# ======================================================================
		# 2. DOUBLE SLASH — Downward Chop -> Low Coil -> Rising Reverse Cut
		# ======================================================================
		"double_slash":
			var h1 := maxf(0.05, hit_t * 0.44)
			var h2 := hit_t
			c_track = [
				[0.0, _p_coil_right_high(-0.18), "smooth"],
				[maxf(0.012, h1 - 0.05), _p_coil_right_high(-0.22), "anticipation"],
				[h1, _p_cleave_low_left(0.76), "snap"],
				[lerpf(h1, h2, 0.52), _p_coil_low_left(0.84), "out"],
				[h2, _p_cut_high_right(1.12), "snap"],
				[minf(dur * 0.86, h2 + 0.24), _p_cut_high_right(1.16), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, h1 - 0.012), _e_brace(), "smooth"],
				[h1 + 0.02, _e_stagger(0.38, 0.78, 1.15, trail_col, 0.40), "snap"],
				[maxf(h1 + 0.03, h2 - 0.012), _e_stagger(0.42, 0.55, 0.0, trail_col, 0.20), "out"],
				[h2 + 0.025, _e_stagger(0.82, 1.25, 1.40, trail_col, 0.65), "snap"],
				[minf(dur * 0.88, h2 + 0.30), _e_stagger(0.88, 0.75, 0.0, trail_col, 0.25), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [
				{"t": h1, "win": 0.013, "scale": 0.10, "id": 1, "shake": 0.28, "kick": Vector3(0.22, -0.12, 0.0)},
				{"t": h2, "win": 0.017, "scale": 0.07, "id": 2, "shake": 0.46, "kick": Vector3(0.34, 0.16, -0.06)},
			]
			trail_c = t >= maxf(0.01, h1 - 0.06) and t <= h2 + 0.16
			trail_c_str = 1.75 * _window(t, maxf(0.01, h1 - 0.06), h2 + 0.16, 0.03)
			if t >= h1 - 0.04 and t <= h2 + 0.14:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 3, 0.035, 0.56)
			cam_dolly = -0.62 * _pulse(t, h2, 0.10, 0.28)
			cam_fov = -2.8 * _pulse(t, h2, 0.07, 0.22)
			cam_target_off = Vector3(0.42 * _pulse(t, h2, 0.10, 0.30), 0.06, 0.0)

		# ======================================================================
		# 3. SPIN SLASH — Stormcaller 360° Full-Body Whirlwind + 4 Ghosts
		# ======================================================================
		"spin_slash":
			var spin_t0 := maxf(0.015, hit_t - 0.11)
			var spin_t1 := minf(dur * 0.74, hit_t + 0.22)
			var pre_coil := _p_spin_whirl(-1.05, -0.10)
			pre_coil["pelvis_offset"] = Vector3(0.0, -0.22, 0.0)
			pre_coil["cloak_gust"] = 0.75
			c_track = [
				[0.0, pre_coil, "smooth"],
				[spin_t0, pre_coil, "anticipation"],
				[lerpf(spin_t0, hit_t, 0.55), _p_spin_whirl(-PI * 0.95, 0.42), "linear"],
				[hit_t, _p_spin_whirl(-TAU * 0.78, 0.86), "linear"],
				[spin_t1, _p_spin_whirl(-TAU, 0.94), "out"],
				[recov_t, _merge_pose(_p_ready(), {"root_rot": Vector3(0.0, -TAU, 0.0)}), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, hit_t - 0.012), _e_brace(), "smooth"],
				[hit_t + 0.025, _e_stagger(0.76, 1.25, 1.35, trail_col, 0.55), "snap"],
				[spin_t1 + 0.12, _e_stagger(0.84, 0.70, 0.0, trail_col, 0.22), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.015, "scale": 0.08, "id": 1, "shake": 0.42, "kick": Vector3(0.30, 0.06, 0.18)}]
			trail_c = t >= spin_t0 and t <= spin_t1 + 0.08
			trail_c_str = 1.95 * _window(t, spin_t0, spin_t1 + 0.08, 0.025)
			if t >= spin_t0 + 0.02 and t <= spin_t1 + 0.08:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 4, 0.032, 0.65)
			cam_dolly = -0.45 * _pulse(t, hit_t, 0.10, 0.30)
			cam_fov = 2.4 * _pulse(t, hit_t, 0.08, 0.26)

		# ======================================================================
		# 4. HEAVY CLEAVE / HAMMER SMASH — Towering Overhead -> Seismic Slam
		# ======================================================================
		"heavy_cleave":
			var peak_up := maxf(0.02, hit_t - 0.12)
			var pre_drop := maxf(0.015, hit_t - 0.065)
			c_track = [
				[0.0, _p_overhead_tower(-0.18, 0.02) if fast_hit else _p_ready(), "smooth"],
				[peak_up, _p_overhead_tower(-0.16, 0.08), "out"],
				[pre_drop, _p_overhead_tower(-0.08, 0.14), "anticipation"],
				[hit_t, _p_crater_slam(1.02), "heavy"],
				[minf(dur * 0.84, hit_t + 0.34), _p_crater_slam(1.06), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[peak_up, _e_brace(), "smooth"],
				[maxf(peak_up + 0.005, hit_t - 0.012), _e_brace(), "hold"],
				[hit_t + 0.025, _e_crushed(0.68, 1.45, skin_col, skin_s), "snap"],
				[minf(dur * 0.86, hit_t + 0.42), _e_stagger(0.92, 0.95, 0.0, skin_col, skin_s * 0.45), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.022, "scale": 0.055, "id": 1, "shake": 0.72, "kick": Vector3(0.28, -0.34, 0.0)}]
			trail_c = t >= pre_drop - 0.03 and t <= hit_t + 0.18
			trail_c_str = 2.1 * _window(t, pre_drop - 0.03, hit_t + 0.18, 0.025)
			cam_dolly = 0.38 * _bell(t, 0.0, peak_up) - 0.82 * _pulse(t, hit_t, 0.06, 0.36)
			cam_fov = -3.4 * _pulse(t, hit_t, 0.05, 0.32)
			cam_target_off = Vector3(0.45 * _pulse(t, hit_t, 0.06, 0.35), -0.14 * _pulse(t, hit_t, 0.04, 0.25), 0.0)

		# ======================================================================
		# 5. THRUST IMPALE — Piercing Fang Linear Lunge
		# ======================================================================
		"thrust_impale":
			c_track = [
				[0.0, _p_fence_coil(), "smooth"],
				[swing_t0, _p_fence_coil(), "anticipation"],
				[hit_t, _p_impale_lunge(1.32), "snap"],
				[follow_t, _p_impale_lunge(1.38), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, hit_t - 0.012), _e_brace(), "smooth"],
				[hit_t + 0.025, _e_stagger(0.95, 1.32, 1.40, trail_col, 0.55), "snap"],
				[follow_t + 0.10, _e_stagger(1.04, 0.82, 0.0, trail_col, 0.20), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.017, "scale": 0.07, "id": 1, "shake": 0.44, "kick": Vector3(0.42, 0.0, 0.0)}]
			trail_c = t >= swing_t0 - 0.02 and t <= hit_t + 0.14
			trail_c_str = 1.75 * _window(t, swing_t0 - 0.02, hit_t + 0.14, 0.025)
			if t >= swing_t0 and t <= hit_t + 0.12:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 3, 0.025, 0.62)
			cam_dolly = -0.68 * _pulse(t, hit_t, 0.06, 0.28)
			cam_fov = -3.2 * _pulse(t, hit_t, 0.05, 0.24)
			cam_target_off = Vector3(0.55 * _pulse(t, hit_t, 0.06, 0.30), 0.0, 0.0)

		# ======================================================================
		# 6. UPPERCUT LAUNCH — Skyward Rising Slash Launching Enemy Airborne!
		# ======================================================================
		"uppercut_launch":
			var apex_t := minf(dur * 0.62, hit_t + 0.18)
			var land_t := minf(dur * 0.84, apex_t + 0.24)
			c_track = [
				[0.0, _p_uppercut_scoop(), "smooth"],
				[swing_t0, _p_uppercut_scoop(), "anticipation"],
				[hit_t, _p_uppercut_sky(0.88, 0.48), "snap"],
				[apex_t, _p_uppercut_sky(0.94, 0.64), "out"],
				[land_t, _p_three_point_land(), "heavy"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, hit_t - 0.012), _e_brace(), "smooth"],
				[hit_t + 0.025, _e_launched(0.58, 0.86, 1.42, trail_col, 0.55), "snap"],
				[apex_t + 0.04, _e_launched(0.94, 1.18, 0.0, trail_col, 0.35), "out"],
				[land_t + 0.04, _e_crushed(1.06, 0.45, trail_col, 0.18), "heavy"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.018, "scale": 0.07, "id": 1, "shake": 0.52, "kick": Vector3(0.22, 0.36, 0.0)}]
			trail_c = t >= swing_t0 - 0.02 and t <= apex_t + 0.06
			trail_c_str = 1.85 * _window(t, swing_t0 - 0.02, apex_t + 0.06, 0.025)
			if t >= swing_t0 and t <= apex_t:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 3, 0.030, 0.58)
			cam_dolly = -0.52 * _pulse(t, hit_t, 0.07, 0.34)
			cam_target_off = Vector3(0.32 * _pulse(t, hit_t, 0.08, 0.36), 0.38 * _pulse(t, apex_t, 0.14, 0.28), 0.0)

		# ======================================================================
		# 7. POLEARM SWEEP — Spear Sweep & Blackflame Scythe Reap
		# ======================================================================
		"polearm_sweep":
			var coil_w := _p_coil_right_high(-0.22)
			coil_w["shoulder_r"] = Vector3(-0.88, -0.45, 0.72)
			coil_w["weapon_rot"] = Vector3(-0.24, -0.35, -0.22)
			coil_w["torso_rot"] = Vector3(-0.10, -1.02, -0.18)
			var sweep_end := _p_cleave_low_left(0.96)
			sweep_end["torso_rot"] = Vector3(0.14, 1.12, -0.26)
			sweep_end["shoulder_r"] = Vector3(0.76, 0.58, 0.72)
			sweep_end["weapon_rot"] = Vector3(0.16, 0.45, -0.58)
			c_track = [
				[0.0, coil_w if fast_hit else _p_ready(), "smooth"],
				[wind_hold_t, coil_w, "anticipation"],
				[hit_t, sweep_end, "snap"],
				[follow_t, sweep_end, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, hit_t - 0.012), _e_brace(), "smooth"],
				[hit_t + 0.025, _e_stagger(0.84, 1.28, 1.40, skin_col, skin_s), "snap"],
				[follow_t + 0.12, _e_stagger(0.94, 0.82, 0.0, skin_col, skin_s * 0.4), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.018, "scale": 0.075, "id": 1, "shake": 0.48, "kick": Vector3(0.30, 0.0, 0.24)}]
			trail_c = t >= wind_hold_t and t <= hit_t + 0.20
			trail_c_str = 1.95 * _window(t, wind_hold_t, hit_t + 0.20, 0.03)
			if t >= wind_hold_t + 0.02 and t <= hit_t + 0.14:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 3, 0.035, 0.52)
			cam_dolly = -0.52 * _pulse(t, hit_t, 0.08, 0.30)

		# ======================================================================
		# 8. DAGGER FLURRY / CLAW SWIPE — Rapid 4-Strike Rending Frenzy
		# ======================================================================
		"dagger_flurry":
			var b1 := hit_t * 0.18
			var b2 := hit_t * 0.44
			var b3 := hit_t * 0.72
			var b4 := hit_t
			var fl_r := _p_cleave_low_left(0.72)
			var fl_l := _p_cut_high_right(0.88)
			var fl_x := _p_cleave_low_left(1.04)
			var fl_fin := _p_cut_high_right(1.18)
			fl_fin["root_pos"] = Vector3(1.18, 0.12, 0.0)
			c_track = [
				[0.0, _p_iaido_crouch(-0.10), "smooth"],
				[b1, fl_r, "snap"],
				[b2, fl_l, "snap"],
				[b3, fl_x, "snap"],
				[b4, fl_fin, "snap"],
				[minf(dur * 0.86, b4 + 0.22), fl_fin, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[b1 + 0.02, _e_stagger(0.26, 0.55, 0.95, skin_col, skin_s * 0.4), "snap"],
				[b2 + 0.02, _e_stagger(0.44, 0.72, 1.05, skin_col, skin_s * 0.6), "snap"],
				[b3 + 0.02, _e_stagger(0.62, 0.88, 1.15, skin_col, skin_s * 0.8), "snap"],
				[b4 + 0.03, _e_stagger(0.98, 1.35, 1.45, skin_col, skin_s), "snap"],
				[minf(dur * 0.88, b4 + 0.28), _e_stagger(1.06, 0.82, 0.0, skin_col, skin_s * 0.4), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [
				{"t": b1, "win": 0.010, "scale": 0.16, "id": 1, "shake": 0.20, "kick": Vector3(0.14, -0.06, 0.05)},
				{"t": b2, "win": 0.010, "scale": 0.15, "id": 2, "shake": 0.24, "kick": Vector3(0.16, 0.08, -0.05)},
				{"t": b3, "win": 0.011, "scale": 0.14, "id": 3, "shake": 0.28, "kick": Vector3(0.20, -0.08, 0.06)},
				{"t": b4, "win": 0.018, "scale": 0.07, "id": 4, "shake": 0.52, "kick": Vector3(0.36, 0.14, 0.0)},
			]
			trail_c = t >= 0.01 and t <= b4 + 0.16
			trail_c_str = 1.85 * _window(t, 0.01, b4 + 0.16, 0.02)
			if t >= 0.02 and t <= b4 + 0.14:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 4, 0.028, 0.60)
			cam_dolly = -0.64 * _pulse(t, b4, 0.18, 0.28)
			cam_fov = -2.8 * _pulse(t, b4, 0.10, 0.22)

		# ======================================================================
		# 9. WHIP CRACK — Snapping Lash & Briar Whip
		# ======================================================================
		"whip_crack":
			var w_back := _p_coil_right_high(-0.24)
			w_back["shoulder_r"] = Vector3(-0.72, -0.42, 1.56)
			w_back["elbow_r"] = Vector3(0.0, 0.0, 0.84)
			var w_snap := _p_impale_lunge(0.68)
			w_snap["shoulder_r"] = Vector3(0.22, 0.30, 1.32)
			w_snap["weapon_rot"] = Vector3(0.10, 0.22, -0.88)
			c_track = [
				[0.0, w_back if fast_hit else _p_ready(), "smooth"],
				[wind_hold_t, w_back, "anticipation"],
				[hit_t, w_snap, "snap"],
				[follow_t, w_snap, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[hit_t + 0.03, _e_stagger(0.72, 1.12, 1.32, skin_col, skin_s), "snap"],
				[follow_t + 0.10, _e_stagger(0.78, 0.65, 0.0, skin_col, skin_s * 0.35), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.015, "scale": 0.09, "id": 1, "shake": 0.38, "kick": Vector3(0.32, -0.06, 0.10)}]
			trail_c = t >= wind_hold_t and t <= hit_t + 0.16
			trail_c_str = 1.65 * _window(t, wind_hold_t, hit_t + 0.16, 0.025)

		# ======================================================================
		# 10. SWORD COMBO — Carian Royal 3-Hit Ash of War (3 Hit-Stops!)
		# ======================================================================
		"sword_combo":
			var h1 := dur * 0.14
			var h2 := dur * 0.38
			var h3 := hit_t # dur * 0.645 (1.42s)
			var leap_t := lerpf(h2, h3, 0.58)
			c_track = [
				[0.0, _p_coil_right_high(-0.16), "smooth"],
				[h1 - 0.07, _p_coil_right_high(-0.22), "anticipation"],
				[h1, _p_cleave_low_left(0.72), "snap"],
				[lerpf(h1, h2, 0.48), _p_coil_low_left(0.80), "out"],
				[h2, _p_cut_high_right(1.06), "snap"],
				[leap_t, _p_aerial_leap(0.92, 0.72, false), "out"],
				[h3 - 0.06, _p_aerial_leap(1.12, 0.42, true), "heavy"],
				[h3, _p_crater_slam(1.24), "snap"],
				[minf(dur * 0.88, h3 + 0.34), _p_crater_slam(1.28), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, h1 - 0.012), _e_brace(), "smooth"],
				[h1 + 0.025, _e_stagger(0.32, 0.72, 1.10, trail_col, 0.38), "snap"],
				[maxf(h1 + 0.04, h2 - 0.012), _e_stagger(0.36, 0.50, 0.0, trail_col, 0.20), "out"],
				[h2 + 0.025, _e_stagger(0.68, 1.05, 1.25, trail_col, 0.55), "snap"],
				[maxf(leap_t, h3 - 0.012), _e_stagger(0.72, 0.72, 0.0, trail_col, 0.28), "out"],
				[h3 + 0.025, _e_crushed(1.10, 1.48, trail_col, 0.85), "snap"],
				[minf(dur * 0.90, h3 + 0.38), _e_stagger(1.22, 1.05, 0.0, trail_col, 0.42), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [
				{"t": h1, "win": 0.013, "scale": 0.11, "id": 1, "shake": 0.28, "kick": Vector3(0.20, -0.10, 0.06)},
				{"t": h2, "win": 0.014, "scale": 0.09, "id": 2, "shake": 0.38, "kick": Vector3(0.26, 0.14, -0.06)},
				{"t": h3, "win": 0.022, "scale": 0.055, "id": 3, "shake": 0.74, "kick": Vector3(0.38, -0.32, 0.0)},
			]
			var in_s1 := t >= h1 - 0.08 and t <= h1 + 0.16
			var in_s2 := t >= h2 - 0.08 and t <= h2 + 0.16
			var in_s3 := t >= leap_t and t <= h3 + 0.20
			trail_c = in_s1 or in_s2 or in_s3
			trail_c_str = 2.05 if in_s3 else (1.75 if in_s2 else 1.55)
			if trail_c:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 3, 0.036, 0.62)
			cam_dolly = -0.35 * _pulse(t, h1, 0.08, 0.24) - 0.45 * _pulse(t, h2, 0.08, 0.24) - 0.85 * _pulse(t, h3, 0.10, 0.38)
			cam_fov = -3.6 * _pulse(t, h3, 0.08, 0.30)
			cam_target_off = Vector3(0.55 * _pulse(t, h3, 0.20, 0.40), 0.22 * _bell(t, h2, h3), 0.0)

		# ======================================================================
		# 11. DASH STRIKE — Bloodhound Step Flash-Dash Past Enemy + 4 Ghosts!
		# ======================================================================
		"dash_strike":
			var slash_t := hit_t # 0.60s (u = 0.364)
			var crouch_end := maxf(0.10, slash_t - 0.16)
			var dash_mid := maxf(crouch_end + 0.03, slash_t - 0.065)
			var post_t := minf(dur * 0.82, slash_t + 0.36)
			var dash_pose := _p_iaido_crouch(1.45)
			dash_pose["torso_rot"] = Vector3(0.0, 0.35, -0.74)
			dash_pose["cloak_rot"] = Vector3(0.0, 0.0, -1.24)
			dash_pose["cloak_gust"] = 2.6
			dash_pose["cloak_whip"] = 2.3
			dash_pose["alpha"] = 0.46
			var iaido_end := _p_cleave_low_left(2.35)
			iaido_end["root_rot"] = Vector3(0.0, -2.55, 0.0) # Turned back facing enemy after slicing past!
			iaido_end["cloak_gust"] = 2.4
			iaido_end["cloak_whip"] = 2.1
			var iaido_hold := _p_cleave_low_left(2.42)
			iaido_hold["root_rot"] = Vector3(0.0, -2.75, 0.0)
			iaido_hold["weapon_rot"] = Vector3(0.24, 0.36, -1.32)
			c_track = [
				[0.0, _p_iaido_crouch(-0.18), "smooth"],
				[crouch_end, _p_iaido_crouch(-0.24), "anticipation"],
				[dash_mid, dash_pose, "out"],
				[slash_t, iaido_end, "snap"],
				[post_t, iaido_hold, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[slash_t - 0.012, _e_brace(), "smooth"],
				[slash_t + 0.025, _e_stagger(0.48, 0.98, 1.48, skin_col, skin_s), "snap"],
				[slash_t + 0.28, _e_crushed(0.76, 0.0, skin_col, skin_s * 0.78), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": slash_t, "win": 0.020, "scale": 0.055, "id": 1, "shake": 0.64, "kick": Vector3(0.44, -0.10, 0.14)}]
			trail_c = t >= crouch_end and t <= slash_t + 0.20
			trail_c_str = 2.2 * _window(t, crouch_end, slash_t + 0.20, 0.025)
			if t >= crouch_end + 0.01 and t <= slash_t + 0.22:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 4, 0.036, 0.78)
			cam_dolly = -0.58 * _pulse(t, slash_t, 0.12, 0.34)
			cam_fov = 4.2 * _bell(t, crouch_end, slash_t) - 2.8 * _pulse(t, slash_t, 0.06, 0.26)
			cam_target_off = Vector3(0.85 * _pulse(t, slash_t, 0.14, 0.42), -0.06, 0.0)

		# ======================================================================
		# 12. GROUND POUND — Heroic 1.65m Skyward Vault -> Crater Smash!
		# ======================================================================
		"ground_pound":
			var crouch_t := dur * 0.08
			var apex_t := lerpf(crouch_t, hit_t, 0.56)
			var plunge_t := maxf(apex_t + 0.04, hit_t - 0.08)
			c_track = [
				[0.0, _p_uppercut_scoop(), "smooth"],
				[crouch_t, _p_uppercut_scoop(), "anticipation"],
				[apex_t, _p_aerial_leap(0.68, 1.68, false), "out"],
				[plunge_t, _p_aerial_leap(1.04, 1.15, true), "in"],
				[hit_t, _p_crater_slam(1.18), "heavy"],
				[minf(dur * 0.84, hit_t + 0.42), _p_crater_slam(1.20), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[apex_t, _e_brace(), "smooth"],
				[maxf(apex_t + 0.005, hit_t - 0.012), _e_brace(), "hold"],
				[hit_t + 0.025, _e_launched(0.88, 1.05, 1.48, skin_col, skin_s), "snap"],
				[minf(dur * 0.72, hit_t + 0.28), _e_launched(1.16, 0.85, 0.0, skin_col, skin_s * 0.6), "out"],
				[minf(dur * 0.86, hit_t + 0.48), _e_crushed(1.22, 0.35, skin_col, skin_s * 0.3), "heavy"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.022, "scale": 0.05, "id": 1, "shake": 0.82, "kick": Vector3(0.24, -0.44, 0.0)}]
			trail_c = t >= apex_t and t <= hit_t + 0.18
			trail_c_str = 2.0 * _window(t, apex_t, hit_t + 0.18, 0.03)
			if t >= crouch_t + 0.04 and t <= hit_t + 0.12:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 3, 0.045, 0.56)
			cam_dolly = 0.52 * _bell(t, crouch_t, hit_t) - 0.78 * _pulse(t, hit_t, 0.06, 0.42)
			cam_fov = 2.6 * _bell(t, crouch_t, hit_t) - 3.0 * _pulse(t, hit_t, 0.05, 0.34)
			cam_target_off = Vector3(0.45 * _pulse(t, hit_t, 0.25, 0.45), 0.72 * _bell(t, crouch_t, hit_t), 0.0)

		# ======================================================================
		# 13. EARTH STOMP — Hoarah Loux Raised High Knee -> Seismic Stomp!
		# ======================================================================
		"earth_stomp":
			var tk := "earth_stomp|%s|%.3f|%.3f" % [fx_id, dur, hit_t]
			var cached_es: Variant = _track_cache.get(tk)
			if cached_es != null:
				c_track = cached_es[0]
				e_track = cached_es[1]
				hits = cached_es[2]
			else:
				var raise_t := maxf(0.02, hit_t - 0.12)
				c_track = [
					[0.0, _p_stomp_raise() if fast_hit else _p_ready(), "smooth"],
					[raise_t, _p_stomp_raise(), "out"],
					[hit_t, _p_stomp_impact(0.52), "heavy"],
					[minf(dur * 0.82, hit_t + 0.42), _p_stomp_impact(0.55), "out"],
					[recov_t, _p_ready(), "smooth"],
				]
				e_track = [
					[0.0, _e_guard(), "smooth"],
					[raise_t, _e_brace(), "smooth"],
					[maxf(raise_t + 0.005, hit_t - 0.012), _e_brace(), "hold"],
					[hit_t + 0.03, _e_launched(0.62, 0.68, 1.38, skin_col, skin_s), "snap"],
					[minf(dur * 0.76, hit_t + 0.30), _e_crushed(0.84, 0.0, skin_col, skin_s * 0.55), "heavy"],
					[recov_t, _e_guard(), "smooth"],
				]
				hits = [{"t": hit_t, "win": 0.020, "scale": 0.06, "id": 1, "shake": 0.78, "kick": Vector3(0.18, -0.42, 0.0)}]
				if _track_cache.size() > 64:
					_track_cache.clear()
				_track_cache[tk] = [c_track, e_track, hits]
			cam_dolly = -0.66 * _pulse(t, hit_t, 0.08, 0.38)
			cam_fov = -2.8 * _pulse(t, hit_t, 0.06, 0.30)
			cam_target_off = Vector3(0.28 * _pulse(t, hit_t, 0.08, 0.35), -0.16 * _pulse(t, hit_t, 0.04, 0.28), 0.0)

		# ======================================================================
		# 14. SKY INCANTATION — Meteor Call / Holy Smite / Lightning Call
		# ======================================================================
		"sky_incantation":
			var chant_t := maxf(0.06, hit_t - 0.16)
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[chant_t * 0.48, _p_incant_sky(), "out"],
				[chant_t, _p_incant_sky(), "anticipation"],
				[hit_t, _p_incant_command(0.32), "snap"],
				[minf(dur * 0.84, hit_t + 0.45), _p_incant_command(0.34), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[chant_t, _e_brace(), "smooth"],
				[maxf(chant_t + 0.005, hit_t - 0.012), _e_brace(), "hold"],
				[hit_t + 0.025, _e_crushed(0.76, 1.48, skin_col, skin_s), "snap"],
				[minf(dur * 0.86, hit_t + 0.52), _e_stagger(0.96, 1.05, 0.0, skin_col, skin_s * 0.70), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.018, "scale": 0.065, "id": 1, "shake": 0.68, "kick": Vector3(0.16, -0.36, 0.0)}]
			trail_c = t >= chant_t - 0.04 and t <= hit_t + 0.18
			trail_c_str = 1.45 * _window(t, chant_t - 0.04, hit_t + 0.18, 0.03)
			cam_dolly = 0.45 * _bell(t, 0.0, hit_t) - 0.52 * _pulse(t, hit_t, 0.06, 0.40)
			cam_target_off = Vector3(0.42 * _pulse(t, hit_t, 0.10, 0.45), 0.34 * _bell(t, 0.0, hit_t), 0.0)
			if cat == "lightning" or fx_id == "moves/lightning-call":
				enemy_shiver = _pulse(t, hit_t + 0.05, 0.02, 0.55)

		# ======================================================================
		# 15. SPELL THROW — Fireball / Ice Lance / Arcane / Bombs / Orbs
		# ======================================================================
		"spell_throw":
			var cast_t := clampf(hit_t * 0.45, 0.08, maxf(0.10, hit_t - 0.14))
			var wind_t := maxf(0.02, cast_t - 0.10)
			var throw_coil := _p_coil_right_high(-0.20)
			throw_coil["shoulder_l"] = Vector3(0.14, 0.28, 1.24)
			throw_coil["elbow_l"] = Vector3(0.0, 0.0, 0.14)
			var throw_rel := _p_impale_lunge(0.56)
			throw_rel["shoulder_r"] = Vector3(0.12, 0.24, 1.56)
			throw_rel["weapon_rot"] = Vector3(0.0, 0.0, -0.22)
			throw_rel["shoulder_l"] = Vector3(0.42, -0.28, -0.66)
			c_track = [
				[0.0, throw_coil if cast_t < 0.14 else _p_ready(), "smooth"],
				[wind_t, throw_coil, "anticipation"],
				[cast_t, throw_rel, "snap"],
				[minf(dur * 0.80, maxf(cast_t + 0.34, hit_t + 0.18)), throw_rel, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.02, hit_t - 0.012), _e_brace(), "smooth"],
				[hit_t + 0.025, _e_stagger(0.84, 1.24, 1.42, skin_col, skin_s), "snap"],
				[minf(dur * 0.88, hit_t + 0.44), _e_stagger(0.92, 0.78, 0.0, skin_col, skin_s * 0.65), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.016, "scale": 0.08, "id": 1, "shake": 0.50, "kick": Vector3(0.36, 0.04, 0.0)}]
			cam_dolly = -0.45 * _pulse(t, hit_t, 0.10, 0.34)
			cam_target_off = Vector3(0.58 * _pulse(t, hit_t, 0.14, 0.42), 0.06, 0.0)
			if cat == "ice" or fx_id == "moves/ice-lance-throw":
				enemy_shiver = _pulse(t, hit_t + 0.06, 0.02, 0.75)

		# ======================================================================
		# 16. ARCHER VOLLEY — Greatbow Draw & Crisp Release
		# ======================================================================
		"archer_volley":
			var loose_t := clampf(hit_t * 0.62, 0.08, maxf(0.10, hit_t - 0.10))
			var bow_draw := _pose_with_legs(_legs(0.12, 0.24, 0.26, -0.52), {
				"root_pos": Vector3(-0.18, 0.0, 0.0),
				"root_rot": Vector3(0.0, -0.52, 0.0),
				"torso_rot": Vector3(0.0, -0.22, 0.08),
				"head_rot": Vector3(0.0, 0.72, -0.04),
				"shoulder_l": Vector3(0.0, 0.56, 1.54),
				"elbow_l": Vector3(0.0, 0.0, 0.06),
				"shoulder_r": Vector3(-0.55, -0.22, 1.38),
				"elbow_r": Vector3(0.0, 0.0, 1.18),
				"weapon_rot": Vector3(0.0, 0.0, -0.92),
				"cloak_gust": 0.65,
				"weapon_ember": 1.1,
			})
			var bow_loose := _merge_pose(bow_draw, {
				"root_pos": Vector3(-0.24, 0.0, 0.0),
				"shoulder_r": Vector3(-0.88, -0.35, 0.65),
				"elbow_r": Vector3(0.0, 0.0, 0.32),
				"cloak_gust": 1.55,
				"cloak_whip": 1.15,
			})
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[loose_t * 0.45, bow_draw, "out"],
				[loose_t, bow_draw, "anticipation"],
				[loose_t + 0.05, bow_loose, "snap"],
				[minf(dur * 0.84, hit_t + 0.24), bow_loose, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[hit_t + 0.02, _e_stagger(0.76, 1.18, 1.38, trail_col, 0.48), "snap"],
				[minf(dur * 0.88, hit_t + 0.34), _e_stagger(0.84, 0.72, 0.0, trail_col, 0.20), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.014, "scale": 0.09, "id": 1, "shake": 0.36, "kick": Vector3(0.32, 0.02, 0.0)}]
			cam_target_off = Vector3(0.55 * _pulse(t, hit_t, 0.10, 0.35), 0.04, 0.0)

		# ======================================================================
		# 17. GUN BARRAGE — Hunter Triple Repeater Salvo
		# ======================================================================
		"gun_barrage":
			var s1 := dur * 0.09
			var s2 := dur * 0.36
			var s3 := hit_t
			var aim := _pose_with_legs(_legs(0.10, 0.22, 0.24, -0.20), {
				"root_pos": Vector3(-0.08, 0.0, 0.0),
				"torso_rot": Vector3(0.0, -0.26, -0.10),
				"head_rot": Vector3(0.0, 0.24, 0.06),
				"shoulder_r": Vector3(-0.10, 0.14, 1.48),
				"elbow_r": Vector3(0.0, 0.0, 0.08),
				"weapon_rot": Vector3(0.0, 0.0, -0.44),
				"shoulder_l": Vector3(0.24, -0.12, -0.22),
				"elbow_l": Vector3(0.0, 0.0, 0.46),
				"weapon_ember": 1.1,
			})
			var kick := _merge_pose(aim, {
				"root_pos": Vector3(-0.20, 0.0, 0.0),
				"torso_rot": Vector3(0.0, -0.34, 0.12),
				"shoulder_r": Vector3(-0.12, 0.10, 1.88),
				"weapon_rot": Vector3(0.0, 0.0, 0.08),
				"cloak_gust": 1.45,
				"cloak_whip": 1.05,
				"weapon_ember": 1.9,
			})
			c_track = [
				[0.0, aim, "smooth"],
				[s1, kick, "snap"],
				[lerpf(s1, s2, 0.55), aim, "out"],
				[s2, kick, "snap"],
				[lerpf(s2, s3, 0.55), aim, "out"],
				[s3, kick, "snap"],
				[minf(dur * 0.86, s3 + 0.24), aim, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[s1 + 0.04, _e_stagger(0.26, 0.58, 1.0, trail_col, 0.30), "snap"],
				[s2 + 0.04, _e_stagger(0.50, 0.78, 1.12, trail_col, 0.42), "snap"],
				[s3 + 0.04, _e_stagger(0.92, 1.24, 1.42, trail_col, 0.62), "snap"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [
				{"t": s1 + 0.03, "win": 0.010, "scale": 0.14, "id": 1, "shake": 0.22, "kick": Vector3(0.18, 0.04, 0.0)},
				{"t": s2 + 0.03, "win": 0.010, "scale": 0.14, "id": 2, "shake": 0.26, "kick": Vector3(0.22, 0.06, 0.0)},
				{"t": s3 + 0.03, "win": 0.016, "scale": 0.08, "id": 3, "shake": 0.46, "kick": Vector3(0.36, 0.08, 0.0)},
			]

		# ======================================================================
		# 18. HEAVY ORDNANCE — Jar Cannon Siege Blast
		# ======================================================================
		"heavy_ordnance":
			var fire_t := clampf(hit_t * 0.42, 0.15, hit_t - 0.18)
			var kneel := _pose_with_legs(_legs(0.30, 0.36, 0.34, -0.18), {
				"root_pos": Vector3(-0.14, 0.0, 0.0),
				"torso_rot": Vector3(0.0, -0.22, -0.14),
				"head_rot": Vector3(0.0, 0.20, 0.10),
				"shoulder_r": Vector3(-0.20, 0.08, 1.56),
				"elbow_r": Vector3(0.0, 0.0, 0.54),
				"shoulder_l": Vector3(-0.16, 0.22, 1.48),
				"elbow_l": Vector3(0.0, 0.0, 0.42),
				"weapon_ember": 1.4,
			})
			var kicked := _merge_pose(kneel, {
				"root_pos": Vector3(-0.62, 0.0, 0.0),
				"torso_rot": Vector3(0.0, -0.30, 0.34),
				"cloak_rot": Vector3(0.0, 0.0, -1.02),
				"shoulder_r": Vector3(-0.32, 0.0, 2.02),
				"cloak_gust": 2.4,
				"cloak_whip": 1.8,
				"weapon_ember": 2.2,
			})
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[fire_t - 0.08, kneel, "out"],
				[fire_t, kicked, "snap"],
				[hit_t, kneel, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[hit_t - 0.04, _e_brace(), "smooth"],
				[hit_t + 0.03, _e_launched(1.18, 1.15, 1.50, SKIN_CHAR, 0.96), "snap"],
				[minf(dur * 0.84, hit_t + 0.48), _e_crushed(1.42, 0.0, SKIN_CHAR, 0.72), "heavy"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [
				{"t": fire_t, "win": 0.012, "scale": 0.14, "id": 1, "shake": 0.36, "kick": Vector3(-0.28, 0.10, 0.0)},
				{"t": hit_t, "win": 0.022, "scale": 0.05, "id": 2, "shake": 0.88, "kick": Vector3(0.42, 0.26, 0.0)},
			]
			cam_dolly = -0.68 * _pulse(t, hit_t, 0.08, 0.46)

		# ======================================================================
		# 19. FROST NOVA SLAM & RADIAL BURSTS — Sky Gather -> Kneeling Slam
		# ======================================================================
		"frost_nova_slam":
			var gather_t := maxf(0.04, hit_t - 0.14)
			c_track = [
				[0.0, _p_incant_sky() if fast_hit else _p_ready(), "smooth"],
				[gather_t, _p_incant_sky(), "out"],
				[hit_t, _p_kneel_nova(0.28), "heavy"],
				[minf(dur * 0.82, hit_t + 0.52), _p_kneel_nova(0.30), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[gather_t, _e_brace(), "smooth"],
				[maxf(gather_t + 0.005, hit_t - 0.012), _e_brace(), "hold"],
				[hit_t + 0.025, _e_stagger(0.82, 1.22, 1.38, skin_col, skin_s), "snap"],
				[minf(dur * 0.86, hit_t + 0.65), _e_stagger(0.90, 0.88, 0.0, skin_col, skin_s * 0.85), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.018, "scale": 0.065, "id": 1, "shake": 0.68, "kick": Vector3(0.20, -0.32, 0.0)}]
			cam_dolly = 0.42 * _bell(t, 0.0, hit_t) - 0.65 * _pulse(t, hit_t, 0.06, 0.44)
			cam_fov = -2.8 * _pulse(t, hit_t, 0.06, 0.36)
			if cat == "ice" or cat == "lightning":
				enemy_shiver = _pulse(t, hit_t + 0.08, 0.02, 1.15)

		# ======================================================================
		# 20. BREATH / BEAM CHANNEL — Comet Azur / Dragon Breath / Arc Stream
		# ======================================================================
		"breath_beam_channel":
			var ch_t0 := dur * 0.14
			var ch_t1 := dur * 0.78
			var rec_wave := sin(t * 24.0) * 0.35 + 0.65 if (t >= ch_t0 and t <= ch_t1) else 0.0
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[ch_t0, _p_beam_channel(rec_wave), "snap"],
				[ch_t1, _p_beam_channel(rec_wave * 0.8), "linear"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[ch_t0 + 0.06, _e_stagger(0.62, 1.05, 0.85, skin_col, skin_s), "snap"],
				[ch_t1, _e_stagger(0.86, 1.15, 0.35, skin_col, skin_s), "linear"],
				[recov_t, _e_guard(), "smooth"],
			]
			var beam_env := _window(t, ch_t0, ch_t1, 0.08)
			cam_shake = 0.24 * beam_env
			cam_dolly = -0.42 * beam_env
			cam_fov = 2.4 * beam_env
			enemy_shiver = beam_env * 0.9

		# ======================================================================
		# 21. DARK DESTINED DEATH — Maliketh Shadow Invocation
		# ======================================================================
		"dark_destined_death":
			var rise_t := maxf(0.08, hit_t - 0.18)
			var dark_float := _p_incant_sky()
			dark_float["root_pos"] = Vector3(-0.08, 0.28, 0.0)
			dark_float["shoulder_r"] = Vector3(-0.82, -0.25, 1.72)
			dark_float["shoulder_l"] = Vector3(0.86, 0.25, 1.66)
			dark_float["cloak_rot"] = Vector3(0.0, 0.0, -0.88)
			dark_float["cloak_gust"] = 2.2
			dark_float["cloak_whip"] = 1.9
			dark_float["status_tint"] = SKIN_SHADOW
			dark_float["status_strength"] = 0.52
			var dark_unleash := _p_incant_command(0.42)
			dark_unleash["status_tint"] = SKIN_SHADOW
			dark_unleash["status_strength"] = 0.72
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[rise_t, dark_float, "out"],
				[hit_t, dark_unleash, "snap"],
				[minf(dur * 0.84, hit_t + 0.56), dark_unleash, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[rise_t, _e_brace(), "smooth"],
				[maxf(rise_t + 0.005, hit_t - 0.012), _e_brace(), "hold"],
				[hit_t + 0.025, _e_crushed(0.92, 1.45, SKIN_SHADOW, 1.12), "snap"],
				[minf(dur * 0.88, hit_t + 0.70), _e_stagger(1.06, 1.02, 0.0, SKIN_SHADOW, 0.82), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.020, "scale": 0.06, "id": 1, "shake": 0.76, "kick": Vector3(0.28, -0.24, 0.0)}]
			trail_c = t >= rise_t and t <= hit_t + 0.22
			trail_c_str = 1.7 * _window(t, rise_t, hit_t + 0.22, 0.04)
			cam_dolly = 0.50 * _bell(t, 0.0, hit_t) - 0.72 * _pulse(t, hit_t, 0.06, 0.48)
			cam_fov = -3.2 * _pulse(t, hit_t, 0.06, 0.36)
			wind_scale = 2.2

		# ======================================================================
		# 22. EXPLOSIVE DETONATION — Blastwave Shield Brace + Enemy Hurled Back
		# ======================================================================
		"explosive_detonation":
			var trig_t := maxf(0.03, hit_t - 0.10)
			var blast_brace := _p_shield_brace(-0.46)
			blast_brace["show_shield"] = false
			blast_brace["shoulder_l"] = Vector3(-0.22, -0.26, 1.48)
			blast_brace["elbow_l"] = Vector3(0.0, 0.0, 0.92)
			blast_brace["cloak_rot"] = Vector3(0.0, 0.0, -1.12)
			blast_brace["cloak_gust"] = 2.65
			blast_brace["cloak_whip"] = 2.25
			c_track = [
				[0.0, _p_incant_command(0.18) if fast_hit else _p_ready(), "smooth"],
				[trig_t, _p_incant_command(0.24), "out"],
				[hit_t + 0.04, blast_brace, "snap"],
				[minf(dur * 0.80, hit_t + 0.56), blast_brace, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, hit_t - 0.012), _e_brace(), "smooth"],
				[hit_t + 0.025, _e_launched(1.16, 1.12, 1.50, SKIN_CHAR, 1.05), "snap"],
				[minf(dur * 0.74, hit_t + 0.42), _e_crushed(1.38, 0.0, SKIN_CHAR, 0.85), "heavy"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.022, "scale": 0.055, "id": 1, "shake": 0.86, "kick": Vector3(0.32, 0.24, 0.0)}]
			cam_dolly = 0.65 * _pulse(t, hit_t, 0.05, 0.55)
			cam_fov = 4.6 * _pulse(t, hit_t, 0.05, 0.42)

		# ======================================================================
		# 23. PARRY & RIPOSTE — Enemy Lunges & Swings, Caster Snaps Golden Parry!
		# ======================================================================
		"parry_riposte":
			var p_pre := maxf(0.015, hit_t - 0.045)
			var p_open := minf(dur * 0.84, hit_t + 0.34)
			c_track = [
				[0.0, _p_shield_brace(-0.08), "smooth"],
				[p_pre, _p_shield_brace(-0.12), "anticipation"],
				[hit_t, _p_parry_deflect(), "snap"],
				[p_open, _p_parry_deflect(), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			# ENEMY INITIATES THE ATTACK (-X toward Caster) and gets VIOLENTLY DEFLECTED!
			e_track = [
				[0.0, _e_attack_windup(-0.42), "smooth"],
				[p_pre, _e_attack_windup(-0.56), "anticipation"],
				[hit_t, _e_attack_strike(-0.84), "snap"],
				[hit_t + 0.065, _e_parried_open(0.76, 1.50), "snap"],
				[p_open + 0.06, _e_parried_open(0.88, 0.0), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.024, "scale": 0.045, "id": 1, "shake": 0.68, "kick": Vector3(-0.26, 0.18, 0.14)}]
			trail_e = t >= 0.01 and t <= hit_t + 0.06
			trail_e_str = 2.0 * _window(t, 0.01, hit_t + 0.06, 0.015)
			trail_c = t >= hit_t - 0.02 and t <= hit_t + 0.14
			trail_c_str = 1.45 * _window(t, hit_t - 0.02, hit_t + 0.14, 0.02)
			cam_dolly = -0.82 * _pulse(t, hit_t, 0.05, 0.34)
			cam_fov = -4.2 * _pulse(t, hit_t, 0.04, 0.28)
			cam_target_off = Vector3(0.32 * _pulse(t, hit_t, 0.06, 0.32), 0.10, 0.0)

		# ======================================================================
		# 24. GREATSHIELD GUARD — Enemy Cleaves Caster's Locked Gothic Shield!
		# ======================================================================
		"greatshield_guard":
			var b_pre := maxf(0.014, hit_t - 0.035)
			var b_skid := _p_shield_brace(-0.42)
			b_skid["hit_flash"] = 0.85
			b_skid["status_tint"] = trail_col
			b_skid["status_strength"] = 0.55
			b_skid["cloak_gust"] = 2.4
			b_skid["cloak_whip"] = 1.8
			c_track = [
				[0.0, _p_shield_brace(-0.04), "smooth"],
				[b_pre, _p_shield_brace(-0.08), "anticipation"],
				[hit_t, b_skid, "snap"],
				[minf(dur * 0.82, hit_t + 0.28), _p_shield_brace(-0.44), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_attack_windup(-0.38), "smooth"],
				[b_pre, _e_attack_windup(-0.54), "anticipation"],
				[hit_t, _e_attack_strike(-0.86), "snap"],
				[hit_t + 0.10, _e_stagger(0.34, 0.82, 0.72, trail_col, 0.42), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.018, "scale": 0.07, "id": 1, "shake": 0.56, "kick": Vector3(-0.34, -0.08, 0.0)}]
			trail_e = t >= 0.01 and t <= hit_t + 0.08
			trail_e_str = 1.85 * _window(t, 0.01, hit_t + 0.08, 0.015)
			cam_dolly = -0.58 * _pulse(t, hit_t, 0.05, 0.28)
			cam_fov = -2.6 * _pulse(t, hit_t, 0.04, 0.24)

		# ======================================================================
		# 25. HEAVY LANDING — Heroic Drop From +2.35m Into 3-Point Stone Slam!
		# ======================================================================
		"heavy_landing":
			var drop_high := _p_aerial_leap(0.0, 2.35, true)
			var drop_low := _p_aerial_leap(0.04, 1.35, true)
			c_track = [
				[0.0, drop_high, "smooth"],
				[maxf(0.02, hit_t * 0.48), drop_low, "in"],
				[hit_t, _p_three_point_land(), "heavy"],
				[minf(dur * 0.78, hit_t + 0.42), _p_three_point_land(), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[maxf(0.01, hit_t - 0.012), _e_guard(), "hold"],
				[hit_t + 0.025, _e_stagger(0.46, 0.85, 0.55, SKIN_STONE, 0.35), "snap"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.020, "scale": 0.06, "id": 1, "shake": 0.76, "kick": Vector3(0.0, -0.44, 0.0)}]
			if t <= hit_t + 0.06:
				ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", trail_col, 2, 0.025, 0.45)
			cam_target_off = Vector3(0.0, 0.85 * clampf(1.0 - t / maxf(0.02, hit_t), 0.0, 1.0), 0.0)
			cam_dolly = -0.56 * _pulse(t, hit_t, 0.05, 0.36)

		# ======================================================================
		# 26. IMPACT STRIKE — Crisp Hit-Flash / Crit / Damage Blow
		# ======================================================================
		"impact_strike":
			var s_pre := maxf(0.012, hit_t * 0.45)
			c_track = [
				[0.0, _p_coil_right_high(-0.10), "smooth"],
				[s_pre, _p_coil_right_high(-0.14), "anticipation"],
				[hit_t, _p_cleave_low_left(0.95), "snap"],
				[minf(dur * 0.82, hit_t + 0.22), _p_cleave_low_left(1.0), "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_brace(), "smooth"],
				[hit_t + 0.015, _e_stagger(0.76, 1.25, 1.50, trail_col, 0.65), "snap"],
				[minf(dur * 0.84, hit_t + 0.26), _e_stagger(0.84, 0.78, 0.0, trail_col, 0.25), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.016, "scale": 0.075, "id": 1, "shake": 0.56, "kick": Vector3(0.36, -0.10, 0.08)}]
			trail_c = t >= 0.01 and t <= hit_t + 0.14
			trail_c_str = 1.65 * _window(t, 0.01, hit_t + 0.14, 0.02)
			cam_dolly = -0.62 * _pulse(t, hit_t, 0.04, 0.26)
			cam_fov = -3.2 * _pulse(t, hit_t, 0.04, 0.22)

		# ======================================================================
		# 27. TELEPORT ARRIVE — Blink-In / Warp-In / Summon Materialization
		# ======================================================================
		"teleport_arrive":
			var phase_start := maxf(0.05, hit_t * 0.46)
			var hidden_p := _merge_pose(_p_three_point_land(), {
				"root_pos": Vector3(0.0, 0.42, 0.0),
				"alpha": 0.0,
				"status_tint": trail_col,
				"status_strength": 1.35,
			})
			var mid_p := _merge_pose(_p_three_point_land(), {
				"root_pos": Vector3(0.0, 0.16, 0.0),
				"alpha": 0.62,
				"status_tint": trail_col,
				"status_strength": 1.15,
				"hit_flash": 0.85,
			})
			var land_p := _merge_pose(_p_three_point_land(), {
				"alpha": 1.0,
				"status_tint": trail_col,
				"status_strength": 0.55,
				"hit_flash": 0.55,
			})
			c_track = [
				[0.0, hidden_p, "hold"],
				[phase_start, hidden_p, "hold"],
				[lerpf(phase_start, hit_t, 0.58), mid_p, "out"],
				[hit_t, land_p, "snap"],
				[minf(dur * 0.86, hit_t + 0.36), _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[hit_t + 0.06, _e_brace(), "out"],
				[recov_t, _e_guard(), "smooth"],
			]
			hits = [{"t": hit_t, "win": 0.012, "scale": 0.14, "id": 1, "shake": 0.30, "kick": Vector3(0.0, -0.18, 0.0)}]
			if t >= phase_start * 0.6 and t <= hit_t + 0.24:
				var g_a := 0.72 * _window(t, phase_start * 0.6, hit_t + 0.24, 0.10)
				ghosts = [
					{"who": "caster", "pos": Vector3(-0.24, 0.28, -0.14), "yaw": 0.18, "alpha": g_a * 0.75, "color": trail_col, "torso_pitch": -0.45},
					{"who": "caster", "pos": Vector3(0.20, 0.18, 0.14), "yaw": -0.16, "alpha": g_a * 0.55, "color": core_col, "torso_pitch": -0.35},
				]
			cam_dolly = -0.45 * _pulse(t, hit_t, 0.12, 0.36)

		# ======================================================================
		# 28. TELEPORT VANISH — Blink-Out / Warp-Out / Disintegrate
		# ======================================================================
		"teleport_vanish":
			var charge_t := maxf(0.06, hit_t - 0.16)
			var snap_t := hit_t
			var coil_v := _merge_pose(_p_iaido_crouch(0.0), {
				"status_tint": trail_col,
				"status_strength": 0.95,
				"weapon_ember": 1.45,
			})
			var rise_v := _merge_pose(_p_incant_sky(), {
				"root_pos": Vector3(0.0, 0.36, 0.0),
				"alpha": 0.42,
				"status_tint": trail_col,
				"status_strength": 1.40,
				"hit_flash": 1.10,
			})
			var gone_v := _merge_pose(rise_v, {
				"root_pos": Vector3(0.0, 0.72, 0.0),
				"alpha": 0.0,
				"hit_flash": 0.0,
			})
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[charge_t, coil_v, "out"],
				[lerpf(charge_t, snap_t, 0.72), rise_v, "snap"],
				[snap_t, gone_v, "out"],
				[dur, gone_v, "hold"],
			]
			e_track = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]
			if t >= charge_t and t <= minf(dur, snap_t + 0.36):
				var ga := 0.78 * exp(-maxf(0.0, t - snap_t) / 0.18)
				ghosts = [
					{"who": "caster", "pos": Vector3(0.0, 0.18 + maxf(0.0, t - snap_t) * 0.8, 0.0), "yaw": 0.0, "alpha": ga, "color": trail_col, "torso_pitch": 0.18},
					{"who": "caster", "pos": Vector3(-0.18, 0.06, 0.12), "yaw": 0.22, "alpha": ga * 0.52, "color": core_col, "torso_pitch": -0.24},
				]
			cam_fov = 3.2 * _pulse(t, snap_t, 0.08, 0.26)

		# ======================================================================
		# 29. HOLY GRACE RITUAL — Erdtree Blessing / Level-Up / Great Rune Claim
		# ======================================================================
		"holy_grace_ritual":
			var peak_t := hit_t if raw_hit > 0.0 else dur * 0.42
			var salute_hi := _p_grace_salute(0.08)
			salute_hi["status_tint"] = SKIN_HOLY
			salute_hi["status_strength"] = 0.62
			salute_hi["weapon_ember"] = 2.0
			salute_hi["cloak_gust"] = 1.65
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[maxf(0.06, peak_t - 0.14), _p_grace_salute(0.02), "out"],
				[peak_t, salute_hi, "smooth"],
				[minf(dur * 0.84, peak_t + 0.55), salute_hi, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]
			cam_dolly = -0.42 * _pulse(t, peak_t, 0.18, 0.55)
			cam_target_off = Vector3(-0.22 * _pulse(t, peak_t, 0.18, 0.55), 0.16 * _pulse(t, peak_t, 0.18, 0.55), 0.0)

		# ======================================================================
		# 30. STATUS AFFLICTION — Bespoke Per-Status Acting (All 13 + Freeze/Elec)
		# ======================================================================
		"status_affliction":
			var st_out := _build_status_choreo(fx_id, dur, hit_t, t, c_base, e_base)
			c_track = st_out["c_track"]
			e_track = st_out["e_track"]
			ghosts = st_out["ghosts"]
			caster_shiver = float(st_out["c_shiver"])
			enemy_shiver = float(st_out["e_shiver"])
			cam_dolly = float(st_out["dolly"])
			cam_shake = float(st_out["shake"])

		# ======================================================================
		# 31. TRANSITION SLASH WIPE & VEIL
		# ======================================================================
		"transition_slash_wipe":
			c_track = [
				[0.0, _p_coil_right_high(-0.22), "smooth"],
				[maxf(0.04, hit_t - 0.12), _p_coil_right_high(-0.26), "anticipation"],
				[hit_t, _p_cleave_low_left(1.05), "snap"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [
				[0.0, _e_guard(), "smooth"],
				[hit_t + 0.04, _e_stagger(0.74, 1.12, 1.25, trail_col, 0.55), "snap"],
				[recov_t, _e_guard(), "smooth"],
			]
			trail_c = t >= hit_t - 0.12 and t <= hit_t + 0.18
			trail_c_str = 2.1 * _window(t, hit_t - 0.12, hit_t + 0.18, 0.03)
			cam_dolly = -0.52 * _pulse(t, hit_t, 0.08, 0.28)

		"transition_veil":
			var sweep := _merge_pose(_p_ready(), {
				"torso_rot": Vector3(0.0, -0.32, -0.14),
				"cloak_rot": Vector3(0.0, 0.22, -0.78),
				"cloak_gust": 1.95,
				"cloak_whip": 1.35,
				"weapon_ember": 1.25,
			})
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[hit_t, sweep, "out"],
				[recov_t, _p_ready(), "smooth"],
			]
			e_track = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]

		# ======================================================================
		# 32. JETPACK HOVER & STOIC AMBIENT WATCH (Weather / Critters / Props)
		# ======================================================================
		"jetpack_hover":
			var hov := 0.56 + 0.08 * sin(t * 5.2)
			var jp := _p_aerial_leap(0.18, hov, false)
			jp["torso_rot"] = Vector3(0.0, 0.0, -0.28)
			jp["shoulder_r"] = Vector3(-0.34, -0.10, 0.22)
			jp["shoulder_l"] = Vector3(0.38, 0.10, 0.18)
			jp["hip_l"] = Vector3(0.0, 0.0, 0.34)
			jp["knee_l"] = Vector3(0.0, 0.0, -0.58)
			jp["hip_r"] = Vector3(0.0, 0.0, -0.18)
			jp["knee_r"] = Vector3(0.0, 0.0, -0.36)
			jp["cloak_gust"] = 2.2
			jp["cloak_whip"] = 1.6
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[dur * 0.16, jp, "out"],
				[dur * 0.82, jp, "linear"],
				[dur * 0.98, _p_ready(), "smooth"],
			]
			e_track = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]

		"weather_vigil":
			wind_scale = 2.4 if fx_id in ["weather/storm", "weather/blizzard", "weather/rain"] else 1.35
			var lean_in := -0.14 if wind_scale > 1.8 else -0.05
			var vig := _merge_pose(_p_ready(), {
				"torso_rot": Vector3(0.0, -0.08, lean_in),
				"head_rot": Vector3(0.0, 0.10, 0.14 if fx_id in ["weather/aurora", "weather/shooting-stars", "weather/god-rays"] else -0.06),
				"cloak_rot": Vector3(0.0, 0.0, -0.45 * wind_scale * 0.5),
				"cloak_gust": 0.55 * wind_scale,
				"cloak_whip": 0.35 * wind_scale,
				"weapon_ember": 0.35,
			})
			c_track = [[0.0, vig, "smooth"], [dur, vig, "smooth"]]
			e_track = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]

		"critter_watch":
			var look_y := 0.24 * sin(t * 2.1)
			var look_p := 0.16 * cos(t * 1.5)
			var watch := _merge_pose(_p_ready(), {
				"head_rot": Vector3(0.0, look_y, look_p),
				"torso_rot": Vector3(0.0, look_y * 0.25, -0.04),
			})
			c_track = [[0.0, watch, "smooth"], [dur, watch, "smooth"]]
			e_track = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]

		_:
			c_track = [[0.0, _p_ready(), "smooth"], [dur, _p_ready(), "smooth"]]
			e_track = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]

	# Evaluate caster & enemy tracks
	var caster_pose := _eval_track(c_track, t, c_base)
	var enemy_pose := _eval_track(e_track, t, e_base)

	# Continuous organic breathing & wind ripple (suppressed while vanished or frozen/petrified rigid)
	var rigid_fx := fx_id in ["ice/freeze", "status/frozen", "status/petrified"]
	if float(caster_pose["alpha"]) > 0.2:
		var c_rigid := rigid_fx and float(caster_pose["status_strength"]) > 0.9
		_apply_living_breath(caster_pose, et, false, wind_scale, 0.0 if c_rigid else 1.0)
	if float(enemy_pose["alpha"]) > 0.2:
		var e_rigid := rigid_fx and float(enemy_pose["status_strength"]) > 0.9
		_apply_living_breath(enemy_pose, et, true, wind_scale, 0.0 if e_rigid else 1.0)

	# High-frequency frost/shock micro-shiver
	if caster_shiver > 0.01:
		var sv := sin(et * 52.0) * 0.032 * caster_shiver
		var rp: Vector3 = caster_pose["root_pos"]
		caster_pose["root_pos"] = Vector3(rp.x, rp.y, rp.z + sv)
		var tr: Vector3 = caster_pose["torso_rot"]
		caster_pose["torso_rot"] = Vector3(tr.x + sv * 2.2, tr.y, tr.z)
	if enemy_shiver > 0.01:
		var sv := sin(et * 56.0 + 1.1) * 0.035 * enemy_shiver
		var rp: Vector3 = enemy_pose["root_pos"]
		enemy_pose["root_pos"] = Vector3(rp.x, rp.y, rp.z + sv)
		var tr: Vector3 = enemy_pose["torso_rot"]
		enemy_pose["torso_rot"] = Vector3(tr.x + sv * 2.4, tr.y, tr.z)

	# Evaluate hit-stops & camera impact kick/shake across all scheduled hits
	var hs_active := false
	var hs_scale := 1.0
	var hs_id := 0
	for h in hits:
		var ht := float(h["t"])
		var hwin := float(h["win"])
		if t >= ht - 0.008 and t <= ht + hwin:
			hs_active = true
			hs_scale = minf(hs_scale, float(h["scale"]))
			hs_id = int(h["id"])
		var hp := _pulse(t, ht, 0.015, 0.20)
		cam_shake = maxf(cam_shake, float(h["shake"]) * hp)
		cam_kick += (h["kick"] as Vector3) * _pulse(t, ht, 0.012, 0.14)

	return {
		"caster": caster_pose,
		"enemy": enemy_pose,
		"camera": {
			"shake_amp": clampf(_sanf(cam_shake, 0.0), 0.0, 1.5),
			"kick_dir": _sanv(cam_kick, 1.2),
			"dolly": clampf(_sanf(cam_dolly, 0.0), -1.6, 1.4),
			"fov_delta": clampf(_sanf(cam_fov, 0.0), -6.0, 6.0),
			"target_offset": _sanv(cam_target_off, 2.0),
		},
		"hit_stop": {
			"active": hs_active,
			"time_scale": clampf(_sanf(hs_scale, 1.0), 0.04, 1.0),
			"hit_id": hs_id,
		},
		"trail": {
			"caster_on": trail_c and trail_c_str > 0.04,
			"caster_strength": clampf(_sanf(trail_c_str, 0.0), 0.0, 2.5),
			"enemy_on": trail_e and trail_e_str > 0.04,
			"enemy_strength": clampf(_sanf(trail_e_str, 0.0), 0.0, 2.5),
			"color": trail_col,
			"core_color": core_col,
		},
		"ghosts": ghosts,
		"act_name": act_name,
	}


# ==============================================================================
# Bespoke Status Affliction Sub-Choreographies
# ==============================================================================

static func _build_status_choreo(
	fx_id: String,
	dur: float,
	hit_t: float,
	t: float,
	c_base: Dictionary,
	_e_base: Dictionary
) -> Dictionary:
	var c_track: Array = []
	var e_track: Array = [[0.0, _e_guard(), "smooth"], [dur, _e_guard(), "smooth"]]
	var ghosts: Array = []
	var c_shiver := 0.0
	var e_shiver := 0.0
	var dolly := 0.0
	var shake := 0.0

	match fx_id:
		"status/burning":
			var fl1 := _pose_with_legs(_legs(0.14, 0.14, 0.18, -0.18), {
				"root_pos": Vector3(-0.14, 0.0, 0.0),
				"torso_rot": Vector3(0.10, -0.34, 0.24),
				"head_rot": Vector3(0.0, 0.28, 0.22),
				"shoulder_r": Vector3(-0.72, -0.22, 1.65),
				"elbow_r": Vector3(0.0, 0.0, 0.85),
				"shoulder_l": Vector3(0.66, 0.22, 1.48),
				"elbow_l": Vector3(0.0, 0.0, 0.72),
				"status_tint": SKIN_CHAR, "status_strength": 1.15, "cloak_gust": 1.8, "cloak_whip": 1.4,
			})
			var fl2 := _merge_pose(fl1, {
				"torso_rot": Vector3(-0.12, 0.36, 0.18),
				"shoulder_r": Vector3(-0.42, 0.20, 1.12),
				"shoulder_l": Vector3(0.84, -0.18, 1.92),
			})
			c_track = [[0.0, fl1, "smooth"], [dur * 0.35, fl2, "out"], [dur * 0.72, fl1, "out"], [dur, fl2, "smooth"]]
			c_shiver = 0.75

		"lightning/electrified":
			var zap := _pose_with_legs(_legs(0.10, 0.16, 0.16), {
				"torso_rot": Vector3(0.08, 0.14, 0.28),
				"head_rot": Vector3(0.0, 0.0, 0.36),
				"shoulder_r": Vector3(-0.92, -0.22, 1.18),
				"elbow_r": Vector3(0.0, 0.0, 0.65),
				"shoulder_l": Vector3(0.92, 0.22, 1.18),
				"elbow_l": Vector3(0.0, 0.0, 0.65),
				"status_tint": SKIN_SHOCK, "status_strength": 1.25, "hit_flash": 0.45 * absf(sin(t * 28.0)),
				"cloak_gust": 1.9, "cloak_whip": 1.5,
			})
			c_track = [[0.0, zap, "smooth"], [dur, zap, "smooth"]]
			c_shiver = 1.45
			shake = 0.18

		"ice/freeze", "status/frozen":
			var encase_t := dur * 0.18
			var break_t := dur * 0.66
			var fear := _pose_with_legs(_legs(0.16, 0.14, 0.18), {
				"torso_rot": Vector3(0.0, -0.18, 0.24),
				"head_rot": Vector3(0.0, 0.14, 0.22),
				"shoulder_r": Vector3(-0.32, 0.18, 1.28),
				"elbow_r": Vector3(0.0, 0.0, 0.96),
				"shoulder_l": Vector3(0.32, -0.18, 1.32),
				"elbow_l": Vector3(0.0, 0.0, 0.96),
				"status_tint": SKIN_ICE, "status_strength": 1.35,
			})
			var free_burst := _merge_pose(_p_incant_sky(), {
				"status_tint": SKIN_ICE, "status_strength": 0.35, "hit_flash": 0.75, "cloak_gust": 2.0,
			})
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[encase_t, fear, "snap"],
				[break_t, fear, "hold"],
				[break_t + 0.08, free_burst, "snap"],
				[dur * 0.92, _p_ready(), "smooth"],
			]
			c_shiver = 0.85 if (t >= encase_t and t <= break_t) else 0.0
			shake = 0.35 * _pulse(t, break_t, 0.02, 0.18)

		"status/petrified":
			var stone := _pose_with_legs(_legs(0.24, 0.12, 0.12), {
				"torso_rot": Vector3(0.08, 0.12, -0.34),
				"head_rot": Vector3(0.06, -0.08, -0.28),
				"shoulder_r": Vector3(-0.14, 0.0, 0.22),
				"shoulder_l": Vector3(0.14, 0.0, 0.26),
				"status_tint": SKIN_STONE, "status_strength": 1.35,
			})
			c_track = [
				[0.0, _p_ready(), "smooth"],
				[hit_t * 0.65, stone, "heavy"],
				[dur * 0.80, stone, "hold"],
				[dur * 0.96, _p_ready(), "smooth"],
			]

		"status/rage":
			var roar := _pose_with_legs(_legs(0.22, 0.32, 0.34), {
				"root_pos": Vector3(0.18, 0.0, 0.0),
				"torso_rot": Vector3(0.0, 0.0, 0.36),
				"head_rot": Vector3(0.0, 0.0, 0.44),
				"cloak_rot": Vector3(0.0, 0.0, -0.96),
				"shoulder_r": Vector3(-1.05, -0.24, -0.28),
				"elbow_r": Vector3(0.0, 0.0, 0.88),
				"weapon_rot": Vector3(0.0, 0.0, 0.56),
				"shoulder_l": Vector3(1.05, 0.24, -0.28),
				"elbow_l": Vector3(0.0, 0.0, 0.92),
				"status_tint": SKIN_BLOOD, "status_strength": 1.15, "weapon_ember": 2.2,
				"cloak_gust": 2.4, "cloak_whip": 2.0,
			})
			c_track = [[0.0, _p_iaido_crouch(0.0), "smooth"], [hit_t, roar, "snap"], [dur * 0.82, roar, "out"], [dur, _p_ready(), "smooth"]]
			dolly = -0.58 * _pulse(t, hit_t, 0.08, 0.45)
			shake = 0.42 * _pulse(t, hit_t, 0.04, 0.32)

		"status/haste":
			var dash_a := _p_iaido_crouch(0.32)
			dash_a["status_tint"] = SKIN_ARCANE; dash_a["status_strength"] = 0.72
			var dash_b := _p_iaido_crouch(-0.18)
			dash_b["status_tint"] = SKIN_ARCANE; dash_b["status_strength"] = 0.72
			c_track = [
				[0.0, dash_b, "smooth"],
				[dur * 0.25, dash_a, "snap"],
				[dur * 0.50, dash_b, "snap"],
				[dur * 0.75, dash_a, "snap"],
				[dur, dash_b, "snap"],
			]
			ghosts = _make_ghosts_from_track(c_track, c_base, t, "caster", SKIN_ARCANE, 3, 0.04, 0.68)

		"status/poisoned", "status/bleeding", "status/cursed":
			var tint := SKIN_POISON if fx_id == "status/poisoned" else (SKIN_BLOOD if fx_id == "status/bleeding" else SKIN_SHADOW)
			var hunch := _pose_with_legs(_legs(0.22, 0.14, 0.16), {
				"torso_rot": Vector3(0.06, 0.14, -0.44),
				"head_rot": Vector3(0.0, -0.10, -0.26),
				"shoulder_l": Vector3(-0.34, -0.28, 0.94),
				"elbow_l": Vector3(0.0, 0.0, 1.05),
				"shoulder_r": Vector3(-0.14, 0.0, -0.18),
				"weapon_rot": Vector3(0.0, 0.0, -0.64),
				"status_tint": tint, "status_strength": 1.05,
			})
			c_track = [[0.0, hunch, "smooth"], [dur * 0.5, _merge_pose(hunch, {"torso_rot": Vector3(-0.08, -0.12, -0.52)}), "smooth"], [dur, hunch, "smooth"]]
			c_shiver = 0.45

		"status/sleep":
			var slump := _pose_with_legs(_legs(0.26, 0.10, 0.10), {
				"torso_rot": Vector3(0.04, 0.0, -0.32),
				"head_rot": Vector3(0.12, 0.0, -0.48),
				"shoulder_r": Vector3(-0.08, 0.0, -0.22),
				"shoulder_l": Vector3(0.08, 0.0, -0.22),
				"weapon_rot": Vector3(0.0, 0.0, -0.82),
				"status_tint": Color(0.56, 0.62, 0.95, 1.0), "status_strength": 0.55,
			})
			c_track = [[0.0, slump, "smooth"], [dur * 0.5, _merge_pose(slump, {"head_rot": Vector3(-0.10, 0.0, -0.56)}), "smooth"], [dur, slump, "smooth"]]

		_:
			# charmed / confused / stunned / slowed: dizzy reel sway
			var sw := sin(t * 3.8)
			var reel := _pose_with_legs(_legs(0.14, 0.12, 0.14), {
				"torso_rot": Vector3(sw * 0.22, sw * 0.28, 0.12 * cos(t * 3.8)),
				"head_rot": Vector3(-sw * 0.24, -sw * 0.20, 0.16),
				"shoulder_r": Vector3(-0.34, 0.0, 0.42 + sw * 0.25),
				"shoulder_l": Vector3(0.38, 0.0, 0.55 - sw * 0.25),
				"status_tint": Color(0.92, 0.56, 0.98, 1.0) if fx_id == "status/charmed" else SKIN_HOLY,
				"status_strength": 0.72,
			})
			c_track = [[0.0, reel, "smooth"], [dur, reel, "smooth"]]

	return {
		"c_track": c_track,
		"e_track": e_track,
		"ghosts": ghosts,
		"c_shiver": c_shiver,
		"e_shiver": e_shiver,
		"dolly": dolly,
		"shake": shake,
	}


# ==============================================================================
# Rig Application API (Drives 17-Joint Articulated Rig + Shaders + Safe Fallback)
# ==============================================================================

static func apply_pose_to_rig(
	wrapper: Node3D,
	knight: Node3D,
	base_pos: Vector3,
	base_yaw: float,
	pose: Dictionary,
	is_enemy: bool
) -> void:
	if not is_instance_valid(wrapper) or not is_instance_valid(knight):
		return

	var rpos := _sanv(pose.get("root_pos", Vector3.ZERO), 20.0)
	var rrot := _sanv(pose.get("root_rot", Vector3.ZERO), 25.0)
	wrapper.position = base_pos + rpos
	wrapper.rotation = Vector3(rrot.x, _sanf(base_yaw, 0.0) + rrot.y, rrot.z)

	var alpha := clampf(_sanf(float(pose.get("alpha", 1.0)), 1.0), 0.0, 1.0)
	knight.visible = alpha > 0.05
	if alpha < 0.99:
		var phase := smoothstep(0.05, 0.92, alpha)
		var s_xz := lerpf(0.28, 1.0, phase)
		var s_y := lerpf(1.22, 1.0, phase)
		knight.scale = Vector3(s_xz, s_y, s_xz)
	else:
		knight.scale = Vector3.ONE

	var st_col := _sanc(pose.get("status_tint", SKIN_WHITE), SKIN_WHITE)
	var st_vec := Vector3(st_col.r, st_col.g, st_col.b)
	var st_str := clampf(_sanf(float(pose.get("status_strength", 0.0)), 0.0), 0.0, 1.25)
	var raw_flash := clampf(_sanf(float(pose.get("hit_flash", 0.0)), 0.0), 0.0, 1.5)
	# Crisp impact pulse curve: vivid at exact hit peak, decays rapidly so follow-through reveals sculpted status armor
	var h_flash := pow(clampf(raw_flash / 1.35, 0.0, 1.0), 1.9) * 0.95
	var c_gust := clampf(_sanf(float(pose.get("cloak_gust", 0.0)), 0.0), 0.0, 2.2)
	var c_whip := clampf(_sanf(float(pose.get("cloak_whip", 0.0)), 0.0), 0.0, 1.8)
	var w_ember := clampf(_sanf(float(pose.get("weapon_ember", 0.0)), 0.0), 0.0, 2.5)
	var e_col := _sanc(pose.get("ember_color", Color(1.0, 0.72, 0.28, 1.0)), Color(1.0, 0.72, 0.28, 1.0))
	var show_shield := bool(pose.get("show_shield", is_enemy))

	if knight.has_meta("rig"):
		var rig: Dictionary = knight.get_meta("rig")
		var skel_raw = rig.get("skeleton", null)
		var skel: Skeleton3D = skel_raw if (is_instance_valid(skel_raw) and skel_raw is Skeleton3D) else null
		var bone_map: Dictionary = rig.get("bone_map", {}) if skel != null else {}

		# Build flat cached joint table + uniform cache once per rig to avoid dict lookups & redundant RS calls
		if not rig.has("_fast_j"):
			var fj: Array = []
			for rig_key in JOINT_POSE_MAP:
				var node = rig.get(rig_key, null)
				if is_instance_valid(node) and node is Node3D:
					var bi := int(bone_map[rig_key]) if (skel != null and bone_map.has(rig_key)) else -1
					fj.append([node, JOINT_POSE_MAP[rig_key], bi, rig_key == "cloak", Vector3(999.0, 999.0, 999.0)])
			rig["_fast_j"] = fj
			rig["_pelvis_bi"] = int(bone_map["pelvis"]) if (skel != null and bone_map.has("pelvis")) else -1
			rig["_pelvis_rest_san"] = _sanv(rig.get("pelvis_rest", Vector3(0.0, 0.95, 0.0)), 5.0)
			rig["_last_u"] = {
				"st_vec": Vector3(-1.0, -1.0, -1.0),
				"st_str": -1.0,
				"h_flash": -1.0,
				"c_gust": -1.0,
				"c_whip": -99.0,
				"w_ember": -1.0,
				"e_col": Color(-1.0, -1.0, -1.0, -1.0),
			}

		var p_rot := _sanv(pose.get("pelvis_rot", Vector3.ZERO), 20.0)
		var t_rot := _sanv(pose.get("torso_rot", Vector3.ZERO), 20.0)
		var pelvis = rig.get("pelvis", null)
		if is_instance_valid(pelvis) and pelvis is Node3D:
			var p_node: Node3D = pelvis
			var new_ppos: Vector3 = (rig["_pelvis_rest_san"] as Vector3) + _sanv(pose.get("pelvis_offset", Vector3.ZERO), 3.0)
			var p_bi: int = int(rig["_pelvis_bi"])
			if p_node.position.distance_squared_to(new_ppos) > 1e-10:
				p_node.position = new_ppos
				if skel != null and p_bi >= 0:
					skel.set_bone_pose_position(p_bi, new_ppos)
			if p_node.rotation.distance_squared_to(p_rot) > 1e-10:
				p_node.rotation = p_rot
				if skel != null and p_bi >= 0:
					skel.set_bone_pose_rotation(p_bi, p_node.quaternion)

		var fj_arr: Array = rig["_fast_j"]
		var parent_lean_z := rrot.z + p_rot.z + t_rot.z
		for item in fj_arr:
			var jnode: Node3D = item[0]
			var pkey: String = item[1]
			var bi: int = int(item[2])
			var new_rot: Vector3
			if bool(item[3]):
				var c_raw: Vector3 = pose["cloak_rot"] if pose.has("cloak_rot") else Vector3.ZERO
				var c_rot := c_raw if (c_raw.is_finite() and absf(c_raw.x) <= 4.0 and absf(c_raw.y) <= 4.0 and absf(c_raw.z) <= 4.0) else _sanv(c_raw, 4.0)
				var world_cape_z := clampf(parent_lean_z * 0.32 + c_rot.z * 0.42, -0.68, 0.18)
				var local_cape_z := clampf(world_cape_z - parent_lean_z, -0.82, 0.88)
				new_rot = Vector3(clampf(c_rot.x, -0.32, 0.32), clampf(c_rot.y, -0.48, 0.48), local_cape_z)
			else:
				var r_raw: Vector3 = pose[pkey] if pose.has(pkey) else Vector3.ZERO
				new_rot = r_raw if (r_raw.is_finite() and absf(r_raw.x) <= 20.0 and absf(r_raw.y) <= 20.0 and absf(r_raw.z) <= 20.0) else _sanv(r_raw, 20.0)
			if (item[4] as Vector3).distance_squared_to(new_rot) > 1e-10:
				item[4] = new_rot
				jnode.rotation = new_rot
				if skel != null and bi >= 0:
					skel.set_bone_pose_rotation(bi, jnode.quaternion)

		var shield = rig.get("shield", null)
		if is_instance_valid(shield) and shield is Node3D and (shield as Node3D).visible != show_shield:
			(shield as Node3D).visible = show_shield

		var lu: Dictionary = rig["_last_u"]
		var armor_mats = rig.get("armor_mats", [])
		if armor_mats is Array:
			var d_st_vec := (lu["st_vec"] as Vector3).distance_squared_to(st_vec) > 1e-8
			var d_st_str := absf(float(lu["st_str"]) - st_str) > 1e-4
			var d_hf := absf(float(lu["h_flash"]) - h_flash) > 1e-4
			if d_st_vec or d_st_str or d_hf:
				lu["st_vec"] = st_vec
				lu["st_str"] = st_str
				lu["h_flash"] = h_flash
				for mat in armor_mats:
					if mat is ShaderMaterial:
						if d_st_vec:
							mat.set_shader_parameter("status_tint", st_vec)
						if d_st_str:
							mat.set_shader_parameter("status_strength", st_str)
						if d_hf:
							mat.set_shader_parameter("hit_flash", h_flash)

		var cmat = rig.get("cloak_mat", null)
		if cmat is ShaderMaterial:
			var c_dirty := bool(rig.get("_cloak_dirty", false))
			var d_cg := c_dirty or absf(float(lu["c_gust"]) - c_gust) > 1e-4
			var d_cw := c_dirty or absf(float(lu["c_whip"]) - c_whip) > 1e-4
			if d_cg or d_cw:
				rig["_cloak_dirty"] = false
				lu["c_gust"] = c_gust
				lu["c_whip"] = c_whip
				if d_cg:
					cmat.set_shader_parameter("wind_gust", c_gust)
				if d_cw:
					cmat.set_shader_parameter("cloak_whip", c_whip)

		var wmat = rig.get("weapon_mat", null)
		if wmat is ShaderMaterial:
			var d_we := absf(float(lu["w_ember"]) - w_ember) > 1e-4
			var prev_ec: Color = lu["e_col"]
			var d_ec := (
				absf(prev_ec.r - e_col.r) > 1e-4
				or absf(prev_ec.g - e_col.g) > 1e-4
				or absf(prev_ec.b - e_col.b) > 1e-4
				or absf(prev_ec.a - e_col.a) > 1e-4
			)
			var d_whf := absf(float(lu.get("w_hf", -1.0)) - h_flash) > 1e-4
			if d_we or d_ec or d_whf:
				lu["w_ember"] = w_ember
				lu["e_col"] = e_col
				lu["w_hf"] = h_flash
				if d_we:
					wmat.set_shader_parameter("ember_glow", w_ember)
				if d_ec:
					wmat.set_shader_parameter("ember_color", e_col)
				if d_whf:
					wmat.set_shader_parameter("hit_flash", h_flash)
		return

	# Safe fallback for legacy 2-pivot rig (pre-integration standalone workspace)
	if knight.has_meta("torso_pivot"):
		var tp = knight.get_meta("torso_pivot")
		if is_instance_valid(tp) and tp is Node3D:
			tp.rotation = _sanv(pose.get("torso_rot", Vector3.ZERO), 20.0)
	if knight.has_meta("weapon_pivot"):
		var wp = knight.get_meta("weapon_pivot")
		if is_instance_valid(wp) and wp is Node3D:
			wp.rotation = _sanv(pose.get("weapon_rot", Vector3.ZERO), 20.0)
	if knight.has_meta("cloak_mat"):
		var cm = knight.get_meta("cloak_mat")
		if cm is ShaderMaterial:
			cm.set_shader_parameter("wind_gust", c_gust)
	if knight.has_meta("weapon_mat"):
		var wm = knight.get_meta("weapon_mat")
		if wm is ShaderMaterial:
			wm.set_shader_parameter("ember_glow", w_ember)
			wm.set_shader_parameter("ember_color", e_col)


# ==============================================================================
# Verification Gate Across All 244 Effects x 5 Combat Phases
# ==============================================================================

static func _check_vec3(v: Variant, limit: float, label: String, errors: Array) -> void:
	if not (v is Vector3):
		errors.append("%s: expected Vector3" % label)
		return
	var vec: Vector3 = v
	if not (is_finite(vec.x) and is_finite(vec.y) and is_finite(vec.z)):
		errors.append("%s: non-finite Vector3 %s" % [label, str(vec)])
		return
	if absf(vec.x) >= limit or absf(vec.y) >= limit or absf(vec.z) >= limit:
		errors.append("%s: out of bounds %s (limit %.1f)" % [label, str(vec), limit])


static func _check_float(v: Variant, label: String, errors: Array) -> void:
	if not (v is float or v is int):
		errors.append("%s: expected float" % label)
		return
	var f := float(v)
	if not is_finite(f):
		errors.append("%s: non-finite float" % label)


static func _check_color(v: Variant, label: String, errors: Array) -> void:
	if not (v is Color):
		errors.append("%s: expected Color" % label)
		return
	var c: Color = v
	if not (is_finite(c.r) and is_finite(c.g) and is_finite(c.b) and is_finite(c.a)):
		errors.append("%s: non-finite Color" % label)


static func _check_actor_pose(pose: Variant, prefix: String, errors: Array) -> void:
	if not (pose is Dictionary):
		errors.append("%s: expected Dictionary" % prefix)
		return
	var p: Dictionary = pose
	for k in VEC3_POSE_KEYS:
		if not p.has(k):
			errors.append("%s.%s: missing" % [prefix, k])
			continue
		var lim := 20.0 if k == "root_pos" else 25.0
		_check_vec3(p[k], lim, "%s.%s" % [prefix, k], errors)
	if p.has("root_pos") and p["root_pos"] is Vector3 and (p["root_pos"] as Vector3).length() >= 20.0:
		errors.append("%s.root_pos: length >= 20.0" % prefix)
	for k in FLOAT_POSE_KEYS:
		if not p.has(k):
			errors.append("%s.%s: missing" % [prefix, k])
			continue
		_check_float(p[k], "%s.%s" % [prefix, k], errors)
	if p.has("alpha") and (float(p["alpha"]) < -0.001 or float(p["alpha"]) > 1.001):
		errors.append("%s.alpha: out of [0,1]" % prefix)
	_check_color(p.get("ember_color", null), "%s.ember_color" % prefix, errors)
	_check_color(p.get("status_tint", null), "%s.status_tint" % prefix, errors)
	if not p.has("show_shield") or not (p["show_shield"] is bool):
		errors.append("%s.show_shield: missing bool" % prefix)


static func verify_all(lib) -> Dictionary:
	var errors: Array = []
	var archetypes_seen: Dictionary = {}
	var ids: Array = lib.ids()

	for fx_id in ids:
		var meta: Dictionary = lib.meta_of(fx_id)
		var dur := maxf(0.1, float(meta.get("duration", 1.0)))
		var raw_hit := float(meta.get("hit_time", -1.0))
		var hit_t := clampf(raw_hit, 0.02, dur * 0.92) if raw_hit > 0.0 else dur * 0.38
		var cat := str(fx_id).get_slice("/", 0)
		var arch_id: String = _archetype_for(str(fx_id), cat)["arch"]
		archetypes_seen[arch_id] = true

		var sample_times := [
			["windup", maxf(0.01, hit_t - 0.11)],
			["pre_hit", maxf(0.01, hit_t - 0.03)],
			["peak", hit_t],
			["follow", minf(dur * 0.92, hit_t + 0.16)],
			["recovery", dur * 0.96],
		]

		for pair in sample_times:
			var phase_name: String = pair[0]
			var ts: float = float(pair[1])
			var ev := evaluate(str(fx_id), meta, ts, ts + 1.25, false)
			var tag := "%s@%s" % [str(fx_id), phase_name]

			_check_actor_pose(ev.get("caster", null), "%s.caster" % tag, errors)
			_check_actor_pose(ev.get("enemy", null), "%s.enemy" % tag, errors)

			var cam = ev.get("camera", null)
			if cam is Dictionary:
				_check_float(cam.get("shake_amp", null), "%s.camera.shake_amp" % tag, errors)
				_check_vec3(cam.get("kick_dir", null), 10.0, "%s.camera.kick_dir" % tag, errors)
				_check_float(cam.get("dolly", null), "%s.camera.dolly" % tag, errors)
				_check_float(cam.get("fov_delta", null), "%s.camera.fov_delta" % tag, errors)
				_check_vec3(cam.get("target_offset", null), 10.0, "%s.camera.target_offset" % tag, errors)
			else:
				errors.append("%s.camera: missing Dictionary" % tag)

			var hs = ev.get("hit_stop", null)
			if hs is Dictionary:
				if not (hs.get("active", null) is bool):
					errors.append("%s.hit_stop.active: missing bool" % tag)
				_check_float(hs.get("time_scale", null), "%s.hit_stop.time_scale" % tag, errors)
				if not (hs.get("hit_id", null) is int):
					errors.append("%s.hit_stop.hit_id: missing int" % tag)
			else:
				errors.append("%s.hit_stop: missing Dictionary" % tag)

			var tr = ev.get("trail", null)
			if tr is Dictionary:
				if not (tr.get("caster_on", null) is bool) or not (tr.get("enemy_on", null) is bool):
					errors.append("%s.trail: missing bool flags" % tag)
				_check_float(tr.get("caster_strength", null), "%s.trail.caster_strength" % tag, errors)
				_check_float(tr.get("enemy_strength", null), "%s.trail.enemy_strength" % tag, errors)
				_check_color(tr.get("color", null), "%s.trail.color" % tag, errors)
				_check_color(tr.get("core_color", null), "%s.trail.core_color" % tag, errors)
			else:
				errors.append("%s.trail: missing Dictionary" % tag)

			var ghs = ev.get("ghosts", null)
			if ghs is Array:
				if ghs.size() > 4:
					errors.append("%s.ghosts: size %d > 4" % [tag, ghs.size()])
				for gi in ghs.size():
					var g = ghs[gi]
					if not (g is Dictionary):
						errors.append("%s.ghosts[%d]: expected Dictionary" % [tag, gi])
						continue
					var who = g.get("who", "")
					if who != "caster" and who != "enemy":
						errors.append("%s.ghosts[%d].who: invalid '%s'" % [tag, gi, str(who)])
					_check_vec3(g.get("pos", null), 20.0, "%s.ghosts[%d].pos" % [tag, gi], errors)
					_check_float(g.get("yaw", null), "%s.ghosts[%d].yaw" % [tag, gi], errors)
					_check_float(g.get("alpha", null), "%s.ghosts[%d].alpha" % [tag, gi], errors)
					_check_color(g.get("color", null), "%s.ghosts[%d].color" % [tag, gi], errors)
					_check_float(g.get("torso_pitch", null), "%s.ghosts[%d].torso_pitch" % [tag, gi], errors)
			else:
				errors.append("%s.ghosts: missing Array" % tag)

			var aname = ev.get("act_name", "")
			if not (aname is String) or str(aname).is_empty():
				errors.append("%s.act_name: missing non-empty String" % tag)

			if errors.size() >= 32:
				break
		if errors.size() >= 32:
			break

	return {
		"ok": errors.is_empty() and ids.size() >= 244,
		"checked": ids.size(),
		"archetypes": archetypes_seen.size(),
		"errors": errors,
	}
