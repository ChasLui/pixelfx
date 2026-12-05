const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const META := {
	name = "Crystal shard",
	desc = "A broken amber shard hovers and sways: chipped uneven faces, its top sheared off, light pulsing up through glowing cracks and flaring out of the break; splinters orbit it.",
	tags = ["pickup", "crystal", "shard", "relic", "broken", "loop"],
	size = Vector2i(64, 76),
	origin = Vector2i(32, 68),
	duration = 3.2,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#1a0a04", "#3e1606", "#702a08", "#a8480c", "#e07818", "#ffa838", "#ffd890", "#ffffff"], seed = 8 },
}

const HALF := 6.0
const TILT := 0.18
const LEAN := 0.2
const HOVER := 27.0
const RX := 15.0
const RY := 3.8

static func roll(p: Array) -> Array:
	return [p[0] * M.cos(LEAN) - p[1] * M.sin(LEAN), p[0] * M.sin(LEAN) + p[1] * M.cos(LEAN), p[2]]

static func unit(x: float, y: float, z: float) -> Array:
	var l: float = sqrt(x * x + y * y + z * z)
	return [x / l, y / l, z / l]

static var SOLID := _build_solid()
static var CRACKS := [
	[[0.5, -9.0, 0.3], [-0.8, -5.0, 0.5], [0.6, -1.0, 0.2], [-0.4, 3.0, 0.6], [1.4, 6.5, 0.4], [2.2, 8.5, 0.6]],
	[[0.6, -1.0, 0.2], [2.4, 1.5, 1.0], [3.4, 4.2, 1.2]],
	[[-0.4, 3.0, 0.6], [-2.0, 6.5, 0.4], [-2.6, 10.5, 0.2], [-2.4, 14.5, 0.1]],
	[[-0.8, -5.0, 0.5], [-2.8, -3.0, 0.8]],
]
static var L = LIB.Layer.new(32, 52)
static var SL = LIB.Layer.new(16, 16)

static func _build_solid() -> Dictionary:
	var planes := []
	var deg: float = PI / 180.0
	var jit := [0.0, 8.0, -6.0, 4.0, -9.0, 5.0]
	var rr := [1.0, 0.86, 1.08, 0.94, 0.82, 1.04]
	var low := [6.5, 5.5, 7.0, 6.0, 5.0, 6.8]
	var k := 0
	while k < 6:
		var a: float = (k * 60.0 + jit[k]) * deg
		var r: float = 4.8 * rr[k]
		var ct: float = M.atan2(13.0, r)
		var cb: float = M.atan2(low[k], r)
		planes.append({ n = [M.cos(a), 0.0, M.sin(a)], d = r, kind = 6 })
		planes.append({ n = [M.sin(ct) * M.cos(a), M.cos(ct), M.sin(ct) * M.sin(a)], d = M.sin(ct) * r + M.cos(ct) * HALF, kind = 7 })
		planes.append({ n = [M.sin(cb) * M.cos(a), -M.cos(cb), M.sin(cb) * M.sin(a)], d = M.sin(cb) * r + M.cos(cb) * HALF, kind = 8 })
		k += 1
	var shear := unit(0.7, 0.62, 0.34)
	planes.append({ n = shear, d = shear[1] * 7.2 + shear[0] * -0.6, kind = 9 })
	for e in [[unit(-0.7, -0.25, 0.65), 4.0], [unit(0.75, 0.15, 0.6), 3.9], [unit(-0.55, 0.5, 0.3), 6.8]]:
		planes.append({ n = e[0], d = e[1], kind = 10 })
	for q in planes:
		q.n = roll(q.n)
	return { planes = planes, r = 8.0, top = HALF + 13.0, bottom = HALF + 8.0 }

static func pose(ph: float) -> Dictionary:
	return { y = -HOVER - 1.8 * M.sin(ph * M.TAU), spin = 0.3 + 0.62 * M.sin(ph * M.TAU) }

static func climb(ph: float) -> float:
	return fmod(ph * 2.0, 1.0) * 1.7 - 0.3

static func project(pt: Array, spin: float, cy: float) -> Array:
	var rp: Array = roll(pt)
	var xr: float = rp[0] * M.cos(spin) - rp[2] * M.sin(spin)
	var zr: float = rp[0] * M.sin(spin) + rp[2] * M.cos(spin)
	return [xr, cy - (rp[1] * M.cos(TILT) - zr * M.sin(TILT))]

static func cracks(p, C8: Array, spin: float, cy: float, ph: float) -> void:
	var s0: float = climb(ph)
	var rim: int = C8[0]
	for crack in CRACKS:
		var i := 1
		while i < crack.size():
			var a0: Array = project(crack[i - 1], spin, cy)
			var a1: Array = project(crack[i], spin, cy)
			var n := int(ceil(sqrt((a1[0] - a0[0]) * (a1[0] - a0[0]) + (a1[1] - a0[1]) * (a1[1] - a0[1])) * 2.0))
			var j := 0
			while j <= n:
				var u: float = float(j) / n
				var x: float = a0[0] + (a1[0] - a0[0]) * u
				var y: float = a0[1] + (a1[1] - a0[1]) * u
				var h: float = crack[i - 1][1] + (crack[i][1] - crack[i - 1][1]) * u
				var c: int = L.get_px(x, y)
				if c != 0 and c != rim:
					var b: float = 0.3 + M.exp(-M.pow(((h + 9.0) / 22.0 - s0) / 0.14, 2.0))
					p.px(x, y, C.WHITE if b > 0.9 else (C8[6] if b > 0.55 else C8[5]))
					if j % 4 == 0 and b > 0.5:
						p.glow(x + 0.5, y + 0.5, 2.0 + 3.0 * b, C8[5], 0.16 * b)
				j += 1
			i += 1

