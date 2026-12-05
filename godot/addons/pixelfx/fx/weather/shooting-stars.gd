extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Shooting stars",
	desc = "Meteors burn across a starry sky, white heads trailing gold and rose; the big ones flare and break up, and each leaves a glowing train that twists and fades.",
	tags = ["weather", "meteor", "shooting star", "night", "sky", "stars", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 180),
	duration = 10.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#3a1e5a", "#7a3a8a", "#e0607a", "#ffa86a", "#ffe6a8", "#ffffff"],
		sky = ["#141428", "#2a2a4a", "#4c4c7c", "#8e8ec4", "#dcdcff"],
		seed = 4,
	},
}

const D := 10.0
const TRAIN := 1.6

const METEORS := [
	{ t0 = 0.5, x = 60.0, y = -170.0, a = 2.45, v = 260.0, life = 0.55, s = 0.6 },
	{ t0 = 1.9, x = -40.0, y = -176.0, a = 2.2, v = 220.0, life = 0.7, s = 0.8 },
	{ t0 = 3.4, x = 150.0, y = -150.0, a = 2.62, v = 300.0, life = 0.45, s = 0.5 },
	{ t0 = 4.6, x = 130.0, y = -178.0, a = 2.35, v = 240.0, life = 1.05, s = 1.4, flare = true },
	{ t0 = 6.7, x = -90.0, y = -168.0, a = 2.05, v = 200.0, life = 0.6, s = 0.7 },
	{ t0 = 7.9, x = 20.0, y = -160.0, a = 2.5, v = 280.0, life = 0.5, s = 0.6 },
	{ t0 = 9.2, x = -10.0, y = -176.0, a = 2.28, v = 230.0, life = 0.8, s = 1.0, flare = true },
]

static var STARS := {}

static func _stars(S) -> PackedFloat64Array:
	var key := str(S)
	var tb: PackedFloat64Array = STARS.get(key, PackedFloat64Array())
	if tb.is_empty():
		tb.resize(320 * 180)
		var nat = L.native()
		if nat != null:
			nat.weather_shooting_stars_table(tb, int(S))
		else:
			var n := 0
			for yi in range(-180, 0):
				for i in 320:
					tb[n] = RNG.rand(i, yi, S, 5)
					n += 1
		STARS[key] = tb
	return tb

static func draw(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 6)
	var K := C.fit(o.sky, 5)
	sky(p, q, t, S, K)
	for i in METEORS.size():
		meteor(q, M.wrap(t - METEORS[i].t0, D), METEORS[i], i, S, Cc)

