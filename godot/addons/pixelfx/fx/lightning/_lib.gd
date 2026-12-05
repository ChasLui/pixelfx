extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

static var SOOT: int = C.hex("#110c16")
static var SOOT2: int = C.hex("#1c1522")

const N := 1024
const HALF := 512

static var GRID := PackedByteArray()
static var HIT: Array = []

static func _apply_light_span(p, span: int) -> void:
	if span < 0:
		return
	var ly0 := span & 65535
	var ly1 := span >> 16
	if ly0 < p.frame.light_y0:
		p.frame.light_y0 = ly0
	if ly1 > p.frame.light_y1:
		p.frame.light_y1 = ly1
	p.frame.has_light = true

static func _pack_bolt(b: Dictionary) -> Array:
	var cached = b.get("_nat_packed")
	if cached != null:
		return cached
	var paths: Array = b.paths
	var n_paths := paths.size()
	if n_paths == 0:
		return []
	var total := 0
	for q in paths:
		total += (q.pts as Array).size()
	if total == 0:
		return []
	var pts_xy := PackedFloat64Array()
	pts_xy.resize(total * 2)
	var path_off := PackedInt32Array()
	path_off.resize(n_paths * 2)
	var path_w := PackedFloat64Array()
	path_w.resize(n_paths)
	var cur := 0
	for qi in n_paths:
		var q: Dictionary = paths[qi]
		var pts: Array = q.pts
		var plen := pts.size()
		path_off[qi * 2] = cur
		path_off[qi * 2 + 1] = plen
		path_w[qi] = float(q.w)
		for pi in plen:
			var pt: Array = pts[pi]
			var idx := (cur + pi) * 2
			pts_xy[idx] = float(pt[0])
			pts_xy[idx + 1] = float(pt[1])
		cur += plen
	var packed := [pts_xy, path_off, path_w, n_paths]
	b["_nat_packed"] = packed
	return packed

static func _pack_cols(cols: Array) -> PackedInt32Array:
	var n := cols.size()
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:
		out[i] = int(cols[i])
	return out

static func zigzag(R, x0: float, y0: float, x1: float, y1: float, jag := 0.32, forks := 0.35, w := 1.0, depth := 0) -> Dictionary:
	var out := { paths = [] }
	var L := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
	var pts := [[x0, y0], [x1, y1]]
	var off := L * jag
	while pts.size() < 2 + L / 3.0:
		var nxt := [pts[0]]
		for i in range(pts.size() - 1):
			var ax: float = pts[i][0]
			var ay: float = pts[i][1]
			var bx: float = pts[i + 1][0]
			var by: float = pts[i + 1][1]
			var l := sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))
			if l == 0.0:
				l = 1.0
			var o: float = R.range(-off, off)
			nxt.append([(ax + bx) / 2.0 + (-(by - ay) / l) * o, (ay + by) / 2.0 + ((bx - ax) / l) * o])
			nxt.append([bx, by])
		pts = nxt
		off *= 0.52
	out.paths.append({ pts = pts, w = w })
	if depth < 2:
		var i := 2
		while i < pts.size() - 3:
			if R.chance(forks / (1.0 + depth) / maxf(4.0, pts.size() / 6.0)):
				var ax: float = pts[i][0]
				var ay: float = pts[i][1]
				var tip: Array = pts[mini(pts.size() - 1, i + 3)]
				var a: float = M.atan2(tip[1] - ay, tip[0] - ax) + R.sign_r() * R.range(0.35, 0.9)
				var l: float = (L - (i / float(pts.size())) * L) * R.range(0.25, 0.55)
				var sub := zigzag(R, ax, ay, ax + M.cos(a) * l, ay + M.sin(a) * l, jag * 1.1, forks, w * 0.55, depth + 1)
				out.paths.append_array(sub.paths)
			i += 1
	return out

static func bowed(R, x0: float, y0: float, x1: float, y1: float, bow: float, jag := 0.22, forks := 0.4) -> Dictionary:
	var L := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
	if L == 0.0:
		L = 1.0
	var nx := -(y1 - y0) / L
	var ny := (x1 - x0) / L
	var mx: float = (x0 + x1) / 2.0 + nx * bow + R.range(-2.0, 2.0)
	var my := (y0 + y1) / 2.0 + ny * bow
	var a := zigzag(R, x0, y0, mx, my, jag, forks)
	var b := zigzag(R, mx, my, x1, y1, jag, forks)
	var paths := [{ pts = (a.paths[0].pts as Array) + (b.paths[0].pts as Array).slice(1), w = 1.0 }]
	for i in range(1, a.paths.size()):
		paths.append(a.paths[i])
	for i in range(1, b.paths.size()):
		paths.append(b.paths[i])
	return { paths = paths }

