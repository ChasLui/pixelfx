const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Heavy cleave",
	desc = "A glint over the head, then a thick ember arc accelerates over the top into the floor: a white slam, glowing cracks, dust rolling both ways, grit and rising embers.",
	tags = ["melee", "slash", "cleave", "axe", "heavy", "ground", "fire", "combat", "directional", "one-shot"],
	size = Vector2i(208, 116),
	origin = Vector2i(68, 96),
	duration = 1.9,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#2a0c10", "#5c1414", "#a3241a", "#e0481c", "#ff8a2a", "#ffc23d", "#fff0a0", "#ffffff"],
		stone = "#4a3f69",
		seed = 5,
	},
}

const REST_ := { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "greatsword", two = true, sa = -1 }
const OVER := { crouch = 2, fx = 1, fy = -42, bx = 9, by = -21, ffx = 8, fbx = -7, weapon = "greatsword", two = true, sa = -2.45, x = -4, lean = -2 }
const FLOOR := { crouch = 7, fx = 17, fy = -21, bx = 9, by = -21, ffx = 11, fbx = -10, weapon = "greatsword", two = true, sa = 0.72, x = 0, lean = 6, toeB = true }

const ACT := {
	target = { x = 66 },
	poses = [
		[-0.42, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "greatsword", two = true, sa = -1, x = -4 }],
		[-0.3, { crouch = 4, fx = 13, fy = -29, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "greatsword", two = true, sa = -1.3, x = -3 }],
		[-0.12, { crouch = 4, fx = 1, fy = -42, bx = 9, by = -21, ffx = 8, fbx = -7, weapon = "greatsword", two = true, sa = -2.45, x = -4, lean = -2 }],
		[0.2, { crouch = 3, fx = 1, fy = -42, bx = 9, by = -21, ffx = 8, fbx = -7, weapon = "greatsword", two = true, sa = -2.45, x = -4, lean = -2 }],
		[0.27, { crouch = 0, fx = 11, fy = -42, bx = 9, by = -21, ffx = 10, fbx = -7, weapon = "greatsword", two = true, sa = -1.45, x = -1, y = -2, lean = 2, ghost = 1 }, "snap"],
		[0.31, { crouch = 3, fx = 18, fy = -33, bx = 9, by = -21, ffx = 12, fbx = -7, weapon = "greatsword", two = true, sa = -0.45, x = 0, y = -1, lean = 4, ghost = 1 }, "snap"],
		[0.335, FLOOR, "snap"],
		[0.85, { crouch = 6, fx = 17, fy = -21, bx = 9, by = -21, ffx = 11, fbx = -10, weapon = "greatsword", two = true, sa = 0.72, x = 0, lean = 5, toeB = true }],
		[1.3, { crouch = 4, fx = 15, fy = -23, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "greatsword", two = true, sa = 0.1, x = -2, lean = 2 }],
		[1.7, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "greatsword", two = true, sa = -1, x = -4 }],
	],
	hits = [{ t = 0.335, stop = 0.2, shake = 0.34, amp = 3, push = 3.2, straw = 28, y = -8 }],
	dust = [{ t = 0.335, x = 18, n = 8, dir = 1 }, { t = 0.335, x = -12, n = 5, dir = -1 }],
}

