extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Clouds",
	desc = "Layers of clouds drift past a bright moon at night: silver-lit tops, dark bellies, edges that flare where they cross the moon, forming and thinning as they go.",
	tags = ["weather", "clouds", "moon", "night", "sky", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 180),
	duration = 12.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#0c0c18", "#16172a", "#232540", "#363a5a", "#545a80", "#8088ae", "#bcc4e2", "#f2f4ff"],
		seed = 7,
	},
}

const D := 12.0
const MX := 92.0
const MY := -128.0
const MR := 12.0

const LAYERS := [
	{ n = 7, w = [40.0, 70.0], h = [6.0, 11.0], y = [-150.0, -110.0], v = 3.0, life = [8.0, 11.0], tone = [2, 3, 4, 5], alpha = 0.7 },
	{ n = 6, w = [60.0, 100.0], h = [9.0, 15.0], y = [-120.0, -70.0], v = 6.0, life = [8.0, 11.0], tone = [1, 2, 4, 6], alpha = 0.88 },
	{ n = 5, w = [90.0, 140.0], h = [12.0, 20.0], y = [-80.0, -30.0], v = 10.0, life = [9.0, 12.0], tone = [1, 2, 3, 6], alpha = 1.0 },
]

static func draw(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 8)
	moon(q, Cc)
	for j in LAYERS.size():
		var layer: Dictionary = LAYERS[j]
		for i in layer.n:
			cloud(q, t, S, Cc, layer, j, i)
	q.glow(MX, MY, 110.0, Cc[4], 0.14)
	q.glow(MX, MY, 40.0, Cc[5], 0.25)
	q.glow(MX, MY, 18.0, Cc[6], 0.3)

static func moon(q, Cc: Array) -> void:
	q.shade(MX - MR - 1.0, MY - MR - 1.0, MX + MR + 1.0, MY + MR + 1.0, func(x: float, y: float, out) -> void:
		var dx: float = x - MX
		var dy: float = y - MY
		var d: float = sqrt(dx * dx + dy * dy) / MR
		if d > 1.0:
			return
		var sea: bool = (dx + 4.0) * (dx + 4.0) + (dy + 2.0) * (dy + 2.0) < 14.0 or (dx - 3.0) * (dx - 3.0) + (dy - 4.0) * (dy - 4.0) < 9.0 or (dx - 5.0) * (dx - 5.0) + (dy + 5.0) * (dy + 5.0) < 4.0
		out.c = (Cc[6] if dx + dy < 0.0 else C.WHITE) if d > 0.86 else (Cc[5] if sea else (C.WHITE if d < 0.5 and dx + dy < 0.0 else Cc[7])))

