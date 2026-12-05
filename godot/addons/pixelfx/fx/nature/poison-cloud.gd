extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Poison cloud",
	desc = "A miasma hugging the floor: ragged sheets of gas lit yellow-green from within, fading to violet, creep out in tongues that curl over at their tips; plumes twist up as ribbons.",
	tags = ["nature", "poison", "gas", "cloud", "miasma", "toxic", "area", "ground", "loop"],
	size = Vector2i(256, 100),
	origin = Vector2i(128, 86),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0e0816", "#24123a", "#3e2056", "#5a3a62", "#6a6a3a", "#96aa30", "#cce040", "#f4ffa0"],
		spread = 1,
		seed = 3,
	},
}

const D := 4.0

const SHEETS := [
	{ h = 36.0, e = 0.84, a = 0.46, dim = 2, flow = 4, n = 2, back = true },
	{ h = 26.0, e = 0.96, a = 0.5, dim = 1, flow = 8, n = 2, back = true },
	{ h = 16.0, e = 1.04, a = 0.56, dim = 0, flow = 8, n = 3, back = false },
]

static var CACHE := {}

static func _grid(px: int, iy0: int, iy1: int, seed) -> PackedFloat64Array:
	var key := "%d:%d:%d:%s" % [px, iy0, iy1, seed]
	var hit: PackedFloat64Array = CACHE.get(key, PackedFloat64Array())
	if not hit.is_empty():
		return hit
	var g := PackedFloat64Array()
	g.resize(px * (iy1 - iy0 + 1))
	for iy in range(iy0, iy1 + 1):
		var o := (iy - iy0) * px
		for mx in px:
			g[o + mx] = RNG.rand(float(mx), float(iy), seed)
	CACHE[key] = g
	return g

static func tongues(sh: Dictionary, si: int, E: float, ph: float) -> Array:
	var out := []
	for s in [-1, 1]:
		for i in int(sh.n):
			var q := fmod(ph + float(i) / float(sh.n) + si * 0.17 + ((0.5 / float(sh.n)) if s > 0 else 0.0), 1.0)
			out.append({ s = s, q = q, x = s * E * (0.3 + 0.82 * q), h = float(sh.h) * (0.75 - 0.45 * q) })
	return out

static func height(sh: Dictionary, si: int, E: float, x: float, ph: float, T: Array, seed) -> float:
	var ax := absf(x)
	var env := 1.0 - MATH.smooth(0.5, 1.0, ax / (E * float(sh.e)))
	var r := MATH.tile_noise(ax * 0.07 - ph * float(sh.flow), si * 3.7, int(sh.flow), 0, seed + si)
	var h := float(sh.h) * env * (0.55 + 0.45 * r)
	for g in T:
		var behind: float = g.s * (g.x - x)
		if behind < -1.5 or behind > 30.0:
			continue
		h = maxf(h, float(g.h) * sqrt(maxf(0.0, 1.0 - behind / 30.0)) * MATH.smooth(-1.5, 1.5, behind) * (1.0 - MATH.smooth(0.75, 1.0, float(g.q))))
	return h

