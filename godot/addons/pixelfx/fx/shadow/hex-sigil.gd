extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Hex sigil",
	desc = "A burning pen traces a cursed sigil in the air, its glyphs pop in one by one, then it flares white and crumbles into falling embers.",
	tags = ["shadow", "hex", "sigil", "rune", "curse", "magic", "circle", "one-shot"],
	size = Vector2i(168, 128),
	origin = Vector2i(84, 112),
	duration = 4.2,
	loop = false,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, seed = 7 },
}

const CY := -50.0
const RO := 28.0
const RI := 22.0
const RC := 6.0
const GLYPH := 1.62
const FLARE := 2.6
const BREAK := 2.74

static func strokes(_seed) -> Dictionary:
	var paths := []
	var circle := func(r: float, a0: float, n: int) -> Array:
		var cnt: int = n if n != 0 else int(ceil(r * M.TAU))
		var out := []
		for i in range(0, cnt + 1):
			var a: float = a0 + (float(i) / cnt) * M.TAU
			out.append([M.cos(a) * r, CY + M.sin(a) * r])
		return out
	paths.append(circle.call(RO, -PI / 2.0, 0))
	var star := []
	for i in range(0, 8):
		var a: float = -PI / 2.0 + float((i * 3) % 7) * (M.TAU / 7.0)
		star.append([M.cos(a) * RI, CY + M.sin(a) * RI])
	paths.append(star)
	paths.append(circle.call(RI, -PI / 2.0, 0))
	paths.append(circle.call(RC, PI / 2.0, 0))
	paths.append([[0, CY - 3.5], [2, CY], [0, CY + 3.5], [-2, CY], [0, CY - 3.5]])
	var pts := []
	var speeds := [420.0, 700.0, 550.0, 380.0, 300.0]
	var tt := 0.12
	for k in paths.size():
		var path: Array = paths[k]
		for i in range(1, path.size()):
			var x0: float = path[i - 1][0]
			var y0: float = path[i - 1][1]
			var x1: float = path[i][0]
			var y1: float = path[i][1]
			var L: float = sqrt(M.pow(x1 - x0, 2.0) + M.pow(y1 - y0, 2.0))
			var d := 0.0
			while d < L:
				pts.append({ x = x0 + ((x1 - x0) * d) / L, y = y0 + ((y1 - y0) * d) / L, t = tt + d / speeds[k] })
				d += 0.5
			tt += L / speeds[k]
		tt += 0.04
	return { pts = pts, end = tt }

