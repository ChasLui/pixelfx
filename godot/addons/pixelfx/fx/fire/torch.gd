const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Torch",
	desc = "A wall torch on an iron bracket: a licking flame leaping off a pitch-soaked wrap, licks and puffs torn off its tips, smoke, embers, a flickering light on the wall.",
	tags = ["fire", "torch", "prop", "light", "wall", "dungeon", "loop"],
	size = Vector2i(72, 120),
	origin = Vector2i(36, 94),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		wood = ["#0e080a", "#24130f", "#3b2216", "#5a3520", "#8a5a34", "#b9884f"],
		iron = ["#0d0b12", "#1e1b26", "#363242", "#5b5566", "#8a8396"],
		seed = 4,
	},
}

const D := 2.0
const BASE := -16.0
const TONGUES := [
	[-1.9, -1, 0.74, 2.0, 1],
	[2.1, -1, 0.7, 2.0, 1],
	[-3.4, 0.5, 0.42, 1.6, 0],
	[3.6, 0.5, 0.46, 1.6, 0],
	[0, 0, 1, 2.9, 0],
]

static func plate(p, I: Array, H: Array, fl: float) -> void:
	p.shade(-5.5, -5.5, 5.5, 11.5, func(x: float, y: float, o) -> void:
		if x < -5 or x > 5 or y < -5 or y > 11:
			o.c = I[0]
			return
		var rv := absf(x) < 0.6 and (absf(y + 3.5) < 0.6 or absf(y - 9.5) < 0.6)
		if rv:
			o.c = C.mix(I[4], H[3], 0.35 * fl)
			return
		if y < -4 or x < -4:
			o.c = C.mix(I[3], H[4], 0.3 * fl)
			return
		if y > 10 or x > 4:
			o.c = I[1]
			return
		o.c = I[2] if y < 2 else I[1])

static func handle(p, W: Array) -> void:
	p.shade(-3, -12, 3, 15, func(x: float, y: float, o) -> void:
		var half := 1.3 + M.clamp((14.0 - y) / 26.0) * 0.9
		if absf(x) > half + 0.5 or y > 14.5:
			return
		if absf(x) > half - 0.5 or y > 13.5:
			o.c = W[0]
			return
		var g := RNG.rand(floorf(y / 3.0), M.jround(x), 9)
		if x < -0.3:
			o.c = W[2] if g < 0.3 else W[4]
		else:
			o.c = W[1] if g < 0.4 else W[2])

static func ring_plate(p, I: Array, H: Array, fl: float) -> void:
	p.rect(-3, -2, 7, 4, I[0])
	p.rect(-2, -1, 5, 1, C.mix(I[4], H[3], 0.3 * fl))
	p.rect(-2, 0, 5, 1, I[2])

static func head_wrap(p, W: Array, I: Array, H: Array, t: float) -> void:
	p.shade(-6, BASE - 2.0, 6, -9, func(x: float, y: float, o) -> void:
		var v := (y - (BASE - 1.5)) / 7.5
		var half := 4.6 - v * 1.9
		if absf(x) > half + 0.5 or y < BASE - 1.5 or y > -9.5:
			return
		if absf(x) > half - 0.5 or y > -10.5:
			o.c = W[0]
			return
		var cord := int(floorf(y - x * 0.6 + 40.0)) % 3 == 0
		var h := RNG.rand(floorf(x), floorf(y), 31)
		if v < 0.45:
			if h < 0.42:
				var g := 0.5 + 0.5 * M.sin((t / D) * PI * 4.0 + h * 40.0)
				o.k = 0.3 * g
				o.c = H[2] if g > 0.66 else (H[4] if g > 0.33 else H[5])
				return
			o.c = W[0] if h < 0.75 else W[1]
			return
		if cord:
			o.c = I[2]
			return
		o.c = W[3] if x < -1 else (W[2] if x < 1.5 else W[1]))

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var W := C.fit(o.wood, 6)
	var I := C.fit(o.iron, 5)
	var S = o.seed
	var NL := LIB.noise_for(D)
	var fl0: float = 0.74 + 0.16 * NL.call(t, 7.3, S + 1) + 0.1 * NL.call(t, 19, S + 2)
	plate(p, I, H, fl0)
	handle(p, W)
	ring_plate(p, I, H, fl0)
	var mid := func(_fl: float) -> void:
		head_wrap(p, W, I, H, t)
	LIB.burn(p, t, TONGUES, {
		H = H, D = D, NL = NL, S = S, x = 0.0, y = BASE, height = 20.0, lean = 0.12, spread = 4.0,
		puffs = 10, licks = 5, smoke = 7, smokeSize = 2.3, smokeLife = [1.3, 2.1], embers = 7,
		glowR = 48.0, glow = 1.25, wind = 2.0, mid = mid,
	})
