const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Bullet tracer",
	desc = "A white-hot slug tearing along, its tracer burning behind it in a long streak that sputters and cools from white through gold to red, shedding sparks and a thread of smoke.",
	tags = ["projectile", "bullet", "tracer", "gun", "directional", "loop"],
	size = Vector2i(200, 40),
	origin = Vector2i(184, 18),
	duration = 0.6,
	loop = true,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		smoke = ["#2e2a36", "#46404f", "#625b6b", "#817a8a", "#a39caa"],
		length = 120,
		speed = 520,
		seed = 4,
	},
}

const SLUG := ["..oyyp..", ".ypwwwwp", "ywwwwwww", ".ypwwwwp", "..oyyp.."]

static func _heat(d: float, L: float, t: float, ph: float, S) -> float:
	return 1.0 - M.pow(d / L, 0.8) + M.noise(d * 0.12 - t * 40.0, S) * 0.12 + 0.08 * M.sin(d * 0.35 - ph * 9.0)

static func _y_at(d: float, L: float, ph: float) -> float:
	return 0.5 + M.sin(d * 0.09 + ph * 2.0) * (d / L) * 0.8

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 9)
	var SM: Array = C.fit(o.smoke, 5)
	var S = o.seed
	var D: float = META.duration
	var L = o.length
	var V = o.speed
	var fr := int(floor(t * 30.0 + 1e-6))
	var ph := (M.TAU * t) / D
	var left: float = -META.origin[0] + 2
	var puffs := []
	LIB.beat(t, D, 18, S + 7, func(r) -> float: return r.range(0.5, 0.7), func(age: float, life: float, r, _i) -> void:
		var k := age / life
		var x: float = -L * r.range(0.45, 0.8) - age * 90.0
		var y: float = 0.5 + M.sin(age * 6.0 + r.range(0.0, M.TAU)) * age * 3.0 - age * age * 8.0
		if x < left + 6:
			return
		puffs.append({ x = x, y = y, r = 1.2 + age * 4.0, a = 0.55 * (1.0 - k) * minf(1.0, age * 8.0) * M.smooth(left, left + 30, x), b = 0.95 - k * 0.4, w = 0.0 })
	)
	LIB.cloud(p, puffs, SM, SM, { dens = 1.2, max = 0.6 })
	var HOT: float = L * 0.32
	p.shade(-HOT - 1, -4, 1, 5, func(x: float, y: float, _o) -> Variant:
		var d := -x
		var u := d / HOT
		if u < 0 or u > 1:
			return null
		var w: float = 0.7 + 2.3 * M.pow(1.0 - u, 1.4) * (0.9 + 0.1 * M.sin(d * 0.8 - ph * 12.0))
		var v: float = absf(y - _y_at(d, L, ph)) / w
		if v > 1:
			return null
		var h := _heat(d, L, t, ph, S)
		if v < 0.38:
			return C.WHITE if h > 0.8 else F[7]
		if v < 0.7:
			return F[7] if h > 0.75 else (F[6] if h > 0.6 else F[5])
		return F[5] if u < 0.5 else F[4])
	var d := HOT
	while d <= L:
		var u: float = d / L
		var h := _heat(d, L, t, ph, S)
		if not (u > 0.55 and RNG.rand(int(floor(d / 3.0)), fr, S) < (u - 0.55) * 1.6):
			var col: int
			if h > 0.55:
				col = F[6]
			elif h > 0.42:
				col = F[5]
			elif h > 0.3:
				col = F[4]
			elif h > 0.18:
				col = F[3]
			elif h > 0.08:
				col = F[2]
			else:
				col = F[1]
			p.dot(-d, _y_at(d, L, ph), col, 1.0 if u < 0.85 else (1.0 - u) / 0.15)
		d += 0.5
	p.glow_line(-2, 1, -L * 0.45, 1, 6, F[4], 0.35)
	p.glow_line(-2, 1, -L * 0.2, 1, 3, F[7], 0.3)
	var SP := [F[7], F[6], F[4], F[3]]
	LIB.beat(t, D, 16, S + 2, func(r) -> float: return r.range(0.1, 0.28), func(age: float, life: float, r, _i) -> void:
		var wx0: float = -r.range(4.0, L * 0.5)
		var wy0: float = 0.5 + r.range(-0.5, 1.0)
		var wvx: float = -r.range(10.0, 80.0)
		var wvy: float = r.range(-60.0, 50.0)
		var w := LIB.wake(wx0, wy0, wvx, wvy, age, V * 0.35, 3.0, 260.0)
		if w[0] > left + 8:
			LIB.spark(p, w[0], w[1], w[2], w[3], 1.0 - age / life, SP, 0.45, 0.012, 6.0)
	)
	p.sprite(SLUG, { w = C.WHITE, p = F[7], y = F[6], o = F[5] }, -1, -1)
	p.glow(2, 1, 24, F[4], 0.5)
	p.glow(3, 1, 8, C.WHITE, 0.55)
