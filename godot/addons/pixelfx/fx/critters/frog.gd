const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Frog",
	desc = "A frog puffs its throat, blinks, crouches and leaps to snap a buzzing fly out of the air, then lands with a squash and a puff of dust, gulps and settles.",
	tags = ["critter", "frog", "animal", "hop", "ground", "loop"],
	size = Vector2i(112, 88),
	origin = Vector2i(56, 80),
	duration = 2.6,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a160c", "#173a18", "#256024", "#3a8a2e", "#62b440", "#a8e070", "#e8ffc0"],
		belly = ["#5e5a24", "#bdb45a", "#efe9a8"],
		seed = 1,
	},
}

const D := 2.6
const T_CROUCH := 0.95
const T_UP := 1.2
const T_LAND := 1.62
const T_SNAP := 1.4
const T_BACK := 1.95
const G := 1000.0
const HOP := (G * (T_LAND - T_UP) * (T_LAND - T_UP)) / 8.0
const DRY := [[-5.0, -10.0, 1.6], [0.0, -11.5, 1.3], [-8.0, -7.0, 1.2], [3.0, -12.5, 0.9]]
const DRIPS := [[T_UP, 7.0, 0.6], [T_LAND, 18.0, 1.0]]

static var EYE: Array = [C.hex("#3a2a08"), C.hex("#c89420"), C.hex("#ffd860")]
static var TONGUE: int = C.hex("#e8607a")
static var FLYCOL: int = C.hex("#141018")
static var WINGS: int = C.hex("#c8d0e0")
static var DUST: int = C.hex("#8a7f92")
static var GRID = null
static var SWARM = null

static func pose(t: float) -> Dictionary:
	var by := 0.0
	var rot := 0.0
	var sq := 0.0
	var leg := 0.0
	var throat := 0.0
	var shut := 0.0
	var age: float = LIB.js_wrap(t - T_LAND, D)
	for r in [[0.05, 0.45], [0.5, 0.85], [1.75, 1.95]]:
		if t > r[0] and t < r[1]:
			throat = M.pow(M.sin(PI * ((t - r[0]) / (r[1] - r[0]))), 0.7) * (0.6 if r[0] > 1.0 else 1.0)
	if t > 0.88 and t < 0.95:
		shut = 1.0
	if t >= T_CROUCH and t < T_UP:
		var u: float = M.ease("inOutSine", M.seg(t, T_CROUCH, T_UP))
		sq = -0.18 * u
		rot = -0.12 * u
	elif t >= T_UP and t < T_LAND:
		var q: float = (t - T_UP) / (T_LAND - T_UP)
		by = -HOP * 4.0 * q * (1.0 - q)
		rot = M.lerp(0.42, -0.25, q)
		sq = M.lerp(0.18, 0.02, minf(1.0, q * 2.0))
		leg = 1.0 if q < 0.75 else 1.0 - (q - 0.75) / 0.25
	else:
		sq = -0.24 * LIB.spring(age, 2.4, 6.5)
		rot = -0.08 * M.exp(-age * 6.0)
	return { by = by, rot = rot, sq = sq, leg = leg, throat = throat, shut = shut, air = t >= T_UP and t < T_LAND }

static func fly(t: float):
	if t > T_SNAP and t < T_BACK:
		return null
	var a: float = (t / D) * M.TAU * 3.0
	var home := [16.0 + 6.0 * M.sin(a), -40.0 + 3.0 * M.sin(2.0 * a)]
	var inn: float = LIB.js_wrap(t - T_BACK, D)
	if inn < 0.45:
		var u: float = M.ease("outCubic", inn / 0.45)
		return [M.lerp(-52.0, home[0], u), M.lerp(-46.0, home[1], u) + M.sin(inn * 30.0) * 1.5]
	return home

