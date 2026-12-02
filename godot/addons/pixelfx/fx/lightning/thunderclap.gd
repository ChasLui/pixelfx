const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Thunderclap",
	desc = "A thunderclap round the caster: a white flash, forked bolts burst out and stab the floor, a heavy shock ring tears across the ground raising dust and grit, sparks streak away.",
	tags = ["lightning", "electric", "nova", "aoe", "spell", "shockwave", "one-shot"],
	size = Vector2i(288, 156),
	origin = Vector2i(144, 124),
	duration = 1.9,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		reach = 104,
		seed = 6,
	},
}

const ACT := {
	onBody = true,
	follow = 0,
	target = { x = 104 },
	poses = [
		[-0.46, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[-0.18, { turn = 1.15, crouch = 5, lean = -1, fx = -15, fy = -33, bx = 15, by = -33, ffx = -7, fbx = 8 }],
		[0.08, { turn = 1.15, crouch = 6, lean = -1, fx = -15, fy = -33, bx = 15, by = -33, ffx = -7, fbx = 8 }],
		[0.12, { turn = 1.15, y = -2, crouch = 0, fx = -1, fy = -45, bx = 1, by = -45, ffx = -3, ffy = -5, fbx = 4, fby = -5 }, "snap"],
		[0.55, { turn = 1.15, y = 0, crouch = 1, fx = -1, fy = -45, bx = 1, by = -45, ffx = -3, ffy = -4, fbx = 4, fby = -4 }],
		[1.05, { turn = 1, crouch = 3, fx = -10, fy = -28, bx = 11, by = -28, ffx = -4, fbx = 5 }],
		[1.7, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = 0.12, stop = 0.13, shake = 0.3, amp = 3, target = false },
		{ t = 0.42, push = 2, straw = 14, y = -8, skin = "shock", shiver = 0.5 },
		{ t = 1.2, push = 0, straw = 0, flash = 0, skin = null },
	],
}

const CLAP := 0.12
const CY := -22.0
const BK := [1.0, 0.7, 0.95, 0.5, 0.8, 0.3]

static var DUST: int = C.hex("#6e6382")
static var STONE: Array = C.ramp(["#655b7a", "#4a4263", "#342d45"])
static var ASH: int = C.hex("#5b5566")

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/lightning/thunderclap.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

	var PAL: Array
	var R
	var REACH: float
	var ps
	var hot
	var lights
	var bolts: Array = []
	var landed := [false, false, false, false, false, false, false, false]
	var t := 0.0
	var clapped := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		REACH = o.reach
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = o.sparks })
		hot = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		for i in 8:
			var down := i % 2 == 0
			var side := -1 if i % 4 < 2 else 1
			var a: float
			if down:
				a = R.range(0.35, 0.75) if side > 0 else PI - R.range(0.35, 0.75)
			else:
				a = -R.range(0.15, 1.2) if side > 0 else PI + R.range(0.15, 1.2)
			var L: float = -SELF.CY / M.sin(a) if down else R.range(40.0, 62.0)
			bolts.append({ down = down, x1 = M.cos(a) * L, y1 = 0.0 if down else SELF.CY + M.sin(a) * L, t0 = SELF.CLAP + R.range(0.0, 0.06) })

	func front(tt: float) -> float:
		if tt < SELF.CLAP:
			return 0.0
		return 8.0 + (REACH - 8.0) * M.ease("outCubic", M.clamp((tt - SELF.CLAP) / 0.5))

	func update(dt: float) -> void:
		t += dt
		if t < SELF.CLAP and R.chance(60.0 * dt):
			var a: float = R.range(0.0, M.TAU)
			var d: float = R.range(16.0, 30.0)
			var T: float = R.range(0.07, 0.1)
			var v := (d * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, M.cos(a) * d, SELF.CY + M.sin(a) * d * 0.8, -M.cos(a) * v, -M.sin(a) * v * 0.8, T, PAL[6] if R.chance(0.5) else PAL[5])
		if t >= SELF.CLAP and not clapped:
			clapped = true
			lights.add(0.0, SELF.CY - 10.0, 100.0, PAL[4], 0.65, 0.45)
			lights.add(0.0, SELF.CY, 26.0, C.WHITE, 0.5, 0.07)
			for i in 64:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(170.0, 380.0) * (0.5 if M.sin(a) > 0.4 else 1.0)
				ps.spawn(SIM.P.SPARK, M.cos(a) * 6.0, SELF.CY + M.sin(a) * 6.0, M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.2, 0.55))
			for i in 8:
				ps.spawn(SIM.P.SMOKE, R.range(-8.0, 8.0), SELF.CY + R.range(-6.0, 6.0), R.range(-25.0, 25.0), -R.range(10.0, 30.0), R.range(0.8, 1.3), C.mix(SELF.ASH, PAL[4], 0.3), R.range(4.0, 7.0), R.range(0.05, 0.2))
		for i in bolts.size():
			var b: Dictionary = bolts[i]
			if b.down and not landed[i] and t >= b.t0:
				landed[i] = true
				lights.add(b.x1, -4.0, 46.0, PAL[4], 0.7, 0.25)
				for j in 12:
					var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
					var sp: float = R.range(70.0, 240.0)
					ps.spawn(SIM.P.SPARK, b.x1, -1.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.5))
				for j in 5:
					hot.spawn(SIM.P.SPARK, b.x1 + R.range(-2.0, 2.0), -1.0, R.range(-80.0, 80.0), -R.range(60.0, 180.0), R.range(0.4, 0.8))
		var fr := front(t)
		if t > SELF.CLAP and t < SELF.CLAP + 0.5:
			for s in [-1.0, 1.0]:
				if R.chance(70.0 * dt):
					ps.spawn(SIM.P.SMOKE, s * fr + R.range(-3.0, 3.0), -R.range(1.0, 4.0), s * R.range(10.0, 40.0), -R.range(5.0, 20.0), R.range(0.6, 1.1), SELF.DUST, R.range(3.0, 6.0) * (1.0 - 0.4 * (fr / REACH)), 0.0, SIM.PF.BIG)
				if R.chance(50.0 * dt):
					var gvx: float = s * R.range(10.0, 60.0)
					var gvy: float = -R.range(60.0, 180.0)
					var glife: float = R.range(0.8, 1.3)
					var stone: int = R.pick(SELF.STONE)
					var size := 2.0 if R.chance(0.3) else 1.0
					ps.spawn(SIM.P.GRIT, s * fr, -1.0, gvx, gvy, glife, stone, size)
		ps.update(dt)
		hot.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		for b in bolts:
			if b.down and t >= b.t0:
				LIB.scorch(p, b.x1, 0.0, 9.0, M.pow(M.clamp(1.0 - (t - b.t0) / 1.1), 1.3), 1.0 - M.smooth(1.4, 1.85, t))
		var u := (t - SELF.CLAP) / 0.5
		if u > 0.0 and u < 1.0:
			SIM.band(p, 0.0, 0.5, front(t), 0.18, maxf(2.0, 16.0 * (1.0 - u)), 1.25 - u, [PAL[1], PAL[2], PAL[4], PAL[6]], func(g) -> bool: return M.sin(g) < 0.0, u < 0.15)
		ps.draw(p, "back")
		hot.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var f := int(floor(t * 30.0 + 1e-4))
		var u := (t - SELF.CLAP) / 0.5
		var A: Dictionary = o.actor
		var a := t - SELF.CLAP
		if a >= 0.0 and a < 0.07:
			p.mask(A.mask, A.x, A.y, C.WHITE if a < 0.035 else PAL[6])
		if a >= 0.0 and a < 0.2:
			var q := a / 0.2
			SIM.flare(p, 0.0, SELF.CY, 44.0 * M.pow(1.0 - q, 1.4), 1.0 - q, PAL)
			if q < 0.35:
				p.circle(0.0, SELF.CY, 10.0 * (1.0 - q * 2.0) + 2.0, C.WHITE)
			p.glow(0.0, SELF.CY, 44.0, PAL[5], 0.32 * (1.0 - q))
		for i in bolts.size():
			var b: Dictionary = bolts[i]
			var ba := int(floor((t - b.t0) * 30.0 + 1e-4))
			if t < b.t0 or ba >= SELF.BK.size():
				continue
			var r = RNG.rng(o.seed, 3, i, ba >> 1)
			var bolt := LIB.zigzag(r, 0.0, SELF.CY, b.x1, b.y1, 0.25, 0.5 if b.down else 0.8)
			LIB.stroke(p, bolt, SELF.BK[ba], PAL, 1.0 if ba == 0 else 0.8, { hero = ba == 0 })
			if b.down:
				p.circle(b.x1, -1.0, 3.0 * SELF.BK[ba] + 1.0, PAL[5])
				p.px(b.x1, -1.0, C.WHITE)
				p.glow(b.x1, -3.0, 20.0, PAL[5], 0.5 * SELF.BK[ba])
			elif ba < 2:
				SIM.sparkle(p, b.x1, b.y1, 4.0, PAL[6], PAL[4], 0.4)
		if u > 0.0 and u < 1.0:
			SIM.band(p, 0.0, 0.5, front(t), 0.18, maxf(2.0, 16.0 * (1.0 - u)), 1.25 - u, [PAL[1], PAL[2], PAL[4], PAL[6]], func(g) -> bool: return M.sin(g) >= 0.0, u < 0.15)
			for s in [-1.0, 1.0]:
				p.glow(s * front(t), -3.0, 28.0, PAL[4], 0.45 * (1.0 - u))
			var ua := (t - SELF.CLAP) / 0.26
			var ra := 8.0 + 60.0 * M.ease("outCubic", ua)
			if ua < 1.0:
				var alpha := func(_v, g) -> float: return 0.0 if SELF.CY + M.sin(g) * ra > -1.0 else 0.85 - 0.85 * ua
				p.ring(0.0, SELF.CY, ra, maxf(1.0, 2.0 * (1.0 - ua)), PAL[5] if ua < 0.25 else (PAL[4] if ua < 0.6 else PAL[3]), alpha)
		if a > 0.2 and a < 0.9:
			var r = RNG.rng(o.seed, 9, f)
			var k := 1.0 - (a - 0.2) / 0.7
			if r.next() < 0.8:
				var x0: float = r.range(-14.0, 14.0)
				var y0: float = r.range(-34.0, -4.0)
				var b2: float = r.range(0.0, M.TAU)
				var l: float = r.range(6.0, 13.0)
				var bolt := LIB.zigzag(r, x0, y0, x0 + M.cos(b2) * l, y0 + M.sin(b2) * l, 0.4, 0.3)
				LIB.crackle(p, bolt, 0.85 * k + 0.1, PAL, 0.35)
		ps.draw(p, "front")
		hot.draw(p, "front")
		lights.draw(p)
