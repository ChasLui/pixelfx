extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const BAYER := [0.03125, 0.53125, 0.15625, 0.65625, 0.78125, 0.28125, 0.90625, 0.40625, 0.21875, 0.71875, 0.09375, 0.59375, 0.96875, 0.46875, 0.84375, 0.34375]
const CROSS := [[1, 0], [-1, 0], [0, 1], [0, -1]]

const GLYPHS := [
	[".#.", "#.#", ".#.", ".#.", "#.#"],
	["#.#", "#.#", ".#.", "#.#", "#.#"],
	["##.", "#.#", "##.", "#..", "#.."],
	["#..", "#.#", "###", "#.#", "..#"],
	[".##", "#..", ".#.", "..#", "##."],
	["###", ".#.", "###", ".#.", ".#."],
	["#.#", "###", "#.#", "..#", "..#"],
	[".#.", ".##", ".#.", "##.", ".#."],
]

const SIGILS := [
	["..#..", ".#.#.", "#.#.#", "..#..", ".###.", "..#..", ".#.#."],
	["#...#", ".#.#.", "..#..", ".###.", "..#..", ".#.#.", "#...#"],
	["#....", "##...", "#.#..", "#..#.", "#.#..", "##...", "#...."],
	["..#..", "#.#.#", ".###.", "..#..", "..#..", ".#.#.", "#...#"],
	["#.#.#", "#.#.#", "#####", "..#..", "..#..", "..#..", ".###."],
	["#...#", "##.##", "#.#.#", "#...#", "#.#.#", "##.##", "#...#"],
	["..#..", ".#.#.", "#...#", ".#.#.", "..#..", "..#..", "..#.."],
	["#..#.", "#.#..", "##...", "#....", "##...", "#.#..", "#..#."],
]

static func _pack_i32(arr: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(arr.size())
	for i in arr.size():
		out[i] = int(arr[i])
	return out

static func _merge_ly(p, sp: int) -> void:
	if sp >= 0:
		var ly0 := sp & 0xFFFF
		var ly1 := sp >> 16
		if ly0 < p.frame.light_y0:
			p.frame.light_y0 = ly0
		if ly1 > p.frame.light_y1:
			p.frame.light_y1 = ly1
		p.frame.has_light = true

static func bayer(x: float, y: float) -> float:
	return BAYER[((int(floor(y)) & 3) << 2) | (int(floor(x)) & 3)]

static func tone(R: Array, I: float, x: float, y: float, lo := 0.06, sharp := 0.0):
	var b := bayer(x, y)
	if I < lo and b > I / lo:
		return 0
	var n := R.size() - 1
	var f := M.clamp(I) * n
	var i := int(floor(f))
	var q := M.clamp((f - i - 0.5) / (1.0 - sharp) + 0.5) if sharp > 0.0 else f - i
	if q > b:
		i = mini(n, i + 1)
	return R[i]

static func mote(p, x: float, y: float, vx: float, vy: float, c, size := 1.0, k := 1.0, glow := 0.4) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp == 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var ln := minf(16.0, 0.5 + sp * 0.026) * size
	var a := (k / 0.35) if k < 0.35 else 1.0
	if ln > 1.2:
		p.line(x - ux * ln, y - uy * ln, x - ux * ln * 0.35, y - uy * ln * 0.35, C.scale(c, 0.55), a)
	p.line(x - ux * ln * 0.4, y - uy * ln * 0.4, x, y, c, a)
	if glow > 0:
		p.glow(x, y, 2.5 + size, c, glow * k)

static func streak(p, x: float, y: float, vx: float, vy: float, c, a := 1.0, max_len := 7.0, glow := 0.4) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp == 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var L := M.clamp(sp / 30.0, 1.0, max_len)
	var d := L
	while d >= 0.0:
		var cc = C.WHITE if d < 1.0 else (c if d < L * 0.5 else C.scale(c, 0.6))
		p.dot(x - ux * d, y - uy * d, cc, (1.0 if d < L * 0.5 else 1.2 - d / L) * a)
		d -= 0.5
	if glow > 0:
		p.glow(x, y, 4.0, c, glow * a)

static func _arc_depth(L: float) -> int:
	if L <= 4.24:
		return 1
	return mini(5, int(M.jround(M.log2(L / 1.5))))

static func arc(r: RNG.Rng, x0: float, y0: float, x1: float, y1: float, opts := {}) -> Array:
	var jag: float = opts.get("jag", 0.3)
	var forks: int = opts.get("forks", 1)
	var fork_len: float = opts.get("forkLen", 0.5)
	var L := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
	var depth := _arc_depth(L)
	var main: Array = SH.bolt(r, x0, y0, x1, y1, { jag = jag, depth = depth })
	var out := [{ pts = main, w = 1.0 }]
	var k := 0
	while k < forks and main.size() > 3:
		if r.next() > 0.7:
			k += 1
			continue
		var i := 1 + int(floor(r.next() * (main.size() - 2)))
		var pt: Array = main[i]
		var prev: Array = main[i - 1]
		var a: float = M.atan2(pt[1] - prev[1], pt[0] - prev[0]) + (-1.0 if r.next() < 0.5 else 1.0) * (0.4 + r.next() * 0.6)
		var l: float = L * fork_len * (0.4 + 0.6 * r.next()) * (1.0 - float(i) / main.size())
		if l > 1.5:
			out.append({ pts = SH.bolt(r, pt[0], pt[1], pt[0] + M.cos(a) * l, pt[1] + M.sin(a) * l, { jag = jag * 1.1, depth = maxi(1, depth - 2) }), w = 0.55 })
		k += 1
	return out

static func _steps(paths: Array, fn: Callable) -> void:
	for path in paths:
		var pts: Array = path.pts
		for i in range(pts.size() - 1):
			var ax: float = pts[i][0]
			var ay: float = pts[i][1]
			var bx: float = pts[i + 1][0]
			var by: float = pts[i + 1][1]
			var l := maxf(1.0, sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)))
			var d := 0.0
			while d <= l:
				fn.call(ax + (bx - ax) * d / l, ay + (by - ay) * d / l, path, i, d == 0.0)
				d += 0.5

