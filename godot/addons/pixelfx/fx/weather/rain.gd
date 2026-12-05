extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Rain",
	desc = "Slanted rain at four depths: far drops fade into the dark, near ones glint and splash, drops ring the puddles and a low mist drifts over the wet floor.",
	tags = ["weather", "rain", "storm", "water", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 8.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#0e1322", "#1a2440", "#283a5e", "#3a5482", "#5674a8", "#84a6d6", "#c0dcf8", "#f2f8ff"],
		density = 1.0,
		seed = 4,
	},
}

const D := 8.0
const SLANT := -0.2
const UX: float = SLANT / sqrt(SLANT * SLANT + 1.0)
const UY: float = 1.0 / sqrt(SLANT * SLANT + 1.0)

const LAYERS := [
	{ n = 200.0, m = [10, 13], len = 2.0, col = [2, 2, 3], stop = [-80.0, -6.0] },
	{ n = 150.0, m = [14, 17], len = 4.0, col = [2, 3, 4], stop = [-45.0, -2.0] },
	{ n = 96.0, m = [19, 23], len = 7.0, col = [3, 4, 5], z = [0.0, 1.4], size = [0.15, 0.4] },
	{ n = 42.0, m = [25, 29], len = 13.0, col = [3, 5, 7], z = [2.0, 6.5], size = [0.6, 1.0], near = true },
]

static func snap(t: float) -> float:
	return M.jround(t * 3e4) / 3e4

static func pools(S) -> Array:
	var out := []
	for i in 5:
		var x: float = -150.0 + i * 66.0 + RNG.rand(S, i, 61) * 30.0
		var w: float = 16.0 + RNG.rand(S, i, 63) * 26.0
		out.append({ x0 = x, x1 = x + w, y = 3.0 + floor(RNG.rand(S, i, 62) * 3.0) })
	return out

static func pool_at(P: Array, x: float, y: float):
	for p in P:
		if x >= p.x0 + 2.0 and x <= p.x1 - 2.0 and absf(y - p.y) < 1.5:
			return p
	return null

static var _haze_a := PackedFloat64Array()
static var _mist_prof := PackedFloat64Array()
static var _mist_prev := PackedFloat64Array()

static func _init_tables() -> void:
	if _haze_a.size() == 172:
		return
	_haze_a.resize(172)
	for yy in range(-171, 1):
		_haze_a[yy + 171] = 0.3 + 0.26 * M.smooth(-170.0, 0.0, yy + 0.5)
	_mist_prof.resize(34)
	for yy in range(-22, 12):
		_mist_prof[yy + 22] = M.smooth(-22.0, -4.0, yy + 0.5) * (1.0 - M.smooth(7.0, 10.0, yy + 0.5))
	_mist_prev.resize(320)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_init_tables()
	t = snap(t)
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	var P := pools(S)
	var haze: int = C.mix(Cc[0], Cc[1], 0.6)
	if p.sn == 0.0 and p.cs == 1.0 and L.native() != null:
		L.native().weather_rain_haze(p.C, _haze_a, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, haze, 0)
	elif p.sn == 0.0 and p.cs == 1.0:
		var Cbuf: PackedInt32Array = p.C
		var PW: int = p.w
		var PH: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var pty: float = p.ty
		var ptx: float = p.tx
		var pfx: float = p.fx
		var fade: float = p.fade
		var hr: int = (haze >> 16) & 255
		var hg: int = (haze >> 8) & 255
		var hb: int = haze & 255
		var hrgb: int = haze & 0xFFFFFF
		var ax: float = ptx + (-160.0 + 0.5) * pfx
		var bx: float = ptx + (159.0 + 0.5) * pfx
		var rx0: int = maxi(0, int(floor(minf(ax, bx))) - pox)
		var rx1: int = mini(PW - 1, int(floor(maxf(ax, bx))) - pox)
		if rx0 <= rx1:
			for yy in range(-170, 1):
				var sy: int = int(floor(pty + yy + 0.5))
				var ry: int = sy - poy
				if ry < 0 or ry >= PH:
					continue
				var aa: float = _haze_a[clampi(yy + 171, 0, 171)] * fade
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
		L.pixel_pass(p, META, -170.0, -0.5, func(x: float, y: float, out) -> void:
			out.c = haze
			out.a = _haze_a[clampi(int(floor(y)) + 171, 0, 171)]
			out.b = 1)
	wet_floor(q, t, S, Cc, P)
	var G := L.field(S + 21, 256, 128, [4, 8, 16])
	for li in 3:
		layer(q, t, S, Cc, P, li, o.density, G)
	mist(p, t, S, Cc)