static func bend(b: Dictionary, fn: Callable) -> Dictionary:
	var paths := []
	for q in b.paths:
		var pts := []
		for pt in q.pts:
			pts.append(fn.call(pt[0], pt[1]))
		paths.append({ w = q.w, pts = pts })
	return { paths = paths }

static func mark(x: float, y: float, lvl: int) -> void:
	if GRID.is_empty():
		GRID.resize(N * N)
	var X := int(floor(x)) + HALF
	var Y := int(floor(y)) + HALF
	if X < 0 or Y < 0 or X >= N or Y >= N:
		return
	var i := Y * N + X
	var v: int = GRID[i]
	if v == 0:
		HIT.append(i)
	if lvl > v:
		GRID[i] = lvl

static func stamp(x: float, y: float, r: float, lvl: int) -> void:
	if GRID.is_empty():
		GRID.resize(N * N)
	var grid := GRID
	var hit := HIT
	if r <= 0.5:
		var X := int(floor(floor(x + 0.5))) + HALF
		var Y := int(floor(floor(y + 0.5))) + HALF
		if X >= 0 and Y >= 0 and X < N and Y < N:
			var idx := Y * N + X
			var v: int = grid[idx]
			if v == 0:
				hit.append(idx)
			if lvl > v:
				grid[idx] = lvl
		return
	var r2 := r * r
	var py_start := maxi(-HALF, int(floor(y - r)))
	var py_end := mini(HALF - 1, int(ceil(y + r)))
	var px_min := maxi(-HALF, int(floor(x - r)))
	var px_max := mini(HALF - 1, int(ceil(x + r)))
	for py in range(py_start, py_end + 1):
		var dy := py + 0.5 - y
		var dy2 := dy * dy
		if dy2 > r2:
			continue
		var hw := sqrt(r2 - dy2)
		var ex0 := maxi(px_min, int(floor(x - hw - 1.0)))
		var ex1 := mini(px_max, int(ceil(x + hw + 1.0)))
		var row := (py + HALF) * N + HALF
		for px in range(ex0, ex1 + 1):
			var dx := px + 0.5 - x
			if dx * dx + dy2 <= r2:
				var idx := row + px
				var v: int = grid[idx]
				if v == 0:
					hit.append(idx)
				if lvl > v:
					grid[idx] = lvl

static func flush(p, cols: Array, alphas = null) -> void:
	var grid := GRID
	var hit := HIT
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var cbuf: PackedInt32Array = p.C
		var pw: int = p.w
		var ph: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var fd: float = p.fade
		var bayer: PackedFloat64Array = p.BAYER
		var has_a: bool = alphas != null
		for i in hit:
			var v: int = grid[i]
			grid[i] = 0
			var c: int = cols[v - 1]
			if c == 0:
				continue
			var a: float = (float(alphas[v - 1]) if has_a else 1.0) * fd
			if a <= 0.0:
				continue
			var x: int = (i & 1023) - HALF
			var y: int = (i >> 10) - HALF
			var sx := int(floor(ptx + (float(x) + 0.5) * pfx))
			var sy := int(floor(pty + float(y) + 0.5))
			if a < 1.0 and a <= bayer[((sy & 3) << 2) | (sx & 3)]:
				continue
			var rx := sx - pox
			var ry := sy - poy
			if rx >= 0 and ry >= 0 and rx < pw and ry < ph:
				cbuf[ry * pw + rx] = c
		hit.clear()
		return
	for i in hit:
		var v: int = grid[i]
		grid[i] = 0
		var x: int = (i % N) - HALF
		var y := int(i / N) - HALF
		var a: float = alphas[v - 1] if alphas != null else 1.0
		if a >= 1.0:
			p.px(x, y, cols[v - 1])
		elif a > 0.0:
			p.dot(x, y, cols[v - 1], a)
	hit.clear()

