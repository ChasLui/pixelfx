extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Whirlpool",
	desc = "Seen from above, dark water winds into a vortex: foam arms spiral in, darkening as they're drawn down into a deep eye with a lit far rim, flecks of foam circling in after them.",
	tags = ["water", "whirlpool", "vortex", "maelstrom", "swirl", "top-down", "loop"],
	size = Vector2i(128, 84),
	origin = Vector2i(64, 42),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		seed = 5,
	},
}

const D := 3.0
const R := 60.0
const SY := 0.6
const K := 2.4
const EYE := 0.16

static func foam(rho: float, th: float, ph: float) -> float:
	var s := M.log(maxf(rho, 0.02))
	var a := th + K * s + ph * M.TAU
	var b := th + K * 1.35 * s + ph * M.TAU * 2.0
	var one := M.pow(0.5 + 0.5 * M.cos(7.0 * a + 0.9 * M.sin(3.0 * a + s * 4.0)), 26.0)
	var two := M.pow(0.5 + 0.5 * M.cos(11.0 * b + 1.3), 34.0) * 0.7
	var three := M.pow(0.5 + 0.5 * M.cos(17.0 * (th + K * 0.8 * s + ph * M.TAU * 3.0)), 30.0) * 0.8 * maxf(0.0, 1.0 - (rho - EYE) * 2.2)
	var dash := 0.55 + 0.45 * M.sin(s * 22.0 - ph * M.TAU * 4.0 + a * 2.0)
	return (one + two + three) * dash

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var ry := R * SY
	p.shade(-R, -ry, R, ry, func(x: float, y: float, out) -> void:
		var dx := x / R
		var dy := y / ry
		var rho := sqrt(dx * dx + dy * dy)
		if rho > 1.0:
			return
		var th := M.atan2(dy, dx)
		if rho < EYE:
			var far := -dy / rho
			var wall := (rho / EYE - 0.35) / 0.65
			if far > 0.0:
				out.c = (PAL[5] if far > 0.6 else PAL[4]) if wall > 0.8 else (PAL[3] if wall > 0.45 else (PAL[2] if wall > 0.15 else PAL[0]))
			else:
				out.c = PAL[2] if wall > 0.85 and far > -0.5 else PAL[0]
			return
		var k := (rho - EYE) / (1.0 - EYE)
		var fade := 1.0 - M.smooth(0.62, 1.0, k)
		p.blend(x, y, PAL[0] if k < 0.25 else PAL[1], (0.75 - 0.25 * k) * (1.0 - M.smooth(0.8, 1.0, k)))
		if k > 0.3 and k < 0.8:
			p.blend(x, y, PAL[2], 0.18 * M.sin((PI * (k - 0.3)) / 0.5))
		if k < 0.035:
			var g := 0.5 + 0.5 * M.cos(th * 9.0 - ph * M.TAU * 6.0)
			out.c = C.WHITE if g > 0.7 else (PAL[6] if g > 0.3 else PAL[4])
			return
		var I := foam(rho, th, ph) * fade * minf(1.0, (k - 0.08) * 4.0) * (0.45 + 0.55 * M.sin(PI * minf(1.0, k * 1.25)))
		if I > 0.12:
			out.c = C.WHITE if I > 0.75 else (PAL[6] if I > 0.45 else (PAL[5] if I > 0.25 else PAL[4]))
			if I > 0.25:
				out.l = PAL[5]
				out.k = 0.08 + 0.14 * minf(1.0, I))
	FLY.cycle(t, D, 30, o.seed, func(g) -> float: return g.range(1.2, 2.2), func(age: float, life: float, r, _i: int) -> void:
		var u := age / life
		var rho: float = 0.8 - 0.62 * u * u
		var a0: float = r.range(0.0, M.TAU)
		var th: float = a0 - K * M.log(rho)
		var ang: float = th - age * (1.5 + 2.2 / rho)
		var x: float = M.cos(ang) * rho * R
		var y: float = M.sin(ang) * rho * ry
		var ang2: float = ang + 0.12 / rho
		var x2: float = M.cos(ang2) * rho * R
		var y2: float = M.sin(ang2) * rho * ry
		if u > 0.85 and r.next() < (u - 0.85) * 6.0:
			return
		p.line(x2, y2, x, y, PAL[5] if u < 0.2 else (C.WHITE if u < 0.6 else PAL[6])))
	FLY.cycle(t, D, 8, o.seed + 3, func(g) -> float: return g.range(0.25, 0.45), func(age: float, life: float, r, _i: int) -> void:
		var rho: float = r.range(0.35, 0.8)
		var th: float = r.range(0.0, M.TAU) - age * 2.5
		var k := M.sin((PI * age) / life)
		var x := M.cos(th) * rho * R
		var y := M.sin(th) * rho * ry
		if foam(rho, th, ph) < 0.35:
			return
		p.px(x, y, C.WHITE)
		if k > 0.55:
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(x + d[0], y + d[1], PAL[6])
		p.glow(x, y, 5, PAL[5], 0.4 * k))
	p.glow(0, 0, R * 0.9, PAL[4], 0.2)
	p.glow(0, 0, R * EYE * 1.6 + 6.0, PAL[5], 0.28)
	p.glow(0, -ry * EYE * 0.8, 14, PAL[5], 0.32)
