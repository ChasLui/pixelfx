extends RefCounted

const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")

const TAU := PI * 2.0
const WHITE := 0xFFFFFFFF
const GRAVITY := 950.0

static func in_poly(pts: Array, x: float, y: float) -> bool:
	var inside := false
	var n := pts.size()
	var j := n - 1
	for i in n:
		var xi: float = pts[i][0]
		var yi: float = pts[i][1]
		var xj: float = pts[j][0]
		var yj: float = pts[j][1]
		if (yi > y) != (yj > y) and x < ((xj - xi) * (y - yi)) / (yj - yi) + xi:
			inside = not inside
		j = i
	return inside

static func centroid(pts: Array) -> Dictionary:
	var a := 0.0
	var cx := 0.0
	var cy := 0.0
	var n := pts.size()
	var j := n - 1
	for i in n:
		var x0: float = pts[j][0]
		var y0: float = pts[j][1]
		var x1: float = pts[i][0]
		var y1: float = pts[i][1]
		var k: float = x0 * y1 - x1 * y0
		a += k
		cx += (x0 + x1) * k
		cy += (y0 + y1) * k
		j = i
	if absf(a) < 1e-6:
		var sx := 0.0
		var sy := 0.0
		for q in pts:
			sx += float(q[0])
			sy += float(q[1])
		return { x = sx / n, y = sy / n, area = 0.0 }
	return { x = cx / (3.0 * a), y = cy / (3.0 * a), area = absf(a) / 2.0 }

static func split_poly(pts: Array, x: float, y: float, a: float) -> Array:
	var nx := -MATH.sin(a)
	var ny := MATH.cos(a)
	var L := []
	var R := []
	var n := pts.size()
	for i in n:
		var p = pts[i]
		var q = pts[(i + 1) % n]
		var sp: float = (p[0] - x) * nx + (p[1] - y) * ny
		var sq: float = (q[0] - x) * nx + (q[1] - y) * ny
		if sp >= 0:
			L.append(p)
		else:
			R.append(p)
		if (sp >= 0) != (sq >= 0):
			var u: float = sp / (sp - sq)
			var m := [p[0] + (q[0] - p[0]) * u, p[1] + (q[1] - p[1]) * u]
			L.append(m)
			R.append(m)
	var out := []
	if L.size() >= 3:
		out.append(L)
	if R.size() >= 3:
		out.append(R)
	return out

static func ice_of(c: int, C: Array) -> int:
	var n := C.size()
	var l := COLOR.luma(c)
	var v: float = (2.0 if l < 0.12 else 2.0 + l * 5.2) * (n - 1)
	return C[int(MATH.clamp(MATH.jround(v / 7.0), 1, n - 1))]

static func glass_poly(p, pts: Array, c: int, a: float) -> void:
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null and pts.size() > 0:
			var np := pts.size()
			var pxs := PackedFloat64Array()
			var pys := PackedFloat64Array()
			pxs.resize(np)
			pys.resize(np)
			for i in np:
				pxs[i] = float(pts[i][0])
				pys[i] = float(pts[i][1])
			nat.poly_blend(p.C, pxs, pys, np, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, c, a * p.fade)
			return
	var x0 := INF
	var y0 := INF
	var x1 := -INF
	var y1 := -INF
	for pt in pts:
		x0 = minf(x0, pt[0])
		x1 = maxf(x1, pt[0])
		y0 = minf(y0, pt[1])
		y1 = maxf(y1, pt[1])
	for y in range(int(floor(y0)), int(ceil(y1)) + 1):
		for x in range(int(floor(x0)), int(ceil(x1)) + 1):
			if in_poly(pts, x + 0.5, y + 0.5):
				p.blend(x, y, c, a)

