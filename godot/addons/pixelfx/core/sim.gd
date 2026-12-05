extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const GRAVITY := 950.0
const CROSS := [[1, 0], [-1, 0], [0, 1], [0, -1]]
const DIAG := [[1, 1], [1, -1], [-1, 1], [-1, -1]]
const P := { SPARK = 0, MOTE = 1, STREAK = 2, FLAKE = 3, VAPOUR = 4, DUST = 5, STAR = 6, EMBER = 7, SMOKE = 8, FIRE = 9, BRAND = 10, GRIT = 11 }
const PF := { SMOKES = 1, BIG = 2, BACK = 4 }
const B := { SHARD = 0, CHUNK = 1, DRIP = 2 }

static var HOT := []
static var FIRE_RAMP := []
static var SMOKE_RAMP := []
static var HOT_I32 := PackedInt32Array()
static var FIRE_I32 := PackedInt32Array()
static var SMOKE_I32 := PackedInt32Array()

static func _pack_i32(arr: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(arr.size())
	for i in arr.size():
		out[i] = int(arr[i])
	return out

static func _static_init() -> void:
	HOT = COLOR.ramp(["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"])
	FIRE_RAMP = COLOR.ramp(["#ffffff", "#fff3a6", "#ffe26b", "#ffc23d", "#ff8a2a", "#f2561d", "#c9281f", "#8a1f17", "#4a1712"])
	SMOKE_RAMP = COLOR.ramp(["#7b6f72", "#5d5660", "#433d48", "#2b2630", "#1a171e"])
	HOT_I32 = _pack_i32(HOT)
	FIRE_I32 = _pack_i32(FIRE_RAMP)
	SMOKE_I32 = _pack_i32(SMOKE_RAMP)

static func soft_kind(k: int) -> bool:
	return k == P.VAPOUR or k == P.DUST or k == P.SMOKE

static func ramp_at(r: Array, t: float) -> int:
	return r[mini(r.size() - 1, maxi(0, int(floor(t * r.size()))))]

class Particles extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")

	var R
	var _list: Array = []
	var _soa_active := true
	var list: Array:
		get:
			if _soa_active:
				_materialize()
			return _list
		set(v):
			_soa_active = false
			_n = 0
			_list = v
	var t := 0.0
	var ground: Callable
	var _sparks: Array = []
	var _sparks_i32 := PackedInt32Array()
	var sparks: Array:
		get:
			return _sparks
		set(v):
			_sparks = v
			_sync_sparks()
	var haze = null
	var on_land = null
	var _const_ground := false
	var _g_val := INF
	var _n := 0
	var _cap := 0
	var _k := PackedInt32Array()
	var _x := PackedFloat64Array()
	var _y := PackedFloat64Array()
	var _vx := PackedFloat64Array()
	var _vy := PackedFloat64Array()
	var _life := PackedFloat64Array()
	var _max := PackedFloat64Array()
	var _col := PackedInt32Array()
	var _sz := PackedFloat64Array()
	var _sd := PackedFloat64Array()
	var _delay := PackedFloat64Array()
	var _flag := PackedInt32Array()
	var _state_i32 := PackedInt32Array([0, 0, 0])
	var _upd_pf64 := PackedFloat64Array([0.0, 0.0, 0.0])
	var _state_land_i32 := PackedInt32Array([0, 0, 0, 0, 0])
	var _upd_land_pf64 := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var _draw_pi32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	var _draw_pf64 := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var _op_state := PackedInt32Array([0, 0])
	var _op_pf64 := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var _fire_i32 := PackedInt32Array()

	func _sync_sparks() -> void:
		var n := _sparks.size()
		if n == 0:
			_sparks_i32 = SIM.HOT_I32
			return
		_sparks_i32.resize(n)
		for i in n:
			_sparks_i32[i] = int(COLOR.hex(_sparks[i]))

	func _init(opts := {}) -> void:
		R = opts.get("rng") if opts.get("rng") != null else RNG.Rng.new(opts.get("seed") if opts.get("seed") != null else 1)
		if opts.get("ground") != null:
			ground = opts.get("ground")
			var g0: float = ground.call(0.0)
			if g0 == ground.call(10.0) and g0 == ground.call(-10.0) and g0 == ground.call(-123.4) and g0 == ground.call(567.8):
				_const_ground = true
				_g_val = g0
		else:
			ground = func(_x: float) -> float: return INF
			_const_ground = true
			_g_val = INF
		var sp_in: Array = []
		for v in (opts.get("sparks") if opts.get("sparks") != null else SIM.HOT):
			sp_in.append(COLOR.hex(v))
		_sparks = sp_in
		_sync_sparks()
		haze = null if not opts.has("haze") else COLOR.hex(opts.get("haze"))
		on_land = opts.get("onLand")

	func _ensure_cap(need: int) -> void:
		if need <= _cap:
			return
		var nc := maxi(32, maxi(_cap * 2, need))
		_k.resize(nc)
		_x.resize(nc)
		_y.resize(nc)
		_vx.resize(nc)
		_vy.resize(nc)
		_life.resize(nc)
		_max.resize(nc)
		_col.resize(nc)
		_sz.resize(nc)
		_sd.resize(nc)
		_delay.resize(nc)
		_flag.resize(nc)
		_cap = nc

	func _materialize() -> void:
		if not _soa_active:
			return
		_soa_active = false
		_list.clear()
		for i in _n:
			_list.append({
				k = _k[i],
				x = _x[i],
				y = _y[i],
				vx = _vx[i],
				vy = _vy[i],
				life = _life[i],
				max = _max[i],
				col = _col[i],
				size = _sz[i],
				seed = _sd[i],
				delay = _delay[i],
				flag = _flag[i],
			})
		_n = 0

	func spawn(k: int, x: float, y: float, vx: float, vy: float, life: float, col = COLOR.WHITE, size := 1.0, delay := 0.0, flag := 0) -> void:
		var c0 := 0
		if col is int or col is float:
			c0 = COLOR.hex(col) if col != 0 else 0
		elif col != null:
			c0 = COLOR.hex(col)
		var sd_v: float = R.next() * 100.0
		if _soa_active:
			_ensure_cap(_n + 1)
			var idx := _n
			_k[idx] = k
			_x[idx] = x
			_y[idx] = y
			_vx[idx] = vx
			_vy[idx] = vy
			_life[idx] = life
			_max[idx] = life
			_col[idx] = int(c0)
			_sz[idx] = size
			_sd[idx] = sd_v
			_delay[idx] = delay
			_flag[idx] = flag
			_n = idx + 1
		else:
			_list.append({ k = k, x = x, y = y, vx = vx, vy = vy, life = life, max = life, col = c0, size = size, seed = sd_v, delay = delay, flag = flag })

	func spawn_raw(k: int, x: float, y: float, vx: float, vy: float, life: float, col: int, size: float, delay: float, flag: int, sd_v: float) -> void:
		if _soa_active:
			_ensure_cap(_n + 1)
			var idx := _n
			_k[idx] = k
			_x[idx] = x
			_y[idx] = y
			_vx[idx] = vx
			_vy[idx] = vy
			_life[idx] = life
			_max[idx] = life
			_col[idx] = col
			_sz[idx] = size
			_sd[idx] = sd_v
			_delay[idx] = delay
			_flag[idx] = flag
			_n = idx + 1
		else:
			_list.append({ k = k, x = x, y = y, vx = vx, vy = vy, life = life, max = life, col = col, size = size, seed = sd_v, delay = delay, flag = flag })

	func count() -> int:
		return _n if _soa_active else _list.size()

	func update(dt: float) -> void:
		t += dt
		if _soa_active:
			if _n == 0:
				return
			if _const_ground:
				var nat = MATH._get_nat()
				if nat != null:
					if on_land == null:
						_ensure_cap(_n * 2 + 16)
						_state_i32[0] = _n
						_state_i32[1] = _cap
						var rs: int = R.s
						_state_i32[2] = rs - 0x100000000 if rs >= 0x80000000 else rs
						_upd_pf64[0] = t
						_upd_pf64[1] = dt
						_upd_pf64[2] = _g_val
						nat.sim_particles_update(_k, _x, _y, _vx, _vy, _life, _max, _col, _sz, _sd, _delay, _flag, _state_i32, _upd_pf64)
						_n = _state_i32[0]
						R.s = int(_state_i32[2]) & 0xFFFFFFFF
						return
					var start_idx := _n - 1
					var any_dead := 0
					while true:
						_ensure_cap(_n * 2 + 16)
						_state_land_i32[0] = _n
						_state_land_i32[1] = _cap
						var rs2: int = R.s
						_state_land_i32[2] = rs2 - 0x100000000 if rs2 >= 0x80000000 else rs2
						_state_land_i32[3] = start_idx
						_state_land_i32[4] = any_dead
						_upd_land_pf64[0] = t
						_upd_land_pf64[1] = dt
						_upd_land_pf64[2] = _g_val
						var res: int = nat.sim_particles_update_land(_k, _x, _y, _vx, _vy, _life, _max, _col, _sz, _sd, _delay, _flag, _state_land_i32, _upd_land_pf64)
						_n = _state_land_i32[0]
						R.s = int(_state_land_i32[2]) & 0xFFFFFFFF
						if res == 0:
							return
						start_idx = _state_land_i32[3]
						any_dead = _state_land_i32[4]
						on_land.call(_upd_land_pf64[3], _upd_land_pf64[4])
			_materialize()
		for i in range(_list.size() - 1, -1, -1):
			var p: Dictionary = _list[i]
			if p.delay > 0.0:
				p.delay -= dt
				continue
			p.life -= dt
			if p.life <= 0.0:
				if p.k == SIM.P.FIRE and (p.flag & SIM.PF.SMOKES) != 0:
					var big_dead: bool = (p.flag & SIM.PF.BIG) != 0
					spawn(SIM.P.SMOKE, p.x, p.y, p.vx * 0.6, p.vy * 0.6 - 6.0, R.range(1.3, 2.3) if big_dead else R.range(0.8, 1.4), 0, p.size * (0.85 if big_dead else 0.7), 0.0, SIM.PF.BIG if big_dead else 0)
				_list.remove_at(i)
				continue
			match p.k:
				SIM.P.FIRE:
					p.vy -= 95.0 * dt
					p.vx += sin(t * 17.0 + p.seed) * 30.0 * dt
					p.vx -= p.vx * 5.0 * dt
					p.vy -= p.vy * 3.2 * dt
				SIM.P.GRIT:
					p.vy += SIM.GRAVITY * dt
					p.vx -= p.vx * 0.8 * dt
					var floor_y: float = ground.call(p.x)
					var next_y: float = p.y + p.vy * dt
					p.x += p.vx * dt
					if p.vy > 0.0 and p.y <= floor_y and next_y >= floor_y:
						p.y = floor_y - 0.25
						if p.vy > 130.0 and R.chance(0.4):
							p.vy = -p.vy * 0.25
							p.vx = p.vx * 0.5 + R.range(-10.0, 10.0)
						else:
							p.vx = 0.0
							p.vy = 0.0
							p.life = minf(p.life, 0.5)
					else:
						p.y = next_y
					continue
				SIM.P.BRAND:
					p.vy += SIM.GRAVITY * 0.8 * dt
					p.vx -= p.vx * 0.9 * dt
					if R.chance(0.9 * minf(1.0, dt * 60.0)):
						spawn(SIM.P.FIRE, p.x, p.y, p.vx * 0.1 + R.range(-7.0, 7.0), p.vy * 0.1 - 10.0, R.range(0.16, 0.32), 0, R.range(0.9, 1.7) * (0.5 + (p.life / p.max) * 0.6), 0.0, SIM.PF.SMOKES if R.chance(0.4) else 0)
					var floor_hit: float = ground.call(p.x)
					var fall_y: float = p.y + p.vy * dt
					p.x += p.vx * dt
					if p.vy > 0.0 and p.y <= floor_hit and fall_y >= floor_hit:
						if on_land != null:
							on_land.call(p.x, floor_hit)
						_list.remove_at(i)
					else:
						p.y = fall_y
					continue
				SIM.P.SPARK:
					p.vy += SIM.GRAVITY * 0.45 * dt
					p.vx -= p.vx * 2.2 * dt
					p.vy -= p.vy * 2.2 * dt
					var floor_side: float = ground.call(p.x)
					var step_y: float = p.y + p.vy * dt
					p.x += p.vx * dt
					if p.vy > 0.0 and p.y <= floor_side and step_y >= floor_side:
						p.vy = -p.vy * 0.45
						p.vx *= 0.7
						p.y = floor_side - 0.25
					else:
						p.y = step_y
					continue
				SIM.P.STREAK:
					p.vx += p.vx * 3.0 * dt
					p.vy += p.vy * 3.0 * dt
				SIM.P.FLAKE:
					p.vx -= p.vx * 2.2 * dt
					p.vy -= p.vy * 2.2 * dt - 35.0 * dt
					p.x += sin(t * 2.5 + p.seed) * 7.0 * dt
				SIM.P.EMBER:
					p.vy += (-30.0 + sin(t * 3.0 + p.seed) * 20.0) * dt
					p.vx += cos(t * 2.3 + p.seed) * 45.0 * dt
					p.vx -= p.vx * 1.6 * dt
					p.vy -= p.vy * 1.6 * dt
				SIM.P.SMOKE:
					var big_smoke: bool = (p.flag & SIM.PF.BIG) != 0
					p.vy -= (23.0 if big_smoke else 16.0) * dt
					p.vx += sin(t * 1.3 + p.seed) * 8.0 * dt
					p.vx -= p.vx * 1.6 * dt
					p.vy -= p.vy * 1.2 * dt
				SIM.P.MOTE:
					p.vx -= p.vx * 0.6 * dt
					p.vy -= p.vy * 0.6 * dt
				_:
					var drag := 4.0 if SIM.soft_kind(p.k) else 1.6
					p.vx -= p.vx * drag * dt
					p.vy -= p.vy * drag * dt + 5.0 * dt
			p.x += p.vx * dt
			p.y += p.vy * dt

	func draft_soa(dt: float, ox: float, top: float, w: float, up: float, squeeze: float, pull: float, low: float, reach: float, k: float) -> bool:
		if not _soa_active:
			return false
		if _n == 0 or k <= 0.0:
			return true
		var nat = MATH._get_nat()
		if nat == null:
			return false
		_op_state[0] = _n
		_op_state[1] = 0
		_op_pf64[0] = ox
		_op_pf64[1] = top
		_op_pf64[2] = w
		_op_pf64[3] = up
		_op_pf64[4] = squeeze
		_op_pf64[5] = pull
		_op_pf64[6] = low
		_op_pf64[7] = reach
		_op_pf64[8] = k
		_op_pf64[9] = dt
		nat.sim_particles_op(_k, _x, _y, _vx, _vy, _life, _max, _col, _sz, _sd, _delay, _flag, _op_state, _op_pf64)
		return true

	func cull_soa(x0: float, y0: float, x1: float, y1: float) -> bool:
		if not _soa_active:
			return false
		if _n == 0:
			return true
		var nat = MATH._get_nat()
		if nat == null:
			return false
		_op_state[0] = _n
		_op_state[1] = 1
		_op_pf64[0] = x0
		_op_pf64[1] = y0
		_op_pf64[2] = x1
		_op_pf64[3] = y1
		nat.sim_particles_op(_k, _x, _y, _vx, _vy, _life, _max, _col, _sz, _sd, _delay, _flag, _op_state, _op_pf64)
		_n = _op_state[0]
		return true

	func fade_edges_soa(x0: float, x1: float, w: float, y1: float) -> bool:
		if not _soa_active:
			return false
		if _n == 0:
			return true
		var nat = MATH._get_nat()
		if nat == null:
			return false
		_op_state[0] = _n
		_op_state[1] = 2
		_op_pf64[0] = x0
		_op_pf64[1] = x1
		_op_pf64[2] = w
		_op_pf64[3] = y1
		nat.sim_particles_op(_k, _x, _y, _vx, _vy, _life, _max, _col, _sz, _sd, _delay, _flag, _op_state, _op_pf64)
		_n = _op_state[0]
		return true

	func draw_native(p, layer = null, fire_arr = null, fire_order: int = 0) -> bool:
		var cnt: int = _n if _soa_active else _list.size()
		if cnt == 0:
			return true
		if p._clipped or p.sn != 0.0 or p.cs != 1.0:
			return false
		var nat = p._get_nat()
		if nat == null:
			return false
		if not _soa_active:
			if cnt < 8:
				return false
			_ensure_cap(cnt)
			for i in cnt:
				var q: Dictionary = _list[i]
				_k[i] = int(q.k)
				_x[i] = float(q.x)
				_y[i] = float(q.y)
				_vx[i] = float(q.vx)
				_vy[i] = float(q.vy)
				_life[i] = float(q.life)
				_max[i] = float(q.max)
				_col[i] = int(q.col)
				_sz[i] = float(q.size)
				_sd[i] = float(q.seed)
				_delay[i] = float(q.delay)
				_flag[i] = int(q.flag)
		var fire_i32: PackedInt32Array
		if fire_arr == null:
			fire_i32 = SIM.FIRE_I32
		else:
			var nf: int = fire_arr.size()
			if _fire_i32.size() != nf:
				_fire_i32.resize(nf)
			for fi in nf:
				_fire_i32[fi] = int(fire_arr[fi])
			fire_i32 = _fire_i32
		var lmode := 0
		if layer != null and layer != "":
			lmode = 1 if layer == "back" else 2
		_draw_pi32[0] = cnt
		_draw_pi32[1] = p.w
		_draw_pi32[2] = p.h
		_draw_pi32[3] = p.ox
		_draw_pi32[4] = p.oy
		_draw_pi32[5] = lmode
		_draw_pi32[6] = fire_order
		_draw_pi32[7] = 0 if haze == null else int(haze)
		_draw_pi32[8] = _sparks_i32.size()
		_draw_pi32[9] = fire_i32.size()
		_draw_pi32[10] = SIM.SMOKE_I32.size()
		_draw_pi32[11] = COLOR.WHITE
		_draw_pf64[0] = p.tx
		_draw_pf64[1] = p.ty
		_draw_pf64[2] = p.fx
		_draw_pf64[3] = p.fade
		_draw_pf64[4] = p.fade * p.lightK
		_draw_pf64[5] = t
		var span: int = nat.sim_particles_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _k, _x, _y, _vx, _vy, _life, _max, _col, _sz, _sd, _delay, _flag, _sparks_i32, fire_i32, SIM.SMOKE_I32, SIM.HOT_I32, _draw_pi32, _draw_pf64)
		if span >= 0:
			var ly0 := span & 0xFFFF
			var ly1 := span >> 16
			if ly0 < p.frame.light_y0:
				p.frame.light_y0 = ly0
			if ly1 > p.frame.light_y1:
				p.frame.light_y1 = ly1
			p.frame.has_light = true
		return true

	func draw(p, layer = null) -> void:
		if draw_native(p, layer, null, 0):
			return
		if _soa_active:
			_materialize()
		for q in _list:
			if q.delay > 0.0:
				continue
			if layer != null and layer != "":
				var behind: bool = SIM.soft_kind(q.k) or (q.flag & SIM.PF.BACK) != 0
				if ("back" if behind else "front") != layer:
					continue
			var k: float = q.life / q.max
			var x: float = q.x
			var y: float = q.y
			match q.k:
				SIM.P.SPARK:
					var sp: float = sqrt(q.vx * q.vx + q.vy * q.vy)
					if sp == 0.0:
						sp = 1.0
					var ux: float = q.vx / sp
					var uy: float = q.vy / sp
					var head: int = sparks[0] if k > 0.6 else (sparks[1] if k > 0.3 else sparks[2])
					var length := minf(9.0, 1.0 + sp * 0.022)
					p.line(x - ux * length, y - uy * length, x - ux * length * 0.4, y - uy * length * 0.4, head if k > 0.5 else sparks[sparks.size() - 1])
					p.line(x - ux * length * 0.45, y - uy * length * 0.45, x, y, head)
					p.glow(x, y, 3.0, head, 0.45 * k)
				SIM.P.MOTE:
					var sp: float = sqrt(q.vx * q.vx + q.vy * q.vy)
					if sp == 0.0:
						sp = 1.0
					var ux: float = q.vx / sp
					var uy: float = q.vy / sp
					var length: float = minf(16.0, 0.5 + sp * 0.026) * q.size
					var a: float = (k / 0.35) if k < 0.35 else 1.0
					p.line(x - ux * length, y - uy * length, x - ux * length * 0.35, y - uy * length * 0.35, COLOR.scale(q.col, 0.55), a)
					p.line(x - ux * length * 0.4, y - uy * length * 0.4, x, y, q.col, a)
					p.glow(x, y, 2.5 + q.size, q.col, 0.4 * k)
				SIM.P.STREAK:
					var sp: float = sqrt(q.vx * q.vx + q.vy * q.vy)
					if sp == 0.0:
						sp = 1.0
					var ux: float = q.vx / sp
					var uy: float = q.vy / sp
					var L := MATH.clamp(sp / 30.0, 1.0, 7.0)
					var d := L
					while d >= 0.0:
						p.dot(x - ux * d, y - uy * d, COLOR.WHITE if d < 1.0 else (q.col if d < L * 0.5 else COLOR.scale(q.col, 0.6)), 1.0 if d < L * 0.5 else 1.2 - d / L)
						d -= 0.5
					p.glow(x, y, 4.0, q.col, 0.4)
				SIM.P.FLAKE:
					var a := minf(1.0, k * 3.0)
					p.dot(x, y, q.col, a)
					if q.size > 1.3:
						for e in SIM.CROSS:
							p.dot(x + e[0], y + e[1], COLOR.scale(q.col, 0.8), a * 0.8)
				SIM.P.VAPOUR:
					var r: float = q.size * (0.6 + (1.0 - k) * 0.9)
					p.disc(x, y, r, q.col, MATH.pow(k, 1.3) * 0.45)
					if haze != null and haze != 0:
						p.glow(x, y, r * 1.8, haze, 0.16 * k)
				SIM.P.DUST:
					p.disc(x, y, q.size * (0.6 + (1.0 - k) * 0.9), q.col, MATH.pow(k, 1.3) * 0.7)
				SIM.P.SMOKE:
					var age := 1.0 - k
					var big: bool = (q.flag & SIM.PF.BIG) != 0
					var r: float = q.size * (0.65 + minf(1.0, age * 2.5) * 0.45 + age * (0.5 if big else 0.4))
					var a := minf(1.0, age * 12.0) * minf(1.0, k * 2.4) * (0.7 if big else 0.58)
					var c := COLOR.mix(q.col, SIM.ramp_at(SIM.SMOKE_RAMP, age), age) if q.col != 0 else SIM.ramp_at(SIM.SMOKE_RAMP, age * 1.05)
					p.disc(x, y, r, c, a * 0.45)
					p.disc(x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62)
					if age < 0.5:
						p.disc(x - r * 0.22, y - r * 0.3, r * 0.5, COLOR.mix(c, COLOR.WHITE, 0.12), a * 0.4 * (1.0 - age * 2.0))
				SIM.P.FIRE:
					var age := 1.0 - k
					var heat := minf(0.999, MATH.pow(age, 0.62) + fmod(q.seed, 1.0) * 0.1)
					var F: Array = SIM.FIRE_RAMP
					var n := F.size()
					var idx := mini(n - 2, int(floor(heat * (n - 1))))
					var r: float = q.size * (0.55 + 0.45 * minf(1.0, age * 7.0)) * (1.0 - age * 0.55)
					var c: int = F[idx]
					if idx >= n - 2:
						p.disc(x, y, r, c, minf(1.0, k * 3.0) * 0.85)
					else:
						p.circle(x, y, r, F[mini(n - 1, idx + 2)])
						p.circle(x - r * 0.16, y - r * 0.22, r * 0.78, c)
						if r > 1.6:
							p.circle(x, y - r * 0.9, r * 0.42, c)
						if idx <= 3 and r > 1.8:
							p.circle(x - r * 0.28, y - r * 0.34, r * 0.36, F[maxi(0, idx - 1)])
						if idx < 6:
							p.glow(x, y, r * 2.4 + 2.0, c, 0.18 * k)
				SIM.P.BRAND:
					p.circle(x, y, 1.6, SIM.HOT[3])
					p.px(x, y, SIM.HOT[0] if MATH.sin(t * 40.0 + q.seed) > 0.0 else SIM.HOT[1])
					p.px(x + 1.0, y, SIM.HOT[1])
					p.glow(x, y, 7.0, SIM.HOT[2], 0.45)
				SIM.P.GRIT:
					if k > 0.25 or k * 4.0 > 0.5:
						p.px(x, y, q.col)
						if q.size >= 2.0:
							p.px(x + 1.0, y, q.col)
							p.px(x, y + 1.0, COLOR.scale(q.col, 0.8))
							p.px(x + 1.0, y + 1.0, COLOR.scale(q.col, 0.7))
				SIM.P.EMBER:
					var c: int = sparks[0] if k > 0.6 else (sparks[1] if k > 0.3 else sparks[2])
					if k < 0.25 and MATH.sin(t * 40.0 + q.seed) < 0.0:
						continue
					p.px(x, y, c)
					if q.size > 1.5:
						p.px(x, y + 1.0, sparks[sparks.size() - 1])
					p.glow(x, y, 3.0 + q.size, c, 0.35 * k)
				_:
					var tw := 0.6 + 0.4 * MATH.sin(t * (8.0 + fmod(q.seed, 5.0)) + q.seed)
					if q.size < 1.0:
						if tw * k > 0.25:
							p.px(x, y, COLOR.WHITE if tw > 0.8 else q.col)
						p.glow(x, y, 3.0, q.col, 0.4 * k * tw)
					else:
						SIM.sparkle(p, x, y, q.size * tw * minf(1.0, k * 3.0), q.col, COLOR.scale(q.col, 0.75), 0.5 * k * tw)

