extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const CL = preload("res://addons/pixelfx/core/color.gd")

const WATER := ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"]
const ROCK := ["#141219", "#221f2b", "#34303f", "#4a4558", "#655f74", "#8a8498"]

static func bead(p, x: float, y: float, vx: float, vy: float, s: float, C: Array, a := 1.0) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp == 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var tail := minf(5.0, sp * 0.011)
	if tail >= 1.0:
		p.line(x - ux * (tail + 1.0), y - uy * (tail + 1.0), x - ux * 1.2, y - uy * 1.2, func(u: float, _v: float) -> int: return C[3] if u < 0.45 else (C[5] if s > 1.0 else C[4]), a)
	if s >= 3.0:
		p.circle(x, y, 1.75, C[4], a)
		p.circle(x - 0.25, y - 0.25, 1.15, C[6], a)
		p.dot(x - 0.7, y - 0.7, CL.WHITE, a)
	elif s >= 2.0:
		var X := int(floor(x))
		var Y := int(floor(y))
		p.dot(X, Y, CL.WHITE, a)
		p.dot(X + 1, Y, C[6], a)
		p.dot(X, Y + 1, C[5], a)
		p.dot(X + 1, Y + 1, C[4], a)
	else:
		p.dot(x, y, C[6] if sp > 160.0 else C[5], a)

static func ring(p, cx: float, cy: float, r: float, sy: float, k: float, C: Array, opts := {}) -> void:
	var n: int = opts.get("n", 2)
	var gap: float = opts.get("gap", 3.0)
	var half: int = opts.get("half", 0)
	var hot: bool = opts.get("hot", false)
	var glint: float = opts.get("glint", 0.0)
	var seed: float = opts.get("seed", 0.0)
	var wob: float = opts.get("wob", 0.0)
	if k <= 0.02 or r < 0.5:
		return
	var done_nat := false
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var cp := PackedInt32Array()
			cp.resize(C.size())
			for ci in C.size():
				cp[ci] = int(C[ci])
			var sp: int = nat.water_ring(p.C, p.L, p.frame.light_x0, p.frame.light_x1, cp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, cx, cy, r, sy, k, n, gap, half, hot, seed, wob)
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			done_nat = true
	if not done_nat:
		for j in n:
			var rr := r - j * gap
			if rr < 0.6:
				break
			var kj := k * (1.0 - j * 0.42)
			var m := maxi(6, int(ceil(rr * M.TAU * 1.3)))
			var need := 1.15 - 2.3 * minf(1.0, kj * 1.25)
			for i in m:
				var a := (float(i) / m) * M.TAU
				var s := M.sin(a)
				var near: bool = s > 0.0
				if (half > 0 and not near) or (half < 0 and near):
					continue
				if M.noise(a * 4.7 + seed * 13.1 + j * 5.3, seed) * 0.65 + M.noise(a * 11.3 + seed * 7.7, seed + 3.0) * 0.35 < need:
					continue
				var lit := kj * (1.0 if near else 0.7) * (0.88 - 0.12 * M.cos(a))
				var c: int = CL.WHITE if (hot and near and j == 0) else C[6 if lit > 0.7 else (5 if lit > 0.38 else 4)]
				var ra := (rr + wob * M.noise(a * 2.6 + seed * 1.9 + j, seed + 11.0)) if wob != 0.0 else rr
				var x := cx + M.cos(a) * ra
				var y := cy + s * ra * sy
				p.dot(x, y, c)
				if j == 0:
					p.light(x, y, C[4], 0.3 * lit)
	if glint > 0.0 and half >= 0:
		var x := cx + M.cos(2.05) * r
		var y := cy + M.sin(2.05) * r * sy
		p.px(x, y, CL.WHITE)
		p.glow(x, y, 3.0 + glint * 2.0, C[5], 0.35 * glint)

