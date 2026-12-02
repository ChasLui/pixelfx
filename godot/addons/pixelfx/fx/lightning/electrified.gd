const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Electrified",
	desc = "Current runs through a character: arcs crawl over and leap across the body, sparks spit off, the body flares to an electric silhouette on each jolt, and the feet ground out.",
	tags = ["lightning", "electric", "status", "shock", "stun", "actor", "loop"],
	size = Vector2i(108, 92),
	origin = Vector2i(54, 76),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		seed = 5,
	},
}

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 0.9, crouch = 3, fx = -8, fy = -17, bx = 9, by = -17, ffx = -3, fbx = 4 }],
		[0.1, { turn = 1.1, crouch = 0, y = -1, fx = -13, fy = -36, bx = 13, by = -17, ffx = -4, fbx = 5 }, "snap"],
		[0.17, { turn = 0.7, crouch = 1, y = -1, fx = -13, fy = -16, bx = 13, by = -36, ffx = -4, fbx = 5 }, "snap"],
		[0.3, { turn = 0.9, crouch = 3, fx = -8, fy = -17, bx = 9, by = -17, ffx = -3, fbx = 4 }, "snap"],
		[0.733, { turn = 0.9, crouch = 3, fx = -8, fy = -17, bx = 9, by = -17, ffx = -3, fbx = 4 }],
		[0.733, { turn = 0.7, crouch = 1, y = -1, fx = -13, fy = -16, bx = 13, by = -36, ffx = -4, fbx = 5 }, "snap"],
		[0.8, { turn = 1.1, crouch = 0, y = -1, fx = -13, fy = -36, bx = 13, by = -17, ffx = -4, fbx = 5 }, "snap"],
		[0.93, { turn = 0.9, crouch = 3, fx = -8, fy = -17, bx = 9, by = -17, ffx = -3, fbx = 4 }, "snap"],
		[1.367, { turn = 0.9, crouch = 3, fx = -8, fy = -17, bx = 9, by = -17, ffx = -3, fbx = 4 }],
		[1.367, { turn = 1.1, crouch = 0, y = -1, fx = -13, fy = -36, bx = 13, by = -17, ffx = -4, fbx = 5 }, "snap"],
		[1.45, { turn = 0.7, crouch = 1, y = -1, fx = -13, fy = -16, bx = 13, by = -36, ffx = -4, fbx = 5 }, "snap"],
		[1.58, { turn = 0.9, crouch = 3, fx = -8, fy = -17, bx = 9, by = -17, ffx = -3, fbx = 4 }, "snap"],
		[2.0, { turn = 0.9, crouch = 3, fx = -8, fy = -17, bx = 9, by = -17, ffx = -3, fbx = 4 }],
	],
}

const FPS := 30.0
const N := 60
const P := 2.0
const JOLTS := [[3, 1.0], [22, 0.7], [41, 0.9]]

static func jolt(f: int):
	for e in JOLTS:
		if f >= e[0] and f < e[0] + 3:
			return { a = f - e[0], k = e[1] }
	return null

static func edge_of(A: Dictionary) -> Array:
	var m: Dictionary = A.mask
	var mw: int = m.w
	var mh: int = m.h
	var data: PackedByteArray = m.data
	var e := []
	for y in mh:
		for x in mw:
			if data[y * mw + x] == 0:
				continue
			var edge := x == 0 or y == 0 or x == mw - 1 or y == mh - 1
			if not edge:
				edge = data[y * mw + x - 1] == 0 or data[y * mw + x + 1] == 0 or data[(y - 1) * mw + x] == 0 or data[(y + 1) * mw + x] == 0
			if edge:
				e.append([A.x + x + 0.5, A.y + y + 0.5])
	return e

