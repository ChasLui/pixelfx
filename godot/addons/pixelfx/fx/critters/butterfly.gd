const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Butterfly",
	desc = "An iridescent butterfly wanders a loop in bursts of quick wingbeats and open-winged glides, its veined, spotted wings shedding a twinkling trail of glowing dust.",
	tags = ["critter", "butterfly", "insect", "flying", "magic", "glow", "loop"],
	size = Vector2i(128, 88),
	origin = Vector2i(64, 44),
	duration = 3.2,
	loop = true,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#0b0f24", "#16224f", "#1f3f8a", "#2f74c8", "#4fb4f0", "#a0e6ff", "#ffffff"],
		spots = ["#3a1a08", "#c8641a", "#ffb43c", "#fff0b0"],
		seed = 1,
	},
}

const D := 3.2
const FORE := [[0.0, -1.0], [3.0, -6.0], [8.0, -11.0], [13.0, -12.5], [16.5, -10.5], [16.5, -6.0], [13.0, -1.5], [7.0, 1.0], [2.0, 1.5]]
const HIND := [[0.0, 1.0], [6.0, 1.5], [11.0, 4.0], [12.5, 8.5], [10.5, 12.5], [6.5, 13.5], [3.0, 11.0], [0.5, 6.0]]
const BURSTS := [[0.0, 0.95], [1.5, 2.55]]
const FSPOTS := [[13.2, -10.2], [15.2, -8.4], [14.6, -5.6], [11.6, -11.4]]

static var GRID = null

static func flapping(t: float) -> bool:
	for b in BURSTS:
		if t >= b[0] and t < b[1]:
			return true
	return false

static func fold(t0: float) -> float:
	var t: float = LIB.js_wrap(t0, D)
	for b in BURSTS:
		if t >= b[0] and t < b[1]:
			var n := M.jround((b[1] - b[0]) * 6.3)
			var ph: float = ((t - b[0]) / (b[1] - b[0])) * n
			return 0.14 + 0.86 * (0.5 + 0.5 * M.cos(ph * M.TAU))
	return 1.0

static func at(t0: float) -> Dictionary:
	var t: float = LIB.js_wrap(t0, D)
	var a: float = (t / D) * M.TAU
	var lift := 0.0
	for b in BURSTS:
		lift += -3.0 * M.sin(PI * M.clamp((t - b[0]) / (b[1] - b[0])))
	return { x = 30.0 * M.sin(a) + 6.0 * M.sin(3.0 * a), y = 12.0 * M.sin(2.0 * a + 0.4) + lift, vx = M.cos(a) }

static func in_poly(pts: Array, x: float, y: float) -> bool:
	var inside := false
	var j := pts.size() - 1
	for i in pts.size():
		var xi: float = pts[i][0]
		var yi: float = pts[i][1]
		var xj: float = pts[j][0]
		var yj: float = pts[j][1]
		if (yi > y) != (yj > y) and x < ((xj - xi) * (y - yi)) / (yj - yi) + xi:
			inside = not inside
		j = i
	return inside

static func edge_dist(pts: Array, x: float, y: float) -> float:
	var m := INF
	var j := pts.size() - 1
	for i in pts.size():
		var ax: float = pts[j][0]
		var ay: float = pts[j][1]
		var bx: float = pts[i][0]
		var by: float = pts[i][1]
		var dx := bx - ax
		var dy := by - ay
		var L2 := dx * dx + dy * dy
		if L2 == 0.0:
			L2 = 1.0
		var u: float = M.clamp(((x - ax) * dx + (y - ay) * dy) / L2)
		var px := ax + dx * u - x
		var py := ay + dy * u - y
		m = minf(m, sqrt(px * px + py * py))
		j = i
	return m

