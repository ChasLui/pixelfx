extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Fireflies",
	desc = "Fireflies wander over a meadow at night, each glowing up and fading on its own rhythm, trailing light and lighting the grass tips beneath them.",
	tags = ["weather", "fireflies", "night", "glow", "meadow", "nature", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 12.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#2a3a10", "#5a7a1a", "#9ad02a", "#d6ff5a", "#f4ffb8", "#ffffff"],
		grass = ["#070f0b", "#0c1a12", "#13281a", "#1d3a24", "#2b5232", "#3f6e40"],
		seed = 2,
	},
}

const D := 12.0

static func cyc(t: float, n: float, ph := 0.0) -> float:
	return (M.TAU * n * t) / D + ph

static func fly(S, i: int, t: float) -> Dictionary:
	var depth := 0 if i < 14 else (1 if i < 26 else 2)
	var k: float = [0.5, 0.8, 1.0][depth]
	var cx: float = -150.0 + RNG.rand(S, i, 1) * 300.0
	var cy: float = -16.0 - RNG.rand(S, i, 2) * (70.0 if depth == 2 else 130.0)
	var ax: float = (14.0 + RNG.rand(S, i, 3) * 26.0) * k
	var ay: float = (8.0 + RNG.rand(S, i, 4) * 14.0) * k
	var n1 := 1 + int(floor(RNG.rand(S, i, 5) * 2.0))
	var n2 := 1 + int(floor(RNG.rand(S, i, 6) * 3.0))
	var ph1: float = RNG.rand(S, i, 7) * M.TAU
	var ph2: float = RNG.rand(S, i, 8) * M.TAU
	var pos := func(tt: float) -> Array:
		return [
			cx + ax * M.sin(cyc(tt, n1, ph1)) + 10.0 * k * M.loop_noise(tt / D, 1.5, i * 3),
			cy + ay * M.sin(cyc(tt, n2, ph2)) + 6.0 * k * M.loop_noise(tt / D, 1.5, i * 3 + 1),
		]
	var per: float = D / (3.0 + floor(RNG.rand(S, i, 9) * 4.0))
	var u: float = M.wrap(t / per + RNG.rand(S, i, 10), 1.0)
	var two := RNG.rand(S, i, 11) < 0.35
	var pulse := func(v: float) -> float:
		return v / 0.06 if v < 0.06 else (1.0 if v < 0.14 else (1.0 - (v - 0.14) / 0.26 if v < 0.4 else 0.0))
	var glow: float = maxf(pulse.call(u), pulse.call(u - 0.22) * 0.8 if two else 0.0)
	return { pos = pos, depth = depth, glow = glow }

static func draw_back(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 6)
	var G := C.fit(o.grass, 6)
	var nat = L.native()
	if nat != null and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		nat.weather_bg_grad(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, -170, 9, -160, 320, int(G[0]), int(G[1]), 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 170.0, 180.0, 0.48, 0.14]))
	else:
		L.row_pass(p, META, -170.0, 9.0, func(y: float, R) -> void:
			var k := (y + 170.0) / 180.0
			R.c.fill(C.mix(G[0], G[1], k))
			R.a.fill(0.48 + 0.14 * k)
			R.b.fill(1))
	if nat != null and not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var cc_i := PackedInt32Array()
		cc_i.resize(Cc.size())
		for ci in Cc.size():
			cc_i[ci] = int(Cc[ci])
		var g_i := PackedInt32Array()
		g_i.resize(G.size())
		for gi in G.size():
			g_i[gi] = int(G[gi])
		var sp: int = nat.weather_fireflies_pass(q.C, q.L, q._lx0, q._lx1, cc_i, g_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(S), 0]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D]))
		if sp >= 0:
			var ly0 := sp & 0xFFFF
			var ly1 := sp >> 16
			if ly0 < q.frame.light_y0:
				q.frame.light_y0 = ly0
			if ly1 > q.frame.light_y1:
				q.frame.light_y1 = ly1
			q.frame.has_light = true
		return
	var flies := []
	for i in 32:
		flies.append(fly(S, i, t))
	grass(q, t, S, G, Cc, flies, false)
	for f in flies:
		if f.depth < 2:
			firefly(q, t, f, Cc)

static func draw(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 6)
	var G := C.fit(o.grass, 6)
	var nat = L.native()
	if nat != null and not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var cc_i := PackedInt32Array()
		cc_i.resize(Cc.size())
		for ci in Cc.size():
			cc_i[ci] = int(Cc[ci])
		var g_i := PackedInt32Array()
		g_i.resize(G.size())
		for gi in G.size():
			g_i[gi] = int(G[gi])
		var sp: int = nat.weather_fireflies_pass(q.C, q.L, q._lx0, q._lx1, cc_i, g_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(S), 1]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D]))
		if sp >= 0:
			var ly0 := sp & 0xFFFF
			var ly1 := sp >> 16
			if ly0 < q.frame.light_y0:
				q.frame.light_y0 = ly0
			if ly1 > q.frame.light_y1:
				q.frame.light_y1 = ly1
			q.frame.has_light = true
		return
	var flies := []
	for i in 32:
		flies.append(fly(S, i, t))
	grass(q, t, S, G, Cc, flies, true)
	for f in flies:
		if f.depth == 2:
			firefly(q, t, f, Cc)

