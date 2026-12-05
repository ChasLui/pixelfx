extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Waterfall",
	desc = "A river pours from a notch in a rock outcrop: a white curl, a deep sheet that splits into strands, churning foam, spray, drifting mist and rings on a dark pool.",
	tags = ["water", "waterfall", "cascade", "foam", "mist", "ambient", "loop"],
	size = Vector2i(144, 136),
	origin = Vector2i(72, 118),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		height = 92,
		width = 13,
		ledge = true,
		seed = 5,
	},
}

const D := 2.0
const SY := 0.2
const G := 760.0
const POOL := [56.0, 11.0]

static var ROCKS: Dictionary = {}

static var CACHE := {}

static func _grid(px: int, py: int, ix0: int, ix1: int, iy0: int, iy1: int, seed) -> PackedFloat64Array:
	if px != 0:
		ix0 = 0
		ix1 = px - 1
	if py != 0:
		iy0 = 0
		iy1 = py - 1
	var key := "%d:%d:%d:%d:%d:%d:%s" % [px, py, ix0, ix1, iy0, iy1, seed]
	var hit: PackedFloat64Array = CACHE.get(key, PackedFloat64Array())
	if not hit.is_empty():
		return hit
	var nx := ix1 - ix0 + 1
	var g := PackedFloat64Array()
	g.resize(nx * (iy1 - iy0 + 1))
	for iy in range(iy0, iy1 + 1):
		var o := (iy - iy0) * nx
		for ix in range(ix0, ix1 + 1):
			g[o + ix - ix0] = RNG.rand(float(ix), float(iy), seed)
	CACHE[key] = g
	return g

static func _col(n0: int, n1: int, seed) -> PackedFloat64Array:
	var key := "r:%d:%d:%s" % [n0, n1, seed]
	var hit: PackedFloat64Array = CACHE.get(key, PackedFloat64Array())
	if not hit.is_empty():
		return hit
	var g := PackedFloat64Array()
	g.resize(n1 - n0 + 1)
	for i in range(n0, n1 + 1):
		g[i - n0] = RNG.rand(i, seed)
	CACHE[key] = g
	return g

static func half_w(W: float, d: float, H: float) -> float:
	return W + 3.2 * M.pow(M.clamp(d / H), 1.6)

