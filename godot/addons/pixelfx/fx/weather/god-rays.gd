extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "God rays",
	desc = "Shafts of light slant down from high on the left, breathing and swaying, pooling on the floor, as drifting dust motes light up whenever they cross a beam.",
	tags = ["weather", "god rays", "light", "sunbeam", "dust", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 10.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#1a1208", "#3a2810", "#7a5a24", "#c89a44", "#f2d27a", "#fff2c4", "#ffffff"],
		seed = 3,
	},
}

const D := 10.0
const W := 320
const SX := -230.0
const SY := -300.0

const SHAFTS := [
	{ c = -0.27, h = 0.03, k = 0.65, b = 1.0, sw = 0.006 },
	{ c = -0.17, h = 0.022, k = 0.55, b = 2.0, sw = 0.005 },
	{ c = -0.07, h = 0.05, k = 1.0, b = 1.0, sw = 0.008 },
	{ c = 0.03, h = 0.018, k = 0.6, b = 3.0, sw = 0.004 },
	{ c = 0.12, h = 0.042, k = 0.85, b = 2.0, sw = 0.007 },
	{ c = 0.23, h = 0.026, k = 0.6, b = 1.0, sw = 0.005 },
]

static var AX: float = M.cos(0.94)
static var AY: float = M.sin(0.94)
static var NX: float = -M.sin(0.94)
static var NY: float = M.cos(0.94)
static var STR := PackedFloat64Array()

static func _str_buffers() -> void:
	if STR.size() != 512:
		STR.resize(512)

