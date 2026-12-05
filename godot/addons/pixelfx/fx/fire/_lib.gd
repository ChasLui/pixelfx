extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const LAYERS := [[1, 1, 6], [0.76, 0.86, 4], [0.54, 0.68, 2], [0.3, 0.42, 0]]
const BIG_LAYERS := [[1, 1, 6], [0.8, 0.9, 5], [0.62, 0.78, 4], [0.44, 0.6, 3], [0.26, 0.4, 1], [0.12, 0.22, 0]]
const BACK_LAYERS := [[1, 1, 7], [0.76, 0.86, 5], [0.54, 0.68, 3], [0.3, 0.42, 2]]

static func pnoise(x: float, period: float, seed := 0) -> float:
	var i := floorf(x)
	var f := x - i
	var u := f * f * (3.0 - 2.0 * f)
	var a := RNG.rand(fposmod(i, period), seed)
	var b := RNG.rand(fposmod(i + 1.0, period), seed)
	return (a + (b - a) * u) * 2.0 - 1.0

static func noise_for(D: float) -> Callable:
	if D == 0:
		return func(tt: float, rate: float, seed := 0, off := 0.0) -> float:
			return M.noise(tt * rate + off, seed)
	return func(tt: float, rate: float, seed := 0, off := 0.0) -> float:
		var P := maxf(1.0, M.jround(rate * D))
		return pnoise((tt / D) * P + off, P, seed)

static func looped(t: float, D: float, count: int, seed, make: Callable, draw: Callable) -> void:
	for i in count:
		var r = RNG.rng(seed, i)
		var born: float = r.next() * D
		var q = make.call(r, i)
		var age := fposmod(t - born, D)
		while age < q.life:
			draw.call(q, age, i)
			age += D

static func flicker(N: Callable, s := 0) -> float:
	return 0.74 + 0.16 * N.call(7.3, 1 + s) + 0.1 * N.call(19, 2 + s)

static func hot_first(F: Array) -> Array:
	var out := F.duplicate()
	out.reverse()
	return out

static func flame_tongue(p, x: float, y: float, h: float, w: float, sx: float, N: Callable, n: float, H: Array, layers = null, jit := 0.5, wob := 1.1, t_val := NAN, d_val := 0.0) -> void:
	if h < 1:
		return
	if layers == null:
		layers = LAYERS
	if not is_nan(t_val) and p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var nL: int = layers.size()
			var hp := PackedInt32Array()
			hp.resize(H.size())
			for hi in H.size():
				hp[hi] = int(H[hi])
			var lwa := PackedFloat64Array()
			var lha := PackedFloat64Array()
			var ria := PackedInt32Array()
			lwa.resize(nL)
			lha.resize(nL)
			ria.resize(nL)
			for li in nL:
				lwa[li] = float(layers[li][0])
				lha[li] = float(layers[li][1])
				ria[li] = int(layers[li][2])
			nat.fire_flame_tongue(p.C, hp, lwa, lha, ria, nL, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, x, y, h, w, sx, t_val, d_val, int(n), jit, wob)
			return
	for e in layers:
		var lw = e[0]
		var lh = e[1]
		var ri: int = e[2]
		var L: float = h * lh
		var c: int = H[ri]
		var r := 0.0
		while r <= L:
			var u := r / maxf(1.0, L)
			var half: float = w * lw * M.pow(1.0 - u, 0.85) * minf(1.0, (r + 1.5) / 3.5) + N.call(9, n, r * 0.45) * jit
			if half >= 0.3:
				var cx: float = x + sx * u * u * lh + N.call(4, n + 7, r * 0.2) * u * wob
				var Y := M.jround(y - r)
				var px := int(M.jround(cx - half))
				var x1 := int(M.jround(cx + half))
				while px <= x1:
					p.px(px, Y, c)
					px += 1
			r += 1.0

