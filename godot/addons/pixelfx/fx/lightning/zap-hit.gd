const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Zap hit",
	desc = "A contact zap: an arc snaps in from the left, the hit point overloads into a knot of tiny crackling zigzags, a fern of burn marks glows outward, sparks jink away, ozone puffs.",
	tags = ["lightning", "electric", "hit", "impact", "combat", "directional", "one-shot"],
	size = Vector2i(144, 112),
	origin = Vector2i(76, 56),
	duration = 0.9,
	loop = false,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		seed = 3,
	},
}

const SNAP := 0.05

static var ASH: int = C.hex("#6a6680")

static func grow_branch(R, out: Array, x0: float, y0: float, a0: float, ln: float, w: float, d0: float, depth: int) -> void:
	var x := x0
	var y := y0
	var a := a0
	var d := d0
	var pts := [[x, y, d]]
	var side: int = R.sign_r()
	var s := 0.0
	while s < ln:
		a += R.range(-0.3, 0.3)
		x += M.cos(a) * 1.4
		y += M.sin(a) * 1.4
		d += 1.4
		pts.append([x, y, d])
		if depth < 2 and s > 2.0 and R.chance(0.24):
			side = -side
			var r1: float = R.range(0.55, 1.05)
			var r2: float = R.range(0.3, 0.55)
			grow_branch(R, out, x, y, a + side * r1, (ln - s) * r2, w * 0.6, d, depth + 1)
		s += 1.4
	out.append({ pts = pts, w = w })

