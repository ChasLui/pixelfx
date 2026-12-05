extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FX = preload("res://addons/pixelfx/core/fx.gd")

static func _pi32(a: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(a.size())
	for i in a.size():
		out[i] = int(a[i])
	return out

static func js_wrap(x: float, m: float) -> float:
	return fmod(fmod(x, m) + m, m)

static func shift(t: float, D: float, seed = 1.0) -> float:
	return js_wrap(t + (seed - 1.0) * 0.618 * D, D)

static func curve(x: float, list: Array):
	if x <= list[0][0]:
		return list[0][1]
	for i in range(1, list.size()):
		var x0 = list[i - 1][0]
		var v0 = list[i - 1][1]
		var x1 = list[i][0]
		var v1 = list[i][1]
		if x <= x1:
			var u: float = (x - x0) / (x1 - x0 if x1 != x0 else 1.0)
			return v0 + (v1 - v0) * u * u * (3.0 - 2.0 * u)
	return list[list.size() - 1][1]

static func lnoise(t: float, D: float, F: float, off := 0.0, seed := 0.0) -> float:
	return M.tile_noise((t / D) * F + off, 0.5, F, 0.0, seed)

static func spring(age: float, hz: float, damp: float) -> float:
	return 0.0 if age < 0.0 else M.exp(-age * damp) * M.cos(age * hz * M.TAU)

static func toss(x: float, y: float, vx: float, vy: float, age: float, g: float, floor_y := 0.0) -> Dictionary:
	var tl: float = (-vy + sqrt(maxf(0.0, vy * vy + 2.0 * g * (floor_y - y)))) / g if g > 0.0 else INF
	if age < tl:
		return { x = x + vx * age, y = y + vy * age + 0.5 * g * age * age, vx = vx, vy = vy + g * age, landed = false, at = tl, lx = x + vx * tl }
	return { x = x + vx * tl, y = floor_y, vx = 0.0, vy = 0.0, landed = true, at = tl, lx = x + vx * tl }

static func bounce(x: float, y: float, vx: float, vy: float, age: float, g: float, floor_y := 0.0, e := 0.45) -> Dictionary:
	var hops := 0
	while hops < 6:
		var f := toss(x, y, vx, vy, age, g, floor_y)
		if not f.landed:
			return { x = f.x, y = f.y, vx = f.vx, vy = f.vy, hops = hops, rest = false }
		var vl: float = vy + g * f.at
		age -= f.at
		x = f.lx
		y = floor_y - 0.01
		vx *= 0.7
		vy = -vl * e
		if absf(vy) < 25.0:
			hops += 1
			break
		hops += 1
	return { x = x, y = floor_y - 0.25, vx = 0.0, vy = 0.0, hops = hops, rest = true }

class Grid extends RefCounted:
	const M = preload("res://addons/pixelfx/core/math.gd")
	const FX = preload("res://addons/pixelfx/core/fx.gd")
	static var _DUMMY_BA := PackedByteArray([0])

	var x0: int
	var y0: int
	var w: int
	var h: int
	var c: PackedInt32Array
	var a: PackedFloat32Array
	var tag: PackedByteArray
	var d
	var o := { a = 1.0, t = 0 }

	func _init(gx: float, gy: float, gw: int, gh: int) -> void:
		x0 = int(floor(gx))
		y0 = int(floor(gy))
		w = gw
		h = gh
		c = PackedInt32Array()
		c.resize(w * h)
		a = PackedFloat32Array()
		a.resize(w * h)
		tag = PackedByteArray()
		tag.resize(w * h)

	func idx(x: float, y: float) -> int:
		var ix := int(floor(x)) - x0
		var iy := int(floor(y)) - y0
		return -1 if (ix < 0 or iy < 0 or ix >= w or iy >= h) else iy * w + ix

	func set_px(x: float, y: float, col, al := 1.0, tg := 0) -> void:
		var i := idx(x, y)
		if i >= 0 and col != null and col != 0:
			c[i] = col
			a[i] = al
			tag[i] = tg

	func tag_at(x: float, y: float) -> int:
		var i := idx(x, y)
		return 0 if i < 0 else tag[i]

	func shade(gx0: float, gy0: float, gx1: float, gy1: float, fn: Callable) -> void:
		var out := o
		var yy := int(floor(gy0))
		var yend := int(floor(gy1))
		while yy <= yend:
			var xx := int(floor(gx0))
			var xend := int(floor(gx1))
			while xx <= xend:
				out.a = 1.0
				out.t = 0
				var col = fn.call(xx + 0.5, yy + 0.5, out)
				if col != null and col != 0:
					set_px(xx, yy, col, out.a, out.t)
				xx += 1
			yy += 1

	func ellipse(cx: float, cy: float, rx: float, ry: float, col, al := 1.0) -> void:
		if rx <= 0.0 or ry <= 0.0:
			return
		shade(cx - rx, cy - ry, cx + rx, cy + ry, func(x: float, y: float, out):
			var nx: float = (x - cx) / rx
			var ny: float = (y - cy) / ry
			if nx * nx + ny * ny > 1.0:
				return 0
			out.a = al
			return col.call(nx, ny) if col is Callable else col)

	func line(lx0: float, ly0: float, lx1: float, ly1: float, col, al := 1.0) -> void:
		var n := maxi(1, int(ceil(maxf(absf(lx1 - lx0), absf(ly1 - ly0)))))
		for i in range(0, n + 1):
			set_px(lx0 + ((lx1 - lx0) * i) / n, ly0 + ((ly1 - ly0) * i) / n, col.call(float(i) / n) if col is Callable else col, al)

	func tube(pts: Array, r, col, al := 1.0) -> void:
		for k in range(1, pts.size()):
			var ax: float = pts[k - 1][0]
			var ay: float = pts[k - 1][1]
			var bx: float = pts[k][0]
			var by: float = pts[k][1]
			var L := maxf(1.0, sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)))
			var s := 0.0
			while s <= L:
				var u: float = (k - 1 + s / L) / (pts.size() - 1)
				var rr: float = r.call(u) if r is Callable else r
				var x := ax + ((bx - ax) * s) / L
				var y := ay + ((by - ay) * s) / L
				if rr < 0.75:
					set_px(x, y, col.call(u, 0.0) if col is Callable else col, al)
				else:
					var cx := x
					var cy := y
					var rr2: float = rr
					var uu := u
					var cc = col
					shade(x - rr, y - rr, x + rr, y + rr, func(px: float, py: float, out):
						var dd: float = sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy)) / rr2
						out.a = al
						if dd > 1.0:
							return 0
						return cc.call(uu, dd) if cc is Callable else cc)
				s += 0.5

	func poly(pts: Array, col, al := 1.0) -> void:
		var bx0 := INF
		var by0 := INF
		var bx1 := -INF
		var by1 := -INF
		for pt in pts:
			bx0 = minf(bx0, pt[0])
			bx1 = maxf(bx1, pt[0])
			by0 = minf(by0, pt[1])
			by1 = maxf(by1, pt[1])
		var n := pts.size()
		shade(bx0, by0, bx1, by1, func(x: float, y: float, out):
			var inside := false
			var j := n - 1
			for i in n:
				var xi: float = pts[i][0]
				var yi: float = pts[i][1]
				var xj: float = pts[j][0]
				var yj: float = pts[j][1]
				if (yi > y) != (yj > y) and x < ((xj - xi) * (y - yi)) / (yj - yi) + xi:
					inside = not inside
				j = i
			out.a = al
			if not inside:
				return 0
			return col.call(x, y) if col is Callable else col)

	func depths(dmax := 4) -> PackedByteArray:
		var dd := PackedByteArray()
		dd.resize(w * h)
		var nat = FX.native()
		if nat != null:
			nat.critters_grid_outline_depths(c, a, tag, dd, PackedInt32Array([0, w, h, dmax, 0, 0]), 0.0)
			d = dd
			return dd
		var q: Array[int] = []
		for i in w * h:
			if c[i] == 0:
				continue
			var x := i % w
			var y := i / w
			if x == 0 or y == 0 or x == w - 1 or y == h - 1 or c[i - 1] == 0 or c[i + 1] == 0 or c[i - w] == 0 or c[i + w] == 0:
				dd[i] = 1
				q.append(i)
		var k := 0
		while k < q.size():
			var i := q[k]
			var v := dd[i]
			k += 1
			if v >= dmax:
				continue
			for j in [i - 1, i + 1, i - w, i + w]:
				if j >= 0 and j < w * h and c[j] != 0 and dd[j] == 0:
					dd[j] = v + 1
					q.append(j)
		for i in w * h:
			if c[i] != 0 and dd[i] == 0:
				dd[i] = dmax
		d = dd
		return dd

	func depth(x: float, y: float) -> int:
		var i := idx(x, y)
		return 0 if i < 0 or d == null else d[i]

	func outline_ny(c_pos: int, c_neg: int, al := 1.0) -> void:
		var nat = FX.native()
		if nat != null:
			nat.critters_grid_outline_depths(c, a, tag, _DUMMY_BA, PackedInt32Array([2, w, h, c_pos, c_neg, 0]), al)
			return
		outline(func(_x: float, _y: float, _nx: int, ny: int) -> int: return c_pos if ny > 0 else c_neg, al)

	func outline(col, al := 1.0) -> void:
		var is_fn := col is Callable
		if not is_fn:
			var nat = FX.native()
			if nat != null:
				nat.critters_grid_outline_depths(c, a, tag, _DUMMY_BA, PackedInt32Array([1, w, h, int(col) if col != null else 0, 0, 0]), al)
				return
		var src := c.duplicate()
		for y in h:
			for x in w:
				var i := y * w + x
				if src[i] != 0:
					continue
				var l: bool = x > 0 and src[i - 1] != 0
				var r: bool = x < w - 1 and src[i + 1] != 0
				var u: bool = y > 0 and src[i - w] != 0
				var dn: bool = y < h - 1 and src[i + w] != 0
				if not (l or r or u or dn):
					continue
				var cc: Variant = col.call(x0 + x, y0 + y, (1 if l else 0) - (1 if r else 0), (1 if u else 0) - (1 if dn else 0)) if is_fn else col
				if cc != null and cc != 0:
					c[i] = cc
					a[i] = al
					tag[i] = 255

	func recolor(fn: Callable) -> void:
		for i in w * h:
			if c[i] == 0:
				continue
			var v = fn.call(x0 + (i % w), y0 + int(i / w), c[i], a[i], tag[i])
			c[i] = v if v != null else 0

	func draw(p, fade := 1.0, dx := 0.0, dy := 0.0) -> void:
		var X := x0 + int(M.jround(dx))
		var Y := y0 + int(M.jround(dy))
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.critters_grid_draw(p.C, c, a, PackedInt32Array([p.w, p.h, p.ox, p.oy, w, h, X, Y]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, fade]))
				return
		for y in h:
			for x in w:
				var i := y * w + x
				var cc: int = c[i]
				if cc == 0:
					continue
				var al: float = a[i]
				if al >= 0.999:
					p.dot(X + x, Y + y, cc, fade)
				else:
					p.blend(X + x, Y + y, cc, al * fade)

	func clear():
		c.fill(0)
		tag.fill(0)
		d = null
		return self

