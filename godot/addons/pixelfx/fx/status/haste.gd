const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Haste",
	desc = "Sped up: striped after-images stream out behind, speed lines whip past, dust kicks off the heels and the leading edge catches the wind. Faces right.",
	tags = ["status", "haste", "speed", "fast", "buff", "directional", "loop"],
	size = Vector2i(100, 56),
	origin = Vector2i(64, 48),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#4c25ab", "#773ae4", "#5b6cff", "#5eb0ff", "#a3dcff", "#ccf6ff", "#ffffff"], dust = "#8a8090", seed = 4 },
}

const RUN := { turn = 0.25, lean = 4 }

const ACT := {
	onBody = true,
	follow = 0,
	poses = [
		[0.0, { turn = 0.25, lean = 4, crouch = 3, ffx = 12, ffy = -5, fbx = -10, fby = -8, toeB = true, fx = -7, fy = -19, bx = 12, by = -27 }],
		[0.1, { turn = 0.25, lean = 4, crouch = 1, ffx = 4, ffy = -8, fbx = -1, fby = -5, fx = 3, fy = -18, bx = 5, by = -19 }, "snap"],
		[0.2, { turn = 0.25, lean = 4, crouch = 3, ffx = -10, ffy = -8, toeF = true, fbx = 12, fby = -5, fx = 14, fy = -27, bx = -5, by = -19 }, "snap"],
		[0.3, { turn = 0.25, lean = 4, crouch = 1, ffx = -1, ffy = -5, fbx = 4, fby = -8, fx = 5, fy = -19, bx = 3, by = -18 }, "snap"],
		[0.4, { turn = 0.25, lean = 4, crouch = 3, ffx = 12, ffy = -5, fbx = -10, fby = -8, toeB = true, fx = -7, fy = -19, bx = 12, by = -27 }, "snap"],
		[0.5, { turn = 0.25, lean = 4, crouch = 1, ffx = 4, ffy = -8, fbx = -1, fby = -5, fx = 3, fy = -18, bx = 5, by = -19 }, "snap"],
		[0.6, { turn = 0.25, lean = 4, crouch = 3, ffx = -10, ffy = -8, toeF = true, fbx = 12, fby = -5, fx = 14, fy = -27, bx = -5, by = -19 }, "snap"],
		[0.7, { turn = 0.25, lean = 4, crouch = 1, ffx = -1, ffy = -5, fbx = 4, fby = -8, fx = 5, fy = -19, bx = 3, by = -18 }, "snap"],
		[0.8, { turn = 0.25, lean = 4, crouch = 3, ffx = 12, ffy = -5, fbx = -10, fby = -8, toeB = true, fx = -7, fy = -19, bx = 12, by = -27 }, "snap"],
		[0.9, { turn = 0.25, lean = 4, crouch = 1, ffx = 4, ffy = -8, fbx = -1, fby = -5, fx = 3, fy = -18, bx = 5, by = -19 }, "snap"],
		[1.0, { turn = 0.25, lean = 4, crouch = 3, ffx = -10, ffy = -8, toeF = true, fbx = 12, fby = -5, fx = 14, fy = -27, bx = -5, by = -19 }, "snap"],
		[1.1, { turn = 0.25, lean = 4, crouch = 1, ffx = -1, ffy = -5, fbx = 4, fby = -8, fx = 5, fy = -19, bx = 3, by = -18 }, "snap"],
		[1.2, { turn = 0.25, lean = 4, crouch = 3, ffx = 12, ffy = -5, fbx = -10, fby = -8, toeB = true, fx = -7, fy = -19, bx = 12, by = -27 }, "snap"],
	],
}

const D := 1.2

static func levels(a: Dictionary) -> Array:
	var S := L.shape(a)
	var out: Array = []
	for bp in S.body:
		var v := C.luma(L.color_at(a, bp[0], bp[1]))
		out.append([bp[0], bp[1], 1 if v < 0.24 else (2 if v < 0.66 else 3)])
	return out

