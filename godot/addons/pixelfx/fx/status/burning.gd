const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Burning",
	desc = "Burning over time: small flames lick from four hot spots, trailing sparks and thin smoke; every 0.6 s they flare, the body flashes white then orange, scorch marks spread.",
	tags = ["status", "fire", "burn", "dot", "debuff", "loop"],
	size = Vector2i(72, 80),
	origin = Vector2i(36, 70),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		char = ["#120c0a", "#2a1a14", "#4a2c1c"],
		smoke = "#5b5566",
		seed = 3,
	},
}

const A_POSE := { turn = 1.0, crouch = 2, lean = 2, fx = -13, fy = -38, bx = 12, by = -17, ffx = -3, ffy = -7, fbx = 5 }
const B_POSE := { turn = 0.9, crouch = 3, lean = -2, fx = -12, fy = -17, bx = 13, by = -38, ffx = -4, fbx = 4, fby = -7 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, A_POSE],
		[0.15, B_POSE, "snap"],
		[0.3, A_POSE, "snap"],
		[0.45, B_POSE, "snap"],
		[0.6, A_POSE, "snap"],
		[0.75, B_POSE, "snap"],
		[0.9, A_POSE, "snap"],
		[1.05, B_POSE, "snap"],
		[1.2, A_POSE, "snap"],
	],
}

const D := 1.2
const TICK := 0.6
const WIND := -14.0
static var _sp_key := ""
static var _sp_data := PackedByteArray()
static var _sp_res := {}

static func since(t: float) -> float:
	return L.wpos(t, TICK)

static func flare(t: float) -> float:
	return M.exp(-since(t) / 0.12)

static func actor_alpha(t: float, _o: Dictionary) -> float:
	return 0.0 if since(t) < 0.034 else 1.0

static func edge_of(S: Dictionary, H: int, q: float, side: int) -> Array:
	var my := int(M.jround(H * q))
	var row: Array = S.rows[my]
	return [row[0] if side < 0 else row[1], my]

