extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FX = preload("res://addons/pixelfx/core/fx.gd")

static var _DUMMY_I32 := PackedInt32Array([0])

const VOID := ["#06040b", "#150c26", "#2a1150", "#461a84", "#6f2cc0", "#9d5cec", "#cfa6ff", "#f6eaff"]

const PK := { FLAME = 0, SOOT = 1 }

static func unlight_circle(p, x0: float, y0: float, x1: float, y1: float, cx: float, cy: float, r2: float, keep := 0.0) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.shadow_unlight_circle(p.L, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x0, y0, x1, y1, cx, cy, r2, keep)
			return
	unlight(p, x0, y0, x1, y1, func(x: float, y: float) -> bool: return (x - cx) * (x - cx) + (y - cy) * (y - cy) < r2, keep)

static func unlight(p, x0: float, y0: float, x1: float, y1: float, dark: Callable, keep := 0.0) -> void:
	var w: int = p.w
	var ox: int = p.ox
	var oy: int = p.oy
	var L: PackedInt32Array = p.L
	p.each(x0, y0, x1, y1, func(x: float, y: float, sx: int, sy: int) -> void:
		if not bool(dark.call(x, y)):
			return
		var i: int = (sy - oy) * w + (sx - ox)
		var d: int = L[i]
		if d == 0:
			return
		if keep <= 0.0:
			L[i] = 0
		else:
			L[i] = (255 << 24) | (int(((d >> 16) & 255) * keep) << 16) | (int(((d >> 8) & 255) * keep) << 8) | int((d & 255) * keep))

static func annulus(x: float, y: float, r0: float, r1: float, fn: Callable) -> void:
	var r02: float = r0 * r0 if r0 > 0.0 else -1.0
	var r12: float = r1 * r1
	for py in range(int(floor(y - r1)), int(ceil(y + r1)) + 1):
		var cy: float = py + 0.5
		var dy: float = cy - y
		var dy2: float = dy * dy
		if dy2 >= r12:
			continue
		var xo: float = sqrt(r12 - dy2)
		for px in range(int(floor(x - xo)), int(ceil(x + xo)) + 1):
			var cx: float = px + 0.5
			var dx: float = cx - x
			var d2: float = dx * dx + dy2
			if d2 < r12 and d2 >= r02:
				fn.call(cx, cy, sqrt(d2))

static func ring_fast(p, x: float, y: float, r: float, w: float, c, a = 1.0) -> void:
	if r <= 0.0:
		return
	var fc: bool = c is Callable
	var fa: bool = a is Callable
	if not fc and not fa and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.shadow_ring_fast(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, int(c) if c != null else 0, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, r, w, float(a), 0.0, 0.0]))
			return
	var r0: float = maxf(0.0, r - w)
	annulus(x, y, r0, r, func(cx: float, cy: float, d: float) -> void:
		var v: float = (d - r0) / ((r - r0) if r != r0 else 1.0)
		var ang: float = M.atan2(cy - y, cx - x) if (fc or fa) else 0.0
		var cc = c.call(v, ang) if fc else c
		var aa = a.call(v, ang) if fa else a
		p.dot(cx, cy, cc, aa))

static func ring_fast_cut(p, x: float, y: float, r: float, w: float, mode: int, c0: int, c1: int, c2: int, a: float, y_cut: float) -> void:
	if r <= 0.0:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.shadow_ring_fast(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, mode, c0, c1, c2]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, r, w, a, y_cut, 1.0]))
			return
	ring_fast(p, x, y, r, w, func(v: float, _ang: float) -> int:
		if mode == 1:
			return c0 if v > 0.6 else (c1 if v > 0.3 else c2)
		return c0 if v > 0.5 else c1, func(_v: float, g: float) -> float:
		return 0.0 if (y + M.sin(g) * r > y_cut) else a)

