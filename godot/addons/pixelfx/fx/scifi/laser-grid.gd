const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Laser grid",
	desc = "Security lasers between two steel posts: red beams slide and scissor across, dust and haze light up only where they cut through, and the floor sweepers scorch and spark.",
	tags = ["scifi", "laser", "security", "trap", "hazard", "beam", "ground", "loop"],
	size = Vector2i(128, 84),
	origin = Vector2i(64, 76),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1a0408", "#4a0a12", "#8a1020", "#d01c2a", "#ff4a4a", "#ff9a90", "#ffe4e0", "#ffffff"],
		metal = ["#0e0d14", "#1e1c27", "#312e3e", "#4b4759", "#6f6a82", "#9d98b0"],
		seed = 31,
	},
}

const D := 3.0
const PX := 48.0
const TOP := -64.0
const IN := 44.0
const SLIDE := [[-14.0, 8.0, 1.0, 0.0], [-31.0, 12.0, 2.0, 1.3], [-48.0, 9.0, 1.0, 3.6]]

static var _cache := {}

static func sweep_x(t: float, s: int) -> float:
	return s * (34.0 - 68.0 * (0.5 - 0.5 * M.cos(M.TAU * (t / D) + (0.0 if s > 0 else 1.9))))

static func slide_y(t: float, b: Array) -> float:
	return b[0] + b[1] * M.sin(M.TAU * b[2] * (t / D) + b[3])

static func beams(t: float) -> Array:
	var out := []
	for b in SLIDE:
		var y: float = slide_y(t, b)
		out.append([-IN, y, IN, y])
	for s in [-1, 1]:
		out.append([s * IN, TOP + 6.0, sweep_x(t, s), 0.0])
	return out

static func laser(p, b: Array, PAL: Array, t: float, seed) -> void:
	var x0: float = b[0]
	var y0: float = b[1]
	var x1: float = b[2]
	var y1: float = b[3]
	var steep: bool = absf(y1 - y0) > absf(x1 - x0)
	var ox := 1 if steep else 0
	var oy := 0 if steep else 1
	for s in [-1, 1]:
		p.line(x0 + s * ox, y0 + s * oy, x1 + s * ox, y1 + s * oy, PAL[4] if s < 0 else PAL[3])
	p.line(x0, y0, x1, y1, func(u: float, _v: float) -> int: return PAL[6] if LIB.jmod(u * 5.0 - t * 3.0, 1.0) < 0.12 else C.WHITE)
	var L: float = sqrt(M.pow(x1 - x0, 2.0) + M.pow(y1 - y0, 2.0))
	var d := 0.0
	while d <= L:
		var x: float = M.lerp(x0, x1, d / L)
		var y: float = M.lerp(y0, y1, d / L)
		var h: float = 0.5 + 0.5 * M.tile_fbm(x / 14.0 + (t / D) * 4.0, y / 10.0, 4.0, 0.0, seed)
		p.glow(x, y, 6.0 + 4.0 * h, PAL[3], 0.14 + 0.3 * h * h)
		d += 5.0

static func cross(a: Array, b: Array) -> Variant:
	var x1: float = a[0]
	var y1: float = a[1]
	var x2: float = a[2]
	var y2: float = a[3]
	var x3: float = b[0]
	var y3: float = b[1]
	var x4: float = b[2]
	var y4: float = b[3]
	var d: float = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
	if absf(d) < 1e-6:
		return null
	var u: float = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / d
	var v: float = -((x1 - x2) * (y1 - y3) - (y1 - y2) * (x1 - x3)) / d
	if u >= 0.0 and u <= 1.0 and v >= 0.0 and v <= 1.0:
		return [x1 + u * (x2 - x1), y1 + u * (y2 - y1)]
	return null

static func near(b: Array, x: float, y: float) -> float:
	var dx: float = b[2] - b[0]
	var dy: float = b[3] - b[1]
	var u: float = M.clamp(((x - b[0]) * dx + (y - b[1]) * dy) / (dx * dx + dy * dy))
	var ex: float = b[0] + dx * u - x
	var ey: float = b[1] + dy * u - y
	return sqrt(ex * ex + ey * ey)

static func post(p, s: int, H: Array, PAL: Array, t: float) -> void:
	var x0: float = s * PX - 4.0
	var B := []
	for b in SLIDE:
		B.append(slide_y(t, b))
	for y in range(int(TOP) + 4, 0):
		var glint := 0.0
		for by in B:
			glint = maxf(glint, M.exp(-M.pow((y - by) / 2.5, 2.0)))
		for i in 8:
			var x := x0 + i
			var inner: bool = i >= 6 if s < 0 else i <= 1
			var c: int = H[0] if i == 0 or i == 7 else (H[4] if i == 1 else (H[3] if i == 2 else (H[1] if i == 4 else (H[2] if i == 6 else H[3]))))
			if inner and i != 0 and i != 7 and glint > 0.35:
				c = PAL[5] if glint > 0.75 else PAL[3]
			p.px(x, y, c)
	var y2 := int(TOP) + 12
	while y2 < -4:
		p.px(x0 + 3.0, y2, H[5])
		y2 += 9
	for y in range(int(TOP), int(TOP) + 10):
		for i in range(-1, 9):
			p.px(x0 + i, y, H[0] if i == -1 or i == 8 or y == int(TOP) or y == int(TOP) + 9 else (H[5] if y == int(TOP) + 1 else (H[4] if i < 3 else H[2])))
	p.px(s * IN, TOP + 6.0, C.WHITE)
	p.px(s * IN, TOP + 5.0, PAL[5])
	p.px(s * IN, TOP + 7.0, PAL[4])
	for i in range(-3, 11):
		p.px(x0 + i, -2, H[0] if i == -3 or i == 10 else H[4])
		p.px(x0 + i, -1, H[0] if i == -3 or i == 10 else H[2])
		p.px(x0 + i, 0, H[1])
	for by in B:
		var y := int(M.jround(by))
		for j in range(-2, 3):
			for i in 4:
				p.px((x0 + 5.0 + i) if s < 0 else (x0 - 1.0 + i), y + j, H[0] if absi(j) == 2 or i == (3 if s < 0 else 0) else (H[5] if j < 0 else H[3]))
		p.px(s * IN, y, C.WHITE)
		p.glow(s * IN, y, 7, PAL[4], 0.55)
	p.glow(s * IN, TOP + 6.0, 8, PAL[4], 0.55)

