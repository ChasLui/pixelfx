extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Toxic puddle",
	desc = "Black tar lit from inside by chartreuse veins and a glowing rim, an oily sheen drifting on it; glossy bubbles dome, stretch and pop, vapour curls up in fraying ribbons.",
	tags = ["nature", "poison", "toxic", "sludge", "tar", "puddle", "hazard", "ground", "loop"],
	size = Vector2i(176, 100),
	origin = Vector2i(88, 86),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#06070a", "#0c100c", "#141a10", "#1e2814", "#2e3c18", "#5a7a1c", "#a6d42a", "#ecff86"],
		sheen = ["#2a1648", "#5a2e8e", "#1e7a86", "#6adccc"],
		width = 42,
		seed = 2,
	},
}

const D := 4.0
static var GREY: int = COLOR.hex("#b4b8ae")

static func surf(x: float, W: float, t: float) -> float:
	var d := minf(1.0, absf(x) / W)
	var ph := (MATH.TAU * t) / D
	var lens := sqrt(1.0 - d * d) * 6.6 + (1.6 * MATH.smooth(0.8, 0.9, d) if d > 0.8 else 0.0)
	var swell := MATH.pow(maxf(0.0, MATH.sin(x * 0.09 - ph)), 6.0) * 1.2 + MATH.pow(maxf(0.0, MATH.sin(x * 0.06 + ph * 2.0 + 1.0)), 8.0) * 0.9
	return -float(int(MATH.jround(lens + swell * (1.0 - d))))

static func pool(p, C: Array, Sh: Array, W: float, t: float, seed) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			var sh_i := PackedInt32Array()
			sh_i.resize(Sh.size())
			for si in Sh.size():
				sh_i[si] = int(Sh[si])
			var sp: int = nat.nature_toxic_puddle_pool(p.C, p.L, p._lx0, p._lx1, c_i, sh_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(seed)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, W, t, D]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var ph := t / D
	var x := int(floor(-W - 1.0))
	while x <= int(ceil(W + 1.0)):
		var d := absf(x + 0.5) / W
		if d > 1.03:
			x += 1
			continue
		var top := int(surf(x + 0.5, W, t))
		var oil := 0.6 * MATH.tile_noise(x * 0.08, ph * 4, 0, 4, seed) + 0.6 * MATH.tile_noise(x * 0.11 - ph * 4, 1, 4, 0, seed + 1)
		var hue := MATH.tile_noise(x * 0.05, ph * 2 + 7, 0, 2, seed + 3)
		var y := top
		while y <= 2:
			if (y == 2 and d > 0.75) or (y == 1 and d > 0.9):
				y += 1
				continue
			var c: int
			if d > 0.93 and y <= 0:
				c = C[7] if y == top else C[6]
			elif y == top:
				var glint: bool = absf(fposmod(x * 0.07 - ph * 3.0, 1.0) - 0.5) < 0.012 or RNG.rand(x, int(floor(t * 10.0))) < 0.015
				if glint:
					c = COLOR.WHITE
				elif oil > 0.55:
					c = Sh[3] if hue > 0.0 else Sh[2]
				elif oil > 0.15:
					c = Sh[1] if hue > 0.0 else C[5]
				else:
					c = C[5]
				if glint:
					p.light(x, y, C[7], 0.5)
			elif y == top + 1:
				c = Sh[0] if oil > 0.4 else C[3]
			elif y >= 1:
				c = C[0]
			else:
				var pulse := 0.5 + 0.5 * MATH.sin((MATH.TAU * t) / D + x * 0.03)
				var v := absf(MATH.tile_noise(x * 0.09, y * 0.75 + ph * 4, 0, 4, seed + 7) + 0.2 * MATH.sin((MATH.TAU * t * 2.0) / D + x * 0.15))
				var w := 0.6 + 0.6 * pulse
				if v < 0.035 * w:
					c = C[7]
				elif v < 0.08 * w:
					c = C[6]
				elif v < 0.14 * w:
					c = C[4]
				else:
					c = C[1]
				if v < 0.08 * w:
					p.light(x, y, C[6], 0.25 + 0.3 * pulse)
			p.px(x, y, c)
			y += 1
		if d > 0.9 and d <= 1.03:
			p.px(x, top - 1, C[1])
		x += 1
	for s in [-1, 1]:
		for k in range(1, 7):
			p.dot(s * (W + k), 0, C[6] if k < 3 else C[5], 1.0 - k / 7.0)