static func draw_back(p, t: float, o: Dictionary) -> void:
	var PAL := C.fit(o.palette, 8)
	var A: Dictionary = o.actor
	var f := int(floor(t * FPS + 1e-6)) % N
	var j = jolt(f)
	var r = RNG.rng(o.seed, 4, f)
	p.outline(A.mask, A.x, A.y, PAL[4] if j != null else (PAL[2] if r.next() < 0.5 else PAL[1]))
	p.glow(0.0, -18.0, 30.0, PAL[3], 0.55 * j.k if j != null else 0.16 + 0.1 * r.next())
	p.glow(0.0, -2.0, 22.0, PAL[4], 0.18)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL := C.fit(o.palette, 8)
	var S := C.ramp(o.sparks)
	var A: Dictionary = o.actor
	var E := edge_of(A)
	var f := int(floor(t * FPS + 1e-6)) % N
	var j = jolt(f)
	if j != null:
		var lift: float = [1.1, 0.6, -0.2][j.a] * j.k
		var ramp := [PAL[1], PAL[2], PAL[3], PAL[4], PAL[5], PAL[6], PAL[7]]
		for y in A.h:
			for x in A.w:
				var c: int = A.pixels[y * A.w + x]
				if c != 0:
					p.px(A.x + x, A.y + y, ramp[int(M.clamp(M.jround(0.4 + C.luma(c) * 6.0 + lift), 0.0, 6.0))])
		p.glow(0.0, -19.0, 26.0, PAL[5], 0.5 * j.k * (1.0 - j.a / 3.0))
	var r = RNG.rng(o.seed, 7, f >> 1)
	var n := 2 + (2 if j != null else r.int_r(0, 1))
	for i in n:
		var a: Array = r.pick(E)
		var ang: float = r.range(0.0, M.TAU)
		var d: float = r.range(6.0, 14.0)
		var b := [a[0] + M.cos(ang) * d, a[1] + M.sin(ang) * d]
		for k in 10:
			var cc: Array = r.pick(E)
			if sqrt((cc[0] - b[0]) * (cc[0] - b[0]) + (cc[1] - b[1]) * (cc[1] - b[1])) < 5.0 and sqrt((cc[0] - a[0]) * (cc[0] - a[0]) + (cc[1] - a[1]) * (cc[1] - a[1])) > 4.0:
				b = cc
		var kk: float = (0.75 if (f & 1) != 0 else 0.95) * r.range(0.6, 1.0)
		var bolt := LIB.zigzag(RNG.rng(o.seed, 8, f, i), a[0], a[1], b[0], b[1], 0.42, 0.35)
		LIB.crackle(p, bolt, kk, PAL, 0.4)
		for xy in E:
			if sqrt((xy[0] - a[0]) * (xy[0] - a[0]) + (xy[1] - a[1]) * (xy[1] - a[1])) < 3.5 or sqrt((xy[0] - b[0]) * (xy[0] - b[0]) + (xy[1] - b[1]) * (xy[1] - b[1])) < 3.0:
				p.px(xy[0] - 0.5, xy[1] - 0.5, PAL[5])
	if r.next() < (0.9 if j != null else 0.35):
		var s := r.sign_r()
		var x0 := s * r.range(3.0, 8.0)
		var bolt := LIB.zigzag(RNG.rng(o.seed, 9, f), x0, -1.5, x0 + s * r.range(5.0, 12.0), -0.5, 0.45, 0.3)
		LIB.crackle(p, bolt, 0.7, PAL, 0.35)
		p.glow(x0, -1.0, 10.0, PAL[5], 0.35)
	for e in JOLTS:
		var f0: int = e[0]
		var k: float = e[1]
		var age := fposmod(t - f0 / FPS, P)
		for i in 9:
			var q = RNG.rng(o.seed, 21, f0, i)
			var life: float = q.range(0.18, 0.4)
			if age >= life:
				continue
			var xy: Array = E[int(floor(q.next() * E.size()))]
			var ang: float = M.atan2(xy[1] + 19.0, xy[0]) + q.range(-0.7, 0.7)
			var sp: float = q.range(60.0, 150.0) * k
			var fl := LIB.flight(xy[0], xy[1], M.cos(ang) * sp, M.sin(ang) * sp - 30.0, age, { floor = 0.0 })
			LIB.spark(p, fl[0], fl[1], fl[2], fl[3], 1.0 - age / life, S)
	FLY.cycle(t, P, 8, o.seed + 3, func(g) -> float: return g.range(0.15, 0.3), func(age: float, life: float, q, _i: int) -> void:
		var xy: Array = E[int(floor(q.next() * E.size()))]
		var ang: float = M.atan2(xy[1] + 19.0, xy[0]) + q.range(-0.6, 0.6)
		var sp: float = q.range(50.0, 110.0)
		var fl := LIB.flight(xy[0], xy[1], M.cos(ang) * sp, M.sin(ang) * sp - 20.0, age, { floor = 0.0 })
		LIB.spark(p, fl[0], fl[1], fl[2], fl[3], 1.0 - age / life, S))
