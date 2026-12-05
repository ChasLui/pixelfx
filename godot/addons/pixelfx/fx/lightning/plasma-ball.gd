const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const META := {
	name = "Plasma ball",
	desc = "A glass globe on a dark pedestal: wandering plasma tendrils reach from the core to the glass and fan out in bright feet where they touch it, lighting the stand and floor.",
	tags = ["lightning", "electric", "plasma", "lamp", "prop", "loop"],
	size = Vector2i(112, 104),
	origin = Vector2i(56, 96),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1a0828", "#3b0f5e", "#6a1d9c", "#a03ad6", "#d46cf2", "#f2a8ff", "#ffe2ff", "#ffffff"],
		tendrils = 9,
		seed = 6,
	},
}

const FPS := 30.0
const N := 90
const GX := 0.0
const GY := -55.0
const RG := 24.0

static var BASE: Array = C.ramp(["#0d0b12", "#17131f", "#231d2d", "#342b43", "#4b3f60", "#6b5c87"])
static var BASE_I32 := PackedInt32Array()

static func _base_i32() -> PackedInt32Array:
	if BASE_I32.is_empty():
		BASE_I32.resize(BASE.size())
		for i in BASE.size():
			BASE_I32[i] = int(BASE[i])
	return BASE_I32

static func _pal_i32(PAL: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(PAL.size())
	for i in PAL.size():
		out[i] = int(PAL[i])
	return out

static func tendril(i: int, n: int, ph: float, seed) -> Dictionary:
	var a := ((i + 0.5) / n) * M.TAU + 0.9 * M.loop_noise(ph, 0.9, seed + i * 7)
	var z := M.loop_noise(ph, 0.7, seed + i * 7 + 3)
	var rho := RG * (0.72 + 0.28 * sqrt(1.0 - minf(1.0, z * z * 1.6)))
	return {
		a = a,
		front = z > -0.15,
		ex = GX + M.cos(a) * rho,
		ey = GY + M.sin(a) * rho,
		rim = rho > RG * 0.93,
		w1 = M.loop_noise(ph, 1.1, seed + i * 7 + 5),
		w2 = M.loop_noise(ph, 1.3, seed + i * 7 + 6),
	}

static func pedestal(p, PAL: Array, glow: float) -> void:
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.lightning_plasma_ball(p.C, _pal_i32(PAL), _base_i32(), PackedInt32Array([0, p.w, p.h, p.ox, p.oy, int(C.WHITE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, GX, GY, RG, glow]))
			used_nat = true
	if not used_nat:
		p.shade(-18.0, -32.0, 18.0, 0.0, func(x: float, y: float, o) -> void:
			var hw := 7.0 if y < -27.0 else (9.0 + ((y + 27.0) / 25.0) * 6.0 if y < -2.0 else 16.0)
			if absf(x) > hw:
				return
			var u := (x / hw + 1.0) / 2.0
			if y < -27.0:
				o.c = (PAL[4] if u < 0.6 else BASE[5]) if y < -30.0 else (BASE[5] if u < 0.3 else (BASE[3] if u < 0.75 else BASE[1]))
				return
			if y >= -2.0:
				o.c = (BASE[4] if u < 0.55 else BASE[2]) if y < -1.0 else BASE[1]
				return
			var i := 2 if u < 0.1 else (3 if u < 0.2 else (5 if u < 0.3 else (4 if u < 0.42 else (3 if u < 0.6 else (2 if u < 0.8 else (1 if u < 0.92 else 0))))))
			o.c = C.mix(BASE[i], PAL[4], 0.3 * glow) if y < -24.0 and u < 0.5 else (BASE[maxi(0, i - 1)] if y > -5.0 else BASE[i]))
	p.px(9.0, -9.0, PAL[5])
	p.glow(9.0, -9.0, 3.0, PAL[5], 0.5)

static func draw_tendril(p, q: Dictionary, i: int, bright: bool, seed, f: int, PAL: Array) -> void:
	var sx := GX + M.cos(q.a) * 4.5
	var sy := GY + M.sin(q.a) * 4.5
	var dx: float = q.ex - sx
	var dy: float = q.ey - sy
	var L := sqrt(dx * dx + dy * dy)
	var nx := -dy / L
	var ny := dx / L
	var r = RNG.rng(seed, 17, i, f)
	var pts := []
	var m := maxi(4, int(M.jround(L / 2.2)))
	var j := 0
	while j <= m:
		var u := j / float(m)
		var w: float = 3.2 * q.w1 * M.sin(PI * u) + 1.6 * q.w2 * M.sin(M.TAU * u + i)
		var jit := 0.0
		if j != 0 and j < m:
			jit = r.range(-0.7, 0.7)
		pts.append([sx + dx * u + nx * (w + jit), sy + dy * u + ny * (w + jit)])
		j += 1
	var paths := [{ pts = pts, w = 1.0 }]
	for k in 3:
		var bx: float = pts[m - 2][0]
		var by: float = pts[m - 2][1]
		var ang: float = q.a + (k - 1) * r.range(0.25, 0.45)
		var l: float = r.range(2.5, 5.0)
		var mx: float = bx + M.cos(ang) * l * 0.5 + r.range(-0.6, 0.6)
		var my: float = by + M.sin(ang) * l * 0.5 + r.range(-0.6, 0.6)
		paths.append({ pts = [[bx, by], [mx, my], [bx + M.cos(ang) * l, by + M.sin(ang) * l]], w = 0.5 })
	var hot := r.next() < 0.2
	for q2 in paths:
		var pp: Array = q2.pts
		for k in range(pp.size() - 1):
			var ax: float = pp[k][0]
			var ay: float = pp[k][1]
			var bx: float = pp[k + 1][0]
			var by: float = pp[k + 1][1]
			var u := k / float(pp.size() - 1)
			if bright and q2.w >= 1:
				p.line(ax + 1.0, ay + 1.0, bx + 1.0, by + 1.0, PAL[3])
			var c: int
			if not bright:
				c = PAL[3] if q2.w >= 1 else PAL[2]
			elif q2.w < 1:
				c = PAL[6]
			elif hot or u > 0.75:
				c = PAL[6]
			elif u < 0.2:
				c = PAL[6]
			else:
				c = PAL[5]
			p.line(ax, ay, bx, by, c)
			if q2.w >= 1 and k % 3 == 0:
				p.glow(ax, ay, 6.0 if bright else 4.0, PAL[4], (0.4 if hot else 0.24) if bright else 0.12)
	if bright:
		p.circle(q.ex, q.ey, 1.6, PAL[6])
		p.px(q.ex, q.ey, C.WHITE)
		p.glow(q.ex, q.ey, 9.0, PAL[5], 0.55)
		if q.rim:
			for s in [-1, 1]:
				p.px(GX + M.cos(q.a + s * 0.09) * (RG - 0.5), GY + M.sin(q.a + s * 0.09) * (RG - 0.5), PAL[6])
	else:
		p.glow(q.ex, q.ey, 6.0, PAL[4], 0.25)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL := C.fit(o.palette, 8)
	var f := int(floor(t * FPS + 1e-6)) % N
	var ph := f / float(N)
	var n: int = o.tendrils
	var R = RNG.rng(o.seed, 3, f)
	var pulse := 0.85 + 0.15 * M.sin(ph * M.TAU * 6.0) + 0.1 * (R.next() - 0.5)
	var ts := []
	for i in n:
		ts.append(tendril(i, n, ph, o.seed))
	p.glow(0.0, -6.0, 52.0, PAL[3], 0.22 * pulse)
	var nat = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
	var pal_i: PackedInt32Array = _pal_i32(PAL) if nat != null else PackedInt32Array()
	var base_i: PackedInt32Array = _base_i32() if nat != null else PackedInt32Array()
	if nat != null:
		nat.lightning_plasma_ball(p.C, pal_i, base_i, PackedInt32Array([0, p.w, p.h, p.ox, p.oy, int(C.WHITE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, GX, GY, RG, pulse]))
		p.px(9.0, -9.0, PAL[5])
		p.glow(9.0, -9.0, 3.0, PAL[5], 0.5)
		nat.lightning_plasma_ball(p.C, pal_i, base_i, PackedInt32Array([1, p.w, p.h, p.ox, p.oy, int(C.WHITE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, GX, GY, RG, pulse]))
	else:
		pedestal(p, PAL, pulse)
		p.shade(GX - RG, GY - RG, GX + RG, GY + RG, func(x: float, y: float, _o) -> void:
			var d := sqrt((x - GX) * (x - GX) + (y - GY) * (y - GY))
			if d < RG - 0.5:
				p.blend(x, y, PAL[1] if d > RG - 4.0 else PAL[0], 0.22 + 0.4 * M.pow(d / RG, 4.0)))
	p.glow(GX, GY, RG + 14.0, PAL[3], 0.32 * pulse)
	p.glow_ring(GX, GY, RG - 1.0, 5.0, PAL[3], 0.22 * pulse)
	for i in n:
		if not ts[i].front:
			draw_tendril(p, ts[i], i, false, o.seed, f, PAL)
	var cr := 3.6 + 0.5 * pulse
	p.circle(GX, GY, cr + 1.3, PAL[3])
	p.circle(GX, GY, cr, PAL[5])
	p.circle(GX - 0.6, GY - 0.6, cr * 0.55, PAL[6])
	p.circle(GX - 0.8, GY - 0.8, cr * 0.25, C.WHITE)
	p.glow(GX, GY, 16.0, PAL[5], 0.65 * pulse)
	for i in n:
		if ts[i].front:
			draw_tendril(p, ts[i], i, true, o.seed, f, PAL)
	p.ring(GX, GY, RG + 1.6, 1.0, PAL[1])
	if nat != null:
		nat.lightning_plasma_ball(p.C, pal_i, base_i, PackedInt32Array([2, p.w, p.h, p.ox, p.oy, int(C.WHITE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, GX, GY, RG, pulse]))
	else:
		p.ring(GX, GY, RG + 0.6, 1.1, func(_v, a) -> int: return PAL[5] if a > 2.2 and a < 3.3 else (PAL[4] if a > 0.3 and a < 1.3 else PAL[3]))
		p.arc(GX, GY, RG - 1.6, 1.3, 3.55, 4.55, func(u, _v) -> int: return C.WHITE if u > 0.25 and u < 0.7 else PAL[6])
	var aa := 0.35
	while aa < 1.15:
		p.dot(GX + M.cos(aa) * (RG - 2.6), GY + M.sin(aa) * (RG - 2.6), PAL[4], 0.85)
		aa += 0.045
	p.px(GX - RG * 0.42, GY - RG * 0.62, C.WHITE)
