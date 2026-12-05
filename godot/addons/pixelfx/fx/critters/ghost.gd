const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Ghost",
	desc = "A sheet ghost bobs over the floor: its scalloped hem ripples and trails its drift, little arms flutter, it glances about and blinks, motes trickle off its hem.",
	tags = ["critter", "ghost", "spirit", "undead", "spooky", "float", "loop"],
	size = Vector2i(96, 100),
	origin = Vector2i(48, 90),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#10142a", "#232c52", "#3e4f86", "#6b84bb", "#a3b8e2", "#d8e4ff", "#ffffff"], hover = 14, seed = 1 },
}

const D := 2.4
const R := 10.5
const NL := 4
const TOP := 2.0 * R + 9.0
const HW := R + 2.2
const LW := (2.0 * HW) / NL

static var GRID = null

static func at(t: float, hover: float) -> Dictionary:
	var a: float = (t / D) * M.TAU
	return { x = 4.0 * M.sin(a), y = -hover - 3.0 * M.sin(2.0 * a + 0.8) }

static func half_w(h: float) -> float:
	if h > TOP or h < -1.0:
		return -1.0
	if h > TOP - R:
		return sqrt(maxf(0.0, R * R - M.pow(h - (TOP - R), 2.0)))
	return M.lerp(R + 2.2, R, M.pow(h / (TOP - R), 0.7))

