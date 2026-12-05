extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Aurora",
	desc = "Rippling curtains of green-to-violet light over a starfield: folding hems burn bright, rays shimmer up into violet, and the whole sky slowly breathes.",
	tags = ["weather", "aurora", "northern lights", "sky", "night", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 180),
	duration = 12.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#081a1e", "#0d3a36", "#13664e", "#1fa06a", "#3fd88e", "#9af7bf", "#e6fff0"],
		upper = ["#120b2a", "#26164f", "#41208a", "#6a34c0", "#9c62e8", "#d2b4ff", "#f6eeff"],
		seed = 3,
	},
}

const D := 12.0
const W := 320
const H := 180
static var BAY := PackedFloat64Array([
	(0 + 0.5) / 16.0, (8 + 0.5) / 16.0, (2 + 0.5) / 16.0, (10 + 0.5) / 16.0,
	(12 + 0.5) / 16.0, (4 + 0.5) / 16.0, (14 + 0.5) / 16.0, (6 + 0.5) / 16.0,
	(3 + 0.5) / 16.0, (11 + 0.5) / 16.0, (1 + 0.5) / 16.0, (9 + 0.5) / 16.0,
	(15 + 0.5) / 16.0, (7 + 0.5) / 16.0, (13 + 0.5) / 16.0, (5 + 0.5) / 16.0,
])

const CURTAINS := [
	{ y = -132.0, slope = -0.08, amp = 8.0, lam = 210.0, fold = 14.0, flam = 150.0, height = 40.0, k = 0.6, s0 = -210.0, s1 = 210.0, rip = 1.6, c = [1, 1, 2], hue = 0.35 },
	{ y = -88.0, slope = 0.22, amp = 13.0, lam = 250.0, fold = 19.0, flam = 165.0, height = 82.0, k = 1.5, s0 = -195.0, s1 = 180.0, rip = 2.4, c = [1, 2, 3], hue = 0.0 },
	{ y = -38.0, slope = -0.05, amp = 5.0, lam = 150.0, fold = 10.0, flam = 110.0, height = 20.0, k = 0.45, s0 = -210.0, s1 = 210.0, rip = 1.4, c = [2, 1, 3], hue = 0.0 },
]

static var I := PackedFloat64Array()
static var HV := PackedFloat64Array()
static var BL := PackedFloat64Array()
static var TMP := PackedFloat64Array()
static var PROF := PackedFloat64Array()

static func _buffers() -> void:
	if I.size() == W * H:
		return
	I.resize(W * H)
	HV.resize(W * H)
	BL.resize(W * H)
	TMP.resize(W * H)
	PROF.resize(201)
	for i in 201:
		var v := i / 200.0
		PROF[i] = 2.6 if v < 0.035 else (1.15 - v if v < 0.22 else M.pow(1.0 - v, 1.5) * 0.9)

