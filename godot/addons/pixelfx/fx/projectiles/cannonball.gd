const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Cannon shot",
	desc = "A cannon fires from a muzzle `height` px above the floor (the origin): a white flash, a tongue of flame, the ball arcing off trailing smoke, a big gunsmoke cloud rolling out.",
	tags = ["projectile", "cannon", "cannonball", "smoke", "flash", "directional", "one-shot"],
	size = Vector2i(208, 116),
	origin = Vector2i(48, 102),
	duration = 3.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		smoke = ["#3a3542", "#55505e", "#736d7c", "#938d9b", "#b3adba", "#d2cdd6", "#ece8ee"],
		iron = ["#141218", "#2c2a34", "#4c4a58", "#8a8898"],
		height = 12,
		seed = 4,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/projectiles/cannonball.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

	const ANG := -0.32
	const F1 := 1.0 / 30.0

	var F: Array
	var SM: Array
	var IR: Array
	var H: float
	var MY: float
	var R
	var ps
	var smoke
	var lights
	var right: float
	var top: float
	var ball: Dictionary
	var jit: Array
	var t := 0.0
	var wisp := 0.0

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 9)
		SM = CL.fit(o.smoke, 7)
		IR = CL.fit(o.iron, 4)
		H = o.height
		MY = -H
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [F[7], F[6], F[4], F[3]] })
		smoke = LIB.Smoke.new(R)
		lights = SIM.Lights.new()
		var ca := M.cos(ANG)
		var sa := M.sin(ANG)
		right = SELF.META.size[0] - SELF.META.origin[0] - 3
		top = -SELF.META.origin[1] + 3
		ball = { x = 4.0, y = MY, vx = ca * 330.0, vy = sa * 330.0, out = false }
		jit = []
		for i in 16:
			jit.append(R.next())
		lights.add(12, MY - 2, 44, CL.hex("#ffb060"), 1, 0.35)
		lights.add(6, MY, 18, CL.WHITE, 0.9, 0.08)
		for i in 22:
			var a: float = ANG + R.range(-0.45, 0.45)
			var sp: float = R.range(140, 380)
			ps.spawn(SIM.P.SPARK, 6, MY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.1, 0.4))
		for i in 10:
			var a: float = ANG + R.range(-0.3, 0.3)
			var sp: float = R.range(70, 170)
			ps.spawn(SIM.P.SPARK, 6, MY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.5, 0.9))
		for i in 8:
			var a: float = ANG + R.range(-0.5, 0.3)
			var sp: float = R.range(40, 110)
			ps.spawn(SIM.P.EMBER, 8, MY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.7, 1.4), F[5], 2)
		for i in 34:
			var a: float = ANG + R.range(-0.4, 0.35)
			var sp: float = R.range(40, 260) * (1.1 if i < 12 else 0.75)
			smoke.add({ x = 6 + R.range(0, 6), y = MY + R.range(-2, 2), vx = M.cos(a) * sp, vy = M.sin(a) * sp, r0 = R.range(3, 4.5), r1 = R.range(9, 16), life = R.range(2.7, 3.5), a = R.range(0.6, 0.75), b = R.range(0.9, 1), drag = R.range(2.2, 3.2), rise = R.range(7, 13), grow = R.range(1.5, 2.4), curl = R.range(-1.2, 0.4), warm = 1, delay = R.range(0, 0.05) })

	func update(dt: float) -> void:
		t += dt
		if not ball.out:
			var x0: float = ball.x
			var y0: float = ball.y
			ball.vy += 260.0 * dt
			ball.x += ball.vx * dt
			ball.y += ball.vy * dt
			wisp += sqrt((ball.x - x0) * (ball.x - x0) + (ball.y - y0) * (ball.y - y0)) / 2.0
			while wisp > 1.0:
				var f: float = R.next()
				var x: float = x0 + (ball.x - x0) * f
				var y: float = y0 + (ball.y - y0) * f
				if x < right - 8 and x > 24 and t < 0.6:
					var vx: float = -ball.vx * 0.04
					var vy: float = -ball.vy * 0.04
					smoke.add({ x = x - 3, y = y, vx = vx, vy = vy, r0 = 1, r1 = R.range(2.5, 3.6) * (1 - t), life = R.range(0.7, 1.1), a = 0.5 * (1 - t), b = 0.95, drag = 2, rise = 5, grow = 2 })
				wisp -= 1.0
			if ball.x > right or ball.y < top:
				ball.out = true
		ps.update(dt)
		smoke.update(dt)
		lights.update(dt)

	func draw(p, _t: float, _o: Dictionary) -> void:
		var pop := M.exp(-(t + 0.008) / 0.06)
		var list: Array = smoke.puffs()
		for q in list:
			q.w *= 0.2 + pop * 1.3
		LIB.cloud(p, list, SM, [SM[0], CL.mix(F[1], SM[1], 0.5), CL.mix(F[2], SM[2], 0.45), F[3], F[4], F[6], F[7]], { dens = 1.35, max = 0.86, lit = 1.3 })
		ps.draw(p)
		if not ball.out:
			var x: float = ball.x
			var y: float = ball.y
			p.circle(x, y, 3.2, IR[0])
			p.circle(x, y, 2.6, IR[1])
			p.circle(x - 0.7, y - 0.7, 1.8, IR[2])
			p.px(x - 1, y - 1.5, IR[3])
			p.px(x - 2, y - 1, IR[3])
			p.px(x + 1.5, y + 1, F[5] if t < 0.3 else IR[2])
			p.glow(x, y, 6, F[4], 0.45 * M.clamp(1 - t / 0.5))
		if t < 3 * F1:
			var f: int = 1 if t < F1 else (2 if t < 2 * F1 else 3)
			var k: float = (1.0 if f == 1 else (1.15 if f == 2 else 0.8)) * 1.3
			var L := [{ off = 0.0, a = 0.0, len = 12 * k, wid = 5 * k, core = 0.55 }, { off = 2.0, a = 0.0, len = (24 + jit[0] * 8) * k, wid = 2.2 * k, core = 0.4 }]
			for i in 6:
				var a: float = (-1.0 if i < 3 else 1.0) * (0.4 + (i % 3) * 0.45 + jit[i + 1] * 0.2)
				var down := M.sin(ANG + a)
				var ln: float = (8 + jit[i + 7] * 7) * k * (0.7 if f == 3 else 1.0)
				if down > 0.1:
					ln = minf(ln, (H - 3) / down)
				L.append({ off = 2.0, a = a, len = ln, wid = 1.6 * k, core = 0.25 })
			var cols: Array = [CL.WHITE, F[7], F[6], F[3]] if f == 1 else ([F[7], F[6], F[4], F[2]] if f == 2 else [F[5], F[4], F[3], F[1]])
			LIB.flash(p, 4, MY, ANG, L, cols, f)
			if f == 1:
				p.circle(7, MY - 1, 6.5, CL.WHITE)
				p.ring(7, MY - 1, 7.5, 1, F[7])
		lights.draw(p)
		p.glow(14, 0, 22, F[4], 0.25 * pop)
