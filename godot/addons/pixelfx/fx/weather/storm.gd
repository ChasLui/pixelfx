extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Storm",
	desc = "Driving rain at two depths under a churning cloud deck; a forked bolt strikes in a double flash that lights the sky and the rain, then sheet lightning glows in the clouds.",
	tags = ["weather", "storm", "rain", "lightning", "thunder", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 10.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#09080f", "#121120", "#1b1a30", "#262541", "#363a5c", "#4f5d8c", "#7790c6", "#c2d6ff"],
		bolt = ["#2a1a6e", "#4835c2", "#6a6cff", "#78b8ff", "#c6ebff", "#ffffff"],
		seed = 5,
	},
}

const D := 10.0
const SLANT := 0.42
const T_LEAD := 2.62
const T1 := 3.0
const T2 := 3.3
const T_SHEET := 6.4
const T_FAR := 8.6
const BX0 := 62.0
const BY0 := -136.0
const BX1 := 52.0
const BY1 := 3.0
const F1 := [1.0, 0.62, 0.95, 0.4, 0.7, 0.22]
const F2 := [0.92, 0.5, 0.8, 0.3, 0.12]

const ROWS := [
	{ base = -161.0, wob = 3.0, n = 18, rx = [16.0, 30.0], ry = 0.8, drift = 15.0, life = [4.0, 7.0], tone = [1, 2, 3, 4], tex = 1 },
	{ base = -150.0, wob = 3.0, n = 22, rx = [10.0, 20.0], ry = 0.85, drift = 10.0, life = [3.5, 6.5], tone = [1, 2, 3, 5], tex = 1 },
	{ base = -140.0, wob = 3.0, n = 26, rx = [7.0, 14.0], ry = 0.9, drift = 6.0, life = [3.0, 6.0], tone = [2, 2, 3, 5], tex = 0, haze = true },
]

static func snap(t: float) -> float:
	return M.jround(t * 3e4) / 3e4

static func env(t: float, t0: float, E: Array) -> float:
	var i := int(floor((t - t0) * 30.0 + 1e-3))
	return E[i] if i >= 0 and i < E.size() else 0.0

static func flash_at(t: float) -> float:
	return maxf(env(t, T1, F1), env(t, T2, F2))

static func sheet_at(t: float) -> float:
	var a := t - T_SHEET
	if a < 0.0 or a > 0.9:
		return 0.0
	var p1 := M.exp(-M.pow((a - 0.08) / 0.05, 2.0))
	var p2 := M.exp(-M.pow((a - 0.3) / 0.09, 2.0))
	var tail := M.exp(-(a - 0.3) * 6.0) * 0.5 if a > 0.3 else 0.0
	return minf(1.0, 0.7 * p1 + p2 + tail) * (0.75 if int(floor(a * 30.0)) % 3 == 1 else 1.0)

static func blink(a: float, k: float) -> float:
	if a < 0.0 or a > 0.3:
		return 0.0
	return k * (M.exp(-M.pow((a - 0.06) / 0.04, 2.0)) + 0.65 * M.exp(-M.pow((a - 0.18) / 0.05, 2.0)))

static func far_at(t: float) -> float:
	return blink(t - T_FAR, 0.45)

static func far2_at(t: float) -> float:
	return blink(t - 0.9, 0.3)