class Blazes extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var ps
	var list: Array = []

	func _init(particles) -> void:
		ps = particles

	func add(x: float, y: float, life: float, power: float) -> void:
		list.append({ x = x, y = y, life = life, max = life, acc = ps.R.next(), power = power })

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		var R = ps.R
		for i in range(list.size() - 1, -1, -1):
			var b: Dictionary = list[i]
			b.life -= dt
			if b.life <= 0.0:
				list.remove_at(i)
				continue
			var k: float = b.life / b.max
			var intensity: float = b.power * (1.0 if k > 0.7 else 0.35 + (k / 0.7) * 0.65)
			b.acc += dt * (6.0 + 16.0 * intensity)
			while b.acc > 1.0:
				var s: float = R.range(1.2, 2.8) * intensity
				ps.spawn(SIM.P.FIRE, b.x + R.range(-1.5, 1.5), b.y - s * 0.6, R.range(-6.0, 6.0), R.range(-30.0, -12.0), R.range(0.28, 0.6), 0, s, 0.0, SIM.PF.BACK | (SIM.PF.SMOKES if R.chance(0.3) else 0))
				if R.chance(0.06):
					ps.spawn(SIM.P.EMBER, b.x, b.y - 1.5, R.range(-15.0, 15.0), R.range(-45.0, -15.0), R.range(0.6, 1.4), SIM.HOT[2], 1.0, 0.0, SIM.PF.BACK)
				b.acc -= 1.0

	func drawBack(p) -> void:
		for b in list:
			var k: float = b.life / b.max
			p.px(b.x, b.y, (SIM.HOT[1] if MATH.sin(b.life * 31.0 + b.x) > 0.0 else SIM.HOT[2]) if k > 0.4 else SIM.HOT[3])
			p.glow(b.x, b.y, 6.0 + 5.0 * k * b.power, SIM.HOT[2], 0.3 * k * b.power)

