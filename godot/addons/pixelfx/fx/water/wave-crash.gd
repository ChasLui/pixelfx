extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Wave crash",
	desc = "A swell rolls in and steepens, its lip throws forward and curls over a dark barrel, then crashes into a burst of white foam and spray that surges on and fades to lace.",
	tags = ["water", "wave", "crash", "surf", "foam", "spray", "one-shot"],
	size = Vector2i(224, 104),
	origin = Vector2i(112, 86),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		seed = 6,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/water/wave-crash.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

	const SY := 0.22
	const G := 820.0
	const CRASH := 1.2
	const LIP0 := 0.62
	const EDGE := 110.0

	var C: Array
	var R
	var S: float
	var ps
	var mist
	var lights
	var rings
	var puffs: Array = []
	var plinks: Array = []
	var drops
	var t := 0.0
	var crashed := false

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		S = o.seed
		ps = SIM.Particles.new({ rng = R })
		mist = L.Mist.new()
		lights = SIM.Lights.new()
		rings = L.Ripples.new({ sy = SY })
		drops = L.Drops.new({ sy = SY, g = G, onLand = Callable(self, "_on_land") })

	func _on_land(d: Dictionary) -> void:
		rings.add(d.x, d.z, 0.6, 2.0 + d.s * 1.8, 0.3 + d.s * 0.1, { n = 1, k = 0.9, hot = 0.05 })
		plinks.append({ x = d.x, y = d.z * SY, age = 0.0 })

	func crest_x(tt: float) -> float:
		return -80.0 + 72.0 * M.ease("inOutSine", tt / CRASH) if tt < CRASH else -8.0 + 30.0 * M.ease("outCubic", M.clamp((tt - CRASH) / 1.4))

	func crest_h(tt: float) -> float:
		return 5.0 + 33.0 * M.ease("inOutSine", M.clamp(tt / (CRASH * 0.92))) if tt < CRASH else 38.0 * (1.0 - M.ease("outCubic", M.clamp((tt - CRASH) / 0.45))) + 5.0 * (1.0 - M.smooth(CRASH, CRASH + 1.6, tt))

	func face_w(tt: float) -> float:
		return 24.0 - 16.0 * M.smooth(0.3, CRASH, tt) if tt < CRASH else 8.0 + 14.0 * M.smooth(CRASH, CRASH + 0.6, tt)

	func lip_k(tt: float) -> float:
		return M.clamp((tt - LIP0) / (CRASH - LIP0))

	func height(x: float, tt: float) -> float:
		var xc := crest_x(tt)
		var A := crest_h(tt)
		var dx := x - xc
		return A * M.exp(-M.pow(dx / (30.0 if dx < 0.0 else face_w(tt)), 2.0))

	func lip(s: float, tt: float) -> Array:
		var k := lip_k(tt)
		var xc := crest_x(tt)
		var A := crest_h(tt)
		return [xc + 1.0 + s * 30.0 * M.pow(k, 0.8), -A - 4.0 * s * (1.0 - s) * (1.0 + 4.0 * k) + s * s * A * M.ease("inQuad", k) * 0.98, (11.0 - 8.5 * s) * (0.5 + 0.5 * k)]

	func puff(x: float, y: float, vx: float, vy: float, r0: float, r1: float, life: float, delay := 0.0) -> void:
		puffs.append({ x = x, y = y, vx = vx, vy = vy, r0 = r0, r1 = r1, life = life, max = life, delay = delay })

	func body(p, fade: float) -> void:
		var xc := crest_x(t)
		var A := crest_h(t)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var c_i := PackedInt32Array()
				c_i.resize(C.size())
				for ci in C.size():
					c_i[ci] = int(C[ci])
				nat.water_wave_crash_body(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, fade, xc, A, face_w(t), EDGE, 0.0]))
				return
		for X in range(-int(EDGE), int(EDGE)):
			var x := X + 0.5
			var h := height(x, t)
			var edge := 1.0 - M.smooth(EDGE - 24.0, EDGE, absf(x))
			if h < 0.6 or edge <= 0.0:
				continue
			var face: bool = x > xc
			var near := M.exp(-M.pow((x - xc) / 9.0, 2.0))
			var a := fade * edge * 1.4
			for Y in range(int(floor(-h)), 0):
				var y := Y + 0.5
				var u := (y + h) / h
				var depth := y + h
				var c: int
				if depth < 1.0:
					c = CL.WHITE if near > 0.5 and A > 14.0 and M.noise(x * 0.6 + t * 9.0, S) > -0.35 else (C[5] if face else C[6])
				elif depth < 2.4 and near > 0.35 and A > 14.0:
					c = CL.WHITE if M.noise2(x * 0.5, y * 0.5 + t * 6.0, S + 1) > -0.1 else C[6]
				else:
					var win := near * (1.0 - u) * 1.6
					var up := M.noise2((x * 0.9 - y * 0.35) * 0.8, y * 0.12 + t * 5.0, S + 2)
					var wind := M.noise2(x * 0.18 - t * 2.0, y * 0.9, S + 3)
					var fi := 6 if up > 0.55 and u < 0.85 else (5 if win > 0.8 else (4 if win > 0.45 or up > 0.3 else (3 if win > 0.2 or up > 0.05 else (2 if u < 0.6 else 1))))
					var bi := 4 if u < 0.14 else (4 if wind > 0.55 else (3 if wind > 0.25 or u < 0.32 else (2 if u < 0.7 else 1)))
					c = C[int(M.jround(bi + (fi - bi) * M.smooth(xc - 5.0, xc + 5.0, x)))]
				p.dot(X, Y, c, a)

	func curl(p) -> void:
		var k := lip_k(t)
		if k <= 0.0 or t >= CRASH:
			return
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var c_i := PackedInt32Array()
				c_i.resize(C.size())
				for ci in C.size():
					c_i[ci] = int(C[ci])
				var sp: int = nat.water_wave_crash_curl(p.C, p.L, p._lx0, p._lx1, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, k, crest_x(t), crest_h(t)]))
				if sp >= 0:
					var ly0 := sp & 0xFFFF
					var ly1 := sp >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				return
		var cells := {}
		var s := 0.0
		while s <= 1.0:
			var l1 := lip(s, t)
			var l2 := lip(minf(1.0, s + 0.012), t)
			var tx: float = l2[0] - l1[0]
			var ty: float = l2[1] - l1[1]
			var l := sqrt(tx * tx + ty * ty)
			if l == 0.0:
				l = 1.0
			var nx := ty / l
			var ny := -tx / l
			var q := 0.0
			while q <= 1.0:
				var px: float = l1[0] + nx * (q - 0.5) * l1[2]
				var py: float = l1[1] + ny * (q - 0.5) * l1[2]
				var key := int(floor(py)) * 1024 + int(floor(px))
				var c: int = CL.WHITE if q < 0.18 else ((CL.WHITE if s > 0.8 else C[6]) if q < 0.36 else (C[5] if q < 0.56 else (C[4] if q < 0.76 else C[3])))
				var cur = cells.get(key)
				if cur == null or q < cur.q:
					cells[key] = { x = px, y = py, c = c, q = q }
				q += 0.5 / maxf(1.0, l1[2])
			s += 0.012
		for key in cells:
			var cc: Dictionary = cells[key]
			p.px(cc.x, cc.y, cc.c)
		var s2 := 0.0
		while s2 <= 1.0:
			var l3 := lip(s2, t)
			p.glow(l3[0], l3[1], 6.0 + l3[2], C[5], 0.24 * k)
			s2 += 0.125
		var tip := lip(1.0, t)
		var g := M.sin(PI * M.clamp((k - 0.55) / 0.45))
		if g > 0.05:
			SIM.sparkle(p, tip[0], tip[1], 6.0 * g, C[6], C[5], 0.5 * g)
		var bp := lip(0.6, t)
		p.glow(bp[0] - 3.0, bp[1] + 8.0, 16, C[4], 0.25 * k)

	func sea(p, fade: float) -> void:
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var c_i := PackedInt32Array()
				c_i.resize(C.size())
				for ci in C.size():
					c_i[ci] = int(C[ci])
				nat.water_wave_crash_body(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, fade, 0.0, 0.0, 1.0, EDGE, 0.0]))
				return
		for X in range(-int(EDGE), int(EDGE)):
			var x := X + 0.5
			var edge := 1.0 - M.smooth(EDGE - 30.0, EDGE, absf(x))
			var a := fade * edge
			if a <= 0.02:
				continue
			var g := M.noise(x * 0.3 - t * 3.0, S + 4)
			p.dot(X, 0, C[6] if g > 0.55 else C[4], a * 1.2)
			p.blend(x, 1.5, C[2], 0.6 * a)
			p.blend(x, 2.5, C[1], 0.45 * a)

	func update(dt: float) -> void:
		t += dt
		var k := lip_k(t)
		if t < CRASH and crest_h(t) > 14.0 and R.chance(0.5):
			var xc := crest_x(t)
			var A := crest_h(t)
			ps.spawn(SIM.P.FLAKE, xc + R.range(-4, 3), -A - R.range(0, 2), -R.range(20, 60), -R.range(10, 40), R.range(0.5, 0.9), CL.WHITE if R.chance(0.5) else C[6], R.range(0.6, 1.3))
		if k > 0.3 and t < CRASH and R.chance(0.35):
			var lp := lip(1.0, t)
			drops.add({ x = lp[0], z = R.range(-3, 3), h = -lp[1], vx = R.range(30, 90), vz = R.range(-10, 10), vh = R.range(-20, 40), s = (2 if R.chance(0.3) else 1) })
		if not crashed and t >= CRASH:
			crashed = true
			var X0: float = lip(1.0, CRASH - 0.001)[0]
			lights.add(X0, -20, 56, C[5], 0.8, 0.55)
			lights.add(X0, -4, 22, CL.WHITE, 0.6, 0.1)
			for i in 46:
				var a: float = R.range(-0.9, 0.6) * PI
				var v: float = R.range(30, 120)
				drops.add({ x = X0 + R.range(-6, 6), z = R.range(-4, 4), h = R.range(2, 8), vx = M.cos(a) * v * 0.85 + 18.0, vz = M.sin(a) * v * 0.5, vh = R.range(120, 320), s = (3 if R.chance(0.15) else (2 if R.chance(0.35) else 1)), delay = R.range(0, 0.1) })
			for i in 14:
				drops.add({ x = X0 + R.range(-3, 3), z = R.range(-2, 2), h = R.range(2, 6), vx = R.range(-15, 25), vz = R.range(-8, 8), vh = R.range(220, 300), s = (2 if R.chance(0.3) else 1), delay = R.range(0.04, 0.16) })
			for i in 34:
				puff(X0 + R.range(-12, 10), -R.range(2, 12), R.range(-40, 130), -R.range(30, 150), R.range(1, 2), R.range(1.8, 4.2), R.range(0.4, 0.95), R.range(0, 0.14))
			for i in 34:
				var a: float = R.range(-PI * 0.95, -PI * 0.05)
				var v: float = R.range(40, 160)
				ps.spawn(SIM.P.FLAKE, X0 + R.range(-8, 8), -R.range(4, 14), M.cos(a) * v + 25.0, M.sin(a) * v, R.range(0.6, 1.3), CL.WHITE if R.chance(0.5) else C[6], R.range(0.6, 1.4), R.range(0, 0.1))
			for i in 12:
				mist.add(X0 + R.range(-10, 14), -R.range(3, 16), R.range(-20, 70), -R.range(6, 24), 3, R.range(9, 15), R.range(1.1, 1.7), C[6] if R.chance(0.5) else CL.WHITE, 0.26, R.range(0, 0.2))
			for i in 10:
				ps.spawn(SIM.P.STAR, X0 + R.range(-20, 24), -R.range(6, 40), 0, -5, R.range(0.3, 0.6), C[6], R.range(1, 2.4), R.range(0.05, 0.4))
			rings.add(X0, 0, 6, 40, 1.2, { n = 2, gap = 3, k = 1.1, hot = 0.12 })
		if crashed and t < CRASH + 1.1 and R.chance(0.45 * (1.0 - (t - CRASH) / 1.1)):
			var x: float = crest_x(t) + R.range(-6, 14)
			puff(x, -R.range(1, 4), R.range(10, 40), -R.range(10, 40), R.range(0.9, 1.8), R.range(1.8, 3.6), R.range(0.4, 0.8))
		if crashed and t < CRASH + 0.8 and R.chance(0.12):
			mist.add(crest_x(t) + R.range(-8, 8), -R.range(2, 6), R.range(10, 40), -R.range(3, 10), 3, R.range(7, 11), R.range(0.8, 1.1), C[6], 0.2)
		for i in range(puffs.size() - 1, -1, -1):
			var f: Dictionary = puffs[i]
			if f.delay > 0.0:
				f.delay -= dt
				continue
			f.life -= dt
			if f.life <= 0.0:
				puffs.remove_at(i)
				continue
			f.vx -= f.vx * 2.5 * dt
			f.vy += (160.0 - f.vy * 2.5) * dt
			f.x += f.vx * dt
			f.y = minf(f.y + f.vy * dt, -1.0)
		for i in range(plinks.size() - 1, -1, -1):
			plinks[i].age += dt
			if plinks[i].age > 0.12:
				plinks.remove_at(i)
		drops.update(dt)
		rings.update(dt)
		mist.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o) -> void:
		var fade := M.smooth(0.0, 0.25, t) * (1.0 - M.smooth(SELF.META.duration - 0.7, SELF.META.duration - 0.1, t))
		sea(p, fade)
		rings.draw(p, C, -1)
		drops.draw(p, C, "back")

	func draw(p, _t: float, _o) -> void:
		var fade := M.smooth(0.0, 0.25, t) * (1.0 - M.smooth(SELF.META.duration - 0.7, SELF.META.duration - 0.1, t))
		body(p, fade)
		curl(p)
		rings.draw(p, C, 1)
		if crashed:
			var k := 1.0 - M.smooth(CRASH + 0.4, SELF.META.duration - 0.15, t)
			var xc_l := crest_x(t)
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				var c_i := PackedInt32Array()
				c_i.resize(C.size())
				for ci in C.size():
					c_i[ci] = int(C[ci])
				p._get_nat().water_wave_crash_body(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, 1.0, xc_l, 0.0, 1.0, EDGE, k]))
			else:
				var x0 := -20.0
				var x1 := xc_l + 10.0
				for X in range(int(floor(x0)), int(x1)):
					var x := X + 0.5
					var n := 1.0 - absf(M.noise2(x * 0.35, t * 0.8, S + 7)) * 4.0
					if n > 1.15 - k * 1.1:
						p.px(X, 0, CL.WHITE if n > 1.4 - k else C[6])
					if n > 1.4 - k * 0.9:
						p.px(X, 1, C[5])
		for f in puffs:
			if f.delay > 0.0:
				continue
			var g: float = 1.0 - f.life / f.max
			var r: float = (f.r0 + (f.r1 - f.r0) * M.ease("outCubic", g)) * (1.0 - M.smooth(0.7, 1.0, g))
			if r > 0.6:
				L.billow(p, f.x, f.y, r, C)
		for q in plinks:
			if q.age < 0.06:
				p.px(q.x, q.y, CL.WHITE)
			p.glow(q.x, q.y, 4, C[5], 0.25 * (1.0 - q.age / 0.12))
		drops.draw(p, C, "front")
		var f := (t - CRASH) / 0.08
		if f >= 0.0 and f < 1.0:
			var X0: float = lip(1.0, CRASH - 0.001)[0]
			p.circle(X0, -3, 8.0 * (1.0 - f * 0.4), CL.WHITE)
			p.ellipse(X0, 0, 14, 2.6, func(d: float, _a: float) -> int: return CL.WHITE if d < 0.6 else C[6])
		ps.draw(p)
		mist.draw(p, C[5])
		lights.draw(p)
		if t < CRASH:
			p.glow(crest_x(t) + 4.0, -crest_h(t) + 2.0, 26, C[4], 0.22 * M.smooth(0.2, CRASH, t))
			p.glow_line(crest_x(t) - 26.0, -crest_h(t) * 0.45, crest_x(t), -crest_h(t), 10, C[5], 0.14 * M.smooth(0.2, CRASH, t))
		else:
			p.glow(crest_x(t), -10, 34, C[4], 0.26 * (1.0 - M.smooth(CRASH, SELF.META.duration - 0.3, t)))
