const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Slime",
	desc = "A glossy slime hops in place: it squashes to wind up, stretches into the jump, rounds out in the air, splats down flinging droplets that creep back, then wobbles and blinks.",
	tags = ["critter", "slime", "monster", "hop", "goo", "loop"],
	size = Vector2i(112, 88),
	origin = Vector2i(56, 72),
	duration = 1.8,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#061412", "#0b2f2b", "#12594a", "#1f8f4f", "#47c752", "#a6f06a", "#f0ffd2"], hop = 24, seed = 1 },
}

const D := 1.8
const T_SQ := 0.5
const T_UP := 0.84
const T_LIFT := 0.9
const T_LAND := 1.44
const SNAP := 0.965
const W0 := 30.0
const H0 := 22.0
const VC := 0.4
const G := 640.0
const NDROP := 12
const POP := 0.4
const DRIPS := [[1.02, -4.0], [1.18, 3.0]]

static var GRID = null

static func pose(t: float, hop: float) -> Dictionary:
	var age: float = LIB.js_wrap(t - T_LAND, D)
	var s := 0.0
	var by := 0.0
	var lean := 0.0
	var rnd := 0.1
	var q := -1.0
	if t >= T_LIFT and t < T_LAND:
		q = (t - T_LIFT) / (T_LAND - T_LIFT)
		by = -hop * 4.0 * q * (1.0 - q)
		s = LIB.curve(q, [[0.0, 0.36], [0.4, 0.02], [0.55, -0.05], [0.85, 0.08], [1.0, 0.16]])
		rnd = 0.1 + 0.8 * M.smooth(0.0, 0.16, q) * (1.0 - M.smooth(0.86, 1.0, q))
	elif t >= T_UP and t < T_LIFT:
		s = M.lerp(-0.3, 0.36, M.ease("outCubic", M.seg(t, T_UP, T_LIFT)))
	elif t >= T_SQ and t < T_UP:
		var u: float = M.seg(t, T_SQ, T_UP)
		s = -0.3 * M.ease("inOutSine", u) + 0.018 * M.sin(t * M.TAU * 16.0) * M.smooth(0.55, 1.0, u)
	else:
		s = -0.46 if age < 0.06 else -0.46 * LIB.spring(age - 0.06, 2.1, 4.6)
		lean = 0.07 * M.exp(-age * 4.0) * M.sin(age * M.TAU * 1.9)
		if t < T_SQ:
			s += 0.02 * M.sin((t / T_SQ) * M.TAU)
	return { s = s, by = by, lean = lean, rnd = rnd, q = q, age = age, W = W0 / sqrt(1.0 + s), H = H0 * (1.0 + s) }

static func half_w(v: float, P: Dictionary) -> float:
	if v < 0.0 or v > 1.0:
		return -1.0
	if v >= VC:
		var q: float = (v - VC) / (1.0 - VC)
		return (P.W / 2.0) * sqrt(1.0 - q * q)
	var q2: float = (VC - v) / VC
	var hb: float = v * P.H
	var rc := 3.0
	var hw: float = (P.W / 2.0) * sqrt(maxf(0.0, 1.0 - P.rnd * q2 * q2))
	if hb < rc:
		hw -= rc - sqrt(rc * rc - M.pow(rc - hb, 2.0))
	return hw

static func inside(P: Dictionary, x: float, y: float) -> bool:
	var v: float = (P.by - 1.0 - y) / P.H
	var hw: float = half_w(v, P)
	return hw >= 0.0 and absf(x - P.lean * v * P.H) <= hw