static func splinter(p, C8: Array, x: float, y: float, ln: float, a: float, far: bool) -> void:
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	SL.begin(X - 7.0, Y - 7.0)
	var nat = LIB.PX.native()
	if nat != null:
		nat.pickups_crystal_splinter(SL.f.color, LIB._pi32(C8), PackedInt32Array([int(SL.f.w), int(SL.f.h), int(SL.f.ox), int(SL.f.oy), X, Y, 1 if far else 0]), PackedFloat64Array([ln, a]))
		SL.outline(C8[1] if far else C8[0]).draw(p)
		return
	var ca := M.cos(a)
	var sa := M.sin(a)
	SL.fill(X - 7.0, Y - 7.0, X + 6.0, Y + 6.0, func(px: float, py: float) -> int:
		var dx: float = px - X
		var dy: float = py - Y
		var u: float = dx * ca + dy * sa
		var v: float = -dx * sa + dy * ca
		if absf(u) / ln + absf(v) / (1.7 if u > 0.0 else 1.1) > 1.0:
			return 0
		var sv: float = -1.0 if v < 0.0 else 1.0
		var lit: float = -(ca * 0.6 + sa * 0.8) * sv
		if far:
			return C8[4] if v < 0.0 else C8[3]
		if absf(v) < 0.5 and u < 0.0:
			return C.WHITE
		return C8[6] if (v < 0.0) == (lit > 0.0) else C8[4])
	SL.outline(C8[1] if far else C8[0]).draw(p)

static func splinters(p, C8: Array, ph: float, cy: float, back: bool) -> void:
	var i := 0
	while i < 3:
		var a: float = ph * M.TAU + (i * M.TAU) / 3.0
		var s: float = M.sin(a)
		if (s < 0.0) != back:
			i += 1
			continue
		var x: float = M.cos(a) * RX
		var y: float = cy + 1.0 + s * RY - M.cos(a) * 1.5
		var near: float = (s + 1.0) / 2.0
		splinter(p, C8, x, y, 3.0 + 1.6 * near, a * 2.0 + i * 1.7, back)
		p.glow(x, y, 6.0 + 3.0 * near, C8[5], (0.18 if back else 0.32) * (0.6 + 0.4 * near))
		if not back and s > 0.92:
			LIB.glint(p, x - 1.0, y - 1.0, (2.5 * (s - 0.92)) / 0.08, C.WHITE, 0.4)
		i += 1

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var ps: Dictionary = pose(ph)
	LIB.blobShadow(p, 0.0, 6.0, 0.75)
	LIB.pool(p, 0.0, 0.5, 20.0, 3.5, C8[4], 0.3)
	p.glow_ring(0.0, ps.y, 7.0, 20.0, C8[4], 0.22)
	splinters(p, C8, ph, ps.y, true)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var ps: Dictionary = pose(ph)
	var y: float = ps.y
	var spin: float = ps.spin
	var s0: float = climb(ph)
	LIB.drawGem(L, p, SOLID, 0.0, y, spin, C8, TILT, false, 1.0, true, 0.6)
	cracks(p, C8, spin, y, ph)
	var inside: float = M.exp(-M.pow((s0 - 0.45) / 0.45, 2.0))
	p.glow(0.0, y, 10.0, C8[5], 0.2 * inside)
	splinters(p, C8, ph, y, false)
	var fp: Array = project([1.8, 8.4, 0.9], spin, y)
	var out: float = M.clamp(1.0 - absf(s0 - 1.05) / 0.18)
	if out > 0.0:
		LIB.glint(p, fp[0], fp[1], 3.5 * out, C.WHITE, 0.55 * out)
		p.glow(fp[0], fp[1], 12.0, C8[5], 0.4 * out)
	var p2: float = META.duration / 2.0
	var burst: float = ((1.05 + 0.3) / 1.7) * p2
	var i := 0
	while i < 7:
		var born: float = burst + RNG.rand(i, o.seed, 1) * 0.12
		var at: float = LIB.wrap(t - born, p2)
		var life: float = 0.6 + RNG.rand(i, o.seed, 2) * 0.45
		if at <= life:
			var k: float = 1.0 - at / life
			var x: float = fp[0] + (RNG.rand(i, o.seed, 3) - 0.5) * 4.0 + M.sin(at * 5.0 + i) * 2.0 * (at / life)
			var yy: float = fp[1] - at * (14.0 + RNG.rand(i, o.seed, 4) * 14.0)
			p.px(x, yy, C.WHITE if k > 0.6 else (C8[6] if k > 0.3 else C8[5]))
			p.glow(x + 0.5, yy + 0.5, 3.0, C8[5], 0.35 * k)
		i += 1