class Panes extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ice/_lib.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")

	var list: Array = []
	var ground: Callable
	var on_land
	var on_crumble
	var on_skid

	func _init(opts := {}) -> void:
		ground = opts.get("ground") if opts.get("ground") != null else func(_x: float) -> float: return INF
		on_land = opts.get("onLand")
		on_crumble = opts.get("onCrumble")
		on_skid = opts.get("onSkid")

	func add(q: Dictionary) -> void:
		var life = q.get("life") if q.has("life") and q.get("life") != null else 1.0
		var m := {
			vx = 0.0, vy = 0.0, a = 0.0, va = 0.0, f = 0.0, vf = 0.0, lit = 0.6,
			g = 1.0, drag = 0.3, bounce = 0.35, rest = false, brittle = false,
		}
		for key in q:
			m[key] = q[key]
		m.life = float(life)
		m.max = float(life)
		list.append(m)

	func count() -> int:
		return list.size()

	func corners(q: Dictionary) -> Array:
		var ca := MATH.cos(q.a)
		var sa := MATH.sin(q.a)
		var k := MATH.cos(q.f)
		var out := []
		for pt in q.pts:
			var yy: float = float(pt[1]) * k
			out.append([q.x + pt[0] * ca - yy * sa, q.y + pt[0] * sa + yy * ca])
		return out

	func seat(q: Dictionary) -> float:
		var low := -INF
		for c in corners(q):
			low = maxf(low, c[1])
		return low

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var q: Dictionary = list[i]
			q.life -= dt
			if q.life <= 0.0:
				list.remove_at(i)
				continue
			var floor_y: float = ground.call(q.x) - 0.5
			if q.rest and q.has("crumble"):
				q.restT = float(q.get("restT", 0.0)) + dt
				if q.restT > q.crumble:
					if on_crumble != null:
						on_crumble.call(q)
					list.remove_at(i)
					continue
			if q.rest:
				if absf(q.vx) > 8.0 and on_skid != null:
					on_skid.call(q, q.x, floor_y + 0.5)
				q.x += q.vx * dt
				q.vx -= q.vx * 7.0 * dt
				q.a += q.va * dt
				q.va -= q.va * 9.0 * dt
				q.vf -= q.vf * 9.0 * dt
				q.f += q.vf * dt
				q.y -= seat(q) - floor_y
				continue
			q.vy += SELF.GRAVITY * q.g * dt
			q.vx -= q.vx * q.drag * dt
			q.vy -= q.vy * q.drag * dt
			q.x += q.vx * dt
			q.y += q.vy * dt
			q.a += q.va * dt
			q.f += q.vf * dt
			var low := seat(q)
			if q.g <= 0.0 or low < floor_y or q.vy <= 0.0:
				continue
			q.y -= low - floor_y
			if q.vy > 70.0:
				q.hits = int(q.get("hits", 0)) + 1
				if on_land != null:
					on_land.call(q, q.x, floor_y + 0.5, q.vy)
			var brittle_n := 0
			if q.brittle is bool:
				brittle_n = 1 if q.brittle else 0
			else:
				brittle_n = int(q.brittle)
			if brittle_n > 0 and q.vy > 70.0 and int(q.get("hits", 0)) >= brittle_n:
				list.remove_at(i)
				continue
			if q.vy > 70.0 and q.bounce > 0.0:
				q.vy = -q.vy * q.bounce
				q.vx *= 0.75
				q.va *= 0.6
				q.vf *= 0.5
			else:
				q.rest = true
				q.vy = 0.0

	func draw(p, C: Array) -> void:
		var n := C.size()
		for q in list:
			var a := minf(1.0, q.life / 0.35)
			var pts := corners(q)
			var k := MATH.cos(q.f)
			var face := absf(k)
			var lv: float = q.lit * (0.35 + 0.65 * face)
			var flash: bool = face > 0.97 and not q.rest
			var solid := bool(q.get("solid", false))
			if face > 0.25:
				if solid and q.get("tone") != null:
					var tone: float = q.tone
					var ci: int = C[n - 1] if flash else C[int(MATH.clamp(MATH.jround(1.0 + tone * 5.0 * (0.6 + 0.4 * face)), 1, n - 2))]
					p.poly(pts, ci, a)
				elif solid:
					var rr: float = q.get("ridge") if q.get("ridge") != null else -PI / 2.0
					var cr := MATH.cos(rr)
					var sr := MATH.sin(rr)
					var ca := MATH.cos(q.a)
					var sa := MATH.sin(q.a)
					var rx := cr * ca - sr * k * sa
					var ry := cr * sa + sr * k * ca
					var nx := -ry
					var ny := rx
					if nx * -0.55 + ny * -0.84 < 0.0:
						nx = -nx
						ny = -ny
					var lit_c: int = C[n - 1] if flash else C[int(MATH.clamp(MATH.jround(3.0 + lv * 3.0), 3, n - 2))]
					var deep: int = C[int(MATH.clamp(MATH.jround(1.0 + lv * 2.0), 1, 3))]
					var mid: int = C[n - 2]
					var qx: float = q.x
					var qy: float = q.y
					if p.sn == 0.0 and p.cs == 1.0 and not p._clipped and p._get_nat() != null and pts.size() > 0:
						var np := pts.size()
						var pxs := PackedFloat64Array()
						var pys := PackedFloat64Array()
						pxs.resize(np)
						pys.resize(np)
						for pi in np:
							pxs[pi] = float(pts[pi][0])
							pys[pi] = float(pts[pi][1])
						p._get_nat().poly_ridge(p.C, pxs, pys, np, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, qx, qy, nx, ny, lit_c, mid, deep, a)
					else:
						p.poly(pts, func(x: float, y: float) -> int:
							var d: float = (x - qx) * nx + (y - qy) * ny
							return lit_c if d > 0.6 else (mid if d > -0.6 else deep), a)
				else:
					var ci: int = C[n - 1] if flash else C[int(MATH.clamp(MATH.jround(3.0 + lv * 3.0), 3, n - 2))]
					SELF.glass_poly(p, pts, ci, (0.3 + 0.35 * lv + (0.3 if flash else 0.0)) * a)
			var cx := 0.0
			var cy := 0.0
			var top := 0
			for pt in pts:
				cx += pt[0]
				cy += pt[1]
			cx /= pts.size()
			cy /= pts.size()
			for i in pts.size():
				var x0: float = pts[i][0]
				var y0: float = pts[i][1]
				var x1: float = pts[(i + 1) % pts.size()][0]
				var y1: float = pts[(i + 1) % pts.size()][1]
				var nx: float = y1 - y0
				var ny: float = x0 - x1
				if nx * ((x0 + x1) / 2.0 - cx) + ny * ((y0 + y1) / 2.0 - cy) < 0.0:
					nx = -nx
					ny = -ny
				var l := sqrt(nx * nx + ny * ny)
				if l == 0.0:
					l = 1.0
				var lit: float = (-nx * 0.55 - ny * 0.84) / l
				var c: int
				if face < 0.25 or lit > 0.35:
					c = C[n - 1]
				elif lit > -0.25:
					c = C[n - 2]
				elif solid:
					c = C[1]
				else:
					c = C[maxi(2, n - 4)]
				p.line(x0, y0, x1, y1, c, a)
				if pts[i][1] < pts[top][1]:
					top = i
			if face > 0.7:
				p.dot(pts[top][0], pts[top][1], SELF.WHITE, a)
			p.glow(cx, cy, 5.0, C[n - 3], (0.5 if flash else 0.14) * a)

