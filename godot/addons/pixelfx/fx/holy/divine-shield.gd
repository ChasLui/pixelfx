extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Divine shield",
	desc = "A bubble of gold light round the character: a bright rim and a thin gold film, meridians turning like a slow globe, a sheen sweeping across and sparkles winking on it.",
	tags = ["holy", "shield", "bubble", "barrier", "buff", "character", "loop"],
	size = Vector2i(88, 84),
	origin = Vector2i(44, 68),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"], radius = 29, seed = 8 },
}

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 0.7, crouch = 3, lean = 1, fx = 5, fy = -33, bx = 10, by = -20, ffx = 4, fbx = -2 }],
		[0.6, { turn = 0.7, crouch = 4, lean = 1, fx = 5, fy = -33, bx = 10, by = -20, ffx = 4, fbx = -2 }],
		[1.2, { turn = 0.7, crouch = 3, lean = 1, fx = 5, fy = -35, bx = 10, by = -20, ffx = 4, fbx = -2 }],
		[1.8, { turn = 0.7, crouch = 4, lean = 1, fx = 5, fy = -33, bx = 10, by = -20, ffx = 4, fbx = -2 }],
		[2.4, { turn = 0.7, crouch = 3, lean = 1, fx = 5, fy = -33, bx = 10, by = -20, ffx = 4, fbx = -2 }],
	],
}

const CY := -22.0
const TILT := 0.34
const NN := 4
const FLOOR_SY := 0.26
const T := 2.4

static func on_sphere(r: float, lat: float, lon: float) -> Array:
	var X := r * M.cos(lat) * M.sin(lon)
	var Y := r * M.sin(lat)
	var Z := r * M.cos(lat) * M.cos(lon)
	return [X, CY - (Y * M.cos(TILT) - Z * M.sin(TILT)), Y * M.sin(TILT) + Z * M.cos(TILT)]

static func sheen(t: float) -> float:
	return -1.7 + 3.4 * M.clamp(fposmod(t / T, 1.0) / 0.55)

static func lattice(p, t: float, o: Dictionary, back: bool) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var r: float = o.radius
	var phi := (t / T) * (PI / NN)
	var sw := sheen(t)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.khss_holy_divine_shield(p.C, PackedInt32Array(PAL), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 1 if back else 0, NN]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, r, CY, TILT, phi, sw]))
			return
	var seen := {}
	var dot := func(x: float, y: float, z: float) -> void:
		if (z < 0.0) != back:
			return
		var key := int(floor(x)) * 1000 + int(floor(y))
		var f := absf(z) / r
		var q := (x - (y - CY)) / (r * 1.414)
		var hot := 1.0 if absf(q - sw) < 0.12 else 0.0
		var v = seen.get(key)
		if v == null or f < v[2]:
			var hv := hot
			if hv == 0.0 and v != null:
				hv = v[3]
			seen[key] = [x, y, f, hv]
	for k in 2 * NN:
		var lon := phi + (k * PI) / NN
		var lat := -PI / 2.0
		while lat <= PI / 2.0:
			var pt: Array = on_sphere(r, lat, lon)
			dot.call(pt[0], pt[1], pt[2])
			lat += 0.7 / r
	var lon2 := 0.0
	while lon2 < M.TAU:
		var pt2: Array = on_sphere(r, 0.0, lon2)
		dot.call(pt2[0], pt2[1], pt2[2])
		lon2 += 0.7 / r
	for v in seen.values():
		var x: float = v[0]
		var y: float = v[1]
		var f: float = v[2]
		var hot: float = v[3]
		if back:
			p.blend(x, y, PAL[4], 0.32)
		elif hot != 0.0:
			p.px(x, y, C.WHITE)
		elif f < 0.4:
			p.px(x, y, PAL[6])
		else:
			p.blend(x, y, PAL[6] if f < 0.7 else PAL[5], 0.8 if f < 0.7 else 0.55)

