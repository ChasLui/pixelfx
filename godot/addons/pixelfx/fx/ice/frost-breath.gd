const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const PTC = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Frost breath",
	desc = "A cone of icy wind blowing right: frost puffs billow out, swell and sink, wind streaks race through, ice crystals tumble and glint off a white-hot mouth.",
	tags = ["ice", "breath", "frost", "cone", "wind", "directional", "loop"],
	size = Vector2i(184, 104),
	origin = Vector2i(12, 50),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		spread = 0.21,
		power = 1,
		seed = 11,
	},
}

const SINK := 9.0
const ROW0 := -1
const ROW1 := -2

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

static func puff(p, col: Array, x: float, y: float, r: float, a: float, k: float, front: bool) -> void:
	var body: int = col[5] if front else col[4]
	var cap: int = col[7] if front else col[6]
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped and p._get_nat() != null:
		var nat = p._get_nat()
		if r >= 0.5:
			nat.disc_falloff(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x, y, r, body, a * 0.6 * p.fade, 2)
		else:
			p.blend(x, y, body, a * 0.6)
		var c2: int = C.mix(body, col[3], 0.3)
		if r * 0.68 >= 0.5:
			nat.disc_falloff(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x + r * 0.06, y + r * 0.12, r * 0.68, c2, a * 0.5 * p.fade, 2)
		else:
			p.blend(x + r * 0.06, y + r * 0.12, c2, a * 0.5)
		if k < 0.55:
			var a3: float = a * 0.7 * (1.0 - k / 0.55)
			if r * 0.5 >= 0.5:
				nat.disc_falloff(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x - r * 0.25, y - r * 0.3, r * 0.5, cap, a3 * p.fade, 2)
			else:
				p.blend(x - r * 0.25, y - r * 0.3, cap, a3)
		p.glow(x, y, r * 1.7, col[4], 0.1 * a)
		return
	p.disc(x, y, r, body, func(d: float, _ang: float) -> float: return a * 0.6 * (1.0 - d * d))
	p.disc(x + r * 0.06, y + r * 0.12, r * 0.68, C.mix(body, col[3], 0.3), func(d: float, _ang: float) -> float: return a * 0.5 * (1.0 - d * d))
	if k < 0.55:
		p.disc(x - r * 0.25, y - r * 0.3, r * 0.5, cap, func(d: float, _ang: float) -> float: return a * 0.7 * (1.0 - k / 0.55) * (1.0 - d * d))
	p.glow(x, y, r * 1.7, col[4], 0.1 * a)

