const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")
const FX = preload("res://addons/pixelfx/core/fx.gd")

static var _DUMMY_I32 := PackedInt32Array([0])

const META := {
	name = "Tesla coil",
	desc = "A copper coil under a steel torus throws branching arcs that lash out in volleys and now and then strike the floor in a spray of sparks, lighting the metal and the ground.",
	tags = ["lightning", "electric", "tesla", "machine", "prop", "loop"],
	size = Vector2i(224, 136),
	origin = Vector2i(112, 120),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		copper = ["#2a120c", "#5a2814", "#8e4a1e", "#c4772f", "#eaa65a", "#ffd9a0"],
		steel = ["#0f121c", "#1f2433", "#353d52", "#556078", "#7f8ba3", "#b8c3d6", "#f2f6ff"],
		seed = 4,
	},
}

const FPS := 30.0
const N := 72
const P := 2.4
const TY := -57.0
const RR := 12.0
const TR := 3.6
const SY := 0.45
const CTOP := -50.0
const CBOT := -12.0
const FL := [1.0, 0.7, 0.95, 0.55, 0.85, 0.45, 0.7, 0.35]

static var IRON: Array = C.ramp(["#120f18", "#1e1a27", "#2c2637", "#3f374d", "#5a5068"])
static var IRON_I32 := PackedInt32Array()
static var ASH: int = C.hex("#5b5566")

static var TORUS_READY := false
static var T_X0 := 0
static var T_Y0 := 0
static var T_W := 0
static var T_H := 0
static var T_Z := PackedFloat32Array()
static var T_N := PackedFloat32Array()
static var T_CA := 0.0
static var T_SA := 0.0

static func plan(seed) -> Dictionary:
	var r = RNG.rng(seed, 1)
	var arcs := []
	var strikes := []
	for e in [[2, 3], [20, 3], [30, 1], [38, 3], [56, 3], [66, 1]]:
		var v: int = e[0]
		var n: int = e[1]
		var j := 0
		while j < n + r.int_r(0, 1):
			var side := 1 if r.chance(0.5) else -1
			var front := r.chance(0.55)
			var a: float = r.range(0.15, 1.1)
			var phi: float
			if side > 0:
				phi = a if front else -a
			else:
				phi = PI - a if front else PI + a
			var th0: float = r.range(-1.15, 0.35)
			var f0 := (v + j * r.int_r(2, 4)) % N
			var ln := r.int_r(3, 7)
			var th1 := th0 + r.range(-0.6, 0.6)
			var ln2: float = r.range(24.0, 52.0)
			arcs.append({ f0 = f0, len = ln, side = side, phi = phi, front = front, th0 = th0, th1 = th1, L = ln2 })
			j += 1
	for e in [[14, 1], [47, -1]]:
		var f0: int = e[0]
		var side: int = e[1]
		strikes.append({ f0 = f0, side = side, x = side * r.range(38.0, 56.0), phi = 0.4 if side > 0 else PI - 0.4 })
	return { arcs = arcs, strikes = strikes }

static func age_of(f: int, f0: int) -> int:
	return ((f - f0) % N + N) % N

static func root(phi: float, up := 0.0) -> Array:
	return [M.cos(phi) * (RR + TR * 0.6), TY + M.sin(phi) * RR * SY - up]

