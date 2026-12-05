extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Blizzard",
	desc = "Snow driven almost flat by a gale: streaks at three depths race past, gusts throw translucent sheets of snow across the sky and spindrift streams off the drifts.",
	tags = ["weather", "blizzard", "snow", "wind", "storm", "winter", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 8.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#0d111f", "#182035", "#27324d", "#3e4d6e", "#64779c", "#9cb0d0", "#d8e4f6", "#ffffff"],
		seed = 9,
	},
}

const D := 8.0

const LAYERS := [
	{ n = 240, m = [3, 4], len = [2.0, 4.0], drop = [10.0, 40.0], col = [3, 4, 5] },
	{ n = 130, m = [4, 5], len = [5.0, 8.0], drop = [20.0, 60.0], col = [4, 5, 6] },
	{ n = 34, m = [6, 7], len = [10.0, 16.0], drop = [30.0, 70.0], col = [4, 6, 7], near = true },
]

static var GX := PackedFloat64Array()
static var WV := PackedFloat64Array()

static func _buffers() -> void:
	if GX.size() == 320:
		return
	GX.resize(320)
	WV.resize(320)

static func gust_at(x: float, t: float) -> float:
	return 0.5 + 0.5 * M.sin(M.TAU * ((x + 160.0) / 400.0 - (2.0 * t) / D) + 0.8)

static func bank(x: float) -> float:
	return -2.0 + 1.2 * M.sin(x * 0.05 + 2.0) + 0.8 * M.sin(x * 0.15 + 1.0)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	sheets(p, t, S, Cc, 0)
	streaks(q, t, S, Cc, 0)
	streaks(q, t, S, Cc, 1)
	ground(p, q, t, S, Cc)

static func draw(p, t: float, o: Dictionary) -> void:
	_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	sheets(p, t, S, Cc, 1)
	streaks(q, t, S, Cc, 2)

