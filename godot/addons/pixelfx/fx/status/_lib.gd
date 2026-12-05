extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const LAYERS := [[1.0, 1.0, 6], [0.76, 0.86, 4], [0.54, 0.68, 2], [0.3, 0.42, 0]]
static var _DEF_LW := PackedFloat64Array([1.0, 0.76, 0.54, 0.3])
static var _DEF_LH := PackedFloat64Array([1.0, 0.86, 0.68, 0.42])
static var _DEF_RI := PackedInt32Array([6, 4, 2, 0])
static var _sh_w := -1
static var _sh_h := -1
static var _sh_data := PackedByteArray()
static var _sh_res := {}
static var _ey_w := -1
static var _ey_h := -1
static var _ey_data := PackedByteArray()
static var _ey_px := PackedInt32Array()
static var _ey_res: Array = []
static var _row_cache := {}
static var _DUMMY_I32 := PackedInt32Array([0])
static var _DUMMY_F64 := PackedFloat64Array([0.0])
static var _DUMMY_BA := PackedByteArray([0])

static func on_mask(m: Dictionary, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < m.w and y < m.h and m.data[y * m.w + x] > 0

static func shape(a: Dictionary) -> Dictionary:
	var m: Dictionary = a.mask
	var mw: int = m.w
	var mh: int = m.h
	var mdata: PackedByteArray = m.data
	if mw == _sh_w and mh == _sh_h and mdata == _sh_data:
		return _sh_res
	var body: Array = []
	var up: Array = []
	var side: Array = []
	var outline: Array = []
	var top: Array = []
	var rows: Array = []
	for x in mw:
		var y := 0
		while y < mh and m.data[y * mw + x] == 0:
			y += 1
		top.append(y if y < mh else -1)
	for y in mh:
		var l := -1
		var r := -1
		for x in mw:
			if m.data[y * mw + x] == 0:
				continue
			if l < 0:
				l = x
			r = x
			body.append([x, y])
			if not on_mask(m, x, y - 1):
				up.append([x, y])
			if not on_mask(m, x - 1, y):
				side.append([x, y, -1])
			if not on_mask(m, x + 1, y):
				side.append([x, y, 1])
		rows.append([l, r])
	for y in range(-1, mh + 1):
		for x in range(-1, mw + 1):
			if on_mask(m, x, y):
				continue
			var nx := 0.0
			var ny := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if on_mask(m, x + dx, y + dy):
						nx -= dx
						ny -= dy
			if on_mask(m, x - 1, y) or on_mask(m, x + 1, y) or on_mask(m, x, y - 1) or on_mask(m, x, y + 1):
				var l2: float = sqrt(nx * nx + ny * ny)
				if l2 == 0.0:
					l2 = 1.0
				outline.append([x, y, nx / l2, ny / l2])
	var body_xy := PackedInt32Array()
	body_xy.resize(maxi(1, body.size()) * 2)
	for bi in body.size():
		body_xy[bi * 2] = int(body[bi][0])
		body_xy[bi * 2 + 1] = int(body[bi][1])
	var mask_f := PackedFloat64Array()
	mask_f.resize(maxi(1, mw * mh))
	for mi in mw * mh:
		mask_f[mi] = 1.0 if mdata[mi] > 0 else 0.0
	var res := {
		w = mw,
		h = mh,
		body = body,
		body_xy = body_xy,
		mask_f = mask_f,
		up = up,
		side = side,
		outline = outline,
		top = top,
		rows = rows,
		on = func(x: int, y: int) -> bool: return on_mask(m, x, y),
	}
	_sh_w = mw
	_sh_h = mh
	_sh_data = mdata
	_sh_res = res
	return res

static func color_at(a: Dictionary, x: int, y: int) -> int:
	if a.get("pixels") != null:
		return a.pixels[y * a.mask.w + x]
	return C.rgb(107, 107, 107) if a.mask.data[y * a.mask.w + x] > 0 else 0

static func wpos(x: float, m: float) -> float:
	return fmod(fmod(x, m) + m, m)

static func wnoise(x: float, P: float, seed := 0) -> float:
	var i := floorf(x)
	var f := x - i
	var u := f * f * (3.0 - 2.0 * f)
	var a := RNG.rand(wpos(i, P), seed)
	var b := RNG.rand(wpos(i + 1.0, P), seed)
	return (a + (b - a) * u) * 2.0 - 1.0

static func tnoise(t: float, D: float, f: float, seed := 0, off := 0.0) -> float:
	var P := maxf(2.0, M.jround(f * D))
	return wnoise((t / D) * P + off, P, seed)

static func travel(v: float, g: float, d: float, a: float) -> float:
	if d > 0.0:
		return (g / d) * a + ((v - g / d) * (1.0 - M.exp(-d * a))) / d
	return v * a + 0.5 * g * a * a

static func tongue(p, x: float, y: float, h: float, w: float, sx: float, F: Array, t: float, D: float, n: int, layers: Array = LAYERS) -> void:
	if h < 1.0:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var f_i := PackedInt32Array()
			f_i.resize(F.size())
			for fi in F.size():
				f_i[fi] = int(F[fi])
			var lw_a: PackedFloat64Array
			var lh_a: PackedFloat64Array
			var ri_a: PackedInt32Array
			var nL := layers.size()
			if layers == LAYERS:
				lw_a = _DEF_LW
				lh_a = _DEF_LH
				ri_a = _DEF_RI
			else:
				lw_a = PackedFloat64Array()
				lh_a = PackedFloat64Array()
				ri_a = PackedInt32Array()
				lw_a.resize(nL)
				lh_a.resize(nL)
				ri_a.resize(nL)
				for li in nL:
					var ly: Array = layers[li]
					lw_a[li] = float(ly[0])
					lh_a[li] = float(ly[1])
					ri_a[li] = int(ly[2])
			nat.status_tongue(p.C, f_i, lw_a, lh_a, ri_a, nL, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, x, y, h, w, sx, t, D, n)
			return
	for ly in layers:
		var lw: float = ly[0]
		var lh: float = ly[1]
		var ri: int = ly[2]
		if ri == 0 and h < 4.0:
			continue
		var H := h * lh
		var col: int = F[ri]
		for r in range(0, int(floor(H)) + 1):
			var u := r / maxf(1.0, H)
			var half := w * lw * M.pow(1.0 - u, 0.85) * minf(1.0, (r + 1.5) / 3.5) + tnoise(t, D, 9.0, n, r * 0.45) * 0.5
			if half < 0.3:
				continue
			var cx := x + sx * u * u * lh + tnoise(t, D, 4.0, n + 7, r * 0.2) * u * 1.1
			for px in range(int(M.jround(cx - half)), int(M.jround(cx + half)) + 1):
				p.px(px, M.jround(y - r), col)

static func flame(p, x: float, y: float, size: float, u: float, F: Array, heat_seed := 0.0) -> void:
	var n := F.size()
	var k := 1.0 - u
	var heat := minf(0.999, M.pow(u, 0.62) + heat_seed * 0.1)
	var idx := mini(n - 2, int(floor(heat * (n - 1))))
	var r := size * (0.55 + 0.45 * minf(1.0, u * 7.0)) * (1.0 - u * 0.55)
	var c: int = F[idx]
	if idx >= n - 2:
		p.disc(x, y, r, c, minf(1.0, k * 3.0) * 0.85)
		return
	p.circle(x, y, r, F[mini(n - 1, idx + 2)])
	p.circle(x - r * 0.16, y - r * 0.22, r * 0.78, c)
	if r > 1.6:
		p.circle(x, y - r * 0.9, r * 0.42, c)
	if idx <= 3 and r > 1.8:
		p.circle(x - r * 0.28, y - r * 0.34, r * 0.36, F[maxi(0, idx - 1)])
	if idx < 6:
		p.glow(x, y, r * 2.4 + 2.0, c, 0.18 * k)

static func ramp_at(r: Array, t: float) -> int:
	return r[mini(r.size() - 1, maxi(0, int(floor(t * r.size()))))]

static func smoke(p, x: float, y: float, size: float, u: float, col, k := 1.0, warm := 0) -> void:
	var r := size * (0.65 + minf(1.0, u * 2.5) * 0.45 + u * 0.4)
	var a := minf(1.0, u * 12.0) * minf(1.0, (1.0 - u) * 2.4) * 0.58 * k
	if a <= 0.01:
		return
	var c: int = C.mix(col, ramp_at(SIM.SMOKE_RAMP, u), u) if col else ramp_at(SIM.SMOKE_RAMP, u * 1.05)
	p.disc(x, y, r, c, a * 0.45)
	p.disc(x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62)
	if warm and u < 0.6:
		p.disc(x + r * 0.1, y + r * 0.3, r * 0.56, C.mix(c, warm, 0.5), a * 0.7 * (1.0 - u / 0.6))
	if u < 0.5:
		p.disc(x - r * 0.22, y - r * 0.3, r * 0.5, C.mix(c, C.WHITE, 0.12), a * 0.4 * (1.0 - u * 2.0))

static func ember(p, x: float, y: float, u: float, E: Array, ph: float, k := 1.0) -> void:
	var left := 1.0 - u
	if left < 0.22 and M.sin(ph * 40.0) < 0.0:
		return
	var c: int
	if left > 0.5:
		c = E[0] if M.sin(ph * 22.0) > -0.2 else E[1]
	elif left > 0.22:
		c = E[1]
	else:
		c = E[2]
	p.px(x, y, c)
	p.glow(x, y, 3.0, c, 0.32 * left * k)

static func haze(p, x: float, y: float, rx: float, ry: float, col, a: float) -> void:
	if a <= 0.01 or rx < 0.5 or ry < 0.5:
		return
	for py in range(int(floor(y - ry)), int(ceil(y + ry)) + 1):
		for px in range(int(floor(x - rx)), int(ceil(x + rx)) + 1):
			var dx := (px + 0.5 - x) / rx
			var dy := (py + 0.5 - y) / ry
			var d := dx * dx + dy * dy
			if d < 1.0:
				p.blend(px, py, col, a * (1.0 - d))

static func pack_rows(rows: Array) -> PackedByteArray:
	var key := str(rows)
	if _row_cache.has(key):
		return _row_cache[key]
	var bh := rows.size()
	var bw: int = (rows[0] as String).length()
	var ba := PackedByteArray()
	ba.resize(maxi(1, bw * bh))
	for y in bh:
		var r: String = rows[y]
		for x in bw:
			ba[y * bw + x] = r.unicode_at(x)
	_row_cache[key] = ba
	return ba

static func floor_light(p, x0: float, y0: float, x1: float, y1: float, cx: float, cy: float, rx: float, ry: float, col: int, k_scale: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_status_effects(p.C, p.L, p._lx0, p._lx1, _DUMMY_I32, _DUMMY_I32, _DUMMY_I32, _DUMMY_F64, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, col]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, x0, y0, x1, y1, cx, cy, rx, ry, k_scale]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	p.shade(x0, y0, x1, y1, func(px: float, py: float, out) -> void:
		var d := sqrt(M.pow((px - cx) / rx, 2.0) + M.pow((py - cy) / ry, 2.0))
		if d < 1.0:
			out.l = col
			out.k = k_scale * (1.0 - d) * (1.0 - d))

static func bitmap(rows: Array, k := 1, flip := false) -> Callable:
	var h := rows.size()
	var w: int = (rows[0] as String).length()
	var ox := int(floor((w * k) / 2.0))
	var oy := int(floor((h * k) / 2.0))
	return func(dx: float, dy: float) -> String:
		var bx := int(floor((dx + ox) / k))
		var by := int(floor((dy + oy) / k))
		if bx < 0 or by < 0 or bx >= w or by >= h:
			return ""
		if flip:
			bx = w - 1 - bx
		var c: String = (rows[by] as String)[bx]
		return "" if c == "." else c

static func icon(p, x: float, y: float, ext: int, inside: Callable, R: Array, a := 1.0, paint = null) -> void:
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	for dy in range(-ext - 1, ext + 2):
		for dx in range(-ext - 1, ext + 2):
			var ch: String = inside.call(dx, dy)
			var c
			if ch != "":
				if paint != null and paint.has(ch):
					c = paint[ch]
				else:
					var top: bool = inside.call(dx, dy - 1) == ""
					var left: bool = inside.call(dx - 1, dy) == ""
					var bottom: bool = inside.call(dx, dy + 1) == ""
					var right: bool = inside.call(dx + 1, dy) == ""
					c = R[3] if (top or left) else (R[1] if (bottom or right) else R[2])
			elif R[0] and (inside.call(dx - 1, dy) != "" or inside.call(dx + 1, dy) != "" or inside.call(dx, dy - 1) != "" or inside.call(dx, dy + 1) != ""):
				c = R[0]
			else:
				continue
			p.dot(X + dx, Y + dy, c, a)

static func shaped(f: Callable, s: float, ang := 0.0) -> Callable:
	var c := M.cos(ang)
	var n := M.sin(ang)
	return func(dx: float, dy: float) -> String:
		var x := dx + 0.5
		var y := dy + 0.5
		return "#" if f.call((x * c + y * n) / s, (-x * n + y * c) / s) else ""

static func star_shape(r0 := 0.45) -> Callable:
	return func(u: float, v: float) -> bool:
		var a := M.atan2(v, u) + PI / 2.0
		var d := sqrt(u * u + v * v)
		var seg := (2.0 * PI) / 5.0
		var k := 1.0 - absf(wpos(a, seg) - seg / 2.0) / (seg / 2.0)
		return d <= 1.0 - (1.0 - r0) * M.pow(k, 0.8)

static func heart_fn() -> Callable:
	return func(u: float, v: float) -> bool:
		var l1 := (u + 0.5) * (u + 0.5) + (v + 0.32) * (v + 0.32)
		var l2 := (u - 0.5) * (u - 0.5) + (v + 0.32) * (v + 0.32)
		return l1 <= 0.55 * 0.55 or l2 <= 0.55 * 0.55 or (v >= -0.32 and v <= 1.0 and absf(u) <= 1.04 * M.pow(1.0 - (v + 0.32) / 1.32, 0.75))

static func eyes(a: Dictionary) -> Array:
	if a.get("eyes") != null:
		var planted: Array = []
		for e in a.eyes:
			var x: int = e[0]
			var y: int = e[1]
			planted.append({ x0 = x, x1 = x, y0 = y, y1 = y + 1, px = [[x, y], [x, y + 1]], skin = color_at(a, x, y) })
		return planted
	var m_e: Dictionary = a.mask
	var px_e: PackedInt32Array = a.pixels if a.get("pixels") != null else PackedInt32Array()
	if m_e.w == _ey_w and m_e.h == _ey_h and m_e.data == _ey_data and px_e == _ey_px:
		return _ey_res
	var S := shape(a)
	var W: int = S.w
	var mw: int = S.w
	var data: PackedByteArray = a.mask.data
	var on := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < mw and data[y * mw + x] > 0
	var dark := func(x: int, y: int) -> bool:
		return on.call(x, y) and y < S.h * 0.4 and C.luma(color_at(a, x, y)) < 0.15 and on.call(x - 1, y) and on.call(x + 1, y) and on.call(x, y - 1) and on.call(x, y + 1)
	var seen := {}
	var list: Array = []
	for bp in S.body:
		var x0: int = bp[0]
		var y0: int = bp[1]
		if seen.has(y0 * W + x0) or not dark.call(x0, y0):
			continue
		var px: Array = []
		var q: Array = [[x0, y0]]
		seen[y0 * W + x0] = true
		while not q.is_empty():
			var pt: Array = q.pop_back()
			var x: int = pt[0]
			var y: int = pt[1]
			px.append([x, y])
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nx: int = x + d[0]
				var ny: int = y + d[1]
				var k2: int = ny * W + nx
				if seen.has(k2):
					continue
				var lit: bool = on.call(nx, ny) and C.luma(color_at(a, nx, ny)) > 0.95
				if not (dark.call(nx, ny) or lit):
					continue
				seen[k2] = true
				q.append([nx, ny])
		if px.size() < 2 or px.size() > 14:
			continue
		var x_min := 1000000
		var x_max := -1000000
		var y_min := 1000000
		var y_max := -1000000
		var counts := {}
		for pt2 in px:
			x_min = mini(x_min, int(pt2[0]))
			x_max = maxi(x_max, int(pt2[0]))
			y_min = mini(y_min, int(pt2[1]))
			y_max = maxi(y_max, int(pt2[1]))
		var e := { x0 = x_min, x1 = x_max, y0 = y_min, y1 = y_max, px = px }
		for pt3 in px:
			var x: int = pt3[0]
			var y: int = pt3[1]
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1], [2, 0], [-2, 0]]:
				var c := color_at(a, x + d[0], y + d[1])
				var l := C.luma(c)
				if c != 0 and l > 0.5 and l < 0.95 and not _px_has(px, x + d[0], y + d[1]):
					counts[c] = counts.get(c, 0) + 1
		var best = null
		var best_n := -1
		for c in counts:
			if counts[c] > best_n:
				best_n = counts[c]
				best = c
		e.skin = best
		if best != null and e.x1 - e.x0 <= 4 and e.y1 - e.y0 <= 5:
			list.append(e)
	list.sort_custom(func(p1: Dictionary, p2: Dictionary) -> bool: return p1.x0 < p2.x0)
	if list.size() > 2:
		list = []
	_ey_w = m_e.w
	_ey_h = m_e.h
	_ey_data = m_e.data
	_ey_px = px_e
	_ey_res = list
	return list

static func _px_has(px: Array, x: int, y: int) -> bool:
	for p in px:
		if p[0] == x and p[1] == y:
			return true
	return false
