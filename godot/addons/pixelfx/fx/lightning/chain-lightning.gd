const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Chain lightning",
	desc = "A bolt leaps from the caster's hand through three targets in turn; each flashes, sparks and grounds itself to the floor while the arcs between them flicker, then the chain snaps.",
	tags = ["lightning", "electric", "chain", "spell", "combat", "directional", "one-shot"],
	size = Vector2i(248, 104),
	origin = Vector2i(40, 82),
	duration = 1.8,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		seed = 3,
	},
}

const ACT := {
	targets = [{ x = 58 }, { x = 104 }, { x = 150 }],
	poses = [
		[-0.46, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -6 }],
		[-0.22, { crouch = 4, fx = -5, fy = -32, bx = 8, by = -24, ffx = 9, fbx = -7, x = -6, lean = -3, armsFront = true }],
		[0.0, { crouch = 5, fx = -5, fy = -32, bx = 8, by = -24, ffx = 9, fbx = -7, x = -6, lean = -3, armsFront = true }],
		[0.04, { crouch = 4, fx = 16, fy = -16, bx = -6, by = -23, ffx = 11, fbx = -9, x = -6, lean = 4 }, "snap"],
		[0.7, { crouch = 3, fx = 16, fy = -16, bx = -6, by = -23, ffx = 11, fbx = -9, x = -6, lean = 4 }],
		[1.35, { crouch = 3, fx = 16, fy = -18, bx = -6, by = -23, ffx = 11, fbx = -9, x = -6, lean = 4 }],
		[1.8, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -6 }],
	],
	hits = [
		{ t = 0.05, at = 0, stop = 0.03, push = 1.2, straw = 6, skin = "shock", shiver = 0.7, y = -22 },
		{ t = 0.14, at = 1, stop = 0.03, push = 1.2, straw = 6, skin = "shock", shiver = 0.7, y = -22 },
		{ t = 0.23, at = 2, stop = 0.07, push = 1.2, straw = 6, skin = "shock", shiver = 0.7, y = -22, shake = 0.14, amp = 1 },
		{ t = 1.35, push = 0, straw = 0, flash = 0, skin = null },
	],
}

const HAND := [10.0, -16.0]
const HOPS := [[58.0, -22.0], [104.0, -30.0], [150.0, -19.0]]
const WIND := 0.12
const LEAP := 0.05
const GAP := 0.075
const HOLD := 0.78
const BREAK := 0.16

static var ASH: int = C.hex("#5b5566")

static func on(i: int) -> float:
	return WIND + i * GAP + LEAP

static func off(i: int) -> float:
	return HOLD + i * 0.05

