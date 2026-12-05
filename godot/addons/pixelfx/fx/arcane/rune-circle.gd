extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Rune circle",
	desc = "A rune circle turns on the floor in perspective: a carousel of runes lit by chasing light, a turning square, ticks, motes rising off it.",
	tags = ["arcane", "rune", "circle", "magic", "aura", "ground", "loop"],
	size = Vector2i(136, 100),
	origin = Vector2i(68, 80),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 8,
	},
}

const D := 4.0
const R := 46.0
const RR := 39.0
const RI := 23.0
const RC := 7.0
const SY := 0.3
const NR := 12

static func _at(g: float, r: float) -> Array:
	return [M.cos(g) * r, M.sin(g) * r * SY]

static func _gap(a: float, b: float) -> float:
	return absf(M.atan2(M.sin(a - b), M.cos(a - b)))

static func circle(p, F: Array, t: float, far: bool) -> void:
	var ph := t / D
	var spin := (ph * M.TAU) / 4.0
	var keep = func(g: float) -> bool: return M.sin(g) < 0.0 if far else M.sin(g) >= 0.0
	var chase := ph * M.TAU * 2.0
	var lit = func(g: float, w: float) -> bool: return _gap(g, chase) < w or _gap(g, chase + PI) < w
	var tone = func(g: float, hi: int, lo: int) -> int: return lo if M.sin(g) < 0.0 else hi
	var used_nat_r := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.kfa_rune_circle_rings(p.C, LIB._pack_i32(F), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if far else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, chase, R, RI, RC, SY]))
			used_nat_r = true
	if not used_nat_r:
		LIB.floor_ring(p, 0, 0, R, SY, func(g: float) -> int: return C.WHITE if lit.call(g, 0.22) else (F[6] if lit.call(g, 0.5) else tone.call(g, F[6], F[5])), 1.0, keep)
		LIB.floor_ring(p, 0, 0, RI, SY, func(g: float) -> int: return tone.call(g, F[5], F[4]), 1.0, keep)
		LIB.floor_ring(p, 0, 0, RC, SY, func(g: float) -> int: return tone.call(g, F[6], F[5]), 1.0, keep)
	for j in 16:
		var g := spin + ((j + 0.5) * M.TAU) / 16.0
		if (M.sin(g) < 0.0) != far:
			continue
		var xy := _at(g, R + 3.5)
		var hot: bool = lit.call(g, 0.3)
		p.px(xy[0], xy[1], C.WHITE if hot else tone.call(g, F[5] if j % 2 else F[6], F[4]))
		if j % 2 == 0:
			for d in [[1, 0], [-1, 0]]:
				p.px(xy[0] + d[0], xy[1] + d[1], F[6] if hot else tone.call(g, F[4], F[3]))
	var pts := []
	for k in 4:
		pts.append(_at(-spin + (k * M.TAU) / 4.0 + PI / 4.0, RI))
	for k in 4:
		var ax: float = pts[k][0]
		var ay: float = pts[k][1]
		var bx: float = pts[(k + 1) % 4][0]
		var by: float = pts[(k + 1) % 4][1]
		if (ay < 0.0) != (by < 0.0):
			var u := ay / (ay - by)
			var mx := ax + (bx - ax) * u
			if (ay < 0.0) == far:
				bx = mx
				by = 0.0
			else:
				ax = mx
				ay = 0.0
		elif (ay < 0.0) != far:
			continue
		p.line(ax, ay, bx, by, F[4] if far else F[5])
	var gs := []
	for k in NR:
		var g := spin + ((k + 0.5) * M.TAU) / NR
		if (M.sin(g) < 0.0) == far:
			gs.append([k, g])
	gs.sort_custom(func(a, b) -> bool: return M.sin(a[1]) < M.sin(b[1]))
	for e in gs:
		var k: int = e[0]
		var g: float = e[1]
		var xy := _at(g, RR)
		var hot: bool = lit.call(g, 0.2)
		var bob := M.sin(ph * M.TAU * 4.0 + 4.0 * g) * 0.5
		LIB.glyph(p, [0, 3, 5][k % 3], xy[0], xy[1] - 1.0 + bob, C.WHITE if hot else (F[5] if far else F[6]), 1.0, F[5] if hot else (F[2] if far else F[3]))
		p.glow(xy[0], xy[1] - 3.0, 10.0 if hot else 6.0, F[5], 0.5 if hot else (0.12 if far else 0.22))
		p.glow(xy[0], xy[1], 5.0, F[4], 0.15)

static func motes(p, F: Array, t: float, S: int, far: bool) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_rune_circle_motes(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(F), PackedInt32Array([p.w, p.h, p.ox, p.oy, S, 1 if far else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, R, RR, RI, SY]))
			LIB._merge_ly(p, sp_ly)
			return
	FLY.cycle(t, D, 76, S * 5 + 1, func(g: RNG.Rng) -> float: return g.range(1.1, 1.9), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var g0 := r.range(0, M.TAU)
		var r0 = r.pick([R, R, RR, RR, RI])
		var q := age / life
		var g := g0 + q * r.range(0.6, 1.4)
		if (M.sin(g) < 0.0) != far:
			return
		var rr: float = r0 * (1.0 - 0.35 * q)
		var h := 2.0 + M.ease("outQuad", q) * r.range(26, 52)
		var x := M.cos(g) * rr
		var y := M.sin(g) * rr * SY - h
		var a := minf(1.0, q * 5.0) * (1.0 - M.smooth(0.65, 1.0, q))
		var big := r.chance(0.2)
		var col: int = C.WHITE if r.chance(0.3) else (F[6] if r.chance(0.6) else F[5])
		LIB.mote(p, x, y, -M.sin(g) * rr * 0.8, -36.0 * (1.0 - q) - 10.0, col, 1.1 if big else r.range(0.55, 0.9), a, 0.5 if big else 0.3))
	FLY.cycle(t, D, 14, S * 5 + 2, 0.45, func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var g := r.range(0, M.TAU)
		if (M.sin(g) < 0.0) != far:
			return
		var rr := r.range(8, R)
		var x := M.cos(g) * rr
		var y := M.sin(g) * rr * SY - r.range(6, 34)
		var k := M.sin((age / life) * PI)
		SIM.sparkle(p, x, y, 1.0 + 2.4 * k, F[6], F[5], 0.35 * k))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 8)
	var pulse := 0.85 + 0.15 * M.sin((t / D) * M.TAU * 4.0)
	p.glow(0, 0, R * 1.4, F[4], 0.24 * pulse)
	for s in [-1, 1]:
		p.glow(s * R * 0.55, 1, R * 0.7, F[5], 0.12 * pulse)
	var h := 0
	while h < 66:
		p.glow(0, -h, 26.0, F[4], 0.11 * pulse * (1.0 - h / 80.0))
		h += 6
	circle(p, F, t, true)
	motes(p, F, t, o.seed, true)

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 8)
	var chase := (t / D) * M.TAU * 2.0
	circle(p, F, t, false)
	motes(p, F, t, o.seed, false)
	for g in [chase, chase + PI]:
		var xy := _at(g, R)
		SIM.sparkle(p, xy[0], xy[1], 2.5 + M.sin(t * 30.0) * 0.8, F[6], F[5], 0.5)
		p.glow(xy[0], xy[1], 14.0, F[5], 0.4)
