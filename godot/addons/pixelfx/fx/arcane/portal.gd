extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Portal",
	desc = "An upright rift: fibrous spiral arms wind down into the dark, a lit rim wobbles, motes and streaks are pulled in, the floor glows.",
	tags = ["arcane", "portal", "rift", "teleport", "magic", "ground", "loop"],
	size = Vector2i(152, 116),
	origin = Vector2i(76, 106),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		width = 17,
		height = 29,
		seed = 4,
	},
}

const D := 2.4

static func _wrap_pi(a: float) -> float:
	return a - M.TAU * floor((a + PI) / M.TAU)

static var CACHE := {}

static func _grid(px: int, py: int, seed) -> PackedFloat64Array:
	var key := "%d:%d:%s" % [px, py, seed]
	var hit: PackedFloat64Array = CACHE.get(key, PackedFloat64Array())
	if not hit.is_empty():
		return hit
	var g := PackedFloat64Array()
	g.resize(px * py)
	for my in py:
		var o := my * px
		for mx in px:
			g[o + mx] = RNG.rand(float(mx), float(my), seed)
	CACHE[key] = g
	return g

static func setup(t: float, o: Dictionary) -> Dictionary:
	var F: Array = C.fit(o.palette, 8)
	var rx: float = o.width
	var ry: float = o.height
	var ph := t / D
	var S: int = o.seed
	var CY := -(ry + 5.0)
	var gN := _grid(10, 4, S)
	var ny := ph * 4.0
	var jny := floorf(ny)
	var fny := ny - jny
	var uny := fny * fny * (3.0 - 2.0 * fny)
	var on0 := int(fposmod(jny, 4.0)) * 10
	var on1 := int(fposmod(jny + 1.0, 4.0)) * 10
	var rim = func(th: float) -> float:
		var vx := (th / M.TAU) * 10.0 + ph * 10.0
		var jx := floorf(vx)
		var fx := vx - jx
		var ux := fx * fx * (3.0 - 2.0 * fx)
		var m0 := int(fposmod(jx, 10.0))
		var m1 := int(fposmod(jx + 1.0, 10.0))
		var n0 := gN[on0 + m0]
		var n1 := gN[on0 + m1]
		var n2 := gN[on1 + m0]
		var n3 := gN[on1 + m1]
		var t0 := n0 + (n1 - n0) * ux
		var t1 := n2 + (n3 - n2) * ux
		return 1.0 + 0.05 * ((t0 + (t1 - t0) * uny) * 2.0 - 1.0) + 0.018 * M.sin(th * 3.0 - ph * M.TAU * 2.0)
	var at = func(th: float, rho: float) -> Array:
		var out := maxf(0.0, rho - 1.0)
		var k := minf(1.0, rho)
		return [M.cos(th) * (k * rx + out * 21.0), minf(-1.0, CY + M.sin(th) * (k * ry + out * 16.0))]
	var spots := [ph * M.TAU * 2.0 - 0.6, ph * M.TAU * 2.0 + PI - 0.6]
	var hot = func(th: float) -> float:
		return maxf(M.exp(-M.pow(_wrap_pi(th - spots[0]), 2.0) / 0.12), 0.85 * M.exp(-M.pow(_wrap_pi(th - spots[1]), 2.0) / 0.08)) + 0.35 * maxf(0.0, M.cos(th + 2.3))
	return { C = F, rx = rx, ry = ry, ph = ph, S = S, CY = CY, rim = rim, at = at, hot = hot, spots = spots, gN = gN, on0 = on0, on1 = on1, uny = uny }