static func draw_back(p, t: float, o: Dictionary) -> void:
	t = snap(t)
	var q = L.clip(p, META)
	var B := L.box(META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	var V := C.fit(o.bolt, 6)
	var f := flash_at(t)
	var sh := sheet_at(t)
	var far := far_at(t)
	var lead := 0.25 + 0.2 * M.sin(t * 70.0) if t > T_LEAD and t < T1 else 0.0
	var pre := 0.12 * maxf(0.0, M.sin((t - T_LEAD) * 41.0)) if t > T_LEAD - 0.5 and t < T_LEAD else 0.0
	var srcs := []
	if f + lead + pre > 0.0:
		srcs.append([BX0, BY0 - 6.0, 150.0, f + lead * 0.5 + pre])
	if sh > 0.0:
		srcs.append([-96.0, -146.0, 120.0, sh])
	if far > 0.0:
		srcs.append([128.0, -156.0, 80.0, far])
	var f2 := far2_at(t)
	if f2 > 0.0:
		srcs.append([-40.0, -160.0, 70.0, f2])
	var lit_at := func(x: float, y: float) -> float:
		var acc := 0.0
		for s in srcs:
			var d: float = sqrt((x - s[0]) * (x - s[0]) + (y - s[1]) * 1.5 * ((y - s[1]) * 1.5)) / s[2]
			if d < 1.0:
				acc += s[3] * (1.0 - d) * (1.0 - d)
		return minf(1.0, acc)
	sky(p, t, f, V)
	if sh > 0.05:
		if p.sn == 0.0 and p.cs == 1.0:
			var nat_sh = L.native()
			if nat_sh != null and not p._clipped:
				var sp_sh: int = nat_sh.weather_storm_sky_sheet(p.L, p._lx0, p._lx1, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, int(V[2])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.lightK * p.fade * sh * 0.3, 0.0]))
				if sp_sh >= 0:
					var ly0 := sp_sh & 0xFFFF
					var ly1 := sp_sh >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
			else:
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
				var lk: float = p.lightK * p.fade * sh * 0.3
				if lk > 0.004:
					var v2c: int = V[2]
					var v2r: float = float(v2c & 255)
					var v2g: float = float((v2c >> 8) & 255)
					var v2b: float = float((v2c >> 16) & 255)
					var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
					var step_x: int = 1 if pfx > 0.0 else -1
					var any_l := false
					for yy in range(-170, 1):
						var yv: float = yy + 0.5
						var dy13: float = (yv + 150.0) * 1.3
						var dy2: float = dy13 * dy13
						if dy2 >= 28900.0:
							continue
						var sy: int = int(floor(pty + yv))
						var ry: int = sy - poy
						if ry < 0 or ry >= PH:
							continue
						var row: int = ry * PW
						var hw: float = sqrt(28900.0 - dy2)
						var i_min: int = maxi(0, int(floor(159.5 - 96.0 - hw)))
						var i_max: int = mini(319, int(ceil(159.5 - 96.0 + hw)))
						var row_lit := false
						for i in range(i_min, i_max + 1):
							var rx: int = sx0_i + i * step_x - pox
							if rx < 0 or rx >= PW:
								continue
							var xv: float = i - 159.5 + 96.0
							var d2: float = xv * xv + dy2
							if d2 >= 28900.0:
								continue
							var om: float = 1.0 - sqrt(d2) / 170.0
							var k2: float = lk * om * om
							if k2 <= 0.004:
								continue
							var j: int = row + rx
							var dl: int = Lbuf[j]
							var lr: int = int(minf(255.0, float(dl & 255) + v2r * k2))
							var lg: int = int(minf(255.0, float((dl >> 8) & 255) + v2g * k2))
							var lb: int = int(minf(255.0, float((dl >> 16) & 255) + v2b * k2))
							Lbuf[j] = (255 << 24) | (lb << 16) | (lg << 8) | lr
							row_lit = true
						if row_lit:
							lx0[ry] = 0
							lx1[ry] = PW - 1
							any_l = true
					if any_l:
						p.frame.light_y0 = 0
						p.frame.light_y1 = PH - 1
						p.frame.has_light = true
		else:
			L.pixel_pass(p, META, -170.0, 0.0, func(x: float, y: float, out) -> void:
				var d := sqrt((x + 96.0) * (x + 96.0) + (y + 150.0) * 1.3 * ((y + 150.0) * 1.3)) / 170.0
				if d < 1.0:
					out.l = V[2]
					out.k = sh * 0.3 * (1.0 - d) * (1.0 - d))
	veil(p, t, S, Cc, V, f)
	rain(q, t, S, Cc, V, f, false)
	if t > T_LEAD and t < T2 + 0.7:
		bolt(q, t, S, V)
	deck(q, B, t, S, Cc, V, lit_at, srcs.size() > 0, srcs)
	crawler(q, t, S, V)
	wet_floor(q, B, t, S, Cc, V, f)
	strike(q, t, S, Cc, V)

static func draw(p, t: float, o: Dictionary) -> void:
	t = snap(t)
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	var V := C.fit(o.bolt, 6)
	var f := flash_at(t)
	rain(q, t, S, Cc, V, f, true)

static func sky(p, t: float, f: float, V: Array) -> void:
	var k := f * 0.36
	if k <= 0.01:
		return
	var c: int = C.mix(V[2], V[3], 0.6)
	if p.sn == 0.0 and p.cs == 1.0:
		var nat_sky = L.native()
		if nat_sky != null and not p._clipped:
			var sp_sk: int = nat_sky.weather_storm_sky_sheet(p.L, p._lx0, p._lx1, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, c]), PackedFloat64Array([p.tx, p.ty, p.fx, p.lightK * p.fade * k, (BX0 + BX1) * 0.5]))
			if sp_sk >= 0:
				var ly0 := sp_sk & 0xFFFF
				var ly1 := sp_sk >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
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
		var lk: float = p.lightK * p.fade * k
		if lk <= 0.004:
			return
		var cr: float = float(c & 255)
		var cg: float = float((c >> 8) & 255)
		var cb: float = float((c >> 16) & 255)
		var mid_x: float = (BX0 + BX1) * 0.5
		var kr := PackedInt32Array()
		var kg := PackedInt32Array()
		var kb := PackedInt32Array()
		var rxs := PackedInt32Array()
		kr.resize(320)
		kg.resize(320)
		kb.resize(320)
		rxs.resize(320)
		var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		for i in 320:
			var rx: int = sx0_i + i * step_x - pox
			rxs[i] = rx if (rx >= 0 and rx < PW) else -1
			var d: float = absf((i - 159.5) - mid_x) / 230.0
			var k2: float = lk * (0.2 + 0.8 * pow(maxf(0.0, 1.0 - d), 2.2))
			if k2 > 0.004:
				kr[i] = int(cr * k2)
				kg[i] = int(cg * k2)
				kb[i] = int(cb * k2)
			else:
				kr[i] = -1
		var any_l := false
		for yy in range(-170, 10):
			var ry: int = int(floor(pty + yy + 0.5)) - poy
			if ry < 0 or ry >= PH:
				continue
			var row: int = ry * PW
			var row_lit := false
			for i in 320:
				var rx: int = rxs[i]
				if rx < 0 or kr[i] < 0:
					continue
				var j: int = row + rx
				var dl: int = Lbuf[j]
				if dl == 0:
					Lbuf[j] = (255 << 24) | (mini(255, kb[i]) << 16) | (mini(255, kg[i]) << 8) | mini(255, kr[i])
				else:
					var d2: float = absf((i - 159.5) - mid_x) / 230.0
					var k2: float = lk * (0.2 + 0.8 * pow(maxf(0.0, 1.0 - d2), 2.2))
					Lbuf[j] = (255 << 24) | (int(minf(255.0, float((dl >> 16) & 255) + cb * k2)) << 16) | (int(minf(255.0, float((dl >> 8) & 255) + cg * k2)) << 8) | int(minf(255.0, float(dl & 255) + cr * k2))
				row_lit = true
			if row_lit:
				lx0[ry] = 0
				lx1[ry] = PW - 1
				any_l = true
		if any_l:
			p.frame.light_y0 = 0
			p.frame.light_y1 = PH - 1
			p.frame.has_light = true
		return
	L.pixel_pass(p, META, -170.0, 9.0, func(x: float, y: float, out) -> void:
		var d := absf(x - (BX0 + BX1) / 2.0) / 230.0
		out.l = c
		out.k = k * (0.2 + 0.8 * M.pow(maxf(0.0, 1.0 - d), 2.2)))

