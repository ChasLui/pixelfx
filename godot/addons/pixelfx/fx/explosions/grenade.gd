const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Grenade",
	desc = "A grenade is lobbed in, bounces, rolls to a stop with its fuse fizzing, shudders, then blows: a white flash, shrapnel streaks, sparks, a small fireball and a scorch.",
	tags = ["explosion", "grenade", "shrapnel", "fire", "smoke", "ground", "one-shot"],
	size = Vector2i(300, 200),
	origin = Vector2i(160, 170),
	duration = 4.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		body = ["#141a10", "#2c3a1e", "#4a5c30", "#6e8446", "#9ab06a"],
		seed = 6,
	},
}

const BLOW := 1.62
const RB := 6.2

static func fuse(g: Dictionary) -> Array:
	var ca: float = M.cos(g.a)
	var sa: float = M.sin(g.a)
	return [g.x + sa * 10.4, g.y - ca * 10.4]

static func draw_grenade(p, G: Array, x: float, y: float, a: float) -> void:
	var ca: float = M.cos(a)
	var sa: float = M.sin(a)
	var MM: Array = [C.hex("#2a2c36"), C.hex("#5e6270"), C.hex("#9a9eac"), C.hex("#d0d4de")]
	p.shade(x - 13.0, y - 13.0, x + 13.0, y + 13.0, func(px: float, py: float, out) -> void:
		var dx: float = px - x
		var dy: float = py - y
		var u: float = dx * ca + dy * sa
		var v: float = -dx * sa + dy * ca
		if v < -5.0 and v > -10.2 and absf(u) < 2.4:
			out.c = MM[0] if (v < -9.4 or absf(u) > 1.7) else (MM[3] if u < -0.6 else MM[2])
			return
		var r1: float = sqrt((u + 3.4) * (u + 3.4) + (v + 8.0) * (v + 8.0))
		if r1 < 1.9 and r1 > 0.9:
			out.c = MM[2]
			return
		if u > 2.2 and u < 3.6 and v > -8.6 and v < 2.0:
			out.c = MM[0] if u > 3.0 else MM[1]
			return
		var e: float = (u / 5.1) * (u / 5.1) + ((v - 0.6) / 6.4) * ((v - 0.6) / 6.4)
		if e > 1.2:
			return
		if e > 1.0:
			out.c = LIB.OUTLINE
			return
		var lit: float = -(dx * 0.6 + dy * 0.8) / 6.0
		var gv: bool = absf(fposmod(v + 30.0, 3.1) - 1.55) < 0.45
		var gu: bool = absf(fposmod(u + 30.0, 3.4) - 1.7) < 0.45
		var i: int = maxi(0, mini(4, int(M.jround(2.0 + lit * 1.7 - (1 if (gv or gu) else 0) + (1 if (e < 0.3 and lit > 0.3) else 0)))))
		out.c = G[i])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/grenade.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const BLOW := 1.62
	const RB := 6.2

	var F: Array
	var FR: Array
	var HR: Array
	var G: Array
	var R
	var X0: float
	var X1: float
	var Y0: float
	var Y1: float
	var ps
	var lights
	var bits
	var DUST: int
	var METAL: Array
	var g: Dictionary
	var t := 0.0
	var blown := false
	var bx := 0.0

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 8)
		FR = LIB.fire_ramp(F)
		HR = LIB.heat_ramp(FR)
		G = CL.fit(o.body, 5)
		R = RNG.Rng.new(o.seed)
		X0 = -SELF.META.origin[0] + 3
		X1 = SELF.META.size[0] - SELF.META.origin[0] - 3
		Y0 = -SELF.META.origin[1] + 3
		Y1 = SELF.META.size[1] - SELF.META.origin[1] - 3
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[6], F[5], F[3], F[2]] })
		lights = SIM.Lights.new()
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		DUST = CL.hex("#7d7280")
		METAL = [CL.hex("#3a3c46"), CL.hex("#6a6e7c"), CL.hex("#a8acb8")]
		g = { x = -140.0, y = -70.0, vx = 168.0, vy = -150.0, a = 0.0, va = -9.0, rest = false }

	func blast() -> void:
		blown = true
		bx = g.x
		var y: float = -5.0
		lights.add(bx, y - 10.0, 70, CL.mix(F[3], F[6], 0.45), 0.85, 0.5)
		lights.add(bx, y, 30, CL.WHITE, 0.7, 0.07)
		for i in 38:
			var a: float = R.range(-PI + 0.04, -0.04)
			var sp: float = R.range(380.0, 640.0)
			ps.spawn(SIM.P.MOTE, bx, y, M.cos(a) * sp, M.sin(a) * sp, R.range(0.12, 0.26), R.pick([F[7], F[6], F[5]]), R.range(0.6, 0.9))
		for i in 60:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(140.0, 360.0)
			ps.spawn(SIM.P.SPARK, bx, y, M.cos(a) * sp, M.sin(a) * sp - 60.0, R.range(0.2, 0.55))
		for i in 4:
			ps.spawn(SIM.P.FIRE, bx + R.range(-2.0, 2.0), y + R.range(-2.0, 2.0), R.range(-15.0, 15.0), R.range(-30.0, -8.0), R.range(0.16, 0.26), 0, R.range(6.0, 8.0))
		for i in 16:
			var a: float = R.range(-PI - 0.2, 0.2)
			var d: float = R.range(0.0, 6.0)
			var sp: float = R.range(40.0, 150.0)
			ps.spawn(SIM.P.FIRE, bx + M.cos(a) * d, y + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.8 - 30.0, R.range(0.45, 0.9), 0, R.range(3.5, 7.0), 0, SIM.PF.SMOKES if R.chance(0.5) else 0)
		for i in 9:
			var a: float = R.range(-PI, 0.0)
			var d: float = R.range(2.0, 10.0)
			ps.spawn(SIM.P.SMOKE, bx + M.cos(a) * d, y + M.sin(a) * d, M.cos(a) * 25.0, -R.range(20.0, 60.0), R.range(1.4, 2.1), 0, R.range(6.0, 10.0), R.range(0.05, 0.3), SIM.PF.BIG)
		for i in 30:
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(30.0, 120.0)
			ps.spawn(SIM.P.EMBER, bx, y, M.cos(a) * sp, M.sin(a) * sp - 50.0, R.range(0.8, 1.8), F[3])
		for i in 12:
			var a: float = R.range(-PI + 0.2, -0.2)
			var sp: float = R.range(150.0, 330.0)
			bits.add({ kind = SIM.B.SHARD, x = bx, y = y, vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 1, drag = 0.5, bounce = 0.3, life = R.range(1.4, 2.1), a = R.range(0.0, M.TAU), va = R.range(-24.0, 24.0), s = R.range(2.0, 3.5), c = R.pick(METAL) })
		for i in 70:
			var u: float = R.range(-1.0, 1.0)
			var a: float = -PI / 2.0 + u * 0.8
			var sp: float = R.range(100.0, 300.0) * (1.0 - 0.4 * absf(u))
			ps.spawn(SIM.P.GRIT, bx + u * 4.0, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1.0, 1.8), R.pick([CL.hex("#5a4f6b"), CL.hex("#3e3650"), CL.hex("#776c88")]), 2.0 if R.chance(0.35) else 1.0)
		for i in 10:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, bx + s * R.range(0.0, 6.0), -R.range(1.0, 4.0), s * R.range(60.0, 180.0), -R.range(2.0, 10.0), R.range(1.0, 1.7), DUST, R.range(5.0, 8.0), R.range(0.0, 0.05), SIM.PF.BIG)

	func update(dt: float) -> void:
		t += dt
		if not blown:
			if not g.rest:
				g.vy += 900.0 * dt
				g.x += g.vx * dt
				g.y += g.vy * dt
				if g.y >= -RB and g.vy > 0.0:
					g.y = -RB
					if g.vy > 90.0:
						for i in 4:
							ps.spawn(SIM.P.DUST, g.x + R.range(-2.0, 2.0), -0.5, R.sign_r() * R.range(10.0, 40.0), -R.range(4.0, 16.0), R.range(0.3, 0.6), DUST, R.range(1.5, 2.6))
						for i in 3:
							ps.spawn(SIM.P.SPARK, g.x, -1, R.range(-60.0, 60.0), -R.range(40.0, 120.0), R.range(0.08, 0.16))
						g.vy = -g.vy * 0.36
						g.vx *= 0.8
					else:
						g.vy = 0.0
				if g.y >= -RB - 0.01 and g.vy == 0.0:
					g.vx -= g.vx * 2.4 * dt
					g.va = -g.vx / RB
					if absf(g.vx) < 3.0:
						g.rest = true
						g.vx = 0.0
				g.a += g.va * dt
			var tip: Array = SELF.fuse(g)
			var hurry: float = M.smooth(BLOW - 0.5, BLOW, t)
			if R.chance((24.0 + 50.0 * hurry) * dt):
				ps.spawn(SIM.P.SPARK, tip[0], tip[1], R.range(-50.0, 50.0), -R.range(30.0, 110.0), R.range(0.08, 0.2))
			if R.chance(9.0 * dt):
				ps.spawn(SIM.P.VAPOUR, tip[0], tip[1] - 1.0, R.range(-4.0, 4.0), -R.range(10.0, 20.0), R.range(0.5, 0.9), CL.hex("#8a8494"), R.range(1.2, 2.0))
			if t >= BLOW:
				blast()
		bits.update(dt)
		for i in range(bits.list.size() - 1, -1, -1):
			var b: Dictionary = bits.list[i]
			if b.x < X0 + 3 or b.x > X1 - 3 or b.y < Y0 + 3:
				bits.list.remove_at(i)
		ps.update(dt)
		LIB.cull(ps, X0, Y0, X1, Y1)
		LIB.fade_edges(ps, X0, X1, 24.0, Y1)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		if blown:
			var u: float = t - BLOW
			LIB.scorch(p, HR, u, 22.0, 1.6, 1.0 - M.smooth(SELF.META.duration - BLOW - 0.8, SELF.META.duration - BLOW - 0.15, u), 2)
			var k: float = u / 0.4
			if k < 1.0:
				SIM.band(p, bx, 0.5, 70.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 3.5 * (1.0 - k)), 1.15 - k, [CL.hex("#4a3f69"), CL.hex("#6e6390"), F[3], F[6]], func(g2: float) -> bool: return M.sin(g2) < 0.0)
		LIB.draw_ps(p, ps, "back", FR)

	func draw(p, t2: float, o: Dictionary) -> void:
		if not blown:
			var shake: float = M.smooth(BLOW - 0.45, BLOW, t)
			var jx: float = shake * M.sin(t * 90.0) * 0.8
			SELF.draw_grenade(p, G, g.x + jx, g.y, g.a)
			var g2: Dictionary = g.duplicate()
			g2.x = g.x + jx
			var tip: Array = SELF.fuse(g2)
			p.px(tip[0], tip[1], F[6] if M.sin(t * 50.0) > 0.0 else F[5])
			p.glow(tip[0], tip[1], 6.0 + 3.0 * shake, F[4], 0.5 + 0.3 * M.sin(t * 37.0))
		else:
			var u: float = t - BLOW
			var k: float = u / 0.4
			if k < 1.0:
				SIM.band(p, bx, 0.5, 70.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 3.5 * (1.0 - k)), 1.15 - k, [CL.hex("#4a3f69"), CL.hex("#6e6390"), F[3], F[6]], func(g2: float) -> bool: return M.sin(g2) >= 0.0)
		bits.draw(p)
		LIB.draw_ps(p, ps, "front", FR)
		if blown:
			var u: float = t - BLOW
			if u < 0.07:
				var k2: float = 1.0 - u / 0.07
				var r: float = 11.0 * (0.8 + 0.2 * k2)
				p.circle(bx, -6, r + 1.2, F[2])
				p.circle(bx, -6, r, F[6] if k2 > 0.45 else F[5])
				p.circle(bx, -6, r * 0.6, CL.WHITE if k2 > 0.45 else F[6])
			if u < 0.2:
				SIM.flare(p, bx, -6, 40.0 * M.pow(1.0 - u / 0.2, 1.4), 1.0 - u / 0.2, F)
			if u < 0.3:
				var k3: float = u / 0.3
				var e: float = 1.0 - M.pow(1.0 - k3, 3.0)
				var r: float = 8.0 + 40.0 * e
				p.ring(bx, -6, r, maxf(1.0, 2.5 * (1.0 - k3) + 0.4), F[5], func(_v: float, an: float) -> float: return 0.0 if M.sin(an) * r > 9.0 else minf(1.0, (1.0 - k3) * 1.6))
			LIB.pool(p, bx, 1, 70.0, 12.0, F[3], 0.55 * maxf(0.0, 1.0 - u / 0.6))
		lights.draw(p)
