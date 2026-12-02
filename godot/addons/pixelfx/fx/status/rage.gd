const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Rage",
	desc = "Seething: the body judders on every heartbeat, an anger mark throbs at the temple, eyes burn, steam jets off the head, stress lines flash out and the floor cracks hot underfoot.",
	tags = ["status", "rage", "berserk", "anger", "buff", "loop"],
	size = Vector2i(80, 80),
	origin = Vector2i(40, 70),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#1a0208", "#4a0612", "#8a0c1c", "#c81828", "#ff3040", "#ff7a7a", "#ffc8c8", "#ffffff"],
		heat = ["#5a0a0a", "#c8281a", "#ff7a2a", "#ffd27a"],
		steam = "#f2e8ee",
		seed = 6,
	},
}

const SEETHE := { turn = 1.0, crouch = 4, fx = -13, fy = -19, bx = 13, by = -19, ffx = -8, fbx = 9 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, SEETHE],
		[0.05, { turn = 1.0, crouch = 6, fx = -13, fy = -23, bx = 13, by = -23, ffx = -8, fbx = 9 }, "snap"],
		[0.17, SEETHE, "snap"],
		[0.29, { turn = 1.0, crouch = 5, fx = -13, fy = -23, bx = 13, by = -23, ffx = -8, fbx = 9 }, "snap"],
		[0.4, SEETHE, "snap"],
		[1.2, SEETHE],
	],
}

const D := 1.2
const LUB := 0.05
const DUB := 0.29
const G := 760.0

static var BROW: int = C.rgb(38, 23, 31)
static var GRIT: int = C.rgb(114, 94, 106)

const MARK_SMALL := ["..#.#..", "..#.#..", "##...##", ".......", "##...##", "..#.#..", "..#.#.."]
const MARK_BIG := ["...#.#...", "...#.#...", "..##.##..", "###...###", ".........", "###...###", "..##.##..", "...#.#...", "...#.#..."]

static func pulse(t: float, at: float, w := 0.06) -> float:
	var q := fmod(fmod(t - at, D) + D + D / 2.0, D) - D / 2.0
	return M.exp(-M.pow(q / w, 2.0))

static func beat(t: float) -> float:
	return pulse(t, LUB) + 0.65 * pulse(t, DUB)

static func since(t: float, at: float) -> float:
	return L.wpos(t - at, D)

static func shaking(t: float) -> bool:
	return since(t, LUB - 0.02) < 0.13 or since(t, DUB - 0.02) < 0.09

static func actor_alpha(t: float, _o: Dictionary) -> float:
	return 0.0 if shaking(t) else 1.0