static func draw_coil(p, Cu: Array, lit: Array, PAL: Array) -> void:
	var n := Cu.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and n > 0:
		var nat = p._get_nat()
		if nat != null:
			if IRON_I32.is_empty():
				IRON_I32.resize(IRON.size())
				for ii in IRON.size():
					IRON_I32[ii] = int(IRON[ii])
			var cu_i := PackedInt32Array()
			cu_i.resize(n)
			for ci in n:
				cu_i[ci] = int(Cu[ci])
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			nat.lightning_tesla_coil(p.C, cu_i, IRON_I32, pal_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, n]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, CTOP, CBOT, float(lit[0]), float(lit[1])]))
			return
	p.shade(-14.0, -8.0, 14.0, 0.0, func(x: float, y: float, o) -> void:
		if x < -13.0 or x > 13.0 or y < -7.0:
			return
		var edge := 2 if x < -12.0 else (0 if x > 12.0 else 1)
		if y < -6.0:
			o.c = IRON[4]
		elif y < -5.0:
			o.c = IRON[3]
		elif y > -1.0:
			o.c = IRON[0]
		else:
			o.c = IRON[2 if edge + 1 > 2 else edge + (1 if y < -3.0 else 0)])
	for rx in [-10.0, 10.0]:
		p.px(rx, -4.0, IRON[4])
		p.px(rx, -3.0, IRON[0])
	var turn := func(y: float, front: bool) -> void:
		var a := 0.0
		while a < M.TAU:
			if (M.sin(a) >= 0.0) != front:
				a += 0.04
				continue
			var x := M.cos(a) * 10.0
			var yy := y + M.sin(a) * 2.2
			var l := 0.5 - 0.4 * M.cos(a) + (0.25 if front else -0.2)
			p.px(x, yy, Cu[clampi(int(M.jround(l * (n - 1))), 0, n - 1)])
			p.px(x, yy + 1.0, Cu[clampi(int(M.jround(l * (n - 1))) - 2, 0, n - 1)])
			a += 0.04
	turn.call(-10.5, false)
	turn.call(-13.5, false)
	p.shade(-6.0, CTOP, 6.0, CBOT, func(x: float, y: float, o) -> void:
		if x < -5.0 or x > 5.0:
			return
		var u := (x + 5.5) / 11.0
		var nx := u * 2.0 - 1.0
		var wire := (int(floor(y)) & 1) == 0
		var l := 0.62 - 0.55 * nx - 0.35 * nx * nx + (0.3 if absf(nx + 0.35) < 0.12 else 0.0)
		if not wire:
			l -= 0.32
		o.c = Cu[clampi(int(M.jround(l * (n - 1))), 0, n - 1)]
		if wire and ((nx < -0.75 and lit[0] > 0.25) or (nx > 0.75 and lit[1] > 0.25)):
			o.c = (PAL[6] if lit[0] > 0.6 else PAL[4]) if nx < 0.0 else (PAL[6] if lit[1] > 0.6 else PAL[4]))
	p.line(-5.0, CTOP - 1.0, 5.0, CTOP - 1.0, IRON[3])
	p.line(-4.0, CTOP - 2.0, 4.0, CTOP - 2.0, IRON[2])
	turn.call(-10.5, true)
	turn.call(-13.5, true)

static func torus_map() -> Dictionary:
	if TORUS_READY:
		return { X0 = T_X0, Y0 = T_Y0, W = T_W, H = T_H, z = T_Z, n = T_N, ca = T_CA, sa = T_SA }
	var sa := SY
	var ca := sqrt(1.0 - SY * SY)
	var x0 := -int(ceil(RR + TR)) - 1
	var y0 := int(floor(TY - RR * SY - TR)) - 2
	var w := 2 * -x0 + 2
	var h := int(ceil(TY + RR * SY + TR)) + 3 - y0
	var z := PackedFloat32Array()
	z.resize(w * h)
	var nn := PackedFloat32Array()
	nn.resize(w * h * 3)
	var nat = FX.native()
	if nat != null:
		nat.lightning_tesla_torus(_DUMMY_I32, z, nn, _DUMMY_I32, _DUMMY_I32, PackedInt32Array([0, 0, 0, 0, 0, w, h, x0, y0, 0]), PackedFloat64Array([0.0, 0.0, 1.0, 1.0, RR, TR, TY, SY, 0.0, 0.0]))
	else:
		for i in z.size():
			z[i] = -1e9
		for i in 480:
			var phi := (i / 480.0) * M.TAU
			var cp := M.cos(phi)
			var sp := M.sin(phi)
			for j in 96:
				var psi := (j / 96.0) * M.TAU
				var cs := M.cos(psi)
				var ss := M.sin(psi)
				var rr := RR + TR * cs
				var X := rr * cp
				var Y := TR * ss
				var Z := rr * sp
				var px := int(floor(X)) - x0
				var py := int(floor(TY - Y * ca + Z * sa)) - y0
				var d := Z * ca + Y * sa
				if px < 0 or py < 0 or px >= w or py >= h:
					continue
				var k := py * w + px
				if d > z[k]:
					z[k] = d
					nn[k * 3] = cs * cp
					nn[k * 3 + 1] = ss
					nn[k * 3 + 2] = cs * sp
	T_X0 = x0
	T_Y0 = y0
	T_W = w
	T_H = h
	T_Z = z
	T_N = nn
	T_CA = ca
	T_SA = sa
	TORUS_READY = true
	return { X0 = x0, Y0 = y0, W = w, H = h, z = z, n = nn, ca = ca, sa = sa }

