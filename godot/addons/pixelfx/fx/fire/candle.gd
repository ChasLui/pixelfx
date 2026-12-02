const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Candle",
	desc = "A wax candle in a brass dish: a calm flame with a blue root that sways and stretches, a halo of light, motes drifting in it, a bead of wax running down a drip.",
	tags = ["fire", "candle", "prop", "light", "calm", "ambient", "loop"],
	size = Vector2i(56, 76),
	origin = Vector2i(28, 64),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		root = ["#1b2a8a", "#3a62e0", "#7fb4ff"],
		wax = ["#2e201e", "#5e4436", "#8e6e58", "#b8957a", "#d8b896", "#f0dcc0"],
		brass = ["#2a1a10", "#6a4a1e", "#b4862e", "#e8c060", "#fff0b0"],
		seed = 2,
	},
}

const D := 4.0
const TOP := -16.0
const WICK := -19.0
const CALM := [[1, 1, 5], [0.8, 0.88, 3], [0.6, 0.72, 2], [0.38, 0.52, 1], [0.18, 0.3, 0]]
const DRIP_X := 4.0
const DRIP_Y0 := -14.0
const DRIP_Y1 := -7.0

static func dish(p, B: Array, H: Array, fl: float) -> void:
	p.ellipse(0, 1, 10, 2.6, func(d: float, a: float) -> int:
		if d > 0.82:
			return B[0]
		if M.sin(a) < -0.2:
			return C.mix(B[3], H[3], 0.3 * fl) if d > 0.6 else B[2]
		return B[1] if d > 0.55 else B[2])
	p.rect(-8, 2, 17, 1, B[1])
	p.rect(-7, 3, 15, 1, B[0])