static func ribbon(p, C: Array, x0: float, y0: float, age: float, life: float, R, k: float) -> void:
	var u := age / life
	var ln: float = R.range(16, 26)
	var rise: float = R.range(9, 14)
	var amp: float = R.range(2, 4.5)
	var w: float = R.range(0.18, 0.3)
	var ph: float = R.range(0, MATH.TAU)
	var head := rise * age
	var tail := maxf(0.0, head - ln)
	var fray := MATH.smooth(0.35, 0.85, u)
	var fade := MATH.smooth(0, 0.12, u) * (1.0 - MATH.smooth(0.5, 1, u)) * k
	if fade < 0.02:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.nature_toxic_puddle_ribbon(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(GREY), int(C[6])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x0, y0, age, amp, w, ph, head, tail, fray, fade]))
			return
	var n := 3 if fray > 0.05 else 1
	var h := tail
	while h <= head:
		var s := (h - tail) / maxf(1.0, head - tail)
		var cx := x0 + amp * MATH.sin(h * w + ph + age * 1.6) * (0.3 + s)
		var y := y0 - h
		var a := fade * MATH.sin(PI * s) * 0.45
		var lit := maxf(0.0, 1.0 - h / 22.0) * (1.0 - 0.6 * fray)
		var vap := COLOR.mix(GREY, C[6], 0.75 * lit)
		for q in n:
			var off: float = 0.0
			if n != 1:
				off = fray * s * (q - 1) * 3.0 + fray * 2.5 * MATH.sin(h * (0.35 + q * 0.17) + ph * (q + 1) + age * 2.0)
			p.blend(cx + off, y, vap, a * (1.0 if n == 1 else 0.65 - 0.25 * fray) * (0.8 + 0.4 * lit))
		h += 0.5

