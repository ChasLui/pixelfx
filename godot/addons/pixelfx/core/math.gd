extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const IEEE = preload("res://addons/pixelfx/core/ieee.gd")
const LIBM = preload("res://addons/pixelfx/core/libm.gd")

const TAU := PI * 2.0

static func sin(x: float) -> float:
	return IEEE.sin(x)

static func cos(x: float) -> float:
	return IEEE.cos(x)

static func tan(x: float) -> float:
	return IEEE.tan(x)

static func asin(x: float) -> float:
	return IEEE.asin(x)

static func acos(x: float) -> float:
	return IEEE.acos(x)

static func atan(x: float) -> float:
	return IEEE.atan(x)

static func atan2(y: float, x: float) -> float:
	return IEEE.atan2(y, x)

static func exp(x: float) -> float:
	return IEEE.exp(x)

static func log(x: float) -> float:
	return IEEE.log(x)

static func log2(x: float) -> float:
	return IEEE.log2(x)

static func cbrt(x: float) -> float:
	return IEEE.cbrt(x)

static func pow(x: float, y: float) -> float:
	if is_nan(y):
		return NAN
	if is_inf(y) and (x == 1.0 or x == -1.0):
		return NAN
	if is_nan(x):
		return NAN
	if y == 2.0:
		return x * x
	if y == 0.5:
		if is_inf(x):
			return INF
		return sqrt(x + 0.0)
	return LIBM.ipow(x, y)

static func hypot(a: float, b: float) -> float:
	a = absf(a)
	b = absf(b)
	if is_inf(a) or is_inf(b):
		return INF
	var m := maxf(a, b)
	if is_nan(m):
		return NAN
	if m == 0.0:
		return 0.0
	return sqrt((a / m) * (a / m) + (b / m) * (b / m)) * m

static func clamp(x, a := 0.0, b := 1.0) -> float:
	return a if x < a else (b if x > b else x)

static func lerp(a: float, b: float, t: float) -> float:
	return a + (b - a) * t

static func inv_lerp(a: float, b: float, x: float) -> float:
	return 0.0 if b == a else (x - a) / (b - a)

static func remap(x: float, a0: float, a1: float, b0: float, b1: float) -> float:
	return lerp(b0, b1, inv_lerp(a0, a1, x))

static func fract(x: float) -> float:
	return x - floor(x)

static func wrap(x: float, m: float) -> float:
	return fposmod(x, m)

static func seg(t: float, t0: float, t1: float) -> float:
	return clamp((t - t0) / (t1 - t0), 0.0, 1.0)

static func smooth(e0: float, e1: float, x: float) -> float:
	var t := seg(x, e0, e1)
	return t * t * (3.0 - 2.0 * t)

static func bump(t: float, t0: float, t1: float) -> float:
	return 0.0 if (t <= t0 or t >= t1) else sin(PI * seg(t, t0, t1))

static func pingpong(x: float) -> float:
	return 1.0 - abs(fposmod(x, 2.0) - 1.0)

static func dist(x0: float, y0: float, x1: float, y1: float) -> float:
	return sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))

static func angle_to(x0: float, y0: float, x1: float, y1: float) -> float:
	return atan2(y1 - y0, x1 - x0)

static func jround(x: float) -> float:
	return floor(x + 0.5)

