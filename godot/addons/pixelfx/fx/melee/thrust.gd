const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Thrust",
	desc = "A piercing stab: a bundle of streaks shoots out from the hand to a point, a long four-point star flares at the tip with a pierce ring, sparks and speed lines.",
	tags = ["melee", "thrust", "stab", "spear", "rapier", "pierce", "combat", "directional", "one-shot"],
	size = Vector2i(196, 76),
	origin = Vector2i(34, 62),
	duration = 0.75,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#2a1608", "#6b3c10", "#b8701a", "#f0b42e", "#ffe27a", "#fff6cf", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		reach = 66,
		seed = 4,
	},
}

const STANCE := { crouch = 3, fx = 12, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, weapon = "sword", x = -14, sa = -0.3 }
const BACK := { crouch = 5, fx = -3, fy = -19, bx = 8, by = -30, ffx = 10, fbx = -8, weapon = "sword", x = -14, sa = -0.05, lean = -3, armsFront = true }
const LUNGE := { crouch = 6, fx = 23, fy = -20, bx = -8, by = -24, ffx = 15, fbx = -11, weapon = "sword", x = -14, sa = 0, lean = 6, toeB = true }

const ACT := {
	target = { x = 80 },
	poses = [
		[-0.46, STANCE],
		[-0.24, BACK],
		[-0.05, { crouch = 6, fx = -5, fy = -19, bx = 8, by = -30, ffx = 10, fbx = -8, weapon = "sword", x = -14, sa = -0.05, lean = -3, armsFront = true }],
		[0, { crouch = 6, fx = 23, fy = -20, bx = -8, by = -24, ffx = 15, fbx = -11, weapon = "sword", x = -14, sa = 0, lean = 6, toeB = true, ghost = 1 }, "snap"],
		[0.07, LUNGE, "snap"],
		[0.3, { crouch = 5, fx = 23, fy = -20, bx = -8, by = -24, ffx = 15, fbx = -11, weapon = "sword", x = -14, sa = 0, lean = 5, toeB = true }],
		[0.7, STANCE],
	],
	hits = [{ t = 0.07, stop = 0.12, shake = 0.14, amp = 2, push = 2.8, straw = 16, y = -26 }],
	dust = [{ t = 0, x = -24, n = 6, dir = -1 }, { t = 0.07, x = 1, n = 6, dir = 1 }],
}

const OUT := 0.07
const HOLD := 0.06
const PULL := 0.2

