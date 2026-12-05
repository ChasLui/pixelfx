const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Poisoned",
	desc = "Sick to the bone: green rolls up the body in waves, dark veins creep from a wound, toxic sweat drips and hisses; every 0.8 s it wobbles, blisters pop and a ring pulses out.",
	tags = ["status", "poison", "toxic", "dot", "debuff", "sick", "loop"],
	size = Vector2i(72, 64),
	origin = Vector2i(36, 54),
	duration = 1.6,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#0e1d14", "#173320", "#23552e", "#318232", "#55b92f", "#8eea3f", "#cfff63", "#f6ffc2"], veins = "#2c1a3a", seed = 5 },
}

const SICK := { turn = 0.8, crouch = 4, lean = 4, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 0.8, crouch = 5, lean = 5, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3, x = -1 }],
		[0.2, { turn = 0.8, crouch = 4, lean = 4, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3, x = 0 }],
		[0.5, { turn = 0.8, crouch = 4, lean = 4, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3, x = 1 }],
		[0.8, { turn = 0.8, crouch = 5, lean = 5, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3, x = 1 }],
		[1.0, { turn = 0.8, crouch = 4, lean = 4, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3, x = 0 }],
		[1.3, { turn = 0.8, crouch = 4, lean = 4, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3, x = -1 }],
		[1.6, { turn = 0.8, crouch = 5, lean = 5, hy = 1, fx = 2, fy = -20, bx = 8, by = -14, ffx = 3, fbx = -3, x = -1 }],
	],
}

const D := 1.6
const TICK := 0.8
const G := 760.0
static var _bd_key := ""
static var _bd_data := PackedByteArray()
static var _bd_res := {}

static func since(t: float) -> float:
	return L.wpos(t, TICK)

static func actor_alpha(_t: float, _o: Dictionary) -> float:
	return 0.0

static func walk_veins(veins: Array, S: Dictionary, R, x0: float, y0: float, ang0: float, len: float, depth: int) -> void:
	var on: Callable = S.on
	var x := x0
	var y := y0
	var ang := ang0
	var pts: Array = []
	var s := 0.0
	while s < len:
		ang += R.range(-0.5, 0.5)
		x += M.cos(ang)
		y += M.sin(ang)
		var rx := int(M.jround(x))
		var ry := int(M.jround(y))
		if not on.call(rx, ry):
			break
		pts.append([rx, ry, s / len])
		if depth < 2 and s > 2.0 and R.chance(0.16):
			walk_veins(veins, S, R, x, y, ang + R.sign_r() * R.range(0.6, 1.1), len * 0.55, depth + 1)
		s += 1.0
	veins.append(pts)

static func body(a: Dictionary, seed: int) -> Dictionary:
	var key := "%d:%d:%d:%s" % [a.mask.w, a.mask.h, seed, str(a.get("eyes"))]
	if key == _bd_key and a.mask.data == _bd_data:
		return _bd_res
	var S := L.shape(a)
	var H: int = S.h
	var W: int = S.w
	var on: Callable = S.on
	var R := RNG.Rng.new(seed * 7 + 3)
	var wmy := int(M.jround(H * 0.6))
	var row: Array = S.rows[wmy]
	var wx: int = row[1] - 1
	var wy := wmy
	var veins: Array = []
	for i in 4:
		walk_veins(veins, S, R, wx, wy, PI + (i / 4.0 - 0.45) * 2.2, 11.0, 0)
	var lum := func(x: int, y: int) -> float: return C.luma(L.color_at(a, x, y))
	var skin: Array = []
	for bp in S.body:
		if lum.call(bp[0], bp[1]) > 0.55 and on.call(bp[0] - 1, bp[1]) and on.call(bp[0] + 1, bp[1]):
			skin.append(bp)
	var pick := func(list: Array) -> Array:
		return list[int(floor(R.next() * list.size()))]
	var blisters: Array = []
	for t2 in 2:
		var batch: Array = []
		for k in 3:
			var cand: Array = []
			for bp in S.body:
				if bp[1] > 4 and on.call(bp[0] - 1, bp[1]) and on.call(bp[0] + 1, bp[1]) and on.call(bp[0], bp[1] - 1):
					cand.append(bp)
			var q: Array = pick.call(cand)
			batch.append({ x = q[0], y = q[1], r = R.range(1.1, 1.8) })
		blisters.append(batch)
	var eyes := L.eyes(a)
	var sweat: Array = []
	for e in eyes:
		sweat.append([e.x0 - 1 if e.x0 < W / 2.0 else e.x1 + 1, e.y0 - 1])
	for side in [-1, 1]:
		var hand: Array = []
		for bp in S.body:
			if bp[1] > H * 0.5 and bp[1] < H * 0.7 and (bp[0] <= row[0] + 1 if side < 0 else bp[0] >= row[1] - 1) and not on.call(bp[0], bp[1] + 1):
				hand.append(bp)
		if not hand.is_empty():
			sweat.append(hand[0])
	if sweat.is_empty():
		sweat.append(pick.call(skin if not skin.is_empty() else S.body))
	var res := { veins = veins, wound = [wx, wy], blisters = blisters, sweat = sweat }
	_bd_key = key
	_bd_data = a.mask.data
	_bd_res = res
	return res

static func offsets(t: float, H: int) -> Callable:
	var lean := 1.3 * M.sin((t / D) * M.TAU)
	var ph := since(t)
	var wob := ph < 0.12
	var w := M.sin((ph / 0.12) * PI) if wob else 0.0
	return func(my: float) -> int:
		return int(M.jround(lean * (1.0 - my / H) + w * M.sin(my * 0.42 + ph * 40.0)))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var P := C.fit(o.palette, 8)
	var ph := since(t)
	var k := ph / 0.55
	if k < 1.0:
		SIM.band(p, 0, 0, 5 + 22 * sqrt(k), 0.18, maxf(1.0, 2.5 * (1.0 - k)), 1.0 - k, [P[3], P[4], P[5], P[6]], func(g: float) -> bool: return M.sin(g) < 0)
	L.floor_light(p, -28.0, -3.0, 28.0, 6.0, 0.0, 0.5, 24.0, 4.0, P[4], 0.14 + 0.2 * M.exp(-ph / 0.2))

