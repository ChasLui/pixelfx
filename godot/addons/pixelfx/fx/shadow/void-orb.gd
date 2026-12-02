extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Void orb",
	desc = "A black orb hangs in the air, a pale rim crawling round it; a dark vortex winds into it, motes and streaks are pulled in, and light bends round its edge.",
	tags = ["shadow", "void", "orb", "vortex", "dark", "magic", "loop"],
	size = Vector2i(168, 160),
	origin = Vector2i(84, 150),
	duration = 3.2,
	loop = true,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, seed = 5 },
}

const Y := -62.0
const R := 12.0
const VR := 48.0
const GAP := R + 9.0
const E := R + 4.5
const D := 3.2
const ARMS := 3.0
const K := 7.0
const WIND := (M.TAU * 2.0) / D
const GULPS := [0.2, 0.68]

const SOURCES := [
	{ cx = 0.0, cy = 0.0, rho = 6.0, n = 1, ph = 0.0, s = 2.6, sy = 0.75 },
	{ cx = 1.0, cy = -1.0, rho = 8.0, n = -1, ph = 2.2, s = 2.0, sy = 0.6 },
	{ cx = 18.0, cy = -6.0, rho = 24.0, n = 1, ph = 0.4, s = 2.4, sy = 0.7 },
	{ cx = -26.0, cy = 10.0, rho = 30.0, n = 1, ph = 2.6, s = 2.0, sy = 0.55 },
	{ cx = 8.0, cy = 22.0, rho = 20.0, n = 2, ph = 4.1, s = 1.6, sy = 0.8 },
	{ cx = -12.0, cy = -26.0, rho = 34.0, n = 1, ph = 5.3, s = 1.8, sy = 0.6 },
	{ cx = 34.0, cy = 18.0, rho = 16.0, n = 2, ph = 1.2, s = 1.4, sy = 0.9 },
]

static var TAB = null

static func wrapd(x: float) -> float:
	return x - floor(x)

static func gulp(t: float) -> float:
	var s := 0.0
	for g in GULPS:
		var q: float = ((wrapd(t / D - g + 0.5) - 0.5) * D) / 0.07
		s += M.exp(-(q * q))
	return s

static func tables() -> Dictionary:
	if TAB != null:
		return TAB
	var n: int = int(VR) * 2
	var rr := PackedFloat64Array()
	var th := PackedFloat64Array()
	var ln := PackedFloat64Array()
	var nz := PackedFloat64Array()
	rr.resize(n * n)
	th.resize(n * n)
	ln.resize(n * n)
	nz.resize(n * n)
	for j in n:
		for i in n:
			var x: float = i - VR + 0.5
			var y: float = j - VR + 0.5
			var k: int = j * n + i
			var a: float = M.atan2(y, x)
			var d: float = sqrt(x * x + y * y)
			var l: float = M.log(maxf(1.0, d))
			rr[k] = d
			th[k] = a
			ln[k] = l
			nz[k] = M.fbm(M.cos(a) * 2.5 + l * 2.4, M.sin(a) * 2.5 + l * 2.4, 17, 3)
	TAB = { n = n, r = rr, th = th, ln = ln, nz = nz }
	return TAB

static func vortex(p, pal: Array, t: float, g: float) -> void:
	var T: Dictionary = tables()
	var n: int = T.n
	var wf: float = (M.TAU * 12.0) / D
	for j in n:
		for i in n:
			var k: int = j * n + i
			var r: float = T.r[k]
			if r < GAP or r > VR:
				continue
			var env: float = M.smooth(VR, VR * 0.42, r) * M.smooth(GAP, GAP + 4.0, r)
			var ph: float = ARMS * T.th[k] + K * T.ln[k] + WIND * t + T.nz[k] * 2.6
			var cs: float = M.cos(ph)
			var A: float = (0.5 + 0.5 * cs) * env * (1.0 + 0.4 * g)
			if A < 0.16:
				continue
			var x: float = i - VR + 0.5
			var y: float = Y + j - VR + 0.5
			var hot: float = 1.0 - M.smooth(GAP, GAP + 16.0, r)
			var fil: float = M.cos(12.0 * T.th[k] + 28.0 * T.ln[k] + wf * t + T.nz[k] * 1.6)
			var dash: float = M.cos(9.0 * T.ln[k] * 2.2 + 2.2 * T.th[k] + wf * 0.75 * t)
			if fil > 0.86 and A > 0.3 and dash > -0.55:
				var c: int = pal[7] if hot > 0.6 else (pal[6] if ((hot > 0.25 or fil > 0.97) and dash > 0.0) else pal[5])
				p.px(x, y, c)
				p.light(x, y, c, 0.1 + 0.2 * hot)
				continue
			if A > 0.36 and A < 0.46 and M.sin(ph) > 0.0:
				p.px(x, y, pal[6] if hot > 0.4 else pal[4])
				continue
			p.blend(x, y, pal[3] if A > 0.6 else pal[2], minf(0.75, (A - 0.16) * 1.4))