static func wing_color(PAL: Array, Sp: Array, hind: bool, u: float, v: float) -> int:
	var pts: Array = HIND if hind else FORE
	var e: float = edge_dist(pts, u, v)
	var r: float = sqrt(u * u + v * v)
	var ang: float = M.atan2(v, u)
	if e < 1.0:
		return PAL[0]
	if not hind:
		if u + v * -0.45 > 14.2 or (r > 12.5 and v < -4.0):
			for s in FSPOTS:
				if sqrt((u - s[0]) * (u - s[0]) + (v - s[1]) * (v - s[1])) < 0.9:
					return PAL[6]
			return PAL[0]
	else:
		if e < 2.0 and r > 8.0:
			return PAL[5] if M.sin(ang * 10.0) > 0.5 else PAL[1]
		var dd: float = sqrt((u - 7.6) * (u - 7.6) + (v - 9.4) * (v - 9.4))
		if dd < 0.7:
			return PAL[6]
		if dd < 1.4:
			return PAL[0]
		if dd < 2.2:
			return Sp[2]
	for va in ([0.5, 1.0, 1.45] if hind else [-1.2, -0.75, -0.3]):
		if absf(ang - va) * r < 0.45 and r > 3.5:
			return PAL[1]
	if r < 3.0:
		return PAL[2]
	if r < 6.0:
		return PAL[3]
	if not hind and e < 2.4 and v < -3.0:
		return PAL[5]
	return PAL[4]

static func paint(g, PAL: Array, Sp: Array, w: float, t: float) -> void:
	g.clear()
	var nat = LIB.FX.native()
	if nat != null:
		nat.critters_butterfly_wings(g.c, g.a, g.tag, LIB._pi32(PAL), LIB._pi32(Sp), PackedInt32Array([g.x0, g.y0, g.w, g.h]), PackedFloat64Array([w]))
	else:
		for s in [-1.0, 1.0]:
			for hind in [true, false]:
				var pts: Array = HIND if hind else FORE
				g.shade(-20.0, -15.0, 20.0, 16.0, func(x: float, y: float, _out):
					if sign(x + 0.001) != s:
						return 0
					var u: float = (absf(x) - 1.0) / w
					var v: float = y
					if u < 0.0 or not in_poly(pts, u, v):
						return 0
					var col: int = wing_color(PAL, Sp, hind, u, v)
					if w < 0.5 and col != PAL[0]:
						col = C.mix(col, PAL[1], (0.5 - w) * 1.6)
					return col)
	g.ellipse(0.0, 0.5, 1.6, 2.6, func(nx: float, ny: float) -> int: return PAL[3] if nx + ny < -0.4 else PAL[1])
	var y := 3
	while y < 10:
		g.set_px(-1.0, float(y), PAL[2] if y < 6 else PAL[1])
		if y < 8:
			g.set_px(0.0, float(y), PAL[1])
		y += 1
	g.set_px(-1.0, -3.0, PAL[3])
	g.set_px(0.0, -3.0, PAL[2])
	g.set_px(-1.0, -4.0, PAL[2])
	g.set_px(0.0, -4.0, PAL[1])
	for s in [-1.0, 1.0]:
		var tip := [s * 4.0 - (0.0 if s > 0.0 else 1.0), -9.5]
		g.line(0.0 if s > 0.0 else -1.0, -5.0, tip[0], tip[1], PAL[2])
		g.set_px(tip[0], tip[1], PAL[6])
	g.outline(PAL[0])

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-22, -20, 44, 40)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var Sp: Array = C.fit(o.spots, 4)
	var S := at(t)
	var w := fold(t)
	FLY.cycle(t, D, 56, o.seed * 7 + 1, func(r) -> float: return r.range(1.0, 1.8), func(age: float, L: float, r, i: int) -> void:
		var born: float = LIB.js_wrap(t - age, D)
		var B := at(born)
		var k: float = age / L
		if not flapping(born) and r.chance(0.45):
			return
		var x: float = B.x + r.range(-9.0, 9.0) + M.sin(age * 3.0 + i) * 1.5
		var y: float = B.y + r.range(-4.0, 8.0) + 7.0 * age + 3.0 * age * age
		var tw: float = 0.5 + 0.5 * M.sin(age * 11.0 + i * 2.1)
		var a: float = minf(1.0, k * 8.0) * (1.0 - k)
		var col: int = PAL[6] if tw > 0.7 else (Sp[2] if r.chance(0.3) else PAL[5])
		p.dot(x, y, col, a * 1.2)
		p.glow(x, y, 6.0, PAL[4], 0.5 * a * tw)
		if i % 9 == 0 and tw > 0.85 and k < 0.5:
			SIM.sparkle(p, x, y, 2.0, PAL[6], PAL[5], 0.3 * a))
	var g = GRID
	paint(g, PAL, Sp, w, t)
	g.draw(p, 1.0, S.x, S.y)
	p.glow(S.x, S.y, 38.0, PAL[4], 0.16 + 0.14 * w)
	p.glow(S.x, S.y, 12.0, PAL[5], 0.12 + 0.1 * w)
