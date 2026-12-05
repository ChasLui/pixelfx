extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")

static var SOOT: int = C.hex("#0d0a12")
static var OUTLINE: int = C.hex("#1a1422")
static var LIGHT: float = M.atan2(-1.0, -1.0)
static var _sp_buf := PackedFloat64Array()
static var _rk_pts := PackedFloat64Array()
static var _ck_seg := PackedFloat64Array()
static var _ck_g := PackedFloat64Array()
static var _ck_hot := PackedInt32Array([0, 0, 0, 0])

static func stone(c) -> Dictionary:
	var col: int = C.hex(c)
	return {
		light = C.mix(C.scale(col, 1.35), C.WHITE, 0.08),
		body = col,
		shade = C.scale(col, 0.64),
		dust = C.mix(C.scale(col, 1.2), C.rgb(150, 140, 150), 0.3),
		lip = C.mix(C.scale(col, 1.55), C.WHITE, 0.12),
	}

static func spikes(R, n: int, aim: float, opts := {}) -> Array:
	var ln: Array = opts.get("len") if opts.get("len") != null else [7.0, 10.0]
	var wd: Array = opts.get("w") if opts.get("w") != null else [1.5, 2.1]
	var fwd: float = opts.get("fwd") if opts.get("fwd") != null else 1.8
	var back: float = opts.get("back") if opts.get("back") != null else 0.6
	var jag: float = opts.get("jag") if opts.get("jag") != null else 1.0
	var jit: float = opts.get("jit") if opts.get("jit") != null else 0.18
	var out := []
	for i in n:
		var a: float = aim + (float(i) / n) * M.TAU + R.range(-jit, jit)
		var cb: float = M.cos(a - aim)
		var L: float = R.range(ln[0], ln[1]) * (1.0 + fwd * M.pow(maxf(0.0, cb), 3.0) + back * M.pow(maxf(0.0, -cb), 3.0)) * (jag if i % 2 else 1.0)
		out.append({ a = a, len = L, w = R.range(wd[0], wd[1]) * (sqrt(jag) if i % 2 else 1.0) })
	return out

static func star(p, x: float, y: float, list: Array, sc: float, th: float, cols: Array, a := 1.0, heart := 2.4) -> void:
	var rim: int = cols[0]
	var body: int = cols[1]
	var inner: int = cols[2]
	var core: int = cols[3]
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_st = p._get_nat()
		if nat_st != null:
			var n := list.size()
			if _sp_buf.size() < maxi(1, n * 3):
				_sp_buf.resize(maxi(1, n * 3))
			for i in n:
				var s: Dictionary = list[i]
				_sp_buf[i * 3 + 0] = float(s.a)
				_sp_buf[i * 3 + 1] = float(s.len)
				_sp_buf[i * 3 + 2] = float(s.w)
			nat_st.impacts_star(p.C, _sp_buf, PackedInt32Array([n, p.w, p.h, p.ox, p.oy, rim, body, inner, core]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, sc, th, a, heart]))
			return
	for pa in 3:
		for s in list:
			var ca: float = M.cos(s.a)
			var sa: float = M.sin(s.a)
			var L: float = s.len * sc
			var d := 0.0
			while d <= L:
				if pa == 2 and d > L * 0.55:
					break
				var hw0: float = s.w * th * (1.0 - d / L) * minf(1.0, 0.5 + d / 3.0)
				var hw: float = hw0 + 0.8 if pa == 0 else (hw0 if pa == 1 else hw0 * 0.45)
				var col: int = rim if pa == 0 else ((inner if d < L * 0.35 else body) if pa == 1 else core)
				var o := -hw
				while o <= hw:
					p.dot(x + ca * d - sa * o, y + sa * d + ca * o, col, a)
					o += 0.5
				d += 0.5
	var r: float = heart * sc * sqrt(th)
	p.circle(x, y, r + 0.8, inner, a)
	p.circle(x, y, r, core, a)

