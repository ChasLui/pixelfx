extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Arcane missiles",
	desc = "A volley of violet bolts fans out of the hand, curls round on twisting ribbons and pops on the target one after another.",
	tags = ["arcane", "missile", "projectile", "homing", "volley", "magic", "directional", "one-shot"],
	size = Vector2i(240, 116),
	origin = Vector2i(26, 88),
	duration = 1.75,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 3,
	},
}

const ACT := {
	target = { x = 152 },
	poses = [
		[-0.52, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -3 }],
		[-0.24, { crouch = 4, fx = 6, fy = -24, bx = 8, by = -24, ffx = 9, fbx = -7, x = -3, lean = -2 }],
		[0, { crouch = 5, fx = 6, fy = -24, bx = 8, by = -24, ffx = 9, fbx = -7, x = -3, lean = -2 }],
		[0.05, { crouch = 4, fx = 15, fy = -26, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 2 }, "snap"],
		[0.1, { crouch = 4, fx = 18, fy = -24, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 4 }, "snap"],
		[0.15, { crouch = 4, fx = 15, fy = -26, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 2 }, "snap"],
		[0.2, { crouch = 4, fx = 18, fy = -24, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 4 }, "snap"],
		[0.25, { crouch = 4, fx = 15, fy = -26, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 2 }, "snap"],
		[0.29, { crouch = 4, fx = 18, fy = -24, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 4 }, "snap"],
		[0.33, { crouch = 4, fx = 15, fy = -26, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 2 }, "snap"],
		[0.38, { crouch = 4, fx = 18, fy = -24, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 4 }, "snap"],
		[0.43, { crouch = 4, fx = 15, fy = -26, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 2 }, "snap"],
		[0.48, { crouch = 4, fx = 18, fy = -24, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 4 }, "snap"],
		[1.2, { crouch = 3, fx = 18, fy = -24, bx = -6, by = -22, ffx = 11, fbx = -9, x = -3, lean = 4 }],
		[1.7, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -3 }],
	],
	hits = [
		{ t = 0.77, stop = 0.02, push = 0.7, straw = 4, y = -24, flash = 0.03 },
		{ t = 0.85, stop = 0.02, push = 0.7, straw = 4, y = -24, flash = 0.03 },
		{ t = 0.95, stop = 0.02, push = 0.7, straw = 4, y = -24, flash = 0.03 },
		{ t = 1.08, stop = 0.02, push = 0.7, straw = 4, y = -24, flash = 0.03 },
		{ t = 1.2, stop = 0.07, shake = 0.14, amp = 1, push = 1.4, straw = 9, y = -24 },
	],
}

