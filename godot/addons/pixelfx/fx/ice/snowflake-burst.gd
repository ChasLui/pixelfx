const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

const META := {
	name = "Snowflake burst",
	desc = "A cold pop: frost gathers and flashes white in a ring, then crisp six-armed snowflakes spin out, slow, twinkle and drift down to settle and melt.",
	tags = ["ice", "snow", "snowflake", "burst", "magic", "one-shot"],
	size = Vector2i(140, 120),
	origin = Vector2i(70, 106),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		count = 9,
		seed = 8,
	},
}

const POP := 0.16
const CY := -48.0
const SIZES := [2, 0, 1, 0, 2, 0, 1, 0, 1]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ice/snowflake-burst.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/ice/_lib.gd")

	const POP := 0.16
	const CY := -48.0
	const SIZES := [2, 0, 1, 0, 2, 0, 1, 0, 1]

	var col: Array
	var R
	var ps
	var lights
	var flakes := []
	var t := 0.0
	var popped := false

	func _init(o: Dictionary) -> void:
		col = CL.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [col[7], col[6], col[5], col[4]], haze = col[5] })
		lights = SIM.Lights.new()
		for i in int(o.count):
			var z: int = SIZES[i % SIZES.size()]
			var r: float = R.range(9.5, 11.5) if z == 2 else (R.range(6.0, 7.5) if z == 1 else R.range(3.0, 4.5))
			var a: float = (float(i) / o.count) * MATH.TAU + R.range(-0.3, 0.3) + 0.4
			var sp: float = R.range(80.0, 120.0) * (1.4 - r / 14.0)
			flakes.append({
				x = 0.0, y = CY, vx = M.cos(a) * sp, vy = M.sin(a) * sp * 0.85 - 20.0, r = r,
				rot = R.range(0.0, MATH.TAU), w0 = R.sign_r() * R.range(7.0, 12.0), w1 = R.sign_r() * R.range(0.4, 1.0),
				d = LIB.flake_design(R), life = R.range(2.1, 2.8), age = 0.0, ph = R.range(0.0, MATH.TAU),
				tw = R.range(0.5, 0.85), tw0 = R.range(0.15, 0.6), rest = false, popped = false,
			})

	func size_of(f: Dictionary) -> float:
		return f.r * minf(1.0, MATH.ease("outBack", MATH.clamp(f.age / 0.18), 2.0)) * minf(1.0, (f.life - f.age) / 0.35)

	func update(dt: float) -> void:
		t += dt
		if t < POP - 0.03 and R.chance(0.8):
			var a: float = R.range(0.0, MATH.TAU)
			var D: float = R.range(22.0, 44.0)
			var T: float = R.range(0.12, 0.16)
			var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, M.cos(a) * D, CY + M.sin(a) * D, -M.cos(a) * v, -M.sin(a) * v, T, col[6] if R.chance(0.5) else col[5])
		if not popped and t >= POP:
			popped = true
			lights.add(0.0, CY, 44.0, CL.WHITE, 0.8, 0.1)
			lights.add(0.0, CY, 72.0, col[4], 0.5, 0.6)
			for i in 22:
				var a: float = R.range(0.0, MATH.TAU)
				var sp: float = R.range(80.0, 150.0)
				ps.spawn(SIM.P.MOTE, 0.0, CY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.5), col[6] if R.chance(0.5) else col[5], R.range(0.6, 1.0))
			for i in 18:
				var a: float = R.range(-PI, 0.2)
				var sp: float = R.range(30.0, 110.0)
				ps.spawn(SIM.P.FLAKE, 0.0, CY, M.cos(a) * sp, M.sin(a) * sp, R.range(1.0, 1.6), CL.WHITE if R.chance(0.6) else col[6], R.range(0.5, 1.5))
			for i in 12:
				var a: float = R.range(0.0, MATH.TAU)
				var d: float = R.range(10.0, 44.0)
				ps.spawn(SIM.P.STAR, M.cos(a) * d, CY + M.sin(a) * d * 0.85, 0.0, R.range(2.0, 6.0), R.range(0.3, 0.6), CL.WHITE if R.chance(0.5) else col[6], R.range(0.8, 2.2), R.range(0.08, 1.6))
		if popped:
			for f in flakes:
				f.age += dt
				if f.age >= f.life:
					continue
				if not f.rest:
					f.vx -= f.vx * 2.8 * dt
					f.vy -= f.vy * 2.8 * dt - 26.0 * dt
					f.x += f.vx * dt + M.sin(t * 1.8 + f.ph) * 5.0 * dt
					f.y += f.vy * dt
					f.rot += (f.w1 + (f.w0 - f.w1) * M.exp(-f.age * 2.5)) * dt
					if f.y > -size_of(f) * 0.3:
						f.rest = true
						f.y = -1.0
						f.life = minf(f.life, f.age + 0.6)
				if not f.popped and f.life - f.age < 0.1:
					f.popped = true
					for i in 2:
						ps.spawn(SIM.P.STAR, f.x + R.range(-2.0, 2.0), f.y + R.range(-2.0, 2.0), R.range(-6.0, 6.0), -R.range(2.0, 8.0), R.range(0.2, 0.4), CL.WHITE if R.chance(0.5) else col[6], R.range(0.8, 1.6))
		ps.update(dt)
		lights.update(dt)
		LIB.end_by(t, SELF.META.duration, [ps])

	func draw(p, _t2: float, _o: Dictionary) -> void:
		if t < POP:
			var k := t / POP
			LIB.snowflake(p, 0.0, CY, 1.0 + 3.2 * k * k, t * 20.0, flakes[0].d, col, { hot = k })
			p.glow(0.0, CY, 8.0 + 14.0 * k, col[5], 0.3 + 0.4 * k)
		var q := t - POP
		if q >= 0.0 and q < 0.4:
			if q < 0.07:
				p.circle(0.0, CY, 6.0 * (1.0 - q / 0.07) + 1.0, CL.WHITE)
			SIM.flare(p, 0.0, CY, 28.0 * M.pow(maxf(0.0, 1.0 - q / 0.26), 1.5), 1.0 - q / 0.26, col)
			var e := MATH.ease("outCubic", q / 0.4)
			var r := 5.0 + 34.0 * e
			p.ring(0.0, CY, r, maxf(1.0, 2.4 * (1.0 - e)), CL.WHITE if q < 0.08 else (col[6] if q < 0.2 else col[5]), 1.15 - e)
			p.glow_ring(0.0, CY, r, 5.0, col[5], 0.4 * (1.0 - e))
		if popped:
			p.glow(0.0, CY, 46.0, col[4], 0.3 * (1.0 - MATH.smooth(POP, POP + 1.6, t)))
		for f in flakes:
			if not popped or f.age >= f.life:
				continue
			var r := size_of(f)
			var tw := M.pow(maxf(0.0, M.sin(((f.age - f.tw0) / f.tw) * MATH.TAU)), 8.0) * (1.0 if f.age > f.tw0 else 0.0)
			if f.rest:
				var L := maxi(1, int(MATH.jround(r * 1.2 * ((f.life - f.age) / 0.6))))
				for i in range(-L, L + 1):
					p.px(f.x + i, -1.0, col[5] if absi(i) == L else (CL.WHITE if i == 0 else col[6]))
				p.glow(f.x, -1.0, 3.0 + L, col[4], 0.3)
				continue
			LIB.snowflake(p, f.x, f.y, r, f.rot, f.d, col, { hot = maxf(tw, 1.0 - MATH.clamp(f.age / 0.12)) })
			p.glow(f.x, f.y, 6.0 + r * 1.4, col[4], 0.12)
			if tw > 0.5:
				SIM.flare(p, f.x, f.y, (3.0 + r * 0.7) * tw, tw, col)
		ps.draw(p)
		lights.draw(p)
