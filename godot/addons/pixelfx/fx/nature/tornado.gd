extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Tornado",
	desc = "A snaking funnel of spinning wind bands under a flared, churning top that flickers with lightning; leaves and debris whirl round it front and back, dust boils at its foot.",
	tags = ["nature", "wind", "tornado", "storm", "hazard", "ground", "loop"],
	size = Vector2i(196, 168),
	origin = Vector2i(98, 152),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#141221", "#231f33", "#36314a", "#4d4762", "#68617d", "#8a839e", "#b3adc4", "#e2def0"],
		dust = ["#2a2018", "#4e3e2e", "#76624a", "#a08a6a", "#cbb894"],
		leaves = ["#4a200c", "#a8541c", "#e8962e", "#ffd27a", "#123818", "#2f7a2a", "#6cb83a", "#c8f070"],
		height = 112,
		seed = 4,
	},
}

const SY := 0.28

class Geo extends RefCounted:
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const DUR := 2.0

	var FH: float
	var ph: float

	func _init(height: float, t: float) -> void:
		FH = height
		ph = (MATH.TAU * t) / DUR

	func ax(u: float) -> float:
		return 8.5 * MATH.sin(ph - 2.6 * u) * (0.2 + 0.8 * u) + 3.0 * MATH.sin(2.0 * ph + 1.3 - 4.5 * u) * u

	func rad(u: float) -> float:
		return 3.0 + 20.0 * MATH.pow(u, 1.5) + 17.0 * MATH.pow(MATH.smooth(0.78, 1, u), 2.0)

static func geo(o: Dictionary, t: float) -> Geo:
	return Geo.new(o.height, t)

static var CACHE := {}

static func _grid(px: int, iy0: int, iy1: int, seed) -> PackedFloat64Array:
	var key := "%d:%d:%d:%s" % [px, iy0, iy1, seed]
	var hit: PackedFloat64Array = CACHE.get(key, PackedFloat64Array())
	if not hit.is_empty():
		return hit
	var g := PackedFloat64Array()
	g.resize(px * (iy1 - iy0 + 1))
	for iy in range(iy0, iy1 + 1):
		var o := (iy - iy0) * px
		for mx in px:
			g[o + mx] = RNG.rand(float(mx), float(iy), seed)
	CACHE[key] = g
	return g

static func body(p, C: Array, Dst: Array, g: Geo, t: float, seed) -> void:
	var FH := g.FH
	var y0 := -int(ceil(FH)) + 2
	var ry0 := int(floorf(float(y0) * 0.34))
	var nz := _grid(6, ry0, 1, seed)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var ny := 1 - y0
			var cx_a := PackedFloat64Array()
			var rad_a := PackedFloat64Array()
			cx_a.resize(ny)
			rad_a.resize(ny)
			for yi in ny:
				var u := -float(y0 + yi) / FH
				cx_a[yi] = g.ax(u)
				rad_a[yi] = g.rad(u)
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			var d_i := PackedInt32Array()
			d_i.resize(Dst.size())
			for di in Dst.size():
				d_i[di] = int(Dst[di])
			nat.nature_tornado_body(p.C, c_i, d_i, nz, cx_a, rad_a, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, FH, y0, ry0, t, META.duration, int(seed))
			return
	for y in range(y0, 1):
		var u := -float(y) / FH
		var cx := g.ax(u)
		var r := g.rad(u)
		var K := 2 + (1 if RNG.rand(y, seed) < 0.35 else 0)
		var rot := (MATH.TAU * K * t) / META.duration
		var fade := minf(1.0, u * 8.0 + 0.25) * (1.0 - MATH.smooth(0.9, 1.02, u))
		var vy := y * 0.34
		var ly := floorf(vy)
		var fy := vy - ly
		var uy := fy * fy * (3.0 - 2.0 * fy)
		var oy := (int(ly) - ry0) * 6
		for x in range(int(floor(cx - r)), int(ceil(cx + r)) + 1):
			var c := (x + 0.5 - cx) / r
			if absf(c) > 1.0:
				continue
			var sx := ((MATH.acos(c) + rot) * 6.0) / MATH.TAU
			var jx := floorf(sx)
			var fx := sx - jx
			var ux := fx * fx * (3.0 - 2.0 * fx)
			var m0 := int(fposmod(jx, 6.0))
			var m1 := int(fposmod(jx + 1.0, 6.0))
			var a0 := nz[oy + m0]
			var a1 := nz[oy + m1]
			var a2 := nz[oy + 6 + m0]
			var a3 := nz[oy + 6 + m1]
			var e0 := a0 + (a1 - a0) * ux
			var e1 := a2 + (a3 - a2) * ux
			var n := (e0 + (e1 - e0) * uy) * 2.0 - 1.0
			var v := -c * 0.55 + 0.15 + n * 0.55
			var col: int
			if v > 0.6:
				col = C[6]
			elif v > 0.28:
				col = C[5]
			elif v > -0.05:
				col = C[4]
			elif v > -0.4:
				col = C[3]
			else:
				col = C[2]
			if u < 0.3:
				col = COLOR.mix(col, Dst[3] if v > 0.3 else (Dst[2] if v > -0.2 else Dst[1]), 0.7 * (1.0 - u / 0.3))
			p.blend(x, y, col, (0.14 + 0.36 * sqrt(1.0 - c * c)) * fade)

