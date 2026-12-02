extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Blink out",
	desc = "The caster crackles with gathering light, flashes white, squeezes into a line of light that collapses and pops away in sparks.",
	tags = ["arcane", "blink", "teleport", "vanish", "movement", "magic", "one-shot"],
	size = Vector2i(136, 96),
	origin = Vector2i(68, 80),
	duration = 1.6,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 11,
	},
}

const OUT := 0.32
const SQUEEZE := 0.12
const COLLAPSE := 0.08
const POP := OUT + SQUEEZE + COLLAPSE

const ACT := {
	onBody = true,
	poses = [
		[-0.36, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[-0.1, { turn = 1, crouch = 4, fx = -2, fy = -25, bx = 2, by = -25, armsFront = true, ffx = 0, fbx = 2 }],
		[0.2, { turn = 1, crouch = 5, fx = -2, fy = -25, bx = 2, by = -25, armsFront = true, ffx = 0, fbx = 2 }],
		[0.32, { turn = 1, crouch = 0, fx = -2, fy = -25, bx = 2, by = -25, armsFront = true, ffx = 0, fbx = 2 }, "snap"],
		[1.6, { turn = 1, crouch = 0, fx = -2, fy = -25, bx = 2, by = -25, armsFront = true, ffx = 0, fbx = 2 }],
	],
}

static func actor_alpha(t: float, _o) -> float:
	return 1.0 if t < OUT else 0.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

	const OUT := 0.32
	const SQUEEZE := 0.12
	const COLLAPSE := 0.08
	const POP := OUT + SQUEEZE + COLLAPSE

	var F: Array
	var R: RNG.Rng
	var A: Dictionary
	var sh: PackedByteArray
	var ps
	var lights
	var mx: float
	var my: float
	var COLS: Array
	var t := 0.0
	var out := false
	var popped := false

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		A = o.actor
		sh = LIB.shades(A)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, F[6], F[5], F[4]] })
		lights = SIM.Lights.new()
		mx = A.x + A.w / 2.0
		my = A.y + A.h * 0.55
		COLS = [C.WHITE, F[6], F[6], F[5], F[4]]

	func _inside(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < A.w and y < A.h and A.mask.data[y * A.w + x] != 0

	func update(dt: float) -> void:
		t += dt
		if t < OUT - 0.04 and R.chance(0.7):
			var a := R.range(0, M.TAU)
			var D := R.range(22, 44)
			var T := R.range(0.12, 0.18)
			var v := (D * 3.0) / (M.exp(3.0 * T) - 1.0)
			var x := mx + M.cos(a) * D
			var y := minf(-2.0, my + M.sin(a) * D)
			var l := sqrt((x - mx) * (x - mx) + (y - my) * (y - my))
			if l == 0.0:
				l = 1.0
			ps.spawn(SIM.P.STREAK, x, y, ((mx - x) / l) * v, ((my - y) / l) * v, T, F[6] if R.chance(0.5) else F[5])
		if not out and t >= OUT:
			out = true
			lights.add(mx, my - 6, 54.0, F[5], 0.9, 0.3)
			lights.add(mx, my, 26.0, C.WHITE, 0.8, 0.1)
		if not popped and t >= POP:
			popped = true
			lights.add(mx, my - 6, 58.0, F[5], 0.9, 0.35)
			lights.add(mx, my, 24.0, C.WHITE, 0.9, 0.08)
			for _i in 110:
				var y: float = A.y + R.range(2, A.h - 2)
				var s := R.sign_r()
				var dx := R.range(-1, 1)
				var vx := s * R.range(25, 105)
				var vy := R.range(-70, 10)
				var life := R.range(0.5, 0.95)
				var col = R.pick(COLS)
				var sz: int = 2 if R.chance(0.3) else 1
				ps.spawn(SIM.P.EMBER, mx + dx, y, vx, vy, life, col, sz)
			for _i in 18:
				var a := R.range(0, M.TAU)
				var sp := R.range(80, 240)
				ps.spawn(SIM.P.SPARK, mx, my, M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.2, 0.5))
			for i in 14:
				var a := R.range(0, M.TAU)
				var sp := R.range(20, 110)
				var kind: int = SIM.P.STAR if i % 2 else SIM.P.MOTE
				var life := R.range(0.4, 0.9)
				var col = R.pick([C.WHITE, F[6], F[5]])
				var sz := R.range(0.8, 1.8)
				ps.spawn(kind, mx, my, M.cos(a) * sp, M.sin(a) * sp * 0.8 - 20.0, life, col, sz)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		if t > POP and t < POP + 0.6:
			var k := 0.5 * (1.0 - (t - POP) / 0.6)
			for y in A.h:
				for x in A.w:
					if sh[y * A.w + x] != 0:
						p.blend(A.x + x, A.y + y, F[3] if sh[y * A.w + x] == 1 else F[4], k)
		var k := (t - POP) / 0.5
		if k >= 0.0 and k < 1.0:
			SIM.band(p, 0, 0, 4.0 + 30.0 * M.ease("outCubic", k), 0.2, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [F[3], F[5], F[6], C.WHITE], func(g: float) -> bool: return M.sin(g) < 0.0, k < 0.25)
		if t < POP + 0.3:
			p.glow(0, -1, 26.0, F[5], 0.3 * (t / OUT if t < OUT else 1.0 - M.clamp((t - POP) / 0.3)))

	func draw(p, _t2: float, _o: Dictionary) -> void:
		var f := int(floor(t * 30.0))
		if t < OUT:
			var k := t / OUT
			for y in A.h:
				for x in A.w:
					if _inside(x, y):
						p.light(A.x + x, A.y + y, F[6], k * k * (0.3 if sh[y * A.w + x] == 1 else 0.75))
					elif (_inside(x - 1, y) or _inside(x + 1, y) or _inside(x, y - 1) or _inside(x, y + 1)) and RNG.rand(x, y, f) < 0.25 + 0.65 * k:
						p.px(A.x + x, A.y + y, C.WHITE if k > 0.6 and RNG.rand(x, y, 7) < 0.5 else F[6])
			p.glow(mx, my, 30.0, F[5], 0.5 * k)
		elif t < OUT + 0.05:
			LIB.squeezed(p, A, sh, 1.0, C.WHITE, F[6])
			p.glow(mx, my, 40.0, F[5], 0.8)
		elif t < OUT + SQUEEZE:
			var q := M.ease("inCubic", (t - OUT - 0.05) / (SQUEEZE - 0.05))
			LIB.squeezed(p, A, sh, 1.0 - q, C.WHITE, F[6])
			p.glow(mx, my, 34.0, F[5], 0.8)
		elif t < POP:
			var q := (t - OUT - SQUEEZE) / COLLAPSE
			var hh: float = (A.h / 2.0 + 2.0) * (1.0 - M.ease("inQuad", q))
			var y := -hh - 3.0
			while y <= hh + 3.0:
				p.dot(mx, my + y, C.WHITE if absf(y) < hh else F[6], 1.0 if absf(y) < hh else 0.7)
				y += 1.0
			if hh > 4.0:
				var y2: float = -hh * 0.7
				while y2 <= hh * 0.7:
					p.dot(mx - 1, my + y2, F[5], 0.6)
					p.dot(mx + 1, my + y2, F[5], 0.6)
					y2 += 1.0
			p.glow(mx, my, 30.0, F[5], 0.9)
			p.glow(mx, my, 8.0, C.WHITE, 0.5)
		if t >= POP and t < POP + 0.22:
			var q := (t - POP) / 0.22
			SIM.flare(p, mx, my, 22.0 * M.pow(1.0 - q, 1.5) + 2.0, 1.0 - q, F)
			if q < 0.3:
				p.circle(mx, my, 4.0 * (1.0 - q / 0.3) + 1.0, C.WHITE)
		var k := (t - POP) / 0.5
		if k >= 0.0 and k < 1.0:
			SIM.band(p, 0, 0, 4.0 + 30.0 * M.ease("outCubic", k), 0.2, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [F[3], F[5], F[6], C.WHITE], func(g: float) -> bool: return M.sin(g) >= 0.0, k < 0.25)
		if t > POP and t < POP + 0.3:
			SIM.sparkle(p, mx, my - 1.0, 3.0, F[6], F[5], 0.3 * (1.0 - (t - POP) / 0.3))
		ps.draw(p)
		lights.draw(p)
