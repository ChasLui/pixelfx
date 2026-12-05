extends RefCounted

const FT = preload("res://addons/pixelfx/core/font.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")

const HEART := [
	"..kkk...kkk..",
	".khhok.khook.",
	"khwhookoooomk",
	"khwoooooooomk",
	"khoooooooommk",
	"kooooooooomdk",
	".kooooooomdk.",
	"..kooooomdk..",
	"...kooomdk...",
	"....komdk....",
	".....kdk.....",
	"......k......",
]

static var _ids := PackedInt32Array()
static var _edges := PackedByteArray()
static var _gbits_cache := {}
static var _gbits_buf := PackedByteArray()
static var _it_i32 := PackedInt32Array()
static var _it_f64 := PackedFloat64Array()
static var _dummy_i32 := PackedInt32Array([0])

static func _glyph_bytes(g: Dictionary) -> PackedByteArray:
	var cached = _gbits_cache.get(g)
	if cached != null:
		return cached
	var gh: int = g.rows.size()
	var gw: int = int(g.w)
	var b := PackedByteArray()
	b.resize(gw * gh)
	for gy in gh:
		var row: Array = g.rows[gy]
		var off := gy * gw
		for gx in gw:
			b[off + gx] = 1 if row[gx] else 0
	_gbits_cache[g] = b
	return b

static func _apply_span(p, span: int) -> void:
	if span >= 0:
		var ly0 := span & 65535
		var ly1 := span >> 16
		if ly0 < p.frame.light_y0:
			p.frame.light_y0 = ly0
		if ly1 > p.frame.light_y1:
			p.frame.light_y1 = ly1
		p.frame.has_light = true

static func spell(s: String, font := "big") -> Dictionary:
	var F: Dictionary = FT.FONTS[font]
	var letters := []
	var x := 0
	for i in s.length():
		var ch := s[i]
		var g = FT.glyph_of(ch, font)
		var w: int = int(g.w) if g != null else int(F.space)
		letters.append({ ch = ch, g = g, x = x, w = w, h = F.h })
		x += w + int(F.gap)
	return { letters = letters, w = maxi(0, x - int(F.gap)), h = F.h }

static func _row_open(r, gx: int) -> bool:
	if r == null:
		return true
	for i in [gx, gx - 1, gx + 1]:
		if i >= 0 and i < r.size() and r[i]:
			return false
	return true

static func _at(x: int, y: int, x0: int, y0: int, x1: int, y1: int, W: int) -> int:
	if x < x0 or y < y0 or x >= x1 or y >= y1:
		return 0
	return _ids[(y - y0) * W + (x - x0)]

static func _item_alpha(it: Dictionary) -> float:
	var a = it.get("a")
	return 1.0 if a == null else a

