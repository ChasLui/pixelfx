const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Stunned",
	desc = "Seeing stars: three spinning stars and two little birds circle the head on a tilted ring, ducking behind it and sweeping round in front, trailing glitter.",
	tags = ["status", "stun", "dizzy", "daze", "stars", "birds", "debuff", "loop"],
	size = Vector2i(60, 64),
	origin = Vector2i(30, 56),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#3a1e0c", "#8a4a12", "#d88a1c", "#f5c030", "#ffe36e", "#fff6c8", "#ffffff"],
		birds = ["#1a1422", "#6a7fae", "#b8c8e8", "#f4f8ff"],
		beak = "#ffae35",
		seed = 2,
	},
}

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 1.0, fx = -7, fy = -15, bx = 8, by = -15, ffx = -3, fbx = 4, x = -1, lean = -3, hx = -1 }],
		[0.5, { turn = 1.0, fx = -7, fy = -15, bx = 8, by = -15, ffx = -2, fbx = 4, x = 0, lean = 0, crouch = 2, hy = 1 }],
		[1.0, { turn = 1.0, fx = -7, fy = -15, bx = 8, by = -15, ffx = -3, fbx = 4, x = 1, lean = 3, hx = 1 }],
		[1.5, { turn = 1.0, fx = -7, fy = -15, bx = 8, by = -15, ffx = -3, fbx = 3, x = 0, lean = 0, crouch = 2, hy = 1 }],
		[2.0, { turn = 1.0, fx = -7, fy = -15, bx = 8, by = -15, ffx = -3, fbx = 4, x = -1, lean = -3, hx = -1 }],
	],
}

const D := 2.0
const TURNS := 2
const N := 5

const STAR7 := ["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", ".#...#."]

static func bird_shape(up: bool) -> Callable:
	var wing := [[-1, -1], [-1, -2], [-2, -2], [-2, -3], [-3, -3], [-3, -4]] if up else [[-1, 1], [-1, 2], [-2, 2], [-2, 3], [0, 1]]
	return func(dx: int, dy: int) -> String:
		var x := dx + 0.5
		var y := dy + 0.5
		if dx == 3 and dy == -2:
			return "e"
		if (dx == 5 or dx == 4) and dy == -1:
			return "b" if dx == 5 else "#"
		for w in wing:
			if w[0] == dx and w[1] == dy:
				return "w"
		if M.pow(x / 3.3, 2.0) + M.pow((y - 0.6) / 1.9, 2.0) <= 1.0 or M.pow(x - 2.8, 2.0) + M.pow(y + 1.2, 2.0) <= 1.7 * 1.7:
			return "#"
		if (dx == -4 and (dy == -1 or dy == 0)) or (dx == -5 and dy == -1):
			return "#"
		return ""

static func ring(t: float, a: Dictionary) -> Array:
	var cy: float = a.y + 2
	var rx: float = a.w * 0.62
	var ry := 4.5
	var out: Array = []
	for i in N:
		var th := M.TAU * ((TURNS * t) / D + i / float(N))
		var s := M.sin(th)
		out.append({ i = i, th = th, x = M.cos(th) * rx, y = cy + s * ry, near = s >= 0.0, depth = 0.5 + 0.5 * s, bird = i % 2 == 1, rx = rx, ry = ry, cy = cy })
	return out