static func stroke(p, b: Dictionary, k: float, cols: Array, s := 1.0, o := {}) -> void:
	if k <= 0.02:
		return
	var lk: float = o.get("light", 0.5)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and cols.size() >= 8:
		var nat = p._get_nat()
		if nat != null:
			var packed := _pack_bolt(b)
			if not packed.is_empty():
				var cols_i := _pack_cols(cols)
				var has_upto := 1 if o.has("upTo") else 0
				var has_miny := 1 if o.has("minY") else 0
				var hero_f := 1 if o.get("hero", false) else 0
				var core_r: float = float(o.get("core", 0.0)) if o.get("core", 0) else 0.0
				var a_val: float = float(o.get("a", 1.0))
				var upto_v: float = float(o.upTo) if has_upto != 0 else 1.0
				var miny_v: float = float(o.minY) if has_miny != 0 else 0.0
				var pi32 := PackedInt32Array([p.w, p.h, p.ox, p.oy, packed[3], hero_f, has_upto, has_miny])
				var pf64 := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, k, s, lk, core_r, a_val, upto_v, miny_v])
				var span: int = nat.lightning_stroke(p.C, p.L, p.frame.light_x0, p.frame.light_x1, packed[0], packed[1], packed[2], cols_i, pi32, pf64)
				_apply_light_span(p, span)
			return
	for q in b.paths:
		var trunk: bool = q.w >= 1
		if not trunk and k < 0.5:
			continue
		var rh: float = ((2.1 if k > 0.6 else 1.6) if trunk else 1.1) * s
		var rb: float = ((1.3 if k > 0.6 else 0.8) if trunk else 0.5) * s
		var pts: Array = q.pts
		if o.has("upTo") and trunk:
			pts = pts.slice(0, maxi(2, int(ceil(pts.size() * float(o.upTo)))))
		for pi in range(pts.size() - 1):
			var ax: float = pts[pi][0]
			var ay: float = pts[pi][1]
			var bx: float = pts[pi + 1][0]
			var by: float = pts[pi + 1][1]
			var l := maxf(1.0, sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)))
			var d := 0.0
			while d <= l:
				var x := ax + ((bx - ax) * d) / l
				var y := ay + ((by - ay) * d) / l
				stamp(x, y, rh, 1)
				stamp(x, y, rb, 3 if trunk else 2)
				if trunk and k > 0.3:
					if o.get("core", 0):
						stamp(x, y, float(o.core), 4)
					else:
						mark(x, y, 4)
				d += 0.5
		var i := 0
		while i < pts.size() - 1:
			if not o.has("minY") or pts[i][1] > o.minY:
				p.glow(pts[i][0], pts[i][1], (14.0 if trunk else 7.0) * s, cols[4], lk * k * q.w)
			i += 3
	var a: float = o.get("a", 1.0)
	flush(p, [cols[3], cols[6], cols[7], cols[7]] if o.get("hero", false) else [cols[2], cols[4], cols[5], cols[7]], [a, a, a, a])

static func crackle(p, b: Dictionary, k: float, cols: Array, glow_k := 0.5, a := 1.0) -> void:
	if k <= 0.02:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and cols.size() >= 8:
		var nat = p._get_nat()
		if nat != null:
			var packed := _pack_bolt(b)
			if not packed.is_empty():
				var cols_i := _pack_cols(cols)
				var pi32 := PackedInt32Array([p.w, p.h, p.ox, p.oy, packed[3]])
				var pf64 := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, k, glow_k, a])
				var span: int = nat.lightning_crackle(p.C, p.L, p.frame.light_x0, p.frame.light_x1, packed[0], packed[1], packed[2], cols_i, pi32, pf64)
				_apply_light_span(p, span)
			return
	for q in b.paths:
		var thick: bool = q.w >= 1
		var pts: Array = q.pts
		for pi in range(pts.size() - 1):
			var ax: float = pts[pi][0]
			var ay: float = pts[pi][1]
			var bx: float = pts[pi + 1][0]
			var by: float = pts[pi + 1][1]
			var l := maxf(1.0, sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)))
			var d := 0.0
			while d <= l:
				var x := ax + ((bx - ax) * d) / l
				var y := ay + ((by - ay) * d) / l
				if k > 0.45 and thick:
					for e in SIM.CROSS:
						mark(x + e[0] * 1.5, y + e[1] * 1.5, 1)
				if k > 0.25 and (thick or q.w > 0.4):
					mark(x + 1.0, y, 2)
					mark(x, y + 1.0, 2)
				mark(x, y, 4 if (thick and k > 0.3) else 3)
				d += 0.5
		var i := 0
		while i < pts.size() - 1:
			p.glow(pts[i][0], pts[i][1], (9.0 if thick else 5.0) * (0.5 + k * 0.5), cols[4], glow_k * k * q.w)
			i += 3
	flush(p, [cols[3], cols[5], cols[5], cols[7]], [minf(1.0, (k - 0.45) * 1.6) * a, a, a, a])

