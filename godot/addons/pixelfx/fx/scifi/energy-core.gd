const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Energy core",
	desc = "A plasma core beating in a steel cage: it swells and throws a shock ring on each beat, two tilted rings orbit it, and arcs jump to the bars and spark.",
	tags = ["scifi", "reactor", "core", "power", "plasma", "machine", "prop", "ground", "loop"],
	size = Vector2i(112, 100),
	origin = Vector2i(56, 88),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1a0516", "#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"],
		metal = ["#0e0d14", "#1e1c27", "#312e3e", "#4b4759", "#6f6a82", "#9d98b0"],
		seed = 35,
	},
}

const D := 2.4
const CY := -36.0
const R0 := 11.0
const RC := 24.0
const TOPY := -64.0
const BOTY := -9.0
const SLOT := 0.1
const NS := 24

const BEATS := [[0.05, 1.0, true], [0.25, 0.5, false], [1.25, 1.0, true], [1.45, 0.5, false]]

static var BARS: Array = []
static var RINGS: Array = []
static var _cache := {}

static func _static_init() -> void:
	for i in 6:
		var a := (i / 6.0) * M.TAU + PI / 6.0
		BARS.append({ x = RC * M.sin(a), z = M.cos(a) })
	RINGS.append({ r = 17.0, tilt = 1.15, spin = func(t: float) -> float: return M.TAU * (t / D) })
	RINGS.append({ r = 19.0, tilt = -0.9, spin = func(t: float) -> float: return -M.TAU * 2.0 * (t / D) + 1.0 })

static func _env(a: float) -> float:
	return a / 0.03 if a < 0.03 else M.exp(-(a - 0.03) / 0.12)

static func pulse_at(t: float) -> float:
	var m := 0.0
	for b in BEATS:
		m = maxf(m, b[1] * _env(LIB.since(t, b[0], D)))
	return m

static func ring_pt(r: float, tilt: float, spin: float, a: float) -> Array:
	var x: float = r * M.cos(a)
	var z0: float = r * M.sin(a)
	var y: float = -z0 * M.sin(tilt)
	var z: float = z0 * M.cos(tilt)
	return [x * M.cos(spin) + z * M.sin(spin), CY - y, -x * M.sin(spin) + z * M.cos(spin)]

static func setup(o: Dictionary):
	var key := "%s:%s" % [o.seed, str(o.palette)]
	if _cache.has(key):
		return _cache[key]
	var PAL: Array = C.fit(o.palette, 8)
	var rn = RNG.Rng.new(o.seed)
	var gh = LIB.Ghosts.new(D, { ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]], haze = PAL[5], box = [-54, -98, 54, 11] })
	var arcs := []
	for s in NS:
		var ts: float = s * SLOT
		var hot := false
		for b in BEATS:
			if b[2] and LIB.since(ts, b[0], D) < 0.16:
				hot = true
		var n := 0
		while n < (2 if hot else 1):
			if not hot and not rn.chance(0.4):
				n += 1
				continue
			var cand := []
			for b in BARS:
				if b.z > -0.2:
					cand.append(b)
			var bar: Dictionary = rn.pick(cand)
			var ty: float = rn.range(TOPY + 8.0, BOTY - 6.0)
			var ang: float = M.atan2(ty - CY, bar.x)
			var sx: float = M.cos(ang) * R0
			var sy: float = CY + M.sin(ang) * R0
			var path: Array = SH.bolt(rn, sx, sy, bar.x - sign(bar.x) * 1.5, ty, { jag = 0.3, depth = 4 })
			arcs.append({ s = s, path = path, fk = SH.forks(rn, path, { count = rn.int_r(0, 1), len = 7.0, jag = 0.35 }) })
			for i in 5:
				var a: float = M.atan2(ty - sy, bar.x - sx) + PI + rn.range(-1.2, 1.2)
				var sp: float = rn.range(60, 170)
				gh.add(ts, SIM.P.SPARK, bar.x, ty, M.cos(a) * sp, M.sin(a) * sp - 40.0, rn.range(0.2, 0.5))
			n += 1
	for b in BEATS:
		if not b[2]:
			continue
		for i in 12:
			var a: float = rn.range(0, M.TAU)
			var sp: float = rn.range(40, 110)
			gh.add(b[0] + 0.02, SIM.P.MOTE, M.cos(a) * R0, CY + M.sin(a) * R0, M.cos(a) * sp, M.sin(a) * sp, rn.range(0.25, 0.5), rn.pick([C.WHITE, PAL[6], PAL[5]]), 0.7)
	_cache[key] = { pal = PAL, arcs = arcs, g = gh }
	return _cache[key]

