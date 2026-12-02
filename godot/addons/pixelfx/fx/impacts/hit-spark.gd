const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Hit spark",
	desc = "The everyday hit: a sharp, lopsided cross flare with one long ray along the blow round a white diamond core, then a cone of sparks and hot chips that fall and bounce.",
	tags = ["impact", "hit", "spark", "combat", "directional", "one-shot"],
	size = Vector2i(136, 80),
	origin = Vector2i(44, 64),
	duration = 0.5,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffe26b", "#fff3a6", "#ffffff"],
		height = 20,
		aim = 0.1,
		seed = 4,
	},
}

static func ray(p, x: float, y: float, a: float, L: float, w: float, C_: Array, from := 0.0) -> void:
	var c: float = M.cos(a)
	var s: float = M.sin(a)
	var d: float = from * L
	while d <= L:
		var u: float = d / L
		var hw: float = w * M.pow(1 - u, 1.6)
		var col: int = C.WHITE if u < 0.3 else (C_[5] if u < 0.62 else (C_[4] if u < 0.88 else C_[3]))
		p.px(x + c * d, y + s * d, col)
		if hw > 0.45:
			var o := 0.5
			while o <= hw:
				for e in [-o, o]:
					p.px(x + c * d - s * e, y + s * d + c * e, C_[5] if u < 0.3 and o < 1 else C_[4])
				o += 0.5
		d += 0.5

static func diamond(p, x: float, y: float, r: int, C_: Array) -> void:
	for dy in range(-r - 1, r + 2):
		for dx in range(-r - 1, r + 2):
			var m: int = absi(dx) + absi(dy)
			if m <= r:
				p.px(x + dx, y + dy, C.WHITE)
			elif m == r + 1:
				p.px(x + dx, y + dy, C_[3])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/hit-spark.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var C_: Array
	var R
	var X := 0.0
	var Y: float
	var A: float
	var ps
	var lights
	var rays := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		Y = -float(o.height)
		A = o.aim
		var floor := func(_x) -> float: return 0.0
		ps = SIM.Particles.new({ rng = R, ground = floor, sparks = [C_[6], C_[5], C_[4], C_[2]] })
		lights = SIM.Lights.new()
		var tilt: float = R.range(-0.08, 0.08)
		rays = [
			{ a = A + tilt, L = R.range(33, 37), w = 2.2 },
			{ a = A + PI + tilt, L = R.range(8, 10), w = 2.2 },
			{ a = A - PI / 2 + tilt, L = R.range(15, 18), w = 2.6 },
			{ a = A + PI / 2 + tilt, L = R.range(10, 12), w = 2.3 },
			{ a = A - PI / 4 + tilt, L = R.range(5, 7), w = 1 },
		]
		lights.add(X, Y, 38, C_[4], 0.35, 0.18)
		lights.add(X + M.cos(A) * 10, Y + M.sin(A) * 10, 22, C_[5], 0.45, 0.1)
		lights.add(X, -2, 26, C_[3], 0.22, 0.22)
		for i in 9:
			var a: float = A + R.range(-0.6, 0.6) - 0.15
			var v: float = R.range(170, 360)
			ps.spawn(SIM.P.SPARK, X + 1, Y, M.cos(a) * v, M.sin(a) * v - 40, R.range(0.25, 0.45), C.WHITE, 1, R.range(0.01, 0.03) if i > 6 else 0)
		for i in 6:
			var a: float = A + R.range(-1.1, 0.5) - 0.3
			var v: float = R.range(70, 170)
			ps.spawn(SIM.P.GRIT, X + 1, Y, M.cos(a) * v, M.sin(a) * v - R.range(30, 80), R.range(0.35, 0.45), R.pick([C_[5], C_[4], C_[4], C_[3]]), 1)

	func update(dt: float) -> void:
		t += dt
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		ps.draw(p)
		if t < 0.025:
			for r in rays:
				SELF.ray(p, X, Y, r.a, r.L, r.w, C_)
			SELF.diamond(p, X, Y, 4, C_)
		elif t < 0.058:
			for r in rays:
				SELF.ray(p, X, Y, r.a, r.L * 1.2, r.w * 0.55, C_, 0.12)
			SELF.diamond(p, X, Y, 3, C_)
		elif t < 0.092:
			var r: Dictionary = rays[0]
			SELF.ray(p, X, Y, r.a, r.L * 1.3, 0.6, [C_[0], C_[1], C_[2], C_[3], C_[3], C_[4]], 0.4)
		var pop: float = M.exp(-t / 0.045)
		if pop > 0.02:
			p.glow(X, Y, 22, C_[4], 0.3 * pop)
			p.glow(X, Y, 7, C.WHITE, 0.15 * pop)
			p.glow_line(X, Y, X + M.cos(A) * 26, Y + M.sin(A) * 26, 4, C_[5], 0.25 * pop)
		lights.draw(p)
