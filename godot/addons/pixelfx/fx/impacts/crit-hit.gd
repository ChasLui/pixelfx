const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Critical hit",
	desc = "A critical hit: a jagged starburst slams in white and overshoots, a ring breaks into flying arcs, sparks streak off, shards tumble to the floor under a big flare.",
	tags = ["impact", "hit", "crit", "critical", "combat", "directional", "one-shot"],
	size = Vector2i(216, 136),
	origin = Vector2i(84, 106),
	duration = 0.9,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#2a0510", "#5c0a1c", "#a3142a", "#e0302c", "#ff7a2a", "#ffc23d", "#fff09a", "#ffffff"],
		height = 26,
		aim = 0.12,
		seed = 3,
	},
}

const KEYS := [
	[0.0, 1.0, 1.0, 1.0, [6, 7, 7, 7]],
	[0.025, 1.3, 1.0, 1.0, [2, 5, 6, 7]],
	[0.058, 1.05, 0.72, 1.0, [2, 4, 5, 6]],
	[0.092, 1.22, 0.3, 1.0, [1, 2, 3, 4]],
	[0.125],
]

static func flare(p, x: float, y: float, L: float, k: float, C_: Array) -> void:
	for e in [[1.0, 0.0, L], [0.0, 1.0, L * 0.45], [0.7, 0.7, L * 0.16], [0.7, -0.7, L * 0.16]]:
		for s in [-1, 1]:
			var d := 1.0
			while d <= e[2]:
				var u: float = d / e[2]
				var a: float = 1.0 if u < 0.7 else k * (1.6 - u)
				p.dot(x + s * e[0] * d, y + s * e[1] * d, C.WHITE if u < 0.35 else (C_[6] if u < 0.7 else C_[5]), a)
				if e[1] == 0 and u < 0.42:
					for ee in [-1, 1]:
						p.dot(x + s * d, y + ee, C_[6] if u < 0.2 else C_[5], 1.0 if u < 0.3 else k)
				d += 1.0
	p.glow_line(x - L, y, x + L, y, 6, C_[6], 0.5 * k)
	p.glow_line(x, y - L * 0.45, x, y + L * 0.45, 4, C_[6], 0.3 * k)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/crit-hit.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var R
	var X := 0.0
	var Y: float
	var A: float
	var ps
	var bits
	var lights
	var sp: Array
	var segs := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		X = 0.0
		Y = -float(o.height)
		A = o.aim
		var floor := func(_x) -> float: return 0.0
		ps = SIM.Particles.new({ rng = R, ground = floor, sparks = [C_[7], C_[6], C_[5], C_[3]] })
		bits = SIM.Bits.new({ ground = floor })
		lights = SIM.Lights.new()
		sp = LIB.spikes(R, 14, A, { len = [11.0, 15.0], w = [1.8, 2.5], fwd = 1.4, back = 0.6, jag = 0.5 })
		var sorted_sp := sp.duplicate()
		sorted_sp.sort_custom(func(a, b) -> bool: return a.len > b.len)
		for k in 2:
			sorted_sp[k].len *= 1.3
		for i in 7:
			var a: float = A + (float(i) / 7) * M.TAU
			segs.append({
				a = a,
				gap = R.range(0.55, 0.85),
				dr = R.range(0.08, 0.4) + 0.15 * maxf(0.0, M.cos(a - A)),
				w = 0.7 + 0.5 * maxf(0.0, M.cos(a - A)),
			})
		lights.add(X, Y, 84, C_[5], 0.6, 0.5)
		lights.add(X, Y, 30, C.WHITE, 0.7, 0.1)
		lights.add(X, -4, 44, C_[4], 0.3, 0.45)
		for i in 36:
			var back: bool = R.chance(0.22)
			var a: float = (A + PI if back else A) + R.range(-1, 1) * (0.6 if back else 0.8)
			var v: float = R.range(170, 430) * (0.6 if back else 1.0)
			ps.spawn(SIM.P.SPARK, X, Y, M.cos(a) * v, M.sin(a) * v - 50, R.range(0.15, 0.5), C.WHITE, 1, R.range(0, 0.04) if R.chance(0.3) else 0)
		for i in 10:
			var a: float = A + R.range(-1, 1) * 1.1 - 0.35
			var v: float = R.range(110, 280)
			bits.add({
				kind = SIM.B.SHARD,
				x = X,
				y = Y,
				vx = M.cos(a) * v,
				vy = M.sin(a) * v - 40,
				g = 0.8,
				drag = 0.7,
				bounce = 0.35,
				life = R.range(0.55, 0.85),
				a = R.range(0, M.TAU),
				va = R.range(-25, 25),
				s = R.range(2, 4.5),
				c = R.pick([C_[7], C_[6], C_[6], C_[5]]),
			})
		for i in 12:
			var a: float = A - PI / 2 + R.range(-1.4, 1.4)
			var v: float = R.range(35, 110)
			ps.spawn(SIM.P.MOTE, X + M.cos(a) * 4, Y + M.sin(a) * 4, M.cos(a) * v, M.sin(a) * v - 15, R.range(0.35, 0.7), R.pick([C_[6], C_[5], C_[5]]), 0.6, R.range(0, 0.05))
		for i in 5:
			var a: float = R.range(0, M.TAU)
			var d: float = R.range(14, 34)
			ps.spawn(SIM.P.STAR, X + M.cos(a) * d, Y + M.sin(a) * d * 0.8, 0, -4, R.range(0.22, 0.38), C_[6] if R.chance(0.5) else C.WHITE, R.range(1.6, 3), R.range(0.08, 0.32))

	func update(dt: float) -> void:
		t += dt
		ps.update(dt)
		bits.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var u: float = M.clamp((t - 0.03) / 0.37)
		if t >= 0.03 and u < 1:
			var r: float = 10 + 30 * M.ease("outCubic", u)
			var brk: float = M.smooth(0.12, 0.6, u)
			var th: float = maxf(1.0, 3.6 * M.pow(1 - u, 1.2))
			var i: int = 7 if u < 0.12 else (6 if u < 0.3 else (5 if u < 0.5 else (4 if u < 0.75 else 3)))
			LIB.brokenRing(p, X, Y, r, th, segs, brk, C_[i], C_[maxi(2, i - 2)], 1.0 if u < 0.6 else (1 - u) / 0.4, 1, 0)
			if u < 0.6:
				p.glow_ring(X, Y, r, 6, C_[5], 0.35 * M.pow(1 - u / 0.6, 2.0))
		bits.draw(p)
		ps.draw(p)
		var f: float = (t - 0.04) / 0.28
		if f > 0 and f < 1:
			SELF.flare(p, X, Y, 64 * M.pow(1 - f, 1.3), 1 - f, C_)
			p.glow(X, Y, 56, C_[5], 0.4 * (1 - f))
		for i in SELF.KEYS.size() - 1:
			if t >= SELF.KEYS[i][0] and t < SELF.KEYS[i + 1][0]:
				var sc: float = SELF.KEYS[i][1]
				var th2: float = SELF.KEYS[i][2]
				var a: float = SELF.KEYS[i][3]
				var cols := []
				for j in SELF.KEYS[i][4]:
					cols.append(C_[j])
				LIB.star(p, X, Y, sp, sc, th2, cols, a, 2.6)
		var pop: float = M.exp(-t / 0.05)
		if pop > 0.02:
			p.glow(X, Y, 44, C_[5], 0.4 * pop)
			p.glow(X, Y, 12, C.WHITE, 0.6 * pop)
		lights.draw(p)