static func draw_word(p, items: Array, st: Dictionary) -> void:
	if items.is_empty():
		return
	var x0 := INF
	var y0 := INF
	var x1 := -INF
	var y1 := -INF
	for it in items:
		var g: Dictionary = it.g
		var h: float = g.rows.size() * float(it.sy)
		var w: float = int(g.w) * float(it.sx)
		var sl: float = absf(float(it.get("slant", 0.0))) * g.rows.size()
		x0 = minf(x0, it.x - sl)
		x1 = maxf(x1, it.x + w + sl)
		y0 = minf(y0, it.y)
		y1 = maxf(y1, it.y + h)
	var ow := int(st.get("ow", 1))
	var ix0 := int(floorf(x0)) - 1 - ow
	var iy0 := int(floorf(y0)) - 1 - ow
	var ix1 := int(ceilf(x1)) + 2 + ow
	var iy1 := int(ceilf(y1)) + 3 + ow
	var W := ix1 - ix0
	var H := iy1 - iy0
	if W <= 0 or H <= 0:
		return
	if W * H > _ids.size():
		_ids.resize(W * H * 2)
		_edges.resize(W * H * 2)
	var nat_r = p._get_nat()
	if nat_r != null:
		var nit_r := items.size()
		if _it_i32.size() < nit_r * 3:
			_it_i32.resize(nit_r * 3)
		if _it_f64.size() < nit_r * 5:
			_it_f64.resize(nit_r * 5)
		var gtot := 0
		for k in nit_r:
			var g: Dictionary = items[k].g
			gtot += int(g.w) * g.rows.size()
		if _gbits_buf.size() < maxi(1, gtot):
			_gbits_buf.resize(maxi(1, gtot))
		var goff := 0
		for k in nit_r:
			var it: Dictionary = items[k]
			var g: Dictionary = it.g
			var gw: int = int(g.w)
			var gh: int = g.rows.size()
			var gb := _glyph_bytes(g)
			var gsz := gw * gh
			for bi in gsz:
				_gbits_buf[goff + bi] = gb[bi]
			_it_i32[k * 3 + 0] = goff
			_it_i32[k * 3 + 1] = gw
			_it_i32[k * 3 + 2] = gh
			_it_f64[k * 5 + 0] = float(it.x)
			_it_f64[k * 5 + 1] = float(it.y)
			_it_f64[k * 5 + 2] = float(it.sx)
			_it_f64[k * 5 + 3] = float(it.sy)
			_it_f64[k * 5 + 4] = float(it.get("slant", 0.0))
			goff += gsz
		nat_r.ui_draw_word_raster(_ids, _edges, _gbits_buf, _it_i32, _it_f64, PackedInt32Array([nit_r, ix0, iy0, W, H]))
	else:
		_ids.fill(0)
		_edges.fill(0)
		for k in items.size():
			var it: Dictionary = items[k]
			var g: Dictionary = it.g
			var gh: int = g.rows.size()
			var gw: int = int(g.w)
			var h: float = gh * float(it.sy)
			var bot: float = it.y + h
			var sl: float = float(it.get("slant", 0.0))
			var py := int(floorf(it.y))
			var py1 := int(ceilf(bot))
			while py < py1:
				var gy := int(floorf((py + 0.5 - it.y) / it.sy))
				if gy >= 0 and gy < gh:
					var shift := int(M.jround(((bot - py - 0.5) / it.sy) * sl))
					var ry: float = py + 0.5 - it.y - gy * it.sy
					var row: Array = g.rows[gy]
					var up = g.rows[gy - 1] if gy > 0 else null
					var dn = g.rows[gy + 1] if gy < gh - 1 else null
					var px := int(floorf(it.x + shift)) - 1
					var px1 := int(ceilf(it.x + shift + gw * float(it.sx)))
					while px <= px1:
						var fx: float = px + 0.5 - it.x - shift
						var gx := int(floorf(fx / it.sx))
						if gx >= 0 and gx < gw and row[gx]:
							var idx := (py - iy0) * W + (px - ix0)
							if idx >= 0 and idx < W * H:
								_ids[idx] = k + 1
								var rx: float = fx - gx * it.sx
								var e := 0
								if ry < 1.0 and _row_open(up, gx):
									e |= 1
								if ry >= it.sy - 1.0 and _row_open(dn, gx):
									e |= 2
								if rx < 1.0 and not (gx > 0 and row[gx - 1]):
									e |= 4
								_edges[idx] = e
						px += 1
				py += 1
	var F: Array = st.fill
	var nF := F.size()
	var shine = st.get("shine")
	var glint = st.get("glint")
	if glint == null:
		glint = C.WHITE
	var edge_col = st.get("edge")
	var under_col = st.get("under")
	var shadow_col = st.get("shadow")
	var outline_col = st.get("outline")
	var sy0 = st.get("shineY")
	if sy0 == null:
		sy0 = iy0
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var fill_a := PackedInt32Array()
			fill_a.resize(nF)
			for fi in nF:
				fill_a[fi] = int(F[fi])
			var nit := items.size()
			var it_y := PackedFloat64Array()
			var it_h := PackedFloat64Array()
			var it_a := PackedFloat64Array()
			var it_fl := PackedFloat64Array()
			it_y.resize(nit)
			it_h.resize(nit)
			it_a.resize(nit)
			it_fl.resize(nit)
			for ki in nit:
				var itk: Dictionary = items[ki]
				it_y[ki] = float(itk.y)
				it_h[ki] = float(itk.g.rows.size()) * float(itk.sy)
				it_a[ki] = _item_alpha(itk)
				it_fl[ki] = float(itk.get("flash", 0.0)) if itk.get("flash") != null else 0.0
			var ec: int = int(edge_col) if edge_col != null else 0
			var uc: int = int(under_col) if under_col != null else 0
			var oc: int = int(outline_col) if outline_col != null else 0
			var sc: int = int(shadow_col) if shadow_col != null else 0
			var gc: int = int(glint) if glint != null else C.WHITE
			nat.ui_draw_word_emit(p.C, _ids, _edges, fill_a, nF, it_y, it_h, it_a, it_fl, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, ix0, iy0, W, H, ow, ec, uc, oc, sc, gc, shine != null, float(shine) if shine != null else 0.0, float(sy0))
			return
	for y in range(iy0, iy1):
		for x in range(ix0, ix1):
			var id := _at(x, y, ix0, iy0, ix1, iy1, W)
			if id != 0:
				var it: Dictionary = items[id - 1]
				var v: float = (y + 0.5 - it.y) / (it.g.rows.size() * it.sy)
				var i := mini(nF - 1, maxi(0, int(floorf((1.0 - v) * nF))))
				var col = F[i]
				var e: int = _edges[(y - iy0) * W + (x - ix0)]
				if (e & 1) != 0:
					col = F[nF - 1] if edge_col == null else edge_col
				elif (e & 2) != 0:
					col = F[0] if under_col == null else under_col
				elif (e & 4) != 0 and i < nF - 1:
					col = F[i + 1]
				if shine != null:
					var d: float = absf(x + 0.5 - (y + 0.5 - sy0) * 0.6 - shine)
					if d < 1.1:
						col = C.WHITE
					elif d < 2.4:
						col = glint
				var flash: float = float(it.get("flash", 0.0)) if it.get("flash") != null else 0.0
				if flash > 0.6 or (flash > 0.25 and v < 0.5):
					col = C.WHITE
				p.dot(x, y, col, _item_alpha(it))
				continue
			var n := 0
			var dy := -ow
			while dy <= ow and n == 0:
				var dx := -ow
				while dx <= ow and n == 0:
					if ow < 2 or absi(dx) + absi(dy) < 4:
						n = _at(x + dx, y + dy, ix0, iy0, ix1, iy1, W)
					dx += 1
				dy += 1
			if n != 0:
				p.dot(x, y, outline_col, _item_alpha(items[n - 1]))
				continue
			var s := _at(x - ow, y - 1 - ow, ix0, iy0, ix1, iy1, W)
			if s == 0:
				s = _at(x + 1 - ow, y - 1 - ow, ix0, iy0, ix1, iy1, W)
			if s == 0:
				s = _at(x - ow, y - ow, ix0, iy0, ix1, iy1, W)
			if s != 0 and shadow_col != null and shadow_col != 0:
				p.dot(x, y, shadow_col, _item_alpha(items[s - 1]) * 0.9)

