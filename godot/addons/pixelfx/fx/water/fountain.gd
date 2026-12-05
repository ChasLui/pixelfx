extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Fountain",
	desc = "A stone basin; a jet rises from its spout and blooms into glassy arcs that break into beads, fall back and plink into the water with rings.",
	tags = ["water", "fountain", "jet", "basin", "prop", "ambient", "loop"],
	size = Vector2i(120, 104),
	origin = Vector2i(60, 96),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		seed = 3,
	},
}

const D := 2.0
const SY := 0.34
const G := 600.0
const RIM := 10.0
const RX := 36.0
const IN := 29.5
const JET := 54.0
const ARCS := 12
const BY := -RX * SY
const LEVEL := RIM - 1.2

static func in_ell(x: float, y: float, rx: float, cy: float) -> bool:
	return M.pow(x / rx, 2.0) + M.pow((y - cy) / (rx * SY), 2.0) <= 1.0

static func arcs(S: float) -> Array:
	var out := []
	for i in ARCS:
		var a := ((i + 0.5) / ARCS) * M.TAU + RNG.rand(i, S) * 0.25
		var vr := 38.0 + 14.0 * RNG.rand(i, S + 1)
		var vh := 30.0 + 26.0 * RNG.rand(i, S + 2)
		var tl := (vh + sqrt(vh * vh + 2.0 * G * (JET - LEVEL))) / G
		out.append({ a = a, vr = vr, vh = vh, tl = tl, ca = M.cos(a), sa = M.sin(a) })
	return out

static func along(q: Dictionary, tau: float) -> Array:
	var r: float = q.vr * tau
	var h: float = JET + q.vh * tau - 0.5 * G * tau * tau
	return [q.ca * r, BY + q.sa * r * SY - h, h]

static func basin(p, ST: Array, half: int) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var st_i := PackedInt32Array()
			st_i.resize(ST.size())
			for si in ST.size():
				st_i[si] = int(ST[si])
			nat.water_fountain_basin_pool(p.C, p.L, p._lx0, p._lx1, st_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, half]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, RX, IN, BY, RIM, LEVEL, SY, 0.0]))
			return
	var cy := BY - RIM
	var ry := RX * SY
	p.shade(-RX - 1, cy - ry - 1, RX + 1, 1, func(x: float, y: float, out) -> void:
		if in_ell(x, y, RX, cy):
			if in_ell(x, y, IN, cy):
				return
			var near: bool = y > cy
			if near != (half > 0):
				return
			var outer := not in_ell(x, y - 1, RX, cy) or not in_ell(x, y + 1, RX, cy) or not in_ell(x - 1, y, RX, cy) or not in_ell(x + 1, y, RX, cy)
			var inner := in_ell(x, y - 1, IN, cy) or in_ell(x, y + 1, IN, cy) or in_ell(x - 1, y, IN, cy) or in_ell(x + 1, y, IN, cy)
			var a := M.atan2((y - cy) / ry, x / RX)
			var lit := -M.cos(a) * 0.65 - M.sin(a) * 0.45
			out.c = ST[0] if outer else (ST[2] if y < cy else ST[1]) if inner else (ST[5] if lit > 0.4 else (ST[4] if lit > -0.05 else (ST[3] if lit > -0.45 else ST[2])))
			return
		if half < 0 or absf(x) >= RX:
			return
		var dx := x / RX
		var top := cy + sqrt(1.0 - dx * dx) * ry
		var base := top + RIM
		if y < top or y > base:
			return
		var u := M.asin(M.clamp(dx)) * RX * 0.62
		var row := y - top
		var course := 1 if row > RIM * 0.5 else 0
		var joint := fmod(fmod((u + 40.0 + course * 4.5) / 9.0, 1.0) + 1.0, 1.0) < 0.1
		out.c = ST[0] if (y > base - 1.0 or absf(x) > RX - 1.0 or row < 1.0) else (ST[1] if (joint or absf(row - RIM * 0.5) < 0.5) else (ST[4] if dx < -0.4 else (ST[3] if dx < 0.3 else ST[2])))
		if row >= 1.0 and row < 2.0 and not joint:
			out.c = ST[2] if dx < 0.0 else ST[1])