class Bits extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")

	var list: Array = []
	var ground: Callable

	func _init(opts := {}) -> void:
		ground = opts.get("ground") if opts.get("ground") != null else func(_x: float) -> float: return INF

	func add(b: Dictionary) -> void:
		var life = b.get("life") if b.has("life") and b.get("life") != null else 1.0
		var m := { kind = SIM.B.SHARD, vx = 0.0, vy = 0.0, a = 0.0, va = 0.0, s = 1.0, c = COLOR.WHITE, g = 1.0, drag = 0.0, bounce = 0.0, rest = false }
		for key in b:
			m[key] = b[key]
		m.life = float(life)
		m.max = float(life)
		list.append(m)

	func count() -> int:
		return list.size()

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var b: Dictionary = list[i]
			b.life -= dt
			if b.life <= 0.0:
				list.remove_at(i)
				continue
			if b.rest:
				continue
			b.vy += SIM.GRAVITY * b.g * dt
			b.vx -= b.vx * b.drag * dt
			b.vy -= b.vy * b.drag * dt
			b.x += b.vx * dt
			b.y += b.vy * dt
			b.a += b.va * dt
			var floor_y: float = ground.call(b.x)
			var sp: float = b.vy
			if b.g <= 0.0 or b.y < floor_y or sp <= 0.0:
				continue
			b.y = floor_y - 0.01
			if b.kind == SIM.B.DRIP:
				b.life = 0.0
			elif b.bounce > 0.0 and sp > 70.0:
				b.vy = -sp * b.bounce
				b.vx *= 0.7
				b.va *= 0.6
			else:
				b.rest = true
				b.vx = 0.0
				b.vy = 0.0

	func draw(p) -> void:
		for b in list:
			var alpha := minf(1.0, b.life / 0.4)
			var ca := MATH.cos(b.a)
			var sa := MATH.sin(b.a)
			if b.kind == SIM.B.SHARD:
				var d: float = -b.s / 2.0
				while d <= b.s / 2.0:
					p.dot(b.x + ca * d, b.y + sa * d, COLOR.WHITE if d > b.s / 2.0 - 0.6 else COLOR.hex(b.c), alpha)
					d += 0.5
			elif b.kind == SIM.B.DRIP:
				p.dot(b.x, b.y, COLOR.hex(b.c), alpha)
				p.dot(b.x, b.y - 1.0, COLOR.hex(b.c), alpha * 0.5)
			else:
				var shades: Array = []
				for v in (b.ramp if b.get("ramp") != null else ["#1c2030", "#3a4a66", "#6e86a8", "#a8c0dc", "#e8f2ff"]):
					shades.append(COLOR.hex(v))
				var n := shades.size()
				var cx := MATH.jround(b.x)
				var cy := MATH.jround(b.y)
				var r := int(ceil(b.s)) + 1
				for py in range(-r, r + 1):
					for px in range(-r, r + 1):
						var u: float = (px + 0.5) * ca + (py + 0.5) * sa
						var v: float = -(px + 0.5) * sa + (py + 0.5) * ca
						var dist: float = absf(u) / b.s + absf(v) / (b.s * 0.62)
						if dist > 1.3:
							continue
						var c: int
						if dist > 1.0:
							c = shades[0]
						elif v < 0.0:
							c = shades[n - 1] if u < 0.0 else shades[n - 2]
						else:
							c = shades[n - 3] if u < 0.0 else shades[maxi(1, n - 4)]
						p.dot(cx + px, cy + py, c, alpha)