static func paint(g, PAL: Array, Bl: Array, Pz: Dictionary, _t: float) -> void:
	g.clear()
	var nat = LIB.FX.native()
	if nat != null:
		nat.critters_frog_paint(g.c, g.a, g.tag, LIB._pi32(PAL), LIB._pi32(Bl), LIB._pi32(EYE), PackedInt32Array([g.x0, g.y0, g.w, g.h, 1 if Pz.air else 0]), PackedFloat64Array([Pz.rot, Pz.sq, Pz.leg, Pz.throat, Pz.shut]))
		return
	var cs: float = M.cos(Pz.rot)
	var sn: float = M.sin(Pz.rot)
	var sx: float = 1.0 + Pz.sq * -0.6
	var sy: float = 1.0 + Pz.sq
	var local := func(x: float, y: float) -> Array:
		var dy := y + 7.0
		return [(x * cs + dy * sn) / sx, (-x * sn + dy * cs) / sy - 7.0]
	var in_body := func(x: float, y: float) -> bool:
		return M.pow((x + 1.0) / 10.5, 2.0) + M.pow((y + 7.0) / 6.0, 2.0) <= 1.0 or M.pow((x - 6.0) / 6.2, 2.0) + M.pow((y + 8.6) / 4.8, 2.0) <= 1.0
	var in_eye := func(x: float, y: float) -> bool:
		return M.pow(x - 5.5, 2.0) + M.pow(y + 13.2, 2.0) <= 3.2 * 3.2
	var lit := func(x: float, y: float, k: float) -> bool:
		return in_body.call(-4.0 + (x + 4.0) / k, -13.0 + (y + 13.0) / k)
	var sh = Pz.shut
	g.shade(-15.0, -22.0, 15.0, 1.0, func(x: float, y: float, _out):
		var uv: Array = local.call(x, y)
		var u: float = uv[0]
		var v: float = uv[1]
		if not in_body.call(u, v) and not in_eye.call(u, v):
			return 0
		if in_eye.call(u, v):
			var d: float = sqrt(M.pow(u - 5.5, 2.0) + M.pow(v + 13.2, 2.0))
			if sh != 0.0:
				return PAL[4] if v < -13.2 else PAL[3]
			if absf(v + 13.0) < 0.7 and absf(u - 6.0) < 1.8:
				return PAL[0]
			if u < 4.7 and v < -14.0:
				return EYE[2]
			return EYE[1] if d < 2.4 else EYE[0]
		if v > -5.0 and u > -6.0:
			return Bl[1] if v > -3.0 else Bl[2]
		for s in DRY:
			if sqrt(M.pow(u - s[0], 2.0) + M.pow(v - s[1], 2.0)) < s[2]:
				return PAL[2]
		if not in_body.call(u + 2.0, v + 2.4):
			return PAL[2]
		return PAL[5] if lit.call(u, v, 0.5) else (PAL[4] if lit.call(u, v, 0.8) else PAL[3]))
	var legs := []
	if Pz.leg < 0.5:
		g.ellipse(-7.5, -4.5 + (1.0 - sy) * 3.0, 5.0, 3.6, func(nx: float, ny: float) -> int:
			if nx * -0.6 + ny * -0.8 > 0.35:
				return PAL[4]
			return PAL[2] if ny > 0.4 else PAL[3])
		legs.append([[-4.0, -1.5], [-9.0, -1.0], [-3.0, -0.5], [4.0, -0.5]])
	else:
		var ex: float = -8.0 - 10.0 * Pz.leg
		var ey: float = 4.0 + 6.0 * Pz.leg
		legs.append([[-6.0, -5.0], [-10.0, 0.0], [ex, ey], [ex - 5.0, ey + 2.0]])
	for L in legs:
		g.tube(L, func(u: float) -> float: return M.lerp(2.0, 0.7, u), func(u: float, v: float) -> int: return PAL[2] if v > 0.55 else (PAL[3] if u > 0.66 else PAL[4]))
		var fx: float = L[L.size() - 1][0]
		var fy: float = L[L.size() - 1][1]
		var px: float = L[L.size() - 2][0]
		var py: float = L[L.size() - 2][1]
		var dx := fx - px
		var dy := fy - py
		var l := sqrt(dx * dx + dy * dy)
		if l == 0.0:
			l = 1.0
		for k in [-1.0, 0.0, 1.0]:
			g.line(fx, fy, fx + (dx / l) * 2.0 - (dy / l) * k * 1.6, fy + (dy / l) * 2.0 + (dx / l) * k * 1.6, PAL[3])
	if sh == 0.0:
		var gx := 4.6
		var gy := -14.4
		g.set_px(gx * cs - (gy + 7.0) * sn, gx * sn + (gy + 7.0) * cs - 7.0, PAL[6])
	for u in range(3, 12):
		var v: float = -7.8 + (u - 3) * 0.05
		g.set_px((u * sx) * cs - ((v + 7.0) * sy) * sn, (u * sx) * sn + ((v + 7.0) * sy) * cs - 7.0, PAL[1])
	var fl: Array = [[7.0, -4.0], [9.0, -1.0]] if Pz.air else [[7.0, -4.0], [8.0, -0.5]]
	g.line(fl[0][0], fl[0][1], fl[1][0], fl[1][1], PAL[3])
	g.set_px(fl[1][0] + 1.0, fl[1][1], PAL[3])
	g.set_px(fl[1][0] - 1.0, fl[1][1], PAL[3])
	if Pz.throat > 0.05:
		var r: float = 0.8 + 2.8 * Pz.throat
		var cx := 7.0
		var cy: float = -5.2 + r * 0.25
		var throat_col = func(nx: float, ny: float) -> int:
			if nx * -0.6 + ny * -0.8 > 0.55:
				return Bl[2]
			return Bl[1] if ny > 0.5 else C.mix(Bl[2], PAL[5], 0.4)
		g.ellipse(cx, cy, r * 1.1, r, throat_col, 0.9)
		g.set_px(cx - r * 0.4, cy - r * 0.45, PAL[6])
	g.outline(PAL[0])