static func sheet(p, PAL: Array, ph: float, H: float, W: float, S: float) -> void:
	var X0 := -int(W) - 8
	var X1 := int(W) + 8
	var g0 := int(floorf(X0 * 1.618 + 0.31))
	var g1 := int(floorf(X1 * 1.618 + 0.31)) + 1
	var gD := _grid(0, 20, g0, g1, 0, 19, S)
	var nxd := g1 - g0 + 1
	var q0 := int(floorf((X0 + 0.5 + 40.0) / 3.0))
	var q1 := int(floorf((X1 + 0.5 + 40.0) / 3.0))
	var b0 := int(floorf(q0 * 2.7))
	var b1 := int(floorf(q1 * 2.7)) + 1
	var gB := _grid(0, 6, b0, b1, 0, 5, S + 1)
	var nxb := b1 - b0 + 1
	var rd := _col(X0, X1, S + 60)
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var y_start := int(-H) + 2
			if y_start < 0:
				var ny := -y_start
				var wl_a := PackedFloat64Array()
				var wr_a := PackedFloat64Array()
				var fan_a := PackedFloat64Array()
				wl_a.resize(ny)
				wr_a.resize(ny)
				fan_a.resize(ny)
				nat.water_waterfall_sheet_waves(wl_a, wr_a, fan_a, PackedInt32Array([y_start, ny, int(S)]), PackedFloat64Array([ph, H]))
				var pal_i := PackedInt32Array()
				pal_i.resize(PAL.size())
				for pi_i in PAL.size():
					pal_i[pi_i] = int(PAL[pi_i])
				nat.water_waterfall_sheet(p.C, pal_i, gD, gB, rd, wl_a, wr_a, fan_a, PackedInt32Array([p.w, p.h, p.ox, p.oy, X0, X1, g0, nxd, b0, nxb, y_start, int(C.WHITE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, ph, H, W]))
			used_nat = true
	if not used_nat:
		for y in range(int(-H) + 2, 0):
			var d := y + 0.5 + H
			var v := d / H
			var s := sqrt(d + 3.0)
			var hw0 := half_w(W, d, H)
			var split := M.smooth(0.56, 0.95, v)
			var glass := 1.0 - M.smooth(4.0, 24.0, d)
			var wl := M.tile_noise(2, s * 1.4 - ph * 12.0, 0, 12, S + 2) * (0.4 + 1.8 * v)
			var wr := M.tile_noise(11, s * 1.4 - ph * 12.0, 0, 12, S + 2) * (0.4 + 1.8 * v)
			var fan := M.tile_noise(3, s * 0.8 - ph * 4.0, 0, 4, S + 61) * 1.6 if split > 0.0 else 0.0
			var sd := s * 1.5 - ph * 20.0
			var sb := s * 0.45 - ph * 6.0
			var yd := floorf(sd)
			var fd := sd - yd
			var uyd := fd * fd * (3.0 - 2.0 * fd)
			var od0 := int(fposmod(yd, 20.0)) * nxd
			var od1 := int(fposmod(yd + 1.0, 20.0)) * nxd
			var yb := floorf(sb)
			var fb := sb - yb
			var uyb := fb * fb * (3.0 - 2.0 * fb)
			var ob0 := int(fposmod(yb, 6.0)) * nxb
			var ob1 := int(fposmod(yb + 1.0, 6.0)) * nxb
			for X in range(-int(W) - 8, int(W) + 9):
				var x := X + 0.5
				var hw := hw0 + (wl if x < 0.0 else wr)
				var ax := absf(x)
				if ax > hw:
					continue
				var e := ax / hw
				var edge := false
				if split > 0.0:
					var f := fmod(fmod((x / (1.0 + 0.22 * split) + fan + 64.0) / 5.4, 1.0) + 1.0, 1.0)
					if f > 1.0 - 0.46 * split:
						continue
					edge = f < 0.2
				var xd := X * 1.618 + 0.31
				var ixd := floorf(xd)
				var fxd := xd - ixd
				var uxd := fxd * fxd * (3.0 - 2.0 * fxd)
				var cd := int(ixd) - g0
				var dash: float = lerp(lerp(gD[od0 + cd], gD[od0 + cd + 1], uxd), lerp(gD[od1 + cd], gD[od1 + cd + 1], uxd), uyd) * 2.0 - 1.0
				if rd[X + int(W) + 8] < 0.48 and e < 0.86 and not edge:
					p.blend(x, y + 0.5, PAL[4] if dash > 0.45 else (PAL[3] if glass > 0.5 else PAL[2]), 0.7 if dash > 0.45 else 0.42 + 0.15 * v)
					continue
				var xb := floorf((x + 40.0) / 3.0) * 2.7
				var ixb := floorf(xb)
				var fxb := xb - ixb
				var uxb := fxb * fxb * (3.0 - 2.0 * fxb)
				var cb := int(ixb) - b0
				var broad: float = lerp(lerp(gB[ob0 + cb], gB[ob0 + cb + 1], uxb), lerp(gB[ob1 + cb], gB[ob1 + cb + 1], uxb), uyb) * 2.0 - 1.0
				var b := -0.34 + 0.46 * v + 0.3 * broad - glass * 0.5 + 0.35 * M.smooth(0.7, 1.0, e) * (1.0 if x < 0.0 else 0.3) - (0.12 * e if x > 0.0 else 0.0) + (0.3 if edge else 0.0)
				if dash > 0.2 - 0.22 * v:
					b += 0.36 + 0.7 * (dash - 0.2)
				if b > -0.2:
					p.px(X, y, C.WHITE if b > 0.62 else (PAL[6] if b > 0.34 else (PAL[5] if b > 0.08 else PAL[4])))
				else:
					p.blend(x, y + 0.5, PAL[3], 0.8)
	FLY.cycle(ph * D, D, 16, S + 30, 0.4, func(age: float, life: float, r, _i: int) -> void:
		var side: int = r.sign_r()
		var d0: float = r.range(14.0, H * 0.7)
		var d: float = d0 + 50.0 * age + 260.0 * age * age
		var k := age / life
		if d > H - 6.0:
			return
		var x: float = side * (half_w(W, d, H) + 1.5 + age * r.range(6.0, 16.0))
		var y := -H + d
		var ln := 2.0 + 6.0 * k
		p.line(x, y - ln, x, y, func(u: float, _v: float) -> int: return PAL[6] if u > 0.7 else PAL[4], 1.0 - k * 0.5))

static func rock_map(lumps: Array, x0: float, y0: float, w: int, hgt: int, Lx: float, Ly: float, Lz: float, S: float) -> Dictionary:
	var id := PackedInt32Array()
	id.resize(w * hgt)
	var lit := PackedFloat64Array()
	lit.resize(w * hgt)
	var nat = PX.native()
	if nat != null:
		var nl := lumps.size()
		var lf := PackedFloat64Array()
		lf.resize(nl * 4)
		for k in nl:
			var lp: Array = lumps[k]
			lf[k * 4] = float(lp[0])
			lf[k * 4 + 1] = float(lp[1])
			lf[k * 4 + 2] = float(lp[2])
			lf[k * 4 + 3] = float(lp[3])
		nat.water_waterfall_rock_map(id, lit, lf, nl, w, PackedFloat64Array([float(hgt), x0, y0, Lx, Ly, Lz, S]))
		return { id = id, lit = lit }
	id.fill(-1)
	for j in hgt:
		for i in w:
			var x := x0 + i + 0.5
			var y := y0 + j + 0.5
			var best := -1
			var z := -1e9
			var l := 0.0
			for k in lumps.size():
				var lp: Array = lumps[k]
				var nx: float = (x - lp[0]) / lp[2]
				var ny: float = (y - lp[1]) / lp[3]
				var r2: float = nx * nx + ny * ny
				if r2 >= 1.0:
					continue
				var nz: float = sqrt(1.0 - r2)
				var depth: float = nz * lp[3] + (-6.0 if k == 5 else (-3.0 if k == 2 else (-1.0 if k > 2 else 0.0)))
				if depth > z:
					z = depth
					best = k
					l = nx * Lx + ny * Ly + nz * Lz
			id[j * w + i] = best
			lit[j * w + i] = l + 0.2 * M.tile_noise(x * 0.32, y * 0.32, 0, 0, S + 70)
	return { id = id, lit = lit }

static func at(id: PackedInt32Array, w: int, hgt: int, i: int, j: int) -> int:
	return -1 if i < 0 or j < 0 or i >= w or j >= hgt else id[j * w + i]

static func outcrop(p, PAL: Array, ph: float, H: float, W: float, S: float) -> void:
	var ST := L.rock()
	var Lx := -0.55
	var Ly := -0.72
	var Lz := 0.42
	var lumps := [[-W - 11.0, -H - 4.0, 13.0, 10.0], [W + 8.0, -H - 2.0, 9.0, 7.5], [0.0, -H + 3.5, W + 3.0, 4.2], [-W - 21.0, -H + 4.0, 7.0, 5.5], [W + 15.0, -H + 4.5, 5.0, 4.0], [-2.0, -H - 5.0, W + 7.0, 6.5]]
	var x0 := -W - 29.0
	var x1 := W + 21.0
	var y0 := -H - 15.0
	var y1 := -H + 10.0
	var w := int(x1 - x0) + 1
	var hgt := int(y1 - y0) + 1
	var key := str(W) + "|" + str(H) + "|" + str(S)
	if not ROCKS.has(key):
		ROCKS[key] = rock_map(lumps, x0, y0, w, hgt, Lx, Ly, Lz, S)
	var map: Dictionary = ROCKS[key]
	var id: PackedInt32Array = map.id
	var lit: PackedFloat64Array = map.lit
	var w0 := int(floorf(x0 * 0.9)) - 1
	var w1 := int(floorf(x1 * 0.9)) + 1
	var gW := _grid(0, 8, w0, w1, 0, 7, S + 71)
	var nxw := w1 - w0 + 1
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var st_i := PackedInt32Array()
			st_i.resize(ST.size())
			for si in ST.size():
				st_i[si] = int(ST[si])
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			var lf := PackedFloat64Array()
			lf.resize(lumps.size() * 4)
			for li in lumps.size():
				var lp: Array = lumps[li]
				lf[li * 4 + 0] = float(lp[0])
				lf[li * 4 + 1] = float(lp[1])
				lf[li * 4 + 2] = float(lp[2])
				lf[li * 4 + 3] = float(lp[3])
			nat.water_waterfall_outcrop(p.C, id, lit, gW, st_i, pal_i, lf, PackedInt32Array([p.w, p.h, p.ox, p.oy, w, hgt, w0, nxw, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, ph, H, W, x0, y0]))
			return
	p.each(-W - 26.0, -H, W + 18.0, -H + 20.0, func(x: float, y: float, sx: int, sy: int) -> void:
		var k := 1.0 - sqrt(M.pow((x + 4.0) / (W + 22.0), 2.0) + M.pow((y + H) / 20.0, 2.0))
		if k > 0.0:
			p.blend_px(sx, sy, ST[0], 0.4 * minf(1.0, k * 3.0)))
	for j in hgt:
		for i in w:
			var k: int = id[j * w + i]
			var x := x0 + i
			var y := y0 + j
			if (k == 2 or k == 5 or k < 0) and y >= -H - 5.0 and y < -H + 1.0 and absf(x + 0.5) < W + 1.5:
				continue
			if k < 0:
				if at(id, w, hgt, i - 1, j) >= 0 or at(id, w, hgt, i + 1, j) >= 0 or at(id, w, hgt, i, j - 1) >= 0 or at(id, w, hgt, i, j + 1) >= 0:
					p.px(x, y, ST[0])
				continue
			var r := at(id, w, hgt, i + 1, j)
			var b := at(id, w, hgt, i, j + 1)
			if (r >= 0 and r != k and r < k) or (b >= 0 and b != k):
				p.px(x, y, ST[1])
				continue
			var l: float = lit[j * w + i]
			var wet := absf(x + 0.5) < W + 6.0 and y > -H - 9.0
			var c: int = ST[5] if l > 0.9 else (ST[4] if l > 0.64 else (ST[3] if l > 0.3 else (ST[2] if l > -0.05 else ST[1])))
			if k == 5:
				c = ST[3] if l > 0.7 else (ST[2] if l > 0.2 else ST[1])
			if at(id, w, hgt, i, j - 1) < 0 and l > 0.25:
				c = ST[5]
			if wet:
				c = ST[4] if l > 0.9 else (ST[3] if l > 0.64 else (ST[2] if l > 0.3 else ST[1]))
				if l > 0.3:
					var xw := x * 0.9
					var ixw := floorf(xw)
					var fxw := xw - ixw
					var uxw := fxw * fxw * (3.0 - 2.0 * fxw)
					var yw := y * 0.6 - ph * 8.0
					var iyw := floorf(yw)
					var fyw := yw - iyw
					var uyw := fyw * fyw * (3.0 - 2.0 * fyw)
					var ow0 := int(fposmod(iyw, 8.0)) * nxw
					var ow1 := int(fposmod(iyw + 1.0, 8.0)) * nxw
					var cw := int(ixw) - w0
					var vw: float = lerp(lerp(gW[ow0 + cw], gW[ow0 + cw + 1], uxw), lerp(gW[ow1 + cw], gW[ow1 + cw + 1], uxw), uyw) * 2.0 - 1.0
					if vw > 0.42:
						c = PAL[6] if l > 0.6 else PAL[4]
			p.px(x, y, c)
	for q in 3:
		var lp: Array = lumps[q % 2]
		var cx := floorf(lp[0] + (-0.5 if q == 2 else 0.15) * lp[2])
		var cy := floorf(lp[1] + lp[3] * (0.1 if q == 2 else -0.25))
		var ln := 3 + int(floor(RNG.rand(q, S + 74) * 4.0))
		var dx := 1 if RNG.rand(q, S + 75) < 0.5 else -1
		for n in range(0, ln + 1):
			var x: float = cx + M.jround(n * 0.6) * dx
			var y: float = cy + n
			var i := int(x - x0)
			var j := int(y - y0)
			if at(id, w, hgt, i, j) < 0 or at(id, w, hgt, i, j) > 1 or at(id, w, hgt, i, j + 1) < 0:
				break
			p.px(x, y, ST[1] if n == ln else ST[0])
			if n == 0:
				p.px(x - dx, y - 1, ST[4])
	for sx in [-W - 3.0, W + 3.0]:
		for y in range(int(-H) - 2, int(-H) + 7):
			var g := fmod(fmod(y * 0.35 - ph * 6.0, 1.0) + 1.0, 1.0)
			var i := int(floor(sx) - x0)
			var j := int(floor(y) - y0)
			if at(id, w, hgt, i, j) >= 0:
				p.px(sx, y, PAL[6] if g < 0.3 else PAL[3])

static func river(p, PAL: Array, ph: float, H: float, W: float, S: float) -> void:
	var top := -H - 6.0
	var e0 := int(floorf((-W - 2.5) * 0.3)) - 1
	var e1 := int(floorf((W + 3.5) * 0.3)) + 1
	var gB := _grid(0, 0, e0, e1, 4, 5, S + 62)
	var nxe := e1 - e0 + 1
	var f0 := int(floorf((-W - 2.5) * 0.32)) - 1
	var f1 := int(floorf((W + 3.5) * 0.32)) + 1
	var gN := _grid(0, 8, f0, f1, 0, 7, S + 3)
	var nxf := f1 - f0 + 1
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			nat.water_waterfall_river(p.C, gB, gN, pal_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, e0, nxe, f0, nxf]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, ph, H, W]))
			return
	p.shade(-W - 3.0, top, W + 3.0, -H, func(x: float, y: float, out) -> void:
		var xb := x * 0.3
		var ixb := floorf(xb)
		var fxb := xb - ixb
		var uxb := fxb * fxb * (3.0 - 2.0 * fxb)
		var cb := int(ixb) - e0
		var back: float = top + 1.5 + (lerp(lerp(gB[cb], gB[cb + 1], uxb), lerp(gB[nxe + cb], gB[nxe + cb + 1], uxb), 0.0) * 2.0 - 1.0) * 1.5
		var v := (y - back) / (-H - back)
		var hw := W + 2.0 - (1.0 - v) * 3.0
		if y < back or absf(x) > hw:
			return
		var yn := (y - top) * 0.7 - ph * 8.0
		var iyn := floorf(yn)
		var fyn := yn - iyn
		var uyn := fyn * fyn * (3.0 - 2.0 * fyn)
		var on0 := int(fposmod(iyn, 8.0)) * nxf
		var on1 := int(fposmod(iyn + 1.0, 8.0)) * nxf
		var xn := x * 0.32
		var ixn := floorf(xn)
		var fxn := xn - ixn
		var uxn := fxn * fxn * (3.0 - 2.0 * fxn)
		var cn := int(ixn) - f0
		var n: float = lerp(lerp(gN[on0 + cn], gN[on0 + cn + 1], uxn), lerp(gN[on1 + cn], gN[on1 + cn + 1], uxn), uyn) * 2.0 - 1.0
		out.c = PAL[6] if n > 0.66 else (PAL[5] if n > 0.4 else (PAL[3] if v < 0.5 else PAL[4])))