static func plinth(p, PAL: Array, H: Array, t: float, pulse: float) -> void:
	var ph: float = t / D
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_energy_core(p.C, PackedInt32Array(PAL), PackedInt32Array(H), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade]))
	else:
		p.shade(-30, -10, 30, 2, func(x: float, y: float, out) -> void:
			var u := M.pow(x / 29.0, 2.0) + M.pow((y + 7.0) / 4.0, 2.0)
			var top: bool = u <= 1.0
			var side: bool = absf(x) <= 29.0 and y > -7.0 and y <= 0.0
			if not top and not side:
				return
			if top:
				out.c = H[0] if u > 0.82 else (H[5] if y < -8.0 else (H[4] if x < 0.0 else H[3]))
			else:
				out.c = H[0] if absf(x) > 28.0 or y == 0.0 else (H[4] if y == -6.0 else (H[3] if x < -14.0 else (H[1] if x > 14.0 else H[2])))
		)
	for i in 7:
		var x := -18.0 + i * 6.0
		var kk := 0.5 + 0.5 * M.cos(M.TAU * (2.0 * ph - i / 7.0))
		p.px(x, -3, C.WHITE if kk > 0.75 else (PAL[5] if kk > 0.4 else PAL[2]))
		if kk > 0.6:
			p.glow(x, -3, 4, PAL[4], 0.3 * kk)
	p.glow(0, -8, 26, PAL[4], 0.25 + 0.3 * pulse)

static func bar_draw(p, bb: Dictionary, PAL: Array, H: Array, pulse: float, back: bool) -> void:
	var lit: int = PAL[3] if back else (PAL[6] if pulse > 0.5 else PAL[5])
	var inward: float = -sign(bb.x)
	for y in range(int(TOPY) + 2, int(BOTY)):
		for i in range(-1, 2):
			var face: bool = i == inward
			p.px(bb.x + i, y, (lit if face else H[1]) if back else (lit if face else (H[3] if i == 0 else H[1])))

static func hoop(p, y: float, rx: float, H: Array, PAL: Array, near: bool, pulse: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_energy_core(p.C, PackedInt32Array(PAL), PackedInt32Array(H), PackedInt32Array([p.w, p.h, p.ox, p.oy, 4, 1 if near else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, y, rx, pulse]))
		return
	var n := int(ceil(rx * 8.0))
	for i in n:
		var g := (i / float(n)) * M.TAU
		var s := M.sin(g)
		if (s >= 0.0) != near:
			continue
		var x: float = M.cos(g) * rx
		var yy: float = y + s * 4.0
		p.px(x, yy, (H[4] if s > 0.6 else H[3]) if near else H[1])
		p.px(x, yy + 1.0, H[1] if near else H[0])
		if near and s < 0.3:
			p.px(x, yy - 1.0, PAL[5] if pulse > 0.5 else PAL[3])

static func core(p, t: float, PAL: Array, R: float, pulse: float, seed) -> void:
	var ph: float = t / D
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_energy_core(p.C, PackedInt32Array(PAL), PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, int(seed)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, ph, CY, R, pulse]))
	else:
		p.shade(-R - 2.0, CY - R - 2.0, R + 2.0, CY + R + 2.0, func(x: float, y: float, out) -> void:
			var dx := x
			var dy: float = y - CY
			var d: float = sqrt(dx * dx + dy * dy) / R
			if d > 1.1:
				return
			if d > 1.0:
				out.c = PAL[2]
				return
			if d > 0.9:
				out.c = PAL[6] if dy < -R * 0.3 and dx < R * 0.3 else PAL[4]
				return
			var a: float = M.atan2(dy, dx)
			var n: float = 0.5 + 0.5 * M.tile_fbm((a / M.TAU) * 6.0 + ph * 6.0 + d * 1.5, d * 2.2 - ph * 4.0, 6.0, 4.0, seed, 2)
			var band: bool = absf(n - 0.5) < 0.05 + 0.05 * pulse
			var heat: float = (1.0 - d) * (1.0 - d) + pulse * 0.45
			if band:
				out.c = C.WHITE if heat > 0.5 else (PAL[6] if heat > 0.2 else PAL[5])
			else:
				out.c = PAL[6] if heat > 0.7 else (PAL[5] if heat > 0.42 else (PAL[3] if heat > 0.2 else (PAL[2] if n > 0.5 else PAL[1])))
		)
	var f := int(floor(t * 15.0))
	var r = RNG.rng(seed, f, 5)
	for i in 3:
		var a: float = (i / 3.0) * M.TAU + f * 0.7 + r.range(-0.4, 0.4)
		var pts: Array = SH.bolt(r, 0, CY, M.cos(a) * R * 0.88, CY + M.sin(a) * R * 0.88, { jag = 0.32, depth = 3 })
		p.polyline(pts, func(u: float, _v: float) -> int: return C.WHITE if u < 0.4 else PAL[6])
		var ex: float = pts[pts.size() - 1][0]
		var ey: float = pts[pts.size() - 1][1]
		p.px(ex, ey, C.WHITE)
		p.glow(ex, ey, 4, PAL[5], 0.4)
	p.circle(0, CY, 1.8 + pulse * 2.0, C.WHITE)
	p.circle(0, CY, 3.0 + pulse * 2.0, func(d: float, _ang: float) -> int: return PAL[6] if d > 0.6 else C.WHITE, 0.0001)
	p.px(-R * 0.45, CY - R * 0.55, C.WHITE)
	p.px(-R * 0.45 + 1.0, CY - R * 0.55, PAL[6])

