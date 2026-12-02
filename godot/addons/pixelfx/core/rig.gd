extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const ACTOR = preload("res://addons/pixelfx/core/actor.gd")

const DEG := PI / 180.0
const W0 := 24
const H0 := 38
const BW := 300
const BH := 240
const OX := 150
const OY := 180
const M := {
	pelvis = 19.7, spine1 = 2.8, spine2 = 4.6, shoulderUp = 2.5, shoulderOut = 5.9, neckUp = 4.0, headUp = 3.1,
	hipDown = 1.1, hipOut = 2.8, thigh = 8.6, shin = 8.3, upper = 7.6, fore = 7.4, turn = 36.0 * DEG,
}

const STAND := { lean = 0.0, crouch = 0.0, yaw = 0.0, fx = -3.0, fy = -15.0, bx = 5.0, by = -15.0, ffx = -2.0, ffy = -4.0, fbx = 3.0, fby = -4.0 }
static var STEEL := {}

const PART := { pelvis = 1, waist = 2, chest = 3, neck = 4, head = 5, face = 6, upperN = 7, elbowN = 8, foreN = 9, handN = 10, upperF = 11, elbowF = 12, foreF = 13, handF = 14, thighN = 15, kneeN = 16, shinN = 17, footN = 18, thighF = 19, kneeF = 20, shinF = 21, footF = 22, weapon = 23, offWeapon = 24 }

const FRAME_IDS := ["pelvis", "waist", "chest", "head", "neck", "upperN", "foreN", "upperF", "foreF", "thighN", "shinN", "thighF", "shinF", "footN", "footF"]

const STEEL_HEX := {
	hi = "#ffffff", a = "#e8edf6", b = "#a4afc6", d = "#68748f", gold = "#ffd84a", goldD = "#b8862a", grip = "#7a3a2a", gripD = "#4a2018", wood = "#8a5a32", woodD = "#5a3820", dark = "#3a3448", darkD = "#262033", olive = "#58663f", oliveA = "#7d8c58", oliveD = "#3a4529",
}

static var PAL := {}
static var INK := 0
static var SEAM := 0
static var MARK := 0
static var SHELL := []
static var CORE := []
static var LIGHT := []
static var WEAPONS := {}
static var REST_FRAMES = null
static var CACHE := {}

static var Zb := PackedFloat32Array()
static var Tone := PackedFloat32Array()
static var Part := PackedByteArray()
static var Mat := PackedByteArray()
static var Fr := PackedInt32Array()
static var LX := PackedFloat32Array()
static var LY := PackedFloat32Array()
static var Col := PackedInt64Array()
static var touched := []

static var clip_body := false
static var clip_weapon := false
static var cur_frame_index := 0
static var cur_dim := 0
static var only_part := 0

static func _static_init() -> void:
	Zb.resize(BW * BH)
	Tone.resize(BW * BH)
	Part.resize(BW * BH)
	Mat.resize(BW * BH)
	Fr.resize(BW * BH)
	LX.resize(BW * BH)
	LY.resize(BW * BH)
	Col.resize(BW * BH)
	for k in ACTOR.DUMMY_PAL:
		PAL[k] = COLOR.hex(ACTOR.DUMMY_PAL[k])
	INK = PAL.k
	SEAM = PAL.J
	MARK = PAL.m
	SHELL = [PAL.A, PAL.B, PAL.C, PAL.D]
	CORE = [PAL.E, PAL.F, PAL.G, PAL.G]
	LIGHT = unit([-0.55, 0.72, 0.5])
	for k in STEEL_HEX:
		STEEL[k] = COLOR.hex(STEEL_HEX[k])
	WEAPONS = {
		sword = { two = -4.4, draw = _draw_sword },
		greatsword = { two = -4.8, draw = _draw_greatsword },
		dagger = { draw = _draw_dagger },
		spear = { two = -12.0, draw = _draw_spear },
		hammer = { two = -7.0, draw = _draw_hammer },
		scythe = { two = -11.0, draw = _draw_scythe },
		claw = { draw = _draw_claw },
		bow = { across = true, draw = _draw_bow },
		pistol = { across = true, draw = _draw_pistol },
		launcher = { two = -9.0, draw = _draw_launcher },
		handle = { draw = _draw_handle },
	}
	REST_FRAMES = solve({}).B

static func add(a: Array, b: Array) -> Array:
	return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]

static func sub(a: Array, b: Array) -> Array:
	return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]

static func mul(a: Array, s: float) -> Array:
	return [a[0] * s, a[1] * s, a[2] * s]

static func dot(a: Array, b: Array) -> float:
	return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

static func cross(a: Array, b: Array) -> Array:
	return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]

static func _vlen(a: Array) -> float:
	var ax: float = abs(a[0])
	var ay: float = abs(a[1])
	var az: float = abs(a[2])
	if ax == INF or ay == INF or az == INF:
		return INF
	if is_nan(ax) or is_nan(ay) or is_nan(az):
		return NAN
	var m: float = maxf(maxf(ax, ay), az)
	if m == 0.0:
		return 0.0
	var pa: float = (ax / m) * (ax / m)
	var pb: float = (ay / m) * (ay / m)
	var compensation: float = (pa + pb) - pa - pb
	var pc: float = (az / m) * (az / m) - compensation
	return sqrt(pa + pb + pc) * m

static func unit(a: Array) -> Array:
	var l := _vlen(a)
	return mul(a, 1.0 / (l if l != 0.0 and not is_nan(l) else 1e-6))