static func curl(p, PAL: Array, ph: float, H: float, W: float, S: float) -> void:
	var c0 := int(floorf(-int(W) * 0.45)) - 1
	var c1 := int(floorf(int(W) * 0.45)) + 1
	var gC := _grid(0, 4, c0, c1, 0, 3, S + 4)
	var nxc := c1 - c0 + 1
	var yc := ph * 4.0
	var iyc := floorf(yc)
	var fyc := yc - iyc
	var uyc := fyc * fyc * (3.0 - 2.0 * fyc)
	var oc := int(fposmod(iyc, 4.0)) * nxc
	var oc1 := int(fposmod(iyc + 1.0, 4.0)) * nxc
	for x in range(-int(W), int(W) + 1):
		var xc := x * 0.45
		var ixc := floorf(xc)
		var fxc := xc - ixc
		var uxc := fxc * fxc * (3.0 - 2.0 * fxc)
		var cc := int(ixc) - c0
		var g: float = lerp(lerp(gC[oc + cc], gC[oc + cc + 1], uxc), lerp(gC[oc1 + cc], gC[oc1 + cc + 1], uxc), uyc) * 2.0 - 1.0
		p.px(x, -H - 1.0, PAL[4])
		p.px(x, -H, C.WHITE)
		p.px(x, -H + 1.0, PAL[6] if g > 0.2 else PAL[5])
	p.glow_line(-W, -H, W, -H, 6, PAL[6], 0.18)
	p.glow(0, -H, 34, PAL[5], 0.2)
	FLY.cycle(ph * D, D, 4, S + 5, 0.36, func(age: float, life: float, r, _i: int) -> void:
		var k := M.sin((PI * age) / life)
		var x: float = r.range(-W, W)
		if k > 0.5:
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(x + d[0], -H + d[1], PAL[6])
		p.glow(x, -H, 6, PAL[5], 0.4 * k))

