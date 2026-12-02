const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const N := 12
const SH := float(H) / N
const SHUT0 := 0.08
const OPEN0 := 1.02
const STEP := 0.038
const TURN := 0.42
const OSTEP := 0.03
const OTURN := 0.4
const FADE0 := 1.72
const FADE1 := 1.94

const META := {
	name = "Blinds",
	desc = "Slats catch the light edge-on, then tilt shut top to bottom, lit rims glinting as warm light squeezes through the closing gaps with dust in it; then they tilt open and fade.",
	tags = ["transition", "screen", "blinds", "slats", "light", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.0,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		palette = ["#1a120c", "#33241a", "#5a4030", "#8a6848", "#c09a6a", "#e8cc98", "#fff0cc", "#ffffff"],
	},
}

static func slat_angle(i: float, t: float) -> float:
	if t < OPEN0:
		return (PI / 2.0) * M.ease("outBack", M.clamp((t - SHUT0 - i * STEP) / TURN), 1.6)
	return (PI / 2.0) * (1.0 - M.ease("inOutCubic", M.clamp((t - OPEN0 - i * OSTEP) / OTURN)))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/transitions/blinds.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

	var PAL: Array
	var ink: int
	var R
	var ps
	var t := 0.0
	var end: float = SELF.META.duration - 0.05

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		ink = C.hex(o.color)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]] })

	func update(dt: float) -> void:
		t += dt
		if t < SELF.FADE0 and R.chance(0.8):
			var i: int = R.int_r(0, SELF.N - 1)
			var th: float = SELF.slat_angle(i, t)
			if th > 0.2 and th < 1.45:
				var x: float = R.range(0.0, LIB.W)
				var y: float = (i + 1) * SELF.SH + R.range(-2.0, 2.0)
				var vx: float = R.range(-8.0, 8.0)
				var vy: float = -R.range(2.0, 8.0)
				var life: float = minf(R.range(0.5, 1.0), end - t)
				ps.spawn(SIM.P.EMBER, x, y, vx, vy, life, 0, 1.0)
		ps.update(dt)

	func draw(p0, tt: float, o: Dictionary) -> void:
		var p = LIB.clip_to(p0)
		var open := PackedByteArray()
		open.resize(LIB.H)
		open.fill(1)
		for i in SELF.N:
			var h: float = maxf(1.0, (SELF.SH + 1.0) * absf(M.sin(SELF.slat_angle(i, t))))
			var yc: float = (i + 0.5) * SELF.SH
			for y in range(maxi(0, int(ceil(yc - h / 2.0 - 0.5))), mini(LIB.H - 1, int(floor(yc + h / 2.0 - 0.5))) + 1):
				open[y] = 0
		for q in ps.list:
			var y: int = int(floor(q.y))
			var k: float = q.life / q.max
			if q.delay > 0.0 or y < 0 or y >= LIB.H or open[y] == 0 or q.x < 0.0 or q.x >= LIB.W:
				continue
			var tw: bool = fmod(q.seed, 1.0) < 0.3 and M.sin(t * 14.0 + q.seed) > 0.0
			p0.px(q.x, y, C.WHITE if (tw or k > 0.5) else PAL[5])
			if tw:
				for dd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var ty: int = y + dd[1]
					if ty >= 0 and ty < LIB.H and open[ty] != 0:
						p0.px(q.x + dd[0], ty, PAL[6])
			p0.light(q.x, y, PAL[6], (0.7 if tw else 0.4) * k)
		var fade: float = 1.0 - M.clamp((t - SELF.FADE0) / (SELF.FADE1 - SELF.FADE0))
		var appear: float = M.clamp(t / SELF.SHUT0)
		for i in SELF.N:
			var th: float = SELF.slat_angle(i, t)
			var s := M.sin(th)
			var c := M.cos(th)
			var yc: float = (i + 0.5) * SELF.SH
			var h: float = maxf(1.0, (SELF.SH + 1.0) * absf(s))
			var y0: int = maxi(0, int(ceil(yc - h / 2.0 - 0.5)))
			var y1: int = mini(LIB.H - 1, int(floor(yc + h / 2.0 - 0.5)))
			var under: bool = th > PI / 2.0
			if h < 2.5:
				var k2: float = minf(appear, fade)
				if k2 <= 0.0:
					continue
				var yy: int = int(M.jround(yc - 0.5))
				LIB.rect(p0, 0, yy, LIB.W, 1, PAL[6] if k2 > 0.66 else (PAL[4] if k2 > 0.33 else PAL[2]))
				if h >= 1.5 and yy + 1 < LIB.H:
					LIB.rect(p0, 0, yy + 1, LIB.W, 1, PAL[3] if k2 > 0.5 else PAL[1])
				var x: int = 0
				while x < LIB.W:
					p0.light(x, yy, PAL[5], 0.18 * k2)
					x += 2
				continue
			var lit: float = 0.0 if under else c
			for y in range(y0, y1 + 1):
				var r: int = y - y0
				var v: float = float(r) / maxf(1.0, float(y1 - y0))
				var f: float = lit * (1.0 - v * 0.8)
				var col: int
				if r == 0:
					col = C.WHITE if lit > 0.55 else (PAL[6] if lit > 0.3 else (PAL[4] if lit > 0.12 else ink))
				elif r == 1:
					col = PAL[5] if lit > 0.45 else (PAL[3] if lit > 0.2 else ink)
				elif y == y1:
					col = ink
				else:
					col = PAL[3] if f > 0.55 else (PAL[2] if f > 0.35 else (PAL[1] if f > 0.15 else ink))
				LIB.rect(p0, 0, y, LIB.W, 1, col)
				if r == 0 and lit > 0.12:
					var x: int = 0
					while x < LIB.W:
						p0.light(x, y, PAL[5], 0.35 * lit)
						x += 2
			var gap: float = SELF.SH - h
			if gap > 0.5 and th > 0.12 and not under:
				var k3: float = (0.2 + 0.45 * M.pow(1.0 - gap / SELF.SH, 1.5)) * minf(1.0, th / 0.4)
				var gy: int = y1 + 1
				for y in range(gy, mini(LIB.H, gy + int(ceil(gap)))):
					var v: float = (y - gy + 0.5) / gap
					var kk: float = k3 * (1.0 - absf(v - 0.5) * 1.2)
					if kk > 0.01:
						for x in LIB.W:
							p0.light(x, y, PAL[6], kk)
							p0.light(x, y, PAL[4], kk * 0.5)
			var u: float = M.clamp((t - SELF.SHUT0 - i * SELF.STEP) / SELF.TURN) if t < SELF.OPEN0 else M.clamp((t - SELF.OPEN0 - i * SELF.OSTEP) / SELF.OTURN)
			if lit > 0.3 and u > 0.05 and u < 0.95:
				LIB.glint(p, LIB.W * (u if t < SELF.OPEN0 else 1.0 - u), y0, 6.0 * M.sin(PI * u), u * 3.0, PAL[6], PAL[5])
