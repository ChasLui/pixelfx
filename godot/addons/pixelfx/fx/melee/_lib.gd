extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

static var OUTLINE: int = C.hex("#1a1422")

static func swing(o: Dictionary = {}) -> Dictionary:
	var s := { cx = 0.0, cy = 0.0, R = 30.0, sy = 1.0, rot = 0.0, a0 = 0.0, dir = 1.0, k = 0.0 }
	for key in o:
		s[key] = o[key]
	return s

static func through(x: float, y: float, th: float, dir: float, R: float, span: float, at := 0.55, extra: Dictionary = {}) -> Dictionary:
	var a := th - (dir * PI) / 2.0
	var o := { cx = x - M.cos(a) * R, cy = y - M.sin(a) * R, R = R, sy = 1.0, rot = 0.0, a0 = a - dir * span * at, dir = dir, span = span }
	for key in extra:
		o[key] = extra[key]
	return swing(o)

static func on_swing(s: Dictionary, r: float, u: float) -> Array:
	var a: float = s.a0 + s.dir * u
	var lx := M.cos(a) * r
	var ly: float = M.sin(a) * r * s.sy - s.k * (s.R - r)
	var c := M.cos(s.rot)
	var n := M.sin(s.rot)
	return [s.cx + lx * c - ly * n, s.cy + lx * n + ly * c]

static func travel(s: Dictionary, u: float) -> Dictionary:
	var p0 := on_swing(s, s.R, u)
	var p1 := on_swing(s, s.R, u + 0.01)
	var dx: float = p1[0] - p0[0]
	var dy: float = p1[1] - p0[1]
	var l := sqrt(dx * dx + dy * dy)
	if l == 0.0:
		l = 1.0
	return { x = p0[0], y = p0[1], dx = dx / l, dy = dy / l, a = s.a0 + s.dir * u }

static func plane(s: Dictionary, x: float, y: float) -> Array:
	var c := M.cos(s.rot)
	var n := M.sin(s.rot)
	var dx: float = x - s.cx
	var dy: float = y - s.cy
	var lx: float = dx * c + dy * n
	var ly: float = -dx * n + dy * c
	if s.k == 0.0:
		var q: float = ly / s.sy
		return [sqrt(lx * lx + q * q), M.atan2(q, lx)]
	var m: float = ly + s.k * s.R
	var qa: float = s.sy * s.sy - s.k * s.k
	var qb: float = 2.0 * m * s.k
	var qc: float = lx * lx * s.sy * s.sy + m * m
	var r: float = (-qb + sqrt(qb * qb + 4.0 * qa * qc)) / (2.0 * qa)
	return [r, M.atan2((m - s.k * r) / s.sy, lx)]

static func smear(p, s: Dictionary, u0: float, u1: float, w_max: float, fn: Callable, half := 0, pad := 1.0) -> void:
	if u1 - u0 < 0.005:
		return
	var c := M.cos(s.rot)
	var n := M.sin(s.rot)
	var A: float = s.R + pad + 1.0
	var Bn: float = A * s.sy + s.k * (w_max + 2.0)
	var hx := sqrt(A * c * (A * c) + Bn * n * (Bn * n)) + 1.0
	var hy := sqrt(A * n * (A * n) + Bn * c * (Bn * c)) + 1.0
	var r_in: float = s.R - w_max - 1.0
	var over: float = absf(n) * A + s.k * (w_max + 2.0) + 2.0
	var y0: float = s.cy - over if half > 0 else s.cy - hy
	var y1: float = s.cy + over if half < 0 else s.cy + hy
	p.shade(s.cx - hx, y0, s.cx + hx, y1, func(x: float, y: float, out) -> void:
		var pdx: float = x - s.cx
		var pdy: float = y - s.cy
		var lx: float = pdx * c + pdy * n
		var ly: float = -pdx * n + pdy * c
		var r: float
		var a: float
		if s.k == 0.0:
			var q: float = ly / s.sy
			r = sqrt(lx * lx + q * q)
			a = M.atan2(q, lx)
		else:
			var m: float = ly + s.k * s.R
			var qa: float = s.sy * s.sy - s.k * s.k
			var qb: float = 2.0 * m * s.k
			var qc: float = lx * lx * s.sy * s.sy + m * m
			r = (-qb + sqrt(qb * qb + 4.0 * qa * qc)) / (2.0 * qa)
			a = M.atan2((m - s.k * r) / s.sy, lx)
		if r > s.R + pad or r < r_in:
			return
		if half != 0 and (-1 if M.sin(a) < 0.0 else 1) != half:
			return
		var u: float = fmod(s.dir * (a - s.a0), M.TAU)
		if u < 0.0:
			u += M.TAU
		while u < u0:
			u += M.TAU
		if u > u1:
			return
		fn.call(u, r, out, a))