static func blade(p, bx: float, by: float, tx: float, ty: float, w: float, C: Array, opts := {}) -> void:
	var dx := tx - bx
	var dy := ty - by
	var L := sqrt(dx * dx + dy * dy)
	if L < 1.5 or w < 0.5:
		return
	var ux := dx / L
	var uy := dy / L
	var nx := -uy
	var ny := ux
	var a: float = opts.get("a") if opts.get("a") != null else 1.0
	var dim: int = opts.get("dim") if opts.get("dim") != null else 0
	var jag: float = opts.get("jag") if opts.get("jag") != null else -1.0
	var glint: float = opts.get("glint") if opts.get("glint") != null else -1.0
	var white := bool(opts.get("white", false))
	var hw := w * 0.5
	var n := C.size()
	if not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var cp := PackedInt32Array()
			cp.resize(n)
			for ci in n:
				cp[ci] = int(C[ci])
			nat.ice_blade(p.C, cp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, bx, by, tx, ty, w, a, dim, jag, glint, white)
			return
	var K := func(i: int) -> int: return C[clampi(i - dim, 0, n - 1)]
	var left := func(u: float) -> float: return hw * (1.0 - u) + 0.35
	var right := func(u: float) -> float: return hw * (1.0 - u) * (0.55 if (jag >= 0.0 and u > jag) else 1.0) + 0.35
	var ridge := func(u: float) -> float: return -w * 0.12 * (1.0 - u)
	var pad := hw + 2.0
	p.shade(minf(bx, tx) - pad, minf(by, ty) - pad, maxf(bx, tx) + pad, maxf(by, ty), func(x: float, y: float, out) -> void:
		var rx: float = x - bx
		var ry: float = y - by
		var u: float = (rx * ux + ry * uy) / L
		var s: float = rx * nx + ry * ny
		if u < 0.0:
			return
		var l: float = left.call(minf(u, 1.0))
		var r: float = right.call(minf(u, 1.0))
		if u > 1.0 or s < -l or s > r:
			var over: float = (u - 1.0) * L if u > 1.0 else 0.0
			var outd: float = maxf(over, (-l - s) if s < -l else (s - r))
			if outd < 1.0 and u < 1.0 + 1.0 / L:
				out.c = K.call(0)
				out.a = a
			return
		out.a = a
		if white:
			out.c = WHITE
			return
		var rd: float = ridge.call(u)
		var c: int
		if u > 0.88:
			c = WHITE
		elif absf(s - rd) < 0.55:
			c = K.call(6)
		elif s < rd:
			c = K.call(6) if s + l < 1.0 else (K.call(5) if (s + l) / maxf(1.0, rd + l) > 0.55 else K.call(4))
		else:
			c = K.call(1) if r - s < 1.1 else (K.call(2) if (s - rd) / maxf(1.0, r - rd) > 0.5 else K.call(3))
		var hashv := BITS.xor32(BITS.imul(BITS.i32(floorf(x)), 73856093), BITS.imul(BITS.i32(floorf(y)), 19349663))
		if jag >= 0.0 and absf(u - jag) * L < 0.8 and s > rd:
			c = K.call(6)
		elif s < rd and c != K.call(6) and hashv % 997 < 30:
			c = K.call(7)
		if glint >= 0.0 and s <= rd + 0.6:
			var g: float = absf(u - glint) * L
			if g < 0.8:
				c = WHITE
			elif g < 1.8:
				c = K.call(6)
		out.c = c)

