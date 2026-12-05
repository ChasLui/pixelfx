extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const PAINTER = preload("res://addons/pixelfx/core/painter.gd")
const FX = preload("res://addons/pixelfx/core/fx.gd")

static func threads() -> int:
	return FX.thread_count()

static func native():
	return FX.native()

static var BAYER := PackedFloat64Array([
	(0 + 0.5) / 16.0, (8 + 0.5) / 16.0, (2 + 0.5) / 16.0, (10 + 0.5) / 16.0,
	(12 + 0.5) / 16.0, (4 + 0.5) / 16.0, (14 + 0.5) / 16.0, (6 + 0.5) / 16.0,
	(3 + 0.5) / 16.0, (11 + 0.5) / 16.0, (1 + 0.5) / 16.0, (9 + 0.5) / 16.0,
	(15 + 0.5) / 16.0, (7 + 0.5) / 16.0, (13 + 0.5) / 16.0, (5 + 0.5) / 16.0,
])

static var FIELDS := {}
static var ROW := {}

static func box(meta: Dictionary) -> Dictionary:
	var sz = meta.size
	var og = meta.origin
	return {
		x0 = -int(og[0]),
		y0 = -int(og[1]),
		x1 = int(sz[0]) - int(og[0]),
		y1 = int(sz[1]) - int(og[1]),
		w = int(sz[0]),
		h = int(sz[1]),
	}

class ClipPainter extends "res://addons/pixelfx/core/painter.gd":
	var _bx0: float
	var _by0: float
	var _bx1: float
	var _by1: float
	var _sx0: int
	var _sx1: int
	var _sy0: int
	var _sy1: int
	var _rot: bool

	func _init(src) -> void:
		super(src.frame)
		reset()
		_clipped = true
		tx = src.tx
		ty = src.ty
		fx = src.fx
		cs = src.cs
		sn = src.sn
		fade = src.fade
		lightK = src.lightK
		layer = src.layer

	func setup_box(B: Dictionary) -> void:
		_bx0 = B.x0
		_by0 = B.y0
		_bx1 = B.x1
		_by1 = B.y1
		_rot = sn != 0.0
		if not _rot:
			var a: float = toX(B.x0, 0.0)
			var b: float = toX(B.x1, 0.0)
			_sx0 = int(M.jround(minf(a, b)))
			_sx1 = int(M.jround(maxf(a, b)))
			_sy0 = int(M.jround(toY(0.0, B.y0)))
			_sy1 = int(M.jround(toY(0.0, B.y1)))
		return

	func _ok(sx: int, sy: int) -> bool:
		if not _rot:
			return sx >= _sx0 and sx < _sx1 and sy >= _sy0 and sy < _sy1
		var lx: float = fromX(sx + 0.5, sy + 0.5)
		var ly: float = fromY(sx + 0.5, sy + 0.5)
		return lx >= _bx0 and lx < _bx1 and ly >= _by0 and ly < _by1

	func put(sx: int, sy: int, c, a := 1.0) -> void:
		if _ok(sx, sy):
			super.put(sx, sy, c, a)

	func add(sx: int, sy: int, c, k := 1.0) -> void:
		if _ok(sx, sy):
			super.add(sx, sy, c, k)

	func blend_px(sx: int, sy: int, c, a: float) -> void:
		if _ok(sx, sy):
			super.blend_px(sx, sy, c, a)

	func glow(x: float, y: float, r: float, c, k := 0.5) -> void:
		if r < 1.0 or k <= 0.004:
			return
		var x0 := maxi(int(_bx0), int(floor(x - r)))
		var x1 := mini(int(_bx1) - 1, int(ceil(x + r)))
		var y0 := maxi(int(_by0), int(floor(y - r)))
		var y1 := mini(int(_by1) - 1, int(ceil(y + r)))
		for py in range(y0, y1 + 1):
			var dy := (py + 0.5 - y) / r
			for px in range(x0, x1 + 1):
				var dx := (px + 0.5 - x) / r
				var d := dx * dx + dy * dy
				if d >= 1.0:
					continue
				var f := 1.0 - sqrt(d)
				light(px, py, c, f * f * k)

