extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SELF = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const LX := -0.6
const LY := -0.8

static var _MASK := PackedByteArray()
static var _FACE := PackedByteArray()
static var _RL := PackedFloat32Array()
static var _RR := PackedFloat32Array()
static var _RU := PackedFloat32Array()

static func _static_init() -> void:
	_MASK.resize(64 * 64)
	_FACE.resize(64 * 64)
	_RL.resize(400)
	_RR.resize(400)
	_RU.resize(400)

static func stone_shape(R, n := -1) -> Array:
	if n < 0:
		n = R.int_r(5, 7)
	var pts := []
	var a0: float = R.range(0, MATH.TAU)
	var squash: float = R.range(0.7, 1)
	for i in n:
		var a: float = a0 + ((i + R.range(-0.28, 0.28)) * MATH.TAU) / n
		var r: float = R.range(0.72, 1.12)
		pts.append([MATH.cos(a) * r, MATH.sin(a) * r * squash])
	return pts

static func _in_poly(V: Array, x: float, y: float) -> bool:
	var inside := false
	var n := V.size()
	var j := n - 1
	for i in n:
		var xi: float = V[i][0]
		var yi: float = V[i][1]
		var xj: float = V[j][0]
		var yj: float = V[j][1]
		if (yi > y) != (yj > y) and x < ((xj - xi) * (y - yi)) / (yj - yi) + xi:
			inside = not inside
		j = i
	return inside

static func _rock_at(i: int, j: int, n: int) -> bool:
	return i >= 0 and j >= 0 and i < n and j < n and _MASK[j * 64 + i] == 1

static func draw_rock(p, x: float, y: float, s: float, a: float, pts: Array, S: Array, alpha := 1.0, white := false) -> void:
	var n := S.size()
	var top := n - 2
	var ca := MATH.cos(a)
	var sa := MATH.sin(a)
	if s < 1.4:
		p.dot(x, y, S[top - 1], alpha)
		p.dot(x + 1, y, S[top - 3], alpha)
		return
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null and pts.size() <= 32:
			var np := pts.size()
			var pxa := PackedFloat64Array()
			var pya := PackedFloat64Array()
			pxa.resize(np)
			pya.resize(np)
			for i in np:
				pxa[i] = float(pts[i][0])
				pya[i] = float(pts[i][1])
			var sp_i := PackedInt32Array()
			sp_i.resize(n)
			for i in n:
				sp_i[i] = int(S[i])
			nat.nature_draw_rock(p.C, pxa, pya, np, sp_i, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, x, y, s, a, alpha, white)
			return
	var V := []
	for pt in pts:
		var u: float = pt[0]
		var v: float = pt[1]
		V.append([(u * ca - v * sa) * s, (u * sa + v * ca) * s])
	var ang := []
	for vv in V:
		ang.append(MATH.atan2(vv[1], vv[0]))
	var lit := []
	var m := V.size()
	for i in m:
		var ax: float = V[i][0]
		var ay: float = V[i][1]
		var bx: float = V[(i + 1) % m][0]
		var by: float = V[(i + 1) % m][1]
		var ex := bx - ax
		var ey := by - ay
		var l := sqrt(ex * ex + ey * ey)
		if l == 0.0:
			l = 1.0
		var nx := ey / l
		var ny := -ex / l
		if nx * (ax + bx) + ny * (ay + by) < 0.0:
			nx = -nx
			ny = -ny
		lit.append(nx * LX + ny * LY)
	var X0 := int(floor(x)) - int(ceil(s * 1.25)) - 1
	var Y0 := int(floor(y)) - int(ceil(s * 1.25)) - 1
	var N := mini(62, 2 * int(ceil(s * 1.25)) + 3)
	for j in N:
		for i in N:
			var dx := X0 + i + 0.5 - x
			var dy := Y0 + j + 0.5 - y
			var k := j * 64 + i
			_MASK[k] = 1 if _in_poly(V, dx, dy) else 0
			if _MASK[k] == 0:
				continue
			var g := MATH.atan2(dy, dx)
			var f := 0
			for q in ang.size():
				var a0: float = ang[q]
				var a1: float = ang[(q + 1) % ang.size()]
				var d := fmod(g - a0, MATH.TAU)
				var span := fmod(a1 - a0, MATH.TAU)
				if d < 0.0:
					d += MATH.TAU
				if span < 0.0:
					span += MATH.TAU
				if d <= span:
					f = q
					break
			_FACE[k] = f
	for j in range(-1, N + 1):
		for i in range(-1, N + 1):
			var X := X0 + i
			var Y := Y0 + j
			if not _rock_at(i, j, N):
				if _rock_at(i - 1, j, N) or _rock_at(i + 1, j, N) or _rock_at(i, j - 1, N) or _rock_at(i, j + 1, N):
					p.dot(X, Y, S[0], alpha)
				continue
			if white:
				p.dot(X, Y, COLOR.WHITE, alpha)
				continue
			var L: float = lit[_FACE[j * 64 + i]]
			var edge: bool = not _rock_at(i - 1, j, N) or not _rock_at(i + 1, j, N) or not _rock_at(i, j - 1, N) or not _rock_at(i, j + 1, N)
			var c: int
			if L > 0.55:
				c = S[top]
			elif L > 0.15:
				c = S[top - 1]
			elif L > -0.3:
				c = S[top - 2]
			else:
				c = S[top - 3]
			if edge:
				c = S[top + 1] if L > 0.3 else (S[maxi(1, top - 4)] if L < -0.2 else c)
			p.dot(X, Y, c, alpha)

