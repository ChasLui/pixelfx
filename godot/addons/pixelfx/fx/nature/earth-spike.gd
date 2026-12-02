extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Earth spike",
	desc = "The floor cracks with light and heaves, a faceted stone spike rams up with two side shards in a burst of chips, grit and dust; rubble rains, then it splits and crumbles.",
	tags = ["nature", "earth", "stone", "spike", "ground", "attack", "one-shot"],
	size = Vector2i(272, 150),
	origin = Vector2i(136, 132),
	duration = 3.4,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#120c0c", "#251917", "#3b2a24", "#553d31", "#715440", "#8f6e52", "#b8966e", "#e6d0a8"],
		glow = ["#4a1a0c", "#a8401a", "#ff8a2a", "#ffd27a", "#fff4d0"],
		height = 62,
		seed = 5,
	},
}

const UP := 0.34
const RISE := 0.09
const CRACK := 1.18
const SPLIT := 1.5
const PART := 0.1
const FALL := 0.42
const SINK := 0.55

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/earth-spike.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var S: Array
	var G: Array
	var DUST: int
	var DUST2: int
	var H: float
	var R
	var ps
	var bits
	var lights
	var spikes := []
	var cracks := []
	var slabs := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		S = COLOR.fit(o.palette, 8)
		G = COLOR.fit(o.glow, 5)
		R = RNG.Rng.new(o.seed)
		H = o.height
		DUST = COLOR.mix(S[6], COLOR.hex("#8c8494"), 0.45)
		DUST2 = COLOR.mix(S[5], COLOR.hex("#6c6474"), 0.4)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [G[4], G[3], G[2], G[1]] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		spikes = [
			{ x = -H * 0.17, H = H * 0.52, w = H * 0.22, lean = -H * R.range(0.13, 0.18), at = UP + 0.045, split = SPLIT - 0.1, back = true },
			{ x = H * 0.18, H = H * 0.4, w = H * 0.2, lean = H * R.range(0.11, 0.15), at = UP + 0.085, split = SPLIT + 0.08, back = false },
			{ x = 0, H = H, w = H * 0.36, lean = R.range(-2, 2), at = UP, split = SPLIT, back = false, main = true },
		]
		for s in spikes:
			s.look = LIB.spike_look(R)
			s.cracks = [LIB.spike_crack(R, R.range(0.04, 0.16), R.range(-0.6, -0.1), 1), LIB.spike_crack(R, R.range(0.22, 0.4), R.range(0.1, 0.6), -1), LIB.spike_crack(R, R.range(0.42, 0.58), R.range(-0.4, 0.4), R.sign_r())]
			s.up = false
			s.split0 = false
			s.cut = R.range(0.24, 0.32)
			s.top = 1.0
		cracks = [LIB.floor_crack(R, -1, R.range(34, 44)), LIB.floor_crack(R, 1, R.range(34, 44)), LIB.floor_crack(R, -1, R.range(14, 20)), LIB.floor_crack(R, 1, R.range(14, 20))]
		for sd in [-1, 1]:
			slabs.append({ sd = sd, x = sd * R.range(13, 16), pts = [[-1.2, -0.32], [1.1, -0.42], [1.2, 0.36], [-1.1, 0.4]], s = R.range(5.5, 7), a = sd * R.range(0.45, 0.65) })

	func grown(s: Dictionary) -> float:
		var at: float = s.at
		if t < at:
			return 0.0
		return MATH.ease("outBack", MATH.clamp((t - at) / RISE), 2.2)

	func open() -> float:
		return MATH.ease("outCubic", MATH.clamp((t - 0.02) / 0.24))

	func heat() -> float:
		if t < UP:
			return MATH.smooth(0, UP, t)
		return 1.0 - MATH.smooth(UP, UP + 0.9, t)

	func gap(s: Dictionary) -> float:
		var sp: float = s.split
		return MATH.smooth(sp, sp + PART, t) * (3.0 if s.get("main", false) else 2.0)

	func tip(s: Dictionary) -> float:
		var sp: float = s.split
		return MATH.smooth(sp, sp + PART + FALL, t) * 0.12 * float(s.H)

	func top_at(s: Dictionary) -> float:
		var sp: float = s.split
		return MATH.lerp(1.0, s.cut, MATH.ease("inQuad", MATH.clamp((t - sp - 0.04) / FALL)))

	func rock(b: Dictionary) -> void:
		var m := b.duplicate()
		m.pts = LIB.stone_shape(R)
		bits.add(m)

	func erupt(s: Dictionary) -> void:
		var k: float = float(s.H) / H
		var sx: float = s.x
		var sH: float = s.H
		var sw: float = s.w
		lights.add(sx, -sH * 0.4, 30.0 * k + 14.0, COLOR.WHITE, 0.5 * k + 0.1, 0.1)
		lights.add(sx, -10, 60.0 * k + 20.0, G[2], 0.34 * k, 0.5)
		for i in int(MATH.jround(16.0 * k)) + 3:
			var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
			var sp: float = R.range(140, 360) * (0.6 + 0.4 * k)
			rock({ kind = SIM.B.CHUNK, x = sx + R.range(-sw / 3.0, sw / 3.0), y = -R.range(1, 6), vx = MATH.cos(a) * sp, vy = MATH.sin(a) * sp, g = 1, drag = 0.35, bounce = 0.32, life = R.range(1.4, 2.4), a = R.range(0, MATH.TAU), va = R.range(-14, 14), s = R.range(1.6, 3.8) * (0.6 + 0.4 * k) })
		for i in int(MATH.jround(55.0 * k)) + 10:
			var u: float = R.range(-1, 1)
			var a: float = -PI / 2.0 + u * 0.9
			var sp: float = R.range(90, 330) * (1.0 - 0.35 * absf(u))
			ps.spawn(SIM.P.GRIT, sx + u * sw * 0.4, -1, MATH.cos(a) * sp, MATH.sin(a) * sp, R.range(1, 2), R.pick([S[6], S[5], S[4], S[4], S[3]]), 2 if R.chance(0.4) else 1)
		for i in int(MATH.jround(9.0 * k)) + 2:
			var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
			var sp: float = R.range(160, 380)
			ps.spawn(SIM.P.SPARK, sx, -R.range(2, 10), MATH.cos(a) * sp, MATH.sin(a) * sp, R.range(0.15, 0.4))
		for i in int(MATH.jround(10.0 * k)) + 3:
			var sd: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, sx + sd * R.range(2, 10), -R.range(1, 4), sd * R.range(50, 170) * (0.5 + 0.5 * k), -R.range(3, 16), R.range(0.9, 1.6), DUST if R.chance(0.5) else DUST2, R.range(3, 5.5) * (0.6 + 0.4 * k), R.range(0, 0.05), SIM.PF.BIG)
		for i in int(MATH.jround(14.0 * k)) + 4:
			var sd: int = R.sign_r()
			ps.spawn(SIM.P.DUST, sx + sd * R.range(0, 8), -R.range(0, 3), sd * R.range(40, 160), -R.range(2, 20), R.range(0.5, 1), DUST if R.chance(0.5) else DUST2, R.range(1.5, 3.2))
		for i in int(MATH.jround(3.0 * k)) + 1:
			ps.spawn(SIM.P.SMOKE, sx + R.range(-6, 6), -R.range(2, 12), R.range(-20, 20), -R.range(15, 45), R.range(1, 1.6), DUST, R.range(4, 6) * k + 2, R.range(0.02, 0.12), SIM.PF.BIG)
		if s.get("main", false):
			for i in 3:
				ps.spawn(SIM.P.STAR, sx + R.range(-5, 5), -R.range(10, sH * 0.9), 0, -3, R.range(0.25, 0.5), S[7], R.range(1, 2.2), R.range(0.1, 0.4))
			for i in 14:
				ps.spawn(SIM.P.GRIT, R.range(-60, 60), -R.range(110, 125), R.range(-15, 15), R.range(10, 60), R.range(1.2, 1.8), R.pick([S[5], S[4], S[3]]), 2 if R.chance(0.35) else 1, R.range(0.25, 0.9))

	func crumble(s: Dictionary, u0: float, u1: float) -> void:
		var g := gap(s)
		var lean: float = s.lean
		var tp := tip(s)
		var sx: float = s.x
		var sH: float = s.H
		var sw: float = s.w
		for half in [-1, 1]:
			var u := (u0 + u1) / 2.0
			var hw := (sw / 2.0) * MATH.pow(1.0 - u, 0.85)
			var x: float = sx + lean * u + half * (g / 2.0 + hw * 0.45 + tp * u)
			var y := -u * sH
			if hw < 0.8 and half > 0:
				continue
			rock({ kind = SIM.B.CHUNK, x = x, y = y, vx = half * R.range(8, 40) + lean * 0.6, vy = -R.range(0, 50), g = 1, drag = 0.3, bounce = 0.3, life = minf(R.range(1.1, 1.6), SELF.META.duration - 0.15 - t), a = R.range(0, MATH.TAU), va = R.range(-8, 8), s = MATH.clamp(hw * 0.62, 1.6, 4.8) })
			for i in 3:
				ps.spawn(SIM.P.GRIT, x + R.range(-2, 2), y + R.range(-2, 2), half * R.range(5, 45), -R.range(10, 70), R.range(0.9, 1.6), R.pick([S[6], S[5], S[4], S[3]]), 2 if R.chance(0.35) else 1)
		if R.chance(0.5):
			ps.spawn(SIM.P.DUST, sx + lean * u1 + R.range(-4, 4), -u1 * sH, R.sign_r() * R.range(15, 45), R.range(20, 60), R.range(0.35, 0.6), DUST, R.range(2, 3.5))

	func draw_shard(p, s: Dictionary) -> void:
		var g := grown(s)
		if g <= 0.0:
			return
		var sx: float = s.x
		var sH: float = s.H
		var sw: float = s.w
		var lean: float = s.lean
		var at: float = s.at
		var split: float = s.split
		if t < split:
			var white: bool = t - at < 0.04 or t > split - 0.045
			var crack := MATH.smooth(CRACK + (0.0 if s.get("main", false) else 0.05), split - 0.03, t)
			var swp: float = (t - at) * 0.9 - 0.15
			var glint: float = -1.0
			if swp > 0.0 and fmod(swp, 1.2) < 0.55:
				glint = fmod(swp, 1.2) / 0.55
			LIB.draw_spike(p, sx, 0, sH * g, sw, lean * minf(1.0, g), s.look, S, { white = white, glint = glint, cracks = s.cracks, crack = crack, heat = MATH.smooth(CRACK, split, t), glowRamp = G })
			return
		var top := top_at(s)
		var gp := gap(s)
		var tp := tip(s)
		var sink: float = MATH.smooth(split + FALL, split + FALL + SINK, t) * sH * (s.cut + 0.06)
		if sink >= sH * (s.cut + 0.05):
			return
		for half in [-1, 1]:
			LIB.draw_spike(p, sx + half * gp / 2.0, sink, sH, sw, lean + half * tp, s.look, S, { half = half, clip = top, floor = 0, cracks = s.cracks, crack = 1, heat = 1.0 - MATH.smooth(split, split + 0.45, t), glowRamp = G })

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		if t < UP:
			var L := open()
			for c in cracks:
				if R.chance(0.35 * f):
					var idx := mini(int(c.size()) - 1, int(floor(R.range(0, L) * c.size())))
					var q: Array = c[idx]
					ps.spawn(SIM.P.GRIT, q[0], -1, R.range(-20, 20), -R.range(30, 110), R.range(0.5, 1), R.pick([S[5], S[4]]), 1)
					if R.chance(0.25):
						ps.spawn(SIM.P.DUST, q[0], -1, R.range(-15, 15), -R.range(4, 14), R.range(0.3, 0.6), DUST2, R.range(1.5, 3))
			if t > 0.12 and R.chance(0.2 * f):
				ps.spawn(SIM.P.DUST, R.sign_r() * R.range(10, 16), -R.range(1, 4), R.sign_r() * R.range(10, 30), -R.range(4, 12), R.range(0.4, 0.7), DUST2, R.range(2, 3.5))
		for s in spikes:
			var sx: float = s.x
			var sH: float = s.H
			var sw: float = s.w
			var lean: float = s.lean
			var at: float = s.at
			var split: float = s.split
			if not s.up and t >= at:
				s.up = true
				erupt(s)
			if not s.split0 and t >= split:
				s.split0 = true
				lights.add(sx, -sH * 0.5, 30, COLOR.WHITE, 0.3, 0.08)
				ps.spawn(SIM.P.STAR, sx + lean * 0.5, -sH * 0.55, 0, -2, 0.3, S[7], 2.5)
			if t >= split:
				var top := top_at(s)
				while s.top - top > 0.045 or (top <= s.cut + 1e-6 and s.top > s.cut + 1e-6):
					var u1: float = s.top
					var u0 := maxf(top, s.top - 0.11)
					crumble(s, u0, u1)
					s.top = u0
					if u0 <= s.cut + 1e-6:
						break
			if t < split and t > CRACK and R.chance(0.12 * f):
				var u: float = R.range(0.1, 0.7)
				ps.spawn(SIM.P.GRIT, sx + lean * u + R.range(-2, 2), -u * sH, R.range(-15, 15), -R.range(0, 20), R.range(0.6, 1.1), R.pick([S[5], S[4]]), 1)
				if R.chance(0.3):
					ps.spawn(SIM.P.DUST, sx + lean * u, -u * sH, R.range(-10, 10), -R.range(2, 8), R.range(0.4, 0.7), DUST, R.range(1.5, 2.5))
			if s.up and t < split and t > at + 0.2 and R.chance(0.05 * f):
				var u: float = R.range(0.2, 0.8)
				var sd: int = R.sign_r()
				ps.spawn(SIM.P.GRIT, sx + lean * u + sd * (sw / 2.0) * (1.0 - u), -u * sH, sd * R.range(10, 30), -R.range(0, 15), R.range(0.7, 1.2), R.pick([S[6], S[5]]), 1)
			if s.get("main", false) and s.up and t < split and t > at + 0.25 and R.chance(0.03 * f):
				ps.spawn(SIM.P.STAR, sx + R.range(-4, 2), -R.range(8, sH * 0.85), 0, -2, R.range(0.25, 0.45), S[7] if R.chance(0.5) else G[3], R.range(0.8, 2))
			if t > split + FALL and t < split + FALL + SINK * 0.8 and R.chance(0.15 * f):
				ps.spawn(SIM.P.DUST, sx + R.range(-sw / 2.0, sw / 2.0), -R.range(0, 2), R.sign_r() * R.range(20, 60), -R.range(0, 5), R.range(0.4, 0.7), DUST2, R.range(1.5, 3))
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 2:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(8, 35), -R.range(2, 14), R.range(0.3, 0.6), DUST2, R.range(1.3, 2.6))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var L := open()
		var hk := heat()
		var fade := 1.0 - MATH.smooth(SELF.META.duration - 1.1, SELF.META.duration - 0.3, t)
		for c in cracks:
			var m := maxi(2, int(ceil(c.size() * L)))
			for k in range(1, m):
				var p0: Array = c[k - 1]
				var p1: Array = c[k]
				p.line(p0[0], p0[1] + 1, p1[0], p1[1] + 1, S[0], fade)
				var col: int
				if hk > 0.65:
					col = G[4]
				elif hk > 0.35:
					col = G[3]
				elif hk > 0.12:
					col = G[2]
				elif hk > 0.03:
					col = G[1]
				else:
					col = S[1]
				p.line(p0[0], p0[1], p1[0], p1[1], col, fade)
				if k % 2 == 0:
					p.glow(p1[0], p1[1], 6, G[2], 0.3 * hk)
		if hk > 0.0:
			p.glow(0, -3, 26, G[2], 0.35 * hk)
		ps.draw(p, "back")
		for s in spikes:
			if s.back:
				draw_shard(p, s)

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < UP + 0.02:
			var k := MATH.smooth(0.06, UP, t)
			var hm := 8.0 * k
			var jx := MATH.sin(t * 95.0) * 0.8 * k
			if hm > 0.6:
				p.shade(-16, -hm - 1, 16, 1, func(x: float, y: float, out) -> void:
					var dx := (x - jx) / 15.0
					var dy := y / hm
					var d := dx * dx + dy * dy
					if y > 0.5 or d > 1.18:
						return
					if d > 1.0:
						out.c = S[0]
					elif dy < -0.72:
						out.c = S[6]
					elif dx < -0.3:
						out.c = S[5]
					elif dx > 0.35:
						out.c = S[3]
					else:
						out.c = S[4])
		if t >= UP:
			var sink := MATH.smooth(SPLIT + FALL, SPLIT + FALL + SINK, t) * 7.0
			var a := 1.0 - MATH.smooth(SPLIT + FALL, SPLIT + FALL + SINK, t)
			for sl in slabs:
				var g := MATH.ease("outBack", MATH.clamp((t - UP) / 0.1), 2.0)
				if a > 0.0:
					LIB.draw_rock(p, sl.x, -1.5 + sink, sl.s * minf(1.0, g), sl.a * g, sl.pts, S, a, t - UP < 0.04)
		for s in spikes:
			if not s.back:
				draw_shard(p, s)
		var m0: Dictionary = spikes[2]
		var leak := MATH.smooth(CRACK, SPLIT, t) * (1.0 - MATH.smooth(SPLIT, SPLIT + 0.5, t))
		if leak > 0.0:
			p.glow_line(m0.x, -4, m0.x + m0.lean * 0.6, -float(m0.H) * 0.6, 20, G[2], 0.22 * leak)
		for b in bits.list:
			LIB.draw_rock(p, b.x, b.y, b.s, b.a, b.pts, S, minf(1.0, b.life / 0.4))
		ps.draw(p, "front")
		var m: Dictionary = spikes[2]
		var e := t - float(m.at)
		if e > 0.0 and e < 0.2:
			var g := MATH.ease("outBack", MATH.clamp(e / RISE), 2.2)
			SIM.sparkle(p, m.x + m.lean, -float(m.H) * g, 10.0 * (1.0 - e / 0.2), S[7], G[3], 0.5)
			p.glow_line(m.x, 0, m.x + m.lean, -float(m.H) * g, 10, G[3], 0.3 * (1.0 - e / 0.2))
		lights.draw(p)
