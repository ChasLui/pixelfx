const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Snake",
	desc = "A snake slithers along the floor, head raised: humps rise and roll back down its patterned body to the tail, dust puffs where it touches down, its forked tongue flicks.",
	tags = ["critter", "snake", "reptile", "ground", "loop"],
	size = Vector2i(136, 56),
	origin = Vector2i(68, 48),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#081410", "#123a1e", "#1d5e2a", "#2f8a36", "#5cb848", "#a8e070", "#e8ffc0"],
		belly = ["#4a3a14", "#b08a34", "#f0d878"],
		seed = 1,
	},
}

const D := 2.4
const HEAD := 30.0
const LEN := 70.0
const K := M.TAU / 30.0
const W := (M.TAU * 2.0) / D

static var TONGUE: int = C.hex("#e8304a")
static var DUST: int = C.hex("#8a7f92")
static var GRID = null
static var SWARM = null

static func lift(u: float, t: float) -> float:
	var wave: float = M.pow(maxf(0.0, M.sin(K * u - W * t)), 0.85)
	var env: float = M.smooth(8.0, 18.0, u) * (1.0 - M.smooth(LEN - 14.0, LEN - 2.0, u))
	var neck: float = 6.0 * M.pow(1.0 - u / 12.0, 2.0) if u < 12.0 else 0.0
	return 7.0 * wave * env + neck

static func radius(u: float) -> float:
	return 3.3 if u < 6.0 else M.lerp(3.4, 0.6, M.pow((u - 6.0) / (LEN - 6.0), 1.3))

static func bob(t: float) -> float:
	return 0.8 * M.sin(W * t)

static func tongue(t: float) -> float:
	for t0 in [0.3, 1.5]:
		var k: float = (t - t0) / 0.5
		if k >= 0.0 and k < 1.0:
			return M.pow(maxf(0.0, M.sin(k * PI * 3.0)), 0.6)
	return 0.0

static func paint(g, PAL: Array, B: Array, t: float) -> void:
	g.clear()
	var hb := bob(t)
	var u := LEN
	while u >= 2.0:
		var x: float = HEAD - u
		var r0: float = radius(u)
		var hump: float = lift(u, t)
		var cy: float = -r0 - hump + (hb * (1.0 - u / 12.0) if u < 12.0 else 0.0)
		var slope: float = lift(u + 0.5, t) - lift(u - 0.5, t)
		var r: float = r0 * sqrt(1.0 + slope * slope)
		var y := int(floor(cy - r))
		var yend := int(ceil(cy + r))
		while y <= yend:
			var v: float = (y + 0.5 - cy) / r
			if absf(v) <= 1.0:
				var col: int = PAL[4] if v < -0.5 else (PAL[3] if v < 0.1 else (PAL[2] if v < 0.45 else (B[1] if v < 0.8 else B[0])))
				var dm: float = absf(fmod(u + 2.0, 7.0) - 3.5) / 3.5 + absf(v + 0.25) / 0.55
				if dm < 0.85 and v < 0.35 and u > 4.0:
					col = PAL[1] if dm < 0.5 else PAL[2]
				if v < -0.62 and hump > 4.5 and dm >= 0.85:
					col = PAL[6] if hump > 6.0 else PAL[5]
				if v > 0.45 and v < 0.8 and int(floor(u)) % 3 == 0:
					col = B[2]
				g.set_px(x, y, col)
			y += 1
		u -= 0.5
	var hx := HEAD + 2.0
	var hy := -9.5 + hb
	g.shade(hx - 5.0, hy - 4.0, hx + 6.0, hy + 4.0, func(x: float, y: float, _out):
		var dx: float = (x - hx) / (5.6 if x > hx else 4.6)
		var dy: float = (y - hy) / (3.6 - maxf(0.0, x - hx) * 0.18)
		if dx * dx + dy * dy > 1.0:
			return 0
		if dy > 0.55:
			return B[1]
		return (PAL[5] if dx < 0.3 else PAL[4]) if dy < -0.3 else PAL[3])
	g.line(hx - 1.0, hy + 1.5, hx + 5.0, hy + 1.2, PAL[1])
	g.set_px(hx + 1.0, hy - 2.0, PAL[0])
	g.set_px(hx + 2.0, hy - 2.0, B[2])
	g.set_px(hx + 1.0, hy - 1.0, B[2])
	g.set_px(hx + 2.0, hy - 1.0, PAL[0])
	g.set_px(hx + 1.0, hy - 3.0, PAL[6])
	g.set_px(hx + 5.0, hy - 1.0, PAL[1])
	g.outline(PAL[0])

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-44, -24, 88, 26)
		SWARM = LIB.Swarm.new()
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var B: Array = C.fit(o.belly, 3)
	var hb := bob(t)
	var e := tongue(t)
	var tx := HEAD + 7.5
	var ty := -8.2 + hb
	if e > 0.05:
		var L: float = 7.0 * e
		var wig: float = M.sin(t * 60.0) * 0.6 * e
		p.line(tx, ty, tx + L, ty + wig, TONGUE)
		if L > 3.0:
			p.px(tx + L + 1.0, ty + wig - 1.0, TONGUE)
			p.px(tx + L + 1.0, ty + wig + 1.0, TONGUE)
	var g = GRID
	paint(g, PAL, B, t)
	g.draw(p)
	var sw = SWARM.begin(t)
	FLY.cycle(t, D, 26, o.seed * 7 + 1, func(r) -> float: return r.range(0.6, 1.1), func(age: float, L: float, r, _i: int) -> void:
		var born: float = LIB.js_wrap(t - age, D)
		var m: int = r.int_r(0, 2)
		var u: float = (PI + W * born + m * M.TAU) / K
		if u < 18.0 or u > LEN - 10.0:
			return
		var x: float = HEAD - u + r.range(-2.0, 2.0) - r.range(6.0, 16.0) * age
		sw.add(SIM.P.SMOKE, x, -0.5 - age * r.range(3.0, 8.0), 0.0, 0.0, age, L, DUST, r.range(1.8, 3.4)))
	sw.draw(p)
	p.glow(HEAD + 3.5, -11.0 + hb, 4.0, B[2], 0.35)

static func draw_back(p, time: float, o: Dictionary) -> void:
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var u := 2.0
	while u <= LEN:
		var h := lift(u, t)
		var r: float = radius(u)
		LIB.shadow(p, HEAD - u, -0.2, 2.2 + r * 0.4, 1.2, PAL[0], 0.5 * (1.0 - M.clamp(h / 10.0)) + 0.1)
		u += 2.0
	LIB.shadow(p, HEAD + 2.0, -0.2, 5.0, 1.2, PAL[0], 0.35)
