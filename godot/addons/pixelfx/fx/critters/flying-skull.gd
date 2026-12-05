const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Flying skull",
	desc = "A cracked bone skull bobs in the air, jaw chattering, eyes burning, a fire roaring off its crown that sheds flame puffs, embers and smoke and throws warm light.",
	tags = ["critter", "skull", "undead", "fire", "flying", "monster", "loop"],
	size = Vector2i(96, 132),
	origin = Vector2i(48, 120),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		bone = ["#1a1114", "#3e2b2a", "#6b5144", "#9e8467", "#cdb892", "#efe2bf", "#fffaea"],
		hover = 40,
		floor = true,
		seed = 1,
	},
}

const D := 2.4
const NOSE := [[-1.0, 1.0], [0.0, 1.0], [-2.0, 2.0], [-1.0, 2.0], [0.0, 2.0], [1.0, 2.0], [-2.0, 3.0], [1.0, 3.0]]
const CRACK := [[4.0, -16.0], [4.0, -15.0], [5.0, -14.0], [5.0, -13.0], [4.0, -12.0], [5.0, -11.0], [6.0, -10.0], [6.0, -9.0]]

static var SOCKET: int = C.hex("#120a0c")
static var GRID = null
static var SWARM = null

static func at(t: float, hover: float) -> Dictionary:
	var a: float = (t / D) * M.TAU
	return { x = 3.0 * M.sin(a), y = -hover + 3.0 * M.sin(2.0 * a + 0.5), vx = (3.0 * M.TAU * M.cos(a)) / D, vy = (6.0 * M.TAU * M.cos(2.0 * a + 0.5)) / D }

static func burst(t: float, a: float, b: float) -> float:
	return 0.0 if (t <= a or t >= b) else M.pow(M.sin(PI * ((t - a) / (b - a))), 0.5)

static func jaw(t: float) -> float:
	var ch: float = maxf(0.0, M.sin((t / D) * M.TAU * 22.0))
	var b1 := burst(t, 0.15, 0.75)
	var b2 := burst(t, 1.3, 1.95)
	var gape := burst(t, 1.95, 2.3)
	return M.jround(maxf(ch * 2.4 * maxf(b1, b2), gape * 3.4))

static func flick(t: float) -> float:
	return 0.74 + 0.16 * LIB.lnoise(t, D, 18.0, 0.0, 1.0) + 0.1 * LIB.lnoise(t, D, 46.0, 0.0, 2.0)

static func in_cranium(x: float, y: float) -> bool:
	return M.pow(x / 11.0, 2.0) + M.pow((y + 6.0) / 10.5, 2.0) <= 1.0

static func in_face(x: float, y: float) -> bool:
	return y >= -3.0 and y <= 6.5 and absf(x) <= M.lerp(10.2, 7.2, (y + 3.0) / 9.5)

static func in_skull(x: float, y: float) -> bool:
	return in_cranium(x, y) or in_face(x, y)

static func brow_y(x: float) -> float:
	return -6.6 + (8.5 - absf(x)) * 0.3

static func in_socket(x: float, y: float) -> bool:
	return M.pow((absf(x) - 5.1) / 3.3, 2.0) + M.pow((y + 2.9) / 3.3, 2.0) <= 1.0 and y > brow_y(x)

static func top_y(x: float) -> float:
	return -6.0 - 10.5 * sqrt(maxf(0.0, 1.0 - M.pow(x / 11.0, 2.0)))

static func in_jaw(x: float, y: float, jy: float) -> bool:
	var v: float = y - jy
	var hw: float = 7.4 - v * 0.45 - ((v - 4.0) * 1.2 if v > 4.0 else 0.0)
	return v >= 0.0 and v <= 5.5 and absf(x) <= hw

