const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")
const FX = preload("res://addons/pixelfx/core/fx.gd")

const META := {
	name = "Force field",
	desc = "A glassy dome of hex plates over the hero: plates glint, tracers from the right slam into it, a ripple and cracks of light race across, sparks glance off.",
	tags = ["scifi", "shield", "barrier", "dome", "hex", "hit", "defense", "loop"],
	size = Vector2i(184, 104),
	origin = Vector2i(76, 84),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#0b1030", "#152a63", "#1d4f9e", "#2582d2", "#36b9ee", "#8ae8ff", "#d4fbff", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		radius = 44,
		seed = 5,
	},
}

const HOLD := { turn = 1.0, crouch = 3, lean = 1, fx = -9, fy = -38, bx = 10, by = -38, ffx = -5, fbx = 6 }
const HIT_ := { turn = 1.0, crouch = 5, lean = -3, fx = -9, fy = -38, bx = 10, by = -38, ffx = -5, fbx = 6, x = -2 }

const ACT := {
	poses = [
		[0.0, HOLD],
		[0.42, HOLD],
		[0.42, HIT_, "snap"],
		[0.7, { turn = 1.0, crouch = 3, lean = 1, fx = -9, fy = -38, bx = 10, by = -38, ffx = -5, fbx = 6, x = -1 }],
		[1.1, HOLD],
		[1.5, HOLD],
		[1.5, { turn = 1.0, crouch = 4, lean = -2, fx = -9, fy = -38, bx = 10, by = -38, ffx = -5, fbx = 6, x = -2 }, "snap"],
		[1.75, HOLD],
		[2.4, HOLD],
	],
	hits = [{ t = 0.42, stop = 0.07, shake = 0.16, amp = 2 }, { t = 1.5, stop = 0.03, shake = 0.08, amp = 1 }],
}

const D := 2.4
const S3 := 1.7320508075688772
const SA := 0.13
const G := 6.3
const KY := 1.12

static var CA := 0.9915
static var SHOTS: Array = []
static var _shells := {}
static var _glint_cache := {}
static var _crack_cache := {}
static var _ghost_cache := {}

static func _static_init() -> void:
	CA = sqrt(1.0 - SA * SA)
	for raw in [{ t = 0.42, lon = 0.66, lat = 0.62, big = true }, { t = 1.5, lon = 0.95, lat = 0.26, big = false }]:
		var lat: float = raw.lat
		var lon: float = raw.lon
		raw["N"] = [M.cos(lat) * M.sin(lon), M.sin(lat), M.cos(lat) * M.cos(lon)]
		SHOTS.append(raw)

static func cell(gx: float, gy: float) -> Dictionary:
	var fq: float = (S3 / 3.0) * gx - gy / 3.0
	var fr: float = (2.0 / 3.0) * gy
	var fs: float = -fq - fr
	var q := int(M.jround(fq))
	var r := int(M.jround(fr))
	var s := int(M.jround(fs))
	var dq: float = absf(q - fq)
	var dr: float = absf(r - fr)
	var ds: float = absf(s - fs)
	if dq > dr and dq > ds:
		q = -r - s
	elif dr > ds:
		r = -q - s
	var hx: float = S3 * (q + r / 2.0)
	var hy: float = 1.5 * r
	var dx: float = gx - hx
	var dy: float = gy - hy
	var ax: float = absf(dx)
	var e: float = maxf(ax, maxf(absf(ax / 2.0 + (dy * S3) / 2.0), absf(ax / 2.0 - (dy * S3) / 2.0))) / (S3 / 2.0)
	var k := int(M.jround((M.atan2(dy, dx) - PI / 6.0) / (PI / 3.0)))
	var ca: float = PI / 6.0 + (k * PI) / 3.0
	return { q = q, r = r, hx = hx, hy = hy, e = e, corner = sqrt(M.pow(dx - M.cos(ca), 2.0) + M.pow(dy - M.sin(ca), 2.0)) }

static func project(R: float, lon: float, lat: float) -> Array:
	var X: float = M.cos(lat) * M.sin(lon)
	var Y: float = M.sin(lat)
	var Z: float = M.cos(lat) * M.cos(lon)
	return [R * X, -R * (Y * CA - Z * SA), Y * SA + Z * CA]

