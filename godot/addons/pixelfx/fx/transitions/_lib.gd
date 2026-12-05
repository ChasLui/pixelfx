extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")

const W := 320
const H := 180

static var _clips := {}
static var _fc_px := PackedFloat64Array()
static var _fc_py := PackedFloat64Array()

class Clipped extends "res://addons/pixelfx/core/painter.gd":
	const W := 320
	const H := 180
	var exact := false

	func inside(sx: int, sy: int) -> bool:
		var lx := fromX(sx + 0.5, sy + 0.5)
		var ly := fromY(sx + 0.5, sy + 0.5)
		return lx >= 0.0 and ly >= 0.0 and lx < W and ly < H

	func put(sx: int, sy: int, c, a := 1.0) -> void:
		if exact or inside(sx, sy):
			super.put(sx, sy, c, a)

	func add(sx: int, sy: int, c, k := 1.0) -> void:
		if exact or inside(sx, sy):
			super.add(sx, sy, c, k)

	func blend_px(sx: int, sy: int, c, a: float) -> void:
		if exact or inside(sx, sy):
			super.blend_px(sx, sy, c, a)

static func clip_to(p):
	var q = _clips.get(p)
	if q == null:
		q = Clipped.new(p.frame)
		_clips[p] = q
	q.reset()
	q.tx = p.tx
	q.ty = p.ty
	q.fx = p.fx
	q.cs = p.cs
	q.sn = p.sn
	q.fade = p.fade
	q.lightK = p.lightK
	q.layer = p.layer
	q.exact = p.tx == 0.0 and p.ty == 0.0 and p.fx == 1.0 and p.cs == 1.0 and p.sn == 0.0 and p.ox == 0 and p.oy == 0 and p.w == W and p.h == H
	return q

static func unrotated(p) -> bool:
	return p.sn == 0.0 and p.cs == 1.0

static func col0(p) -> int:
	return int(floor(p.tx + 0.5)) if p.fx > 0.0 else int(floor(p.tx - 0.5))

static func rect(p, x: float, y: float, w: float, h: float, c) -> void:
	if not unrotated(p):
		p.rect(x, y, w, h, c)
		return
	var X0 := int(M.jround(x))
	var X1 := int(M.jround(x + w))
	var Y0 := int(M.jround(y))
	var Y1 := int(M.jround(y + h))
	var fx := int(p.fx)
	var b := col0(p)
	if p.fade >= 1.0 and c != 0 and c != null:
		var Cbuf: PackedInt32Array = p.C
		var PW: int = p.w
		var PH: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var ci: int = int(c)
		if fx == 1 and b == 0 and pox == 0 and poy == 0 and X0 == 0 and X1 == PW and Y0 == 0 and Y1 == PH:
			Cbuf.fill(ci)
			return
		if not p._clipped and (not (p is Clipped) or p.exact):
			var nat = p._get_nat()
			if nat != null:
				nat.rect_const(Cbuf, PW, PH, pox, poy, p.tx, p.ty, p.fx, X0, Y0, X1, Y1, ci, 1.0)
				return
		for yy in range(Y0, Y1):
			var sy := int(floor(p.ty + yy + 0.5)) - poy
			if sy < 0 or sy >= PH:
				continue
			var row := sy * PW
			for xx in range(X0, X1):
				var sx := b + fx * xx - pox
				if sx >= 0 and sx < PW:
					Cbuf[row + sx] = ci
		return
	for yy in range(Y0, Y1):
		var sy := int(floor(p.ty + yy + 0.5))
		for xx in range(X0, X1):
			p.put(b + fx * xx, sy, c, 1.0)

static func fill_convex(p, pts: Array, c, a := 1.0) -> void:
	var y0 := INF
	var y1 := -INF
	for pt in pts:
		y0 = minf(y0, pt[1])
		y1 = maxf(y1, pt[1])
	var r0 := maxi(0, int(ceil(y0 - 0.5)))
	var r1 := mini(H - 1, int(floor(y1 - 0.5)))
	var n := pts.size()
	var fc := c is Callable
	var flat := unrotated(p)
	if not fc and flat and n >= 3 and c != 0 and c != null and not p._clipped and (not (p is Clipped) or p.exact):
		var nat_fc = p._get_nat()
		if nat_fc != null:
			if _fc_px.size() < n:
				_fc_px.resize(n)
				_fc_py.resize(n)
			for i in n:
				_fc_px[i] = float(pts[i][0])
				_fc_py[i] = float(pts[i][1])
			nat_fc.transitions_fill_convex(p.C, _fc_px, _fc_py, PackedInt32Array([n, p.w, p.h, p.ox, p.oy, int(c), W, H]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(a)]))
			return
	var fx := int(p.fx)
	var b := col0(p)
	for y in range(r0, r1 + 1):
		var yc := y + 0.5
		var xl := INF
		var xr := -INF
		var j := n - 1
		for i in n:
			var xi: float = pts[i][0]
			var yi: float = pts[i][1]
			var xj: float = pts[j][0]
			var yj: float = pts[j][1]
			if (yi > yc) != (yj > yc):
				var x := xi + ((yc - yi) * (xj - xi)) / (yj - yi)
				xl = minf(xl, x)
				xr = maxf(xr, x)
			j = i
		var c0 := maxi(0, int(ceil(xl - 0.5)))
		var c1 := mini(W - 1, int(floor(xr - 0.5)))
		if flat:
			var sy := int(floor(p.ty + yc))
			for x in range(c0, c1 + 1):
				var col = c.call(x + 0.5, yc) if fc else c
				if col != 0 and col != null:
					p.put(b + fx * x, sy, col, a)
		else:
			for x in range(c0, c1 + 1):
				var col = c.call(x + 0.5, yc) if fc else c
				if col != 0 and col != null:
					p.dot(x, y, col, a)

