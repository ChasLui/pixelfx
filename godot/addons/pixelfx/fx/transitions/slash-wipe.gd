const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const SL := 0.55
const CS := 1.0 / sqrt(1.0 + SL * SL)
const HALO := 18.0
const T0 := 0.06
const SWEEP := 0.62
const E0 := -(H / 2.0) * SL - 4.0
const E1 := W + (H / 2.0) * SL + 24.0
const CUT := 0.84
const CSW := 0.07
const CHOLD := 0.05
const CTRAIL := 0.12
const SLIP := CUT + 0.12
const SPLIT := CUT + CSW + CHOLD + CTRAIL

const META := {
	name = "Slash wipe",
	desc = "A white-hot blade edge slices across the screen, light ahead of it and sparks spraying back over the cover; a second cut flashes through and the cover splits apart.",
	tags = ["transition", "screen", "slash", "blade", "cut", "sparks", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 1.7,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 2,
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#b8c9e8", "#e8f1ff", "#ffffff"],
	},
}

static func edge_at(t: float) -> float:
	return E0 + (E1 - E0) * M.ease("outCubic", M.clamp((t - T0) / SWEEP))

static func speed_at(t: float) -> float:
	if t < T0 or t > T0 + SWEEP:
		return 0.0
	return ((E1 - E0) * 3.0 * M.pow(1.0 - (t - T0) / SWEEP, 2.0)) / SWEEP