static func clip(p, meta: Dictionary):
	if p.sn == 0.0:
		var B := box(meta)
		var a: float = p.toX(B.x0, 0.0)
		var b: float = p.toX(B.x1, 0.0)
		var sx0 := int(M.jround(minf(a, b)))
		var sx1 := int(M.jround(maxf(a, b)))
		var sy0 := int(M.jround(p.toY(0.0, B.y0)))
		var sy1 := int(M.jround(p.toY(0.0, B.y1)))
		if sx0 <= p.ox and sx1 >= p.ox + p.w and sy0 <= p.oy and sy1 >= p.oy + p.h:
			return p
		var q := ClipPainter.new(p)
		q.setup_box(B)
		return q
	var q2 := ClipPainter.new(p)
	q2.setup_box(box(meta))
	return q2

static func bayer(x: float, y: float) -> float:
	return BAYER[((int(floor(y)) & 3) << 2) | (int(floor(x)) & 3)]

class Out extends RefCounted:
	var c
	var a: float = 1.0
	var b = 0
	var l = 0
	var k: float = 0.0

static func pixel_pass(p, meta: Dictionary, y0: float, y1: float, fn: Callable) -> void:
	var B := box(meta)
	var ya := maxf(float(B.y0), floor(y0))
	var yb := minf(float(B.y1) - 1.0, ceil(y1))
	if ya > yb:
		return
	var o := Out.new()
	if p.sn != 0.0:
		var q = clip(p, meta)
		for y in range(int(ya), int(yb) + 1):
			for x in range(int(B.x0), int(B.x1)):
				o.c = 0
				o.a = 1.0
				o.b = 0
				o.l = 0
				o.k = 0.0
				fn.call(x + 0.5, y + 0.5, o)
				if o.c != 0:
					if o.b != 0:
						q.blend(x, y, o.c, o.a)
					else:
						q.dot(x, y, o.c, o.a)
				if o.k > 0.0:
					q.light(x, y, o.l if o.l != 0 else o.c, o.k)
		return
	var Cbuf: PackedInt32Array = p.C
	var Lbuf: PackedInt32Array = p.L
	var lx0: PackedInt32Array = p.frame.light_x0
	var lx1: PackedInt32Array = p.frame.light_x1
	var W: int = p.w
	var fade: float = p.fade
	var lk: float = p.lightK * fade
	var fx: float = p.fx
	var sxf0: float = p.tx + (int(B.x0) + 0.5) * fx
	var ly_min: int = p.h
	var ly_max: int = -1
	for yy in range(int(ya), int(yb) + 1):
		var sy := int(floor(p.ty + yy + 0.5))
		var ry: int = sy - p.oy
		if ry < 0 or ry >= p.h:
			continue
		var row: int = ry * W
		var by := (sy & 3) << 2
		var sxf := sxf0
		var rmin: int = W
		var rmax: int = -1
		for xx in range(int(B.x0), int(B.x1)):
			var sx := int(floor(sxf))
			sxf += fx
			var rx: int = sx - p.ox
			if rx < 0 or rx >= W:
				continue
			o.c = 0
			o.a = 1.0
			o.b = 0
			o.l = 0
			o.k = 0.0
			fn.call(xx + 0.5, yy + 0.5, o)
			var j: int = row + rx
			if o.c != 0:
				var a: float = o.a * fade
				if o.b != 0:
					if a > 0.004:
						var d: int = Cbuf[j]
						var cc: int = o.c
						if d == 0:
							Cbuf[j] = ((int(a * 255.0) & 255) << 24) | (cc & 0xffffff)
						else:
							var da := ((d >> 24) & 255) / 255.0
							var oa := a + da * (1.0 - a)
							var k := a / oa
							var ik := 1.0 - k
							var cb := int(((cc >> 16) & 255) * k + ((d >> 16) & 255) * ik) & 255
							var cg := int(((cc >> 8) & 255) * k + ((d >> 8) & 255) * ik) & 255
							var cr := int((cc & 255) * k + (d & 255) * ik) & 255
							Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
				elif a >= 1.0 or a > BAYER[by | (sx & 3)]:
					Cbuf[j] = o.c
			if o.k > 0.0:
				var k2: float = o.k * lk
				if k2 > 0.004:
					var lc: int = o.l if o.l != 0 else o.c
					var dl: int = Lbuf[j]
					var r := int(minf(255.0, (dl & 255) + (lc & 255) * k2))
					var g := int(minf(255.0, ((dl >> 8) & 255) + ((lc >> 8) & 255) * k2))
					var b := int(minf(255.0, ((dl >> 16) & 255) + ((lc >> 16) & 255) * k2))
					Lbuf[j] = (255 << 24) | (b << 16) | (g << 8) | r
					if rx < rmin:
						rmin = rx
					if rx > rmax:
						rmax = rx
		if rmin <= rmax:
			if rmin < lx0[ry]:
				lx0[ry] = rmin
			if rmax > lx1[ry]:
				lx1[ry] = rmax
			if ry < ly_min:
				ly_min = ry
			if ry > ly_max:
				ly_max = ry
	if ly_min <= ly_max:
		if ly_min < p.frame.light_y0:
			p.frame.light_y0 = ly_min
		if ly_max > p.frame.light_y1:
			p.frame.light_y1 = ly_max
		p.frame.has_light = true

