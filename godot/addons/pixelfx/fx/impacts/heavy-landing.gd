const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Heavy landing",
	desc = "A character lands hard: the floor dents and cracks under their feet, two rings of dust roll out along the floor one after the other, and pebbles hop away.",
	tags = ["impact", "landing", "ground", "stomp", "dust", "rocks", "actor", "one-shot"],
	size = Vector2i(176, 80),
	origin = Vector2i(88, 60),
	duration = 1.6,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#1c1a24", "#2f2a3a", "#4a4258", "#6b6280", "#9088a4", "#bdb6cc", "#e6e1ee"],
		stone = "#4a3f69",
		seed = 14,
	},
}

const READY := { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }
const FALL := { turn = 0.8, y = -46, crouch = -1, lean = -1, fx = -9, fy = -42, bx = 10, by = -42, ffx = 6, ffy = -8, fbx = -3, fby = -3, toeB = true, ghost = 1 }
const HERO_ := { y = 0, crouch = 8, lean = 5, fx = 13, fy = -8, bx = -6, by = -23, ffx = 11, fbx = -10 }

const ACT := {
	poses = [
		[-0.26, FALL],
		[-0.01, { turn = 0.8, y = -6, crouch = -1, lean = -1, fx = -9, fy = -42, bx = 10, by = -42, ffx = 6, ffy = -8, fbx = -3, fby = -3, toeB = true, ghost = 1 }, "in"],
		[0.0, HERO_, "snap"],
		[0.55, { y = 0, crouch = 7, lean = 5, fx = 13, fy = -8, bx = -6, by = -23, ffx = 11, fbx = -10 }],
		[0.95, { y = 0, crouch = 5, lean = 3, fx = 13, fy = -15, bx = -5, by = -20, ffx = 11, fbx = -10 }],
		[1.3, READY],
		[1.6, READY],
	],
	hits = [{ t = 0.005, stop = 0.13, shake = 0.32, amp = 3 }],
}