static func half_plane(pts: Array, cx: float, cy: float, nx: float, ny: float) -> Array:
	var out := []
	var n := pts.size()
	for i in n:
		var a: Array = pts[i]
		var b: Array = pts[(i + 1) % n]
		var sa: float = (a[0] - cx) * nx + (a[1] - cy) * ny
		var sb: float = (b[0] - cx) * nx + (b[1] - cy) * ny
		if sa >= 0.0:
			out.append(a)
		if (sa >= 0.0) != (sb >= 0.0):
			var k := sa / (sa - sb)
			out.append([a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k])
	return out

class Field extends RefCounted:
	var f := PackedFloat32Array()
	var g := PackedFloat32Array()
	var ny := PackedFloat32Array()
	var lo := INF
	var hi := -INF
	var order := PackedInt32Array()
	var sorted := PackedFloat32Array()
	var ox := 0.0
	var oy := 0.0

	func below(v: float) -> int:
		var a := 0
		var b := sorted.size()
		while a < b:
			var m := (a + b) >> 1
			if sorted[m] < v:
				a = m + 1
			else:
				b = m
		return a

static func field(fn: Callable, gmin := 0.45, gmax := 3.0) -> Field:
	var fd := Field.new()
	var n := W * H
	fd.f.resize(n)
	fd.g.resize(n)
	fd.ny.resize(n)
	for y in H:
		for x in W:
			var v: float = fn.call(x + 0.5, y + 0.5)
			fd.f[y * W + x] = v
			if v < fd.lo:
				fd.lo = v
			if v > fd.hi:
				fd.hi = v
	for y in H:
		for x in W:
			var xa := maxi(0, x - 1)
			var xb := mini(W - 1, x + 1)
			var ya := maxi(0, y - 1)
			var yb := mini(H - 1, y + 1)
			var i := y * W + x
			var gx: float = (fd.f[y * W + xb] - fd.f[y * W + xa]) / float(xb - xa)
			var gy: float = (fd.f[yb * W + x] - fd.f[ya * W + x]) / float(yb - ya)
			var L := sqrt(gx * gx + gy * gy)
			fd.g[i] = 1.0 / M.clamp(L, gmin, gmax)
			fd.ny[i] = gy / L if L > 1e-6 else 0.0
	var vals := []
	vals.resize(n)
	var idx := []
	idx.resize(n)
	for i in n:
		idx[i] = i
		vals[i] = fd.f[i]
	idx.sort_custom(func(a: int, b: int) -> bool:
		if vals[a] == vals[b]:
			return a < b
		return vals[a] < vals[b])
	fd.order.resize(n)
	fd.sorted.resize(n)
	for k in n:
		fd.order[k] = idx[k]
		fd.sorted[k] = fd.f[idx[k]]
	return fd

class Pix extends RefCounted:
	const W := 320
	var p
	var fast := false
	var sx := 0
	var sy := 0
	var i0 := 0

	func _init(pp) -> void:
		p = pp
		fast = pp.sn == 0.0 and pp.cs == 1.0

	func at(i: int) -> void:
		if fast:
			sx = int(floor(p.tx + (float(i % W) + 0.5) * p.fx))
			sy = int(floor(p.ty + floorf(float(i) / float(W)) + 0.5))
		else:
			i0 = i

	func put(c, a := 1.0) -> void:
		if fast:
			p.put(sx, sy, c, a)
		else:
			p.dot(float(i0 % W) + 0.5, floorf(float(i0) / float(W)) + 0.5, c, a)

	func add(c, k := 1.0) -> void:
		if fast:
			p.add(sx, sy, c, k)
		else:
			p.light(float(i0 % W) + 0.5, floorf(float(i0) / float(W)) + 0.5, c, k)

	func blend(c, a: float) -> void:
		if fast:
			p.blend_px(sx, sy, c, a)
		else:
			p.blend(float(i0 % W) + 0.5, floorf(float(i0) / float(W)) + 0.5, c, a)

static func pixels(p) -> Pix:
	return Pix.new(p)

static func glint(p, x: float, y: float, L: float, ang: float, c1: int, c2: int, a := 1.0) -> void:
	if L < 0.8 or a <= 0.0:
		return
	if not p._clipped and (not (p is Clipped) or p.exact) and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.transitions_glint(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, c1, c2, int(C.WHITE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, L, ang, a]))
			p.glow(x, y, 4.0 + L * 1.4, c1, 0.5 * a)
			p.glow(x, y, 2.0 + L * 0.5, C.WHITE, 0.4 * a)
			return
	for i in 8:
		var diag := i % 2 == 1
		var an := ang + (i * M.TAU) / 8.0
		var ln := L * 0.42 if diag else L
		var ca := M.cos(an)
		var sa := M.sin(an)
		var d := 0.0
		while d <= ln:
			var u := d / ln
			var c: int
			if diag:
				c = c1 if u < 0.5 else c2
			else:
				c = C.WHITE if u < 0.3 else (c1 if u < 0.65 else c2)
			p.dot(x + ca * d, y + sa * d, c, a * (1.0 if u < 0.7 else 1.0 - (u - 0.7) / 0.35))
			if not diag and u < 0.22 and L > 4.0:
				p.dot(x + ca * d - sa, y + sa * d + ca, c1, a)
				p.dot(x + ca * d + sa, y + sa * d - ca, c1, a)
			d += 0.5
	p.dot(x, y, C.WHITE, a)
	p.glow(x, y, 4.0 + L * 1.4, c1, 0.5 * a)
	p.glow(x, y, 2.0 + L * 0.5, C.WHITE, 0.4 * a)

static func life_left(life: float, t: float, end: float) -> float:
	return minf(life, end - t)
