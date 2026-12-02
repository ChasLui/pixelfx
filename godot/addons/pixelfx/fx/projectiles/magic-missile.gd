const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

const META := {
	name = "Magic missile",
	desc = "Motes gather into an arcane orb at a hand `height` px above the floor (the origin); it weaves to its target trailing a twisting ribbon and bursts into a star of light.",
	tags = ["projectile", "magic", "arcane", "missile", "spell", "directional", "one-shot"],
	size = Vector2i(208, 112),
	origin = Vector2i(24, 104),
	duration = 1.9,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"], height = 26, reach = 112, seed = 6 },
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")

	const CHARGE := 0.2
	const FLY := 0.62

	var Cc: Array
	var H: float
	var X1: float
	var R
	var ps
	var lights
	var t := 0.0
	var burst := false
	var trail := []

	func _init(o: Dictionary) -> void:
		Cc = CL.fit(o.palette, 8)
		H = o.height
		X1 = o.reach
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [CL.WHITE, Cc[6], Cc[5], Cc[4]] })
		lights = SIM.Lights.new()

	func _pos(u: float) -> Array:
		return [X1 * M.ease("inOutSine", u) + M.sin(u * PI) * 6.0, -H + M.sin(u * M.TAU * 1.5) * 9.0 * M.sin(u * PI)]

	func update(dt: float) -> void:
		t += dt
		if t < CHARGE:
			if R.chance(0.8):
				var a: float = R.range(0, M.TAU)
				var d: float = R.range(12, 26)
				var sp: float = d / 0.14
				ps.spawn(SIM.P.MOTE, M.cos(a) * d, -H + M.sin(a) * d, -M.cos(a) * sp - M.sin(a) * sp * 0.5, -M.sin(a) * sp + M.cos(a) * sp * 0.5, 0.14, R.pick([Cc[5], Cc[6], CL.WHITE]), 0.8)
		elif t < CHARGE + FLY:
			var u: float = (t - CHARGE) / FLY
			var pos := _pos(u)
			trail.append({ x = pos[0], y = pos[1], t = t })
			if R.chance(0.6):
				ps.spawn(SIM.P.MOTE, pos[0], pos[1], R.range(-50, 50), R.range(-50, 50), R.range(0.2, 0.4), R.pick([Cc[4], Cc[5], Cc[6]]), 0.7)
			if R.chance(0.25):
				ps.spawn(SIM.P.STAR, pos[0] + R.range(-3, 3), pos[1] + R.range(-3, 3), R.range(-10, 10), R.range(-10, 10), R.range(0.25, 0.5), Cc[6], R.range(0.6, 1.6))
		elif not burst:
			burst = true
			var by: float = -H
			lights.add(X1, by, 52, Cc[4], 0.95, 0.55)
			lights.add(X1, by, 22, CL.WHITE, 0.8, 0.12)
			for i in 26:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(60, 150) * (1 - 0.65 * maxf(0.0, M.sin(a)))
				ps.spawn(SIM.P.MOTE if i % 3 != 0 else SIM.P.STAR, X1, by, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.45), R.pick([Cc[5], Cc[6], CL.WHITE]), R.range(0.8, 1.8))
			for i in 18:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(110, 240) * (1 - 0.5 * maxf(0.0, M.sin(a)))
				ps.spawn(SIM.P.SPARK, X1, by, M.cos(a) * sp, M.sin(a) * sp - 30, R.range(0.12, 0.3))
			for i in 14:
				var a: float = R.range(0, M.TAU)
				var d: float = R.range(4, 22)
				ps.spawn(SIM.P.STAR, X1 + M.cos(a) * d, by + M.sin(a) * d * 0.8, 0, -R.range(2, 8), R.range(0.5, 1.1), R.pick([Cc[6], CL.WHITE, Cc[5]]), R.range(0.8, 2.6), R.range(0.05, 0.45))
		ps.update(dt)
		lights.update(dt)

	func draw(p, _t: float, _o: Dictionary) -> void:
		var now := t
		var keep := []
		for q in trail:
			if now - q.t < 0.32:
				keep.append(q)
		for i in range(1, keep.size()):
			var a: Dictionary = keep[i - 1]
			var b: Dictionary = keep[i]
			var dx: float = b.x - a.x
			var dy: float = b.y - a.y
			var l := sqrt(dx * dx + dy * dy)
			if l == 0:
				l = 1
			var nx := -dy / l
			var ny := dx / l
			var f := 0.0
			while f < 1.0:
				var tt: float = a.t + (b.t - a.t) * f
				var k := 1.0 - (now - tt) / 0.32
				var tw := M.sin(tt * 26.0)
				var w: float = 3.2 * k * absf(tw) + 0.4
				var face := tw > 0
				var x: float = a.x + dx * f
				var y: float = a.y + dy * f
				var s := -w
				while s <= w:
					var edge := absf(s) > w - 0.8
					var col: int
					if face:
						col = Cc[6] if edge else (Cc[5] if k > 0.6 else Cc[4])
					else:
						col = Cc[4] if edge else Cc[2]
					p.dot(x + nx * s, y + ny * s, col, 1.0 if k > 0.35 else k / 0.35)
					s += 0.5
				f += 0.5 / l
			if i % 3 == 0:
				p.glow(b.x, b.y, 6, Cc[4], 0.25 * (1.0 - (now - b.t) / 0.32))
		ps.draw(p)
		if t < CHARGE + FLY:
			var k: float = t / CHARGE if t < CHARGE else 1.0
			var pos: Array = [0.0, -H] if t < CHARGE else _pos((t - CHARGE) / FLY)
			var r := 1.0 + 3.0 * M.ease("outBack", k)
			p.circle(pos[0], pos[1], r + 1.4, Cc[3])
			p.circle(pos[0], pos[1], r + 0.4, Cc[5])
			p.circle(pos[0] - 0.4, pos[1] - 0.4, r * 0.55, CL.WHITE)
			for i in 3:
				var a: float = t * 14.0 + (i * M.TAU) / 3.0
				p.px(pos[0] + M.cos(a) * (r + 3), pos[1] + M.sin(a) * (r + 3) * 0.6, Cc[6] if i != 0 else CL.WHITE)
			p.glow(pos[0], pos[1], 20, Cc[4], 0.65 * k)
			p.glow(pos[0], pos[1], 7, Cc[6], 0.5 * k)
		var q := t - CHARGE - FLY
		if q >= 0 and q < 0.5:
			var e := q / 0.5
			if e < 0.5:
				SIM.flare(p, X1, -H, 26 * M.pow(1 - e * 2, 1.2) + 2, 1 - e * 2, Cc)
			if e < 0.12:
				p.circle(X1, -H, 6 * (1 - e / 0.12) + 1, CL.WHITE)
			p.ring(X1, -H, 4 + 20 * M.ease("outCubic", e), maxf(1, 2.5 * (1 - e)), Cc[6] if e < 0.3 else Cc[5], minf(1.0, (1 - e) * 1.5))
			if e < 0.4:
				SIM.sparkle(p, X1, -H, 7 * (1 - e / 0.4), Cc[6], Cc[4], 0.6 * (1 - e / 0.4))
		lights.draw(p)
