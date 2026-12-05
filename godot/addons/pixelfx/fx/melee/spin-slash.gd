const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Spin slash",
	desc = "The blade whirls once round the waist on a tilted plane, behind the body and back in front; the closed ring flares white, dissolves into a dotted trace and throws sparks.",
	tags = ["melee", "slash", "spin", "sword", "aoe", "combat", "one-shot"],
	size = Vector2i(208, 104),
	origin = Vector2i(104, 84),
	duration = 0.8,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#16224a", "#1f4a86", "#2a7fc0", "#48b8ec", "#9fe2ff", "#e2f7ff", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		radius = 46,
		seed = 3,
	},
}

const STANCE := { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85 }
const WOUND := { crouch = 6, fx = 13, fy = -20, bx = 6, by = -24, ffx = 8, fbx = -8, weapon = "sword", sa = 0.3, lean = -2, yaw = 1.1 }
const WIDE := { crouch = 5, fx = 21, fy = -21, bx = -9, by = -23, ffx = 11, fbx = -11, weapon = "sword", sa = 0.05, lean = 3 }

const ACT := {
	target = { x = 60 },
	poses = [
		[-0.46, STANCE],
		[-0.2, WOUND],
		[-0.02, { crouch = 7, fx = 13, fy = -20, bx = 6, by = -24, ffx = 8, fbx = -8, weapon = "sword", sa = 0.3, lean = -2, yaw = 1.3 }],
		[0, { crouch = 5, fx = 21, fy = -21, bx = -9, by = -23, ffx = 11, fbx = -11, weapon = "sword", sa = -0.1, lean = 3, ghost = 1 }, "snap"],
		[0.05, { crouch = 5, fx = 21, fy = -21, bx = -9, by = -23, ffx = 11, fbx = -11, weapon = "sword", sa = 0.05, lean = 3, yaw = -1.57, ghost = 1 }, "snap"],
		[0.09, { crouch = 5, fx = 21, fy = -21, bx = -9, by = -23, ffx = 11, fbx = -11, weapon = "sword", sa = 0.05, lean = 3, yaw = -3.14, ghost = 1 }, "snap"],
		[0.13, { crouch = 5, fx = 21, fy = -21, bx = -9, by = -23, ffx = 11, fbx = -11, weapon = "sword", sa = 0.05, lean = 3, yaw = -4.71, ghost = 1 }, "snap"],
		[0.17, WIDE, "snap"],
		[0.56, { crouch = 4, fx = 21, fy = -21, bx = -9, by = -23, ffx = 11, fbx = -11, weapon = "sword", sa = 0.05, lean = 2 }],
		[0.92, STANCE],
	],
	hits = [{ t = 0.17, stop = 0.12, shake = 0.16, amp = 2, push = 2.4, straw = 16 }],
	dust = [{ t = 0, x = 0, n = 6 }, { t = 0.17, x = 12, n = 6, dir = 1 }],
}

