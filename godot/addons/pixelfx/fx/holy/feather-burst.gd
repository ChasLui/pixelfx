extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Feather burst",
	desc = "A white puff pops and throws feathers that brake hard, then rock from side to side as they sink and fade, with down drifting after them.",
	tags = ["holy", "feather", "burst", "poof", "angel", "bird", "one-shot"],
	size = Vector2i(160, 160),
	origin = Vector2i(80, 60),
	duration = 3.0,
	loop = false,
	fps = 30,
	bg = "dark",
	options = { palette = ["#4a4560", "#7a7494", "#aaa5c2", "#d6d3e6", "#f4f3fa", "#ffffff"], glow = "#fff0c0", seed = 4 },
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/holy/feather-burst.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

	var F: Array
	var G: int
	var R
	var ps
	var lights
	var loose
	var lobes := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 6)
		G = C.hex(o.glow)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return INF, sparks = [C.WHITE, F[4], F[3], F[2]] })
		lights = SIM.Lights.new()
		loose = LIB.Feathers.new(R, 1e6)
		for i in 11:
			var a: float = (float(i) / 11.0) * M.TAU + R.range(-0.25, 0.25)
			var d: float = R.range(5.0, 14.0)
			lobes.append({ x = M.cos(a) * d, y = M.sin(a) * d * 0.8, r0 = R.range(2.5, 4.0), r1 = R.range(6.0, 9.5), life = R.range(0.45, 0.8) })
		for i in 20:
			var a: float = (float(i) / 20.0) * M.TAU + R.range(-0.15, 0.15)
			var sp: float = R.range(110.0, 230.0)
			var up := 0.7 if M.sin(a) < 0.0 else 0.9
			loose.add({ x = M.cos(a) * 3.0, y = M.sin(a) * 3.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp * up - 20.0, a = a + R.range(-0.5, 0.5), len = R.range(10.0, 14.0), wid = R.range(2.6, 3.4), life = R.range(1.9, 2.6), delay = R.range(0.0, 0.03), sink = R.range(26.0, 38.0), amp = R.range(8.0, 13.0) })
		for i in 10:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(50.0, 130.0)
			loose.add({ x = 0.0, y = 0.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp - 20.0, a = R.range(0.0, M.TAU), len = R.range(6.0, 8.0), wid = R.range(1.8, 2.2), life = R.range(1.6, 2.4), back = true, sink = R.range(18.0, 28.0) })
		for i in 26:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(30.0, 140.0)
			var x: float = R.range(-3.0, 3.0)
			var y: float = R.range(-3.0, 3.0)
			var life: float = R.range(1.4, 2.6)
			var col: int = C.WHITE if R.chance(0.6) else F[4]
			ps.spawn(SIM.P.FLAKE, x, y, M.cos(a) * sp, M.sin(a) * sp - 15.0, life, col, R.range(0.6, 1.6))
		for i in 10:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(60.0, 160.0)
			var life: float = R.range(0.3, 0.6)
			var col: int = C.WHITE if R.chance(0.5) else G
			ps.spawn(SIM.P.STAR, 0.0, 0.0, M.cos(a) * sp, M.sin(a) * sp, life, col, R.range(0.8, 2.2))
		lights.add(0.0, 0.0, 50.0, G, 0.75, 0.45)
		lights.add(0.0, 0.0, 20.0, C.WHITE, 0.7, 0.1)

	func _puff(p) -> void:
		for l in lobes:
			var u: float = t / l.life
			if u >= 1.0:
				continue
			var e: float = M.ease("outCubic", u)
			var x: float = l.x * (0.4 + e * 1.3)
			var y: float = l.y * (0.4 + e * 1.3) - u * 5.0
			var r: float = (l.r0 + (l.r1 - l.r0) * M.ease("outCubic", minf(1.0, u * 3.0))) * (1.0 - M.ease("inQuad", u))
			if r < 0.6:
				continue
			p.circle(x, y, r + 0.8, F[2])
			p.circle(x, y, r, func(d: float, a: float) -> int: return F[3] if (d > 0.55 and M.sin(a + 0.8) > 0.3) else (C.WHITE if (d < 0.45 and M.sin(a + 0.8) < -0.2) else F[4]))

	func update(dt: float) -> void:
		t += dt
		if t > 0.3 and t < 2.2 and loose.count() > 0 and R.chance(0.14):
			var q: Dictionary = R.pick(loose.list)
			if q.delay <= 0.0:
				var x: float = q.x + R.range(-2.0, 2.0)
				var y: float = q.y + R.range(-1.0, 1.0)
				var life: float = R.range(0.2, 0.4)
				var col: int = C.WHITE if R.chance(0.5) else G
				ps.spawn(SIM.P.STAR, x, y, 0.0, 0.0, life, col, R.range(1.0, 2.2))
		ps.update(dt)
		loose.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		loose.draw(p, F, "back")
		ps.draw(p, "back")
		_puff(p)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		if t < 0.07:
			p.circle(0.0, 0.0, 9.0 * (1.0 - t / 0.14), C.WHITE)
		if t < 0.25:
			var u := t / 0.25
			p.ring(0.0, 0.0, 6.0 + 24.0 * M.ease("outCubic", u), maxf(1.0, 2.5 * (1.0 - u)), func(v: float, _a: float) -> int: return C.WHITE if v > 0.5 else C.mix(F[4], G, 0.4), 1.1 - u)
		if t < 0.2:
			SIM.sparkle(p, 0.0, 0.0, 10.0 * (1.0 - t / 0.2), C.WHITE, G, 0.6)
		p.glow(0.0, 4.0, 46.0, G, 0.28 * (1.0 - M.smooth(0.0, 1.3, t)))
		loose.draw(p, F, "front")
		ps.draw(p, "front")
		lights.draw(p)
