extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Root snare",
	desc = "The floor cracks and roots burst up round the character, spiralling round its legs; they cinch tight with a snap, hold, then crack and crumble into bark and dust.",
	tags = ["nature", "roots", "plant", "snare", "root", "status", "actor", "one-shot"],
	size = Vector2i(128, 96),
	origin = Vector2i(64, 78),
	duration = 2.7,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#140c08", "#2a1a10", "#46301e", "#64462a", "#86623a", "#a8824e", "#ccaa70", "#ecd6a0"],
		glow = ["#123818", "#2f7a2a", "#6cb83a", "#c8f070"],
		seed = 7,
	},
}

const ACT := {
	poses = [
		[-0.24, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = -2, fbx = 3 }],
		[0.3, { turn = 0.9, lean = -1, crouch = 2, fx = -10, fy = -24, bx = 11, by = -24, ffx = -2, fbx = 3 }],
		[0.62, { turn = 0.9, crouch = 3, fx = -12, fy = -34, bx = 12, by = -28, ffx = -2, fbx = 3 }, "snap"],
		[0.86, { turn = 0.9, crouch = 3, fx = -12, fy = -37, bx = 12, by = -27, ffx = -2, fbx = 3, lean = -3 }],
		[1.1, { turn = 0.9, crouch = 3, fx = -12, fy = -27, bx = 12, by = -37, ffx = -2, fbx = 3, lean = 3 }],
		[1.34, { turn = 0.9, crouch = 3, fx = -12, fy = -37, bx = 12, by = -27, ffx = -2, fbx = 3, lean = -3 }],
		[1.58, { turn = 0.9, crouch = 3, fx = -12, fy = -27, bx = 12, by = -37, ffx = -2, fbx = 3, lean = 3 }],
		[1.75, { turn = 0.9, crouch = 6, fx = -12, fy = -34, bx = 12, by = -28, ffx = -2, fbx = 3 }],
		[1.8, { turn = 1.1, crouch = -1, y = -3, fx = -14, fy = -36, bx = 15, by = -36, ffx = -3, ffy = -6, fbx = 4, fby = -6 }, "snap"],
		[2.05, { crouch = 5, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, y = 0 }],
		[2.7, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = -2, fbx = 3 }],
	],
	hits = [{ t = 0.62, stop = 0.05, shake = 0.1, amp = 1 }, { t = 1.75, stop = 0.04, shake = 0.14, amp = 2 }],
}

const SY := 0.34
const CINCH := 0.62
const BREAK := 1.75
const NP := 48

static func path(r: Dictionary, cinch: float) -> Array:
	var pts := []
	for i in NP + 1:
		var s := float(i) / NP
		var th: float = float(r.th0) + r.dir * MATH.TAU * float(r.turns) * s
		var rad := MATH.lerp(r.r0, float(r.leg) - cinch * 1.6, MATH.ease("outCubic", minf(1.0, s * 3.5)))
		pts.append({ x = MATH.cos(th) * rad, y = -float(r.h) * MATH.pow(s, 1.05) + MATH.sin(th) * rad * SY, z = MATH.sin(th), s = s })
	return pts