class Swarm extends RefCounted:
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")

	var ps

	func _init(opts := {}) -> void:
		var o := { rng = RNG.Rng.new(1) }
		for k in opts:
			o[k] = opts[k]
		ps = SIM.Particles.new(o)

	func begin(t: float):
		ps.list.clear()
		ps.t = t
		return self

	func add(k: int, x: float, y: float, vx: float, vy: float, age: float, life: float, col = null, size := 1.0, flag := 0, seed := 0.0) -> void:
		if age < 0.0 or age >= life:
			return
		var c0 := 0
		if col is int or col is float:
			c0 = C.hex(col) if col != 0 else 0
		elif col != null:
			c0 = C.hex(col)
		ps.list.append({ k = k, x = x, y = y, vx = vx, vy = vy, life = life - age, max = life, col = c0, size = size, seed = seed, delay = 0.0, flag = flag })

	func draw(p, layer = null) -> void:
		ps.draw(p, layer)

static func tongue(p, x: float, y: float, h: float, w: float, sx: float, t: float, D: float, n: float, heat: Array, only := -1) -> void:
	if h < 1.0:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var h_i := PackedInt32Array()
			h_i.resize(heat.size())
			for hi in heat.size():
				h_i[hi] = int(heat[hi])
			nat.critters_tongue(p.C, h_i, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, x, y, h, w, sx, t, D, n, only)
			return
	var F1 := maxf(1.0, M.jround(9.0 * D))
	var F2 := maxf(1.0, M.jround(4.0 * D))
	var LAYERS := [[1.0, 1.0, 6], [0.76, 0.86, 4], [0.54, 0.68, 2], [0.3, 0.42, 0]]
	for li in 4:
		if only >= 0 and li != only:
			continue
		var lw: float = LAYERS[li][0]
		var lh: float = LAYERS[li][1]
		var ri: int = LAYERS[li][2]
		var H: float = h * lh
		var col: int = heat[ri]
		var r := 0
		while r <= H:
			var u: float = r / maxf(1.0, H)
			var half: float = w * lw * M.pow(1.0 - u, 0.85) * minf(1.0, (r + 1.5) / 3.5) + lnoise(t, D, F1, r * 0.45, n) * 0.5
			var cx: float = x + sx * u * u * lh + lnoise(t, D, F2, r * 0.2, n + 7.0) * u * 1.1
			if half >= 0.3:
				var px := int(M.jround(cx - half))
				var pxend := int(M.jround(cx + half))
				while px <= pxend:
					p.px(px, int(M.jround(y - r)), col)
					px += 1
			r += 1