static func bands(p, C: Array, g: Geo, t: float, seed, back: bool) -> void:
	var FH := g.FH
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var cx_a := PackedFloat64Array()
			var r_a := PackedFloat64Array()
			var y0_a := PackedFloat64Array()
			var head_a := PackedFloat64Array()
			var span_a := PackedFloat64Array()
			var lvl_a := PackedFloat64Array()
			var heads := []
			for j in 58:
				var R = RNG.rng(seed, j)
				var u: float = (j + R.range(0.1, 0.9)) / 58.0
				var K: int = R.int_r(2, 4)
				var span: float = R.range(0.7, 2.1)
				var lvl: float = R.next()
				var cx := g.ax(u)
				var r := g.rad(u) * R.range(1.0, 1.1)
				var y0 := -u * FH
				var head: float = R.range(0, MATH.TAU) + (MATH.TAU * K * t) / META.duration
				if u > 0.97:
					continue
				cx_a.append(cx)
				r_a.append(r)
				y0_a.append(y0)
				head_a.append(head)
				span_a.append(span)
				lvl_a.append(lvl)
				if not back and lvl > 0.6 and MATH.sin(head) > 0.0:
					heads.append([cx + r * MATH.cos(head), y0 + r * SY * MATH.sin(head)])
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			nat.nature_tornado_bands(p.C, c_i, cx_a, r_a, y0_a, head_a, span_a, lvl_a, PackedInt32Array([p.w, p.h, p.ox, p.oy, cx_a.size(), 1 if back else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, SY]))
			for hd in heads:
				p.dot(hd[0], hd[1], COLOR.WHITE)
				p.glow(hd[0], hd[1], 5, C[6], 0.3)
			return
	for j in 58:
		var R = RNG.rng(seed, j)
		var u: float = (j + R.range(0.1, 0.9)) / 58.0
		var K: int = R.int_r(2, 4)
		var span: float = R.range(0.7, 2.1)
		var lvl: float = R.next()
		var cx := g.ax(u)
		var r := g.rad(u) * R.range(1.0, 1.1)
		var y0 := -u * FH
		var head: float = R.range(0, MATH.TAU) + (MATH.TAU * K * t) / META.duration
		if u > 0.97:
			continue
		var s := 0.0
		while s <= span:
			var th := head - s
			var sn := MATH.sin(th)
			if (sn > 0.0) == back:
				s += 0.5 / maxf(2.0, r)
				continue
			var k := s / span
			var x := cx + r * MATH.cos(th)
			var y := y0 + r * SY * sn
			var lit := MATH.cos(th) < 0.2
			var i: int
			if lvl < 0.18:
				i = 2
			elif k < 0.15 and lvl > 0.55:
				i = 7
			elif k < 0.45:
				i = 6 if lit else 5
			else:
				i = 5 if lit else 4
			if back:
				i = maxi(1, i - 2)
			if k < 0.5:
				p.dot(x, y, C[i])
			else:
				p.blend(x, y, C[i], 2.0 * (1.0 - k))
			s += 0.5 / maxf(2.0, r)
		if not back and lvl > 0.6 and MATH.sin(head) > 0.0:
			var hx := cx + r * MATH.cos(head)
			var hy := y0 + r * SY * MATH.sin(head)
			p.dot(hx, hy, COLOR.WHITE)
			p.glow(hx, hy, 5, C[6], 0.3)