static func _spike_hw(u: float, side: int, w: float, sp: Dictionary) -> float:
	var v := (w / 2.0) * MATH.pow(maxf(0.0, 1.0 - u), 0.85) + 0.3
	for nn in sp.notches:
		if int(nn.side) == side and u > float(nn.u) and u < float(nn.u) + 0.07:
			v -= float(nn.d) * (1.0 - u * 0.5)
	return maxf(0.0, v)

static func draw_spike(p, x: float, base: float, h: float, w: float, lean: float, sp: Dictionary, S: Array, opts := {}) -> void:
	if h < 1.5:
		return
	var a: float = 1.0
	if opts.get("a") != null:
		a = opts.get("a")
	var white := bool(opts.get("white", false))
	var glint: float = -1.0
	if opts.get("glint") != null:
		glint = opts.get("glint")
	var clip: float = 1.0
	if opts.get("clip") != null:
		clip = opts.get("clip")
	var floor_y: float = INF
	if opts.get("floor") != null:
		floor_y = float(opts.get("floor"))
	var half := 0
	if opts.get("half") != null:
		half = int(opts.get("half"))
	var has_cracks: bool = opts.get("cracks") != null and float(opts.get("crack", 0.0)) > 0.0
	var done_nat := false
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var nS := S.size()
			var sp_i := PackedInt32Array()
			sp_i.resize(nS)
			for si in nS:
				sp_i[si] = int(S[si])
			var notches: Array = sp.notches
			var nn_c := notches.size()
			var nu := PackedFloat64Array()
			var nside := PackedInt32Array()
			var nd := PackedFloat64Array()
			nu.resize(maxi(1, nn_c))
			nside.resize(maxi(1, nn_c))
			nd.resize(maxi(1, nn_c))
			for ni in nn_c:
				nu[ni] = float(notches[ni].u)
				nside[ni] = int(notches[ni].side)
				nd[ni] = float(notches[ni].d)
			var st_a: Array = sp.strata
			var ns_c := st_a.size()
			var st_p := PackedFloat64Array()
			st_p.resize(maxi(1, ns_c))
			for si in ns_c:
				st_p[si] = float(st_a[si])
			var pf := PackedFloat64Array([x, base, h, w, lean, a, glint, clip, floor_y, float(sp.slope)])
			var pi := PackedInt32Array([1 if white else 0, half, int(sp.seed)])
			nat.nature_draw_spike(p.C, sp_i, nS, nu, nside, nd, nn_c, st_p, ns_c, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, pf, pi)
			if not has_cracks:
				return
			done_nat = true
	var Y0 := int(floor(base - h)) - 2
	var NR := mini(400, int(ceil(base)) - Y0 + 2)
	for k in NR:
		var u := (base - (Y0 + k + 0.5)) / h
		_RU[k] = u
		if u < 0.0 or u > 1.0 or Y0 + k + 0.5 > floor_y:
			_RL[k] = INF
			_RR[k] = -INF
		else:
			_RL[k] = x + lean * u - _spike_hw(u, -1, w, sp)
			_RR[k] = x + lean * u + _spike_hw(u, 1, w, sp)
	var inside := func(px: float, py: float) -> bool:
		var k := int(py - Y0)
		var fx := px + 0.5
		if k < 0 or k >= NR or fx < SELF._RL[k] or fx > SELF._RR[k]:
			return false
		if clip < 1.0 and SELF._RU[k] > clip + (RNG.rand(px, 77) - 0.5) * 0.07:
			return false
		if half == 0:
			return true
		var q := ((fx - SELF._RL[k]) / maxf(0.5, SELF._RR[k] - SELF._RL[k])) * 2.0 - 1.0
		return q < -0.18 if half < 0 else q >= -0.18
	if not done_nat:
		var X0 := int(floor(x - w / 2.0 - absf(lean) - 2.0))
		var X1 := int(ceil(x + w / 2.0 + absf(lean) + 2.0))
		var py := int(floor(base - h)) - 1
		while py < int(ceil(base)):
			var px := X0
			while px <= X1:
				if not inside.call(px, py):
					if py + 0.5 <= floor_y and (inside.call(px - 1, py) or inside.call(px + 1, py) or inside.call(px, py + 1) or (inside.call(px, py - 1) and py < base - 1.0)):
						p.dot(px, py, S[0], a)
				elif white:
					p.dot(px, py, COLOR.WHITE, a)
				else:
					var k0 := py - Y0
					var u: float = _RU[k0]
					var c := x + lean * u
					var l: float = _RL[k0]
					var r: float = _RR[k0]
					var fx := px + 0.5
					var band := 0
					var st := false
					for sv in sp.strata:
						var d := u * h - float(sv) * h - float(sp.slope) * (fx - c)
						if d > 0.0:
							band += 1
						if absf(d) < 0.5:
							st = true
					var jog := (RNG.rand(band, sp.seed) - 0.5) * 0.3
					var q := ((fx - l) / maxf(0.5, r - l)) * 2.0 - 1.0
					var qr := -0.18 + jog
					var i := 0
					if u > 0.93:
						i = 7 if q < qr + 0.3 else 5
					elif absf(q - qr) < maxf(0.09, 0.55 / maxf(1.0, r - l)):
						i = 7
					elif q < qr:
						i = 7 if fx - l < 1.0 else (6 if q < -0.5 + jog else 5)
					else:
						i = 3 if r - fx < 1.0 else (4 if q < 0.38 + jog else 2)
					if st and i < 7:
						i -= 1
					var fleck := RNG.rand(px * 7 + 3, py * 13 + 5)
					if fleck < 0.035:
						i = 7 if q < qr else i - 1
					elif fleck > 0.965:
						i -= 1
					if glint >= 0.0 and q < qr + 0.1:
						var g := absf(u - glint)
						if g < 0.035:
							i = 8
						elif g < 0.07:
							i = maxi(i, 7)
					p.dot(px, py, COLOR.WHITE if i >= 8 else S[clampi(i, 0, S.size() - 1)], a)
				px += 1
			py += 1
	if opts.get("cracks") != null and float(opts.get("crack", 0.0)) > 0.0:
		var crack_k: float = opts.get("crack")
		var hot: float = 0.0
		if opts.get("heat") != null:
			hot = opts.get("heat")
		var glow_ramp = opts.get("glowRamp")
		for path in opts.cracks:
			var m := maxi(1, int(floor(path.size() * crack_k)))
			for k in range(1, m):
				var p0: Array = path[k - 1]
				var p1: Array = path[k]
				var v0: bool = float(p0[1]) < 0.0
				var v1: bool = float(p1[1]) < 0.0
				var ax := x + lean * float(p0[0]) + float(p0[1]) * _spike_hw(p0[0], -1 if v0 else 1, w, sp)
				var ay := base - float(p0[0]) * h
				var bx := x + lean * float(p1[0]) + float(p1[1]) * _spike_hw(p1[0], -1 if v1 else 1, w, sp)
				var by := base - float(p1[0]) * h
				if float(p1[0]) > clip:
					break
				if not inside.call(floor(ax), floor(ay)) or not inside.call(floor(bx), floor(by)):
					continue
				if hot > 0.05 and glow_ramp != null:
					p.line(ax + 1, ay, bx + 1, by, S[0], a)
					p.line(ax, ay, bx, by, glow_ramp[4] if hot > 0.7 else (glow_ramp[3] if hot > 0.4 else (glow_ramp[2] if hot > 0.2 else glow_ramp[1])), a)
					if k % 2 == 0:
						p.glow(bx, by, 7, glow_ramp[2], 0.35 * hot)
				else:
					p.line(ax, ay, bx, by, S[0], a)
					p.dot(bx + 1, by - 1, S[6], a * 0.7)

