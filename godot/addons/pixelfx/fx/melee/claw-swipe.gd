const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Claw swipe",
	desc = "Three claw marks rake down one after another, white-hot, cooling through orange to red, then close up from both ends and leave a dotted scar, with hot flecks and drips.",
	tags = ["melee", "claw", "swipe", "beast", "scratch", "combat", "directional", "one-shot"],
	size = Vector2i(128, 96),
	origin = Vector2i(36, 84),
	duration = 0.9,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#2a0808", "#5c0f12", "#a51d1d", "#e2401f", "#ff8a2a", "#ffd166", "#fff3c4", "#ffffff"],
		sparks = ["#fff3c4", "#ffd166", "#ff8a2a", "#c42a1a"],
		seed = 8,
	},
}

const READY_ := { weapon = "claw", offWeapon = "claw", sa = -0.4, sb = -0.9, crouch = 5, lean = 3, fx = 14, fy = -21, bx = 8, by = -25, ffx = 9, fbx = -8 }
const HIGH := { weapon = "claw", offWeapon = "claw", sa = -1.4, sb = -0.3, crouch = 4, lean = -3, x = -6, fx = 3, fy = -41, bx = 7, by = -18, ffx = 10, fbx = -8 }

const ACT := {
	target = { x = 58 },
	poses = [
		[-0.46, { weapon = "claw", offWeapon = "claw", sa = -0.4, sb = -0.9, crouch = 5, lean = 3, x = -6, fx = 14, fy = -21, bx = 8, by = -25, ffx = 9, fbx = -8 }],
		[-0.2, HIGH],
		[-0.05, { weapon = "claw", offWeapon = "claw", sa = -1.4, sb = -0.3, crouch = 5, lean = -3, x = -6, fx = 3, fy = -41, bx = 7, by = -18, ffx = 10, fbx = -8 }],
		[0, { weapon = "claw", offWeapon = "claw", sa = -0.9, sb = -0.9, crouch = 3, lean = 4, x = 0, fx = 19, fy = -36, bx = -7, by = -24, ffx = 9, fbx = -8, ghost = 1 }, "snap"],
		[0.05, { weapon = "claw", offWeapon = "claw", sa = 0.5, sb = -0.9, crouch = 5, lean = 6, x = 2, fx = 23, fy = -24, bx = -7, by = -24, ffx = 13, fbx = -10, toeB = true }, "snap"],
		[0.1, { weapon = "claw", offWeapon = "claw", sa = 1.2, sb = -0.9, crouch = 7, lean = 7, x = 3, fx = 22, fy = -12, bx = -7, by = -24, ffx = 13, fbx = -10, toeB = true }, "snap"],
		[0.42, { weapon = "claw", offWeapon = "claw", sa = 1.1, sb = -0.9, crouch = 6, lean = 5, x = 3, fx = 21, fy = -13, bx = -6, by = -22, ffx = 13, fbx = -10 }],
		[0.9, { weapon = "claw", offWeapon = "claw", sa = -0.4, sb = -0.9, crouch = 5, lean = 3, x = -6, fx = 14, fy = -21, bx = 8, by = -25, ffx = 9, fbx = -8 }],
	],
	hits = [
		{ t = 0.04, stop = 0.03, push = 0.9, straw = 5, y = -30, flash = 0.03 },
		{ t = 0.08, stop = 0.03, push = 0.9, straw = 5, y = -26, flash = 0.03 },
		{ t = 0.12, stop = 0.08, shake = 0.14, amp = 2, push = 1.4, straw = 9, y = -18 },
	],
	dust = [{ t = 0.1, x = 12, n = 6, dir = 1 }],
}

