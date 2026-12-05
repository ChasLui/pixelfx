const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Fish school",
	desc = "A school of fish holds station in two depth rows: bodies wag into swinging tails, one darts ahead now and then, bubbles rise and caustic light ripples over them.",
	tags = ["critter", "fish", "school", "sea", "underwater", "swim", "loop"],
	size = Vector2i(136, 80),
	origin = Vector2i(68, 40),
	duration = 4.8,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#0a1a2a", "#123552", "#1d5a7e", "#2f8aa8", "#62bccc", "#bfe8e6", "#f4fff8"],
		stripe = ["#5a1e14", "#d8582a", "#ffa04a"],
		seed = 1,
	},
}

const D := 4.8
const SCHOOL := [
	[-34.0, -16.0, 0.72, true, 0.1], [2.0, -20.0, 0.68, true, 0.55], [30.0, -10.0, 0.7, true, 0.3],
	[-22.0, 4.0, 1.0, false, 0.8], [12.0, -4.0, 1.0, false, 0.2], [-40.0, -2.0, 0.95, false, 0.45], [26.0, 14.0, 0.96, false, 0.65],
]

static var GRID = null

static func fish(g, PAL: Array, Sp: Array, s: float, t: float, ph: float, dart: float) -> void:
	g.clear()
	var L: float = 15.0 * s
	var H: float = 8.0 * s
	var beats: float = 12.0 + (6.0 if dart > 0.0 else 0.0)
	var w: float = (t / D) * M.TAU * beats + ph * M.TAU
	var amp: float = (1.3 + 1.2 * dart) * s
	var bend := func(u: float) -> float: return amp * M.pow(u, 1.8) * M.sin(w - 4.0 * u)
	var prof := func(u: float) -> float: return sqrt(u / 0.3) if u < 0.3 else 1.0 - M.pow((u - 0.3) / 0.7, 1.5) * 0.72
	var hh := func(u: float) -> float: return (H / 2.0) * prof.call(u)
	g.shade(-L, -H, 0.0, H, func(x: float, y: float, _out):
		var u: float = -x / L
		var dy: float = y - bend.call(u)
		var h: float = hh.call(u)
		if u < 0.0 or u > 1.0 or absf(dy) > h:
			return 0
		var v: float = dy / h
		if v > -0.12 and v < 0.12 and u > 0.22 and u < 0.92:
			return Sp[1] if u < 0.3 else Sp[2 if v < 0.0 else 1]
		if v < -0.6:
			return PAL[3] if u < 0.5 and v < -0.8 else PAL[2]
		if v < -0.12:
			return PAL[3]
		if v < 0.5:
			return PAL[4]
		return PAL[4] if v > 0.86 else PAL[5])
	var tb: float = bend.call(1.0)
	var ta: float = M.atan(amp * 1.8 * 0.9 * M.cos(w - 4.0)) * 0.8
	var TL: float = 6.0 * s
	var hb: float = hh.call(1.0)
	var rot := func(dx: float, dy: float) -> Array:
		return [-(L + dx * M.cos(ta) - dy * M.sin(ta)), tb + dx * M.sin(ta) + dy * M.cos(ta)]
	g.poly([rot.call(-0.5, -hb), rot.call(TL, -hb - 3.4 * s), rot.call(TL * 0.62, 0.0), rot.call(TL, hb + 3.4 * s), rot.call(-0.5, hb)], func(_x: float, y: float) -> int: return PAL[4] if y < tb - 1.0 else PAL[3], 0.88)
	var d0: float = 0.34
	var d1: float = 0.66
	g.poly([[-d0 * L, bend.call(d0) - hh.call(d0) + 0.5], [-(d0 + 0.08) * L, bend.call(d0) - hh.call(d0) - 3.6 * s], [-d1 * L, bend.call(d1) - hh.call(d1) + 0.5]], func(x: float, _y: float) -> int: return PAL[3] if int(M.jround(x)) % 2 != 0 else PAL[4], 0.85)
	var pf: float = M.sin(w * 0.5) * 1.2
	g.set_px(-0.34 * L, bend.call(0.34) + 1.5 * s + pf * 0.3, PAL[4], 0.85)
	g.set_px(-0.34 * L - 1.0, bend.call(0.34) + 2.0 * s + pf * 0.6, PAL[4], 0.85)
	var y := -2
	while y <= 1:
		g.set_px(-0.26 * L, bend.call(0.26) + y * s, PAL[2])
		y += 1
	var ex: float = -0.13 * L - 1.0
	var ey: float = bend.call(0.13) - 0.25 * H
	g.set_px(ex, ey, PAL[0])
	g.set_px(ex + 1.0, ey, PAL[0])
	g.set_px(ex, ey + 1.0, PAL[1])
	g.set_px(ex + 1.0, ey + 1.0, PAL[0])
	g.set_px(ex + 1.0, ey, PAL[6])
	g.outline(PAL[0])

