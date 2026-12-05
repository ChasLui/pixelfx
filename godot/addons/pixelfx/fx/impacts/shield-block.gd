const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Shield block",
	desc = "A blow is caught on a half-dome of energy in front of the character: its diamond lattice flashes, a ripple runs over it, sparks glance off, then it blinks out cell by cell.",
	tags = ["impact", "block", "shield", "barrier", "energy", "ripple", "actor", "one-shot"],
	size = Vector2i(148, 104),
	origin = Vector2i(40, 88),
	duration = 1.1,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		seed = 12,
	},
}

const READY := { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }
const BRACE := { crouch = 4, lean = 2, fx = 13, fy = -28, bx = 6, by = -21, ffx = 9, fbx = -9 }

const ACT := {
	poses = [
		[-0.36, READY],
		[-0.1, BRACE],
		[0.0, { crouch = 6, lean = -2, fx = 10, fy = -26, bx = 6, by = -21, ffx = 9, fbx = -9, x = -3 }, "snap"],
		[0.18, { crouch = 5, lean = 0, fx = 13, fy = -28, bx = 6, by = -21, ffx = 9, fbx = -9, x = -4 }],
		[0.65, { crouch = 4, lean = 2, fx = 13, fy = -28, bx = 6, by = -21, ffx = 9, fbx = -9, x = -3 }],
		[1.1, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = 0 }],
	],
	hits = [{ t = 0.005, stop = 0.09, shake = 0.2, amp = 2 }],
	dust = [{ t = 0.01, x = -10, n = 6, dir = -1 }],
}

const CX := 3.0
const RX := 28.0
const RY := 44.0
const GRID := 3.4
const HIT_LON := 1.18
const HIT_LAT := 0.5
const GONE := 0.5

static func onDome(lon: float, lat: float) -> Array:
	return [CX + RX * M.cos(lat) * M.sin(lon), -RY * M.sin(lat)]

