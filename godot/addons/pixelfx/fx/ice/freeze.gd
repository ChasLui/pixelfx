const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

const META := {
	name = "Freeze",
	desc = "Frost races in and climbs the character, turning it to ice; a faceted block crystallizes round it pane by pane, glints, cracks and bursts, and the character thaws free.",
	tags = ["ice", "freeze", "frozen", "status", "crowd-control", "one-shot"],
	size = Vector2i(176, 128),
	origin = Vector2i(88, 108),
	duration = 4.0,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		seed = 5,
	},
}

const ACT := {
	onBody = true,
	poses = [
		[-0.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.05, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.16, { turn = 0.9, lean = -2, crouch = 2, fx = -8, fy = -31, bx = 9, by = -31, ffx = -3, fbx = 4 }, "snap"],
		[0.3, { turn = 0.9, lean = -1, crouch = 2, fx = -10, fy = -34, bx = 9, by = -31, ffx = -3, fbx = 4 }],
		[0.45, { turn = 0.9, lean = -3, crouch = 2, fx = -7, fy = -29, bx = 11, by = -34, ffx = -3, fbx = 4 }],
		[0.62, { turn = 0.9, lean = -2, crouch = 2, fx = -8, fy = -31, bx = 9, by = -31, ffx = -3, fbx = 4 }],
		[2.52, { turn = 0.9, lean = -2, crouch = 2, fx = -8, fy = -31, bx = 9, by = -31, ffx = -3, fbx = 4 }],
		[2.54, { turn = 1, crouch = 5, fx = -12, fy = -18, bx = 12, by = -18, ffx = -5, fbx = 6 }, "snap"],
		[2.9, { turn = 1, crouch = 4, fx = -12, fy = -18, bx = 12, by = -18, ffx = -5, fbx = 6 }],
		[3.1, { turn = 1, crouch = 3, lean = 1, fx = -12, fy = -18, bx = 12, by = -18, ffx = -5, fbx = 6 }],
		[3.3, { turn = 1, crouch = 3, lean = -1, fx = -12, fy = -18, bx = 12, by = -18, ffx = -5, fbx = 6 }],
		[4.0, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = 0.62, stop = 0.03, shake = 0.08, amp = 1 },
		{ t = 2.52, stop = 0.05, shake = 0.2, amp = 2 },
	],
}

const SNAP := 0.16
const CLIMB := [0.14, 0.62]
const SEAL := 0.6
const SWEEPS := [1.12, 1.82]
const CRACK := 2.2
const CRACK2 := 2.34
const FLASH := 2.46
const BURST := 2.52
const THAW := 0.36
const MELT := [2.95, 3.7]
const REACH := 38.0
const CORE := [0.0, -21.0]
const X0 := -18
const X1 := 18
const Y0 := -53
const Y1 := 0
const BW := 36

const V := {
	l0 = [-15.0, 0.0], l1 = [-17.0, -10.0], l2 = [-17.0, -31.0], p1 = [-12.0, -45.0], n1 = [-6.0, -42.0],
	p2 = [0.0, -52.0], n2 = [6.0, -43.0], p3 = [12.0, -47.0], r2 = [17.0, -30.0], r1 = [16.0, -9.0],
	r0 = [14.0, 0.0], i0 = [-6.0, -36.0], i1 = [6.0, -35.0], i2 = [-9.0, -21.0], i3 = [3.0, -25.0],
	i4 = [9.0, -13.0], i5 = [-5.0, -8.0], i6 = [2.0, 0.0], i7 = [0.0, -40.0],
}

const FACET_SPEC := [
	["l0 l1 i5 i6", 0.62, 0.0], ["i5 i4 i6", 0.42, 0.03], ["i4 r2 r1 r0 i6", 0.2, 0.05],
	["l1 l2 i2 i5", 0.74, 0.08], ["i2 i3 i4 i5", 0.5, 0.1], ["i1 r2 i4 i3", 0.28, 0.13],
	["l2 i0 i2", 0.7, 0.15], ["i0 i1 i3 i2", 0.58, 0.18], ["n1 i7 n2 i1 i0", 0.52, 0.2],
	["i1 n2 p3 r2", 0.4, 0.23], ["l2 p1 n1 i0", 0.88, 0.25], ["p2 n2 i7", 0.66, 0.28],
	["n1 p2 i7", 1.0, 0.31],
]

