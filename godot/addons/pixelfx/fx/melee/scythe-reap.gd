const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Scythe reap",
	desc = "A slow, huge dark crescent reaps round the front with a pale ghostly edge; it hangs, then tears away from the tail into curling wisps and cold vapour.",
	tags = ["melee", "scythe", "reap", "dark", "ghost", "death", "slash", "combat", "one-shot"],
	size = Vector2i(184, 116),
	origin = Vector2i(84, 98),
	duration = 2.1,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#07040c", "#140a22", "#24113a", "#3b1d58", "#5a3a82", "#7fd6c0", "#d8fff2", "#ffffff"],
		seed = 13,
	},
}

const REST_ := { crouch = 3, fx = 11, fy = -22, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "scythe", x = 2, sa = -1.5 }
const OUT_ := { crouch = 4, fx = 17, fy = -27, bx = 7, by = -16, ffx = 11, fbx = -8, weapon = "scythe", x = 2, sa = -0.45, two = true, lean = 4 }
const END := { crouch = 6, fx = 15, fy = -24, bx = 7, by = -16, ffx = 11, fbx = -10, weapon = "scythe", x = 0, sa = 0.3, two = true, lean = 4, yaw = 3.14, toeB = true }

const ACT := {
	target = { x = 66 },
	poses = [
		[-0.56, REST_],
		[-0.26, OUT_],
		[0.08, { crouch = 5, fx = 17, fy = -27, bx = 7, by = -16, ffx = 11, fbx = -8, weapon = "scythe", x = 2, sa = -0.45, two = true, lean = 4 }],
		[0.2, { crouch = 5, fx = 16, fy = -23, bx = 7, by = -16, ffx = 11, fbx = -8, weapon = "scythe", x = 2, sa = 0.1, two = true, lean = 3, yaw = 0.8, ghost = 1 }],
		[0.3, { crouch = 6, fx = 15, fy = -23, bx = 7, by = -16, ffx = 11, fbx = -8, weapon = "scythe", x = 1, sa = 0.2, two = true, lean = 3, yaw = 1.9, ghost = 1 }],
		[0.42, END],
		[0.92, { crouch = 5, fx = 15, fy = -24, bx = 7, by = -16, ffx = 11, fbx = -10, weapon = "scythe", x = 0, sa = 0.3, two = true, lean = 4, yaw = 3.14, toeB = true }],
		[1.3, { crouch = 4, fx = 11, fy = -22, bx = 7, by = -16, ffx = 7, fbx = -7, weapon = "scythe", x = 1, sa = -1.5, yaw = 1.4 }],
		[1.7, REST_],
	],
	hits = [{ t = 0.14, stop = 0.12, shake = 0.16, amp = 2, push = 2.4, straw = 20, skin = "shadow" }],
	dust = [{ t = 0.3, x = 2, n = 6 }],
}

