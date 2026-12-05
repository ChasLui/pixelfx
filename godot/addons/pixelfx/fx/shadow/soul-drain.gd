extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Soul drain",
	desc = "Pale souls are torn loose on the right and dragged down a funnel of streaks into a black crystal vessel, which flares violet as each one lands.",
	tags = ["shadow", "soul", "drain", "necromancy", "funnel", "directional", "magic", "loop"],
	size = Vector2i(208, 120),
	origin = Vector2i(40, 110),
	duration = 3.2,
	loop = true,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, soul = ["#2c3f66", "#7d9fd0", "#cfe6ff", "#ffffff"], seed = 8 },
}

const VY := -50.0
const D := 3.2
const LINES := 11
const SOULS := 4
const TRAVEL := 1.45

static var LN: Array = []
static var _LN_F := PackedFloat64Array()

static func wrapd(x: float) -> float:
	return fposmod(fmod(x, D) + D, D)

static func line(i: int) -> Dictionary:
	var sx: float = 96.0 + RNG.rand(i, 1) * 64.0
	var sy: float = -88.0 + RNG.rand(i, 2) * 72.0
	var bend: float = (RNG.rand(i, 3) - 0.5) * 50.0
	return { sx = sx, sy = sy, c1x = sx * 0.55, c1y = sy + bend, c2x = 22.0 + RNG.rand(i, 4) * 14.0, c2y = VY + (sy - VY) * 0.25 }

static func along(L: Dictionary, u: float) -> Array:
	var v: float = 1.0 - u
	var a: float = v * v * v
	var b: float = 3.0 * v * v * u
	var c: float = 3.0 * v * u * u
	var d: float = u * u * u
	return [a * L.sx + b * L.c1x + c * L.c2x, a * L.sy + b * L.c1y + c * L.c2y + d * (VY - L.sy) + d * L.sy]

static func soul(j: int) -> Dictionary:
	return { born = (j + 0.15 + RNG.rand(j, 7) * 0.5) * (D / SOULS), line = int(floor(RNG.rand(j, 8) * LINES)) }

static func landings(t: float) -> float:
	var f := 0.0
	for j in SOULS:
		var since: float = wrapd(t - soul(j).born - TRAVEL)
		f += M.exp(-since / 0.14) * (1.0 if since < 1.0 else 0.0)
	return minf(1.4, f)

