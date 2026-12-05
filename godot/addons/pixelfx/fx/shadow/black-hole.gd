extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Black hole",
	desc = "A tilted disk of banded rings turns round a black hole, its far side bent up over the top and under the bottom; debris spirals in, stretches and is swallowed.",
	tags = ["shadow", "black-hole", "void", "space", "gravity", "dark", "magic", "loop"],
	size = Vector2i(184, 132),
	origin = Vector2i(92, 124),
	duration = 4.0,
	loop = true,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, rock = ["#120d1c", "#2e2440", "#544468", "#857399"], seed = 4 },
}

const Y := -70.0
const RS := 13.5
const LENS := 17.5
const SI := 0.25
const SI_ARCH := 0.46
const TILT := -0.14
const D := 4.0
const ROUT := 60.0

const BANDS := [
	{ r0 = 18.0, r1 = 24.0, n = 5.0, hot = 1.35, k = 0.3 },
	{ r0 = 26.0, r1 = 34.0, n = 3.0, hot = 0.92, k = 1.9 },
	{ r0 = 35.5, r1 = 46.0, n = 2.0, hot = 0.64, k = 3.7 },
	{ r0 = 47.5, r1 = 60.0, n = 1.0, hot = 0.42, k = 5.2 },
]

const BAYER_RAW := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var ICE: int = C.hex("#e4f7ff")

static func disk(X: float, Z: float, t: float):
	var rho: float = sqrt(X * X + Z * Z)
	for b in BANDS:
		if rho < b.r0 or rho > b.r1:
			continue
		var w: float = (rho - b.r0) / (b.r1 - b.r0)
		var ph: float = M.atan2(Z, X) - (M.TAU * b.n * t) / D
		var streak: float = 0.62 + 0.22 * M.cos(7.0 * ph + rho * 0.8 + b.k) + 0.16 * M.cos(13.0 * ph - rho * 1.6 + b.k * 2.0)
		var lane: float = 0.72 + 0.28 * M.cos(rho * 2.3 + b.k)
		var edge: float = M.smooth(0.0, 0.18, w) * (1.0 - M.smooth(0.78, 1.0, w))
		return { I = b.hot * streak * lane * (0.35 + 0.65 * edge), dop = -X / rho }
	return null

