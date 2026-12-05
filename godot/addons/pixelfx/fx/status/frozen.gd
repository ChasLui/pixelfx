const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Frozen",
	desc = "Chilled to the bone: frost ferns creep over the body, icicles hang from chin and hands and drip, breath steams, snow settles, a shiver every second, frost spreads underfoot.",
	tags = ["status", "ice", "freeze", "frozen", "cold", "chill", "debuff", "loop"],
	size = Vector2i(72, 64),
	origin = Vector2i(36, 54),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"], seed = 4 },
}

const STIFF := { turn = 0.9, crouch = 1, fx = -6, fy = -15, bx = 7, by = -15, ffx = -2, fbx = 3 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 0.9, crouch = 2, fx = -6, fy = -15, bx = 7, by = -15, ffx = -2, fbx = 3 }],
		[0.22, STIFF],
		[1.0, STIFF],
		[1.0, { turn = 0.9, crouch = 2, fx = -6, fy = -15, bx = 7, by = -15, ffx = -2, fbx = 3 }, "snap"],
		[1.22, STIFF],
		[2.0, { turn = 0.9, crouch = 2, fx = -6, fy = -15, bx = 7, by = -15, ffx = -2, fbx = 3 }],
	],
}

const D := 2.0
const SHIVER := 1.0
static var _pl_key := ""
static var _pl_data := PackedByteArray()
static var _pl_res := {}

static func since(t: float) -> float:
	return L.wpos(t, SHIVER)

static func actor_alpha(_t: float, _o: Dictionary) -> float:
	return 0.0

static func shake(t: float) -> int:
	if since(t) < 0.22:
		return 1 if int(floor(t * 50.0)) % 2 else -1
	return 0

static func sorted_roots(a: Array, R) -> Array:
	var w := a.duplicate()
	var n := w.size()
	if n < 2:
		return w
	var run := _count_run(w, 0, n, R)
	if run < n:
		_binary_insert(w, 0, run, n, R)
	return w

static func _count_run(w: Array, low_arg: int, high: int, R) -> int:
	var low := low_arg + 1
	if low == high:
		return 1
	var run_length := 2
	var is_descending: bool = R.next() - 0.5 < 0.0
	var previous: Variant = w[low]
	for idx in range(low + 1, high):
		var current: Variant = w[idx]
		var order: float = R.next() - 0.5
		if is_descending:
			if order >= 0.0:
				break
		else:
			if order < 0.0:
				break
		previous = current
		run_length += 1
	if is_descending:
		var lo := low_arg
		var hi := low_arg + run_length - 1
		while lo < hi:
			var tmp: Variant = w[lo]
			w[lo] = w[hi]
			w[hi] = tmp
			lo += 1
			hi -= 1
	return run_length

static func _binary_insert(w: Array, low: int, start_arg: int, high: int, R) -> void:
	var start := start_arg + 1 if low == start_arg else start_arg
	while start < high:
		var left := low
		var right := start
		var pivot: Variant = w[right]
		while left < right:
			var mid := left + ((right - left) >> 1)
			var order: float = R.next() - 0.5
			if order < 0.0:
				right = mid
			else:
				left = mid + 1
		var p := start
		while p > left:
			w[p] = w[p - 1]
			p -= 1
		w[left] = pivot
		start += 1

static func clear_under(on: Callable, x: int, y: int, H: int) -> int:
	var n := 0
	while n < 7 and y + 1 + n < H and not on.call(x, y + 1 + n):
		n += 1
	return n

static func best_hang(hangs: Array, pred: Callable, asc: bool) -> Variant:
	var best = null
	for h in hangs:
		if not pred.call(h):
			continue
		if best == null or (h[0] < best[0] if asc else h[0] > best[0]):
			best = h
	return best

