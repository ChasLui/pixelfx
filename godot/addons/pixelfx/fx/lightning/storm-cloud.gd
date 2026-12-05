const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Storm cloud",
	desc = "A storm cloud boils overhead, billows lit from inside by flickering discharges, ragged scud under its flat dark base; rain slants down and once a loop a bolt cracks to the floor.",
	tags = ["lightning", "storm", "weather", "cloud", "rain", "ambient", "loop"],
	size = Vector2i(168, 176),
	origin = Vector2i(84, 164),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		cloud = ["#09070f", "#120f1e", "#1b182e", "#252640", "#323758", "#464d78", "#646b9c"],
		rain = ["#2b3250", "#46527a", "#6d7cab", "#a5b5e0"],
		seed = 8,
	},
}

const FPS := 30.0
const N := 90
const P := 3.0
const BASE := -100.0
const TOP := -156.0
const TH := 0.35
const W0 := -84.0
const H0 := TOP - 6.0
const GW := 168
const GH := 70
static var VIS: float = sqrt(1.0 - sqrt(TH))

const BILLOWS := [
	[-6.0, -132.0, 17.0], [18.0, -127.0, 14.0], [-28.0, -122.0, 12.0], [38.0, -118.0, 10.0], [0.0, -142.0, 12.0],
	[14.0, -149.0, 19.0, 0.38], [40.0, -148.0, 14.0, 0.34],
	[-48.0, -113.0, 10.0], [55.0, -110.0, 9.0], [-17.0, -115.0, 13.0], [22.0, -113.0, 12.0],
	[-42.0, -104.0, 11.0], [-10.0, -104.0, 12.0], [20.0, -104.0, 11.0], [48.0, -103.0, 9.0], [-63.0, -104.0, 7.0], [66.0, -103.0, 6.0],
]

const FLASHES := [[7, 2, 0.8], [8, 9, 0.55], [29, 1, 0.75], [31, 10, 1.0], [33, 3, 0.5], [70, 0, 0.8], [71, 4, 0.55], [72, 5, 0.35]]
const BOLT := 52
const BOLT_B := 12
const BK := [1.0, 0.7, 0.3, 0.95, 0.5, 0.75, 0.2]

static var FIELD := PackedFloat32Array()
static var GX := PackedFloat32Array()
static var GY := PackedFloat32Array()
static var LIT := PackedFloat32Array()

static func ensure_grid() -> void:
	if FIELD.is_empty():
		FIELD.resize(GW * GH)
		GX.resize(GW * GH)
		GY.resize(GW * GH)
		LIT.resize(GW * GH)

static var CACHE := {}

static func _grid(px: int, iy0: int, iy1: int, seed) -> PackedFloat64Array:
	var key := "%d:%d:%d:%s" % [px, iy0, iy1, seed]
	var hit: PackedFloat64Array = CACHE.get(key, PackedFloat64Array())
	if not hit.is_empty():
		return hit
	var g := PackedFloat64Array()
	g.resize(px * (iy1 - iy0 + 1))
	for iy in range(iy0, iy1 + 1):
		var o := (iy - iy0) * px
		for mx in px:
			g[o + mx] = RNG.rand(float(mx), float(iy), seed)
	CACHE[key] = g
	return g

static func billows(seed, ph: float) -> Array:
	var out := []
	for i in BILLOWS.size():
		var e: Array = BILLOWS[i]
		var x: float = e[0]
		var y: float = e[1]
		var v: float = e[2]
		var sq: float = e[3] if e.size() > 3 else 1.0
		var top: bool = y < -112.0 and sq == 1.0
		var boil := 0.82 + 0.3 * M.pow(M.sin(PI * fposmod(ph + i * 0.37, 1.0)), 2.0)
		var bx := x + 3.5 * M.loop_noise(ph, 0.7, seed + i)
		if sq < 1.0:
			bx += 4.0 * M.loop_noise(ph, 0.5, seed + i + 90)
		var by := y + 2.0 * M.loop_noise(ph, 0.7, seed + i + 30)
		if top:
			by -= 4.0 * (boil - 0.97)
		var rr := v * (boil if top else 1.0 + 0.08 * M.loop_noise(ph, 0.6, seed + i + 60))
		out.append({ sq = sq, x = bx, y = by, r = rr / VIS })
	return out

