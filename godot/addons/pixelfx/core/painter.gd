extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const FONT = preload("res://addons/pixelfx/core/font.gd")

static var BAYER := PackedFloat64Array([
	0.5 / 16.0, 8.5 / 16.0, 2.5 / 16.0, 10.5 / 16.0,
	12.5 / 16.0, 4.5 / 16.0, 14.5 / 16.0, 6.5 / 16.0,
	3.5 / 16.0, 11.5 / 16.0, 1.5 / 16.0, 9.5 / 16.0,
	15.5 / 16.0, 7.5 / 16.0, 13.5 / 16.0, 5.5 / 16.0,
])

static var _nat = null
static var _nat_checked := false

static func _get_nat():
	if not _nat_checked:
		_nat_checked = true
		if OS.get_environment("PFX_NO_NATIVE").is_empty() and ClassDB.class_exists(&"PixelfxNative"):
			_nat = ClassDB.instantiate(&"PixelfxNative")
	return _nat

var frame = null
var w := 0
var h := 0
var ox := 0
var oy := 0
var C := PackedInt32Array()
var L := PackedInt32Array()
var _lx0 := PackedInt32Array()
var _lx1 := PackedInt32Array()
var _clipped := false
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
	_lx0 = frame.light_x0
	_lx1 = frame.light_x1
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
	if angle == 0.0:
		cs = 1.0
		sn = 0.0
	else:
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
	if sn == 0.0 and cs == 1.0:
		return int(floor(tx + (floor(x) + 0.5) * fx))
	return int(floor(tx + (floor(x) + 0.5) * fx * cs - (floor(y) + 0.5) * sn))

func cellY(x: float, y: float) -> int:
	if sn == 0.0 and cs == 1.0:
		return int(floor(ty + floor(y) + 0.5))
	return int(floor(ty + (floor(x) + 0.5) * fx * sn + (floor(y) + 0.5) * cs))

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
	var ci: int = int(c)
	if d == 0 and k <= 1.0:
		L[i] = (255 << 24) | (int(float((ci >> 16) & 255) * k) << 16) | (int(float((ci >> 8) & 255) * k) << 8) | int(float(ci & 255) * k)
	else:
		var r := int(minf(255.0, float(d & 255) + float(ci & 255) * k))
		var g := int(minf(255.0, float((d >> 8) & 255) + float((ci >> 8) & 255) * k))
		var b := int(minf(255.0, float((d >> 16) & 255) + float((ci >> 16) & 255) * k))
		L[i] = (255 << 24) | (b << 16) | (g << 8) | r
	if x < _lx0[y]:
		_lx0[y] = x
	if x > _lx1[y]:
		_lx1[y] = x
	if y < frame.light_y0:
		frame.light_y0 = y
	if y > frame.light_y1:
		frame.light_y1 = y
	frame.has_light = true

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
	var ci: int = int(c)
	if d == 0:
		C[i] = ((int(a * 255.0) & 255) << 24) | (ci & 0xFFFFFF)
		return
	var da := float((d >> 24) & 255) / 255.0
	var oa := a + da * (1.0 - a)
	var k := a / oa
	var ik := 1.0 - k
	var cr := int(float((ci >> 16) & 255) * k + float((d >> 16) & 255) * ik) & 255
	var cg := int(float((ci >> 8) & 255) * k + float((d >> 8) & 255) * ik) & 255
	var cb := int(float(ci & 255) * k + float(d & 255) * ik) & 255
	C[i] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb

func blend(x: float, y: float, c, a: float) -> void:
	if not _clipped and sn == 0.0 and cs == 1.0:
		var al := a * fade
		if c == 0 or c == null or not (al > 0.004):
			return
		var sx := int(floor(tx + (floor(x) + 0.5) * fx)) - ox
		var sy := int(floor(ty + floor(y) + 0.5)) - oy
		if sx < 0 or sy < 0 or sx >= w or sy >= h:
			return
		var i := sy * w + sx
		var d := C[i]
		var ci: int = int(c)
		if d == 0:
			C[i] = ((int(al * 255.0) & 255) << 24) | (ci & 0xFFFFFF)
			return
		var da := float((d >> 24) & 255) / 255.0
		var oa := al + da * (1.0 - al)
		var k := al / oa
		var ik := 1.0 - k
		var cr := int(float((ci >> 16) & 255) * k + float((d >> 16) & 255) * ik) & 255
		var cg := int(float((ci >> 8) & 255) * k + float((d >> 8) & 255) * ik) & 255
		var cb := int(float(ci & 255) * k + float(d & 255) * ik) & 255
		C[i] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
		return
	blend_px(cellX(x, y), cellY(x, y), c, a)

static func _call2(v, a, b):
	if v is Callable:
		return v.call(a, b)
	return v

func disc_falloff(cx: float, cy: float, r: float, c, a: float, mode: int) -> void:
	if r < 0.5:
		blend(cx, cy, c, a)
		return
	if not _clipped and sn == 0.0 and cs == 1.0:
		var nat = _get_nat()
		if nat != null:
			if c != 0 and c != null:
				nat.disc_falloff(C, w, h, ox, oy, tx, ty, fx, cx, cy, r, int(c), a * fade, mode)
			return
	if mode == 0:
		disc(cx, cy, r, c, func(d: float, _ang: float) -> float: return a * (1.0 - d * d) * (1.0 - d * 0.5))
	elif mode == 1:
		disc(cx, cy, r, c, func(d: float, _ang: float) -> float: return a * (1.0 - d) * (1.0 - d))
	else:
		disc(cx, cy, r, c, func(d: float, _ang: float) -> float: return a * (1.0 - d * d))

