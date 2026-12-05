const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Laser grid",
	desc = "Security lasers between two steel posts: red beams slide and scissor across, dust and haze light up only where they cut through, and the floor sweepers scorch and spark.",
	tags = ["scifi", "laser", "security", "trap", "hazard", "beam", "ground", "loop"],
	size = Vector2i(128, 84),
	origin = Vector2i(64, 76),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1a0408", "#4a0a12", "#8a1020", "#d01c2a", "#ff4a4a", "#ff9a90", "#ffe4e0", "#ffffff"],
		metal = ["#0e0d14", "#1e1c27", "#312e3e", "#4b4759", "#6f6a82", "#9d98b0"],
		seed = 31,
	},
}

const D := 3.0
const PX := 48.0
const TOP := -64.0
const IN := 44.0
const SLIDE := [[-14.0, 8.0, 1.0, 0.0], [-31.0, 12.0, 2.0, 1.3], [-48.0, 9.0, 1.0, 3.6]]

static var _cache := {}

static var _nz := {}

static func _grid(px: int, iy0: int, iy1: int, seed) -> PackedFloat64Array:
	var key := "%d:%d:%d:%s" % [px, iy0, iy1, seed]
	var hit: PackedFloat64Array = _nz.get(key, PackedFloat64Array())
	if not hit.is_empty():
		return hit
	var g := PackedFloat64Array()
	g.resize(px * (iy1 - iy0 + 1))
	for iy in range(iy0, iy1 + 1):
		var o := (iy - iy0) * px
		for mx in px:
			g[o + mx] = RNG.rand(float(mx), float(iy), seed)
	_nz[key] = g
	return g

static func _tile(g: PackedFloat64Array, px: int, iy0: int, x: float, y: float) -> float:
	var ix := floorf(x)
	var fx := x - ix
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var iy := floorf(y)
	var fy := y - iy
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var o := (int(iy) - iy0) * px
	var m0 := int(fposmod(ix, float(px)))
	var m1 := int(fposmod(ix + 1.0, float(px)))
	var a := g[o + m0]
	var b := g[o + m1]
	var c := g[o + px + m0]
	var d := g[o + px + m1]
	var l0 := a + (b - a) * ux
	var l1 := c + (d - c) * ux
	return (l0 + (l1 - l0) * uy) * 2.0 - 1.0

static func sweep_x(t: float, s: int) -> float:
	return s * (34.0 - 68.0 * (0.5 - 0.5 * M.cos(M.TAU * (t / D) + (0.0 if s > 0 else 1.9))))

static func slide_y(t: float, b: Array) -> float:
	return b[0] + b[1] * M.sin(M.TAU * b[2] * (t / D) + b[3])

static func beams(t: float) -> Array:
	var out := []
	for b in SLIDE:
		var y: float = slide_y(t, b)
		out.append([-IN, y, IN, y])
	for s in [-1, 1]:
		out.append([s * IN, TOP + 6.0, sweep_x(t, s), 0.0])
	return out

static func laser(p, b: Array, PAL: Array, t: float, seed) -> void:
	var x0: float = b[0]
	var y0: float = b[1]
	var x1: float = b[2]
	var y1: float = b[3]
	var steep: bool = absf(y1 - y0) > absf(x1 - x0)
	var ox := 1 if steep else 0
	var oy := 0 if steep else 1
	for s in [-1, 1]:
		p.line(x0 + s * ox, y0 + s * oy, x1 + s * ox, y1 + s * oy, PAL[4] if s < 0 else PAL[3])
	p.line(x0, y0, x1, y1, func(u: float, _v: float) -> int: return PAL[6] if LIB.jmod(u * 5.0 - t * 3.0, 1.0) < 0.12 else C.WHITE)
	var L: float = sqrt(M.pow(x1 - x0, 2.0) + M.pow(y1 - y0, 2.0))
	var g0 := _grid(4, -6, 1, seed)
	var g1 := _grid(8, -12, 1, seed + 101)
	var g2 := _grid(16, -24, 1, seed + 202)
	var st := (t / D) * 4.0
	var d := 0.0
	while d <= L:
		var x: float = M.lerp(x0, x1, d / L)
		var y: float = M.lerp(y0, y1, d / L)
		var xb := x / 14.0 + st
		var yb := y / 10.0
		var s0 := 0.0
		s0 += _tile(g0, 4, -6, xb, yb) * 0.5
		s0 += _tile(g1, 8, -12, xb * 2.0, yb * 2.0) * 0.25
		s0 += _tile(g2, 16, -24, xb * 4.0, yb * 4.0) * 0.125
		var h: float = 0.5 + 0.5 * (s0 / 0.875)
		p.glow(x, y, 6.0 + 4.0 * h, PAL[3], 0.14 + 0.3 * h * h)
		d += 5.0

