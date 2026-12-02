const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Laser bolt",
	desc = "A red laser bolt: a white-hot core in a rounded head, red bands tapering back, pulses racing down it, a tail that shimmers apart into wavering dashes.",
	tags = ["projectile", "laser", "energy", "sci-fi", "directional", "loop"],
	size = Vector2i(128, 32),
	origin = Vector2i(108, 16),
	duration = 0.5,
	loop = true,
	fps = 30,
	bg = "sky",
	options = { palette = ["#2a0610", "#5c0d1c", "#9a1428", "#d8243a", "#ff4d5e", "#ff8a94", "#ffd0d4", "#ffffff"], length = 40, seed = 2 },
}

static func draw(p, t: float, o: Dictionary) -> void:
	var Cc: Array = C.fit(o.palette, 8)
	var L = o.length
	var S = o.seed
	var D: float = META.duration
	var ph := t / D
	var fr := int(floor(t * 30.0 + 1e-6))
	var left: float = -META.origin[0] + 2
	LIB.beat(t, D, 14, S, func(r) -> float: return r.range(0.18, 0.3), func(age: float, life: float, r, _i) -> void:
		var k := age / life
		var x0: float = -L * 0.8 - age * r.range(150.0, 230.0)
		var ln: float = r.range(3.0, 7.0) * (1.0 - k * 0.5)
		var y: float = 0.5 + M.sin(x0 * 0.25 + ph * M.TAU * 2.0) * (0.5 + k * 1.5) + r.range(-0.6, 0.6) * k
		if x0 - ln < left or RNG.rand(fr, r.int_r(0, 999)) < k * 0.5:
			return
		p.line(x0, y, x0 - ln, y, Cc[5] if k < 0.3 else (Cc[4] if k < 0.6 else Cc[3]))
		if k < 0.4:
			p.glow(x0 - ln / 2.0, y, 4, Cc[4], 0.3 * (1.0 - k))
	)
	p.shade(-L - 1, -5, 4, 6, func(x: float, y: float, _o) -> Variant:
		var d := -x + 3.0
		var u: float = d / (L + 3.0)
		if u < 0 or u > 1:
			return null
		var head: float = sqrt(maxf(0.0, 1.0 - M.pow((3.0 - d) / 3.0, 2.0))) if d < 3.0 else 1.0
		var w: float = (3.4 * M.pow(1.0 - u, 0.9) + 0.5) * head * (1.0 + 0.08 * M.sin(d * 0.9 - ph * M.TAU * 4.0))
		var v: float = absf(y - 0.5) / w
		if v > 1.2:
			return null
		if v > 1.0 and (u > 0.5 or RNG.rand(int(floor(x)), fr) > 0.6):
			return null
		var pulse: int = 1 if M.fract(d * 0.05 - ph * 3.0) < 0.12 else 0
		var lvl: int
		if v < 0.22:
			lvl = 7 if u < 0.6 else 6
		elif v < 0.45:
			lvl = 6 - (1 if u > 0.5 else 0)
		elif v < 0.72:
			lvl = 4
		elif v <= 1.0:
			lvl = 3
		else:
			lvl = 2
		return Cc[mini(7, lvl + (pulse if v < 0.72 else 0))])
	for s in [0.0, PI]:
		var d := 2.0
		while d < L * 0.7:
			var a: float = d * 0.45 - ph * M.TAU * 3.0 + s
			var y: float = 0.5 + M.sin(a) * (2.2 * (1.0 - d / L) + 0.6)
			if M.cos(a) > 0.3:
				p.dot(-d, y, C.WHITE if M.cos(a) > 0.8 else Cc[6])
			d += 1.0
	var g := 0.75 + 0.25 * M.sin(ph * M.TAU * 2.0)
	SIM.sparkle(p, 1, 0.5, 3 + M.jround(g * 2.0), Cc[6], Cc[4], 0.5)
	p.glow_line(1, 0.5, -L, 0.5, 9, Cc[3], 0.4)
	p.glow(-2, 0.5, 20, Cc[3], 0.5 * g)
	p.glow(1, 0.5, 6, C.WHITE, 0.25)