static func _pack_i32(arr: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(arr.size())
	for i in arr.size():
		out[i] = int(arr[i])
	return out

static func _merge_ly(p, sp: int) -> void:
	if sp >= 0:
		var ly0 := sp & 0xFFFF
		var ly1 := sp >> 16
		if ly0 < p.frame.light_y0:
			p.frame.light_y0 = ly0
		if ly1 > p.frame.light_y1:
			p.frame.light_y1 = ly1
		p.frame.has_light = true

static func flame_blade(p, x: float, y: float, ux: float, uy: float, len: float, w: float, bend: float, N: Callable, n: float, H: Array, layers = null, jit := 0.5, wob := 1.1, t_val := NAN, d_val := 0.0) -> void:
	if len < 1:
		return
	if layers == null:
		layers = LAYERS
	if not is_nan(t_val) and p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var nL: int = layers.size()
			var hp := _pack_i32(H)
			var lwa := PackedFloat64Array()
			var lha := PackedFloat64Array()
			var ria := PackedInt32Array()
			lwa.resize(nL)
			lha.resize(nL)
			ria.resize(nL)
			for li in nL:
				lwa[li] = float(layers[li][0])
				lha[li] = float(layers[li][1])
				ria[li] = int(layers[li][2])
			nat.kfa_fire_flame_blade(p.C, hp, lwa, lha, ria, PackedInt32Array([nL, p.w, p.h, p.ox, p.oy, int(n)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, ux, uy, len, w, bend, t_val, d_val, jit, wob]))
			return
	var nx := -uy
	var ny := ux
	for e in layers:
		var lw = e[0]
		var lh = e[1]
		var ri: int = e[2]
		var L: float = len * lh
		var c: int = H[ri]
		var r := 0.0
		while r <= L:
			var u := r / maxf(1.0, L)
			var half: float = w * lw * M.pow(1.0 - u, 0.85) * minf(1.0, (r + 1.5) / 3.5) + N.call(9, n, r * 0.45) * jit
			if half >= 0.3:
				var off: float = bend * u * u * lh + N.call(4, n + 7, r * 0.2) * u * wob
				var cx: float = x + ux * r + nx * off
				var cy: float = y + uy * r + ny * off
				var q := -half
				while q <= half:
					p.px(cx + nx * q, cy + ny * q, c)
					q += 0.5
			r += 0.5

static func solid(p, x: float, y: float, r: float, c) -> void:
	if r < 0.6:
		p.px(x, y, c)
		return
	var cx: float = p.toX(x, y)
	var cy: float = p.toY(x, y)
	if not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			nat.fire_solid(p.C, p.w, p.h, p.ox, p.oy, cx, cy, r, int(c), p.fade)
			return
	var r2 := r * r
	var sy := int(floor(cy - r))
	var sy1 := int(ceil(cy + r))
	while sy <= sy1:
		var dy: float = sy + 0.5 - cy
		var s2 := r2 - dy * dy
		if s2 >= 0:
			var s := sqrt(s2)
			var sx := int(ceil(cx - s - 0.5))
			var sx1 := int(floor(cx + s - 0.5))
			while sx <= sx1:
				p.put(sx, sy, c, 1)
				sx += 1
		sy += 1

static func soft(p, x: float, y: float, r: float, c, a: float) -> void:
	if a <= 0.004:
		return
	if r < 0.5:
		p.blend(x, y, c, a)
		return
	var cx: float = p.toX(x, y)
	var cy: float = p.toY(x, y)
	if not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			nat.fire_soft(p.C, p.w, p.h, p.ox, p.oy, cx, cy, r, int(c), a * p.fade)
			return
	var r2 := r * r
	var sy := int(floor(cy - r))
	var sy1 := int(ceil(cy + r))
	while sy <= sy1:
		var dy: float = sy + 0.5 - cy
		var s2 := r2 - dy * dy
		if s2 >= 0:
			var s := sqrt(s2)
			var sx := int(ceil(cx - s - 0.5))
			var sx1 := int(floor(cx + s - 0.5))
			while sx <= sx1:
				p.blend_px(sx, sy, c, a)
				sx += 1
		sy += 1

static func fire_puff(p, x: float, y: float, k: float, size: float, frac: float, H: Array, glowK := 0.18, tx := 0.0, ty := -1.0) -> void:
	var age := 1.0 - k
	var n := H.size()
	var heat := minf(0.999, M.pow(age, 0.62) + frac * 0.1)
	var idx := mini(n - 2, int(floor(heat * (n - 1))))
	var r: float = size * (0.55 + 0.45 * minf(1.0, age * 7.0)) * (1.0 - age * 0.55)
	var c: int = H[idx]
	if idx >= n - 2:
		soft(p, x, y, r, c, minf(1.0, k * 3.0) * 0.85)
		return
	solid(p, x, y, r, H[mini(n - 1, idx + 2)])
	if r > 1.6 and ty > -0.99:
		solid(p, x + tx * r * 1.5, y + ty * r * 1.5, r * 0.3, H[mini(n - 1, idx + 1)])
	solid(p, x - r * 0.16, y - r * 0.22, r * 0.78, c)
	if r > 1.6:
		solid(p, x + tx * r * 0.9, y + ty * r * 0.9, r * 0.42, c)
	if idx <= 3 and r > 1.8:
		solid(p, x - r * 0.28, y - r * 0.34, r * 0.36, H[maxi(0, idx - 1)])
	if idx < 6:
		p.glow(x, y, r * 2.4 + 2.0, c, glowK * k)

static func lick(p, x: float, y: float, k: float, s: float, H: Array) -> void:
	var r: float = s * (0.4 + 0.6 * k)
	solid(p, x, y, r + 0.6, H[5] if k > 0.5 else H[6])
	if k > 0.35:
		solid(p, x, y - 0.3, r * 0.6, H[2] if k > 0.7 else H[4])

static func ramp_at(r: Array, t: float) -> int:
	return r[mini(r.size() - 1, maxi(0, int(floor(t * r.size()))))]

static func smoke_puff(p, x: float, y: float, k: float, size: float, col := 0, big := false, aMul := 1.0) -> void:
	var age := 1.0 - k
	var r: float = size * (0.65 + minf(1.0, age * 2.5) * 0.45 + age * (0.5 if big else 0.4))
	var a: float = minf(1.0, age * 12.0) * minf(1.0, k * 2.4) * (0.7 if big else 0.58) * aMul
	var c: int = C.mix(col, ramp_at(SIM.SMOKE_RAMP, age), age) if col != 0 else ramp_at(SIM.SMOKE_RAMP, age * 1.05)
	soft(p, x, y, r, c, a * 0.45)
	soft(p, x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62)
	if age < 0.5:
		soft(p, x - r * 0.22, y - r * 0.3, r * 0.5, C.mix(c, C.WHITE, 0.12), a * 0.4 * (1.0 - age * 2.0))

static func ember(p, x: float, y: float, k: float, size: float, cols: Array, ph: float) -> void:
	if k < 0.25 and M.sin(ph) < 0:
		return
	var c: int = cols[0] if k > 0.6 else (cols[1] if k > 0.3 else cols[2])
	if size >= 2:
		var rim: int = cols[2] if k > 0.45 else cols[3]
		p.px(x - 1, y, rim)
		p.px(x + 1, y, rim)
		p.px(x, y - 1, rim)
		p.px(x, y + 1, rim)
		p.px(x, y, c)
		p.glow(x, y, 8, c, 0.4 * k)
		return
	p.px(x, y, c)
	if size > 1.4:
		p.px(x, y + 1, cols[3])
	p.glow(x, y, 3 + size, c, 0.35 * k)

static func spark(p, x: float, y: float, vx: float, vy: float, k: float, cols: Array) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp == 0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var len := minf(9.0, 1.0 + sp * 0.022)
	var head: int = cols[0] if k > 0.6 else (cols[1] if k > 0.3 else cols[2])
	p.line(x - ux * len, y - uy * len, x - ux * len * 0.4, y - uy * len * 0.4, head if k > 0.5 else cols[cols.size() - 1])
	p.line(x - ux * len * 0.45, y - uy * len * 0.45, x, y, head)
	p.glow(x, y, 3, head, 0.45 * k)

static func along(x: float, v: float, a: float, k: float, t: float) -> Array:
	if k <= 0:
		return [x + v * t + 0.5 * a * t * t, v + a * t]
	var e := M.exp(-k * t)
	var vt := a / k
	return [x + vt * t + ((v - vt) * (1.0 - e)) / k, vt + (v - vt) * e]

static func drift(x: float, y: float, vx: float, vy: float, t: float, ax: float, ay: float, kx: float, ky: float) -> Array:
	var X := along(x, vx, ax, kx, t)
	var Y := along(y, vy, ay, ky, t)
	return [X[0], Y[0], X[1], Y[1]]

static func spark_at(x: float, y: float, vx: float, vy: float, t: float, floor_y := 0.0, g := 427.0, k := 2.2) -> Array:
	var s := [x, y, vx, vy]
	var left := t
	for b in 3:
		var e := drift(s[0], s[1], s[2], s[3], left, 0.0, g, k, k)
		if e[1] < floor_y or s[1] >= floor_y:
			return e
		var lo := 0.0
		var hi := left
		for i in 16:
			var m := (lo + hi) / 2.0
			if drift(s[0], s[1], s[2], s[3], m, 0.0, g, k, k)[1] < floor_y:
				lo = m
			else:
				hi = m
		var c := drift(s[0], s[1], s[2], s[3], hi, 0.0, g, k, k)
		s = [c[0], floor_y - 0.25, c[2] * 0.7, -absf(c[3]) * 0.45]
		left -= hi
	var e := drift(s[0], s[1], s[2], s[3], left, 0.0, g, k, k)
	return e if e[1] >= floor_y else [e[0], floor_y - 0.25, e[2], 0.0]

static func floor_light(p, x: float, y: float, rx: float, ry: float, c, k: float) -> void:
	if k <= 0.004 or rx < 1 or ry < 0.5:
		return
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.explosions_pool(p.L, p.frame.light_x0, p.frame.light_x1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x, y, rx, ry, int(C.hex(c)), k, p.fade * p.lightK)
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	p.shade(x - rx, y - ry, x + rx, y + ry, func(px: float, py: float, o) -> void:
		var dx := (px - x) / rx
		var dy := (py - y) / ry
		var d := dx * dx + dy * dy
		if d >= 1:
			return
		var f := 1.0 - sqrt(d)
		o.l = c
		o.k = f * f * k)

static func sim_draw(p, ps, H: Array, layer: String) -> void:
	if ps._soa_active and not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		var nat = p._get_nat()
		var n_f: int = ps._n
		var hp := _pack_i32(H)
		var pf := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK])
		if layer != "front":
			ps.draw_native(p, "back", null, 2)
			if n_f > 0:
				var sp_b: int = nat.kfa_fire_sim_puffs(p.C, p.L, p.frame.light_x0, p.frame.light_x1, hp, ps._k, ps._x, ps._y, ps._life, ps._max, ps._sz, ps._sd, ps._delay, ps._flag, PackedInt32Array([n_f, p.w, p.h, p.ox, p.oy, 1, H.size()]), pf)
				_merge_ly(p, sp_b)
		if layer != "back":
			if n_f > 0:
				var sp_f: int = nat.kfa_fire_sim_puffs(p.C, p.L, p.frame.light_x0, p.frame.light_x1, hp, ps._k, ps._x, ps._y, ps._life, ps._max, ps._sz, ps._sd, ps._delay, ps._flag, PackedInt32Array([n_f, p.w, p.h, p.ox, p.oy, 0, H.size()]), pf)
				_merge_ly(p, sp_f)
			ps.draw_native(p, "front", null, 2)
		return
	var all: Array = ps.list
	var rest := []
	var fire := []
	for q in all:
		if q.k == SIM.P.FIRE:
			fire.append(q)
		else:
			rest.append(q)
	var puffs := func(back: bool) -> void:
		for q in fire:
			if q.delay > 0.0 or ((q.flag & SIM.PF.BACK) != 0) != back:
				continue
			fire_puff(p, q.x, q.y, q.life / q.max, q.size, fmod(q.seed, 1.0), H)
	ps.list = rest
	if layer != "front":
		ps.draw(p, "back")
		puffs.call(true)
	if layer != "back":
		puffs.call(false)
		ps.draw(p, "front")
	ps.list = all