static func level(i: int, t: float) -> float:
	var a := t - on(i)
	if a < 0.0:
		return 0.0
	var hum: float
	if a < 0.1:
		var idx := int(floor(a * 30.0))
		hum = [1.0, 0.55, 1.0][idx] if idx >= 0 and idx < 3 else 1.0
	else:
		hum = 0.78 + 0.22 * M.sin(t * 61.0 + i) * M.sin(t * 23.0 + i * 2.0)
	var b := t - off(i)
	if b < 0.0:
		return hum
	if b < BREAK:
		return hum * (1.0 - b / BREAK) * (0.5 if int(floor(b * 60.0)) % 3 == 1 else 1.0)
	return 0.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/lightning/chain-lightning.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

	var PAL: Array
	var R
	var ps
	var hot
	var lights
	var pts: Array
	var hit := [false, false, false]
	var popped := [false, false, false]
	var ground: Array = []
	var SEED
	var t := 0.0

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		SEED = o.seed
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = o.sparks })
		hot = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		pts = [SELF.HAND.duplicate()]
		for h in SELF.HOPS:
			pts.append(h.duplicate())
		for h in SELF.HOPS:
			ground.append(h[0] + R.range(-5.0, 5.0))

	func shape(i: int, f: int, salt := 0) -> Dictionary:
		var r = RNG.rng(SEED, 31 + salt, i, f)
		var p0: Array = pts[i]
		var p1: Array = pts[i + 1]
		var L := sqrt((p1[0] - p0[0]) * (p1[0] - p0[0]) + (p1[1] - p0[1]) * (p1[1] - p0[1]))
		var bow: float = -L * r.range(0.05, 0.15)
		return LIB.bowed(r, p0[0], p0[1], p1[0], p1[1], bow, 0.2, 0.08)

	func update(dt: float) -> void:
		t += dt
		if t < SELF.WIND and R.chance(70.0 * dt):
			var a: float = R.range(0.0, M.TAU)
			var d: float = R.range(10.0, 24.0)
			var T: float = R.range(0.06, 0.1)
			var v := (d * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, SELF.HAND[0] + M.cos(a) * d, SELF.HAND[1] + M.sin(a) * d, -M.cos(a) * v, -M.sin(a) * v, T, PAL[6] if R.chance(0.5) else PAL[5])
		for i in SELF.HOPS.size():
			var hop: Array = SELF.HOPS[i]
			var x: float = hop[0]
			var y: float = hop[1]
			if not hit[i] and t >= SELF.on(i):
				hit[i] = true
				var prev: Array = pts[i]
				var dir := M.atan2(y - prev[1], x - prev[0])
				lights.add(x, y, 56.0, PAL[4], 0.85, 0.22)
				lights.add(x, y, 16.0, C.WHITE, 0.7, 0.08)
				if i == 0:
					lights.add(SELF.HAND[0], SELF.HAND[1], 40.0, PAL[4], 0.6, 0.15)
				for j in 18:
					var a: float = (dir + R.range(-1.1, 1.1)) if R.chance(0.6) else R.range(0.0, M.TAU)
					var sp: float = R.range(70.0, 230.0)
					ps.spawn(SIM.P.SPARK, x, y, M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.15, 0.4))
				for j in 5:
					hot.spawn(SIM.P.SPARK, x + R.range(-2.0, 2.0), y + 2.0, R.range(-50.0, 50.0), R.range(-60.0, 20.0), R.range(0.5, 0.9))
				ps.spawn(SIM.P.STAR, x + R.range(-4.0, 4.0), y - R.range(3.0, 7.0), 0.0, -6.0, R.range(0.25, 0.4), PAL[6], R.range(1.5, 2.5))
				for j in 2:
					ps.spawn(SIM.P.SMOKE, x + R.range(-4.0, 4.0), y + R.range(-2.0, 3.0), R.range(-6.0, 6.0), -R.range(8.0, 16.0), R.range(0.7, 1.0), C.mix(SELF.ASH, PAL[2], 0.35), R.range(2.0, 3.5), R.range(0.1, 0.25))
			if hit[i] and t < SELF.off(i):
				if R.chance(9.0 * dt):
					var u: float = R.next()
					var p0: Array = pts[i]
					ps.spawn(SIM.P.SPARK, lerpf(p0[0], x, u), lerpf(p0[1], y, u) - 2.0, R.range(-60.0, 60.0), R.range(-90.0, 20.0), R.range(0.1, 0.25))
				if R.chance(7.0 * dt):
					ps.spawn(SIM.P.SPARK, ground[i], -1.0, R.range(-70.0, 70.0), -R.range(40.0, 140.0), R.range(0.12, 0.3))
				if R.chance(2.0 * dt):
					hot.spawn(SIM.P.SPARK, x + R.range(-3.0, 3.0), y + 3.0, R.range(-30.0, 30.0), R.range(-30.0, 10.0), R.range(0.5, 0.8))
			if not popped[i] and t >= SELF.off(i) + SELF.BREAK:
				popped[i] = true
				for j in 7:
					var a: float = R.range(0.0, M.TAU)
					var sp: float = R.range(40.0, 140.0)
					ps.spawn(SIM.P.SPARK, x, y, M.cos(a) * sp, M.sin(a) * sp - 30.0, R.range(0.12, 0.3))
				ps.spawn(SIM.P.SMOKE, x, y, R.range(-4.0, 4.0), -R.range(10.0, 16.0), R.range(0.55, 0.7), C.mix(SELF.ASH, PAL[2], 0.35), R.range(2.5, 3.5))
				lights.add(x, y, 30.0, PAL[4], 0.5, 0.12)
		ps.update(dt)
		hot.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		for i in SELF.HOPS.size():
			var a := t - SELF.on(i)
			if a < 0.0:
				continue
			var T0: float = minf(1.0, a / 0.2) * M.pow(M.clamp(1.0 - (t - SELF.off(i)) / 0.7), 1.3) * 0.9
			LIB.scorch(p, ground[i], 0.0, 7.0, T0, 1.0 - M.smooth(1.35, 1.75, t))
		ps.draw(p, "back")
		hot.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var f := int(floor(t * 30.0 + 1e-4))
		var f2 := f >> 1
		var kh: float = t / SELF.WIND if t < SELF.WIND else SELF.level(0, t)
		if kh > 0.02:
			var r := (1.2 + 1.6 * kh + M.sin(t * 53.0) * 0.4) * minf(1.0, kh * 1.5)
			p.circle(SELF.HAND[0], SELF.HAND[1], r + 1.2, PAL[4])
			p.circle(SELF.HAND[0], SELF.HAND[1], r, PAL[6])
			p.circle(SELF.HAND[0], SELF.HAND[1], r * 0.5, C.WHITE)
			p.glow(SELF.HAND[0], SELF.HAND[1], 18.0, PAL[4], 0.6 * kh)
			if t > SELF.WIND * 0.5:
				var r2 = RNG.rng(o.seed, 5, f)
				var a: float = r2.range(0.0, M.TAU)
				var d: float = r2.range(4.0, 8.0)
				var bolt := LIB.zigzag(r2, SELF.HAND[0], SELF.HAND[1], SELF.HAND[0] + M.cos(a) * d, SELF.HAND[1] + M.sin(a) * d, 0.4, 0.3)
				LIB.crackle(p, bolt, 0.6 * kh, PAL, 0.3)
		for i in SELF.HOPS.size():
			var hop: Array = SELF.HOPS[i]
			var x: float = hop[0]
			var y: float = hop[1]
			var t0 := SELF.WIND + i * SELF.GAP
			var p0: Array = pts[i]
			if t >= t0 and t < SELF.on(i):
				var u: float = M.ease("outQuad", (t - t0) / SELF.LEAP)
				var b := shape(i, -1)
				var trunk := { paths = [b.paths[0]] }
				LIB.stroke(p, trunk, 1.0, PAL, 0.75, { upTo = u })
				var tp: Array = b.paths[0].pts
				var hp: Array = tp[mini(tp.size() - 1, int(floor(u * (tp.size() - 1))))]
				p.circle(hp[0], hp[1], 2.0, C.WHITE)
				p.glow(hp[0], hp[1], 16.0, PAL[5], 0.7)
			var k := SELF.level(i, t)
			if k > 0.0:
				LIB.stroke(p, shape(i, f2), k, PAL, 0.75)
			elif t >= SELF.off(i) + SELF.BREAK and t < SELF.off(i) + SELF.BREAK + 0.35:
				var g := 1.0 - (t - SELF.off(i) - SELF.BREAK) / 0.35
				var b := shape(i, int(floor((SELF.off(i) + SELF.BREAK) * 15.0)))
				LIB.trace(p, b.paths[0].pts, PAL[4] if g > 0.5 else PAL[2], g * 0.9)
			var a := t - SELF.on(i)
			if a >= 0.0 and a < 0.09:
				var q := a / 0.09
				p.circle(x, y, 6.0 * (1.0 - q) + 1.5, PAL[5])
				p.circle(x, y, 5.0 * (1.0 - q), C.WHITE)
				SIM.sparkle(p, x, y, M.jround(10.0 * (1.0 - q)), PAL[6], PAL[4], 0.6)
			if k > 0.05:
				var rr := (2.6 + M.sin(t * 47.0 + i) * 0.7) * k
				p.circle(x, y, rr + 1.5, PAL[2])
				p.circle(x, y, rr + 0.7, PAL[5])
				p.circle(x, y, rr * 0.6, C.WHITE)
				p.glow(x, y, 26.0, PAL[4], 0.6 * k)
				p.glow(x, y, 8.0, PAL[6], 0.5 * k)
				var r2 = RNG.rng(o.seed, 11, i, f)
				var n2 := 2 if t - SELF.on(i) < 0.12 else 1
				for j in n2:
					var a0: float = r2.range(0.0, M.TAU)
					var a1: float = a0 + r2.sign_r() * r2.range(0.5, 1.0)
					var d0: float = r2.range(4.0, 6.0)
					var d1: float = r2.range(5.0, 8.0)
					var bolt := LIB.zigzag(r2, x + M.cos(a0) * d0, y + M.sin(a0) * d0, x + M.cos(a1) * d1, y + M.sin(a1) * d1, 0.35, 0.0)
					var kk: float = r2.range(0.45, 0.7) * k
					LIB.crackle(p, bolt, kk, PAL, 0.25)
				if r2.next() < 0.3 * k:
					var gx: float = ground[i] + r2.range(-3.0, 3.0)
					var gx0: float = x + r2.range(-2.0, 2.0)
					var bolt := LIB.zigzag(r2, gx0, y + 3.0, gx, -0.5, 0.3, 0.35)
					LIB.crackle(p, bolt, 0.75 * k, PAL, 0.35)
					p.glow(gx, -1.0, 12.0, PAL[5], 0.5 * k)
					p.px(gx, -1.0, C.WHITE)
		ps.draw(p, "front")
		hot.draw(p, "front")
		lights.draw(p)
