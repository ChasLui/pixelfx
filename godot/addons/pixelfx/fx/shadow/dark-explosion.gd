extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Dark explosion",
	desc = "Motes swirl into a pulsing core, a black star cuts across a violet-white flash, and a black sphere burns at the rim, throws lit shards and smoke, then collapses.",
	tags = ["shadow", "explosion", "void", "dark", "magic", "impact", "one-shot"],
	size = Vector2i(280, 248),
	origin = Vector2i(140, 206),
	duration = 3.8,
	loop = false,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, seed = 6 },
}

const Y := -54.0
const RS := 16.0
const REL := 0.52
const BURN := 1.62
const POP := 1.84

static var SMOKE: int = C.hex("#5d5468")

static func sphere(p, pal: Array, r: float, t: float, heat: float) -> void:
	if r < 0.6:
		return
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var pp := PackedInt32Array()
			pp.resize(pal.size())
			for pi in pal.size():
				pp[pi] = int(pal[pi])
			var sp: int = nat.shadow_sphere(p.C, p.L, p.frame.light_x0, p.frame.light_x1, pp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, Y, r, t, heat)
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var E: float = r + 12.0 * heat + 2.0
	p.shade(-E, Y - E, E, Y + E, func(x: float, y: float, out) -> void:
		var dx: float = x
		var dy: float = y - Y
		var d: float = sqrt(dx * dx + dy * dy)
		if d > E:
			return
		if d < r - 0.5:
			var e: float = r - d
			var ang: float = M.atan2(dy, dx)
			if e < 1.4 and M.cos(ang - 0.8) > 0.55:
				out.c = pal[2]
				return
			if r > 8.0 and M.pow(dx + r * 0.45, 2.0) + M.pow(dy + r * 0.45, 2.0) < 1.6:
				out.c = pal[3]
				return
			out.c = pal[0]
			return
		var e2: float = d - (r - 0.5)
		if e2 < 1.0:
			out.c = C.WHITE if M.sin(M.atan2(dy, dx) * 7.0 + t * 9.0) > -0.6 else pal[7]
			out.k = 0.4
			return
		var ang2: float = M.atan2(dy + e2 * 0.6, dx)
		var top: float = maxf(0.0, -M.sin(ang2))
		var a1: float = ang2 - t * 0.9
		var a2: float = ang2 + t * 1.7
		var i1: int = int(M.jround((a1 * 9.0) / M.TAU))
		var i2: int = int(M.jround((a2 * 15.0) / M.TAU))
		var T1: float = M.pow(0.5 + 0.5 * M.cos(a1 * 9.0), 3.0) * (0.55 + 0.45 * M.noise(t * 7.0 + i1 * 3.7, 1))
		var T2: float = M.pow(0.5 + 0.5 * M.cos(a2 * 15.0), 4.0) * (0.5 + 0.5 * M.noise(t * 11.0 + i2 * 5.1, 2))
		var h: float = heat * (0.3 + 0.95 * top) * (1.5 + 12.0 * maxf(0.0, T1) + 6.0 * maxf(0.0, T2))
		if e2 > h + 1.0:
			return
		var u: float = (e2 - 1.0) / h
		out.c = C.WHITE if u < 0.18 else (pal[7] if u < 0.4 else (pal[6] if u < 0.62 else (pal[5] if u < 0.84 else pal[4])))
		out.a = 1.0 if u < 0.8 else (1.0 - u) * 5.0
		if u < 0.6 and ((int(floor(x)) + int(floor(y))) & 1) == 0:
			out.k = 0.25 * (1.0 - u))

