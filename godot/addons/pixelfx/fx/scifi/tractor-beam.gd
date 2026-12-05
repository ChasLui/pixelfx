const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Tractor beam",
	desc = "A hovering pod projects a cone of light to the floor; rocks tear loose in puffs of dust and spiral up spinning into the lens while rings of light climb the beam.",
	tags = ["scifi", "beam", "tractor", "lift", "abduct", "debris", "ground", "loop"],
	size = Vector2i(120, 132),
	origin = Vector2i(60, 114),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#06161a", "#0b2e33", "#11505a", "#1a7f84", "#2bb5a8", "#7ef0c8", "#d6fff0", "#ffffff"],
		hull = ["#0d0f17", "#1c2030", "#2e3448", "#4a5470", "#7a86a8", "#b8c4e0"],
		stone = ["#1a1622", "#2e2838", "#4a4258", "#6d6480", "#9a90aa"],
		seed = 9,
	},
}

const D := 3.0
const LENS := -84.0
const TOPW := 5.5
const BOTW := 32.0
const POP := 0.1
const HOVER := 0.32
const RISE := 1.4
const LIFE := 1.82

static var _cache := {}
static var _beam := {}
static var _floor := {}

static func beam_tables() -> Dictionary:
	if not _beam.is_empty():
		return _beam
	var y0 := int(ceil(LENS + 3.0))
	var lo := PackedInt32Array()
	var row := PackedInt32Array()
	var vp := PackedFloat64Array()
	var qs := PackedFloat64Array()
	var p1 := PackedFloat64Array()
	var p4 := PackedFloat64Array()
	for y in range(y0, 0):
		var w: float = half(y)
		var v: float = (y - LENS) / -LENS
		vp.append(M.pow(1.0 - v, 1.6))
		row.append(qs.size())
		var l: int = int(floor(-w)) - 1
		lo.append(l)
		for x in range(l, int(ceil(w)) + 1):
			var q: float = absf(x + 0.5) / w
			qs.append(q)
			p1.append(M.pow(1.0 - q, 2.0))
			p4.append(M.pow(q, 4.0))
	_beam = { y0 = y0, lo = lo, row = row, vp = vp, q = qs, p1 = p1, p4 = p4 }
	return _beam

static func floor_tables() -> Dictionary:
	if not _floor.is_empty():
		return _floor
	var d := PackedFloat64Array()
	var al := PackedFloat64Array()
	for y in range(-6, 7):
		for x in range(-int(BOTW), int(BOTW) + 1):
			var dd: float = sqrt(M.pow((x + 0.5) / BOTW, 2.0) + M.pow((y + 0.5) / 5.5, 2.0))
			var aa := 0.0
			if dd <= 1.0:
				aa = 0.2 + 0.55 * M.pow(1.0 - dd, 1.5)
			d.append(dd)
			al.append(aa)
	_floor = { d = d, a = al }
	return _floor

static func half(y: float) -> float:
	return M.lerp(BOTW, TOPW, M.clamp(y / LENS))

static func haul(r0: float, th0: float, dir: int, turns: float, k: float) -> Array:
	var s: float = M.pow(M.clamp(k), 1.8)
	var y: float = M.lerp(-2.0, LENS + 5.0, s)
	var th: float = th0 + dir * M.TAU * turns * s
	var rr: float = r0 * (half(y) / BOTW) * (1.0 - 0.5 * s)
	return [M.cos(th) * rr, y, M.sin(th)]

static func rock_at(r: Dictionary, age: float) -> Dictionary:
	var lift: float = M.clamp((age - POP - HOVER) / RISE)
	if lift > 0.0:
		var h0 := haul(r.r0, r.th0, r.dir, 1.3, lift)
		var h1 := haul(r.r0, r.th0, r.dir, 1.3, lift - 0.07)
		return { x = h0[0], y = h0[1], z = h0[2], px = h1[0], py = h1[1], size = r.s * (1.0 - 0.6 * M.pow(lift, 2.5)), a = r.a0 + r.va * age * (0.3 + lift * 2.0), lift = lift }
	var y: float = M.lerp(3.0, -2.0, age / POP) if age < POP else -2.0 - 2.0 * M.smooth(0.0, HOVER, age - POP)
	var wob: float = M.sin(age * 55.0 + r.th0 * 9.0) * 0.7 if age > POP else 0.0
	return { x = M.cos(r.th0) * r.r0 + wob, y = y, z = 1.0, size = r.s, a = r.a0 + r.va * age * 0.3, lift = 0.0 }

