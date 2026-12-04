extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Rain",
	desc = "Slanted rain at four depths: far drops fade into the dark, near ones glint and splash, drops ring the puddles and a low mist drifts over the wet floor.",
	tags = ["weather", "rain", "storm", "water", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 8.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#0e1322", "#1a2440", "#283a5e", "#3a5482", "#5674a8", "#84a6d6", "#c0dcf8", "#f2f8ff"],
		density = 1.0,
		seed = 4,
	},
}

const D := 8.0
const SLANT := -0.2
const UX: float = SLANT / sqrt(SLANT * SLANT + 1.0)
const UY: float = 1.0 / sqrt(SLANT * SLANT + 1.0)

const LAYERS := [
	{ n = 200.0, m = [10, 13], len = 2.0, col = [2, 2, 3], stop = [-80.0, -6.0] },
	{ n = 150.0, m = [14, 17], len = 4.0, col = [2, 3, 4], stop = [-45.0, -2.0] },
	{ n = 96.0, m = [19, 23], len = 7.0, col = [3, 4, 5], z = [0.0, 1.4], size = [0.15, 0.4] },
	{ n = 42.0, m = [25, 29], len = 13.0, col = [3, 5, 7], z = [2.0, 6.5], size = [0.6, 1.0], near = true },
]

static func snap(t: float) -> float:
	return M.jround(t * 3e4) / 3e4

static func pools(S) -> Array:
	var out := []
	for i in 5:
		var x: float = -150.0 + i * 66.0 + RNG.rand(S, i, 61) * 30.0
		var w: float = 16.0 + RNG.rand(S, i, 63) * 26.0
		out.append({ x0 = x, x1 = x + w, y = 3.0 + floor(RNG.rand(S, i, 62) * 3.0) })
	return out

static func pool_at(P: Array, x: float, y: float):
	for p in P:
		if x >= p.x0 + 2.0 and x <= p.x1 - 2.0 and absf(y - p.y) < 1.5:
			return p
	return null

static func draw_back(p, t: float, o: Dictionary) -> void:
	t = snap(t)
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	var P := pools(S)
	var haze: int = C.mix(Cc[0], Cc[1], 0.6)
	var haze_a := PackedFloat64Array()
	haze_a.resize(172)
	for yy in range(-171, 1):
		haze_a[yy + 171] = 0.3 + 0.26 * M.smooth(-170.0, 0.0, yy + 0.5)
	L.pixel_pass(p, META, -170.0, -0.5, func(x: float, y: float, out) -> void:
		out.c = haze
		out.a = haze_a[clampi(int(floor(y)) + 171, 0, 171)]
		out.b = 1)
	wet_floor(q, t, S, Cc, P)
	for li in 3:
		layer(q, t, S, Cc, P, li, o.density)
	mist(p, t, S, Cc)

static func draw(p, t: float, o: Dictionary) -> void:
	t = snap(t)
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	var P := pools(S)
	layer(q, t, S, Cc, P, 3, o.density)

static func layer(q, t: float, S, Cc: Array, P: Array, li: int, density: float) -> void:
	var Ly: Dictionary = LAYERS[li]
	var sd = S * 11 + li
	var c0: int = Cc[Ly.col[0]]
	var c1: int = Cc[Ly.col[1]]
	var c2: int = Cc[Ly.col[2]]
	var len: float = Ly.len
	var n := int(M.jround(Ly.n * density))
	var G := L.field(S + 21, 256, 128, [4, 8, 16])
	var sweep: float = (256.0 * t) / D
	var zoned: bool = Ly.has("z")
	var near: bool = Ly.get("near", false)
	var cold: int = Cc[5]
	L.trips(t, D, n, sd, Ly.m[0], Ly.m[1], func(u: float, k: int, m: int, i: int) -> void:
		var j: int = M.wrap(k, m)
		if li < 2:
			if RNG.rand(sd, i, j, 7) > 0.35 + 1.3 * (L.sample(G, (-166.0 + RNG.rand(sd, i, j, 2) * 332.0) * 0.8 + sweep, 9.0 + li * 40.0) - 0.32):
				return
		var end: float
		if zoned:
			end = Ly.z[0] + RNG.rand(sd, i, j, 1) * (Ly.z[1] - Ly.z[0])
		else:
			end = Ly.stop[0] + RNG.rand(sd, i, j, 1) * (Ly.stop[1] - Ly.stop[0])
		var y0: float = -172.0 - len
		var y: float = y0 + (end - y0) * u
		var x: float = -166.0 + RNG.rand(sd, i, j, 2) * 332.0 - (end - y) * SLANT
		var a: float = 1.0 if zoned else minf(1.0, (1.0 - u) * 5.0)
		if len <= 2.0:
			q.dot(x, y, c2, a)
			q.dot(x - UX, y - UY, c1, a * 0.8)
		else:
			q.line(x - UX * len, y - UY * len, x - UX * len * 0.45, y - UY * len * 0.45, c0, func(v: float, _z: float) -> float: return a * (0.35 + 0.65 * v))
			q.line(x - UX * len * 0.45, y - UY * len * 0.45, x - UX, y - UY, c1, a)
			q.dot(x, y, c2, a)
		if near:
			q.glow(x, y - 2.0, 4.0, cold, 0.12)
		if not zoned:
			return
		var dur: float = D / m
		for back in range(1, 4):
			var age: float = u * dur + (back - 1) * dur
			if age > 0.7:
				break
			var jp: int = M.wrap(k - back, m)
			var z: float = Ly.z[0] + RNG.rand(sd, i, jp, 1) * (Ly.z[1] - Ly.z[0])
			var xp: float = -166.0 + RNG.rand(sd, i, jp, 2) * 332.0
			if RNG.rand(sd, i, jp, 5) > (1.0 if near else 0.7):
				continue
			var size: float = Ly.size[0] + ((z - Ly.z[0]) / (Ly.z[1] - Ly.z[0])) * (Ly.size[1] - Ly.size[0])
			var pool = pool_at(P, xp, z) if near else null
			if pool != null:
				rings(q, xp, pool, age, Cc)
			else:
				var over := L.crown(q, xp, z, age, size, { hot = Cc[6], cool = Cc[4], white = C.WHITE }, RNG.rand(sd, i, jp, 4))
				if over and near and age < 0.1:
					q.glow(xp, z - 1.0, 5.0, cold, 0.3 * (1.0 - age / 0.1)))

