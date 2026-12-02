const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Energy disc",
	desc = "A sawblade of crackling energy spinning flat out as it flies: hooked teeth bright on their leading edges, a white hub, spiral arms churning, sparks flung off the teeth.",
	tags = ["projectile", "disc", "saw", "energy", "sci-fi", "directional", "loop"],
	size = Vector2i(120, 52),
	origin = Vector2i(92, 26),
	duration = 0.5,
	loop = true,
	fps = 30,
	bg = "sky",
	options = { palette = ["#0a0f2e", "#172a78", "#2550d0", "#3f8cff", "#7cc8ff", "#c8f0ff", "#ffffff"], size = 9, teeth = 8, speed = 220, seed = 5 },
}

static func draw(p, t: float, o: Dictionary) -> void:
	var Cc: Array = C.fit(o.palette, 7)
	var R = o.size
	var N = o.teeth
	var V = o.speed
	var S = o.seed
	var D: float = META.duration
	var left: float = -META.origin[0] + 2
	var rot := (M.TAU * 3.0 * t) / D
	var seg: float = M.TAU / N
	LIB.beat(t, D, 8, S + 4, func(r) -> float: return r.range(0.12, 0.22), func(age: float, life: float, r, _i) -> void:
		var k := age / life
		var side: float = -1.0 if r.chance(0.5) else 1.0
		var x0: float = -2.0 - age * r.range(180.0, 260.0)
		var ln: float = r.range(8.0, 16.0) * (0.5 + k)
		var y: float = side * (R + r.range(0.5, 3.0))
		if x0 - ln < left:
			return
		var col: int = Cc[5] if k < 0.35 else (Cc[4] if k < 0.7 else Cc[3])
		p.line(x0, y, x0 - ln, y, col, func(u: float, _v: float) -> float: return 1.0 if u < 0.65 else (1.0 - u) / 0.35)
	)
	p.glow_line(-2, 0, -26, 0, 8, Cc[3], 0.35)
	var SP := [C.WHITE, Cc[5], Cc[4], Cc[3]]
	LIB.beat(t, D, 20, S, func(r) -> float: return r.range(0.12, 0.3), func(age: float, life: float, r, _i) -> void:
		var a: float = rot - r.range(0.0, M.TAU) * 0.0 + r.range(0.0, M.TAU)
		var tip: float = R + 3.5
		var x0: float = M.cos(a) * tip
		var y0: float = M.sin(a) * tip
		var v: float = r.range(120.0, 230.0)
		var w := LIB.wake(x0, y0, -M.sin(a) * v, M.cos(a) * v, age, V * 0.6, 2.4, 60.0)
		if w[0] > left + 8 and absf(w[1]) < 23:
			LIB.spark(p, w[0], w[1], w[2], w[3], 1.0 - age / life, SP, 0.45, 0.014, 7.0)
	)
	p.shade(-R - 5, -R - 5, R + 5, R + 5, func(x: float, y: float, _o) -> Variant:
		var r := sqrt(x * x + y * y)
		var th := M.atan2(y, x)
		if r > R + 4.6:
			return null
		if r <= R:
			if r < 1.8:
				return C.WHITE
			if r < 2.9:
				return Cc[1]
			if r > R - 1.1:
				return Cc[5]
			var arm := M.sin(3.0 * (th - rot * 0.5) - r * 0.85)
			return Cc[5] if arm > 0.65 else (Cc[4] if arm > 0.2 else (Cc[3] if arm > -0.3 else Cc[2]))
		var ph := M.fract((th - rot) / seg)
		var h := 4.2 * M.pow(ph, 1.4)
		if r - R < h:
			return C.WHITE if ph > 0.86 else (Cc[6] if ph > 0.6 else (Cc[5] if ph > 0.35 else Cc[4]))
		if r - R < 1.6:
			return Cc[2]
		return null)
	var fr := int(floor(t * 30.0 + 1e-6))
	for j in 3:
		var g = RNG.rng(fr, j, S)
		var a0: float = g.range(0.0, M.TAU)
		var pts := []
		for i in 5:
			var rr: float = 2.5 + ((R - 3) * i) / 4.0
			var a: float = a0 + i * 0.25 + (g.range(-0.35, 0.35) if i != 0 else 0.0)
			pts.append([M.cos(a) * rr, M.sin(a) * rr])
		p.polyline(pts, Cc[6] if j != 0 else C.WHITE)
	p.ring(0, 0, R + 0.5, 1, Cc[6])
	p.glow(0, 0, 30, Cc[3], 0.4)
	p.glow(0, 0, 6, Cc[5], 0.35)
	p.glow(M.cos(rot) * R, M.sin(rot) * R, 5, Cc[6], 0.4)
