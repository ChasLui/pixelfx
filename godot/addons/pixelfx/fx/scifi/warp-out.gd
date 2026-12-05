const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Warp out",
	desc = "The hero's outline flickers on, they flash white and break into light from the head down, streaming up a beam that lifts off the floor and pinches shut.",
	tags = ["scifi", "teleport", "warp", "beam", "despawn", "leave", "one-shot"],
	size = Vector2i(128, 168),
	origin = Vector2i(64, 128),
	duration = 2.6,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#0b1030", "#152a63", "#1d4f9e", "#2582d2", "#36b9ee", "#8ae8ff", "#d4fbff", "#ffffff"], seed = 4 },
}

const SET := { turn = 1.0, crouch = 3, fx = -9, fy = -15, bx = 10, by = -15, ffx = -3, fbx = 4 }
const RAISED := { turn = 1.0, crouch = 0, fx = -11, fy = -29, bx = 12, by = -29, ffx = -3, fbx = 4 }

const ACT := {
	onBody = true,
	follow = 0,
	poses = [
		[-0.3, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.1, SET],
		[0.42, RAISED, "snap"],
		[2.6, RAISED],
	],
}

const FLASH := 0.42
const BREAK0 := 0.5
const BREAK1 := 1.1
const LIFT := 1.3
const GONE := 1.62
const TOP := -128.0

static func actor_alpha(t: float, _o: Dictionary) -> float:
	return 1.0 if t < FLASH else 0.0