const WIND := 0.08
const SWEEP := 0.34
const HANG := 0.14
const TEAR := 0.55
const T0 := WIND
const T1 := WIND + SWEEP
const T2 := T1 + HANG
const T3 := T2 + TEAR

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/scythe-reap.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const W := 21.0

	var PAL: Array
	var Rg
	var ps
	var lights
	var A: Dictionary
	var wisps: Array
	var t := 0.0
	var last_tear := 0.0

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, haze = PAL[5] })
		lights = SIM.Lights.new()
		A = LIB.swing({ cx = 8.0, cy = -33.0, R = 52.0, sy = 0.6, k = 0.1, rot = 0.08, a0 = -0.5, dir = 1.0, span = 3.5 })
		wisps = []

	func _head(tt: float) -> float:
		return M.ease("inOutSine", M.clamp((tt - SELF.T0) / SELF.SWEEP))

	func _tear() -> float:
		return M.smooth(SELF.T2, SELF.T3, t)

	func _add_wisp(x: float, y: float, far: bool) -> void:
		wisps.append({ x = x, y = y, vx = Rg.range(-12.0, 12.0), vy = -Rg.range(8.0, 26.0), life = Rg.range(0.5, 0.9), max = 0.0, seed = Rg.range(0.0, 100.0), pts = [], far = far })

	func update(dt: float) -> void:
		t += dt
		if t < SELF.WIND and Rg.chance(0.5):
			var xy: Array = LIB.on_swing(A, A.R - 4.0, 0.0)
			ps.spawn(SIM.P.VAPOUR, xy[0] + Rg.range(-14.0, 14.0), xy[1] + Rg.range(-8.0, 8.0), Rg.range(-10.0, 10.0), Rg.range(-6.0, 6.0), Rg.range(0.3, 0.5), PAL[5], Rg.range(1.5, 2.5))
		if t > SELF.T0 and t < SELF.T1 and Rg.chance(0.5):
			var tr: Dictionary = LIB.travel(A, A.span * _head(t) * Rg.range(0.75, 1.0))
			ps.spawn(SIM.P.VAPOUR, tr.x, tr.y, tr.dx * 20.0, -Rg.range(4.0, 14.0), Rg.range(0.5, 0.9), PAL[6], Rg.range(2.0, 3.5), 0.0, SIM.PF.BACK if M.sin(tr.a) < 0.0 else 0)
		var k: float = _tear()
		var u := last_tear
		while u < k * 1.15:
			var uu: float = minf(1.0, u) * A.span
			var sq: Dictionary = A.duplicate()
			sq.R = A.R - Rg.range(0.0, 8.0)
			var tr2: Dictionary = LIB.travel(sq, uu)
			var far: bool = M.sin(tr2.a) < 0.0
			_add_wisp(tr2.x, tr2.y, far)
			if Rg.chance(0.5):
				ps.spawn(SIM.P.VAPOUR, tr2.x, tr2.y, Rg.range(-10.0, 10.0), -Rg.range(6.0, 18.0), Rg.range(0.55, 0.85), PAL[5] if Rg.chance(0.5) else PAL[4], Rg.range(2.5, 4.5), 0.0, SIM.PF.BACK if far else 0)
			if Rg.chance(0.2):
				ps.spawn(SIM.P.STAR, tr2.x + Rg.range(-3.0, 3.0), tr2.y + Rg.range(-3.0, 3.0), 0.0, -6.0, Rg.range(0.25, 0.5), PAL[6] if Rg.chance(0.5) else C.WHITE, Rg.range(0.6, 1.6), 0.0, SIM.PF.BACK if far else 0)
			u += 0.022
		last_tear = maxf(last_tear, k * 1.15)
		var i := wisps.size() - 1
		while i >= 0:
			var w: Dictionary = wisps[i]
			w.max += dt
			if w.max > w.life:
				wisps.remove_at(i)
				i -= 1
				continue
			w.vy -= 30.0 * dt
			w.vx += M.sin(w.max * 9.0 + w.seed) * 120.0 * dt
			w.vx -= w.vx * 2.0 * dt
			w.vy -= w.vy * 1.2 * dt
			w.x += w.vx * dt
			w.y += w.vy * dt
			w.pts.append([w.x, w.y])
			if w.pts.size() > 14:
				w.pts.pop_front()
			i -= 1
		ps.update(dt)
		lights.update(dt)

	func _blade(p, half: int) -> void:
		var U: float = A.span * _head(t)
		var k: float = _tear()
		if U < 0.02 or k >= 1.0:
			return
		var ramp: Array = [PAL[0], PAL[0], PAL[1], PAL[2], PAL[3], PAL[4], PAL[5], PAL[6]] if half < 0 else PAL
		var done_nat := false
		if not p._clipped:
			var nat = p._get_nat()
			if nat != null:
				var rp := PackedInt32Array()
				rp.resize(ramp.size())
				for ri in ramp.size():
					rp[ri] = int(ramp[ri])
				var pf := PackedFloat64Array([float(A.cx), float(A.cy), float(A.R), float(A.sy), float(A.rot), float(A.a0), float(A.dir), float(A.k), U, W, float(A.span), k])
				nat.melee_scythe_smear(p.C, rp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, pf, half, t > SELF.T1)
				done_nat = true
		if not done_nat:
			LIB.smear(p, A, 0.0, U, W, func(u: float, r: float, out, _a: float) -> void:
				var v: float = u / U
				var w: float = W * M.pow(M.sin(PI * M.pow(v, 1.7)), 0.55)
				if w < 0.5:
					return
				var q: float = (A.R - r) / w
				if q < 0.0 or q > 1.0:
					return
				var nn: float = RNG.rand(floor(u * 40.0), floor(r), 7.0)
				if k > 0.0 and (u / A.span) < k * 1.2 - nn * 0.2:
					return
				var ci: int
				if q < 0.08:
					ci = 7
				elif q < 0.16:
					ci = 6
				elif q < 0.25:
					ci = 5
				elif q < 0.4:
					ci = 4
				elif q < 0.62:
					ci = 3
				else:
					ci = 2
				out.c = ramp[(ci - 1) if (t > SELF.T1 and q < 0.2) else ci]
				out.a = minf(1.0, v / 0.25), half)
		LIB.glow_along(p, A, A.R - 2.0, maxf(0.0, k * 1.2 * A.span - 0.3), U, 14.0, PAL[5], func(u: float) -> float:
			return 0.3 * (u / U), half, 0.25)

	func _threads(p, back: bool) -> void:
		for w in wisps:
			if w.far != back:
				continue
			var life: float = 1.0 - w.max / w.life
			var i := 1
			while i < w.pts.size():
				var f: float = float(i) / float(w.pts.size())
				p.line(w.pts[i - 1][0], w.pts[i - 1][1], w.pts[i][0], w.pts[i][1], PAL[6] if f > 0.75 else (PAL[5] if f > 0.4 else PAL[3]), life * (0.3 + 0.7 * f))
				i += 1
			if life > 0.5:
				p.glow(w.x, w.y, 5.0, PAL[5], 0.25 * life)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		_blade(p, -1)
		ps.draw(p, "back")
		_threads(p, true)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		_blade(p, 1)
		if t < SELF.WIND + 0.05:
			var xy: Array = LIB.on_swing(A, A.R - 3.0, 0.0)
			SIM.sparkle(p, xy[0], xy[1], 6.0 * minf(1.0, t / 0.04) * (1.0 - M.smooth(SELF.WIND - 0.02, SELF.WIND + 0.05, t)), PAL[6], PAL[5], 0.45)
		var g: float = t - SELF.T1 + 0.06
		if g > 0.0 and g < 0.3:
			var xy2: Array = LIB.on_swing(A, A.R - 3.0, A.span)
			SIM.sparkle(p, xy2[0], xy2[1], 9.0 * M.ease("outBack", minf(1.0, g / 0.06)) * (1.0 - g / 0.3), PAL[6], PAL[5], 0.55)
		ps.draw(p, "front")
		_threads(p, false)
		lights.draw(p)
