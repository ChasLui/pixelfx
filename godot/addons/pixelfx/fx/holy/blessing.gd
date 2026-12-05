extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Blessing",
	desc = "A soft cone of light rests on the character from above; sparkles drift down through it, twinkling, and wink out where they land on the head and shoulders.",
	tags = ["holy", "blessing", "buff", "light", "sparkle", "character", "loop"],
	size = Vector2i(80, 128),
	origin = Vector2i(40, 108),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"], seed = 7 },
}

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 1.15, fx = -13, fy = -31, bx = 14, by = -31, hy = -1, ffx = -3, fbx = 4 }],
		[0.75, { turn = 1.15, fx = -13, fy = -33, bx = 14, by = -33, hy = -1, ffx = -3, fbx = 4 }],
		[1.5, { turn = 1.15, crouch = -1, fx = -13, fy = -35, bx = 14, by = -35, hy = -1, ffx = -3, fbx = 4 }],
		[2.25, { turn = 1.15, fx = -13, fy = -33, bx = 14, by = -33, hy = -1, ffx = -3, fbx = 4 }],
		[3.0, { turn = 1.15, fx = -13, fy = -31, bx = 14, by = -31, hy = -1, ffx = -3, fbx = 4 }],
	],
}

const TOP := -108.0
const T := 3.0
const RAYS := [[-0.62, 0.16, 1.0, 0.3], [-0.2, 0.2, 2.0, 1.7], [0.22, 0.14, 1.0, 4.1], [0.6, 0.18, 2.0, 2.6]]
static var TE := PackedFloat64Array()
static var GEO := PackedFloat64Array()
static var MID := PackedFloat64Array()
static var TW := 0
static var TX0 := 0
static var TY0 := 0
static var _land_seed = null
static var _land_s = null
static var _land_out: Array = []

static func half_w(y: float) -> float:
	return M.lerp(5.0, 20.0, (y - TOP) / -TOP)

static func ray(q: float, t: float) -> float:
	var I := 0.3 * maxf(0.0, 1.0 - q * q)
	for e in RAYS:
		var o: float = e[0]
		var w: float = e[1]
		var k: float = e[2]
		var ph: float = e[3]
		I += M.exp(-M.pow((q - o) / w, 2.0)) * (0.55 + 0.45 * M.sin((t / T) * M.TAU * k + ph)) * 0.6
	return I * M.smooth(1.25, 0.75, absf(q))

static func landings(o: Dictionary, S: Dictionary) -> Array:
	if _land_s != null and is_same(_land_s, S) and _land_seed == o.seed:
		return _land_out
	var out := []
	for i in 20:
		var R = RNG.rng(o.seed, i)
		var q: float = R.range(-0.9, 0.9)
		var v: float = R.range(22.0, 34.0)
		var sway: float = R.range(1.0, 3.0)
		var ph: float = R.range(0.0, M.TAU)
		var size: float = R.range(0.8, 2.4)
		var land := INF
		var a := 0.0
		while a < 6.0:
			var y := TOP + 6.0 + v * a
			var x := q * half_w(y) + M.sin(a * 2.2 + ph) * sway
			if y >= -1.0 or bool(S.at.call(x, y)):
				land = a
				break
			a += 0.02
		out.append({ q = q, v = v, sway = sway, ph = ph, size = size, land = land })
	_land_seed = o.seed
	_land_s = S
	_land_out = out
	return out

