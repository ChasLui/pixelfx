extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/weather/_lib.gd")

const META := {
	name = "God rays",
	desc = "Shafts of light slant down from high on the left, breathing and swaying, pooling on the floor, as drifting dust motes light up whenever they cross a beam.",
	tags = ["weather", "god rays", "light", "sunbeam", "dust", "ambient", "loop"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 170),
	duration = 10.0,
	loop = true,
	fps = 30.0,
	bg = "sky",
	options = {
		palette = ["#1a1208", "#3a2810", "#7a5a24", "#c89a44", "#f2d27a", "#fff2c4", "#ffffff"],
		seed = 3,
	},
}

const D := 10.0
const W := 320
const SX := -230.0
const SY := -300.0

const SHAFTS := [
	{ c = -0.27, h = 0.03, k = 0.65, b = 1.0, sw = 0.006 },
	{ c = -0.17, h = 0.022, k = 0.55, b = 2.0, sw = 0.005 },
	{ c = -0.07, h = 0.05, k = 1.0, b = 1.0, sw = 0.008 },
	{ c = 0.03, h = 0.018, k = 0.6, b = 3.0, sw = 0.004 },
	{ c = 0.12, h = 0.042, k = 0.85, b = 2.0, sw = 0.007 },
	{ c = 0.23, h = 0.026, k = 0.6, b = 1.0, sw = 0.005 },
]

static var AX: float = M.cos(0.94)
static var AY: float = M.sin(0.94)
static var NX: float = -M.sin(0.94)
static var NY: float = M.cos(0.94)
static var STR := PackedFloat64Array()

static func _str_buffers() -> void:
	if STR.size() != 512:
		STR.resize(512)

static func light_at(x: float, y: float, sh: Array) -> float:
	var dx := x - SX
	var dy := y - SY
	var r := dx * AX + dy * AY
	var ang := (dx * NX + dy * NY) / r
	var e := 0.0
	for s in sh:
		var q: float = absf(ang - s.c) / s.h
		if q < 1.0:
			var w := 1.0 - q * q
			e += s.k * w * sqrt(w)
	if e <= 0.0:
		return 0.0
	var strand: float = STR[clampi(int(floor((ang + 0.36) * 700.0)), 0, 511)]
	var fall: float = M.clamp(1.25 - (r - 230.0) / 420.0)
	return e * fall * (0.7 + 0.45 * strand)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_str_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 7)
	var sh := shafts(t, S)
	var Lp := []
	for c in Cc:
		Lp.append(C.mix(Cc[0], c, 0.75))
	var n := sh.size()
	var SC := PackedFloat64Array()
	var SI := PackedFloat64Array()
	var SK := PackedFloat64Array()
	SC.resize(n)
	SI.resize(n)
	SK.resize(n)
	for j in n:
		SC[j] = sh[j].c
		SI[j] = 1.0 / sh[j].h
		SK[j] = sh[j].k
	var c0: int = Cc[0]
	var c3: int = Cc[3]
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	L.row_pass(p, META, -170.0, 9.0, func(y: float, R) -> void:
		var on_floor: bool = y > 0.0
		var dy: float = y - SY
		var air := 0.8 if on_floor else 0.66
		var boost := 1.6 if on_floor else 1.0
		var r: float = (-160.0 + 0.5 - SX) * AX + dy * AY
		var nn: float = (-160.0 + 0.5 - SX) * NX + dy * NY
		R.a.fill(air)
		R.b.fill(1)
		R.c.fill(c0)
		var i := 0
		while i < W:
			var ang := nn / r
			var e := 0.0
			for j in n:
				var q2: float = (ang - SC[j]) * SI[j]
				if q2 > -1.0 and q2 < 1.0:
					var w := 1.0 - q2 * q2
					e += SK[j] * w * sqrt(w)
			if e > 0.0:
				var fall: float = 1.35 - (r - 200.0) / 330.0
				var si := int((ang + 0.36) * 700.0)
				var fi: float = (1.0 if fall > 1.0 else (0.0 if fall < 0.0 else fall)) * (0.7 + 0.45 * STR[clampi(si, 0, 511)]) * boost
				e *= fi
				if e >= 0.06:
					var lv := 6 if e > 1.05 else (5 if e > 0.78 else (4 if e > 0.52 else (3 if e > 0.3 else 2)))
					R.c[i] = Cc[lv] if on_floor else Lp[lv]
					R.a[i] = 0.85 if on_floor else minf(0.78, 0.12 + e * 0.5)
					R.l[i] = c4
					R.k[i] = e * (0.32 if on_floor else 0.26)
			i += 1
			r += AX
			nn += NX)
	q.glow(-168.0, -178.0, 130.0, c3, 0.3)
	q.glow(-168.0, -178.0, 50.0, c5, 0.35)
	motes(q, t, S, Cc, sh, false)

static func draw(p, t: float, o: Dictionary) -> void:
	_str_buffers()
	var q = L.clip(p, META)
	var S = o.seed
	var Cc := C.fit(o.palette, 7)
	motes(q, t, S, Cc, shafts(t, S), true)

static func shafts(t: float, S) -> Array:
	for i in 512:
		var a := i / 512.0
		STR[i] = 0.5 + 0.5 * M.sin(a * 190.0 + M.sin((M.TAU * t) / D) * 2.0 + S) * M.sin(a * 77.0 - (M.TAU * t) / D + S * 2.0)
	var out := []
	for i in SHAFTS.size():
		var s: Dictionary = SHAFTS[i]
		out.append({
			c = s.c + s.sw * M.sin((M.TAU * t) / D + i * 1.3),
			h = s.h * (1.0 + 0.15 * M.sin((M.TAU * s.b * t) / D + i)),
			k = s.k * (0.72 + 0.28 * M.sin((M.TAU * s.b * t) / D + i * 2.1)),
		})
	return out

static func motes(q, t: float, S, Cc: Array, sh: Array, front: bool) -> void:
	var i0 := 0 if front else 50
	var i1 := 50 if front else 160
	var c4: int = Cc[4]
	var c5: int = Cc[5]
	for i in range(i0, i1):
		var n1 := 1 + int(floor(RNG.rand(S, i, 1) * 2.0))
		var n2 := 1 + int(floor(RNG.rand(S, i, 2) * 2.0))
		var x: float = -170.0 + RNG.rand(S, i, 3) * 340.0 + (8.0 + RNG.rand(S, i, 4) * 14.0) * M.sin((M.TAU * n1 * t) / D + RNG.rand(S, i, 5) * M.TAU)
		var y: float = -170.0 + RNG.rand(S, i, 6) * 172.0 + (6.0 + RNG.rand(S, i, 7) * 10.0) * M.sin((M.TAU * n2 * t) / D + RNG.rand(S, i, 8) * M.TAU) + 4.0 * M.sin((M.TAU * 3.0 * t) / D + i)
		var e := light_at(x, y, sh)
		if e < 0.12:
			continue
		var big := front and RNG.rand(S, i, 9) < 0.5
		var k := minf(1.0, e)
		q.px(x, y, C.WHITE if k > 0.6 else (c5 if k > 0.3 else c4))
		if big and k > 0.5:
			q.px(x + 1.0, y, c4)
			q.px(x, y + 1.0, c4)
		q.glow(x, y, 6.0 if big else 4.0, c4, 0.4 * k)
