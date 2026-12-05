const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Eyeball",
	desc = "A bloodshot eyeball floats in its fleshy lids: its glowing iris snaps from one look to the next, it blinks, and its nerve sways behind it as it bobs.",
	tags = ["critter", "eyeball", "eye", "monster", "spooky", "float", "loop"],
	size = Vector2i(96, 108),
	origin = Vector2i(48, 100),
	duration = 3.2,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#2a1420", "#6a3040", "#b07078", "#dcbcb4", "#f4e9de", "#ffffff"],
		flesh = ["#1e0c16", "#4a1a2c", "#7c2c40", "#b04a58", "#e07a80"],
		iris = ["#0c2a14", "#1f6a2a", "#3fae3a", "#9be05a", "#e8ffb0"],
		hover = 48,
		seed = 1,
	},
}

const D := 3.2
const R := 13.0
const LOOKS := [[0.0, 0.0, 0.0], [0.55, 4.2, -1.2], [1.15, -4.4, 0.8], [1.95, 1.2, 3.4], [2.5, -2.0, -3.4], [3.0, 0.0, 0.0]]

static var VEIN: int = C.hex("#c42a3a")
static var GRID = null
static var NERVE = null

static func look(t: float) -> Array:
	var i := LOOKS.size() - 1
	while i > 0 and t < LOOKS[i][0]:
		i -= 1
	var t0: float = LOOKS[i][0]
	var x1: float = LOOKS[i][1]
	var y1: float = LOOKS[i][2]
	var prev: Array = LOOKS[(i + LOOKS.size() - 1) % LOOKS.size()]
	var x0: float = prev[1]
	var y0: float = prev[2]
	var u: float = M.ease("outBack", M.clamp((t - t0) / 0.08), 2.2)
	return [M.lerp(x0, x1, u), M.lerp(y0, y1, u)]

static func lid(t: float) -> float:
	return M.sin(PI * ((t - 1.74) / 0.18)) if (t > 1.74 and t < 1.92) else 0.0

static func at(t: float, hover: float) -> Dictionary:
	var a: float = (t / D) * M.TAU
	return { x = 1.5 * M.sin(a), y = -hover - 3.0 * M.sin(2.0 * a + 0.4) }

static func veins(seed) -> Array:
	var out := []
	var r = RNG.rng(seed, 77)
	for i in 7:
		var a: float = (i / 7.0) * M.TAU + r.range(-0.3, 0.3)
		var d: float = R - 0.5
		var pts := [[M.cos(a) * d, M.sin(a) * d]]
		for k in 4:
			a += r.range(-0.35, 0.35)
			d -= r.range(1.2, 2.1)
			pts.append([M.cos(a) * d, M.sin(a) * d])
		out.append(pts)
	return out