static func _table(p) -> void:
	var geo := PackedFloat64Array([p.tx, p.ty, p.cs, p.sn, p.fx, float(p.ox), float(p.oy), float(p.w), float(p.h)])
	if GEO == geo:
		return
	GEO = geo
	var b := [2147483647, -2147483648, 2147483647, -2147483648]
	p.each(-24.0, TOP, 24.0, 0.5, func(_x: float, _y: float, sx: int, sy: int) -> void:
		b[0] = mini(b[0], sx)
		b[1] = maxi(b[1], sx)
		b[2] = mini(b[2], sy)
		b[3] = maxi(b[3], sy))
	if b[1] < b[0] or b[3] < b[2]:
		TE = PackedFloat64Array()
		TW = 0
		return
	TX0 = b[0]
	TY0 = b[2]
	TW = b[1] - b[0] + 1
	TE.resize(TW * (b[3] - b[2] + 1) * 8)
	p.each(-24.0, TOP, 24.0, 0.5, func(x: float, y: float, sx: int, sy: int) -> void:
		var i := ((sy - TY0) * TW + (sx - TX0)) * 8
		var q := x / half_w(y)
		TE[i] = 0.3 * maxf(0.0, 1.0 - q * q)
		TE[i + 1] = M.smooth(1.25, 0.75, absf(q))
		TE[i + 2] = 0.6 + 0.4 * M.smooth(TOP, 0.0, y)
		for k in 4:
			var e: Array = RAYS[k]
			var o: float = e[0]
			var w: float = e[1]
			TE[i + 3 + k] = M.exp(-M.pow((q - o) / w, 2.0)))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_holy_blessing(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, TOP, t, T]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			p.glow(0.0, -4.0, 30.0, PAL[4], 0.22)
			return
	_table(p)
	MID.resize(4)
	for k in 4:
		var e: Array = RAYS[k]
		var kk: float = e[2]
		var ph: float = e[3]
		MID[k] = 0.55 + 0.45 * M.sin((t / T) * M.TAU * kk + ph)
	var m0 := MID[0]
	var m1 := MID[1]
	var m2 := MID[2]
	var m3 := MID[3]
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and TW > 0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.holy_blessing_cone(p.C, p.L, p._lx0, p._lx1, TE, PackedInt32Array([p.w, p.h, p.ox, p.oy, TW, TX0, TY0, int(PAL[6]), int(PAL[4])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, TOP, m0, m1, m2, m3]))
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
		p.each(-24.0, TOP, 24.0, 0.5, func(_x: float, _y: float, sx: int, sy: int) -> void:
			var i := ((sy - TY0) * TW + (sx - TX0)) * 8
			var I := TE[i]
			I += (TE[i + 3] * m0) * 0.6
			I += (TE[i + 4] * m1) * 0.6
			I += (TE[i + 5] * m2) * 0.6
			I += (TE[i + 6] * m3) * 0.6
			I = (I * TE[i + 1]) * TE[i + 2]
			if I < 0.02:
				return
			p.blend_px(sx, sy, PAL[6], I * 0.13)
			p.add(sx, sy, PAL[4], I * 0.22))
	for idx in [1, 2]:
		var e: Array = RAYS[idx]
		var o2: float = e[0]
		var k: float = e[2]
		var ph: float = e[3]
		var y := TOP
		while y < -1.0:
			var pulse := 0.5 + 0.5 * M.sin(y * 0.11 - (t / T) * M.TAU * 3.0 + ph)
			p.dot(o2 * half_w(y), y, C.WHITE if pulse > 0.85 else PAL[6], (0.1 + 0.45 * pulse) * (0.5 + 0.5 * M.sin((t / T) * M.TAU * k + ph)) * M.smooth(TOP, TOP + 20.0, y))
			y += 1.0
	p.glow(0.0, -4.0, 30.0, PAL[4], 0.22)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var A = o.get("actor")
	var S = LIB.shape_of(A) if A != null else null
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var aw: int = A.mask.w if A != null else 0
			var ah: int = A.mask.h if A != null else 0
			var ax: int = A.x if A != null else 0
			var ay: int = A.y if A != null else 0
			var apx: PackedInt32Array = A.pixels if (A != null and A.pixels.size() > 0) else PackedInt32Array([0])
			nat.khss_holy_blessing(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), apx, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, aw, ah, ax, ay]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK]))
			if A != null:
				p.glow(0.0, -30.0, 20.0, PAL[5], 0.22)
			used_nat = true
	if not used_nat:
		if A != null:
			var m: Dictionary = A.mask
			var px: PackedInt32Array = A.pixels
			for i in m.w:
				for j in m.h:
					var c: int = px[j * m.w + i]
					if c == 0 or C.luma(c) < 0.15:
						continue
					p.px(A.x + i, A.y + j, C.mix(c, PAL[6], 0.35))
					break
			p.glow(0.0, -30.0, 20.0, PAL[5], 0.22)
		for y in 4:
			for x in range(-24, 25):
				var u := sqrt(M.pow(x / 24.0, 2.0) + M.pow(y / 4.0, 2.0))
				if u >= 1.0:
					continue
				var col: int = (PAL[5] if y != 0 else C.WHITE) if u < 0.3 else (PAL[5] if u < 0.6 else (PAL[4] if u < 0.85 else PAL[3]))
				p.dot(x, y, col, sqrt(1.0 - u) if y == 0 else (1.0 - u) * 0.7)
	if S != null:
		var L := landings(o, S)
		FLY.cycle(t, T, L.size(), o.seed, func(_g) -> float: return 3.0, func(age: float, _life: float, R, i: int) -> void:
			var s: Dictionary = L[i]
			var y: float = TOP + 6.0 + s.v * age
			var x: float = s.q * half_w(y) + M.sin(age * 2.2 + s.ph) * s.sway
			var fade := minf(1.0, age / 0.3)
			if age > s.land:
				var w: float = (age - s.land) / 0.14
				if w < 1.0:
					var ly: float = TOP + 6.0 + s.v * s.land
					var lx: float = s.q * half_w(ly) + M.sin(s.land * 2.2 + s.ph) * s.sway
					SIM.sparkle(p, lx, ly, 3.0 * (1.0 - w) + 1.0, C.WHITE, PAL[6], 0.5 * (1.0 - w))
				return
			var tw: float = 0.6 + 0.4 * M.sin(age * (7 + (i % 4)) + s.ph)
			if s.size > 1.2:
				SIM.sparkle(p, x, y, s.size * tw * fade, C.WHITE if tw > 0.85 else PAL[6], PAL[5], 0.35 * fade)
			else:
				p.dot(x, y, C.WHITE if tw > 0.8 else PAL[6], fade)
				p.glow(x, y, 3.0, PAL[5], 0.35 * fade))
	FLY.cycle(t, T, 16, o.seed + 9, func(g) -> float: return g.range(1.2, 2.4), func(age: float, life: float, R, _i: int) -> void:
		var u := age / life
		var y: float = TOP + 10.0 + R.range(0.0, 90.0) + u * R.range(6.0, 14.0)
		var q: float = R.range(-1.0, 1.0)
		var x: float = q * half_w(y) + M.sin(age * 1.7 + q * 5.0) * 1.5
		var k: float = M.sin(u * PI) * ray(q, t)
		if k > 0.12:
			p.dot(x, y, C.WHITE if k > 0.45 else PAL[6], minf(1.0, k * 2.2)))