static func sky(p, q, t: float, S, K: Array) -> void:
	var st := _stars(S)
	var used_nat := false
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = q._get_nat()
		if nat != null:
			var sp: int = nat.weather_shooting_stars_sky(q.C, q.L, q._lx0, q._lx1, st, q.w, q.h, q.ox, q.oy, q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, int(K[2]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			used_nat = true
	if not used_nat:
		L.row_pass(p, META, -180.0, -1.0, func(y: float, R) -> void:
			var yi := int(floor(y))
			for i in 320:
				var x: float = i - 160 + 0.5
				var d: float = absf((y + 110.0) - (x * -0.32)) / 36.0
				if d >= 1.0:
					continue
				var k: float = (1.0 - d) * (1.0 - d)
				R.l[i] = K[2]
				R.k[i] = 0.1 * k
				if st[(yi + 180) * 320 + i] < 0.05 * k:
					R.c[i] = K[2]
					R.a[i] = 0.7)
	for i in 130:
		var x: float = -160.0 + RNG.rand(S, i, 1) * 320.0
		var y: float = -180.0 + RNG.rand(S, i, 2) * 178.0
		var r := RNG.rand(S, i, 3)
		var cc := 1 + int(floor(RNG.rand(S, i, 4) * 4.0))
		var tw: float = 0.5 + 0.5 * M.sin((M.TAU * cc * t) / D + RNG.rand(S, i, 5) * M.TAU)
		if r < 0.6:
			q.dot(x, y, K[3], 0.35 + 0.5 * tw)
		elif r < 0.94:
			q.px(x, y, K[4] if r < 0.8 else C.WHITE)
			q.glow(x + 0.5, y + 0.5, 3.0, K[3], 0.22 * tw)
		else:
			SIM.sparkle(q, x, y, 1.0 + M.jround(tw * 2.0), K[4], K[3], 0.3 * tw)

static func _rev_at(Cc: Array, t: float) -> int:
	var n := Cc.size() - 1
	var idx := clampi(int(floor(t * n)), 0, n - 1)
	return Cc[n - idx]

static func meteor(q, age: float, m: Dictionary, i: int, S, Cc: Array) -> void:
	var ca: float = M.cos(m.a)
	var sa: float = M.sin(m.a)
	var fl: float = 0.5 if m.get("flare", false) else 0.0
	var end: float = m.life + fl + TRAIN
	if age > end:
		return
	var burn: float = minf(age, m.life)
	var hx: float = m.x + ca * m.v * burn
	var hy: float = m.y + sa * m.v * burn
	var train_k: float = 1.0 if age < m.life else 1.0 - (age - m.life) / (TRAIN + fl)
	if train_k > 0.0:
		var ln: float = m.v * burn
		var nx := -sa
		var ny := ca
		var d := 0
		while d < ln:
			var passed: float = age - d / m.v
			if passed >= 0.08:
				var g: float = train_k * minf(1.0, (passed - 0.08) * 4.0) * (0.35 + 0.65 * M.sin((PI * d) / ln)) * m.s
				var tw: float = M.sin(d * 0.09 + passed * 1.7) * minf(4.0, passed * 3.0)
				var x: float = m.x + ca * d + nx * tw + passed * 4.0
				var y: float = m.y + sa * d + ny * tw
				q.dot(x, y, Cc[2] if passed < 0.6 else Cc[1], g * 0.75)
				if d % 6 == 0:
					q.glow(x, y, 6.0 + passed * 4.0, Cc[1], 0.12 * g)
			d += 1
	if age > m.life + fl:
		return
	var u: float = age / m.life
	var k: float = minf(1.0, u * 6.0) * ((1.0 - (u - 0.75) / 0.25) if u > 0.75 else 1.0) if age < m.life else 0.0
	if k > 0.0:
		var Ln: float = (24.0 + 40.0 * m.s) * minf(1.0, u * 3.0)
		var d2 := 0.0
		while d2 <= Ln:
			var v := d2 / Ln
			var x2: float = hx - ca * d2
			var y2: float = hy - sa * d2
			q.dot(x2, y2, C.WHITE if v < 0.08 else _rev_at(Cc, v * 0.95), k * (1.0 if v < 0.6 else (1.0 - v) / 0.4))
			if m.s > 0.9 and v < 0.4:
				q.dot(x2 - sa * 0.9, y2 + ca * 0.9, Cc[4] if v < 0.15 else Cc[3], k * (1.0 - v / 0.4))
			d2 += 0.5
		q.px(hx, hy, C.WHITE)
		if m.s > 0.9:
			q.px(hx + 1.0, hy, C.WHITE)
			q.px(hx, hy + 1.0, Cc[4])
		q.glow(hx, hy, 8.0 + 10.0 * m.s, Cc[4], 0.45 * k)
		q.glow(hx - ca * Ln * 0.3, hy - sa * Ln * 0.3, 10.0 + 8.0 * m.s, Cc[3], 0.2 * k)
	if not m.get("flare", false) or age < m.life * 0.82:
		return
	var f: float = (age - m.life * 0.82) / (m.life * 0.18 + 0.5)
	var fx: float = m.x + ca * m.v * (m.life * 0.86)
	var fy: float = m.y + sa * m.v * (m.life * 0.86)
	if f < 0.35:
		SIM.sparkle(q, fx, fy, 9.0 * M.sin((PI * f) / 0.35) + 2.0, Cc[4], Cc[3], 0.6)
		q.glow(fx, fy, 40.0, Cc[3], 0.5 * (1.0 - f / 0.35))
	for j in 7:
		var ang: float = RNG.rand(S, i, j, 5) * M.TAU
		var r: float = 5.0 + RNG.rand(S, i, j, 6) * 16.0
		var d0: float = RNG.rand(S, i, j, 7) * 0.3
		var g2: float = (f - d0) / 0.45
		if g2 <= 0.0 or g2 >= 1.0:
			continue
		var sx: float = fx + M.cos(ang) * r * (0.6 + g2 * 0.5)
		var sy: float = fy + M.sin(ang) * r * (0.6 + g2 * 0.5) - g2 * 3.0
		var arm: float = M.jround(2.5 * M.sin(PI * g2))
		if arm >= 1.0:
			SIM.sparkle(q, sx, sy, arm, Cc[4] if j % 3 != 0 else C.WHITE, Cc[3], 0.3 * (1.0 - g2))
		else:
			q.px(sx, sy, Cc[4])
	for j in 4:
		var da: float = (RNG.rand(S, i, j, 1) - 0.5) * 0.5
		var sp: float = m.v * (0.5 + RNG.rand(S, i, j, 2) * 0.4)
		var tt: float = f * (m.life * 0.18 + 0.5)
		var g3 := 1.0 - f
		var x3: float = fx + M.cos(m.a + da) * sp * tt
		var y3: float = fy + M.sin(m.a + da) * sp * tt
		if g3 <= 0.0:
			continue
		q.line(x3 - M.cos(m.a + da) * 5.0 * g3, y3 - M.sin(m.a + da) * 5.0 * g3, x3, y3, Cc[3], g3)
		q.px(x3, y3, C.WHITE if g3 > 0.5 else Cc[4])
		q.glow(x3, y3, 5.0, Cc[3], 0.35 * g3)