static func rot_y(t: float) -> Array:
	var c := MATH.cos(t)
	var s := MATH.sin(t)
	return [c, 0.0, s, 0.0, 1.0, 0.0, -s, 0.0, c]

static func rot_z(t: float) -> Array:
	var c := MATH.cos(t)
	var s := MATH.sin(t)
	return [c, -s, 0.0, s, c, 0.0, 0.0, 0.0, 1.0]

static func mm(A: Array, B: Array) -> Array:
	var o := []
	o.resize(9)
	for r in 3:
		for c in 3:
			o[r * 3 + c] = A[r * 3] * B[c] + A[r * 3 + 1] * B[3 + c] + A[r * 3 + 2] * B[6 + c]
	return o

static func mv(m: Array, v: Array) -> Array:
	return [m[0] * v[0] + m[1] * v[1] + m[2] * v[2], m[3] * v[0] + m[4] * v[1] + m[5] * v[2], m[6] * v[0] + m[7] * v[1] + m[8] * v[2]]

static func tv(m: Array, v: Array) -> Array:
	return [m[0] * v[0] + m[3] * v[1] + m[6] * v[2], m[1] * v[0] + m[4] * v[1] + m[7] * v[2], m[2] * v[0] + m[5] * v[1] + m[8] * v[2]]

static func clamp01(v: float) -> float:
	return maxf(0.0, minf(1.0, v))

static func _truthy(v) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int:
		return v != 0
	if v is float:
		return v != 0.0 and not is_nan(v)
	if v is String or v is StringName:
		return str(v) != ""
	return true

static func _num(d: Dictionary, k: String, def: float) -> float:
	var v = d.get(k)
	if v == null:
		return def
	if v is bool:
		return 1.0 if v else 0.0
	return float(v)

static func ik(a: Array, target: Array, L1: float, L2: float, pole: Array) -> Dictionary:
	var to := sub(target, a)
	var d := _vlen(to)
	var reach: float = L1 + L2 - 0.02
	if d > reach:
		to = mul(to, reach / d)
		d = reach
	var u := unit(to)
	var along_len: float = (L1 * L1 - L2 * L2 + d * d) / (2.0 * d)
	var h: float = sqrt(maxf(0.0, L1 * L1 - along_len * along_len))
	var v := sub(pole, mul(u, dot(pole, u)))
	v = unit(cross(u, [0.0, 0.0, 1.0])) if _vlen(v) < 1e-4 else unit(v)
	return { joint = add(a, add(mul(u, along_len), mul(v, h))), end = add(a, to), u = u, v = v }

static func frame(t: Array, R: Array) -> Dictionary:
	return { t = t, R = R }

static func bone_frame(a: Array, b: Array, pole: Array) -> Dictionary:
	var x := unit(sub(b, a))
	var y := sub(pole, mul(x, dot(pole, x)))
	y = unit(cross(x, [0.0, 0.0, 1.0])) if _vlen(y) < 1e-4 else unit(y)
	var z := cross(x, y)
	return frame(a, [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]])

static func weapon_of(name) -> Variant:
	return WEAPONS.get(name)

static func _hip_at(pelvis: Array, Rp: Array, s: float) -> Array:
	return add(pelvis, mv(Rp, [0.0, -M.hipDown, s * M.hipOut]))

static func _pick(chest: Array, Rc: Array, s: float, target: Array) -> Array:
	var base := add(chest, mv(Rc, [0.0, M.shoulderUp, s * M.shoulderOut]))
	var to := sub(target, base)
	var d := _vlen(to)
	return add(base, mul(unit(to), minf(1.8, maxf(0.0, d - 11.0) * 0.35)))

static func _pole(s: float, T: Array, shoulder: Array, hold) -> Array:
	var up: float = clamp01((T[1] - shoulder[1] + 2.0) / 10.0)
	var base: Array = [-0.55 + up * 1.1, -1.0 + up * 0.9, s * (0.45 + up * 0.5)]
	if not _truthy(hold):
		return base
	var u := unit(sub(T, shoulder))
	var best: Array = base
	var score := INF
	for i in 16:
		var a: float = (float(i) / 16.0) * PI * 2.0
		var x := unit(cross(u, [0.3, 1.0, 0.2]))
		var y := cross(u, x)
		var v := add(mul(x, MATH.cos(a)), mul(y, MATH.sin(a)))
		var A := ik(shoulder, T, M.upper, M.fore, v)
		var f := unit(sub(A.end, A.joint))
		var cost: float = abs(dot(f, hold)) * 0.7 + (1.0 - dot(unit(base), v)) * 0.55
		if cost < score:
			score = cost
			best = v
	return best

static func _knee_pole(Rp: Array, s: float) -> Array:
	return mv(Rp, [1.0, 0.0, s * 0.35])

static func _foot_dir(hip_turn: float, s: float) -> Array:
	var t: float = hip_turn * 0.6 + s * 8.0 * DEG
	return [MATH.cos(t), 0.0, MATH.sin(t)]

