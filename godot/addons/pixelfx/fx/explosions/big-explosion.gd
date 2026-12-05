const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Big explosion",
	desc = "A huge ground blast in three beats: a white dome, a rolling fireball that climbs into a mushrooming smoke column, heavy rocks, and fires left burning.",
	tags = ["explosion", "fire", "smoke", "debris", "mushroom", "big", "ground", "one-shot"],
	size = Vector2i(360, 300),
	origin = Vector2i(180, 262),
	duration = 7.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		stone = "#4a3f69",
		seed = 11,
	},
}

const RAD := 30.0
const POWER := 1.45
const EARTH := 1.6

static var SM: Array = ["#83777f", "#6e6470", "#575060", "#3f3947", "#29242f"].map(func(h: String) -> int: return C.hex(h))

static var BLASTS: Array = [
	{ t = 0.0, x = 0.0, y = -9.0, rad = RAD, power = POWER, main = true },
	{ t = 0.13, x = -17.0, y = -30.0, rad = 17.0, power = 0.9 },
	{ t = 0.25, x = 15.0, y = -46.0, rad = 15.0, power = 0.8 },
]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/big-explosion.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const RAD := 30.0
	const POWER := 1.45
	const EARTH := 1.6

	var F: Array
	var FR: Array
	var HR: Array
	var st: Dictionary
	var R
	var WARM: int
	var X0: float
	var X1: float
	var Y0: float
	var Y1: float
	var blazes
	var ps
	var rocks
	var lights
	var flashes := []
	var rings := []
	var plume
	var column
	var t := 0.0
	var next := 0

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 8)
		FR = LIB.fire_ramp(F)
		HR = LIB.heat_ramp(FR)
		st = LIB.stone(o.stone)
		R = RNG.Rng.new(o.seed)
		WARM = CL.mix(F[3], F[6], 0.45)
		X0 = -SELF.META.origin[0] + 3
		X1 = SELF.META.size[0] - SELF.META.origin[0] - 3
		Y0 = -SELF.META.origin[1] + 3
		Y1 = SELF.META.size[1] - SELF.META.origin[1] - 3
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[6], F[5], F[3], F[2]], onLand = _on_land })
		blazes = SIM.Blazes.new(ps)
		rocks = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		plume = LIB.Plume.new(R, {
			x = 0.0, y = -34.0, rise = 118.0, tau = 1.25, drift = 4.0, tube = [9.0, 21.0], ring = [2.0, 19.0], grow = 1.0,
			n = 42, size = [6.0, 11.0], swell = 0.9, spin = 2.6, spinTau = 1.7, heat = 1.2, cool = 0.42, under = 0.5,
			tilt = 0.22, squash = 0.72, fade = [4.4, 6.4], spread = 22.0,
		})
		column = LIB.Column.new(R, { w = 5.0, foot = 18.0, speed = 85.0, size = [7.0, 11.0], n = 28, sway = 2.5 })

	func _on_land(x: float, y: float) -> void:
		blazes.add(x, y - 0.25, R.range(3.0, 4.4), R.range(0.7, 1.25))

	func top() -> float:
		var S: Dictionary = plume.shape()
		return S.y + S.tube * 0.45

	func blast(b: Dictionary) -> void:
		var x: float = b.x
		var y: float = b.y
		var rad: float = b.rad
		var power: float = b.power
		var main: bool = b.get("main", false)
		if not main:
			flashes.append({ x = x, y = y, r = rad * 1.05, life = 0.06, max = 0.06 })
			rings.append({ x = x, y = y, r0 = rad * 0.45, r1 = rad * 2.7, life = 0.36, max = 0.36, thick = 3.0, c = F[5] })
			rings.append({ x = x, y = y, r0 = rad * 0.3, r1 = rad * 1.6, life = 0.24, max = 0.24, thick = 1.8, c = F[3] })
		lights.add(x, y - 24.0 if main else y, 72.0 if main else rad * 3.4, WARM, 0.6 * power, 0.8)
		lights.add(x, y - 12.0 if main else y, 44.0 if main else rad * 1.6, CL.WHITE, 0.6, 0.1)
		var down: float = 0.25 if main else PI
		for i in 5:
			ps.spawn(SIM.P.FIRE, x + R.range(-2.5, 2.5), y + R.range(-2.5, 2.5), R.range(-20.0, 20.0), R.range(-40.0, -10.0), R.range(0.18, 0.3), 0, R.range(rad * 0.4, rad * 0.55))
		for i in int(M.jround(26.0 * power)):
			var a: float = R.range(-PI - down, down) if main else R.range(0.0, M.TAU)
			var d: float = R.range(0.0, rad * 0.55)
			var sp: float = R.range(40.0, 200.0) * power
			ps.spawn(SIM.P.FIRE, x + M.cos(a) * d, y + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.8 - 40.0, R.range(0.55, 1.15), 0, R.range(rad * 0.22, rad * 0.46), 0, (SIM.PF.SMOKES | SIM.PF.BIG) if R.chance(0.45) else 0)
		for i in 5:
			var a: float = R.range(-PI, 0.0)
			var d: float = R.range(rad * 0.1, rad * 0.5)
			ps.spawn(SIM.P.SMOKE, x + M.cos(a) * d, y + M.sin(a) * d, M.cos(a) * 30.0, M.sin(a) * 20.0 - 30.0, R.range(0.9, 1.5), CL.hex("#221d26"), R.range(rad * 0.15, rad * 0.26), R.range(0.06, 0.2), SIM.PF.BIG)
		for i in int(M.jround(8.0 * power)):
			var a: float = R.range(-PI, 0.0)
			var d: float = R.range(0.0, rad * 0.7)
			var sp: float = R.range(15.0, 90.0)
			ps.spawn(SIM.P.SMOKE, x + M.cos(a) * d, y + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.6 - 35.0, R.range(1.8, 2.8), 0, R.range(rad * 0.26, rad * 0.4), R.range(0.12, 0.45), SIM.PF.BIG)
		for i in int(M.jround(80.0 * power)):
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(170.0, 470.0 if main else 380.0)
			ps.spawn(SIM.P.SPARK, x, y, M.cos(a) * sp, M.sin(a) * sp - 70.0, R.range(0.2, 0.65))
		for i in int(M.jround(30.0 * power)):
			var a: float = R.range(0.0, M.TAU)
			var sp: float = R.range(30.0, 150.0)
			ps.spawn(SIM.P.EMBER, x + M.cos(a) * rad * 0.4, y + M.sin(a) * rad * 0.4, M.cos(a) * sp, M.sin(a) * sp - 75.0, R.range(1.4, 3.0), F[3])
		if not main:
			return
		for i in 14:
			var a: float = -PI / 2.0 + R.range(-1.3, 1.3)
			var sp: float = R.range(160.0, 340.0)
			ps.spawn(SIM.P.BRAND, x, y, M.cos(a) * sp, M.sin(a) * sp, R.range(0.8, 1.5))
		for i in 18:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, s * R.range(0.0, RAD * 0.6), -R.range(1.0, 6.0), s * R.range(3.0, 9.0) * RAD, -R.range(2.0, 15.0), R.range(1.3, 2.2), st.dust, R.range(8.0, 12.0), R.range(0.0, 0.06), SIM.PF.BIG)
		for i in int(M.jround(EARTH * 12.0)):
			ps.spawn(SIM.P.SMOKE, R.range(-0.3, 0.3) * RAD, -R.range(2.0, RAD * 0.6), R.range(-15.0, 15.0), -R.range(60.0, 190.0) * EARTH * 0.6, R.range(1.6, 2.6), st.dust, R.range(8.0, 12.0), R.range(0.0, 0.15), SIM.PF.BIG)
		for i in int(M.jround(EARTH * RAD * 4.0)):
			var u: float = R.range(-1.0, 1.0)
			var a: float = -PI / 2.0 + u * 0.55
			var sp: float = R.range(5.0, 15.0) * RAD * (1.0 - 0.45 * absf(u))
			ps.spawn(SIM.P.GRIT, u * 0.25 * RAD, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1.4, 2.4), R.pick([st.light, st.body, st.body, st.shade]), 2.0 if R.chance(0.45) else 1.0)
		for i in 26:
			var big: bool = i < 10
			var hot: bool = R.chance(0.45)
			var sx: int = R.sign_r()
			rocks.add({ kind = SIM.B.CHUNK, x = R.range(-0.4, 0.4) * RAD, y = -4.0, vx = sx * R.range(30.0, 120.0 if big else 150.0), vy = -R.range(280.0 if big else 320.0, 480.0 if big else 560.0), g = 1, drag = 0.3, bounce = 0.3, life = R.range(3.6, 5.0), a = R.range(0.0, M.TAU), va = R.range(-14.0, 14.0), s = R.range(2.6, 3.8) if big else R.range(1.2, 2.4), heat = R.range(0.6, 1.0) if hot else 0.0 })

	func update(dt: float) -> void:
		t += dt
		while next < SELF.BLASTS.size() and t >= SELF.BLASTS[next].t:
			blast(SELF.BLASTS[next])
			next += 1
		if t > 0.08:
			plume.update(dt)
		var S: Dictionary = plume.shape()
		var k: float = 1.0 - M.smooth(2.2, 3.1, t)
		if t > 0.2 and t < 3.1:
			if R.chance(8.0 * k * dt):
				ps.spawn(SIM.P.SMOKE, R.range(-10.0, 10.0), -R.range(1.0, 6.0), R.range(-8.0, 8.0), -R.range(40.0, 80.0), R.range(1.5, 2.3), st.dust, R.range(5.0, 8.0), 0, SIM.PF.BIG)
			if t < 1.5 and R.chance(16.0 * dt):
				ps.spawn(SIM.P.FIRE, R.range(-6.0, 6.0), -R.range(4.0, 14.0), R.range(-10.0, 10.0), -R.range(90.0, 150.0), R.range(0.5, 0.8), 0, R.range(4.0, 7.5), 0, (SIM.PF.SMOKES | SIM.PF.BIG) if R.chance(0.5) else 0)
			if t > 0.45 and R.chance(12.0 * k * dt):
				var s: int = R.sign_r()
				ps.spawn(SIM.P.SMOKE, s * R.range(40.0, 120.0), -R.range(1.0, 4.0), -s * R.range(10.0, 30.0), -R.range(0.0, 5.0), R.range(1.3, 1.9), st.dust, R.range(3.5, 5.5), 0, SIM.PF.BIG)
		if t > 0.3 and t < 3.0 and R.chance(10.0 * plume.hot() * dt):
			var a: float = R.range(0.0, M.TAU)
			ps.spawn(SIM.P.EMBER, S.x + M.cos(a) * (S.ring + S.tube), S.y + M.sin(a) * S.tube * 0.5, M.cos(a) * R.range(40.0, 90.0), -R.range(10.0, 60.0), R.range(1.2, 2.4), F[3])
		if t > 1.4 and t < 4.6 and R.chance(7.0 * dt):
			ps.spawn(SIM.P.FLAKE, S.x + R.range(-1.0, 1.0) * (S.ring + S.tube), S.y + S.tube * 0.6, R.range(-6.0, 6.0), R.range(0.0, 10.0), R.range(2.0, 3.0), R.pick([SELF.SM[1], SELF.SM[2], F[2]]), R.range(0.6, 1.2))
		column.update(dt, top(), 1.0 if (t > 0.22 and t < 2.5) else 0.0)
		LIB.draft(ps, dt, { x = 0.0, top = S.y + S.tube * 0.4, w = 9.0 + 7.0 * minf(1.0, t), up = 170.0, pull = 130.0, low = 12.0, reach = 130.0, k = 1.0 - M.smooth(2.5, 3.8, t) })
		for a in [flashes, rings]:
			for i in range(a.size() - 1, -1, -1):
				a[i].life -= dt
				if a[i].life <= 0.0:
					a.remove_at(i)
		for b in rocks.list:
			b.pvy = b.vy
		rocks.update(dt)
		for i in range(rocks.list.size() - 1, -1, -1):
			var b: Dictionary = rocks.list[i]
			if b.x < X0 + 4 or b.x > X1 - 4:
				rocks.list.remove_at(i)
				continue
			if b.heat > 0.0:
				b.heat = maxf(0.0, b.heat - dt * 0.3)
				if not b.rest and b.heat > 0.25:
					if b.get("pts") == null:
						b.pts = []
					b.pts.append({ x = b.x, y = b.y, t = t })
					if R.chance(14.0 * dt):
						ps.spawn(SIM.P.FIRE, b.x, b.y, b.vx * 0.1, b.vy * 0.1 - 8.0, R.range(0.16, 0.3), 0, R.range(1.2, 2.2))
				elif b.rest and R.chance(3.0 * b.heat * dt):
					ps.spawn(SIM.P.SMOKE, b.x, b.y - 1.0, R.range(-3.0, 3.0), -R.range(5.0, 12.0), R.range(0.8, 1.4), 0, R.range(1.6, 2.6))
			var landed: bool = (b.pvy > 0.0 and b.vy <= 0.0) or (b.rest and not b.get("dusted", false))
			if landed and b.pvy > 60.0:
				for j in 2 + int(M.jround(b.s)):
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(10.0, 50.0), -R.range(2.0, 20.0), R.range(0.3, 0.7), st.dust, R.range(1.3, 1.0 + b.s))
				if b.heat > 0.5 and not b.get("dusted", false):
					blazes.add(b.x, -0.25, R.range(1.2, 2.2), 0.45)
			if b.rest:
				b.dusted = true
			if b.get("pts") != null:
				while b.pts.size() > 0 and t - b.pts[0].t > 0.45:
					b.pts.pop_front()
		blazes.update(dt)
		ps.update(dt)
		LIB.cull(ps, X0, Y0, X1, Y1)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		LIB.scorch(p, HR, t, 52.0, 3.4, 1.0 - M.smooth(SELF.META.duration - 1.6, SELF.META.duration - 0.3, t), 3)
		var k: float = t / 0.6
		if k < 1.0:
			SIM.band(p, 0, 0.5, 132.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 6.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, F[3], F[6]], func(g: float) -> bool: return M.sin(g) < 0.0)
		LIB.draw_ps(p, ps, "back", FR)
		column.draw(p, top(), FR, SELF.SM, 1.0 - t / 1.4, plume.hot())
		plume.draw(p, FR, SELF.SM)
		blazes.drawBack(p)

	func draw(p, t2: float, o: Dictionary) -> void:
		var k: float = t / 0.6
		if k < 1.0:
			SIM.band(p, 0, 0.5, 132.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 6.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, F[3], F[6]], func(g: float) -> bool: return M.sin(g) >= 0.0)
		if t < 0.04:
			LIB.dome(p, F, 0, 44.0, 1.0)
			p.glow(0, -30, 68, CL.WHITE, 0.6)
		elif t < 0.11:
			LIB.dome(p, F, 0, 38.0 - (t - 0.04) * 120.0, 1.0 - (t - 0.04) / 0.07)
		for b in rocks.list:
			if b.get("pts") != null:
				LIB.trail(p, b.pts, t, FR, SELF.SM, 0.45, 0.6 + b.s * 0.3, b.heat)
			LIB.rock(p, b, st, FR)
		LIB.draw_ps(p, ps, "front", FR)
		if t < 0.24:
			SIM.flare(p, 0, -14, 70.0 * M.pow(1.0 - t / 0.24, 1.4), 1.0 - t / 0.24, F)
		if t < 0.5:
			var u: float = t / 0.5
			var r: float = 34.0 + 80.0 * M.ease("outCubic", u)
			var rc: int = F[6] if u < 0.3 else (F[5] if u < 0.6 else F[3])
			var rwd: float = maxf(1.0, 3.0 * (1.0 - u) + 0.5)
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				p._get_nat().explosions_ring_clipped(p.C, PackedInt32Array([0, p.w, p.h, p.ox, p.oy, rc]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, 0.0, r, rwd, u, 0.0, 0.0]))
			else:
				p.ring(0, 0, r, rwd, rc, func(_v: float, a: float) -> float: return 0.0 if M.sin(a) > 0.0 else minf(1.0, (1.0 - u) * 1.6))
			LIB.glow_dome(p, 0, 0, r, 6, F[4], 0.35 * (1.0 - u))
		for f in flashes:
			var k2: float = f.life / f.max
			var r: float = f.r * (0.8 + 0.2 * k2)
			p.circle(f.x, f.y, r + 1.2, F[2])
			p.circle(f.x, f.y, r, F[6] if k2 > 0.45 else F[5])
			p.circle(f.x, f.y, r * 0.6, CL.WHITE if k2 > 0.45 else F[6])
		for r in rings:
			var k2: float = r.life / r.max
			var e: float = 1.0 - M.pow(k2, 3.0)
			p.ring(r.x, r.y, r.r0 + (r.r1 - r.r0) * e, maxf(1.0, r.thick * k2 + 0.4), r.c, minf(1.0, k2 * 1.6))
		var hot: float = plume.hot()
		var flash: float = maxf(0.0, 1.0 - t / 0.9)
		LIB.pool(p, 0, 1, 150.0, 22.0, F[3], 0.24 * hot + 0.5 * flash * flash)
		lights.draw(p)
