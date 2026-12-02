extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Aurora",
	desc = "Rippling curtains of green-to-violet light over a starfield: folding hems burn bright, rays shimmer up into violet, and the whole sky slowly breathes.",
	tags = ["weather", "aurora", "northern lights", "sky", "night", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 180),
	duration = 12.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#081a1e", "#0d3a36", "#13664e", "#1fa06a", "#3fd88e", "#9af7bf", "#e6fff0"],
		upper = ["#120b2a", "#26164f", "#41208a", "#6a34c0", "#9c62e8", "#d2b4ff", "#f6eeff"],
		seed = 3,
	},
}

const D := 12.0
const W := 320
const H := 180
const BAY := [
	(0 + 0.5) / 16.0, (8 + 0.5) / 16.0, (2 + 0.5) / 16.0, (10 + 0.5) / 16.0,
	(12 + 0.5) / 16.0, (4 + 0.5) / 16.0, (14 + 0.5) / 16.0, (6 + 0.5) / 16.0,
	(3 + 0.5) / 16.0, (11 + 0.5) / 16.0, (1 + 0.5) / 16.0, (9 + 0.5) / 16.0,
	(15 + 0.5) / 16.0, (7 + 0.5) / 16.0, (13 + 0.5) / 16.0, (5 + 0.5) / 16.0,
]

const CURTAINS := [
	{ y = -132.0, slope = -0.08, amp = 8.0, lam = 210.0, fold = 14.0, flam = 150.0, height = 40.0, k = 0.6, s0 = -210.0, s1 = 210.0, rip = 1.6, c = [1, 1, 2], hue = 0.35 },
	{ y = -88.0, slope = 0.22, amp = 13.0, lam = 250.0, fold = 19.0, flam = 165.0, height = 82.0, k = 1.5, s0 = -195.0, s1 = 180.0, rip = 2.4, c = [1, 2, 3], hue = 0.0 },
	{ y = -38.0, slope = -0.05, amp = 5.0, lam = 150.0, fold = 10.0, flam = 110.0, height = 20.0, k = 0.45, s0 = -210.0, s1 = 210.0, rip = 1.4, c = [2, 1, 3], hue = 0.0 },
]

static var I := PackedFloat64Array()
static var HV := PackedFloat64Array()
static var BL := PackedFloat64Array()
static var TMP := PackedFloat64Array()
static var PROF := PackedFloat64Array()

static func _buffers() -> void:
	if I.size() == W * H:
		return
	I.resize(W * H)
	HV.resize(W * H)
	BL.resize(W * H)
	TMP.resize(W * H)
	PROF.resize(201)
	for i in 201:
		var v := i / 200.0
		PROF[i] = 2.6 if v < 0.035 else (1.15 - v if v < 0.22 else M.pow(1.0 - v, 1.5) * 0.9)

static func blur(src: PackedFloat64Array, dst: PackedFloat64Array, r: int) -> void:
	var n := 2 * r + 1
	for y in H:
		var acc := 0.0
		var o: int = y * W
		for x in range(-r, W + r):
			if x + r < W:
				acc += src[o + mini(W - 1, x + r)]
			if x - r - 1 >= 0:
				acc -= src[o + x - r - 1]
			if x >= 0 and x < W:
				TMP[o + x] = acc / n
	for x in W:
		var acc := 0.0
		for y in range(-r, H + r):
			if y + r < H:
				acc += TMP[mini(H - 1, y + r) * W + x]
			if y - r - 1 >= 0:
				acc -= TMP[(y - r - 1) * W + x]
			if y >= 0 and y < H:
				dst[y * W + x] = acc / n

static func cyc(t: float, c: float, ph := 0.0) -> float:
	return (M.TAU * c * t) / D + ph

static func draw(p, t: float, o: Dictionary) -> void:
	_buffers()
	var q = L.clip(p, META)
	var B := L.box(META)
	var S = o.seed
	var G := C.fit(o.palette, 7)
	var U := C.fit(o.upper, 7)
	stars(q, t, S, G, U)
	I.fill(0.0)
	HV.fill(0.0)
	var F := L.field(S * 5 + 1, 256, 128, [8, 16, 32])
	var breath := 0.75 + 0.25 * M.sin(cyc(t, 1.0, -1.2))
	var rays := []
	for n in CURTAINS.size():
		curtain(q, CURTAINS[n], n, t, F, breath, rays, G)
	blur(I, BL, 5)
	var GM := []
	for i in 7:
		GM.append(C.mix(G[i], U[i], 0.5))
	var y0: int = B.y0
	L.row_pass(p, META, B.y0, -12.0, func(y: float, R) -> void:
		var base: int = (int(floor(y)) - y0) * W
		var by := (int(floor(y)) & 3) << 2
		for xi in W:
			var idx: int = base + xi
			var raw: float = I[idx]
			var bl: float = BL[idx]
			var k := minf(0.4, bl * 0.6) if bl > 0.015 else 0.0
			if raw >= 0.03:
				var e: float = (raw * 1.5) / (1.0 + raw * 1.5)
				var v: float = HV[idx] / raw
				var th: float = BAY[by | (xi & 3)] * 0.06 if e > 0.45 else 0.0
				var lv := 6 if e > 0.86 + th else (5 if e > 0.72 + th else (4 if e > 0.56 + th else (3 if e > 0.4 + th else (2 if e > 0.24 else 1))))
				if v > 0.35:
					lv = mini(lv, 5)
				var cc: int = G[lv] if v < 0.3 else (GM[lv] if v < 0.5 else U[lv])
				if lv >= 3:
					R.c[xi] = cc
					R.a[xi] = M.clamp((e - 0.3) * 2.2)
					R.b[xi] = 1 if lv < 5 else 0
				if lv >= 3:
					R.l[xi] = G[4] if v < 0.4 else U[4]
				else:
					R.l[xi] = G[4] if cc == G[lv] else (U[4] if cc == U[lv] else GM[4])
				k += e * (0.28 if lv >= 3 else 0.72)
			else:
				R.l[xi] = G[4]
			R.k[xi] = k)
	for r in rays:
		var n2 := int(M.jround(r.h))
		for j in range(1, n2):
			var u := j / float(n2)
			var col: int = G[5] if u < 0.35 else (C.mix(G[5], U[5], 0.5) if u < 0.6 else U[5])
			q.blend(r.x, r.hem - j, col, r.k * M.pow(1.0 - u, 1.3))
		q.px(r.x, r.hem, G[6])