static func on_mask(A: Dictionary, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < A.w and y < A.h and A.mask.data[y * A.w + x] != 0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/scifi/warp-out.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

	var PAL: Array
	var _pal_p: PackedInt32Array
	var _bf := PackedFloat64Array()
	var _bi := PackedInt32Array()
	var A: Dictionary
	var SEED
	var R
	var ps
	var lights
	var bits: Array = []
	var edge: Array = []
	var t := 0.0
	var flashed := false
	var lifted := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		_pal_p = PackedInt32Array(PAL)
		A = o.actor
		SEED = o.seed
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]] })
		lights = SIM.Lights.new()
		for my in range(-1, A.h + 1):
			for mx in range(-1, A.w + 1):
				if SELF.on_mask(A, mx, my):
					var x: int = A.x + mx
					var y: int = A.y + my
					var tr: float = SELF.BREAK0 + (my / float(A.h)) * (SELF.BREAK1 - SELF.BREAK0 - 0.12) + R.range(0, 0.12)
					var rim: bool = not SELF.on_mask(A, mx - 1, my) or not SELF.on_mask(A, mx + 1, my) or not SELF.on_mask(A, mx, my - 1) or not SELF.on_mask(A, mx, my + 1)
					var c0: int = A.pixels[my * A.w + mx]
					bits.append({ x = x, y = y, x0 = x, y0 = y, vx = 0.0, vy = 0.0, tr = tr, c = (c0 if c0 != 0 else PAL[3]), free = false, j = R.next(), rim = rim })
				elif SELF.on_mask(A, mx - 1, my) or SELF.on_mask(A, mx + 1, my) or SELF.on_mask(A, mx, my - 1) or SELF.on_mask(A, mx, my + 1):
					edge.append([A.x + mx, A.y + my])

	func _width() -> float:
		if t < SELF.BREAK0:
			return 0.0
		if t < SELF.LIFT:
			return 2.0 + 7.0 * M.ease("outCubic", M.clamp((t - SELF.BREAK0) / 0.35))
		return M.lerp(9.0, 0.6, M.ease("inCubic", M.clamp((t - SELF.LIFT) / (SELF.GONE - SELF.LIFT))))

	func _foot() -> float:
		if t < SELF.LIFT:
			return 0.0
		return M.lerp(0.0, SELF.TOP, M.ease("inQuad", M.clamp((t - SELF.LIFT) / (SELF.GONE - SELF.LIFT))))

	func update(dt: float) -> void:
		t += dt
		if t < SELF.FLASH - 0.05 and R.chance(0.7):
			var a: float = R.range(0, M.TAU)
			var dist: float = R.range(26, 48)
			var T: float = R.range(0.16, 0.26)
			var v: float = (dist * 3.0) / (M.exp(3.0 * T) - 1.0)
			var cy := -19.0
			ps.spawn(SIM.P.STREAK, M.cos(a) * dist, cy + M.sin(a) * dist * 0.8, -M.cos(a) * v, -M.sin(a) * v * 0.8, T, PAL[6] if R.chance(0.5) else PAL[5])
		if t >= SELF.FLASH and not flashed:
			flashed = true
			lights.add(0, -20, 80, PAL[4], 0.9, 0.5)
			lights.add(0, -20, 30, C.WHITE, 0.8, 0.12)
			for i in 14:
				ps.spawn(SIM.P.STAR, R.range(-14, 14), -R.range(2, 40), R.range(-20, 20), -R.range(10, 40), R.range(0.3, 0.6), C.WHITE if R.chance(0.5) else PAL[6], R.range(0.8, 1.8))
		var i := bits.size() - 1
		while i >= 0:
			var b: Dictionary = bits[i]
			if t >= b.tr:
				if not b.free:
					b.free = true
					var ox: float = b.x + 0.5
					var oy: float = b.y + 19.0
					b.vx = ox * R.range(1.5, 4.0) + R.range(-10, 10)
					b.vy = oy * R.range(0.5, 1.5) - R.range(10, 40)
				b.vy -= 560.0 * dt
				b.vx += (-(b.x + 0.5) * 14.0 - b.vx * 3.0) * dt
				b.x += b.vx * dt
				b.y += b.vy * dt
				if b.y < SELF.TOP + 2.0:
					bits.remove_at(i)
			i -= 1
		if t >= SELF.LIFT and not lifted:
			lifted = true
			lights.add(0, -2, 40, PAL[4], 0.7, 0.3)
			for i2 in 22:
				var a: float = -PI / 2.0 + R.range(-1.4, 1.4)
				var sp: float = R.range(80, 220)
				ps.spawn(SIM.P.SPARK, R.range(-3, 3), -1, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.55))
			for i3 in 16:
				ps.spawn(SIM.P.STAR, R.range(-10, 10), -R.range(4, 70), R.range(-6, 6), -R.range(10, 30), R.range(0.5, 0.95), C.WHITE if R.chance(0.4) else PAL[6], R.range(0.6, 1.6), R.range(0, 0.3))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o: Dictionary) -> void:
		var k: float = M.clamp(t / SELF.FLASH)
		var fade: float = 1.0 - M.smooth(SELF.LIFT, SELF.LIFT + 0.6, t)
		if fade > 0.0:
			SIM.band(p, 0, 0, M.lerp(30.0, 14.0, M.ease("outCubic", k)), 0.16, 1.5, (0.4 + 0.6 * k) * fade, [PAL[3], PAL[4], PAL[5], PAL[6]], func(g: float) -> bool: return M.sin(g) < 0.0)
		var w: float = _width()
		var f: float = _foot()
		if w > 0.3 and t < SELF.GONE:
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				var sp: int = p._get_nat().khss_scifi_warp_out(p.C, p.L, p._lx0, p._lx1, _pal_p, PackedFloat64Array([0.0]), PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, w, f, t, SELF.TOP, SELF.LIFT]))
				if sp >= 0:
					var ly0 := sp & 0xFFFF
					var ly1 := sp >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
			else:
				var y := int(floor(SELF.TOP))
				while y < f:
					if y >= f and t >= SELF.LIFT:
						break
					for x in range(int(floor(-w)) - 1, int(ceil(w)) + 1):
						var q: float = absf(x + 0.5) / w
						if q > 1.0 + 1.0 / w:
							continue
						if w < 2.2:
							p.px(x, y, C.WHITE if q < 0.7 else PAL[6])
						elif q > 1.0:
							p.dot(x, y, PAL[4], 0.5)
						elif q > 1.0 - 1.2 / w:
							p.px(x, y, PAL[6])
						else:
							p.blend(x + 0.5, y + 0.5, PAL[5], 0.12 + 0.25 * q * q)
					if (y & 7) == 0:
						p.glow(0, y, minf(w * 2.5 + 6.0, y - SELF.TOP + 2.0), PAL[4], 0.28)
					y += 1
		ps.draw(p, "back")

	func draw(p, _t: float, _o: Dictionary) -> void:
		var k: float = M.clamp(t / SELF.FLASH)
		var fade: float = 1.0 - M.smooth(SELF.LIFT, SELF.LIFT + 0.6, t)
		if fade > 0.0:
			SIM.band(p, 0, 0, M.lerp(30.0, 14.0, M.ease("outCubic", k)), 0.16, 1.5, (0.4 + 0.6 * k) * fade, [PAL[3], PAL[5], PAL[6], C.WHITE], func(g: float) -> bool: return M.sin(g) >= 0.0)
		if t < SELF.FLASH:
			var fr := int(floor(t * 24.0))
			for e in edge:
				var x: float = e[0]
				var y: float = e[1]
				if RNG.rand(x, y, fr) < 0.25 + 0.7 * k:
					p.px(x, y, C.WHITE if k > 0.7 and RNG.rand(x, y, fr, 1) < 0.5 else PAL[5])
			p.glow(0, -20, 26, PAL[4], 0.4 * k)
		if not bits.is_empty() and not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			var nb := bits.size()
			_bf.resize(nb * 7)
			_bi.resize(nb * 3)
			for bi_i in nb:
				var b: Dictionary = bits[bi_i]
				var fo := bi_i * 7
				_bf[fo] = float(b.x)
				_bf[fo + 1] = float(b.y)
				_bf[fo + 2] = float(b.vx)
				_bf[fo + 3] = float(b.vy)
				_bf[fo + 4] = float(b.tr)
				_bf[fo + 5] = float(b.y0)
				_bf[fo + 6] = float(b.j)
				var io := bi_i * 3
				_bi[io] = int(b.c)
				_bi[io + 1] = 1 if b.free else 0
				_bi[io + 2] = 1 if b.rim else 0
			p._get_nat().khss_scifi_warp_out(p.C, p.L, p._lx0, p._lx1, _pal_p, _bf, _bi, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, nb]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, SELF.FLASH, SELF.TOP]))
		else:
			for b in bits:
				if b.free or t < SELF.FLASH:
					continue
				var a: float = t - SELF.FLASH
				var scan: bool = LIB.jmod(b.y + floor(t * 40.0), 4.0) == 0.0
				var c: int = C.WHITE if a < 0.07 else (PAL[6] if a < 0.16 else (PAL[6] if b.rim else C.mix(b.c, PAL[6] if scan else PAL[5], 0.6 if scan else 0.45)))
				p.px(b.x, b.y, C.WHITE if b.tr - t < 0.06 else c)
			for b in bits:
				if not b.free:
					continue
				var sp: float = absf(b.vy)
				var L: float = minf(8.0, sp * 0.02)
				var u: float = M.clamp((b.y - SELF.TOP) / (b.y0 - SELF.TOP))
				var head: int = C.WHITE if u > 0.75 else (PAL[6] if u > 0.4 else PAL[5])
				if L >= 1.0 and b.j < 0.33:
					p.line(b.x, b.y, b.x - b.vx * 0.01, b.y + L, func(s: float, _v: float) -> int: return head if s < 0.25 else (PAL[5] if s < 0.6 else PAL[3]))
				elif b.j < 0.75 or u > 0.6:
					p.px(b.x, b.y, C.WHITE if b.j > 0.9 else head)
		if t >= SELF.FLASH and t < SELF.FLASH + 0.12:
			SIM.sparkle(p, 0, -20, 10.0 * (1.0 - (t - SELF.FLASH) / 0.12), PAL[6], PAL[5], 0.6)
		ps.draw(p, "front")
		lights.draw(p)
