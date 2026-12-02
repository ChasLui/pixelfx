extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Boulder",
	desc = "A spinning boulder arcs right shedding dust and pebbles, smashes into the floor in a white flash and bursts into tumbling chunks, gravel and rolling dust.",
	tags = ["nature", "earth", "rock", "projectile", "impact", "directional", "one-shot"],
	size = Vector2i(264, 120),
	origin = Vector2i(40, 104),
	duration = 2.3,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#100e12", "#1e1a22", "#302a36", "#463e4c", "#5e5464", "#7c7080", "#a0949e", "#cec4c8"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		size = 11,
		seed = 11,
	},
}

const X0 := 6.0
const Y0 := -26.0
const VX := 220.0
const VY := -170.0
const G := 860.0
const GOLD := "#ffd27a"

static func surface(p, x: float, y: float, r: float, a: float, S: Array, M: Array) -> void:
	var c := MATH.cos(a)
	var s := MATH.sin(a)
	for uv in [[0.42, 0.12], [-0.3, 0.38]]:
		var px: float = x + (uv[0] * c - uv[1] * s) * r
		var py: float = y + (uv[0] * s + uv[1] * c) * r
		p.px(px, py, S[3])
	for k in 9:
		var g := 3.6 + (float(k) / 8.0) * 1.3
		var rr := 0.78 if k % 3 == 1 else 0.92
		var px: float = x + (MATH.cos(g) * rr * c - MATH.sin(g) * rr * s) * r
		var py: float = y + (MATH.cos(g) * rr * s + MATH.sin(g) * rr * c) * r
		p.px(px, py, M[0 if k % 3 == 1 else (2 if py < y else 1)])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/boulder.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var S: Array
	var DUST: int
	var DUST2: int
	var MOSSC: Array
	var R
	var RAD: float
	var ps
	var bits
	var lights
	var shape: Array
	var t_hit: float
	var x_hit: float
	var t := 0.0
	var hit := false
	var thrown := false

	func _init(o: Dictionary) -> void:
		S = COLOR.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		RAD = o.size
		DUST = COLOR.mix(S[6], COLOR.hex("#9a8f86"), 0.4)
		DUST2 = COLOR.mix(S[5], COLOR.hex("#7a7068"), 0.35)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		MOSSC = [COLOR.hex("#1f3a1e"), COLOR.hex("#3f7a2c"), COLOR.hex("#7cb83a")]
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		shape = LIB.stone_shape(R, 8)
		t_hit = (-VY + sqrt(VY * VY - 2.0 * G * (Y0 + RAD * 0.8))) / G
		x_hit = X0 + VX * t_hit

	func at(tt: float) -> Array:
		return [X0 + VX * tt, Y0 + VY * tt + 0.5 * G * tt * tt]

	func rock(b: Dictionary) -> void:
		var m := b.duplicate()
		m.pts = LIB.stone_shape(R)
		bits.add(m)

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		if not thrown:
			thrown = true
			for i in 6:
				ps.spawn(SIM.P.DUST, X0 - R.range(0, 6), Y0 + R.range(-4, 4), -R.range(20, 70), R.range(-20, 20), R.range(0.4, 0.7), DUST, R.range(2.5, 4.5))
			lights.add(X0, Y0, 30, COLOR.WHITE, 0.3, 0.1)
		if t < t_hit:
			var xy := at(t)
			var x: float = xy[0]
			var y: float = xy[1]
			if R.chance(0.5 * f):
				ps.spawn(SIM.P.DUST, x - R.range(2, 6), y + R.range(-4, 4), -R.range(10, 40), R.range(-10, 10), R.range(0.3, 0.6), DUST, R.range(2, 3.5))
			if R.chance(0.12 * f):
				ps.spawn(SIM.P.GRIT, x + R.range(-4, 4), y + R.range(-2, 4), VX * 0.3, R.range(-40, 20), R.range(0.6, 0.9), R.pick([S[5], S[4]]), 2 if R.chance(0.3) else 1)
		if not hit and t >= t_hit:
			hit = true
			var x := x_hit
			var y := -RAD * 0.6
			lights.add(x, y, 36, COLOR.WHITE, 0.75, 0.1)
			lights.add(x, y, 60, COLOR.hex("#ffb060"), 0.45, 0.5)
			for i in 9:
				var a: float = -PI / 2.0 + R.range(-1.2, 1.1)
				var sp: float = R.range(100, 240)
				rock({ kind = SIM.B.CHUNK, x = x + R.range(-5, 5), y = y + R.range(-5, 5), vx = MATH.cos(a) * sp + 30, vy = MATH.sin(a) * sp, g = 1, drag = 0.7, bounce = 0.35, life = R.range(1.3, 1.7), a = R.range(0, MATH.TAU), va = R.range(-14, 14), s = R.range(2.8, 5.2) })
			for i in 14:
				var a: float = -PI / 2.0 + R.range(-1.4, 1.4)
				var sp: float = R.range(120, 280)
				rock({ kind = SIM.B.CHUNK, x = x + R.range(-4, 4), y = y, vx = MATH.cos(a) * sp + 25, vy = MATH.sin(a) * sp, g = 1, drag = 0.8, bounce = 0.3, life = R.range(1.1, 1.5), a = R.range(0, MATH.TAU), va = R.range(-18, 18), s = R.range(1.4, 2.6) })
			for i in 60:
				var u: float = R.range(-1, 1)
				var a: float = -PI / 2.0 + u * 1.1
				var sp: float = R.range(80, 300) * (1.0 - 0.3 * absf(u))
				ps.spawn(SIM.P.GRIT, x + u * 6, -1, MATH.cos(a) * sp + 30, MATH.sin(a) * sp, R.range(1, 1.8), R.pick([S[6], S[5], S[4], S[4], S[3]]), 2 if R.chance(0.4) else 1)
			for i in 12:
				var a: float = -PI / 2.0 + R.range(-1.3, 1.3)
				var sp: float = R.range(150, 380)
				ps.spawn(SIM.P.SPARK, x, y, MATH.cos(a) * sp + 40, MATH.sin(a) * sp, R.range(0.15, 0.4))
			for i in 14:
				var sd: int = R.sign_r()
				ps.spawn(SIM.P.SMOKE, x + sd * R.range(2, 10), -R.range(1, 5), sd * R.range(40, 140) + 10, -R.range(4, 20), R.range(1.1, 1.8), DUST if R.chance(0.5) else DUST2, R.range(4.5, 8), R.range(0, 0.05), SIM.PF.BIG)
			for i in 6:
				ps.spawn(SIM.P.SMOKE, x + R.range(-6, 6), -R.range(4, 14), R.range(-15, 25), -R.range(30, 80), R.range(1.2, 1.8), DUST, R.range(6, 9), R.range(0, 0.1), SIM.PF.BIG)
			for i in 3:
				ps.spawn(SIM.P.STAR, x + R.range(-8, 8), y + R.range(-10, 4), 0, -4, R.range(0.2, 0.4), S[7], R.range(1, 2))
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 2:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(8, 35), -R.range(2, 12), minf(R.range(0.3, 0.6), SELF.META.duration - 0.05 - t), DUST2, R.range(1.3, 2.6))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var e := t - t_hit
		if e > 0.0:
			var fade := 1.0 - MATH.smooth(SELF.META.duration - 0.6, SELF.META.duration - 0.15, t)
			var w := 10.0 * minf(1.0, e / 0.05)
			for x in range(int(floor(-w)), int(w) + 1):
				var d := absf(x) / w
				p.dot(x_hit + x, 0, S[0] if d < 0.6 else S[1], fade)
				if d < 0.5:
					p.dot(x_hit + x, 1, S[1], fade * 0.8)
			for sd in [-1, 1]:
				for k in 4:
					p.dot(x_hit + sd * (w + 2 + k * 3), 1 if (k & 1) != 0 else 0, S[1], fade * (1.0 - k / 4.0))
			var k := e / 0.45
			if k < 1.0:
				SIM.band(p, x_hit, 0.5, 46.0 * MATH.ease("outCubic", k), 0.18, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [S[4], S[6], COLOR.hex(SELF.GOLD), COLOR.WHITE], func(g: float) -> bool: return MATH.sin(g) < 0.0)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < t_hit:
			var xy := at(t)
			var x: float = xy[0]
			var y: float = xy[1]
			var sp := sqrt(VX * VX + MATH.pow(VY + G * t, 2))
			var ux := VX / sp
			var uy := (VY + G * t) / sp
			for i in 4:
				var off := (i - 1.5) * RAD * 0.55
				var nx := -uy * off
				var ny := ux * off
				var L := 10.0 + (i % 2) * 6.0
				p.line(x - ux * (RAD + 2) + nx, y - uy * (RAD + 2) + ny, x - ux * (RAD + 2 + L) + nx, y - uy * (RAD + 2 + L) + ny, S[5] if (i % 2) != 0 else S[6], 0.8)
			LIB.draw_rock(p, x, y, RAD, t * 13.0, shape, S)
			SELF.surface(p, x, y, RAD * 0.8, t * 13.0, S, MOSSC)
			p.glow(x, y, RAD * 2.0, S[6], 0.12)
		var e := t - t_hit
		if e >= 0.0 and e < 0.07:
			LIB.draw_rock(p, x_hit, -RAD * 0.8, RAD, t_hit * 13.0, shape, S, 1.0, true)
			SIM.sparkle(p, x_hit, -RAD * 0.6, 12.0 * (1.0 - e / 0.07), COLOR.WHITE, COLOR.hex(SELF.GOLD), 0.6)
		if e >= 0.0 and e < 0.14:
			var k := e / 0.14
			for i in 9:
				var a: float = -PI + (float(i) / 8.0) * PI
				var r0 := RAD + 4.0 + 16.0 * k
				var r1 := r0 + 8.0 * (1.0 - k)
				p.line(x_hit + MATH.cos(a) * r0, -RAD * 0.6 + MATH.sin(a) * r0, x_hit + MATH.cos(a) * r1, -RAD * 0.6 + MATH.sin(a) * r1, COLOR.WHITE if k < 0.5 else S[6])
		if e > 0.0:
			var k := e / 0.45
			if k < 1.0:
				SIM.band(p, x_hit, 0.5, 46.0 * MATH.ease("outCubic", k), 0.18, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [S[4], S[6], COLOR.hex(SELF.GOLD), COLOR.WHITE], func(g: float) -> bool: return MATH.sin(g) >= 0.0)
		for b in bits.list:
			LIB.draw_rock(p, b.x, b.y, b.s, b.a, b.pts, S, minf(1.0, b.life / 0.4))
		ps.draw(p, "front")
		lights.draw(p)
