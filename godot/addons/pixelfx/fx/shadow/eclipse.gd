extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Eclipse",
	desc = "A black moon over the sun: a breathing pearl corona with long streamers, a thin white rim, and one diamond bead blazing on its edge.",
	tags = ["shadow", "eclipse", "moon", "sun", "corona", "sky", "magic", "loop"],
	size = Vector2i(160, 144),
	origin = Vector2i(80, 72),
	duration = 4.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = { palette = LIB.VOID, pearl = ["#5a4f8a", "#a99be0", "#e6defa", "#fffaf2"], seed = 3 },
}

const MOON_R := 19.0
const D := 4.0
const BEAD := -0.72

static var STREAMS: Array = []
static var _ST_F := PackedFloat64Array()

static func breathe(t: float, k: float, ph: float) -> float:
	return M.sin((M.TAU * k * t) / D + ph)

static func streams() -> Array:
	var out := []
	for i in 30:
		var side: float = 0.0 if i % 2 else PI
		var spread: float = (RNG.rand(i, 1) - 0.5) * (1.3 if RNG.rand(i, 2) < 0.7 else 3.1)
		var a: float = side + spread
		var eq: float = absf(M.cos(a))
		out.append({
			a = a,
			len = (10.0 + RNG.rand(i, 3) * 28.0) * (0.45 + 0.75 * eq),
			curl = (RNG.rand(i, 4) - 0.5) * 0.00018,
			k = 1.0 + (i % 3),
			ph = RNG.rand(i, 5) * M.TAU,
			w = RNG.rand(i, 6),
		})
	return out

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var Q := C.fit(o.pearl, 4)
	var S = o.seed
	FLY.cycle(t, D, 26, S, func(r): return r.range(1.2, 2.6), func(age: float, L: float, r, _i: int) -> void:
		var x: float = r.range(-78, 78)
		var y: float = r.range(-70, 70)
		if sqrt(x * x + y * y) < MOON_R + 22.0:
			return
		var k: float = M.sin((PI * age) / L)
		p.dot(x, y, C.WHITE if k > 0.7 else Q[1], k * 1.2)
		if k > 0.85 and r.next() < 0.4:
			p.dot(x - 1, y, Q[0], 0.8)
			p.dot(x + 1, y, Q[0], 0.8))
	var b: float = 1.0 + 0.08 * breathe(t, 1.0, 0.0)
	p.glow(0, 0, 72 * b, C8[4], 0.38)
	p.glow(0, 0, 46 * b, Q[1], 0.34)
	if STREAMS.is_empty():
		STREAMS = streams()
		_ST_F.resize(STREAMS.size() * 5)
		for si in STREAMS.size():
			var s: Dictionary = STREAMS[si]
			_ST_F[si * 5] = float(s.a)
			_ST_F[si * 5 + 1] = float(s.len)
			_ST_F[si * 5 + 2] = float(s.curl)
			_ST_F[si * 5 + 3] = float(s.k)
			_ST_F[si * 5 + 4] = float(s.ph)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_shadow_eclipse(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(C8), PackedInt32Array(Q), _ST_F, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, STREAMS.size()]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, MOON_R, D, BEAD]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	for s in STREAMS:
		var Ls: float = s.len * (1.0 + 0.18 * breathe(t, s.k, s.ph))
		var d := 4.0
		while d <= Ls:
			var u: float = d / Ls
			var a: float = s.a + s.curl * d * d
			var r: float = MOON_R + 1.0 + d
			var x: float = M.cos(a) * r
			var y: float = M.sin(a) * r
			p.dot(x, y, Q[2] if u < 0.3 else (Q[1] if u < 0.65 else C8[5]), 1.0 if u < 0.75 else (1.0 - u) * 4)
			d += 0.5
		p.glow_line(M.cos(s.a) * (MOON_R + 4.0), M.sin(s.a) * (MOON_R + 4.0), M.cos(s.a) * (MOON_R + Ls * 0.6), M.sin(s.a) * (MOON_R + Ls * 0.6), 3, Q[1], 0.12)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var Q := C.fit(o.pearl, 4)
	var b: float = 1.0 + 0.08 * breathe(t, 1.0, 0.0)
	var bx: float = M.cos(BEAD) * (MOON_R + 0.4)
	var by: float = M.sin(BEAD) * (MOON_R + 0.4)
	var k: float = 0.75 + 0.25 * breathe(t, 2.0, 1.0)
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var dummy := PackedFloat64Array([0.0])
			var sp: int = nat.khss_shadow_eclipse(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(C8), PackedInt32Array(Q), dummy, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, MOON_R, D, BEAD]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			used_nat = true
	if not used_nat:
		var W: float = MOON_R + 10.0
		p.shade(-W, -W, W, W, func(x: float, y: float, out) -> void:
			var r: float = sqrt(x * x + y * y)
			if r < MOON_R - 0.5 or r > MOON_R + 9.0 * b:
				return
			var a: float = M.atan2(y, x)
			var e: float = (r - MOON_R) / (9.0 * b)
			var streak: float = 0.55 + 0.3 * M.cos(a * 23.0 + M.sin(a * 5.0) * 2.0) + 0.15 * M.cos(a * 41.0 - (M.TAU * t) / D)
			var I: float = M.pow(1.0 - e, 2.2) * streak * (0.75 + 0.4 * absf(M.cos(a)))
			if r < MOON_R + 0.9:
				out.c = Q[3]
				return
			if I < 0.1:
				return
			if I > 0.45 and ((int(floor(x)) + int(floor(y))) & 1) == 0:
				out.k = 0.2 * I
			out.c = Q[2] if I > 0.72 else (Q[1] if I > 0.42 else (C8[5] if I > 0.22 else C8[4])))
		p.shade(-MOON_R, -MOON_R, MOON_R, MOON_R, func(x: float, y: float, out) -> void:
			var r: float = sqrt(x * x + y * y)
			if r >= MOON_R - 0.5:
				return
			out.c = C8[1] if (r > MOON_R - 2.2 and x < -MOON_R * 0.45) else C8[0])
		for i in 8:
			var a: float = (i * PI) / 4.0 + 0.12
			var ln: float = (7.0 if i % 2 else 22.0) * k * (1.6 if (i == 1 or i == 5) else 1.0)
			var d := 1.0
			while d <= ln:
				var u: float = d / ln
				var x: float = bx + M.cos(a) * d
				var y: float = by + M.sin(a) * d
				if x * x + y * y < M.pow(MOON_R - 0.5, 2.0):
					break
				p.dot(x, y, C.WHITE if u < 0.35 else (Q[2] if u < 0.7 else Q[1]), 1.0 if u < 0.5 else (1.0 - u) * 2.2)
				d += 0.5
	p.circle(bx, by, 3.0 * k, Q[2])
	p.circle(bx, by, 2.2 * k, Q[3])
	p.circle(bx, by, 1.4, C.WHITE)
	p.glow(bx, by, 46.0 * k, Q[2], 0.8 * k)
	p.glow(bx, by, 14, C.WHITE, 0.8)
	LIB.halo(p, 0, 0, MOON_R - 0.5, MOON_R + 16.0, Q[2], 0.35 * b)
	LIB.unlight_circle(p, -MOON_R, -MOON_R, MOON_R, MOON_R, 0.0, 0.0, M.pow(MOON_R - 0.6, 2.0))
