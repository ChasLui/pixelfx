const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Dagger flurry",
	desc = "A flurry of small quick crescents at every angle in front of the fighter, each with a flick of sparks, finished by one big cut that glints and bursts.",
	tags = ["melee", "slash", "dagger", "combo", "flurry", "fast", "combat", "directional", "one-shot"],
	size = Vector2i(148, 104),
	origin = Vector2i(36, 86),
	duration = 0.95,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#1b1630", "#3a2f63", "#6150a3", "#9480d8", "#c7b8f5", "#efe9ff", "#ffffff"],
		sparks = ["#ffffff", "#efe9ff", "#c7b8f5", "#9480d8"],
		seed = 12,
	},
}

const BASE := { crouch = 4, fx = 12, fy = -24, bx = 9, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -0.5, sb = -0.9, lean = 3 }

const ACT := {
	target = { x = 60 },
	poses = [
		[-0.4, { crouch = 4, fx = 12, fy = -24, bx = 9, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -0.5, sb = -0.9, lean = 3, x = -4 }],
		[-0.14, { crouch = 5, fx = 2, fy = -22, bx = 2, by = -26, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -1.2, sb = -1.5, lean = -2, x = -6 }],
		[-0.03, { crouch = 6, fx = 1, fy = -21, bx = 1, by = -25, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -1.2, sb = -1.5, lean = -3, x = -6 }],
		[0, { crouch = 4, fx = 20, fy = -31, bx = 4, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -0.5, sb = -1, lean = 3, x = 2, ghost = 1 }, "snap"],
		[0.055, { crouch = 4, fx = 1, fy = -23, bx = 21, by = -23, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -1, sb = 0.5, lean = 3, x = 3 }, "snap"],
		[0.11, { crouch = 4, fx = 18, fy = -36, bx = 4, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -1, sb = -1, lean = 3, x = 4 }, "snap"],
		[0.165, { crouch = 4, fx = 1, fy = -23, bx = 22, by = -31, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -1, sb = -0.6, lean = 3, x = 5 }, "snap"],
		[0.22, { crouch = 4, fx = 20, fy = -22, bx = 4, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = 0.2, sb = -1, lean = 3, x = 5 }, "snap"],
		[0.275, { crouch = 4, fx = 1, fy = -23, bx = 21, by = -27, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -1, sb = 0.05, lean = 3, x = 6 }, "snap"],
		[0.33, { crouch = 5, fx = -1, fy = -33, bx = 2, by = -23, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -2.5, sb = -1.2, lean = -3, x = 4 }, "snap"],
		[0.37, { crouch = 4, fx = 16, fy = -34, bx = -7, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -1, sb = -2.4, lean = 2, x = 7, ghost = 1 }, "snap"],
		[0.43, { crouch = 6, fx = 22, fy = -23, bx = -9, by = -24, ffx = 13, fbx = -10, weapon = "dagger", offWeapon = "dagger", sa = 0.15, sb = -2.6, lean = 6, x = 9, toeB = true }, "snap"],
		[0.68, { crouch = 5, fx = 21, fy = -22, bx = -8, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = 0.2, sb = -2.6, lean = 5, x = 9 }],
		[1.05, { crouch = 4, fx = 12, fy = -24, bx = 9, by = -24, ffx = 11, fbx = -9, weapon = "dagger", offWeapon = "dagger", sa = -0.5, sb = -0.9, lean = 3, x = -4 }],
	],
	hits = [
		{ t = 0.05, stop = 0.015, push = 0.5, straw = 3, flash = 0.02 },
		{ t = 0.105, stop = 0.015, push = -0.3, straw = 3, flash = 0.02 },
		{ t = 0.16, stop = 0.015, push = 0.5, straw = 3, flash = 0.02 },
		{ t = 0.215, stop = 0.015, push = -0.3, straw = 3, flash = 0.02 },
		{ t = 0.27, stop = 0.015, push = 0.5, straw = 3, flash = 0.02 },
		{ t = 0.325, stop = 0.015, push = -0.3, straw = 3, flash = 0.02 },
		{ t = 0.42, stop = 0.12, shake = 0.18, amp = 2, push = 2.6, straw = 16 },
	],
	dust = [{ t = 0.43, x = 20, n = 7, dir = 1 }, { t = 0, x = -6, n = 3, dir = -1 }],
}

