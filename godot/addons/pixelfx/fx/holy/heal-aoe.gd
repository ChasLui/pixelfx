extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Healing ring",
	desc = "A seed of green light sinks into the floor and a soft ring rolls out from it; the floor glows where it passes and plus signs sprout and float up.",
	tags = ["holy", "heal", "aoe", "ring", "plus", "ground", "one-shot"],
	size = Vector2i(256, 136),
	origin = Vector2i(128, 104),
	duration = 2.9,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#0e2a24", "#14472f", "#1d6e3a", "#2f9a45", "#5cc654", "#a0e46c", "#dcffb4", "#ffffff"], reach = 104, seed = 6 },
}

const SY := 0.2
const SEED := 0.3
const ROLL := 1.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/holy/heal-aoe.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

	const SY := 0.2
	const SEED := 0.3
	const ROLL := 1.0

	var PAL: Array
	var REACH: float
	var R
	var ps
	var lights
	var sites := []
	var riders := []
	var t := 0.0
	var released := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		REACH = o.reach
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]] })
		lights = SIM.Lights.new()
		for i in 26:
			var a: float = R.range(0.0, M.TAU)
			var d: float = REACH * sqrt(R.range(0.04, 0.92))
			var big := i % 5 < 2
			var L := (3 + (1 if i % 5 == 0 else 0)) if big else (1 if i % 5 == 2 else 2)
			sites.append({ x = M.cos(a) * d, z = M.sin(a) * d, t0 = _passed(d) + R.range(0.0, 0.06), rise = R.range(18.0, 34.0), life = R.range(0.9, 1.3), sway = R.range(0.0, M.TAU), L = L, thick = 3 if big else 1, popped = false })
		for i in 14:
			riders.append({ a = (float(i) / 14.0) * M.TAU + R.range(-0.2, 0.2), w = R.range(0.6, 1.1) * (1.0 if i % 2 else -1.0) })

	func _front(tt: float) -> float:
		return 0.0 if tt < SEED else REACH * M.ease("outCubic", M.seg(tt, SEED, SEED + ROLL))

	func _passed(d: float) -> float:
		return SEED + ROLL * (1.0 - M.pow(1.0 - minf(0.999, d / REACH), 1.0 / 3.0))

	func _wash(p) -> void:
		var fr := _front(t)
		if fr < 2.0 or t > 2.6:
			return
		if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
			var nat = p._get_nat()
			if nat != null:
				var sp: int = nat.holy_heal_aoe_wash(p.L, p.frame.light_x0, p.frame.light_x1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade * p.lightK, fr, SY, t, SEED, ROLL, REACH, int(PAL[4]))
				if sp >= 0:
					var ly0 := sp & 0xFFFF
					var ly1 := sp >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				return
		p.shade(-fr - 1.0, -fr * SY - 1.0, fr + 1.0, fr * SY + 1.0, func(x: float, y: float, out) -> void:
			var d := sqrt(x * x + (y / SY) * (y / SY))
			if d > fr:
				return
			var k := M.exp(-(t - _passed(d)) / 0.35) * M.smooth(fr, fr - 6.0, d) * (1.0 - M.smooth(1.4, 1.9, t))
			if k < 0.04:
				return
			out.l = PAL[4]
			out.k = 0.32 * k)

	func _ring(p, back: bool) -> void:
		if t < SEED:
			return
		var u := M.seg(t, SEED, SEED + ROLL + 0.25)
		var fr := _front(t)
		var k := 1.0 if u < 0.7 else (1.0 - u) / 0.3
		if k <= 0.0:
			return
		var keep = (func(g: float) -> bool: return M.sin(g) < 0.0) if back else (func(g: float) -> bool: return M.sin(g) >= 0.0)
		SIM.band_half(p, 0.0, 0.0, fr, SY, maxf(2.0, 7.0 * (1.0 - u * 0.7)), k, PAL.slice(2), -1 if back else 1, t < SEED + 0.08)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			p._get_nat().khss_holy_heal(p.C, PackedInt32Array(PAL), PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, 1 if back else 0, int(C.WHITE), int(PAL[6]), 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, 0.0, fr + 1.0, (fr + 1.0) * SY, k * (0.7 if back else 1.0), 0.3]))
		else:
			LIB.oval(p, 0.0, 0.0, fr + 1.0, (fr + 1.0) * SY, func(g: float) -> int: return C.WHITE if M.sin(g) > 0.3 else PAL[6], k * (0.7 if back else 1.0), keep)
		var n := int(ceil(fr * 0.9))
		for j in n:
			var g := (float(j) / n) * M.TAU
			var near := M.sin(g) >= 0.0
			if near == back or RNG.rand(j, int(floor(t * 20.0))) > 0.45:
				continue
			var x := M.cos(g) * fr
			var y := M.sin(g) * fr * SY
			var h: float = (1.0 + RNG.rand(j, 7) * 4.0) * k * (1.0 if near else 0.6)
			var i := 1
			while i <= h:
				p.dot(x, y - i, C.WHITE if i > h - 1 else PAL[6], k * (1.2 - i / (h + 1.0)))
				i += 1
		for r in riders:
			var g: float = r.a + r.w * (t - SEED) * 2.2
			var near := M.sin(g) >= 0.0
			if near == back:
				continue
			var x := M.cos(g) * fr
			var y := M.sin(g) * fr * SY
			if near:
				SIM.sparkle(p, x, y - 1.0, 2.0 + (1.0 if M.sin(t * 9.0 + r.a * 5.0) > 0.3 else 0.0), C.WHITE, PAL[6], 0.35 * k)
			else:
				p.dot(x, y, PAL[6], k)
		if not back:
			for i in 8:
				var g := (float(i) / 8.0) * M.TAU
				p.glow(M.cos(g) * fr, M.sin(g) * fr * SY - 2.0, 16.0, PAL[4], 0.22 * k)

	func _sprouts(p, back: bool) -> void:
		for s in sites:
			var a: float = t - s.t0
			if a < 0.0 or a > s.life or (s.z < 0.0) != back:
				continue
			var u: float = a / s.life
			var h: float = s.rise * M.ease("outCubic", u)
			var x: float = s.x + M.sin(a * 4.0 + s.sway) * 1.5 * u
			var y: float = s.z * SY - 2.0 - h
			var pop := M.ease("outBack", M.clamp(a / 0.12), 2.6)
			var end: float = s.life - 0.15
			var L := maxi(1, int(M.jround(s.L * pop - (1.0 if back else 0.0))))
			if a < 0.04:
				SIM.sparkle(p, x, y, 3.0, C.WHITE, PAL[6], 0.5)
			elif a < end:
				LIB.plus(p, x, y, L, (1 if L < 3 else int(s.thick)) if back else int(s.thick), PAL.slice(0, 7) if back else PAL, 0.8 if back else 1.0, (not back) and M.sin(a * 12.0 + s.sway * 3.0) > 0.8)
			else:
				var v: float = (a - end) / 0.15
				for e in [[1, 1], [1, -1], [-1, 1], [-1, -1]]:
					p.dot(x + e[0] * (2.0 + v * 5.0), y + e[1] * (2.0 + v * 5.0) - v * 2.0, C.WHITE if v < 0.4 else PAL[6], 1.0 - v)
			if u < 0.5:
				var j := 1.0
				while j < h * (1.0 - u * 2.0):
					p.dot(s.x, s.z * SY - 2.0 - h + j + 3.0, PAL[5], (1.0 - j / h) * (1.0 - u * 2.0) * (0.5 if back else 0.8))
					j += 1.5
			p.glow(x, y, 7.0 + L * 2.0, PAL[5], (0.2 if back else 0.34) * (1.0 if a < end else 1.0 - (a - end) / 0.15))

	func update(dt: float) -> void:
		t += dt
		if t < SEED - 0.04 and R.chance(0.7):
			var a: float = R.range(0.0, M.TAU)
			var D: float = R.range(24.0, 48.0)
			var x := M.cos(a) * D
			var y: float = M.sin(a) * D * SY - R.range(1.0, 8.0)
			var T2: float = R.range(0.16, 0.24)
			var l := sqrt(x * x + (y + 3.0) * (y + 3.0))
			if l == 0.0:
				l = 1.0
			var v := (l * 3.0) / (M.exp(3.0 * T2) - 1.0)
			ps.spawn(SIM.P.STREAK, x, y, (-x / l) * v, ((-3.0 - y) / l) * v, T2, PAL[6] if R.chance(0.5) else PAL[5])
		if not released and t >= SEED:
			released = true
			lights.add(0.0, -16.0, 76.0, PAL[5], 0.85, 0.55)
			lights.add(0.0, -6.0, 28.0, C.WHITE, 0.8, 0.12)
			for i in 10:
				var x: float = R.range(-2.0, 2.0)
				var y: float = -R.range(2.0, 10.0)
				var vx: float = R.range(-25.0, 25.0)
				var vy: float = -R.range(80.0, 170.0)
				var life: float = R.range(0.3, 0.6)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.MOTE, x, y, vx, vy, life, col, R.range(0.6, 1.0))
			for i in 16:
				var a: float = R.range(PI * 1.05, PI * 1.95)
				var sp: float = R.range(40.0, 120.0)
				var life: float = R.range(0.4, 0.8)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.STAR, 0.0, -3.0, M.cos(a) * sp, M.sin(a) * sp, life, col, R.range(0.6, 2.0))
		for s in sites:
			if not s.popped and t >= s.t0:
				s.popped = true
				for i in 3:
					var x: float = s.x + R.range(-3.0, 3.0)
					var y: float = s.z * SY - 1.0
					var vx: float = R.range(-10.0, 10.0)
					var vy: float = -R.range(15.0, 40.0)
					var life: float = R.range(0.3, 0.6)
					var col: int = C.WHITE if R.chance(0.5) else PAL[6]
					ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, R.range(0.5, 1.2), 0.0, 4 if s.z < 0.0 else 0)
		if t > SEED + 0.1 and t < 1.9 and R.chance(0.35):
			var fr := _front(t)
			var a: float = R.range(0.0, M.TAU)
			var d: float = fr * sqrt(R.next())
			ps.spawn(SIM.P.EMBER, M.cos(a) * d, M.sin(a) * d * SY - 1.0, R.range(-5.0, 5.0), -R.range(10.0, 30.0), R.range(0.5, 1.0), PAL[5], 1.0, 0.0, 4 if M.sin(a) < 0.0 else 0)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		_wash(p)
		_ring(p, true)
		_sprouts(p, true)
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		_ring(p, false)
		if t < SEED:
			var k := t / SEED
			SIM.sparkle(p, 0.0, -3.0, 2.0 + 4.0 * k * k, C.WHITE, PAL[6], 0.3 + 0.4 * k)
			p.glow(0.0, -3.0, 10.0 + 16.0 * k, PAL[4], 0.5 * k)
		elif t < SEED + 0.2:
			SIM.flare(p, 0.0, -3.0, 22.0 * M.pow(1.0 - (t - SEED) / 0.2, 1.5), 1.0 - (t - SEED) / 0.2, PAL.slice(3))
		var g := M.seg(t, SEED, SEED + 0.5)
		if g > 0.0 and g < 1.0:
			var top := -4.0 - 46.0 * M.ease("outCubic", minf(1.0, g * 2.2)) - 10.0 * g
			var bot := -2.0 - 50.0 * M.ease("inQuad", M.seg(g, 0.35, 1.0))
			var w := 1.0 + 2.4 * (1.0 - g)
			if bot - top > 2.0:
				p.beam(0.0, bot, 0.0, top, w * 2.0, func(u: float, v: float) -> int: return C.WHITE if v < 0.45 else (PAL[5] if u > 0.8 else PAL[6]))
				p.glow_line(0.0, bot, 0.0, top, 12.0, PAL[5], 0.55 * (1.0 - g))
				SIM.sparkle(p, 0.0, top, 4.0 * (1.0 - g) + 1.0, C.WHITE, PAL[6], 0.5 * (1.0 - g))
		_sprouts(p, false)
		ps.draw(p, "front")
		lights.draw(p)
