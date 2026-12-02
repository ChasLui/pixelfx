const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Hammer smash",
	desc = "A hammer drops in front in a wedge of motion: a white slam with rays, a dome of force, a dent with cracks, rocks thrown up that bounce and settle, and dust.",
	tags = ["melee", "smash", "hammer", "heavy", "ground", "shockwave", "debris", "combat", "directional", "one-shot"],
	size = Vector2i(208, 112),
	origin = Vector2i(80, 92),
	duration = 2.0,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#141834", "#242c5c", "#38479a", "#5a72d0", "#8fa8f0", "#c4d4ff", "#eef3ff", "#ffffff"],
		stone = "#4a3f69",
		seed = 9,
	},
}

const REST_ := { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "hammer", two = true, sa = 0.62 }
const TOP := { crouch = 0, fx = 3, fy = -41, bx = 9, by = -21, ffx = 8, fbx = -5, weapon = "hammer", two = true, sa = -2.1, x = -3, lean = -3, ffy = -8, toeB = true }
const SLAM := { crouch = 7, fx = 14, fy = -19, bx = 9, by = -21, ffx = 11, fbx = -10, weapon = "hammer", two = true, sa = 0.62, x = -1, lean = 6 }

const ACT := {
	target = { x = 66 },
	poses = [
		[-0.72, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "hammer", two = true, sa = 0.62, x = -3 }],
		[-0.44, { crouch = 5, fx = 16, fy = -28, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "hammer", two = true, sa = -0.9, x = -3, lean = -1 }],
		[-0.2, TOP],
		[-0.03, { crouch = 0, fx = 3, fy = -41, bx = 9, by = -21, ffx = 8, fbx = -5, weapon = "hammer", two = true, sa = -2.1, x = -3, lean = -3, ffy = -8, toeB = true, y = -2 }],
		[0.06, { crouch = -1, fx = 13, fy = -41, bx = 9, by = -21, ffx = 11, fbx = -7, weapon = "hammer", two = true, sa = -1.2, x = 0, y = -3, lean = 2, ffy = -8, ghost = 1 }, "snap"],
		[0.11, { crouch = 3, fx = 19, fy = -30, bx = 9, by = -21, ffx = 13, fbx = -7, weapon = "hammer", two = true, sa = -0.15, x = 0, y = -1, lean = 5, ghost = 1 }, "snap"],
		[0.15, SLAM, "snap"],
		[0.62, { crouch = 6, fx = 14, fy = -19, bx = 9, by = -21, ffx = 11, fbx = -10, weapon = "hammer", two = true, sa = 0.62, x = -1, lean = 5 }],
		[1.02, { crouch = 5, fx = 14, fy = -24, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "hammer", two = true, sa = 0.3, x = -2, lean = 2 }],
		[1.4, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "hammer", two = true, sa = 0.62, x = -3 }],
	],
	hits = [{ t = 0.15, stop = 0.2, shake = 0.34, amp = 3, push = 3, straw = 26, y = -8 }],
	dust = [{ t = 0.15, x = 10, n = 8 }, { t = 0.15, x = -12, n = 5, dir = -1 }],
}