static func draw_torus(p, St: Array, PAL: Array, lit: Array) -> void:
	var T := torus_map()
	var m := St.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var st_i := PackedInt32Array()
			st_i.resize(m)
			for si in m:
				st_i[si] = int(St[si])
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			nat.lightning_tesla_torus(p.C, T.z, T.n, st_i, pal_i, PackedInt32Array([1, p.w, p.h, p.ox, p.oy, T.W, T.H, T.X0, T.Y0, m]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, RR, TR, TY, SY, float(lit[0]), float(lit[1])]))
			return
	var kl := sqrt(0.55 * 0.55 + 0.75 * 0.75 + 0.45 * 0.45)
	var kx := -0.55 / kl
	var ky := 0.75 / kl
	var kz := 0.45 / kl
	var hy: float = ky + T.sa
	var hz: float = kz + T.ca
	var hl := sqrt(kx * kx + hy * hy + hz * hz)
	var half := [kx / hl, hy / hl, hz / hl]
	var z: PackedFloat32Array = T.z
	var nn: PackedFloat32Array = T.n
	var tw: int = T.W
	var th: int = T.H
	var tx0: int = T.X0
	var ty0: int = T.Y0
	for y in th:
		for x in tw:
			var k := y * tw + x
			if z[k] < -1e8:
				continue
			var nx := nn[k * 3]
			var ny := nn[k * 3 + 1]
			var nz := nn[k * 3 + 2]
			var dif := maxf(0.0, nx * kx + ny * ky + nz * kz)
			var spec := M.pow(maxf(0.0, nx * half[0] + ny * half[1] + nz * half[2]), 28.0)
			var inner := 1.0
			var wx := x + tx0 + 0.5
			if nx * wx + nz * 0.0 < 0.0 and absf(wx) < RR:
				inner = 0.75
			var c: int
			if spec > 0.55:
				c = St[m - 1]
			else:
				c = St[clampi(int(floor((0.12 + 0.8 * dif * inner + spec) * (m - 1.01))), 0, m - 2)]
			for e in [[-1.0, lit[0]], [1.0, lit[1]]]:
				var rr := maxf(0.0, e[0] * nx * 0.85 + ny * 0.25 + nz * 0.45) * minf(1.0, e[1])
				if rr > 0.88:
					c = PAL[6]
				elif rr > 0.62:
					c = C.mix(c, PAL[5], 0.6)
				elif rr > 0.38:
					c = C.mix(c, PAL[4], 0.3)
			var below: bool = y + 1 < th and z[(y + 1) * tw + x] > -1e8
			if not below and ny < 0.3:
				c = St[0]
			p.px(x + tx0, y + ty0, c)

