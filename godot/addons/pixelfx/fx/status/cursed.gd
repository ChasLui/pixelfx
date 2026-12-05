const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Cursed",
	desc = "Hexed: violet smoke rises off the body in winding trails, a dark stain creeps up from the feet with a glowing edge, the eyes burn, a skull glitches in overhead.",
	tags = ["status", "curse", "hex", "dark", "debuff", "shadow", "loop"],
	size = Vector2i(64, 84),
	origin = Vector2i(32, 76),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#0c0612", "#1f0f2e", "#3a1a55", "#5e2a85", "#8a3fc0", "#b86ef0", "#e0b0ff", "#ffffff"], seed = 9 },
}

const HUNCH := { turn = 1.0, crouch = 4, lean = 3, hy = 1, fx = -7, fy = -33, bx = 8, by = -33, ffx = -3, fbx = 4 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, HUNCH],
		[0.6, { turn = 1.0, crouch = 5, lean = 3, hy = 1, fx = -7, fy = -33, bx = 8, by = -33, ffx = -3, fbx = 4 }],
		[1.2, { turn = 1.0, crouch = 4, lean = 2, hy = 1, fx = -7, fy = -33, bx = 8, by = -33, ffx = -3, fbx = 4 }],
		[1.8, { turn = 1.0, crouch = 5, lean = 3, hy = 1, fx = -7, fy = -33, bx = 8, by = -33, ffx = -3, fbx = 4 }],
		[2.4, HUNCH],
	],
}

const D := 2.4

const SKULL_ROWS := [
	"...#####...",
	".#########.",
	"###########",
	"##eee#eee##",
	"##eEe#eEe##",
	"##eee#eee##",
	"#####.#####",
	".####.####.",
	"..#######..",
	"..#.#.#.#..",
	"...#####...",
]

const IN := 0.5
const HOLD := 0.75
const OUT := 1.85
const GONE := 2.1

static func tide(t: float) -> float:
	return 0.3 + 0.12 * M.sin((t / D) * M.TAU)

static func reach(x: float, t: float, seed: int) -> float:
	return tide(t) + 0.13 * M.tile_fbm(x * 0.35, (t / D) * 4.0, 0.0, 4.0, seed, 2)