static func cloud(p, B: Array, ph: float, seed, K: Array, PAL: Array, flashes: Dictionary) -> void:
	ensure_grid()
	var cya := H0 + 0.5
	var cyb := H0 + GH - 0.5
	var r0F := int(floorf(cya * 0.21))
	var r0I := int(floorf(cya * 0.16))
	var r0L := int(floorf(cya * 0.2))
	var gB := _grid(9, 3, 3, seed + 5)
	var gF := _grid(18, r0F, int(floorf(cyb * 0.21)) + 1, seed)
	var gI := _grid(12, r0I, int(floorf(cyb * 0.16)) + 1, seed + 9)
	var gL := _grid(14, r0L, int(floorf(cyb * 0.2)) + 1, seed + 3)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var nB := B.size()
			var bx := PackedFloat64Array()
			var by := PackedFloat64Array()
			var br := PackedFloat64Array()
			var bsq := PackedFloat64Array()
			var bk := PackedFloat64Array()
			bx.resize(nB)
			by.resize(nB)
			br.resize(nB)
			bsq.resize(nB)
			bk.resize(nB)
			for bi in nB:
				var b: Dictionary = B[bi]
				bx[bi] = float(b.x)
				by[bi] = float(b.y)
				br[bi] = float(b.r)
				bsq[bi] = float(b.sq)
				bk[bi] = float(flashes.get(bi, 0.0))
			var nK := K.size()
			var ramp_i := PackedInt32Array()
			ramp_i.resize(nK + 4)
			for ki in nK:
				ramp_i[ki] = int(K[ki])
			ramp_i[nK] = int(PAL[3])
			ramp_i[nK + 1] = int(PAL[4])
			ramp_i[nK + 2] = int(PAL[5])
			ramp_i[nK + 3] = int(PAL[6])
			nat.lightning_storm_cloud(p.C, bx, by, br, bsq, bk, nB, gB, gF, gI, gL, ramp_i, nK, nK + 4, PackedInt32Array([p.w, p.h, p.ox, p.oy, GW, GH, int(W0), int(H0), r0F, r0I, r0L]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, ph, TH, TOP, BASE]))
			return
	var total := GW * GH
	for i in total:
		FIELD[i] = 0.0
		GX[i] = 0.0
		GY[i] = 0.0
		LIT[i] = 0.0
	for bi in B.size():
		var b: Dictionary = B[bi]
		var k: float = flashes.get(bi, 0.0)
		var r2: float = b.r * b.r
		var ry: float = b.r * b.sq
		var y0 := maxi(0, int(floor(b.y - ry - H0)))
		var y1 := mini(GH, int(ceil(b.y + ry - H0)))
		var x0 := maxi(0, int(floor(b.x - b.r - W0)))
		var x1 := mini(GW, int(ceil(b.x + b.r - W0)))
		var yy := y0
		while yy < y1:
			var dy: float = (yy + H0 + 0.5 - b.y) / b.sq
			var xx := x0
			while xx < x1:
				var dx: float = xx + W0 + 0.5 - b.x
				var d2: float = (dx * dx + dy * dy) / r2
				if d2 < 1.0:
					var j := yy * GW + xx
					var u: float = 1.0 - d2
					var c: float = u * u
					FIELD[j] += c
					GX[j] += (-4.0 * u * dx) / r2
					GY[j] += (-4.0 * u * dy) / (r2 * b.sq)
					if k != 0.0:
						LIT[j] += k * (0.25 + 0.75 * c)
				xx += 1
			yy += 1
	var ramp := K.duplicate()
	ramp.append_array([PAL[3], PAL[4], PAL[5], PAL[6]])
	var n := K.size()
	for y in GH:
		var cy := y + H0 + 0.5
		var vyf := cy * 0.21
		var lyf := floorf(vyf)
		var fyf := vyf - lyf
		var uyf := fyf * fyf * (3.0 - 2.0 * fyf)
		var oyf := (int(lyf) - r0F) * 18
		var vyi := cy * 0.16
		var lyi := floorf(vyi)
		var fyi := vyi - lyi
		var uyi := fyi * fyi * (3.0 - 2.0 * fyi)
		var oyi := (int(lyi) - r0I) * 12
		var vyl := cy * 0.2
		var lyl := floorf(vyl)
		var fyl := vyl - lyl
		var uyl := fyl * fyl * (3.0 - 2.0 * fyl)
		var oyl := (int(lyl) - r0L) * 14
		for x in GW:
			var j := y * GW + x
			if FIELD[j] < TH - 0.06:
				continue
			var cx := x + W0 + 0.5
			var ub := cx * 0.12 + 9.0 * ph
			var jb := floorf(ub)
			var fb := ub - jb
			var xb := fb * fb * (3.0 - 2.0 * fb)
			var mb0 := int(fposmod(jb, 9.0))
			var mb1 := int(fposmod(jb + 1.0, 9.0))
			var base := BASE + 1.5 * ((gB[mb0] + (gB[mb1] - gB[mb0]) * xb) * 2.0 - 1.0)
			var uf := cx * 0.21 + 18.0 * ph
			var jf := floorf(uf)
			var ff := uf - jf
			var xf := ff * ff * (3.0 - 2.0 * ff)
			var mf0 := int(fposmod(jf, 18.0))
			var mf1 := int(fposmod(jf + 1.0, 18.0))
			var cf0 := gF[oyf + mf0]
			var cf1 := gF[oyf + mf1]
			var cf2 := gF[oyf + 18 + mf0]
			var cf3 := gF[oyf + 18 + mf1]
			var rt0 := cf0 + (cf1 - cf0) * xf
			var rt1 := cf2 + (cf3 - cf2) * xf
			var F := FIELD[j] * (1.0 - M.smooth(base - 3.0, base, cy)) + 0.05 * ((rt0 + (rt1 - rt0) * uyf) * 2.0 - 1.0)
			if F < TH:
				continue
			var gl := sqrt(GX[j] * GX[j] + GY[j] * GY[j])
			if gl == 0.0:
				gl = 1.0
			var lam := -(GX[j] * 0.42 + GY[j] * 0.9) / gl
			var edge := minf(1.0, gl * 5.0) * (1.0 if F < TH + 0.08 else 0.55)
			var h := 1.0 - 2.0 * M.clamp((cy - TOP) / (BASE - TOP))
			var ui := cx * 0.16 + 12.0 * ph
			var ji := floorf(ui)
			var fi := ui - ji
			var xi := fi * fi * (3.0 - 2.0 * fi)
			var mi0 := int(fposmod(ji, 12.0))
			var mi1 := int(fposmod(ji + 1.0, 12.0))
			var ci0 := gI[oyi + mi0]
			var ci1 := gI[oyi + mi1]
			var ci2 := gI[oyi + 12 + mi0]
			var ci3 := gI[oyi + 12 + mi1]
			var st0 := ci0 + (ci1 - ci0) * xi
			var st1 := ci2 + (ci3 - ci2) * xi
			var i := 2.7 + 2.2 * h + 1.3 * lam * edge + 0.4 * ((st0 + (st1 - st0) * uyi) * 2.0 - 1.0)
			if F < TH + 0.05 and lam > 0.3 and h > -0.5:
				i += 1.0
			if cy > base - 6.0:
				i -= 1.0
			var idx := int(M.clamp(M.jround(i), 0.0, n - 1))
			var ul := cx * 0.2 - 14.0 * ph
			var jl := floorf(ul)
			var fl := ul - jl
			var xl := fl * fl * (3.0 - 2.0 * fl)
			var ml0 := int(fposmod(jl, 14.0))
			var ml1 := int(fposmod(jl + 1.0, 14.0))
			var cl0 := gL[oyl + ml0]
			var cl1 := gL[oyl + ml1]
			var cl2 := gL[oyl + 14 + ml0]
			var cl3 := gL[oyl + 14 + ml1]
			var tt0 := cl0 + (cl1 - cl0) * xl
			var tt1 := cl2 + (cl3 - cl2) * xl
			var L := LIT[j] * (0.7 + 0.6 * ((tt0 + (tt1 - tt0) * uyl) * 2.0 - 1.0))
			if L > 0.12:
				idx = mini(ramp.size() - 1, idx + int(M.jround(L * 5.5)))
			p.px(cx, cy, ramp[idx])