static func solve(pose: Dictionary) -> Dictionary:
	var q := STAND.duplicate()
	for k in pose:
		q[k] = pose[k]
	var lean: float = q.lean
	var W = null
	if _truthy(q.get("weapon")):
		W = WEAPONS.get(q.get("weapon"))
	var OW = null
	if _truthy(q.get("offWeapon")):
		OW = WEAPONS.get(q.get("offWeapon"))
	var sa: float = _num(q, "sa", 0.0)
	var wl: float = _num(q, "wl", 1.0)
	var axis_z: float = sqrt(maxf(0.0, 1.0 - wl * wl)) * _num(q, "wz", 1.0)
	var axis: Array = [MATH.cos(sa) * wl, -MATH.sin(sa) * wl, axis_z]
	var side: Array = [-MATH.sin(sa), -MATH.cos(sa), 0.0]
	var two: bool = _truthy(q.get("two")) and W != null
	var near_z: float = _num(q, "fz", 3.0 if two else 4.5)
	var fx: float = q.fx
	var bx: float = q.bx
	var fwd: float = (fx - STAND.fx) / 24.0
	var far_fwd: float = 0.0 if two else (bx - STAND.bx) / 22.0
	var turn: float = M.turn + (-44.0 * DEG * minf(1.0, fwd) if fwd >= 0.0 else 28.0 * DEG * minf(1.0, -fwd * 1.8))
	turn += (34.0 * DEG * minf(1.0, far_fwd) if far_fwd > 0.0 else 0.0) + _num(q, "twist", 0.0) * 4.0 * DEG
	if q.get("turn") != null:
		turn = float(q.get("turn"))
	var hip_turn: float = M.turn + (turn - M.turn) * 0.45
	var tilt: float = MATH.atan2(lean, 13.0)
	var Rp := mm(rot_z(-tilt * 0.25), rot_y(-hip_turn))
	var Rc := mm(rot_z(-tilt), rot_y(-turn))
	var ankle_n: Array = [q.ffx, -q.ffy - 1.8, _num(q, "fzz", 2.4)]
	var ankle_f: Array = [q.fbx, -q.fby - 1.8, _num(q, "bzz", -2.4)]
	var pelvis: Array = [lean * 0.2, M.pelvis - q.crouch, 0.0]
	var max_leg: float = (M.thigh + M.shin) * 0.995
	for entry in [[1.0, ankle_n], [-1.0, ankle_f]]:
		var s: float = entry[0]
		var ank: Array = entry[1]
		var h := _hip_at(pelvis, Rp, s)
		var dx: float = h[0] - ank[0]
		var dz: float = h[2] - ank[2]
		var flat: float = dx * dx + dz * dz
		if flat < max_leg * max_leg:
			var top: float = ank[1] + sqrt(max_leg * max_leg - flat)
			if h[1] > top:
				pelvis = [pelvis[0], pelvis[1] - (h[1] - top), pelvis[2]]
	var waist := add(pelvis, [MATH.sin(tilt * 0.45) * M.spine1, MATH.cos(tilt * 0.45) * M.spine1, 0.0])
	var chest := add(waist, [MATH.sin(tilt) * M.spine2, MATH.cos(tilt) * M.spine2, 0.0])
	var neck := add(chest, mv(Rc, [0.0, M.neckUp, 0.0]))
	var head_turn: float = M.turn * 0.9 + (turn - M.turn) * 0.35
	var nod: float = tilt * 0.35 + _num(q, "hy", 0.0) * 7.0 * DEG
	var roll: float = _num(q, "hx", 0.0) * 7.0 * DEG
	var Rh := mm(rot_z(-nod - roll), rot_y(-head_turn))
	var head := add(neck, mv(Rh, [0.15, M.headUp, 0.0]))
	var near_t: Array = [q.fx, -q.fy, near_z]
	var far_t: Array
	if two:
		var wt: float = W.get("two", 0.0)
		far_t = [q.fx + axis[0] * wt, -q.fy + axis[1] * wt, near_z + axis[2] * wt]
	else:
		far_t = [q.bx, -q.by, _num(q, "bz", 5.5 if _truthy(q.get("armsFront")) else -4.5)]
	var s_n := _pick(chest, Rc, 1.0, near_t)
	var s_f := _pick(chest, Rc, -1.0, far_t)
	var hold_n = null
	if W != null:
		hold_n = side if _truthy(W.get("across")) else axis
	var hold_f = null
	if two:
		hold_f = side if _truthy(W.get("across")) else axis
	elif OW != null:
		var sb: float = _num(q, "sb", PI)
		hold_f = [MATH.cos(sb), -MATH.sin(sb), 0.0]
	var arm_n := ik(s_n, near_t, M.upper, M.fore, _pole(1.0, near_t, s_n, hold_n))
	var arm_f := ik(s_f, far_t, M.upper, M.fore, _pole(-1.0, far_t, s_f, hold_f))
	var hip_n := _hip_at(pelvis, Rp, 1.0)
	var hip_f := _hip_at(pelvis, Rp, -1.0)
	var leg_n := ik(hip_n, ankle_n, M.thigh, M.shin, _knee_pole(Rp, 1.0))
	var leg_f := ik(hip_f, ankle_f, M.thigh, M.shin, _knee_pole(Rp, -1.0))
	var B := {
		pelvis = frame(pelvis, Rp),
		waist = frame(waist, mm(rot_z(-tilt * 0.6), rot_y(-(turn + hip_turn) / 2.0))),
		chest = frame(chest, Rc),
		head = frame(head, Rh),
		neck = frame(neck, Rh),
		upperN = bone_frame(s_n, arm_n.joint, arm_n.v),
		foreN = bone_frame(arm_n.joint, arm_n.end, arm_n.v),
		upperF = bone_frame(s_f, arm_f.joint, arm_f.v),
		foreF = bone_frame(arm_f.joint, arm_f.end, arm_f.v),
		thighN = bone_frame(hip_n, leg_n.joint, leg_n.v),
		shinN = bone_frame(leg_n.joint, leg_n.end, leg_n.v),
		thighF = bone_frame(hip_f, leg_f.joint, leg_f.v),
		shinF = bone_frame(leg_f.joint, leg_f.end, leg_f.v),
	}
	var fd_n := _foot_dir(hip_turn, 1.0)
	B.footN = frame(leg_n.end, mm(rot_y(-MATH.atan2(fd_n[2], fd_n[0])), rot_z(-55.0 * DEG if _truthy(q.get("toeF")) else 0.0)))
	var fd_f := _foot_dir(hip_turn, -1.0)
	B.footF = frame(leg_f.end, mm(rot_y(-MATH.atan2(fd_f[2], fd_f[0])), rot_z(-55.0 * DEG if _truthy(q.get("toeB")) else 0.0)))
	return { B = B, W = W, OW = OW, q = q, axis = axis, side = side, armN = arm_n, armF = arm_f, legN = leg_n, legF = leg_f, sN = s_n, sF = s_f, hipN = hip_n, hipF = hip_f, turn = turn }