static func veil(p, t: float, S, Cc: Array, V: Array, f: float) -> void:
	var F := L.field(S + 11, 256, 128, [4, 8, 16])
	var fd: PackedFloat64Array = F.d
	var fw: int = F.w
	var fh: int = F.h
	var shift: float = (256.0 * 2.0 * t) / D
	var glow: int = C.mix(Cc[3], V[3], 0.5)
	var c1: int = Cc[1]
	if p.sn == 0.0 and p.cs == 1.0:
		var nat = L.native()
		if nat != null:
			nat.weather_storm_veil(p.C, fd, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, shift, SLANT, BX1, f, c1, glow)
			return
		var Cbuf: PackedInt32Array = p.C
		var PW: int = p.w
		var PH: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var pty: float = p.ty
		var ptx: float = p.tx
		var pfx: float = p.fx
		var pfade: float = p.fade
		var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		var full_x: bool = step_x == 1 and sx0_i == pox and PW >= 320
		var flash_on: bool = f > 0.05
		var c1rgb: int = c1 & 0xFFFFFF
		var c1r: int = c1 & 255
		var c1g: int = (c1 >> 8) & 255
		var c1b: int = (c1 >> 16) & 255
		var dgr: int = (glow & 255) - c1r
		var dgg: int = ((glow >> 8) & 255) - c1g
		var dgb: int = ((glow >> 16) & 255) - c1b
		var run_band := func(ys: int, ye: int) -> void:
			for yy in range(ys, ye):
				var y: float = yy + 0.5
				var sy: int = int(floor(pty + y))
				var ry: int = sy - poy
				if ry < 0 or ry >= PH:
					continue
				var row: int = ry * PW
				var fv: float = y * 0.16 + 7.0
				var fy0: int = int(floor(fv))
				var ffy: float = fv - fy0
				var uy0: int = (fy0 & 127) << 8
				var uy1: int = ((fy0 + 1) & 127) << 8
				var y_sl: float = y * SLANT
				var rx: int = sx0_i - pox
				for i in 320:
					var cur_rx: int = i if full_x else rx
					rx += step_x
					if not full_x and (cur_rx < 0 or cur_rx >= PW):
						continue
					var x: float = i - 159.5
					var fu: float = (x - y_sl) * 1.9 - shift
					var fx0: int = int(floor(fu))
					var ffx: float = fu - fx0
					var ux0: int = fx0 & 255
					var ux1: int = (fx0 + 1) & 255
					var fa: float = fd[uy0 + ux0]
					var fb: float = fd[uy0 + ux1]
					var fc: float = fd[uy1 + ux0]
					var fe: float = fd[uy1 + ux1]
					var n: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
					var dens: float = clampf(0.45 + (n - 0.5) * 2.6, 0.0, 1.0)
					var cc: int = c1
					if flash_on:
						var mk: float = minf(1.0, f * dens * 0.7 * maxf(0.25, 1.0 - absf(x - BX1) / 220.0))
						var mr: int = int(c1r + dgr * mk) & 255
						var mg: int = int(c1g + dgg * mk) & 255
						var mb: int = int(c1b + dgb * mk) & 255
						cc = (255 << 24) | (mb << 16) | (mg << 8) | mr
					var aa: float = (0.4 + 0.38 * dens) * pfade
					if aa <= 0.004:
						continue
					var j: int = row + cur_rx
					var dd: int = Cbuf[j]
					if dd == 0:
						Cbuf[j] = ((int(aa * 255.0) & 255) << 24) | (cc & 0xFFFFFF if flash_on else c1rgb)
					else:
						var da: float = float((dd >> 24) & 255) / 255.0
						var oa: float = aa + da * (1.0 - aa)
						var kb: float = aa / oa
						var ik: float = 1.0 - kb
						var cb: int = int(float((cc >> 16) & 255) * kb + float((dd >> 16) & 255) * ik) & 255
						var cg: int = int(float((cc >> 8) & 255) * kb + float((dd >> 8) & 255) * ik) & 255
						var cr: int = int(float(cc & 255) * kb + float(dd & 255) * ik) & 255
						Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
		var nt: int = L.threads()
		if nt > 1:
			var gid := WorkerThreadPool.add_group_task(func(ti: int) -> void:
				var ys: int = -170 + (ti * 171) / nt
				var ye: int = -170 + ((ti + 1) * 171) / nt
				run_band.call(ys, ye), nt, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
		else:
			run_band.call(-170, 1)
		return
	L.pixel_pass(p, META, -170.0, -0.5, func(x: float, y: float, out) -> void:
		var n := L.sample_d(fd, fw, fh, (x - y * SLANT) * 1.9 - shift, y * 0.16 + 7.0)
		var dens := M.clamp(0.45 + (n - 0.5) * 2.6)
		out.c = C.mix(c1, glow, minf(1.0, f * dens * 0.7 * maxf(0.25, 1.0 - absf(x - BX1) / 220.0))) if f > 0.05 else c1
		out.a = 0.4 + 0.38 * dens
		out.b = 1)

static func rain(q, t: float, S, Cc: Array, V: Array, f: float, near: bool) -> void:
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = L.native()
		if nat != null:
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			var v_i := PackedInt32Array()
			v_i.resize(V.size())
			for vi in V.size():
				v_i[vi] = int(V[vi])
			nat.weather_storm_rain(q.C, cc_i, v_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(S), 1 if near else 0]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, t, D, SLANT, BX1, f]))
			return
	var inv_sl: float = 1.0 / sqrt(SLANT * SLANT + 1.0)
	var ux: float = SLANT * inv_sl
	var uy: float = inv_sl
	var f_on: bool = f > 0.15
	if not near:
		var body0: int = Cc[4]
		var body2: int = Cc[5]
		var head0: int = Cc[5]
		var head1: int = Cc[6]
		var seed_t: int = S * 7 + 1
		var t_over_d: float = t / D
		for i in 300:
			var m: int = int(floor(RNG.rand(seed_t, i, 72) * 7.0)) + 22
			var raw: float = t_over_d * float(m) + RNG.rand(seed_t, i, 71)
			var k: int = int(floor(raw))
			var u: float = raw - float(k)
			var j: int = ((k % m) + m) % m
			var stop: float = -14.0 - RNG.rand(S, i, j, 1) * 90.0
			var y: float = -176.0 + (stop + 176.0) * u
			var x: float = -170.0 + RNG.rand(S, i, j, 2) * 360.0 - (stop - y) * SLANT
			var l: float = 3.0 + RNG.rand(S, i, j, 3) * 2.0
			var li := 0
			if f_on:
				var lv: float = f * (0.3 + 0.7 * maxf(0.0, 1.0 - absf(x - BX1) / 170.0))
				li = 2 if lv > 0.45 else (1 if lv > 0.15 else 0)
			var uxl: float = ux * l
			var uyl: float = uy * l
			q.line(x - uxl, y - uyl, x - uxl * 0.4, y - uyl * 0.4, body2 if li == 2 else body0)
			q.line(x - uxl * 0.4, y - uyl * 0.4, x, y, head0 if li == 0 else head1)
		return
	var body2 := [Cc[6], Cc[6], V[4]]
	var head2 := [Cc[7], C.WHITE, C.WHITE]
	var tail2 := [Cc[4], Cc[5], V[3]]
	var lit_at := func(x: float) -> int:
		var lv := f * (0.3 + 0.7 * maxf(0.0, 1.0 - absf(x - BX1) / 170.0))
		return 2 if lv > 0.45 else (1 if lv > 0.15 else 0)
	L.trips(t, D, 84, S * 7 + 2, 30.0, 38.0, func(u: float, k: int, m: int, i: int) -> void:
		var j := int(M.wrap(k, m))
		var z: float = 1.0 + RNG.rand(S, i, j, 1) * 4.0
		var y: float = -180.0 + (z + 180.0) * u
		var x: float = -175.0 + RNG.rand(S, i, j, 2) * 370.0 - (z - y) * SLANT
		var len: float = 9.0 + RNG.rand(S, i, j, 3) * 5.0
		var li: int = lit_at.call(x) if f_on else 0
		q.line(x - ux * len, y - uy * len, x - ux * len * 0.55, y - uy * len * 0.55, tail2[li])
		q.line(x - ux * len * 0.55, y - uy * len * 0.55, x - ux, y - uy, body2[li])
		q.px(x, y, head2[li])
		var dur: float = D / m
		var age: float = u * dur
		if age < 0.4:
			var jp := int(M.wrap(k - 1, m))
			var zp: float = 1.0 + RNG.rand(S, i, jp, 1) * 4.0
			var xp: float = -175.0 + RNG.rand(S, i, jp, 2) * 370.0
			var li2: int = lit_at.call(xp) if f_on else 0
			L.splash(q, xp, zp, age, 0.25 + (zp - 1.0) / 5.3, { hot = C.WHITE if li2 != 0 else Cc[7], cool = [Cc[5], Cc[6], V[4]][li2] }, RNG.rand(S, i, jp, 4)))

