const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const D := 3.0
const CLOSE := 1.18
const COVER := 1.35
const SMOULDER := 1.5
const POP := 1.8
const OPEN := 2.62
const SC := 90.0
const HALO := 24.0
const POOL := 48.0
const ASH := ["#a39cab", "#7b7484", "#5c5664", "#433e4b"]
const LAYERS := [[1.0, 1.0, 2], [0.76, 0.86, 4], [0.54, 0.68, 6], [0.3, 0.42, 8]]

const META := {
	name = "Burn away",
	desc = "The screen burns in from its edges behind a ragged ember line of licking flames, embers and smoke; then the black smoulders and burns open from the middle.",
	tags = ["transition", "screen", "burn", "fire", "embers", "smoke", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = D,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 3,
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
	},
}

static func in_field(seed: int) -> LIB.Field:
	return LIB.field(func(x: float, y: float) -> float:
		var ux: float = (x - W / 2.0) / (W / 2.0)
		var uy: float = (y - H / 2.0) / (H / 2.0)
		var m: float = M.pow(M.pow(ux, 4.0) + M.pow(uy, 4.0), 0.25)
		return (1.0 - m) * SC + 14.0 * M.fbm(x / 44.0, y / 44.0, seed, 3) + 2.4 * M.fbm(x / 7.0, y / 7.0, seed + 9, 2) + 7.0 * (0.5 - y / H))