static func draw(p, time: float, o: Dictionary) -> void:
	if GRID == null:
		GRID = LIB.Grid.new(-22, -40, 44, 44)
		SWARM = LIB.Swarm.new()
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var Bl: Array = C.fit(o.belly, 3)
	var Pz := pose(t)
	var g = GRID
	paint(g, PAL, Bl, Pz, t)
	g.draw(p, 1.0, 0.0, M.jround(Pz.by))
	var ts: float = (t - T_SNAP + 0.06) / 0.14
	if ts > 0.0 and ts < 1.0:
		var f = fly(T_SNAP - 0.001)
		var e: float = M.sin(PI * ts)
		var mx := 11.0
		var my: float = Pz.by - 8.0
		var x1: float = M.lerp(mx, f[0], e)
		var y1: float = M.lerp(my, f[1], e)
		p.line(mx, my, x1, y1, TONGUE)
		p.line(mx, my + 1.0, x1, y1 + 1.0, C.mix(TONGUE, PAL[0], 0.4))
		p.circle(x1, y1, 1.4, TONGUE)
	var f2 = fly(t)
	if f2 != null:
		var flap: bool = M.sin(t * 90.0) > 0.0
		p.px(f2[0], f2[1], FLYCOL)
		p.px(f2[0] + 1.0, f2[1], FLYCOL)
		p.dot(f2[0], f2[1] - (1.0 if flap else 0.0), WINGS, 0.8)
		p.dot(f2[0] + 1.0, f2[1] - (0.0 if flap else 1.0), WINGS, 0.8)
		p.glow(f2[0], f2[1], 3.0, WINGS, 0.15)
	var sw = SWARM.begin(t)
	for drip in DRIPS:
		var age: float = LIB.js_wrap(t - drip[0], D)
		var i := 0
		while i < int(drip[1]):
			var r = RNG.rng(o.seed, i, drip[0] * 100.0)
			var L: float = r.range(0.6, 1.1) * drip[2]
			if age <= L:
				var s: int = r.sign_r()
				var v: float = r.range(24.0, 70.0) * drip[2]
				var x: float = s * (7.0 + (v / 3.5) * (1.0 - M.exp(-age * 3.5)))
				var y: float = -1.5 - r.range(1.0, 5.0) * age
				sw.add(SIM.P.SMOKE, x, y, 0.0, 0.0, age, L, DUST, r.range(2.2, 4.2) * (0.65 + 0.35 * drip[2]), 2)
			i += 1
		if drip[2] == 1.0:
			var j := 0
			while j < 8:
				var r2 = RNG.rng(o.seed, j, 909.0)
				var b := LIB.toss(r2.range(-8.0, 8.0), -1.0, r2.range(-40.0, 40.0), -r2.range(30.0, 70.0), age, 700.0, -0.5)
				if age < 0.7:
					p.dot(b.x, b.y, C.hex("#6a6074") if j % 2 else C.hex("#9a90a4"), 1.4 - age * 2.0 if b.landed else 1.0)
				j += 1
	sw.draw(p)

static func draw_back(p, time: float, o: Dictionary) -> void:
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var Pz := pose(t)
	var hgt: float = M.clamp(-Pz.by / HOP)
	LIB.shadow(p, 0.0, -0.2, 13.0 * (1.0 - 0.35 * hgt), 1.6, PAL[0], 0.6 - 0.3 * hgt)