static func _row_buffers(w: int) -> Dictionary:
	if ROW.is_empty() or ROW.w != w:
		var c := PackedInt32Array()
		c.resize(w)
		var a := PackedFloat64Array()
		a.resize(w)
		var b := PackedInt32Array()
		b.resize(w)
		var l := PackedInt32Array()
		l.resize(w)
		var k := PackedFloat64Array()
		k.resize(w)
		ROW = { w = w, c = c, a = a, b = b, l = l, k = k }
	return ROW

static func row_pass(p, meta: Dictionary, y0: float, y1: float, fn: Callable) -> void:
	var B := box(meta)
	var w: int = B.w
	var bx0: int = B.x0
	var ya := maxf(float(B.y0), floor(y0))
	var yb := minf(float(B.y1) - 1.0, ceil(y1))
	_row_buffers(w)
	var rc: PackedInt32Array = ROW.c
	var ra: PackedFloat64Array = ROW.a
	var rb: PackedInt32Array = ROW.b
	var rl: PackedInt32Array = ROW.l
	var rk: PackedFloat64Array = ROW.k
	if p.sn != 0.0:
		var q = clip(p, meta)
		for y in range(int(ya), int(yb) + 1):
			rc.fill(0)
			rk.fill(0.0)
			ra.fill(1.0)
			rb.fill(0)
			fn.call(y + 0.5, ROW)
			for i in w:
				if rc[i] != 0:
					if rb[i] != 0:
						q.blend(bx0 + i, y, rc[i], ra[i])
					else:
						q.dot(bx0 + i, y, rc[i], ra[i])
				if rk[i] > 0.0:
					q.light(bx0 + i, y, rl[i] if rl[i] != 0 else rc[i], rk[i])
		return
	var Cbuf: PackedInt32Array = p.C
	var Lbuf: PackedInt32Array = p.L
	var lx0: PackedInt32Array = p.frame.light_x0
	var lx1: PackedInt32Array = p.frame.light_x1
	var W: int = p.w
	var Hh: int = p.h
	var ox: int = p.ox
	var oy: int = p.oy
	var ty: float = p.ty
	var fade: float = p.fade
	var lk: float = p.lightK * fade
	var fx: float = p.fx
	var sxf0: float = p.tx + (bx0 + 0.5) * fx
	var sx0_i: int = int(floor(sxf0))
	var step_x: int = 1 if fx > 0.0 else -1
	var ly_min: int = Hh
	var ly_max: int = -1
	var nat = native()
	for y in range(int(ya), int(yb) + 1):
		rc.fill(0)
		rk.fill(0.0)
		ra.fill(1.0)
		rb.fill(0)
		fn.call(y + 0.5, ROW)
		var sy := int(floor(ty + y + 0.5))
		var ry: int = sy - oy
		if ry < 0 or ry >= Hh:
			continue
		if nat != null:
			if nat.weather_row_commit(Cbuf, Lbuf, lx0, lx1, rc, ra, rb, rl, rk, W, Hh, ox, oy, sy, sx0_i, step_x, w, fade, lk) != 0:
				if ry < ly_min:
					ly_min = ry
				if ry > ly_max:
					ly_max = ry
			continue
		var row: int = ry * W
		var by := (sy & 3) << 2
		var sx: int = sx0_i
		var rmin: int = W
		var rmax: int = -1
		for i in w:
			var c: int = rc[i]
			var kk: float = rk[i]
			var cur_sx: int = sx
			sx += step_x
			if c == 0 and kk <= 0.0:
				continue
			var rx: int = cur_sx - ox
			if rx < 0 or rx >= W:
				continue
			var j: int = row + rx
			if c != 0:
				var a: float = ra[i] * fade
				if rb[i] != 0:
					if a > 0.004:
						var d: int = Cbuf[j]
						if d == 0:
							Cbuf[j] = ((int(a * 255.0) & 255) << 24) | (c & 0xffffff)
						else:
							var da := ((d >> 24) & 255) / 255.0
							var oa := a + da * (1.0 - a)
							var k := a / oa
							var ik := 1.0 - k
							var cb := int(((c >> 16) & 255) * k + ((d >> 16) & 255) * ik) & 255
							var cg := int(((c >> 8) & 255) * k + ((d >> 8) & 255) * ik) & 255
							var cr := int((c & 255) * k + (d & 255) * ik) & 255
							Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
				elif a >= 1.0 or a > BAYER[by | (cur_sx & 3)]:
					Cbuf[j] = c
			if kk > 0.0:
				var k2: float = kk * lk
				if k2 > 0.004:
					var lc: int = rl[i] if rl[i] != 0 else c
					var dl: int = Lbuf[j]
					var r := int(minf(255.0, (dl & 255) + (lc & 255) * k2))
					var g := int(minf(255.0, ((dl >> 8) & 255) + ((lc >> 8) & 255) * k2))
					var b := int(minf(255.0, ((dl >> 16) & 255) + ((lc >> 16) & 255) * k2))
					Lbuf[j] = (255 << 24) | (b << 16) | (g << 8) | r
					if rx < rmin:
						rmin = rx
					if rx > rmax:
						rmax = rx
		if rmin <= rmax:
			if rmin < lx0[ry]:
				lx0[ry] = rmin
			if rmax > lx1[ry]:
				lx1[ry] = rmax
			if ry < ly_min:
				ly_min = ry
			if ry > ly_max:
				ly_max = ry
	if ly_min <= ly_max:
		if ly_min < p.frame.light_y0:
			p.frame.light_y0 = ly_min
		if ly_max > p.frame.light_y1:
			p.frame.light_y1 = ly_max
		p.frame.has_light = true