static func gust(p, col: Array, t: float, o: Dictionary) -> void:
	var ph := t / META.duration
	var sp := M.tan(o.spread) * 1.08
	var S = o.seed
	var g0 := _grid(10, ROW0, 14, S)
	var g1 := _grid(20, ROW1, 28, S + 101)
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var cp := PackedInt32Array()
			cp.resize(col.size())
			for ci in col.size():
				cp[ci] = int(col[ci])
			var sp_g: int = nat.ice_frost_breath_gust(p.C, p.L, p.frame.light_x0, p.frame.light_x1, g0, g1, cp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, sp, ROW0, ROW1)
			if sp_g >= 0:
				var ly0 := sp_g & 0xFFFF
				var ly1 := sp_g >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	p.each(2.0, -46.0, 170.0, 46.0, func(x: float, y: float, sx: int, sy: int) -> void:
		var u := x / 170.0
		var hw := 2.5 + x * sp
		var yc := 7.0 * u * u
		var v := (y - yc) / hw
		if v * v >= 1.0 or u >= 1.0:
			return
		var xa := x * 0.055 - ph * 10.0
		var ya := (y - yc) * 0.15 + 7.0
		var xi0 := floorf(xa)
		var fx0 := xa - xi0
		var ux0 := fx0 * fx0 * (3.0 - 2.0 * fx0)
		var yi0 := floorf(ya)
		var fy0 := ya - yi0
		var uy0 := fy0 * fy0 * (3.0 - 2.0 * fy0)
		var o0 := (int(yi0) - ROW0) * 10
		var m00 := int(fposmod(xi0, 10.0))
		var m01 := int(fposmod(xi0 + 1.0, 10.0))
		var a0 := g0[o0 + m00]
		var b0 := g0[o0 + m01]
		var c0 := g0[o0 + 10 + m00]
		var d0 := g0[o0 + 10 + m01]
		var p0 := a0 + (b0 - a0) * ux0
		var q0 := c0 + (d0 - c0) * ux0
		var t0 := (p0 + (q0 - p0) * uy0) * 2.0 - 1.0
		var xb := xa * 2.0
		var yb := ya * 2.0
		var xi1 := floorf(xb)
		var fx1 := xb - xi1
		var ux1 := fx1 * fx1 * (3.0 - 2.0 * fx1)
		var yi1 := floorf(yb)
		var fy1 := yb - yi1
		var uy1 := fy1 * fy1 * (3.0 - 2.0 * fy1)
		var o1 := (int(yi1) - ROW1) * 20
		var m10 := int(fposmod(xi1, 20.0))
		var m11 := int(fposmod(xi1 + 1.0, 20.0))
		var a1 := g1[o1 + m10]
		var b1 := g1[o1 + m11]
		var c1 := g1[o1 + 20 + m10]
		var d1 := g1[o1 + 20 + m11]
		var p1 := a1 + (b1 - a1) * ux1
		var q1 := c1 + (d1 - c1) * ux1
		var t1 := (p1 + (q1 - p1) * uy1) * 2.0 - 1.0
		var n := (t0 * 0.5 + t1 * 0.25) / 0.75
		var edge := (1.0 - v * v) * (u / 0.08 if u < 0.08 else 1.0) * M.pow(1.0 - u, 0.8)
		var d := M.clamp(0.5 + n * 1.3 + (1.0 - absf(v)) * 0.35 * M.pow(1.0 - u, 1.5)) * edge
		if d < 0.08:
			return
		p.blend_px(sx, sy, col[7] if d > 0.72 else (col[6] if d > 0.52 else (col[5] if d > 0.32 else col[4])), minf(0.78, d * 0.95) * M.clamp((d - 0.08) / 0.3))
		if d > 0.3:
			p.add(sx, sy, col[6] if d > 0.6 else col[5], 0.2 * d))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var col := C.fit(o.palette, 8)
	var D: float = META.duration
	var S = o.seed
	var sp: float = o.spread
	gust(p, col, t, o)
	PTC.cycle(t, D, 12, S, func(g: RNG.Rng) -> float: return g.range(1.0, 1.25), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var th: float = r.range(-sp, sp)
		var v: float = r.range(170.0, 230.0) * o.power
		var xy: Array = PTC.fly(3.0, r.range(-1.0, 1.0), v * M.cos(th), v * M.sin(th), age, SINK, 1.4)
		var k := age / life
		var rad: float = 2.0 + 12.0 * M.pow(k, 0.75)
		puff(p, col, xy[0], minf(xy[1], 40.0 - rad), rad, 0.75 * M.pow(1.0 - k, 1.2) * minf(1.0, age / 0.08), k, false))

