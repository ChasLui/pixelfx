extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Smite",
	desc = "A glint marks the spot, then a bolt of light drops like a hammer: a white flash, a shockwave over the floor, stone chips flying and cracks that glow and cool.",
	tags = ["holy", "smite", "strike", "impact", "light", "ground", "one-shot"],
	size = Vector2i(224, 176),
	origin = Vector2i(112, 148),
	duration = 2.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"], stone = "#5a5066", seed = 9 },
}

const TOP := -148.0
const SY := 0.38
const MARK := 0.42
const HIT := 0.54
const LEN := 44.0

static var OUTLINE: int = C.hex("#1a1422")

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/holy/smite.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const SH = preload("res://addons/pixelfx/core/shapes.gd")
	const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

	const TOP := -148.0
	const SY := 0.38
	const MARK := 0.42
	const HIT := 0.54
	const LEN := 44.0

	var PAL: Array
	var st: Array
	var dust: int
	var R
	var ps
	var chips
	var lights
	var cracks := []
	var t := 0.0
	var hit := false

	func _chip(p, b: Dictionary) -> void:
		var r: float = 0.6 + b.s * 0.7
		var fade := minf(1.0, b.life / 0.5)
		var lx := M.cos(b.a) * r * 0.4
		var ly := M.sin(b.a) * r * 0.4
		p.shade(b.x - r - 1.0, b.y - r - 1.0, b.x + r + 1.0, b.y + r + 1.0, func(x: float, y: float, out) -> void:
			var dx: float = x - b.x
			var dy: float = y - b.y
			var d: float = sqrt(dx * 1.2 * (dx * 1.2) + dy * dy)
			if d > r + 0.9:
				return
			var lit: float = dx * lx + dy * ly
			out.c = SELF.OUTLINE if d > r else (st[3] if lit < -0.3 else (st[1] if lit > 0.5 else st[2]))
			out.a = fade)

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		var s0: int = C.hex(o.stone)
		st = [C.scale(s0, 0.5), C.scale(s0, 0.75), s0, C.mix(C.scale(s0, 1.4), C.WHITE, 0.1)]
		dust = C.mix(s0, C.hex("#8a8094"), 0.4)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[3]] })
		chips = SIM.Bits.new({ ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		for i in 7:
			var a: float = 0.12 + (float(i) / 6.0) * (PI - 0.24) + R.range(-0.12, 0.12)
			var L: float = R.range(30.0, 54.0) * (0.6 if absf(M.sin(a)) > 0.7 else 1.0)
			var raw: Array = SH.bolt(R, 0.0, 0.0, M.cos(a) * L, M.sin(a) * L, { jag = 0.28, depth = 4 })
			var pts := []
			for q in raw:
				pts.append([q[0], q[1] * SY])
			var fork = null
			if pts.size() > 6:
				var mid: Array = pts[int(floor(pts.size() * 0.5))]
				var fx1: float = mid[0] + M.cos(a + R.sign_r() * 0.7) * L * 0.35
				var fy1: float = mid[1] + M.sin(a + R.sign_r() * 0.7) * L * 0.35 * SY
				fork = SH.bolt(R, mid[0], mid[1], fx1, fy1, { jag = 0.3, depth = 3 })
			cracks.append({ pts = pts, fork = fork, L = L, cool = R.range(1.6, 2.1) })

	func _tip_y(tt: float) -> float:
		return M.lerp(TOP - 6.0, 0.0, M.ease("inCubic", M.seg(tt, MARK, HIT)))

	func _hammer(p) -> void:
		if t < MARK or t >= HIT + 0.06:
			return
		var y1: float = 0.0 if t >= HIT else _tip_y(t)
		var y0: float = maxf(TOP + 5.0, y1 - LEN * ((1.0 - (t - HIT) / 0.06) if t >= HIT else 1.0))
		var white := t >= HIT
		if y1 < TOP + 12.0:
			return
		for e in [[-5.0, 0.6], [-2.0, 0.9], [2.0, 0.8], [5.0, 0.5]]:
			var dx: float = e[0]
			var k: float = e[1]
			if y0 > TOP + 2.0:
				p.line(dx, maxf(TOP, y0 - 70.0), dx, y0, func(u: float, _v: float) -> int: return PAL[6] if u > 0.7 else PAL[4], func(u: float, _v: float) -> float: return u * k)
		if y1 - 3.0 > y0:
			p.beam(0.0, y0, 0.0, y1 - 3.0, 9.0, func(_u: float, v: float) -> int: return C.WHITE if (white or v < 0.35) else (PAL[6] if v < 0.7 else PAL[5]))
		p.beam(0.0, y1 - 6.0, 0.0, y1 - 1.0, 13.0, func(_u: float, v: float) -> int: return C.WHITE if (v < 0.6 or white) else PAL[6])
		p.glow_line(0.0, y0 + 10.0, 0.0, y1, 16.0, PAL[5], 0.6)
		p.glow(0.0, y1 - 4.0, minf(22.0, y1 - TOP - 6.0), C.WHITE, 0.5)

	func _crack(p) -> void:
		if t < HIT:
			return
		var grow := M.ease("outCubic", M.seg(t, HIT, HIT + 0.1))
		for c in cracks:
			var paths := [c.pts, c.fork] if c.fork != null else [c.pts]
			for path in paths:
				var is_main: bool = path == c.pts
				var n := maxi(1, int(M.jround((path.size() - 1) * grow)))
				for i in n:
					var p0: Array = path[i]
					var p1: Array = path[i + 1]
					var x0: float = p0[0]
					var y0: float = p0[1]
					var x1: float = p1[0]
					var y1: float = p1[1]
					var d: float = sqrt(x0 * x0 + (y0 / SY) * (y0 / SY)) / c.L
					var heat := M.clamp(1.0 - (t - HIT) / c.cool - d * 0.5)
					if heat <= 0.0:
						continue
					var col: int = C.WHITE if heat > 0.85 else (PAL[6] if heat > 0.65 else (PAL[5] if heat > 0.45 else (PAL[4] if heat > 0.3 else (PAL[3] if heat > 0.18 else PAL[2]))))
					var al := heat / 0.12 if heat < 0.12 else 1.0
					p.line(x0, y0, x1, y1, col, al)
					if d < 0.45 and is_main:
						p.line(x0, y0 + 1.0, x1, y1 + 1.0, PAL[4] if heat > 0.5 else PAL[2], al)
					if i % 2 == 0:
						p.glow(x0, y0, 10.0, PAL[4], 0.45 * heat)
		var h := M.clamp(1.0 - (t - HIT) / 1.6)
		if h > 0.0:
			LIB.oval(p, 0.0, 0.0, 5.0, 1.6, C.WHITE if h > 0.6 else (PAL[5] if h > 0.3 else PAL[3]), minf(1.0, h * 3.0))
			p.glow(0.0, 0.0, 18.0, PAL[4], 0.45 * h)

	func update(dt: float) -> void:
		t += dt
		if t < MARK and R.chance(0.25):
			var x: float = R.range(-10.0, 10.0)
			var y: float = -R.range(0.0, 18.0)
			var vx: float = 0.0
			var vy: float = -R.range(4.0, 12.0)
			var life: float = R.range(0.2, 0.4)
			var col: int = C.WHITE if R.chance(0.5) else PAL[6]
			ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, R.range(0.5, 1.2))
		if t > MARK and t < HIT and _tip_y(t) > TOP + 50.0 and R.chance(0.6):
			var ty := _tip_y(t)
			var x: float = R.sign_r() * R.range(4.0, 7.0)
			var y: float = ty - R.range(4.0, 30.0)
			var vx: float = R.range(-20.0, 20.0)
			var vy: float = -R.range(10.0, 40.0)
			var life: float = R.range(0.15, 0.3)
			ps.spawn(SIM.P.MOTE, x, y, vx, vy, life, PAL[6], 0.7)
		if not hit and t >= HIT:
			hit = true
			lights.add(0.0, -24.0, 92.0, PAL[5], 1.0, 0.6)
			lights.add(0.0, -8.0, 40.0, C.WHITE, 0.9, 0.12)
			for i in 60:
				var a: float = -PI / 2.0 + R.range(-1.25, 1.25)
				var sp: float = R.range(110.0, 280.0)
				ps.spawn(SIM.P.SPARK, R.range(-3.0, 3.0), -2.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.75))
			for i in 16:
				var a: float = -PI / 2.0 + R.range(-1.0, 1.0)
				var sp: float = R.range(60.0, 160.0)
				var x: float = R.range(-4.0, 4.0)
				var y: float = -4.0
				var life: float = R.range(0.4, 0.9)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.STAR, x, y, M.cos(a) * sp, M.sin(a) * sp, life, col, R.range(0.8, 2.4))
			for i in 14:
				var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
				var sp: float = R.range(90.0, 230.0)
				var x: float = R.range(-5.0, 5.0)
				var vx: float = M.cos(a) * sp
				var vy: float = M.sin(a) * sp
				var life: float = R.range(1.2, 1.8)
				var aa: float = R.range(0.0, M.TAU)
				var va: float = R.range(-14.0, 14.0)
				var s: int = R.int_r(1.0, 3.0)
				chips.add({ kind = SIM.B.CHUNK, x = x, y = -2.0, vx = vx, vy = vy, g = 1.0, drag = 0.4, bounce = 0.35, life = life, a = aa, va = va, s = s })
			for i in 34:
				var a: float = -PI / 2.0 + R.range(-1.0, 1.0)
				var sp: float = R.range(60.0, 220.0)
				var x: float = R.range(-4.0, 4.0)
				var y: float = -1.0
				var life: float = R.range(0.9, 1.5)
				var col: int = R.pick(st.slice(1))
				var size := 2.0 if R.chance(0.4) else 1.0
				ps.spawn(SIM.P.GRIT, x, y, M.cos(a) * sp, M.sin(a) * sp, life, col, size)
			for i in 9:
				var s: int = R.sign_r()
				var x: float = s * R.range(2.0, 10.0)
				var y: float = -R.range(1.0, 4.0)
				var vx: float = s * R.range(50.0, 130.0)
				var vy: float = -R.range(2.0, 12.0)
				var life: float = R.range(0.7, 1.2)
				var col: int = C.mix(dust, PAL[4], 0.18)
				var size: float = R.range(3.5, 6.0)
				var delay: float = R.range(0.0, 0.06)
				ps.spawn(SIM.P.SMOKE, x, y, vx, vy, life, col, size, delay, SIM.PF.BIG)
			for i in 4:
				var x: float = R.range(-4.0, 4.0)
				var y: float = -R.range(2.0, 8.0)
				var vx: float = R.range(-8.0, 8.0)
				var vy: float = -R.range(20.0, 45.0)
				var life: float = R.range(1.2, 1.8)
				var col: int = C.mix(dust, PAL[5], 0.25)
				var size: float = R.range(4.0, 6.0)
				var delay: float = R.range(0.05, 0.3)
				ps.spawn(SIM.P.SMOKE, x, y, vx, vy, life, col, size, delay)
		if t > HIT and t < HIT + 1.3 and R.chance(0.5):
			var c: Dictionary = R.pick(cracks)
			var q: Array = R.pick(c.pts)
			if R.chance(0.75):
				ps.spawn(SIM.P.EMBER, q[0], q[1] - 1.0, R.range(-8.0, 8.0), -R.range(15.0, 35.0), R.range(0.5, 0.9), PAL[5])
			else:
				var vy: float = -R.range(4.0, 12.0)
				var life: float = R.range(0.3, 0.6)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.STAR, q[0], q[1] - 2.0, 0.0, vy, life, col, R.range(0.8, 1.8))
		chips.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		_crack(p)
		ps.draw(p, "back")
		var k := M.seg(t, HIT, HIT + 0.42)
		if t >= HIT and k < 1.0:
			SIM.band(p, 0.0, 0.0, 6.0 + 84.0 * M.ease("outCubic", k), SY * 0.8, maxf(1.0, 5.0 * (1.0 - k)), 1.15 - k, PAL.slice(3), func(g: float) -> bool: return M.sin(g) < 0.0, k < 0.12)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		if t < HIT:
			var u := M.seg(t, 0.0, MARK)
			var k := M.smooth(0.0, 0.08, t)
			var spin := t * 3.0
			var rr := M.lerp(26.0, 8.0, M.ease("inOutCubic", u))
			LIB.oval(p, 0.0, 0.0, rr, rr * SY, func(g: float) -> int: return C.WHITE if M.sin(g * 4.0 + spin) > 0.0 else PAL[5], k * (0.65 + 0.35 * M.sin(t * 40.0)))
			LIB.oval(p, 0.0, 1.0, rr, rr * SY, PAL[3], k * 0.6, func(g: float) -> bool: return M.sin(g) > 0.0)
			var L := (3.0 + 8.0 * M.ease("outBack", M.clamp(t / 0.2), 2.0)) * ((1.0 + 0.6 * M.seg(t, MARK, HIT)) if t > MARK else 1.0)
			for i in 4:
				var a := spin * 0.3 + (i * PI) / 2.0
				var ln := L * 0.6 if i % 2 else L
				p.line(0.0, -2.0, M.cos(a) * ln, -2.0 + M.sin(a) * ln, func(v: float, _w: float) -> int: return C.WHITE if v < 0.4 else PAL[5], func(v: float, _w: float) -> float: return 1.2 - v)
			p.px(0.0, -2.0, C.WHITE)
			p.glow(0.0, -2.0, 14.0 + 10.0 * u, PAL[5], 0.5 * k)
			p.glow_line(0.0, TOP + 6.0, 0.0, -2.0, 5.0, PAL[4], 0.12 * u)
		_hammer(p)
		var ai := M.seg(t, HIT + 0.04, HIT + 0.55)
		if t > HIT + 0.04 and ai < 1.0:
			var w := 1.0 + 4.0 * M.pow(1.0 - ai, 2.0)
			p.beam(0.0, TOP + 4.0, 0.0, -4.0, w, func(_u: float, v: float) -> int: return C.WHITE if v < 0.5 else PAL[5], func(u: float, _v: float) -> float: return (0.3 + 0.7 * u) * (1.0 - ai * 0.5))
			p.glow_line(0.0, TOP + 16.0, 0.0, -6.0, 10.0, PAL[5], 0.4 * (1.0 - ai))
		var k := M.seg(t, HIT, HIT + 0.42)
		if t >= HIT and k < 1.0:
			SIM.band(p, 0.0, 0.0, 6.0 + 84.0 * M.ease("outCubic", k), SY * 0.8, maxf(1.0, 5.0 * (1.0 - k)), 1.15 - k, PAL.slice(3), func(g: float) -> bool: return M.sin(g) >= 0.0, k < 0.12)
		var d := M.seg(t, HIT, HIT + 0.28)
		if t >= HIT and d < 1.0:
			var r := 8.0 + 40.0 * M.ease("outCubic", d)
			p.arc(0.0, 0.0, r, maxf(1.0, 3.0 * (1.0 - d)), PI, M.TAU, func(_u: float, v: float) -> int: return C.WHITE if (d < 0.2 or v > 0.6) else PAL[5], 1.1 - d)
			var g := PI * 1.1
			while g < M.TAU - 0.2:
				p.glow(M.cos(g) * r, M.sin(g) * r, 8.0, PAL[5], 0.3 * (1.0 - d))
				g += 0.5
		if t >= HIT and t < HIT + 0.07:
			p.circle(0.0, -6.0, 16.0, C.WHITE)
			p.circle(0.0, -6.0, 19.0, PAL[6], 0.6)
		for b in chips.list:
			_chip(p, b)
		ps.draw(p, "front")
		if t >= HIT and t < HIT + 0.25:
			SIM.sparkle(p, 0.0, -8.0, 16.0 * (1.0 - (t - HIT) / 0.25), C.WHITE, PAL[5], 0.7)
		lights.draw(p)
