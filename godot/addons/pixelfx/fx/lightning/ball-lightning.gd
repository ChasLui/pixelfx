const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Ball lightning",
	desc = "A crackling ball of plasma drifts on a wandering loop, spitting arcs off its skin and leaving a wake of fading motes, and zaps the floor when it dips low.",
	tags = ["lightning", "electric", "plasma", "orb", "wisp", "ambient", "loop"],
	size = Vector2i(136, 104),
	origin = Vector2i(68, 92),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		seed = 9,
	},
}

const FPS := 30.0
const N := 120
const P := 4.0
const ZAP := 62

static func ball_at(t: float) -> Array:
	var a := (t / P) * M.TAU
	return [38.0 * M.sin(a) + 9.0 * M.sin(2.0 * a + 1.0), -42.0 + 13.0 * M.sin(2.0 * a + 0.4) + 6.0 * M.sin(3.0 * a + 0.5)]

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL := C.fit(o.palette, 8)
	var S := C.ramp(o.sparks)
	var f := int(floor(t * FPS + 1e-6)) % N
	var r = RNG.rng(o.seed, 1, f)
	var at := ball_at(t)
	var x: float = at[0]
	var y: float = at[1]
	p.glow(x, -2.0, 30.0, PAL[3], 0.12 + 0.3 * M.clamp((y + 60.0) / 40.0))
	for i in range(14, 0, -1):
		var w := ball_at(t - i * 0.034)
		var u := i / 14.0
		var rr := 3.0 * (1.0 - u) + 0.3
		if u > 0.6 and (i + f) % 2 != 0:
			continue
		p.circle(w[0], w[1], rr + 0.8, PAL[3] if u < 0.35 else PAL[2])
		p.circle(w[0], w[1], rr, PAL[6] if u < 0.35 else (PAL[5] if u < 0.7 else PAL[4]))
		p.glow(w[0], w[1], 7.0 * (1.0 - u) + 3.0, PAL[4], 0.25 * (1.0 - u))
	FLY.cycle(t, P, 40, o.seed + 5, func(g) -> float: return g.range(0.5, 1.0), func(age: float, life: float, q, _i: int) -> void:
		var born := t - age
		var b := ball_at(born)
		var k := 1.0 - age / life
		var a: float = q.range(0.0, M.TAU)
		var sp: float = q.range(4.0, 14.0)
		var mx: float = b[0] + M.cos(a) * sp * age + q.range(-3.0, 3.0)
		var my: float = b[1] + M.sin(a) * sp * age + 6.0 * age + q.range(-3.0, 3.0)
		if k > 0.25 or f % 2 != 0:
			p.px(mx, my, PAL[6] if k > 0.6 else (PAL[4] if k > 0.3 else PAL[3]))
		p.glow(mx, my, 3.0, PAL[4], 0.3 * k))
	var R0 := 5.2 + 0.6 * M.sin(t * 9.0) + 0.4 * r.range(-1.0, 1.0)
	p.circle(x, y, R0 + 1.3, PAL[2])
	p.circle(x, y, R0, PAL[4])
	p.circle(x - 0.4, y - 0.4, R0 * 0.72, PAL[5])
	for i in 3:
		var a2 := t * (5.0 + i * 2.3) + i * 2.1
		var d := R0 * 0.6
		p.circle(x + M.cos(a2) * d, y + M.sin(a2) * d * 0.8, 1.2, PAL[6] if i else C.WHITE)
	p.circle(x - 0.6, y - 0.6, R0 * 0.32, C.WHITE)
	var i2 := 0
	while i2 < 8:
		if r.next() < 0.35:
			i2 += 1
			continue
		var a3 := (i2 / 8.0) * M.TAU + t * 2.0 + r.range(-0.2, 0.2)
		var l := r.range(1.5, 4.0)
		p.line(x + M.cos(a3) * (R0 + 1.0), y + M.sin(a3) * (R0 + 1.0), x + M.cos(a3) * (R0 + 1.0 + l), y + M.sin(a3) * (R0 + 1.0 + l), PAL[5] if i2 % 2 != 0 else PAL[4])
		i2 += 1
	p.glow(x, y, 30.0, PAL[4], 0.3)
	p.glow(x, y, 9.0, PAL[6], 0.1)
	var ai := 0
	while ai < 2 + (1 if r.next() < 0.4 else 0):
		var a4 := r.range(0.0, M.TAU)
		var l2 := r.range(5.0, 11.0)
		var x0 := x + M.cos(a4) * (R0 + 1.0)
		var y0 := y + M.sin(a4) * (R0 + 1.0)
		var b2 := a4 + r.range(-0.7, 0.7)
		var bolt := LIB.zigzag(r, x0, y0, x0 + M.cos(b2) * l2, y0 + M.sin(b2) * l2, 0.4, 0.3)
		var kk := r.range(0.4, 0.7)
		LIB.crackle(p, bolt, kk, PAL, 0.25)
		ai += 1
	var za := f - ZAP
	var zx: float = ball_at(ZAP / FPS)[0]
	var gx := zx + RNG.rng(o.seed, 3).range(-10.0, 10.0)
	if za >= 0 and za < 4:
		var k: float = [1.0, 0.6, 0.9, 0.4][za]
		var zbolt := LIB.zigzag(RNG.rng(o.seed, 4, f), x, y + R0, gx, 0.0, 0.28, 0.4)
		LIB.stroke(p, zbolt, k, PAL, 0.7, { hero = za == 0 })
		p.circle(gx, -1.0, 2.5 * k + 1.0, PAL[5])
		p.px(gx, -1.0, C.WHITE)
		p.glow(gx, -4.0, 34.0, PAL[4], 0.6 * k)
	var sa := fposmod(t - ZAP / FPS, P)
	for j in 14:
		var q = RNG.rng(o.seed, 7, j)
		var life := q.range(0.25, 0.55)
		if sa >= life:
			continue
		var a5 := -PI / 2.0 + q.range(-1.3, 1.3)
		var sp := q.range(50.0, 170.0)
		var fl := LIB.flight(gx, -1.0, M.cos(a5) * sp, M.sin(a5) * sp, sa, { floor = 0.0 })
		LIB.spark(p, fl[0], fl[1], fl[2], fl[3], 1.0 - sa / life, S)
