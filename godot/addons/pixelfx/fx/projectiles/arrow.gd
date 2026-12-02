const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Arrow",
	desc = "An arrow in flight: a steel broadhead catching the light, a wooden shaft, fletching fluttering in the wind, streaks of air peeling off its head and swirling off its feathers.",
	tags = ["projectile", "arrow", "bow", "medieval", "directional", "loop"],
	size = Vector2i(112, 32),
	origin = Vector2i(92, 16),
	duration = 0.6,
	loop = true,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#7a1f2c", "#b8323c", "#e8e2d6", "#ffffff"],
		wood = ["#3a2414", "#6e4422", "#a8723c", "#d8a868"],
		steel = ["#2e3648", "#5a6680", "#9aa6ba", "#dfe7f2"],
		wind = "#b8c8e8",
		seed = 3,
	},
}

const HEAD := ["..LL....", "..sLLL..", "bbsSSSSW", "..dDDD..", "..DD...."]

const FLETCH := [
	["AAa.........", ".aAAa.......", "..aaAAa.....", "nkkkkkkkkkkk", "..cCCc......", ".cCCc.......", "CCc........."],
	[".AAa........", "..aAAa......", "..aaAAAa....", "nkkkkkkkkkkk", "..cCCCc.....", "..cCCc......", ".CCc........"],
	["AAAa........", "aAAa........", ".aaAAa......", "nkkkkkkkkkkk", "..ccCc......", "cCCc........", "CCc........."],
]

static func draw(p, t: float, o: Dictionary) -> void:
	var PL: Array = C.fit(o.palette, 4)
	var W: Array = C.fit(o.wood, 4)
	var ST: Array = C.fit(o.steel, 4)
	var wind: int = C.hex(o.wind)
	var S = o.seed
	var D: float = META.duration
	var fr := int(floor(t * 30.0 + 1e-6))
	var ph := t / D
	var left: float = -META.origin[0] + 2
	var LEN := 36.0
	LIB.beat(t, D, 9, S, func(r) -> float: return r.range(0.14, 0.26), func(age: float, life: float, r, _i) -> void:
		var k := age / life
		var top: float = -1.0 if r.chance(0.5) else 1.0
		var from: float = -3.0 if r.chance(0.6) else -LEN + 6.0
		var x0: float = from - age * r.range(160.0, 240.0)
		var ln: float = r.range(8.0, 16.0) * (0.5 + k)
		var y: float = 0.5 + top * (r.range(3.0, 5.0) + k * r.range(1.0, 2.5))
		if x0 - ln < left:
			return
		var cd: int = wind if k < 0.4 else C.mix(wind, C.hex("#2a2540"), (k - 0.4) * 1.2)
		p.line(x0, y, x0 - ln, y, func(u: float, _v: float) -> int: return C.mix(wind, C.WHITE, 0.5) if (u < 0.25 and k < 0.4) else cd, func(u: float, _v: float) -> float: return 1.0 if u < 0.65 else (1.0 - u) / 0.35)
	)
	LIB.beat(t, D, 6, S + 3, func(r) -> float: return r.range(0.15, 0.25), func(age: float, life: float, r, _i) -> void:
		var k := age / life
		var cx: float = -LEN - 2.0 - age * r.range(100.0, 150.0)
		var cy: float = 0.5 + r.sign_r() * r.range(2.0, 4.0)
		var a: float = age * 30.0 + r.range(0.0, M.TAU)
		var rr: float = 1.2 + k * 1.5
		if cx < left + 4:
			return
		for i in 4:
			p.dot(cx + M.cos(a + i * 0.5) * rr, cy + M.sin(a + i * 0.5) * rr, wind, (1.0 - k) * (1.0 - i * 0.2))
	)
	p.line(-LEN + 11, 0, -7, 0, W[2])
	var x := -LEN + 14
	while x < -8:
		p.px(x, 0, W[3])
		x += 6
	var pose: Array = FLETCH[int(floor(RNG.rand(fr, S) * 3.0))]
	p.sprite(pose, { a = PL[2], A = PL[3], c = PL[0], C = PL[1], k = W[1], n = W[0] }, -LEN, -3)
	p.sprite(HEAD, { L = ST[3], s = ST[2], S = ST[2], d = ST[0], D = ST[1], b = W[0], W = C.WHITE }, -7, -2)
	var g := fmod(ph * 2.0, 1.0)
	if g < 0.25:
		SIM.sparkle(p, -5 + g * 16, -1, 1 + M.jround(2.0 * M.sin((g / 0.25) * PI)), C.WHITE, ST[3], 0.25)