static func cracks(a: Dictionary, seed: int) -> Array:
	var S := L.shape(a)
	var last: Array = S.rows[S.h - 1]
	var R := RNG.Rng.new(seed * 31 + 7)
	var out: Array = []
	var starts := [[a.x + last[0] + 2, -1], [a.x + last[1] - 1, 1], [a.x + (last[0] + last[1]) / 2.0, -1], [a.x + (last[0] + last[1]) / 2.0 + 1, 1]]
	for st in starts:
		var x: float = st[0]
		var dir: int = st[1]
		var y := 0.5
		var pts: Array = [[x, y]]
		var n := R.int_r(5, 9)
		for i in n:
			x += dir * R.range(1.2, 2.4)
			y = M.clamp(y + R.range(-0.9, 0.9), 0.0, 2.5)
			pts.append([x, y])
			if i > 1 and R.chance(0.3):
				out.append([[x, y], [x + dir * R.range(1, 2), M.clamp(y + R.sign_r() * R.range(0.6, 1.4), 0.0, 3.0)]])
		out.append(pts)
	return out

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var Hh := C.fit(o.heat, 4)
	var a: Dictionary = o.actor
	var b := beat(t)
	var stamp := M.exp(-since(t, LUB) / 0.18)
	FLY.cycle(t, D, 9, o.seed + 2, func(r) -> float: return r.range(0.7, 1.1), func(age: float, life: float, r, _i: int) -> void:
		var u := age / life
		var x0: float = r.range(-16, 16)
		var y: float = a.y + r.range(10, 40) - age * r.range(14, 22)
		var len: float = r.range(6, 11)
		var ph: float = r.range(0, M.TAU)
		var k := M.sin(PI * u) * 0.55
		for d in range(0, int(ceil(len))):
			p.dot(x0 - len / 2.0 + d, y + int(M.jround(M.sin(d * 0.9 + ph + age * 12.0) * 0.8)), F[2] if d % 3 else F[1], k * (1.0 - absf(d / len - 0.5) * 1.4)))
	p.shade(-30, -4, 30, 8, func(x: float, y: float, out) -> void:
		var d := sqrt(M.pow(x / 28.0, 2.0) + M.pow((y - 0.5) / 4.5, 2.0))
		if d < 1.0:
			out.l = F[3]
			out.k = (0.2 + 0.3 * b) * (1.0 - d) * (1.0 - d))
	var heat := 0.25 + 0.75 * stamp
	for pts in cracks(a, o.seed):
		for i in range(1, pts.size()):
			var p0: Array = pts[i - 1]
			var p1: Array = pts[i]
			var far: float = float(i) / pts.size()
			var c: int = Hh[3] if heat * (1.0 - far * 0.6) > 0.6 else (Hh[2] if heat * (1.0 - far * 0.5) > 0.35 else Hh[1])
			p.line(p0[0], p0[1], p1[0], p1[1], c)
			if i % 2:
				p.glow(p1[0], p1[1], 4, Hh[2], 0.25 * heat * (1.0 - far * 0.5))

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var Hh := C.fit(o.heat, 4)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	var b := beat(t)
	var steam: int = C.hex(o.steam)
	var shk := shaking(t)
	var dx := 0
	if shk:
		dx = 1 if int(floor(t * 60.0)) % 2 else -1
	var dy := -1 if shk and since(t, LUB - 0.02) < 0.06 else 0
	for bp in S.body:
		var mx: int = bp[0]
		var my: int = bp[1]
		var c := L.color_at(a, mx, my)
		var l := C.luma(c)
		var skin: bool = l > 0.55 and (c & 255) > ((c >> 16) & 255) + 30
		if skin:
			p.px(a.x + mx + dx, a.y + my + dy, C.mix(c, F[4], 0.22 + 0.3 * b))
		elif shk:
			p.px(a.x + mx + dx, a.y + my + dy, c)
	for e in L.eyes(a):
		var ex: float = a.x + dx
		var ey: float = a.y + dy
		var inner := 1 if (e.x0 + e.x1) / 2.0 < a.w / 2.0 else -1
		for px in e.px:
			p.px(ex + px[0], ey + px[1], F[7] if px[1] == e.y0 else (F[6] if px[1] == e.y0 + 1 else F[4]))
		var xi: int = e.x1 if inner > 0 else e.x0
		var xo: int = e.x0 if inner > 0 else e.x1
		p.px(ex + xo - inner, ey + e.y0 - 2, BROW)
		p.px(ex + xo, ey + e.y0 - 2, BROW)
		p.px(ex + xi, ey + e.y0 - 1, BROW)
		p.glow(ex + (e.x0 + e.x1 + 1) / 2.0, ey + e.y0 + 1, 5, F[5], 0.35 + 0.35 * b)
	var big: bool = pulse(t, LUB + 0.02, 0.05) > 0.35 or pulse(t, DUB + 0.02, 0.04) > 0.6
	var mx: float = a.x + a.w * 0.86 + dx
	var my: float = a.y + 3 + dy
	var mark := L.bitmap(MARK_BIG if big else MARK_SMALL)
	L.icon(p, mx, my, 5, mark, [F[0], F[3], F[4], F[5]])
	p.px(mx - (3.0 if big else 2.0), my - (3.0 if big else 2.0), F[6])
	p.glow(mx, my, 8, F[4], 0.25 + 0.4 * b)
	for burst in [[LUB + 0.04, 7, 1.0], [DUB + 0.04, 4, 0.75]]:
		var at: float = burst[0]
		var n: int = burst[1]
		var power: float = burst[2]
		for side in [-1.0, 1.0]:
			for i in n:
				var age := since(t, at + i * 0.016)
				var life := 0.22 + 0.12 * RNG.rand(i, side, 3)
				if age >= life:
					continue
				var u := age / life
				var ang: float = -PI / 2.0 + side * (0.5 + 0.2 * RNG.rand(i, side, 5))
				var sp := (90.0 + 40.0 * RNG.rand(i, side, 7)) * power
				var x: float = side * a.w * 0.36 + M.cos(ang) * L.travel(sp, 0.0, 7.0, age)
				var y: float = a.y + 3 + M.sin(ang) * L.travel(sp, 0.0, 7.0, age) - 8.0 * age
				var rad: float = (1.0 + 3.2 * sqrt(u)) * (0.8 + 0.4 * RNG.rand(i, side, 9))
				var k := minf(1.0, u * 12.0) * M.pow(1.0 - u, 2.0)
				p.disc(x, y, rad, steam, 0.7 * k)
				p.disc(x - rad * 0.2, y - rad * 0.25, rad * 0.6, C.WHITE, 0.6 * k)
				if u < 0.3:
					p.dot(x, y, C.WHITE, 1.0 - u / 0.3)
	for ring in [[LUB, 8, 7.0], [DUB, 6, 5.0]]:
		var at: float = ring[0]
		var n: int = ring[1]
		var ln: float = ring[2]
		var age := since(t, at)
		if age > 0.2:
			continue
		var k := age / 0.2
		for i in n:
			var ang: float = -PI / 2.0 + ((i + 0.5) / n - 0.5) * 4.4
			var r0 := 15.0 + 6.0 * k
			var ca := M.cos(ang)
			var sa := M.sin(ang)
			var cx := 0.0
			var cy: float = a.y + 12
			var pts: Array = []
			for j in 4:
				var r := r0 + (j / 3.0) * ln
				var off := 1.3 if j % 2 else -0.4
				pts.append([cx + ca * r - sa * off, cy + sa * r + ca * off])
			p.polyline(pts, func(u: float, _v: float) -> int: return F[7] if u > 0.66 else (F[5] if u > 0.33 else F[4]), 1.2 - k)
			p.glow_line(pts[0][0], pts[0][1], pts[3][0], pts[3][1], 3, F[4], 0.3 * (1.0 - k))
	var st := since(t, LUB)
	for i in 10:
		var life := 0.5 + 0.5 * RNG.rand(i, 11)
		var age := st - 0.02 * RNG.rand(i, 12)
		if age < 0.0 or age > life:
			continue
		var x: float = (RNG.rand(i, 13) - 0.5) * 30.0 + M.sin(age * 9.0 + i) * 1.5 * age
		var y: float = -1.0 + L.travel(-(40.0 + 50.0 * RNG.rand(i, 14)), -20.0, 1.6, age)
		L.ember(p, x, y, age / life, [Hh[3], Hh[2], Hh[1]], age + i)
	for i in 12:
		var vx := (RNG.rand(i, 21) - 0.5) * 90.0
		var vy := -(40.0 + 70.0 * RNG.rand(i, 22))
		var tt := st
		var x: float = (RNG.rand(i, 23) - 0.5) * 18.0 + vx * tt
		var y: float = -1.0 + vy * tt + 0.5 * G * tt * tt
		if tt > 0.6 or y > 0.0:
			continue
		p.px(x, y, F[2] if i % 3 else GRIT)
	p.glow(0, a.y + 10, 26, F[4], 0.12 + 0.4 * b)
	p.glow(0, a.y + 22, 34, F[3], 0.08 + 0.18 * b)
