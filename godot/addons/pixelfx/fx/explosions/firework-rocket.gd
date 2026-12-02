const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Firework rocket",
	desc = "A rocket fizzes off the ground on a sparkling gold trail, coasts, and bursts into a palm: heavy gold fronds arc out, droop on glittering trails and crackle at the tips.",
	tags = ["firework", "rocket", "celebration", "sparkle", "sky", "one-shot"],
	size = Vector2i(300, 300),
	origin = Vector2i(150, 288),
	duration = 3.8,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#2a1406", "#6a3a0c", "#b8701a", "#f0a830", "#ffd860", "#fff2b0", "#ffffff"],
		tips = ["#0c2a3a", "#1a5a78", "#36a2c8", "#7cd8f0", "#c8f4ff", "#ffffff"],
		seed = 12,
	},
}

const FLY := 1.05
const HIGH := 192.0
const DRAG := 1.35
const G := 105.0
const TRAIL := 1.15

static func at(tt: float) -> Array:
	return [M.sin(tt * 8.0) * 1.6 * (tt / FLY), -8.0 - HIGH * M.ease("outQuad", M.clamp(tt / FLY))]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/firework-rocket.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const FLY := 1.05
	const HIGH := 192.0
	const DRAG := 1.35
	const G := 105.0
	const TRAIL := 1.15

	var PAL: Array
	var T: Array
	var R
	var ps
	var lights
	var fronds := []
	var pops := []
	var t := 0.0
	var burst := false
	var bx := 0.0
	var by := 0.0
	var acc := 0.0

	func _init(o: Dictionary) -> void:
		PAL = CL.fit(o.palette, 7)
		T = CL.fit(o.tips, 6)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[6], PAL[5], PAL[4], PAL[3]] })
		lights = SIM.Lights.new()
		lights.add(0, -14, 24, PAL[4], 0.7, 0.35)
		for i in 18:
			var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
			var sp: float = R.range(60.0, 180.0)
			ps.spawn(SIM.P.SPARK, 0, -2, M.cos(a) * sp, M.sin(a) * sp * 0.6, R.range(0.15, 0.4))
		for i in 5:
			ps.spawn(SIM.P.VAPOUR, R.range(-3.0, 3.0), -2, R.range(-20.0, 20.0), -R.range(2.0, 10.0), R.range(0.6, 1.0), CL.hex("#5a5468"), R.range(3.0, 5.0))

	func update(dt: float) -> void:
		t += dt
		if t < FLY:
			var p0 := SELF.at(t)
			var p1 := SELF.at(maxf(0.0, t - 0.02))
			var x: float = p0[0]
			var y: float = p0[1]
			var vy: float = (y - p1[1]) / 0.02
			var vx: float = (x - p1[0]) / 0.02
			acc += dt * 90.0
			while acc > 1.0:
				var a: float = PI / 2.0 + R.range(-0.45, 0.45)
				var sp: float = R.range(30.0, 110.0)
				ps.spawn(SIM.P.SPARK, x, y + 4.0, M.cos(a) * sp + vx * 0.2, M.sin(a) * sp + vy * 0.15, R.range(0.15, 0.4))
				if R.chance(0.25):
					ps.spawn(SIM.P.STAR, x + R.range(-1.5, 1.5), y + R.range(2.0, 6.0), R.range(-6.0, 6.0), R.range(5.0, 20.0), R.range(0.4, 0.9), PAL[5] if R.chance(0.5) else CL.WHITE, 1.2 if R.chance(0.15) else 0.5)
				if R.chance(0.18):
					ps.spawn(SIM.P.VAPOUR, x, y + 5.0, R.range(-4.0, 4.0), R.range(4.0, 12.0), R.range(0.6, 1.1), CL.hex("#4a4458"), R.range(1.2, 2.2))
				acc -= 1.0
		elif not burst:
			burst = true
			var pb := SELF.at(FLY)
			bx = pb[0]
			by = pb[1]
			lights.add(bx, by, 82, PAL[4], 0.8, 1.6)
			lights.add(bx, by, 40, CL.WHITE, 0.6, 0.08)
			for i in 9:
				var a: float = -PI / 2.0 + (float(i - 4) / 4.0) * 1.4 + R.range(-0.1, 0.1)
				var sp: float = R.range(180.0, 210.0) * (1.0 - 0.12 * absf(i - 4) / 4.0)
				fronds.append({ x = bx, y = by, vx = M.cos(a) * sp, vy = M.sin(a) * sp, age = 0.0, life = R.range(1.8, 2.15), pts = [], acc = R.next(), seed = R.range(0.0, 100.0) })
			for i in 6:
				ps.spawn(SIM.P.VAPOUR, bx + R.range(-4.0, 4.0), by + R.range(-4.0, 4.0), R.range(-20.0, 20.0), R.range(-15.0, 15.0), R.range(1.8, 2.6), CL.hex("#4a4458"), R.range(6.0, 10.0))
			for i in 30:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(40.0, 160.0)
				ps.spawn(SIM.P.SPARK, bx, by, M.cos(a) * sp, M.sin(a) * sp, R.range(0.15, 0.35))
		for i in range(fronds.size() - 1, -1, -1):
			var f: Dictionary = fronds[i]
			f.age += dt
			var k: float = f.age / f.life
			if k >= 1.0:
				for j in 4:
					pops.append({ x = f.x + R.range(-5.0, 5.0), y = f.y + R.range(-5.0, 5.0), t0 = t + R.range(0.0, 0.2), life = R.range(0.06, 0.12), c = CL.WHITE if R.chance(0.5) else T[3] })
				fronds.remove_at(i)
				continue
			f.vx -= f.vx * DRAG * dt
			f.vy -= f.vy * DRAG * dt - G * dt
			f.x += f.vx * dt
			f.y += f.vy * dt
			f.pts.push_back(f.x)
			f.pts.push_back(f.y)
			f.pts.push_back(t)
			while f.pts.size() > 3 and t - f.pts[2] > TRAIL:
				f.pts.pop_front()
				f.pts.pop_front()
				f.pts.pop_front()
			f.acc += dt * 34.0
			while f.acc > 1.0:
				ps.spawn(SIM.P.STAR, f.x + R.range(-1.0, 1.0), f.y + R.range(-1.0, 1.0), f.vx * 0.1 + R.range(-5.0, 5.0), R.range(0.0, 14.0), R.range(0.5, 1.1), PAL[5] if R.chance(0.6) else CL.WHITE, R.range(1.0, 1.5) if R.chance(0.12) else 0.5)
				f.acc -= 1.0
		for i in range(pops.size() - 1, -1, -1):
			if t > pops[i].t0 + pops[i].life:
				pops.remove_at(i)
		ps.update(dt)
		LIB.cull(ps, -SELF.META.origin[0] + 2, -SELF.META.origin[1] + 2, SELF.META.size[0] - SELF.META.origin[0] - 2, SELF.META.size[1] - SELF.META.origin[1] - 2)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < FLY:
			var pp := SELF.at(t)
			var x: float = pp[0]
			var y: float = pp[1]
			p.line(x, y + 4.0, x, y + 12.0, CL.hex("#5a4030"))
			p.rect(x - 1.0, y - 3.0, 3, 7, CL.hex("#b8303a"))
			p.px(x - 1.0, y - 3.0, CL.hex("#e86070"))
			p.px(x, y - 4.0, CL.hex("#d8d0c0"))
			var fl: float = 2.0 + (1.0 if M.sin(t * 70.0) > 0.0 else 0.0)
			p.line(x, y + 4.0, x, y + 4.0 + fl, func(u: float, _w: float) -> int: return CL.WHITE if u < 0.4 else PAL[5])
			p.glow(x, y + 5.0, 9, PAL[4], 0.6)
		for f in fronds:
			var k: float = f.age / f.life
			var P2: Array = f.pts
			var n: int = P2.size() / 3
			for j in range(n - 1, 0, -1):
				var u: float = (t - P2[j * 3 + 2]) / TRAIL
				if u >= 1.0:
					break
				var c: int = PAL[6] if u < 0.08 else (PAL[5] if u < 0.25 else (PAL[4] if u < 0.5 else (PAL[3] if u < 0.75 else PAL[2])))
				var a: float = M.pow(1.0 - u, 0.6) * (1.25 - k * 0.45)
				p.line(P2[j * 3], P2[j * 3 + 1], P2[j * 3 - 3], P2[j * 3 - 2], c, a)
				if u < 0.7:
					p.line(P2[j * 3] + 1.0, P2[j * 3 + 1], P2[j * 3 - 3] + 1.0, P2[j * 3 - 2], PAL[5] if u < 0.25 else (PAL[3] if u < 0.5 else PAL[2]), a * 0.85)
				if u < 0.35:
					p.line(P2[j * 3], P2[j * 3 + 1] + 1.0, P2[j * 3 - 3], P2[j * 3 - 2] + 1.0, PAL[3], a * 0.6)
			if k > 0.8 and M.sin(t * 55.0 + f.seed) < 0.0:
				continue
			p.rect(f.x - 0.5, f.y - 0.5, 2, 2, CL.WHITE if k < 0.5 else PAL[6])
			if k < 0.6:
				for e in [[-1, 0], [2, 0], [0, -1], [0, 2]]:
					p.px(f.x + e[0], f.y + e[1], PAL[5])
			p.glow(f.x, f.y, 10, PAL[4], 0.6 * (1.0 - k * 0.5))
		for q in pops:
			var u: float = (t - q.t0) / q.life
			if u < 0.0 or u > 1.0:
				continue
			SIM.sparkle(p, q.x, q.y, 2.8 * M.sin(PI * u), q.c, T[2], 0.5)
		var b: float = t - FLY
		if b >= 0.0 and b < 0.26:
			var u: float = b / 0.26
			var L: float = 30.0 * M.pow(1.0 - u, 1.3)
			for i in 8:
				var diag: bool = i % 2 == 1
				var an: float = u * 0.5 + (i * M.TAU) / 8.0
				var ln: float = L * 0.45 if diag else L
				var ca: float = M.cos(an)
				var sa: float = M.sin(an)
				var d := 0.0
				while d <= ln:
					var v: float = d / ln
					p.dot(bx + ca * d, by + sa * d, CL.WHITE if v < 0.3 else (PAL[5] if v < 0.65 else PAL[4]), 1.0 if v < 0.7 else 1.0 - (v - 0.7) / 0.35)
					d += 0.5
			if b < 0.07:
				p.circle(bx, by, 2.5, CL.WHITE)
			p.glow(bx, by, 4.0 + L * 1.2, PAL[4], 0.35)
		ps.draw(p, "front")
		lights.draw(p)
