extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

static var OUTLINE: int = COLOR.hex("#1a1422")
static var SOOT: int = COLOR.hex("#0d0a12")
static var SOOT2: int = COLOR.hex("#17121d")
static var _fr_buf := PackedInt32Array()
static var _sm_buf := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
static var _tmp_i32 := PackedInt32Array()
static var _pi_buf := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
static var _pf_buf := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])

static func _apply_span(p, span: int) -> void:
	if span >= 0:
		var ly0 := span & 65535
		var ly1 := span >> 16
		if ly0 < p.frame.light_y0:
			p.frame.light_y0 = ly0
		if ly1 > p.frame.light_y1:
			p.frame.light_y1 = ly1
		p.frame.has_light = true

static func _pack_into(buf: PackedInt32Array, arr: Array) -> PackedInt32Array:
	var n := arr.size()
	if buf.size() != n:
		buf.resize(n)
	for i in n:
		buf[i] = int(arr[i])
	return buf

static func stone(c) -> Dictionary:
	var col: int = COLOR.hex(c)
	return {
		light = COLOR.mix(COLOR.scale(col, 1.35), COLOR.WHITE, 0.08),
		body = col,
		shade = COLOR.scale(col, 0.64),
		dust = COLOR.mix(COLOR.scale(col, 1.2), COLOR.rgb(150, 140, 150), 0.3),
	}

static func fire_ramp(F: Array) -> Array:
	return [F[7], F[6], F[5], F[4], F[3], F[2], F[1], COLOR.mix(F[1], F[0], 0.5), F[0]]

static func heat_ramp(FR: Array) -> Array:
	return [FR[0], FR[1], FR[2], FR[3], FR[4], FR[5], FR[6], FR[7], COLOR.mix(FR[8], SOOT, 0.3), COLOR.mix(FR[8], SOOT, 0.65)]

static func fire_ball(p, q: Dictionary, FR: Array) -> void:
	var k: float = q.life / q.max
	var age: float = 1.0 - k
	var n := FR.size()
	var x: float = q.x
	var y: float = q.y
	var heat: float = minf(0.999, MATH.pow(age, 0.62) + fmod(q.seed, 1.0) * 0.1)
	var idx := mini(n - 2, int(floor(heat * (n - 1))))
	var r: float = q.size * (0.55 + 0.45 * minf(1.0, age * 7.0)) * (1.0 - age * 0.55)
	var c: int = FR[idx]
	if idx >= n - 2:
		p.disc(x, y, r, c, minf(1.0, k * 3.0) * 0.85)
		return
	p.circle(x, y, r, FR[mini(n - 1, idx + (3 if idx <= 2 else 2))])
	p.circle(x - r * 0.16, y - r * 0.22, r * 0.78, c)
	if r > 1.6:
		p.circle(x, y - r * 0.9, r * 0.42, c)
	if idx <= 3 and r > 1.8:
		p.circle(x - r * 0.28, y - r * 0.34, r * 0.36, FR[maxi(0, idx - 1)])
	if idx < 6:
		p.glow(x, y, r * 2.4 + 2.0, c, 0.18 * k)

static func draw_ps(p, ps, layer, FR: Array) -> void:
	if ps.draw_native(p, layer, FR, 1):
		return
	var all: Array = ps.list
	var fires := []
	var rest := []
	for q in all:
		if q.k == SIM.P.FIRE:
			fires.append(q)
		else:
			rest.append(q)
	var back: bool = layer == "back"
	if not back:
		for q in fires:
			if q.delay <= 0.0 and (q.flag & SIM.PF.BACK) == 0:
				fire_ball(p, q, FR)
	ps.list = rest
	ps.draw(p, layer)
	ps.list = all
	if back:
		for q in fires:
			if q.delay <= 0.0 and (q.flag & SIM.PF.BACK) != 0:
				fire_ball(p, q, FR)

static func _lifts(k: int) -> bool:
	return k == SIM.P.SMOKE or k == SIM.P.DUST or k == SIM.P.FIRE or k == SIM.P.EMBER or k == SIM.P.VAPOUR

static func _soft(k: int) -> bool:
	return k == SIM.P.SMOKE or k == SIM.P.DUST or k == SIM.P.VAPOUR

static func draft(ps, dt: float, o: Dictionary = {}) -> void:
	var x: float = o.get("x", 0.0)
	var top: float = o.get("top", -INF)
	var w: float = o.get("w", 12.0)
	var up: float = o.get("up", 150.0)
	var squeeze: float = o.get("squeeze", 4.0)
	var pull: float = o.get("pull", 0.0)
	var low: float = o.get("low", 10.0)
	var reach: float = o.get("reach", 100.0)
	var k: float = o.get("k", 1.0)
	if k <= 0.0:
		return
	if ps.draft_soa(dt, x, top, w, up, squeeze, pull, low, reach, k):
		return
	for q in ps.list:
		if q.delay > 0.0 or not _lifts(q.k) or q.y < top:
			continue
		var dx: float = q.x - x
		var ax: float = absf(dx)
		var u: float = ax / w
		if u < 1.0:
			var f: float = (1.0 - u * u) * k
			q.vy -= up * f * dt
			q.vx -= dx * squeeze * f * dt
		if pull != 0.0 and q.y > -low and ax > w * 0.4 and ax < reach:
			q.vx -= sign(dx) * pull * k * (1.0 - ax / reach) * dt

static func cull(ps, x0: float, y0: float, x1: float, y1: float) -> void:
	if ps.cull_soa(x0, y0, x1, y1):
		return
	var L: Array = ps.list
	for i in range(L.size() - 1, -1, -1):
		var q: Dictionary = L[i]
		if q.x < x0 or q.x > x1 or q.y < y0 or q.y > y1:
			L.remove_at(i)

static func fade_edges(ps, x0: float, x1: float, w := 30.0, y1 := INF) -> void:
	if ps.fade_edges_soa(x0, x1, w, y1):
		return
	var L: Array = ps.list
	for i in range(L.size() - 1, -1, -1):
		var q: Dictionary = L[i]
		if not _soft(q.k):
			continue
		var r: float = q.size * 1.65
		var e: float = minf((minf(q.x - x0, x1 - q.x) - r) / w, (y1 - q.y - r) / 6.0)
		if e <= 0.0:
			L.remove_at(i)
		elif e < 1.0:
			q.life = minf(q.life, q.max * 0.42 * e)

