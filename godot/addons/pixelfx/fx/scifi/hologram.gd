const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Hologram",
	desc = "A floor projector throws a cone of light holding a turning wireframe model: scanlines roll through it, a data ring circles it, and it flickers, tears and jitters.",
	tags = ["scifi", "hologram", "projector", "wireframe", "display", "glitch", "ground", "loop"],
	size = Vector2i(112, 104),
	origin = Vector2i(56, 92),
	duration = 4.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#050c1e", "#0a1f48", "#123b80", "#1d64b8", "#2e98e8", "#6cd0ff", "#c8f0ff", "#ffffff"],
		metal = ["#0e0d14", "#1e1c27", "#312e3e", "#4b4759", "#6f6a82", "#9d98b0"],
		split = "#ff4fd8",
		seed = 21,
	},
}

const D := 4.0
const OY := -50.0
const RAD := 16.0
const LENS := -6.0
const GLITCHES := [[0.92, 0.12, 1.0], [2.55, 0.2, 1.4], [3.42, 0.06, 0.7]]

static var VERTS: Array = []
static var FACES: Array = []
static var EDGES: Array = []

static func _static_init() -> void:
	var vs := [[0.0, 1.45, 0.0], [0.0, -1.45, 0.0]]
	for i in 6:
		vs.append([M.cos((i / 6.0) * M.TAU) * 0.9, 0.12, M.sin((i / 6.0) * M.TAU) * 0.9])
	VERTS = vs
	for i in 6:
		FACES.append([0, 2 + i, 2 + (i + 1) % 6])
		FACES.append([1, 2 + (i + 1) % 6, 2 + i])
		EDGES.append([0, 2 + i])
		EDGES.append([1, 2 + i])
		EDGES.append([2 + i, 2 + (i + 1) % 6])

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var H: Array = C.fit(o.metal, 6)
	var SPLIT: int = C.hex(o.split)
	var S = o.seed
	var ph: float = t / D
	var frame := int(floor(t * 30.0))
	var gl := 0.0
	for g in GLITCHES:
		if t >= g[0] and t < g[0] + g[1]:
			gl = maxf(gl, g[2])
	var flick := gl > 0.0 and RNG.rand(S, frame) < 0.5
	var cx := 0.0
	if gl > 0.0:
		cx = (-2.0 if RNG.rand(S, frame, 2) < 0.5 else 2.0) * gl
	var cy: float = OY + 1.5 * M.sin(M.TAU * ph * 2.0)
	var tears := []
	if gl > 0.0:
		for i in 2:
			tears.append([int(floor(cy - RAD + RNG.rand(S, frame, i) * RAD * 2.0)), 2 + int(floor(RNG.rand(S, frame, i, 1.0) * 4.0)), M.jround((RNG.rand(S, frame, i, 2.0) - 0.5) * 10.0 * gl)])
	var tear_at := func(y: float) -> float:
		for tr in tears:
			if y >= tr[0] and y < tr[0] + tr[1]:
				return tr[2]
		return 0.0
	var put := func(x: float, y: float, c: int, a := 1.0) -> void:
		var yy := int(floor(y))
		if flick and (yy & 1) != 0:
			return
		var dx: float = tear_at.call(yy)
		if dx != 0.0:
			p.dot(x + dx, y, SPLIT, a * 0.8)
			p.dot(x + dx + signf(dx), y, c, a)
			return
		p.dot(x, y, c, a)
	var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
	var nat = p._get_nat() if direct else null
	var pal_p := PackedInt32Array(PAL) if nat != null else PackedInt32Array()
	var h_p := PackedInt32Array(H) if nat != null else PackedInt32Array()
	var tears_f := PackedFloat64Array()
	if nat != null:
		tears_f.resize(maxi(1, tears.size()) * 3)
		for ti in tears.size():
			tears_f[ti * 3] = float(tears[ti][0])
			tears_f[ti * 3 + 1] = float(tears[ti][1])
			tears_f[ti * 3 + 2] = float(tears[ti][2])
	var top_y: float = cy + RAD * 1.3
	if nat != null:
		nat.khss_scifi_hologram(p.C, pal_p, h_p, PackedFloat64Array([0.0]), tears_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 1 if flick else 0, tears.size(), 0, SPLIT]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, LENS, RAD, top_y]))
		for i in 4:
			var kk := 0.5 + 0.5 * M.cos(M.TAU * (2.0 * ph - i / 4.0))
			p.px(-9 + i * 6, -2, PAL[6] if kk > 0.7 else PAL[3])
	else:
		p.shade(-16, -8, 16, 2, func(x: float, y: float, out) -> void:
			var u := M.pow(x / 15.0, 2.0) + M.pow((y + 5.0) / 3.0, 2.0)
			var top: bool = u <= 1.0
			var side: bool = absf(x) <= 15.0 and y > -5.0 and y <= 0.0
			if not top and not side:
				return
			if top:
				out.c = H[0] if u > 0.8 else (H[5] if y < -6.0 else H[3])
			else:
				out.c = H[0] if absf(x) > 14.0 or y == 0.0 else (H[4] if y == -4.0 else (H[3] if x < -6.0 else (H[1] if x > 6.0 else H[2])))
		)
		p.ellipse(0, LENS + 0.5, 5.5, 1.6, func(d: float, _ang: float) -> int:
			return C.WHITE if d < 0.4 else (PAL[6] if d < 0.8 else PAL[4]))
		for i in 4:
			var kk := 0.5 + 0.5 * M.cos(M.TAU * (2.0 * ph - i / 4.0))
			p.px(-9 + i * 6, -2, PAL[6] if kk > 0.7 else PAL[3])
		for y in range(int(ceil(top_y)), int(LENS)):
			var v: float = (y - LENS) / (top_y - LENS)
			var w: float = M.lerp(4.0, RAD + 4.0, v)
			var line_on: bool = LIB.jmod(y + t * 24.0, 5.0) < 1.0
			for x in range(int(floor(-w)), int(ceil(w)) + 1):
				var q: float = absf(x + 0.5) / w
				if q > 1.0:
					continue
				if q > 1.0 - 1.0 / w:
					put.call(x, y, PAL[5] if v < 0.5 else PAL[4])
				else:
					p.blend(x + 0.5, y + 0.5, PAL[5] if line_on else PAL[4], (0.05 + 0.12 * (1.0 - v)) * (1.0 - 0.6 * q * q) + (0.06 if line_on else 0.0))
	p.glow(0, LENS, 12, PAL[5], 0.6)
	for i in 56:
		var a := (i / 56.0) * M.TAU - ph * M.TAU
		var x: float = M.cos(a) * (RAD + 4.0)
		var y: float = top_y + M.sin(a) * 3.0
		if i % 7 < 5:
			put.call(x, y, PAL[6] if M.sin(a) > 0.0 else PAL[4], 1.0 if M.sin(a) > 0.0 else 0.7)
	p.glow_line(-RAD - 4.0, top_y, RAD + 4.0, top_y, 4.0, PAL[4], 0.2)
	FLY.cycle(t, D, 18, S + 1, func(r) -> float: return r.range(0.8, 1.4), func(age: float, life: float, r, _i) -> void:
		var kk: float = age / life
		var y: float = M.lerp(LENS - 2.0, top_y, kk)
		var w: float = M.lerp(4.0, RAD + 2.0, kk)
		put.call(r.range(-0.8, 0.8) * w, y, C.WHITE if r.chance(0.3) else PAL[5], minf(1.0, (1.0 - kk) * 2.0)))
	var P3 := []
	var spin: float = M.TAU * ph
	var tilt := 0.32
	for v in VERTS:
		var x1: float = v[0] * M.cos(spin) + v[2] * M.sin(spin)
		var z1: float = -v[0] * M.sin(spin) + v[2] * M.cos(spin)
		var y2: float = v[1] * M.cos(tilt) - z1 * M.sin(tilt)
		var z2: float = v[1] * M.sin(tilt) + z1 * M.cos(tilt)
		P3.append([cx + x1 * RAD, cy - y2 * RAD, z2])
	var scan_y: float = M.lerp(cy + RAD * 1.5, cy - RAD * 1.5, fmod(ph * 2.0, 1.0) / 0.8)
	for fidx in FACES:
		var a3: Array = P3[fidx[0]]
		var b3: Array = P3[fidx[1]]
		var c3: Array = P3[fidx[2]]
		var nz: float = (b3[0] - a3[0]) * (c3[1] - a3[1]) - (b3[1] - a3[1]) * (c3[0] - a3[0])
		if nz >= 0.0:
			continue
		var shade: float = M.clamp(0.3 + 0.7 * ((a3[2] + b3[2] + c3[2]) / 3.0 + 0.5))
		p.poly([a3, b3, c3], func(_x: float, y: float) -> int:
			return PAL[6] if absf(y - scan_y) < 2.0 else (PAL[4] if shade > 0.6 else PAL[3]), func(_x: float, y: float) -> float:
			var yy := int(floor(y))
			return 1.0 if ((yy % 3 == 0 and not (flick and (yy & 1) != 0)) or absf(y - scan_y) < 1.5) else 0.0)
	var edges := []
	for e in EDGES:
		var ea: Array = P3[e[0]]
		var eb: Array = P3[e[1]]
		edges.append([ea, eb, (ea[2] + eb[2]) / 2.0])
	edges.sort_custom(func(a, b) -> bool: return a[2] < b[2])
	if nat != null:
		var ef := PackedFloat64Array()
		ef.resize(edges.size() * 5)
		for ei in edges.size():
			var e: Array = edges[ei]
			ef[ei * 5] = float(e[0][0])
			ef[ei * 5 + 1] = float(e[0][1])
			ef[ei * 5 + 2] = float(e[1][0])
			ef[ei * 5 + 3] = float(e[1][1])
			ef[ei * 5 + 4] = float(e[2])
		nat.khss_scifi_hologram(p.C, pal_p, h_p, ef, tears_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 1 if flick else 0, tears.size(), edges.size(), SPLIT]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, scan_y]))
	else:
		for e in edges:
			var a3: Array = e[0]
			var b3: Array = e[1]
			var z: float = e[2]
			var L: float = sqrt(M.pow(b3[0] - a3[0], 2.0) + M.pow(b3[1] - a3[1], 2.0))
			var d := 0.0
			while d <= L:
				var x: float = M.lerp(a3[0], b3[0], d / L)
				var y: float = M.lerp(a3[1], b3[1], d / L)
				var hot: bool = absf(y - scan_y) < 1.5
				if z < -0.15:
					put.call(x, y, PAL[5] if hot else PAL[3], 0.7)
				else:
					put.call(x, y, C.WHITE if hot else (PAL[6] if z > 0.4 else PAL[5]))
				d += 0.5
	for v in P3:
		if v[2] < -0.15:
			continue
		put.call(v[0], v[1], C.WHITE)
		p.glow(v[0], v[1], 4.0, PAL[5], 0.3)
	for i in 64:
		var a := (i / 64.0) * M.TAU + ph * M.TAU * 2.0
		var x: float = cx + M.cos(a) * (RAD + 9.0)
		var y: float = cy + 3.0 + M.sin(a) * 4.0
		if int(floor(i / 3.0)) % 3 == 2:
			continue
		put.call(x, y, (C.WHITE if i % 9 == 0 else PAL[5]) if M.sin(a) > 0.0 else PAL[3], 1.0 if M.sin(a) > 0.0 else 0.6)
	var lk := 0.5 if flick else 1.0
	p.glow(cx, cy, RAD * 2.2, PAL[4], 0.36 * lk)
	p.glow(cx, cy - RAD * 0.6, RAD, PAL[5], 0.15 * lk)
	if absf(scan_y - cy) < RAD * 1.4:
		p.glow_line(cx - RAD, scan_y, cx + RAD, scan_y, 5.0, PAL[5], 0.3 * lk)
	p.glow(0, -2, 22, PAL[4], 0.2)
