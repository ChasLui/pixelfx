const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Shotgun blast",
	desc = "A shotgun blast from a muzzle `height` px above the floor (the origin): a wide ragged fan of flame, pellet streaks, a heavy rolling smoke cloud, a red shell kicked out on the pump.",
	tags = ["projectile", "muzzle", "gun", "shotgun", "flash", "smoke", "casing", "directional", "one-shot"],
	size = Vector2i(160, 88),
	origin = Vector2i(44, 82),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		smoke = ["#221e2a", "#36313f", "#4e4858", "#6a6474", "#888192", "#a8a1b1", "#c8c1cf"],
		shell = ["#4a0f14", "#9a1e22", "#d8423a", "#8c5c1c", "#e9b54a"],
		height = 26,
		seed = 5,
	},
}

static func _fan(R: Array, f: int) -> Array:
	var k := 1.0 if f == 1 else (0.82 if f == 2 else 0.55)
	var w := 1.0 if f == 1 else 1.25
	var L := [{ off = 0.5, a = 0.0, len = 11 * k, wid = 3.6 * w, core = 0.5 }]
	for i in 9:
		var u: float = i / 8.0 - 0.5
		var a: float = u * 1.15 + R[i * 3] * 0.12
		var ln: float = (17 + 11 * (1 - absf(u) * 1.4) + R[i * 3 + 1] * 7) * k
		L.append({ off = 2.0, a = a, len = ln, wid = (1.7 + R[i * 3 + 2]) * w, core = 0.32 if f == 1 else 0.0 })
	if f == 1:
		for s in [-1, 1]:
			L.append({ off = 1.0, a = s * (1.6 + R[27 + (1 if s > 0 else 0)] * 0.4), len = 5 + R[29] * 3, wid = 1.2, core = 0.0 })
	return L

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/projectiles/muzzle-shotgun.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

	const F1 := 1.0 / 30.0

	var F: Array
	var SM: Array
	var SH: Array
	var H: float
	var MY: float
	var R
	var ps
	var smoke
	var right: float
	var jit: Array
	var pellets: Array
	var shell: Dictionary
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 9)
		SM = CL.fit(o.smoke, 7)
		SH = CL.fit(o.shell, 5)
		H = o.height
		MY = -H
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [F[7], F[6], F[4], F[3]] })
		smoke = LIB.Smoke.new(R)
		right = SELF.META.size[0] - SELF.META.origin[0] - 2
		jit = []
		for i in 32:
			jit.append(R.next())
		pellets = []
		for i in 10:
			pellets.append({ a = R.range(-0.13, 0.13), v = R.range(900, 1150), d0 = R.range(0, 4) })
		for i in 16:
			var a: float = R.range(-0.55, 0.55)
			var sp: float = R.range(180, 460)
			ps.spawn(SIM.P.SPARK, 4, MY, M.cos(a) * sp, M.sin(a) * sp - 20, R.range(0.08, 0.3))
		for i in 7:
			var a: float = R.range(-0.5, 0.3)
			var sp: float = R.range(70, 200)
			ps.spawn(SIM.P.EMBER, 4, MY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.4, 0.9), F[5])
		for i in 26:
			var a: float = R.range(-0.45, 0.35)
			var sp: float = R.range(60, 230) * (1.15 if i < 8 else 0.8)
			smoke.add({ x = 4 + R.range(0, 4), y = MY + R.range(-1.5, 1.5), vx = M.cos(a) * sp, vy = M.sin(a) * sp, r0 = R.range(2.5, 3.5), r1 = R.range(7, 12.5), life = R.range(2.1, 2.9), a = R.range(0.55, 0.72), b = R.range(0.9, 1), drag = R.range(2.6, 3.6), rise = R.range(9, 15), grow = R.range(1.8, 2.8), warm = 1, delay = R.range(0, 0.04) })
		for i in 6:
			smoke.add({ x = 2, y = MY, vx = R.range(15, 50), vy = -R.range(10, 25), r0 = 1.5, r1 = R.range(4, 6), life = R.range(1.8, 2.4), a = 0.5, b = 1, drag = 2, rise = 10, curl = -R.range(1.5, 3), warm = 0.6, delay = 0.08 + i * 0.05 })
		shell = { t0 = 0.42, vx = -R.range(30, 55), vy = -R.range(110, 150), va = R.sign_r() * R.range(16, 24), a0 = R.range(0, 6.28) }

	func update(dt: float) -> void:
		t += dt
		ps.update(dt)
		smoke.update(dt)

	func draw(p, _t: float, _o: Dictionary) -> void:
		var pop := M.exp(-(t + 0.008) / 0.05)
		var list: Array = smoke.puffs()
		for q in list:
			q.w *= 0.25 + pop * 1.2
		LIB.cloud(p, list, SM, [SM[0], CL.mix(F[1], SM[1], 0.5), CL.mix(F[2], SM[2], 0.4), F[3], F[4], F[5], F[7]], { dens = 1.4, max = 0.86, lit = 1.4 })
		if t > shell.t0 and t < SELF.META.duration - 0.05:
			var k := LIB.casing(-9, MY, shell.vx, shell.vy, shell.va, t - shell.t0, 850.0, -1.0, 0.35, shell.a0)
			var ca: float = M.cos(k.a)
			var sa: float = M.sin(k.a)
			var fade: float = M.clamp((SELF.META.duration - 0.05 - t) / 0.3)
			var d := -1.5
			while d <= 1.5:
				var col: int
				if d > 0.8:
					col = SH[4] if d > 1.2 else SH[3]
				elif d > -0.6:
					col = SH[2]
				else:
					col = SH[1]
				p.dot(k.x + ca * d, k.y + sa * d - 0.5, col, fade)
				d += 0.5
			d = -1.0
			while d <= 1.0:
				p.dot(k.x + ca * d - sa, k.y + sa * d + ca - 0.5, SH[3] if d > 0.6 else SH[0], fade)
				d += 0.5
			if k.hit >= 0 and k.hit < 0.07:
				p.glow(k.x, k.y, 5, SH[4], 0.5 * (1 - k.hit / 0.07))
		if t < 3 * F1:
			var f: int = 1 if t < F1 else (2 if t < 2 * F1 else 3)
			var cols: Array = [CL.WHITE, F[7], F[6], F[3]] if f == 1 else ([F[7], F[6], F[4], F[2]] if f == 2 else [F[5], F[4], F[3], F[1]])
			LIB.flash(p, 0, MY, 0, SELF._fan(jit, f), cols, f + 9)
		if t < 0.2:
			for q in pellets:
				var head: float = 6 + q.d0 + q.v * t
				var tail: float = maxf(4, head - 26)
				var ca := M.cos(q.a)
				var sa := M.sin(q.a)
				var d := tail
				while d <= head:
					var x: float = ca * d
					if x > right:
						break
					var u: float = (d - tail) / maxf(1, head - tail)
					p.dot(x, MY + sa * d, CL.WHITE if u > 0.85 else (F[6] if u > 0.5 else F[4]), 1.0 if u > 0.3 else u / 0.3)
					d += 0.5
				if ca * head < right:
					p.glow(ca * head, MY + sa * head, 4, F[6], 0.5)
		ps.draw(p)
		p.glow(8, MY, 46, F[4], 0.95 * pop)
		p.glow(4, MY, 12, CL.WHITE, 0.6 * pop)
		p.glow(10, 0, 30, F[4], 0.28 * pop)
