const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Bleeding",
	desc = "Bleeding out: beads swell at three wounds, run, let go and fall to spatter into a glossy pool that ripples; each heartbeat spurts a little and flashes the body red.",
	tags = ["status", "bleed", "blood", "dot", "debuff", "wound", "loop"],
	size = Vector2i(60, 56),
	origin = Vector2i(30, 46),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#350711", "#5e0c1b", "#931327", "#c71e33", "#f2384a", "#ff8a7a"], seed = 5 },
}

const CLUTCH := { turn = 0.7, crouch = 3, lean = 2, fx = 2, fy = -21, bx = 8, by = -14, ffx = 3, fbx = -3 }
const BEAT_POSE := { turn = 0.7, crouch = 5, lean = 4, fx = 2, fy = -21, bx = 8, by = -14, ffx = 3, fbx = -3, hy = 1 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, BEAT_POSE],
		[0.18, CLUTCH],
		[1.2, CLUTCH],
		[1.2, BEAT_POSE, "snap"],
		[1.38, CLUTCH],
		[2.4, CLUTCH],
		[2.4, BEAT_POSE, "snap"],
	],
}

const D := 2.4
const BEAT := 1.2
const G := 900.0

static func wounds(a: Dictionary) -> Array:
	var S := L.shape(a)
	var H: int = S.h
	var W: int = S.w
	var on: Callable = S.on
	var edge := func(q: float, side: int) -> Array:
		var my := int(M.jround(H * q))
		var row: Array = S.rows[my]
		return [row[0] + 1 if side < 0 else row[1] - 1, my]
	var make := func(mx: int, my: int, drops: int, phase: float) -> Dictionary:
		var run := 1
		while run < 3 and on.call(mx, my + run + 1):
			run += 1
		return { x = a.x + mx + 0.5, mx = mx, y0 = a.y + my, yb = a.y + my + run + 1, drops = drops, phase = phase, side = -1 if mx < W / 2.0 else 1 }
	var front := edge.call(0.55, 1)
	for bp in S.body:
		var x: int = bp[0]
		var y: int = bp[1]
		if y > H * 0.5 and y < H * 0.62 and x > W * 0.55 and x < W * 0.75 and on.call(x, y + 3):
			front = [x, y]
			break
	var e0 := edge.call(0.57, -1)
	var e2 := edge.call(0.6, 1)
	return [make.call(e0[0], e0[1], 3, 0.0), make.call(front[0], front[1], 2, 0.35), make.call(e2[0], e2[1], 2, 0.7)]

static func drop(p, F: Array, x: float, y: float, v: float, s: int) -> void:
	var tail := minf(5.0, v * 0.012)
	if tail >= 1.0:
		p.line(x, y - tail, x, y - 1, F[3] if s >= 2 else F[2])
	if s >= 2:
		p.px(x, y, F[5])
		p.px(x + 1, y, F[4])
		p.px(x, y + 1, F[3])
		p.px(x + 1, y + 1, F[2])
	else:
		p.px(x, y, F[4])