class Lights extends RefCounted:
	const COLOR = preload("res://addons/pixelfx/core/color.gd")

	var list: Array = []

	func add(x: float, y: float, r: float, color, k: float, life: float) -> void:
		list.append({ x = x, y = y, r = r, color = COLOR.hex(color), k = k, life = life, max = life })

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var l: Dictionary = list[i]
			l.life -= dt
			if l.life <= 0.0:
				list.remove_at(i)

	func draw(p) -> void:
		for l in list:
			var k: float = l.life / l.max
			p.glow(l.x, l.y, l.r * (0.55 + 0.45 * k), l.color, l.k * k * k)

static func sparkle(p, x: float, y: float, arm: float, c, tip = null, k := 0.6) -> void:
	if tip == null:
		tip = c
	var n := int(MATH.jround(arm))
	if n < 1:
		return
	var X := int(floor(x))
	var Y := int(floor(y))
	for d in range(1, n + 1):
		var cc = tip if d > n * 0.6 else c
		for e in CROSS:
			p.px(X + e[0] * d, Y + e[1] * d, cc)
	if n >= 3:
		for e in DIAG:
			p.px(X + e[0], Y + e[1], c)
	if n >= 6:
		for e in DIAG:
			p.px(X + e[0] * 2, Y + e[1] * 2, tip)
	p.px(X, Y, COLOR.WHITE)
	p.glow(x, y, 4.0 + n * 2.0, c, k)

