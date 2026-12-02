const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Ricochet",
	desc = "A tracer streaks down onto the floor, glances off with a white-hot star and skips away at an angle, leaving a glowing skid while sparks skitter along the ground.",
	tags = ["impact", "ricochet", "bullet", "tracer", "sparks", "ground", "directional", "one-shot"],
	size = Vector2i(232, 84),
	origin = Vector2i(64, 60),
	duration = 1.1,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffe26b", "#fff3a6", "#ffffff"],
		stone = "#5b5079",
		seed = 8,
	},
}

const HIT := 0.05
const SPEED := 760.0
const IN := 0.32
const OUT := -0.21

static func tracer(p, hx: float, hy: float, a: float, L: float, C_: Array, k := 1.0) -> void:
	var c: float = M.cos(a)
	var s: float = M.sin(a)
	var d := 0.0
	while d <= L:
		var u: float = d / L
		p.dot(hx - c * d, hy - s * d, C.WHITE if u < 0.12 else (C_[5] if u < 0.45 else (C_[4] if u < 0.75 else C_[2])), 1.0 if u < 0.45 else k * (1.25 - u))
		d += 0.5
	p.glow(hx, hy, 9, C_[4], 0.6 * k)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/ricochet.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var st: Dictionary
	var R
	var D: float
	var ps
	var lights
	var sp: Array
	var t := 0.0
	var hit := false

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		st = LIB.stone(o.stone)
		R = RNG.Rng.new(o.seed)
		D = SELF.META.duration
		var floor := func(_x) -> float: return 0.0
		ps = SIM.Particles.new({ rng = R, ground = floor, sparks = [C_[6], C_[5], C_[4], C_[2]] })
		lights = SIM.Lights.new()
		sp = LIB.spikes(R, 9, SELF.OUT, { len = [6.0, 9.0], w = [1.4, 1.9], fwd = 2.6, back = 0.6 })
		for s in sp:
			if M.sin(s.a) > 0.2:
				s.len *= 0.3
			if absf(M.sin(s.a - SELF.OUT)) > 0.6:
				s.len *= 0.65

	func update(dt: float) -> void:
		t += dt
		if not hit and t >= SELF.HIT:
			hit = true
			lights.add(0, -2, 44, C_[4], 0.65, 0.25)
			lights.add(0, -1, 14, C.WHITE, 0.6, 0.06)
			for i in 18:
				var low: bool = i < 12
				var a: float = SELF.OUT + (R.range(-0.22, 0.12) if low else R.range(-0.7, 0.25))
				var v: float = R.range(260, 520) * (1.0 if low else 0.7)
				ps.spawn(SIM.P.SPARK, R.range(-1, 2), -1, M.cos(a) * v, M.sin(a) * v, R.range(0.15, 0.42) * (1.3 if low else 1.0), C.WHITE, 1, R.range(0, 0.05) if low else 0)
			for i in 7:
				var a: float = -PI / 2 + R.range(-0.2, 0.9)
				var v: float = R.range(60, 170)
				ps.spawn(SIM.P.GRIT, R.range(0, 4), -1, M.cos(a) * v, M.sin(a) * v, R.range(0.6, 0.95), R.pick([st.light, st.body, st.lip]), 2 if i < 2 else 1)
			for i in 4:
				ps.spawn(SIM.P.DUST, R.range(0, 8), -1, R.range(20, 70), -R.range(4, 16), R.range(0.25, 0.45), C.mix(st.dust, C.WHITE, R.range(0.1, 0.3)), R.range(1.2, 2))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		var u: float = t - SELF.HIT
		if u >= 0:
			var heat: float = M.pow(M.clamp(1 - u / 0.85), 1.2)
			var fade: float = 1 - M.smooth(D - 0.4, D - 0.05, t)
			var L: float = 12 * minf(1.0, u / 0.03)
			for x in range(-3, int(floor(L)) + 1):
				var q: float = (x + 3) / 15.0
				var h: float = heat * (1.15 - q * 0.6)
				p.dot(x, 0, C.WHITE if h > 0.8 else (C_[5] if h > 0.55 else (C_[4] if h > 0.35 else (C_[3] if h > 0.18 else (C_[2] if h > 0.08 else LIB.SOOT)))), fade)
				if x > -2 and x < L - 2 and (x & 1) == 0:
					p.dot(x, 1, C_[3] if h > 0.4 else LIB.SOOT, fade * 0.7)
			if heat > 0:
				p.glow_line(-3, 0, L, 0, 5, C_[3], 0.45 * heat)
		ps.draw(p, "back")

	func draw(p, _tt: float, _o: Dictionary) -> void:
		ps.draw(p, "front")
		if t < SELF.HIT:
			var d: float = (SELF.HIT - t) * SELF.SPEED
			SELF.tracer(p, -M.cos(SELF.IN) * d, -M.sin(SELF.IN) * d, SELF.IN, 22, C_)
		else:
			var u: float = t - SELF.HIT
			if u < 0.03:
				LIB.star(p, 0, -1, sp, 1, 1, [C_[2], C_[5], C_[4], C.WHITE], 1, 2)
			elif u < 0.06:
				LIB.star(p, 0, -1, sp, 1.25, 0.55, [C_[1], C_[4], C_[3], C_[5]], 1, 2)
			if u < 0.2:
				var head: float = 4 + u * SELF.SPEED
				var k: float = 1 - u / 0.2
				SELF.tracer(p, M.cos(SELF.OUT) * head, -1 + M.sin(SELF.OUT) * head, SELF.OUT, minf(head - 2, 18 + u * 200), C_, k)
			var g: float = (u - 0.02) / 0.2
			if g >= 0 and g < 1:
				var r: float = 5 + 12 * (1 - M.pow(1 - g, 3.0))
				var c: int = C_[5] if g < 0.3 else (C_[4] if g < 0.6 else C_[3])
				var n: int = int(ceil(r * PI * 1.3))
				for j in range(0, n + 1):
					var a: float = -PI + (float(j) / n) * PI
					p.dot(M.cos(a) * r, -1 + M.sin(a) * r, c, 1.15 - g)
			var pop: float = M.exp(-u / 0.045)
			if pop > 0.02:
				p.glow(0, -2, 22, C_[3], 0.75 * pop)
				p.glow(0, -1, 8, C.WHITE, 0.5 * pop)
		lights.draw(p)