static func candle(p, X: Array, H: Array, fl: float) -> void:
	var L := TOP
	var cols := [X[1], X[4], X[5], X[4], X[4], X[3], X[3], X[2], X[0]]
	for i in 9:
		var x := i - 4
		p.rect(x, L + 1, 1, -L - 2, cols[i])
		if i == 2:
			p.rect(x, -8, 1, 7, X[4])
	p.rect(-3, -1, 7, 1, X[2])
	p.px(-4, -1, X[0])
	p.px(4, -1, X[0])
	p.rect(-3, L, 7, 1, C.mix(X[5], H[2], 0.25 * fl))
	p.px(-4, L, X[1])
	p.px(4, L, X[1])
	p.rect(-2, L + 1, 5, 1, C.mix(X[5], H[1], 0.5 * fl))
	p.rect(-1, L + 1, 3, 1, C.mix(X[4], H[2], 0.45 * fl))
	var y1 := DRIP_Y1
	p.rect(3, L + 1, 1, y1 - L - 1, X[4])
	p.rect(4, L + 2, 1, y1 - L - 2, X[3])
	p.px(5, L + 3, X[0])
	p.rect(5, L + 4, 1, y1 - L - 4, X[0])
	p.rect(3, y1, 2, 2, X[4])
	p.px(5, y1, X[3])
	p.px(5, y1 + 1, X[2])
	p.px(6, y1, X[0])
	p.px(6, y1 + 1, X[0])
	p.rect(3, y1 + 2, 3, 1, X[0])
	p.px(3, L + 2, X[5])
	p.rect(-4, L + 1, 1, 4, X[4])
	p.px(-5, L + 3, X[1])
	p.px(-5, L + 4, X[1])
	p.px(-4, L + 5, X[3])

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var RT := C.fit(o.root, 3)
	var X := C.fit(o.wax, 6)
	var B := C.fit(o.brass, 5)
	var S = o.seed
	var NL := LIB.noise_for(D)
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate * 0.35, seed, off)
	var fl: float = 0.86 + 0.08 * NL.call(t, 2, S + 1) + 0.06 * NL.call(t, 7, S + 2)
	var stretch: float = maxf(0.0, NL.call(t, 0.75, S + 3) - 0.3) * 0.6
	var h: float = 12.0 * (1.0 + stretch) * (0.94 + 0.06 * fl)
	var sway: float = NL.call(t, 0.5, S + 4) * 1.6 + NL.call(t, 1.5, S + 5) * 0.5
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.3)
	var cy := WICK - h * 0.4

	LIB.floor_light(p, 0, 1, 26, 5, GLOW, 0.3 * fl)
	p.glow(sway * 0.3, cy, 38 * fl, GLOW, 0.42 * fl)
	p.glow_ring(sway * 0.3, cy, 10, 4, H[2], 0.12 * fl)
	dish(p, B, H, fl)
	candle(p, X, H, fl)

	var run := fmod(t, D) / D
	var swell := M.smooth(0, 0.3, run)
	var slide := M.smooth(0.3, 0.85, run)
	var settled := M.smooth(0.85, 1, run)
	if settled < 1 and swell > 0.15:
		var by := M.jround(DRIP_Y0 + (DRIP_Y1 - DRIP_Y0) * slide)
		p.px(DRIP_X, by, C.mix(X[5], H[1], 0.4 * fl))
		if swell > 0.6 and settled < 0.5:
			p.px(DRIP_X + 1, by, X[4])
			p.px(DRIP_X + 1, by + 1, X[2])

	p.line(0, TOP, 0, WICK + 1, X[0])
	p.px(0, WICK + 1, H[4])
	LIB.flame_tongue(p, 0, WICK + 1, h, 2.6, sway, N, S * 31, H, CALM, 0.25, 0.6)
	for dx in range(-2, 3):
		var a := 1.0 - absf(dx) * 0.2
		p.dot(dx, WICK + 1, RT[0] if absf(dx) == 2 else RT[1], a)
		if absf(dx) <= 1:
			p.dot(dx, WICK + 2, RT[0], 0.7)
	p.px(0, WICK, RT[2])

	var make_smoke := func(r, _j) -> Dictionary:
		var vx0: float = r.range(-1.5, 1.5)
		var vy0: float = -r.range(8.0, 12.0)
		var life0: float = r.range(1.4, 2.2)
		var s0: float = r.range(0.8, 1.2)
		return { vx = vx0, vy = vy0, life = life0, s = s0 }
	var draw_smoke := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(sway, WICK - h, q.vx, q.vy, age, 1.0, -6.0, 1.0, 0.8)
		LIB.smoke_puff(p, xy[0] + NL.call(t - age, 0.6, S + 60) * (1.0 + age * 2.0), xy[1], 1.0 - age / q.life, q.s, 0, false, 0.6)
	LIB.looped(t, D, 6, S + 300, make_smoke, draw_smoke)

	var make_mote := func(r, _j) -> Dictionary:
		var x0: float = r.range(-20.0, 20.0)
		var y0: float = r.range(-44.0, -8.0)
		var vx0: float = r.range(-3.0, 3.0)
		var vy0: float = r.range(-4.0, 2.0)
		var life0: float = r.range(2.5, 4.0)
		var ph0: float = r.range(0.0, 6.3)
		return { x = x0, y = y0, vx = vx0, vy = vy0, life = life0, ph = ph0 }
	var draw_mote := func(q: Dictionary, age: float, _i) -> void:
		var x: float = q.x + q.vx * age + M.sin(age * 1.3 + q.ph) * 2.0
		var y: float = q.y + q.vy * age
		var d := sqrt(x * x + (y - cy) * (y - cy))
		var k: float = minf(1.0, minf(age * 2.0, (q.life - age) * 2.0)) * M.clamp(1.2 - d / 26.0)
		if k > 0.15:
			p.dot(x, y, H[1] if k > 0.6 else H[3], k)
			p.glow(x, y, 3, H[2], 0.2 * k)
	LIB.looped(t, D, 10, S + 400, make_mote, draw_mote)

	p.glow(sway * 0.5, WICK - h * 0.3, 10, H[1], 0.35 * fl)
