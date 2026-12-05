extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Rain splash",
	desc = "A low close-up on one puddle in the rain: big drops land in crowns that throw beads and a rebound jet, rings spread and interfere, a lamp's reflection wobbles on the water.",
	tags = ["water", "rain", "splash", "puddle", "close-up", "ambient", "loop"],
	size = Vector2i(176, 80),
	origin = Vector2i(88, 50),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		seed = 9,
	},
}

const D := 2.4
const SY := 0.3
const RX := 92.0
const G := 640.0
const N := 8
const LAMP := 34.0

static func drops(S: float) -> Array:
	var out := []
	for i in N:
		out.append({ x = (RNG.rand(i, S) - 0.5) * 120.0, z = (RNG.rand(i, S + 1) - 0.5) * 50.0, t0 = ((i + 0.25 * RNG.rand(i, S + 2)) / N) * D, H = 10.0 + 4.0 * RNG.rand(i, S + 3), J = 7.0 + 4.0 * RNG.rand(i, S + 4), spin = RNG.rand(i, S + 5) * M.TAU, i = i })
	return out

static func age_of(t: float, t0: float) -> float:
	return fmod(fmod(t - t0, D) + D, D)

static func ring_r(a: float) -> float:
	return 3.0 + 34.0 * M.pow(a / 1.8, 0.7)

static func ring_k(a: float) -> float:
	return 1.3 * M.pow(1.0 - a / 1.8, 1.3) * minf(1.0, a / 0.06) if a < 1.8 else 0.0

static func crown_h(a: float, H: float) -> float:
	return H * M.pow(M.sin(PI * M.clamp(a / 0.3)), 0.8) * (1.0 if a < 0.3 else 0.0)

static func crown_r(a: float) -> float:
	return 1.5 + 4.5 * sqrt(M.clamp(a / 0.3))

static func jet_h(a: float, J: float) -> float:
	return J * M.sin((PI * (a - 0.26)) / 0.3) if a > 0.26 and a < 0.56 else 0.0

static func field(x: float, z: float, list: Array) -> float:
	var h := 0.0
	for q in list:
		var dx: float = x - q.x
		if dx > q.R + 10.0 or dx < -q.R - 10.0:
			continue
		var d: float = sqrt(dx * dx + M.pow(z - q.z, 2.0)) - q.R
		var w: float = 3.6 + q.a * 3.0
		if d > 2.0 * w or d < -3.0 * w:
			continue
		h += q.k * M.cos(d * 1.1) * M.exp(-M.pow(d / w, 2.0))
	return h

static func crown(p, PAL: Array, q: Dictionary, a: float, back: bool) -> void:
	var h := crown_h(a, q.H)
	if h < 1.0:
		return
	var r0 := crown_r(a)
	var cy: float = q.z * SY
	for f in 10:
		var ang: float = q.spin + (f / 10.0) * M.TAU
		var s := M.sin(ang)
		if (s < 0.0) != back:
			continue
		var tip: float = h * (0.75 + 0.25 * RNG.rand(q.i, f, 7))
		var lean := 0.35 * tip
		var x0: float = q.x + M.cos(ang) * r0
		var y0: float = cy + s * r0 * SY
		var x1: float = q.x + M.cos(ang) * (r0 + lean)
		var y1: float = cy + s * (r0 + lean) * SY - tip
		if back:
			p.line(x0, y0, x1, y1, func(u: float, _v: float) -> int: return PAL[5] if u > 0.7 else PAL[3])
		else:
			p.line(x0, y0, x1, y1, func(u: float, _v: float) -> int: return C.WHITE if u > 0.75 else (PAL[6] if u > 0.35 else PAL[5]))
		if a > 0.08 and a < 0.17:
			p.px(x1, y1 - 1, PAL[5] if back else C.WHITE)
	if not back:
		p.glow(q.x, cy - h * 0.6, 6.0 + h * 0.6, PAL[5], 0.3 * (h / q.H))

