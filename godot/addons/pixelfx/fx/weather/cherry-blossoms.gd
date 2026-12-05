extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Cherry blossoms",
	desc = "Pink petals flutter down on a spring breeze, tumbling in little spirals and flashing as they catch the light, with a few whole blossoms spinning among them.",
	tags = ["weather", "cherry blossom", "sakura", "petals", "spring", "wind", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 10.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#4a1832", "#8e3460", "#d26a94", "#f2a2c0", "#ffd2e2", "#fff4f8"],
		seed = 12,
	},
}

const D := 10.0
const FLOOR := 1.0

static var SCATTER := {}

class PetalRec extends RefCounted:
	var px := []

	func shade(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
		var o := { c = 0, a = 1.0 }
		for y in range(int(floor(y0)), int(ceil(y1)) + 1):
			for x in range(int(floor(x0)), int(ceil(x1)) + 1):
				o.c = 0
				var c = fn.call(x + 0.5, y + 0.5, o)
				if c == null:
					c = o.c
				if c != null and c != 0:
					px.append(x + 0.5)
					px.append(y + 0.5)
					px.append(c)
					px.append(o.a)

static func gust(t: float) -> float:
	return 22.0 * M.sin((M.TAU * t) / D + 0.4) + 7.0 * M.sin((M.TAU * 2.0 * t) / D - 1.0)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 6)
	var top: int = C.hex("#0e0a14")
	var low: int = C.mix(C.hex("#1a0e1a"), Cc[0], 0.4)
	var nat = L.native()
	if nat != null and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		nat.weather_bg_grad(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, -170, 9, -160, 320, top, low, 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 170.0, 180.0, 0.3, 0.12]))
	else:
		L.row_pass(p, META, -170.0, 9.0, func(y: float, R) -> void:
			var k := (y + 170.0) / 180.0
			R.c.fill(C.mix(top, low, k * k))
			R.a.fill(0.3 + 0.12 * k)
			R.b.fill(1))
	scatter(q, S, Cc)
	petals(q, t, S, Cc, 0)

static func draw(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 6)
	var nat = L.native()
	if nat != null and not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var cc_i := PackedInt32Array()
		cc_i.resize(Cc.size())
		for ci in Cc.size():
			cc_i[ci] = int(Cc[ci])
		var sp: int = nat.weather_cherry_pass(q.C, q.L, q._lx0, q._lx1, cc_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(S), 1]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D, FLOOR]))
		if sp >= 0:
			var ly0 := sp & 0xFFFF
			var ly1 := sp >> 16
			if ly0 < q.frame.light_y0:
				q.frame.light_y0 = ly0
			if ly1 > q.frame.light_y1:
				q.frame.light_y1 = ly1
			q.frame.has_light = true
		return
	petals(q, t, S, Cc, 1)
	blossoms(q, t, S, Cc)

static func petals(q, t: float, S, Cc: Array, near: int) -> void:
	if near == 0 and not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = L.native()
		if nat != null:
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			var sp: int = nat.weather_cherry_pass(q.C, q.L, q._lx0, q._lx1, cc_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(S), 0]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, t, D, FLOOR]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < q.frame.light_y0:
					q.frame.light_y0 = ly0
				if ly1 > q.frame.light_y1:
					q.frame.light_y1 = ly1
				q.frame.has_light = true
			return
	var n := 54 if near != 0 else 90
	var sd = S * 7 + near
	L.trips(t, D, n, sd, 1.0, 2.0, func(u: float, k: int, m: int, i: int) -> void:
		var j := int(M.wrap(k, m))
		var dur: float = D / m
		var tf: float = dur * 0.84
		var a: float = minf(u * dur, tf)
		var rest: float = u * dur - tf
		var born: float = t - u * dur
		var x0: float = -200.0 + RNG.rand(sd, i, j, 1) * 330.0
		var y0 := -184.0
		var vy: float = (FLOOR + (2.0 if near != 0 else 0.0) - y0) / tf
		var vx: float = 9.0 + RNG.rand(sd, i, j, 2) * 10.0
		var rho: float = (3.0 if near != 0 else 2.0) + RNG.rand(sd, i, j, 3) * 3.0
		var w: float = 2.2 + RNG.rand(sd, i, j, 4) * 2.8
		var ph: float = RNG.rand(sd, i, j, 5) * M.TAU
		var gk := 1.0 if near != 0 else 0.6
		var at := func(aa: float) -> Array:
			return [
				x0 + vx * aa + (gust(born + aa) - gust(born)) * gk + rho * M.cos(w * aa + ph),
				y0 + vy * aa + rho * 0.6 * M.sin(w * aa + ph),
			]
		var len: float = (3.6 if near != 0 else 2.6) + RNG.rand(sd, i, j, 6) * 1.1
		if rest > 0.0:
			var pos: Array = at.call(tf)
			var fade := 1.0 - rest / (dur - tf)
			if fade > 0.15:
				petal(q, pos[0], pos[1], len * (0.35 + 0.65 * fade), (RNG.rand(sd, i, j, 7) - 0.5) * 1.2, 0.5, Cc, 1.0)
			return
		var pos2: Array = at.call(a)
		var flip: float = M.cos(RNG.rand(sd, i, j, 8) * M.TAU + a * (3.0 + RNG.rand(sd, i, j, 9) * 5.0))
		var ang: float = RNG.rand(sd, i, j, 10) * M.TAU + a * (RNG.rand(sd, i, j, 11) - 0.5) * 3.0
		petal(q, pos2[0], pos2[1], len, ang, flip, Cc, 1.0)
		if flip > 0.9:
			var g := (flip - 0.9) / 0.1
			q.px(pos2[0], pos2[1] - 1.0, C.WHITE)
			q.glow(pos2[0], pos2[1], 7.0 if near != 0 else 5.0, Cc[4], (0.32 if near != 0 else 0.22) * g))