static func rift(p, s: Dictionary) -> void:
	var F: Array = s.C
	var rx: float = s.rx
	var ry: float = s.ry
	var ph: float = s.ph
	var CY: float = s.CY
	var rim: Callable = s.rim
	var hot: Callable = s.hot
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var f_i := PackedInt32Array()
			f_i.resize(F.size())
			for fi in F.size():
				f_i[fi] = int(F[fi])
			var spots: Array = s.spots
			var ly_res: int = nat.arcane_portal_rift(p.C, p.L, p._lx0, p._lx1, f_i, s.gN, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(C.WHITE), int(s.on0), int(s.on1), F.size()]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, rx, ry, ph, CY, float(s.uny), float(spots[0]), float(spots[1])]))
			if ly_res >= 0:
				var ly0 := ly_res & 0xFFFF
				var ly1 := ly_res >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	p.shade(-rx - 4, CY - ry - 4, rx + 4, CY + ry + 4, func(x: float, y: float, out) -> void:
		var u := x / rx
		var v := (y - CY) / ry
		var r := sqrt(u * u + v * v)
		if r == 0.0:
			r = 1e-6
		var th := M.atan2(v, u)
		var R0: float = rim.call(th)
		var qu := u / rx
		var qv := v / ry
		var g := sqrt(qu * qu + qv * qv) / r
		var e := (r - R0) / g
		var h: float = hot.call(th)
		if e > 2.5:
			return
		if e > 1.5:
			if h > 0.6:
				out.c = F[3]
				out.a = 0.5
			return
		if e > 0.5:
			out.c = F[4] if h > 0.5 else F[2]
			return
		if e > -0.5:
			out.c = C.WHITE if h > 0.42 else F[6]
			out.k = 0.25 + 0.4 * h
			return
		var d := r / R0
		var z := -M.log(maxf(0.02, d))
		var phi := 3.0 * th + 6.5 * z - M.TAU * 3.0 * ph
		var c1 := 0.5 + 0.5 * M.cos(phi)
		var c2 := 0.5 + 0.5 * M.cos(phi + PI + 0.6 * z)
		var lit := M.pow(d, 1.5)
		var sink := M.smooth(0.2, 0.62, d)
		var knot := M.pow(maxf(0.0, M.cos(4.0 * z - phi / 3.0 + M.TAU * 5.0 * ph)), 6.0)
		var st := M.smooth(0.4, 0.7, d) + 0.6 * M.smooth(0.8, 0.95, d)
		var crest := M.pow(c1, 16.0) * (0.6 + 5.6 * lit) * (1.0 + 0.5 * knot) * sink
		st += crest + M.pow(c1, 5.0) * 1.1 * lit
		st += M.pow(c2, 18.0) * (0.3 + 1.8 * lit) * sink
		st += M.pow(0.5 + 0.5 * M.cos(M.TAU * (z * 1.5 - ph * 2.0)), 20.0) * 1.3 * sink * (1.0 - 0.5 * c1)
		st += M.pow(0.5 + 0.5 * M.cos(3.0 * phi + 2.0 * z + 1.3), 10.0) * 1.1 * lit * sink
		st += 2.2 * M.pow(M.smooth(0.8, 1.0, d), 2.0) * (0.75 + 0.45 * h)
		out.c = LIB.tone(F, st / 7.0, x, y, 0.0, 0.65)
		if crest > 2.2:
			out.k = 0.12 + 0.05 * crest)

static func well(p, s: Dictionary) -> void:
	var F: Array = s.C
	var rx: float = s.rx
	var ry: float = s.ry
	var ph: float = s.ph
	var S: int = s.S
	var CY: float = s.CY
	var rim: Callable = s.rim
	var tt: float = ph * D
	FLY.cycle(tt, D, 18, S * 7 + 5, func(g: RNG.Rng) -> float: return g.range(1.1, 1.8), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var q := age / life
		var th := r.range(0, M.TAU) + q * 2.6
		var rho := 0.92 * (1.0 - M.ease("inQuad", q) * 0.9)
		var R0: float = rim.call(th)
		var x := M.cos(th) * rho * R0 * rx
		var y := CY + M.sin(th) * rho * R0 * ry
		var idx := r.int_r(14, 22)
		var tw := M.sin(ph * M.TAU * idx + r.range(0, M.TAU))
		var a := minf(1.0, q * 6.0) * (1.0 if rho > 0.25 else rho / 0.25)
		if tw > -0.3:
			p.dot(x, y, C.WHITE if rho > 0.6 and tw > 0.6 else (F[6] if rho > 0.45 else F[5]), a))

static func orbit(p, s: Dictionary) -> void:
	var F: Array = s.C
	var rx: float = s.rx
	var ry: float = s.ry
	var ph: float = s.ph
	var S: int = s.S
	var CY: float = s.CY
	for i in 7:
		var k := fmod(ph * 2.0 + i / 7.0, 1.0)
		var th := fmod(i * 2.39 + S, M.TAU) + ph * M.TAU * 2.0 + k * 2.5
		var rho := 1.2 + 0.35 * fmod(i * 0.618, 1.0) - 0.3 * M.ease("inQuad", k)
		var x := M.cos(th) * rho * rx
		var y := CY + M.sin(th) * rho * ry
		var a := minf(1.0, M.sin(k * PI) * 2.2)
		LIB.mote(p, x, y, -M.sin(th) * rx * 10.0, M.cos(th) * ry * 10.0, F[6] if i % 3 else C.WHITE, 0.6, a, 0.3)