static func root(p, pts: Array, g: float, C: Array, back: bool, a: float) -> void:
	var n := int(floor(NP * g))
	for i in n:
		var A: Dictionary = pts[i]
		var Bp: Dictionary = pts[i + 1]
		var front: bool = (float(A.z) + float(Bp.z)) / 2.0 >= 0.0
		if front == back:
			continue
		var dx: float = Bp.x - A.x
		var dy: float = Bp.y - A.y
		var L := sqrt(dx * dx + dy * dy)
		if L == 0.0:
			L = 1.0
		var nx := -dy / L
		var ny := dx / L
		var up := 1 if nx * -0.6 + ny * -0.8 > 0.0 else -1
		var w := (1.4 + 3.6 * MATH.pow(1.0 - float(A.s), 0.8)) / 2.0 + 0.35
		var dim := 1 if back else 0
		for y in range(int(floor(minf(A.y, Bp.y) - w - 1.0)), int(ceil(maxf(A.y, Bp.y) + w + 1.0)) + 1):
			for x in range(int(floor(minf(A.x, Bp.x) - w - 1.0)), int(ceil(maxf(A.x, Bp.x) + w + 1.0)) + 1):
				if y > 0:
					continue
				var px := x + 0.5 - float(A.x)
				var py := y + 0.5 - float(A.y)
				var u := (px * dx + py * dy) / (L * L)
				if u < -0.2 or u > 1.2:
					continue
				var d := px * nx + py * ny
				if absf(d) > w:
					continue
				var side: float = sign(d) * up
				var q := absf(d) / w
				var i2: int
				if q > 0.72:
					i2 = 7 if side > 0.0 else 1
				elif side > 0.0:
					i2 = 6 if q > 0.3 else 5
				else:
					i2 = 2 if q > 0.35 else 3
				if q < 0.25 and RNG.rand(int(MATH.jround(float(A.s) * 40.0)), 3) < 0.4:
					i2 = 4
				p.dot(x, y, C[maxi(1, i2 - dim)], a)
		if i % 7 == 3 and w > 1.2:
			p.dot(float(A.x) - nx * up * (w + 1.0), float(A.y) - ny * up * (w + 1.0), C[2 - dim], a)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/root-snare.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var C: Array
	var G: Array
	var R
	var ps
	var lights
	var chips := []
	var roots := []
	var cracks := []
	var t := 0.0
	var cinched := false
	var broken := false

	func _init(o: Dictionary) -> void:
		C = COLOR.fit(o.palette, 8)
		G = COLOR.fit(o.glow, 4)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [G[3], G[2], G[1], G[0]] })
		lights = SIM.Lights.new()
		for i in 5:
			roots.append({ th0 = (float(i) / 5.0) * MATH.TAU + R.range(-0.3, 0.3), dir = 1 if i % 2 != 0 else -1, turns = R.range(1.1, 1.6), r0 = R.range(14, 19), leg = R.range(8, 10), h = R.range(13, 21), at = 0.16 + i * 0.07 + R.range(0, 0.04), buds = [R.range(0.35, 0.55), R.range(0.6, 0.85)] })
		cracks = [LIB.floor_crack(R, -1, R.range(18, 26)), LIB.floor_crack(R, 1, R.range(18, 26))]

	func grow(r: Dictionary) -> float:
		return MATH.ease("outCubic", MATH.clamp((t - float(r.at)) / 0.32))

	func squeeze() -> float:
		return MATH.smooth(CINCH - 0.03, CINCH + 0.05, t) * (1.0 - 0.4 * MATH.smooth(CINCH + 0.05, CINCH + 0.25, t))

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		if t < 0.4 and R.chance(0.3 * f):
			var sd: int = R.sign_r()
			ps.spawn(SIM.P.GRIT, sd * R.range(4, 22), -1, R.range(-20, 20), -R.range(30, 90), R.range(0.5, 0.9), R.pick([C[5], C[4]]), 1)
		for r in roots:
			if not r.get("burst", false) and t >= float(r.at):
				r.burst = true
				var x := MATH.cos(r.th0) * float(r.r0)
				for i in 4:
					chips.append({ x = x, y = -1, vx = R.range(-60, 60), vy = -R.range(60, 160), a = R.range(0, MATH.TAU), va = R.range(-15, 15), s = R.range(1.2, 2), pts = LIB.stone_shape(R), life = R.range(0.6, 0.9) })
				for i in 3:
					ps.spawn(SIM.P.DUST, x, -1, R.range(-25, 25), -R.range(4, 18), R.range(0.4, 0.8), C[5], R.range(2, 3.5))
				lights.add(x, -4, 20, G[2], 0.35, 0.3)
		if not cinched and t >= CINCH:
			cinched = true
			lights.add(0, -10, 40, G[3], 0.5, 0.3)
			lights.add(0, -10, 16, COLOR.WHITE, 0.4, 0.06)
			for i in 8:
				ps.spawn(SIM.P.DUST, R.range(-12, 12), -R.range(0, 4), R.sign_r() * R.range(20, 60), -R.range(4, 14), R.range(0.5, 0.9), C[5], R.range(2, 3.5))
			for i in 6:
				ps.spawn(SIM.P.STAR, R.range(-9, 9), -R.range(4, 20), 0, -4, R.range(0.25, 0.5), G[3], R.range(0.8, 1.8), R.range(0, 0.1))
		if t > CINCH and t < BREAK and R.chance(0.06 * f):
			ps.spawn(SIM.P.MOTE, R.range(-9, 9), -R.range(3, 18), R.range(-6, 6), -R.range(14, 30), R.range(0.5, 0.9), G[3], 0.6)
		if not broken and t >= BREAK:
			broken = true
			lights.add(0, -10, 36, G[2], 0.4, 0.25)
			for r in roots:
				var pts := SELF.path(r, 1)
				for i in range(2, NP, 4):
					var q: Dictionary = pts[i]
					var w := 1.4 + 3.6 * MATH.pow(1.0 - float(q.s), 0.8)
					var sg := sign(q.x)
					if sg == 0.0:
						sg = 1.0
					chips.append({ x = q.x, y = minf(q.y, -1.0), vx = sg * R.range(25, 85) + q.x * 3.0, vy = -R.range(50, 150), a = R.range(0, MATH.TAU), va = R.range(-10, 10), s = MATH.clamp(w * 0.75, 1.5, 3.0), pts = LIB.stone_shape(R), life = minf(R.range(0.7, 0.95), SELF.META.duration - 0.05 - t) })
					if i % 10 == 2:
						ps.spawn(SIM.P.GRIT, q.x, minf(q.y, -1.0), R.range(-40, 40), -R.range(20, 80), minf(R.range(0.6, 0.9), SELF.META.duration - 0.05 - t), R.pick([C[4], C[3], C[2]]), 2 if R.chance(0.3) else 1)
			for i in 10:
				ps.spawn(SIM.P.SMOKE, R.range(-12, 12), -R.range(2, 16), R.range(-25, 25), -R.range(5, 20), minf(R.range(0.6, 0.9), SELF.META.duration - 0.05 - t), C[5], R.range(3, 5), 0, 0)
		for i in range(chips.size() - 1, -1, -1):
			var c: Dictionary = chips[i]
			c.life -= dt
			if c.life <= 0.0:
				chips.remove_at(i)
				continue
			c.vy += 950.0 * dt
			c.x += c.vx * dt
			c.y += c.vy * dt
			c.a += c.va * dt
			if c.y > 0.0 and c.vy > 0.0:
				if c.vy > 110.0:
					c.y = 0.0
					c.vy *= -0.3
					c.vx *= 0.5
				else:
					c.y = 0.0
					c.vy = 0.0
					c.vx = 0.0
					c.va = 0.0
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var op := MATH.ease("outCubic", MATH.clamp(t / 0.25))
		var hot := MATH.smooth(0, 0.3, t) * (1.0 - MATH.smooth(0.5, 1.4, t))
		var fade := 1.0 - MATH.smooth(SELF.META.duration - 0.6, SELF.META.duration - 0.15, t)
		for c in cracks:
			var m := maxi(2, int(ceil(c.size() * op)))
			for k in range(1, m):
				var p0: Array = c[k - 1]
				var p1: Array = c[k]
				p.line(p0[0], p0[1] + 1, p1[0], p1[1] + 1, C[0], fade)
				p.line(p0[0], p0[1], p1[0], p1[1], G[3] if hot > 0.5 else (G[2] if hot > 0.2 else C[1]), fade)
				if k % 2 == 0:
					p.glow(p1[0], p1[1], 6, G[2], 0.3 * hot)
		var hold := MATH.smooth(0.3, CINCH, t) * (1.0 - MATH.smooth(BREAK, BREAK + 0.3, t)) * (0.8 + 0.2 * MATH.sin(t * 8.0))
		if hold > 0.0:
			p.glow(0, -12, 30, G[2], 0.3 * hold)
			p.glow(0, -1, 22, G[3], 0.16 * hold)
		if t < BREAK:
			var sq := squeeze()
			var nat = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
			var c_i := PackedInt32Array()
			if nat != null:
				c_i.resize(C.size())
				for ci in C.size():
					c_i[ci] = int(C[ci])
			for r in roots:
				if t > float(r.at):
					if nat != null:
						nat.nature_root_snare_root(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, NP, int(r.dir)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(r.th0), float(r.turns), float(r.r0), float(r.leg), float(r.h), sq, grow(r), 1.0, SY]))
					else:
						SELF.root(p, SELF.path(r, sq), grow(r), C, true, 1.0)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < BREAK:
			var sq := squeeze()
			var nat = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
			var c_i := PackedInt32Array()
			if nat != null:
				c_i.resize(C.size())
				for ci in C.size():
					c_i[ci] = int(C[ci])
			for r in roots:
				if t <= float(r.at):
					continue
				var g := grow(r)
				if nat != null:
					nat.nature_root_snare_root(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, NP, int(r.dir)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, float(r.th0), float(r.turns), float(r.r0), float(r.leg), float(r.h), sq, g, 1.0, SY]))
					for b in r.buds:
						var lk := MATH.clamp((t - CINCH - 0.1 - b * 0.2) / 0.25)
						if b > g or lk <= 0.0:
							continue
						var s_b := float(int(floor(b * NP))) / NP
						var th_b: float = float(r.th0) + r.dir * MATH.TAU * float(r.turns) * s_b
						var sz_b := MATH.sin(th_b)
						if sz_b < 0.0:
							continue
						var rad_b := MATH.lerp(r.r0, float(r.leg) - sq * 1.6, MATH.ease("outCubic", minf(1.0, s_b * 3.5)))
						var qx := MATH.cos(th_b) * rad_b
						var qy := -float(r.h) * MATH.pow(s_b, 1.05) + sz_b * rad_b * SY
						LIB.draw_leaf(p, qx + 2, qy - 2, 5.0 * lk, 1.6, -0.6 + MATH.sin(t * 5.0 + b * 9.0) * 0.2, 0.3, [G[0], G[1], G[2], G[3]])
				else:
					var pts := SELF.path(r, sq)
					SELF.root(p, pts, g, C, false, 1.0)
					for b in r.buds:
						var q: Dictionary = pts[int(floor(b * NP))]
						var lk := MATH.clamp((t - CINCH - 0.1 - b * 0.2) / 0.25)
						if b > g or lk <= 0.0 or float(q.z) < 0.0:
							continue
						LIB.draw_leaf(p, float(q.x) + 2, float(q.y) - 2, 5.0 * lk, 1.6, -0.6 + MATH.sin(t * 5.0 + b * 9.0) * 0.2, 0.3, [G[0], G[1], G[2], G[3]])
			var e := t - CINCH
			if e > 0.0 and e < 0.12:
				for spot in [[-8, -6], [8, -10], [-7, -15]]:
					SIM.sparkle(p, spot[0], spot[1], 5.0 * (1.0 - e / 0.12), C[7], G[3], 0.4)
			var w := BREAK - t
			if w > 0.0 and w < 0.05:
				for r in roots:
					for q in SELF.path(r, 1):
						if float(q.z) >= 0.0:
							p.px(q.x, q.y, COLOR.WHITE)
		var BARK := [C[0], C[1], C[2], C[2], C[3], C[4], C[5]]
		for c in chips:
			LIB.draw_rock(p, c.x, c.y, c.s, c.a, c.pts, BARK, minf(1.0, c.life / 0.25))
		ps.draw(p, "front")
		lights.draw(p)