static func field(seed, w := 256, h := 128, cells := [4, 8, 16, 32]) -> Dictionary:
	var key := str(seed) + "|" + str(w) + "|" + str(h) + "|" + str(cells)
	if FIELDS.has(key):
		return FIELDS[key]
	var d := PackedFloat64Array()
	d.resize(w * h)
	var nat = FX.native()
	if nat != null:
		var ca := PackedInt32Array()
		ca.resize(cells.size())
		for ci in cells.size():
			ca[ci] = int(cells[ci])
		nat.weather_field(d, w, h, ca, cells.size(), int(seed))
		var Fn := { w = w, h = h, d = d }
		FIELDS[key] = Fn
		return Fn
	var amp := 0.5
	var total := 0.0
	var octs := []
	for n in cells:
		var nv: int = n
		var cs := float(w) / float(nv)
		var rows := maxi(1, int(M.jround(h / cs)))
		var lat := PackedFloat64Array()
		lat.resize(rows * nv)
		for ly in rows:
			var rbase := ly * nv
			for lx in nv:
				lat[rbase + lx] = RNG.rand(lx, ly, seed, nv)
		var ix0_a := PackedInt32Array()
		var ix1_a := PackedInt32Array()
		var su_a := PackedFloat64Array()
		ix0_a.resize(w)
		ix1_a.resize(w)
		su_a.resize(w)
		for x in w:
			var gx := x / cs
			var ix := int(floor(gx))
			var u := gx - ix
			ix0_a[x] = ix
			ix1_a[x] = (ix + 1) % nv
			su_a[x] = u * u * (3.0 - 2.0 * u)
		octs.append([nv, rows, lat, ix0_a, ix1_a, su_a, amp])
		total += amp
		amp *= 0.5
	var inv_total := 1.0 / total
	var run_rows := func(y0: int, y1: int) -> void:
		for oc in octs:
			var nv: int = oc[0]
			var rows: int = oc[1]
			var lat: PackedFloat64Array = oc[2]
			var ix0_a: PackedInt32Array = oc[3]
			var ix1_a: PackedInt32Array = oc[4]
			var su_a: PackedFloat64Array = oc[5]
			var wamp: float = oc[6]
			var row_scale := float(rows) / float(h)
			for y in range(y0, y1):
				var gy := float(y) * row_scale
				var iy := int(floor(gy))
				var v := gy - iy
				var sv := v * v * (3.0 - 2.0 * v)
				var iy0_base := iy * nv
				var iy1_base := ((iy + 1) % rows) * nv
				var dbase := y * w
				for x in w:
					var ix0 := ix0_a[x]
					var ix1 := ix1_a[x]
					var su := su_a[x]
					var a0 := lat[iy0_base + ix0]
					var a1 := lat[iy0_base + ix1]
					var b0 := lat[iy1_base + ix0]
					var b1 := lat[iy1_base + ix1]
					var top := a0 + (a1 - a0) * su
					var bot := b0 + (b1 - b0) * su
					d[dbase + x] += (top + (bot - top) * sv) * wamp
		for i in range(y0 * w, y1 * w):
			d[i] *= inv_total
	var nt := threads()
	if nt > 1 and h >= 32:
		var gid := WorkerThreadPool.add_group_task(func(ti: int) -> void:
			run_rows.call((ti * h) / nt, ((ti + 1) * h) / nt), nt, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		run_rows.call(0, h)
	var F := { w = w, h = h, d = d }
	FIELDS[key] = F
	return F

static func sample(F: Dictionary, u: float, v: float) -> float:
	return sample_d(F.d, F.w, F.h, u, v)

static func sample_d(d: PackedFloat64Array, fw: int, fh: int, u: float, v: float) -> float:
	var x := int(floor(u))
	var y := int(floor(v))
	var fx := u - x
	var fy := v - y
	var m := fw - 1
	var n := fh - 1
	var x0 := x & m
	var x1 := (x + 1) & m
	var y0 := (y & n) * fw
	var y1 := ((y + 1) & n) * fw
	var a := d[y0 + x0]
	var b := d[y0 + x1]
	var c := d[y1 + x0]
	var e := d[y1 + x1]
	return a + (b - a) * fx + (c - a + (a - b - c + e) * fx) * fy

static func trips(t: float, D: float, n: int, seed, m0: float, m1: float, fn: Callable) -> void:
	for i in n:
		var m := int(floor(RNG.rand(seed, i, 72) * (m1 - m0 + 1.0))) + int(m0)
		var s := (t / D) * m + RNG.rand(seed, i, 71)
		var k := int(floor(s))
		fn.call(s - k, k, m, i)

static func tree(R, x0: float, y0: float, x1: float, y1: float, jag := 0.3, forks := 0.4, w := 1.0, depth := 0) -> Array:
	var out := []
	var L := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
	var pts := [[x0, y0], [x1, y1]]
	var off := L * jag
	while pts.size() < 2 + L / 3.0:
		var nxt := [pts[0]]
		for i in range(pts.size() - 1):
			var ax: float = pts[i][0]
			var ay: float = pts[i][1]
			var bx: float = pts[i + 1][0]
			var by: float = pts[i + 1][1]
			var l := sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))
			if l == 0.0:
				l = 1.0
			var o = R.range(-off, off)
			nxt.append([(ax + bx) / 2.0 + (-(by - ay) / l) * o, (ay + by) / 2.0 + ((bx - ax) / l) * o])
			nxt.append([bx, by])
		pts = nxt
		off *= 0.52
	out.append({ pts = pts, w = w, depth = depth })
	if depth < 2:
		var i := 2
		while i < pts.size() - 3:
			if R.chance(forks / (1.0 + depth) / maxf(4.0, pts.size() / 6.0)):
				var ax: float = pts[i][0]
				var ay: float = pts[i][1]
				var bx: float = pts[mini(pts.size() - 1, i + 3)][0]
				var by: float = pts[mini(pts.size() - 1, i + 3)][1]
				var a: float = M.atan2(by - ay, bx - ax) + R.sign_r() * R.range(0.35, 0.95)
				var l: float = (L - (i / float(pts.size())) * L) * R.range(0.25, 0.55)
				for e in tree(R, ax, ay, ax + M.cos(a) * l, ay + M.sin(a) * l, jag * 1.1, forks, w * 0.55, depth + 1):
					out.append(e)
			i += 1
	return out