static func _pack_shell(list: Array) -> Dictionary:
	var n := list.size()
	var xs := PackedInt32Array()
	var ys := PackedInt32Array()
	var Xs := PackedFloat64Array()
	var Ys := PackedFloat64Array()
	var Zs := PackedFloat64Array()
	var lons := PackedFloat64Array()
	var lats := PackedFloat64Array()
	var qs := PackedInt32Array()
	var rs := PackedInt32Array()
	var e4s := PackedFloat64Array()
	var rims := PackedFloat64Array()
	var ffs := PackedFloat64Array()
	var sils := PackedFloat64Array()
	var flags := PackedByteArray()
	xs.resize(n)
	ys.resize(n)
	Xs.resize(n)
	Ys.resize(n)
	Zs.resize(n)
	lons.resize(n)
	lats.resize(n)
	qs.resize(n)
	rs.resize(n)
	e4s.resize(n)
	rims.resize(n)
	ffs.resize(n)
	sils.resize(n)
	flags.resize(n)
	for i in n:
		var rec: Dictionary = list[i]
		xs[i] = rec.x
		ys[i] = rec.y
		Xs[i] = rec.X
		Ys[i] = rec.Y
		Zs[i] = rec.Z
		lons[i] = rec.lon
		lats[i] = rec.lat
		qs[i] = rec.q
		rs[i] = rec.r
		var ev: float = rec.e
		e4s[i] = M.pow(ev, 4.0)
		var rm: float = rec.rim
		rims[i] = rm
		ffs[i] = rm * rm
		sils[i] = rec.sil
		var fl := 0
		if rec.seam:
			fl |= 1
		if rec.bevel:
			fl |= 2
		if rec.corner < 0.32:
			fl |= 4
		flags[i] = fl
	return { n = n, x = xs, y = ys, X = Xs, Y = Ys, Z = Zs, lon = lons, lat = lats, q = qs, r = rs, e4 = e4s, rim = rims, ff = ffs, sil = sils, fl = flags }

static func _glint_times(R: float, S, near: bool, pk: Dictionary) -> PackedFloat64Array:
	var key := "%s:%s:%d" % [R, S, 1 if near else 0]
	if _glint_cache.has(key):
		return _glint_cache[key]
	var n: int = pk.n
	var qs: PackedInt32Array = pk.q
	var rs: PackedInt32Array = pk.r
	var out := PackedFloat64Array()
	out.resize(n)
	for i in n:
		var qq: int = qs[i]
		var rr: int = rs[i]
		if glints(S, qq, rr):
			out[i] = glint_at(S, qq, rr)
		else:
			out[i] = -1.0
	_glint_cache[key] = out
	return out

static func _build_shell_side(nat, R: float, side: int) -> Dictionary:
	var N := int(ceil(R)) + 1
	var cap := (2 * N + 1) * (N + int(ceil(R * SA)) + 2)
	var xs := PackedInt32Array()
	var ys := PackedInt32Array()
	var Xs := PackedFloat64Array()
	var Ys := PackedFloat64Array()
	var Zs := PackedFloat64Array()
	var lons := PackedFloat64Array()
	var lats := PackedFloat64Array()
	var qs := PackedInt32Array()
	var rs := PackedInt32Array()
	var e4s := PackedFloat64Array()
	var rims := PackedFloat64Array()
	var ffs := PackedFloat64Array()
	var sils := PackedFloat64Array()
	var flags := PackedByteArray()
	xs.resize(cap)
	ys.resize(cap)
	Xs.resize(cap)
	Ys.resize(cap)
	Zs.resize(cap)
	lons.resize(cap)
	lats.resize(cap)
	qs.resize(cap)
	rs.resize(cap)
	e4s.resize(cap)
	rims.resize(cap)
	ffs.resize(cap)
	sils.resize(cap)
	flags.resize(cap)
	var cnt: int = nat.scifi_force_field_shell(xs, ys, Xs, Ys, Zs, lons, lats, qs, rs, e4s, rims, ffs, sils, flags, side, PackedFloat64Array([R, CA, SA, G, KY]))
	xs.resize(cnt)
	ys.resize(cnt)
	Xs.resize(cnt)
	Ys.resize(cnt)
	Zs.resize(cnt)
	lons.resize(cnt)
	lats.resize(cnt)
	qs.resize(cnt)
	rs.resize(cnt)
	e4s.resize(cnt)
	rims.resize(cnt)
	ffs.resize(cnt)
	sils.resize(cnt)
	flags.resize(cnt)
	return { n = cnt, x = xs, y = ys, X = Xs, Y = Ys, Z = Zs, lon = lons, lat = lats, q = qs, r = rs, e4 = e4s, rim = rims, ff = ffs, sil = sils, fl = flags }

