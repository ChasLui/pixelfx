const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Explosion",
	desc = "A ground blast: a white flash and shock rings, fire that cools into a rolling smoke column, sparks, burning brands that land and keep burning, tumbling rocks and a glowing scorch.",
	tags = ["explosion", "fire", "smoke", "debris", "impact", "one-shot"],
	size = Vector2i(300, 240),
	origin = Vector2i(150, 196),
	duration = 5.4,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		stone = "#4a3f69",
		size = 1,
		seed = 7,
	},
}

static var SOOT: int = C.hex("#0d0a12")
static var SOOT2: int = C.hex("#17121d")
static var OUTLINE: int = C.hex("#1a1422")
static var WARM: int = C.rgb(255, 176, 96)

static func stone(c) -> Dictionary:
	var col: int = C.hex(c)
	return {
		light = C.mix(C.scale(col, 1.35), C.WHITE, 0.08),
		body = col,
		shade = C.scale(col, 0.64),
		dust = C.mix(C.scale(col, 1.2), C.rgb(150, 140, 150), 0.3),
	}

static var _se_hr := PackedInt32Array()
static var _se_dummy := PackedInt32Array([0])

static func scorch(p, F: Array, t: float, rx0: float, cool: float, fade: float) -> void:
	if fade <= 0:
		return
	var n := F.size()
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and n > 0:
		var nat = p._get_nat()
		if nat != null:
			if _se_hr.size() != n:
				_se_hr.resize(n)
			for hi in n:
				_se_hr[hi] = int(F[n - 1 - hi])
			var span: int = nat.explosions_scorch(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _se_hr, PackedInt32Array([p.w, p.h, p.ox, p.oy, n, 3, SOOT, SOOT2, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, rx0, cool, fade, 4.0]))
			if span >= 0:
				var ly0 := span & 65535
				var ly1 := span >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var rx := rx0 * minf(1.0, t / 0.08)
	var ry := 4.0
	var heat := F.duplicate()
	heat.reverse()
	for y in 3:
		for x in range(int(floor(-rx)), int(ceil(rx)) + 1):
			var dx := (x + 0.5) / rx
			var dy := (y + 0.5) / ry
			var d := sqrt(dx * dx + dy * dy)
			if d > 1:
				continue
			var k: float = RNG.rand(x * 31 + y, 3)
			var T := M.pow(M.clamp(1.0 - t / cool), 1.4) * (1.25 - d) - k * 0.35
			if T > 0.06:
				var c: int = heat[mini(heat.size() - 1, int(floor((1.0 - minf(1.0, T)) * (heat.size() - 1))))]
				p.dot(x, y, c, fade)
				if (x & 3) == 0:
					p.glow(x + 0.5, y, 6, c, 0.18 * T * fade)
			else:
				p.dot(x, y, SOOT if d < 0.5 else SOOT2, (1.0 if d < 0.95 - k * 0.3 else 1.0 - d) * fade)

