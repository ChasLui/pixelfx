const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Quest complete",
	desc = "A stitched ribbon unrolls from the middle, QUEST COMPLETE types on letter by letter, a gold seal stamps down and ticks, stars pop; then it all rolls away.",
	tags = ["ui", "quest", "banner", "reward", "text", "one-shot"],
	size = Vector2i(204, 92),
	origin = Vector2i(102, 46),
	duration = 2.6,
	loop = false,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#2a1405", "#5c3008", "#9a5a0e", "#d48e18", "#f5b92c", "#ffde5e", "#fff4bc", "#ffffff"],
		ribbon = ["#1e0608", "#45101a", "#7a1a26", "#ad2632", "#d8433f", "#f27a5e", "#ffb79a"],
		text = "QUEST COMPLETE",
		seed = 8,
	},
}

const LEN := 66.0
const BH := 8.0
const OPEN := 0.32
const TYPE := 0.2
const STEP := 0.036
const STAMP := 0.95
const SX := 64.0
const SY := 4.0
const POPSEAL := 2.0
const ROLL := 2.08

static var _rb_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
static var _g_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])

static func ribbon(p, Rb: Array, G: Array, l: float, tails: float) -> void:
	if l < 1:
		return
	var nat_q = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
	if nat_q != null:
		for ri in 7:
			_rb_i32[ri] = int(Rb[ri])
		for gi in 8:
			_g_i32[gi] = int(G[gi])
		if tails > 0.02:
			var drop: float = 6 * tails
			for s in [-1, 1]:
				nat_q.ui_quest_shapes(p.C, _rb_i32, _g_i32, PackedInt32Array([0, p.w, p.h, p.ox, p.oy, 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, l, tails, BH, float(s)]))
				p.tri(s * (l - 8), BH, s * (l - 1), BH, s * (l - 8), BH + drop, Rb[0])
		nat_q.ui_quest_shapes(p.C, _rb_i32, _g_i32, PackedInt32Array([2, p.w, p.h, p.ox, p.oy, 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, l, tails, BH, 0.0]))
		if tails < 0.02:
			for s in [-1, 1]:
				var x: float = s * l
				p.rect(M.jround(x) - 2, -BH - 2, 4, BH * 2 + 4, Rb[0])
				p.rect(M.jround(x) - 1, -BH - 1, 1, BH * 2 + 2, Rb[4])
				p.rect(M.jround(x), -BH - 1, 1, BH * 2 + 2, Rb[2])
				p.px(M.jround(x) - 1, -BH - 1, Rb[6])
		return
	if tails > 0.02:
		for s in [-1, 1]:
			var drop: float = 6 * tails
			var x0: float = s * (l - 8)
			var x1: float = s * (l + 16 * tails)
			p.shade(minf(x0, x1) - 1, -BH + drop - 1, maxf(x0, x1) + 1, BH + drop + 1, func(x: float, y: float, o) -> void:
				var u := (x - x0) / (x1 - x0)
				var v := y - drop
				if u < 0 or u > 1 or absf(v) > BH:
					return
				if u > 1 - (0.3 * (BH - absf(v))) / BH:
					return
				var e: float = minf(BH - absf(v), (1 - u) * (x1 - x0) * s)
				if e < 1 or u < 0.02:
					o.c = Rb[0]
					return
				o.c = Rb[3] if v < -BH + 2 else (Rb[2] if v < 0 else Rb[1]))
			p.tri(s * (l - 8), BH, s * (l - 1), BH, s * (l - 8), BH + drop, Rb[0])
	p.shade(-l - 1, -BH - 1, l + 1, BH + 1, func(x: float, y: float, o) -> void:
		var ax := absf(x)
		var v := y
		if ax > l or absf(v) > BH:
			return
		var e: float = minf(l - ax, BH - absf(v))
		if e < 1:
			o.c = Rb[0]
			return
		if v < -BH + 2:
			o.c = Rb[5]
			return
		if v > BH - 2:
			o.c = Rb[1]
			return
		if (absf(v + BH - 2.5) < 0.5 or absf(v - BH + 3.5) < 0.5) and int(floor(x + 0.5)) % 3 != 0 and ax < l - 3:
			o.c = G[3]
			return
		o.c = Rb[4] if v < -1 else Rb[3])
	if tails < 0.02:
		for s in [-1, 1]:
			var x: float = s * l
			p.rect(M.jround(x) - 2, -BH - 2, 4, BH * 2 + 4, Rb[0])
			p.rect(M.jround(x) - 1, -BH - 1, 1, BH * 2 + 2, Rb[4])
			p.rect(M.jround(x), -BH - 1, 1, BH * 2 + 2, Rb[2])
			p.px(M.jround(x) - 1, -BH - 1, Rb[6])