static func pool(p, PAL: Array, ph: float, W: float, S: float) -> void:
	var RX: float = POOL[0]
	var RY: float = POOL[1]
	var cy := 2.0
	var p0 := int(floorf((-W - 2.5) * 0.9)) - 1
	var p1 := int(floorf((W + 3.5) * 0.9)) + 1
	var gP := _grid(0, 6, p0, p1, 0, 5, S + 6)
	var nxp := p1 - p0 + 1
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			var sp: int = nat.water_waterfall_pool(p.C, p.L, p._lx0, p._lx1, gP, pal_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, p0, nxp]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, W, RX, RY, cy]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var T := ph * M.TAU
	var cols := []
	for X in range(-int(RX), int(RX)):
		var x := X + 0.5
		cols.append([M.sin(x * 0.11 - T * 2.0), M.sin(T + x * 0.05) * 1.4 + x * 0.13])
	for Y in range(int(floor(cy - RY)), int(ceil(cy + RY))):
		var y := Y + 0.5
		var dy := (y - cy) / RY
		var sy := M.sin(y * 0.5 + T)
		for X in range(-int(RX), int(RX)):
			var x := X + 0.5
			var dx := x / RX
			var d := dx * dx + dy * dy
			if d > 1.0:
				continue
			p.blend(x, y, PAL[2] if d < 0.12 else PAL[1], 0.62 * minf(1.0, (1.0 - d) * 4.0))
			var cc: Array = cols[X + int(RX)]
			var cx1: float = cc[0]
			var cx2: float = cc[1]
			var u := x * 0.2 + 1.8 * sy
			var w := y * 0.55 + 1.8 * cx1
			var f := (maxf(0.0, 1.0 - absf(M.sin(u) + M.sin(w)) * 2.6) + 0.6 * maxf(0.0, 1.0 - absf(M.sin(cx2 + y * 0.3)) * 3.0)) * (1.0 - d)
			if f > 0.5:
				p.light(x, y, PAL[5], 0.18 * f)
	for i in 7:
		var a := PI * (1.12 + 0.76 * ((i + 0.5) / 7.0))
		var x := M.cos(a) * RX * 0.96
		var y := cy + M.sin(a) * RY * 0.96
		var g := M.sin(ph * M.TAU * 2.0 + i * 2.4)
		if g > 0.2:
			p.px(x, y, PAL[6] if g > 0.8 else PAL[4])
	p.shade(-W - 3.0, 3, W + 3.0, 10, func(x: float, y: float, out) -> void:
		var xp := x * 0.9
		var ixp := floorf(xp)
		var fxp := xp - ixp
		var uxp := fxp * fxp * (3.0 - 2.0 * fxp)
		var yp := (y - 3.0) * 0.35 + ph * 6.0
		var iyp := floorf(yp)
		var fyp := yp - iyp
		var uyp := fyp * fyp * (3.0 - 2.0 * fyp)
		var op0 := int(fposmod(iyp, 6.0)) * nxp
		var op1 := int(fposmod(iyp + 1.0, 6.0)) * nxp
		var cp := int(ixp) - p0
		var n: float = lerp(lerp(gP[op0 + cp], gP[op0 + cp + 1], uxp), lerp(gP[op1 + cp], gP[op1 + cp + 1], uxp), uyp) * 2.0 - 1.0
		var k := 1.0 - (y - 3.0) / 7.0
		if absf(x) > W + 2.0 - (y - 3.0) * 0.4 or n < 0.25 + (1.0 - k) * 0.4:
			return
		out.c = PAL[6] if n > 0.6 and k > 0.6 else PAL[5])

