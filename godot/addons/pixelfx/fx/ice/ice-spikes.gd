const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

const META := {
	name = "Ice spikes",
	desc = "A frost line races along the floor and clusters of jagged ice blades burst up behind it in a rising wave, glint, flash white together and shatter into toppling shards.",
	tags = ["ice", "spikes", "ground", "wave", "directional", "magic", "one-shot"],
	size = Vector2i(264, 112),
	origin = Vector2i(24, 96),
	duration = 3.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		reach = 172,
		height = 56,
		seed = 3,
	},
}

const START := 0.04
const RUN := 0.44
const SHIMMER := 0.74
const TREMBLE := 1.2
const FLASH := 1.36
const SHATTER := 1.42
const MELT := 1.75

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ice/ice-spikes.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

	const START := 0.04
	const RUN := 0.44
	const SHIMMER := 0.74
	const TREMBLE := 1.2
	const FLASH := 1.36
	const SHATTER := 1.42
	const MELT := 1.75

	var col: Array
	var R
	var ps
	var bits
	var lights
	var panes
	var REACH: float
	var clusters := []
	var crest_i := 0
	var t := 0.0
	var broke := false
	var trembled := false

	func _init(o: Dictionary) -> void:
		col = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		REACH = o.reach
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [col[7], col[6], col[5], col[4]], haze = col[5] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		panes = LIB.Panes.new({ ground = func(_x: float) -> float: return 0.0, onLand = _on_land, onCrumble = _on_crumble })
		var x := 10.0
		while x < REACH - 2.0:
			var q := x / REACH
			var H: float = o.height * env(q) * R.range(0.88, 1.06)
			var W: float = MATH.clamp(H * 0.36, 5.0, 14.0)
			var lean: float = H * R.range(0.2, 0.34)
			var list := []
			list.append({
				dx = W * R.range(0.35, 0.6), h = H * R.range(0.5, 0.7), w = W * 0.7,
				lean = H * R.range(0.4, 0.6), back = true, delay = R.range(0.02, 0.05),
				jag = R.range(0.35, 0.6) if R.chance(0.5) else -1.0,
			})
			list.append({
				dx = 0.0, h = H, w = W, lean = lean, back = false, delay = 0.0,
				jag = R.range(0.32, 0.58) if R.chance(0.7) else -1.0, main = true,
			})
			if H > 14.0:
				list.append({
					dx = -W * R.range(0.35, 0.55), h = H * R.range(0.24, 0.4), w = W * 0.55,
					lean = -H * R.range(0.0, 0.12), back = false, delay = R.range(0.03, 0.07), jag = -1.0,
				})
			clusters.append({ x = x, q = q, H = H, W = W, blades = list, main = list[1], t0 = reached_at(x) + 0.012, up = false })
			x += R.range(20.0, 26.0)
		for i in clusters.size():
			if clusters[i].H > clusters[crest_i].H:
				crest_i = i

	func env(q: float) -> float:
		return 0.28 + 0.72 * M.exp(-M.pow((q - 0.64) / 0.3, 2.0))

	func front(tt: float) -> float:
		return REACH * (1.0 - M.pow(1.0 - MATH.seg(tt, START, START + RUN), 1.7))

	func reached_at(x: float) -> float:
		return START + RUN * (1.0 - M.pow(1.0 - MATH.clamp(x / REACH), 1.0 / 1.7))

	func _splinter(x: float, y: float, vx: float, n: int) -> void:
		for i in n:
			bits.add({ kind = SIM.B.SHARD, x = x + R.range(-2.0, 2.0), y = y - 1.0, vx = vx * 0.5 + R.range(-45.0, 45.0), vy = -R.range(30.0, 100.0), g = 0.8, drag = 0.6, bounce = 0.35, life = R.range(0.4, 0.75), a = R.range(0.0, MATH.TAU), va = R.range(-18.0, 18.0), s = R.range(1.2, 2.4), c = col[R.int_r(4, 7)] })

	func _on_crumble(q: Dictionary) -> void:
		_splinter(q.x, 0.0, 0.0, 3)
		ps.spawn(SIM.P.VAPOUR, q.x, -1.0, R.range(-12.0, 12.0), -R.range(2.0, 8.0), R.range(0.4, 0.7), col[6], R.range(1.4, 2.2))

	func _on_land(q: Dictionary, x: float, y: float, v: float) -> void:
		if v < 110.0:
			return
		ps.spawn(SIM.P.VAPOUR, x, y - 1.0, R.range(-20.0, 20.0), -R.range(2.0, 8.0), R.range(0.4, 0.7), col[6], R.range(1.4, 2.4))
		_splinter(x, y, q.vx, 3)
		if R.chance(0.3):
			ps.spawn(SIM.P.STAR, x, y - 2.0, 0.0, -5.0, R.range(0.2, 0.4), CL.WHITE, R.range(0.8, 1.6))

	func _pose(c: Dictionary, b: Dictionary) -> Dictionary:
		var g: float = MATH.ease("outBack", MATH.clamp((t - c.t0 - b.delay) / 0.09), 2.2)
		var x: float = c.x + b.dx
		return { g = g, x = x, tx = x + b.lean * g, ty = -b.h * g, white = t - c.t0 - b.delay < 0.03 or (t >= FLASH and t < SHATTER) }

	func _draw_clusters(p) -> void:
		if t >= SHATTER:
			return
		for pass_i in [0, 1, 2]:
			for c in clusters:
				if t < c.t0:
					continue
				var jx := 0.0
				if t >= TREMBLE and t < FLASH:
					jx = float(1 if (int(floor(t * 40.0)) + int(MATH.jround(c.x))) % 2 else 0)
				for b in c.blades:
					if (pass_i == 0) != bool(b.back) or (pass_i == 1) != bool(b.get("main", false)):
						continue
					var s := _pose(c, b)
					if s.g <= 0.0:
						continue
					var gl: float = (t - SHIMMER - c.q * 0.34) / 0.2
					LIB.blade(p, s.x + jx, 0.0, s.tx + jx, s.ty, b.w, col, { white = s.white, jag = b.jag, dim = 1 if b.back else 0, glint = gl if gl >= 0.0 and gl <= 1.0 else -1.0 })
				if pass_i == 2:
					var pop: float = MATH.clamp(1.0 - (t - c.t0) / 0.15)
					var wh := t >= FLASH
					p.glow(c.x + c.main.lean * 0.4, -c.H * 0.45, c.H * 0.9 + 10.0, col[4], (0.16 + 0.42 * pop + (0.4 if wh else 0.0)) * (0.85 + 0.15 * M.sin(t * 3.0 + c.x)))
					if pop > 0.0:
						p.glow(c.x, -2.0, 14.0, CL.WHITE, 0.55 * pop)

	func _draw_frost(p) -> void:
		var fr := front(t)
		var x := -3
		while x <= minf(fr, REACH + 6.0):
			var q: float = MATH.clamp(x / REACH)
			var age: float = t - reached_at(maxf(0.0, x))
			var a := 1.0 - MATH.smooth(MELT + q * 0.35, MELT + q * 0.35 + 0.6, t)
			if a <= 0.0 or age < 0.0:
				x += 1
				continue
			var h := RNG.rand(x, 17)
			var grow := MATH.smooth(0.0, 0.3, age)
			var head := fr - x < 3.0 and fr < REACH
			p.dot(x, 0.0, CL.WHITE if (head or age < 0.06 or h < 0.3) else col[6], a)
			var L := 0
			if h < 0.45:
				L = int(MATH.jround(grow * (1.0 + RNG.rand(x, 5) * 2.6)))
			for j in range(1, L + 1):
				p.dot(x, -j, CL.WHITE if j == L else col[5], a)
			if L > 1 and RNG.rand(x, 9) < 0.5:
				p.dot(x + 1, -L + 1, col[6], a)
			var D: float = grow * (2.0 + RNG.rand(x, 11) * 4.0) * (1.0 - q * 0.3)
			var j2 := 1.0
			while j2 <= D:
				p.dot(x, j2, CL.WHITE if RNG.rand(x * 31 + int(j2), 7) < 0.06 else (col[5] if j2 < 2.0 else (col[4] if j2 < 4.0 else col[3])), a * (1.1 - j2 / (D + 1.0)))
				j2 += 1.0
			if head:
				p.dot(x, -1.0, CL.WHITE)
			x += 1
		if fr < REACH and t > START:
			p.glow(fr, -2.0, 16.0, col[6], 0.6)
			p.glow(fr, -1.0, 7.0, CL.WHITE, 0.6)

	func _break_blade(c: Dictionary, b: Dictionary) -> void:
		var s := _pose(c, b)
		var ax: float = s.tx - s.x
		var ay: float = s.ty
		var L := sqrt(ax * ax + ay * ay)
		if L == 0.0:
			L = 1.0
		var nx := -ay / L
		var ny := ax / L
		var hw: float = b.w / 2.0
		var ang := M.atan2(ay, ax) + PI / 2.0
		var parts := [[[s.x - nx * hw, -ny * hw], [s.tx, s.ty], [s.x + nx * hw, ny * hw]]]
		if b.h > 9.0:
			var next := []
			for poly in parts:
				next.append_array(LIB.split_poly(poly, s.x + ax * 0.4, ay * 0.4, ang))
			parts = next
		if b.h > 22.0:
			var next2 := []
			for poly in parts:
				var high := false
				for pt in poly:
					if pt[1] < ay * 0.5:
						high = true
				if high:
					next2.append_array(LIB.split_poly(poly, s.x + ax * 0.72, ay * 0.72, ang))
				else:
					next2.append(poly)
			parts = next2
		for part in parts:
			var mx := 0.0
			var my := 0.0
			for pt in part:
				mx += pt[0]
				my += pt[1]
			mx /= part.size()
			my /= part.size()
			var up: float = MATH.clamp(-my / 40.0)
			var pts := []
			for pt in part:
				pts.append([pt[0] - mx, pt[1] - my])
			panes.add({
				pts = pts, x = mx, y = my, vx = R.range(-25.0, 60.0), vy = -R.range(40.0, 130.0) * (0.5 + up),
				a = 0.0, va = R.range(-8.0, 8.0), f = R.range(-0.7, 0.7), vf = R.range(-6.0, 6.0),
				lit = 0.45 if b.back else 0.75, g = 0.9, drag = 0.6, bounce = 0.3, solid = true,
				ridge = M.atan2(ay, ax), brittle = 2 if b.h > 30.0 else 1, crumble = R.range(0.12, 0.4),
				life = R.range(1.0, 1.4),
			})
		var bi := 0.0
		while bi < 2.0 + b.h / 7.0:
			var u: float = R.next()
			bits.add({ kind = SIM.B.CHUNK if R.chance(0.15) else SIM.B.SHARD, x = s.x + ax * u + R.range(-1.5, 1.5), y = ay * u, vx = R.range(-60.0, 90.0), vy = -R.range(60.0, 230.0), g = 0.9, drag = 0.6, bounce = 0.3, life = R.range(0.7, 1.3), a = R.range(0.0, MATH.TAU), va = R.range(-20.0, 20.0), s = R.range(1.2, 3.2), c = col[R.int_r(4, 7)], ramp = [col[1], col[3], col[4], col[6], col[7]] })
			bi += 1.0

	func update(dt: float) -> void:
		t += dt
		if t - dt <= START and t > START:
			for i in 4:
				ps.spawn(SIM.P.VAPOUR, R.range(0.0, 6.0), -R.range(0.0, 3.0), R.range(10.0, 60.0), -R.range(2.0, 12.0), R.range(0.4, 0.7), col[6], R.range(2.0, 3.2))
			lights.add(4.0, -4.0, 26.0, col[5], 0.6, 0.25)
		var fr := front(t)
		if t > START and fr < REACH - 1.0:
			if R.chance(0.5):
				ps.spawn(SIM.P.STREAK, fr - R.range(4.0, 12.0), -R.range(1.0, 3.0), R.range(40.0, 80.0), -R.range(0.0, 6.0), R.range(0.08, 0.14), col[6] if R.chance(0.5) else CL.WHITE)
			if R.chance(0.3):
				ps.spawn(SIM.P.FLAKE, fr, -1.0, R.range(10.0, 50.0), -R.range(20.0, 70.0), R.range(0.5, 0.9), CL.WHITE if R.chance(0.5) else col[6], R.range(0.5, 1.2))
			if R.chance(0.12):
				ps.spawn(SIM.P.VAPOUR, fr, -R.range(0.0, 3.0), R.range(20.0, 60.0), -R.range(2.0, 10.0), R.range(0.4, 0.7), col[6], R.range(1.6, 2.8))
		for ci in clusters.size():
			var c: Dictionary = clusters[ci]
			if c.up or t < c.t0:
				continue
			c.up = true
			var big := ci == crest_i
			var n := 3 + int(MATH.jround(c.H / 8.0))
			for i in n:
				var a: float = -PI / 2.0 + R.range(-1.1, 1.0)
				var sp: float = R.range(60.0, 190.0) * (0.45 + c.H / 44.0)
				bits.add({ kind = SIM.B.SHARD, x = c.x + R.range(-3.0, 3.0), y = -1.0, vx = M.cos(a) * sp + 25.0, vy = M.sin(a) * sp, g = 0.8, drag = 0.6, bounce = 0.3, life = R.range(0.6, 1.1), a = R.range(0.0, MATH.TAU), va = R.range(-18.0, 18.0), s = R.range(1.2, 3.0), c = col[R.int_r(5, 7)] })
			ps.spawn(SIM.P.VAPOUR, c.x, -1.0, R.range(-10.0, 40.0), -R.range(2.0, 10.0), R.range(0.5, 0.9), col[6], R.range(2.2, 3.4) * (0.6 + c.H / 60.0))
			for i in 2:
				ps.spawn(SIM.P.FLAKE, c.x + R.range(-4.0, 4.0), -R.range(2.0, c.H * 0.5), R.range(-20.0, 40.0), -R.range(20.0, 60.0), R.range(0.6, 1.1), CL.WHITE if R.chance(0.5) else col[6], R.range(0.5, 1.3))
			if c.H > 16.0:
				ps.spawn(SIM.P.STAR, c.x + c.main.lean, -c.H * 0.96, 0.0, -4.0, R.range(0.3, 0.5), CL.WHITE, R.range(1.4, 2.6), 0.08)
			lights.add(c.x, -c.H * 0.4, 16.0 + c.H * 0.6, col[5], 0.5, 0.18)
			if big:
				lights.add(c.x, -c.H * 0.5, 54.0, CL.WHITE, 0.5, 0.14)
				for i in 4:
					ps.spawn(SIM.P.VAPOUR, c.x + R.range(-6.0, 6.0), -R.range(0.0, 4.0), R.range(-40.0, 60.0), -R.range(4.0, 16.0), R.range(0.6, 1.0), col[6], R.range(3.0, 4.5))
		if t > START + RUN and t < TREMBLE and R.chance(0.09):
			var c: Dictionary = R.pick(clusters)
			var b: Dictionary = R.pick(c.blades)
			var s := _pose(c, b)
			var u: float = R.range(0.3, 0.95)
			ps.spawn(SIM.P.STAR, s.x + (s.tx - s.x) * u, s.ty * u, 0.0, -3.0, R.range(0.25, 0.5), CL.WHITE if R.chance(0.6) else col[6], R.range(0.6, 2.0))
		if not trembled and t >= TREMBLE:
			trembled = true
			for c in clusters:
				for i in 2:
					bits.add({ kind = SIM.B.SHARD, x = c.x + R.range(-4.0, 4.0), y = -R.range(4.0, c.H * 0.8), vx = R.range(-20.0, 20.0), vy = -R.range(0.0, 30.0), g = 0.8, drag = 0.5, bounce = 0.3, life = R.range(0.3, 0.6), a = R.range(0.0, MATH.TAU), va = R.range(-18.0, 18.0), s = R.range(1.0, 1.8), c = col[R.int_r(5, 7)] })
		if not broke and t >= SHATTER:
			broke = true
			for c in clusters:
				for b in c.blades:
					_break_blade(c, b)
				for i in 2:
					ps.spawn(SIM.P.VAPOUR, c.x + R.range(-6.0, 6.0), -R.range(1.0, 8.0), R.range(-30.0, 50.0), -R.range(4.0, 18.0), R.range(0.6, 1.1), col[6], R.range(2.4, 4.0) * (0.7 + c.H / 60.0))
				if R.chance(0.7):
					ps.spawn(SIM.P.STAR, c.x + R.range(-6.0, 6.0), -R.range(4.0, c.H), R.range(-10.0, 10.0), -R.range(6.0, 20.0), R.range(0.4, 0.8), CL.WHITE if R.chance(0.5) else col[6], R.range(1.0, 2.2))
				for i in 2:
					ps.spawn(SIM.P.FLAKE, c.x + R.range(-6.0, 6.0), -R.range(4.0, c.H), R.range(-30.0, 60.0), -R.range(30.0, 90.0), R.range(0.9, 1.5), CL.WHITE if R.chance(0.6) else col[6], R.range(0.5, 1.5))
				lights.add(c.x, -c.H * 0.5, 22.0 + c.H, CL.WHITE, 0.45, 0.12)
			for i in 5:
				lights.add((REACH * (i + 0.5)) / 5.0, -18.0, 40.0, col[4], 0.4, 0.5)
		if broke and t < SHATTER + 0.8 and R.chance(0.1) and bits.list.size() > 0:
			var b: Dictionary = R.pick(bits.list)
			ps.spawn(SIM.P.STAR, b.x, b.y - 1.0, 0.0, -3.0, R.range(0.2, 0.4), CL.WHITE if R.chance(0.5) else col[6], R.range(0.6, 1.5))
		ps.update(dt)
		bits.update(dt)
		panes.update(dt)
		lights.update(dt)
		LIB.end_by(t, SELF.META.duration, [ps, bits, panes])

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		_draw_frost(p)
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		_draw_clusters(p)
		var k := (1.0 - MATH.smooth(MELT, MELT + 0.9, t)) * MATH.smooth(START, START + 0.3, t)
		var fr := front(t)
		for i in 6:
			p.glow((fr * (i + 0.5)) / 6.0, -3.0, 26.0, col[4], 0.15 * k)
		if t >= FLASH and t < SHATTER + 0.1:
			for c in clusters:
				SIM.sparkle(p, c.x + c.main.lean, -c.H, 6.0 * (1.0 - MATH.clamp((t - FLASH) / 0.16)), col[6], col[4], 0.4)
		panes.draw(p, col)
		bits.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
