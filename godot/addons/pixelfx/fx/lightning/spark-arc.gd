const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Spark arc",
	desc = "A climbing arc between two rods: it strikes white at their narrow foot, climbs on rising heat as it stretches and bows, sputters and snaps at the top, then strikes again.",
	tags = ["lightning", "electric", "arc", "jacobs-ladder", "machine", "prop", "loop"],
	size = Vector2i(124, 120),
	origin = Vector2i(62, 108),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		seed = 2,
	},
}

const FPS := 30.0
const N := 60
const P := 2.0
const SNAP := 1.42
const H := 58.0

static var STEEL: Array = C.ramp(["#151823", "#262c3b", "#3d4558", "#5f6a82", "#8f9bb2", "#d2daea"])
static var CERAMIC: Array = C.ramp(["#4b4458", "#857d96", "#c9c1d6", "#efe9f6"])
static var ASH: int = C.hex("#6a6478")

static func rod_at(s: float, h: float) -> Array:
	return [s * (4.5 + (h / 60.0) * 19.5), -9.0 - h]

static func height_of(t: float) -> float:
	return 1.5 + H * M.pow(M.clamp(t / SNAP), 1.35)

static func burst(p, S: Array, o: Dictionary, t: float, t0: float, n: int, salt: int, kind: int, extra: float) -> void:
	var age := fposmod(t - t0, P)
	for j in n:
		var q = RNG.rng(o.seed, salt, j)
		var life := q.range(0.25, 0.6)
		if age >= life:
			continue
		var x0 := 0.0
		var y0 := 0.0
		var a0 := 0.0
		var spread := 0.0
		var sp0 := 0.0
		var sp1 := 0.0
		if kind == 0:
			var rp := rod_at(1.0 if j % 2 != 0 else -1.0, 1.5)
			x0 = rp[0]
			y0 = rp[1]
			a0 = -PI / 2.0 + (0.6 if j % 2 != 0 else -0.6)
			spread = 1.0
			sp0 = 60.0
			sp1 = 170.0
		elif kind == 1:
			x0 = rod_at(1.0, H)[0] * q.range(-0.8, 0.8)
			y0 = -9.0 - H - 6.0
			a0 = -PI / 2.0
			spread = 1.3
			sp0 = 50.0
			sp1 = 160.0
		else:
			var rp2 := rod_at(1.0 if j % 2 != 0 else -1.0, height_of(extra))
			x0 = rp2[0]
			y0 = rp2[1]
			a0 = PI / 2.0
			spread = 0.5
			sp0 = 5.0
			sp1 = 30.0
		var ang := a0 + q.range(-spread, spread)
		var sp := q.range(sp0, sp1)
		var fl := LIB.flight(x0, y0, M.cos(ang) * sp, M.sin(ang) * sp, age, { floor = 0.0 })
		LIB.spark(p, fl[0], fl[1], fl[2], fl[3], 1.0 - age / life, S)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL := C.fit(o.palette, 8)
	var S := C.ramp(o.sparks)
	var f := int(floor(t * FPS + 1e-6)) % N
	var r = RNG.rng(o.seed, 1, f)
	var climbing := t < SNAP
	var h := height_of(t)
	var u := M.clamp(t / SNAP)
	var a := t - SNAP
	p.glow(0.0, -14.0, 50.0, PAL[3], (0.2 + 0.15 * (1.0 - u)) if climbing else 0.06)
	p.rect(-18.0, -3.0, 36.0, 3.0, STEEL[1])
	p.line(-18.0, -3.0, 17.0, -3.0, STEEL[3])
	for s in [-1, 1]:
		var yy := -9
		while yy < -3:
			var rib := (yy & 1) == 0
			for x in range(2, 7):
				var c: int
				if rib:
					c = CERAMIC[3] if x < 4 else (CERAMIC[2] if x < 6 else CERAMIC[1])
				else:
					c = CERAMIC[1] if x < 5 else CERAMIC[0]
				p.px(s * x - (1 if s < 0 else 0), yy, c)
			yy += 1
	for s in [-1, 1]:
		var hh := 0.0
		while hh <= 60.0:
			var rp := rod_at(s, hh)
			var x: float = rp[0]
			var y: float = rp[1]
			var tp := SNAP * M.pow(M.clamp((hh - 1.5) / H), 1.0 / 1.35)
			var age := t - tp if t >= tp else t - tp + P
			var hot := 0.0 if hh > H + 2.0 else M.exp(-age / 0.26)
			var c := LIB.heat(hot * 1.05 - 0.12)
			p.px(x, y, c if c != 0 else (STEEL[4] if s < 0 else STEEL[3]))
			var c2: int
			if c != 0 and hot > 0.35:
				c2 = LIB.heat(hot * 0.6)
				if c2 == 0:
					c2 = STEEL[2]
			else:
				c2 = STEEL[2] if s < 0 else STEEL[1]
			p.px(x + s, y, c2)
			if hot > 0.3 and (int(M.jround(hh * 2.0)) & 3) == 0:
				p.glow(x, y, 5.0, c if c != 0 else PAL[4], 0.25 * hot)
			hh += 0.5
		var top := rod_at(s, 60.0)
		p.circle(top[0] + s * 0.5, top[1], 1.6, STEEL[4])
		p.px(top[0] + s * 0.5 - 0.5, top[1] - 1.0, STEEL[5])
	if climbing:
		var lr := rod_at(-1.0, h)
		var rr := rod_at(1.0, h)
		var xl: float = lr[0]
		var yl: float = lr[1]
		var xr: float = rr[0]
		var yr: float = rr[1]
		var k0 := 1.0 if t < 1.0 / FPS else 1.0 - 0.22 * u
		var sput := 1.0
		if u > 0.88 and r.next() < 0.25:
			sput = 0.4
		var k := k0 * sput * (0.82 + 0.18 * r.next())
		var bow := -(1.5 + 13.0 * u * u) * (0.8 + 0.4 * r.next())
		var sk := 0.95 if t < 1.0 / FPS else 0.8
		var bolt := LIB.bowed(r, xl, yl, xr, yr, bow, 0.18 + 0.12 * u, 0.12 + 0.25 * u)
		LIB.stroke(p, bolt, k, PAL, sk, { hero = t < 1.0 / FPS, light = 0.7 })
		p.glow_line(xl, yl + bow * 0.5, xr, yr + bow * 0.5, 12.0, PAL[4], 0.22 * k)
		for e in [[xl, yl], [xr, yr]]:
			p.circle(e[0], e[1], 1.8 + 0.6 * k, PAL[5])
			p.px(e[0], e[1], C.WHITE)
			p.glow(e[0], e[1], 12.0, PAL[5], 0.55 * k)
		if t < 0.1:
			p.glow(0.0, -11.0, 26.0, PAL[6], 0.45 * (1.0 - t / 0.1))
	elif a < 2.0 / FPS:
		var l2 := rod_at(-1.0, H + 1.5)
		var r2 := rod_at(1.0, H + 1.5)
		for e in [[l2[0], l2[1], 1.0], [r2[0], r2[1], -1.0]]:
			var ex: float = e[0] + e[2] * r.range(5.0, 9.0)
			var ey: float = e[1] - r.range(2.0, 6.0)
			var bolt := LIB.zigzag(r, e[0], e[1], ex, ey, 0.4, 0.3)
			LIB.crackle(p, bolt, 0.7, PAL, 0.4)
		p.glow(0.0, l2[1] - 8.0, 30.0, PAL[4], 0.5)
	elif t > P - 0.16:
		if r.next() < 0.7:
			var xa := -10.5 - r.range(0.0, 2.0)
			var xb := -10.5 - r.range(0.0, 2.0)
			var bolt := LIB.zigzag(r, -4.5, xa, 4.5, xb, 0.5, 0.0)
			var kk := 0.4 + 0.3 * r.next()
			LIB.crackle(p, bolt, kk, PAL, 0.35)
	for j in 3:
		var born := ((j + 1) / 3.2) * SNAP
		var age := fposmod(t - born, P)
		if age >= 1.0:
			continue
		var y0 := -9.0 - height_of(born) - 6.0
		LIB.puff(p, (3.0 if j % 2 != 0 else -3.0) + M.sin(age * 3.0 + j) * 2.0, y0 - age * 20.0, 1.8 + j * 0.3, age, C.mix(ASH, PAL[5], 0.3))
	burst(p, S, o, t, 0.0, 12, 11, 0, 0.0)
	burst(p, S, o, t, SNAP, 14, 12, 1, 0.0)
	for j in 3:
		burst(p, S, o, t, [0.45, 0.8, 1.15][j], 2, 20 + j, 2, [0.45, 0.8, 1.15][j])
	if climbing or a < 0.25:
		p.glow(0.0, -9.0 - h - 3.0, 26.0, PAL[4], 0.25 if climbing else 0.4 * (1.0 - a / 0.25))
