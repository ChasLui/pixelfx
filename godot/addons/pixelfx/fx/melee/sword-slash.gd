const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Sword slash",
	desc = "A tilted crescent whips round in two frames, cools from white to deep blue as it trails off, glints at the tip and throws sparks.",
	tags = ["melee", "slash", "sword", "combat", "directional", "one-shot"],
	size = Vector2i(136, 104),
	origin = Vector2i(44, 92),
	duration = 0.75,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#b8c9e8", "#e8f1ff", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		radius = 42,
		seed = 2,
	},
}

const GUARD := { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85 }
const WIND := { crouch = 4, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -8, weapon = "sword", sa = -2.65, x = -8, lean = -4, armsFront = true }
const CUT := { crouch = 2, fx = 16, fy = -37, bx = -7, by = -24, ffx = 11, fbx = -10, weapon = "sword", sa = -1.45, lean = 3, ghost = 1 }
const DOWN := { crouch = 5, fx = 20, fy = -21, bx = -9, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = 2, lean = 5, toeB = true }

const ACT := {
	target = { x = 58 },
	poses = [
		[-0.55, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = -8 }],
		[-0.3, WIND],
		[-0.08, { crouch = 5, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -8, weapon = "sword", sa = -2.65, x = -8, lean = -5, armsFront = true }],
		[0, CUT, "snap"],
		[0.06, DOWN, "snap"],
		[0.3, { crouch = 6, fx = 20, fy = -21, bx = -9, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = 3, lean = 5, toeB = true }],
		[0.58, { crouch = 3, fx = 15, fy = -21, bx = -5, by = -21, ffx = 9, fbx = -7, weapon = "sword", sa = 0.1, x = 1 }],
		[0.86, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = -8 }],
	],
	hits = [{ t = 0.06, stop = 0.14, shake = 0.18, amp = 2, push = 2.8, straw = 18 }],
	dust = [{ t = 0.06, x = 16, n = 7, dir = 1 }, { t = 0.06, x = -11, n = 4, dir = -1 }],
}

static func on_arc(s: Dictionary, r: float, a: float) -> Array:
	var lx := M.cos(a) * r
	var ly: float = M.sin(a) * r * s.sy
	var c := M.cos(s.rot)
	var n := M.sin(s.rot)
	return [s.cx + lx * c - ly * n, s.cy + lx * n + ly * c]

static func crescent(p, s: Dictionary, ta: float, L: float, W: float, age: float) -> void:
	if abs(L) < 0.02 or W < 0.3:
		return
	var R: Array = s.ramp
	var n := R.size()
	var dir := sign(L)
	var span := abs(L)
	var done_nat := false
	if not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var rp := PackedInt32Array()
			rp.resize(n)
			for ri in n:
				rp[ri] = int(R[ri])
			var pf := PackedFloat64Array([float(s.cx), float(s.cy), float(s.R), float(s.sy), float(s.rot), ta, L, W, age])
			nat.melee_sword_crescent(p.C, rp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, pf)
			done_nat = true
	if not done_nat:
		var c := M.cos(s.rot)
		var sn := M.sin(s.rot)
		var B: float = s.R + 2
		p.shade(s.cx - B, s.cy - B, s.cx + B, s.cy + B, func(x: float, y: float, out) -> void:
			var dx: float = x - s.cx
			var dy: float = y - s.cy
			var lx: float = dx * c + dy * sn
			var ly: float = (-dx * sn + dy * c) / s.sy
			var r: float = sqrt(lx * lx + ly * ly)
			if r > s.R + 0.5 or r < s.R - W - 1:
				return
			var u := fmod(dir * (M.atan2(ly, lx) - ta), M.TAU)
			if u < 0:
				u += M.TAU
			if u > span:
				return
			var v: float = u / span
			var w := W * M.pow(M.sin(PI * M.pow(v, 2.2)), 0.6)
			if w < 0.35:
				return
			var q: float = (s.R - r) / w
			if q < 0 or q > 1:
				return
			var ci := 0 if (q < 0.22 and age < 0.5) else int(M.jround(q * (n - 1) * 0.75 + age * 2.4 - v * 0.8 + 0.4))
			out.c = R[n - 1 - int(M.clamp(ci, 0, n - 1))]
			out.a = minf(1.0, v / 0.4))
	var u2 := 0.0
	while u2 <= span:
		var xy := on_arc(s, s.R - W * 0.4, ta + dir * u2)
		p.glow(xy[0], xy[1], 5 + W, R[n - 3], 0.22 * (1.0 - age) * (u2 / span))
		u2 += 0.3