static func spike_look(R) -> Dictionary:
	var notches := []
	var strata := []
	var n: int = R.int_r(3, 5)
	for i in n:
		notches.append({ u = R.range(0.1, 0.8), side = R.sign_r(), d = R.range(0.8, 1.8) })
	n = R.int_r(2, 4)
	for i in n:
		strata.append(R.range(0.12, 0.8))
	return { notches = notches, strata = strata, slope = R.range(-0.25, 0.25), seed = R.int_r(1, 9999) }

static func spike_crack(R, u0: float, v0: float, dir: int) -> Array:
	var pts := [[u0, v0]]
	var u := u0
	var v := v0
	for i in 9:
		u += R.range(0.03, 0.08)
		v += dir * R.range(0.05, 0.28) + R.range(-0.12, 0.12)
		if u > 0.95 or absf(v) > 1.0:
			break
		pts.append([u, v])
	return pts

static func floor_crack(R, side: int, len: float) -> Array:
	var pts := [[0, 0]]
	var x := 0.0
	while absf(x) < len:
		x += side * R.range(2, 5)
		pts.append([x, R.int_r(0, 2)])
	return pts

static func _leaf_side(i: int, j: int, ca: float, sa: float, len: float, w: float) -> int:
	var u := (i + 0.5) * ca + (j + 0.5) * sa + len / 2.0
	var v := -(i + 0.5) * sa + (j + 0.5) * ca
	if u < 0.0 or u > len:
		return 0
	var half := w * MATH.pow(MATH.sin((PI * u) / len), 0.75)
	if absf(v) > half:
		return 0
	return 1 if v < 0.0 else 2

