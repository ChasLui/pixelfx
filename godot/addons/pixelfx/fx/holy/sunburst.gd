extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Sunburst",
	desc = "A white-hot core in a gold corona; long and short rays turn slowly round it, breathing, with glints running out along them that wink at the tips.",
	tags = ["holy", "sun", "radiant", "rays", "light", "glow", "loop"],
	size = Vector2i(128, 128),
	origin = Vector2i(64, 64),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "dark",
	options = { palette = ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"], rays = 8, seed = 3 },
}

const CORE := 4.5
const RING := 7.5
const R0 := 9.0
const T := 4.0

static func ray(p, PAL: Array, a: float, L: float, w0: float, k: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_holy_sunburst(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, a, L, w0, k, R0]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var ca := M.cos(a)
	var sa := M.sin(a)
	var x1 := ca * (R0 + L)
	var y1 := sa * (R0 + L)
	var pad := w0 + 1.0
	p.shade(minf(0.0, x1) - pad, minf(0.0, y1) - pad, maxf(0.0, x1) + pad, maxf(0.0, y1) + pad, func(x: float, y: float, out) -> void:
		var along := x * ca + y * sa - R0
		var u := along / L
		if u < 0.0 or u > 1.0:
			return
		var across := absf(-x * sa + y * ca)
		var w := (w0 / 2.0) * (1.0 - u * 0.85) + 0.25
		if across > w:
			return
		var spine := across < 0.5
		var rim := across > w - 0.6 and w > 0.9
		if spine:
			out.c = C.WHITE if u < 0.4 else (PAL[6] if u < 0.75 else PAL[5])
		elif rim and u > 0.15:
			out.c = PAL[3]
		else:
			out.c = PAL[6] if u < 0.3 else (PAL[5] if u < 0.62 else PAL[4])
		out.a = k if u < 0.72 else k * (1.0 - (u - 0.72) / 0.28) * 1.2)
	p.glow_line(ca * R0, sa * R0, ca * (R0 + L * 0.8), sa * (R0 + L * 0.8), 5.0, PAL[5], 0.16 * k)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var N: int = int(o.rays) * 2
	var rot := (t / T) * ((2.0 * M.TAU) / N)
	var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
	var nat = p._get_nat() if direct else null
	var pal_p := PackedInt32Array(PAL) if nat != null else PackedInt32Array()
	p.glow(0.0, 0.0, 62.0, PAL[4], 0.3 + 0.06 * M.sin((t / T) * M.TAU * 2.0))
	if nat != null:
		nat.khss_holy_sunburst(p.C, p.L, p._lx0, p._lx1, pal_p, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, N]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, rot, t, T, R0]))
	else:
		for i in N:
			var a := rot + ((i + 0.5) * M.TAU) / N
			var L := 14.0 + 6.0 * M.sin(a * 3.0 + (t / T) * M.TAU)
			p.line(M.cos(a) * (R0 + 1.0), M.sin(a) * (R0 + 1.0), M.cos(a) * (R0 + L), M.sin(a) * (R0 + L), func(u: float, _v: float) -> int: return PAL[6] if u < 0.3 else PAL[5], func(u: float, _v: float) -> float: return 0.7 - u * 0.8)
	for i in N:
		var a := rot + (i * M.TAU) / N
		var long := i % 2 == 0
		var breathe := 0.86 + 0.14 * M.sin(a * 3.0 - (t / T) * M.TAU * 2.0)
		var L := (36.0 if long else 21.0) * breathe
		if nat != null:
			var sp: int = nat.khss_holy_sunburst(p.C, p.L, p._lx0, p._lx1, pal_p, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, a, L, 4.0 if long else 2.6, 1.0, R0]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
		else:
			ray(p, PAL, a, L, 4.0 if long else 2.6, 1.0)
		if long:
			var g := M.fract((t / T) * 2.0 + (a * 3.0) / M.TAU)
			var r := R0 + g * L
			if g < 0.9:
				p.px(M.cos(a) * r, M.sin(a) * r, C.WHITE)
				p.glow(M.cos(a) * r, M.sin(a) * r, 5.0, PAL[6], 0.45 * (1.0 - g))
			else:
				SIM.sparkle(p, M.cos(a) * (R0 + L), M.sin(a) * (R0 + L), 1.0 + 3.0 * M.sin(((g - 0.9) / 0.1) * PI), C.WHITE, PAL[6], 0.5)
	if nat != null:
		nat.khss_holy_sunburst(p.C, p.L, p._lx0, p._lx1, pal_p, PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, T, CORE, RING]))
	else:
		p.shade(-RING - 2.0, -RING - 2.0, RING + 2.0, RING + 2.0, func(x: float, y: float, out) -> void:
			var d := sqrt(x * x + y * y)
			if d > RING:
				return
			var flick := 0.5 + 0.5 * M.sin(M.atan2(y, x) * 5.0 + (t / T) * M.TAU * 3.0)
			out.c = C.WHITE if d < CORE else ((C.WHITE if flick > 0.6 else PAL[6]) if d < CORE + 1.5 else (PAL[5] if flick > 0.5 else PAL[4])))
	p.glow(0.0, 0.0, 16.0, C.WHITE, 0.28)
	FLY.cycle(t, T, 10, o.seed, func(g) -> float: return g.range(0.35, 0.7), func(age: float, life: float, R, _i: int) -> void:
		var a: float = R.range(0.0, M.TAU)
		var d: float = R.range(16.0, 44.0)
		var k := M.sin((age / life) * PI)
		SIM.sparkle(p, M.cos(a) * d, M.sin(a) * d, 1.0 + 2.4 * k * R.range(0.5, 1.0), C.WHITE, PAL[5], 0.4 * k))