static func channel(S) -> Array:
	var R := RNG.Rng.new(S * 31 + 1)
	var P := L.tree(R, BX0, BY0, BX1, BY1, 0.26, 0.18)
	var pts: Array = P[0].pts
	var side: int = R.sign_r()
	var us := [0.2, 0.38, 0.55]
	for ii in 3:
		var u: float = us[ii]
		var k := int(floor(u * (pts.size() - 1)))
		var ax: float = pts[k][0]
		var ay: float = pts[k][1]
		var bx: float = pts[mini(pts.size() - 1, k + 3)][0]
		var by: float = pts[mini(pts.size() - 1, k + 3)][1]
		var a: float = M.atan2(by - ay, bx - ax) + (-side if ii % 2 else side) * R.range(0.6, 1.0)
		var l: float = R.range(36.0, 56.0) * (1.0 - u * 0.45)
		for e in L.tree(R, ax, ay, ax + M.cos(a) * l, ay + M.sin(a) * l, 0.3, 0.5, 0.6, 1):
			P.append(e)
	return P

static func bolt(q, t: float, S, V: Array) -> void:
	var P1 := channel(S)
	if t < T1:
		var reach: float = BY0 + (BY1 - BY0) * M.pow(floor(((t - T_LEAD) / (T1 - T_LEAD)) * 9.0) / 9.0, 1.25)
		for p in P1:
			var pts: Array = p.pts
			for i in range(pts.size() - 1):
				var ax: float = pts[i][0]
				var ay: float = pts[i][1]
				var bx: float = pts[i + 1][0]
				var by: float = pts[i + 1][1]
				if by > reach:
					break
				q.line(ax, ay, bx, by, V[2] if p.w >= 1 else V[1])
				if i % 4 == 0:
					q.glow(ax, ay, 6.0, V[3], 0.22 * p.w)
		return
	var P2 := [P1[0]]
	var alt := L.tree(RNG.Rng.new(S * 31 + 2), BX0, BY0, BX1, BY1, 0.3, 0.3)
	for i in range(1, mini(3, alt.size())):
		P2.append(alt[i])
	var s := 2 if t >= T2 else 1
	var a: float = t - (T2 if s == 2 else T1)
	var k: float = env(t, T2 if s == 2 else T1, F2 if s == 2 else F1)
	var paths: Array = P2 if s == 2 else P1
	if k > 0.0:
		stroke(q, paths, k, V)
	elif a < 0.5:
		var g := 1.0 - a / 0.5
		for p in paths:
			if p.w >= 1:
				for pt in p.pts:
					q.dot(pt[0], pt[1], V[1], g * 0.9)

