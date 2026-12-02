const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Dirt explosion",
	desc = "A buried charge goes off: a flash under the floor, a V of dirt clods and grit thrown high, a brown dust plume that billows and settles, and a crater left behind.",
	tags = ["explosion", "dirt", "earth", "dust", "debris", "ground", "one-shot"],
	size = Vector2i(260, 240),
	origin = Vector2i(130, 206),
	duration = 3.6,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1c1610", "#33281c", "#4f3f2c", "#6e5a40", "#927a58", "#b89f78", "#dcc8a2"],
		fire = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		seed = 3,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/dirt-explosion.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	var E: Array
	var F: Array
	var R
	var X0: float
	var X1: float
	var Y0: float
	var Y1: float
	var clod: Dictionary
	var DUST: int
	var SOIL: int
	var DARK: int
	var ps
	var lights
	var clods
	var t := 0.0

	func _init(o: Dictionary) -> void:
		E = CL.fit(o.palette, 7)
		F = CL.fit(o.fire, 8)
		R = RNG.Rng.new(o.seed)
		X0 = -SELF.META.origin[0] + 3
		X1 = SELF.META.size[0] - SELF.META.origin[0] - 3
		Y0 = -SELF.META.origin[1] + 3
		Y1 = SELF.META.size[1] - SELF.META.origin[1] - 3
		clod = { light = E[5], body = E[3], shade = E[2] }
		DUST = CL.mix(E[4], CL.rgb(150, 140, 150), 0.2)
		SOIL = CL.mix(E[3], CL.rgb(90, 80, 90), 0.2)
		DARK = CL.mix(E[2], CL.rgb(60, 52, 60), 0.3)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[6], F[5], F[3], F[2]] })
		lights = SIM.Lights.new()
		clods = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights.add(0, -10, 56, F[4], 0.7, 0.22)
		lights.add(0, -4, 26, CL.WHITE, 0.6, 0.06)
		for i in 14:
			var a: float = -PI / 2.0 + R.range(-0.7, 0.7)
			var sp: float = R.range(160.0, 320.0)
			ps.spawn(SIM.P.SPARK, 0, -2, M.cos(a) * sp, M.sin(a) * sp, R.range(0.15, 0.35))
		for i in 300:
			var side: int = R.sign_r()
			var a: float = -PI / 2.0 + side * R.range(0.05, 0.62)
			var sp: float = R.range(150.0, 470.0) * (1.0 - 0.3 * absf(a + PI / 2.0))
			ps.spawn(SIM.P.GRIT, R.range(-4.0, 4.0), -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1.2, 2.2), R.pick([E[1], E[2], E[2], E[3], E[3], E[4], E[5]]), 2.0 if R.chance(0.45) else 1.0, R.range(0.0, 0.06))
		for i in 30:
			var side: int = R.sign_r()
			var a: float = -PI / 2.0 + side * R.range(0.1, 0.6)
			var sp: float = R.range(200.0, 430.0)
			clods.add({ kind = SIM.B.CHUNK, x = R.range(-5.0, 5.0), y = -2.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 1, drag = 0.35, bounce = 0.25, life = R.range(2.2, 3.0), a = R.range(0.0, M.TAU), va = R.range(-12.0, 12.0), s = R.range(2.6, 3.8) if i < 12 else R.range(1.4, 2.4) })
		for i in 22:
			ps.spawn(SIM.P.SMOKE, R.range(-7.0, 7.0), -R.range(2.0, 12.0), R.range(-25.0, 25.0), -R.range(70.0, 180.0), R.range(1.8, 2.6), SOIL if R.chance(0.6) else DUST, R.range(9.0, 14.0), R.range(0.0, 0.14), SIM.PF.BIG)
		for i in 14:
			var side: int = R.sign_r()
			var a: float = -PI / 2.0 + side * R.range(0.35, 0.6)
			var sp: float = R.range(110.0, 210.0)
			ps.spawn(SIM.P.SMOKE, side * R.range(2.0, 8.0), -R.range(2.0, 8.0), M.cos(a) * sp, M.sin(a) * sp, R.range(1.6, 2.4), SOIL if R.chance(0.5) else DUST, R.range(8.0, 12.0), R.range(0.02, 0.1), SIM.PF.BIG)
		for i in 16:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, s * R.range(4.0, 16.0), -R.range(1.0, 5.0), s * R.range(70.0, 200.0), -R.range(2.0, 12.0), R.range(1.4, 2.2), DUST, R.range(6.0, 9.0), R.range(0.02, 0.1), SIM.PF.BIG)
		for i in 8:
			ps.spawn(SIM.P.SMOKE, R.range(-8.0, 8.0), -R.range(2.0, 8.0), R.range(-40.0, 40.0), -R.range(40.0, 110.0), R.range(1.2, 1.8), DARK, R.range(6.0, 9.0), R.range(0.0, 0.05))

	func update(dt: float) -> void:
		t += dt
		for b in clods.list:
			b.pvy = b.vy
		clods.update(dt)
		for i in range(clods.list.size() - 1, -1, -1):
			var b: Dictionary = clods.list[i]
			if b.x < X0 + 4 or b.x > X1 - 4:
				clods.list.remove_at(i)
				continue
			var landed: bool = (b.pvy > 0 and b.vy <= 0) or (b.rest and not b.get("thud", false))
			if not landed or b.pvy < 80:
				if b.rest:
					b.thud = true
				continue
			b.thud = b.rest
			for j in 2 + int(M.jround(b.s)):
				ps.spawn(SIM.P.DUST, b.x + R.range(-2.0, 2.0), -0.5, R.sign_r() * R.range(15.0, 55.0), -R.range(4.0, 22.0), R.range(0.35, 0.7), DUST, R.range(1.6, 1.2 + b.s))
			for j in int(M.jround(b.s * 3.0)):
				ps.spawn(SIM.P.GRIT, b.x, -1, R.range(-70.0, 70.0), -R.range(40.0, 140.0), R.range(0.8, 1.4), R.pick([E[2], E[3], E[4]]), 1.0)
			if b.s > 2.2 and b.pvy > 200:
				b.s *= 0.6
		ps.update(dt)
		LIB.cull(ps, X0, Y0, X1, Y1)
		LIB.fade_edges(ps, X0, X1, 24.0, Y1)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		LIB.crater(p, E, 0, 28.0, M.ease("outCubic", minf(1.0, t / 0.12)), 1.0 - M.smooth(SELF.META.duration - 0.7, SELF.META.duration - 0.1, t))
		var k: float = t / 0.45
		if k < 1.0:
			SIM.band(p, 0, 0.5, 90.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 3.0 * (1.0 - k)), 1.1 - k, [E[2], E[4], E[5], E[6]], func(g: float) -> bool: return M.sin(g) < 0.0)
		LIB.draw_dirt(p, ps, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var k: float = t / 0.45
		if k < 1.0:
			SIM.band(p, 0, 0.5, 90.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 3.0 * (1.0 - k)), 1.1 - k, [E[2], E[4], E[5], E[6]], func(g: float) -> bool: return M.sin(g) >= 0.0)
		if t < 0.09:
			LIB.dome(p, F, 0, 15.0 * (1.0 - t * 3.0), 1.0 - t / 0.09)
		for b in clods.list:
			LIB.rock(p, b, clod, F)
		LIB.draw_dirt(p, ps, "front")
		LIB.pool(p, 0, 1, 60.0, 10.0, F[3], 0.5 * maxf(0.0, 1.0 - t / 0.3))
		lights.draw(p)
