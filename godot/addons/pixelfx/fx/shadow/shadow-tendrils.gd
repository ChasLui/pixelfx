extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Shadow tendrils",
	desc = "A dark pool opens on the floor; tentacles with lit rims and hooked tips lash up out of it with a splash, writhe, and sink back as it closes.",
	tags = ["shadow", "tentacle", "tendril", "ground", "dark", "magic", "one-shot"],
	size = Vector2i(208, 130),
	origin = Vector2i(104, 106),
	duration = 3.2,
	loop = false,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, seed = 3 },
}

const RX := 40.0
const OPEN := 0.34
const SHUT := 2.5
const SINK := 0.5
const LX := -0.6
const LY := -0.8

static func spine(T: Dictionary, t: float):
	var e: float = M.clamp((t - T.t0) / 0.2)
	var s1: float = M.clamp((t - T.t1) / SINK)
	if e <= 0.0 or s1 >= 1.0:
		return null
	var lift: float = 0.07 * M.sin(PI * M.clamp(s1 / 0.3))
	var down: float = M.ease("inOutCubic", M.clamp((s1 - 0.12) / 0.88))
	var rise: float = M.ease("outBack", e, 1.8) * (1.0 + lift) * (1.0 - down)
	var hidden: float = (1.0 - rise) * T.L
	var writhe: float = T.A * (0.25 + 0.75 * M.smooth(T.t0 + 0.08, T.t0 + 0.5, t))
	var hook: float = (0.04 + T.H * M.ease("outBack", M.clamp((t - T.t0 - 0.1) / 0.32), 2.5)) * (1.0 + 0.5 * s1) * (1.0 + 0.18 * M.sin(t * 2.3 + T.ph))
	var lean: float = T.lean + 0.12 * M.sin(t * 1.6 + T.ph)
	if T.whip != null:
		lean += T.whip.a * M.exp(-M.pow((t - T.whip.t) / 0.14, 2.0))
	var th: float = -PI / 2.0 + lean
	var x: float = T.x - M.cos(th) * hidden
	var y: float = T.y - M.sin(th) * hidden
	var pts := []
	var n: int = int(ceil(T.L / 0.5))
	for i in range(0, n + 1):
		var s: float = i * 0.5
		var u: float = s / T.L
		pts.append({ x = x, y = y, th = th, w = T.W * M.pow(1.0 - u, 0.75) + 0.45, u = u, s = s })
		th += 0.5 * (writhe * M.sin((s / T.lam) * M.TAU - T.om * t + T.ph) + T.curl * hook * M.smooth(0.58, 1.0, u))
		x += M.cos(th) * 0.5
		y += M.sin(th) * 0.5
	return pts