static func body(g, PAL: Array, P: Dictionary) -> void:
	g.clear()
	var nat = LIB.FX.native()
	if nat != null:
		nat.critters_slime_body(g.c, g.a, g.tag, LIB._pi32(PAL), PackedInt32Array([g.x0, g.y0, g.w, g.h]), PackedFloat64Array([P.by, P.lean, P.rnd, P.W, P.H]))
		return
	var yb: float = P.by - 1.0
	var half: float = P.W / 2.0 + 3.0
	var cx: float = P.lean * 0.45 * P.H
	var cy: float = yb - P.H * 0.5
	var lx: float = cx - P.W * 0.24
	var ly: float = cy - P.H * 0.36
	var lit := func(x: float, y: float, k: float) -> bool: return inside(P, lx + (x - lx) / k, ly + (y - ly) / k)
	g.shade(-half, yb - P.H - 1.0, half, yb, func(x: float, y: float, out):
		if not inside(P, x, y):
			return 0
		out.t = 1
		out.a = 0.92
		var i: int = 5 if lit.call(x, y, 0.42) else (4 if lit.call(x, y, 0.7) else 3)
		var v: float = (yb - y) / P.H
		if v < 0.3 and inside(P, x, y + 1.4):
			i = 5 if not inside(P, x, y + 2.4) else (4 if v < 0.2 else i)
		if not inside(P, x + 2.0, y + 2.4):
			i = 2
			out.a = 1.0
		var ang: float = M.atan2(y - cy, (x - cx) * (P.H / P.W))
		if not inside(P, x - 1.6, y - 1.6) and inside(P, x - 0.7, y - 0.7) and ang > -2.75 and ang < -1.55:
			i = 6 if ang > -2.45 and ang < -1.8 else 5
			out.a = 1.0
		if i == 2 and inside(P, x + 1.0, y + 1.2) and not inside(P, x + 2.0, y + 2.4) and ang > 0.3 and ang < 1.5:
			i = 4
		return PAL[i])
	var hx := int(M.jround(cx - P.W * 0.27))
	var hy := int(M.jround(cy - P.H * 0.14))
	if inside(P, hx - 1.0, hy) and inside(P, hx + 1.0, hy + 1.0):
		g.set_px(hx, hy, PAL[6])
		g.set_px(hx, hy + 1.0, PAL[5])

static func face(g, PAL: Array, P: Dictionary, t: float) -> void:
	var yb: float = P.by - 1.0
	var ev := 0.47
	var ey := int(M.jround(yb - P.H * ev))
	var ex := maxi(3, int(M.jround(P.W * 0.16)))
	var xc := int(M.jround(P.lean * ev * P.H))
	var air: bool = P.q >= 0.0
	var shut: bool = P.age < 0.16 and not air
	var blink: bool = t > 0.22 and t < 0.29
	var wind: float = M.seg(t, T_SQ, T_UP) if (t >= T_SQ and t < T_LIFT) else 0.0
	var look := 0
	if air:
		look = -1 if P.q < 0.45 else (1 if P.q > 0.7 else 0)
	var eh: int = int(M.clamp(M.jround(4.0 * (1.0 + P.s * 0.8) - wind * 2.0 + (1.0 if air and P.q < 0.6 else 0.0)), 1.0, 5.0))
	for side in [-1.0, 1.0]:
		var x: float = xc + side * ex - (1.0 if side > 0.0 else 0.0)
		if shut:
			var a := 0.0 if side < 0.0 else 1.0
			var b := 1.0 - a
			g.set_px(x + a, ey - 1.0, PAL[0])
			g.set_px(x + b, ey, PAL[0])
			g.set_px(x + a, ey + 1.0, PAL[0])
			continue
		if blink:
			g.set_px(x, ey + 1.0, PAL[0])
			g.set_px(x + 1.0, ey + 1.0, PAL[0])
			continue
		var top: float = ey + 2.0 - eh + look
		for k in eh:
			g.set_px(x, top + k, PAL[0])
			g.set_px(x + 1.0, top + k, PAL[0])
		g.set_px(x + (1.0 if look > 0 else 0.0), top + (1.0 if look > 0 else 0.0), PAL[6])
		if eh >= 4:
			g.set_px(x + 1.0, top + eh - 1.0, PAL[2])
	var my := int(M.jround(yb - P.H * 0.31))
	if air and P.q < 0.75:
		g.set_px(xc, my, PAL[0])
		g.set_px(xc - 1.0, my, PAL[0])
		g.set_px(xc, my + 1.0, PAL[1])
		g.set_px(xc - 1.0, my + 1.0, PAL[1])
	elif not shut:
		g.set_px(xc, my, PAL[1])
		g.set_px(xc - 1.0, my, PAL[1])

static func bubble_in(g, PAL: Array, P: Dictionary, t: float) -> void:
	if t > POP:
		return
	var v: float = M.lerp(0.18, 0.86, M.ease("inQuad", t / POP))
	var hw: float = half_w(v, P)
	var x: float = P.lean * v * P.H - hw * M.lerp(0.35, 0.05, t / POP)
	var y: float = P.by - 1.0 - v * P.H
	g.set_px(x, y, PAL[6])
	g.set_px(x + 1.0, y, PAL[5])
	g.set_px(x, y + 1.0, PAL[5])
	g.set_px(x + 1.0, y + 1.0, PAL[4])