static func crawler(q, t: float, S, V: Array) -> void:
	var a := t - T_SHEET - 0.22
	if a < 0.0 or a > 0.17:
		return
	var P := L.tree(RNG.Rng.new(S * 7 + 3), -150.0, -138.0, -26.0, -134.0, 0.2, 0.7)
	var reach: float = -150.0 + 130.0 * minf(1.0, (floor(a * 30.0) + 1.0) / 3.0)
	var k := 1.0 if a < 0.1 else 0.5
	for p in P:
		var pts: Array = p.pts
		for i in range(pts.size() - 1):
			var ax: float = pts[i][0]
			var ay: float = pts[i][1]
			var bx: float = pts[i + 1][0]
			var by: float = pts[i + 1][1]
			if ax > reach:
				break
			q.line(ax, ay, bx, by, V[4] if p.w >= 1 and k > 0.6 else V[3])
			if p.w >= 1:
				q.dot(ax, ay + 1.0, V[2], k)
			if i % 3 == 0:
				q.glow(ax, ay, 10.0, V[3], 0.35 * k * p.w)

static func stroke(q, paths: Array, k: float, V: Array) -> void:
	for ps in 3:
		for p in paths:
			var trunk: bool = p.w >= 1
			if not trunk and (k < 0.4 or (ps == 0 and p.w < 0.5)):
				continue
			var pts: Array = p.pts
			for i in range(pts.size() - 1):
				var ax: float = pts[i][0]
				var ay: float = pts[i][1]
				var bx: float = pts[i + 1][0]
				var by: float = pts[i + 1][1]
				var l := maxf(1.0, sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)))
				var d := 0.0
				while d <= l:
					var x: float = ax + ((bx - ax) * d) / l
					var y: float = ay + ((by - ay) * d) / l
					if ps == 0:
						q.circle(x, y, (2.3 if k > 0.6 else 1.7) if trunk else 1.2, V[2] if k > 0.6 else V[1])
					elif ps == 1:
						q.circle(x, y, (1.4 if k > 0.6 else 0.9) if trunk else 0.6, V[4] if trunk else V[3])
					elif trunk:
						q.px(x, y, C.WHITE if k > 0.3 else V[4])
						if k > 0.85:
							q.px(x + 1.0, y, C.WHITE)
					elif p.w > 0.4 and k > 0.6:
						q.px(x, y, V[4])
					d += 0.5
				if ps == 0 and i % 3 == 0:
					q.glow(ax, ay, 18.0 if trunk else 8.0, V[3], (0.5 if trunk else 0.3) * k * p.w)