static func draw(p, t: float, o: Dictionary) -> void:
	_init_tables()
	t = snap(t)
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	var P := pools(S)
	var G := L.field(S + 21, 256, 128, [4, 8, 16])
	layer(q, t, S, Cc, P, 3, o.density, G)

static func layer(q, t: float, S, Cc: Array, P: Array, li: int, density: float, G: Dictionary) -> void:
	var Ly: Dictionary = LAYERS[li]
	var sd: int = S * 11 + li
	var c0: int = Cc[Ly.col[0]]
	var c1: int = Cc[Ly.col[1]]
	var c2: int = Cc[Ly.col[2]]
	var ln: float = Ly.len
	var n := int(M.jround(Ly.n * density))
	var gd: PackedFloat64Array = G.d
	var sweep: float = (256.0 * t) / D
	var zoned: bool = Ly.has("z")
	var near: bool = Ly.get("near", false)
	var cold: int = Cc[5]
	var m0: int = int(Ly.m[0])
	var m_span: float = float(Ly.m[1] - Ly.m[0] + 1)
	var td: float = t / D
	var z0: float = Ly.z[0] if zoned else Ly.stop[0]
	var zspan: float = (Ly.z[1] - Ly.z[0]) if zoned else (Ly.stop[1] - Ly.stop[0])
	var sz0: float = Ly.size[0] if zoned else 0.0
	var szspan: float = (Ly.size[1] - Ly.size[0]) if zoned else 0.0
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = L.native()
		if nat != null:
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			var nP := P.size()
			var pf_p := PackedFloat64Array()
			pf_p.resize(maxi(3, nP * 3))
			for pi_i in nP:
				var pd: Dictionary = P[pi_i]
				pf_p[pi_i * 3 + 0] = float(pd.x0)
				pf_p[pi_i * 3 + 1] = float(pd.x1)
				pf_p[pi_i * 3 + 2] = float(pd.y)
			var sp: int = nat.weather_rain_layer(q.C, q.L, q._lx0, q._lx1, gd, cc_i, pf_p, PackedInt32Array([q.w, q.h, q.ox, q.oy, sd, li, n, m0, int(Ly.m[1]), 1 if zoned else 0, 1 if near else 0, c0, c1, c2, nP]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D, SLANT, UX, UY, ln, z0, zspan, sz0, szspan]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			return
	var gy_const: float = 9.0 + li * 40.0
	var gy0: int = (int(floor(gy_const)) & 127) << 8
	var gy1: int = ((int(floor(gy_const)) + 1) & 127) << 8
	var gfy: float = gy_const - floor(gy_const)
	var crown_pal := { hot = Cc[6], cool = Cc[4], white = C.WHITE }
	var y0: float = -172.0 - ln
	var ux_ln: float = UX * ln
	var uy_ln: float = UY * ln
	var ux_mid: float = ux_ln * 0.45
	var uy_mid: float = uy_ln * 0.45
	for i in n:
		var m: int = int(floor(RNG.rand(sd, i, 72) * m_span)) + m0
		var s: float = td * m + RNG.rand(sd, i, 71)
		var k: int = int(floor(s))
		var u: float = s - k
		var j: int = ((k % m) + m) % m
		var rx_r: float = RNG.rand(sd, i, j, 2)
		if li < 2:
			var gu: float = (-166.0 + rx_r * 332.0) * 0.8 + sweep
			var gx: int = int(floor(gu))
			var gfx: float = gu - gx
			var gx0: int = gx & 255
			var gx1: int = (gx + 1) & 255
			var ga: float = gd[gy0 + gx0]
			var gb: float = gd[gy0 + gx1]
			var gc: float = gd[gy1 + gx0]
			var ge: float = gd[gy1 + gx1]
			var smp: float = ga + (gb - ga) * gfx + (gc - ga + (ga - gb - gc + ge) * gfx) * gfy
			if RNG.rand(sd, i, j, 7) > 0.35 + 1.3 * (smp - 0.32):
				continue
		var end: float = z0 + RNG.rand(sd, i, j, 1) * zspan
		var y: float = y0 + (end - y0) * u
		var x: float = -166.0 + rx_r * 332.0 - (end - y) * SLANT
		var a: float = 1.0 if zoned else minf(1.0, (1.0 - u) * 5.0)
		if ln <= 2.0:
			q.dot(x, y, c2, a)
			q.dot(x - UX, y - UY, c1, a * 0.8)
		else:
			q.line(x - ux_ln, y - uy_ln, x - ux_mid, y - uy_mid, c0, func(v: float, _z: float) -> float: return a * (0.35 + 0.65 * v))
			q.line(x - ux_mid, y - uy_mid, x - UX, y - UY, c1, a)
			q.dot(x, y, c2, a)
		if near:
			q.glow(x, y - 2.0, 4.0, cold, 0.12)
		if not zoned:
			continue
		var dur: float = D / float(m)
		for back in range(1, 4):
			var age: float = u * dur + (back - 1) * dur
			if age > 0.7:
				break
			var jp: int = (((k - back) % m) + m) % m
			var z: float = z0 + RNG.rand(sd, i, jp, 1) * zspan
			var xp: float = -166.0 + RNG.rand(sd, i, jp, 2) * 332.0
			if RNG.rand(sd, i, jp, 5) > (1.0 if near else 0.7):
				continue
			var size: float = sz0 + ((z - z0) / zspan) * szspan
			var pool = pool_at(P, xp, z) if near else null
			if pool != null:
				rings(q, xp, pool, age, Cc)
			else:
				var over := L.crown(q, xp, z, age, size, crown_pal, RNG.rand(sd, i, jp, 4))
				if over and near and age < 0.1:
					q.glow(xp, z - 1.0, 5.0, cold, 0.3 * (1.0 - age / 0.1))

static func rings(q, x: float, pool: Dictionary, age: float, Cc: Array) -> void:
	var X := int(M.jround(x))
	var y = pool.y
	if age < 0.05:
		q.px(X, y, Cc[7])
	for rr in 2:
		var a: float = age - rr * 0.16
		var u := a / 0.5
		if u <= 0.0 or u >= 1.0:
			continue
		var w := int(M.jround(1.0 + 7.0 * sqrt(u)))
		var cc: int = Cc[6] if u < 0.4 and rr == 0 else Cc[5]
		for s in [-1, 1]:
			var dmax := 2 if u < 0.6 else 1
			for d in dmax:
				var px: int = X + s * (w - d)
				if px > pool.x0 and px < pool.x1:
					q.px(px, y, cc)

static func wet_floor(q, t: float, S, Cc: Array, P: Array) -> void:
	var used_nat := false
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = q._get_nat()
		if nat != null:
			var B := L.box(META)
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			var nP := P.size()
			var px0_a := PackedFloat64Array()
			var px1_a := PackedFloat64Array()
			var py_a := PackedFloat64Array()
			px0_a.resize(nP)
			px1_a.resize(nP)
			py_a.resize(nP)
			for pi_i in nP:
				var pd: Dictionary = P[pi_i]
				px0_a[pi_i] = float(pd.x0)
				px1_a[pi_i] = float(pd.x1)
				py_a[pi_i] = float(pd.y)
			var sp: int = nat.weather_rain_wet_floor(q.C, q.L, q._lx0, q._lx1, cc_i, px0_a, px1_a, py_a, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(B.x0), int(B.x1), nP]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK]))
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
		L.pixel_pass(q, META, 0.0, 9.5, func(x: float, y: float, out) -> void:
			if y < 1.0:
				out.c = Cc[4]
				out.l = Cc[5]
				out.k = 0.08
				return
			if y < 2.0:
				out.c = Cc[1]
				return
			out.c = Cc[0]
			out.a = 0.55
			out.b = 1
			for p in P:
				if x >= p.x0 and x < p.x1 and floor(y) == p.y:
					var edge: bool = x < p.x0 + 2.0 or x >= p.x1 - 2.0
					out.c = Cc[3] if edge else Cc[4]
					out.a = 1.0
					out.b = 0
					out.l = Cc[5]
					out.k = 0.06)
	for i in P.size():
		var p: Dictionary = P[i]
		var gx := int(M.jround(p.x0 + 3.0 + (p.x1 - p.x0 - 6.0) * (0.5 + 0.5 * M.sin((PI * 2.0 * t) / D + i * 1.9))))
		q.px(gx, p.y, Cc[6])
		q.glow(gx, p.y, 4.0, Cc[5], 0.2)

