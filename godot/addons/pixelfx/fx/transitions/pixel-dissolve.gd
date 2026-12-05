const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")
const FX = preload("res://addons/pixelfx/core/fx.gd")

const W := LIB.W
const H := LIB.H
const P := 0.17
const IN0 := 0.04
const IN1 := 0.8
const OUT0 := 1.12
const OUT1 := 1.85
const CELL := 20.0
const CROSS := [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]

const META := {
	name = "Pixel dissolve",
	desc = "Clumps of blocks wink in, each drawn in a white outline that fills black and cools, with glints; then they wink out, outlines collapsing, the last small ones sparkling away.",
	tags = ["transition", "screen", "dissolve", "pixel", "blocks", "glint", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.2,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		palette = ["#1a0516", "#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"],
	},
}

static var _layout := {}
static var _layout_soa := {}

static func layout(seed) -> Array:
	if _layout.has(seed):
		return _layout[seed]
	var blocks := []
	for cy in int(H / CELL):
		for cx in int(W / CELL):
			var h: float = RNG.rand(cx, cy, seed)
			var n: int = 1 if h < 0.32 else (2 if h < 0.74 else 4)
			var s: float = CELL / n
			for j in n:
				for i in n:
					blocks.append({ x = cx * CELL + i * s, y = cy * CELL + j * s, s = s })
	var uin: PackedFloat32Array
	var uout: PackedFloat32Array
	var nat = FX.native()
	if nat != null:
		var nb := blocks.size()
		var bxs := PackedFloat64Array()
		var bys := PackedFloat64Array()
		var fin := PackedFloat64Array()
		var fout := PackedFloat64Array()
		bxs.resize(nb)
		bys.resize(nb)
		fin.resize(nb)
		fout.resize(nb)
		for bi in nb:
			var b: Dictionary = blocks[bi]
			bxs[bi] = (float(b.x) + float(b.s) * 0.5) / 64.0
			bys[bi] = (float(b.y) + float(b.s) * 0.5) / 64.0
		nat.fbm_pts(fin, bxs, bys, nb, int(seed), 3)
		nat.fbm_pts(fout, bxs, bys, nb, int(seed) + 7, 3)
		var ki_v := PackedFloat64Array()
		var ko_v := PackedFloat64Array()
		ki_v.resize(nb)
		ko_v.resize(nb)
		for bi in nb:
			var b: Dictionary = blocks[bi]
			var bs: float = b.s
			ki_v[bi] = fin[bi] + 0.22 * RNG.rand(b.x, b.y, seed + 1) + (0.12 if bs == 20.0 else (-0.08 if bs == 5.0 else 0.0))
			ko_v[bi] = fout[bi] + 0.22 * RNG.rand(b.x, b.y, seed + 2) + (-0.14 if bs == 20.0 else (0.1 if bs == 5.0 else 0.0))
		uin = _rank_vals(ki_v)
		uout = _rank_vals(ko_v)
	else:
		var at := func(b: Dictionary, sd: int) -> float:
			return M.fbm((b.x + b.s / 2.0) / 64.0, (b.y + b.s / 2.0) / 64.0, sd, 3)
		uin = _rank(blocks, func(b: Dictionary) -> float:
			return at.call(b, seed) + 0.22 * RNG.rand(b.x, b.y, seed + 1) + (0.12 if b.s == 20.0 else (-0.08 if b.s == 5.0 else 0.0)))
		uout = _rank(blocks, func(b: Dictionary) -> float:
			return at.call(b, seed + 7) + 0.22 * RNG.rand(b.x, b.y, seed + 2) + (-0.14 if b.s == 20.0 else (0.1 if b.s == 5.0 else 0.0)))
	var nb2 := blocks.size()
	var s_x := PackedFloat64Array()
	var s_y := PackedFloat64Array()
	var s_s := PackedFloat64Array()
	var s_tin := PackedFloat64Array()
	var s_tout := PackedFloat64Array()
	var s_glint := PackedInt32Array()
	var s_gx := PackedFloat64Array()
	var s_gy := PackedFloat64Array()
	var s_spin := PackedFloat64Array()
	var s_L := PackedFloat64Array()
	s_x.resize(nb2)
	s_y.resize(nb2)
	s_s.resize(nb2)
	s_tin.resize(nb2)
	s_tout.resize(nb2)
	s_glint.resize(nb2)
	s_gx.resize(nb2)
	s_gy.resize(nb2)
	s_spin.resize(nb2)
	s_L.resize(nb2)
	for i in nb2:
		var b: Dictionary = blocks[i]
		b.tin = IN0 + uin[i] * (IN1 - IN0)
		b.tout = OUT0 + uout[i] * (OUT1 - OUT0)
		b.glint = RNG.rand(b.x, b.y, seed + 3) < (0.32 if b.s >= 10.0 else 0.1)
		b.gx = b.x + (0.0 if RNG.rand(b.x, b.y, seed + 4) < 0.5 else b.s)
		b.gy = b.y + (0.0 if RNG.rand(b.x, b.y, seed + 5) < 0.5 else b.s)
		b.spin = (RNG.rand(b.x, b.y, seed + 6) - 0.5) * 3.0
		b.L = 9.0 + 6.0 * RNG.rand(b.x, b.y, seed + 9) if b.s == 20.0 and RNG.rand(b.x, b.y, seed + 8) < 0.45 else 2.5 + b.s * 0.32
		s_x[i] = float(b.x)
		s_y[i] = float(b.y)
		s_s[i] = float(b.s)
		s_tin[i] = float(b.tin)
		s_tout[i] = float(b.tout)
		s_glint[i] = 1 if b.glint else 0
		s_gx[i] = float(b.gx)
		s_gy[i] = float(b.gy)
		s_spin[i] = float(b.spin)
		s_L[i] = float(b.L)
	_layout[seed] = blocks
	_layout_soa[seed] = { n = nb2, x = s_x, y = s_y, s = s_s, tin = s_tin, tout = s_tout, glint = s_glint, gx = s_gx, gy = s_gy, spin = s_spin, L = s_L }
	return blocks