static func draw_leaf(p, x: float, y: float, len: float, wid: float, ang: float, fl: float, pal: Array, alpha := 1.0) -> void:
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var pp := PackedInt32Array([int(pal[0]), int(pal[1]), int(pal[2]), int(pal[3])])
			nat.nature_draw_leaf(p.C, pp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, x, y, len, wid, ang, fl, alpha)
			return
	var ca := MATH.cos(ang)
	var sa := MATH.sin(ang)
	var sq := MATH.cos(fl)
	var w := maxf(0.55, absf(sq) * wid)
	var under := sq < 0.0
	var R := int(ceil(len / 2.0 + 2.0))
	var X := int(MATH.jround(x))
	var Y := int(MATH.jround(y))
	for j in range(-R, R + 1):
		for i in range(-R, R + 1):
			var s := _leaf_side(i, j, ca, sa, len, w)
			if s == 0:
				if _leaf_side(i - 1, j, ca, sa, len, w) != 0 or _leaf_side(i + 1, j, ca, sa, len, w) != 0 or _leaf_side(i, j - 1, ca, sa, len, w) != 0 or _leaf_side(i, j + 1, ca, sa, len, w) != 0:
					p.dot(X + i, Y + j, pal[0], alpha)
				continue
			var u := (i + 0.5) * ca + (j + 0.5) * sa + len / 2.0
			var v := -(i + 0.5) * sa + (j + 0.5) * ca
			var rib := absf(v) < 0.5 and u > len * 0.12 and u < len * 0.88 and w > 1.2
			p.dot(X + i, Y + j, pal[1] if rib else (pal[3] if (s == 1) != under else pal[2]), alpha)
	p.dot(X - ca * (len / 2.0 + 1.0), Y - sa * (len / 2.0 + 1.0), pal[1], alpha)