static func blur(src: PackedFloat64Array, dst: PackedFloat64Array, r: int) -> void:
	var n := float(2 * r + 1)
	var tmp: PackedFloat64Array = TMP
	var nat = L.native()
	if nat != null:
		nat.weather_aurora_blur(src, tmp, dst, W, H, r)
		return
	var nt: int = L.threads()
	if nt > 1:
		var gid1 := WorkerThreadPool.add_group_task(func(ti: int) -> void:
			var ys: int = (ti * H) / nt
			var ye: int = ((ti + 1) * H) / nt
			for y in range(ys, ye):
				var acc := 0.0
				var o: int = y * W
				for x in range(-r, 0):
					acc += src[o + x + r]
				for x in range(0, r + 1):
					acc += src[o + x + r]
					tmp[o + x] = acc / n
				for x in range(r + 1, W - r):
					acc += src[o + x + r] - src[o + x - r - 1]
					tmp[o + x] = acc / n
				for x in range(W - r, W):
					acc -= src[o + x - r - 1]
					tmp[o + x] = acc / n, nt, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(gid1)
		var gid2 := WorkerThreadPool.add_group_task(func(ti: int) -> void:
			var xs: int = (ti * W) / nt
			var xe: int = ((ti + 1) * W) / nt
			for x in range(xs, xe):
				var acc := 0.0
				for y in range(-r, 0):
					acc += tmp[(y + r) * W + x]
				for y in range(0, r + 1):
					acc += tmp[(y + r) * W + x]
					dst[y * W + x] = acc / n
				for y in range(r + 1, H - r):
					acc += tmp[(y + r) * W + x] - tmp[(y - r - 1) * W + x]
					dst[y * W + x] = acc / n
				for y in range(H - r, H):
					acc -= tmp[(y - r - 1) * W + x]
					dst[y * W + x] = acc / n, nt, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(gid2)
		return
	for y in H:
		var acc := 0.0
		var o: int = y * W
		for x in range(-r, 0):
			acc += src[o + x + r]
		for x in range(0, r + 1):
			acc += src[o + x + r]
			tmp[o + x] = acc / n
		for x in range(r + 1, W - r):
			acc += src[o + x + r] - src[o + x - r - 1]
			tmp[o + x] = acc / n
		for x in range(W - r, W):
			acc -= src[o + x - r - 1]
			tmp[o + x] = acc / n
	for x in W:
		var acc := 0.0
		for y in range(-r, 0):
			acc += tmp[(y + r) * W + x]
		for y in range(0, r + 1):
			acc += tmp[(y + r) * W + x]
			dst[y * W + x] = acc / n
		for y in range(r + 1, H - r):
			acc += tmp[(y + r) * W + x] - tmp[(y - r - 1) * W + x]
			dst[y * W + x] = acc / n
		for y in range(H - r, H):
			acc -= tmp[(y - r - 1) * W + x]
			dst[y * W + x] = acc / n

static func cyc(t: float, c: float, ph := 0.0) -> float:
	return (M.TAU * c * t) / D + ph

static func draw(p, t: float, o: Dictionary) -> void:
	_buffers()
	var q = L.clip(p, META)
	var B := L.box(META)
	var S = o.seed
	var G := C.fit(o.palette, 7)
	var U := C.fit(o.upper, 7)
	stars(q, t, S, G, U)
	I.fill(0.0)
	HV.fill(0.0)
	var F := L.field(S * 5 + 1, 256, 128, [8, 16, 32])
	var breath := 0.75 + 0.25 * M.sin(cyc(t, 1.0, -1.2))
	var rays := []
	for n in CURTAINS.size():
		curtain(q, CURTAINS[n], n, t, F, breath, rays, G)
	blur(I, BL, 5)
	var GM := []
	for i in 7:
		GM.append(C.mix(G[i], U[i], 0.5))
	var y0: int = B.y0
	if p.sn == 0.0 and p.cs == 1.0 and L.native() != null:
		var nat = L.native()
		var g_a := PackedInt32Array()
		var gm_a := PackedInt32Array()
		var u_a := PackedInt32Array()
		g_a.resize(7)
		gm_a.resize(7)
		u_a.resize(7)
		for ci in 7:
			g_a[ci] = int(G[ci])
			gm_a[ci] = int(GM[ci])
			u_a[ci] = int(U[ci])
		if nat.weather_aurora_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, I, HV, BL, g_a, gm_a, u_a, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.lightK * p.fade, y0) != 0:
			p.frame.light_y0 = 0
			p.frame.light_y1 = p.h - 1
			p.frame.has_light = true
	elif p.sn == 0.0 and p.cs == 1.0:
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
		var g4: int = G[4]
		var u4: int = U[4]
		var gm4: int = GM[4]
		var bayer: PackedFloat64Array = L.BAYER
		var bay_loc: PackedFloat64Array = BAY
		var Ibuf: PackedFloat64Array = I
		var HVbuf: PackedFloat64Array = HV
		var BLbuf: PackedFloat64Array = BL
		var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		var rows_total: int = -11 - y0
		var nt: int = L.threads()
		var lit_flags := PackedByteArray()
		lit_flags.resize(nt)
		var run_band := func(ti: int, ys: int, ye: int) -> void:
			var local_lit := false
			for yi in range(ys, ye):
				var y: float = yi + 0.5
				var sy: int = int(floor(pty + y))
				var ry: int = sy - poy
				if ry < 0 or ry >= PH:
					continue
				var row: int = ry * PW
				var base: int = (yi - y0) * W
				var by: int = (yi & 3) << 2
				var by_s: int = (sy & 3) << 2
				var sx: int = sx0_i
				var row_lit := false
				for xi in W:
					var cur_sx: int = sx
					sx += step_x
					var idx: int = base + xi
					var raw: float = Ibuf[idx]
					var bl: float = BLbuf[idx]
					var k: float = minf(0.4, bl * 0.6) if bl > 0.015 else 0.0
					if raw < 0.03 and k <= 0.0:
						continue
					var rx: int = cur_sx - pox
					if rx < 0 or rx >= PW:
						continue
					var j: int = row + rx
					var lc: int = g4
					if raw >= 0.03:
						var e: float = (raw * 1.5) / (1.0 + raw * 1.5)
						var v: float = HVbuf[idx] / raw
						var th: float = bay_loc[by | (xi & 3)] * 0.06 if e > 0.45 else 0.0
						var lv := 6 if e > 0.86 + th else (5 if e > 0.72 + th else (4 if e > 0.56 + th else (3 if e > 0.4 + th else (2 if e > 0.24 else 1))))
						if v > 0.35:
							lv = mini(lv, 5)
						var cc: int = G[lv] if v < 0.3 else (GM[lv] if v < 0.5 else U[lv])
						if lv >= 3:
							var aa: float = clampf((e - 0.3) * 2.2, 0.0, 1.0) * pfade
							if lv < 5:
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
							elif aa >= 1.0 or aa > bayer[by_s | (cur_sx & 3)]:
								Cbuf[j] = cc
							lc = g4 if v < 0.4 else u4
						else:
							lc = g4 if cc == G[lv] else (u4 if cc == U[lv] else gm4)
						k += e * (0.28 if lv >= 3 else 0.72)
					var k2: float = k * lk
					if k2 > 0.004:
						var dl: int = Lbuf[j]
						var lr: int = int(minf(255.0, float(dl & 255) + float(lc & 255) * k2))
						var lg: int = int(minf(255.0, float((dl >> 8) & 255) + float((lc >> 8) & 255) * k2))
						var lb: int = int(minf(255.0, float((dl >> 16) & 255) + float((lc >> 16) & 255) * k2))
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
				var ys: int = y0 + (ti * rows_total) / nt
				var ye: int = y0 + ((ti + 1) * rows_total) / nt
				run_band.call(ti, ys, ye), nt, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
		else:
			run_band.call(0, y0, -11)
		var any_lit := false
		for ti in nt:
			if lit_flags[ti] != 0:
				any_lit = true
				break
		if any_lit:
			p.frame.light_y0 = 0
			p.frame.light_y1 = PH - 1
			p.frame.has_light = true
	else:
		L.row_pass(p, META, B.y0, -12.0, func(y: float, R) -> void:
			var base: int = (int(floor(y)) - y0) * W
			var by := (int(floor(y)) & 3) << 2
			for xi in W:
				var idx: int = base + xi
				var raw: float = I[idx]
				var bl: float = BL[idx]
				var k := minf(0.4, bl * 0.6) if bl > 0.015 else 0.0
				if raw >= 0.03:
					var e: float = (raw * 1.5) / (1.0 + raw * 1.5)
					var v: float = HV[idx] / raw
					var th: float = BAY[by | (xi & 3)] * 0.06 if e > 0.45 else 0.0
					var lv := 6 if e > 0.86 + th else (5 if e > 0.72 + th else (4 if e > 0.56 + th else (3 if e > 0.4 + th else (2 if e > 0.24 else 1))))
					if v > 0.35:
						lv = mini(lv, 5)
					var cc: int = G[lv] if v < 0.3 else (GM[lv] if v < 0.5 else U[lv])
					if lv >= 3:
						R.c[xi] = cc
						R.a[xi] = M.clamp((e - 0.3) * 2.2)
						R.b[xi] = 1 if lv < 5 else 0
					if lv >= 3:
						R.l[xi] = G[4] if v < 0.4 else U[4]
					else:
						R.l[xi] = G[4] if cc == G[lv] else (U[4] if cc == U[lv] else GM[4])
					k += e * (0.28 if lv >= 3 else 0.72)
				else:
					R.l[xi] = G[4]
				R.k[xi] = k)
	if not rays.is_empty():
		if not q._clipped and q.sn == 0.0 and q.cs == 1.0 and L.native() != null:
			var nr := rays.size()
			var rf := PackedFloat64Array()
			rf.resize(nr * 4)
			for ri in nr:
				var r: Dictionary = rays[ri]
				rf[ri * 4 + 0] = float(r.x)
				rf[ri * 4 + 1] = float(r.hem)
				rf[ri * 4 + 2] = float(r.h)
				rf[ri * 4 + 3] = float(r.k)
			L.native().weather_aurora_rays(q.C, rf, PackedInt32Array([q.w, q.h, q.ox, q.oy, nr, int(G[5]), int(C.mix(G[5], U[5], 0.5)), int(U[5]), int(G[6])]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade]))
		else:
			for r in rays:
				var n2 := int(M.jround(r.h))
				for j in range(1, n2):
					var u := j / float(n2)
					var col: int = G[5] if u < 0.35 else (C.mix(G[5], U[5], 0.5) if u < 0.6 else U[5])
					q.blend(r.x, r.hem - j, col, r.k * M.pow(1.0 - u, 1.3))
				q.px(r.x, r.hem, G[6])

