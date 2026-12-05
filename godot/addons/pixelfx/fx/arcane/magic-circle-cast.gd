extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Magic circle cast",
	desc = "A circle draws itself on the floor, runes ignite one by one, it flashes, and a column of light fires up and breaks apart into glints.",
	tags = ["arcane", "magic", "circle", "rune", "cast", "column", "summon", "ground", "one-shot"],
	size = Vector2i(200, 220),
	origin = Vector2i(100, 192),
	duration = 3.9,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 6,
	},
}

const R := 40.0
const R2 := 35.0
const RI := 24.0
const RR := 30.0
const SY := 0.3
const TOP := 192.0
const W := 11.0
const NRUNE := 8
const PEN := [0.04, 0.42]
const PEN2 := [0.1, 0.48]
const INNER := [0.3, 0.6]
const STAR_T := [0.52, 0.88]
const RUNES := [0.9, 1.3]
const FLASH := 1.52
const BREAK := 2.42
const GONE := 3.45
const END := 3.9

static func _wrap(a: float) -> float:
	return fposmod(a, M.TAU)

static func _from_front(g: float) -> float:
	return absf(M.atan2(M.sin(g - PI / 2.0), M.cos(g - PI / 2.0)))

static func _outer_at(g: float, w: Array) -> float:
	return w[0] + (_from_front(g) / PI) * (w[1] - w[0])

static func _inner_at(g: float) -> float:
	return INNER[0] + (_wrap(g + PI / 2.0) / M.TAU) * (INNER[1] - INNER[0])

static func _rune_angle(k: int) -> float:
	return -PI / 2.0 + ((k + 0.5) * M.TAU) / NRUNE

static func _rune_lit(k: int) -> float:
	return RUNES[0] + (k * (RUNES[1] - RUNES[0])) / (NRUNE - 1)

static func _rune_out(k: int) -> float:
	return BREAK + 0.2 + k * 0.08