static func glyphs(seed) -> Array:
	var out := []
	for i in 7:
		var r = RNG.rng(seed, i, 31)
		var segs := [[[1, 0], [1, 2]]]
		var k := 0
		while k < 2 + (1 if r.next() < 0.5 else 0):
			var a := [r.int_r(0, 2), r.int_r(0, 2)]
			var b := [clampi(a[0] + r.int_r(-1, 1), 0, 2), clampi(a[1] + r.int_r(-1, 1), 0, 2)]
			if a[0] != b[0] or a[1] != b[1]:
				segs.append([a, b])
			k += 1
		var ang: float = -PI / 2.0 + (i * M.TAU) / 7.0 + PI / 7.0
		var rr: float = (RO + RI) / 2.0
		out.append({ x = M.cos(ang) * rr, y = CY + M.sin(ang) * rr, segs = segs, t = GLYPH + i * 0.07, popped = false })
	return out

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/hex-sigil.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")

	var C: Array
	var R
	var S: Dictionary
	var G: Array
	var ps
	var embers
	var puffs
	var bits
	var lights: Array = []
	var t := 0.0
	var pi := 0
	var flared := false
	var broke := false

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		S = SELF.strokes(o.seed)
		G = SELF.glyphs(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [CL.WHITE, C[7], C[6], C[5]] })
		embers = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C[7], C[6], C[5], C[4]] })
		puffs = LIB.Puffs.new({ rng = R, flame = [CL.WHITE, C[7], C[6], C[5], C[4], C[3], C[2], C[1], C[0]], soot = [CL.mix(C[3], C[2], 0.5), CL.mix(C[2], C[1], 0.5)], cap = CL.mix(C[4], C[2], 0.5), rim = [C[6], C[5], C[4]], floor = func(_x: float) -> float: return 0.0 })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })

	func pen() -> Dictionary:
		return S.pts[mini(S.pts.size() - 1, pi)]

	func update(dt: float) -> void:
		t += dt
		while pi < S.pts.size() - 1 and S.pts[pi + 1].t <= t:
			pi += 1
		if t > 0.12 and t < S.end:
			var q: Dictionary = pen()
			if R.chance(dt * 70.0):
				ps.spawn(SIM.P.SPARK, q.x, q.y, R.range(-70, 70), R.range(-100, 20), R.range(0.12, 0.35))
			if R.chance(dt * 10.0):
				embers.spawn(SIM.P.EMBER, q.x, q.y, R.range(-12, 12), R.range(5, 25), R.range(0.5, 0.9))
		if t > 0.2 and t < SELF.FLARE - 0.05 and R.chance(dt * (8.0 + 14.0 * M.smooth(0.2, SELF.FLARE, t))):
			var a: float = R.range(0, M.TAU)
			var D0: float = R.range(40, 60)
			var T: float = R.range(0.22, 0.32)
			var v: float = (D0 * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, M.cos(a) * D0, SELF.CY + M.sin(a) * D0, -M.cos(a) * v, -M.sin(a) * v, T, C[7] if R.chance(0.5) else C[6])
		for g in G:
			if not g.popped and t >= g.t:
				g.popped = true
				lights.append({ x = g.x, y = g.y, r = 14, k = 0.7, life = 0.2, max = 0.2 })
				for i in 4:
					ps.spawn(SIM.P.SPARK, g.x, g.y, R.range(-60, 60), R.range(-70, 20), R.range(0.1, 0.25))
		if t >= SELF.FLARE and not flared:
			flared = true
			lights.append({ x = 0, y = SELF.CY, r = 96, k = 1.4, life = 0.45, max = 0.45 })
			lights.append({ x = 0, y = SELF.CY, r = 44, k = 1.0, life = 0.14, max = 0.14 })
			for i in 24:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(60, 130)
				ps.spawn(SIM.P.SPARK, M.cos(a) * 13.0, SELF.CY + M.sin(a) * 13.0, M.cos(a) * sp, M.sin(a) * sp - 30.0, R.range(0.2, 0.45))
		if t >= SELF.BREAK and not broke:
			broke = true
			var i := 0
			while i < S.pts.size() - 1:
				var q: Dictionary = S.pts[i]
				var nq: Dictionary = S.pts[i + 1]
				var a: float = M.atan2(nq.y - q.y, nq.x - q.x)
				bits.add({ kind = SIM.B.SHARD, x = q.x, y = q.y, vx = R.range(-8, 8), vy = R.range(-12, 6), g = R.range(0.22, 0.45), drag = 0.6, bounce = 0.25, life = R.range(0.8, 1.2), a = a, va = R.range(-3, 3), s = R.range(2.5, 3.5), c = R.pick([C[7], C[6], C[6], C[5]]) })
				if i % 27 == 0:
					embers.spawn(SIM.P.EMBER, q.x, q.y, R.range(-10, 10), -R.range(10, 40), R.range(0.6, 1.1))
				i += 7
			for g in G:
				puffs.spawn(LIB.PK.SOOT, g.x, g.y, R.range(-6, 6), -R.range(8, 18), R.range(0.7, 1.1), R.range(3, 5))
			for i2 in 8:
				puffs.spawn(LIB.PK.SOOT, R.range(-20, 20), SELF.CY + R.range(-20, 20), R.range(-8, 8), -R.range(6, 16), R.range(0.8, 1.2), R.range(3, 6), R.range(0, 0.15))
		for i in range(lights.size() - 1, -1, -1):
			lights[i].life -= dt
			if lights[i].life <= 0.0:
				lights.remove_at(i)
		bits.update(dt)
		ps.update(dt)
		embers.update(dt)
		puffs.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		puffs.draw(p, LIB.PK.SOOT, { x = 0, y = SELF.CY, k = 0.3 if broke else 0.0, reach = 50 })
		var k: float = M.smooth(0.1, 0.6, t) if t < SELF.BREAK else 1.0 - M.smooth(SELF.BREAK, SELF.BREAK + 0.6, t)
		if k > 0.0:
			p.glow(0, SELF.CY, 52, C[4], 0.3 * k)

	func draw(p, t2: float, o: Dictionary) -> void:
		if not broke:
			var hold: float = (0.5 + 0.5 * M.sin((t - S.end) * 9.0)) if t > S.end else 0.0
			var white: bool = t >= SELF.FLARE
			for q in S.pts:
				if q.t > t:
					break
				var age: float = t - q.t
				p.px(q.x, q.y, CL.WHITE if white else (CL.WHITE if age < 0.05 else (C[7] if age < 0.15 else (C[6] if age < 0.35 else (C[6] if hold > 0.75 else C[5])))))
			if white:
				for q in S.pts:
					if int(q.x * 2.0) % 3 == 0:
						p.light(q.x, q.y, C[6], 0.5)
			for g in G:
				if t < g.t:
					continue
				var age: float = t - g.t
				var col: int = CL.WHITE if (white or age < 0.06) else (C[7] if age < 0.2 else (C[7] if hold > 0.75 else C[6]))
				for seg in g.segs:
					var a: Array = seg[0]
					var b: Array = seg[1]
					p.line(g.x - 2.0 + a[0] * 2.0, g.y - 2.0 + a[1] * 2.0, g.x - 2.0 + b[0] * 2.0, g.y - 2.0 + b[1] * 2.0, col)
				if age < 0.18:
					LIB.ring_fast(p, g.x, g.y, 2.0 + 4.0 * (age / 0.18), 1, C[7] if age < 0.09 else C[5])
				p.glow(g.x, g.y, 6, C[5], 0.25)
			if t > 0.12 and t < S.end + 0.05:
				var q: Dictionary = pen()
				SIM.sparkle(p, q.x, q.y, 3.0 + M.sin(t * 60.0), C[7], C[6], 0.6)
				p.glow(q.x, q.y, 16, C[6], 0.55)
		var fu: float = (t - SELF.FLARE) / 0.35
		var bu: float = (t - SELF.FLARE) / 0.22
		if bu > 0.0 and bu < 1.0:
			SIM.sparkle(p, 0, SELF.CY, 18.0 * (1.0 - bu), C[7], C[5], 0.9 * (1.0 - bu))
		if fu > 0.0 and fu < 1.0:
			LIB.ring_fast(p, 0, SELF.CY, SELF.RO + 3.0 + 12.0 * M.ease("outCubic", fu), maxf(1.0, 3.0 * (1.0 - fu)), CL.WHITE if fu < 0.4 else (C[6] if fu < 0.7 else C[4]))
		bits.draw(p)
		puffs.draw(p, LIB.PK.FLAME)
		ps.draw(p)
		embers.draw(p)
		for l in lights:
			var q: float = l.life / l.max
			p.glow(l.x, l.y, l.r * (0.6 + 0.4 * q), C[5] if l.k > 1.0 else C[6], l.k * q * q)
