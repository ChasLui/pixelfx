const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Damage number",
	desc = "A red -27 punches out of a hit spark, white for a frame, arcs up, lands with a squash and a little hop, then fades as it lifts away.",
	tags = ["ui", "damage", "number", "combat", "text", "hit", "one-shot"],
	size = Vector2i(76, 68),
	origin = Vector2i(30, 52),
	duration = 1.05,
	loop = false,
	fps = 30,
	bg = "dark",
	options = { palette = ["#1a0508", "#4a0b12", "#8c1420", "#d42a2e", "#ff5a4a", "#ff9a86", "#ffd8cc", "#ffffff"], text = "-27", seed = 2 },
}

const LAND := -8.0
const FADE := 0.84

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/damage-number.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const LAND := -8.0
	const FADE := 0.84

	var PAL: Array
	var R
	var word: Dictionary
	var ps
	var lights
	var n: Dictionary
	var spikes := []
	var t := 0.0
	var hit := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		word = L.spell(str(o.text))
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[4], PAL[2]] })
		lights = SIM.Lights.new()
		n = { x = 0.0, y = LAND, vx = 34.0, vy = -175.0, sq = 0.0, hops = 0 }
		for i in 9:
			spikes.append([(i / 9.0) * M.TAU + R.range(-0.2, 0.2), R.range(8, 14)])

	func update(dt: float) -> void:
		t += dt
		if not hit:
			hit = true
			lights.add(0, -4, 30, PAL[5], 0.7, 0.25)
			lights.add(0, -4, 14, C.WHITE, 0.6, 0.08)
			for i in 9:
				var an: float = R.range(-PI * 0.95, -0.05) + (PI * 0.08 if i % 2 else 0.0)
				var sp: float = R.range(90, 200)
				ps.spawn(SIM.P.SPARK, 0, -4, M.cos(an) * sp, M.sin(an) * sp, R.range(0.1, 0.25))
		if n.hops < 2:
			n.vy += 900.0 * dt
			n.vx -= n.vx * 2.0 * dt
			n.x += n.vx * dt
			n.y += n.vy * dt
			if n.y >= LAND and n.vy > 0:
				n.y = LAND
				n.sq = 1.0
				n.hops += 1
				n.vy = -n.vy * 0.36 if n.hops < 2 else 0.0
				if n.hops == 1:
					for s in [-1, 1]:
						ps.spawn(SIM.P.STAR, n.x + s * 14, LAND + R.range(-2, 1), s * R.range(15, 35), -R.range(5, 20), R.range(0.2, 0.35), PAL[6], R.range(0.5, 1.2))
		n.sq = maxf(0.0, n.sq - dt / 0.09)
		ps.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < 0.07:
			var big := t < 0.035
			for i in spikes.size():
				var an: float = spikes[i][0]
				var Lg: float = spikes[i][1]
				var l: float = Lg * (1.0 if big else 1.3)
				var ca := M.cos(an)
				var sa := M.sin(an)
				if big:
					p.line(-sa, -4 + ca, ca * l * 0.7 - sa, -4 + sa * l * 0.7 + ca, PAL[4])
					p.line(sa, -4 - ca, ca * l * 0.7 + sa, -4 + sa * l * 0.7 - ca, PAL[4])
				p.line(ca * (0.0 if big else l * 0.45), -4 + sa * (0.0 if big else l * 0.45), ca * l, -4 + sa * l, C.WHITE if big else (PAL[6] if i % 2 else PAL[5]))
			if big:
				p.circle(0, -4, 3.2, C.WHITE)
		elif t < 0.16:
			SIM.sparkle(p, 0, -4, 5 * (1 - (t - 0.07) / 0.09), C.WHITE, PAL[5], 0.6)
		var rk := t / 0.22
		if rk < 1:
			p.ring(0, -4, 3 + 10 * M.ease("outCubic", rk), maxf(1.0, 2 * (1 - rk)), C.WHITE if rk < 0.4 else PAL[5], 1.2 - rk)
		ps.draw(p)
		var out: float = M.seg(t, FADE, SELF.META.duration - 0.04)
		if out < 1:
			var s: float = 2 + 1.4 * M.exp(-t * 22) * M.cos(t * 30)
			var sx := s
			var sy := s
			if n.sq > 0:
				sx = s * (1 + 0.18 * n.sq)
				sy = s * (1 - 0.2 * n.sq)
			elif n.hops < 2 and abs(n.vy) > 120:
				sx = s * 0.92
				sy = s * 1.1
			var W: float = word.w * sx
			var H: float = 7 * sy
			var x0: float = n.x - W / 2
			var y0: float = n.y - H - 6 * M.ease("inQuad", out)
			var flash: float = 1.0 if t < 0.035 else (0.4 if t < 0.07 else 0.0)
			var items := []
			for lt in word.letters:
				if lt.g == null:
					continue
				items.append({ g = lt.g, x = x0 + lt.x * sx, y = y0, sx = sx, sy = sy, flash = flash, a = 1 - out })
			L.draw_word(p, items, { fill = [PAL[3], PAL[3], PAL[4], PAL[5]], edge = PAL[6], under = PAL[2], outline = PAL[0], shadow = C.scale(PAL[0], 0.5) })
			p.glow(n.x, y0 + H / 2, 18, PAL[4], 0.3 * (1 - out) + (0.4 * (1 - t / 0.1) if t < 0.1 else 0.0))
		lights.draw(p)