static func brokenRing(p, x: float, y: float, r: float, th: float, segs: Array, brk: float, c, c2 = null, k := 1.0, sy := 1.0, maxY := INF) -> void:
	if r <= 0 or k <= 0:
		return
	var c2v = c if c2 == null else c2
	var full: float = M.TAU / segs.size()
	for s in segs:
		var span: float = full * (1.0 - s.gap * brk) + 0.02
		var rr: float = r * (1.0 + s.dr * brk)
		var m: int = maxi(4, int(ceil(rr * span * 1.8)))
		for j in m + 1:
			var u: float = float(j) / m
			var ang: float = s.a + (u - 0.5) * span
			var sw = s.get("w") if s.get("w") != null else 1.0
			var w: float = maxf(0.5, th * sw * (1.0 - brk * M.pow(absf(2.0 * u - 1.0), 1.6)))
			var ca: float = M.cos(ang)
			var sa: float = M.sin(ang)
			var o := -w / 2.0
			while o <= w / 2.0 + 0.01:
				if y + sa * (rr + o) * sy < maxY:
					p.dot(x + ca * (rr + o), y + sa * (rr + o) * sy, c if o > -0.26 else c2v, k)
				o += 0.5

static func walk(R, x0: float, y0: float, a: float, L: float, opts := {}) -> Array:
	var jit: float = opts.get("jit") if opts.get("jit") != null else 0.55
	var steer: float = opts.get("steer") if opts.get("steer") != null else 0.45
	var step: Array = opts.get("step") if opts.get("step") != null else [2.0, 4.0]
	var maxY: float = opts.get("maxY") if opts.get("maxY") != null else INF
	var d0: float = opts.get("d0") if opts.get("d0") != null else 0.0
	var pts: Array = [[x0, y0, d0]]
	var x := x0
	var y := y0
	var d := 0.0
	var cur := a
	while d < L - 0.01:
		var s: float = minf(L - d, R.range(step[0], step[1]))
		cur += R.range(-jit, jit) + (a - cur) * steer
		x += M.cos(cur) * s
		y = M.clamp(y + M.sin(cur) * s, 0.5, maxY)
		d += s
		pts.append([x, y, d0 + d])
	return pts

static func makeCracks(R, n: int, opts := {}) -> Array:
	var ln: Array = opts.get("len") if opts.get("len") != null else [14.0, 40.0]
	var dive: float = opts.get("dive") if opts.get("dive") != null else 0.85
	var maxY: float = opts.get("maxY") if opts.get("maxY") != null else 22.0
	var forks: float = opts.get("forks") if opts.get("forks") != null else 0.5
	var x0: Array = opts.get("x0") if opts.get("x0") != null else [1.0, 5.0]
	var out := []
	for i in n:
		var side: int = 1 if i % 2 else -1
		var dip: float = 0.06 + M.pow(R.next(), 1.7) * dive
		var L: float = R.range(ln[0], ln[1]) * (1.0 - (0.5 * dip) / (dive + 0.06))
		var a: float = dip if side > 0 else PI - dip
		var pts: Array = walk(R, side * R.range(x0[0], x0[1]), R.range(0.5, 1.5), a, L, { maxY = maxY })
		var c := { pts = pts, len = L, t0 = R.range(0.0, 0.035), kids = [] }
		for j in range(2, pts.size() - 1):
			if R.chance(forks * 0.4):
				var fx: float = pts[j][0]
				var fy: float = pts[j][1]
				var fd: float = pts[j][2]
				c.kids.append(walk(R, fx, fy, a + R.sign_r() * R.range(0.45, 1.0), R.range(3.0, 9.0) * (1.0 - (0.5 * j) / pts.size()), { maxY = maxY, d0 = fd, jit = 0.7, step = [1.5, 3.0] }))
		out.append(c)
	return out

static func drawCracks(p, cracks: Array, g: Callable, heat: Callable, hot: Array, dark: int, lip: int, k := 1.0) -> void:
	if k <= 0:
		return
	var col := func(d: float) -> int:
		var hh: float = heat.call(d)
		return hot[0] if hh > 0.75 else (hot[1] if hh > 0.5 else (hot[2] if hh > 0.3 else (hot[3] if hh > 0.12 else dark)))
	for c in cracks:
		var G: float = g.call(c)
		if G <= 0:
			continue
		var paths: Array = [c.pts]
		for kid in c.kids:
			paths.append(kid)
		for path in paths:
			for i in range(1, path.size()):
				var x0: float = path[i - 1][0]
				var y0: float = path[i - 1][1]
				var d0: float = path[i - 1][2]
				var x1: float = path[i][0]
				var y1: float = path[i][1]
				var d1: float = path[i][2]
				if d0 >= G:
					break
				var f: float = (G - d0) / (d1 - d0) if d1 > G else 1.0
				var ex: float = x0 + (x1 - x0) * f
				var ey: float = y0 + (y1 - y0) * f
				var alip := func(u: float, _v: float) -> float:
					return k * 0.8 if RNG.rand(M.jround(x0 + (ex - x0) * u), M.jround(y0 + (ey - y0) * u), 5) < 0.3 else 0.0
				var acol := func(u: float, _v: float) -> int:
					return col.call(d0 + (d1 - d0) * f * u)
				p.line(x0, y0 + 1.0, ex, ey + 1.0, lip, alip)
				p.line(x0, y0, ex, ey, acol, k)
				var hh: float = heat.call(d0)
				if hh > 0.12:
					p.glow((x0 + ex) / 2.0, (y0 + ey) / 2.0, 4.0 + hh * 4.0, hot[2], 0.22 * hh * k)

