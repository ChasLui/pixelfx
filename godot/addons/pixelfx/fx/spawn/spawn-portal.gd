const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Spawn portal",
	desc = "A rift tears open on the floor and swirls, belches violet smoke and sparks, spits a fountain of wisps up out of itself, then twists shut with a pop.",
	tags = ["spawn", "portal", "summon", "rift", "arcane", "smoke", "ground", "one-shot"],
	size = Vector2i(208, 150),
	origin = Vector2i(104, 122),
	duration = 3.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#12081f", "#2a0f4d", "#481b8c", "#7330d0", "#a35cff", "#cf9bff", "#f1dcff", "#ffffff"],
		width = 28,
		seed = 6,
	},
}

const OPEN := 0.3
const BELCH := [0.52, 0.76]
const BURST := 1.0
const SHUT := 1.9
const POP := 2.22
const SY := 0.34

static var VOID: int = C.hex("#06030b")

static func radius(t: float, RX: float) -> float:
	if t < OPEN:
		return RX * M.ease("outBack", M.clamp(t / OPEN), 2.2)
	if t < SHUT:
		return RX * (1.0 + 0.035 * M.sin(t * 9.0) + 0.1 * M.exp(-M.pow(t - BURST - 0.05, 2.0) / 0.006))
	var k: float = M.clamp((t - SHUT) / (POP - SHUT))
	return RX * (1.0 + 0.1 * M.sin((k / 0.35) * PI * 0.5) if k < 0.35 else 1.1 * (1.0 - M.pow((k - 0.35) / 0.65, 1.6)))

static func spin_at(t: float) -> float:
	return t * 2.4 + 1.5 * M.smooth(BURST - 0.1, BURST + 0.3, t) + 10.0 * M.pow(M.clamp((t - SHUT) / (POP - SHUT)), 2.2)

static func lip_at(th: float, spin: float) -> float:
	return 1.0 + 0.05 * M.noise(th * 3.0 + spin * 0.6, 5) + 0.035 * M.noise(th * 8.0 - spin * 1.3, 9)

static func _merge_ly(p, sp: int) -> void:
	if sp >= 0:
		var ly0 := sp & 0xFFFF
		var ly1 := sp >> 16
		if ly0 < p.frame.light_y0:
			p.frame.light_y0 = ly0
		if ly1 > p.frame.light_y1:
			p.frame.light_y1 = ly1
		p.frame.has_light = true

static func _pack_pal(pal: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(pal.size())
	for i in pal.size():
		out[i] = int(pal[i])
	return out

static func hole(p, pal: Array, rx: float, spin: float, heat: float, wind := 2.3) -> void:
	if rx < 1:
		return
	var ry: float = rx * SY
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.kfa_spawn_portal_hole(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _pack_pal(pal), PackedInt32Array([p.w, p.h, p.ox, p.oy, VOID]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, rx, ry, spin, heat, wind]))
			_merge_ly(p, sp)
			return
	p.shade(-rx - 2, -ry - 2, rx + 2, ry + 2, func(x: float, y: float, out) -> void:
		var u: float = x / rx
		var v: float = y / ry
		var q: float = sqrt(u * u + v * v)
		var th: float = M.atan2(v, u)
		var lp: float = lip_at(th, spin)
		if q > lp:
			return
		var w: float = q / lp
		out.c = (pal[2] if w > 0.86 else pal[1]) if v < 0 and w > 0.72 else (pal[0] if w > 0.55 else VOID))
	var n: int = maxi(40, int(M.jround(rx * 5.0)))
	for i in 3:
		for j in n + 1:
			var q: float = 0.14 + 0.82 * (float(j) / n)
			var th: float = spin + (i * M.TAU) / 3.0 - wind * M.log(q)
			var lp: float = lip_at(th, spin)
			var x: float = M.cos(th) * q * lp * rx
			var y: float = M.sin(th) * q * lp * ry
			var col: int = (C.WHITE if heat > 1.1 else pal[6]) if q > 0.8 else (pal[5] if q > 0.55 else (pal[4] if q > 0.32 else pal[3]))
			p.dot(x, y, col, 1.0 if q > 0.3 else q / 0.3)
			if q > 0.4 and j % 2 == 0:
				var t2: float = th - 0.32
				var x2: float = M.cos(t2) * q * 0.94 * lp * rx
				var y2: float = M.sin(t2) * q * 0.94 * lp * ry
				p.dot(x2, y2, pal[4] if q > 0.7 else pal[3], 0.85)
	p.glow(0, 0, rx * 0.45, pal[3], 0.35 * heat)

