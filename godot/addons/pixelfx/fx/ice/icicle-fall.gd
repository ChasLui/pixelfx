const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

const META := {
	name = "Icicle fall",
	desc = "An icicle drips and trembles, snaps off its frosted root, drops, stabs the floor and bursts into skidding shards, splinters and rolling frost.",
	tags = ["ice", "icicle", "fall", "trap", "shatter", "one-shot"],
	size = Vector2i(152, 120),
	origin = Vector2i(76, 100),
	duration = 2.6,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		seed = 4,
	},
}

const ROOT := -80.0
const LEN := 36.0
const W := 12.0
const DRIP := 0.16
const TREMBLE := 0.3
const SNAP := 0.6
const FREE := 0.64
const FALL_T := 0.304395
const IMPACT := FREE + FALL_T

static func icicle(p, col: Array, x: float, top: float, length: float, w: float, opts := {}) -> void:
	var hw := func(u: float) -> float:
		return (w / 2.0) * M.pow(1.0 - u, 0.75) * (1.0 + 0.14 * M.sin(u * 13.0 + 0.5)) * (1.15 if u < 0.08 else 1.0) + 0.3
	var tilt: float = opts.get("tilt") if opts.get("tilt") != null else 0.0
	var cut: float = opts.get("cut") if opts.get("cut") != null else 0.0
	var white := bool(opts.get("white", false))
	var glint: float = opts.get("glint") if opts.get("glint") != null else -1.0
	p.shade(x - w / 2.0 - 4.0, top - 1.0, x + w / 2.0 + 4.0 + absf(tilt) * length, top + length + 1.0, func(px: float, py: float, out) -> void:
		var u := (py - top) / length
		var cx := x + tilt * length * u + 0.7 * M.sin(u * 6.0 + 1.0)
		var s := px - cx
		if u < cut or u > 1.0:
			return
		var h: float = hw.call(u)
		if absf(s) > h + 1.0:
			return
		if absf(s) > h:
			out.c = col[1]
			return
		if white:
			out.c = C.WHITE
			return
		var q := s / h
		var ring := M.sin(u * 13.0 + 0.5) > 0.7
		var c: int
		if u > 0.88:
			c = C.WHITE
		elif q < -0.72:
			c = col[6]
		elif q < -0.2:
			c = col[7] if ring else col[5]
		elif q < 0.18:
			c = col[7] if u < 0.72 else col[6]
		elif q > 0.8:
			c = col[2]
		elif absf(q - 0.45) < 0.1 and u > 0.15 and u < 0.6:
			c = col[5]
		elif q < 0.6:
			c = col[4]
		else:
			c = col[3]
		if glint >= 0.0 and q < 0.25 and absf(u - glint) < 0.06:
			c = C.WHITE
		out.c = c)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ice/icicle-fall.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

	const ROOT := -80.0
	const LEN := 36.0
	const W := 12.0
	const DRIP := 0.16
	const TREMBLE := 0.3
	const SNAP := 0.6
	const FREE := 0.64
	const IMPACT := FREE + SELF.FALL_T

	var col: Array
	var R
	var ps
	var bits
	var lights
	var panes
	var rime := []
	var t := 0.0
	var snapped := false
	var landed := false
	var dripped := false

	func _init(o: Dictionary) -> void:
		col = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [col[7], col[6], col[5], col[4]], haze = col[5] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		panes = LIB.Panes.new({ ground = func(_x: float) -> float: return 0.0, onLand = _on_land, onCrumble = _on_crumble })
		for x in range(-18, 19):
			var h := RNG.rand(x, o.seed, 2)
			var d := absf(x) / 18.0
			rime.append({
				x = x,
				h = 1 + int(MATH.jround((0.6 + h * 1.8) * (1.0 - d * 0.7))),
				stub = 2 + int(MATH.jround(RNG.rand(x, 5) * 5.0 * (1.0 - d * 0.5))) if h < 0.3 and absi(x) > 7 else 0,
			})

	func _on_land(q: Dictionary, x: float, y: float, v: float) -> void:
		if v < 100.0:
			return
		ps.spawn(SIM.P.VAPOUR, x, y - 1.0, R.range(-15.0, 15.0), -R.range(2.0, 8.0), R.range(0.4, 0.6), col[6], R.range(1.4, 2.2))
		_splinter(x, y, q.vx, 2)

	func _on_crumble(q: Dictionary) -> void:
		_splinter(q.x, 0.0, q.vx, 3)

	func _splinter(x: float, y: float, vx: float, n: int) -> void:
		for i in n:
			bits.add({ kind = SIM.B.SHARD, x = x + R.range(-2.0, 2.0), y = y - 1.0, vx = vx * 0.5 + R.range(-45.0, 45.0), vy = -R.range(30.0, 100.0), g = 0.8, drag = 0.6, bounce = 0.35, life = R.range(0.4, 0.75), a = R.range(0.0, MATH.TAU), va = R.range(-18.0, 18.0), s = R.range(1.2, 2.4), c = col[R.int_r(4, 7)] })

	func top() -> float:
		return ROOT + (0.0 if t < FREE else 0.5 * SIM.GRAVITY * M.pow(t - FREE, 2.0))

	func update(dt: float) -> void:
		t += dt
		if not dripped and t >= DRIP:
			dripped = true
			bits.add({ kind = SIM.B.DRIP, x = 0.5, y = ROOT + LEN + 1.0, vy = 20.0, g = 0.9, life = 1.2, c = col[6] })
		if t > TREMBLE and t < SNAP and R.chance(0.25):
			ps.spawn(SIM.P.FLAKE, R.range(-6.0, 6.0), ROOT + R.range(0.0, 3.0), R.range(-8.0, 8.0), R.range(5.0, 20.0), R.range(0.6, 1.1), CL.WHITE if R.chance(0.5) else col[6], R.range(0.5, 1.1))
		if not snapped and t >= SNAP:
			snapped = true
			lights.add(0.0, ROOT + 4.0, 24.0, CL.WHITE, 0.6, 0.1)
			lights.add(0.0, ROOT + 4.0, 32.0, col[5], 0.4, 0.3)
			for i in 7:
				var a: float = R.range(0.0, MATH.TAU)
				var sp: float = R.range(30.0, 110.0)
				bits.add({ kind = SIM.B.SHARD, x = R.range(-4.0, 4.0), y = ROOT + 2.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp - 20.0, g = 0.8, drag = 0.8, bounce = 0.3, life = R.range(0.5, 0.9), a = R.range(0.0, MATH.TAU), va = R.range(-20.0, 20.0), s = R.range(1.0, 2.0), c = col[R.int_r(5, 7)] })
			for i in 3:
				ps.spawn(SIM.P.VAPOUR, R.range(-5.0, 5.0), ROOT + 2.0, R.range(-25.0, 25.0), R.range(-5.0, 5.0), R.range(0.4, 0.7), col[6], R.range(1.6, 2.6))
			for i in 5:
				ps.spawn(SIM.P.FLAKE, R.range(-6.0, 6.0), ROOT + 2.0, R.range(-30.0, 30.0), R.range(-20.0, 20.0), R.range(0.6, 1.2), CL.WHITE if R.chance(0.5) else col[6], R.range(0.5, 1.3))
		if t > FREE and t < IMPACT and R.chance(0.5):
			var tp := top()
			ps.spawn(SIM.P.MOTE, R.range(-3.0, 3.0), tp + R.range(0.0, LEN * 0.6), R.range(-10.0, 10.0), R.range(-40.0, -10.0), R.range(0.2, 0.35), col[6] if R.chance(0.5) else col[5], 0.6)
		if not landed and t >= IMPACT:
			landed = true
			var tp := -LEN
			lights.add(0.0, -16.0, 46.0, CL.WHITE, 0.85, 0.12)
			lights.add(0.0, -16.0, 58.0, col[4], 0.5, 0.5)
			var parts := [[[-W / 2.0, tp], [W / 2.0, tp], [0.5, 0.0]]]
			for v in [0.3, 0.58, 0.8]:
				var next := []
				for poly in parts:
					next.append_array(LIB.split_poly(poly, 0.0, tp + LEN * v + R.range(-2.0, 2.0), R.range(-0.4, 0.4)))
				parts = next
			var next2 := []
			for poly in parts:
				var cc := LIB.centroid(poly)
				if cc.area > 22.0:
					next2.append_array(LIB.split_poly(poly, cc.x, cc.y, PI / 2.0 + R.range(-0.5, 0.5)))
				else:
					next2.append(poly)
			parts = next2
			for part in parts:
				var m := LIB.centroid(part)
				var side := -1.0 if m.x < 0.5 else 1.0
				var low: float = MATH.clamp(-m.y / LEN)
				var pts := []
				for pt in part:
					pts.append([pt[0] - m.x, pt[1] - m.y])
				panes.add({
					pts = pts, x = m.x, y = m.y, vx = side * R.range(30.0, 110.0) + R.range(-15.0, 15.0),
					vy = -R.range(70.0, 200.0) * (0.4 + low), a = 0.0, va = R.range(-12.0, 12.0),
					f = R.range(-0.7, 0.7), vf = R.range(-8.0, 8.0), lit = 0.75, g = 0.9, drag = 0.6,
					bounce = 0.35, solid = true, ridge = PI / 2.0, brittle = 2, crumble = R.range(0.15, 0.45),
					life = R.range(1.0, 1.4),
				})
			for i in 52:
				var a: float = -PI / 2.0 + R.range(-1.25, 1.25)
				var sp: float = R.range(60.0, 230.0)
				bits.add({ kind = SIM.B.CHUNK if R.chance(0.15) else SIM.B.SHARD, x = R.range(-3.0, 3.0), y = -R.range(1.0, 10.0), vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 0.85, drag = 0.6, bounce = 0.32, life = R.range(0.6, 1.2), a = R.range(0.0, MATH.TAU), va = R.range(-22.0, 22.0), s = R.range(1.2, 3.0), c = col[R.int_r(4, 7)], ramp = [col[1], col[3], col[4], col[6], col[7]] })
			for i in 10:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.VAPOUR, s * R.range(0.0, 8.0), -R.range(1.0, 6.0), s * R.range(25.0, 90.0), -R.range(2.0, 14.0), R.range(0.6, 1.1), col[6], R.range(2.2, 3.8))
			for i in 12:
				ps.spawn(SIM.P.FLAKE, R.range(-6.0, 6.0), -R.range(2.0, 16.0), R.range(-70.0, 70.0), -R.range(30.0, 110.0), R.range(1.0, 1.5), CL.WHITE if R.chance(0.6) else col[6], R.range(0.5, 1.5))
			for i in 6:
				ps.spawn(SIM.P.STAR, R.range(-24.0, 24.0), -R.range(4.0, 34.0), R.range(-10.0, 10.0), -R.range(4.0, 14.0), R.range(0.4, 0.8), CL.WHITE if R.chance(0.5) else col[6], R.range(1.0, 2.2))
		if landed and t < IMPACT + 0.9 and R.chance(0.08) and bits.list.size() > 0:
			var b: Dictionary = R.pick(bits.list)
			ps.spawn(SIM.P.STAR, b.x, b.y - 1.0, 0.0, -3.0, R.range(0.2, 0.4), CL.WHITE if R.chance(0.5) else col[6], R.range(0.6, 1.4))
		ps.update(dt)
		bits.update(dt)
		panes.update(dt)
		lights.update(dt)
		LIB.end_by(t, SELF.META.duration, [ps, bits, panes])

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		if t > TREMBLE and t < IMPACT + 0.05:
			var k: float = MATH.seg(t, TREMBLE, FREE) * 0.35 if t < FREE else 0.35 + 0.65 * MATH.seg(t, FREE, IMPACT)
			var rx := 3.0 + 7.0 * k
			for x in range(int(floor(-rx)), int(rx) + 1):
				var f := 1.0 - M.pow(x / rx, 2.0)
				p.blend(x + 0.5, 0.0, col[0], 0.7 * k * f)
				if absf(x) < rx * 0.7:
					p.blend(x + 0.5, 1.0, col[0], 0.45 * k * f)
		if t >= IMPACT:
			var g := MATH.ease("outCubic", MATH.seg(t, IMPACT, IMPACT + 0.25))
			var out := 1.0 - MATH.smooth(IMPACT + 0.8, IMPACT + 1.5, t)
			for x in range(-26, 27):
				var d := absf(x + 0.5) / 26.0
				var h := RNG.rand(x, 23)
				var a := out * MATH.clamp((g * 1.15 - d) / 0.15)
				if a <= 0.0:
					continue
				p.dot(x, 0.0, CL.WHITE if (h < 0.35 or d > g - 0.12) else col[6], a)
				if h < 0.4:
					var n1 := int(MATH.jround((1.0 + RNG.rand(x, 3) * 2.5) * (1.0 - d)))
					for j in range(1, n1 + 1):
						p.dot(x + sign(x) * (1 if j > 1 else 0), -j, CL.WHITE if j > 1 else col[5], a)
				var n2 := int(MATH.jround((2.0 + RNG.rand(x, 7) * 3.0) * (1.0 - d * 0.6)))
				for j in range(1, n2 + 1):
					p.dot(x, j, col[5] if j < 2 else col[4], a * (1.1 - j / 6.0))
			var k2 := MATH.seg(t, IMPACT, IMPACT + 0.35)
			if k2 < 1.0:
				SIM.band(p, 0.0, 0.5, 6.0 + 34.0 * MATH.ease("outCubic", k2), 0.18, maxf(1.0, 4.0 * (1.0 - k2)), 1.1 - k2, [col[3], col[4], col[5], col[6]], func(a: float) -> bool: return M.sin(a) < 0.0)
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		var ra := 1.0 - MATH.smooth(SELF.META.duration - 0.7, SELF.META.duration - 0.2, t)
		for r in rime:
			for j in range(r.h + 1):
				p.dot(r.x, ROOT - 1.0 - j, CL.WHITE if j == r.h else (col[6] if j == r.h - 1 else (col[3] if j == 0 else col[5])), ra)
			for j in range(r.stub):
				p.dot(r.x, ROOT + j, CL.WHITE if j == r.stub - 1 else (col[5] if j == 0 else col[4]), ra)
			if r.stub > 4:
				p.dot(r.x + 1, ROOT, col[3], ra)
		if snapped:
			for x in range(int(-W / 2.0 + 1), int(W / 2.0)):
				var L := 1 + int(MATH.jround(RNG.rand(x, 77) * 2.5))
				for j in range(L):
					p.dot(x, ROOT + j, (CL.WHITE if t < SNAP + 0.15 else col[6]) if j == L - 1 else (col[5] if x < 0 else col[3]), ra)
		p.glow(0.0, ROOT, 18.0, col[4], 0.3 * ra)
		if t >= IMPACT:
			var k := MATH.seg(t, IMPACT, IMPACT + 0.35)
			if k < 1.0:
				SIM.band(p, 0.0, 0.5, 6.0 + 34.0 * MATH.ease("outCubic", k), 0.18, maxf(1.0, 4.0 * (1.0 - k)), 1.1 - k, [col[3], col[4], col[5], col[6]], func(a: float) -> bool: return M.sin(a) >= 0.0, k < 0.15)
			if t < IMPACT + 0.22:
				SIM.sparkle(p, 0.5, -3.0, 10.0 * MATH.ease("outBack", minf(1.0, (t - IMPACT) / 0.05)) * (1.0 - (t - IMPACT) / 0.22), col[6], col[4], 0.7)
		if t < IMPACT:
			var tp := top()
			var jx := 0.0
			if t > TREMBLE and t < SNAP:
				jx = float(((int(floor(t * 36.0)) % 2) * 1) * int(MATH.jround(MATH.seg(t, TREMBLE, SNAP) * 1.4 + 0.4)))
			var falling := t >= FREE
			var sp := SIM.GRAVITY * (t - FREE) if falling else 0.0
			if falling:
				for lane in [[-3.0, 0.7], [0.5, 1.0], [4.0, 0.6]]:
					var L: float = minf(30.0, sp * 0.07) * lane[1]
					if L > 2.0:
						p.line(lane[0], tp - L, lane[0], tp + 3.0, func(u: float, _q: float) -> int: return col[6] if u > 0.75 else (col[4] if u > 0.4 else col[3]))
			var gl := (t - 0.04) / 0.3
			SELF.icicle(p, col, jx + 0.5, tp, LEN, W, { white = t >= IMPACT - 0.025 or (t >= SNAP and t < SNAP + 0.03), glint = gl if gl >= 0.0 and gl <= 1.0 else -1.0 })
			if snapped and t < SNAP + 0.12:
				p.line(-W / 2.0 - 1.0, ROOT + 1.0, W / 2.0 + 1.0, ROOT + 1.0, CL.WHITE)
			p.glow(0.5, tp + LEN * 0.5, 20.0, col[4], 0.28)
			if t < DRIP:
				var s := MATH.seg(t, 0.0, DRIP)
				p.dot(0.5, ROOT + LEN + 1.0, col[6], s)
				if s > 0.6:
					p.px(0.5, ROOT + LEN + 2.0, CL.WHITE)
		panes.draw(p, col)
		bits.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
