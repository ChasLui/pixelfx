extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Bubbles",
	desc = "Bubbles stream up from a vent of pebbles, wobbling and swelling as they rise, flare as they cross shafts of light from the surface, then dome up and pop there.",
	tags = ["water", "bubbles", "underwater", "vent", "ambient", "loop"],
	size = Vector2i(104, 112),
	origin = Vector2i(52, 104),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		seed = 4,
	},
}

const D := 4.0
const TOP := -92.0
const HALF := 48.0
const MOUTHS := [-5, 1, 6]

static func surface_y(x: float, ph: float) -> float:
	return TOP + M.sin(x * 0.13 + ph * M.TAU * 2.0) * 1.1 + M.sin(x * 0.051 - ph * M.TAU) * 1.3

static func shaft(x: float, y: float, ph: float) -> float:
	var u := x + (y - TOP) * 0.32
	var s := M.sin(u * 0.16 + ph * M.TAU) * 0.6 + M.sin(u * 0.07 - ph * M.TAU + 1.0) * 0.4
	return maxf(0.0, s - 0.35) / 0.65

static func bubble(p, PAL: Array, x: float, y: float, r: float, q: float, lit: float) -> void:
	if r < 0.9:
		p.px(x, y, C.WHITE if lit > 0.3 else (PAL[5] if r < 0.7 else PAL[6]))
		return
	if r < 1.5:
		var X := int(floor(x))
		var Y := int(floor(y))
		p.px(X, Y, C.WHITE)
		p.px(X + 1, Y, PAL[6])
		p.px(X, Y + 1, PAL[5])
		p.px(X + 1, Y + 1, PAL[4])
		p.glow(x + 0.5, y + 0.5, 3, PAL[5], 0.12 + 0.2 * lit)
		return
	var rx := r * (1.0 + q)
	var ry := r * (1.0 - q)
	p.shade(x - rx - 1, y - ry - 1, x + rx + 1, y + ry + 1, func(px: float, py: float, out) -> void:
		var dx := (px - x) / rx
		var dy := (py - y) / ry
		var d := sqrt(dx * dx + dy * dy) * r
		if d > r + 0.5:
			return
		var l := (-dx - dy) / sqrt(2.0) / maxf(0.01, d / r)
		if d > r - 0.6:
			out.c = PAL[6] if l > 0.45 else (PAL[3] if l < -0.55 else PAL[4])
		else:
			p.blend(px, py, PAL[5], 0.16 + 0.2 * lit))
	p.px(M.jround(x - rx * 0.45), M.jround(y - ry * 0.45), C.WHITE)
	if r >= 2.5:
		p.px(M.jround(x - rx * 0.45) + 1, M.jround(y - ry * 0.45), PAL[6])
	if r >= 2.0:
		p.px(M.jround(x + rx * 0.5), M.jround(y + ry * 0.5), PAL[6])
	p.glow(x, y, r * 2.4 + 2.0, PAL[5], 0.12 + 0.3 * lit)

static func bubbles_for(t: float, S: float, fn: Callable) -> void:
	FLY.cycle(t, D, 46, S, func(g) -> float: return g.range(2.2, 3.4), func(age: float, _life: float, r, i: int) -> void:
		var m: int = MOUTHS[i % 3]
		var r0: float = r.range(0.5, 1.4) if r.next() < 0.7 else r.range(1.6, 2.6)
		var vy: float = 30.0 + 9.0 * r0 + r.range(-4.0, 4.0)
		var wf: float = r.range(3.0, 6.0)
		var wa: float = 0.8 + r0 * 1.2
		var ph0: float = r.range(0.0, M.TAU)
		var drift: float = r.range(-4.0, 4.0)
		var y := -2.0 - vy * age
		var k := M.clamp(-y / -TOP)
		var x := m + drift * k + M.sin(age * wf + ph0) * wa * k
		fn.call({ x = x, y = y, r = r0 * (1.0 + 0.45 * k), q = 0.12 * M.sin(age * wf * 2.0 + ph0) * minf(1.0, r0 / 2.0), i = i, age = age, vy = vy }))

