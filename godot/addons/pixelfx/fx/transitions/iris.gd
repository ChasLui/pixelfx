const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const CLOSE := 0.62
const SNAP := 0.9
const SHUT := 0.99
const POP := 1.2
const OPEN := 1.75
const RS := 24.0
const RW := 5.0
const GLO := 16.0

const META := {
	name = "Iris",
	desc = "A lit iris closes onto a warm spotlight where dust drifts, holds as its rim twinkles, snaps shut into a glint, then pops open from a flash with a white-hot rim throwing sparks.",
	tags = ["transition", "screen", "iris", "circle", "spotlight", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.2,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		focus = [160, 100],
		palette = ["#1c140c", "#3b2a18", "#6e5233", "#a8875a", "#d9bd8a", "#f3e2bd", "#fff7e8", "#ffffff"],
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/transitions/iris.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

	var PAL: Array
	var _pal_i32 := PackedInt32Array()
	var ink: int
	var R
	var ps
	var lights
	var fx: float
	var fy: float
	var r0: float
	var t := 0.0
	var shut := false
	var popped := false
	var prev_r: float
	var end: float = SELF.META.duration - 0.05

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		_pal_i32.resize(8)
		for pi_i in 8:
			_pal_i32[pi_i] = int(PAL[pi_i])
		ink = C.hex(o.color)
		R = RNG.Rng.new(o.seed)
		var focus: Array = o.focus
		fx = focus[0]
		fy = focus[1]
		var best := 0.0
		for c in [[0, 0], [LIB.W, 0], [0, LIB.H], [LIB.W, LIB.H]]:
			best = maxf(best, sqrt((c[0] - fx) * (c[0] - fx) + (c[1] - fy) * (c[1] - fy)))
		r0 = best + SELF.RW + 2.0
		ps = SIM.Particles.new({ rng = R, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]] })
		lights = SIM.Lights.new()
		prev_r = r0

	func radius(tt: float) -> float:
		if tt < SELF.CLOSE:
			return SELF.RS + (r0 - SELF.RS) * (1.0 - M.ease("inOutCubic", tt / SELF.CLOSE))
		if tt < SELF.SNAP:
			return SELF.RS + M.sin((tt - SELF.CLOSE) * 22.0) * 0.8 * (1.0 - (tt - SELF.CLOSE) / (SELF.SNAP - SELF.CLOSE))
		if tt < SELF.SHUT:
			return SELF.RS * (1.0 - M.ease("inCubic", (tt - SELF.SNAP) / (SELF.SHUT - SELF.SNAP)))
		if tt < SELF.POP:
			return 0.0
		return r0 * M.ease("outQuart", M.clamp((tt - SELF.POP) / (SELF.OPEN - SELF.POP)))

	func update(dt: float) -> void:
		t += dt
		var r := radius(t)
		if t > SELF.CLOSE - 0.25 and t < SELF.SNAP and R.chance(0.25):
			var a: float = R.range(0.0, M.TAU)
			var d: float = sqrt(R.next()) * r * 0.9
			ps.spawn(SIM.P.EMBER, fx + M.cos(a) * d, fy + M.sin(a) * d, R.range(-6.0, 6.0), -R.range(4.0, 14.0), R.range(0.4, 0.8), 0, 1.0)
		if t > SELF.CLOSE - 0.1 and t < SELF.SNAP and R.chance(0.3):
			var a: float = R.range(0.0, M.TAU)
			var life: float = R.range(0.2, 0.4)
			var col: int = C.WHITE if R.chance(0.5) else PAL[6]
			var sz: float = R.range(1.0, 2.4)
			ps.spawn(SIM.P.STAR, fx + M.cos(a) * (r + 1.0), fy + M.sin(a) * (r + 1.0), 0, 0, life, col, sz)
		if not shut and t >= SELF.SHUT:
			shut = true
			lights.add(fx, fy, 50, PAL[5], 0.7, 0.3)
		if not popped and t >= SELF.POP:
			popped = true
			lights.add(fx, fy, 140, PAL[5], 0.7, 0.45)
			lights.add(fx, fy, 50, C.WHITE, 0.9, 0.12)
			for i in 40:
				var a: float = R.range(0.0, M.TAU)
				var v: float = R.range(150.0, 420.0)
				ps.spawn(SIM.P.SPARK, fx + M.cos(a) * 3.0, fy + M.sin(a) * 3.0, M.cos(a) * v, M.sin(a) * v, R.range(0.2, 0.5))
		if t > SELF.POP and t < SELF.OPEN - 0.1:
			var vr: float = (r - prev_r) / dt
			for k in 2:
				if not R.chance(0.6):
					continue
				var a: float = R.range(0.0, M.TAU)
				var x: float = fx + M.cos(a) * r
				var y: float = fy + M.sin(a) * r
				if x < 0.0 or y < 0.0 or x >= LIB.W or y >= LIB.H:
					continue
				var vx: float = M.cos(a) * vr * 0.35
				var vy: float = M.sin(a) * vr * 0.35
				var life: float = minf(R.range(0.2, 0.45), end - t)
				var col: int = PAL[6] if R.chance(0.5) else PAL[5]
				ps.spawn(SIM.P.MOTE, x, y, vx, vy, life, col, 0.7)
		prev_r = r
		ps.update(dt)
		lights.update(dt)

	func draw(p0, tt: float, o: Dictionary) -> void:
		var p = LIB.clip_to(p0)
		var r := radius(t)
		var hot: float
		if t >= SELF.POP:
			hot = 1.0 - M.smooth(SELF.POP, SELF.OPEN, t)
		elif t < SELF.SNAP:
			hot = 0.45 + 0.25 * M.smooth(SELF.CLOSE - 0.2, SELF.CLOSE, t)
		else:
			hot = 0.7
		var rw: float = SELF.RW + (3.0 * hot if t >= SELF.POP else 0.0)
		if t < SELF.OPEN + 0.05 and not (t >= SELF.SHUT and t < SELF.POP and r <= 0.0):
			var nat_ir = p0._get_nat() if (not p0._clipped and p0.sn == 0.0 and p0.cs == 1.0) else null
			if nat_ir != null:
				var sp_ir: int = nat_ir.transitions_iris(p0.C, p0.L, p0.frame.light_x0, p0.frame.light_x1, _pal_i32, PackedInt32Array([p0.w, p0.h, p0.ox, p0.oy, ink, C.WHITE]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, p0.fade * p0.lightK, fx, fy, r, rw, hot, SELF.GLO]))
				if sp_ir >= 0:
					var ly0 := sp_ir & 65535
					var ly1 := sp_ir >> 16
					if ly0 < p0.frame.light_y0:
						p0.frame.light_y0 = ly0
					if ly1 > p0.frame.light_y1:
						p0.frame.light_y1 = ly1
					p0.frame.has_light = true
			else:
				for y in LIB.H:
					var dy: float = y + 0.5 - fy
					var xo: float = sqrt(maxf(0.0, (r + rw) * (r + rw) - dy * dy))
					if xo <= 0.0:
						LIB.rect(p0, 0, y, LIB.W, 1, ink)
						continue
					var a0: int = clampi(int(floor(fx - xo)), 0, LIB.W)
					var b1: int = clampi(int(ceil(fx + xo)), 0, LIB.W)
					if a0 > 0:
						LIB.rect(p0, 0, y, a0, 1, ink)
					if b1 < LIB.W:
						LIB.rect(p0, b1, y, LIB.W - b1, 1, ink)
					var g: float = sqrt(maxf(0.0, (r - SELF.GLO) * (r - SELF.GLO) - dy * dy)) if r > SELF.GLO else 0.0
					for x in range(a0, b1):
						var dx: float = x + 0.5 - fx
						if absf(dx) < g:
							continue
						var d: float = sqrt(dx * dx + dy * dy) - r
						if d >= 0.0:
							var q: float = d / rw
							var lit: float = 0.5 - 0.5 * (dx * 0.7 + dy * 0.7) / (r + d + 0.01)
							var h: float = hot * (0.55 + 0.6 * lit)
							var col: int
							if q >= 1.0:
								col = ink
							elif q < 0.2:
								col = C.WHITE if h > 0.5 else (PAL[6] if h > 0.3 else PAL[5])
							elif q < 0.4:
								col = PAL[6] if h > 0.38 else PAL[5]
							elif q < 0.65:
								col = PAL[5] if h > 0.3 else PAL[4]
							elif q < 0.85:
								col = PAL[3]
							else:
								col = PAL[2]
							p0.px(x, y, col)
							if q < 0.5:
								p0.light(x, y, PAL[5], 0.45 * h * (1.0 - q * 2.0))
						elif d > -SELF.GLO:
							p0.light(x, y, PAL[5], (0.18 + 0.3 * hot) * M.pow(1.0 + d / SELF.GLO, 2.0))
		elif t >= SELF.SHUT and t < SELF.POP:
			LIB.rect(p0, 0, 0, LIB.W, LIB.H, ink)
		if r > 0.0 and r < 80.0 and t < SELF.SHUT:
			var k: float = 1.0 - r / 80.0
			p.glow(fx, fy, r * 1.15 + 6.0, PAL[5], 0.18 + 0.32 * k)
			p.glow(fx, fy, r * 0.6 + 3.0, PAL[6], 0.25 * k)
		if t > 0.08 and t < SELF.SNAP:
			var a: float = -2.4 + ((t - 0.08) / (SELF.SNAP - 0.08)) * M.TAU
			var gx: float = fx + M.cos(a) * (r + 1.0)
			var gy: float = fy + M.sin(a) * (r + 1.0)
			if gx > 2.0 and gy > 2.0 and gx < LIB.W - 2 and gy < LIB.H - 2:
				LIB.glint(p, gx, gy, 7.0 + 3.0 * M.sin(t * 9.0), t * 3.0, PAL[6], PAL[5], 0.9)
		var s: float = t - SELF.SHUT
		if s > -0.06 and s < 0.22:
			LIB.glint(p, fx, fy, 14.0 * (1.0 - absf(s + 0.01) / 0.23), s * 4.0, PAL[6], PAL[5])
		var u: float = t - SELF.POP
		if u >= 0.0 and u < 0.18:
			LIB.glint(p, fx, fy, 20.0 * (1.0 - u / 0.18), 0.4 - u * 3.0, PAL[6], PAL[5])
			p.glow(fx, fy, 60, C.WHITE, 0.6 * (1.0 - u / 0.18))
		ps.draw(p)
		lights.draw(p)