static func place(f: Array, i: int, t: float) -> Dictionary:
	var bx: float = f[0]
	var by: float = f[1]
	var ph: float = f[4]
	var a: float = (t / D) * M.TAU
	var dt: float = LIB.js_wrap(t - fmod(i * 0.71 * D, D), D)
	var dart := 0.0
	if i == 4:
		if dt < 0.25:
			dart = M.ease("outCubic", dt / 0.25)
		elif dt < 1.6:
			dart = 1.0 - M.ease("inOutSine", (dt - 0.25) / 1.35)
	return { x = bx + 3.0 * M.sin(a + ph * M.TAU) + 8.0 * dart, y = by + 1.8 * M.sin(2.0 * a + ph * 5.0), dart = (1.0 - dt / 0.6) if i == 4 and dt < 0.6 else 0.0 }

static func caustics(p, PAL: Array, t: float) -> void:
	var a: float = (t / D) * M.TAU
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var ly_res: int = nat.critters_fish_caustics(p.L, p._lx0, p._lx1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade * p.lightK, a, int(PAL[4]), int(PAL[3]))
			if ly_res >= 0:
				var ly0 := ly_res & 0xFFFF
				var ly1 := ly_res >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var y := -38
	while y < 38:
		var x := -66
		while x < 66:
			var fall: float = M.clamp(1.0 - (M.pow(x / 64.0, 2.0) + M.pow(y / 40.0, 2.0))) * (0.6 + 0.4 * M.clamp(-y / 40.0 + 0.6))
			if fall > 0.0:
				var u: float = x * 0.16 + 1.9 * M.sin(y * 0.12 + a)
				var v: float = y * 0.19 + 1.9 * M.sin(x * 0.1 - a)
				var n1: float = M.sin(u) + M.sin(v)
				var sh: float = 0.75 + 0.25 * M.sin(x * 0.05 - y * 0.04 + 2.0 * a)
				var f: float = maxf(0.0, 1.0 - absf(n1) * 5.0) * fall * sh
				if f > 0.55:
					p.light(x, y, PAL[4], 0.3)
				elif f > 0.25:
					p.light(x, y, PAL[3], 0.14)
			x += 1
		y += 1

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-28, -12, 34, 24)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var Sp: Array = C.fit(o.stripe, 3)
	var g = GRID
	for shaft in [[-30.0, 10.0, 0.0], [14.0, 7.0, 2.1], [44.0, 12.0, 4.0]]:
		var sw: float = M.sin((t / D) * M.TAU + shaft[2]) * 4.0
		p.glow_line(shaft[0] + sw - 12.0, -40.0, shaft[0] + sw + 8.0, 40.0, shaft[1], PAL[4], 0.05)
	var nat = LIB.FX.native()
	var pal_i: PackedInt32Array = LIB._pi32(PAL) if nat != null else PackedInt32Array()
	var sp_i: PackedInt32Array = LIB._pi32(Sp) if nat != null else PackedInt32Array()
	for back in [true, false]:
		var back_i := 1 if back else 0
		for i in SCHOOL.size():
			var f: Array = SCHOOL[i]
			if f[3] != back:
				continue
			var P := place(f, i, t)
			if nat != null:
				g.clear()
				nat.critters_fish(g.c, g.a, g.tag, pal_i, sp_i, PackedInt32Array([g.x0, g.y0, g.w, g.h, back_i]), PackedFloat64Array([f[2], t, f[4], P.dart]))
			else:
				fish(g, PAL, Sp, f[2], t, f[4], P.dart)
				if back:
					g.recolor(func(_x: float, _y: float, c, _a, _tg): return C.mix(c, PAL[1], 0.42))
			g.draw(p, 1.0, P.x, P.y)
	FLY.cycle(t, D, 9, o.seed * 13 + 1, func(r) -> float: return r.range(1.6, 2.6), func(age: float, L: float, r, i: int) -> void:
		var f: Array = SCHOOL[i % SCHOOL.size()]
		var P := place(f, i % SCHOOL.size(), LIB.js_wrap(t - age, D))
		var rad: float = r.range(0.6, 1.6) * f[2]
		var ph: float = r.next() * M.TAU
		var x: float = P.x + 1.0 + M.sin(age * (4.0 + 2.0 / rad) + ph) * (0.5 + rad * 0.7)
		var y: float = P.y - 1.0 - (16.0 + 12.0 * rad) * age
		if y < -38.0:
			return
		LIB.bubble(p, x, y, rad, [PAL[6], PAL[5], PAL[4], PAL[3]], minf(1.0, minf(age * 4.0, minf((L - age) * 3.0, (y + 38.0) / 4.0))))
	)
	caustics(p, PAL, t)
	p.glow(0.0, -8.0, 74.0, PAL[2], 0.2)
	p.glow(-6.0, -18.0, 40.0, PAL[3], 0.1)