static func skull(g, B: Array, F: Array, open: float, t: float) -> void:
	g.clear()
	var nat = LIB.FX.native()
	if nat != null:
		nat.critters_flying_skull(g.c, g.a, g.tag, LIB._pi32(B), LIB._pi32(F), PackedInt32Array([g.x0, g.y0, g.w, g.h, SOCKET]), PackedFloat64Array([open]))
		return
	var warm: int = C.mix(B[6], F[6], 0.45)
	var rim: int = C.mix(B[5], F[5], 0.3)
	var lx := -4.0
	var ly := -15.0
	var lit := func(x: float, y: float, k: float) -> bool:
		return in_skull(lx + (x - lx) / k, ly + (y - ly) / k)
	g.shade(-12.0, -17.0, 12.0, 8.0, func(x: float, y: float, _out):
		if not in_skull(x, y):
			return 0
		var col: int = B[5] if lit.call(x, y, 0.45) else (B[4] if lit.call(x, y, 0.74) else B[3])
		if absf(x) > 8.2 and y > -7.0 and y < -1.0:
			col = B[3] if x < 0.0 else B[2]
		if not in_skull(x + 2.0, y + 2.2) or (x > 0.0 and not in_skull(x + 2.6, y)):
			col = B[2]
		if not in_skull(x + 1.0, y + 1.2) and y > 2.0:
			col = B[1]
		if not in_skull(x, y - 1.5):
			col = warm if absf(x) < 7.0 else rim
		elif not in_skull(x, y - 2.5) and absf(x) < 6.0:
			col = rim
		if y > brow_y(x) - 1.2 and y < brow_y(x) + 0.4 and absf(x) > 1.6 and absf(x) < 8.6:
			col = B[4] if x < 0.0 else B[3]
		if absf(x) > 6.2 and absf(x) < 9.2 and y > 0.0 and y < 2.0:
			col = B[5] if x < 0.0 else B[3]
		if y > 6.0:
			if absf(x) > 6.4:
				return 0
			var cx := int(floor(x))
			var gap: bool = cx == -6 or cx == -3 or cx == 2 or cx == 5
			if gap:
				col = B[1]
			elif y < 7.0:
				col = B[5] if x < 0.0 else B[4]
			else:
				col = B[3] if cx == -1 or cx == 0 else B[4]
		return col)
	g.shade(-9.0, -7.0, 9.0, 1.0, func(x: float, y: float, _out):
		if not in_socket(x, y):
			return 0
		if not in_socket(x, y + 1.3):
			return C.mix(B[2], F[4], 0.55)
		return SOCKET)
	for p2 in NOSE:
		g.set_px(p2[0], p2[1], B[1] if p2[1] == 3.0 else SOCKET)
	g.set_px(-1.0, 3.0, B[2])
	g.set_px(0.0, 3.0, B[2])
	for p2 in CRACK:
		g.set_px(p2[0], p2[1], B[1])
		g.set_px(p2[0] - 1.0, p2[1], B[5])
	g.set_px(7.0, -7.0, B[1])
	g.set_px(8.0, -6.0, B[1])
	var jy: float = 8.0 + open
	g.shade(-8.0, 4.0, 8.0, jy + 6.0, func(x: float, y: float, _out):
		var ax := absf(x)
		if ax > 6.6 and ax < 8.1 and y > 4.0 and y < jy + 2.0:
			return B[3] if x < 0.0 else B[2]
		if y < jy or y > jy + 5.5:
			return 0
		var v: float = y - jy
		var hw: float = 7.4 - v * 0.45 - ((v - 4.0) * 1.2 if v > 4.0 else 0.0)
		if ax > hw:
			return 0
		if v < 1.5:
			if ax > 6.0:
				return B[4] if x < 0.0 else B[3]
			var cx := int(floor(x))
			var gap: bool = cx == -5 or cx == -2 or cx == 1 or cx == 4
			return B[1] if gap else (B[5] if v < 1.0 else B[4])
		if not in_jaw(x + 1.6, y + 1.6, jy):
			return B[1]
		return (B[4] if x < 0.0 else B[3]) if v < 2.5 else B[3])
	if open > 0.0:
		var y := 8.0
		while y < jy:
			var x := -6.0
			while x <= 5.0:
				g.set_px(x, y, C.mix(SOCKET, F[3], 0.5) if y == jy - 1.0 else SOCKET)
				x += 1.0
			y += 1.0
	g.outline(func(_x: float, _y: float, _nx: int, ny: int) -> int: return C.mix(B[0], F[1], 0.75) if ny < 0 else B[0])

static func crown(seed) -> Array:
	var out := []
	var x := -10.0
	while x <= 10.0:
		out.append({ x = x, h = 13.0 + 13.0 * (1.0 - M.pow(x / 11.0, 2.0)), w = 2.3 + RNG.rand(x + 20.0, seed, 3.0) * 0.8, n = 37.0 + x * 3.0 + seed * 11.0, front = false })
		x += 2.0
	for s in [-1.0, 1.0]:
		out.append({ x = s * 11.0, y = -5.0, h = 10.0, w = 1.8, n = 61.0 + s * 13.0 + seed * 5.0, front = false })
	var x2 := -5.0
	while x2 <= 5.0:
		out.append({ x = x2, h = 5.0 + 3.0 * RNG.rand(x2 * 4.0 + 20.0, seed, 5.0), w = 1.6, n = 91.0 + x2 * 5.0 + seed * 7.0, front = true })
		x2 += 2.5
	return out

static func height(f: Dictionary, t: float, k: float) -> float:
	var leap: float = maxf(0.0, LIB.lnoise(t, D, 6.0, f.n * 3.1, 70.0) - 0.55) * 1.6
	return (f.h + 0.25 * f.h * LIB.lnoise(t, D, 8.0, f.n * 1.7, 5.0) + f.h * leap) * (0.9 + 0.1 * k)