static func lines(p, F: Array, a: Dictionary, t: float, seed: int, front: bool) -> void:
	FLY.cycle(t, D, 5 if front else 11, seed + (9 if front else 7), func(r) -> float: return r.range(0.12, 0.26), func(age: float, life: float, r, _i: int) -> void:
		var u := age / life
		var y: float = a.y + r.range(2, a.h - 3)
		var len: float = r.range(10, 26) * (0.7 if front else 1.0)
		var x: float = r.range(-14, 4) - age * r.range(160, 240)
		for d in range(0, int(ceil(len))):
			if d > len * 0.45 and d % 2:
				continue
			p.dot(x + d, y, F[6] if d < 2 else (F[5] if d < len * 0.4 else F[3]), (1.0 - d / len) * (1.0 - u) * (0.7 if front else 1.1))
		p.light(x, y, F[4], 0.4 * (1.0 - u)))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 7)
	var a: Dictionary = o.actor
	var lv := levels(a)
	var S := L.shape(a)
	var f := int(floor(t * 30.0))
	for g in range(3, 0, -1):
		var dx := -g * 14 - int(M.jround(RNG.rand(f >> 1, g, 3) * 1.6))
		var every: int = [0, 3, 4, 0][g]
		var ghost: int = F[5 - g]
		p.outline(a.mask, a.x + dx, a.y, func(mx: int, my: int) -> int:
			return 0 if (g == 3 and (mx + my) % 2 != 0) else ghost)
		if every:
			for e in lv:
				var x: int = e[0]
				var y: int = e[1]
				var v: int = e[2]
				if L.wpos(y + f, every) != 0.0:
					continue
				p.px(a.x + x + dx, a.y + y, F[maxi(0, mini(6, 5 - g + v - 2))])
		p.glow(a.x + a.w / 2.0 + dx, a.y + a.h * 0.45, 16, F[3], 0.12 * (1.0 - g * 0.25))
	for sd in S.side:
		var x: int = sd[0]
		var y: int = sd[1]
		var dir: int = sd[2]
		if dir > 0 or (y + (f >> 1)) % 3 != 0:
			continue
		var len := 3 + int(floor(RNG.rand(y, f >> 1, 5) * 6.0))
		for d in range(1, len + 1):
			p.dot(a.x + x - d, a.y + y, F[5] if d < 3 else F[4], 1.0 - d / (len + 1.0))
	lines(p, F, a, t, o.seed, false)
	var dust: int = C.hex(o.dust)
	FLY.cycle(t, D, 12, o.seed + 5, func(r) -> float: return r.range(0.45, 0.7), func(age: float, life: float, r, i: int) -> void:
		var u := age / life
		var foot := -7.0 if i % 2 else 3.0
		var x: float = foot + L.travel(-r.range(50, 100), 0.0, 3.5, age)
		var y: float = -1.5 - L.travel(r.range(6, 18), 0.0, 3.5, age)
		var rad: float = r.range(2.6, 4.6) * (0.6 + 1.0 * u)
		var k := M.pow(1.0 - u, 1.2) * minf(1.0, u * 10.0)
		p.disc(x, y, rad, dust, k * 0.5)
		p.disc(x + rad * 0.05, y + rad * 0.08, rad * 0.74, dust, k * 0.62)
		p.disc(x - rad * 0.22, y - rad * 0.3, rad * 0.5, F[5], k * 0.25))

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 7)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	for sd in S.side:
		var x: int = sd[0]
		var y: int = sd[1]
		var dir: int = sd[2]
		if dir > 0 and RNG.rand(x, y, int(floor(t * 15.0))) < 0.85:
			p.px(a.x + x, a.y + y, F[6] if RNG.rand(y, int(floor(t * 15.0)), 2) < 0.3 else F[5])
	lines(p, F, a, t, o.seed, true)
	p.glow(-6, a.y + a.h * 0.5, 22, F[3], 0.16)
	p.glow(0, a.y + a.h * 0.45, 30, F[3], 0.16)
	p.glow(a.x + a.w, a.y + a.h * 0.5, 10, F[5], 0.12 + 0.06 * M.sin((t / D) * M.TAU * 3.0))