static func pool(p, x: float, y: float, rx: float, ry: float, c, k: float) -> void:
	if k <= 0.004 or rx < 1.0 or ry < 0.5:
		return
	var fk: float = p.fade * p.lightK
	if k * fk <= 0.004:
		return
	if p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null and not p._clipped:
			var span_p: int = nat.explosions_pool(p.L, p.frame.light_x0, p.frame.light_x1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x, y, rx, ry, int(c), k, fk)
			if span_p >= 0:
				var ly0_p := span_p & 0xFFFF
				var ly1_p := span_p >> 16
				if ly0_p < p.frame.light_y0:
					p.frame.light_y0 = ly0_p
				if ly1_p > p.frame.light_y1:
					p.frame.light_y1 = ly1_p
				p.frame.has_light = true
			return
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var pox: int = p.ox
		var poy: int = p.oy
		var pw: int = p.w
		var scx: float = ptx + x * pfx
		var ax: float = ptx + (x - rx) * pfx
		var bx: float = ptx + (x + rx) * pfx
		var sx0: int = maxi(int(floor(minf(ax, bx))), pox)
		var sx1: int = mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		var sy0: int = maxi(int(floor(pty + y - ry)), poy)
		var sy1: int = mini(int(ceil(pty + y + ry)), poy + p.h - 1)
		if sx0 > sx1 or sy0 > sy1:
			return
		var ci: int = int(c)
		var cr: float = float(ci & 255)
		var cg: float = float((ci >> 8) & 255)
		var cb: float = float((ci >> 16) & 255)
		var lbuf: PackedInt32Array = p.L
		var lx0: PackedInt32Array = p.frame.light_x0
		var lx1: PackedInt32Array = p.frame.light_x1
		var ly_min: int = p.h
		var ly_max: int = -1
		for sy in range(sy0, sy1 + 1):
			var dy: float = ((sy + 0.5 - pty) - y) / ry
			var dy2: float = dy * dy
			if dy2 >= 1.0:
				continue
			var hw: float = rx * sqrt(1.0 - dy2)
			var ex0: int = maxi(sx0, int(floor(scx - hw - 1.0)))
			var ex1: int = mini(sx1, int(ceil(scx + hw + 1.0)))
			var ry0: int = sy - poy
			var row: int = ry0 * pw - pox
			var rmin: int = pw
			var rmax: int = -1
			for sx in range(ex0, ex1 + 1):
				var dx: float = ((sx + 0.5 - ptx) * pfx - x) / rx
				var d: float = dx * dx + dy2
				if d >= 1.0:
					continue
				var f: float = 1.0 - sqrt(d)
				var kk: float = (f * f * k) * fk
				if kk <= 0.004:
					continue
				var i: int = row + sx
				var dd: int = lbuf[i]
				var rr: int = int(minf(255.0, float(dd & 255) + cr * kk))
				var gg: int = int(minf(255.0, float((dd >> 8) & 255) + cg * kk))
				var bb: int = int(minf(255.0, float((dd >> 16) & 255) + cb * kk))
				lbuf[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
				var rxv: int = sx - pox
				if rxv < rmin:
					rmin = rxv
				if rxv > rmax:
					rmax = rxv
			if rmin <= rmax:
				if rmin < lx0[ry0]:
					lx0[ry0] = rmin
				if rmax > lx1[ry0]:
					lx1[ry0] = rmax
				if ry0 < ly_min:
					ly_min = ry0
				if ry0 > ly_max:
					ly_max = ry0
		if ly_min <= ly_max:
			if ly_min < p.frame.light_y0:
				p.frame.light_y0 = ly_min
			if ly_max > p.frame.light_y1:
				p.frame.light_y1 = ly_max
			p.frame.has_light = true
		return
	p.shade(x - rx, y - ry, x + rx, y + ry, func(px: float, py: float, out) -> void:
		var dx: float = (px - x) / rx
		var dy: float = (py - y) / ry
		var d: float = dx * dx + dy * dy
		if d >= 1.0:
			return
		var f: float = 1.0 - sqrt(d)
		out.l = c
		out.k = f * f * k)

static func haze(p, x: float, y: float, rx: float, ry: float, c, a) -> void:
	if rx < 0.5 or ry < 0.5:
		return
	var fc: bool = c is Callable
	var fa: bool = a is Callable
	p.each(x - rx, y - ry, x + rx, y + ry, func(lx: float, ly: float, sx: int, sy: int) -> void:
		var dx: float = (lx - x) / rx
		var dy: float = (ly - y) / ry
		var d2: float = dx * dx + dy * dy
		if d2 > 1.0:
			return
		var d: float = sqrt(d2)
		p.blend_px(sx, sy, c.call(d) if fc else c, a.call(d) if fa else a))

static func scorch(p, HR: Array, t: float, rx0: float, cool: float, fade: float, rows := 3) -> void:
	if fade <= 0.0:
		return
	var rx: float = rx0 * minf(1.0, t / 0.08)
	var ry: float = rows + 1.5
	var n := HR.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and n > 0:
		var nat = p._get_nat()
		if nat != null:
			var hr_a := _pack_into(_tmp_i32, HR)
			var pi := PackedInt32Array([p.w, p.h, p.ox, p.oy, n, rows, SOOT, SOOT2, 1])
			var pf := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, rx0, cool, fade, ry])
			_apply_span(p, nat.explosions_scorch(p.C, p.L, p.frame.light_x0, p.frame.light_x1, hr_a, pi, pf))
			return
	for y in rows:
		for x in range(int(floor(-rx)), int(ceil(rx)) + 1):
			var dx: float = (x + 0.5) / rx
			var dy: float = (y + 0.5) / ry
			var d: float = sqrt(dx * dx + dy * dy)
			if d > 1.0:
				continue
			var k: float = RNG.rand(x * 31 + y, 3)
			var T: float = MATH.pow(MATH.clamp(1.0 - t / cool), 1.4) * (1.25 - d) - k * 0.35
			var crack: float = MATH.pow(MATH.clamp(1.0 - t / (cool * 2.0)), 1.2) * (1.15 - d) * 0.8 if (k > 0.88 and d < 0.85) else 0.0
			var H: float = maxf(T, crack)
			if H > 0.06:
				var c: int = HR[mini(n - 1, int(floor((1.0 - minf(1.0, H)) * (n - 1))))]
				p.dot(x, y, c, fade)
				if (x & 3) == 0 or crack > T:
					p.glow(x + 0.5, y, 6, c, 0.18 * H * fade)
			else:
				p.dot(x, y, SOOT if d < 0.5 else SOOT2, (1.0 if d < 0.95 - k * 0.3 else 1.0 - d) * fade)

