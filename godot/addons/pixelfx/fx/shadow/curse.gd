extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Curse",
	desc = "Wisps gather over the head, a skull stamps down with a flash, its eyes burn as the curse floods the body violet, then it cracks and crumbles.",
	tags = ["shadow", "curse", "debuff", "skull", "status", "dark", "magic", "one-shot"],
	size = Vector2i(112, 124),
	origin = Vector2i(56, 108),
	duration = 3.4,
	loop = false,
	fps = 30.0,
	bg = "ground",
	actor = 2,
	options = { palette = LIB.VOID, bone = ["#170f26", "#4a3a6e", "#7f6ea6", "#b3a4d4", "#e2d8f6"], seed = 9 },
}

const ACT := {
	onBody = true,
	poses = [
		[-0.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.3, { turn = 0.9, hy = -1, fx = -9, fy = -19, bx = 10, by = -19, ffx = -3, fbx = 4 }],
		[0.55, { turn = 1, crouch = 6, lean = 2, hy = 1, fx = -6, fy = -38, bx = 7, by = -38, ffx = -4, fbx = 5 }, "snap"],
		[0.8, { turn = 1, crouch = 7, lean = 2, hy = 1, fx = -6, fy = -38, bx = 7, by = -38, ffx = -4, fbx = 5 }],
		[1.2, { turn = 1, crouch = 6, lean = 3, hy = 1, fx = -6, fy = -38, bx = 7, by = -38, ffx = -4, fbx = 5 }],
		[1.72, { turn = 1, crouch = 7, lean = 2, hy = 1, fx = -6, fy = -38, bx = 7, by = -38, ffx = -4, fbx = 5 }],
		[2.1, { turn = 1, crouch = 4, lean = 3, hy = 2, fx = -8, fy = -15, bx = 9, by = -15, ffx = -4, fbx = 5 }],
		[2.9, { turn = 1, crouch = 3, lean = 1, fx = -8, fy = -16, bx = 9, by = -16, ffx = -3, fbx = 4 }],
		[3.4, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [{ t = 0.55, stop = 0.09, shake = 0.2, amp = 2 }],
}

const SY := -60.0
const STAMP := 0.55
const CRACK := 1.72
const BREAK := 1.98

const SKULL := [
	"......kkkkk......",
	"....kkhhhhlkk....",
	"...khhhhhhlllk...",
	"..khhhhhllllllk..",
	".khhhhlllllllmmk.",
	".khhhllllllllmmk.",
	"khhllllllllllmmdk",
	"khlldddllldddmmdk",
	"khleeeeelleeeeedk",
	"kleeeeeelleeeeedk",
	"kleeeeeemleeeeedk",
	"kmleeeelmmleeedkk",
	".kmmlllmnnmlmddk.",
	"..kmmlmnnnnmddk..",
	"..kdmlllmmlmddk..",
	"...kgtgtgtgtgk...",
	"...kdgtgtgtgdk...",
	"....kkkkkkkkk....",
]

const SW := 17
const SH := 18
const EYES := [[-3.5, 1.5], [3.5, 1.5]]

static var CRACKS := {}

static func in_skull(u: int, v: int) -> bool:
	return u >= 0 and v >= 0 and u < SW and v < SH and SKULL[v][u] != "."

static func build_cracks() -> Dictionary:
	var out := {}
	var paths := [
		[[8, 1], [7, 3], [8, 5], [6, 6], [5, 7]],
		[[9, 1], [10, 3], [10, 4], [12, 6], [12, 7]],
		[[4, 3], [3, 5], [2, 6]],
		[[13, 4], [14, 6]],
	]
	for path in paths:
		var len_i: int = path.size() - 1
		for k in len_i:
			var x0: int = path[k][0]
			var y0: int = path[k][1]
			var x1: int = path[k + 1][0]
			var y1: int = path[k + 1][1]
			var steps: int = maxi(absi(x1 - x0), absi(y1 - y0))
			for s in range(0, steps + 1):
				var x: int = int(M.jround(x0 + (float(x1 - x0) * s) / steps))
				var y: int = int(M.jround(y0 + (float(y1 - y0) * s) / steps))
				var key: int = y * SW + x
				if not out.has(key):
					out[key] = (k + float(s) / maxi(1, steps)) / len_i
	return out

static func skull(p, pal: Array, K: Array, s: float, sq: float, ox: int, oy: int, white: bool, crack: float) -> void:
	if CRACKS.is_empty():
		CRACKS = build_cracks()
	var PAL := { k = K[0], d = K[1], m = K[2], l = K[3], h = K[4], e = pal[0], n = pal[0], t = K[3], g = K[0] }
	var cx: float = ox
	var cy: float = SY + oy
	var hw: float = (SW / 2.0) * s + 1.0
	var hh: float = (SH / 2.0) * s * sq + 1.0
	p.shade(cx - hw, cy - hh, cx + hw, cy + hh, func(x: float, y: float, out) -> void:
		var u: int = int(floor((x - cx) / s + SW / 2.0))
		var v: int = int(floor((y - cy) / (s * sq) + SH / 2.0))
		if not in_skull(u, v):
			return
		var ch: String = SKULL[v][u]
		if white:
			out.c = pal[5] if (ch == "e" or ch == "n") else C.WHITE
			return
		var ck = CRACKS.get(v * SW + u)
		if ck != null and ck < crack:
			out.c = pal[6] if (crack > 0.55 and (u + v) % 2 != 0) else K[0]
			return
		out.c = PAL[ch])

static func eye_fire(p, pal: Array, x: float, y: float, t: float, k: float, i: int) -> void:
	if k <= 0.0:
		return
	for j in [-0.6, 0.7]:
		var h: float = (1.5 + 3.0 * (0.5 + 0.5 * M.noise(t * 8.0 + j * 3.1 + i * 7.0, 4))) * k
		var sw: float = M.noise(t * 4.0 + j * 2.0 + i * 3.0, 8) * 1.2
		var d := 1.0
		while d <= h:
			var u: float = d / h
			p.dot(x + j + sw * u * u, y - d, pal[7] if u < 0.3 else (pal[6] if u < 0.6 else (pal[5] if u < 0.85 else pal[4])), 1.0 if u < 0.75 else (1.0 - u) * 4)
			d += 0.5
	p.px(x, y, C.WHITE)
	p.px(x - 1, y, pal[6])
	p.glow(x, y, 8, pal[5], 0.5 * k)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/curse.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var C: Array
	var K: Array
	var R
	var A
	var ps
	var puffs
	var dust
	var bits
	var lights: Array = []
	var head: int
	var t := 0.0
	var stamped := false
	var broke := false
	var acc := 0.0

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		K = CL.fit(o.bone, 5)
		R = RNG.Rng.new(o.seed)
		A = o.get("actor")
		head = A.y if A != null else -38
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [CL.WHITE, C[7], C[6], C[5]], haze = C[4] })
		puffs = LIB.Puffs.new({ rng = R, flame = [CL.WHITE, C[7], C[6], C[5], C[4], C[3], C[2], C[1], C[0]], soot = [CL.mix(C[3], C[2], 0.5), CL.mix(C[1], C[0], 0.3)], cap = CL.mix(C[4], C[2], 0.5), rim = [C[6], C[5], C[4]], floor = func(_x: float) -> float: return 0.0 })
		dust = LIB.Puffs.new({ rng = R, flame = [CL.WHITE, CL.WHITE, CL.WHITE, CL.WHITE, CL.WHITE, CL.WHITE, CL.WHITE, CL.WHITE, CL.WHITE], soot = [CL.mix(K[2], K[1], 0.4), CL.mix(K[1], K[0], 0.5)], cap = K[3], rim = [K[4], K[3], K[2]], floor = func(_x: float) -> float: return 0.0 })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })

	func _light(x: float, y: float, r: float, c: int, k: float, life: float) -> void:
		lights.append({ x = x, y = y, r = r, c = c, k = k, life = life, max = life })

	func update(dt: float) -> void:
		t += dt
		if t < SELF.STAMP - 0.05:
			var k: float = t / SELF.STAMP
			acc += dt * (40.0 + 60.0 * k)
			while acc > 1.0:
				var a: float = R.range(0, M.TAU)
				var D: float = R.range(22, 44)
				ps.spawn(SIM.P.MOTE, M.cos(a) * D, SELF.SY + M.sin(a) * D * 0.8, -M.sin(a) * 60.0, M.cos(a) * 60.0, 0.8, R.pick([CL.WHITE, C[7], C[6], C[5]]), R.range(0.6, 1.0))
				acc -= 1.0
			if R.chance(dt * 14.0):
				var a2: float = R.range(0, M.TAU)
				var D2: float = R.range(20, 34)
				puffs.spawn(LIB.PK.SOOT, M.cos(a2) * D2, SELF.SY + M.sin(a2) * D2 * 0.7, -M.sin(a2) * 40.0, M.cos(a2) * 30.0, R.range(0.5, 0.7), R.range(3, 5.5))
			LIB.attract(ps.list, 0, SELF.SY, 9e5 * (0.4 + k), 70, 0.6, 2.5, dt, func(q) -> float: return 1.0 if q.k == SIM.P.MOTE else 0.0, 300.0)
			LIB.attract(puffs.list, 0, SELF.SY, 5e5 * (0.4 + k), 60, 0.7, 3.5, dt, func(_q) -> float: return 1.0, 120.0)
		if t >= SELF.STAMP and not stamped:
			stamped = true
			ps.list.clear()
			puffs.list.clear()
			_light(0, SELF.SY, 64, C[5], 1, 0.35)
			_light(0, SELF.SY, 30, CL.WHITE, 1, 0.1)
			_light(0, head + 12, 40, C[4], 0.6, 0.5)
			for i in 22:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(80, 160)
				ps.spawn(SIM.P.SPARK, M.cos(a) * 6.0, SELF.SY + M.sin(a) * 6.0, M.cos(a) * sp, M.sin(a) * sp - 30.0, R.range(0.2, 0.5))
			for i in 6:
				var a: float = R.range(0, M.TAU)
				var sp: float = R.range(20, 45)
				puffs.spawn(LIB.PK.SOOT, M.cos(a) * 8.0, SELF.SY + M.sin(a) * 6.0, M.cos(a) * sp, M.sin(a) * sp * 0.6 - 10.0, R.range(0.6, 0.9), R.range(2.5, 4.5))
		if stamped and not broke:
			for eye in SELF.EYES:
				var ex: float = eye[0]
				var ey: float = eye[1]
				if R.chance(dt * 9.0):
					ps.spawn(SIM.P.EMBER, ex, SELF.SY + ey - 3.0, R.range(-10, 10), -R.range(20, 45), R.range(0.5, 0.9), C[6])
				if R.chance(dt * 7.0):
					puffs.spawn(LIB.PK.SOOT, ex + R.range(-1, 1), SELF.SY + ey - 3.0, R.range(-5, 5), -R.range(14, 26), R.range(0.5, 0.8), R.range(1.4, 2.4))
			if R.chance(dt * 8.0):
				ps.spawn(SIM.P.VAPOUR, R.range(-7, 7), SELF.SY + R.range(-6, 6), R.range(-12, 12), R.range(-12, 4), R.range(0.5, 0.8), C[3] if R.chance(0.5) else C[4], R.range(5, 8))
			if R.chance(dt * 12.0):
				ps.spawn(SIM.P.MOTE, R.range(-4, 4), SELF.SY + 9.0, R.range(-6, 6), R.range(40, 70), R.range(0.25, 0.4), C[6] if R.chance(0.5) else C[5], 0.8)
			if R.chance(dt * 10.0):
				puffs.spawn(LIB.PK.SOOT, R.range(-3.5, 3.5), SELF.SY + 9.0, R.range(-3, 3), R.range(14, 26), R.range(0.45, 0.7), R.range(1.2, 2.2))
			if t > SELF.STAMP + 0.3 and R.chance(dt * 5.0):
				var half_w: float = float(A.w) / 2.0 if A != null else 10.0
				var h4: float = float(A.h) - 4.0 if A != null else 30.0
				ps.spawn(SIM.P.STAR, R.range(-1, 1) * half_w, head + R.range(4, h4), 0.0, -6.0, R.range(0.3, 0.5), C[6], R.range(1, 2))
		if t >= SELF.BREAK and not broke:
			broke = true
			var n := 0
			while n < 24:
				var x: float = R.range(-8.5, 8.5)
				var y: float = R.range(-9, 9)
				if SELF.in_skull(int(floor(x + SELF.SW / 2.0)), int(floor(y + SELF.SH / 2.0))):
					bits.add({ kind = SIM.B.CHUNK, x = x, y = SELF.SY + y, vx = x * R.range(2.5, 6.0) + R.range(-12, 12), vy = R.range(-70, 10), g = 0.85, drag = 0.4, bounce = 0.35, life = R.range(0.8, 1.2), a = R.range(0, M.TAU), va = R.range(-14, 14), s = R.range(1, 2.4), ramp = [K[0], K[1], K[2], K[3], K[4]] })
					n += 1
			for i in 26:
				ps.spawn(SIM.P.GRIT, R.range(-7, 7), SELF.SY + R.range(-8, 8), R.range(-32, 32), R.range(-60, 20), R.range(0.8, 1.3), R.pick([K[2], K[3], K[3], K[4]]), 2.0 if R.chance(0.3) else 1.0)
			for i in 7:
				dust.spawn(LIB.PK.SOOT, R.range(-7, 7), SELF.SY + R.range(-8, 6), R.range(-25, 25), R.range(-20, 5), R.range(0.5, 0.8), R.range(2, 4), R.range(0, 0.1))
			for eye in SELF.EYES:
				var ex: float = eye[0]
				var ey: float = eye[1]
				puffs.spawn(LIB.PK.FLAME, ex, SELF.SY + ey, sign(ex) * 6.0, -30.0, 0.5, 2.6, 0.0, false)
			_light(0, SELF.SY, 40, C[5], 0.5, 0.25)
		for i in range(lights.size() - 1, -1, -1):
			lights[i].life -= dt
			if lights[i].life <= 0.0:
				lights.remove_at(i)
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				dust.spawn(LIB.PK.SOOT, b.x, -1.5, R.range(-12, 12), -R.range(4, 10), R.range(0.35, 0.6), R.range(1.5, 2.5))
		ps.update(dt)
		puffs.update(dt)
		dust.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		puffs.draw(p, LIB.PK.SOOT, { x = 0, y = SELF.SY, k = 0.8 if (stamped and not broke) else 0.3, reach = 50 })
		dust.draw(p, LIB.PK.SOOT)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var flood: float = M.smooth(SELF.STAMP + 0.04, SELF.STAMP + 0.42, t)
		var ebb: float = 1.0 - M.smooth(SELF.BREAK + 0.15, SELF.BREAK + 0.75, t)
		if A != null and flood > 0.0 and ebb > 0.0:
			var k: float = ebb
			var pulse: float = 0.85 + 0.15 * M.sin(t * 9.0)
			for my in A.h:
				var u: float = float(my) / A.h
				if u > flood + 0.06:
					break
				var edge: bool = flood < 1.0 and absf(u - flood) < 0.05
				var bandf: bool = flood >= 1.0 and absf(u - fmod((t - SELF.STAMP) * 1.3, 1.4) + 0.2) < 0.06
				for mx in A.w:
					var c0: int = A.pixels[my * A.w + mx]
					if c0 == 0:
						continue
					var l: float = CL.luma(c0)
					var cc: int = C[6] if l > 0.72 else (C[5] if l > 0.5 else (C[4] if l > 0.33 else (C[3] if l > 0.18 else C[2])))
					p.blend(A.x + mx, A.y + my, C[7] if edge else (C[6] if bandf else cc), 0.85 if edge else (0.7 * k if bandf else 0.6 * k * pulse))
			p.outline(A.mask, A.x, A.y, func(mx: int, my: int) -> int: return C[6] if M.sin(my * 0.7 - t * 14.0 + mx * 0.3) > 0.2 else C[4], func(mx: int, my: int) -> float: return k if float(my) / A.h <= flood else 0.0)
			p.glow(0, A.y + A.h * 0.45, 30, C[4], 0.3 * k * pulse)
		if t < SELF.STAMP:
			var q: float = t / SELF.STAMP
			p.glow(0, SELF.SY, 14.0 + 16.0 * q, C[5], 0.2 + 0.5 * q)
			if q > 0.15:
				LIB.ring_fast(p, 0, SELF.SY, 4.0 + 30.0 * (1.0 - M.ease("inQuad", q)), 1, C[5] if q > 0.7 else (C[4] if q > 0.4 else C[3]))
		if t >= SELF.STAMP and t < SELF.BREAK:
			var u: float = (t - SELF.STAMP) / 0.1
			var s: float = (1.7 - 0.7 * M.ease("inQuad", u)) if u < 1.0 else 1.0
			var land: float = t - SELF.STAMP - 0.1
			var sq: float = (1.0 - 0.16 * M.exp(-land * 18.0) * M.cos(land * 40.0)) if land > 0.0 else 1.0
			var shake: float = (t - SELF.CRACK) * 4.0 if t > SELF.CRACK else 0.0
			var ox: int = int(M.jround(M.sin(t * 61.0) * shake))
			var oy: int = int(M.jround(M.sin(t * 3.4) * 1.2)) if land > 0.0 else 0
			SELF.skull(p, C, K, s, sq, ox, oy, t < SELF.STAMP + 0.067, M.smooth(SELF.CRACK, SELF.BREAK, t))
			var burn: float = M.smooth(SELF.STAMP + 0.1, SELF.STAMP + 0.25, t)
			if u >= 1.0:
				for ei in SELF.EYES.size():
					var ex: float = SELF.EYES[ei][0]
					var ey: float = SELF.EYES[ei][1]
					SELF.eye_fire(p, C, ox + ex, SELF.SY + oy + ey, t, burn * (1.0 + 0.4 * M.smooth(SELF.CRACK, SELF.BREAK, t)), ei)
			if u < 1.2:
				SIM.sparkle(p, 0, SELF.SY, 14.0 * (1.0 - u / 1.2), C[7], C[5], 0.6)
			p.glow(0, SELF.SY, 26, C[4], 0.25)
		var ru: float = (t - SELF.STAMP - 0.08) / 0.3
		if ru > 0.0 and ru < 1.0:
			LIB.ring_fast(p, 0, SELF.SY + 2.0, 10.0 + 26.0 * M.ease("outCubic", ru), maxf(1.0, 2.5 * (1.0 - ru)), func(v: float, _a: float) -> int: return CL.WHITE if v > 0.5 else C[6], 1.2 - ru)
		bits.draw(p)
		puffs.draw(p, LIB.PK.FLAME)
		ps.draw(p, "front")
		for l in lights:
			var q: float = l.life / l.max
			p.glow(l.x, l.y, l.r * (0.6 + 0.4 * q), l.c, l.k * q * q)
		if t >= SELF.STAMP + 0.067 and t < SELF.BREAK:
			LIB.unlight(p, -10, SELF.SY - 10, 10, SELF.SY + 10, func(x: float, y: float) -> bool:
				var u: int = int(floor(x + SELF.SW / 2.0))
				var v: int = int(floor(y - SELF.SY + SELF.SH / 2.0))
				return SELF.in_skull(u, v) and SELF.SKULL[v][u] != "e", 0.2)
