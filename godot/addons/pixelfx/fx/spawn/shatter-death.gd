const RNG = preload("res://addons/pixelfx/core/rng.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Shatter death",
	desc = "Frost races up the body and seals it in faceted ice, a glint sweeps it, cracks spread from the chest, then it bursts into its own facets that tumble, bounce and melt.",
	tags = ["spawn", "death", "ice", "freeze", "shatter", "shards", "one-shot"],
	size = Vector2i(172, 96),
	origin = Vector2i(84, 84),
	duration = 3.3,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#0e1636", "#1a2f66", "#2557a3", "#3488d6", "#5fc0f0", "#a2e6ff", "#dcf8ff", "#ffffff"],
		seed = 14,
	},
}

const ACT := {
	onBody = true,
	poses = [
		[-0.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.08, { turn = 0.9, lean = -2, crouch = 2, fx = -9, fy = -31, bx = 9, by = -31, ffx = -3, fbx = 4 }, "snap"],
		[0.3, { turn = 0.9, lean = -3, crouch = 2, fx = -9, fy = -34, bx = 9, by = -31, ffx = -3, fbx = 4 }],
		[0.5, { turn = 0.9, lean = -2, crouch = 2, fx = -9, fy = -31, bx = 9, by = -31, ffx = -3, fbx = 4 }],
		[3.3, { turn = 0.9, lean = -2, crouch = 2, fx = -9, fy = -31, bx = 9, by = -31, ffx = -3, fbx = 4 }],
	],
	hits = [{ t = 0.5, stop = 0.02, shake = 0.06, amp = 1 }, { t = 1.4, stop = 0.09, shake = 0.26, amp = 3 }],
}

const LOCK := 0.5
const CRACK := 1.05
const BURST := 1.4