static func light_at(x: float, y: float, sh: Array) -> float:
	var dx := x - SX
	var dy := y - SY
	var r := dx * AX + dy * AY
	var ang := (dx * NX + dy * NY) / r
	var e := 0.0
	for s in sh:
		var q: float = absf(ang - s.c) / s.h
		if q < 1.0:
			var w := 1.0 - q * q
			e += s.k * w * sqrt(w)
	if e <= 0.0:
		return 0.0
	var strand: float = STR[clampi(int(floor((ang + 0.36) * 700.0)), 0, 511)]
	var fall: float = M.clamp(1.25 - (r - 230.0) / 420.0)
	return e * fall * (0.7 + 0.45 * strand)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_str_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 7)
	var sh := shafts(t, S)
	var Lp := []
	for c in Cc:
		Lp.append(C.mix(Cc[0], c, 0.75))
	var n := sh.size()
	var SC := PackedFloat64Array()
	var SI := PackedFloat64Array()
	var SK := PackedFloat64Array()
	SC.resize(n)
	SI.resize(n)
	SK.resize(n)
	for j in n:
		SC[j] = sh[j].c
		SI[j] = 1.0 / sh[j].h
		SK[j] = sh[j].k
	var c0: int = Cc[0]
	var c3: int = Cc[3]
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	if p.sn == 0.0 and p.cs == 1.0 and L.native() != null:
		var nat = L.native()
		var cc_a := PackedInt32Array()
		cc_a.resize(7)
		var lp_a := PackedInt32Array()
		lp_a.resize(7)
		for ci in 7:
			cc_a[ci] = int(Cc[ci])
			lp_a[ci] = int(Lp[ci])
		var lit_n: int = nat.weather_god_rays(p.C, p.L, p.frame.light_x0, p.frame.light_x1, STR, cc_a, lp_a, SC, SI, SK, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.lightK * p.fade)
		if lit_n != 0:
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
		var c0rgb: int = c0 & 0xFFFFFF
		var c0r: float = float((c0 >> 16) & 255)
		var c0g: float = float((c0 >> 8) & 255)
		var c0b: float = float(c0 & 255)
		var c4r: float = float(c4 & 255)
		var c4g: float = float((c4 >> 8) & 255)
		var c4b: float = float((c4 >> 16) & 255)
		var sx0_i: int = int(floor(ptx + (-160.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		var full_x: bool = step_x == 1 and sx0_i == pox and PW >= W
		var str_b: PackedFloat64Array = STR
		var sc0: float = SC[0]
		var sc1: float = SC[1]
		var sc2: float = SC[2]
		var sc3: float = SC[3]
		var sc4: float = SC[4]
		var sc5: float = SC[5]
		var si0: float = SI[0]
		var si1: float = SI[1]
		var si2: float = SI[2]
		var si3: float = SI[3]
		var si4: float = SI[4]
		var si5: float = SI[5]
		var sk0: float = SK[0]
		var sk1: float = SK[1]
		var sk2: float = SK[2]
		var sk3: float = SK[3]
		var sk4: float = SK[4]
		var sk5: float = SK[5]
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
				var on_floor: bool = y > 0.0
				var dy: float = y - SY
				var air_a: float = (0.8 if on_floor else 0.66) * pfade
				var air_empty: int = ((int(air_a * 255.0) & 255) << 24) | c0rgb
				var boost: float = 1.6 if on_floor else 1.0
				var lk_m: float = (0.32 if on_floor else 0.26) * lk
				var pal_arr: Array = Cc if on_floor else Lp
				var r: float = (-159.5 - SX) * AX + dy * AY
				var nn: float = (-159.5 - SX) * NX + dy * NY
				var rx: int = sx0_i - pox
				var row_lit := false
				for i in W:
					var cur_rx: int = i if full_x else rx
					rx += step_x
					if full_x or (cur_rx >= 0 and cur_rx < PW):
						var ang: float = nn / r
						var e := 0.0
						var q0: float = (ang - sc0) * si0
						if q0 > -1.0 and q0 < 1.0:
							var w0 := 1.0 - q0 * q0
							e += sk0 * w0 * sqrt(w0)
						var q1: float = (ang - sc1) * si1
						if q1 > -1.0 and q1 < 1.0:
							var w1 := 1.0 - q1 * q1
							e += sk1 * w1 * sqrt(w1)
						var q2: float = (ang - sc2) * si2
						if q2 > -1.0 and q2 < 1.0:
							var w2 := 1.0 - q2 * q2
							e += sk2 * w2 * sqrt(w2)
						var q3: float = (ang - sc3) * si3
						if q3 > -1.0 and q3 < 1.0:
							var w3 := 1.0 - q3 * q3
							e += sk3 * w3 * sqrt(w3)
						var q4: float = (ang - sc4) * si4
						if q4 > -1.0 and q4 < 1.0:
							var w4 := 1.0 - q4 * q4
							e += sk4 * w4 * sqrt(w4)
						var q5: float = (ang - sc5) * si5
						if q5 > -1.0 and q5 < 1.0:
							var w5 := 1.0 - q5 * q5
							e += sk5 * w5 * sqrt(w5)
						var j: int = row + cur_rx
						var hit := false
						if e > 0.0:
							var fall: float = 1.35 - (r - 200.0) / 330.0
							var si := int((ang + 0.36) * 700.0)
							var fi: float = (1.0 if fall > 1.0 else (0.0 if fall < 0.0 else fall)) * (0.7 + 0.45 * str_b[0 if si < 0 else (511 if si > 511 else si)]) * boost
							e *= fi
							if e >= 0.06:
								hit = true
								var lv := 6 if e > 1.05 else (5 if e > 0.78 else (4 if e > 0.52 else (3 if e > 0.3 else 2)))
								var cc: int = pal_arr[lv]
								var aa: float = (0.85 if on_floor else minf(0.78, 0.12 + e * 0.5)) * pfade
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
								var k2: float = e * lk_m
								if k2 > 0.004:
									var dl: int = Lbuf[j]
									var lr: int = int(minf(255.0, float(dl & 255) + c4r * k2))
									var lg: int = int(minf(255.0, float((dl >> 8) & 255) + c4g * k2))
									var lb: int = int(minf(255.0, float((dl >> 16) & 255) + c4b * k2))
									Lbuf[j] = (255 << 24) | (lb << 16) | (lg << 8) | lr
									row_lit = true
						if not hit and air_a > 0.004:
							var dd0: int = Cbuf[j]
							if dd0 == 0:
								Cbuf[j] = air_empty
							else:
								var da0: float = float((dd0 >> 24) & 255) / 255.0
								var oa0: float = air_a + da0 * (1.0 - air_a)
								var kb0: float = air_a / oa0
								var ik0: float = 1.0 - kb0
								var cb0: int = int(c0r * kb0 + float((dd0 >> 16) & 255) * ik0) & 255
								var cg0: int = int(c0g * kb0 + float((dd0 >> 8) & 255) * ik0) & 255
								var cr0: int = int(c0b * kb0 + float(dd0 & 255) * ik0) & 255
								Cbuf[j] = ((int(oa0 * 255.0) & 255) << 24) | (cb0 << 16) | (cg0 << 8) | cr0
					r += AX
					nn += NX
				if row_lit:
					lx0[ry] = 0
					lx1[ry] = PW - 1
					local_lit = true
			if local_lit:
				lit_flags[ti] = 1
		if nt > 1:
			var gid := WorkerThreadPool.add_group_task(func(ti: int) -> void:
				var ys: int = -170 + (ti * 180) / nt
				var ye: int = -170 + ((ti + 1) * 180) / nt
				run_band.call(ti, ys, ye), nt, -1, true)
			WorkerThreadPool.wait_for_group_task_completion(gid)
		else:
			run_band.call(0, -170, 10)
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
		L.row_pass(p, META, -170.0, 9.0, func(y: float, R) -> void:
			var on_floor: bool = y > 0.0
			var dy: float = y - SY
			var air := 0.8 if on_floor else 0.66
			var boost := 1.6 if on_floor else 1.0
			var r: float = (-160.0 + 0.5 - SX) * AX + dy * AY
			var nn: float = (-160.0 + 0.5 - SX) * NX + dy * NY
			R.a.fill(air)
			R.b.fill(1)
			R.c.fill(c0)
			var i := 0
			while i < W:
				var ang := nn / r
				var e := 0.0
				for j in n:
					var q2: float = (ang - SC[j]) * SI[j]
					if q2 > -1.0 and q2 < 1.0:
						var w := 1.0 - q2 * q2
						e += SK[j] * w * sqrt(w)
				if e > 0.0:
					var fall: float = 1.35 - (r - 200.0) / 330.0
					var si := int((ang + 0.36) * 700.0)
					var fi: float = (1.0 if fall > 1.0 else (0.0 if fall < 0.0 else fall)) * (0.7 + 0.45 * STR[clampi(si, 0, 511)]) * boost
					e *= fi
					if e >= 0.06:
						var lv := 6 if e > 1.05 else (5 if e > 0.78 else (4 if e > 0.52 else (3 if e > 0.3 else 2)))
						R.c[i] = Cc[lv] if on_floor else Lp[lv]
						R.a[i] = 0.85 if on_floor else minf(0.78, 0.12 + e * 0.5)
						R.l[i] = c4
						R.k[i] = e * (0.32 if on_floor else 0.26)
				i += 1
				r += AX
				nn += NX)
	q.glow(-168.0, -178.0, 130.0, c3, 0.3)
	q.glow(-168.0, -178.0, 50.0, c5, 0.35)
	motes(q, t, S, Cc, sh, false)

static func draw(p, t: float, o: Dictionary) -> void:
	_str_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 7)
	motes(q, t, S, Cc, shafts(t, S), true)

static func shafts(t: float, S) -> Array:
	for i in 512:
		var a := i / 512.0
		STR[i] = 0.5 + 0.5 * M.sin(a * 190.0 + M.sin((M.TAU * t) / D) * 2.0 + S) * M.sin(a * 77.0 - (M.TAU * t) / D + S * 2.0)
	var out := []
	for i in SHAFTS.size():
		var s: Dictionary = SHAFTS[i]
		out.append({
			c = s.c + s.sw * M.sin((M.TAU * t) / D + i * 1.3),
			h = s.h * (1.0 + 0.15 * M.sin((M.TAU * s.b * t) / D + i)),
			k = s.k * (0.72 + 0.28 * M.sin((M.TAU * s.b * t) / D + i * 2.1)),
		})
	return out

static func motes(q, t: float, S, Cc: Array, sh: Array, front: bool) -> void:
	var i0 := 0 if front else 50
	var i1 := 50 if front else 160
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	for i in range(i0, i1):
		var n1 := 1 + int(floor(RNG.rand(S, i, 1) * 2.0))
		var n2 := 1 + int(floor(RNG.rand(S, i, 2) * 2.0))
		var x: float = -170.0 + RNG.rand(S, i, 3) * 340.0 + (8.0 + RNG.rand(S, i, 4) * 14.0) * M.sin((M.TAU * n1 * t) / D + RNG.rand(S, i, 5) * M.TAU)
		var y: float = -170.0 + RNG.rand(S, i, 6) * 172.0 + (6.0 + RNG.rand(S, i, 7) * 10.0) * M.sin((M.TAU * n2 * t) / D + RNG.rand(S, i, 8) * M.TAU) + 4.0 * M.sin((M.TAU * 3.0 * t) / D + i)
		var e := light_at(x, y, sh)
		if e < 0.12:
			continue
		var big := front and RNG.rand(S, i, 9) < 0.5
		var k := minf(1.0, e)
		q.px(x, y, C.WHITE if k > 0.6 else (c5 if k > 0.3 else c4))
		if big and k > 0.5:
			q.px(x + 1.0, y, c4)
			q.px(x, y + 1.0, c4)
		q.glow(x, y, 6.0 if big else 4.0, c4, 0.4 * k)