static func spots(a: Dictionary, seed: int) -> Dictionary:
	var key := "%d:%d:%d:%d:%d" % [a.x, a.y, a.mask.w, a.mask.h, seed]
	if key == _sp_key and a.mask.data == _sp_data:
		return _sp_res
	var S := L.shape(a)
	var H: int = S.h
	var W: int = S.w
	var R := RNG.Rng.new(seed * 13 + 5)
	var hair := []
	for p in S.up:
		if p[0] < W * 0.42:
			if hair.is_empty() or p[1] < hair[1] or (p[1] == hair[1] and p[0] < hair[0]):
				hair = p
	var shoulder := []
	for p in S.up:
		if p[0] > W / 2.0 and p[1] > H * 0.4 and p[1] < H * 0.62:
			if shoulder.is_empty() or p[1] < shoulder[1] or (p[1] == shoulder[1] and p[0] < shoulder[0]):
				shoulder = p
	if shoulder.is_empty():
		shoulder = edge_of(S, H, 0.5, 1)
	var sources := [
		{ at = hair, side = -1, n = 3, h = 4.5 },
		{ at = shoulder, side = 1, n = 2, h = 4.0 },
		{ at = edge_of(S, H, 0.62, -1), side = -1, n = 2, h = 3.5 },
		{ at = edge_of(S, H, 0.6, 1), side = 1, n = 2, h = 3.5 },
	]
	var list: Array = []
	for i in sources.size():
		var sp: Dictionary = sources[i]
		var tongues: Array = []
		for j in sp.n:
			var dx: float = (j - (sp.n - 1) / 2.0) * 1.6 + R.range(-0.4, 0.4)
			var h: float = sp.h * R.range(0.8, 1.2)
			tongues.append({ dx = dx, h = h, n = i * 17 + j * 5 + seed })
		list.append({ x = a.x + sp.at[0] + 0.5, y = a.y + sp.at[1] + 1.5, tongues = tongues })
	var scorch: Array = []
	for tick in 2:
		var batch: Array = []
		for k in 2:
			var sp: Dictionary = list[(tick * 2 + k + 1) % list.size()]
			var cand: Array = []
			for bp in S.body:
				var x: int = bp[0]
				var y: int = bp[1]
				var lum := C.luma(L.color_at(a, x, y))
				if sqrt(M.pow(a.x + x + 0.5 - sp.x, 2.0) + M.pow(a.y + y + 0.5 - sp.y, 2.0)) < 9.0 and y > H * 0.42 and lum > 0.3 and lum < 0.6:
					cand.append([x, y])
			if cand.is_empty():
				for bp in S.body:
					if bp[1] > H * 0.45:
						cand.append(bp)
			var pick: Array = cand[int(floor(R.next() * cand.size()))]
			batch.append({ x = a.x + pick[0] + 0.5, y = a.y + pick[1] + 0.5, r = R.range(3.2, 4.4) })
		scorch.append(batch)
	var res := { list = list, scorch = scorch }
	_sp_key = key
	_sp_data = a.mask.data
	_sp_res = res
	return res

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	F.reverse()
	var a: Dictionary = o.actor
	var fl := flare(t)
	var flick := 0.8 + 0.2 * L.tnoise(t, D, 7.5, 3)
	L.floor_light(p, -30.0, -3.0, 30.0, 7.0, 0.0, 0.5, 26.0, 4.5, C.mix(F[3], F[4], 0.5), (0.16 + 0.22 * fl) * flick)
	var smoke_c := C.mix(C.hex(o.smoke), F[6], 0.2)
	var list: Array = spots(a, o.seed).list
	FLY.cycle(t, D, 16, o.seed + 4, func(r) -> float: return r.range(0.8, 1.2), func(age: float, life: float, r, i: int) -> void:
		var sp: Dictionary = list[i % list.size()]
		var x: float = sp.x + L.travel(WIND * 0.6, WIND * 0.5, 0.8, age) + M.sin(age * 4.0 + i) * 1.2
		var y: float = sp.y - 3.0 - L.travel(18.0, 6.0, 1.0, age)
		L.smoke(p, x, y, r.range(1.1, 1.9), age / life, smoke_c, 0.9))

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 9)
	F.reverse()
	var CH := C.fit(o.char, 3)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	var found := spots(a, o.seed)
	var list: Array = found.list
	var scorch: Array = found.scorch
	var ph := since(t)
	var tick := int(floor(t / TICK)) % 2
	var fl := flare(t)
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sc_list: Array = scorch[tick]
			var aux_f := PackedFloat64Array()
			aux_f.resize(maxi(1, sc_list.size()) * 3)
			for si in sc_list.size():
				var sc: Dictionary = sc_list[si]
				aux_f[si * 3] = float(sc.x)
				aux_f[si * 3 + 1] = float(sc.y)
				aux_f[si * 3 + 2] = float(sc.r)
			var sp: int = nat.khss_status_effects(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(F), S.body_xy, L._DUMMY_I32, aux_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, S.body.size(), int(a.x), int(a.y), sc_list.size(), int(CH[0]), int(CH[1])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, t]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			used_nat = true
	if not used_nat:
		if ph < 0.034:
			for bp in S.body:
				p.px(a.x + bp[0], a.y + bp[1], C.WHITE)
		elif ph < 0.22:
			var k := 1.0 - (ph - 0.034) / 0.186
			for bp in S.body:
				p.blend(a.x + bp[0], a.y + bp[1], F[4], 0.55 * k)
		for sc in scorch[tick]:
			var grow := M.clamp(ph / 0.14)
			var fade := 1.0 - M.clamp((ph - 0.25) / 0.33)
			var r: float = sc.r * (0.4 + 0.6 * grow)
			if fade <= 0.0:
				continue
			for bp in S.body:
				var mx: int = bp[0]
				var my: int = bp[1]
				var x: float = a.x + mx + 0.5
				var y: float = a.y + my + 0.5
				var d := sqrt(M.pow(x - sc.x, 2.0) + M.pow((y - sc.y) * 1.2, 2.0)) + RNG.rand(mx, my, 7) * 0.9
				if d > r:
					continue
				var edge: bool = d > r - 1.0
				if edge:
					p.dot(x - 0.5, y - 0.5, F[3] if RNG.rand(mx, my, int(floor(t * 20.0))) < 0.5 else F[4], fade * 1.2)
				else:
					p.dot(x - 0.5, y - 0.5, CH[0] if d < r * 0.5 else CH[1], fade * 1.1)
			p.glow(sc.x, sc.y, 6, F[4], 0.3 * fade)
	for sp in list:
		for tg in sp.tongues:
			var h: float = tg.h * (0.85 + 0.25 * L.tnoise(t, D, 5.0, tg.n)) * (1.0 + 1.6 * fl)
			L.tongue(p, sp.x + tg.dx, sp.y, h, 1.1 + 0.3 * fl, WIND * 0.08 * h / 4.0 + L.tnoise(t, D, 3.0, tg.n + 9) * 0.8, F, t, D, tg.n)
		p.glow(sp.x, sp.y - 2, 9 + 6 * fl, F[4], 0.22 + 0.35 * fl)
	FLY.cycle(t, D, 20, o.seed + 6, func(r) -> float: return r.range(0.5, 0.9), func(age: float, life: float, r, i: int) -> void:
		var sp: Dictionary = list[i % list.size()]
		var rx: float = r.range(-1.5, 1.5)
		var drift: float = r.range(-10.0, 6.0)
		var x: float = sp.x + rx + L.travel(WIND + drift, WIND * 0.6, 1.2, age) + M.sin(age * 9.0 + i) * 1.2 * age
		var y: float = sp.y - 2.0 + L.travel(-r.range(25.0, 55.0), -18.0, 1.4, age)
		L.ember(p, x, y, age / life, [F[1], F[3], F[5]], age + i))
	if ph < 0.3:
		for k in list.size():
			var sp: Dictionary = list[k]
			for j in 4:
				var an := -PI / 2.0 + (RNG.rand(k, j, tick) - 0.5) * 2.2
				var v := 50.0 + 50.0 * RNG.rand(k, j, 2)
				var x: float = sp.x + M.cos(an) * L.travel(v, 0.0, 3.0, ph)
				var y: float = sp.y - 2.0 + M.sin(an) * L.travel(v, 0.0, 3.0, ph) + 60.0 * ph * ph
				p.px(x, y, F[1] if ph < 0.12 else F[3])
				p.light(x, y, F[3], 0.4 * (1.0 - ph / 0.3))