static func x_at(e: float, y: float) -> float:
	return e + (H / 2.0 - y) * SL

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/transitions/slash-wipe.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

	var PAL: Array
	var ink: int
	var R
	var ps
	var lights
	var n: int
	var ux: float
	var uy: float
	var nx: float
	var ny: float
	var A: Array
	var B: Array
	var LC: float
	var halves: Array
	var t := 0.0
	var acc := 0.0
	var entered := false
	var tipped := false
	var split := false
	var end: float = SELF.META.duration - 0.05
	var _rim: Array
	var _deep := 1.0
	var _ax := 0.0
	var _ay := 0.0
	var _mx := 0.0
	var _my := 0.0
	var _heat := 0.0
	var _p0

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		ink = C.hex(o.color)
		R = RNG.Rng.new(o.seed)
		n = PAL.size()
		ps = SIM.Particles.new({ rng = R, sparks = o.sparks })
		lights = SIM.Lights.new()
		var th: float = R.range(0.42, 0.56)
		ux = M.cos(th)
		uy = M.sin(th)
		nx = uy
		ny = -ux
		var cx: float = LIB.W / 2.0 + R.range(-24.0, 24.0)
		var cy: float = LIB.H / 2.0 + R.range(-10.0, 10.0)
		var area := [[-24.0, -24.0], [LIB.W + 24.0, -24.0], [LIB.W + 24.0, LIB.H + 24.0], [-24.0, LIB.H + 24.0]]
		var ends := []
		for s in [-1.0, 1.0]:
			var lo := 0.0
			var hi := 400.0
			for k in 30:
				var m := (lo + hi) / 2.0
				var x: float = cx + s * ux * m
				var y: float = cy + s * uy * m
				if x >= 0.0 and x <= LIB.W and y >= 0.0 and y <= LIB.H:
					lo = m
				else:
					hi = m
			ends.append([cx + s * ux * lo, cy + s * uy * lo])
		A = ends[0]
		B = ends[1]
		LC = sqrt((B[0] - A[0]) * (B[0] - A[0]) + (B[1] - A[1]) * (B[1] - A[1]))
		halves = []
		for s in [1.0, -1.0]:
			var pts: Array = LIB.half_plane(area, cx, cy, s * nx, s * ny)
			var mx := 0.0
			var my := 0.0
			for q in pts:
				mx += q[0] / pts.size()
				my += q[1] / pts.size()
			halves.append({ s = s, pts = pts, mx = mx, my = my, spin = s * R.range(0.5, 0.9) })

	func place_of(hf: Dictionary) -> Dictionary:
		var slip: float = 5.0 * M.ease("outCubic", M.clamp((t - SELF.SLIP) / 0.12)) * (1.0 if hf.s > 0.0 else -0.4)
		var u: float = maxf(0.0, t - SELF.SPLIT)
		var sep: float = 30.0 * u + 0.5 * 1500.0 * u * u
		var rot: float = hf.spin * u * u
		return { dx = ux * slip + hf.s * nx * sep, dy = uy * slip + hf.s * ny * sep, rot = rot, sep = sep }

	func moved(hf: Dictionary, pl: Dictionary, q: Array) -> Array:
		var c := M.cos(pl.rot)
		var s := M.sin(pl.rot)
		var lx: float = q[0] - hf.mx
		var ly: float = q[1] - hf.my
		return [hf.mx + lx * c - ly * s + pl.dx, hf.my + lx * s + ly * c + pl.dy]

	func rim_shade(x: float, y: float) -> int:
		var d: float = (x - _ax) * _mx + (y - _ay) * _my
		if d < _deep:
			if d < 2.0:
				_p0.light(x, y, PAL[5], 0.4 * _heat * (1.0 - d / 2.0))
			return _rim[maxi(0, int(floor(d)))]
		return ink

	func update(dt: float) -> void:
		t += dt
		var sp := SELF.speed_at(t)
		var e := SELF.edge_at(t)
		if not entered and t >= SELF.T0:
			entered = true
			lights.add(4, 4, 60, PAL[5], 0.6, 0.25)
		acc += sp * dt * 0.035
		while acc > 1.0:
			acc -= 1.0
			var y: float = R.range(4.0, LIB.H - 4.0)
			var x: float = SELF.x_at(e, y) - 1.0
			var a0: float = PI + R.range(-0.1, 0.6)
			var nn: int = R.int_r(5, 10)
			if x < 0.0 or x >= LIB.W:
				continue
			for i in nn:
				var a: float = a0 + R.range(-0.75, 0.75)
				var v: float = R.range(0.2, 1.0) * (140.0 + 0.22 * sp)
				ps.spawn(SIM.P.SPARK, x, y + R.range(-2.0, 2.0), M.cos(a) * v, M.sin(a) * v, R.range(0.15, 0.4))
				if R.chance(0.4):
					ps.spawn(SIM.P.MOTE, x, y, M.cos(a) * v * 0.45, M.sin(a) * v * 0.45 - 20.0, R.range(0.2, 0.5), PAL[6] if R.chance(0.5) else PAL[5], 0.7)
			lights.add(x, y, R.range(30.0, 46.0), PAL[5], 0.35, 0.14)
		if not tipped and t >= SELF.CUT + SELF.CSW:
			tipped = true
			for i in 12:
				var a: float = M.atan2(uy, ux) + R.range(-0.5, 0.5)
				var v: float = R.range(150.0, 400.0)
				ps.spawn(SIM.P.SPARK, B[0] - ux * 2.0, B[1] - uy * 2.0, M.cos(a) * v, M.sin(a) * v, R.range(0.12, 0.35))
			for i in 18:
				var k: float = R.range(0.1, 1.0)
				var x: float = A[0] + (B[0] - A[0]) * k
				var y: float = A[1] + (B[1] - A[1]) * k
				var s: int = R.sign_r()
				var v: float = R.range(30.0, 100.0)
				var col: int = PAL[5] if R.chance(0.5) else PAL[4]
				ps.spawn(SIM.P.MOTE, x, y, s * nx * v + ux * 20.0, s * ny * v - 10.0, R.range(0.25, 0.55), col, 0.6)
			for i in 5:
				lights.add(A[0] + (B[0] - A[0]) * (i + 0.5) / 5.0, A[1] + (B[1] - A[1]) * (i + 0.5) / 5.0, 46, PAL[5], 0.45, 0.3)
		if not split and t >= SELF.SPLIT:
			split = true
			for i in 46:
				var k: float = R.range(0.0, 1.0)
				var x: float = A[0] + (B[0] - A[0]) * k
				var y: float = A[1] + (B[1] - A[1]) * k
				var s: int = R.sign_r()
				var v: float = R.range(80.0, 320.0)
				var a: float = M.atan2(s * ny, s * nx) + R.range(-0.7, 0.7)
				ps.spawn(SIM.P.SPARK, x, y, M.cos(a) * v, M.sin(a) * v, minf(R.range(0.15, 0.45), end - t))
			for i in 6:
				lights.add(A[0] + (B[0] - A[0]) * (i + 0.5) / 6.0, A[1] + (B[1] - A[1]) * (i + 0.5) / 6.0, 56, PAL[5], 0.5, 0.35)
		ps.update(dt)
		lights.update(dt)

	func draw(p0, tt: float, o: Dictionary) -> void:
		var p = LIB.clip_to(p0)
		if t < SELF.CUT + SELF.CSW + SELF.CHOLD + 0.02 or t < SELF.SLIP:
			var e := SELF.edge_at(t)
			var sp := SELF.speed_at(t)
			var ls: float = M.clamp(sp * 0.0065, 1.5, 8.0)
			var echo: float = M.clamp(sp / 900.0) * 0.6
			for y in LIB.H:
				var xe: float = SELF.x_at(e, y + 0.5)
				var ia: int = clampi(int(floor(xe - (ls + 10.0) / SELF.CS)), 0, LIB.W)
				var ib: int = clampi(int(ceil(xe + SELF.HALO / SELF.CS)), 0, LIB.W)
				if ia > 0:
					LIB.rect(p0, 0, y, ia, 1, ink)
				for x in range(ia, ib):
					var d: float = (xe - (x + 0.5)) * SELF.CS
					if d < 0.0:
						var u: float = 1.0 + d / SELF.HALO
						p0.light(x, y, PAL[5], 0.32 * u * u)
						if d > -4.0:
							p0.light(x, y, C.WHITE, 0.3 * M.pow(1.0 + d / 4.0, 2.0))
						continue
					if d < 1.0:
						p0.px(x, y, C.WHITE)
					elif d < 2.0:
						p0.px(x, y, PAL[6])
					else:
						var q: float = (d - 2.0) / ls
						p0.px(x, y, PAL[5] if q < 0.3 else (PAL[4] if q < 0.55 else (PAL[3] if q < 0.8 else (PAL[2] if q < 1.0 else ink))))
						if echo > 0.0 and absf(d - ls - 7.0) < 0.5 and (x + y) % 3 == 0:
							p0.dot(x, y, PAL[4], echo)
					if d < ls + 2.0:
						p0.light(x, y, PAL[5], 0.3 * (1.0 - d / (ls + 2.0)))
		if t >= SELF.SLIP:
			var heat: float = 1.0 - M.clamp((t - SELF.CUT - 0.05) / 0.5)
			for hf in halves:
				var pl := place_of(hf)
				var pts := []
				for q in hf.pts:
					pts.append(moved(hf, pl, q))
				var a := moved(hf, pl, A)
				var b := moved(hf, pl, B)
				var c := M.cos(pl.rot)
				var sn := M.sin(pl.rot)
				var mx: float = hf.s * (nx * c - ny * sn)
				var my: float = hf.s * (nx * sn + ny * c)
				_rim = [C.WHITE if heat > 0.55 else (PAL[6] if heat > 0.25 else PAL[5]), PAL[6] if heat > 0.4 else PAL[4], PAL[5] if heat > 0.3 else PAL[3], PAL[4] if heat > 0.3 else ink]
				_deep = M.clamp(1.0 + pl.sep * 0.5, 1.0, 4.0)
				_ax = a[0]
				_ay = a[1]
				_mx = mx
				_my = my
				_heat = heat
				_p0 = p0
				LIB.fill_convex(p0, pts, rim_shade)
				if heat > 0.0:
					for i in 8:
						var k: float = (i + 0.5) / 8.0
						p.glow(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, 12.0 + pl.sep * 0.15, PAL[5], 0.3 * heat)
		var u: float = t - SELF.CUT
		if u >= 0.0 and u < SELF.CSW + SELF.CHOLD + SELF.CTRAIL + 0.25:
			var head: float = LC * M.ease("outExpo", M.clamp(u / SELF.CSW))
			var tail: float = LC * M.smooth(SELF.CSW + SELF.CHOLD, SELF.CSW + SELF.CHOLD + SELF.CTRAIL, u)
			var age: float = M.clamp(u / (SELF.CSW + SELF.CHOLD + SELF.CTRAIL))
			var wc: float = 3.6 * (1.0 - (tail / LC) * 0.55)
			var span: float = head - tail
			var sna: float = absf(nx)
			if span > 1.0 and tail < LC - 1.0 and t < SELF.SPLIT:
				for y in LIB.H:
					var x0: float = A[0] + ((y + 0.5 - A[1]) * ux) / uy
					var hw: float = (wc + 1.0) / sna
					for x in range(maxi(0, int(floor(x0 - hw))), mini(LIB.W, int(ceil(x0 + hw)))):
						var ppx: float = x + 0.5 - A[0]
						var ppy: float = y + 0.5 - A[1]
						var s: float = ppx * ux + ppy * uy
						var v: float = (s - tail) / span
						if v < 0.0 or v > 1.0:
							continue
						var w: float = wc * M.pow(M.sin(PI * M.pow(v, 2.2)), 0.6)
						if w < 0.35:
							continue
						var q: float = absf(ppx * nx + ppy * ny) / w
						if q > 1.0:
							continue
						var ci: int = 0 if (q < 0.34 and age < 0.5) else int(M.jround(q * (n - 1) * 0.75 + age * 2.4 - v * 0.8 + 0.4))
						p0.dot(x, y, PAL[n - 1 - clampi(ci, 0, n - 1)], minf(1.0, v / 0.4))
						if q < 0.5:
							p0.light(x, y, PAL[5], 0.4 * (1.0 - age))
			if tail > 2.0 and t < SELF.SPLIT:
				var s := 0.0
				while s < tail:
					p.dot(A[0] + ux * s, A[1] + uy * s, PAL[5], 0.7 * (0.4 + (0.6 * s) / LC))
					s += 1.6
			if u < 0.3:
				var hx: float = A[0] + ux * head
				var hy: float = A[1] + uy * head
				p.glow(hx, hy, 46, PAL[4], 0.55 * (1.0 - u / 0.3))
			var g: float = u - SELF.CSW * 0.6
			if g > 0.0 and g < 0.24:
				SIM.sparkle(p, B[0] - ux * 3.0, B[1] - uy * 3.0, 11.0 * M.ease("outBack", minf(1.0, g / 0.05)) * (1.0 - g / 0.24), PAL[6], PAL[4], 0.7)
		ps.draw(p)
		lights.draw(p)
