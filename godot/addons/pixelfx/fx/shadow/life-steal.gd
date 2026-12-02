extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Life steal",
	desc = "A target on the right is struck and bleeds red orbs; they hang a moment, then whip home as comet streaks and flood the caster crimson.",
	tags = ["shadow", "life-steal", "drain", "blood", "heal", "directional", "magic", "one-shot"],
	size = Vector2i(184, 100),
	origin = Vector2i(36, 92),
	duration = 2.2,
	loop = false,
	fps = 30.0,
	bg = "ground",
	actor = 2,
	options = { palette = ["#14040a", "#3a0a14", "#6a101c", "#a01824", "#d42a30", "#ff5a50", "#ff9a8a", "#ffe6de"], dark = "#2a1040", seed = 11 },
}

const ACT := {
	onBody = true,
	follow = 0,
	target = { x = 104 },
	poses = [
		[-0.46, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[-0.2, { crouch = 4, lean = -2, fx = 3, fy = -27, bx = 8, by = -20, ffx = 7, fbx = -7 }],
		[0, { crouch = 3, lean = 3, fx = 17, fy = -28, bx = -6, by = -21, ffx = 10, fbx = -9 }, "snap"],
		[0.4, { crouch = 3, lean = 3, fx = 17, fy = -28, bx = -6, by = -21, ffx = 10, fbx = -9 }],
		[0.7, { crouch = 3, lean = 1, fx = 13, fy = -26, bx = -6, by = -21, ffx = 10, fbx = -9 }],
		[0.8, { turn = 1.15, crouch = 2, lean = -3, hy = -1, fx = -13, fy = -37, bx = 14, by = -37, ffx = -3, fbx = 4 }, "snap"],
		[1.22, { turn = 1.15, crouch = 0, lean = -3, hy = -1, fx = -13, fy = -37, bx = 14, by = -37, ffx = -3, fbx = 4 }],
		[1.7, { turn = 1, crouch = 2, fx = -11, fy = -26, bx = 12, by = -26, ffx = -3, fbx = 4 }],
		[2.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = 0.01, stop = 0.07, shake = 0.12, amp = 1, push = 1.6, straw = 12, skin = "red", y = -24 },
		{ t = 1.6, push = 0, straw = 0, flash = 0, skin = null },
	],
}

const TX := 104.0
const TY := -24.0
const HX := 1.0
const HY := -20.0
const N := 7

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/life-steal.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")

	var C: Array
	var R
	var A
	var ps
	var drops
	var stains: Array = []
	var lights: Array = []
	var orbs: Array = []
	var t := 0.0
	var hit := false
	var flush := 0.0

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		A = o.get("actor")
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [CL.WHITE, C[7], C[6], C[5]] })
		drops = LIB.Drops.new({ onLand = _on_land })
		for i in SELF.N:
			var a: float = -PI / 2.0 + (i - (SELF.N - 1) / 2.0) * 0.4 + R.range(-0.12, 0.12)
			var sp: float = R.range(100, 170)
			orbs.append({ x = SELF.TX, y = SELF.TY, vx = M.cos(a) * sp + 10.0, vy = M.sin(a) * sp, home = 0.36 + i * 0.05 + R.range(0, 0.04), trail = [], done = false, at = 0.0, size = R.range(1.6, 2.4) })

	func _on_land(x: float, _y: float, _v: float, _s: float) -> void:
		stains.append({ x = x, t0 = t })

	func _light(x: float, y: float, r: float, c: int, k: float, life: float) -> void:
		lights.append({ x = x, y = y, r = r, c = c, k = k, life = life, max = life })

	func update(dt: float) -> void:
		t += dt
		if not hit:
			hit = true
			_light(SELF.TX, SELF.TY, 54, C[5], 1, 0.35)
			_light(SELF.TX, SELF.TY, 18, CL.WHITE, 1, 0.08)
			for i in 14:
				drops.add(SELF.TX + R.range(-3, 3), SELF.TY + R.range(-3, 3), R.range(-40, 90), R.range(-140, -20), 2.0 if R.chance(0.4) else 1.0)
			for i in 12:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(80, 170)
				ps.spawn(SIM.P.SPARK, SELF.TX, SELF.TY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.15, 0.35))
		for b in orbs:
			if b.done:
				continue
			if t < b.home:
				b.vx -= b.vx * 5.0 * dt
				b.vy -= b.vy * 5.0 * dt
			else:
				var dx: float = SELF.HX - b.x
				var dy: float = SELF.HY - b.y
				var d: float = sqrt(dx * dx + dy * dy)
				if d == 0.0:
					d = 1.0
				var pull: float = 2600.0 * minf(1.0, (t - b.home) * 3.0)
				b.vx += (dx / d) * pull * dt
				b.vy += (dy / d) * pull * dt
				b.vx -= b.vx * 2.2 * dt
				b.vy -= b.vy * 2.2 * dt
				if d < 6.0:
					b.done = true
					b.at = t
					flush = minf(1.5, flush + 0.45)
					_light(SELF.HX, SELF.HY, 30, C[5], 0.8, 0.25)
					for i in 6:
						var a: float = R.range(0, M.TAU)
						var sp: float = R.range(40, 100)
						ps.spawn(SIM.P.SPARK, SELF.HX, SELF.HY, M.cos(a) * sp, M.sin(a) * sp - 20.0, R.range(0.12, 0.3))
					for i in 3:
						ps.spawn(SIM.P.EMBER, SELF.HX + R.range(-8, 8), SELF.HY + R.range(-6, 14), R.range(-10, 10), -R.range(15, 35), R.range(0.6, 1.1), C[6])
			b.x += b.vx * dt
			b.y += b.vy * dt
			b.trail.push_front([b.x, b.y])
			if b.trail.size() > 26:
				b.trail.pop_back()
		flush -= flush * 2.6 * dt
		for i in range(lights.size() - 1, -1, -1):
			lights[i].life -= dt
			if lights[i].life <= 0.0:
				lights.remove_at(i)
		for i in range(stains.size() - 1, -1, -1):
			if t - stains[i].t0 > 0.8:
				stains.remove_at(i)
		drops.update(dt)
		ps.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k: float = 1.0 - M.smooth(0.1, 0.9, t)
		if k > 0.0:
			p.disc(SELF.TX, SELF.TY, 6.0 + t * 10.0, C[2], 0.5 * k)
			p.glow(SELF.TX, SELF.TY, 30, C[4], 0.35 * k)
		for s in stains:
			p.dot(s.x, -0.5, C[3], 1.0 - (t - s.t0) / 0.8)

	func draw(p, t2: float, o: Dictionary) -> void:
		var fk: float = minf(1.0, flush) * (1.0 - M.smooth(1.5, 2.05, t))
		if A != null and fk > 0.03:
			for my in A.h:
				for mx in A.w:
					var c0: int = A.pixels[my * A.w + mx]
					if c0 == 0:
						continue
					var l: float = CL.luma(c0)
					p.blend(A.x + mx, A.y + my, C[6] if l > 0.6 else (C[5] if l > 0.4 else (C[4] if l > 0.2 else C[3])), 0.45 * fk)
			if fk > 0.12:
				p.outline(A.mask, A.x, A.y, C[6] if fk > 0.6 else (C[5] if fk > 0.3 else C[3]))
			p.glow(SELF.HX, SELF.HY, 28, C[5], 0.45 * fk)
		if t < 0.12:
			SIM.sparkle(p, SELF.TX, SELF.TY, 10.0 * (1.0 - t / 0.12), C[7], C[5], 0.6)
		var ru: float = t / 0.28
		if ru < 1.0:
			LIB.ring_fast(p, SELF.TX, SELF.TY, 4.0 + 16.0 * M.ease("outCubic", ru), maxf(1.0, 2.0 * (1.0 - ru)), C[7] if ru < 0.4 else C[5])
		drops.draw(p, C[3], C[6])
		for b in orbs:
			if b.done and t - b.at > 0.2:
				continue
			var n: int = int(floor(b.trail.size() * (1.0 - (t - b.at) / 0.2))) if b.done else b.trail.size()
			for i in range(n - 1, 0, -1):
				var u: float = float(i) / 25.0
				var p0: Array = b.trail[i - 1]
				var p1: Array = b.trail[i]
				p.line(p1[0], p1[1], p0[0], p0[1], C[7] if u < 0.15 else (C[6] if u < 0.35 else (C[5] if u < 0.6 else (C[4] if u < 0.8 else C[2]))))
				if i < 7:
					p.disc(p1[0], p1[1], (b.size + 0.4) * (1.0 - i / 7.0), C[6] if u < 0.12 else C[5], 0.8)
				if i % 6 == 3:
					p.glow(p1[0], p1[1], 6, C[5], 0.2 * (1.0 - u))
			if b.done:
				continue
			var pulse: float = (0.8 + 0.2 * M.sin(t * 30.0 + b.size * 9.0)) if t < b.home else 1.0
			p.circle(b.x, b.y, b.size + 0.9, C[4])
			p.circle(b.x, b.y, b.size * pulse, C[6])
			p.px(b.x - 0.5, b.y - 0.5, CL.WHITE)
			p.glow(b.x, b.y, 9, C[5], 0.5)
		ps.draw(p)
		for l in lights:
			var q: float = l.life / l.max
			p.glow(l.x, l.y, l.r * (0.6 + 0.4 * q), l.c, l.k * q * q)