static func shell(R: float) -> Dictionary:
	if _shells.has(R):
		return _shells[R]
	var nat = FX.native()
	if nat != null:
		_shells[R] = { near = _build_shell_side(nat, R, 1), far = _build_shell_side(nat, R, -1) }
		return _shells[R]
	var near := []
	var far := []
	var N := int(ceil(R)) + 1
	var W := 2 * N + 1
	var ids := [{}, {}]
	for y in range(-N, int(ceil(R * SA)) + 2):
		for x in range(-N, N + 1):
			var u: float = (x + 0.5) / R
			var vy: float = -(y + 0.5) / R
			var q: float = u * u + vy * vy
			if q > 1.0:
				continue
			var vz: float = sqrt(1.0 - q)
			for s in [1, -1]:
				var Y: float = vy * CA + s * vz * SA
				var Z: float = -vy * SA + s * vz * CA
				if Y < 0.0:
					continue
				var lon: float = M.atan2(u, Z)
				var lat: float = M.asin(minf(1.0, Y))
				var c := cell(lon * G, lat * G * KY)
				var eid: int = c.q * 1000 + c.r
				var rec := { x = x, y = y, X = u, Y = Y, Z = Z, lon = lon, lat = lat, q = c.q, r = c.r, id = eid, e = c.e, corner = c.corner, rim = 1.0 - vz, sil = (1.0 - sqrt(q)) * R }
				if s > 0:
					near.append(rec)
				else:
					far.append(rec)
				ids[0 if s > 0 else 1][(y + N) * W + x + N] = eid
	for li in 2:
		var list: Array = near if li == 0 else far
		var mp: Dictionary = ids[li]
		for rec in list:
			var rr = mp.get((rec.y + N) * W + rec.x + 1 + N)
			var dd = mp.get((rec.y + 1 + N) * W + rec.x + N)
			var ll = mp.get((rec.y + N) * W + rec.x - 1 + N)
			var uu = mp.get((rec.y - 1 + N) * W + rec.x + N)
			rec.seam = (rr != null and rr != rec.id) or (dd != null and dd != rec.id)
			rec.bevel = not rec.seam and ((ll != null and ll != rec.id) or (uu != null and uu != rec.id))
	_shells[R] = { near = _pack_shell(near), far = _pack_shell(far) }
	return _shells[R]

static func _to_screen(R: float, path: Array, u0: float, u1: float) -> Array:
	var pts := []
	for i in path.size():
		var lon: float = path[i][0]
		var lat: float = path[i][1]
		if lat < 0.03 or lat > 1.52 or absf(lon) > 1.5:
			break
		var pr := project(R, lon, lat)
		pts.append([pr[0], pr[1], pr[2], u0 + ((u1 - u0) * i) / (path.size() - 1.0)])
	return pts

static func cracks(R: float, seed, s: Dictionary) -> Array:
	var key := "%s:%s" % [R, seed]
	if _crack_cache.has(key):
		return _crack_cache[key]
	var rn = RNG.Rng.new(seed * 13 + 5)
	var out := []
	for i in 5:
		var a: float = (i / 5.0) * M.TAU + rn.range(-0.35, 0.35)
		var L: float = rn.range(0.42, 0.8)
		var path: Array = SH.bolt(rn, s.lon, s.lat, s.lon + (M.cos(a) * L) / M.cos(s.lat), s.lat + M.sin(a) * L, { jag = 0.2, depth = 4 })
		out.append(_to_screen(R, path, 0.0, 1.0))
		for f in SH.forks(rn, path, { count = rn.int_r(0, 2), len = L * 0.5, jag = 0.25, spread = 0.9 }):
			var j := -1
			for qi in path.size():
				if path[qi][0] == f[0][0] and path[qi][1] == f[0][1]:
					j = qi
					break
			var u0: float = maxf(0.0, float(j)) / (path.size() - 1.0)
			out.append(_to_screen(R, f, u0, u0 + 0.5))
	_crack_cache[key] = out
	return out

static func glints(S, q: int, r: int) -> bool:
	return RNG.rand(S, q, r, 3) < 0.2

static func glint_at(S, q: int, r: int) -> float:
	var g: float = RNG.rand(S, q, r) * 1.7
	return 1.0 + g if g < 1.4 else g - 1.4