const HX := 15.0
const HY := -24.0
const TX := 152.0
const TY := -22.0
const TRAIL := 18

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const HX := 15.0
	const HY := -24.0
	const TX := 152.0
	const TY := -22.0
	const TRAIL := 18

	var F: Array
	var _f_i32 := PackedInt32Array()
	var R: RNG.Rng
	var ps
	var lights
	var bolts := []
	var pops := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		_f_i32.resize(F.size())
		for fi in F.size():
			_f_i32[fi] = int(F[fi])
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, F[6], F[5], F[4]] })
		lights = SIM.Lights.new()
		var fan := [-1.05, 0.7, -0.5, 1.1, -1.4]
		for i in fan.size():
			var a: float = fan[i] + R.range(-0.12, 0.12)
			var sp := R.range(130, 165)
			bolts.append({ t0 = 0.05 + i * 0.1, x = HX, y = HY, vx = M.cos(a) * sp, vy = M.sin(a) * sp, trail = [], hit = -1.0, on = false, tx = TX + R.range(-3, 3), ty = TY + R.range(-6, 6), tw = R.range(0, M.TAU), acc = 0.0 })

	func _ribbon(p, b: Dictionary) -> void:
		var pts: Array = b.trail
		var n := pts.size()
		var fade := 1.0 if b.hit < 0 else 1.0 - M.clamp((t - b.hit) / 0.16)
		if n < 2 or fade <= 0:
			return
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var px := PackedFloat64Array()
				var py := PackedFloat64Array()
				px.resize(n)
				py.resize(n)
				for i in n:
					px[i] = float(pts[i][0])
					py[i] = float(pts[i][1])
				var sp_ly: int = nat.kfa_arcane_missile_ribbon(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _f_i32, px, py, PackedInt32Array([n, p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, fade, float(b.tw)]))
				if sp_ly >= 0:
					var ly0 := sp_ly & 0xFFFF
					var ly1 := sp_ly >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				return
		for i in range(n - 1):
			var x0: float = pts[i][0]
			var y0: float = pts[i][1]
			var x1: float = pts[i + 1][0]
			var y1: float = pts[i + 1][1]
			var L := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
			if L == 0.0:
				L = 1.0
			var nx := -(y1 - y0) / L
			var ny := (x1 - x0) / L
			var d := 0.0
			while d < L:
				var u := (i + d / L) / (n - 1)
				var x := x0 + ((x1 - x0) * d) / L
				var y := y0 + ((y1 - y0) * d) / L
				var a := (1.0 - u) * 1.7 * fade
				var w := 2.6 * M.pow(1.0 - u, 0.8) + 0.3
				var q := -w
				while q <= w:
					var v := absf(q) / w
					var col: int
					if v < 0.35:
						col = C.WHITE if u < 0.25 else F[6]
					elif v < 0.7:
						col = F[6] if u < 0.4 else F[5]
					else:
						col = F[5] if u < 0.5 else F[4]
					p.dot(x + nx * q, y + ny * q, col, a * (1.0 if v < 0.7 else 0.75))
					q += 0.5
				for s in [0.0, PI]:
					var ph: float = u * 10.0 - t * 26.0 + b.tw + s
					var off := M.sin(ph) * (w + 1.4)
					if M.cos(ph) > -0.2:
						p.dot(x + nx * off, y + ny * off, (C.WHITE if u < 0.35 else F[6]) if M.cos(ph) > 0.4 else F[4], a)
				d += 0.5
			if i % 3 == 0:
				p.glow(x0, y0, 9.0 * (1.0 - float(i) / n) + 3.0, F[5], 0.3 * (1.0 - float(i) / n) * fade)

	func _head(p, b: Dictionary) -> void:
		var x: float = b.x
		var y: float = b.y
		for i in 4:
			var a: float = t * 24.0 + (i * M.TAU) / 4.0 + b.tw
			var l := 5.5 + 1.5 * M.sin(t * 50.0 + i)
			p.line(x + M.cos(a) * 3.2, y + M.sin(a) * 3.2, x + M.cos(a) * l, y + M.sin(a) * l, F[6])
		p.circle(x, y, 3.8, F[4])
		p.circle(x, y, 3.0, F[5])
		p.circle(x, y, 2.1, F[6])
		p.circle(x, y, 1.2, C.WHITE)
		p.glow(x, y, 24.0, F[5], 0.6)
		p.glow(x, y, 7.0, C.WHITE, 0.4)

	func _pop(p, q: float, x: float, y: float) -> void:
		if q < 0.16:
			var r := 9.0 * (1.0 - q / 0.16) + 1.5
			p.circle(x, y, r + 1.5, F[5])
			p.circle(x, y, r, C.WHITE)
		if q < 0.4:
			var l := 15.0 * (1.0 - q / 0.4) + 3.0
			var d := -l
			while d <= l:
				var a := absf(d) / l
				var c: int = C.WHITE if a < 0.3 else (F[6] if a < 0.65 else F[5])
				p.dot(x + d, y, c, 1.15 - a)
				p.dot(x, y + d * 0.7, c, 1.15 - a)
				d += 1.0
		var rr := 3.0 + 18.0 * M.ease("outCubic", q)
		p.ring(x, y, rr + 0.5, maxf(1.0, 3.0 * (1.0 - q)), C.WHITE if q < 0.3 else F[6], 1.2 - q)

	func _lock(p) -> void:
		var k := M.smooth(0, 0.22, t) * (1.0 - M.smooth(1.15, 1.45, t))
		if k <= 0:
			return
		var kick := 0.0
		for q in pops:
			var e: float = M.exp(-M.pow((t - q.t) / 0.06, 2.0))
			kick = maxf(kick, e)
		var r := 9.0 + 10.0 * (1.0 - M.ease("outCubic", M.smooth(0, 0.22, t))) + 3.0 * kick
		var spin := t * 1.5
		for i in 4:
			var a0 := spin + (i * M.TAU) / 4.0 - 0.38
			var a := a0
			while a <= a0 + 0.76:
				p.dot(TX + M.cos(a) * r, TY + M.sin(a) * r, C.WHITE if kick > 0.4 else F[5], k)
				a += 0.06
		p.glow(TX, TY, 12.0, F[4], 0.2 * k)

	func update(dt: float) -> void:
		t += dt
		for b in bolts:
			if t < b.t0 or b.hit >= 0:
				continue
			if not b.on:
				b.on = true
				lights.add(HX, HY, 28.0, F[5], 0.7, 0.14)
				var base: float = M.atan2(b.vy, b.vx)
				for i in 4:
					var aa := base + R.range(-0.6, 0.6)
					var va := R.range(60, 140)
					var ab := base + R.range(-0.6, 0.6)
					var vb := R.range(60, 140)
					var life := R.range(0.12, 0.25)
					ps.spawn(SIM.P.MOTE, HX, HY, M.cos(aa) * va, M.sin(ab) * vb, life, F[6], 0.6)
			var age: float = t - b.t0
			var dx: float = b.tx - b.x
			var dy: float = b.ty - b.y
			var d := sqrt(dx * dx + dy * dy)
			if d == 0.0:
				d = 1.0
			var sp := 150.0 + 560.0 * age * age
			var steer := minf(1.0, (1.4 + 15.0 * age) * dt)
			b.vx += ((dx / d) * sp - b.vx) * steer
			b.vy += ((dy / d) * sp - b.vy) * steer
			b.x += b.vx * dt
			b.y += b.vy * dt
			b.trail.insert(0, [b.x, b.y])
			if b.trail.size() > TRAIL:
				b.trail.pop_back()
			b.acc += dt
			if b.acc > 0.012:
				b.acc = 0.0
				if R.chance(0.6):
					var vx: float = -b.vx * 0.08 + R.range(-25, 25)
					var vy: float = -b.vy * 0.08 + R.range(-25, 25)
					var life := R.range(0.2, 0.4)
					var col = F[6] if R.chance(0.5) else F[5]
					ps.spawn(SIM.P.MOTE, b.x, b.y, vx, vy, life, col, 0.55)
			if d < 3.0 or age > 1.3:
				b.hit = t
				pops.append({ t = t, x = b.x, y = b.y })
				lights.add(b.x, b.y, 70.0, F[5], 0.9, 0.3)
				lights.add(b.x, b.y, 24.0, C.WHITE, 0.85, 0.09)
				for i in 16:
					var a := R.range(0, M.TAU)
					var v := R.range(80, 230)
					ps.spawn(SIM.P.SPARK, b.x, b.y, M.cos(a) * v, M.sin(a) * v - 40.0, R.range(0.15, 0.45))
				for i in 7:
					var a := R.range(-PI, 0.3)
					var v := R.range(40, 140)
					var life := R.range(0.25, 0.48)
					var col = R.pick([C.WHITE, F[6], F[5]])
					var sz := R.range(0.8, 1.6)
					ps.spawn(SIM.P.STAR if i % 2 else SIM.P.MOTE, b.x, b.y, M.cos(a) * v, M.sin(a) * v, life, col, sz)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o: Dictionary) -> void:
		for q in pops:
			var k := 1.0 - M.clamp((t - q.t) / 0.5)
			if k > 0:
				p.glow(q.x, -1, 22.0, F[5], 0.25 * k * k)

	func draw(p, _t: float, _o: Dictionary) -> void:
		_lock(p)
		for b in bolts:
			if b.on:
				_ribbon(p, b)
		for b in bolts:
			if b.on and b.hit < 0:
				_head(p, b)
		for q in pops:
			var k: float = (t - q.t) / 0.35
			if k < 1:
				_pop(p, k, q.x, q.y)
		if t < 0.55:
			SIM.sparkle(p, HX, HY, 3.0 + 2.0 * M.sin(t * 40.0), F[6], F[5], 0.45 * (1.0 - t / 0.55))
		ps.draw(p)
		lights.draw(p)