static func draw_arc(p, a: Dictionary, f: int, seed, PAL: Array) -> void:
	var age := age_of(f, a.f0)
	var u := age / float(maxi(1, a.len - 1))
	var th: float = a.th0 + (a.th1 - a.th0) * M.ease("outQuad", u)
	var ang: float = th if a.side > 0 else PI - th
	var rt := root(a.phi)
	var L: float = a.L * (0.75 if age == 0 else 1.0)
	var r = RNG.rng(seed, 21, a.f0, f)
	var bolt := LIB.zigzag(r, rt[0], rt[1], rt[0] + M.cos(ang) * L, rt[1] + M.sin(ang) * L, 0.32, 0.75)
	LIB.stroke(p, bolt, FL[age], PAL, 0.6, { light = 0.4 })
	p.glow(rt[0], rt[1], 10.0, PAL[5], 0.5 * FL[age])

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL := C.fit(o.palette, 8)
	var Cu := C.fit(o.copper, 6)
	var St := C.fit(o.steel, 7)
	var S := C.ramp(o.sparks)
	var f := int(floor(t * FPS + 1e-6)) % N
	var pl := plan(o.seed)
	var arcs: Array = pl.arcs
	var strikes: Array = pl.strikes
	var lit := [0.0, 0.0]
	var live := []
	for a in arcs:
		if age_of(f, a.f0) < a.len:
			live.append(a)
	for a in live:
		lit[1 if a.side > 0 else 0] += FL[age_of(f, a.f0)] * 0.6
	for s in strikes:
		if age_of(f, s.f0) < 6:
			lit[1 if s.side > 0 else 0] += 1.0
	var act := minf(1.0, (lit[0] + lit[1]) * 0.5)
	p.glow(0.0, -10.0, 58.0, PAL[3], 0.14 + 0.25 * act)
	p.ellipse(0.0, 0.5, 15.0, 1.6, IRON[0])
	for s in strikes:
		var age := fposmod(t - s.f0 / FPS, P)
		LIB.scorch(p, s.x, 0.0, 7.0, M.pow(M.clamp(1.0 - age / 1.1), 1.3), 1.0 - M.clamp((age - 1.4) / 0.6))
		for j in 2:
			var u := (age - 0.12 - j * 0.18) / 1.2
			if u > 0.0 and u < 1.0:
				LIB.puff(p, s.x + (3.0 if j != 0 else -2.0) + u * 5.0 * s.side, -3.0 - u * 16.0 - j * 2.0, 2.6 + j, u, C.mix(ASH, PAL[2], 0.3))
	for a in live:
		if not a.front:
			draw_arc(p, a, f, o.seed, PAL)
	draw_coil(p, Cu, lit, PAL)
	draw_torus(p, St, PAL, lit)
	var rc = RNG.rng(o.seed, 9, f)
	for i in 6:
		var phi: float = rc.range(0.0, M.TAU)
		var d: float = rc.range(1.0, 3.0)
		var x := M.cos(phi) * (RR + TR + d)
		var y := TY + M.sin(phi) * (RR * SY + TR + d * 0.7)
		p.px(x, y, PAL[5] if rc.chance(0.3) else PAL[3])
		if rc.chance(0.4):
			p.px(x + M.cos(phi), y + M.sin(phi) * 0.6, PAL[2])
		p.glow(x, y, 4.0, PAL[3], 0.3)
	for i in 2:
		var phi: float = rc.range(0.0, M.TAU)
		var x0 := M.cos(phi) * (RR + TR * 0.8)
		var y0 := TY + M.sin(phi) * (RR * SY + TR * 0.6)
		var aa: float = M.atan2(M.sin(phi) * 0.6 - 0.5, M.cos(phi)) + rc.range(-0.5, 0.5)
		var l: float = rc.range(4.0, 10.0)
		var bolt := LIB.zigzag(rc, x0, y0, x0 + M.cos(aa) * l, y0 + M.sin(aa) * l, 0.4, 0.4)
		var kk: float = rc.range(0.35, 0.65)
		LIB.crackle(p, bolt, kk, PAL, 0.3)
	p.glow(0.0, TY, 34.0, PAL[3], 0.18 + 0.3 * act)
	for a in live:
		if a.front:
			draw_arc(p, a, f, o.seed, PAL)
	for s in strikes:
		var age := age_of(f, s.f0)
		if age < 6:
			var k: float = [1.0, 0.75, 1.0, 0.6, 0.85, 0.4][age]
			var rt := root(s.phi, -2.0)
			var bolt := LIB.zigzag(RNG.rng(o.seed, 41, s.f0, f), rt[0], rt[1], s.x, 0.0, 0.22, 0.55)
			LIB.stroke(p, bolt, k, PAL, 0.95 if age == 0 else 0.8, { hero = age == 0 })
			p.circle(s.x, -1.0, 3.0 * k + 1.5, PAL[2])
			p.circle(s.x, -1.0, 3.0 * k + 0.5, PAL[5])
			p.circle(s.x, -1.0, 2.0 * k, C.WHITE)
			p.glow(s.x, -10.0, 40.0, PAL[4], 0.55 * k)
			p.glow(s.x, -3.0, 12.0, PAL[6], 0.5 * k)
			if age < 2:
				p.glow(0.0, -50.0, 120.0, PAL[3], 0.25 * k)
		var st := fposmod(t - s.f0 / FPS, P)
		for j in 18:
			var r = RNG.rng(o.seed, 51, s.f0, j)
			var life: float = r.range(0.3, 0.65)
			if st >= life:
				continue
			var a2: float = -PI / 2.0 + r.range(-1.3, 1.3)
			var sp: float = r.range(50.0, 190.0)
			var fl := LIB.flight(s.x, -1.0, M.cos(a2) * sp, M.sin(a2) * sp, st, { floor = 0.0 })
			LIB.spark(p, fl[0], fl[1], fl[2], fl[3], 1.0 - st / life, S)
	for a in arcs:
		var age := fposmod(t - a.f0 / FPS, P)
		var ang: float = a.th0 if a.side > 0 else PI - a.th0
		var rt := root(a.phi)
		for j in 3:
			var r = RNG.rng(o.seed, 61, a.f0, j)
			var life: float = r.range(0.15, 0.35)
			if age >= life:
				continue
			var tx: float = rt[0] + M.cos(ang) * a.L * 0.75
			var ty: float = rt[1] + M.sin(ang) * a.L * 0.75
			var b: float = ang + r.range(-0.9, 0.9)
			var sp: float = r.range(50.0, 150.0)
			var fl := LIB.flight(tx, ty, M.cos(b) * sp, M.sin(b) * sp, age, { floor = 0.0 })
			LIB.spark(p, fl[0], fl[1], fl[2], fl[3], 1.0 - age / life, S)
