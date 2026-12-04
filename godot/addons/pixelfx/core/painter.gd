extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const FONT = preload("res://addons/pixelfx/core/font.gd")

static var BAYER := []

static func _static_init() -> void:
	for v in [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]:
		BAYER.append((v + 0.5) / 16.0)

var frame = null
var w := 0
var h := 0
var ox := 0
var oy := 0
var C := PackedInt64Array()
var L := PackedInt64Array()
var tx := 0.0
var ty := 0.0
var fx := 1.0
var cs := 1.0
var sn := 0.0
var fade := 1.0
var lightK := 1.0
var layer := "front"

class Out extends RefCounted:
	var c
	var a: float = 1.0
	var l = 0
	var k: float = 0.0

var _out := Out.new()

func _init(f) -> void:
	frame = f
	reset()

func reset():
	w = frame.w
	h = frame.h
	ox = frame.ox
	oy = frame.oy
	C = frame.color
	L = frame.light
	tx = 0.0
	ty = 0.0
	fx = 1.0
	cs = 1.0
	sn = 0.0
	fade = 1.0
	lightK = 1.0
	layer = "front"
	return self

func place(x: float, y: float, flip := false, angle := 0.0):
	tx = x
	ty = y
	fx = -1.0 if flip else 1.0
	cs = MATH.cos(angle)
	sn = MATH.sin(angle)
	return self

func toX(x: float, y: float) -> float:
	return tx + x * fx * cs - y * sn

func toY(x: float, y: float) -> float:
	return ty + x * fx * sn + y * cs

func fromX(sx: float, sy: float) -> float:
	var dx := sx - tx
	var dy := sy - ty
	return (dx * cs + dy * sn) * fx

func fromY(sx: float, sy: float) -> float:
	var dx := sx - tx
	var dy := sy - ty
	return -dx * sn + dy * cs

func cellX(x: float, y: float) -> int:
	return int(floor(toX(floor(x) + 0.5, floor(y) + 0.5)))

func cellY(x: float, y: float) -> int:
	return int(floor(toY(floor(x) + 0.5, floor(y) + 0.5)))

func put(sx: int, sy: int, c, a := 1.0) -> void:
	if c == 0 or c == null:
		return
	var al := a * fade
	if al < 1.0 and al <= BAYER[((sy & 3) << 2) | (sx & 3)]:
		return
	var x := sx - ox
	var y := sy - oy
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	C[y * w + x] = c

func add(sx: int, sy: int, c, k := 1.0) -> void:
	k *= fade * lightK
	if k <= 0.004:
		return
	var x := sx - ox
	var y := sy - oy
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	var i := y * w + x
	var d := L[i]
	var r := BITS.i32(minf(255.0, (d & 255) + (c & 255) * k))
	var g := BITS.i32(minf(255.0, ((d >> 8) & 255) + ((c >> 8) & 255) * k))
	var b := BITS.i32(minf(255.0, ((d >> 16) & 255) + ((c >> 16) & 255) * k))
	L[i] = (255 << 24) | (b << 16) | (g << 8) | r

func blend_px(sx: int, sy: int, c, a: float) -> void:
	a *= fade
	if c == 0 or c == null or a <= 0.004:
		return
	var x := sx - ox
	var y := sy - oy
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	var i := y * w + x
	var d := C[i]
	var da := ((d >> 24) & 255) / 255.0
	var oa := a + da * (1.0 - a)
	var k := a / oa
	var cr := BITS.i32(((c >> 16) & 255) * k + ((d >> 16) & 255) * (1.0 - k)) & 255
	var cg := BITS.i32(((c >> 8) & 255) * k + ((d >> 8) & 255) * (1.0 - k)) & 255
	var cb := BITS.i32((c & 255) * k + (d & 255) * (1.0 - k)) & 255
	var na := BITS.i32(oa * 255.0)
	C[i] = ((na & 255) << 24) | (cr << 16) | (cg << 8) | cb