static func flake_design(R) -> Dictionary:
	var n: int = R.int_r(1, 3)
	var branches := []
	for i in n:
		branches.append([0.38 + (0.4 * (i + R.range(0.2, 0.8))) / n, R.range(0.24, 0.36) * (1.0 - i * 0.15)])
	return { branches = branches, plate = R.chance(0.45), fork = R.chance(0.45) }

static func snowflake(p, x: float, y: float, r: float, rot: float, d: Dictionary, C: Array, opts := {}) -> void:
	var n := C.size()
	var a: float = opts.get("a") if opts.get("a") != null else 1.0
	var hot: float = opts.get("hot") if opts.get("hot") != null else 0.0
	var rot2: float = MATH.jround(rot / (PI / 18.0)) * (PI / 18.0)
	if r < 1.2:
		p.dot(x, y, WHITE, a)
		return
	if r < 2.6:
		var pose := int(floor((fmod(rot2, PI / 3.0) + PI / 3.0) / (PI / 6.0))) % 2
		var pts := [[1, 0], [-1, 0], [0, 1], [0, -1]] if pose else [[1, 1], [-1, -1], [1, -1], [-1, 1]]
		for e in pts:
			p.dot(x + e[0], y + e[1], WHITE if hot > 0.5 else C[n - 3], a)
		p.dot(x, y, WHITE, a)
		p.glow(x, y, 4.0, C[n - 3], 0.2 * a)
		return
	var arm: int = WHITE if hot > 0.5 else C[n - 2]
	var br: int = C[n - 2] if hot > 0.5 else C[n - 3]
	var big := r >= 7.0
	var branches: Array = [] if r < 4.0 else (d.branches.slice(0, 2) if big else [[0.58, 0.36]])
	for k in 6:
		var g: float = rot2 + (k * TAU) / 6.0
		var ca := MATH.cos(g)
		var sa := MATH.sin(g)
		p.line(x, y, x + ca * r, y + sa * r, arm, a)
		for bl in branches:
			var bx: float = x + ca * r * bl[0]
			var by: float = y + sa * r * bl[0]
			var blen := maxf(1.0, r * bl[1])
			for s in [-1, 1]:
				p.line(bx, by, bx + MATH.cos(g + (s * PI) / 3.0) * blen, by + MATH.sin(g + (s * PI) / 3.0) * blen, br, a)
		if d.fork and big and not d.plate:
			for s in [-1, 1]:
				p.dot(x + ca * r + MATH.cos(g + s * 0.9) * 1.2, y + sa * r + MATH.sin(g + s * 0.9) * 1.2, br, a)
		p.dot(x + ca * r, y + sa * r, WHITE, a)
	if d.plate and big:
		var q := r * 0.34
		for k in 6:
			var g0: float = rot2 + PI / 6.0 + (k * TAU) / 6.0
			var g1: float = g0 + TAU / 6.0
			p.line(x + MATH.cos(g0) * q, y + MATH.sin(g0) * q, x + MATH.cos(g1) * q, y + MATH.sin(g1) * q, C[n - 3], a)
	p.px(x, y, WHITE)
	p.glow(x, y, 3.0 + r * 1.2, C[n - 4], (0.14 + 0.35 * hot) * a)
	if hot > 0.3:
		p.glow(x, y, 2.0 + r * 0.5, WHITE, 0.3 * hot * a)

