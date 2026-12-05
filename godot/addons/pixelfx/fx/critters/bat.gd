const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Bat",
	desc = "A bat flaps in four snappy wing frames along a figure-eight, its body lifting on each downbeat, moonlight on its wing bones, red eyes glowing and glinting.",
	tags = ["critter", "bat", "night", "flying", "spooky", "loop"],
	size = Vector2i(112, 80),
	origin = Vector2i(56, 40),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "sky",
	options = { palette = ["#0c0912", "#1f1629", "#382645", "#5b3f66", "#866089", "#b88fb0", "#e8cfe0"], eyes = ["#8a1020", "#ff3b30", "#ffb04a", "#fff0c0"], seed = 1 },
}

const D := 2.4
const FLAPS := 6

const FRAMES := [
	{ arm = -58.0, al = 8.0, f = [-112.0, -76.0, -38.0], fl = [9.0, 11.0, 9.0], lift = 1.0 },
	{ arm = -18.0, al = 9.0, f = [-40.0, -12.0, 16.0], fl = [10.0, 11.0, 9.0], lift = 0.0 },
	{ arm = 28.0, al = 8.0, f = [50.0, 72.0, 94.0], fl = [9.0, 10.0, 8.0], lift = -2.0 },
	{ arm = -42.0, al = 6.0, f = [-66.0, -38.0, -10.0], fl = [7.0, 8.0, 6.0], lift = -1.0 },
]

static var GRID = null

static func rad(d: float) -> float:
	return (d * PI) / 180.0

static func at(t: float) -> Dictionary:
	var a: float = (t / D) * M.TAU
	return { x = 22.0 * M.sin(a), y = 7.0 * M.sin(2.0 * a), vx = M.cos(a) }

static func frame_at(t: float) -> int:
	return int(floor(LIB.js_wrap((t / D) * FLAPS, 1.0) * 4.0)) % 4

static func wing_pts(F: Dictionary, s: float) -> Dictionary:
	var sh := [s * 2.5, -2.0]
	var ar: float = rad(F.arm)
	var wr := [sh[0] + s * M.cos(ar) * F.al, sh[1] + M.sin(ar) * F.al]
	var tips := []
	for i in 3:
		var rr: float = rad(F.f[i])
		tips.append([wr[0] + s * M.cos(rr) * F.fl[i], wr[1] + M.sin(rr) * F.fl[i]])
	var pull := func(a: Array, b: Array, k: float) -> Array:
		return [M.lerp((a[0] + b[0]) / 2.0, wr[0], k), M.lerp((a[1] + b[1]) / 2.0, wr[1], k)]
	var hip := [s * 2.0, 3.5]
	return { sh = sh, wr = wr, tips = tips, hip = hip, poly = [sh, wr, tips[0], pull.call(tips[0], tips[1], 0.22), tips[1], pull.call(tips[1], tips[2], 0.22), tips[2], pull.call(tips[2], hip, 0.38), hip] }

