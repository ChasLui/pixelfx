extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Heal",
	desc = "Petals of light bloom under the feet, a hoop of light rises up the body restoring its colour and leaving sparkles, and motes spiral up and pop into tiny hearts.",
	tags = ["holy", "heal", "restore", "buff", "petals", "hearts", "character", "one-shot"],
	size = Vector2i(80, 104),
	origin = Vector2i(40, 92),
	duration = 1.9,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#3d2027", "#7d3f35", "#c97a4a", "#f2b46a", "#ffd994", "#fff0cf", "#fffaf2", "#ffffff"], seed = 2 },
}

const ACT := {
	onBody = true,
	poses = [
		[-0.3, { turn = 0.8, crouch = 5, lean = 3, hy = 1, fx = 1, fy = -21, bx = 7, by = -15, ffx = 4, fbx = -3 }],
		[0.16, { turn = 0.8, crouch = 6, lean = 3, hy = 1, fx = 1, fy = -21, bx = 7, by = -15, ffx = 4, fbx = -3 }],
		[0.5, { turn = 0.8, crouch = 3, lean = 1, hy = 0, fx = 1, fy = -21, bx = 7, by = -15, ffx = 4, fbx = -3 }],
		[0.78, { turn = 1.15, crouch = -1, fx = -13, fy = -36, bx = 14, by = -36, hy = -1, ffx = -3, fbx = 4 }],
		[1.2, { turn = 1.15, crouch = 0, fx = -13, fy = -30, bx = 14, by = -30, hy = 0, ffx = -3, fbx = 4 }],
		[1.9, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
}

const SY := 0.3
const NP := 8
const PR := 16.0
const LIFT0 := 0.16
const LIFT1 := 0.74
const TOPY := -43.0
const HEART := [".#.#.", "#####", ".###.", "..#.."]

static func heart(p, x: float, y: float, PAL: Array, a: float) -> void:
	var X := int(M.jround(x)) - 2
	var Y := int(M.jround(y)) - 2
	var at := func(i: int, j: int) -> bool:
		return j >= 0 and j < 4 and i >= 0 and i < 5 and HEART[j][i] == "#"
	for j in range(-1, 5):
		for i in range(-1, 6):
			if at.call(i, j):
				p.dot(X + i, Y + j, C.WHITE if (i == 1 and j == 1) else (PAL[5] if j >= 2 else PAL[6]), a)
			elif at.call(i - 1, j) or at.call(i + 1, j) or at.call(i, j - 1) or at.call(i, j + 1):
				p.dot(X + i, Y + j, PAL[3], a * 0.9)
	p.glow(x, y, 6.0, PAL[5], 0.4 * a)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/holy/heal.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

	var PAL: Array
	var _pal_p: PackedInt32Array
	var A: Dictionary
	var S: Dictionary
	var R
	var ps
	var lights
	var rows := {}
	var petals := []
	var motes := []
	var t := 0.0
	var burst := false
	var last_row := 1

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		_pal_p = PackedInt32Array(PAL)
		A = o.actor
		S = LIB.shape_of(A)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]] })
		lights = SIM.Lights.new()
		for e in S.edge:
			var y: int = e[1]
			if not rows.has(y):
				rows[y] = []
			rows[y].append(e[0])
		for k in NP:
			var a: float = (float(k) / NP) * M.TAU + 0.2
			var t0: float = 0.02 + ((k * 3) % NP) * 0.035
			petals.append({ a = a, t0 = t0, w = R.range(4.2, 5.2) })
		for k in NP:
			var v: float = R.range(46.0, 58.0)
			var life: float = R.range(0.75, 0.95)
			motes.append({ t0 = 0.2 + k * 0.05, th0 = petals[k].a, r0 = PR * 0.9, y0 = -1.0, w = 4.2 * (1.0 if k % 2 else -1.0), v = v, life = life, kind = k % 2 })
		for k in 8:
			var t0: float = LIFT1 + R.range(0.0, 0.06)
			var r0: float = R.range(12.0, 18.0)
			var y0: float = TOPY + R.range(-2.0, 4.0)
			var v: float = R.range(14.0, 34.0)
			var life: float = R.range(0.35, 0.6)
			motes.append({ t0 = t0, th0 = (float(k) / 8.0) * M.TAU, r0 = r0, y0 = y0, w = 3.6 * (1.0 if k % 2 else -1.0), v = v, life = life, kind = (k + 1) % 2 })

	func _hoop_y(tt: float) -> float:
		return M.lerp(0.0, TOPY, M.ease("inOutSine", M.seg(tt, LIFT0, LIFT1)))

	func _hoop_r(tt: float) -> float:
		return M.lerp(PR, 12.0, M.seg(tt, LIFT0, LIFT1))

	func _bloom(k: int, tt: float) -> float:
		var pe: Dictionary = petals[k]
		return M.ease("outBack", M.seg(tt, pe.t0, pe.t0 + 0.3), 1.8) * (1.0 - M.ease("inBack", M.seg(tt, 1.25 + k * 0.02, 1.6 + k * 0.02), 1.4))

	func _petal(p, k: int, back: bool) -> void:
		var pe: Dictionary = petals[k]
		var g: float = pe.a + t * 0.4
		var near := M.sin(g) >= 0.0
		var b := _bloom(k, t)
		if near == back or b <= 0.02:
			return
		var ca := M.cos(g)
		var sa := M.sin(g)
		var rb := 6.0
		var rt: float = rb + 9.0 * minf(1.2, b)
		var h: float = (7.0 if k % 2 else 9.0) * b
		var bx := ca * rb
		var by := sa * rb * SY
		var tx := ca * rt
		var ty := sa * rt * SY - h
		var L := sqrt((tx - bx) * (tx - bx) + (ty - by) * (ty - by))
		if L < 1.5:
			return
		var ux := (tx - bx) / L
		var uy := (ty - by) / L
		var W: float = pe.w * minf(1.0, b) * (0.35 + 0.65 * absf(sa))
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			p._get_nat().khss_holy_heal(p.C, _pal_p, PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 1 if back else 0, 0, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, bx, by, tx, ty, L, ux, uy, W]))
		else:
			var pad := W + 1.0
			p.each(minf(bx, tx) - pad, minf(by, ty) - pad, maxf(bx, tx) + pad, maxf(by, ty) + pad, func(x: float, y: float, sx: int, sy: int) -> void:
				var dx := x - bx
				var dy := y - by
				var u := (dx * ux + dy * uy) / L
				if u < 0.0 or u > 1.0:
					return
				var hw := W * M.pow(M.sin(PI * M.pow(u, 0.6)), 0.7) + 0.2
				var v := absf(-dx * uy + dy * ux) / hw
				if v > 1.0:
					return
				if u > 0.9:
					p.put(sx, sy, C.WHITE, 1.0)
					return
				if v > 0.7:
					p.put(sx, sy, PAL[3] if u < 0.3 else (PAL[5] if u < 0.7 else PAL[6]), 1.0)
					return
				if v < 0.2 and u > 0.15 and u < 0.85:
					p.put(sx, sy, PAL[5] if u < 0.55 else PAL[6], 0.75 if back else 0.85)
					return
				p.blend_px(sx, sy, PAL[3] if u < 0.45 else PAL[4], 0.6 if back else 0.45))
		p.glow(tx, ty, 5.0, PAL[5], 0.35 * minf(1.0, b))

	func _hoop(p, back: bool) -> void:
		if t < LIFT0 or t > LIFT1 + 0.12:
			return
		var y := _hoop_y(t)
		var r: float = _hoop_r(t) * (1.0 - (t - LIFT1) / 0.12 if t > LIFT1 else 1.0)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
			var nat = p._get_nat()
			nat.khss_holy_heal(p.C, _pal_p, PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, 1 if back else 0, int(C.WHITE), int(PAL[6]), 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, y, r, r * SY, 0.8 if back else 1.0, 0.5]))
			if not back:
				nat.khss_holy_heal(p.C, _pal_p, PackedInt32Array([0]), PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, 0, int(PAL[4]), int(PAL[4]), 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, y + 1.0, r - 0.5, r * SY, 1.0, 2.0]))
				for i in range(-2, 3):
					p.glow(i * r * 0.45, y, 8.0, PAL[5], 0.32)
			return
		var keep = (func(g: float) -> bool: return M.sin(g) < 0.0) if back else (func(g: float) -> bool: return M.sin(g) >= 0.0)
		LIB.oval(p, 0.0, y, r, r * SY, func(g: float) -> int: return C.WHITE if M.sin(g) > 0.5 else PAL[6], 0.8 if back else 1.0, keep)
		if not back:
			LIB.oval(p, 0.0, y + 1.0, r - 0.5, r * SY, PAL[4], 1.0, keep)
			for i in range(-2, 3):
				p.glow(i * r * 0.45, y, 8.0, PAL[5], 0.32)

	func _riders(p, back: bool) -> void:
		for m in motes:
			var a: float = t - m.t0
			if a < 0.0:
				continue
			if a < m.life:
				var th: float = m.th0 + m.w * a
				var r: float = m.r0 * (1.0 - 0.45 * (a / m.life))
				var x := M.cos(th) * r
				var y: float = m.y0 - m.v * a
				var z := M.sin(th)
				if (z < 0.0) != back:
					continue
				for j in 7:
					var aj: float = a - j * 0.03
					if aj < 0.0:
						break
					var thj: float = m.th0 + m.w * aj
					var rj: float = m.r0 * (1.0 - 0.45 * (aj / m.life))
					var tz := M.sin(thj)
					if (tz < 0.0) != back:
						continue
					p.dot(M.cos(thj) * rj, m.y0 - m.v * aj, C.WHITE if j == 0 else (PAL[6] if j < 3 else PAL[5]), (1.0 - j / 7.0) * (0.6 if back else 1.0))
				p.glow(x, y, 4.0, PAL[5], 0.2 if back else 0.4)
				continue
			var u: float = (a - m.life) / 0.36
			if u >= 1.0 or back:
				continue
			var th2: float = m.th0 + m.w * m.life
			var r2: float = m.r0 * (1.0 - 0.45)
			var x2 := M.cos(th2) * r2
			var y2: float = m.y0 - m.v * m.life
			var k := 1.0 - M.smooth(0.5, 1.0, u)
			if u < 0.12:
				SIM.sparkle(p, x2, y2, 3.0, C.WHITE, PAL[6], 0.5)
			elif m.kind:
				SELF.heart(p, x2, y2 - u * 6.0, PAL, k)
			else:
				SIM.sparkle(p, x2, y2 - u * 5.0, 1.0 + 2.0 * k * (0.7 + 0.3 * M.sin(a * 30.0)), C.WHITE, PAL[5], 0.45 * k)

	func update(dt: float) -> void:
		t += dt
		if t > LIFT0 and t < LIFT1:
			var Y := int(M.jround(_hoop_y(t)))
			var y := last_row
			while y > Y:
				if rows.has(y) and R.chance(0.45):
					var xs: Array = rows[y]
					var x: float = R.pick(xs) + R.range(-1.0, 1.0) * 2.0
					var vx: float = R.range(-4.0, 4.0)
					var vy: float = -R.range(4.0, 12.0)
					var life: float = R.range(0.3, 0.55)
					var col: int = C.WHITE if R.chance(0.5) else PAL[6]
					ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, R.range(0.6, 1.6))
				y -= 1
			last_row = mini(last_row, Y)
		if not burst and t >= LIFT1:
			burst = true
			lights.add(0.0, TOPY, 26.0, PAL[5], 0.55, 0.3)
			lights.add(0.0, TOPY, 10.0, C.WHITE, 0.45, 0.08)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		var pool := M.smooth(0.0, 0.2, t) * (1.0 - M.smooth(1.3, 1.75, t))
		if pool > 0.0:
			p.glow(0.0, -2.0, 30.0, PAL[4], 0.3 * pool)
		for k in NP:
			_petal(p, k, true)
		_hoop(p, true)
		ps.draw(p, "back")
		_riders(p, true)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		var drain := M.smooth(0.0, 0.08, t)
		if t < LIFT1 + 0.35:
			var Y: float = 1.0 if t < LIFT0 else _hoop_y(t)
			var done := t >= LIFT1
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null and A.pixels.size() > 0:
				p._get_nat().khss_holy_heal(p.C, _pal_p, A.pixels, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, A.mask.w, A.mask.h, A.x, A.y, 1 if done else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, Y, drain, t, LIFT1]))
			else:
				LIB.recolor(p, A, func(c: int, _x: int, y: int) -> int:
					var d := y - Y
					if not done and d < -0.5:
						var l := C.luma(c) * 0.88
						return C.mix(c, C.rgb(l * 236.0, l * 226.0, l * 222.0), 0.68 * drain)
					if not done and d < 1.0:
						return C.WHITE
					if not done and d < 2.5:
						return PAL[6]
					var k: float = (0.45 * (1.0 - M.seg(t, LIFT1, LIFT1 + 0.35))) if done else (0.5 * M.exp(-(d - 2.5) / 5.0))
					return C.mix(c, PAL[5], k) if k > 0.05 else 0)
			if t > LIFT0 and not done:
				p.glow(0.0, Y, 18.0, PAL[5], 0.35)
		for k in NP:
			_petal(p, k, false)
		_hoop(p, false)
		if t >= LIFT1 and t < LIFT1 + 0.25:
			SIM.sparkle(p, 0.0, TOPY, 8.0 * (1.0 - (t - LIFT1) / 0.25), C.WHITE, PAL[5], 0.6)
		_riders(p, false)
		ps.draw(p, "front")
		lights.draw(p)
