const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Poof",
	desc = "A cartoon death poof: a white pop, a ring of soft round smoke balls bursting out between speed lines, little stars spinning off, and the cloud lifting and thinning away.",
	tags = ["spawn", "death", "despawn", "smoke", "poof", "cartoon", "one-shot"],
	size = Vector2i(112, 92),
	origin = Vector2i(56, 80),
	duration = 1.6,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#2a2440", "#5e5878", "#9a94b4", "#cdc8e0", "#f2f0fa", "#ffffff"],
		stars = ["#ffd84a", "#fff3a6", "#ffffff"],
		seed = 21,
	},
}

const CY := -17.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const CY := -17.0

	var F: Array
	var S: Array
	var R
	var ps
	var lights
	var balls := []
	var lines := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 6)
		S = C.fit(o.stars, 3)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, S[1], S[0], F[2]] })
		lights = SIM.Lights.new()
		var ring := 9
		for i in ring:
			var a: float = (float(i) / ring) * M.TAU + R.range(-0.2, 0.2)
			var sp: float = R.range(95, 140)
			var r: float = R.range(5, 7)
			balls.append({ x = M.cos(a) * 3, y = CY + M.sin(a) * 3, vx = M.cos(a) * sp, vy = M.sin(a) * sp * 0.8 - 12.0, r0 = r * 0.5, r1 = r, life = R.range(0.7, 1.05), delay = R.range(0, 0.03) })
		for i in 5:
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(20, 60)
			balls.append({ x = M.cos(a) * 2, y = CY + M.sin(a) * 2, vx = M.cos(a) * sp, vy = M.sin(a) * sp - 16.0, r0 = 4.0, r1 = R.range(6.5, 8.5), life = R.range(0.85, 1.2), delay = R.range(0.02, 0.06) })
		for i in 7:
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(170, 240)
			var r: float = R.range(2.2, 3.6)
			balls.append({ x = M.cos(a) * 4, y = CY + M.sin(a) * 4, vx = M.cos(a) * sp, vy = M.sin(a) * sp * 0.75 - 10.0, r0 = r * 0.6, r1 = r, life = R.range(0.32, 0.5), delay = R.range(0.01, 0.04) })
		for b in balls:
			b.max = b.life
		for i in 12:
			var a: float = (float(i) / 12.0) * M.TAU + R.range(-0.12, 0.12) + 0.13
			var sa: float = M.sin(a)
			lines.append({ a = a, r1 = minf(R.range(24, 34), (-2 - CY) / sa if sa > 0.1 else 99.0), d = R.range(0, 0.04) })
		for i in 7:
			var a: float = R.range(-PI, 0.3)
			var sp: float = R.range(70, 125)
			ps.spawn(SIM.P.STAR, M.cos(a) * 6, CY + M.sin(a) * 6, M.cos(a) * sp, M.sin(a) * sp - 30.0, R.range(0.55, 0.95), R.pick([S[2], S[1], S[1], S[0]]), R.range(1.3, 2.4), R.range(0.02, 0.1))
		for i in 10:
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(40, 110)
			ps.spawn(SIM.P.STAR, M.cos(a) * 5, CY + M.sin(a) * 5, M.cos(a) * sp, M.sin(a) * sp - 20.0, R.range(0.3, 0.6), R.pick([C.WHITE, S[1]]), 0.6, R.range(0, 0.08))
		for i in 6:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.DUST, s * R.range(1, 6), -1, s * R.range(25, 70), -R.range(2, 10), R.range(0.4, 0.7), F[2], R.range(1.6, 3), R.range(0.02, 0.08))
		lights.add(0, CY, 46, F[4], 0.8, 0.4)
		lights.add(0, CY, 22, C.WHITE, 0.8, 0.1)

	func _radius(b: Dictionary) -> float:
		var age: float = b.max - b.life
		var u: float = age / b.max
		var grow: float = b.r0 + (b.r1 - b.r0) * M.ease("outBack", M.clamp(age / 0.22), 2)
		var breathe: float = 1.0 + 0.06 * M.sin(age * 14.0 + b.r1)
		return grow * breathe * (1.0 if u < 0.62 else 1.0 - M.ease("inBack", M.clamp((u - 0.62) / 0.38), 1.4))

	func _draw_ball(p, b: Dictionary, layer: String) -> void:
		var age: float = b.max - b.life
		var r: float = _radius(b)
		var a: float = minf(1.0, age * 20.0)
		var lit: bool = age < 0.12
		if r < 0.6:
			return
		var hy: float = (b.y - CY + 6.0) / 14.0
		var lo: bool = hy > 0.4
		var hi: bool = hy < -0.3
		if layer == "shade":
			p.disc(b.x + r * 0.16, b.y + r * 0.2, r, F[3] if lit else (F[1] if lo else F[2]), 0.8 * a)
		elif layer == "body":
			p.disc(b.x - r * 0.06, b.y - r * 0.08, r * 0.86, F[4] if lit else (F[2] if lo else F[3]), 0.88 * a)
		elif not lo or lit:
			p.disc(b.x - r * 0.28, b.y - r * 0.34, r * 0.42, C.WHITE if (lit or hi) else F[4], 0.85 * a)
			if age < 0.25:
				p.disc(b.x - r * 0.3, b.y - r * 0.38, r * 0.2, C.WHITE, 0.9 * a * (1.0 - age / 0.25))

	func update(dt: float) -> void:
		t += dt
		for i in range(balls.size() - 1, -1, -1):
			var b: Dictionary = balls[i]
			if b.delay > 0.0:
				b.delay -= dt
				continue
			b.life -= dt
			if b.life <= 0.0:
				if b.r1 > 4:
					ps.spawn(SIM.P.STAR, b.x, b.y, 0, -8, 0.22, C.WHITE, 0.6)
				balls.remove_at(i)
				continue
			b.vx -= b.vx * 7.0 * dt
			b.vy -= b.vy * 7.0 * dt + 30.0 * dt
			b.x += b.vx * dt
			b.y = minf(b.y + b.vy * dt, -_radius(b) * 0.7)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var s: float = 1.0 - M.smooth(0.1, 0.9, t)
		if s > 0:
			p.glow(0, -1, 26, F[4], 0.25 * s)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var live := []
		for b in balls:
			if b.delay <= 0.0:
				live.append(b)
		for layer in ["shade", "body", "cap"]:
			for b in live:
				_draw_ball(p, b, layer)
		if t < 0.07:
			var k: float = t / 0.07
			p.circle(0, CY, 9 + 3 * k, F[4])
			p.circle(0, CY, 7 + 3 * k, C.WHITE)
			SIM.flare(p, 0, CY, 20.0 * (1.0 - k * 0.5), 1.0 - k, F)
		var rk: float = (t - 0.03) / 0.2
		if rk > 0 and rk < 1:
			p.ring(0, CY, 8 + 18 * M.ease("outCubic", rk), maxf(1.0, 2.5 * (1 - rk)), C.WHITE if rk < 0.3 else F[4], 1.1 - rk)
		for l in lines:
			var u: float = (t - l.d) / 0.2
			if u <= 0 or u >= 1:
				continue
			var head: float = 8.0 + (l.r1 - 8.0) * M.ease("outExpo", M.clamp(u / 0.6))
			var tail: float = 8.0 + (l.r1 - 8.0) * M.ease("inCubic", u)
			var ca: float = M.cos(l.a)
			var sa: float = M.sin(l.a)
			p.line(ca * tail, CY + sa * tail, ca * head, CY + sa * head, func(v: float, _w: float) -> int: return C.WHITE if v > 0.6 else F[4])
			p.glow_line(ca * tail, CY + sa * tail, ca * head, CY + sa * head, 3, F[4], 0.25)
		ps.draw(p, "front")
		lights.draw(p)