static func trace(p, s: Dictionary, r: float, u0: float, u1: float, c, a, half := 0, step := 0.6) -> void:
	var du: float = step / maxf(4.0, r)
	var u := u0
	while u <= u1:
		var g: float = s.a0 + s.dir * u
		if half != 0 and (-1 if M.sin(g) < 0.0 else 1) != half:
			u += du
			continue
		var xy := on_swing(s, r, u)
		var k: float = a.call(u) if a is Callable else float(a)
		if k > 0.0:
			p.dot(xy[0], xy[1], c.call(u) if c is Callable else c, k)
		u += du

static func glow_along(p, s: Dictionary, r: float, u0: float, u1: float, rad: float, c, k, half := 0, step := 0.35) -> void:
	var u := u0
	while u <= u1:
		var g: float = s.a0 + s.dir * u
		if half != 0 and (-1 if M.sin(g) < 0.0 else 1) != half:
			u += step
			continue
		var xy := on_swing(s, r, u)
		var kk: float = k.call(u) if k is Callable else float(k)
		if kk > 0.004:
			p.glow(xy[0], xy[1], rad, c, kk)
		u += step

static func slash(p, s: Dictionary, t: float, half := 0) -> void:
	var u: float = t - s.t0
	if u < 0.0:
		return
	var ramp: Array = s.ramp
	var n := ramp.size()
	var life: float = s.sweep + s.hold + s.trail
	var hot: float = s.hot if s.get("hot") != null else 0.0
	var head := M.ease("outExpo", M.clamp(u / s.sweep))
	var tail := M.smooth(s.sweep + s.hold, life, u)
	var age := M.clamp(u / life)
	var U: float = s.span * head
	var T: float = s.span * tail
	var W: float = s.W * (1.0 - tail * 0.55)
	if tail < 1.0 and U - T > 0.01:
		var lens: bool = s.get("lens", false) == true
		var done_nat := false
		if not p._clipped:
			var nat = p._get_nat()
			if nat != null:
				var rp := PackedInt32Array()
				rp.resize(n)
				for ri in n:
					rp[ri] = int(ramp[ri])
				var pf := PackedFloat64Array([float(s.cx), float(s.cy), float(s.R), float(s.sy), float(s.rot), float(s.a0), float(s.dir), float(s.k), T, U, W, age, hot])
				nat.melee_slash_smear(p.C, rp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, pf, half, lens)
				done_nat = true
		if not done_nat:
			smear(p, s, T, U, W, func(uu: float, r: float, out, _a: float) -> void:
				var v: float = (uu - T) / (U - T)
				var w: float = W * M.pow(M.sin(PI * M.pow(v, 1.0 if lens else 2.2)), 0.75 if lens else 0.6)
				if w < 0.35:
					return
				var q: float = (s.R - r) / w
				if q < 0.0 or q > 1.0:
					return
				var ci: int = 0 if ((q < 0.22 and age < 0.5) or q < hot * 0.7) else int(M.jround(q * (n - 1) * 0.75 + age * 2.4 - v * 0.8 + 0.4 - hot * 3.0))
				out.c = ramp[n - 1 - int(M.clamp(float(ci), 0.0, float(n - 1)))]
				out.a = minf(1.0, v / (0.1 if lens else 0.4)), half)
		glow_along(p, s, s.R - W * 0.4, T, U, 5.0 + W, ramp[n - 3], func(uu: float) -> float:
			return (0.22 + hot * 0.3) * (1.0 - age) * ((uu - T) / (U - T)), half, 0.3)
	var th := 0.7 * (1.0 - M.clamp((u - s.sweep - s.hold) / (s.trail + 0.2)))
	if tail > 0.02 and th > 0.0:
		trace(p, s, s.R - 0.5, 0.0, T, ramp[2], func(uu: float) -> float:
			return th * (0.4 + 0.6 * uu / s.span), half)

static func slash_end(s: Dictionary) -> Dictionary:
	var c := s.duplicate()
	c.R = s.R - s.W * 0.3
	return travel(c, s.span)

static func shavings(ps, rng, s: Dictionary, n: int, colors: Array, from := 0.3) -> void:
	for i in n:
		var u: float = s.span * rng.range(from, 1.0)
		var xy := on_swing(s, s.R, u)
		var ox: float = xy[0] - s.cx
		var oy: float = xy[1] - s.cy
		var l := sqrt(ox * ox + oy * oy)
		if l == 0.0:
			l = 1.0
		var sp: float = rng.range(30.0, 100.0)
		ps.spawn(SIM.P.MOTE, xy[0], xy[1], (ox / l) * sp, minf(25.0, (oy / l) * sp) - 10.0, rng.range(0.25, 0.55), rng.pick(colors), 0.6)

static func stone(col) -> Dictionary:
	var c: int = C.hex(col)
	return {
		light = C.mix(C.scale(c, 1.35), C.WHITE, 0.08),
		body = c,
		shade = C.scale(c, 0.64),
		dust = C.mix(C.scale(c, 1.2), C.rgb(150, 140, 150), 0.3),
		dark = C.scale(c, 0.42),
	}

