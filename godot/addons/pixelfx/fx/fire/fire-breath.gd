const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Fire breath",
	desc = "A roaring cone of fire streaming right from the mouth: white-hot at the lips, billowing out and cooling to red and smoke at its edges, sparks thrown out ahead.",
	tags = ["fire", "breath", "dragon", "stream", "cone", "directional", "loop"],
	size = Vector2i(160, 116),
	origin = Vector2i(12, 72),
	duration = 1.5,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		spread = 0.24,
		speed = 320,
		seed = 6,
	},
}

const D := 1.5
static var SMOKE1: int = C.hex("#5b5566")
const COOL_LAYERS := [[1, 1, 7], [0.72, 0.82, 6], [0.44, 0.58, 5]]
const JET := [[42, 4.2, 0], [32, 3.8, -0.08], [30, 3.8, 0.08], [20, 4.6, 0]]

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var S = o.seed
	var A: float = o.spread
	var V: float = o.speed
	var NL := LIB.noise_for(D)
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate, seed, off)
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
	var SMOKE := C.mix(SMOKE1, H[6], 0.3)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_fire_breath_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(H), LIB.SIM.SMOKE_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(GLOW), int(SMOKE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, A, V]))
			LIB._merge_ly(p, sp_ly)
			return
	var SPARKS := [H[1], H[2], H[4], H[5]]
	var EMB := [H[1], H[2], H[4], H[6]]
	var roar := func(tt: float) -> float:
		return 0.85 + 0.15 * NL.call(tt, 3, S + 1)
	var sway := func(tt: float) -> float:
		return NL.call(tt, 1.3, S + 2) * 0.05

	var fire := []
	var smoke := []
	var make := func(r, _j) -> Dictionary:
		var e: float = r.range(-1.0, 1.0)
		var fl: float = r.range(0.42, 0.8) * (1.0 - 0.3 * absf(e))
		var sm: bool = r.chance(0.2 + 0.4 * absf(e))
		var sp: float = r.range(0.75, 1.1)
		var sl: float = r.range(0.5, 0.85)
		var s: float = r.range(3.0, 5.2)
		var f: float = r.next()
		var ox: float = r.range(4.0, 10.0)
		return { e = e, sp = sp, fl = fl, sm = sm, sl = sl, s = s, f = f, ox = ox, life = fl + (0.85 if sm else 0.0) }
	var draw_one := func(q: Dictionary, age: float, _i) -> void:
		var tb := t - age
		var a: float = q.e * A + sway.call(tb) - 0.04
		var v: float = V * q.sp * roar.call(tb)
		var ta: float = minf(age, q.fl)
		var xy := LIB.drift(q.ox, q.e * 1.5, M.cos(a) * v, M.sin(a) * v, ta, 0.0, -100.0, 2.0, 2.4)
		if age < q.fl:
			fire.append([age, xy[0], xy[1], q])
			return
		if not q.sm or age - q.fl > q.sl:
			return
		var sa: float = age - q.fl
		var sd := LIB.drift(xy[0], xy[1], xy[2] * 0.5, xy[3] * 0.6 - 8.0, sa, 0.0, -26.0, 1.8, 1.2)
		smoke.append([sa, sd[0], sd[1], q])
	LIB.looped(t, D, 260, S + 100, make, draw_one)

	for e in smoke:
		var q: Dictionary = e[3]
		LIB.smoke_puff(p, e[1], e[2], 1.0 - e[0] / q.sl, q.s * 1.1, SMOKE, true, 0.7)
	fire.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e in fire:
		var q: Dictionary = e[3]
		var age: float = e[0]
		var u: float = age / q.fl
		var edge: float = absf(q.e)
		var size: float = q.s * (0.75 + 1.6 * u)
		var heat: float = minf(0.999, M.pow(u, 1.5) * (0.85 + 0.2 * edge) + 0.3 * edge * edge)
		var tear: float = M.clamp((u - 0.32) / 0.2)
		LIB.fire_puff(p, e[1], e[2], 1.0 - heat, size * (1.0 - 0.55 * tear), q.f, H, 0.1, -0.5, -0.86)
		if tear > 0:
			var n: float = floorf(float(q.f) * 1e5)
			var h: float = size * (1.5 + 0.5 * N.call(4, n)) * (1.2 - heat * 0.6) * tear
			var layers = LIB.LAYERS if heat < 0.45 else (LIB.BACK_LAYERS if heat < 0.72 else COOL_LAYERS)
			LIB.flame_tongue(p, e[1], e[2] + size * 0.3, h, size * 0.5 * (1.1 - heat * 0.5), -h * 0.4 + N.call(2.5, n + 1) * 2.0, N, n, H, layers, 0.5, 1.1, t, D)

	for i in 6:
		var n: int = (S * 3 + i) * 19
		var side := 1 if i % 2 != 0 else -1
		var d: float = 18.0 + (i >> 1) * 16.0 + N.call(2, n) * 4.0
		var L: float = (9.0 + 5.0 * (0.5 + 0.5 * N.call(5, n + 1))) * (1.0 - d / 120.0)
		var ex := d
		var ey: float = side * d * A * 0.85 - d * 0.06
		LIB.flame_blade(p, ex, ey, 0.75, side * 0.45 - 0.48, L, 1.6 + L * 0.08, -side * 3.0, N, n, H, LIB.LAYERS)

	var make_roar := func(r, _j) -> Dictionary:
		var e: float = r.range(-0.6, 0.6)
		var v: float = r.range(330.0, 470.0)
		var life: float = r.range(0.12, 0.26)
		var l: float = r.range(4.0, 9.0)
		return { e = e, v = v, life = life, l = l }
	var draw_roar := func(q: Dictionary, age: float, _i) -> void:
		var a: float = q.e * A - 0.03
		var xy := LIB.drift(6.0, q.e * 2.0, M.cos(a) * q.v, M.sin(a) * q.v, age, 0.0, -60.0, 2.0, 2.0)
		var sp: float = sqrt(xy[2] * xy[2] + xy[3] * xy[3])
		var k: float = 1.0 - age / q.life
		var L: float = q.l * (sp / 400.0)
		var col := func(u: float, _v: float) -> int:
			if u > 0.6:
				return H[0] if k > 0.5 else H[1]
			return H[2] if k > 0.5 else H[3]
		p.line(xy[0] - (xy[2] / sp) * L, xy[1] - (xy[3] / sp) * L, xy[0], xy[1], col)
	LIB.looped(t, D, 70, S + 250, make_roar, draw_roar)

	for i in JET.size():
		var jrow: Array = JET[i]
		var n: int = (S * 5 + i) * 17
		var L: float = jrow[0] * roar.call(t) * (0.85 + 0.2 * N.call(5, n))
		var aa: float = jrow[2] + sway.call(t)
		LIB.flame_blade(p, 0, 0, M.cos(aa), M.sin(aa), L, jrow[1], N.call(3, n + 3) * 3.0, N, n, H, LIB.LAYERS, 0.5, 1.5)

	var make_spark := func(r, _j) -> Dictionary:
		var d: float = r.range(4.0, 60.0)
		var e: float = r.range(-1.0, 1.0)
		var v: float = r.range(140.0, 280.0)
		var life: float = r.range(0.25, 0.55)
		return { d = d, e = e, v = v, life = life }
	var draw_spark := func(q: Dictionary, age: float, _i) -> void:
		var a: float = q.e * A * 1.8 - 0.12
		var xy := LIB.drift(q.d, q.e * q.d * A, M.cos(a) * q.v, M.sin(a) * q.v - 30.0, age, 0.0, 190.0, 2.0, 2.0)
		LIB.spark(p, xy[0], xy[1], xy[2], xy[3], 1.0 - age / q.life, SPARKS)
	LIB.looped(t, D, 40, S + 300, make_spark, draw_spark)

	var make_ember := func(r, _j) -> Dictionary:
		var x: float = r.range(50.0, 100.0)
		var y: float = r.range(-14.0, 6.0)
		var vx: float = r.range(10.0, 40.0)
		var vy: float = -r.range(20.0, 50.0)
		var life: float = r.range(0.8, 1.4)
		var s: float = 2.0 if r.chance(0.2) else 1.0
		var ph: float = r.range(0.0, 6.3)
		return { x = x, y = y, vx = vx, vy = vy, life = life, s = s, ph = ph }
	var draw_ember := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(q.x, q.y, q.vx, q.vy, age, 0.0, -30.0, 1.6, 1.6)
		LIB.ember(p, xy[0] + 5.0 * (M.sin(age * 2.3 + q.ph) - M.sin(q.ph)), xy[1], 1.0 - age / q.life, q.s, EMB, age * 40.0 + q.ph)
	LIB.looped(t, D, 18, S + 400, make_ember, draw_ember)

	var kk: float = roar.call(t)
	p.glow(3, 0, 34 * kk, GLOW, 0.75 * kk)
	p.glow(3, 0, 10, H[0], 0.55)
	var d := 10.0
	while d < 126.0:
		p.glow(d, -d * 0.1, 10 + d * 0.2, GLOW, 0.32 * kk * (1.0 - d / 150.0))
		d += 8.0
	p.glow(64, -12, 96, GLOW, 0.16 * kk)
