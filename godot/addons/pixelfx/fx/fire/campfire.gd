const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Campfire",
	desc = "Crossed logs on a bed of coals and a lively fire: tongues that lick and leap, popping sparks, embers drifting up, smoke curling off, a warm pool of light.",
	tags = ["fire", "campfire", "prop", "light", "smoke", "ambient", "loop"],
	size = Vector2i(128, 128),
	origin = Vector2i(64, 112),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		wood = ["#0e080a", "#24130f", "#3b2216", "#5a3520", "#8a5a34", "#b9884f"],
		height = 22,
		seed = 3,
	},
}

const D := 3.0
static var SMOKE1: int = C.hex("#5b5566")
static var ASH: Array = [C.hex("#2a2530"), C.hex("#4a4350"), C.hex("#6b6270")]
const LOGS := [[-19, 2, 15, -12, 3.4], [19, 2, -15, -12, 3.4]]
const CROSS := 0.56
const TONGUES := [
	[-7.5, -7, 0.42, 1.8, 1],
	[7.5, -7, 0.46, 1.8, 1],
	[-3, -9, 0.78, 2.0, 1],
	[3.2, -9, 0.82, 2.0, 1],
	[-12, -3, 0.14, 1.3, 0],
	[12.5, -3, 0.16, 1.3, 0],
	[-9.5, -4.5, 0.3, 1.9, 0],
	[9.5, -4.5, 0.34, 1.9, 0],
	[-5, -6, 0.6, 2.6, 0],
	[5.2, -6, 0.66, 2.6, 0],
	[0, -7, 1, 3.4, 0],
]

static func log_wood(p, L: Array, W: Array, H: Array, u0: float, u1: float, t: float, S) -> void:
	var x0: float = L[0]
	var y0: float = L[1]
	var x1: float = L[2]
	var y1: float = L[3]
	var r: float = L[4]
	var dx := x1 - x0
	var dy := y1 - y0
	var len := sqrt(dx * dx + dy * dy)
	var ax := dx / len
	var ay := dy / len
	var nx := -ay
	var ny := ax
	if ny < 0:
		nx = -nx
		ny = -ny
	var rim := 1.0 - 1.05 / r
	p.shade(minf(x0, x1) - r - 1, minf(y0, y1) - r - 1, maxf(x0, x1) + r + 1, maxf(y0, y1) + r + 1, func(x: float, y: float, o) -> void:
		var along := (x - x0) * ax + (y - y0) * ay
		var u := along / len
		var s := ((x - x0) * nx + (y - y0) * ny) / r
		if u < u0 or u > u1 or absf(s) > 1:
			return
		var burn := M.clamp(1.2 - absf(x) / 8.0)
		var lane := int(M.jround(s * r * 0.85))
		var run := RNG.rand(floorf(along / 3.0), lane, S)
		if absf(s) > rim or along > len - 1:
			o.c = H[7] if (s < 0 and burn > 0.4) else W[0]
			return
		if burn > 0.35 and lane < 2:
			if run < 0.55 and lane > -2:
				var g := 0.5 + 0.5 * M.sin((t / D) * PI * 6.0 + RNG.rand(floorf(along / 2.0), lane, S + 1) * 6.3)
				o.k = 0.3 * burn * g
				o.c = H[3] if g > 0.72 else (H[4] if g > 0.4 else H[5])
				return
			o.c = W[1] if lane < -1 else W[0]
			return
		if lane <= -2:
			o.c = W[2] if run < 0.25 else C.mix(W[3], H[4], 0.45 * burn)
		elif lane == -1:
			o.c = W[1] if run < 0.45 else W[2]
		elif lane == 0:
			o.c = W[1] if run < 0.2 else W[2]
		else:
			o.c = W[0] if run < 0.4 else W[1])
	if u0 <= 0:
		p.ellipse(x0, y0, r * 0.62, r + 0.2, func(d: float, _a: float) -> int:
			if d > 0.78:
				return W[0]
			if d > 0.56:
				return W[5]
			if d > 0.32:
				return W[4]
			return W[3])