static func drawCracks_lin(p, cracks: Array, t: float, grow_dur: float, H: float, hot: Array, dark: int, lip: int, k := 1.0) -> void:
	if k <= 0.0:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_ck = p._get_nat()
		if nat_ck != null:
			var n_segs := 0
			for c in cracks:
				var G: float = c.len * M.ease("outCubic", M.clamp((t - c.t0) / grow_dur))
				if G <= 0.0:
					continue
				n_segs += maxi(0, c.pts.size() - 1)
				for kid in c.kids:
					n_segs += maxi(0, kid.size() - 1)
			if n_segs == 0:
				return
			if _ck_seg.size() < n_segs * 6:
				_ck_seg.resize(n_segs * 6)
			if _ck_g.size() < n_segs:
				_ck_g.resize(n_segs)
			var si := 0
			for c in cracks:
				var G: float = c.len * M.ease("outCubic", M.clamp((t - c.t0) / grow_dur))
				if G <= 0.0:
					continue
				var paths: Array = [c.pts]
				for kid in c.kids:
					paths.append(kid)
				for path in paths:
					for i in range(1, path.size()):
						var sb := si * 6
						_ck_seg[sb + 0] = float(path[i - 1][0])
						_ck_seg[sb + 1] = float(path[i - 1][1])
						_ck_seg[sb + 2] = float(path[i - 1][2])
						_ck_seg[sb + 3] = float(path[i][0])
						_ck_seg[sb + 4] = float(path[i][1])
						_ck_seg[sb + 5] = float(path[i][2])
						_ck_g[si] = G
						si += 1
			for hi in 4:
				_ck_hot[hi] = int(hot[hi])
			var span: int = nat_ck.impacts_cracks(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _ck_seg, _ck_g, _ck_hot, PackedInt32Array([si, p.w, p.h, p.ox, p.oy, dark, lip]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, H, k]))
			if span >= 0:
				var ly0 := span & 65535
				var ly1 := span >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var grow := func(c) -> float: return c.len * M.ease("outCubic", M.clamp((t - c.t0) / grow_dur))
	var hm := func(d: float) -> float: return H * M.clamp(1.2 - d / 40.0)
	drawCracks(p, cracks, grow, hm, hot, dark, lip, k)

static func frontCrescent(p, x: float, dir: float, h: float, w: float, cols: Array, k := 1.0) -> void:
	if h < 1.0 or w < 0.3 or k <= 0:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_fc = p._get_nat()
		if nat_fc != null:
			nat_fc.impacts_front_crescent(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(cols[0]), int(cols[1]), int(cols[2])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, dir, h, w, k]))
			return
	var ry: float = h * 0.8
	var cy: float = -h * 0.2
	var rx: float = maxf(2.0, h * 0.55)
	var x0: float = x - rx - w - 1.0 if dir > 0 else x - 1.0
	var x1: float = x + 1.0 if dir > 0 else x + rx + w + 1.0
	p.shade(x0, -h - 1.0, x1, 0.0, func(px: float, py: float, out) -> void:
		if py > 0:
			return
		var ey: float = (py - cy) / ry
		if ey <= -1.0 or ey >= 1.0:
			return
		var e2: float = 1.0 - ey * ey
		var edge: float = rx * sqrt(e2) - rx
		var wt: float = w * M.pow(e2, 0.45)
		var q: float = (edge - (px - x) * dir) / maxf(0.5, wt)
		if q < 0 or q > 1:
			return
		out.c = cols[0] if q < 0.28 else (cols[1] if q < 0.62 else cols[2])
		out.a = k * (0.7 if ey < -0.8 else 1.0) * (1.25 - q * 0.8 if q > 0.7 else 1.0))