static func ghosts(o: Dictionary, PAL: Array, R: float):
	var key := "%s:%s:%s:%s" % [R, o.seed, str(o.sparks), str(o.palette)]
	if _ghost_cache.has(key):
		return _ghost_cache[key]
	var W: float = META.size[0] - META.origin[0]
	var rn = RNG.Rng.new(o.seed)
	var gh = LIB.Ghosts.new(D, { ground = func(_x: float) -> float: return 0.0, sparks = o.sparks, box = [-70, -80, W - 6.0, 14] })
	for s in SHOTS:
		var hp := project(R, s.lon, s.lat)
		var hx: float = hp[0]
		var hy: float = hp[1]
		var n: float = 1.0 if s.big else 0.55
		var i := 0
		while i < 24.0 * n:
			var a: float = (-0.9 if s.big else -0.55) + rn.range(-0.7, 0.65)
			var sp: float = rn.range(100, 280) * (0.7 + 0.3 * n)
			gh.add(s.t + rn.range(0, 0.02), SIM.P.SPARK, hx, hy, M.cos(a) * sp, M.sin(a) * sp - 30.0, rn.range(0.25, 0.75))
			i += 1
		i = 0
		while i < 7.0 * n:
			var a: float = -0.9 + rn.range(-1.2, 1.2)
			var sp: float = rn.range(30, 90)
			gh.add(s.t + rn.range(0, 0.05), SIM.P.MOTE, hx, hy, M.cos(a) * sp, M.sin(a) * sp - 15.0, rn.range(0.3, 0.6), rn.pick([PAL[5], PAL[6], PAL[4]]), 0.7)
			i += 1
		i = 0
		while i < 3.0 * n:
			gh.add(s.t + 0.04 + i * 0.07, SIM.P.STAR, hx + rn.range(-6, 6), hy + rn.range(-5, 5), 0.0, -4.0, rn.range(0.3, 0.5), PAL[6], rn.range(1, 2))
			i += 1
		i = 0
		while i < 3.0 * n:
			gh.add(s.t + 0.03 + i * 0.04, SIM.P.SMOKE, hx + 2.0 + rn.range(-2, 2), hy - 1.0, rn.range(8, 22), rn.range(-14, -4), rn.range(0.9, 1.3), C.hex("#5b5f78"), rn.range(2.2, 3.4))
			i += 1
	for rr in 12:
		for qq in range(-14, 15):
			if not glints(o.seed, qq, rr):
				continue
			var lon: float = (S3 * (qq + rr / 2.0)) / G
			var lat: float = (1.5 * rr) / (G * KY)
			var pr := project(R, lon, lat)
			if pr[2] < 0.25 or lat < 0.15 or lat > 1.45 or absf(lon) > 1.3:
				continue
			gh.add(glint_at(o.seed, qq, rr) + 0.03, SIM.P.STAR, pr[0], pr[1], 0.0, -3.0, 0.4, PAL[6], 1.4 + RNG.rand(qq, rr, 9))
	_ghost_cache[key] = gh
	return gh

