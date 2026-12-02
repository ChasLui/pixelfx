const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Slowed",
	desc = "Dragged through time: a glassy clock dial behind the head ticks round in heavy steps, flashing with each, while drops sink in slow motion and spread slow rings.",
	tags = ["status", "slow", "time", "clock", "debuff", "loop"],
	size = Vector2i(64, 76),
	origin = Vector2i(32, 68),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#081a24", "#0e3446", "#165a6e", "#2a8a9a", "#52bcc4", "#9ee6e0", "#e2fff8", "#ffffff"], seed = 7 },
}

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 0.3, lean = 3, crouch = 3, ffx = 11, ffy = -5, fbx = -9, fby = -5, toeB = true, fx = -5, fy = -19, bx = 11, by = -26 }],
		[1.2, { turn = 0.3, lean = 3, crouch = 3, ffx = -9, ffy = -5, toeF = true, fbx = 11, fby = -5, fx = 13, fy = -26, bx = -4, by = -19 }],
		[2.4, { turn = 0.3, lean = 3, crouch = 3, ffx = 11, ffy = -5, fbx = -9, fby = -5, toeB = true, fx = -5, fy = -19, bx = 11, by = -26 }],
	],
}

const D := 2.4
const TICKS := 4
const STEP := 0.6
const R := 18.0

static func hand(t: float) -> Dictionary:
	var k := int(floor(t / STEP))
	var ph := (t - k * STEP) / STEP
	var base := -PI / 2.0 + (k * M.TAU) / TICKS
	var q := M.TAU / TICKS
	if ph < 0.62:
		return { ang = base, flash = 0.0, ph = ph }
	if ph < 0.72:
		return { ang = base - 0.1 * M.sin(((ph - 0.62) / 0.1) * PI * 0.5), flash = 0.0, ph = ph }
	var s := (ph - 0.72) / 0.28
	var snap: float = M.ease("outBack", M.clamp(s / 0.35), 2.2)
	var wob := M.exp(-s * 6.0) * M.sin(s * 22.0) * 0.05
	return { ang = base - 0.1 * (1.0 - M.clamp(s / 0.2)) + q * snap + wob, flash = M.exp(-s * 5.0), ph = ph }

static func afterglow(t: float) -> float:
	return M.exp(-L.wpos(t - STEP * 0.72, STEP) * 4.0)

static func dial(p, F: Array, cx: float, cy: float, t: float) -> void:
	var h := hand(t)
	var fl := maxf(h.flash, afterglow(t))
	p.disc(cx, cy, R - 1.0, F[2], 0.2)
	p.disc(cx - R * 0.25, cy - R * 0.3, R * 0.5, F[4], 0.08)
	p.ring(cx, cy, R + 1.0, 1, F[0])
	p.ring(cx, cy, R, 2, func(v: float, ang: float) -> int: return (F[7] if fl > 0.4 else F[6]) if M.sin(ang + 0.8) < -0.3 else (F[5] if v > 0.5 else F[4]))
	p.ring(cx, cy, R - 3.5, 1, F[3], 0.6)
	for i in 60:
		if i % 5 == 0:
			continue
		var a := (i / 60.0) * M.TAU
		p.dot(cx + M.cos(a) * (R - 2.6), cy + M.sin(a) * (R - 2.6), F[4], 0.8)
	for i in 12:
		var a := (i / 12.0) * M.TAU
		var big := i % 3 == 0
		var r0 := R - 2.5
		var r1 := R - (6.0 if big else 4.5)
		var c := M.cos(a)
		var s := M.sin(a)
		p.line(cx + c * r0, cy + s * r0, cx + c * r1, cy + s * r1, F[6] if big else F[5])
	var shud: float = h.flash * M.sin(t * 60.0) * 0.06
	var ha := -PI / 2.0 + 2.2 + shud
	p.beam(cx, cy, cx + M.cos(ha) * R * 0.5, cy + M.sin(ha) * R * 0.5, 2.2, F[5])
	var tx: float = cx + M.cos(h.ang) * (R - 4.0)
	var ty: float = cy + M.sin(h.ang) * (R - 4.0)
	p.beam(cx, cy, tx, ty, 2.4, func(u: float, _v: float) -> int: return F[7] if u > 0.8 else F[6])
	p.circle(cx, cy, 2, F[6])
	p.px(cx, cy, F[1])
	p.glow(cx, cy, R + 8.0, F[4], 0.14 + 0.2 * fl)
	p.glow_ring(cx, cy, R, 3, F[5], 0.12 + 0.35 * fl)
	p.glow(tx, ty, 5, F[6], 0.3 + 0.3 * h.flash)
	if h.flash > 0.02:
		var s: float = 1.0 - h.flash
		p.ring(cx, cy, R + 2.0 + 10.0 * s, 1, F[5], h.flash)
		p.glow_ring(cx, cy, R + 2.0 + 10.0 * s, 3, F[4], 0.3 * h.flash)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var a: Dictionary = o.actor
	dial(p, F, 0, a.y + 3, t)
	var lag := afterglow(t)
	if lag > 0.05:
		p.outline(a.mask, a.x - 1 - int(M.jround(2.0 * lag)), a.y, F[5], 0.55 * lag)

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	var fl := maxf(hand(t).flash, afterglow(t))
	for bp in S.body:
		p.blend(a.x + bp[0], a.y + bp[1], F[5], 0.08 + 0.12 * fl)
	FLY.cycle(t, D, 6, o.seed + 3, func(r) -> float: return r.range(1.6, 2.2), func(age: float, life: float, r, _i: int) -> void:
		var side := -1.0 if r.next() < 0.5 else 1.0
		var x: float = side * r.range(10, 17)
		var y0: float = a.y + r.range(6, 22)
		var v0: float = r.range(18, 30)
		var k := 1.1
		var y := y0 + (v0 * (1.0 - M.exp(-k * age))) / k + 4.0 * age
		var u := age / life
		if y < -1.0:
			for lag in [[0.22, 0.35], [0.11, 0.6]]:
				var lg: float = lag[0]
				if age > lg:
					p.dot(x, y0 + (v0 * (1.0 - M.exp(-k * (age - lg)))) / k + 4.0 * (age - lg), F[4], lag[1])
			p.px(x, y - 1, F[5])
			p.px(x, y, F[6])
			p.px(x, y + 1, F[5])
			p.px(x - 1, y + 1, F[4])
			p.px(x - 1, y, F[7])
			p.glow(x, y, 4, F[5], 0.3 * (1.0 - u))
		else:
			var g := age
			while g > 0.0 and y0 + (v0 * (1.0 - M.exp(-k * g))) / k + 4.0 * g >= -1.0:
				g -= 0.02
			var s := M.clamp((age - g) / 0.9)
			if s < 1.0:
				var rx := 1.0 + 7.0 * sqrt(s)
				var c: int = F[6] if s < 0.3 else F[5]
				for sd in [-1.0, 1.0]:
					p.line(x + sd * rx, -0.5, x + sd * (rx - 1.5), -0.5, c, (1.0 - s) * 1.2)
				var dx := -rx + 2.0
				while dx <= rx - 2.0:
					p.dot(x + dx, -1.5, F[4], (1.0 - s) * 0.5 * (1.0 - absf(dx) / rx))
					dx += 1.0
				p.glow(x, -1, 4.0 + rx, F[4], 0.12 * (1.0 - s)))
