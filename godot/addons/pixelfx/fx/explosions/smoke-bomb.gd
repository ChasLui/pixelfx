const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Smoke bomb",
	desc = "A round canister clinks down, fuse sparking, and pops: thick grey-violet smoke gushes out, rolls along the floor, billows into a cloud that hides all, then thins to wisps.",
	tags = ["smoke", "smoke-bomb", "ninja", "vanish", "escape", "ground", "one-shot"],
	size = Vector2i(260, 176),
	origin = Vector2i(130, 156),
	duration = 5.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0e0b14", "#1e1828", "#30283e", "#463c58", "#62567a", "#867a9e", "#aea4c4"],
		canister = ["#16121e", "#2a2434", "#443c52", "#686078", "#9c94ac"],
		sparks = ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
		seed = 3,
	},
}

const POP := 0.95
const R0 := 4.0
static var BAND: Array = [C.hex("#3a1418"), C.hex("#7a2a24"), C.hex("#b84a34")]
static var GRIT: Array = [C.hex("#5a4f6b"), C.hex("#3e3650"), C.hex("#776c88")]

static func step(c: Dictionary, dt: float, hit: Callable) -> void:
	if c.rest:
		return
	c.vy += 900.0 * dt
	c.x += c.vx * dt
	c.y += c.vy * dt
	if c.y >= -R0 and c.vy > 0.0:
		c.y = -R0
		if c.vy > 80.0:
			hit.call(c.x, c.vy)
			c.vy = -c.vy * 0.38
			c.vx *= 0.78
		else:
			c.vy = 0.0
	if c.vy == 0.0 and c.y >= -R0 - 0.01:
		c.vx -= c.vx * 3.0 * dt
		if absf(c.vx) < 2.0:
			c.vx = 0.0
			c.rest = true
	c.a += (c.vx / R0 if c.vy == 0.0 else c.va) * dt

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/smoke-bomb.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const POP := 0.95
	const R0 := 4.0

	var PAL: Array
	var K: Array
	var SM: Array
	var R
	var ps
	var lights
	var X0: float
	var X1: float
	var Y0: float
	var Y1: float
	var can: Dictionary
	var lobes := []
	var t := 0.0
	var popped := false
	var sparks: Array

	func _init(o: Dictionary) -> void:
		PAL = CL.fit(o.palette, 7)
		K = CL.fit(o.canister, 5)
		R = RNG.Rng.new(o.seed)
		SM = [PAL[5], PAL[4], PAL[3], PAL[2], PAL[1]]
		X0 = -SELF.META.origin[0] + 3
		X1 = SELF.META.size[0] - SELF.META.origin[0] - 3
		Y0 = -SELF.META.origin[1] + 3
		Y1 = SELF.META.size[1] - SELF.META.origin[1] - 3
		sparks = o.sparks
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = o.sparks })
		lights = SIM.Lights.new()
		var start := { x = -70.0, y = -60.0, vx = 125.0, vy = -80.0, va = 7.0, a = 0.0, rest = false }
		var sim: Dictionary = start.duplicate()
		var guard := 0
		while guard < 2400 and not sim.rest:
			SELF.step(sim, 1.0 / 240.0, func(_x, _s) -> void: pass)
			guard += 1
		can = start.duplicate()
		can.x = start.x - sim.x
		var n := 52
		for i in n:
			var kind: int = [0, 0, 1, 1, 2, 3][i % 6]
			var side: int = R.sign_r()
			var ang: float
			if kind == 0 or kind == 3:
				ang = -R.range(0.0, 0.25) if side > 0 else PI + R.range(0.0, 0.25)
			else:
				ang = -PI / 2.0 + R.range(-0.6, 0.6)
			var sp: float = [R.range(70.0, 170.0), R.range(0.0, 25.0), R.range(45.0, 95.0), R.range(20.0, 60.0)][kind]
			var r1: float = [R.range(12.0, 17.0), R.range(16.0, 22.0), R.range(13.0, 18.0), R.range(14.0, 19.0)][kind]
			var t0: float = POP + R.range(0.45, 1.5) if kind == 3 else POP + 0.6 * M.pow(float(i) / float(n - 1), 1.6) + R.range(0.0, 0.03)
			lobes.append({ kind = kind, t0 = t0, vx = M.cos(ang) * sp, vh = -M.sin(ang) * sp, d = R.range(-1.0, 1.0), r0 = R.range(5.0, 8.0), r1 = r1, f = R.range(-0.45, 0.4), wob = R.range(0.0, M.TAU), on = false, x = 0.0, h = 0.0, age = 0.0 })

	func fuse_tip() -> Array:
		return [can.x + M.sin(can.a) * (R0 + 2.5), can.y - M.cos(can.a) * (R0 + 2.5)]

	func thin(b: Dictionary) -> float:
		return M.smooth(2.5 + b.f, 3.9 + b.f * 0.6, t)

	func radius(b: Dictionary) -> float:
		return (b.r0 + (b.r1 - b.r0) * (1.0 - M.exp(-b.age / 0.28))) * (1.0 + 0.05 * M.sin(t * 3.0 + b.wob)) * (1.0 + 0.35 * thin(b))

	func _clink(x: float, _sp: float) -> void:
		for i in 3:
			ps.spawn(SIM.P.SPARK, x, -1, R.range(-70.0, 70.0), -R.range(40.0, 110.0), R.range(0.06, 0.14))
		for i in 3:
			ps.spawn(SIM.P.DUST, x + R.range(-2.0, 2.0), -0.5, R.sign_r() * R.range(10.0, 40.0), -R.range(4.0, 14.0), R.range(0.3, 0.55), SELF.GRIT[2], R.range(1.4, 2.4))

	func update(dt: float) -> void:
		t += dt
		SELF.step(can, dt, _clink)
		if t < POP:
			var ft := fuse_tip()
			var fx: float = ft[0]
			var fy: float = ft[1]
			var hurry: float = M.smooth(POP - 0.4, POP, t)
			if R.chance((26.0 + 50.0 * hurry) * dt):
				ps.spawn(SIM.P.SPARK, fx, fy, R.range(-50.0, 50.0), -R.range(30.0, 100.0), R.range(0.08, 0.18))
			if R.chance(8.0 * dt):
				ps.spawn(SIM.P.VAPOUR, fx, fy - 1.0, R.range(-4.0, 4.0), -R.range(10.0, 18.0), R.range(0.5, 0.8), PAL[5], R.range(1.0, 1.8))
		elif not popped:
			popped = true
			lights.add(can.x, -9, 64, PAL[6], 0.75, 0.22)
			lights.add(can.x, -5, 22, CL.WHITE, 0.7, 0.06)
			for i in 30:
				var a: float = R.range(-PI - 0.35, 0.35)
				var sp: float = R.range(120.0, 300.0)
				ps.spawn(SIM.P.SPARK, can.x, -5, M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.15, 0.4))
			for i in 26:
				var u: float = R.range(-1.0, 1.0)
				var a: float = -PI / 2.0 + u * 0.9
				var sp: float = R.range(80.0, 220.0) * (1.0 - 0.35 * absf(u))
				ps.spawn(SIM.P.GRIT, can.x + u * 4.0, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(0.9, 1.6), R.pick(SELF.GRIT), 2.0 if R.chance(0.35) else 1.0)
			can.vy = -95.0
			can.vx = R.range(-25.0, 25.0)
			can.va = R.sign_r() * 9.0
			can.rest = false
		var wind: float = 6.0 * M.smooth(1.8, 3.2, t)
		for b in lobes:
			if not b.on:
				if t < b.t0:
					continue
				b.on = true
				b.x = can.x + R.range(-2.0, 2.0)
				b.h = 1.0
			b.age += dt
			b.vx -= b.vx * 2.4 * dt
			b.vh += [14.0 * M.smooth(0.7, 1.6, b.age), 3.0 + 9.0 * M.smooth(0.8, 1.8, b.age), 6.0 + 12.0 * M.smooth(0.3, 1.4, b.age), 10.0 * M.smooth(0.8, 1.6, b.age)][b.kind] * dt
			b.vh -= b.vh * 1.6 * dt
			b.x += (b.vx + wind) * dt
			b.h = maxf(0.0, b.h + b.vh * dt)
			var kk: float = thin(b)
			if kk > 0.12 and kk < 0.85 and R.chance(1.8 * dt):
				var r: float = radius(b)
				var life: float = minf(R.range(1.0, 1.6), SELF.META.duration - 0.15 - t)
				if life > 0.3:
					ps.spawn(SIM.P.VAPOUR, b.x + R.range(-r, r) * 0.5, -(b.h + r * 1.4), wind + R.range(-6.0, 10.0), -R.range(8.0, 20.0), life, PAL[4], r * R.range(0.3, 0.45))
		if t > POP + 0.5 and t < 4.1 and R.chance(4.0 * dt):
			ps.spawn(SIM.P.VAPOUR, can.x, can.y - 3.0, R.range(-3.0, 3.0), -R.range(8.0, 16.0), R.range(0.6, 0.9), PAL[4], R.range(1.5, 2.5))
		ps.update(dt)
		LIB.cull(ps, X0, Y0, X1, Y1)
		LIB.fade_edges(ps, X0, X1, 20.0, Y1)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		ps.draw(p, "back")
		clouds(p, true)

	func draw(p, t2: float, o: Dictionary) -> void:
		var fade: float = 1.0 - M.smooth(4.3, 4.8, t)
		if fade > 0.0:
			draw_canister(p, K, can, t < POP, fade)
		if t < POP:
			var ft := fuse_tip()
			p.px(ft[0], ft[1], CL.WHITE if M.sin(t * 50.0) > 0.0 else CL.hex(sparks[1]))
			p.glow(ft[0], ft[1], 6, CL.hex(sparks[2]), 0.45 + 0.2 * M.sin(t * 37.0))
		clouds(p, false)
		ps.draw(p, "front")
		var u: float = t - POP
		if u >= 0.0 and u < 0.067:
			p.circle(can.x, -5, 6.5, PAL[5])
			p.circle(can.x, -5, 4.5, CL.WHITE)
		if u >= 0.0 and u < 0.16:
			SIM.flare(p, can.x, -5, 22.0 * (1.0 - u / 0.16), 1.0 - u / 0.16, [PAL[3], PAL[4], PAL[5], PAL[6]])
		if u >= 0.0 and u < 0.35:
			LIB.pool(p, can.x, 1, 50.0, 8.0, PAL[6], 0.5 * (1.0 - u / 0.35))
		lights.draw(p)

	func clouds(p, back: bool) -> void:
		var on := []
		for b in lobes:
			if b.on:
				on.append(b)
		if on.is_empty():
			return
		var top := 0.0
		for b in on:
			top = minf(top, -(b.h + radius(b) * 1.92))
		var pick := []
		for b in on:
			if (b.d < -0.35) == back:
				pick.append(b)
		pick.sort_custom(func(a, b) -> bool: return a.d < b.d)
		for b in pick:
			var r: float = radius(b)
			var y: float = -(b.h + r * 0.92) + b.d * 2.5
			var kk: float = thin(b)
			var a: float = minf(1.0, b.age / 0.05) * M.pow(1.0 - kk, 1.4) * 0.97 * (1.0 - M.smooth(-SELF.META.origin[1] + 34, -SELF.META.origin[1] + 6, y - r))
			if a <= 0.01:
				continue
			var shade: int = 1 if (y - top) / maxf(20.0, -top) > 0.55 else 0
			LIB.lobe(p, b.x, y, r, SM, SM, 0.0, 0.0, a, b.d, mini(2, shade + (1 if kk > 0.6 else 0)), 1)

	func draw_canister(p, KK: Array, c: Dictionary, live: bool, a: float) -> void:
		var ca: float = M.cos(c.a)
		var sa: float = M.sin(c.a)
		p.shade(c.x - R0 - 2.0, c.y - R0 - 2.0, c.x + R0 + 2.0, c.y + R0 + 2.0, func(px: float, py: float, out) -> void:
			var dx: float = px - c.x
			var dy: float = py - c.y
			var d: float = sqrt(dx * dx + dy * dy)
			if d > R0 + 1.0:
				return
			out.a = a
			if d > R0:
				out.c = SELF.LIB.OUTLINE
				return
			var v: float = -dx * sa + dy * ca
			var lit: float = -(dx * 0.6 + dy * 0.8) / R0
			if absf(v) < 0.9:
				out.c = SELF.BAND[2 if lit > 0.3 else (1 if lit > -0.4 else 0)]
				return
			if d < R0 * 0.5 and lit > 0.45:
				out.c = KK[4]
				return
			out.c = KK[3 if lit > 0.5 else (2 if lit > 0.0 else (1 if lit > -0.5 else 0))])
		var cx: float = c.x + sa * R0
		var cy: float = c.y - ca * R0
		if live:
			p.line(cx, cy, cx + sa * 2.5, cy - ca * 2.5, CL.hex("#8a6a48"), a)
		else:
			p.dot(cx, cy, KK[0], a)