static func actor_alpha(t: float, _o) -> float:
	return 1.0 if t < BURST else 0.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/shatter-death.gd")
	const LIB = preload("res://addons/pixelfx/fx/spawn/_lib.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const LOCK := 0.5
	const CRACK := 1.05
	const BURST := 1.4

	var F: Array
	var R
	var body
	var W := 0
	var H := 0
	var X0 := 0
	var Y0 := 0
	var ice: PackedInt32Array
	var col: PackedInt64Array
	var glass: PackedInt64Array
	var solid: PackedByteArray
	var seeds := []
	var spikes := []
	var IX := 0
	var IY := 0
	var cracks := []
	var ps
	var bits
	var lights
	var pieces := []
	var rime := []
	var t := 0.0
	var locked := false
	var cracked := false
	var burst := false

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		body = LIB.body_of(o.actor, F)
		W = body.w + 2
		H = body.h + 1
		X0 = body.x - 1
		Y0 = body.y - 1
		ice = PackedInt32Array()
		ice.resize(W * H)
		ice.fill(-1)
		col = PackedInt64Array()
		col.resize(W * H)
		glass = PackedInt64Array()
		glass.resize(W * H)
		solid = PackedByteArray()
		solid.resize(W * H)
		for y in H:
			for x in W:
				var mx := x - 1
				var my := y - 1
				if body.on(mx, my) or (my < body.h - 1 and (body.on(mx - 1, my) or body.on(mx + 1, my) or body.on(mx, my - 1) or body.on(mx, my + 1))):
					ice[y * W + x] = 0
		for i in 22:
			var x := 0.0
			var y := 0.0
			var tries := 0
			while true:
				x = R.range(0, W)
				y = R.range(0, H)
				if ice[int(floor(y)) * W + int(floor(x))] >= 0:
					break
				tries += 1
				if tries >= 40:
					break
			seeds.append([x, y])
		for y in H:
			for x in W:
				var i := y * W + x
				if ice[i] < 0:
					continue
				var d1 := 1e9
				var d2 := 1e9
				var k := 0
				for j in seeds.size():
					var sd: Array = seeds[j]
					var d: float = sqrt(M.pow(x + 0.5 - sd[0], 2.0) + M.pow((y + 0.5 - sd[1]) * 0.85, 2.0))
					if d < d1:
						d2 = d1
						d1 = d
						k = j
					elif d < d2:
						d2 = d
				ice[i] = k
				var sd2: Array = seeds[k]
				var lit: float = M.clamp(0.55 + 0.35 * (RNG.rand(k, 41) - 0.5) - 0.5 * ((sd2[0] - W / 2.0) / W) - 0.55 * ((sd2[1] - H / 2.0) / H))
				var cell = body.cell(x - 1, y - 1)
				var own = null
				if cell != null:
					own = cell.c
				col[i] = C.mix(own, F[4], 0.36) if own != null and own != 0 else F[3]
				glass[i] = F[3 + mini(2, int(floor(lit * 3.0)))]
				var sc := 0
				if d2 - d1 < 0.42 and (own == null or own == 0):
					sc = F[6] if lit > 0.5 else F[5]
				elif d2 - d1 < 0.42:
					col[i] = C.mix(col[i], F[6], 0.45)
				if not _at(x - 1, y) or not _at(x, y - 1):
					sc = F[6]
				if not _at(x + 1, y) or (not _at(x, y + 1) and y < H - 1):
					sc = F[3]
				if sc != 0:
					col[i] = sc
					solid[i] = 1
		for i in 7:
			var x: int = R.int_r(1, W - 2)
			var y0: int = R.int_r(2, H - 3)
			var y := y0
			while y > 0 and _at(x, y - 1):
				y -= 1
			if _at(x, y):
				spikes.append({ x = X0 + x + 0.5, base = Y0 + y + 1, h = R.range(3, 6), w = R.range(2.5, 3.5), lean = R.range(-2.5, 2.5), at = LOCK + R.range(-0.02, 0.08) })
		for sd in [-1, 1]:
			for i in 2:
				var h: float = R.range(5, 7) if i else R.range(8, 11)
				spikes.append({ x = sd * (R.range(11, 13) if i else R.range(7, 9)), base = 0, h = h, w = 3.5 if i else 4.5, lean = sd * h * R.range(0.25, 0.45), at = R.range(0.08, 0.2) })
		IX = int(M.jround(W * 0.48))
		IY = int(M.jround(H * 0.42))
		for i in 7:
			_walk(IX, IY, (float(i) / 7.0) * M.TAU + R.range(-0.3, 0.3), 20.0)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, F[6], F[5], F[4]], haze = F[5] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()

	func _at(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < W and y < H and ice[y * W + x] >= 0

	func _walk(x: float, y: float, a: float, ln: float) -> void:
		var pts := [[x, y]]
		var s := 0
		while s < ln:
			a += R.range(-0.5, 0.5)
			x += M.cos(a) * R.range(1.4, 2.4)
			y += M.sin(a) * R.range(1.4, 2.4)
			if not _at(int(floor(x)), int(floor(y))):
				break
			pts.append([x, y])
			if pts.size() > 3 and cracks.size() < 18 and R.chance(0.15):
				_walk(x, y, a + R.sign_r() * R.range(0.6, 1.1), ln / 2.0)
			s += 1
		cracks.append(pts)

	func _level(tt: float) -> float:
		return H * (1.0 - M.ease("outCubic", M.clamp(tt / LOCK)))

	func _shatter() -> void:
		var cells := {}
		var order := []
		for y in H:
			for x in W:
				var k := ice[y * W + x]
				if k < 0:
					continue
				if not cells.has(k):
					cells[k] = []
					order.append(k)
				var i := y * W + x
				cells[k].append([x, y, col[i] if solid[i] != 0 else C.mix(col[i], glass[i], 0.3)])
		for k in order:
			var px: Array = cells[k]
			var cx := 0.0
			var cy := 0.0
			for e in px:
				cx += e[0] + 0.5
				cy += e[1] + 0.5
			cx /= px.size()
			cy /= px.size()
			var map := {}
			var rr := 0.0
			for e in px:
				rr = maxf(rr, sqrt(M.pow(e[0] + 0.5 - cx, 2.0) + M.pow(e[1] + 0.5 - cy, 2.0)))
			rr += 1.0
			for e in px:
				map["%d,%d" % [int(M.jround(e[0] + 0.5 - cx)), int(M.jround(e[1] + 0.5 - cy))]] = e[2]
			var dx: float = cx - IX
			var dy: float = cy - IY
			var d: float = sqrt(dx * dx + dy * dy)
			if d == 0:
				d = 1
			var sp: float = R.range(55, 115)
			var life: float = R.range(1.3, 1.85)
			pieces.append({ id = pieces.size() + 1, x = X0 + cx, y = Y0 + cy, vx = (dx / d) * sp + R.range(-18, 18), vy = (dy / d) * sp * 0.6 - R.range(110, 220), a = 0.0, va = R.range(-9, 9), r = rr, map = map, life = life, max = life, rest = false, n = px.size() })
		for i in 64:
			var a: float = -PI / 2.0 + R.range(-1.45, 1.45)
			var sp: float = R.range(60, 180)
			bits.add({ kind = SIM.B.SHARD, x = X0 + IX + R.range(-6, 6), y = Y0 + IY + R.range(-8, 8), vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 0.85, drag = 0.6, bounce = 0.3, life = R.range(0.9, 1.6), a = R.range(0, M.TAU), va = R.range(-20, 20), s = R.range(1.5, 3.2), c = R.pick([F[7], F[6], F[5]]) })
		for i in 14:
			ps.spawn(SIM.P.VAPOUR, R.range(-10, 10), -R.range(1, 20), R.sign_r() * R.range(20, 80), -R.range(4, 20), R.range(0.6, 1.1), F[6] if R.chance(0.5) else F[5], R.range(2.5, 4.5))
		for i in 16:
			ps.spawn(SIM.P.STAR, R.range(-16, 16), -R.range(4, 38), R.range(-40, 40), -R.range(10, 60), R.range(0.4, 1), R.pick([C.WHITE, F[6]]), R.range(1, 2.4))
		lights.add(0, Y0 + IY, 46, C.WHITE, 0.75, 0.14)
		lights.add(0, Y0 + IY, 70, F[4], 0.6, 0.5)

	func update(dt: float) -> void:
		t += dt
		if t < LOCK:
			var y: float = Y0 + _level(t)
			if R.chance(0.7):
				ps.spawn(SIM.P.STAR, R.range(-10, 10), y, R.range(-12, 12), -R.range(0, 18), R.range(0.25, 0.5), C.WHITE if R.chance(0.5) else F[6], R.range(0.8, 1.8))
			if R.chance(0.25):
				ps.spawn(SIM.P.VAPOUR, R.range(-8, 8), -1, R.sign_r() * R.range(15, 50), -R.range(2, 10), R.range(0.6, 1), F[6], R.range(2, 3.5))
		if not locked and t >= LOCK:
			locked = true
			lights.add(0, -20, 54, F[4], 0.6, 0.3)
			for i in 6:
				ps.spawn(SIM.P.STAR, R.range(-12, 12), -R.range(4, 36), 0, -4, R.range(0.35, 0.7), R.pick([C.WHITE, F[6]]), R.range(1.2, 2.4))
		if locked and t < CRACK and R.chance(0.08):
			ps.spawn(SIM.P.STAR, R.range(-11, 11), -R.range(2, 36), 0, -3, R.range(0.3, 0.6), R.pick([C.WHITE, F[6]]), R.range(0.8, 2))
		if not cracked and t >= CRACK:
			cracked = true
			for i in 5:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(60, 150)
				bits.add({ kind = SIM.B.SHARD, x = X0 + IX, y = Y0 + IY, vx = M.cos(a) * sp, vy = M.sin(a) * sp - 60.0, g = 0.8, drag = 0.6, bounce = 0.3, life = R.range(0.5, 0.9), a = R.range(0, M.TAU), va = R.range(-20, 20), s = R.range(1, 2), c = F[6] })
			lights.add(0, Y0 + IY, 24, C.WHITE, 0.7, 0.1)
		if not burst and t >= BURST:
			burst = true
			_shatter()
		for i in range(pieces.size() - 1, -1, -1):
			var q: Dictionary = pieces[i]
			q.life -= dt
			if q.life <= 0.0:
				pieces.remove_at(i)
				continue
			if q.rest:
				if t < SELF.META.duration - 0.9 and R.chance(0.02):
					ps.spawn(SIM.P.VAPOUR, q.x, q.y - 1, R.range(-4, 4), -R.range(4, 10), R.range(0.5, 0.8), F[5], R.range(1.5, 2.5))
				continue
			q.vy += 900.0 * dt
			q.vx -= q.vx * 0.5 * dt
			q.x += q.vx * dt
			q.y += q.vy * dt
			q.a += q.va * dt
			var g: float = -q.r * 0.55
			if q.y > g and q.vy > 0.0:
				q.y = g
				if q.vy > 90.0:
					rime.append({ x = q.x, w = 2 + q.r * 0.6, t0 = t })
					q.vy *= -0.32
					q.vx *= 0.65
					q.va = q.va * 0.5 + R.range(-4, 4)
					if q.n > 8:
						ps.spawn(SIM.P.STAR, q.x, q.y, 0, -6, 0.3, C.WHITE, 1.2)
					for j in 2:
						ps.spawn(SIM.P.DUST, q.x + R.range(-2, 2), -0.5, R.sign_r() * R.range(10, 30), -R.range(2, 8), R.range(0.3, 0.5), F[5], R.range(1.2, 2))
				elif abs(q.vx) > 12:
					q.vy = 0.0
					q.vx *= 0.9
					q.va *= 0.85
				else:
					q.rest = true
					q.vx = 0.0
					q.vy = 0.0
		bits.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k: float = M.smooth(0.1, LOCK, t) * (1.0 - M.smooth(BURST + 0.6, BURST + 1.6, t))
		var reach: float = 6 + 12 * M.smooth(0, LOCK + 0.3, t)
		if k > 0:
			for x in range(int(floor(-reach)), int(ceil(reach)) + 1):
				var h: float = RNG.rand(x, 17)
				var e: float = 1.0 - abs(x) / (reach + 1)
				p.dot(x, 0, C.WHITE if h < 0.3 else F[6], k * minf(1.0, e * 2.0))
				if h < 0.5:
					p.dot(x, 1, F[5], k * e)
				if h < 0.35 and e > 0.3:
					p.dot(x, -1, F[6], k * e)
			p.glow(0, -2, 26, F[4], 0.25 * k)
		for r in rime:
			var a: float = M.clamp((t - r.t0) / 0.08) * (1.0 - M.smooth(SELF.META.duration - 1, SELF.META.duration - 0.15, t))
			var x := int(floor(r.x - r.w))
			while x <= r.x + r.w:
				var h: float = RNG.rand(x, 23)
				if h < 0.7:
					p.dot(x, 0, C.WHITE if h < 0.25 else F[6], a)
				if h < 0.3:
					p.dot(x, 1, F[5], a * 0.7)
				x += 1
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		if not burst:
			var lv: float = _level(t)
			var shake: float = ((1.0 if int(floor(t * 50.0)) % 2 else -1.0) * (1.0 if t > BURST - 0.15 else 0.5)) if (t > CRACK and t < BURST) else 0.0
			var glint: float = fmod((t - LOCK) * 0.9, 1.6) if t > LOCK else -1.0
			for y in H:
				if y < int(floor(lv)):
					continue
				for x in W:
					var i := y * W + x
					if ice[i] < 0:
						continue
					var col0: int = (C.WHITE if RNG.rand(x, 5) < 0.6 else F[6]) if y == int(floor(lv)) and t < LOCK else (C.WHITE if t >= LOCK and t < LOCK + 0.05 else col[i])
					var g: float = abs((x + (H - y) * 0.6) / (W + H * 0.6) - glint)
					var on: bool = glint >= 0 and glint <= 1
					if on and g < 0.035:
						col0 = C.WHITE
					elif on and g < 0.07 and col0 != BITS.i32(F[3]):
						col0 = F[6]
					p.px(X0 + x + shake, Y0 + y, col0)
					if solid[i] == 0 and col0 == col[i]:
						p.blend(X0 + x + shake, Y0 + y, glass[i], 0.3)
			for y in range(maxi(0, int(floor(lv)) - 1), H + 1):
				for x in range(-1, W + 1):
					if not _at(x, y) and (_at(x - 1, y) or _at(x + 1, y) or (_at(x, y + 1) and y + 1 >= lv) or _at(x, y - 1)) and y < H:
						p.px(X0 + x + shake, Y0 + y, F[0])
			for s in spikes:
				var g: float = M.ease("outBack", M.clamp((t - s.at) / 0.12), 2.4)
				if g > 0:
					SIM.crystal(p, s.x + shake, s.base, s.h * g, s.w, s.lean * g, F, { white = t < s.at + 0.04 })
			if cracked:
				var k: float = M.clamp((t - CRACK) / 0.25)
				for pts in cracks:
					var n := int(floor(pts.size() * k))
					for i in n:
						var pt: Array = pts[i]
						var fresh: bool = i > n - 3 and t - CRACK < 0.3
						p.px(X0 + pt[0] + shake, Y0 + pt[1], C.WHITE if fresh else F[7])
						if not fresh:
							p.px(X0 + pt[0] + shake, Y0 + pt[1] + 1, F[1])
			p.glow(0, -18, 30, F[4], 0.18 * M.smooth(0, LOCK, t))
			if t > LOCK and t < LOCK + 0.18:
				SIM.sparkle(p, -4, Y0 + 8, int(M.jround(8 * (1 - (t - LOCK) / 0.18))), C.WHITE, F[5], 0.6)
		elif t < BURST + 0.08:
			var k: float = (t - BURST) / 0.08
			p.circle(X0 + IX, Y0 + IY, 10 * (1 - k) + 3, C.WHITE)
		for q in pieces:
			var ca: float = M.cos(q.a)
			var sa: float = M.sin(q.a)
			var fade: float = minf(1.0, q.life / 0.5)
			var r := int(ceil(q.r))
			for py in range(-r, r + 1):
				for px in range(-r, r + 1):
					var ux: int = int(M.jround(px * ca + py * sa))
					var uy: int = int(M.jround(-px * sa + py * ca))
					var cc = q.map.get("%d,%d" % [ux, uy])
					if cc != null and RNG.rand(ux, uy, q.id) < fade:
						p.px(int(floor(q.x)) + px, int(floor(q.y)) + py, C.WHITE if q.max - q.life < 0.05 else cc)
			if q.n > 6:
				p.glow(q.x, q.y, 6, F[5], 0.2 * fade)
		bits.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