static func end_by(t: float, D: float, systems: Array) -> void:
	var left := maxf(0.001, D - 0.05 - t)
	for sys in systems:
		for q in sys.list:
			if q.life > left:
				q.life = left

static func fractures(R, inside: Callable, x: float, y: float, n: int, opts := {}) -> Array:
	var out := []
	var step: Array = opts.get("step") if opts.get("step") != null else [1.6, 2.6]
	var length: float = opts.get("len") if opts.get("len") != null else 18.0
	var fork: float = opts.get("fork") if opts.get("fork") != null else 0.16
	var a0: float = opts.get("a0") if opts.get("a0") != null else R.range(0.0, TAU)
	var spread: float = opts.get("spread") if opts.get("spread") != null else TAU
	for i in n:
		_walk(R, inside, out, x, y, 0.0, a0 + (i / float(n)) * spread + R.range(-0.3, 0.3) * minf(1.0, spread / TAU), length, 0, step[0], step[1], fork)
	return out

static func _walk(R, inside: Callable, out: Array, x: float, y: float, d: float, a: float, length: float, depth: int, st0: float, st1: float, fork: float) -> void:
	var pts := [[x, y, d]]
	var s := 0.0
	while s < length:
		a += R.range(-0.55, 0.55)
		var st: float = R.range(st0, st1)
		var nx: float = x + MATH.cos(a) * st
		var ny: float = y + MATH.sin(a) * st
		if not bool(inside.call(nx, ny)):
			break
		x = nx
		y = ny
		d += st
		pts.append([x, y, d])
		if depth < 2 and pts.size() > 2 and R.chance(fork):
			_walk(R, inside, out, x, y, d, a + R.sign_r() * R.range(0.6, 1.2), ceilf(length * 0.5), depth + 1, st0, st1, fork)
		s += 1.0
	if pts.size() > 1:
		out.append(pts)

static func _seg(pts: Array, i: int, reach: float, ox: float, oy: float):
	var x0: float = pts[i - 1][0]
	var y0: float = pts[i - 1][1]
	var d0: float = pts[i - 1][2]
	var x1: float = pts[i][0]
	var y1: float = pts[i][1]
	var d1: float = pts[i][2]
	if d0 >= reach:
		return null
	var u := minf(1.0, (reach - d0) / maxf(0.01, d1 - d0))
	return [x0 + ox, y0 + oy, x0 + ox + (x1 - x0) * u, y0 + oy + (y1 - y0) * u, reach - d1 < 3.0]

static func draw_fractures(p, cracks: Array, reach: float, C: Array, opts := {}) -> void:
	var n := C.size()
	var ox: float = opts.get("ox") if opts.get("ox") != null else 0.0
	var oy: float = opts.get("oy") if opts.get("oy") != null else 0.0
	var hot := bool(opts.get("hot", true))
	var a: float = opts.get("a") if opts.get("a") != null else 1.0
	for pts in cracks:
		for i in range(1, pts.size()):
			var s = _seg(pts, i, reach, ox, oy)
			if s == null:
				break
			p.line(s[0], s[1] + 1.0, s[2], s[3] + 1.0, C[mini(2, n - 1)], a)
	for pts in cracks:
		for i in range(1, pts.size()):
			var s = _seg(pts, i, reach, ox, oy)
			if s == null:
				break
			var tip: bool = hot and s[4]
			p.line(s[0], s[1], s[2], s[3], WHITE if tip else C[n - 2], a)
			if tip:
				p.glow(s[2], s[3], 5.0, C[n - 3], 0.5 * a)
			elif i % 2:
				p.glow(s[2], s[3], 3.0, C[n - 3], 0.18 * a)