const SW := 0.17
const FLARE := 0.3

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/spin-slash.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var n := 0
	var Rg
	var R0 := 0.0
	var ps
	var lights
	var A: Dictionary
	var E: Dictionary
	var W := 16.0
	var WE := 5.0
	var DIM: Array
	var PAL_I32: PackedInt32Array
	var DIM_I32: PackedInt32Array
	var t := 0.0
	var closed := false
	var last_u := 0.0

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		n = PAL.size()
		Rg = RNG.Rng.new(o.seed)
		R0 = o.radius
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		A = LIB.swing({ cx = 0.0, cy = -17.0, R = R0, sy = 0.27, rot = -0.1, a0 = 0.5, dir = -1.0, k = 0.15 })
		E = A.duplicate()
		E.R = R0 * 0.8
		E.k = 0.1
		DIM = [PAL[0], PAL[0], PAL[1], PAL[2], PAL[3], PAL[4], PAL[5]]
		PAL_I32 = PackedInt32Array()
		DIM_I32 = PackedInt32Array()
		PAL_I32.resize(n)
		DIM_I32.resize(n)
		for ri in n:
			PAL_I32[ri] = int(PAL[ri])
			DIM_I32[ri] = int(DIM[ri])

	func _turn(tt: float) -> float:
		return 1.0 - M.pow(1.0 - M.clamp(tt / SELF.SW), 1.6)

	func _passed_at(f: float) -> float:
		return SELF.SW * (1.0 - M.pow(1.0 - M.clamp(f), 1.0 / 1.6))

	func _body(p, s: Dictionary, w0: float, lag: float, half: int, rim: bool) -> void:
		var U: float = M.TAU * _turn(t - lag)
		var ramp: Array = DIM if half < 0 else PAL
		if U < 0.02 or t - lag > SELF.SW + 0.02:
			return
		if not p._clipped:
			var nat = p._get_nat()
			if nat != null:
				var rp: PackedInt32Array = DIM_I32 if half < 0 else PAL_I32
				var pf := PackedFloat64Array([float(s.cx), float(s.cy), float(s.R), float(s.sy), float(s.rot), float(s.a0), float(s.dir), float(s.k), U, w0, t - lag, SELF.SW])
				nat.melee_spin_body_smear(p.C, rp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, pf, half, rim)
				return
		LIB.smear(p, s, 0.0, U, w0, func(u: float, r: float, out, _a: float) -> void:
			var age: float = t - lag - _passed_at(u / M.TAU)
			var lead: float = U - u
			var w: float = w0 * M.pow(M.clamp(lead / 0.85), 0.5) * (0.3 + 0.7 * M.exp(-age / 0.075)) * M.pow(M.clamp(u / 1.3), 0.7)
			if w < 0.45:
				return
			var q: float = (s.R - r) / w
			if q < 0.0 or q > 1.0:
				return
			var ci: int = 0 if (rim and q < 0.26 and age < 0.06) else int(M.jround(q * (n - 1) * 0.7 + age * 13.0 + (0.4 if rim else 1.4)))
			out.c = ramp[n - 1 - int(M.clamp(float(ci), 0.0, float(n - 1)))]
			out.a = minf(1.0, u / 1.1 + 0.2), half)

	func _ring(p, half: int) -> void:
		_body(p, E, WE, 0.025, half, false)
		_body(p, A, W, 0.0, half, true)
		if t < SELF.SW + 0.04:
			LIB.glow_along(p, A, A.R - 5.0, 0.0, M.TAU * _turn(t), 14.0, PAL[3], func(u: float) -> float:
				return (0.2 if half < 0 else 0.3) * M.exp(-(t - _passed_at(u / M.TAU)) / 0.08), half)
		if t < SELF.SW:
			return
		var f: float = (t - SELF.SW) / SELF.FLARE
		var ramp: Array = DIM if half < 0 else PAL
		if f < 1.0:
			var R: float = A.R + 6.0 * M.ease("outCubic", f)
			var th: float = 9.0 if f < 0.13 else maxf(1.0, 6.0 * M.pow(1.0 - f, 1.5) + 0.5)
			var S: Dictionary = A.duplicate()
			S.R = R
			var step: int = 6 if f < 0.13 else (5 if f < 0.3 else (4 if f < 0.55 else 3))
			var done_fl := false
			if not p._clipped:
				var nat = p._get_nat()
				if nat != null:
					var rp: PackedInt32Array = DIM_I32 if half < 0 else PAL_I32
					var pf := PackedFloat64Array([float(S.cx), float(S.cy), float(S.R), float(S.sy), float(S.rot), float(S.a0), float(S.dir), float(S.k), th, f])
					nat.melee_spin_flare_smear(p.C, rp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, pf, half, int(C.WHITE))
					done_fl = true
			if not done_fl:
				LIB.smear(p, S, 0.0, M.TAU, th, func(u: float, r: float, out, _a: float) -> void:
					var q: float = (R - r) / th
					if q < 0.0 or q > 1.0:
						return
					out.c = (C.WHITE if q < 0.6 else ramp[5]) if f < 0.13 else (ramp[step] if q < 0.45 else ramp[step - 1])
					out.a = 1.0 if f < 0.4 else 1.3 - f, half)
			LIB.glow_along(p, S, R - 2.0, 0.0, M.TAU, 14.0, PAL[4], func(_u: float) -> float: return 0.32 * (1.0 - f) * (1.0 - f), half)
		var k: float = 1.0 - M.clamp((t - SELF.SW - 0.06) / 0.4)
		if k > 0.0:
			var done_tr := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var pf2 := PackedFloat64Array([float(A.cx), float(A.cy), float(A.R), float(A.sy), float(A.rot), float(A.a0), float(A.dir), float(A.k), float(A.R) - 0.5, k])
					nat.melee_spin_trace(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, pf2, int(ramp[4]), half)
					done_tr = true
			if not done_tr:
				LIB.trace(p, A, A.R - 0.5, 0.0, M.TAU, ramp[4], func(u: float) -> float:
					return M.clamp(k * 1.5 - RNG.rand(floor(u * 30.0), 5.0) * 0.8) * 0.95, half)

	func update(dt: float) -> void:
		t += dt
		var U: float = M.TAU * _turn(t)
		if t < SELF.SW:
			var u := last_u
			while u < U:
				var tr: Dictionary = LIB.travel(A, u)
				var ox: float = tr.x - A.cx
				var oy: float = tr.y - A.cy
				var l := sqrt(ox * ox + oy * oy)
				if l == 0.0:
					l = 1.0
				var sp: float = Rg.range(40.0, 120.0)
				ps.spawn(SIM.P.MOTE, tr.x, tr.y, tr.dx * sp + (ox / l) * sp * 0.35, tr.dy * sp * 0.6 - Rg.range(5.0, 30.0), Rg.range(0.22, 0.45), PAL[4 + Rg.int_r(0.0, 1.0)], 0.55, 0.0, SIM.PF.BACK if M.sin(tr.a) < 0.0 else 0)
				u += 0.3
			last_u = U
		if not closed and t >= SELF.SW:
			closed = true
			lights.add(A.cx, A.cy + 4.0, 90.0, PAL[3], 0.4, 0.4)
			var end: Dictionary = LIB.travel(A, M.TAU)
			for i in 9:
				var a: float = M.atan2(end.dy, end.dx) + Rg.range(-0.45, 0.35)
				var sp: float = Rg.range(160.0, 360.0)
				ps.spawn(SIM.P.SPARK, end.x, end.y, M.cos(a) * sp, M.sin(a) * sp - Rg.range(20.0, 70.0), Rg.range(0.14, 0.36))
			for i in 16:
				var u2: float = Rg.range(0.0, M.TAU)
				var tr: Dictionary = LIB.travel(A, u2)
				var sp: float = Rg.range(110.0, 260.0)
				ps.spawn(SIM.P.SPARK, tr.x, tr.y, tr.dx * sp, tr.dy * sp - Rg.range(20.0, 80.0), Rg.range(0.12, 0.32), 0, 1.0, 0.0, SIM.PF.BACK if M.sin(tr.a) < 0.0 else 0)
			for i in 6:
				var u3: float = Rg.range(0.0, M.TAU)
				var xy: Array = LIB.on_swing(A, A.R + Rg.range(-1.0, 3.0), u3)
				ps.spawn(SIM.P.STAR, xy[0], xy[1], 0.0, -Rg.range(2.0, 8.0), Rg.range(0.25, 0.5), PAL[5] if Rg.chance(0.5) else C.WHITE, Rg.range(1.2, 2.6), Rg.range(0.04, 0.16), SIM.PF.BACK if M.sin(A.a0 + A.dir * u3) < 0.0 else 0)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		_ring(p, -1)
		ps.draw(p, "back")

	func draw(p, _tt: float, _o: Dictionary) -> void:
		_ring(p, 1)
		if t < 0.06:
			var xy: Array = LIB.on_swing(A, A.R - 3.0, 0.0)
			SIM.sparkle(p, xy[0], xy[1], 7.0 * (1.0 - t / 0.06), PAL[5], PAL[3], 0.5)
		var g: float = t - SELF.SW * 0.85
		var tip: Array = LIB.on_swing(A, A.R - 3.0, M.TAU)
		if g > 0.0 and g < 0.24:
			SIM.sparkle(p, tip[0], tip[1], 10.0 * M.ease("outBack", minf(1.0, g / 0.05)) * (1.0 - g / 0.24), PAL[5], PAL[3], 0.6)
		if t < SELF.SW + 0.05:
			var U: float = M.TAU * _turn(t)
			var xy2: Array = LIB.on_swing(A, A.R - 5.0, U)
			var far: bool = M.sin(A.a0 + A.dir * U) < 0.0
			p.glow(xy2[0], xy2[1], 26.0 if far else 38.0, PAL[3], (0.3 if far else 0.5) * (1.0 - M.smooth(SELF.SW - 0.04, SELF.SW + 0.05, t)))
		ps.draw(p, "front")
		lights.draw(p)
