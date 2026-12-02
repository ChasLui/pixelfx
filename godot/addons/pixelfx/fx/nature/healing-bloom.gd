extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Healing bloom",
	desc = "A sprout pushes up and unfurls, a bud swells and opens round a glowing golden heart in a flare of healing light; its petals lift away one by one as motes.",
	tags = ["nature", "heal", "flower", "plant", "buff", "ground", "one-shot"],
	size = Vector2i(124, 120),
	origin = Vector2i(62, 108),
	duration = 3.3,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0c1a10", "#173a1a", "#24582a", "#357a34", "#52a03e", "#86c84e", "#c4ec7a", "#f4ffd0"],
		petal = ["#4a1a3a", "#a8406e", "#ec8ab0", "#ffd8e8"],
		heart = ["#a8641a", "#f0b42e", "#ffe680", "#fffbe0"],
		seed = 4,
	},
}

const STEM := 0.42
const BUD := 0.75
const OPEN := 1.05
const LIFT := 1.7
const WILT := 2.4
const H := 36.0
const NPET := 6

static func cross(p, x: float, y: float, L: int, C: Array, a: float, glint: bool) -> void:
	var X := int(MATH.jround(x))
	var Y := int(MATH.jround(y))
	for dy in range(-L - 1, L + 2):
		for dx in range(-L - 1, L + 2):
			var ins: bool = (dx == 0 and absi(dy) <= L) or (dy == 0 and absi(dx) <= L)
			if ins:
				p.dot(X + dx, Y + dy, COLOR.WHITE if glint and dx == 0 and dy == 0 else (C[6] if dy < 0 or dx < 0 else C[5]), a)
			elif L > 1 and (cross_ins(dx - 1, dy, L) or cross_ins(dx + 1, dy, L) or cross_ins(dx, dy - 1, L) or cross_ins(dx, dy + 1, L)):
				p.dot(X + dx, Y + dy, C[2], a * 0.8)
	p.glow(x, y, 5 + L * 2, C[6], 0.35 * a)

