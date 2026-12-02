extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Acid splash",
	desc = "A gob of acid bursts into a crown and spatters; it eats a glowing, smoking pit into the floor and boils down into it, spitting bright beads, pale steam curling off.",
	tags = ["nature", "acid", "poison", "splash", "liquid", "ground", "one-shot"],
	size = Vector2i(184, 116),
	origin = Vector2i(92, 100),
	duration = 2.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#0e140a", "#1c3010", "#2c5214", "#457e18", "#6aae1c", "#a0dc2a", "#dcff6a", "#f8ffd0"], seed = 6 },
}

const HIT := 0.3
const Y0 := -62.0
const V0 := 60.0
const SPREAD := 0.4
const DRY := 0.7
const GONE := 2.2
const W := 30.0
const PIT := 5.0

static func wisp(p, q: Dictionary, t: float, col) -> void:
	var age: float = t - q.t0
	var u: float = age / q.life
	if u < 0.0 or u >= 1.0:
		return
	var head: float = q.rise * age
	var tail := maxf(0.0, head - q.len)
	var fade := MATH.smooth(0, 0.15, u) * (1.0 - MATH.smooth(0.4, 1, u))
	var h := tail
	while h <= head:
		var s := (h - tail) / maxf(1.0, head - tail)
		var x: float = q.x + q.amp * MATH.sin(h * q.k + q.ph) * (0.2 + s) + q.drift * age
		p.blend(x, q.y - h, col, fade * MATH.sin(PI * s) * 0.42)
		h += 0.5

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/acid-splash.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var PAL: Array
	var SCORCH: int
	var BURNT: int
	var STEAM: int
	var R
	var ps
	var drops
	var lights
	var stains := []
	var wisps := []
	var pops := []
	var spikes := []
	var rag := []
	var t := 0.0
	var hit := false

	func _init(o: Dictionary) -> void:
		PAL = COLOR.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		SCORCH = COLOR.mix(PAL[0], COLOR.hex("#140f0c"), 0.6)
		BURNT = COLOR.mix(PAL[1], COLOR.hex("#2a1a10"), 0.6)
		STEAM = COLOR.mix(PAL[7], COLOR.hex("#e8ece6"), 0.75)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [PAL[7], PAL[6], PAL[5], PAL[4]] })
		drops = LIB.Drops.new(func(_x: float) -> float: return 0.0)
		lights = SIM.Lights.new()
		for i in 13:
			spikes.append({ a = (float(i) / 13.0) * MATH.TAU + R.range(-0.18, 0.18), h = R.range(4, 10), r = R.range(0.85, 1.12), shed = false })
		for i in 80:
			rag.append(RNG.rand(i, o.seed, 5) - 0.5)

	func pw() -> float:
		return W * MATH.ease("outCubic", MATH.clamp((t - HIT) / SPREAD)) * 1.02

	func pit_d() -> float:
		return PIT * MATH.ease("outCubic", MATH.clamp((t - HIT) / 1.1))

	func depth(x: float) -> float:
		var w := pw()
		var d := absf(x) / maxf(1.0, w)
		if d >= 1.0:
			return -1.0
		return pit_d() * sqrt(1.0 - d * d) + float(rag[(int(MATH.jround(x)) + 200) % 80]) * 0.9

	func level() -> float:
		if t < HIT:
			return 0.0
		return -1.6 + (PIT + 1.6) * MATH.ease("inQuad", MATH.smooth(DRY, GONE, t))

	func width() -> float:
		var lv := level()
		var w := pw()
		if lv <= 0.0:
			return w
		return w * sqrt(maxf(0.0, 1.0 - MATH.pow(lv / maxf(0.1, pit_d()), 2.0)))

	func heat() -> float:
		return MATH.smooth(HIT, HIT + 0.3, t) * (1.0 - MATH.smooth(GONE - 0.3, GONE + 0.25, t))

	func gob_y() -> float:
		return Y0 + V0 * t + 0.5 * 950.0 * t * t

	func crown_r() -> float:
		return 4.0 + 11.0 * MATH.ease("outCubic", MATH.clamp((t - HIT) / 0.16))

	func crown_h() -> float:
		return 5.0 * MATH.sin(PI * MATH.clamp((t - HIT) / 0.26))

	func spike_k() -> float:
		var u := MATH.clamp((t - HIT - 0.015) / 0.26)
		return MATH.sin(PI * MATH.pow(u, 0.6))

	func tip_of(s: Dictionary) -> Array:
		var r: float = crown_r() * s.r
		var h: float = crown_h()
		var sn := MATH.sin(s.a)
		var sh: float = s.h * spike_k()
		var bx := MATH.cos(s.a) * r
		var by: float = sn * r * 0.3 - h * (0.75 + 0.25 * absf(sn))
		return [bx, by, bx + MATH.cos(s.a) * sh * 0.55, by - sh]

	func steam(x: float, y: float, big: bool) -> void:
		wisps.append({ x = x, y = y, t0 = t, life = minf(R.range(0.5, 0.9) * (1.3 if big else 1.0), SELF.META.duration - 0.05 - t), rise = R.range(22, 32), len = R.range(5, 10) * (1.4 if big else 1.0), amp = R.range(1, 2.5), k = R.range(0.35, 0.6), ph = R.range(0, MATH.TAU), drift = R.range(-4, 4) })

	func crown(p, back: bool) -> void:
		if t < HIT or t > HIT + 0.27:
			return
		var r: float = crown_r()
		var h: float = crown_h()
		var ry := r * 0.3
		for x in range(int(floor(-r)), int(ceil(r)) + 1):
			var c := (x + 0.5) / r
			if absf(c) > 1.0:
				continue
			var e := sqrt(1.0 - c * c)
			var yb := (-ry if back else ry) * e
			var hh := h * (0.75 + 0.25 * e)
			var y_top := int(floor(yb - hh))
			for y in range(y_top, int(MATH.jround(yb)) + 1):
				if y == y_top:
					p.px(x, y, PAL[5] if back else (PAL[7] if c < 0.1 else PAL[6]))
				else:
					p.blend(x, y, PAL[(5 if c < -0.25 else (3 if c > 0.45 else 4)) - (1 if back else 0)], 0.55 if back else 0.7)
		for s in spikes:
			if (MATH.sin(s.a) < 0.0) != back:
				continue
			var tp := tip_of(s)
			var bx: float = tp[0]
			var by: float = tp[1]
			var tx: float = tp[2]
			var ty: float = tp[3]
			p.line(bx, by, tx, ty, PAL[4] if back else PAL[6])
			p.line(bx + 1, by, (bx + tx) / 2.0 + 0.5, (by + ty) / 2.0, PAL[3] if back else PAL[5])
			if not s.shed:
				p.px(tx, ty - 1, PAL[5] if back else PAL[7])
				p.px(tx + 1, ty - 1, PAL[5])

	func _on_drop(d: Dictionary, _g: float) -> void:
		if absf(d.x) > pw():
			stains.append({ x = d.x, t0 = t, w = d.s * 0.8 + R.range(0.3, 1.2) })
		if t < GONE:
			steam(d.x, -1, false)

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		if not hit and t >= HIT:
			hit = true
			lights.add(0, -4, 28, COLOR.WHITE, 0.6, 0.08)
			lights.add(0, -10, 56, PAL[5], 0.5, 0.6)
			for i in 26:
				var a: float = -PI / 2.0 + R.range(-1.35, 1.35)
				var sp: float = R.range(60, 250)
				drops.add(R.range(-3, 3), -2, MATH.cos(a) * sp, MATH.sin(a) * sp, 2 if R.chance(0.3) else 1)
			for i in 10:
				var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
				var sp: float = R.range(120, 260)
				ps.spawn(SIM.P.SPARK, 0, -2, MATH.cos(a) * sp, MATH.sin(a) * sp, R.range(0.12, 0.3))
			for i in 5:
				steam(R.range(-10, 10), -R.range(2, 6), true)
		if hit:
			for s in spikes:
				if not s.shed and t > HIT + 0.09:
					s.shed = true
					var tp := tip_of(s)
					drops.add(tp[2], tp[3] - 1, MATH.cos(s.a) * R.range(30, 80), -R.range(50, 130), 2 if R.chance(0.4) else 1)
		drops.update(dt, _on_drop)
		var lv := level()
		var w2 := width()
		if t > HIT + 0.15 and t < GONE and w2 > 2.0:
			if R.chance(0.3 * f):
				var x: float = R.range(-0.85, 0.85) * w2
				var y := minf(lv, depth(x)) - 1.0
				pops.append({ x = x, y = y, t0 = t })
				var j := 0
				while j < R.int_r(1, 3):
					drops.add(x, minf(y - 1.0, -1.0), R.range(-40, 40), -R.range(50, 110), 1)
					j += 1
			if R.chance(0.14 * f):
				var sx: float = R.range(-0.9, 0.9) * w2
				var sy := minf(lv, 0.0) - 1.0
				steam(sx, sy, R.chance(0.25))
		if t > GONE - 0.2 and t < SELF.META.duration - 0.5 and R.chance(0.08 * f):
			steam(R.range(-0.7, 0.7) * pw(), 0, false)
		for i in range(pops.size() - 1, -1, -1):
			if t - float(pops[i].t0) > 0.1:
				pops.remove_at(i)
		for i in range(wisps.size() - 1, -1, -1):
			if t - float(wisps[i].t0) > float(wisps[i].life):
				wisps.remove_at(i)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var fade := 1.0 - MATH.smooth(SELF.META.duration - 0.6, SELF.META.duration - 0.08, t)
		var hk := heat()
		var w := pw()
		var lv := level()
		for s in stains:
			var age: float = t - s.t0
			var k := 1.0 - MATH.smooth(1, 1.8, age)
			var c: int = PAL[7] if age < 0.15 else (PAL[6] if age < 0.5 else (PAL[4] if age < 0.9 else BURNT))
			for x in range(int(floor(s.x - s.w)), int(ceil(s.x + s.w)) + 1):
				p.dot(x, 0, SCORCH if absf(x - s.x) < s.w * 0.5 else c, k * fade)
			if age < 0.5:
				p.glow(s.x, -1, 5, PAL[5], 0.3 * (1.0 - age / 0.5))
		crown(p, true)
		if t > HIT and w > 1.0:
			for x in range(int(floor(-w)) - 1, int(ceil(w)) + 2):
				var dp := depth(x + 0.5)
				if dp < 0.0:
					continue
				var bottom := maxi(0, int(MATH.jround(dp)))
				var edge := absf(x + 0.5) / w > 0.88
				for y in range(0, bottom + 1):
					p.dot(x, y, (PAL[6] if hk > 0.5 else (PAL[4] if hk > 0.15 else BURNT)) if y == bottom else SCORCH, fade)
				p.dot(x, bottom + 1, (PAL[5] if hk > 0.5 else (PAL[3] if hk > 0.15 else SCORCH)), fade * 0.8)
				if edge:
					p.dot(x, -1, (PAL[7] if hk > 0.4 else (PAL[5] if hk > 0.1 else BURNT)), fade)
			for sd in [-1, 1]:
				p.glow(sd * w, -1, 8, PAL[6], 0.45 * hk)
			if t < GONE:
				for x in range(int(floor(-w)), int(ceil(w)) + 1):
					var dp := depth(x + 0.5)
					if dp < 0.0:
						continue
					var d := absf(x + 0.5) / w
					var dome := int(MATH.jround(lv * sqrt(maxf(0.0, 1.0 - d * d)))) if lv < 0.0 else int(MATH.jround(lv))
					var bottom := int(MATH.jround(dp))
					if dome > bottom:
						continue
					var n := MATH.noise(x * 0.25 - t * 2.4, 3) + MATH.noise(x * 0.1 + t * 1.4, 5) * 0.6
					for y in range(dome, bottom + 1):
						var c: int
						if y == dome:
							c = PAL[7] if n > 0.7 else PAL[6]
						elif y == dome + 1:
							c = PAL[5] if n > 0.2 else PAL[4]
						elif y >= bottom:
							c = PAL[3]
						else:
							c = PAL[4]
						p.px(x, y, c)
			p.glow(0, -6, w * 1.4 + 10, PAL[4], 0.3 * hk * (0.85 + 0.15 * MATH.sin(t * 9.0)))
			p.glow(0, 1, w * 0.9, PAL[6], 0.2 * hk)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < HIT:
			var y := gob_y()
			var v := V0 + 950.0 * t
			var st := 1.0 + v * 0.0022
			var rx := 2.6 / sqrt(st)
			var ry := 2.8 * st
			p.shade(-rx - 1, y - ry - 4, rx + 1, y + ry + 1, func(x: float, yy: float, out) -> void:
				var dx := x / rx
				var dy := (yy - y) / ry
				var tail: bool = dy < 0.0 and absf(x) < rx * (1.0 + dy * 0.9) + 0.4 and dy > -1.7
				var d := dx * dx + dy * dy
				if d > 1.25 and not tail:
					return
				if d > 1.0 and not tail:
					out.c = PAL[2]
				elif dx < -0.2 and dy < -0.1:
					out.c = PAL[7]
				elif dy > 0.45:
					out.c = PAL[4]
				else:
					out.c = PAL[5])
			p.px(-1, y - ry * 0.3, COLOR.WHITE)
			for i in range(1, 4):
				p.dot(0, y - ry - 2 - i * 4, PAL[5], 1.0 - i * 0.25)
			p.glow(0, y, 10, PAL[5], 0.45)
		crown(p, false)
		var e := t - HIT
		if e >= 0.0 and e < 0.07:
			var k := 1.0 - e / 0.07
			p.ellipse(0, -2, 6 + 6 * (1.0 - k), 2.5, COLOR.WHITE if k > 0.5 else PAL[7])
			SIM.sparkle(p, 0, -4, 8 * k, PAL[7], PAL[6], 0.6)
		for q in pops:
			var k: float = (t - float(q.t0)) / 0.1
			p.px(q.x, q.y, COLOR.WHITE)
			for d in [[1, 0], [-1, 0], [0, -1]]:
				p.dot(q.x + d[0] * (1 + k * 2), q.y + d[1] * (1 + k * 2), PAL[7], 1.0 - k)
			p.glow(q.x, q.y, 4, PAL[6], 0.4 * (1.0 - k))
		for q in wisps:
			SELF.wisp(p, q, t, STEAM)
		drops.draw(p, PAL)
		ps.draw(p, "front")
		lights.draw(p)