static func rings(q, x: float, pool: Dictionary, age: float, Cc: Array) -> void:
	var X := int(M.jround(x))
	var y = pool.y
	if age < 0.05:
		q.px(X, y, Cc[7])
	for rr in 2:
		var a: float = age - rr * 0.16
		var u := a / 0.5
		if u <= 0.0 or u >= 1.0:
			continue
		var w := int(M.jround(1.0 + 7.0 * sqrt(u)))
		var cc: int = Cc[6] if u < 0.4 and rr == 0 else Cc[5]
		for s in [-1, 1]:
			var dmax := 2 if u < 0.6 else 1
			for d in dmax:
				var px: int = X + s * (w - d)
				if px > pool.x0 and px < pool.x1:
					q.px(px, y, cc)

static func wet_floor(q, t: float, S, Cc: Array, P: Array) -> void:
	L.pixel_pass(q, META, 0.0, 9.5, func(x: float, y: float, out) -> void:
		if y < 1.0:
			out.c = Cc[4]
			out.l = Cc[5]
			out.k = 0.08
			return
		if y < 2.0:
			out.c = Cc[1]
			return
		out.c = Cc[0]
		out.a = 0.55
		out.b = 1
		for p in P:
			if x >= p.x0 and x < p.x1 and floor(y) == p.y:
				var edge: bool = x < p.x0 + 2.0 or x >= p.x1 - 2.0
				out.c = Cc[3] if edge else Cc[4]
				out.a = 1.0
				out.b = 0
				out.l = Cc[5]
				out.k = 0.06)
	for i in P.size():
		var p: Dictionary = P[i]
		var gx := int(M.jround(p.x0 + 3.0 + (p.x1 - p.x0 - 6.0) * (0.5 + 0.5 * M.sin((PI * 2.0 * t) / D + i * 1.9))))
		q.px(gx, p.y, Cc[6])
		q.glow(gx, p.y, 4.0, Cc[5], 0.2)

static func mist(p, t: float, S, Cc: Array) -> void:
	var Mf := L.field(S + 9, 256, 128, [4, 8, 16, 32])
	var drift: float = (256.0 * t) / D
	var crest := C.mix(Cc[4], Cc[5], 0.5)
	var prof_rows := PackedFloat64Array()
	prof_rows.resize(34)
	for yy in range(-22, 12):
		prof_rows[yy + 22] = M.smooth(-22.0, -4.0, yy + 0.5) * (1.0 - M.smooth(7.0, 10.0, yy + 0.5))
	var dens := func(x: float, y: float) -> float:
		var prof: float = prof_rows[clampi(int(floor(y)) + 22, 0, 33)]
		return prof * (0.62 + (L.sample(Mf, x * 0.45 + drift, y * 4.0 + 30.0) - 0.5) * 2.0)
	L.pixel_pass(p, META, -20.0, 9.0, func(x: float, y: float, out) -> void:
		var d: float = dens.call(x, y)
		if d < 0.28:
			return
		var th: float = L.bayer(x, y) * 0.06
		out.b = 1
		if d > 0.46 + th and dens.call(x, y - 1.0) < 0.43:
			out.c = crest
			out.a = 0.5
		else:
			out.c = Cc[4] if d > 0.58 + th else Cc[3]
			out.a = M.clamp((d - 0.28) * 1.6) * 0.5
		out.l = Cc[4]
		out.k = (d - 0.3) * 0.1)
