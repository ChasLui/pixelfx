const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Fire tornado",
	desc = "A spinning funnel of fire: spiral bands turning round it, licks flung off its sides, a ring of flame whirling at its foot, embers orbiting it in and out of view.",
	tags = ["fire", "tornado", "vortex", "spell", "aoe", "loop"],
	size = Vector2i(120, 152),
	origin = Vector2i(60, 136),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		height = 80,
		seed = 4,
	},
}

const D := 2.0
const SPIN := 3.0
static var SMOKE1: int = C.hex("#5b5566")

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var S = o.seed
	var HT: float = o.height
	var ph := t / D
	var NL := LIB.noise_for(D)
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate, seed, off)
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
	var SMOKE := C.mix(SMOKE1, H[6], 0.25)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_fire_tornado_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(H), LIB.SIM.SMOKE_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(GLOW), int(SMOKE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, HT]))
			LIB._merge_ly(p, sp_ly)
			return
	var EMB := [H[1], H[2], H[4], H[6]]
	var cx := func(v: float, tt: float) -> float:
		return 3.2 * M.sin(v * 4.2 - (tt / D) * M.TAU * 2.0) * v + 2.0 * M.sin((tt / D) * M.TAU) * v
	var rad := func(v: float) -> float:
		return 3.5 + 15.0 * M.pow(v, 1.35)
	var spin := func(v: float, tt: float) -> float:
		return (tt / D) * M.TAU * SPIN + v * 5.5

	var orbit := []
	var make_orbit := func(r, _j) -> Dictionary:
		var v0: float = r.range(0.02, 0.7)
		var rise: float = r.range(0.12, 0.3)
		var a: float = r.range(0.0, M.TAU)
		var w: float = r.range(4.0, 7.0)
		var out: float = r.range(4.0, 12.0)
		var life: float = r.range(1.2, 2.4)
		var big: bool = r.chance(0.2)
		return { v0 = v0, rise = rise, a = a, w = w, out = out, life = life, big = big }
	var draw_orbit := func(q: Dictionary, age: float, _i) -> void:
		var v: float = q.v0 + q.rise * age
		var R: float = rad.call(minf(1.0, v)) + q.out + age * 4.0
		var a: float = q.a + q.w * age
		var k: float = 1.0 - age / q.life
		var ov := minf(1.0, v)
		var x: float = cx.call(ov, t) + M.cos(a) * R
		var y: float = -v * HT + M.sin(a) * R * 0.28
		var z := M.sin(a)
		orbit.append([x, y, z, k, -M.sin(a) * R * q.w, M.cos(a) * R * q.w * 0.28, q.big])
	LIB.looped(t, D, 30, S + 500, make_orbit, draw_orbit)

	var embers := func(front: bool) -> void:
		for e in orbit:
			if (e[2] >= 0) != front or e[3] <= 0:
				continue
			var vx: float = e[4]
			var vy: float = e[5]
			var sp := sqrt(vx * vx + vy * vy)
			if sp == 0:
				sp = 1.0
			var L: float = minf(5.0, 1.0 + sp * 0.025)
			var c: int = EMB[0] if e[3] > 0.6 else (EMB[1] if e[3] > 0.3 else EMB[2])
			var col := func(u: float, _v: float) -> int:
				return c if u > 0.6 else (EMB[3] if front else H[7])
			p.line(e[0] - (vx / sp) * L, e[1] - (vy / sp) * L, e[0], e[1], col)
			if front:
				p.glow(e[0], e[1], 4, c, 0.4 * e[3])
			else:
				p.glow(e[0], e[1], 3, c, 0.15 * e[3])

	var ring := func(front: bool) -> void:
		for i in 12:
			var a: float = (float(i) / 12.0) * M.TAU + (t / D) * M.TAU * 2.0
			var z := M.sin(a)
			if (z >= 0) != front:
				continue
			var n: int = (S * 3 + i) * 19
			var R: float = 12.0 + 2.0 * N.call(2, n)
			var x: float = M.cos(a) * R
			var y: float = z * R * 0.25
			var h: float = (5.0 + 5.0 * (0.5 + 0.5 * N.call(5, n + 1))) * (1.0 if front else 0.8)
			LIB.flame_tongue(p, x, y, h, 1.6, -M.cos(a + PI / 2.0) * 3.0, N, n, H, LIB.LAYERS if front else LIB.BACK_LAYERS)

	var make_smoke := func(r, _j) -> Dictionary:
		var a: float = r.range(0.0, M.TAU)
		var life: float = r.range(1.2, 2.0)
		var s: float = r.range(2.5, 4.0)
		var vy: float = -r.range(12.0, 22.0)
		return { a = a, life = life, s = s, vy = vy }
	var draw_smoke := func(q: Dictionary, age: float, _i) -> void:
		var R: float = rad.call(1.0) * (0.8 + age * 0.5)
		var a: float = q.a + age * 3.0
		var x: float = cx.call(1.0, t - age) + M.cos(a) * R
		var y: float = -HT - 2.0 + q.vy * age + M.sin(a) * R * 0.25
		LIB.smoke_puff(p, x, y, 1.0 - age / q.life, q.s, SMOKE)
	LIB.looped(t, D, 20, S + 300, make_smoke, draw_smoke)

	LIB.floor_light(p, 0, 0.5, 40, 8, GLOW, 0.4)
	embers.call(false)
	ring.call(false)

	var fl: float = 0.85 + 0.15 * N.call(7, S + 1)
	var y := 0
	while y >= -HT * 1.2:
		var v: float = float(-y) / HT
		var vv := minf(1.0, v)
		var c: float = cx.call(vv, t)
		var r: float = rad.call(vv) * (1.0 + 0.08 * N.call(3, S + 2, y * 0.1))
		var sp: float = spin.call(v, t)
		var cut: float = M.clamp((v - 0.72) / 0.42)
		var lickL: float = 0.3 * maxf(0.0, LIB.pnoise(-y * 0.22 + ph * 18.0, 18, S + 3))
		var lickR: float = 0.3 * maxf(0.0, LIB.pnoise(-y * 0.22 + ph * 18.0 + 9.0, 18, S + 4))
		var x := int(floor(c - r * 1.35))
		var x1 := int(ceil(c + r * 1.35))
		while x <= x1:
			var dx: float = (x + 0.5 - c) / r
			var edge: float = 1.0 + (lickL if dx < 0 else lickR)
			if absf(dx) <= edge:
				var th := M.asin(M.clamp(dx, -1.0, 1.0))
				var depth := M.cos(th)
				var tear: float = 0.18 * LIB.pnoise(y * 0.45 + dx * 2.0 - ph * 30.0, 30, S + 6)
				var band: float = 0.5 + 0.5 * M.sin((th + sp + tear) * 3.0)
				var streak: float = band * band * band
				if not (cut > 0 and band < 0.35 + cut * 0.6 + 0.1 * LIB.pnoise(x * 0.7 + ph * 20.0, 20, S + 5)):
					var heat: float = 0.22 + 0.36 * depth + 0.5 * streak - 0.22 * vv + 0.1 * (1.0 - vv) - 0.25 * cut
					if absf(dx) > 1:
						heat = 0.3 - (absf(dx) - 1.0) * 1.5
					heat *= fl
					var col: int
					if heat > 0.95:
						col = H[0]
					elif heat > 0.82:
						col = H[1]
					elif heat > 0.7:
						col = H[2]
					elif heat > 0.58:
						col = H[3]
					elif heat > 0.46:
						col = H[4]
					elif heat > 0.34:
						col = H[5]
					elif heat > 0.2:
						col = H[6]
					else:
						col = H[7]
					p.px(x, y, col)
			x += 1
		if y % 10 == 0 and v <= 1:
			p.glow(c, y, r * 2.0 + 8.0, GLOW, 0.22 * fl)
		y -= 1

	var make_fire := func(r, _j) -> Dictionary:
		var v: float = r.range(0.05, 0.95)
		var side: int = r.sign_r()
		var sp: float = r.range(20.0, 50.0)
		var life: float = r.range(0.25, 0.5)
		var s: float = r.range(1.4, 2.8)
		var f: float = r.next()
		return { v = v, side = side, sp = sp, life = life, s = s, f = f }
	var draw_fire := func(q: Dictionary, age: float, _i) -> void:
		var tb := t - age
		var x0: float = cx.call(q.v, tb) + q.side * rad.call(q.v)
		var y0: float = -q.v * HT
		var xy := LIB.drift(x0, y0, q.side * q.sp, -q.sp * 0.6, age, 0.0, -60.0, 3.0, 3.0)
		LIB.fire_puff(p, xy[0], xy[1], 1.0 - age / q.life, q.s, q.f, H, 0.1, -q.side * 0.6, -0.8)
	LIB.looped(t, D, 70, S + 200, make_fire, draw_fire)

	ring.call(true)
	embers.call(true)
	p.glow(0, -HT * 0.5, 80, GLOW, 0.28 * fl)
	p.glow(0, -6, 18, H[2], 0.3 * fl)
