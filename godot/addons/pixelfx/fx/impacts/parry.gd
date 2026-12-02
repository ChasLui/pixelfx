const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Parry",
	desc = "Two blades clash: their edges flash in an X, a white four-point star rings out, a ring breaks into arcs and a fan of gold sparks sprays up and rains down.",
	tags = ["impact", "parry", "block", "clash", "sword", "metal", "sparks", "one-shot"],
	size = Vector2i(200, 112),
	origin = Vector2i(100, 96),
	duration = 1.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#2a1a08", "#6a4410", "#b07a1a", "#e8b030", "#ffe066", "#fff6c4", "#ffffff"],
		height = 30,
		seed = 11,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/parry.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var R
	var X := 0.0
	var Y: float
	var ps
	var lights
	var sp := []
	var segs := []
	var edges := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		Y = -float(o.height)
		var floor := func(_x) -> float: return 0.0
		ps = SIM.Particles.new({ rng = R, ground = floor, sparks = [C_[4], C_[4], C_[3], C_[2]] })
		lights = SIM.Lights.new()
		for i in 8:
			sp.append({
				a = (i * PI) / 4.0 + R.range(-0.04, 0.04),
				len = R.range(6, 8) if i % 2 else (R.range(19, 22) if i % 4 == 0 else R.range(14, 17)),
				w = 1.2 if i % 2 else 2.2,
			})
		for i in 6:
			segs.append({ a = (float(i) / 6) * M.TAU + R.range(-0.1, 0.1), gap = R.range(0.55, 0.8), dr = R.range(0.1, 0.35) })
		edges = [-0.62 + R.range(-0.08, 0.08), PI + 0.62 + R.range(-0.08, 0.08)]
		lights.add(X, Y, 60, C_[4], 0.65, 0.4)
		lights.add(X, Y, 22, C.WHITE, 0.8, 0.08)
		for i in 24:
			var s: int = 1 if i % 2 else -1
			var a: float = -PI / 2 + s * R.range(0.3, 1.3)
			var v: float = R.range(130, 290)
			ps.spawn(SIM.P.SPARK, X + s * R.range(1, 3), Y, M.cos(a) * v, M.sin(a) * v, R.range(0.45, 0.85), C.WHITE, 1, R.range(0.02, 0.07) if i > 17 else 0)
		for i in 8:
			var a: float = R.range(0, M.TAU)
			var v: float = R.range(40, 110)
			ps.spawn(SIM.P.MOTE, X, Y, M.cos(a) * v, M.sin(a) * v - 20, R.range(0.3, 0.55), R.pick([C_[5], C_[6]]), 0.6, R.range(0, 0.04))
		for i in 3:
			var a: float = R.range(0, M.TAU)
			var d: float = R.range(12, 26)
			ps.spawn(SIM.P.STAR, X + M.cos(a) * d, Y + M.sin(a) * d, 0, -3, R.range(0.22, 0.34), C.WHITE, R.range(1.6, 2.6), R.range(0.1, 0.3))

	func update(dt: float) -> void:
		t += dt
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var u: float = (t - 0.03) / 0.36
		if u >= 0 and u < 1:
			var r: float = 8 + 24 * M.ease("outCubic", u)
			var brk: float = M.smooth(0.15, 0.6, u)
			var i: int = 6 if u < 0.15 else (5 if u < 0.35 else (4 if u < 0.6 else 3))
			LIB.brokenRing(p, X, Y, r, maxf(1.0, 2.6 * M.pow(1 - u, 1.2)), segs, brk, C_[i], C_[maxi(2, i - 2)], 1.0 if u < 0.6 else (1 - u) / 0.4, 1, 0)
			if u < 0.5:
				p.glow_ring(X, Y, r, 5, C_[4], 0.3 * (1 - u / 0.5))
		ps.draw(p)
		if t < 0.058:
			for a in edges:
				var ca: float = M.cos(a)
				var sa: float = M.sin(a)
				var L: float = 26.0 if t < 0.025 else 32.0
				var k: float = 1.0 if t < 0.025 else 0.6
				var d := -L
				while d <= L:
					var q: float = absf(d) / L
					p.dot(X + ca * d, Y + sa * d, C.WHITE if q < 0.4 else (C_[5] if q < 0.75 else C_[4]), 1.0 if q < 0.6 else k * (1.3 - q))
					d += 0.5
				p.glow_line(X - ca * L, Y - sa * L, X + ca * L, Y + sa * L, 4, C_[5], 0.35 * k)
		if t < 0.025:
			LIB.star(p, X, Y, sp, 1, 1, [C_[4], C.WHITE, C.WHITE, C.WHITE], 1, 2.6)
		elif t < 0.058:
			LIB.star(p, X, Y, sp, 1.25, 0.65, [C_[2], C_[5], C_[6], C.WHITE], 1, 2.6)
		elif t < 0.092:
			LIB.star(p, X, Y, sp, 1.4, 0.3, [C_[2], C_[4], C_[5], C_[6]], 1, 2)
		var pop: float = M.exp(-t / 0.05)
		if pop > 0.02:
			p.glow(X, Y, 30, C_[4], 0.5 * pop)
			p.glow(X, Y, 10, C.WHITE, 0.4 * pop)
		lights.draw(p)
