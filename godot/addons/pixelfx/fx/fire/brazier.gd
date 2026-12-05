const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Brazier",
	desc = "An iron bowl on a tripod heaped with glowing coals and a big roaring fire, sparks and embers streaming up off it, light on the iron and the floor.",
	tags = ["fire", "brazier", "prop", "light", "sparks", "ambient", "loop"],
	size = Vector2i(112, 148),
	origin = Vector2i(56, 136),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		iron = ["#0b0910", "#1c1924", "#302c3a", "#4c4658", "#78708a"],
		seed = 8,
	},
}

const D := 3.0
const RIM := -25.0
const RX := 15.0
const RY := 3.0
const TONGUES := [
	[-7, -1.5, 0.5, 2.0, 1],
	[7.2, -1.5, 0.55, 2.0, 1],
	[-3, -2.5, 0.84, 2.2, 1],
	[3.3, -2.5, 0.86, 2.2, 1],
	[-11.5, 0.5, 0.2, 1.5, 0],
	[11.5, 0.5, 0.22, 1.5, 0],
	[-8.3, 0, 0.34, 2.0, 0],
	[8.5, 0, 0.38, 2.0, 0],
	[-4.7, -0.5, 0.6, 2.8, 0],
	[4.9, -0.5, 0.64, 2.8, 0],
	[0, -1, 1, 3.6, 0],
]

static func stand(p, I: Array, H: Array, fl: float) -> void:
	var leg := func(x0: float, y0: float, x1: float, y1: float) -> void:
		p.line(x0, y0, x1, y1, I[0])
		p.line(x0 + 1, y0, x1 + 1, y1, I[2])
		p.line(x0 + 2, y0, x1 + 2, y1, I[0])
	p.ellipse(0, -9, 9, 1.8, func(d: float, _a: float) -> int:
		return I[2] if d > 0.6 else 0)
	leg.call(-6, -17, -12, -1)
	leg.call(4, -17, 10, -1)
	p.rect(-14, -1, 5, 1, I[2])
	p.rect(-15, 0, 6, 1, I[0])
	p.px(-15, -1, I[3])
	p.rect(9, -1, 5, 1, I[2])
	p.rect(9, 0, 6, 1, I[0])
	p.px(13, -1, I[3])
	p.rect(-1, -16, 3, 15, I[0])
	p.rect(0, -16, 1, 15, C.mix(I[3], H[4], 0.15 * fl))
	p.rect(-2, -1, 5, 1, I[2])
	p.rect(-2, 0, 5, 1, I[0])
	p.ellipse(0, -9, 9, 1.8, func(d: float, a: float) -> int:
		if M.sin(a) > 0 and d > 0.55:
			return I[0] if d > 0.85 else I[3]
		return 0)

static func bowl(p, I: Array, H: Array, fl: float) -> void:
	p.shade(-RX - 1, RIM - 1, RX + 1, RIM + 9, func(x: float, y: float, o) -> void:
		var v := (y - RIM) / 9.0
		var hw: float = RX * sqrt(maxf(0.0, 1.0 - v * v * 0.9)) - ((v - 0.5) * 6.0 if v > 0.5 else 0.0)
		if absf(x) > hw + 0.5 or y < RIM:
			return
		if absf(x) > hw - 0.5 or v > 0.92:
			o.c = I[0]
			return
		if y < RIM + 1:
			o.c = C.mix(I[3], H[4], 0.5 * fl)
			return
		if y < RIM + 2:
			o.c = I[2]
			return
		if y < RIM + 3:
			o.c = C.mix(I[4], H[4], 0.25 * fl) if int(M.jround(x)) % 4 == 0 else I[0]
			return
		o.c = I[2] if x < -RX * 0.45 else (I[1] if x < RX * 0.25 else I[0]))

