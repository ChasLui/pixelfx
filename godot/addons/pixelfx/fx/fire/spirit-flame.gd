const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Spirit flame",
	desc = "A cold blue-teal ghost fire floating in the air: a bright rim round a hollow dark heart, a wave climbing its wispy tail, curls breaking off, cold sparks rising.",
	tags = ["fire", "spirit", "ghost", "magic", "cold", "ambient", "loop"],
	size = Vector2i(80, 124),
	origin = Vector2i(40, 94),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#040a16", "#08203a", "#0b3a52", "#0f5e6e", "#16908e", "#2cc4b4", "#7ef0dc", "#c8fff2", "#ffffff"],
		seed = 7,
	},
}

const D := 3.0
const GHOST := [[1, 1, 1], [0.8, 0.92, 3], [0.6, 0.78, 6], [0.3, 0.42, 2], [0.14, 0.22, 0]]

static func ghost_tongue(p, x: float, y: float, h: float, w: float, centre: Callable, N: Callable, n: float, H: Array, layers: Array, jit := 0.5) -> void:
	for e in layers:
		var lw = e[0]
		var lh = e[1]
		var ri: int = e[2]
		var L: float = h * lh
		var c: int = H[ri]
		var r := 0.0
		while r <= L:
			var u := r / maxf(1.0, L)
			var v := r / h
			var half: float = w * lw * M.pow(1.0 - u, 0.75) * minf(1.0, (r + 1.5) / 4.0) + N.call(6, n, r * 0.4) * jit * u
			if half >= 0.3:
				var cx: float = x + centre.call(v, r)
				var Y := M.jround(y - r)
				var px := int(M.jround(cx - half))
				var x1 := int(M.jround(cx + half))
				while px <= x1:
					p.px(px, Y, c)
					px += 1
			r += 1.0

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var S = o.seed
	var NL := LIB.noise_for(D)
	var ph := t / D
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate, seed, off)
	var COLD := C.mix(H[3], C.WHITE, 0.15)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_spirit_flame_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(H), PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(COLD)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t]))
			LIB._merge_ly(p, sp_ly)
			return
	var bob := M.sin(ph * M.TAU) * 1.5
	var lean: float = N.call(0.67, S + 2) * 3.0
	var wave := func(v: float, r: float, k: float) -> float:
		return (M.sin(r * 0.24 - ph * M.TAU * 2.0 + k) * 2.2 + M.sin(r * 0.11 - ph * M.TAU + k * 0.5) * 3.2) * v * v + lean * v * v
	var H0: float = 44.0 * (0.92 + 0.08 * N.call(1.3, S + 3))
	var y0 := bob

	var br: float = 0.9 + 0.1 * N.call(2, S + 4)
	p.glow(0, y0 - 16, 60, COLD, 0.36 * br)
	p.glow(wave.call(0.5, 20.0, 0.0) * 0.5, y0 - 20, 26, H[2], 0.2 * br)

	var make_curl := func(r, _j) -> Dictionary:
		var x0: float = r.range(-4.0, 4.0)
		var yc: float = -H0 * r.range(0.55, 0.95)
		var vx0: float = r.range(-7.0, 7.0)
		var vy0: float = -r.range(10.0, 22.0)
		var life0: float = r.range(1.0, 1.9)
		var s0: float = r.range(1.4, 2.8)
		var a0: float = r.range(0.0, M.TAU)
		var w0: float = r.range(2.0, 3.5)
		return { x = x0, y = yc, vx = vx0, vy = vy0, life = life0, s = s0, a = a0, w = w0 }
	var draw_curl := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(q.x + wave.call(0.9, 26.0, 0.0) * 0.5, q.y + y0, q.vx, q.vy, age, 0.0, -6.0, 1.2, 0.6)
		var k: float = 1.0 - age / q.life
		var cx: float = xy[0] + M.sin(age * q.w + q.a) * 3.0 * (age + 0.2)
		var a: float = minf(1.0, age * 5.0) * k
		LIB.soft(p, cx, xy[1], q.s * (0.8 + age * 0.8), H[4], 0.35 * a)
		LIB.soft(p, cx - 0.4, xy[1] - 0.6, q.s * 0.5 * (0.8 + age * 0.5), H[2], 0.4 * a * k)
		p.glow(cx, xy[1], 6, H[3], 0.15 * a)
	LIB.looped(t, D, 40, S + 300, make_curl, draw_curl)

	var wl: float = maxf(0.0, 0.25 + 0.55 * N.call(1.7, S + 6))
	var wr: float = maxf(0.0, 0.25 + 0.55 * N.call(1.7, S + 7))
	if wl > 0.12:
		var cl := func(v: float, r: float) -> float:
			return wave.call(v, r, 2.1) - 6.0 * v * v + 3.0 * M.sin(v * 5.0 - ph * M.TAU * 2.0) * v
		ghost_tongue(p, -4, y0 - 4, H0 * wl, 2.4, cl, N, S * 11 + 1, H, GHOST)
	if wr > 0.12:
		var cr := func(v: float, r: float) -> float:
			return wave.call(v, r, -1.8) + 6.0 * v * v - 3.0 * M.sin(v * 5.0 - ph * M.TAU * 2.0 + 1.0) * v
		ghost_tongue(p, 4.2, y0 - 4, H0 * wr, 2.4, cr, N, S * 11 + 2, H, GHOST)
	var cb := func(v: float, r: float) -> float:
		return wave.call(v, r, 0.0)
	ghost_tongue(p, 0, y0, H0, 8.6, cb, N, S * 11, H, GHOST, 0.6)

	for k in [0, 1]:
		var r := 4.0
		while r < H0 * 0.72:
			var v := r / H0
			var x: float = wave.call(v, r, 0.0) + M.sin(r * 0.35 - ph * M.TAU * 3.0 + k * PI) * 2.2 * (1.0 - v)
			var on := M.sin(r * 0.2 - ph * M.TAU * 4.0 + k * 2.0) > 0.2
			if on:
				p.px(x, y0 - r, H[2] if k != 0 else H[1])
			r += 1.0

	for v in [0.2, 0.45, 0.7]:
		p.glow(wave.call(v, H0 * v, 0.0), y0 - H0 * v, 12, H[2], 0.16 * br)
	p.glow(0, y0 - 4, 9, H[1], 0.22 + 0.06 * N.call(3, S + 5))

	var make_spark := func(r, _j) -> Dictionary:
		var x0: float = r.range(-7.0, 7.0)
		var yc: float = -r.range(4.0, 28.0)
		var vx0: float = r.range(-12.0, 12.0)
		var vy0: float = -r.range(14.0, 34.0)
		var life0: float = r.range(0.9, 1.8)
		var a0: float = r.range(0.0, M.TAU)
		return { x = x0, y = yc, vx = vx0, vy = vy0, life = life0, a = a0 }
	var draw_spark := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(q.x, q.y + y0, q.vx, q.vy, age, 0.0, -10.0, 1.2, 1.2)
		var k: float = 1.0 - age / q.life
		var tw: float = 0.5 + 0.5 * M.sin(age * 14.0 + q.a)
		var sx: float = xy[0] + M.sin(age * 3.0 + q.a) * 3.0
		if k * (0.4 + 0.6 * tw) < 0.2:
			return
		p.px(sx, xy[1], H[0] if (tw > 0.7 and k > 0.5) else (H[1] if k > 0.5 else H[3]))
		if tw > 0.85 and k > 0.6:
			p.px(sx - 1, xy[1], H[3])
			p.px(sx + 1, xy[1], H[3])
			p.px(sx, xy[1] - 1, H[3])
			p.px(sx, xy[1] + 1, H[3])
		p.glow(sx, xy[1], 4, H[2], 0.3 * k)
	LIB.looped(t, D, 34, S + 400, make_spark, draw_spark)
