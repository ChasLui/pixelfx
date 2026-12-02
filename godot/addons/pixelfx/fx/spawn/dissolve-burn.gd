const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Dissolve burn",
	desc = "An ember seam lights at the feet and climbs the body: above it the body scorches and smoulders, at it flames lick up, below it there's only falling ash, embers and smoke.",
	tags = ["spawn", "death", "burn", "fire", "ash", "dissolve", "embers", "one-shot"],
	size = Vector2i(96, 112),
	origin = Vector2i(48, 100),
	duration = 3.6,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#2a0e08", "#5a1a0c", "#a8320f", "#e8601a", "#ff9a2e", "#ffd25a", "#fff3c0", "#ffffff"],
		ash = ["#2a2428", "#4a4248", "#6e6670"],
		seed = 16,
	},
}

const ACT := {
	onBody = true,
	poses = [
		[-0.16, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.4, { turn = 1, crouch = 2, fx = -9, fy = -22, bx = 10, by = -22, ffx = -3, fbx = 4 }],
		[0.8, { turn = 1, crouch = 2, fx = -13, fy = -35, bx = 13, by = -26, ffx = -3, fbx = 4 }],
		[1.2, { turn = 1, crouch = 2, lean = 2, fx = -13, fy = -26, bx = 13, by = -36, ffx = -3, fbx = 4 }],
		[1.6, { turn = 1, crouch = 2, lean = -2, fx = -13, fy = -36, bx = 13, by = -26, ffx = -3, fbx = 4 }],
		[2.1, { turn = 1, crouch = 5, lean = 2, fx = -8, fy = -38, bx = 9, by = -38, ffx = -3, fbx = 4 }],
		[3.6, { turn = 1, crouch = 6, lean = 2, fx = -8, fy = -36, bx = 9, by = -36, ffx = -3, fbx = 4 }],
	],
}

const IGNITE := 0.15
const BURN := 1.9

