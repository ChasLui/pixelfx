extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Snow",
	desc = "Snow at three depths in a gusty breeze: far specks, drifting flakes, big near crystals that spin and glow; they settle on a sparkling drift and melt away.",
	tags = ["weather", "snow", "winter", "cold", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 12.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#0c1020", "#161d36", "#24304f", "#3a4a72", "#5f74a3", "#93abd6", "#cfe0fa", "#ffffff"],
		seed = 6,
	},
}

const D := 12.0

const LAYERS := [
	{ n = 230, m = [1, 2], air = 1.0, sway = [1.0, 3.0], wind = 3.0, gust = 0.4 },
	{ n = 140, m = [2, 3], air = 0.8, sway = [3.0, 7.0], wind = 6.0, gust = 0.7 },
	{ n = 24, m = [2, 3], air = 0.74, sway = [8.0, 15.0], wind = 9.0, gust = 1.0 },
]

const AXIS := [[1, 0], [-1, 0], [0, 1], [0, -1]]
const DIAG := [[1, 1], [-1, -1], [1, -1], [-1, 1]]

static func bank(x: float) -> float:
	return -3.0 + 1.6 * M.sin(x * 0.045 + 1.3) + 1.1 * M.sin(x * 0.12 + 0.4) + 0.6 * M.sin(x * 0.31 + 2.0)

static func gust(t: float) -> float:
	return 10.0 * M.sin((M.TAU * t) / D + 0.6) + 4.0 * M.sin((M.TAU * 2.0 * t) / D + 2.1)

static var _haze_a := PackedFloat64Array()
static var _bank_t := PackedFloat64Array()

static func _init_tables() -> void:
	if _haze_a.size() == 182:
		return
	_haze_a.resize(182)
	for yy in range(-171, 11):
		_haze_a[yy + 171] = 0.26 + 0.22 * M.smooth(-170.0, 0.0, yy + 0.5)
	_bank_t.resize(320)
	for i in 320:
		_bank_t[i] = bank(-160 + i + 0.5)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_init_tables()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	var haze: int = C.mix(Cc[1], Cc[2], 0.4)
	if p.sn == 0.0 and p.cs == 1.0:
		var nat_h = L.native()
		if nat_h != null and not p._clipped:
			nat_h.weather_rain_haze(p.C, _haze_a, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, haze, 10)
		else:
			var Cbuf: PackedInt32Array = p.C
			var PW: int = p.w
			var PH: int = p.h
			var pox: int = p.ox
			var poy: int = p.oy
			var pty: float = p.ty
			var ptx: float = p.tx
			var pfx: float = p.fx
			var fade: float = p.fade
			var hr: float = float((haze >> 16) & 255)
			var hg: float = float((haze >> 8) & 255)
			var hb: float = float(haze & 255)
			var hrgb: int = haze & 0xFFFFFF
			var ax: float = ptx + (-160.0 + 0.5) * pfx
			var bx: float = ptx + (159.0 + 0.5) * pfx
			var rx0: int = maxi(0, int(floor(minf(ax, bx))) - pox)
			var rx1: int = mini(PW - 1, int(floor(maxf(ax, bx))) - pox)
			if rx0 <= rx1:
				for yy in range(-170, 10):
					var sy: int = int(floor(pty + yy + 0.5))
					var ry: int = sy - poy
					if ry < 0 or ry >= PH:
						continue
					var aa: float = _haze_a[clampi(yy + 171, 0, 181)] * fade
					if aa <= 0.004:
						continue
					var row: int = ry * PW
					var empty_px: int = ((int(aa * 255.0) & 255) << 24) | hrgb
					var oma: float = 1.0 - aa
					for rx in range(rx0, rx1 + 1):
						var j: int = row + rx
						var d: int = Cbuf[j]
						if d == 0:
							Cbuf[j] = empty_px
						else:
							var da: float = float((d >> 24) & 255) / 255.0
							var oa: float = aa + da * oma
							var k: float = aa / oa
							var ik: float = 1.0 - k
							var cb: int = int(hr * k + float((d >> 16) & 255) * ik) & 255
							var cg: int = int(hg * k + float((d >> 8) & 255) * ik) & 255
							var cr: int = int(hb * k + float(d & 255) * ik) & 255
							Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
	else:
		L.pixel_pass(p, META, -170.0, 9.0, func(x: float, y: float, out) -> void:
			out.c = haze
			out.a = _haze_a[clampi(int(floor(y)) + 171, 0, 181)]
			out.b = 1)
	layer(q, t, S, Cc, 0)
	drift(q, t, S, Cc)
	layer(q, t, S, Cc, 1)

