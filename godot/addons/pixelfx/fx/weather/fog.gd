extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Fog",
	desc = "Slow banks of moonlit fog at three depths drift past each other, crests catching the light, while thin streaks of mist slide by in front.",
	tags = ["weather", "fog", "mist", "haze", "night", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 12.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#14121e", "#24213a", "#363250", "#4f4a6c", "#6d688b", "#918cab", "#bdb8d4", "#ece8f6"],
		seed = 5,
	},
}

const D := 12.0
const W := 320
const T := [0.3, 0.5, 0.7]
const BW := 0.06

const BANKS := [
	{ top = -84.0, base = -40.0, bot = -20.0, sx = 1.6, sy = 2.2, lap = 1.0, alpha = 0.24, tone = [2, 3, 4], crest = 5, warp = 16.0, crestFrom = 3 },
	{ top = -62.0, base = -24.0, bot = -2.0, sx = 1.0667, sy = 2.5, lap = 1.0, alpha = 0.3, tone = [2, 3, 4], crest = 5, warp = 22.0, crestFrom = 2 },
	{ top = -42.0, base = -8.0, bot = 10.0, sx = 0.8, sy = 2.8, lap = 1.0, alpha = 0.36, tone = [2, 3, 5], crest = 6, warp = 28.0, crestFrom = 1 },
]

static var BR := PackedFloat64Array()
static var P1 := []
static var P2 := []
static var WARP := PackedFloat64Array()

static func _buffers() -> void:
	if WARP.size() == W:
		return
	BR.resize(W)
	WARP.resize(W)
	for k in BANKS.size():
		var a := PackedFloat64Array()
		a.resize(W)
		var b := PackedFloat64Array()
		b.resize(W)
		P1.append(a)
		P2.append(b)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_buffers()
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	bank(p, t, S, Cc, 0)
	bank(p, t, S, Cc, 1)

static func draw(p, t: float, o: Dictionary) -> void:
	_buffers()
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	bank(p, t, S, Cc, 2)
	streaks(p, t, S, Cc, 1)