static func level(t: float) -> float:
	if t < RUNES[0]:
		return 0.55
	if t < FLASH:
		return 0.55 + 0.4 * M.smooth(RUNES[0], FLASH, t)
	if t < FLASH + 0.07:
		return 1.2
	if t < BREAK:
		return 0.92
	return 0.92 * (1.0 - M.smooth(BREAK, GONE, t))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

	const R := 40.0
	const R2 := 35.0
	const RI := 24.0
	const RR := 30.0
	const SY := 0.3
	const TOP := 192.0
	const W := 11.0
	const NRUNE := 8
	const PEN := [0.04, 0.42]
	const PEN2 := [0.1, 0.48]
	const INNER := [0.3, 0.6]
	const STAR_T := [0.52, 0.88]
	const RUNES := [0.9, 1.3]
	const FLASH := 1.52
	const BREAK := 2.42
	const GONE := 3.45

	var PAL: Array
	var S: int
	var Rg: RNG.Rng
	var ps
	var lights
	var COL: Array
	var strands := []
	var _pal_i32 := PackedInt32Array()
	var _so := PackedFloat64Array()
	var _sw := PackedFloat64Array()
	var _sf := PackedFloat64Array()
	var edges := []
	var t := 0.0
	var flashed := false
	var broke := false
	var out := [false, false, false, false, false, false, false, false]

	static func _wrap(a: float) -> float:
		return fposmod(a, M.TAU)

	static func _from_front(g: float) -> float:
		return absf(M.atan2(M.sin(g - PI / 2.0), M.cos(g - PI / 2.0)))

	static func _outer_at(g: float, w: Array) -> float:
		return w[0] + (_from_front(g) / PI) * (w[1] - w[0])

	static func _inner_at(g: float) -> float:
		return INNER[0] + (_wrap(g + PI / 2.0) / M.TAU) * (INNER[1] - INNER[0])

	static func _rune_angle(k: int) -> float:
		return -PI / 2.0 + ((k + 0.5) * M.TAU) / NRUNE

	static func _rune_lit(k: int) -> float:
		return RUNES[0] + (k * (RUNES[1] - RUNES[0])) / (NRUNE - 1)

	static func _rune_out(k: int) -> float:
		return BREAK + 0.2 + k * 0.08

	static func level(t: float) -> float:
		if t < RUNES[0]:
			return 0.55
		if t < FLASH:
			return 0.55 + 0.4 * M.smooth(RUNES[0], FLASH, t)
		if t < FLASH + 0.07:
			return 1.2
		if t < BREAK:
			return 0.92
		return 0.92 * (1.0 - M.smooth(BREAK, GONE, t))

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		S = o.seed
		Rg = RNG.Rng.new(S)
		ps = SIM.Particles.new({ rng = Rg, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]] })
		lights = SIM.Lights.new()
		COL = [C.WHITE, PAL[6], PAL[5], PAL[4], PAL[3]]
		_pal_i32 = LIB._pack_i32(PAL)
		_so.resize(9)
		_sw.resize(9)
		_sf.resize(9)
		for si in 9:
			var sv := { o = Rg.range(-0.85, 0.85), w = Rg.range(0.04, 0.1), f = Rg.range(1, 3) }
			strands.append(sv)
			_so[si] = sv.o
			_sw[si] = sv.w
			_sf[si] = sv.f
		var A := _tri(-PI / 2.0)
		var Bt := _tri(PI / 2.0)
		for k in 3:
			for T in [A, Bt]:
				edges.append({ p0 = T[k], p1 = T[(k + 1) % 3], t0 = STAR_T[0] + (k * (STAR_T[1] - STAR_T[0])) / 3.0, dur = (STAR_T[1] - STAR_T[0]) / 3.0 })

	func _tri(a0: float) -> Array:
		var out := []
		for k in 3:
			var a := a0 + (k * M.TAU) / 3.0
			out.append([M.cos(a) * RI, M.sin(a) * RI])
		return out

	func _line_col(lvl: float, age: float) -> int:
		if age < 0.05:
			return C.WHITE
		if age < 0.16:
			return PAL[6]
		if lvl > 1.0:
			return C.WHITE
		if lvl > 0.8:
			return PAL[6]
		if lvl > 0.45:
			return PAL[5]
		if lvl > 0.28:
			return PAL[4]
		return PAL[3]

	func _line_a(lvl: float) -> float:
		return M.clamp(lvl / 0.3)

	func _plane_line(p, p0: Array, p1: Array, t0: float, dur: float, lvl: float, far: bool) -> void:
		var s := M.clamp((t - t0) / dur)
		if s <= 0:
			return
		var u0 := 0.0
		var u1 := s
		var v0: float = p0[1]
		var v1: float = p1[1]
		if (v0 < 0.0) != (v1 < 0.0):
			var uc := v0 / (v0 - v1)
			if (v0 < 0.0) == far:
				u1 = minf(u1, uc)
			else:
				u0 = uc
		elif (v0 < 0.0) != far:
			return
		if u1 <= u0:
			return
		var xa: float = p0[0] + (p1[0] - p0[0]) * u0
		var ya: float = (v0 + (v1 - v0) * u0) * SY
		var xb: float = p0[0] + (p1[0] - p0[0]) * u1
		var yb: float = (v0 + (v1 - v0) * u1) * SY
		p.line(xa, ya, xb, yb, func(q: float, _v: float) -> int: return _line_col(lvl, t - (t0 + (u0 + (u1 - u0) * q) * dur)), _line_a(lvl))

	func _circle(p, far: bool) -> void:
		if t >= GONE:
			return
		var lvl := level(t)
		var keep = func(g: float) -> bool: return M.sin(g) < 0.0 if far else M.sin(g) >= 0.0
		var a := _line_a(lvl)
		var run := 0.0
		var run_on := t > RUNES[0] and t < BREAK
		if run_on:
			run = (t - RUNES[0]) * 5.0 + M.pow(t - RUNES[0], 2.0) * 4.0
		var used_nat_f := false
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.kfa_magic_circle_floor(p.C, _pal_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if far else 0, 1 if run_on else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, lvl, a, run, R, R2, RI, SY, PEN[0], PEN[1], PEN2[0], PEN2[1], INNER[0], INNER[1]]))
				used_nat_f = true
		if not used_nat_f:
			var chase = null
			if run_on:
				chase = func(g: float) -> bool:
					for o in [0.0, PI]:
						if absf(M.atan2(M.sin(g - run - o), M.cos(g - run - o))) < 0.22:
							return true
					return false
			var ring_one = func(r: float, when: Callable, chase_fn) -> void:
				LIB.floor_ring(p, 0, 0, r, SY, func(g: float) -> int: return C.WHITE if (chase_fn != null and bool(chase_fn.call(g))) else _line_col(lvl, t - float(when.call(g))), func(g: float) -> float: return 0.0 if t < float(when.call(g)) else a, keep)
			ring_one.call(R, func(g: float) -> float: return _outer_at(g, PEN), chase)
			ring_one.call(R2, func(g: float) -> float: return _outer_at(g, PEN2), null)
			ring_one.call(RI, func(g: float) -> float: return _inner_at(g), null)
		for j in 32:
			var g := ((j + 0.5) * M.TAU) / 32.0
			if (M.sin(g) < 0.0) != far:
				continue
			var when := _outer_at(g, PEN2) + 0.03
			if t < when:
				continue
			p.line(M.cos(g) * R2, M.sin(g) * R2 * SY, M.cos(g) * R, M.sin(g) * R * SY, _line_col(lvl, t - when), a * (0.6 if j % 2 else 1.0))
		for e in edges:
			_plane_line(p, e.p0, e.p1, e.t0, e.dur, lvl, far)

	func _runes(p, far: bool) -> void:
		for k in NRUNE:
			var g := _rune_angle(k)
			if (M.sin(g) < 0.0) != far:
				continue
			var x := M.cos(g) * RR
			var y0 := M.sin(g) * RR * SY
			var lit := t - _rune_lit(k)
			var gone := M.clamp((t - _rune_out(k)) / 0.25)
			if t < _inner_at(g) or gone >= 1.0:
				continue
			if lit < 0.0:
				LIB.glyph(p, k, x, y0 - 1.0, PAL[3])
				continue
			var rise := 3.0 * M.ease("outBack", M.clamp(lit / 0.2), 2.4)
			var bob := (M.sin(t * 5.0 + k) * 0.5) if lit > 0.2 else 0.0
			var y := y0 - 1.0 - rise + bob
			var hot := lit < 0.07 or (t > FLASH and t < FLASH + 0.07)
			var lvl := level(t)
			var body: int = C.WHITE if hot or lvl > 0.8 else PAL[6]
			LIB.glyph(p, k, x, y, body, 1.0 - gone, PAL[6] if hot else PAL[4])
			if lit < 0.1:
				SIM.sparkle(p, x, y - 2.0, 4.0 * (1.0 - lit / 0.1) + 1.0, PAL[6], PAL[5], 0.5)
			p.glow(x, y - 2.0, 8.0, PAL[5], (0.3 + 0.3 * lvl) * (1.0 - gone))
			p.glow(x, y0, 6.0, PAL[4], 0.2 * (1.0 - gone))

	func _column(p) -> void:
		if t < FLASH - 0.22 or t > BREAK + 0.6:
			return
		if t < FLASH:
			var a := M.smooth(FLASH - 0.22, FLASH - 0.04, t)
			var top := -(TOP - 10.0) * M.ease("outCubic", a)
			var y := -1.0
			while y >= top:
				p.dot(0, y, PAL[6] if y > top + 6.0 else C.WHITE, a * (0.35 + 0.65 * (1.0 + y / TOP)))
				y -= 1.0
			p.glow(0, top, 9.0, PAL[6], 0.5 * a)
			p.glow(0, -6, 24.0, PAL[5], 0.4 * a)
			return
		var u := t - FLASH
		var brk := M.clamp((t - BREAK) / 0.45)
		var top := -TOP * M.ease("outExpo", M.clamp(u / 0.09))
		var w := W * (1.0 + 0.38 * M.exp(-u * 9.0)) if t < BREAK else W * (1.0 - M.ease("outCubic", brk) * 0.85)
		var fade := 1.0 - M.smooth(BREAK + 0.25, BREAK + 0.55, t)
		var white := u < 0.067
		if fade <= 0:
			return
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var sp_ly: int = nat.kfa_magic_circle_column(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _pal_i32, _so, _sw, _sf, PackedInt32Array([p.w, p.h, p.ox, p.oy, S, strands.size(), 1 if white else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, u, brk, top, w, fade, TOP, FLASH, BREAK]))
				LIB._merge_ly(p, sp_ly)
				return
		var y := 3.0
		while y >= ceil(top):
			var h := -y
			var ww := w * (1.0 + 0.5 * M.exp(-maxf(0.0, h) / 6.0))
			var pulse := 1 if M.fract(h * 0.022 - u * 2.6) < 0.07 else 0
			for x in range(int(floor(-ww * 1.3)), int(ceil(ww * 1.3)) + 1):
				var q := absf(x + 0.5) / ww
				if brk > 0 and M.noise2(x * 0.32, h * 0.11 - (t - BREAK) * 6.0, S) * 0.5 + 0.5 < brk * 1.25 - 0.1:
					continue
				var lv := 0 if q < 0.2 else (1 if q < 0.42 else (2 if q < 0.66 else (3 if q < 0.88 else 4)))
				for s in strands:
					if absf((x + 0.5) / ww - s.o - 0.05 * M.sin(t * s.f + s.o * 9.0)) < s.w:
						lv = maxi(0, lv - 1)
				lv = 0 if white else maxi(0, lv - pulse)
				var aa := (1.0 if q < 0.88 else (1.3 - q) / 0.42) * fade
				if aa <= LIB.bayer(x, y) * (0.2 if q < 0.66 else 1.0):
					continue
				p.px(x, y, COL[lv])
			if (int(h) & 7) == 0 and h < TOP - ww * 2.4 - 8.0:
				p.glow(0, y, ww * 2.4 + 6.0, PAL[5], 0.3 * fade)
			y -= 1.0
		for i in 6:
			var k: float = (t - (FLASH + 0.08 + i * 0.16)) / 0.8
			if k < 0 or k > 1:
				continue
			var rx := w * 1.4 * (1.0 + k * 0.35)
			var ry := rx * 0.3
			var yc := -3.0 - M.ease("outQuad", k) * 120.0
			var n := int(ceil(rx * 7.0))
			for j in n:
				var g := (float(j) / n) * M.TAU
				p.dot(M.cos(g) * rx, yc + M.sin(g) * ry, C.WHITE if k < 0.3 else PAL[6], (1.0 - k) * fade * (0.6 if M.sin(g) < 0 else 1.0))
		p.glow(0, -4, 34.0, PAL[6], 0.45 * fade)
		p.glow(0, -60, 70.0, PAL[4], 0.25 * fade)

	func _shock(p, far: bool) -> void:
		for row in [[0.0, R * 0.6, R * 2.0, 6.0, 0.5], [0.08, R * 0.4, R * 1.4, 3.0, 0.4]]:
			var k: float = (t - FLASH - row[0]) / row[4]
			if k < 0 or k >= 1:
				continue
			SIM.band(p, 0, 0, row[1] + (row[2] - row[1]) * M.ease("outCubic", k), SY, maxf(1.0, row[3] * (1.0 - k)), 1.15 - k, [PAL[3], PAL[5], PAL[6], C.WHITE], func(g: float) -> bool: return (M.sin(g) < 0.0) == far, k < 0.2)

	func update(dt: float) -> void:
		t += dt
		if t > PEN[0] and t < STAR_T[1] and Rg.chance(0.5):
			var x := 0.0
			var y := 0.0
			if t < PEN[1]:
				var g: float = PI / 2.0 + Rg.sign_r() * ((t - PEN[0]) / (PEN[1] - PEN[0])) * PI
				x = M.cos(g) * R
				y = M.sin(g) * R * SY
			elif t < INNER[1]:
				var g: float = -PI / 2.0 + ((t - INNER[0]) / (INNER[1] - INNER[0])) * M.TAU
				x = M.cos(g) * RI
				y = M.sin(g) * RI * SY
			else:
				var active := []
				for e in edges:
					if t >= e.t0 and t < e.t0 + e.dur:
						active.append(e)
				var rv := Rg.next()
				var e: Dictionary = edges[0]
				if active.size() > 0:
					e = active[int(floor(rv * active.size()))]
				var s: float = M.clamp((t - e.t0) / e.dur)
				x = e.p0[0] + (e.p1[0] - e.p0[0]) * s
				y = (e.p0[1] + (e.p1[1] - e.p0[1]) * s) * SY
			ps.spawn(SIM.P.EMBER, x, y - 1.0, Rg.range(-12, 12), Rg.range(-30, -8), Rg.range(0.25, 0.55), PAL[6], 1.0)
		if t > RUNES[1] - 0.1 and t < FLASH - 0.05 and Rg.chance(0.7):
			var g: float = Rg.range(0, M.TAU)
			var D := Rg.range(R * 0.7, R * 1.1)
			var T := Rg.range(0.16, 0.24)
			var v := (D * 3.0) / (M.exp(3.0 * T) - 1.0)
			var x := M.cos(g) * D
			var y := M.sin(g) * D * SY - 1.0
			var l := sqrt(x * x + (y + 2.0) * (y + 2.0))
			if l == 0.0:
				l = 1.0
			ps.spawn(SIM.P.STREAK, x, y, (-x / l) * v, ((-2.0 - y) / l) * v, T, PAL[6] if Rg.chance(0.5) else PAL[5])
		if not flashed and t >= FLASH:
			flashed = true
			lights.add(0, -56, 104.0, PAL[5], 0.9, 0.6)
			lights.add(0, -5, 36.0, C.WHITE, 0.8, 0.14)
			for _i in 36:
				var s := Rg.sign_r()
				var sp := Rg.range(80, 175)
				ps.spawn(SIM.P.SPARK, s * Rg.range(0, R * 0.5), -1, s * sp, -Rg.range(30, 180), Rg.range(0.25, 0.7))
			for _i in 26:
				ps.spawn(SIM.P.STAR, Rg.range(-R, R), -Rg.range(1, 6), Rg.range(-20, 20), -Rg.range(40, 130), Rg.range(0.5, 1.1), Rg.pick([C.WHITE, PAL[6], PAL[5]]), Rg.range(0.8, 2.3))
			for _i in 34:
				var s := Rg.sign_r()
				ps.spawn(SIM.P.STAR, s * Rg.range(0, 14), -Rg.range(1, 4), s * Rg.range(50, 140), -Rg.range(10, 90), Rg.range(0.4, 0.95), Rg.pick([C.WHITE, PAL[6], PAL[6], PAL[5]]), Rg.range(0.7, 2.2))
		if t > RUNES[0] and t < BREAK + 0.2 and Rg.chance(0.12):
			var g: float = Rg.range(0, M.TAU)
			var r = Rg.pick([R, R2, RI])
			ps.spawn(SIM.P.STAR, M.cos(g) * r, M.sin(g) * r * SY - 0.5, 0.0, -Rg.range(2, 8), Rg.range(0.25, 0.45), Rg.pick([C.WHITE, PAL[6]]), Rg.range(0.8, 2.0))
		if t > FLASH and t < BREAK:
			if Rg.chance(0.5):
				ps.spawn(SIM.P.STAR, Rg.range(-1, 1) * W * 1.5, -Rg.range(0, 120), Rg.range(-10, 10), -Rg.range(30, 85), Rg.range(0.5, 1.1), Rg.pick([C.WHITE, PAL[6], PAL[5]]), Rg.range(0.7, 2.0))
			if Rg.chance(0.35):
				ps.spawn(SIM.P.MOTE, Rg.range(-1, 1) * W * 0.8, -Rg.range(0, 50), 0.0, -Rg.range(160, 300), Rg.range(0.2, 0.35), C.WHITE if Rg.chance(0.5) else PAL[6], 0.8)
		if not broke and t >= BREAK:
			broke = true
			for _i in 46:
				ps.spawn(SIM.P.STAR, Rg.range(-1, 1) * W * 0.9, -Rg.range(2, TOP * 0.8), Rg.range(-12, 12), -Rg.range(8, 40), Rg.range(0.5, 1.15), Rg.pick([C.WHITE, C.WHITE, PAL[6], PAL[5]]), Rg.range(0.6, 2.4))
		if t > BREAK and t < BREAK + 0.4 and Rg.chance(0.8):
			ps.spawn(SIM.P.STAR, Rg.range(-1, 1) * W * 0.7, -Rg.range(2, TOP * 0.78), Rg.range(-8, 8), -Rg.range(10, 50), Rg.range(0.4, 0.9), Rg.pick([C.WHITE, PAL[6], PAL[5]]), Rg.range(0.6, 1.8))
			if Rg.chance(0.4):
				ps.spawn(SIM.P.MOTE, Rg.range(-1, 1) * W * 0.5, -Rg.range(2, TOP * 0.7), 0.0, -Rg.range(60, 140), Rg.range(0.2, 0.4), PAL[6], 0.7)
		for k in NRUNE:
			if not out[k] and t >= _rune_out(k):
				out[k] = true
				var g := _rune_angle(k)
				var x := M.cos(g) * RR
				var y := M.sin(g) * RR * SY - 5.0
				for _i in 4:
					ps.spawn(SIM.P.STAR, x + Rg.range(-2, 2), y + Rg.range(-2, 2), Rg.range(-14, 14), -Rg.range(10, 40), Rg.range(0.3, 0.55), Rg.pick([C.WHITE, PAL[6]]), Rg.range(0.6, 1.6))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		var lvl := level(t)
		if t < GONE:
			var k := lvl * M.smooth(PEN[0], PEN[1] + 0.2, t)
			p.glow(0, 0, R * 1.3, PAL[4], 0.28 * k)
			for s in [-1, 1]:
				p.glow(s * R * 0.6, 1, R * 0.7, PAL[5], 0.12 * k)
		_shock(p, true)
		_circle(p, true)
		_runes(p, true)
		_column(p)
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		_shock(p, false)
		_circle(p, false)
		_runes(p, false)
		var pen = func(x: float, y: float) -> void:
			SIM.sparkle(p, x, y, 2.0, PAL[6], PAL[5], 0.5)
			p.glow(x, y, 7.0, PAL[6], 0.45)
		if t > PEN[0] and t < PEN[1]:
			for s in [-1, 1]:
				var g: float = PI / 2.0 + s * ((t - PEN[0]) / (PEN[1] - PEN[0])) * PI
				pen.call(M.cos(g) * R, M.sin(g) * R * SY)
		if t > INNER[0] and t < INNER[1]:
			var g: float = -PI / 2.0 + ((t - INNER[0]) / (INNER[1] - INNER[0])) * M.TAU
			pen.call(M.cos(g) * RI, M.sin(g) * RI * SY)
		for e in edges:
			if t > e.t0 and t < e.t0 + e.dur:
				var s: float = (t - e.t0) / e.dur
				pen.call(e.p0[0] + (e.p1[0] - e.p0[0]) * s, (e.p0[1] + (e.p1[1] - e.p0[1]) * s) * SY)
		if t >= FLASH and t < FLASH + 0.24:
			var a := (t - FLASH) / 0.24
			SIM.flare(p, 0, -8, 34.0 * M.pow(1.0 - a, 1.5), 1.0 - a, PAL)
			p.glow(0, -26, 56.0, C.WHITE, 0.5 * (1.0 - a))
		ps.draw(p, "front")
		lights.draw(p)
