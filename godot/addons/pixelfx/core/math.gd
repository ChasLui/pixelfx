extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const IEEE = preload("res://addons/pixelfx/core/ieee.gd")
const LIBM = preload("res://addons/pixelfx/core/libm.gd")

const TAU := PI * 2.0
const INV_LN2 := 1.4426950408889634
static var _tile_cache := {}
static var _nat = null
static var _nat_checked := false

static func _get_nat():
	if not _nat_checked:
		_nat_checked = true
		if OS.get_environment("PFX_NO_NATIVE").is_empty() and ClassDB.class_exists(&"PixelfxNative"):
			_nat = ClassDB.instantiate(&"PixelfxNative")
	return _nat

static func sin(x: float) -> float:
	return LIBM.isin(x)

static func cos(x: float) -> float:
	return LIBM.icos(x)

static func tan(x: float) -> float:
	return LIBM.itan(x)

static func asin(x: float) -> float:
	return LIBM.iasin(x)

static func acos(x: float) -> float:
	return LIBM.iacos(x)

static func atan(x: float) -> float:
	return LIBM.iatan(x)

static func atan2(y: float, x: float) -> float:
	return LIBM.iatan2(y, x)

static func exp(x: float) -> float:
	return LIBM.iexp(x)

static func log(x: float) -> float:
	return LIBM.ilog(x)

static func log2(x: float) -> float:
	return LIBM.ilog(x) * INV_LN2

static func cbrt(x: float) -> float:
	if x == 0.0:
		return x
	return -LIBM.ipow(-x, 1.0 / 3.0) if x < 0.0 else LIBM.ipow(x, 1.0 / 3.0)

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
			var q2 := -2.0 * t + 2.0
			return 2.0 * t * t if t < 0.5 else 1.0 - q2 * q2 * 0.5
		"inCubic":
			return t * t * t
		"outCubic":
			var oc := 1.0 - t
			return 1.0 - oc * oc * oc
		"inOutCubic":
			var ic := -2.0 * t + 2.0
			return 4.0 * t * t * t if t < 0.5 else 1.0 - ic * ic * ic * 0.5
		"inQuart":
			var t2 := t * t
			return t2 * t2
		"outQuart":
			var oq := 1.0 - t
			var oq2 := oq * oq
			return 1.0 - oq2 * oq2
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