static func wave(t: float, D: float, c: float, ph := 0.0) -> float:
	return M.sin((M.TAU * c * t) / D + ph)

static func splash(q, x: float, z: float, age: float, size: float, c: Dictionary, h: float) -> void:
	var L := 0.3 + 0.12 * size
	var u := age / L
	if u >= 1.0:
		return
	if age < 0.07:
		q.px(x, z - 1, c.hot)
		if size > 0.3:
			var lift := 1 if age > 0.035 else 0
			q.px(x - 1, z - 1 - lift, c.hot)
			q.px(x + 1, z - 1 - lift, c.hot)
		if size > 0.65 and age > 0.03:
			q.px(x - 2, z - 2, c.cool)
			q.px(x + 2, z - 2, c.cool)
	var rx := 1.0 + (1.2 + 3.6 * size) * sqrt(u)
	var ry := maxf(0.5, rx * 0.26)
	var n := int(ceil(rx * 6.5))
	for j in n:
		var a := (j / float(n)) * M.TAU
		var s := M.sin(a)
		if s < -0.25:
			continue
		var col: int = c.hot if u < 0.3 and s > 0.0 else c.cool
		var al := (1.0 if s > 0.2 else 0.7) if u < 0.45 else (1.0 - u) * 1.6 * (1.0 if s > 0.2 else 0.6)
		q.dot(x + M.cos(a) * rx, z + s * ry, col, al)
	var nd := 3 if size > 0.55 else 2
	var H := int(floor(h * 1e6))
	for d in nd:
		var vx := (RNG.rand(H, d, 1) - 0.5) * 2.0 * (25.0 + 35.0 * size)
		var vy := -(55.0 + RNG.rand(H, d, 2) * 70.0 * (0.5 + size))
		var y := z - 1.0 + vy * age + 475.0 * age * age
		if y > z - 0.5 or age > 0.34:
			continue
		var xx := x + vx * age
		q.px(xx, y, c.hot if age < 0.12 else c.cool)
		if vy + 950.0 * age < -40.0:
			q.dot(xx - vx * 0.012, y + 1.0, c.cool, 0.7)