static func curtain(q, c: Dictionary, n: int, t: float, F: Dictionary, breath: float, rays: Array, G: Array) -> void:
	var X0 := -160.0
	var Y0 := -180.0
	var fast: float = (256.0 * 2.0 * t) / D
	var slow: float = (256.0 * t) / D
	var p1 := 0.0
	var p2 := 0.0
	var last_x := -999.0
	var s0: float = c.s0
	var s1: float = c.s1
	var c_fold: float = c.fold
	var c_flam: float = c.flam
	var c_y: float = c.y
	var c_slope: float = c.slope
	var c_amp: float = c.amp
	var c_lam: float = c.lam
	var c_rip: float = c.rip
	var c_k: float = c.k * breath
	var c_height: float = c.height
	var c_hue: float = c.hue
	var cc_arr: Array = c.c
	var ph0: float = (M.TAU * float(cc_arr[0]) * t) / D + n * 2.0
	var ph1: float = (M.TAU * float(cc_arr[1]) * t) / D + n * 1.7
	var ph2: float = (M.TAU * float(cc_arr[2]) * t) / D + n
	var ph_rip: float = (M.TAU * 7.0 * t) / D + n
	var fd: PackedFloat64Array = F.d
	var Ibuf: PackedFloat64Array = I
	var HVbuf: PackedFloat64Array = HV
	var prof: PackedFloat64Array = PROF
	var y1_f: float = 10.0 + n * 30.0
	var y1_i: int = int(floor(y1_f))
	var y1_fr: float = y1_f - float(y1_i)
	var y1_r0: int = (y1_i & 127) << 8
	var y1_r1: int = ((y1_i + 1) & 127) << 8
	var y2_f: float = 50.0 + n * 13.0
	var y2_i: int = int(floor(y2_f))
	var y2_fr: float = y2_f - float(y2_i)
	var y2_r0: int = (y2_i & 127) << 8
	var y2_r1: int = ((y2_i + 1) & 127) << 8
	var y3_f: float = 80.0 + n * 9.0
	var y3_i: int = int(floor(y3_f))
	var y3_fr: float = y3_f - float(y3_i)
	var y3_r0: int = (y3_i & 127) << 8
	var y3_r1: int = ((y3_i + 1) & 127) << 8
	var off1: float = -fast + n * 40.0
	var off2: float = fast * 0.7 + n * 90.0
	var off3: float = slow + n * 17.0
	var nat = L.native()
	if nat != null:
		var pf_a := PackedFloat64Array([s0, s1, c_fold, c_flam, c_y, c_slope, c_amp, c_lam, c_rip, c_k, c_height, c_hue, ph0, ph1, ph2, ph_rip, off1, off2, off3])
		var rout := PackedFloat64Array()
		rout.resize(2048)
		var rc: int = nat.weather_aurora_curtain(Ibuf, HVbuf, fd, prof, rout, pf_a, n)
		for ri in rc:
			var b4 := ri * 4
			rays.append({ x = rout[b4], hem = rout[b4 + 1], h = rout[b4 + 2], k = rout[b4 + 3] })
		return
	var s: float = s0
	while s < s1:
		var x: float = s + c_fold * sin((M.TAU * s) / c_flam + ph0) + 5.0 * sin((M.TAU * s) / 64.0 + ph2)
		if not (x < X0 - 2.0 or x >= X0 + W + 1.0):
			var hem: float = c_y + c_slope * s + c_amp * sin((M.TAU * s) / c_lam + ph1) + c_rip * sin((M.TAU * s) / 23.0 - ph_rip)
			var e1: float = clampf((s - s0) / 60.0, 0.0, 1.0)
			var e2: float = clampf((s - (s1 - 70.0)) / 70.0, 0.0, 1.0)
			var env: float = (e1 * e1 * (3.0 - 2.0 * e1)) * (1.0 - e2 * e2 * (3.0 - 2.0 * e2))
			var u1: float = s * 5.0 + off1
			var ix1: int = int(floor(u1))
			var fx1: float = u1 - float(ix1)
			var gx10: int = ix1 & 255
			var gx11: int = (ix1 + 1) & 255
			var fa1: float = fd[y1_r0 + gx10]
			var fb1: float = fd[y1_r0 + gx11]
			var fc1: float = fd[y1_r1 + gx10]
			var fe1: float = fd[y1_r1 + gx11]
			var s1v: float = fa1 + (fb1 - fa1) * fx1 + (fc1 - fa1 + (fa1 - fb1 - fc1 + fe1) * fx1) * y1_fr
			var r1: float = clampf((s1v - 0.38) * 3.2, 0.0, 1.0)
			var u2: float = s * 4.3 + off2
			var ix2: int = int(floor(u2))
			var fx2: float = u2 - float(ix2)
			var gx20: int = ix2 & 255
			var gx21: int = (ix2 + 1) & 255
			var fa2: float = fd[y2_r0 + gx20]
			var fb2: float = fd[y2_r0 + gx21]
			var fc2: float = fd[y2_r1 + gx20]
			var fe2: float = fd[y2_r1 + gx21]
			var s2v: float = fa2 + (fb2 - fa2) * fx2 + (fc2 - fa2 + (fa2 - fb2 - fc2 + fe2) * fx2) * y2_fr
			var r2: float = clampf((s2v - 0.35) * 3.0, 0.0, 1.0)
			var u3: float = s * 0.7 + off3
			var ix3: int = int(floor(u3))
			var fx3: float = u3 - float(ix3)
			var gx30: int = ix3 & 255
			var gx31: int = (ix3 + 1) & 255
			var fa3: float = fd[y3_r0 + gx30]
			var fb3: float = fd[y3_r0 + gx31]
			var fc3: float = fd[y3_r1 + gx30]
			var fe3: float = fd[y3_r1 + gx31]
			var patch: float = fa3 + (fb3 - fa3) * fx3 + (fc3 - fa3 + (fa3 - fb3 - fc3 + fe3) * fx3) * y3_fr
			var k: float = c_k * env * (0.2 + 0.8 * r1) * (0.3 + 1.4 * maxf(0.0, patch - 0.3))
			if k >= 0.01:
				var h: float = c_height * (0.45 + 0.75 * r2) * (0.75 + 0.5 * patch)
				var xi := int(floor(x - X0))
				var fr: float = x - X0 - xi
				if p1 > 0.75 and p1 >= p2 and p1 >= r1 and absf(x - last_x) > 2.0 and k > 0.25:
					rays.append({ x = x, hem = hem - 1.0, h = h * 0.9, k = minf(0.85, k * 0.9) })
					last_x = x
				p2 = p1
				p1 = r1
				if not (xi < -1 or xi >= W):
					var top := maxi(0, int(floor(hem - h - Y0)))
					var bot := mini(H - 1, int(floor(hem - Y0)) + 3)
					var inv := 1.0 / h
					var k0: float = k * 0.5 * (1.0 - fr)
					var k1: float = k * 0.5 * fr
					var v: float = (hem - Y0 - 0.5 - top) * inv
					var o: int = top * W + xi
					var h16: float = h * 0.16
					if xi >= 0 and xi + 1 < W:
						for yi in range(top, bot + 1):
							var pr: float
							if v >= 0.0:
								var pi: int = int(v * 200.0)
								pr = prof[200 if pi > 200 else pi]
							else:
								pr = 0.45 + v * h16
							if pr > 0.0:
								var hv: float = v + c_hue
								if hv < 0.0:
									hv = 0.0
								elif hv > 1.0:
									hv = 1.0
								var w0: float = k0 * pr
								var w1: float = k1 * pr
								Ibuf[o] += w0
								HVbuf[o] += w0 * hv
								Ibuf[o + 1] += w1
								HVbuf[o + 1] += w1 * hv
							v -= inv
							o += W
					else:
						var has_l: bool = xi >= 0
						var has_r: bool = xi + 1 < W
						for yi in range(top, bot + 1):
							var pr: float
							if v >= 0.0:
								var pi: int = int(v * 200.0)
								pr = prof[200 if pi > 200 else pi]
							else:
								pr = 0.45 + v * h16
							if pr > 0.0:
								var hv: float = v + c_hue
								if hv < 0.0:
									hv = 0.0
								elif hv > 1.0:
									hv = 1.0
								if has_l:
									var w0: float = k0 * pr
									Ibuf[o] += w0
									HVbuf[o] += w0 * hv
								if has_r:
									var w1: float = k1 * pr
									Ibuf[o + 1] += w1
									HVbuf[o + 1] += w1 * hv
							v -= inv
							o += W
		s += 0.5

