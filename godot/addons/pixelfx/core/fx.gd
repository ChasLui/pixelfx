extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const PAINTER = preload("res://addons/pixelfx/core/painter.gd")
const FRAME = preload("res://addons/pixelfx/core/frame.gd")
const REFS = preload("res://addons/pixelfx/core/refs.gd")

const FADE := 0.3
static var _div_lut := PackedByteArray()
static var _threads := -1
static var _nat = null
static var _nat_checked := false

static func native():
	if not _nat_checked:
		_nat_checked = true
		if OS.get_environment("PFX_NO_NATIVE").is_empty() and ClassDB.class_exists(&"PixelfxNative"):
			_nat = ClassDB.instantiate(&"PixelfxNative")
	return _nat

static func thread_count() -> int:
	if _threads < 0:
		if OS.has_feature("threads") and not OS.has_feature("web") and OS.get_processor_count() >= 4 and OS.get_environment("PFX_NO_THREADS").is_empty():
			_threads = mini(4, OS.get_processor_count() / 2)
		else:
			_threads = 1
	return _threads

static func _composite_rows(tmp: PackedInt32Array, L: PackedInt32Array, lx0: PackedInt32Array, lx1: PackedInt32Array, lut: PackedByteArray, w: int, y_start: int, y_end: int, light_k: float, lk1: bool, tmp_y0 := 0) -> void:
	for y in range(y_start, y_end):
		var x0 := lx0[y]
		var x1 := lx1[y]
		if x0 > x1:
			continue
		if x0 < 0:
			x0 = 0
		if x1 >= w:
			x1 = w - 1
		var row_start := y * w + x0
		var row_end := y * w + x1 + 1
		var dst_off := tmp_y0 * w
		for i in range(row_start, row_end):
			var l0: int = L[i] & 0xffffff
			if l0 == 0:
				continue
			var ti_idx := i - dst_off
			var c0: int = tmp[ti_idx]
			var ca: int = (c0 >> 24) & 255
			if ca == 255 and lk1:
				var ri := (c0 & 255) + (l0 & 255)
				if ri > 255:
					ri = 255
				var gi := ((c0 >> 8) & 255) + ((l0 >> 8) & 255)
				if gi > 255:
					gi = 255
				var bi := ((c0 >> 16) & 255) + ((l0 >> 16) & 255)
				if bi > 255:
					bi = 255
				tmp[ti_idx] = (255 << 24) | (bi << 16) | (gi << 8) | ri
				continue
			if c0 == 0 and lk1:
				var lri := l0 & 255
				var lgi := (l0 >> 8) & 255
				var lbi := (l0 >> 16) & 255
				var m := lri
				if lgi > m:
					m = lgi
				if lbi > m:
					m = lbi
				var base := m << 8
				tmp[ti_idx] = (m << 24) | (lut[base | lbi] << 16) | (lut[base | lgi] << 8) | lut[base | lri]
				continue
			if lk1:
				var lri2 := l0 & 255
				var lgi2 := (l0 >> 8) & 255
				var lbi2 := (l0 >> 16) & 255
				var lm := lri2
				if lgi2 > lm:
					lm = lgi2
				if lbi2 > lm:
					lm = lbi2
				var na_i := ca if ca >= lm else lm
				var pa := float(ca) / 255.0
				var na := float(na_i) / 255.0
				var pr := float(c0 & 255) * pa + float(lri2)
				var pg := float((c0 >> 8) & 255) * pa + float(lgi2)
				var pb := float((c0 >> 16) & 255) * pa + float(lbi2)
				var r2 := pr / na
				var g2 := pg / na
				var b2 := pb / na
				var br2: int
				if r2 >= 255.0:
					br2 = 255
				else:
					var ir2 := int(r2)
					var dr2 := r2 - float(ir2)
					br2 = ir2 + 1 if (dr2 > 0.5 or (dr2 == 0.5 and (ir2 & 1) != 0)) else ir2
				var bg2b: int
				if g2 >= 255.0:
					bg2b = 255
				else:
					var ig2 := int(g2)
					var dg2 := g2 - float(ig2)
					bg2b = ig2 + 1 if (dg2 > 0.5 or (dg2 == 0.5 and (ig2 & 1) != 0)) else ig2
				var bb2: int
				if b2 >= 255.0:
					bb2 = 255
				else:
					var ib2 := int(b2)
					var db2 := b2 - float(ib2)
					bb2 = ib2 + 1 if (db2 > 0.5 or (db2 == 0.5 and (ib2 & 1) != 0)) else ib2
				tmp[ti_idx] = (na_i << 24) | (bb2 << 16) | (bg2b << 8) | br2
				continue
			var r := float(c0 & 255)
			var g := float((c0 >> 8) & 255)
			var b := float((c0 >> 16) & 255)
			var a := float(ca)
			var lr := float(l0 & 255) * light_k
			var lg := float((l0 >> 8) & 255) * light_k
			var lb := float((l0 >> 16) & 255) * light_k
			if ca < 255:
				var pa := a / 255.0
				var pr := r * pa + lr
				var pg := g * pa + lg
				var pb := b * pa + lb
				var na := minf(1.0, maxf(pa, maxf(lr, maxf(lg, lb)) / 255.0))
				if na > 0.0:
					r = minf(255.0, pr / na)
					g = minf(255.0, pg / na)
					b = minf(255.0, pb / na)
					a = na * 255.0
			else:
				r = minf(255.0, r + lr)
				g = minf(255.0, g + lg)
				b = minf(255.0, b + lb)
			var br: int
			if r <= 0.0:
				br = 0
			elif r >= 255.0:
				br = 255
			else:
				var ir := int(r)
				var dr := r - float(ir)
				br = ir + 1 if (dr > 0.5 or (dr == 0.5 and (ir & 1) != 0)) else ir
			var bg2: int
			if g <= 0.0:
				bg2 = 0
			elif g >= 255.0:
				bg2 = 255
			else:
				var ig := int(g)
				var dg := g - float(ig)
				bg2 = ig + 1 if (dg > 0.5 or (dg == 0.5 and (ig & 1) != 0)) else ig
			var bb: int
			if b <= 0.0:
				bb = 0
			elif b >= 255.0:
				bb = 255
			else:
				var ib := int(b)
				var db := b - float(ib)
				bb = ib + 1 if (db > 0.5 or (db == 0.5 and (ib & 1) != 0)) else ib
			var ba: int
			if a <= 0.0:
				ba = 0
			elif a >= 255.0:
				ba = 255
			else:
				var ia := int(a)
				var da := a - float(ia)
				ba = ia + 1 if (da > 0.5 or (da == 0.5 and (ia & 1) != 0)) else ia
			tmp[ti_idx] = (ba << 24) | (bb << 16) | (bg2 << 8) | br