static func rock(p, b: Dictionary, st: Dictionary, FR: Array) -> void:
	var r: float = 0.6 + b.s * 0.75
	var fade: float = minf(1.0, b.life / 0.5)
	var lx: float = MATH.cos(b.a) * r * 0.4
	var ly: float = MATH.sin(b.a) * r * 0.4
	var heat: float = b.get("heat") if b.get("heat") != null else 0.0
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and FR.size() > 0:
		var nat = p._get_nat()
		if nat != null:
			var fr_a := _pack_into(_fr_buf, FR)
			_pi_buf[0] = p.w
			_pi_buf[1] = p.h
			_pi_buf[2] = p.ox
			_pi_buf[3] = p.oy
			_pi_buf[4] = FR.size()
			_pi_buf[5] = OUTLINE
			_pi_buf[6] = int(st.light)
			_pi_buf[7] = int(st.body)
			_pi_buf[8] = int(st.shade)
			_pf_buf[0] = p.tx
			_pf_buf[1] = p.ty
			_pf_buf[2] = p.fx
			_pf_buf[3] = p.fade
			_pf_buf[4] = p.fade * p.lightK
			_pf_buf[5] = float(b.x)
			_pf_buf[6] = float(b.y)
			_pf_buf[7] = float(b.s)
			_pf_buf[8] = float(b.a)
			_pf_buf[9] = float(b.life)
			_pf_buf[10] = heat
			_apply_span(p, nat.explosions_rock(p.C, p.L, p.frame.light_x0, p.frame.light_x1, fr_a, _pi_buf, _pf_buf))
			return
	p.shade(b.x - r - 1.0, b.y - r - 1.0, b.x + r + 1.0, b.y + r + 1.0, func(x: float, y: float, out) -> void:
		var dx: float = x - b.x
		var dy: float = y - b.y
		var d: float = sqrt(dx * 1.15 * (dx * 1.15) + dy * dy)
		if d > r + 0.9:
			return
		out.a = fade
		if d > r:
			out.c = OUTLINE
			return
		var lit: float = dx * lx + dy * ly
		if heat > 0.08:
			var g: float = heat * (1.1 - d / (r + 0.5)) + (heat * 0.45 if lit > 0.3 else 0.0)
			if g > 0.5:
				out.c = FR[1 if g > 1.0 else (2 if g > 0.8 else (3 if g > 0.62 else 4))]
				return
			if g > 0.32:
				out.c = FR[5]
				return
		out.c = st.light if lit < -0.4 else (st.shade if lit > 0.6 else st.body))
	if heat > 0.05:
		p.glow(b.x, b.y, r * 2.0 + 3.0, FR[3], 0.32 * heat * fade)

