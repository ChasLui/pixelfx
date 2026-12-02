const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Plasma explosion",
	desc = "A blue-violet energy blast with no smoke: a white flash, a ball of plasma swelling into a thinning shell, shock rings in and out of depth, lightning arcs crackling off it.",
	tags = ["explosion", "plasma", "energy", "electric", "magic", "sci-fi", "one-shot"],
	size = Vector2i(224, 200),
	origin = Vector2i(112, 100),
	duration = 1.7,
	loop = false,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#0a0828", "#1a1c6e", "#2c3cc0", "#4a7cf0", "#7cc0ff", "#c8ecff", "#ffffff"],
		accent = ["#1c0a30", "#4a1a8c", "#8a3ce0", "#c48cff", "#f0d8ff"],
		seed = 7,
	},
}

const BALL := 0.55

static func shell(t: float) -> float:
	return 5.0 + 30.0 * M.ease("outCubic", M.clamp(t / BALL))

static func tilted(p, t: float, PAL: Array, V: Array, back: bool) -> void:
	var u: float = (t - 0.03) / 0.5
	if u <= 0.0 or u >= 1.0:
		return
	SIM.band(p, 0, 4, 12.0 + 86.0 * M.ease("outCubic", u), 0.28, maxf(1.0, 4.0 * (1.0 - u)), 1.15 - u, [V[1], V[2], PAL[4], PAL[5]], func(g: float) -> bool: return (M.sin(g) < 0.0) == back, u < 0.15)

