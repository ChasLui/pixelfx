const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Crit number",
	desc = "CRIT 128! slams in huge and white over a jagged starburst with a hard shake and speed lines, cools to fire, holds with a shine, then pops into sparks.",
	tags = ["ui", "critical", "damage", "number", "combat", "text", "one-shot"],
	size = Vector2i(152, 120),
	origin = Vector2i(76, 60),
	duration = 1.5,
	loop = false,
	fps = 30,
	bg = "dark",
	options = { palette = ["#2a0710", "#5e0f16", "#a3191c", "#e0401c", "#ff7b22", "#ffb93b", "#ffe68a", "#ffffff"], text = "128!", label = "CRIT", seed = 3 },
}

const FOLD := 0.92
const TAGOUT := 0.98
const POP := 1.06
const SX := 1.3
const NS := 4.0
const NY := 5.0

static func starburst(p, Cp: Array, cx: float, cy: float, R: float, rot: float, tips: Array, heat: float, boil: int, alpha := 1.0) -> void:
	if R < 2 or alpha <= 0:
		return
	var n := tips.size()
	var V := []
	for i in n * 2:
		var an: float = rot + (i * PI) / n
		var r: float = R * ((0.6 + tips[i >> 1].dip) if i % 2 else (tips[i >> 1].len * (1 + 0.14 * (RNG.rand(boil, i) - 0.5))))
		V.append([M.cos(an) * r, M.sin(an) * r, an])
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var cp_i := PackedInt32Array()
			cp_i.resize(Cp.size())
			for ci in Cp.size():
				cp_i[ci] = int(Cp[ci])
			var vcnt := V.size()
			var vx_a := PackedFloat64Array()
			var vy_a := PackedFloat64Array()
			vx_a.resize(vcnt)
			vy_a.resize(vcnt)
			for vi in vcnt:
				vx_a[vi] = float(V[vi][0])
				vy_a[vi] = float(V[vi][1])
			nat.ui_crit_starburst(p.C, cp_i, vx_a, vy_a, PackedInt32Array([p.w, p.h, p.ox, p.oy, n, int(C.WHITE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, cx, cy, R, rot, heat, alpha, SX]))
			return
	var step := PI / n
	var edge := func(dx: float, dy: float) -> float:
		var an: float = M.atan2(dy, dx) - rot
		an -= floor(an / M.TAU) * M.TAU
		var i: int = mini(V.size() - 1, int(floor(an / step)))
		var x0: float = V[i][0]
		var y0: float = V[i][1]
		var x1: float = V[(i + 1) % V.size()][0]
		var y1: float = V[(i + 1) % V.size()][1]
		var ex := x1 - x0
		var ey := y1 - y0
		var den := dx * ey - dy * ex
		return sqrt(x0 * x0 + y0 * y0) if absf(den) < 1e-9 else (x0 * ey - y0 * ex) / den
	var Mx := R * 1.15 + 2
	p.shade(cx - Mx * SX, cy - Mx, cx + Mx * SX, cy + Mx, func(x: float, y: float, o) -> void:
		var dx := (x - cx) / SX
		var dy := y - cy
		var d := sqrt(dx * dx + dy * dy)
		if d < 0.01:
			o.c = C.WHITE
			return
		var Lg: float = edge.call(dx / d, dy / d)
		var gap: float = (Lg - d) * (1 + 0.3 * absf(dx / d))
		var q := d / Lg
		if gap < 0:
			return
		o.a = alpha
		if heat > 0.85:
			o.c = Cp[6] if gap < 1 else C.WHITE
			return
		if gap < 1:
			o.c = Cp[1]
			return
		if gap < 2.2:
			o.c = C.WHITE if heat > 0.3 else Cp[6]
			return
		if gap < 3.4:
			o.c = Cp[6] if heat > 0.3 else Cp[5]
			return
		if gap >= 6 and gap < 7:
			o.c = C.WHITE if heat > 0.5 else Cp[4]
			return
		var an := M.atan2(dy, dx) - rot
		var sp := absf(fmod((an / M.TAU) * n + 0.5, 1.0) - 0.5) * (M.TAU / n) * d
		if sp < 0.6 and q > 0.25:
			o.c = C.WHITE if heat > 0.5 else (Cp[5] if q > 0.6 else Cp[4])
			return
		var i := int(M.jround((3.0 if q > 0.72 else (4.0 if q > 0.45 else 5.0)) - heat * 5))
		o.c = C.WHITE if i <= 0 else [C.WHITE, Cp[6], Cp[5], Cp[4], Cp[3], Cp[2]][i])

static func tag(p, Cp: Dictionary, x: float, y: float, w: float, h: float, lean: float) -> void:
	p.shade(x - 1, y - 1, x + w + lean + 1, y + h + 1, func(px: float, py: float, o) -> void:
		var lx := px - x - lean * ((y + h - py) / h)
		if py < y or py > y + h or lx < 0 or lx > w:
			return
		if lx < 1 or lx > w - 1 or py < y + 1 or py > y + h - 1:
			o.c = Cp[0]
			return
		o.c = Cp[4] if py < y + 2 else (Cp[3] if py < y + h * 0.55 else Cp[2]))

static func speed_lines(p, Cp: Array, t: float, lines: Array) -> void:
	var k := t / 0.24
	if k <= 0 or k >= 1:
		return
	for l in lines:
		var r0: float = l.r * (1 + 0.5 * M.ease("outExpo", k))
		var r1: float = r0 + l.len * (1 - k) + 2
		var ca := M.cos(l.a) * 1.2
		var sa := M.sin(l.a) * 0.92
		p.line(ca * r0, sa * r0, ca * r1, sa * r1, func(u: float, _v: float) -> int: return C.WHITE if (u > 0.5 or k < 0.3) else Cp[6])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/crit-number.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const FOLD := 0.92
	const TAGOUT := 0.98
	const POP := 1.06
	const SX := 1.3
	const NS := 4.0
	const NY := 5.0

	var PAL: Array
	var R
	var SHADOW: int
	var ps
	var bits
	var lights
	var num: Dictionary
	var lab: Dictionary
	var tips := []
	var lines := []
	var t := 0.0
	var slammed := false
	var stamped := false
	var popped := false
	var tag_gone := false
	var end: float

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		SHADOW = C.scale(PAL[0], 0.5)
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		bits = SIM.Bits.new()
		lights = SIM.Lights.new()
		num = L.spell(str(o.text))
		lab = L.spell(str(o.label), "mini")
		for i in 13:
			tips.append({ len = R.range(0.86, 1.12), dip = R.range(-0.06, 0.06) })
		for i in 18:
			lines.append({ a = (i / 18.0) * M.TAU + R.range(-0.1, 0.1), r = R.range(31, 34), len = R.range(8, 15) })
		end = SELF.META.duration - 0.05

	func reach(v: float, d: float) -> float:
		return 9.0 if v <= d * 2.2 else -M.log(1 - (d * 2.2) / v) / 2.2

	func spawn_star(x: float, y: float, vx: float, vy: float, life: float, c, size: float) -> void:
		ps.spawn(SIM.P.STAR, x, y, vx, vy, minf(life, end - t), c, size)

	func size_at(tt: float) -> float:
		return NS + 3 * M.exp(-tt * 26) * M.cos(tt * 38)

	func update(dt: float) -> void:
		t += dt
		if not slammed:
			slammed = true
			lights.add(0, 0, 70, C.WHITE, 0.9, 0.16)
			lights.add(0, 0, 60, PAL[4], 0.45, 0.5)
			for i in 30:
				var an: float = R.range(0, M.TAU)
				var sp: float = R.range(140, 300)
				ps.spawn(SIM.P.SPARK, M.cos(an) * 8, M.sin(an) * 6, M.cos(an) * sp * 1.15, M.sin(an) * sp - 40, minf(R.range(0.12, 0.32), reach(sp * 1.15, 40)))
			for i in 10:
				var an: float = R.range(0, M.TAU)
				var sp: float = R.range(90, 170)
				bits.add({ kind = SIM.B.SHARD, x = M.cos(an) * 10, y = M.sin(an) * 7, vx = M.cos(an) * sp * 1.15, vy = M.sin(an) * sp - 60, g = 0.35, drag = 1.6, life = minf(R.range(0.3, 0.5), end - t), a = R.range(0, M.TAU), va = R.range(-24, 24), s = R.range(2, 3.5), c = R.pick([PAL[7], PAL[6], PAL[5]]) })
		if not stamped and t >= 0.09:
			stamped = true
			lights.add(-4, -20, 30, PAL[6], 0.5, 0.2)
			for i in 6:
				ps.spawn(SIM.P.STAR, -4 + R.range(-16, 16), -20 + R.range(-4, 4), R.range(-40, 40), R.range(-30, 10), R.range(0.2, 0.4), PAL[6], R.range(0.5, 1.4))
		if not tag_gone and t >= TAGOUT:
			tag_gone = true
			for i in 6:
				spawn_star(-10 + R.range(-16, 16), -14 + R.range(-5, 5), R.range(-50, 50), -R.range(10, 60), R.range(0.25, 0.4), R.pick([PAL[7], PAL[6]]), 0.6 if i else 1.6)
		if t > 0.3 and t < FOLD - 0.1 and R.chance(0.07):
			var an: float = R.range(0, M.TAU)
			var sp: float = R.range(70, 150)
			ps.spawn(SIM.P.SPARK, M.cos(an) * 30 * SX, M.sin(an) * 30, M.cos(an) * sp, M.sin(an) * sp - 30, minf(R.range(0.12, 0.26), reach(sp, 14)))
		if t > 0.12 and t < FOLD and R.chance(0.16):
			var an: float = R.range(0, M.TAU)
			var r: float = R.range(14, 28)
			ps.spawn(SIM.P.EMBER, M.cos(an) * r * SX, M.sin(an) * r, R.range(-10, 10), -R.range(15, 40), minf(R.range(0.5, 0.9), end - t), PAL[5], R.range(1, 2))
		if not popped and t >= POP + 0.05:
			popped = true
			lights.add(0, 0, 44, PAL[6], 0.7, 0.25)
			for i in 14:
				var an: float = (i / 14.0) * M.TAU + R.range(-0.15, 0.15)
				var sp: float = R.range(60, 130)
				ps.spawn(SIM.P.STAR, M.cos(an) * 10 * SX, M.sin(an) * 7, M.cos(an) * sp * SX, M.sin(an) * sp - 10, minf(R.range(0.3, 0.42), end - t), R.pick([PAL[7], PAL[6], PAL[5]]), 0.6 if i % 3 else R.range(1.3, 2.2))
			for i in 8:
				var an: float = R.range(0, M.TAU)
				var sp: float = R.range(120, 240)
				ps.spawn(SIM.P.SPARK, M.cos(an) * 6, M.sin(an) * 4, M.cos(an) * sp, M.sin(an) * sp - 30, minf(minf(R.range(0.15, 0.3), end - t), reach(sp, 40)))
		ps.update(dt)
		bits.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var shk: Array = L.shake(t, 4, 0, 0.32, o.seed)
		var sx: float = shk[0]
		var sy: float = shk[1]
		var shk2: Array = L.shake(t, 2, 0.09, 0.15, o.seed + 3)
		var lx: float = shk2[0]
		var ly: float = shk2[1]
		var grow: float = 1.25 if t < 0.04 else 1 + 0.1 * M.exp(-(t - 0.04) * 14)
		var fold: float = 1 - M.ease("inBack", M.seg(t, FOLD - 0.12, FOLD), 2.4)
		var heat: float = 1.0 if t < 0.035 else M.clamp(1 - (t - 0.035) / 0.12)
		var breathe: float = 1 + 0.04 * M.sin(t * 16)
		var boil := 0 if t < 0.2 else int(floor(t * 10))
		if fold > 0.02:
			SELF.starburst(p, PAL, sx, sy, 31 * grow * fold * breathe, -PI / 2 + 0.25 * t, tips, heat, boil)
		SELF.speed_lines(p, PAL, t, lines)
		var rk := t / 0.26
		var rr: float = 30 + 22 * M.ease("outCubic", rk)
		if rk > 0 and rk < 1:
			p.ellipse(0, 0, rr * SX, rr, C.WHITE if rk < 0.35 else PAL[6], func(d: float, _ang: float) -> float: return 1.2 - rk if d > 1 - 1.6 / rr else 0.0)
		bits.draw(p)
		ps.draw(p)
		var s := size_at(t)
		var sxN := s
		var syN := s
		var flash: float = 1.0 if t < 0.035 else (0.5 if t < 0.07 else 0.0)
		var pu := (t - POP) / 0.05
		if pu >= 1:
			var k := (t - POP - 0.05) / 0.22
			if k > 0 and k < 1:
				p.ellipse(0, 0, (6 + 22 * M.ease("outCubic", k)) * SX, 6 + 22 * M.ease("outCubic", k), C.WHITE if k < 0.4 else PAL[6], func(d: float, _ang: float) -> float: return 1.3 - k if d > 1 - 1.5 / (6 + 22 * M.ease("outCubic", k)) else 0.0)
		else:
			var sq: float = M.seg(t, POP - 0.07, POP)
			if sq > 0 and pu <= 0:
				sxN = NS * (1 + 0.14 * sq)
				syN = NS * (1 - 0.12 * sq)
			if pu > 0:
				sxN = NS * (1 + 0.25 * pu)
				syN = sxN
				flash = 1
			var W: float = num.w * sxN
			var H: float = 7 * syN
			var x0: float = sx - W / 2 - 3
			var y0: float = sy + NY - H / 2 - 3 * M.smooth(0.15, FOLD, t)
			var items := []
			for lt in num.letters:
				if lt.g == null:
					continue
				items.append({ g = lt.g, x = x0 + lt.x * sxN, y = y0, sx = sxN, sy = syN, slant = 1, flash = flash })
			var sh: float = M.seg(t, 0.36, 0.6)
			var shine = x0 - 10 + (W + 26) * M.ease("inOutSine", sh) if (sh > 0 and sh < 1) else null
			L.draw_word(p, items, { fill = [PAL[5], PAL[6], PAL[6], PAL[7]], edge = C.WHITE, under = PAL[4], outline = PAL[0], ow = 2, shadow = SHADOW, shine = shine, shineY = y0, glint = PAL[5] })
			if shine != null and shine > x0 and shine < x0 + W:
				p.glow_line(shine, y0, shine + 0.6 * H, y0 + H, 8, PAL[6], 0.3)
			var lk := t - 0.06
			var lo: float = M.seg(t, TAGOUT - 0.05, TAGOUT)
			if lk > 0 and t < TAGOUT:
				var ls: float = 3.0 if lk < 0.035 else (1.8 if lk < 0.07 else 2 * (1 + 0.15 * lo))
				var LW: float = lab.w * ls
				var lh: float = 5 * ls
				var lxo: float = sx + lx - 8 - LW / 2
				var lyo: float = y0 - 3 - lh + ly - 2 * lo
				if lo > 0.5:
					SELF.tag(p, { 0: C.WHITE, 2: C.WHITE, 3: C.WHITE, 4: C.WHITE }, lxo - 4, lyo - 3, LW + 8, lh + 5, 3)
				else:
					SELF.tag(p, { 0: PAL[0], 2: PAL[2], 3: PAL[3], 4: PAL[4] }, lxo - 4, lyo - 3, LW + 8, lh + 5, 3)
				var lit := []
				for lt in lab.letters:
					if lt.g == null:
						continue
					lit.append({ g = lt.g, x = lxo + 1 + lt.x * ls, y = lyo, sx = ls, sy = ls, slant = 0.5, flash = 1.0 if lk < 0.035 else 0.0 })
				L.draw_word(p, lit, { fill = [PAL[6], PAL[7], PAL[7]], edge = C.WHITE, under = PAL[5], outline = 0, shadow = PAL[1] })
			var g := (t - 0.6) / 0.24
			if g > 0 and g < 1:
				SIM.sparkle(p, x0 + W - 2, y0 + 1, 6 * M.sin(g * PI), PAL[6], PAL[5], 0.6)
		var hold: float = M.smooth(0, 0.1, t) * (1 - M.smooth(FOLD - 0.1, POP + 0.1, t))
		p.glow(sx, sy, 56, PAL[4], 0.14 * hold * (1 + 0.2 * M.sin(t * 16)))
		if t < 0.12:
			p.glow(0, 0, 64, C.WHITE, 0.8 * (1 - t / 0.12))
		lights.draw(p)