static func _rank_vals(v: PackedFloat64Array) -> PackedFloat32Array:
	var n := v.size()
	var order := []
	order.resize(n)
	for i in n:
		order[i] = i
	order.sort_custom(func(a: int, b: int) -> bool:
		if v[a] == v[b]:
			return a < b
		return v[a] < v[b])
	var out := PackedFloat32Array()
	out.resize(n)
	for k in n:
		out[order[k]] = float(k) / (n - 1)
	return out

static func _rank(blocks: Array, key: Callable) -> PackedFloat32Array:
	var v := []
	for b in blocks:
		v.append(key.call(b))
	var order := []
	for i in v.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if v[a] == v[b]:
			return a < b
		return v[a] < v[b])
	var out := PackedFloat32Array()
	out.resize(v.size())
	for k in order.size():
		out[order[k]] = float(k) / (v.size() - 1)
	return out

static func mote(p, x: float, y: float, c: int, cross: bool) -> void:
	p.px(x, y, c)
	if cross:
		for dd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			p.px(x + dd[0], y + dd[1], c)

static func square(p, x: float, y: float, s: float, fill: int, rim: int) -> void:
	var X: int = int(M.jround(x))
	var Y: int = int(M.jround(y))
	var S: int = maxi(1, int(M.jround(s)))
	if fill != 0:
		LIB.rect(p, X, Y, S, S, fill)
	if rim != 0 and S > 2:
		LIB.rect(p, X, Y, S, 1, rim)
		LIB.rect(p, X, Y + S - 1, S, 1, rim)
		LIB.rect(p, X, Y, 1, S, rim)
		LIB.rect(p, X + S - 1, Y, 1, S, rim)

static func layout_soa(seed) -> Dictionary:
	if _layout_soa.has(seed):
		return _layout_soa[seed]
	var nat = FX.native()
	if nat != null:
		var cap := 2304
		var s_x := PackedFloat64Array()
		var s_y := PackedFloat64Array()
		var s_s := PackedFloat64Array()
		var s_tin := PackedFloat64Array()
		var s_tout := PackedFloat64Array()
		var s_glint := PackedInt32Array()
		var s_gx := PackedFloat64Array()
		var s_gy := PackedFloat64Array()
		var s_spin := PackedFloat64Array()
		var s_L := PackedFloat64Array()
		s_x.resize(cap)
		s_y.resize(cap)
		s_s.resize(cap)
		s_tin.resize(cap)
		s_tout.resize(cap)
		s_glint.resize(cap)
		s_gx.resize(cap)
		s_gy.resize(cap)
		s_spin.resize(cap)
		s_L.resize(cap)
		var nb: int = nat.transitions_pixel_dissolve_layout(s_x, s_y, s_s, s_tin, s_tout, s_glint, s_gx, s_gy, s_spin, s_L, int(seed))
		var soa := { n = nb, x = s_x, y = s_y, s = s_s, tin = s_tin, tout = s_tout, glint = s_glint, gx = s_gx, gy = s_gy, spin = s_spin, L = s_L }
		_layout_soa[seed] = soa
		return soa
	layout(seed)
	return _layout_soa[seed]

