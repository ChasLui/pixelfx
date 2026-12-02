extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "Falling leaves",
	desc = "Autumn leaves swing down through the air, tilting and flipping to show their pale backs, ride a gust, land flat in the litter and fade.",
	tags = ["weather", "leaves", "autumn", "fall", "wind", "nature", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 10.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#4a1d0c", "#8a3a14", "#c8621e", "#f0982e", "#ffcf72", "#fff0c4"],
		reds = ["#40101a", "#7c1c22", "#b8302a", "#e85a3c", "#ff9a72", "#ffd8c4"],
		golds = ["#3e300c", "#7a5c14", "#b8901e", "#e8c23a", "#fff09a", "#fffbe0"],
		seed = 8,
	},
}

const D := 10.0
const FLOOR := 1.0

static var LITTER := {}

class LeafRec extends RefCounted:
	var px := []

	func shade(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
		var o := { c = 0, a = 1.0 }
		for y in range(int(floor(y0)), int(ceil(y1)) + 1):
			for x in range(int(floor(x0)), int(ceil(x1)) + 1):
				o.c = 0
				o.a = 1.0
				var c = fn.call(x + 0.5, y + 0.5, o)
				if c == null:
					c = o.c
				if c != null and c != 0:
					px.append(x + 0.5)
					px.append(y + 0.5)
					px.append(c)
					px.append(o.a)

static func gust(t: float) -> float:
	return 16.0 * M.sin((M.TAU * t) / D - 1.2) + 5.0 * M.sin((M.TAU * 3.0 * t) / D)

static func hc(th: float) -> float:
	var k := floor((th + PI / 2.0) / PI)
	return 2.0 * k + 1.0 + M.sin(th - k * PI)

static func ramps(o: Dictionary) -> Array:
	return [C.fit(o.palette, 6), C.fit(o.reds, 6), C.fit(o.golds, 6)]

static func shape_at(shape: int, u: float, v: float) -> float:
	if shape == 0:
		if absf(u) >= 1.0:
			return 9.0
		return (v * v) / (0.36 * (1.0 - u * u) * (1.15 - 0.3 * u))
	if shape == 1:
		var r := sqrt(u * u + v * v * 1.1 * 1.1)
		var a := M.atan2(v, u)
		return r / (0.62 + 0.38 * M.pow(absf(M.cos(2.5 * a)), 1.5))
	if absf(u) >= 1.0:
		return 9.0
	return (v * v) / (0.16 * (1.0 - u * u))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var q = L.clip(p, META)
	var S = o.seed
	var R3 := ramps(o)
	var Cc: Array = R3[0]
	var top: int = C.hex("#0e0a12")
	var low: int = C.mix(C.hex("#140c14"), Cc[0], 0.3)
	L.row_pass(p, META, -170.0, 9.0, func(y: float, R) -> void:
		var k := (y + 170.0) / 180.0
		var c: int = C.mix(top, low, k * k)
		R.c.fill(c)
		R.a.fill(0.32 + 0.1 * k)
		R.b.fill(1))
	litter(q, S, R3)
	leaves(q, t, S, R3, false)

static func draw(p, t: float, o: Dictionary) -> void:
	leaves(L.clip(p, META), t, o.seed, ramps(o), true)

static func leaves(q, t: float, S, R3: Array, front: bool) -> void:
	L.trips(t, D, 62, S * 19, 2.0, 3.0, func(u: float, k: int, m: int, i: int) -> void:
		var j := int(M.wrap(k, m))
		var near := RNG.rand(S * 19, i, j, 1) < 0.35
		if near != front:
			return
		var dur: float = D / m
		var tf: float = dur * 0.72
		var a: float = minf(u * dur, tf)
		var rest: float = u * dur - tf
		var w: float = 1.7 + RNG.rand(S * 19, i, j, 2) * 1.2
		var ph0: float = RNG.rand(S * 19, i, j, 3) * M.TAU
		var amp: float = (14.0 if near else 8.0) + RNG.rand(S * 19, i, j, 4) * 10.0
		var x0: float = -180.0 + RNG.rand(S * 19, i, j, 5) * 340.0
		var y0 := -186.0
		var born: float = t - u * dur
		var path := func(aa: float) -> float:
			return 0.45 * aa + (0.9 * (hc(w * aa + ph0) - hc(ph0))) / w
		var vy: float = (FLOOR - y0) / path.call(tf)
		var x_at := func(aa: float) -> float:
			return x0 + 7.0 * aa + M.sin(w * aa + ph0) * amp + (gust(born + aa) - gust(born)) * (1.0 if near else 0.7)
		var size: float = (5.8 if near else 4.2) + RNG.rand(S * 19, i, j, 6) * 1.6
		var shape := int(floor(RNG.rand(S * 19, i, j, 7) * 3.0))
		var col: Array = R3[int(floor(RNG.rand(S * 19, i, j, 8) * 3.0))]
		if rest > 0.0:
			var fade := 1.0 - rest / (dur - tf)
			leaf(q, x_at.call(tf), FLOOR - 1.0, size, (RNG.rand(S * 19, i, j, 9) - 0.5) * 0.5, 0.42, shape, col, fade)
			return
		var x: float = x_at.call(a)
		var y: float = y0 + vy * path.call(a)
		var tilt: float = M.cos(w * a + ph0) * 0.75 + (0.0 if near else 0.3)
		var flip: float = M.cos(RNG.rand(S * 19, i, j, 10) * M.TAU + a * (5.0 if RNG.rand(S * 19, i, j, 11) < 0.3 else 1.2))
		leaf(q, x, y, size, tilt, flip, shape, col, 1.0)
		if flip > 0.86:
			var kk := (flip - 0.86) / 0.14
			var hx: float = x - M.cos(tilt) * size * 0.3
			var hy: float = y - M.sin(tilt) * size * 0.3 - 1.0
			q.px(hx, hy, col[5])
			q.glow(hx, hy, 5.0 + size * 0.5, col[4], 0.22 * kk))

static func leaf(q, x: float, y: float, size: float, ang: float, flip: float, shape: int, col: Array, a: float) -> void:
	var back := flip < -0.25
	var fs := 0.35 + 0.65 * absf(flip)
	var c_ := M.cos(ang)
	var s_ := M.sin(ang)
	var Ln := size
	var Wd := size * 0.9
	var ext := Ln + 1.5
	var face: Array = [
		C.mix(col[1], C.hex("#9c8a78"), 0.2),
		C.mix(col[2], C.hex("#c8b49c"), 0.22),
		C.mix(col[3], C.hex("#e0d0b8"), 0.22),
	] if back else [col[2], col[3], col[4]]
	var rim: int = col[0]
	var vein: int = C.mix(col[2], C.hex("#e8dcc8"), 0.5) if back else col[1]
	q.shade(x - ext, y - ext, x + ext, y + ext, func(px: float, py: float, out) -> void:
		var dx: float = px - x
		var dy: float = py - y
		var lu: float = (dx * c_ + dy * s_) / Ln
		var lv: float = (-dx * s_ + dy * c_) / (Wd * fs)
		var d := shape_at(shape, lu, lv)
		if lu < -1.25 or lu > 1.1:
			return
		if lu < -0.92 and absf(lv * Wd * fs) < 0.5:
			out.c = rim
			out.a = a
			return
		if d > 1.32:
			return
		out.a = a
		if d > 1.0:
			out.c = rim
		elif absf(lv * Wd * fs) < 0.45 and lu > -0.9 and lu < 0.75:
			out.c = vein
		else:
			out.c = face[2] if lv < -0.15 else (face[1] if lv < 0.35 else face[0]))

static func litter(q, S, R3: Array) -> void:
	var key := str(S) + str(R3)
	var px: Array = LITTER.get(key, [])
	if px.is_empty():
		var rec := LeafRec.new()
		for i in 64:
			var x: float = -164.0 + RNG.rand(S, i, 91) * 328.0
			var y: float = FLOOR - 2.0 + floor(RNG.rand(S, i, 92) * 4.0) * 2.0
			var col: Array = R3[int(floor(RNG.rand(S, i, 93) * 3.0))]
			var col2 := []
			for c in col:
				col2.append(C.mix(c, col[0], 0.12))
			leaf(rec, x, y, 3.6 + RNG.rand(S, i, 94) * 1.8, (RNG.rand(S, i, 95) - 0.5) * 0.7, 0.45 + RNG.rand(S, i, 96) * 0.25, int(floor(RNG.rand(S, i, 97) * 3.0)), col2, 1.0)
		px = rec.px
		LITTER[key] = px
	var i := 0
	while i < px.size():
		q.dot(px[i], px[i + 1], px[i + 2], px[i + 3])
		i += 4