static func crown(q, x: float, z: float, age: float, size: float, c: Dictionary, h: float) -> bool:
	var L := 0.22 + 0.14 * size
	var u := age / L
	var X := int(M.jround(x))
	var Z := int(M.jround(z))
	if u >= 1.0:
		return false
	if age < 0.1:
		var up := 1 if age < 0.033 else (2 if age < 0.067 else 2 + (1 if size > 0.5 else 0))
		q.px(X, Z - 1, c.white if age < 0.05 else c.hot)
		for d in range(1, mini(up, 3 if size > 0.5 else 1) + 1):
			var oy := d - 1 if d > 1 else 0
			var col: int = c.hot if d == 1 else c.cool
			q.px(X - d, Z - 1 - oy, col)
			q.px(X + d, Z - 1 - oy, col)
	if u > 0.15:
		var w := int(M.jround(1.0 + (1.5 + 3.5 * size) * sqrt(u)))
		var gap := maxi(0, w - 2) if u > 0.55 else -1
		for d in range(-w, w + 1):
			if absi(d) > gap:
				var col2: int = c.hot if absi(d) >= w - 1 and u < 0.6 else c.cool
				q.px(X + d, Z, col2)
	var nd := 2 if size > 0.5 else 1
	var H := int(floor(h * 1e6))
	for d in nd:
		var vx := (RNG.rand(H, d, 1) - 0.5) * 2.0 * (20.0 + 30.0 * size)
		var vy := -(50.0 + RNG.rand(H, d, 2) * 60.0 * (0.4 + size))
		var y := Z - 1.0 + vy * age + 475.0 * age * age
		if y < Z - 0.5 and age < 0.3:
			q.px(x + vx * age, y, c.white if age < 0.1 else c.hot)
	return true

