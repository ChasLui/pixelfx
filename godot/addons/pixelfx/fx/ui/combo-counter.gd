const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Combo counter",
	desc = "x5 COMBO rockets in on streaming speed lines, smearing, and slams to a stop: a white flash, a ring, sparks; it pulses while a timer bar drains, then whooshes out.",
	tags = ["ui", "combo", "counter", "combat", "text", "one-shot"],
	size = Vector2i(208, 100),
	origin = Vector2i(104, 50),
	duration = 1.45,
	loop = false,
	fps = 30,
	bg = "dark",
	options = { palette = ["#1a0516", "#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"], count = 5, label = "COMBO", seed = 6 },
}

const HIT := 0.1
const BEAT := 0.5
const OUT := 1.1

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/combo-counter.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const HIT := 0.1
	const BEAT := 0.5
	const OUT := 1.1
	const BS := 4
	const LS := 2
	const BASE := 12.0

	var PAL: Array
	var R
	var SHADOW: int
	var ps
	var lights
	var big: Dictionary
	var lab: Dictionary
	var W: float
	var X0: float
	var spikes := []
	var t := 0.0
	var hit := false
	var out := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		SHADOW = C.scale(PAL[0], 0.5)
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		lights = SIM.Lights.new()
		big = L.spell("x" + str(int(M.jround(o.count))))
		lab = L.spell(str(o.label))
		W = big.w * BS + 4 + lab.w * LS
		X0 = -W / 2
		for i in 10:
			spikes.append([(i / 10.0) * M.TAU + R.range(-0.15, 0.15), R.range(14, 24)])

	func x_at(tt: float) -> float:
		var t2: float = maxf(0.0, tt)
		if t2 < HIT:
			return -32 * M.pow(1 - t2 / HIT, 2.0)
		if t2 < OUT:
			return 7 * M.exp(-(t2 - HIT) * 18) * M.sin((t2 - HIT) * 34)
		var u: float = M.seg(t2, OUT, OUT + 0.2)
		return -4 * M.ease("outQuad", u / 0.3) if u < 0.3 else -4 + 24 * M.ease("inQuad", (u - 0.3) / 0.7)

	func speed_lines(p, k: float, dir: int) -> void:
		if k <= 0.02:
			return
		var f := int(floor(t * 30))
		for i in 18:
			if RNG.rand(f, i, 3) > k:
				continue
			var y := int(M.jround((RNG.rand(f, i, 1) - 0.5) * 60))
			var Lg: float = 16 + RNG.rand(f, i, 2) * 50
			var x: float = (RNG.rand(f, i, 4) - 0.5) * 190
			var x0: float = maxf(-100.0, x - Lg / 2)
			var x1: float = minf(100.0, x + Lg / 2)
			var cf := func(u: float, _v: float) -> int:
				var q: float = u if dir > 0 else 1 - u
				return C.WHITE if q > 0.75 else (PAL[6] if q > 0.35 else PAL[4])
			var af := func(u: float, _v: float) -> float:
				var q: float = u if dir > 0 else 1 - u
				return 0.6 if q < 0.25 else 1.0
			p.line(x0, y, x1, y, cf, af)
	func layout(dx: float, stretch: float, bs: float, flash: float, a: float) -> Array:
		var items := []
		var bx: float = X0 + dx - (big.w * BS * (stretch - 1)) / 2
		for lt in big.letters:
			if lt.g == null:
				continue
			items.append({ g = lt.g, x = bx + lt.x * BS * stretch, y = BASE - 7 * bs, sx = BS * stretch, sy = bs, slant = 1, flash = flash, a = a })
		var lx: float = X0 + dx + big.w * BS * stretch + 4
		for lt in lab.letters:
			if lt.g == null:
				continue
			items.append({ g = lt.g, x = lx + lt.x * LS * stretch, y = BASE - 7 * LS, sx = LS * stretch, sy = LS, slant = 0.5, flash = flash, a = a })
		return items

	func update(dt: float) -> void:
		t += dt
		if not hit and t >= HIT:
			hit = true
			lights.add(0, 0, 70, PAL[5], 0.7, 0.4)
			lights.add(-20, 0, 34, C.WHITE, 0.8, 0.1)
			for i in 26:
				var an: float = R.range(-1.2, 1.2) + (PI if R.chance(0.3) else 0.0)
				var sp: float = R.range(120, 300)
				ps.spawn(SIM.P.SPARK, R.range(-20, 20), R.range(-8, 8), M.cos(an) * sp, M.sin(an) * sp * 0.6 - 20, R.range(0.12, 0.3))
		if t > BEAT and t < OUT and R.chance(0.1):
			var x: float = X0 + R.range(0, big.w * BS)
			var y: float = BASE - R.range(0, 30)
			ps.spawn(SIM.P.STAR, x, y, R.range(-10, 10), -R.range(5, 20), R.range(0.25, 0.45), R.pick([PAL[7], PAL[6]]), 1.6 if R.chance(0.3) else 0.6)
		if not out and t >= OUT + 0.06:
			out = true
			for i in 10:
				ps.spawn(SIM.P.MOTE, R.range(-50, 30), R.range(-14, 10), R.range(220, 320), R.range(-10, 10), R.range(0.06, 0.14), R.pick([PAL[7], PAL[6]]), 1)
		ps.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var shk: Array = L.shake(t, 3, HIT, 0.25, o.seed)
		var sx: float = shk[0]
		var sy: float = shk[1]
		var lines_k: float = 1.0 if t < HIT else (maxf(0.0, 1 - (t - HIT) / 0.35) * 0.9 if t < OUT else M.seg(t, OUT + 0.04, OUT + 0.12) * (1 - M.seg(t, OUT + 0.18, OUT + 0.3)))
		speed_lines(p, lines_k, -1 if t >= OUT else 1)
		var hk := t - HIT
		if hk >= 0 and hk < 0.07:
			var cx: float = X0 + (big.w * BS) / 2.0
			var k: float = 1.0 if hk < 0.035 else 1.3
			for sp in spikes:
				var an: float = sp[0]
				var Lg: float = sp[1]
				var ca := M.cos(an) * 1.4
				var sa := M.sin(an)
				if k == 1:
					p.beam(cx, 0, cx + ca * Lg, sa * Lg, 3, func(u: float, _v: float) -> int: return C.WHITE if u < 0.5 else PAL[6])
				else:
					p.line(cx + ca * Lg * 0.5, sa * Lg * 0.5, cx + ca * Lg * k, sa * Lg * k, PAL[5])
		var rk := (t - HIT) / 0.32
		if rk > 0 and rk < 1:
			var r: float = 20 + 34 * M.ease("outCubic", rk)
			p.ellipse(sx, sy, r * 1.5, r * 0.75, C.WHITE if rk < 0.3 else PAL[5], func(d: float, _ang: float) -> float: return 1.25 - rk if d > 1 - 1.5 / (r * 0.75) else 0.0)
		ps.draw(p)
		var x := x_at(t)
		var moving := t < HIT or t > OUT + 0.06
		var stretch: float = (1.22 if t < HIT else 1.12) if moving else 1.0
		var pulse: float = M.exp(-M.pow((t - BEAT) / 0.05, 2.0))
		var flash: float = 1.0 if ((t >= HIT and t < HIT + 0.07) or pulse > 0.6) else 0.0
		var a: float = 1 - M.seg(t, OUT + 0.08, OUT + 0.2) if t > OUT else (0.5 if t < 0.035 else 1.0)
		var bs: float = BS * (1 + 0.12 * pulse)
		if moving and a > 0:
			for lag_c in [[0.03, PAL[2]], [0.015, PAL[3]]]:
				var lag: float = lag_c[0]
				var ent: Array = layout(x_at(t - lag if t < HIT else t + lag) + sx, stretch, bs, 0.0, a)
				L.draw_word(p, ent, { fill = [lag_c[1]], edge = lag_c[1], under = lag_c[1], outline = 0, shadow = 0 })
		if a > 0:
			var sh: float = M.seg(t, 0.62, 0.86)
			var items: Array = layout(x + sx, stretch, bs, flash, a)
			var shifted := []
			for it in items:
				var it2: Dictionary = it.duplicate()
				it2.y = it.y + sy
				shifted.append(it2)
			L.draw_word(p, shifted, { fill = [PAL[4], PAL[5], PAL[6], PAL[7]], edge = C.WHITE, under = PAL[3], outline = PAL[0], ow = 2, shadow = SHADOW, shine = (X0 - 10 + (W + 24) * sh) if (sh > 0 and sh < 1) else null, shineY = BASE - 28, glint = PAL[6] })
			var bk: float = M.seg(t, HIT + 0.1, HIT + 0.2) * (0.0 if t > OUT else 1.0)
			if bk > 0:
				var bw: float = W * bk
				var left: float = 1 - M.seg(t, HIT + 0.2, OUT)
				var bx: float = X0 + x + sx
				var by: float = BASE + 5 + sy
				p.rect(bx - 1, by - 1, bw + 2, 4, PAL[0])
				p.rect(bx, by, bw, 2, PAL[1])
				if left > 0:
					p.rect(bx, by, bw * left, 2, PAL[5])
					p.rect(bx, by, bw * left, 1, PAL[6])
					p.px(bx + bw * left - 1, by, C.WHITE)
		p.glow(sx - 20, 0, 60, PAL[4], 0.2 * a + (0.5 * (1 - (t - HIT) / 0.15) if (t >= HIT and t < HIT + 0.15) else 0.0) + 0.25 * pulse)
		var g := (t - 0.86) / 0.22
		if g > 0 and g < 1:
			SIM.sparkle(p, X0 + W - 2, BASE - 14, 6 * M.sin(g * PI), PAL[7], PAL[5], 0.5)
		lights.draw(p)
