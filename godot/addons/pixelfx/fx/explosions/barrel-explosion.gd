const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Barrel explosion",
	desc = "An explosive barrel shudders, its lid bulging and spitting flame, then blows: a fireball column, staves and the lid flying, burning fuel splashed over the floor.",
	tags = ["explosion", "barrel", "fire", "smoke", "debris", "ground", "one-shot"],
	size = Vector2i(300, 240),
	origin = Vector2i(150, 204),
	duration = 5.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		barrel = ["#1c0a0e", "#4a1218", "#7c1a1e", "#b02a26", "#d8483a", "#f08a70"],
		seed = 8,
	},
}

const BLOW := 0.8
const BW := 8.0
const BH := 22.0

static func draw_barrel(p, PAL: Array, x: float, y: float, k: float) -> void:
	var bulge: int = int(M.jround(k * k * 2.0))
	p.shade(x - BW - 1.0, y - BH - 3.0, x + BW + 1.0, y + 0.5, func(px: float, py: float, out) -> void:
		var dx: float = (px - x) / BW
		var v: float = (y - py) / BH
		if absf(dx) > 1.1 or v < 0.0 or v > 1.05:
			return
		var edge: bool = absf(dx) > 0.92 or v > 0.97 or v < 0.04
		if edge:
			out.c = LIB.OUTLINE
			return
		var rib: bool = absf(v - 0.33) < 0.035 or absf(v - 0.67) < 0.035
		var rib_lit: bool = absf(v - 0.31) < 0.03 or absf(v - 0.65) < 0.03
		var band: bool = v > 0.44 and v < 0.56
		var lit: float = -dx
		var i: int = 5 if lit > 0.55 else (4 if lit > 0.15 else (3 if lit > -0.35 else (2 if lit > -0.75 else 1)))
		if band:
			out.c = C.hex("#e8d8b0") if lit > 0.3 else (C.hex("#b8a888") if lit > -0.4 else C.hex("#6e6050"))
			return
		if rib:
			i = maxi(1, i - 2)
		elif rib_lit:
			i = mini(5, i + 1)
		out.c = PAL[i])
	p.ellipse(x, y - BH - bulge * 0.5, BW - 0.5, 2.2 + bulge * 0.4, func(d: float, a: float) -> int: return (PAL[4] if M.sin(a) < 0.0 else PAL[2]) if d > 0.7 else PAL[1])

static func stave(p, b: Dictionary, PAL: Array, FR: Array) -> void:
	var fade: float = minf(1.0, b.life / 0.5)
	var ca: float = M.cos(b.a)
	var sa: float = M.sin(b.a)
	var L: float = b.s
	var face: bool = M.cos(b.a * 1.7) > 0.0
	var d := -L / 2.0
	while d <= L / 2.0:
		var bow: float = (1.0 - (2.0 * d / L) * (2.0 * d / L)) * 1.2
		var x: float = b.x + ca * d - sa * bow
		var y: float = b.y + sa * d + ca * bow
		var hot: bool = b.heat > 0.3 and absf(d) > L / 2.0 - 1.0
		p.dot(x + sa, y - ca, LIB.OUTLINE, fade)
		p.dot(x, y, FR[3 if b.heat > 0.6 else 5] if hot else (PAL[4] if face else PAL[1]), fade)
		p.dot(x - sa, y + ca, PAL[2] if face else LIB.OUTLINE, fade)
		d += 0.5
	if b.heat > 0.3:
		p.glow(b.x, b.y, 6, FR[4], 0.25 * b.heat * fade)

