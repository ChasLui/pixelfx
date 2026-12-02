const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const META := {
	name = "Gem spin",
	desc = "A brilliant-cut ruby turning on its axis: real facets catch the light in turn, flashes roll over the crown, refracted light slides across the floor, sparkles wink round it.",
	tags = ["pickup", "gem", "jewel", "treasure", "ruby", "loop"],
	size = Vector2i(64, 64),
	origin = Vector2i(32, 56),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#16040e", "#3e0a1e", "#760e2e", "#b8163c", "#ec3250", "#ff7482", "#ffc4c8", "#ffffff"], seed = 6 },
}

static var GEM := LIB.brilliant(7.5, 3.2, 0.5, 9.5, 0.9)
static var L = LIB.Layer.new(32, 32)
const HOVER := 19.0

static func pose(t: float, T: float) -> Dictionary:
	return { y = -HOVER - 1.8 * M.sin((t / T) * M.TAU), spin = (t / T) * PI }

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var T: float = META.duration
	var ps: Dictionary = pose(t, T)
	var y: float = ps.y
	var spin: float = ps.spin
	var lift: float = (-y - HOVER + 2.0) / 4.0
	LIB.blobShadow(p, 0.0, 8.0 - lift * 1.5, 0.75 - lift * 0.2)
	var k := 0
	while k < 3:
		var a: float = spin * 4.0 + (k * M.TAU) / 3.0
		var x: float = M.sin(a) * 9.0
		var k2: float = 0.5 + 0.5 * M.cos(a)
		if k2 >= 0.15:
			p.dot(x, 0.0, C8[6] if k2 > 0.7 else C8[5], k2 * 1.2)
			p.dot(x + 1.0, 0.0, C8[4], k2 * 0.8)
			p.dot(x - 1.0, 0.0, C8[4], k2 * 0.6)
			p.glow(x + 0.5, 0.0, 6.0, C8[5], 0.3 * k2)
		k += 1

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var T: float = META.duration
	var ps: Dictionary = pose(t, T)
	var y: float = ps.y
	var spin: float = ps.spin
	p.glow_ring(0.0, y - 1.0, 5.0, 15.0, C8[4], 0.34)
	p.glow(0.0, y, 26.0, C8[3], 0.14)
	LIB.drawGem(L, p, GEM, 0.0, y, spin, C8, 0.22)
	var f: float = fmod((spin * 4.0) / M.TAU, 1.0)
	var fk: float = maxf(0.0, 1.0 - absf(f - 0.5) / 0.08)
	if fk > 0.0:
		LIB.glint(p, -3.0, y - 3.0, 3.4 * M.ease("outQuad", fk), C8[6], 0.45 * fk)
	var i := 0
	while i < 8:
		var life := 0.4
		var age: float = LIB.wrap(t - (i / 8.0) * T - RNG.rand(i, o.seed, 3) * 0.1, T)
		if age <= life:
			var a: float = RNG.rand(i, o.seed, 1) * M.TAU + i * 2.4
			var d: float = 10.0 + RNG.rand(i, o.seed, 2) * 7.0
			var k: float = M.sin((age / life) * PI)
			LIB.glint(p, M.cos(a) * d, y + M.sin(a) * d * 0.8 - age * 6.0, int(M.jround(2.4 * k * (0.6 + 0.4 * RNG.rand(i, 9)))), C8[6] if i % 3 else C.WHITE, 0.4 * k)
		i += 1