static func blob(p, cx: float, cy: float, rx: float, ry: float, c, a: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var aa: float = a * p.fade
			if c != 0 and c != null and aa > 0.004:
				nat.ellipse_blend(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, cx, cy, rx, ry, int(c), aa)
			return
	for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
		for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				p.blend(x, y, c, a)

static func crown(p, C: Array, g: Geo, t: float, seed, back: bool, flash: float) -> void:
	var FH := g.FH
	var cx := g.ax(1.0)
	var r := g.rad(1.0)
	var lit_c := func(c: int) -> int: return COLOR.mix(c, C[7], flash * 0.6)
	var y0 := -FH - 3.0
	if back:
		blob(p, cx, y0 + 1, r * 0.85, 6, C[1], 0.6)
		blob(p, cx - 4, y0 - 3, r * 0.6, 3.5, lit_c.call(C[3]), 0.45)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			nat.nature_tornado_crown(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if back else 0, int(seed)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, FH, cx, r, t, META.duration, flash, SY]))
			return
	for j in 16:
		var R = RNG.rng(seed, j)
		var rr: float = r * R.range(0.4, 1.15)
		var K: int = R.int_r(1, 2)
		var span: float = R.range(1.4, 2.8)
		var head: float = R.range(0, MATH.TAU) + (MATH.TAU * K * t) / META.duration
		var th0: float = R.range(3.2, 6)
		var lift: float = R.range(-4, 3) - (1.0 - rr / (r * 1.15)) * 5.0
		var s2 := 0.0
		while s2 <= span:
			var th := head - s2
			var sn := MATH.sin(th)
			if (sn > 0.0) == back:
				s2 += 0.6 / rr
				continue
			var k := s2 / span
			var th2 := th0 * MATH.sin(PI * MATH.pow(1.0 - k, 0.7))
			var x := cx + rr * MATH.cos(th)
			var y := y0 + lift + rr * SY * sn
			var T := maxi(1, int(MATH.jround(th2)))
			var d := 1 if back else 0
			var is_lit := MATH.cos(th) < 0.3
			for i in T:
				var c: int
				if i == 0:
					c = lit_c.call(C[(6 if is_lit else 5) - d])
				elif i == T - 1 and T > 2:
					c = C[1]
				else:
					c = lit_c.call(C[(4 if i == 1 else 3) - d])
				p.blend(x, y - T / 2.0 + i, c, (0.55 + 0.35 * (1.0 - k)) * (0.75 if back else 1.0))
			s2 += 0.6 / rr

static func debris(p, C: Array, L: Array, g: Geo, t: float, seed, back: bool, S: Array) -> void:
	var FH := g.FH
	FLY.cycle(t, META.duration, 24, seed, func(q: RNG.Rng) -> float: return q.range(1.3, 1.95), func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var k := age / life
		var sk: float = R.range(0.15, 0.3)
		var q := MATH.clamp((k - sk) / (1.0 - sk))
		var u := MATH.lerp(0.03, 0.98, MATH.pow(q, 0.85))
		var th: float = R.range(0, MATH.TAU) + R.range(2, 3.2) * MATH.TAU * k
		var sn := MATH.sin(th)
		if (sn > 0.0) == back:
			return
		var fling := MATH.smooth(0.78, 1, q)
		var inward := 1.0 - MATH.smooth(0, sk, k)
		var far: float = R.range(26, 44)
		var rr := MATH.lerp(minf(68.0, g.rad(u) * (1.12 + fling * 1.1) + R.range(2, 7)), far, inward)
		var x := g.ax(u) + rr * MATH.cos(th)
		var y := minf(-1.0, -u * FH + rr * SY * sn - fling * 8.0)
		var a := minf(1.0, k * 8.0) * (1.0 - MATH.smooth(0.85, 1, k))
		var kind: float = R.next()
		var spin: float = R.range(-14, 14) * age
		var dk := 1 if back else 0
		if kind < 0.62:
			var o: int = 0 if R.next() < 0.5 else 4
			var pal := [L[o], L[o + 1], L[o + 2 - dk], L[o + 3 - dk]]
			LIB.draw_leaf(p, x, y, R.range(6, 9), R.range(1.8, 2.6), spin, age * R.range(5, 10), pal, a)
		elif kind < 0.8:
			var ca := MATH.cos(spin) * 2.5
			var sa := MATH.sin(spin) * 2.5
			p.line(x - ca, y - sa, x + ca, y + sa, L[0] if back else L[1], a)
			p.dot(x + ca, y + sa, L[2], a)
		else:
			LIB.draw_rock(p, x, y, R.range(1.6, 2.6), spin, LIB.stone_shape(R, 5), S, a))

