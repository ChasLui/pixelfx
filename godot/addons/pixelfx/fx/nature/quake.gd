extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Quake",
	desc = "The ground jolts three times: a rift tears out along the floor glowing deep inside, slabs of floor heave up and drop back askew, pebbles hop and dust bursts out of the split.",
	tags = ["nature", "earth", "quake", "rift", "aoe", "ground", "one-shot"],
	size = Vector2i(288, 104),
	origin = Vector2i(144, 88),
	duration = 3.1,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0e0c14", "#1a1724", "#211d2d", "#2b2639", "#3a3450", "#4a4263", "#6a6088", "#8e86a8"],
		glow = ["#4a1a0c", "#a8401a", "#ff8a2a", "#ffd27a", "#fff4d0"],
		reach = 118,
		seed = 12,
	},
}

const JOLTS := [0.06, 0.5, 0.92]
const CLOSE := 2.2

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/quake.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var S: Array
	var G: Array
	var DUST: int
	var DUST2: int
	var REACH: float
	var R
	var ps
	var bits
	var lights
	var rift := []
	var slabs := []
	var t := 0.0
	var j := 0

	func _init(o: Dictionary) -> void:
		S = COLOR.fit(o.palette, 8)
		G = COLOR.fit(o.glow, 5)
		R = RNG.Rng.new(o.seed)
		REACH = o.reach
		DUST = COLOR.mix(S[6], COLOR.hex("#8c8494"), 0.4)
		DUST2 = COLOR.mix(S[5], COLOR.hex("#6c6474"), 0.35)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [G[4], G[3], G[2], G[1]] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		var x := -REACH
		while x <= REACH:
			rift.append([x, R.int_r(0, 2)])
			x += R.range(2.5, 5)
		var sx := -REACH + 8.0
		while sx < REACH - 6.0:
			slabs.append({ x = sx + R.range(-2, 2), y = 0.0, vy = 0.0, a = 0.0, va = 0.0, rest = true, s = R.range(4.5, 6), side = R.sign_r(), pts = [[-1, -0.38], [1, -0.42], [1.02, 0.4], [-0.98, 0.38]] })
			sx += R.range(12, 17)

	func open() -> float:
		return MATH.ease("outCubic", MATH.clamp((t - JOLTS[0]) / 0.45)) * REACH * (0.55 + 0.45 * MATH.smooth(JOLTS[1], JOLTS[1] + 0.3, t))

	func gap(x: float) -> float:
		return (1.0 - MATH.smooth(CLOSE, CLOSE + 0.5, t)) * (1.0 + 2.6 * (1.0 - absf(x) / REACH)) * (0.6 + 0.4 * MATH.smooth(JOLTS[1], JOLTS[2] + 0.2, t))

	func heat() -> float:
		return MATH.smooth(0, 0.3, t) * (1.0 - MATH.smooth(1.4, CLOSE + 0.3, t)) * (0.8 + 0.2 * MATH.sin(t * 17.0))

	func shake() -> float:
		var s := 0.0
		for i in JOLTS.size():
			var tj: float = JOLTS[i]
			if t > tj:
				s += MATH.exp(-(t - tj) * 9.0) * MATH.sin((t - tj) * 80.0) * (1.6 - i * 0.3)
		return s

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		while j < JOLTS.size() and t >= JOLTS[j]:
			var k := 1.0 - j * 0.2
			var L := open() + 10.0
			j += 1
			lights.add(0, -2, 60, G[2], 0.5 * k, 0.5)
			lights.add(0, -2, 26, COLOR.WHITE, 0.4 * k, 0.07)
			for s in slabs:
				var d := absf(s.x) / REACH
				if absf(s.x) > L:
					continue
				if R.chance(0.25 + d * 0.3):
					continue
				s.rest = false
				s.vy = -R.range(70, 170) * k * (1.0 - d * 0.5)
				s.va = s.side * R.range(3, 8)
			var i := 0.0
			while i < 70.0 * k:
				var x: float = R.range(-L, L)
				var a: float = -PI / 2.0 + R.range(-0.6, 0.6)
				var sp: float = R.range(40, 200) * k
				ps.spawn(SIM.P.GRIT, x, -1, MATH.cos(a) * sp, MATH.sin(a) * sp, R.range(0.6, 1.2), R.pick([S[7], S[6], S[5], S[4]]), 2 if R.chance(0.35) else 1)
				i += 1.0
			i = 0.0
			while i < 8.0 * k:
				var x: float = R.range(-L, L) * 0.8
				var a: float = -PI / 2.0 + R.range(-0.9, 0.9)
				var sp: float = R.range(100, 230) * k
				bits.add({ kind = SIM.B.CHUNK, x = x, y = -2, vx = MATH.cos(a) * sp, vy = MATH.sin(a) * sp, g = 1, drag = 0.5, bounce = 0.3, life = minf(R.range(1.1, 1.6), SELF.META.duration - 0.1 - t), a = R.range(0, MATH.TAU), va = R.range(-14, 14), s = R.range(1.6, 3.2), pts = LIB.stone_shape(R) })
				i += 1.0
			i = 0.0
			while i < 14.0 * k:
				var x: float = R.range(-L, L) * 0.9
				ps.spawn(SIM.P.SMOKE, x, -R.range(1, 4), R.range(-40, 40), -R.range(15, 55) * k, R.range(1, 1.7), DUST if R.chance(0.5) else DUST2, R.range(4, 7) * k, R.range(0, 0.15), SIM.PF.BIG)
				i += 1.0
			i = 0.0
			while i < 10.0 * k:
				var x: float = R.range(-L, L) * 0.7
				var a: float = -PI / 2.0 + R.range(-1, 1)
				var sp: float = R.range(120, 300)
				ps.spawn(SIM.P.SPARK, x, -1, MATH.cos(a) * sp, MATH.sin(a) * sp, R.range(0.12, 0.3))
				i += 1.0
		if t > JOLTS[0] and t < CLOSE and R.chance(0.3 * f):
			var x: float = R.range(-1, 1) * open()
			ps.spawn(SIM.P.GRIT, x, -1, R.range(-20, 20), -R.range(20, 70), R.range(0.5, 0.8), R.pick([S[6], S[5]]), 1)
			if R.chance(0.3):
				ps.spawn(SIM.P.EMBER, x, -1, R.range(-10, 10), -R.range(20, 45), minf(R.range(0.6, 1.2), SELF.META.duration - 0.1 - t), G[3], 1)
			if R.chance(0.25):
				ps.spawn(SIM.P.DUST, x, -1, R.range(-15, 15), -R.range(4, 14), R.range(0.5, 0.8), DUST2, R.range(2, 3.5))
		for s in slabs:
			if s.rest:
				continue
			s.vy += 950.0 * dt
			s.y += s.vy * dt
			s.a += s.va * dt
			if s.y >= 0.0 and s.vy > 0.0:
				s.y = 0.0
				s.a = MATH.clamp(s.a, -0.45, 0.45)
				if s.vy > 160.0:
					s.vy *= -0.25
					s.va *= -0.4
				else:
					s.rest = true
					for i in 3:
						ps.spawn(SIM.P.DUST, s.x + R.range(-5, 5), -0.5, R.sign_r() * R.range(10, 40), -R.range(2, 12), R.range(0.4, 0.7), DUST2, R.range(1.5, 3))
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				ps.spawn(SIM.P.DUST, b.x, -0.5, R.sign_r() * R.range(8, 30), -R.range(2, 10), minf(R.range(0.3, 0.6), SELF.META.duration - 0.1 - t), DUST2, R.range(1.3, 2.4))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var L := open()
		var hk := heat()
		var jx := shake()
		var fade := 1.0 - MATH.smooth(CLOSE + 0.3, CLOSE + 0.7, t)
		if t > JOLTS[0]:
			for i in range(1, rift.size()):
				var x0: float = rift[i - 1][0]
				var d0: int = rift[i - 1][1]
				var x1: float = rift[i][0]
				var d1: int = rift[i][1]
				if absf(x0) > L:
					continue
				var x := int(ceil(x0))
				while x < x1:
					var u := (x - x0) / (x1 - x0)
					var d := int(MATH.jround(d0 + (d1 - d0) * u))
					var w := gap(x)
					var X := x + jx
					if w < 0.4:
						p.dot(X, d, S[1], fade)
						x += 1
						continue
					p.dot(X, d - 1, S[6], fade)
					var deep := RNG.rand(int(floor(x / 3.0)), 41) + (w - 1.5) * 0.35
					var hot := hk * MATH.clamp(deep - 0.35) * 1.6
					var y := 0
					while y < w:
						var c: int
						if y > w / 2.0 - 1.0 and hot > 0.25:
							c = G[3] if hot > 0.9 and RNG.rand(x, int(floor(t * 12.0))) < 0.6 else G[2]
						elif y > w / 2.0 - 1.0 and hot > 0.08:
							c = G[1]
						else:
							c = S[0]
						p.dot(X, d + y, c, fade)
						y += 1
					p.dot(X, d + int(ceil(w)), S[2], fade)
					x += 1
				if i % 3 == 0 and hk > 0.0:
					p.glow(x1 + jx, d1 + 1, 9, G[2], 0.35 * hk * (1.0 - absf(x1) / (REACH * 1.2)))
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var jx := shake()
		var sink := MATH.smooth(CLOSE, CLOSE + 0.6, t)
		for s in slabs:
			if not (s.rest and s.a == 0.0 and s.y == 0.0) and sink < 1.0:
				LIB.draw_rock(p, s.x + jx, s.y - 1.5 + sink * 4.0, s.s, s.a, s.pts, S, 1.0 - sink)
		for b in bits.list:
			LIB.draw_rock(p, b.x, b.y, b.s, b.a, b.pts, S, minf(1.0, b.life / 0.4))
		ps.draw(p, "front")
		lights.draw(p)