func disc(cx: float, cy: float, r: float, c, a) -> void:
	if r < 0.5:
		blend(cx, cy, _call2(c, 0.0, 0.0), _call2(a, 0.0, 0.0))
		return
	var rr := r * r
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	var fd := fade
	var cbuf := C
	var pw := w
	var pox := ox
	var poy := oy
	if sn == 0.0 and cs == 1.0:
		var pfx := fx
		var ptx := tx
		var pty := ty
		var scx := ptx + cx * pfx
		var ax := ptx + (cx - r) * pfx
		var bx := ptx + (cx + r) * pfx
		var sx0 := maxi(int(floor(minf(ax, bx))), pox)
		var sx1 := mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		var sy0 := maxi(int(floor(pty + cy - r)), poy)
		var sy1 := mini(int(ceil(pty + cy + r)), poy + h - 1)
		if sx0 > sx1 or sy0 > sy1:
			return
		if cc_const and aa_const:
			if c == 0 or c == null:
				return
			var aa: float = float(a) * fd
			if aa <= 0.004:
				return
			var ci: int = int(c)
			var nat = _get_nat()
			if nat != null and not _clipped:
				nat.disc_const(cbuf, pw, h, pox, poy, ptx, pty, pfx, cx, cy, r, ci, aa)
				return
			var empty_px := ((int(aa * 255.0) & 255) << 24) | (ci & 0xFFFFFF)
			var sr := float((ci >> 16) & 255)
			var sg := float((ci >> 8) & 255)
			var sb := float(ci & 255)
			var oma := 1.0 - aa
			for sy in range(sy0, sy1 + 1):
				var dy := (sy + 0.5 - pty) - cy
				var dy2 := dy * dy
				if dy2 > rr:
					continue
				var hw := sqrt(rr - dy2)
				var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
				var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
				var row := (sy - poy) * pw - pox
				for sx in range(ex0, ex1 + 1):
					var dx := (sx + 0.5 - ptx) * pfx - cx
					if dx * dx + dy2 > rr:
						continue
					var i := row + sx
					var dd := cbuf[i]
					if dd == 0:
						cbuf[i] = empty_px
					else:
						var da := float((dd >> 24) & 255) / 255.0
						var oa := aa + da * oma
						var kk := aa / oa
						var ik := 1.0 - kk
						var cr := int(sr * kk + float((dd >> 16) & 255) * ik) & 255
						var cg := int(sg * kk + float((dd >> 8) & 255) * ik) & 255
						var cb := int(sb * kk + float(dd & 255) * ik) & 255
						cbuf[i] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
			return
		for sy in range(sy0, sy1 + 1):
			var dy := (sy + 0.5 - pty) - cy
			var dy2 := dy * dy
			if dy2 > rr:
				continue
			var hw := sqrt(rr - dy2)
			var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
			var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
			var row := (sy - poy) * pw - pox
			for sx in range(ex0, ex1 + 1):
				var dx := (sx + 0.5 - ptx) * pfx - cx
				var d2 := dx * dx + dy2
				if d2 > rr:
					continue
				var d := sqrt(d2) / r
				var ang := atan2(dy, dx)
				var cc = c if cc_const else c.call(d, ang)
				var aa: float = (float(a) if aa_const else float(a.call(d, ang))) * fd
				if cc == 0 or cc == null or aa <= 0.004:
					continue
				var i := row + sx
				var ci: int = int(cc)
				var dd := cbuf[i]
				if dd == 0:
					cbuf[i] = ((int(aa * 255.0) & 255) << 24) | (ci & 0xFFFFFF)
				else:
					var da := float((dd >> 24) & 255) / 255.0
					var oa := aa + da * (1.0 - aa)
					var kk := aa / oa
					var ik := 1.0 - kk
					var cr := int(float((ci >> 16) & 255) * kk + float((dd >> 16) & 255) * ik) & 255
					var cg := int(float((ci >> 8) & 255) * kk + float((dd >> 8) & 255) * ik) & 255
					var cb := int(float(ci & 255) * kk + float(dd & 255) * ik) & 255
					cbuf[i] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
		return
	var ax2 := INF
	var bx2 := -INF
	var ay2 := INF
	var by2 := -INF
	for k in 4:
		var x := (cx + r) if (k & 1) else (cx - r)
		var y := (cy + r) if (k & 2) else (cy - r)
		var sx := toX(x, y)
		var sy := toY(x, y)
		ax2 = minf(ax2, sx)
		bx2 = maxf(bx2, sx)
		ay2 = minf(ay2, sy)
		by2 = maxf(by2, sy)
	var rsx0 := maxi(int(floor(ax2)), pox)
	var rsx1 := mini(int(ceil(bx2)), pox + pw - 1)
	var rsy0 := maxi(int(floor(ay2)), poy)
	var rsy1 := mini(int(ceil(by2)), poy + h - 1)
	var ptx2 := tx
	var pty2 := ty
	var pfx2 := fx
	var pcs := cs
	var psn := sn
	for sy in range(rsy0, rsy1 + 1):
		var row := (sy - poy) * pw - pox
		var sdy := sy + 0.5 - pty2
		for sx in range(rsx0, rsx1 + 1):
			var sdx := sx + 0.5 - ptx2
			var dx := (sdx * pcs + sdy * psn) * pfx2 - cx
			var dy := (-sdx * psn + sdy * pcs) - cy
			var d2 := dx * dx + dy * dy
			if d2 > rr:
				continue
			var d := 0.0
			var ang := 0.0
			if not cc_const or not aa_const:
				d = sqrt(d2) / r
				ang = atan2(dy, dx)
			var cc = c if cc_const else c.call(d, ang)
			var aa: float = (float(a) if aa_const else float(a.call(d, ang))) * fd
			if cc == 0 or cc == null or aa <= 0.004:
				continue
			var i := row + sx
			var ci: int = int(cc)
			var dd := cbuf[i]
			if dd == 0:
				cbuf[i] = ((int(aa * 255.0) & 255) << 24) | (ci & 0xFFFFFF)
			else:
				var da := float((dd >> 24) & 255) / 255.0
				var oa := aa + da * (1.0 - aa)
				var kk := aa / oa
				var ik := 1.0 - kk
				var cr := int(float((ci >> 16) & 255) * kk + float((dd >> 16) & 255) * ik) & 255
				var cg := int(float((ci >> 8) & 255) * kk + float((dd >> 8) & 255) * ik) & 255
				var cb := int(float(ci & 255) * kk + float(dd & 255) * ik) & 255
				cbuf[i] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb

func get_px(x: float, y: float) -> int:
	var sx := cellX(x, y) - ox
	var sy := cellY(x, y) - oy
	if sx < 0 or sy < 0 or sx >= w or sy >= h:
		return 0
	return int(C[sy * w + sx]) & 0xFFFFFFFF

func px(x: float, y: float, c) -> void:
	if not _clipped and sn == 0.0 and cs == 1.0:
		if c == 0 or c == null:
			return
		var sx := int(floor(tx + (floor(x) + 0.5) * fx))
		var sy := int(floor(ty + floor(y) + 0.5))
		if fade < 1.0 and fade <= BAYER[((sy & 3) << 2) | (sx & 3)]:
			return
		var rx := sx - ox
		var ry := sy - oy
		if rx < 0 or ry < 0 or rx >= w or ry >= h:
			return
		C[ry * w + rx] = c
		return
	put(cellX(x, y), cellY(x, y), c, 1.0)

func dot(x: float, y: float, c, a := 1.0) -> void:
	if not (a > 0.0) or c == 0 or c == null:
		return
	if not _clipped and sn == 0.0 and cs == 1.0:
		var sx := int(floor(tx + (floor(x) + 0.5) * fx))
		var sy := int(floor(ty + floor(y) + 0.5))
		var al := a * fade
		if al < 1.0 and al <= BAYER[((sy & 3) << 2) | (sx & 3)]:
			return
		var rx := sx - ox
		var ry := sy - oy
		if rx < 0 or ry < 0 or rx >= w or ry >= h:
			return
		C[ry * w + rx] = c
		return
	put(cellX(x, y), cellY(x, y), c, a)

func light(x: float, y: float, c, k := 1.0) -> void:
	if not _clipped and sn == 0.0 and cs == 1.0:
		var kk := k * fade * lightK
		if not (kk > 0.004):
			return
		var rx := int(floor(tx + (floor(x) + 0.5) * fx)) - ox
		var ry := int(floor(ty + floor(y) + 0.5)) - oy
		if rx < 0 or ry < 0 or rx >= w or ry >= h:
			return
		var i := ry * w + rx
		var d := L[i]
		var ci: int = int(c)
		if d == 0 and kk <= 1.0:
			L[i] = (255 << 24) | (int(float((ci >> 16) & 255) * kk) << 16) | (int(float((ci >> 8) & 255) * kk) << 8) | int(float(ci & 255) * kk)
		else:
			var r := int(minf(255.0, float(d & 255) + float(ci & 255) * kk))
			var g := int(minf(255.0, float((d >> 8) & 255) + float((ci >> 8) & 255) * kk))
			var b := int(minf(255.0, float((d >> 16) & 255) + float((ci >> 16) & 255) * kk))
			L[i] = (255 << 24) | (b << 16) | (g << 8) | r
		if rx < _lx0[ry]:
			_lx0[ry] = rx
		if rx > _lx1[ry]:
			_lx1[ry] = rx
		if ry < frame.light_y0:
			frame.light_y0 = ry
		if ry > frame.light_y1:
			frame.light_y1 = ry
		frame.has_light = true
		return
	add(cellX(x, y), cellY(x, y), c, k)

