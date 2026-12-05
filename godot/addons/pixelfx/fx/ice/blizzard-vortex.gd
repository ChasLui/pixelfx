const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const PTC = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Blizzard vortex",
	desc = "A swirling snow tornado: wind bands spin up a leaning funnel, flakes and ice crystals orbit in front and behind, snow boils at its foot and cold light fills its throat.",
	tags = ["ice", "snow", "blizzard", "tornado", "vortex", "wind", "loop"],
	size = Vector2i(128, 116),
	origin = Vector2i(64, 102),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		height = 80,
		seed = 17,
	},
}

const TILT := 0.24

static func radius_of(h: float, H: float) -> float:
	return 4.0 + 28.0 * M.pow(M.clamp(h / H), 1.35)

static func axis_of(h: float, H: float, ph: float) -> float:
	return (5.0 * M.sin(M.TAU * ph + h * 0.05) + 1.5 * M.sin(M.TAU * ph * 2.0 - h * 0.11)) * (h / H) - 2.0 * (h / H)

static func streaks(p, col: Array, t: float, o: Dictionary, front: bool) -> void:
	var D: float = META.duration
	var H: float = o.height
	var ph := t / D
	PTC.cycle(t, D, 58, o.seed + 9, func(g: RNG.Rng) -> float: return g.range(0.5, 0.9), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var h0: float = r.range(2.0, H)
		var w: float = r.range(8.0, 12.0) * (1.45 - h0 / H)
		var th: float = r.range(0.0, M.TAU) + age * w
		var k: float = age / life
		var fade: float = minf(1.0, age / 0.08) * ((1.0 - k) / 0.3 if k > 0.7 else 1.0)
		var L: float = r.range(0.7, 1.5)
		var m := int(ceil(L / 0.07))
		for j in range(m + 1):
			var a: float = th - j * 0.07
			var s := M.sin(a)
			if (s >= 0.0) != front:
				continue
			var h := minf(H + 4.0, h0 + age * 16.0 - j * 0.25)
			var R := radius_of(minf(h, H), H) * (1.0 + minf(0.3, maxf(0.0, h - H * 0.84) * 0.03))
			var u := float(j) / m
			var x := axis_of(minf(h, H), H, ph) + M.cos(a) * R
			var y := -h + s * R * TILT
			var c: int
			if front:
				c = C.WHITE if u < 0.15 else (col[6] if u < 0.5 else col[5])
			else:
				c = col[5] if u < 0.3 else (col[4] if u < 0.6 else col[3])
			p.dot(x, y, c, fade * (1.0 if u < 0.6 else 1.5 - u * 1.2) * (1.0 if front else 0.85)))

