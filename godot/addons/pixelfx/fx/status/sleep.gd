const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Sleep",
	desc = "Fast asleep: eyes shut, soft outlined Zs float up off the head one after another, swaying and growing as they rise, dream motes drift, a slow breathing glow.",
	tags = ["status", "sleep", "zzz", "rest", "debuff", "loop"],
	size = Vector2i(60, 82),
	origin = Vector2i(26, 74),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#1a1636", "#3c3a7a", "#6f78c8", "#a9b8f0", "#dfe6ff", "#ffffff"], seed = 3 },
}

const NOD := { turn = 0.9, crouch = 1, lean = 1, hy = 2, fx = -6, fy = -14, bx = 7, by = -14, ffx = -2, fbx = 3 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, NOD],
		[1.2, { turn = 0.9, crouch = 2, lean = 2, hy = 3, fx = -6, fy = -14, bx = 7, by = -14, ffx = -2, fbx = 3 }],
		[2.4, NOD],
	],
}

const D := 2.4
const NZ := 3

static var LID: int = C.rgb(38, 23, 31)

const ZS_ROWS := [
	["#####", "...#.", "..#..", ".#...", "#####"],
	["#######", ".....#.", "....#..", "...#...", "..#....", ".#.....", "#######"],
	[".#######.", "#########", "......##.", ".....##..", "....##...", "...##....", "..##.....", "#########", ".#######."],
	[".#########.", "###########", ".......###.", "......###..", ".....###...", "....###....", "...###.....", "..###......", ".###.......", "###########", ".#########."],
]

static func z_at(a: Dictionary, i: int, u: float) -> Dictionary:
	var side := 1.0 if i % 2 else 0.6
	var x0: float = a.x + a.w * 0.78
	var y0: float = a.y + 7
	var x: float = x0 + 13.0 * side * u + 2.5 * M.sin(M.TAU * 1.1 * u + i * 2.1)
	var y: float = y0 - 32.0 * (1.0 - M.pow(1.0 - u, 1.35))
	var size := 0 if u < 0.18 else (1 if u < 0.42 else (2 if u < 0.68 else 3))
	return { x = x, y = y, size = size, k = minf(1.0, u / 0.06) }

static func shut(p, a: Dictionary) -> void:
	for e in L.eyes(a):
		for px in e.px:
			p.px(a.x + px[0], a.y + px[1], e.skin)
		var y: float = a.y + e.y1 - 1
		for x in range(e.x0, e.x1 + 1):
			p.px(a.x + x, y, LID)
		p.px(a.x + e.x0 - 1, y - 1, LID)
		p.px(a.x + e.x1 + 1, y - 1, LID)

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 6)
	var a: Dictionary = o.actor
	var breath := 0.5 + 0.5 * M.sin((t / D) * M.TAU * 2.0)
	shut(p, a)
	p.glow(0, a.y + 10, 24, F[3], 0.1 + 0.1 * breath)
	FLY.cycle(t, D, 5, o.seed + 6, D, func(age: float, life: float, r, _i: int) -> void:
		var u := age / life
		var x: float = a.x + a.w * r.range(0.3, 1.1) + M.sin(u * M.TAU + r.next() * M.TAU) * 3.0
		var y: float = a.y + r.range(-6, 8) - u * 10.0
		var rad: float = r.range(3, 5) * (0.8 + 0.4 * u)
		var k := M.sin(PI * u)
		p.glow(x, y, rad * 2.4, F[3], 0.1 * k))
	FLY.cycle(t, D, 14, o.seed + 4, func(r) -> float: return r.range(1.2, 2), func(age: float, life: float, r, _i: int) -> void:
		var u := age / life
		var x: float = a.x + a.w * r.range(0.4, 1.1) + M.sin(age * 2.0 + r.next() * M.TAU) * 2.0
		var y: float = a.y + r.range(0, 10) - age * r.range(10, 18)
		var tw := M.sin(PI * u) * (0.6 + 0.4 * M.sin(age * 9.0 + r.next() * M.TAU))
		if tw < 0.15:
			return
		SIM.sparkle(p, x, y, 1 if (tw > 0.7 and r.next() < 0.4) else 0, F[4], F[3], 0.3 * tw)
		p.dot(x, y, F[5] if tw > 0.6 else F[4], tw * 1.3))
	var zs: Array = []
	for i in NZ:
		zs.append({ i = i, u = L.wpos(t - (i * D) / NZ, D) / D })
	zs.sort_custom(func(z1: Dictionary, z2: Dictionary) -> bool: return z1.u > z2.u)
	var glyphs: Array = []
	for rows in ZS_ROWS:
		glyphs.append(L.bitmap(rows))
	for z in zs:
		var i: int = z.i
		var u: float = z.u
		var g := z_at(a, i, u)
		if u > 0.9:
			var k := (u - 0.9) / 0.1
			for j in 7:
				var an := (j / 7.0) * M.TAU + i
				var d := 3.0 + 6.0 * sqrt(k)
				p.dot(g.x + M.cos(an) * d, g.y + M.sin(an) * d * 0.8, F[4] if j % 2 else F[5], 1.2 - k)
			p.glow(g.x, g.y, 10, F[3], 0.25 * (1.0 - k))
			continue
		for j in range(1, 7):
			var q := z_at(a, i, maxf(0.0, u - j * 0.025))
			if j % 2 == 0 or u - j * 0.025 < 0.05:
				continue
			p.dot(q.x - 1, q.y + 4 + q.size, F[3], (1.0 - j / 7.0) * 0.9)
		var old := u > 0.78
		var R: Array = [F[0], F[1], F[2], F[3]] if old else [F[1], F[2], F[3], F[4]]
		L.icon(p, g.x, g.y, 7, glyphs[g.size], R, g.k)
		if not old:
			p.px(g.x - 2 - g.size, g.y - 2 - g.size * 0.8, F[5])
		p.glow(g.x, g.y, 7 + g.size * 3, F[3], (0.12 if old else 0.26) * g.k)