static func plot(i: int, z: float, tone: float, part: int, mat: int, wx: int, wy: int, color: int) -> void:
	if only_part != 0 and part != only_part:
		return
	if i < 0 or i >= BW * BH:
		return
	if Part[i] == 0:
		touched.append(i)
	elif z <= Zb[i]:
		return
	Zb[i] = z
	Tone[i] = tone
	Part[i] = part
	Mat[i] = mat
	Fr[i] = cur_frame_index
	LX[i] = wx
	LY[i] = wy
	Col[i] = color

static func sphere(c: Array, r: float, part: int, mat: int) -> void:
	var x0 := floor(c[0] - r)
	var x1 := ceil(c[0] + r)
	var y0 := floor(c[1] - r)
	var y1 := ceil(c[1] + r)
	var wy := y0
	while wy <= y1:
		var wx := x0
		while wx <= x1:
			var dx: float = wx - c[0]
			var dy: float = wy - c[1]
			var d2: float = dx * dx + dy * dy
			if not (d2 > r * r or (clip_body and wy < 1.5)):
				var dz: float = sqrt(r * r - d2)
				var n: Array = [dx / r, dy / r, dz / r]
				var i: int = int((OY - wy) * BW + (OX + wx))
				plot(i, c[2] + dz, dot(n, LIGHT), part, mat, int(wx), int(wy), 0)
			wx += 1.0
		wy += 1.0

static func sweep(a: Array, b: Array, ra: float, rb: float, part: int, mat: int, bulge := 0.0) -> void:
	var n: int = maxi(2, int(ceil(_vlen(sub(b, a)) / 0.4)))
	for k in n + 1:
		var u: float = float(k) / float(n)
		sphere(add(a, mul(sub(b, a), u)), ra + (rb - ra) * u + bulge * MATH.sin(u * PI), part, mat)

static func ellipsoid(c: Array, R: Array, r: Array, part: int, mat: int) -> void:
	var big: float = maxf(r[0], maxf(r[1], r[2]))
	var x0 := floor(c[0] - big)
	var x1 := ceil(c[0] + big)
	var y0 := floor(c[1] - big)
	var y1 := ceil(c[1] + big)
	var D: Array = [1.0 / (r[0] * r[0]), 1.0 / (r[1] * r[1]), 1.0 / (r[2] * r[2])]
	var A := []
	A.resize(9)
	for i in 3:
		for j in 3:
			A[i * 3 + j] = R[i * 3] * D[0] * R[j * 3] + R[i * 3 + 1] * D[1] * R[j * 3 + 1] + R[i * 3 + 2] * D[2] * R[j * 3 + 2]
	var wy := y0
	while wy <= y1:
		var wx := x0
		while wx <= x1:
			if not (clip_body and wy < 1.5):
				var dx: float = wx - c[0]
				var dy: float = wy - c[1]
				var qa: float = A[8]
				var qb: float = 2.0 * (A[2] * dx + A[5] * dy)
				var qc: float = A[0] * dx * dx + 2.0 * A[1] * dx * dy + A[4] * dy * dy - 1.0
				var disc: float = qb * qb - 4.0 * qa * qc
				if not (disc < 0.0):
					var dz: float = (-qb + sqrt(disc)) / (2.0 * qa)
					var n := unit([A[0] * dx + A[1] * dy + A[2] * dz, A[3] * dx + A[4] * dy + A[5] * dz, A[6] * dx + A[7] * dy + A[8] * dz])
					plot(int((OY - wy) * BW + (OX + wx)), c[2] + dz, dot(n, LIGHT), part, mat, int(wx), int(wy), 0)
			wx += 1.0
		wy += 1.0

static func use_frame(name: String) -> void:
	cur_frame_index = FRAME_IDS.find(name)

static func draw_body(S: Dictionary) -> void:
	var B: Dictionary = S.B
	use_frame("pelvis")
	ellipsoid(add(B.pelvis.t, mv(B.pelvis.R, [0.0, -0.2, 0.0])), B.pelvis.R, [2.9, 2.6, 4.2], PART.pelvis, 0)
	use_frame("waist")
	sweep(B.pelvis.t, B.chest.t, 3.0, 3.3, PART.waist, 1)
	use_frame("chest")
	ellipsoid(add(B.chest.t, mv(B.chest.R, [0.2, 0.9, 0.0])), B.chest.R, [3.4, 4.2, 5.5], PART.chest, 0)
	use_frame("neck")
	sweep(B.neck.t, add(B.neck.t, mv(B.head.R, [0.0, 1.6, 0.0])), 1.25, 1.15, PART.neck, 1)
	use_frame("head")
	ellipsoid(B.head.t, B.head.R, [3.0, 3.3, 2.8], PART.head, 0)
	ellipsoid(add(B.head.t, mv(B.head.R, [0.85, -0.45, 0.0])), B.head.R, [2.4, 2.7, 2.35], PART.face, 0)
	_arm(false, S.armN, S.sN, PART.upperN, PART.elbowN, PART.foreN, PART.handN, "upperN", "foreN")
	_arm(true, S.armF, S.sF, PART.upperF, PART.elbowF, PART.foreF, PART.handF, "upperF", "foreF")
	_leg(B, S.legN, S.hipN, PART.thighN, PART.kneeN, PART.shinN, PART.footN, "thighN", "shinN", "footN")
	_leg(B, S.legF, S.hipF, PART.thighF, PART.kneeF, PART.shinF, PART.footF, "thighF", "shinF", "footF")