static func seal(p, G: Array, x: float, y: float, r: float, sx: float, sy: float, white: bool, k: float) -> void:
	var nat_s = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
	if nat_s != null:
		for gi in 8:
			_g_i32[gi] = int(G[gi])
		nat_s.ui_quest_shapes(p.C, _rb_i32, _g_i32, PackedInt32Array([1, p.w, p.h, p.ox, p.oy, 1 if white else 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, r, sx, sy]))
	else:
		var Mx: float = r * 1.25 + 2
		p.shade(x - Mx * sx, y - Mx * sy, x + Mx * sx, y + Mx * sy, func(px: float, py: float, o) -> void:
			var dx := (px - x) / sx
			var dy := (py - y) / sy
			var d := sqrt(dx * dx + dy * dy)
			var an := M.atan2(dy, dx)
			var edge: float = r * (1 + 0.09 * M.cos(an * 14))
			if d > edge:
				return
			if white:
				o.c = G[5] if edge - d < 1 else C.WHITE
				return
			if edge - d < 1:
				o.c = G[0]
				return
			var l := -(dx * 0.6 + dy * 0.8) / r
			if edge - d < 3:
				o.c = G[6] if l > 0.3 else (G[5] if l > -0.3 else G[3])
				return
			if absf(d - r * 0.66) < 0.5:
				o.c = G[3] if l > 0 else G[2]
				return
			o.c = G[7] if l > 0.45 else (G[6] if l > 0.1 else (G[5] if l > -0.35 else G[4])))
	if white or k <= 0:
		return
	var pts := [[x - 5 * sx, y], [x - 1.5 * sx, y + 3.5 * sy], [x + 5.5 * sx, y - 4.5 * sy]]
	var len1: float = sqrt(M.pow(pts[1][0] - pts[0][0], 2.0) + M.pow(pts[1][1] - pts[0][1], 2.0))
	var len2: float = sqrt(M.pow(pts[2][0] - pts[1][0], 2.0) + M.pow(pts[2][1] - pts[1][1], 2.0))
	var done := k * (len1 + len2)
	var segs := [[pts[0], pts[1], minf(1.0, done / len1)], [pts[1], pts[2], M.clamp((done - len1) / len2)]]
	for wc in [[4.2, G[0]], [2.4, C.WHITE]]:
		for sg in segs:
			var u: float = sg[2]
			if u > 0:
				p.beam(sg[0][0], sg[0][1], sg[0][0] + (sg[1][0] - sg[0][0]) * u, sg[0][1] + (sg[1][1] - sg[0][1]) * u, wc[0], wc[1])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/quest-complete.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const LEN := 66.0
	const BH := 8.0
	const OPEN := 0.32
	const TYPE := 0.2
	const STEP := 0.036
	const STAMP := 0.95
	const SX := 64.0
	const SY := 4.0
	const POPSEAL := 2.0
	const ROLL := 2.08

	var G: Array
	var Rb: Array
	var R
	var ps
	var lights
	var word: Dictionary
	var glyphs := []
	var TW: float
	var TX: float
	var TY: float
	var sats := []
	var t := 0.0
	var stamped := false
	var popped := false
	var end: float

	func _init(o: Dictionary) -> void:
		G = C.fit(o.palette, 8)
		Rb = C.fit(o.ribbon, 7)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [G[7], G[6], G[5], G[3]] })
		lights = SIM.Lights.new()
		word = L.spell(str(o.text), "mini")
		TW = word.w * 2
		TX = -TW / 2 - 4
		TY = -5
		for lt in word.letters:
			if lt.g != null:
				glyphs.append(lt)
		for i in 7:
			sats.append({
				x = (i / 6.0 - 0.5) * 140 + R.range(-6, 6),
				y = (1 if i % 2 else -1) * R.range(15, 22),
				t0 = STAMP + 0.12 + i * 0.12 + R.range(0, 0.04),
				dur = R.range(0.3, 0.45),
				L = R.range(3, 6),
			})
		end = SELF.META.duration - 0.05

	func update(dt: float) -> void:
		t += dt
		if not stamped and t >= STAMP:
			stamped = true
			lights.add(SX, SY, 40, G[5], 0.7, 0.35)
			lights.add(SX, SY, 18, C.WHITE, 0.7, 0.1)
			for i in 12:
				var an: float = (i / 12.0) * M.TAU + R.range(-0.2, 0.2)
				var sp: float = R.range(40, 80) * (0.6 if M.cos(an) > 0 else 1.0)
				ps.spawn(SIM.P.STAR, SX + M.cos(an) * 11, SY + M.sin(an) * 11, M.cos(an) * sp, M.sin(an) * sp * 0.7, R.range(0.25, 0.45), R.pick([G[7], G[6], G[5]]), 0.6 if i % 3 else R.range(1.2, 1.8))
		if t > STAMP and t < POPSEAL and R.chance(0.08):
			ps.spawn(SIM.P.STAR, R.range(-LEN, LEN), R.range(-BH, BH), R.range(-5, 5), -R.range(8, 20), minf(R.range(0.4, 0.8), end - t), R.pick([G[6], G[5]]), 0.6)
		if not popped and t >= POPSEAL + 0.05:
			popped = true
			lights.add(SX, SY, 30, G[6], 0.6, 0.2)
			for i in 8:
				var an: float = R.range(0, M.TAU)
				var sp: float = R.range(40, 90)
				ps.spawn(SIM.P.STAR, SX + M.cos(an) * 6, SY + M.sin(an) * 6, M.cos(an) * sp, M.sin(an) * sp, minf(R.range(0.25, 0.4), end - t), R.pick([G[7], G[6]]), 0.6 if i % 2 else 1.5)
		ps.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var shk: Array = L.shake(t, 2, STAMP, 0.18, o.seed)
		var jx: float = shk[0]
		var jy: float = shk[1]
		var l: float = LEN * (M.ease("outCubic", M.seg(t, 0, OPEN)) if t < ROLL else 1 - M.ease("inCubic", M.seg(t, ROLL, ROLL + 0.26)))
		var tails: float = M.seg(t, OPEN - 0.02, OPEN + 0.12) * (1.0 if t < ROLL else 0.0)
		var sh: float = M.seg(t, 1.2, 1.5)
		var shine = -LEN - 10 + (2 * LEN + 20) * sh if (sh > 0 and sh < 1) else null
		SELF.ribbon(p, Rb, G, l, M.ease("outBack", tails, 2.0))
		if shine != null:
			for y in range(int(-BH) + 1, int(BH)):
				var x: float = shine + (y + BH) * 0.6
				if absf(x) < l - 2:
					p.px(x, y, Rb[6])
					p.px(x + 1, y, Rb[5])
		var items := []
		for i in glyphs.size():
			var lt: Dictionary = glyphs[i]
			var u: float = t - (TYPE + i * STEP)
			var x: float = TX + lt.x * 2 + jx
			if u < 0 or absf(x + lt.w) > l - 3:
				continue
			var s: float = 2.6 if u < 0.035 else 2.0
			items.append({ g = lt.g, x = x - ((s - 2) * lt.w) / 2, y = TY + jy - ((s - 2) * 5) / 2, sx = s, sy = s, flash = 1.0 if u < 0.07 else 0.0 })
		L.draw_word(p, items, { fill = [G[4], G[5], G[6], G[7]], edge = C.WHITE, under = G[3], outline = Rb[0], shadow = Rb[1] })
		var dk: float = M.seg(t, STAMP - 0.12, STAMP)
		var pk := t - POPSEAL
		if dk > 0 and pk < 0.08:
			var fall: float = 1 - M.ease("inQuad", dk)
			var sq: float = M.exp(-(t - STAMP) * 30) * (1.0 if t >= STAMP else 0.0)
			var s: float = 1 + 0.8 * fall
			var ssx: float = s * (1 + 0.2 * sq)
			var ssy: float = s * (1 - 0.2 * sq)
			if pk > 0:
				ssx = 1 + 0.3 * (pk / 0.08)
				ssy = ssx
			var white := (t >= STAMP and t < STAMP + 0.05) or pk > 0
			if dk < 1:
				p.ellipse(SX, SY + 12, 10 * (1 - 0.3 * fall), 2, Rb[0], 0.5 * dk)
			SELF.seal(p, G, SX + jx, SY - 14 * fall + jy, 11, ssx, ssy, white, M.seg(t, STAMP + 0.08, STAMP + 0.24))
			p.glow(SX, SY, 22, G[5], 0.3 + (0.4 if white else 0.0))
		var rk := (t - STAMP) / 0.3
		var rr: float = 12 + 13 * M.ease("outCubic", rk)
		if rk > 0 and rk < 1:
			p.ellipse(SX, SY, rr * 1.15, rr, C.WHITE if rk < 0.3 else G[5], func(d: float, _ang: float) -> float: return 1.2 - rk if d > 1 - 1.4 / rr else 0.0)
		for s2 in sats:
			var u2: float = (t - s2.t0) / s2.dur
			if u2 > 0 and u2 < 1:
				SIM.sparkle(p, s2.x, s2.y, s2.L * M.pow(M.sin(u2 * PI), 0.7), G[6], G[5], 0.5)
		ps.draw(p)
		p.glow(0, 0, 76, G[4], 0.2 * M.seg(t, 0.2, 0.5) * (1 - M.seg(t, ROLL, ROLL + 0.2)))
		lights.draw(p)