static func _ensure_div_lut() -> PackedByteArray:
	if _div_lut.is_empty():
		var lut := PackedByteArray()
		lut.resize(65536)
		for m in range(1, 256):
			var na := float(m) / 255.0
			var base := m << 8
			lut[base] = 0
			lut[base | m] = 255
			for v in range(1, m):
				var vr := float(v) / na
				var iv := int(vr)
				var dv := vr - float(iv)
				lut[base | v] = iv + 1 if (dv > 0.5 or (dv == 0.5 and (iv & 1) != 0)) else iv
		_div_lut = lut
	return _div_lut

static func create_frame(w: int, h: int, ox := 0, oy := 0):
	return FRAME.new(w, h, ox, oy)

static func clear_frame(f):
	f.color.fill(0)
	if f.has_light:
		f.light.fill(0)
		f.light_x0.fill(f.w)
		f.light_x1.fill(-1)
		f.light_y0 = f.h
		f.light_y1 = -1
		f.has_light = false
	return f

static func painter_for(f):
	if f.painter == null:
		f.painter = PAINTER.new(f)
	return f.painter.reset()

static func is_ramp(v) -> bool:
	if not (v is Array) or (v as Array).is_empty():
		return false
	for c in v:
		if c is float or c is int:
			continue
		if c is String:
			var s: String = c
			if s.begins_with("#") and s.length() >= 4 and s.length() <= 9 and ("0x" + s.substr(1)).is_valid_hex_number():
				continue
		return false
	return true

