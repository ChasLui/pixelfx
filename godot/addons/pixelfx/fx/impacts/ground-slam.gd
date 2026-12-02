const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Ground slam",
	desc = "Something lands hard: the floor flashes and cracks, two crescent shock waves race out along it, a dust wave and a tall dust cloud rise, rocks erupt, bounce and settle.",
	tags = ["impact", "ground", "slam", "shockwave", "quake", "rocks", "dust", "one-shot"],
	size = Vector2i(288, 208),
	origin = Vector2i(144, 164),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#2a1712", "#5e2c1c", "#a4502a", "#e8893a", "#ffc764", "#fff0b4", "#ffffff"],
		stone = "#4a3f69",
		reach = 104,
		seed = 5,
	},
}

const WAVE := 0.6

static func crater(p, st: Dictionary, hot: float, C_: Array, k: float) -> void:
	for x in range(-12, 12):
		var q: float = absf(x + 0.5) / 12
		var dep: int = int(M.jround(2.6 * (1 - q * q)))
		if q < 0.84:
			for y in dep:
				p.dot(x, y, LIB.SOOT, k)
			p.dot(x, dep, C_[5] if hot > 0.5 else (C_[4] if hot > 0.2 else st.lip), k)
		else:
			p.dot(x, -1, st.light if q > 0.93 else st.lip, k)
			if q < 0.9:
				p.dot(x, -2, st.light, k * 0.8)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/ground-slam.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var st: Dictionary
	var REACH: float
	var R
	var D: float
	var ps
	var bits
	var lights
	var HOT := []
	var dustLit: int
	var cracks: Array
	var burst := []
	var embers := []
	var acc := [0.0, 0.0]
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		st = LIB.stone(o.stone)
		REACH = o.reach
		R = RNG.Rng.new(o.seed)
		D = SELF.META.duration
		var floor := func(_x) -> float: return 0.0
		ps = SIM.Particles.new({ rng = R, ground = floor, sparks = [C_[6], C_[5], C_[4], C_[3]] })
		bits = SIM.Bits.new({ ground = floor })
		lights = SIM.Lights.new()
		HOT = [C.WHITE, C_[5], C_[4], C_[3]]
		dustLit = C.mix(st.dust, C.WHITE, 0.2)
		cracks = LIB.makeCracks(R, 10, { len = [22.0, 58.0], dive = 0.55, maxY = 22.0, forks = 0.7, x0 = [2.0, 9.0] })
		burst = [
			{ a = -0.07, len = R.range(34, 40), w = 1.9 },
			{ a = PI + 0.07, len = R.range(34, 40), w = 1.9 },
			{ a = -0.42 + R.range(-0.08, 0.08), len = R.range(15, 20), w = 1.5 },
			{ a = -PI + 0.42 + R.range(-0.08, 0.08), len = R.range(15, 20), w = 1.5 },
			{ a = -PI / 2 + R.range(-0.15, 0.15), len = R.range(18, 24), w = 1.7 },
			{ a = -1.05 + R.range(-0.1, 0.1), len = R.range(10, 14), w = 1.2 },
			{ a = -PI + 1.05 + R.range(-0.1, 0.1), len = R.range(10, 14), w = 1.2 },
		]
		for c in cracks:
			for e in c.pts:
				if e[2] > 3 and e[2] < 32 and R.chance(0.25):
					embers.append({ x = e[0], y = e[1], d = e[2], life = R.range(0.8, 2.2), ph = R.range(0, M.TAU) })
		lights.add(0, -12, 96, C_[4], 0.6, 0.6)
		lights.add(0, -4, 50, C.WHITE, 0.9, 0.14)
		for i in 56:
			var low: bool = i < 14
			var s: int = R.sign_r()
			var a: float = (s * -1.0 * R.range(0.04, 0.6) if s > 0 else PI + R.range(0.04, 0.6)) if low else -PI / 2 + R.range(-1.15, 1.15)
			var sp: float = R.range(150, 380) if low else R.range(200, 500)
			ps.spawn(SIM.P.SPARK, R.range(-4, 4), -1, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.5) if low else R.range(0.25, 0.65), C.WHITE, 1, 0 if low else R.range(0, 0.05))
		for i in 20:
			var s2: int = 4 if i < 3 else R.int_r(1, 3)
			var a: float = -PI / 2 + R.range(-0.5, 0.5)
			var sp: float = R.range(110, 190) if s2 > 3 else R.range(170, 380) * (0.8 if s2 > 2 else 1.0)
			bits.add({
				kind = SIM.B.CHUNK,
				x = R.range(-7, 7),
				y = -2,
				vx = M.cos(a) * sp,
				vy = M.sin(a) * sp,
				g = 1,
				drag = 0.4,
				bounce = 0.38,
				life = R.range(1.9, 2.7),
				a = R.range(0, M.TAU),
				va = R.range(-14, 14),
				s = s2,
				pts = LIB.rockShape(R),
				pvy = 0,
			})
		for i in 110:
			var u: float = R.range(-1, 1)
			var a: float = -PI / 2 + u * 0.65
			var sp: float = R.range(110, 380) * (1 - 0.35 * absf(u))
			ps.spawn(SIM.P.GRIT, u * 6, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1, 2.2), R.pick([st.light, st.body, st.body, st.shade, st.shade, st.lip]), 2 if R.chance(0.35) else 1)
		for i in 28:
			var core: bool = i < 14
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, R.range(-5, 5) if core else s * R.range(4, 12), -R.range(2, 10), R.range(-12, 12) if core else s * R.range(14, 38), -R.range(50, 130) * (1.0 if core else R.range(0.3, 0.6)), R.range(1.9, 2.7), dustLit if R.chance(0.35) else st.dust, R.range(4.5, 9) if core else R.range(4, 7.5), R.range(0.02, 0.22), SIM.PF.BIG)
		for i in 10:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, s * R.range(2, 14), -R.range(2, 6), s * R.range(20, 70), -R.range(4, 20), R.range(1.4, 2.3), st.dust, R.range(6, 9), R.range(0, 0.08), SIM.PF.BIG)
		for i in 26:
			ps.spawn(SIM.P.FLAKE, R.range(-22, 22), -R.range(14, 80), R.range(-12, 12), R.range(-10, 4), R.range(1.2, 2), st.lip if R.chance(0.5) else dustLit, R.range(0.5, 1.2), R.range(0.25, 1))
		acc[0] = R.next()
		acc[1] = R.next()

	func front(tt: float) -> float:
		return 7 + (REACH - 7) * M.ease("outCubic", M.clamp((tt - 0.015) / SELF.WAVE))

	func heat(tt: float) -> float:
		return M.pow(M.clamp(1 - tt / 0.8), 1.4)

	func crest(u: float) -> Array:
		return [6 + 28 * M.pow(1 - u, 0.75), 1.5 + 5 * M.pow(1 - u, 0.9)]

	func ring_band(p, back: bool) -> void:
		var u: float = M.clamp((t - 0.015) / (SELF.WAVE + 0.1))
		if t < 0.015 or u >= 0.9:
			return
		var ramp: Array = [C_[3], C_[4], C_[5], C_[6]] if u < 0.35 else [st.body, st.light, C_[4], C_[5]]
		var keep := func(g: float) -> bool: return (M.sin(g) < 0) == back
		SIM.band(p, 0, 0.5, front(t) + 1, 0.16, maxf(1.0, 4 * M.pow(1 - u, 0.8)), 1.1 if u < 0.55 else (0.9 - u) / 0.35, ramp, keep, t < 0.09)

	func fronts(p) -> void:
		var u: float = M.clamp((t - 0.03) / (SELF.WAVE + 0.16))
		if t < 0.03 or u >= 1:
			return
		var fr: float = front(t)
		var cr: Array = crest(u)
		var h: float = cr[0]
		var w: float = cr[1]
		var k: float = 1.0 if u < 0.7 else (1 - u) / 0.3
		var cols: Array
		if u < 0.14:
			cols = [C.WHITE, C_[6], C_[5]]
		elif u < 0.34:
			cols = [C_[6], C_[5], C_[4]]
		elif u < 0.55:
			cols = [C_[5], C_[4], st.lip]
		else:
			cols = [st.lip, st.light, st.dust]
		for s in [-1, 1]:
			LIB.frontCrescent(p, s * fr, s, h, w, cols, k)
			p.glow(s * fr, -h * 0.3, 8 + h * 0.7, C_[4], 0.5 * (1 - u) * k)

	func update(dt: float) -> void:
		t += dt
		var u: float = M.clamp((t - 0.015) / SELF.WAVE)
		if u > 0 and u < 1:
			var fr: float = front(t)
			var h: float = crest(u)[0]
			for k in 2:
				var s: float = 1.0 if k else -1.0
				acc[k] += dt * 120.0 * (1 - u * 0.7)
				while acc[k] > 1.0:
					ps.spawn(SIM.P.SMOKE, s * (fr - R.range(1, 7)), -R.range(0.5, 3), s * R.range(15, 70) * (1 - u), -R.range(2, 12), R.range(1, 2.1), dustLit if R.chance(0.3) else st.dust, R.range(2.5, 6.5) * (1 - 0.4 * u), 0, SIM.PF.BIG)
					if R.chance(0.5):
						ps.spawn(SIM.P.DUST, s * (fr - R.range(0, 3)), -R.range(0.3, 0.9) * h, s * R.range(-15, 25), -R.range(8, 35), R.range(0.3, 0.6), dustLit if R.chance(0.5) else st.dust, R.range(1.2, 2.4))
					if R.chance(0.4):
						ps.spawn(SIM.P.GRIT, s * fr, -1, s * R.range(10, 60), -R.range(40, 140) * (1 - u), R.range(0.5, 1), R.pick([st.light, st.body, st.lip]), 1)
					if u < 0.45 and R.chance(0.2):
						ps.spawn(SIM.P.SPARK, s * fr, -1, s * R.range(60, 200), -R.range(30, 160), R.range(0.12, 0.3))
					acc[k] -= 1.0
		for b in bits.list:
			b.pvy = b.vy
		bits.update(dt)
		for b in bits.list:
			if b.pvy > 70 and b.vy <= 0:
				var n: int = 3 if b.pvy > 200 else 2
				for i in n:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(8, 35), -R.range(2, 16), R.range(0.3, 0.65), st.dust, R.range(1.3, 2.4) * (0.7 + b.s * 0.25))
				b.pvy = 0
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		var fade: float = 1 - M.smooth(D - 0.9, D - 0.15, t)
		var H: float = heat(t)
		if t > 0.02:
			SELF.crater(p, st, H, C_, fade)
		var grow := func(c) -> float: return c.len * M.ease("outCubic", M.clamp((t - c.t0) / 0.1))
		var hm := func(d: float) -> float: return H * M.clamp(1.2 - d / 40.0)
		LIB.drawCracks(p, cracks, grow, hm, HOT, LIB.SOOT, st.light, fade)
		for e in embers:
			var k: float = 1 - (t - 0.1) / e.life
			if t < 0.1 or k <= 0:
				continue
			var f: float = 0.6 + 0.4 * M.sin(t * 23 + e.ph)
			var col: int = C_[5] if k * f > 0.55 else (C_[4] if k * f > 0.25 else C_[3])
			p.px(e.x, e.y, col)
			p.glow(e.x, e.y, 4, C_[4], 0.35 * k * f)
		ring_band(p, true)
		ps.draw(p, "back")

	func draw(p, _tt: float, _o: Dictionary) -> void:
		ring_band(p, false)
		fronts(p)
		for b in bits.list:
			LIB.rock(p, b, st)
		ps.draw(p, "front")
		if t < 0.035:
			var ce := func(d: float, _ang: float) -> int: return C_[4] if d > 0.8 else (C_[6] if d > 0.5 else C.WHITE)
			p.ellipse(0, 0, 30, 4.5, ce)
			LIB.star(p, 0, -1, burst, 1, 1, [C_[4], C_[6], C.WHITE, C.WHITE])
		elif t < 0.07:
			LIB.star(p, 0, -1, burst, 1.25, 0.5, [C_[3], C_[5], C_[6], C.WHITE])
		if t < 0.14:
			p.glow_line(-80, 0, 80, 0, 10, C_[5], 0.55 * (1 - t / 0.14))
		var H: float = heat(t)
		if H > 0:
			p.glow(0, 1, 46, C_[4], 0.35 * H)
		lights.draw(p)
