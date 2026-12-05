const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Disintegrate",
	desc = "The character crackles with light, flashes white, then peels away from the head down: each pixel flares white-hot and streams off on the wind as a cooling mote of light.",
	tags = ["spawn", "death", "disintegrate", "dissolve", "pixels", "energy", "light", "one-shot"],
	size = Vector2i(176, 100),
	origin = Vector2i(48, 86),
	duration = 3.4,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#120a26", "#2a1658", "#3d2f9c", "#3f68d4", "#3fa8ec", "#86e0ff", "#d6f8ff", "#ffffff"],
		accent = ["#7a3ae4", "#b682ff", "#ecd2ff"],
		wind = 1,
		seed = 5,
	},
}

const ACT := {
	onBody = true,
	poses = [
		[-0.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.05, { turn = 1, crouch = 3, fx = -9, fy = -16, bx = 10, by = -16, ffx = -3, fbx = 4 }],
		[0.3, { turn = 1.15, crouch = 0, hy = -1, fx = -14, fy = -36, bx = 15, by = -36, ffx = -3, fbx = 4 }],
		[3.4, { turn = 1.15, crouch = 0, hy = -1, fx = -14, fy = -36, bx = 15, by = -36, ffx = -3, fbx = 4 }],
	],
}

static func actor_alpha(t: float, _o) -> float:
	return 1.0 if t < 0.42 - 0.1 else 0.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/disintegrate.gd")
	const LIB = preload("res://addons/pixelfx/fx/spawn/_lib.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const FLASH := 0.42
	const P0 := 0.49
	const PEEL := 1.2
	const CORE_Y := -20.0

	var F: Array
	var A: Array
	var COOL: Array
	var W: float
	var R
	var ps
	var lights
	var body
	var rim: Array
	var top := 0
	var H := 0
	var motes := []
	var _mn := 0
	var _mcap := 0
	var _mx := PackedFloat64Array()
	var _my := PackedFloat64Array()
	var _mvx := PackedFloat64Array()
	var _mvy := PackedFloat64Array()
	var _mlife := PackedFloat64Array()
	var _mmax := PackedFloat64Array()
	var _mc := PackedInt32Array()
	var _mkind := PackedInt32Array()
	var _mlift := PackedFloat64Array()
	var _mcool := PackedInt32Array()
	var _mown := PackedInt32Array()
	var _mrest := PackedInt32Array()
	var _mseed := PackedFloat64Array()
	var _cool_flat := PackedInt32Array()
	var _pal_i32 := PackedInt32Array()
	var _bx := PackedInt32Array()
	var _by := PackedInt32Array()
	var _bmx := PackedInt32Array()
	var _bmy := PackedInt32Array()
	var _bc := PackedInt32Array()
	var _bedge := PackedInt32Array()
	var _bkey := PackedFloat64Array()
	var _bgone := PackedInt32Array()
	var _cell_idx := PackedInt32Array()
	var t := 0.0
	var flashed := false

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		A = C.fit(o.accent, 3)
		W = o.wind
		R = RNG.Rng.new(o.seed)
		COOL = [[F[6], F[5], F[5], F[4]], [A[2], A[1], A[1], A[0]], [C.WHITE, F[6], F[5], F[5]]]
		_cool_flat.resize(12)
		for ci in 3:
			for cj in 4:
				_cool_flat[ci * 4 + cj] = int(COOL[ci][cj])
		_pal_i32.resize(F.size())
		for fi in F.size():
			_pal_i32[fi] = int(F[fi])
		body = LIB.body_of(o.actor, F)
		rim = LIB.rim_of(body)
		top = body.y
		H = body.h
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[7], F[6], F[5], F[3]] })
		lights = SIM.Lights.new()
		var nb: int = body.list.size()
		_bx.resize(nb)
		_by.resize(nb)
		_bmx.resize(nb)
		_bmy.resize(nb)
		_bc.resize(nb)
		_bedge.resize(nb)
		_bkey.resize(nb)
		_bgone.resize(nb)
		_cell_idx.resize(body.w * body.h)
		_cell_idx.fill(-1)
		for bi in nb:
			var b: Dictionary = body.list[bi]
			var u: float = float(b.y - top) / H
			b.key = u + 0.14 * (RNG.rand(b.mx, b.my, 3) - 0.5) + 0.05 * M.noise(b.mx * 0.45, 7) - (0.03 if b.edge else 0.0)
			b.gone = false
			b.idx = bi
			_bx[bi] = int(b.x)
			_by[bi] = int(b.y)
			_bmx[bi] = int(b.mx)
			_bmy[bi] = int(b.my)
			_bc[bi] = int(b.c)
			_bedge[bi] = 1 if b.edge else 0
			_bkey[bi] = float(b.key)
			_bgone[bi] = 0
			_cell_idx[int(b.my) * body.w + int(b.mx)] = bi

	func _ensure_mcap(need: int) -> void:
		if need <= _mcap:
			return
		var nc := maxi(64, maxi(_mcap * 2, need))
		_mx.resize(nc)
		_my.resize(nc)
		_mvx.resize(nc)
		_mvy.resize(nc)
		_mlife.resize(nc)
		_mmax.resize(nc)
		_mc.resize(nc)
		_mkind.resize(nc)
		_mlift.resize(nc)
		_mcool.resize(nc)
		_mown.resize(nc)
		_mrest.resize(nc)
		_mseed.resize(nc)
		_mcap = nc

	func _front(tt: float) -> float:
		return -0.06 + 1.14 * M.ease("inOutSine", M.clamp((tt - P0) / PEEL))

	func _gust(tt: float) -> float:
		return 0.7 + 0.5 * (M.noise(tt * 1.6, 11) * 0.5 + 0.5)

	func _let_go(b: Dictionary) -> void:
		b.gone = true
		_bgone[int(b.idx)] = 1
		var lo: bool = b.y > -9 and R.chance(0.22)
		var kind := 0
		if lo:
			kind = 2
		elif R.chance(0.42):
			kind = 1
		elif R.chance(0.07):
			kind = 3
		if kind == 3:
			ps.spawn(SIM.P.STAR, b.x, b.y, R.range(-6, 14) * W, R.range(-26, -8), R.range(0.6, 1.1), F[6] if R.chance(0.5) else C.WHITE, R.range(1, 2.2))
			return
		var life: float
		if kind == 2:
			life = R.range(0.7, 1.2)
		elif kind == 1:
			life = R.range(0.25, 0.5)
		else:
			life = R.range(0.9, 1.7)
		var out: float = (b.x + 0.5) * R.range(2, 6)
		var vx: float = (out + R.range(-6, 16)) * (0.4 if kind == 2 else 1.0)
		var vy: float = R.range(-30, -8) if kind == 2 else R.range(-46, -8)
		var lift: float = R.range(0.4, 1.4)
		var cool_i: int = 1 if R.chance(0.3) else (2 if R.chance(0.3) else 0)
		var own: bool = R.chance(0.2)
		var sd: float = R.range(0, 100)
		_ensure_mcap(_mn + 1)
		var idx := _mn
		_mx[idx] = b.x + 0.5
		_my[idx] = b.y + 0.5
		_mvx[idx] = vx
		_mvy[idx] = vy
		_mlife[idx] = life
		_mmax[idx] = life
		_mc[idx] = int(b.c)
		_mkind[idx] = kind
		_mlift[idx] = lift
		_mcool[idx] = cool_i
		_mown[idx] = 1 if own else 0
		_mrest[idx] = 0
		_mseed[idx] = sd
		_mn = idx + 1

	func update(dt: float) -> void:
		t += dt
		if t < FLASH - 0.05 and R.chance(0.55):
			var a: float = R.range(0, M.TAU)
			var D: float = R.range(22, 44)
			var T: float = R.range(0.16, 0.26)
			var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
			var x: float = M.cos(a) * D
			var y: float = minf(CORE_Y + M.sin(a) * D * 0.9, -3.0)
			var l: float = sqrt(x * x + (y - CORE_Y) * (y - CORE_Y))
			if l == 0:
				l = 1
			ps.spawn(SIM.P.STREAK, x, y, (-x / l) * v, ((CORE_Y - y) / l) * v, T, F[6] if R.chance(0.5) else F[5])
		if not flashed and t >= FLASH:
			flashed = true
			lights.add(0, CORE_Y, 64, F[4], 0.85, 0.6)
			lights.add(0, CORE_Y, 30, C.WHITE, 0.8, 0.14)
			for i in 14:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(50, 150)
				ps.spawn(SIM.P.STAR, R.range(-6, 6), CORE_Y + R.range(-10, 10), M.cos(a) * sp, M.sin(a) * sp * 0.7 - 25.0, R.range(0.35, 0.8), R.pick([C.WHITE, F[6], F[5]]), R.range(0.6, 1.8))
		if t >= P0:
			var f: float = _front(t)
			for b in body.list:
				if not b.gone and b.key < f:
					_let_go(b)
		var g: float = _gust(t) * (1.0 - 0.55 * M.smooth(P0 + PEEL, P0 + PEEL + 1.2, t))
		if _mn > 0:
			var nat = M._get_nat()
			if nat != null:
				_mn = nat.kfa_disintegrate_update(_mx, _my, _mvx, _mvy, _mlife, _mmax, _mc, _mkind, _mlift, _mcool, _mown, _mrest, _mseed, PackedInt32Array([_mn]), PackedFloat64Array([dt, t, W, g]))
			else:
				var any_dead := false
				for i in range(_mn - 1, -1, -1):
					var lf := _mlife[i] - dt
					_mlife[i] = lf
					if lf <= 0.0:
						_mkind[i] = -1
						any_dead = true
						continue
					var kind := _mkind[i]
					if kind == 2:
						if _mrest[i] != 0:
							continue
						_mvx[i] += (W * 30.0 * g - _mvx[i] * 1.2) * dt
						_mvy[i] += 260.0 * dt - _mvy[i] * 1.2 * dt
						_mx[i] += _mvx[i] * dt
						var ny: float = _my[i] + _mvy[i] * dt
						if _mvy[i] > 0.0 and ny >= -0.5:
							if _mvy[i] > 50.0:
								_mvy[i] *= -0.35
								_mvx[i] *= 0.6
								_my[i] = -0.6
							else:
								_mrest[i] = 1
								_my[i] = -0.5
						else:
							_my[i] = ny
						continue
					var age: float = _mmax[i] - lf
					var k: float = minf(1.0, age / 0.15)
					var fx: float = W * (100.0 * g + 30.0 * M.noise2(_mx[i] * 0.07, _my[i] * 0.07 - t * 0.8, 3)) * k
					var fy: float = (-30.0 * _mlift[i] + 42.0 * M.noise2(_mx[i] * 0.06 + 40.0, _my[i] * 0.06 - t * 1.1, 5)) * k
					var drag: float = 3.0 if kind == 1 else 1.5
					_mvx[i] += (fx - _mvx[i] * drag) * dt
					_mvy[i] += (fy - _mvy[i] * drag) * dt
					_mx[i] += _mvx[i] * dt
					_my[i] += _mvy[i] * dt
				if any_dead:
					var dst := 0
					for i in _mn:
						if _mkind[i] < 0:
							continue
						if dst != i:
							_mx[dst] = _mx[i]
							_my[dst] = _my[i]
							_mvx[dst] = _mvx[i]
							_mvy[dst] = _mvy[i]
							_mlife[dst] = _mlife[i]
							_mmax[dst] = _mmax[i]
							_mc[dst] = _mc[i]
							_mkind[dst] = _mkind[i]
							_mlift[dst] = _mlift[i]
							_mcool[dst] = _mcool[i]
							_mown[dst] = _mown[i]
							_mrest[dst] = _mrest[i]
							_mseed[dst] = _mseed[i]
						dst += 1
					_mn = dst
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k: float = (t - FLASH) / 0.5
		if k > 0 and k < 1:
			SIM.band(p, 0, 0, 6 + 30 * M.ease("outCubic", k), 0.18, maxf(1.0, 3.5 * (1 - k)), 1.15 - k, F, func(g: float) -> bool: return M.sin(g) < 0, k < 0.12)
		var pool: float = M.smooth(0.1, FLASH, t) * (1.0 - M.smooth(P0 + PEEL * 0.8, P0 + PEEL + 0.6, t))
		if pool > 0:
			p.glow(0, -1, 30, F[4], 0.22 * pool)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var f: float = _front(t)
		if t < FLASH:
			var k: float = t / FLASH
			var fr := int(floor(t * 30.0))
			for c in rim:
				var h: float = RNG.rand(c.mx * 61 + c.my, fr, 7)
				if h < 0.12 + 0.62 * k * k:
					p.px(c.x, c.y, (C.WHITE if k > 0.72 and RNG.rand(c.mx, c.my, fr) < 0.5 else (F[6] if h < 0.2 else F[5])))
			p.glow(0, CORE_Y, 26, F[4], 0.42 * k)
			p.glow(0, CORE_Y, 12, F[6], 0.25 * k * k)
		if t >= FLASH - 0.1:
			var shake: float = ((1.0 if int(floor(t * 60.0)) % 2 else -1.0) * 0.6) if t < FLASH else 0.0
			var white: bool = t >= FLASH and t < P0
			var used_nat_b := false
			if body.list.size() > 0 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var mode := 1 if white else (0 if t < FLASH else 2)
					nat.kfa_disintegrate_draw_body(p.C, _bx, _by, _bmx, _bmy, _bc, _bedge, _bkey, _bgone, _cell_idx, _pal_i32, PackedInt32Array([body.list.size(), body.w, body.h, p.w, p.h, p.ox, p.oy, mode]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, shake, f]))
					used_nat_b = true
			if not used_nat_b:
				for b in body.list:
					if b.gone:
						continue
					var col: int
					if white:
						col = F[6] if b.edge else C.WHITE
					elif t < FLASH:
						col = C.mix(b.c, F[6], 0.7) if b.edge else C.mix(b.c, F[5], 0.25)
					else:
						var d: float = b.key - f
						var above: bool = not body.on(b.mx, b.my - 1) or body.cell(b.mx, b.my - 1).gone
						col = C.WHITE if above and d < 0.06 else (C.mix(b.c, F[6], 0.7) if d < 0.03 else (C.mix(b.c, F[5], 0.4) if d < 0.1 else (C.mix(b.c, F[5], 0.5) if b.edge else C.mix(b.c, F[4], 0.16))))
					p.px(b.x + shake, b.y, col)
			if white:
				p.glow(0, CORE_Y, 34, F[5], 0.7)
				SIM.sparkle(p, 0, CORE_Y - 3, 9, F[6], F[4], 0.5)
		if t >= P0 and f < 1.05:
			var fy: float = top + M.clamp(f) * H
			var k: float = 1.0 - M.smooth(0.85, 1.05, f)
			p.glow_line(-10, fy, 10, fy, 8, F[5], 0.32 * k)
			p.glow(0, fy, 22, F[4], 0.2 * k)
		var kk: float = (t - FLASH) / 0.5
		if kk > 0 and kk < 1:
			SIM.band(p, 0, 0, 6 + 30 * M.ease("outCubic", kk), 0.18, maxf(1.0, 3.5 * (1 - kk)), 1.15 - kk, F, func(g: float) -> bool: return M.sin(g) >= 0, kk < 0.12)
		if _mn > 0:
			var used_nat_m := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var sp_ly: int = nat.kfa_disintegrate_draw_motes(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _mx, _my, _mvx, _mvy, _mlife, _mmax, _mc, _mkind, _mcool, _mown, _mseed, _cool_flat, PackedInt32Array([_mn, p.w, p.h, p.ox, p.oy, int(F[5])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t]))
					if sp_ly >= 0:
						var ly0 := sp_ly & 0xFFFF
						var ly1 := sp_ly >> 16
						if ly0 < p.frame.light_y0:
							p.frame.light_y0 = ly0
						if ly1 > p.frame.light_y1:
							p.frame.light_y1 = ly1
						p.frame.has_light = true
					used_nat_m = true
			if not used_nat_m:
				for i in _mn:
					var lf := _mlife[i]
					var mx_l := _mmax[i]
					var age: float = mx_l - lf
					var k2: float = lf / mx_l
					var a: float = k2 / 0.35 if k2 < 0.35 else 1.0
					var cool: Array = COOL[_mcool[i]]
					var kind := _mkind[i]
					var col: int
					if age < 0.034:
						col = C.mix(_mc[i], C.WHITE, 0.55)
					elif age < 0.06:
						col = C.WHITE
					elif age < 0.15:
						col = cool[0]
					else:
						var u: float = (age - 0.15) / maxf(0.05, mx_l - 0.15)
						var cc: int = cool[1 + mini(2, int(floor(u * 3.0)))]
						col = C.mix(_mc[i], cc, 0.55) if _mown[i] != 0 and u < 0.5 else cc
						if kind == 0 and M.sin(t * 21.0 + _mseed[i]) > 0.8:
							col = cool[0]
					if kind == 2:
						p.dot(_mx[i], _my[i], col, a)
						p.glow(_mx[i], _my[i], 3, F[5], 0.3 * k2)
						continue
					var sp: float = sqrt(_mvx[i] * _mvx[i] + _mvy[i] * _mvy[i])
					var ux: float = _mvx[i] / (sp if sp != 0 else 1.0)
					var uy: float = _mvy[i] / (sp if sp != 0 else 1.0)
					if sp > 30 and kind == 0:
						p.dot(_mx[i] - ux * 1.2, _my[i] - uy * 1.2, C.scale(col, 0.6), a * 0.85)
					if sp > 85 and kind == 0:
						p.dot(_mx[i] - ux * 2.4, _my[i] - uy * 2.4, C.scale(col, 0.4), a * 0.6)
					p.dot(_mx[i], _my[i], col, a)
					if k2 > 0.15:
						p.glow(_mx[i], _my[i], 2.5, col, (0.16 if kind == 1 else 0.11) * k2)
		ps.draw(p)
		lights.draw(p)