static func film(p, t: float, o: Dictionary, back: bool) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var r: float = o.radius
	var sw := sheen(t)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.holy_divine_shield_film(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, r, CY, sw, int(PAL[5]), int(PAL[6]), back)
			return
	p.each(-r - 1.0, CY - r - 1.0, r + 1.0, CY + r + 1.0, func(x: float, y: float, sx: int, sy: int) -> void:
		var d := sqrt(x * x + (y - CY) * (y - CY)) / r
		if d >= 1.0:
			return
		var q := (x - (y - CY)) / (r * 1.414)
		var hot := maxf(0.0, 1.0 - absf(q - sw) / 0.22)
		var a := (0.07 if back else 0.03) + 0.26 * M.pow(d, 6.0) + 0.2 * hot * (0.3 if back else 1.0)
		p.blend_px(sx, sy, PAL[6] if (hot > 0.5 and not back) else PAL[5], a))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var r: float = o.radius
	var rf := sqrt(r * r - CY * CY)
	film(p, t, o, true)
	lattice(p, t, o, true)
	LIB.oval(p, 0.0, 0.0, rf, rf * FLOOR_SY, PAL[5], 0.8, func(g: float) -> bool: return M.sin(g) < 0.0)
	p.glow(0.0, CY, r * 1.1, PAL[4], 0.14)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var r: float = o.radius
	var rf := sqrt(r * r - CY * CY)
	var A = o.get("actor")
	if A != null:
		for e in LIB.shape_of(A).out:
			p.light(e[0], e[1], PAL[5], 0.3)
	film(p, t, o, false)
	lattice(p, t, o, false)
	var sw := sheen(t)
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.khss_holy_divine_shield(p.C, PackedInt32Array(PAL), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 0, NN]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, r, CY, TILT, 0.0, sw]))
			used_nat = true
	if not used_nat:
		var n := int(ceil(r * M.TAU * 1.4))
		for j in n:
			var g := (float(j) / n) * M.TAU
			var x := M.cos(g) * r
			var y := CY + M.sin(g) * r
			var q := (x - (y - CY)) / (r * 1.414)
			var lit := M.cos(g + 2.36)
			var hot := absf(q - sw) < 0.15
			p.dot(x, y, C.WHITE if (hot or lit > 0.75) else (PAL[6] if lit > -0.2 else PAL[5]), 1.0)
			p.dot(M.cos(g) * (r - 1.0), CY + M.sin(g) * (r - 1.0), PAL[4], 0.35 + 0.3 * lit)
	p.glow_ring(0.0, CY, r, 6.0, PAL[4], 0.32)
	var phi := (t / T) * (PI / NN)
	for k in 2 * NN:
		var pt: Array = on_sphere(r, 0.0, phi + (k * PI) / NN)
		var x: float = pt[0]
		var y: float = pt[1]
		var z: float = pt[2]
		if z < r * 0.15:
			continue
		p.px(x, y, C.WHITE)
		if z > r * 0.45:
			for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.blend(x + e[0], y + e[1], PAL[6], 0.7)
		p.glow(x, y, 4.0, PAL[5], 0.3)
	var pole: Array = on_sphere(r, PI / 2.0, 0.0)
	SIM.sparkle(p, pole[0], pole[1], 2.0 + M.jround(1.5 + 1.5 * M.sin((t / T) * M.TAU * 2.0)), C.WHITE, PAL[6], 0.45)
	for off in [0.0, PI]:
		var g: float = (t / T) * M.TAU + off + 0.8
		SIM.sparkle(p, M.cos(g) * r, CY + M.sin(g) * r, 2.0, C.WHITE, PAL[6], 0.4)
	var g3 := 3.55
	while g3 < 4.2:
		p.px(M.cos(g3) * r * 0.74, CY + M.sin(g3) * r * 0.74, C.WHITE if (g3 > 3.7 and g3 < 4.05) else PAL[6])
		g3 += 0.04
	p.px(M.cos(3.4) * r * 0.62, CY + M.sin(3.4) * r * 0.62, C.WHITE)
	var g4 := 0.45
	while g4 < 0.8:
		p.dot(M.cos(g4) * r * 0.8, CY + M.sin(g4) * r * 0.8, PAL[5], 0.6)
		g4 += 0.05
	LIB.oval(p, 0.0, 0.0, rf, rf * FLOOR_SY, func(g: float) -> int: return C.WHITE if M.sin(g) > 0.6 else PAL[6], 1.0, func(g: float) -> bool: return M.sin(g) >= 0.0)
	for i in range(-2, 3):
		p.glow(i * rf * 0.5, 0.0, 12.0, PAL[4], 0.18)
	FLY.cycle(t, T, 9, o.seed, func(g) -> float: return g.range(0.35, 0.6), func(age: float, life: float, R, _i: int) -> void:
		var lat: float = R.range(-1.2, 1.3)
		var lon: float = R.range(0.0, M.TAU) + phi
		var pt: Array = on_sphere(r, lat, lon)
		var k := M.sin((age / life) * PI)
		if pt[2] < 0.0:
			return
		SIM.sparkle(p, pt[0], pt[1], 1.0 + 2.5 * k * R.range(0.6, 1.0), C.WHITE, PAL[6], 0.45 * k))
	FLY.cycle(t, T, 12, o.seed + 1, func(g) -> float: return g.range(1.2, 2.2), func(age: float, life: float, R, _i: int) -> void:
		var x0: float = R.range(-0.7, 0.7) * r
		var u := age / life
		var x := x0 + M.sin(u * 6.0 + R.range(0.0, 6.0)) * 2.0
		var y := CY + r * 0.75 - u * r * 1.4
		if sqrt(x * x + (y - CY) * (y - CY)) > r - 2.0:
			return
		p.dot(x, y, PAL[6] if u < 0.5 else PAL[5], M.sin(u * PI))
		p.light(x, y, PAL[5], 0.4 * M.sin(u * PI)))
