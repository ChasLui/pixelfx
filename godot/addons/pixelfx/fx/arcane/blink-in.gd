extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Blink in",
	desc = "Glittering bits spiral in to a point of light that opens into a line, then into a white silhouette that cools into the caster.",
	tags = ["arcane", "blink", "teleport", "appear", "movement", "magic", "one-shot"],
	size = Vector2i(136, 96),
	origin = Vector2i(68, 80),
	duration = 1.4,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 12,
	},
}

const LINE := 0.26
const GROW := 0.1
const OPEN := 0.12
const ARRIVE := LINE + GROW + OPEN

const ACT := {
	onBody = true,
	poses = [
		[0, { crouch = 7, lean = 3, fx = 9, fy = -12, bx = 12, by = -12, ffx = 8, fbx = -6 }],
		[0.48, { crouch = 7, lean = 3, fx = 9, fy = -12, bx = 12, by = -12, ffx = 8, fbx = -6 }],
		[0.56, { crouch = 6, lean = 3, fx = 9, fy = -12, bx = 12, by = -12, ffx = 8, fbx = -6 }, "snap"],
		[0.95, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[1.4, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [{ t = 0.48, stop = 0.03, shake = 0.1, amp = 1 }],
	dust = [{ t = 0.48, x = 0, n = 7 }],
}

static func actor_alpha(t: float, _o) -> float:
	return 0.0 if t < ARRIVE else 1.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

	const LINE := 0.26
	const GROW := 0.1
	const OPEN := 0.12
	const ARRIVE := LINE + GROW + OPEN

	var F: Array
	var R: RNG.Rng
	var A: Dictionary
	var sh: PackedByteArray
	var ps
	var lights
	var mx: float
	var my: float
	var COLS: Array
	var bits := []
	var _btx := PackedFloat64Array()
	var _bty := PackedFloat64Array()
	var _box := PackedFloat64Array()
	var _boy := PackedFloat64Array()
	var _bt0 := PackedFloat64Array()
	var _bt1 := PackedFloat64Array()
	var _bspin := PackedFloat64Array()
	var _bc := PackedInt32Array()
	var t := 0.0
	var arrived := false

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
		_btx.resize(230)
		_bty.resize(230)
		_box.resize(230)
		_boy.resize(230)
		_bt0.resize(230)
		_bt1.resize(230)
		_bspin.resize(230)
		_bc.resize(230)
		for bi in 230:
			var a := R.range(0, M.TAU)
			var d := R.range(16, 46)
			var ty: float = A.y + R.range(3, A.h - 2)
			var oy := M.sin(a) * d * 0.8 - 6.0
			if ty + oy > -2:
				oy = -absf(oy) - 2.0
			var tx := mx + R.range(-1, 1)
			var t0 := R.range(0, 0.1)
			var t1 := LINE + R.range(-0.02, GROW)
			var spin := R.range(0.8, 1.8) * R.sign_r()
			var col = R.pick(COLS)
			var ox := M.cos(a) * d
			bits.append({ tx = tx, ty = ty, ox = ox, oy = oy, t0 = t0, t1 = t1, spin = spin, c = col })
			_btx[bi] = tx
			_bty[bi] = ty
			_box[bi] = ox
			_boy[bi] = oy
			_bt0[bi] = t0
			_bt1[bi] = t1
			_bspin[bi] = spin
			_bc[bi] = int(col)

	func _at(b: Dictionary, tt: float) -> Array:
		var k := M.clamp((tt - b.t0) / (b.t1 - b.t0))
		var e := M.ease("outCubic", k)
		var r := 1.0 - e
		var sp: float = b.spin * r * 1.2
		var ox: float = b.ox * M.cos(sp) - b.oy * M.sin(sp)
		var oy: float = b.ox * M.sin(sp) + b.oy * M.cos(sp)
		return [b.tx + ox * r, minf(-1.0, b.ty + oy * r), k]

	func _inside(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < A.w and y < A.h and A.mask.data[y * A.w + x] != 0

	func update(dt: float) -> void:
		t += dt
		if t < LINE and R.chance(0.6):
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
		if not arrived and t >= ARRIVE:
			arrived = true
			lights.add(mx, my - 6, 56.0, F[5], 0.9, 0.35)
			lights.add(mx, my, 24.0, C.WHITE, 0.8, 0.1)
			for _i in 30:
				var a := R.range(0, M.TAU)
				var sp := R.range(35, 110)
				var kind: int = SIM.P.STAR if R.chance(0.6) else SIM.P.MOTE
				var life := R.range(0.4, 0.85)
				var col = R.pick(COLS)
				var sz := R.range(0.6, 1.6)
				ps.spawn(kind, mx, my, M.cos(a) * sp, M.sin(a) * sp * 0.7 - 30.0, life, col, sz)
			for _i in 12:
				var s := R.sign_r()
				ps.spawn(SIM.P.SPARK, mx + s * R.range(2, 8), -1, s * R.range(60, 180), -R.range(20, 110), R.range(0.2, 0.45))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		var k := (t - ARRIVE + 0.03) / 0.5
		if k >= 0.0 and k < 1.0:
			SIM.band(p, 0, 0, 4.0 + 30.0 * M.ease("outCubic", k), 0.2, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [F[3], F[5], F[6], C.WHITE], func(g: float) -> bool: return M.sin(g) < 0.0, k < 0.25)
		p.glow(0, -1, 26.0, F[5], 0.3 * (t / ARRIVE if t < ARRIVE else 1.0 - M.clamp((t - ARRIVE) / 0.5)))

	func draw(p, _t2: float, _o: Dictionary) -> void:
		var used_nat_b := false
		if bits.size() > 0 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var sp_ly: int = nat.kfa_blink_in_bits(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _btx, _bty, _box, _boy, _bt0, _bt1, _bspin, _bc, PackedInt32Array([bits.size(), p.w, p.h, p.ox, p.oy, int(F[5]), int(F[6])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t]))
				LIB._merge_ly(p, sp_ly)
				used_nat_b = true
		if not used_nat_b:
			for b in bits:
				if t < b.t0 or t > b.t1 + 0.02:
					continue
				var q := _at(b, t)
				var x: float = q[0]
				var y: float = q[1]
				var k: float = q[2]
				p.dot(x, y, C.WHITE if k > 0.75 else b.c, minf(1.0, 0.35 + k * 2.0))
				if k > 0.55:
					var pv := _at(b, t - 0.015)
					p.dot((x + pv[0]) / 2.0, (y + pv[1]) / 2.0, F[5], 0.8)
				if k > 0.8:
					p.glow(x, y, 3.0, F[6], 0.3)
		if t >= LINE - 0.04 and t < LINE:
			var q := (t - LINE + 0.04) / 0.04
			SIM.sparkle(p, mx, my, 2.0 + 3.0 * q, F[6], F[5], 0.6)
		elif t >= LINE and t < LINE + GROW:
			var q := M.ease("outCubic", (t - LINE) / GROW)
			var hh: float = (A.h / 2.0 + 3.0) * q
			var y := -hh - 2.0
			while y <= hh + 2.0:
				p.dot(mx, my + y, C.WHITE if absf(y) < hh else F[6], 1.0 if absf(y) < hh else 0.7)
				y += 1.0
			var y2: float = -hh * 0.7
			while y2 <= hh * 0.7:
				p.dot(mx - 1, my + y2, F[5], 0.6)
				p.dot(mx + 1, my + y2, F[5], 0.6)
				y2 += 1.0
			p.glow(mx, my, 30.0, F[5], 0.9)
			p.glow(mx, my, 8.0, C.WHITE, 0.5)
		elif t >= LINE + GROW and t < ARRIVE:
			var q := M.ease("outCubic", (t - LINE - GROW) / OPEN)
			LIB.squeezed(p, A, sh, q, C.WHITE, F[6])
			p.glow(mx, my, 36.0, F[5], 0.8)
		elif t >= ARRIVE and t < ARRIVE + 0.42:
			var k := 1.0 - (t - ARRIVE) / 0.42
			var f := int(floor(t * 30.0))
			if k > 0.86:
				LIB.squeezed(p, A, sh, 1.0, C.WHITE, F[6])
			var used_nat_a := false
			if A.w > 0 and A.h > 0 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var sp_ly: int = nat.kfa_blink_in_arrive(p.C, p.L, p.frame.light_x0, p.frame.light_x1, A.mask.data, sh, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(A.w), int(A.h), int(A.x), int(A.y), f, int(F[6])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, k]))
					LIB._merge_ly(p, sp_ly)
					used_nat_a = true
			if not used_nat_a:
				for y in A.h:
					for x in A.w:
						if _inside(x, y):
							p.light(A.x + x, A.y + y, F[6], k * k * (0.3 if sh[y * A.w + x] == 1 else 0.8))
						elif (_inside(x - 1, y) or _inside(x + 1, y) or _inside(x, y - 1) or _inside(x, y + 1)) and RNG.rand(x, y, f) < 0.85 * k:
							p.px(A.x + x, A.y + y, C.WHITE if k > 0.5 and RNG.rand(x, y, 7) < 0.5 else F[6])
			p.glow(mx, my, 34.0, F[5], 0.6 * k)
		if t >= ARRIVE and t < ARRIVE + 0.2:
			var q := (t - ARRIVE) / 0.2
			SIM.flare(p, mx, my - 4.0, 18.0 * M.pow(1.0 - q, 1.5) + 2.0, 1.0 - q, F)
		var k := (t - ARRIVE + 0.03) / 0.5
		if k >= 0.0 and k < 1.0:
			SIM.band(p, 0, 0, 4.0 + 30.0 * M.ease("outCubic", k), 0.2, maxf(1.0, 3.0 * (1.0 - k)), 1.15 - k, [F[3], F[5], F[6], C.WHITE], func(g: float) -> bool: return M.sin(g) >= 0.0, k < 0.25)
		ps.draw(p)
		lights.draw(p)
