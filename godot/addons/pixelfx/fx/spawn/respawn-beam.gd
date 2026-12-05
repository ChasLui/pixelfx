const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Respawn beam",
	desc = "A guide line drops, a pillar of light slams onto the spot, and a scan bar climbs from the feet writing the character back in row by row, white-hot lines cooling to its colors.",
	tags = ["spawn", "respawn", "beam", "teleport", "scanline", "light", "one-shot"],
	size = Vector2i(128, 150),
	origin = Vector2i(64, 136),
	duration = 2.5,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#061e1b", "#0c3e36", "#136a5a", "#1f9c80", "#45d1a8", "#a8f5d8", "#ffffff"],
		width = 15,
		seed = 12,
	},
}

const ACT := {
	onBody = true,
	follow = 0,
	poses = [
		[0, { turn = 1, crouch = 4, fx = -9, fy = -14, bx = 10, by = -14, ffx = -3, fbx = 4 }],
		[1.4, { turn = 1, crouch = 4, fx = -9, fy = -14, bx = 10, by = -14, ffx = -3, fbx = 4 }],
		[1.72, { turn = 1.15, crouch = -1, fx = -13, fy = -36, bx = 14, by = -36, hy = -1, ffx = -3, fbx = 4 }],
		[2.1, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[2.5, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
}

static func actor_alpha(t: float, _o) -> float:
	return 0.0 if t < 1.35 + 0.04 else 1.0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/respawn-beam.gd")
	const LIB = preload("res://addons/pixelfx/fx/spawn/_lib.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const SLAM := 0.32
	const WRITE0 := 0.4
	const WRITE := 0.95
	const DONE := 1.35
	const LIFT := 1.47
	const DROP := 0.07
	const TOPY := -136.0

	var F: Array
	var R
	var ps
	var lights
	var body
	var rim: Array
	var top := 0
	var H := 0
	var BW: float
	var strands: Array
	var _so := PackedFloat64Array()
	var _sf := PackedFloat64Array()
	var _sw := PackedFloat64Array()
	var _bx := PackedInt32Array()
	var _by := PackedInt32Array()
	var _bmy := PackedInt32Array()
	var _bc := PackedInt32Array()
	var _bedge := PackedInt32Array()
	var t := 0.0
	var slammed := false
	var finished := false

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		BW = o.width
		body = LIB.body_of(o.actor, F)
		rim = LIB.rim_of(body)
		top = body.y
		H = body.h
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, F[5], F[4], F[3]] })
		lights = SIM.Lights.new()
		strands = []
		_so.resize(6)
		_sf.resize(6)
		_sw.resize(6)
		for i in 6:
			var sv := { o = RNG.rand(i, 1) * 1.6 - 0.8, f = 1.0 + RNG.rand(i, 2) * 3.0, w = RNG.rand(i, 3) }
			strands.append(sv)
			_so[i] = sv.o
			_sf[i] = sv.f
			_sw[i] = sv.w
		var nb: int = body.list.size()
		_bx.resize(nb)
		_by.resize(nb)
		_bmy.resize(nb)
		_bc.resize(nb)
		_bedge.resize(nb)
		for i in nb:
			var b: Dictionary = body.list[i]
			_bx[i] = int(b.x)
			_by[i] = int(b.y)
			_bmy[i] = int(b.my)
			_bc[i] = int(b.c)
			_bedge[i] = 1 if b.edge else 0

	func _scan_y(tt: float) -> float:
		return -M.ease("inOutSine", M.clamp((tt - WRITE0) / WRITE)) * (H + 2)

	func _row_t(my: int) -> float:
		return WRITE0 + (WRITE * M.acos(1.0 - 2.0 * M.clamp(float(H - my) / (H + 2)))) / PI

	func _width(tt: float) -> float:
		if tt < SLAM - DROP:
			return 0.0
		if tt < SLAM:
			return BW * 0.6
		if tt < LIFT:
			return BW * (1.0 + 0.4 * M.exp(-(tt - SLAM) * 10.0)) * (0.92 + 0.08 * M.sin(tt * 40.0))
		return BW * (1.0 - M.ease("outCubic", M.clamp((tt - LIFT) / 0.3)))

	func _bottom(tt: float) -> float:
		return 0.0 if tt < LIFT else -150.0 * M.ease("inCubic", M.clamp((tt - LIFT) / 0.4))

	func update(dt: float) -> void:
		t += dt
		if t < SLAM and R.chance(0.5):
			var s: int = R.sign_r()
			var D: float = R.range(18, 40)
			var T: float = R.range(0.15, 0.25)
			var v: float = (D * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, s * D, -R.range(0, 3), -s * v, 0, T, F[5] if R.chance(0.5) else F[4])
		if not slammed and t >= SLAM:
			slammed = true
			lights.add(0, -28, 64, F[4], 1, 0.5)
			lights.add(0, -52, 80, F[5], 1.1, 0.4)
			lights.add(0, -9, 24, C.WHITE, 0.9, 0.12)
			for i in 40:
				var s: int = R.sign_r()
				var sp: float = R.range(60, 135)
				ps.spawn(SIM.P.SPARK, s * R.range(0, 6), -1, s * sp, -R.range(20, 140), R.range(0.25, 0.7))
			for i in 12:
				ps.spawn(SIM.P.STAR, R.range(-BW, BW), -R.range(2, 40), R.range(-20, 20), -R.range(20, 70), R.range(0.5, 1), R.pick([C.WHITE, F[5]]), R.range(0.8, 1.8))
			for i in 8:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.DUST, s * R.range(4, 10), -1, s * R.range(30, 80), -R.range(3, 10), R.range(0.4, 0.7), F[2], R.range(1.5, 3))
		if t > WRITE0 and t < DONE and R.chance(0.45):
			var y: float = _scan_y(t)
			var s: int = R.sign_r()
			ps.spawn(SIM.P.SPARK, s * R.range(6, 11), y, s * R.range(40, 140), R.range(-60, 10), R.range(0.15, 0.35))
		if t > SLAM and t < LIFT + 0.2 and R.chance(0.6):
			ps.spawn(SIM.P.STAR, R.range(-1.3, 1.3) * BW, -R.range(0, 90), R.range(-6, 6), -R.range(30, 90), R.range(0.4, 0.9), R.pick([C.WHITE, F[5], F[5], F[4]]), R.range(1, 1.8) if R.chance(0.3) else 0.6)
		if not finished and t >= DONE:
			finished = true
			lights.add(0, top + H / 2.0, 40, F[5], 0.7, 0.3)
			for i in 14:
				var c: Dictionary = R.pick(rim)
				ps.spawn(SIM.P.STAR, c.x, c.y, R.range(-25, 25), -R.range(10, 50), R.range(0.4, 0.9), R.pick([C.WHITE, F[5]]), R.range(0.8, 1.8))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var w: float = _width(t)
		var b: float = _bottom(t)
		if t < SLAM:
			var k: float = M.smooth(0, SLAM * 0.7, t) * (1.0 - M.smooth(SLAM - DROP, SLAM, t) * 0.5)
			var y := TOPY
			while y < -1:
				p.dot(0, y + int(t * 60) % 2, F[5], k * (0.35 + 0.65 * ((y - TOPY) / -TOPY)))
				y += 2
			SIM.band(p, 0, 0, 10 - 4 * k, 0.2, 1, k, F, func(g: float) -> bool: return M.sin(g) < 0)
			p.glow(0, -2, 16, F[4], 0.4 * k)
		if w <= 0.2:
			return
		var y_end: float = TOPY + (-1 - TOPY) * M.ease("inCubic", M.clamp((t - SLAM + DROP) / DROP)) if t < SLAM else -1 + b
		var writing: float = M.smooth(WRITE0 - 0.05, WRITE0 + 0.1, t) * (1.0 - M.smooth(DONE, LIFT, t))
		var fill: float = 0.2 - 0.1 * writing
		var core: float = 1.0 - M.smooth(SLAM + 0.06, WRITE0 + 0.08, t)
		var used_nat := false
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.kfa_respawn_beam_column(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(F[4]), int(F[5]), int(F[6]), strands.size()]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, w, y_end, writing, fill, core, TOPY]), _so, _sf, _sw)
				used_nat = true
		if not used_nat:
			var y := TOPY
			while y <= y_end:
				for x in range(int(floor(-w)), int(ceil(w)) + 1):
					var q: float = abs((x + 0.5) / w)
					if q > 1:
						continue
					if q > 0.86:
						p.dot(x, y, C.WHITE if q > 0.94 and RNG.rand(x, y, int(t * 30)) < 0.7 else F[5], 1)
						continue
					if q < 0.7 * core:
						var hot: bool = q < 0.35 * core
						for st in strands:
							if abs((x + 0.5) / w - st.o * 0.6 - 0.05 * M.sin(t * st.f * 3.0 + y * 0.05)) < 0.04:
								hot = false
						p.px(x, y, C.WHITE if hot else (F[6] if q < 0.5 * core else F[5]))
						continue
					var a: float = fill * (1.2 - q)
					var col: int = F[4]
					for st in strands:
						if abs((x + 0.5) / w - st.o - 0.06 * M.sin(t * st.f + st.o * 7.0)) < 0.045 + 0.03 * st.w:
							a = 0.55 - 0.25 * writing
							col = F[5]
					p.blend(x, y, col, a)
				y += 1
		if y_end > TOPY + 24:
			for s in [-1, 1]:
				p.glow_line(s * w, TOPY + 24, s * w, y_end, 6, F[4], 0.3)
		p.glow(0, -5, w * 1.5 + 6, F[5], 0.45)

	func draw(p, t2: float, o: Dictionary) -> void:
		var w: float = _width(t)
		var sk: float = (t - SLAM) / 0.45
		if sk > 0 and sk < 1:
			var rx: float = 14 + 18 * M.ease("outCubic", sk)
			var ry: float = 3 + 1.5 * sk
			p.ellipse(0, 0.5, rx, ry, func(d: float, _an: float) -> int: return C.WHITE if d < 0.4 else (F[6] if d < 0.7 else F[5]), func(d: float, _an: float) -> float: return (1 - sk) * 1.4 * (1 - d * d))
			p.glow(0, -2, rx * 1.3, F[5], 0.5 * (1 - sk))
		for i in 2:
			var k: float = (t - SLAM - 0.08 * i) / 0.5
			if k > 0 and k < 1:
				SIM.band(p, 0, 0, 8 + (22.0 if i else 34.0) * M.ease("outCubic", k), 0.2, maxf(1.0, 3 * (1 - k)), 1.15 - k, F, func(_g: float) -> bool: return true, k < 0.15)
		if t >= WRITE0 and t < DONE + 0.05:
			var sy: float = _scan_y(t)
			var used_nat_b := false
			if body.list.size() > 0 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					nat.kfa_respawn_beam_body(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, body.list.size(), H, int(F[5]), int(F[6])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, WRITE0, WRITE]), _bx, _by, _bmy, _bc, _bedge)
					used_nat_b = true
			if not used_nat_b:
				var fr := int(floor(t * 30.0))
				for b in body.list:
					var t0: float = _row_t(b.my)
					var age: float = t - t0
					if age < 0:
						continue
					var glitch := 0
					if age < 0.12 and RNG.rand(b.my, fr, 9) < 0.3:
						glitch = -2 if RNG.rand(b.my, fr, 4) < 0.5 else 2
					var col: int
					if age < 0.05:
						col = C.WHITE
					elif age < 0.14:
						col = F[5]
					elif age < 0.3:
						col = C.mix(b.c, F[5], 0.5 * (1.0 - (age - 0.14) / 0.16))
					else:
						col = b.c
					p.px(b.x + glitch, b.y, F[6] if b.edge and age < 0.3 else col)
			if t < DONE:
				p.line(-w - 2, sy, w + 2, sy, func(u: float, _v: float) -> int: return C.WHITE if abs(u - 0.5) < 0.35 else F[5])
				p.line(-w, sy + 1, w, sy + 1, F[4], 0.6)
				p.glow_line(-w, sy, w, sy, 6, F[5], 0.6)
		var fk: float = (t - DONE) / 0.25
		if fk > 0 and fk < 1:
			for c in rim:
				p.dot(c.x, c.y, C.WHITE if fk < 0.4 else F[5], 1.2 - fk)
			SIM.sparkle(p, 6, top + 6, int(M.jround(6 * (1 - fk))), C.WHITE, F[5], 0.5)
		if w > 0.2 and t >= SLAM and t - SLAM < 0.1:
			p.glow(0, -30, 56, C.WHITE, 0.6 * (1.0 - (t - SLAM) / 0.1))
		ps.draw(p)
		lights.draw(p)
