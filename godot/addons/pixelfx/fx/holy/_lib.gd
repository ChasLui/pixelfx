extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")

const GOLD := ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"]
const GREEN := ["#0e2a24", "#14472f", "#1d6e3a", "#2f9a45", "#5cc654", "#a0e46c", "#dcffb4", "#ffffff"]
const ASH := ["#16131c", "#26222f", "#3a3546", "#524c5e", "#6e6878", "#8c8796"]

static var _sh_x := 0
static var _sh_y := 0
static var _sh_w := -1
static var _sh_h := -1
static var _sh_data := PackedByteArray()
static var _sh_res := {}

static func shape_of(A: Dictionary) -> Dictionary:
	var m: Dictionary = A.mask
	var mw: int = m.w
	var mh: int = m.h
	var data: PackedByteArray = m.data
	var ax: int = A.x
	var ay: int = A.y
	if ax == _sh_x and ay == _sh_y and mw == _sh_w and mh == _sh_h and data == _sh_data:
		return _sh_res
	var inside := func(i: int, j: int) -> bool:
		return i >= 0 and j >= 0 and i < mw and j < mh and data[j * mw + i] > 0
	var edge := []
	var out := []
	for j in range(-1, mh + 1):
		for i in range(-1, mw + 1):
			var nb := 0
			if inside.call(i - 1, j):
				nb += 1
			if inside.call(i + 1, j):
				nb += 1
			if inside.call(i, j - 1):
				nb += 1
			if inside.call(i, j + 1):
				nb += 1
			if inside.call(i, j):
				if nb < 4:
					edge.append([A.x + i, A.y + j])
			elif nb > 0:
				out.append([A.x + i, A.y + j])
	var res := { x = ax, y = ay, edge = edge, out = out, top = ay, bottom = ay + mh, at = func(x: float, y: float) -> bool: return inside.call(int(floor(x)) - ax, int(floor(y)) - ay) }
	_sh_x = ax
	_sh_y = ay
	_sh_w = mw
	_sh_h = mh
	_sh_data = data
	_sh_res = res
	return res

static func recolor(p, A: Dictionary, fn: Callable, a = 1.0) -> void:
	var m: Dictionary = A.mask
	var px: PackedInt32Array = A.pixels
	var fa: bool = a is Callable
	for j in m.h:
		for i in m.w:
			var c: int = px[j * m.w + i]
			if c == 0:
				continue
			var x: int = A.x + i
			var y: int = A.y + j
			var n = fn.call(c, x, y)
			if n != null and n != 0:
				p.dot(x, y, n, a.call(x, y) if fa else a)

static func tone_of(R: Array, c, lift := 0.0) -> int:
	return R[clampi(int(floor((C.luma(c) * 1.1 + lift) * R.size())), 0, R.size() - 1)]

static func oval(p, cx: float, cy: float, rx: float, ry: float, c, a = 1.0, keep = null) -> void:
	if rx < 0.5:
		return
	var n := int(ceil(maxf(rx, ry) * M.TAU * 1.5)) + 6
	var fc: bool = c is Callable
	var fa: bool = a is Callable
	for j in n:
		var g := (float(j) / n) * M.TAU
		if keep != null and not bool(keep.call(g)):
			continue
		p.dot(cx + M.cos(g) * rx, cy + M.sin(g) * ry, c.call(g) if fc else c, a.call(g) if fa else a)

static func far(g: float) -> bool:
	return M.sin(g) < 0.0

static func near(g: float) -> bool:
	return M.sin(g) >= 0.0

static func feather(p, x: float, y: float, ang: float, ln: float, wid: float, R: Array, a := 1.0, side := 1, hot := 0.0, quill := 0.02) -> void:
	if ln < 1.5 or a <= 0.02:
		return
	var n := R.size()
	var ca := M.cos(ang)
	var sa := M.sin(ang)
	var x1 := x + ca * ln
	var y1 := y + sa * ln
	var pad := wid + 1.2
	var h := hot > 0.5
	var edge: int = R[n - 3] if h else R[n - 5]
	var lead: int = C.WHITE if h else R[n - 2]
	var B: Array = [C.WHITE, C.WHITE, R[n - 2]] if h else [R[n - 2], R[n - 3], R[n - 4]]
	if not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var bp := PackedInt32Array([int(B[0]), int(B[1]), int(B[2])])
			nat.holy_feather(p.C, bp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, x, y, ang, ln, wid, a, side, quill, edge, lead)
			return
	p.each(minf(x, x1) - pad, minf(y, y1) - pad, maxf(x, x1) + pad, maxf(y, y1) + pad, func(px: float, py: float, sx: int, sy: int) -> void:
		var dx := px - x
		var dy := py - y
		var u := (dx * ca + dy * sa) / ln
		if u < 0.0 or u > 1.05:
			return
		var v := (-dx * sa + dy * ca) * side
		var av := absf(v)
		var w := wid * sqrt(M.clamp((u - quill) / 0.22)) * sqrt(maxf(0.0, 1.0 - M.pow(maxf(0.0, (u - 0.55) / 0.47), 2.0)))
		var lim := w * 0.42 if v < 0.0 else w
		var fade := 1.0 if u < 0.72 else 1.0 - (u - 0.72) * 1.6
		if av < 0.5 and u < 0.9:
			p.put(sx, sy, C.WHITE if u < 0.5 else B[0], a)
			return
		if av > lim + 0.05 or w < 0.5:
			return
		if lim - av < 1.0:
			if v > 0.0:
				p.put(sx, sy, B[2] if u > 0.85 else edge, a * fade)
			else:
				p.put(sx, sy, lead, a)
			return
		if u < 0.72:
			p.put(sx, sy, B[0] if u < 0.38 else B[1], a)
			return
		p.blend_px(sx, sy, B[2], a * fade))