static func _h2(x: int, seed: int) -> float:
	var h: int = 0x9e3779b9
	h = ((h ^ (x & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
	h = h ^ (h >> 13)
	h = (h * -1028477387) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	h = ((h ^ (seed & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
	h = h ^ (h >> 13)
	h = (h * -1028477387) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return h / 4294967296.0

static func _h3(x: int, y: int, seed: int) -> float:
	var h: int = 0x9e3779b9
	h = ((h ^ (x & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
	h = h ^ (h >> 13)
	h = (h * -1028477387) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	h = ((h ^ (y & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
	h = h ^ (h >> 13)
	h = (h * -1028477387) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	h = ((h ^ (seed & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
	h = h ^ (h >> 13)
	h = (h * -1028477387) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return h / 4294967296.0

static func noise(x: float, seed := 0) -> float:
	var i := int(floor(x))
	var f := x - i
	var u := f * f * (3.0 - 2.0 * f)
	var a := _h2(i, seed)
	var b := _h2(i + 1, seed)
	return (a + (b - a) * u) * 2.0 - 1.0

static func noise2(x: float, y: float, seed := 0) -> float:
	var ix := int(floor(x))
	var iy := int(floor(y))
	var fx := x - ix
	var fy := y - iy
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var a := _h3(ix, iy, seed)
	var b := _h3(ix + 1, iy, seed)
	var c := _h3(ix, iy + 1, seed)
	var d := _h3(ix + 1, iy + 1, seed)
	var ab := a + (b - a) * ux
	var cd := c + (d - c) * ux
	return (ab + (cd - ab) * uy) * 2.0 - 1.0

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
	var ix := int(floor(x))
	var iy := int(floor(y))
	var fx := x - ix
	var fy := y - iy
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var iseed := int(seed)
	var ipx := int(px)
	var ipy := int(py)
	var x0: int = ((ix % ipx) + ipx) % ipx if ipx != 0 else ix
	var x1: int = (((ix + 1) % ipx) + ipx) % ipx if ipx != 0 else ix + 1
	var y0: int = ((iy % ipy) + ipy) % ipy if ipy != 0 else iy
	var y1: int = (((iy + 1) % ipy) + ipy) % ipy if ipy != 0 else iy + 1
	if ipx > 0 and ipy > 0 and ipx * ipy <= 4096:
		var key := (ipx << 40) | (ipy << 24) | (iseed & 0xFFFFFF)
		var g: PackedFloat64Array
		if _tile_cache.has(key):
			g = _tile_cache[key]
		else:
			if _tile_cache.size() > 256:
				_tile_cache.clear()
			g = PackedFloat64Array()
			g.resize(ipx * ipy)
			for gy in ipy:
				var row := gy * ipx
				for gx in ipx:
					g[row + gx] = _h3(gx, gy, iseed)
			_tile_cache[key] = g
		var r0 := y0 * ipx
		var r1 := y1 * ipx
		var a := g[r0 + x0]
		var b := g[r0 + x1]
		var c := g[r1 + x0]
		var d := g[r1 + x1]
		var ab := a + (b - a) * ux
		var cd := c + (d - c) * ux
		return (ab + (cd - ab) * uy) * 2.0 - 1.0
	var a2 := _h3(x0, y0, iseed)
	var b2 := _h3(x1, y0, iseed)
	var c2 := _h3(x0, y1, iseed)
	var d2 := _h3(x1, y1, iseed)
	var ab2 := a2 + (b2 - a2) * ux
	var cd2 := c2 + (d2 - c2) * ux
	return (ab2 + (cd2 - ab2) * uy) * 2.0 - 1.0

static func tile_fbm(x: float, y: float, px := 0, py := 0, seed := 0, octaves := 3) -> float:
	var s := 0.0
	var a := 0.5
	var n := 0.0
	var k := 1.0
	for o in octaves:
		s += tile_noise(x * k, y * k, int(px * k), int(py * k), seed + o * 101) * a
		n += a
		a *= 0.5
		k *= 2.0
	return s / n

static func tile_fbm_row(out: PackedFloat64Array, x0: float, dx: float, count: int, y: float, px := 0, py := 0, seed := 0, octaves := 3) -> void:
	var nat = _get_nat()
	if nat != null:
		nat.tile_fbm_row(out, x0, dx, count, y, int(px), int(py), int(seed), octaves)
		return
	var amp := 0.5
	var norm := 0.0
	var k := 1.0
	for o in octaves:
		var ty := y * k
		var iy := int(floor(ty))
		var fy := ty - float(iy)
		var uy := fy * fy * (3.0 - 2.0 * fy)
		var ipx := int(px * k)
		var ipy := int(py * k)
		var iseed := int(seed) + o * 101
		var y0: int = ((iy % ipy) + ipy) % ipy if ipy != 0 else iy
		var y1: int = (((iy + 1) % ipy) + ipy) % ipy if ipy != 0 else iy + 1
		var prev_ix := -2147483647
		var a := 0.0
		var ba := 0.0
		var c := 0.0
		var dc := 0.0
		var first := o == 0
		if ipx > 0 and ipy > 0 and ipx * ipy <= 4096:
			var key := (ipx << 40) | (ipy << 24) | (iseed & 0xFFFFFF)
			var g: PackedFloat64Array
			if _tile_cache.has(key):
				g = _tile_cache[key]
			else:
				if _tile_cache.size() > 256:
					_tile_cache.clear()
				g = PackedFloat64Array()
				g.resize(ipx * ipy)
				for gy in ipy:
					var r := gy * ipx
					for gx in ipx:
						g[r + gx] = _h3(gx, gy, iseed)
				_tile_cache[key] = g
			var r0 := y0 * ipx
			var r1 := y1 * ipx
			for i in count:
				var tx := (x0 + float(i) * dx) * k
				var ix := int(floor(tx))
				if ix != prev_ix:
					prev_ix = ix
					var gx0 := ((ix % ipx) + ipx) % ipx
					var gx1 := (((ix + 1) % ipx) + ipx) % ipx
					a = g[r0 + gx0]
					ba = g[r0 + gx1] - a
					c = g[r1 + gx0]
					dc = g[r1 + gx1] - c
				var fx := tx - float(ix)
				var ux := fx * fx * (3.0 - 2.0 * fx)
				var ab := a + ba * ux
				var v := ((ab + (c + dc * ux - ab) * uy) * 2.0 - 1.0) * amp
				if first:
					out[i] = v
				else:
					out[i] += v
		else:
			for i in count:
				var tx := (x0 + float(i) * dx) * k
				var ix := int(floor(tx))
				if ix != prev_ix:
					prev_ix = ix
					var gx0: int = ((ix % ipx) + ipx) % ipx if ipx != 0 else ix
					var gx1: int = (((ix + 1) % ipx) + ipx) % ipx if ipx != 0 else ix + 1
					a = _h3(gx0, y0, iseed)
					ba = _h3(gx1, y0, iseed) - a
					c = _h3(gx0, y1, iseed)
					dc = _h3(gx1, y1, iseed) - c
				var fx := tx - float(ix)
				var ux := fx * fx * (3.0 - 2.0 * fx)
				var ab := a + ba * ux
				var v := ((ab + (c + dc * ux - ab) * uy) * 2.0 - 1.0) * amp
				if first:
					out[i] = v
				else:
					out[i] += v
		norm += amp
		amp *= 0.5
		k *= 2.0
	for i in count:
		out[i] /= norm

static func fbm_row(out: PackedFloat64Array, x0: float, dx: float, count: int, y: float, seed := 0, octaves := 3) -> void:
	var nat = _get_nat()
	if nat != null:
		nat.fbm_row(out, x0, dx, count, y, int(seed), octaves)
		return
	var amp := 0.5
	var norm := 0.0
	var k := 1.0
	for o in octaves:
		var ty := y * k
		var iy := int(floor(ty))
		var fy := ty - float(iy)
		var uy := fy * fy * (3.0 - 2.0 * fy)
		var iseed := int(seed) + o * 101
		var prev_ix := -2147483647
		var a := 0.0
		var ba := 0.0
		var c := 0.0
		var dc := 0.0
		var first := o == 0
		for i in count:
			var tx := (x0 + float(i) * dx) * k
			var ix := int(floor(tx))
			if ix != prev_ix:
				prev_ix = ix
				a = _h3(ix, iy, iseed)
				ba = _h3(ix + 1, iy, iseed) - a
				c = _h3(ix, iy + 1, iseed)
				dc = _h3(ix + 1, iy + 1, iseed) - c
			var fx := tx - float(ix)
			var ux := fx * fx * (3.0 - 2.0 * fx)
			var ab := a + ba * ux
			var v := ((ab + (c + dc * ux - ab) * uy) * 2.0 - 1.0) * amp
			if first:
				out[i] = v
			else:
				out[i] += v
		norm += amp
		amp *= 0.5
		k *= 2.03
	for i in count:
		out[i] /= norm

static func loop_noise(phase: float, radius := 1.0, seed := 0) -> float:
	var a := phase * TAU
	return noise2(cos(a) * radius + 50.0, sin(a) * radius + 50.0, seed)
