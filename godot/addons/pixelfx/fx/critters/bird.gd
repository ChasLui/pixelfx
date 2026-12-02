const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Bird",
	desc = "A songbird flies in place: bursts of wingbeats that lift its body on each downstroke, a glide on spread wings, its tail fanning, a loose feather drifting away.",
	tags = ["critter", "bird", "flying", "animal", "loop"],
	size = Vector2i(112, 80),
	origin = Vector2i(56, 40),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#0a0e1e", "#18244a", "#24407a", "#3466aa", "#5a94d4", "#9cc8f0", "#eaf6ff"],
		breast = ["#4a1a0e", "#a8441c", "#e8783a", "#ffb070"],
		seed = 1,
	},
}

const D := 2.4
static var BEAK: int = C.hex("#f0b030")
static var BEAKD: int = C.hex("#a86a18")

const POSE := {
	up = [[0.0, 0.0], [-1.0, -8.0], [-5.0, -15.0], [-8.0, -13.5], [-10.5, -10.5], [-11.0, -7.0], [-9.0, -3.0], [-6.0, 1.0]],
	mid = [[0.0, 0.0], [-3.0, -2.5], [-9.0, -2.5], [-10.5, -0.5], [-10.0, 1.2], [-8.5, 2.0], [-7.0, 2.2], [-5.0, 2.0]],
	down = [[0.0, 0.0], [-1.0, 6.0], [-3.5, 12.0], [-6.0, 11.0], [-7.5, 8.5], [-8.0, 6.0], [-7.0, 3.0], [-5.0, 2.0]],
	fold = [[0.0, 0.0], [-3.0, -4.0], [-10.0, -5.5], [-11.0, -4.0], [-10.0, -2.5], [-8.5, -1.0], [-7.0, 0.5], [-5.0, 1.5]],
	glide = [[0.0, 0.0], [-2.0, -5.0], [-7.0, -10.0], [-10.0, -9.0], [-12.0, -6.5], [-11.5, -3.5], [-9.0, -1.0], [-6.0, 1.0]],
}

const FLAPS := 4
const GLIDE := 1.5
const SH := [1.0, -2.0]

static var GRID = null

static func mix_pose(a: Array, b: Array, u: float) -> Array:
	var out := []
	for i in a.size():
		out.append([M.lerp(a[i][0], b[i][0], u), M.lerp(a[i][1], b[i][1], u)])
	return out

static func wing(t0: float) -> Dictionary:
	var t: float = LIB.js_wrap(t0, D)
	if t < GLIDE:
		var u: float = fmod((t / GLIDE) * FLAPS, 1.0)
		if u < 0.4:
			var k: float = M.ease("inOutSine", u / 0.4)
			var pts: Array = mix_pose(POSE.up, POSE.mid, k * 2.0) if k < 0.5 else mix_pose(POSE.mid, POSE.down, k * 2.0 - 1.0)
			return { pts = pts, down = true, u = u }
		var k2: float = M.ease("inOutSine", (u - 0.4) / 0.6)
		var pts2: Array = mix_pose(POSE.down, POSE.fold, k2 * 2.0) if k2 < 0.5 else mix_pose(POSE.fold, POSE.up, k2 * 2.0 - 1.0)
		return { pts = pts2, down = false, u = u }
	var g: float = (t - GLIDE) / (D - GLIDE)
	var into: float = M.smooth(0.0, 0.15, g)
	var out: float = M.smooth(0.85, 1.0, g)
	return { pts = mix_pose(mix_pose(POSE.up, POSE.glide, into), POSE.up, out), down = false, u = 0.0 }

static func lift(t0: float) -> float:
	var t: float = LIB.js_wrap(t0, D)
	var y := 0.0
	for k in 6:
		if wing(t - k * 0.02).down:
			y -= 0.45
	if t >= GLIDE:
		y += 2.2 * M.sin(PI * ((t - GLIDE) / (D - GLIDE)))
	return y + 1.2

static func wing_pts(w: Dictionary, far: bool) -> Array:
	var out := []
	for p in w.pts:
		out.append([SH[0] + p[0] - (1.0 if far else 0.0), SH[1] + p[1] * (0.85 if far else 1.0) - (1.0 if far else 0.0)])
	return out