static func floor_ring(p, pal: Array, r: Dictionary, back: bool) -> void:
	if r.get("delay", 0.0) > 0.0 or not r.hot or r.th < 3:
		return
	var q: float = r.life / r.max
	var rr: float = r.r0 + (r.r1 - r.r0) * (1.0 - q * q * q)
	if rr <= -Y:
		return
	var rf: float = sqrt(rr * rr - Y * Y)
	SIM.band_half(p, 0, 0.5, rf, 0.16, maxf(1.0, 3.0 * q), minf(1.0, q * 1.5), [pal[3], pal[4], pal[5], pal[6]], -1 if back else 1)
	if not back:
		for s in [-1, 1]:
			p.glow(s * rf, -2, 16, pal[5], 0.4 * q)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/dark-explosion.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")

	var C: Array
	var R
	var ps
	var embers
	var puffs
	var bits
	var lights: Array = []
	var rings: Array = []
	var t := 0.0
	var released := false
	var collapsing := false
	var popped := false
	var acc := 0.0
	var dust_acc := 0.0
	var flick := 1.0

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [CL.WHITE, C[7], C[6], C[5]] })
		embers = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C[7], C[6], C[5], C[4]] })
		var smoke: int = SELF.SMOKE
		puffs = LIB.Puffs.new({ rng = R, flame = [CL.WHITE, C[7], C[6], C[5], C[5], C[4], C[4], C[3], C[2]], soot = [CL.mix(CL.mix(C[3], C[1], 0.3), smoke, 0.45), CL.mix(C[1], smoke, 0.3)], cap = CL.mix(CL.mix(C[4], C[2], 0.5), smoke, 0.4), rim = [C[6], C[5], C[4]], floor = func(_x: float) -> float: return 0.0 })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })

	func core_r(tt: float) -> float:
		return (1.5 + 5.0 * M.ease("inQuad", tt / SELF.REL)) if tt < SELF.REL - 0.07 else 1.0

	func sphere_r(tt: float) -> float:
		if tt < SELF.REL:
			return 0.0
		if tt < SELF.BURN:
			return SELF.RS * M.ease("outBack", M.clamp((tt - SELF.REL) / 0.14), 2.4) * (1.0 + 0.06 * M.smooth(SELF.REL + 0.3, SELF.BURN, tt) + 0.02 * M.sin(tt * 11.0))
		if tt < SELF.POP:
			return SELF.RS * 1.08 * (1.0 - M.ease("inQuad", (tt - SELF.BURN) / (SELF.POP - SELF.BURN)))
		return 0.0

	func star_l(tt: float) -> float:
		return 0.0 if (tt < SELF.REL or tt > SELF.REL + 0.26) else 60.0 * (1.0 - M.ease("inQuad", M.clamp((tt - SELF.REL - 0.05) / 0.21)))

	func star_rot(tt: float) -> float:
		return 0.32 + (tt - SELF.REL) * 2.2

	func burning(tt: float) -> float:
		if tt < SELF.REL:
			return M.clamp(tt / SELF.REL) * 0.7
		if tt < SELF.BURN:
			return 1.0
		if tt < SELF.POP:
			return 1.2
		return maxf(0.0, 1.0 - (tt - SELF.POP) / 0.35)

	func rim(a: float, r: float) -> Array:
		return [M.cos(a) * r, SELF.Y + M.sin(a) * r]

	func _light(x: float, y: float, r: float, c: int, k: float, life: float) -> void:
		lights.append({ x = x, y = y, r = r, c = c, k = k, life = life, max = life })

	func release() -> void:
		_light(0, SELF.Y, 100, C[4], 1.25, 0.85)
		_light(0, SELF.Y, 86, CL.mix(C[6], CL.WHITE, 0.5), 1.3, 0.22)
		rings.append({ r0 = SELF.RS, r1 = 104, life = 0.46, max = 0.46, th = 3.6, hot = true, delay = 0.0 })
		rings.append({ r0 = SELF.RS * 0.8, r1 = 62, life = 0.3, max = 0.3, th = 1.6, hot = true, delay = 0.02 })
		rings.append({ r0 = SELF.RS, r1 = 124, life = 0.62, max = 0.62, th = 1.2, hot = false, delay = 0.07 })
		for i in 34:
			var big: bool = i < 20
			var a: float = R.range(0, M.TAU)
			var xy: Array = rim(a, SELF.RS * 0.7)
			var sp: float = R.range(80, 170) if big else R.range(130, 220)
			bits.add({ kind = SIM.B.SHARD, x = xy[0], y = xy[1], vx = M.cos(a) * sp, vy = M.sin(a) * sp - R.range(40, 110), g = 0.75, drag = 1.3 if big else 1.7, bounce = 0.35, life = R.range(1.6, 2.6), a = R.range(0, M.TAU), va = R.range(-16, 16), s = R.range(6, 11) if big else R.range(3, 4.5) })
		for i in 84:
			var a: float = R.range(0, M.TAU)
			var xy: Array = rim(a, SELF.RS * 0.8)
			var sp: float = R.range(120, 235)
			ps.spawn(SIM.P.SPARK, xy[0], xy[1], M.cos(a) * sp, M.sin(a) * sp - 50.0, R.range(0.2, 0.7))
		for i in 28:
			var a: float = R.range(0, M.TAU)
			var xy: Array = rim(a, SELF.RS * 0.9)
			var sp: float = R.range(30, 130)
			embers.spawn(SIM.P.EMBER, xy[0], xy[1], M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(1.3, 2.5))
		for i in 24:
			var a: float = R.range(0, M.TAU)
			var xy: Array = rim(a, SELF.RS * 0.9)
			var sp: float = R.range(15, 70)
			puffs.spawn(LIB.PK.SOOT, xy[0], xy[1], M.cos(a) * sp, M.sin(a) * sp * 0.8 - 14.0, R.range(2, 2.8), R.range(7, 12), R.range(0.02, 0.3))
		for i in 12:
			var s: int = 1 if i % 2 else -1
			puffs.spawn(LIB.PK.SOOT, s * R.range(10, 40), -R.range(2, 5), s * R.range(50, 120), -R.range(0, 10), R.range(1.6, 2.4), R.range(5, 9), R.range(0.08, 0.2))
		for i in 10:
			var a: float = -PI / 2.0 + R.range(-1.6, 1.6)
			var xy: Array = rim(a, SELF.RS)
			var sp: float = R.range(30, 80)
			puffs.spawn(LIB.PK.FLAME, xy[0], xy[1], M.cos(a) * sp, M.sin(a) * sp - 30.0, R.range(0.3, 0.6), R.range(2, 3.6), 0.0, R.chance(0.5))
		ps.list.clear()
		var kept := []
		for q in puffs.list:
			if q.delay > 0.0:
				kept.append(q)
		puffs.list = kept

	func pop() -> void:
		_light(0, SELF.Y, 56, CL.WHITE, 0.9, 0.18)
		_light(0, SELF.Y, 120, C[5], 0.8, 0.5)
		rings.append({ r0 = 2, r1 = 40, life = 0.28, max = 0.28, th = 2, hot = true, delay = 0.0 })
		for i in 26:
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(120, 250)
			ps.spawn(SIM.P.SPARK, 0, SELF.Y, M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.2, 0.6))
		for i in 14:
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(20, 90)
			embers.spawn(SIM.P.EMBER, 0, SELF.Y, M.cos(a) * sp, M.sin(a) * sp - 30.0, R.range(0.9, 1.6))
		for i in 10:
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(20, 70)
			puffs.spawn(LIB.PK.SOOT, M.cos(a) * 3.0, SELF.Y + M.sin(a) * 3.0, M.cos(a) * sp, M.sin(a) * sp - 15.0, R.range(1.1, 1.7), R.range(3, 6), R.range(0, 0.08))
		var movers := []
		for q in embers.list:
			movers.append(q)
		for q in puffs.list:
			movers.append(q)
		for q in movers:
			var dx: float = q.x
			var dy: float = q.y - SELF.Y
			var d: float = sqrt(dx * dx + dy * dy)
			if d == 0.0:
				d = 1.0
			var f: float = 90.0 * maxf(0.0, 1.0 - d / 70.0)
			q.vx += (dx / d) * f
			q.vy += (dy / d) * f - f * 0.3
		for i in 12:
			puffs.spawn(LIB.PK.SOOT, R.range(-6, 6), SELF.Y + R.range(-4, 6), R.range(-10, 10), -R.range(20, 55), R.range(1.3, 1.8), R.range(7, 12), R.range(0.02, 0.2))

	func update(dt: float) -> void:
		t += dt
		flick = 0.88 + 0.12 * M.sin(t * 37.0) * M.sin(t * 23.0)
		if t < SELF.REL - 0.06:
			var k: float = t / SELF.REL
			acc += dt * (90.0 + 150.0 * k)
			while acc > 1.0:
				var a: float = R.range(0, M.TAU)
				var D: float = R.range(36, 84)
				var x: float = M.cos(a) * D
				var y: float = minf(-3.0, SELF.Y + M.sin(a) * D)
				var vt: float = R.range(50, 110)
				var vi: float = R.range(10, 40)
				ps.spawn(SIM.P.MOTE, x, y, -M.sin(a) * vt - M.cos(a) * vi, M.cos(a) * vt - M.sin(a) * vi, 0.9, R.pick([CL.WHITE, C[6], C[6], C[5]]), R.range(0.7, 1.2))
				acc -= 1.0
			if R.chance(0.75):
				var a2: float = R.range(0, M.TAU)
				var D2: float = R.range(28, 70)
				var T: float = R.range(0.18, 0.28)
				var v: float = (D2 * 3.0) / (M.exp(3.0 * T) - 1.0)
				ps.spawn(SIM.P.STREAK, M.cos(a2) * D2, SELF.Y + M.sin(a2) * D2, -M.cos(a2) * v, -M.sin(a2) * v, T, C[7] if R.chance(0.5) else C[6])
			if t < SELF.REL - 0.2 and R.chance(0.16):
				var a3: float = R.range(0, M.TAU)
				var D3: float = R.range(34, 60)
				puffs.spawn(LIB.PK.SOOT, M.cos(a3) * D3, SELF.Y + M.sin(a3) * D3, -M.sin(a3) * 40.0, M.cos(a3) * 40.0, R.range(0.6, 0.9), R.range(3, 6))
			LIB.attract(ps.list, 0, SELF.Y, 2.2e6 * (0.3 + k), 110, 0.55, 2.5, dt, func(q) -> float: return 1.0 if q.k == SIM.P.MOTE else 0.0, 420.0)
			LIB.attract(puffs.list, 0, SELF.Y, 1.2e6 * (0.3 + k), 90, 0.7, 4.0, dt, func(_q) -> float: return 1.0, 160.0)
		if t >= SELF.REL and not released:
			released = true
			release()
		if released and t < SELF.BURN:
			var sr: float = sphere_r(t)
			acc += dt * 34.0
			while acc > 1.0:
				var a: float = -PI / 2.0 + R.gauss() * 1.1
				var xy: Array = rim(a, sr + 1.0)
				var sp: float = R.range(10, 35)
				puffs.spawn(LIB.PK.FLAME, xy[0], xy[1], M.cos(a) * sp, M.sin(a) * sp - R.range(10, 30), R.range(0.25, 0.45), R.range(1.2, 2.2), 0.0, R.chance(0.2))
				acc -= 1.0
			if R.chance(dt * 10.0):
				var a2: float = -PI / 2.0 + R.range(-1.4, 1.4)
				var xy2: Array = rim(a2, sr * 0.9)
				puffs.spawn(LIB.PK.SOOT, xy2[0], xy2[1], M.cos(a2) * 20.0, -R.range(15, 35), R.range(1.2, 1.7), R.range(5, 9))
			if R.chance(dt * 8.0):
				var a3: float = R.range(0, M.TAU)
				var xy3: Array = rim(a3, sr)
				var sp3: float = R.range(110, 200)
				ps.spawn(SIM.P.SPARK, xy3[0], xy3[1], M.cos(a3) * sp3, M.sin(a3) * sp3 - 40.0, R.range(0.2, 0.5))
			if R.chance(dt * 7.0):
				var a4: float = -PI / 2.0 + R.range(-1.2, 1.2)
				var xy4: Array = rim(a4, sr)
				embers.spawn(SIM.P.EMBER, xy4[0], xy4[1], M.cos(a4) * 30.0, -R.range(20, 50), R.range(0.9, 1.6))
		if t >= SELF.BURN and not collapsing:
			collapsing = true
			for i in 14:
				var a: float = R.range(0, M.TAU)
				var D: float = R.range(26, 48)
				var T: float = R.range(0.14, 0.2)
				var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
				ps.spawn(SIM.P.STREAK, M.cos(a) * D, SELF.Y + M.sin(a) * D, -M.cos(a) * v, -M.sin(a) * v, T, CL.WHITE if R.chance(0.5) else C[6])
		if collapsing and not popped:
			LIB.attract(puffs.list, 0, SELF.Y, 1.4e6, 64, 0.6, 3.0, dt, func(q) -> float: return 1.0 if q.k == LIB.PK.FLAME else 0.35, 200.0)
		if t >= SELF.POP and not popped:
			popped = true
			pop()
		for r in rings:
			if r.get("delay", 0.0) > 0.0 or not r.hot or r.th < 3:
				continue
			var rr: float = r.r0 + (r.r1 - r.r0) * (1.0 - M.pow(r.life / r.max, 3.0))
			var rf: float = sqrt(rr * rr - SELF.Y * SELF.Y) if rr > -SELF.Y else 0.0
			if rf > 0.0:
				dust_acc += dt * 60.0
				while dust_acc > 1.0:
					var s: int = R.sign_r()
					ps.spawn(SIM.P.DUST, s * rf + R.range(-2, 2), -R.range(1, 3), s * R.range(20, 50), -R.range(4, 14), R.range(0.4, 0.8), CL.mix(C[2], C[3], R.next()), R.range(1.5, 3))
					dust_acc -= 1.0
		for a in [lights, rings]:
			for i in range(a.size() - 1, -1, -1):
				var q: Dictionary = a[i]
				if q.get("delay", 0.0) > 0.0:
					q.delay -= dt
				else:
					q.life -= dt
					if q.life <= 0.0:
						a.remove_at(i)
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("flat", false):
				b.flat = true
				b.a = M.jround(b.a / PI) * PI + R.range(-0.2, 0.2)
				b.y = -1
			if b.life < 0.45 and not b.get("wisp", false):
				b.wisp = true
				puffs.spawn(LIB.PK.SOOT, b.x, b.y - 1.0, R.range(-4, 4), -R.range(8, 16), R.range(0.6, 0.9), R.range(1.4, 2.4))
		puffs.update(dt)
		ps.update(dt)
		embers.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k: float = burning(t)
		for r in rings:
			SELF.floor_ring(p, C, r, true)
		puffs.draw(p, LIB.PK.SOOT, { x = 0, y = SELF.Y, k = k * flick, reach = 84 })
		ps.draw(p, "back")
		if k > 0.0:
			p.glow(0, -3, 74, C[4], 0.24 * minf(1.0, k) * flick)

	func draw(p, t2: float, o: Dictionary) -> void:
		var sr: float = sphere_r(t)
		var k: float = burning(t)
		var L: float = star_l(t)
		for r in rings:
			SELF.floor_ring(p, C, r, false)
		var cr := 0.0
		if t < SELF.REL:
			var q: float = t / SELF.REL
			var ring: float = 3.0 + 74.0 * (1.0 - M.ease("inQuad", q))
			var beat: float = 1.0 + 0.3 * M.exp(-M.pow(t - SELF.REL * 0.5, 2.0) / 0.0015) + 0.4 * M.exp(-M.pow(t - SELF.REL * 0.8, 2.0) / 0.0015)
			cr = core_r(t) * beat
			LIB.ring_fast(p, 0, SELF.Y, ring, 1, C[6] if q > 0.7 else C[5], 0.2 + 0.7 * q)
			if t > SELF.REL - 0.07:
				p.circle(0, SELF.Y, 1.6, CL.WHITE)
			else:
				SELF.sphere(p, C, cr, t, 0.3 + 0.3 * q)
			LIB.halo(p, 0, SELF.Y, cr, cr + 14.0 + 30.0 * q, C[5], (0.45 + 0.7 * q) * beat)
			p.glow(0, SELF.Y, 60.0 + 30.0 * q, C[4], 0.12 + 0.3 * q)
		var fu: float = (t - SELF.REL) / 0.12
		if fu >= 0.0 and fu < 1.0:
			var r: float = 36.0 * (1.0 - 0.3 * fu)
			p.circle(0, SELF.Y, r + 1.5, C[5], 1.2 - fu)
			p.circle(0, SELF.Y, r, CL.WHITE if fu < 0.35 else C[6], 1.1 - fu)
			if fu < 0.6:
				p.circle(0, SELF.Y, r * 0.62, CL.WHITE)
		for r in rings:
			if r.get("delay", 0.0) > 0.0:
				continue
			var q: float = r.life / r.max
			var rr: float = r.r0 + (r.r1 - r.r0) * (1.0 - q * q * q)
			var th: float = maxf(1.0, r.th * q + 0.4)
			if r.hot:
				LIB.ring_fast_cut(p, 0, SELF.Y, rr, th, 1, CL.WHITE, C[6], C[5], minf(1.0, q * 1.6), 0.5)
			else:
				LIB.ring_fast_cut(p, 0, SELF.Y, rr, th, 2, C[5], C[4], 0, minf(1.0, q * 1.6), 0.5)
			if r.hot:
				LIB.ring_light_cut(p, 0, SELF.Y, rr, 4, C[5], 0.4 * q, 0.5)
		SELF.sphere(p, C, sr, t, 1.0 if t < SELF.BURN else 1.0 + 0.5 * M.clamp((t - SELF.BURN) / (SELF.POP - SELF.BURN)))
		var star = LIB.black_star(SELF.Y, L, star_rot(t), 0.5, 0.4) if L > 0.0 else null
		if star != null:
			var age: float = t - SELF.REL
			var fr: float = (36.0 * (1.0 - 0.3 * (age / 0.12)) + 1.5) if age < 0.12 else 0.0
			var cut: float = maxf(fr, sr)
			star.draw_cut(p, C[0], C[5] if age < 0.1 else C[4], SELF.Y, cut * cut)
		puffs.draw(p, LIB.PK.FLAME)
		for b in bits.list:
			LIB.shard(p, b, C, 0.0, SELF.Y, minf(1.0, k) * 0.9)
		ps.draw(p, "front")
		embers.draw(p, "front")
		var pu: float = (t - SELF.POP) / 0.2
		if pu >= 0.0 and pu < 1.0:
			SIM.sparkle(p, 0, SELF.Y, 12.0 * (1.0 - pu), C[6], C[5], 0.7 * (1.0 - pu))
		for l in lights:
			var q2: float = l.life / l.max
			p.glow(l.x, l.y, l.r * (0.55 + 0.45 * q2), l.c, l.k * q2 * q2)
		if sr > 1.0:
			LIB.halo(p, 0, SELF.Y, sr - 0.5, sr + 16.0, C[6], 0.5 * flick * minf(1.0, k))
			p.glow(0, SELF.Y, sr + 54.0, C[4], 0.5 * flick * minf(1.0, k))
		var B0: float = maxf(sr, cr) + 1.0
		if B0 > 2.0:
			var ur: float = maxf(sr, cr) - 0.5
			LIB.unlight_circle(p, -B0, SELF.Y - B0, B0, SELF.Y + B0, 0.0, SELF.Y, ur * ur)
		if star != null:
			star.unlight(p)
