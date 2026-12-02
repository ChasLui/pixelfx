const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Heart pickup",
	desc = "A plump glossy heart hovering over its shadow beats lub-dub: a big squash and stretch, a smaller echo, light and a thin ring pulsing out, tiny hearts drifting off.",
	tags = ["pickup", "heart", "health", "life", "loop"],
	size = Vector2i(56, 60),
	origin = Vector2i(28, 52),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#1a0408", "#4a0a14", "#8a1222", "#d02436", "#ff4a56", "#ff8a8e", "#ffd0cc", "#ffffff"], seed = 4 },
}

static var L = LIB.Layer.new(40, 40)
static var INK: int = C.hex("#12060c")
const HOVER := 18.0
const W := 7.2
const MINI := [".a.a.", "abbba", ".aba.", "..a.."]
const LUB := 0.04
const DUB := 0.24

static func beat(ph: float, at: float, s: float) -> float:
	var u: float = ph - at
	if u < 0.0 or u > 0.3:
		return 0.0
	return s * M.exp(-u * 16.0) * M.cos(u * 34.0)

static func pulse(ph: float) -> float:
	return beat(ph, LUB, 1.0) + beat(ph, DUB, 0.55) + beat(ph + 1.0, LUB, 1.0)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var y: float = -HOVER - 1.2 * M.sin(ph * M.TAU)
	LIB.blobShadow(p, 0.0, 8.0 + 1.5 * pulse(ph), 0.8)
	FLY.cycle(t, META.duration, 4, o.seed, 0.95, func(age: float, life: float, r, i: int) -> void:
		var side := 1.0 if i % 2 else -1.0
		var k: float = age / life
		var x: float = side * (r.range(2, 5) + age * r.range(9, 15)) + M.sin(age * 7.0 + r.range(0, M.TAU)) * 1.5
		var yy: float = y - 5.0 - age * r.range(14, 19)
		var a: float = minf(1.0, age / 0.12) * (1.0 - k * k)
		p.sprite(MINI, { a = C8[5] if k < 0.5 else C8[4], b = C.WHITE if k < 0.3 else C8[6] }, M.jround(x - 2.5), M.jround(yy - 2.0), { a = a * 1.3 })
		p.glow(x, yy, 5.0, C8[4], 0.3 * a))

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var y: float = -HOVER - 1.2 * M.sin(ph * M.TAU)
	var b: float = pulse(ph)
	var sx: float = 1.0 + 0.16 * b
	var sy: float = 1.0 - 0.13 * b
	var cy: float = M.jround(y)
	p.glow(0.0, cy, 22.0 + 6.0 * maxf(0.0, b), C8[4], 0.26 + 0.3 * maxf(0.0, b))
	L.begin(-20.0, cy - 20.0)
	LIB.pillow(L, -12.0, cy - 11.0, 12.0, cy + 11.0, func(x: float, yy: float) -> float:
		return LIB.heartSdf(x, yy, 0.0, cy, W * sx, W * sy), func(lt: float, e: float, x: float, yy: float) -> int:
		if lt > 0.92 and e > 1.2:
			return C.WHITE
		if lt > 0.8:
			return C8[6]
		if lt > 0.6:
			return C8[5]
		if lt > 0.38:
			return C8[4]
		if lt > 0.12:
			return C8[3]
		return C8[2], 3.6)
	L.outline(INK).draw(p)
	var u: float = LIB.wrap(ph - LUB, 1.0)
	if u < 0.28:
		var k: float = u / 0.28
		var r: float = 9.0 + 8.0 * (1.0 - M.pow(1.0 - k, 3.0))
		p.ring(0.0, cy, r, 1.0, C8[6] if k < 0.2 else C8[5], 0.85 * (1.0 - k))
		p.glow_ring(0.0, cy, r, 4.0, C8[4], 0.25 * (1.0 - k))
	var g: float = LIB.wrap(ph - LUB - 0.08, 0.5)
	if g < 0.12:
		LIB.glint(p, -3.5, cy - 4.0, 2.6 * M.sin((g / 0.12) * PI), C.WHITE, 0.45)