static func splat(p, F: Array, x: float, ground: float, age: float, big: bool, seed: int) -> void:
	var life := D * 0.85
	if age < 0.0 or age > life:
		return
	var spread := M.smooth(0.0, 0.1, age)
	var hw: float = (2.2 if big else 1.4) * (0.5 + 0.5 * spread)
	var fade := 1.0 - M.smooth(life - 0.5, life, age)
	var dry: int = 4 if age < 0.35 else (3 if age < 1.0 else 2)
	var xx := floorf(x - hw)
	while xx <= ceilf(x + hw):
		p.dot(xx, ground - 1.0, F[dry - 1] if absf(xx + 0.5 - x) > hw * 0.75 else F[dry], fade)
		xx += 1.0
	if age < 0.3:
		p.px(x - 0.5, ground - 1.0, F[5])
	if age < 0.4:
		for j in (3 if big else 2):
			var vx: float = (1.0 if j % 2 else -1.0) * (18.0 + 24.0 * RNG.rand(seed, j, 1))
			var vy: float = -(40.0 + 40.0 * RNG.rand(seed, j, 2))
			var tt := age
			var dx := vx * tt
			var dy := vy * tt + 0.5 * G * tt * tt
			if dy <= 0.0:
				p.px(x + dx, ground - 1.0 + dy, F[3] if j else F[4])

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 6)
	var a: Dictionary = o.actor
	var Wd := wounds(a)
	var px: float = (Wd[0].x + Wd[2].x) / 2.0 - 1.0
	var rx := 6.5
	var beat := M.exp(-L.wpos(t, BEAT) / 0.25)
	var x := floorf(px - rx - 1.0)
	while x <= px + rx + 1.0:
		var q := absf(x + 0.5 - px) / rx
		if q <= 1.1:
			p.px(x, -1, F[2] if q > 0.85 else F[1])
			if q < 0.8:
				p.px(x, 0, F[1] if q < 0.5 else F[0])
			if q < 0.45:
				p.px(x, 1, F[0])
		x += 1.0
	p.px(px - 2.0, -1, F[4])
	p.px(px - 1.0, -1, F[3])
	p.px(px + 3.0, -1, F[3])
	p.glow(px, -1, 8, F[3], 0.06 + 0.04 * beat)

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 6)
	var a: Dictionary = o.actor
	var Wd := wounds(a)
	var S := L.shape(a)
	var ph := L.wpos(t, BEAT)
	var hurt := maxf(0.0, 1.0 - ph / 0.12)
	if hurt > 0.0:
		for bp in S.body:
			p.blend(a.x + bp[0], a.y + bp[1], F[4], 0.26 * hurt)
	for w in Wd:
		var wx: float = w.x
		p.px(wx, w.y0 - 1, F[1])
		p.px(wx - w.side, w.y0 - 1, F[0])
		p.px(wx - w.side, w.y0, F[2])
		var y := float(w.y0)
		while y < w.yb:
			p.px(wx, y, F[4] if y == w.y0 else (F[3] if y >= w.yb - 1 else F[2]))
			y += 1.0
		var period: float = D / w.drops
		for k in w.drops:
			var born: float = w.phase * period + k * period
			var age := L.wpos(t - born, D)
			var swell: float = period * 0.62
			var big: bool = (k + w.mx) % 2 == 0
			var fall_h := maxf(1.0, -1.0 - float(w.yb))
			var fall := sqrt((2.0 * fall_h) / G)
			if age < swell:
				var u := age / swell
				var ln := 1 if u < 0.35 else (2 if u < 0.75 else 3)
				for j in ln:
					p.px(wx, w.yb + j, F[2] if j == ln - 1 else F[3])
				if ln == 3:
					p.px(wx - 1, w.yb + 2, F[1])
				p.px(wx, w.yb + ln - 2, F[5] if u > 0.5 else F[4])
			elif age < swell + fall:
				var f := age - swell
				drop(p, F, wx, w.yb + 2.0 + 0.5 * G * f * f, G * f, 2 if big else 1)
			else:
				splat(p, F, wx, 0.0, age - swell - fall, big, w.mx * 31 + k)
	var w0: Dictionary = Wd[0]
	if ph < 0.5:
		for j in 7:
			var vx: float = w0.side * (18.0 + 42.0 * RNG.rand(j, 7))
			var vy: float = -(15.0 + 50.0 * RNG.rand(j, 8))
			var tt := ph - j * 0.012
			if tt <= 0.0:
				continue
			var x: float = w0.x + L.travel(vx, 0.0, 1.2, tt)
			var y: float = w0.y0 + L.travel(vy, G * 0.8, 0.6, tt)
			if y >= -1.0:
				continue
			var x2: float = w0.x + L.travel(vx, 0.0, 1.2, tt - 0.02)
			var y2: float = w0.y0 + L.travel(vy, G * 0.8, 0.6, tt - 0.02)
			p.line(x2, y2, x, y, F[3] if j % 3 else F[2])
			p.px(x, y, F[5] if j % 2 else F[4])
	p.glow(w0.x, w0.y0, 6, F[4], 0.25 * hurt)