static func bubbles(p, C: Array, Sh: Array, W: float, t: float, seed) -> void:
	FLY.cycle(t, D, 8, seed, func(g: RNG.Rng) -> float: return g.range(2.4, 3.2), func(age: float, L: float, R: RNG.Rng, _i: int) -> void:
		var swell: float = R.range(1, 1.6)
		var x: float = R.range(-0.7, 0.7) * W
		var rmax: float = R.range(4.5, 8)
		var sy := surf(x, W, t) + 0.5
		if age < swell:
			var k := age / swell
			var st := MATH.smooth(0.65, 1, k)
			var gr := MATH.ease("outCubic", minf(1.0, k * 1.3))
			var rx := rmax * gr * (1.0 - 0.18 * st)
			var ry := rmax * gr * (1.0 + 0.5 * st)
			var X := int(MATH.jround(x))
			var Y := int(MATH.jround(sy))
			var inner := 0.35 + 0.65 * k
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				var c_i := PackedInt32Array()
				c_i.resize(C.size())
				for ci in C.size():
					c_i[ci] = int(C[ci])
				var sh_i := PackedInt32Array()
				sh_i.resize(Sh.size())
				for si in Sh.size():
					sh_i[si] = int(Sh[si])
				p._get_nat().nature_toxic_puddle_bubble(p.C, c_i, sh_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, X, Y]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, rx, ry, inner]))
			else:
				for j in range(-int(ceil(ry)) - 1, 1):
					for i in range(-int(ceil(rx)) - 1, int(ceil(rx)) + 2):
						var dd := sqrt(MATH.pow(i / maxf(0.6, rx), 2) + MATH.pow(j / maxf(0.6, ry), 2))
						if dd > 1.1:
							continue
						var c: int
						if dd > 0.9:
							c = C[0]
						elif dd < 0.55 * inner and j > -ry * 0.75:
							c = C[6] if dd < 0.3 * inner else C[5]
						elif dd < 0.8 * inner:
							c = C[4]
						else:
							c = C[2] if j < -ry * 0.5 else C[3]
						p.px(X + i, Y + j, c)
				if rx > 1.8:
					var a := 3.5
					while a < 4.7:
						p.px(X + MATH.cos(a) * rx * 0.68, Y + MATH.sin(a) * ry * 0.68, Sh[3] if a < 3.9 else (C[7] if a < 4.3 else Sh[1]))
						a += 0.16
				if rx > 1.2:
					p.px(X - int(MATH.jround(rx * 0.35)), Y - int(MATH.jround(ry * 0.62)), COLOR.WHITE)
					p.px(X - int(MATH.jround(rx * 0.35)) + 1, Y - int(MATH.jround(ry * 0.62)), C[7])
			p.glow(x, sy - ry * 0.5, 7 + rx * 1.4, C[6], (0.2 + 0.35 * st) * gr)
			return
		var e := age - swell
		if e < 0.3:
			var k := e / 0.3
			var rr := 2.0 + 14.0 * MATH.ease("outCubic", k)
			var a := 0.0
			while a < MATH.TAU:
				var rx2 := x + MATH.cos(a) * rr
				var ry2 := sy + MATH.sin(a) * rr * 0.22
				if absf(rx2) < W * 0.95:
					p.dot(rx2, ry2, COLOR.WHITE if k < 0.4 else (C[7] if k < 0.7 else C[6]), (1.0 - k) * 1.4)
				a += 0.5 / rr
			p.glow_ring(x, sy, rr, 3, C[6], 0.35 * (1.0 - k))
			if e < 0.1:
				p.glow(x, sy - 2, 18, C[6], 0.7 * (1.0 - e / 0.1))
		for j in 7:
			var vx := (RNG.rand(j, seed, int(MATH.jround(x * 10.0))) - 0.5) * 80.0
			var vy := -45.0 - RNG.rand(j, seed + 3, int(MATH.jround(x * 10.0))) * 70.0
			var xy := FLY.fly(x, sy - 2, vx, vy, e, 420)
			if xy[1] < sy and e < 0.6:
				p.px(xy[0], xy[1], C[1])
				p.px(xy[0], xy[1] - 1, Sh[3] if (j & 1) != 0 else C[6])
		ribbon(p, C, x, sy - 2, e, L - swell, R, 0.9))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 8)
	var Sh = COLOR.fit(o.sheen, 4)
	var W: float = o.width
	var pulse := 0.85 + 0.15 * MATH.sin((MATH.TAU * t * 2.0) / D)
	p.glow(0, -3, W * 1.25, C[5], 0.22 * pulse)
	p.glow(0, -10, W * 1.1, C[6], 0.1 * pulse)
	for s in [-1, 1]:
		p.glow(s * W, -1, 12, C[6], 0.35 * pulse)
	pool(p, C, Sh, W, t, o.seed)

static func draw(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 8)
	var Sh = COLOR.fit(o.sheen, 4)
	var W: float = o.width
	bubbles(p, C, Sh, W, t, o.seed * 7 + 1)
	FLY.cycle(t, D, 9, o.seed * 13 + 4, func(g: RNG.Rng) -> float: return g.range(2.4, 3.4), func(age: float, L: float, R: RNG.Rng, _i: int) -> void:
		var x: float = R.range(-0.85, 0.85) * W
		ribbon(p, C, x, surf(x, W, t) - 1, age, L, R, 0.75))