static func curtain(q, c: Dictionary, n: int, t: float, F: Dictionary, breath: float, rays: Array, G: Array) -> void:
	var X0 := -160.0
	var Y0 := -180.0
	var fast: float = (256.0 * 2.0 * t) / D
	var slow: float = (256.0 * t) / D
	var p1 := 0.0
	var p2 := 0.0
	var last_x := -999.0
	var s: float = c.s0
	while s < c.s1:
		var x: float = s + c.fold * M.sin((M.TAU * s) / c.flam + cyc(t, c.c[0], n * 2.0)) + 5.0 * M.sin((M.TAU * s) / 64.0 + cyc(t, c.c[2], n))
		if not (x < X0 - 2.0 or x >= X0 + W + 1.0):
			var hem: float = c.y + c.slope * s + c.amp * M.sin((M.TAU * s) / c.lam + cyc(t, c.c[1], n * 1.7)) + c.rip * M.sin((M.TAU * s) / 23.0 - cyc(t, 7.0, n))
			var env: float = M.smooth(c.s0, c.s0 + 60.0, s) * (1.0 - M.smooth(c.s1 - 70.0, c.s1, s))
			var r1: float = M.clamp((L.sample(F, s * 5.0 - fast + n * 40.0, 10.0 + n * 30.0) - 0.38) * 3.2)
			var r2: float = M.clamp((L.sample(F, s * 4.3 + fast * 0.7 + n * 90.0, 50.0 + n * 13.0) - 0.35) * 3.0)
			var patch: float = L.sample(F, s * 0.7 + slow + n * 17.0, 80.0 + n * 9.0)
			var k: float = c.k * env * breath * (0.2 + 0.8 * r1) * (0.3 + 1.4 * maxf(0.0, patch - 0.3))
			if k >= 0.01:
				var h: float = c.height * (0.45 + 0.75 * r2) * (0.75 + 0.5 * patch)
				var xi := int(floor(x - X0))
				var fr: float = x - X0 - xi
				if p1 > 0.75 and p1 >= p2 and p1 >= r1 and absf(x - last_x) > 2.0 and k > 0.25:
					rays.append({ x = x, hem = hem - 1.0, h = h * 0.9, k = minf(0.85, k * 0.9) })
					last_x = x
				p2 = p1
				p1 = r1
				if not (xi < -1 or xi >= W):
					var top := maxi(0, int(floor(hem - h - Y0)))
					var bot := mini(H - 1, int(floor(hem - Y0)) + 3)
					var inv := 1.0 / h
					var k0: float = k * 0.5 * (1.0 - fr)
					var k1: float = k * 0.5 * fr
					var v: float = (hem - Y0 - 0.5 - top) * inv
					var yi := top
					while yi <= bot:
						var pr := 0.0
						if v >= 0.0:
							pr = PROF[mini(200, int(v * 200.0))]
						else:
							pr = maxf(0.0, 0.45 + v * h * 0.16)
						var o: int = yi * W + xi
						var hv := M.clamp(v + c.hue)
						if pr > 0.0:
							if xi >= 0:
								I[o] += k0 * pr
								HV[o] += k0 * pr * hv
							if xi + 1 < W:
								I[o + 1] += k1 * pr
								HV[o + 1] += k1 * pr * hv
						v -= inv
						yi += 1
		s += 0.5

static func stars(q, t: float, S, G: Array, U: Array) -> void:
	for i in 150:
		var x: float = -160.0 + RNG.rand(S, i, 1) * 320.0
		var y: float = -180.0 + RNG.rand(S, i, 2) * 175.0
		var r := RNG.rand(S, i, 3)
		var c := 1 + int(floor(RNG.rand(S, i, 4) * 4.0))
		var tw: float = 0.5 + 0.5 * M.sin(cyc(t, c, RNG.rand(S, i, 5) * M.TAU))
		var col: int = C.mix(U[3], C.WHITE, 0.2) if r < 0.6 else (C.mix(U[5], C.WHITE, 0.5) if r < 0.9 else C.WHITE)
		if r < 0.6:
			q.dot(x, y, col, 0.35 + 0.5 * tw)
		elif r < 0.95:
			q.px(x, y, col)
			q.glow(x + 0.5, y + 0.5, 3.0, U[5], 0.25 * tw)
		else:
			SIM.sparkle(q, x, y, 1.0 + M.jround(tw * 2.0), C.mix(U[5], C.WHITE, 0.6), U[4], 0.35 * tw)