static func fire_puff(p, x: float, y: float, k: float, size: float, seed: float, heat: Array) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null and heat.size() >= 2:
			var sp_fp: int = nat.critters_fire_puff(p.C, p.L, p._lx0, p._lx1, _pi32(heat), PackedInt32Array([p.w, p.h, p.ox, p.oy, heat.size()]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, x, y, k, size, seed]))
			if sp_fp >= 0:
				var ly0_fp := sp_fp & 0xFFFF
				var ly1_fp := sp_fp >> 16
				if ly0_fp < p.frame.light_y0:
					p.frame.light_y0 = ly0_fp
				if ly1_fp > p.frame.light_y1:
					p.frame.light_y1 = ly1_fp
				p.frame.has_light = true
			return
	var age := 1.0 - k
	var n := heat.size()
	var hot: float = minf(0.999, M.pow(age, 0.62) + fposmod(seed, 1.0) * 0.1)
	var idx := mini(n - 2, int(floor(hot * (n - 1))))
	var r: float = size * (0.55 + 0.45 * minf(1.0, age * 7.0)) * (1.0 - age * 0.55)
	var c: int = heat[idx]
	if idx >= n - 2:
		p.disc(x, y, r, c, minf(1.0, k * 3.0) * 0.85)
		return
	p.circle(x, y, r, heat[mini(n - 1, idx + 2)])
	p.circle(x - r * 0.16, y - r * 0.22, r * 0.78, c)
	if r > 1.6:
		p.circle(x, y - r * 0.9, r * 0.42, c)
	if idx <= 3 and r > 1.8:
		p.circle(x - r * 0.28, y - r * 0.34, r * 0.36, heat[maxi(0, idx - 1)])
	if idx < 6:
		p.glow(x, y, r * 2.4 + 2.0, c, 0.18 * k)