static func tentacle(p, T: Dictionary, pts: Array, C8: Array, t: float) -> void:
	var surf: float = T.y
	for q in pts:
		if q.y > surf:
			continue
		var nx: float = -M.sin(q.th)
		var ny: float = M.cos(q.th)
		var ks: int = 1 if nx * LX + ny * LY >= 0.0 else -1
		var v: float = -q.w
		while v <= q.w:
			var x: float = q.x + nx * v
			var y: float = q.y + ny * v
			var u: float = (v / q.w) * ks
			if y <= surf:
				p.px(x, y, C8[2] if u > 0.55 else (C8[1] if u > -0.45 else C8[0]))
			v += 0.5
	var pulse: float = (t - T.t0) * 150.0
	var slow: float = fmod((t - T.t0) * 55.0, T.L * 1.8) - 4.0
	for q in pts:
		if q.y > surf:
			continue
		var nx: float = -M.sin(q.th)
		var ny: float = M.cos(q.th)
		var f: float = nx * LX + ny * LY
		var ks: int = 1 if f >= 0.0 else -1
		var lit: float = ks * q.w
		var x0: float = q.x + nx * lit
		var y0: float = q.y + ny * lit
		var x1: float = q.x - nx * lit
		var y1: float = q.y - ny * lit
		if y1 <= surf:
			p.px(x1, y1, C8[3])
		if y0 <= surf:
			p.px(x0, y0, C8[7] if (absf(f) > 0.8 and q.u > 0.15) else (C8[6] if q.u > 0.85 else (C8[6] if absf(f) > 0.3 else C8[5])))
		if q.u > 0.62 and q.u < 0.93 and fmod(q.s, 3.0) < 0.5:
			p.px(q.x + nx * T.curl * q.w * 0.45, q.y + ny * T.curl * q.w * 0.45, C8[4])
		var dp: float = minf(absf(q.s - pulse), absf(q.s - slow) * 1.6)
		if dp < 2.5:
			p.px(q.x, q.y, C8[7] if dp < 1.0 else C8[5])
	var tip: Dictionary = pts[pts.size() - 1]
	if tip.y <= surf:
		p.px(tip.x, tip.y, C.WHITE)
		p.glow(tip.x, tip.y, 6, C8[6], 0.25)
	for i in range(0, pts.size(), 8):
		if pts[i].y < surf:
			p.glow(pts[i].x, pts[i].y, 9, C8[4], 0.1)
	var qi: int = mini(pts.size() - 1, maxi(0, int(M.jround(pulse * 2.0))))
	var pq: Dictionary = pts[qi]
	if pulse < T.L and pq.y < surf:
		p.glow(pq.x, pq.y, 10, C8[6], 0.45)
	var base = null
	for q in pts:
		if q.y <= surf:
			base = q
			break
	if base != null:
		var w: float = base.w + 1.5
		p.line(base.x - w, surf, base.x + w, surf, C8[5])
		p.px(base.x - w - 1.0, surf + 0.5, C8[3])
		p.px(base.x + w + 1.0, surf + 0.5, C8[3])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/shadow-tendrils.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")

	var C: Array
	var DIM: Array
	var _cp: PackedInt32Array
	var _dp: PackedInt32Array
	var R
	var ps
	var puffs
	var ripples: Array = []
	var splats: Array = []
	var lights: Array = []
	var drops
	var tents: Array = []
	var t := 0.0
	var acc := 0.0

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		DIM = [C[0], C[0], C[1], C[1], C[3], C[4], C[5], C[6]]
		_cp = PackedInt32Array(C)
		_dp = PackedInt32Array(DIM)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C[7], C[6], C[5], C[4]], haze = C[4] })
		puffs = LIB.Puffs.new({ rng = R, flame = [C[7], C[6], C[5], C[4], C[3], C[2], C[1], C[1], C[0]], soot = [CL.mix(C[3], C[2], 0.55), CL.mix(C[2], C[1], 0.5)], cap = CL.mix(C[4], C[2], 0.5), rim = [C[6], C[5], C[4]], floor = func(_x: float) -> float: return 0.0 })
		drops = LIB.Drops.new({ onLand = _on_land })
		var rows := [[-22, -2.5], [-8, -3], [7, -3], [21, -2.5], [-28, 2.5], [-1, 3], [27, 2.5]]
		var order := [3, 0, 5, 2, 4, 1, 6]
		var last := [1, 5, 0, 6, 3, 2, 4]
		for i in rows.size():
			var x0: int = rows[i][0]
			var y0: float = rows[i][1]
			var back: bool = y0 < 0
			var sx: float = sign(x0)
			if sx == 0.0:
				sx = 1.0
			var T := {}
			T.x = x0 + R.range(-3, 3)
			T.y = y0
			T.back = back
			T.L = R.range(46, 62) if back else R.range(32, 46)
			T.W = R.range(3.2, 4) if back else R.range(3.8, 4.6)
			T.lean = sx * (0.06 + absf(x0) / 120.0) + R.range(-0.06, 0.06)
			T.curl = (-sx if R.chance(0.75) else sx)
			T.lam = R.range(36, 50)
			T.om = R.range(4.5, 7) * R.sign_r()
			T.ph = R.range(0, M.TAU)
			T.A = R.range(0.06, 0.085)
			T.H = R.range(0.15, 0.32)
			T.t0 = 0.3 + order[i] * 0.045 + R.range(0, 0.03)
			T.t1 = 1.5 + last[i] * 0.1 + R.range(0, 0.05)
			T.whip = { t = R.range(0.9, 1.5), a = R.range(0.28, 0.45) * R.sign_r() } if R.chance(0.45) else null
			T.up = false
			T.down = false
			tents.append(T)

	func rx(tt: float) -> float:
		return SELF.RX * M.ease("outCubic", M.clamp(tt / SELF.OPEN)) * (1.0 - M.ease("inCubic", M.clamp((tt - SELF.SHUT) / 0.45)))

	func in_pool(x: float, tt: float) -> bool:
		return absf(x) < rx(tt) * 0.95

	func _on_land(x: float, _y: float, _v: float, s: float) -> void:
		if in_pool(x, t):
			ripples.append({ x = x, t0 = t, life = 0.5, w = 0.6 })
		else:
			splats.append({ x = x, t0 = t, s = s })

	func splash(x: float, y: float, n: int, power: float) -> void:
		for i in n:
			drops.add(x + R.range(-2, 2), y - 1.0, R.range(-70, 70) * power, -R.range(90, 230) * power, 2.0 if R.chance(0.4) else 1.0)
		ripples.append({ x = x, t0 = t, life = 0.7, w = 1.0 })
		lights.append({ x = x, y = y - 7.0, r = 30, k = 0.6 * power, life = 0.25, max = 0.25 })

	func update(dt: float) -> void:
		t += dt
		for T in tents:
			if not T.up and t >= T.t0:
				T.up = true
				splash(T.x, T.y, 12, 1.0)
				for i in 4:
					ps.spawn(SIM.P.SPARK, T.x, T.y - 2.0, R.range(-80, 80), -R.range(120, 260), R.range(0.2, 0.45))
			if not T.down and t >= T.t1 + SELF.SINK * 0.8:
				T.down = true
				splash(T.x, T.y, 6, 0.6)
			if t > T.t0 + 0.2 and t < T.t1 and R.chance(dt * 1.6):
				var pts = SELF.spine(T, t)
				var q = null
				if pts != null:
					q = pts[int(floor(R.range(0.3, 0.95) * pts.size()))]
				if q != null and q.y < T.y:
					ps.spawn(SIM.P.STAR, q.x - M.sin(q.th) * q.w, q.y + M.cos(q.th) * q.w, 0.0, -4.0, R.range(0.25, 0.5), C[6], R.range(1, 2.2))
		var r: float = rx(t)
		if r > 8.0 and t < SELF.SHUT - 0.4:
			acc += dt * 9.0
			while acc > 1.0:
				puffs.spawn(LIB.PK.SOOT, R.range(-0.8, 0.8) * r, -R.range(1, 4), R.range(-8, 8), -R.range(14, 30), R.range(0.6, 0.85), R.range(3, 6))
				acc -= 1.0
			if R.chance(dt * 16.0):
				ps.spawn(SIM.P.MOTE, R.range(-0.8, 0.8) * r, -2.0, R.range(-8, 8), -R.range(30, 80), R.range(0.5, 1), R.pick([C[7], C[6], C[6], C[5]]), R.range(0.6, 1.1))
			if R.chance(dt * 5.0):
				ps.spawn(SIM.P.EMBER, R.range(-0.8, 0.8) * r, -3.0, R.range(-10, 10), -R.range(20, 45), R.range(0.6, 1), C[6])
			if R.chance(dt * 3.0):
				ripples.append({ x = R.range(-0.7, 0.7) * r, t0 = t, life = 0.6, w = 0.5 })
			if R.chance(dt * 7.0):
				ps.spawn(SIM.P.VAPOUR, R.range(-0.7, 0.7) * r, -R.range(2, 8), R.range(-6, 6), -R.range(10, 22), R.range(0.6, 0.9), C[3] if R.chance(0.5) else C[4], R.range(3, 6))
		for a in [ripples, splats]:
			for i in range(a.size() - 1, -1, -1):
				if t - a[i].t0 > a[i].get("life", 0.6):
					a.remove_at(i)
		for i in range(lights.size() - 1, -1, -1):
			lights[i].life -= dt
			if lights[i].life <= 0.0:
				lights.remove_at(i)
		drops.update(dt)
		puffs.update(dt)
		ps.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var r: float = rx(t)
		var k: float = r / SELF.RX
		LIB.floor_pool(p, C, r, t, ripples)
		if k > 0.0:
			p.glow(0, -16, 86, C[4], 0.22 * k)
			p.glow(0, -8, r * 1.7 + 12.0, C[4], 0.32 * k * (0.9 + 0.1 * M.sin(t * 5.0)))
			p.glow(0, 0, r * 1.15, C[5], 0.18 * k)
		puffs.draw(p, LIB.PK.SOOT, { x = 0, y = 6, k = k, reach = 70 })
		ps.draw(p, "back")
		var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
		var nat = p._get_nat() if direct else null
		for T in tents:
			if T.back:
				if nat != null:
					var hw := 1 if T.whip != null else 0
					var sp: int = nat.khss_shadow_tendril(p.C, p.L, p._lx0, p._lx1, _dp, PackedInt32Array([p.w, p.h, p.ox, p.oy, hw]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, float(T.x), float(T.y), float(T.L), float(T.W), float(T.lean), float(T.curl), float(T.lam), float(T.om), float(T.ph), float(T.A), float(T.H), float(T.t0), float(T.t1), float(T.whip.t) if hw else 0.0, float(T.whip.a) if hw else 0.0]))
					if sp >= 0:
						var ly0 := sp & 0xFFFF
						var ly1 := sp >> 16
						if ly0 < p.frame.light_y0:
							p.frame.light_y0 = ly0
						if ly1 > p.frame.light_y1:
							p.frame.light_y1 = ly1
						p.frame.has_light = true
				else:
					var pts = SELF.spine(T, t)
					if pts != null:
						SELF.tentacle(p, T, pts, DIM, t)

	func draw(p, t2: float, o: Dictionary) -> void:
		var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
		var nat = p._get_nat() if direct else null
		for T in tents:
			if not T.back:
				if nat != null:
					var hw := 1 if T.whip != null else 0
					var sp: int = nat.khss_shadow_tendril(p.C, p.L, p._lx0, p._lx1, _cp, PackedInt32Array([p.w, p.h, p.ox, p.oy, hw]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, float(T.x), float(T.y), float(T.L), float(T.W), float(T.lean), float(T.curl), float(T.lam), float(T.om), float(T.ph), float(T.A), float(T.H), float(T.t0), float(T.t1), float(T.whip.t) if hw else 0.0, float(T.whip.a) if hw else 0.0]))
					if sp >= 0:
						var ly0 := sp & 0xFFFF
						var ly1 := sp >> 16
						if ly0 < p.frame.light_y0:
							p.frame.light_y0 = ly0
						if ly1 > p.frame.light_y1:
							p.frame.light_y1 = ly1
						p.frame.has_light = true
				else:
					var pts = SELF.spine(T, t)
					if pts != null:
						SELF.tentacle(p, T, pts, C, t)
		drops.draw(p, C[1], C[5])
		for s in splats:
			var a: float = 1.0 - (t - s.t0) / 0.6
			p.dot(s.x, -0.5, C[1], a * 1.5)
			p.dot(s.x + 1, -0.5, C[2], a)
			if s.s > 1.0:
				p.dot(s.x - 1, -0.5, C[2], a)
			p.dot(s.x, -1.5, C[5], a)
		ps.draw(p, "front")
		for l in lights:
			var q: float = l.life / l.max
			p.glow(l.x, l.y, l.r * (0.6 + 0.4 * q), C[5], l.k * q * q)