static func fern(R) -> Array:
	var out := []
	for i in 6:
		var a: float = (i / 6.0) * M.TAU + R.range(-0.35, 0.35)
		var ln: float = R.range(18.0, 32.0)
		grow_branch(R, out, 0.0, 0.0, a, ln, 1.0, 0.0, 0)
	return out

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/lightning/zap-hit.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

	var PAL: Array
	var R
	var ps
	var lights
	var tree: Array
	var Y0: float
	var kinked: Array
	var t := 0.0
	var hit := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R })
		lights = SIM.Lights.new()
		tree = SELF.fern(R)
		Y0 = R.range(-14.0, 6.0)
		for i in 16:
			var a: float = R.range(-1.2, 1.2) + (0.0 if R.chance(0.7) else PI)
			var sp: float = R.range(130.0, 250.0)
			kinked.append({ x = 0.0, y = 0.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp - 40.0, life = R.range(0.2, 0.36), age = -SNAP, next = R.range(0.02, 0.05), trail = [] })

	func update(dt: float) -> void:
		t += dt
		if not hit and t >= SNAP:
			hit = true
			lights.add(0.0, 0.0, 60.0, PAL[4], 0.7, 0.3)
			lights.add(0.0, 0.0, 14.0, C.WHITE, 0.5, 0.07)
			for i in 3:
				ps.spawn(SIM.P.SMOKE, R.range(-3.0, 5.0), R.range(-4.0, 2.0), R.range(-5.0, 8.0), -R.range(8.0, 16.0), R.range(0.55, 0.75), C.mix(SELF.ASH, PAL[4], 0.3), R.range(2.5, 3.8), R.range(0.08, 0.16))
		for s in kinked:
			s.age += dt
			if s.age < 0.0 or s.age >= s.life:
				continue
			s.next -= dt
			if s.next <= 0.0:
				s.next = R.range(0.025, 0.055)
				var sp := sqrt(s.vx * s.vx + s.vy * s.vy)
				var a: float = M.atan2(s.vy, s.vx) + R.sign_r() * R.range(0.6, 1.3)
				s.vx = M.cos(a) * sp
				s.vy = M.sin(a) * sp
				s.trail.append([s.x, s.y])
				if s.trail.size() > 4:
					s.trail.pop_front()
			s.vx -= s.vx * 3.0 * dt
			s.vy -= s.vy * 3.0 * dt - 140.0 * dt
			s.x += s.vx * dt
			s.y += s.vy * dt
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		if t < SELF.SNAP:
			return
		var cool := M.smooth(0.45, 0.85, t)
		var fade := 1.0 - M.smooth(0.78, 0.88, t)
		for br in tree:
			var pts: Array = br.pts
			var i := 1
			while i < pts.size():
				var x0: float = pts[i - 1][0]
				var y0: float = pts[i - 1][1]
				var x: float = pts[i][0]
				var y: float = pts[i][1]
				var d: float = pts[i][2]
				var age := t - SELF.SNAP - d / 260.0
				if age < 0.0:
					break
				var k := M.exp(-age / 0.22) - cool * 0.3
				var c: int
				if k > 0.75:
					c = C.WHITE
				elif k > 0.45:
					c = PAL[6]
				elif k > 0.25:
					c = PAL[5]
				elif k > 0.1:
					c = PAL[4]
				elif k > -0.05:
					c = PAL[2]
				else:
					c = PAL[1]
				p.line(x0, y0, x, y, c, fade)
				if br.w >= 1 and d < 9.0:
					p.line(x0 + 1.0, y0, x + 1.0, y, PAL[5] if k > 0.45 else PAL[2], fade)
				if (i & 3) == 0 and k > 0.0:
					p.glow(x, y, 5.0, PAL[5], 0.35 * k * fade)
				i += 1
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var f := int(floor(t * 30.0 + 1e-4))
		if t < 0.32:
			var r = RNG.rng(o.seed, 2, f)
			var b := LIB.zigzag(r, -66.0, Y0, 0.0, 0.0, 0.22, 0.35)
			var u := M.clamp(t / SELF.SNAP)
			var k: float
			if t < SELF.SNAP:
				k = 1.0
			elif t < 0.2:
				k = 0.7 if (f % 2) != 0 else 1.0
			else:
				k = 0.55 * (1.0 - (t - 0.2) / 0.12)
			var shape: Dictionary = { paths = [b.paths[0]] } if u < 1.0 else b
			LIB.stroke(p, shape, k, PAL, 0.95 if t < SELF.SNAP + 0.034 else 0.7, { upTo = u, hero = t >= SELF.SNAP and t < SELF.SNAP + 0.034 })
			if u < 1.0:
				var tp: Array = b.paths[0].pts
				var hp: Array = tp[int(floor(u * (tp.size() - 1)))]
				p.circle(hp[0], hp[1], 2.0, C.WHITE)
				p.glow(hp[0], hp[1], 14.0, PAL[5], 0.6)
		if t >= SELF.SNAP and t < 0.45:
			var a := (t - SELF.SNAP) / 0.4
			var r = RNG.rng(o.seed, 5, f)
			var R0 := 8.0 * (1.0 - a * 0.6)
			var m := int(M.jround(11.0 * (1.0 - a * 0.5)))
			for i in m:
				var ang: float = r.range(0.0, M.TAU)
				var d0: float = r.range(0.5, R0 * 0.5)
				var ang2: float = ang + r.range(-1.2, 1.2)
				var d1: float = r.range(R0 * 0.55, R0)
				var bolt := LIB.zigzag(r, M.cos(ang) * d0, M.sin(ang) * d0, M.cos(ang2) * d1, M.sin(ang2) * d1, 0.5, 0.0)
				LIB.crackle(p, bolt, 0.75 * (1.0 - a) + 0.25, PAL, 0.25)
			p.circle(0.0, 0.0, 3.0 * (1.0 - a) + 1.0, PAL[5])
			p.circle(0.0, 0.0, 2.0 * (1.0 - a) + 0.5, C.WHITE)
			p.glow(0.0, 0.0, 20.0, PAL[4], 0.55 * (1.0 - a))
			if t < SELF.SNAP + 0.07:
				p.glow(0.0, 0.0, 9.0, C.WHITE, 0.4)
		for s in kinked:
			if s.age < 0.0 or s.age >= s.life:
				continue
			var k: float = 1.0 - s.age / s.life
			var path: Array = (s.trail as Array).duplicate()
			path.append([s.x, s.y])
			for i in range(path.size() - 1):
				var c: int
				if i == path.size() - 2:
					c = C.WHITE if k > 0.5 else PAL[6]
				else:
					c = PAL[5] if k > 0.5 else PAL[4]
				p.line(path[i][0], path[i][1], path[i + 1][0], path[i + 1][1], c, 0.6 + 0.4 * (i / float(path.size())))
			p.px(s.x, s.y, C.WHITE if k > 0.4 else PAL[5])
			p.glow(s.x, s.y, 4.0, PAL[5], 0.4 * k)
		if t >= SELF.SNAP:
			p.glow(0.0, 0.0, 40.0 * maxf(0.0, 1.0 - t / 0.85), PAL[3], 0.45 * M.exp(-(t - SELF.SNAP) * 5.0) * (0.7 if (f % 2) != 0 else 1.0))
		ps.draw(p, "front")
		lights.draw(p)
