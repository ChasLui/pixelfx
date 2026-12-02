const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Signal flare",
	desc = "A signal flare streaks up off the ground trailing sparks and smoke, bursts, and hangs as a pulsing red star that drips sparks under its own red-lit smoke, then gutters out.",
	tags = ["projectile", "flare", "signal", "fire", "smoke", "light", "one-shot"],
	size = Vector2i(152, 232),
	origin = Vector2i(76, 226),
	duration = 5.0,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#2a0610", "#5c0d1c", "#9a1428", "#d8243a", "#ff4d5e", "#ff8a94", "#ffd0d4", "#ffffff"],
		smoke = ["#1e1a26", "#2e2938", "#433d4d", "#5b5466", "#77707f", "#958e9c", "#b3acb9"],
		height = 150,
		seed = 2,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

	const RISE := 0.85
	const BURN := 3.1

	var Cc: Array
	var SM: Array
	var WR: Array
	var H: float
	var R
	var ps
	var smoke
	var lights
	var t := 0.0
	var burst := false
	var emit := 0.0
	var drip := 0.0

	func _init(o: Dictionary) -> void:
		Cc = CL.fit(o.palette, 8)
		SM = CL.fit(o.smoke, 7)
		H = o.height
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [CL.WHITE, Cc[6], Cc[4], Cc[2]] })
		smoke = LIB.Smoke.new(R)
		lights = SIM.Lights.new()
		WR = [Cc[0], Cc[1], CL.mix(Cc[2], SM[2], 0.45), CL.mix(Cc[3], SM[3], 0.35), Cc[4], Cc[5], Cc[6]]
		lights.add(0, -3, 26, Cc[4], 0.8, 0.25)
		for i in 5:
			smoke.add({ x = R.range(-3, 3), y = -2, vx = R.range(-25, 25), vy = -R.range(5, 20), r0 = 2, r1 = R.range(4, 6), life = R.range(1, 1.6), a = 0.5, warm = 0.8, rise = 6 })

	func _rise(tt: float) -> Array:
		return [M.sin(tt * 3.0) * 2.0 * (tt / RISE), -H * M.ease("outCubic", M.clamp(tt / RISE))]

	func _star(tt: float) -> Array:
		var u := tt - RISE
		return [M.sin(u * 1.6) * 3.0 + _rise(RISE)[0], -H + u * 9.0 + M.sin(u * 2.3) * 1.5]

	func update(dt: float) -> void:
		t += dt
		if t < RISE:
			var rp := _rise(t)
			var pp := _rise(maxf(0.0, t - dt))
			emit += sqrt((rp[0] - pp[0]) * (rp[0] - pp[0]) + (rp[1] - pp[1]) * (rp[1] - pp[1])) / 1.5
			while emit > 1.0:
				smoke.add({ x = rp[0] + R.range(-0.6, 0.6), y = rp[1] + 4, vx = R.range(-6, 6), vy = R.range(0, 8), r0 = 1.3, r1 = R.range(3, 4.8), life = R.range(1.4, 2.1), a = 0.5, b = 0.95, warm = 0.9, rise = 3, drag = 2, grow = 1.4 })
				emit -= 1.0
			if R.chance(0.5):
				ps.spawn(SIM.P.SPARK, rp[0], rp[1] + 3, R.range(-40, 40), R.range(20, 90), R.range(0.2, 0.45))
		elif not burst:
			burst = true
			var sp := _star(t)
			lights.add(sp[0], sp[1], 64, Cc[4], 0.9, 0.5)
			lights.add(sp[0], sp[1], 24, CL.WHITE, 0.8, 0.12)
			for i in 30:
				var a: float = R.range(0, M.TAU)
				var s: float = R.range(70, 190)
				ps.spawn(SIM.P.SPARK, sp[0], sp[1], M.cos(a) * s, M.sin(a) * s - 30, R.range(0.25, 0.7))
			for i in 10:
				smoke.add({ x = sp[0] + R.range(-3, 3), y = sp[1] + R.range(-3, 3), vx = R.range(-40, 40), vy = R.range(-40, 10), r0 = 2.5, r1 = R.range(6, 9), life = R.range(1.6, 2.4), a = 0.55, warm = 1, rise = 10, drag = 2.5 })
		elif t < RISE + BURN:
			var sp := _star(t)
			var k: float = (t - RISE) / BURN
			var power := 1.0 - M.smooth(0.75, 1.0, k)
			drip += dt * 26.0 * power
			while drip > 1.0:
				ps.spawn(SIM.P.SPARK, sp[0] + R.range(-1.5, 1.5), sp[1] + 2, R.range(-30, 30), R.range(10, 60), R.range(0.35, 0.8))
				drip -= 1.0
			if R.chance(dt * 18.0 * power):
				smoke.add({ x = sp[0] + R.range(-1.5, 1.5), y = sp[1] - 2, vx = R.range(-8, 8), vy = -R.range(15, 30), r0 = 2, r1 = R.range(6, 10), life = R.range(1.6, 2.4) * (1 - 0.4 * k), a = 0.5, b = 0.85, warm = 1, rise = 14, drag = 1.6, grow = 1.2 })
		ps.update(dt)
		smoke.update(dt)
		lights.update(dt)

	func draw(p, _t: float, _o: Dictionary) -> void:
		var list: Array = smoke.puffs()
		var lit: float = (1.0 - M.smooth(0.75, 1.0, (t - RISE) / BURN)) if (t > RISE and t < RISE + BURN) else 0.0
		if lit > 0:
			var sp := _star(t)
			for q in list:
				q.w = maxf(q.w, lit * M.exp(-sqrt((q.x - sp[0]) * (q.x - sp[0]) + (q.y - sp[1]) * (q.y - sp[1])) / 26.0))
		LIB.cloud(p, list, SM, WR, { dens = 1.4, max = 0.8, lit = 1.3 })
		ps.draw(p)
		if t < RISE:
			var rp := _rise(t)
			p.line(rp[0], rp[1] + 1, rp[0], rp[1] + 5, func(u: float, _v: float) -> int: return Cc[6] if u < 0.3 else (Cc[4] if u < 0.7 else Cc[3]))
			p.px(rp[0], rp[1], CL.WHITE)
			p.px(rp[0], rp[1] - 1, Cc[6])
			p.glow(rp[0], rp[1], 14, Cc[4], 0.6)
			p.glow(rp[0], rp[1], 4, CL.WHITE, 0.4)
		elif t < RISE + BURN:
			var sp := _star(t)
			var u := t - RISE
			var k := u / BURN
			var fr := int(floor(t * 30.0))
			var fl := 0.8 + 0.2 * RNG.rand(fr, 3) + 0.08 * M.sin(u * 19.0)
			var die := 1.0 - M.smooth(0.78, 1.0, k)
			if u < 0.25:
				var e := u / 0.25
				SIM.flare(p, sp[0], sp[1], 22 * (1 - e) + 3, 1 - e, Cc)
				if e < 0.25:
					p.circle(sp[0], sp[1], 5 * (1 - e * 3) + 1, CL.WHITE)
			var r: float = (2 + 0.6 * fl) * (0.4 + 0.6 * die)
			p.circle(sp[0], sp[1], r + 1.2, Cc[3])
			p.circle(sp[0], sp[1], r, Cc[5] if die > 0.4 else Cc[4])
			if die > 0.25:
				p.circle(sp[0] - 0.3, sp[1] - 0.3, r * 0.55, CL.WHITE if die > 0.6 else Cc[6])
			if die > 0.15 and RNG.rand(fr, 9) > 0.15:
				SIM.sparkle(p, sp[0], sp[1], M.jround((5 + 3 * fl) * die), Cc[6], Cc[4], 0.5 * die)
			p.glow(sp[0], sp[1], 70 * (0.6 + 0.4 * die), Cc[3], 0.55 * fl * die)
			p.glow(sp[0], sp[1], 22, Cc[4], 0.5 * fl * die)
			p.glow(sp[0], sp[1], 6, CL.WHITE, 0.35 * die)
		lights.draw(p)
