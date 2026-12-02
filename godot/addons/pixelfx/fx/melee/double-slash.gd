const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Double slash",
	desc = "A down cut, then an up cut that crosses it: the moment the X closes both strokes flash white, the crossing bursts with light and sparks, and a dotted X lingers.",
	tags = ["melee", "slash", "combo", "sword", "cross", "combat", "directional", "one-shot"],
	size = Vector2i(164, 108),
	origin = Vector2i(44, 92),
	duration = 0.8,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#2a0a22", "#5e1238", "#a01f4e", "#e0386a", "#ff86a6", "#ffd2dd", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		seed = 6,
	},
}

const STANCE := { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85 }
const HIGH := { crouch = 4, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -8, weapon = "sword", sa = -2.65, x = -7, lean = -4, armsFront = true }
const LOW := { crouch = 6, fx = 22, fy = -20, bx = -8, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.62, x = 3, lean = 6, toeB = true }

const ACT := {
	target = { x = 62 },
	poses = [
		[-0.42, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = -7 }],
		[-0.18, HIGH],
		[-0.04, { crouch = 5, fx = -7, fy = -35, bx = 9, by = -25, ffx = 9, fbx = -8, weapon = "sword", sa = -2.65, x = -7, lean = -4, armsFront = true }],
		[0, { crouch = 2, fx = 16, fy = -37, bx = -7, by = -24, ffx = 11, fbx = -9, weapon = "sword", sa = -1.45, x = 0, lean = 3, ghost = 1 }, "snap"],
		[0.06, LOW, "snap"],
		[0.14, { crouch = 6, fx = 20, fy = -17, bx = -8, by = -24, ffx = 13, fbx = -10, weapon = "sword", sa = 0.85, x = 4, lean = 5, toeB = true, ghost = 1 }],
		[0.17, { crouch = 3, fx = 22, fy = -28, bx = -8, by = -18, ffx = 13, fbx = -10, weapon = "sword", sa = 0.1, x = 5, lean = 5, toeB = true, ghost = 1 }, "snap"],
		[0.21, { crouch = 1, fx = 19, fy = -37, bx = -8, by = -18, ffx = 13, fbx = -10, weapon = "sword", sa = -0.95, x = 6, lean = 6, toeB = true, fby = -6 }, "snap"],
		[0.5, { crouch = 3, fx = 18, fy = -36, bx = -8, by = -19, ffx = 12, fbx = -10, weapon = "sword", sa = -1.05, x = 6, lean = 3, toeB = true }],
		[0.92, { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", sa = -0.85, x = -7 }],
	],
	hits = [
		{ t = 0.06, stop = 0.05, shake = 0.08, amp = 1, push = 1.4, straw = 8 },
		{ t = 0.16, stop = 0.14, shake = 0.2, amp = 2, push = 2.8, straw = 18, y = -28 },
	],
	dust = [{ t = 0.06, x = 16, n = 5, dir = 1 }, { t = 0.17, x = -8, n = 4, dir = -1 }],
}

const UP := 0.14
const R0 := 62.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/double-slash.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var Rg
	var ps
	var lights
	var down: Dictionary
	var up: Dictionary
	var ends: Array
	var slivers: Array
	var X := 34.0
	var Y := -23.0
	var t := 0.0
	var cut1 := false
	var cut2 := false
	var closed := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		down = LIB.through(X, Y, 0.72, 1.0, SELF.R0, 0.84, 0.55, { W = 10.0, t0 = 0.0, sweep = 0.06, hold = 0.07, trail = 0.24, ramp = PAL, lens = true })
		up = LIB.through(X, Y, -0.66, -1.0, SELF.R0, 0.84, 0.55, { W = 11.0, t0 = SELF.UP, sweep = 0.06, hold = 0.06, trail = 0.26, ramp = PAL, lens = true })
		ends = [LIB.slash_end(down), LIB.slash_end(up)]
		slivers = []
		for a in [-2.4, -1.1, 0.2, 1.6]:
			slivers.append({ a = a + Rg.range(-0.2, 0.2), r = Rg.range(5.0, 8.0), v = Rg.range(70.0, 120.0), arc = Rg.range(0.4, 0.7) })

	func update(dt: float) -> void:
		t += dt
		if not cut1 and t >= down.sweep:
			cut1 = true
			LIB.shavings(ps, Rg, down, 10, [PAL[4], PAL[5]])
			for i in 6:
				var a: float = M.atan2(ends[0].dy, ends[0].dx) + Rg.range(-0.5, 0.5)
				var sp: float = Rg.range(120.0, 300.0)
				ps.spawn(SIM.P.SPARK, ends[0].x, ends[0].y, M.cos(a) * sp, M.sin(a) * sp, Rg.range(0.12, 0.3))
		if not closed and t >= SELF.UP + 0.012:
			closed = true
			lights.add(X, Y, 56.0, PAL[3], 0.45, 0.4)
			lights.add(X, Y, 18.0, C.WHITE, 0.6, 0.08)
			for i in 18:
				var a: float = Rg.range(-PI, PI) * 0.8
				var sp: float = Rg.range(140.0, 360.0)
				ps.spawn(SIM.P.SPARK, X, Y, M.cos(a) * sp, M.sin(a) * sp - 40.0, Rg.range(0.14, 0.4))
			for i in 5:
				ps.spawn(SIM.P.STAR, X + Rg.range(-14.0, 14.0), Y + Rg.range(-12.0, 12.0), 0.0, -4.0, Rg.range(0.2, 0.4), PAL[5] if Rg.chance(0.5) else C.WHITE, Rg.range(1.0, 2.2), Rg.range(0.05, 0.2))
		if not cut2 and t >= SELF.UP + up.sweep:
			cut2 = true
			LIB.shavings(ps, Rg, up, 12, [PAL[4], PAL[5]])
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var flash: float = 1.0 if t >= SELF.UP + 0.012 and t < SELF.UP + 0.012 + 0.07 else 0.0
		down.hot = flash
		up.hot = flash
		LIB.slash(p, down, t)
		LIB.slash(p, up, t)
		for pair in [[down, ends[0]], [up, ends[1]]]:
			var s: Dictionary = pair[0]
			var e: Dictionary = pair[1]
			var g: float = t - s.t0 - s.sweep * 0.6
			if g > 0.0 and g < 0.2:
				SIM.sparkle(p, e.x, e.y, 7.0 * M.ease("outBack", minf(1.0, g / 0.05)) * (1.0 - g / 0.2), PAL[5], PAL[3], 0.5)
		var q: float = t - (SELF.UP + 0.012)
		if q >= 0.0 and q < 0.26:
			var k: float = q / 0.26
			SIM.flare(p, X, Y, 22.0 * M.pow(1.0 - k, 1.4), 1.0 - k, PAL)
			p.glow(X, Y, 34.0, PAL[4], 0.35 * (1.0 - k))
		if q >= 0.03 and q < 0.15:
			var k2: float = (q - 0.03) / 0.12
			for s in slivers:
				LIB.sliver(p, X, Y, s.a, s.r + s.v * (q - 0.03), s.arc * (1.0 - 0.4 * k2), PAL[6] if k2 < 0.4 else (PAL[5] if k2 < 0.7 else PAL[4]), 1.0 - k2)
		for s in [down, up]:
			var u: float = t - s.t0
			if u <= 0.0 or u >= 0.25:
				continue
			var s2: Dictionary = s.duplicate()
			s2.span = s.span * M.ease("outExpo", M.clamp(u / s.sweep))
			var e2 := LIB.slash_end(s2)
			p.glow(e2.x, e2.y, 40.0, PAL[3], 0.5 * (1.0 - u / 0.25))
		ps.draw(p)
		lights.draw(p)