static func rock(p, b: Dictionary, st: Dictionary) -> void:
	var r: float = 0.6 + b.s * 0.75
	var fade := minf(1.0, b.life / 0.5)
	var lx: float = M.cos(b.a) * r * 0.4
	var ly: float = M.sin(b.a) * r * 0.4
	p.shade(b.x - r - 1.0, b.y - r - 1.0, b.x + r + 1.0, b.y + r + 1.0, func(x: float, y: float, out) -> void:
		var dx: float = x - b.x
		var dy: float = y - b.y
		var d := sqrt(dx * 1.15 * (dx * 1.15) + dy * dy)
		if d > r + 0.9:
			return
		var lit: float = dx * lx + dy * ly
		out.c = OUTLINE if d > r else (st.light if lit < -0.4 else (st.shade if lit > 0.6 else st.body))
		out.a = fade)

static func cracks(rng, x0: float, n: int, reach: float, depth := 7.0, bias := 0.3) -> Array:
	var out := []
	for i in n:
		var side: int = 1 if rng.chance(0.5 + bias * 0.5) else -1
		var L: float = reach * rng.range(0.45, 1.0) * (1.0 if i < 2 else 0.7)
		var pts := [[x0 + side * rng.range(0.0, 1.5), 0.0]]
		var x: float = pts[0][0]
		var y := 0.0
		while absf(x - x0) < L and y < depth:
			x += side * rng.range(1.5, 3.5)
			y = minf(depth, maxf(0.0, y + rng.range(-0.6, 1.6) * (1.0 if absf(x - x0) > 3.0 else 0.3)))
			pts.append([M.jround(x), M.jround(y)])
			if rng.chance(0.18) and pts.size() > 3 and y < depth - 2.0:
				var f := [[M.jround(x), M.jround(y)]]
				var fx := x
				var fy := y
				var j: int = rng.int_r(1.0, 3.0)
				while j > 0:
					fx += side * rng.range(1.0, 3.0)
					fy += rng.range(0.8, 2.0)
					f.append([M.jround(fx), M.jround(minf(depth + 1.0, fy))])
					j -= 1
				out.append({ pts = f, at = absf(x - x0) / reach, fork = true })
		out.append({ pts = pts, at = 0.0, fork = false })
	return out

static func star(p, x: float, y: float, spikes: Array, sc: float, th: float, core, body, inner, rim) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and not spikes.is_empty():
		var nat = p._get_nat()
		if nat != null:
			var n := spikes.size()
			var sp_a := PackedFloat64Array()
			var sp_len := PackedFloat64Array()
			var sp_w := PackedFloat64Array()
			sp_a.resize(n)
			sp_len.resize(n)
			sp_w.resize(n)
			for i in n:
				var s: Dictionary = spikes[i]
				sp_a[i] = float(s.a)
				sp_len[i] = float(s.len)
				sp_w[i] = float(s.w)
			nat.melee_star(p.C, sp_a, sp_len, sp_w, n, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(core), int(body), int(inner), int(rim)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, sc, th]))
			return
	for pass_i in 3:
		for s in spikes:
			var ca := M.cos(s.a)
			var sa := M.sin(s.a)
			var L: float = s.len * sc
			var d := 0.0
			while d <= L:
				var hw0: float = s.w * th * (1.0 - d / L) * minf(1.0, 0.5 + d / 3.0)
				var hw: float = hw0 + 0.8 if pass_i == 0 else (hw0 if pass_i == 1 else hw0 * 0.45)
				if pass_i == 2 and d > L * 0.55:
					break
				var o := -hw
				while o <= hw:
					p.px(x + ca * d - sa * o, y + sa * d + ca * o, rim if pass_i == 0 else ((inner if d < L * 0.35 else body) if pass_i == 1 else core))
					o += 0.5
				d += 0.5
	var r: float = 2.4 * sc * sqrt(th)
	p.circle(x, y, r + 0.8, inner)
	p.circle(x, y, r, core)

static func sliver(p, x: float, y: float, a: float, r: float, arc: float, c, k: float) -> void:
	var n := int(ceil(r * arc * 2.2))
	var j := 0
	while j <= n:
		var u: float = float(j) / float(n) - 0.5
		var th: float = a + u * arc
		var w: float = 1.4 * (1.0 - absf(u) * 2.0)
		var o := -w * 0.5
		while o <= w * 0.5 + 0.01:
			p.dot(x + M.cos(th) * (r + o), y + M.sin(th) * (r + o), c, k)
			o += 0.5
		j += 1

static func along(pts: Array, length: float, fn: Callable) -> void:
	var d := 0.0
	var i := 1
	while i < pts.size() and d < length:
		var x0: float = pts[i - 1][0]
		var y0: float = pts[i - 1][1]
		var x1: float = pts[i][0]
		var y1: float = pts[i][1]
		var l := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
		var f: float = 1.0 if l == 0.0 else minf(1.0, (length - d) / l)
		fn.call(x0, y0, x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, d)
		d += l
		i += 1
