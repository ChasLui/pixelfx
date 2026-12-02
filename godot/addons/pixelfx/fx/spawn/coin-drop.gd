const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Coin drop",
	desc = "An enemy goes up in a soft poof and gold coins spin out of it, bounce with a glint on each hit, settle on the floor, twinkle, and wink out one by one.",
	tags = ["spawn", "death", "loot", "coins", "gold", "drop", "pickup", "ground", "one-shot"],
	size = Vector2i(160, 88),
	origin = Vector2i(80, 78),
	duration = 3.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#2a1606", "#5c3208", "#9a5a0c", "#d48c14", "#f5b82a", "#ffe066", "#fff6c4", "#ffffff"],
		smoke = ["#3a3450", "#6c6688", "#a8a2c0", "#dcd8ea"],
		coins = 7,
		seed = 23,
	},
}

const CY := -16.0
const COIN := ["..oooo..", ".ohhlmo.", "ohlmmmdo", "ohmdhmdo", "olmdhmdo", "olmmmmdo", ".oddddo.", "..oooo.."]
const FLAT := [".lhhhl.", "olmmmdo", ".odddo."]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const COIN := ["..oooo..", ".ohhlmo.", "ohlmmmdo", "ohmdhmdo", "olmdhmdo", "olmmmmdo", ".oddddo.", "..oooo.."]
	const FLAT := [".lhhhl.", "olmmmdo", ".odddo."]
	const CY := -16.0

	var F: Array
	var SM: Array
	var PAL: Dictionary
	var R
	var ps
	var lights
	var coins := []
	var balls := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		SM = C.fit(o.smoke, 4)
		R = RNG.Rng.new(o.seed)
		PAL = { o = F[1], h = F[6], l = F[5], m = F[4], d = F[3] }
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, F[6], F[5], F[3]] })
		lights = SIM.Lights.new()
		for i in 10:
			var a: float = (float(i) / 10.0) * M.TAU + R.range(-0.25, 0.25)
			var sp: float = R.range(60, 100)
			var life: float = R.range(0.55, 0.85)
			balls.append({ x = M.cos(a) * 2.0, y = CY + M.sin(a) * 2.0, vx = M.cos(a) * sp, vy = M.sin(a) * sp * 0.7 - 10.0, r = R.range(4, 6), life = life, max = life })
		var n: int = o.coins
		for i in n:
			var u: float = (float(i) / float(n - 1) - 0.5) if n > 1 else 0.0
			var a: float = -PI / 2.0 + u * 1.6 + R.range(-0.1, 0.1)
			var sp: float = R.range(230, 300)
			coins.append({ x = R.range(-3, 3), y = CY, vx = M.cos(a) * sp * 0.4, vy = M.sin(a) * sp, ph = R.range(0, M.TAU), w = R.range(9, 15) * R.sign_r(), rest = false, hits = 0, out = 2.15 + i * 0.07 + R.range(0, 0.1), glint = R.range(1.2, 1.9), born = R.range(0.04, 0.12) })
		for i in 8:
			var a: float = R.range(0, M.TAU)
			var sp: float = R.range(50, 120)
			ps.spawn(SIM.P.STAR, 0, CY, M.cos(a) * sp, M.sin(a) * sp - 20.0, R.range(0.3, 0.6), R.pick([C.WHITE, F[6], F[5]]), R.range(0.8, 1.8))
		lights.add(0, CY, 44, F[4], 0.7, 0.4)
		lights.add(0, CY, 20, C.WHITE, 0.7, 0.1)

	func _draw_coin(p, x: float, y: float, ph: float) -> void:
		var c: float = M.cos(ph)
		var sx: float = abs(c)
		if sx < 0.28:
			for dy in range(-3, 4):
				p.px(x, y + dy, F[1] if absi(dy) == 3 else (F[6] if dy < 0 else F[5]))
			if sx > 0.12:
				for dy in range(-2, 3):
					p.px(x + (1.0 if c > 0 else -1.0), y + dy, F[3])
			return
		var half: float = 4.0 * sx
		var px0 := int(floor(x - half))
		var px1 := int(ceil(x + half))
		var px := px0
		while px < px1:
			var col: int = int(floor((px + 0.5 - x) / sx + 4.0))
			if col >= 0 and col <= 7:
				if c < 0:
					col = 7 - col
				for row in 8:
					var ch: String = COIN[row][col]
					if ch != ".":
						p.px(px, int(M.jround(y - 4 + row)), PAL[ch])
			px += 1

	func update(dt: float) -> void:
		t += dt
		for i in range(balls.size() - 1, -1, -1):
			var b: Dictionary = balls[i]
			b.life -= dt
			if b.life <= 0.0:
				balls.remove_at(i)
				continue
			b.vx -= b.vx * 7.0 * dt
			b.vy -= b.vy * 7.0 * dt + 26.0 * dt
			b.x += b.vx * dt
			b.y += b.vy * dt
		for c in coins:
			if not c.get("gone", false) and t >= c.out:
				c.gone = true
				for j in 5:
					var a: float = R.range(-PI, 0)
					var sp: float = R.range(25, 60)
					ps.spawn(SIM.P.STAR, c.x, -3, M.cos(a) * sp, M.sin(a) * sp, R.range(0.3, 0.55), R.pick([C.WHITE, F[6], F[5]]), R.range(0.7, 1.4))
				lights.add(c.x, -3, 14, F[5], 0.6, 0.2)
			if t < c.born or t > c.out or c.rest:
				continue
			c.vy += 820.0 * dt
			c.vx -= c.vx * 0.4 * dt
			c.x += c.vx * dt
			c.y += c.vy * dt
			c.ph += c.w * dt
			if c.y >= -1.5 and c.vy > 0.0:
				c.y = -1.5
				c.hits += 1
				ps.spawn(SIM.P.STAR, c.x, -3, 0, -8, 0.25, C.WHITE, 2.2 if c.hits == 1 else 1.4)
				for j in 2:
					ps.spawn(SIM.P.DUST, c.x + R.range(-1, 1), -0.5, R.sign_r() * R.range(8, 24), -R.range(2, 8), R.range(0.25, 0.45), SM[1], R.range(1, 1.8))
				lights.add(c.x, -3, 12, F[5], 0.5, 0.15)
				if c.vy > 110.0:
					c.vy *= -0.45
					c.vx *= 0.7
					c.w = c.w * 0.8 + R.range(-2, 2)
				else:
					c.rest = true
					c.vx = 0.0
					c.vy = 0.0
					c.restAt = t
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		for c in coins:
			if c.rest and t < c.out:
				p.glow(c.x, -1, 7, F[4], 0.18)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		for layer in [0, 1, 2]:
			for b in balls:
				var age: float = b.max - b.life
				var k: float = b.life / b.max
				var r: float = b.r * (0.6 + 0.6 * M.ease("outCubic", M.clamp(age / 0.2))) * (k / 0.35 if k < 0.35 else 1.0)
				if r < 0.6:
					continue
				if layer == 0:
					p.disc(b.x + r * 0.15, b.y + r * 0.2, r, SM[1], 0.8)
				elif layer == 1:
					p.disc(b.x - r * 0.06, b.y - r * 0.08, r * 0.86, SM[1] if b.y > CY + 2 else SM[2], 0.85)
				elif b.y < CY + 2:
					p.disc(b.x - r * 0.28, b.y - r * 0.34, r * 0.4, SM[3], 0.85)
		if t < 0.07:
			var k: float = t / 0.07
			p.circle(0, CY, 8 + 2 * k, F[6])
			p.circle(0, CY, 6 + 2 * k, C.WHITE)
			SIM.flare(p, 0, CY, 16.0 * (1.0 - k * 0.5), 1.0 - k, F)
		for c in coins:
			if t < c.born or t > c.out + 0.12:
				continue
			if t > c.out:
				var k: float = (t - c.out) / 0.12
				SIM.sparkle(p, c.x, -2, int(M.jround(5 * (1 - k))), C.WHITE, F[5], 0.5)
				p.ring(c.x, -3, 2 + 5 * M.ease("outCubic", k), 1, F[6], 1.1 - k)
				continue
			if c.rest:
				p.sprite(FLAT, PAL, int(M.jround(c.x)) - 3, -3)
				p.glow(c.x, -2, 6, F[5], 0.25)
				var g: float = fmod(t - c.restAt + c.glint, 0.95) / 0.95
				if g < 0.2:
					SIM.sparkle(p, c.x - 1, -3, int(M.jround(3 * M.sin((g / 0.2) * PI))), C.WHITE, F[5], 0.4)
			else:
				_draw_coin(p, c.x, c.y, c.ph)
				p.glow(c.x, c.y, 8, F[4], 0.3)
				if abs(M.cos(c.ph)) > 0.96:
					p.px(c.x - 1, c.y - 2, C.WHITE)
		ps.draw(p, "front")
		lights.draw(p)
