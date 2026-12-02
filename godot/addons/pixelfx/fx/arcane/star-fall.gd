extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Star fall",
	desc = "Stars streak down on long trails across an area, each landing with a white flash, a ring across the floor and a kick of sparks.",
	tags = ["arcane", "star", "meteor", "rain", "aoe", "magic", "ground", "one-shot"],
	size = Vector2i(232, 172),
	origin = Vector2i(124, 150),
	duration = 2.5,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 13,
	},
}

const N := 11
const SPREAD := 46.0
const H := 124.0
const SLANT := 0.38
const TRAIL := 0.17

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const N := 11
	const SPREAD := 46.0
	const H := 124.0
	const SLANT := 0.38
	const TRAIL := 0.17

	var F: Array
	var R: RNG.Rng
	var ps
	var lights
	var stars := []
	var hits := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, F[6], F[5], F[4]] })
		lights = SIM.Lights.new()
		var xs := []
		for i in N:
			xs.append(-SPREAD + ((i + R.range(0.2, 0.8)) * 2.0 * SPREAD) / N)
		for i in range(N - 1, 0, -1):
			var j := R.int_r(0, i)
			var tmp = xs[i]
			xs[i] = xs[j]
			xs[j] = tmp
		for i in xs.size():
			var x: float = xs[i]
			var y := R.range(-3, 2)
			var h := H * R.range(0.85, 1.0)
			stars.append({ x = x, y = y, sx = x - h * SLANT, sy = y - h, t0 = 0.04 + i * 0.105 + R.range(0, 0.05), T = R.range(0.3, 0.4), landed = false, big = R.chance(0.35), ph = R.range(0, M.TAU) })

	func _at(s: Dictionary, tt: float) -> Array:
		var q: float = M.clamp((tt - s.t0) / s.T)
		var e := q * (0.35 + 0.65 * q)
		return [s.sx + (s.x - s.sx) * e, s.sy + (s.y - s.sy) * e, q]

	func _star(p, s: Dictionary) -> void:
		var q0 := _at(s, t)
		var x: float = q0[0]
		var y: float = q0[1]
		var n := 20
		for k in range(n, 0, -1):
			var u := float(k) / n
			if t - (k * TRAIL) / n < s.t0:
				continue
			var pa := _at(s, t - (k * TRAIL) / n)
			var pb := _at(s, t - ((k - 1) * TRAIL) / n)
			var c: int = C.WHITE if u < 0.15 else (F[6] if u < 0.4 else (F[5] if u < 0.7 else F[4]))
			if u < (0.55 if s.big else 0.35):
				p.line(pa[0] + 1, pa[1], pb[0] + 1, pb[1], F[6] if u < 0.2 else F[5], 1.1 - u * 1.4)
			p.line(pa[0], pa[1], pb[0], pb[1], c, 1.3 - u)
			if k % 3 == 0:
				p.glow(pa[0], pa[1], 7.0 * (1.0 - u) + 2.0, F[5], 0.3 * (1.0 - u))
		if s.big:
			SIM.flare(p, x, y, 7.0 + 1.5 * M.sin(t * 40.0 + s.ph), 0.8, F)
		else:
			SIM.sparkle(p, x, y, 3.5 + M.sin(t * 40.0 + s.ph), F[6], F[5], 0.6)
		p.circle(x, y, 1.6 if s.big else 1.1, C.WHITE)
		p.glow(x, y, 18.0 if s.big else 13.0, F[5], 0.6)
		p.glow(x, y, 5.0, C.WHITE, 0.35)

	func _hit(p, h: Dictionary, far: bool) -> void:
		var k: float = (t - h.t) / 0.45
		if k < 0 or k >= 1:
			return
		SIM.band(p, h.x, h.y, 3.0 + (22.0 if h.big else 16.0) * M.ease("outCubic", k), 0.26, maxf(1.0, 2.5 * (1.0 - k)), 1.15 - k, [F[3], F[5], F[6], C.WHITE], func(g: float) -> bool: return (M.sin(g) < 0.0) == far, k < 0.2)

	func update(dt: float) -> void:
		t += dt
		for s in stars:
			if t < s.t0 or s.landed:
				continue
			var q := _at(s, t)
			if R.chance(0.55):
				var x: float = q[0]
				var y: float = q[1]
				var px := x + R.range(-1.5, 1.5)
				var py := y + R.range(-1.5, 1.5)
				var vx := R.range(-12, 12)
				var vy := R.range(-8, 4)
				var life := R.range(0.35, 0.7)
				var col = R.pick([C.WHITE, F[6], F[5]])
				var sz := (R.range(0.4, 0.9) if R.chance(0.7) else R.range(1.2, 1.8))
				ps.spawn(SIM.P.STAR, px, py, vx, vy, life, col, sz)
			if q[2] >= 1:
				s.landed = true
				hits.append({ x = s.x, y = s.y, t = t, big = s.big })
				lights.add(s.x, s.y - 12, 46.0 if s.big else 38.0, F[5], 0.9, 0.32)
				lights.add(s.x, s.y - 3, 16.0, C.WHITE, 0.8, 0.08)
				for _i in (14 if s.big else 9):
					var a := -PI / 2.0 + R.range(-1.35, 1.35)
					var sp := R.range(50, 150)
					ps.spawn(SIM.P.SPARK, s.x, minf(-1.0, s.y - 1.0), M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.5))
				for _i in 4:
					ps.spawn(SIM.P.STAR, s.x + R.range(-4, 4), s.y - R.range(2, 8), R.range(-15, 15), -R.range(10, 35), R.range(0.4, 0.8), R.pick([C.WHITE, F[6]]), R.range(0.8, 2.0))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		var k := M.clamp(t / 0.3) * (1.0 - M.clamp((t - 1.7) / 0.7))
		if k > 0:
			for x in [-36, 0, 36]:
				p.glow(x, -1, 40.0, F[4], 0.14 * k)
		for h in hits:
			_hit(p, h, true)
		for h in hits:
			var k2: float = 1.0 - (t - h.t) / 0.7
			if k2 <= 0:
				continue
			p.dot(h.x, h.y, C.WHITE if k2 > 0.6 else F[6], k2 * 1.5)
			for dx in [-1, 1]:
				p.dot(h.x + dx, h.y, F[5], k2 * 1.2)
			p.glow(h.x, h.y - 1, 10.0, F[5], 0.35 * k2)
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		for s in stars:
			if t >= s.t0 and not s.landed:
				_star(p, s)
		for h in hits:
			_hit(p, h, false)
			var k: float = (t - h.t) / 0.22
			if k < 0 or k >= 1:
				continue
			if k < 0.35:
				p.circle(h.x, h.y - 2, 5.0 * (1.0 - k / 0.35) + 1.0, C.WHITE)
			SIM.flare(p, h.x, h.y - 2, (16.0 if h.big else 12.0) * M.pow(1.0 - k, 1.5) + 2.0, 1.0 - k, F)
		ps.draw(p, "front")
		lights.draw(p)