static func infall(p, s: Dictionary) -> void:
	var F: Array = s.C
	var ph: float = s.ph
	var S: int = s.S
	var rim: Callable = s.rim
	var at: Callable = s.at
	var tt: float = ph * D
	FLY.cycle(tt, D, 60, S * 7 + 1, func(g: RNG.Rng) -> float: return g.range(0.3, 0.5), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var a0 := r.range(0, M.TAU)
		var d0 := r.range(1.8, 3)
		var spin := r.range(0.8, 1.8) * (1.0 if r.chance(0.8) else 0.35)
		var size := r.range(0.8, 1.5)
		var hue := r.next()
		var q := age / life
		var rho := d0 * (1.0 - M.pow(q, 1.4))
		var pa: Array = at.call(a0 + spin * q * q, rho)
		var q2 := minf(1.0, q + 0.015)
		var pb: Array = at.call(a0 + spin * q2 * q2, d0 * (1.0 - M.pow(q2, 1.4)))
		var vx: float = (pb[0] - pa[0]) / (0.015 * life)
		var vy: float = (pb[1] - pa[1]) / (0.015 * life)
		var R0: float = rim.call(a0 + spin * q * q)
		var fade := minf(1.0, q * 5.0)
		if rho > R0 + 0.06:
			var col: int = C.WHITE if hue < 0.25 else (F[6] if hue < 0.55 else (F[5] if hue < 0.8 else F[4]))
			LIB.mote(p, pa[0], pa[1], vx, vy, col, size if hue < 0.8 else size * 1.4, fade, 0.4 if hue < 0.8 else 0.15)
		elif rho > 0.3:
			p.dot(pa[0], pa[1], F[6] if rho > 0.65 else F[5], rho))
	FLY.cycle(tt, D, 12, S * 7 + 2, func(g: RNG.Rng) -> float: return g.range(0.36, 0.5), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var a0 := r.range(0, M.TAU)
		var d0 := r.range(2.3, 3)
		var spin := r.range(0.2, 0.5)
		var qc := sqrt(1.0 - 1.05 / d0)
		var q := age / life
		if q < qc:
			var pa: Array = at.call(a0 + spin * q * q, d0 * (1.0 - q * q))
			var q2 := q + 0.015
			var pb: Array = at.call(a0 + spin * q2 * q2, d0 * (1.0 - q2 * q2))
			LIB.streak(p, pa[0], pa[1], (pb[0] - pa[0]) / (0.015 * life), (pb[1] - pa[1]) / (0.015 * life), F[6], minf(1.0, q * 5.0))
		else:
			var k := 1.0 - (q - qc) / (1.0 - qc)
			var pa: Array = at.call(a0 + spin * qc * qc, d0 * (1.0 - qc * qc))
			if k > 0.55:
				p.px(pa[0], pa[1], C.WHITE)
			p.glow(pa[0], pa[1], 7.0, F[6], 0.6 * k * k))

static func skaters(p, s: Dictionary) -> void:
	var F: Array = s.C
	var ph: float = s.ph
	var S: int = s.S
	var CY: float = s.CY
	var ry: float = s.ry
	var tt: float = ph * D
	var foot := CY + ry
	FLY.cycle(tt, D, 14, S * 7 + 3, func(g: RNG.Rng) -> float: return g.range(0.7, 1.1), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var side := r.sign_r()
		var x0 := side * r.range(22, 50)
		var y0 := -1.0 - r.range(0, 1.5)
		var q := age / life
		var e := M.ease("inCubic", q)
		var x := x0 * (1.0 - e)
		var y := y0 + (foot + 2.0) * M.smooth(0.55, 1.0, q)
		var xb := x0 * (1.0 - M.ease("inCubic", maxf(0.0, q - 0.04)))
		var yb := y0 + (foot + 2.0) * M.smooth(0.55, 1.0, q - 0.04)
		var big := r.chance(0.3)
		LIB.mote(p, x, y, (x - xb) * 25.0, (y - yb) * 25.0, F[6] if big else F[5], 0.9 if big else 0.6, minf(1.0, q * 4.0) * (1.0 - M.smooth(0.85, 1.0, q)), 0.3))

static func _floor_glow(p, s: Dictionary) -> void:
	var F: Array = s.C
	var ph: float = s.ph
	var pulse := 0.85 + 0.15 * M.sin(ph * M.TAU * 2.0)
	for x in range(-36, 37):
		var u := absf(x + 0.5) / 36.0
		var a := (1.0 if u < 0.55 else 1.0 - (u - 0.55) / 0.45) * (0.8 + 0.2 * pulse)
		p.dot(x, 0, C.WHITE if u < 0.2 else (F[6] if u < 0.5 else F[5]), a)
		if u < 0.3:
			p.dot(x, 1, F[5] if u < 0.15 else F[4], 1.0 if u < 0.15 else 0.5)

static func draw_back(p, t: float, o: Dictionary) -> void:
	_floor_glow(p, setup(t, o))

static func draw(p, t: float, o: Dictionary) -> void:
	var s := setup(t, o)
	var F: Array = s.C
	var CY: float = s.CY
	var rx: float = s.rx
	var ry: float = s.ry
	var ph: float = s.ph
	var rim: Callable = s.rim
	var spots: Array = s.spots
	var pulse := 0.85 + 0.15 * M.sin(ph * M.TAU * 2.0)
	rift(p, s)
	well(p, s)
	orbit(p, s)
	infall(p, s)
	skaters(p, s)
	p.glow(0, CY, ry * 5.0, F[4], 0.17 * pulse)
	p.glow(0, CY, ry * 2.6, F[4], 0.1 * pulse)
	for i in 16:
		var th := (float(i) / 16.0) * M.TAU
		var R0: float = rim.call(th) * 1.08
		p.glow(M.cos(th) * R0 * rx, CY + M.sin(th) * R0 * ry, 15.0, F[4], 0.15 * pulse)
	for th in spots:
		p.glow(M.cos(th) * rim.call(th) * rx, CY + M.sin(th) * rim.call(th) * ry, 16.0, F[6], 0.42)
	for i in range(-3, 4):
		p.glow(i * 7, -1, 16.0, F[5], 0.12 * pulse)