func each(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
	if sn == 0.0 and cs == 1.0:
		var pfx := fx
		var ptx := tx
		var pty := ty
		var ax := ptx + x0 * pfx
		var bx := ptx + x1 * pfx
		var sx0 := maxi(int(floor(minf(ax, bx))), ox)
		var sx1 := mini(int(ceil(maxf(ax, bx))), ox + w - 1)
		var sy0 := maxi(int(floor(pty + y0)), oy)
		var sy1 := mini(int(ceil(pty + y1)), oy + h - 1)
		for sy in range(sy0, sy1 + 1):
			var ly := sy + 0.5 - pty
			for sx in range(sx0, sx1 + 1):
				fn.call((sx + 0.5 - ptx) * pfx, ly, sx, sy)
		return
	var ax2 := INF
	var bx2 := -INF
	var ay2 := INF
	var by2 := -INF
	for k in 4:
		var x := x1 if (k & 1) else x0
		var y := y1 if (k & 2) else y0
		var sx := toX(x, y)
		var sy := toY(x, y)
		ax2 = minf(ax2, sx)
		bx2 = maxf(bx2, sx)
		ay2 = minf(ay2, sy)
		by2 = maxf(by2, sy)
	var rsx0 := maxi(int(floor(ax2)), ox)
	var rsx1 := mini(int(ceil(bx2)), ox + w - 1)
	var rsy0 := maxi(int(floor(ay2)), oy)
	var rsy1 := mini(int(ceil(by2)), oy + h - 1)
	var ptx2 := tx
	var pty2 := ty
	var pfx2 := fx
	var pcs := cs
	var psn := sn
	for sy in range(rsy0, rsy1 + 1):
		var sdy := sy + 0.5 - pty2
		for sx in range(rsx0, rsx1 + 1):
			var sdx := sx + 0.5 - ptx2
			fn.call((sdx * pcs + sdy * psn) * pfx2, -sdx * psn + sdy * pcs, sx, sy)

func shade(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
	var sx0: int
	var sx1: int
	var sy0: int
	var sy1: int
	var unrot := sn == 0.0 and cs == 1.0
	var ptx := tx
	var pty := ty
	var pfx := fx
	var pcs := cs
	var psn := sn
	var pox := ox
	var poy := oy
	var pw := w
	if unrot:
		var ax := ptx + x0 * pfx
		var bx := ptx + x1 * pfx
		sx0 = maxi(int(floor(minf(ax, bx))), pox)
		sx1 = mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		sy0 = maxi(int(floor(pty + y0)), poy)
		sy1 = mini(int(ceil(pty + y1)), poy + h - 1)
	else:
		var ax2 := INF
		var bx2 := -INF
		var ay2 := INF
		var by2 := -INF
		for k in 4:
			var x := x1 if (k & 1) else x0
			var y := y1 if (k & 2) else y0
			var sx := toX(x, y)
			var sy := toY(x, y)
			ax2 = minf(ax2, sx)
			bx2 = maxf(bx2, sx)
			ay2 = minf(ay2, sy)
			by2 = maxf(by2, sy)
		sx0 = maxi(int(floor(ax2)), pox)
		sx1 = mini(int(ceil(bx2)), pox + pw - 1)
		sy0 = maxi(int(floor(ay2)), poy)
		sy1 = mini(int(ceil(by2)), poy + h - 1)
	if sx0 > sx1 or sy0 > sy1:
		return
	var o := _out
	var cbuf := C
	var lbuf := L
	var lx0 := _lx0
	var lx1 := _lx1
	var bayer := BAYER
	var fd := fade
	var lk := fd * lightK
	var ly_min := h
	var ly_max := -1
	if unrot:
		for sy in range(sy0, sy1 + 1):
			var ry := sy - poy
			var row := ry * pw - pox
			var by := (sy & 3) << 2
			var ly := sy + 0.5 - pty
			var rmin := pw
			var rmax := -1
			for sx in range(sx0, sx1 + 1):
				o.c = 0
				o.a = 1.0
				o.l = 0
				o.k = 0.0
				var c = fn.call((sx + 0.5 - ptx) * pfx, ly, o)
				if c == null:
					c = o.c
				if c != null and c != 0:
					var al: float = o.a * fd
					if al >= 1.0 or al > bayer[by | (sx & 3)]:
						cbuf[row + sx] = c
				if o.k > 0.0:
					var kk: float = o.k * lk
					if kk > 0.004:
						var lc: int = int(o.l) if o.l != 0 else int(c)
						var i := row + sx
						var d := lbuf[i]
						var rr := int(minf(255.0, float(d & 255) + float(lc & 255) * kk))
						var gg := int(minf(255.0, float((d >> 8) & 255) + float((lc >> 8) & 255) * kk))
						var bb := int(minf(255.0, float((d >> 16) & 255) + float((lc >> 16) & 255) * kk))
						lbuf[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
						var rx := sx - pox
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
	else:
		for sy in range(sy0, sy1 + 1):
			var ry := sy - poy
			var row := ry * pw - pox
			var by := (sy & 3) << 2
			var sdy := sy + 0.5 - pty
			var rmin := pw
			var rmax := -1
			for sx in range(sx0, sx1 + 1):
				var sdx := sx + 0.5 - ptx
				o.c = 0
				o.a = 1.0
				o.l = 0
				o.k = 0.0
				var c = fn.call((sdx * pcs + sdy * psn) * pfx, -sdx * psn + sdy * pcs, o)
				if c == null:
					c = o.c
				if c != null and c != 0:
					var al: float = o.a * fd
					if al >= 1.0 or al > bayer[by | (sx & 3)]:
						cbuf[row + sx] = c
				if o.k > 0.0:
					var kk: float = o.k * lk
					if kk > 0.004:
						var lc: int = int(o.l) if o.l != 0 else int(c)
						var i := row + sx
						var d := lbuf[i]
						var rr := int(minf(255.0, float(d & 255) + float(lc & 255) * kk))
						var gg := int(minf(255.0, float((d >> 8) & 255) + float((lc >> 8) & 255) * kk))
						var bb := int(minf(255.0, float((d >> 16) & 255) + float((lc >> 16) & 255) * kk))
						lbuf[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
						var rx := sx - pox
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
		if ly_min < frame.light_y0:
			frame.light_y0 = ly_min
		if ly_max > frame.light_y1:
			frame.light_y1 = ly_max
		frame.has_light = true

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
	var fc := c is Callable
	var fa := a is Callable
	var fd := fade
	var cbuf := C
	var bayer := BAYER
	var pw := w
	var ph := h
	var pox := ox
	var poy := oy
	if not fc and not fa:
		if c == 0 or c == null:
			return
		var ci: int = int(c)
		var al: float = float(a) * fd
		var nat = _get_nat()
		if nat != null and not _clipped:
			nat.line_const(cbuf, pw, ph, pox, poy, sx, sy, ex, ey, ci, al)
			return
		if al >= 1.0:
			while true:
				var px0 := sx - pox
				var py0 := sy - poy
				if px0 >= 0 and py0 >= 0 and px0 < pw and py0 < ph:
					cbuf[py0 * pw + px0] = ci
				if sx == ex and sy == ey:
					break
				var e2 := 2 * err
				if e2 >= dy:
					err += dy
					sx += stepx
				if e2 <= dx:
					err += dx
					sy += stepy
		else:
			while true:
				if al > bayer[((sy & 3) << 2) | (sx & 3)]:
					var px0 := sx - pox
					var py0 := sy - poy
					if px0 >= 0 and py0 >= 0 and px0 < pw and py0 < ph:
						cbuf[py0 * pw + px0] = ci
				if sx == ex and sy == ey:
					break
				var e2 := 2 * err
				if e2 >= dy:
					err += dy
					sx += stepx
				if e2 <= dx:
					err += dx
					sy += stepy
		return
	var inv_n := 1.0 / float(n)
	while true:
		var u := float(i) * inv_n
		i += 1
		var cc = c.call(u, 0.0) if fc else c
		var aa: float = float(a.call(u, 0.0)) if fa else float(a)
		if cc != 0 and cc != null:
			var al: float = aa * fd
			if al >= 1.0 or al > bayer[((sy & 3) << 2) | (sx & 3)]:
				var px0 := sx - pox
				var py0 := sy - poy
				if px0 >= 0 and py0 >= 0 and px0 < pw and py0 < ph:
					cbuf[py0 * pw + px0] = cc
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
	var rr := r * r
	var dx := x1 - x0
	var dy := y1 - y0
	var L2 := dx * dx + dy * dy
	if L2 == 0.0:
		L2 = 1e-9
	var fc := c is Callable
	var fa := a is Callable
	var bx0 := minf(x0, x1) - r
	var by0 := minf(y0, y1) - r
	var bx1 := maxf(x0, x1) + r
	var by1 := maxf(y0, y1) + r
	var sx0: int
	var sx1: int
	var sy0: int
	var sy1: int
	var unrot := sn == 0.0 and cs == 1.0
	var ptx := tx
	var pty := ty
	var pfx := fx
	var pcs := cs
	var psn := sn
	var pox := ox
	var poy := oy
	var pw := w
	if unrot:
		var ax := ptx + bx0 * pfx
		var bxx := ptx + bx1 * pfx
		sx0 = maxi(int(floor(minf(ax, bxx))), pox)
		sx1 = mini(int(ceil(maxf(ax, bxx))), pox + pw - 1)
		sy0 = maxi(int(floor(pty + by0)), poy)
		sy1 = mini(int(ceil(pty + by1)), poy + h - 1)
	else:
		var ax2 := INF
		var bx2 := -INF
		var ay2 := INF
		var by2 := -INF
		for k in 4:
			var x := bx1 if (k & 1) else bx0
			var y := by1 if (k & 2) else by0
			var sx := toX(x, y)
			var sy := toY(x, y)
			ax2 = minf(ax2, sx)
			bx2 = maxf(bx2, sx)
			ay2 = minf(ay2, sy)
			by2 = maxf(by2, sy)
		sx0 = maxi(int(floor(ax2)), pox)
		sx1 = mini(int(ceil(bx2)), pox + pw - 1)
		sy0 = maxi(int(floor(ay2)), poy)
		sy1 = mini(int(ceil(by2)), poy + h - 1)
	if sx0 > sx1 or sy0 > sy1:
		return
	if unrot and not fc and not fa and not _clipped:
		if c == 0 or c == null:
			return
		var nat = _get_nat()
		if nat != null:
			nat.beam_const(C, pw, h, pox, poy, ptx, pty, pfx, x0, y0, x1, y1, width, int(c), float(a) * fade)
			return
	var cbuf := C
	var bayer := BAYER
	var fd := fade
	for sy in range(sy0, sy1 + 1):
		var row := (sy - poy) * pw - pox
		var by := (sy & 3) << 2
		var sdy := sy + 0.5 - pty
		for sx in range(sx0, sx1 + 1):
			var lx: float
			var ly: float
			if unrot:
				lx = (sx + 0.5 - ptx) * pfx
				ly = sdy
			else:
				var sdx := sx + 0.5 - ptx
				lx = (sdx * pcs + sdy * psn) * pfx
				ly = -sdx * psn + sdy * pcs
			var u := ((lx - x0) * dx + (ly - y0) * dy) / L2
			if u < 0.0:
				u = 0.0
			elif u > 1.0:
				u = 1.0
			var ppx := x0 + dx * u - lx
			var ppy := y0 + dy * u - ly
			var d2 := ppx * ppx + ppy * ppy
			if d2 > rr:
				continue
			var v := sqrt(d2) / r if (fc or fa) else 0.0
			var cc = c.call(u, v) if fc else c
			if cc == 0 or cc == null:
				continue
			var al: float = (float(a.call(u, v)) if fa else float(a)) * fd
			if al >= 1.0 or al > bayer[by | (sx & 3)]:
				cbuf[row + sx] = cc

func circle(cx: float, cy: float, r: float, c, a = 1) -> void:
	if r < 0.6:
		dot(cx, cy, _call2(c, 0.0, 0.0), _call2(a, 0.0, 0.0))
		return
	var rr := r * r
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	var cbuf := C
	var bayer := BAYER
	var fd := fade
	var pw := w
	var pox := ox
	var poy := oy
	if sn == 0.0 and cs == 1.0:
		var pfx := fx
		var ptx := tx
		var pty := ty
		var scx := ptx + cx * pfx
		var ax := ptx + (cx - r) * pfx
		var bx := ptx + (cx + r) * pfx
		var sx0 := maxi(int(floor(minf(ax, bx))), pox)
		var sx1 := mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		var sy0 := maxi(int(floor(pty + cy - r)), poy)
		var sy1 := mini(int(ceil(pty + cy + r)), poy + h - 1)
		if sx0 > sx1 or sy0 > sy1:
			return
		if cc_const and aa_const:
			if c == 0 or c == null:
				return
			var ci: int = int(c)
			var al: float = float(a) * fd
			var nat = _get_nat()
			if nat != null and not _clipped:
				nat.circle_const(cbuf, pw, h, pox, poy, ptx, pty, pfx, cx, cy, r, ci, al)
				return
			if al >= 1.0:
				for sy in range(sy0, sy1 + 1):
					var dy := (sy + 0.5 - pty) - cy
					var dy2 := dy * dy
					if dy2 > rr:
						continue
					var hw := sqrt(rr - dy2)
					var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
					var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
					var row := (sy - poy) * pw - pox
					for sx in range(ex0, ex1 + 1):
						var dx := (sx + 0.5 - ptx) * pfx - cx
						if dx * dx + dy2 <= rr:
							cbuf[row + sx] = ci
			else:
				for sy in range(sy0, sy1 + 1):
					var dy := (sy + 0.5 - pty) - cy
					var dy2 := dy * dy
					if dy2 > rr:
						continue
					var hw := sqrt(rr - dy2)
					var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
					var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
					var row := (sy - poy) * pw - pox
					var by := (sy & 3) << 2
					for sx in range(ex0, ex1 + 1):
						var dx := (sx + 0.5 - ptx) * pfx - cx
						if dx * dx + dy2 <= rr and al > bayer[by | (sx & 3)]:
							cbuf[row + sx] = ci
			return
		for sy in range(sy0, sy1 + 1):
			var dy := (sy + 0.5 - pty) - cy
			var dy2 := dy * dy
			if dy2 > rr:
				continue
			var hw := sqrt(rr - dy2)
			var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
			var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
			var row := (sy - poy) * pw - pox
			var by := (sy & 3) << 2
			for sx in range(ex0, ex1 + 1):
				var dx := (sx + 0.5 - ptx) * pfx - cx
				var d2 := dx * dx + dy2
				if d2 > rr:
					continue
				var d := sqrt(d2) / r
				var ang := atan2(dy, dx)
				var cc = c if cc_const else c.call(d, ang)
				if cc == 0 or cc == null:
					continue
				var al: float = (float(a) if aa_const else float(a.call(d, ang))) * fd
				if al >= 1.0 or al > bayer[by | (sx & 3)]:
					cbuf[row + sx] = cc
		return
	var ax2 := INF
	var bx2 := -INF
	var ay2 := INF
	var by2 := -INF
	for k in 4:
		var x := (cx + r) if (k & 1) else (cx - r)
		var y := (cy + r) if (k & 2) else (cy - r)
		var sx := toX(x, y)
		var sy := toY(x, y)
		ax2 = minf(ax2, sx)
		bx2 = maxf(bx2, sx)
		ay2 = minf(ay2, sy)
		by2 = maxf(by2, sy)
	var rsx0 := maxi(int(floor(ax2)), pox)
	var rsx1 := mini(int(ceil(bx2)), pox + pw - 1)
	var rsy0 := maxi(int(floor(ay2)), poy)
	var rsy1 := mini(int(ceil(by2)), poy + h - 1)
	var ptx2 := tx
	var pty2 := ty
	var pfx2 := fx
	var pcs := cs
	var psn := sn
	for sy in range(rsy0, rsy1 + 1):
		var row := (sy - poy) * pw - pox
		var by := (sy & 3) << 2
		var sdy := sy + 0.5 - pty2
		for sx in range(rsx0, rsx1 + 1):
			var sdx := sx + 0.5 - ptx2
			var dx := (sdx * pcs + sdy * psn) * pfx2 - cx
			var dy := (-sdx * psn + sdy * pcs) - cy
			var d2 := dx * dx + dy * dy
			if d2 > rr:
				continue
			var d := 0.0
			var ang := 0.0
			if not cc_const or not aa_const:
				d = sqrt(d2) / r
				ang = atan2(dy, dx)
			var cc = c if cc_const else c.call(d, ang)
			if cc == 0 or cc == null:
				continue
			var al: float = (float(a) if aa_const else float(a.call(d, ang))) * fd
			if al >= 1.0 or al > bayer[by | (sx & 3)]:
				cbuf[row + sx] = cc

func ellipse(cx: float, cy: float, rx: float, ry: float, c, a = 1) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	var cbuf := C
	var bayer := BAYER
	var fd := fade
	var pw := w
	var pox := ox
	var poy := oy
	if sn == 0.0 and cs == 1.0:
		var pfx := fx
		var ptx := tx
		var pty := ty
		var scx := ptx + cx * pfx
		var ax := ptx + (cx - rx) * pfx
		var bx := ptx + (cx + rx) * pfx
		var sx0 := maxi(int(floor(minf(ax, bx))), pox)
		var sx1 := mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		var sy0 := maxi(int(floor(pty + cy - ry)), poy)
		var sy1 := mini(int(ceil(pty + cy + ry)), poy + h - 1)
		if sx0 > sx1 or sy0 > sy1:
			return
		if cc_const and aa_const:
			if c == 0 or c == null:
				return
			var ci: int = int(c)
			var al: float = float(a) * fd
			var nat = _get_nat()
			if nat != null and not _clipped:
				nat.ellipse_const(cbuf, pw, h, pox, poy, ptx, pty, pfx, cx, cy, rx, ry, ci, al)
				return
			if al >= 1.0:
				for sy in range(sy0, sy1 + 1):
					var dy := ((sy + 0.5 - pty) - cy) / ry
					var dy2 := dy * dy
					if dy2 > 1.0:
						continue
					var hw := rx * sqrt(1.0 - dy2)
					var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
					var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
					var row := (sy - poy) * pw - pox
					for sx in range(ex0, ex1 + 1):
						var dx := ((sx + 0.5 - ptx) * pfx - cx) / rx
						if dx * dx + dy2 <= 1.0:
							cbuf[row + sx] = ci
			else:
				for sy in range(sy0, sy1 + 1):
					var dy := ((sy + 0.5 - pty) - cy) / ry
					var dy2 := dy * dy
					if dy2 > 1.0:
						continue
					var hw := rx * sqrt(1.0 - dy2)
					var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
					var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
					var row := (sy - poy) * pw - pox
					var by := (sy & 3) << 2
					for sx in range(ex0, ex1 + 1):
						var dx := ((sx + 0.5 - ptx) * pfx - cx) / rx
						if dx * dx + dy2 <= 1.0 and al > bayer[by | (sx & 3)]:
							cbuf[row + sx] = ci
			return
		for sy in range(sy0, sy1 + 1):
			var dy := ((sy + 0.5 - pty) - cy) / ry
			var dy2 := dy * dy
			if dy2 > 1.0:
				continue
			var hw := rx * sqrt(1.0 - dy2)
			var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
			var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
			var row := (sy - poy) * pw - pox
			var by := (sy & 3) << 2
			for sx in range(ex0, ex1 + 1):
				var dx := ((sx + 0.5 - ptx) * pfx - cx) / rx
				var d2 := dx * dx + dy2
				if d2 > 1.0:
					continue
				var d := sqrt(d2)
				var ang := atan2(dy, dx)
				var cc = c if cc_const else c.call(d, ang)
				if cc == 0 or cc == null:
					continue
				var al: float = (float(a) if aa_const else float(a.call(d, ang))) * fd
				if al >= 1.0 or al > bayer[by | (sx & 3)]:
					cbuf[row + sx] = cc
		return
	var ax2 := INF
	var bx2 := -INF
	var ay2 := INF
	var by2 := -INF
	for k in 4:
		var x := (cx + rx) if (k & 1) else (cx - rx)
		var y := (cy + ry) if (k & 2) else (cy - ry)
		var sx := toX(x, y)
		var sy := toY(x, y)
		ax2 = minf(ax2, sx)
		bx2 = maxf(bx2, sx)
		ay2 = minf(ay2, sy)
		by2 = maxf(by2, sy)
	var rsx0 := maxi(int(floor(ax2)), pox)
	var rsx1 := mini(int(ceil(bx2)), pox + pw - 1)
	var rsy0 := maxi(int(floor(ay2)), poy)
	var rsy1 := mini(int(ceil(by2)), poy + h - 1)
	var ptx2 := tx
	var pty2 := ty
	var pfx2 := fx
	var pcs := cs
	var psn := sn
	for sy in range(rsy0, rsy1 + 1):
		var row := (sy - poy) * pw - pox
		var by := (sy & 3) << 2
		var sdy := sy + 0.5 - pty2
		for sx in range(rsx0, rsx1 + 1):
			var sdx := sx + 0.5 - ptx2
			var dx := ((sdx * pcs + sdy * psn) * pfx2 - cx) / rx
			var dy := ((-sdx * psn + sdy * pcs) - cy) / ry
			var d2 := dx * dx + dy * dy
			if d2 > 1.0:
				continue
			var d := 0.0
			var ang := 0.0
			if not cc_const or not aa_const:
				d = sqrt(d2)
				ang = atan2(dy, dx)
			var cc = c if cc_const else c.call(d, ang)
			if cc == 0 or cc == null:
				continue
			var al: float = (float(a) if aa_const else float(a.call(d, ang))) * fd
			if al >= 1.0 or al > bayer[by | (sx & 3)]:
				cbuf[row + sx] = cc

func ring(cx: float, cy: float, r: float, wd: float, c, a = 1) -> void:
	var r0 := maxf(0.0, r - wd)
	var rr := r * r
	var r02 := r0 * r0
	var denom := (r - r0) if r != r0 else 1.0
	var cc_const: bool = not (c is Callable)
	var aa_const: bool = not (a is Callable)
	var cbuf := C
	var bayer := BAYER
	var fd := fade
	var pw := w
	var pox := ox
	var poy := oy
	var unrot := sn == 0.0 and cs == 1.0
	var ptx := tx
	var pty := ty
	var pfx := fx
	var pcs := cs
	var psn := sn
	var sx0: int
	var sx1: int
	var sy0: int
	var sy1: int
	if unrot:
		if cc_const and aa_const and not _clipped:
			if c == 0 or c == null:
				return
			var nat = _get_nat()
			if nat != null:
				nat.ring_const(cbuf, pw, h, pox, poy, ptx, pty, pfx, cx, cy, r, wd, int(c), float(a) * fd)
				return
		var ax := ptx + (cx - r) * pfx
		var bx := ptx + (cx + r) * pfx
		sx0 = maxi(int(floor(minf(ax, bx))), pox)
		sx1 = mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		sy0 = maxi(int(floor(pty + cy - r)), poy)
		sy1 = mini(int(ceil(pty + cy + r)), poy + h - 1)
	else:
		var ax2 := INF
		var bx2 := -INF
		var ay2 := INF
		var by2 := -INF
		for k in 4:
			var x := (cx + r) if (k & 1) else (cx - r)
			var y := (cy + r) if (k & 2) else (cy - r)
			var sx := toX(x, y)
			var sy := toY(x, y)
			ax2 = minf(ax2, sx)
			bx2 = maxf(bx2, sx)
			ay2 = minf(ay2, sy)
			by2 = maxf(by2, sy)
		sx0 = maxi(int(floor(ax2)), pox)
		sx1 = mini(int(ceil(bx2)), pox + pw - 1)
		sy0 = maxi(int(floor(ay2)), poy)
		sy1 = mini(int(ceil(by2)), poy + h - 1)
	if sx0 > sx1 or sy0 > sy1:
		return
	if unrot:
		var scx := ptx + cx * pfx
		for sy in range(sy0, sy1 + 1):
			var dy := (sy + 0.5 - pty) - cy
			var dy2 := dy * dy
			if dy2 > rr:
				continue
			var hw := sqrt(rr - dy2)
			var ex0 := maxi(sx0, int(floor(scx - hw - 1.0)))
			var ex1 := mini(sx1, int(ceil(scx + hw + 1.0)))
			var row := (sy - poy) * pw - pox
			var by := (sy & 3) << 2
			if dy2 < r02:
				var iw := sqrt(r02 - dy2)
				var ix0 := int(ceil(scx - iw + 1.0))
				var ix1 := int(floor(scx + iw - 1.0))
				for sx in range(ex0, ex1 + 1):
					if sx >= ix0 and sx <= ix1:
						continue
					var dx := (sx + 0.5 - ptx) * pfx - cx
					var d2 := dx * dx + dy2
					if d2 > rr or d2 < r02:
						continue
					var v := 0.0
					var ang := 0.0
					if not cc_const or not aa_const:
						v = 1.0 if wd <= 0.0 else (sqrt(d2) - r0) / denom
						ang = atan2(dy, dx)
					var cc = c if cc_const else c.call(v, ang)
					if cc == 0 or cc == null:
						continue
					var al: float = (float(a) if aa_const else float(a.call(v, ang))) * fd
					if al >= 1.0 or al > bayer[by | (sx & 3)]:
						cbuf[row + sx] = cc
			else:
				for sx in range(ex0, ex1 + 1):
					var dx := (sx + 0.5 - ptx) * pfx - cx
					var d2 := dx * dx + dy2
					if d2 > rr or d2 < r02:
						continue
					var v := 0.0
					var ang := 0.0
					if not cc_const or not aa_const:
						v = 1.0 if wd <= 0.0 else (sqrt(d2) - r0) / denom
						ang = atan2(dy, dx)
					var cc = c if cc_const else c.call(v, ang)
					if cc == 0 or cc == null:
						continue
					var al: float = (float(a) if aa_const else float(a.call(v, ang))) * fd
					if al >= 1.0 or al > bayer[by | (sx & 3)]:
						cbuf[row + sx] = cc
		return
	for sy in range(sy0, sy1 + 1):
		var row := (sy - poy) * pw - pox
		var by := (sy & 3) << 2
		var sdy := sy + 0.5 - pty
		for sx in range(sx0, sx1 + 1):
			var sdx := sx + 0.5 - ptx
			var dx := (sdx * pcs + sdy * psn) * pfx - cx
			var dy := (-sdx * psn + sdy * pcs) - cy
			var d2 := dx * dx + dy * dy
			if d2 > rr or d2 < r02:
				continue
			var v := 0.0
			var ang := 0.0
			if not cc_const or not aa_const:
				v = 1.0 if wd <= 0.0 else (sqrt(d2) - r0) / denom
				ang = atan2(dy, dx)
			var cc = c if cc_const else c.call(v, ang)
			if cc == 0 or cc == null:
				continue
			var al: float = (float(a) if aa_const else float(a.call(v, ang))) * fd
			if al >= 1.0 or al > bayer[by | (sx & 3)]:
				cbuf[row + sx] = cc

func arc(cx: float, cy: float, r: float, wd, a0: float, a1: float, c, a = 1) -> void:
	var span := a1 - a0
	var rr := r * r
	var wf := wd is Callable
	var fc := c is Callable
	var fa := a is Callable
	var tau := PI * 2.0
	var cbuf := C
	var bayer := BAYER
	var fd := fade
	var pw := w
	var pox := ox
	var poy := oy
	var unrot := sn == 0.0 and cs == 1.0
	var ptx := tx
	var pty := ty
	var pfx := fx
	var pcs := cs
	var psn := sn
	var sx0: int
	var sx1: int
	var sy0: int
	var sy1: int
	if unrot:
		var ax := ptx + (cx - r) * pfx
		var bx := ptx + (cx + r) * pfx
		sx0 = maxi(int(floor(minf(ax, bx))), pox)
		sx1 = mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		sy0 = maxi(int(floor(pty + cy - r)), poy)
		sy1 = mini(int(ceil(pty + cy + r)), poy + h - 1)
	else:
		var ax2 := INF
		var bx2 := -INF
		var ay2 := INF
		var by2 := -INF
		for k in 4:
			var x := (cx + r) if (k & 1) else (cx - r)
			var y := (cy + r) if (k & 2) else (cy - r)
			var sx := toX(x, y)
			var sy := toY(x, y)
			ax2 = minf(ax2, sx)
			bx2 = maxf(bx2, sx)
			ay2 = minf(ay2, sy)
			by2 = maxf(by2, sy)
		sx0 = maxi(int(floor(ax2)), pox)
		sx1 = mini(int(ceil(bx2)), pox + pw - 1)
		sy0 = maxi(int(floor(ay2)), poy)
		sy1 = mini(int(ceil(by2)), poy + h - 1)
	if sx0 > sx1 or sy0 > sy1:
		return
	for sy in range(sy0, sy1 + 1):
		var row := (sy - poy) * pw - pox
		var by := (sy & 3) << 2
		var sdy := sy + 0.5 - pty
		for sx in range(sx0, sx1 + 1):
			var dx: float
			var dy: float
			if unrot:
				dx = (sx + 0.5 - ptx) * pfx - cx
				dy = sdy - cy
			else:
				var sdx := sx + 0.5 - ptx
				dx = (sdx * pcs + sdy * psn) * pfx - cx
				dy = (-sdx * psn + sdy * pcs) - cy
			var d2 := dx * dx + dy * dy
			if d2 > rr:
				continue
			var d := sqrt(d2)
			if d > r:
				continue
			var ang := atan2(dy, dx) - a0
			ang -= floor(ang / tau) * tau
			if ang > span:
				continue
			var u := ang / span
			var ww: float = float(wd.call(u)) if wf else float(wd)
			if ww <= 0.0 or d < r - ww:
				continue
			var v := (d - (r - ww)) / ww
			var cc = c.call(u, v) if fc else c
			if cc == 0 or cc == null:
				continue
			var al: float = (float(a.call(u, v)) if fa else float(a)) * fd
			if al >= 1.0 or al > bayer[by | (sx & 3)]:
				cbuf[row + sx] = cc

func rect(x: float, y: float, rw: float, rh: float, c, a = 1) -> void:
	if sn == 0.0:
		if c == 0 or c == null:
			return
		var X0 := int(floor(x + 0.5))
		var Y0 := int(floor(y + 0.5))
		var X1 := int(floor(x + rw + 0.5))
		var Y1 := int(floor(y + rh + 0.5))
		if X0 >= X1 or Y0 >= Y1:
			return
		var ci: int = int(c)
		var al: float = float(a) * fade
		var cbuf := C
		var bayer := BAYER
		var pw := w
		var ph := h
		var pox := ox
		var poy := oy
		if cs == 1.0:
			var ptx := tx
			var pty := ty
			var pfx := fx
			var nat = _get_nat()
			if nat != null and not _clipped:
				nat.rect_const(cbuf, pw, ph, pox, poy, ptx, pty, pfx, X0, Y0, X1, Y1, ci, al)
				return
			var opaque := al >= 1.0
			for yy in range(Y0, Y1):
				var sy := int(floor(pty + float(yy) + 0.5))
				var py := sy - poy
				if py < 0 or py >= ph:
					continue
				var row := py * pw
				var by := (sy & 3) << 2
				for xx in range(X0, X1):
					var sx := int(floor(ptx + (float(xx) + 0.5) * pfx))
					var px0 := sx - pox
					if px0 < 0 or px0 >= pw:
						continue
					if opaque or al > bayer[by | (sx & 3)]:
						cbuf[row + px0] = ci
			return
		for yy in range(Y0, Y1):
			for xx in range(X0, X1):
				var sx := cellX(xx, yy)
				var sy := cellY(xx, yy)
				if al < 1.0 and al <= bayer[((sy & 3) << 2) | (sx & 3)]:
					continue
				var px0 := sx - pox
				var py := sy - poy
				if px0 < 0 or py < 0 or px0 >= pw or py >= ph:
					continue
				cbuf[py * pw + px0] = ci
		return
	shade(x, y, x + rw, y + rh, func(lx, ly, o) -> void:
		if lx < x or ly < y or lx >= x + rw or ly >= y + rh:
			return
		o.c = c
		o.a = a)

func poly(pts: Array, c, a = 1) -> void:
	var n := pts.size()
	if n == 0:
		return
	var x0 := INF
	var y0 := INF
	var x1 := -INF
	var y1 := -INF
	var pxs := PackedFloat64Array()
	var pys := PackedFloat64Array()
	pxs.resize(n)
	pys.resize(n)
	for i in n:
		var pxv: float = pts[i][0]
		var pyv: float = pts[i][1]
		pxs[i] = pxv
		pys[i] = pyv
		if pxv < x0:
			x0 = pxv
		if pxv > x1:
			x1 = pxv
		if pyv < y0:
			y0 = pyv
		if pyv > y1:
			y1 = pyv
	var fc := c is Callable
	var fa := a is Callable
	var cbuf := C
	var bayer := BAYER
	var fd := fade
	var pw := w
	var pox := ox
	var poy := oy
	var unrot := sn == 0.0 and cs == 1.0
	var ptx := tx
	var pty := ty
	var pfx := fx
	var pcs := cs
	var psn := sn
	var sx0: int
	var sx1: int
	var sy0: int
	var sy1: int
	if unrot:
		var ax := ptx + x0 * pfx
		var bx := ptx + x1 * pfx
		sx0 = maxi(int(floor(minf(ax, bx))), pox)
		sx1 = mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		sy0 = maxi(int(floor(pty + y0)), poy)
		sy1 = mini(int(ceil(pty + y1)), poy + h - 1)
	else:
		var ax2 := INF
		var bx2 := -INF
		var ay2 := INF
		var by2 := -INF
		for k in 4:
			var x := x1 if (k & 1) else x0
			var y := y1 if (k & 2) else y0
			var sx := toX(x, y)
			var sy := toY(x, y)
			ax2 = minf(ax2, sx)
			bx2 = maxf(bx2, sx)
			ay2 = minf(ay2, sy)
			by2 = maxf(by2, sy)
		sx0 = maxi(int(floor(ax2)), pox)
		sx1 = mini(int(ceil(bx2)), pox + pw - 1)
		sy0 = maxi(int(floor(ay2)), poy)
		sy1 = mini(int(ceil(by2)), poy + h - 1)
	if sx0 > sx1 or sy0 > sy1:
		return
	if unrot and not fc and not fa and not _clipped:
		if c == 0 or c == null:
			return
		var nat = _get_nat()
		if nat != null:
			nat.poly_const(cbuf, pxs, pys, n, pw, h, pox, poy, ptx, pty, pfx, sx0, sx1, sy0, sy1, int(c), float(a) * fd)
			return
	for sy in range(sy0, sy1 + 1):
		var row := (sy - poy) * pw - pox
		var by := (sy & 3) << 2
		var sdy := sy + 0.5 - pty
		for sx in range(sx0, sx1 + 1):
			var lx: float
			var ly: float
			if unrot:
				lx = (sx + 0.5 - ptx) * pfx
				ly = sdy
			else:
				var sdx := sx + 0.5 - ptx
				lx = (sdx * pcs + sdy * psn) * pfx
				ly = -sdx * psn + sdy * pcs
			var inside := false
			var j := n - 1
			for i in n:
				var yi := pys[i]
				var yj := pys[j]
				if (yi > ly) != (yj > ly):
					var xi := pxs[i]
					if lx < ((pxs[j] - xi) * (ly - yi)) / (yj - yi) + xi:
						inside = not inside
				j = i
			if not inside:
				continue
			var cc = c.call(lx, ly) if fc else c
			if cc == 0 or cc == null:
				continue
			var al: float = (float(a.call(lx, ly)) if fa else float(a)) * fd
			if al >= 1.0 or al > bayer[by | (sx & 3)]:
				cbuf[row + sx] = cc

func tri(x0: float, y0: float, x1: float, y1: float, x2: float, y2: float, c, a = 1) -> void:
	poly([[x0, y0], [x1, y1], [x2, y2]], c, a)

func glow(x: float, y: float, r: float, c, k := 0.5) -> void:
	if r < 1.0 or k <= 0.004:
		return
	var fk := fade * lightK
	var kfk := k * fk
	if kfk <= 0.004:
		return
	var cx := toX(x, y)
	var cy := toY(x, y)
	var nat = _get_nat()
	if nat != null and not _clipped:
		var span: int = nat.glow(L, _lx0, _lx1, w, h, ox, oy, cx, cy, r, int(c), k, fk)
		if span >= 0:
			var ly_min_n := span & 0xFFFF
			var ly_max_n := span >> 16
			if ly_min_n < frame.light_y0:
				frame.light_y0 = ly_min_n
			if ly_max_n > frame.light_y1:
				frame.light_y1 = ly_max_n
			frame.has_light = true
		return
	var r_lim := r * minf(1.0, 1.0 - sqrt(0.004 / kfk) + 1e-5)
	var pox := ox
	var poy := oy
	var pw := w
	var x0 := maxi(int(floor(cx - r_lim)), pox)
	var x1 := mini(int(ceil(cx + r_lim)), pox + pw - 1)
	var y0 := maxi(int(floor(cy - r_lim)), poy)
	var y1 := mini(int(ceil(cy + r_lim)), poy + h - 1)
	if x0 > x1 or y0 > y1:
		return
	var ci: int = int(c)
	var cr := float(ci & 255)
	var cg := float((ci >> 8) & 255)
	var cb := float((ci >> 16) & 255)
	var lbuf := L
	var lx0 := _lx0
	var lx1 := _lx1
	var ly_min := h
	var ly_max := -1
	var d_lim := (1.0 - sqrt(0.004 / kfk) + 1e-5)
	var d_lim2 := minf(1.0, d_lim * d_lim)
	var r_lim2 := r_lim * r_lim
	var unit_k := kfk <= 1.0
	for sy in range(y0, y1 + 1):
		var dys := sy + 0.5 - cy
		var dys2 := dys * dys
		if dys2 >= r_lim2:
			continue
		var dy := dys / r
		var dy2 := dy * dy
		var hw := sqrt(r_lim2 - dys2)
		var ex0 := maxi(x0, int(floor(cx - hw - 1.0)))
		var ex1 := mini(x1, int(ceil(cx + hw + 1.0)))
		var ry := sy - poy
		var row := ry * pw - pox
		var rmin := pw
		var rmax := -1
		for sx in range(ex0, ex1 + 1):
			var dx := (sx + 0.5 - cx) / r
			var d := dx * dx + dy2
			if d >= d_lim2:
				continue
			var f := 1.0 - sqrt(d)
			var kk := (f * f * k) * fk
			if kk <= 0.004:
				continue
			var i := row + sx
			var dd := lbuf[i]
			if dd == 0 and unit_k:
				lbuf[i] = (255 << 24) | (int(cb * kk) << 16) | (int(cg * kk) << 8) | int(cr * kk)
			else:
				var rr := int(minf(255.0, float(dd & 255) + cr * kk))
				var gg := int(minf(255.0, float((dd >> 8) & 255) + cg * kk))
				var bb := int(minf(255.0, float((dd >> 16) & 255) + cb * kk))
				lbuf[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
			var rx := sx - pox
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
		if ly_min < frame.light_y0:
			frame.light_y0 = ly_min
		if ly_max > frame.light_y1:
			frame.light_y1 = ly_max
		frame.has_light = true

func glow_line(x0: float, y0: float, x1: float, y1: float, r: float, c, k := 0.5) -> void:
	if r < 1.0 or k <= 0.004:
		return
	var fk := fade * lightK
	var kfk := k * fk
	if kfk <= 0.004:
		return
	var ax := toX(x0, y0)
	var ay := toY(x0, y0)
	var bx := toX(x1, y1)
	var by := toY(x1, y1)
	var nat = _get_nat()
	if nat != null and not _clipped:
		var span: int = nat.glow_line(L, _lx0, _lx1, w, h, ox, oy, ax, ay, bx, by, r, int(c), k, fk)
		if span >= 0:
			var ly_min_n := span & 0xFFFF
			var ly_max_n := span >> 16
			if ly_min_n < frame.light_y0:
				frame.light_y0 = ly_min_n
			if ly_max_n > frame.light_y1:
				frame.light_y1 = ly_max_n
			frame.has_light = true
		return
	var dx := bx - ax
	var dy := by - ay
	var L2 := dx * dx + dy * dy
	if L2 == 0.0:
		L2 = 1e-9
	var r_lim := r * minf(1.0, 1.0 - sqrt(0.004 / kfk) + 1e-5)
	var pox := ox
	var poy := oy
	var pw := w
	var X0 := maxi(int(floor(minf(ax, bx) - r_lim)), pox)
	var X1 := mini(int(ceil(maxf(ax, bx) + r_lim)), pox + pw - 1)
	var Y0 := maxi(int(floor(minf(ay, by) - r_lim)), poy)
	var Y1 := mini(int(ceil(maxf(ay, by) + r_lim)), poy + h - 1)
	if X0 > X1 or Y0 > Y1:
		return
	var ci: int = int(c)
	var cr := float(ci & 255)
	var cg := float((ci >> 8) & 255)
	var cb := float((ci >> 16) & 255)
	var rr_max := r_lim * r_lim
	var lbuf := L
	var lx0 := _lx0
	var lx1 := _lx1
	var ly_min := h
	var ly_max := -1
	var unit_k := kfk <= 1.0
	var has_dy := absf(dy) > 1e-6
	var inv_dy := (1.0 / dy) if has_dy else 0.0
	for sy in range(Y0, Y1 + 1):
		var py := sy + 0.5
		var ex0 := X0
		var ex1 := X1
		if has_dy:
			var u0 := clampf((py - r_lim - ay) * inv_dy, 0.0, 1.0)
			var u1 := clampf((py + r_lim - ay) * inv_dy, 0.0, 1.0)
			var xa := ax + dx * u0
			var xb := ax + dx * u1
			ex0 = maxi(X0, int(floor(minf(xa, xb) - r_lim - 1.0)))
			ex1 = mini(X1, int(ceil(maxf(xa, xb) + r_lim + 1.0)))
			if ex0 > ex1:
				continue
		var ry := sy - poy
		var row := ry * pw - pox
		var rmin := pw
		var rmax := -1
		var py_ay_dy := (py - ay) * dy
		for sx in range(ex0, ex1 + 1):
			var pxv := sx + 0.5
			var u := ((pxv - ax) * dx + py_ay_dy) / L2
			if u < 0.0:
				u = 0.0
			elif u > 1.0:
				u = 1.0
			var ex := ax + dx * u - pxv
			var ey := ay + dy * u - py
			var d2 := ex * ex + ey * ey
			if d2 >= rr_max:
				continue
			var f := 1.0 - sqrt(d2) / r
			var kk := (f * f * k) * fk
			if kk <= 0.004:
				continue
			var i := row + sx
			var dd := lbuf[i]
			if dd == 0 and unit_k:
				lbuf[i] = (255 << 24) | (int(cb * kk) << 16) | (int(cg * kk) << 8) | int(cr * kk)
			else:
				var rr := int(minf(255.0, float(dd & 255) + cr * kk))
				var gg := int(minf(255.0, float((dd >> 8) & 255) + cg * kk))
				var bb := int(minf(255.0, float((dd >> 16) & 255) + cb * kk))
				lbuf[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
			var rx := sx - pox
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
		if ly_min < frame.light_y0:
			frame.light_y0 = ly_min
		if ly_max > frame.light_y1:
			frame.light_y1 = ly_max
		frame.has_light = true

func glow_ring(x: float, y: float, R: float, r: float, c, k := 0.5) -> void:
	if r < 1.0 or k <= 0.004:
		return
	var fk := fade * lightK
	var kfk := k * fk
	if kfk <= 0.004:
		return
	var cx := toX(x, y)
	var cy := toY(x, y)
	var nat = _get_nat()
	if nat != null and not _clipped:
		var span: int = nat.glow_ring(L, _lx0, _lx1, w, h, ox, oy, cx, cy, R, r, int(c), k, fk)
		if span >= 0:
			var ly_min_n := span & 0xFFFF
			var ly_max_n := span >> 16
			if ly_min_n < frame.light_y0:
				frame.light_y0 = ly_min_n
			if ly_max_n > frame.light_y1:
				frame.light_y1 = ly_max_n
			frame.has_light = true
		return
	var r_lim := r * minf(1.0, 1.0 - sqrt(0.004 / kfk) + 1e-5)
	var E := R + r_lim
	var pox := ox
	var poy := oy
	var pw := w
	var X0 := maxi(int(floor(cx - E)), pox)
	var X1 := mini(int(ceil(cx + E)), pox + pw - 1)
	var Y0 := maxi(int(floor(cy - E)), poy)
	var Y1 := mini(int(ceil(cy + E)), poy + h - 1)
	if X0 > X1 or Y0 > Y1:
		return
	var E2 := E * E
	var r_in := maxf(0.0, R - r_lim)
	var r_in2 := r_in * r_in
	var ci: int = int(c)
	var cr := float(ci & 255)
	var cg := float((ci >> 8) & 255)
	var cb := float((ci >> 16) & 255)
	var lbuf := L
	var lx0 := _lx0
	var lx1 := _lx1
	var ly_min := h
	var ly_max := -1
	var unit_k := kfk <= 1.0
	for sy in range(Y0, Y1 + 1):
		var dy := sy + 0.5 - cy
		var dy2 := dy * dy
		if dy2 >= E2:
			continue
		var hw := sqrt(E2 - dy2)
		var ex0 := maxi(X0, int(floor(cx - hw - 1.0)))
		var ex1 := mini(X1, int(ceil(cx + hw + 1.0)))
		var ry := sy - poy
		var row := ry * pw - pox
		var rmin := pw
		var rmax := -1
		for sx in range(ex0, ex1 + 1):
			var dx := sx + 0.5 - cx
			var d2 := dx * dx + dy2
			if d2 >= E2 or (r_in > 0.0 and d2 <= r_in2):
				continue
			var d := absf(sqrt(d2) - R) / r
			if d >= 1.0:
				continue
			var f := 1.0 - d
			var kk := (f * f * k) * fk
			if kk <= 0.004:
				continue
			var i := row + sx
			var dd := lbuf[i]
			if dd == 0 and unit_k:
				lbuf[i] = (255 << 24) | (int(cb * kk) << 16) | (int(cg * kk) << 8) | int(cr * kk)
			else:
				var rr := int(minf(255.0, float(dd & 255) + cr * kk))
				var gg := int(minf(255.0, float((dd >> 8) & 255) + cg * kk))
				var bb := int(minf(255.0, float((dd >> 16) & 255) + cb * kk))
				lbuf[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
			var rx := sx - pox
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
		if ly_min < frame.light_y0:
			frame.light_y0 = ly_min
		if ly_max > frame.light_y1:
			frame.light_y1 = ly_max
		frame.has_light = true

func sprite(rows: Array, pal: Dictionary, x: float, y: float, opts := {}) -> void:
	var k: float = opts.get("scale", 1.0)
	var a: float = opts.get("a", 1.0)
	var W: int = rows[0].length() if rows.size() > 0 else 0
	var tint = opts.get("tint")
	var flip_x: bool = opts.get("flip", false)
	var flip_y: bool = opts.get("flipY", false)
	var cache := {}
	for r in rows.size():
		var row_str: String = rows[r]
		var row := (rows.size() - 1 - r) if flip_y else r
		for q in row_str.length():
			var ch: String = row_str[q]
			if ch == "." or ch == " ":
				continue
			var c = tint
			if c == null:
				if cache.has(ch):
					c = cache[ch]
				else:
					c = COLOR.hex(pal[ch]) if pal.has(ch) else 0
					cache[ch] = c
			if c == 0 or c == null:
				continue
			var col: int = (W - 1 - q) if flip_x else q
			if k == 1.0:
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
	var mw: int = m.w
	var mh: int = m.h
	var md = m.data
	var fc := c is Callable
	var fa := a is Callable
	for my in mh:
		var row := my * mw
		for mx in mw:
			if md[row + mx]:
				dot(x + mx, y + my, c.call(mx, my) if fc else c, a.call(mx, my) if fa else a)

func outline(m: Dictionary, x: float, y: float, c, a = 1) -> void:
	var mw: int = m.w
	var mh: int = m.h
	var md = m.data
	var fc := c is Callable
	var fa := a is Callable
	for my in range(-1, mh + 1):
		for mx in range(-1, mw + 1):
			var inside: bool = mx >= 0 and my >= 0 and mx < mw and my < mh and bool(md[my * mw + mx])
			if inside:
				continue
			var adj: bool = (mx - 1 >= 0 and my >= 0 and mx - 1 < mw and my < mh and bool(md[my * mw + mx - 1])) \
				or (mx + 1 >= 0 and my >= 0 and mx + 1 < mw and my < mh and bool(md[my * mw + mx + 1])) \
				or (mx >= 0 and my - 1 >= 0 and mx < mw and my - 1 < mh and bool(md[(my - 1) * mw + mx])) \
				or (mx >= 0 and my + 1 >= 0 and mx < mw and my + 1 < mh and bool(md[(my + 1) * mw + mx]))
			if adj:
				dot(x + mx, y + my, c.call(mx, my) if fc else c, a.call(mx, my) if fa else a)

func jround_(x: float) -> int:
	return int(floor(x + 0.5))