static func paint(g, PAL: Array, Fl: Array, I: Array, t: float, seed) -> void:
	g.clear()
	var lk := look(t)
	var lx: float = lk[0]
	var ly: float = lk[1]
	var L := lid(t)
	var V := veins(seed)
	var lit := func(x: float, y: float, k: float) -> bool:
		var dx := -4.0 + (x + 4.0) / k
		var dy := -4.5 + (y + 4.5) / k
		return sqrt(dx * dx + dy * dy) <= R
	g.shade(-R, -R, R, R, func(x: float, y: float, _out):
		var d := sqrt(x * x + y * y)
		if d > R:
			return 0
		if not (sqrt((x + 2.0) * (x + 2.0) + (y + 2.2) * (y + 2.2)) <= R):
			return PAL[2]
		return PAL[5] if lit.call(x, y, 0.5) else (PAL[4] if lit.call(x, y, 0.8) else PAL[3]))
	for pts in V:
		var sh := []
		for pt in pts:
			var q: float = sqrt(pt[0] * pt[0] + pt[1] * pt[1])
			sh.append([pt[0] + lx * 0.35 * (1.0 - q / R), pt[1] + ly * 0.35 * (1.0 - q / R)])
		for k in range(1, sh.size()):
			g.line(sh[k - 1][0], sh[k - 1][1], sh[k][0], sh[k][1], VEIN if k < 2 else C.mix(VEIN, PAL[3], 0.45))
	var fx: float = 1.0 - 0.32 * M.pow(absf(lx) / R, 1.4) * 3.0
	var fy: float = 1.0 - 0.32 * M.pow(absf(ly) / R, 1.4) * 3.0
	var ir := 6.4
	var pr: float = 2.0 + 0.4 * M.sin((t / D) * M.TAU * 2.0)
	var lxx := lx
	var lyy := ly
	g.shade(lx - ir - 1.0, ly - ir - 1.0, lx + ir + 1.0, ly + ir + 1.0, func(x: float, y: float, _out):
		var dx: float = (x - lxx) / (ir * fx)
		var dy: float = (y - lyy) / (ir * fy)
		var d := sqrt(dx * dx + dy * dy)
		if d > 1.0 or sqrt(x * x + y * y) > R - 0.5:
			return 0
		var pd: float = sqrt(((x - lxx) / fx) * ((x - lxx) / fx) + ((y - lyy) / fy) * ((y - lyy) / fy))
		if pd < pr:
			return PAL[0]
		if d > 0.86:
			return I[0]
		var ang := M.atan2(dy, dx)
		var streak: bool = M.sin(ang * 9.0 + d * 4.0) > 0.5
		if d < 0.5:
			return I[4] if streak else I[3]
		if d < 0.7:
			return I[3] if streak else I[2]
		return I[2] if streak else I[1])
	if L < 0.5:
		g.set_px(-4.0, -5.0, PAL[5])
		g.set_px(-3.0, -5.0, PAL[5])
		g.set_px(-4.0, -4.0, PAL[5])
		g.set_px(1.0, -2.0, PAL[5])
	var up: float = M.lerp(-R + 3.0, R * 0.42, L)
	var dn: float = M.lerp(R - 2.2, R * 0.42, L)
	var flit := func(x: float, y: float, k: float) -> bool:
		var dx := -4.0 + (x + 4.0) / k
		var dy := -5.0 + (y + 5.0) / k
		return sqrt(dx * dx + dy * dy) <= R + 0.6
	g.shade(-R - 1.0, -R - 1.0, R + 1.0, R + 1.0, func(x: float, y: float, _out):
		var d := sqrt(x * x + y * y)
		if d > R + 0.6:
			return 0
		var ue: float = up + 1.8 * (x / R) * (x / R)
		var de: float = dn - 1.4 * (x / R) * (x / R)
		var tone: int
		if not (sqrt((x + 2.0) * (x + 2.0) + (y + 2.2) * (y + 2.2)) <= R + 0.6):
			tone = Fl[1]
		elif flit.call(x, y, 0.55):
			tone = Fl[4]
		elif flit.call(x, y, 0.85):
			tone = Fl[3]
		else:
			tone = Fl[2]
		if y < ue:
			return Fl[0] if y > ue - 1.2 else tone
		if y > de:
			return Fl[0] if y < de + 1.1 else (Fl[3] if tone == Fl[4] else tone)
		return 0)
	g.outline(PAL[0])

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-18, -18, 36, 38)
		NERVE = LIB.Grid.new(-20, -70, 40, 64)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 6)
	var Fl: Array = C.fit(o.flesh, 5)
	var I: Array = C.fit(o.iris, 5)
	var S := at(t, o.hover)
	var ng = NERVE.clear()
	var g = GRID
	var lk := look(t)
	var lx: float = lk[0]
	var ly: float = lk[1]
	var nat = LIB.FX.native()
	if nat != null:
		g.clear()
		var V := veins(o.seed)
		var vxy := PackedFloat64Array()
		vxy.resize(70)
		for vi in 7:
			var pts: Array = V[vi]
			for k in 5:
				vxy[(vi * 5 + k) * 2] = pts[k][0]
				vxy[(vi * 5 + k) * 2 + 1] = pts[k][1]
		nat.critters_eyeball_paint(g.c, g.a, g.tag, ng.c, ng.a, ng.tag, LIB._pi32(PAL), LIB._pi32(Fl), LIB._pi32(I), vxy, PackedInt32Array([g.x0, g.y0, g.w, g.h, ng.x0, ng.y0, ng.w, ng.h, VEIN]), PackedFloat64Array([lx, ly, lid(t), t, float(o.hover)]))
		ng.draw(p)
		g.draw(p, 1.0, S.x, S.y)
	else:
		var s := 0.0
		while s <= 20.0:
			var B := at(t - s * 0.035, o.hover)
			var sw: float = 2.6 * M.pow(s / 20.0, 1.3) * M.sin((t / D) * M.TAU * 2.0 - s * 0.16)
			var r: float = M.lerp(2.0, 0.6, s / 20.0)
			var cx: float = B.x + 1.0 + sw
			var cy: float = B.y + R - 2.0 + s
			var ccx := cx
			var ccy := cy
			var cr := r
			ng.shade(cx - r - 1.0, cy - 1.0, cx + r + 1.0, cy + 1.0, func(x: float, y: float, _out):
				var v: float = (x - ccx) / maxf(0.6, cr)
				if absf(v) > 1.0 or absf(y - ccy) > 0.5:
					return 0
				return Fl[4] if v < -0.35 else (Fl[3] if v < 0.4 else Fl[2]))
			s += 0.5
		ng.outline(Fl[0])
		ng.draw(p)
		paint(g, PAL, Fl, I, t, o.seed)
		g.draw(p, 1.0, S.x, S.y)
	var snap := 0.0
	for L0 in LOOKS:
		var w: float = LIB.js_wrap(t - L0[0] + D / 2.0, D) - D / 2.0
		snap = maxf(snap, maxf(0.0, 1.0 - absf(w) / 0.2))
	var open := 1.0 - lid(t)
	p.glow(S.x + lx, S.y + ly, 15.0, I[3], (0.5 + 0.3 * snap) * open)
	p.glow(S.x + lx, S.y + ly, 5.0, I[4], 0.4 * open)
	p.glow(S.x, S.y, 50.0, I[1], 0.3)
	for i in 8:
		var sp: float = (1.0 if i % 2 else -1.0) * (1.0 if i % 3 else 2.0)
		var a0: float = (i * M.TAU) / 8.0
		var rr: float = 19.0 + (i % 3) * 2.0
		var prev = null
		var k := 5
		while k >= 0:
			var a: float = (t / D) * M.TAU * sp + a0 - sp * k * 0.035
			var z: float = M.sin(a)
			var x: float = S.x + M.cos(a) * rr
			var y: float = S.y + z * 5.0 - M.cos(a) * 3.0
			if z < 0.0 and sqrt((x - S.x) * (x - S.x) + (y - S.y) * (y - S.y)) < R + 1.0:
				prev = null
				k -= 1
				continue
			if prev != null and k > 0:
				p.line(prev[0], prev[1], x, y, I[2], 0.4 + (5 - k) * 0.12)
			if k == 0:
				p.px(x, y, I[4] if z > 0.0 else I[3])
				p.glow(x, y, 5.0, I[3], 0.45)
			prev = [x, y]
			k -= 1

static func draw_back(p, time: float, o: Dictionary) -> void:
	var t: float = LIB.shift(time, D, o.seed)
	var I: Array = C.fit(o.iris, 5)
	var S := at(t, o.hover)
	LIB.shadow(p, S.x, 0.0, 10.0, 1.5, C.hex("#0d0a12"), 0.5)
	var x := -26
	while x <= 26:
		p.glow(S.x + x, -1.0, 18.0, I[2], 0.15 * (1.0 - absf(x) / 34.0))
		x += 6