static func tint_actor(p, A, k: float, ramp: Array) -> void:
	if A == null or k <= 0.12:
		return
	var m: Dictionary = A.mask
	var pix = A.pixels
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and m.data is PackedByteArray and m.w > 0 and m.h > 0:
		var nat_a = p._get_nat()
		if nat_a != null:
			var has_p: bool = pix is PackedInt32Array and pix.size() >= m.w * m.h
			nat_a.ui_actor_fx(p.C, p.L, p.frame.light_x0, p.frame.light_x1, m.data, pix if has_p else _dummy_i32, PackedInt32Array([0, p.w, p.h, p.ox, p.oy, m.w, m.h, 1 if has_p else 0, int(ramp[0]), int(ramp[1]), int(ramp[2]), C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, float(A.x), float(A.y), k, 0.0, 0.0]))
			return
	var cut: float = 0.0 if k > 0.6 else (0.22 if k > 0.3 else 0.5)
	for j in m.h:
		for i in m.w:
			var q: int = j * m.w + i
			if m.data[q] == 0:
				continue
			var l: float = C.luma(pix[q]) if pix != null else 0.6
			if l < cut:
				continue
			if l > 0.5:
				p.px(A.x + i, A.y + j, C.WHITE if k > 0.8 else ramp[2])
			elif l > 0.22:
				p.px(A.x + i, A.y + j, ramp[1])
			else:
				p.px(A.x + i, A.y + j, ramp[0])

static func _has(m: Dictionary, i: int, j: int) -> bool:
	return i >= 0 and j >= 0 and i < m.w and j < m.h and m.data[j * m.w + i] != 0

