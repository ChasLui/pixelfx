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

	var D: float
	var ground: Callable
	var box = null
	var ps
	var specs: Array = []

	func _init(period: float, opts := {}) -> void:
		D = period
		ground = opts.get("ground") if opts.get("ground") != null else func(_x: float) -> float: return INF
		box = opts.get("box")
		var po := { ground = ground }
		if opts.get("sparks") != null:
			po.sparks = opts.get("sparks")
		if opts.get("haze") != null:
			po.haze = opts.get("haze")
		ps = SIM.Particles.new(po)

	func add(born: float, k: int, x: float, y: float, vx: float, vy: float, life: float, col = C.WHITE, size := 1.0, flag := 0) -> void:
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
		var q := { k = s.k, x = s.x, y = s.y, vx = s.vx, vy = s.vy, life = s.life, max = s.life, col = s.col, size = s.size, seed = s.seed, delay = 0.0, flag = s.flag, hops = 0 }
		var a := 0.0
		while a < age - 1e-9:
			var dt: float = minf(STEP, age - a)
			_move(q, dt, a)
			a += dt
			q.life -= dt
			if q.life <= 0.0:
				if q.k != SIM.P.FIRE or (q.flag & SIM.PF.SMOKES) == 0:
					return null
				var big: bool = (q.flag & SIM.PF.BIG) != 0
				var L: float = (1.3 + RNG.rand(s.seed * 7.0, 1)) if big else (0.8 + RNG.rand(s.seed * 7.0, 1) * 0.6)
				q.k = SIM.P.SMOKE
				q.vx = q.vx * 0.6
				q.vy = q.vy * 0.6 - 6.0
				q.life = L
				q.max = L
				q.col = 0
				q.size = q.size * (0.85 if big else 0.7)
				q.flag = SIM.PF.BIG if big else 0
		if box != null:
			var b: Array = box
			if q.x < b[0] or q.x > b[2] or q.y < b[1] or q.y > b[3]:
				return null
		return q

	func at(t: float) -> Variant:
		var list := []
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