static func bank(p, t: float, S, Cc: Array, n: int) -> void:
	var B: Dictionary = BANKS[n]
	var F := L.field(S * 7 + n, 256, 128, [4, 8, 16, 32])
	var G := L.field(S * 7 + 11, 256, 128, [4, 8, 16])
	var drift: float = (256.0 * B.lap * t) / D
	var boil: float = (128.0 * t) / D
	var prev1: PackedFloat64Array = P1[n]
	var prev2: PackedFloat64Array = P2[n]
	var tones := []
	for i in B.tone:
		tones.append(Cc[i])
	var crest := C.mix(Cc[B.crest], C.WHITE, 0.12 + 0.08 * n)
	prev1.fill(0.0)
	prev2.fill(0.0)
	for i in W:
		BR[i] = 2.0 * M.sin((M.TAU * t) / D + (i - 160) * 0.006 + n * 1.7)
	var t0: float = T[0]
	var t1: float = T[1]
	var t2: float = T[2]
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
		var pfx: float = p.fx
		var ptx: float = p.tx
		var fade: float = p.fade
		var lk: float = p.lightK * fade
		var fd: PackedFloat64Array = F.d
		var gd: PackedFloat64Array = G.d
		var b_top: float = B.top
		var b_base: float = B.base
		var b_bot: float = B.bot
		var b_sx: float = B.sx
		var b_sy: float = B.sy
		var b_alpha: float = B.alpha
		var b_warp: float = B.warp
		var b_cf: int = B.crestFrom
		var c5: int = Cc[5]
		var c6: int = Cc[6]
		var c5r: float = float(c5 & 255)
		var c5g: float = float((c5 >> 8) & 255)
		var c5b: float = float((c5 >> 16) & 255)
		var c6r: float = float(c6 & 255)
		var c6g: float = float((c6 >> 8) & 255)
		var c6b: float = float((c6 >> 16) & 255)
		var tn0: int = tones[0]
		var tn1: int = tones[1]
		var tn2: int = tones[2]
		var lk_b2: float = (0.03 + 0.02 * n) * lk
		var lk_cr: float = 0.07 * lk
		var a_cr: float = b_alpha * 0.95 * fade
		var a_b0: float = b_alpha * 0.55 * fade
		var a_b1: float = b_alpha * 0.80 * fade
		var a_b2: float = b_alpha * 1.05 * fade
		var e_cr: int = ((int(a_cr * 255.0) & 255) << 24) | (crest & 0xFFFFFF)
		var e_b0: int = ((int(a_b0 * 255.0) & 255) << 24) | (tn0 & 0xFFFFFF)
		var e_b1: int = ((int(a_b1 * 255.0) & 255) << 24) | (tn1 & 0xFFFFFF)
		var e_b2: int = ((int(a_b2 * 255.0) & 255) << 24) | (tn2 & 0xFFFFFF)
		var ya: int = int(maxf(-170.0, floor(b_top - 2.0)))
		var yb: int = int(minf(9.0, ceil(b_bot)))
		var bot_e0: float = b_bot - (14.0 if b_bot < 10.0 else 4.0)
		var bot_e1: float = b_bot + 1.0
		var nat = L.native()
		if nat != null:
			var pf_a := PackedFloat64Array([b_top, b_base, b_bot, b_sx, b_sy, b_alpha, b_warp, drift, boil, float(n * 70), lk_b2, lk_cr, bot_e0, bot_e1])
			var ci_a := PackedInt32Array([tn0, tn1, tn2, crest, c5, c6, b_cf, ya, yb])
			if nat.weather_fog_bank(Cbuf, Lbuf, lx0, lx1, fd, gd, BR, pf_a, ci_a, PW, PH, pox, poy, ptx, pty, pfx, fade, lk) != 0:
				p.frame.light_y0 = 0
				p.frame.light_y1 = PH - 1
				p.frame.has_light = true
			return
		var inv_top: float = 1.0 / (b_base - b_top)
		var inv_bot: float = 1.0 / (bot_e1 - bot_e0)
		var bayer: PackedFloat64Array = L.BAYER
		var br_b: PackedFloat64Array = BR
		var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		var full_x: bool = step_x == 1 and sx0_i == pox and PW >= W
		var gu_off: float = float(n * 70)
		var rows_total: int = yb - ya + 1
		var nt: int = L.threads()
		var lit_flags := PackedByteArray()
		lit_flags.resize(nt)
		var run_band := func(ti: int, ys: int, ye: int, p1b: PackedFloat64Array, p2b: PackedFloat64Array, warp_b: PackedFloat64Array) -> void:
			var y_warm: int = maxi(ya, ys - 2)
			var local_lit := false
			for yi in range(y_warm, ye):
				var y: float = yi + 0.5
				var s1: float = clampf((y - b_top) * inv_top, 0.0, 1.0)
				var s2: float = clampf((y - bot_e0) * inv_bot, 0.0, 1.0)
				var prof: float = (s1 * s1 * (3.0 - 2.0 * s1)) * (1.0 - s2 * s2 * (3.0 - 2.0 * s2))
				if prof <= 0.01:
					p2b.fill(0.0)
					var sw0: PackedFloat64Array = p2b
					p2b = p1b
					p1b = sw0
					continue
				var gv: float = y * 0.5 + boil
				var g_y: int = int(floor(gv))
				var g_fy: float = gv - g_y
				var g_y0: int = (g_y & 127) << 8
				var g_y1: int = ((g_y + 1) & 127) << 8
				var i := 0
				while i < W:
					var gu: float = i * 0.35 + gu_off
					var gx: int = int(floor(gu))
					var gfx: float = gu - gx
					var gx0: int = gx & 255
					var gx1: int = (gx + 1) & 255
					var ga: float = gd[g_y0 + gx0]
					var gb: float = gd[g_y0 + gx1]
					var gc: float = gd[g_y1 + gx0]
					var ge: float = gd[g_y1 + gx1]
					var wv: float = ga + (gb - ga) * gfx + (gc - ga + (ga - gb - gc + ge) * gfx) * g_fy - 0.5
					warp_b[i] = wv
					warp_b[i + 1] = wv
					i += 2
				var prof_a: float = prof * 0.72
				var prof_m: float = 0.6 + 0.5 * prof
				if yi < ys:
					for i2 in W:
						var xx: float = i2 - 159.5
						var wv: float = warp_b[i2]
						var fu: float = xx * b_sx + drift + wv * b_warp
						var fv: float = (y + br_b[i2]) * b_sy + wv * 8.0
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
						var smp: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
						var nn: float = clampf((smp - 0.5) * 2.6 + 0.5, 0.0, 1.0) - 0.5
						p2b[i2] = (prof_a + nn * 0.95) * prof_m
					var sw_w: PackedFloat64Array = p2b
					p2b = p1b
					p1b = sw_w
					continue
				var sy: int = int(floor(pty + y))
				var ry: int = sy - poy
				var in_y: bool = ry >= 0 and ry < PH
				var row: int = ry * PW
				var by: int = (yi & 3) << 2
				var rx: int = sx0_i - pox
				var row_lit := false
				for i2 in W:
					var cur_rx: int = i2 if full_x else rx
					rx += step_x
					var xx: float = i2 - 159.5
					var wv: float = warp_b[i2]
					var fu: float = xx * b_sx + drift + wv * b_warp
					var fv: float = (y + br_b[i2]) * b_sy + wv * 8.0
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
					var smp: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
					var nn: float = clampf((smp - 0.5) * 2.6 + 0.5, 0.0, 1.0) - 0.5
					var f: float = (prof_a + nn * 0.95) * prof_m
					var above: float = p2b[i2]
					p2b[i2] = f
					if f <= t0 or not in_y:
						continue
					if not full_x and (cur_rx < 0 or cur_rx >= PW):
						continue
					var th: float = bayer[by | (i2 & 3)] * BW
					var band := 2 if f > t2 + th else (1 if f > t1 + th else 0)
					var solid := 2 if f > t2 else (1 if f > t1 else 0)
					var cc: int
					var aa: float
					var emp: int
					var lr_s: float = 0.0
					var lg_s: float = 0.0
					var lb_s: float = 0.0
					var k2: float = 0.0
					var t_sol: float = t2 if solid == 2 else (t1 if solid == 1 else t0)
					if solid >= b_cf and above < t_sol:
						cc = crest
						aa = a_cr
						emp = e_cr
						lr_s = c6r
						lg_s = c6g
						lb_s = c6b
						k2 = lk_cr
					elif band == 2:
						cc = tn2
						aa = a_b2
						emp = e_b2
						lr_s = c5r
						lg_s = c5g
						lb_s = c5b
						k2 = lk_b2
					elif band == 1:
						cc = tn1
						aa = a_b1
						emp = e_b1
					else:
						cc = tn0
						aa = a_b0
						emp = e_b0
					var j: int = row + cur_rx
					if aa > 0.004:
						var d: int = Cbuf[j]
						if d == 0:
							Cbuf[j] = emp
						else:
							var da: float = float((d >> 24) & 255) / 255.0
							var oa: float = aa + da * (1.0 - aa)
							var kb: float = aa / oa
							var ik: float = 1.0 - kb
							var cb: int = int(float((cc >> 16) & 255) * kb + float((d >> 16) & 255) * ik) & 255
							var cg: int = int(float((cc >> 8) & 255) * kb + float((d >> 8) & 255) * ik) & 255
							var cr: int = int(float(cc & 255) * kb + float(d & 255) * ik) & 255
							Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
					if k2 > 0.004:
						var dl: int = Lbuf[j]
						var lr: int = int(minf(255.0, float(dl & 255) + lr_s * k2))
						var lg: int = int(minf(255.0, float((dl >> 8) & 255) + lg_s * k2))
						var lb: int = int(minf(255.0, float((dl >> 16) & 255) + lb_s * k2))
						Lbuf[j] = (255 << 24) | (lb << 16) | (lg << 8) | lr
						row_lit = true
				var sw1: PackedFloat64Array = p2b
				p2b = p1b
				p1b = sw1
				if row_lit:
					lx0[ry] = 0
					lx1[ry] = PW - 1
					local_lit = true
			if local_lit:
				lit_flags[ti] = 1
		if nt > 1 and rows_total >= 32:
			var gid := WorkerThreadPool.add_group_task(func(ti: int) -> void:
				var ys: int = ya + (ti * rows_total) / nt
				var ye: int = ya + ((ti + 1) * rows_total) / nt
				var lp1 := PackedFloat64Array()
				var lp2 := PackedFloat64Array()
				var lwp := PackedFloat64Array()
				lp1.resize(W)
				lp2.resize(W)
				lwp.resize(W)
				run_band.call(ti, ys, ye, lp1, lp2, lwp), nt, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
		else:
			run_band.call(0, ya, yb + 1, prev1, prev2, WARP)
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
	L.row_pass(p, META, B.top - 2.0, B.bot, func(y: float, R) -> void:
		var prof: float = M.smooth(B.top, B.base, y) * (1.0 - M.smooth(B.bot - (14.0 if B.bot < 10.0 else 4.0), B.bot + 1.0, y))
		var i := 0
		while i < W:
			WARP[i] = L.sample(G, i * 0.35 + n * 70, y * 0.5 + boil) - 0.5
			WARP[i + 1] = WARP[i]
			i += 2
		for i2 in W:
			var xx: float = i2 - 160 + 0.5
			var w: float = WARP[i2]
			var nn: float = M.clamp((L.sample(F, xx * B.sx + drift + w * B.warp, (y + BR[i2]) * B.sy + w * 8.0) - 0.5) * 2.6 + 0.5) - 0.5
			var f: float = 0.0 if prof <= 0.01 else (prof * 0.72 + nn * 0.95) * (0.6 + 0.5 * prof)
			var above: float = prev2[i2]
			prev2[i2] = prev1[i2]
			prev1[i2] = f
			if f <= t0:
				continue
			var th: float = L.bayer(i2, y) * BW
			var band := 2 if f > t2 + th else (1 if f > t1 + th else 0)
			var solid := 2 if f > t2 else (1 if f > t1 else 0)
			if solid >= B.crestFrom and above < T[solid]:
				R.c[i2] = crest
				R.a[i2] = B.alpha * 0.95
				R.l[i2] = Cc[6]
				R.k[i2] = 0.07
			else:
				R.c[i2] = tones[band]
				R.a[i2] = B.alpha * (0.55 + 0.25 * band)
				if band == 2:
					R.l[i2] = Cc[5]
					R.k[i2] = 0.03 + 0.02 * n
			R.b[i2] = 1)

static func streaks(p, t: float, S, Cc: Array, front: int) -> void:
	var F := L.field(S * 7 + 20 + front, 256, 128, [4, 8, 16, 32])
	var drift: float = (256.0 * t) / D
	var sx := 0.4 if front != 0 else 0.5
	var y0 := -40.0 if front != 0 else -96.0
	var y1 := 6.0 if front != 0 else -30.0
	var c4: int = Cc[4]
	var c5: int = Cc[5]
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
		var pfx: float = p.fx
		var ptx: float = p.tx
		var fade: float = p.fade
		var lk: float = p.lightK * fade
		var fd: PackedFloat64Array = F.d
		var nat = L.native()
		if nat != null:
			if nat.weather_fog_streaks(Cbuf, Lbuf, lx0, lx1, fd, PW, PH, pox, poy, ptx, pty, pfx, fade, lk, y0, y1, sx, drift, c4, c5) != 0:
				p.frame.light_y0 = 0
				p.frame.light_y1 = PH - 1
				p.frame.has_light = true
			return
		var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		var full_x: bool = step_x == 1 and sx0_i == pox and PW >= W
		var yi0: int = int(y0)
		var yi1: int = int(y1)
		var rows_total: int = yi1 - yi0 + 1
		var nt: int = L.threads()
		var lit_flags := PackedByteArray()
		lit_flags.resize(nt)
		var run_band := func(ti: int, ys: int, ye: int) -> void:
			var local_lit := false
			for yi in range(ys, ye):
				var y: float = yi + 0.5
				var s1: float = clampf((y - y0) / 10.0, 0.0, 1.0)
				var s2: float = clampf((y - (y1 - 10.0)) / 10.0, 0.0, 1.0)
				var env: float = (s1 * s1 * (3.0 - 2.0 * s1)) * (1.0 - s2 * s2 * (3.0 - 2.0 * s2))
				if env <= 0.0:
					continue
				var sy: int = int(floor(pty + y))
				var ry: int = sy - poy
				if ry < 0 or ry >= PH:
					continue
				var row: int = ry * PW
				var fv: float = y * 6.5 + 30.0
				var fy0: int = int(floor(fv))
				var ffy: float = fv - fy0
				var uy0: int = (fy0 & 127) << 8
				var uy1: int = ((fy0 + 1) & 127) << 8
				var rx: int = sx0_i - pox
				var row_lit := false
				for i in W:
					var cur_rx: int = i if full_x else rx
					rx += step_x
					var fu: float = (i - 159.5) * sx + drift
					var fx0: int = int(floor(fu))
					var ffx: float = fu - fx0
					var ux0: int = fx0 & 255
					var ux1: int = (fx0 + 1) & 255
					var fa: float = fd[uy0 + ux0]
					var fb: float = fd[uy0 + ux1]
					var fc: float = fd[uy1 + ux0]
					var fe: float = fd[uy1 + ux1]
					var smp: float = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy
					var s: float = (smp - 0.64) * 3.0 * env
					if s <= 0.05:
						continue
					if not full_x and (cur_rx < 0 or cur_rx >= PW):
						continue
					var j: int = row + cur_rx
					var cc: int = c5 if s > 0.35 else c4
					var aa: float = minf(0.4, s) * fade
					if aa > 0.004:
						var d: int = Cbuf[j]
						if d == 0:
							Cbuf[j] = ((int(aa * 255.0) & 255) << 24) | (cc & 0xFFFFFF)
						else:
							var da: float = float((d >> 24) & 255) / 255.0
							var oa: float = aa + da * (1.0 - aa)
							var kb: float = aa / oa
							var ik: float = 1.0 - kb
							var cb: int = int(float((cc >> 16) & 255) * kb + float((d >> 16) & 255) * ik) & 255
							var cg: int = int(float((cc >> 8) & 255) * kb + float((d >> 8) & 255) * ik) & 255
							var cr: int = int(float(cc & 255) * kb + float(d & 255) * ik) & 255
							Cbuf[j] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
					var k2: float = (s * 0.05) * lk
					if k2 > 0.004:
						var dl: int = Lbuf[j]
						var lr: int = int(minf(255.0, float(dl & 255) + float(c5 & 255) * k2))
						var lg: int = int(minf(255.0, float((dl >> 8) & 255) + float((c5 >> 8) & 255) * k2))
						var lb: int = int(minf(255.0, float((dl >> 16) & 255) + float((c5 >> 16) & 255) * k2))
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
				var ys: int = yi0 + (ti * rows_total) / nt
				var ye: int = yi0 + ((ti + 1) * rows_total) / nt
				run_band.call(ti, ys, ye), nt, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
		else:
			run_band.call(0, yi0, yi1 + 1)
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
	L.row_pass(p, META, y0, y1, func(y: float, R) -> void:
		var env: float = M.smooth(y0, y0 + 10.0, y) * (1.0 - M.smooth(y1 - 10.0, y1, y))
		for i in W:
			var xx: float = i - 160 + 0.5
			var s: float = (L.sample(F, xx * sx + drift, y * 6.5 + 30.0) - 0.64) * 3.0 * env
			if s <= 0.05:
				continue
			R.c[i] = c5 if s > 0.35 else c4
			R.a[i] = minf(0.4, s)
			R.b[i] = 1
			R.l[i] = c5
			R.k[i] = s * 0.05)