static func trails(p, F: Array, a: Dictionary, S: Dictionary, t: float, seed: int, front: bool) -> void:
	var spots := [[0.12, -1], [0.1, 1], [0.5, -1], [0.48, 1]]
	for j in spots.size():
		var q: float = spots[j][0]
		var side: int = spots[j][1]
		if (j % 2 == 0) != front:
			continue
		var my := int(M.jround(S.h * q))
		var row: Array = S.rows[my] if S.rows[my] != null else [0, 0]
		var x0: int = a.x + (row[0] if side < 0 else row[1] + 1)
		var y0: int = a.y + my
		var life := 1.6
		var n := 18
		for i in range(n - 1, -1, -1):
			var age := L.wpos(t - (float(i) / n) * D - j * 0.37, D)
			var tb := t - age
			var u := age / life
			if u >= 1.0:
				continue
			var sway := M.sin((tb / D) * M.TAU * 2.0 + j * 1.7) * 4.0 * minf(1.0, u * 1.6)
			var x: float = x0 + side * u * 7.0 + sway + (RNG.rand(i, j, 71) - 0.5) * 2.5 * u
			var y: float = y0 - age * 19.0 - 5.0 * u * u
			var rad: float = (1.3 + 3.6 * (1.0 - M.pow(1.0 - u, 3.0))) * (0.7 + 0.6 * RNG.rand(i, j, 72))
			var k := M.smooth(0.0, 0.12, u) * (1.0 - M.smooth(0.45, 1.0, u)) * (0.5 if front else 0.62)
			var c := C.mix(F[4] if RNG.rand(i, j, 70) < 0.5 else C.mix(F[4], F[3], 0.4), F[1], u * 0.85)
			p.disc(x, y, rad * 1.08, c, k * 0.4)
			p.disc(x + rad * 0.05, y + rad * 0.08, rad * 0.76, c, k * 0.55)
			p.disc(x - rad * 0.22, y - rad * 0.3, rad * 0.48, C.mix(c, F[6], 0.25), k * 0.38 * (1.0 - u * 0.6))
			if i % 3 == 0:
				p.glow(x, y, rad * 1.6, F[4], 0.08 * k)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	var last: Array = S.rows[S.h - 1]
	var cx: float = a.x + (last[0] + last[1] + 1) / 2.0
	var rx: float = (last[1] - last[0]) / 2.0 + 7.0 + 2.0 * M.sin((t / D) * M.TAU)
	var x := floorf(cx - rx - 1.0)
	while x <= cx + rx + 1.0:
		var q := absf(x + 0.5 - cx) / rx
		var n := RNG.rand(x, 31)
		if q <= 1.0 + n * 0.12:
			p.px(x, 0, F[4] if q > 0.8 else (F[3] if n < 0.2 else F[2]))
			if q < 0.85:
				p.px(x, 1, F[1])
			if q < 0.55 and n < 0.7:
				p.px(x, 2, F[1])
		x += 1.0
	L.floor_light(p, cx - rx - 6.0, -4.0, cx + rx + 6.0, 5.0, cx, 0.0, rx + 6.0, 4.0, F[4], 0.2)
	trails(p, F, a, S, t, o.seed, false)

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	var H: int = S.h
	var has_px: bool = a.get("pixels") != null and a.pixels.size() > 0
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		var sp: int = p._get_nat().khss_status_effects(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(F), S.body_xy, a.pixels if has_px else L._DUMMY_I32, S.mask_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 3, S.body.size(), int(a.x), int(a.y), int(S.w), H, 1 if has_px else 0, int(o.seed)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D]))
		if sp >= 0:
			var ly0 := sp & 0xFFFF
			var ly1 := sp >> 16
			if ly0 < p.frame.light_y0:
				p.frame.light_y0 = ly0
			if ly1 > p.frame.light_y1:
				p.frame.light_y1 = ly1
			p.frame.has_light = true
	else:
		var lv_cols := PackedFloat64Array()
		lv_cols.resize(S.w)
		for mx in S.w:
			lv_cols[mx] = reach(mx, t, o.seed)
		for bp in S.body:
			var mx: int = bp[0]
			var my: int = bp[1]
			var c := L.color_at(a, mx, my)
			var up := 1.0 - (my + 0.5) / H
			var lv := lv_cols[mx]
			if up > lv + 0.035:
				continue
			var x: float = a.x + mx
			var y: float = a.y + my
			if up > lv - 0.02:
				p.px(x, y, F[6])
			elif up > lv - 0.06:
				p.px(x, y, F[4])
			else:
				p.px(x, y, C.mix(F[1], F[3], M.clamp(C.luma(c) * 1.6)))
		for mx in S.w:
			var lv := lv_cols[mx]
			var my := int(floor((1.0 - lv) * H))
			if S.on.call(mx, my):
				p.glow(a.x + mx, a.y + my, 4, F[5], 0.14)
	for e in L.eyes(a):
		for px in e.px:
			p.px(a.x + px[0], a.y + px[1], F[7] if px[1] == e.y0 else F[5])
		p.glow(a.x + (e.x0 + e.x1 + 1) / 2.0, a.y + (e.y0 + e.y1 + 1) / 2.0, 5, F[5], 0.4)
	trails(p, F, a, S, t, o.seed, true)
	if t >= IN and t < GONE:
		var glitch: float = 1.0 - (t - IN) / (HOLD - IN) if t < HOLD else ((t - OUT) / (GONE - OUT) if t > OUT else 0.0)
		var f := int(floor(t * 30.0))
		var on: bool = glitch < 0.15 or RNG.rand(f, 3) > glitch * 0.6
		var x := 0.0
		var y: float = a.y - 12 + M.sin((t / D) * M.TAU * 2.0) * 1.2
		var skull := L.bitmap(SKULL_ROWS)
		if on:
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				var nat = p._get_nat()
				var sba := L.pack_rows(SKULL_ROWS)
				if glitch > 0.0:
					nat.khss_status_icon(p.C, PackedInt32Array([0, int(F[2]), int(F[2]), int(F[3])]), sba, L._DUMMY_I32, L._DUMMY_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 5, 7, 11, 11, 1, 0, 0, f]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x - 2.0, y, 0.7 * glitch, glitch, 0.0, 0.0]))
					nat.khss_status_icon(p.C, PackedInt32Array([0, int(F[6]), int(F[6]), int(F[6])]), sba, L._DUMMY_I32, L._DUMMY_I32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 5, 7, 11, 11, 1, 0, 0, f]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x + 2.0, y, 0.5 * glitch, glitch, 0.0, 0.0]))
				nat.khss_status_icon(p.C, PackedInt32Array([int(F[0]), int(F[4]), int(F[6]), int(F[7])]), sba, PackedInt32Array([101, 69]), PackedInt32Array([int(F[0]), int(F[7])]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 5, 8, 11, 11, 1, 0, 2, f]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, 1.0, glitch, 0.0, 0.0]))
			else:
				var tear := func(dx: float, dy: float) -> String:
					var row := int(dy) + 6
					var shift := 0
					if glitch > 0.0 and RNG.rand(f, row >> 1, 7) < glitch * 0.8:
						shift = int(M.jround((RNG.rand(f, row, 9) - 0.5) * 6.0 * glitch))
					return skull.call(dx - shift, dy)
				if glitch > 0.0:
					L.icon(p, x - 2, y, 7, tear, [0, F[2], F[2], F[3]], 0.7 * glitch)
					L.icon(p, x + 2, y, 7, tear, [0, F[6], F[6], F[6]], 0.5 * glitch)
				L.icon(p, x, y, 8, tear, [F[0], F[4], F[6], F[7]], 1, { "e": F[0], "E": F[7] })
			p.glow(x - 3, y - 1, 5, F[5], 0.6)
			p.glow(x + 3, y - 1, 5, F[5], 0.6)
			p.glow(x, y, 16, F[4], 0.24 + 0.3 * glitch)
		if glitch > 0.1:
			for k in 3:
				var ly: float = y - 5 + floor(RNG.rand(f, k, 11) * 11.0)
				var lx := int(M.jround((RNG.rand(f, k, 12) - 0.5) * 10.0))
				var len := 3.0 + floorf(RNG.rand(f, k, 13) * 8.0)
				p.line(lx - len / 2.0, ly, lx + len / 2.0, ly, F[6] if k % 2 else F[4], glitch)
	p.glow(0, a.y + H * (1.0 - tide(t)), 24, F[4], 0.2)
	p.glow(0, a.y + H * 0.45, 30, F[3], 0.12)