static func light_actor(p, A, c, k: float, rim := 0.0, t := 0.0) -> void:
	if A == null or (k <= 0.01 and rim <= 0.01):
		return
	var m: Dictionary = A.mask
	var pix = A.pixels
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and m.data is PackedByteArray and m.w > 0 and m.h > 0:
		var nat_l = p._get_nat()
		if nat_l != null:
			var has_p: bool = pix is PackedInt32Array and pix.size() >= m.w * m.h
			_apply_span(p, nat_l.ui_actor_fx(p.C, p.L, p.frame.light_x0, p.frame.light_x1, m.data, pix if has_p else _dummy_i32, PackedInt32Array([1, p.w, p.h, p.ox, p.oy, m.w, m.h, 1 if has_p else 0, int(c), 0, 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, float(A.x), float(A.y), k, rim, t])))
			return
	for j in m.h:
		for i in m.w:
			var q: int = j * m.w + i
			if m.data[q] == 0:
				continue
			if k > 0.01:
				p.light(A.x + i, A.y + j, c, k * (1.1 - (0.5 * j) / m.h))
			if rim <= 0.01 or not _has(m, i - 1, j) or not _has(m, i + 1, j) or not _has(m, i, j - 1):
				continue
			if _has(m, i - 2, j) and _has(m, i + 2, j) and _has(m, i, j - 2):
				continue
			var f: float = rim * (0.75 + 0.35 * M.noise(j * 0.6 - t * 8, i * 3))
			if f > 0.25:
				var base = c
				if pix != null and pix[q] != 0:
					base = pix[q]
				p.px(A.x + i, A.y + j, C.mix(base, c, minf(0.85, f)))

static func halo_actor(p, A, c, k: float, t := 0.0) -> void:
	if A == null or k <= 0.02:
		return
	var m: Dictionary = A.mask
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and m.data is PackedByteArray and m.w > 0 and m.h > 0:
		var nat_h = p._get_nat()
		if nat_h != null:
			nat_h.ui_actor_fx(p.C, p.L, p.frame.light_x0, p.frame.light_x1, m.data, _dummy_i32, PackedInt32Array([2, p.w, p.h, p.ox, p.oy, m.w, m.h, 0, int(c), 0, 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, float(A.x), float(A.y), k, 0.0, t]))
			return
	p.outline(A.mask, A.x, A.y, c, func(mx: float, my: float) -> float: return k * (0.75 + 0.45 * M.noise(my * 0.45 - t * 7, mx * 3)))

static func panel(p, x: float, y: float, w: float, h: float, col: Dictionary, opts := {}) -> void:
	if w < 2 or h < 2:
		return
	var r: float = opts.get("r", 3)
	var a: float = opts.get("a", 1)
	var shine = opts.get("shine")
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_p = p._get_nat()
		if nat_p != null:
			nat_p.ui_panel(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(col.outline), int(col.rim), int(col.top), int(col.body), int(col.low), C.WHITE, 1 if shine != null else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, w, h, r, a, float(shine) if shine != null else 0.0]))
			return
	var X1 := x + w
	var Y1 := y + h
	p.shade(x, y, X1, Y1, func(px: float, py: float, o) -> void:
		var cx: float = maxf(x + r - px, maxf(0.0, px - (X1 - r)))
		var cy: float = maxf(y + r - py, maxf(0.0, py - (Y1 - r)))
		var e: float = r - sqrt(cx * cx + cy * cy) if (cx > 0 and cy > 0) else minf(minf(px - x, X1 - px), minf(py - y, Y1 - py))
		if e < 0:
			return
		o.a = a
		if e < 1:
			o.c = col.outline
			return
		if py - y < 2:
			o.c = col.rim
			return
		if Y1 - py < 2:
			o.c = col.low
			return
		if shine != null:
			var d: float = absf(px - (py - y) * 0.6 - shine)
			if d < 1.3:
				o.c = C.WHITE
				return
			if d < 3:
				o.c = col.rim
				return
		o.c = col.top if py - y < h * 0.45 else col.body)

static func heart_pal(Cp: Array) -> Dictionary:
	return { k = Cp[0], w = C.WHITE, h = Cp[5], o = Cp[4], m = Cp[3], d = Cp[2] }

static func shake(t: float, amp: float, t0 := 0.0, len := 0.3, seed := 1, hz := 32.0) -> Array:
	if t < t0 or t > t0 + len:
		return [0, 0]
	var k := 1.0 - (t - t0) / len
	return [M.jround(M.noise(t * hz, seed) * amp * k * 1.7), M.jround(M.noise(t * hz, seed + 7) * amp * k * 1.3)]