static func coals(p, I: Array, H: Array, t: float, S) -> void:
	p.shade(-RX, RIM - 6, RX, RIM + 1, func(x: float, y: float, o) -> int:
		var top: float = RIM - 1.0 - 4.0 * maxf(0.0, 1.0 - M.pow(x / (RX - 1.0), 2.0))
		if y < top or y > RIM + 0.5 or absf(x) > RX - 0.5:
			return 0
		var lump := RNG.rand(floorf((x + floorf(y) * 1.5) / 3.0), floorf(y / 2.0), S + 20)
		var edge := y < top + 1
		if RNG.rand(floorf(x), floorf(y), S + 21) < 0.16 or (edge and lump < 0.3):
			return I[0]
		var g := (0.5 + 0.5 * M.sin((t / D) * PI * 4.0 + lump * 40.0)) * (0.7 if edge else 1.0)
		o.k = 0.3 * g
		if g > 0.72:
			return H[2]
		if g > 0.5:
			return H[3]
		if g > 0.3:
			return H[4]
		if g > 0.15:
			return H[5]
		return H[6])

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var I := C.fit(o.iron, 5)
	var S = o.seed
	var NL := LIB.noise_for(D)
	var fl: float = 0.74 + 0.16 * NL.call(t, 7.3, S + 1) + 0.1 * NL.call(t, 19, S + 2)
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
	var SPARKS := [H[1], H[2], H[4], H[5]]
	var EMB := [H[1], H[2], H[4], H[6]]
	LIB.floor_light(p, 0, 0.5, 40, 7, GLOW, 0.32 * fl)
	stand(p, I, H, fl)
	p.ellipse(0, RIM, RX, RY, func(d: float, a: float) -> int:
		if M.sin(a) < 0 and d > 0.7:
			return I[0] if d > 0.88 else C.mix(I[3], H[4], 0.3 * fl)
		return 0)
	var mid := func(_fl: float) -> void:
		coals(p, I, H, t, S)
		bowl(p, I, H, fl)
	LIB.burn(p, t, TONGUES, {
		H = H, D = D, NL = NL, S = S, x = 0.0, y = RIM, height = 32.0, lean = 0.1, spread = 7.0,
		puffs = 8, licks = 4, smoke = 14, smokeSize = 3.0, smokeLife = [1.6, 2.4], embers = 10,
		glowR = 58.0, glow = 1.4, wind = 3.0, mid = mid,
	})
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_brazier_sparks(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(H), PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, RIM]))
			LIB._merge_ly(p, sp_ly)
			return

	var make_spark := func(r, _j) -> Dictionary:
		var side: float = r.range(-1.0, 1.0)
		var y0: float = RIM - r.range(4.0, 18.0)
		var vx0: float = side * r.range(10.0, 40.0)
		var vy0: float = -r.range(70.0, 150.0)
		var life0: float = r.range(0.7, 1.7)
		var a0: float = r.range(0.0, 6.3)
		var w0: float = r.range(1.8, 3.2)
		var m0: float = r.range(3.0, 8.0)
		var big0: bool = r.chance(0.12)
		return { x = side * 8.0, y = y0, vx = vx0, vy = vy0, life = life0, a = a0, w = w0, m = m0, big = big0 }
	var draw_spark := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(q.x, q.y, q.vx, q.vy, age, 0.0, -22.0, 1.9, 1.9)
		var k: float = 1.0 - age / q.life
		var mm: float = minf(1.0, age * 1.5)
		var wob: float = q.m * (M.sin(age * q.w + q.a) - M.sin(q.a)) * mm
		var wv: float = q.m * q.w * M.cos(age * q.w + q.a) * mm
		var vx: float = xy[2] + wv
		if sqrt(vx * vx + xy[3] * xy[3]) > 40:
			LIB.spark(p, xy[0] + wob, xy[1], vx, xy[3], k, SPARKS)
		else:
			LIB.ember(p, xy[0] + wob, xy[1], k, 2.0 if q.big else 1.0, EMB, age * 40.0 + q.a)
	LIB.looped(t, D, 60, S + 600, make_spark, draw_spark)