const OUTLINE_KEYS := ["l0", "l1", "l2", "p1", "n1", "p2", "n2", "p3", "r2", "r1", "r0"]
const VERT_KEYS := ["l0", "l1", "l2", "p1", "n1", "p2", "n2", "p3", "r2", "r1", "r0", "i0", "i1", "i2", "i3", "i4", "i5", "i6", "i7"]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ice/freeze.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

	const SNAP := 0.16
	const CLIMB := [0.14, 0.62]
	const SEAL := 0.6
	const SWEEPS := [1.12, 1.82]
	const CRACK := 2.2
	const CRACK2 := 2.34
	const FLASH := 2.46
	const BURST := 2.52
	const THAW := 0.36
	const MELT := [2.95, 3.7]
	const REACH := 38.0
	const CORE := [0.0, -21.0]
	const X0 := -18
	const X1 := 18
	const Y0 := -53
	const Y1 := 0
	const BW := 36

	var col: Array
	var _col_p: PackedInt32Array
	var _ord_i := PackedInt32Array()
	var _ord_f := PackedFloat64Array()
	var _blk_i := PackedInt32Array()
	var _blk_f := PackedFloat64Array()
	var R
	var ps
	var bits
	var lights
	var panes
	var A: Dictionary
	var seed_v := 0
	var W := 0
	var H := 0
	var N := 0
	var dist := PackedFloat32Array()
	var ice := PackedInt64Array()
	var rim := PackedByteArray()
	var reach := PackedFloat32Array()
	var order := []
	var feathers := []
	var fid := PackedInt32Array()
	var facets := []
	var edges := []
	var verts := []
	var cracks: Array
	var cracks2: Array
	var t := 0.0
	var formed := 0
	var sealed := false
	var struck := 0
	var burst := false
	var white := false

	func _init(o: Dictionary) -> void:
		col = CL.fit(o.palette, 8)
		_col_p = PackedInt32Array(col)
		R = RNG.Rng.new(o.seed)
		A = o.actor
		seed_v = int(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [col[7], col[6], col[5], col[4]], haze = col[5] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		panes = LIB.Panes.new({ ground = func(_x: float) -> float: return 0.0, onLand = _on_land_pane })
		_build_character()
		_build_block()
		var inside := func(x: float, y: float) -> bool: return bool(LIB.in_poly(_outline(), x, y))
		cracks = LIB.fractures(R, inside, CORE[0], CORE[1], 3, { len = 9.0, a0 = -2.2, spread = 3.6 })
		cracks2 = LIB.fractures(R, inside, CORE[0] + 1.0, CORE[1] - 2.0, 6, { len = 16.0, fork = 0.22 })

	func _outline() -> Array:
		var out := []
		for k in SELF.OUTLINE_KEYS:
			out.append(SELF.V[k])
		return out

	func _on(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < W and y < H and int(A.mask.data[y * W + x]) > 0

	func _build_character() -> void:
		W = A.w
		H = A.h
		N = W * H
		dist.resize(N)
		dist.fill(INF)
		ice.resize(N)
		rim.resize(N)
		var open := []
		for y in H:
			for x in W:
				if not _on(x, y):
					continue
				var i := y * W + x
				rim[i] = 1 if (not _on(x - 1, y) or not _on(x + 1, y) or not _on(x, y - 1)) else 0
				var up: bool = not _on(x - 1, y) or not _on(x, y - 1)
				var base: int = LIB.ice_of(A.pixels[i], col)
				var idx := col.find(base)
				ice[i] = CL.mix(col[mini(7, idx + 1)] if up else base, col[6], 0.2)
				if y == H - 1 or not _on(x, y + 1):
					if y >= H - 4:
						dist[i] = R.range(0.0, 1.5)
						open.append(i)
		var done := PackedByteArray()
		done.resize(N)
		while open.size() > 0:
			var bi := 0
			for j in range(1, open.size()):
				if dist[open[j]] < dist[open[bi]]:
					bi = j
			var i: int = open[bi]
			open[bi] = open[open.size() - 1]
			open.pop_back()
			if done[i] != 0:
				continue
			done[i] = 1
			var x := i % W
			var y := int(i / W)
			for d in [[1, 0], [-1, 0], [0, -1], [0, 1]]:
				var nx: int = x + d[0]
				var ny: int = y + d[1]
				if not _on(nx, ny):
					continue
				var j: int = ny * W + nx
				var w: float = (0.55 if rim[j] != 0 else 1.0) * (1.0 if d[1] < 0 else 1.3) + R.range(0.0, 1.5)
				if dist[i] + w < dist[j]:
					dist[j] = dist[i] + w
					open.append(j)
		var maxD := 0.0
		for i in N:
			if dist[i] < INF:
				maxD = maxf(maxD, dist[i])
		reach.resize(N)
		for i in N:
			if dist[i] < INF:
				reach[i] = CLIMB[0] + (CLIMB[1] - CLIMB[0]) * M.pow(dist[i] / maxD, 0.85)
				order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool:
			if reach[a] != reach[b]:
				return reach[a] < reach[b]
			return a < b)
		for i in order:
			var x: int = i % W
			var y: int = int(i / W)
			if rim[i] == 0 or RNG.rand(i, seed_v, 3) > 0.42 or y > H - 3:
				continue
			var dx: int = -1 if not _on(x - 1, y) else (1 if not _on(x + 1, y) else (-1 if RNG.rand(i, 9) < 0.5 else 1))
			var dy: int = -1 if not _on(x, y - 1) else (-1 if RNG.rand(i, 4) < 0.5 else 0)
			feathers.append({ x = int(A.x) + x + dx, y = int(A.y) + y + dy, dx = dx, dy = dy, L = 1 + int(floor(RNG.rand(i, 7) * 2.6)), at = reach[i] + 0.04 })
		var no := order.size()
		_ord_i.resize(maxi(1, no) * 3)
		_ord_f.resize(maxi(1, no))
		for k in no:
			var idx: int = order[k]
			_ord_i[k * 3] = idx % W
			_ord_i[k * 3 + 1] = int(idx / W)
			_ord_i[k * 3 + 2] = int(ice[idx])
			_ord_f[k] = float(reach[idx])

	func _build_block() -> void:
		fid.resize(BW * (Y1 - Y0))
		fid.fill(-1)
		for y in range(Y0, Y1):
			for x in range(X0, X1):
				if not bool(LIB.in_poly(_outline(), x + 0.5, y + 0.5)):
					continue
				var f := -1
				for k in SELF.FACET_SPEC.size():
					var pts := _facet_pts(k)
					if bool(LIB.in_poly(pts, x + 0.5, y + 0.5)):
						f = k
						break
				if f < 0:
					var best := 0.0
					var best_k := 0
					for k in SELF.FACET_SPEC.size():
						var cc := LIB.centroid(_facet_pts(k))
						var dd := sqrt((cc.x - x) * (cc.x - x) + (cc.y - y) * (cc.y - y))
						if k == 0 or dd < best:
							best = dd
							best_k = k
					f = best_k
				fid[(y - Y0) * BW + (x - X0)] = f
		for k in SELF.FACET_SPEC.size():
			var pts := _facet_pts(k)
			var cc := LIB.centroid(pts)
			var lit: float = SELF.FACET_SPEC[k][1]
			var per := 0.0
			for i in pts.size():
				var a: Array = pts[i]
				var b: Array = pts[(i + 1) % pts.size()]
				per += sqrt((b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1]))
			facets.append({
				pts = pts, lit = lit, at = SEAL + SELF.FACET_SPEC[k][2], i = k, g = 0.0, c = cc,
				tint = col[3 + int(MATH.jround(lit * 3.0))], alpha = 0.2 + 0.24 * lit,
				d = MATH.clamp((cc.x + 0.55 * cc.y + 36.0) / 46.0), len = per,
			})
		for F in facets:
			for i in F.pts.size():
				var a: Array = F.pts[i]
				var b: Array = F.pts[(i + 1) % F.pts.size()]
				var e = null
				for cand in edges:
					if (cand.a == a and cand.b == b) or (cand.a == b and cand.b == a):
						e = cand
						break
				if e == null:
					e = { a = a, b = b, fs = [] }
					edges.append(e)
				e.fs.append(F)
		for e in edges:
			var x0: float = e.a[0]
			var y0: float = e.a[1]
			var x1: float = e.b[0]
			var y1: float = e.b[1]
			var cc: Dictionary = e.fs[0].c
			var nx := y1 - y0
			var ny := x0 - x1
			if nx * ((x0 + x1) / 2.0 - cc.x) + ny * ((y0 + y1) / 2.0 - cc.y) < 0.0:
				nx = -nx
				ny = -ny
			e.outer = e.fs.size() == 1
			e.lit = (-nx * 0.55 - ny * 0.84) / sqrt(nx * nx + ny * ny)
			e.floor = y0 == 0.0 and y1 == 0.0
			var at := INF
			for F in e.fs:
				at = minf(at, F.at)
			e.at = at
		for k in SELF.VERT_KEYS:
			verts.append(SELF.V[k])
		var bh := Y1 - Y0
		var nf := facets.size()
		_blk_i.resize(BW * bh + nf)
		for bi in BW * bh:
			_blk_i[bi] = fid[bi]
		for fi in nf:
			_blk_i[BW * bh + fi] = int(facets[fi].tint)
		_blk_f.resize(nf * 3)
		for fi in nf:
			_blk_f[fi * 3] = float(facets[fi].at)
			_blk_f[fi * 3 + 1] = 0.0
			_blk_f[fi * 3 + 2] = float(facets[fi].alpha)

	func _facet_pts(k: int) -> Array:
		var out := []
		for key in SELF.FACET_SPEC[k][0].split(" "):
			out.append(SELF.V[key])
		return out

	func _at(x: int, y: int) -> int:
		if x < X0 or x >= X1 or y < Y0 or y >= Y1:
			return -1
		return fid[(y - Y0) * BW + (x - X0)]

	func _jolt() -> int:
		if t >= CRACK and t < CRACK + 0.06:
			return 1
		if t >= CRACK2 and t < FLASH:
			return 1 if int(floor(t * 40.0)) % 2 else -1
		return 0

	func _on_land_pane(q: Dictionary, x: float, y: float, _v: float) -> void:
		for i in 3:
			bits.add({ kind = SIM.B.SHARD, x = x + R.range(-2.0, 2.0), y = y - 1.0, vx = q.vx * 0.6 + R.range(-50.0, 50.0), vy = -R.range(30.0, 100.0), g = 0.8, drag = 0.6, bounce = 0.35, life = R.range(0.4, 0.8), a = R.range(0.0, MATH.TAU), va = R.range(-18.0, 18.0), s = R.range(1.2, 2.4), c = col[R.int_r(5, 7)] })
		ps.spawn(SIM.P.VAPOUR, x, y - 1.0, R.range(-25.0, 25.0), -R.range(2.0, 10.0), R.range(0.4, 0.7), col[6], R.range(1.4, 2.4))
		if R.chance(0.4):
			ps.spawn(SIM.P.STAR, x, y - 2.0, 0.0, -6.0, R.range(0.2, 0.4), CL.WHITE, R.range(0.8, 1.6))

	func _floor_frost(p, out: float) -> void:
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			p._get_nat().khss_ice_freeze(p.C, p.L, p._lx0, p._lx1, _col_p, _ord_i, _ord_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, out, REACH, SNAP]))
			return
		for x in range(-int(REACH), int(REACH) + 1):
			var d := absf(x + 0.5) / REACH
			var arrive := SNAP * (1.0 - d)
			var age := t - arrive
			if age < 0.0:
				continue
			var a := out * MATH.clamp((1.12 - d) / 0.2)
			var g := MATH.smooth(0.0, 0.4, age)
			var h := RNG.rand(x, 31)
			var s := -1 if x < 0 else 1
			if a <= 0.0:
				continue
			p.dot(x, 0.0, CL.WHITE if (age < 0.05 or h < 0.3) else col[6], a)
			if h < 0.55:
				var L := int(MATH.jround(g * (1.0 + RNG.rand(x, 7) * 3.4) * (1.0 - d * 0.55)))
				for j in range(1, L + 1):
					p.dot(x, -j, CL.WHITE if j == L else col[5], a)
				if L >= 2:
					p.dot(x + s, -L + 1, col[6], a)
				if L >= 4:
					p.dot(x - s, -L + 2, col[5], a)
			var D: float = g * (2.0 + RNG.rand(x, 11) * 4.0) * (1.0 - d * 0.5)
			var j2 := 1.0
			while j2 <= D:
				p.dot(x, j2, CL.WHITE if RNG.rand(x * 13 + int(j2), 5) < 0.07 else (col[5] if j2 < 2.0 else (col[4] if j2 < 4.0 else col[3])), a * (1.05 - j2 / (D + 1.0)))
				j2 += 1.0

	func _draw_character(p) -> void:
		var thaw := -1.0
		if t >= BURST:
			thaw = MATH.ease("inQuad", MATH.seg(t, BURST, BURST + THAW)) * (H + 2) - 2.0
		if not order.is_empty() and not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			var sp: int = p._get_nat().khss_ice_freeze(p.C, p.L, p._lx0, p._lx1, _col_p, _ord_i, _ord_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, order.size(), int(A.x), int(A.y), 1 if t >= BURST else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, thaw]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
		else:
			for i in order:
				var age: float = t - reach[i]
				if age < 0.0:
					break
				var x: int = i % W
				var y: int = int(i / W)
				if y < thaw:
					continue
				var c: int
				if y < thaw + 1.2 and t >= BURST:
					c = col[7]
				elif age < 0.016:
					c = CL.WHITE
				elif age < 0.045:
					c = col[6]
				else:
					c = ice[i]
				p.px(A.x + x, A.y + y, c)
				if age < 0.03:
					p.light(A.x + x, A.y + y, col[6], 0.3)
		if t >= BURST:
			return
		for f in feathers:
			var g := MATH.clamp((t - f.at) / 0.08)
			if g <= 0.0:
				continue
			var L := int(MATH.jround(f.L * g))
			for j in range(L):
				p.px(f.x + f.dx * j, f.y + f.dy * j, CL.WHITE if j == L - 1 else col[6])

	func _draw_block(p) -> void:
		if t >= BURST or t < SEAL - 0.08:
			return
		var jx := float(_jolt())
		var wh := t >= FLASH
		for fi in facets.size():
			var F: Dictionary = facets[fi]
			var g := 0.0
			for s0 in SWEEPS:
				g = maxf(g, M.sin(PI * MATH.clamp((t - s0 - F.d * 0.32) / 0.13)))
			F.g = g * (0.35 + 0.65 * F.lit)
			_blk_f[fi * 3 + 1] = F.g
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			var sp: int = p._get_nat().khss_ice_freeze(p.C, p.L, p._lx0, p._lx1, _col_p, _blk_i, _blk_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, X0, X1, Y0, Y1, 1 if wh else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, jx]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
		else:
			for y in range(Y0, Y1):
				for x in range(X0, X1):
					var f := _at(x, y)
					if f < 0:
						continue
					var F: Dictionary = facets[f]
					var age: float = t - F.at
					if age < 0.0:
						continue
					if wh:
						p.px(x + jx, y, CL.WHITE)
						continue
					if age < 0.03:
						p.blend(x + jx, y, col[7], 0.55)
						continue
					var fresh: float = 1.0 - MATH.clamp((age - 0.03) / 0.1)
					var g: float = F.g
					p.blend(x + jx, y, col[6] if (fresh > 0.5 or g > 0.5) else F.tint, F.alpha + 0.25 * fresh + 0.15 * g)
					if g > 0.05:
						p.light(x + jx, y, col[5], 0.42 * g)
		for e in edges:
			if e.floor or t < e.at:
				continue
			var x0: float = e.a[0]
			var y0: float = e.a[1]
			var x1: float = e.b[0]
			var y1: float = e.b[1]
			var fresh := false
			for F in e.fs:
				if t - F.at < 0.1 or F.g > 0.6:
					fresh = true
			if e.outer and e.lit < 0.0 and not wh:
				p.line(x0 + jx + 1.0, y0, x1 + jx + 1.0, y1, col[1])
			if e.outer:
				p.glow_line(x0 + jx, y0, x1 + jx, y1, 5.0, col[4], 0.1)
			var c: int
			if wh:
				c = col[6]
			elif fresh:
				c = CL.WHITE
			elif e.outer:
				c = CL.WHITE if e.lit > 0.3 else (col[6] if e.lit > -0.2 else col[4])
			else:
				c = col[6] if (y0 + y1) / 2.0 < -30.0 else col[5]
			p.line(x0 + jx, y0, x1 + jx, y1, c)
		for F in facets:
			var age: float = t - F.at
			if age < -0.07 or age >= 0.0:
				continue
			var left: float = ((age + 0.07) / 0.07) * F.len
			for k in F.pts.size():
				if left <= 0.0:
					break
				var a: Array = F.pts[k]
				var b: Array = F.pts[(k + 1) % F.pts.size()]
				var L := sqrt((b[0] - a[0]) * (b[0] - a[0]) + (b[1] - a[1]) * (b[1] - a[1]))
				var v := minf(1.0, left / L)
				left -= L
				p.line(a[0] + jx, a[1], a[0] + jx + (b[0] - a[0]) * v, a[1] + (b[1] - a[1]) * v, CL.WHITE)
				if v < 1.0:
					p.glow(a[0] + jx + (b[0] - a[0]) * v, a[1] + (b[1] - a[1]) * v, 6.0, col[6], 0.6)
		if t >= CRACK and not wh:
			LIB.draw_fractures(p, cracks, (t - CRACK) * 150.0, col, { ox = jx })
		if t >= CRACK2 and not wh:
			LIB.draw_fractures(p, cracks2, (t - CRACK2) * 190.0, col, { ox = jx })

	func _chop(pts: Array, depth: int) -> Array:
		var cc := LIB.centroid(pts)
		if cc.area < 20.0 or depth > 2:
			return [pts]
		var parts := LIB.split_poly(pts, cc.x, cc.y, R.range(0.0, PI))
		var out := []
		for q in parts:
			out.append_array(_chop(q, depth + 1))
		return out

	func _burst() -> void:
		lights.add(CORE[0], CORE[1], 64.0, CL.WHITE, 0.85, 0.14)
		lights.add(CORE[0], CORE[1] - 4.0, 72.0, col[4], 0.55, 0.6)
		for F in facets:
			for part in _chop(F.pts, 0):
				var m := LIB.centroid(part)
				var dx: float = m.x - CORE[0]
				var dy: float = m.y - CORE[1]
				var d := sqrt(dx * dx + dy * dy)
				if d == 0.0:
					d = 1.0
				var sp: float = R.range(40.0, 85.0) * (1.2 - minf(0.5, m.area / 120.0))
				var pts := []
				for pt in part:
					pts.append([pt[0] - m.x, pt[1] - m.y])
				panes.add({
					pts = pts, x = m.x, y = m.y, vx = (dx / d) * sp + R.range(-15.0, 15.0),
					vy = (dy / d) * sp * 0.6 - R.range(90.0, 190.0), a = 0.0, va = R.range(-9.0, 9.0),
					f = R.range(-0.8, 0.8), vf = R.sign_r() * R.range(5.0, 13.0), lit = F.lit,
					g = 0.85, drag = 0.7, brittle = true, life = R.range(1.0, 1.45),
				})
		for i in 50:
			var x := 0
			var y := 0
			var k := 0
			while k < 12 and _at(x, y) < 0:
				x = R.int_r(X0, X1 - 1)
				y = R.int_r(Y0, Y1 - 1)
				k += 1
			var dx := x - CORE[0]
			var dy := y - CORE[1]
			var d := sqrt(dx * dx + dy * dy)
			if d == 0.0:
				d = 1.0
			var sp: float = R.range(50.0, 130.0)
			bits.add({ kind = SIM.B.SHARD, x = x, y = y, vx = (dx / d) * sp, vy = (dy / d) * sp * 0.7 - R.range(60.0, 170.0), g = 0.85, drag = 0.9, bounce = 0.3, life = R.range(0.8, 1.4), a = R.range(0.0, MATH.TAU), va = R.range(-22.0, 22.0), s = R.range(1.5, 3.2), c = col[R.int_r(4, 7)] })
		for f in feathers:
			if R.chance(0.5):
				bits.add({ kind = SIM.B.SHARD, x = f.x, y = f.y, vx = f.dx * R.range(20.0, 70.0), vy = -R.range(20.0, 90.0), g = 0.8, drag = 0.8, bounce = 0.3, life = R.range(0.4, 0.8), a = R.range(0.0, MATH.TAU), va = R.range(-20.0, 20.0), s = R.range(1.0, 1.8), c = CL.WHITE })
		for i in 12:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.VAPOUR, s * R.range(2.0, 16.0), -R.range(1.0, 6.0), s * R.range(30.0, 90.0), -R.range(4.0, 16.0), R.range(0.6, 1.1), col[6], R.range(2.2, 4.0))
		for i in 8:
			ps.spawn(SIM.P.VAPOUR, R.range(-14.0, 14.0), -R.range(8.0, 40.0), R.range(-30.0, 30.0), -R.range(10.0, 30.0), R.range(0.6, 1.0), col[6], R.range(3.0, 5.0))
		for i in 18:
			var a: float = R.range(-PI, 0.0)
			var sp: float = R.range(40.0, 130.0)
			ps.spawn(SIM.P.FLAKE, R.range(-10.0, 10.0), CORE[1] + R.range(-12.0, 12.0), M.cos(a) * sp, M.sin(a) * sp, R.range(1.0, 1.5), CL.WHITE if R.chance(0.6) else col[6], R.range(0.5, 1.6))
		for i in 7:
			ps.spawn(SIM.P.STAR, R.range(-26.0, 26.0), -R.range(6.0, 52.0), R.range(-12.0, 12.0), -R.range(4.0, 16.0), R.range(0.4, 0.8), CL.WHITE if R.chance(0.5) else col[6], R.range(1.0, 2.4))

	func update(dt: float) -> void:
		t += dt
		if t < SNAP:
			for s in [-1, 1]:
				var x: float = s * REACH * (1.0 - t / SNAP)
				if R.chance(0.12):
					ps.spawn(SIM.P.VAPOUR, x, -R.range(0.0, 2.0), -s * R.range(40.0, 90.0), -R.range(0.0, 5.0), R.range(0.3, 0.5), col[6], R.range(1.4, 2.4))
				if R.chance(0.45):
					ps.spawn(SIM.P.STREAK, x + s * R.range(0.0, 6.0), -R.range(1.0, 4.0), -s * R.range(50.0, 90.0), 0.0, R.range(0.1, 0.16), col[6] if R.chance(0.5) else col[5])
		if t > CLIMB[0] and t < CLIMB[1] + 0.03:
			var lo := 0
			while lo < order.size() and reach[order[lo]] < t - 0.06:
				lo += 1
			var hi := lo
			while hi < order.size() and reach[order[hi]] <= t:
				hi += 1
			if hi > lo and R.chance(0.45):
				var i: int = order[R.int_r(lo, hi - 1)]
				ps.spawn(SIM.P.STAR, A.x + (i % W) + 0.5, A.y + int(i / W), R.range(-8.0, 8.0), -R.range(0.0, 18.0), R.range(0.2, 0.42), col[6] if R.chance(0.5) else CL.WHITE, R.range(0.6, 1.9))
			if hi > lo and R.chance(0.12):
				var i: int = order[R.int_r(lo, hi - 1)]
				ps.spawn(SIM.P.FLAKE, A.x + (i % W), A.y + int(i / W), R.range(-20.0, 20.0), -R.range(10.0, 30.0), R.range(0.5, 0.9), col[6], R.range(0.5, 1.2))
		while formed < facets.size() and t >= facets[formed].at:
			var F: Dictionary = facets[formed]
			formed += 1
			var cc := LIB.centroid(F.pts)
			for i in 3:
				var a: float = M.atan2(cc.y - CORE[1], cc.x - CORE[0]) + R.range(-0.7, 0.7)
				var sp: float = R.range(50.0, 120.0)
				bits.add({ kind = SIM.B.SHARD, x = cc.x, y = cc.y, vx = M.cos(a) * sp, vy = M.sin(a) * sp - 40.0, g = 0.8, drag = 0.8, bounce = 0.3, life = R.range(0.35, 0.7), a = R.range(0.0, MATH.TAU), va = R.range(-18.0, 18.0), s = R.range(1.0, 2.2), c = col[R.int_r(5, 7)] })
			if cc.y > -14.0:
				var sgn := sign(cc.x) if cc.x != 0.0 else 1.0
				ps.spawn(SIM.P.VAPOUR, cc.x, -1.0, sgn * R.range(10.0, 30.0), -R.range(2.0, 8.0), R.range(0.5, 0.8), col[6], R.range(2.2, 3.4))
			ps.spawn(SIM.P.STAR, cc.x + R.range(-2.0, 2.0), cc.y + R.range(-2.0, 2.0), 0.0, -4.0, R.range(0.25, 0.45), CL.WHITE, R.range(1.2, 2.2))
			lights.add(cc.x, cc.y, 16.0, col[6], 0.4, 0.12)
		if not sealed and formed == facets.size():
			sealed = true
			lights.add(0.0, -26.0, 70.0, col[5], 0.6, 0.4)
			for i in 5:
				ps.spawn(SIM.P.STAR, R.range(-15.0, 15.0), -R.range(6.0, 44.0), R.range(-6.0, 6.0), -R.range(0.0, 8.0), R.range(0.3, 0.6), CL.WHITE if R.chance(0.5) else col[6], R.range(1.0, 2.2))
		if sealed and t < CRACK2:
			if R.chance(0.035):
				var vv: Array = R.pick(verts)
				ps.spawn(SIM.P.STAR, vv[0] + R.range(-1.0, 1.0), vv[1] + R.range(-1.0, 1.0), 0.0, -2.0, R.range(0.3, 0.6), col[6] if R.chance(0.6) else CL.WHITE, R.range(0.8, 2.2))
			if R.chance(0.025):
				var s: int = R.sign_r()
				ps.spawn(SIM.P.VAPOUR, s * R.range(12.0, 18.0), -R.range(1.0, 3.0), s * R.range(8.0, 24.0), -R.range(1.0, 5.0), R.range(0.7, 1.1), col[6], R.range(1.8, 3.0))
			if R.chance(0.012):
				ps.spawn(SIM.P.FLAKE, R.range(-30.0, 30.0), -R.range(56.0, 76.0), R.range(-4.0, 4.0), R.range(4.0, 10.0), R.range(1.2, 1.8), CL.WHITE if R.chance(0.5) else col[6], R.range(0.5, 1.4))
		if struck == 0 and t >= CRACK:
			struck = 1
			lights.add(CORE[0], CORE[1], 26.0, CL.WHITE, 0.4, 0.1)
			for i in 4:
				bits.add({ kind = SIM.B.SHARD, x = R.range(-14.0, 14.0), y = -R.range(10.0, 40.0), vx = R.range(-40.0, 40.0), vy = -R.range(10.0, 60.0), g = 0.9, drag = 0.6, bounce = 0.3, life = R.range(0.5, 0.9), a = R.range(0.0, MATH.TAU), va = R.range(-20.0, 20.0), s = R.range(1.0, 2.0), c = col[R.int_r(5, 7)] })
		if struck == 1 and t >= CRACK2:
			struck = 2
			lights.add(CORE[0], CORE[1], 40.0, col[6], 0.35, 0.16)
			for i in 3:
				ps.spawn(SIM.P.STAR, R.range(-12.0, 12.0), -R.range(8.0, 40.0), 0.0, -3.0, R.range(0.15, 0.3), CL.WHITE, R.range(1.0, 2.0))
		if not white and t >= FLASH:
			white = true
			lights.add(CORE[0], CORE[1], 60.0, CL.WHITE, 0.9, 0.1)
		if not burst and t >= BURST:
			burst = true
			_burst()
		if burst and t < BURST + 0.9 and R.chance(0.07):
			var b: Dictionary = R.pick(bits.list if bits.list.size() > 0 else [{ x = 0.0, y = -10.0 }])
			ps.spawn(SIM.P.STAR, b.x, b.y - 1.0, 0.0, -3.0, R.range(0.2, 0.4), CL.WHITE if R.chance(0.5) else col[6], R.range(0.6, 1.6))
		if burst and t < BURST + THAW and R.chance(0.12):
			var y := -H + MATH.ease("inQuad", MATH.seg(t, BURST, BURST + THAW)) * H
			bits.add({ kind = SIM.B.DRIP, x = R.range(-9.0, 9.0), y = y, vy = 10.0, g = 0.5, life = 0.8, c = col[5] })
		ps.update(dt)
		bits.update(dt)
		panes.update(dt)
		lights.update(dt)
		LIB.end_by(t, SELF.META.duration, [ps, bits, panes])

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		var out := 1.0 - MATH.smooth(MELT[0], MELT[1], t)
		if out > 0.0:
			_floor_frost(p, out)
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		_draw_character(p)
		_draw_block(p)
		var hold := MATH.smooth(CLIMB[0], SEAL, t) * (1.0 - MATH.smooth(BURST, BURST + 0.6, t))
		var crk := MATH.smooth(CRACK, FLASH, t)
		if hold > 0.0:
			p.glow(0.0, -2.0, 34.0, col[4], 0.22 * hold * (0.85 + 0.15 * M.sin(t * 3.0)))
			p.glow(CORE[0], CORE[1] - 4.0, 40.0, col[3], (0.22 + 0.1 * crk) * hold)
		if t > CLIMB[0] and t < CLIMB[1]:
			p.glow(0.0, -38.0 * MATH.ease("outQuad", MATH.seg(t, CLIMB[0], CLIMB[1])), 18.0, col[5], 0.28)
		var top: float = facets[facets.size() - 1].at
		var g := t - top
		if g > 0.0 and g < 0.3:
			SIM.sparkle(p, SELF.V.p2[0], SELF.V.p2[1], 8.0 * MATH.ease("outBack", minf(1.0, g / 0.06)) * (1.0 - g / 0.3), col[6], col[4], 0.6)
		if t >= FLASH and t < BURST + 0.16:
			var a := MATH.clamp((t - FLASH) / 0.22)
			SIM.flare(p, CORE[0], CORE[1], 34.0 * M.pow(1.0 - a, 1.4), 1.0 - a, col)
		panes.draw(p, col)
		bits.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
