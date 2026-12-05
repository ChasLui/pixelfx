const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Loot beam",
	desc = "A dropped sword in a tall pillar of rarity light: a white core thinning to the sky, rings pulsing across the floor, motes streaming up, a glint racing up the shaft.",
	tags = ["pickup", "loot", "beam", "rarity", "drop", "item", "loop"],
	size = Vector2i(96, 176),
	origin = Vector2i(48, 162),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a24", "#2c1250", "#4b1d86", "#7330c0", "#a050f0", "#c890ff", "#ecd4ff", "#ffffff"],
		seed = 4,
	},
}

const H := 150.0
const RINGS := [0.08, 0.58]
static var STEEL := C.ramp(["#151726", "#2c3149", "#4f5775", "#8a93b3", "#d6dcef", "#ffffff"])
static var GOLD := C.ramp(["#3a2008", "#7a4a10", "#b8801c", "#e8b432", "#ffe27a", "#fff6cc"])
static var LEATHER := C.ramp(["#1e0f0e", "#3e2016", "#633620"])
static var INK: int = C.hex("#0d0b14")
static var L = LIB.Layer.new(40, 24)
const OX := 4.0

static func since(ph: float, k: int) -> float:
	return LIB.wrap(ph - RINGS[k], 1.0)

static func axis(x: float) -> float:
	return floorf(-4.0 + (x + 4.0) / 7.0 + 0.5)

static func sword(p, C8: Array, ph: float) -> void:
	L.begin(-16.0, -12.0)
	var x := -11
	while x <= 10:
		var a: float = axis(x)
		if x <= -9:
			var m: int = x + 10
			if m == 0:
				L.set_px(x + OX, a - 1.0, C8[6])
				L.set_px(x + OX, a, C.WHITE)
				L.set_px(x + OX, a + 1.0, C8[4])
			else:
				L.set_px(x + OX, a, C8[5] if m < 0 else C8[3])
		elif x <= -5:
			L.set_px(x + OX, a, LEATHER[2 if x % 2 else 1])
			L.set_px(x + OX, a + 1.0, LEATHER[1 if x % 2 else 0])
		elif x <= -3:
			var yy := int(a) - 3
			while yy <= int(a) + 3:
				var end: bool = yy == int(a) - 3 or yy == int(a) + 3
				var cc: int
				if yy == int(a):
					cc = C8[6] if x == -4 else C8[4]
				elif x == -4:
					cc = GOLD[3] if end else C.mix(GOLD[4], C8[6], 0.3)
				else:
					cc = GOLD[0] if end else GOLD[1]
				L.set_px(x + OX, yy, cc)
				yy += 1
		else:
			var tip: int = x - 8
			if tip < 1:
				L.set_px(x + OX, a - 1.0, edge_lit(x, C8))
			if tip < 2:
				L.set_px(x + OX, a, edge_lit(x, C8) if tip == 1 else C.mix(STEEL[3], C8[4], 0.2))
			L.set_px(x + OX, a + 1.0, STEEL[2] if tip == 2 else STEEL[0])
		x += 1
	L.outline(INK).draw(p)
	var g: float = (ph - 0.72) / 0.16
	if g > 0.0 and g < 1.0:
		var sx: float = -1.0 + 9.0 * M.ease("inOutSine", g)
		LIB.glint(p, sx + OX, axis(M.jround(sx)) - 1.0, 2.6 * M.sin(g * PI), C.WHITE, 0.5)