static func _arm(far: bool, A: Dictionary, sh: Array, up: int, el: int, fo: int, ha: int, name_u: String, name_f: String) -> void:
	cur_dim = 1 if far else 0
	use_frame(name_u)
	sphere(sh, 2.5, up, 0)
	sweep(sh, A.joint, 2.1, 1.6, up, 0)
	sphere(A.joint, 1.45, el, 1)
	use_frame(name_f)
	sweep(A.joint, A.end, 1.6, 1.2, fo, 0, 0.15)
	sphere(A.end, 1.9, ha, 0)
	cur_dim = 0

static func _leg(B: Dictionary, L: Dictionary, hip: Array, th: int, kn: int, sh: int, fo: int, name_t: String, name_s: String, name_ft: String) -> void:
	use_frame(name_t)
	sweep(hip, L.joint, 3.2, 2.2, th, 0)
	sphere(L.joint, 1.9, kn, 1)
	use_frame(name_s)
	sweep(L.joint, L.end, 2.15, 1.4, sh, 0, 0.4)
	use_frame(name_ft)
	var R: Array = B[name_ft].R
	var a: Array = B[name_ft].t
	sweep(add(a, mv(R, [-1.5, -0.6, 0.0])), add(a, mv(R, [4.6, -1.1, 0.0])), 1.7, 1.25, fo, 0)

static func along(H: Array, axis: Array, side: Array, part: int) -> Dictionary:
	var n := cross(axis, side)
	var put := func(i: float, k: float, c: int, lift := 0.0) -> void:
		var x: float = H[0] + axis[0] * i + side[0] * k + n[0] * lift
		var y: float = H[1] + axis[1] * i + side[1] * k + n[1] * lift
		var z: float = H[2] + axis[2] * i + side[2] * k + n[2] * lift
		var wx := int(MATH.jround(x))
		var wy := int(MATH.jround(y))
		if clip_weapon and wy < 0:
			return
		var idx: int = (OY - wy) * BW + (OX + wx)
		if idx < 0 or idx >= BW * BH:
			return
		cur_frame_index = -1
		plot(idx, z + 0.05, 2.0, part, 2, wx, wy, c)
	var at := func(i: float, k: float) -> Array:
		return [H[0] + axis[0] * i + side[0] * k, H[1] + axis[1] * i + side[1] * k, H[2] + axis[2] * i + side[2] * k]
	return { put = put, at = at }

static func blade(T: Dictionary, from: float, length: float, w: float) -> void:
	var i := from
	while i <= from + length + 0.01:
		var r := i - from
		var wd: float = maxf(0.0, ((length - r) / 5.0) * w) if r > length - 5.0 else w
		var k := -wd
		while k <= wd + 0.01:
			T.put.call(i, k, STEEL.hi if k < -w * 0.4 else (STEEL.d if k > w * 0.4 else STEEL.a))
			k += 0.4
		i += 0.4

static func haft(T: Dictionary, from: float, to: float, a: int, d: int, r := 0.8) -> void:
	var i := from
	while i <= to:
		var k := -float(r)
		while k <= float(r) + 0.01:
			T.put.call(i, k, d if k > 0.1 else a)
			k += 0.4
		i += 0.4

static func _draw_sword(T: Dictionary, q: Dictionary, _off: Array) -> void:
	var end: float = -6.5 if _truthy(q.get("two")) else -2.6
	haft(T, end, 2.2, STEEL.grip, STEEL.gripD)
	var k := -1.4
	while k <= 1.4:
		T.put.call(end - 0.4, k, STEEL.gold)
		k += 0.4
	k = -4.6
	while k <= 4.6:
		T.put.call(2.6, k, STEEL.goldD if abs(k) > 3.8 else STEEL.gold)
		T.put.call(3.0, k, STEEL.goldD)
		k += 0.4
	blade(T, 3.2, 25.0, 2.2)