static func flare(p, x: float, y: float, L: float, k: float, ramp: Array) -> void:
	if L < 1.0:
		return
	var shades := COLOR.ramp(ramp)
	var n := shades.size()
	for i in 8:
		var an := (i * PI) / 4.0
		var ray := L if i % 4 == 0 else (L * 0.6 if i % 2 == 0 else L * 0.3)
		var ca := MATH.cos(an)
		var sa := MATH.sin(an)
		var d := 0.0
		while d <= ray:
			var u := d / ray
			p.dot(x + ca * d, y + sa * d, COLOR.WHITE if u < 0.35 else (shades[n - 2] if u < 0.7 else shades[n - 3]), 1.0 if u < 0.6 else k * 1.5 * (1.0 - u) + 0.2)
			d += 0.5

static func band_half(p, cx: float, cy: float, r: float, sy: float, th: float, k: float, ramp: Array, half_mode := 0, hot := false) -> void:
	if r <= 0.0 or k <= 0.0:
		return
	var shades := COLOR.ramp(ramp)
	var n := shades.size()
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped and n >= 4:
		var nat = p._get_nat()
		if nat != null:
			var sp := PackedInt32Array()
			sp.resize(n)
			for si in n:
				sp[si] = int(shades[si])
			nat.sim_band(p.C, sp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, cx, cy, r, sy, th, k, half_mode, hot)
			return
	var keep: Variant = null
	if half_mode < 0:
		keep = func(g: float) -> bool: return MATH.sin(g) < 0.0
	elif half_mode > 0:
		keep = func(g: float) -> bool: return MATH.sin(g) >= 0.0
	band(p, cx, cy, r, sy, th, k, ramp, keep, hot)