static func skirt(p, D: Array, g: Geo, t: float, seed, back: bool) -> void:
	var cx0 := g.ax(0.0)
	FLY.cycle(t, META.duration, 40, seed, func(q: RNG.Rng) -> float: return q.range(0.7, 1.3), func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var k := age / life
		var th: float = R.range(0, MATH.TAU) + R.range(5, 9) * age
		var sn := MATH.sin(th)
		if (sn > 0.0) == back:
			return
		var rr := 4.0 + k * R.range(14, 28)
		var x := cx0 + rr * MATH.cos(th)
		var y := -1.5 - k * R.range(4, 16) + rr * 0.3 * sn
		var s := R.range(3, 6) * (0.6 + 0.8 * k)
		var a := minf(1.0, k * 6.0) * (1.0 - k) * 0.6
		p.disc(x, y + s * 0.2, s, D[1] if back else D[2], a)
		p.disc(x - s * 0.2, y - s * 0.3, s * 0.55, D[2] if back else D[3], a * 0.8))
	if back:
		return
	FLY.cycle(t, META.duration, 16, seed + 7, func(q: RNG.Rng) -> float: return q.range(0.35, 0.6), func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var th: float = R.range(0, MATH.TAU)
		var v: float = R.range(25, 55)
		var x := cx0 + MATH.cos(th) * (4.0 + v * age)
		var y := MATH.sin(th) * 2.0 - R.range(40, 80) * age + 260.0 * age * age
		if y < 0.5:
			p.dot(x, minf(0.0, y), D[3] if R.next() < 0.5 else D[4], 1.0 - age / life))
	for j in 7:
		var R = RNG.rng(seed + 3, j)
		var rr: float = R.range(12, 28)
		var th0: float = R.range(0, MATH.TAU) + (MATH.TAU * 3.0 * t) / META.duration
		var span: float = R.range(0.5, 1.1)
		var s := 0.0
		while s < span:
			var th := th0 - s
			p.dot(cx0 + rr * MATH.cos(th), 0.5 + rr * 0.18 * MATH.sin(th), D[3] if s < span * 0.4 else D[2], 1.0 - s / span)
			s += 0.6 / rr

static func flash_at(t: float) -> float:
	var q := t / META.duration
	return maxf(0.0, 1.0 - absf(q - 0.62) / 0.025) + 0.6 * maxf(0.0, 1.0 - absf(q - 0.69) / 0.015)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 8)
	var D = COLOR.fit(o.dust, 5)
	var g := geo(o, t)
	var f := flash_at(t)
	skirt(p, D, g, t, o.seed * 5 + 1, true)
	crown(p, C, g, t, o.seed * 7 + 2, true, f)
	bands(p, C, g, t, o.seed * 3 + 5, true)
	debris(p, C, COLOR.fit(o.leaves, 8), g, t, o.seed * 11 + 3, true, C)
	body(p, C, D, g, t, o.seed)

static func draw(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 8)
	var D = COLOR.fit(o.dust, 5)
	var g := geo(o, t)
	var f := flash_at(t)
	var cx := g.ax(1.0)
	bands(p, C, g, t, o.seed * 3 + 5, false)
	crown(p, C, g, t, o.seed * 7 + 2, false, f)
	skirt(p, D, g, t, o.seed * 5 + 1, false)
	debris(p, C, COLOR.fit(o.leaves, 8), g, t, o.seed * 11 + 3, false, C)
	p.glow_line(g.ax(0.1), -g.FH * 0.1, cx, -g.FH * 0.9, 26, C[5], 0.08)
	p.glow(g.ax(0), -2, 30, D[3], 0.12)
	if f > 0.05:
		var R = RNG.rng(o.seed, 99, int(floor(t / META.duration * 7.0)))
		var path := SH.bolt(R, cx - 18, -g.FH - 6, cx + 16, -g.FH + 2, { jag = 0.3, depth = 3 })
		p.polyline(path, COLOR.WHITE if f > 0.6 else C[7], minf(1.0, f * 1.5))
		p.glow(cx, -g.FH - 2, 70, C[7], 0.45 * f)
