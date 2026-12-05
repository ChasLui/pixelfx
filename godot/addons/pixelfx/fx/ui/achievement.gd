const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Achievement",
	desc = "A toast slides in on speed lines and settles; a gold medal pops onto it in a burst of sparkles, a shine sweeps the whole toast, then it slides away.",
	tags = ["ui", "achievement", "toast", "medal", "reward", "text", "one-shot"],
	size = Vector2i(220, 72),
	origin = Vector2i(110, 36),
	duration = 2.4,
	loop = false,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#2a1405", "#5c3008", "#9a5a0e", "#d48e18", "#f5b92c", "#ffde5e", "#fff4bc", "#ffffff"],
		ribbon = ["#0c1430", "#1f3a7a", "#2f66c4", "#5aa0f0", "#a6d4ff"],
		title = "ACHIEVEMENT",
		text = "UNLOCKED",
		seed = 9,
	},
}

const PW := 130.0
const PH := 34.0
const PANEL_X := -65.0
const PANEL_Y := -17.0
const IN := 0.2
const MEDAL := 0.26
const SHINE := 0.95
const OUT := 1.92
const MX := -48.0
const MY := 2.0

static var INK := { outline = C.hex("#0d0a14"), rim = C.hex("#5a4f74"), top = C.hex("#2a2338"), body = C.hex("#211b2d"), low = C.hex("#15111c") }
static var _st_f64 := PackedFloat64Array()
static var _g_i32 := PackedInt32Array()