static func rock(p, b: Dictionary, st: Dictionary) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			nat.explosions_rock(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _se_dummy, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, OUTLINE, int(st.light), int(st.body), int(st.shade)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, float(b.x), float(b.y), float(b.s), float(b.a), float(b.life), 0.0]))
			return
	var r: float = 0.6 + b.s * 0.75
	var fade := minf(1.0, b.life / 0.5)
	var lx: float = M.cos(b.a) * r * 0.4
	var ly: float = M.sin(b.a) * r * 0.4
	p.shade(b.x - r - 1, b.y - r - 1, b.x + r + 1, b.y + r + 1, func(x: float, y: float, out) -> void:
		var dx: float = x - b.x
		var dy: float = y - b.y
		var d: float = sqrt(dx * 1.15 * (dx * 1.15) + dy * dy)
		if d > r + 0.9:
			return
		var lit: float = dx * lx + dy * ly
		out.c = OUTLINE if d > r else (st.light if lit < -0.4 else (st.shade if lit > 0.6 else st.body))
		out.a = fade)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/small-explosion.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var F: Array
	var S: float
	var RAD: float
	var POWER: float
	var EARTH := 1.6
	var st: Dictionary
	var R
	var ps
	var blazes
	var rocks
	var lights
	var flashes := []
	var rings := []
	var Y: float
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		S = o.size
		RAD = 18.0 * S
		POWER = 0.9 * M.pow(S, 0.8)
		st = SELF.stone(o.stone)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [F[6], F[5], F[3], F[2]], onLand = _on_land })
		blazes = SIM.Blazes.new(ps)
		rocks = SIM.Bits.new({ ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		Y = -RAD * 0.3
		lights.add(0, Y, RAD * 3.4, SELF.WARM, 0.6 * POWER, 0.7)
		lights.add(0, Y, RAD * 1.6, C.WHITE, 0.6, 0.08)
		for i in 5:
			ps.spawn(SIM.P.FIRE, R.range(-2.5, 2.5), Y + R.range(-2.5, 2.5), R.range(-20, 20), R.range(-40, -10), R.range(0.18, 0.3), 0, R.range(RAD * 0.4, RAD * 0.55))
		for i in int(round(28 * POWER)):
			var a: float = R.range(0, M.TAU)
			var d: float = R.range(0, RAD * 0.55)
			var sp: float = R.range(40, 210) * POWER
			ps.spawn(SIM.P.FIRE, M.cos(a) * d, Y + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.8 - 40, R.range(0.55, 1.15), 0, R.range(RAD * 0.22, RAD * 0.46), 0, SIM.PF.SMOKES | SIM.PF.BIG if R.chance(0.45) else 0)
		for i in 5:
			var a: float = R.range(0, M.TAU)
			var d: float = R.range(RAD * 0.1, RAD * 0.5)
			ps.spawn(SIM.P.SMOKE, M.cos(a) * d, Y + M.sin(a) * d, M.cos(a) * 30, M.sin(a) * 20 - 30, R.range(0.9, 1.5), C.rgb(34, 29, 38), R.range(RAD * 0.15, RAD * 0.26), R.range(0.06, 0.2), SIM.PF.BIG)
		for i in 5:
			ps.spawn(SIM.P.FIRE, R.range(-RAD * 0.25, RAD * 0.25), Y, R.range(-12, 12), R.range(-180, -100), R.range(0.8, 1.3), 0, R.range(RAD * 0.24, RAD * 0.36), R.range(0, 0.1), SIM.PF.SMOKES | SIM.PF.BIG if R.chance(0.6) else 0)
		for i in int(round(10 * POWER)):
			var a: float = R.range(0, M.TAU)
			var d: float = R.range(0, RAD * 0.7)
			var sp: float = R.range(15, 100)
			ps.spawn(SIM.P.SMOKE, M.cos(a) * d, Y + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.6 - 35, R.range(1.8, 2.8), 0, R.range(RAD * 0.26, RAD * 0.44), R.range(0.12, 0.45), SIM.PF.BIG)
		for i in int(round(80 * POWER)):
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(140, 380) * POWER
			ps.spawn(SIM.P.SPARK, 0, Y, M.cos(a) * sp, M.sin(a) * sp - 70, R.range(0.18, 0.6))
		for i in int(round(40 * POWER)):
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(30, 150)
			ps.spawn(SIM.P.EMBER, M.cos(a) * RAD * 0.4, Y + M.sin(a) * RAD * 0.4, M.cos(a) * sp, M.sin(a) * sp - 75, R.range(1.2, 2.6), F[3])
		var bi := 0
		while bi < int(round(R.range(9, 14) * maxf(0.0, POWER - 0.55))):
			var a: float = -PI / 2 + R.range(-1.35, 1.35)
			var sp: float = R.range(170, 330)
			ps.spawn(SIM.P.BRAND, 0, Y, M.cos(a) * sp, M.sin(a) * sp, R.range(0.7, 1.3))
			bi += 1
		for i in int(round(RAD * 0.5)):
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SMOKE, s * R.range(0, RAD * 0.6), -R.range(1, 5 + RAD * 0.04), s * R.range(3, 9.5) * RAD, -R.range(2, 15), R.range(1.1, 2.0), st.dust, R.range(4, 7) + RAD / 6, R.range(0, 0.06), SIM.PF.BIG)
		for i in int(26 * minf(1.5, S)):
			rocks.add({ kind = SIM.B.CHUNK, x = R.range(-0.4, 0.4) * RAD, y = -3, vx = R.range(-9, 9) * RAD * 0.25, vy = -R.range(7, 16) * RAD * 0.9, g = 1, drag = 0.4, bounce = 0.3, life = R.range(1.8, 2.6), a = R.range(0, M.TAU), va = R.range(-16, 16), s = R.int_r(1, 3) })
		for i in int(round(EARTH * RAD * 4)):
			var u: float = R.range(-1, 1)
			var a := -PI / 2 + u * 0.5
			var sp: float = R.range(5, 15) * RAD * (1.0 - 0.45 * abs(u))
			ps.spawn(SIM.P.GRIT, u * 0.25 * RAD, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1.2, 2.2), R.pick([st.light, st.body, st.body, st.shade]), 2 if R.chance(0.45) else 1)
		for i in int(round(EARTH * 12)):
			ps.spawn(SIM.P.SMOKE, R.range(-0.3, 0.3) * RAD, -R.range(2, RAD * 0.6), R.range(-15, 15), -R.range(60, 190) * EARTH * 0.6, R.range(1.6, 2.6), st.dust, R.range(5, 9) * sqrt(S) + RAD / 7, R.range(0, 0.15), SIM.PF.BIG)
		flashes.append({ r = RAD * 1.05, life = 0.06, max = 0.06 })
		rings.append({ r0 = RAD * 0.45, r1 = RAD * 2.7, life = 0.34, max = 0.34, thick = 3, c = F[5] })
		rings.append({ r0 = RAD * 0.3, r1 = RAD * 1.6, life = 0.22, max = 0.22, thick = 1.8, c = F[3] })

	func _on_land(x: float, y: float) -> void:
		blazes.add(x, y - 0.25, R.range(0.9, 1.5), R.range(0.55, 0.85))

	func update(dt: float) -> void:
		t += dt
		for a in [flashes, rings]:
			for i in range(a.size() - 1, -1, -1):
				a[i].life -= dt
				if a[i].life <= 0:
					a.remove_at(i)
		rocks.update(dt)
		for b in rocks.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 3:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(10, 55) * 0.6, -R.range(2, 22), R.range(0.3, 0.65), st.dust, R.range(1.3, 2.8))
		blazes.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t: float, o: Dictionary) -> void:
		SELF.scorch(p, F, self.t, 22 * S, 1.2 + RAD / 14, 1.0 - M.smooth(SELF.META.duration - 1.2, SELF.META.duration - 0.2, self.t))
		ps.draw(p, "back")
		blazes.drawBack(p)
		var k := self.t / 0.5
		if k < 1:
			SIM.band(p, 0, 0.5, 80 * S * M.ease("outCubic", k), 0.16, maxf(1.0, (2 + RAD / 9) * (1 - k)), 1.15 - k, [st.body, st.light, F[3], F[6]], func(g) -> bool: return M.sin(g) < 0)

	func draw(p, t: float, o: Dictionary) -> void:
		var k := self.t / 0.5
		if k < 1:
			SIM.band(p, 0, 0.5, 80 * S * M.ease("outCubic", k), 0.16, maxf(1.0, (2 + RAD / 9) * (1 - k)), 1.15 - k, [st.body, st.light, F[3], F[6]], func(g) -> bool: return M.sin(g) >= 0)
		for b in rocks.list:
			SELF.rock(p, b, st)
		ps.draw(p, "front")
		for f in flashes:
			var k2: float = f.life / f.max
			var r: float = f.r * (0.8 + 0.2 * k2)
			p.circle(0, Y, r + 1.2, F[2])
			p.circle(0, Y, r, F[6] if k2 > 0.45 else F[5])
			p.circle(0, Y, r * 0.6, C.WHITE if k2 > 0.45 else F[6])
		for r in rings:
			var k2: float = r.life / r.max
			var e := 1.0 - M.pow(k2, 3.0)
			p.ring(0, Y, r.r0 + (r.r1 - r.r0) * e, maxf(1.0, r.thick * k2 + 0.4), r.c, minf(1.0, k2 * 1.6))
		lights.draw(p)