static func resolve_options(meta: Dictionary, o: Dictionary = {}) -> Dictionary:
	var defaults: Dictionary = meta.get("options", {})
	var opts := {}
	for k in defaults:
		opts[k] = defaults[k]
	for k in o:
		opts[k] = o[k]
	for k in defaults:
		var def = defaults[k]
		if is_ramp(def) and o.has(k) and is_ramp(o[k]) and (o[k] as Array).size() != (def as Array).size():
			var resampled: Array = COLOR.fit(o[k], (def as Array).size())
			var hexes := []
			for v in resampled:
				hexes.append(COLOR.to_hex(v))
			opts[k] = hexes
	if meta.get("actor", 0) and not opts.has("actor"):
		var ACTOR = preload("res://addons/pixelfx/core/actor.gd")
		opts.actor = ACTOR.stock_actor(2 if meta.actor == 2 else 1)
	return opts

static func create_fx(mod, o: Dictionary = {}):
	return Fx.new(mod, o)

static func composite(f, out: PackedByteArray, bg = null, light_k := 1.0) -> PackedByteArray:
	var w: int = f.w
	var h: int = f.h
	var n: int = w * h
	var C: PackedInt32Array = f.color
	var L: PackedInt32Array = f.light
	if bg == null:
		var nat = native()
		if nat != null:
			if out.size() != n * 4:
				out.resize(n * 4)
			nat.composite_transparent(C, L, f.light_x0, f.light_x1, out, w, h, f.light_y0, f.light_y1, light_k, f.has_light)
			return out
		if not f.has_light or light_k <= 0.0:
			out.resize(0)
			out.append_array(C.to_byte_array())
			return out
		var lx0: PackedInt32Array = f.light_x0
		var lx1: PackedInt32Array = f.light_x1
		var ly0: int = maxi(0, f.light_y0)
		var ly1: int = mini(h - 1, f.light_y1)
		while ly0 <= ly1 and lx0[ly0] > lx1[ly0]:
			ly0 += 1
		while ly1 >= ly0 and lx0[ly1] > lx1[ly1]:
			ly1 -= 1
		var lk1 := light_k == 1.0
		var lut: PackedByteArray = _div_lut if not _div_lut.is_empty() else _ensure_div_lut()
		var rows_span := ly1 - ly0 + 1
		var nt := thread_count()
		if nt > 1 and rows_span >= 48 and w * rows_span >= 12000:
			var bands := []
			bands.resize(nt)
			for ti in nt:
				var ys := ly0 + (ti * rows_span) / nt
				var ye := ly0 + ((ti + 1) * rows_span) / nt
				bands[ti] = C.slice(ys * w, ye * w)
			var gid := WorkerThreadPool.add_group_task(func(ti: int) -> void:
				var ys := ly0 + (ti * rows_span) / nt
				var ye := ly0 + ((ti + 1) * rows_span) / nt
				_composite_rows(bands[ti], L, lx0, lx1, lut, w, ys, ye, light_k, lk1, ys), nt, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
			out.resize(0)
			if ly0 > 0:
				out.append_array(C.slice(0, ly0 * w).to_byte_array())
			for ti in nt:
				out.append_array((bands[ti] as PackedInt32Array).to_byte_array())
			if ly1 + 1 < h:
				out.append_array(C.slice((ly1 + 1) * w, n).to_byte_array())
			return out
		var tmp: PackedInt32Array = C.duplicate()
		if rows_span > 0:
			_composite_rows(tmp, L, lx0, lx1, lut, w, ly0, ly1 + 1, light_k, lk1, 0)
		out.resize(0)
		out.append_array(tmp.to_byte_array())
		return out
	var flat := bg is int or bg is float
	if out.size() < n * 4:
		out.resize(n * 4)
	var bg_int := int(bg) if flat else 0
	var has_l: bool = f.has_light
	for i in n:
		var c: int = C[i]
		var l: int = (L[i] & 0xffffff) if has_l else 0
		var r := 0.0
		var g := 0.0
		var b := 0.0
		var ca: int = (c >> 24) & 255
		if ca == 255:
			r = float(c & 255)
			g = float((c >> 8) & 255)
			b = float((c >> 16) & 255)
		else:
			var k: int = bg_int if flat else int(bg[i])
			var fa := float(ca) / 255.0
			var ifa := 1.0 - fa
			r = float(c & 255) * fa + float(k & 255) * ifa
			g = float((c >> 8) & 255) * fa + float((k >> 8) & 255) * ifa
			b = float((c >> 16) & 255) * fa + float((k >> 16) & 255) * ifa
		if l != 0:
			r = minf(255.0, r + float(l & 255) * light_k)
			g = minf(255.0, g + float((l >> 8) & 255) * light_k)
			b = minf(255.0, b + float((l >> 16) & 255) * light_k)
		out.encode_u32(i * 4, (255 << 24) | (_byte(b) << 16) | (_byte(g) << 8) | _byte(r))
	return out

static func _byte(v: float) -> int:
	if v <= 0.0 or is_nan(v):
		return 0
	if v >= 255.0:
		return 255
	var i := int(v)
	if float(i) == v:
		return i
	var d: float = v - float(i)
	if d > 0.5:
		return i + 1
	if d < 0.5:
		return i
	return i + (1 if i % 2 else 0)

static func byte_of(v: float) -> int:
	return _byte(v)

class Fx extends RefCounted:
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const PAINTER = preload("res://addons/pixelfx/core/painter.gd")
	const REFS = preload("res://addons/pixelfx/core/refs.gd")
	const SELF = preload("res://addons/pixelfx/core/fx.gd")

	var meta: Dictionary
	var options: Dictionary
	var t := 0.0
	var _impl
	var _D := 1.0
	var _stop_at := INF
	var _simulated := false
	var _has_draw_back := false

	func _init(mod, o: Dictionary) -> void:
		meta = mod.META
		options = SELF.resolve_options(meta, o)
		_D = float(meta.get("duration", 1.0))
		_simulated = REFS.has_method_named(mod, "create")
		_impl = mod.create(options) if _simulated else mod
		_has_draw_back = REFS.has_method_named(_impl, "draw_back")

	func update(dt: float) -> void:
		t += dt
		if not _simulated:
			return
		var n := maxi(1, int(ceil(dt * 120.0 - 1e-9)))
		for i in n:
			_impl.update(dt / n)

	func draw(frame, layer = null) -> void:
		var p = frame.painter
		if p == null:
			p = PAINTER.new(frame)
			frame.painter = p
		p.reset()
		p.place(options.get("x", 0.0), options.get("y", 0.0), bool(options.get("flip", false)), options.get("angle", 0.0))
		p.fade = 1.0 if _stop_at == INF else MATH.clamp(1.0 - (t - _stop_at) / FADE)
		p.lightK = options.get("light", 1.0)
		var tt := fposmod(t, _D) if meta.get("loop", false) else minf(t, _D)
		if layer != "front" and _has_draw_back:
			p.layer = "back"
			_impl.draw_back(p, tt, options)
		if layer != "back":
			p.layer = "front"
			_impl.draw(p, tt, options)

	func stop() -> void:
		if _stop_at == INF:
			_stop_at = t

	func done() -> bool:
		return t - _stop_at >= FADE or (not meta.get("loop", false) and t >= _D)