static func plan(a: Dictionary, seed: int) -> Dictionary:
	var key := "%d:%d:%d:%s" % [a.mask.w, a.mask.h, seed, str(a.get("eyes"))]
	if key == _pl_key and a.mask.data == _pl_data:
		return _pl_res
	var S := L.shape(a)
	var H: int = S.h
	var W: int = S.w
	var on: Callable = S.on
	var R := RNG.Rng.new(seed * 11 + 1)
	var ferns: Array = []
	var pool: Array = []
	for sp in S.side:
		if sp[1] > H * 0.2 and sp[1] < H * 0.85:
			pool.append(sp)
	var roots: Array = sorted_roots(pool, R).slice(0, 6)
	for i in roots.size():
		var x := float(roots[i][0])
		var y := float(roots[i][1])
		var dir: int = roots[i][2]
		var ang := -0.5 if dir < 0 else PI + 0.5
		ang += R.range(-0.4, 0.4)
		for s in 9:
			x += M.cos(ang) * 1.1
			y += M.sin(ang) * 1.1
			var fx := int(M.jround(x))
			var fy := int(M.jround(y))
			if not on.call(fx, fy):
				break
			ferns.append([fx, fy, s / 9.0, i])
			if s % 2 == 1:
				for side in [-1, 1]:
					var ba: float = ang + side * 1.05
					var reach_len := 1.0 + M.jround(R.range(0, 2) * (1.0 - s / 9.0))
					var k := 1
					while k <= int(reach_len):
						var bx := int(M.jround(x + M.cos(ba) * k))
						var by := int(M.jround(y + M.sin(ba) * k))
						if on.call(bx, by):
							ferns.append([bx, by, (s + k * 0.6) / 9.0, i])
						k += 1
			ang += R.range(-0.25, 0.25)
	var hangs: Array = []
	for bp in S.body:
		var bx: int = bp[0]
		var by: int = bp[1]
		if not on.call(bx, by + 1) and on.call(bx, by - 1) and by < H * 0.72 and by > 4:
			hangs.append([bx, by, clear_under(on, bx, by, H)])
	var pruned: Array = []
	for h in hangs:
		if h[2] >= 4:
			pruned.append(h)
	var picks := [
		best_hang(pruned, func(h) -> bool: return h[1] < H * 0.36, true),
		best_hang(pruned, func(h) -> bool: return h[1] < H * 0.36, false),
		best_hang(pruned, func(h) -> bool: return h[1] >= H * 0.36 and h[1] < H * 0.5 and h[0] < W / 2.0, false),
		best_hang(pruned, func(h) -> bool: return h[1] >= H * 0.36 and h[1] < H * 0.5 and h[0] >= W / 2.0, true),
		best_hang(pruned, func(h) -> bool: return h[1] >= H * 0.5 and h[0] < W / 2.0, true),
		best_hang(pruned, func(h) -> bool: return h[1] >= H * 0.5 and h[0] >= W / 2.0, false),
	]
	var icicles: Array = []
	for pick in picks:
		if pick == null:
			continue
		var idx := icicles.size()
		icicles.append({ x = pick[0], y = pick[1] + 1, len = minf(pick[2] - 1.0, R.range(3.0, 5.5)), phase = R.next(), period = 1 if idx % 2 else 2 })
	var snow: Array = []
	for up in S.up:
		if up[1] < H * 0.6:
			snow.append([up[0], up[1], 1 + (1 if RNG.rand(up[0], seed, 3) < 0.45 else 0)])
	var eyes := L.eyes(a)
	var mouth: Array = [(eyes[0].x1 + eyes[1].x0 + 1) / 2.0, maxf(eyes[0].y1, eyes[1].y1) + 2] if eyes.size() == 2 else [W / 2.0, H * 0.38]
	var res := { ferns = ferns, icicles = icicles, snow = snow, mouth = mouth }
	_pl_key = key
	_pl_data = a.mask.data
	_pl_res = res
	return res

