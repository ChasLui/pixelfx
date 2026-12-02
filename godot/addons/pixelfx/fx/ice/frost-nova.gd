const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Frost nova",
	desc = "Frost spirals into a spinning snowflake, then a wave blooms three rings of ice crystals round the caster; snow drifts, frost creeps, and the ice melts back into the floor.",
	tags = ["ice", "nova", "aoe", "frost", "magic", "one-shot"],
	size = Vector2i(288, 192),
	origin = Vector2i(144, 150),
	duration = 3.4,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		reach = 104,
		seed = 4,
	},
}

const CHARGE := 0.42
const SPREAD := 0.62
const HOLD := 1.95
const MELT := 0.7
const CORE_Y := -24.0

const RINGS := [
	{ q = [0.15, 0.24], h = [24.0, 32.0], w = [10.0, 13.0], n = 2, kids = 2 },
	{ q = [0.36, 0.52], h = [13.0, 19.0], w = [7.0, 9.0], n = 3, kids = 1 },
	{ q = [0.62, 0.9], h = [5.0, 10.0], w = [4.0, 6.0], n = 4, kids = 0 },
]

const ACT := {
	target = { x = 76 },
	poses = [
		[-0.34, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[-0.04, { turn = 1.15, crouch = 2, fx = -7, fy = -36, bx = 8, by = -36, ffx = -5, fbx = 6 }],
		[0.36, { turn = 1.15, crouch = 0, fx = -7, fy = -44, bx = 8, by = -44, ffx = -5, fbx = 6 }],
		[0.42, { turn = 1.15, crouch = 8, lean = 3, fx = -9, fy = -8, bx = 11, by = -8, ffx = -8, fbx = 9 }, "snap"],
		[0.9, { turn = 1.15, crouch = 7, lean = 3, fx = -9, fy = -8, bx = 11, by = -8, ffx = -8, fbx = 9 }],
		[1.9, { turn = 1.15, crouch = 6, lean = 3, fx = -9, fy = -8, bx = 11, by = -8, ffx = -8, fbx = 9 }],
		[2.6, { turn = 1, crouch = 2, fx = -8, fy = -17, bx = 9, by = -17, ffx = -4, fbx = 5 }],
		[3.4, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = 0.42, stop = 0.1, shake = 0.26, amp = 2, target = false },
		{ t = 0.66, push = 0.9, straw = 6, y = -10, skin = "ice", shiver = 1.7 },
		{ t = 2.9, push = 0.2, straw = 0, flash = 0, skin = null },
	],
	dust = [{ t = 0.42, x = 10, n = 5, dir = 1, c = "#d8f2ff" }, { t = 0.42, x = -10, n = 5, dir = -1, c = "#d8f2ff" }],
}

static func frost(p, PAL: Array, x0: float, x1: float, reach: float, a: float, edge: float) -> void:
	for x in range(int(floor(x0)), int(ceil(x1)) + 1):
		var d: float = abs(x + 0.5)
		var q: float = d / reach
		var k: float = M.clamp((a * 1.15 - q) / 0.15)
		if k <= 0:
			continue
		var h: float = RNG.rand(x, 17)
		var fresh := edge > 0 and d > edge - 3
		var tuft := int(M.jround((1.0 + RNG.rand(x, 5) * 3.0) * (1.0 - q * 0.6))) if h < 0.45 else 0
		var D: float = (4.0 + RNG.rand(x, 11) * 4.0) * (1.0 - q * 0.5)
		p.dot(x, 0, C.WHITE if (fresh or h < 0.25) else PAL[6], k)
		for j in range(1, tuft + 1):
			p.dot(x, -j, C.WHITE if j == tuft else PAL[5], k)
		if tuft > 1 and RNG.rand(x, 9) < 0.5:
			p.dot(x + (-1 if RNG.rand(x, 3) < 0.5 else 1), -tuft + 1, PAL[6], k)
		for j in range(1, int(D) + 1):
			var v: float = j / D
			p.dot(x, j, C.WHITE if RNG.rand(x * 31 + j, 7) < 0.06 else (PAL[6] if v < 0.25 else (PAL[5] if v < 0.55 else PAL[4])), k * (1.1 - v) * (1.3 if fresh else 1.0))

static func snowflake(p, PAL: Array, x: float, y: float, L: float, spin: float, k: float) -> void:
	if L < 0.8:
		return
	for i in 6:
		var a: float = spin + (i * M.TAU) / 6.0
		var ca := M.cos(a)
		var sa := M.sin(a)
		var d := 0.0
		while d <= L:
			p.dot(x + ca * d, y + sa * d, C.WHITE if d < L * 0.4 else PAL[6], k + 0.2)
			d += 0.5
		if L > 3:
			for s in [-1, 1]:
				var bx: float = x + ca * L * 0.6
				var by: float = y + sa * L * 0.6
				var ba: float = a + s * 0.9
				var d2 := 0.0
				while d2 <= L * 0.35:
					p.dot(bx + M.cos(ba) * d2, by + M.sin(ba) * d2, PAL[5], k)
					d2 += 0.5
	p.px(x, y, C.WHITE)
	p.glow(x, y, 10 + L * 3, PAL[5], 0.35 + 0.5 * k)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ice/frost-nova.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const CHARGE := 0.42
	const SPREAD := 0.62
	const HOLD := 1.95
	const MELT := 0.7
	const CORE_Y := -24.0

	var PAL: Array
	var DIM: Array
	var REACH: float
	var R
	var ps
	var bits
	var lights
	var sites := []
	var t := 0.0
	var released := false

	func _init(o: Dictionary) -> void:
		PAL = CL.fit(o.palette, 8)
		DIM = [PAL[0], PAL[0], PAL[1], PAL[2], PAL[3], PAL[4], PAL[5], PAL[6]]
		REACH = o.reach
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [PAL[7], PAL[6], PAL[5], PAL[4]], haze = PAL[5] })
		bits = SIM.Bits.new({ ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		for side in [-1, 1]:
			for ri in SELF.RINGS.size():
				var ring: Dictionary = SELF.RINGS[ri]
				for i in ring.n:
					var q: float = ring.q[0] + ((ring.q[1] - ring.q[0]) * (i + R.range(0.2, 0.8))) / ring.n
					var h: float = R.range(ring.h[0], ring.h[1])
					var w: float = R.range(ring.w[0], ring.w[1])
					var parts := [{ dx = 0.0, h = h, w = w, lean = side * h * R.range(0.1, 0.28) }]
					for k in ring.kids:
						var s: int = (-side if k % 2 else side)
						var kh: float = h * R.range(0.4, 0.62)
						parts.insert(0, { dx = s * R.range(0.3, 0.5) * w, h = kh, w = w * 0.62, lean = s * kh * R.range(0.35, 0.6) })
					sites.append({ x = side * q * REACH, d = q * REACH, h = h, back = (i + ri + (1 if side > 0 else 0)) % 2 == 1, t0 = reached_at(q * REACH) + R.range(0, 0.03), up = false, parts = parts, phase = R.next() })

	func front(tt: float) -> float:
		if tt < CHARGE:
			return 0.0
		return REACH * (1.0 - M.pow(1.0 - M.clamp((tt - CHARGE) / SPREAD), 3.0))

	func reached_at(d: float) -> float:
		return CHARGE + SPREAD * (1.0 - M.pow(1.0 - minf(1.0, d / REACH), 1.0 / 3.0))

	func sink(tt: float) -> float:
		return M.smooth(HOLD, HOLD + MELT, tt)

	func draw_crystals(p, back: bool) -> void:
		var m := sink(t)
		for s in sites:
			if not s.up or s.back != back or m >= 1:
				continue
			var g: float = M.ease("outBack", M.clamp((t - s.t0) / 0.1), 2.6)
			var white: bool = t < s.t0 + 0.03
			var sw := fmod((t - s.t0) * 0.7 + s.phase * 3, 1.6) / 0.5
			for q in s.parts:
				SIM.crystal(p, s.x + q.dx, -1.0 if back else 0.0, q.h * g * (1.0 - m), q.w * (1.0 - m * 0.3), q.lean * g * (1.0 - m), DIM if back else PAL, { white = white, glint = sw if sw <= 1 else -1.0 })

	func ring(p, back: bool) -> void:
		if t < CHARGE:
			return
		var u: float = M.clamp((t - CHARGE) / (SPREAD + 0.15))
		if u >= 1:
			return
		SIM.band(p, 0, 0, front(t) + 2, 0.16, maxf(2.0, 10.0 * M.pow(1.0 - u, 0.7)), 1.0 if u < 0.75 else (1.0 - u) / 0.25, PAL, func(g: float) -> bool: return (M.sin(g) < 0) == back, t - CHARGE < 0.1)
		if not back:
			for s in [-1, 1]:
				p.glow(s * (front(t) + 2), -2, 22, PAL[5], 0.55 * (1.0 - u))

	func update(dt: float) -> void:
		t += dt
		if t < CHARGE - 0.06:
			if R.chance(0.9):
				var a: float = R.range(0, M.TAU)
				var D: float = R.range(26, 58)
				var T: float = R.range(0.2, 0.3)
				var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
				var x: float = M.cos(a) * D
				var y: float = minf(CORE_Y + M.sin(a) * D * 0.8, -2.0)
				var l: float = sqrt(x * x + (y - CORE_Y) * (y - CORE_Y))
				if l == 0:
					l = 1
				ps.spawn(SIM.P.STREAK, x, y, (-x / l) * v, ((CORE_Y - y) / l) * v, T, PAL[6] if R.chance(0.5) else PAL[5])
			if R.chance(0.14):
				var s: int = R.sign_r()
				ps.spawn(SIM.P.VAPOUR, s * R.range(28, 60), -R.range(0, 2), -s * R.range(35, 70), -R.range(0, 3), R.range(0.35, 0.5), PAL[6], R.range(2, 3))
		if t >= CHARGE and not released:
			released = true
			lights.add(0, CORE_Y, 84, PAL[4], 0.8, 0.55)
			lights.add(0, CORE_Y, 45, CL.WHITE, 0.7, 0.12)
			for i in 22:
				var a: float = R.range(-PI, 0.25)
				var sp: float = R.range(110, 280)
				bits.add({ kind = SIM.B.SHARD, x = R.range(-3, 3), y = CORE_Y, vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 0.7, drag = 0.6, bounce = 0.3, life = R.range(0.9, 1.5), a = R.range(0, M.TAU), va = R.range(-20, 20), s = R.range(1.5, 3.5), c = R.pick([PAL[7], PAL[6], PAL[5]]) })
			for i in 14:
				var a: float = R.range(-PI, 0)
				var sp: float = R.range(40, 160)
				ps.spawn(SIM.P.FLAKE, 0, CORE_Y, M.cos(a) * sp, M.sin(a) * sp, R.range(1.2, 1.8), CL.WHITE if R.chance(0.6) else PAL[6], R.range(0.5, 1.6))
		var fr := front(t)
		if t > CHARGE and t < CHARGE + SPREAD:
			for s in [-1, 1]:
				ps.spawn(SIM.P.VAPOUR, s * fr + R.range(-2, 2), -R.range(0, 5), s * R.range(15, 75), -R.range(2, 15), R.range(0.6, 1), PAL[6] if R.chance(0.7) else PAL[5], R.range(3, 5.5) * (1.0 - 0.4 * (fr / REACH)))
				if R.chance(0.45):
					ps.spawn(SIM.P.FLAKE, s * fr, -2, s * R.range(10, 45), -R.range(30, 85), R.range(1.1, 1.9), CL.WHITE if R.chance(0.5) else PAL[6], R.range(0.5, 1.2))
		for s in sites:
			if not s.up and t >= s.t0:
				s.up = true
				for i in 2 + int(round(s.h / 8)):
					var a: float = -PI / 2 + R.range(-1.3, 1.3)
					var sp: float = R.range(60, 200) * (0.5 + s.h / 40.0)
					bits.add({ kind = SIM.B.SHARD, x = s.x + R.range(-3, 3), y = 0, vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 0.8, drag = 0.6, bounce = 0.3, life = R.range(0.9, 1.6), a = R.range(0, M.TAU), va = R.range(-18, 18), s = R.range(1.5, 3), c = R.pick([PAL[7], PAL[6], PAL[5]]) })
				ps.spawn(SIM.P.VAPOUR, s.x, -1, R.range(-30, 30), -R.range(2, 8), R.range(0.5, 0.9), PAL[6], R.range(2.5, 4))
				if s.h > 10:
					ps.spawn(SIM.P.STAR, s.x + R.range(-3, 3), -R.range(4, s.h * 0.8), 0, -3, R.range(0.3, 0.6), PAL[6], R.range(1, 2.4))
		if t > CHARGE + 0.2 and t < HOLD + 0.2:
			if R.chance(0.5):
				var s: Dictionary = R.pick(sites)
				if s.up:
					ps.spawn(SIM.P.STAR, s.x + R.range(-3, 3), -R.range(2, s.h * 0.9), 0, -3, R.range(0.3, 0.6), PAL[6] if R.chance(0.6) else CL.WHITE, R.range(0.6, 2.2))
			if t < HOLD - 0.3 and R.chance(0.16):
				ps.spawn(SIM.P.FLAKE, R.range(-1, 1) * fr, -R.range(40, 90), R.range(-5, 5), R.range(3, 10), R.range(1.1, 1.5), CL.WHITE if R.chance(0.5) else PAL[6], R.range(0.5, 1.4))
		if t > HOLD and t < HOLD + MELT:
			if R.chance(0.5):
				var s: Dictionary = R.pick(sites)
				bits.add({ kind = SIM.B.DRIP, x = s.x + R.range(-3, 3), y = -R.range(3, s.h * 0.6 * (1.0 - sink(t))), vy = 10, g = 0.6, life = 1, c = PAL[5] })
			if R.chance(0.25):
				ps.spawn(SIM.P.VAPOUR, R.range(-1, 1) * REACH * 0.8, -R.range(0, 3), R.range(-10, 10), -R.range(6, 16), R.range(0.6, 1), PAL[5], R.range(3, 5))
		ps.update(dt)
		bits.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var out := 1.0 - M.smooth(HOLD + 0.2, HOLD + MELT + 0.6, t)
		var fr := front(t)
		if out > 0 and t > CHARGE:
			SELF.frost(p, PAL, -maxf(12.0, fr + 1), maxf(12.0, fr + 1), REACH, out, fr)
			ring(p, true)
		draw_crystals(p, true)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		ring(p, false)
		draw_crystals(p, false)
		if t < CHARGE:
			var k := t / CHARGE
			var beat := 1.0 + 0.25 * M.exp(-M.pow(t - CHARGE * 0.55, 2.0) / 0.002) + 0.3 * M.exp(-M.pow(t - CHARGE * 0.85, 2.0) / 0.002)
			SELF.snowflake(p, PAL, 0, CORE_Y, (2.0 + 5.5 * k * k) * beat, t * 4, k)
		elif t < CHARGE + 0.22:
			var a := (t - CHARGE) / 0.22
			SIM.flare(p, 0, CORE_Y, 36.0 * M.pow(1.0 - a, 1.5), 1.0 - a, PAL)
			p.glow(0, CORE_Y, 46, CL.WHITE, 0.6 * (1.0 - a))
		if t > CHARGE:
			var k: float = (1.0 - M.smooth(HOLD, HOLD + MELT + 0.3, t)) * (0.85 + 0.15 * M.sin(t * 2.4))
			var fr := front(t)
			for i in range(-3, 4):
				p.glow((i / 3.5) * fr, -4, 26, PAL[4], 0.16 * k)
		bits.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
