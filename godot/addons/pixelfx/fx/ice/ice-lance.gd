const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const PTC = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

const META := {
	name = "Ice lance",
	desc = "A faceted ice spear flying right: a light pulse runs through its core, rings of cold air shear off the tip, frost peels off into a wake and crystals shed behind it.",
	tags = ["ice", "lance", "spear", "projectile", "directional", "magic", "loop"],
	size = Vector2i(176, 64),
	origin = Vector2i(146, 32),
	duration = 0.8,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		length = 40,
		seed = 13,
	},
}

static func spear(p, col: Array, L: float, pulse: float, glint: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_ice_lance(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(col), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, L, 0.0, pulse, glint]))
		return
	var T := 16.0
	var H := 3.5
	var half := func(x: float) -> float:
		if x > -T:
			return H * (-x / T) + 0.3
		if x < -L + 3.0:
			return H * (0.7 + 0.3 * ((x + L) / 3.0))
		return H
	p.shade(-L - 1.0, -H - 2.0, 1.0, H + 2.0, func(x: float, y: float, out) -> void:
		if x > 0.0 or x < -L:
			return
		var h: float = half.call(x)
		if absf(y) > h + 0.5:
			if absf(y) < h + 1.5:
				out.c = col[1]
			return
		var v := y / maxf(0.5, h)
		if x > -1.5:
			out.c = C.WHITE
			return
		if v > -0.3 and v < 0.35 and absf(x - pulse) < 2.5:
			out.c = C.WHITE
			return
		if v < -0.3 and absf(x - glint) < 1.0:
			out.c = C.WHITE
			return
		if v < -0.72:
			out.c = C.WHITE
		elif v < -0.36:
			out.c = col[6]
		elif v < -0.18:
			out.c = col[7]
		elif v < 0.38:
			out.c = col[4]
		elif v < 0.78:
			out.c = col[2]
		else:
			out.c = col[1])

static func draw(p, t: float, o: Dictionary) -> void:
	var col := C.fit(o.palette, 8)
	var D: float = META.duration
	var S = o.seed
	var L: float = o.length
	var ph := t / D
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		var sp: int = p._get_nat().khss_ice_lance(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(col), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, L, ph, 0.0, 0.0]))
		if sp >= 0:
			var ly0 := sp & 0xFFFF
			var ly1 := sp >> 16
			if ly0 < p.frame.light_y0:
				p.frame.light_y0 = ly0
			if ly1 > p.frame.light_y1:
				p.frame.light_y1 = ly1
			p.frame.has_light = true
	else:
		p.each(-L - 100.0, -12.0, -L + 4.0, 12.0, func(x: float, y: float, sx: int, sy: int) -> void:
			var u := (-L + 4.0 - x) / 104.0
			var w := 4.5 * M.pow(1.0 - u, 0.7) + 0.5 + 1.5 * M.sin(u * 9.0 - ph * M.TAU * 2.0) * u
			var v := absf(y) / w
			if v >= 1.0:
				return
			var a := (1.0 - v * v) * M.pow(1.0 - u, 1.4)
			if a < 0.04:
				return
			p.blend_px(sx, sy, col[6] if (v < 0.25 and u < 0.4) else (col[5] if v < 0.6 else col[4]), a * 0.7)
			if a > 0.3:
				p.add(sx, sy, col[5], 0.12 * a))
	p.glow_line(-L - 60.0, 0.0, 0.0, 0.0, 14.0, col[4], 0.22)
	PTC.cycle(t, D, 14, S, func(g: RNG.Rng) -> float: return g.range(0.35, 0.55), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var x0: float = r.range(-L + 2.0, -8.0)
		var xy: Array = PTC.fly(x0, r.range(-2.5, 2.5), -r.range(150.0, 230.0), r.sign_r() * r.range(8.0, 30.0), age, 0.0, 2.2)
		var k := age / life
		var rad := 1.2 + 5.5 * k
		var a := 0.5 * M.pow(1.0 - k, 1.3)
		p.disc_falloff(xy[0], xy[1], rad, col[6] if k < 0.3 else col[5], a, 2)
		p.glow(xy[0], xy[1], rad * 1.6, col[4], 0.1 * (1.0 - k)))
	PTC.cycle(t, D, 9, S + 1, func(g: RNG.Rng) -> float: return g.range(0.4, 0.6), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var xy: Array = PTC.fly(r.range(-L, -6.0), r.range(-3.0, 3.0), -r.range(170.0, 260.0), r.range(-35.0, 35.0), age, 60.0, 1.2)
		var k := age / life
		var a: float = r.range(0.0, M.TAU) + age * r.range(10.0, 18.0) * r.sign_r()
		var l := r.range(1.2, 2.2)
		var ca := M.cos(a)
		var sa := M.sin(a)
		if k > 0.85 and fmod(age * 30.0, 2.0) < 1.0:
			return
		p.line(xy[0] - ca * l, xy[1] - sa * l, xy[0] + ca * l, xy[1] + sa * l, col[5])
		p.px(xy[0] + ca * l, xy[1] + sa * l, C.WHITE)
		if M.cos(a * 2.0) > 0.9:
			for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(xy[0] + e[0], xy[1] + e[1], col[6])
			p.glow(xy[0], xy[1], 6.0, col[5], 0.45))
	PTC.cycle(t, D, 12, S + 2, func(g: RNG.Rng) -> float: return g.range(0.16, 0.26), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var y: float = r.sign_r() * r.range(4.0, 13.0)
		var x: float = r.range(-20.0, 0.0) - age * r.range(280.0, 380.0)
		var l := r.range(6.0, 16.0)
		var k := age / life
		p.line(x, y, x + l, y, func(u: float, _q: float) -> int: return col[6] if u > 0.7 else col[4], func(u: float, _q: float) -> float: return u * (1.0 - k) * 1.4))
	for i in 3:
		var q := fmod(ph * 3.0 + i / 3.0, 1.0)
		var x := -4.0 - q * (L + 20.0)
		var ry := 4.5 + q * 8.0
		var rx := 1.2 + q * 2.6
		if q > 0.8:
			continue
		for k in 40:
			var an := (float(k) / 40.0) * M.TAU
			var px := x + M.cos(an) * rx
			var py := M.sin(an) * ry
			if absf(py) < 4.6 and px > -L - 2.0:
				continue
			p.px(px, py, (C.WHITE if q < 0.35 else col[6]) if M.cos(an) > 0.0 else (col[5] if q < 0.4 else col[4]))
		p.glow_ring(x, 0.0, ry * 0.75, 3.0, col[5], 0.14 * (1.0 - q))
	for wing in [[-1.0, 10.0, 4.0], [1.0, 9.0, 4.0], [-0.2, 6.0, 3.0]]:
		LIB.blade(p, -L + 3.0, wing[0] * 1.5, -L + 3.0 - wing[1], wing[0] * (2.0 + wing[1] * 0.5), wing[2], col)
	var pulse: float = -L + fmod(ph * 2.0, 1.0) * (L + 6.0)
	var glint: float = -fmod(ph * 2.0 + 0.5, 1.0) * L * 1.2
	spear(p, col, L, pulse, glint)
	p.glow_line(-L, 0.0, 0.0, 0.0, 10.0, col[4], 0.1)
	p.glow(pulse, 0.0, 8.0, col[6], 0.3)
	p.glow(0.0, 0.0, 8.0, C.WHITE, 0.4)
	p.glow(-L * 0.4, 0.0, 30.0, col[3], 0.16)