static func stars(q, t: float, S, G: Array, U: Array) -> void:
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = L.native()
		if nat != null:
			var u_i := PackedInt32Array()
			u_i.resize(U.size())
			for ui in U.size():
				u_i[ui] = int(U[ui])
			var sp: int = nat.weather_aurora_stars(q.C, q.L, q._lx0, q._lx1, u_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(S)]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			return
	for i in 150:
		var x: float = -160.0 + RNG.rand(S, i, 1) * 320.0
		var y: float = -180.0 + RNG.rand(S, i, 2) * 175.0
		var r := RNG.rand(S, i, 3)
		var c := 1 + int(floor(RNG.rand(S, i, 4) * 4.0))
		var tw: float = 0.5 + 0.5 * M.sin(cyc(t, c, RNG.rand(S, i, 5) * M.TAU))
		var col: int = C.mix(U[3], C.WHITE, 0.2) if r < 0.6 else (C.mix(U[5], C.WHITE, 0.5) if r < 0.9 else C.WHITE)
		if r < 0.6:
			q.dot(x, y, col, 0.35 + 0.5 * tw)
		elif r < 0.95:
			q.px(x, y, col)
			q.glow(x + 0.5, y + 0.5, 3.0, U[5], 0.25 * tw)
		else:
			SIM.sparkle(q, x, y, 1.0 + M.jround(tw * 2.0), C.mix(U[5], C.WHITE, 0.6), U[4], 0.35 * tw)
