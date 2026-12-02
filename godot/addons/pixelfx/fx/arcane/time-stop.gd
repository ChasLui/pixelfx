extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Time stop",
	desc = "A clock face springs open, ticks slower and slower, freezes drained of colour, cracks, then shatters into falling shards.",
	tags = ["arcane", "time", "clock", "freeze", "stop", "shatter", "magic", "one-shot"],
	size = Vector2i(196, 136),
	origin = Vector2i(98, 118),
	duration = 3.6,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 14,
	},
}

const CY := -42.0
const RC := 26.0
const OPEN := 0.3
const FREEZE := 1.75
const CRACK := 2.2
const SHATTER := 2.42
const TICKS := [0.36, 0.46, 0.57, 0.7, 0.85, 1.03, 1.24, 1.49]

static func _hand(t: float) -> float:
	var a := 0.0
	for tk in TICKS:
		if t > tk:
			a += M.ease("outBack", M.clamp((t - tk) / 0.07), 3.0)
	return -PI / 2.0 + a * (M.TAU / 12.0)

static func _flow(t: float) -> float:
	return 1.0 if t < OPEN else M.pow(maxf(0.0, 1.0 - (t - OPEN) / (FREEZE - OPEN)), 1.6)

static func _clock_time(t: float) -> float:
	var s := 0.0
	var u := 0.0
	var limit := minf(t, FREEZE)
	while u < limit:
		s += _flow(u) / 120.0
		u += 1.0 / 120.0
	return s

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const CY := -42.0
	const RC := 26.0
	const OPEN := 0.3
	const FREEZE := 1.75
	const CRACK := 2.2
	const SHATTER := 2.42
	const TICKS := [0.36, 0.46, 0.57, 0.7, 0.85, 1.03, 1.24, 1.49]

	var F: Array
	var G: Array
	var R: RNG.Rng
	var ps
	var bits
	var lights
	var motes := []
	var cracks := []
	var ix := 0.0
	var iy := 0.0
	var t := 0.0
	var tc := 0.0
	var ticked := 0
	var shattered := false
	var frozen := false

	static func _hand(t: float) -> float:
		var a := 0.0
		for tk in TICKS:
			if t > tk:
				a += M.ease("outBack", M.clamp((t - tk) / 0.07), 3.0)
		return -PI / 2.0 + a * (M.TAU / 12.0)

	static func _flow(t: float) -> float:
		return 1.0 if t < OPEN else M.pow(maxf(0.0, 1.0 - (t - OPEN) / (FREEZE - OPEN)), 1.6)

	static func _clock_time(t: float) -> float:
		var s := 0.0
		var u := 0.0
		var limit := minf(t, FREEZE)
		while u < limit:
			s += _flow(u) / 120.0
			u += 1.0 / 120.0
		return s

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		G = []
		for c in F:
			var l: float = C.luma(c) * 255.0
			G.append(C.rgb(l * 0.92, l * 0.96, minf(255.0, l * 1.06)))
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, F[6], F[5], F[4]] })
		bits = SIM.Bits.new({ ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		for i in 14:
			var a := R.range(0, M.TAU)
			var rr := RC + R.range(5, 14)
			var w := R.range(1.4, 2.6) * (1 if i % 2 else -1)
			var tilt := R.range(-0.5, 0.5)
			var col = R.pick([C.WHITE, F[6], F[5]])
			motes.append({ a = a, r = rr, w = w, tilt = tilt, c = col })
		ix = R.range(-6, 6)
		iy = R.range(-6, 6)
		for i in 7:
			_walk(ix, iy, (float(i) / 7.0) * M.TAU + R.range(-0.3, 0.3), 16.0, 0)

	func _walk(x: float, y: float, a: float, len: float, depth: int) -> void:
		var pts := [[x, y]]
		for _s in int(len):
			a += R.range(-0.55, 0.55)
			x += M.cos(a) * R.range(1.6, 2.6)
			y += M.sin(a) * R.range(1.6, 2.6)
			if sqrt(x * x + y * y) > RC - 0.5:
				break
			pts.append([x, y])
			if depth < 1 and pts.size() > 3 and R.chance(0.14):
				_walk(x, y, a + R.sign_r() * R.range(0.6, 1.1), len / 2.0, depth + 1)
		cracks.append(pts)

	func _face(p, K: Array, s: float, cracked: float) -> void:
		var cy := CY
		var r := RC * s
		if r < 1:
			return
		p.disc(0, cy, r, K[1], func(d: float, _a: float) -> float: return 0.3 + 0.35 * d * d)
		p.ring(0, cy, r + 0.5, 1.0, K[6])
		p.ring(0, cy, r - 1.5, 1.0, K[4])
		p.ring(0, cy, r + 2.0, 1.0, K[3], 0.6)
		for i in 60:
			var a := (float(i) / 60.0) * M.TAU
			if i % 5:
				p.dot(M.cos(a) * (r - 3.5), cy + M.sin(a) * (r - 3.5), K[4], 0.8)
			else:
				var quarter := i % 15 == 0
				var r0 := r - (8.0 if quarter else 6.5)
				p.line(M.cos(a) * r0, cy + M.sin(a) * r0, M.cos(a) * (r - 3.0), cy + M.sin(a) * (r - 3.0), K[7] if quarter else K[6])
		p.ring(0, cy, r * 0.3, 1.0, K[4], 0.8)
		var ha := -PI / 2.0 + (_hand(t) + PI / 2.0) / 12.0 + 0.9
		var sa := _hand(t) + (M.sin(t * 70.0) * 0.012 if frozen else 0.0)
		p.beam(0, cy, M.cos(ha) * r * 0.48, cy + M.sin(ha) * r * 0.48, 2.6, func(_u: float, v: float) -> int: return K[6] if v < 0.5 else K[4])
		p.line(-M.cos(sa) * 5, cy - M.sin(sa) * 5, M.cos(sa) * (r - 4), cy + M.sin(sa) * (r - 4), func(u: float, _v: float) -> int: return K[7] if u > 0.75 else K[6])
		p.line(-M.cos(sa) * 5 + 0.5, cy - M.sin(sa) * 5, -M.cos(sa) * 2, cy - M.sin(sa) * 2, K[5])
		p.circle(0, cy, 2.2, K[5])
		p.circle(0, cy, 1.2, K[7])
		if cracked > 0:
			for pts in cracks:
				var n := int(floor(pts.size() * cracked))
				for i in n:
					var pt: Array = pts[i]
					var fresh := i > n - 3 and cracked < 1.0
					p.px(pt[0], cy + pt[1], C.WHITE if fresh else K[7])
					if not fresh:
						p.px(pt[0], cy + pt[1] - 1, K[2])

	func _draw_mote(p, m: Dictionary, back: bool) -> void:
		var a: float = m.a + m.w * tc
		var z := M.sin(a)
		if (z < 0.0) != back:
			return
		var x: float = M.cos(a) * m.r
		var y: float = CY + M.cos(a) * m.r * m.tilt + z * m.r * 0.3
		var cold := t >= FREEZE
		var v: float = _flow(t) * m.w
		var c: int = G[6] if cold else m.c
		p.dot(x, y, c, 0.6 if back else 1.0)
		if absf(v) > 0.2:
			for k in range(1, 4):
				var b: float = a - signf(m.w) * k * 0.05 * minf(1.0, absf(v))
				p.dot(M.cos(b) * m.r, CY + M.cos(b) * m.r * m.tilt + M.sin(b) * m.r * 0.3, F[5] if k < 2 else F[4], (0.5 if back else 0.9) * (1.0 - k / 4.0))
		if not back:
			p.glow(x, y, 5.0, G[6] if cold else F[6], 0.3)

	func update(dt: float) -> void:
		t += dt
		tc = _clock_time(t)
		while ticked < TICKS.size() and t >= TICKS[ticked]:
			ticked += 1
			var a := _hand(t + 0.1)
			lights.add(M.cos(a) * (RC - 4), CY + M.sin(a) * (RC - 4), 22.0, F[6], 0.6, 0.12)
			var px := M.cos(a) * (RC + 1)
			var py := CY + M.sin(a) * (RC + 1)
			for _i in 3:
				var vx := M.cos(a) * 30.0 + R.range(-15, 15)
				var vy := M.sin(a) * 30.0 + R.range(-15, 15)
				var life := R.range(0.2, 0.4)
				var col = R.pick([C.WHITE, F[6]])
				var sz := R.range(0.7, 1.3)
				ps.spawn(SIM.P.STAR, px, py, vx, vy, life, col, sz)
		if not frozen and t >= FREEZE:
			frozen = true
			lights.add(0, CY, 70.0, C.WHITE, 0.7, 0.2)
		if not shattered and t >= SHATTER:
			shattered = true
			lights.add(0, CY, 80.0, C.WHITE, 0.8, 0.16)
			lights.add(0, CY, 100.0, F[5], 0.6, 0.6)
			for _i in 64:
				var a := R.range(0, M.TAU)
				var d := R.range(0, RC)
				var x := M.cos(a) * d
				var y := CY + M.sin(a) * d
				var sp := R.range(40, 140)
				var dx := x - ix
				var dy := y - CY - iy
				var l := sqrt(dx * dx + dy * dy)
				if l == 0.0:
					l = 1.0
				var vx := (dx / l) * sp + R.range(-25, 25)
				var vy := (dy / l) * sp * 0.7 - R.range(40, 120)
				var life := R.range(0.8, 1.15)
				var rot := R.range(0, M.TAU)
				var va := R.range(-22, 22)
				var sz := R.range(1.5, 3.6)
				var col = R.pick([G[7], G[6], G[6], G[5]])
				bits.add({ kind = SIM.B.SHARD, x = x, y = y, vx = vx, vy = vy, g = 0.9, drag = 0.5, bounce = 0.25, life = life, a = rot, va = va, s = sz, c = col })
			for _i in 10:
				var a := R.range(0, M.TAU)
				var sp := R.range(40, 110)
				var vx := M.cos(a) * sp
				var vy := M.sin(a) * sp * 0.6 - R.range(60, 130)
				var life := R.range(0.9, 1.15)
				var rot := R.range(0, M.TAU)
				var va := R.range(-14, 14)
				var sz := R.range(1.6, 3.0)
				bits.add({ kind = SIM.B.CHUNK, x = M.cos(a) * RC * 0.6, y = CY + M.sin(a) * RC * 0.6, vx = vx, vy = vy, g = 1.0, drag = 0.4, bounce = 0.3, life = life, a = rot, va = va, s = sz, ramp = [G[1], G[3], G[4], G[6], G[7]] })
			for i in 26:
				var a := R.range(0, M.TAU)
				var sp := R.range(30, 110)
				var kind: int = SIM.P.STAR if i % 2 else SIM.P.MOTE
				var life := R.range(0.4, 0.8)
				var col = R.pick([C.WHITE, F[6], F[5]])
				var sz := R.range(0.8, 1.8)
				ps.spawn(kind, 0, CY, M.cos(a) * sp, M.sin(a) * sp, life, col, sz)
			for _i in 18:
				var a := R.range(0, M.TAU)
				var sp := R.range(90, 200)
				ps.spawn(SIM.P.SPARK, 0, CY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.45))
			for _i in 12:
				var a := R.range(0, M.TAU)
				var d := R.range(0, RC * 0.8)
				var vx := M.cos(a) * R.range(10, 40)
				var vy := M.sin(a) * R.range(10, 30) - R.range(5, 20)
				var life := R.range(0.6, 1.0)
				var col: int = G[5] if R.chance(0.5) else F[4]
				var sz := R.range(3, 6)
				ps.spawn(SIM.P.VAPOUR, M.cos(a) * d, CY + M.sin(a) * d, vx, vy, life, col, sz)
		bits.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		var k := M.smooth(0, OPEN, t) * (1.0 - M.smooth(SHATTER, SHATTER + 0.5, t))
		var cold := t >= FREEZE
		if k > 0:
			p.glow(0, -1, 40.0, G[5] if cold else F[4], 0.25 * k)
		if t < SHATTER:
			for m in motes:
				_draw_mote(p, m, true)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		var cold := t >= FREEZE
		var s := M.ease("outBack", t / OPEN, 2.6) if t < OPEN else 1.0
		if t < SHATTER:
			var white := (t >= FREEZE and t < FREEZE + 0.06) or t >= SHATTER - 0.05
			var K: Array
			if white:
				K = []
				for _i in G.size():
					K.append(C.WHITE)
			elif cold:
				K = G
			else:
				K = F
			_face(p, K, s, M.clamp((t - CRACK) / 0.18))
			p.glow(0, CY, RC * 1.9, G[5] if cold else F[4], 0.32 * s)
			p.glow_ring(0, CY, RC, 7.0, G[6] if cold else F[5], 0.28 * s)
			for m in motes:
				_draw_mote(p, m, false)
		if t < 0.35:
			var q := t / 0.35
			p.ring(0, CY, RC * (0.4 + 1.2 * M.ease("outCubic", q)), maxf(1.0, 3.0 * (1.0 - q)), C.WHITE if q < 0.3 else F[6], 1.2 - q)
			if q < 0.5:
				SIM.flare(p, 0, CY, 26.0 * (1.0 - q * 2.0) + 2.0, 1.0 - q * 2.0, F)
		if t < SHATTER:
			for tk in TICKS:
				if t < tk:
					continue
				var q := (tc - _clock_time(tk)) / 0.32
				if q >= 1:
					continue
				p.ring(0, CY, RC + 3.0 + 24.0 * M.ease("outCubic", q), 1.0, G[5] if cold else F[5], (0.6 if cold else 0.8) * M.pow(1.0 - q, 1.6))
		if t >= SHATTER and t < SHATTER + 0.2:
			var q := (t - SHATTER) / 0.2
			SIM.flare(p, 0, CY, 34.0 * (1.0 - q) + 2.0, 1.0 - q, F)
			p.ring(0, CY, RC + 30.0 * M.ease("outCubic", q), maxf(1.0, 3.0 * (1.0 - q)), C.WHITE, 1.2 - q)
		bits.draw(p)
		ps.draw(p)
		lights.draw(p)
