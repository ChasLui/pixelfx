const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Bullet impact",
	desc = "A bullet hits a wall on the right: a hot half-star, sparks sprayed back in a cone, a puff of grit, chips that fall and bounce, a pock mark cooling to soot.",
	tags = ["impact", "bullet", "gun", "wall", "sparks", "debris", "directional", "one-shot"],
	size = Vector2i(152, 100),
	origin = Vector2i(116, 84),
	duration = 1.4,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffe26b", "#fff3a6", "#ffffff"],
		stone = "#5b5079",
		height = 24,
		seed = 6,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/bullet-impact.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var st: Dictionary
	var R
	var X := 0.0
	var Y: float
	var D: float
	var ps
	var lights
	var sp: Array
	var rim := []
	var cracks := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		st = LIB.stone(o.stone)
		R = RNG.Rng.new(o.seed)
		Y = -float(o.height)
		D = SELF.META.duration
		var floor := func(_x) -> float: return 0.0
		ps = SIM.Particles.new({ rng = R, ground = floor, sparks = [C_[6], C_[5], C_[4], C_[2]] })
		lights = SIM.Lights.new()
		var N: float = PI
		var IN: float = 0.08
		var B: float = PI - IN
		sp = LIB.spikes(R, 9, B, { len = [7.0, 10.5], w = [1.6, 2.1], fwd = 1.8, back = 0.4 })
		for s in sp:
			if M.cos(s.a - N) < -0.2:
				s.len *= 0.3
		for y in range(-2, 3):
			for x in range(0, 4):
				var d: float = sqrt(M.pow((x - 1) / 1.6, 2.0) + M.pow(float(y) / 2.1, 2.0)) + RNG.rand(x, y, o.seed) * 0.35
				if d < 0.75:
					rim.append([x, y, 0])
				elif d < 1.25:
					rim.append([x, y, 1])
		for i in 3:
			var a: float = R.range(-1.2, 1.2)
			var L: float = R.range(2, 4.5)
			cracks.append([M.cos(a) * 2.2 + 1, M.sin(a) * 2.2, M.cos(a) * (2.2 + L) + 1, M.sin(a) * (2.2 + L)])
		lights.add(X - 4, Y, 40, C_[4], 0.6, 0.22)
		lights.add(X - 2, Y, 14, C.WHITE, 0.6, 0.06)
		for i in 18:
			var a: float = B + R.range(-1, 1) * 0.8
			var v: float = R.range(170, 450)
			ps.spawn(SIM.P.SPARK, X - 1, Y, M.cos(a) * v, M.sin(a) * v - 30, R.range(0.12, 0.4), C.WHITE, 1, R.range(0.01, 0.04) if i > 13 else 0)
		for i in 8:
			var a: float = N + R.range(-0.8, 0.6)
			var v: float = R.range(60, 190)
			ps.spawn(SIM.P.GRIT, X - 1, Y + R.range(-1, 1), M.cos(a) * v, M.sin(a) * v - R.range(20, 70), R.range(0.9, 1.3), R.pick([st.light, st.body, st.body, st.lip]), 2 if i < 3 else 1)
		for i in 9:
			var a: float = N + R.range(-1.1, 1.1)
			var v: float = R.range(15, 60)
			ps.spawn(SIM.P.DUST, X - 2, Y + R.range(-1.5, 1.5), M.cos(a) * v, M.sin(a) * v, R.range(0.3, 0.55), st.dust if R.chance(0.5) else C.mix(st.dust, C.WHITE, 0.25), R.range(1.2, 2.3))
		ps.spawn(SIM.P.SMOKE, X - 4, Y, R.range(-10, -4), R.range(-16, -8), R.range(0.8, 1.2), st.dust, R.range(1.8, 2.4), 0.05)

	func update(dt: float) -> void:
		t += dt
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		ps.draw(p, "back")

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var heat: float = M.pow(M.clamp(1 - t / 0.9), 1.3)
		var fade: float = 1 - M.smooth(D - 0.45, D - 0.1, t)
		if fade > 0:
			for c in cracks:
				var col: int = C_[3] if heat > 0.5 else st.shade
				p.line(X + c[0], Y + c[1], X + c[2], Y + c[3], col, fade * (1.0 if heat > 0.5 else 0.85))
			for e in rim:
				var h: float = heat * (0.85 if e[2] else 1.15)
				var col2: int
				if e[2] == 0 and h < 0.75:
					col2 = LIB.SOOT
				elif h > 0.85:
					col2 = C.WHITE
				elif h > 0.6:
					col2 = C_[5]
				elif h > 0.4:
					col2 = C_[4]
				elif h > 0.22:
					col2 = C_[3]
				elif h > 0.1:
					col2 = C_[2]
				else:
					col2 = st.shade
				p.dot(X + e[0], Y + e[1], col2, fade)
			if heat > 0:
				p.glow(X + 1, Y, 6 + 6 * heat, C_[3], 0.5 * heat)
		var u: float = (t - 0.03) / 0.18
		if u >= 0 and u < 1:
			var r: float = 5 + 12 * M.ease("outCubic", u)
			var c: int = C_[5] if u < 0.3 else (C_[4] if u < 0.6 else C_[3])
			for j in int(ceil(r * M.TAU * 1.3)):
				var g: float = (float(j) / int(ceil(r * M.TAU * 1.3))) * M.TAU
				if M.cos(g - PI) > -0.25:
					p.dot(X + M.cos(g) * r, Y + M.sin(g) * r, c, 1.15 - u)
		ps.draw(p, "front")
		if t < 0.03:
			LIB.star(p, X, Y, sp, 1, 1, [C_[2], C_[5], C_[4], C.WHITE], 1, 2.2)
		elif t < 0.06:
			LIB.star(p, X, Y, sp, 1.25, 0.55, [C_[1], C_[4], C_[3], C_[5]], 1, 2.2)
		var pop: float = M.exp(-t / 0.045)
		if pop > 0.02:
			p.glow(X - 2, Y, 22, C_[3], 0.6 * pop)
			p.glow(X - 1, Y, 8, C.WHITE, 0.5 * pop)
			p.glow_line(X + 1, Y - 16, X + 1, Y + 16, 4, C_[4], 0.4 * pop)
		lights.draw(p)