static func draw_arc(p, paths: Array, cols: Dictionary, k := 1.0, glow_k := 0.5) -> void:
	if k > 0.45:
		_steps(paths, func(x: float, y: float, path: Dictionary, _i: int, _first: bool) -> void:
			if path.w >= 1.0:
				for e in CROSS:
					p.dot(x + e[0] * 1.5, y + e[1] * 1.5, cols.halo, (k - 0.45) * 1.6))
	if k > 0.25:
		_steps(paths, func(x: float, y: float, path: Dictionary, _i: int, _first: bool) -> void:
			if path.w > 0.4:
				p.dot(x + 1, y, cols.body)
				p.dot(x, y + 1, cols.body))
	_steps(paths, func(x: float, y: float, path: Dictionary, i: int, first: bool) -> void:
		p.px(x, y, cols.core if path.w >= 1.0 and k > 0.3 else cols.body)
		if first and i % 3 == 0:
			p.glow(x, y, (9.0 if path.w >= 1.0 else 5.0) * (0.5 + k * 0.5), cols.glow, glow_k * k * path.w))

static func floor_ring(p, cx: float, cy: float, r: float, sy: float, c, a = 1.0, keep = null) -> void:
	if r < 0.5:
		return
	var fc := c is Callable
	var fa := a is Callable
	var ry := r * sy
	p.shade(cx - r - 1, cy - ry - 1, cx + r + 1, cy + ry + 1, func(x: float, y: float, o) -> void:
		var nx := (x - cx) / r
		var ny := (y - cy) / maxf(0.3, ry)
		var d := sqrt(nx * nx + ny * ny)
		if d < 1e-6:
			return
		var qx := nx / r
		var qy := ny / maxf(0.3, ry)
		var g := sqrt(qx * qx + qy * qy) / d
		if absf(d - 1.0) / g > 0.5:
			return
		var ang := M.atan2(ny, nx)
		if keep != null and not bool(keep.call(ang)):
			return
		o.c = c.call(ang) if fc else c
		o.a = a.call(ang) if fa else a)

static func glyph(p, i: int, x: float, y: float, c, a := 1.0, under := 0) -> void:
	var g: Array = GLYPHS[((i % GLYPHS.size()) + GLYPHS.size()) % GLYPHS.size()]
	var X := int(M.jround(x)) - 1
	var Y := int(M.jround(y)) - g.size() + 1
	if under != 0:
		p.sprite(g, {}, X, Y + 1, { tint = under, a = a })
	p.sprite(g, {}, X, Y, { tint = c, a = a })

static func sigil(p, i: int, x: float, y: float, c, a := 1.0, edge := 0) -> void:
	var g: Array = SIGILS[((i % SIGILS.size()) + SIGILS.size()) % SIGILS.size()]
	var X := int(M.jround(x)) - 2
	var Y := int(M.jround(y)) - 3
	if edge != 0:
		for e in CROSS:
			p.sprite(g, {}, X + e[0], Y + e[1], { tint = edge, a = a })
	p.sprite(g, {}, X, Y, { tint = c, a = a })

static func shades(A: Dictionary) -> PackedByteArray:
	var s := PackedByteArray()
	var w: int = A.w
	s.resize(w * A.h)
	var px: PackedInt32Array = A.pixels
	for i in s.size():
		if A.mask.data[i] != 0:
			if px.size() > 0:
				var l := C.luma(px[i])
				s[i] = 1 if l < 0.24 else (2 if l < 0.62 else 3)
			else:
				s[i] = 2
	return s

static func squeezed(p, A: Dictionary, sh: PackedByteArray, sx: float, body, edge, a := 1.0, dx := 0.0) -> void:
	if sx <= 0.02:
		return
	var cx: float = A.x + A.w / 2.0
	var half: float = A.w / 2.0 + 1.0
	var aw: int = A.w
	for y in A.h:
		var x0 := int(floor(cx - half * sx))
		var x1 := int(ceil(cx + half * sx))
		for x in range(x0, x1 + 1):
			var i := int(M.jround(cx + (x + 0.5 - cx) / sx - 0.5)) - int(A.x)
			var v := 0
			if i >= 0 and i < aw:
				v = sh[y * aw + i]
			if v != 0:
				p.dot(x + dx, A.y + y, edge if v == 1 else body, a)
