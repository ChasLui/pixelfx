extends RefCounted

const SIM = preload("res://addons/pixelfx/core/sim.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const STEP := 1.0 / 240.0

static func jmod(x: float, m: float) -> float:
	return fmod(fmod(x, m) + m, m)

class Ghosts extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const FX = preload("res://addons/pixelfx/core/fx.gd")

	var D: float
	var ground: Callable
	var box = null
	var ps
	var specs: Array = []
	var _const_ground := false
	var _g_val := INF
	var _packed := false
	var _max_out := 0
	var _born := PackedFloat64Array()
	var _k := PackedInt32Array()
	var _x := PackedFloat64Array()
	var _y := PackedFloat64Array()
	var _vx := PackedFloat64Array()
	var _vy := PackedFloat64Array()
	var _life := PackedFloat64Array()
	var _col := PackedInt32Array()
	var _sz := PackedFloat64Array()
	var _sd := PackedFloat64Array()
	var _flag := PackedInt32Array()
	var _out_i := PackedInt32Array()
	var _out_f := PackedFloat64Array()
	var _pf := PackedFloat64Array()

	func _init(period: float, opts := {}) -> void:
		D = period
		ground = opts.get("ground") if opts.get("ground") != null else func(_x: float) -> float: return INF
		var g0: float = ground.call(0.0)
		if g0 == ground.call(-123.4) and g0 == ground.call(567.8):
			_const_ground = true
			_g_val = g0
		box = opts.get("box")
		var po := { ground = ground }
		if opts.get("sparks") != null:
			po.sparks = opts.get("sparks")
		if opts.get("haze") != null:
			po.haze = opts.get("haze")
		ps = SIM.Particles.new(po)

	func add(born: float, k: int, x: float, y: float, vx: float, vy: float, life: float, col = C.WHITE, size := 1.0, flag := 0) -> void:
		_packed = false
		var n := specs.size()
		var seed: float = RNG.rand(n, 41) * 100.0
		if k == SIM.P.STAR:
			var m := int(ceil((8.0 * D) / M.TAU))
			var fq := (M.TAU * m) / D - 8.0
			if fq < 5.0:
				seed = fq + 5.0 * int(floor(RNG.rand(n, 43) * 19.0))
		specs.append({ born = fmod(fmod(born, D) + D, D), k = k, x = x, y = y, vx = vx, vy = vy, life = life, col = C.hex(col) if col else 0, size = size, flag = flag, seed = seed })

	func _move(q: Dictionary, dt: float, age: float) -> void:
		match q.k:
			SIM.P.FIRE:
				q.vy -= 95.0 * dt
				q.vx += M.sin(age * 17.0 + q.seed) * 30.0 * dt
				q.vx -= q.vx * 5.0 * dt
				q.vy -= q.vy * 3.2 * dt
			SIM.P.GRIT:
				q.vy += SIM.GRAVITY * dt
				q.vx -= q.vx * 0.8 * dt
				var g: float = ground.call(q.x)
				var ny: float = q.y + q.vy * dt
				q.x += q.vx * dt
				if q.vy > 0.0 and q.y <= g and ny >= g:
					q.y = g - 0.25
					var hops: int = q.hops
					q.hops = hops + 1
					if q.vy > 130.0 and RNG.rand(q.seed * 1000.0, hops) < 0.4:
						q.vy = -q.vy * 0.25
						q.vx = q.vx * 0.5
					else:
						q.vx = 0.0
						q.vy = 0.0
						q.life = minf(q.life, 0.5)
				else:
					q.y = ny
				return
			SIM.P.SPARK:
				q.vy += SIM.GRAVITY * 0.45 * dt
				q.vx -= q.vx * 2.2 * dt
				q.vy -= q.vy * 2.2 * dt
				var gs: float = ground.call(q.x)
				var ns: float = q.y + q.vy * dt
				q.x += q.vx * dt
				if q.vy > 0.0 and q.y <= gs and ns >= gs:
					q.vy = -q.vy * 0.45
					q.vx *= 0.7
					q.y = gs - 0.25
				else:
					q.y = ns
				return
			SIM.P.STREAK:
				q.vx += q.vx * 3.0 * dt
				q.vy += q.vy * 3.0 * dt
			SIM.P.FLAKE:
				q.vx -= q.vx * 2.2 * dt
				q.vy -= q.vy * 2.2 * dt - 35.0 * dt
				q.x += M.sin(age * 2.5 + q.seed) * 7.0 * dt
			SIM.P.EMBER:
				q.vy += (-30.0 + M.sin(age * 3.0 + q.seed) * 20.0) * dt
				q.vx += M.cos(age * 2.3 + q.seed) * 45.0 * dt
				q.vx -= q.vx * 1.6 * dt
				q.vy -= q.vy * 1.6 * dt
			SIM.P.SMOKE:
				var big: bool = (q.flag & SIM.PF.BIG) != 0
				q.vy -= (23.0 if big else 16.0) * dt
				q.vx += M.sin(age * 1.3 + q.seed) * 8.0 * dt
				q.vx -= q.vx * 1.6 * dt
				q.vy -= q.vy * 1.2 * dt
			SIM.P.MOTE:
				q.vx -= q.vx * 0.6 * dt
				q.vy -= q.vy * 0.6 * dt
			_:
				var drag := 4.0 if SIM.soft_kind(q.k) else 1.6
				q.vx -= q.vx * drag * dt
				q.vy -= q.vy * drag * dt + 5.0 * dt
		q.x += q.vx * dt
		q.y += q.vy * dt

	func state(s: Dictionary, age: float) -> Variant:
		var k: int = s.k
		var x: float = s.x
		var y: float = s.y
		var vx: float = s.vx
		var vy: float = s.vy
		var life: float = s.life
		var max_life: float = life
		var col: int = s.col
		var sz: float = s.size
		var sd: float = s.seed
		var flag: int = s.flag
		var hops: int = 0
		var a := 0.0
		var grav := SIM.GRAVITY
		var k_fire: int = SIM.P.FIRE
		var k_grit: int = SIM.P.GRIT
		var k_spark: int = SIM.P.SPARK
		var k_streak: int = SIM.P.STREAK
		var k_flake: int = SIM.P.FLAKE
		var k_ember: int = SIM.P.EMBER
		var k_smoke: int = SIM.P.SMOKE
		var k_mote: int = SIM.P.MOTE
		var pf_smokes: int = SIM.PF.SMOKES
		var pf_big: int = SIM.PF.BIG
		while a < age - 1e-9:
			var dt: float = age - a
			if dt > STEP:
				dt = STEP
			if k == k_fire:
				vy -= 95.0 * dt
				vx += sin(a * 17.0 + sd) * 30.0 * dt
				vx -= vx * 5.0 * dt
				vy -= vy * 3.2 * dt
				x += vx * dt
				y += vy * dt
			elif k == k_smoke:
				var big_s: bool = (flag & pf_big) != 0
				vy -= (23.0 if big_s else 16.0) * dt
				vx += sin(a * 1.3 + sd) * 8.0 * dt
				vx -= vx * 1.6 * dt
				vy -= vy * 1.2 * dt
				x += vx * dt
				y += vy * dt
			elif k == k_spark:
				vy += grav * 0.45 * dt
				vx -= vx * 2.2 * dt
				vy -= vy * 2.2 * dt
				var gs: float = ground.call(x)
				var ns: float = y + vy * dt
				x += vx * dt
				if vy > 0.0 and y <= gs and ns >= gs:
					vy = -vy * 0.45
					vx *= 0.7
					y = gs - 0.25
				else:
					y = ns
			elif k == k_ember:
				vy += (-30.0 + sin(a * 3.0 + sd) * 20.0) * dt
				vx += cos(a * 2.3 + sd) * 45.0 * dt
				vx -= vx * 1.6 * dt
				vy -= vy * 1.6 * dt
				x += vx * dt
				y += vy * dt
			elif k == k_mote:
				vx -= vx * 0.6 * dt
				vy -= vy * 0.6 * dt
				x += vx * dt
				y += vy * dt
			elif k == k_streak:
				vx += vx * 3.0 * dt
				vy += vy * 3.0 * dt
				x += vx * dt
				y += vy * dt
			elif k == k_flake:
				vx -= vx * 2.2 * dt
				vy -= vy * 2.2 * dt - 35.0 * dt
				x += sin(a * 2.5 + sd) * 7.0 * dt
				x += vx * dt
				y += vy * dt
			elif k == k_grit:
				vy += grav * dt
				vx -= vx * 0.8 * dt
				var g: float = ground.call(x)
				var ny: float = y + vy * dt
				x += vx * dt
				if vy > 0.0 and y <= g and ny >= g:
					y = g - 0.25
					var h0: int = hops
					hops = h0 + 1
					if vy > 130.0 and RNG.rand(sd * 1000.0, h0) < 0.4:
						vy = -vy * 0.25
						vx = vx * 0.5
					else:
						vx = 0.0
						vy = 0.0
						life = minf(life, 0.5)
				else:
					y = ny
			else:
				var drag := 4.0 if SIM.soft_kind(k) else 1.6
				vx -= vx * drag * dt
				vy -= vy * drag * dt + 5.0 * dt
				x += vx * dt
				y += vy * dt
			a += dt
			life -= dt
			if life <= 0.0:
				if k != k_fire or (flag & pf_smokes) == 0:
					return null
				var big: bool = (flag & pf_big) != 0
				var L: float = (1.3 + RNG.rand(sd * 7.0, 1)) if big else (0.8 + RNG.rand(sd * 7.0, 1) * 0.6)
				k = k_smoke
				vx = vx * 0.6
				vy = vy * 0.6 - 6.0
				life = L
				max_life = L
				col = 0
				sz = sz * (0.85 if big else 0.7)
				flag = pf_big if big else 0
		if box != null:
			var b: Array = box
			if x < b[0] or x > b[2] or y < b[1] or y > b[3]:
				return null
		return { k = k, x = x, y = y, vx = vx, vy = vy, life = life, max = max_life, col = col, size = sz, seed = sd, delay = 0.0, flag = flag, hops = hops }

	func _pack_specs() -> void:
		var n := specs.size()
		_born.resize(n)
		_k.resize(n)
		_x.resize(n)
		_y.resize(n)
		_vx.resize(n)
		_vy.resize(n)
		_life.resize(n)
		_col.resize(n)
		_sz.resize(n)
		_sd.resize(n)
		_flag.resize(n)
		var mo := 0
		var k_fire: int = SIM.P.FIRE
		var pf_smokes: int = SIM.PF.SMOKES
		for i in n:
			var s: Dictionary = specs[i]
			_born[i] = float(s.born)
			var sk: int = int(s.k)
			var sf: int = int(s.flag)
			var sl: float = float(s.life)
			_k[i] = sk
			_x[i] = float(s.x)
			_y[i] = float(s.y)
			_vx[i] = float(s.vx)
			_vy[i] = float(s.vy)
			_life[i] = sl
			_col[i] = int(s.col)
			_sz[i] = float(s.size)
			_sd[i] = float(s.seed)
			_flag[i] = sf
			var span: float = (sl + 2.4) if (sk == k_fire and (sf & pf_smokes) != 0) else sl
			mo += int(ceil(span / D)) + 1
		_max_out = maxi(1, mo)
		_out_i.resize(_max_out * 4)
		_out_f.resize(_max_out * 8)
		_pf.resize(7)
		_packed = true

	func at(t: float) -> Variant:
		var list := []
		if _const_ground and not specs.is_empty():
			var nat = FX.native()
			if nat != null:
				if not _packed:
					_pack_specs()
				_pf[0] = t
				_pf[1] = D
				_pf[2] = _g_val
				var has_box := box != null
				if has_box:
					var b: Array = box
					_pf[3] = float(b[0])
					_pf[4] = float(b[1])
					_pf[5] = float(b[2])
					_pf[6] = float(b[3])
				var cnt: int = nat.scifi_ghosts_at(_born, _k, _x, _y, _vx, _vy, _life, _col, _sz, _sd, _flag, specs.size(), _out_i, _out_f, _max_out, _pf, has_box)
				list.resize(cnt)
				for i in cnt:
					var io := i * 4
					var fo := i * 8
					list[i] = { k = _out_i[io], x = _out_f[fo], y = _out_f[fo + 1], vx = _out_f[fo + 2], vy = _out_f[fo + 3], life = _out_f[fo + 4], max = _out_f[fo + 5], col = _out_i[io + 1], size = _out_f[fo + 6], seed = _out_f[fo + 7], delay = 0.0, flag = _out_i[io + 2], hops = _out_i[io + 3] }
				ps.list = list
				ps.t = t
				return ps
		for s in specs:
			var span: float = (s.life + 2.4) if (s.k == SIM.P.FIRE and (s.flag & SIM.PF.SMOKES) != 0) else s.life
			var age: float = fmod(fmod(t - s.born, D) + D, D)
			while age < span:
				var q = state(s, age)
				if q != null:
					list.append(q)
				age += D
		ps.list = list
		ps.t = t
		return ps

static func flash(p, t: float, t0: float, x: float, y: float, r: float, c, k: float, life: float) -> void:
	var a := t - t0
	if a < 0.0 or a >= life:
		return
	var q := 1.0 - a / life
	p.glow(x, y, r * (0.55 + 0.45 * q), c, k * q * q)

static func since(t: float, t0: float, D: float) -> float:
	return fmod(fmod(t - t0, D) + D, D)

static func stroke_arc(p, pts: Array, cols: Array, k := 1.0, w := 1.0) -> void:
	if pts.size() >= 2 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var np := pts.size()
			var pf := PackedFloat64Array()
			pf.resize(np * 2)
			for i in np:
				pf[i * 2] = float(pts[i][0])
				pf[i * 2 + 1] = float(pts[i][1])
			var sp: int = nat.khss_scifi_stroke_arc(p.C, p.L, p._lx0, p._lx1, pf, PackedInt32Array([int(cols[0]), int(cols[1]), int(cols[2])]), PackedInt32Array([p.w, p.h, p.ox, p.oy, np]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, k, w]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var halo: int = cols[0]
	var body: int = cols[1]
	var glow: int = cols[2]
	for pass_i in 3:
		for i in range(1, pts.size()):
			var ax: float = pts[i - 1][0]
			var ay: float = pts[i - 1][1]
			var bx: float = pts[i][0]
			var by: float = pts[i][1]
			var L: float = maxf(1.0, sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)))
			var d := 0.0
			while d <= L:
				var x := ax + ((bx - ax) * d) / L
				var y := ay + ((by - ay) * d) / L
				if pass_i == 0:
					p.circle(x, y, (1.6 if k > 0.6 else 1.1) * w, halo)
				elif pass_i == 1:
					p.circle(x, y, (0.9 if k > 0.6 else 0.6) * w, body)
				elif k > 0.3:
					p.px(x, y, C.WHITE)
				d += 0.5
			if pass_i == 0 and i % 3 == 0:
				p.glow(ax, ay, 9.0 * w, glow, 0.45 * k)