static func frost(p, F: Array, t: float, reach: float) -> void:
	var x := -ceili(reach) - 1.0
	while x <= reach + 1.0:
		var q := absf(x + 0.5) / reach
		var h := RNG.rand(x, 17)
		var k := 1.0 - q * q
		if q <= 1.0 + h * 0.15:
			var tw := M.sin((t / D) * M.TAU * 2.0 + RNG.rand(x, 3) * M.TAU) > 0.94
			p.px(x, 0, F[7] if (tw or h < 0.3) else (F[5] if q > 0.85 else F[6]))
			if h < 0.3 * k:
				p.px(x, -1, F[6])
			for j in range(1, 1 + int(M.jround(2.0 * k)) + 1):
				p.dot(x, j, F[5] if j == 1 else F[4], (1.05 - j / 4.0) * 0.85)
		x += 1.0

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var reach := 13.0 + 3.5 * M.sin((t / D) * M.TAU)
	L.floor_light(p, -28.0, -3.0, 28.0, 6.0, 0.0, 0.5, 24.0, 4.0, F[4], 0.24)
	frost(p, F, t, reach)

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 8)
	var a: Dictionary = o.actor
	var S := L.shape(a)
	var H: int = S.h
	var P := plan(a, o.seed)
	var dx := shake(t)
	var ph := since(t)
	var has_px: bool = a.get("pixels") != null and a.pixels.size() > 0
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		p._get_nat().khss_status_effects(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(F), S.body_xy, a.pixels if has_px else L._DUMMY_I32, S.mask_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 4, S.body.size(), int(a.x), int(a.y), int(S.w), H, 1 if has_px else 0, dx]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK]))
	else:
		var on: Callable = S.on
		for bp in S.body:
			var mx: int = bp[0]
			var my: int = bp[1]
			var c := L.color_at(a, mx, my)
			var lit := C.luma(c)
			var ice: int = F[int(M.clamp(int(M.jround(lit * 5.6)) + 1, 1, 7))]
			var rim: bool = not on.call(mx - 1, my) or not on.call(mx, my - 1) or not on.call(mx + 1, my)
			p.px(a.x + mx + dx, a.y + my, F[5] if (rim and lit < 0.3 and (my < H * 0.5 or not on.call(mx - 1, my))) else (F[3] if (rim and lit < 0.3) else C.mix(c, ice, 0.38)))
	var grow := 0.2 + 0.65 * M.smooth(0.05, 0.95, ph)
	for f in P.ferns:
		if f[2] < grow:
			p.px(a.x + f[0] + dx, a.y + f[1], C.WHITE if f[2] > grow - 0.1 else (F[6] if RNG.rand(f[0], f[1], 5) < 0.5 else F[5]))
	for s in P.snow:
		p.px(a.x + s[0] + dx, a.y + s[1] - 1, F[7])
		if s[2] > 1:
			p.px(a.x + s[0] + dx, a.y + s[1] - 2, F[7] if RNG.rand(s[0], s[1], 9) < 0.5 else F[6])
	for ic in P.icicles:
		var per: int = ic.period
		var u := L.wpos(t / per + ic.phase, 1.0)
		var ln: float = ic.len * (0.55 + 0.45 * M.smooth(0.0, 0.7, u))
		var x: float = a.x + ic.x + dx
		var y0: float = a.y + ic.y
		for j in range(0, int(ceil(ln))):
			var v := j / ln
			p.px(x, y0 + j, C.WHITE if v > 0.75 else (F[7] if v < 0.3 else F[6]))
			if v < 0.5:
				p.px(x + 1, y0 + j, F[4])
		if u > 0.7 and u < 0.86:
			p.px(x, y0 + ln, F[6])
		elif u >= 0.86:
			var f := (u - 0.86) * per
			var y: float = y0 + ln + 0.5 * 760.0 * f * f
			if y < -1.0:
				p.px(x, y, F[6])
				p.px(x, y - 1, F[5])
		p.glow(x, y0 + ln * 0.6, 4, F[5], 0.18)
	var mx0: float = P.mouth[0]
	var my0: float = P.mouth[1]
	for i in 4:
		var age := ph - 0.35 - i * 0.05
		if age < 0.0 or age > 0.65:
			continue
		var u := age / 0.65
		var x: float = a.x + mx0 + dx + 1.0 + L.travel(16.0, 0.0, 2.2, age) + i
		var y: float = a.y + my0 - L.travel(6.0, 3.0, 1.0, age) - i * 0.5
		var rad := 0.8 + 2.4 * sqrt(u)
		p.disc(x, y, rad, F[7], 0.5 * (1.0 - u) * minf(1.0, u * 8.0))
		p.disc(x - rad * 0.2, y - rad * 0.3, rad * 0.5, C.WHITE, 0.4 * (1.0 - u))
	FLY.cycle(t, D, 9, o.seed + 2, func(r) -> float: return r.range(1.2, 1.8), func(age: float, _life: float, r, _i: int) -> void:
		var x: float = r.range(-14, 14) + M.sin(age * 3.0 + r.next() * M.TAU) * 1.5
		var y: float = a.y - 16 + age * 14
		if y > a.y + 2:
			return
		p.dot(x, y, C.WHITE if r.next() < 0.5 else F[6], minf(1.0, age * 4.0)))
	if ph < 0.5:
		for i in 8:
			var side := 1.0 if i % 2 else -1.0
			var vx: float = side * (20.0 + 30.0 * RNG.rand(i, 4))
			var vy: float = -(20.0 + 30.0 * RNG.rand(i, 5))
			var x: float = side * (6.0 + 6.0 * RNG.rand(i, 6)) + vx * ph
			var y: float = a.y + 3.0 * RNG.rand(i, 7) + vy * ph + 0.5 * 300.0 * ph * ph
			p.dot(x, y, F[6] if i % 3 else C.WHITE, 1.2 - ph * 2.0)
	if ph < 0.25:
		SIM.sparkle(p, a.x + int(M.jround(S.w * 0.3)) + dx, a.y + 4, int(M.jround(3.0 * (1.0 - ph / 0.25))), F[6], F[5], 0.4)
	p.glow(0, a.y + H * 0.45, 30, F[4], 0.2 + 0.12 * M.exp(-ph / 0.2))
	p.glow(0, a.y + 2, 16, F[5], 0.1)