static func body(p, col: Array, ph: float, H: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var col_i := PackedInt32Array()
			col_i.resize(col.size())
			for ci in col.size():
				col_i[ci] = int(col[ci])
			var sp: int = nat.ice_blizzard_vortex_body(p.C, p.L, p._lx0, p._lx1, col_i, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, H]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	p.each(-44.0, -H - 6.0, 44.0, 2.0, func(x: float, y: float, sx: int, sy: int) -> void:
		var h: float = -y
		if h < 0.0 or h > H + 4.0:
			return
		var R := radius_of(h, H)
		var dx: float = x - axis_of(h, H, ph)
		var u := dx / R
		if u * u >= 1.0:
			return
		var k := h / H
		var rim := M.pow(absf(u), 3.0)
		var swirl := M.sin(M.asin(u) * 3.0 - M.TAU * ph * 2.0 + h * 0.2) * 0.5 + 0.5
		var a := (0.07 + 0.24 * rim + 0.12 * swirl) * M.clamp((1.0 - absf(u)) / 0.18) * (maxf(0.0, (1.0 - k) / 0.3) if k > 0.7 else 1.0) * (h / 4.0 if h < 4.0 else 1.0)
		if a < 0.03:
			return
		p.blend_px(sx, sy, col[6] if rim > 0.5 else (col[5] if swirl > 0.6 else col[4]), a)
		if rim > 0.3 or swirl > 0.75:
			p.add(sx, sy, col[5], 0.16 * maxf(rim, swirl - 0.5) * (1.0 - k * 0.5)))

static func orbiters(p, col: Array, t: float, o: Dictionary, front: bool) -> void:
	var D: float = META.duration
	var H: float = o.height
	var ph := t / D
	PTC.cycle(t, D, 76, o.seed, func(g: RNG.Rng) -> float: return g.range(0.9, 1.6), func(age: float, life: float, r: RNG.Rng, i: int) -> void:
		var h0: float = r.range(0.0, H * 0.6)
		var h: float = h0 + age * r.range(14.0, 30.0)
		var k: float = age / life
		if h > H + 8.0:
			return
		var w: float = r.range(7.0, 11.0) * (1.5 - h / H)
		var th: float = r.range(0.0, M.TAU) + age * w
		var out: float = 1.0 + r.range(0.05, 0.3) + minf(0.35, maxf(0.0, h - H * 0.82) * 0.04)
		var R := radius_of(minf(h, H), H) * out
		var s := M.sin(th)
		if (s >= 0.0) != front:
			return
		var x := axis_of(minf(h, H), H, ph) + M.cos(th) * R
		var y := -h + s * R * TILT
		var big := i % 5 == 0
		var fade: float = minf(1.0, age / 0.1) * ((1.0 - k) / 0.2 if k > 0.8 else 1.0)
		if fade <= 0.0:
			return
		var th2: float = th - 0.25
		var x2 := axis_of(minf(h, H), H, ph) + M.cos(th2) * R
		var y2 := -h + 2.0 + M.sin(th2) * R * TILT
		if front:
			p.line(x2, y2, x, y, func(u: float, _v: float) -> int: return col[6] if u > 0.6 else col[4], func(u: float, _v: float) -> float: return u * fade)
			p.dot(x, y, (C.WHITE if (big or r.chance(0.5)) else col[6]), fade)
			if big:
				for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					p.dot(x + e[0], y + e[1], col[6], fade)
				p.glow(x, y, 5.0, col[5], 0.35 * fade)
		else:
			p.line(x2, y2, x, y, col[3], func(u: float, _v: float) -> float: return u * fade * 0.8)
			p.dot(x, y, col[5] if big else col[4], fade))

static func foot(p, col: Array, t: float, o: Dictionary, front: bool) -> void:
	var D: float = META.duration
	var ph := t / D
	PTC.cycle(t, D, 12, o.seed + 5, func(g: RNG.Rng) -> float: return g.range(0.8, 1.2), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var th: float = r.range(0.0, M.TAU) + age * r.range(4.0, 6.0)
		var R: float = 9.0 + age * r.range(8.0, 16.0)
		var s := M.sin(th)
		var k := age / life
		if (s >= 0.0) != front:
			return
		var x := axis_of(0.0, 1.0, ph) + M.cos(th) * R
		var y := -2.0 - age * r.range(4.0, 10.0) + s * R * 0.2
		var rad := 2.0 + 4.0 * k
		var a := 0.5 * M.pow(1.0 - k, 1.2) * minf(1.0, age / 0.1)
		p.disc_falloff(x, y, rad, col[6] if front else col[5], a, 2)
		p.disc_falloff(x - rad * 0.25, y - rad * 0.3, rad * 0.5, C.WHITE, a * 0.5 * (1.0 - k), 2))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var col := C.fit(o.palette, 8)
	var H: float = o.height
	var ph := t / META.duration
	for x in range(-30, 31):
		var d := absf(x) / 30.0
		var hgt := int(M.jround((1.0 - d * d) * (1.5 + RNG.rand(x, 3) * 1.5)))
		for j in range(hgt):
			p.px(x, -j, C.WHITE if j == hgt - 1 else col[5])
		p.dot(x, 0, col[6], 1.0 - d * 0.5)
		p.dot(x, 1, col[4], 0.8 - d * 0.6)
	p.glow(0, -2, 40.0, col[4], 0.22)
	foot(p, col, t, o, false)
	streaks(p, col, t, o, false)
	orbiters(p, col, t, o, false)

static func draw(p, t: float, o: Dictionary) -> void:
	var col := C.fit(o.palette, 8)
	var H: float = o.height
	var ph := t / META.duration
	body(p, col, ph, H)
	p.glow(axis_of(H * 0.45, H, ph), -H * 0.45, 40.0, col[4], 0.3)
	p.glow(axis_of(H * 0.15, H, ph), -H * 0.15, 18.0, col[5], 0.4 + 0.1 * M.sin(M.TAU * ph * 4.0))
	p.glow(axis_of(H * 0.05, H, ph), -3.0, 10.0, C.WHITE, 0.3)
	streaks(p, col, t, o, true)
	orbiters(p, col, t, o, true)
	foot(p, col, t, o, true)
	PTC.cycle(t, META.duration, 10, o.seed + 3, func(g: RNG.Rng) -> float: return g.range(0.9, 1.3), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var th: float = r.range(0.0, M.TAU)
		var R := radius_of(H, H) * (0.6 + age * 0.9)
		var k := age / life
		var rad := 3.0 + 6.0 * k
		var Rc := minf(R, 36.0)
		var x := axis_of(H, H, ph) + M.cos(th) * Rc
		var y := -H - 2.0 - age * 4.0 + M.sin(th) * Rc * TILT
		var a := 0.24 * (1.0 - k) * minf(1.0, age / 0.15)
		p.disc_falloff(x, y, rad * 0.8, col[6], a, 2)
		p.glow(x, y, rad * 1.5, col[4], 0.08 * (1.0 - k)))
