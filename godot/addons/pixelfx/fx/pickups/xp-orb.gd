const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "XP orb",
	desc = "A small glowing orb races a figure-eight, a comet tail tapering behind it along its path, flecks shed from the tail winking out, its light following it over the floor.",
	tags = ["pickup", "xp", "orb", "experience", "energy", "loop"],
	size = Vector2i(72, 56),
	origin = Vector2i(36, 48),
	duration = 1.8,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#0c1806", "#1e3a0a", "#36620e", "#5c9614", "#8cd024", "#c4f060", "#effcc0", "#ffffff"], seed = 2 },
}

static var INK: int = C.hex("#0a1406")
const A := 16.0
const B := 9.0
const HOVER := 20.0
const TAIL := 0.48

static func at(t: float) -> Array:
	var a: float = (t / META.duration) * M.TAU
	return [A * M.sin(a), -HOVER + B * M.sin(a) * M.cos(a) - 1.2 * M.cos(a * 2.0)]

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var xy: Array = at(t)
	var x: float = xy[0]
	LIB.blobShadow(p, x, 3.5, 0.55)
	LIB.pool(p, x, 0.5, 14.0, 3.0, C8[5], 0.3)
	FLY.cycle(t, META.duration, 16, o.seed, func(g) -> float:
		return g.range(0.35, 0.7), func(age: float, life: float, r, i: int) -> void:
		var ft: Array = at(t - age)
		var fx: float = ft[0]
		var fy: float = ft[1]
		var k: float = 1.0 - age / life
		var tw: float = M.sin(age * r.range(20, 30) + r.range(0, M.TAU))
		var x2: float = fx + r.range(-2, 2) + age * r.range(-6, 6)
		var y2: float = fy + r.range(-2, 2) + age * r.range(4, 10)
		if tw * k > -0.2:
			p.px(x2, y2, C.WHITE if tw > 0.6 and k > 0.5 else (C8[6] if k > 0.5 else C8[5]))
		p.glow(x2 + 0.5, y2 + 0.5, 3.0, C8[5], 0.3 * k))

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var xy: Array = at(t)
	var x: float = xy[0]
	var y: float = xy[1]
	var beat: float = 0.5 + 0.5 * M.sin((t / META.duration) * M.TAU * 3.0)
	var n := 60
	var i := n
	while i >= 1:
		var u: float = float(i) / n
		var tt: Array = at(t - u * TAIL)
		var tx: float = tt[0]
		var ty: float = tt[1]
		var r: float = 3.1 * M.pow(1.0 - u, 1.1)
		var c: int = C8[5] if u < 0.25 else (C8[4] if u < 0.55 else C8[3])
		if r > 0.6:
			p.circle(tx, ty, r, c, 1.0 if u < 0.7 else (1.0 - u) * 3.3)
		else:
			p.dot(tx, ty, c, (1.0 - u) * 3.0)
		if i % 6 == 0:
			p.glow(tx, ty, 7.0 * (1.0 - u) + 2.0, C8[5], 0.24 * (1.0 - u))
		i -= 1
	i = int(floor(n * 0.6))
	while i >= 1:
		var u: float = float(i) / n
		var tt: Array = at(t - u * TAIL)
		p.dot(tt[0], tt[1], C.WHITE if u < 0.2 else C8[6], (0.6 - u) * 4.0)
		i -= 1
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	p.circle(X, Y, 4.4, INK)
	p.circle(X, Y, 3.6, func(d: float, a: float) -> int:
		if d > 0.72:
			return C8[5] if M.cos(a + 2.4) > 0.3 else C8[3]
		if d > 0.4:
			return C8[6] if M.cos(a + 2.4) > -0.2 else C8[5]
		return C.WHITE)
	p.px(X - 2.0, Y - 2.0, C.WHITE)
	p.px(X - 1.0, Y - 2.0, C8[7])
	p.glow(x, y, 16.0 + 3.0 * beat, C8[5], 0.36 + 0.14 * beat)
	var g: float = fmod((t / META.duration) * 3.0, 1.0)
	if g < 0.12:
		LIB.glint(p, X - 2.0, Y - 2.0, 2.4 * M.sin((g / 0.12) * PI), C.WHITE, 0.4)