static func cross_ins(dx: int, dy: int, L: int) -> bool:
	return (dx == 0 and absi(dy) <= L) or (dy == 0 and absi(dx) <= L)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/healing-bloom.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var C: Array
	var Pt: Array
	var Ht: Array
	var R
	var ps
	var lights
	var flying := []
	var glyphs := []
	var petals := []
	var t := 0.0
	var popped := false
	var sprouted := false

	func _init(o: Dictionary) -> void:
		C = COLOR.fit(o.palette, 8)
		Pt = COLOR.fit(o.petal, 4)
		Ht = COLOR.fit(o.heart, 4)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [Ht[3], Ht[2], Ht[1], Ht[0]] })
		lights = SIM.Lights.new()
		for i in NPET:
			petals.append({ az = (float(i) / NPET) * MATH.TAU + 0.3, off = fmod(i * 0.7, 1.0), gone = false, at = LIFT + fmod(i * 0.37, 1.0) * 0.55 })

	func grow() -> float:
		return MATH.ease("outCubic", MATH.clamp(t / STEM)) * (1.0 - MATH.ease("inCubic", MATH.clamp((t - WILT) / 0.6)))

	func sway() -> float:
		return MATH.sin(t * 2.6) * 1.4 * MATH.smooth(0.2, 0.6, t)

	func stem() -> Array:
		var g := grow()
		var pts := []
		for i in 13:
			var s := float(i) / 12.0
			pts.append([MATH.sin(s * 3.2) * 2.2 * s + sway() * s * s, (1.0 - g) * H * 1.1 - s * H])
		return pts

	func open() -> float:
		return MATH.ease("outBack", MATH.clamp((t - BUD) / (OPEN - BUD)), 1.4)

	func petal(p, q: Dictionary, top: Array) -> void:
		var op := open()
		var e := MATH.lerp(0.15, PI / 2.0 - 0.2, op)
		var dx := MATH.sin(e) * MATH.cos(q.az)
		var dz := MATH.sin(e) * MATH.sin(q.az)
		var dy := -MATH.cos(e)
		var L := MATH.lerp(8.0, 12.0, op)
		var ln := L * sqrt(dx * dx + dy * dy)
		var ang := MATH.atan2(dy, dx)
		var back := dz < 0.0
		var cy: float = top[1] - 3.0
		if ln < 1.5:
			return
		LIB.draw_leaf(p, float(top[0]) + dx * L * 0.5, cy + dy * L * 0.5, ln + 1.0, 3.0 + (1.0 - absf(dz)) * 0.8, ang, 0.9 if back else 0.2, [Pt[0], Pt[0], Pt[1], Pt[2]] if back else [Pt[0], Pt[1], Pt[2], Pt[3]])

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		var top: Array = stem()[12]
		var top0: float = top[0]
		var top1: float = top[1]
		if not sprouted:
			sprouted = true
			for i in 8:
				ps.spawn(SIM.P.GRIT, R.range(-3, 3), -1, R.range(-40, 40), -R.range(40, 100), R.range(0.5, 0.8), R.pick([C[2], C[3]]), 1)
			for i in 3:
				ps.spawn(SIM.P.DUST, R.range(-3, 3), -1, R.sign_r() * R.range(10, 30), -R.range(4, 10), R.range(0.4, 0.6), C[3], R.range(1.5, 2.5))
		if t > STEM and t < BUD and R.chance(0.3 * f):
			var a: float = R.range(0, MATH.TAU)
			var d: float = R.range(14, 26)
			var x := top0 + MATH.cos(a) * d
			var y := top1 - 3.0 + MATH.sin(a) * d * 0.8
			ps.spawn(SIM.P.STREAK, x, y, (top0 - x) * 3.4, (top1 - 3.0 - y) * 3.4, R.range(0.18, 0.26), Ht[2] if R.chance(0.5) else C[6])
		if not popped and t >= OPEN - 0.12:
			popped = true
			lights.add(top0, top1 - 3.0, 22, COLOR.WHITE, 0.45, 0.08)
			lights.add(top0, top1 - 3.0, 70, Ht[2], 0.5, 0.8)
			for i in 16:
				var a: float = R.range(0, MATH.TAU)
				var sp: float = R.range(40, 120)
				ps.spawn(SIM.P.MOTE, top0, top1 - 3.0, MATH.cos(a) * sp, MATH.sin(a) * sp - 20, R.range(0.4, 0.8), Ht[3] if R.chance(0.5) else C[7], 0.7)
			for i in 5:
				ps.spawn(SIM.P.STAR, top0 + R.range(-10, 10), top1 - R.range(0, 14), 0, -6, R.range(0.3, 0.6), Ht[3], R.range(1, 2.4), R.range(0, 0.3))
		if t > OPEN and t < WILT and R.chance(0.13 * f):
			glyphs.append({ x = R.range(-22, 22), y = -R.range(2, 36), t0 = t, life = minf(R.range(0.7, 1.1), SELF.META.duration - 0.05 - t), L = 3 if R.chance(0.35) else 2, seed = R.next() * 9.0 })
		if t > OPEN - 0.1 and t < WILT and R.chance(0.35 * f):
			ps.spawn(SIM.P.EMBER, R.range(-20, 20), -R.range(0, 8), R.range(-6, 6), -R.range(25, 55), minf(R.range(0.6, 1.1), SELF.META.duration - 0.05 - t), C[6] if R.chance(0.6) else Ht[2], 2 if R.chance(0.3) else 1)
		for i in range(glyphs.size() - 1, -1, -1):
			if t - float(glyphs[i].t0) > float(glyphs[i].life):
				glyphs.remove_at(i)
		for q in petals:
			if not q.gone and t >= q.at:
				q.gone = true
				var e := PI / 2.0 - 0.15
				var dx := MATH.sin(e) * MATH.cos(q.az)
				var L := 10.0
				var fly := { x = top0 + dx * L * 0.6, y = top1 - 3.0 - MATH.cos(e) * L * 0.6, vx = dx * 30.0 + R.range(-10, 10), vy = -R.range(25, 45), a = MATH.atan2(-MATH.cos(e), dx), va = R.range(-5, 5), fl = 0.0, vf = R.range(5, 9), life = minf(R.range(0.75, 1.0), SELF.META.duration - 0.45 - t), max = 0.0 }
				fly.max = fly.life
				flying.append(fly)
		for i in range(flying.size() - 1, -1, -1):
			var q: Dictionary = flying[i]
			q.life -= dt
			if q.life <= 0.0:
				ps.spawn(SIM.P.STAR, q.x, q.y, 0, -8, minf(0.35, SELF.META.duration - 0.05 - t), Pt[3], 1.8)
				flying.remove_at(i)
				continue
			q.vx -= q.vx * 1.5 * dt
			q.vy -= q.vy * 0.8 * dt + 10.0 * dt
			q.x += q.vx * dt + MATH.sin(q.fl) * 12.0 * dt
			q.y += q.vy * dt
			q.a += q.va * dt
			q.fl += q.vf * dt
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var bloom := MATH.smooth(OPEN - 0.15, OPEN + 0.2, t) * (1.0 - MATH.smooth(WILT - 0.2, WILT + 0.5, t))
		var top: Array = stem()[12]
		var h := 0
		while h < 70:
			p.glow(0, -h, 22, C[5], 0.12 * bloom * (1.0 - h / 80.0))
			h += 7
		var k := MATH.clamp((t - OPEN + 0.12) / 0.6)
		if k > 0.0 and k < 1.0:
			SIM.band(p, 0, 0.5, 6.0 + 30.0 * MATH.ease("outCubic", k), 0.18, maxf(1.0, 3.0 * (1.0 - k)), 1.1 - k, [C[3], C[5], Ht[2], Ht[3]], func(g: float) -> bool: return MATH.sin(g) < 0.0)
		var fw := 6.0 + 16.0 * MATH.smooth(0, 0.8, t)
		for x in range(int(floor(-fw)), int(fw) + 1):
			var u := absf(x) / fw
			var a := sqrt(1.0 - u) * MATH.smooth(0, 0.4, t) * (1.0 - MATH.smooth(WILT, WILT + 0.6, t))
			p.dot(x, 0, C[6] if u < 0.3 else (C[5] if u < 0.65 else C[4]), a)
			if x % 5 == 0:
				p.glow(x, 0, 8, C[5], 0.2 * a * (1.0 - u))
		if t > BUD - 0.05:
			for q in petals:
				if MATH.sin(q.az) < 0.0 and not q.gone:
					petal(p, q, top)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var pts := stem()
		var top: Array = pts[12]
		var g := grow()
		if g > 0.02:
			for i in range(1, pts.size()):
				var p0: Array = pts[i - 1]
				var p1: Array = pts[i]
				if float(p1[1]) > 0.0:
					continue
				p.line(p0[0], p0[1], p1[0], p1[1], C[5])
				p.line(float(p0[0]) + 1, p0[1], float(p1[0]) + 1, p1[1], C[3])
			for spec in [[4, -1, 0.1], [7, 1, 0.22]]:
				var idx: int = spec[0]
				var sd: int = spec[1]
				var d: float = spec[2]
				var lk := MATH.ease("outBack", MATH.clamp((t - d - 0.12) / 0.3), 1.6) * (1.0 - MATH.smooth(WILT, WILT + 0.5, t) * 0.4)
				var leaf_pt: Array = pts[idx]
				var x: float = leaf_pt[0]
				var y: float = leaf_pt[1]
				if lk <= 0.0 or y > -1.0:
					continue
				var la := -2.6 + 0.4 * (1.0 - lk) if sd < 0 else -0.55 - 0.4 * (1.0 - lk)
				LIB.draw_leaf(p, x + MATH.cos(la) * 6.0 * lk, y + MATH.sin(la) * 6.0 * lk, 12.0 * lk, 3.4, la, 0.25, [C[1], C[3], C[5], C[6]])
			if t > STEM - 0.1 and t < OPEN - 0.1:
				var b := MATH.clamp((t - STEM + 0.1) / (BUD - STEM))
				var w := 2.0 + 2.5 * b
				var hh := 3.5 + 5.0 * b
				p.ellipse(top[0], float(top[1]) - hh * 0.6, w, hh, func(d: float, a: float) -> int: return Pt[2] if MATH.cos(a) < -0.2 else (Pt[0] if d > 0.7 else Pt[1]))
				p.glow(top[0], float(top[1]) - hh * 0.6, 8.0 + 8.0 * b, Ht[2], 0.25 * b)
		for q in petals:
			if MATH.sin(q.az) >= 0.0 and not q.gone and t > BUD - 0.05:
				petal(p, q, top)
		if t > OPEN - 0.12 and t < WILT + 0.3:
			var pulse := 0.85 + 0.15 * MATH.sin(t * 9.0)
			var k := 1.0 - MATH.smooth(WILT - 0.3, WILT + 0.3, t)
			var cy: float = float(top[1]) - 4.0
			p.circle(top[0], cy, 3.3 * k, Ht[1])
			p.circle(float(top[0]) - 0.5, cy - 0.5, 2.2 * k, Ht[2])
			p.px(float(top[0]) - 1, cy - 1, Ht[3])
			p.glow(top[0], cy, 16.0 * pulse, Ht[2], 0.5 * k)
			p.glow(top[0], cy, 34, C[5], 0.2 * k)
		var e := t - OPEN + 0.12
		if e > 0.0 and e < 0.16:
			SIM.sparkle(p, top[0], float(top[1]) - 3.0, 10.0 * (1.0 - e / 0.16), Ht[3], Ht[2], 0.6)
		for q in flying:
			LIB.draw_leaf(p, q.x, q.y, 6, 2.2, q.a, q.fl, [Pt[0], Pt[1], Pt[2], Pt[3]], minf(1.0, q.life / 0.3))
		for q in glyphs:
			var k: float = (t - float(q.t0)) / float(q.life)
			SELF.cross(p, float(q.x) + MATH.sin(k * 5.0 + float(q.seed)) * 2.0, float(q.y) - k * 24.0, int(q.L), C, MATH.sin(PI * k), MATH.sin(k * 14.0 + float(q.seed)) > 0.8)
		ps.draw(p, "front")
		lights.draw(p)
