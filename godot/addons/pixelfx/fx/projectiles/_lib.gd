extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")

static func beat(t: float, period: float, n: int, seed, life, fn: Callable) -> void:
	for i in n:
		var L: float = float(life.call(RNG.rng(seed, i, 911))) if life is Callable else float(life)
		var age: float = M.wrap(t - (i * period) / n + 1e-7, period)
		while age < L:
			fn.call(age, L, RNG.rng(seed, i), i)
			age += period

static func wake(x: float, y: float, vx: float, vy: float, age: float, V: float, k: float, g := 0.0) -> Array:
	var e := M.exp(-k * age)
	var f := (1.0 - e) / k
	var vt := g / k
	return [x + vx * f - V * age, y + vt * age + (vy - vt) * f, vx * e - V, vt + (vy - vt) * e]

static func puff(p, x: float, y: float, r: float, a: float, c, cap := 1.0, warm := 0.0, wc := 0, wa := 0.0) -> void:
	if a <= 0.01 or r < 0.5:
		return
	p.disc(x, y, r, c, a * 0.45)
	p.disc(x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62)
	if cap > 0.02:
		p.disc(x - r * 0.22, y - r * 0.3, r * 0.5, C.mix(c, C.WHITE, 0.14), a * 0.42 * cap)
	if warm > 0.02:
		p.disc(x + M.cos(wa) * r * 0.32, y + M.sin(wa) * r * 0.32, r * 0.55, wc, a * 0.7 * warm)

static func cloud(p, list: Array, R: Array, WR: Array, opts := {}) -> void:
	if list.is_empty():
		return
	var dens: float = opts.get("dens", 1.5)
	var maxa: float = opts.get("max", 0.86)
	var clip = opts.get("clip")
	var lit: float = opts.get("lit", 1.0)
	if clip == null and p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var cnt := list.size()
			var xs := PackedFloat64Array()
			var ys := PackedFloat64Array()
			var rs := PackedFloat64Array()
			var as_ := PackedFloat64Array()
			var bs := PackedFloat64Array()
			var ws := PackedFloat64Array()
			xs.resize(cnt)
			ys.resize(cnt)
			rs.resize(cnt)
			as_.resize(cnt)
			bs.resize(cnt)
			ws.resize(cnt)
			for qi in cnt:
				var q: Dictionary = list[qi]
				xs[qi] = float(q.x)
				ys[qi] = float(q.y)
				rs[qi] = float(q.r)
				as_[qi] = float(q.a)
				bs[qi] = float(q.b)
				ws[qi] = float(q.w)
			var nR := R.size()
			var rp := PackedInt32Array()
			var wrp := PackedInt32Array()
			rp.resize(nR)
			wrp.resize(nR)
			for ri in nR:
				rp[ri] = int(R[ri])
				wrp[ri] = int(WR[ri])
			nat.projectiles_cloud(p.C, xs, ys, rs, as_, bs, ws, cnt, rp, wrp, nR, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, dens, maxa, lit)
			return
	var X0 := INF
	var Y0 := INF
	var X1 := -INF
	var Y1 := -INF
	for q in list:
		X0 = minf(X0, floor(q.x - q.r))
		X1 = maxf(X1, ceil(q.x + q.r))
		Y0 = minf(Y0, floor(q.y - q.r))
		Y1 = maxf(Y1, ceil(q.y + q.r))
	var W := int(X1 - X0 + 3)
	var H := int(Y1 - Y0 + 3)
	var D := PackedFloat32Array()
	D.resize(W * H)
	var L := PackedFloat32Array()
	L.resize(W * H)
	var F := PackedFloat32Array()
	F.resize(W * H)
	X0 -= 1
	Y0 -= 1
	var ix0 := int(X0)
	var iy0 := int(Y0)
	for q in list:
		var r: float = q.r
		var r2 := r * r
		for y in range(int(floor(q.y - r)), int(ceil(q.y + r)) + 1):
			var dy: float = y + 0.5 - q.y
			for x in range(int(floor(q.x - r)), int(ceil(q.x + r)) + 1):
				var dx: float = x + 0.5 - q.x
				var d2 := (dx * dx + dy * dy) / r2
				if d2 >= 1.0:
					continue
				var k: float = sqrt(1.0 - d2) * q.a
				var i := (y - iy0) * W + (x - ix0)
				D[i] += k
				L[i] += k * q.b
				F[i] += k * q.w * (0.5 + 0.5 * M.clamp(0.5 + dx / r))
	var B := _blur(_blur(D, W, H, 1, 2), W, H, W, 2)
	var n := R.size()
	p.each(X0 + 1, Y0 + 1, X1 + 1, Y1 + 1, func(lx: float, ly: float, sx: int, sy: int) -> void:
		var cx := int(floor(lx)) - ix0
		var cy := int(floor(ly)) - iy0
		if cx < 1 or cy < 1 or cx >= W - 1 or cy >= H - 1:
			return
		var i := cy * W + cx
		var d := D[i]
		if d < 0.05 or (clip != null and not bool(clip.call(lx, ly))):
			return
		var a := minf(maxa, ceil((1.0 - M.exp(-d * dens)) * 6.0) / 6.0)
		if a < 0.15:
			return
		var gy := B[i + W] - B[i - W]
		var gx := B[i + 1] - B[i - 1]
		var up := M.clamp(0.5 + M.atan((gy * 0.9 + gx * 0.35) / (B[i] * 0.16 + 0.03)) * 0.42 * lit)
		var w := F[i] / d
		var j := int(M.clamp(M.jround((L[i] / d) * (0.3 + 0.7 * up) * (n - 1) + 0.25 + w * 1.5), 0.0, n - 1.0))
		var col: int = R[j] if w <= 0.03 else C.mix(R[j], WR[j], minf(0.9, ceil(w * 10.0) / 10.0))
		p.blend_px(sx, sy, col, a))

