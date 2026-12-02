const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Uppercut",
	desc = "A crescent rises from the floor past the face, and at the top a comic impact star bursts: bold outline, hot core, burst lines, twinkles and sparks.",
	tags = ["melee", "uppercut", "punch", "rising", "launcher", "comic", "combat", "directional", "one-shot"],
	size = Vector2i(132, 128),
	origin = Vector2i(48, 110),
	duration = 0.85,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#3a1408", "#7a2a10", "#c4501a", "#f08a2a", "#ffc94a", "#fff2a8", "#ffffff"],
		outline = "#2a0a08",
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		seed = 11,
	},
}

const FISTS := { crouch = 3, fx = 12, fy = -25, bx = 9, by = -27, ffx = 7, fbx = -7, lean = 1 }
const COIL := { crouch = 7, fx = 8, fy = -11, bx = 8, by = -27, ffx = 10, fbx = -9, lean = 3 }
const TOP := { crouch = -1, fx = 12, fy = -42, bx = -6, by = -21, ffx = 8, fbx = -3, x = 1, y = -11, lean = 2, ffy = -8, fby = -2, toeB = true, ghost = 1 }

const ACT := {
	target = { x = 44 },
	poses = [
		[-0.42, FISTS],
		[-0.16, COIL],
		[0, { crouch = 8, fx = 8, fy = -11, bx = 8, by = -27, ffx = 10, fbx = -9, lean = 3 }],
		[0.03, { crouch = 1, fx = 18, fy = -27, bx = -5, by = -23, ffx = 9, fbx = -7, y = -4, lean = 4, toeB = true, ghost = 1 }, "snap"],
		[0.076, TOP, "snap"],
		[0.3, { crouch = -1, fx = 12, fy = -42, bx = -6, by = -21, ffx = 8, fbx = -3, x = 1, y = -13, lean = 2, ffy = -8, fby = -2, toeB = true }],
		[0.56, { crouch = 2, fx = 13, fy = -31, bx = -6, by = -21, ffx = 7, fbx = -5, x = 1, y = 0, lean = 2, ffy = -6, fby = -5, toeB = true }, "in"],
		[0.6, { crouch = 7, fx = 12, fy = -14, bx = -6, by = -16, ffx = 10, fbx = -9, y = 0, lean = 3 }, "snap"],
		[0.98, FISTS],
	],
	hits = [{ t = 0.076, stop = 0.13, shake = 0.18, amp = 2, push = -2.6, straw = 18, y = -34 }],
	dust = [{ t = 0.03, x = 8, n = 6 }, { t = 0.6, x = 0, n = 6 }],
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/uppercut.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var INK: int
	var Rg
	var ps
	var lights
	var A: Dictionary
	var SX := 0.0
	var SY := 0.0
	var HIT := 0.0
	var spikes: Array
	var bursts: Array
	var t := 0.0
	var hit := false
	var kicked := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		INK = C.hex(o.outline)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		A = LIB.swing({ cx = 8.0, cy = -25.0, R = 27.0, sy = 1.0, rot = 0.0, a0 = 1.08, dir = -1.0, span = 2.5, W = 13.0, t0 = 0.02, sweep = 0.07, hold = 0.05, trail = 0.22, ramp = PAL })
		var top: Dictionary = LIB.slash_end(A)
		SX = top.x + 3.0
		SY = top.y - 5.0
		HIT = A.t0 + A.sweep * 0.8
		spikes = []
		for i in 10:
			spikes.append({ a = (i / 10.0) * M.TAU + Rg.range(-0.12, 0.12) - PI / 2.0, len = (7.0 if i % 2 else 13.0) + Rg.range(0.0, 4.0), w = 2.2 if i % 2 else 3.0 })
		bursts = []
		for i in 8:
			bursts.append({ a = (i / 8.0) * M.TAU + 0.2 + Rg.range(-0.15, 0.15), r0 = Rg.range(15.0, 18.0), L = Rg.range(5.0, 9.0) })

	func update(dt: float) -> void:
		t += dt
		if not kicked:
			kicked = true
			for i in 4:
				ps.spawn(SIM.P.DUST, 18.0 + Rg.range(-4.0, 4.0), -1.0, Rg.range(-30.0, 30.0), -Rg.range(5.0, 20.0), Rg.range(0.3, 0.55), "#6a6080", Rg.range(1.5, 2.6))
		if not hit and t >= HIT:
			hit = true
			lights.add(SX, SY, 56.0, PAL[4], 0.6, 0.4)
			lights.add(SX, SY, 18.0, C.WHITE, 0.7, 0.08)
			for i in 16:
				var a: float = -PI / 2.0 + Rg.range(-1.6, 1.6)
				var sp: float = Rg.range(120.0, 320.0)
				ps.spawn(SIM.P.SPARK, SX, SY, M.cos(a) * sp, M.sin(a) * sp, Rg.range(0.15, 0.45))
			for i in 6:
				var a: float = Rg.range(0.0, M.TAU)
				var d: float = Rg.range(14.0, 24.0)
				ps.spawn(SIM.P.STAR, SX + M.cos(a) * d, SY + M.sin(a) * d, M.cos(a) * 20.0, M.sin(a) * 20.0 - 10.0, Rg.range(0.25, 0.5), PAL[5] if Rg.chance(0.5) else C.WHITE, Rg.range(1.4, 2.6), Rg.range(0.04, 0.18))
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		LIB.slash(p, A, t)
		var u: float = t - A.t0
		if u > 0.0 and u < 0.16:
			for cfg in [[A.cx + A.R + 7.0, -16.0, 18.0], [A.cx + A.R + 11.0, -30.0, 12.0], [A.cx - 4.0, -40.0, 10.0]]:
				var k: float = u / 0.16
				var y: float = cfg[1] - 30.0 * k
				var d := 0.0
				while d < cfg[2]:
					p.dot(cfg[0], y + d, C.WHITE if d < 3.0 else (PAL[5] if d < cfg[2] * 0.5 else PAL[3]), (1.0 - d / cfg[2]) * (1.0 - k))
					d += 1.0
		if u > 0.0 and u < A.sweep + 0.06:
			var xy: Array = LIB.on_swing(A, A.R - 5.0, A.span * M.ease("outExpo", M.clamp(u / A.sweep)))
			p.glow(xy[0], xy[1], 34.0, PAL[3], 0.45 * (1.0 - u / (A.sweep + 0.06)))
		var q: float = t - HIT
		if q >= 0.0 and q < 0.36:
			var pop: float = M.ease("outBack", M.clamp(q / 0.05), 2.6)
			var out: float = 1.0 - M.smooth(0.16, 0.36, q)
			var sc: float = pop * (0.35 + 0.65 * out)
			var turn: float = q * 1.2
			var sp := []
			for s in spikes:
				sp.append({ a = s.a + turn, len = s.len, w = s.w })
			if sc > 0.08:
				LIB.star(p, SX, SY, sp, sc * 1.12, 1.0, INK, INK, INK, INK)
				LIB.star(p, SX, SY, sp, sc, 1.0, C.WHITE if q < 0.05 else PAL[6], PAL[4], PAL[3], PAL[2])
			p.glow(SX, SY, 30.0, PAL[4], 0.45 * out)
		if q >= 0.02 and q < 0.24:
			var k: float = (q - 0.02) / 0.22
			var r: float = 7.0 + 17.0 * M.ease("outCubic", k)
			var th: float = maxf(1.0, 2.2 * (1.0 - k))
			var col: int = C.WHITE if k < 0.25 else (PAL[5] if k < 0.5 else (PAL[4] if k < 0.75 else PAL[3]))
			var a := 0.0
			while a < M.TAU:
				var o := 0.0
				while o < th:
					p.dot(SX + M.cos(a) * (r - o), SY + M.sin(a) * (r - o), col, 1.15 - k)
					o += 0.5
				a += 0.6 / r
		if q >= 0.02 and q < 0.2:
			var k: float = (q - 0.02) / 0.18
			for b in bursts:
				var r0: float = b.r0 + 10.0 * M.ease("outCubic", k)
				var ca: float = M.cos(b.a)
				var sa: float = M.sin(b.a)
				p.line(SX + ca * r0, SY + sa * r0, SX + ca * (r0 + b.L * (1.0 - k)), SY + sa * (r0 + b.L * (1.0 - k)), C.WHITE if k < 0.4 else PAL[5], 1.1 - k)
		ps.draw(p)
		lights.draw(p)