static func cloud(q, t: float, S, Cc: Array, layer: Dictionary, j: int, i: int) -> void:
	var r_life := RNG.rand(S, j, i, 1)
	var life: float = layer.life[0] + r_life * (layer.life[1] - layer.life[0])
	var age: float = M.wrap(t - RNG.rand(S, j, i, 2) * D, D)
	if age >= life:
		return
	var u := age / life
	var grow: float = minf(1.0, u * 4.0) * minf(1.0, (1.0 - u) * 4.0)
	var w: float = (layer.w[0] + RNG.rand(S, j, i, 3) * (layer.w[1] - layer.w[0])) * (0.6 + 0.4 * grow)
	var x0: float = -200.0 + RNG.rand(S, j, i, 4) * 330.0 + layer.v * age
	var base: float = layer.y[0] + RNG.rand(S, j, i, 5) * (layer.y[1] - layer.y[0])
	var H: float = (layer.h[0] + RNG.rand(S, j, i, 6) * (layer.h[1] - layer.h[0])) * grow
	if H < 1.5:
		return
	var n := 4 + int(floor(RNG.rand(S, j, i, 7) * 4.0))
	var puffs := []
	for k in n:
		var f := (k + 0.5) / n
		var r: float = H * (0.5 + 0.35 * M.sin(PI * f)) * (0.75 + 0.5 * RNG.rand(S, j, i, 10 + k)) * (1.0 + 0.06 * M.sin((M.TAU * t) / D + k + i))
		puffs.append([x0 + w * (f - 0.5) + (RNG.rand(S, j, i, 20 + k) - 0.5) * 6.0, base - r * 0.3 - RNG.rand(S, j, i, 30 + k) * H * 0.15, r])
	for k in 1 + int(floor(RNG.rand(S, j, i, 8) * 3.0)):
		var f2: float = 0.3 + RNG.rand(S, j, i, 40 + k) * 0.4
		var r2: float = H * (0.75 + 0.35 * RNG.rand(S, j, i, 50 + k)) * (1.0 + 0.05 * M.sin((M.TAU * t) / D + k * 2 + i))
		puffs.append([x0 + w * (f2 - 0.5), base - H * 0.55 - r2 * 0.2, r2])
	var x1 := x0 - w / 2.0 - H
	var x2 := x0 + w / 2.0 + H
	var B := L.box(META)
	var x: int = maxi(B.x0, int(floor(x1)))
	var xend: int = mini(B.x1 - 1, int(ceil(x2)))
	var tone: Array = layer.tone
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = q._get_nat()
		if nat != null:
			var np := puffs.size()
			var pfx_a := PackedFloat64Array()
			var pfy_a := PackedFloat64Array()
			var pfr_a := PackedFloat64Array()
			pfx_a.resize(np)
			pfy_a.resize(np)
			pfr_a.resize(np)
			for pi_i in np:
				var pf: Array = puffs[pi_i]
				pfx_a[pi_i] = float(pf[0])
				pfy_a[pi_i] = float(pf[1])
				pfr_a[pi_i] = float(pf[2])
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			var tone_i := PackedInt32Array([int(tone[0]), int(tone[1]), int(tone[2]), int(tone[3])])
			var sp: int = nat.weather_clouds_cloud(q.C, q.L, q._lx0, q._lx1, cc_i, tone_i, pfx_a, pfy_a, pfr_a, PackedInt32Array([q.w, q.h, q.ox, q.oy, x, xend, np, i]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, x1, x2, H, base, float(layer.alpha), grow, MX, MY]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			return
	while x <= xend:
		var cx: float = x + 0.5
		var top := INF
		var top2 := INF
		for pf in puffs:
			var dx: float = cx - pf[0]
			var rr: float = pf[2]
			if dx * dx >= rr * rr:
				continue
			var yy: float = pf[1] - sqrt(rr * rr - dx * dx)
			if yy < top:
				top2 = top
				top = yy
			elif yy < top2:
				top2 = yy
		if top == INF:
			x += 1
			continue
		var end: float = minf(cx - x1, x2 - cx) / H
		var bot: float = base + 1.5 + M.sin(cx * 0.21 + i) * 0.8 - ((1.0 - end) * 4.0 if end < 1.0 else 0.0)
		if bot <= top:
			x += 1
			continue
		var h: float = bot - top
		var inner: int = int(floor(top2)) if top2 - top > 2.5 and top2 < bot - 2.0 else -999
		var y: int = int(floor(top))
		while y < bot:
			var d: float = y + 0.5 - top
			var v := d / h
			var th: float = L.bayer(x, y) * 0.12
			var md: float = sqrt((cx - MX) * (cx - MX) + (y - MY) * (y - MY))
			var ci: int = tone[3] if d < 1.0 else (tone[2] if v < 0.25 + th else (tone[1] if v < 0.62 + th else tone[0]))
			if y == inner:
				ci = maxi(ci, tone[2])
			if bot - y - 0.5 < 1.0 and v > 0.5:
				ci = maxi(0, tone[0] - 1)
			if md < 46.0 and (d < 2.0 or y == inner or v < 0.3):
				ci = mini(7, ci + (2 if md < 24.0 else 1))
			var a: float = layer.alpha * minf(1.0, grow * 1.5)
			if a >= 1.0:
				q.px(x, y, Cc[ci])
			else:
				q.blend(x, y, Cc[ci], a)
			if d < 1.0 and md < 46.0:
				q.light(x, y, Cc[6], 0.35 * (1.0 - md / 46.0))
			y += 1
		x += 1
