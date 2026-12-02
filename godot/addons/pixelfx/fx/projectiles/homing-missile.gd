const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Homing missile",
	desc = "A missile kicks off, arcs up, rolls over and dives onto its target (the origin), its smoke trail left hanging in the air, and hits in a fiery blast of flame, sparks and rocks.",
	tags = ["projectile", "missile", "rocket", "homing", "smoke", "explosion", "one-shot"],
	size = Vector2i(248, 140),
	origin = Vector2i(160, 120),
	duration = 3.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		metal = ["#25243a", "#3e4058", "#61667f", "#8e97b0", "#c4cce0"],
		smoke = ["#26222e", "#3b3644", "#544e5e", "#6f6979", "#8c8596", "#aca5b5", "#cbc4d2"],
		stone = "#4a3f69",
		seed = 8,
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/projectiles/homing-missile.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

	const FLY := 1.15
	const PATH := [[-130.0, -22.0], [-114.0, -110.0], [-30.0, -120.0], [0.0, 0.0]]
	const MISSILE := ["ff..........", ".fhhhhhhhre.", "nmmmmmmmmrrw", ".fsssssssrd.", "ff.........."]

	var F: Array
	var Mt: Array
	var SM: Array
	var R
	var st: Dictionary
	var ps
	var smoke
	var rocks
	var lights
	var pal: Dictionary
	var t := 0.0
	var emit := 0.0
	var hit := false

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 9)
		Mt = CL.fit(o.metal, 5)
		SM = CL.fit(o.smoke, 7)
		R = RNG.Rng.new(o.seed)
		var s: int = CL.hex(o.stone)
		st = { light = CL.mix(CL.scale(s, 1.35), CL.WHITE, 0.08), body = s, shade = CL.scale(s, 0.64), dust = CL.mix(CL.scale(s, 1.2), CL.hex("#968c96"), 0.3) }
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [F[7], F[6], F[4], F[3]] })
		smoke = LIB.Smoke.new(R)
		rocks = SIM.Bits.new({ ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		pal = { f = Mt[1], h = Mt[4], m = Mt[3], s = Mt[1], n = Mt[0], r = F[2], e = F[3], d = F[1], w = CL.WHITE }
		lights.add(PATH[0][0], PATH[0][1], 30, F[4], 0.7, 0.25)
		for i in 6:
			smoke.add({ x = PATH[0][0] + 2, y = PATH[0][1] + 2, vx = R.range(-30, 20), vy = R.range(-10, 15), r0 = 2, r1 = R.range(5, 7.5), life = R.range(1.2, 1.8), a = 0.6, warm = 1, rise = 8 })

	func _at(u: float) -> Array:
		var v := 1.0 - u
		var a := v * v * v
		var b := 3.0 * v * v * u
		var cc := 3.0 * v * u * u
		var d := u * u * u
		return [a * PATH[0][0] + b * PATH[1][0] + cc * PATH[2][0] + d * PATH[3][0], a * PATH[0][1] + b * PATH[1][1] + cc * PATH[2][1] + d * PATH[3][1]]

	func _heading(u: float) -> float:
		var v := 1.0 - u
		var dx := 3.0 * v * v * (PATH[1][0] - PATH[0][0]) + 6.0 * v * u * (PATH[2][0] - PATH[1][0]) + 3.0 * u * u * (PATH[3][0] - PATH[2][0])
		var dy := 3.0 * v * v * (PATH[1][1] - PATH[0][1]) + 6.0 * v * u * (PATH[2][1] - PATH[1][1]) + 3.0 * u * u * (PATH[3][1] - PATH[2][1])
		return M.atan2(dy, dx)

	func _progress(tt: float) -> float:
		return M.pow(M.clamp(tt / FLY), 1.45)

	func _blast() -> void:
		var Y := -6.0
		lights.add(0, Y - 2, 52, CL.hex("#ffb060"), 0.8, 0.8)
		lights.add(0, Y - 2, 30, CL.WHITE, 0.75, 0.1)
		for i in 26:
			var a: float = R.range(0, M.TAU)
			var d: float = R.range(0, 6)
			var sp: float = R.range(30, 170)
			ps.spawn(SIM.P.FIRE, M.cos(a) * d, Y + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.75 - 40, R.range(0.45, 0.95), 0, R.range(3.2, 6.5))
		for i in 5:
			ps.spawn(SIM.P.FIRE, R.range(-3, 3), Y, R.range(-10, 10), -R.range(90, 150), R.range(0.7, 1.1), 0, R.range(4, 5.5), R.range(0, 0.08))
		for i in 70:
			var a: float = R.range(PI + 0.12, M.TAU - 0.12)
			var sp: float = R.range(110, 280)
			ps.spawn(SIM.P.SPARK, 0, Y, M.cos(a) * sp, M.sin(a) * sp - 40, R.range(0.2, 0.65))
		for i in 22:
			var a: float = R.range(PI, M.TAU)
			var sp: float = R.range(30, 110)
			ps.spawn(SIM.P.EMBER, M.cos(a) * 4, Y + M.sin(a) * 4, M.cos(a) * sp, M.sin(a) * sp - 50, R.range(0.9, 1.6), F[4])
		for i in 16:
			rocks.add({ kind = SIM.B.CHUNK, x = R.range(-5, 5), y = -2, vx = R.range(-110, 110), vy = -R.range(140, 290), g = 1, drag = 0.4, bounce = 0.3, life = R.range(1.5, 2.2), a = R.range(0, M.TAU), va = R.range(-16, 16), s = R.int_r(1, 2) })
		for i in 60:
			var u: float = R.range(-1, 1)
			var a: float = -PI / 2.0 + u * 0.55
			var sp: float = R.range(80, 220) * (1 - 0.4 * absf(u))
			ps.spawn(SIM.P.GRIT, u * 4, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1, 1.8), R.pick([st.light, st.body, st.body, st.shade]), 2 if R.chance(0.4) else 1)
		for i in 18:
			var a: float = R.range(PI * 1.15, PI * 1.85)
			var sp: float = R.range(20, 90)
			smoke.add({ x = M.cos(a) * 4, y = Y + M.sin(a) * 4, vx = M.cos(a) * sp * 0.7, vy = M.sin(a) * sp - 45.0 * (i / 18.0), r0 = 3, r1 = R.range(8, 14), life = R.range(1.7, 2.2), a = 0.62, b = 0.88, warm = 1, rise = 30 + i * 2, drag = 1.8, delay = R.range(0.05, 0.35) })
		for i in 12:
			var s: int = R.sign_r()
			smoke.add({ x = s * R.range(0, 6), y = -3, vx = s * R.range(60, 150), vy = -R.range(3, 12), r0 = 2.5, r1 = R.range(6, 9), life = R.range(1.1, 1.7), a = 0.5, b = 0.75, warm = 0.3, rise = 6, drag = 3 })

	func update(dt: float) -> void:
		t += dt
		if t < FLY:
			var u := _progress(t)
			var pos := _at(u)
			var h := _heading(u)
			var cx := M.cos(h)
			var cy := M.sin(h)
			var prev := _at(_progress(maxf(0.0, t - dt)))
			var step: float = sqrt((pos[0] - prev[0]) * (pos[0] - prev[0]) + (pos[1] - prev[1]) * (pos[1] - prev[1])) / 1.5
			emit += step
			while emit > 1.0:
				var f: float = (emit - 1.0) / maxf(1e-6, step)
				var ex: float = pos[0] + (prev[0] - pos[0]) * f
				var ey: float = pos[1] + (prev[1] - pos[1]) * f
				smoke.add({ x = ex - cx * 7 + R.range(-0.6, 0.6), y = ey - cy * 7 + R.range(-0.6, 0.6), vx = -cx * R.range(10, 30) + R.range(-6, 6), vy = -cy * R.range(10, 30) + R.range(-6, 6), r0 = 1.4, r1 = R.range(3.5, 6), life = R.range(1.5, 2.3), a = 0.5, b = 0.9, warm = 0.8, rise = 4, drag = 3, grow = 1.2 })
				emit -= 1.0
			if R.chance(0.35):
				var a: float = h + PI + R.range(-0.5, 0.5)
				var sp: float = R.range(40, 140)
				ps.spawn(SIM.P.SPARK, pos[0] - cx * 7, pos[1] - cy * 7, M.cos(a) * sp, M.sin(a) * sp, R.range(0.15, 0.35))
		elif not hit:
			hit = true
			_blast()
		for b in rocks.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 2:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1, 1), -0.5, R.sign_r() * R.range(8, 30), -R.range(2, 14), R.range(0.3, 0.6), st.dust, R.range(1.2, 2.2))
		ps.update(dt)
		smoke.update(dt)
		rocks.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o: Dictionary) -> void:
		if hit:
			var k := t - FLY
			var fade := 1.0 - M.smooth(SELF.META.duration - 1, SELF.META.duration - 0.2, t)
			var rx := 16.0 * minf(1.0, k / 0.06)
			for y in 3:
				for x in range(int(floor(-rx)), int(ceil(rx)) + 1):
					var d := sqrt(((x + 0.5) / rx) * ((x + 0.5) / rx) + ((y + 0.5) / 4.0) * ((y + 0.5) / 4.0))
					if d > 1:
						continue
					var T: float = M.pow(M.clamp(1.0 - k / 1.4), 1.4) * (1.25 - d) - RNG.rand(x * 31 + y, 3) * 0.35
					p.dot(x, y, F[maxi(1, mini(8, int(M.jround(T * 8.0))))] if T > 0.06 else (CL.hex("#0d0a12") if d < 0.5 else CL.hex("#17121d")), fade)
			var q := k / 0.45
			if q < 1:
				SIM.band(p, 0, 0.5, 60 * (1 - M.pow(1 - q, 3)), 0.16, maxf(1, 4 * (1 - q)), 1.15 - q, [st.body, st.light, F[4], F[7]], func(g: float) -> bool: return M.sin(g) < 0)

	func draw(p, _t: float, _o: Dictionary) -> void:
		var list: Array = smoke.puffs()
		LIB.cloud(p, list, SM, [SM[0], CL.mix(F[1], SM[1], 0.5), CL.mix(F[2], SM[2], 0.4), F[3], F[4], F[6], F[7]], { dens = 1.4, max = 0.82, lit = 1.4 })
		if hit:
			var q: float = (t - FLY) / 0.45
			if q < 1:
				SIM.band(p, 0, 0.5, 60 * (1 - M.pow(1 - q, 3)), 0.16, maxf(1, 4 * (1 - q)), 1.15 - q, [st.body, st.light, F[4], F[7]], func(g: float) -> bool: return M.sin(g) >= 0)
		for b in rocks.list:
			var r: float = 0.6 + b.s * 0.75
			var fade := minf(1.0, b.life / 0.5)
			var lx := M.cos(b.a) * r * 0.4
			var ly := M.sin(b.a) * r * 0.4
			p.shade(b.x - r - 1, b.y - r - 1, b.x + r + 1, b.y + r + 1, func(x: float, y: float, out) -> void:
				var dx: float = x - b.x
				var dy: float = y - b.y
				var d := sqrt(dx * 1.15 * (dx * 1.15) + dy * dy)
				if d > r + 0.9:
					return
				var lit: float = dx * lx + dy * ly
				out.c = CL.hex("#1a1422") if d > r else (st.light if lit < -0.4 else (st.shade if lit > 0.6 else st.body))
				out.a = fade)
		ps.draw(p)
		if t < FLY:
			var u := _progress(t)
			var pos := _at(u)
			var h := _heading(u)
			var cx := M.cos(h)
			var cy := M.sin(h)
			var fr := int(floor(t * 30.0))
			var J: float = 5 + 3 * RNG.rand(fr, 7)
			var d := 0.0
			while d <= J:
				var v: float = d / J
				var col: int = CL.WHITE if v < 0.3 else (F[6] if v < 0.6 else F[4])
				p.dot(pos[0] - cx * (6.5 + d), pos[1] - cy * (6.5 + d), col)
				if v < 0.5:
					p.dot(pos[0] - cx * (6.5 + d) - cy * 0.8, pos[1] - cy * (6.5 + d) + cx * 0.8, F[5])
				d += 0.5
			LIB.turn_sprite(p, MISSILE, pal, pos[0], pos[1], h, 6, 2.5)
			p.glow(pos[0] - cx * 8, pos[1] - cy * 8, 18, F[4], 0.5)
			p.glow(pos[0] - cx * 7, pos[1] - cy * 7, 6, F[7], 0.5)
		var k := t - FLY
		if k >= 0 and k < 0.07:
			var r: float = 14 * (0.8 + 0.2 * (1 - k / 0.07))
			p.circle(0, -6, r + 1.2, F[3])
			p.circle(0, -6, r, F[7] if k < 0.035 else F[6])
			p.circle(0, -6, r * 0.6, CL.WHITE if k < 0.035 else F[7])
		if k >= 0 and k < 0.3:
			var rr: float = 8 + 30 * (1 - M.pow(1 - k / 0.3, 3))
			p.ring(0, -6, rr, maxf(1, 2.5 * (1 - k / 0.3) + 0.4), F[5], func(_v: float, ang: float) -> float: return 0.0 if (-6 + M.sin(ang) * rr > 0) else minf(1.0, (1 - k / 0.3) * 1.6))
		lights.draw(p)