static func plus(p, x: float, y: float, L: int, th: int, R: Array, a := 1.0, glint := false) -> void:
	var n := R.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.khss_holy_plus(p.C, PackedInt32Array(R), PackedInt32Array([p.w, p.h, p.ox, p.oy, n, L, th, 1 if glint else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, a]))
			return
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	var w := 1 if th > 1 else 0
	var ins := func(i: int, j: int) -> bool:
		return (absi(i) <= w and absi(j) <= L) or (absi(j) <= w and absi(i) <= L)
	for j in range(-L - 1, L + 2):
		for i in range(-L - 1, L + 2):
			if not ins.call(i, j):
				if w != 0 and (ins.call(i - 1, j) or ins.call(i + 1, j) or ins.call(i, j - 1) or ins.call(i, j + 1)):
					p.dot(X + i, Y + j, R[maxi(0, n - 6)], a * 0.9)
				continue
			var c: int
			if w == 0:
				c = C.WHITE if (i == 0 and j == 0) else (R[n - 3] if absi(i) + absi(j) >= L else R[n - 2])
			elif i == 0 and j == 0:
				c = C.WHITE
			elif i == 0 or j == 0:
				c = R[n - 2] if absi(i) + absi(j) < L else R[n - 3]
			else:
				c = R[n - 3] if (i < 0 or j < 0) else R[n - 5]
			if glint and ((i == 0 and j == -L) or (i == -L and j == 0)):
				c = C.WHITE
			p.dot(X + i, Y + j, c, a)

class Feathers extends RefCounted:
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SELF = preload("res://addons/pixelfx/fx/holy/_lib.gd")

	var R
	var floor_y: float
	var list: Array = []

	func _init(rng, floor_ := 0.0) -> void:
		R = rng
		floor_y = floor_

	func add(f: Dictionary) -> void:
		var d := {
			vx = 0.0,
			vy = 0.0,
			a = 0.0,
			len = 7.0,
			wid = 2.0,
			delay = 0.0,
			back = false,
			side = R.sign_r(),
			ph = R.range(0.0, M.TAU),
			w = R.range(3.2, 4.6),
			amp = R.range(6.0, 11.0),
			sink = R.range(14.0, 24.0),
			va = R.range(-9.0, 9.0),
			tilt = R.range(-0.35, 0.35),
		}
		for k in f:
			d[k] = f[k]
		d.max = f.life
		d.age = 0.0
		d.landed = false
		list.append(d)

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var f: Dictionary = list[i]
			if f.delay > 0.0:
				f.delay -= dt
				continue
			f.life -= dt
			if f.life <= 0.0:
				list.remove_at(i)
				continue
			f.age += dt
			if f.landed:
				f.a += (M.jround(f.a / PI) * PI - f.a) * minf(1.0, dt * 10.0)
				continue
			f.vx -= f.vx * 3.4 * dt
			f.vy -= f.vy * 3.4 * dt
			var s := M.smooth(0.1, 0.6, f.age)
			var ph: float = f.age * f.w + f.ph
			var c := M.cos(ph)
			f.x += (f.vx + M.sin(ph) * f.amp * s * 0.9) * dt
			f.y += (f.vy + f.sink * s * (c * c * 1.5 - 0.2)) * dt
			var rest: float = M.jround(f.a / PI) * PI + f.tilt + M.sin(ph) * 0.6
			f.a += f.va * dt * (1.0 - s) + (rest - f.a) * minf(1.0, dt * 5.0 * s)
			if f.y >= floor_y - 0.5:
				f.y = floor_y - 0.5
				f.landed = true
				f.life = minf(f.life, 0.6)

	func draw(p, RAMP: Array, layer = null) -> void:
		for f in list:
			if f.delay > 0.0 or (layer != null and ("back" if f.back else "front") != layer):
				continue
			var k: float = f.life / f.max
			var a := minf(1.0, minf(f.life / 0.45, f.age / 0.06))
			var ca := M.cos(f.a)
			var sa := M.sin(f.a)
			SELF.feather(p, f.x - (ca * f.len) / 2.0, f.y - (sa * f.len) / 2.0, f.a, f.len, f.wid, RAMP, a, f.side, 1.0 if f.age < 0.06 else 0.0, 0.2)
			p.glow(f.x, f.y, 4.0 + f.len * 0.5, RAMP[RAMP.size() - 3], 0.22 * a * (0.4 + 0.6 * k))