static func mist(p, t: float, S, Cc: Array) -> void:
	var Mf := L.field(S + 9, 256, 128, [4, 8, 16, 32])
	var drift: float = (256.0 * t) / D
	var crest := C.mix(Cc[4], Cc[5], 0.5)
	if p.sn == 0.0 and p.cs == 1.0:
		var nat = L.native()
		if nat != null:
			if nat.weather_rain_mist(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _mist_prof, Mf.d, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.lightK * p.fade, drift, Cc[3], Cc[4], crest) != 0:
				p.frame.light_y0 = 0
				p.frame.light_y1 = p.h - 1
				p.frame.has_light = true
			return
		var Cbuf: PackedInt32Array = p.C
		var Lbuf: PackedInt32Array = p.L
		var lx0: PackedInt32Array = p.frame.light_x0
		var lx1: PackedInt32Array = p.frame.light_x1
		var md: PackedFloat64Array = Mf.d
		var PW: int = p.w
		var PH: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var pty: float = p.ty
		var ptx: float = p.tx
		var pfx: float = p.fx
		var fade: float = p.fade
		var lk: float = p.lightK * fade
		var c3: int = Cc[3]
		var c4: int = Cc[4]
		var bayer := L.BAYER
		var sxf0: float = ptx + (-160.0 + 0.5) * pfx
		var fy_init: float = (-21.0 + 0.5) * 4.0 + 30.0
		var iy_init: int = int(floor(fy_init))
		var ffy_init: float = fy_init - iy_init
		var uy0_i: int = (iy_init & 127) << 8
		var uy1_i: int = ((iy_init + 1) & 127) << 8
		var pr_init: float = _mist_prof[1]
		for i in 320:
			var fu: float = (i - 159.5) * 0.45 + drift
			var fx0: int = int(floor(fu))
			var ffx: float = fu - fx0
			var ux0: int = fx0 & 255
			var ux1: int = (fx0 + 1) & 255
			var fa: float = md[uy0_i + ux0]
			var fb: float = md[uy0_i + ux1]
			var fc: float = md[uy1_i + ux0]
			var fe: float = md[uy1_i + ux1]
			var smp: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy_init
			_mist_prev[i] = pr_init * (0.62 + (smp - 0.5) * 2.0)
		var any_lit := false
		for yy in range(-20, 10):
			var y: float = yy + 0.5
			var pr: float = _mist_prof[clampi(yy + 22, 0, 33)]
			var fv: float = y * 4.0 + 30.0
			var fy0: int = int(floor(fv))
			var ffy: float = fv - fy0
			var uy0: int = (fy0 & 127) << 8
			var uy1: int = ((fy0 + 1) & 127) << 8
			var sy: int = int(floor(pty + y))
			var ry: int = sy - poy
			var in_y: bool = ry >= 0 and ry < PH
			var row: int = ry * PW
			var by: int = (yy & 3) << 2
			var sxf: float = sxf0
			var row_lit := false
			for i in 320:
				var sx: int = int(floor(sxf))
				sxf += pfx
				var fu: float = (i - 159.5) * 0.45 + drift
				var fx0: int = int(floor(fu))
				var ffx: float = fu - fx0
				var ux0: int = fx0 & 255
				var ux1: int = (fx0 + 1) & 255
				var fa: float = md[uy0 + ux0]
				var fb: float = md[uy0 + ux1]
				var fc: float = md[uy1 + ux0]
				var fe: float = md[uy1 + ux1]
				var smp: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
				var d: float = pr * (0.62 + (smp - 0.5) * 2.0)
				var above_d: float = _mist_prev[i]
				_mist_prev[i] = d
				if d < 0.28 or not in_y:
					continue
				var rx: int = sx - pox
				if rx < 0 or rx >= PW:
					continue
				var th: float = bayer[by | ((i - 160) & 3)] * 0.06
				var cc: int
				var aa: float
				if d > 0.46 + th and above_d < 0.43:
					cc = crest
					aa = 0.5 * fade
				else:
					cc = c4 if d > 0.58 + th else c3
					aa = clampf((d - 0.28) * 1.6, 0.0, 1.0) * 0.5 * fade
				var j: int = row + rx
				if aa > 0.004:
					var dd: int = Cbuf[j]
					if dd == 0:
						Cbuf[j] = ((int(aa * 255.0) & 255) << 24) | (cc & 0xFFFFFF)
					else:
						var da: float = float((dd >> 24) & 255) / 255.0
						var oa: float = aa + da * (1.0 - aa)
						var kb: float = aa / oa
						var ik: float = 1.0 - kb
						var cb: int = int(float((cc >> 16) & 255) * kb + float((dd >> 16) & 255) * ik) & 255
						var cg: int = int(float((cc >> 8) & 255) * kb + float((dd >> 8) & 255) * ik) & 255
						var cr: int = int(float(cc & 255) * kb + float(dd & 255) * ik) & 255
						Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
				var k2: float = (d - 0.3) * 0.1 * lk
				if k2 > 0.004:
					var dl: int = Lbuf[j]
					var lr: int = int(minf(255.0, float(dl & 255) + float(c4 & 255) * k2))
					var lg: int = int(minf(255.0, float((dl >> 8) & 255) + float((c4 >> 8) & 255) * k2))
					var lb: int = int(minf(255.0, float((dl >> 16) & 255) + float((c4 >> 16) & 255) * k2))
					Lbuf[j] = (255 << 24) | (lb << 16) | (lg << 8) | lr
					row_lit = true
			if row_lit:
				lx0[ry] = 0
				lx1[ry] = PW - 1
				any_lit = true
		if any_lit:
			p.frame.light_y0 = 0
			p.frame.light_y1 = PH - 1
			p.frame.has_light = true
		return
	var dens := func(x: float, y: float) -> float:
		var prof: float = _mist_prof[clampi(int(floor(y)) + 22, 0, 33)]
		return prof * (0.62 + (L.sample(Mf, x * 0.45 + drift, y * 4.0 + 30.0) - 0.5) * 2.0)
	L.pixel_pass(p, META, -20.0, 9.0, func(x: float, y: float, out) -> void:
		var d: float = dens.call(x, y)
		if d < 0.28:
			return
		var th: float = L.bayer(x, y) * 0.06
		out.b = 1
		if d > 0.46 + th and dens.call(x, y - 1.0) < 0.43:
			out.c = crest
			out.a = 0.5
		else:
			out.c = Cc[4] if d > 0.58 + th else Cc[3]
			out.a = M.clamp((d - 0.28) * 1.6) * 0.5
		out.l = Cc[4]
		out.k = (d - 0.3) * 0.1)