static func paint(g, PAL: Array, Br: Array, t: float, w: Dictionary) -> void:
	g.clear()
	g.poly(wing_pts(w, true), PAL[1])
	var tf: float = 0.25 + 0.35 * M.sin((t / D) * M.TAU * 2.0)
	for i in 3:
		var a: float = PI + (i - 1) * tf * 0.5 + 0.1
		var L: float = 9.0 - abs(i - 1)
		g.poly([[-7.0, -2.4], [-7.0 + M.cos(a) * L, -1.0 + M.sin(a) * L - 1.2], [-7.0 + M.cos(a) * L, -1.0 + M.sin(a) * L + 1.2], [-7.0, 0.6]], PAL[3] if i == 0 else PAL[2])
	var in_body := func(x: float, y: float) -> bool:
		return M.pow((x + 1.0) / 8.5, 2.0) + M.pow(y / 5.2, 2.0) <= 1.0 or M.pow(x - 6.5, 2.0) + M.pow(y + 3.0, 2.0) <= M.pow(4.6, 2.0)
	g.shade(-10.0, -9.0, 12.0, 6.0, func(x: float, y: float, _out):
		if not in_body.call(x, y):
			return 0
		var top: bool = not in_body.call(x, y - 2.2)
		var under: bool = not in_body.call(x + 0.5, y + 1.6)
		if y > -0.5 and x > -2.5:
			return Br[1] if under else (Br[3] if x > 3.0 and y < 2.0 else Br[2])
		if y > 1.5:
			return PAL[4] if under else PAL[5]
		return (PAL[5] if x > 2.0 else PAL[4]) if top else (PAL[4] if y < -3.5 and x > 3.0 else PAL[3]))
	g.poly([[10.5, -4.5], [14.5, -3.0], [10.5, -2.0]], func(_x: float, y: float) -> int: return BEAK if y < -3.0 else BEAKD)
	g.set_px(8.0, -4.0, PAL[0])
	g.set_px(8.0, -5.0, PAL[6])
	g.set_px(9.0, -4.0, PAL[0])
	g.line(5.0, -7.0, 9.0, -6.5, PAL[2])
	var wp := wing_pts(w, false)
	var edge := func(x: float, y: float) -> float:
		var m := INF
		for i in range(1, 3):
			var ax: float = wp[i - 1][0]
			var ay: float = wp[i - 1][1]
			var bx: float = wp[i][0]
			var by: float = wp[i][1]
			var dx := bx - ax
			var dy := by - ay
			var L2 := dx * dx + dy * dy
			if L2 == 0.0:
				L2 = 1.0
			var u: float = M.clamp(((x - ax) * dx + (y - ay) * dy) / L2)
			var ex := ax + dx * u - x
			var ey := ay + dy * u - y
			m = minf(m, sqrt(ex * ex + ey * ey))
		return m
	g.poly(wp, func(x: float, y: float) -> int:
		var d: float = edge.call(x, y)
		return PAL[5] if d < 1.2 else (PAL[4] if d < 3.0 else PAL[3]))
	for i in range(3, 7):
		g.line(wp[1][0], wp[1][1], M.lerp(wp[1][0], wp[i][0], 0.92), M.lerp(wp[1][1], wp[i][1], 0.92), PAL[2])
	g.outline(PAL[0])

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-26, -26, 52, 46)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var Br: Array = C.fit(o.breast, 4)
	var w := wing(t)
	var y := lift(t)
	var g = GRID
	if w.down and w.u > 0.1:
		var s: float = t - 0.05
		var ws := wing(s)
		g.clear()
		g.poly(wing_pts(ws, false), PAL[6])
		g.a.fill(0.42)
		g.draw(p, 1.0, 0.0, M.jround(lift(s)))
	paint(g, PAL, Br, t, w)
	g.draw(p, 1.0, 0.0, M.jround(y))
	var fa: float = LIB.js_wrap(t - 0.45, D)
	if fa < 1.8:
		var fx: float = -6.0 - 14.0 * fa - 3.0 * M.sin(fa * 5.0)
		var fy: float = 4.0 + 9.0 * fa + 1.5 * M.cos(fa * 5.0) * fa
		var rock: float = M.sin(fa * 5.0) * 0.8
		var a: float = minf(1.0, (1.8 - fa) * 2.0)
		for i in range(-2, 3):
			p.dot(fx + i * M.cos(rock), fy + i * M.sin(rock) * 0.8, PAL[5] if i < 0 else PAL[4], a)
		p.dot(fx + 2.6 * M.cos(rock), fy + 2.6 * M.sin(rock) * 0.8, PAL[3], a)
	p.glow(2.0, y - 6.0, 16.0, PAL[5], 0.12)