static func sheet(p, C: Array, sh: Dictionary, si: int, E: float, t: float, seed) -> void:
	var ph := t / D
	var T := tongues(sh, si, E, ph)
	var d: int = sh.dim
	var X := int(ceil(E * 1.25))
	var fw := int(sh.flow)
	var iy0 := int(floorf(float(-int(ceilf(float(sh.h))) - 1) * 0.55))
	var lg := _grid(fw, iy0, 1, seed + 9 + si)
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var nT := T.size()
			var t_f64 := PackedFloat64Array()
			t_f64.resize(maxi(4, nT * 4))
			for ti in nT:
				var g: Dictionary = T[ti]
				t_f64[ti * 4 + 0] = float(g.s)
				t_f64[ti * 4 + 1] = float(g.q)
				t_f64[ti * 4 + 2] = float(g.x)
				t_f64[ti * 4 + 3] = float(g.h)
			var H_a := PackedFloat64Array()
			H_a.resize(X * 2 + 1)
			nat.nature_poison_cloud_heights(H_a, t_f64, PackedInt32Array([X, si, fw, int(seed), nT]), PackedFloat64Array([E, float(sh.h), float(sh.e), ph]))
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			nat.nature_poison_cloud_sheet(p.C, H_a, lg, c_i, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, X, fw, iy0, d, float(sh.a), ph)
			nat.nature_poison_cloud_curls(p.C, c_i, t_f64, PackedInt32Array([p.w, p.h, p.ox, p.oy, d, nT]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(sh.a)]))
			return
	if not used_nat:
		for x in range(-X, X + 1):
			var H := height(sh, si, E, x + 0.5, ph, T, seed)
			if H < 0.6:
				continue
			var top := -int(MATH.jround(H))
			var sx := 1.0 if x == 0 else float(sign(x))
			var vx := x * 0.05 - ph * float(fw) * sx
			var jx := floorf(vx)
			var fx := vx - jx
			var ux := fx * fx * (3.0 - 2.0 * fx)
			var m0 := int(fposmod(jx, float(fw)))
			var m1 := int(fposmod(jx + 1.0, float(fw)))
			for y in range(top, 2):
				var v := MATH.clamp(-float(y) / H)
				var vy := y * 0.55
				var jy := floorf(vy)
				var fy := vy - jy
				var uy := fy * fy * (3.0 - 2.0 * fy)
				var ro := (int(jy) - iy0) * fw
				var s0 := lg[ro + m0]
				var s1 := lg[ro + m1]
				var s2 := lg[ro + fw + m0]
				var s3 := lg[ro + fw + m1]
				var t0 := s0 + (s1 - s0) * ux
				var t1 := s2 + (s3 - s2) * ux
				var streak := 0.7 + 0.3 * ((t0 + (t1 - t0) * uy) * 2.0 - 1.0)
				var lv := v - (streak - 0.7) * 0.6
				var c: int
				if y == top:
					c = C[maxi(1, 4 - d)]
				elif lv < 0.16:
					c = C[6 - d]
				elif lv < 0.42:
					c = C[5 - d]
				elif lv < 0.68:
					c = C[4 - d]
				else:
					c = C[maxi(1, 3 - d)]
				p.blend(x, y, c, float(sh.a) * (0.65 if y == top else (0.6 + 0.4 * (1.0 - v)) * streak))
	for g in T:
		var k := MATH.sin(PI * float(g.q))
		if k < 0.15 or float(g.h) < 4.0:
			continue
		var r := 1.8 + float(g.h) * 0.22
		var cx: float = g.x - g.s * r * 0.6
		var cy: float = -float(g.h) * 0.72
		var spin: float = -g.s * float(g.q) * MATH.TAU * 2.2
		var a := 0.0
		while a < 4.6:
			var rr := r * (1.0 - a * 0.12)
			var px: float = cx + g.s * MATH.cos(spin + a) * rr
			var py: float = cy + MATH.sin(spin + a) * rr
			var w := 1.6 * (1.0 - a / 6.0)
			var o := -w
			while o <= w:
				var qx: float = px + g.s * MATH.cos(spin + a) * o
				var qy: float = py + MATH.sin(spin + a) * o
				p.blend(qx, qy, C[5 - d] if o > w * 0.4 else C[4 - d], float(sh.a) * 0.75 * k * (1.0 - a / 5.5))
				o += 0.8
			a += 0.1

