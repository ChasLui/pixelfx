const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Summon rise",
	desc = "A rune circle burns into the floor, the ground bursts, and a horned brute heaves up out of it through dust and rubble, lit from below, until its eyes flare.",
	tags = ["spawn", "summon", "demon", "rise", "runes", "dust", "rubble", "ground", "one-shot"],
	size = Vector2i(176, 116),
	origin = Vector2i(88, 94),
	duration = 4.6,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1a0608", "#3d0c0c", "#7a1a10", "#c0381a", "#f06a1e", "#ffae3a", "#ffe08a", "#ffffff"],
		body = ["#060409", "#0e0913", "#170f1e", "#211628", "#2d2036"],
		horn = ["#0c080c", "#201820", "#352a32", "#4e3f48", "#6e5c64"],
		stone = ["#1a1424", "#2b2639", "#4a4263", "#6c6488", "#9a91b4"],
		seed = 9,
	},
}

const SOOT_HEX := "#2a1e2a"
const IGN := 0.5
const RUNES := 0.78
const BREAK := 1.05
const EYES := 2.3
const FADE := 3.4
const SY := 0.3
const R0 := 36.0
const R1 := 27.0

const PARTS := ["head", "horns", "arms", "shoulders", "chest", "waist", "legs", "tail"]

const GLYPHS := [
	[[[0, -2], [0, 2]], [[-1.5, -1], [1.5, 1]]],
	[[[-1.5, 2], [0, -2], [1.5, 2]], [[-0.8, 0.4], [0.8, 0.4]]],
	[[[-1.5, -2], [-1.5, 2], [1.5, 2]], [[0, -2], [1.5, -0.5]]],
	[[[0, -2], [0, 2]], [[0, -2], [1.6, -0.6], [0, 0.6]]],
	[[[-1.5, -2], [1.5, 2]], [[1.5, -2], [-1.5, 2]], [[-1.5, 0], [1.5, 0]]],
	[[[-1.4, -2], [1.4, -2], [-1.4, 2], [1.4, 2]]],
]

static var BEAST := {}

static func _static_init() -> void:
	BEAST = beast()

static func _put(parts: Array, cur: int, x: float, y: float, W: int, H: int) -> void:
	var xi: int = int(M.jround(x))
	var yi: int = int(M.jround(y))
	if xi >= 0 and yi >= 0 and xi < W and yi < H:
		var a: PackedByteArray = parts[cur]
		a[yi * W + xi] = 1
		parts[cur] = a