static func scud(p, ph: float, seed, K: Array) -> void:
	var r = RNG.rng(seed, 13)
	for w in 6:
		var x0: float = r.range(-60.0, 60.0)
		var y0: float = BASE + r.range(3.0, 9.0)
		var rx: float = r.range(10.0, 20.0)
		var ry: float = r.range(1.3, 2.2)
		var off: float = r.next()
		var u := fposmod(ph + off, 1.0)
		var a := M.pow(M.sin(PI * u), 0.8)
		var xc := x0 + 16.0 * (u - 0.5)
		var y := int(floor(y0 - ry - 1.0))
		var y_end := int(floor(y0 + ry + 1.0))
		var x_start := int(floor(xc - rx - 1.0))
		var x_end := int(floor(xc + rx + 1.0))
		var ly := int(floorf((y + 0.5) * 0.5))
		var gS := _grid(10, ly, int(floorf((y_end + 0.5) * 0.5)) + 1, seed + 20 + w)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.lightning_storm_scud(p.C, gS, int(K[2]), int(K[3]), PackedInt32Array([p.w, p.h, p.ox, p.oy, y, y_end, x_start, x_end, ly, w]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, xc, y0, rx, ry, a, ph]))
				continue
		while y <= y_end:
			var dy := (y + 0.5 - y0) / ry
			var vy := (y + 0.5) * 0.5
			var jy := floorf(vy)
			var fyy := vy - jy
			var uyy := fyy * fyy * (3.0 - 2.0 * fyy)
			var oy := (int(jy) - ly) * 10
			var x := x_start
			while x <= x_end:
				var dx := (x + 0.5 - xc) / rx
				var vx := (x + 0.5) * 0.35 + 10.0 * ph + w * 7.0
				var jx := floorf(vx)
				var fxx := vx - jx
				var uxx := fxx * fxx * (3.0 - 2.0 * fxx)
				var ms0 := int(fposmod(jx, 10.0))
				var ms1 := int(fposmod(jx + 1.0, 10.0))
				var sc0 := gS[oy + ms0]
				var sc1 := gS[oy + ms1]
				var sc2 := gS[oy + 10 + ms0]
				var sc3 := gS[oy + 10 + ms1]
				var zt0 := sc0 + (sc1 - sc0) * uxx
				var zt1 := sc2 + (sc3 - sc2) * uxx
				var nz := (zt0 + (zt1 - zt0) * uyy) * 2.0 - 1.0
				var v := (1.0 - dx * dx - dy * dy) * a + 0.6 * nz - 0.25
				if v > 0.0:
					p.blend(x + 0.5, y + 0.5, K[2] if v > 0.4 else K[3], minf(0.6, 0.2 + v * 0.7))
				x += 1
			y += 1

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL := C.fit(o.palette, 8)
	var K := C.fit(o.cloud, 7)
	var RN := C.fit(o.rain, 4)
	var S := C.ramp(o.sparks)
	var f := int(floor(t * FPS + 1e-6)) % N
	var ph := f / float(N)
	var B := billows(o.seed, ph)
	var br = RNG.rng(o.seed, 5, BOLT)
	var ba := f - BOLT
	var bx0: float = BILLOWS[BOLT_B][0] + br.range(-4.0, 4.0)
	var bx1: float = br.range(-24.0, 24.0)
	var flashes := {}
	for e in FLASHES:
		if e[0] == f:
			flashes[e[1]] = e[2]
	if ba >= 0 and ba < BK.size():
		flashes[BOLT_B] = maxf(flashes.get(BOLT_B, 0.0), BK[ba])
	var lights := []
	for b in flashes:
		var bb: Dictionary = B[b]
		lights.append({ x = bb.x, y = bb.y, k = flashes[b], r = bb.r * VIS * (1.6 if bb.sq < 1.0 else 2.2) })
	var flash := 0.0
	for l in lights:
		flash = maxf(flash, l.k)
	FLY.cycle(t, P, 150, o.seed + 11, func(g) -> float: return g.range(0.5, 0.62), func(age: float, life: float, q, _i: int) -> void:
		var x0: float = q.range(-62.0, 62.0)
		var vy: float = q.range(190.0, 240.0)
		var vx := -vy * 0.18
		var tf := (0.0 - (BASE + 4.0)) / vy
		if age < tf:
			var x := x0 + vx * age
			var y := BASE + 4.0 + vy * age
			var l: float = q.range(4.0, 6.5)
			p.line(x - vx * 0.018 * (l / 4.0), y - l, x, y, func(u, _v) -> int: return (PAL[5] if flash > 0.5 else RN[3]) if u > 0.7 else (PAL[3] if flash > 0.5 else RN[2 if u > 0.35 else 1]))
		elif age < tf + 0.12:
			var x := x0 + vx * tf
			var a := (age - tf) / 0.12
			for s in [-1.0, 1.0]:
				p.px(x + s * (1.0 + a * 2.5), -1.0 - M.sin(a * PI) * 2.5, RN[3] if a < 0.5 else RN[2])
			if a < 0.4:
				p.px(x, 0.0, RN[3]))
	scud(p, ph, o.seed, K)
	cloud(p, B, ph, o.seed, K, PAL, flashes)
	for l in lights:
		p.glow(l.x, l.y, l.r, PAL[4], 0.4 * l.k)
	p.glow(0.0, -122.0, 80.0, PAL[2], 0.05 + 0.22 * flash)
	for e in FLASHES:
		if e[0] == f and e[2] > 0.6:
			var r = RNG.rng(o.seed, 7, f)
			var x: float = B[e[1]].x
			var xa := x - r.range(12.0, 22.0)
			var ya := BASE - r.range(2.0, 6.0)
			var xb := x + r.range(12.0, 22.0)
			var yb := BASE - r.range(1.0, 5.0)
			var bolt := LIB.zigzag(r, xa, ya, xb, yb, 0.25, 0.5)
			LIB.crackle(p, bolt, 0.6, PAL, 0.4)
	if ba >= 0 and ba < BK.size():
		var k: float = BK[ba]
		var bolt := LIB.zigzag(RNG.rng(o.seed, 9, BOLT), bx0, BASE - 3.0, bx1, 0.0, 0.22, 0.7)
		LIB.stroke(p, bolt, k, PAL, 1.15 if ba == 0 else 1.0, { hero = ba == 0 })
		p.circle(bx1, -1.0, 3.0 * k + 1.5, PAL[2])
		p.circle(bx1, -1.0, 3.0 * k + 0.5, PAL[5])
		p.circle(bx1, -1.0, 2.0 * k, C.WHITE)
		p.glow(bx1, -22.0, 78.0, PAL[3], 0.5 * k)
		p.glow(bx1, -3.0, 18.0, PAL[5], 0.45 * k)
		p.glow(bx0, BASE, 84.0, PAL[4], 0.3 * k)
	var sa := fposmod(t - BOLT / FPS, P)
	for j in 16:
		var q = RNG.rng(o.seed, 31, j)
		var life: float = q.range(0.25, 0.6)
		if sa >= life:
			continue
		var a: float = -PI / 2.0 + q.range(-1.3, 1.3)
		var sp: float = q.range(60.0, 200.0)
		var fl := LIB.flight(bx1, -1.0, M.cos(a) * sp, M.sin(a) * sp, sa, { floor = 0.0 })
		LIB.spark(p, fl[0], fl[1], fl[2], fl[3], 1.0 - sa / life, S)