static func draw_shell(p, t: float, o: Dictionary, PAL: Array, near: bool) -> void:
	var R: float = o.radius
	var S = o.seed
	var ph: float = t / D
	var sh := shell(R)
	var pk: Dictionary = sh.near if near else sh.far
	var gt: PackedFloat64Array = _glint_times(R, S, near, pk)
	var active_n := 0
	var s0_nx := 0.0
	var s0_ny := 0.0
	var s0_nz := 0.0
	var s0_age := 2.0
	var s0_f := 0.0
	var s0_k := 0.0
	var s0_hr := 0.0
	var s0_hpow := 0.0
	var s1_nx := 0.0
	var s1_ny := 0.0
	var s1_nz := 0.0
	var s1_age := 2.0
	var s1_f := 0.0
	var s1_k := 0.0
	var s1_hr := 0.0
	var s1_hpow := 0.0
	for i in SHOTS.size():
		var s: Dictionary = SHOTS[i]
		var age: float = LIB.since(t, s.t, D)
		if age >= 1.0:
			continue
		var nv: Array = s.N
		var is_big: bool = s.big
		var fv: float = 0.06 + 3.1 * age
		var kv: float = (1.0 - age) * (1.0 if is_big else 0.7)
		var hrv: float = 0.3 if is_big else 0.17
		var hpw: float = pow(1.0 - age / 0.55, 1.5) if age < 0.55 else 0.0
		if active_n == 0:
			s0_nx = nv[0]
			s0_ny = nv[1]
			s0_nz = nv[2]
			s0_age = age
			s0_f = fv
			s0_k = kv
			s0_hr = hrv
			s0_hpow = hpw
		else:
			s1_nx = nv[0]
			s1_ny = nv[1]
			s1_nz = nv[2]
			s1_age = age
			s1_f = fv
			s1_k = kv
			s1_hr = hrv
			s1_hpow = hpw
		active_n += 1
	var sk: float = clampf((ph - 0.72) / 0.26, 0.0, 1.0)
	var scan_lat: float = -0.2 + sk * 2.0
	var scan_k: float = sin(PI * sk)
	var has_scan: bool = scan_k > 0.0
	var n: int = pk.n
	var xs: PackedInt32Array = pk.x
	var ys: PackedInt32Array = pk.y
	var Xs: PackedFloat64Array = pk.X
	var Ys: PackedFloat64Array = pk.Y
	var Zs: PackedFloat64Array = pk.Z
	var lons: PackedFloat64Array = pk.lon
	var lats: PackedFloat64Array = pk.lat
	var e4s: PackedFloat64Array = pk.e4
	var rims: PackedFloat64Array = pk.rim
	var ffs: PackedFloat64Array = pk.ff
	var sils: PackedFloat64Array = pk.sil
	var flags: PackedByteArray = pk.fl
	var p2: int = PAL[2]
	var p3: int = PAL[3]
	var p4: int = PAL[4]
	var p5: int = PAL[5]
	var p6: int = PAL[6]
	var white: int = C.WHITE
	var ph_tau: float = ph * M.TAU
	var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
	if direct:
		var nat = p._get_nat()
		if nat != null:
			var pal_p := PackedInt32Array()
			pal_p.resize(PAL.size())
			for pi_i in PAL.size():
				pal_p[pi_i] = int(PAL[pi_i])
			var pi_a := PackedInt32Array([n, p.w, p.h, p.ox, p.oy, active_n, 1 if near else 0])
			var pf_a := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, ph_tau, scan_lat, scan_k, s0_nx, s0_ny, s0_nz, s0_f, s0_k, s0_age, s0_hr, s0_hpow, s1_nx, s1_ny, s1_nz, s1_f, s1_k, s1_age, s1_hr, s1_hpow])
			var sp: int = nat.scifi_force_field_dome(p.C, p.L, p.frame.light_x0, p.frame.light_x1, xs, ys, Xs, Ys, Zs, lons, lats, e4s, rims, ffs, sils, flags, gt, pal_p, pi_a, pf_a)
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var cbuf: PackedInt32Array = p.C
	var lbuf: PackedInt32Array = p.L
	var lx0: PackedInt32Array = p.frame.light_x0
	var lx1: PackedInt32Array = p.frame.light_x1
	var pw: int = p.w
	var ph_h: int = p.h
	var pox: int = p.ox
	var poy: int = p.oy
	var ptx: float = p.tx
	var pty: float = p.ty
	var pfx: float = p.fx
	var fd: float = p.fade
	var lk: float = fd * p.lightK
	var bayer: PackedFloat64Array = p.BAYER
	var p4r: float = float(p4 & 255)
	var p4g: float = float((p4 >> 8) & 255)
	var p4b: float = float((p4 >> 16) & 255)
	var ly_min: int = ph_h
	var ly_max: int = -1
	for i in n:
		var ff: float = ffs[i]
		var rp := 0.0
		var hot := 0.0
		if active_n > 0:
			var vx: float = Xs[i]
			var vy: float = Ys[i]
			var vz: float = Zs[i]
			var dot0: float = clampf(vx * s0_nx + vy * s0_ny + vz * s0_nz, -1.0, 1.0)
			var d0: float = acos(dot0)
			var u0: float = (d0 - s0_f) / 0.15
			rp = exp(-(u0 * u0)) * s0_k
			if d0 < s0_f:
				var rp2: float = 0.22 * s0_k * s0_k * (1.0 - d0 / s0_f)
				if rp2 > rp:
					rp = rp2
			if s0_age < 0.55 and d0 < s0_hr:
				hot = 2.0 if (s0_age < 0.07 and d0 < s0_hr * 0.75) else s0_hpow * (1.1 - (0.6 * d0) / s0_hr)
			if active_n > 1:
				var dot1: float = clampf(vx * s1_nx + vy * s1_ny + vz * s1_nz, -1.0, 1.0)
				var d1: float = acos(dot1)
				var u1: float = (d1 - s1_f) / 0.15
				var rp3: float = exp(-(u1 * u1)) * s1_k
				if rp3 > rp:
					rp = rp3
				if d1 < s1_f:
					var rp4: float = 0.22 * s1_k * s1_k * (1.0 - d1 / s1_f)
					if rp4 > rp:
						rp = rp4
				if s1_age < 0.55 and d1 < s1_hr:
					var h1: float = 2.0 if (s1_age < 0.07 and d1 < s1_hr * 0.75) else s1_hpow * (1.1 - (0.6 * d1) / s1_hr)
					if h1 > hot:
						hot = h1
		var gl := 0.0
		var gtv: float = gt[i]
		if gtv >= 0.0:
			var ga: float = fmod(fmod(t - gtv, D) + D, D)
			if ga < 0.45:
				gl = 1.0 - ga / 0.45
		var sc := 0.0
		if has_scan:
			var su: float = (lats[i] - scan_lat) / 0.09
			sc = scan_k * exp(-(su * su))
		var qx: int = xs[i]
		var qy: int = ys[i]
		var fl: int = flags[i]
		var is_seam: bool = (fl & 1) != 0
		if not direct:
			if not near:
				if is_seam:
					p.blend(qx + 0.5, qy + 0.5, p5 if rp > 0.3 else p3, clampf(0.18 + 0.25 * ff + 0.6 * rp + 0.3 * sc, 0.0, 1.0))
				else:
					p.blend(qx + 0.5, qy + 0.5, p2, 0.04 + 0.06 * ff + 0.15 * rp)
				continue
			if sils[i] < 1.15:
				var lit: float = -Xs[i] * 0.55 + Ys[i] * 0.85
				p.px(qx, qy, white if rp > 0.4 or lit > 0.8 else (p6 if lit > 0.3 else p5))
				p.light(qx, qy, p4, 0.3)
				continue
			if hot >= 2.0:
				p.px(qx, qy, p6 if is_seam else white)
				continue
			if is_seam:
				var I: float = 0.12 + 0.5 * ff + 0.08 * sin(lons[i] * 2.3 + lats[i] * 3.0 - ph_tau) + (0.18 if (fl & 4) != 0 else 0.0) + 0.9 * gl + 0.7 * sc + 1.3 * rp + hot
				var c: int = white if gl > 0.6 or rp > 0.55 or hot > 0.5 else (p6 if I > 0.8 else (p5 if I > 0.55 else p4))
				if I > 0.36:
					p.px(qx, qy, c)
				else:
					p.blend(qx + 0.5, qy + 0.5, c, 0.3 + I)
				p.light(qx, qy, p4, 0.04 + 0.08 * I)
			else:
				var is_bevel: bool = (fl & 2) != 0
				var a: float = 0.05 + 0.34 * ff * rims[i] + 0.1 * e4s[i] + (0.12 + 0.2 * ff if is_bevel else 0.0) + 0.35 * gl + 0.1 * sc + 0.3 * rp + 0.6 * hot
				var c: int = white if hot > 0.6 else (p6 if hot > 0.3 or gl > 0.5 else (p5 if rp > 0.4 or is_bevel else (p4 if ff > 0.5 else p3)))
				p.blend(qx + 0.5, qy + 0.5, c, clampf(a, 0.0, 1.0))
				if rp > 0.1 or hot > 0.0 or gl > 0.0:
					p.light(qx, qy, p4, 0.06 * (rp + hot + gl))
			continue
		var sx: int = int(floor(ptx + (float(qx) + 0.5) * pfx))
		var sy: int = int(floor(pty + float(qy) + 0.5))
		var rx: int = sx - pox
		var ry: int = sy - poy
		if rx < 0 or ry < 0 or rx >= pw or ry >= ph_h:
			continue
		var idx: int = ry * pw + rx
		if not near:
			var bc: int = (p5 if rp > 0.3 else p3) if is_seam else p2
			var ba: float = (clampf(0.18 + 0.25 * ff + 0.6 * rp + 0.3 * sc, 0.0, 1.0) if is_seam else (0.04 + 0.06 * ff + 0.15 * rp)) * fd
			if ba > 0.004:
				var dd: int = cbuf[idx]
				if dd == 0:
					cbuf[idx] = ((int(ba * 255.0) & 255) << 24) | (bc & 0xFFFFFF)
				else:
					var da: float = float((dd >> 24) & 255) / 255.0
					var oa: float = ba + da * (1.0 - ba)
					var kb: float = ba / oa
					var ik: float = 1.0 - kb
					var cr: int = int(float((bc >> 16) & 255) * kb + float((dd >> 16) & 255) * ik) & 255
					var cg: int = int(float((bc >> 8) & 255) * kb + float((dd >> 8) & 255) * ik) & 255
					var cb: int = int(float(bc & 255) * kb + float(dd & 255) * ik) & 255
					cbuf[idx] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
			continue
		var lk_v := 0.0
		if sils[i] < 1.15:
			var lit: float = -Xs[i] * 0.55 + Ys[i] * 0.85
			if fd >= 1.0 or fd > bayer[((sy & 3) << 2) | (sx & 3)]:
				cbuf[idx] = white if rp > 0.4 or lit > 0.8 else (p6 if lit > 0.3 else p5)
			lk_v = 0.3 * lk
		elif hot >= 2.0:
			if fd >= 1.0 or fd > bayer[((sy & 3) << 2) | (sx & 3)]:
				cbuf[idx] = p6 if is_seam else white
		elif is_seam:
			var I: float = 0.12 + 0.5 * ff + 0.08 * sin(lons[i] * 2.3 + lats[i] * 3.0 - ph_tau) + (0.18 if (fl & 4) != 0 else 0.0) + 0.9 * gl + 0.7 * sc + 1.3 * rp + hot
			var c: int = white if gl > 0.6 or rp > 0.55 or hot > 0.5 else (p6 if I > 0.8 else (p5 if I > 0.55 else p4))
			if I > 0.36:
				if fd >= 1.0 or fd > bayer[((sy & 3) << 2) | (sx & 3)]:
					cbuf[idx] = c
			else:
				var ba2: float = (0.3 + I) * fd
				if ba2 > 0.004:
					var dd2: int = cbuf[idx]
					if dd2 == 0:
						cbuf[idx] = ((int(ba2 * 255.0) & 255) << 24) | (c & 0xFFFFFF)
					else:
						var da2: float = float((dd2 >> 24) & 255) / 255.0
						var oa2: float = ba2 + da2 * (1.0 - ba2)
						var kb2: float = ba2 / oa2
						var ik2: float = 1.0 - kb2
						var cr2: int = int(float((c >> 16) & 255) * kb2 + float((dd2 >> 16) & 255) * ik2) & 255
						var cg2: int = int(float((c >> 8) & 255) * kb2 + float((dd2 >> 8) & 255) * ik2) & 255
						var cb2: int = int(float(c & 255) * kb2 + float(dd2 & 255) * ik2) & 255
						cbuf[idx] = ((int(oa2 * 255.0) & 255) << 24) | (cr2 << 16) | (cg2 << 8) | cb2
			lk_v = (0.04 + 0.08 * I) * lk
		else:
			var is_bevel: bool = (fl & 2) != 0
			var a: float = 0.05 + 0.34 * ff * rims[i] + 0.1 * e4s[i] + (0.12 + 0.2 * ff if is_bevel else 0.0) + 0.35 * gl + 0.1 * sc + 0.3 * rp + 0.6 * hot
			var c: int = white if hot > 0.6 else (p6 if hot > 0.3 or gl > 0.5 else (p5 if rp > 0.4 or is_bevel else (p4 if ff > 0.5 else p3)))
			var ba3: float = clampf(a, 0.0, 1.0) * fd
			if ba3 > 0.004:
				var dd3: int = cbuf[idx]
				if dd3 == 0:
					cbuf[idx] = ((int(ba3 * 255.0) & 255) << 24) | (c & 0xFFFFFF)
				else:
					var da3: float = float((dd3 >> 24) & 255) / 255.0
					var oa3: float = ba3 + da3 * (1.0 - ba3)
					var kb3: float = ba3 / oa3
					var ik3: float = 1.0 - kb3
					var cr3: int = int(float((c >> 16) & 255) * kb3 + float((dd3 >> 16) & 255) * ik3) & 255
					var cg3: int = int(float((c >> 8) & 255) * kb3 + float((dd3 >> 8) & 255) * ik3) & 255
					var cb3: int = int(float(c & 255) * kb3 + float(dd3 & 255) * ik3) & 255
					cbuf[idx] = ((int(oa3 * 255.0) & 255) << 24) | (cr3 << 16) | (cg3 << 8) | cb3
			if rp > 0.1 or hot > 0.0 or gl > 0.0:
				lk_v = 0.06 * (rp + hot + gl) * lk
		if lk_v > 0.004:
			var dl: int = lbuf[idx]
			var lr: int = int(minf(255.0, float(dl & 255) + p4r * lk_v))
			var lg: int = int(minf(255.0, float((dl >> 8) & 255) + p4g * lk_v))
			var lb: int = int(minf(255.0, float((dl >> 16) & 255) + p4b * lk_v))
			lbuf[idx] = (255 << 24) | (lb << 16) | (lg << 8) | lr
			if rx < lx0[ry]:
				lx0[ry] = rx
			if rx > lx1[ry]:
				lx1[ry] = rx
			if ry < ly_min:
				ly_min = ry
			if ry > ly_max:
				ly_max = ry
	if ly_min <= ly_max:
		if ly_min < p.frame.light_y0:
			p.frame.light_y0 = ly_min
		if ly_max > p.frame.light_y1:
			p.frame.light_y1 = ly_max
		p.frame.has_light = true