static func ring_light(p, x: float, y: float, R: float, w: float, c, k: float, keep = null) -> void:
	if w < 1.0 or k <= 0.004:
		return
	var col: int = C.hex(c)
	if keep == null and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.shadow_ring_light(p.L, p._lx0, p._lx1, PackedInt32Array([p.w, p.h, p.ox, p.oy, col, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade * p.lightK, x, y, R, w, k, 0.0]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	annulus(x, y, maxf(0.0, R - w), R + w, func(cx: float, cy: float, d: float) -> void:
		if keep != null and not bool(keep.call(cx, cy)):
			return
		var f: float = 1.0 - absf(d - R) / w
		p.light(cx, cy, col, f * f * k))

static func ring_light_cut(p, x: float, y: float, R: float, w: float, c, k: float, y_cut: float) -> void:
	if w < 1.0 or k <= 0.004:
		return
	var col: int = C.hex(c)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.shadow_ring_light(p.L, p._lx0, p._lx1, PackedInt32Array([p.w, p.h, p.ox, p.oy, col, 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade * p.lightK, x, y, R, w, k, y_cut]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	ring_light(p, x, y, R, w, c, k, func(_cx: float, cy_p: float) -> bool: return cy_p < y_cut)

static func halo(p, x: float, y: float, r0: float, r1: float, c, k: float) -> void:
	if r1 <= r0 or k <= 0.004:
		return
	var col: int = C.hex(c)
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.shadow_halo(p.L, p.frame.light_x0, p.frame.light_x1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x, y, r0, r1, col, k, p.fade * p.lightK)
			if sp >= 0:
				var ly0_h := sp & 0xFFFF
				var ly1_h := sp >> 16
				if ly0_h < p.frame.light_y0:
					p.frame.light_y0 = ly0_h
				if ly1_h > p.frame.light_y1:
					p.frame.light_y1 = ly1_h
				p.frame.has_light = true
			return
	var w: float = r1 - r0
	annulus(x, y, maxf(0.0, r0), r1, func(cx: float, cy: float, d: float) -> void:
		var f: float = 1.0 - (d - r0) / w
		p.light(cx, cy, col, f * f * k))

static func in_star(x: float, y: float, cx: float, cy: float, L: float, rot: float, q := 0.42) -> bool:
	if L <= 0.0:
		return false
	var c := M.cos(rot)
	var s := M.sin(rot)
	var dx: float = x - cx
	var dy: float = y - cy
	var u: float = absf(dx * c + dy * s) / L
	var v: float = absf(-dx * s + dy * c) / L
	return u < 1.0 and v < 1.0 and minf(u, v) <= M.pow(0.5, 1.0 / q) and M.pow(u, q) + M.pow(v, q) <= 1.0

static func black_star(cy: float, L: float, rot: float, short := 0.46, q := 0.32):
	return BlackStar.new(cy, L, rot, short, q)

class BlackStar extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/_lib.gd")

	var R0: int
	var cy: float
	var n: int
	var data: PackedByteArray

	func _init(p_cy: float, p_L: float, rot: float, short := 0.46, q := 0.32) -> void:
		cy = p_cy
		R0 = int(ceil(p_L)) + 2
		n = R0 * 2 + 1
		data.resize(n * n)
		var nat = SELF.FX.native()
		if nat != null:
			nat.shadow_black_star_op(SELF._DUMMY_I32, data, PackedInt32Array([0, R0, n]), PackedFloat64Array([cy, p_L, rot, short, q]))
			return
		for j in n:
			for i in n:
				var x: float = i - R0 + 0.5
				var y: float = cy + j - R0 + 0.5
				if SELF.in_star(x, y, 0.0, cy, p_L, rot, q) or SELF.in_star(x, y, 0.0, cy, p_L * short, rot + PI / 4.0, q):
					data[j * n + i] = 1
		for a in 4:
			var ca: float = M.cos(rot + (a * PI) / 2.0)
			var sa: float = M.sin(rot + (a * PI) / 2.0)
			var d := 0.0
			while d < p_L - 1.0:
				var i: int = int(floor(ca * d)) + R0
				var j: int = int(floor(sa * d)) + R0
				data[j * n + i] = 1
				d += 0.5

	func at(x: float, y: float) -> bool:
		var i: int = int(floor(x)) + R0
		var j: int = int(floor(y - cy)) + R0
		return i >= 0 and j >= 0 and i < n and j < n and data[j * n + i] == 1

	func unlight(p) -> void:
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.shadow_black_star_op(p.L, data, PackedInt32Array([2, R0, n, p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, cy]))
				return
		var Lb: PackedInt32Array = p.L
		var w: int = p.w
		var h: int = p.h
		var ox: int = p.ox
		var oy: int = p.oy
		for j in n:
			for i in n:
				if data[j * n + i] == 0:
					continue
				var x: float = i - R0 + 0.5
				var y: float = cy + j - R0 + 0.5
				var sx: int = p.cellX(x, y) - ox
				var sy: int = p.cellY(x, y) - oy
				if sx >= 0 and sy >= 0 and sx < w and sy < h:
					Lb[sy * w + sx] = 0

	func draw_cut(p, c, rim, cut_cy: float, cut_r2: float) -> void:
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.shadow_black_star_op(p.C, data, PackedInt32Array([1, R0, n, p.w, p.h, p.ox, p.oy, int(c), int(rim)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, cy, cut_cy, cut_r2]))
				return
		draw(p, c, rim, func(x: float, y: float) -> bool: return x * x + (y - cut_cy) * (y - cut_cy) < cut_r2)

	func draw(p, c, rim, skip) -> void:
		if skip == null and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.shadow_black_star_op(p.C, data, PackedInt32Array([1, R0, n, p.w, p.h, p.ox, p.oy, int(c), int(rim)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, cy, 0.0, 0.0]))
				return
		for j in n:
			for i in n:
				var x: float = i - R0 + 0.5
				var y: float = cy + j - R0 + 0.5
				if data[j * n + i] == 1:
					p.px(x, y, c)
				elif rim != 0 and (skip == null or not bool(skip.call(x, y))) and (at(x - 1.0, y) or at(x + 1.0, y) or at(x, y - 1.0) or at(x, y + 1.0)):
					p.px(x, y, rim)

static func attract(list: Array, x: float, y: float, G: float, reach: float, swirl: float, r0: float, dt: float, w = null, vmax := INF) -> int:
	var eaten := 0
	var i: int = list.size() - 1
	while i >= 0:
		var q: Dictionary = list[i]
		var wt = 1.0 if w == null else w.call(q)
		if float(wt) == 0.0 or q.delay > 0.0:
			i -= 1
			continue
		var dx: float = x - q.x
		var dy: float = y - q.y
		var d2: float = dx * dx + dy * dy
		if d2 > reach * reach:
			i -= 1
			continue
		var d: float = sqrt(d2)
		if d == 0.0:
			d = 1.0
		if d < r0:
			list.remove_at(i)
			eaten += 1
			i -= 1
			continue
		var a: float = (G / (d2 + r0 * r0)) * minf(1.0, (reach - d) / (reach * 0.25)) * float(wt) * dt
		var ux: float = dx / d
		var uy: float = dy / d
		q.vx += (ux - uy * swirl) * a
		q.vy += (uy + ux * swirl) * a
		var drag: float = minf(0.2, (1.0 - d / reach) * 1.6 * dt)
		q.vx -= q.vx * drag
		q.vy -= q.vy * drag
		var v: float = sqrt(q.vx * q.vx + q.vy * q.vy)
		if v > vmax:
			q.vx *= vmax / v
			q.vy *= vmax / v
		i -= 1
	return eaten

class Puffs extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")

	var R
	var list: Array = []
	var t := 0.0
	var F: Array
	var soot: Array
	var cap: int
	var rim: Array
	var floor_cb = null

	func _init(o: Dictionary) -> void:
		R = o.rng
		F = C.ramp(o.flame)
		soot = C.ramp(o.soot)
		cap = C.hex(o.cap)
		rim = C.ramp(o.rim)
		floor_cb = o.get("floor")

	func spawn(k: int, x: float, y: float, vx: float, vy: float, life: float, size: float, delay := 0.0, smokes := false) -> void:
		list.append({ k = k, x = x, y = y, vx = vx, vy = vy, life = life, max = life, size = size, delay = delay, smokes = smokes, seed = R.next() * 100.0 })

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		t += dt
		var tt: float = t
		for i in range(list.size() - 1, -1, -1):
			var q: Dictionary = list[i]
			if q.delay > 0.0:
				q.delay -= dt
				continue
			q.life -= dt
			if q.life <= 0.0:
				if q.k == SELF.PK.FLAME and q.smokes:
					spawn(SELF.PK.SOOT, q.x, q.y - 1.0, q.vx * 0.5, q.vy * 0.5 - 6.0, R.range(0.9, 1.6), q.size * 1.25)
				list.remove_at(i)
				continue
			if q.k == SELF.PK.FLAME:
				q.vy -= 95.0 * dt
				q.vx += M.sin(tt * 17.0 + q.seed) * 30.0 * dt
				q.vx -= q.vx * 5.0 * dt
				q.vy -= q.vy * 3.2 * dt
			else:
				q.vy -= 18.0 * dt
				q.vx += M.sin(tt * 1.3 + q.seed) * 8.0 * dt
				q.vx -= q.vx * 1.6 * dt
				q.vy -= q.vy * 1.3 * dt
			q.x += q.vx * dt
			q.y += q.vy * dt
			if floor_cb != null and q.k == SELF.PK.SOOT:
				var f: float = floor_cb.call(q.x) - q.size * 0.6
				if q.y > f:
					q.y = f
					q.vy = minf(0.0, q.vy)
					q.vx *= 1.0 - 2.0 * dt

	func draw(p, kind: int, light = null) -> void:
		var F2: Array = F
		var n: int = F2.size()
		for q in list:
			if q.delay > 0.0 or q.k != kind:
				continue
			var k: float = q.life / q.max
			var age: float = 1.0 - k
			var x: float = q.x
			var y: float = q.y
			if q.k == SELF.PK.FLAME:
				var heat: float = minf(0.999, M.pow(age, 0.62) + fmod(q.seed, 1.0) * 0.1)
				var idx: int = mini(n - 2, int(floor(heat * (n - 1))))
				var r: float = q.size * (0.55 + 0.45 * minf(1.0, age * 7.0)) * (1.0 - age * 0.55)
				var c: int = F2[idx]
				if idx >= n - 3:
					p.disc(x, y, r, c, minf(1.0, k * 3.0) * 0.8)
				else:
					p.circle(x, y, r, F2[mini(n - 1, idx + 2)])
					p.circle(x - r * 0.16, y - r * 0.22, r * 0.78, c)
					if r > 1.6:
						p.circle(x, y - r * 0.9, r * 0.42, c)
					if idx <= 3 and r > 1.8:
						p.circle(x - r * 0.28, y - r * 0.34, r * 0.36, F2[maxi(0, idx - 1)])
					if idx < 6:
						p.glow(x, y, r * 2.4 + 2.0, c, 0.2 * k)
				continue
			var r2: float = q.size * (0.65 + minf(1.0, age * 2.5) * 0.45 + age * 0.45)
			var a: float = minf(1.0, age * 10.0) * minf(1.0, k * 2.2) * 0.72
			var body: int = C.mix(soot[0], soot[1], age)
			var edge: float = a * 0.5
			var core: float = 1.0 - (1.0 - a * 0.5) * (1.0 - a * 0.62)
			if r2 >= 0.5 and p.sn == 0.0 and p.cs == 1.0 and not p._clipped and p._get_nat() != null:
				p._get_nat().disc_step(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x, y + r2 * 0.06, r2, body, 0.72, core * p.fade, edge * p.fade)
			else:
				var shade_of_edge := func(d: float, _ang: float) -> float: return core if d < 0.72 else edge
				p.disc(x, y + r2 * 0.06, r2, body, shade_of_edge)
			var lk: float = 0.0 if light == null else light.k
			if lk < 0.5:
				p.disc(x - r2 * 0.2, y - r2 * 0.32, r2 * 0.48, cap, a * 0.32 * (1.0 - age * 0.7) * (1.0 - lk * 2.0))
			if lk <= 0.02:
				continue
			var lx: float = light.x - x
			var ly: float = light.y - y
			var dl: float = sqrt(lx * lx + ly * ly)
			if dl == 0.0:
				dl = 1.0
			var ux: float = lx / dl
			var uy: float = ly / dl
			var lit: float = minf(1.0, light.k * M.clamp(1.3 - dl / light.reach)) * a
			if lit <= 0.02:
				continue
			var hot: int = rim[0]
			var warm: int = rim[1]
			var dim: int = rim[2]
			p.disc(x + ux * r2 * 0.26, y + uy * r2 * 0.26, r2 * 0.72, dim, lit * 0.55)
			p.disc(x + ux * r2 * 0.5, y + uy * r2 * 0.5, r2 * 0.46, warm, lit * 0.5)
			if r2 > 3.0:
				p.disc(x + ux * r2 * 0.68, y + uy * r2 * 0.68, r2 * 0.24, hot, lit * 0.4)

static func shard(p, b: Dictionary, pal: Array, lx: float, ly: float, lk: float) -> void:
	var fa: float = minf(1.0, b.life / 0.4)
	var L: float = maxf(2.0, b.s)
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var pp := PackedInt32Array()
			pp.resize(pal.size())
			for pi in pal.size():
				pp[pi] = int(pal[pi])
			nat.shadow_shard(p.C, pp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, float(b.x), float(b.y), float(b.a), float(b.s), fa, lx, ly, lk)
			if lk > 0.04:
				p.glow(b.x, b.y, 3.0 + L * 0.6, pal[5], 0.2 * lk * fa)
			return
	var ca: float = M.cos(b.a)
	var sa: float = M.sin(b.a)
	var W: float = maxf(2.0, L * 0.55)
	var side: float = 1.0 if -sa * (lx - b.x) + ca * (ly - b.y) > 0.0 else -1.0
	var rim: int = pal[6] if lk > 0.6 else (pal[5] if lk > 0.3 else (pal[4] if lk > 0.08 else pal[3]))
	var E: float = L / 2.0 + 1.5
	p.shade(b.x - E, b.y - E, b.x + E, b.y + E, func(x: float, y: float, out) -> void:
		var dx: float = x - b.x
		var dy: float = y - b.y
		var u: float = dx * ca + dy * sa
		var v: float = (-dx * sa + dy * ca) * side
		if u < -L / 2.0 - 0.4 or u > L / 2.0 + 0.4:
			return
		var half: float = ((W / 2.0) * (L / 2.0 - u)) / L + 0.4
		if absf(v) > half:
			return
		out.a = fa
		if u > L / 2.0 - 1.3 and lk > 0.3:
			out.c = C.WHITE
		elif v > half - 1.0:
			out.c = rim if u > -L / 4.0 else pal[maxi(3, pal.find(rim) - 1)]
		elif v < -half + 1.0:
			out.c = pal[1]
		else:
			out.c = pal[2])
	if lk > 0.04:
		p.glow(b.x, b.y, 3.0 + L * 0.6, pal[5], 0.2 * lk * fa)

class Drops extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var list: Array = []
	var floor_cb: Callable
	var on_land = null
	var g: float

	func _init(o := {}) -> void:
		floor_cb = o.get("floor") if o.get("floor") != null else func(_x: float) -> float: return 0.0
		on_land = o.get("onLand")
		g = o.get("g") if o.get("g") != null else 0.8

	func add(x: float, y: float, vx: float, vy: float, size := 1.0) -> void:
		list.append({ x = x, y = y, vx = vx, vy = vy, size = size })

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var d: Dictionary = list[i]
			d.vy += SIM.GRAVITY * g * dt
			d.vx -= d.vx * 0.4 * dt
			d.x += d.vx * dt
			d.y += d.vy * dt
			var f: float = floor_cb.call(d.x)
			if d.vy > 0.0 and d.y >= f:
				if on_land != null:
					on_land.call(d.x, f, d.vy, d.size)
				list.remove_at(i)

	func draw(p, body, shine) -> void:
		for d in list:
			var up: bool = d.vy < 0.0
			p.px(d.x, d.y, body)
			if d.size > 1.4:
				p.px(d.x, d.y + (1 if up else -1), body)
			p.px(d.x, d.y - (1 if (d.size > 1.4 and not up) else 0), shine)

static func floor_pool(p, pal: Array, rx: float, t: float, ripples: Array) -> void:
	if rx < 1.0:
		return
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var pp := PackedInt32Array()
			pp.resize(pal.size())
			for pi in pal.size():
				pp[pi] = int(pal[pi])
			var nr := ripples.size()
			var rxa := PackedFloat64Array()
			var rt0 := PackedFloat64Array()
			var rwa := PackedFloat64Array()
			var rlf := PackedFloat64Array()
			rxa.resize(maxi(1, nr))
			rt0.resize(maxi(1, nr))
			rwa.resize(maxi(1, nr))
			rlf.resize(maxi(1, nr))
			for ri in nr:
				var r: Dictionary = ripples[ri]
				rxa[ri] = float(r.x)
				rt0[ri] = float(r.t0)
				rwa[ri] = float(r.w)
				rlf[ri] = float(r.life)
			nat.shadow_floor_pool(p.C, pp, rxa, rt0, rwa, rlf, nr, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, rx, t)
			return
	var ry: float = rx * 0.17 + 0.6
	p.shade(-rx - 3.0, -ry - 2.0, rx + 3.0, ry + 2.0, func(x: float, y: float, out) -> void:
		var dx: float = x / rx
		var dy: float = (y - 0.5) / ry
		var d: float = sqrt(dx * dx + dy * dy)
		if d > 1.18:
			return
		if d > 1.0:
			if dy < 0.0 and d < 1.09:
				out.c = pal[6] if absf(dx) < 0.55 else (pal[5] if absf(dx) < 0.85 else pal[4])
				return
			if dy >= 0.0 and d < 1.09:
				out.c = pal[2]
				return
			if y > -0.5 and M.noise(x * 0.7, 9) > 0.15:
				out.c = pal[1]
			return
		for r in ripples:
			var age: float = t - r.t0
			var rr: float = age * 46.0 * r.w + 1.0
			var ex: float = x - r.x
			var ey: float = (y - 0.5) / 0.17
			var e: float = sqrt(ex * ex + ey * ey)
			if e == 0.0:
				e = 1.0
			var g: float = sqrt(ex * ex + M.pow(ey / 0.17, 2.0)) / e
			if absf(e - rr) < 0.55 * g and age < r.life:
				out.c = pal[4] if age < r.life * 0.5 else pal[3]
				return
		if dy < -0.55 and dy > -0.85 and M.noise(x * 0.25 + t * 1.3, 4) > 0.2:
			out.c = pal[5] if M.noise(x * 0.6 - t * 2.0, 6) > 0.55 else pal[2]
			return
		if dy < -0.35 and d > 0.72:
			out.c = pal[3] if d > 0.9 else pal[2]
			return
		out.c = pal[1] if d > 0.86 else pal[0])