static func trace(p, pts: Array, c, a := 1.0, from_i := 0, to_i := 1073741824) -> void:
	var start := maxi(0, from_i)
	var end := mini(to_i, pts.size() - 1)
	var i := start
	while i < end:
		p.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], c, a)
		i += 1

static func scorch(p, cx: float, cy: float, rx: float, T0: float, fade := 1.0, ry := -1.0) -> void:
	if fade <= 0.0:
		return
	var ryv: float = ry if ry >= 0.0 else maxf(2.5, rx * 0.12)
	var F := SIM.FIRE_RAMP
	var n := F.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and n > 0:
		var nat = p._get_nat()
		if nat != null:
			var pi32 := PackedInt32Array([p.w, p.h, p.ox, p.oy, n, int(SOOT), int(SOOT2)])
			var pf64 := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, cx, cy, rx, ryv, T0, fade])
			var span: int = nat.lightning_scorch(p.C, p.L, p.frame.light_x0, p.frame.light_x1, SIM.FIRE_I32, pi32, pf64)
			_apply_light_span(p, span)
			return
	for y in range(int(floor(cy)), int(floor(cy + ryv)) + 1):
		for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ryv
			var d := sqrt(dx * dx + dy * dy)
			if d > 1.0:
				continue
			var nn := RNG.rand(x, y, 41)
			var T := T0 * (1.25 - d) - nn * 0.35
			if T > 0.06:
				var c: int = F[mini(n - 1, int(floor((1.0 - minf(1.0, T)) * (n - 1))))]
				p.dot(x, y, c, fade)
				if (x & 3) == 0:
					p.glow(x + 0.5, y, 6.0, c, 0.18 * T * fade)
			else:
				p.dot(x, y, SOOT if d < 0.5 else SOOT2, (1.0 if d < 0.95 - nn * 0.3 else 1.0 - d) * fade)

static func heat(T: float) -> int:
	if T > 0.06:
		var F := SIM.FIRE_RAMP
		return F[mini(F.size() - 1, int(floor((1.0 - minf(1.0, T)) * (F.size() - 1))))]
	return 0

static func flight(x: float, y: float, vx: float, vy: float, age: float, opts := {}) -> Array:
	var g: float = opts.get("g", 0.45)
	var drag: float = opts.get("drag", 2.2)
	var floor_y: float = opts.get("floor", INF)
	var bounce: float = opts.get("bounce", 0.45)
	var dt := 1.0 / 120.0
	var s := 0.0
	while s < age:
		var h := minf(dt, age - s)
		vy += SIM.GRAVITY * g * h
		vx -= vx * drag * h
		vy -= vy * drag * h
		var ny := y + vy * h
		x += vx * h
		if vy > 0.0 and y <= floor_y and ny >= floor_y:
			vy = -vy * bounce
			vx *= 0.7
			y = floor_y - 0.25
		else:
			y = ny
		s += dt
	return [x, y, vx, vy]

static func spark(p, x: float, y: float, vx: float, vy: float, k: float, S: Array) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp == 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var head: int = S[0] if k > 0.6 else (S[1] if k > 0.3 else S[2])
	var length := minf(9.0, 1.0 + sp * 0.022)
	p.line(x - ux * length, y - uy * length, x - ux * length * 0.4, y - uy * length * 0.4, head if k > 0.5 else S[S.size() - 1])
	p.line(x - ux * length * 0.45, y - uy * length * 0.45, x, y, head)
	p.glow(x, y, 3.0, head, 0.45 * k)

static func puff(p, x: float, y: float, size: float, u: float, c) -> void:
	var k := 1.0 - u
	var r := size * (0.65 + minf(1.0, u * 2.5) * 0.45 + u * 0.4)
	var a := minf(1.0, u * 12.0) * minf(1.0, k * 2.4) * 0.58
	if a <= 0.01:
		return
	var ramp := SIM.SMOKE_RAMP
	var col := C.mix(c, ramp[mini(ramp.size() - 1, int(floor(u * ramp.size())))], u)
	p.disc(x, y, r, col, a * 0.45)
	p.disc(x + r * 0.05, y + r * 0.06, r * 0.74, col, a * 0.62)
	if u < 0.5:
		p.disc(x - r * 0.22, y - r * 0.3, r * 0.5, C.mix(col, C.WHITE, 0.12), a * 0.4 * (1.0 - u * 2.0))

static func frame_rng(seed, f, salt := 0):
	return RNG.rng(seed, salt, f)