static func medal(p, G: Array, Rb: Array, x: float, y: float, s: float, white: bool, shine) -> void:
	var r := 10 * s
	for sd in [-1, 1]:
		p.poly([[x + sd * 2 * s, y - r + 2], [x + sd * 7 * s, y - r + 2], [x + sd * 9 * s, PANEL_Y + 1], [x + sd * 4 * s, PANEL_Y + 1]], func(px: float, _py: float) -> int: return Rb[2] if absf(px - x) < 4.5 * s else Rb[3])
		p.line(x + sd * 2 * s, y - r + 2, x + sd * 4 * s, PANEL_Y + 1, Rb[0])
		p.line(x + sd * 7 * s, y - r + 2, x + sd * 9 * s, PANEL_Y + 1, Rb[0])
	var st: Array = SH.star(x, y + 0.5, 2.8 * s, 6.5 * s, 5)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_m = p._get_nat()
		if nat_m != null:
			var nst := st.size()
			if _st_f64.size() < nst * 2:
				_st_f64.resize(nst * 2)
			for si in nst:
				_st_f64[si * 2] = float(st[si][0])
				_st_f64[si * 2 + 1] = float(st[si][1])
			if _g_i32.size() < 8:
				_g_i32.resize(8)
			for gi in 8:
				_g_i32[gi] = int(G[gi])
			nat_m.ui_achievement_medal(p.C, _st_f64, _g_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, nst, 1 if white else 0, 1 if shine != null else 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, r, float(shine) if shine != null else 0.0]))
			return
	var in_star := func(px: float, py: float) -> bool:
		var inside := false
		var j := st.size() - 1
		for i in st.size():
			var xi: float = st[i][0]
			var yi: float = st[i][1]
			var xj: float = st[j][0]
			var yj: float = st[j][1]
			if (yi > py) != (yj > py) and px < ((xj - xi) * (py - yi)) / (yj - yi) + xi:
				inside = not inside
			j = i
		return inside
	p.shade(x - r - 1, y - r - 1, x + r + 1, y + r + 1, func(px: float, py: float, o) -> void:
		var dx := px - x
		var dy := py - y
		var d := sqrt(dx * dx + dy * dy)
		if d > r:
			return
		if white:
			o.c = G[6] if r - d < 1 else C.WHITE
			return
		if r - d < 1:
			o.c = G[0]
			return
		var l := -(dx * 0.6 + dy * 0.8) / r
		if shine != null and absf(dx - dy * 0.6 - shine) < 1.2:
			o.c = C.WHITE
			return
		if r - d < 2.5:
			o.c = G[6] if l > 0.2 else (G[4] if l > -0.3 else G[3])
			return
		if in_star.call(px, py):
			if not in_star.call(px + 1, py) or not in_star.call(px - 1, py) or not in_star.call(px, py + 1) or not in_star.call(px, py - 1):
				o.c = G[2]
			else:
				o.c = G[7] if dx + dy < 0 else G[6]
			return
		o.c = G[5] if l > 0.4 else (G[4] if l > -0.2 else G[3]))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/achievement.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const SH = preload("res://addons/pixelfx/core/shapes.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const PW := 130.0
	const PH := 34.0
	const PANEL_X := -65.0
	const PANEL_Y := -17.0
	const IN := 0.2
	const MEDAL := 0.26
	const SHINE := 0.95
	const OUT := 1.92
	const MX := -48.0
	const MY := 2.0
	const TX := -31.0

	var G: Array
	var Rb: Array
	var R
	var ps
	var lights
	var title: Dictionary
	var sub: Dictionary
	var t := 0.0
	var popped := false
	var end: float

	func _init(o: Dictionary) -> void:
		G = C.fit(o.palette, 8)
		Rb = C.fit(o.ribbon, 5)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [G[7], G[6], G[5], G[3]] })
		lights = SIM.Lights.new()
		title = L.spell(str(o.title), "mini")
		sub = L.spell(str(o.text), "mini")
		end = SELF.META.duration - 0.05

	func x_at(tt: float) -> float:
		if tt < IN:
			return 30 * M.pow(1 - tt / IN, 3.0)
		if tt < OUT:
			return -3 * M.exp(-(tt - IN) * 12) * M.sin((tt - IN) * 30)
		if M.seg(tt, OUT, OUT + 0.06) < 1:
			return -3 * M.seg(tt, OUT, OUT + 0.06)
		return -3 + 33 * M.ease("inQuad", M.seg(tt, OUT + 0.06, OUT + 0.24))

	func update(dt: float) -> void:
		t += dt
		if not popped and t >= MEDAL + 0.06:
			popped = true
			lights.add(MX, MY, 36, G[5], 0.7, 0.4)
			for i in 12:
				var an: float = (i / 12.0) * M.TAU + R.range(-0.2, 0.2)
				var sp: float = R.range(40, 90)
				ps.spawn(SIM.P.STAR, MX + M.cos(an) * 9, MY + M.sin(an) * 9, M.cos(an) * sp, M.sin(an) * sp * 0.6, R.range(0.25, 0.45), R.pick([G[7], G[6], G[5]]), 0.6 if i % 3 else R.range(1.2, 1.8))
		if t > 0.5 and t < OUT and R.chance(0.05):
			ps.spawn(SIM.P.STAR, MX + R.range(-11, 11), MY + R.range(-11, 9), 0, -R.range(4, 10), minf(R.range(0.3, 0.5), end - t), G[6], 1.4 if R.chance(0.3) else 0.6)
		ps.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var x := x_at(t)
		var is_out := t > OUT + 0.06
		var a: float = 0.5 if t < 0.05 else (1 - M.seg(t, OUT + 0.12, OUT + 0.24) if is_out else 1.0)
		if a <= 0:
			return
		var moving := t < IN * 0.8 or is_out
		if moving:
			for i in 8:
				var y: float = PANEL_Y + 3 + RNG.rand(floor(t * 30), i, 1) * (PH - 6)
				var Lg: float = 10 + RNG.rand(floor(t * 30), i, 2) * 26
				var x0: float = x + PW / 2 + 2 + RNG.rand(i, 3) * 6
				p.line(x0, y, minf(106.0, x0 + Lg), y, func(u: float, _v: float) -> int: return C.WHITE if u < 0.3 else (G[6] if u < 0.6 else G[4]), func(u: float, _v: float) -> float: return a * (1.1 - u))
		var sh: float = M.seg(t, SHINE, SHINE + 0.36)
		var shine = PANEL_X - 12 + (PW + 30) * M.ease("inOutSine", sh) if (sh > 0 and sh < 1) else null
		L.panel(p, PANEL_X + x, PANEL_Y, PW, PH, SELF.INK, { r = 4, a = a, shine = (shine + x) if shine != null else null })
		p.line(PANEL_X + x + 4, PANEL_Y + 1, PANEL_X + x + PW - 5, PANEL_Y + 1, G[4], a)
		p.px(PANEL_X + x + 3, PANEL_Y + 1, G[2])
		var ti := []
		for lt in title.letters:
			if lt.g == null:
				continue
			ti.append({ g = lt.g, x = TX + x + lt.x * 2, y = PANEL_Y + 5, sx = 2, sy = 2, a = a })
		L.draw_word(p, ti, { fill = [G[4], G[5], G[6]], edge = G[7], under = G[3], outline = SELF.INK.outline, shadow = 0, shine = (shine + x) if shine != null else null, shineY = PANEL_Y, glint = G[7] })
		var si := []
		for lt in sub.letters:
			if lt.g == null:
				continue
			si.append({ g = lt.g, x = TX + x + lt.x * 2, y = PANEL_Y + 19, sx = 2, sy = 2, a = a })
		L.draw_word(p, si, { fill = [C.hex("#9a94b0"), C.hex("#d8d4e6"), C.WHITE], edge = C.WHITE, under = C.hex("#6e6886"), outline = SELF.INK.outline, shadow = 0, shine = (shine + x) if shine != null else null, shineY = PANEL_Y })
		var mk := t - MEDAL
		if mk > 0:
			var s: float = 1.5 if mk < 0.035 else 1 + 0.35 * M.exp(-mk * 16) * M.cos(mk * 28)
			SELF.medal(p, G, Rb, MX + x, MY, s, mk < 0.07, (shine - MX + 4) if shine != null else null)
			p.glow(MX + x, MY, 20, G[5], 0.3 * a + (0.5 * (1 - mk / 0.15) if mk < 0.15 else 0.0))
			var g := fmod(t - 1.5, 0.9) / 0.9
			if t > 1.5 and g < 0.25:
				SIM.sparkle(p, MX + x - 4, MY - 4, 4 * M.sin((g / 0.25) * PI), G[7], G[6], 0.5)
		ps.draw(p)
		lights.draw(p)