static func strike(q, t: float, S, Cc: Array, V: Array) -> void:
	var a := t - T1
	if a < 0.0 or a > 1.8:
		return
	var k := flash_at(t)
	if k > 0.0:
		var fr := int(floor(t * 30.0 + 1e-3))
		var Rc := RNG.Rng.new(S * 977 + fr)
		for i in 4:
			var side := 1 if i % 2 else -1
			var l: float = Rc.range(10.0, 30.0) * (0.6 + 0.4 * k)
			for p in L.tree(Rc, BX1 + side, BY1 - 1.0, BX1 + side * l, BY1 + Rc.range(-2.0, 3.0), 0.35, 0.5, 0.6, 1):
				q.polyline(p.pts, V[4] if k > 0.6 and p.w > 0.5 else V[3])
				var mid: Array = p.pts[p.pts.size() >> 1]
				q.glow(mid[0], mid[1], 8.0, V[3], 0.3 * k)
		q.circle(BX1, BY1 - 1.0, 2.0 + 3.0 * k, V[4])
		q.circle(BX1, BY1 - 1.0, 1.0 + 2.0 * k, C.WHITE)
		q.glow(BX1, BY1 - 12.0, 95.0, V[2], 0.55 * k)
		q.glow(BX1, BY1 - 4.0, 40.0, V[3], 0.5 * k)
		q.glow(BX1, BY1 - 2.0, 14.0, C.WHITE, 0.6 * k)
	var ps = SIM.Particles.new({
		rng = RNG.Rng.new(S * 13 + 5),
		ground = func(_x: float) -> float: return 4.0,
		sparks = [C.WHITE, V[4], V[3], V[2]],
		haze = V[2],
	})
	var R = ps.R
	var steam: int = C.mix(Cc[4], V[3], 0.3)
	var burst := func(n: int, pw: float) -> void:
		for i in n:
			var an: float = -PI / 2.0 + R.range(-1.35, 1.35)
			var sp: float = R.range(110.0, 420.0) * pw
			ps.spawn(SIM.P.SPARK, BX1, BY1 - 1.0, M.cos(an) * sp, M.sin(an) * sp, R.range(0.18, 0.6))
		var i2 := 0.0
		while i2 < 6.0 * pw:
			var sd: int = R.sign_r()
			ps.spawn(SIM.P.VAPOUR, BX1 + sd * R.range(2.0, 8.0), BY1 - R.range(1.0, 3.0), sd * R.range(30.0, 90.0), -R.range(4.0, 16.0), R.range(0.6, 1.2), steam, R.range(2.5, 4.5), R.range(0.0, 0.08))
			i2 += 1.0
	burst.call(48, 1.0)
	var tt := 0.0
	var second := false
	var dt := 1.0 / 120.0
	while tt + dt <= a:
		if not second and tt >= T2 - T1:
			second = true
			burst.call(16, 0.7)
		ps.update(dt)
		tt += dt
	ps.draw(q)
	if a < 1.6:
		q.glow(BX1, BY1, 16.0, V[2], 0.4 * M.pow(1.0 - a / 1.6, 2.0))

static func wet_floor(q, B: Dictionary, t: float, S, Cc: Array, V: Array, f: float) -> void:
	var F := L.field(S + 3, 256, 128, [4, 8, 16, 32])
	var Mf := L.field(S + 4, 256, 128, [4, 8, 16])
	var fd: PackedFloat64Array = F.d
	var fw: int = F.w
	var fh: int = F.h
	var md: PackedFloat64Array = Mf.d
	var mw: int = Mf.w
	var mh: int = Mf.h
	var wind: float = (256.0 * 3.0 * t) / D
	var done_nat := false
	if q.sn == 0.0 and q.cs == 1.0 and not q._clipped:
		var nat = L.native()
		if nat != null:
			var ccp := PackedInt32Array()
			ccp.resize(Cc.size())
			for ci in Cc.size():
				ccp[ci] = int(Cc[ci])
			var vp := PackedInt32Array()
			vp.resize(V.size())
			for vi in V.size():
				vp[vi] = int(V[vi])
			var lit_wf: int = nat.weather_storm_wet_floor(q.C, q.L, q.frame.light_x0, q.frame.light_x1, fd, md, ccp, vp, q.w, q.h, q.ox, q.oy, q.tx, q.ty, q.fx, q.fade, q.lightK * q.fade, wind, f, BX1)
			if lit_wf != 0:
				q.frame.light_y0 = 0
				q.frame.light_y1 = q.h - 1
				q.frame.has_light = true
			done_nat = true
	if not done_nat:
		L.pixel_pass(q, META, -14.0, -0.5, func(x: float, y: float, out) -> void:
			var m := L.sample_d(md, mw, mh, x * 1.1 - wind, y * 4.0 + 9.0) - 0.4
			if m <= 0.0:
				return
			out.c = C.mix(Cc[4], V[3], f) if f > 0.1 else Cc[4]
			out.a = minf(0.3, m * 0.9) * (1.0 + y / 14.0)
			out.b = 1)
		L.pixel_pass(q, META, 0.0, 9.0, func(x: float, y: float, out) -> void:
			var wet: bool = L.sample_d(fd, fw, fh, x * 1.3 + 31.0, y * 9.0) > 0.6 - y * 0.006
			var lip: bool = wet and not (L.sample_d(fd, fw, fh, x * 1.3 + 31.0, (y - 1.0) * 9.0) > 0.6 - (y - 1.0) * 0.006)
			out.b = 1
			out.c = Cc[1]
			out.a = 0.5
			if y < 1.0:
				out.c = Cc[4] if L.sample_d(fd, fw, fh, x * 2.0, 50.0) > 0.5 else Cc[3]
				out.a = 1.0
				out.b = 0
			elif wet:
				var d := absf(x - BX1) / 150.0
				if f > 0.06:
					out.c = V[4] if (d < 0.25 and f > 0.5) or lip else V[3]
					out.a = M.clamp(f * (1.35 - d) * (1.4 if lip else 1.0))
					out.b = 0
				else:
					out.c = Cc[5] if lip else Cc[3]
					out.a = 1.0 if lip else 0.7
				out.l = V[3]
				out.k = f * 0.25 * maxf(0.0, 1.0 - d))
	if f > 0.2:
		for y in range(1, 10):
			if RNG.rand(y, int(floor(t * 30.0)), 3) < 0.8:
				q.dot(BX1 + M.sin(y * 1.7 + t * 40.0) * 1.2, y, C.WHITE if y < 4 else V[4], f * (1.1 - y / 12.0))

