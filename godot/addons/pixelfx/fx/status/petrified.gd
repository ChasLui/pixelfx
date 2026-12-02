const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Petrified",
	desc = "Turned to stone: grey creeps up from the feet behind a crackling edge that spits grit, the statue holds, cracks run through it, and it bursts into tumbling chunks and dust.",
	tags = ["status", "stone", "petrify", "petrified", "debuff", "death", "one-shot"],
	size = Vector2i(120, 74),
	origin = Vector2i(60, 64),
	duration = 3.8,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#16141c", "#2a2733", "#433f4d", "#5f5a6a", "#7d7889", "#a29dab", "#cdc8d2", "#f0edf3"], seed = 3 },
}

const READY := { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }
const REACH := { lean = 3, crouch = 2, fx = 14, fy = -29, bx = -4, by = -22, ffx = 8, fbx = -7, toeB = true }

const ACT := {
	onBody = true,
	poses = [
		[-0.16, READY],
		[0.08, { turn = 0.9, lean = -1, crouch = 2, fx = -8, fy = -24, bx = 9, by = -24 }, "snap"],
		[0.5, REACH],
		[0.95, REACH],
		[3.8, REACH],
	],
	hits = [{ t = 2.2, stop = 0.08, shake = 0.24, amp = 2 }],
}

const CREEP := 0.95
const CRACK := 1.75
const SHATTER := 2.2

static func actor_alpha(t: float, _o: Dictionary) -> float:
	return 1.0 if t < CREEP else 0.0

