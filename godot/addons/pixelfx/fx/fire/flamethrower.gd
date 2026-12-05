const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Flamethrower",
	desc = "A pressurised jet shooting right: a blue pilot at the nozzle, a tight stream with surges racing down it, a sputter, burning drops falling off, a tip that curls up into smoke.",
	tags = ["fire", "flamethrower", "stream", "weapon", "directional", "loop"],
	size = Vector2i(184, 104),
	origin = Vector2i(30, 60),
	duration = 1.6,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		pilot = ["#1b2a8a", "#3a62e0", "#a8d4ff"],
		reach = 112,
		speed = 280,
		seed = 3,
	},
}

const D := 1.6
static var SOOT: int = C.hex("#2a2430")
const COUGH := 0.55

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var PL := C.fit(o.pilot, 3)
	var S = o.seed
	var L: float = o.reach
	var V: float = o.speed
	var NL := LIB.noise_for(D)
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate, seed, off)
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
	var SPARKS := [H[1], H[2], H[4], H[5]]
	var SMOKE := C.mix(SOOT, H[7], 0.3)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_flamethrower_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(H), LIB._pack_i32(PL), LIB.SIM.SMOKE_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(GLOW), int(SMOKE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, L, V]))
			LIB._merge_ly(p, sp_ly)
			return
	var flow := func(te: float) -> float:
		var u: float = fposmod(te, D)
		var g: float = 1.0 - M.smooth(COUGH, COUGH + 0.04, u) * (1.0 - M.smooth(COUGH + 0.1, COUGH + 0.16, u))
		var z: float = (u - COUGH - 0.2) / 0.05
		return g + 0.25 * M.exp(-(z * z))
	var cy := func(x: float) -> float:
		var q: float = x / L
		return 5.0 * q * q + N.call(1.2, S + 9, x * 0.02) * 2.2 * M.pow(q, 1.5)
	var width := func(x: float) -> float:
		return (2.1 + 5.0 * M.pow(x / L, 0.7)) * flow.call(t - x / V)

	var fire := []
	var smoke := []
	var make := func(r, _j) -> Dictionary:
		var a0: float = r.range(-0.3, 0.5)
		var R: float = r.range(9.0, 15.0)
		var w: float = r.range(5.0, 7.5)
		var up: float = r.range(4.0, 12.0)
		var dx: float = r.range(-6.0, 2.0)
		var fl: float = r.range(0.38, 0.62)
		var sl: float = r.range(0.6, 1.0)
		var s: float = r.range(2.4, 4.4)
		var f: float = r.next()
		return { a0 = a0, R = R, w = w, up = up, dx = dx, fl = fl, sl = sl, s = s, f = f, life = 1.6 }
	var draw_one := func(q: Dictionary, age: float, _i) -> void:
		var tb := t - age
		var k: float = flow.call(tb - L / V)
		if k < 0.4:
			return
		var x0: float = L + q.dx
		var y0: float = cy.call(L)
		var a: float = minf(age, q.fl) * q.w + q.a0
		var x: float = x0 + q.R * M.sin(a)
		var y: float = y0 - q.R * (1.0 - M.cos(a)) - q.up * age
		if age < q.fl:
			fire.append([age / q.fl, x, y, q, k])
			return
		if age - q.fl < q.sl:
			smoke.append([(age - q.fl) / q.sl, x - (age - q.fl) * 6.0, y - (age - q.fl) * 16.0, q])
	LIB.looped(t, D, 80, S + 100, make, draw_one)

	for e in smoke:
		var q: Dictionary = e[3]
		LIB.smoke_puff(p, e[1], e[2], 1.0 - e[0], q.s * 1.2, SMOKE, true, 0.85)
	fire.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e in fire:
		var q: Dictionary = e[3]
		LIB.fire_puff(p, e[1], e[2], 1.0 - e[0], q.s * (0.8 + 1.1 * e[0]) * e[4], q.f, H, 0.1)

	for i in 13:
		var n: int = (S * 3 + i) * 19
		var ph := fmod(i * 0.618 + t / D, 1.0)
		var x: float = 10.0 + ph * (L - 14.0)
		var k: float = flow.call(t - x / V)
		if k < 0.35:
			continue
		var h: float = (2.0 + 11.0 * (x / L)) * (0.55 + 0.6 * (0.5 + 0.5 * N.call(5, n + 1))) * k * minf(1.0, (1.0 - ph) * 6.0)
		LIB.flame_tongue(p, x, cy.call(x) - width.call(x) * 0.6, h, 1.1 + 1.6 * (x / L), -h * 0.55, N, n, H, LIB.LAYERS)

	var P := int(M.jround(D * 3.0))
	var x := 0
	while x <= int(L):
		var c: float = cy.call(x)
		var w: float = width.call(x) * (1.0 + 0.15 * LIB.pnoise(x * 0.4 - (t / D) * 24.0, 24, S + 4))
		if w >= 0.4:
			var surge := 1 if fposmod(x * 0.035 - (t / D) * P, 1.0) < 0.12 else 0
			var y := int(floor(c - w - 1.0))
			var y1 := int(ceil(c + w + 1.0))
			while y <= y1:
				var q: float = absf(y + 0.5 - c) / w
				if q <= 1.15:
					var lvl := 0 if q < 0.3 else (1 if q < 0.55 else (2 if q < 0.78 else (3 if q < 1 else 4)))
					if x > L * 0.45 and q < 0.55:
						lvl += 1
					lvl = maxi(0, mini(4, lvl - surge))
					if not (lvl == 4 and LIB.pnoise(x * 0.5 + y * 7.3 - (t / D) * 40.0, 40, S + 6) < 0):
						p.px(x, y, [H[0], H[2], H[4], H[6], H[7]][lvl])
				y += 1
			for ph in [0.0, PI]:
				var a: float = x * 0.22 - (t / D) * PI * 2.0 * 9.0 + ph
				var sy: float = c + M.sin(a) * w * 0.55
				if M.cos(a) > -0.1 and w > 1.2:
					p.px(x, sy, H[0] if M.cos(a) > 0.55 else H[1])
		x += 1

	var pk: float = flow.call(t)
	for px0 in 6:
		for y in range(-2, 3):
			if absf(y) <= 2.0 - px0 * 0.3:
				p.px(px0, y, (PL[2] if px0 < 2 else PL[1]) if absf(y) < 1 else PL[0])
	LIB.solid(p, 1, 0, 1.6 * pk, C.WHITE)

	var make_drop := func(r, _j) -> Dictionary:
		var d: float = r.range(20.0, 95.0)
		var vx: float = r.range(0.3, 0.6)
		var vy: float = r.range(-25.0, 15.0)
		var life: float = r.range(0.35, 0.6)
		return { d = d, vx = vx, vy = vy, life = life }
	var draw_drop := func(q: Dictionary, age: float, _i) -> void:
		var tb := t - age
		if flow.call(tb - q.d / V) < 0.5:
			return
		var at := func(a: float) -> Array:
			return LIB.drift(q.d, cy.call(q.d), V * q.vx, q.vy, a, 0.0, 260.0, 1.2, 0.5)
		for j in range(4, 0, -1):
			var a: float = age - j * 0.035
			if a < 0:
				continue
			var xy: Array = at.call(a)
			LIB.fire_puff(p, xy[0], xy[1], 1.0 - minf(0.99, j * 0.18 + age / q.life * 0.4), 1.8 - j * 0.25, 0.3, H, 0.06)
		var xy2: Array = at.call(age)
		var k: float = 1.0 - age / q.life
		p.px(xy2[0], xy2[1], H[0] if k > 0.5 else H[2])
		p.px(xy2[0] + 1, xy2[1], H[3])
		p.glow(xy2[0], xy2[1], 6, H[3], 0.45 * k)
	LIB.looped(t, D, 10, S + 200, make_drop, draw_drop)

	var make_spark := func(r, _j) -> Dictionary:
		var born: float = COUGH + r.range(0.0, 0.08)
		var a: float = r.range(-0.8, 0.8)
		var v: float = r.range(120.0, 240.0)
		var life: float = r.range(0.2, 0.45)
		return { born = born, a = a, v = v, life = life }
	var draw_spark := func(q: Dictionary, age: float, _i) -> void:
		var u: float = fposmod(t - age, D)
		if absf(u - q.born) > 0.06:
			return
		var xy := LIB.drift(4.0, 0.0, M.cos(q.a) * q.v, M.sin(q.a) * q.v, age, 0.0, 300.0, 2.5, 2.5)
		LIB.spark(p, xy[0], xy[1], xy[2], xy[3], 1.0 - age / q.life, SPARKS)
	LIB.looped(t, D, 12, S + 300, make_spark, draw_spark)

	var make_blob := func(r, _j) -> Dictionary:
		var born: float = COUGH + r.range(0.01, 0.1)
		var v: float = r.range(90.0, 170.0)
		var vy: float = r.range(-30.0, 10.0)
		var life: float = r.range(0.25, 0.4)
		var s: float = r.range(1.6, 2.6)
		return { born = born, v = v, vy = vy, life = life, s = s }
	var draw_blob := func(q: Dictionary, age: float, _i) -> void:
		var u: float = fposmod(t - age, D)
		if absf(u - q.born) > 0.05:
			return
		var xy := LIB.drift(4.0, 0.0, q.v, q.vy, age, 0.0, 200.0, 2.0, 1.0)
		LIB.fire_puff(p, xy[0], xy[1], 1.0 - age / q.life, q.s, 0.2, H, 0.1, -0.86, -0.5)
	LIB.looped(t, D, 5, S + 350, make_blob, draw_blob)

	var u2: float = fposmod(t, D)
	var aa: float = u2 - COUGH
	if aa > 0 and aa < 0.7:
		LIB.smoke_puff(p, 8.0 + aa * 20.0, -aa * 18.0, 1.0 - aa / 0.7, 3.0, SMOKE, false, 0.8)

	p.glow(2, 0, 34 * pk, GLOW, 0.8 * pk)
	p.glow(2, 0, 9, PL[2], 0.45 * pk)
	var dd := 8.0
	while dd <= L:
		p.glow(dd, cy.call(dd), 12 + dd * 0.16, GLOW, 0.3 * flow.call(t - dd / V))
		dd += 8.0
	p.glow(L, cy.call(L) - 10, 52, GLOW, 0.34 * flow.call(t - L / V))
