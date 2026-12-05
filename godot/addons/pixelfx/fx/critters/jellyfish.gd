const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Jellyfish",
	desc = "A see-through jellyfish pulses: its bell squeezes to shove it up and relaxes as it sinks, frilled arms and long tentacles trailing, a glow inside, bubbles drifting by.",
	tags = ["critter", "jellyfish", "sea", "underwater", "glow", "swim", "loop"],
	size = Vector2i(96, 120),
	origin = Vector2i(48, 38),
	duration = 3.2,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#140b2b", "#2a1650", "#4b2386", "#7a3cb8", "#b066e0", "#e09cf5", "#ffd6ff", "#ffffff"],
		glow = ["#0b3550", "#1f7fa8", "#4fd2e8", "#b8fbff"],
		seed = 1,
	},
}

const D := 3.2
const BEAT := D / 2.0
const W0 := 32.0
const H0 := 18.0

static var GRID = null
static var ARMS = null

static func squeeze(u: float) -> float:
	if u < 0.16:
		return M.ease("outCubic", u / 0.16)
	if u < 0.22:
		return 1.0
	if u < 0.72:
		return M.lerp(1.0, -0.14, M.ease("inOutSine", (u - 0.22) / 0.5))
	return M.lerp(-0.14, 0.0, M.ease("inOutSine", (u - 0.72) / 0.28))

static func lift(u: float) -> float:
	return -6.0 * M.ease("outCubic", M.seg(u, 0.04, 0.42)) if u < 0.42 else -6.0 + 6.0 * M.ease("inOutSine", (u - 0.42) / 0.58)

static func bell(t0: float) -> Dictionary:
	var t: float = LIB.js_wrap(t0, D)
	var u: float = fmod(t, BEAT) / BEAT
	var c := squeeze(u)
	return { x = 2.0 * M.sin((t / D) * M.TAU), y = lift(u), c = c, W = W0 * (1.0 - 0.3 * c), H = H0 * (1.0 + 0.24 * c) }

static func half_w(h: float, B: Dictionary) -> float:
	if h > B.H:
		return -1.0
	var hw: float = (B.W / 2.0) * sqrt(maxf(0.0, 1.0 - M.pow(maxf(0.0, h) / B.H, 2.0)))
	if h < B.H * 0.3:
		hw -= B.c * 2.4 * (1.0 - h / (B.H * 0.3))
	return hw

static func scallop(dx: float, B: Dictionary) -> float:
	return 1.1 * maxf(0.0, M.sin((dx / (B.W / 2.0)) * PI * 4.0 + PI / 2.0))

