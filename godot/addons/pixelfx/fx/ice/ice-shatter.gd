const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

const META := {
	name = "Ice shatter",
	desc = "A block of ice takes a hit from the left: it jolts, cracks race over its faces, it flashes white and bursts into chunks that tumble, bounce and skid off in a roll of ice dust.",
	tags = ["ice", "shatter", "break", "destroy", "impact", "directional", "one-shot"],
	size = Vector2i(224, 112),
	origin = Vector2i(68, 90),
	duration = 2.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		seed = 6,
	},
}

const HIT := 0.26
const CRACK2 := 0.4
const SHIVER := 0.54
const FLASH := 0.62
const BURST := 0.68

const FRONT := [[-16.0, 0.0], [-16.0, -28.0], [12.0, -28.0], [12.0, 0.0]]
const TOP := [[-16.0, -28.0], [-8.0, -34.0], [20.0, -34.0], [12.0, -28.0]]
const SIDE := [[12.0, 0.0], [12.0, -28.0], [20.0, -34.0], [20.0, -6.0]]
const SIL := [[-16.0, 0.0], [-16.0, -28.0], [-8.0, -34.0], [20.0, -34.0], [20.0, -6.0], [12.0, 0.0]]
const HIT_AT := [-16.0, -15.0]
const PLANE := [[-16.0, -21.0], [-5.0, -28.0], [3.0, -13.0], [-16.0, -9.0]]
const SHADE := [[5.0, -28.0], [12.0, -28.0], [12.0, -10.0]]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ice/ice-shatter.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

	const HIT := 0.26
	const CRACK2 := 0.4
	const SHIVER := 0.54
	const FLASH := 0.62
	const BURST := 0.68

	const FRONT := [[-16.0, 0.0], [-16.0, -28.0], [12.0, -28.0], [12.0, 0.0]]
	const TOP := [[-16.0, -28.0], [-8.0, -34.0], [20.0, -34.0], [12.0, -28.0]]
	const SIDE := [[12.0, 0.0], [12.0, -28.0], [20.0, -34.0], [20.0, -6.0]]
	const SIL := [[-16.0, 0.0], [-16.0, -28.0], [-8.0, -34.0], [20.0, -34.0], [20.0, -6.0], [12.0, 0.0]]
	const HIT_AT := [-16.0, -15.0]
	const PLANE := [[-16.0, -21.0], [-5.0, -28.0], [3.0, -13.0], [-16.0, -9.0]]
	const SHADE := [[5.0, -28.0], [12.0, -28.0], [12.0, -10.0]]

	var col: Array
	var R
	var ps
	var bits
	var lights
	var panes
	var scuffs := []
	var veins := []
	var bubbles := []
	var inside: Callable
	var cracks: Array
	var cracks2: Array
	var t := 0.0
	var struck := false
	var burst := false
	var wave2 := false
	var white := false

	func _init(o: Dictionary) -> void:
		col = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [col[7], col[6], col[5], col[4]], haze = col[5] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		panes = LIB.Panes.new({ ground = func(_x: float) -> float: return 0.0, onLand = _on_land, onSkid = _on_skid, onCrumble = _on_crumble })
		for k in 3:
			var x: float = R.range(-12.0, 8.0)
			var y: float = R.range(-24.0, -6.0)
			var a: float = R.range(0.0, MATH.TAU)
			for i in 9:
				a += R.range(-0.6, 0.6)
				x += M.cos(a) * 1.5
				y += M.sin(a) * 1.2
				if x < -14.0 or x > 10.0 or y < -26.0 or y > -2.0:
					break
				veins.append([int(floor(x)), int(floor(y))])
		for k in 5:
			bubbles.append([R.int_r(-12, 8), R.int_r(-23, -4), 1 if R.chance(0.4) else 0])
		inside = func(x: float, y: float) -> bool: return LIB.in_poly(SIL, x, y)
		cracks = LIB.fractures(R, inside, HIT_AT[0] + 1.0, HIT_AT[1], 4, { len = 8.0, a0 = -0.9, spread = 1.9 })
		cracks2 = LIB.fractures(R, inside, HIT_AT[0] + 1.0, HIT_AT[1], 6, { len = 18.0, a0 = -1.3, spread = 2.7, fork = 0.16 })

	func _splinter(x: float, y: float, vx: float, n: int) -> void:
		for i in n:
			bits.add({ kind = SIM.B.SHARD, x = x + R.range(-2.0, 2.0), y = y - 1.0, vx = vx * 0.6 + R.range(-35.0, 45.0), vy = -R.range(30.0, 100.0), g = 0.8, drag = 0.6, bounce = 0.35, life = R.range(0.4, 0.8), a = R.range(0.0, MATH.TAU), va = R.range(-18.0, 18.0), s = R.range(1.2, 2.4), c = col[R.int_r(4, 7)] })

	func _on_land(q: Dictionary, x: float, y: float, v: float) -> void:
		if v < 100.0:
			return
		ps.spawn(SIM.P.VAPOUR, x, y - 1.0, q.vx * 0.3 + R.range(-15.0, 15.0), -R.range(2.0, 10.0), R.range(0.4, 0.7), col[6], R.range(1.6, 2.8))
		_splinter(x, y, q.vx, 2)
		if R.chance(0.3):
			ps.spawn(SIM.P.STAR, x, y - 3.0, 0.0, -5.0, R.range(0.2, 0.4), CL.WHITE, R.range(0.8, 1.6))

	func _on_skid(q: Dictionary, x: float, _y: float) -> void:
		if R.chance(0.5):
			scuffs.append({ x = int(MATH.jround(x + R.range(-1.0, 1.0))), t = 0.0 })

	func _on_crumble(q: Dictionary) -> void:
		_splinter(q.x, 0.0, q.vx, 3)
		ps.spawn(SIM.P.VAPOUR, q.x, -1.0, R.range(-10.0, 14.0), -R.range(2.0, 6.0), R.range(0.4, 0.7), col[6], R.range(1.2, 2.0))

	func _jolt() -> int:
		if t >= HIT and t < HIT + 0.05:
			return 2
		if t >= HIT + 0.05 and t < HIT + 0.12:
			return 1
		if t >= SHIVER and t < FLASH:
			return 1 if int(floor(t * 40.0)) % 2 else 0
		return 0

	func _shift(pts: Array, jx: float) -> Array:
		var out := []
		for pt in pts:
			out.append([pt[0] + jx, pt[1]])
		return out

	func _draw_block(p) -> void:
		if t >= BURST:
			return
		var jx := float(_jolt())
		var wh := t >= FLASH
		var sweep := -40.0 + 70.0 * MATH.seg(t, 0.04, 0.3)
		p.poly(_shift([[-17.0, 1.0], [-17.0, -28.5], [-8.3, -35.2], [21.0, -35.2], [21.0, -5.6], [12.5, 1.0]], jx), col[0])
		if wh:
			p.poly(_shift(SIL, jx), CL.WHITE)
			return
		p.poly(_shift(FRONT, jx), func(x: float, y: float) -> int:
			var lx: float = x - jx
			var d: float = lx + y * 0.8
			if absf(d - sweep) < 1.3 and y < -6.0:
				return CL.WHITE
			if y < -9.0 and (absf(d + 21.0) < 1.1 or absf(d + 16.5) < 0.6):
				return col[6]
			if ((absf(lx + 7.5) < 0.5 and y < -6.0) or (absf(y + 5.5) < 0.5 and lx > -8.0)) and int(floor(lx) + floor(y)) % 2 == 0:
				return col[5]
			if LIB.in_poly(PLANE, lx, y):
				return col[6] if y < -25.5 else col[5]
			if LIB.in_poly(SHADE, lx, y):
				return col[3]
			return col[5] if y < -25.5 else (col[4] if y < -8.0 else (col[3] if y < -2.5 else col[2])))
		p.poly(_shift(TOP, jx), func(x: float, y: float) -> int:
			if y > -29.5:
				return col[7]
			if y < -32.5:
				return col[5]
			return col[7] if RNG.rand(int(floor(x)), int(floor(y)), 3) < 0.08 else col[6])
		p.poly(_shift(SIDE, jx), func(x: float, y: float) -> int:
			var lx: float = x - jx
			if lx < 13.5:
				return col[3]
			if absf(lx - 16.5) < 0.6 and y < -8.0:
				return col[3]
			return col[1] if y > (lx - 12.0) * -0.75 - 3.0 else col[2])
		for vb in veins:
			p.px(vb[0] + jx, vb[1], col[5])
		for bb in bubbles:
			p.px(bb[0] + jx, bb[1], col[6])
			if bb[2]:
				p.px(bb[0] + jx + 1, bb[1], col[5])
				p.px(bb[0] + jx, bb[1] + 1, col[5])
		p.line(-16.0 + jx, -28.0, 12.0 + jx, -28.0, CL.WHITE)
		p.line(-16.0 + jx, -28.0, -8.0 + jx, -34.0, col[6])
		p.line(-8.0 + jx, -34.0, 20.0 + jx, -34.0, col[5])
		p.line(12.0 + jx, -28.0, 20.0 + jx, -34.0, col[7])
		p.line(-16.0 + jx, -1.0, -16.0 + jx, -28.0, col[5])
		p.line(12.0 + jx, -1.0, 12.0 + jx, -28.0, col[6])
		p.line(20.0 + jx, -6.0, 20.0 + jx, -34.0, col[3])
		p.line(13.0 + jx, -1.0, 20.0 + jx, -6.0, col[1])
		if t >= HIT:
			LIB.draw_fractures(p, cracks, (t - HIT) * 170.0, col, { ox = jx })
		if t >= CRACK2:
			LIB.draw_fractures(p, cracks2, (t - CRACK2) * 200.0, col, { ox = jx })

	func _draw_floor(p) -> void:
		var out := 1.0 - MATH.smooth(BURST + 0.6, BURST + 1.5, t)
		if out > 0.0:
			for x in range(-22, 27):
				var d := absf(x - 2) / 24.0
				var h := RNG.rand(x, 41)
				var a := out * MATH.clamp((1.1 - d) / 0.25)
				if a <= 0.0:
					continue
				p.dot(x, 0.0, CL.WHITE if h < 0.35 else col[6], a)
				if h < 0.4 and (x < -16 or x > 20):
					p.dot(x, -1.0, col[5], a)
				var n := 1 + int(MATH.jround(RNG.rand(x, 7) * 3.0 * (1.0 - d)))
				for j in range(1, n + 1):
					p.dot(x, j, col[5] if j < 2 else col[4], a * (1.0 - j / 5.0))
		for s in scuffs:
			var a: float = 1.0 - s.t / 0.9
			if a > 0.0:
				p.dot(s.x, 0.0, CL.WHITE if s.t < 0.15 else col[6], a)
				p.dot(s.x, 1.0, col[4], a * 0.6)

	func _chop(pts: Array, max_area: float, depth: int) -> Array:
		var cc := LIB.centroid(pts)
		if cc.area < max_area or depth > 4:
			return [pts]
		var parts := LIB.split_poly(pts, cc.x + R.range(-1.0, 1.0), cc.y + R.range(-1.0, 1.0), R.range(0.0, PI))
		var out := []
		for q in parts:
			out.append_array(_chop(q, max_area, depth + 1))
		return out

	func _explode() -> void:
		for face in [[FRONT, 0.6, 46.0], [TOP, 1.0, 40.0], [SIDE, 0.3, 46.0]]:
			var tone: float = face[1]
			for part in _chop(face[0], face[2], 0):
				var m := LIB.centroid(part)
				var dx: float = m.x - HIT_AT[0]
				var dy: float = m.y - HIT_AT[1]
				var d := sqrt(dx * dx + dy * dy)
				if d == 0.0:
					d = 1.0
				var sp: float = R.range(50.0, 150.0) * (0.7 + 0.3 * (1.0 - d / 40.0))
				var pts := []
				for pt in part:
					pts.append([pt[0] - m.x, pt[1] - m.y])
				panes.add({
					pts = pts, x = m.x, y = m.y, vx = (dx / d) * sp * 0.9 + R.range(40.0, 110.0),
					vy = (dy / d) * sp * 0.4 - R.range(60.0, 200.0), a = 0.0, va = R.range(-10.0, 10.0),
					f = R.range(-0.9, 0.9), vf = R.range(-7.0, 7.0), tone = tone, lit = tone, g = 0.9,
					drag = 0.5, bounce = 0.38, solid = true, brittle = 3, crumble = R.range(0.25, 0.6),
					life = R.range(1.5, 1.9),
				})
		for i in 46:
			var x: float = R.range(-15.0, 19.0)
			var y: float = -R.range(1.0, 33.0)
			var dx: float = x - HIT_AT[0]
			var dy: float = y - HIT_AT[1]
			var d := sqrt(dx * dx + dy * dy)
			if d == 0.0:
				d = 1.0
			var sp: float = R.range(60.0, 200.0)
			if not bool(inside.call(x, y)):
				continue
			bits.add({ kind = SIM.B.CHUNK if R.chance(0.15) else SIM.B.SHARD, x = x, y = y, vx = (dx / d) * sp * 0.8 + R.range(20.0, 90.0), vy = (dy / d) * sp * 0.4 - R.range(60.0, 240.0), g = 0.85, drag = 0.6, bounce = 0.32, life = R.range(0.8, 1.4), a = R.range(0.0, MATH.TAU), va = R.range(-22.0, 22.0), s = R.range(1.2, 3.4), c = col[R.int_r(4, 7)], ramp = [col[1], col[3], col[4], col[6], col[7]] })
		for i in 9:
			ps.spawn(SIM.P.VAPOUR, R.range(-6.0, 18.0), -R.range(1.0, 6.0), R.range(10.0, 130.0), -R.range(2.0, 12.0), R.range(0.6, 1.1), col[6], R.range(2.2, 3.8))
		for i in 5:
			ps.spawn(SIM.P.DUST, R.range(-6.0, 16.0), -R.range(1.0, 4.0), R.range(30.0, 110.0), -R.range(2.0, 8.0), R.range(0.5, 0.9), col[5], R.range(1.6, 2.8))
		for i in 4:
			ps.spawn(SIM.P.VAPOUR, R.range(-8.0, 18.0), -R.range(8.0, 28.0), R.range(-10.0, 50.0), -R.range(8.0, 24.0), R.range(0.6, 1.0), col[6], R.range(2.6, 4.0))
		for i in 16:
			var a: float = R.range(-PI * 0.9, -0.1)
			var sp: float = R.range(40.0, 140.0)
			ps.spawn(SIM.P.FLAKE, R.range(-8.0, 16.0), -R.range(6.0, 28.0), M.cos(a) * sp + 20.0, M.sin(a) * sp, R.range(1.0, 1.6), CL.WHITE if R.chance(0.6) else col[6], R.range(0.5, 1.6))
		for i in 7:
			ps.spawn(SIM.P.STAR, R.range(-14.0, 40.0), -R.range(4.0, 40.0), R.range(-8.0, 16.0), -R.range(4.0, 16.0), R.range(0.4, 0.8), CL.WHITE if R.chance(0.5) else col[6], R.range(1.0, 2.4))
		lights.add(2.0, -17.0, 64.0, CL.WHITE, 0.85, 0.14)
		lights.add(16.0, -18.0, 86.0, col[4], 0.5, 0.55)

	func update(dt: float) -> void:
		t += dt
		if not struck and t >= HIT:
			struck = true
			lights.add(HIT_AT[0], HIT_AT[1], 24.0, CL.WHITE, 0.6, 0.08)
			lights.add(HIT_AT[0] + 6.0, HIT_AT[1], 40.0, col[5], 0.4, 0.3)
			for i in 12:
				var a: float = PI + R.range(-0.9, 0.9)
				var sp: float = R.range(50.0, 120.0)
				ps.spawn(SIM.P.SPARK, HIT_AT[0] - 1.0, HIT_AT[1], M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.15, 0.4))
			for i in 6:
				var a: float = PI + R.range(-1.0, 0.8)
				var sp: float = R.range(40.0, 100.0)
				bits.add({ kind = SIM.B.SHARD, x = HIT_AT[0] - 1.0, y = HIT_AT[1] + R.range(-2.0, 2.0), vx = M.cos(a) * sp, vy = M.sin(a) * sp - 60.0, g = 0.85, drag = 0.6, bounce = 0.3, life = R.range(0.5, 0.9), a = R.range(0.0, MATH.TAU), va = R.range(-20.0, 20.0), s = R.range(1.2, 2.4), c = col[R.int_r(5, 7)] })
		if not wave2 and t >= CRACK2:
			wave2 = true
			lights.add(0.0, -16.0, 36.0, col[6], 0.35, 0.15)
			for i in 3:
				bits.add({ kind = SIM.B.SHARD, x = R.range(-14.0, 18.0), y = -R.range(4.0, 30.0), vx = R.range(-30.0, 30.0), vy = -R.range(10.0, 50.0), g = 0.85, drag = 0.6, bounce = 0.3, life = R.range(0.4, 0.7), a = R.range(0.0, MATH.TAU), va = R.range(-20.0, 20.0), s = R.range(1.0, 2.0), c = col[R.int_r(5, 7)] })
		if not white and t >= FLASH:
			white = true
			lights.add(2.0, -17.0, 44.0, CL.WHITE, 0.7, 0.08)
		if not burst and t >= BURST:
			burst = true
			_explode()
		if burst and t < BURST + 1.0 and R.chance(0.08) and bits.list.size() > 0:
			var b: Dictionary = R.pick(bits.list)
			ps.spawn(SIM.P.STAR, b.x, b.y - 1.0, 0.0, -3.0, R.range(0.2, 0.4), CL.WHITE if R.chance(0.5) else col[6], R.range(0.6, 1.5))
		for i in range(scuffs.size() - 1, -1, -1):
			scuffs[i].t += dt
			if scuffs[i].t > 0.9:
				scuffs.remove_at(i)
		ps.update(dt)
		bits.update(dt)
		panes.update(dt)
		lights.update(dt)
		LIB.end_by(t, SELF.META.duration, [ps, bits, panes])

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		_draw_floor(p)
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		_draw_block(p)
		var h := t - HIT
		if h >= 0.0 and h < 0.2:
			SIM.sparkle(p, HIT_AT[0] - 1.0, HIT_AT[1], 9.0 * MATH.ease("outBack", minf(1.0, h / 0.04)) * (1.0 - h / 0.2), col[6], col[4], 0.7)
			if h < 0.08:
				SIM.flare(p, HIT_AT[0] - 1.0, HIT_AT[1], 14.0 * (1.0 - h / 0.08), 1.0 - h / 0.08, col)
		var k := 1.0 - MATH.smooth(BURST, BURST + 0.4, t)
		var crk := MATH.smooth(HIT, FLASH, t)
		if k > 0.0:
			p.glow(2.0, -17.0, 34.0, col[4], (0.16 + 0.22 * crk) * k)
			p.glow(2.0, -2.0, 30.0, col[4], 0.14 * k)
		if t >= FLASH and t < BURST + 0.12:
			var a := MATH.clamp((t - FLASH) / 0.18)
			SIM.flare(p, 2.0, -17.0, 26.0 * (1.0 - a), 1.0 - a, col)
		panes.draw(p, col)
		bits.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