static func particles(p, t: float, o: Dictionary, heat: Array, F: Array, back: bool) -> void:
	var sw = SWARM.begin(t)
	sw.ps.sparks = [F[7], F[6], F[4], F[2]]
	if back:
		FLY.cycle(t, D, 15, o.seed * 7 + 1, func(r) -> float: return r.range(1.7, 2.5), func(age: float, L: float, r, _i: int) -> void:
			var S0 := at(LIB.js_wrap(t - age, D), o.hover)
			var x0: float = S0.x + r.range(-6.0, 6.0)
			var y0: float = S0.y - 22.0 - r.range(0.0, 8.0)
			var xy: Array = FLY.fly(x0, y0, r.range(-5.0, 5.0), -r.range(16.0, 26.0), age, -12.0, 1.2)
			sw.add(SIM.P.SMOKE, xy[0] + M.sin(age * 1.3 + r.next() * 6.0) * 3.0 * age, xy[1], 0.0, 0.0, age, L, C.mix(C.hex("#5b5566"), F[2], 0.3), r.range(2.8, 4.4), SIM.PF.BIG))
		sw.draw(p)
		return
	FLY.cycle(t, D, 40, o.seed * 7 + 2, func(r) -> float: return r.range(0.18, 0.36), func(age: float, L: float, r, _i: int) -> void:
		var S0 := at(LIB.js_wrap(t - age, D), o.hover)
		var side: bool = r.chance(0.3)
		var a: float = r.sign_r() * r.range(0.9, 1.45) if side else r.range(-0.8, 0.8)
		var x0: float = S0.x + M.sin(a) * 10.5
		var y0: float = S0.y - 6.0 - M.cos(a) * 10.0 - (0.0 if side else r.range(2.0, 10.0))
		var xy: Array = FLY.fly(x0, y0, r.range(-6.0, 6.0) + M.sin(a) * 6.0, -r.range(18.0, 34.0), age, -95.0, 3.2)
		LIB.fire_puff(p, xy[0] + M.sin(age * 17.0 + r.next() * 6.0) * 0.8, xy[1], 1.0 - age / L, r.range(1.0, 2.2), r.next() * 100.0, heat))
	FLY.cycle(t, D, 18, o.seed * 7 + 3, 0.26, func(age: float, L: float, r, _i: int) -> void:
		var S0 := at(LIB.js_wrap(t - age, D), o.hover)
		var fx: float = r.range(-10.0, 10.0)
		var x0: float = S0.x + fx
		var y0: float = S0.y + top_y(fx) - r.range(4.0, 16.0) * (1.0 - absf(fx) / 14.0)
		var kk: float = 1.0 - age / L
		var x: float = x0 + r.range(-3.0, 3.0) * age
		var y: float = y0 - r.range(12.0, 20.0) * age
		var rr: float = r.range(0.9, 1.7) * (0.4 + 0.6 * kk)
		p.circle(x, y, rr + 0.6, heat[5] if kk > 0.5 else heat[6])
		if kk > 0.35:
			p.circle(x, y - 0.3, rr * 0.6, heat[2] if kk > 0.7 else heat[4]))
	FLY.cycle(t, D, 24, o.seed * 7 + 4, func(r) -> float: return r.range(1.0, 2.4), func(age: float, L: float, r, _i: int) -> void:
		var S0 := at(LIB.js_wrap(t - age, D), o.hover)
		var x0: float = S0.x + r.range(-11.0, 11.0)
		var y0: float = S0.y - r.range(6.0, 24.0)
		var s: float = r.next() * 100.0
		var xy: Array = FLY.fly(x0, y0, r.range(-22.0, 22.0), -r.range(25.0, 70.0), age, -20.0, 1.6)
		sw.add(SIM.P.EMBER, xy[0] + M.sin(age * 2.3 + s) * 4.0 * minf(1.0, age), xy[1], 0.0, 0.0, age, L, F[4], 2.0 if r.chance(0.3) else 1.0, 0, s))
	if o.floor:
		FLY.cycle(t, D, 5, o.seed * 7 + 5, func(r) -> float: return r.range(0.9, 1.4), func(age: float, L: float, r, _i: int) -> void:
			var S0 := at(LIB.js_wrap(t - age, D), o.hover)
			var b := LIB.bounce(S0.x + r.range(-6.0, 6.0), S0.y - r.range(10.0, 18.0), r.range(-28.0, 28.0), -r.range(50.0, 110.0), age, 430.0, -0.5, 0.42)
			sw.add(SIM.P.SPARK, b.x, b.y, 0.1 if b.rest else b.vx, 0.0 if b.rest else b.vy, age, L, 0, 1.0, 0, r.next() * 100.0))
	sw.draw(p)

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-14, -20, 28, 40)
		SWARM = LIB.Swarm.new()
	var t: float = LIB.shift(time, D, o.seed)
	var F: Array = C.fit(o.palette, 9)
	var heat: Array = F.duplicate()
	heat.reverse()
	var B: Array = C.fit(o.bone, 7)
	var S := at(t, o.hover)
	var k := flick(t)
	var lean: float = M.clamp(-S.vx / 60.0, -0.8, 0.8)
	var stretch: float = M.clamp(S.vy / 90.0, -0.3, 0.45)
	var tongues: Array = crown(o.seed)
	tongues.sort_custom(func(a, b) -> bool: return absf(a.x) > absf(b.x))
	var X := int(M.jround(S.x))
	var Y := int(M.jround(S.y))
	var lick := func(f: Dictionary) -> float:
		return LIB.lnoise(t, D, 5.0, f.n, 40.0) * 2.0 + lean * height(f, t, k) * 0.9 - M.clamp(f.x * 0.25, -2.0, 2.0)
	for li in 4:
		for f in tongues:
			if not f.front:
				LIB.tongue(p, X + f.x, Y + f.get("y", top_y(f.x) + 3.0), height(f, t, k) * (1.0 + stretch), f.w * (1.0 - 0.25 * absf(lean)), lick.call(f), t, D, f.n, heat, li)
	particles(p, t, o, heat, F, true)
	var g = GRID
	skull(g, B, F, jaw(t), t)
	g.draw(p, 1.0, X, Y)
	for s in [-1.0, 1.0]:
		var ex: float = X + s * 5.1 - 0.5
		var ey: float = Y - 2.4
		var fl: float = 0.75 + 0.25 * LIB.lnoise(t, D, 30.0, s * 9.0, 12.0)
		p.px(ex, ey, heat[0])
		p.px(ex + 1.0, ey, heat[1])
		p.px(ex, ey + 1.0, heat[2])
		p.px(ex + 1.0, ey + 1.0, heat[3])
		if fl > 0.8:
			p.px(ex, ey - 1.0, heat[3])
			p.px(ex + 1.0, ey - 1.0, heat[5])
		p.glow(ex + 1.0, ey + 1.0, 6.0, F[5], 0.45 * fl)
		p.glow(ex + 1.0, ey + 0.5, 3.0, F[7], 0.5 * fl)
	var open := jaw(t)
	if open > 0.0:
		p.glow(X, Y + 8.0 + open * 0.5, 4.0 + open * 2.0, F[5], 0.25 * open)
	for i in 9:
		var r = RNG.rng(o.seed, i, 21)
		var born: float = 1.98 + i * 0.03
		var age: float = LIB.js_wrap(t - born, D)
		var L: float = r.range(0.25, 0.45)
		if age >= L:
			continue
		var S0 := at(born, o.hover)
		var xy: Array = FLY.fly(S0.x + r.range(-3.0, 3.0), S0.y + 11.0, r.range(-22.0, 22.0), r.range(40.0, 75.0), age, -70.0, 3.5)
		LIB.fire_puff(p, xy[0], xy[1], 1.0 - age / L, r.range(1.1, 2.0), r.next() * 100.0, heat)
	for li in 4:
		for f in tongues:
			if f.front:
				LIB.tongue(p, X + f.x, Y + top_y(f.x) + 1.5, height(f, t, k) * (1.0 + stretch), f.w, lick.call(f) * 0.6, t, D, f.n, heat, li)
	particles(p, t, o, heat, F, false)
	var br: float = 0.92 + 0.08 * M.sin((t / D) * M.TAU * 2.0)
	p.glow(X + lean * 4.0, Y - 20.0, 74.0 * br * (0.9 + 0.1 * k), C.mix(F[4], F[5], 0.5), 0.48 * k)
	p.glow(X, Y - 21.0, 24.0, F[6], 0.3 * k)
	p.glow(X, Y - 15.0, 9.0, F[8], 0.16 * k)

static func draw_back(p, time: float, o: Dictionary) -> void:
	if not o.floor:
		return
	var t: float = LIB.shift(time, D, o.seed)
	var F: Array = C.fit(o.palette, 9)
	var S := at(t, o.hover)
	var k := flick(t)
	LIB.shadow(p, S.x, 0.0, 9.0, 1.6, C.hex("#0d0a12"), 0.6)
	var x := -30
	while x <= 30:
		p.glow(S.x + x, -1.0, 20.0, C.mix(F[4], F[5], 0.5), 0.15 * k * (1.0 - absf(x) / 40.0))
		x += 6