const DROP := 0.15

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/hammer-smash.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const HW := 13.0

	var PAL: Array
	var n := 0
	var R
	var st: Dictionary
	var ps
	var bits
	var chips
	var lights
	var A: Dictionary
	var U1 := 0.0
	var X := 0.0
	var Rm := 0.0
	var lines: Array
	var rays: Array
	var t := 0.0
	var hit := false
	var SOOT: int
	var HOT: Array

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		n = PAL.size()
		R = RNG.Rng.new(o.seed)
		st = LIB.stone(o.stone)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0 })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		chips = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		SOOT = C.hex("#0d0a12")
		HOT = [C.hex("#fff3a6"), C.hex("#ffc23d"), C.hex("#ff8a2a"), C.hex("#c9281f")]
		A = LIB.swing({ cx = 5.0, cy = -25.0, R = 32.0, sy = 1.0, rot = 0.0, a0 = -2.25, dir = 1.0 })
		U1 = 0.0
		while LIB.on_swing(A, A.R, U1)[1] < -0.5 and U1 < 4.0:
			U1 += 0.005
		X = LIB.on_swing(A, A.R - HW / 2.0, U1)[0]
		Rm = A.R - HW / 2.0
		lines = LIB.cracks(R, X, 5, 24.0, 6.0, 0.0)
		rays = []
		for i in 7:
			var d: float = [-0.95, -0.6, -0.3, -0.05, 0.22, 0.5, 0.85][i]
			rays.append({ a = -PI / 2.0 + d + R.range(-0.06, 0.06), L = (34.0 if i == 3 else (26.0 if (i == 2 or i == 4) else (18.0 if (i == 1 or i == 5) else 12.0))) * R.range(0.9, 1.1) })

	func _head(tt: float) -> float:
		var x: float = M.clamp((tt + 0.03) / (SELF.DROP + 0.03))
		return 0.28 * x + 0.72 * x * x

	func _wedge(p) -> void:
		var h: float = _head(t)
		var U: float = U1 * h
		var after: float = M.smooth(SELF.DROP, SELF.DROP + 0.07, t)
		var lag_u: float = maxf(0.0, U - (0.3 + 1.05 * h))
		var T: float = lag_u + (U - lag_u) * after * 0.8
		if U - T < 0.03 or after >= 1.0:
			return
		var ln: float = (U - T) * Rm
		LIB.smear(p, A, T, U, HW + 1.0, func(u: float, r: float, out, _a: float) -> void:
			var lead: float = (U - u) * Rm
			var f: float = lead / ln
			var w: float = HW * (1.0 if lead < 3.0 else M.pow(1.0 - (lead - 3.0) / maxf(1.0, ln - 3.0), 0.85)) * (1.0 - after * 0.5)
			var off: float = (r - Rm) / (w / 2.0 + 0.01)
			if w < 0.6 or absf(off) > 1.0:
				return
			var ci: int = 0 if lead < 2.0 else int(M.jround(1.0 + f * 3.4 + absf(off) * 1.4 - (1.0 if off > 0.55 else 0.0) + after * 3.0))
			if ci > n - 3:
				return
			out.c = PAL[n - 1 - maxi(0, ci)])
		if after < 0.6:
			for cfg in [[-HW / 2.0 - 2.0, 3.0, 26.0], [-HW / 2.0 - 5.0, 9.0, 16.0], [HW / 2.0 + 2.0, 2.0, 30.0], [HW / 2.0 + 5.0, 8.0, 18.0], [-1.0, ln + 2.0, 14.0], [3.0, ln + 4.0, 9.0]]:
				var r: float = Rm + cfg[0]
				var d: float = cfg[1]
				while d < cfg[1] + cfg[2] * (1.0 - after):
					var u2: float = U - d / r
					var k: float = (d - cfg[1]) / cfg[2]
					if u2 < 0.0:
						break
					var xy: Array = LIB.on_swing(A, r, u2)
					p.dot(xy[0], xy[1], PAL[6] if k < 0.25 else (PAL[5] if k < 0.6 else PAL[4]), (1.0 - k) * (1.0 - after))
					d += 0.5
		var hx: Array = LIB.on_swing(A, Rm, U)
		p.glow(hx[0], hx[1], 34.0, PAL[4], 0.5 * (1.0 - M.smooth(SELF.DROP - 0.03, SELF.DROP, t)))

	func update(dt: float) -> void:
		t += dt
		if not hit and t >= SELF.DROP:
			hit = true
			lights.add(X, -5.0, 16.0, C.WHITE, 0.35, 0.08)
			lights.add(X, -10.0, 64.0, PAL[4], 0.42, 0.6)
			for i in 15:
				var s: int = R.sign_r()
				bits.add({ kind = SIM.B.CHUNK, x = X + s * R.range(0.0, 5.0), y = -2.0, vx = s * R.range(20.0, 105.0), vy = -R.range(110.0, 300.0), g = 1.0, drag = 0.35, bounce = 0.38, life = R.range(1.25, 1.65), a = R.range(0.0, M.TAU), va = R.range(-16.0, 16.0), s = R.pick([1, 1, 2, 2, 3]) })
			for i in 11:
				var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
				var sp: float = R.range(90.0, 230.0)
				chips.add({ kind = SIM.B.SHARD, x = X + R.range(-4.0, 4.0), y = -2.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 0.9, drag = 0.5, bounce = 0.35, life = R.range(0.9, 1.5), s = 1.0 })
			for i in 40:
				var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
				var sp: float = R.range(50.0, 210.0)
				ps.spawn(SIM.P.GRIT, X + R.range(-4.0, 4.0), -1.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.9, 1.5), R.pick([st.light, st.body, st.body, st.shade]), 2.0 if R.chance(0.4) else 1.0)
			for i in 14:
				var s: int = -1 if i % 2 else 1
				var sp: float = R.range(120.0, 260.0)
				ps.spawn(SIM.P.MOTE, X + s * 6.0, -R.range(1.0, 4.0), s * sp, -R.range(0.0, 30.0), R.range(0.18, 0.34), PAL[6] if R.chance(0.5) else PAL[5], 0.8, R.range(0.02, 0.05))
			for i in 24:
				var a: float = -PI / 2.0 + R.range(-1.4, 1.4)
				var sp: float = R.range(150.0, 380.0)
				ps.spawn(SIM.P.SPARK, X + M.cos(a) * 6.0, -2.0 + M.sin(a) * 4.0, M.cos(a) * sp, M.sin(a) * sp - 30.0, R.range(0.12, 0.42), 0, 1.0, R.range(0.035, 0.08))
			for i in 20:
				var s: int = -1 if i % 2 else 1
				ps.spawn(SIM.P.SMOKE, X + s * R.range(2.0, 10.0), -R.range(2.0, 7.0), s * R.range(40.0, 125.0), -R.range(2.0, 14.0), R.range(0.95, 1.5), st.dust, R.range(6.0, 9.0), R.range(0.02, 0.08), SIM.PF.BIG)
			for i in 7:
				ps.spawn(SIM.P.SMOKE, X + R.range(-6.0, 6.0), -R.range(3.0, 9.0), R.range(-20.0, 20.0), -R.range(30.0, 80.0), R.range(1.0, 1.4), st.dust, R.range(5.0, 7.5), R.range(0.04, 0.14), SIM.PF.BIG)
			for i in 8:
				ps.spawn(SIM.P.DUST, X + R.range(-6.0, 6.0), -R.range(1.0, 4.0), R.range(-70.0, 70.0), -R.range(8.0, 30.0), R.range(0.35, 0.7), st.dust, R.range(2.0, 3.5))
		bits.update(dt)
		chips.update(dt)
		if hit and t > SELF.DROP + 0.4 and t < SELF.DROP + 1.2 and R.chance(0.08):
			var b = null
			if bits.list.is_empty():
				R.next()
			else:
				b = R.pick(bits.list)
			if b != null and b.get("rest", false):
				ps.spawn(SIM.P.STAR, b.x + R.range(-1.0, 1.0), b.y - 1.5 - b.s, 0.0, -2.0, R.range(0.25, 0.45), HOT[0] if R.chance(0.5) else C.WHITE, R.range(0.6, 1.6))
		for b in bits.list:
			if b.get("rest", false) and not b.get("dusted", false):
				b.dusted = true
				for i in 3:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(8.0, 35.0), -R.range(2.0, 14.0), R.range(0.3, 0.6), st.dust, R.range(1.3, 2.6))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		var q: float = t - SELF.DROP
		if q >= 0.0:
			var fade: float = 1.0 - M.smooth(1.3, 1.7, q)
			for x in range(-11, 12):
				var u: float = x / 10.0
				var d: int = 0 if absf(x) > 10.0 else int(M.jround(3.2 * (1.0 - u * u) + (RNG.rand(x, 4) - 0.5) * 0.8))
				for y in d:
					p.dot(X + x, y, SOOT if y == 0 else st.dark, fade)
				if d > 0:
					p.dot(X + x, d, st.light if absf(x) < 7.0 else st.body, fade)
				if absf(x) >= 8.0:
					p.dot(X + x, -1.0, st.body if absf(x) >= 10.0 else st.light, fade)
				if absf(x) == 9.0 and RNG.rand(x, 7) < 0.7:
					p.dot(X + x, -2.0, st.body, fade)
			var k: float = q / 0.5
			if k < 1.0:
				SIM.band(p, X, 0.5, 6.0 + 50.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 2.0 * (1.0 - k)), 1.15 - k, [st.body, PAL[3], PAL[5], PAL[7]], func(g: float) -> bool: return M.sin(g) < 0.0)
		ps.draw(p, "back")

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var q: float = t - SELF.DROP
		_wedge(p)
		if q >= 0.0:
			var fade: float = 1.0 - M.smooth(1.3, 1.7, q)
			for c in lines:
				var reach: float = 30.0 * M.ease("outCubic", M.clamp((q - c.at * 0.06) / 0.08)) * (0.3 if c.fork else 1.0)
				if reach > 0.0:
					LIB.along(c.pts, reach, func(x0: float, y0: float, x1: float, y1: float, _d: float) -> void:
						if q >= 0.12:
							p.line(x0, y0 + 3.0, x1, y1 + 3.0, st.shade, fade)
						p.line(x0, y0 + 2.0, x1, y1 + 2.0, C.WHITE if q < 0.05 else (PAL[5] if q < 0.12 else SOOT), fade))
			var k: float = q / 0.5
			if k < 1.0:
				SIM.band(p, X, 0.5, 6.0 + 50.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 2.0 * (1.0 - k)), 1.15 - k, [st.body, PAL[3], PAL[5], PAL[7]], func(g: float) -> bool: return M.sin(g) >= 0.0)
			var d: float = (q - 0.045) / 0.4
			if d >= 0.0 and d < 1.0:
				var r: float = 12.0 + 30.0 * M.ease("outCubic", d)
				var th: float = maxf(1.0, 3.6 * M.pow(1.0 - d, 0.8))
				var a: float = 1.0 if d < 0.6 else (1.0 - d) / 0.4
				p.shade(X - r - 1.0, -r - 1.0, X + r + 1.0, 0.0, func(x: float, y: float, out) -> void:
					var e: float = r - sqrt((x - X) * (x - X) + y * y)
					if e < 0.0 or e > th or y > -0.5:
						return
					var v: float = e / th
					if d < 0.1:
						out.c = C.WHITE if v < 0.6 else PAL[6]
					elif v < 0.34:
						out.c = C.WHITE if d < 0.45 else PAL[6]
					elif v < 0.67:
						out.c = PAL[5]
					else:
						out.c = PAL[4]
					out.a = a)
				for i in 7:
					var g: float = -PI * (0.08 + (i / 6.0) * 0.84)
					p.glow(X + M.cos(g) * r, M.sin(g) * r, 14.0, PAL[4], 0.36 * (1.0 - d))
			if q < 0.2:
				for ry in rays:
					var d1: float = ry.L * M.ease("outCubic", minf(1.0, q / 0.05))
					var d0: float = ry.L * M.smooth(0.04, 0.2, q)
					var ca: float = M.cos(ry.a)
					var sa: float = M.sin(ry.a)
					if d1 - d0 < 1.0:
						continue
					p.line(X + ca * (2.0 + d0), -1.0 + sa * (2.0 + d0), X + ca * d1, -1.0 + sa * d1, func(u: float, _v: float) -> int: return C.WHITE if u < 0.5 else (PAL[6] if u < 0.8 else PAL[5]))
					p.glow_line(X + ca * d0, -1.0 + sa * d0, X + ca * d1, -1.0 + sa * d1, 4.0, PAL[5], 0.18 * (1.0 - q / 0.2))
			if q < 0.07:
				var hot: bool = q < 0.035
				var rx: float = 16.0 if hot else 12.0
				var ry2: float = 3.0 if hot else 2.0
				p.ellipse(X, 0.0, rx + 2.0, ry2 + 1.0, PAL[6] if hot else PAL[5])
				p.ellipse(X, 0.0, rx, ry2, C.WHITE if hot else PAL[7])
			if q < 0.2:
				var pop := M.exp(-q / 0.05)
				p.glow(X, -5.0, 26.0, PAL[5], 0.3 * pop)
			p.glow(X, -1.0, 16.0, HOT[2], 0.28 * M.exp(-q / 0.35))
		for b in bits.list:
			LIB.rock(p, b, st)
		for b in chips.list:
			var k2: float = b.life / b.max
			var c: int = HOT[0] if k2 > 0.7 else (HOT[1] if k2 > 0.45 else (HOT[2] if k2 > 0.25 else HOT[3]))
			p.dot(b.x, b.y, c, minf(1.0, k2 * 4.0))
			if not b.rest:
				p.dot(b.x - b.vx * 0.012, b.y - b.vy * 0.012, HOT[3], minf(1.0, k2 * 4.0))
			p.glow(b.x, b.y, 4.0, c, 0.35 * k2)
		ps.draw(p, "front")
		lights.draw(p)