static func droplet(i: int, o: Dictionary, age: float) -> Dictionary:
	var r = RNG.rng(o.seed, i, 7)
	var a: float = -PI / 2.0 + r.range(-1.2, 1.2)
	var sp: float = r.range(60.0, 118.0)
	var size: int = 1 if r.chance(0.35) else (2 if r.chance(0.7) else 3)
	var fa: float = a + PI / 2.0
	var x0: float = M.sin(fa) * 21.0
	var y0: float = -1.0 - M.cos(fa) * 12.5
	var f := LIB.toss(x0, y0, M.cos(a) * sp * 0.75, M.sin(a) * sp, age, G, -1.0)
	f.size = size
	if f.landed:
		var home: float = sign(f.lx if f.lx != 0.0 else 1.0) * (W0 / 2.0 - 2.0)
		var dur: float = minf(0.55, 0.22 + absf(f.lx - home) / 60.0)
		var u: float = M.seg(age - f.at - 0.14, 0.0, dur)
		f.x = M.lerp(f.lx, home, M.ease("inOutSine", u))
		f.k = 1.0 - u
		f.gone = u >= 1.0
		f.splat = M.clamp(1.0 - (age - f.at) / 0.14)
	return f

static func puddle_r(t: float, P: Dictionary) -> float:
	if P.q >= 0.0:
		return (W0 / sqrt(1.36) / 2.0 + 3.0) * (1.0 - 0.22 * P.q)
	return P.W / 2.0 + 3.0 + 9.0 * M.exp(-P.age * 5.0) * (1.0 - M.exp(-P.age * 40.0)) * (1.0 if (t >= T_LAND or t < T_SQ) else 0.0)

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-30, -64, 60, 66)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var P := pose(t, o.hop)
	var yb: float = P.by - 1.0
	var age: float = P.age
	var g = GRID
	body(g, PAL, P)
	face(g, PAL, P, t)
	bubble_in(g, PAL, P, t)
	var nat_o = LIB.FX.native()
	if nat_o != null:
		nat_o.critters_slime_outline(g.c, g.a, g.tag, PackedInt32Array([g.x0, g.y0, g.w, g.h, int(PAL[0]), int(PAL[1])]), yb - P.H * 0.5)
	else:
		g.outline(func(_x: float, _y: float, nx: int, ny: int) -> int: return PAL[1] if ny < 0 and nx <= 0 and _y < yb - P.H * 0.5 else PAL[0])
	g.draw(p)
	if t >= POP and t < POP + 0.16:
		var k: float = (t - POP) / 0.16
		var x: float = P.lean * P.H - half_w(0.86, P) * 0.05
		var y: float = yb - P.H - 0.5
		var a := 0.0
		while a < M.TAU:
			p.dot(x + M.cos(a) * (1.0 + k * 3.0), y + M.sin(a) * (1.0 + k * 3.0) * 0.7, PAL[6], 1.2 - k)
			a += 0.6
		for s in [-1.0, 1.0]:
			p.dot(x + s * (1.0 + k * 4.0), y - 1.0 - k * 6.0 + k * k * 4.0, PAL[5], 1.3 - k)
		p.glow(x, y, 6.0, PAL[5], 0.4 * (1.0 - k))
	for i in NDROP:
		var f := droplet(i, o, age)
		if f.landed or inside(P, f.x, f.y):
			continue
		var sv: float = sqrt(f.vx * f.vx + f.vy * f.vy)
		if sv == 0.0:
			sv = 1.0
		var ux: float = f.vx / sv
		var uy: float = f.vy / sv
		var L: float = minf(2.5, sv / 50.0)
		p.line(f.x - ux * L, f.y - uy * L, f.x, f.y, PAL[3])
		if f.size >= 2:
			p.px(f.x - 1.0, f.y, PAL[4])
			p.px(f.x - 1.0, f.y + 1.0, PAL[3])
			p.px(f.x, f.y + 1.0, PAL[2])
		if f.size >= 3:
			p.px(f.x + 1.0, f.y, PAL[3])
			p.px(f.x - 1.0, f.y - 1.0, PAL[4])
			p.px(f.x, f.y - 1.0, PAL[5])
		p.px(f.x, f.y, PAL[6] if f.size >= 2 else PAL[5])
		p.glow(f.x, f.y, 5.0 + f.size, PAL[4], 0.32)
	FLY.cycle(t, D, 7, o.seed * 13 + 1, func(r) -> float: return r.range(1.2, 1.8), func(ag: float, L: float, r, i: int) -> void:
		var k: float = ag / L
		var x: float = r.range(-24.0, 24.0) + M.sin(ag * 2.1 + i * 1.7) * 3.0
		var y: float = -2.0 - r.range(9.0, 17.0) * ag - 5.0 * ag * ag
		var a: float = minf(1.0, k * 4.0) * minf(1.0, (1.0 - k) * 2.5)
		var tw: float = 0.6 + 0.4 * M.sin(ag * 7.0 + i * 2.3)
		var big: bool = r.chance(0.35)
		p.dot(x, y, PAL[6] if tw > 0.8 else PAL[5], a)
		if big:
			p.dot(x + 1.0, y, PAL[5], a)
			p.dot(x, y + 1.0, PAL[4], a)
			p.dot(x + 1.0, y + 1.0, PAL[4], a * 0.6)
		p.glow(x, y, 9.0 if big else 6.0, PAL[5], (0.45 if big else 0.32) * a * tw))
	for drip in DRIPS:
		var a2: float = LIB.js_wrap(t - drip[0], D)
		if a2 > 0.6:
			continue
		var P0 := pose(drip[0], o.hop)
		var f := LIB.toss(drip[1], P0.by - 0.5, 0.0, 12.0, a2, G, -1.0)
		if not f.landed:
			p.px(drip[1], f.y, PAL[5])
			p.px(drip[1], f.y - 1.0, PAL[4])
			p.glow(drip[1], f.y, 4.0, PAL[4], 0.3)
		elif a2 - f.at < 0.14:
			var k2: float = (a2 - f.at) / 0.14
			for s2 in [-1.0, 1.0]:
				p.dot(drip[1] + s2 * (1.0 + k2 * 3.0), -2.0 - k2 * 3.0 + k2 * k2 * 3.0, PAL[5], 1.2 - k2)
	if P.q > 0.4 and P.q < 0.64:
		var k: float = M.sin(PI * M.seg(P.q, 0.4, 0.64))
		SIM.sparkle(p, P.lean * 0.8 * P.H - P.W * 0.21, yb - P.H * 0.8, 1.0 + 2.5 * k, PAL[6], PAL[5], 0.5 * k)
	var cx: float = P.lean * P.H * 0.4
	var cy: float = yb - P.H * 0.45
	var near: float = M.clamp(1.0 + P.by / (o.hop * 1.1))
	var R := puddle_r(t, P)
	var br: float = 0.9 + 0.1 * M.sin((t / D) * M.TAU * 2.0)
	p.glow(cx * 0.5, -14.0, 64.0, PAL[3], 0.3 * br)
	p.glow(cx, cy, 30.0 + P.W * 0.3, PAL[4], 0.2)
	p.glow(cx, cy + 3.0, 14.0, PAL[5], 0.16)
	p.glow(0.0, -2.0, R * 1.3 + 6.0, PAL[4], 0.12 + 0.08 * near)
	if t >= T_LAND or t < T_SQ:
		p.glow(0.0, -3.0, 40.0, PAL[5], 0.42 * M.exp(-age * 9.0))