static func glow_dome(p, x: float, y: float, R: float, w: float, c, k: float, box := [-INF, -INF, INF, INF]) -> void:
	if k <= 0.004 or w < 1.0:
		return
	var fk: float = p.fade * p.lightK
	if k * fk <= 0.004:
		return
	if p.sn == 0.0 and p.cs == 1.0:
		if not p._clipped:
			var nat_gd = p._get_nat()
			if nat_gd != null:
				var pi_gd := PackedInt32Array([p.w, p.h, p.ox, p.oy, int(c)])
				var pf_gd := PackedFloat64Array([p.tx, p.ty, p.fx, fk, x, y, R, w, k, float(box[0]), float(box[1]), float(box[2]), float(box[3])])
				_apply_span(p, nat_gd.explosions_glow_dome(p.L, p.frame.light_x0, p.frame.light_x1, pi_gd, pf_gd))
				return
		var bx0: float = maxf(box[0], x - R - w)
		var by0: float = maxf(box[1], y - R - w)
		var bx1: float = minf(box[2], x + R + w)
		var by1: float = minf(box[3], y + 0.5)
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var pox: int = p.ox
		var poy: int = p.oy
		var pw: int = p.w
		var ax: float = ptx + bx0 * pfx
		var bx: float = ptx + bx1 * pfx
		var sx0: int = maxi(int(floor(minf(ax, bx))), pox)
		var sx1: int = mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		var sy0: int = maxi(int(floor(pty + by0)), poy)
		var sy1: int = mini(int(ceil(pty + by1)), poy + p.h - 1)
		if sx0 > sx1 or sy0 > sy1:
			return
		var E: float = R + w
		var E2: float = E * E
		var r_in: float = maxf(0.0, R - w)
		var r_in2: float = r_in * r_in
		var scx: float = ptx + x * pfx
		var ci: int = int(c)
		var cr: float = float(ci & 255)
		var cg: float = float((ci >> 8) & 255)
		var cb: float = float((ci >> 16) & 255)
		var lbuf: PackedInt32Array = p.L
		var lx0: PackedInt32Array = p.frame.light_x0
		var lx1: PackedInt32Array = p.frame.light_x1
		var ly_min: int = p.h
		var ly_max: int = -1
		for sy in range(sy0, sy1 + 1):
			var dy: float = (sy + 0.5 - pty) - y
			var dy2: float = dy * dy
			if dy2 >= E2:
				continue
			var hw: float = sqrt(E2 - dy2)
			var ex0: int = maxi(sx0, int(floor(scx - hw - 1.0)))
			var ex1: int = mini(sx1, int(ceil(scx + hw + 1.0)))
			var ry0: int = sy - poy
			var row: int = ry0 * pw - pox
			var rmin: int = pw
			var rmax: int = -1
			for sx in range(ex0, ex1 + 1):
				var dx: float = (sx + 0.5 - ptx) * pfx - x
				var d2: float = dx * dx + dy2
				if d2 >= E2 or (r_in > 0.0 and d2 <= r_in2):
					continue
				var d: float = absf(sqrt(d2) - R) / w
				if d >= 1.0:
					continue
				var kk: float = ((1.0 - d) * (1.0 - d) * k) * fk
				if kk <= 0.004:
					continue
				var i: int = row + sx
				var dd: int = lbuf[i]
				var rr: int = int(minf(255.0, float(dd & 255) + cr * kk))
				var gg: int = int(minf(255.0, float((dd >> 8) & 255) + cg * kk))
				var bb: int = int(minf(255.0, float((dd >> 16) & 255) + cb * kk))
				lbuf[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
				var rxv: int = sx - pox
				if rxv < rmin:
					rmin = rxv
				if rxv > rmax:
					rmax = rxv
			if rmin <= rmax:
				if rmin < lx0[ry0]:
					lx0[ry0] = rmin
				if rmax > lx1[ry0]:
					lx1[ry0] = rmax
				if ry0 < ly_min:
					ly_min = ry0
				if ry0 > ly_max:
					ly_max = ry0
		if ly_min <= ly_max:
			if ly_min < p.frame.light_y0:
				p.frame.light_y0 = ly_min
			if ly_max > p.frame.light_y1:
				p.frame.light_y1 = ly_max
			p.frame.has_light = true
		return
	p.shade(maxf(box[0], x - R - w), maxf(box[1], y - R - w), minf(box[2], x + R + w), minf(box[3], y + 0.5), func(px: float, py: float, out) -> void:
		var d: float = absf(sqrt((px - x) * (px - x) + (py - y) * (py - y)) - R) / w
		if d >= 1.0:
			return
		out.l = c
		out.k = (1.0 - d) * (1.0 - d) * k)

static func trail(p, pts: Array, t: float, FR: Array, SM: Array, life := 0.5, w := 1.0, heat := 1.0) -> void:
	var lx := NAN
	var ly := NAN
	for i in range(pts.size() - 1, -1, -1):
		var q: Dictionary = pts[i]
		var age: float = (t - q.t) / life
		if age >= 1.0:
			break
		if sqrt((q.x - lx) * (q.x - lx) + (q.y - ly) * (q.y - ly)) < 1.6:
			continue
		lx = q.x
		ly = q.y
		var r: float = w * (0.7 + age * 2.6)
		if age < 0.12 * heat:
			p.circle(q.x, q.y - age * 6.0, r * 0.8, FR[3 if age < 0.05 else 5])
		else:
			p.disc(q.x, q.y - age * 6.0, r, SM[mini(SM.size() - 1, 1 + int(floor(age * 3.0)))], 0.55 * (1.0 - age))

static func draw_dirt(p, ps, layer) -> void:
	if ps._soa_active and ps.draw_native(p, layer, null, 3):
		if layer == "back":
			return
		var n_d: int = ps._n
		if n_d <= 0:
			return
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat_d = p._get_nat()
			if nat_d != null:
				nat_d.explosions_draw_dirt_grit(p.C, ps._k, ps._x, ps._y, ps._vx, ps._vy, ps._life, ps._max, ps._col, ps._sz, ps._delay, PackedInt32Array([n_d, p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade]))
				return
		var dk: PackedInt32Array = ps._k
		var dx: PackedFloat64Array = ps._x
		var dy: PackedFloat64Array = ps._y
		var dvx: PackedFloat64Array = ps._vx
		var dvy: PackedFloat64Array = ps._vy
		var dlife: PackedFloat64Array = ps._life
		var dmax: PackedFloat64Array = ps._max
		var dcol: PackedInt32Array = ps._col
		var dsz: PackedFloat64Array = ps._sz
		var ddly: PackedFloat64Array = ps._delay
		for i in n_d:
			if dk[i] != SIM.P.GRIT or ddly[i] > 0.0:
				continue
			var k: float = dlife[i] / dmax[i]
			if k < 0.25 and k * 4.0 < 0.5:
				continue
			var qx: float = dx[i]
			var qy: float = dy[i]
			var qvx: float = dvx[i]
			var qvy: float = dvy[i]
			var qcol: int = dcol[i]
			var sp: float = sqrt(qvx * qvx + qvy * qvy)
			if sp > 140.0:
				var L: float = minf(5.0, sp * 0.012)
				var ux: float = qvx / sp
				var uy: float = qvy / sp
				p.line(qx - ux * L, qy - uy * L, qx, qy, func(u: float, _v: float) -> int: return COLOR.scale(qcol, 0.7) if u < 0.5 else qcol)
			else:
				p.px(qx, qy, qcol)
				if dsz[i] >= 2.0:
					p.px(qx + 1.0, qy, qcol)
					p.px(qx, qy + 1.0, COLOR.scale(qcol, 0.8))
					p.px(qx + 1.0, qy + 1.0, COLOR.scale(qcol, 0.7))
		return
	var all: Array = ps.list
	var grit := []
	var rest := []
	for q in all:
		if q.k == SIM.P.GRIT:
			grit.append(q)
		else:
			rest.append(q)
	ps.list = rest
	ps.draw(p, layer)
	ps.list = all
	if layer == "back":
		return
	for q in grit:
		if q.delay > 0.0:
			continue
		var k: float = q.life / q.max
		var sp: float = sqrt(q.vx * q.vx + q.vy * q.vy)
		if k < 0.25 and k * 4.0 < 0.5:
			continue
		if sp > 140.0:
			var L: float = minf(5.0, sp * 0.012)
			var ux: float = q.vx / sp
			var uy: float = q.vy / sp
			p.line(q.x - ux * L, q.y - uy * L, q.x, q.y, func(u: float, _v: float) -> int: return COLOR.scale(q.col, 0.7) if u < 0.5 else q.col)
		else:
			p.px(q.x, q.y, q.col)
			if q.size >= 2.0:
				p.px(q.x + 1.0, q.y, q.col)
				p.px(q.x, q.y + 1.0, COLOR.scale(q.col, 0.8))
				p.px(q.x + 1.0, q.y + 1.0, COLOR.scale(q.col, 0.7))

static func crater(p, E: Array, x: float, r: float, k: float, a := 1.0) -> void:
	if k <= 0.0 or a <= 0.0:
		return
	var n := E.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and n >= 4:
		var nat = p._get_nat()
		if nat != null:
			var ea := _pack_into(_tmp_i32, E)
			nat.explosions_crater(p.C, ea, PackedInt32Array([p.w, p.h, p.ox, p.oy, n]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, r, k, a]))
			return
	var rx: float = r * k
	var ry: float = maxf(1.5, r * 0.17 * k)
	for py in range(-1, int(ceil(ry)) + 2):
		for px in range(int(floor(-rx - 1.0)), int(ceil(rx + 1.0)) + 1):
			var dx: float = (px + 0.5) / rx
			var dy: float = (py + 0.5 - ry * 0.35) / ry
			var d: float = sqrt(dx * dx + dy * dy)
			if d > 1.08:
				continue
			var c: int
			if d > 0.92:
				c = E[n - 2] if dy < 0.0 else E[2]
			elif dy < -0.2:
				c = E[0]
			elif dy < 0.35:
				c = E[1]
			else:
				c = E[2]
			p.dot(x + px, py, c, a)
	for s in [-1, 1]:
		for i in 9:
			var u: float = float(i) / 8.0
			var h: int = int(MATH.jround(MATH.sin(PI * u) * 2.2 * k + (1 if RNG.rand(i, 3 if s > 0 else 4) < 0.4 else 0) * k))
			var hx: float = x + s * (rx * 0.82 + u * r * 0.55)
			for j in range(0, h + 1):
				p.dot(hx, -j, E[n - 2] if j == h else (E[3] if j == h - 1 else E[2]), a)
	for i in 26:
		var s: int = -1 if RNG.rand(i, 7) < 0.5 else 1
		var d: float = rx * (1.05 + RNG.rand(i, 8) * 1.4)
		var y: float = MATH.jround(RNG.rand(i, 9) * 3.0) - 1.0
		if RNG.rand(i, 10) < k:
			p.dot(x + s * d, y, E[3] if RNG.rand(i, 11) < 0.5 else E[2], a)

