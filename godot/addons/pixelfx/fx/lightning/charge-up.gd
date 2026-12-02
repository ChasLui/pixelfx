const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Charge up",
	desc = "Sparks streak and arcs whip in to a crackling core at the caster's hand that swells and pulses faster, then it flashes and bursts: bolts every way, a ring, a spray of sparks.",
	tags = ["lightning", "electric", "charge", "spell", "power-up", "actor", "one-shot"],
	size = Vector2i(272, 184),
	origin = Vector2i(124, 148),
	duration = 2.7,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		charge = 1.6,
		seed = 4,
	},
}

const ACT := {
	onBody = true,
	follow = 0,
	poses = [
		[-0.36, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.0, { crouch = 3, fx = 15, fy = -21, bx = 9, by = -17, ffx = 9, fbx = -7, lean = -2 }],
		[0.8, { crouch = 4, fx = 15, fy = -21, bx = 9, by = -17, ffx = 9, fbx = -7, lean = -2 }],
		[1.4, { crouch = 6, fx = 15, fy = -21, bx = 9, by = -17, ffx = 9, fbx = -7, lean = 0 }],
		[1.59, { crouch = 7, fx = 15, fy = -21, bx = 9, by = -17, ffx = 9, fbx = -7, lean = 0 }],
		[1.6, { turn = 1.15, y = -2, crouch = 0, lean = -2, fx = -13, fy = -37, bx = 14, by = -36, ffx = -2, ffy = -6, fbx = 3, fby = -6 }, "snap"],
		[1.95, { turn = 1.15, y = 0, crouch = 2, lean = -2, fx = -13, fy = -30, bx = 14, by = -30, ffx = -2, ffy = -4, fbx = 3, fby = -4 }],
		[2.7, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [{ t = 1.6, stop = 0.14, shake = 0.3, amp = 3 }],
	dust = [{ t = 1.6, x = 10, n = 6, dir = 1 }, { t = 1.6, x = -10, n = 6, dir = -1 }],
}

const CX := 15.0
const CY := -21.0
const BK := [1.0, 0.7, 0.95, 0.5, 0.8, 0.35]

static var ASH: int = C.hex("#5b5566")

static func edge_of(A: Dictionary) -> Array:
	var m: Dictionary = A.mask
	var mw: int = m.w
	var mh: int = m.h
	var data: PackedByteArray = m.data
	var e := []
	for y in mh:
		for x in mw:
			if data[y * mw + x] == 0:
				continue
			var edge := x == 0 or y == 0 or x == mw - 1 or y == mh - 1
			if not edge:
				edge = data[y * mw + x - 1] == 0 or data[y * mw + x + 1] == 0 or data[(y - 1) * mw + x] == 0 or data[(y + 1) * mw + x] == 0
			if edge:
				e.append([A.x + x, A.y + y])
	return e

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/lightning/charge-up.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

	var PAL: Array
	var R
	var REL: float
	var ps
	var lights
	var bolts: Array = []
	var arcs: Array = []
	var t := 0.0
	var released := false
	var phase := 0.0
	var beats: Array = []

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		REL = o.charge
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		for i in 8:
			var a: float = (i / 8.0) * M.TAU + R.range(-0.25, 0.25)
			var L: float = R.range(44.0, 72.0)
			bolts.append({ x1 = SELF.CX + M.cos(a) * L, y1 = minf(0.0, SELF.CY + M.sin(a) * L), t0 = REL + R.range(0.0, 0.05) })

	func level() -> float:
		return M.clamp(t / REL)

	func update(dt: float) -> void:
		t += dt
		var k := level()
		var e := k * k
		if t < REL:
			var acc := (60.0 + 360.0 * e) * dt
			while acc > 0.0:
				if acc < 1.0 and not R.chance(acc):
					break
				var a: float = R.range(0.0, M.TAU)
				var d: float = R.range(30.0, 72.0) * (1.0 - 0.35 * k)
				var life: float = R.range(0.16, 0.26)
				var sp := (d / life) * 0.95
				ps.spawn(SIM.P.MOTE, SELF.CX + M.cos(a) * d, minf(-2.0, SELF.CY + M.sin(a) * d), -M.cos(a) * sp - M.sin(a) * sp * 0.4, -M.sin(a) * sp + M.cos(a) * sp * 0.4, life, R.pick([PAL[7], PAL[6], PAL[5]]), 1)
				acc -= 1.0
			if k > 0.2 and R.chance((2.0 + 16.0 * e) * dt):
				var a: float = R.range(0.0, M.TAU)
				var d: float = R.range(20.0, 40.0)
				arcs.append({ x = SELF.CX + M.cos(a) * d, y = minf(-3.0, SELF.CY + M.sin(a) * d), t = t, seed = R.int_r(0, 1000000) })
			phase += (1.5 + 11.0 * e) * dt
			if phase >= 1.0:
				phase -= 1.0
				beats.append(t)
			if R.chance(4.0 * e * dt):
				ps.spawn(SIM.P.STAR, SELF.CX + R.range(-14.0, 14.0), SELF.CY + R.range(-14.0, 10.0), 0.0, -4.0, R.range(0.2, 0.35), PAL[6], R.range(1.0, 2.0))
		elif not released:
			released = true
			lights.add(SELF.CX, SELF.CY, 110.0, PAL[4], 0.8, 0.5)
			lights.add(SELF.CX, SELF.CY, 28.0, C.WHITE, 0.6, 0.08)
			for i in 70:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(140.0, 330.0) * (0.55 if M.sin(a) > 0.4 else 1.0)
				var kind := SIM.P.MOTE if M.sin(a) < -0.2 and R.chance(0.35) else SIM.P.SPARK
				ps.spawn(kind, SELF.CX, SELF.CY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.55), R.pick([PAL[7], PAL[6], PAL[5]]), R.range(0.8, 1.4))
			for i in 10:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(60.0, 160.0)
				ps.spawn(SIM.P.STAR, SELF.CX, SELF.CY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.4, 0.8), PAL[6] if R.chance(0.5) else PAL[5], R.range(1.2, 2.4))
			for i in 4:
				ps.spawn(SIM.P.SMOKE, SELF.CX + R.range(-5.0, 5.0), SELF.CY + R.range(-4.0, 4.0), R.range(-12.0, 12.0), -R.range(8.0, 18.0), R.range(0.6, 0.85), C.mix(SELF.ASH, PAL[4], 0.3), R.range(3.0, 5.0), R.range(0.05, 0.15))
		var kept := []
		for b in beats:
			if t - b < 0.22:
				kept.append(b)
		beats = kept
		var i := arcs.size() - 1
		while i >= 0:
			if t - arcs[i].t > 0.07:
				arcs.remove_at(i)
			i -= 1
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k := level()
		if t < REL:
			p.glow(SELF.CX * 0.5, -3.0, 40.0, PAL[3], 0.3 * k * k)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var k := level()
		var e := k * k
		var f := int(floor(t * 30.0 + 1e-4))
		var A: Dictionary = o.actor
		if t < REL:
			var jit := 0.0
			if k > 0.85:
				jit = (1.0 if (f % 2) != 0 else -1.0) * ((k - 0.85) / 0.15)
			var x := SELF.CX + jit
			var y := SELF.CY
			var pr := 0.5 + 0.5 * M.sin(phase * M.TAU)
			for exy in SELF.edge_of(A):
				var ex: float = exy[0]
				var ey: float = exy[1]
				var d := sqrt((ex + 0.5 - x) * (ex + 0.5 - x) + (ey + 0.5 - y) * (ey + 0.5 - y))
				if d < 6.0 + 10.0 * k and e > 0.08:
					p.px(ex, ey, PAL[6] if d < 4.0 + 6.0 * k and e > 0.4 else PAL[4])
			for b in beats:
				var q: float = (t - b) / 0.22
				p.ring(x, y, 4.0 + 20.0 * (1.0 - M.ease("inQuad", q)) * (0.5 + k), 1.0, PAL[6] if q > 0.6 else PAL[4], 0.4 + 0.6 * q)
			for a in arcs:
				LIB.crackle(p, LIB.zigzag(RNG.rng(a.seed, f), a.x, a.y, x, y, 0.35, 0.4), 0.85, PAL, 0.4)
			var r := 1.2 + 6.5 * e + pr * (0.5 + 1.2 * k)
			p.circle(x, y, r + 1.3, PAL[2])
			p.circle(x, y, r, PAL[4])
			p.circle(x - r * 0.12, y - r * 0.12, r * 0.7, PAL[5])
			p.circle(x, y, r * 0.38, C.WHITE)
			if r > 3.0:
				for s in [0.0, PI]:
					var a2 := 0.0
					while a2 < 1.3:
						var ang: float = t * 10.0 + s + a2
						var rr := r * (0.62 + 0.1 * M.sin(a2 * 3.0))
						p.dot(x + M.cos(ang) * rr, y + M.sin(ang) * rr, C.WHITE if a2 < 0.5 else PAL[6])
						a2 += 0.12
			if k > 0.35:
				var q = RNG.rng(o.seed, 5, f)
				var a3: float = q.range(0.0, M.TAU)
				var l: float = q.range(3.0, 6.0) * (0.5 + k)
				var bolt := LIB.zigzag(q, x + M.cos(a3) * r, y + M.sin(a3) * r, x + M.cos(a3) * (r + l), y + M.sin(a3) * (r + l), 0.4, 0.3)
				LIB.crackle(p, bolt, 0.7, PAL, 0.3)
			p.glow(x, y, 12.0 + 30.0 * k, PAL[4], 0.35 + 0.45 * k)
			p.glow(x, y, 6.0 + 6.0 * k, PAL[6], 0.25 + 0.3 * k)
		else:
			var a := t - REL
			if a < 0.07:
				p.mask(A.mask, A.x, A.y, C.WHITE if a < 0.035 else PAL[6])
			if a < 0.22:
				var q := a / 0.22
				SIM.flare(p, SELF.CX, SELF.CY, 46.0 * M.pow(1.0 - q, 1.4), 1.0 - q, PAL)
				if q < 0.3:
					p.circle(SELF.CX, SELF.CY, 12.0 * (1.0 - q * 2.5) + 1.5, C.WHITE)
			for i in bolts.size():
				var b: Dictionary = bolts[i]
				var ba := int(floor((t - b.t0) * 30.0 + 1e-4))
				if t < b.t0 or ba >= SELF.BK.size():
					continue
				var bolt := LIB.zigzag(RNG.rng(o.seed, 3, i, ba >> 1), SELF.CX, SELF.CY, b.x1, b.y1, 0.25, 0.75)
				LIB.stroke(p, bolt, SELF.BK[ba], PAL, 0.95 if ba == 0 else 0.75, { hero = ba == 0 })
				if b.y1 > -1.0:
					p.glow(b.x1, -3.0, 18.0, PAL[5], 0.5 * SELF.BK[ba])
			var q := a / 0.45
			if q < 1.0:
				var rr := 8.0 + 80.0 * M.ease("outCubic", q)
				var hide := func(_v, g) -> float: return 0.0 if SELF.CY + M.sin(g) * rr > -1.0 else 1.1 - q
				p.ring(SELF.CX, SELF.CY, rr, maxf(1.0, 3.0 * (1.0 - q)), C.WHITE if q < 0.25 else PAL[5], hide)
				var r2 := 6.0 + 56.0 * M.ease("outCubic", minf(1.0, q * 1.3))
				var fade2 := func(_v, g) -> float: return 0.0 if SELF.CY + M.sin(g) * r2 > -1.0 else 0.8 - q
				p.ring(SELF.CX, SELF.CY, r2, 1.0, PAL[4], fade2)
				p.glow(SELF.CX, SELF.CY - 6.0, minf(rr * 0.9, 46.0), PAL[3], 0.42 * (1.0 - q) * (1.0 - q))
			if a > 0.15 and a < 0.5:
				var qq = RNG.rng(o.seed, 8, f)
				var ang: float = qq.range(0.0, M.TAU)
				var l2: float = qq.range(5.0, 10.0)
				var bolt := LIB.zigzag(qq, SELF.CX, SELF.CY, SELF.CX + M.cos(ang) * l2, SELF.CY + M.sin(ang) * l2, 0.45, 0.3)
				LIB.crackle(p, bolt, 0.8 * (1.0 - (a - 0.15) / 0.35) + 0.15, PAL, 0.3)
		ps.draw(p, "front")
		lights.draw(p)
