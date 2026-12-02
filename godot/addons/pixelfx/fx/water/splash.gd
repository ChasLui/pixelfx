extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Splash",
	desc = "A stone drops into still water: a white hit, a crown that tears into droplets arcing out to plink down with rings, a jet that bounces back, foam and drifting mist.",
	tags = ["water", "splash", "impact", "drop", "liquid", "one-shot"],
	size = Vector2i(176, 100),
	origin = Vector2i(88, 78),
	duration = 2.5,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		stone = true,
		seed = 3,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/water/splash.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

	const SY := 0.22
	const HIT := 0.16
	const G := 820.0
	const FINGERS := 12
	const JET := 0.3
	const TEAR := 0.11

	var C: Array
	var R
	var seed_v: float
	var ST: Array
	var phi: float
	var ps
	var mist
	var lights
	var rings
	var plinks: Array = []
	var bubbles: Array = []
	var spikes: Array = []
	var drops
	var done := {}
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		seed_v = o.seed
		ST = L.rock()
		phi = R.range(0, M.TAU)
		ps = SIM.Particles.new({ rng = R })
		mist = L.Mist.new()
		lights = SIM.Lights.new()
		rings = L.Ripples.new({ sy = SY })
		for k in FINGERS:
			spikes.append({ a = fmod((k * M.TAU) / FINGERS + phi, M.TAU), L = R.range(0.2, 0.36) })
		drops = L.Drops.new({ sy = SY, g = G, onLand = Callable(self, "_on_land") })

	func height(u: float) -> float:
		return 19.0 * M.ease("outCubic", M.clamp(u / 0.09)) * (1.0 - M.ease("inQuad", M.clamp((u - 0.12) / 0.3)))

	func foot(u: float) -> float:
		return 3.0 + 7.5 * M.ease("outCubic", M.clamp(u / 0.45))

	func lip(u: float) -> float:
		return foot(u) + height(u) * 0.42 + 3.0 * M.ease("outCubic", M.clamp(u / 0.25))

	func jet_h(u: float) -> float:
		return 26.0 * (M.ease("outCubic", M.clamp(u / 0.12)) - M.ease("inQuad", M.clamp((u - 0.15) / 0.28)))

	func scallop(a: float, h: float) -> float:
		return h * (0.86 + 0.14 * M.noise(M.cos(a) * 2.2 + M.sin(a) * 1.3 + phi * 3.0, seed_v))

	func _on_land(d: Dictionary) -> void:
		rings.add(d.x, d.z, 0.6, 2.0 + d.s * 1.8, 0.34 + d.s * 0.1, { n = 1, k = 0.95, hot = 0.06 })
		plinks.append({ x = d.x, y = d.z * SY, s = d.s, age = 0.0 })
		if d.s > 1.0 and not d.get("small", false):
			for i in int(d.s):
				var a: float = R.range(0, M.TAU)
				var v: float = R.range(10, 34)
				drops.add({ x = d.x, z = d.z, h = 0.5, vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(55, 110), s = 1, small = true, life = 1.0 })

	func crown(p, back: bool) -> void:
		var u := t - HIT
		var h := height(u)
		if u < 0.0 or h < 0.7:
			return
		var r0 := foot(u)
		var rt := lip(u)
		var white := u < 0.045
		var cells := {}
		var n := int(ceil(rt * M.TAU * 1.6))
		for i in n:
			var a := (float(i) / n) * M.TAU
			var s := M.sin(a)
			var c := M.cos(a)
			if (s < 0.0) != back:
				continue
			var lane := int(floor(((a + phi) * rt) / 2.2))
			var streak := RNG.rand(lane, 31) < 0.3
			var H := scallop(a, h)
			var keep := 1.0 - M.clamp((u - 0.13 - 0.14 * RNG.rand(lane, 7)) / 0.1)
			var steps := int(ceil(H * 1.4)) + 2
			for k in range(0, int(floor(steps * keep)) + 1):
				var v := float(k) / steps
				var r := r0 + (rt - r0) * M.pow(v, 2.2)
				var x := c * r
				var y := s * r * SY - H * v
				var X := int(floor(x))
				var Y := int(floor(y))
				var key := (Y + 4096) * 8192 + X + 4096
				var col := 0
				var al := 1.0
				var rank := 1
				if white:
					col = CL.WHITE
					rank = 3
				elif back:
					col = (C[5] if streak else C[4]) if v > 0.72 else (C[3] if streak else C[2])
				elif absf(c) > 0.9:
					col = (CL.WHITE if absf(c) > 0.97 else C[6]) if c < 0.0 else C[4]
					rank = 2
				elif v < 0.1:
					col = CL.WHITE if v < 0.05 else C[6]
					rank = 2
				elif streak:
					col = C[6] if c < -0.2 else C[5]
				else:
					col = C[5] if c < 0.0 else C[4]
					al = 0.22
					rank = 0
				var cur = cells.get(key)
				if cur == null or rank > cur.r:
					cells[key] = { x = X, y = Y, c = col, a = al, r = rank }
			if not white and keep >= 1.0:
				var x := c * rt
				var y := s * rt * SY - H
				var X := int(floor(x))
				var Y := int(floor(y))
				var key := (Y + 4096) * 8192 + X + 4096
				var col: int = C[5] if back else (CL.WHITE if c < 0.45 else C[6])
				var cur = cells.get(key)
				if cur == null or 3 > cur.r:
					cells[key] = { x = X, y = Y, c = col, a = 1.0, r = 3 }
				if not back and c < 0.2:
					var Y2 := int(floor(y + 1))
					var key2 := (Y2 + 4096) * 8192 + X + 4096
					var cur2 = cells.get(key2)
					if cur2 == null or 2 > cur2.r:
						cells[key2] = { x = X, y = Y2, c = C[6], a = 1.0, r = 2 }
		for key in cells:
			var q: Dictionary = cells[key]
			if q.r == 0:
				p.blend(q.x, q.y, q.c, q.a)
			else:
				p.px(q.x, q.y, q.c)
		var reach := 1.0 - M.smooth(TEAR, TEAR + 0.1, u)
		for f in spikes:
			if (M.sin(f.a) < 0.0) != back or reach <= 0.0:
				continue
			var H := scallop(f.a, h)
			var ln: float = h * f.L * reach
			var x0 := M.cos(f.a) * rt
			var y0 := M.sin(f.a) * rt * SY - H
			var x1 := x0 + M.cos(f.a) * ln * 0.45
			var y1 := y0 - ln
			if ln >= 1.0:
				p.line(x0, y0, x1, y1, CL.WHITE if white else (C[4] if back else C[6]))
			if u > 0.04 and u < TEAR:
				L.bead(p, x1 - (0.0 if back else 0.5), y1 - 1.0, 0, -1, 1 if back else 2, C)
			if not back and M.sin(f.a) > 0.3:
				p.glow(x0, y0, 6, C[5], 0.22 * reach)

	func jet(p) -> void:
		var u := t - HIT - JET
		var h := jet_h(u)
		if u < 0.0 or h < 0.8:
			return
		var top := -h
		p.ellipse(0, 0, 5, 2.4, func(d: float, a: float): return null if M.sin(a) > 0.0 else (CL.WHITE if d < 0.5 else (C[6] if M.cos(a) < 0.0 else C[5])))
		p.shade(-3, top - 2, 3, 0, func(x: float, y: float, out) -> void:
			var v := M.clamp((y - top) / h)
			var w := 1.15 + 1.5 * v * v * v
			var q := x / w
			if absf(q) > 1.0:
				return
			out.c = C[6] if q < -0.5 else (CL.WHITE if q < 0.3 else (C[5] if q < 0.72 else C[4])))
		if u < 0.12:
			p.circle(0, top - 1, 1.7, C[5])
			p.circle(-0.3, top - 1.3, 1.1, C[6])
			p.px(-1, top - 2, CL.WHITE)
		p.glow_line(0, -1, 0, top, 7, C[5], 0.3)

	func _once(key: String, at: float) -> bool:
		if done.has(key) or t < at:
			return false
		done[key] = true
		return true

	func update(dt: float) -> void:
		t += dt
		if _once("hit", HIT):
			lights.add(0, -6, 52, C[5], 0.6, 0.45)
			lights.add(0, -4, 16, CL.WHITE, 0.5, 0.08)
			rings.add(0, 0, 8, 56, 2.0, { n = 2, gap = 3.4, k = 1.35, hot = 0.16, glint = 1 })
			rings.add(0, 0, 5, 38, 1.7, { n = 1, k = 0.9, delay = 0.14 })
			for i in 20:
				var a: float = R.range(0, M.TAU)
				var v: float = R.range(50, 125)
				drops.add({ x = M.cos(a) * 3.0, z = M.sin(a) * 3.0, h = R.range(1, 6), vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(160, 270), s = (2 if R.chance(0.25) else 1), delay = R.range(0, 0.04) })
			for i in 9:
				var s := 1.0 if i % 2 else -1.0
				var x: float = s * R.range(4, 12)
				mist.add(x, -R.range(1, 7), s * R.range(25, 70), -R.range(4, 16), R.range(2.5, 4), R.range(7, 11), R.range(0.9, 1.5), C[6] if R.chance(0.5) else C[5], R.range(0.3, 0.42), R.range(0, 0.1))
		if _once("spray", HIT + 0.04):
			for i in 20:
				var a: float = R.range(0, M.TAU)
				ps.spawn(SIM.P.FLAKE, M.cos(a) * 9.0, M.sin(a) * 9.0 * SY - R.range(6, 15), M.cos(a) * R.range(25, 90), -R.range(30, 100), R.range(0.7, 1.3), CL.WHITE if R.chance(0.5) else C[6], R.range(0.6, 1.5))
			for i in 5:
				ps.spawn(SIM.P.STAR, R.range(-13, 13), -R.range(6, 20), 0, -4, R.range(0.25, 0.55), C[6], R.range(1, 2.4), R.range(0, 0.15))
		if _once("tear", HIT + TEAR):
			var h := height(TEAR)
			var rt := lip(TEAR)
			for f in spikes:
				var a: float = f.a + R.range(-0.08, 0.08)
				var v: float = R.range(32, 88)
				var ln: float = h * f.L
				drops.add({ x = M.cos(f.a) * (rt + ln * 0.45), z = M.sin(f.a) * rt, h = h + ln + 1.0, vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(90, 190), s = (3 if R.chance(0.3) else 2) })
		var u := t - HIT
		if u > 0.13 and u < 0.3 and R.chance(0.3):
			var a: float = R.range(0, M.TAU)
			var rt := lip(u)
			var v: float = R.range(15, 45)
			drops.add({ x = M.cos(a) * rt, z = M.sin(a) * rt, h = scallop(a, height(u)) * R.range(0.6, 1), vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(-10, 45), s = (2 if R.chance(0.3) else 1) })
		if _once("fall", HIT + 0.3):
			var r := lip(0.3)
			for i in 8:
				var a: float = R.range(0, M.TAU)
				var v: float = R.range(15, 40)
				drops.add({ x = M.cos(a) * r, z = M.sin(a) * r, h = R.range(3, 7), vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(30, 80), s = (2 if R.chance(0.4) else 1) })
		if _once("bead", HIT + JET + 0.12):
			drops.add({ x = 0.0, z = 0.2, h = jet_h(0.12) + 1.0, vx = R.range(-6, 6), vz = 0.0, vh = 55.0, s = 3 })
			for i in 3:
				mist.add(R.range(-3, 3), -jet_h(0.12) + R.range(2, 8), R.range(-14, 14), -R.range(4, 12), 2, R.range(4, 6), R.range(0.6, 1), C[6], 0.3)
		if _once("slump", HIT + JET + 0.38):
			rings.add(0, 0, 3, 30, 1.5, { n = 2, gap = 2.6, k = 0.9 })
			for i in 4:
				mist.add(R.range(-6, 6), -R.range(1, 4), R.range(-30, 30), -R.range(3, 10), 2.5, R.range(6, 9), R.range(0.8, 1.2), C[5], 0.28)
		for e in [[0, 0.95], [1, 1.2], [2, 1.5]]:
			if _once("glug" + str(e[0]), HIT + e[1]):
				bubbles.append({ x = R.range(-5, 5), z = R.range(-6, 6), t0 = t, r = R.range(1.3, 2.3), popped = false })
		for b in bubbles:
			if not b.popped and t - b.t0 > 0.2:
				b.popped = true
				rings.add(b.x, b.z, 1, 7, 0.6, { n = 1, k = 0.9 })
				plinks.append({ x = b.x, y = b.z * SY, s = 1.0, age = 0.0 })
				for i in 2:
					drops.add({ x = b.x, z = b.z, h = 1.0, vx = R.range(-20, 20), vz = R.range(-10, 10), vh = R.range(50, 90), s = 1, small = true, life = 1.0 })
		for i in range(plinks.size() - 1, -1, -1):
			plinks[i].age += dt
			if plinks[i].age > 0.14:
				plinks.remove_at(i)
		drops.update(dt)
		rings.update(dt)
		mist.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o) -> void:
		var u := t - HIT
		if u > 0.0 and u < 0.26:
			var r := foot(u) * 0.85 * (1.0 - M.smooth(0.12, 0.26, u))
			p.ellipse(0, 0, r, r * SY + 0.6, func(_d: float, a: float) -> int: return C[1] if M.sin(a) < 0.0 else C[2])
		rings.draw(p, C, -1)
		crown(p, true)
		drops.draw(p, C, "back")

	func draw(p, _t: float, _o) -> void:
		var u := t - HIT
		rings.draw(p, C, 1)
		if u > 0.2:
			var rx := 4.0 + 11.0 * M.ease("outCubic", M.clamp((u - 0.2) / 0.7))
			var k := M.smooth(0.2, 0.32, u) * (1.0 - M.smooth(0.5, 2.0, u)) * 0.9
			L.lace(p, 0, 0, rx, rx * SY + 0.5, k, C, t, seed_v)
		crown(p, false)
		jet(p)
		for b in bubbles:
			var g: float = (t - b.t0) / 0.2
			if g > 1.0:
				continue
			var r: float = b.r * M.ease("outBack", g)
			var x: float = b.x
			var y: float = b.z * SY
			var a := PI
			while a <= M.TAU + 0.01:
				p.dot(x + M.cos(a) * r, y + M.sin(a) * r, C[6])
				a += 0.5 / maxf(1.0, r)
			p.px(x - r * 0.4, y - r * 0.6, CL.WHITE)
			p.glow(x, y - 1, 4, C[5], 0.25)
		for q in plinks:
			var k: float = q.age / 0.14
			if k < 0.5:
				p.px(q.x, q.y, CL.WHITE)
			if q.s > 1.0:
				p.line(q.x, q.y - 1, q.x, q.y - 1.0 - 3.0 * (1.0 - k), CL.WHITE if k < 0.4 else C[6])
			p.glow(q.x, q.y, 4, C[5], 0.3 * (1.0 - k))
		drops.draw(p, C, "front")
		if u >= 0.0 and u < 0.07:
			p.ellipse(0, 0, 10, 2.4, func(d: float, _a: float) -> int: return CL.WHITE if d < 0.6 else C[6])
			SIM.sparkle(p, 0, -3, 5.0 * (1.0 - u / 0.07), C[6], C[5], 0.5)
		if _o.stone and t < HIT:
			var v := t / HIT
			var y := -70.0 + 70.0 * (0.4 * v + 0.6 * v * v)
			p.line(0, y - 12, 0, y - 3, ST[4], func(w: float, _v2: float) -> float: return w * 0.8)
			L.pebble(p, 0, y, 2.6, ST)
		mist.draw(p, C[5])
		ps.draw(p)
		lights.draw(p)
		if u > 0.0:
			p.glow(0, -2, 34, C[4], 0.2 * (1.0 - M.smooth(0, 1.6, u)))
			p.glow(0, 2, 64, C[3], 0.16 * (1.0 - M.smooth(0.1, 2.1, u)))