static func draw_slash(p, s: Dictionary, t: float) -> void:
	var u: float = t - s.t0
	if u < 0:
		return
	var span: float = s.a1 - s.a0
	var head: float = M.ease("outExpo", M.clamp(u / s.sweep))
	var tail: float = M.smooth(s.sweep + s.hold, s.sweep + s.hold + s.trail, u)
	var age: float = M.clamp(u / (s.sweep + s.hold + s.trail))
	if tail < 1:
		crescent(p, s, s.a0 + span * tail, span * (head - tail), s.W * (1.0 - tail * 0.55), age)
	var th := 0.7 * (1.0 - M.clamp((u - s.sweep - s.hold) / (s.trail + 0.2)))
	if tail > 0.02 and th > 0:
		var k := 0.0
		while k <= tail:
			var xy := on_arc(s, s.R - 0.5, s.a0 + span * k)
			p.dot(xy[0], xy[1], s.ramp[1], th * (0.4 + 0.6 * k))
			k += 0.6 / (abs(span) * s.R)

static func tip_of(s: Dictionary) -> Dictionary:
	var xy := on_arc(s, s.R - s.W * 0.3, s.a1)
	var xy2 := on_arc(s, s.R - s.W * 0.3, s.a1 + sign(s.a1 - s.a0) * 0.05)
	var l: float = sqrt((xy2[0] - xy[0]) * (xy2[0] - xy[0]) + (xy2[1] - xy[1]) * (xy2[1] - xy[1]))
	if l == 0:
		l = 1
	return { x = xy[0], y = xy[1], dx = (xy2[0] - xy[0]) / l, dy = (xy2[1] - xy[1]) / l }

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/sword-slash.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var Rg
	var ps
	var A: Dictionary
	var E: Dictionary
	var tip: Dictionary
	var t := 0.0
	var landed := false

	func _init(o: Dictionary) -> void:
		PAL = CL.fit(o.palette, 7)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x) -> float: return 0.0, sparks = o.sparks })
		var R0: float = o.radius
		var a0 := -2.55
		var a1 := 0.95
		A = { cx = 6, cy = -26, R = R0, sy = 0.6, rot = -0.38, a0 = a0, a1 = a1, W = 12, t0 = 0.0, sweep = 0.06, hold = 0.06, trail = 0.24, ramp = PAL }
		E = A.duplicate()
		E.R = R0 * (33.0 / 42.0)
		E.W = R0 * (4.5 / 42.0)
		E.a0 = a0 + (a1 - a0) * 0.1
		E.a1 = a1 - (a1 - a0) * (0.15 / 3.5)
		E.t0 = 0.017
		E.hold = 0.03
		E.trail = 0.2
		E.ramp = PAL.slice(0, 6)
		tip = SELF.tip_of(A)

	func update(dt: float) -> void:
		t += dt
		if not landed and t >= A.sweep:
			landed = true
			for i in 10:
				var a: float = M.atan2(tip.dy, tip.dx) + Rg.range(-0.5, 0.5)
				var sp: float = Rg.range(150, 400)
				ps.spawn(SIM.P.SPARK, tip.x, tip.y, M.cos(a) * sp, M.sin(a) * sp, Rg.range(0.12, 0.35))
			for i in 16:
				var a: float = A.a0 + (A.a1 - A.a0) * Rg.range(0.3, 1)
				var xy: Array = SELF.on_arc(A, A.R, a)
				var ox: float = xy[0] - A.cx
				var oy: float = xy[1] - A.cy
				var l: float = sqrt(ox * ox + oy * oy)
				if l == 0:
					l = 1
				var sp: float = Rg.range(30, 100)
				ps.spawn(SIM.P.MOTE, xy[0], xy[1], (ox / l) * sp, (oy / l) * sp - 10, Rg.range(0.25, 0.55), PAL[4 + Rg.int_r(0, 1)], 0.6)
		ps.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		SELF.draw_slash(p, E, t)
		SELF.draw_slash(p, A, t)
		var g: float = t - A.sweep * 0.6
		if g > 0 and g < 0.22:
			SIM.sparkle(p, tip.x, tip.y, 9.0 * M.ease("outBack", minf(1.0, g / 0.05)) * (1.0 - g / 0.22), PAL[5], PAL[3], 0.6)
		if t < 0.3:
			var xy: Array = SELF.on_arc(A, A.R - 4, A.a0 + (A.a1 - A.a0) * M.ease("outExpo", M.clamp(t / A.sweep)))
			p.glow(xy[0], xy[1], 40, PAL[3], 0.5 * (1.0 - t / 0.3))
		ps.draw(p)