static func actor_alpha(_t: float, _o) -> float:
	return 0.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/dissolve-burn.gd")
	const LIB = preload("res://addons/pixelfx/fx/spawn/_lib.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const IGNITE := 0.15
	const BURN := 1.9

	var F: Array
	var A: Array
	var R
	var ps
	var lights
	var body
	var H := 0
	var CHAR: Array
	var tongues: Array
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		A = C.fit(o.ash, 3)
		R = RNG.Rng.new(o.seed)
		CHAR = [C.hex("#100908"), C.hex("#22130e"), C.hex("#3a2016")]
		body = LIB.body_of(o.actor, F)
		H = body.h
		for b in body.list:
			b.key = float(body.h - 1 - b.my) / H + 0.08 * (RNG.rand(b.mx, b.my, 3) - 0.5) + 0.06 * M.noise(b.mx * 0.35, 4) - (0.02 if b.edge else 0.0)
			b.gone = false
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[6], F[5], F[4], F[3]] })
		lights = SIM.Lights.new()
		tongues = []
		for i in 6:
			tongues.append({ x = -9 + i * 3.6 + RNG.rand(i, 1) * 1.5, h = 6 + RNG.rand(i, 2) * 6, s = i * 13 })

	func _front(tt: float) -> float:
		return -0.04 + 1.1 * M.ease("inOutSine", M.clamp((tt - IGNITE) / BURN))

	func _left(a: float, b: float) -> float:
		return maxf(0.05, minf(R.range(a, b), SELF.META.duration - 0.1 - t))

	func _tongue(p, x: float, y: float, h: float, n: int) -> void:
		for layer in [[1.0, 1.0, F[3]], [0.7, 0.8, F[4]], [0.45, 0.6, F[5]], [0.25, 0.35, F[6]]]:
			var Hh: float = h * layer[1]
			var r := 0.0
			while r <= Hh:
				var u: float = r / maxf(1.0, Hh)
				var half: float = 1.8 * layer[0] * M.pow(1.0 - u, 0.9) + M.noise(t * 9 + r * 0.5, n) * 0.4
				var cxr: float = x + M.noise(t * 4 + r * 0.25, n + 7) * u * 1.6
				if half >= 0.3:
					for px in range(int(M.jround(cxr - half)), int(M.jround(cxr + half)) + 1):
						p.px(px, int(M.jround(y - r)), layer[2])
				r += 1.0

	func update(dt: float) -> void:
		t += dt
		var f: float = _front(t)
		for b in body.list:
			if b.gone or b.key >= f:
				continue
			b.gone = true
			var r: float = R.next()
			if r < 0.2:
				if b.y > -7:
					ps.spawn(SIM.P.GRIT, b.x, b.y, R.range(-12, 12), R.range(-20, 0), _left(0.6, 1.2), R.pick(A), 1)
				else:
					ps.spawn(SIM.P.FLAKE, b.x, b.y, R.range(-10, 10), R.range(-8, 4), _left(0.5, minf(1.5, -b.y / 18.0)), R.pick(A), 1.4 if R.chance(0.2) else 1)
			elif r < 0.32:
				ps.spawn(SIM.P.EMBER, b.x, b.y, R.range(-12, 12), -R.range(15, 45), _left(0.6, 1.4), F[5], R.range(1, 1.6))
			elif r < 0.46:
				ps.spawn(SIM.P.FIRE, b.x, b.y, R.range(-6, 6), -R.range(14, 30), R.range(0.2, 0.42), 0, R.range(1.2, 2.2), 0, SIM.PF.SMOKES if R.chance(0.5) else 0)
			elif r < 0.5:
				ps.spawn(SIM.P.SMOKE, b.x, b.y - 2, R.range(-5, 5), -R.range(14, 26), _left(1.2, 2), C.mix(A[1], F[1], 0.3), R.range(2, 3.4))
		if t >= IGNITE and t - dt < IGNITE:
			lights.add(0, -4, 34, F[4], 0.8, 0.4)
			for i in 10:
				ps.spawn(SIM.P.SPARK, R.range(-8, 8), -1, R.range(-80, 80), -R.range(40, 150), R.range(0.2, 0.5))
		if f > 0 and f < 1.02:
			var fy: float = body.y + (1.0 - M.clamp(f)) * H
			if R.chance(0.34):
				ps.spawn(SIM.P.SMOKE, R.range(-7, 7), fy - 5, R.range(-6, 6), -R.range(16, 30), _left(1.4, 2.4), C.mix(A[1], F[3], 0.35), R.range(2.6, 4.2))
			if R.chance(0.5):
				ps.spawn(SIM.P.FIRE, R.range(-9, 9), fy, R.range(-6, 6), -R.range(18, 34), R.range(0.18, 0.36), 0, R.range(1.2, 2.4), 0, SIM.PF.SMOKES if R.chance(0.35) else 0)
			if R.chance(0.15):
				ps.spawn(SIM.P.EMBER, R.range(-9, 9), fy, R.range(-15, 15), -R.range(30, 70), _left(0.8, 1.6), F[5], 1.4)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k: float = M.smooth(0, IGNITE + 0.2, t) * (1.0 - M.smooth(IGNITE + BURN * 0.6, IGNITE + BURN + 0.4, t))
		if k > 0:
			p.glow(0, -1, 30, F[4], 0.3 * k)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var f: float = _front(t)
		var fr := int(floor(t * 30.0))
		for b in body.list:
			if b.gone:
				continue
			var d: float = b.key - f
			var col: int
			if d < 0.025:
				col = C.WHITE if RNG.rand(b.mx, b.my, fr) < 0.35 else F[6]
			elif d < 0.05:
				col = F[5] if RNG.rand(b.mx, b.my, fr + 7) < 0.5 else F[4]
			elif d < 0.11:
				col = F[3] if RNG.rand(b.mx, b.my, 13) < 0.15 and RNG.rand(b.mx, fr, 2) < 0.6 else CHAR[0 if d < 0.075 else 1]
			elif d < 0.16:
				col = C.mix(b.c, CHAR[2], 0.6)
			elif d < 0.26:
				col = C.mix(b.c, F[2], 0.18)
			else:
				col = b.c
			p.px(b.x, b.y, col)
		if f > -0.02 and f < 1.05:
			var fy: float = body.y + (1.0 - M.clamp(f)) * H
			var k: float = 1.0 - M.smooth(0.95, 1.05, f)
			for g in tongues:
				var row: int = int(M.jround(fy - body.y))
				var mx: int = int(M.jround(g.x - body.x))
				if not body.on(mx, mini(H - 1, maxi(0, row))):
					continue
				var h: float = g.h * k * (0.6 + 0.6 * (M.noise(t * 2.6 + g.s, g.s) * 0.5 + 0.5)) * M.smooth(-0.02, 0.06, f)
				if h >= 1:
					_tongue(p, g.x, fy + 1, h, g.s)
			var fl: float = 0.85 + 0.15 * M.noise(t * 11, 9)
			p.glow_line(-11, fy, 11, fy, 9, F[4], 0.45 * k)
			p.glow(0, fy - 6, 56, F[4], 0.38 * k * fl)
			p.glow(0, fy - 2, 18, F[5], 0.28 * k * fl)
		ps.draw(p, "front")
		lights.draw(p)