static func _draw_greatsword(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	haft(T, -7.2, 2.2, STEEL.grip, STEEL.gripD)
	var k := -1.8
	while k <= 1.8:
		T.put.call(-7.6, k, STEEL.gold)
		k += 0.4
	k = -6.6
	while k <= 6.6:
		T.put.call(2.6, k, STEEL.goldD if abs(k) > 5.6 else STEEL.gold)
		T.put.call(3.0, k, STEEL.goldD)
		k += 0.4
	blade(T, 3.2, 31.0, 3.0)
	var i := 4.0
	while i <= 28.0:
		T.put.call(i, 0.0, STEEL.b)
		i += 0.4

static func _draw_dagger(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	haft(T, -2.4, 1.8, STEEL.grip, STEEL.gripD)
	var k := -2.6
	while k <= 2.6:
		T.put.call(2.2, k, STEEL.goldD)
		k += 0.4
	blade(T, 2.6, 10.0, 1.3)

static func _draw_spear(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	haft(T, -18.0, 36.0, STEEL.wood, STEEL.woodD, 0.5)
	blade(T, 36.0, 11.0, 2.0)
	var k := -2.4
	while k <= 2.4:
		T.put.call(36.0, k, STEEL.goldD)
		k += 0.4

static func _draw_hammer(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	for lift in [-0.8, 0.0, 0.8]:
		var i := -10.0
		while i <= 18.0:
			var k := -0.8
			while k <= 0.81:
				T.put.call(i, k, STEEL.woodD if k > 0.1 else STEEL.wood, lift)
				k += 0.4
			i += 0.4
	var i2 := 18.0
	while i2 <= 28.0:
		var k2 := -9.0
		while k2 <= 9.0:
			var face: int
			if abs(k2) > 7.4:
				face = STEEL.a if k2 < 0.0 else STEEL.d
			elif i2 < 20.0:
				face = STEEL.hi
			elif i2 > 26.4:
				face = STEEL.d
			elif abs(k2) < 2.0:
				face = STEEL.gold
			else:
				face = STEEL.b
			T.put.call(i2, k2, face, 4.5)
			T.put.call(i2, k2, face, -4.5)
			if i2 < 18.4 or i2 > 27.6 or abs(k2) > 8.6:
				var l := -4.0
				while l <= 4.0:
					T.put.call(i2, k2, STEEL.a if k2 < 0.0 else (STEEL.d if i2 > 27.6 else STEEL.b), l)
					l += 0.4
			k2 += 0.4
		i2 += 0.4

static func _draw_scythe(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	haft(T, -16.0, 31.0, STEEL.dark, STEEL.darkD, 0.5)
	var j := 0.0
	while j <= 28.0:
		var u: float = j / 28.0
		var w: float = 3.2 * (1.0 - u) + 0.3
		var base: float = 31.5 - u * u * 12.0
		var k := -w
		while k <= w:
			T.put.call(base + k, j + 0.8, STEEL.hi if k > w * 0.3 else (STEEL.d if k < -w * 0.4 else STEEL.b))
			k += 0.4
		j += 0.4

static func _draw_claw(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	for q0 in [-2.4, 0.0, 2.4]:
		var i := 2.0
		while i <= 9.5:
			var u: float = (i - 2.0) / 7.5
			var k: float = q0 + u * u * 1.8
			T.put.call(i, k, STEEL.hi if u > 0.55 else STEEL.a)
			if u < 0.6:
				T.put.call(i, k + 0.8, STEEL.d)
			i += 0.4

static func _draw_bow(T: Dictionary, q: Dictionary, off: Array) -> void:
	var u := -1.0
	while u <= 1.001:
		var k: float = u * 17.0
		var i: float = 6.0 * (1.0 - u * u) - 1.0
		T.put.call(i, k, STEEL.goldD if abs(u) > 0.85 else STEEL.wood)
		T.put.call(i + 0.8, k, STEEL.woodD)
		u += 0.025
	var tip_a: Array = T.at.call(-1.0, -17.0)
	var tip_b: Array = T.at.call(-1.0, 17.0)
	var mid: Array = off if _truthy(q.get("pull")) else T.at.call(-1.0, 0.0)
	_bow_line(tip_a, mid, null)
	_bow_line(tip_b, mid, null)
	if _truthy(q.get("nocked")):
		var nock: Array = mid
		var tip: Array = T.at.call(13.0, 0.0)
		_bow_line(nock, tip, STEEL.wood)
		var i2 := 9.0
		while i2 <= 13.0:
			var k2: float = -(13.0 - i2) * 0.45
			while k2 <= (13.0 - i2) * 0.45:
				T.put.call(i2, k2, STEEL.hi)
				k2 += 0.4
			i2 += 0.4

static func _bow_line(A: Array, B: Array, c) -> void:
	var n: int = maxi(2, int(ceil(_vlen(sub(B, A)) / 0.4)))
	var Z: int = STEEL.a
	for k in n + 1:
		var P := add(A, mul(sub(B, A), float(k) / float(n)))
		var wx := int(MATH.jround(P[0]))
		var wy := int(MATH.jround(P[1]))
		var idx: int = (OY - wy) * BW + (OX + wx)
		cur_frame_index = -1
		plot(idx, P[2] + 0.05, 2.0, PART.weapon, 2, wx, wy, Z if c == null else c)

static func _draw_pistol(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	var i := -1.0
	while i <= 9.5:
		var k := -4.2
		while k <= -2.4:
			T.put.call(i, k, STEEL.a if k < -3.6 else (STEEL.d if k > -2.9 else STEEL.b))
			k += 0.4
		i += 0.4
	i = -1.2
	while i <= 1.2:
		var k2 := -2.4
		while k2 <= 2.4:
			T.put.call(i, k2, STEEL.gripD)
			k2 += 0.4
		i += 0.4
	T.put.call(9.0, -4.6, STEEL.hi)

static func _draw_launcher(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	var i := -14.0
	while i <= 22.0:
		var k := -6.0
		while k <= -1.0:
			T.put.call(i, k, STEEL.oliveA if k < -4.8 else (STEEL.oliveD if k > -2.2 else (STEEL.gold if abs(i - 3.0) < 1.4 else STEEL.olive)))
			k += 0.4
		i += 0.4
	var k2 := -6.8
	while k2 <= -0.2:
		T.put.call(22.4, k2, STEEL.b)
		T.put.call(-14.4, k2, STEEL.d)
		k2 += 0.4

static func _draw_handle(T: Dictionary, _q: Dictionary, _off: Array) -> void:
	haft(T, -2.6, 6.0, STEEL.grip, STEEL.gripD)
	var k := -1.6
	while k <= 1.6:
		T.put.call(-3.0, k, STEEL.gold)
		T.put.call(6.4, k, STEEL.gold)
		k += 0.4

static func _dim(part: int) -> int:
	if part >= PART.upperF and part <= PART.handF:
		return 1
	if part >= PART.thighF and part <= PART.footF:
		return 1
	return 0

static func _tone_of(v: float, part: int) -> int:
	var t: int = 0 if v > 0.8 else (1 if v > 0.42 else (2 if v > 0.08 else 3))
	return mini(3, t + _dim(part))

static func _src_for(i: int, B: Dictionary, rest_frames) -> int:
	var f: int = Fr[i]
	if f < 0 or rest_frames == null:
		return -1
	var name: String = FRAME_IDS[f]
	var A: Dictionary = B[name]
	var R0: Dictionary = rest_frames[name]
	var wx: int = (i % BW) - OX
	var wy: int = OY - int(i / BW)
	var P := [float(wx), float(wy), Zb[i]]
	var lp := tv(A.R, sub(P, A.t))
	var rp := add(R0.t, mv(R0.R, lp))
	var c: int = int(MATH.jround(rp[0])) + 12
	var r: int = 38 - int(MATH.jround(rp[1]))
	if c < 0 or r < 0 or c >= W0 or r >= H0:
		return -1
	return r * W0 + c

static func finish(S: Dictionary, rest_frames) -> Dictionary:
	var tones := {}
	for i in touched:
		tones[i] = _tone_of(Tone[i], Part[i])
	for i in touched:
		if Mat[i] == 2:
			continue
		var t: int = tones[i]
		var votes := [0, 0, 0, 0]
		var same := false
		for d in [-1, 1, -BW, BW]:
			var j: int = i + d
			if j < 0 or j >= BW * BH:
				continue
			if Part[j] != Part[i] or not tones.has(j):
				continue
			var u: int = tones[j]
			votes[u] += 1
			if u == t:
				same = true
		if not same and (votes[0] > 0 or votes[1] > 0 or votes[2] > 0 or votes[3] > 0):
			var mx := 0
			for x in 4:
				if votes[x] > votes[mx]:
					mx = x
			tones[i] = mx
	for i in touched:
		if Mat[i] == 2:
			continue
		Col[i] = (CORE if Mat[i] == 1 else SHELL)[tones[i]]
	var marks := {}
	for i in touched:
		for d in [1, BW]:
			var j: int = i + d
			if j < 0 or j >= BW * BH:
				continue
			if Part[j] == 0 or Part[j] == Part[i]:
				continue
			var far: int = i if Zb[i] < Zb[j] else j
			var dz: float = abs(Zb[i] - Zb[j])
			var steel: bool = Mat[i] == 2 or Mat[j] == 2
			if Mat[far] == 2 and dz < 1.0:
				continue
			if steel or dz > 2.2:
				marks[far] = INK
			elif not marks.has(far):
				marks[far] = SEAM
	for i in marks:
		Col[i] = marks[i]
	var B: Dictionary = S.B
	var chest_at := add(B.chest.t, mv(B.chest.R, [3.0, 1.6, -1.8]))
	if mv(B.chest.R, [1.0, 0.0, 0.0])[2] > 0.15:
		var i: int = (OY - int(MATH.jround(chest_at[1]))) * BW + (OX + int(MATH.jround(chest_at[0])))
		if i >= 0 and i < BW * BH and Part[i] == PART.chest:
			Col[i] = MARK
	var list: Array = touched.duplicate()
	var ring := {}
	for i in list:
		for d in [-1, 1, -BW, BW]:
			var j: int = i + d
			if j >= 0 and j < BW * BH and Part[j] == 0 and not ring.has(j):
				ring[j] = i
	var n: int = list.size() + ring.size()
	var xs := PackedInt32Array()
	var ys := PackedInt32Array()
	var colors := PackedInt64Array()
	var srcs := PackedInt32Array()
	var inks := PackedByteArray()
	xs.resize(n)
	ys.resize(n)
	colors.resize(n)
	srcs.resize(n)
	inks.resize(n)
	var k := 0
	var x0 := 1e9
	var y0 := 1e9
	var x1 := -1e9
	var y1 := -1e9
	for i in list:
		var x: int = (i % BW) - OX
		var y: int = int(i / BW) - OY
		var c: int = Col[i]
		xs[k] = x
		ys[k] = y
		colors[k] = c
		srcs[k] = _src_for(i, B, rest_frames)
		inks[k] = 1 if c == BITS.i32(INK) else 0
		if x < x0:
			x0 = x
		if x > x1:
			x1 = x
		if y < y0:
			y0 = y
		if y > y1:
			y1 = y
		k += 1
	for j in ring:
		var i: int = ring[j]
		var x: int = (j % BW) - OX
		var y: int = int(j / BW) - OY
		xs[k] = x
		ys[k] = y
		colors[k] = INK
		srcs[k] = _src_for(i, B, rest_frames)
		inks[k] = 1
		if x < x0:
			x0 = x
		if x > x1:
			x1 = x
		if y < y0:
			y0 = y
		if y > y1:
			y1 = y
		k += 1
	var zs := 0.0
	for i in list:
		zs += Zb[i]
	var z := 0.0 if list.is_empty() else zs / list.size()
	for i in list:
		Part[i] = 0
	touched.clear()
	return { n = n, xs = xs, ys = ys, color = colors, src = srcs, ink = inks, x0 = x0, y0 = y0, x1 = x1, y1 = y1, z = z }

static func turn_all(S: Dictionary, a: float) -> void:
	var R := rot_y(-a)
	for f in S.B.values():
		f.t = mv(R, f.t)
		f.R = mm(R, f.R)
	for A in [S.armN, S.armF, S.legN, S.legF]:
		A.joint = mv(R, A.joint)
		A.end = mv(R, A.end)
	S.sN = mv(R, S.sN)
	S.sF = mv(R, S.sF)
	S.hipN = mv(R, S.hipN)
	S.hipF = mv(R, S.hipF)
	S.axis = mv(R, S.axis)
	S.side = mv(R, S.side)

static func render(pose: Dictionary) -> Dictionary:
	var S := solve(pose)
	var q: Dictionary = S.q
	var whole: float = _num(q, "yaw", 0.0) + (PI if q.get("face") == -1 else 0.0)
	if _truthy(whole):
		turn_all(S, whole)
	var air: bool = _num(q, "y", 0.0) < -0.5
	clip_body = not air
	clip_weapon = not air
	draw_body(S)
	clip_body = false
	if S.W != null:
		S.W.draw.call(along(S.armN.end, S.axis, S.side, PART.weapon), q, S.armF.end)
	if S.OW != null:
		var sb: float = _num(q, "sb", PI)
		var ax: Array = [MATH.cos(sb), -MATH.sin(sb), 0.0]
		var sd: Array = [-MATH.sin(sb), -MATH.cos(sb), 0.0]
		if _truthy(whole):
			var R := rot_y(-whole)
			ax = mv(R, ax)
			sd = mv(R, sd)
		S.OW.draw.call(along(S.armF.end, ax, sd, PART.offWeapon), q, S.armF.end)
	clip_weapon = false
	return finish(S, REST_FRAMES)

static func key_of(p: Dictionary) -> String:
	var s := "air," if _num(p, "y", 0.0) < -0.5 else ""
	var keys := p.keys()
	keys.sort()
	for k in keys:
		if k == "x" or k == "y" or k == "ghost":
			continue
		var v = p[k]
		if v == null:
			s += str(k) + str(v) + ","
		elif v is int or v is float:
			var kv: float = v
			if k == "sa" or k == "sb" or k == "wl" or k == "yaw" or k == "turn":
				s += str(k) + str(int(MATH.jround(kv * 20.0))) + ","
			else:
				s += str(k) + str(int(MATH.jround(kv))) + ","
		else:
			s += str(k) + str(v) + ","
	return s

static func shortfall(pose: Dictionary) -> float:
	var S := solve(pose)
	var q: Dictionary = S.q
	var near: float = _vlen(sub(S.armN.end, [q.fx, -q.fy, S.armN.end[2]]))
	var far: float = 0.0 if _truthy(q.get("two")) else _vlen(sub(S.armF.end, [q.bx, -q.by, S.armF.end[2]]))
	return maxf(near, far)

static func posed(pose: Dictionary) -> Dictionary:
	var key := key_of(pose)
	var r = CACHE.get(key)
	if r == null:
		if CACHE.size() > 6000:
			CACHE.clear()
		r = render(pose)
		CACHE[key] = r
	return r

static func _at(f: Dictionary, v: Array) -> Array:
	return add(f.t, mv(f.R, v))

static func skeleton(pose: Dictionary) -> Dictionary:
	var S := solve(pose)
	var q: Dictionary = S.q
	var whole: float = _num(q, "yaw", 0.0) + (PI if q.get("face") == -1 else 0.0)
	if _truthy(whole):
		turn_all(S, whole)
	var B: Dictionary = S.B
	var J := {
		pelvis = B.pelvis.t, waist = B.waist.t, chest = B.chest.t, neck = B.neck.t, head = B.head.t, crown = _at(B.head, [0.0, 3.3, 0.0]),
		shoulderN = S.sN, elbowN = S.armN.joint, handN = S.armN.end, shoulderF = S.sF, elbowF = S.armF.joint, handF = S.armF.end,
		hipN = S.hipN, kneeN = S.legN.joint, ankleN = S.legN.end, toeN = _at(B.footN, [4.6, -1.1, 0.0]), hipF = S.hipF, kneeF = S.legF.joint, ankleF = S.legF.end, toeF = _at(B.footF, [4.6, -1.1, 0.0]),
	}
	var joints := {}
	for jk in J:
		var v: Array = J[jk]
		joints[jk] = [v[0], -v[1], v[2]]
	var bones := [["pelvis", "waist"], ["waist", "chest"], ["chest", "neck"], ["neck", "head"], ["head", "crown"], ["chest", "shoulderN"], ["shoulderN", "elbowN"], ["elbowN", "handN"], ["chest", "shoulderF"], ["shoulderF", "elbowF"], ["elbowF", "handF"], ["pelvis", "hipN"], ["hipN", "kneeN"], ["kneeN", "ankleN"], ["ankleN", "toeN"], ["pelvis", "hipF"], ["hipF", "kneeF"], ["kneeF", "ankleF"], ["ankleF", "toeF"]]
	return { joints = joints, bones = bones, handles = ["handN", "handF", "ankleN", "ankleF"] }

static func posed_parts(pose: Dictionary) -> Array:
	var out := []
	for name in PART:
		var part: int = PART[name]
		only_part = part
		var r := render(pose)
		only_part = 0
		if r.n == 0:
			continue
		var cx := 0.0
		var cy := 0.0
		for i in r.n:
			cx += r.xs[i]
			cy += r.ys[i]
		out.append({ name = name, part = part, n = r.n, xs = r.xs, ys = r.ys, color = r.color, cx = cx / r.n, cy = cy / r.n, z = r.z })
	return out