static func edge_lit(x: int, C8: Array) -> int:
	return C8[6] if absf(x + OX - 0.5) < 6.0 else C.mix(STEEL[4], C8[6], 0.45)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var T: float = META.duration
	var ph: float = t / T
	LIB.pool(p, 0.5, 0.0, 34.0, 5.0, C8[4], 0.14)
	var handled_floor := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_f: int = nat.pickups_loot_beam_column(p.C, p.L, p._lx0, p._lx1, LIB._pi32(C8), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, 0.0, 0.0, 0.0, H]))
			if sp_f >= 0:
				var ly0_f := sp_f & 0xFFFF
				var ly1_f := sp_f >> 16
				if ly0_f < p.frame.light_y0:
					p.frame.light_y0 = ly0_f
				if ly1_f > p.frame.light_y1:
					p.frame.light_y1 = ly1_f
				p.frame.has_light = true
			handled_floor = true
	if not handled_floor:
		p.shade(-30.0, -0.5, 31.0, 6.0, func(x: float, y: float, out) -> void:
			var dx: float = (x - 0.5) / 30.0
			var dy: float = y / 6.0
			var d: float = dx * dx + dy * dy
			if d >= 1.0:
				return
			out.l = C8[5]
			out.k = 0.4 * M.pow(1.0 - sqrt(d), 2.0))
	var x := -16
	while x <= 16:
		var q: float = absf(x) / 16.5
		var a: float = 1.35 - q * 1.25
		p.dot(x, 0.0, C.WHITE if q < 0.3 else (C8[6] if q < 0.6 else C8[5]), a)
		if q < 0.75:
			p.dot(x, 1.0, C8[6] if q < 0.3 else (C8[5] if q < 0.55 else C8[4]), a * 0.8)
		if q < 0.4:
			p.dot(x, 2.0, C8[4], a * 0.5)
		x += 1
	var k := 0
	while k < RINGS.size():
		ring(p, C8, since(ph, k) * T, true)
		k += 1
	column(p, C8, t, T)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var T: float = META.duration
	var ph: float = t / T
	LIB.blobShadow(p, OX - 0.5, 12.5, 0.95)
	sword(p, C8, ph)
	var k := 0
	while k < RINGS.size():
		ring(p, C8, since(ph, k) * T, false)
		k += 1
	motes(p, C8, t, T, o.seed)

static func ring(p, C8: Array, a: float, back: bool) -> void:
	var l1 := 1.1
	var k: float = a / l1
	if k >= 1.0:
		return
	var r: float = 3.0 + 24.0 * M.ease("outCubic", k)
	var th: float = maxf(1.0, 3.2 * (1.0 - k))
	SIM.band(p, 0.5, 0.0, r, 0.2, th, minf(1.0, 1.25 * (1.0 - k)), [C8[2], C8[4], C8[5], C8[6]], func(g: float) -> bool: return (M.sin(g) < 0.0) == back, k < 0.12)
	if not back:
		for s in [-1.0, 1.0]:
			p.glow(0.5 + s * r, -1.0, 8.0, C8[5], 0.35 * (1.0 - k))