static func draw_back(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var S: float = o.seed
	var ry := RX * SY
	var ph := t / D
	var list := []
	for q in drops(S):
		var a := age_of(t, q.t0)
		if a < 1.8:
			list.append({ x = q.x, z = q.z, a = a, R = ring_r(a), k = ring_k(a) })
	var done_nat := false
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var nd := list.size()
			var dxa := PackedFloat64Array()
			var dza := PackedFloat64Array()
			var daa := PackedFloat64Array()
			var dRa := PackedFloat64Array()
			var dka := PackedFloat64Array()
			dxa.resize(nd)
			dza.resize(nd)
			daa.resize(nd)
			dRa.resize(nd)
			dka.resize(nd)
			for di in nd:
				var qd: Dictionary = list[di]
				dxa[di] = float(qd.x)
				dza[di] = float(qd.z)
				daa[di] = float(qd.a)
				dRa[di] = float(qd.R)
				dka[di] = float(qd.k)
			var pp := PackedInt32Array()
			pp.resize(PAL.size())
			for pi in PAL.size():
				pp[pi] = int(PAL[pi])
			var sp: int = nat.water_rain_splash_puddle(p.C, p.L, p.frame.light_x0, p.frame.light_x1, pp, dxa, dza, daa, dRa, dka, nd, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph)
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			done_nat = true
	if not done_nat:
		for Y in range(int(floor(-ry)), int(ceil(ry))):
			var y := Y + 0.5
			var z := y / SY
			var act := []
			for q in list:
				if absf(z - q.z) <= q.R + 12.0:
					act.append(q)
			var far := (y + ry) / (2.0 * ry)
			var dash_w := (1.5 + far * 4.0) * (0.35 + 0.65 * (0.5 + 0.5 * M.sin(Y * 1.73 + ph * M.TAU * 3.0 + M.sin(Y * 0.61) * 3.0)))
			var h_prev := 0.0
			for X in range(-88, 88):
				var x := X + 0.5
				var d := M.pow(x / RX, 2.0) + M.pow(y / ry, 2.0)
				if d > 1.0:
					continue
				var edge := minf(1.0, (1.0 - d) * 6.0)
				p.blend(x, y, PAL[0], (0.62 + 0.2 * far) * edge)
				if far < 0.45:
					p.blend(x, y, PAL[2], 0.3 * (1.0 - far / 0.45) * edge)
				var h := field(x, z, act) if not act.is_empty() else 0.0
				var hx := h - h_prev
				h_prev = h
				if h > 0.24:
					p.blend(x, y, PAL[5] if h > 0.75 else PAL[4], minf(0.95, (h - 0.24) * 2.2) * edge)
				elif h < -0.4:
					p.blend(x, y, PAL[0], minf(0.85, (-h - 0.4) * 1.8) * edge)
				if x < LAMP - 14.0 or x > LAMP + 14.0:
					continue
				var lx := absf(x - LAMP - hx * 9.0 - M.sin(y * 0.8 + ph * M.TAU * 2.0) * 1.4)
				if lx < dash_w:
					var k := (1.0 - lx / dash_w) * edge
					p.px(X, Y, C.WHITE if k > 0.72 else (PAL[6] if k > 0.35 else PAL[5]))
					p.light(x, y, PAL[5], 0.2 * k)
	for X in range(-82, 82):
		var x := X + 0.5
		var y := -sqrt(maxf(0.0, 1.0 - M.pow(x / RX, 2.0))) * ry
		p.px(X, y + 0.5, PAL[6] if absf(x - LAMP) < 10.0 else PAL[3])
	for q in drops(S):
		crown(p, PAL, q, age_of(t, q.t0), true)

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var S: float = o.seed
	for q in drops(S):
		var a := age_of(t, q.t0)
		var cy: float = q.z * SY
		var pre := D - a
		if pre < 0.14 and cy - pre * 520.0 - 10.0 > -48.0:
			var y := cy - pre * 520.0
			p.line(q.x, y - 10.0, q.x, y - 4.0, PAL[4])
			p.line(q.x, y - 4.0, q.x, y, PAL[6])
		if a < 0.05:
			p.px(q.x, cy, C.WHITE)
			p.glow(q.x, cy - 2.0, 12, PAL[5], 0.5 * (1.0 - a / 0.05))
		crown(p, PAL, q, a, false)
		if a > 0.16 and a < 0.8:
			for f in [0, 2, 4, 6, 8]:
				var ang: float = q.spin + (f / 10.0) * M.TAU
				var tip: float = crown_h(0.16, q.H) * (0.75 + 0.25 * RNG.rand(q.i, f, 7))
				var r0: float = crown_r(0.16) + tip * 0.35
				var v: float = 22.0 + 18.0 * RNG.rand(q.i, f, 8)
				var vh: float = 40.0 + 30.0 * RNG.rand(q.i, f, 9)
				var tt := a - 0.16
				var hh := tip + vh * tt - 0.5 * G * tt * tt
				var bx: float = q.x + M.cos(ang) * (r0 + v * tt)
				var bz: float = q.z + M.sin(ang) * (r0 + v * tt)
				var by: float = bz * SY
				if hh > 0.0:
					L.bead(p, bx, by - hh, M.cos(ang) * v, -(vh - G * tt) + M.sin(ang) * v * SY, 2 if RNG.rand(q.i, f, 10) < 0.4 else 1, PAL)
				else:
					var land := (vh + sqrt(vh * vh + 2.0 * G * tip)) / G
					var since := tt - land
					if since < 0.05:
						p.px(bx, by, C.WHITE)
					if since < 0.35:
						L.ring(p, bx, by, 1.0 + since * 12.0, SY, 1.0 - since / 0.35, PAL, { n = 1, half = 1, seed = q.i * 10 + f })
		var jh := jet_h(a, q.J)
		if jh > 0.8:
			p.line(q.x, cy - 1.0, q.x, cy - jh, func(u: float, _v: float) -> int: return C.WHITE if u > 0.6 else PAL[6])
			p.px(q.x + 1.0, cy - 1.0, PAL[5])
			if a < 0.41:
				p.circle(q.x, cy - jh - 0.5, 1.2, PAL[6])
			p.glow(q.x, cy - jh * 0.6, 6, PAL[5], 0.3)
		var ba := a - 0.41
		var bh: float = q.J + 1.0 + 24.0 * ba - 0.5 * G * ba * ba
		if ba > 0.0 and bh > 0.0:
			p.circle(q.x, cy - bh, 1.1, PAL[6])
			p.px(q.x, cy - bh - 1.0, C.WHITE)
	for q in drops(S):
		var a := age_of(t, q.t0)
		if a < 1.8:
			L.ring(p, q.x, q.z * SY, ring_r(a), SY, 0.75 * ring_k(a), PAL, { n = 1, half = 1, hot = a < 0.1, seed = q.i, wob = 0.5 + a })
	FLY.cycle(t, D, 16, S + 20, 0.5, func(age: float, _life: float, r, _i: int) -> void:
		var x: float = r.range(-80.0, 80.0)
		var z: float = r.range(-26.0, 26.0)
		var y: float = z * SY
		var s: float = age - 0.1
		if s < 0.0:
			var yy: float = y - (0.1 - age) * 600.0
			if yy - 6.0 < -48.0:
				return
			p.line(x, yy - 6.0, x, yy, func(u: float, _v: float) -> int: return PAL[5] if u > 0.6 else PAL[3])
		elif s < 0.4 and M.pow(x / RX, 2.0) + M.pow(y / (RX * SY), 2.0) < 0.9:
			if s < 0.04:
				p.px(x, y, PAL[6])
			L.ring(p, x, y, 1.0 + s * 9.0, SY, 0.8 * (1.0 - s / 0.4), PAL, { n = 1, half = 1, seed = 40 }))
	p.glow(LAMP, -6, 30, PAL[4], 0.16)