func blend(x: float, y: float, c, a: float) -> void:
	blend_px(cellX(x, y), cellY(x, y), c, a)

static func _call2(v, a, b):
	if v is Callable:
		return v.call(a, b)
	return v

func disc(cx: float, cy: float, r: float, c, a) -> void:
	if r < 0.5:
		blend(cx, cy, _call2(c, 0.0, 0.0), _call2(a, 0.0, 0.0))
		return
	var ax := INF
	var bx := -INF
	var ay := INF
	var by := -INF
	for k in 4:
		var x := (cx + r) if (k & 1) else (cx - r)
		var y := (cy + r) if (k & 2) else (cy - r)
		var sx := toX(x, y)
		var sy := toY(x, y)
		ax = minf(ax, sx)
		bx = maxf(bx, sx)
		ay = minf(ay, sy)
		by = maxf(by, sy)
	var sx0 := maxi(int(floor(ax)), ox)
	var sx1 := mini(int(ceil(bx)), ox + w - 1)
	var sy0 := maxi(int(floor(ay)), oy)
	var sy1 := mini(int(ceil(by)), oy + h - 1)
	var rr := r * r
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	for sy in range(sy0, sy1 + 1):
		var row := (sy - oy) * w - ox
		for sx in range(sx0, sx1 + 1):
			var x := fromX(sx + 0.5, sy + 0.5)
			var y := fromY(sx + 0.5, sy + 0.5)
			var dx := x - cx
			var dy := y - cy
			var d2 := dx * dx + dy * dy
			if d2 > rr:
				continue
			var d := 0.0
			var ang := 0.0
			if not cc_const or not aa_const:
				d = sqrt(d2) / r
				ang = MATH.atan2(dy, dx)
			var cc = c if cc_const else c.call(d, ang)
			var aa: float = a if aa_const else a.call(d, ang)
			aa *= fade
			if cc == 0 or cc == null or aa <= 0.004:
				continue
			var i := row + sx
			var dd := C[i]
			var da := ((dd >> 24) & 255) / 255.0
			var oa := aa + da * (1.0 - aa)
			var kk := aa / oa
			var cr := BITS.i32(((cc >> 16) & 255) * kk + ((dd >> 16) & 255) * (1.0 - kk)) & 255
			var cg := BITS.i32(((cc >> 8) & 255) * kk + ((dd >> 8) & 255) * (1.0 - kk)) & 255
			var cb := BITS.i32((cc & 255) * kk + (dd & 255) * (1.0 - kk)) & 255
			var na := BITS.i32(oa * 255.0)
			C[i] = ((na & 255) << 24) | (cr << 16) | (cg << 8) | cb

func get_px(x: float, y: float) -> int:
	var sx := cellX(x, y) - ox
	var sy := cellY(x, y) - oy
	if sx < 0 or sy < 0 or sx >= w or sy >= h:
		return 0
	return C[sy * w + sx]

func px(x: float, y: float, c) -> void:
	put(cellX(x, y), cellY(x, y), c, 1.0)

func dot(x: float, y: float, c, a := 1.0) -> void:
	if a > 0:
		put(cellX(x, y), cellY(x, y), c, a)

func light(x: float, y: float, c, k := 1.0) -> void:
	add(cellX(x, y), cellY(x, y), c, k)

