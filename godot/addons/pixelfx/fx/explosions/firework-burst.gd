const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Firework burst",
	desc = "A shell climbs, slows and bursts into a sphere of coloured trailing stars round a gold core; they droop, crackle into white pops and fade, leaving glitter.",
	tags = ["firework", "celebration", "sparkle", "sky", "burst", "one-shot"],
	size = Vector2i(240, 248),
	origin = Vector2i(120, 100),
	duration = 3.6,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"],
		core = ["#4a2c08", "#86520c", "#c48412", "#f0b424", "#ffe066", "#fff6c4", "#ffffff"],
		seed = 9,
	},
}

const RISE := 0.42
const Y0 := 72.0
const DRAG := 2.6
const G := 88.0
const TRAIL := 0.34
const TURN := 0.22

static func flare_rays(p, x: float, y: float, L: float, ang: float, PAL: Array, K: Array) -> void:
	if L < 1.0:
		return
	for i in 8:
		var diag: bool = i % 2 == 1
		var an: float = ang + (i * M.TAU) / 8.0
		var ln: float = L * 0.42 if diag else L
		var ca: float = M.cos(an)
		var sa: float = M.sin(an)
		var d := 0.0
		while d <= ln:
			var u: float = d / ln
			p.dot(x + ca * d, y + sa * d, (K[5] if u < 0.5 else K[4]) if diag else (C.WHITE if u < 0.3 else (PAL[5] if u < 0.65 else PAL[4])), 1.0 if u < 0.7 else 1.0 - (u - 0.7) / 0.35)
			d += 0.5
	p.glow(x, y, 4.0 + L * 1.2, PAL[4], 0.3)
	p.glow(x, y, 2.0 + L * 0.3, C.WHITE, 0.25)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/firework-burst.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const RISE := 0.42
	const Y0 := 72.0
	const DRAG := 2.6
	const G := 88.0
	const TRAIL := 0.34
	const TURN := 0.22

	var PAL: Array
	var K: Array
	var _pal_i32 := PackedInt32Array()
	var _k_i32 := PackedInt32Array()
	var _sf := PackedFloat64Array()
	var _si := PackedInt32Array()
	var _pts := PackedFloat64Array()
	var R
	var ps
	var lights
	var stars := []
	var pops := []
	var t := 0.0
	var burst := false

	func _init(o: Dictionary) -> void:
		PAL = CL.fit(o.palette, 7)
		K = CL.fit(o.core, 7)
		_pal_i32.resize(7)
		_k_i32.resize(7)
		for ci in 7:
			_pal_i32[ci] = int(PAL[ci])
			_k_i32[ci] = int(K[ci])
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [K[6], K[5], K[4], K[3]] })
		lights = SIM.Lights.new()

	func shell(n: int, speed: float, ramp: Array, life: Array, first: Array, is_k: bool) -> void:
		for i in n:
			var z: float = R.range(-1.0, 1.0)
			var a: float = R.range(0.0, M.TAU)
			var s: float = sqrt(1.0 - z * z)
			var v: float = speed * R.range(0.93, 1.05)
			stars.append({ x = 0.0, y = 0.0, vx = M.cos(a) * s * v, vy = M.sin(a) * s * v, life = R.range(life[0], life[1]), age = 0.0, ramp = ramp, first = first, is_k = is_k, big = R.chance(0.2), pts = PackedFloat64Array(), head = 0, acc = R.next(), seed = R.range(0.0, 100.0) })

	func update(dt: float) -> void:
		t += dt
		if t < RISE:
			var y: float = Y0 * (1.0 - M.ease("outCubic", t / RISE))
			if R.chance(50.0 * dt):
				ps.spawn(SIM.P.SPARK, R.range(-0.5, 0.5), y + 2.0, R.range(-25.0, 25.0), R.range(20.0, 70.0), R.range(0.15, 0.35))
			if R.chance(14.0 * dt):
				ps.spawn(SIM.P.VAPOUR, R.range(-1.0, 1.0), y + 3.0, R.range(-3.0, 3.0), R.range(5.0, 15.0), R.range(0.5, 0.8), CL.hex("#4a4458"), R.range(1.5, 2.5))
		if not burst and t >= RISE:
			burst = true
			lights.add(0, 0, 110, PAL[4], 0.6, 1.5)
			lights.add(0, 0, 30, CL.WHITE, 0.5, 0.07)
			shell(66, 236.0, PAL, [1.35, 1.9], K, false)
			shell(26, 120.0, K, [1.0, 1.4], K, true)
			for i in 7:
				var a: float = R.range(0.0, M.TAU)
				var d: float = R.range(0.0, 8.0)
				ps.spawn(SIM.P.VAPOUR, M.cos(a) * d, M.sin(a) * d, M.cos(a) * R.range(10.0, 30.0), M.sin(a) * R.range(10.0, 30.0), R.range(2.2, 3.0), CL.hex("#4a4458"), R.range(6.0, 11.0))
			for i in 24:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(40.0, 140.0)
				ps.spawn(SIM.P.SPARK, 0, 0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.15, 0.35))
		for i in range(stars.size() - 1, -1, -1):
			var s: Dictionary = stars[i]
			s.age += dt
			var k: float = s.age / s.life
			if k >= 1.0:
				for j in 2 + (1 if s.big else 0):
					pops.append({ x = s.x + R.range(-3.0, 3.0), y = s.y + R.range(-3.0, 3.0), t0 = t + R.range(0.0, 0.18), life = R.range(0.06, 0.12), c = CL.WHITE if R.chance(0.6) else s.ramp[5] })
				stars.remove_at(i)
				continue
			s.vx -= s.vx * DRAG * dt
			s.vy -= s.vy * DRAG * dt - G * dt
			s.x += s.vx * dt
			s.y += s.vy * dt
			s.pts.append(s.x)
			s.pts.append(s.y)
			s.pts.append(t)
			var hd: int = s.head
			var psz: int = s.pts.size()
			while psz - hd > 3 and t - s.pts[hd + 2] > TRAIL:
				hd += 3
			if hd >= 60:
				s.pts = s.pts.slice(hd)
				hd = 0
			s.head = hd
			s.acc += dt * (4.0 if k < 0.25 else 11.0)
			while s.acc > 1.0:
				ps.spawn(SIM.P.STAR, s.x, s.y, s.vx * 0.15 + R.range(-6.0, 6.0), s.vy * 0.15 + R.range(0.0, 10.0), R.range(0.35, 0.8), K[5] if R.chance(0.5) else CL.WHITE, R.range(1.0, 1.6) if R.chance(0.15) else 0.5)
				s.acc -= 1.0
		for i in range(pops.size() - 1, -1, -1):
			if t > pops[i].t0 + pops[i].life:
				pops.remove_at(i)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < RISE:
			var u: float = t / RISE
			var y: float = Y0 * (1.0 - M.ease("outCubic", u))
			p.line(0, y, 0, y + 3.0 + 6.0 * (1.0 - u), func(q: float, _w: float) -> int: return K[5] if q < 0.3 else K[3])
			p.px(0, y, CL.WHITE)
			p.glow(0, y, 7, K[4], 0.5)
		var ns := stars.size()
		var drew_stars := false
		if ns > 0 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat_fw = p._get_nat()
			if nat_fw != null:
				if _sf.size() < ns * 5:
					_sf.resize(ns * 5)
				if _si.size() < ns * 4:
					_si.resize(ns * 4)
				var total_f := 0
				for si_i in ns:
					var st_d: Dictionary = stars[si_i]
					total_f += st_d.pts.size() - int(st_d.head)
				if _pts.size() < maxi(1, total_f):
					_pts.resize(maxi(1, total_f))
				var off := 0
				for si_i in ns:
					var st_d: Dictionary = stars[si_i]
					_sf[si_i * 5 + 0] = float(st_d.x)
					_sf[si_i * 5 + 1] = float(st_d.y)
					_sf[si_i * 5 + 2] = float(st_d.age)
					_sf[si_i * 5 + 3] = float(st_d.life)
					_sf[si_i * 5 + 4] = float(st_d.seed)
					var pa: PackedFloat64Array = st_d.pts
					var hd2: int = st_d.head
					var cnt_f: int = pa.size() - hd2
					_si[si_i * 4 + 0] = off
					_si[si_i * 4 + 1] = cnt_f / 3
					_si[si_i * 4 + 2] = 1 if st_d.is_k else 0
					_si[si_i * 4 + 3] = 1 if st_d.big else 0
					for pi_k in cnt_f:
						_pts[off + pi_k] = pa[hd2 + pi_k]
					off += cnt_f
				var span_fw: int = nat_fw.explosions_firework_stars(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _sf, _si, _pts, _pal_i32, _k_i32, PackedInt32Array([ns, p.w, p.h, p.ox, p.oy, CL.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, TRAIL, TURN]))
				if span_fw >= 0:
					var ly0 := span_fw & 65535
					var ly1 := span_fw >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				drew_stars = true
		if not drew_stars:
			for s in stars:
				var k: float = s.age / s.life
				var P2: PackedFloat64Array = s.pts
				var hd3: int = s.head
				var n: int = (P2.size() - hd3) / 3
				for j in range(n - 1, 0, -1):
					var base: int = hd3 + j * 3
					var u: float = (t - P2[base + 2]) / TRAIL
					if u >= 1.0:
						break
					var ramp: Array = s.first if s.age - (t - P2[base + 2]) < TURN else s.ramp
					var c: int = ramp[5] if u < 0.3 else (ramp[4] if u < 0.6 else ramp[3])
					p.line(P2[base], P2[base + 1], P2[base - 3], P2[base - 2], c, M.pow(1.0 - u, 0.8) * (1.3 - k * 0.6))
				if k > 0.72 and M.sin(t * 60.0 + s.seed) < -0.2:
					continue
				var ramp2: Array = s.first if s.age < TURN else s.ramp
				var head: int = CL.WHITE if s.age < 0.04 else (ramp2[5 if s.age < TURN else 6] if k < 0.55 else ramp2[5])
				p.px(s.x, s.y, head)
				if s.big and k < 0.6 and s.age > 0.06:
					for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
						p.px(s.x + e[0], s.y + e[1], ramp2[5])
				p.glow(s.x, s.y, 7.0 if s.big else 5.0, ramp2[4], (0.7 if s.big else 0.5) * (1.0 - k * 0.6) * minf(1.0, s.age / 0.2))
		for q in pops:
			var u: float = (t - q.t0) / q.life
			if u < 0.0 or u > 1.0:
				continue
			SIM.sparkle(p, q.x, q.y, 2.6 * M.sin(PI * u), q.c, CL.mix(q.c, PAL[3], 0.5), 0.5)
		var b: float = t - RISE
		if b >= 0.0 and b < 0.28:
			var u: float = b / 0.28
			var L: float = 32.0 * M.pow(1.0 - u, 1.3)
			SELF.flare_rays(p, 0, 0, L, u * 0.6, PAL, K)
			if b < 0.07:
				p.circle(0, 0, 2.6 - b * 20.0, CL.WHITE)
		ps.draw(p, "front")
		lights.draw(p)