static func long_star(p, x: float, y: float, L: float, k: float, ramp: Array) -> void:
	if L < 1.0:
		return
	var arms := [[1.0, 0.0, L], [-1.0, 0.0, L * 0.7], [0.0, -1.0, L * 0.42], [0.0, 1.0, L * 0.42]]
	for arm in arms:
		var dx: float = arm[0]
		var dy: float = arm[1]
		var ln: float = arm[2]
		var d := 1.0
		while d <= ln:
			var u: float = d / ln
			var col: int = C.WHITE if u < 0.3 else (ramp[5] if u < 0.65 else ramp[4])
			p.dot(x + dx * d, y + dy * d, col, 1.0 if u < 0.7 else 1.0 - (u - 0.7) / 0.35)
			if u < 0.25 and ln > 6.0:
				p.dot(x + dx * d - dy, y + dy * d + dx, ramp[5])
				p.dot(x + dx * d + dy, y + dy * d - dx, ramp[5])
			d += 0.5
	for diag in [[1.0, 1.0], [1.0, -1.0], [-1.0, 1.0], [-1.0, -1.0]]:
		var d2 := 1.0
		var maxd: float = minf(3.0, L * 0.14)
		while d2 <= maxd:
			p.px(x + diag[0] * d2, y + diag[1] * d2, ramp[5] if d2 < 2.0 else ramp[4])
			d2 += 1.0
	p.px(x, y, C.WHITE)
	p.glow(x, y, 6.0 + L * 1.3, ramp[4], 0.35 * k)
	p.glow(x, y, 3.0 + L * 0.4, C.WHITE, 0.3 * k)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/thrust.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var Rg
	var ps
	var lights
	var REACH := 0.0
	var HX := 9.0
	var HY := -20.0
	var TX := 0.0
	var TY := 0.0
	var streaks: Array
	var lines: Array
	var t := 0.0
	var struck := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		REACH = o.reach
		TX = HX + REACH
		TY = HY
		streaks = []
		for off in [-7.0, -4.0, -2.0, 0.0, 2.0, 4.0, 7.0]:
			streaks.append({
				off = off,
				x0 = HX + 1.0 + Rg.range(0.0, 5.0) + absf(off) * 0.6,
				t0 = Rg.range(0.0, 0.02) + absf(off) * 0.003,
				w = 2.0 if off == 0.0 else 1.0,
				hot = off == 0.0,
				len = Rg.range(0.75, 1.0),
			})
		lines = []

	func update(dt: float) -> void:
		t += dt
		if t < SELF.OUT + 0.08 and Rg.chance(0.5):
			var s: int = Rg.sign_r()
			lines.append({ x = HX + Rg.range(0.0, REACH * 0.6), y = HY + s * Rg.range(7.0, 17.0), l = Rg.range(18.0, 42.0), v = Rg.range(200.0, 340.0), t = t })
		var i := lines.size() - 1
		while i >= 0:
			if t - lines[i].t > 0.24:
				lines.remove_at(i)
			i -= 1
		for l in lines:
			l.x += l.v * dt
		if not struck and t >= SELF.OUT:
			struck = true
			lights.add(TX, TY, 44.0, PAL[4], 0.45, 0.3)
			lights.add(TX, TY, 14.0, C.WHITE, 0.6, 0.06)
			for j in 12:
				var a: float = Rg.range(-0.55, 0.45)
				var sp: float = Rg.range(150.0, 330.0)
				ps.spawn(SIM.P.SPARK, TX, TY, M.cos(a) * sp, M.sin(a) * sp - 30.0, Rg.range(0.12, 0.35))
			for j in 10:
				var a: float = Rg.range(-0.9, 0.9) + (PI if Rg.chance(0.3) else 0.0)
				var sp: float = Rg.range(40.0, 120.0)
				ps.spawn(SIM.P.MOTE, TX + Rg.range(-6.0, 2.0), TY + Rg.range(-2.0, 2.0), M.cos(a) * sp, M.sin(a) * sp, Rg.range(0.25, 0.5), PAL[5] if Rg.chance(0.5) else PAL[4], 0.6)
			for j in 4:
				ps.spawn(SIM.P.STAR, TX + Rg.range(-10.0, 8.0), TY + Rg.range(-9.0, 9.0), 0.0, -3.0, Rg.range(0.2, 0.4), PAL[5] if Rg.chance(0.5) else C.WHITE, Rg.range(1.0, 2.0), Rg.range(0.06, 0.2))
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		if t < 0.05:
			SIM.sparkle(p, HX + 2.0, HY, 5.0 * (1.0 - t / 0.05) + 1.0, PAL[5], PAL[3], 0.4)
		for l in lines:
			var k: float = (t - l.t) / 0.24
			var d := 0.0
			while d < l.l * (1.0 - k * 0.6):
				p.dot(l.x - d, l.y, C.WHITE if d < 3.0 else (PAL[5] if d < l.l * 0.4 else PAL[3]), (1.0 - d / l.l) * (1.0 - k))
				d += 1.0
		var pull: float = M.smooth(SELF.OUT + SELF.HOLD, SELF.OUT + SELF.HOLD + SELF.PULL, t)
		for s in streaks:
			var u: float = M.clamp((t - s.t0) / SELF.OUT)
			var head: float = M.ease("outExpo", u)
			if u <= 0.0 or pull >= 1.0:
				continue
			var y0: float = HY + s.off
			var end_: float = s.x0 + (TX - s.x0) * s.len
			var x1: float = s.x0 + (end_ - s.x0) * head
			var xa: float = s.x0 + (end_ - s.x0) * maxf(pull, head * 0.35 * (1.0 - s.len) * 3.0)
			var denom: float = TX - s.x0
			var x: float = xa
			while x <= x1:
				var v: float = (x - xa) / maxf(1.0, x1 - xa)
				var col: int
				if v > 0.88:
					col = C.WHITE
				elif s.hot:
					col = PAL[6] if v > 0.35 else PAL[5]
				elif v > 0.55:
					col = PAL[5]
				elif v > 0.25:
					col = PAL[4]
				else:
					col = PAL[3]
				var y_at: float = y0 + (TY - y0) * M.clamp((x - s.x0) / denom) * 0.85
				p.dot(x, y_at, col, v / 0.12 if v < 0.12 else 1.0)
				if s.w > 1.0 and v > 0.1:
					p.dot(x, y_at + 1.0, PAL[5] if v > 0.6 else PAL[3], v / 0.2 if v < 0.2 else 1.0)
				x += 0.5
		if t < SELF.OUT + SELF.HOLD + SELF.PULL:
			p.glow_line(HX + (TX - HX) * pull, HY, HX + (TX - HX) * M.ease("outExpo", M.clamp(t / SELF.OUT)), TY, 6.0, PAL[4], 0.22 * (1.0 - pull))
		var q: float = t - SELF.OUT
		if q >= 0.0 and q < 0.4:
			var g: float = M.ease("outBack", M.clamp(q / 0.04), 2.4) * (1.0 - M.smooth(0.08, 0.4, q)) * (1.0 + 0.12 * M.sin(q * 70.0))
			SELF.long_star(p, TX, TY, 24.0 * g, 1.0 - q / 0.4, PAL)
		if q >= 0.0 and q < 0.2:
			var k: float = q / 0.2
			var rx: float = 2.0 + 7.0 * M.ease("outCubic", k)
			var ry: float = 4.0 + 12.0 * M.ease("outCubic", k)
			var a := 0.0
			while a < M.TAU:
				p.dot(TX + 4.0 + 10.0 * k + M.cos(a) * rx, TY + M.sin(a) * ry, C.WHITE if k < 0.3 else PAL[5], 1.15 - k)
				a += 0.05
		ps.draw(p)
		lights.draw(p)