const RAISE := 0.2
const SWING := 0.135
const HIT := RAISE + SWING
const HOLD := 0.05
const TRAIL := 0.22

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/heavy-cleave.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var n := 0
	var R
	var st: Dictionary
	var ps
	var bits
	var lights
	var A: Dictionary
	var E: Dictionary
	var U1 := 0.0
	var X := 0.0
	var GLINT: Array
	var lines: Array
	var spikes: Array
	var shards: Array
	var t := 0.0
	var hit := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		n = PAL.size()
		R = RNG.Rng.new(o.seed)
		st = LIB.stone(o.stone)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [PAL[6], PAL[5], PAL[4], PAL[3]] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		A = LIB.swing({ cx = 3.0, cy = -22.0, R = 37.0, sy = 0.88, rot = 0.32, a0 = -2.45, dir = 1.0 })
		U1 = 0.0
		while LIB.on_swing(A, A.R, U1)[1] < -0.5 and U1 < 4.0:
			U1 += 0.005
		E = A.duplicate()
		E.R = A.R * 0.76
		X = LIB.on_swing(A, A.R - 2.0, U1)[0]
		GLINT = LIB.on_swing(A, A.R - 3.0, 0.0)
		lines = LIB.cracks(R, X, 4, 40.0, 7.0, 0.4)
		spikes = []
		var spike_angles := [-PI, -2.7, -2.15, -1.62, -1.05, -0.45, 0.0]
		for i in 7:
			spikes.append({ a = spike_angles[i] + R.range(-0.08, 0.08), len = (20.0 if (i == 0 or i == 6) else (15.0 if i == 3 else 9.0)) + R.range(0.0, 4.0), w = 1.6 + R.range(0.0, 0.6) })
		shards = []
		for a in [-2.5, -1.9, -1.2, -0.6]:
			shards.append({ a = a + R.range(-0.15, 0.15), r = 8.0 + R.range(0.0, 3.0), v = R.range(80.0, 130.0), arc = R.range(0.35, 0.6) })

	func _head(tt: float) -> float:
		return M.ease("inQuad", M.clamp((tt - SELF.RAISE) / SELF.SWING))

	func _passed_at(f: float) -> float:
		return SELF.RAISE + SELF.SWING * sqrt(M.clamp(f))

	func _arc(p, s: Dictionary, w0: float, lag: float, rim: bool) -> void:
		var tt: float = t - lag
		var U: float = U1 * _head(tt)
		var T: float = U1 * M.smooth(SELF.HIT + SELF.HOLD, SELF.HIT + SELF.HOLD + SELF.TRAIL, tt)
		if U < 0.02 or T >= U - 0.02:
			return
		var gone: float = M.smooth(SELF.HIT + SELF.HOLD, SELF.HIT + SELF.HOLD + SELF.TRAIL, tt)
		var shrink: float = 1.0 - 0.75 * gone
		LIB.smear(p, s, T, U, w0, func(u: float, r: float, out, _a: float) -> void:
			var age: float = maxf(0.0, tt - _passed_at(u / U1))
			var v: float = (u - T) / (U - T)
			var w: float = w0 * shrink * M.pow(M.sin(PI * M.pow(v, 2.2)), 0.6)
			if w < 0.4:
				return
			var q: float = (s.R - r) / w
			if q < 0.0 or q > 1.0:
				return
			var ci: int = 0 if (rim and q < 0.22 and age < 0.12) else int(M.jround(q * (n - 1) * 0.62 + age * 7.0 + maxf(0.0, tt - SELF.HIT) * 10.0 - v * 0.8 + (0.7 if rim else 1.7)))
			out.c = PAL[n - 1 - int(M.clamp(float(ci), 0.0, float(n - 1)))]
			out.a = minf(1.0, v / 0.35) * (1.2 - gone))
		if rim:
			LIB.glow_along(p, s, s.R - w0 * 0.4, T, U, 7.0 + w0 * 0.5, PAL[4], func(u: float) -> float:
				return 0.26 * M.exp(-maxf(0.0, tt - _passed_at(u / U1)) / 0.2) * ((u - T) / (U - T)))

	func update(dt: float) -> void:
		t += dt
		if t < SELF.RAISE - 0.04 and R.chance(0.35):
			var a: float = R.range(0.0, M.TAU)
			var D: float = R.range(14.0, 26.0)
			var T: float = R.range(0.14, 0.2)
			var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, GLINT[0] + M.cos(a) * D, GLINT[1] + M.sin(a) * D, -M.cos(a) * v, -M.sin(a) * v, T, PAL[5] if R.chance(0.5) else PAL[4])
		if t > SELF.RAISE and t < SELF.HIT and R.chance(0.7):
			var u: float = U1 * _head(t) * R.range(0.6, 1.0)
			var xy: Array = LIB.on_swing(A, A.R - R.range(0.0, 6.0), u)
			ps.spawn(SIM.P.EMBER, xy[0], xy[1], R.range(-20.0, 20.0), R.range(-40.0, -10.0), R.range(0.5, 1.1), PAL[4], R.range(1.0, 2.0))
		if not hit and t >= SELF.HIT:
			hit = true
			lights.add(X, -6.0, 26.0, C.WHITE, 0.9, 0.1)
			lights.add(X, -12.0, 64.0, PAL[4], 0.5, 0.8)
			for i in 26:
				var a: float = -PI / 2.0 + R.range(-1.2, 1.35)
				var sp: float = R.range(140.0, 360.0)
				ps.spawn(SIM.P.SPARK, X, -1.0, M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.15, 0.5))
			for i in 20:
				var s: int = -1 if i % 2 else 1
				ps.spawn(SIM.P.SMOKE, X + s * R.range(0.0, 8.0), -R.range(2.0, 6.0), s * R.range(45.0, 135.0), -R.range(2.0, 12.0), R.range(1.0, 1.45), st.dust, R.range(5.0, 8.5), R.range(0.0, 0.07), SIM.PF.BIG)
			for i in 4:
				ps.spawn(SIM.P.SMOKE, X + R.range(-4.0, 4.0), -R.range(3.0, 8.0), R.range(-15.0, 15.0), -R.range(40.0, 90.0), R.range(1.0, 1.45), st.dust, R.range(4.0, 6.5), R.range(0.02, 0.1), SIM.PF.BIG)
			for i in 8:
				ps.spawn(SIM.P.DUST, X + R.range(-4.0, 4.0), -R.range(1.0, 4.0), R.range(-60.0, 60.0), -R.range(8.0, 30.0), R.range(0.35, 0.7), st.dust, R.range(2.0, 3.5))
			for i in 44:
				var a: float = -PI / 2.0 + R.range(-0.7, 1.0)
				var sp: float = R.range(60.0, 230.0)
				ps.spawn(SIM.P.GRIT, X + R.range(-3.0, 3.0), -1.0, M.cos(a) * sp, M.sin(a) * sp, R.range(1.0, 1.5), R.pick([st.light, st.body, st.body, st.shade]), 2.0 if R.chance(0.35) else 1.0)
			for i in 6:
				bits.add({ kind = SIM.B.CHUNK, x = X + R.range(-3.0, 3.0), y = -2.0, vx = R.range(-50.0, 110.0), vy = -R.range(120.0, 260.0), g = 1.0, drag = 0.4, bounce = 0.3, life = R.range(1.15, 1.5), a = R.range(0.0, M.TAU), va = R.range(-14.0, 14.0), s = R.int_r(1.0, 2.0) })
			for i in 16:
				ps.spawn(SIM.P.EMBER, X + R.range(-8.0, 8.0), -R.range(1.0, 6.0), R.range(-50.0, 60.0), -R.range(30.0, 110.0), R.range(0.7, 1.5), PAL[4], R.range(1.0, 2.0))
		if hit and t < SELF.HIT + 0.6 and R.chance(0.12):
			var c: Dictionary = R.pick(lines)
			var pt: Array = R.pick(c.pts)
			ps.spawn(SIM.P.EMBER, pt[0], pt[1] - 1.0, R.range(-12.0, 12.0), -R.range(20.0, 50.0), R.range(0.5, 0.9), PAL[4], 1.0)
		bits.update(dt)
		for b in bits.list:
			if b.get("rest", false) and not b.get("dusted", false):
				b.dusted = true
				for i in 2:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(8.0, 30.0), -R.range(2.0, 12.0), R.range(0.3, 0.6), st.dust, R.range(1.3, 2.4))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		var q: float = t - SELF.HIT
		if q >= 0.0:
			var fade: float = 1.0 - M.smooth(1.0, 1.5, q)
			for y in range(0, 3):
				for x in range(-9, 10):
					var d: float = sqrt(((x + 0.5) / 9.0) * ((x + 0.5) / 9.0) + ((y + 0.5) / 3.5) * ((y + 0.5) / 3.5))
					if d > 1.0:
						continue
					var T: float = M.pow(M.clamp(1.0 - q / 0.8), 1.4) * (1.2 - d) - RNG.rand(x, y, 3) * 0.3
					if T > 0.08:
						p.dot(X + x, y, PAL[int(M.clamp(M.jround(T * 9.0), 1.0, 7.0))], fade)
					else:
						p.dot(X + x, y, st.dark if d < 0.5 else st.shade, (1.0 if d < 0.9 - RNG.rand(x, y, 9) * 0.3 else 1.0 - d) * fade)
			var k: float = q / 0.45
			if k < 1.0:
				SIM.band(p, X, 0.5, 6.0 + 46.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, PAL[4], PAL[6]], func(g: float) -> bool: return M.sin(g) < 0.0)
		ps.draw(p, "back")

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var q: float = t - SELF.HIT
		if t < SELF.RAISE + 0.03:
			var g: float = M.ease("outBack", M.clamp(t / 0.1)) * (1.0 + 0.15 * M.sin(t * 60.0)) * ((1.0 - (t - SELF.RAISE) / 0.03) if t > SELF.RAISE else 1.0)
			SIM.sparkle(p, GLINT[0], GLINT[1], 1.0 + 7.0 * g, PAL[6], PAL[4], 0.5)
			p.glow(GLINT[0], GLINT[1], 22.0, PAL[4], 0.3 * g)
		if q >= 0.0:
			var heat: float = M.pow(M.clamp(1.0 - q / 1.2), 1.2)
			var fade: float = 1.0 - M.smooth(1.15, 1.5, q)
			for c in lines:
				var reach: float = 40.0 * M.ease("outCubic", M.clamp((q - c.at * 0.1) / 0.13)) * (0.3 if c.fork else 1.0)
				if reach <= 0.0:
					continue
				LIB.along(c.pts, reach, func(x0: float, y0: float, x1: float, y1: float, d: float) -> void:
					var h: float = heat * (1.0 - d / 46.0) - (0.12 if c.fork else 0.0)
					var col: int
					if h > 0.72:
						col = C.WHITE
					elif h > 0.08:
						col = PAL[int(M.clamp(M.jround(h * 8.0), 1.0, 6.0))]
					else:
						col = st.dark
					if y1 > 0.5:
						p.line(x0 + 1.0, y0, x1 + 1.0, y1, st.dark, fade)
					p.line(x0, y0, x1, y1, col, fade)
					if h > 0.25 and int(d) % 6 < 2:
						p.glow(x1, y1, 6.0, PAL[4], 0.2 * h * fade))
			if heat > 0.0:
				p.glow(X, -2.0, 34.0, PAL[4], 0.32 * heat * fade)
			var k: float = q / 0.45
			if k < 1.0:
				SIM.band(p, X, 0.5, 6.0 + 46.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, PAL[4], PAL[6]], func(g: float) -> bool: return M.sin(g) >= 0.0)
		_arc(p, E, 5.0, 0.02, false)
		_arc(p, A, 16.0, 0.0, true)
		var tail: float = U1 * M.smooth(SELF.HIT + SELF.HOLD, SELF.HIT + SELF.HOLD + SELF.TRAIL, t)
		var th: float = 0.8 * (1.0 - M.clamp((t - SELF.HIT - SELF.HOLD) / (SELF.TRAIL + 0.25)))
		if tail > 0.02 and th > 0.0:
			LIB.trace(p, A, A.R - 0.5, 0.0, tail, PAL[3], func(u: float) -> float:
				return th * (0.4 + 0.6 * u / U1))
		if t > SELF.RAISE and t < SELF.HIT + 0.05:
			var xy: Array = LIB.on_swing(A, A.R - 5.0, U1 * _head(t))
			p.glow(xy[0], xy[1], 40.0, PAL[4], 0.5)
		if q >= 0.0 and q < 0.035:
			LIB.star(p, X, -1.0, spikes, 1.0, 1.0, C.WHITE, PAL[6], PAL[7], PAL[5])
		elif q >= 0.035 and q < 0.07:
			LIB.star(p, X, -1.0, spikes, 1.25, 0.55, PAL[7], PAL[6], PAL[6], PAL[4])
		if q >= 0.05 and q < 0.16:
			var k2: float = (q - 0.05) / 0.11
			for s in shards:
				LIB.sliver(p, X, -1.0, s.a, s.r + s.v * (q - 0.05), s.arc * (1.0 - 0.4 * k2), PAL[6] if k2 < 0.4 else (PAL[5] if k2 < 0.7 else PAL[4]), 1.0 - k2)
		if q >= 0.0 and q < 0.2:
			var pop := M.exp(-q / 0.05)
			p.glow(X, -6.0, 30.0, PAL[5], 0.8 * pop)
			p.glow(X, -2.0, 10.0, C.WHITE, 0.7 * pop)
		for b in bits.list:
			LIB.rock(p, b, st)
		ps.draw(p, "front")
		lights.draw(p)