static func draw_back(p, time: float, o: Dictionary) -> void:
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var P := pose(t, o.hop)
	var age: float = P.age
	var R := puddle_r(t, P)
	var hp: float = minf(2.4, 0.9 + R * 0.06)
	var px := int(floor(-R))
	var xend := int(ceil(R))
	while px <= xend:
		var d: float = absf(px + 0.5) / R
		if d <= 1.0:
			var top := -1 - int(M.jround(sqrt(1.0 - d * d) * hp))
			var y := top
			while y <= 0:
				var col: int = PAL[5] if y == top else (PAL[2] if y == 0 else PAL[4])
				if d > 0.88:
					col = PAL[4] if y == top else PAL[3]
				if y == top and d < 0.88:
					var n: float = LIB.lnoise(t, D, 7.0, px * 0.18, 3.0) + LIB.lnoise(t, D, 4.0, px * 0.07, 4.0) * 0.6
					if n > 0.55:
						col = PAL[6]
				elif y == top + 1 and d < 0.8 and LIB.lnoise(t, D, 3.0, px * 0.12, 5.0) > 0.3:
					col = PAL[5]
				p.px(px, y, col)
				y += 1
			if d > 0.96:
				p.px(px, top - 1.0, PAL[1])
		px += 1
	FLY.cycle(t, D, 4, o.seed * 17 + 3, func(r) -> float: return r.range(0.45, 0.75), func(ag: float, L: float, r, _i: int) -> void:
		var x: float = r.range(-0.85, 0.85) * R
		var k: float = ag / L
		var rb: float = r.range(1.4, 2.6) * (0.3 + 0.7 * M.ease("outCubic", minf(1.0, k * 1.25)))
		if absf(x) < P.W / 2.0 + 1.0 and P.q < 0.0:
			return
		var sy: float = -1.0 - M.jround(sqrt(maxf(0.0, 1.0 - M.pow(x / R, 2.0))) * hp)
		if k < 0.85:
			var y := int(floor(sy - rb))
			while y <= int(sy):
				var xx := int(floor(x - rb - 1.0))
				var xxend := int(ceil(x + rb + 1.0))
				while xx <= xxend:
					var dx: float = xx + 0.5 - x
					var dy: float = y + 0.5 - sy
					var dd: float = sqrt(dx * dx + dy * dy)
					if dd <= rb + 0.5:
						if dd > rb - 0.7:
							p.px(xx, y, PAL[6] if dx < 0.0 and dy < -rb * 0.3 else PAL[4])
						else:
							p.blend(xx, y, PAL[5], 0.3)
					xx += 1
				y += 1
			p.glow(x, sy - rb * 0.5, rb * 2.0 + 3.0, PAL[5], 0.2)
		else:
			var q: float = (k - 0.85) / 0.15
			for e in [[1.0, 0.0], [-1.0, 0.0], [0.6, -0.7], [-0.6, -0.7], [0.0, -1.0]]:
				p.dot(x + e[0] * (2.0 + 3.0 * q), sy + e[1] * (2.0 + 3.0 * q), PAL[6], 1.2 - q))
	for i in NDROP:
		var f := droplet(i, o, age)
		if not f.landed or f.gone:
			continue
		var x := int(M.jround(f.x))
		var w: int = f.size + (1 if f.splat > 0.0 else 0)
		for j in w:
			p.px(x - (w >> 1) + j, -1.0, PAL[5] if j == 0 else PAL[4])
		if f.size >= 2 and f.splat <= 0.0:
			p.px(x, -2.0, PAL[5])
			p.px(x - 1.0, -2.0, PAL[4])
		p.px(x, 0.0, PAL[3])
		var dir: float = sign(f.lx - f.x)
		var j2 := 1
		while j2 < int(minf(8.0, absf(f.lx - f.x))):
			p.dot(x + dir * j2, 0.0, PAL[2], 0.7 - j2 * 0.08)
			j2 += 1
		p.glow(x, -1.0, 5.0, PAL[4], 0.25 * f.k + 0.1)
	if t >= T_LIFT and t < SNAP:
		var bot: float = P.by - 1.0
		var u: float = (t - T_LIFT) / (SNAP - T_LIFT)
		var y := int(floor(bot))
		while y < 0:
			var m: float = M.sin(((y - bot) / -bot) * PI)
			p.px(-1.0, y, PAL[4])
			if m * u < 0.45:
				p.px(0.0, y, PAL[3])
			y += 1
	elif t >= SNAP and t < SNAP + 0.3:
		var a2: float = t - SNAP
		var ys: float = pose(SNAP, o.hop).by - 1.0
		var f := LIB.toss(-1.0, ys * 0.45, 0.0, 0.0, a2, G * 1.3, -2.0)
		if not f.landed:
			p.px(-1.0, f.y, PAL[5])
			p.px(-1.0, f.y - 1.0, PAL[3])
		var nub: float = 3.0 * (1.0 - a2 / 0.12)
		var j := 0.0
		while j < nub:
			p.px(-1.0, P.by + j, PAL[3] if j == 0.0 else PAL[4])
			j += 1.0
