const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Spear sweep",
	desc = "A wide low sweep at shin height: a long flat crescent swings from behind the legs round the front, and the wind of it kicks a wake of dust and grit along the floor.",
	tags = ["melee", "sweep", "spear", "polearm", "low", "aoe", "ground", "dust", "combat", "one-shot"],
	size = Vector2i(216, 84),
	origin = Vector2i(104, 70),
	duration = 1.5,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#0f2a2a", "#18504a", "#22806e", "#3fb894", "#8fe6c0", "#dcfff0", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		stone = "#4a3f69",
		seed = 10,
	},
}

const REST_ := { crouch = 3, fx = 11, fy = -21, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "spear", sa = -1.42 }
const COCK := { crouch = 6, fx = 15, fy = -17, bx = 7, by = -16, ffx = 9, fbx = -8, weapon = "spear", sa = 0.05, two = true, yaw = 2.5, lean = 2 }
const OUT_ := { crouch = 6, fx = 20, fy = -15, bx = 7, by = -16, ffx = 12, fbx = -10, weapon = "spear", sa = 0.04, two = true, x = 2, lean = 6, toeB = true }

const ACT := {
	target = { x = 62 },
	poses = [
		[-0.56, REST_],
		[-0.34, { crouch = 4, fx = 14, fy = -22, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "spear", sa = -0.7, two = true }],
		[-0.14, COCK],
		[-0.02, { crouch = 7, fx = 15, fy = -17, bx = 7, by = -16, ffx = 9, fbx = -8, weapon = "spear", sa = 0.05, two = true, yaw = 2.7, lean = 2 }],
		[0.045, { crouch = 6, fx = 20, fy = -15, bx = 7, by = -16, ffx = 12, fbx = -10, weapon = "spear", sa = 0.04, two = true, x = 1, lean = 6, toeB = true, yaw = 1.3, ghost = 1 }, "snap"],
		[0.09, { crouch = 6, fx = 20, fy = -15, bx = 7, by = -16, ffx = 12, fbx = -10, weapon = "spear", sa = 0.04, two = true, x = 2, lean = 6, toeB = true, ghost = 1 }, "snap"],
		[0.14, OUT_, "snap"],
		[0.62, { crouch = 5, fx = 20, fy = -15, bx = 7, by = -16, ffx = 12, fbx = -10, weapon = "spear", sa = 0.04, two = true, x = 2, lean = 5, toeB = true }],
		[1.12, { crouch = 4, fx = 14, fy = -22, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "spear", sa = -0.7, two = true }],
		[1.5, REST_],
	],
	hits = [{ t = 0.1, stop = 0.12, shake = 0.18, amp = 2, push = 2.6, straw = 18, y = -12 }],
	dust = [{ t = 0.09, x = 14, n = 6, dir = 1 }, { t = 0.09, x = -10, n = 5, dir = -1 }],
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/spear-sweep.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var st: Dictionary
	var Rg
	var ps
	var lights
	var A: Dictionary
	var end: Dictionary
	var t := 0.0
	var last_u := 0.0
	var done := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		Rg = RNG.Rng.new(o.seed)
		st = LIB.stone(o.stone)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		A = LIB.swing({ cx = 2.0, cy = -12.0, R = 50.0, sy = 0.2, k = 0.19, rot = -0.04, a0 = PI + 0.55, dir = -1.0, span = PI + 0.35, W = 19.0, t0 = 0.0, sweep = 0.13, hold = 0.05, trail = 0.3, ramp = PAL })
		end = LIB.slash_end(A)

	func update(dt: float) -> void:
		t += dt
		var U: float = A.span * M.ease("outExpo", M.clamp(t / A.sweep))
		var u := last_u
		while u < U:
			var tr := LIB.travel(A, u)
			var near: bool = M.sin(tr.a) >= 0.0
			var fy: float = -1.0 if near else -3.0
			var sp: float = Rg.range(30.0, 90.0)
			ps.spawn(SIM.P.SMOKE, tr.x, fy - Rg.range(0.0, 2.0), tr.dx * sp, -Rg.range(4.0, 16.0), Rg.range(0.7, 1.15), st.dust, Rg.range(3.0, 5.5), Rg.range(0.0, 0.05))
			if Rg.chance(0.6):
				ps.spawn(SIM.P.GRIT, tr.x, fy, tr.dx * Rg.range(40.0, 120.0) + Rg.range(-20.0, 20.0), -Rg.range(40.0, 130.0), Rg.range(0.6, 1.0), Rg.pick([st.light, st.body, st.shade]), 2.0 if Rg.chance(0.3) else 1.0)
			if Rg.chance(0.35):
				ps.spawn(SIM.P.MOTE, tr.x, tr.y, tr.dx * Rg.range(40.0, 100.0), tr.dy * 40.0 - Rg.range(5.0, 20.0), Rg.range(0.2, 0.4), PAL[4] if Rg.chance(0.5) else PAL[5], 0.6, 0.0, 0 if near else SIM.PF.BACK)
			u += 0.09
		last_u = U
		if not done and t >= A.sweep:
			done = true
			lights.add(end.x, end.y - 4.0, 50.0, PAL[3], 0.5, 0.35)
			for i in 8:
				var a: float = M.atan2(end.dy, end.dx) + Rg.range(-0.5, 0.3)
				var sp2: float = Rg.range(120.0, 260.0)
				ps.spawn(SIM.P.SPARK, end.x, end.y, M.cos(a) * sp2, M.sin(a) * sp2 - 40.0, Rg.range(0.12, 0.3))
			for i in 6:
				ps.spawn(SIM.P.SMOKE, end.x + Rg.range(-6.0, 4.0), -Rg.range(1.0, 4.0), Rg.range(30.0, 90.0), -Rg.range(4.0, 14.0), Rg.range(0.9, 1.25), st.dust, Rg.range(4.5, 7.0), Rg.range(0.0, 0.08), SIM.PF.BIG)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		LIB.slash(p, A, t, -1)
		ps.draw(p, "back")

	func draw(p, _tt: float, _o: Dictionary) -> void:
		LIB.slash(p, A, t, 1)
		var g: float = t - A.sweep * 0.6
		if g > 0.0 and g < 0.24:
			SIM.sparkle(p, end.x, end.y, 9.0 * M.ease("outBack", minf(1.0, g / 0.05)) * (1.0 - g / 0.24), PAL[5], PAL[3], 0.55)
		if t < A.sweep + 0.12:
			var xy: Array = LIB.on_swing(A, A.R - 5.0, A.span * M.ease("outExpo", M.clamp(t / A.sweep)))
			p.glow(xy[0], xy[1], 36.0, PAL[3], 0.45 * (1.0 - t / (A.sweep + 0.12)))
		ps.draw(p, "front")
		lights.draw(p)