static func dome(p, F: Array, x: float, r: float, k: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and F.size() >= 7:
		var nat = p._get_nat()
		if nat != null:
			var fa := _pack_into(_tmp_i32, F)
			nat.explosions_dome(p.C, fa, PackedInt32Array([p.w, p.h, p.ox, p.oy, COLOR.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, r, k]))
			return
	var e: float = 1.4 / r
	p.shade(x - r - 1.5, -r - 1.5, x + r + 1.5, 0.5, func(px: float, py: float, out) -> void:
		var d: float = sqrt((px - x) * (px - x) + py * py) / r
		if d > 1.0 + e:
			return
		if d > 1.0:
			out.c = F[2]
		elif d > 0.8:
			out.c = F[6] if k > 0.45 else F[5]
		elif d > 0.5:
			out.c = COLOR.WHITE if k > 0.45 else F[6]
		else:
			out.c = COLOR.WHITE if k > 0.2 else F[6])

static func lobe(p, x: float, y: float, r: float, FR: Array, SM: Array, fire: float, glow: float, a: float, z := 0.0, dark := 0, style := 0) -> void:
	if r < 0.7 or a <= 0.01:
		return
	var n := FR.size()
	var m := SM.size()
	var back := 1 if z < -0.35 else 0
	var bd := back + dark
	var rim: float = 1.0 - minf(0.35, 1.6 / r)
	var seam: float = 1.0 - minf(0.3, 1.3 / r)
	var soft: float = 0.55 + 0.4 * (1.0 - minf(1.0, a))
	if p.sn == 0.0 and p.cs == 1.0:
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var pox: int = p.ox
		var poy: int = p.oy
		var pw: int = p.w
		var ax: float = ptx + (x - r) * pfx
		var bx: float = ptx + (x + r) * pfx
		var sx0: int = maxi(pox, int(floor(minf(ax, bx))))
		var sx1: int = mini(pox + pw - 1, int(ceil(maxf(ax, bx))))
		var sy0: int = maxi(poy, int(floor(pty + y - r)))
		var sy1: int = mini(poy + p.h - 1, int(ceil(pty + y + r)))
		if sx0 > sx1 or sy0 > sy1:
			return
		var cbuf: PackedInt32Array = p.C
		var lbuf: PackedInt32Array = p.L
		var lx0: PackedInt32Array = p.frame.light_x0
		var lx1: PackedInt32Array = p.frame.light_x1
		var fd: float = p.fade
		var lk: float = fd * p.lightK
		var cx: float = ptx + x * pfx
		var sm0: int = SM[mini(m - 1, 0 + bd)]
		var sm1: int = SM[mini(m - 1, 1 + bd)]
		var sm2: int = SM[mini(m - 1, 2 + bd)]
		var sm3: int = SM[mini(m - 1, 3 + bd)]
		var sm4: int = SM[mini(m - 1, 4 + bd)]
		var has_fire: bool = fire > 0.0
		var has_glow: bool = glow > 0.0
		var fr4: int = 0
		var fr5: int = 0
		var fr6: int = 0
		var fr7: int = 0
		var sm3_g6: int = 0
		var sm4_g6: int = 0
		var sm3_g7: int = 0
		var sm4_g7: int = 0
		if has_glow and n >= 8:
			fr4 = FR[4]
			fr5 = FR[5]
			fr6 = FR[6]
			fr7 = FR[7]
			sm3_g6 = COLOR.mix(sm3, fr6, 0.6)
			sm4_g6 = COLOR.mix(sm4, fr6, 0.6)
			sm3_g7 = COLOR.mix(sm3, fr7, 0.45)
			sm4_g7 = COLOR.mix(sm4, fr7, 0.45)
		var nat = p._get_nat()
		if nat != null and not p._clipped:
			var fr_a := _pack_into(_fr_buf, FR)
			_sm_buf[0] = sm0
			_sm_buf[1] = sm1
			_sm_buf[2] = sm2
			_sm_buf[3] = sm3
			_sm_buf[4] = sm4
			_sm_buf[5] = sm3_g6
			_sm_buf[6] = sm4_g6
			_sm_buf[7] = sm3_g7
			_sm_buf[8] = sm4_g7
			var span_pf: int = nat.explosions_puff(cbuf, lbuf, lx0, lx1, fr_a, n, _sm_buf, pw, p.h, pox, poy, ptx, pty, pfx, fd, lk, x, y, r, fire, glow, a, style, rim, seam, soft)
			_apply_span(p, span_pf)
			return
		var a_solid: float = a * fd
		var a_rim: float = a * soft * fd
		var ly_min: int = p.h
		var ly_max: int = -1
		for sy in range(sy0, sy1 + 1):
			var ly: float = sy + 0.5 - pty
			var dy: float = (ly - y) / r
			var dy2: float = dy * dy
			if dy2 >= 1.0:
				continue
			var hw: float = r * sqrt(1.0 - dy2)
			var ex0: int = maxi(sx0, int(floor(cx - hw - 0.5)))
			var ex1: int = mini(sx1, int(ceil(cx + hw)))
			var ry0: int = sy - poy
			var row: int = ry0 * pw - pox
			var rmin: int = pw
			var rmax: int = -1
			for sx in range(ex0, ex1 + 1):
				var dx: float = ((sx + 0.5 - ptx) * pfx - x) / r
				var d2: float = dx * dx + dy2
				if d2 > 1.0:
					continue
				var d: float = sqrt(d2)
				var nz: float = sqrt(1.0 - d2)
				var sky: float = -0.5 * dx - 0.66 * dy + 0.56 * nz
				var v: float = fire * (1.32 - 0.78 * d) + 0.14 * sky * fire if has_fire else 0.0
				var c: int = 0
				var kk := 0.0
				var solid := false
				if v > 0.44:
					var i: int = mini(n - 3, maxi(0, int(floor((1.3 - v) * (n - 1) * 0.78))))
					if d > seam:
						i = mini(6, maxi(4, i + 2))
					elif d > seam - 0.22:
						i = mini(n - 3, i + 1)
					c = FR[i]
					kk = 0.05 * fire
					solid = true
				elif style != 0:
					var lam: float = -0.42 * dx - 0.78 * dy + 0.46 * nz
					if lam > 0.66 and d > 0.4:
						c = sm0
					elif lam > 0.16:
						c = sm1
					elif lam > -0.3:
						c = sm2
					else:
						var deep := lam < -0.64
						c = sm4 if deep else sm3
						if has_glow:
							var g: float = glow * (0.6 + 0.4 * dy)
							if g > 0.55:
								c = fr5 if g > 0.8 else fr6
								kk = 0.08 * g
							elif g > 0.34:
								c = sm4_g6 if deep else sm3_g6
							elif g > 0.16:
								c = sm4_g7 if deep else sm3_g7
				else:
					var g: float = glow * (0.82 * dy + 0.3 * nz) if has_glow else 0.0
					if g > 0.45:
						c = fr4 if g > 0.66 else fr5
						kk = 0.1 * glow
					elif g > 0.3:
						c = fr6
					elif g > 0.2:
						c = fr7
					else:
						var s: float = sky * 0.5 + 0.5
						c = sm0 if s > 0.8 else (sm1 if s > 0.62 else (sm2 if s > 0.42 else (sm3 if s > 0.22 else sm4)))
				var aa: float = a_solid if (solid or d <= rim) else a_rim
				var idx: int = row + sx
				if c != 0 and aa > 0.004:
					var dd: int = cbuf[idx]
					if dd == 0:
						cbuf[idx] = ((int(aa * 255.0) & 255) << 24) | (c & 0xFFFFFF)
					else:
						var da: float = float((dd >> 24) & 255) / 255.0
						var oa: float = aa + da * (1.0 - aa)
						var kb: float = aa / oa
						var ik: float = 1.0 - kb
						var cr: int = int(float((c >> 16) & 255) * kb + float((dd >> 16) & 255) * ik) & 255
						var cg: int = int(float((c >> 8) & 255) * kb + float((dd >> 8) & 255) * ik) & 255
						var cb: int = int(float(c & 255) * kb + float(dd & 255) * ik) & 255
						cbuf[idx] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
				if kk > 0.0:
					var k2: float = kk * lk
					if k2 > 0.004:
						var dl: int = lbuf[idx]
						var lr: int = int(minf(255.0, float(dl & 255) + float(c & 255) * k2))
						var lg: int = int(minf(255.0, float((dl >> 8) & 255) + float((c >> 8) & 255) * k2))
						var lb: int = int(minf(255.0, float((dl >> 16) & 255) + float((c >> 16) & 255) * k2))
						lbuf[idx] = (255 << 24) | (lb << 16) | (lg << 8) | lr
						var rxv: int = sx - pox
						if rxv < rmin:
							rmin = rxv
						if rxv > rmax:
							rmax = rxv
			if rmin <= rmax:
				if rmin < lx0[ry0]:
					lx0[ry0] = rmin
				if rmax > lx1[ry0]:
					lx1[ry0] = rmax
				if ry0 < ly_min:
					ly_min = ry0
				if ry0 > ly_max:
					ly_max = ry0
		if ly_min <= ly_max:
			if ly_min < p.frame.light_y0:
				p.frame.light_y0 = ly_min
			if ly_max > p.frame.light_y1:
				p.frame.light_y1 = ly_max
			p.frame.has_light = true
		return
	var pixel := func(lx: float, ly: float, sx: int, sy: int) -> void:
		var dx: float = (lx - x) / r
		var dy: float = (ly - y) / r
		var d2: float = dx * dx + dy * dy
		if d2 > 1.0:
			return
		var d: float = sqrt(d2)
		var nz: float = sqrt(1.0 - d2)
		var sky: float = -0.5 * dx - 0.66 * dy + 0.56 * nz
		var v: float = fire * (1.32 - 0.78 * d) + 0.14 * sky * fire
		var c: int = 0
		var kk := 0.0
		var solid := false
		if v > 0.44:
			var i: int = mini(n - 3, maxi(0, int(floor((1.3 - v) * (n - 1) * 0.78))))
			if d > seam:
				i = mini(6, maxi(4, i + 2))
			elif d > seam - 0.22:
				i = mini(n - 3, i + 1)
			c = FR[i]
			kk = 0.05 * fire
			solid = true
		elif style != 0:
			var lam: float = -0.42 * dx - 0.78 * dy + 0.46 * nz
			if lam > 0.66 and d > 0.4:
				c = SM[mini(m - 1, 0 + back + dark)]
			elif lam > 0.16:
				c = SM[mini(m - 1, 1 + back + dark)]
			elif lam > -0.3:
				c = SM[mini(m - 1, 2 + back + dark)]
			else:
				c = SM[mini(m - 1, (4 if lam < -0.64 else 3) + back + dark)]
				var g: float = glow * (0.6 + 0.4 * dy)
				if g > 0.55:
					c = FR[5 if g > 0.8 else 6]
					kk = 0.08 * g
				elif g > 0.34:
					c = COLOR.mix(c, FR[6], 0.6)
				elif g > 0.16:
					c = COLOR.mix(c, FR[7], 0.45)
		else:
			var g: float = glow * (0.82 * dy + 0.3 * nz)
			if g > 0.45:
				c = FR[4 if g > 0.66 else 5]
				kk = 0.1 * glow
			elif g > 0.3:
				c = FR[6]
			elif g > 0.2:
				c = FR[7]
			else:
				var s: float = sky * 0.5 + 0.5
				c = SM[mini(m - 1, (0 if s > 0.8 else (1 if s > 0.62 else (2 if s > 0.42 else (3 if s > 0.22 else 4)))) + back + dark)]
		p.blend_px(sx, sy, c, a if (solid or d <= rim) else a * soft)
		if kk > 0.0:
			p.add(sx, sy, c, kk)
	p.each(x - r, y - r, x + r, y + r, pixel)

class Plume extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/_lib.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")

	var o: Dictionary
	var R
	var t := 0.0
	var roll := 0.0
	var lobes: Array = []
	var _lobes_f64 := PackedFloat64Array()
	var _fr_i32 := PackedInt32Array()
	var _sm_i32 := PackedInt32Array()
	var onFray = null

	func _init(R_, opts: Dictionary = {}) -> void:
		var d := {
			x = 0.0, y = -20.0, rise = 100.0, tau = 1.2, drift = 4.0, tube = [8.0, 20.0], ring = [1.0, 18.0],
			grow = 0.9, n = 40, size = [5.0, 10.0], swell = 0.5, spin = 2.4, spinTau = 1.6, heat = 1.15,
			cool = 0.45, under = 0.5, tilt = 0.2, squash = 0.7, fade = [4.0, 6.0], glow = 1.0, spread = 10.0,
			style = 0, inner = false, hollow = false, fray = null,
		}
		for k in opts:
			d[k] = opts[k]
		o = d
		R = R_
		t = 0.0
		roll = 0.0
		onFray = null
		var nn: int = o.n
		_lobes_f64.resize(maxi(1, nn * 9))
		for i in nn:
			var q := {
				th = MATH.TAU * fmod(i * 0.618034 + R.range(-0.08, 0.08), 1.0),
				ph = (MATH.TAU * (i + R.range(-0.35, 0.35))) / float(nn),
				j = R.range(-0.55, 0.12), s = R.range(o["size"][0], o["size"][1]), h = R.range(-0.22, 0.08),
				dx = R.range(-1.0, 1.0), dy = R.range(-1.0, 0.4), f = R.range(-0.9, 0.5), gv = R.range(0.55, 1.15),
			}
			lobes.append(q)
			var b := i * 9
			_lobes_f64[b + 0] = float(q.th)
			_lobes_f64[b + 1] = float(q.ph)
			_lobes_f64[b + 2] = float(q.j)
			_lobes_f64[b + 3] = float(q.s)
			_lobes_f64[b + 4] = float(q.h)
			_lobes_f64[b + 5] = float(q.dx)
			_lobes_f64[b + 6] = float(q.dy)
			_lobes_f64[b + 7] = float(q.f)
			_lobes_f64[b + 8] = float(q.gv)

	func shape(tt := NAN) -> Dictionary:
		var u: float = maxf(0.0, t if is_nan(tt) else tt)
		var g: float = 1.0 - MATH.exp(-u / o.grow)
		return {
			x = o.x,
			y = o.y - o.rise * (1.0 - MATH.exp(-u / o.tau)) - o.drift * u,
			tube = o.tube[0] + (o.tube[1] - o.tube[0]) * g,
			ring = o.ring[0] + (o.ring[1] - o.ring[0]) * g,
			g = g,
		}

	func hot(tt := NAN) -> float:
		return MATH.clamp(o.heat - o.cool * (t if is_nan(tt) else tt) + 0.3)

	func ember(tt := NAN) -> float:
		return MATH.clamp((o.heat - o.cool * (t if is_nan(tt) else tt) + 1.0) / 1.1)

	func lobes_at(tt: float) -> Array:
		var S := shape(tt)
		var base: float = o.heat - o.cool * tt
		var span: float = S.ring + S.tube
		if span == 0.0:
			span = 1.0
		var list := []
		var idx := 0
		for q in lobes:
			var fade: float = 1.0 - MATH.smooth(o.fade[0] + q.f, o.fade[1] + q.f * 0.5, tt)
			var loose: float = MATH.pow(MATH.smooth(o.fade[0] - 1.8 + q.f, o.fade[1], tt), 1.5) * o.spread
			if fade <= 0.0:
				idx += 1
				continue
			var th: float = q.th - roll
			var rt: float = S.tube * (1.0 + q.j)
			var rho: float = S.ring + rt * MATH.cos(th)
			var up: float = MATH.sin(th)
			var X: float = rho * MATH.cos(q.ph)
			var Z: float = rho * MATH.sin(q.ph)
			var heat: float = base + q.h - 0.18 * maxf(0.0, MATH.cos(th)) * MATH.clamp(tt * 2.0) + o.under * maxf(0.0, -up) * MATH.clamp(base + 0.6)
			var r: float = q.s * (0.5 + 0.5 * S.g) * (1.0 + o.swell * MATH.clamp(1.0 - heat)) * (1.0 + 0.35 * (1.0 - fade))
			list.append({
				x = S.x + X + q.dx * loose, y = S.y - rt * up * o.squash + Z * o.tilt + q.dy * loose,
				z = Z / span, up = up, out = MATH.cos(th), heat = heat, q = q, fade = fade, r = r,
				d = sqrt(X * X + Z * Z) / span, c = 1.0 - minf(1.0, absf(X) / span), _i = idx,
			})
			idx += 1
		list.sort_custom(func(a, b) -> bool: return (a.z < b.z) if a.z != b.z else (a._i < b._i))
		return list

	func update(dt: float) -> void:
		t += dt
		roll += o.spin * (0.12 + 0.88 * MATH.exp(-t / o.spinTau)) * dt
		if o.fray != null and onFray != null and t > o.fray[0] and t < (o.fray[2] if o.fray.size() > 2 else INF):
			var S := shape()
			var kk: float = o.fray[1] * dt * MATH.smooth(o.fray[0], o.fray[0] + 1.0, t)
			for e in lobes_at(t):
				if e.out < 0.2 or not R.chance(kk * e.fade):
					continue
				var ux: float = e.x - S.x
				var uy: float = e.y - S.y
				var l: float = sqrt(ux * ux + uy * uy)
				if l == 0.0:
					l = 1.0
				onFray.call(e.x + (ux / l) * e.r * 0.6, e.y + (uy / l) * e.r * 0.6, e.r, ux / l, uy / l)

	func draw(p, FR: Array, SM: Array, opts: Dictionary = {}) -> void:
		var mid = opts.get("mid")
		if t >= o.fade[1] + 0.5:
			return
		var S := shape(t)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and lobes.size() > 0:
			var nat_pl = p._get_nat()
			if nat_pl != null:
				var fr_a := SELF._pack_into(_fr_i32, FR)
				var sm_a := SELF._pack_into(_sm_i32, SM)
				var pf_pl := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, roll, S.x, S.y, S.tube, S.ring, S.g, o.heat, o.cool, o.under, o.tilt, o.squash, o.swell, o.fade[0], o.fade[1], o.glow, o.spread])
				if mid == null:
					var pi_pl := PackedInt32Array([lobes.size(), FR.size(), SM.size(), p.w, p.h, p.ox, p.oy, int(o.style), 1 if o.inner else 0, 1 if o.hollow else 0, 0])
					SELF._apply_span(p, nat_pl.explosions_plume_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _lobes_f64, fr_a, sm_a, pi_pl, pf_pl))
				else:
					var pi_b := PackedInt32Array([lobes.size(), FR.size(), SM.size(), p.w, p.h, p.ox, p.oy, int(o.style), 1 if o.inner else 0, 1 if o.hollow else 0, -1])
					SELF._apply_span(p, nat_pl.explosions_plume_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _lobes_f64, fr_a, sm_a, pi_b, pf_pl))
					mid.call()
					var pi_f := PackedInt32Array([lobes.size(), FR.size(), SM.size(), p.w, p.h, p.ox, p.oy, int(o.style), 1 if o.inner else 0, 1 if o.hollow else 0, 1])
					SELF._apply_span(p, nat_pl.explosions_plume_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _lobes_f64, fr_a, sm_a, pi_f, pf_pl))
				return
		var base: float = o.heat - o.cool * t
		var span: float = S.ring + S.tube
		if span == 0.0:
			span = 1.0
		var list := lobes_at(t)
		var age: float = MATH.clamp(t / o.fade[1])
		var E: float = ember(t)
		var reach: float = 0.3 + 1.15 * E
		var drawn := false
		for e in list:
			if not drawn and e.z >= 0.0 and mid != null:
				drawn = true
				mid.call()
			var h: float = e.heat
			var fd: float = e.fade
			var fire: float = MATH.clamp((h - 0.2) / 0.75)
			var glow: float
			if o.inner:
				glow = E * MATH.clamp((reach - e.d) / 0.45) * (0.45 + 0.55 * maxf(0.0, -e.up)) * e.q.gv * o.glow
			else:
				glow = MATH.clamp((base + 0.45) / 0.85) * o.glow * (0.4 + 0.35 * maxf(0.0, -e.up) + 0.4 * e.c) * e.q.gv
			SELF.lobe(p, e.x, e.y, e.r, FR, SM, fire, glow, fd * (0.82 + 0.18 * fire), e.z, (1 if age > 0.72 else 0) + (1 if o.hollow and e.up < -0.35 else 0), o.style)
			if fire > 0.25:
				p.glow(e.x, e.y, e.r * 1.25 + 2.0, FR[2], 0.07 * fire)
		if not drawn and mid != null:
			mid.call()
		var hh: float = hot(t)
		if hh > 0.0:
			p.glow(S.x, S.y, span * 1.8 + 14.0, FR[3], 0.32 * hh * o.glow)
		if o.inner and E > 0.05:
			p.glow(S.x, S.y + S.tube * 0.3, span * (0.5 + 0.7 * E) + 8.0, FR[4], 0.22 * E * E)