static func rock(p, q: Dictionary, rr: Dictionary, ST: Array, PAL: Array, back: bool) -> void:
	var n := 6
	var R: float = maxf(0.9, q.size)
	var ca := M.cos(q.a)
	var sa := M.sin(q.a)
	var lit: int = C.mix(ST[4], PAL[6], 0.3 + 0.6 * q.lift)
	var rad := func(ang: float) -> float:
		var f: float = LIB.jmod((ang / M.TAU) * n, float(n))
		var i := int(floor(f))
		var k := f - i
		return R * (0.75 + 0.35 * M.lerp(RNG.rand(rr.id, i), RNG.rand(rr.id, (i + 1) % n), k))
	if q.lift > 0.15 and not back:
		p.line(q.px, q.py, q.x, q.y, func(u: float, _v: float) -> int: return PAL[5] if u > 0.6 else PAL[3], func(u: float, _v: float) -> float: return 0.7 * u)
		for i in range(1, 4):
			p.disc(M.lerp(q.x, q.px, i / 3.0), M.lerp(q.y, q.py, i / 3.0) + 1.0, R * (0.5 + 0.25 * i), C.mix(ST[3], PAL[5], 0.4), 0.22 * (1.0 - i / 4.0) * q.lift)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_tractor(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array(ST), PackedInt32Array([0]), PackedFloat64Array([0.0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 3, 1 if back else 0, int(rr.id)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, float(q.x), float(q.y), float(q.a), float(q.size), float(q.lift)]))
	else:
		p.shade(q.x - R - 2.0, q.y - R - 2.0, q.x + R + 2.0, q.y + R + 2.0, func(x: float, y: float, out) -> void:
			var dx: float = x - q.x
			var dy: float = y - q.y
			var u: float = dx * ca + dy * sa
			var v: float = -dx * sa + dy * ca
			var d: float = sqrt(u * u + v * v)
			var e: float = rad.call(M.atan2(v, u))
			if d > e + 0.8:
				return
			if d > e:
				out.c = ST[0]
			elif back:
				out.c = ST[3] if dy < -0.3 * R else ST[1]
			elif dy < -0.45 * R:
				out.c = C.WHITE if q.lift > 0.35 and d > e - 1.0 else lit
			elif dy < -0.1 * R:
				out.c = ST[4] if dx < 0.0 else ST[3]
			elif dy > 0.35 * R:
				out.c = ST[1]
			else:
				out.c = ST[2]
		)
	if not back and q.lift > 0.0:
		p.glow(q.x, q.y - R, 5.0 + R, PAL[5], 0.25 * q.lift)

static func pod(p, t: float, PAL: Array, H: Array, y0: float) -> void:
	var y: float = M.jround(y0)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_tractor(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array([0]), PackedInt32Array(H), PackedFloat64Array([0.0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 2]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, y0]))
		for i in 6:
			var lx := -15.0 + i * 6.0
			var kk := 0.5 + 0.5 * M.cos(M.TAU * (4.0 * (t / D) - i / 6.0))
			p.px(lx, y + 1.0, C.WHITE if kk > 0.7 else (PAL[5] if kk > 0.35 else PAL[2]))
			if kk > 0.5:
				p.glow(lx, y + 1.0, 5, PAL[5], 0.35 * kk)
		return
	p.shade(-21, y - 12, 21, y + 6, func(x: float, yy: float, out) -> void:
		var dy: float = yy - y
		var cx: float = x / 8.5
		var cy: float = (dy + 5.0) / 6.0
		if cy < 0.0 and cx * cx + cy * cy <= 1.0:
			var d := cx * cx + cy * cy
			var l := -cx * 0.6 - cy * 0.8
			out.c = H[0] if d > 0.8 else (C.WHITE if l > 0.85 else (PAL[6] if l > 0.6 else (PAL[4] if l > 0.2 else PAL[3])))
			return
		var hx: float = x / 20.0
		var hy: float = (dy + 0.5) / 4.5
		if dy <= 0.0 and hx * hx + hy * hy <= 1.0:
			var d := hx * hx + hy * hy
			var l := -hx * 0.55 - hy * 0.7
			out.c = H[0] if d > 0.88 else (H[1] if dy == -2.0 else (H[5] if l > 0.55 else (H[4] if l > 0.25 else (H[3] if l > -0.1 else H[2]))))
			return
		var w: float = 19.5 - dy * 2.4
		if dy > 0.0 and dy <= 5.0 and absf(x) <= w:
			out.c = H[0] if absf(x) > w - 1.0 else (H[2] if dy == 1.0 else (PAL[3] if dy >= 4.0 and absf(x) < 9.0 else H[1]))
	)
	for i in 6:
		var lx := -15.0 + i * 6.0
		var kk := 0.5 + 0.5 * M.cos(M.TAU * (4.0 * (t / D) - i / 6.0))
		p.px(lx, y + 1.0, C.WHITE if kk > 0.7 else (PAL[5] if kk > 0.35 else PAL[2]))
		if kk > 0.5:
			p.glow(lx, y + 1.0, 5, PAL[5], 0.35 * kk)
	p.ellipse(0, y + 5.5, 7.5, 2.2, func(d: float, _ang: float) -> int:
		return C.WHITE if d < 0.45 else (PAL[6] if d < 0.75 else (PAL[5] if d < 0.9 else PAL[3])))