static func vessel(p, pal: Array, t: float, f: float) -> float:
	var y0: float = VY + M.sin((M.TAU * t) / D) * 1.5
	var W := 9.0
	var UP := 14.0
	var DN := 12.0
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.khss_shadow_soul_drain(p.C, PackedInt32Array(pal), PackedFloat64Array([0.0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, D, VY, y0, f]))
			used_nat = true
	if not used_nat:
		p.shade(-W - 1.0, y0 - UP - 1.0, W + 1.0, y0 + DN + 1.0, func(x: float, y: float, out) -> void:
			var dy: float = y - y0
			var half: float = W * (1.0 + dy / UP) if dy < 0.0 else W * (1.0 - dy / DN)
			if half <= 0.0 or absf(x) > half + 0.6:
				return
			if absf(x) > half - 0.4:
				out.c = pal[6] if f > 0.5 else pal[1]
				return
			var ridge: bool = absf(x + dy * 0.12) < 0.6
			var heart: bool = absf(x) + absf(dy - 1.0) < 2.6 + f * 1.5
			if heart:
				out.c = C.WHITE if f > 0.4 else pal[6]
				return
			if ridge:
				out.c = pal[7] if f > 0.3 else pal[5]
				return
			if x < 0.0:
				out.c = (pal[5] if f > 0.2 else pal[4]) if dy < 0.0 else pal[3]
			else:
				out.c = pal[2] if dy < 0.0 else pal[1])
	p.glow(0, y0, 30.0 + 14.0 * f, pal[5], 0.5 + 0.5 * f)
	p.glow(0, y0 + 1.0, 8, C.WHITE, 0.25 + 0.6 * f)
	return y0

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	if LN.is_empty():
		_LN_F.resize(LINES * 6)
		for i in LINES:
			var l := line(i)
			LN.append(l)
			_LN_F[i * 6] = float(l.sx)
			_LN_F[i * 6 + 1] = float(l.sy)
			_LN_F[i * 6 + 2] = float(l.c1x)
			_LN_F[i * 6 + 3] = float(l.c1y)
			_LN_F[i * 6 + 4] = float(l.c2x)
			_LN_F[i * 6 + 5] = float(l.c2y)
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.khss_shadow_soul_drain(p.C, PackedInt32Array(C8), _LN_F, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, LINES]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, D, VY]))
			used_nat = true
	if not used_nat:
		for i in LINES:
			var L: Dictionary = LN[i]
			var ph: float = wrapd(t + i * 0.37) / D
			var px = null
			var py = null
			var u := 0.0
			while u <= 1.0001:
				var xy: Array = along(L, u)
				var dash: float = fposmod(u * 5.0 - ph * 10.0 + i * 0.3, 1.0)
				if px != null:
					p.line(px, py, xy[0], xy[1], C8[3] if u > 0.6 else C8[2], 0.4 + 0.6 * u)
				if dash < 0.18:
					p.px(xy[0], xy[1], C8[7] if u > 0.7 else (C8[6] if u > 0.35 else C8[5]))
				px = xy[0]
				py = xy[1]
				u += 0.01
	p.glow(10, VY, 40, C8[4], 0.22)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var S := C.fit(o.soul, 4)
	var f: float = landings(t)
	FLY.cycle(t, D, 10, o.seed, func(r) -> float: return r.range(0.8, 1.3), func(age: float, Lf: float, r, _i: int) -> void:
		var x: float = r.range(100, 150)
		var y: float = r.range(-80, -20) - age * 18.0
		var u: float = age / Lf
		p.dot(x, y, S[2], (1.0 - u) * 0.8)
		p.glow(x, y, 4, S[1], 0.2 * (1.0 - u)))
	FLY.cycle(t, D, 22, o.seed + 1, func(r) -> float: return r.range(0.4, 0.7), func(age: float, Lf: float, r, _i: int) -> void:
		var L: Dictionary = LN[int(floor(r.next() * LINES))]
		var u0: float = r.range(0.15, 0.5)
		var q: float = u0 + (1.0 - u0) * M.pow(age / Lf, 2.2)
		var q2: float = u0 + (1.0 - u0) * M.pow(maxf(0.0, age - 0.06) / Lf, 2.2)
		var xy: Array = along(L, q)
		var txy: Array = along(L, q2)
		p.line(txy[0], txy[1], xy[0], xy[1], func(v: float, _a: float) -> int: return C.WHITE if v > 0.7 else (C8[6] if v > 0.35 else C8[4]))
		p.glow(xy[0], xy[1], 4, C8[6], 0.35))
	var y0: float = vessel(p, C8, t, f)
	for k in 6:
		var a: float = (M.TAU * (2.0 * t)) / D + (k * M.TAU) / 6.0
		var ex: float = M.cos(a) * 15.0
		var ey: float = M.sin(a) * 5.0 - 2.0
		var z: float = M.sin(a)
		p.px(ex, y0 + ey, C8[7] if z > 0.0 else C8[4])
		if z > 0.0:
			p.glow(ex, y0 + ey, 4, C8[6], 0.35)
	for j in SOULS:
		var s: Dictionary = soul(j)
		var age: float = wrapd(t - s.born)
		if age > TRAVEL:
			continue
		var L: Dictionary = LN[s.line]
		var u: float = M.pow(age / TRAVEL, 1.8)
		var xy: Array = along(L, u)
		var x: float = xy[0]
		var y: float = xy[1]
		if age < 0.18:
			var k: float = 1.0 - age / 0.18
			LIB.ring_fast(p, L.sx, L.sy, 3.0 + 9.0 * (1.0 - k), 1, S[2] if k > 0.5 else S[1])
			p.glow(L.sx, L.sy, 12, S[1], 0.5 * k)
		for k in range(14, 0, -1):
			var uu: float = M.pow(maxf(0.0, age - k * 0.03) / TRAVEL, 1.8)
			var txy: Array = along(L, uu)
			var w: float = M.sin(t * 12.0 + k * 0.8 + j) * k * 0.16
			var r: float = maxf(0.5, 2.6 - k * 0.17)
			p.disc(txy[0], txy[1] + w, r, S[2] if k < 4 else (S[1] if k < 9 else C8[5]), 0.75 * (1.0 - k / 15.0))
		var near: float = M.smooth(0.82, 1.0, u)
		var hr: float = 3.4 - near * 1.6
		p.circle(x, y, hr + 0.8, S[1])
		p.circle(x, y, hr, S[2])
		p.px(x - 1, y - 2, S[3])
		p.px(x - 2, y - 1, S[3])
		if near < 0.5:
			p.px(x - 1.5, y, S[0])
			p.px(x + 1.5, y, S[0])
			p.px(x, y + 1.6, S[0])
			p.px(x, y + 2.4, S[0])
		p.glow(x, y, 10, S[1], 0.5)
	for j in SOULS:
		var since: float = wrapd(t - soul(j).born - TRAVEL)
		if since < 0.3:
			var k: float = since / 0.3
			LIB.ring_fast(p, 0, y0, 6.0 + 18.0 * M.ease("outCubic", k), maxf(1.0, 2.0 * (1.0 - k)), C8[7] if k < 0.4 else (C8[5] if k < 0.7 else C8[3]))
	LIB.halo(p, 0, y0, 4, 22, C8[6], 0.25 * f)