static func lensing(p, pal: Array, t: float, g: float) -> void:
	var a := 0.0
	var st: float = 0.7 / E
	while a < M.TAU:
		var f: float = 0.5 + 0.5 * M.cos(5.0 * a - (M.TAU * 2.0 * t) / D) + 0.5 * g
		p.px(M.cos(a) * E, Y + M.sin(a) * E, pal[5] if f > 0.85 else (pal[4] if f > 0.45 else pal[3]))
		a += st
	for s in SOURCES:
		var q: float = (M.TAU * s.n * t) / D + s.ph
		var sx: float = s.cx + s.rho * M.cos(q)
		var sy: float = s.cy + s.rho * M.sin(q) * s.sy
		var b: float = maxf(0.3, sqrt(sx * sx + sy * sy))
		var al: float = M.atan2(sy, sx)
		var root: float = sqrt(b * b + 4.0 * E * E)
		var images := [[(b + root) / 2.0, al, 1.0], [(root - b) / 2.0, al + PI, 0.55]]
		for img in images:
			var r: float = img[0]
			if r < R + 1.5:
				continue
			var mag: float = (r / b) * img[2]
			var hw: float = minf(PI, (s.s * 1.6) / (2.0 * b))
			var step: float = 0.6 / r
			var a2: float = img[1] - hw
			while a2 <= img[1] + hw + 1e-6:
				var u: float = absf(a2 - img[1]) / hw if hw > 0.0 else 0.0
				var x: float = M.cos(a2) * r
				var y: float = Y + M.sin(a2) * r
				p.dot(x, y, C.WHITE if (u < 0.3 and mag > 0.8) else (pal[7] if u < 0.65 else pal[5]), minf(1.0, mag * 1.4) * (1.15 - u))
				if mag > 1.2 and u < 0.6:
					p.dot(x + M.cos(a2), y + M.sin(a2), pal[6], 0.8)
				a2 += step
			p.glow(M.cos(img[1]) * r, Y + M.sin(img[1]) * r, 4.0 + minf(10.0, hw * r), pal[6], minf(0.5, 0.18 * mag))