static func plumes(p, C: Array, E: float, t: float, seed) -> void:
	var nat = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
	var c_i := PackedInt32Array()
	if nat != null:
		c_i.resize(C.size())
		for ci in C.size():
			c_i[ci] = int(C[ci])
	FLY.cycle(t, D, 5, seed, func(g: RNG.Rng) -> float: return g.range(2.4, 3.2), func(age: float, L: float, R: RNG.Rng, _i: int) -> void:
		var u := age / L
		var x0: float = R.range(-0.55, 0.55) * E
		var rise: float = R.range(13, 19)
		var ln: float = R.range(34, 48)
		var ph: float = R.range(0, MATH.TAU)
		var amp: float = R.range(3, 5)
		var head := 14.0 + rise * age
		var tail := maxf(10.0, head - ln)
		var fade := MATH.smooth(0, 0.15, u) * (1.0 - MATH.smooth(0.5, 1, u))
		if nat != null:
			nat.nature_poison_cloud_plume(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x0, amp, ph, age, head, tail, fade]))
			return
		var h := tail
		while h <= head:
			var s := (h - tail) / maxf(1.0, head - tail)
			var tw := MATH.cos(h * 0.22 + age * 2.4 + ph)
			var w := 0.6 + 2.2 * absf(tw) * (1.0 - s * 0.5)
			var x: float = x0 + amp * MATH.sin(h * 0.12 + age + ph) * (0.4 + s)
			var a := fade * MATH.sin(PI * minf(1.0, s * 1.2)) * 0.32
			var o := -w
			while o <= w:
				var c: int
				if tw > 0.0:
					c = C[6] if absf(o) < w * 0.5 else C[5]
				else:
					c = C[3] if absf(o) < w * 0.5 else C[2]
				p.blend(x + o, -h, c, a)
				o += 1.0
			h += 0.7)

static func specks(p, C: Array, E: float, t: float, seed) -> void:
	FLY.cycle(t, D, 30, seed, func(g: RNG.Rng) -> float: return g.range(1.5, 2.6), func(age: float, L: float, R: RNG.Rng, _i: int) -> void:
		var u := age / L
		var s: int = R.sign_r()
		var x: float = s * (R.range(0.05, 0.7) * E + age * R.range(6, 14))
		var y: float = -R.range(2, 20) - MATH.sin(age * R.range(1.5, 3) + R.next() * MATH.TAU) * 2.0
		var a := minf(1.0, u * 5.0) * minf(1.0, (1.0 - u) * 3.0) * (0.6 + 0.4 * MATH.sin(age * R.range(6, 10) + R.next() * MATH.TAU))
		if a < 0.1:
			return
		p.dot(x, y, C[7] if a > 0.7 else C[6], a * 1.3)
		p.glow(x, y, 4, C[6], 0.3 * a))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 8)
	var E: float = 96.0 * o.spread
	var pulse := 0.85 + 0.15 * MATH.sin((MATH.TAU * t * 2.0) / D)
	var x := -E
	while x <= E:
		p.glow(x, -3, 30, C[5], 0.14 * pulse * (1.0 - absf(x) / (E * 1.3)))
		x += 22
	for i in 6:
		var R = RNG.rng(o.seed, i, 7)
		var px: float = MATH.sin((MATH.TAU * t) / D + R.range(0, MATH.TAU)) * E * R.range(0.2, 0.7) + R.range(-0.3, 0.3) * E
		var k := 0.6 + 0.4 * MATH.sin((MATH.TAU * t * 3.0) / D + i)
		p.glow(px, -R.range(4, 10), R.range(14, 22), C[6], 0.2 * k)
	for i in SHEETS.size():
		var sh: Dictionary = SHEETS[i]
		if sh.back:
			sheet(p, C, sh, i, E, t, o.seed)

static func draw(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 8)
	var E: float = 96.0 * o.spread
	plumes(p, C, E, t, o.seed * 7 + 2)
	for i in SHEETS.size():
		var sh: Dictionary = SHEETS[i]
		if not sh.back:
			sheet(p, C, sh, i, E, t, o.seed)
	specks(p, C, E, t, o.seed * 11 + 5)
	p.glow(0, -6, E * 0.9, C[5], 0.1)