static func pool(p, PAL: Array, ph: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			var sp: int = nat.water_fountain_basin_pool(p.C, p.L, p._lx0, p._lx1, pal_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, RX, IN, BY, RIM, LEVEL, SY, ph]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var rx := IN
	var ry := rx * SY
	var cy := BY - LEVEL
	var T := ph * M.TAU
	for Y in range(int(floor(cy - ry)), int(ceil(cy + ry))):
		for X in range(-int(ceil(rx)), int(rx)):
			var x := X + 0.5
			var y := Y + 0.5
			var dx := x / rx
			var dy := (y - cy) / ry
			var d := dx * dx + dy * dy
			if d > 1.0:
				continue
			p.blend(x, y, PAL[3] if dy < -0.55 else PAL[1], 0.8 if dy < -0.55 else 0.85)
			var u := x * 0.25 + 1.6 * M.sin(y * 0.6 + T)
			var w := y * 0.7 + 1.6 * M.sin(x * 0.14 - T * 2.0)
			var f := maxf(0.0, 1.0 - absf(M.sin(u) + M.sin(w)) * 2.6) * (1.0 - d)
			if f > 0.35:
				p.light(x, y, PAL[5], 0.3 * f)

static func arc(p, PAL: Array, q: Dictionary, ph: float, back: bool) -> void:
	var prev = null
	var tau := 0.0
	while tau <= q.tl:
		var xy: Array = along(q, tau)
		var u: float = tau / q.tl
		if prev != null and u < 0.66:
			var c: int = (PAL[5] if u < 0.25 else PAL[4]) if back else (C.WHITE if u < 0.2 else (PAL[6] if u < 0.45 else PAL[5]))
			p.line(prev[0], prev[1], xy[0], xy[1], c)
		prev = [xy[0], xy[1]]
		tau += 0.012
	for k in 6:
		var u: float = fmod(ph * 2.0 + k / 6.0, 1.0) * 0.42 + 0.58
		var xy: Array = along(q, u * q.tl)
		var vy: float = (q.vh - G * (u * q.tl)) * -1.0 + q.sa * q.vr * SY
		var s := 1 if back else (2 if k % 3 == 0 else 1)
		var ramp: Array = [PAL[0], PAL[1], PAL[2], PAL[2], PAL[3], PAL[4], PAL[5], PAL[5]] if back else PAL
		L.bead(p, xy[0], xy[1], q.ca * q.vr, vy, s, ramp)
	var g: float = fmod(ph * 4.0 + q.a, 1.0) * 0.6
	var gxy := along(q, g * q.tl)
	p.px(gxy[0], gxy[1], C.WHITE)
	if not back:
		p.glow(gxy[0], gxy[1], 3, PAL[5], 0.3)

static func draw_back(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var S: float = o.seed
	var ST := L.rock()
	var Q := arcs(S)
	basin(p, ST, -1)
	pool(p, PAL, ph)
	for q in Q:
		if q.sa < 0.0:
			arc(p, PAL, q, ph, true)

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var S: float = o.seed
	var ST := L.rock()
	var Q := arcs(S)
	var T := ph * M.TAU
	p.shade(-3.5, BY - 16.0, 3.5, BY - LEVEL + 0.5, func(x: float, y: float, out) -> void:
		var w := 3.4 if y < BY - 14.0 else 2.2
		if absf(x) > w:
			return
		out.c = ST[0] if (absf(x) > w - 0.8 or y < BY - 15.5) else (ST[4] if x < -0.6 else (ST[3] if x < 0.8 else ST[2])))
	p.shade(-3, BY - JET - 1.0, 3, BY - 16.0, func(x: float, y: float, out) -> void:
		var v := (BY - 16.0 - y) / (JET - 16.0)
		var sway := M.sin(T * 2.0 + v * 5.0) * 0.5 * v
		var w := 1.3 + 0.5 * v + 0.3 * M.sin(T * 3.0 + y * 0.4)
		var q := (x - sway) / w
		if absf(q) > 1.0:
			return
		var n := M.tile_noise(x * 0.9, y * 0.15 + ph * 16.0, 0, 16, S)
		out.c = PAL[6] if q < -0.4 else (C.WHITE if n > -0.3 else PAL[6]) if q < 0.35 else PAL[5])
	p.circle(0, BY - JET - 1.0, 2.4, PAL[6])
	p.circle(-0.4, BY - JET - 1.5, 1.4, C.WHITE)
	p.glow(0, BY - JET, 22, PAL[5], 0.46 + 0.06 * M.sin(T * 4.0))
	p.glow(0, BY - JET - 1.0, 8, C.WHITE, 0.3)
	FLY.cycle(t, D, 10, S + 30, func(g) -> float: return g.range(0.2, 0.35), func(age: float, life: float, r, _i: int) -> void:
		var aq: Dictionary = Q[int(floor(r.next() * ARCS))]
		var axy: Array = along(aq, r.range(0.1, 0.7) * aq.tl)
		var k := M.sin((PI * age) / life)
		if aq.sa < -0.3:
			return
		p.px(axy[0], axy[1], C.WHITE)
		if k > 0.6:
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(axy[0] + d[0], axy[1] + d[1], PAL[6])
		p.glow(axy[0], axy[1], 5, PAL[5], 0.4 * k))
	for i in 4:
		p.px(M.sin(T * 3.0 + i * 1.7) * 2.5, BY - 16.0 - (i % 2), PAL[6] if i % 2 else C.WHITE)
	for q in Q:
		if q.sa >= 0.0:
			arc(p, PAL, q, ph, false)
	for i in Q.size():
		var q: Dictionary = Q[i]
		var f: float = fmod(ph * 2.0 + RNG.rand(i, S + 9), 1.0)
		var xy: Array = along(q, q.tl)
		L.ring(p, xy[0], xy[1], 2.0 + f * 8.0, SY, 0.8 * M.pow(1.0 - f, 1.3), PAL, { n = 1, half = 1, seed = i })
		var g: float = fmod(ph * 6.0 + RNG.rand(i, S + 10), 1.0)
		if g < 0.15:
			p.px(xy[0], xy[1] - 1, C.WHITE)
		if g < 0.3 and q.sa > -0.2:
			p.line(xy[0], xy[1] - 1, xy[0] + (RNG.rand(i, S + 11) - 0.5) * 2.0, xy[1] - 1.0 - 3.0 * (1.0 - g / 0.3), PAL[6])
		p.glow(xy[0], xy[1], 6, PAL[5], 0.18 * (1.0 - g))
	basin(p, ST, 1)
	FLY.cycle(t, D, 16, S + 20, func(g) -> float: return g.range(0.8, 1.4), func(age: float, life: float, r, _i: int) -> void:
		var k := age / life
		var a: float = r.range(0.0, M.TAU)
		var rr: float = r.range(4.0, 20.0) + k * 6.0
		var x: float = M.cos(a) * rr
		var y: float = BY - JET + r.range(-4.0, 16.0) + k * 10.0
		if k > 0.75 and r.next() < (k - 0.75) * 4.0:
			return
		p.px(x, y, C.WHITE if r.next() < 0.4 else PAL[6]))
	p.glow_line(0, BY - 16.0, 0, BY - JET, 10, PAL[5], 0.18)
	p.glow(0, BY - LEVEL - 2.0, 46, PAL[4], 0.26 + 0.03 * M.sin(T * 2.0))
	p.glow(0, BY - LEVEL - 20.0, 30, PAL[5], 0.12)
