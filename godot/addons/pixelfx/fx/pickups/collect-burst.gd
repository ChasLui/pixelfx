const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Collect burst",
	desc = "The moment of pickup: a white flash and a cross of light, a thin ring snapping out ahead of a softer one, twinkles thrown wide on curving paths that brake, hang and wink out.",
	tags = ["pickup", "collect", "burst", "sparkle", "reward", "one-shot"],
	size = Vector2i(112, 108),
	origin = Vector2i(56, 94),
	duration = 1.35,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#1a0516", "#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"], seed = 3 },
}

const CY := -30.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/pickups/collect-burst.gd")
	const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var C8: Array
	var R
	var lights
	var stars: Array = []
	var motes: Array = []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C8 = LIB.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		lights = SIM.Lights.new()
		lights.add(0, SELF.CY, 36, C8[5], 0.85, 0.32)
		lights.add(0, SELF.CY, 14, C.WHITE, 0.75, 0.08)
		var i := 0
		while i < 14:
			var a: float = (i / 14.0) * M.TAU + R.range(-0.2, 0.2)
			var sp: float = R.range(145, 225) * (1.12 if i % 3 == 0 else 0.85)
			stars.append({ x = 0.0, y = SELF.CY, a = a, sp = sp, turn = (1.0 if i % 2 else -1.0) * R.range(2.5, 5), life = R.range(0.75, 1.15), age = 0.0, size = 2.6 if i % 3 == 0 else R.range(1.2, 2), tr = [], c = C.WHITE if i % 4 == 0 else (C8[6] if i % 2 else C8[5]), ph = R.range(0, M.TAU) })
			i += 1
		i = 0
		while i < 7:
			motes.append({ x = R.range(-8, 8), y = SELF.CY + R.range(-4, 6), vy = -R.range(12, 30), life = R.range(0.5, 0.9), d = R.range(0.05, 0.25), w = R.range(0, M.TAU) })
			i += 1

	func update(dt: float) -> void:
		t += dt
		for s in stars:
			if s.age > s.life:
				continue
			s.age += dt
			s.tr.insert(0, [s.x, s.y])
			if s.tr.size() > 4:
				s.tr.pop_back()
			s.a += s.turn * dt * maxf(0.0, 1.0 - s.age * 1.5)
			s.sp -= s.sp * 4.3 * dt
			s.x += M.cos(s.a) * s.sp * dt
			s.y += M.sin(s.a) * s.sp * dt + 6.0 * s.age * dt
			if s.y > -2.0:
				s.y = -2.0
				s.a = -absf(s.a)
				s.sp *= 0.5
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < 0.07:
			p.circle(0, SELF.CY, 5.5 * (1.0 - t / 0.07) + 1.0, C.WHITE)
		if t < 0.16:
			var k: float = 1.0 - t / 0.16
			var L: float = 26.0 * M.ease("outCubic", minf(1.0, t / 0.03 + 0.4)) * k
			for e in [[1.0, 0.0, 1.0], [-1.0, 0.0, 1.0], [0.0, 1.0, 0.6], [0.0, -1.0, 0.6]]:
				p.line(0.0, SELF.CY, e[0] * L * e[2], SELF.CY + e[1] * L * e[2], func(u: float, _v: float) -> int:
					return C.WHITE if u < 0.3 else (C8[6] if u < 0.65 else C8[5]), func(u: float, _v: float) -> float:
					return (1.0 if u < 0.5 else (1.0 - u) * 2.0) * (0.5 + k))
			p.glow(0.0, SELF.CY, 20.0 * k + 4.0, C8[5], 0.6 * k)
		var u1: float = t / 0.32
		if u1 < 1.0:
			var r: float = 3.0 + 23.0 * M.ease("outExpo", u1)
			p.ring(0.0, SELF.CY, r, 1.0, C.WHITE if u1 < 0.3 else C8[6], 1.3 - u1 * 1.2)
			p.glow_ring(0.0, SELF.CY, r, 4.0, C8[5], 0.4 * (1.0 - u1))
		var u2: float = (t - 0.04) / 0.5
		if u2 > 0.0 and u2 < 1.0:
			var r: float = 2.0 + 16.0 * M.ease("outCubic", u2)
			p.ring(0.0, SELF.CY, r, maxf(1.0, 2.6 * (1.0 - u2)), C8[5], 1.0 - u2)
		for s in stars:
			if s.age > s.life:
				continue
			var k: float = 1.0 - s.age / s.life
			var tw: float = 0.65 + 0.35 * M.sin(s.age * 26.0 + s.ph)
			var i := 0
			while i < s.tr.size():
				if i > 0:
					p.dot(s.tr[i][0], s.tr[i][1], C8[5] if i < 2 else C8[4], (1.0 - i / 4.0) * k * 1.4)
				i += 1
			if k < 0.3 and M.sin(s.age * 40.0 + s.ph) < 0.0:
				continue
			LIB.glint(p, s.x, s.y, M.jround(s.size * tw * minf(1.0, k * 2.5)), s.c, 0.45 * k)
		for m in motes:
			var a: float = t - m.d
			if a < 0.0 or a > m.life:
				continue
			var k: float = 1.0 - a / m.life
			var x: float = m.x + M.sin(a * 6.0 + m.w) * 1.5
			var y: float = m.y + m.vy * a
			p.dot(x, y, C8[6] if k > 0.5 else C8[5], k * 1.5)
			p.glow(x + 0.5, y + 0.5, 3.0, C8[5], 0.3 * k)
		lights.draw(p)
