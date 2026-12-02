const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Soul rise",
	desc = "The body's outline flares and dims, then a pale glowing copy of it lifts out, stretching as its legs melt into a rippling wisp, shedding motes until it thins into light.",
	tags = ["spawn", "death", "soul", "ghost", "spirit", "rise", "light", "one-shot"],
	size = Vector2i(96, 140),
	origin = Vector2i(48, 126),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#101a33", "#1f3563", "#35609e", "#5c96d4", "#94c8f0", "#d2f0ff", "#ffffff"],
		height = 50,
		seed = 27,
	},
}

static var SHADOW: int = C.hex("#0c0f1e")

const ACT := {
	onBody = true,
	follow = 0,
	poses = [
		[-0.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.3, { turn = 1, crouch = 2, hy = -1, fx = -10, fy = -24, bx = 11, by = -24, ffx = -3, fbx = 4 }],
		[0.7, { turn = 0.7, crouch = 4, lean = 3, hy = 1, fx = 2, fy = -14, bx = 8, by = -14, ffx = 4, fbx = -3 }],
		[1.1, { crouch = 8, lean = 6, hy = 2, fx = 7, fy = -9, bx = 11, by = -9, ffx = 9, fbx = -8 }],
		[2.7, { crouch = 8, lean = 6, hy = 2, fx = 7, fy = -9, bx = 11, by = -9, ffx = 9, fbx = -8 }],
		[3.2, { crouch = 7, lean = 6, hy = 2, fx = 7, fy = -9, bx = 11, by = -9, ffx = 9, fbx = -8 }],
	],
	dust = [{ t = 1.1, x = 0, n = 5 }],
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/soul-rise.gd")
	const LIB = preload("res://addons/pixelfx/fx/spawn/_lib.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const LEAVE := 0.35
	const TOP := 2.05
	const GONE := 2.55

	var F: Array
	var R
	var ps
	var lights
	var body
	var rim: Array
	var W := 0
	var Hh := 0
	var waist := 0
	var tone := []
	var tone_at: PackedInt32Array
	var t := 0.0
	var HEIGHT := 50.0
	var left := false

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 7)
		HEIGHT = o.height
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, F[5], F[4], F[3]] })
		lights = SIM.Lights.new()
		body = LIB.body_of(o.actor, F)
		rim = LIB.rim_of(body)
		W = body.w
		Hh = body.h
		waist = int(M.jround(Hh * 0.6))
		tone_at = PackedInt32Array()
		tone_at.resize(W * Hh)
		tone_at.fill(-1)
		for i in body.list.size():
			var b: Dictionary = body.list[i]
			var ti: int = 6 if b.edge else 3 + mini(2, int(floor(C.luma(b.c) * 3.6)))
			tone.append(ti)
			tone_at[b.my * W + b.mx] = ti

	func _lift() -> float:
		return HEIGHT * M.ease("inOutSine", M.clamp((t - LEAVE) / (TOP - LEAVE)))

	func _stretch() -> float:
		return 1.0 + 0.22 * M.ease("inOutSine", M.clamp((t - LEAVE) / (TOP - LEAVE)))

	func _sway(row: float) -> float:
		return M.sin(t * 3.0 - row * 0.12) * 2.2 * M.smooth(LEAVE, LEAVE + 0.5, t)

	func _melt() -> float:
		return M.smooth(LEAVE + 0.1, LEAVE + 0.9, t)

	func _thin() -> float:
		return M.smooth(TOP - 0.25, GONE, t)

	func _ring(p, near: bool) -> void:
		var k: float = (t - LEAVE) / 0.5
		if k > 0 and k < 1:
			SIM.band(p, 0, 0, 6 + 26 * M.ease("outCubic", k), 0.18, maxf(1.0, 3 * (1 - k)), 1.15 - k, F, func(g: float) -> bool: return (M.sin(g) >= 0) == near, k < 0.12)

	func update(dt: float) -> void:
		t += dt
		if not left and t >= LEAVE:
			left = true
			lights.add(0, -20, 50, F[4], 0.85, 0.55)
			lights.add(0, -20, 24, C.WHITE, 0.8, 0.12)
			for i in 10:
				var c: Dictionary = R.pick(rim)
				ps.spawn(SIM.P.STAR, c.x, c.y, R.range(-20, 20), -R.range(20, 60), R.range(0.4, 0.8), R.pick([C.WHITE, F[5]]), R.range(0.8, 1.8))
		if t > LEAVE and t < GONE:
			var s: float = _stretch()
			var y0: float = body.y * s - _lift()
			var th: float = _thin()
			var n := 3 if th > 0 else 1
			for q in n:
				if not R.chance(0.9 if th > 0 else 0.5):
					continue
				var c: Dictionary = R.pick(rim)
				var row: int = c.my
				if float(row) / Hh < 1.0 - th * 1.1 - 0.05 and th > 0:
					continue
				var x: float = c.x * (1.0 - 0.12 * (s - 1.0) * 4.0) + _sway(row)
				var y: float = y0 + c.my * s
				var life: float = minf(minf(R.range(0.5, 1.1), SELF.META.duration - 0.1 - t), (y + 120.0) / 60.0)
				if life > 0.1:
					ps.spawn(SIM.P.MOTE if R.chance(0.7) else SIM.P.STAR, x, y, R.range(-12, 12), -R.range(25, 60), life, R.pick([C.WHITE, F[5], F[5], F[4]]), R.range(0.5, 1))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k: float = M.smooth(0, LEAVE, t) * (1.0 - M.smooth(LEAVE + 0.4, TOP, t))
		if k > 0:
			p.glow(0, -1, 26, F[4], 0.3 * k)
		_ring(p, false)

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < LEAVE + 0.3:
			var k: float = t / LEAVE if t < LEAVE else 1.0 - (t - LEAVE) / 0.3
			for c in rim:
				if RNG.rand(c.mx, c.my, floori(t * 30.0)) < 0.25 + 0.7 * k:
					p.px(c.x, c.y, C.WHITE if k > 0.7 else F[5])
			p.glow(0, -19, 26, F[4], 0.45 * k)
		var dim: float = M.smooth(LEAVE, LEAVE + 0.6, t) * (1.0 - M.smooth(GONE, SELF.META.duration - 0.1, t))
		if dim > 0:
			for b in body.list:
				p.blend(b.x, b.y, SELF.SHADOW, 0.45 * dim)
		_ring(p, true)
		if t < LEAVE or t > GONE + 0.1:
			ps.draw(p)
			lights.draw(p)
			return
		var s: float = _stretch()
		var L: float = _lift()
		var m: float = _melt()
		var th: float = _thin()
		var top: float = body.y * s - L
		var sx: float = 1.0 - 0.12 * (s - 1.0) * 4.0
		var tail: int = int(M.jround(10.0 * m))
		var y1: float = top + (Hh + tail) * s
		var fade_in: float = M.clamp((t - LEAVE) / 0.15)
		for y in range(int(floor(top)), int(ceil(y1)) + 1):
			var my: int = int(floor((y + 0.5 - top) / s))
			if my < 0:
				continue
			var k: float = float(my - waist + 1) / (Hh - waist + tail) if my >= waist else 0.0
			var narrow: float = 1.0 - k * m * 0.95
			if narrow <= 0.05:
				continue
			var cx: float = _sway(my) + M.sin(my * 0.7 - t * 8.0) * 2.0 * k * m
			var a: float = ((1.0 - k * 0.45) if my >= waist else 1.0) * fade_in
			for x in range(int(floor(cx - W / 2.0 - 4.0)), int(ceil(cx + W / 2.0 + 4.0)) + 1):
				var mx: int = int(floor((x + 0.5 - cx) / (sx * narrow) - body.x))
				if th > 0 and float(my) / (Hh + tail) > 1.0 - th * 1.25 + 0.25 * RNG.rand(mx, my, 5) - 0.1:
					continue
				var ti: int
				if my < Hh:
					if mx < 0 or mx >= W:
						continue
					ti = tone_at[my * W + mx]
					if ti < 0:
						continue
				else:
					var w: float = (1.0 - float(my - Hh) / maxi(1, tail)) * 3.2 * m
					var d: float = abs(x + 0.5 - cx)
					if d > w:
						continue
					ti = 5 if d > w - 1.0 else 4
				if t < LEAVE + 0.07:
					p.px(x, y, F[5] if ti >= 6 else C.WHITE)
				elif ti >= 5:
					p.dot(x, y, C.WHITE if ti >= 6 else F[5], minf(1.0, a * 1.3))
				else:
					p.blend(x, y, F[ti], a * 0.7)
		var cy: float = top + Hh * s * 0.45
		p.glow(_sway(10), cy, 30, F[4], 0.42 * fade_in * (1.0 - th))
		p.glow(_sway(10), cy - 6, 14, F[5], 0.3 * fade_in * (1.0 - th))
		ps.draw(p)
		lights.draw(p)