static func hoop(p, y: float, rx: float, c, back: bool) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_tractor(p.C, p.L, p._lx0, p._lx1, PackedInt32Array([0]), PackedInt32Array([0]), PackedInt32Array([0]), PackedFloat64Array([0.0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 4, 1 if back else 0, int(c)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, y, rx]))
		return
	var ry: float = rx * 0.17
	var n := int(ceil(rx * 7.0))
	for i in n:
		var g := (i / float(n)) * M.TAU
		var s := M.sin(g)
		if (s >= 0.0) == back:
			continue
		p.px(M.cos(g) * rx, y + s * ry, c)

static func setup(o: Dictionary):
	var key := "%s:%s:%s" % [o.seed, str(o.palette), str(o.stone)]
	if _cache.has(key):
		return _cache[key]
	var PAL: Array = C.fit(o.palette, 8)
	var ST: Array = C.fit(o.stone, 5)
	var band := PackedFloat64Array()
	band.resize(4)
	for s in 4:
		band[s] = (RNG.rand(o.seed, s, 7) - 0.5) * 1.4
	var rn = RNG.Rng.new(o.seed)
	var rocks := []
	for i in 7:
		rocks.append({ id = i + o.seed * 31, born = (i / 7.0) * D + rn.range(-0.06, 0.06), r0 = rn.range(8, 25), th0 = (PI if i % 2 == 0 else 0.0) + rn.range(-0.45, 0.45), dir = rn.sign_r(), s = rn.range(2.4, 4.4), a0 = rn.range(0, M.TAU), va = rn.range(-7, 7) })
	var gh = LIB.Ghosts.new(D, { ground = func(_x: float) -> float: return 0.0, box = [-58, -112, 58, 14] })
	for r in rocks:
		var x: float = M.cos(r.th0) * r.r0
		for i in 5:
			gh.add(r.born + 0.02, SIM.P.DUST, x + rn.range(-3, 3), -1, rn.range(-34, 34), -rn.range(8, 26), rn.range(0.5, 0.9), C.mix(ST[3], PAL[4], 0.3), rn.range(2.2, 3.6))
		for i in 6:
			gh.add(r.born + 0.02, SIM.P.GRIT, x + rn.range(-2, 2), -2, rn.range(-45, 45), -rn.range(60, 150), rn.range(0.5, 0.9), rn.pick([ST[2], ST[3], ST[4]]), 2 if rn.chance(0.3) else 1)
	for i in 16:
		var s := rn.sign_r()
		gh.add(rn.range(0, D), SIM.P.DUST, s * rn.range(14, 34), -rn.range(0, 3), -s * rn.range(6, 22), -rn.range(4, 14), rn.range(0.9, 1.5), C.mix(ST[3], PAL[5], 0.3), rn.range(2.6, 4.4))
	_cache[key] = { pal = PAL, st = ST, rocks = rocks, g = gh, band = band }
	return _cache[key]