static func cross(a: Array, b: Array) -> Variant:
	var x1: float = a[0]
	var y1: float = a[1]
	var x2: float = a[2]
	var y2: float = a[3]
	var x3: float = b[0]
	var y3: float = b[1]
	var x4: float = b[2]
	var y4: float = b[3]
	var d: float = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
	if absf(d) < 1e-6:
		return null
	var u: float = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / d
	var v: float = -((x1 - x2) * (y1 - y3) - (y1 - y2) * (x1 - x3)) / d
	if u >= 0.0 and u <= 1.0 and v >= 0.0 and v <= 1.0:
		return [x1 + u * (x2 - x1), y1 + u * (y2 - y1)]
	return null

static func near(b: Array, x: float, y: float) -> float:
	var dx: float = b[2] - b[0]
	var dy: float = b[3] - b[1]
	var u: float = M.clamp(((x - b[0]) * dx + (y - b[1]) * dy) / (dx * dx + dy * dy))
	var ex: float = b[0] + dx * u - x
	var ey: float = b[1] + dy * u - y
	return sqrt(ex * ex + ey * ey)

static func post(p, s: int, H: Array, PAL: Array, t: float) -> void:
	var x0: float = s * PX - 4.0
	var B := []
	for b in SLIDE:
		B.append(slide_y(t, b))
	for y in range(int(TOP) + 4, 0):
		var glint := 0.0
		for by in B:
			glint = maxf(glint, M.exp(-M.pow((y - by) / 2.5, 2.0)))
		for i in 8:
			var x := x0 + i
			var inner: bool = i >= 6 if s < 0 else i <= 1
			var c: int = H[0] if i == 0 or i == 7 else (H[4] if i == 1 else (H[3] if i == 2 else (H[1] if i == 4 else (H[2] if i == 6 else H[3]))))
			if inner and i != 0 and i != 7 and glint > 0.35:
				c = PAL[5] if glint > 0.75 else PAL[3]
			p.px(x, y, c)
	var y2 := int(TOP) + 12
	while y2 < -4:
		p.px(x0 + 3.0, y2, H[5])
		y2 += 9
	for y in range(int(TOP), int(TOP) + 10):
		for i in range(-1, 9):
			p.px(x0 + i, y, H[0] if i == -1 or i == 8 or y == int(TOP) or y == int(TOP) + 9 else (H[5] if y == int(TOP) + 1 else (H[4] if i < 3 else H[2])))
	p.px(s * IN, TOP + 6.0, C.WHITE)
	p.px(s * IN, TOP + 5.0, PAL[5])
	p.px(s * IN, TOP + 7.0, PAL[4])
	for i in range(-3, 11):
		p.px(x0 + i, -2, H[0] if i == -3 or i == 10 else H[4])
		p.px(x0 + i, -1, H[0] if i == -3 or i == 10 else H[2])
		p.px(x0 + i, 0, H[1])
	for by in B:
		var y := int(M.jround(by))
		for j in range(-2, 3):
			for i in 4:
				p.px((x0 + 5.0 + i) if s < 0 else (x0 - 1.0 + i), y + j, H[0] if absi(j) == 2 or i == (3 if s < 0 else 0) else (H[5] if j < 0 else H[3]))
		p.px(s * IN, y, C.WHITE)
		p.glow(s * IN, y, 7, PAL[4], 0.55)
	p.glow(s * IN, TOP + 6.0, 8, PAL[4], 0.55)