static func draw(p, t: float, o: Dictionary) -> void:
	var col := C.fit(o.palette, 8)
	var D: float = META.duration
	var S = o.seed
	var sp: float = o.spread
	var ph := t / D
	p.glow_line(4.0, 0.0, 120.0, 6.0, 24.0, col[4], 0.26)
	p.glow_line(2.0, 0.0, 50.0, 1.0, 9.0, col[6], 0.3)
	p.glow(60.0, 4.0, 44.0, col[3], 0.16)
	PTC.cycle(t, D, 10, S + 1, func(g: RNG.Rng) -> float: return g.range(0.7, 0.95), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var th: float = r.range(-sp * 0.8, sp * 0.8)
		var v: float = r.range(190.0, 260.0) * o.power
		var xy: Array = PTC.fly(3.0, r.range(-1.0, 1.0), v * M.cos(th), v * M.sin(th), age, SINK, 1.6)
		var k := age / life
		var rad: float = 1.5 + 8.0 * M.pow(k, 0.7)
		puff(p, col, xy[0], minf(xy[1], 40.0 - rad), rad, 0.85 * M.pow(1.0 - k, 1.3) * minf(1.0, age / 0.06), k, true))
	PTC.cycle(t, D, 18, S + 2, func(g: RNG.Rng) -> float: return g.range(0.8, 1.1), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var th: float = r.range(-sp * 1.1, sp * 1.1)
		var v: float = r.range(120.0, 190.0)
		var xy: Array = PTC.fly(4.0, 0.0, v * M.cos(th), v * M.sin(th), age, SINK * 1.4, 1.5)
		var k := age / life
		var sw := M.sin(age * 9.0 + r.range(0.0, M.TAU)) * 1.5
		if k < 0.85 or fmod(age * 30.0, 2.0) < 1.0:
			p.px(xy[0], xy[1] + sw, C.WHITE if r.chance(0.5) else col[6]))
	PTC.cycle(t, D, 26, S + 3, func(g: RNG.Rng) -> float: return g.range(0.22, 0.36), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var th: float = r.range(-sp * 0.9, sp * 0.9)
		var v: float = r.range(280.0, 380.0)
		var xy: Array = PTC.fly(6.0, r.range(-2.0, 2.0), v * M.cos(th), v * M.sin(th), age, 0.0, 0.9)
		var vel: Array = PTC.flyV(v * M.cos(th), v * M.sin(th), age, 0.0, 0.9)
		var s := sqrt(vel[0] * vel[0] + vel[1] * vel[1])
		var L := 4.0 + s * 0.03
		var ux: float = vel[0] / s
		var uy: float = vel[1] / s
		var k := age / life
		p.line(xy[0] - ux * L, xy[1] - uy * L, xy[0], xy[1], func(u: float, _q: float) -> int: return C.WHITE if u > 0.8 else (col[6] if u > 0.4 else col[4]), func(u: float, _q: float) -> float: return (1.0 if u > 0.35 else u / 0.35) * (1.0 if k < 0.75 else (1.0 - k) / 0.25))
		p.glow(xy[0], xy[1], 3.0, col[5], 0.3 * (1.0 - k)))
	PTC.cycle(t, D, 9, S + 4, func(g: RNG.Rng) -> float: return g.range(0.65, 0.9), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var th: float = r.range(-sp, sp)
		var v: float = r.range(150.0, 230.0)
		var xy: Array = PTC.fly(5.0, 0.0, v * M.cos(th), v * M.sin(th), age, SINK, 1.1)
		var k := age / life
		var a: float = r.range(0.0, M.TAU) + age * r.range(9.0, 15.0) * r.sign_r()
		var L := r.range(1.5, 2.6)
		var ca := M.cos(a)
		var sa := M.sin(a)
		if k > 0.85 and fmod(age * 30.0, 2.0) < 1.0:
			return
		p.line(xy[0] - ca * L, xy[1] - sa * L, xy[0] + ca * L, xy[1] + sa * L, col[5])
		p.px(xy[0] + ca * L, xy[1] + sa * L, C.WHITE)
		if M.cos(a * 2.0) > 0.92:
			for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(xy[0] + e[0], xy[1] + e[1], col[6])
			p.px(xy[0], xy[1], C.WHITE)
			p.glow(xy[0], xy[1], 6.0, col[5], 0.5)
		else:
			p.glow(xy[0], xy[1], 3.0, col[5], 0.2))
	for i in 3:
		var L := 9.0 + 6.0 * M.loop_noise(ph, 1.2, S + i * 7)
		var dy := (i - 1) * 1.4
		p.line(2.0, dy * 0.5, 2.0 + L, dy, func(u: float, _q: float) -> int: return C.WHITE if u < 0.5 else col[6], func(u: float, _q: float) -> float: return 1.0 if u < 0.6 else 1.0 - (u - 0.6) / 0.4)
	p.ellipse(2.5, 0.0, 4.6, 3.0, col[6])
	p.ellipse(2.0, 0.0, 3.0, 1.8, C.WHITE)
	var fl := 0.85 + 0.15 * M.sin(ph * M.TAU * 3.0)
	p.glow(2.0, 0.0, 24.0, col[5], 0.7 * fl)
	p.glow(2.0, 0.0, 9.0, C.WHITE, 0.5 * fl)
