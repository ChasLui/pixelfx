const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Warp in",
	desc = "A beam slams down, rings run down it and a scanline paints the hero in from head to toe, white-hot pixels cooling to their own colors; the beam pinches shut in sparks.",
	tags = ["scifi", "teleport", "warp", "beam", "spawn", "arrive", "one-shot"],
	size = Vector2i(192, 168),
	origin = Vector2i(96, 128),
	duration = 3.0,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#0b1030", "#152a63", "#1d4f9e", "#2582d2", "#36b9ee", "#8ae8ff", "#d4fbff", "#ffffff"], width = 15, seed = 3 },
}

const IN_POSE := { crouch = 7, lean = 3, fx = 9, fy = -12, bx = 12, by = -12, ffx = 8, fbx = -6 }

const ACT := {
	onBody = true,
	follow = 0,
	poses = [
		[0.0, IN_POSE],
		[1.82, IN_POSE],
		[2.05, { crouch = 3, fx = 8, fy = -19, bx = 8, by = -18, ffx = 4, fbx = -3 }],
		[2.5, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[3.0, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
}

const SLAM := 0.34
const OPEN := 0.52
const SCAN0 := 0.62
const SCAN1 := 1.4
const COOL := 0.42
const DONE := 1.82
const CLOSE := 1.9
const SNAP := 2.16
const TOP := -128.0

static func actor_alpha(t: float, _o: Dictionary) -> float:
	return 1.0 if t >= DONE else 0.0

static func scan_y(t: float, y0: float) -> float:
	return M.lerp(y0 - 2.0, 1.0, M.ease("inOutSine", M.clamp((t - SCAN0) / (SCAN1 - SCAN0))))

static func scan_t(y: float, y0: float) -> float:
	return SCAN0 + ((SCAN1 - SCAN0) * M.acos(1.0 - 2.0 * M.clamp((y + 0.5 - (y0 - 2.0)) / (3.0 - y0)))) / PI

static func width_at(t: float, W: float) -> float:
	if t < SLAM:
		return 0.0
	if t < CLOSE:
		return W * (1.0 + 0.45 * M.exp(-(t - SLAM) * 14.0) + 0.03 * M.sin(t * 31.0))
	return M.lerp(W, 0.7, M.ease("outCubic", M.clamp((t - CLOSE) / (SNAP - CLOSE))))

static func on_mask(A: Dictionary, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < A.w and y < A.h and A.mask.data[y * A.w + x] != 0

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/scifi/warp-in.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

	var PAL: Array
	var _pal_p: PackedInt32Array
	var _body_i := PackedInt32Array()
	var _body_f := PackedFloat64Array()
	var W: float
	var A: Dictionary
	var SEED
	var R
	var ps
	var lights
	var body: Array = []
	var rows: Dictionary = {}
	var rings: Array = []
	var t := 0.0
	var slammed := false
	var snapped := false
	var next_ring := SELF.SLAM + 0.08
	var last_row: int = -131

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		_pal_p = PackedInt32Array(PAL)
		W = o.width
		A = o.actor
		SEED = o.seed
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[3]], haze = PAL[5] })
		lights = SIM.Lights.new()
		last_row = A.y - 3
		for my in A.h:
			for mx in A.w:
				var i: int = my * A.w + mx
				if A.mask.data[i] == 0:
					continue
				var x: int = A.x + mx
				var y: int = A.y + my
				var edge: bool = not SELF.on_mask(A, mx - 1, my) or not SELF.on_mask(A, mx + 1, my) or not SELF.on_mask(A, mx, my - 1) or not SELF.on_mask(A, mx, my + 1)
				var c0: int = A.pixels[i]
				body.append({ x = x, y = y, c = (c0 if c0 != 0 else PAL[2]), edge = edge, ts = SELF.scan_t(y, A.y), j = RNG.rand(o.seed, mx, my) })
				var r = rows.get(y)
				if r == null:
					rows[y] = [x, x]
				else:
					rows[y] = [mini(r[0], x), maxi(r[1], x)]
		var nb := body.size()
		_body_i.resize(maxi(1, nb) * 4)
		_body_f.resize(maxi(1, nb) * 2)
		for bi in nb:
			var b: Dictionary = body[bi]
			_body_i[bi * 4] = int(b.x)
			_body_i[bi * 4 + 1] = int(b.y)
			_body_i[bi * 4 + 2] = int(b.c)
			_body_i[bi * 4 + 3] = 1 if b.edge else 0
			_body_f[bi * 2] = float(b.ts)
			_body_f[bi * 2 + 1] = float(b.j)

	func _column(p) -> void:
		var w: float = SELF.width_at(t, W)
		if w <= 0.05 or t > SELF.SNAP + 0.14:
			return
		var bottom := 0.0
		if t - SELF.SLAM < 0.06:
			bottom = M.lerp(SELF.TOP, 0.0, M.ease("inCubic", M.clamp((t - SELF.SLAM) / 0.06) * 0.5 + 0.5))
		elif t > SELF.SNAP:
			bottom = M.lerp(0.0, SELF.TOP, M.ease("outExpo", (t - SELF.SNAP) / 0.14))
		var hero: bool = t - SELF.SLAM < 0.07
		var hollow: float = 0.78 * M.smooth(SELF.OPEN - 0.16, SELF.OPEN, t)
		var thin: float = 1.0 - M.clamp((w - 1.5) / (W - 1.5))
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			var sp: int = p._get_nat().khss_scifi_warp_in(p.C, p.L, p._lx0, p._lx1, _pal_p, _body_i, _body_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 1 if hero else 0, int(SEED)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, w, bottom, hollow, thin, t, SELF.TOP]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
		var x_min := int(floor(-w * 1.35))
		var x_max := int(ceil(w * 1.35))
		var inv_w := 1.0 / w
		var st0: float = (RNG.rand(SEED, 0) - 0.5) * 1.3 + 0.06 * sin(t * 1.5)
		var st1: float = (RNG.rand(SEED, 1) - 0.5) * 1.3 + 0.06 * sin(t * 2.5 + 2.0)
		var st2: float = (RNG.rand(SEED, 2) - 0.5) * 1.3 + 0.06 * sin(t * 3.5 + 4.0)
		var st3: float = (RNG.rand(SEED, 3) - 0.5) * 1.3 + 0.06 * sin(t * 4.5 + 6.0)
		var st4: float = (RNG.rand(SEED, 4) - 0.5) * 1.3 + 0.06 * sin(t * 5.5 + 8.0)
		var p4: int = PAL[4]
		var p5: int = PAL[5]
		var p6: int = PAL[6]
		var p7: int = PAL[7]
		var white: int = C.WHITE
		var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
		var cbuf: PackedInt32Array = p.C
		var pw: int = p.w
		var ph_h: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var fd: float = p.fade
		var bayer: PackedFloat64Array = p.BAYER
		var y := int(floor(SELF.TOP))
		while y < bottom:
			var pulse: bool = fmod(fmod((y - SELF.TOP) * 0.028 - t * 2.6, 1.0) + 1.0, 1.0) < 0.09
			var x := x_min
			if direct and not hero and w >= 2.4:
				var sy: int = int(floor(pty + float(y) + 0.5))
				var ry: int = sy - poy
				if ry >= 0 and ry < ph_h:
					var row: int = ry * pw
					var by_m: int = (sy & 3) << 2
					var pulse_i := 1 if pulse else 0
					var pulse_a := 0.25 if pulse else 0.0
					while x <= x_max:
						var u_x: float = (x + 0.5) * inv_w
						var q: float = absf(u_x)
						if q <= 1.35:
							var sx: int = int(floor(ptx + (float(x) + 0.5) * pfx))
							var rx: int = sx - pox
							if rx >= 0 and rx < pw:
								var strand: bool = absf(u_x - st0) < 0.05 or absf(u_x - st1) < 0.05 or absf(u_x - st2) < 0.05 or absf(u_x - st3) < 0.05 or absf(u_x - st4) < 0.05
								if q < hollow:
									var bc: int = p6 if (strand or pulse) else p5
									var ba: float = clampf(0.12 + 0.3 * q * q + (0.3 if strand else 0.0) + pulse_a + 0.7 * thin, 0.0, 1.0) * fd
									if ba > 0.004:
										var idx: int = row + rx
										var dd: int = cbuf[idx]
										if dd == 0:
											cbuf[idx] = ((int(ba * 255.0) & 255) << 24) | (bc & 0xFFFFFF)
										else:
											var da: float = float((dd >> 24) & 255) / 255.0
											var oa: float = ba + da * (1.0 - ba)
											var kb: float = ba / oa
											var ik: float = 1.0 - kb
											var cr: int = int(float((bc >> 16) & 255) * kb + float((dd >> 16) & 255) * ik) & 255
											var cg: int = int(float((bc >> 8) & 255) * kb + float((dd >> 8) & 255) * ik) & 255
											var cb: int = int(float(bc & 255) * kb + float(dd & 255) * ik) & 255
											cbuf[idx] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
								elif q < 0.78:
									if fd >= 1.0 or fd > bayer[by_m | (sx & 3)]:
										var lvl: int = maxi(0, (0 if q < 0.22 else (1 if q < 0.45 else 2)) - pulse_i - (1 if strand else 0))
										cbuf[row + rx] = white if lvl == 0 else PAL[7 - lvl]
								elif q < 0.96:
									if fd >= 1.0 or fd > bayer[by_m | (sx & 3)]:
										cbuf[row + rx] = white if (q > 0.86 and q < 0.93) else p6
								else:
									var al: float = ((1.35 - q) / 0.39) * fd
									if al >= 1.0 or al > bayer[by_m | (sx & 3)]:
										cbuf[row + rx] = p5 if q < 1.1 else p4
						x += 1
			else:
				while x <= x_max:
					var u_x: float = (x + 0.5) * inv_w
					var q: float = absf(u_x)
					if q > 1.35:
						x += 1
						continue
					if hero:
						p.dot(x, y, white if q < 0.55 else (p6 if q < 0.8 else (p5 if q < 1.0 else p4)), 1.0 if q < 1.0 else (1.35 - q) / 0.35)
						x += 1
						continue
					if w < 2.4:
						p.dot(x, y, white if q < 0.7 else p6, 1.0 if q < 1.0 else (1.35 - q) / 0.35)
						x += 1
						continue
					var strand: bool = absf(u_x - st0) < 0.05 or absf(u_x - st1) < 0.05 or absf(u_x - st2) < 0.05 or absf(u_x - st3) < 0.05 or absf(u_x - st4) < 0.05
					if q < hollow:
						p.blend(x + 0.5, y + 0.5, p6 if strand or pulse else p5, clampf(0.12 + 0.3 * q * q + (0.3 if strand else 0.0) + (0.25 if pulse else 0.0) + 0.7 * thin, 0.0, 1.0))
					elif q < 0.78:
						var lvl: int = maxi(0, (0 if q < 0.22 else (1 if q < 0.45 else 2)) - (1 if pulse else 0) - (1 if strand else 0))
						p.px(x, y, white if lvl == 0 else PAL[7 - lvl])
					elif q < 0.96:
						p.px(x, y, white if q > 0.86 and q < 0.93 else p6)
					else:
						p.dot(x, y, p5 if q < 1.1 else p4, (1.35 - q) / 0.39)
					x += 1
			if (y & 7) == 0:
				var r: float = minf(w + 8.0, y - SELF.TOP + 2.0)
				if hollow < 0.4:
					p.glow(0, y, minf(w * 2.6 + 6.0, y - SELF.TOP + 2.0), p4, 0.55 if hero else 0.32)
				else:
					for s in [-1, 1]:
						p.glow(s * (w + 3.0), y, r, p4, 0.24)
			y += 1

	func _ring(p, near: bool) -> void:
		var w: float = SELF.width_at(t, W)
		for r in rings:
			var k: float = (t - r.t0) / 0.5
			if k < 0.0 or k >= 1.0:
				continue
			var y: float = M.lerp(SELF.TOP + 6.0, -1.0, M.ease("inQuad", k))
			var rx: float = w * 1.18 + 1.0
			var c: int = C.WHITE if k < 0.25 else PAL[6]
			SIM.band(p, 0, y, rx, 2.6 / rx, 1.5, 1.0, [PAL[3], PAL[5], c, C.WHITE], func(g: float) -> bool: return (M.sin(g) >= 0.0) == near)
			if near:
				p.glow(0, y, rx + 6.0, PAL[5], 0.25)

	func _floor(p, near: bool) -> void:
		var on: float = (M.smooth(0.0, SELF.SLAM, t) * 0.5) if t < SELF.SLAM else (1.0 - M.smooth(SELF.SNAP, SELF.SNAP + 0.5, t))
		if not near and on > 0.01:
			var rx: float = W * 1.9 + (0.0 if t < SELF.SLAM else 2.0 * M.sin(t * 6.0))
			var ry := 4.0
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				p._get_nat().khss_scifi_warp_in(p.C, p.L, p._lx0, p._lx1, _pal_p, _body_i, _body_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, rx, ry, on]))
			else:
				for y in range(-4, 5):
					for x in range(int(floor(-rx)), int(ceil(rx)) + 1):
						var d: float = sqrt(M.pow((x + 0.5) / rx, 2.0) + M.pow((y + 0.5) / ry, 2.0))
						if d > 1.0:
							continue
						p.dot(x, y, PAL[7] if d < 0.35 else (PAL[6] if d < 0.6 else (PAL[5] if d < 0.85 else PAL[4])), on * M.clamp((1.05 - d) * 2.4))
			for x in [-rx * 0.6, 0.0, rx * 0.6]:
				p.glow(x, -1, rx * 1.3, PAL[4], 0.3 * on)
		var keep := func(g: float) -> bool: return (M.sin(g) >= 0.0) == near
		for r in rings:
			var k: float = (t - r.t0 - 0.5) / 0.35
			if k >= 0.0 and k < 1.0:
				SIM.band(p, 0, 0, W * (1.2 + 1.3 * M.ease("outCubic", k)), 0.16, 1.5, 1.0 - k, [PAL[3], PAL[4], PAL[5], PAL[6]], keep)
		for dl in [[0.0, 1.0], [0.08, 0.65]]:
			var k2: float = (t - SELF.SLAM - dl[0]) / 0.55
			if k2 >= 0.0 and k2 < 1.0:
				SIM.band(p, 0, 0.5, 92.0 * dl[1] * M.ease("outCubic", k2), 0.16, maxf(1.0, 5.0 * (1.0 - k2)), 1.15 - k2, [PAL[3], PAL[5], PAL[6], C.WHITE], keep, k2 < 0.25)
		var ks: float = (t - SELF.SNAP) / 0.45
		if ks >= 0.0 and ks < 1.0:
			SIM.band(p, 0, 0, 10.0 + 26.0 * M.ease("outCubic", ks), 0.16, 2.0 * (1.0 - ks) + 0.5, 1.1 - ks, [PAL[4], PAL[5], PAL[6], C.WHITE], keep, ks < 0.3)

	func _hero(p) -> void:
		if t >= SELF.DONE or t < SELF.SCAN0 - 0.2:
			return
		if not body.is_empty() and not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			var sp: int = p._get_nat().khss_scifi_warp_in(p.C, p.L, p._lx0, p._lx1, _pal_p, _body_i, _body_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, body.size()]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, SELF.COOL, SELF.SCAN0]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
		var blink := int(floor(t * 24.0))
		for b in body:
			var a: float = t - b.ts
			if a < 0.0:
				if b.edge and RNG.rand(b.x, b.y, blink) < 0.6:
					p.dot(b.x, b.y, PAL[1], 0.8 * M.smooth(SELF.SCAN0 - 0.25, SELF.SCAN0 - 0.05, t))
				continue
			var k: float = a / SELF.COOL
			var dx := 0
			if a < 0.06 and b.j < 0.3:
				dx = -1 if b.j < 0.15 else 1
			p.px(b.x + dx, b.y, C.WHITE if k < 0.18 else (C.mix(b.c, PAL[6], 0.72) if k < 0.45 else (C.mix(b.c, PAL[5], 0.38) if k < 0.75 else b.c)))
			if k < 0.5:
				p.light(b.x + dx, b.y, PAL[5], 0.22 * (1.0 - k / 0.5))

	func _scanline(p) -> void:
		if t < SELF.SCAN0 or t > SELF.SCAN1:
			return
		var y := int(floor(SELF.scan_y(t, A.y)))
		var w: float = SELF.width_at(t, W) * 1.5
		var r = rows.get(y)
		for x in range(int(floor(-w)), int(ceil(w)) + 1):
			var inside: bool = r != null and x >= r[0] and x <= r[1]
			p.dot(x, y, C.WHITE if inside else PAL[6], 1.0 if inside else 1.0 - absf(x + 0.5) / (w + 1.0))
		p.glow_line(-w, y, w, y, 5, PAL[5], 0.5)
		if r != null:
			for x in [r[0], r[1]]:
				SIM.sparkle(p, x + 0.5, y, 2, PAL[6], PAL[5], 0.3)

	func update(dt: float) -> void:
		t += dt
		if t < SELF.SLAM - 0.04:
			if R.chance(0.8):
				var a: float = R.range(-PI * 0.95, -PI * 0.05)
				var dist: float = R.range(30, 64)
				var T: float = R.range(0.18, 0.28)
				var v: float = (dist * 3.0) / (M.exp(3.0 * T) - 1.0)
				var x: float = M.cos(a) * dist
				var y: float = M.sin(a) * dist * 0.8 - 2.0
				var l: float = sqrt(x * x + (y + 2.0) * (y + 2.0))
				if l == 0.0:
					l = 1.0
				ps.spawn(SIM.P.STREAK, x, y, (-x / l) * v, (-(y + 2.0) / l) * v, T, PAL[6] if R.chance(0.5) else PAL[5])
			if R.chance(0.12):
				var s: int = R.sign_r()
				ps.spawn(SIM.P.VAPOUR, s * R.range(30, 56), -R.range(0, 2), -s * R.range(40, 70), -R.range(0, 4), R.range(0.3, 0.45), PAL[5], R.range(2, 3))
		if t >= SELF.SLAM and not slammed:
			slammed = true
			lights.add(0, -40, 120, PAL[4], 1.0, 0.55)
			lights.add(0, -10, 44, C.WHITE, 0.9, 0.14)
			for i in 34:
				var a: float = -PI / 2.0 + R.sign_r() * R.range(0.35, 1.45)
				var sp: float = R.range(110, 270)
				ps.spawn(SIM.P.SPARK, R.range(-W, W) * 0.6, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.75))
			for i in 18:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.VAPOUR, s * R.range(4, 18), -R.range(0, 4), s * R.range(40, 150), -R.range(2, 18), R.range(0.5, 0.95), PAL[6] if R.chance(0.6) else PAL[5], R.range(3, 6))
			for i in 10:
				ps.spawn(SIM.P.STAR, R.range(-W, W) * 1.3, -R.range(2, 40), R.range(-20, 20), -R.range(10, 40), R.range(0.4, 0.8), C.WHITE if R.chance(0.5) else PAL[6], R.range(1, 2.2))
		if slammed and t < SELF.CLOSE:
			if t >= next_ring:
				rings.append({ t0 = next_ring })
				next_ring += 0.17
			var w: float = SELF.width_at(t, W)
			if R.chance(0.5):
				ps.spawn(SIM.P.STREAK, R.range(-0.8, 0.8) * w, SELF.TOP + R.range(9, 36), 0.0, R.range(60, 110), R.range(0.3, 0.45), C.WHITE if R.chance(0.5) else PAL[6])
			if R.chance(0.18):
				ps.spawn(SIM.P.STAR, R.sign_r() * w * R.range(0.8, 1.3), -R.range(4, 70), 0.0, -R.range(5, 20), R.range(0.3, 0.6), PAL[6], R.range(0.6, 1.8))
			if R.chance(0.1):
				var s2: int = R.sign_r()
				ps.spawn(SIM.P.VAPOUR, s2 * R.range(8, 16), -R.range(0, 3), s2 * R.range(20, 50), -R.range(2, 8), R.range(0.5, 0.8), PAL[5], R.range(2.5, 4))
		if t > SELF.SCAN0 and t < SELF.SCAN1:
			var y := int(floor(SELF.scan_y(t, A.y)))
			if y != last_row:
				last_row = y
				var r = rows.get(y)
				if r != null and R.chance(0.7):
					for xs in [[r[0], -1], [r[1] + 1, 1]]:
						if R.chance(0.6):
							ps.spawn(SIM.P.MOTE, xs[0], y, xs[1] * R.range(40, 90), R.range(-20, 10), R.range(0.15, 0.3), C.WHITE if R.chance(0.5) else PAL[6], 0.6)
		if t >= SELF.DONE and t - dt < SELF.DONE:
			for i in 6:
				var b: Dictionary = body[int(floor(R.next() * body.size()))]
				ps.spawn(SIM.P.STAR, b.x + 0.5, b.y + 0.5, R.range(-6, 6), -R.range(6, 20), R.range(0.4, 0.8), C.WHITE if R.chance(0.5) else PAL[6], R.range(1, 2))
		if t >= SELF.SNAP and not snapped:
			snapped = true
			lights.add(0, -1, 32, PAL[4], 0.5, 0.25)
			lights.add(0, -1, 10, C.WHITE, 0.5, 0.08)
			for i in 22:
				var a: float = -PI / 2.0 + R.range(-1.4, 1.4)
				var sp: float = R.range(90, 260)
				ps.spawn(SIM.P.SPARK, R.range(-2, 2), -1, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.6))
			for i in 12:
				ps.spawn(SIM.P.STAR, R.range(-16, 16), -R.range(0, 46), R.range(-10, 10), -R.range(8, 26), R.range(0.5, 0.9), C.WHITE if R.chance(0.5) else PAL[6], R.range(0.6, 1.8))
			for i in 18:
				ps.spawn(SIM.P.STAR if R.chance(0.6) else SIM.P.MOTE, R.range(-6, 6), -R.range(10, 100), R.range(-6, 6), -R.range(14, 40), R.range(0.5, 0.75), C.WHITE if R.chance(0.4) else (PAL[6] if R.chance(0.5) else PAL[5]), R.range(0.5, 1.4), R.range(0, 0.25))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o: Dictionary) -> void:
		_floor(p, false)
		_ring(p, false)
		_column(p)
		if t < SELF.SLAM:
			var a: float = M.smooth(0.0, SELF.SLAM * 0.8, t) * 0.8
			var head: float = M.lerp(SELF.TOP, 0.0, M.ease("outCubic", M.clamp(t / (SELF.SLAM * 0.6))))
			var y := int(SELF.TOP)
			while y < head:
				p.dot(0, y, PAL[6] if (y & 1) == 0 else PAL[5], a * (0.35 + 0.65 * ((y - SELF.TOP) / -SELF.TOP)))
				y += 1
			p.glow(0, head, 10, PAL[5], 0.5 * a)
			var rx: float = M.lerp(34.0, 12.0, M.ease("outCubic", t / SELF.SLAM))
			var k: float = M.smooth(0.0, 0.15, t)
			for i in 48:
				var g := (i / 48.0) * M.TAU + t * 3.0
				if int(floor(i / 4.0)) % 2 != 0:
					continue
				p.dot(M.cos(g) * rx, M.sin(g) * rx * 0.16, C.WHITE if i % 4 == 0 else PAL[5], k)
		ps.draw(p, "back")

	func draw(p, _t: float, _o: Dictionary) -> void:
		_hero(p)
		_scanline(p)
		_ring(p, true)
		_floor(p, true)
		if t >= SELF.DONE and t < SELF.DONE + 0.3:
			p.outline(A.mask, A.x, A.y, PAL[6], 1.0 - (t - SELF.DONE) / 0.3)
		if t > SELF.SLAM and t < SELF.SLAM + 0.16:
			SIM.sparkle(p, 0, -2, 12.0 * (1.0 - (t - SELF.SLAM) / 0.16), PAL[6], PAL[5], 0.6)
		ps.draw(p, "front")
		lights.draw(p)