static func draw(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	layer(q, t, S, Cc, 2)

static func layer(q, t: float, S, Cc: Array, li: int) -> void:
	var Ly: Dictionary = LAYERS[li]
	var sd = S * 13 + li
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = L.native()
		if nat != null:
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			var sp: int = nat.weather_snow_layer(q.C, q.L, q._lx0, q._lx1, cc_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(sd), li, int(Ly.n), int(Ly.m[0]), int(Ly.m[1])]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D, float(Ly.air), float(Ly.sway[0]), float(Ly.sway[1]), float(Ly.wind), float(Ly.gust)]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			return
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	var c6: int = Cc[6]
	var c7: int = Cc[7]
	L.trips(t, D, Ly.n, sd, Ly.m[0], Ly.m[1], func(u: float, k: int, m: int, i: int) -> void:
		var j: int = M.wrap(k, m)
		var dur: float = D / m
		var tf: float = dur * Ly.air
		var age: float = minf(u * dur, tf)
		var sw: float = Ly.sway[0] + RNG.rand(sd, i, j, 3) * (Ly.sway[1] - Ly.sway[0])
		var f := 0.25 + RNG.rand(sd, i, j, 4) * 0.35
		var ph := RNG.rand(sd, i, j, 5) * M.TAU
		var born: float = t - u * dur
		var x: float = -175.0 + RNG.rand(sd, i, j, 2) * 350.0 + Ly.wind * age + (gust(born + age) - gust(born)) * Ly.gust + sw * M.sin(M.TAU * f * age + ph)
		var xl: float = -175.0 + RNG.rand(sd, i, j, 2) * 350.0 + Ly.wind * tf + (gust(born + tf) - gust(born)) * Ly.gust + sw * M.sin(M.TAU * f * tf + ph)
		var y0 := -176.0
		var y1: float = bank(xl) - 0.5 if li != 0 else -110.0 + RNG.rand(sd, i, j, 1) * 106.0
		var y: float = y0 + (y1 - y0) * (age / tf)
		var rest: float = u * dur - tf
		if li == 0:
			var a: float = minf(1.0, (1.0 - u) * 6.0)
			q.dot(x, y, c4 if RNG.rand(sd, i, j, 6) < 0.5 else c5, a)
			return
		var fade: float = 1.0 if rest <= 0.0 else 1.0 - rest / (dur - tf)
		if li == 1:
			var big := RNG.rand(sd, i, j, 6) < 0.3
			if rest > 0.0:
				q.dot(xl, y1, c7, fade * 0.9)
				return
			q.px(x, y, C.WHITE if big else c7)
			if big:
				for e in AXIS:
					q.px(x + e[0], y + e[1], c5)
			else:
				q.px(x + 1.0, y, c6)
				q.px(x, y + 1.0, c6)
				q.px(x + 1.0, y + 1.0, c5)
			return
		var r6 := RNG.rand(sd, i, j, 6)
		var r: int = 3 if r6 < 0.4 else (4 if r6 < 0.8 else 5)
		var spin := 1.5 + RNG.rand(sd, i, j, 7) * 2.5
		if rest > 0.0:
			q.dot(xl - 1.0, y1, c6, fade)
			q.dot(xl, y1, C.WHITE, fade)
			q.dot(xl + 1.0, y1, c6, fade)
			q.glow(xl, y1, 5.0, c5, 0.25 * fade)
			return
		crystal(q, x, y, r, int(floor(age * spin + RNG.rand(sd, i, j, 8) * 2.0)) % 2, Cc))

