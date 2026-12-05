const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Fireball",
	desc = "A fireball flying right: a churning white-hot head with a corona of flame, a long torn tail of flame puffs cooling into smoke, embers shed behind.",
	tags = ["fire", "fireball", "projectile", "magic", "directional", "loop"],
	size = Vector2i(136, 56),
	origin = Vector2i(112, 28),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		radius = 5,
		speed = 120,
		seed = 5,
	},
}

const D := 1.2
static var SMOKE1: int = C.hex("#5b5566")
const BODY := [[30, 4.2, 0], [23, 4.4, -1.6], [22, 4.4, 1.6], [15, 4.6, 0]]
const CORONA := [[-1.3, 6, 1.1], [-1.8, 8, 1.2], [-2.3, 7, 1.1], [1.3, 6, 1.1], [1.8, 8, 1.2], [2.3, 7, 1.1]]

static func head(p, H: Array, t: float, R0: float, S, hx: float, hy: float) -> void:
	var ph := t / D
	p.shade(hx - R0 * 2.4, hy - R0 * 1.7, hx + R0 * 1.5, hy + R0 * 1.7, func(x: float, y: float, o) -> void:
		x -= hx
		y -= hy
		var d := sqrt(x * x + y * y)
		var th := M.atan2(y, x)
		var back := maxf(0.0, -M.cos(th))
		var a := th / M.TAU
		var bump := 0.55 * LIB.pnoise(a * 9.0 + ph * 9.0, 9, S) + 0.35 * LIB.pnoise(a * 5.0 - ph * 10.0, 5, S + 1)
		var rim := R0 * (1.0 + 0.55 * back * back) + bump
		if d > rim:
			return
		var swirl := LIB.pnoise(a * 5.0 - ph * 10.0 + d * 0.45, 5, S + 2)
		var h := 1.0 - d / rim + 0.26 * swirl + 0.1 * (1.0 - back)
		if rim - d < 1 and back < 0.3:
			o.c = H[3] if h > 0.3 else H[5]
			return
		if h > 0.74:
			o.c = H[0]
		elif h > 0.58:
			o.c = H[1]
		elif h > 0.42:
			o.c = H[2]
		elif h > 0.27:
			o.c = H[4]
		elif h > 0.13:
			o.c = H[5]
		else:
			o.c = H[6])

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var S = o.seed
	var R0: float = o.radius
	var V: float = o.speed
	var NL := LIB.noise_for(D)
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate, seed, off)
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
	var SMOKE := C.mix(SMOKE1, H[6], 0.3)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_fireball_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(H), LIB.SIM.SMOKE_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(GLOW), int(SMOKE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, R0, V]))
			LIB._merge_ly(p, sp_ly)
			return
	var SPARKS := [H[1], H[2], H[4], H[5]]
	var EMB := [H[1], H[2], H[4], H[6]]
	var hx: float = N.call(3, S + 50) * 0.5
	var hy: float = N.call(2.5, S + 51) * 0.7

	var fire := []
	var smoke := []
	var make := func(r, _j) -> Dictionary:
		var fl: float = r.range(0.22, 0.55)
		var sm: bool = r.chance(0.55)
		var x: float = -r.range(2.0, 24.0)
		var y: float = r.range(-1.0, 1.0) * (R0 - 0.1 * -x)
		var v: float = V * r.range(0.3, 0.6)
		var vy: float = r.range(-16.0, 16.0)
		var sl: float = r.range(0.25, 0.45)
		var s: float = r.range(1.3, 2.9)
		var f: float = r.next() * 0.5 + 0.5 * (-x / 24.0)
		return { x = x, y = y, v = v, vy = vy, fl = fl, sm = sm, sl = sl, s = s, f = f, life = fl + (0.45 if sm else 0.0) }
	var draw_one := func(q: Dictionary, age: float, _i) -> void:
		var ta: float = minf(age, q.fl)
		var xy := LIB.drift(0.0, q.y, q.v, q.vy, ta, 0.0, -70.0, 4.5, 3.0)
		var x: float = q.x + xy[0] - V * ta
		if age < q.fl:
			fire.append([age, x, xy[1], q])
			return
		if not q.sm or age - q.fl > q.sl:
			return
		var sa: float = age - q.fl
		var sd := LIB.drift(x, xy[1], xy[2] - V, xy[3] * 0.6 - 6.0, sa, V * 2.0, -30.0, 2.0, 1.2)
		smoke.append([sa, sd[0], sd[1], q])
	LIB.looped(t, D, 130, S + 100, make, draw_one)

	for e in smoke:
		var sq: Dictionary = e[3]
		LIB.smoke_puff(p, e[1], e[2], 1.0 - e[0] / sq.sl, sq.s * 0.9, SMOKE)
	fire.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for e in fire:
		var q: Dictionary = e[3]
		var u: float = e[0] / q.fl
		LIB.fire_puff(p, e[1], e[2], 1.0 - u, q.s * (1.0 + 1.3 * u), q.f, H, 0.07, -0.86, -0.5)

	for i in BODY.size():
		var row: Array = BODY[i]
		var n: int = (S * 5 + i) * 17
		var L: float = row[0] * (0.82 + 0.25 * N.call(4, n)) * (1.0 + 0.3 * maxf(0.0, N.call(2.4, n + 3)))
		LIB.flame_blade(p, hx + 1, hy + row[2] * 0.5, -1.0, row[2] * 0.02, L, row[1] * R0 / 5.0, N.call(3, n + 5) * 3.0 + row[2], N, n, H, LIB.LAYERS, 0.5, 1.1 + L * 0.05)

	for i in CORONA.size():
		var row: Array = CORONA[i]
		var n: int = (S * 5 + i + 20) * 17
		var L: float = row[1] * (0.7 + 0.4 * (0.5 + 0.5 * N.call(6, n)))
		var ox: float = M.cos(row[0]) * R0 * 0.85
		var oy: float = M.sin(row[0]) * R0 * 0.85
		var dx: float = M.cos(row[0]) * 0.55 - 1.0
		var dy: float = M.sin(row[0]) * 0.55
		var l := sqrt(dx * dx + dy * dy)
		LIB.flame_blade(p, hx + ox, hy + oy, dx / l, dy / l, L, row[2], -sign(row[0]) * 1.5, N, n, H, LIB.LAYERS)

	head(p, H, t, R0, S, hx, hy)

	var make_mote := func(r, _j) -> Dictionary:
		var a: float = r.range(-2.4, 2.4)
		var v: float = r.range(30.0, 70.0)
		var life: float = r.range(0.08, 0.18)
		return { a = a, v = v, life = life }
	var draw_mote := func(q: Dictionary, age: float, _i) -> void:
		var ca := M.cos(q.a)
		var sa := M.sin(q.a)
		var d: float = R0 * 0.9 + q.v * age
		var x: float = hx + ca * d - V * 0.4 * age
		var y: float = hy + sa * d
		var k: float = 1.0 - age / q.life
		var L: float = 1.0 + 2.0 * k
		var col := func(_u: float, _v: float) -> int:
			return H[1] if k > 0.5 else H[3]
		p.line(x - ca * L + V * 0.02, y - sa * L, x, y, col)
		p.glow(x, y, 3, H[2], 0.4 * k)
	LIB.looped(t, D, 26, S + 200, make_mote, draw_mote)

	var make_ember := func(r, _j) -> Dictionary:
		var x: float = -r.range(2.0, 16.0)
		var y: float = r.range(-3.0, 3.0)
		var v: float = V * r.range(0.3, 0.8)
		var vy: float = r.range(-20.0, 20.0)
		var life: float = r.range(0.25, 0.55)
		var big: bool = r.chance(0.25)
		var ph: float = r.range(0.0, 6.3)
		return { x = x, y = y, v = v, vy = vy, life = life, big = big, ph = ph }
	var draw_ember := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(0.0, q.y, q.v, q.vy, age, 0.0, 50.0, 3.0, 2.0)
		var x: float = q.x + xy[0] - V * age
		var k: float = 1.0 - age / q.life
		if q.big:
			LIB.ember(p, x, xy[1], k, 2.0, EMB, age * 40.0 + q.ph)
		else:
			LIB.spark(p, x, xy[1], xy[2] - V, xy[3], k, SPARKS)
	LIB.looped(t, D, 30, S + 300, make_ember, draw_ember)

	var fl: float = 0.85 + 0.15 * N.call(9, S + 7)
	p.glow_line(hx - 6, hy, -50, -2, 12, GLOW, 0.2 * fl)
	p.glow(hx - 2, hy, 42, GLOW, 0.42 * fl)
	p.glow(hx, hy, 13, H[1], 0.3 * fl)