static func firefly(q, t: float, f: Dictionary, Cc: Array) -> void:
	var pos: Array = f.pos.call(t)
	var x: float = pos[0]
	var y: float = pos[1]
	var g: float = f.glow
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	if f.depth == 0:
		if g < 0.08:
			return
		q.dot(X, Y, Cc[4] if g > 0.6 else Cc[3], minf(1.0, g * 1.6))
		q.glow(x, y, 6.0, Cc[2], 0.45 * g)
		return
	if g > 0.3:
		for j in range(1, 5):
			var tp: Array = f.pos.call(t - j * 0.05)
			q.dot(tp[0], tp[1], Cc[2], (g - 0.3) * (1.0 - j / 5.0) * 1.3)
	if f.depth == 1:
		q.px(X, Y, Cc[5] if g > 0.5 else (Cc[3] if g > 0.15 else Cc[1]))
		if g > 0.4:
			q.px(X, Y + 1, Cc[2])
		q.glow(x, y, 9.0, Cc[2], 0.5 * g)
		q.glow(x, y, 3.0, Cc[4], 0.5 * g)
		return
	var nx: float = f.pos.call(t + 0.05)[0]
	var dir := 1 if nx >= x else -1
	var beat := int(floor(t * 30.0)) % 2
	var wing: int = C.mix(Cc[1], C.WHITE, 0.4)
	q.px(X + dir, Y, Cc[0])
	q.px(X + dir * 2, Y, Cc[0])
	q.dot(X, Y - 1 - beat, wing, 0.7)
	q.dot(X + dir, Y - 1 - beat, wing, 0.7)
	q.px(X, Y, Cc[5] if g > 0.3 else Cc[1])
	q.px(X - dir, Y, Cc[4] if g > 0.5 else (Cc[3] if g > 0.15 else Cc[1]))
	if g > 0.6:
		q.px(X - dir, Y + 1, Cc[3])
	if g > 0.7:
		for e in [[0, -2], [0, 2], [-2, 0], [2, 0]]:
			q.dot(X - dir + e[0], Y + e[1], Cc[3], (g - 0.7) * 3.0)
	q.glow(x, y, 28.0, Cc[2], 0.45 * g)
	q.glow(x, y, 10.0, Cc[4], 0.5 * g)
	q.glow(x, y, 4.0, Cc[5], 0.5 * g)

static func grass(q, t: float, S, G: Array, Cc: Array, flies: Array, front: bool) -> void:
	var lit := []
	for f in flies:
		if f.glow > 0.25 and f.depth > 0:
			var p: Array = f.pos.call(t)
			lit.append([p[0], p[1], f.glow])
	var n := 150 if front else 230
	var sd = S * 3 + (1 if front else 0)
	for i in n:
		var x: float = -162.0 + (i + RNG.rand(sd, i, 1)) * (324.0 / n)
		var h: float = (4.0 if front else 5.0) + RNG.rand(sd, i, 2) * (8.0 if front else 11.0) + (6.0 if RNG.rand(sd, i, 3) < 0.1 else 0.0)
		var base: float = (9.0 if front else 2.0) - RNG.rand(sd, i, 4) * 3.0
		var sway: float = (1.2 + RNG.rand(sd, i, 5)) * M.sin(cyc(t, 2.0, -x * 0.03) + RNG.rand(sd, i, 6)) + 0.6 * M.sin(cyc(t, 5.0, x * 0.07))
		var tone := 1 + int(floor(RNG.rand(sd, i, 7) * (3.0 if front else 2.0)))
		var tip_light := 0.0
		for l in lit:
			var d := sqrt((l[0] - (x + sway)) * (l[0] - (x + sway)) + (l[1] - (base - h)) * (l[1] - (base - h)))
			if d < 28.0:
				tip_light = maxf(tip_light, l[2] * (1.0 - d / 28.0))
		var r := 0.0
		while r < h:
			var u := r / h
			var c: int
			if u > 0.8 and tip_light > 0.2:
				c = Cc[3] if tip_light > 0.55 and u > 0.9 else Cc[2]
			else:
				c = G[mini(5, tone + 1)] if u > 0.7 else G[tone]
			q.px(x + sway * u * u, base - r, c)
			r += 1.0
		if RNG.rand(sd, i, 8) < 0.07:
			var sx: float = x + sway
			var sy: float = base - h
			q.px(sx, sy - 1.0, Cc[3] if tip_light > 0.2 else G[5])
			q.px(sx - 1.0, sy, G[4])
			q.px(sx + 1.0, sy, G[4])
