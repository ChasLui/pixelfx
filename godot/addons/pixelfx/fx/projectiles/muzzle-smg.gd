const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "SMG burst",
	desc = "Sustained fire at twelve rounds a second: each shot a different spiky flash with a white core, sparks, smoke wisps piling up and drifting, brass casings bouncing on the floor.",
	tags = ["projectile", "muzzle", "gun", "automatic", "flash", "smoke", "casing", "directional", "loop"],
	size = Vector2i(112, 72),
	origin = Vector2i(56, 66),
	duration = 1.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		brass = ["#4a2e10", "#8c5c1c", "#d9a441", "#ffe39a"],
		smoke = ["#26222e", "#3b3644", "#544e5e", "#6f6979", "#8c8596", "#aca5b5", "#cbc4d2"],
		height = 26,
		seed = 6,
	},
}

const SHOTS := 12
const F1 := 1.0 / 30.0

static func _shots(t: float, D: float, life: float, fn: Callable) -> void:
	for s in SHOTS:
		var age: float = M.wrap(t - (s * D) / SHOTS + 1e-7, D)
		while age < life:
			fn.call(s, age)
			age += D

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 9)
	var B: Array = C.fit(o.brass, 4)
	var SM: Array = C.fit(o.smoke, 7)
	var S = o.seed
	var D: float = META.duration
	var H = o.height
	var MX := 0.0
	var MY = -H
	var SP := [F[7], F[6], F[4], F[3]]
	var top: float = -META.origin[1] + 1
	var pop := 0.0
	for s in SHOTS:
		var age: float = M.wrap(t - (s * D) / SHOTS + 1e-7, D)
		while age < 0.2:
			pop = maxf(pop, M.exp(-(age + 0.008) / 0.035))
			age += D
	var puffs := []
	_shots(t, D, 2.2, func(s: int, age: float) -> void:
		for j in 3:
			var r = RNG.rng(S, s, j, 3)
			var life: float = r.range(1.5, 2.2)
			var dl: float = j * 0.03
			if age < dl or age - dl >= life:
				continue
			var a: float = age - dl
			var k := a / life
			var port := j == 2
			var vx: float = r.range(-12, 6) if port else r.range(45, 100) * (1 - j * 0.4)
			var vy: float = -r.range(14, 26) if port else -r.range(4, 16)
			var x: float = (-7.0 if port else MX + 3.0) + (vx * (1.0 - M.exp(-3.2 * a))) / 3.2 - r.range(3, 7) * a * a + M.sin(a * 2.1 + r.range(0, M.TAU)) * a * 2.5
			var y: float = (MY - 2.0 if port else MY) + (vy * (1.0 - M.exp(-2.4 * a))) / 2.4 - 0.5 * r.range(9, 16) * a * a
			var rad: float = (1.0 if port else 1.2) + r.range(2, 4.5) * (1.0 - M.exp(-1.4 * a))
			if y - rad < top + 1:
				continue
			var edge: float = minf(1.0, (y - rad - top) / 12.0)
			puffs.append({ x = x, y = y, r = rad, a = minf(1.0, a * 10.0) * M.pow(1.0 - k, 1.6) * (0.24 if port else 0.34) * edge, b = M.clamp(0.92 - k * 0.6), w = pop * M.exp(-sqrt((x - MX) * (x - MX) + (y - MY) * (y - MY)) / 9.0) })
	)
	LIB.cloud(p, puffs, SM, [SM[0], C.mix(F[1], SM[1], 0.5), C.mix(F[2], SM[2], 0.4), F[3], F[4], F[5], F[7]], { dens = 1.4, max = 0.7, lit = 1.3 })
	_shots(t, D, D, func(s: int, age: float) -> void:
		var r = RNG.rng(S, s, 7)
		var k := LIB.casing(-7, MY - 1, -r.range(18, 48), -r.range(85, 135), r.sign_r() * r.range(20, 32), age, 850.0, -0.5, 0.42, r.range(0, M.TAU))
		LIB.draw_casing(p, k, B, M.clamp((D - age) / 0.25))
	)
	_shots(t, D, 2 * F1, func(s: int, age: float) -> void:
		var r = RNG.rng(S, s)
		var f: int = 1 if age < F1 else 2
		var tilt: float = r.range(-0.06, 0.06)
		var size: float = r.range(0.95, 1.2)
		var L := LIB.flash_shape(r, f, { size = size, spike = [12.0, 21.0], diag = [6.0, 11.0], cross = [4.0, 7.5], back = [2.5, 5.0] })
		var cols: Array = [C.WHITE, F[7], F[6], F[3]] if f == 1 else [F[7], F[6], F[4], F[2]]
		LIB.flash(p, MX, MY, tilt, L, cols, s * 7 + f)
	)
	_shots(t, D, 0.3, func(s: int, age: float) -> void:
		for j in 5:
			var r = RNG.rng(S, s, j, 11)
			var life: float = r.range(0.05, 0.16) * (1.8 if j > 2 else 1.0)
			if age >= life:
				continue
			var a: float = r.range(-0.3, 0.3)
			var sp: float = r.range(170, 380) * (0.5 if j > 2 else 1.0)
			var pos := FLY.fly(MX + 2, MY, M.cos(a) * sp, M.sin(a) * sp, age, 420, 2.2)
			var vel := FLY.flyV(M.cos(a) * sp, M.sin(a) * sp, age, 420, 2.2)
			if j > 2:
				p.px(pos[0], pos[1], F[6] if age / life < 0.5 else F[4])
			else:
				LIB.spark(p, pos[0], pos[1], vel[0], vel[1], 1.0 - age / life, SP, 0.45, 0.011)
	)
	_shots(t, D, 0.15, func(_s: int, age: float) -> void:
		var k := M.exp(-(age + 0.008) / 0.03)
		p.glow(MX + 4, MY, 26, F[4], 0.8 * k)
		p.glow(MX + 2, MY, 7, C.WHITE, 0.45 * k)
		p.glow(MX + 2, 0, 12, F[4], 0.16 * k)
	)
