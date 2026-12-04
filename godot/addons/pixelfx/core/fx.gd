extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const PAINTER = preload("res://addons/pixelfx/core/painter.gd")
const FRAME = preload("res://addons/pixelfx/core/frame.gd")
const REFS = preload("res://addons/pixelfx/core/refs.gd")

const FADE := 0.3

static func create_frame(w: int, h: int, ox := 0, oy := 0):
	return FRAME.new(w, h, ox, oy)

static func clear_frame(f):
	f.color.fill(0)
	f.light.fill(0)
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
	var n: int = f.w * f.h
	var C: PackedInt64Array = f.color
	var L: PackedInt64Array = f.light
	var flat := bg is int or bg is float
	if out.size() < n * 4:
		out.resize(n * 4)
	if bg == null:
		out.fill(0)
		for i in n:
			var c0 := C[i]
			var l0 := L[i] & 0xffffff
			if c0 == 0 and l0 == 0:
				continue
			var cc := c0
			var ca := BITS.ushr(cc, 24)
			var r := float(cc & 255)
			var g := float((cc >> 8) & 255)
			var b := float((cc >> 16) & 255)
			var a := 255.0 if ca == 255 else float(ca)
			if l0 != 0:
				var lr := (l0 & 255) * light_k
				var lg := ((l0 >> 8) & 255) * light_k
				var lb := ((l0 >> 16) & 255) * light_k
				if a < 255:
					var pa := a / 255.0
					var pr := r * pa + lr
					var pg := g * pa + lg
					var pb := b * pa + lb
					var na := minf(1.0, maxf(pa, maxf(lr, maxf(lg, lb)) / 255.0))
					if na > 0:
						r = minf(255.0, pr / na)
						g = minf(255.0, pg / na)
						b = minf(255.0, pb / na)
						a = na * 255.0
				else:
					r = minf(255.0, r + lr)
					g = minf(255.0, g + lg)
					b = minf(255.0, b + lb)
			var j0 := i * 4
			out[j0] = _byte(r)
			out[j0 + 1] = _byte(g)
			out[j0 + 2] = _byte(b)
			out[j0 + 3] = _byte(a)
		return out
	for i in n:
		var c := C[i]
		var l := L[i] & 0xffffff
		var r := 0.0
		var g := 0.0
		var b := 0.0
		var a := 0.0
		var ca := BITS.ushr(c, 24)
		if ca == 255:
			r = c & 255
			g = (c >> 8) & 255
			b = (c >> 16) & 255
			a = 255.0
		elif bg == null:
			r = c & 255
			g = (c >> 8) & 255
			b = (c >> 16) & 255
			a = float(ca)
		else:
			var k = bg if flat else bg[i]
			var fa := ca / 255.0
			r = (c & 255) * fa + (k & 255) * (1.0 - fa)
			g = ((c >> 8) & 255) * fa + ((k >> 8) & 255) * (1.0 - fa)
			b = ((c >> 16) & 255) * fa + ((k >> 16) & 255) * (1.0 - fa)
			a = 255.0
		if l != 0:
			var lr := (l & 255) * light_k
			var lg := ((l >> 8) & 255) * light_k
			var lb := ((l >> 16) & 255) * light_k
			if a < 255:
				var pa := a / 255.0
				var pr := r * pa + lr
				var pg := g * pa + lg
				var pb := b * pa + lb
				var na := minf(1.0, maxf(pa, maxf(lr, maxf(lg, lb)) / 255.0))
				if na > 0:
					r = minf(255.0, pr / na)
					g = minf(255.0, pg / na)
					b = minf(255.0, pb / na)
					a = na * 255.0
			else:
				r = minf(255.0, r + lr)
				g = minf(255.0, g + lg)
				b = minf(255.0, b + lb)
		var j := i * 4
		out[j] = byte_of(r)
		out[j + 1] = byte_of(g)
		out[j + 2] = byte_of(b)
		out[j + 3] = byte_of(a)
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

	func _init(mod, o: Dictionary) -> void:
		meta = mod.META
		options = SELF.resolve_options(meta, o)
		_D = float(meta.get("duration", 1.0))
		_simulated = REFS.has_method_named(mod, "create")
		_impl = mod.create(options) if _simulated else mod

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
		if layer != "front" and REFS.has_method_named(_impl, "draw_back"):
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