static func crystal(q, x: float, y: float, r: int, turn: int, Cc: Array) -> void:
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	var lng: Array = DIAG if turn != 0 else AXIS
	var shrt: Array = AXIS if turn != 0 else DIAG
	var R := r - 1 if turn != 0 else r
	for e in lng:
		var dx: int = e[0]
		var dy: int = e[1]
		for d in range(1, R + 1):
			q.px(X + dx * d, Y + dy * d, C.WHITE if d == R else Cc[6])
		var nubs: Array = ([R - 1] if R >= 3 else []) if turn != 0 else ([R - 1, R - 2] if R >= 5 else ([R - 1] if R >= 4 else []))
		for n in nubs:
			var ox: int = dx if turn != 0 else dy
			var oy: int = -dy if turn != 0 else -dx
			q.px(X + dx * n + (0 if turn != 0 else ox), Y + dy * n + oy, Cc[4])
			q.px(X + dx * n + (-dx if turn != 0 else -ox) + (dx if turn != 0 else 0), Y + dy * n + (0 if turn != 0 else -oy), Cc[4])
	var lim: int = 1 if turn != 0 else maxi(1, int(floor(R / 2.0)))
	for e in shrt:
		var dx: int = e[0]
		var dy: int = e[1]
		for d in range(1, lim + 1):
			q.px(X + dx * d, Y + dy * d, Cc[6] if d == 1 else Cc[5])
	q.px(X, Y, C.WHITE)
	q.glow(X + 0.5, Y + 0.5, r * 2.5 + 5.0, Cc[5], 0.13)
	q.light(X, Y, Cc[6], 0.4)

static func drift(q, t: float, S, Cc: Array) -> void:
	var B := L.box(META)
	var bx0 := int(B.x0)
	var bx1 := int(B.x1)
	var bank_t: PackedFloat64Array = _bank_t if (bx0 == -160 and bx1 == 160 and _bank_t.size() == 320) else PackedFloat64Array()
	if bank_t.is_empty():
		bank_t.resize(maxi(1, bx1 - bx0))
		for i in bank_t.size():
			bank_t[i] = bank(bx0 + i + 0.5)
	var used_nat := false
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = q._get_nat()
		if nat != null:
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			var sp: int = nat.weather_snow_drift(q.C, q.L, q._lx0, q._lx1, bank_t, cc_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, bx0, bx1, bank_t.size(), int(C.WHITE)]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			used_nat = true
	if not used_nat:
		L.pixel_pass(q, META, -7.0, 9.0, func(x: float, y: float, out) -> void:
			var top: float = bank_t[clampi(int(floor(x)) - bx0, 0, bank_t.size() - 1)]
			var d := y - top
			if d < 0.0:
				return
			out.c = C.WHITE if d < 1.0 else (Cc[7] if d < 2.0 else (Cc[6] if d < 3.5 else (Cc[5] if d < 6.0 else Cc[4])))
			if d < 1.0:
				out.l = Cc[6]
				out.k = 0.12)
	for i in 18:
		var x: float = -156.0 + RNG.rand(S, i, 81) * 312.0
		var c := 1 + int(floor(RNG.rand(S, i, 82) * 3.0))
		var tw: float = M.sin((M.TAU * c * t) / D + RNG.rand(S, i, 83) * M.TAU)
		if tw < 0.55:
			continue
		var y: float = ceil(bank(x)) + int(floor(RNG.rand(S, i, 84) * 3.0))
		var k := (tw - 0.55) / 0.45
		q.px(x, y, C.WHITE)
		if k > 0.5:
			for e in [[1, 0], [-1, 0], [0, -1]]:
				q.px(x + e[0], y + e[1], Cc[6])
		q.glow(x + 0.5, y + 0.5, 6.0, Cc[6], 0.35 * k)