static func ring(p, t: float, rg: Dictionary, PAL: Array, front: bool, pulse: float) -> void:
	var spin: float = rg.spin.call(t)
	var bead: float = (t / D) * M.TAU * 3.0
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_energy_core(p.C, PackedInt32Array(PAL), PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 3, 1 if front else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(rg.r), float(rg.tilt), spin, bead, CY, pulse]))
		if front:
			var be := ring_pt(rg.r, rg.tilt, spin, bead)
			p.glow(be[0], be[1], 6, PAL[5], 0.5)
		return
	var n := int(ceil(rg.r * 9.0))
	for i in n:
		var a := (i / float(n)) * M.TAU
		var pt := ring_pt(rg.r, rg.tilt, spin, a)
		if (pt[2] >= 0.0) != front:
			continue
		var u: float = LIB.jmod((a - bead) / M.TAU, 1.0)
		var head: bool = u > 0.9
		p.px(pt[0], pt[1], C.WHITE if head else (PAL[3] if not front else (PAL[6] if pt[2] > 0.5 * rg.r or pulse > 0.6 else PAL[5])))
	if front:
		var be := ring_pt(rg.r, rg.tilt, spin, bead)
		p.glow(be[0], be[1], 6, PAL[5], 0.5)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var H: Array = C.fit(o.metal, 6)
	var pulse: float = pulse_at(t)
	hoop(p, BOTY, RC, H, PAL, false, pulse)
	hoop(p, TOPY, RC, H, PAL, false, pulse)
	for b in BARS:
		if b.z < 0.0:
			bar_draw(p, b, PAL, H, pulse, true)
	for rg in RINGS:
		ring(p, t, rg, PAL, false, pulse)

static func draw(p, t: float, o: Dictionary) -> void:
	var su = setup(o)
	var PAL: Array = su.pal
	var arcs: Array = su.arcs
	var gh = su.g
	var H: Array = C.fit(o.metal, 6)
	var pulse: float = pulse_at(t)
	var R: float = R0 * (1.0 + 0.14 * pulse)
	plinth(p, PAL, H, t, pulse)
	core(p, t, PAL, R, pulse, o.seed)
	for rg in RINGS:
		ring(p, t, rg, PAL, true, pulse)
	for b in BARS:
		if b.z >= 0.0:
			bar_draw(p, b, PAL, H, pulse, false)
	hoop(p, BOTY, RC, H, PAL, true, pulse)
	hoop(p, TOPY, RC, H, PAL, true, pulse)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_scifi_energy_core(p.C, PackedInt32Array(PAL), PackedInt32Array(H), PackedInt32Array([p.w, p.h, p.ox, p.oy, 2]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, TOPY]))
	else:
		p.shade(-15, TOPY - 7, 15, TOPY, func(x: float, y: float, out) -> void:
			var d := M.pow(x / 14.5, 2.0) + M.pow((y - TOPY) / 6.5, 2.0)
			if d > 1.0:
				return
			var l := -x * 0.05 - (y - TOPY) * 0.12
			out.c = H[0] if d > 0.8 else (H[5] if l > 0.55 else (H[4] if l > 0.3 else H[3]))
		)
	p.px(0, TOPY - 7.0, C.WHITE if pulse > 0.4 else PAL[5])
	p.glow(0, TOPY - 7.0, 5, PAL[4], 0.4 + 0.4 * pulse)
	var s := int(floor(t / SLOT)) % NS
	var k: float = 1.0 - (t - floor(t / SLOT) * SLOT) / SLOT
	for a in arcs:
		if a.s != s:
			continue
		LIB.stroke_arc(p, a.path, [PAL[2], PAL[5], PAL[4]], k)
		for f in a.fk:
			LIB.stroke_arc(p, f, [PAL[2], PAL[5], PAL[4]], k, 0.6)
		var last: Array = a.path[a.path.size() - 1]
		p.glow(last[0], last[1], 8, PAL[5], 0.6 * k)
	for b in BEATS:
		var age: float = LIB.since(t, b[0], D)
		if not b[2] or age > 0.45:
			continue
		var q: float = age / 0.45
		var r: float = R0 + 34.0 * M.ease("outCubic", q)
		p.ring(0, CY, r, maxf(1.0, 3.0 * (1.0 - q)), C.WHITE if q < 0.25 else (PAL[6] if q < 0.5 else PAL[5]), 1.1 - q)
		p.glow_ring(0, CY, r, 6, PAL[4], 0.35 * (1.0 - q))
	gh.at(t).draw(p)
	p.glow(0, CY, 46, PAL[4], 0.2 + 0.3 * pulse)
	p.glow(0, CY, 9, C.WHITE, 0.35 + 0.4 * pulse)
