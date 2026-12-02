const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")

const META := {
	name = "Whip crack",
	desc = "A whip rolls out to the right as a loop running down its length, faster and faster, until the tip flips over and cracks: a white pop, a ring of air, sparks and a puff of smoke.",
	tags = ["melee", "whip", "crack", "lash", "combat", "directional", "one-shot"],
	size = Vector2i(192, 80),
	origin = Vector2i(30, 68),
	duration = 0.85,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#2a1a10", "#5c3a1e", "#9c6a34", "#d8a45a", "#ffd890", "#fff4d6", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		length = 76,
		seed = 3,
	},
}

const STANCE := { crouch = 3, fx = 13, fy = -21, bx = 7, by = -18, ffx = 7, fbx = -7, weapon = "handle", x = -7, sa = -0.3 }
const COCK := { crouch = 4, fx = -6, fy = -38, bx = 9, by = -23, ffx = 9, fbx = -7, weapon = "handle", x = -7, sa = -2.2, lean = -3, armsFront = true }
const CRACK_ := { crouch = 4, fx = 18, fy = -21, bx = -8, by = -23, ffx = 12, fbx = -10, weapon = "handle", x = -7, sa = 0, lean = 5, toeB = true }

const ACT := {
	target = { x = 94 },
	poses = [
		[-0.46, STANCE],
		[-0.22, COCK],
		[0.02, { crouch = 4, fx = -6, fy = -38, bx = 9, by = -23, ffx = 9, fbx = -7, weapon = "handle", x = -7, sa = -2.2, lean = -4, armsFront = true }],
		[0.06, { crouch = 4, fx = 15, fy = -34, bx = -8, by = -23, ffx = 12, fbx = -10, weapon = "handle", x = -7, sa = -0.7, lean = 2, toeB = true, ghost = 1 }, "snap"],
		[0.12, CRACK_, "snap"],
		[0.21, CRACK_],
		[0.26, { crouch = 3, fx = 15, fy = -27, bx = -8, by = -23, ffx = 12, fbx = -10, weapon = "handle", x = -7, sa = -0.3, lean = 2, toeB = true }, "snap"],
		[0.44, { crouch = 3, fx = 17, fy = -22, bx = -8, by = -23, ffx = 12, fbx = -10, weapon = "handle", x = -7, sa = 0.1, lean = 3, toeB = true }],
		[0.92, STANCE],
	],
	hits = [{ t = 0.21, stop = 0.1, shake = 0.14, amp = 2, push = 2.4, straw = 14, y = -28 }],
	dust = [{ t = 0.06, x = 2, n = 4, dir = 1 }],
}