static func arc(p, path: Array, PAL: Array, V: Array, k: float) -> void:
	if k <= 0.05:
		return
	for i in range(1, path.size()):
		var a: Array = path[i - 1]
		var b: Array = path[i]
		p.glow_line(a[0], a[1], b[0], b[1], 5, V[2], 0.18 * k)
		p.line(a[0] + 1.0, a[1], b[0] + 1.0, b[1], PAL[4], k * 0.8)
		p.line(a[0], a[1], b[0], b[1], C.WHITE if i < path.size() * 0.6 else PAL[5], minf(1.0, k * 1.4))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/plasma-explosion.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const SH = preload("res://addons/pixelfx/core/shapes.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const BALL := 0.55

	var PAL: Array
	var V: Array
	var R
	var ps
	var lights
	var t := 0.0
	var seed_v: int

	func _init(o: Dictionary) -> void:
		PAL = CL.fit(o.palette, 7)
		V = CL.fit(o.accent, 5)
		R = RNG.Rng.new(o.seed)
		seed_v = int(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[6], PAL[5], PAL[4], V[3]] })
		lights = SIM.Lights.new()
		lights.add(0, 0, 96, PAL[4], 1.0, 0.6)
		lights.add(0, 0, 40, CL.WHITE, 0.9, 0.1)
		lights.add(0, 0, 70, V[2], 0.5, 1.1)
		for i in 46:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(140.0, 360.0)
			ps.spawn(SIM.P.MOTE, M.cos(a) * 4.0, M.sin(a) * 4.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.42), R.pick([PAL[6], PAL[5], PAL[4], V[3]]), R.range(0.7, 1.1))
		for i in 26:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(40.0, 140.0)
			ps.spawn(SIM.P.FLAKE, M.cos(a) * 10.0, M.sin(a) * 10.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.8, 1.5), R.pick([PAL[5], V[3], V[4]]), R.range(0.6, 1.6))

	func update(dt: float) -> void:
		t += dt
		if t > 0.12 and t < 0.9 and R.chance(30.0 * dt):
			var a: float = R.range(0.0, M.TAU)
			var r: float = SELF.shell(t)
			ps.spawn(SIM.P.STAR, M.cos(a) * r, M.sin(a) * r, M.cos(a) * R.range(10.0, 40.0), M.sin(a) * R.range(10.0, 40.0), R.range(0.3, 0.6), PAL[5] if R.chance(0.5) else V[4], R.range(0.5, 1.8))
		ps.update(dt)
		LIB.cull(ps, -SELF.META.origin[0] + 3, -SELF.META.origin[1] + 3, SELF.META.size[0] - SELF.META.origin[0] - 3, SELF.META.size[1] - SELF.META.origin[1] - 3)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		SELF.tilted(p, t, PAL, V, true)

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < BALL:
			var u: float = t / BALL
			var r: float = SELF.shell(t)
			var hollow: float = M.smooth(0.35, 1.0, u)
			var boil: int = int(floor(t * 20.0))
			p.shade(-r - 3.0, -r - 3.0, r + 3.0, r + 3.0, func(x: float, y: float, out) -> void:
				var d: float = sqrt(x * x + y * y)
				var a: float = M.atan2(y, x)
				var edge: float = r * (1.0 + 0.1 * M.noise(a * 3.0 + boil * 0.7, 3))
				if d > edge:
					return
				var v: float = d / edge
				if v < hollow * 0.92:
					return
				var n: float = M.noise(a * 4.0 + d * 0.25 + boil * 0.5, 5)
				var w: float = v + n * 0.14
				var fil: bool = absf(M.sin(a * 5.0 + d * 0.32 - t * 14.0 + n * 2.5)) < 0.1
				out.k = 0.25 * (1.0 - u)
				if v > 0.9:
					out.c = V[2]
					return
				if fil and v > 0.3:
					out.c = CL.WHITE if u < 0.5 else PAL[5]
					return
				if w < 0.32 - u * 0.25:
					out.c = CL.WHITE
				elif w < 0.52:
					out.c = PAL[5]
				elif w < 0.72:
					out.c = PAL[4]
				elif w < 0.86:
					out.c = PAL[3] if u < 0.5 else V[3]
				else:
					out.c = V[2])
			p.glow(0, 0, r * 1.6 + 6.0, PAL[4], 0.6 * (1.0 - u))
		if t < 0.07:
			p.circle(0, 0, 9.0 - t * 60.0, CL.WHITE)
		if t < 0.25:
			SIM.flare(p, 0, 0, 52.0 * M.pow(1.0 - t / 0.25, 1.3), 1.0 - t / 0.25, PAL)
		var u1: float = t / 0.42
		if u1 < 1.0:
			p.ring(0, 0, 8.0 + 84.0 * M.ease("outCubic", u1), maxf(1.0, 3.0 * (1.0 - u1)), CL.WHITE if u1 < 0.25 else PAL[5], 1.15 - u1)
			p.glow_ring(0, 0, 8.0 + 84.0 * M.ease("outCubic", u1), 5, PAL[4], 0.35 * (1.0 - u1))
		var u2: float = (t - 0.06) / 0.6
		if u2 > 0.0 and u2 < 1.0:
			p.ring(0, 0, 6.0 + 60.0 * M.ease("outCubic", u2), maxf(1.0, 2.0 * (1.0 - u2)), V[3], 1.1 - u2)
		var left: float = 1.0 - M.smooth(0.15, 0.85, t)
		var strike: int = int(floor(t * 18.0))
		if left > 0.0:
			var r = RNG.rng(seed_v, strike, 17)
			var n: int = 2 + int(M.jround(4.0 * left))
			for i in n:
				var a: float = r.range(0.0, M.TAU)
				var L: float = r.range(26.0, 58.0) * (0.45 + 0.55 * left)
				var path: Array = SH.bolt(r, 0, 0, M.cos(a) * L, M.sin(a) * L, { jag = 0.28, depth = 4 })
				SELF.arc(p, path, PAL, V, 0.8 * left)
				if r.chance(0.5):
					for f in SH.forks(r, path, { count = 1, len = 14.0, jag = 0.35 }):
						SELF.arc(p, f, PAL, V, 0.5 * left)
			var rs: float = SELF.shell(t)
			for i in 3:
				var a: float = r.range(0.0, M.TAU)
				var b: float = a + r.range(0.3, 0.6)
				SELF.arc(p, SH.bolt(r, M.cos(a) * rs, M.sin(a) * rs, M.cos(b) * rs, M.sin(b) * rs, { jag = 0.4, depth = 3 }), PAL, V, 0.6 * left)
		SELF.tilted(p, t, PAL, V, false)
		ps.draw(p)
		lights.draw(p)
