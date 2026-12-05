const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Charmed",
	desc = "Smitten: a big heart beats over the head, throwing a ring and a flush of light with every beat, little hearts float up, the eyes go pink and the cheeks blush.",
	tags = ["status", "charm", "love", "hearts", "debuff", "loop"],
	size = Vector2i(60, 76),
	origin = Vector2i(30, 68),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#3a0a1e", "#7a1238", "#c4245a", "#f04e86", "#ff8ab0", "#ffc8da", "#ffffff"], seed = 8 },
}

const SWOON := { turn = 1.1, fx = -2, fy = -28, bx = 2, by = -28, armsFront = true, ffx = -3, fbx = 4 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 1.1, fx = -2, fy = -28, bx = 2, by = -28, armsFront = true, ffx = -3, fbx = 4, lean = -2 }],
		[0.6, { turn = 1.1, fx = -2, fy = -28, bx = 2, by = -28, armsFront = true, ffx = -3, fbx = 4, lean = 0, crouch = 1 }],
		[1.2, { turn = 1.1, fx = -2, fy = -28, bx = 2, by = -28, armsFront = true, ffx = -3, fbx = 4, lean = 2 }],
		[1.8, { turn = 1.1, fx = -2, fy = -28, bx = 2, by = -28, armsFront = true, ffx = -3, fbx = 4, lean = 0, crouch = 1 }],
		[2.4, { turn = 1.1, fx = -2, fy = -28, bx = 2, by = -28, armsFront = true, ffx = -3, fbx = 4, lean = -2 }],
	],
}

const D := 2.4
const BEAT := 1.2

const HEART5 := [".#.#.", "#####", "#####", ".###.", "..#.."]
const HEART7 := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]

static func thump(ph: float) -> float:
	return M.exp(-M.pow((ph - 0.04) / 0.07, 2.0)) + 0.6 * M.exp(-M.pow((ph - 0.26) / 0.07, 2.0))

static func hearts(p, F: Array, a: Dictionary, t: float, seed: int, back: bool) -> void:
	var h5 := L.bitmap(HEART5)
	var h7 := L.bitmap(HEART7)
	FLY.cycle(t, D, 12, seed + 4, func(r) -> float: return r.range(1.3, 1.9), func(age: float, life: float, r, i: int) -> void:
		if (i % 3 == 0) != back:
			return
		var u := age / life
		var side := -1.0 if r.next() < 0.5 else 1.0
		var ph: float = r.range(0, M.TAU)
		var big: bool = r.next() < 0.3
		var x: float = side * r.range(4, 15) + M.sin(age * 4.0 + ph) * 2.2
		var y: float = a.y + r.range(8, 30) - age * r.range(14, 22)
		var k := minf(1.0, u * 6.0)
		if u > 0.88:
			var q := (u - 0.88) / 0.12
			SIM.sparkle(p, x, y, int(M.jround(2.0 * (1.0 - q))), F[5], F[4], 0.4 * (1.0 - q))
			return
		var R := [F[0], F[1], F[2], F[3]] if back else [F[0], F[2], F[3], F[4]]
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			var ba := L.pack_rows(HEART7 if big else HEART5)
			p._get_nat().khss_status_icon(p.C, PackedInt32Array(R), ba, L._DUMMY_I32, L._DUMMY_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 4, 7 if big else 5, 6 if big else 5, 1, 0, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, k, 1.0, 0.0, 0.0]))
		else:
			L.icon(p, x, y, 4, h7 if big else h5, R, k)
		if not back:
			p.px(x - (2.0 if big else 1.0), y - 1, F[6])
		p.glow(x, y, 6, F[3], (0.12 if back else 0.22) * k))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 7)
	var a: Dictionary = o.actor
	var ph := L.wpos(t, BEAT)
	var th := thump(ph)
	p.glow(0, a.y - 8, 26 + 8 * th, F[3], 0.16 + 0.22 * th)
	hearts(p, F, a, t, o.seed, true)

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 7)
	var a: Dictionary = o.actor
	var ph := L.wpos(t, BEAT)
	var th := thump(ph)
	for e in L.eyes(a):
		for px in e.px:
			p.px(a.x + px[0], a.y + px[1], F[3] if px[1] == e.y0 else F[2])
		p.px(a.x + e.x0, a.y + e.y0 + 1, F[6])
		var blush := C.mix(e.skin, F[3], 0.55)
		var outward := -1 if e.x0 < a.w / 2.0 else 1
		var bx: int = e.x0 - 1 if outward < 0 else e.x1
		p.px(a.x + bx, a.y + e.y1 + 1, blush)
		p.px(a.x + bx + 1, a.y + e.y1 + 1, blush)
	hearts(p, F, a, t, o.seed, false)
	var hx := 0.0
	var hy: float = a.y - 10
	var s := 5.6 * (1.0 + 0.24 * th)
	for pair in [[0.04, 1.0], [0.26, 0.6]]:
		var u: float = (ph - pair[0]) / 0.5
		if u < 0.0 or u > 1.0:
			continue
		var S1 := 5.6 * (1.25 + 1.3 * u)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			p._get_nat().khss_status_icon(p.C, PackedInt32Array([int(F[5] if u < 0.3 else F[4])]), L._DUMMY_BA, L._DUMMY_I32, L._DUMMY_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 3, 0, 0, 0, 1, 0, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, hx, hy, (1.0 - u) * pair[1] * 1.3, S1, u, 0.0]))
		else:
			var outer := L.shaped(L.heart_fn(), S1)
			var inner := L.shaped(L.heart_fn(), S1 - 1.3)
			var E := int(ceil(S1 * 1.2)) + 1
			for dy in range(-E, E + 1):
				for dx in range(-E, E + 1):
					if outer.call(dx, dy) != "" and inner.call(dx, dy) == "":
						p.dot(hx + dx, hy + dy, F[5] if u < 0.3 else F[4], (1.0 - u) * pair[1] * 1.3)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_status_icon(p.C, PackedInt32Array([int(F[0]), int(F[2]), int(F[3]), int(F[4])]), L._DUMMY_BA, L._DUMMY_I32, L._DUMMY_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, 9, 0, 0, 1, 0, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, hx, hy, 1.0, s, 0.0, 0.0]))
	else:
		L.icon(p, hx, hy, 9, L.shaped(L.heart_fn(), s), [F[0], F[2], F[3], F[4]])
	var gx := hx - int(M.jround(s * 0.55))
	var gy := hy - int(M.jround(s * 0.45))
	p.px(gx, gy, F[6])
	p.px(gx + 1, gy, F[5])
	p.px(gx, gy + 1, F[5])
	p.glow(hx, hy, 12 + 6 * th, F[4], 0.3 + 0.4 * th)
	if th > 0.5:
		SIM.sparkle(p, hx + s * 0.9, hy - s * 0.8, int(M.jround(3.0 * th)), F[5], F[4], 0.4 * th)
	FLY.cycle(t, D, 8, o.seed + 2, func(r) -> float: return r.range(0.3, 0.5), func(age: float, life: float, r, _i: int) -> void:
		var an: float = r.range(0, M.TAU)
		var d: float = r.range(8, 15)
		var u := age / life
		SIM.sparkle(p, hx + M.cos(an) * d, hy + M.sin(an) * d * 0.8, int(M.jround(1.6 * M.sin(PI * u))), F[5], F[4], 0.3 * M.sin(PI * u)))