static func paint(g, PAL: Array, E: Array, F: Dictionary, t: float, recolor := false) -> void:
	g.clear()
	var nat = LIB.FX.native()
	if nat != null:
		nat.critters_bat_paint(g.c, g.a, g.tag, LIB._pi32(PAL), LIB._pi32(E), PackedInt32Array([g.x0, g.y0, g.w, g.h, 1 if recolor else 0]), PackedFloat64Array([F.arm, F.al, F.f[0], F.f[1], F.f[2], F.fl[0], F.fl[1], F.fl[2]]))
		return
	for s in [-1.0, 1.0]:
		var w := wing_pts(F, s)
		var lead := func(x: float, y: float) -> float:
			var ax: float = w.wr[0]
			var ay: float = w.wr[1]
			var bx: float = w.tips[0][0]
			var by: float = w.tips[0][1]
			var dx := bx - ax
			var dy := by - ay
			var L := sqrt(dx * dx + dy * dy)
			if L == 0.0:
				L = 1.0
			return absf(((x - ax) * dy - (y - ay) * dx) / L)
		g.poly(w.poly, func(x: float, y: float) -> int:
			var near: float = sqrt((x - w.sh[0]) * (x - w.sh[0]) + (y - w.sh[1]) * (y - w.sh[1]))
			if lead.call(x, y) < 1.2 and F.arm < 20.0:
				return PAL[3]
			return PAL[1] if near < 4.5 else PAL[2])
		g.line(w.sh[0], w.sh[1], w.wr[0], w.wr[1], PAL[4])
		for tip in w.tips:
			g.line(w.wr[0], w.wr[1], tip[0], tip[1], func(u: float) -> int: return PAL[4] if u < 0.6 else PAL[3])
		g.set_px(w.wr[0], w.wr[1] - 1.0, PAL[5])
	g.ellipse(0.0, 0.5, 3.8, 4.8, func(nx: float, ny: float) -> int:
		if nx * -0.6 + ny * -0.8 > 0.45:
			return PAL[4]
		if nx * 0.6 + ny * 0.8 > 0.55:
			return PAL[2]
		if ny > 0.1 and absf(nx) < 0.5:
			return PAL[4]
		return PAL[3])
	for s in [-1.0, 1.0]:
		g.poly([[s * 0.6, -3.5], [s * 3.6, -9.5], [s * 3.8, -3.0]], PAL[4] if s < 0.0 else PAL[3])
		g.line(s * 2.6, -4.0, s * 3.2, -7.5, PAL[5])
	g.set_px(-2.0, -1.0, E[1])
	g.set_px(1.0, -1.0, E[1])
	g.set_px(-1.0, 0.0, PAL[1])
	g.set_px(0.0, 0.0, PAL[1])
	g.set_px(-1.0, 1.0, PAL[6])
	g.set_px(0.0, 1.0, PAL[6])
	g.set_px(-2.0, 5.0, PAL[3])
	g.set_px(1.0, 5.0, PAL[3])
	g.outline(PAL[0])

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-24, -22, 48, 40)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var E: Array = C.fit(o.eyes, 4)
	var S := at(t)
	var fi := frame_at(t)
	var F: Dictionary = FRAMES[fi]
	var X := int(M.jround(S.x))
	var Y := int(M.jround(S.y + F.lift))
	for k in range(2, 17):
		var A := at(t - (k - 1) * 0.022)
		var B2 := at(t - k * 0.022)
		var u: float = 1.0 - k / 17.0
		for ex in [-1.5, 1.5]:
			p.glow_line(A.x + ex, A.y - 0.5, B2.x + ex, B2.y - 0.5, 2.6, E[1], 0.16 * u)
	FLY.cycle(t, D, 9, o.seed * 11 + 1, D, func(age: float, L: float, r, i: int) -> void:
		var x: float = r.range(-50.0, 50.0) + M.sin(age * 1.1 + r.next() * 6.0) * 3.0
		var y: float = r.range(-34.0, 34.0) + age * r.range(-2.0, 3.0)
		var tw: float = M.sin(age * 2.6 + r.next() * 6.0)
		var a: float = minf(1.0, minf(age * 2.0, (L - age) * 2.0)) * (0.4 + 0.5 * tw)
		p.dot(x, y, PAL[6] if tw > 0.7 else PAL[5], a)
		if tw > 0.5:
			p.glow(x, y, 3.0, PAL[5], 0.2 * a))
	var g = GRID
	if fi == 2:
		if LIB.FX.native() != null:
			paint(g, PAL, E, FRAMES[1], t, true)
		else:
			paint(g, PAL, E, FRAMES[1], t)
			g.recolor(func(_x: float, _y: float, c, _a, _tg): return C.mix(c, PAL[4], 0.35))
			g.a.fill(0.35)
		g.draw(p, 1.0, X, Y - FRAMES[1].lift + F.lift)
	paint(g, PAL, E, F, t)
	g.draw(p, 1.0, X, Y)
	p.glow(X - 3.0, Y - 6.0, 10.0, PAL[5], 0.12)
	for ex in [-1.5, 1.5]:
		p.glow(X + ex, Y - 0.5, 7.0, E[1], 0.6)
		p.glow(X + ex, Y - 0.5, 2.5, E[2], 0.5)
	p.glow(X, Y, 22.0, E[0], 0.25)
	for g0 in [0.3, 1.5]:
		var k: float = LIB.js_wrap(t - g0, D) / 0.24
		if k < 1.0:
			SIM.sparkle(p, X - 2.0, Y - 1.0, 1.0 + 2.5 * M.sin(PI * k), E[3], E[2], 0.4 * M.sin(PI * k))