static func draw_bell(p, PAL: Array, G: Array, B: Dictionary, t: float) -> void:
	var g = GRID.clear()
	var bx := int(M.jround(B.x))
	var by := int(M.jround(B.y))
	var pulse: float = 0.5 + 0.5 * B.c
	var nat = LIB.FX.native()
	if nat != null:
		var dd := PackedByteArray()
		dd.resize(g.w * g.h)
		nat.critters_jellyfish_bell(g.c, g.a, g.tag, dd, LIB._pi32(PAL), PackedInt32Array([g.x0, g.y0, g.w, g.h, bx, by]), PackedFloat64Array([B.x, B.y, B.c, B.W, B.H]))
		g.d = dd
	else:
		var inside := func(x: float, y: float) -> bool:
			var dx: float = x - B.x
			var h: float = B.y - y
			if h < -scallop(dx, B):
				return false
			var hw: float = half_w(maxf(0.0, h), B)
			return hw >= 0.0 and absf(dx) <= hw
		g.shade(-20.0, -26.0, 20.0, 3.0, func(x: float, y: float, out):
			var X: float = x + bx
			var Y: float = y + by
			if not inside.call(X, Y):
				return 0
			out.t = 1
			return PAL[3])
		g.depths(4)
		var iw: float = B.W * 0.36
		var ih: float = B.H * 0.66
		var lx: float = B.x - B.W * 0.22
		var ly: float = B.y - B.H * 0.78
		g.recolor(func(x: float, y: float, c, _a, tag):
			if tag != 1:
				return c
			var X: float = x + bx + 0.5
			var Y: float = y + by + 0.5
			var dp: int = g.depth(x, y)
			var dx: float = X - B.x
			var h: float = B.y - Y
			var v: float = h / B.H
			var i: int = g.idx(x, y)
			var col: int = PAL[3]
			var al: float = 0.26 + 0.2 * M.clamp(v)
			var ie: float = M.pow(dx / iw, 2.0) + M.pow(maxf(0.0, h) / ih, 2.0)
			if ie > 0.8 and ie < 1.12 and h > 0.5:
				col = PAL[4]
				al = 0.55
			if h < 1.0:
				col = PAL[5]
				al = 0.85
			if dp == 2:
				col = PAL[5] if v > 0.5 and dx < 0.0 else PAL[4]
				al = 0.75
			if dp == 1:
				col = PAL[6] if dx < 0.0 and v > 0.25 else PAL[5]
				al = 0.92
			var gx: float = X - lx
			var gy: float = Y - ly
			if dp == 2 and dx < -1.0 and v > 0.45 and gx * gx + gy * gy < 26.0:
				col = PAL[7]
				al = 1.0
			g.a[i] = al
			return col)
		for s in [-0.62, 0.62]:
			var h := 2.0
			while h < B.H - 2.0:
				var hw2: float = half_w(h, B)
				var x: float = B.x + s * hw2 * 0.9
				var y: float = B.y - h
				if g.depth(x - bx, y - by) >= 3:
					g.set_px(x - bx, y - by, PAL[4], 0.5)
				h += 1.0
		var cy: float = B.y - B.H * 0.42
		var rx: float = B.W * 0.2
		var ry: float = B.H * 0.2
		var y2 := int(floor(cy - ry))
		var yend := int(cy + ry)
		while y2 <= yend:
			var x2 := int(floor(B.x - rx))
			var xend := int(B.x + rx)
			while x2 <= xend:
				var d: float = M.pow((x2 + 0.5 - B.x) / rx, 2.0) + M.pow((y2 + 0.5 - cy) / ry, 2.0)
				if d <= 1.0 and g.depth(x2 - bx, y2 - by) >= 2:
					g.set_px(x2 - bx, y2 - by, PAL[6] if d < 0.3 else (PAL[5] if d < 0.65 else PAL[4]), 0.9 if d < 0.3 else 0.6)
				x2 += 1
			y2 += 1
		g.outline_ny(0, PAL[1], 0.9)
	g.draw(p, 1.0, bx, by)
	p.glow(B.x, B.y - B.H * 0.45, 30.0 + 6.0 * B.c, PAL[4], 0.22 + 0.12 * pulse)
	p.glow(B.x, B.y - B.H * 0.45, 11.0, PAL[6], 0.14 + 0.16 * pulse)
	for s in [-1.0, 1.0]:
		for q in [0.14, 0.42, 0.78]:
			var x: float = B.x + s * half_w(0.5, B) * q
			var y: float = B.y + 1.0
			var tw: float = 0.6 + 0.4 * M.sin((t / D) * M.TAU * 3.0 + q * 9.0 + s)
			p.px(x, y, G[3] if tw > 0.85 else G[2])
			p.glow(x, y, 4.0, G[2], 0.4 * tw)

static func strand(t: float, off: Callable, length: float, step: float, lag: float, sway: float, ph: float, pull: float) -> Array:
	var pts := []
	var B1 := bell(t)
	var o1: Array = off.call(B1)
	var s := 0.0
	while s <= length:
		var B := bell(t - s * lag)
		var relax: float = 1.0 - M.clamp(B.c)
		var ox: float = M.lerp(o1[0], off.call(B)[0], 0.4)
		var w: float = (0.3 + s * sway) * (0.55 + 0.65 * relax) * M.sin((t / D) * M.TAU * 2.0 - s * 0.11 + ph)
		pts.append([B.x + ox + w + ox * s * (0.009 * relax - 0.005 * pull * B.c), B.y + o1[1] + s * (0.88 + 0.05 * B.c)])
		s += step
	return pts

