const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Teleporter pad",
	desc = "A steel pad glows on the floor, its rings rippling outward; a soft column of light rises off it and rings of light lift away, sparkles drifting up through them.",
	tags = ["scifi", "teleporter", "pad", "portal", "beam", "spawn", "ground", "loop"],
	size = Vector2i(96, 104),
	origin = Vector2i(48, 92),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#120a26", "#26145a", "#3c2296", "#5a3ad2", "#7f66f0", "#b4a2ff", "#e6deff", "#ffffff"],
		metal = ["#0e0d14", "#1e1c27", "#312e3e", "#4b4759", "#6f6a82", "#9d98b0"],
		seed = 26,
	},
}

const D := 2.4
const RX := 31.0
const RY := 7.0
const PY := -3.0
const IN := 0.78
const HIGH := -84.0

static var _cache := {}

static func ghosts(o: Dictionary, PAL: Array):
	var key := "%s:%s" % [o.seed, str(o.palette)]
	if _cache.has(key):
		return _cache[key]
	var rn = RNG.Rng.new(o.seed)
	var gh = LIB.Ghosts.new(D, { box = [-46, -90, 46, 10] })
	for i in 40:
		var a: float = rn.range(0, M.TAU)
		var r: float = sqrt(rn.next()) * RX * IN * 0.9
		var star: bool = i % 3 == 0
		gh.add(rn.range(0, D), SIM.P.STAR if star else SIM.P.MOTE, M.cos(a) * r, PY + M.sin(a) * r * (RY / RX), rn.range(-4, 4), -rn.range(30, 75), rn.range(0.7, 1.3), rn.pick([C.WHITE, PAL[6], PAL[5]]), rn.range(1.8, 3.4) if star else rn.range(0.6, 1.2))
	_cache[key] = gh
	return gh

static func pad(p, t: float, PAL: Array, H: Array) -> void:
	var ph: float = t / D
	p.shade(-RX - 1.0, PY - RY - 1.0, RX + 1.0, 2.0, func(x: float, y: float, out) -> void:
		var u: float = x / RX
		var v: float = (y - PY) / RY
		var d: float = sqrt(u * u + v * v)
		if d > 1.0:
			if absf(x) <= RX and y > PY and y <= 1.0 and sqrt(u * u + M.pow((y - 3.0 - PY) / RY, 2.0)) <= 1.0:
				out.c = H[0] if y == 1.0 or absf(x) > RX - 1.0 else (H[3] if x < -RX * 0.4 else (H[1] if x > RX * 0.4 else H[2]))
			return
		if d > 0.97:
			out.c = H[0]
			return
		if d > IN:
			out.c = H[1] if absf(d - (IN + 0.1)) < 0.03 else (PAL[3] if d < IN + 0.03 else (H[5] if v < -0.3 else (H[4] if v < 0.2 else H[3])))
			return
		var r: float = d / IN
		var ring: bool = LIB.jmod(r * 3.0 - ph * 3.0, 1.0) < 0.16
		var heat: float = M.pow(1.0 - r, 1.5)
		out.c = PAL[3] if r > 0.94 else (C.WHITE if heat > 0.3 else PAL[6]) if ring else (PAL[6] if heat > 0.55 else (PAL[5] if heat > 0.25 else (PAL[3] if r > 0.8 else PAL[4])))
	)
	for i in 10:
		var a := (i / 10.0) * M.TAU + 0.15
		var x: float = M.cos(a) * RX * 0.885
		var y: float = PY + M.sin(a) * RY * 0.885
		var kk := 0.5 + 0.5 * M.cos(M.TAU * (2.0 * ph - i / 10.0))
		p.px(x, y, C.WHITE if kk > 0.7 else (PAL[5] if kk > 0.4 else PAL[2]))
		if kk > 0.5:
			p.glow(x, y, 4, PAL[4], 0.35 * kk)

static func lift(p, t: float, PAL: Array, near: bool) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_scifi_teleporter_pad(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 2 if near else 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, RX, RY, PY, IN, HIGH]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	for i in 4:
		var k: float = LIB.since(t, (i / 4.0) * D, D) / 1.25
		if k >= 1.0:
			continue
		var y: float = M.lerp(PY, HIGH + 12.0, M.pow(k, 0.85))
		var rx: float = RX * IN * (1.0 + 0.08 * k)
		var ry: float = rx * (RY / RX)
		var c: int = C.WHITE if k < 0.12 else (PAL[6] if k < 0.4 else (PAL[5] if k < 0.65 else (PAL[4] if k < 0.85 else PAL[3])))
		var glint: float = fmod(i * 0.37 + k * 1.5, 1.0) * M.TAU
		var n := int(ceil(rx * 7.0))
		for j in n:
			var g := (j / float(n)) * M.TAU
			var sg: float = M.sin(g)
			if (sg >= 0.0) != near:
				continue
			var x: float = M.cos(g) * rx
			var yy: float = y + sg * ry
			var hot: bool = absf(fmod(g - glint + PI * 3.0, M.TAU) - PI) < 0.25
			if k > 0.85 and (j & 1) != 0:
				continue
			p.px(x, yy, C.WHITE if hot and k < 0.8 else (c if near else (PAL[5] if k < 0.4 else PAL[3])))
			if k < 0.3:
				p.px(x, yy + 1.0, PAL[5] if near else PAL[3])
		if near:
			p.glow(0, y + ry * 0.5, rx + 8.0, PAL[4], 0.22 * (1.0 - k))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var H: Array = C.fit(o.metal, 6)
	var W: float = RX * IN
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_scifi_teleporter_pad(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array(H), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, RX, RY, PY, IN, HIGH]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			used_nat = true
	if not used_nat:
		pad(p, t, PAL, H)
		for y in range(int(HIGH), int(PY)):
			var v: float = (y - PY) / (HIGH - PY)
			var fade: float = M.pow(1.0 - v, 1.6)
			for x in range(int(floor(-W)), int(ceil(W)) + 1):
				var q: float = absf(x + 0.5) / W
				if q > 1.0:
					continue
				p.blend(x + 0.5, y + 0.5, PAL[6] if q > 0.9 else PAL[5], fade * (0.07 + 0.26 * M.pow(q, 4.0) + 0.12 * M.pow(1.0 - v, 4.0)))
	FLY.cycle(t, D, 30, o.seed + 3, func(r) -> float: return r.range(0.6, 1.1), func(age: float, life: float, r, _i) -> void:
		var k: float = age / life
		var x: float = r.range(-0.9, 0.9) * W
		var y: float = M.lerp(PY - 2.0, HIGH + 10.0, k)
		var L: float = 3.0 + 7.0 * k
		p.line(x, y, x, y + L, func(u: float, _v: float) -> int: return PAL[6] if u < 0.3 else PAL[4], (1.0 - k) * 1.2))
	lift(p, t, PAL, false)
	var y2: float = PY - 6.0
	while y2 > HIGH + 20.0:
		p.glow(0, y2, W + 8.0, PAL[4], 0.16 * (1.0 - (y2 - PY) / (HIGH - PY)))
		y2 -= 12.0

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph: float = t / D
	lift(p, t, PAL, true)
	ghosts(o, PAL).at(t).draw(p)
	var kk := 0.85 + 0.15 * M.sin(M.TAU * 2.0 * ph)
	for x in [-RX * 0.6, 0.0, RX * 0.6]:
		p.glow(x, PY, 20, PAL[4], 0.25 * kk)
	p.glow(0, PY, 10, C.WHITE, 0.3 * kk)
