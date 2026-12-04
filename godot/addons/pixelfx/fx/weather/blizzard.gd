extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Blizzard",
	desc = "Snow driven almost flat by a gale: streaks at three depths race past, gusts throw translucent sheets of snow across the sky and spindrift streams off the drifts.",
	tags = ["weather", "blizzard", "snow", "wind", "storm", "winter", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 8.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#0d111f", "#182035", "#27324d", "#3e4d6e", "#64779c", "#9cb0d0", "#d8e4f6", "#ffffff"],
		seed = 9,
	},
}

const D := 8.0

const LAYERS := [
	{ n = 240, m = [3, 4], len = [2.0, 4.0], drop = [10.0, 40.0], col = [3, 4, 5] },
	{ n = 130, m = [4, 5], len = [5.0, 8.0], drop = [20.0, 60.0], col = [4, 5, 6] },
	{ n = 34, m = [6, 7], len = [10.0, 16.0], drop = [30.0, 70.0], col = [4, 6, 7], near = true },
]

static var GX := PackedFloat64Array()
static var WV := PackedFloat64Array()

static func _buffers() -> void:
	if GX.size() == 320:
		return
	GX.resize(320)
	WV.resize(320)

static func gust_at(x: float, t: float) -> float:
	return 0.5 + 0.5 * M.sin(M.TAU * ((x + 160.0) / 400.0 - (2.0 * t) / D) + 0.8)

static func bank(x: float) -> float:
	return -2.0 + 1.2 * M.sin(x * 0.05 + 2.0) + 0.8 * M.sin(x * 0.15 + 1.0)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	sheets(p, t, S, Cc, 0)
	streaks(q, t, S, Cc, 0)
	streaks(q, t, S, Cc, 1)
	ground(p, q, t, S, Cc)

static func draw(p, t: float, o: Dictionary) -> void:
	_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	sheets(p, t, S, Cc, 1)
	streaks(q, t, S, Cc, 2)

static func streaks(q, t: float, S, Cc: Array, li: int) -> void:
	var Ly: Dictionary = LAYERS[li]
	var sd = S * 17 + li
	var c0: int = Cc[Ly.col[0]]
	var c1: int = Cc[Ly.col[1]]
	var c2: int = Cc[Ly.col[2]]
	var near: bool = Ly.get("near", false)
	var c5: int = Cc[5]
	L.trips(t, D, Ly.n, sd, Ly.m[0], Ly.m[1], func(u: float, k: int, m: int, i: int) -> void:
		var j := int(M.wrap(k, m))
		var drop: float = Ly.drop[0] + RNG.rand(sd, i, j, 3) * (Ly.drop[1] - Ly.drop[0])
		var x: float = -190.0 + 380.0 * u
		var y: float = -178.0 + RNG.rand(sd, i, j, 1) * 182.0 + drop * u + 3.0 * M.sin(u * M.TAU * (1.0 + RNG.rand(sd, i, j, 5)) + RNG.rand(sd, i, j, 6) * 6.0)
		if y > bank(x) - 1.0:
			return
		var g := gust_at(x, t)
		if not near and RNG.rand(sd, i, j, 7) > 0.45 + 0.75 * g:
			return
		var Ln: float = (Ly.len[0] + RNG.rand(sd, i, j, 2) * (Ly.len[1] - Ly.len[0])) * (0.7 + 0.6 * g)
		var dt: float = D / m
		var dx: float = 380.0 / dt
		var dy: float = drop / dt
		var l := sqrt(dx * dx + dy * dy)
		var ux := dx / l
		var uy := dy / l
		q.line(x - ux * Ln, y - uy * Ln, x - ux * Ln * 0.45, y - uy * Ln * 0.45, c0, func(v: float, _z: float) -> float: return 0.3 + 0.7 * v)
		q.line(x - ux * Ln * 0.45, y - uy * Ln * 0.45, x - ux, y - uy, c1)
		q.px(x, y, C.WHITE if g > 0.6 and near else c2)
		if near:
			q.glow(x, y, 5.0, c5, 0.12 + 0.12 * g))

static func sheets(p, t: float, S, Cc: Array, near: int) -> void:
	var F := L.field(S * 3 + 7 + near, 256, 128, [4, 8, 16, 32])
	var shift: float = (256.0 * (3.0 if near != 0 else 2.0) * t) / D
	var c: int = Cc[6] if near != 0 else Cc[5]
	var y0 := -110.0 if near != 0 else -170.0
	var haze: int = C.mix(Cc[2], Cc[3], 0.5)
	var sy := 4.5 if near != 0 else 3.2
	var th := 0.58 if near != 0 else 0.54
	var c5: int = Cc[5]
	for i in 320:
		GX[i] = gust_at(i - 160 + 0.5, t)
		WV[i] = 5.0 * M.sin((i - 160) * 0.021 - (M.TAU * t) / D + near * 2)
	L.row_pass(p, META, y0, 4.0, func(y: float, R) -> void:
		var fade := M.smooth(-110.0, -40.0, y) if near != 0 else 1.0
		for i in 320:
			var g: float = GX[i]
			var n: float = L.sample(F, (i - 160) * 0.16 - shift, (y + WV[i]) * sy + 40.0)
			var d: float = (n - th) * 2.2 * (0.35 + g) * fade
			if near != 0:
				if d <= 0.02:
					continue
				R.c[i] = c
				R.a[i] = minf(0.5, d)
			else:
				R.c[i] = c if d > 0.08 else haze
				R.a[i] = 0.3 + 0.12 * g + minf(0.42, maxf(0.0, d))
			R.b[i] = 1
			if d > 0.05:
				R.l[i] = c5
				R.k[i] = d * 0.08)

static func ground(p, q, t: float, S, Cc: Array) -> void:
	var F := L.field(S * 5 + 1, 256, 128, [4, 8, 16, 32])
	var shift: float = (256.0 * 4.0 * t) / D
	for i in 320:
		GX[i] = gust_at(i - 160 + 0.5, t)
		WV[i] = bank(i - 160 + 0.5)
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	var c6: int = Cc[6]
	var ground_s := PackedFloat64Array()
	ground_s.resize(25)
	for yy in range(-15, 10):
		ground_s[yy + 15] = M.smooth(-14.0, -1.0, yy + 0.5)
	L.row_pass(p, META, -16.0, 9.0, func(y: float, R) -> void:
		for i in 320:
			var x: float = i - 160 + 0.5
			var top: float = WV[i]
			var d: float = y - top
			if d >= 0.0:
				R.c[i] = C.WHITE if d < 1.0 else (c6 if d < 2.0 else (c5 if d < 4.0 else c4))
				if d < 1.0:
					R.l[i] = c6
					R.k[i] = 0.1
				continue
			if y < -14.0:
				continue
			var n: float = L.sample(F, x * 0.5 - shift, y * 3.0 + 9.0)
			var s: float = (n - 0.5) * 3.0 * ground_s[clampi(int(floor(y)) + 15, 0, 24)] * (0.4 + GX[i])
			if s > 0.02:
				R.c[i] = c6
				R.a[i] = minf(0.55, s)
				R.b[i] = 1)
	L.trips(t, D, 40, S * 23, 8.0, 10.0, func(u: float, k: int, m: int, i: int) -> void:
		var j := int(M.wrap(k, m))
		var x: float = -175.0 + 350.0 * u
		var y: float = bank(x) - 1.0 - RNG.rand(S, i, j, 1) * 6.0 * absf(M.sin(u * 9.0 + i))
		q.px(x, y, C.WHITE if RNG.rand(S, i, j, 2) < 0.5 else c6)
		q.px(x - 1.0, y, c5))
