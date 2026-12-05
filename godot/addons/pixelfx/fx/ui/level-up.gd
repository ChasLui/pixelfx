const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Level up",
	desc = "Gold gathers at the feet and bursts up as a pillar of light round the hero; rings climb it, LEVEL UP! drops in letter by letter, a shine sweeps it, sparkles twinkle.",
	tags = ["ui", "level", "reward", "text", "light", "one-shot"],
	size = Vector2i(176, 138),
	origin = Vector2i(88, 114),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#2a1405", "#5c3008", "#9a5a0e", "#d48e18", "#f5b92c", "#ffde5e", "#fff4bc", "#ffffff"], text = "LEVEL UP!", seed = 5 },
}

const ACT := {
	onBody = true,
	follow = 0,
	poses = [
		[-0.3, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.28, { turn = 0.9, crouch = 7, lean = 2, fx = -6, fy = -13, bx = 7, by = -13, ffx = -5, fbx = 6 }],
		[0.3, { turn = 1.1, y = -16, crouch = -1, fx = -6, fy = -45, bx = 7, by = -44, ffx = -2, ffy = -8, fbx = 5, fby = -3, toeB = true }, "snap"],
		[0.46, { turn = 1.1, y = -19, crouch = -1, fx = -6, fy = -45, bx = 7, by = -44, ffx = -2, ffy = -8, fbx = 5, fby = -3, toeB = true }],
		[0.72, { turn = 1.1, y = 0, crouch = -1, fx = -6, fy = -45, bx = 7, by = -44, ffx = -2, ffy = -4, fbx = 5, fby = -4, toeB = true }, "in"],
		[0.74, { turn = 0.9, crouch = 5, lean = 2, fx = -6, fy = -13, bx = 7, by = -13, ffx = -5, fbx = 6 }, "snap"],
		[0.95, { turn = 0.9, crouch = 0, fx = -6, fy = -45, bx = 9, by = -15, ffx = -3, fbx = 4 }, "out"],
		[1.2, { turn = 0.9, crouch = 1, fx = -6, fy = -43, bx = 9, by = -15, ffx = -3, fbx = 4 }],
		[1.45, { turn = 0.9, crouch = 0, fx = -6, fy = -45, bx = 9, by = -15, ffx = -3, fbx = 4 }],
		[2.3, { turn = 0.9, crouch = 0, fx = -6, fy = -41, bx = 9, by = -15, ffx = -3, fbx = 4 }],
		[2.8, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[3.2, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [{ t = 0.28, stop = 0.05, shake = 0.14, amp = 2 }],
	dust = [{ t = 0.3, x = 0, n = 7 }, { t = 0.74, x = 0, n = 6 }],
}

const REL := 0.28
const RET := 1.02
const GONE := 1.34
const TOP := 100.0
const TY := -68.0
const DROP := 0.5
const STAG := 0.05
const LANDED := 1.06
const SHINE := 1.24
const EXIT := 2.3

static var STRANDS := []
static var _strands_f64 := PackedFloat64Array()
static var _strands_i32 := PackedInt32Array()
static var _cp_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])

static func _static_init() -> void:
	_strands_f64.resize(9 * 6)
	_strands_i32.resize(9)
	for i in 9:
		var sd := {
			x = (i / 8.0 - 0.5) * 1.5 + (RNG.rand(i, 1) - 0.5) * 0.16,
			sp = 170 + RNG.rand(i, 2) * 170,
			per = 10 + RNG.rand(i, 3) * 16,
			duty = 0.3 + RNG.rand(i, 4) * 0.35,
			ph = RNG.rand(i, 5),
			lvl = 1 if RNG.rand(i, 6) < 0.35 else 2,
			end = 0.5 + RNG.rand(i, 7) * 0.42,
		}
		STRANDS.append(sd)
		_strands_f64[i * 6 + 0] = float(sd.x)
		_strands_f64[i * 6 + 1] = float(sd.sp)
		_strands_f64[i * 6 + 2] = float(sd.per)
		_strands_f64[i * 6 + 3] = float(sd.duty)
		_strands_f64[i * 6 + 4] = float(sd.ph)
		_strands_f64[i * 6 + 5] = float(sd.end)
		_strands_i32[i] = int(sd.lvl)

static func width_at(t: float) -> float:
	return 0.0 if t < REL else 12 * (1 + 0.4 * M.exp(-(t - REL) * 10)) * (1 - 0.82 * M.smooth(RET - 0.12, RET + 0.16, t))

static func column(p, Cp: Array, t: float) -> void:
	var a := t - REL
	if a < 0 or t > GONE:
		return
	var top: float = -TOP * M.ease("outExpo", M.clamp(a / 0.12))
	var bot: float = -TOP * M.ease("inCubic", M.seg(t, RET, GONE))
	var W: float = width_at(t)
	var k: float = 1 - M.smooth(RET, GONE, t)
	p.glow_line(0, top, 0, minf(bot, -34), W * 1.6 + 6, Cp[5], 0.2 * k + 0.06)
	p.glow_line(0, top, 0, minf(bot, -40), 5, C.WHITE, 0.18 * k)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_c = p._get_nat()
		if nat_c != null:
			for ci in 8:
				_cp_i32[ci] = int(Cp[ci])
			nat_c.ui_level_up_column(p.C, _cp_i32, _strands_f64, _strands_i32, PackedInt32Array([0, p.w, p.h, p.ox, p.oy, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, top, bot, W, a, RET, TOP]))
			return
	if a < 0.04:
		var y := int(floor(top))
		while y < bot:
			var wr: float = W * 0.55 * (1 - 0.3 * (-y / TOP))
			for x in range(int(floor(-wr)), int(ceil(wr)) + 1):
				p.dot(x, y, C.WHITE if absf(x + 0.5) < wr - 1.5 else Cp[6], M.clamp((y + TOP) / 20) * 1.5)
			y += 1
		return
	var y2 := int(ceil(top))
	var y_end := int(ceil(bot))
	while y2 < y_end:
		var h: float = -y2 / TOP
		var fade: float = M.clamp((y2 + TOP) / 16) * (1.0 if t < RET else M.clamp((bot - y2) / 10))
		var head := y2 - top < 3 and a < 0.16
		var wr: float = W * (1 - 0.3 * h) + 0.9 * M.noise2(y2 * 0.2, t * 12, 3)
		for s in [-1, 1]:
			var run: bool = M.fract(y2 * 0.06 + t * 3.4 + (0.5 if s > 0 else 0.0)) < 0.78
			var xw: float = s * wr
			p.dot(xw, y2, C.WHITE if head else (Cp[6] if run else Cp[5]), fade * 1.4)
			p.dot(xw + s, y2, Cp[4], fade * (0.5 if run else 0.25))
			if run:
				p.dot(xw - s, y2, Cp[5], fade * 1.2)
		p.dot(0, y2, C.WHITE, fade * 1.6)
		p.dot(-1, y2, C.WHITE if M.noise2(y2 * 0.3, t * 14, 5) > -0.2 else Cp[6], fade * 1.3)
		if M.noise2(y2 * 0.25, t * 9, 8) > 0.25:
			p.dot(1, y2, Cp[6], fade * 1.2)
		for S in STRANDS:
			if h > S.end:
				continue
			var ph: float = M.fract((y2 + t * S.sp) / S.per + S.ph)
			if ph > S.duty:
				continue
			var u: float = ph / S.duty
			p.px(S.x * wr, y2, C.WHITE if (head or u < 0.2) else (Cp[7 - S.lvl] if u < 0.65 else Cp[6 - S.lvl]))
		y2 += 1

static func plate(p, Cp: Array, t: float, k: float) -> void:
	if k <= 0.02:
		return
	var rx: float = 9 + 9 * k + M.sin(t * 9)
	var ry := 2.2
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_pl = p._get_nat()
		if nat_pl != null:
			for ci in 8:
				_cp_i32[ci] = int(Cp[ci])
			nat_pl.ui_level_up_column(p.C, _cp_i32, _strands_f64, _strands_i32, PackedInt32Array([1, p.w, p.h, p.ox, p.oy, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, rx, ry, k]))
			p.glow(0, -1, rx * 2.2, Cp[4], 0.35 * k)
			return
	p.shade(-rx, -ry, rx, ry, func(x: float, y: float, o) -> void:
		var dx := x / rx
		var dy := y / ry
		var d := sqrt(dx * dx + dy * dy)
		if d > 1:
			return
		var u := d / maxf(0.05, k)
		o.c = C.WHITE if u < 0.3 else (Cp[6] if u < 0.55 else (Cp[5] if u < 0.8 else Cp[4]))
		o.a = 1.0 if d < 0.6 * k else k * (1 - d) * 2.2)
	p.glow(0, -1, rx * 2.2, Cp[4], 0.35 * k)

static func rays(p, Cp: Array, t: float, k: float, cx: float, cy: float) -> void:
	if k <= 0.02:
		return
	for i in 20:
		var an: float = (i / 20.0) * M.TAU + 0.08
		var ca := M.cos(an)
		var sa := M.sin(an)
		var is_long := i % 2 == 0
		if absf(sa) < 0.4:
			continue
		var r0: float = 1 / sqrt(M.pow(ca / 52.0, 2) + M.pow(sa / 12.0, 2)) + 2 * k
		var len: float = (15 + 7 * RNG.rand(i, 9) if is_long else 7 + 4 * RNG.rand(i, 8)) * k
		if len < 1:
			continue
		var sh: float = 0.75 + 0.25 * M.sin(t * 7 + i * 2.1)
		var x0: float = cx + ca * r0
		var y0: float = cy + sa * r0
		var ca2 := ca
		var sa2 := sa
		p.line(x0, y0, x0 + ca2 * len, y0 + sa2 * len, func(u: float, _v: float) -> int: return Cp[7] if u < 0.3 else (Cp[6] if u < 0.6 else Cp[5]), func(u: float, _v: float) -> float: return sh * (1.3 if u < 0.55 else (1.3 * (1 - u)) / 0.45))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/level-up.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const REL := 0.28
	const RET := 1.02
	const GONE := 1.34
	const TOP := 100.0
	const TY := -68.0
	const DROP := 0.5
	const STAG := 0.05
	const LANDED := 1.06
	const SHINE := 1.24
	const EXIT := 2.3

	var PAL: Array
	var R
	var ACTOR
	var SHADOW: int
	var ps
	var lights
	var word: Dictionary
	var BASE: float
	var X0: float
	var right: float
	var lets := []
	var sats := []
	var halos := []
	var rush := []
	var t := 0.0
	var released := false
	var next_halo: float
	var gather := 0.0

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ACTOR = o.actor
		SHADOW = C.scale(PAL[0], 0.5)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		lights = SIM.Lights.new()
		word = L.spell(str(o.text))
		BASE = TY + 14
		X0 = -word.w
		var i := 0
		for lt in word.letters:
			if lt.g == null:
				continue
			lets.append({ g = lt.g, w = lt.w, cx = X0 + (lt.x + lt.w / 2.0) * 2, born = DROP + i * STAG, pop = EXIT + i * 0.04, off = -18.0, v = 60.0, sq = 0.0, flash = 0.0, on = false, landed = false, rest = false, burst = false })
			i += 1
		right = X0 + word.w * 2
		for j in 8:
			var s: int = 1 if j % 2 else -1
			var x: float = s * R.range(20, 60)
			var y: float = TY + 7 + (R.sign_r() * R.range(11, 18) if absf(x) < 50 else R.range(-14, 14))
			sats.append({ x = x, y = y, t0 = SHINE - 0.1 + j * 0.13 + R.range(0, 0.05), dur = R.range(0.32, 0.5), L = R.range(3, 6) })
		next_halo = REL + 0.03

	func spawn(k: int, x: float, y: float, vx: float, vy: float, life: float, col = C.WHITE, size := 1.0, delay := 0.0, flag := 0) -> void:
		ps.spawn(k, x, y, vx, vy, minf(life, SELF.META.duration - 0.05 - t), col, size, delay, flag)

	func draw_rush(p, back: bool) -> void:
		for m in rush:
			if m.back != back:
				continue
			var sp: float = sqrt(m.vx * m.vx + m.vy * m.vy)
			var ux: float = m.vx / sp
			var uy: float = m.vy / sp
			var Lg: float = m.len
			p.line(m.x - ux * Lg, m.y - uy * Lg, m.x - ux * Lg * 0.4, m.y - uy * Lg * 0.4, m.c)
			p.line(m.x - ux * Lg * 0.35, m.y - uy * Lg * 0.35, m.x, m.y, C.WHITE)
			p.glow(m.x, m.y, 4, PAL[5], 0.25)

	func update(dt: float) -> void:
		t += dt
		if t < REL:
			gather += dt * 420
		while gather >= 1:
			gather -= 1
			var kind: float = R.next()
			var sp: float = R.range(140, 250) * (1 + t * 2)
			var x := 0.0
			var y := 0.0
			var tx := 0.0
			var ty := 0.0
			if kind < 0.42:
				var an: float = R.range(0, M.TAU)
				var D: float = R.range(22, 70)
				x = M.cos(an) * D
				y = -1 - absf(M.sin(an)) * D * 0.1
				tx = M.cos(an) * 3
				ty = -1
			elif kind < 0.84:
				var an: float = R.range(0, M.TAU)
				var D: float = R.range(34, 64)
				x = M.cos(an) * D
				y = minf(-3.0, -20 + M.sin(an) * D * 0.85)
				tx = M.cos(an) * 11
				ty = -20 + M.sin(an) * 14
			else:
				if t < REL * 0.4:
					continue
				x = R.range(-9, 9)
				y = -1
				tx = x * 0.7
				ty = -R.range(26, 44)
			var dx: float = tx - x
			var dy: float = ty - y
			var l := sqrt(dx * dx + dy * dy)
			if l == 0:
				l = 1
			rush.append({ x = x, y = y, vx = (dx / l) * sp, vy = (dy / l) * sp, life = minf(l / sp, REL + 0.06 - t), len = R.range(5, 9), c = PAL[6] if R.chance(0.45) else PAL[5], back = kind > 0.84 and R.chance(0.5) })
		for i in range(rush.size() - 1, -1, -1):
			var m: Dictionary = rush[i]
			m.life -= dt
			if m.life <= 0:
				rush.remove_at(i)
			else:
				m.x += m.vx * dt
				m.y += m.vy * dt
		if t < REL and R.chance(0.12):
			spawn(SIM.P.STAR, R.range(-30, 30), -R.range(0, 3), 0, -R.range(10, 30), R.range(0.3, 0.5), PAL[6], 0.6)
		if not released and t >= REL:
			released = true
			lights.add(0, -24, 90, PAL[5], 0.6, 0.7)
			lights.add(0, -8, 40, C.WHITE, 0.6, 0.12)
			for i in 22:
				var an: float = (i / 22.0) * M.TAU + R.range(-0.12, 0.12)
				var sp: float = R.range(260, 460)
				var y0: float = -18 + M.sin(an) * 8
				var vy: float = M.sin(an) * sp * 0.8
				var life: float = R.range(0.1, 0.2)
				if vy > 0:
					life = minf(life, -y0 / vy)
				elif vy < 0:
					life = minf(life, (y0 + 104) / -vy)
				life = minf(life, 78 / absf(M.cos(an) * sp))
				spawn(SIM.P.MOTE, M.cos(an) * 6, y0, M.cos(an) * sp, vy, life, PAL[7] if R.chance(0.4) else PAL[6], 1, 0, SIM.PF.BACK if (an > 0.3 and an < PI - 0.3) else 0)
			for i in 26:
				var an: float = -PI / 2 + R.range(-1.3, 1.3)
				var sp: float = R.range(120, 290)
				spawn(SIM.P.SPARK, R.range(-5, 5), -2, M.cos(an) * sp, M.sin(an) * sp, R.range(0.35, 0.8))
			for i in 16:
				spawn(SIM.P.STAR, R.range(-10, 10), R.range(-36, -4), R.range(-30, 30), -R.range(15, 60), R.range(0.6, 1.3), R.pick([PAL[7], PAL[6], PAL[5]]), R.range(1.5, 2.6) if R.chance(0.35) else R.range(0.4, 0.9), 0, SIM.PF.BACK if R.chance(0.4) else 0)
		var W: float = SELF.width_at(t)
		if t >= next_halo and t < RET - 0.1:
			halos.append(t)
			next_halo += 0.16
		if t > REL and t < RET + 0.1 and R.chance(0.5):
			var s: int = R.sign_r()
			var y: float = R.range(-4, -60)
			var vy: float = -R.range(140, 260)
			spawn(SIM.P.MOTE, s * R.range(0.75, 1.6) * W, y, 0, vy, minf(R.range(0.16, 0.32), (y + 96) / -vy), PAL[7] if R.chance(0.5) else PAL[6], R.range(0.6, 1), 0, SIM.PF.BACK if R.chance(0.5) else 0)
		if t > REL and t < 2.4 and R.chance(0.14 * (1 - M.seg(t, 1.6, 2.4))):
			spawn(SIM.P.EMBER, R.range(-20, 20), -R.range(1, 30), R.range(-15, 15), -R.range(20, 55), R.range(0.8, 1.6), PAL[5], R.range(1, 2), 0, SIM.PF.BACK if R.chance(0.4) else 0)
		if ACTOR != null and t > REL + 0.1 and t < 2.2 and R.chance(0.09):
			var m: Dictionary = ACTOR.mask
			for n in 12:
				var i: int = R.int_r(0, m.w - 1)
				var j: int = R.int_r(0, m.h - 1)
				if m.data[j * m.w + i] == 0:
					continue
				spawn(SIM.P.STAR, ACTOR.x + i + 0.5, ACTOR.y + j + 0.5, R.range(-8, 8), -R.range(14, 34), R.range(0.6, 1.1), R.pick([PAL[7], PAL[6], PAL[5]]), 1.5 if R.chance(0.2) else 0.6, 0, SIM.PF.BACK if R.chance(0.5) else 0)
				break
		if t > 1.0 and t < 2.5 and R.chance(0.13):
			var up: bool = R.chance(0.6)
			var x: float = R.range(-58, 58) if up else R.range(-20, 20)
			var y: float = TY + 7 + R.range(-16, 16) if up else R.range(-44, -6)
			spawn(SIM.P.STAR, x, y, R.range(-6, 6), -R.range(4, 14), R.range(0.4, 0.8), R.pick([PAL[7], PAL[6], PAL[6], PAL[5]]), R.range(1.5, 2.4) if R.chance(0.3) else 0.6, 0, SIM.PF.BACK if R.chance(0.3) else 0)
		for lt in lets:
			if t < lt.born:
				continue
			lt.on = true
			if not lt.rest:
				lt.v += 1700 * dt
				lt.off += lt.v * dt
				if lt.off >= 0 and lt.v > 0:
					lt.off = 0
					if lt.v > 110:
						lt.sq = 1.0
						if not lt.landed:
							lt.landed = true
							lt.flash = 1.0
							lights.add(lt.cx, BASE - 7, 18, PAL[5], 0.55, 0.25)
							for s in [-1, 1]:
								spawn(SIM.P.STAR, lt.cx + s * lt.w, BASE - R.range(0, 3), s * R.range(15, 40), -R.range(5, 25), R.range(0.25, 0.45), PAL[6], R.range(0.5, 1.2))
						lt.v = -lt.v * 0.3
					else:
						lt.v = 0.0
						lt.rest = true
			lt.sq = maxf(0.0, lt.sq - dt / 0.1)
			lt.flash = maxf(0.0, lt.flash - dt / 0.12)
			if not lt.burst and t >= lt.pop + 0.06:
				lt.burst = true
				for i in 3:
					var an: float = R.range(0, M.TAU)
					var sp: float = R.range(20, 55)
					spawn(SIM.P.STAR, lt.cx + R.range(-3, 3), BASE - 7 + R.range(-4, 4), M.cos(an) * sp, M.sin(an) * sp - 15, R.range(0.3, 0.6), R.pick([PAL[7], PAL[6]]), 0.6 if i else R.range(1.2, 2))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		SELF.rays(p, PAL, t, M.ease("outExpo", M.seg(t, LANDED, LANDED + 0.2)) * (1 - M.ease("inQuad", M.seg(t, EXIT - 0.15, EXIT + 0.1))), 0, TY + 7)
		if t < REL:
			var k: float = M.seg(t, 0.02, REL)
			SIM.band(p, 0, 0, 4 + 52 * (1 - M.ease("inQuad", k)), 0.2, 1.5, k * 1.1, PAL, func(g: float) -> bool: return M.sin(g) < 0)
		for cfg in [[0.0, 72.0, 4.0], [0.08, 46.0, 2.5]]:
			var k: float = (t - REL - cfg[0]) / 0.55
			if k > 0 and k < 1:
				SIM.band(p, 0, 0, 5 + cfg[1] * M.ease("outCubic", k), 0.2, maxf(1.0, cfg[2] * (1 - k)), 1.15 - k, PAL, func(g: float) -> bool: return M.sin(g) < 0, k < 0.15)
		for h0 in halos:
			var k: float = (t - h0) / 0.6
			if k > 0 and k < 1:
				SIM.band(p, 0, -2 - 72 * M.ease("outQuad", k), (SELF.width_at(t) * 1.45 + 4) * (1 - 0.4 * k), 0.3, 1.5, (1 - k) * 1.4, PAL, func(g: float) -> bool: return M.sin(g) < 0, k < 0.12)
		SELF.column(p, PAL, t)
		SELF.plate(p, PAL, t, 0.55 * M.seg(t, 0.05, REL) if t < REL else 1 - M.smooth(RET - 0.1, GONE + 0.2, t))
		ps.draw(p, "back")
		draw_rush(p, true)

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < REL:
			var k: float = M.seg(t, 0.02, REL)
			SIM.band(p, 0, 0, 4 + 52 * (1 - M.ease("inQuad", k)), 0.2, 1.5, k * 1.1, PAL, func(g: float) -> bool: return M.sin(g) >= 0)
		for cfg in [[0.0, 72.0, 4.0], [0.08, 46.0, 2.5]]:
			var k: float = (t - REL - cfg[0]) / 0.55
			if k > 0 and k < 1:
				SIM.band(p, 0, 0, 5 + cfg[1] * M.ease("outCubic", k), 0.2, maxf(1.0, cfg[2] * (1 - k)), 1.15 - k, PAL, func(g: float) -> bool: return M.sin(g) >= 0, k < 0.15)
		for h0 in halos:
			var k: float = (t - h0) / 0.6
			if k > 0 and k < 1:
				SIM.band(p, 0, -2 - 72 * M.ease("outQuad", k), (SELF.width_at(t) * 1.45 + 4) * (1 - 0.4 * k), 0.3, 1.5, (1 - k) * 1.4, PAL, func(g: float) -> bool: return M.sin(g) >= 0, k < 0.12)
		var lit: float = M.smooth(REL - 0.02, REL + 0.04, t) * (1 - M.smooth(RET, 2.5, t))
		L.tint_actor(p, ACTOR, (0.0 if t < REL else (1.0 if t < REL + 0.06 else M.exp(-(t - REL - 0.06) / 0.07))), [PAL[4], PAL[5], PAL[6]])
		L.light_actor(p, ACTOR, PAL[5], 0.1 * M.seg(t, 0.05, REL) * (1 - lit) + 0.06 * lit, 0.6 * lit, t)
		L.halo_actor(p, ACTOR, PAL[5], 0.85 * lit * (1 - M.smooth(RET, GONE + 0.3, t)) + 0.3 * lit, t)
		if t < REL:
			var k: float = M.seg(t, 0.05, REL)
			var beat: float = 1 + 0.4 * M.exp(-M.pow(t - REL * 0.6, 2.0) / 0.001)
			SIM.sparkle(p, 0, -2, (1 + 4 * k * k) * beat, PAL[6], PAL[5], 0.3 + 0.4 * k)
		elif t < REL + 0.22:
			var a := (t - REL) / 0.22
			SIM.flare(p, 0, -4, 28 * M.pow(1 - a, 1.5), 1 - a, PAL)
			p.glow(0, -16, 48, C.WHITE, 0.3 * (1 - a))
		ps.draw(p, "front")
		draw_rush(p, false)
		var items := []
		var done := (t - LANDED) / 0.12
		for lt in lets:
			if not lt.on:
				continue
			var sx := 2.0
			var sy := 2.0
			var flash: float = lt.flash
			if not lt.landed and lt.v > 150:
				sx = 1.8
				sy = 2.3
			if lt.sq > 0:
				sx = 2 * (1 + 0.22 * lt.sq)
				sy = 2 * (1 - 0.22 * lt.sq)
			var pu: float = (t - lt.pop) / 0.07
			var hop: float = M.seg(t, lt.pop - 0.1, lt.pop)
			if pu >= 1:
				continue
			if hop > 0 and pu <= 0:
				sx = 2 * (1 - 0.1 * hop)
				sy = 2 * (1 + 0.15 * hop)
			if pu > 0:
				sx = 2 * (1 + 0.3 * pu)
				sy = sx
				flash = 1
			flash = maxf(flash, 1 - done if (done > 0 and done < 1) else 0.0)
			var h: float = 7 * sy
			var w: float = lt.w * sx
			items.append({ g = lt.g, x = lt.cx - w / 2, y = BASE + lt.off - h - 3 * M.ease("outQuad", hop), sx = sx, sy = sy, a = M.clamp((t - lt.born) / 0.05), flash = flash })
		var sh: float = M.seg(t, SHINE, SHINE + 0.34)
		var shine = X0 - 14 + (right - X0 + 30) * M.ease("inOutSine", sh) if (sh > 0 and sh < 1) else null
		L.draw_word(p, items, { fill = [PAL[3], PAL[4], PAL[5], PAL[6]], edge = C.WHITE, under = PAL[2], outline = PAL[0], shadow = SHADOW, shine = shine, shineY = TY, glint = PAL[6] })
		if shine != null and shine > X0 and shine < right:
			p.glow_line(shine, TY, shine + 8.4, BASE, 9, PAL[6], 0.3)
		var hold: float = M.smooth(0.9, 1.2, t) * (1 - M.smooth(EXIT, EXIT + 0.4, t))
		if hold > 0:
			p.glow(0, TY + 7, 50, PAL[5], 0.22 * hold + (0.3 * (1 - done) if (done > 0 and done < 1) else 0.0))
		for lt in lets:
			var u: float = (t - lt.pop - 0.07) / 0.16
			if u > 0 and u < 1:
				SIM.sparkle(p, lt.cx, BASE - 7, 6 * (1 - u) * (1 - u), PAL[6], PAL[5], 0.5)
		var g := (t - SHINE - 0.3) / 0.26
		if g > 0 and g < 1:
			SIM.sparkle(p, right - 2, TY + 1, 7 * M.sin(g * PI), PAL[6], PAL[5], 0.6)
		for s in sats:
			var u: float = (t - s.t0) / s.dur
			if u > 0 and u < 1:
				SIM.sparkle(p, s.x, s.y, s.L * M.pow(M.sin(u * PI), 0.7), PAL[6], PAL[5], 0.5)
		lights.draw(p)