static func band(p, cx: float, cy: float, r: float, sy: float, th: float, k: float, ramp: Array, keep = null, hot := false) -> void:
	if r <= 0.0 or k <= 0.0:
		return
	var shades := COLOR.ramp(ramp)
	var n := shades.size()
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped and n >= 4:
		var nat = p._get_nat()
		if nat != null:
			var half_mode := 99
			if keep == null:
				half_mode = 0
			else:
				var k0 := bool(keep.call(0.0))
				var k1 := bool(keep.call(0.5))
				var k2 := bool(keep.call(2.5))
				var k3 := bool(keep.call(3.5))
				var k4 := bool(keep.call(5.5))
				if not k0 and not k1 and not k2 and k3 and k4:
					half_mode = -1
				elif k0 and k1 and k2 and not k3 and not k4:
					half_mode = 1
				elif k0 and k1 and k2 and k3 and k4:
					half_mode = 0
				elif not k0 and not k1 and not k2 and not k3 and not k4:
					return
			if half_mode != 99:
				var sp := PackedInt32Array()
				sp.resize(n)
				for si in n:
					sp[si] = int(shades[si])
				nat.sim_band(p.C, sp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, cx, cy, r, sy, th, k, half_mode, hot)
				return
	var m := int(ceil(r * MATH.TAU * 1.2))
	for j in m:
		var ang := (float(j) / m) * MATH.TAU
		var ca := MATH.cos(ang)
		var sa := MATH.sin(ang)
		if keep != null and not bool(keep.call(ang)):
			continue
		var o := th
		while o >= 0.0:
			var u := o / th
			var c: int
			if u < 0.15:
				c = COLOR.WHITE if hot else shades[n - 1]
			elif u < 0.4:
				c = shades[n - 2]
			elif u < 0.7:
				c = shades[n - 3]
			else:
				c = shades[n - 4]
			p.dot(cx + ca * (r - o), cy + sa * (r - o) * sy, c, k * (1.2 if u < 0.4 else 1.15 - u))
			o -= 0.5