static func foam(p, PAL: Array, t: float, ph: float, W: float, S: float) -> void:
	var R := W + 10.0
	var qa := -W - 9.5
	var qb := W + 10.5
	var l0 := int(floorf(qa * 0.22)) - 1
	var l1 := int(floorf(qb * 0.22)) + 1
	var gL := _grid(0, 6, l0, l1, 0, 5, S + 7)
	var nxl := l1 - l0 + 1
	var m0 := int(floorf(qa * 0.55 + 9.0)) - 1
	var m1 := int(floorf(qb * 0.55 + 9.0)) + 1
	var gM := _grid(0, 12, m0, m1, 0, 11, S + 8)
	var nxm := m1 - m0 + 1
	var a0 := int(floorf(qa * 0.5)) - 1
	var a1 := int(floorf(qb * 0.5)) + 1
	var gN := _grid(0, 10, a0, a1, 0, 9, S + 9)
	var nxn := a1 - a0 + 1
	var z0 := int(floorf(qa * 0.42 + 3.0)) - 1
	var z1 := int(floorf(qb * 0.42 + 3.0)) + 1
	var gB := _grid(0, 8, z0, z1, 0, 7, S + 12)
	var nxb := z1 - z0 + 1
	var used_foam_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			nat.water_waterfall_foam(p.C, gL, gM, gN, gB, pal_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, l0, nxl, m0, nxm, a0, nxn, z0, nxb]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, ph, R]))
			used_foam_nat = true
	if not used_foam_nat:
		var yl := ph * 6.0
		var iyl := floorf(yl)
		var fyl := yl - iyl
		var uyl := fyl * fyl * (3.0 - 2.0 * fyl)
		var ol := int(fposmod(iyl, 6.0)) * nxl
		var ol1 := int(fposmod(iyl + 1.0, 6.0)) * nxl
		var ym := ph * 12.0
		var iym := floorf(ym)
		var fym := ym - iym
		var uym := fym * fym * (3.0 - 2.0 * fym)
		var om := int(fposmod(iym, 12.0)) * nxm
		var om1 := int(fposmod(iym + 1.0, 12.0)) * nxm
		p.shade(-R, -13, R, 3, func(x: float, y: float, out) -> void:
			var ax := absf(x)
			var xl := x * 0.22
			var ixl := floorf(xl)
			var fxl := xl - ixl
			var uxl := fxl * fxl * (3.0 - 2.0 * fxl)
			var cl := int(ixl) - l0
			var nl: float = lerp(lerp(gL[ol + cl], gL[ol + cl + 1], uxl), lerp(gL[ol1 + cl], gL[ol1 + cl + 1], uxl), uyl) * 2.0 - 1.0
			var xm := x * 0.55 + 9.0
			var ixm := floorf(xm)
			var fxm := xm - ixm
			var uxm := fxm * fxm * (3.0 - 2.0 * fxm)
			var cm := int(ixm) - m0
			var nm: float = lerp(lerp(gM[om + cm], gM[om + cm + 1], uxm), lerp(gM[om1 + cm], gM[om1 + cm + 1], uxm), uym) * 2.0 - 1.0
			var lump := nl * 3.0 + nm * 1.5
			var top := -8.0 + lump + M.pow(ax / R, 2.0) * 7.0
			if ax > R - maxf(0.0, -y - 1.0) * 0.6 or y < top:
				return
			var xnn := x * 0.5
			var ixnn := floorf(xnn)
			var fxnn := xnn - ixnn
			var uxnn := fxnn * fxnn * (3.0 - 2.0 * fxnn)
			var ynn := (y - top) * 0.5 - ph * 10.0
			var iynn := floorf(ynn)
			var fynn := ynn - iynn
			var uynn := fynn * fynn * (3.0 - 2.0 * fynn)
			var on0 := int(fposmod(iynn, 10.0)) * nxn
			var on1 := int(fposmod(iynn + 1.0, 10.0)) * nxn
			var cnn := int(ixnn) - a0
			var n: float = lerp(lerp(gN[on0 + cnn], gN[on0 + cnn + 1], uxnn), lerp(gN[on1 + cnn], gN[on1 + cnn + 1], uxnn), uynn) * 2.0 - 1.0
			var xbb := x * 0.42 + 3.0
			var ixbb := floorf(xbb)
			var fxbb := xbb - ixbb
			var uxbb := fxbb * fxbb * (3.0 - 2.0 * fxbb)
			var ybb := y * 0.42 - ph * 8.0
			var iybb := floorf(ybb)
			var fybb := ybb - iybb
			var uybb := fybb * fybb * (3.0 - 2.0 * fybb)
			var ob0 := int(fposmod(iybb, 8.0)) * nxb
			var ob1 := int(fposmod(iybb + 1.0, 8.0)) * nxb
			var cbb := int(ixbb) - z0
			var boil: float = lerp(lerp(gB[ob0 + cbb], gB[ob0 + cbb + 1], uxbb), lerp(gB[ob1 + cbb], gB[ob1 + cbb + 1], uxbb), uybb) * 2.0 - 1.0
			var u := y - top
			if y > 1.0:
				out.c = PAL[5] if n > 0.0 else PAL[4]
			elif u < 1.2:
				out.c = C.WHITE
			elif boil < -0.3:
				out.c = PAL[4] if u > 4.0 else PAL[5]
			elif boil < -0.05:
				out.c = PAL[6]
			else:
				out.c = C.WHITE if n > -0.2 else PAL[6])
	FLY.cycle(t, D, 30, S + 10, 0.7, func(age: float, life: float, r, _i: int) -> void:
		var k := age / life
		var side: int = r.sign_r()
		var x0: float = r.range(-W, W) * 0.9
		var sp: float = r.range(2.0, 8.0)
		var up: float = r.range(2.0, 8.0)
		var x: float = x0 + side * M.ease("outCubic", k) * sp
		var y: float = -r.range(2.0, 5.0) - M.ease("outCubic", k) * up
		var rad: float = r.range(1.4, 3.0) * M.pow(M.sin(PI * k), 0.7)
		if rad > 0.6:
			L.billow(p, x, y, rad, PAL))
	FLY.cycle(t, D, 18, S + 11, 1.0, func(age: float, _life: float, r, _i: int) -> void:
		var side: int = r.sign_r()
		var x0: float = side * r.range(2.0, W + 4.0)
		var vx: float = side * r.range(12.0, 60.0)
		var vy: float = -r.range(70.0, 150.0)
		var z: float = r.range(-3.0, 9.0)
		var s := 2 if r.next() < 0.3 else 1
		var land := z * SY
		var tl := (-vy + sqrt(vy * vy + 2.0 * G * (land + 5.0))) / G
		if age < tl:
			L.bead(p, x0 + vx * age, -5.0 + vy * age + 0.5 * G * age * age, vx, vy + G * age, s, PAL)
		elif age < tl + 0.35:
			L.ring(p, x0 + vx * tl, land, 1.0 + (age - tl) * 12.0, SY, 1.0 - (age - tl) / 0.35, PAL, { n = 1 }))