static func column(p, C8: Array, t: float, T: float) -> void:
	var ph: float = t / T
	var beat := [0.0]
	var k := 0
	while k < RINGS.size():
		var s: float = since(ph, k) * T
		beat[0] = maxf(beat[0], M.exp(-s * 7.0) * (1.0 if s < 0.5 else 0.0))
		beat[0] = maxf(beat[0], M.exp(-(T - s) * 30.0))
		k += 1
	var gq: float = (ph - 0.22) / 0.42
	var gh: float = 4.0 + (H - 4.0) * M.ease("inQuad", gq) if gq > 0.0 and gq < 1.0 else -100.0
	var handled_col := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_c: int = nat.pickups_loot_beam_column(p.C, p.L, p._lx0, p._lx1, LIB._pi32(C8), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, beat[0], gh, H]))
			if sp_c >= 0:
				var ly0_c := sp_c & 0xFFFF
				var ly1_c := sp_c >> 16
				if ly0_c < p.frame.light_y0:
					p.frame.light_y0 = ly0_c
				if ly1_c > p.frame.light_y1:
					p.frame.light_y1 = ly1_c
				p.frame.has_light = true
			handled_col = true
	if not handled_col:
		var shimmer := int(floor(ph * 24.0))
		var y := -1
		while y >= -int(H):
			var h: float = -y - 0.5
			var u: float = h / H
			var fade: float = 1.0 - M.smooth(0.25, 1.0, u)
			var w: float = (4.2 * (1.0 - 0.45 * u) + 3.2 * M.exp(-h / 7.0)) * (1.0 + 0.2 * beat[0])
			var seg: int = int(floor(h / 3.0 + RNG.rand(int(floor(h / 9.0)), 5) * 2.0))
			var flick := int(floor(ph * 12.0))
			if u > 0.66 and RNG.rand(seg, flick, 7) > 1.75 - u * 1.65:
				y -= 1
				continue
			var thread: bool = u > 0.58 and RNG.rand(seg, flick, 9) < (u - 0.58) * 3.0
			var climb_v: int = 1 if LIB.wrap(h / 30.0 - ph * 3.0, 1.0) < 0.1 else 0
			var trail: float = 1.0 - (gh - h) / 18.0 if gh - h > 0.0 and gh - h < 18.0 else 0.0
			var X: int = 0 if thread else int(ceil(w * 1.6))
			var x := -X
			while x <= X:
				var q: float = absf(x) / w
				var cw: float = 0.2 + 0.18 * (1.0 - M.smooth(0.0, 0.5, u))
				var lvl: int = 0 if q < cw else (1 if q < 0.47 else (2 if q < 0.72 else (3 if q < 1.0 else 4)))
				var s := 0
				while s < 3:
					var sx: float = (s - 1) * w * 0.55 + M.sin(h * 0.09 + ph * M.TAU * (s + 1) + s * 2) * 0.9
					if absf(x - sx) < 0.5:
						lvl = maxi(0, lvl - 1)
					s += 1
				if RNG.rand(y, shimmer, 3) < 0.05 and lvl > 0:
					lvl -= 1
				if q < 0.72:
					lvl = maxi(0, lvl - climb_v - (1 if trail > 0.3 else 0))
				var a: float = 1.0 if lvl <= 2 else ((1.55 - q) / 0.75) * fade * 1.2
				if a > 0.0:
					var cc: int
					if thread:
						cc = C8[6] if u > 0.85 else C.WHITE
					elif lvl == 0:
						cc = C8[6] if u > 0.8 else C.WHITE
					else:
						cc = C8[7 - lvl]
					p.dot(x, y, cc, a)
				x += 1
			var near: float = M.smooth(8.0, 20.0, h)
			if (y & 3) == 0:
				p.glow(0.5, y, w * 2.6 + 6.0, C8[5], 0.36 * near * (0.3 + 0.7 * fade) * (1.0 + 0.4 * beat[0]))
			if (y & 15) == 0:
				p.glow(0.5, y, 34.0, C8[4], 0.2 * near * (0.25 + 0.75 * fade))
			y -= 1
	if gh > 0.0:
		LIB.glint(p, 0.0, -gh, 3.5 * (1.0 - gq * 0.5), C8[6], 0.6)
		p.glow(0.5, -gh, 14.0, C8[5], 0.45)
	SIM.flare(p, 0.5, -5.0, 8.0 + 3.0 * beat[0] + M.sin(ph * M.TAU * 4.0) * 0.8, 0.6 + 0.4 * beat[0], o_ramp(C8))
	p.glow(0.5, -16.0, 16.0, C8[4], 0.12 + 0.25 * beat[0])

static func o_ramp(C8: Array) -> Array:
	return C8

static func motes(p, C8: Array, t: float, T: float, seed: int) -> void:
	FLY.cycle(t, T, 30, seed, func(g) -> float:
		return g.range(1.0, 2.2), func(age: float, life: float, r, i: int) -> void:
		var inner: bool = r.chance(0.3)
		var side: int = r.sign_r()
		var x0: float = r.range(-3, 3) if inner else side * r.range(4, 15)
		var vy: float = r.range(22, 52) * (1.5 if inner else 1.0)
		var x: float = x0 + M.sin(age * r.range(1.5, 3.5) + r.range(0, M.TAU)) * 1.6
		var y: float = -r.range(1, 10) - vy * age
		var k: float = minf(1.0, minf(age / 0.25, (life - age) / 0.5))
		if k <= 0.0 or y < -H:
			return
		if r.chance(0.22):
			var tw: float = 0.5 + 0.5 * M.sin(age * r.range(9, 14) + r.range(0, M.TAU))
			if tw * k > 0.3:
				LIB.glint(p, x, y, 2.0 if tw > 0.75 else 1.0, C8[6], 0.4 * k)
			return
		p.dot(x, y, C.WHITE if inner else C8[6], k * 1.5)
		p.dot(x, y + 1.0, C8[6] if inner else C8[4], k)
		p.dot(x, y + 2.0, C8[3], k * 0.6)
		p.glow(x + 0.5, y + 0.5, 3.5, C8[5], 0.35 * k))