static func draw(p0, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ink: int = C.hex(o.color)
	var p = LIB.clip_to(p0)
	var frame: int = int(floor(t * 15.0))
	if p.exact and not p0._clipped and p0.sn == 0.0 and p0.cs == 1.0:
		var nat_pd = p0._get_nat()
		if nat_pd != null:
			var soa: Dictionary = layout_soa(o.seed)
			var pal_i := PackedInt32Array([int(PAL[0]), int(PAL[1]), int(PAL[2]), int(PAL[3]), int(PAL[4]), int(PAL[5]), int(PAL[6]), int(PAL[7])])
			var span_pd: int = nat_pd.transitions_pixel_dissolve(p0.C, p0.L, p0.frame.light_x0, p0.frame.light_x1, soa.x, soa.y, soa.s, soa.tin, soa.tout, soa.glint, soa.gx, soa.gy, soa.spin, soa.L, pal_i, PackedInt32Array([soa.n, p0.w, p0.h, p0.ox, p0.oy, ink, C.WHITE, frame]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, p0.fade * p0.lightK, t, P]))
			if span_pd >= 0:
				var ly0 := span_pd & 65535
				var ly1 := span_pd >> 16
				if ly0 < p0.frame.light_y0:
					p0.frame.light_y0 = ly0
				if ly1 > p0.frame.light_y1:
					p0.frame.light_y1 = ly1
				p0.frame.has_light = true
			return
	var blocks := layout(o.seed)
	var glints := []
	for n in blocks.size():
		var b: Dictionary = blocks[n]
		var ki: float = (t - b.tin) / P
		var ko: float = (t - b.tout) / P
		var x: float = b.x
		var y: float = b.y
		var s: float = b.s
		var cx: float = x + s / 2.0
		var cy: float = y + s / 2.0
		if ki < 0.0 or ko >= 1.6:
			continue
		if ko < 0.0:
			if ki >= 1.0:
				square(p0, x, y, s, ink, 0)
			else:
				var g: float = (0.35 + 0.65 * M.ease("outBack", ki / 0.35)) if ki < 0.35 else 1.0
				var h: float = s * g
				var rim: int = C.WHITE if ki < 0.45 else (PAL[6] if ki < 0.6 else (PAL[5] if ki < 0.75 else (PAL[4] if ki < 0.9 else PAL[3])))
				square(p, cx - h / 2.0, cy - h / 2.0, h, ink if ki > 0.2 else 0, rim)
				if ki < 0.3 and s >= 10.0:
					for dd in CROSS:
						p.px(cx - 0.5 + dd[0], cy - 0.5 + dd[1], PAL[6] if (dd[0] != 0 or dd[1] != 0) else C.WHITE)
				p.glow(cx, cy, s * 0.8 + 4.0, PAL[5], 0.45 * (1.0 - ki))
			if b.glint and ki > 0.15 and ki < 1.6:
				glints.append([b, (ki - 0.15) / 1.45, 1.0])
			if ki < 1.4 and RNG.rand(frame, n, 9) < 0.35:
				mote(p, x + RNG.rand(frame, n, 10) * (s + 6.0) - 3.0, y + RNG.rand(frame, n, 11) * (s + 6.0) - 3.0, C.WHITE if RNG.rand(frame, n, 12) < 0.5 else PAL[6], RNG.rand(frame, n, 17) < 0.25)
		else:
			if ko < 0.35:
				var q: float = ko / 0.35
				square(p0, x, y, s, ink, PAL[4] if q < 0.4 else (PAL[5] if q < 0.75 else PAL[6]))
				p.glow(cx, cy, s * 0.8 + 3.0, PAL[4], 0.35 * q)
			elif ko < 0.75:
				var q: float = (ko - 0.35) / 0.4
				var h: float = s * (1.0 - M.ease("inQuad", q) * 0.85)
				square(p, cx - h / 2.0, cy - h / 2.0, h, 0, C.WHITE if q < 0.5 else PAL[6])
				p.glow(cx, cy, s * 0.8 + 4.0, PAL[5], 0.45 * (1.0 - q * 0.5))
			elif ko < 1.0:
				var q: float = (ko - 0.75) / 0.25
				for dd in CROSS:
					if (dd[0] == 0 and dd[1] == 0) or q < 0.5:
						p.px(cx - 0.5 + dd[0], cy - 0.5 + dd[1], PAL[6] if (dd[0] != 0 or dd[1] != 0) else C.WHITE)
				p.glow(cx, cy, s * 0.5 + 3.0, PAL[5], 0.35 * (1.0 - q))
			if b.glint and ko > 0.3:
				glints.append([b, (ko - 0.3) / 1.3, -1.0])
			if ko > 0.3 and ko < 1.5 and RNG.rand(frame, n, 13) < 0.3:
				mote(p, x + RNG.rand(frame, n, 14) * (s + 6.0) - 3.0, y + RNG.rand(frame, n, 15) * (s + 6.0) - 3.0, C.WHITE if RNG.rand(frame, n, 16) < 0.5 else PAL[6], RNG.rand(frame, n, 18) < 0.25)
	for g in glints:
		var u: float = g[1]
		if u <= 0.0 or u >= 1.0:
			continue
		var L: float = g[0].L * M.pow(M.sin(PI * u), 0.7)
		LIB.glint(p, g[0].gx, g[0].gy, L, g[0].spin * u * g[2] + 0.4, PAL[5], PAL[4])
		if g[0].L > 8.0:
			p.glow(g[0].gx, g[0].gy, 18.0 + L, PAL[5], 0.25 * M.sin(PI * u))
