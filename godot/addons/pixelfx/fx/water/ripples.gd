extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Ripples",
	desc = "A drop plinks on still dark water and rings spread out across it at a low angle: the swell of each ring catches the light, crests glint, and they fade into the calm.",
	tags = ["water", "ripples", "rings", "surface", "pond", "ambient", "loop"],
	size = Vector2i(136, 52),
	origin = Vector2i(68, 30),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		seed = 2,
	},
}

const D := 2.0
const SY := 0.26
const EVERY := 0.5
const LIFE := 2.0
const RMAX := 60.0
const PATCH := 64.0

static func radius(a: float) -> float:
	return 2.0 + (RMAX - 2.0) * M.ease("outCubic", a / LIFE)

static func power(a: float) -> float:
	return M.pow(1.0 - a / LIFE, 1.5) * minf(1.0, a / 0.08)

static func alive(t: float) -> Array:
	var out := []
	for k in int(LIFE / EVERY):
		var a := fmod(fmod(t - k * EVERY, D) + D, D)
		if a < LIFE:
			out.append([a, int(M.jround(fmod(fmod(t - a, D) + D, D) / EVERY))])
	return out

static func surface(p, PAL: Array, t: float) -> void:
	var rs := []
	for e in alive(t):
		var a: float = e[0]
		rs.append([radius(a), power(a), 3.0 + a * 2.2])
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			var nr := rs.size()
			var rs_f := PackedFloat64Array()
			rs_f.resize(maxi(3, nr * 3))
			for ri in nr:
				var q: Array = rs[ri]
				rs_f[ri * 3 + 0] = float(q[0])
				rs_f[ri * 3 + 1] = float(q[1])
				rs_f[ri * 3 + 2] = float(q[2])
			nat.water_ripples_surface(p.C, pal_i, rs_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, nr]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, PATCH, SY]))
			return
	for Y in range(int(floor(-PATCH * SY)), int(ceil(PATCH * SY))):
		for X in range(-int(PATCH), int(PATCH)):
			var x := X + 0.5
			var y := Y + 0.5
			var z := y / SY
			var r := sqrt(x * x + z * z)
			var e := r / PATCH
			if e > 1.0:
				continue
			var edge := 1.0 - M.smooth(0.6, 1.0, e)
			p.blend(x, y, PAL[1], 0.55 * edge)
			var slope := 0.0
			for q in rs:
				var R: float = q[0]
				var k: float = q[1]
				var w: float = q[2]
				var d := r - R
				if d > 2.2 * w or d < -2.2 * w:
					continue
				slope += k * M.exp(-M.pow(d / w, 2.0)) * -M.sin(d * 1.15) * 1.15
			if slope == 0.0:
				continue
			var face := slope * (-(x * -0.55 + z * -0.84) / maxf(1.0, r))
			if face > 0.18:
				p.blend(x, y, PAL[5] if face > 0.6 else PAL[4], minf(0.9, (face - 0.18) * 2.2) * edge)
			elif face < -0.25:
				p.blend(x, y, PAL[0], minf(0.8, (-face - 0.25) * 2.0) * edge)

static func rings(p, PAL: Array, t: float, half: int) -> void:
	for e in alive(t):
		var a: float = e[0]
		var i: int = e[1]
		L.ring(p, 0.0, 0.0, radius(a), SY, 0.85 * power(a), PAL, { n = 2, gap = 3.0 + a * 1.4, half = half, hot = a < 0.14, glint = (power(a) if half > 0 and a > 0.1 else 0.0), seed = i + 1, wob = 0.4 + a * 1.1 })

static func draw_back(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	surface(p, PAL, t)
	rings(p, PAL, t, -1)

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	rings(p, PAL, t, 1)
	for e in alive(t):
		var a: float = e[0]
		if a < 0.08:
			p.px(0, 0, C.WHITE)
			p.px(-1, 0, PAL[6])
			p.px(1, 0, PAL[6])
			p.glow(0, 0, 8, PAL[5], 0.5 * (1.0 - a / 0.08))
		var b := a - 0.04
		var h := 90.0 * b - 0.5 * 700.0 * b * b
		if b > 0.0 and h > 0.0:
			p.px(0, -h, C.WHITE)
			p.px(0, -h + 1, PAL[5])
	FLY.cycle(t, D, 10, o.seed + 5, func(g) -> float: return g.range(0.25, 0.45), func(age: float, life: float, r, _i: int) -> void:
		var all := alive(t)
		var pick: Array = all[int(floor(r.next() * all.size()))] if not all.is_empty() else [0.0]
		var a: float = pick[0]
		var ang: float = r.range(0.3, PI - 0.3)
		var R := radius(a)
		var k := M.sin((PI * age) / life) * power(a)
		if k < 0.15 or R < 6.0:
			return
		var x := M.cos(ang) * R
		var y := M.sin(ang) * R * SY
		p.px(x, y, C.WHITE)
		if k > 0.5:
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(x + d[0], y + d[1], PAL[6])
		p.glow(x, y, 5, PAL[5], 0.4 * k))
	p.glow(0, 0, 40, PAL[4], 0.14)
	p.glow(0, 0, 14, PAL[5], 0.12)