static func draw_back(p, t: float, o: Dictionary) -> void:
	var su = setup(o)
	var PAL: Array = su.pal
	var ST: Array = su.st
	var rocks: Array = su.rocks
	var gh = su.g
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_tractor(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array(ST), PackedInt32Array([0]), su.band, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK]))
	else:
		var FT := floor_tables()
		var fd: PackedFloat64Array = FT.d
		var fa: PackedFloat64Array = FT.a
		var j := 0
		for y in range(-6, 7):
			for x in range(-int(BOTW), int(BOTW) + 1):
				var d: float = fd[j]
				if d <= 1.0:
					p.blend(x + 0.5, y + 0.5, PAL[6] if d < 0.35 else PAL[5], fa[j])
				j += 1
		hoop(p, 0, BOTW + 1.0, PAL[5], true)
	gh.at(t).draw(p, "back")
	for r in rocks:
		var age: float = LIB.since(t, r.born, D)
		if age >= LIFE:
			continue
		var q: Dictionary = rock_at(r, age)
		if q.z < 0.0 and q.lift > 0.0:
			rock(p, q, r, ST, PAL, true)

static func draw(p, t: float, o: Dictionary) -> void:
	var su = setup(o)
	var PAL: Array = su.pal
	var ST: Array = su.st
	var rocks: Array = su.rocks
	var gh = su.g
	var H: Array = C.fit(o.hull, 6)
	var ph: float = t / D
	var pod_y: float = LENS - 5.0 + 1.5 * M.sin(M.TAU * 2.0 * ph)
	var used_beam := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_scifi_tractor(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array(ST), PackedInt32Array(H), su.band, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			used_beam = true
	if not used_beam:
		var BT := beam_tables()
		var y0: int = BT.y0
		var tlo: PackedInt32Array = BT.lo
		var trow: PackedInt32Array = BT.row
		var tvp: PackedFloat64Array = BT.vp
		var tq: PackedFloat64Array = BT.q
		var tp1: PackedFloat64Array = BT.p1
		var tp4: PackedFloat64Array = BT.p4
		var band: PackedFloat64Array = su.band
		var curb := PackedFloat64Array()
		curb.resize(4)
		for s in 4:
			curb[s] = 0.12 * M.sin(M.TAU * ph + s * 1.7)
		for y in range(y0, 0):
			var ri: int = y - y0
			var w: float = half(y)
			var v: float = (y - LENS) / -LENS
			var pv: float = tvp[ri]
			var hi: float = 1.0 + 1.2 / w
			var rim: float = 1.0 - 1.0 / w
			var pulse: bool = LIB.jmod(v * 3.2 + ph * 6.0, 1.0) < 0.08
			var base: int = trow[ri]
			var l: int = tlo[ri]
			for i in int(ceil(w)) + 1 - l:
				var x: int = l + i
				var j: int = base + i
				var q: float = tq[j]
				if q > hi:
					continue
				if q > 1.0:
					p.dot(x, y, PAL[4], 0.6 - 0.3 * v)
				elif q > rim:
					p.px(x, y, C.WHITE if v < 0.2 else (PAL[6] if v < 0.45 else PAL[5]))
				else:
					var xf: float = (x + 0.5) / w
					var curtain := false
					for s in 4:
						if absf(xf - band[s] - curb[s]) < 0.045:
							curtain = true
							break
					var core: float = tp1[j] * pv
					var a: float = 0.08 + 0.22 * tp4[j] + 0.6 * core + 0.12 * (1.0 if pulse else 0.0) + 0.18 * (1.0 if curtain else 0.0)
					p.blend(x + 0.5, y + 0.5, C.WHITE if core > 0.45 else (PAL[5] if curtain or pulse or v < 0.35 else PAL[4]), M.clamp(a))
			if (y & 3) == 0:
				for s in [-1, 1]:
					p.glow(s * w, y, 8, PAL[4], 0.18)
	for i in 5:
		var kk: float = LIB.since(t, (i / 5.0) * D, D) / 1.1
		if kk >= 1.0:
			continue
		var y: float = M.lerp(0.0, LENS + 5.0, M.ease("inQuad", kk))
		var w: float = half(y) + 1.0
		hoop(p, y, w, PAL[3], true)
		hoop(p, y, w, C.WHITE if kk < 0.12 else PAL[6], false)
		p.glow(0, y + w * 0.17, w + 4.0, PAL[5], 0.12)
	FLY.cycle(t, D, 22, o.seed + 1, func(r) -> float: return r.range(0.6, 1.0), func(age: float, life: float, r, _i) -> void:
		var kk: float = age / life
		var y: float = M.lerp(-2.0, LENS + 5.0, kk * kk)
		var w: float = half(y)
		var x: float = r.range(-0.85, 0.85) * w
		var L: float = 2.0 + 6.0 * kk
		p.line(x, y, x, y + L, func(u: float, _v: float) -> int: return C.WHITE if u < 0.3 else PAL[5], minf(1.0, (1.0 - kk) * 3.0)))
	FLY.cycle(t, D, 9, o.seed + 3, func(r) -> float: return r.range(1.4, 2.0), func(age: float, life: float, r, _i) -> void:
		var kk: float = age / life
		var hp := haul(r.range(8, 26), r.range(0, M.TAU), r.sign_r(), 0.8, kk)
		p.disc(hp[0], hp[1], M.lerp(4.0, 1.5, kk), C.mix(ST[3], PAL[5], 0.25 + 0.5 * kk), 0.4 * minf(1.0, kk * 6.0) * (1.0 - kk)))
	FLY.cycle(t, D, 46, o.seed + 2, func(r) -> float: return r.range(0.8, 1.3), func(age: float, life: float, r, _i) -> void:
		var kk: float = age / life
		var r0: float = r.range(6, 30)
		var th0: float = r.range(0, M.TAU)
		var dir: int = r.sign_r()
		var turns: float = r.range(1, 1.8)
		var mote: bool = r.chance(0.45)
		var h0 := haul(r0, th0, dir, turns, kk)
		var h1 := haul(r0, th0, dir, turns, kk - (0.13 if mote else 0.06))
		var c: int = (C.WHITE if r.chance(0.5) else PAL[6]) if mote else r.pick([ST[3], ST[4], ST[4]])
		var z: float = h0[2]
		p.line(h1[0], h1[1], h0[0], h0[1], func(u: float, _v: float) -> int: return (c if z > 0.0 else C.scale(c, 0.7)) if u > 0.5 else (PAL[4] if mote else ST[2]))
		if mote:
			p.px(h0[0], h0[1], C.WHITE)
			p.glow(h0[0], h0[1], 4, PAL[5], 0.45))
	FLY.cycle(t, D, 8, o.seed + 4, 0.5, func(age: float, life: float, r, _i) -> void:
		var kk: float = age / life
		var hp := haul(r.range(4, 24), r.range(0, M.TAU), r.sign_r(), 0.6, r.range(0.1, 0.7) + kk * 0.15)
		var arm := int(M.jround(2.0 * M.sin(PI * kk)))
		if arm > 0:
			SIM.sparkle(p, hp[0], hp[1], arm, PAL[6], PAL[5], 0.4))
	for r in rocks:
		var age: float = LIB.since(t, r.born, D)
		if age >= LIFE:
			continue
		var q: Dictionary = rock_at(r, age)
		if q.z >= 0.0 or q.lift <= 0.0:
			rock(p, q, r, ST, PAL, false)
		if age > LIFE - 0.1:
			SIM.sparkle(p, q.x, LENS + 3.0, 5, PAL[6], PAL[5], 0.5)
	for r in rocks:
		LIB.flash(p, t, r.born + LIFE - 0.08, 0, LENS + 3.0, 30, PAL[5], 0.7, 0.28)
	gh.at(t).draw(p, "front")
	hoop(p, 0, BOTW + 1.0, C.WHITE, false)
	hoop(p, 1, BOTW, PAL[5], false)
	pod(p, t, PAL, H, pod_y)
	var fl := 0.85 + 0.15 * M.sin(M.TAU * 6.0 * ph)
	p.glow(0, LENS + 6.0, 36, PAL[5], 0.7 * fl)
	p.glow(0, LENS + 6.0, 12, C.WHITE, 0.7 * fl)
	var y := LENS + 16.0
	while y < -8.0:
		p.glow(0, y, half(y) + 10.0, PAL[4], 0.16)
		y += 14.0
	for x in [-20.0, 0.0, 20.0]:
		p.glow(x, -2, 22, PAL[4], 0.26)