static func burn(p, t: float, T: Array, o: Dictionary) -> Dictionary:
	var H: Array = o.H
	var D: float = o.D
	var NL: Callable = o.NL
	var S = o.S
	var HC: float = o.height
	var X: float = o.get("x", 0.0)
	var Y: float = o.get("y", 0.0)
	var W: float = o.get("spread", 6.0)
	var G: float = o.get("glow", 1.0)
	var N := func(rate: float, seed := 0, off := 0.0) -> float:
		return NL.call(t, rate, seed, off)
	var fla := func(tt: float) -> float:
		return 0.74 + 0.16 * NL.call(tt, 7.3, S + 1) + 0.1 * NL.call(tt, 19, S + 2)
	var fl: float = fla.call(t)
	var SMOKE := C.mix(C.hex("#5b5566"), H[6], 0.25)
	var EMB := [H[1], H[2], H[4], H[6]]
	var GLOW := C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
	var R = RNG.rng(S, 77)
	var count := func(rate: float) -> int:
		return int(M.jround(rate * D))
	var TT := []
	for idx in T.size():
		var row: Array = T[idx]
		var dx: float = row[0] + R.range(-0.3, 0.3)
		var hh: float = 2.0 + HC * row[2] * R.range(0.92, 1.08)
		var ww: float = row[3] * R.range(0.92, 1.08)
		TT.append({ dx = dx, y = row[1], h = hh, w = ww, back = row[4], env = row[2], n = (S * 7 + idx) * 13 })
	var lean := func(tt: float) -> float:
		return NL.call(tt, 0.67, S + 90) * o.get("lean", 0.1)
	var height := func(i: int, tt: float) -> float:
		var h: float = TT[i].h
		var n: float = TT[i].n
		var leap: float = maxf(0.0, NL.call(tt, 2.6, n + 70) - 0.55) * 1.4
		return (h + 0.25 * h * NL.call(tt, 3.3, n) + h * leap) * (0.9 + 0.1 * fla.call(tt))
	var sweep := func(i: int, tt: float, h: float) -> float:
		return NL.call(tt, 2.2, TT[i].n + 40) * (1.0 + h * 0.08) + lean.call(tt) * h * 0.9 - clampf(TT[i].dx * 0.3, -2.5, 2.5)
	var tip := func(i: int, tt: float) -> Array:
		var h: float = height.call(i, tt)
		return [X + TT[i].dx + sweep.call(i, tt, h) * 0.85, Y + TT[i].y - h * 0.88 + 3.0, h]
	var tongue_at := func(i: int) -> void:
		var tng: Dictionary = TT[i]
		var h: float = height.call(i, t)
		var layers = BACK_LAYERS if tng.back else (BIG_LAYERS if tng.w > 2.2 else LAYERS)
		flame_tongue(p, X + tng.dx, Y + tng.y, h, tng.w, sweep.call(i, t, h), N, tng.n, H, layers, 0.5, 1.1 + h * 0.04, t, D)

	var smoke_life: Array = o.get("smokeLife", [1.6, 2.6])
	var smoke_size: float = o.get("smokeSize", 3.0)
	var wind: float = o.get("wind", 3.0)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and TT.size() > 0:
		var nat = p._get_nat()
		if nat != null:
			var nT := TT.size()
			var tt_dx := PackedFloat64Array()
			var tt_y := PackedFloat64Array()
			var tt_h := PackedFloat64Array()
			var tt_w := PackedFloat64Array()
			var tt_env := PackedFloat64Array()
			var tt_back := PackedInt32Array()
			var tt_n := PackedInt32Array()
			tt_dx.resize(nT)
			tt_y.resize(nT)
			tt_h.resize(nT)
			tt_w.resize(nT)
			tt_env.resize(nT)
			tt_back.resize(nT)
			tt_n.resize(nT)
			for ti in nT:
				var td: Dictionary = TT[ti]
				tt_dx[ti] = float(td.dx)
				tt_y[ti] = float(td.y)
				tt_h[ti] = float(td.h)
				tt_w[ti] = float(td.w)
				tt_env[ti] = float(td.env)
				tt_back[ti] = int(td.back)
				tt_n[ti] = int(td.n)
			var n_smoke: int = count.call(o.get("smoke", 12))
			var n_puffs: int = nT * count.call(o.get("puffs", 8))
			var n_licks: int = nT * count.call(o.get("licks", 4))
			var n_embers: int = count.call(o.get("embers", 8))
			var puff_cap: int = maxi(16, n_puffs * 2)
			var puff_buf := PackedFloat64Array()
			puff_buf.resize(puff_cap * 5)
			var hp := _pack_i32(H)
			var lean_k: float = o.get("lean", 0.1)
			var pcnt: int = nat.kfa_fire_burn_phase1(p.C, hp, SIM.SMOKE_I32, tt_dx, tt_y, tt_h, tt_w, tt_env, tt_back, tt_n, puff_buf, PackedInt32Array([p.w, p.h, p.ox, p.oy, nT, int(S), n_smoke, n_puffs, puff_cap, int(SMOKE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, D, HC, X, Y, W, lean_k, float(smoke_life[0]), float(smoke_life[1]), smoke_size, wind]))
			if o.get("mid") != null:
				o.mid.call(fl)
			var glowR: float = o.get("glowR", 46.0)
			var sp_ly: int = nat.kfa_fire_burn_phase2(p.C, p.L, p.frame.light_x0, p.frame.light_x1, hp, tt_dx, tt_y, tt_h, tt_env, tt_n, puff_buf, PackedInt32Array([p.w, p.h, p.ox, p.oy, nT, int(S), n_licks, pcnt, n_embers, int(GLOW)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, D, HC, X, Y, W, lean_k, G, glowR, fl]))
			_merge_ly(p, sp_ly)
			return { tip = tip, fl = fl }
	var make_smoke := func(r, _j) -> Dictionary:
		var x0: float = r.range(-W, W) * 0.7
		var y0: float = -HC * 0.8 - r.range(0.0, 6.0)
		var vx0: float = r.range(-2.0, 2.0)
		var vy0: float = -r.range(10.0, 17.0)
		var life0: float = r.range(smoke_life[0], smoke_life[1])
		var s0: float = r.range(0.7, 1.1) * smoke_size
		return { x = x0, y = y0, vx = vx0, vy = vy0, life = life0, s = s0 }
	var draw_smoke := func(q: Dictionary, age: float, _i) -> void:
		var xy := drift(q.x, q.y, q.vx, q.vy, age, wind, -20.0, 1.6, 1.0)
		smoke_puff(p, X + xy[0] + NL.call(t - age, 0.8, S + 60) * (1.5 + 2.5 * age), Y + xy[1], 1.0 - age / q.life, q.s, SMOKE)
	looped(t, D, count.call(o.get("smoke", 12)), S + 300, make_smoke, draw_smoke)

	var puffs := []
	var puff_count: int = TT.size() * count.call(o.get("puffs", 8))
	var make_puff := func(r, j) -> Dictionary:
		var i: int = j % TT.size()
		var fire0: float = r.range(0.14, 0.3)
		var smokes: bool = r.chance(0.45)
		var sl0: float = r.range(0.8, 1.4)
		var ox0: float = r.range(-1.0, 1.0)
		var oy0: float = r.range(0.0, 4.0)
		var vx0: float = r.range(-4.0, 4.0)
		var vy0: float = -r.range(15.0, 30.0)
		var s0: float = r.range(0.8, 1.6) * (0.8 + 0.6 * TT[i].env)
		var f0: float = r.next()
		return { i = i, fire = fire0, smokes = smokes, sl = sl0, ox = ox0, oy = oy0, vx = vx0, vy = vy0, s = s0, f = f0, life = fire0 + (1.4 if smokes else 0.0) }
	var draw_puff := func(q: Dictionary, age: float, _i) -> void:
		var tp: Array = tip.call(q.i, t - age)
		var xy := drift(tp[0] + q.ox, tp[1] + q.oy, q.vx, q.vy, minf(age, q.fire), 0.0, -95.0, 5.0, 3.2)
		if age < q.fire:
			puffs.append([xy[0], xy[1], 1.0 - age / q.fire, q.s, q.f])
			return
		if age - q.fire > q.sl:
			return
		var sy := drift(xy[0], xy[1], xy[2] * 0.6, xy[3] * 0.6 - 6.0, age - q.fire, wind, -16.0, 1.6, 1.2)
		smoke_puff(p, sy[0], sy[1], 1.0 - (age - q.fire) / q.sl, q.s * 0.7, 0)
	looped(t, D, puff_count, S + 200, make_puff, draw_puff)

	for i in TT.size():
		if TT[i].back != 0:
			tongue_at.call(i)
	for i in TT.size():
		if TT[i].back == 0:
			tongue_at.call(i)
	if o.get("mid") != null:
		o.mid.call(fl)
	var make_lick := func(r, j) -> Dictionary:
		var i: int = j % TT.size()
		var vx0: float = r.range(-3.0, 3.0)
		var vy0: float = -r.range(12.0, 22.0)
		var s0: float = r.range(0.9, 1.6) * (0.8 + 0.5 * TT[i].env)
		return { i = i, vx = vx0, vy = vy0, s = s0, life = 0.26 }
	var draw_lick := func(q: Dictionary, age: float, _i) -> void:
		var tp: Array = tip.call(q.i, t - age)
		lick(p, tp[0] + q.vx * age, tp[1] - 2.0 + q.vy * age, 1.0 - age / q.life, q.s, H)
	looped(t, D, TT.size() * count.call(o.get("licks", 4)), S + 220, make_lick, draw_lick)

	for q in puffs:
		fire_puff(p, q[0], q[1], q[2], q[3], q[4], H)
	var make_ember := func(r, _j) -> Dictionary:
		var x0: float = r.range(-W, W)
		var y0: float = -r.range(HC * 0.3, HC * 0.8)
		var vx0: float = r.range(-15.0, 15.0)
		var vy0: float = -r.range(25.0, 60.0)
		var life0: float = r.range(1.1, 2.4)
		var s0: float = 2.0 if r.chance(0.15) else r.range(1.0, 1.6)
		var a0: float = r.range(0.0, 6.3)
		var b0: float = r.range(0.0, 6.3)
		return { x = x0, y = y0, vx = vx0, vy = vy0, life = life0, s = s0, a = a0, b = b0 }
	var draw_ember := func(q: Dictionary, age: float, _i) -> void:
		var xy := drift(q.x, q.y, q.vx, q.vy, age, 0.0, -30.0, 1.6, 1.6)
		ember(p, X + xy[0] + 7.0 * (M.sin(age * 2.3 + q.a) - M.sin(q.a)), Y + xy[1] + 2.0 * (M.sin(age * 3.0 + q.b) - M.sin(q.b)), 1.0 - age / q.life, q.s, EMB, age * 40.0 + q.a)
	looped(t, D, count.call(o.get("embers", 8)), S + 500, make_ember, draw_ember)

	if G > 0:
		var R1: float = o.get("glowR", 46.0)
		var lx: float = X + lean.call(t) * 12.0
		p.glow(lx, Y - HC * 0.35, R1 * 1.5, GLOW, 0.22 * fl * G)
		p.glow(lx, Y - HC * 0.75, R1, GLOW, 0.34 * fl * G)
		p.glow(X, Y - HC * 0.2, R1 * 0.32, H[2], 0.2 * fl * G)
		p.glow(X, Y - 2.0, 8.0, H[0], 0.14 * fl * G)
	return { tip = tip, fl = fl }