static func draw1(p, t: float, o: Dictionary, layer: String) -> void:
	var F := C.fit(o.palette, 7)
	var Bd := C.fit(o.birds, 4)
	var a: Dictionary = o.actor
	var far := layer == "back"
	var dim := func(c: int) -> int: return C.mix(c, Bd[0], 0.3) if far else c
	var star7 := L.bitmap(STAR7)
	for it in ring(t, a):
		if it.near == far:
			continue
		if not it.bird:
			for k in range(1, 13):
				var th: float = it.th - k * 0.085
				var x: float = M.cos(th) * it.rx
				var y: float = it.cy - 1 + M.sin(th) * it.ry
				if (M.sin(th) >= 0.0) == far or RNG.rand(it.i, k, int(floor(((t / D) * TURNS + k * 0.37) * 9.0))) < 0.25:
					continue
				p.dot(x, y, dim.call(F[6] if k < 4 else (F[5] if k < 8 else F[4])), 1.1 - k / 13.0)
				if k < 6:
					p.light(x, y, F[4], 0.3 * (1.0 - k / 6.0))
		if it.bird:
			var up := int(floor(t * 8.0 + it.i * 0.5)) % 2 == 0
			var bob := M.sin((t / D) * M.TAU * 4.0 + it.i) * 0.7
			var flip: bool = it.near
			var rb := [Bd[0], dim.call(Bd[1]), dim.call(Bd[2]), dim.call(Bd[3])]
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				var pk := PackedInt32Array([101, 98, 119])
				var pv := PackedInt32Array([int(Bd[0]), int(dim.call(C.hex(o.beak))), int(dim.call(Bd[1]))])
				p._get_nat().khss_status_icon(p.C, PackedInt32Array(rb), L._DUMMY_BA, pk, pv, PackedInt32Array([p.w, p.h, p.ox, p.oy, 4, 7, 0, 0, 1, 1 if flip else 0, 3, 1 if up else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(it.x), float(it.y) - 3.0 + bob, 1.0, 1.0, 0.0, 0.0]))
			else:
				var f := bird_shape(up)
				var ins := func(dx: int, dy: int) -> String: return f.call(-dx, dy) if flip else f.call(dx, dy)
				L.icon(p, it.x, it.y - 3 + bob, 7, ins, rb, 1, { "e": Bd[0], "b": dim.call(C.hex(o.beak)), "w": dim.call(Bd[1]) })
		else:
			var spin: float = (t / D) * M.TAU * 3.0 + it.i
			var R: Array = [F[0], dim.call(F[3]), dim.call(F[4]), dim.call(F[5])]
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				if it.depth > 0.55:
					p._get_nat().khss_status_icon(p.C, PackedInt32Array(R), L._DUMMY_BA, L._DUMMY_I32, L._DUMMY_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 7, 0, 0, 1, 0, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(it.x), float(it.y) - 1.0, 1.0, 4.0 + 0.8 * float(it.depth), spin, 0.44]))
				else:
					p._get_nat().khss_status_icon(p.C, PackedInt32Array(R), L.pack_rows(STAR7), L._DUMMY_I32, L._DUMMY_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 5, 7, 7, 1, 0, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(it.x), float(it.y) - 1.0, 1.0, 1.0, 0.0, 0.0]))
			elif it.depth > 0.55:
				L.icon(p, it.x, it.y - 1, 7, L.shaped(L.star_shape(0.44), 4.0 + 0.8 * it.depth, spin), R)
			else:
				L.icon(p, it.x, it.y - 1, 5, star7, R)
			p.px(it.x, it.y - 1, F[5] if far else F[6])
			p.glow(it.x, it.y - 1, 11, F[4], 0.24 + 0.3 * it.depth)
			p.glow(it.x, it.y - 1, 4, F[6], 0.3 * it.depth)
			var fr := M.exp(-M.pow(M.atan2(M.sin(it.th - PI / 2.0), M.cos(it.th - PI / 2.0)) / 0.32, 2.0))
			if not far and fr > 0.08:
				SIM.flare(p, it.x, it.y - 1, 9.0 * fr, fr, [F[3], F[4], F[5], F[6]])

static func draw_back(p, t: float, o: Dictionary) -> void:
	draw1(p, t, o, "back")

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 7)
	var a: Dictionary = o.actor
	draw1(p, t, o, "front")
	FLY.cycle(t, D, 14, o.seed + 3, func(r) -> float: return r.range(0.25, 0.5), func(age: float, life: float, r, _i: int) -> void:
		var th: float = r.range(0, M.TAU)
		var u := age / life
		var x: float = M.cos(th) * a.w * r.range(0.45, 0.95)
		var y: float = a.y + 1 + M.sin(th) * 7.0 - r.range(0, 9)
		var arm := int(M.jround(r.range(1, 2.6) * M.sin(PI * u)))
		if arm < 1:
			p.dot(x, y, F[6], M.sin(PI * u) * 1.4)
		SIM.sparkle(p, x, y, arm, F[5], F[4], 0.35 * M.sin(PI * u)))
	p.glow(0, a.y + 1, 26, F[4], 0.13)
