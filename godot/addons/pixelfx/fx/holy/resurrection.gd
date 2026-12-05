extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Resurrection",
	desc = "Light pours down on the fallen and life climbs back up the body; wings of light unfold, a halo forms, one great wingbeat, then the wings scatter into feathers.",
	tags = ["holy", "revive", "resurrect", "wings", "halo", "light", "character", "one-shot"],
	size = Vector2i(192, 160),
	origin = Vector2i(96, 140),
	duration = 4.8,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"], ash = ["#16131c", "#26222f", "#3a3546", "#524c5e", "#6e6878", "#8c8796"], seed = 5 },
}

const ACT := {
	onBody = true,
	follow = 0.6,
	poses = [
		[0.0, { turn = 0.9, crouch = 8, lean = 6, hy = 2, fx = -4, fy = -10, bx = 9, by = -10, ffx = 8, fbx = -7 }],
		[0.5, { turn = 0.9, crouch = 8, lean = 6, hy = 2, fx = -4, fy = -10, bx = 9, by = -10, ffx = 8, fbx = -7 }],
		[0.85, { turn = 0.9, crouch = 6, lean = 4, hy = 1, fx = -4, fy = -10, bx = 9, by = -10, ffx = 8, fbx = -7 }],
		[1.15, { turn = 1.0, crouch = 2, fx = -8, fy = -17, bx = 9, by = -17 }],
		[1.5, { turn = 1.15, crouch = -1, y = -2, fx = -15, fy = -33, bx = 16, by = -33, hy = -1, ffx = -3, ffy = -5, fbx = 4, fby = -5 }],
		[1.95, { turn = 1.15, crouch = -1, y = -3, fx = -15, fy = -33, bx = 16, by = -33, hy = -1, ffx = -3, ffy = -5, fbx = 4, fby = -5 }],
		[2.1, { turn = 1.15, crouch = 1, y = -2, fx = -15, fy = -37, bx = 16, by = -37, hy = -1, ffx = -3, ffy = -5, fbx = 4, fby = -5 }],
		[2.3, { turn = 1.15, crouch = -1, y = -9, fx = -15, fy = -38, bx = 16, by = -38, hy = -1, ffx = -3, ffy = -5, fbx = 4, fby = -5 }],
		[2.95, { turn = 1.15, crouch = -1, y = -6, fx = -15, fy = -33, bx = 16, by = -33, hy = -1, ffx = -3, ffy = -5, fbx = 4, fby = -5 }],
		[3.8, { turn = 1.0, y = 0, crouch = 2, fx = -8, fy = -17, bx = 9, by = -17 }],
		[4.3, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[4.8, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	dust = [{ t = 3.8, x = 0, n = 5 }],
}

const TOP := -140.0
const POUR := 0.34
const CL0 := 0.5
const CL1 := 1.15
const W0 := 1.1
const H0 := 1.24
const H1 := 1.5
const B0 := 1.95
const B1 := 2.25
const B2 := 2.37
const B3 := 2.8
const SC := 2.95
const GONE := 3.85
const SC_OFF := 2.95
const HX := 0.0
const HY := -47.0
const HRX := 9.5
const HRY := 2.6

const SHOULDER := [4.0, -20.0]
const ARM_OPEN := [[0.0, 0.0], [7.0, -9.0], [15.0, -19.0], [20.0, -27.0]]
const ARM_FOLD := [[0.0, 0.0], [2.0, -2.0], [3.0, -3.0], [4.0, -3.0]]
const QUILLS := [
	[0.14, 1.35, 11.0, 2.6, 1], [0.26, 1.12, 14.0, 2.8, 1], [0.38, 0.88, 17.0, 3.0, 1], [0.5, 0.62, 19.0, 3.1, 1], [0.62, 0.35, 21.0, 3.2, 1], [0.72, 0.08, 23.0, 3.3, 1],
	[0.8, -0.2, 26.0, 3.4, 0], [0.85, -0.45, 29.0, 3.5, 0], [0.9, -0.72, 31.0, 3.6, 0], [0.95, -1.0, 30.0, 3.6, 0], [1.0, -1.3, 26.0, 3.4, 0],
	[0.22, 1.2, 7.0, 2.2, 2], [0.34, 0.98, 8.0, 2.3, 2], [0.46, 0.75, 9.0, 2.4, 2], [0.58, 0.5, 10.0, 2.5, 2], [0.7, 0.22, 10.0, 2.5, 2], [0.81, -0.1, 11.0, 2.6, 2], [0.92, -0.5, 11.0, 2.6, 2],
]
const FLEX := [1.0, 0.5, 0.3]

static func along(pts: Array, s: float) -> Array:
	var L := 0.0
	var seglen := []
	for i in range(1, pts.size()):
		var dx: float = pts[i][0] - pts[i - 1][0]
		var dy: float = pts[i][1] - pts[i - 1][1]
		seglen.append(sqrt(dx * dx + dy * dy))
		L += seglen[i - 1]
	var d := s * L
	for i in seglen.size():
		if d <= seglen[i] or i == seglen.size() - 1:
			var f := (M.clamp(d / seglen[i]) if seglen[i] != 0.0 else 0.0)
			return [M.lerp(pts[i][0], pts[i + 1][0], f), M.lerp(pts[i][1], pts[i + 1][1], f)]
		d -= seglen[i]
	return pts[pts.size() - 1]

static func beat(tt: float) -> float:
	if tt < B0:
		return 0.0
	if tt < B1:
		return -0.34 * M.ease("inOutSine", M.seg(tt, B0, B1))
	if tt < B2:
		return M.lerp(-0.34, 0.66, M.ease("inQuad", M.seg(tt, B1, B2)))
	return 0.66 * (1.0 - M.ease("outBack", M.seg(tt, B2, B3), 1.3))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/holy/resurrection.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

	const TOP := -140.0
	const POUR := 0.34
	const CL0 := 0.5
	const CL1 := 1.15
	const W0 := 1.1
	const H0 := 1.24
	const H1 := 1.5
	const B0 := 1.95
	const B1 := 2.25
	const B2 := 2.37
	const B3 := 2.8
	const SC := 2.95
	const HX := 0.0
	const HY := -47.0
	const HRX := 9.5
	const HRY := 2.6
	const SHOULDER := [4.0, -20.0]
	const ARM_OPEN := [[0.0, 0.0], [7.0, -9.0], [15.0, -19.0], [20.0, -27.0]]
	const ARM_FOLD := [[0.0, 0.0], [2.0, -2.0], [3.0, -3.0], [4.0, -3.0]]
	const QUILLS := [
		[0.14, 1.35, 11.0, 2.6, 1], [0.26, 1.12, 14.0, 2.8, 1], [0.38, 0.88, 17.0, 3.0, 1], [0.5, 0.62, 19.0, 3.1, 1], [0.62, 0.35, 21.0, 3.2, 1], [0.72, 0.08, 23.0, 3.3, 1],
		[0.8, -0.2, 26.0, 3.4, 0], [0.85, -0.45, 29.0, 3.5, 0], [0.9, -0.72, 31.0, 3.6, 0], [0.95, -1.0, 30.0, 3.6, 0], [1.0, -1.3, 26.0, 3.4, 0],
		[0.22, 1.2, 7.0, 2.2, 2], [0.34, 0.98, 8.0, 2.3, 2], [0.46, 0.75, 9.0, 2.4, 2], [0.58, 0.5, 10.0, 2.5, 2], [0.7, 0.22, 10.0, 2.5, 2], [0.81, -0.1, 11.0, 2.6, 2], [0.92, -0.5, 11.0, 2.6, 2],
	]
	const FLEX := [1.0, 0.5, 0.3]

	var PAL: Array
	var AS: Array
	var A: Dictionary
	var S: Dictionary
	var WING: Array
	var R
	var ps
	var lights
	var loose
	var rows := {}
	var rays := []
	var cores := []
	var motes := []
	var quills := []
	var profile := PackedFloat32Array()
	var t := 0.0
	var poured := false
	var flashed := false
	var formed := false
	var beaten := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		AS = C.fit(o.ash, 6)
		A = o.actor
		S = LIB.shape_of(A)
		WING = [PAL[2], PAL[3], PAL[4], PAL[5], PAL[6], C.WHITE]
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[3]], haze = PAL[4] })
		lights = SIM.Lights.new()
		loose = LIB.Feathers.new(R, 0.0)
		for e in S.edge:
			var y: int = e[1]
			if not rows.has(y):
				rows[y] = []
			rows[y].append(e[0])
		for i in 6:
			rays.append({ o = -0.75 + i * 0.3 + R.range(-0.08, 0.08), w = R.range(0.1, 0.2), b = R.range(0.55, 1.0), f = R.range(1.5, 3.5), ph = R.range(0.0, M.TAU) })
		var sorted := rays.duplicate()
		sorted.sort_custom(func(a, b) -> bool: return a.b > b.b)
		cores = [sorted[0], sorted[1]]
		for i in 34:
			motes.append({ q = R.range(-1.0, 1.0), y = R.range(0.0, 1.0), v = R.range(4.0, 11.0), amp = R.range(0.6, 2.4), ph = R.range(0.0, M.TAU), f = R.range(0.6, 1.4) })
		var reach := []
		for q in QUILLS:
			var b: Array = SELF.along(ARM_OPEN, q[0])
			reach.append(sqrt(M.pow(b[0] + M.cos(q[1]) * q[2], 2.0) + M.pow(b[1] + M.sin(q[1]) * q[2], 2.0)))
		var far: float = reach.max()
		for i in QUILLS.size():
			var q: Array = QUILLS[i]
			var kind: int = q[4]
			var fold := 1.45 + (i % 6) * 0.04
			var open: float = (0.06 + (q[0] - 0.8) * 0.45) if kind == 0 else (q[0] * 0.06 if kind == 1 else 0.03 + q[0] * 0.05)
			var off0: float = SELF.SC_OFF + (1.0 - reach[i] / far) * 0.2 + R.range(0.0, 0.04)
			var off1: float = SELF.SC_OFF + (1.0 - reach[i] / far) * 0.2 + R.range(0.0, 0.04)
			quills.append({ s = q[0], ang = q[1], len = q[2], wid = q[3], kind = kind, fold = fold, open = open, off = [off0, off1], gone = [false, false] })
		profile.resize(121)

	func _climb_y(tt: float) -> float:
		return M.lerp(1.0, S.top - 2.0, M.ease("inOutSine", M.seg(tt, CL0, CL1)))

	func _shaft_k(tt: float) -> float:
		return M.smooth(0.0, 0.12, tt) * (1.0 - M.smooth(3.0, 3.75, tt))

	func _shaft_w(tt: float) -> float:
		return M.lerp(0.4, 1.0, M.ease("outCubic", M.seg(tt, 0.0, 0.6))) * M.lerp(1.0, 0.12, M.ease("inCubic", M.seg(tt, 2.9, 3.6)))

	func _half_w(y: float, tt: float) -> float:
		return M.lerp(8.0, 25.0, (y - TOP) / -TOP) * _shaft_w(tt)

	func _wing(tt: float, side: int) -> Dictionary:
		var oa := M.ease("outBack", M.seg(tt, W0, W0 + 0.4), 1.6)
		var rot := SELF.beat(tt)
		var om := (SELF.beat(tt) - SELF.beat(tt - 0.03)) / 0.03
		var arm := []
		for i in ARM_FOLD.size():
			arm.append([M.lerp(ARM_FOLD[i][0], ARM_OPEN[i][0], oa), M.lerp(ARM_FOLD[i][1], ARM_OPEN[i][1], oa)])
		var cr := M.cos(rot)
		var sr := M.sin(rot)
		var place := func(pt: Array) -> Array:
			return [side * (SHOULDER[0] + pt[0] * cr - pt[1] * sr), SHOULDER[1] + pt[0] * sr + pt[1] * cr]
		var a0 := M.smooth(W0, W0 + 0.1, tt)
		var out := []
		for i in quills.size():
			var q: Dictionary = quills[i]
			var off_t: float = q.off[0] if side > 0 else q.off[1]
			if tt >= off_t + 0.05:
				continue
			var of := M.ease("outBack", M.seg(tt, W0 + q.open, W0 + q.open + 0.42), 2.0)
			var base: Array = place.call(SELF.along(arm, q.s))
			var ang := M.lerp(q.fold, q.ang, of) + rot - M.clamp(om * 0.045 * FLEX[q.kind], -0.5, 0.5)
			out.append({ i = i, q = q, x = base[0], y = base[1], ang = ang if side > 0 else PI - ang, len = q.len * M.lerp(0.3, 1.0, of), wid = q.wid, a = a0, hot = (tt < W0 + q.open + 0.07 or tt >= off_t) })
		var arm2 := []
		for pt in arm:
			arm2.append(place.call(pt))
		return { out = out, arm = arm2, rot = rot }

	func _find_item(out: Array, qi: int) -> Dictionary:
		for f in out:
			if f.i == qi:
				return f
		return {}

	func _draw_wing(p, side: int) -> void:
		var w := _wing(t, side)
		var out: Array = w.out
		if out.is_empty():
			return
		var order := out.duplicate()
		order.sort_custom(func(a, b) -> bool: return a.q.ang > b.q.ang)
		for f in order:
			if f.q.kind != 2:
				LIB.feather(p, f.x, f.y, f.ang, f.len, f.wid, WING, f.a, side, 1.0 if f.hot else 0.0)
		for f in order:
			if f.q.kind == 2:
				LIB.feather(p, f.x, f.y, f.ang, f.len, f.wid, WING, f.a, side, 1.0 if f.hot else 0.0)
		var k := float(out.size()) / quills.size()
		var arm: Array = w.arm
		var f0: Dictionary = out[0]
		if k > 0.5:
			var lower := []
			for pt in arm:
				lower.append([pt[0], pt[1] + 1.0])
			p.polyline(lower, PAL[5], f0.a)
			p.polyline(arm, C.WHITE, f0.a)
		p.glow(side * 28.0, -36.0, 38.0, PAL[4], 0.26 * f0.a * k)
		var g := fposmod((t - W0 - 0.45) * 1.3, 1.0)
		if k > 0.9 and t > W0 + 0.45 and g < 0.8:
			var gp: Array = SELF.along(arm, g / 0.8)
			SIM.sparkle(p, gp[0], gp[1], 2.0 + M.sin((g / 0.8) * PI) * 2.0, C.WHITE, PAL[6], 0.4)
		p.glow_line(arm[0][0], arm[0][1], arm[3][0], arm[3][1], 7.0, PAL[5], 0.25 * f0.a * k)
		if t > B1 + 0.03 and t < B2 + 0.14:
			var fade := 1.0 - M.smooth(B2, B2 + 0.14, t)
			for i in [6, 8, 10]:
				var pts := []
				for j in 10:
					var tt := maxf(B1 + 0.01, t - j * 0.012)
					var f: Dictionary = _find_item(_wing(tt, side).out, i)
					if not f.is_empty():
						pts.append([f.x + M.cos(f.ang) * (f.len - 1.0), f.y + M.sin(f.ang) * (f.len - 1.0)])
				for j in range(1, pts.size()):
					p.line(pts[j - 1][0], pts[j - 1][1], pts[j][0], pts[j][1], C.WHITE if j < 3 else (PAL[6] if j < 6 else PAL[4]), fade * (1.1 - j / 10.0))

	func _shaft(p) -> void:
		var k := _shaft_k(t)
		if k <= 0.0:
			return
		for i in 121:
			var q := (i - 60) / 40.0
			var I := 0.0
			for r in rays:
				var d: float = (q - r.o) / r.w
				I += r.b * M.exp(-d * d) * (0.72 + 0.28 * M.sin(t * r.f + r.ph))
			profile[i] = (I * 0.6 + 0.35 * maxf(0.0, 1.0 - q * q)) * M.smooth(1.25, 0.7, absf(q))
		var front := M.lerp(TOP, 1.0, M.ease("inQuad", M.seg(t, 0.0, POUR)))
		var done_nat := false
		if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
			var nat = p._get_nat()
			if nat != null:
				var sp: int = nat.holy_resurrection_shaft(p.C, p.L, p.frame.light_x0, p.frame.light_x1, profile, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, TOP, front, _shaft_w(t), k, int(PAL[6]), int(PAL[4]))
				if sp >= 0:
					var ly0 := sp & 0xFFFF
					var ly1 := sp >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				done_nat = true
		if not done_nat:
			var w0 := _half_w(0.0, t) * 1.3
			p.each(-w0 - 1.0, TOP, w0 + 1.0, minf(front, 0.5), func(x: float, y: float, sx: int, sy: int) -> void:
				var w := _half_w(y, t)
				var q := x / w
				if q < -1.5 or q > 1.5:
					return
				var I: float = profile[int(M.jround(q * 40.0)) + 60] * k * (0.75 + 0.25 * M.smooth(TOP, 0.0, y)) * M.smooth(front, front - 10.0, y)
				if I <= 0.01:
					return
				p.blend_px(sx, sy, PAL[6], I * 0.24)
				p.add(sx, sy, PAL[4], I * 0.3))
		for r in cores:
			var sh := 0.75 + 0.25 * M.sin(t * r.f + r.ph)
			var y := TOP
			while y < minf(front, 0.0):
				var pulse := 0.5 + 0.5 * M.sin(y * 0.13 - t * 11.0 + r.ph)
				p.dot(r.o * _half_w(y, t), y, C.WHITE if pulse > 0.8 else PAL[6], k * sh * (0.15 + 0.55 * pulse) * M.smooth(front, front - 10.0, y))
				y += 1.0
		if t < POUR + 0.05 and front > TOP + 14.0:
			var fy := minf(front, 0.0)
			p.glow(0.0, fy, 14.0, PAL[5], 0.7 * k)
			for dy in range(-6, 1):
				p.dot(0.0, fy + dy, C.WHITE if dy > -3 else PAL[6], 1.0 + dy / 7.0)
		for m in motes:
			var y := TOP + fposmod(m.y * -TOP + t * m.v, -TOP)
			if y > front:
				continue
			var w := _half_w(y, t)
			var x: float = m.q * w + M.sin(t * m.f + m.ph) * m.amp
			var idx := int(M.jround((x / w) * 40.0)) + 60
			var I: float = (profile[idx] * k) if (idx >= 0 and idx <= 120) else NAN
			if I < 0.25:
				continue
			p.dot(x, y, C.WHITE if I > 0.75 else (PAL[6] if I > 0.5 else PAL[5]), minf(1.0, I * 1.4))
			p.light(x, y, PAL[5], I * 0.5)

	func _pool(p, back: bool) -> void:
		var k := _shaft_k(t) * M.smooth(POUR - 0.05, POUR + 0.1, t)
		var w := _half_w(0.0, t) * 1.25
		if k <= 0.0:
			return
		if back:
			p.glow(0.0, -2.0, w * 1.6, PAL[4], 0.3 * k)
			return
		for y in 4:
			var x := int(floor(-w))
			while x <= w:
				var u := sqrt(M.pow(x / w, 2.0) + M.pow(y / 4.0, 2.0))
				if u < 1.0:
					var a: float = k * (sqrt(1.0 - u) * 1.2 if y == 0 else (1.0 - u) * 0.9)
					p.dot(x, y, (PAL[5] if y != 0 else C.WHITE) if u < 0.3 else (PAL[5] if u < 0.6 else (PAL[4] if u < 0.85 else PAL[3])), a)
				x += 1

	func _halo(p) -> void:
		var form := M.ease("outCubic", M.seg(t, H0, H1))
		var k := 1.0 - M.smooth(3.35, 3.9, t)
		if form <= 0.0 or k <= 0.0:
			return
		var white := t >= H1 and t < H1 + 0.06
		var gl := (t - H1) * 4.2 + PI / 2.0
		var n := 96
		for j in n:
			var g := (float(j) / n) * M.TAU
			var from_front := absf(fposmod(g - PI / 2.0 + PI, M.TAU) - PI)
			if from_front > form * PI + 0.02:
				continue
			var x := HX + M.cos(g) * HRX * (0.9 + 0.1 * form)
			var y := HY + M.sin(g) * HRY
			var near := M.sin(g) >= 0.0
			var dg := absf(fposmod(g - gl + PI, M.TAU) - PI)
			var hot := white or dg < 0.22 or from_front > form * PI - 0.3
			if near:
				p.dot(x, y, C.WHITE if hot else PAL[6], k)
				p.dot(x, y + 1.0, PAL[6] if hot else PAL[4], k)
			else:
				p.dot(x, y, PAL[6] if hot else PAL[5], k * 0.9)
		p.glow(HX, HY, 20.0, PAL[4], 0.4 * k * form)
		p.glow(HX, HY + 1.0, 9.0, C.WHITE, 0.2 * k * form)
		var gx := HX + M.cos(gl) * HRX
		var gy := HY + M.sin(gl) * HRY
		if t > H1 and M.sin(gl) > 0.2:
			SIM.sparkle(p, gx, gy + 0.5, 2.0 + 2.0 * M.sin(gl), PAL[6], PAL[4], 0.35 * k)
		if t >= H1 and t < H1 + 0.3:
			SIM.sparkle(p, HX, HY + HRY + 0.5, 7.0 * (1.0 - (t - H1) / 0.3), C.WHITE, PAL[5], 0.6)

	func _body(p) -> void:
		if t >= CL1 + 0.6:
			return
		var Ly := _climb_y(t)
		if t < CL1:
			LIB.recolor(p, A, func(c: int, _x: int, y: int) -> int:
				var d := y - Ly
				if d < -0.5:
					return LIB.tone_of(AS, c)
				if d < 0.5:
					return C.WHITE
				if d < 1.5:
					return PAL[6]
				var kk := M.exp(-(d - 1.5) / 4.0) * 0.7
				return C.mix(c, PAL[5], kk) if kk > 0.08 else 0)
			for e in S.out:
				var d: float = e[1] - Ly
				if d < -0.5 or d > 12.0:
					continue
				p.dot(e[0], e[1], C.WHITE if d < 1.0 else (PAL[5] if d < 5.0 else PAL[4]), 1.0 if d < 1.0 else 1.1 - d / 12.0)
			if t > CL0:
				p.glow(0.0, Ly, 26.0, PAL[4], 0.5)
				p.glow(0.0, Ly, 8.0, C.WHITE, 0.3)
				p.glow(0.0, -18.0, 36.0, PAL[5], 0.16 * M.seg(t, CL0, CL1))
			return
		var u := t - CL1
		LIB.recolor(p, A, func(c: int, _x: int, _y: int) -> int:
			if u < 0.06:
				return C.WHITE
			if u < 0.45:
				return C.mix(c, PAL[5], 0.55 * M.pow(1.0 - u / 0.45, 2.0))
			return 0)
		if u < 0.25:
			for e in S.out:
				p.dot(e[0], e[1], C.WHITE if u < 0.08 else PAL[5], 1.0 - u / 0.25)

	func update(dt: float) -> void:
		t += dt
		if t > 0.05 and t < 2.9 and R.chance(0.16):
			var q: float = R.range(-0.9, 0.9)
			var y: float = TOP + R.range(8.0, 24.0)
			var v0: float = R.range(50.0, 90.0)
			var life := M.log(1.0 + (3.0 * (-y - 2.0)) / v0) / 3.0
			ps.spawn(SIM.P.STREAK, q * _half_w(y, t), y, q * 2.0, v0, life, PAL[6] if R.chance(0.5) else PAL[5])
		if t > 0.3 and t < 2.8 and R.chance(0.05):
			var x: float = R.range(-1.0, 1.0) * _half_w(-30.0, t)
			var y: float = -R.range(4.0, 90.0)
			var vx: float = R.range(-3.0, 3.0)
			var vy: float = R.range(-4.0, 6.0)
			var life: float = R.range(0.4, 0.8)
			var col: int = PAL[6] if R.chance(0.5) else C.WHITE
			ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, R.range(0.6, 1.8))
		if not poured and t >= POUR:
			poured = true
			lights.add(0.0, -12.0, 42.0, PAL[5], 0.9, 0.4)
			lights.add(0.0, -6.0, 16.0, C.WHITE, 0.6, 0.1)
			for i in 14:
				var x: float = R.range(-18.0, 18.0)
				var y: float = -R.range(0.0, 6.0)
				var vx: float = R.range(-20.0, 20.0)
				var vy: float = -R.range(10.0, 50.0)
				var life: float = R.range(0.5, 1.1)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, R.range(0.6, 2.2))
			for i in 10:
				var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
				var sp: float = R.range(60.0, 150.0)
				ps.spawn(SIM.P.SPARK, R.range(-3.0, 3.0), -1.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.5))
		if t > CL0 and t < CL1:
			var Ly := int(M.jround(_climb_y(t)))
			for y in [Ly, Ly + 1]:
				if not rows.has(y) or not R.chance(0.35):
					continue
				var xs: Array = rows[y]
				var x: float = R.pick(xs)
				var s := sign(x + 0.5)
				var kind: int = SIM.P.MOTE if R.chance(0.6) else SIM.P.STAR
				var vx: float = s * R.range(8.0, 30.0)
				var vy: float = -R.range(15.0, 45.0)
				var life: float = R.range(0.35, 0.7)
				var col: int = PAL[6] if R.chance(0.5) else PAL[5]
				ps.spawn(kind, x + s, y, vx, vy, life, col, R.range(0.5, 1.1))
		if not flashed and t >= CL1:
			flashed = true
			lights.add(0.0, -24.0, 64.0, PAL[5], 0.7, 0.5)
			lights.add(0.0, -30.0, 28.0, C.WHITE, 0.7, 0.1)
			for i in 18:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(30.0, 110.0)
				var life: float = R.range(0.4, 0.9)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.STAR, M.cos(a) * 6.0, -24.0 + M.sin(a) * 12.0, M.cos(a) * sp, M.sin(a) * sp * 0.7 - 20.0, life, col, R.range(0.6, 2.0))
		if t > H0 - 0.2 and t < H0 + 0.1 and R.chance(0.6):
			var g: float = R.range(0.0, M.TAU)
			var D: float = R.range(14.0, 24.0)
			var x := HX + M.cos(g) * D
			var y := HY + M.sin(g) * D * 0.5
			var tx := HX + M.cos(g + 0.6) * HRX
			var ty := HY + M.sin(g + 0.6) * HRY
			var T2: float = R.range(0.16, 0.24)
			var l := sqrt((tx - x) * (tx - x) + (ty - y) * (ty - y))
			if l == 0.0:
				l = 1.0
			var v := (l * 3.0) / (M.exp(3.0 * T2) - 1.0)
			ps.spawn(SIM.P.STREAK, x, y, ((tx - x) / l) * v, ((ty - y) / l) * v, T2, PAL[6] if R.chance(0.5) else PAL[5])
		if not formed and t >= H1:
			formed = true
			lights.add(HX, HY, 30.0, PAL[6], 0.8, 0.3)
		if t > W0 and t < W0 + 0.35 and R.chance(0.5):
			for side in [-1, 1]:
				var out: Array = _wing(t, side).out
				if out.is_empty():
					continue
				var f: Dictionary = R.pick(out)
				var vx: float = side * R.range(5.0, 25.0)
				var vy: float = -R.range(5.0, 25.0)
				var life: float = R.range(0.3, 0.6)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.STAR, f.x + M.cos(f.ang) * f.len, f.y + M.sin(f.ang) * f.len, vx, vy, life, col, R.range(0.6, 1.6))
		if t > W0 + 0.45 and t < SC:
			for side in [-1, 1]:
				if R.chance(0.045):
					var prim := []
					for f in _wing(t, side).out:
						if f.q.kind == 0:
							prim.append(f)
					if not prim.is_empty():
						var f: Dictionary = R.pick(prim)
						var vy: float = -R.range(2.0, 8.0)
						var life: float = R.range(0.3, 0.6)
						var col: int = C.WHITE if R.chance(0.5) else PAL[6]
						ps.spawn(SIM.P.STAR, f.x + M.cos(f.ang) * (f.len - 2.0), f.y + M.sin(f.ang) * (f.len - 2.0), 0.0, vy, life, col, R.range(1.0, 2.4))
				if R.chance(0.03):
					var out2: Array = _wing(t, side).out
					if not out2.is_empty():
						var f: Dictionary = R.pick(out2)
						ps.spawn(SIM.P.EMBER, f.x + M.cos(f.ang) * f.len * 0.7, f.y + M.sin(f.ang) * f.len * 0.7, R.range(-8.0, 8.0), -R.range(8.0, 25.0), R.range(0.6, 1.1), PAL[5])
		if not beaten and t >= B2 - 0.03:
			beaten = true
			for side in [-1, 1]:
				lights.add(side * 30.0, -34.0, 46.0, PAL[5], 0.6, 0.4)
				for i in 7:
					var x: float = side * R.range(8.0, 22.0)
					var y: float = -R.range(1.0, 4.0)
					var vx: float = side * R.range(90.0, 160.0)
					var vy: float = -R.range(0.0, 8.0)
					var life: float = R.range(0.25, 0.45)
					var col: int = PAL[6] if R.chance(0.5) else PAL[5]
					ps.spawn(SIM.P.MOTE, x, y, vx, vy, life, col, R.range(0.6, 1.0))
				var out: Array = _wing(t, side).out
				for f in out:
					if f.q.kind == 0:
						var tx: float = f.x + M.cos(f.ang) * f.len
						var ty: float = f.y + M.sin(f.ang) * f.len
						ps.spawn(SIM.P.SPARK, tx, ty, side * R.range(30.0, 90.0), R.range(60.0, 160.0), R.range(0.3, 0.6))
				for i in 3:
					var sec := []
					for f in out:
						if f.q.kind == 1:
							sec.append(f)
					if sec.is_empty():
						continue
					var f: Dictionary = R.pick(sec)
					var vx: float = side * R.range(20.0, 70.0)
					var vy: float = R.range(10.0, 50.0)
					var aa: float = f.ang
					var ln: float = R.range(9.0, 12.0)
					var wid: float = R.range(2.2, 2.8)
					var life: float = R.range(1.2, 1.6)
					loose.add({ x = f.x + M.cos(f.ang) * f.len * 0.6, y = f.y + M.sin(f.ang) * f.len * 0.6, vx = vx, vy = vy, a = aa, len = ln, wid = wid, life = life, side = side })
		for side in [-1, 1]:
			var si := 0 if side > 0 else 1
			for q in quills:
				if q.gone[si] or t < q.off[si]:
					continue
				q.gone[si] = true
				var f: Dictionary = {}
				for w in _wing(q.off[si] - 0.001, side).out:
					if is_same(w.q, q):
						f = w
						break
				if f.is_empty():
					continue
				var ca := M.cos(f.ang)
				var sa := M.sin(f.ang)
				var n := 0 if q.kind == 2 else 1
				for j in n:
					var x: float = f.x + ca * f.len * 0.55
					var y: float = f.y + sa * f.len * 0.55
					var ox: float = x - side * 4.0
					var oy: float = y + 20.0
					var l: float = sqrt(ox * ox + oy * oy)
					if l == 0.0:
						l = 1.0
					var sp: float = R.range(60.0, 150.0)
					var vx: float = (ox / l) * sp + R.range(-15.0, 15.0)
					var vy: float = (oy / l) * sp * 0.5 - R.range(20.0, 50.0)
					var aa: float = f.ang + R.range(-0.4, 0.4)
					var ln: float = R.range(9.0, 12.0)
					var wid: float = R.range(2.2, 2.8)
					var life: float = R.range(1.0, 1.45)
					loose.add({ x = x, y = y, vx = vx, vy = vy, a = aa, len = ln, wid = wid, life = life, side = side, back = R.chance(0.35) })
				for j in 2:
					var ex: float = f.x + ca * f.len * R.range(0.3, 1.0)
					var ey: float = f.y + sa * f.len * R.range(0.3, 1.0)
					ps.spawn(SIM.P.EMBER, ex, ey, R.range(-15.0, 15.0), -R.range(10.0, 40.0), R.range(0.6, 1.1), PAL[5])
				if R.chance(0.6):
					ps.spawn(SIM.P.STAR, f.x + ca * f.len, f.y + sa * f.len, 0.0, -R.range(5.0, 15.0), R.range(0.3, 0.6), C.WHITE, R.range(1.0, 2.0))
		if t > 3.35 and t < 3.75 and R.chance(0.4):
			var g: float = R.range(0.0, M.TAU)
			ps.spawn(SIM.P.EMBER, HX + M.cos(g) * HRX, HY + M.sin(g) * HRY, R.range(-6.0, 6.0), -R.range(10.0, 25.0), R.range(0.5, 0.9), PAL[5])
		ps.update(dt)
		lights.update(dt)
		loose.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		_shaft(p)
		_pool(p, true)
		if t > POUR and t < POUR + 0.4:
			var u := M.seg(t, POUR, POUR + 0.4)
			SIM.band(p, 0.0, 0.0, 4.0 + 32.0 * M.ease("outCubic", u), 0.18, 2.5 * (1.0 - u) + 0.5, 1.1 - u, PAL.slice(3), func(g: float) -> bool: return M.sin(g) < 0.0, t < POUR + 0.06)
		for side in [-1, 1]:
			_draw_wing(p, side)
		loose.draw(p, WING, "back")
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		_pool(p, false)
		if t > POUR and t < POUR + 0.4:
			var u := M.seg(t, POUR, POUR + 0.4)
			SIM.band(p, 0.0, 0.0, 4.0 + 32.0 * M.ease("outCubic", u), 0.18, 2.5 * (1.0 - u) + 0.5, 1.1 - u, PAL.slice(3), func(g: float) -> bool: return M.sin(g) >= 0.0, t < POUR + 0.06)
		_body(p)
		if t > B2 - 0.03 and t < B2 + 0.45:
			var u := M.seg(t, B2 - 0.03, B2 + 0.45)
			var fx := 10.0 + 70.0 * M.ease("outCubic", u)
			for s in [-1, 1]:
				for d in 12:
					p.dot(s * (fx - d), 0.0, C.WHITE if d < 2 else (PAL[6] if d < 5 else PAL[4]), (1.0 - u) * (1.0 - d / 12.0) * 1.3)
		var wk := M.smooth(W0, W0 + 0.2, t) * (1.0 - M.smooth(SC, SC + 0.3, t))
		if wk > 0.0:
			for e in S.out:
				if e[1] < -8:
					p.light(e[0], e[1], PAL[5], 0.55 * wk)
			p.glow(0.0, -34.0, 76.0, PAL[4], 0.14 * wk)
		_halo(p)
		if t >= CL1 and t < CL1 + 0.22:
			SIM.flare(p, 0.0, S.top - 1.0, 22.0 * (1.0 - (t - CL1) / 0.22), 1.0 - (t - CL1) / 0.22, PAL.slice(3))
		loose.draw(p, WING, "front")
		ps.draw(p, "front")
		lights.draw(p)