const EVERY := 0.055
const CUTS := [[21.0, -27.0, -0.5, 1.0], [33.0, -16.0, 0.9, -1.0], [26.0, -38.0, 2.4, 1.0], [37.0, -30.0, -1.8, -1.0], [19.0, -17.0, 0.2, 1.0], [30.0, -24.0, 1.4, -1.0]]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/dagger-flurry.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var Rg
	var ps
	var lights
	var all: Array
	var ends: Array
	var done: Array
	var slivers: Array
	var big: Dictionary
	var t := 0.0

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		var small := []
		for i in SELF.CUTS.size():
			var q: Array = SELF.CUTS[i]
			small.append(LIB.swing({
				cx = q[0], cy = q[1],
				R = Rg.range(12.0, 15.0), sy = Rg.range(0.55, 0.75), rot = q[2],
				a0 = Rg.range(-2.8, -2.2), dir = q[3], span = Rg.range(2.3, 2.8), W = Rg.range(5.2, 6.4),
				t0 = i * SELF.EVERY, sweep = 0.035, hold = 0.03, trail = 0.13, ramp = PAL,
			}))
		big = LIB.swing({ cx = 24.0, cy = -26.0, R = 30.0, sy = 0.36, k = 0.24, rot = 0.12, a0 = 3.0, dir = -1.0, span = 2.85, W = 11.0, t0 = small.size() * SELF.EVERY + 0.04, sweep = 0.055, hold = 0.06, trail = 0.24, ramp = PAL })
		all = small + [big]
		ends = []
		for s in all:
			ends.append(LIB.slash_end(s))
		done = []
		for i in all.size():
			done.append(false)
		slivers = []
		for a in [-2.6, -1.5, -0.4, 0.7]:
			slivers.append({ a = a + Rg.range(-0.2, 0.2), r = Rg.range(4.0, 7.0), v = Rg.range(70.0, 110.0), arc = Rg.range(0.4, 0.7) })

	func update(dt: float) -> void:
		t += dt
		for i in all.size():
			var s: Dictionary = all[i]
			if done[i] or t < s.t0 + s.sweep:
				continue
			done[i] = true
			var e: Dictionary = ends[i]
			var last: bool = i == all.size() - 1
			lights.add(e.x, e.y, 56.0 if last else 26.0, PAL[3], 0.6 if last else 0.4, 0.4 if last else 0.14)
			if last:
				lights.add(e.x, e.y, 16.0, C.WHITE, 0.7, 0.08)
			for k in 12 if last else 3:
				var a: float = M.atan2(e.dy, e.dx) + Rg.range(-0.5, 0.5)
				var sp: float = Rg.range(100.0, 340.0 if last else 220.0)
				ps.spawn(SIM.P.SPARK, e.x, e.y, M.cos(a) * sp, M.sin(a) * sp, Rg.range(0.1, 0.35 if last else 0.22))
			LIB.shavings(ps, Rg, s, 14 if last else 4, [PAL[4], PAL[5]])
			if last:
				for k in 5:
					ps.spawn(SIM.P.STAR, s.cx + Rg.range(-22.0, 22.0), s.cy + Rg.range(-14.0, 14.0), 0.0, -4.0, Rg.range(0.2, 0.45), PAL[5] if Rg.chance(0.5) else C.WHITE, Rg.range(1.0, 2.2), Rg.range(0.05, 0.25))
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		for s in all:
			LIB.slash(p, s, t)
		for i in all.size():
			var s: Dictionary = all[i]
			var e: Dictionary = ends[i]
			var g: float = t - s.t0 - s.sweep * 0.6
			var last: bool = i == all.size() - 1
			var life := 0.24 if last else 0.12
			if g > 0.0 and g < life:
				SIM.sparkle(p, e.x, e.y, (10.0 if last else 4.0) * M.ease("outBack", minf(1.0, g / 0.04)) * (1.0 - g / life), PAL[5], PAL[3], 0.6 if last else 0.35)
			var u: float = t - s.t0
			if u > 0.0 and u < s.sweep + 0.1:
				var s2: Dictionary = s.duplicate()
				s2.span = s.span * M.ease("outExpo", M.clamp(u / s.sweep))
				var h := LIB.slash_end(s2)
				p.glow(h.x, h.y, 40.0 if last else 22.0, PAL[3], (0.5 if last else 0.35) * (1.0 - u / (s.sweep + 0.1)))
		var q: float = t - big.t0 - big.sweep
		if q > 0.02 and q < 0.14:
			var k: float = (q - 0.02) / 0.12
			var e2: Dictionary = ends[ends.size() - 1]
			for s in slivers:
				LIB.sliver(p, e2.x, e2.y, s.a + M.atan2(e2.dy, e2.dx), s.r + s.v * (q - 0.02), s.arc * (1.0 - 0.4 * k), PAL[6] if k < 0.4 else (PAL[5] if k < 0.7 else PAL[4]), 1.0 - k)
		ps.draw(p)
		lights.draw(p)