static func crystal(p, x: float, base: float, h: float, w: float, lean: float, ramp: Array, opts := {}) -> void:
	if h < 1.5:
		return
	var shades := COLOR.ramp(ramp)
	var n := shades.size()
	var alpha: float = opts.get("a") if opts.get("a") != null else 1.0
	var glint: float = opts.get("glint") if opts.get("glint") != null else -1.0
	var white := bool(opts.get("white", false))
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var sp := PackedInt32Array()
			sp.resize(n)
			for si in n:
				sp[si] = int(shades[si])
			nat.sim_crystal(p.C, sp, n, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, x, base, h, w, lean, alpha, glint, white)
			return
	var shade_of := func(i: int) -> int: return shades[maxi(0, n - 1 - i)]
	var top := base - h
	var ridge0 := x - w * 0.14
	var inside := func(px: float, py: float) -> bool:
		var u: float = (base - (py + 0.5)) / h
		return u >= 0.0 and u <= 1.0 and absf(px + 0.5 - (x + lean * u)) <= (w / 2.0) * (1.0 - u) + 0.35
	for py in range(int(floor(top)) - 1, int(ceil(base))):
		for px in range(int(floor(x - w / 2.0 - absf(lean) - 2.0)), int(ceil(x + w / 2.0 + absf(lean) + 2.0)) + 1):
			if not bool(inside.call(px, py)):
				if bool(inside.call(px - 1, py)) or bool(inside.call(px + 1, py)) or bool(inside.call(px, py + 1)) or (bool(inside.call(px, py - 1)) and py < base - 1.0):
					p.dot(px, py, shades[0], alpha)
				continue
			if bool(opts.get("white", false)):
				p.dot(px, py, COLOR.WHITE, alpha)
				continue
			var u: float = (base - (py + 0.5)) / h
			var rx := ridge0 + (x + lean - ridge0) * u
			var axis: float = x + lean * u
			var hw: float = (w / 2.0) * (1.0 - u) + 0.35
			var fx := px + 0.5
			var col: int
			if u > 0.9:
				col = COLOR.WHITE
			elif absf(fx - rx) < 0.55:
				col = shade_of.call(1)
			elif fx < rx:
				col = shade_of.call(1) if fx - (axis - hw) < 1.0 else (shade_of.call(2) if (fx - (axis - hw)) / maxf(1.0, rx - (axis - hw)) > 0.55 else shade_of.call(3))
			else:
				col = shade_of.call(mini(n - 2, 6)) if axis + hw - fx < 1.2 else (shade_of.call(5) if (fx - rx) / maxf(1.0, axis + hw - rx) > 0.5 else shade_of.call(4))
			if glint >= 0.0 and fx <= rx + 0.6:
				var g := absf(u - glint)
				if g < 0.05:
					col = COLOR.WHITE
				elif g < 0.1:
					col = shade_of.call(1)
			p.dot(px, py, col, alpha)