static func bubble(p, cx: float, cy: float, r: float, cols: Array, al := 1.0, wob := 0.0) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null and cols.size() >= 4:
			var sp_b: int = nat.critters_bubble(p.C, p.L, p._lx0, p._lx1, _pi32(cols), PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, cx, cy, r, al, wob]))
			if sp_b >= 0:
				var ly0_b := sp_b & 0xFFFF
				var ly1_b := sp_b >> 16
				if ly0_b < p.frame.light_y0:
					p.frame.light_y0 = ly0_b
				if ly1_b > p.frame.light_y1:
					p.frame.light_y1 = ly1_b
				p.frame.has_light = true
			return
	var HI: int = cols[0]
	var LIT: int = cols[1]
	var RIM: int = cols[2]
	var SHADE: int = cols[3]
	if r < 0.9:
		p.dot(cx, cy, RIM if r < 0.7 else LIT, al)
		return
	if r < 1.5:
		var px := int(floor(cx))
		var py := int(floor(cy))
		p.dot(px, py, HI, al)
		p.dot(px + 1, py, LIT, al)
		p.dot(px, py + 1, RIM, al)
		p.dot(px + 1, py + 1, SHADE, al)
		p.glow(cx + 0.5, cy + 0.5, 3.0, LIT, 0.12 * al)
		return
	var rx: float = r * (1.0 + wob)
	var ry: float = r * (1.0 - wob)
	var yy := int(floor(cy - ry - 1.0))
	var yend := int(ceil(cy + ry + 1.0))
	while yy <= yend:
		var xx := int(floor(cx - rx - 1.0))
		var xend := int(ceil(cx + rx + 1.0))
		while xx <= xend:
			var dx: float = (xx + 0.5 - cx) / rx
			var dy: float = (yy + 0.5 - cy) / ry
			var dd: float = sqrt(dx * dx + dy * dy) * r
			if dd <= r + 0.5:
				var l: float = (-dx - dy) / sqrt(2.0) / maxf(0.01, dd / r)
				if dd > r - 0.6:
					p.dot(xx, yy, LIT if l > 0.45 else (SHADE if l < -0.55 else RIM), al)
			xx += 1
		yy += 1
	var hx := int(M.jround(cx - rx * 0.45))
	var hy := int(M.jround(cy - ry * 0.45))
	p.dot(hx, hy, HI, al)
	if r >= 2.5:
		p.dot(hx + 1, hy, LIT, al)
		p.dot(hx, hy + 1, LIT, al)
	if r >= 2.0:
		p.dot(int(M.jround(cx + rx * 0.5)), int(M.jround(cy + ry * 0.5)), LIT, al)
	p.glow(cx, cy, r * 2.4 + 2.0, RIM, 0.14 * al)

static func shadow(p, cx: float, cy: float, rx: float, ry: float, col, a: float) -> void:
	if rx <= 0.0 or ry <= 0.0 or a <= 0.0:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.critters_shadow(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(col) if col != null else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, cx, cy, rx, ry, a]))
			return
	var yy := int(floor(cy - ry))
	var yend := int(ceil(cy + ry))
	while yy <= yend:
		var xx := int(floor(cx - rx))
		var xend := int(ceil(cx + rx))
		while xx <= xend:
			var dx: float = (xx + 0.5 - cx) / rx
			var dy: float = (yy + 0.5 - cy) / ry
			var dd: float = dx * dx + dy * dy
			if dd < 1.0:
				p.blend(xx, yy, col, a * M.pow(1.0 - dd, 0.7))
			xx += 1
		yy += 1