static func lace(p, cx: float, cy: float, rx: float, ry: float, k: float, C: Array, t: float, seed := 0.0) -> void:
	if k <= 0.01 or rx < 1.0:
		return
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			nat.water_lace(p.C, int(C[6]), p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, cx, cy, rx, ry, k, t, seed)
			return
	var sy := ry / rx
	p.shade(cx - rx, cy - ry, cx + rx, cy + ry, func(x: float, y: float, o) -> void:
		var dx := (x - cx) / rx
		var dy := (y - cy) / ry
		var d := dx * dx + dy * dy
		if d > 1.0:
			return
		var u := (x - cx) * 0.36
		var v := ((y - cy) / sy) * 0.36
		var n := M.noise2(u + seed * 7.13, v - t * 0.35, seed)
		var m := M.noise2(u * 2.2 - t * 0.3, v * 2.2 + seed * 3.1, seed + 9.0)
		var net := 1.0 - absf(n) * 4.6 + m * 0.3
		var need := 1.02 - k * (1.15 - d * 0.9)
		if net < need:
			return
		o.c = CL.WHITE if net > need + 0.4 else C[6])

static func billow(p, x: float, y: float, r: float, C: Array, a := 1.0) -> void:
	if r < 0.9:
		p.dot(x, y, C[6], a)
		return
	p.circle(x + r * 0.12, y + r * 0.2, r, C[4], a)
	p.circle(x, y, r * 0.84, C[6], a)
	if r > 1.6:
		p.circle(x - r * 0.3, y - r * 0.32, r * 0.46, CL.WHITE, a)

static func pebble(p, x: float, y: float, r: float, ST: Array) -> void:
	p.shade(x - r - 1, y - r - 1, x + r + 1, y + r + 1, func(px: float, py: float, o) -> void:
		var dx := px - x
		var dy := py - y
		var d := sqrt(dx * 1.1 * (dx * 1.1) + dy * dy)
		if d > r + 0.8:
			return
		var lit := (dx + dy) / maxf(0.5, r)
		o.c = ST[0] if d > r else (ST[5] if lit < -0.7 else (ST[4] if lit < 0.2 else (ST[3] if lit < 0.8 else ST[2]))))

static func rock() -> Array:
	return CL.ramp(ROCK)

class Drops extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/water/_lib.gd")

	var sy: float
	var g: float
	var drag: float
	var on_land = null
	var list: Array = []

	func _init(opts := {}) -> void:
		sy = opts.get("sy", 0.22)
		g = opts.get("g", 820.0)
		drag = opts.get("drag", 0.35)
		on_land = opts.get("onLand")

	func add(d: Dictionary) -> void:
		var life = d.get("life") if d.has("life") and d.get("life") != null else 4.0
		var m := { x = 0.0, z = 0.0, h = 0.0, vx = 0.0, vz = 0.0, vh = 0.0, s = 1.0, delay = 0.0 }
		for k in d:
			m[k] = d[k]
		m.life = float(life)
		m.max = float(life)
		list.append(m)

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		var k := drag * dt
		for i in range(list.size() - 1, -1, -1):
			var d: Dictionary = list[i]
			if d.delay > 0.0:
				d.delay -= dt
				continue
			d.life -= dt
			if d.life <= 0.0:
				list.remove_at(i)
				continue
			d.vh -= g * dt
			d.vx -= d.vx * k
			d.vz -= d.vz * k
			d.vh -= d.vh * k * 0.5
			d.x += d.vx * dt
			d.z += d.vz * dt
			d.h += d.vh * dt
			if d.h <= 0.0 and d.vh < 0.0:
				d.h = 0.0
				list.remove_at(i)
				if on_land != null:
					on_land.call(d)

	func draw(p, C: Array, layer = null) -> void:
		for d in list:
			if d.delay > 0.0 or (layer == "back" and d.z >= 0.0) or (layer == "front" and d.z < 0.0):
				continue
			var x: float = d.x
			var y: float = d.z * sy - d.h
			SELF.bead(p, x, y, d.vx, d.vz * sy - d.vh, d.s, C, minf(1.0, d.life / 0.2))
			p.glow(x, y, 2.5 + d.s, C[5], 0.1 + 0.05 * d.s)