func each(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
	var ax := INF
	var bx := -INF
	var ay := INF
	var by := -INF
	for k in 4:
		var x := x1 if (k & 1) else x0
		var y := y1 if (k & 2) else y0
		var sx := toX(x, y)
		var sy := toY(x, y)
		ax = minf(ax, sx)
		bx = maxf(bx, sx)
		ay = minf(ay, sy)
		by = maxf(by, sy)
	var sx0 := maxi(int(floor(ax)), ox)
	var sx1 := mini(int(ceil(bx)), ox + w - 1)
	var sy0 := maxi(int(floor(ay)), oy)
	var sy1 := mini(int(ceil(by)), oy + h - 1)
	for sy in range(sy0, sy1 + 1):
		for sx in range(sx0, sx1 + 1):
			fn.call(fromX(sx + 0.5, sy + 0.5), fromY(sx + 0.5, sy + 0.5), sx, sy)

func shade(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
	var ax := INF
	var bx := -INF
	var ay := INF
	var by := -INF
	for k in 4:
		var x := x1 if (k & 1) else x0
		var y := y1 if (k & 2) else y0
		var sx := toX(x, y)
		var sy := toY(x, y)
		ax = minf(ax, sx)
		bx = maxf(bx, sx)
		ay = minf(ay, sy)
		by = maxf(by, sy)
	var sx0 := maxi(int(floor(ax)), ox)
	var sx1 := mini(int(ceil(bx)), ox + w - 1)
	var sy0 := maxi(int(floor(ay)), oy)
	var sy1 := mini(int(ceil(by)), oy + h - 1)
	var o := _out
	for sy in range(sy0, sy1 + 1):
		var row := (sy - oy) * w - ox
		for sx in range(sx0, sx1 + 1):
			o.c = 0
			o.a = 1.0
			o.l = 0
			o.k = 0.0
			var c = fn.call(fromX(sx + 0.5, sy + 0.5), fromY(sx + 0.5, sy + 0.5), o)
			if c == null:
				c = o.c
			if c != null and c != 0:
				var al: float = o.a * fade
				if not (al < 1.0 and al <= BAYER[((sy & 3) << 2) | (sx & 3)]):
					C[row + sx] = c
			if o.k > 0.0:
				var lc = o.l if o.l != 0 else c
				var kk: float = o.k * (fade * lightK)
				if kk > 0.004:
					var i := row + sx
					var d := L[i]
					var rr := BITS.i32(minf(255.0, (d & 255) + (lc & 255) * kk))
					var gg := BITS.i32(minf(255.0, ((d >> 8) & 255) + ((lc >> 8) & 255) * kk))
					var bb := BITS.i32(minf(255.0, ((d >> 16) & 255) + ((lc >> 16) & 255) * kk))
					L[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr

func line(x0: float, y0: float, x1: float, y1: float, c, a = 1) -> void:
	var sx := cellX(x0, y0)
	var sy := cellY(x0, y0)
	var ex := cellX(x1, y1)
	var ey := cellY(x1, y1)
	var dx := absi(ex - sx)
	var dy := -absi(ey - sy)
	var stepx := 1 if sx < ex else -1
	var stepy := 1 if sy < ey else -1
	var n := maxi(dx, -dy)
	if n == 0:
		n = 1
	var err := dx + dy
	var i := 0
	while true:
		var u := float(i) / n
		i += 1
		var cc = _call2(c, u, 0.0)
		var aa = _call2(a, u, 0.0)
		if cc != 0 and cc != null:
			var al: float = aa * fade
			if not (al < 1.0 and al <= BAYER[((sy & 3) << 2) | (sx & 3)]):
				var px0 := sx - ox
				var py0 := sy - oy
				if px0 >= 0 and py0 >= 0 and px0 < w and py0 < h:
					C[py0 * w + px0] = cc
		if sx == ex and sy == ey:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			sx += stepx
		if e2 <= dx:
			err += dx
			sy += stepy

func polyline(pts: Array, c, a = 1) -> void:
	for i in range(1, pts.size()):
		line(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], c, a)

func beam(x0: float, y0: float, x1: float, y1: float, width: float, c, a = 1) -> void:
	var r := width / 2.0
	var dx := x1 - x0
	var dy := y1 - y0
	var L2 := dx * dx + dy * dy
	if L2 == 0:
		L2 = 1e-9
	shade(minf(x0, x1) - r, minf(y0, y1) - r, maxf(x0, x1) + r, maxf(y0, y1) + r, func(x: float, y: float, o) -> void:
		var u: float = MATH.clamp(((x - x0) * dx + (y - y0) * dy) / L2)
		var px := x0 + dx * u - x
		var py := y0 + dy * u - y
		var d2 := px * px + py * py
		if d2 > r * r:
			return
		var v := sqrt(d2) / r
		o.c = _call2(c, u, v)
		o.a = _call2(a, u, v))

func circle(cx: float, cy: float, r: float, c, a = 1) -> void:
	if r < 0.6:
		dot(cx, cy, _call2(c, 0.0, 0.0), _call2(a, 0.0, 0.0))
		return
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	shade(cx - r, cy - r, cx + r, cy + r, func(x: float, y: float, o) -> void:
		var dx := x - cx
		var dy := y - cy
		var d2 := dx * dx + dy * dy
		if d2 > r * r:
			return
		var d := 0.0
		var ang := 0.0
		if not cc_const or not aa_const:
			d = sqrt(d2) / r
			ang = MATH.atan2(dy, dx)
		o.c = c if cc_const else c.call(d, ang)
		o.a = a if aa_const else a.call(d, ang))

func ellipse(cx: float, cy: float, rx: float, ry: float, c, a = 1) -> void:
	if rx <= 0 or ry <= 0:
		return
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	shade(cx - rx, cy - ry, cx + rx, cy + ry, func(x: float, y: float, o) -> void:
		var dx := (x - cx) / rx
		var dy := (y - cy) / ry
		var d2 := dx * dx + dy * dy
		if d2 > 1:
			return
		var d := 0.0
		var ang := 0.0
		if not cc_const or not aa_const:
			d = sqrt(d2)
			ang = MATH.atan2(dy, dx)
		o.c = c if cc_const else c.call(d, ang)
		o.a = a if aa_const else a.call(d, ang))

func ring(cx: float, cy: float, r: float, wd: float, c, a = 1) -> void:
	var r0 := maxf(0.0, r - wd)
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	shade(cx - r, cy - r, cx + r, cy + r, func(x: float, y: float, o) -> void:
		var dx := x - cx
		var dy := y - cy
		var d2 := dx * dx + dy * dy
		if d2 > r * r or d2 < r0 * r0:
			return
		var v := 0.0
		var ang := 0.0
		if not cc_const or not aa_const:
			v = 1.0 if wd <= 0 else (sqrt(d2) - r0) / ((r - r0) if r != r0 else 1.0)
			ang = MATH.atan2(dy, dx)
		o.c = c if cc_const else c.call(v, ang)
		o.a = a if aa_const else a.call(v, ang))

func arc(cx: float, cy: float, r: float, wd, a0: float, a1: float, c, a = 1) -> void:
	var span := a1 - a0
	shade(cx - r, cy - r, cx + r, cy + r, func(x: float, y: float, o) -> void:
		var dx := x - cx
		var dy := y - cy
		var d := sqrt(dx * dx + dy * dy)
		if d > r:
			return
		var ang := MATH.atan2(dy, dx) - a0
		ang -= floor(ang / (PI * 2.0)) * PI * 2.0
		if ang > span:
			return
		var u := ang / span
		var ww = wd.call(u) if wd is Callable else wd
		if ww <= 0 or d < r - ww:
			return
		var v: float = (d - (r - ww)) / ww
		o.c = _call2(c, u, v)
		o.a = _call2(a, u, v))

func rect(x: float, y: float, rw: float, rh: float, c, a = 1) -> void:
	if sn == 0:
		var X0 := int(MATH.jround(x))
		var Y0 := int(MATH.jround(y))
		var X1 := int(MATH.jround(x + rw))
		var Y1 := int(MATH.jround(y + rh))
		if c != 0 and c != null:
			var al: float = a * fade
			for yy in range(Y0, Y1):
				for xx in range(X0, X1):
					var sx := cellX(xx, yy)
					var sy := cellY(xx, yy)
					if al < 1.0 and al <= BAYER[((sy & 3) << 2) | (sx & 3)]:
						continue
					var px := sx - ox
					var py := sy - oy
					if px < 0 or py < 0 or px >= w or py >= h:
						continue
					C[py * w + px] = c
		return
	shade(x, y, x + rw, y + rh, func(lx, ly, o) -> void:
		if lx < x or ly < y or lx >= x + rw or ly >= y + rh:
			return
		o.c = c
		o.a = a)

func poly(pts: Array, c, a = 1) -> void:
	var x0 := INF
	var y0 := INF
	var x1 := -INF
	var y1 := -INF
	for pt in pts:
		x0 = minf(x0, pt[0])
		x1 = maxf(x1, pt[0])
		y0 = minf(y0, pt[1])
		y1 = maxf(y1, pt[1])
	var n := pts.size()
	shade(x0, y0, x1, y1, func(x: float, y: float, o) -> void:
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
		if not inside:
			return
		o.c = _call2(c, x, y)
		o.a = _call2(a, x, y))

func tri(x0: float, y0: float, x1: float, y1: float, x2: float, y2: float, c, a = 1) -> void:
	poly([[x0, y0], [x1, y1], [x2, y2]], c, a)

func glow(x: float, y: float, r: float, c, k := 0.5) -> void:
	if r < 1 or k <= 0.004:
		return
	var cx := toX(x, y)
	var cy := toY(x, y)
	var x0 := int(floor(cx - r))
	var x1 := int(ceil(cx + r))
	var y0 := int(floor(cy - r))
	var y1 := int(ceil(cy + r))
	for sy in range(y0, y1 + 1):
		var dy := (sy + 0.5 - cy) / r
		for sx in range(x0, x1 + 1):
			var dx := (sx + 0.5 - cx) / r
			var d := dx * dx + dy * dy
			if d >= 1:
				continue
			var f := 1.0 - sqrt(d)
			var kk: float = (f * f * k) * (fade * lightK)
			if kk <= 0.004 or sx < ox or sy < oy or sx >= ox + w or sy >= oy + h:
				continue
			var i := (sy - oy) * w + (sx - ox)
			var dd := L[i]
			var rr := BITS.i32(minf(255.0, (dd & 255) + (c & 255) * kk))
			var gg := BITS.i32(minf(255.0, ((dd >> 8) & 255) + ((c >> 8) & 255) * kk))
			var bb := BITS.i32(minf(255.0, ((dd >> 16) & 255) + ((c >> 16) & 255) * kk))
			L[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr

func glow_line(x0: float, y0: float, x1: float, y1: float, r: float, c, k := 0.5) -> void:
	if r < 1 or k <= 0.004:
		return
	var ax := toX(x0, y0)
	var ay := toY(x0, y0)
	var bx := toX(x1, y1)
	var by := toY(x1, y1)
	var dx := bx - ax
	var dy := by - ay
	var L2 := dx * dx + dy * dy
	if L2 == 0:
		L2 = 1e-9
	var X0 := int(floor(minf(ax, bx) - r))
	var X1 := int(ceil(maxf(ax, bx) + r))
	var Y0 := int(floor(minf(ay, by) - r))
	var Y1 := int(ceil(maxf(ay, by) + r))
	for sy in range(Y0, Y1 + 1):
		for sx in range(X0, X1 + 1):
			var px := sx + 0.5
			var py := sy + 0.5
			var u: float = MATH.clamp(((px - ax) * dx + (py - ay) * dy) / L2)
			var ex := ax + dx * u - px
			var ey := ay + dy * u - py
			var d := sqrt(ex * ex + ey * ey) / r
			if d >= 1:
				continue
			var f := 1.0 - d
			var kk: float = (f * f * k) * (fade * lightK)
			if kk <= 0.004 or sx < ox or sy < oy or sx >= ox + w or sy >= oy + h:
				continue
			var i := (sy - oy) * w + (sx - ox)
			var dd := L[i]
			var rr := BITS.i32(minf(255.0, (dd & 255) + (c & 255) * kk))
			var gg := BITS.i32(minf(255.0, ((dd >> 8) & 255) + ((c >> 8) & 255) * kk))
			var bb := BITS.i32(minf(255.0, ((dd >> 16) & 255) + ((c >> 16) & 255) * kk))
			L[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr

func glow_ring(x: float, y: float, R: float, r: float, c, k := 0.5) -> void:
	if r < 1 or k <= 0.004:
		return
	var cx := toX(x, y)
	var cy := toY(x, y)
	var E := R + r
	for sy in range(int(floor(cy - E)), int(ceil(cy + E)) + 1):
		for sx in range(int(floor(cx - E)), int(ceil(cx + E)) + 1):
			var d := absf(sqrt((sx + 0.5 - cx) * (sx + 0.5 - cx) + (sy + 0.5 - cy) * (sy + 0.5 - cy)) - R) / r
			if d >= 1:
				continue
			var f := 1.0 - d
			add(sx, sy, c, f * f * k)

func sprite(rows: Array, pal: Dictionary, x: float, y: float, opts := {}) -> void:
	var k: float = opts.get("scale", 1.0)
	var a: float = opts.get("a", 1.0)
	var W: int = rows[0].length() if rows.size() > 0 else 0
	for r in rows.size():
		for q in rows[r].length():
			var ch: String = rows[r][q]
			if ch == "." or ch == " ":
				continue
			var c = opts.get("tint")
			if c == null:
				c = COLOR.hex(pal[ch]) if pal.has(ch) else 0
			if c == 0 or c == null:
				continue
			var col: int = (W - 1 - q) if opts.get("flip", false) else q
			var row := (rows.size() - 1 - r) if opts.get("flipY", false) else r
			if k == 1:
				dot(x + col, y + row, c, a)
			else:
				rect(x + col * k, y + row * k, k, k, c, a)

func text(s, x: float, y: float, c, opts := {}) -> void:
	var s2 := str(s)
	var font: String = opts.get("font", "mini")
	var k: float = opts.get("scale", 1.0)
	var a: float = opts.get("a", 1.0)
	var tw := FONT.text_width(s2, font) * k
	var left := jround_(x - tw / 2.0) if opts.get("align", "left") == "center" else (jround_(x - tw) if opts.get("align", "left") == "right" else jround_(x))
	var top := jround_(y)
	var ol = opts.get("outline")
	var sh = opts.get("shadow")
	if ol != null:
		FONT.raster_text(s2, font, func(gx, gy) -> void:
			rect(left + gx * k - 1, top + gy * k - 1, k + 2, k + 2, ol, a))
	if sh != null:
		FONT.raster_text(s2, font, func(gx, gy) -> void:
			rect(left + gx * k + 1, top + gy * k + 1, k, k, sh, a))
	FONT.raster_text(s2, font, func(gx, gy) -> void:
		rect(left + gx * k, top + gy * k, k, k, _call2(c, gx, gy), a))

func measure(s, opts := {}) -> Array:
	var k: float = opts.get("scale", 1.0)
	var font: String = opts.get("font", "mini")
	return [FONT.text_width(str(s), font) * k, FONT.FONTS[font].h * k]

func mask(m: Dictionary, x: float, y: float, c, a = 1) -> void:
	for my in m.h:
		for mx in m.w:
			if m.data[my * m.w + mx]:
				dot(x + mx, y + my, _call2(c, mx, my), _call2(a, mx, my))

func outline(m: Dictionary, x: float, y: float, c, a = 1) -> void:
	var has := func(mx, my) -> bool:
		return mx >= 0 and my >= 0 and mx < m.w and my < m.h and m.data[my * m.w + mx]
	for my in range(-1, m.h + 1):
		for mx in range(-1, m.w + 1):
			if not has.call(mx, my) and (has.call(mx - 1, my) or has.call(mx + 1, my) or has.call(mx, my - 1) or has.call(mx, my + 1)):
				dot(x + mx, y + my, _call2(c, mx, my), _call2(a, mx, my))

func jround_(x: float) -> int:
	return int(floor(x + 0.5))
