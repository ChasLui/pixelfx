extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Fog",
	desc = "Slow banks of moonlit fog at three depths drift past each other, crests catching the light, while thin streaks of mist slide by in front.",
	tags = ["weather", "fog", "mist", "haze", "night", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 12.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#14121e", "#24213a", "#363250", "#4f4a6c", "#6d688b", "#918cab", "#bdb8d4", "#ece8f6"],
		seed = 5,
	},
}

const D := 12.0
const W := 320
const T := [0.3, 0.5, 0.7]
const BW := 0.06

const BANKS := [
	{ top = -84.0, base = -40.0, bot = -20.0, sx = 1.6, sy = 2.2, lap = 1.0, alpha = 0.24, tone = [2, 3, 4], crest = 5, warp = 16.0, crestFrom = 3 },
	{ top = -62.0, base = -24.0, bot = -2.0, sx = 1.0667, sy = 2.5, lap = 1.0, alpha = 0.3, tone = [2, 3, 4], crest = 5, warp = 22.0, crestFrom = 2 },
	{ top = -42.0, base = -8.0, bot = 10.0, sx = 0.8, sy = 2.8, lap = 1.0, alpha = 0.36, tone = [2, 3, 5], crest = 6, warp = 28.0, crestFrom = 1 },
]

static var BR := PackedFloat64Array()
static var P1 := []
static var P2 := []
static var WARP := PackedFloat64Array()

static func _buffers() -> void:
	if WARP.size() == W:
		return
	BR.resize(W)
	WARP.resize(W)
	for k in BANKS.size():
		var a := PackedFloat64Array()
		a.resize(W)
		var b := PackedFloat64Array()
		b.resize(W)
		P1.append(a)
		P2.append(b)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_buffers()
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	bank(p, t, S, Cc, 0)
	bank(p, t, S, Cc, 1)

static func draw(p, t: float, o: Dictionary) -> void:
	_buffers()
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	bank(p, t, S, Cc, 2)
	streaks(p, t, S, Cc, 1)

static func bank(p, t: float, S, Cc: Array, n: int) -> void:
	var B: Dictionary = BANKS[n]
	var F := L.field(S * 7 + n, 256, 128, [4, 8, 16, 32])
	var G := L.field(S * 7 + 11, 256, 128, [4, 8, 16])
	var drift: float = (256.0 * B.lap * t) / D
	var boil: float = (128.0 * t) / D
	var prev1: PackedFloat64Array = P1[n]
	var prev2: PackedFloat64Array = P2[n]
	var tones := []
	for i in B.tone:
		tones.append(Cc[i])
	var crest := C.mix(Cc[B.crest], C.WHITE, 0.12 + 0.08 * n)
	prev1.fill(0.0)
	prev2.fill(0.0)
	for i in W:
		BR[i] = 2.0 * M.sin((M.TAU * t) / D + (i - 160) * 0.006 + n * 1.7)
	var t0: float = T[0]
	var t1: float = T[1]
	var t2: float = T[2]
	L.row_pass(p, META, B.top - 2.0, B.bot, func(y: float, R) -> void:
		var prof: float = M.smooth(B.top, B.base, y) * (1.0 - M.smooth(B.bot - (14.0 if B.bot < 10.0 else 4.0), B.bot + 1.0, y))
		var i := 0
		while i < W:
			WARP[i] = L.sample(G, i * 0.35 + n * 70, y * 0.5 + boil) - 0.5
			WARP[i + 1] = WARP[i]
			i += 2
		for i2 in W:
			var xx: float = i2 - 160 + 0.5
			var w: float = WARP[i2]
			var nn: float = M.clamp((L.sample(F, xx * B.sx + drift + w * B.warp, (y + BR[i2]) * B.sy + w * 8.0) - 0.5) * 2.6 + 0.5) - 0.5
			var f: float = 0.0 if prof <= 0.01 else (prof * 0.72 + nn * 0.95) * (0.6 + 0.5 * prof)
			var above: float = prev2[i2]
			prev2[i2] = prev1[i2]
			prev1[i2] = f
			if f <= t0:
				continue
			var th: float = L.bayer(i2, y) * BW
			var band := 2 if f > t2 + th else (1 if f > t1 + th else 0)
			var solid := 2 if f > t2 else (1 if f > t1 else 0)
			if solid >= B.crestFrom and above < T[solid]:
				R.c[i2] = crest
				R.a[i2] = B.alpha * 0.95
				R.l[i2] = Cc[6]
				R.k[i2] = 0.07
			else:
				R.c[i2] = tones[band]
				R.a[i2] = B.alpha * (0.55 + 0.25 * band)
				if band == 2:
					R.l[i2] = Cc[5]
					R.k[i2] = 0.03 + 0.02 * n
			R.b[i2] = 1)

static func streaks(p, t: float, S, Cc: Array, front: int) -> void:
	var F := L.field(S * 7 + 20 + front, 256, 128, [4, 8, 16, 32])
	var drift: float = (256.0 * t) / D
	var sx := 0.4 if front != 0 else 0.5
	var y0 := -40.0 if front != 0 else -96.0
	var y1 := 6.0 if front != 0 else -30.0
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	L.row_pass(p, META, y0, y1, func(y: float, R) -> void:
		var env: float = M.smooth(y0, y0 + 10.0, y) * (1.0 - M.smooth(y1 - 10.0, y1, y))
		for i in W:
			var xx: float = i - 160 + 0.5
			var s: float = (L.sample(F, xx * sx + drift, y * 6.5 + 30.0) - 0.64) * 3.0 * env
			if s <= 0.05:
				continue
			R.c[i] = c5 if s > 0.35 else c4
			R.a[i] = minf(0.4, s)
			R.b[i] = 1
			R.l[i] = c5
			R.k[i] = s * 0.05)