static func draw_foot(p, t: float, PAL: Array, R: float, near: bool) -> void:
	var keep := func(g: float) -> bool: return (M.sin(g) >= 0.0) == near
	SIM.band_half(p, 0, 0, R + 1, SA, 2.0, 1.0, [PAL[1], PAL[3], PAL[5], PAL[6]], 1 if near else -1)
	for i in 10:
		var g := (i / 10.0) * M.TAU + 0.31
		if not keep.call(g):
			continue
		var x: float = M.cos(g) * (R - 0.5)
		var y: float = M.sin(g) * R * SA
		var k := 0.5 + 0.5 * M.cos(M.TAU * (2.0 * (t / D) - i / 10.0))
		p.px(x - 1.0, y, PAL[2])
		p.px(x + 1.0, y, PAL[2])
		p.px(x, y, C.WHITE if k > 0.6 else PAL[5])
		p.glow(x, y, 6.0 + 4.0 * k, PAL[4], (0.25 if near else 0.15) * (0.4 + k))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var R: float = o.radius
	var x := -R
	while x <= R:
		p.glow(x, -1, 22, PAL[3], 0.1)
		x += R / 3.0
	draw_foot(p, t, PAL, R, false)
	draw_shell(p, t, o, PAL, false)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var SP: Array = C.fit(o.sparks, 4)
	var R: float = o.radius
	var W: float = META.size[0] - META.origin[0]
	draw_shell(p, t, o, PAL, true)
	draw_foot(p, t, PAL, R, true)
	for s in SHOTS:
		var age: float = LIB.since(t, s.t, D)
		var hp := project(R, s.lon, s.lat)
		var hx: float = hp[0]
		var hy: float = hp[1]
		var n: float = 1.0 if s.big else 0.6
		if s.big and age < 0.9:
			var fade: float = 1.0 - M.smooth(0.35, 0.9, age)
			var reach: float = M.clamp(age / 0.09)
			for pass_i in 2:
				for c in cracks(R, o.seed, s):
					var i := 1
					while i < c.size():
						var u: float = c[i][3]
						var ok: bool = u <= reach and c[i - 1][2] >= 0.05 and c[i][2] >= 0.05
						if ok:
							var x0: float = c[i - 1][0]
							var y0: float = c[i - 1][1]
							var x1: float = c[i][0]
							var y1: float = c[i][1]
							var k: float = fade * (1.2 - u * 0.4)
							if pass_i == 0:
								if age < 0.32:
									for off in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
										p.line(x0 + off[0], y0 + off[1], x1 + off[0], y1 + off[1], PAL[6] if age < 0.12 else PAL[5], k * (1.0 - age / 0.32))
							else:
								p.line(x0, y0, x1, y1, C.WHITE if age < 0.12 + u * 0.08 else (PAL[6] if age < 0.3 + u * 0.1 else PAL[5]), k)
								if i % 3 == 0:
									p.glow(x1, y1, 6, PAL[4], 0.35 * fade * (1.0 - u * 0.5))
						i += 1
		var tk: float = (t - (s.t - 0.1)) / 0.1
		if tk >= 0.0 and tk < 1.0:
			var sx: float = W - 3.0
			var sy: float = hy - 12.0
			var L: float = sqrt(M.pow(sx - hx, 2.0) + M.pow(sy - hy, 2.0))
			var at := func(d: float) -> Array:
				return [sx + ((hx - sx) * maxf(0.0, d)) / L, sy + ((hy - sy) * maxf(0.0, d)) / L]
			var h: float = L * tk
			var pt: Array = at.call(h)
			var p2: Array = at.call(h - 2.0)
			var p7: Array = at.call(h - 7.0)
			var p16: Array = at.call(h - 16.0)
			p.line(p16[0], p16[1], p7[0], p7[1], SP[3])
			p.line(p7[0], p7[1], p2[0], p2[1], SP[1])
			p.line(p2[0], p2[1], pt[0], pt[1], SP[0])
			p.px(pt[0], pt[1], C.WHITE)
			p.glow(pt[0], pt[1], 9, SP[1], 0.55)
		if age < 0.14:
			SIM.sparkle(p, hx, hy, (7.0 * (1.0 - age / 0.14) + 1.0) * n, PAL[6], PAL[5], 0.4)
		LIB.flash(p, t, s.t, hx, hy, 56.0 * n, PAL[4], 0.45, 0.45)
		LIB.flash(p, t, s.t, hx, hy, 12.0, C.WHITE, 0.5 * n, 0.08)
		LIB.flash(p, t, s.t, hx + 3.0, hy, 22.0, SP[1], 0.4 * n, 0.15)
	var a0: float = LIB.since(t, SHOTS[0].t, D)
	p.glow(0, -R * 0.45, R * 1.3, PAL[3], 0.11 + 0.1 * maxf(0.0, 1.0 - a0 * 2.0))
	ghosts(o, PAL, R).at(t).draw(p)