const ROLL0 := 0.02
const ROLL := 0.19
const CRACK := ROLL0 + ROLL
const RECOIL := 0.16

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/melee/whip-crack.gd")
	const LIB = preload("res://addons/pixelfx/fx/melee/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var PAL: Array
	var Rg
	var ps
	var lights
	var L := 0.0
	var HX := 11.0
	var HY := -21.0
	var TIP: Array
	var spikes: Array
	var slivers: Array
	var t := 0.0
	var cracked := false
	var tip_trail: Array

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		L = o.length
		TIP = [HX + L, HY - 1.0]
		spikes = []
		var angles := [0.0, 0.8, 1.6, 2.4, 3.14, 3.9, 4.7, 5.5]
		for i in 8:
			spikes.append({ a = angles[i] + Rg.range(-0.15, 0.15), len = (13.0 if i == 0 else (6.0 if i % 2 else 9.0)) + Rg.range(0.0, 3.0), w = 1.4 + Rg.range(0.0, 0.5) })
		slivers = []
		for a in [-1.2, -0.3, 0.5, 1.3]:
			slivers.append({ a = a + Rg.range(-0.2, 0.2), r = Rg.range(4.0, 6.0), v = Rg.range(80.0, 120.0), arc = Rg.range(0.4, 0.7) })
		tip_trail = []

	func _lam(tt: float) -> float:
		return L * (0.34 + 0.66 * M.ease("inQuad", M.clamp((tt - SELF.ROLL0) / SELF.ROLL)))

	func _shape(tt: float) -> Array:
		var l: float = _lam(tt)
		var r: float = 6.5 - 3.5 * (l / L)
		var pts := []
		var recoil: float = M.smooth(SELF.CRACK + 0.04, SELF.CRACK + 0.04 + SELF.RECOIL, tt)
		var ln: float = L * (1.0 - recoil * 0.85)
		var s := 0.0
		while s <= ln:
			var x: float
			var y: float
			if s <= l:
				x = HX + s
				y = HY - M.sin((PI * s) / maxf(l, 1.0)) * 2.5 * (1.0 - l / L)
			elif s <= l + PI * r:
				var th: float = (s - l) / r
				x = HX + l + M.sin(th) * r
				y = HY + r - M.cos(th) * r
			else:
				x = HX + l - (s - l - PI * r)
				y = HY + 2.0 * r
			if recoil > 0.0:
				y += M.sin((PI * s) / L) * 6.0 * recoil
			pts.append([x, y])
			s += 1.0
		return pts

	func update(dt: float) -> void:
		t += dt
		if t > SELF.CRACK - 0.05 and t < SELF.CRACK + 0.01:
			var pts: Array = _shape(t)
			tip_trail.append({ p = pts[pts.size() - 1], t = t })
		var i := tip_trail.size() - 1
		while i >= 0:
			if t - tip_trail[i].t > 0.06:
				tip_trail.remove_at(i)
			i -= 1
		if not cracked and t >= SELF.CRACK:
			cracked = true
			lights.add(TIP[0], TIP[1], 46.0, PAL[4], 0.6, 0.3)
			lights.add(TIP[0], TIP[1], 14.0, C.WHITE, 0.8, 0.07)
			for j in 16:
				var a: float = Rg.range(-1.3, 1.2)
				var sp: float = Rg.range(130.0, 300.0)
				ps.spawn(SIM.P.SPARK, TIP[0], TIP[1], M.cos(a) * sp, M.sin(a) * sp - 40.0, Rg.range(0.12, 0.36))
			for j in 3:
				ps.spawn(SIM.P.SMOKE, TIP[0] + Rg.range(-2.0, 3.0), TIP[1] + Rg.range(-2.0, 2.0), Rg.range(10.0, 40.0), -Rg.range(6.0, 18.0), Rg.range(0.5, 0.8), PAL[2], Rg.range(2.5, 4.0), Rg.range(0.02, 0.06))
			for j in 4:
				ps.spawn(SIM.P.STAR, TIP[0] + Rg.range(-8.0, 10.0), TIP[1] + Rg.range(-8.0, 8.0), 0.0, -3.0, Rg.range(0.2, 0.4), PAL[5] if Rg.chance(0.5) else C.WHITE, Rg.range(0.8, 1.8), Rg.range(0.05, 0.2))
		ps.update(dt)
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var end: float = SELF.CRACK + 0.04 + SELF.RECOIL
		if t < end:
			var fade: float = 1.0 - M.smooth(end - 0.06, end, t)
			if t < SELF.CRACK:
				for cfg in [[0.03, PAL[1], 0.5], [0.015, PAL[2], 0.7]]:
					var old: Array = _shape(maxf(0.0, t - cfg[0]))
					var i := 1
					while i < old.size():
						p.dot(old[i][0], old[i][1], cfg[1], cfg[2])
						i += 2
			var pts: Array = _shape(t)
			var n: int = pts.size()
			var l: float = _lam(t)
			var r: float = 6.5 - 3.5 * (l / L)
			var i2 := 1
			while i2 < n:
				var x0: float = pts[i2 - 1][0]
				var y0: float = pts[i2 - 1][1]
				var x1: float = pts[i2][0]
				var y1: float = pts[i2][1]
				var u: float = float(i2) / float(n)
				var s := float(i2)
				var in_loop: bool = t < SELF.CRACK and s > l and s < l + PI * r
				var lead: bool = in_loop and absf(s - l - (PI * r) / 2.0) < r * 0.9
				p.line(x0, y0, x1, y1, C.WHITE if lead else (PAL[5] if in_loop else (PAL[4] if u < 0.5 else PAL[3])), fade)
				if u < 0.4:
					p.line(x0, y0 + 1.0, x1, y1 + 1.0, PAL[2], fade)
				i2 += 1
			if t < SELF.CRACK:
				var l2: float = _lam(t)
				var r2: float = 6.5 - 3.5 * (l2 / L)
				p.glow(HX + l2 + r2, HY + r2, 12.0, PAL[4], 0.4)
		var i3 := 1
		while i3 < tip_trail.size():
			var k: float = 1.0 - (t - tip_trail[i3].t) / 0.06
			p.line(tip_trail[i3 - 1].p[0], tip_trail[i3 - 1].p[1], tip_trail[i3].p[0], tip_trail[i3].p[1], C.WHITE if k > 0.6 else PAL[5], k)
			i3 += 1
		var q: float = t - SELF.CRACK
		if q >= 0.0 and q < 0.035:
			LIB.star(p, TIP[0], TIP[1], spikes, 1.0, 1.0, C.WHITE, PAL[5], PAL[6], PAL[4])
		elif q >= 0.035 and q < 0.07:
			LIB.star(p, TIP[0], TIP[1], spikes, 1.3, 0.5, PAL[6], PAL[5], PAL[5], PAL[3])
		if q >= 0.02 and q < 0.2:
			var k: float = (q - 0.02) / 0.18
			var r: float = 4.0 + 16.0 * M.ease("outCubic", k)
			var th: float = maxf(1.0, 2.2 * (1.0 - k))
			var col: int = C.WHITE if k < 0.25 else (PAL[5] if k < 0.5 else (PAL[4] if k < 0.75 else PAL[3]))
			var a := 0.0
			while a < M.TAU:
				var o := 0.0
				while o < th:
					p.dot(TIP[0] + M.cos(a) * (r - o), TIP[1] + M.sin(a) * (r - o) * 0.8, col, 1.15 - k)
					o += 0.5
				a += 0.6 / r
			p.glow(TIP[0], TIP[1], r + 6.0, PAL[4], 0.25 * (1.0 - k))
		if q >= 0.04 and q < 0.16:
			var k2: float = (q - 0.04) / 0.12
			for s in slivers:
				LIB.sliver(p, TIP[0], TIP[1], s.a, s.r + s.v * (q - 0.04), s.arc * (1.0 - 0.4 * k2), PAL[6] if k2 < 0.4 else PAL[5], 1.0 - k2)
		if q >= 0.0 and q < 0.15:
			p.glow(TIP[0], TIP[1], 26.0, PAL[5], 0.7 * M.exp(-q / 0.04))
		ps.draw(p)
		lights.draw(p)
