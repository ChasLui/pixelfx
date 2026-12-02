const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const META := {
	name = "Coin spin",
	desc = "A thick gold coin turning on its edge: an embossed star face, a reeded rim showing as it goes edge-on, a flash sweeping the face, bobbing over its shadow.",
	tags = ["pickup", "coin", "gold", "money", "loop"],
	size = Vector2i(56, 56),
	origin = Vector2i(28, 48),
	duration = 1.6,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#1e1206", "#4a2c08", "#86520c", "#c48412", "#f0b424", "#ffe066", "#fff6c4", "#ffffff"], seed = 3 },
}

static var L = LIB.Layer.new(32, 32)
const R := 7.0
const TH := 3.0
const HOVER := 17.0

static func draw_back(p, t: float, o: Dictionary) -> void:
	var T: float = META.duration
	var ph: float = t / T
	var th: float = ph * M.TAU
	var y: float = -HOVER - 2.0 * M.sin(ph * M.TAU)
	LIB.blobShadow(p, 0.0, 2.5 + 4.5 * absf(M.cos(th)) + 1.5 * absf(M.sin(th)), 0.85 - (-y - HOVER + 2.0) * 0.06)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var T: float = META.duration
	var ph: float = t / T
	var th: float = ph * M.TAU
	var y: float = -HOVER - 2.0 * M.sin(ph * M.TAU)
	var facing: float = absf(M.cos(th))
	p.glow(0.0, y, 20.0, C8[4], 0.3 + 0.12 * facing)
	var flash: float = LIB.coin3d(L, p, 0.0, y, R, TH, th, C8)
	p.glow(-1.0, y - 1.0, 12.0, C8[6], 0.35 * flash)
	if flash > 0.3:
		LIB.glint(p, -4.0, y - 4.0, 1.0 + 3.2 * flash, C8[6], 0.5 * flash)
	var i := 0
	while i < 5:
		var life := 0.35
		var age: float = LIB.wrap(t - (i / 5.0) * T - RNG.rand(i, o.seed, 3) * 0.08, T)
		if age <= life:
			var a: float = RNG.rand(i, o.seed, 1) * M.TAU + i * 2.1
			var d: float = 10.0 + RNG.rand(i, o.seed, 2) * 5.0
			var k: float = M.sin((age / life) * PI)
			LIB.glint(p, M.cos(a) * d, y + M.sin(a) * d * 0.85 - age * 8.0, int(M.jround(2.0 * k)), C8[6] if i % 2 else C.WHITE, 0.35 * k)
		i += 1