static func rolls(S, t: float) -> Array:
	var out := []
	for j in ROWS.size():
		var Rw: Dictionary = ROWS[j]
		var arr := []
		for i in Rw.n:
			var lf: float = Rw.life[0] + RNG.rand(S, j, i, 1) * (Rw.life[1] - Rw.life[0])
			var age: float = M.wrap(t - RNG.rand(S, j, i, 2) * D, D)
			if age >= lf:
				continue
			var u := age / lf
			var g := M.pow(M.sin(PI * u), 0.6)
			var rx: float = Rw.rx[0] + RNG.rand(S, j, i, 3) * (Rw.rx[1] - Rw.rx[0])
			var ry: float = rx * Rw.ry
			var x: float = -200.0 + RNG.rand(S, j, i, 4) * 400.0 + Rw.drift * (age - lf / 2.0)
			arr.append({ x = x, h = ry * g * (0.6 + 0.4 * RNG.rand(S, j, i, 5)), rx = rx * (0.8 + 0.2 * g) })
		out.append(arr)
	return out

static func deck(q, B: Dictionary, t: float, S, Cc: Array, V: Array, lit_at: Callable, lit: bool, srcs: Array = []) -> void:
	var Rl := rolls(S, t)
	var F := L.field(S * 3 + 1, 256, 128, [4, 8, 16, 32])
	var fd: PackedFloat64Array = F.d
	var fw: int = F.w
	var fh: int = F.h
	var drift: float = (256.0 * t) / D
	var n := ROWS.size()
	var mo := M.pow(M.cos((PI * t) / D), 2.0)
	var ramp := [Cc[0], Cc[1], Cc[2], Cc[3], Cc[4], Cc[5], Cc[6], V[4], C.WHITE]
	var direct: bool = q.sn == 0.0 and q.cs == 1.0 and q.fade >= 1.0
	if direct and not q._clipped:
		var nat = L.native()
		if nat != null:
			var rp := PackedInt32Array([int(ramp[0]), int(ramp[1]), int(ramp[2]), int(ramp[3]), int(ramp[4]), int(ramp[5]), int(ramp[6]), int(ramp[7]), int(ramp[8])])
			var tot_r: int = Rl[0].size() + Rl[1].size() + Rl[2].size()
			var rxa := PackedFloat64Array()
			var rha := PackedFloat64Array()
			var rrxa := PackedFloat64Array()
			rxa.resize(maxi(1, tot_r))
			rha.resize(maxi(1, tot_r))
			rrxa.resize(maxi(1, tot_r))
			var roff := PackedInt32Array([0, 0, 0, 0])
			var ri := 0
			for j in 3:
				roff[j] = ri
				for b in Rl[j]:
					rxa[ri] = float(b.x)
					rha[ri] = float(b.h)
					rrxa[ri] = float(b.rx)
					ri += 1
			roff[3] = ri
			var ns := srcs.size() if lit else 0
			var sa := PackedFloat64Array()
			sa.resize(maxi(4, ns * 4))
			for si in ns:
				sa[si * 4 + 0] = float(srcs[si][0])
				sa[si * 4 + 1] = float(srcs[si][1])
				sa[si * 4 + 2] = float(srcs[si][2])
				sa[si * 4 + 3] = float(srcs[si][3])
			var pi := PackedInt32Array([q.w, q.h, q.ox, q.oy, int(B.x0), int(B.x1), int(B.y0), int(V[3])])
			var pf := PackedFloat64Array([q.tx, q.ty, q.fx, q.lightK * q.fade, drift, mo])
			var lit_dk: int = nat.weather_storm_deck(q.C, q.L, q.frame.light_x0, q.frame.light_x1, fd, rp, rxa, rha, rrxa, roff, sa, ns, pi, pf)
			if lit_dk != 0:
				q.frame.light_y0 = 0
				q.frame.light_y1 = q.h - 1
				q.frame.has_light = true
			return
	var top := [0.0, 0.0, 0.0]
	var bot := [0.0, 0.0, 0.0]
	var bulge := [0.0, 0.0, 0.0]
	var Cbuf: PackedInt32Array = q.C
	var Lbuf: PackedInt32Array = q.L
	var lx0: PackedInt32Array = q.frame.light_x0
	var lx1: PackedInt32Array = q.frame.light_x1
	var PW: int = q.w
	var PH: int = q.h
	var pox: int = q.ox
	var poy: int = q.oy
	var ptx: float = q.tx
	var pty: float = q.ty
	var pfx: float = q.fx
	var lk_s: float = q.lightK * q.fade
	var v3: int = V[3]
	var v3r: float = float(v3 & 255)
	var v3g: float = float((v3 >> 8) & 255)
	var v3b: float = float((v3 >> 16) & 255)
	var bayer := L.BAYER
	var any_lit := false
	for x in range(int(B.x0), int(B.x1)):
		var cx: float = x + 0.5
		var low := -170.0
		for j in n:
			var Rw: Dictionary = ROWS[j]
			var und: float = (L.sample_d(fd, fw, fh, cx * 0.55 + j * 91.0, 3.0) * mo + L.sample_d(fd, fw, fh, cx * 0.55 + j * 91.0, 60.0) * (1.0 - mo) - 0.5) * 2.0
			var cc: float = Rw.base + (9.0 * M.exp(-M.pow((cx - 40.0) / 95.0, 2.0)) - 3.0) * (0.4 + j * 0.3) + 7.0 * und + Rw.wob * 2.0 * (L.sample_d(fd, fw, fh, cx * 1.8 + j * 61.0 - drift * (0.5 - j * 0.1), 20.0 + j * 17.0) - 0.5)
			var bump := 0.0
			for b in Rl[j]:
				var dx: float = (cx - b.x) / b.rx
				if dx * dx < 1.0:
					bump = maxf(bump, b.h * sqrt(1.0 - dx * dx))
			var y1: float = cc + bump
			top[j] = -999.0
			bot[j] = y1
			bulge[j] = bump
			low = maxf(low, y1)
		var prev := -1
		var prev_bot := -999.0
		var y := int(B.y0)
		var sx: int = int(floor(ptx + cx * pfx)) if direct else 0
		var rx: int = sx - pox
		var ok_x: bool = direct and rx >= 0 and rx < PW
		var bx_m: int = x & 3
		while y < low:
			var cy: float = y + 0.5
			var j := 0
			while j < n and not (cy >= top[j] and cy < bot[j]):
				j += 1
			if j >= n:
				prev = -1
				y += 1
				continue
			if j != prev:
				if prev >= 0 and prev < j:
					prev_bot = cy
				prev = j
			var Rw2: Dictionary = ROWS[j]
			var d: float = bot[j] - cy
			var tone: Array = Rw2.tone
			var th: float = bayer[((y & 3) << 2) | bx_m]
			var ci: int
			if d < 1.0:
				ci = tone[3] if bulge[j] > 3.0 else tone[3] - 1
			elif cy - prev_bot < 1.5 and j > 0:
				ci = maxi(0, tone[0] - 1)
			elif d < 2.0 + bulge[j] * 0.25 + th * 2.0:
				ci = tone[2]
			elif d < 6.0 + bulge[j] * 0.4 + th * 3.0:
				ci = tone[1]
			else:
				var fu: float = cx * 0.9 + j * 77.0 - drift * (0.6 - j * 0.12)
				var fv: float = cy * 1.7 + j * 31.0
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
				var nn: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
				ci = tone[0] + (1 if Rw2.tex != 0 and nn > 0.6 else 0)
			var lk := 0.0
			if lit:
				var lv: float = lit_at.call(cx, cy)
				if lv > 0.02:
					ci = mini(8, ci + int(floor(lv * (4.4 if d < 1.0 else (3.8 if d < 4.0 else 3.1)) + 0.5)))
					lk = lv
			if ok_x:
				var ry: int = int(floor(pty + cy)) - poy
				if ry >= 0 and ry < PH:
					var idx: int = ry * PW + rx
					var col: int = ramp[maxi(0, ci)]
					if j == 2 and lk == 0.0 and d >= 1.0:
						var dd: int = Cbuf[idx]
						if dd == 0:
							Cbuf[idx] = (191 << 24) | (col & 0xFFFFFF)
						else:
							var da: float = float((dd >> 24) & 255) / 255.0
							var oa: float = 0.75 + da * 0.25
							var kb: float = 0.75 / oa
							var ik: float = 1.0 - kb
							var cb: int = int(float((col >> 16) & 255) * kb + float((dd >> 16) & 255) * ik) & 255
							var cg: int = int(float((col >> 8) & 255) * kb + float((dd >> 8) & 255) * ik) & 255
							var cr: int = int(float(col & 255) * kb + float(dd & 255) * ik) & 255
							Cbuf[idx] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
					else:
						Cbuf[idx] = col
					if lk > 0.03:
						var k2: float = lk * (0.4 if d < 3.0 else 0.22) * lk_s
						if k2 > 0.004:
							var dl: int = Lbuf[idx]
							var lr: int = int(minf(255.0, float(dl & 255) + v3r * k2))
							var lg: int = int(minf(255.0, float((dl >> 8) & 255) + v3g * k2))
							var lb: int = int(minf(255.0, float((dl >> 16) & 255) + v3b * k2))
							Lbuf[idx] = (255 << 24) | (lb << 16) | (lg << 8) | lr
							lx0[ry] = 0
							lx1[ry] = PW - 1
							any_lit = true
			elif not direct:
				if Rw2.get("haze", false) and lk == 0.0 and d >= 1.0:
					q.blend(x, y, ramp[ci], 0.75)
				else:
					q.px(x, y, ramp[maxi(0, ci)])
				if lk > 0.03:
					q.light(x, y, v3, lk * (0.4 if d < 3.0 else 0.22))
			y += 1
	if any_lit:
		q.frame.light_y0 = 0
		q.frame.light_y1 = PH - 1
		q.frame.has_light = true