static func _ell(parts: Array, cur: int, cx: float, cy: float, rx: float, ry: float, W: int, H: int) -> void:
	for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
		for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
			var dx: float = (x + 0.5 - cx) / rx
			var dy: float = (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1:
				_put(parts, cur, x, y, W, H)

static func _stroke(parts: Array, cur: int, pts: Array, r0: float, r1: float, W: int, H: int) -> void:
	var L := []
	var total := 0.0
	for i in range(1, pts.size()):
		var d: float = sqrt(M.pow(pts[i][0] - pts[i - 1][0], 2.0) + M.pow(pts[i][1] - pts[i - 1][1], 2.0))
		L.append(d)
		total += d
	var acc := 0.0
	var i := 1
	while i < pts.size():
		var n: int = int(ceil(L[i - 1] * 3.0)) + 1
		for j in range(0, n + 1):
			var u: float = float(j) / n
			var r: float = r0 + (r1 - r0) * ((acc + L[i - 1] * u) / total)
			_ell(parts, cur, pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * u, pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * u, r, r, W, H)
		acc += L[i - 1]
		i += 1

static func _on(part: PackedByteArray, x: int, y: int, W: int, H: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H and part[y * W + x] > 0

static func _blur(src: PackedByteArray, W: int, H: int, N: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(N)
	var b := PackedFloat32Array()
	b.resize(N)
	for i in N:
		a[i] = src[i]
	for q in 2:
		for y in H:
			for x in W:
				var s := 0.0
				for d in range(-2, 3):
					if x + d >= 0 and x + d < W:
						s += a[y * W + x + d]
				b[y * W + x] = s / 5.0
		for y in H:
			for x in W:
				var s := 0.0
				for d in range(-2, 3):
					if y + d >= 0 and y + d < H:
						s += b[(y + d) * W + x]
				a[y * W + x] = s / 5.0
	return a

static func _blur_at(B: PackedFloat32Array, x: int, y: int, W: int, H: int) -> float:
	return B[y * W + x] if x >= 0 and y >= 0 and x < W and y < H else 0.0

static func beast() -> Dictionary:
	var W := 46
	var H := 46
	var N := W * H
	var C0 := 22.5
	var parts := []
	for k in 8:
		var p := PackedByteArray()
		p.resize(N)
		parts.append(p)
	for s in [-1, 1]:
		_stroke(parts, 1, [[C0 + s * 4, 11], [C0 + s * 8, 8], [C0 + s * 12, 6.5], [C0 + s * 15, 4], [C0 + s * 16, 1.5], [C0 + s * 15.2, 0]], 2.3, 0.45, W, H)
		_ell(parts, 3, C0 + s * 10, 16, 7, 5, W, H)
		_ell(parts, 3, C0 + s * 8.5, 19.5, 5.5, 4.2, W, H)
		_stroke(parts, 2, [[C0 + s * 14.5, 16.5], [C0 + s * 17.5, 22], [C0 + s * 18.5, 28]], 4, 3.2, W, H)
		_stroke(parts, 2, [[C0 + s * 18.5, 28], [C0 + s * 19, 33], [C0 + s * 19.2, 36.5]], 3.4, 2.8, W, H)
		_ell(parts, 2, C0 + s * 19.2, 37.8, 3, 2.3, W, H)
		_stroke(parts, 2, [[C0 + s * 17.2, 39], [C0 + s * 16.6, 41.8]], 0.9, 0.4, W, H)
		_stroke(parts, 2, [[C0 + s * 19.2, 39.5], [C0 + s * 19.3, 42.6]], 0.9, 0.4, W, H)
		_stroke(parts, 2, [[C0 + s * 21.2, 38.8], [C0 + s * 22, 41.4]], 0.9, 0.4, W, H)
		_stroke(parts, 6, [[C0 + s * 5.5, 31], [C0 + s * 8, 37], [C0 + s * 7.5, 42]], 4, 3, W, H)
		_ell(parts, 6, C0 + s * 8.5, 44.3, 4.2, 1.7, W, H)
	_stroke(parts, 7, [[C0, 30], [C0 + 0.5, 36], [C0 + 2.5, 41.5], [C0 + 7, 44.6], [C0 + 12.5, 44.2], [C0 + 14.5, 42.5]], 2.3, 0.6, W, H)
	_ell(parts, 4, C0, 22.5, 8.2, 7.5, W, H)
	_ell(parts, 5, C0, 29.5, 6.2, 4.5, W, H)
	_ell(parts, 0, C0, 12.5, 5.2, 4.6, W, H)
	_ell(parts, 0, C0, 16, 4.2, 2.8, W, H)
	var part := PackedByteArray()
	part.resize(N)
	for i in N:
		for k in 8:
			if parts[k][i] != 0:
				part[i] = k + 1
				break
	var amb := PackedFloat32Array()
	amb.resize(N)
	var down := PackedFloat32Array()
	down.resize(N)
	var rim := PackedFloat32Array()
	rim.resize(N)
	var crease := PackedByteArray()
	crease.resize(N)
	for k in 8:
		var B := _blur(parts[k], W, H, N)
		for y in H:
			for x in W:
				var i := y * W + x
				if part[i] != k + 1:
					continue
				var gx: float = _blur_at(B, x + 1, y, W, H) - _blur_at(B, x - 1, y, W, H)
				var gy: float = _blur_at(B, x, y + 1, W, H) - _blur_at(B, x, y - 1, W, H)
				var g: float = sqrt(gx * gx + gy * gy)
				if g == 0:
					g = 1e-6
				var ox: float = -gx / g
				var oy: float = -gy / g
				var e: float = M.clamp(g / 0.28)
				amb[i] = 0.42 + e * (0.4 * maxf(0.0, -oy) + 0.14 * maxf(0.0, -ox) - 0.3 * maxf(0.0, oy) - 0.08 * maxf(0.0, ox))
				down[i] = e * maxf(0.0, oy) * (0.3 if abs(x + 0.5 - C0) < 7 and y > 27 else 1.0)
				for dd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var j: int = (y + dd[1]) * W + x + dd[0]
					if _on(part, x + dd[0], y + dd[1], W, H) and part[j] > k + 1:
						crease[i] = 1
	for y in H:
		for x in W:
			if not _on(part, x, y, W, H):
				continue
			var k: float = 1.0 if not _on(part, x, y + 1, W, H) else (0.5 if not _on(part, x, y + 2, W, H) else 0.0)
			rim[y * W + x] = k * 0.3 if abs(x + 0.5 - C0) < 7 and y > 27 else k
	var outline := []
	for y in range(-1, H + 1):
		for x in range(-1, W + 1):
			if not _on(part, x, y, W, H) and (_on(part, x - 1, y, W, H) or _on(part, x + 1, y, W, H) or _on(part, x, y - 1, W, H) or _on(part, x, y + 1, W, H)):
				outline.append([x, y])
	var eyes := []
	var tusks := []
	for s in [-1, 1]:
		eyes.append([int(M.jround(C0 + s * 2.2 - 0.5)), 12])
		eyes.append([int(M.jround(C0 + s * 3.2 - 0.5)), 12])
		tusks.append([int(M.jround(C0 + s * 3.4 - 0.5)), 16])
		tusks.append([int(M.jround(C0 + s * 3.6 - 0.5)), 15])
	var glints := [[int(M.jround(C0 - 2.7 - 0.5)) - W / 2.0, 12 - H], [int(M.jround(C0 + 2.7 - 0.5)) - W / 2.0, 12 - H]]
	return { w = W, h = H, part = part, amb = amb, down = down, rim = rim, crease = crease, outline = outline, eyes = eyes, tusks = tusks, glints = glints }

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/summon-rise.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const IGN := 0.5
	const RUNES := 0.78
	const BREAK := 1.05
	const EYES := 2.3
	const FADE := 3.4
	const SY := 0.3
	const R0 := 36.0
	const R1 := 27.0

	var F: Array
	var SH: Array
	var HR: Array
	var ST: Array
	var DUST: int
	var SOOT: int
	var RUB: Array
	var R
	var ps
	var rocks
	var lights
	var runes := []
	var cracks := []
	var t := 0.0
	var done := {}

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		SH = C.fit(o.body, 5)
		HR = C.fit(o.horn, 5)
		ST = C.fit(o.stone, 5)
		DUST = C.mix(ST[2], C.hex("#7a6c78"), 0.45)
		SOOT = C.hex("#2a1e2a")
		RUB = [ST[0], ST[1], C.mix(ST[2], F[2], 0.3), C.mix(ST[3], F[4], 0.3), C.mix(ST[4], F[5], 0.35)]
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[6], F[5], F[4], F[3]] })
		rocks = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		for i in 12:
			runes.append({ a = (float(i) / 12.0) * M.TAU + 0.13, g = SELF.GLYPHS[(i * 5 + 2) % SELF.GLYPHS.size()] })
		for i in 7:
			var a: float = (float(i) / 7.0) * M.TAU + R.range(-0.25, 0.25)
			var r := 3.0
			var pts := [[0, 0]]
			var ln: float = R.range(R1 * 0.6, R1 * 1.05)
			while r < ln:
				r += R.range(2, 4)
				a += R.range(-0.3, 0.3)
				pts.append([M.cos(a) * r, M.sin(a) * r * SY])
			cracks.append(pts)

	func _rise(tt: float) -> float:
		if tt < BREAK:
			return 0.0
		var a: float = M.ease("outCubic", M.clamp((tt - BREAK) / 0.4)) * 0.56
		var sag: float = 0.04 * M.sin(PI * M.clamp((tt - BREAK - 0.42) / 0.3))
		var b: float = M.ease("outBack", M.clamp((tt - BREAK - 0.62) / 0.45), 1.4) * 0.44
		return a - sag + b

	func _heat(tt: float) -> float:
		return M.smooth(0, IGN, tt) * (1.0 - M.smooth(FADE, FADE + 0.8, tt)) * (1.0 - 0.25 * M.smooth(EYES + 0.2, EYES + 0.9, tt)) * (0.85 + 0.15 * M.noise(tt * 9.0, 3) + 0.5 * M.exp(-M.pow(tt - BREAK, 2.0) / 0.02) + 0.3 * M.exp(-M.pow(tt - EYES, 2.0) / 0.01))

	func _left(a: float, b: float) -> float:
		return maxf(0.05, minf(R.range(a, b), SELF.META.duration - 0.1 - t))

	func _once(k: String, at: float) -> bool:
		if done.get(k, false) or t < at:
			return false
		done[k] = true
		return true

	func _top_edge() -> Array:
		var off: float = SELF.BEAST.h * (1.0 - _rise(t))
		var pts := []
		for x in SELF.BEAST.w:
			for y in SELF.BEAST.h:
				if SELF.BEAST.part[y * SELF.BEAST.w + x] != 0:
					var ly: float = y - SELF.BEAST.h + off
					if ly < 0:
						pts.append([x - SELF.BEAST.w / 2.0, ly])
					break
		return pts

	func _gone(x: int, y: int, fade: float) -> bool:
		return fade > 0 and fade > 0.06 + 0.86 * (0.55 * (1.0 - float(y) / SELF.BEAST.h) + 0.45 * RNG.rand(x, y, 3))

	func update(dt: float) -> void:
		t += dt
		var h: float = _heat(t)
		if t < IGN:
			var ph: float = (t / IGN) * PI
			for s in [-1, 1]:
				var a: float = PI / 2.0 + s * ph
				var y: float = M.sin(a) * R0 * SY
				if R.chance(0.5):
					if y < -0.5:
						ps.spawn(SIM.P.SPARK, M.cos(a) * R0, y, R.range(-40, 40), -R.range(40, 130), R.range(0.2, 0.45))
					else:
						ps.spawn(SIM.P.EMBER, M.cos(a) * R0, y, R.range(-20, 20), -R.range(30, 70), R.range(0.3, 0.6), F[6], 1.4)
		if t > 0.2 and t < FADE + 0.6 and R.chance(0.2 * h):
			var a: float = R.range(0, M.TAU)
			var r: float = R.pick([R0, R1, R0])
			ps.spawn(SIM.P.EMBER, M.cos(a) * r, M.sin(a) * r * SY, R.range(-10, 10), -R.range(20, 50), _left(0.8, 1.6), F[5], R.range(1, 1.8))
		if t > 0.15 and R.chance(0.4 * minf(1.0, h)):
			var a: float = R.range(0, M.TAU)
			var r: float = R0 if R.chance(0.7) else R1
			var front: bool = true
			if t < IGN:
				front = abs(fmod(a - PI / 2.0 + PI * 3.0, M.TAU) - PI) < (t / IGN) * PI
			if front:
				ps.spawn(SIM.P.FIRE, M.cos(a) * r, M.sin(a) * r * SY - 0.5, R.range(-4, 4), -R.range(6, 16), R.range(0.18, 0.4), 0, R.range(0.8, 1.6) * minf(1.0, h), 0, SIM.PF.SMOKES if R.chance(0.25) else 0)
		if t > 0.3 and t < FADE + 0.4 and R.chance(0.05 * h):
			var a: float = R.range(0, M.TAU)
			ps.spawn(SIM.P.SMOKE, M.cos(a) * R0 * 0.9, M.sin(a) * R0 * SY - 1, R.range(-4, 4), -R.range(12, 24), _left(1.4, 2.2), 0, R.range(2.2, 3.4))
		if _once("ign", IGN):
			lights.add(0, -4, 60, F[4], 0.55, 0.5)
		if _once("runes", RUNES):
			lights.add(0, -4, 50, F[5], 0.5, 0.35)
		if t > RUNES and t < BREAK and R.chance(0.35):
			ps.spawn(SIM.P.GRIT, R.range(-R1, R1), -0.5, R.range(-20, 20), -R.range(40, 120), R.range(0.5, 0.9), R.pick([ST[2], ST[3], ST[4]]), 1)
		if t > RUNES and t < BREAK and R.chance(0.1):
			ps.spawn(SIM.P.DUST, R.range(-R1, R1), -1, R.range(-12, 12), -R.range(4, 12), R.range(0.4, 0.7), DUST, R.range(1.5, 2.5))
		if _once("break", BREAK):
			lights.add(0, -18, 64, F[4], 0.9, 0.6)
			lights.add(0, -8, 26, F[6], 0.8, 0.14)
			for i in 18:
				rocks.add({ kind = SIM.B.CHUNK, x = R.range(-14, 14), y = -2, vx = R.range(-75, 75), vy = -R.range(170, 320), g = 1, drag = 0.7, bounce = 0.32, life = R.range(1.6, 2.4), a = R.range(0, M.TAU), va = R.range(-14, 14), s = R.range(1.3, 3), ramp = RUB })
			for i in 60:
				var u: float = R.range(-1, 1)
				var a: float = -PI / 2.0 + u * 0.7
				var sp: float = R.range(80, 230) * (1.0 - 0.4 * abs(u))
				ps.spawn(SIM.P.GRIT, u * 10, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1, 1.8), R.pick([ST[2], ST[3], ST[3], ST[4]]), 2 if R.chance(0.4) else 1)
			for i in 12:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.SMOKE, s * R.range(2, 14), -R.range(1, 5), s * R.range(35, 100), -R.range(4, 24), R.range(1.2, 2), DUST, R.range(3.5, 6), R.range(0, 0.1), SIM.PF.BIG)
			for i in 4:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.SMOKE, s * R.range(10, 18), -R.range(2, 8), s * R.range(10, 30), -R.range(40, 90), R.range(1.4, 2.2), DUST, R.range(4, 6.5), R.range(0, 0.12), SIM.PF.BIG)
			for i in 24:
				var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
				var sp: float = R.range(150, 360)
				ps.spawn(SIM.P.SPARK, R.range(-6, 6), -2, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.65))
		var rv: float = _rise(t) - _rise(t - dt)
		if t > BREAK and t < BREAK + 1.2 and rv > 0:
			if R.chance(minf(0.9, rv * 140.0)):
				var e: Array = _top_edge()
				if e.size() > 0:
					var pt: Array = R.pick(e)
					ps.spawn(SIM.P.GRIT, pt[0], pt[1], R.range(-25, 25), -R.range(10, 60), R.range(0.8, 1.4), R.pick([ST[2], ST[3], ST[4]]), 2 if R.chance(0.3) else 1)
			if R.chance(minf(0.8, rv * 70.0)):
				var s: int = R.sign_r()
				ps.spawn(SIM.P.SMOKE, s * R.range(10, 22), -R.range(1, 4), s * R.range(30, 80), -R.range(2, 12), R.range(1, 1.8), DUST, R.range(3, 5.5), 0, SIM.PF.BIG)
		if _once("heave2", BREAK + 0.64):
			lights.add(0, -10, 56, F[4], 0.6, 0.4)
			for i in 8:
				rocks.add({ kind = SIM.B.CHUNK, x = R.sign_r() * R.range(10, 22), y = -2, vx = R.sign_r() * R.range(25, 70), vy = -R.range(90, 180), g = 1, drag = 0.7, bounce = 0.3, life = R.range(1.2, 1.8), a = R.range(0, M.TAU), va = R.range(-12, 12), s = R.range(1.2, 2.4), ramp = RUB })
		if _once("eyes", EYES):
			for gl in SELF.BEAST.glints:
				lights.add(gl[0], gl[1], 14, F[6], 0.7, 0.3)
				for i in 5:
					ps.spawn(SIM.P.SPARK, gl[0], gl[1], R.range(-90, 90), R.range(-90, 20), R.range(0.15, 0.35))
			for i in 10:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.DUST, s * R.range(8, 20), -1, s * R.range(30, 80), -R.range(3, 10), R.range(0.4, 0.8), DUST, R.range(1.5, 3))
		if t > FADE + 0.05 and t < FADE + 0.75 and R.chance(0.45):
			var x: int = R.int_r(4, SELF.BEAST.w - 5)
			var y: int = R.int_r(2, SELF.BEAST.h - 4)
			if SELF.BEAST.part[y * SELF.BEAST.w + x] != 0:
				var lx: float = x - SELF.BEAST.w / 2.0
				var ly: float = y - SELF.BEAST.h
				ps.spawn(SIM.P.SMOKE, lx, ly, R.range(-6, 6), -R.range(10, 26), _left(0.9, 1.5), SOOT, R.range(2, 3.4))
				if R.chance(0.3):
					ps.spawn(SIM.P.EMBER, lx, ly, R.range(-10, 10), -R.range(15, 40), _left(0.6, 1.2), F[4], 1)
		rocks.update(dt)
		for b in rocks.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 2:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(6, 30), -R.range(2, 12), R.range(0.3, 0.6), DUST, R.range(1.2, 2.4))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var h: float = _heat(t)
		if h <= 0.01:
			return
		p.glow(0, -2, 52, F[4], 0.28 * h)
		p.glow(0, -22, 72, F[4], 0.1 * h)
		p.glow(0, -1, 22, F[5], 0.2 * h)
		var ck: float = M.smooth(RUNES, BREAK, t) * (1.0 - M.smooth(FADE, FADE + 0.7, t))
		if ck > 0:
			for pts in cracks:
				for i in range(1, pts.size()):
					var u: float = float(i) / pts.size()
					if u > ck * 1.1:
						break
					var cool: float = M.smooth(BREAK + 0.1, BREAK + 1.1, t)
					var ci: int = int(M.jround(6 - u * 2 - cool * 2.6))
					p.line(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], F[clampi(ci, 2, 6)], 1)
		var n := 220
		var prog: float = M.clamp(t / IGN) * PI
		for j in n:
			var a: float = (float(j) / n) * M.TAU
			var d: float = abs(fmod(a - PI / 2.0 + PI * 3.0, M.TAU) - PI)
			if d > prog:
				continue
			var fresh: bool = prog - d < 0.25 and t < IGN + 0.1
			var f: float = M.noise(a * 6.0 + t * 5.0, 4) * 0.5 + 0.5
			var k: float = h * (0.7 + 0.5 * f)
			var ca: float = M.cos(a)
			var sa: float = M.sin(a)
			p.dot(ca * R0, sa * R0 * SY, C.WHITE if fresh else (F[6] if k > 0.95 else (F[5] if k > 0.6 else (F[4] if k > 0.35 else F[3]))))
			p.dot(ca * (R0 + 2.2), sa * (R0 + 2.2) * SY, F[4] if k > 0.8 else F[3], 0.9)
			if t > RUNES - 0.15:
				p.dot(ca * R1, sa * R1 * SY, F[5] if k > 0.9 else (F[4] if k > 0.5 else F[3]), M.smooth(RUNES - 0.15, RUNES + 0.05, t))
			if j % 11 == 0:
				p.glow(ca * R0, sa * R0 * SY, 9, F[4], 0.22 * k)
		var rk: float = M.smooth(RUNES - 0.1, RUNES + 0.15, t)
		if rk > 0:
			for r in runes:
				var k: float = h * rk * (0.75 + 0.35 * M.noise(t * 4.0 + r.a * 5.0, 8))
				var mid: float = (R0 + R1) / 2.0 + 0.5
				var ta := [-M.sin(r.a), M.cos(r.a)]
				var na := [M.cos(r.a), M.sin(r.a)]
				for stroke in r.g:
					for i in range(1, stroke.size()):
						var u0: float = stroke[i - 1][0]
						var v0: float = stroke[i - 1][1]
						var u1: float = stroke[i][0]
						var v1: float = stroke[i][1]
						var x0: float = na[0] * mid + ta[0] * u0 * 1.1 + na[0] * v0
						var y0: float = (na[1] * mid + ta[1] * u0 * 1.1 + na[1] * v0) * SY
						var x1: float = na[0] * mid + ta[0] * u1 * 1.1 + na[0] * v1
						var y1: float = (na[1] * mid + ta[1] * u1 * 1.1 + na[1] * v1) * SY
						p.line(x0, y0, x1, y1, F[6] if k > 0.9 else (F[5] if k > 0.55 else F[4]), minf(1.0, k * 1.5))
		var hole: float = M.smooth(BREAK - 0.05, BREAK + 0.15, t) * (1.0 - M.smooth(BREAK + 0.95, BREAK + 1.5, t))
		if hole > 0:
			var hw: float = 15 * hole
			p.shade(-hw - 1, -1, hw + 1, 4, func(x: float, y: float, out) -> void:
				var d: float = sqrt(M.pow(x / hw, 2.0) + M.pow((y - 0.5) / 3.2, 2.0))
				if d > 1:
					return
				out.c = F[4] if d > 0.86 else (F[1] if d > 0.62 else F[0]))
			p.glow(0, 0, 24, F[5], 0.3 * hole * h)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var r: float = _rise(t)
		var off: float = SELF.BEAST.h * (1.0 - r)
		var h: float = _heat(t)
		var fade: float = M.smooth(FADE + 0.1, FADE + 0.8, t)
		if r > 0:
			var W: int = SELF.BEAST.w
			var H: int = SELF.BEAST.h
			var x0: float = -W / 2.0
			var oy: float = off - H
			var kk: float = minf(1.0, h)
			for pt in SELF.BEAST.outline:
				if pt[1] + oy < 0 and not _gone(pt[0], mini(H - 1, maxi(0, pt[1])), fade):
					p.px(x0 + pt[0], pt[1] + oy, SH[0])
			for y in H:
				var ly: float = y + oy
				if ly >= 0:
					break
				var up_rim: float = M.exp(ly / 17.0) * kk
				var up_plane: float = M.exp(ly / 19.0) * kk
				for x in W:
					var i := y * W + x
					var pt2: int = SELF.BEAST.part[i]
					if pt2 == 0 or _gone(x, y, fade):
						continue
					var ramp: Array = HR if pt2 == 2 else SH
					var a: float = SELF.BEAST.amb[i]
					var si: int = 0 if SELF.BEAST.crease[i] != 0 else (4 if a > 0.74 else (3 if a > 0.56 else (2 if a > 0.36 else 1)))
					if pt2 == 2 and si > 0:
						si = mini(4, si + (2 if y < 3 else 1))
					var lr: float = SELF.BEAST.rim[i] * up_rim
					var lp: float = SELF.BEAST.down[i] * up_plane * 0.6
					var col: int = ramp[si]
					if lr > 0.7:
						col = F[5]
					elif lr > 0.48:
						col = F[4]
					elif lr > 0.3 or lp > 0.42:
						col = F[3]
					elif lr > 0.17 or lp > 0.26:
						col = C.mix(F[2], ramp[si], 0.3)
					elif lr > 0.08 or lp > 0.12:
						col = C.mix(ramp[si], F[1], 0.6)
					p.px(x0 + x, ly, col)
			for tk in SELF.BEAST.tusks:
				if tk[1] + oy < 0 and not _gone(tk[0], tk[1], fade):
					p.px(x0 + tk[0], tk[1] + oy, C.mix(HR[4], F[4], 0.35 * kk))
			for ey in SELF.BEAST.eyes:
				if ey[1] + oy < 0 and not _gone(ey[0], ey[1], fade):
					p.px(x0 + ey[0], ey[1] + oy, (C.WHITE if t < EYES + 0.1 else F[6]) if t > EYES - 0.05 else (F[2] if t > BREAK + 0.5 else SH[0]))
			if t > EYES - 0.05:
				var ke: float = (1.0 - M.smooth(FADE + 0.6, FADE + 1.0, t)) * (0.85 + 0.15 * M.sin(t * 13.0))
				for gl in SELF.BEAST.glints:
					var ex: float = gl[0]
					var ey2: float = gl[1] + off
					if ey2 >= 0:
						continue
					p.glow(ex + 0.5, ey2, 6, F[5], 0.5 * ke)
					var g: float = (t - EYES) / 0.3
					if g > 0 and g < 1:
						var L: float = 9.0 * M.pow(1.0 - g, 1.5)
						p.line(ex - L, ey2, ex + L, ey2, func(u: float, _v: float) -> int: return C.WHITE if abs(u - 0.5) < 0.18 else (F[6] if abs(u - 0.5) < 0.35 else F[5]))
						if g < 0.4:
							p.line(ex, ey2 - 2.0 * (1.0 - g), ex, ey2 + 2.0 * (1.0 - g), F[6])
					elif fade > 0.6 and ke > 0.05:
						p.px(ex, ey2, F[6])
			p.glow(0, -6, 30, F[4], 0.25 * h * r)
		rocks.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