static func sheet(g, PAL: Array, t: float, lag_x: float) -> void:
	g.clear()
	var nat = LIB.FX.native()
	if nat != null:
		nat.critters_ghost_sheet(g.c, g.a, g.tag, LIB._pi32(PAL), PackedInt32Array([g.x0, g.y0, g.w, g.h]), PackedFloat64Array([t, lag_x]))
		return
	var ph: float = (t / D) * M.TAU * 2.0
	var off := func(h: float) -> float: return lag_x * M.pow(1.0 - M.clamp(h / TOP), 1.4)
	var lobe := func(X: float) -> Dictionary:
		var j: int = int(M.clamp(floor((X + HW) / LW), 0.0, NL - 1.0))
		var c: float = -HW + (j + 0.5) * LW
		var u: float = (X - c) / (LW / 2.0)
		return { j = j, u = u, dd = (2.2 + 1.1 * M.sin(ph - j * 1.5)) * sqrt(maxf(0.0, 1.0 - u * u)) }
	var inside := func(x: float, y: float) -> bool:
		var h := -y
		var X: float = x - off.call(h)
		if h < 0.0 and -h > lobe.call(X).dd:
			return false
		var hw: float = half_w(maxf(0.0, h))
		return hw >= 0.0 and absf(X) <= hw
	var arm := func(x: float, y: float) -> bool:
		for s in [-1.0, 1.0]:
			var ax: float = s * (R + 1.2) + off.call(13.0)
			var ay: float = -13.0 + 1.6 * M.sin(ph + s * 1.3)
			if M.pow((x - ax) / 3.0, 2.0) + M.pow((y - ay) / 2.2, 2.0) <= 1.0:
				return true
		return false
	var any := func(x: float, y: float) -> bool: return inside.call(x, y) or arm.call(x, y)
	var lx := -9.0
	var ly := -TOP - 1.0
	var lit := func(x: float, y: float, k: float) -> bool: return any.call(lx + (x - lx) / k, ly + (y - ly) / k)
	g.shade(-19.0, -TOP - 2.0, 19.0, 5.0, func(x: float, y: float, out):
		if not any.call(x, y):
			return 0
		var h := -y
		var X: float = x - off.call(h)
		var i: int = 5 if lit.call(x, y, 0.62) else 4
		if not any.call(x + 2.4, y + 1.8):
			i = 3
		if not any.call(x + 1.2, y + 1.0) and X > 2.0:
			i = 2
		if h > TOP - R - 2.0 and X < 1.0 and not any.call(x - 1.5, y - 1.5) and any.call(x - 0.6, y - 0.6):
			i = 6
		if h < 1.0:
			var L := lobe.call(X)
			if L.u > 0.1 or -h > L.dd - 1.2:
				i = mini(i, 3)
		if h < 7.0 and h >= -0.5:
			for j in range(1, NL):
				var cx: float = -HW + j * LW + 0.6 * M.sin(ph - j)
				var w: float = (7.0 - h) * 0.09
				if absf(X - cx) <= w + 0.3:
					i = mini(i, 3)
				elif cx - X > w + 0.3 and cx - X < w + 1.3 and i == 4:
					i = 5
		out.a = 0.86 if h < 2.0 else 0.95
		return PAL[i])

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-20, -40, 40, 46)
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var S := at(t, o.hover)
	var lag_x: float = at(t - 0.3, o.hover).x - S.x
	var g = GRID
	sheet(g, PAL, t, lag_x)
	var ey: float = -TOP + R - 1.0
	var tt: float = LIB.js_wrap(t, D)
	var look := 0
	if tt < 0.7:
		look = 0
	elif tt < 1.3:
		look = 1
	elif tt < 1.9:
		look = -1
	var blink: bool = tt > 1.95 and tt < 2.03
	var mo: float = 0.5 + 0.5 * M.sin((t / D) * M.TAU * 2.0)
	for s in [-1.0, 1.0]:
		var ex: float = s * 4.0 - (1.0 if s > 0.0 else 0.0) + look
		if blink:
			g.set_px(ex, ey + 2.0, PAL[1])
			g.set_px(ex + 1.0, ey + 2.0, PAL[1])
		else:
			for k in 4:
				g.set_px(ex, ey + k, PAL[0])
				g.set_px(ex + 1.0, ey + k, PAL[0])
			g.set_px(ex + (0.0 if look < 0 else 1.0), ey, PAL[2])
	var my: float = ey + 6.0
	g.set_px(look - 1.0, my, PAL[1])
	g.set_px(float(look), my, PAL[1])
	if mo > 0.4:
		g.set_px(look - 1.0, my + 1.0, PAL[0])
		g.set_px(float(look), my + 1.0, PAL[0])
	g.outline_ny(PAL[2], PAL[1], 0.95)
	g.draw(p, 1.0, S.x, S.y)
	FLY.cycle(t, D, 12, o.seed * 3 + 1, func(r) -> float: return r.range(1.0, 1.7), func(age: float, L: float, r, i: int) -> void:
		var S0 := at(LIB.js_wrap(t - age, D), o.hover)
		var k: float = age / L
		var x0: float = S0.x + r.range(-10.0, 10.0)
		var y0: float = S0.y + 1.5
		var x: float = x0 + M.sin(age * 2.2 + i) * 2.4
		var y: float = y0 + r.range(5.0, 11.0) * age - 3.0 * age * age
		var a: float = minf(1.0, k * 6.0) * minf(1.0, (1.0 - k) * 2.2)
		var tw: float = 0.6 + 0.4 * M.sin(age * 8.0 + i * 1.7)
		p.dot(x, y, PAL[6] if tw > 0.8 else PAL[5], a)
		if r.chance(0.3):
			p.dot(x, y - 1.0, PAL[4], a * 0.7)
		p.glow(x, y, 7.0, PAL[4], 0.42 * a * tw))
	p.glow(S.x, S.y - TOP * 0.55, 54.0, PAL[3], 0.3)
	p.glow(S.x - 3.0, S.y - TOP * 0.72, 14.0, PAL[5], 0.12)

static func draw_back(p, time: float, o: Dictionary) -> void:
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var S := at(t, o.hover)
	var hgt: float = M.clamp((-S.y - 8.0) / 16.0)
	LIB.shadow(p, S.x, 0.0, 11.0 - 3.0 * hgt, 1.6, PAL[0], 0.55 - 0.2 * hgt)
	var x := -24
	while x <= 24:
		p.glow(S.x + x, -1.0, 16.0, PAL[4], 0.14 * (1.0 - absf(x) / 34.0) * (1.0 - 0.4 * hgt))
		x += 6