static func dustRing(p, cx: float, cy: float, r: float, w: float, k: float, c, opts := {}) -> void:
	if k <= 0.01 or r <= 0:
		return
	var sy: float = opts.get("sy") if opts.get("sy") != null else 1.0
	var ph: float = opts.get("ph") if opts.get("ph") != null else 0.0
	var brk: float = opts.get("brk") if opts.get("brk") != null else 0.0
	var lit: float = opts.get("lit") if opts.get("lit") != null else 0.35
	var maxY: float = opts.get("maxY") if opts.get("maxY") != null else INF
	var half: float = opts.get("half") if opts.get("half") != null else 0.0
	var W: float = w * 1.6
	var lite: int = C.mix(c, C.WHITE, lit)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_dr = p._get_nat()
		if nat_dr != null:
			var has_max: int = 0 if is_inf(maxY) else 1
			nat_dr.impacts_dust_ring(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(c), lite, has_max]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, cx, cy, r, w, k, sy, ph, brk, 0.0 if has_max == 0 else maxY, half]))
			return
	for y in range(int(floor(cy - (r + W) * sy)) - 1, mini(int(maxY - 1), int(ceil(cy + (r + W) * sy)) + 1) + 1):
		for x in range(int(floor(cx - r - W)) - 1, int(ceil(cx + r + W)) + 2):
			var dx: float = x + 0.5 - cx
			var dy: float = (y + 0.5 - cy) / sy
			var d: float = sqrt(dx * dx + dy * dy)
			var g: float = M.atan2(dy, dx)
			if (half < 0 and dy >= 0) or (half > 0 and dy < 0):
				continue
			var lumpy: float = 0.6 + 0.3 * M.sin(5.0 * g + ph) + 0.18 * M.sin(11.0 * g + ph * 2.1) + 0.12 * M.sin(17.0 * g + ph * 0.7)
			var wt: float = w * lumpy
			var off: float = absf(d - r - w * 0.25 * M.sin(7.0 * g + ph))
			if off >= wt:
				continue
			var tear: float = M.clamp((0.55 + 0.45 * M.sin(6.0 * g + ph * 1.7) - brk) / 0.25) if brk > 0 else 1.0
			var a: float = k * (1.0 - M.pow(off / wt, 2.0)) * tear
			if a > 0.01:
				p.blend(x, y, lite if dy < 0 and d > r - wt * 0.3 else c, a)

static func rockShape(R, n := 6) -> Array:
	var out := []
	for i in n:
		out.append(R.range(0.7, 1.12))
	return out

static func rock(p, b: Dictionary, st: Dictionary) -> void:
	var n: int = b.pts.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and n > 0:
		var nat_rk = p._get_nat()
		if nat_rk != null:
			if _rk_pts.size() < n:
				_rk_pts.resize(n)
			for i in n:
				_rk_pts[i] = float(b.pts[i])
			nat_rk.impacts_rock(p.C, _rk_pts, PackedInt32Array([p.w, p.h, p.ox, p.oy, n, OUTLINE, int(st.light), int(st.body), int(st.shade)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(b.x), float(b.y), float(b.s), float(b.a), float(b.life), LIGHT]))
			return
	var r: float = 0.75 + b.s * 0.8
	var fade: float = minf(1.0, b.life / 0.5)
	var ca: float = M.cos(b.a)
	var sa: float = M.sin(b.a)
	p.shade(b.x - r - 2.0, b.y - r - 2.0, b.x + r + 2.0, b.y + r + 2.0, func(x: float, y: float, out):
		var dx: float = x - b.x
		var dy: float = y - b.y
		var u: float = dx * ca + dy * sa
		var v: float = -dx * sa + dy * ca
		var d: float = sqrt(u * u + v * v)
		var ang: float = M.atan2(v, u)
		if ang < 0:
			ang += M.TAU
		var f: float = (ang / M.TAU) * n
		var i: int = int(floor(f)) % n
		var w: float = f - floor(f)
		var edge: float = r * (b.pts[i] * (1.0 - w) + b.pts[(i + 1) % n] * w)
		if d > edge + 0.85:
			return
		out.a = fade
		if d > edge:
			return OUTLINE
		var lit: float = M.cos(((i + 0.5) / n) * M.TAU + b.a - LIGHT)
		if d < edge * 0.42:
			return st.light if lit > 0.55 else st.body
		return st.light if lit > 0.35 else (st.shade if lit < -0.4 else st.body))
