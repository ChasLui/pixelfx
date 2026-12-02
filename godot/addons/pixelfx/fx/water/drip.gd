extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Drip",
	desc = "A bead swells under a wet stone tip and catches the light, pinches off, falls stretched by its speed and plinks into a puddle with a crown, a ring and a tiny rebound.",
	tags = ["water", "drip", "drop", "puddle", "cave", "ambient", "loop"],
	size = Vector2i(72, 88),
	origin = Vector2i(36, 78),
	duration = 1.6,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		height = 62,
		source = true,
		seed = 1,
	},
}

const D := 1.6
const SY := 0.28
const G := 760.0
const LET := 0.78
const PRX := 20.0
const REBOUND := 0.06
const BACK := 0.2

static var C_WET: Array = [C.hex("#5d6a86"), C.hex("#9fb6d6")]

static func land_at(H: float) -> float:
	return LET + sqrt((2.0 * H) / G)

static func dripstone(p, H: float) -> void:
	var ST := L.rock()
	var top := -H - 14.0
	p.shade(-24, top, 22, -H + 0.5, func(x: float, y: float, out) -> void:
		var under := top + 7.0 + M.sin(x * 0.45) * 1.2 + M.sin(x * 1.3 + 1.0) * 0.6 - absf(x + 4.0) * 0.12
		var cone := -H - absf(x) * 1.25
		var bottom := maxf(under, minf(cone, -H))
		var span := 24.0 if x < 0.0 else 22.0
		if y > bottom or absf(x) > span - maxf(0.0, top + 3.0 - y) * 4.0:
			return
		var rim := y > bottom - 1.0 or absf(x) > span - 1.0
		var lx := (x + 24.0) / 46.0
		var v := (y - top) / 14.0
		out.c = ST[0] if rim else (ST[1] if v < 0.25 else (ST[4] if x < 0.0 else ST[2]) if y > under and absf(x) < 6.0 else (ST[4] if lx < 0.3 else (ST[3] if lx < 0.62 else ST[2])))
		if not rim and absf(x - 9.0 - (y - top) * 0.4) < 0.5 and v > 0.3 and v < 0.7:
			out.c = ST[0])
	for y in range(int(-H) - 7, int(-H)):
		p.px(-1, y, C_WET[1] if y > -H - 3.0 else C_WET[0])
	p.px(-1, -H - 2, C.WHITE)

static func puddle(p, PAL: Array) -> void:
	var ry := PRX * SY
	for Y in range(int(floor(-ry)), int(ceil(ry))):
		for X in range(-int(PRX), int(PRX)):
			var x := X + 0.5
			var y := Y + 0.5
			var d := M.pow(x / PRX, 2.0) + M.pow(y / ry, 2.0)
			if d > 1.0:
				continue
			p.blend(x, y, PAL[1], 0.72 * minf(1.0, (1.0 - d) * 5.0))
	for X in range(-int(PRX) + 3, int(PRX) - 3):
		var x := X + 0.5
		var y := -sqrt(1.0 - M.pow(x / PRX, 2.0)) * ry
		p.dot(x, y + 0.5, PAL[4] if absf(x) < PRX * 0.5 else PAL[3], 0.95)

static func draw_back(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	puddle(p, PAL)
	var u := t - land_at(o.height)
	if u >= 0.0:
		L.ring(p, 0, 0, 2.0 + 17.0 * M.ease("outCubic", u / 0.75), SY, 1.1 * (1.0 - u / 0.75), PAL, { n = 2, gap = 2.5, half = -1, seed = 1, wob = 0.4 })
	var v := t - land_at(o.height) - REBOUND - BACK
	if v >= 0.0:
		L.ring(p, 0, 0, 1.5 + 9.0 * M.ease("outCubic", v / 0.5), SY, 0.9 * (1.0 - v / 0.5), PAL, { n = 1, half = -1, seed = 2 })

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var H: float = o.height
	var land := land_at(H)
	if o.source:
		dripstone(p, H)
	if t < LET:
		var k := t / LET
		var r := 0.7 + 2.3 * M.ease("inQuad", k)
		var wob := 0.15 * M.sin(t * 26.0) * k
		var neck := M.smooth(0.82, 1.0, k) * 2.5
		var cy := -H + r + neck
		if neck > 0.2:
			p.line(0, -H, 0, cy - r, PAL[5])
		p.ellipse(0, cy, r * (1.0 - wob), r * (1.0 + wob) + 0.3 * k, func(d: float, a: float) -> int: return (PAL[5] if M.cos(a) < 0.0 and M.sin(a) < 0.3 else PAL[3]) if d > 0.72 else (PAL[6] if d < 0.35 and M.cos(a) > 0.0 else PAL[4]))
		if r > 1.0:
			p.px(-r * 0.4, cy - r * 0.45, C.WHITE)
		p.glow(0, cy, 4.0 + r * 2.0, PAL[5], 0.14 + 0.14 * k)
	else:
		var s := (t - LET) / 0.15
		if s < 1.0:
			p.ellipse(0, -H + 0.8, 1.2 * (1.0 - s * 0.6), 1.0 + M.sin(s * PI) * 0.8, PAL[4])
	var f := t - LET
	if f > 0.0 and t < land:
		var y := -H + 3.0 + 0.5 * G * f * f
		var vy := G * f
		L.bead(p, 0, y, 0, vy, 3, PAL)
		p.glow(0, y, 6, PAL[5], 0.2)
	var u := t - land
	if u >= 0.0:
		L.ring(p, 0, 0, 2.0 + 17.0 * M.ease("outCubic", u / 0.75), SY, 1.1 * (1.0 - u / 0.75), PAL, { n = 2, gap = 2.5, half = 1, hot = u < 0.08, seed = 1, wob = 0.4, glint = (1.0 - u * 2.0 if u < 0.5 else 0.0) })
		if u < 0.06:
			p.px(0, 0, C.WHITE)
			p.px(-1, 0, PAL[6])
			p.px(1, 0, PAL[6])
			p.glow(0, -1, 10, PAL[5], 0.5 * (1.0 - u / 0.06))
		for e in [[-26.0, 70.0], [24.0, 64.0], [-6.0, 90.0]]:
			var vx: float = e[0]
			var vh: float = e[1]
			var h := vh * u - 0.5 * G * u * u
			if h > 0.0 and u < 0.3:
				p.px(vx * u, -h, C.WHITE if u < 0.1 else PAL[6])
		var r := u - REBOUND
		var h := 52.0 * r - 0.5 * G * 0.5 * r * r * 2.0
		if r > 0.0 and h > 0.0:
			p.line(0, -1, 0, -h + 1, PAL[5])
			p.circle(0, -h, 1.1, PAL[6])
			p.px(0, -h - 1, C.WHITE)
		var v := u - REBOUND - BACK
		if v >= 0.0:
			L.ring(p, 0, 0, 1.5 + 9.0 * M.ease("outCubic", v / 0.5), SY, 0.9 * (1.0 - v / 0.5), PAL, { n = 1, half = 1, seed = 2, hot = v < 0.06 })
		p.glow(0, 0, 18, PAL[4], 0.22 * (1.0 - M.clamp(u / 0.6)))
	var sh := 0 if M.sin(t * 20.0) > 0.0 else 1
	p.px(-1 + sh, 2, PAL[4])
	if f > 0.0 and t < land:
		var ry := 2.0 + 0.5 * G * f * f * 0.04
		p.px(sh, minf(4.0, ry), PAL[5])
	p.glow(0, -H + 2.0, 8, PAL[5], 0.16)
	p.glow(0, 0, 26, PAL[3], 0.14)