static func dent(p, st: Dictionary, k: float) -> void:
	for x in range(-10, 10):
		var q: float = absf(x + 0.5) / 10
		var dep: int = int(M.jround(1.8 * (1 - q * q)))
		if q < 0.82:
			for y in dep:
				p.dot(x, y, LIB.SOOT, k)
			p.dot(x, dep, st.lip, k)
		else:
			p.dot(x, -1, st.light if q > 0.92 else st.lip, k)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/heavy-landing.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var st: Dictionary
	var R
	var D: float
	var back_ps
	var front_ps
	var bits
	var cracks: Array
	var DUST: int
	var LIT: int
	var PH: float
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		st = LIB.stone(o.stone)
		R = RNG.Rng.new(o.seed)
		D = SELF.META.duration
		var floor := func(_x) -> float: return 0.0
		back_ps = SIM.Particles.new({ rng = R, ground = floor })
		front_ps = SIM.Particles.new({ rng = R, ground = floor })
		bits = SIM.Bits.new({ ground = floor })
		cracks = LIB.makeCracks(R, 6, { len = [8.0, 20.0], dive = 0.7, maxY = 12.0, forks = 0.4, x0 = [2.0, 6.0] })
		DUST = C.mix(st.dust, C_[5], 0.4)
		LIT = C.mix(DUST, C.WHITE, 0.3)
		PH = R.range(0, M.TAU)
		_ring(20, 140, 190, [2.2, 3.4], 0.01)
		_ring(18, 70, 110, [3.4, 5.4], 0.12)
		for i in 12:
			var s: int = R.sign_r()
			var up: bool = i < 6
			var ps = front_ps if i % 2 else back_ps
			ps.spawn(SIM.P.DUST, s * R.range(2, 10), -R.range(1, 4), s * R.range(10, 35) * (0.6 if up else 1.0), -(R.range(25, 60) if up else R.range(4, 12)), R.range(0.55, 0.9), LIT if R.chance(0.5) else DUST, R.range(3, 5), R.range(0.02, 0.1))
		for i in 12:
			var s: int = R.sign_r()
			var v: float = R.range(50, 130)
			bits.add({
				kind = SIM.B.CHUNK,
				x = s * R.range(3, 8),
				y = -1,
				vx = s * v,
				vy = -R.range(140, 230),
				g = 1,
				drag = 0.5,
				bounce = 0.55,
				life = R.range(1, 1.45),
				a = R.range(0, M.TAU),
				va = s * R.range(8, 16),
				s = 2 if R.chance(0.3) else 1,
				pts = LIB.rockShape(R),
			})
		for i in 24:
			var s: int = R.sign_r()
			var a: float = -PI / 2 + s * R.range(0.3, 1.2)
			var v: float = R.range(60, 170)
			front_ps.spawn(SIM.P.GRIT, s * R.range(2, 7), -1, M.cos(a) * v, M.sin(a) * v, R.range(0.6, 1.1), R.pick([st.light, st.body, st.lip]), 2 if R.chance(0.3) else 1)

	func _ring(n: int, v0: float, v1: float, size: Array, delay: float) -> void:
		for i in n:
			var g: float = (float(i) / n) * M.TAU + R.range(-0.1, 0.1)
			var v: float = R.range(v0, v1)
			var far: bool = M.sin(g) < 0
			var ps = back_ps if far else front_ps
			ps.spawn(SIM.P.DUST, M.cos(g) * 4, M.sin(g) * 0.7 - 1, M.cos(g) * v, M.sin(g) * v * 0.16 - R.range(2, 10), R.range(0.45, 0.8), LIT if R.chance(0.45) else DUST, R.range(size[0], size[1]), delay + R.range(0, 0.03))

	func update(dt: float) -> void:
		t += dt
		for b in bits.list:
			b.pvy = b.vy
		bits.update(dt)
		for b in bits.list:
			if b.pvy > 80 and b.vy <= 0:
				front_ps.spawn(SIM.P.DUST, b.x, -0.5, R.sign_r() * R.range(6, 20), -R.range(2, 10), R.range(0.25, 0.45), DUST, R.range(1, 1.8))
				b.pvy = 0
		back_ps.update(dt)
		front_ps.update(dt)

	func rings(p, far: bool) -> void:
		for cfg in [[0.01, 0.45, 58.0, 4.5, 0.75, 1], [0.12, 0.85, 42.0, 6.0, 0.8, 0]]:
			var t0: float = cfg[0]
			var dur: float = cfg[1]
			var g: float = (t - t0) / dur
			if g <= 0 or g >= 1:
				continue
			var r: float = 6 + cfg[2] * M.ease("outCubic", g)
			LIB.dustRing(p, 0, 0, r, cfg[3] * (1 + g), cfg[4] * M.pow(1 - g, 1.2) * minf(1.0, g / 0.06), DUST, { sy = 0.2, ph = PH + t0 * 10, brk = g * 0.8, half = -1.0 if far else 1.0 })
			if cfg[5] and g < 0.75:
				var keep := func(a: float) -> bool: return (M.sin(a) < 0) == far
				SIM.band(p, 0, 0.5, r + 2, 0.2, maxf(1.0, 2.5 * (1 - g)), 1.1 - g / 0.75, [st.body, st.light, LIT, C.WHITE], keep)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		var fade: float = 1 - M.smooth(D - 0.5, D - 0.1, t)
		SELF.dent(p, st, fade)
		var grow := func(c) -> float: return c.len * M.ease("outCubic", M.clamp((t - c.t0) / 0.08))
		var hm := func(_d: float) -> float: return 0.0
		LIB.drawCracks(p, cracks, grow, hm, [C.WHITE, C.WHITE, C.WHITE, C.WHITE], LIB.SOOT, st.light, fade)
		rings(p, true)
		back_ps.draw(p)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		rings(p, false)
		front_ps.draw(p)
		for b in bits.list:
			LIB.rock(p, b, st)
		if t < 0.035:
			var ce := func(d: float, _ang: float) -> int: return C.WHITE if d < 0.55 else C_[6]
			p.ellipse(0, 0, 15, 2.5, ce)
		elif t < 0.07:
			for x in range(-22, 23):
				p.dot(x, 0, C.WHITE if absf(x) < 10 else C_[5], 1 - absf(x) / 24.0)
		if t < 0.12:
			p.glow_line(-20, 0, 20, 0, 8, C_[6], 0.45 * (1 - t / 0.12))