static func level(t: float) -> float:
	if t >= CREEP:
		return 1.2
	return 1.2 * M.smooth(0.0, CREEP, t) + 0.025 * M.sin((t / CREEP) * M.TAU * 3.0)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/status/petrified.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

	var F: Array
	var a: Dictionary
	var S: Dictionary
	var H: int
	var seedn: int
	var R: RNG.Rng
	var ps
	var bits
	var lights
	var stone: Array
	var cracks: Array
	var ox: int
	var oy: int
	var t := 0.0
	var broke := false
	var settled := false

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		a = o.actor
		S = L.shape(a)
		H = S.h
		seedn = o.seed
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [F[7], F[6], F[5], F[4]] })
		bits = SIM.Bits.new({ ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		stone = []
		for bp in S.body:
			var x: int = bp[0]
			var y: int = bp[1]
			var tone := M.clamp((C.luma(L.color_at(a, x, y)) - 0.06) / 0.78)
			var mottle := M.tile_fbm(x * 0.32, y * 0.32, 0.0, 0.0, seedn + 5, 2)
			var i := 1 + int(M.jround(tone * 4.6 + mottle * 1.1))
			if not S.on.call(x - 1, y) or not S.on.call(x, y - 1):
				i += 1
			elif not S.on.call(x + 1, y) or not S.on.call(x, y + 1):
				i -= 1
			stone.append({ x = x, y = y, up = 1.0 - (y + 0.5) / H, c = F[int(M.clamp(i, 1, 6))] })
		cracks = []
		ox = int(M.jround(S.w * 0.55))
		oy = int(M.jround(H * 0.42))
		for i in 7:
			_walk(float(ox), float(oy), (i / 7.0) * M.TAU + R.range(-0.3, 0.3), 14.0)

	func _walk(x0: float, y0: float, ang0: float, ln: float) -> void:
		var x := x0
		var y := y0
		var ang := ang0
		var pts: Array = [[x, y]]
		for s in range(0, int(ceil(ln))):
			ang += R.range(-0.55, 0.55)
			x += M.cos(ang) * R.range(1.4, 2.4)
			y += M.sin(ang) * R.range(1.4, 2.4)
			if not S.on.call(int(floor(x)), int(floor(y))):
				break
			pts.append([x, y])
			if pts.size() > 3 and cracks.size() < 16 and R.chance(0.14):
				_walk(x, y, ang + R.sign_r() * R.range(0.6, 1.2), ln / 2.0)
		cracks.append(pts)

	func _front(mx: int) -> float:
		return SELF.level(t) + 0.06 * M.tile_fbm(mx * 0.4, 0.5, 0.0, 0.0, seedn, 2)

	func update(dt: float) -> void:
		t += dt
		if t < CREEP:
			var rate := 60.0 * dt
			var n := 0
			while n < rate:
				n += 1
				if not R.chance(0.5):
					continue
				var bp: Array = S.body[R.int_r(0, S.body.size() - 1)]
				var mx: int = bp[0]
				var my: int = bp[1]
				if absf(1.0 - (my + 0.5) / H - _front(mx)) > 0.04:
					continue
				var x: float = a.x + mx + 0.5
				var y: float = a.y + my
				var side := -1 if mx < S.w / 2.0 else 1
				ps.spawn(SIM.P.GRIT, x, y, side * R.range(15, 60), -R.range(30, 90), R.range(0.6, 1.1), R.pick([F[4], F[5], F[6]]), 2 if R.chance(0.3) else 1)
				if R.chance(0.3):
					ps.spawn(SIM.P.DUST, x + side * 2, y, side * R.range(10, 30), -R.range(4, 14), R.range(0.4, 0.7), F[4], R.range(1.5, 2.6))
				if R.chance(0.25):
					ps.spawn(SIM.P.MOTE, x, y, side * R.range(40, 90), -R.range(20, 70), R.range(0.15, 0.3), F[7], 0.5)
		if not settled and t >= CREEP:
			settled = true
			lights.add(0, a.y + H * 0.5, 34, F[6], 0.35, 0.3)
			for i in 8:
				ps.spawn(SIM.P.DUST, R.range(-8, 8), -R.range(0, 2), R.sign_r() * R.range(20, 50), -R.range(2, 10), R.range(0.6, 1.0), F[3], R.range(2, 3.5))
		if t > CREEP + 0.2 and t < SHATTER and R.chance(1.6 * dt):
			var bp: Array = S.body[R.int_r(0, S.body.size() - 1)]
			if not S.on.call(bp[0], bp[1] + 1):
				ps.spawn(SIM.P.GRIT, a.x + bp[0] + 0.5, a.y + bp[1] + 1, R.range(-8, 8), 0.0, R.range(0.8, 1.2), F[3], 1)
		if t >= CRACK and t < SHATTER and R.chance(12.0 * dt):
			var pts: Array = R.pick(cracks)
			var pt: Array = pts[int(floor(R.next() * pts.size()))]
			ps.spawn(SIM.P.GRIT, a.x + pt[0], a.y + pt[1], R.range(-40, 40), -R.range(30, 80), R.range(0.5, 0.9), R.pick([F[5], F[6]]), 1)
		if not broke and t >= SHATTER:
			broke = true
			lights.add(0, a.y + H * 0.45, 46, F[6], 0.7, 0.5)
			lights.add(0, a.y + H * 0.45, 30, C.WHITE, 0.7, 0.12)
			var cx: float = a.x + ox
			var cy: float = a.y + oy
			for i in 18:
				var q: Dictionary = stone[R.int_r(0, stone.size() - 1)]
				var x: float = a.x + q.x + 0.5
				var y: float = a.y + q.y + 0.5
				var dx := x - cx
				var dy := y - cy
				var d: float = sqrt(dx * dx + dy * dy)
				if d == 0.0:
					d = 1.0
				var sp: float = R.range(35, 110)
				bits.add({ kind = SIM.B.CHUNK, x = x, y = y, vx = (dx / d) * sp, vy = (dy / d) * sp * 0.6 - R.range(60, 160), g = 1.0, drag = 0.4, bounce = 0.3, life = R.range(1.1, 1.5), a = R.range(0, M.TAU), va = R.range(-14, 14), s = R.range(1.3, 2.8), ramp = [F[0], F[2], F[3], F[5], F[6]] })
			for q in stone:
				if RNG.rand(q.x, q.y, 9) > 0.22:
					continue
				var x: float = a.x + q.x + 0.5
				var y: float = a.y + q.y + 0.5
				var dx := x - cx
				var dy := y - cy
				var d: float = sqrt(dx * dx + dy * dy)
				if d == 0.0:
					d = 1.0
				var sp: float = R.range(40, 130)
				ps.spawn(SIM.P.GRIT, x, y, (dx / d) * sp, (dy / d) * sp * 0.6 - R.range(40, 140), R.range(0.9, 1.4), q.c, 2 if R.chance(0.35) else 1)
			for i in 16:
				var an := -PI / 2.0 + R.range(-1.4, 1.4)
				var sp: float = R.range(50, 120)
				bits.add({ kind = SIM.B.SHARD, x = cx + R.range(-5, 5), y = cy + R.range(-8, 8), vx = M.cos(an) * sp, vy = M.sin(an) * sp, g = 0.8, drag = 0.6, bounce = 0.3, life = R.range(0.9, 1.4), a = R.range(0, M.TAU), va = R.range(-18, 18), s = R.range(1.5, 3.0), c = R.pick([F[5], F[6], F[7]]) })
			for i in 6:
				ps.spawn(SIM.P.STAR, cx + R.range(-12, 12), cy + R.range(-10, 14), R.range(-10, 10), -R.range(5, 20), R.range(0.4, 0.9), F[6], R.range(1, 2.2), R.range(0.05, 0.4))
			for i in 12:
				var side := R.sign_r()
				ps.spawn(SIM.P.SMOKE, side * R.range(0, 8), -R.range(1, 6), side * R.range(20, 60), -R.range(4, 16), R.range(0.9, 1.4), F[4], R.range(2.4, 4), R.range(0, 0.08), 0)
			for i in 6:
				ps.spawn(SIM.P.SMOKE, R.range(-6, 6), a.y + H * R.range(0.3, 0.8), R.range(-20, 20), -R.range(10, 30), R.range(1.0, 1.5), F[3], R.range(3, 4.5), R.range(0, 0.1), 0)
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				ps.spawn(SIM.P.DUST, b.x, -0.5, R.range(-20, 20), -R.range(2, 10), R.range(0.3, 0.6), F[3], R.range(1.2, 2.2))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o: Dictionary) -> void:
		ps.draw(p, "back")

	func draw(p, _t: float, _o: Dictionary) -> void:
		if t < SHATTER:
			var sh := int(M.jround(M.sin(t * 90.0) * minf(1.0, (t - CRACK) / (SHATTER - CRACK)) * 1.2)) if t >= CRACK else 0
			var white := t > SHATTER - 0.035
			for q in stone:
				var f := _front(q.x)
				var d: float = f - q.up
				if d < 0.0:
					continue
				var x: float = a.x + q.x + sh
				var y: float = a.y + q.y
				if d < 0.035 and t < CREEP:
					p.px(x, y, F[7] if RNG.rand(q.x, q.y, int(floor(t * 24.0))) < 0.5 else F[6])
				elif d < 0.07 and t < CREEP:
					p.px(x, y, F[5])
				else:
					p.px(x, y, C.WHITE if white else q.c)
			if t < CREEP:
				var mx := 0
				while mx < S.w:
					var my := int(floor((1.0 - _front(mx)) * H))
					if S.on.call(mx, my):
						p.glow(a.x + mx, a.y + my, 5, F[6], 0.18)
					mx += 2
			if t >= CRACK:
				var k := M.clamp((t - CRACK) / 0.3)
				for pts in cracks:
					var n := int(floor(pts.size() * k))
					for i in n:
						var pt: Array = pts[i]
						var px := int(floor(a.x + pt[0])) + sh
						var py := int(floor(a.y + pt[1]))
						var fresh := i > n - 3
						p.px(px, py, C.WHITE if fresh else F[0])
						if not fresh:
							p.px(px, py - 1, F[6])
				p.glow(a.x + ox, a.y + oy, 12, F[6], 0.25 * k)
		bits.draw(p)
		ps.draw(p, "front")
		lights.draw(p)