class Ripples extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/water/_lib.gd")

	var sy: float
	var list: Array = []
	var seq := 0

	func _init(opts := {}) -> void:
		sy = opts.get("sy", 0.22)

	func add(x: float, z: float, r0: float, r1: float, life: float, o := {}) -> void:
		seq += 1
		list.append({ x = x, z = z, r0 = r0, r1 = r1, life = life, age = -float(o.get("delay", 0.0)), k = o.get("k", 1.0), n = o.get("n", 2), gap = o.get("gap", 3.0), hot = o.get("hot", 0.1), glint = o.get("glint", 0.0), seed = seq })

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var q: Dictionary = list[i]
			q.age += dt
			if q.age >= q.life:
				list.remove_at(i)

	func draw(p, C: Array, half := 0) -> void:
		for q in list:
			if q.age < 0.0:
				continue
			var u: float = q.age / q.life
			var r: float = q.r0 + (q.r1 - q.r0) * (1.0 - M.pow(1.0 - u, 2.6))
			var k: float = q.k * M.pow(1.0 - u, 1.7)
			SELF.ring(p, q.x, q.z * sy, r, sy, k, C, { n = q.n, gap = q.gap * (0.55 + 0.6 * u), half = half, hot = q.age < q.hot, glint = q.glint * k, seed = q.seed })

class Mist extends RefCounted:
	const CL = preload("res://addons/pixelfx/core/color.gd")

	var list: Array = []

	func add(x: float, y: float, vx: float, vy: float, r0: float, r1: float, life: float, c, a := 0.25, delay := 0.0) -> void:
		list.append({ x = x, y = y, vx = vx, vy = vy, r0 = r0, r1 = r1, life = life, max = life, c = CL.hex(c), a = a, delay = delay })

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var m: Dictionary = list[i]
			if m.delay > 0.0:
				m.delay -= dt
				continue
			m.life -= dt
			if m.life <= 0.0:
				list.remove_at(i)
				continue
			m.vx -= m.vx * 2.4 * dt
			m.vy -= m.vy * 2.4 * dt + 7.0 * dt
			m.x += m.vx * dt
			m.y += m.vy * dt

	func draw(p, haze = null) -> void:
		for m in list:
			if m.delay > 0.0:
				continue
			var age: float = 1.0 - m.life / m.max
			var r: float = m.r0 + (m.r1 - m.r0) * (1.0 - M.pow(1.0 - age, 2.2))
			var a: float = m.a * minf(1.0, age / 0.12) * M.pow(1.0 - age, 1.4)
			if a < 0.01:
				continue
			if p.sn == 0.0 and p.cs == 1.0 and not p._clipped and p._get_nat() != null:
				var nat = p._get_nat()
				if r >= 0.5:
					nat.disc_falloff(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, m.x, m.y, r, int(m.c), a * p.fade, 0)
				else:
					p.blend(m.x, m.y, m.c, a)
				if r * 0.55 >= 0.5:
					nat.disc_falloff(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, m.x - r * 0.2, m.y - r * 0.32, r * 0.55, CL.WHITE, a * 0.25 * p.fade, 1)
				else:
					p.blend(m.x - r * 0.2, m.y - r * 0.32, CL.WHITE, a * 0.25)
			else:
				p.disc(m.x, m.y, r, m.c, func(d: float, _ang: float) -> float: return a * (1.0 - d * d) * (1.0 - d * 0.5))
				p.disc(m.x - r * 0.2, m.y - r * 0.32, r * 0.55, CL.WHITE, func(d: float, _ang: float) -> float: return a * 0.25 * (1.0 - d) * (1.0 - d))
			if haze != null:
				p.glow(m.x, m.y, r * 1.5, haze, (0.16 * a) / m.a * minf(1.0, m.a * 3.0))