class Drops extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var list: Array = []
	var ground: Callable

	func _init(g = null) -> void:
		ground = g if g != null else func(_x: float) -> float: return 0.0

	func add(x: float, y: float, vx: float, vy: float, s := 1.0, delay := 0.0) -> void:
		list.append({ x = x, y = y, vx = vx, vy = vy, s = s, delay = delay })

	func update(dt: float, on_land = null) -> void:
		for i in range(list.size() - 1, -1, -1):
			var d: Dictionary = list[i]
			if d.delay > 0.0:
				d.delay -= dt
				continue
			var drag: float = 0.6 / d.s
			var py: float = d.y
			d.vy += SIM.GRAVITY * dt
			d.vx -= d.vx * drag * dt
			d.vy -= d.vy * drag * 0.5 * dt
			d.x += d.vx * dt
			d.y += d.vy * dt
			var g: float = ground.call(d.x)
			if d.vy > 0.0 and py <= g and d.y >= g:
				if on_land != null:
					on_land.call(d, g)
				list.remove_at(i)

	func draw(p, C: Array) -> void:
		var n := C.size()
		for d in list:
			if d.delay > 0.0:
				continue
			var sp := sqrt(d.vx * d.vx + d.vy * d.vy)
			if sp == 0.0:
				sp = 1.0
			var ux: float = d.vx / sp
			var uy: float = d.vy / sp
			var l := minf(5.0, 0.5 + sp * 0.012)
			p.line(d.x - ux * l, d.y - uy * l, d.x - ux, d.y - uy, C[n - 4])
			p.px(d.x, d.y, C[n - 1])
			if d.s > 1.0:
				p.px(d.x - ux, d.y - uy, C[n - 2])
				p.px(d.x + 1, d.y, C[n - 3])
			p.glow(d.x, d.y, 3 + d.s * 1.5, C[n - 2], 0.3)

static func gas_puff(p, x: float, y: float, r: float, a: float, belly, body, cap, hi = 0) -> void:
	if a < 0.02 or r < 0.6:
		return
	p.disc(x + r * 0.06, y + r * 0.28, r * 0.9, belly, a * 0.55)
	p.disc(x, y, r, body, a * 0.45)
	p.disc(x + r * 0.03, y - r * 0.02, r * 0.76, body, a * 0.5)
	p.disc(x - r * 0.2, y - r * 0.34, r * 0.52, cap, a * 0.45)
	if hi != 0:
		p.disc(x - r * 0.3, y - r * 0.55, r * 0.26, hi, a * 0.32)

static func bubble(p, x: float, y: float, r: float, c1, c2, fill, a := 1.0, dome := false) -> void:
	var R := int(ceil(r)) + 1
	var X := int(MATH.jround(x))
	var Y := int(MATH.jround(y))
	for j in range(-R, 1 if dome else R + 1):
		for i in range(-R, R + 1):
			var d := sqrt(float(i * i + j * j))
			if d > r + 0.45:
				continue
			if d > r - 0.6:
				p.dot(X + i, Y + j, c1 if i < 0 and j < -r * 0.2 else c2, a)
			else:
				p.blend(X + i, Y + j, fill, 0.3 * a)
	if r >= 1.5:
		p.dot(X - int(MATH.jround(r * 0.45)), Y - int(MATH.jround(r * 0.5)), COLOR.WHITE, a)

class Gas extends RefCounted:
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SELF = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var list: Array = []
	var n := 0

	func add(t: float, x: float, y: float, vx: float, vy: float, r0: float, r1: float, end: float, rise := 0.0) -> void:
		list.append({ x = x, y = y, vx = vx, vy = vy, r0 = r0, r1 = r1, t0 = t, end = end, rise = rise, seed = fmod(float(n) * 37.7, 100.0) })
		n += 1

	func prune(t: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			if t > float(list[i].end):
				list.remove_at(i)

	func at(q: Dictionary, t: float) -> Dictionary:
		var age := t - float(q.t0)
		var e := 1.0 - MATH.exp(-age * 2.2)
		var sw := minf(1.0, age)
		var x := float(q.x) + (float(q.vx) / 2.2) * e + MATH.sin(t * 1.7 + float(q.seed)) * 2.5 * sw
		var y := float(q.y) + (float(q.vy) / 2.2) * e - float(q.rise) * age + MATH.sin(t * 1.3 + float(q.seed) * 2.0) * 1.5 * sw
		var u := MATH.clamp(age / maxf(0.01, float(q.end) - float(q.t0)))
		var r := float(q.r0) + (float(q.r1) - float(q.r0)) * (1.0 - MATH.pow(1.0 - minf(1.0, age / 1.2), 3.0))
		return { x = x, y = y, r = r, a = MATH.clamp(age / 0.15) * (1.0 - MATH.clamp((u - 0.4) / 0.6)), u = u }

	func draw(p, t: float, belly, body, cap, hi = 0, k := 1.0, glow = 0) -> void:
		for q in list:
			var g: Dictionary = at(q, t)
			if g.a <= 0.02:
				continue
			SELF.gas_puff(p, g.x, g.y, g.r, g.a * k, belly, body, cap, hi if g.u < 0.5 else 0)
			if glow != 0 and g.r > 4:
				p.glow(g.x, g.y, g.r * 1.6, glow, 0.07 * g.a * k)