const RAKE := 0.05
const STAGGER := 0.04
const CLOSE0 := 0.16
const CLOSE := 0.3

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/claw-swipe.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var Rg
	var ps
	var drips
	var lights
	var marks: Array
	var t := 0.0

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		drips = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		marks = []
		for i in 3:
			var s := LIB.through(31.0 + i * 8.0, -23.0 + i * 2.0, 1.84, 1.0, 40.0, 0.84 - i * 0.05, 0.5)
			marks.append({ s = s, t0 = i * SELF.STAGGER, W = 4.2 - i * 0.4, open = false, end = LIB.travel(s, s.span) })

	func update(dt: float) -> void:
		t += dt
		for m in marks:
			if not m.open and t >= m.t0 + SELF.RAKE * 0.7:
				m.open = true
				lights.add(m.end.x, m.end.y - 6.0, 34.0, PAL[4], 0.45, 0.3)
				for i in 7:
					var a: float = M.atan2(m.end.dy, m.end.dx) + Rg.range(-0.5, 0.5)
					var sp: float = Rg.range(110.0, 260.0)
					ps.spawn(SIM.P.SPARK, m.end.x, m.end.y, M.cos(a) * sp, M.sin(a) * sp, Rg.range(0.12, 0.32))
				for i in 5:
					var xy: Array = LIB.on_swing(m.s, m.s.R, m.s.span * Rg.range(0.15, 0.9))
					ps.spawn(SIM.P.MOTE, xy[0], xy[1], Rg.range(-60.0, -10.0), Rg.range(-30.0, 30.0), Rg.range(0.2, 0.4), PAL[5] if Rg.chance(0.5) else PAL[4], 0.5)
				for i in 2:
					var xy2: Array = LIB.on_swing(m.s, m.s.R - 1.0, m.s.span * Rg.range(0.35, 0.75))
					drips.add({ kind = SIM.B.DRIP, x = xy2[0], y = xy2[1], vx = Rg.range(-8.0, 8.0), vy = Rg.range(10.0, 40.0), g = 0.55, life = 1.2, c = PAL[3] })
		drips.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		for m in marks:
			var u: float = t - m.t0
			if u < 0.0:
				continue
			var S: float = m.s.span
			var head: float = S * M.ease("outExpo", M.clamp(u / SELF.RAKE))
			var c: float = M.smooth(SELF.CLOSE0, SELF.CLOSE0 + SELF.CLOSE, u)
			var lo: float = (S / 2.0) * c
			var hi: float = minf(head, S - (S / 2.0) * c)
			var heat: float = M.clamp(1.0 - (t - m.t0) / 0.42)
			var w0: float = m.W
			if hi - lo > 0.02:
				var n := PAL.size()
				var done_nat := false
				if not p._clipped:
					var nat = p._get_nat()
					if nat != null:
						var pp := PackedInt32Array()
						pp.resize(n)
						for pi in n:
							pp[pi] = int(PAL[pi])
						var pf := PackedFloat64Array([float(m.s.cx), float(m.s.cy), float(m.s.R), float(m.s.sy), float(m.s.rot), float(m.s.a0), float(m.s.dir), float(m.s.k), lo, hi, w0, S, head, c, heat])
						nat.melee_claw_smear(p.C, pp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, pf)
						done_nat = true
				if not done_nat:
					LIB.smear(p, m.s, lo, hi, w0, func(uu: float, r: float, out, _a: float) -> void:
						var v: float = uu / S
						var w: float = w0 * M.pow(M.sin(PI * v), 1.15) * (1.0 - 0.55 * c)
						var off: float = absf(r - (m.s.R - w0 / 2.0)) / (w / 2.0 + 0.01)
						if w < 0.5 or off > 1.0:
							return
						var ci := int(M.jround((1.0 - heat) * 5.2 + off * 1.6 + ((S - uu) / S if head < S else 0.0) * 0.5))
						out.c = PAL[n - 1 - int(M.clamp(float(ci), 0.0, float(n - 2)))], 0, 2.0)
				LIB.glow_along(p, m.s, m.s.R - w0 / 2.0, lo, hi, 11.0, PAL[4], 0.42 * heat * heat, 0, 0.2)
			var k: float = 0.8 * (1.0 - M.clamp((u - SELF.CLOSE0 - SELF.CLOSE * 0.5) / 0.4))
			if c > 0.05 and k > 0.0:
				LIB.trace(p, m.s, m.s.R - w0 / 2.0, 0.04 * S, lo, PAL[2], k)
				LIB.trace(p, m.s, m.s.R - w0 / 2.0, S - lo, 0.96 * S, PAL[2], k)
			var g: float = u - SELF.RAKE * 0.4
			if g > 0.0 and g < 0.16:
				SIM.sparkle(p, m.end.x, m.end.y, 5.0 * M.ease("outBack", minf(1.0, g / 0.04)) * (1.0 - g / 0.16), PAL[6], PAL[4], 0.4)
		drips.draw(p)
		ps.draw(p)
		lights.draw(p)