static func draw_back(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped and p._get_nat() != null:
		if p._get_nat().water_bubbles_bg(p.C, p.L, p.frame.light_x0, p.frame.light_x1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, int(PAL[1]), int(PAL[4])) != 0:
			p.frame.light_y0 = 0
			p.frame.light_y1 = p.h - 1
			p.frame.has_light = true
	else:
		for Y in range(int(TOP) - 2, 0):
			for X in range(-int(HALF), int(HALF)):
				var x := X + 0.5
				var y := Y + 0.5
				var sy := surface_y(x, ph)
				if y < sy:
					continue
				var e := 1.0 - M.smooth(HALF - 14.0, HALF, absf(x))
				var depth := (y - TOP) / -TOP
				p.blend(x, y, PAL[1], (0.22 + 0.22 * depth) * e)
				var s := shaft(x, y, ph) * (1.0 - depth * 0.7) * e
				if s > 0.05:
					p.light(x, y, PAL[4], 0.2 * s)
	for X in range(-int(HALF), int(HALF)):
		var x := X + 0.5
		var e := 1.0 - M.smooth(HALF - 14.0, HALF, absf(x))
		var s := shaft(x, -2.0, ph)
		var c := maxf(0.0, 1.0 - absf(M.sin(x * 0.42 + M.sin(x * 0.11 + ph * M.TAU * 2.0) * 2.2)) * 2.4)
		if s * c * e > 0.05:
			p.light(x, -1, PAL[5], 0.5 * s * c * e)
			p.light(x, -2, PAL[4], 0.25 * s * c * e)
			p.light(x, 0, PAL[4], 0.3 * s * c * e)
	var ST := L.rock()
	for q in [[-9, -1.5, 2.4], [-4, -1, 1.8], [3.5, -1.2, 2.2], [9, -1.4, 2.6], [0, -0.6, 1.4], [-12.5, -0.8, 1.6]]:
		var x0: float = q[0]
		var y0: float = q[1]
		var rr: float = q[2]
		p.shade(x0 - rr - 1, y0 - rr - 1, x0 + rr + 1, y0 + rr + 1, func(px: float, py: float, out) -> void:
			var dx := px - x0
			var dy := py - y0
			var d := sqrt(dx * 1.1 * (dx * 1.1) + dy * dy)
			if d > rr + 0.7 or py > 0:
				return
			out.c = ST[0] if d > rr else (ST[5] if dx + dy < -rr * 0.6 else (ST[3] if dx + dy < rr * 0.3 else ST[2])))
	for m in MOUTHS:
		p.px(m, -1, ST[0])

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var S: float = o.seed
	FLY.cycle(t, D, 26, S + 7, D, func(age: float, _life: float, r, _i: int) -> void:
		var x: float = r.range(-HALF + 6.0, HALF - 6.0) + M.sin((age / D) * M.TAU + r.range(0.0, M.TAU)) * 3.0
		var y: float = TOP + 6.0 + fmod(r.range(0.0, 86.0) + age * 4.0, 86.0)
		var s := shaft(x, y, ph)
		var tw := M.sin((age / D) * M.TAU * 3.0 + r.range(0.0, M.TAU))
		if tw < -0.3 and s < 0.2:
			return
		p.px(x, y, C.WHITE if s > 0.4 else (PAL[5] if tw > 0.6 else PAL[4]))
		if s > 0.4:
			p.glow(x, y, 3, PAL[5], 0.25 * s))
	bubbles_for(t, S, func(b: Dictionary) -> void:
		var sy := surface_y(b.x, ph)
		if b.y > sy + b.r:
			bubble(p, PAL, b.x, b.y, b.r, b.q, shaft(b.x, b.y, ph))
		else:
			var since: float = (sy + b.r - b.y) / b.vy
			if since < 0.12 and b.r >= 1.4:
				var a := PI
				while a <= M.TAU + 0.01:
					p.px(b.x + M.cos(a) * b.r, sy + M.sin(a) * b.r * 0.9, PAL[6])
					a += 0.4 / b.r
				p.px(b.x - b.r * 0.4, sy - b.r * 0.6, C.WHITE)
			elif since < (0.32 if b.r >= 1.4 else 0.2):
				var k := M.clamp((since - (0.12 if b.r >= 1.4 else 0.0)) / 0.2)
				var w := maxf(1.0, b.r + 1.0 + k * 4.0)
				var a := 0.0
				while a < PI:
					if M.sin(a) > 0.15:
						p.dot(b.x + M.cos(a) * w, sy + M.sin(a) * w * 0.3, C.WHITE if k < 0.4 else PAL[5], 1.2 - k)
					a += 0.5 / w
				if b.r >= 1.4 and k < 0.6:
					p.px(b.x - 2, sy - 2.0 - k * 4.0, PAL[6])
					p.px(b.x + 2, sy - 3.0 - k * 5.0, PAL[6]))
	for X in range(-int(HALF), int(HALF)):
		var x := X + 0.5
		var y := surface_y(x, ph)
		var e := 1.0 - M.smooth(HALF - 12.0, HALF, absf(x))
		var glint := M.sin(x * 0.37 - ph * M.TAU * 3.0) * M.sin(x * 0.13 + ph * M.TAU) > 0.55
		p.dot(X, y, C.WHITE if glint else PAL[5], e * 1.3)
		p.dot(X, y + 1, PAL[3], e * 1.3)
		if (X & 3) == 0:
			p.glow(x, y + 1, 7, PAL[5], (0.22 if glint else 0.1) * e)