static func coals(p, W: Array, H: Array, t: float, S) -> void:
	p.shade(-15, -3, 15, 2, func(x: float, y: float, o) -> int:
		var dx := x / 14.0
		var dy := (y + 0.3) / 2.2
		var d := dx * dx + dy * dy
		if d > 1:
			return 0
		var h := RNG.rand(floorf(x / 2.0), floorf(y), S + 20)
		if d > 0.55 and h < 0.55:
			return ASH[2] if h < 0.15 else (ASH[1] if h < 0.32 else ASH[0])
		if h > 0.5:
			var g := (0.5 + 0.5 * M.sin((t / D) * PI * 4.0 + h * 40.0)) * (1.1 - d)
			o.k = 0.35 * g
			if g > 0.7:
				return H[2]
			if g > 0.5:
				return H[3]
			if g > 0.3:
				return H[4]
			return H[5]
		return W[1] if h > 0.3 else W[0])

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	var H := LIB.hot_first(F)
	var W := C.fit(o.wood, 6)
	var S = o.seed
	var R = RNG.Rng.new(S)
	var HC: float = o.height
	var NL := LIB.noise_for(D)
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate, seed, off)
	var fla := func(tt: float) -> float:
		return 0.74 + 0.16 * NL.call(tt, 7.3, S + 1) + 0.1 * NL.call(tt, 19, S + 2)
	var fl: float = fla.call(t)
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
	var SMOKE := C.mix(SMOKE1, H[6], 0.25)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_campfire_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(H), LIB._pack_i32(W), LIB.SIM.SMOKE_I32, LIB._pack_i32(ASH), PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(GLOW), int(SMOKE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, HC]))
			LIB._merge_ly(p, sp_ly)
			return
	var SPARKS := [H[1], H[2], H[4], H[5]]
	var EMB := [H[1], H[2], H[4], H[6]]

	var T := []
	for i in TONGUES.size():
		var row: Array = TONGUES[i]
		var dx: float = row[0] + R.range(-0.4, 0.4)
		var hh: float = 3.0 + HC * row[2] * R.range(0.92, 1.08)
		var ww: float = row[3] * R.range(0.9, 1.1)
		T.append({ dx = dx, y = row[1], h = hh, w = ww, back = row[4], env = row[2], n = (S * 7 + i) * 13 })

	var lean := func(tt: float) -> float:
		return NL.call(tt, 0.67, S + 90) * 0.12
	var height := func(i: int, tt: float) -> float:
		var h: float = T[i].h
		var n: float = T[i].n
		var leap: float = maxf(0.0, NL.call(tt, 2.6, n + 70) - 0.55) * 1.4
		return (h + 0.25 * h * NL.call(tt, 3.3, n) + h * leap) * (0.9 + 0.1 * fla.call(tt))
	var sweep := func(i: int, tt: float, h: float) -> float:
		return NL.call(tt, 2.2, T[i].n + 40) * (1.0 + h * 0.08) + lean.call(tt) * h * 0.9 - clampf(T[i].dx * 0.3, -2.5, 2.5)
	var tip := func(i: int, tt: float) -> Array:
		var h: float = height.call(i, tt)
		return [T[i].dx + sweep.call(i, tt, h) * 0.85, T[i].y - h * 0.88 + 3.0, h]
	var tongue_at := func(i: int) -> void:
		var tng: Dictionary = T[i]
		var h: float = height.call(i, t)
		var layers = LIB.BACK_LAYERS if tng.back != 0 else (LIB.BIG_LAYERS if tng.w > 2.2 else LIB.LAYERS)
		LIB.flame_tongue(p, tng.dx, tng.y, h, tng.w, sweep.call(i, t, h), N, tng.n, H, layers, 0.5, 1.1 + h * 0.04, t, D)

	var make_smoke := func(r, _j) -> Dictionary:
		var x0: float = r.range(-5.0, 5.0)
		var y0: float = -HC * 0.8 - r.range(0.0, 8.0)
		var vx0: float = r.range(-2.0, 2.0)
		var vy0: float = -r.range(10.0, 17.0)
		var life0: float = r.range(2.0, 2.9)
		var s0: float = r.range(2.4, 3.8)
		return { x = x0, y = y0, vx = vx0, vy = vy0, life = life0, s = s0 }
	var draw_smoke := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(q.x, q.y, q.vx, q.vy, age, 4.0, -20.0, 1.6, 1.0)
		LIB.smoke_puff(p, xy[0] + NL.call(t - age, 0.8, S + 60) * (2.0 + 3.0 * age), xy[1], 1.0 - age / q.life, q.s, SMOKE)
	LIB.looped(t, D, 48, S + 300, make_smoke, draw_smoke)

	var puffs := []
	var make_puff := func(r, j) -> Dictionary:
		var i: int = j % T.size()
		var fire0: float = r.range(0.14, 0.3)
		var smokes: bool = r.chance(0.45)
		var sl0: float = r.range(0.8, 1.4)
		var ox0: float = r.range(-1.0, 1.0)
		var oy0: float = r.range(0.0, 4.0)
		var vx0: float = r.range(-4.0, 4.0)
		var vy0: float = -r.range(15.0, 30.0)
		var s0: float = r.range(0.8, 1.6) * (0.8 + 0.6 * T[i].env)
		var f0: float = r.next()
		return { i = i, fire = fire0, smokes = smokes, sl = sl0, ox = ox0, oy = oy0, vx = vx0, vy = vy0, s = s0, f = f0, life = fire0 + (1.4 if smokes else 0.0) }
	var draw_puff := func(q: Dictionary, age: float, _i) -> void:
		var tp: Array = tip.call(q.i, t - age)
		var xy := LIB.drift(tp[0] + q.ox, tp[1] + q.oy, q.vx, q.vy, minf(age, q.fire), 0.0, -95.0, 5.0, 3.2)
		if age < q.fire:
			puffs.append([xy[0], xy[1], 1.0 - age / q.fire, q.s, q.f])
			return
		if age - q.fire > q.sl:
			return
		var sy := LIB.drift(xy[0], xy[1], xy[2] * 0.6, xy[3] * 0.6 - 6.0, age - q.fire, 2.0, -16.0, 1.6, 1.2)
		LIB.smoke_puff(p, sy[0], sy[1], 1.0 - (age - q.fire) / q.sl, q.s * 0.7, 0)
	LIB.looped(t, D, T.size() * 24, S + 200, make_puff, draw_puff)

	coals(p, W, H, t, S)
	for L in LOGS:
		log_wood(p, L, W, H, CROSS, 1, t, S + 11)
	for i in T.size():
		if T[i].back != 0:
			tongue_at.call(i)

	var make_wood := func(r, _j) -> Dictionary:
		var x0: float = r.range(-10.0, 10.0)
		var y0: float = -r.range(3.0, 8.0)
		var vx0: float = r.range(-5.0, 5.0)
		var vy0: float = -r.range(20.0, 40.0)
		var life0: float = r.range(0.16, 0.3)
		var s0: float = r.range(1.0, 1.8)
		var f0: float = r.next()
		return { x = x0, y = y0, vx = vx0, vy = vy0, life = life0, s = s0, f = f0 }
	var draw_wood := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(q.x, q.y, q.vx, q.vy, age, 0.0, -95.0, 5.0, 3.2)
		LIB.fire_puff(p, xy[0], xy[1], 1.0 - age / q.life, q.s, q.f, H)
	LIB.looped(t, D, 90, S + 210, make_wood, draw_wood)

	for i in T.size():
		if T[i].back == 0:
			tongue_at.call(i)

	var make_lick := func(r, j) -> Dictionary:
		var i: int = j % T.size()
		var vx0: float = r.range(-3.0, 3.0)
		var vy0: float = -r.range(12.0, 22.0)
		var s0: float = r.range(0.9, 1.6) * (0.8 + 0.5 * T[i].env)
		return { i = i, vx = vx0, vy = vy0, s = s0, life = 0.26 }
	var draw_lick := func(q: Dictionary, age: float, _i) -> void:
		var tp: Array = tip.call(q.i, t - age)
		LIB.lick(p, tp[0] + q.vx * age, tp[1] - 2.0 + q.vy * age, 1.0 - age / q.life, q.s, H)
	LIB.looped(t, D, T.size() * 12, S + 220, make_lick, draw_lick)
	for q in puffs:
		LIB.fire_puff(p, q[0], q[1], q[2], q[3], q[4], H)
	for L in LOGS:
		log_wood(p, L, W, H, 0, CROSS, t, S + 11)

	var make_pop := func(r, _j) -> Dictionary:
		var x0: float = r.range(-9.0, 9.0)
		var y0: float = -r.range(4.0, 9.0)
		var n0: int = r.int_r(3.0, 5.0)
		var seed0: int = r.int_r(0.0, 1e6)
		return { x = x0, y = y0, n = n0, seed = seed0, life = 0.7 }
	var draw_pop := func(q: Dictionary, age: float, _i) -> void:
		if age < 0.08:
			p.px(q.x, q.y, C.WHITE)
			p.glow(q.x, q.y, 12, H[1], 0.7 * (1.0 - age / 0.08))
		var r2 = RNG.Rng.new(q.seed)
		for j in int(q.n):
			var a: float = -PI / 2.0 + r2.range(-0.8, 0.8)
			var sp: float = r2.range(110.0, 220.0)
			var life: float = r2.range(0.25, 0.6)
			if age >= life:
				continue
			var xy := LIB.spark_at(q.x, q.y, M.cos(a) * sp, M.sin(a) * sp, age, 0.0)
			LIB.spark(p, xy[0], xy[1], xy[2], xy[3], 1.0 - age / life, SPARKS)
	LIB.looped(t, D, 4, S + 400, make_pop, draw_pop)

	var make_ember := func(r, _j) -> Dictionary:
		var x0: float = r.range(-7.0, 7.0)
		var y0: float = -r.range(8.0, 18.0)
		var vx0: float = r.range(-15.0, 15.0)
		var vy0: float = -r.range(25.0, 60.0)
		var life0: float = r.range(1.1, 2.5)
		var s0: float = 2.0 if r.chance(0.15) else r.range(1.0, 1.6)
		var a0: float = r.range(0.0, 6.3)
		var b0: float = r.range(0.0, 6.3)
		return { x = x0, y = y0, vx = vx0, vy = vy0, life = life0, s = s0, a = a0, b = b0 }
	var draw_ember := func(q: Dictionary, age: float, _i) -> void:
		var xy := LIB.drift(q.x, q.y, q.vx, q.vy, age, 0.0, -30.0, 1.6, 1.6)
		LIB.ember(p, xy[0] + 7.0 * (M.sin(age * 2.3 + q.a) - M.sin(q.a)), xy[1] + 2.0 * (M.sin(age * 3.0 + q.b) - M.sin(q.b)), 1.0 - age / q.life, q.s, EMB, age * 40.0 + q.a)
	LIB.looped(t, D, 36, S + 500, make_ember, draw_ember)

	var br: float = 0.92 + 0.08 * N.call(0.67, S + 3)
	var lx: float = lean.call(t) * 12.0
	p.glow(lx, -8, 74 * br * (0.9 + 0.1 * fl), GLOW, 0.3 * fl)
	for e in [[-6, -17, 0.85], [0, -21, 1], [6, -17, 0.85]]:
		p.glow(e[0] + lx, e[1], 46 * br, GLOW, 0.3 * e[2] * fl)
		p.glow(e[0] * 0.6, e[1] + 13, 15, H[2], 0.16 * e[2] * fl)
	p.glow(0, -3, 9, H[0], 0.16 * fl)
	LIB.floor_light(p, 0, 0.5, 48, 8, GLOW, 0.3 * fl)
