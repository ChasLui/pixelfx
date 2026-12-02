extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Geyser",
	desc = "A pool heaves and burbles faster and faster, then blasts a white column of water skyward with a churning foam head; it rains back down in drops and steam, slumps and sputters out.",
	tags = ["water", "geyser", "eruption", "steam", "column", "nature", "one-shot"],
	size = Vector2i(184, 168),
	origin = Vector2i(92, 146),
	duration = 5.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		height = 100,
		seed = 4,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/water/geyser.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

	const SY := 0.22
	const G := 820.0
	const ERUPT := 1.15
	const FALL := 2.6
	const GONE := 3.3
	const SPURTS := [[0.46, 7.0], [0.72, 12.0], [0.92, 9.0], [1.04, 15.0], [3.45, 15.0], [3.85, 8.0]]

	var C: Array
	var R
	var HMAX: float
	var S: float
	var ps
	var mist
	var lights
	var rings
	var plinks: Array = []
	var pops: Array = []
	var V0: float
	var drops
	var done := {}
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		HMAX = o.height
		S = o.seed
		ps = SIM.Particles.new({ rng = R })
		mist = L.Mist.new()
		lights = SIM.Lights.new()
		rings = L.Ripples.new({ sy = SY })
		V0 = sqrt(2.0 * G * HMAX)
		drops = L.Drops.new({ sy = SY, g = G, onLand = Callable(self, "_on_land") })

	func _on_land(d: Dictionary) -> void:
		var in_pool := sqrt(d.x * d.x + d.z * d.z) < pool_r(t)
		rings.add(d.x, d.z, 0.6, (2.5 if in_pool else 1.5) + d.s * 1.6, 0.32 + d.s * 0.1, { n = 1, k = (0.95 if in_pool else 0.7), hot = 0.05 })
		plinks.append({ x = d.x, y = d.z * SY, s = d.s, age = 0.0 })
		if d.s > 1.0 and not d.get("small", false):
			for i in 2:
				var a: float = R.range(0, M.TAU)
				var v: float = R.range(8, 28)
				drops.add({ x = d.x, z = d.z, h = 0.5, vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(45, 95), s = 1, small = true, life = 1.0 })

	func pool_r(tt: float) -> float:
		return (12.0 + 7.0 * M.smooth(0.0, 1.0, tt) + 15.0 * M.ease("outCubic", M.clamp((tt - ERUPT) / 1.2))) * (1.0 - 0.25 * M.smooth(GONE, 4.6, tt))

	func pool_k(tt: float) -> float:
		return M.smooth(0.0, 0.2, tt) * (1.0 - M.smooth(4.0, 4.85, tt))

	func top(tt: float) -> float:
		if tt < ERUPT or tt > GONE:
			return 0.0
		return HMAX * M.ease("outCubic", M.clamp((tt - ERUPT) / 0.3)) * (0.93 + 0.07 * M.noise(tt * 2.2, S)) * (1.0 - M.ease("inQuad", M.clamp((tt - FALL) / (GONE - FALL))))

	func head(tt: float) -> float:
		return M.smooth(ERUPT + 0.08, ERUPT + 0.3, tt) * (1.0 - M.smooth(FALL + 0.1, FALL + 0.45, tt))

	func spurt(tt: float) -> float:
		var h := 0.0
		for e in SPURTS:
			h = maxf(h, e[1] * M.sin(PI * M.clamp((tt - e[0]) / 0.2)))
		return h

	func _once(key: String, at: float) -> bool:
		if done.has(key) or t < at:
			return false
		done[key] = true
		return true

	func _emit(rate: float, dt: float) -> bool:
		return R.chance(minf(1.0, rate * dt))

	func column(p, H: float, thin: float) -> void:
		if H < 1.0:
			return
		p.shade(-22, -H - 2, 22, 0, func(x: float, y: float, out) -> void:
			var h := -y
			var v := h / H
			var sway := M.noise(t * 1.6 + h * 0.025, S + 5) * 2.5 * v
			var rag := M.noise2(h * 0.2 - t * 11.0, 3.0 if x < sway else 7.0, S + 6) * (0.5 + 1.8 * v)
			var w := (3.6 + 7.5 * M.pow(v, 1.8)) * thin + rag
			var q := (x - sway) / maxf(1.0, w)
			var aq := absf(q)
			if aq > 1.0:
				return
			var X := floorf(x)
			var tau := (V0 - sqrt(maxf(0.0, V0 * V0 - 2.0 * G * minf(h, HMAX * 0.96)))) / G
			var streak := M.noise2(X * 1.618 + 0.3, (tau - t) * 14.0, S)
			var body := M.noise2(floorf((x + 40.0) / 2.0) * 2.3, (tau - t) * 5.0, S + 1)
			var lvl := 0 if aq < 0.42 else (1 if aq < 0.7 else (2 if aq < 0.9 else 3))
			if q > 0.38:
				lvl += 1
			if streak > 0.28:
				lvl -= 1
			if body < -0.4:
				lvl += 1
			out.c = [CL.WHITE, C[6], C[5], C[4], C[3]][clampi(lvl, 0, 4)])
		p.glow_line(0, 0, 0, -H, 16.0 + 8.0 * thin, C[5], 0.12 * thin)

	func foam_head(p, H: float, k: float, back: bool) -> void:
		if k <= 0.01 or H < 4.0:
			return
		if back:
			for i in 16:
				var side := 1.0 if i % 2 else -1.0
				var x0: float = side * (5.0 + 9.0 * RNG.rand(i, S + 20)) * k
				var seg: float = (14.0 + 26.0 * RNG.rand(i, S + 21)) * k
				var speed := 70.0 + 50.0 * RNG.rand(i, S + 22)
				for j in 3:
					var f := fmod(t * speed / seg + j / 3.0 + RNG.rand(i, S + 23), 1.0)
					var y0 := -H + 2.0 + f * seg
					var x := x0 + side * f * f * 6.0
					var ln := 1.0 + 4.0 * f * (1.0 - f) * 2.0
					if f < 0.85:
						p.line(x, y0, x + side * 0.6, y0 + ln, C[6] if f < 0.4 else (C[5] if f < 0.7 else C[4]))
		for i in 12:
			var a := (float(i) / 12.0) * M.TAU + t * (1.3 if i % 2 else -1.1)
			var z := M.sin(a)
			if (z < 0.0) != back:
				continue
			var rho := (3.0 + 7.0 * RNG.rand(i, S)) * k
			var x := M.cos(a) * rho * 1.25 + M.noise(t * 3.0 + i, S + 8) * 2.5
			var y := -H + z * rho * 0.45 + (rho / 10.0) * 4.0 - 4.0 * (1.0 - rho / (10.0 * k)) + M.noise(t * 3.0 + i + 50.0, S + 9) * 2.5
			var r := (2.0 + 2.6 * RNG.rand(i, S + 2) + 0.7 * M.sin(t * 7.0 + i)) * k
			if back:
				L.billow(p, x, y, r, [C[0], C[1], C[2], C[3], C[3], C[4], C[5], C[5]])
			else:
				p.circle(x + r * 0.15, y + r * 0.25, r, C[4])
				p.circle(x, y, r * 0.82, C[5] if rho > 6.0 * k else C[6])
				p.circle(x - r * 0.25, y - r * 0.3, r * 0.5, CL.WHITE)
		if not back:
			p.glow(0, -H - 2, 38, C[5], 0.34 * k)

	func update(dt: float) -> void:
		t += dt
		var H := top(t)
		var hk := head(t)
		var k := t / ERUPT
		if t < ERUPT and _emit(1.5 + 9.0 * k * k, dt):
			var a: float = R.range(0, M.TAU)
			var r: float = R.range(0, 7)
			var x := M.cos(a) * r
			var z := M.sin(a) * r
			pops.append({ x = x, y = z * SY - R.range(1, 3), age = 0.0, r = R.range(1, 2) })
			rings.add(x, z, 1, R.range(5, 9), 0.55, { n = 1, k = 0.85 })
			var bi := 0
			while bi < R.int_r(1, 3):
				drops.add({ x = x, z = z, h = 2.0, vx = R.range(-25, 25), vz = R.range(-15, 15), vh = R.range(50, 120), s = 1, small = true, life = 1.0 })
				bi += 1
		if t < ERUPT and _emit(3.0 + 7.0 * k, dt):
			mist.add(R.range(-8, 8), -R.range(1, 5), R.range(-10, 10), -R.range(6, 18), 2, R.range(5, 9), R.range(0.9, 1.5), C[6], 0.22)
		for e in SPURTS:
			if _once("spurt" + str(e[0]), e[0] + 0.08):
				for i in 3 + int(M.jround(e[1] / 4.0)):
					var a: float = R.range(0, M.TAU)
					var v: float = R.range(10, 40)
					drops.add({ x = 0.0, z = 0.0, h = e[1] * 0.8, vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(20, 90), s = 2 if R.chance(0.3) else 1 })
		if _once("erupt", ERUPT):
			lights.add(0, -26, 64, C[5], 0.85, 0.6)
			lights.add(0, -4, 28, CL.WHITE, 0.75, 0.1)
			rings.add(0, 0, 6, 40, 1.2, { n = 2, gap = 3, k = 1.2, hot = 0.12, glint = 1 })
			for i in 44:
				var a: float = R.range(0, M.TAU)
				var v: float = R.range(30, 120)
				drops.add({ x = M.cos(a) * 3.0, z = M.sin(a) * 3.0, h = R.range(2, 10), vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(180, 400), s = (3 if R.chance(0.15) else (2 if R.chance(0.35) else 1)), delay = R.range(0, 0.12) })
			for i in 12:
				var s := 1.0 if i % 2 else -1.0
				mist.add(s * R.range(3, 9), -R.range(1, 6), s * R.range(30, 80), -R.range(4, 18), 3, R.range(9, 14), R.range(1.2, 1.9), C[6] if R.chance(0.5) else CL.WHITE, 0.3, R.range(0, 0.15))
			for i in 14:
				ps.spawn(SIM.P.STAR, R.range(-16, 16), -R.range(8, 80), R.range(-10, 10), -6, R.range(0.3, 0.7), CL.WHITE if R.chance(0.5) else C[6], R.range(1, 2.6), R.range(0.05, 0.5))
		if hk > 0.0:
			if _emit(60.0 * hk, dt):
				var a: float = R.range(0, M.TAU)
				var v: float = R.range(10, 60)
				drops.add({ x = R.range(-9, 9), z = R.range(-4, 4), h = H + R.range(-8, 3), vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(-40, 60), s = (3 if R.chance(0.08) else (2 if R.chance(0.3) else 1)) })
			if _emit(9.0 * hk, dt):
				mist.add(R.range(-8, 8), -H + R.range(-6, 2), R.range(-34, 34), -R.range(14, 34), 3, R.range(8, 13), R.range(0.9, 1.4), C[6] if R.chance(0.6) else CL.WHITE, 0.2)
			if _emit(5.0 * hk, dt):
				mist.add(R.sign_r() * R.range(3, 9), -R.range(1, 6), R.sign_r() * R.range(20, 50), -R.range(2, 10), 3, R.range(8, 12), R.range(1, 1.6), C[6], 0.22)
			if _emit(40.0 * hk, dt):
				var s: int = R.sign_r()
				var hh: float = R.range(8, H * 0.95)
				ps.spawn(SIM.P.FLAKE, s * (3.0 + 6.0 * M.pow(hh / H, 1.8)), -hh, s * R.range(10, 45), R.range(-20, 10), R.range(0.6, 1.2), CL.WHITE if R.chance(0.5) else C[6], R.range(0.6, 1.3))
			if _emit(4.0 * hk, dt):
				rings.add(R.range(-2, 2), R.range(-2, 2), 4, pool_r(t) * R.range(0.7, 1), 0.9, { n = 1, k = 0.8 })
			if _emit(7.0 * hk, dt):
				ps.spawn(SIM.P.STAR, R.range(-14, 14), -R.range(10, H + 8), R.range(-6, 6), -4, R.range(0.25, 0.55), CL.WHITE if R.chance(0.4) else C[6], R.range(0.8, 2.2), 0)
		if _once("collapse", FALL + 0.12):
			for i in 40:
				var a: float = R.range(0, M.TAU)
				var v: float = R.range(15, 80)
				drops.add({ x = R.range(-6, 6), z = R.range(-3, 3), h = top(t) + R.range(-8, 4), vx = M.cos(a) * v, vz = M.sin(a) * v, vh = R.range(-40, 60), s = (3 if R.chance(0.12) else (2 if R.chance(0.35) else 1)), delay = R.range(0, 0.25) })
			for i in 6:
				mist.add(R.range(-8, 8), -top(t) + R.range(-6, 6), R.range(-34, 34), -R.range(10, 26), 4, R.range(9, 13), R.range(0.8, 1.2), C[6], 0.18)
		for i in range(pops.size() - 1, -1, -1):
			pops[i].age += dt
			if pops[i].age > 0.12:
				pops.remove_at(i)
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
		var pr := pool_r(t)
		var pk := pool_k(t)
		if pk > 0.0:
			p.each(-pr, -pr * SY, pr, pr * SY, func(x: float, y: float, sx: int, sy: int) -> void:
				var d := M.pow(x / pr, 2.0) + M.pow(y / (pr * SY), 2.0)
				if d > 1.0:
					return
				p.blend_px(sx, sy, C[2] if d < 0.15 else C[1], 0.6 * pk * minf(1.0, (1.0 - d) * 4.0))
				if y < 0.0 and d > 0.78 and d < 0.95:
					p.blend_px(sx, sy, C[4], 0.7 * pk))
		rings.draw(p, C, -1)
		var u := (t - ERUPT) / 0.4
		if u > 0.0 and u < 1.0:
			L.ring(p, 0, 0.5, 6.0 + 42.0 * M.ease("outCubic", u), SY, 1.5 * (1.0 - u), C, { n = 3, gap = 1.6 + 2.0 * u, half = -1, hot = u < 0.3, seed = 9 })
		foam_head(p, top(t), head(t), true)
		drops.draw(p, C, "back")

	func draw(p, _t: float, _o) -> void:
		var H := top(t)
		var hk := head(t)
		var k := M.clamp(t / ERUPT)
		var thin := M.smooth(ERUPT, ERUPT + 0.12, t) * (1.0 - 0.55 * M.smooth(FALL, GONE, t))
		rings.draw(p, C, 1)
		var u := (t - ERUPT) / 0.4
		if u > 0.0 and u < 1.0:
			L.ring(p, 0, 0.5, 6.0 + 42.0 * M.ease("outCubic", u), SY, 1.5 * (1.0 - u), C, { n = 3, gap = 1.6 + 2.0 * u, half = 1, hot = u < 0.3, seed = 9 })
		var fk := M.smooth(ERUPT, ERUPT + 0.3, t) * (1.0 - M.smooth(GONE - 0.3, 4.4, t))
		if fk > 0.0:
			L.lace(p, 0, 0, 8.0 + 10.0 * fk, (8.0 + 10.0 * fk) * SY + 0.5, fk, C, t, S)
		if t < ERUPT + 0.05:
			var beat := M.pow(maxf(0.0, M.sin(t * (8.0 + 18.0 * k * k))), 3.0)
			var rd := 4.0 + 3.5 * k + 1.5 * beat
			var hd := 1.5 + 3.0 * k + 3.0 * beat
			p.shade(-rd - 1, -hd - 1, rd + 1, 0.5, func(x: float, y: float, out) -> void:
				var dx := x / rd
				var dy := y / hd
				var d := dx * dx + dy * dy
				if d > 1.0 or y > 0.5:
					return
				var lit := -dx * 0.7 - dy * 0.7
				var rim := d > 0.68
				out.c = (CL.WHITE if lit > 0.3 else (C[6] if lit > -0.15 else C[4])) if rim else (C[6] if lit > 0.55 else (C[5] if lit > 0.12 else (C[4] if lit > -0.3 else C[3]))))
			p.px(-rd * 0.35, -hd * 0.6, CL.WHITE)
			p.glow(0, -5, 16.0 + 16.0 * k + 8.0 * beat, C[5], 0.06 + 0.12 * k + 0.12 * beat)
		var sp := spurt(t)
		if sp > 1.0 and H < 1.0:
			p.shade(-2, -sp - 1, 2, 0, func(x: float, y: float, out) -> void:
				var q := x / (1.0 + 0.8 * (1.0 + y / sp))
				if absf(q) > 1.0:
					return
				out.c = C[6] if q < -0.3 else (CL.WHITE if q < 0.35 else C[5]))
			p.circle(0, -sp, 1.3, C[6])
			p.px(0, -sp - 1, CL.WHITE)
			p.glow_line(0, 0, 0, -sp, 8, C[5], 0.3)
		column(p, H, thin)
		if hk > 0.0 or (H > 1.0 and t < GONE):
			for i in 7:
				var a := (float(i) / 7.0) * M.TAU + t * 2.1
				var r := 4.0 + 2.0 * M.sin(t * 5.0 + i * 1.7)
				var x := M.cos(a) * r * 1.3
				var y := M.sin(a) * r * SY - 2.0
				L.billow(p, x, y, (1.6 + 1.2 * RNG.rand(i, S + 4)) * maxf(hk, thin * 0.6), C)
		foam_head(p, H, hk, false)
		for q in pops:
			var g: float = q.age / 0.12
			for d in [[1, 0], [-1, 0], [0.7, -0.7], [-0.7, -0.7], [0, -1]]:
				p.dot(q.x + d[0] * (q.r + 3.0 * g), q.y + d[1] * (q.r + 3.0 * g), C[6], 1.0 - g)
		for q in plinks:
			var g: float = q.age / 0.14
			if g < 0.5:
				p.px(q.x, q.y, CL.WHITE)
			if q.s > 1.0:
				p.line(q.x, q.y - 1, q.x, q.y - 1.0 - 3.0 * (1.0 - g), CL.WHITE if g < 0.4 else C[6])
			p.glow(q.x, q.y, 4, C[5], 0.25 * (1.0 - g))
		drops.draw(p, C, "front")
		var f := (t - ERUPT) / 0.07
		if f >= 0.0 and f < 1.0:
			p.circle(0, -4, 7.0 * (1.0 - f * 0.4), CL.WHITE)
			p.ellipse(0, 0, 12, 2.6, func(d: float, _a: float) -> int: return CL.WHITE if d < 0.6 else C[6])
		ps.draw(p)
		mist.draw(p, C[5])
		lights.draw(p)
		if H > 1.0:
			p.glow_line(0, 0, 0, -H, 26, C[4], 0.2 * thin)
		p.glow(0, -2, 46, C[4], 0.24 * maxf(hk, 0.3 * k * (1.0 if t < ERUPT else 0.0)))
		p.glow(0, 2, 60, C[3], 0.12 * pool_k(t))
