const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Implosion",
	desc = "Everything is sucked in: streaks and grit rush inward, rings contract and a dark sphere collapses onto a crushed white point; a beat of stillness, then a sharp pop.",
	tags = ["implosion", "energy", "magic", "collapse", "pop", "one-shot"],
	size = Vector2i(208, 184),
	origin = Vector2i(104, 92),
	duration = 1.65,
	loop = false,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#0a0614", "#1c1236", "#3a2470", "#6a44c0", "#a080f0", "#d8c8ff", "#ffffff"],
		seed = 2,
	},
}

const SUCK := 0.8
const STILL := 1.02
static var VOID: int = C.hex("#05040a")

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/implosion.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const SUCK := 0.8
	const STILL := 1.02

	var C: Array
	var R
	var ps
	var lights
	var grit := []
	var rays := []
	var t := 0.0
	var popped := false

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [C[6], C[5], C[4], C[3]] })
		lights = SIM.Lights.new()
		var gcols := [C[2], C[3], C[4], CL.hex("#4a4458"), CL.hex("#6e6880")]
		for i in 70:
			var t0: float = R.range(0.0, 0.4)
			grit.append({
				a = R.range(0.0, M.TAU), d = R.range(40.0, 86.0), t0 = t0,
				T = R.range(0.3, SUCK - 0.04 - t0), spin = R.sign_r() * R.range(0.6, 1.6),
				c = R.pick(gcols),
			})
		for i in 4:
			rays.append((i * M.TAU) / 4.0 + PI / 4.0)

	func update(dt: float) -> void:
		t += dt
		if t < SUCK - 0.26:
			var k: float = t / SUCK
			var n := 0
			while n < 1 + int(floor(k * 4.0)):
				if R.chance(0.9):
					var a: float = R.range(0.0, M.TAU)
					var D: float = R.range(34.0, 82.0) * (1.0 - 0.3 * k)
					var T: float = R.range(0.14, 0.24)
					var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
					ps.spawn(SIM.P.STREAK, M.cos(a) * D, M.sin(a) * D, -M.cos(a) * v, -M.sin(a) * v, T, C[5] if R.chance(0.5) else C[4])
				n += 1
			if R.chance(14.0 * dt):
				var a2: float = R.range(0.0, M.TAU)
				var D2: float = R.range(50.0, 80.0)
				ps.spawn(SIM.P.VAPOUR, M.cos(a2) * D2, M.sin(a2) * D2, -M.cos(a2) * 90.0, -M.sin(a2) * 90.0, R.range(0.4, 0.6), C[3], R.range(3.0, 5.0))
		if not popped and t >= STILL:
			popped = true
			lights.add(0, 0, 90, C[4], 1.0, 0.4)
			lights.add(0, 0, 30, CL.WHITE, 0.9, 0.08)
			for i in 34:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(120.0, 330.0)
				ps.spawn(SIM.P.MOTE if R.chance(0.6) else SIM.P.STAR, 0, 0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.45), R.pick([C[6], C[5], C[4]]), R.range(0.8, 1.8))
		ps.update(dt)
		LIB.cull(ps, -SELF.META.origin[0] + 3, -SELF.META.origin[1] + 3, SELF.META.size[0] - SELF.META.origin[0] - 3, SELF.META.size[1] - SELF.META.origin[1] - 3)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var k: float = M.clamp(t / SUCK)
		if t < STILL:
			var vr: float = 64.0 * (1.0 - M.ease("inCubic", k)) + 3.0
			if k < 1.0:
				p.disc(0, 0, vr, SELF.VOID, 0.35 + 0.35 * k)
				p.ring(0, 0, vr + 1.0, 1, C[3] if k < 0.5 else C[4], 0.5 + 0.5 * k)
				p.glow_ring(0, 0, vr, 5, C[4], 0.18 + 0.3 * k)
			for i in 4:
				var u: float = (t - i * 0.17) / 0.34
				if u <= 0.0 or u >= 1.0:
					continue
				var r: float = (70.0 - i * 8.0) * (1.0 - M.ease("inQuad", u)) + 2.0
				p.ring(0, 0, r, 2.0 if u > 0.7 else 1.0, C[5] if u > 0.6 else C[3], 0.4 + 0.6 * u)
			for q in grit:
				var u2: float = (t - q.t0) / q.T
				if u2 <= 0.0 or u2 >= 1.0:
					continue
				var d: float = q.d * (1.0 - M.ease("inCubic", u2))
				var a: float = q.a + q.spin * M.ease("inQuad", u2) * 2.0
				var x: float = M.cos(a) * d
				var y: float = M.sin(a) * d
				var x2: float = M.cos(a - q.spin * 0.1) * (d + 4.0 * u2 * u2 + 0.5)
				var y2: float = M.sin(a - q.spin * 0.1) * (d + 4.0 * u2 * u2 + 0.5)
				p.line(x2, y2, x, y, func(v: float, _w: float) -> int: return CL.mix(q.c, SELF.VOID, 0.4) if v < 0.5 else q.c)
			var still: bool = t > SUCK
			var jit: float = (0.5 if int(floor(t * 40.0)) % 2 != 0 else -0.5) if still else 0.0
			var cr: float = 1.6 if still else 1.0 + 3.5 * (1.0 - k) * k * 4.0
			p.disc(jit, 0, cr + 3.5, SELF.VOID, 0.85)
			p.circle(jit, 0, cr + 1.2, C[4])
			p.circle(jit, 0, cr, CL.WHITE)
			p.glow(0, 0, 10.0 + 26.0 * k, C[4], 0.3 + 0.5 * k)
			if still:
				p.glow(0, 0, 8, CL.WHITE, 0.4 + 0.2 * M.sin(t * 60.0))
		else:
			var q: float = (t - STILL) / 0.5
			var e: float = M.ease("outCubic", M.clamp(q))
			if q < 0.08:
				p.circle(0, 0, 6.0 * (1.0 - q / 0.08) + 1.0, CL.WHITE)
			if q < 0.35:
				var L: float = (1.0 - q / 0.35) * 34.0 + 3.0
				for a in rays:
					var d := 0.0
					while d <= L:
						p.dot(M.cos(a) * d, M.sin(a) * d, CL.WHITE if d < L * 0.4 else C[5], 1.0 if d < L * 0.7 else 1.0 - (d / L - 0.7) / 0.3)
						d += 0.5
				for a in rays:
					var d := 0.0
					while d <= L * 0.45:
						p.dot(M.cos(a + PI / 4.0) * d, M.sin(a + PI / 4.0) * d, C[5], 1.0 - d / (L * 0.45))
						d += 0.5
			if q < 1.0:
				p.ring(0, 0, 4.0 + 74.0 * e, maxf(1.0, 2.5 * (1.0 - q)), CL.WHITE if q < 0.2 else C[5], 1.15 - q)
				p.ring(0, 0, 2.0 + 40.0 * M.ease("outCubic", M.clamp(q * 1.4)), 1, C[4], 1.0 - q)
			if q < 0.6:
				SIM.sparkle(p, 0, 0, 5.0 * (1.0 - q / 0.6), CL.WHITE, C[5], 0.6)
		ps.draw(p)
		lights.draw(p)