static func orb(p, pal: Array, t: float, g: float) -> void:
	p.shade(-R - 1.0, Y - R - 1.0, R + 1.0, Y + R + 1.0, func(x: float, y: float, out) -> void:
		var dx: float = x
		var dy: float = y - Y
		var d: float = sqrt(dx * dx + dy * dy)
		if d > R + 0.5:
			return
		var a: float = M.atan2(dy, dx)
		if d > R - 0.6:
			var f: float = 0.5 * M.cos(3.0 * a - (M.TAU * 2.0 * t) / D) + 0.3 * M.cos(7.0 * a + (M.TAU * 3.0 * t) / D + 1.0) + 0.25 * M.cos(13.0 * a - (M.TAU * 5.0 * t) / D + 2.0) + g
			out.c = C.WHITE if f > 0.5 else (pal[6] if f > 0.05 else (pal[5] if f > -0.4 else pal[4]))
			return
		if R - d < 1.4 and M.cos(a - 0.8) > 0.6:
			out.c = pal[2]
			return
		if M.pow(dx + R * 0.42, 2.0) + M.pow(dy + R * 0.45, 2.0) < 1.6:
			out.c = pal[3]
			return
		out.c = pal[0])

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var g: float = gulp(t)
	p.glow(0, -1, 52, C8[4], 0.22 + 0.1 * g)
	vortex(p, C8, t, g)
	lensing(p, C8, t, g)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var g: float = gulp(t)
	var S = o.seed
	FLY.cycle(t, D, 14, S + 2, func(r) -> float: return r.range(1.6, 2.4), func(age: float, L: float, r, _i: int) -> void:
		var x0: float = r.range(-44, 44)
		var u: float = M.pow(age / L, 1.7)
		var side: float = sign(x0)
		if side == 0.0:
			side = 1.0
		var ea: float = PI / 2.0 + side * r.range(0.3, 1)
		var ex: float = M.cos(ea) * R
		var ey: float = Y + M.sin(ea) * R
		var mx: float = x0 * 0.2
		var my: float = -18.0 - r.range(0, 12)
		var x: float = (1.0 - u) * (1.0 - u) * x0 + 2.0 * (1.0 - u) * u * mx + u * u * ex
		var y: float = (1.0 - u) * (1.0 - u) * -1.0 + 2.0 * (1.0 - u) * u * my + u * u * ey
		if age < 0.5:
			p.disc(x0, -1.5, 2.0 + age * 6.0, C8[3], 0.4 * (1.0 - age / 0.5))
		p.dot(x, y, C8[7] if u > 0.6 else (C8[6] if u > 0.25 else C8[5]), minf(1.0, age * 4.0))
		if u > 0.3:
			p.glow(x, y, 3, C8[5], 0.25))
	FLY.cycle(t, D, 30, S, func(r) -> float: return r.range(1.1, 1.8), func(age: float, L: float, r, _i: int) -> void:
		var th0: float = r.range(0, M.TAU)
		if M.sin(th0) > 0.75:
			th0 = -th0
		var r0: float = r.range(30, 64)
		var sw: float = r.range(1.4, 2.6)
		var col = r.pick([C.WHITE, C8[7], C8[6], C8[6], C8[5]])
		var pos := func(aa: float) -> Array:
			var u: float = M.clamp(aa / L)
			var kk: float = M.pow(u, 1.8)
			var rr: float = R + 1.0 + (r0 - R - 1.0) * (1.0 - kk)
			var th: float = th0 - sw * (kk + 0.5 * u)
			return [M.cos(th) * rr, Y + M.sin(th) * rr, rr]
		var pq: Array = pos.call(age)
		var tq: Array = pos.call(age - 0.05)
		var x: float = pq[0]
		var y: float = pq[1]
		var rr2: float = pq[2]
		var a: float = minf(1.0, age * 5.0)
		if rr2 < R + 3.0:
			p.px(x, y, C.WHITE)
			p.glow(x, y, 5, C8[6], 0.5)
			return
		p.line(tq[0], tq[1], (tq[0] + x) / 2.0, (tq[1] + y) / 2.0, C8[4], a * 0.8)
		p.line((tq[0] + x) / 2.0, (tq[1] + y) / 2.0, x, y, col, a)
		p.glow(x, y, 3, col, 0.3 * a))
	FLY.cycle(t, D, 9, S + 1, 0.42, func(age: float, L: float, r, _i: int) -> void:
		var th: float = r.range(0, M.TAU)
		if M.sin(th) > 0.45:
			th = -th
		var r0: float = r.range(56, 74)
		var u: float = age / L
		var k: float = (M.exp(3.0 * u) - 1.0) / (M.exp(3.0) - 1.0)
		var rr: float = r0 - (r0 - R - 1.0) * k
		var ln: float = 2.0 + 10.0 * k
		var ca: float = M.cos(th)
		var sa: float = M.sin(th)
		var d := 0.0
		while d <= ln:
			p.dot(ca * (rr + d), Y + sa * (rr + d), C.WHITE if d < 1.0 else (C8[6] if d < ln * 0.5 else C8[4]), 1.0 if d < ln * 0.5 else 1.2 - d / ln)
			d += 0.5
		p.glow(ca * rr, Y + sa * rr, 4, C8[6], 0.4))
	for gp in GULPS:
		var u: float = wrapd(t / D - gp) / (0.4 / D)
		if u >= 1.0:
			continue
		var rr: float = R + 2.0 + (VR - R) * (1.0 - M.ease("inQuad", u))
		LIB.ring_fast(p, 0, Y, rr, 1, C8[4], 0.35 * (1.0 - u))
		LIB.ring_light(p, 0, Y, rr, 4, C8[5], 0.3 * (1.0 - u))
	orb(p, C8, t, g)
	LIB.halo(p, 0, Y, R - 0.5, R + 7.0, C8[6], 0.6 + 0.3 * g)
	LIB.halo(p, 0, Y, R - 0.5, R + 46.0, C8[4], 0.38 + 0.15 * g)
	LIB.unlight(p, -R, Y - R, R, Y + R, func(x: float, y: float) -> bool: return x * x + M.pow(y - Y, 2.0) < M.pow(R - 0.6, 2.0))