static func _blur(src: PackedFloat32Array, w: int, h: int, step: int, r: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(src.size())
	var n := w if step == 1 else h
	var lines := h if step == 1 else w
	var k := 1.0 / (2 * r + 1)
	for l in lines:
		var base := l * w if step == 1 else l
		var acc := 0.0
		for j in range(-r, r + 1):
			acc += src[base + j * step] if (j >= 0 and j < n) else 0.0
		for j in n:
			out[base + j * step] = acc * k
			var a := j - r
			var b := j + r + 1
			if a >= 0:
				acc -= src[base + a * step]
			if b < n:
				acc += src[base + b * step]
	return out

static func spark(p, x: float, y: float, vx: float, vy: float, k: float, S: Array, glow := 0.45, stretch := 0.022, maxlen := 9.0) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp == 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var ln := minf(maxlen, 1.0 + sp * stretch)
	var head: int = S[0] if k > 0.6 else (S[1] if k > 0.3 else S[2])
	p.line(x - ux * ln, y - uy * ln, x - ux * ln * 0.4, y - uy * ln * 0.4, head if k > 0.5 else S[3])
	p.line(x - ux * ln * 0.45, y - uy * ln * 0.45, x, y, head)
	p.glow(x, y, 3, head, glow * k)

static func flash_shape(r, f: int, opts := {}) -> Array:
	var k := 1.0 if f == 1 else 0.6
	var w := 1.0 if f == 1 else 0.72
	var S: float = opts.get("size", 1.0)
	var spike: Array = opts.get("spike", [12.0, 20.0])
	var diag: Array = opts.get("diag", [5.0, 10.0])
	var cross: Array = opts.get("cross", [3.0, 6.0])
	var back: Array = opts.get("back", [2.0, 4.5])
	var core: float = opts.get("core", 0.7)
	var L := [
		{ off = 0.5, a = r.range(-0.08, 0.08), len = r.range(5.5, 8.0) * S * k, wid = r.range(2.1, 2.6) * S * w, core = 0.5 * core },
		{ off = 2.0, a = r.range(-0.07, 0.07), len = r.range(spike[0], spike[1]) * S * k, wid = r.range(1.0, 1.3) * S * w, core = 0.35 * core },
	]
	for s in [-1, 1]:
		var a1: float = s * r.range(0.3, 0.8)
		var len1: float = r.range(diag[0], diag[1])
		var wid1: float = r.range(1.1, 1.5)
		if r.chance(0.85):
			L.append({ off = r.range(0.5, 2.0), a = a1, len = len1 * S * k, wid = wid1 * S * w, core = 0.25 * core })
		var a2: float = s * r.range(1.15, 1.7)
		var len2: float = r.range(cross[0], cross[1])
		var wid2: float = r.range(1.0, 1.3)
		if r.chance(0.6):
			L.append({ off = r.range(0.5, 2.0), a = a2, len = len2 * S * k, wid = wid2 * S * w, core = 0.25 * core })
		var a3: float = s * r.range(2.0, 2.7)
		var len3: float = r.range(back[0], back[1])
		if r.chance(0.7) and f == 1:
			L.append({ off = r.range(0.5, 2.0), a = a3, len = len3 * S * k, wid = 1.0 * S * w, core = 0.25 * core })
	return L

static func _profile(l: Dictionary, u: float) -> float:
	var k: float = u / float(l.len)
	return float(l.wid) * M.pow(maxf(0.0, 1.0 - k), 0.8) * minf(1.0, 0.45 + k * 3.0)

static func flash(p, x: float, y: float, a: float, L: Array, Cc: Array, seed) -> float:
	var ext := 2.0
	for l in L:
		ext = maxf(ext, float(l.off) + float(l.len) + 2.0)
	if not p._clipped and not L.is_empty():
		var nat = p._get_nat()
		if nat != null:
			var nl := L.size()
			var lp := PackedFloat64Array()
			lp.resize(nl * 5)
			for i in nl:
				var l: Dictionary = L[i]
				lp[i * 5 + 0] = float(l.off)
				lp[i * 5 + 1] = float(l.a)
				lp[i * 5 + 2] = float(l.len)
				lp[i * 5 + 3] = float(l.wid)
				lp[i * 5 + 4] = float(l.core)
			var cols := PackedInt32Array([int(Cc[0]), int(Cc[1]), int(Cc[2]), int(Cc[3])])
			var pi32 := PackedInt32Array([p.w, p.h, p.ox, p.oy, int(seed)])
			var pf64 := PackedFloat64Array([p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, x, y, a, ext])
			nat.projectiles_flash(p.C, lp, nl, cols, pi32, pf64)
			return ext
	var c := M.cos(a)
	var s := M.sin(a)
	p.shade(x - ext, y - ext, x + ext, y + ext, func(px: float, py: float, _o) -> Variant:
		var dx := px - x
		var dy := py - y
		var along := dx * c + dy * s
		var across := -dx * s + dy * c
		var m := -9.0
		var hot := false
		var warm := false
		for l in L:
			var ca: float = M.cos(l.a)
			var sa: float = M.sin(l.a)
			var lu: float = (along - float(l.off)) * ca + across * sa
			var lv: float = -(along - float(l.off)) * sa + across * ca
			if lu < -1.5 or lu > float(l.len) + 1.0:
				continue
			var rad: float = _profile(l, maxf(0.0, lu))
			var mm: float = rad - absf(lv)
			if mm > m:
				m = mm
			if lu < float(l.len) * float(l.core) and absf(lv) <= rad * 0.5:
				hot = true
			if mm > rad * 0.4:
				warm = true
		var dm := 1.6 - sqrt((along - 0.5) * (along - 0.5) + across * across)
		if dm > m:
			m = dm
		if dm > 0.6:
			hot = true
		m += (RNG.rand(int(floor(px)) * 73 + int(floor(py)) * 151, seed) - 0.5) * 0.5 * minf(1.0, ext / 14.0)
		if m < -0.85:
			return null
		return Cc[3] if m < 0.0 else (Cc[0] if hot else (Cc[1] if warm else Cc[2])))
	return ext

static func casing(x: float, y: float, vx: float, vy: float, va: float, age: float, g: float, floor_y: float, bounce := 0.42, a0 := 0.0) -> Dictionary:
	var t0 := 0.0
	var a := a0
	var hit := -1.0
	for _n in 6:
		var d := floor_y - y
		var T := (-vy + sqrt(maxf(0.0, vy * vy + 2.0 * g * d))) / g
		if age - t0 < T:
			var u := age - t0
			return { x = x + vx * u, y = y + vy * u + 0.5 * g * u * u, a = a + va * u, rest = false, hit = hit }
		x += vx * T
		a += va * T
		t0 += T
		hit = age - t0
		var vin := vy + g * T
		y = floor_y
		if vin * bounce < 45.0:
			var u2 := age - t0
			var k := 7.0
			var s := (1.0 - M.exp(-k * u2)) / k
			return { x = x + vx * 0.6 * s, y = floor_y, a = M.jround(a / PI) * PI, rest = true, hit = hit }
		vy = -vin * bounce
		vx *= 0.55
		va *= 0.6
	return { x = x, y = floor_y, a = M.jround(a / PI) * PI, rest = true, hit = hit }

static func draw_casing(p, k: Dictionary, B: Array, fade := 1.0) -> void:
	var ca := M.cos(k.a)
	var sa := M.sin(k.a)
	var x: float = k.x
	var y: float = k.y - 0.5
	p.dot(x - ca, y - sa, B[1], fade)
	p.dot(x, y, B[2], fade)
	p.dot(x + ca, y + sa, B[3], fade)
	if k.hit >= 0.0 and k.hit < 0.07:
		p.px(x + ca * 0.5, y - 1, C.WHITE)
		p.glow(x, y, 5, B[3], 0.55 * (1.0 - k.hit / 0.07))

static func turn_sprite(p, rows: Array, pal: Dictionary, x: float, y: float, ang: float, px: float, py: float, a := 1.0) -> void:
	var H := rows.size()
	var W: int = (rows[0] as String).length()
	var cs := M.cos(ang)
	var sn := M.sin(ang)
	var R := sqrt(maxf(px, W - px) * maxf(px, W - px) + maxf(py, H - py) * maxf(py, H - py)) + 1.0
	p.shade(x - R, y - R, x + R, y + R, func(lx: float, ly: float, out) -> void:
		var dx := lx - x
		var dy := ly - y
		var i := int(floor(dx * cs + dy * sn + px))
		var j := int(floor(-dx * sn + dy * cs + py))
		if i < 0 or j < 0 or i >= W or j >= H:
			return
		var ch: String = (rows[j] as String)[i]
		var c = pal.get(ch)
		if c == null or c == 0:
			return
		out.c = c
		out.a = a)

static func pixel_shape(x0: int, y0: int, w: int, h: int, build: Callable) -> Dictionary:
	var g := []
	for _j in h:
		var row := []
		row.resize(w)
		row.fill(".")
		g.append(row)
	var set := func(px: int, py: int, ch: String) -> void:
		var i := px - x0
		var j := py - y0
		if i >= 0 and j >= 0 and i < w and j < h:
			g[j][i] = ch
	build.call(set)
	var solid := func(i: int, j: int) -> bool:
		return i >= 0 and j >= 0 and i < w and j < h and g[j][i] != "." and g[j][i] != "o"
	for j in h:
		for i in w:
			if g[j][i] == "." and (solid.call(i - 1, j) or solid.call(i + 1, j) or solid.call(i, j - 1) or solid.call(i, j + 1)):
				g[j][i] = "o"
	var rows := []
	for row in g:
		rows.append("".join(row))
	return { rows = rows, x0 = x0, y0 = y0 }

class Smoke extends RefCounted:
	var R
	var list: Array = []
	var t := 0.0

	func _init(rng) -> void:
		R = rng

	func add(q: Dictionary) -> void:
		var m := { vx = 0.0, vy = 0.0, drag = 2.5, rise = 12.0, grow = 2.0, curl = 0.0, a = 0.6, b = 0.85, warm = 0.0, delay = 0.0, age = 0.0, seed = R.next() * 100.0 }
		for key in q:
			m[key] = q[key]
		list.append(m)

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		t += dt
		for i in range(list.size() - 1, -1, -1):
			var q: Dictionary = list[i]
			if q.delay > 0.0:
				q.delay -= dt
				continue
			q.age += dt
			if q.age >= q.life:
				list.remove_at(i)
				continue
			if q.curl != 0.0:
				var c := M.cos(q.curl * dt)
				var s := M.sin(q.curl * dt)
				var vx: float = q.vx
				q.vx = vx * c - q.vy * s
				q.vy = vx * s + q.vy * c
			q.vy -= q.rise * dt
			q.vx += M.sin(t * 1.3 + q.seed) * 8.0 * dt
			q.vx -= q.vx * q.drag * dt
			q.vy -= q.vy * q.drag * dt
			q.x += q.vx * dt
			q.y += q.vy * dt

	func puffs() -> Array:
		var out := []
		for q in list:
			if q.delay > 0.0:
				continue
			var k: float = q.age / q.life
			out.append({ x = q.x, y = q.y, r = q.r0 + (q.r1 - q.r0) * (1.0 - M.exp(-q.grow * q.age)), a = q.a * minf(1.0, q.age * 30.0) * M.pow(1.0 - k, 1.3), b = q.b * (1.0 - k * 0.5), w = q.warm * M.exp(-q.age * 5.0) })
		return out