static func hole(p, pal: Array, t: float, pulse: float) -> void:
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var pp := PackedInt32Array()
			pp.resize(pal.size())
			for pi in pal.size():
				pp[pi] = int(pal[pi])
			var sp: int = nat.shadow_black_hole(p.C, p.L, p.frame.light_x0, p.frame.light_x1, pp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, pulse, ICE)
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var RAMP := [pal[1], pal[2], pal[3], pal[4], pal[5], pal[6], pal[7], C.WHITE]
	var n: int = RAMP.size()
	var W: float = ROUT + 2.0
	var H := 42.0
	var ct: float = M.cos(TILT)
	var st: float = M.sin(TILT)
	p.shade(-W, Y - H, W, Y + H, func(x: float, y: float, out) -> void:
		var dx: float = x
		var dy: float = y - Y
		var u: float = dx * ct + dy * st
		var v: float = -dx * st + dy * ct
		var r: float = sqrt(u * u + v * v)
		var s = null
		if v > 0.0:
			s = disk(u, -v / SI, t)
		if s == null and r > RS:
			var k: float = 1.0 - (LENS * LENS) / (r * r)
			var bu: float = u * k
			var bv: float = v * k
			var si: float = SI_ARCH if k > 0.0 else SI
			if -bv / si > 0.0:
				s = disk(bu, -bv / si, t)
		if s == null or s.I < 0.06:
			if r < RS - 0.4:
				out.c = pal[0]
				return
			if r < RS + 0.7:
				var a: float = M.atan2(v, u)
				var f: float = 0.5 + 0.5 * M.cos(3.0 * a + (M.TAU * 2.0 * t) / D) + pulse * 0.4
				out.k = 0.3
				out.c = C.WHITE if f > 0.55 else pal[7]
				return
			return
		var I: float = s.I * 1.3 * (1.0 + 0.55 * s.dop) * (1.0 + 0.25 * pulse)
		var f2: float = M.clamp(I) * (n - 1)
		var i: int = int(floor(f2))
		var thr: float = (BAYER_RAW[((int(floor(y)) & 3) << 2) | (int(floor(x)) & 3)] + 0.5) / 16.0
		if f2 - i > thr:
			i = mini(n - 1, i + 1)
		if i == 0 and I < 0.12:
			return
		var c: int = RAMP[i]
		if s.dop > 0.35 and i >= n - 3:
			c = C.mix(c, ICE, minf(1.0, (s.dop - 0.35) * 2.0))
		if s.dop < -0.4 and i >= 2 and i < n - 2:
			c = C.mix(c, pal[3], 0.35)
		if i >= n - 4 and ((int(floor(x)) + int(floor(y))) & 1) == 0:
			out.k = 0.3 * minf(1.0, I - 0.35)
		out.c = c)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	p.glow(0, -1, 44, C8[4], 0.12)
	p.glow(0, Y, 80, C8[4], 0.32)
	p.glow(0, Y, 46, C.mix(C8[6], C8[5], 0.5), 0.45)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var KR := C.fit(o.rock, 4)
	var S = o.seed
	var pulse: float = M.pow(maxf(0.0, M.cos((M.TAU * 2.0 * t) / D)), 12.0)
	var ct: float = M.cos(TILT)
	var st: float = M.sin(TILT)
	FLY.cycle(t, D, 10, S + 3, func(r) -> float: return r.range(1.6, 2.6), func(age: float, L: float, r, _i: int) -> void:
		var x0: float = r.range(-60, 60)
		var u: float = M.pow(age / L, 1.5)
		var sgn: float = sign(x0)
		if sgn == 0.0:
			sgn = 1.0
		var tx: float = sgn * r.range(40, 56)
		var ty: float = Y + r.range(4, 9)
		var x: float = x0 + (tx - x0) * u
		var y: float = -1.0 + (ty + 1.0) * u - M.sin(PI * u) * 10.0
		p.px(x, y, KR[3] if u > 0.6 else KR[2])
		if age < 0.25:
			p.disc(x0, -1.5, 2.0 + age * 8.0, KR[2], 0.4 * (1.0 - age / 0.25)))
	hole(p, C8, t, pulse)
	FLY.cycle(t, D, 40, S + 7, func(r) -> float: return r.range(0.5, 0.9), func(age: float, L: float, r, _i: int) -> void:
		var a0: float = r.range(0, M.TAU)
		var d0: float = r.range(48, 76)
		var q: float = M.pow(age / L, 1.6)
		var d: float = RS + 2.0 + (d0 - RS - 2.0) * (1.0 - q)
		var a: float = a0 + 0.9 * q
		var x: float = M.cos(a) * d * 1.15
		var y: float = Y + M.sin(a) * d * 0.75
		var q2: float = M.pow(maxf(0.0, age - 0.09) / L, 1.6)
		var d2: float = RS + 2.0 + (d0 - RS - 2.0) * (1.0 - q2)
		var a2: float = a0 + 0.9 * q2
		var y2: float = Y + M.sin(a2) * d2 * 0.75
		if d < RS + 3.0 or y > -3.0 or y < -120.0 or y2 < -120.0 or absf(x) > 90.0:
			return
		var col = r.pick([C.WHITE, C8[7], C8[6], C8[5]])
		p.line(M.cos(a2) * d2 * 1.15, Y + M.sin(a2) * d2 * 0.75, x, y, func(u2: float, _ang: float) -> int: return col if u2 > 0.6 else C8[4], minf(1.0, age * 6.0))
		p.glow(x, y, 3, col, 0.3))
	FLY.cycle(t, D, 22, S, func(r) -> float: return r.range(1.4, 2.4), func(age: float, L: float, r, _i: int) -> void:
		var ph0: float = r.range(0, M.TAU)
		var rho0: float = r.range(58, 80)
		var hgt: float = r.range(-8, 8)
		var size: float = r.range(1.6, 2.8)
		var at := func(aa: float) -> Dictionary:
			var q: float = M.clamp(aa / L)
			var rho: float = RS + 1.0 + (rho0 - RS - 1.0) * (1.0 - M.pow(q, 1.5))
			var ph: float = ph0 + 2.4 * M.pow(q, 1.6) * (1.0 + 1.5 * q)
			var X: float = M.cos(ph) * rho
			var Z: float = M.sin(ph) * rho
			var sx: float = X
			var sy: float = -Z * SI + hgt * (1.0 - q)
			return { x = sx * ct - sy * st, y = Y + sx * st + sy * ct, Z = Z, rho = rho }
		var a: Dictionary = at.call(age)
		var b: Dictionary = at.call(age - 0.04)
		var hidden: bool = a.Z > 0.0 and sqrt(a.x * a.x + M.pow(a.y - Y, 2.0)) < RS + 1.0
		if hidden:
			return
		if a.rho < RS + 3.0:
			p.px(a.x, a.y, C.WHITE)
			p.glow(a.x, a.y, 6, C8[6], 0.6)
			return
		var heat: float = 1.0 - M.smooth(16.0, 34.0, a.rho)
		var ln: float = 1.0 + heat * 7.0
		if heat > 0.05:
			var dx: float = a.x - b.x
			var dy: float = a.y - b.y
			var l: float = sqrt(dx * dx + dy * dy)
			if l == 0.0:
				l = 1.0
			p.line(a.x - (dx / l) * ln, a.y - (dy / l) * ln, a.x, a.y, func(u2: float, _ang: float) -> int: return C.WHITE if u2 > 0.7 else (C8[6] if u2 > 0.35 else C8[4]))
			p.glow(a.x, a.y, 4, C8[6], 0.4 * heat)
		else:
			var dd: float = sqrt(a.x * a.x + M.pow(a.y - Y, 2.0))
			if dd == 0.0:
				dd = 1.0
			var lx: float = -a.x / dd
			var ly: float = -(a.y - Y) / dd
			var c2: Dictionary = at.call(age - 0.09)
			var d3: Dictionary = at.call(age - 0.15)
			p.px(b.x, b.y, C8[3])
			p.dot(c2.x, c2.y, C8[3], 0.7)
			p.dot(d3.x, d3.y, C8[2], 0.5)
			var s2: bool = size > 2.2
			p.px(a.x, a.y, KR[2])
			p.px(a.x + 1, a.y, KR[1])
			p.px(a.x, a.y + 1, KR[1])
			if s2:
				p.px(a.x + 1, a.y + 1, KR[0])
				p.px(a.x - 1, a.y, KR[1])
				p.px(a.x, a.y - 1, KR[2])
			p.px(a.x + M.jround(lx * 1.4), a.y + M.jround(ly * 1.4), C8[6] if s2 else C8[5])
			p.glow(a.x, a.y, 4, C8[5], 0.15))
	LIB.halo(p, 0, Y, RS - 0.4, RS + 4.0, C8[6], 0.35 + 0.3 * pulse)
	LIB.unlight(p, -RS, Y - RS, RS, Y + RS, func(x: float, y: float) -> bool:
		var dx: float = x
		var dy: float = y - Y
		var v: float = -dx * st + dy * ct
		var u: float = dx * ct + dy * st
		return u * u + v * v < M.pow(RS - 0.6, 2.0) and not (v > 0.0 and disk(u, -v / SI, t) != null))
