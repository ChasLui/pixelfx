const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Coin collect",
	desc = "A coin bursts into a fountain of spinning coins that hang, then zip one by one into a HUD counter that pops and ticks up, glints and folds away.",
	tags = ["ui", "coins", "pickup", "reward", "hud", "counter", "one-shot"],
	size = Vector2i(176, 116),
	origin = Vector2i(60, 102),
	duration = 2.45,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#2a1405", "#5c3008", "#9a5a0e", "#d48e18", "#f5b92c", "#ffde5e", "#fff4bc", "#ffffff"], count = 10, from = 12, seed = 4 },
}

const POP := 0.3
const FLY0 := 0.58
const GAP := 0.075
const FLY := 0.28
const FOLD := 2.0
const CY := -16.0
const HX := 50.0
const HY := -88.0
const HW := 60.0
const HH := 22.0
const IX := 62.0
const IY := -77.0

static var INK := { outline = C.hex("#0d0a14"), rim = C.hex("#4a4060"), top = C.hex("#2a2338"), body = C.hex("#1e1929"), low = C.hex("#141019") }
static var SHADOW_COL: int = C.hex("#0d0a14")
static var _cp_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])

static func coin(p, Cp: Array, x: float, y: float, r: float, w: float, white := false) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_cn = p._get_nat()
		if nat_cn != null:
			for ci in 8:
				_cp_i32[ci] = int(Cp[ci])
			nat_cn.ui_coin(p.C, _cp_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if white else 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, r, w]))
			return
	var rx: float = maxf(0.7, r * w)
	var ry := r
	p.shade(x - rx - 1, y - ry - 1, x + rx + 1, y + ry + 1, func(px: float, py: float, o) -> void:
		var u := (px - x) / rx
		var v := (py - y) / ry
		var d := sqrt(u * u + v * v)
		if d > 1:
			return
		var e: float = (1 - d) * minf(rx * 1.6, ry)
		if white:
			o.c = Cp[6] if e < 1 else C.WHITE
			return
		if e < 1:
			o.c = Cp[1]
			return
		if rx < 2:
			o.c = Cp[6] if v < -0.2 else (Cp[4] if v < 0.4 else Cp[3])
			return
		if e < 2:
			o.c = Cp[6] if u + v < -0.2 else Cp[3]
			return
		if absf(px - x) < 0.55 and absf(v) < 0.5:
			o.c = Cp[3]
			return
		if px - x >= 0.55 and px - x < 1.55 and absf(v) < 0.5:
			o.c = Cp[7]
			return
		var l := -(u * 0.6 + v * 0.8)
		o.c = Cp[7] if l > 0.4 else (Cp[6] if l > 0.05 else (Cp[5] if l > -0.35 else Cp[4])))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/coin-collect.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const POP := 0.3
	const FLY0 := 0.58
	const GAP := 0.075
	const FLY := 0.28
	const FOLD := 2.0
	const CY := -16.0
	const HX := 50.0
	const HY := -88.0
	const HW := 60.0
	const HH := 22.0
	const IX := 62.0
	const IY := -77.0

	var PAL: Array
	var R
	var N: int
	var ps
	var lights
	var coins := []
	var t := 0.0
	var popped := false
	var count: int
	var bump := 0.0
	var flash := 0.0
	var end: float

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		N = int(M.clamp(M.jround(o.count), 1, 12))
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		lights = SIM.Lights.new()
		end = SELF.META.duration - 0.05
		for i in N:
			var s: float = (i / maxf(1.0, N - 1.0)) * 2 - 1
			coins.append({ x = 0.0, y = CY, vx = s * R.range(55, 90) + R.range(-12, 12), vy = -R.range(170, 285), ph = R.range(0, M.TAU), spin = R.range(9, 14) * R.sign_r(), state = 0, t0 = FLY0 + i * GAP, fx = 0.0, fy = 0.0, trail = [], bob = R.range(0, M.TAU) })
		count = int(M.jround(o.from))

	func update(dt: float) -> void:
		t += dt
		if not popped and t >= POP:
			popped = true
			lights.add(0, CY, 46, C.WHITE, 0.8, 0.14)
			lights.add(0, CY, 48, PAL[5], 0.6, 0.5)
			for i in 14:
				var an: float = (i / 14.0) * M.TAU + R.range(-0.2, 0.2)
				var sp: float = R.range(80, 170)
				ps.spawn(SIM.P.SPARK, M.cos(an) * 3, CY + M.sin(an) * 3, M.cos(an) * sp, M.sin(an) * sp - 30, R.range(0.15, 0.35))
			for i in 4:
				ps.spawn(SIM.P.DUST, R.range(-6, 6), -1, R.sign_r() * R.range(15, 40), -R.range(2, 8), R.range(0.3, 0.5), C.hex("#5a4f6e"), R.range(1.5, 2.5))
			for i in 10:
				var an: float = (i / 10.0) * M.TAU + R.range(-0.2, 0.2)
				var sp: float = R.range(70, 130)
				var down: float = 0.25 if M.sin(an) > 0 else 1.0
				ps.spawn(SIM.P.STAR, M.cos(an) * 6, CY + M.sin(an) * 6, M.cos(an) * sp, M.sin(an) * sp * down, R.range(0.35, 0.6), R.pick([PAL[7], PAL[6], PAL[5]]), 0.6 if i % 3 else R.range(1.2, 2))
		for c in coins:
			if not popped or c.state == 3:
				continue
			c.ph += c.spin * dt
			if c.state < 2:
				if c.state == 0:
					c.vy += 640 * dt
					c.vx -= c.vx * 2.2 * dt
					if c.vy > 0:
						c.state = 1
				else:
					c.vy -= c.vy * 7 * dt
					c.vx -= c.vx * 4 * dt
				c.x += c.vx * dt
				c.y += c.vy * dt
				if t >= c.t0:
					c.state = 2
					c.fx = c.x
					c.fy = c.y + M.sin(t * 6 + c.bob) * 1.5
			if c.state == 2:
				var u: float = M.clamp((t - c.t0) / FLY)
				var e := u * u
				var mx: float = c.fx + (IX - c.fx) * 0.35
				var my: float = minf(c.fy, IY) - 26
				c.x = (1 - e) * (1 - e) * c.fx + 2 * (1 - e) * e * mx + e * e * IX
				c.y = (1 - e) * (1 - e) * c.fy + 2 * (1 - e) * e * my + e * e * IY
				c.trail.insert(0, [c.x, c.y])
				if c.trail.size() > 7:
					c.trail.remove_at(c.trail.size() - 1)
				if R.chance(0.25):
					ps.spawn(SIM.P.STAR, c.x + R.range(-2, 2), c.y + R.range(-2, 2), R.range(-8, 8), R.range(-4, 10), R.range(0.2, 0.4), R.pick([PAL[7], PAL[6]]), 0.6)
				if u >= 1:
					c.state = 3
					count += 1
					bump = 1.0
					flash = 1.0
					lights.add(IX, IY, 26, PAL[5], 0.6, 0.25)
					for i in 3:
						var an: float = R.range(0, M.TAU)
						var sp: float = R.range(18, 40)
						ps.spawn(SIM.P.STAR, IX + M.cos(an) * 5, IY + M.sin(an) * 5, M.cos(an) * sp, M.sin(an) * sp, minf(R.range(0.25, 0.45), end - t), R.pick([PAL[7], PAL[6]]), 0.6 if i else R.range(1.2, 1.8))
		bump = maxf(0.0, bump - dt / 0.14)
		flash = maxf(0.0, flash - dt / 0.07)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k := (t - POP) / 0.45
		if k > 0 and k < 1:
			SIM.band(p, 0, 0, 4 + 34 * M.ease("outCubic", k), 0.22, maxf(1.0, 3 * (1 - k)), 1.15 - k, PAL, func(g: float) -> bool: return M.sin(g) < 0)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var k := (t - POP) / 0.45
		if k > 0 and k < 1:
			SIM.band(p, 0, 0, 4 + 34 * M.ease("outCubic", k), 0.22, maxf(1.0, 3 * (1 - k)), 1.15 - k, PAL, func(g: float) -> bool: return M.sin(g) >= 0)
		if t < POP + 0.02:
			var y: float = CY + M.sin(t * 9) * 1.5
			var w: float = absf(M.cos(t * 7))
			p.ellipse(0, 0.5, 6 - 0.5 * M.sin(t * 9), 1.3, SELF.SHADOW_COL, 0.6)
			for i in 2:
				var an: float = t * 7 + i * PI
				var ox: float = M.cos(an) * 11
				var oy: float = M.sin(an) * 3
				if M.sin(an) < 0:
					p.px(ox, y + oy, PAL[4])
			SELF.coin(p, PAL, 0, y, 7, maxf(0.12, w), t > POP - 0.04)
			for i in 2:
				var an: float = t * 7 + i * PI
				var ox: float = M.cos(an) * 11
				var oy: float = M.sin(an) * 3
				if M.sin(an) >= 0:
					p.px(ox, y + oy, PAL[7])
					p.glow(ox, y + oy, 4, PAL[5], 0.4)
			p.glow(0, y, 20, PAL[5], 0.45 + 0.4 * M.seg(t, POP - 0.15, POP))
			if t > 0.06 and t < 0.2:
				SIM.sparkle(p, -3, y - 3, 3.5 * M.sin(((t - 0.06) / 0.14) * PI), PAL[7], PAL[6], 0.4)
		var pk := (t - POP) / 0.1
		if pk > 0 and pk < 1:
			p.circle(0, CY, 13 * (1 - pk) + 1, C.WHITE if pk < 0.5 else PAL[6])
		var fk := (t - POP) / 0.2
		if fk > 0 and fk < 1:
			SIM.flare(p, 0, CY, 26 * M.pow(1 - fk, 1.5), 1 - fk, PAL)
		var rk := (t - POP - 0.03) / 0.35
		if rk > 0 and rk < 1:
			p.ring(0, CY, 6 + 22 * M.ease("outCubic", rk), maxf(1.0, 2 * (1 - rk)), C.WHITE if rk < 0.3 else PAL[6], 1.2 - rk)
		for c in coins:
			if not popped or c.state == 3:
				continue
			for i in range(1, c.trail.size()):
				p.line(c.trail[i - 1][0], c.trail[i - 1][1], c.trail[i][0], c.trail[i][1], PAL[6] if i < 3 else PAL[4], 1.2 - i / 7.0)
			var hover: float = M.sin(t * 6 + c.bob) * 1.5 if c.state == 1 else 0.0
			var w: float = absf(M.cos(c.ph))
			SELF.coin(p, PAL, c.x, c.y + hover, 5, maxf(0.15, w))
			p.glow(c.x, c.y + hover, 10, PAL[5], 0.5 if c.state == 2 else 0.32)
			var gl := fmod(t * 1.7 + c.bob, 1.0)
			if c.state == 1 and gl < 0.12 and w > 0.5:
				SIM.sparkle(p, c.x - 1, c.y + hover - 2, 3 * M.sin((gl / 0.12) * PI), PAL[7], PAL[6], 0.4)
		var open: float = M.ease("outBack", M.seg(t, 0.06, 0.26), 2.2) * (1 - M.ease("inBack", M.seg(t, FOLD, FOLD + 0.2), 2.0))
		if open > 0.04:
			var h: float = HH * open
			var y0: float = HY + (HH - h) / 2
			var sh: float = M.seg(t, 1.5, 1.76)
			L.panel(p, HX, y0, HW, h, SELF.INK, { r = minf(4.0, h / 2), shine = (HX - 6 + (HW + 16) * sh) if (sh > 0 and sh < 1) else null })
			if open > 0.7:
				SELF.coin(p, PAL, IX, IY, 5.5 * (1 + 0.3 * bump), 1, flash > 0.5)
				p.glow(IX, IY, 14, PAL[5], 0.25 + 0.4 * bump)
				if bump > 0:
					p.ring(IX, IY, 7 + 8 * (1 - bump), 1, C.WHITE if bump > 0.6 else PAL[6], bump * 1.3)
				var s: float = 2 * (1 + 0.22 * bump)
				var word: Dictionary = L.spell("x" + str(count))
				var W: float = word.w * s
				var H: float = 7 * s
				var x0: float = IX + 9
				var ty: float = IY - H / 2
				var items := []
				for lt in word.letters:
					if lt.g == null:
						continue
					items.append({ g = lt.g, x = x0 + lt.x * s, y = ty, sx = s, sy = s, flash = 1.0 if flash > 0.5 else 0.0 })
				L.draw_word(p, items, { fill = [PAL[4], PAL[5], PAL[6], PAL[7]], edge = C.WHITE, under = PAL[3], outline = SELF.INK.outline, shadow = 0 })
				if bump > 0:
					p.glow(x0 + W / 2, IY, 16, PAL[5], 0.3 * bump)
		ps.draw(p, "front")
		lights.draw(p)