static func mist(p, PAL: Array, t: float, S: float, n: int, seed: float) -> void:
	FLY.cycle(t, D, n, S + seed, func(g) -> float: return g.range(1.8, 2.8), func(age: float, life: float, r, _i: int) -> void:
		var k := age / life
		var side: int = r.sign_r()
		var drift := M.ease("outCubic", k)
		var x: float = side * (r.range(3.0, 12.0) + drift * r.range(24.0, 48.0))
		var y: float = -r.range(2.0, 7.0) - k * r.range(3.0, 12.0)
		var rad: float = r.range(4.0, 6.0) + k * r.range(5.0, 9.0)
		var a: float = r.range(0.2, 0.3) * minf(1.0, k / 0.12) * M.pow(1.0 - k, 1.7)
		p.disc_falloff(x, y, rad, PAL[6], a, 2)
		if a > 0.05:
			p.glow(x, y, rad * 1.2, PAL[4], 0.35 * a))

static func draw_back(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var W: float = o.width
	pool(p, PAL, ph, W, o.seed)
	for i in 3:
		var f := fmod(ph + i / 3.0, 1.0)
		L.ring(p, 0, 1, W + 6.0 + f * 38.0, SY, 0.95 * M.pow(1.0 - f, 1.5), PAL, { n = 1, half = -1, seed = i + 1 })
	mist(p, PAL, t, o.seed, 7, 20.0)

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var H: float = o.height
	var W: float = o.width
	var S: float = o.seed
	var T := ph * M.TAU
	for i in 3:
		var f := fmod(ph + i / 3.0, 1.0)
		L.ring(p, 0, 1, W + 6.0 + f * 38.0, SY, 0.95 * M.pow(1.0 - f, 1.5), PAL, { n = 1, half = 1, seed = i + 1, glint = (1.0 - f * 2.5 if f < 0.4 else 0.0) })
	river(p, PAL, ph, H, W, S)
	if o.ledge:
		outcrop(p, PAL, ph, H, W, S)
	sheet(p, PAL, ph, H, W, S)
	curl(p, PAL, ph, H, W, S)
	foam(p, PAL, t, ph, W, S)
	mist(p, PAL, t, S, 5, 21.0)
	FLY.cycle(t, D, 12, S + 50, func(g) -> float: return g.range(0.2, 0.4), func(age: float, life: float, r, _i: int) -> void:
		var k := M.sin((PI * age) / life)
		var low: bool = r.next() < 0.45
		var d: float = (H - r.range(4.0, 16.0)) if low else r.range(12.0, H - 16.0)
		var x: float = r.range(-W - 10.0, W + 10.0) if low else r.range(-0.8, 0.8) * half_w(W, d, H)
		var y: float = -H + d - (age / life) * (6.0 if low else -10.0)
		p.px(x, y, C.WHITE)
		if k > 0.55:
			for d2 in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(x + d2[0], y + d2[1], PAL[6])
		if k > 0.85 and r.next() < 0.5:
			for d2 in [[2, 0], [-2, 0], [0, 2], [0, -2]]:
				p.px(x + d2[0], y + d2[1], PAL[5])
		p.glow(x, y, 5, PAL[5], 0.35 * k))
	FLY.cycle(t, D, 34, S + 51, func(g) -> float: return g.range(0.9, 1.6), func(age: float, life: float, r, _i: int) -> void:
		var k := age / life
		var side: int = r.sign_r()
		var x: float = side * (r.range(0.0, W + 6.0) + k * r.range(6.0, 22.0)) + M.sin(age * 5.0 + r.range(0.0, M.TAU)) * 1.2
		var y: float = -r.range(3.0, 10.0) - k * r.range(10.0, 34.0)
		if k > 0.7 and r.next() < (k - 0.7) * 3.3:
			return
		p.px(x, y, C.WHITE if k < 0.4 and r.next() < 0.5 else PAL[6]))
	p.glow_line(0, -H + 6.0, 0, -8, 26, PAL[4], 0.12)
	p.glow(0, -5, 40, PAL[5], 0.32 + 0.05 * M.sin(T * 2.0))
	p.glow(0, 4, 50, PAL[3], 0.14)