static func ease(kind: String, t: float, s := 1.70158) -> float:
	match kind:
		"linear":
			return t
		"inQuad":
			return t * t
		"outQuad":
			return 1.0 - (1.0 - t) * (1.0 - t)
		"inOutQuad":
			return 2.0 * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0
		"inCubic":
			return t * t * t
		"outCubic":
			return 1.0 - pow(1.0 - t, 3.0)
		"inOutCubic":
			return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0
		"inQuart":
			return t * t * t * t
		"outQuart":
			return 1.0 - pow(1.0 - t, 4.0)
		"inExpo":
			return 0.0 if t <= 0 else pow(2.0, 10.0 * t - 10.0)
		"outExpo":
			return 1.0 if t >= 1 else 1.0 - pow(2.0, -10.0 * t)
		"inSine":
			return 1.0 - cos((t * PI) / 2.0)
		"outSine":
			return sin((t * PI) / 2.0)
		"inOutSine":
			return -(cos(PI * t) - 1.0) / 2.0
		"inBack":
			return 0.0 if t <= 0 else (1.0 if t >= 1 else (s + 1.0) * t * t * t - s * t * t)
		"outBack":
			return 0.0 if t <= 0 else (1.0 if t >= 1 else 1.0 + (s + 1.0) * pow(t - 1.0, 3.0) + s * pow(t - 1.0, 2.0))
		"outElastic":
			return 0.0 if t <= 0 else (1.0 if t >= 1 else pow(2.0, -10.0 * t) * sin((t * 10.0 - 0.75) * ((2.0 * PI) / 3.0)) + 1.0)
		"outBounce":
			var n := 7.5625
			var d := 2.75
			var u := t
			if u < 1.0 / d:
				return n * u * u
			if u < 2.0 / d:
				u -= 1.5 / d
				return n * u * u + 0.75
			if u < 2.5 / d:
				u -= 2.25 / d
				return n * u * u + 0.9375
			u -= 2.625 / d
			return n * u * u + 0.984375
	return t

static func noise(x: float, seed := 0) -> float:
	var i := floorf(x)
	var f := x - i
	var u := f * f * (3.0 - 2.0 * f)
	return lerp(RNG.rand(i, seed), RNG.rand(i + 1.0, seed), u) * 2.0 - 1.0

static func noise2(x: float, y: float, seed := 0) -> float:
	var ix := floorf(x)
	var iy := floorf(y)
	var fx := x - ix
	var fy := y - iy
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var a := RNG.rand(ix, iy, seed)
	var b := RNG.rand(ix + 1.0, iy, seed)
	var c := RNG.rand(ix, iy + 1.0, seed)
	var d := RNG.rand(ix + 1.0, iy + 1.0, seed)
	return lerp(lerp(a, b, ux), lerp(c, d, ux), uy) * 2.0 - 1.0

static func fbm(x: float, y: float, seed := 0, octaves := 3) -> float:
	var s := 0.0
	var a := 0.5
	var n := 0.0
	for o in octaves:
		s += noise2(x, y, seed + o * 101) * a
		n += a
		x *= 2.03
		y *= 2.03
		a *= 0.5
	return s / n

static func tile_noise(x: float, y: float, px := 0, py := 0, seed := 0) -> float:
	var ix := floorf(x)
	var iy := floorf(y)
	var fx := x - ix
	var fy := y - iy
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var x0 := fposmod(ix, px) if px != 0 else ix
	var x1 := fposmod(ix + 1.0, px) if px != 0 else ix + 1.0
	var y0 := fposmod(iy, py) if py != 0 else iy
	var y1 := fposmod(iy + 1.0, py) if py != 0 else iy + 1.0
	var a := RNG.rand(x0, y0, seed)
	var b := RNG.rand(x1, y0, seed)
	var c := RNG.rand(x0, y1, seed)
	var d := RNG.rand(x1, y1, seed)
	return lerp(lerp(a, b, ux), lerp(c, d, ux), uy) * 2.0 - 1.0

static func tile_fbm(x: float, y: float, px := 0, py := 0, seed := 0, octaves := 3) -> float:
	var s := 0.0
	var a := 0.5
	var n := 0.0
	var k := 1.0
	for o in octaves:
		s += tile_noise(x * k, y * k, px * k, py * k, seed + o * 101) * a
		n += a
		a *= 0.5
		k *= 2.0
	return s / n

static func loop_noise(phase: float, radius := 1.0, seed := 0) -> float:
	var a := phase * TAU
	return noise2(cos(a) * radius + 50.0, sin(a) * radius + 50.0, seed)
