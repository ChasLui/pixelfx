extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Spore burst",
	desc = "A toadstool pushes up, swells and trembles as its gills glow, then squashes and puffs a lumpy cloud of glowing spores that billows up and drifts down twinkling.",
	tags = ["nature", "mushroom", "spores", "poison", "cloud", "ground", "one-shot"],
	size = Vector2i(212, 132),
	origin = Vector2i(106, 118),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#06141c", "#0c2a34", "#11484e", "#17706a", "#22a08a", "#4cd0a8", "#a8f4d0", "#f0fff6"],
		cap = ["#1a0c1e", "#3a1438", "#62204e", "#8e3462", "#bc5276", "#e88a96"],
		stem = ["#2a2230", "#5a4e5e", "#9a8e98", "#d8ccd0", "#f6eeee"],
		seed = 9,
	},
}

const GROW := 0.32
const PUFF := 0.8
const SINK := 2.15
const SPOTS := [[-0.45, 0.45, 1.4], [0.1, 0.72, 1.8], [0.55, 0.38, 1.2], [-0.12, 0.25, 1], [0.3, 0.12, 0.9], [-0.7, 0.16, 0.8]]

static func toadstool(p, K: Array, Sm: Array, Cs: Array, g: float, sx: float, sy: float, glow: float, sink: float) -> void:
	var H := 17.0 * g
	var cw := 17.0 * sx * g
	var ch := 13.0 * sy * g
	var base := sink
	var top := base - H
	if g < 0.05:
		return
	var y := int(floor(top))
	while y <= minf(0.0, base):
		for x in range(-4, 5):
			var w := 3.0 + ((y - top) / H) * 1.0
			if absf(x + 0.5) > w:
				continue
			var q := (x + 0.5 + w) / (2.0 * w)
			var c: int
			if absf(x + 0.5) > w - 0.8:
				c = Sm[1]
			elif q < 0.4:
				c = Sm[4]
			elif q < 0.7:
				c = Sm[3]
			else:
				c = Sm[2]
			p.px(x, y, c)
		y += 1
	var ring := top + H * 0.3
	if ring <= 0.0:
		for x in range(-5, 6):
			p.px(x, ring + (1 if absi(x) > 3 else 0), Sm[1] if absi(x) > 4 else Sm[3])
	var gy := top + 1.0
	if gy <= 0.0:
		for x in range(int(floor(-cw)), int(ceil(cw)) + 1):
			var d := absf(x + 0.5) / cw
			if d > 0.95:
				continue
			p.px(x, gy, Cs[0] if d < 0.3 else (Sm[2] if (x & 1) != 0 else Sm[3]))
			if glow > 0.05:
				p.px(x, gy, K[7] if glow > 0.6 and (x & 1) != 0 else K[5])
	if glow > 0.05:
		p.glow(0, gy + 2, cw * 1.5 + 6, K[5], 0.5 * glow)
	p.shade(-cw - 1, top - ch - 1, cw + 1, top + 1, func(x: float, y2: float, out) -> void:
		var dx := x / cw
		var dy := (top - y2) / ch
		var d := dx * dx + dy * dy
		if dy < -0.12 or d > 1.12 or y2 > 0.0:
			return
		if d > 1.0:
			out.c = Cs[0]
			return
		var i: int
		if dx < -0.35 and dy > 0.45:
			i = 5
		elif dx < 0.05 and dy > 0.3:
			i = 4
		elif dy < 0.18:
			i = 2
		elif dx > 0.55:
			i = 2
		else:
			i = 3
		for spot in SPOTS:
			var ex: float = (dx - float(spot[0])) * cw
			var ey: float = (dy - float(spot[1])) * ch
			if ex * ex + ey * ey * 1.6 < float(spot[2]) * float(spot[2]) * g * g:
				i = 9 if ex < 0.0 and ey > 0.0 else 8
		out.c = Sm[4] if i == 9 else (Sm[3] if i == 8 else Cs[i]))
	p.px(-cw * 0.45, top - ch * 0.8, Cs[5])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/spore-burst.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var K: Array
	var Cs: Array
	var Sm: Array
	var R
	var ps
	var gas
	var lights
	var t := 0.0
	var puffed := false
	var grown := false

	func _init(o: Dictionary) -> void:
		K = COLOR.fit(o.palette, 8)
		Cs = COLOR.fit(o.cap, 6)
		Sm = COLOR.fit(o.stem, 5)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [K[7], K[6], K[5], K[4]], haze = K[5] })
		gas = LIB.Gas.new()
		lights = SIM.Lights.new()

	func grow() -> float:
		return MATH.ease("outBack", MATH.clamp(t / GROW), 1.6) * (1.0 - MATH.ease("inCubic", MATH.clamp((t - SINK) / 0.45)))

	func charge() -> float:
		return MATH.smooth(GROW, PUFF, t)

	func shape() -> Array:
		if t < PUFF:
			var k := charge()
			var j := MATH.sin(t * 70.0) * 0.04 * k
			return [1.0 + 0.28 * k + j, 1.0 + 0.22 * k - j]
		var e := t - PUFF
		var sp := MATH.exp(-e * 7.0) * MATH.cos(e * 26.0)
		return [1.0 + 0.25 * sp, 1.0 - 0.35 * sp]

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		if not grown:
			grown = true
			for i in 10:
				ps.spawn(SIM.P.GRIT, R.range(-4, 4), -1, R.range(-50, 50), -R.range(40, 120), R.range(0.5, 0.8), R.pick([Sm[1], Sm[2]]), 1)
			for i in 4:
				ps.spawn(SIM.P.DUST, R.range(-4, 4), -1, R.sign_r() * R.range(10, 40), -R.range(4, 12), R.range(0.4, 0.7), Sm[1], R.range(2, 3))
		if t > GROW and t < PUFF - 0.05 and R.chance(0.25 * f):
			var a: float = R.range(PI * 1.05, PI * 1.95)
			var d: float = R.range(20, 38)
			var x := MATH.cos(a) * d
			var y := -18.0 + MATH.sin(a) * d * 0.7
			ps.spawn(SIM.P.STREAK, x, y, -x * 3.0, (-18.0 - y) * 3.0, R.range(0.2, 0.3), K[6])
		if not puffed and t >= PUFF:
			puffed = true
			lights.add(0, -22, 30, COLOR.WHITE, 0.6, 0.1)
			lights.add(0, -28, 70, K[5], 0.55, 0.9)
			for i in 30:
				var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
				var sp: float = R.range(15, 95)
				gas.add(t, R.range(-8, 8), -20.0 + R.range(-3, 3), MATH.cos(a) * sp * 1.3, MATH.sin(a) * sp - 10.0, R.range(3, 5), R.range(8, 14), t + R.range(1.6, 2.2), R.range(5, 10))
			for i in 6:
				var sd: int = R.sign_r()
				gas.add(t, sd * R.range(6, 12), -5.0, sd * R.range(30, 70), -R.range(2, 14), R.range(2, 3), R.range(4, 6), t + R.range(0.8, 1.1), R.range(4, 8))
			for i in 40:
				var a: float = -PI / 2.0 + R.range(-1.4, 1.4)
				var sp: float = R.range(40, 160)
				var mote: bool = R.chance(0.5)
				var k := 0.35 if mote else 0.7
				ps.spawn(SIM.P.MOTE if mote else SIM.P.FLAKE, R.range(-5, 5), -20, MATH.cos(a) * sp * k, MATH.sin(a) * sp * k, R.range(1, 2), R.pick([K[7], K[6], K[6], K[5]]), R.range(0.6, 1.6))
			for i in 6:
				ps.spawn(SIM.P.STAR, R.range(-20, 20), -R.range(12, 40), 0, -6, R.range(0.3, 0.6), K[7], R.range(1, 2.4), R.range(0.05, 0.4))
			for i in 8:
				ps.spawn(SIM.P.DUST, R.sign_r() * R.range(4, 10), -1, R.sign_r() * R.range(30, 90), -R.range(2, 10), R.range(0.5, 0.9), K[3], R.range(2, 3.5))
		if puffed and t < 2.6 and R.chance(0.12 * f):
			ps.spawn(SIM.P.FLAKE, R.range(-40, 40), -R.range(30, 70), R.range(-8, 8), R.range(4, 14), minf(R.range(0.9, 1.5), SELF.META.duration - 0.05 - t), K[7] if R.chance(0.5) else K[6], R.range(0.6, 1.5))
		if t > SINK and t < SINK + 0.4 and R.chance(0.15 * f):
			ps.spawn(SIM.P.DUST, R.range(-5, 5), -1, R.sign_r() * R.range(10, 30), -R.range(2, 8), R.range(0.3, 0.5), Sm[1], R.range(1.5, 2.5))
		gas.prune(t)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k := charge() * (1.0 - MATH.smooth(PUFF + 0.2, PUFF + 1.2, t))
		if k > 0.0:
			for x in range(-20, 21):
				p.dot(x, 0, K[5] if absi(x) < 10 else K[4], k * (1.0 - absi(x) / 21.0))
		p.glow(0, -2, 30, K[4], 0.25 * k)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var sh := shape()
		var sx: float = sh[0]
		var sy: float = sh[1]
		var gl := charge() * (0.75 + 0.25 * MATH.sin(t * (20.0 + 30.0 * charge()))) if t < PUFF else maxf(0.0, 1.0 - (t - PUFF) * 1.5)
		SELF.toadstool(p, K, Sm, Cs, grow(), sx, sy, gl, MATH.ease("inCubic", MATH.clamp((t - SINK) / 0.45)) * 20.0)
		gas.draw(p, t, K[2], K[4], K[6], K[7], 0.62, K[6])
		if gas.list.size() > 0:
			var cx := 0.0
			var cy := 0.0
			var n := 0.0
			for q in gas.list:
				var g2: Dictionary = gas.at(q, t)
				cx += float(g2.x) * float(g2.a)
				cy += float(g2.y) * float(g2.a)
				n += float(g2.a)
			if n > 0.2:
				p.glow(cx / n, cy / n, 46, K[5], minf(0.32, 0.03 * n))
		var e := t - PUFF
		if e > 0.0 and e < 0.1:
			SIM.sparkle(p, 0, -20, 10.0 * (1.0 - e / 0.1), K[7], K[6], 0.6)
		ps.draw(p, "front")
		lights.draw(p)
