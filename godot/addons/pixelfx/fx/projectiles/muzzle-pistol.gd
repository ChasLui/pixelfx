const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Pistol shot",
	desc = "One pistol shot from a muzzle `height` px above the floor (the origin): a spiky white-cored flash, sparks, a curl of smoke hooking up and back, a casing that bounces and settles.",
	tags = ["projectile", "muzzle", "gun", "pistol", "flash", "smoke", "casing", "directional", "one-shot"],
	size = Vector2i(96, 72),
	origin = Vector2i(44, 66),
	duration = 1.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		brass = ["#4a2e10", "#8c5c1c", "#d9a441", "#ffe39a"],
		smoke = ["#26222e", "#3b3644", "#544e5e", "#6f6979", "#8c8596", "#aca5b5", "#cbc4d2"],
		height = 26,
		seed = 3,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/projectiles/muzzle-pistol.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

	const F1 := 1.0 / 30.0

	var F: Array
	var B: Array
	var SM: Array
	var H: float
	var MY: float
	var R
	var ps
	var smoke
	var shapeSeed
	var tilt: float
	var shell: Dictionary
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 9)
		B = CL.fit(o.brass, 4)
		SM = CL.fit(o.smoke, 7)
		H = o.height
		MY = -H
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [F[7], F[6], F[4], F[3]] })
		smoke = LIB.Smoke.new(R)
		shapeSeed = R.int_r(0, 1e6)
		tilt = R.range(-0.05, 0.05)
		for i in 6:
			var a: float = R.range(-0.3, 0.3)
			var sp: float = R.range(180, 400)
			ps.spawn(SIM.P.SPARK, 3, MY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.06, 0.16))
		for i in 5:
			var a: float = R.range(-0.35, 0.25)
			var sp: float = R.range(60, 160)
			ps.spawn(SIM.P.EMBER, 3, MY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.5), F[5])
		for i in 3:
			smoke.add({ x = 3, y = MY, vx = R.range(70, 120), vy = R.range(-12, 6), r0 = 1.6, r1 = R.range(4.5, 6), life = R.range(0.8, 1.05), a = 0.55, drag = 3.5, rise = 10, warm = 0.9, delay = i * 0.012 })
		for i in 14:
			var k: float = i / 13.0
			smoke.add({ x = 2, y = MY, vx = 115 - 75 * k + R.range(-12, 12), vy = -6 - 10 * k + R.range(-5, 5), r0 = 1.4, r1 = (3.6 + k * 2.6) * R.range(0.75, 1.25), life = 1.15 + k * 0.3, a = 0.62, b = R.range(0.85, 1), drag = 2.2, rise = 6, curl = -4.4 + k * 1.8 + R.range(-0.5, 0.5), grow = 1.6, warm = 0.7, delay = 0.02 + i * 0.022 })
		smoke.add({ x = -7, y = MY - 2, vx = -6, vy = -18, r0 = 1.2, r1 = 4, life = 1.05, a = 0.4, rise = 8, delay = 0.03 })
		shell = { vx = -R.range(25, 45), vy = -R.range(95, 130), va = R.sign_r() * R.range(22, 32), a0 = R.range(0, 6.28) }

	func update(dt: float) -> void:
		t += dt
		ps.update(dt)
		smoke.update(dt)

	func draw(p, _t: float, o: Dictionary) -> void:
		var pop := M.exp(-(t + 0.008) / 0.035)
		var list: Array = smoke.puffs()
		for q in list:
			q.w *= 0.4 + pop
		LIB.cloud(p, list, SM, [SM[0], CL.mix(F[1], SM[1], 0.5), CL.mix(F[2], SM[2], 0.4), F[3], F[4], F[5], F[7]], { dens = 1.5, max = 0.8, lit = 1.4 })
		if t < SELF.META.duration:
			LIB.draw_casing(p, LIB.casing(-7, MY - 1, shell.vx, shell.vy, shell.va, t, 850.0, -0.5, 0.42, shell.a0), B, minf(1.0, (SELF.META.duration - 0.05 - t) / 0.3))
		if t < 2 * F1:
			var f: int = 1 if t < F1 else 2
			var L := LIB.flash_shape(RNG.rng(shapeSeed), f, { size = 1.15, spike = [15.0, 22.0], diag = [7.0, 12.0], cross = [4.5, 8.0], back = [3.0, 5.5] })
			var cols: Array = [CL.WHITE, F[7], F[6], F[3]] if f == 1 else [F[7], F[6], F[4], F[2]]
			LIB.flash(p, 0, MY, tilt, L, cols, f + o.seed)
		ps.draw(p)
		p.glow(4, MY, 30, F[4], 0.85 * pop)
		p.glow(2, MY, 8, CL.WHITE, 0.5 * pop)
		p.glow(4, 0, 16, F[4], 0.2 * pop)