static func draw(p, t: float, o: Dictionary) -> void:
	var P := C.fit(o.palette, 8)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	var H: int = S.h
	var B := body(a, o.seed)
	var off := offsets(t, H)
	var ph := since(t)
	var tick := int(floor(t / TICK)) % 2
	var vein: int = C.hex(o.veins)
	var has_px: bool = a.get("pixels") != null and a.pixels.size() > 0
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_status_effects(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(P), S.body_xy, a.pixels if has_px else L._DUMMY_I32, L._DUMMY_F64, PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, S.body.size(), int(a.x), int(a.y), int(S.w), H, 1 if has_px else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, ph]))
	else:
		for bp in S.body:
			var mx: int = bp[0]
			var my: int = bp[1]
			var c := L.color_at(a, mx, my)
			var l := C.luma(c)
			var wave := 0.5 + 0.5 * M.sin(M.TAU * ((my / float(H)) * 1.6 + (t / D) * 2.0))
			var sick: int = P[int(M.clamp(int(M.jround(l * 6.2)) + 1, 1, 7))]
			var k := 0.22 + 0.4 * wave * wave
			var target := C.mix(sick, P[6], 0.3) if wave > 0.85 and l > 0.4 else sick
			p.px(a.x + mx + off.call(my), a.y + my, C.mix(c, target, k))
	var grow := M.smooth(0.0, D * 0.55, t) * (1.0 - M.smooth(D * 0.62, D, t)) * 1.15
	for pts in B.veins:
		for pt in pts:
			var x: int = pt[0]
			var y: int = pt[1]
			var u: float = pt[2]
			if u < grow:
				p.px(a.x + x + off.call(y), a.y + y, P[2] if u > grow - 0.12 else vein)
	var wx: int = B.wound[0]
	var wy: int = B.wound[1]
	p.px(a.x + wx + off.call(wy), a.y + wy, P[6])
	p.px(a.x + wx + off.call(wy) - 1, a.y + wy, P[3])
	p.glow(a.x + wx, a.y + wy, 6, P[5], 0.3)
	for bl in B.blisters[tick]:
		var x: float = a.x + bl.x + off.call(bl.y)
		var y: float = a.y + bl.y
		var grow2 := M.clamp(ph / 0.16)
		var pop := ph > 0.38
		if not pop:
			var r: float = bl.r * grow2
			p.circle(x, y, r + 0.6, P[3])
			p.circle(x - 0.2, y - 0.2, r, P[5])
			if r > 0.8:
				p.px(x - 0.5, y - 0.8, C.WHITE)
			p.glow(x, y, 4, P[5], 0.3 * grow2)
		elif ph < 0.56:
			var k := (ph - 0.38) / 0.18
			for j in 6:
				var an: float = (j / 6.0) * M.TAU + bl.x
				var d: float = bl.r + 0.5 + k * 3.5
				p.dot(x + M.cos(an) * d, y + M.sin(an) * d - k * 2.0, P[6] if j % 2 else P[5], 1.2 - k)
			p.glow(x, y, 6, P[6], 0.4 * (1.0 - k))
	for i in B.sweat.size():
		var sx: int = B.sweat[i][0]
		var sy: int = B.sweat[i][1]
		var per := D / 2.0
		var age := L.wpos(t - i * 0.37, per)
		var gather := 0.35
		var x: float = a.x + sx + 0.5 + off.call(sy)
		var y0: float = a.y + sy
		if age < gather:
			var k := age / gather
			var run := int(M.jround(k * 2.0))
			p.px(x, y0 + run, P[6] if k > 0.5 else P[5])
			if k > 0.5:
				p.px(x, y0 + run - 1, P[4])
			continue
		var f := age - gather
		var fall_h := -1.0 - (y0 + 2.0)
		var tf := sqrt((2.0 * maxf(1.0, fall_h)) / G)
		if f < tf:
			var y: float = y0 + 2.0 + 0.5 * G * f * f
			p.line(x, y - minf(3.0, G * f * 0.012), x, y, P[4])
			p.px(x, y, P[6])
			continue
		var h := f - tf
		if h > 0.4:
			continue
		var k2 := h / 0.4
		p.line(x - 1.0 - k2 * 2.0, -1, x + 1.0 + k2 * 2.0, -1, P[6] if k2 < 0.4 else P[4], 1.2 - k2)
		for j in 3:
			p.dot(x + (j - 1) * (2.0 + 3.0 * k2), -2.0 - j % 2 - 5.0 * k2 * (1.0 - k2), P[6], 1.0 - k2)
		p.disc(x + M.sin(k2 * 6.0) * 1.5, -3.0 - k2 * 6.0, 1.0 + 1.5 * k2, P[5], 0.35 * (1.0 - k2))
		p.glow(x, -1.5, 5, P[5], 0.35 * (1.0 - k2))
	var kb := ph / 0.55
	if kb < 1.0:
		SIM.band(p, 0, 0, 5 + 22 * sqrt(kb), 0.18, maxf(1.0, 2.5 * (1.0 - kb)), 1.0 - kb, [P[3], P[4], P[5], P[6]], func(g: float) -> bool: return M.sin(g) >= 0)
	p.glow(0, a.y + H * 0.45, 26, P[4], 0.14 + 0.2 * M.exp(-ph / 0.18))