static func petal(q, x: float, y: float, len: float, ang: float, flip: float, Cc: Array, a: float) -> void:
	var fs := 0.3 + 0.7 * absf(flip)
	var back := flip < -0.2
	var c_ := M.cos(ang)
	var s_ := M.sin(ang)
	var e := len + 1.0
	var face: Array = [Cc[1], Cc[2], Cc[3]] if back else [Cc[2], Cc[3], Cc[4]]
	var tip: int = Cc[3] if back else Cc[5]
	if not (q is PetalRec) and not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = q._get_nat()
		if nat != null:
			nat.weather_cherry_petal(q.C, q.w, q.h, q.ox, q.oy, q.tx, q.ty, q.fx, q.fade, x, y, len, ang, flip, int(face[0]), int(face[1]), int(face[2]), tip, a)
			return
	q.shade(x - e, y - e, x + e, y + e, func(px: float, py: float, out) -> void:
		var dx: float = px - x
		var dy: float = py - y
		var u: float = (dx * c_ + dy * s_) / len
		var v: float = (-dx * s_ + dy * c_) / (len * fs)
		if u < -1.0 or u > 1.0:
			return
		var hw: float = 0.55 * sqrt(1.0 - u * u) * (1.0 + 0.35 * u)
		if absf(v) > hw or (u > 0.7 and absf(v) < 0.12):
			return
		out.c = tip if u > 0.45 and v < 0.1 else (face[0] if u < -0.45 else (face[2] if v < 0.0 else face[1]))
		out.a = a)

static func blossoms(q, t: float, S, Cc: Array) -> void:
	L.trips(t, D, 7, S * 31, 1.0, 1.0, func(u: float, k: int, m: int, i: int) -> void:
		var y: float = -190.0 + (FLOOR + 2.0 + 190.0) * minf(1.0, u / 0.9)
		var born: float = t - u * D
		if u > 0.9:
			return
		var x: float = -190.0 + RNG.rand(S * 31, i, 1) * 330.0 + 14.0 * u * D * 0.1 + (gust(t) - gust(born)) + 6.0 * M.sin(u * M.TAU * 2.0 + RNG.rand(S * 31, i, 2) * 6.0)
		var rot: float = RNG.rand(S * 31, i, 3) * M.TAU + u * D * (RNG.rand(S * 31, i, 4) - 0.5) * 2.0
		var r: float = 3.6 + RNG.rand(S * 31, i, 5) * 1.2
		for p in 5:
			var an: float = rot + (p * M.TAU) / 5.0
			petal(q, x + M.cos(an) * r * 0.75, y + M.sin(an) * r * 0.75, r * 0.7, an, 1.0, Cc, 1.0)
		q.px(x, y, C.hex("#ffe08a"))
		q.glow(x, y, 8.0, Cc[4], 0.2))

static func scatter(q, S, Cc: Array) -> void:
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = L.native()
		if nat != null:
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci in Cc.size():
				cc_i[ci] = int(Cc[ci])
			nat.weather_cherry_pass(q.C, q.L, q._lx0, q._lx1, cc_i, PackedInt32Array([q.w, q.h, q.ox, q.oy, int(S), 2]), PackedFloat64Array([q.tx, q.ty, q.fx, q.fade, q.fade * q.lightK, 0.0, D, FLOOR]))
			return
	var key := str(S) + str(Cc)
	var entry = SCATTER.get(key)
	if entry == null:
		var rec := PetalRec.new()
		for i in 46:
			petal(rec, -164.0 + RNG.rand(S, i, 71) * 328.0, FLOOR + floor(RNG.rand(S, i, 72) * 3.0) * 2.0, 2.6 + RNG.rand(S, i, 73), (RNG.rand(S, i, 74) - 0.5) * 1.2, 0.5, Cc, 1.0)
		var px: Array = rec.px
		var n := px.size() >> 2
		var xs := PackedFloat64Array()
		var ys := PackedFloat64Array()
		var cs := PackedInt32Array()
		var as_ := PackedFloat64Array()
		xs.resize(n)
		ys.resize(n)
		cs.resize(n)
		as_.resize(n)
		for k in n:
			var o := k << 2
			xs[k] = float(px[o])
			ys[k] = float(px[o + 1])
			cs[k] = int(px[o + 2])
			as_[k] = float(px[o + 3])
		entry = { px = px, xs = xs, ys = ys, cs = cs, as_ = as_, n = n }
		SCATTER[key] = entry
	if not q._clipped and q.sn == 0.0 and q.cs == 1.0:
		var nat = q._get_nat()
		if nat != null:
			nat.blit_dots_f64(q.C, entry.xs, entry.ys, entry.cs, entry.as_, entry.n, q.w, q.h, q.ox, q.oy, q.tx, q.ty, q.fx, q.fade)
			return
	var px_a: Array = entry.px
	var i := 0
	while i < px_a.size():
		q.dot(px_a[i], px_a[i + 1], px_a[i + 2], px_a[i + 3])
		i += 4