static func dome_theta(lon: float, lat: float) -> float:
	return M.acos(M.clamp(M.cos(lat) * M.cos(HIT_LAT) * M.cos(lon - HIT_LON) + M.sin(lat) * M.sin(HIT_LAT), -1.0, 1.0))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/shield-block.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var _c_i32 := PackedInt32Array()
	var S_: Array
	var R
	var ps
	var lights
	var hx: float
	var hy: float
	var sp: Array
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 8)
		_c_i32.resize(8)
		for ci in 8:
			_c_i32[ci] = int(C_[ci])
		S_ = C.fit(o.sparks, 4)
		R = RNG.Rng.new(o.seed)
		var floor := func(_x) -> float: return 0.0
		ps = SIM.Particles.new({ rng = R, ground = floor, sparks = S_ })
		lights = SIM.Lights.new()
		var hp: Array = SELF.onDome(SELF.HIT_LON, SELF.HIT_LAT)
		hx = hp[0]
		hy = hp[1]
		sp = LIB.spikes(R, 8, 0.2, { len = [5.0, 8.0], w = [1.4, 1.9], fwd = 1.2, back = 0.3 })
		lights.add(hx, hy, 40, S_[1], 0.7, 0.2)
		lights.add(hx, hy, 12, C.WHITE, 0.7, 0.06)
		var nA: float = M.atan2(-M.sin(SELF.HIT_LAT) / SELF.RY, (M.cos(SELF.HIT_LAT) * M.sin(SELF.HIT_LON)) / SELF.RX)
		for i in 14:
			var a: float = nA + R.range(-1.2, 0.9)
			var v: float = R.range(130, 300)
			ps.spawn(SIM.P.SPARK, hx + 1, hy, M.cos(a) * v, M.sin(a) * v - 30, R.range(0.15, 0.42), C.WHITE, 1, R.range(0.01, 0.04) if i > 10 else 0)

	func update(dt: float) -> void:
		t += dt
		if t > SELF.GONE and t < SELF.GONE + 0.38 and R.chance(0.5):
			var lon: float = R.range(0, PI / 2)
			var lat: float = R.range(0.05, 1.4)
			var p: Array = SELF.onDome(lon, lat)
			ps.spawn(SIM.P.STAR, p[0], p[1], R.range(-10, 10), -R.range(10, 40), R.range(0.2, 0.36), C_[6] if R.chance(0.5) else C_[5], R.range(0.6, 1.4))
		ps.update(dt)
		lights.update(dt)

	func dome(p, back: bool) -> void:
		var fade: float = 1 - M.smooth(SELF.GONE + 0.35, SELF.GONE + 0.55, t)
		if fade <= 0:
			return
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat_sd = p._get_nat()
			if nat_sd != null:
				var span: int = nat_sd.impacts_shield_dome(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _c_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if back else 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, fade, SELF.CX, SELF.RX, SELF.RY, SELF.GRID, SELF.HIT_LON, SELF.HIT_LAT, SELF.GONE]))
				if span >= 0:
					var ly0 := span & 65535
					var ly1 := span >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				return
		for y in range(-int(SELF.RY) - 1, 0):
			for x in range(int(SELF.CX), int(SELF.CX + SELF.RX) + 2):
				var u: float = (x + 0.5 - SELF.CX) / SELF.RX
				var v: float = -(y + 0.5) / SELF.RY
				var q: float = u * u + v * v
				if q > 1 or u < 0 or v < 0:
					continue
				var z: float = sqrt(1 - q) * (-1.0 if back else 1.0)
				var lon: float = M.atan2(u, z)
				var lat: float = M.asin(M.clamp(v))
				var a: float = (lon + lat) * SELF.GRID
				var b: float = (lon - lat) * SELF.GRID
				var fa: float = a - floor(a)
				var fb: float = b - floor(b)
				var cell: float = RNG.rand(floor(a), floor(b), 31)
				var line: bool = minf(minf(fa, 1 - fa), minf(fb, 1 - fb)) < 0.13
				var gone: float = SELF.GONE + cell * 0.35
				if t > gone:
					continue
				var d: float = SELF.dome_theta(lon, lat)
				var hit: float = 0.0
				for cfg in [[0.0, 1.0], [0.12, 0.55]]:
					var k: float = t - cfg[0]
					var front: float = k * 3.6
					if k < 0 or k > 0.55:
						continue
					if absf(d - front) < 0.2:
						hit = maxf(hit, cfg[1] * (1 - k / 0.55))
					elif d < front:
						hit = maxf(hit, 0.3 * cfg[1] * (1 - k / 0.55))
				var rim: float = 1 - absf(z)
				var flash: bool = t < 0.05
				var blink: bool = t > gone - 0.06
				var sheen: bool = absf(fposmod(lat * 0.8 - lon * 0.3 - t * 1.6, 1.0) - 0.5) < 0.05
				if back:
					if line:
						p.dot(x, y, C_[3], 0.5 * fade)
					continue
				if q > 0.9:
					p.dot(x, y, C.WHITE if flash or hit > 0.5 else C_[6], fade)
				elif line:
					p.dot(x, y, C.WHITE if flash or blink or hit > 0.5 else (C_[6] if hit > 0.2 or sheen else (C_[5] if rim > 0.7 else (C_[4] if rim > 0.35 else C_[3]))), fade)
				else:
					p.blend(x, y, C_[6] if flash or hit > 0.35 else C_[3], fade * minf(0.85, (0.35 if flash else 0.1 + 0.25 * rim * rim) + hit * 0.65))
				if ((x * 7 + y * 3) & 15) == 0:
					p.light(x, y, C_[4], 0.15 + 0.5 * hit)

	func draw_back(p, _tt: float, _o: Dictionary) -> void:
		dome(p, true)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		dome(p, false)
		var fade: float = 1 - M.smooth(SELF.GONE + 0.3, SELF.GONE + 0.55, t)
		if fade > 0:
			for x in range(int(SELF.CX), int(SELF.CX + SELF.RX) + 1):
				p.dot(x, 0, C.WHITE if t < 0.05 else C_[5], fade * (0.6 + 0.4 * ((x - SELF.CX) / SELF.RX)))
		if t < 0.03:
			LIB.star(p, hx, hy, sp, 1, 1, [S_[3], S_[0], S_[1], C.WHITE], 1, 2)
		elif t < 0.06:
			LIB.star(p, hx, hy, sp, 1.25, 0.55, [S_[3], S_[1], S_[2], S_[0]], 1, 2)
		ps.draw(p)
		p.glow(SELF.CX + SELF.RX * 0.5, -SELF.RY * 0.45, SELF.RY * 0.9, C_[4], 0.2 * (1 - M.smooth(SELF.GONE, SELF.GONE + 0.55, t)) + 0.35 * M.exp(-t / 0.08))
		lights.draw(p)