static func ghosts(o: Dictionary, PAL: Array):
	var key := "%s:%s" % [o.seed, str(o.palette)]
	if _cache.has(key):
		return _cache[key]
	var rn = RNG.Rng.new(o.seed)
	var gh = LIB.Ghosts.new(D, { ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[4], PAL[3]], box = [-62, -80, 62, 7] })
	for i in 36:
		var tb: float = (i / 36.0) * D + rn.range(0, 0.05)
		var s := 1 if i % 2 != 0 else -1
		var x: float = sweep_x(tb, s)
		var diff: float = sweep_x(tb + 0.02, s) - x
		var dir: float = signf(diff) if diff != 0.0 else 1.0
		var a: float = -PI / 2.0 - dir * rn.range(0.2, 1.1)
		gh.add(tb, SIM.P.SPARK, x, -1, M.cos(a) * rn.range(50, 140), M.sin(a) * rn.range(50, 140), rn.range(0.2, 0.45))
		if i % 4 == 0:
			gh.add(tb, SIM.P.SMOKE, x, -2, rn.range(-4, 4), -rn.range(6, 14), rn.range(0.8, 1.2), C.hex("#3a2a30"), rn.range(1.6, 2.4))
	_cache[key] = gh
	return gh

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var H: Array = C.fit(o.metal, 6)
	var B: Array = beams(t)
	var S = o.seed
	for s in [-1, 1]:
		for k in 14:
			var ago: float = k * 0.025
			var x: float = sweep_x(t - ago, s)
			var c: int = C.WHITE if k < 2 else (PAL[6] if k < 5 else (PAL[4] if k < 9 else PAL[3]))
			p.dot(x, 0, c, 1.0 - k / 14.0)
			p.dot(x, 1, PAL[3], 0.6 - k / 24.0)
	var gx := -40.0
	while gx <= 40.0:
		p.glow(gx, -2, 20, PAL[3], 0.12)
		gx += 20.0
	var ph: float = t / D
	for y in range(-60, 0):
		for x in range(int(-IN) + 1, int(IN)):
			var d := 99.0
			for b in B:
				d = minf(d, near(b, x + 0.5, y + 0.5))
			if d > 11.0:
				continue
			var low: float = 0.35 + 0.65 * M.clamp((y + 60.0) / 50.0)
			var n: float = 0.5 + 0.5 * M.tile_fbm((x + 0.5) / 18.0 + ph * 3.0, (y + 0.5) / 7.0 + 0.4 * M.sin(M.TAU * ph), 3.0, 0.0, S + 7, 2)
			var dens: float = M.clamp((n - 0.42) * 2.2) * low
			if dens <= 0.02:
				continue
			var lit: float = M.exp(-d / 4.5)
			p.blend(x + 0.5, y + 0.5, PAL[4] if lit > 0.5 else (PAL[3] if lit > 0.15 else PAL[1]), dens * 0.8 * lit)
	for s in [-1, 1]:
		post(p, s, H, PAL, t)
	for b in B:
		laser(p, b, PAL, t, S)
	for i in 90:
		var x: float = (RNG.rand(S, i) * 2.0 - 1.0) * (IN - 3.0) + 4.0 * M.sin(M.TAU * (t / D) + i)
		var y: float = -2.0 - RNG.rand(S, i, 1) * 62.0 + 3.0 * M.sin(M.TAU * 2.0 * (t / D) + i * 1.7)
		var d := 9.0
		for b in B:
			d = minf(d, near(b, x, y))
		if d < 1.6:
			p.px(x, y, C.WHITE if d < 0.9 else PAL[6])
			p.glow(x, y, 3, PAL[5], 0.45)
	for i in B.size():
		for j in range(i + 1, B.size()):
			var c: Variant = cross(B[i], B[j])
			if c == null:
				continue
			p.glow(c[0], c[1], 9, PAL[5], 0.4)
			SIM.sparkle(p, c[0], c[1], 2, PAL[6], PAL[5], 0.3)
	for s in [-1, 1]:
		var x: float = sweep_x(t, s)
		p.px(x, -1, C.WHITE)
		p.px(x - 1.0, 0, PAL[6])
		p.px(x + 1.0, 0, PAL[6])
		p.glow(x, -1, 10, PAL[4], 0.55)
		p.glow(x, -1, 4, C.WHITE, 0.35)
	ghosts(o, PAL).at(t).draw(p)