static func draw_lid(p, PAL: Array, lid: Dictionary, a: float) -> void:
	var w: float = maxf(0.8, absf(M.cos(lid.a)) * 7.5)
	var h: float = maxf(1.2, absf(M.sin(lid.a)) * 7.5)
	var rx: float = 7.5 if lid.rest else w
	var ry: float = 1.6 if lid.rest else h
	var yoff: float = 0.5 if lid.rest else 0.0
	p.ellipse(lid.x, lid.y - yoff, rx + 0.8, ry + 0.8, LIB.OUTLINE, a)
	p.ellipse(lid.x, lid.y - yoff, rx, ry, func(d: float, an: float) -> int: return (PAL[4] if M.sin(an) < 0.0 else PAL[2]) if d > 0.65 else PAL[3], a)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/barrel-explosion.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const BLOW := 0.8
	const BW := 8.0
	const BH := 22.0

	var F: Array
	var FR: Array
	var HR: Array
	var PAL: Array
	var R
	var X0: float
	var X1: float
	var Y0: float
	var Y1: float
	var ps
	var blazes
	var lights
	var staves
	var OIL: int
	var SOOT: int
	var lid: Dictionary
	var pools := []
	var t := 0.0
	var blown := false

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 8)
		FR = LIB.fire_ramp(F)
		HR = LIB.heat_ramp(FR)
		PAL = CL.fit(o.barrel, 6)
		R = RNG.Rng.new(o.seed)
		X0 = -SELF.META.origin[0] + 3
		X1 = SELF.META.size[0] - SELF.META.origin[0] - 3
		Y0 = -SELF.META.origin[1] + 3
		Y1 = SELF.META.size[1] - SELF.META.origin[1] - 3
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[6], F[5], F[3], F[2]], onLand = _on_land })
		blazes = SIM.Blazes.new(ps)
		lights = SIM.Lights.new()
		staves = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		OIL = CL.hex("#221a22")
		SOOT = CL.hex("#1f1a24")
		lid = { x = 0.0, y = -BH, vx = 0.0, vy = 0.0, a = 0.0, va = 0.0, on = false, rest = false }

	func _on_land(x: float, y: float) -> void:
		blazes.add(x, y - 0.25, R.range(1.2, 2.2), R.range(0.6, 1.0))

	func blow() -> void:
		blown = true
		var y: float = -BH * 0.5
		lights.add(0, y - 20.0, 90, CL.mix(F[3], F[6], 0.45), 0.85, 0.9)
		lights.add(0, y, 44, CL.WHITE, 0.7, 0.09)
		for i in 5:
			ps.spawn(SIM.P.FIRE, R.range(-3.0, 3.0), y + R.range(-3.0, 3.0), R.range(-20.0, 20.0), R.range(-40.0, -10.0), R.range(0.18, 0.28), 0, R.range(9.0, 12.0))
		for i in 30:
			var a: float = R.range(-PI - 0.15, 0.15)
			var d: float = R.range(0.0, 8.0)
			var sp: float = R.range(50.0, 190.0)
			ps.spawn(SIM.P.FIRE, M.cos(a) * d, y + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.8 - 40.0, R.range(0.55, 1.05), 0, R.range(5.0, 10.0), 0, (SIM.PF.SMOKES | SIM.PF.BIG) if R.chance(0.5) else 0)
		for i in 12:
			ps.spawn(SIM.P.FIRE, R.range(-6.0, 6.0), y - R.range(0.0, 10.0), R.range(-14.0, 14.0), -R.range(170.0, 300.0), R.range(0.7, 1.15), 0, R.range(6.0, 10.0), R.range(0.0, 0.12), (SIM.PF.SMOKES | SIM.PF.BIG) if R.chance(0.7) else 0)
		for i in 12:
			var a: float = R.range(-PI, 0.0)
			var d: float = R.range(4.0, 16.0)
			ps.spawn(SIM.P.SMOKE, M.cos(a) * d, y + M.sin(a) * d, M.cos(a) * 30.0, -R.range(30.0, 90.0), R.range(1.6, 2.6), SOOT, R.range(8.0, 13.0), R.range(0.1, 0.4), SIM.PF.BIG)
		for i in 90:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(160.0, 400.0)
			ps.spawn(SIM.P.SPARK, 0, y, M.cos(a) * sp, M.sin(a) * sp - 70.0, R.range(0.2, 0.6))
		for i in 40:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(30.0, 140.0)
			ps.spawn(SIM.P.EMBER, M.cos(a) * 8.0, y + M.sin(a) * 8.0, M.cos(a) * sp, M.sin(a) * sp - 70.0, R.range(1.2, 2.6), F[3])
		for i in 14:
			var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
			var sp: float = R.range(120.0, 300.0)
			ps.spawn(SIM.P.BRAND, R.range(-4.0, 4.0), y, M.cos(a) * sp, M.sin(a) * sp, R.range(0.8, 1.4))
		for i in 9:
			var side: int = 1 if i % 2 != 0 else -1
			var a: float = -PI / 2.0 + side * R.range(0.25, 1.15)
			var sp: float = R.range(170.0, 330.0)
			staves.add({ kind = SIM.B.CHUNK, x = side * R.range(2.0, 6.0), y = -R.range(4.0, BH - 4.0), vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 1, drag = 0.5, bounce = 0.35, life = R.range(3.0, 3.8), a = R.range(0.0, M.TAU), va = R.range(-16.0, 16.0), s = R.range(9.0, 13.0), heat = R.range(0.4, 0.9) })
		lid.on = true
		lid.x = 0.0
		lid.y = -BH
		lid.vx = R.range(-40.0, 40.0)
		lid.vy = -R.range(430.0, 480.0)
		lid.a = 0.0
		lid.va = R.sign_r() * R.range(10.0, 14.0)
		for i in 7:
			var x: float = R.range(-34.0, 34.0)
			pools.append({ x = x, w = R.range(5.0, 10.0) })
			blazes.add(x, -0.25, R.range(2.2, 3.0), R.range(0.8, 1.3))
		for i in 12:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, s * R.range(0.0, 10.0), -R.range(1.0, 4.0), s * R.range(80.0, 220.0), -R.range(2.0, 12.0), R.range(1.1, 1.8), CL.hex("#7d7280"), R.range(6.0, 9.0), R.range(0.0, 0.05), SIM.PF.BIG)
		for i in 60:
			var u: float = R.range(-1.0, 1.0)
			var a: float = -PI / 2.0 + u * 0.7
			var sp: float = R.range(120.0, 330.0) * (1.0 - 0.4 * absf(u))
			ps.spawn(SIM.P.GRIT, u * 6.0, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1.1, 1.9), R.pick([CL.hex("#5a4f6b"), CL.hex("#3e3650"), CL.hex("#776c88")]), 2.0 if R.chance(0.4) else 1.0)

	func update(dt: float) -> void:
		t += dt
		if not blown:
			var k: float = t / BLOW
			if R.chance((6.0 + 30.0 * k * k) * dt):
				var s: int = R.sign_r()
				ps.spawn(SIM.P.FIRE, s * R.range(4.0, 7.0), -BH + 1.0, s * R.range(20.0, 60.0), -R.range(20.0, 60.0), R.range(0.15, 0.3), 0, R.range(1.5, 3.0))
				ps.spawn(SIM.P.SPARK, s * 6.0, -BH + 1.0, s * R.range(40.0, 140.0), -R.range(20.0, 120.0), R.range(0.1, 0.25))
			if R.chance(10.0 * dt):
				ps.spawn(SIM.P.SMOKE, R.range(-5.0, 5.0), -BH, R.range(-8.0, 8.0), -R.range(15.0, 35.0), R.range(0.8, 1.3), 0, R.range(2.5, 4.0))
			if t >= BLOW:
				blow()
		if lid.on and not lid.rest:
			lid.vy += 950.0 * dt
			lid.vx -= lid.vx * 0.4 * dt
			lid.x += lid.vx * dt
			lid.y += lid.vy * dt
			lid.a += lid.va * dt
			if lid.y >= -1.0 and lid.vy > 0.0:
				for i in 6:
					ps.spawn(SIM.P.SPARK, lid.x, -1, R.range(-90.0, 90.0), -R.range(40.0, 140.0), R.range(0.1, 0.25))
				for i in 5:
					ps.spawn(SIM.P.DUST, lid.x + R.range(-4.0, 4.0), -0.5, R.sign_r() * R.range(15.0, 60.0), -R.range(4.0, 18.0), R.range(0.35, 0.7), CL.hex("#7d7280"), R.range(1.8, 3.0))
				lid.y = -1.0
				if lid.vy > 160.0:
					lid.vy *= -0.3
					lid.vx *= 0.5
					lid.va *= 0.5
				else:
					lid.rest = true
					lid.a = PI / 2.0
		staves.update(dt)
		for i in range(staves.list.size() - 1, -1, -1):
			var b: Dictionary = staves.list[i]
			if b.x < X0 + 8 or b.x > X1 - 8:
				staves.list.remove_at(i)
			elif b.heat > 0.0:
				b.heat = maxf(0.0, b.heat - dt * 0.35)
		blazes.update(dt)
		ps.update(dt)
		LIB.cull(ps, X0, Y0, X1, Y1)
		LIB.fade_edges(ps, X0, X1, 24.0, Y1)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		if blown:
			var u: float = t - BLOW
			var out: float = 1.0 - M.smooth(SELF.META.duration - BLOW - 1.0, SELF.META.duration - BLOW - 0.2, u)
			LIB.scorch(p, HR, u, 30.0, 2.2, out, 3)
			var left: float = 1.0 - M.smooth(1.6, 3.4, u)
			if left > 0.0:
				for q in pools:
					for x in range(int(floor(-q.w * left)), int(ceil(q.w * left)) + 1):
						var e: float = absf(x) / (q.w * left + 0.01)
						p.dot(q.x + x, 1, F[4] if RNG.rand(int(floor(q.x + x)), int(floor(t * 12.0))) < 0.25 else OIL, out * (1.0 if e < 0.8 else 0.6))
						if e < 0.6:
							p.dot(q.x + x, 2, OIL, out * 0.8)
			var k: float = u / 0.45
			if k < 1.0:
				SIM.band(p, 0, 0.5, 100.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 4.5 * (1.0 - k)), 1.15 - k, [CL.hex("#4a3f69"), CL.hex("#6e6390"), F[3], F[6]], func(g: float) -> bool: return M.sin(g) < 0.0)
		LIB.draw_ps(p, ps, "back", FR)
		blazes.drawBack(p)

	func draw(p, t2: float, o: Dictionary) -> void:
		if not blown:
			var k: float = t / BLOW
			var jx: float = M.sin(t * 70.0) * k * k * 1.4
			var jy: float = absf(M.sin(t * 53.0)) * k * k * 0.8
			SELF.draw_barrel(p, PAL, jx, -jy, k)
			p.glow(0, -BH, 10.0 + 8.0 * k, F[4], 0.25 + 0.35 * k * k * (0.6 + 0.4 * M.sin(t * 40.0)))
		else:
			var u: float = t - BLOW
			var k: float = u / 0.45
			if k < 1.0:
				SIM.band(p, 0, 0.5, 100.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 4.5 * (1.0 - k)), 1.15 - k, [CL.hex("#4a3f69"), CL.hex("#6e6390"), F[3], F[6]], func(g: float) -> bool: return M.sin(g) >= 0.0)
		LIB.draw_ps(p, ps, "front", FR)
		for b in staves.list:
			SELF.stave(p, b, PAL, FR)
		if lid.on:
			SELF.draw_lid(p, PAL, lid, minf(1.0, (SELF.META.duration - t) / 0.4))
		if blown:
			var u: float = t - BLOW
			if u < 0.08:
				var k2: float = 1.0 - u / 0.08
				var r: float = 18.0 * (0.85 + 0.15 * k2)
				var y: float = -BH * 0.5
				p.circle(0, y, r + 1.4, F[2])
				p.circle(0, y, r, F[6] if k2 > 0.45 else F[5])
				p.circle(0, y, r * 0.6, CL.WHITE if k2 > 0.45 else F[6])
			if u < 0.22:
				SIM.flare(p, 0, -BH * 0.5, 54.0 * M.pow(1.0 - u / 0.22, 1.4), 1.0 - u / 0.22, F)
			LIB.pool(p, 0, 1, 90.0, 14.0, F[3], 0.5 * maxf(0.0, 1.0 - u / 0.7) + 0.22 * (1.0 - M.smooth(1.6, 3.4, u)))
		lights.draw(p)