static func streaks(q, t: float, S, Cc: Array, li: int) -> void:
	var Ly: Dictionary = LAYERS[li]
	var sd: int = S * 17 + li
	var c0: int = Cc[Ly.col[0]]
	var c1: int = Cc[Ly.col[1]]
	var c2: int = Cc[Ly.col[2]]
	var near: bool = Ly.get("near", false)
	var c5: int = Cc[5]
	var cnt: int = Ly.n
	var m0: int = Ly.m[0]
	var dm: float = float(Ly.m[1] - m0 + 1)
	var d0: float = Ly.drop[0]
	var dspan: float = Ly.drop[1] - d0
	var l0: float = Ly.len[0]
	var lspan: float = Ly.len[1] - l0
	var direct: bool = not q._clipped and q.sn == 0.0 and q.cs == 1.0
	if direct:
		var nat = L.native()
		if nat != null:
			var sp: int = nat.weather_blizzard_streaks(q.C, q.L, q._lx0, q._lx1, PackedInt32Array([q.w, q.h, q.ox, q.oy, sd, cnt, m0, int(Ly.m[1]), c0, c1, c2, c5, 1 if near else 0]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D, d0, float(Ly.drop[1]), l0, float(Ly.len[1])]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			return
	var cbuf: PackedInt32Array = q.C
	var pw: int = q.w
	var ph_h: int = q.h
	var pox: int = q.ox
	var poy: int = q.oy
	var ptx: float = q.tx
	var pty: float = q.ty
	var pfx: float = q.fx
	var fd: float = q.fade
	var bayer: PackedFloat64Array = q.BAYER
	var t_shift: float = (2.0 * t) / D
	var white: int = C.WHITE
	var t_over_d: float = t / D
	for i in cnt:
		var m: int = int(floor(RNG.rand(sd, i, 72) * dm)) + m0
		var dur: float = D / float(m)
		var raw: float = t_over_d * float(m) + RNG.rand(sd, i, 71)
		var k: int = int(floor(raw))
		var u: float = raw - float(k)
		var j: int = ((k % m) + m) % m
		var drop: float = d0 + RNG.rand(sd, i, j, 3) * dspan
		var x: float = -190.0 + 380.0 * u
		var y: float = -178.0 + RNG.rand(sd, i, j, 1) * 182.0 + drop * u + 3.0 * sin(u * M.TAU * (1.0 + RNG.rand(sd, i, j, 5)) + RNG.rand(sd, i, j, 6) * 6.0)
		if y > -2.0 + 1.2 * sin(x * 0.05 + 2.0) + 0.8 * sin(x * 0.15 + 1.0) - 1.0:
			continue
		var g: float = 0.5 + 0.5 * sin(M.TAU * ((x + 160.0) / 400.0 - t_shift) + 0.8)
		if not near and RNG.rand(sd, i, j, 7) > 0.45 + 0.75 * g:
			continue
		var Ln: float = (l0 + RNG.rand(sd, i, j, 2) * lspan) * (0.7 + 0.6 * g)
		var dx: float = 380.0 / dur
		var dy: float = drop / dur
		var l: float = sqrt(dx * dx + dy * dy)
		var ux: float = dx / l
		var uy: float = dy / l
		var ax: float = x - ux * Ln
		var ay: float = y - uy * Ln
		var mx: float = x - ux * Ln * 0.45
		var my: float = y - uy * Ln * 0.45
		if direct:
			var sx0 := int(floor(ptx + (floor(ax) + 0.5) * pfx))
			var sy0 := int(floor(pty + floor(ay) + 0.5))
			var sx1 := int(floor(ptx + (floor(mx) + 0.5) * pfx))
			var sy1 := int(floor(pty + floor(my) + 0.5))
			var adx := absi(sx1 - sx0)
			var ady := absi(sy1 - sy0)
			var stx := 1 if sx0 < sx1 else -1
			var sty := 1 if sy0 < sy1 else -1
			var err := adx - ady
			var steps := maxi(1, maxi(adx, ady))
			var inv_s := 1.0 / float(steps)
			var cx_i := sx0
			var cy_i := sy0
			var step_i := 0
			while true:
				var al: float = (0.3 + 0.7 * (float(step_i) * inv_s)) * fd
				if al >= 1.0 or al > bayer[((cy_i & 3) << 2) | (cx_i & 3)]:
					var rx := cx_i - pox
					var ry := cy_i - poy
					if rx >= 0 and ry >= 0 and rx < pw and ry < ph_h:
						cbuf[ry * pw + rx] = c0
				if cx_i == sx1 and cy_i == sy1:
					break
				var e2 := err * 2
				if e2 > -ady:
					err -= ady
					cx_i += stx
				if e2 < adx:
					err += adx
					cy_i += sty
				step_i += 1
		else:
			q.line(ax, ay, mx, my, c0, func(v: float, _z: float) -> float: return 0.3 + 0.7 * v)
		q.line(mx, my, x - ux, y - uy, c1)
		q.px(x, y, white if g > 0.6 and near else c2)
		if near:
			q.glow(x, y, 5.0, c5, 0.12 + 0.12 * g)

static func sheets(p, t: float, S, Cc: Array, near: int) -> void:
	var F := L.field(S * 3 + 7 + near, 256, 128, [4, 8, 16, 32])
	var shift: float = (256.0 * (3.0 if near != 0 else 2.0) * t) / D
	var c: int = Cc[6] if near != 0 else Cc[5]
	var y0 := -110.0 if near != 0 else -170.0
	var haze: int = C.mix(Cc[2], Cc[3], 0.5)
	var sy := 4.5 if near != 0 else 3.2
	var th := 0.58 if near != 0 else 0.54
	var c5: int = Cc[5]
	for i in 320:
		GX[i] = gust_at(i - 160 + 0.5, t)
		WV[i] = 5.0 * M.sin((i - 160) * 0.021 - (M.TAU * t) / D + near * 2)
	if p.sn == 0.0 and p.cs == 1.0:
		var nat = L.native()
		if nat != null:
			if nat.weather_blizzard_sheets(p.C, p.L, p.frame.light_x0, p.frame.light_x1, F.d, WV, GX, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.lightK * p.fade, near != 0, int(y0), sy, th, shift, c, haze, c5) != 0:
				p.frame.light_y0 = 0
				p.frame.light_y1 = p.h - 1
				p.frame.has_light = true
			return
		var Cbuf: PackedInt32Array = p.C
		var Lbuf: PackedInt32Array = p.L
		var lx0: PackedInt32Array = p.frame.light_x0
		var lx1: PackedInt32Array = p.frame.light_x1
		var fd: PackedFloat64Array = F.d
		var PW: int = p.w
		var PH: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var pty: float = p.ty
		var ptx: float = p.tx
		var pfx: float = p.fx
		var pfade: float = p.fade
		var lk: float = p.lightK * pfade
		var c5r: float = float(c5 & 255)
		var c5g: float = float((c5 >> 8) & 255)
		var c5b: float = float((c5 >> 16) & 255)
		var c_rgb: int = c & 0xFFFFFF
		var c_16: float = float((c >> 16) & 255)
		var c_8: float = float((c >> 8) & 255)
		var c_0: float = float(c & 255)
		var h_rgb: int = haze & 0xFFFFFF
		var h_16: float = float((haze >> 16) & 255)
		var h_8: float = float((haze >> 8) & 255)
		var h_0: float = float(haze & 255)
		var gx_b: PackedFloat64Array = GX
		var wv_b: PackedFloat64Array = WV
		var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		var full_x: bool = step_x == 1 and sx0_i == pox and PW >= 320
		var is_near: bool = near != 0
		var y0_i: int = int(y0)
		var rows_total: int = 5 - y0_i
		var nt: int = L.threads()
		var lit_flags := PackedByteArray()
		lit_flags.resize(nt)
		var run_band := func(ti: int, ys: int, ye: int) -> void:
			var local_lit := false
			for yi in range(ys, ye):
				var y: float = yi + 0.5
				var s_sy: int = int(floor(pty + y))
				var ry: int = s_sy - poy
				if ry < 0 or ry >= PH:
					continue
				var row: int = ry * PW
				var fade_y: float = 1.0
				if is_near:
					var sf: float = clampf((y + 110.0) / 70.0, 0.0, 1.0)
					fade_y = sf * sf * (3.0 - 2.0 * sf)
				var rx: int = sx0_i - pox
				var row_lit := false
				var y_mul: float = 2.2 * fade_y
				for i in 320:
					var cur_rx: int = i if full_x else rx
					rx += step_x
					if not full_x and (cur_rx < 0 or cur_rx >= PW):
						continue
					var fu: float = (i - 160) * 0.16 - shift
					var fv: float = (y + wv_b[i]) * sy + 40.0
					var fx0: int = int(floor(fu))
					var fy0: int = int(floor(fv))
					var ffx: float = fu - fx0
					var ffy: float = fv - fy0
					var ux0: int = fx0 & 255
					var ux1: int = (fx0 + 1) & 255
					var uy0: int = (fy0 & 127) << 8
					var uy1: int = ((fy0 + 1) & 127) << 8
					var fa: float = fd[uy0 + ux0]
					var fb: float = fd[uy0 + ux1]
					var fc: float = fd[uy1 + ux0]
					var fe: float = fd[uy1 + ux1]
					var n: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
					if is_near and n <= th:
						continue
					var g: float = gx_b[i]
					var d: float = (n - th) * y_mul * (0.35 + g)
					var use_c: bool
					var aa: float
					if is_near:
						if d <= 0.02:
							continue
						use_c = true
						aa = minf(0.5, d) * pfade
					else:
						use_c = d > 0.08
						aa = (0.3 + 0.12 * g + minf(0.42, maxf(0.0, d))) * pfade
					var j: int = row + cur_rx
					if aa > 0.004:
						var dd: int = Cbuf[j]
						if dd == 0:
							Cbuf[j] = ((int(aa * 255.0) & 255) << 24) | (c_rgb if use_c else h_rgb)
						else:
							var da: float = float((dd >> 24) & 255) / 255.0
							var oa: float = aa + da * (1.0 - aa)
							var kb: float = aa / oa
							var ik: float = 1.0 - kb
							var cb: int = int((c_16 if use_c else h_16) * kb + float((dd >> 16) & 255) * ik) & 255
							var cg: int = int((c_8 if use_c else h_8) * kb + float((dd >> 8) & 255) * ik) & 255
							var cr: int = int((c_0 if use_c else h_0) * kb + float(dd & 255) * ik) & 255
							Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
					if d > 0.05:
						var k2: float = d * 0.08 * lk
						if k2 > 0.004:
							var dl: int = Lbuf[j]
							var lr: int = int(minf(255.0, float(dl & 255) + c5r * k2))
							var lg: int = int(minf(255.0, float((dl >> 8) & 255) + c5g * k2))
							var lb: int = int(minf(255.0, float((dl >> 16) & 255) + c5b * k2))
							Lbuf[j] = (255 << 24) | (lb << 16) | (lg << 8) | lr
							row_lit = true
				if row_lit:
					lx0[ry] = 0
					lx1[ry] = PW - 1
					local_lit = true
			if local_lit:
				lit_flags[ti] = 1
		if nt > 1 and rows_total >= 32:
			var gid := WorkerThreadPool.add_group_task(func(ti: int) -> void:
				var ys: int = y0_i + (ti * rows_total) / nt
				var ye: int = y0_i + ((ti + 1) * rows_total) / nt
				run_band.call(ti, ys, ye), nt, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
		else:
			run_band.call(0, y0_i, 5)
		var any_lit := false
		for ti in nt:
			if lit_flags[ti] != 0:
				any_lit = true
				break
		if any_lit:
			p.frame.light_y0 = 0
			p.frame.light_y1 = PH - 1
			p.frame.has_light = true
		return
	L.row_pass(p, META, y0, 4.0, func(y: float, R) -> void:
		var fade := M.smooth(-110.0, -40.0, y) if near != 0 else 1.0
		for i in 320:
			var g: float = GX[i]
			var n: float = L.sample(F, (i - 160) * 0.16 - shift, (y + WV[i]) * sy + 40.0)
			var d: float = (n - th) * 2.2 * (0.35 + g) * fade
			if near != 0:
				if d <= 0.02:
					continue
				R.c[i] = c
				R.a[i] = minf(0.5, d)
			else:
				R.c[i] = c if d > 0.08 else haze
				R.a[i] = 0.3 + 0.12 * g + minf(0.42, maxf(0.0, d))
			R.b[i] = 1
			if d > 0.05:
				R.l[i] = c5
				R.k[i] = d * 0.08)

static func ground(p, q, t: float, S, Cc: Array) -> void:
	var F := L.field(S * 5 + 1, 256, 128, [4, 8, 16, 32])
	var shift: float = (256.0 * 4.0 * t) / D
	for i in 320:
		GX[i] = gust_at(i - 160 + 0.5, t)
		WV[i] = bank(i - 160 + 0.5)
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	var c6: int = Cc[6]
	var ground_s := PackedFloat64Array()
	ground_s.resize(25)
	for yy in range(-15, 10):
		ground_s[yy + 15] = M.smooth(-14.0, -1.0, yy + 0.5)
	if not p._clipped and not q._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_g = L.native()
		if nat_g != null:
			var sp_g: int = nat_g.weather_blizzard_ground(p.C, p.L, p._lx0, p._lx1, F.d, GX, WV, ground_s, PackedInt32Array([p.w, p.h, p.ox, p.oy, c4, c5, c6, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, shift]))
			if sp_g >= 0:
				var ly0 := sp_g & 0xFFFF
				var ly1 := sp_g >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	if p.sn == 0.0 and p.cs == 1.0:
		var Cbuf: PackedInt32Array = p.C
		var Lbuf: PackedInt32Array = p.L
		var lx0: PackedInt32Array = p.frame.light_x0
		var lx1: PackedInt32Array = p.frame.light_x1
		var PW: int = p.w
		var PH: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var pty: float = p.ty
		var ptx: float = p.tx
		var pfx: float = p.fx
		var pfade: float = p.fade
		var lk: float = p.lightK * pfade
		var sxf0: float = ptx + (-160.0 + 0.5) * pfx
		var c6r: float = float(c6 & 255)
		var c6g: float = float((c6 >> 8) & 255)
		var c6b: float = float((c6 >> 16) & 255)
		var c6rgb: int = c6 & 0xFFFFFF
		var c6_16: float = float((c6 >> 16) & 255)
		var c6_8: float = float((c6 >> 8) & 255)
		var c6_0: float = float(c6 & 255)
		var fd: PackedFloat64Array = F.d
		var any_lit := false
		for yi in range(-16, 10):
			var y: float = yi + 0.5
			var sy: int = int(floor(pty + y))
			var ry: int = sy - poy
			if ry < 0 or ry >= PH:
				continue
			var row: int = ry * PW
			var by_s: int = (sy & 3) << 2
			var gs: float = ground_s[clampi(yi + 15, 0, 24)]
			var fv: float = y * 3.0 + 9.0
			var fy0: int = int(floor(fv))
			var ffy: float = fv - fy0
			var uy0: int = (fy0 & 127) << 8
			var uy1: int = ((fy0 + 1) & 127) << 8
			var sxf: float = sxf0
			var row_lit := false
			var below_14: bool = y < -14.0
			for i in 320:
				var sx: int = int(floor(sxf))
				sxf += pfx
				var rx: int = sx - pox
				if rx < 0 or rx >= PW:
					continue
				var x: float = i - 159.5
				var d: float = y - WV[i]
				var j: int = row + rx
				if d >= 0.0:
					var cc: int = C.WHITE if d < 1.0 else (c6 if d < 2.0 else (c5 if d < 4.0 else c4))
					if pfade >= 1.0 or pfade > L.BAYER[by_s | (sx & 3)]:
						Cbuf[j] = cc
					if d < 1.0:
						var k2: float = 0.1 * lk
						if k2 > 0.004:
							var dl: int = Lbuf[j]
							var lr: int = int(minf(255.0, float(dl & 255) + c6r * k2))
							var lg: int = int(minf(255.0, float((dl >> 8) & 255) + c6g * k2))
							var lb: int = int(minf(255.0, float((dl >> 16) & 255) + c6b * k2))
							Lbuf[j] = (255 << 24) | (lb << 16) | (lg << 8) | lr
							row_lit = true
					continue
				if below_14:
					continue
				var fu: float = x * 0.5 - shift
				var fx0: int = int(floor(fu))
				var ffx: float = fu - fx0
				var ux0: int = fx0 & 255
				var ux1: int = (fx0 + 1) & 255
				var fa: float = fd[uy0 + ux0]
				var fb: float = fd[uy0 + ux1]
				var fc: float = fd[uy1 + ux0]
				var fe: float = fd[uy1 + ux1]
				var n: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
				var s: float = (n - 0.5) * 3.0 * gs * (0.4 + GX[i])
				if s > 0.02:
					var aa: float = minf(0.55, s) * pfade
					if aa > 0.004:
						var dd: int = Cbuf[j]
						if dd == 0:
							Cbuf[j] = ((int(aa * 255.0) & 255) << 24) | c6rgb
						else:
							var da: float = float((dd >> 24) & 255) / 255.0
							var oa: float = aa + da * (1.0 - aa)
							var kb: float = aa / oa
							var ik: float = 1.0 - kb
							var cb: int = int(c6_16 * kb + float((dd >> 16) & 255) * ik) & 255
							var cg: int = int(c6_8 * kb + float((dd >> 8) & 255) * ik) & 255
							var cr: int = int(c6_0 * kb + float(dd & 255) * ik) & 255
							Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
			if row_lit:
				lx0[ry] = 0
				lx1[ry] = PW - 1
				any_lit = true
		if any_lit:
			p.frame.light_y0 = 0
			p.frame.light_y1 = PH - 1
			p.frame.has_light = true
	else:
		L.row_pass(p, META, -16.0, 9.0, func(y: float, R) -> void:
			for i in 320:
				var x: float = i - 160 + 0.5
				var top: float = WV[i]
				var d: float = y - top
				if d >= 0.0:
					R.c[i] = C.WHITE if d < 1.0 else (c6 if d < 2.0 else (c5 if d < 4.0 else c4))
					if d < 1.0:
						R.l[i] = c6
						R.k[i] = 0.1
					continue
				if y < -14.0:
					continue
				var n: float = L.sample(F, x * 0.5 - shift, y * 3.0 + 9.0)
				var s: float = (n - 0.5) * 3.0 * ground_s[clampi(int(floor(y)) + 15, 0, 24)] * (0.4 + GX[i])
				if s > 0.02:
					R.c[i] = c6
					R.a[i] = minf(0.55, s)
					R.b[i] = 1)
	L.trips(t, D, 40, S * 23, 8.0, 10.0, func(u: float, k: int, m: int, i: int) -> void:
		var j := int(M.wrap(k, m))
		var x: float = -175.0 + 350.0 * u
		var y: float = bank(x) - 1.0 - RNG.rand(S, i, j, 1) * 6.0 * absf(M.sin(u * 9.0 + i))
		q.px(x, y, C.WHITE if RNG.rand(S, i, j, 2) < 0.5 else c6)
		q.px(x - 1.0, y, c5))