static func ghosts(o: Dictionary, PAL: Array):
	var key := "%s:%s" % [o.seed, str(o.palette)]
	if _cache.has(key):
		return _cache[key]
	var rn = RNG.Rng.new(o.seed)
	var gh = LIB.Ghosts.new(D, { ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[4], PAL[3]], box = [-62, -80, 62, 7] })
	for i in 36:
		var tb: float = (i / 36.0) * D + rn.range(0, 0.05)
		var s := 1 if i % 2 != 0 else -1
		var x: float = sweep_x(tb, s)
		var diff: float = sweep_x(tb + 0.02, s) - x
		var dir: float = signf(diff) if diff != 0.0 else 1.0
		var a: float = -PI / 2.0 - dir * rn.range(0.2, 1.1)
		gh.add(tb, SIM.P.SPARK, x, -1, M.cos(a) * rn.range(50, 140), M.sin(a) * rn.range(50, 140), rn.range(0.2, 0.45))
		if i % 4 == 0:
			gh.add(tb, SIM.P.SMOKE, x, -2, rn.range(-4, 4), -rn.range(6, 14), rn.range(0.8, 1.2), C.hex("#3a2a30"), rn.range(1.6, 2.4))
	_cache[key] = gh
	return gh

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var H: Array = C.fit(o.metal, 6)
	var B: Array = beams(t)
	var S = o.seed
	for s in [-1, 1]:
		for k in 14:
			var ago: float = k * 0.025
			var x: float = sweep_x(t - ago, s)
			var c: int = C.WHITE if k < 2 else (PAL[6] if k < 5 else (PAL[4] if k < 9 else PAL[3]))
			p.dot(x, 0, c, 1.0 - k / 14.0)
			p.dot(x, 1, PAL[3], 0.6 - k / 24.0)
	var gx := -40.0
	while gx <= 40.0:
		p.glow(gx, -2, 20, PAL[3], 0.12)
		gx += 20.0
	var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
	var nat = p._get_nat() if direct else null
	if nat != null:
		var bf := PackedFloat64Array()
		bf.resize(20)
		for bi in 5:
			var bm: Array = B[bi]
			bf[bi * 4] = float(bm[0])
			bf[bi * 4 + 1] = float(bm[1])
			bf[bi * 4 + 2] = float(bm[2])
			bf[bi * 4 + 3] = float(bm[3])
		var sp: int = nat.khss_scifi_laser_grid(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(PAL), PackedInt32Array(H), bf, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, PX, TOP, IN]))
		if sp >= 0:
			var ly0 := sp & 0xFFFF
			var ly1 := sp >> 16
			if ly0 < p.frame.light_y0:
				p.frame.light_y0 = ly0
			if ly1 > p.frame.light_y1:
				p.frame.light_y1 = ly1
			p.frame.has_light = true
	else:
		var ph: float = t / D
		var ph3: float = ph * 3.0
		var sin_ph: float = 0.4 * sin(M.TAU * ph)
		var gA: PackedFloat64Array = _grid(3, -9, 1, S + 7)
		var gB: PackedFloat64Array = _grid(6, -18, 1, S + 108)
		var by0: float = B[0][1]
		var by1: float = B[1][1]
		var by2: float = B[2][1]
		var b3x0: float = B[3][0]
		var b3y0: float = B[3][1]
		var b3dx: float = B[3][2] - b3x0
		var b3dy: float = B[3][3] - b3y0
		var b3inv: float = 1.0 / (b3dx * b3dx + b3dy * b3dy)
		var b4x0: float = B[4][0]
		var b4y0: float = B[4][1]
		var b4dx: float = B[4][2] - b4x0
		var b4dy: float = B[4][3] - b4y0
		var b4inv: float = 1.0 / (b4dx * b4dx + b4dy * b4dy)
		var c1: int = PAL[1]
		var c3: int = PAL[3]
		var c4: int = PAL[4]
		var cbuf: PackedInt32Array = p.C
		var pw: int = p.w
		var ph_h: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var fd: float = p.fade
		var x_start := int(-IN) + 1
		var x_end := int(IN)
		for y in range(-60, 0):
			var py: float = y + 0.5
			var dh: float = absf(py - by0)
			var dh1: float = absf(py - by1)
			if dh1 < dh:
				dh = dh1
			var dh2: float = absf(py - by2)
			if dh2 < dh:
				dh = dh2
			var low: float = 0.35 + 0.65 * clampf((y + 60.0) / 50.0, 0.0, 1.0)
			var vy := py / 7.0 + sin_ph
			var ly := floorf(vy)
			var fy := vy - ly
			var uy := fy * fy * (3.0 - 2.0 * fy)
			var ry := (int(ly) + 9) * 3
			var vy2 := vy * 2.0
			var ly2 := floorf(vy2)
			var fy2 := vy2 - ly2
			var uy2 := fy2 * fy2 * (3.0 - 2.0 * fy2)
			var ry2 := (int(ly2) + 18) * 6
			var b3py: float = (py - b3y0) * b3dy
			var b4py: float = (py - b4y0) * b4dy
			var ry_s: int = int(floor(pty + float(y) + 0.5)) - poy
			var ok_y: bool = direct and ry_s >= 0 and ry_s < ph_h
			var rbase: int = ry_s * pw
			for x in range(x_start, x_end):
				var px: float = x + 0.5
				var d: float = dh
				var u3: float = clampf(((px - b3x0) * b3dx + b3py) * b3inv, 0.0, 1.0)
				var e3x: float = b3x0 + b3dx * u3 - px
				var e3y: float = b3y0 + b3dy * u3 - py
				var d3: float = sqrt(e3x * e3x + e3y * e3y)
				if d3 < d:
					d = d3
				var u4: float = clampf(((px - b4x0) * b4dx + b4py) * b4inv, 0.0, 1.0)
				var e4x: float = b4x0 + b4dx * u4 - px
				var e4y: float = b4y0 + b4dy * u4 - py
				var d4: float = sqrt(e4x * e4x + e4y * e4y)
				if d4 < d:
					d = d4
				if d > 11.0:
					continue
				var vx := px / 18.0 + ph3
				var lx := int(floor(vx))
				var fx := vx - float(lx)
				var ux := fx * fx * (3.0 - 2.0 * fx)
				var mx0 := ((lx % 3) + 3) % 3
				var mx1 := (((lx + 1) % 3) + 3) % 3
				var p00 := gA[ry + mx0]
				var p01 := gA[ry + mx1]
				var p10 := gA[ry + 3 + mx0]
				var p11 := gA[ry + 3 + mx1]
				var w0 := p00 + (p01 - p00) * ux
				var w1 := p10 + (p11 - p10) * ux
				var n0 := (w0 + (w1 - w0) * uy) * 2.0 - 1.0
				var vx2 := vx * 2.0
				var lx2 := int(floor(vx2))
				var fx2 := vx2 - float(lx2)
				var ux2 := fx2 * fx2 * (3.0 - 2.0 * fx2)
				var qx0 := ((lx2 % 6) + 6) % 6
				var qx1 := (((lx2 + 1) % 6) + 6) % 6
				var q00 := gB[ry2 + qx0]
				var q01 := gB[ry2 + qx1]
				var q10 := gB[ry2 + 6 + qx0]
				var q11 := gB[ry2 + 6 + qx1]
				var z0 := q00 + (q01 - q00) * ux2
				var z1 := q10 + (q11 - q10) * ux2
				var n1 := (z0 + (z1 - z0) * uy2) * 2.0 - 1.0
				var n: float = 0.5 + 0.5 * ((n0 * 0.5 + n1 * 0.25) / 0.75)
				var dens: float = clampf((n - 0.42) * 2.2, 0.0, 1.0) * low
				if dens <= 0.02:
					continue
				var lit: float = exp(-d / 4.5)
				var bc: int = c4 if lit > 0.5 else (c3 if lit > 0.15 else c1)
				if direct:
					if ok_y:
						var ba: float = (dens * 0.8 * lit) * fd
						if ba > 0.004:
							var rx_s: int = int(floor(ptx + (float(x) + 0.5) * pfx)) - pox
							if rx_s >= 0 and rx_s < pw:
								var idx: int = rbase + rx_s
								var dd: int = cbuf[idx]
								if dd == 0:
									cbuf[idx] = ((int(ba * 255.0) & 255) << 24) | (bc & 0xFFFFFF)
								else:
									var da: float = float((dd >> 24) & 255) / 255.0
									var oa: float = ba + da * (1.0 - ba)
									var kb: float = ba / oa
									var ik: float = 1.0 - kb
									var cr: int = int(float((bc >> 16) & 255) * kb + float((dd >> 16) & 255) * ik) & 255
									var cg: int = int(float((bc >> 8) & 255) * kb + float((dd >> 8) & 255) * ik) & 255
									var cb: int = int(float(bc & 255) * kb + float(dd & 255) * ik) & 255
									cbuf[idx] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
				else:
					p.blend(px, py, bc, dens * 0.8 * lit)
		for s in [-1, 1]:
			post(p, s, H, PAL, t)
		for b in B:
			laser(p, b, PAL, t, S)
		for i in 90:
			var x: float = (RNG.rand(S, i) * 2.0 - 1.0) * (IN - 3.0) + 4.0 * M.sin(M.TAU * (t / D) + i)
			var y: float = -2.0 - RNG.rand(S, i, 1) * 62.0 + 3.0 * M.sin(M.TAU * 2.0 * (t / D) + i * 1.7)
			var d := 9.0
			for b in B:
				d = minf(d, near(b, x, y))
			if d < 1.6:
				p.px(x, y, C.WHITE if d < 0.9 else PAL[6])
				p.glow(x, y, 3, PAL[5], 0.45)
	for i in B.size():
		for j in range(i + 1, B.size()):
			var c: Variant = cross(B[i], B[j])
			if c == null:
				continue
			p.glow(c[0], c[1], 9, PAL[5], 0.4)
			SIM.sparkle(p, c[0], c[1], 2, PAL[6], PAL[5], 0.3)
	for s in [-1, 1]:
		var x: float = sweep_x(t, s)
		p.px(x, -1, C.WHITE)
		p.px(x - 1.0, 0, PAL[6])
		p.px(x + 1.0, 0, PAL[6])
		p.glow(x, -1, 10, PAL[4], 0.55)
		p.glow(x, -1, 4, C.WHITE, 0.35)
	ghosts(o, PAL).at(t).draw(p)