static func lip(p, pal: Array, rx: float, spin: float, heat: float, near: bool) -> void:
	if rx < 1:
		return
	var ry: float = rx * SY
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.kfa_spawn_portal_lip(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _pack_pal(pal), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if near else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, rx, ry, spin, heat]))
			_merge_ly(p, sp)
			return
	var n: int = int(ceil(rx * 7.0))
	for j in n:
		var th: float = (float(j) / n) * M.TAU
		var s: float = M.sin(th)
		if (s >= 0) != near:
			continue
		var l: float = lip_at(th, spin)
		var x: float = M.cos(th) * rx * l
		var y: float = s * ry * l
		var f: float = M.noise(th * 9.0 + spin * 3.0, 13)
		p.dot(M.cos(th) * (rx * l + 1.2), s * (ry * l + 1), pal[1])
		p.dot(x, y, (C.WHITE if f > -0.3 or heat > 1.1 else pal[6]) if near else (pal[6] if f > 0.2 else pal[5]))
		if j % 6 == 0:
			p.glow(x, y, 7, pal[5], (0.3 if near else 0.2) * minf(1.4, heat))

static func ring(p, pal: Array, r: Dictionary, t: float, near: bool) -> void:
	var k: float = (t - r.t0) / r.life
	if k < 0 or k >= 1:
		return
	SIM.band(p, 0, 0, r.r0 + (r.r1 - r.r0) * M.ease("outCubic", k), SY * 0.62, maxf(1.0, r.th * (1 - k)), 1.15 - k, pal, func(g: float) -> bool: return (M.sin(g) >= 0) == near, r.hot and k < 0.15)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/spawn-portal.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const OPEN := 0.3
	const BURST := 1.0
	const SHUT := 1.9
	const POP := 2.22
	const SY := 0.34

	var F: Array
	var SM: Array
	var RX: float
	var DUST: int
	var R
	var ps
	var rocks
	var lights
	var swirl := []
	var wisps := []
	var rings := []
	var done := {}
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		RX = o.width
		R = RNG.Rng.new(o.seed)
		var fume: int = C.hex("#3a3046")
		SM = [C.mix(F[4], fume, 0.4), C.mix(F[3], fume, 0.3), C.mix(F[5], fume, 0.55)]
		DUST = C.hex("#5a5070")
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[7], F[6], F[5], F[3]] })
		rocks = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()

	func _add_swirl(r0: float) -> void:
		swirl.append({ a = R.range(0, M.TAU), r = r0, w = R.range(2.2, 4), inv = R.range(0.3, 0.7), c = R.pick([C.WHITE, F[6], F[6], F[5]]) })

	func _pull() -> void:
		var a: float = R.range(PI * 1.03, PI * 1.97)
		var D: float = R.range(40, 86)
		var T: float = R.range(0.24, 0.42)
		var x: float = M.cos(a) * D * 1.08
		var y: float = M.sin(a) * D * 0.85
		var l: float = sqrt(x * x + y * y)
		var v: float = (0.6 * l) / (1.0 - M.exp(-0.6 * T))
		ps.spawn(SIM.P.MOTE, x, y, (-x / l) * v, (-y / l) * v, T, R.pick([C.WHITE, F[6], F[5], F[5], F[4]]), R.range(1, 1.7))

	func _puff(n: int, big: bool, sp: float) -> void:
		for i in n:
			var a: float = R.range(0, M.TAU)
			var d: float = R.range(0, 0.55) * RX
			ps.spawn(SIM.P.SMOKE, M.cos(a) * d, M.sin(a) * d * SY - 2.0, R.range(-1, 1) * sp * 0.6, -R.range(0.4, 1) * sp, R.range(1.2, 2.2) * (1.15 if big else 0.8), R.pick(SM), R.range(2.8, 4.6) * (1.15 if big else 0.9), R.range(0, 0.3) if big else R.range(0, 0.1), SIM.PF.BIG if big else 0)

	func _sparks(n: int, up: float, spread: float) -> void:
		for i in n:
			var a: float = -PI / 2.0 + R.range(-spread, spread)
			var sp: float = R.range(0.5, 1) * up
			ps.spawn(SIM.P.SPARK, R.range(-0.5, 0.5) * RX, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(0.35, 0.8))

	func _once(k: String, at: float) -> bool:
		if done.get(k, false) or t < at:
			return false
		done[k] = true
		return true

	func update(dt: float) -> void:
		t += dt
		var shutting: bool = t > SHUT and t < POP
		if (t < OPEN + 0.15 or shutting) and R.chance(0.55):
			var s: int = R.sign_r()
			var D: float = R.range(RX * 1.3, RX * 2.4)
			var T: float = R.range(0.18, 0.3)
			var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, s * D, -R.range(0, 3), -s * v, R.range(-2, 2), T, F[6] if R.chance(0.5) else F[5])
		if t > 0.1 and t < POP - 0.1 and R.chance(0.85 if shutting else (0.55 if t < BURST else 0.1)):
			_pull()
		if t < POP and t > 0.12 and R.chance(0.5 if shutting else 0.25):
			_add_swirl(R.range(1.1, 1.5))
		if _once("open", OPEN * 0.7):
			lights.add(0, -8, 50, F[4], 0.75, 0.45)
			rings.append({ t0 = t, life = 0.42, r0 = RX * 0.8, r1 = RX * 1.9, th = 2.5, hot = true })
			for i in 8:
				ps.spawn(SIM.P.DUST, R.sign_r() * R.range(0.7, 1.1) * RX, -1, R.sign_r() * R.range(10, 45), -R.range(4, 14), R.range(0.4, 0.7), DUST, R.range(1.5, 3))
		if _once("b0", 0.52):
			_puff(6, false, 34)
			_sparks(8, 210, 0.55)
			lights.add(0, -6, 44, F[4], 0.6, 0.3)
		if _once("b1", 0.76):
			_puff(8, false, 40)
			_sparks(12, 240, 0.6)
			lights.add(0, -6, 48, F[4], 0.65, 0.3)
		if _once("burst", BURST):
			lights.add(0, -26, 74, F[4], 1, 0.75)
			lights.add(0, -10, 40, C.WHITE, 0.85, 0.14)
			rings.append({ t0 = t, life = 0.55, r0 = RX * 1.0, r1 = RX * 2.5, th = 3.5, hot = true })
			rings.append({ t0 = t + 0.06, life = 0.45, r0 = RX * 0.8, r1 = RX * 1.8, th = 2, hot = false })
			_puff(18, true, 70)
			_sparks(34, 400, 0.8)
			for i in 5:
				var a: float = -PI / 2.0 + (i - 2) * 0.27 + R.range(-0.08, 0.08)
				var sp: float = R.range(185, 235)
				wisps.append({ x = R.range(-4, 4), y = -2.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp, life = R.range(0.75, 1.0), max = 1.0, tr = [], acc = 0.0, ph = R.range(0, M.TAU) })
			var stone := [C.hex("#1a1424"), C.hex("#2b2639"), C.hex("#4a4263"), C.hex("#6c6488"), C.hex("#9a91b4")]
			for i in 12:
				rocks.add({ kind = SIM.B.CHUNK, x = R.sign_r() * R.range(0.75, 1.05) * RX, y = -1, vx = R.range(-100, 100), vy = -R.range(150, 280), g = 1, drag = 0.4, bounce = 0.3, life = R.range(1.3, 1.9), a = R.range(0, M.TAU), va = R.range(-14, 14), s = R.range(1, 2.4), ramp = stone })
			for i in 14:
				ps.spawn(SIM.P.STAR, R.range(-0.8, 0.8) * RX, -R.range(4, 34), R.range(-30, 30), -R.range(10, 60), R.range(0.5, 1.1), R.pick([C.WHITE, F[6], F[5]]), R.range(0.8, 2))
		if t > OPEN and t < SHUT and R.chance(0.16):
			_puff(1, false, 22)
		if t > OPEN and t < SHUT + 0.1 and R.chance(0.06):
			_sparks(1, 160, 0.4)
		if _once("pop", POP):
			lights.add(0, -4, 50, F[4], 0.95, 0.5)
			lights.add(0, -2, 28, C.WHITE, 0.9, 0.12)
			rings.append({ t0 = t, life = 0.35, r0 = 2, r1 = RX * 1.9, th = 2.5, hot = true })
			for i in 18:
				var a: float = R.range(-PI, 0)
				var sp: float = R.range(90, 270)
				ps.spawn(SIM.P.SPARK, 0, -1, M.cos(a) * sp, M.sin(a) * sp * 0.8, R.range(0.25, 0.6))
			for i in 9:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(30, 95)
				ps.spawn(SIM.P.STAR, 0, -2, M.cos(a) * sp, M.sin(a) * sp * 0.5 - 20.0, R.range(0.4, 0.9), R.pick([C.WHITE, F[6]]), R.range(0.8, 1.8))
			for i in 6:
				ps.spawn(SIM.P.SMOKE, R.range(-6, 6), -R.range(1, 4), R.range(-34, 34), -R.range(10, 30), R.range(0.8, 1.3), SM[2], R.range(2.5, 4.5))
			for i in 14:
				ps.spawn(SIM.P.STAR, R.range(-1, 1) * RX * 0.9, -R.range(0.5, 2), R.range(-4, 4), -R.range(0, 4), R.range(0.6, 1.4), R.pick([F[6], F[5], F[5]]), R.range(0.4, 0.9), R.range(0, 0.25))
		for i in range(swirl.size() - 1, -1, -1):
			var s: Dictionary = swirl[i]
			var k: float = 2.4 if shutting else 1.0
			s.a += s.w * k * dt * (1.4 / maxf(0.3, s.r))
			s.r -= s.inv * k * dt
			if s.r < 0.25 or t > POP:
				swirl.remove_at(i)
		for i in range(wisps.size() - 1, -1, -1):
			var w: Dictionary = wisps[i]
			w.tr.push_front([w.x, w.y])
			if w.tr.size() > 12:
				w.tr.pop_back()
			w.life -= dt
			if w.life <= 0.0 or (w.vy > 0 and w.y > -2):
				for j in 8:
					var a: float = R.range(0, M.TAU)
					var sp: float = R.range(30, 120)
					ps.spawn(SIM.P.SPARK, w.x, w.y, M.cos(a) * sp + w.vx * 0.2, M.sin(a) * sp + w.vy * 0.2, R.range(0.2, 0.5))
				ps.spawn(SIM.P.STAR, w.x, w.y, 0, -6, 0.45, C.WHITE, 2.4)
				lights.add(w.x, w.y, 24, F[5], 0.65, 0.25)
				wisps.remove_at(i)
				continue
			w.vy += 360.0 * dt
			w.vx += M.sin((w.max - w.life) * 16.0 + w.ph) * 160.0 * dt
			w.vx -= w.vx * 1.1 * dt
			w.vy -= w.vy * 1.1 * dt
			w.x += w.vx * dt
			w.y += w.vy * dt
			w.acc += dt
			while w.acc > 0.03:
				ps.spawn(SIM.P.SMOKE, w.x, w.y, w.vx * 0.05, w.vy * 0.05 - 4.0, R.range(0.6, 1), SM[0], R.range(1.5, 2.4))
				w.acc -= 0.03
			if R.chance(0.3):
				ps.spawn(SIM.P.MOTE, w.x, w.y, -w.vx * 0.2 + R.range(-15, 15), -w.vy * 0.2 + R.range(-15, 15), R.range(0.2, 0.4), F[6], 0.6)
		for i in range(rings.size() - 1, -1, -1):
			if t - rings[i].t0 > rings[i].life:
				rings.remove_at(i)
		rocks.update(dt)
		for b in rocks.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 2:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(6, 30), -R.range(2, 12), R.range(0.3, 0.6), DUST, R.range(1.2, 2.4))
		ps.update(dt)
		lights.update(dt)

	func _draw_swirl(p, near: bool) -> void:
		var rx: float = SELF.radius(t, RX)
		for s in swirl:
			for j in 3:
				var a: float = s.a - j * 0.08 * (1.4 / maxf(0.3, s.r))
				var x: float = M.cos(a) * s.r * rx
				var y: float = M.sin(a) * s.r * rx * SY
				if (M.sin(a) >= 0) != near:
					continue
				p.dot(x, y - 0.5, F[5] if j else s.c, 0.9 - j * 0.3 if j else 1.0)
				if j == 0:
					p.glow(x, y, 3, F[5], 0.35)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var rx: float = SELF.radius(t, RX)
		var spin: float = SELF.spin_at(t)
		var heat: float = 0.85 + 0.15 * M.sin(t * 7.0) + 0.6 * M.exp(-M.pow(t - BURST, 2.0) / 0.01)
		if t < POP:
			p.glow(0, -4, rx * 1.8 + 10, F[4], 0.32 * M.clamp(rx / RX))
			p.glow_line(0, -2, 0, -44, rx * 0.7 + 6, F[4], 0.16 * M.clamp(rx / RX))
		if t < OPEN * 0.6:
			var k: float = t / (OPEN * 0.6)
			var L: float = RX * 1.1 * M.ease("outCubic", k)
			p.line(-L, 0, L, 0, func(u: float, _v: float) -> int: return C.WHITE if abs(u - 0.5) < 0.3 else F[6])
			p.glow_line(-L, 0, L, 0, 7, F[5], 0.6)
		if t > OPEN * 0.35 and t < POP:
			SELF.hole(p, F, rx, spin, heat + 0.4 * M.smooth(SHUT, POP, t), 2.3 + 2.6 * M.smooth(SHUT, POP - 0.05, t))
			SELF.lip(p, F, rx, spin, heat, false)
		for r in rings:
			SELF.ring(p, F, r, t, false)
		_draw_swirl(p, false)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var rx: float = SELF.radius(t, RX)
		var spin: float = SELF.spin_at(t)
		var heat: float = 0.85 + 0.15 * M.sin(t * 7.0) + 0.6 * M.exp(-M.pow(t - BURST, 2.0) / 0.01)
		if t > OPEN * 0.35 and t < POP:
			SELF.lip(p, F, rx, spin, heat, true)
		for r in rings:
			SELF.ring(p, F, r, t, true)
		_draw_swirl(p, true)
		var b: float = t - BURST
		if b > 0 and b < 0.45:
			var k: float = b / 0.45
			var top: float = -84.0 * M.ease("outExpo", M.clamp(b / 0.14))
			var bot: float = -1.0 - 60.0 * M.ease("inQuad", k)
			var w0: float = RX * 0.55 * (1.0 - k * 0.8)
			var used_nat_b := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					nat.kfa_spawn_portal_burst(p.C, SELF._pack_pal(F), PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, w0, top, bot, t]))
					used_nat_b = true
			if not used_nat_b:
				p.shade(-w0 - 1, top, w0 + 1, bot, func(x: float, y: float, out) -> void:
					var u: float = (y - bot) / (top - bot)
					var half: float = w0 * M.pow(1.0 - u, 0.8) * (0.85 + 0.15 * M.sin(y * 0.7 + t * 40.0))
					var d: float = abs(x) / maxf(0.5, half)
					if d > 1:
						return
					out.c = C.WHITE if d < 0.35 else (F[6] if d < 0.7 else F[5]))
			p.glow_line(0, bot, 0, top, w0 + 12, F[5], 0.55 * (1 - k))
			if b < 0.14:
				SIM.flare(p, 0, -4, 36.0 * (1.0 - b / 0.14), 1.0 - b / 0.14, F)
		var q: float = t - POP
		if q > -0.08 and q < 0.25:
			SIM.sparkle(p, 0, -1, int(M.jround((4.0 if q < 0 else 12.0) * (1.0 - M.clamp(q / 0.25)))), C.WHITE, F[5], 0.7 * (1.0 - M.clamp(q / 0.25)))
		rocks.draw(p)
		for w in wisps:
			var k2: float = w.life / w.max
			for i in range(1, w.tr.size()):
				var p0: Array = w.tr[i - 1]
				var p1: Array = w.tr[i]
				var u: float = float(i) / w.tr.size()
				p.line(p0[0], p0[1], p1[0], p1[1], C.WHITE if u < 0.25 else (F[6] if u < 0.55 else F[4]), 1.15 - u)
				if u < 0.35:
					p.line(p0[0] + 1, p0[1], p1[0] + 1, p1[1], F[5], 1)
			p.circle(w.x, w.y, 2, F[5])
			p.circle(w.x, w.y, 1.2, F[6])
			p.px(w.x, w.y, C.WHITE)
			p.glow(w.x, w.y, 12, F[5], 0.5 * k2 + 0.2)
		ps.draw(p, "front")
		lights.draw(p)