class Column extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/_lib.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")

	var R
	var o: Dictionary
	var t := 0.0
	var lobes: Array = []
	var _col_f64 := PackedFloat64Array()
	var _fr_i32 := PackedInt32Array()
	var _sm_i32 := PackedInt32Array()
	var acc := 0.0

	func _init(R_, opts: Dictionary = {}) -> void:
		R = R_
		var d := { w = 7.0, foot = 16.0, speed = 70.0, size = [5.0, 8.0], n = 18, sway = 2.5, fade = 0.5, style = 0 }
		for k in opts:
			d[k] = opts[k]
		o = d
		t = 0.0
		lobes = []
		acc = 0.0

	func spawn(y: float) -> void:
		lobes.append({ y = y, x = R.range(-1.0, 1.0), s = R.range(o["size"][0], o["size"][1]), ph = R.range(0.0, MATH.TAU), a = 0.0, v = R.range(0.8, 1.2) })

	func update(dt: float, top: float, feed: float) -> void:
		var L: float = maxf(10.0, -top)
		t += dt
		if feed > 0.0:
			acc += dt * feed * o.n * (o.speed / L)
			while acc > 1.0:
				spawn(-1.0)
				acc -= 1.0
		for i in range(lobes.size() - 1, -1, -1):
			var b: Dictionary = lobes[i]
			var u: float = MATH.clamp(-b.y / L)
			b.y -= o.speed * b.v * (0.45 + 0.55 * minf(1.0, -b.y / 24.0)) * dt
			b.a = minf(1.0, b.a + dt * 4.0)
			var dead: bool = b.y < top
			if not dead and feed <= 0.0:
				b.a -= dt * (2.0 - u)
				dead = b.a <= 0.0
			if dead:
				lobes.remove_at(i)

	func draw(p, top: float, FR: Array, SM: Array, fire: float, glow: float) -> void:
		var nl := lobes.size()
		if nl == 0:
			return
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat_cl = p._get_nat()
			if nat_cl != null:
				if _col_f64.size() < nl * 5:
					_col_f64.resize(nl * 5)
				for i in nl:
					var b: Dictionary = lobes[i]
					_col_f64[i * 5 + 0] = float(b.y)
					_col_f64[i * 5 + 1] = float(b.x)
					_col_f64[i * 5 + 2] = float(b.s)
					_col_f64[i * 5 + 3] = float(b.ph)
					_col_f64[i * 5 + 4] = float(b.a)
				var fr_a := SELF._pack_into(_fr_i32, FR)
				var sm_a := SELF._pack_into(_sm_i32, SM)
				SELF._apply_span(p, nat_cl.explosions_column_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _col_f64, fr_a, sm_a, PackedInt32Array([nl, FR.size(), SM.size(), p.w, p.h, p.ox, p.oy, int(o.style)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, top, o.w, o.foot, o.sway, fire, glow])))
				return
		var L: float = maxf(10.0, -top)
		var list := []
		for i in lobes.size():
			list.append([lobes[i], i])
		list.sort_custom(func(a, b) -> bool: return (a[0].y < b[0].y) if a[0].y != b[0].y else (a[1] < b[1]))
		for e in list:
			var b: Dictionary = e[0]
			var u: float = MATH.clamp(-b.y / L)
			var foot: float = MATH.pow(1.0 - u, 4.0)
			var w: float = o.w + o.foot * foot
			var x: float = b.x * w * 0.45 + MATH.sin(t * 1.7 + b.ph + u * 3.0) * o.sway * u
			var r: float = b.s * (0.75 + 0.5 * foot + 0.35 * u) * minf(1.0, b.a * 1.5)
			var end: float = 1.0 - MATH.smooth(0.85, 1.0, u)
			SELF.lobe(p, x, b.y - r * 0.3 * foot, r, FR, SM, MATH.clamp(fire * (1.1 - u * 0.9)), glow * MATH.smooth(0.55, 1.0, u), minf(1.0, b.a) * end * 0.9, 0.0, 0 if u > 0.5 else 1, o.style)