static func draw_tentacle(p, PAL: Array, G: Array, pts: Array, back: bool, t: float, i: int) -> void:
	var n := pts.size()
	for k in range(1, n):
		var u: float = float(k) / (n - 1)
		var x0: float = pts[k - 1][0]
		var y0: float = pts[k - 1][1]
		var x1: float = pts[k][0]
		var y1: float = pts[k][1]
		var col: int
		if back:
			col = PAL[3] if u < 0.3 else (PAL[2] if u < 0.7 else PAL[1])
		else:
			col = PAL[5] if u < 0.2 else (PAL[4] if u < 0.45 else (PAL[3] if u < 0.78 else PAL[2]))
		p.line(x0, y0, x1, y1, col)
	if back:
		return
	var k2 := 3
	while k2 < n:
		var tw: float = M.sin((t / D) * M.TAU * 2.0 - k2 * 0.5 + i * 1.7)
		if tw >= 0.3:
			var xy: Array = pts[k2]
			p.px(xy[0], xy[1], G[3] if tw > 0.8 else G[2])
			p.glow(xy[0], xy[1], 3.5, G[2], 0.35 * tw)
		k2 += 4

static func draw_arms(p, PAL: Array, list: Array, back: bool) -> void:
	var g = ARMS.clear()
	var nat = LIB.FX.native()
	if nat != null:
		var pal_i: PackedInt32Array = LIB._pi32(PAL)
		var back_i := 1 if back else 0
		for arm in list:
			if arm.back != back:
				continue
			var pts: Array = arm.pts
			var n := pts.size()
			if n < 2:
				continue
			var pxy := PackedFloat64Array()
			pxy.resize(n * 2)
			for k in n:
				pxy[k * 2] = pts[k][0]
				pxy[k * 2 + 1] = pts[k][1]
			nat.critters_jellyfish_arm(g.c, g.a, g.tag, pal_i, pxy, PackedInt32Array([g.x0, g.y0, g.w, g.h, n, back_i]))
		g.draw(p)
		return
	var a: float = 0.6 if back else 0.88
	for arm in list:
		if arm.back != back:
			continue
		var pts: Array = arm.pts
		var n := pts.size()
		var last_row := -1000000000
		for k in range(1, n):
			var x0: float = pts[k - 1][0]
			var y0: float = pts[k - 1][1]
			var x1: float = pts[k][0]
			var y1: float = pts[k][1]
			var m := maxi(1, int(ceil(absf(y1 - y0) * 2.0)))
			for j in m:
				var q: float = float(j) / m
				var x: float = M.lerp(x0, x1, q)
				var y: float = M.lerp(y0, y1, q)
				var u: float = (k - 1 + q) / (n - 1)
				var wd: float = M.lerp(2.2, 0.6, u)
				var ii := -int(ceil(wd))
				var iend := int(ceil(wd))
				while ii <= iend:
					if absf(ii) <= wd + 0.2:
						var col: int
						if ii < 0:
							col = PAL[6] if not back else PAL[4]
						elif ii > 0:
							col = PAL[4] if not back else PAL[2]
						else:
							col = PAL[5] if not back else PAL[3]
						g.set_px(x + ii, y, col, a)
					ii += 1
				var row := int(floor(y))
				if row != last_row and row % 3 == 0 and u < 0.85:
					var side: float = -wd - 1.2 if fmod(row / 3.0, 2.0) != 0.0 else wd + 1.2
					g.set_px(x + side, y, PAL[6] if not back else PAL[4], a)
				last_row = row
	g.draw(p)

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-22, -28, 44, 36)
		ARMS = LIB.Grid.new(-40, -40, 80, 100)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 8)
	var G: Array = C.fit(o.glow, 4)
	var B := bell(t)
	FLY.cycle(t, D, 16, o.seed * 5 + 1, D, func(age: float, L: float, r, _i: int) -> void:
		var x: float = r.range(-42.0, 42.0) + M.sin(age * 0.8 + r.next() * 6.0) * 3.0
		var y: float = r.range(-34.0, 66.0) + age * r.range(1.0, 4.0)
		var tw: float = M.sin(age * 2.2 + r.next() * 6.0)
		var a: float = minf(1.0, minf(age * 2.0, (L - age) * 2.0)) * (0.35 + 0.35 * tw)
		p.dot(x, y, G[2] if tw > 0.8 else PAL[3], a))
	var use_nat_strands: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0 and LIB.FX.native() != null
	var tents := []
	var arms := []
	var tspecs := PackedFloat64Array()
	var aspecs := PackedFloat64Array()
	if use_nat_strands:
		tspecs.resize(9 * 5)
		for i in 9:
			var r = RNG.rng(o.seed, i, 4)
			var q: float = -0.88 + (1.76 * i) / 8.0 + r.range(-0.05, 0.05)
			tspecs[i * 5] = q
			tspecs[i * 5 + 1] = r.range(36.0, 50.0)
			tspecs[i * 5 + 2] = r.range(0.0, M.TAU)
			tspecs[i * 5 + 3] = 1.0 if i % 2 == 1 else 0.0
			tspecs[i * 5 + 4] = float(i)
		aspecs.resize(4 * 5)
		var qs := [-0.32, -0.1, 0.12, 0.3]
		for i in 4:
			var r = RNG.rng(o.seed, i, 9)
			aspecs[i * 5] = qs[i]
			aspecs[i * 5 + 1] = r.range(20.0, 27.0)
			aspecs[i * 5 + 2] = r.range(0.0, M.TAU) + i
			aspecs[i * 5 + 3] = 1.0 if (i == 1 or i == 2) else 0.0
			aspecs[i * 5 + 4] = float(i)
	else:
		for i in 9:
			var r = RNG.rng(o.seed, i, 4)
			var q: float = -0.88 + (1.76 * i) / 8.0 + r.range(-0.05, 0.05)
			var back: bool = i % 2 == 1
			var qq := q
			tents.append({ back = back, i = i, pts = strand(t, func(b): return [qq * half_w(0.5, b), 0.5], r.range(36.0, 50.0), 1.5, 0.022, 0.065, r.range(0.0, M.TAU), 1.0) })
		for i in 4:
			var r = RNG.rng(o.seed, i, 9)
			var qs := [-0.32, -0.1, 0.12, 0.3]
			var back: bool = i == 1 or i == 2
			var qq: float = qs[i]
			arms.append({ back = back, pts = strand(t, func(b): return [qq * b.W * 0.5, -1.0], r.range(20.0, 27.0), 1.0, 0.03, 0.06, r.range(0.0, M.TAU) + i, 0.4) })
	for b in 2:
		var age: float = LIB.js_wrap(t - b * BEAT - 0.05, D)
		if age > 0.9:
			continue
		var B0 := bell(b * BEAT + 0.05)
		var e: float = M.ease("outCubic", age / 0.9)
		var k: float = 1.0 - age / 0.9
		var cx: float = B0.x
		var cy: float = B0.y + 3.0 + 14.0 * e
		var rx: float = B0.W * 0.32 + 9.0 * e
		var ry: float = 1.5 + 2.5 * e
		for j in 8:
			var a: float = (j / 8.0) * M.TAU + e * 0.8
			p.glow(cx + M.cos(a) * rx, cy + M.sin(a) * ry, 5.0 + 3.0 * e, PAL[5], 0.14 * k)
		for j in 7:
			var a: float = (j / 7.0) * M.TAU + e * 2.4 + b
			var x: float = cx + M.cos(a) * rx * 1.05
			var y: float = cy + M.sin(a) * ry * 1.4 - M.cos(a * 2.0) * 0.6
			if k < 0.15 and j % 2:
				continue
			p.dot(x, y, G[3] if M.sin(a) > 0.0 else G[2], minf(1.0, k * 2.5))
			p.glow(x, y, 3.0, G[2], 0.3 * k)
		for i in 4:
			var r = RNG.rng(o.seed, b, i, 13)
			var L: float = r.range(1.4, 2.2)
			var ag: float = LIB.js_wrap(t - b * BEAT - 0.08 - i * 0.04, D)
			if ag > L:
				continue
			var rad: float = r.range(0.6, 1.5)
			var sx: int = r.sign_r()
			var x: float = B0.x + sx * (B0.W * 0.4 + r.range(0.0, 4.0) + ag * r.range(4.0, 10.0))
			var y: float = B0.y + 2.0 - (14.0 + 10.0 * rad) * ag + 6.0 * M.exp(-ag * 4.0)
			if y < -33.0:
				continue
			LIB.bubble(p, x + M.sin(ag * 5.0 + i) * 0.8, y, rad, [G[3], G[3], G[2], G[1]], minf(1.0, minf(ag * 6.0, minf((L - ag) * 3.0, (y + 33.0) / 6.0))))
	if use_nat_strands:
		var nat_s = LIB.FX.native()
		var pal_i := LIB._pi32(PAL)
		var g_i := LIB._pi32(G)
		var pf_s := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t])
		var ag = ARMS
		nat_s.critters_jellyfish_strands(p.C, p.L, p._lx0, p._lx1, ag.c, ag.a, ag.tag, pal_i, g_i, tspecs, PackedInt32Array([p.w, p.h, p.ox, p.oy, ag.x0, ag.y0, ag.w, ag.h, 0, 9]), pf_s)
		ag.clear()
		nat_s.critters_jellyfish_strands(p.C, p.L, p._lx0, p._lx1, ag.c, ag.a, ag.tag, pal_i, g_i, aspecs, PackedInt32Array([p.w, p.h, p.ox, p.oy, ag.x0, ag.y0, ag.w, ag.h, 2, 4]), pf_s)
		ag.draw(p)
		draw_bell(p, PAL, G, B, t)
		ag.clear()
		nat_s.critters_jellyfish_strands(p.C, p.L, p._lx0, p._lx1, ag.c, ag.a, ag.tag, pal_i, g_i, aspecs, PackedInt32Array([p.w, p.h, p.ox, p.oy, ag.x0, ag.y0, ag.w, ag.h, 3, 4]), pf_s)
		ag.draw(p)
		var sp_t: int = nat_s.critters_jellyfish_strands(p.C, p.L, p._lx0, p._lx1, ag.c, ag.a, ag.tag, pal_i, g_i, tspecs, PackedInt32Array([p.w, p.h, p.ox, p.oy, ag.x0, ag.y0, ag.w, ag.h, 1, 9]), pf_s)
		if sp_t >= 0:
			var ly0_t := sp_t & 0xFFFF
			var ly1_t := sp_t >> 16
			if ly0_t < p.frame.light_y0:
				p.frame.light_y0 = ly0_t
			if ly1_t > p.frame.light_y1:
				p.frame.light_y1 = ly1_t
			p.frame.has_light = true
	else:
		for a in tents:
			if a.back:
				draw_tentacle(p, PAL, G, a.pts, true, t, a.i)
		draw_arms(p, PAL, arms, true)
		draw_bell(p, PAL, G, B, t)
		draw_arms(p, PAL, arms, false)
		for a in tents:
			if not a.back:
				draw_tentacle(p, PAL, G, a.pts, false, t, a.i)
	FLY.cycle(t, D, 7, o.seed * 5 + 2, func(r) -> float: return r.range(1.8, 3.0), func(age: float, L: float, r, _i: int) -> void:
		var rad: float = r.range(0.6, 1.4) if r.chance(0.6) else r.range(1.6, 2.6)
		var x0: float = r.range(-30.0, 30.0)
		var y0: float = r.range(10.0, 70.0)
		var v: float = 20.0 + 13.0 * rad
		var end: float = minf(L, (y0 + 30.0) / v)
		if age > end:
			return
		var ph: float = r.next() * M.TAU
		var x: float = x0 + M.sin(age * (4.0 + 2.0 / rad) + ph) * (0.6 + rad * 0.8)
		var y: float = y0 - v * age
		LIB.bubble(p, x, y, rad, [G[3], G[3], G[2], G[1]], minf(1.0, minf(age * 3.0, (end - age) * 3.0)), 0.1 * M.sin(age * 9.0 + ph)))
	p.glow(B.x, B.y + 6.0, 58.0, PAL[3], 0.14)