static func out_field(seed: int) -> LIB.Field:
	var r := RNG.Rng.new(seed * 31 + 5)
	var ox: float = W / 2.0 + r.range(-26.0, 26.0)
	var oy: float = H / 2.0 + r.range(-14.0, 6.0)
	var sats := []
	for s in [-1.0, 1.0]:
		sats.append({ x = ox + s * r.range(70.0, 110.0), y = oy + r.range(-40.0, 40.0), d = r.range(30.0, 44.0) })
	var f := LIB.field(func(x: float, y: float) -> float:
		var dx: float = (x - ox) / (W / 2.0)
		var dy: float = (y - oy) / (H / 2.0)
		var v: float = sqrt(dx * dx + dy * dy) * SC
		for s in sats:
			var sx: float = (x - s.x) / (W / 2.0)
			var sy: float = (y - s.y) / (H / 2.0)
			v = minf(v, s.d + sqrt(sx * sx + sy * sy) * SC * 1.15)
		return v + 13.0 * M.fbm(x / 40.0, y / 40.0, seed + 21, 3) + 2.4 * M.fbm(x / 7.0, y / 7.0, seed + 33, 2))
	f.ox = ox
	f.oy = oy
	return f

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/transitions/burn-away.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

	const RATE_IN := [0.006, 0.0014, 0.0006, 0.0024, 0.0012, 0.0004]
	const RATE_OUT := [0.006, 0.0005, 0.0004, 0.0012, 0.0004, 0.0004]

	var PAL: Array
	var ink: int
	var char_col: int
	var scorch: int
	var warm: int
	var smoke_col: int
	var lit_col: int
	var dim_col: int
	var R
	var seed: int
	var a: LIB.Field
	var b: LIB.Field
	var heat := PackedFloat32Array()
	var ph := PackedInt32Array()
	var fleck := PackedFloat32Array()
	var jit := PackedFloat32Array()
	var vein := PackedFloat32Array()
	var fl := PackedFloat32Array()
	var hvarr := PackedFloat32Array()
	var tw := PackedInt32Array()
	var ps
	var ash
	var lights
	var line := []
	var t := 0.0
	var pin := 0
	var pout := 0
	var closed := false
	var popped := false
	var end: float = SELF.D - 0.05

	var _fd: LIB.Field
	var _f := PackedFloat32Array()
	var _g := PackedFloat32Array()
	var _k := 0.0
	var _inphase := false
	var _sr := 0.0
	var _sk := 0.0
	var _fade := 1.0
	var _p
	var _pal_i32 := PackedInt32Array()
	var _line_buf := PackedInt32Array()
	var _shed_i := PackedInt32Array()
	var _shed_f := PackedFloat64Array()
	var _shed_st := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var _shed_pf := PackedFloat64Array([0.0, 0.0, 0.0])

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 9)
		ink = C.hex(o.color)
		R = RNG.Rng.new(o.seed)
		seed = o.seed * 13
		char_col = C.mix(ink, PAL[0], 0.45)
		scorch = C.mix(ink, C.hex("#3a2216"), 0.6)
		warm = C.mix(PAL[4], PAL[5], 0.4)
		smoke_col = C.mix(C.hex("#8a7276"), PAL[2], 0.2)
		a = SELF.in_field(seed)
		b = SELF.out_field(seed + 1)
		var n: int = LIB.W * LIB.H
		heat.resize(n)
		ph.resize(n)
		fleck.resize(n)
		jit.resize(n)
		vein.resize(n)
		for i in n:
			var x: int = i % LIB.W
			var y: int = int(floor(float(i) / float(LIB.W)))
			heat[i] = 0.5 + 0.5 * M.noise2(x / 13.0, y / 13.0, seed + 41)
			ph[i] = mini(63, int(floor((0.5 + 0.5 * M.noise2(x / 23.0, y / 23.0, seed + 43)) * 64.0)))
			fleck[i] = (9.0 + 22.0 * RNG.rand(x, y, seed + 47)) if RNG.rand(x, y, seed + 45) < 0.04 else 0.0
			jit[i] = (RNG.rand(x, y, seed + 49) - 0.5) * 1.5
			var rx: float = x * 0.8 + y * 0.6
			var ry: float = y * 0.8 - x * 0.6
			vein[i] = minf(absf(M.noise2(rx / 11.0, ry / 9.0, seed + 61)), absf(M.noise2(ry / 5.5, rx / 5.0, seed + 63)) * 1.5)
		fl.resize(64)
		hvarr.resize(64)
		tw.resize(64)
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[4], PAL[2]] })
		ash = SIM.Particles.new({ rng = R, sparks = SELF.ASH })
		lights = SIM.Lights.new()
		lit_col = C.mix(C.hex("#8a7276"), PAL[3], 0.25)
		dim_col = C.hex(SIM.SMOKE_RAMP[3])
		_pal_i32.resize(9)
		for pi_i in 9:
			_pal_i32[pi_i] = int(PAL[pi_i])
		_line_buf.resize(57600)
		_shed_i.resize(4096 * 2)
		_shed_f.resize(4096 * 8)

	func k_in(tt: float) -> float:
		return a.lo - 8.0 + (a.hi - a.lo + 8.0) * M.pow(maxf(0.0, tt) / SELF.CLOSE, 1.25)

	func k_out(tt: float) -> float:
		if tt < SELF.POP:
			return b.lo - 24.0 + 24.0 * M.ease("inQuad", M.clamp((tt - SELF.SMOULDER) / (SELF.POP - SELF.SMOULDER)))
		return b.lo + (b.hi - b.lo + 16.0) * M.ease("outQuad", M.clamp((tt - SELF.POP) / (SELF.OPEN - SELF.POP)))

	func _shed(i: int, in_a: bool) -> void:
		var rate: Array = RATE_IN if in_a else RATE_OUT
		var x: float = (i % LIB.W) + 0.5
		var y: float = int(floor(float(i) / float(LIB.W))) + 0.5
		var endl: float = SELF.POP + 0.1 if in_a else SELF.D - 0.05
		var r: float = R.next()
		r -= rate[0]
		if r < 0.0:
			var life: float = LIB.life_left(R.range(0.18, 0.4), t, endl)
			if life > 0.08:
				var vx: float = R.range(-8.0, 8.0)
				var vy: float = -R.range(25.0, 50.0)
				ps.spawn(SIM.P.FIRE, x, y - 3.0, vx, vy, life, 0, R.range(0.8, 1.7))
			return
		r -= rate[1]
		if r < 0.0:
			var life: float = LIB.life_left(R.range(0.6, 1.3) if in_a else R.range(0.5, 1.0), t, endl)
			if life > 0.2:
				var vx: float = R.range(-30.0, 30.0)
				var vy: float = -R.range(40.0, 100.0)
				var sz: int = 2 if R.chance(0.25) else 1
				ps.spawn(SIM.P.EMBER, x, y - 2.0, vx, vy, life, 0, sz)
			return
		r -= rate[2] + rate[3] * heat[i] * heat[i]
		if r < 0.0:
			var nn: int = R.int_r(4, 6)
			var vx0: float = R.range(-6.0, 6.0)
			var fd: LIB.Field = a if in_a else b
			var up: bool = fd.ny[i] < -0.25
			for j in nn:
				var life: float = LIB.life_left(R.range(0.8, 1.3) if up else R.range(0.35, 0.65), t + j * 0.05, endl)
				if life > 0.4:
					var px: float = x + R.range(-3.5, 3.5)
					var vx: float = vx0 + R.range(-3.0, 3.0)
					var vy: float = -R.range(18.0, 34.0)
					var sz: float = R.range(2.8, 4.8)
					ps.spawn(SIM.P.SMOKE, px, y - 4.0 - j * 1.2, vx, vy, life, smoke_col, sz, j * 0.05)
			return
		r -= rate[4]
		if r < 0.0:
			var life: float = LIB.life_left(R.range(0.9, 1.6), t, endl)
			if life > 0.3:
				var vx: float = R.range(-18.0, 18.0)
				var vy: float = -R.range(25.0, 60.0)
				ash.spawn(SIM.P.EMBER, x, y - 2.0, vx, vy, life)
			return
		r -= rate[5]
		if r < 0.0:
			var rr: float = R.range(20.0, 32.0)
			var kk: float = R.range(0.14, 0.26)
			var life: float = R.range(0.18, 0.4)
			lights.add(x, y - 4.0, rr, warm, kk, life)

	func _shed_native(fd: LIB.Field, p_idx: int, k: float, in_a: bool) -> int:
		var nat = M._get_nat()
		if nat == null:
			while p_idx < fd.order.size() and fd.f[fd.order[p_idx]] <= k:
				_shed(fd.order[p_idx], in_a)
				p_idx += 1
			return p_idx
		var n_ord := fd.order.size()
		var endl: float = SELF.POP + 0.1 if in_a else SELF.D - 0.05
		while p_idx < n_ord and fd.f[fd.order[p_idx]] <= k:
			_shed_st[0] = p_idx
			_shed_st[1] = n_ord
			var rs: int = R.s
			_shed_st[2] = rs - 4294967296 if rs >= 2147483648 else rs
			_shed_st[3] = 1 if in_a else 0
			_shed_st[4] = 0
			_shed_st[5] = 4096
			_shed_pf[0] = k
			_shed_pf[1] = t
			_shed_pf[2] = endl
			nat.transitions_burn_away_shed(fd.order, fd.f, fd.ny, heat, _shed_i, _shed_f, _shed_st, _shed_pf)
			p_idx = _shed_st[0]
			R.s = int(_shed_st[2]) & 4294967295
			var cnt := _shed_st[4]
			for ei in cnt:
				var kind := _shed_i[ei * 2]
				var fb := ei * 8
				if kind == 0:
					ps.spawn_raw(SIM.P.FIRE, _shed_f[fb], _shed_f[fb + 1], _shed_f[fb + 2], _shed_f[fb + 3], _shed_f[fb + 4], 0, _shed_f[fb + 5], 0.0, 0, _shed_f[fb + 7])
				elif kind == 1:
					ps.spawn_raw(SIM.P.EMBER, _shed_f[fb], _shed_f[fb + 1], _shed_f[fb + 2], _shed_f[fb + 3], _shed_f[fb + 4], 0, _shed_f[fb + 5], 0.0, 0, _shed_f[fb + 7])
				elif kind == 2:
					ps.spawn_raw(SIM.P.SMOKE, _shed_f[fb], _shed_f[fb + 1], _shed_f[fb + 2], _shed_f[fb + 3], _shed_f[fb + 4], smoke_col, _shed_f[fb + 5], _shed_f[fb + 6], 0, _shed_f[fb + 7])
				elif kind == 3:
					ash.spawn_raw(SIM.P.EMBER, _shed_f[fb], _shed_f[fb + 1], _shed_f[fb + 2], _shed_f[fb + 3], _shed_f[fb + 4], C.WHITE, 1.0, 0.0, 0, _shed_f[fb + 7])
				else:
					lights.add(_shed_f[fb], _shed_f[fb + 1], _shed_f[fb + 2], warm, _shed_f[fb + 7], _shed_f[fb + 4])
		return p_idx

	func update(dt: float) -> void:
		t += dt
		if t < SELF.COVER:
			var k := k_in(t)
			pin = _shed_native(a, pin, k, true)
			if not closed and t >= SELF.CLOSE:
				closed = true
				var i: int = a.order[a.order.size() - 1]
				var x: int = i % LIB.W
				var y: int = int(floor(float(i) / float(LIB.W)))
				lights.add(x, y, 64, warm, 0.5, 0.4)
				for j in 12:
					var ex: float = x + R.range(-6.0, 6.0)
					var ey: float = y + R.range(-3.0, 3.0)
					var vx: float = R.range(-50.0, 50.0)
					var vy: float = -R.range(40.0, 120.0)
					var life: float = R.range(0.5, 0.75)
					var sz: int = 2 if R.chance(0.3) else 1
					ps.spawn(SIM.P.EMBER, ex, ey, vx, vy, life, 0, sz)
				for j in 5:
					var ex: float = x + R.range(-8.0, 8.0)
					var ey: float = y + R.range(-4.0, 2.0)
					var vx: float = R.range(-10.0, 10.0)
					var vy: float = -R.range(12.0, 28.0)
					var life: float = R.range(1.1, 1.6)
					var sz: float = R.range(3.5, 5.5)
					var delay: float = R.range(0.0, 0.15)
					ps.spawn(SIM.P.SMOKE, ex, ey, vx, vy, life, smoke_col, sz, delay)
		if t >= SELF.SMOULDER and t < SELF.POP and R.chance(0.1):
			var i: int = b.order[R.int_r(0, 400)]
			var x: float = (i % LIB.W) + 0.5
			var y: float = int(floor(float(i) / float(LIB.W))) + 0.5
			if R.chance(0.6):
				var life: float = LIB.life_left(R.range(0.9, 1.4), t, SELF.D - 0.05)
				var vx: float = R.range(-4.0, 4.0)
				var vy: float = -R.range(8.0, 16.0)
				var sz: float = R.range(2.0, 3.5)
				ps.spawn(SIM.P.SMOKE, x, y, vx, vy, life, smoke_col, sz)
			else:
				var vx: float = R.range(-12.0, 12.0)
				var vy: float = -R.range(15.0, 40.0)
				ps.spawn(SIM.P.EMBER, x, y, vx, vy, R.range(0.4, 0.8))
		if not popped and t >= SELF.POP:
			popped = true
			lights.add(b.ox, b.oy, 90, warm, 0.6, 0.45)
			lights.add(b.ox, b.oy, 34, PAL[7], 0.7, 0.12)
			for j in 12:
				var an: float = R.range(0.0, M.TAU)
				var sp: float = R.range(50.0, 150.0)
				var life: float = R.range(0.4, 0.9)
				var sz: int = 2 if R.chance(0.3) else 1
				ps.spawn(SIM.P.EMBER, b.ox + M.cos(an) * 3.0, b.oy + M.sin(an) * 2.0, M.cos(an) * sp, M.sin(an) * sp * 0.7 - 40.0, life, 0, sz)
			for j in 10:
				var an: float = R.range(0.0, M.TAU)
				var sp: float = R.range(120.0, 260.0)
				ps.spawn(SIM.P.SPARK, b.ox, b.oy, M.cos(an) * sp, M.sin(an) * sp - 50.0, R.range(0.15, 0.35))
		if t >= SELF.POP and t < SELF.OPEN + 0.2:
			var k := k_out(t)
			pout = _shed_native(b, pout, k, false)
		ps.update(dt)
		ash.update(dt)
		lights.update(dt)

	func _tongue(p, x: float, y: float, h: float, w: float, sway: float, tt: float, nn: int) -> void:
		if not p._clipped and (not (p is LIB.Clipped) or p.exact) and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var pal_i := PackedInt32Array()
				pal_i.resize(PAL.size())
				for pi_i in PAL.size():
					pal_i[pi_i] = int(PAL[pi_i])
				nat.transitions_burn_away_tongue(p.C, pal_i, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, x, y, h, w, sway, tt, nn)
				return
		for layer in SELF.LAYERS:
			var lw: float = layer[0]
			var lh: float = layer[1]
			var ri: int = layer[2]
			var ht: float = h * lh
			var col: int = PAL[ri]
			var r := 0.0
			while r <= ht:
				var u: float = r / maxf(1.0, ht)
				var half: float = w * lw * M.pow(1.0 - u, 0.85) * minf(1.0, (r + 1.5) / 3.5) + M.noise(tt * 9.0 + r * 0.45, nn) * 0.5
				if half >= 0.3:
					var cx: float = x + sway * u * u * lh + M.noise(tt * 4.0 + r * 0.2, nn + 7) * u * 1.1
					for cxp in range(int(M.jround(cx - half)), int(M.jround(cx + half)) + 1):
						p.px(cxp, int(M.jround(y - r)), col)
				r += 1.0

	func _shade_at(i: int, px) -> void:
		var e: float = (_k - _f[i]) if _inphase else (_f[i] - _k)
		var s: float = e * _g[i]
		px.at(i)
		if e < 0.0:
			if _inphase and s > -2.5:
				px.blend(scorch, 0.5 * (1.0 + s / 2.5))
			var u: float = maxf(0.0, 1.0 + e / SELF.HALO)
			var v: float = 1.0 + e / SELF.POOL
			px.add(warm, (0.3 * u * u + 0.12 * v * v) * fl[ph[i]])
			return
		var hv: float = M.clamp(heat[i] + hvarr[ph[i]])
		var th: float = 0.6 + 0.6 * hv
		var uu: float = s / th
		if uu < 6.4:
			if uu < 0.9:
				line.append(i)
			var col: int
			if uu < 0.9:
				col = PAL[8] if hv > 0.6 else PAL[7]
			elif uu < 1.7:
				col = PAL[6]
			elif uu < 2.4:
				col = PAL[5]
			elif uu < 3.1:
				col = PAL[4]
			elif uu < 3.8:
				col = PAL[3]
			elif uu < 4.6:
				col = PAL[2]
			elif uu < 5.5:
				col = PAL[1]
			else:
				col = PAL[0]
			px.put(col)
			if uu < 4.6:
				px.add(warm, 0.45 * (1.0 - uu / 4.6) * (0.7 + 0.3 * hv))
			return
		if _sk > 0.0 and _f[i] < b.lo + _sr:
			var hm: float = (1.0 - (_f[i] - b.lo) / _sr) * _sk * (0.7 + 0.6 * hv)
			if vein[i] < 0.04 + 0.08 * hm:
				var col2: int
				if hm > 0.95:
					col2 = PAL[6]
				elif hm > 0.75:
					col2 = PAL[5]
				elif hm > 0.55:
					col2 = PAL[4]
				elif hm > 0.38:
					col2 = PAL[3]
				elif hm > 0.22:
					col2 = PAL[2]
				else:
					col2 = PAL[1]
				px.put(col2)
				px.add(warm, 0.4 * hm)
				return
			px.add(warm, 0.2 * hm * hm)
		var l: float = fleck[i] * (0.8 + 0.4 * hv)
		if l > 0.0 and s < l:
			var vv: float = (s - 6.4 * th) / maxf(1.0, l - 6.4 * th)
			if vv < 1.0 and tw[(ph[i] * 5) & 63] != 0 and not (_fade < 1.0 and _fade <= jit[i] / 1.5 + 0.5):
				var col3: int
				if vv < 0.3:
					col3 = PAL[4]
				elif vv < 0.55:
					col3 = PAL[3]
				elif vv < 0.8:
					col3 = PAL[2]
				else:
					col3 = PAL[1]
				px.put(col3)
				px.add(warm, 0.3 * (1.0 - vv))
				return
		if e < 22.0:
			px.add(warm, 0.2 * M.pow(1.0 - e / 22.0, 2.0))
		px.put(char_col if uu - 6.4 < 1.6 * th + jit[i] else ink)

	func draw_smoke(p, p0) -> void:
		var inphase: bool = t < SELF.COVER
		var opening: bool = t >= SELF.SMOULDER and t < SELF.OPEN + 0.25
		var k: float = k_in(t) if inphase else k_out(t)
		var ff: PackedFloat32Array = a.f if inphase else b.f
		if ps._soa_active and p.exact and not p0._clipped and p0.sn == 0.0 and p0.cs == 1.0:
			var nat_sm = p0._get_nat()
			if nat_sm != null:
				if ps._n > 0:
					nat_sm.transitions_burn_away_smoke(p0.C, ps._k, ps._x, ps._y, ps._life, ps._max, ps._sz, ps._delay, ff, PackedInt32Array([ps._n, p0.w, p0.h, p0.ox, p0.oy, 1 if inphase else 0, 1 if opening else 0, dim_col, lit_col, int(SIM.SMOKE_RAMP[2]), C.WHITE]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, k]))
				return
		for q in ps.list:
			if q.k != SIM.P.SMOKE or q.delay > 0.0:
				continue
			var kk: float = q.life / q.max
			var age: float = 1.0 - kk
			var r: float = q.size * (0.65 + minf(1.0, age * 2.5) * 0.45 + age * 0.4)
			var i: int = clampi(int(floor(q.y)), 0, LIB.H - 1) * LIB.W + clampi(int(floor(q.x)), 0, LIB.W - 1)
			var e: float
			if inphase or opening:
				e = (k - ff[i]) if inphase else (ff[i] - k)
			else:
				e = 99.0
			var lit: float = M.clamp(1.0 - absf(e) / 30.0)
			var al: float = minf(1.0, age * 12.0) * minf(1.0, kk * 2.4) * 0.58 * ((0.05 + 0.95 * lit) if e > 0.0 else (1.0 if inphase else 0.2 + 0.8 * lit))
			if al < 0.04:
				continue
			var col: int = C.mix(C.mix(dim_col, lit_col, lit), SIM.SMOKE_RAMP[2], age * 0.5)
			var d = p0 if (q.x - r > 0.0 and q.y - r > 0.0 and q.x + r < LIB.W - 1 and q.y + r < LIB.H - 1) else p
			d.disc(q.x, q.y, r, col, al * 0.45)
			d.disc(q.x + r * 0.05, q.y + r * 0.06, r * 0.74, col, al * 0.62)
			if age < 0.5:
				d.disc(q.x - r * 0.22, q.y - r * 0.3, r * 0.5, C.mix(col, C.WHITE, 0.15), al * 0.4 * (1.0 - age * 2.0))

	func draw(p0, tt: float, o: Dictionary) -> void:
		var p = LIB.clip_to(p0)
		line.clear()
		if t >= SELF.COVER and t < SELF.SMOULDER:
			LIB.rect(p0, 0, 0, LIB.W, LIB.H, ink)
		elif t < SELF.OPEN + 0.25:
			_inphase = t < SELF.COVER
			_k = k_in(t) if _inphase else k_out(t)
			_fd = a if _inphase else b
			_f = _fd.f
			_g = _fd.g
			_fade = 1.0 - M.smooth(SELF.COVER - 0.15, SELF.COVER, t) if _inphase else 1.0
			for j in 64:
				var q: float = j / 63.0
				fl[j] = 0.75 + 0.25 * M.sin(t * 7.0 + q * 9.0)
				hvarr[j] = 0.3 * M.sin(t * 5.5 + q * 11.0)
				tw[j] = 1 if M.sin(t * 13.0 + q * 40.0) > -0.5 else 0
			var px := LIB.pixels(p0)
			var ord: PackedInt32Array = _fd.order
			var total := ord.size()
			var su: float = M.clamp((t - SELF.SMOULDER) / (SELF.POP - SELF.SMOULDER))
			_sr = 5.0 + 17.0 * su
			if _inphase or t < SELF.SMOULDER:
				_sk = 0.0
			elif t < SELF.POP:
				_sk = 0.3 + 0.7 * su
			else:
				_sk = 1.0 - (t - SELF.POP) / 0.3
			_p = p
			var lo: int = _fd.below(_k - (33.0 if _inphase else SELF.POOL))
			var hi: int = _fd.below(maxf(_k + (SELF.POOL if _inphase else 33.0), (b.lo + _sr) if _sk > 0.0 else -1e9))
			var c0: int
			var c1: int
			var a0: int
			var a1: int
			if _inphase:
				c0 = 0
				c1 = lo
				a0 = lo
				a1 = hi
			else:
				c0 = hi
				c1 = total
				a0 = lo
				a1 = hi
			var exact_fs: bool = p.exact and p0.fade >= 1.0
			if exact_fs:
				var Cbuf: PackedInt32Array = p0.C
				var Lbuf: PackedInt32Array = p0.L
				var lx0: PackedInt32Array = p0.frame.light_x0
				var lx1: PackedInt32Array = p0.frame.light_x1
				var lk: float = p0.lightK
				var wr: float = float(warm & 255)
				var wg: float = float((warm >> 8) & 255)
				var wb: float = float((warm >> 16) & 255)
				var sc_rgb: int = scorch & 0xFFFFFF
				var scr: float = float((scorch >> 16) & 255)
				var scg: float = float((scorch >> 8) & 255)
				var scb: float = float(scorch & 255)
				var pal0: int = PAL[0]
				var pal1: int = PAL[1]
				var pal2: int = PAL[2]
				var pal3: int = PAL[3]
				var pal4: int = PAL[4]
				var pal5: int = PAL[5]
				var pal6: int = PAL[6]
				var pal7: int = PAL[7]
				var pal8: int = PAL[8]
				var ff: PackedFloat32Array = _f
				var gg: PackedFloat32Array = _g
				var kv: float = _k
				var inph: bool = _inphase
				var skv: float = _sk
				var srv: float = _sr
				var blo: float = b.lo
				var fadev: float = _fade
				var any_lit := false
				var nat_ba = p0._get_nat() if not p0._clipped else null
				var j_start: int = a0
				var used_nat_tongues := false
				if nat_ba != null:
					if c1 > c0:
						var pi_cv := PackedInt32Array([c0, c1, 1 if inph else 0, ink, char_col, scorch, warm])
						var pf_cv := PackedFloat64Array([kv, skv, srv, blo, fadev, lk])
						if nat_ba.transitions_burn_away_covered(Cbuf, Lbuf, lx0, lx1, ord, ff, gg, heat, ph, fleck, jit, vein, fl, hvarr, tw, _pal_i32, pi_cv, pf_cv) != 0:
							any_lit = true
					var pi_ba := PackedInt32Array([a0, a1, 1 if inph else 0, ink, char_col, scorch, warm])
					var pf_ba := PackedFloat64Array([kv, skv, srv, blo, fadev, lk])
					var res_ba: int = nat_ba.transitions_burn_away_fs(Cbuf, Lbuf, lx0, lx1, ord, ff, gg, heat, ph, fleck, jit, vein, fl, hvarr, tw, _pal_i32, _line_buf, pi_ba, pf_ba)
					var lc_ba := res_ba & 1048575
					if (res_ba >> 20) != 0:
						any_lit = true
					if lc_ba > 0:
						nat_ba.transitions_burn_away_tongues(Cbuf, _line_buf, _fd.ny, heat, _pal_i32, PackedInt32Array([lc_ba, p0.w, p0.h, p0.ox, p0.oy, 1 if inph else 0, seed]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, t, _fade]))
					used_nat_tongues = true
					j_start = a1
				else:
					for j in range(c0, c1):
						var i: int = ord[j]
						if fleck[i] != 0.0:
							_shade_at(i, px)
						else:
							Cbuf[i] = ink
				for j in range(j_start, a1):
					var i: int = ord[j]
					var e: float = (kv - ff[i]) if inph else (ff[i] - kv)
					var s: float = e * gg[i]
					if e < 0.0:
						if inph and s > -2.5:
							var aa: float = 0.5 * (1.0 + s / 2.5)
							if aa > 0.004:
								var dd: int = Cbuf[i]
								if dd == 0:
									Cbuf[i] = ((int(aa * 255.0) & 255) << 24) | sc_rgb
								else:
									var da: float = float((dd >> 24) & 255) / 255.0
									var oa: float = aa + da * (1.0 - aa)
									var kb: float = aa / oa
									var ik: float = 1.0 - kb
									var cb: int = int(scr * kb + float((dd >> 16) & 255) * ik) & 255
									var cg: int = int(scg * kb + float((dd >> 8) & 255) * ik) & 255
									var cr: int = int(scb * kb + float(dd & 255) * ik) & 255
									Cbuf[i] = ((int(oa * 255.0) & 255) << 24) | (cb << 16) | (cg << 8) | cr
						var u: float = maxf(0.0, 1.0 + e / SELF.HALO)
						var v: float = 1.0 + e / SELF.POOL
						var k2: float = (0.3 * u * u + 0.12 * v * v) * fl[ph[i]] * lk
						if k2 > 0.004:
							var dl: int = Lbuf[i]
							var lr: int = int(minf(255.0, float(dl & 255) + wr * k2))
							var lg: int = int(minf(255.0, float((dl >> 8) & 255) + wg * k2))
							var lb: int = int(minf(255.0, float((dl >> 16) & 255) + wb * k2))
							Lbuf[i] = (255 << 24) | (lb << 16) | (lg << 8) | lr
							var ry_i: int = i / 320
							lx0[ry_i] = 0
							lx1[ry_i] = 319
							any_lit = true
						continue
					var hv: float = clampf(heat[i] + hvarr[ph[i]], 0.0, 1.0)
					var th: float = 0.6 + 0.6 * hv
					var uu: float = s / th
					if uu < 6.4:
						if uu < 0.9:
							line.append(i)
							Cbuf[i] = pal8 if hv > 0.6 else pal7
						elif uu < 1.7:
							Cbuf[i] = pal6
						elif uu < 2.4:
							Cbuf[i] = pal5
						elif uu < 3.1:
							Cbuf[i] = pal4
						elif uu < 3.8:
							Cbuf[i] = pal3
						elif uu < 4.6:
							Cbuf[i] = pal2
						elif uu < 5.5:
							Cbuf[i] = pal1
						else:
							Cbuf[i] = pal0
						if uu < 4.6:
							var k3: float = 0.45 * (1.0 - uu / 4.6) * (0.7 + 0.3 * hv) * lk
							if k3 > 0.004:
								var dl3: int = Lbuf[i]
								var lr3: int = int(minf(255.0, float(dl3 & 255) + wr * k3))
								var lg3: int = int(minf(255.0, float((dl3 >> 8) & 255) + wg * k3))
								var lb3: int = int(minf(255.0, float((dl3 >> 16) & 255) + wb * k3))
								Lbuf[i] = (255 << 24) | (lb3 << 16) | (lg3 << 8) | lr3
								var ry_i3: int = i / 320
								lx0[ry_i3] = 0
								lx1[ry_i3] = 319
								any_lit = true
						continue
					if skv > 0.0 and ff[i] < blo + srv:
						var hm: float = (1.0 - (ff[i] - blo) / srv) * skv * (0.7 + 0.6 * hv)
						if vein[i] < 0.04 + 0.08 * hm:
							Cbuf[i] = pal6 if hm > 0.95 else (pal5 if hm > 0.75 else (pal4 if hm > 0.55 else (pal3 if hm > 0.38 else (pal2 if hm > 0.22 else pal1))))
							var k4: float = 0.4 * hm * lk
							if k4 > 0.004:
								var dl4: int = Lbuf[i]
								var lr4: int = int(minf(255.0, float(dl4 & 255) + wr * k4))
								var lg4: int = int(minf(255.0, float((dl4 >> 8) & 255) + wg * k4))
								var lb4: int = int(minf(255.0, float((dl4 >> 16) & 255) + wb * k4))
								Lbuf[i] = (255 << 24) | (lb4 << 16) | (lg4 << 8) | lr4
								var ry_i4: int = i / 320
								lx0[ry_i4] = 0
								lx1[ry_i4] = 319
								any_lit = true
							continue
						var k5: float = 0.2 * hm * hm * lk
						if k5 > 0.004:
							var dl5: int = Lbuf[i]
							var lr5: int = int(minf(255.0, float(dl5 & 255) + wr * k5))
							var lg5: int = int(minf(255.0, float((dl5 >> 8) & 255) + wg * k5))
							var lb5: int = int(minf(255.0, float((dl5 >> 16) & 255) + wb * k5))
							Lbuf[i] = (255 << 24) | (lb5 << 16) | (lg5 << 8) | lr5
							var ry_i5: int = i / 320
							lx0[ry_i5] = 0
							lx1[ry_i5] = 319
							any_lit = true
					var l: float = fleck[i] * (0.8 + 0.4 * hv)
					if l > 0.0 and s < l:
						var vv: float = (s - 6.4 * th) / maxf(1.0, l - 6.4 * th)
						if vv < 1.0 and tw[(ph[i] * 5) & 63] != 0 and not (fadev < 1.0 and fadev <= jit[i] / 1.5 + 0.5):
							Cbuf[i] = pal4 if vv < 0.3 else (pal3 if vv < 0.55 else (pal2 if vv < 0.8 else pal1))
							var k6: float = 0.3 * (1.0 - vv) * lk
							if k6 > 0.004:
								var dl6: int = Lbuf[i]
								var lr6: int = int(minf(255.0, float(dl6 & 255) + wr * k6))
								var lg6: int = int(minf(255.0, float((dl6 >> 8) & 255) + wg * k6))
								var lb6: int = int(minf(255.0, float((dl6 >> 16) & 255) + wb * k6))
								Lbuf[i] = (255 << 24) | (lb6 << 16) | (lg6 << 8) | lr6
								var ry_i6: int = i / 320
								lx0[ry_i6] = 0
								lx1[ry_i6] = 319
								any_lit = true
							continue
					if e < 22.0:
						var e22: float = 1.0 - e / 22.0
						var k7: float = 0.2 * e22 * e22 * lk
						if k7 > 0.004:
							var dl7: int = Lbuf[i]
							var lr7: int = int(minf(255.0, float(dl7 & 255) + wr * k7))
							var lg7: int = int(minf(255.0, float((dl7 >> 8) & 255) + wg * k7))
							var lb7: int = int(minf(255.0, float((dl7 >> 16) & 255) + wb * k7))
							Lbuf[i] = (255 << 24) | (lb7 << 16) | (lg7 << 8) | lr7
							var ry_i7: int = i / 320
							lx0[ry_i7] = 0
							lx1[ry_i7] = 319
							any_lit = true
					Cbuf[i] = char_col if uu - 6.4 < 1.6 * th + jit[i] else ink
				if any_lit:
					p0.frame.light_y0 = 0
					p0.frame.light_y1 = 179
					p0.frame.has_light = true
				if not used_nat_tongues:
					for i in line:
						var x: int = i % LIB.W
						var y: int = int(floor(float(i) / float(LIB.W)))
						var dn: float = (-_fd.ny[i]) if _inphase else _fd.ny[i]
						var h0: float = RNG.rand(x, y >> 3, seed + 51)
						if h0 > 0.12 + 0.6 * maxf(0.0, dn):
							continue
						var nn: int = (x * 7 + (y >> 4) * 131) % 977
						var hv: float = heat[i]
						var leap: float = 1.0 + maxf(0.0, M.noise(t * 2.6 + nn * 3.1, nn + 70) - 0.5) * 1.8
						var h: float = (5.0 + 7.0 * RNG.rand(x, 1, seed + 53)) * (0.6 + 0.4 * M.noise(t * 3.3 + nn * 1.7, nn)) * (0.6 + 0.6 * hv) * leap * _fade * ((0.65 + 0.5 * dn) if dn > 0.0 else 0.5)
						if h >= 1.5:
							_tongue(p, x + 0.5, y + 1, h, (1.1 + 0.7 * hv) * (0.8 + h / 16.0), M.noise(t * 2.2 + nn, nn + 40) * 1.5, t, nn)
			else:
				for j in range(c0, c1):
					var i: int = ord[j]
					if fleck[i] != 0.0:
						_shade_at(i, px)
					else:
						px.at(i)
						px.put(ink)
				for j in range(a0, a1):
					_shade_at(ord[j], px)
				for i in line:
					var x: int = i % LIB.W
					var y: int = int(floor(float(i) / float(LIB.W)))
					var dn: float = (-_fd.ny[i]) if _inphase else _fd.ny[i]
					var h0: float = RNG.rand(x, y >> 3, seed + 51)
					if h0 > 0.12 + 0.6 * maxf(0.0, dn):
						continue
					var nn: int = (x * 7 + (y >> 4) * 131) % 977
					var hv: float = heat[i]
					var leap: float = 1.0 + maxf(0.0, M.noise(t * 2.6 + nn * 3.1, nn + 70) - 0.5) * 1.8
					var h: float = (5.0 + 7.0 * RNG.rand(x, 1, seed + 53)) * (0.6 + 0.4 * M.noise(t * 3.3 + nn * 1.7, nn)) * (0.6 + 0.6 * hv) * leap * _fade * ((0.65 + 0.5 * dn) if dn > 0.0 else 0.5)
					if h >= 1.5:
						_tongue(p, x + 0.5, y + 1, h, (1.1 + 0.7 * hv) * (0.8 + h / 16.0), M.noise(t * 2.2 + nn, nn + 40) * 1.5, t, nn)
		draw_smoke(p, p0)
		ash.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
