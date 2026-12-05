const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Countdown",
	desc = "3, 2, 1 slam into a timer ring that drains like a burning fuse, throwing sparks; then GO! bursts out as the ring blows into a shockwave with rays.",
	tags = ["ui", "countdown", "start", "timer", "text", "one-shot"],
	size = Vector2i(152, 136),
	origin = Vector2i(76, 68),
	duration = 3.1,
	loop = false,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#0a1030", "#142a66", "#1f4fae", "#2f86e6", "#5cc4ff", "#a8e8ff", "#e6fbff", "#ffffff"],
		go = ["#0b2410", "#16501c", "#22882a", "#3cc23a", "#7ee84c", "#c4ff8a", "#f0ffd6", "#ffffff"],
		from = 3,
		word = "GO!",
		seed = 5,
	},
}

const STEP := 0.62
const RAD := 30.0
const TOP := -PI / 2

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/countdown.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const STEP := 0.62
	const RAD := 30.0
	const TOP := -PI / 2

	var PAL: Array
	var _pal_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var GO_PAL: Array
	var Rg
	var ps
	var gs
	var lights
	var go_at: float
	var out_at: float
	var end: float
	var digits := []
	var word: Dictionary
	var rays := []
	var t := 0.0
	var beat := -1
	var went := false
	var popped := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		for ci in 8:
			_pal_i32[ci] = int(PAL[ci])
		GO_PAL = C.fit(o.go, 8)
		Rg = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = Rg, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		gs = SIM.Particles.new({ rng = Rg, sparks = [GO_PAL[7], GO_PAL[6], GO_PAL[5], GO_PAL[3]] })
		lights = SIM.Lights.new()
		var n := int(M.clamp(M.jround(o.from), 1, 3))
		go_at = n * STEP
		out_at = go_at + 0.78
		end = SELF.META.duration - 0.05
		for i in n:
			digits.append(L.spell(str(n - i)))
		word = L.spell(str(o.word))
		for i in 18:
			rays.append({ a = (i / 18.0) * M.TAU + Rg.range(-0.06, 0.06), L = Rg.range(10, 16) if i % 2 else Rg.range(22, 30) })

	func size_at(u: float, base: float, big: float) -> float:
		return base + big * M.exp(-u * 26) * M.cos(u * 38)

	func reach(v: float, d: float) -> float:
		return 9.0 if v <= d * 2.2 else -M.log(1 - (d * 2.2) / v) / 2.2

	func timer(p, x: float, y: float, f: float, flash: bool) -> float:
		var head: float = TOP + M.TAU * (1 - f)
		var nat_tm = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
		if nat_tm != null:
			nat_tm.ui_countdown_timer(p.C, _pal_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if flash else 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, RAD, f, TOP, head]))
			for j in 40:
				var an: float = (j / 40.0) * M.TAU + t * 0.6
				p.dot(x + M.cos(an) * (RAD - 6), y + M.sin(an) * (RAD - 6), PAL[2] if j % 5 else PAL[4], 1)
			for i in 12:
				var an: float = TOP + (i * M.TAU) / 12.0
				var lit: bool = an >= head - 1e-6 or f >= 0.999
				var near: bool = absf(an - head) < 0.2 and f < 0.999
				var ca := M.cos(an)
				var sa := M.sin(an)
				p.line(x + ca * (RAD + 6), y + sa * (RAD + 6), x + ca * (RAD + 8), y + sa * (RAD + 8), C.WHITE if (flash or near) else (PAL[5] if lit else PAL[2]))
			if f <= 0.002:
				return head
		else:
			p.ring(x, y, RAD + 4, 8, func(v: float, _ang: float) -> int: return PAL[0] if (v < 0.13 or v > 0.87) else PAL[1])
			for j in 40:
				var an: float = (j / 40.0) * M.TAU + t * 0.6
				p.dot(x + M.cos(an) * (RAD - 6), y + M.sin(an) * (RAD - 6), PAL[2] if j % 5 else PAL[4], 1)
			for i in 12:
				var an: float = TOP + (i * M.TAU) / 12.0
				var lit: bool = an >= head - 1e-6 or f >= 0.999
				var near: bool = absf(an - head) < 0.2 and f < 0.999
				var ca := M.cos(an)
				var sa := M.sin(an)
				p.line(x + ca * (RAD + 6), y + sa * (RAD + 6), x + ca * (RAD + 8), y + sa * (RAD + 8), C.WHITE if (flash or near) else (PAL[5] if lit else PAL[2]))
			if f <= 0.002:
				return head
			p.arc(x, y, RAD + 2, 5, head, TOP + M.TAU, func(u: float, v: float) -> int:
				var d := u * M.TAU * f
				if flash or d < 0.1:
					return C.WHITE
				if d < 0.32:
					return C.WHITE if v > 0.5 else PAL[6]
				return PAL[6] if v > 0.75 else (PAL[5] if v > 0.4 else (PAL[4] if v > 0.15 else PAL[3])))
		var an2 := head + 0.25
		while an2 < TOP + M.TAU:
			p.glow(x + M.cos(an2) * (RAD - 0.5), y + M.sin(an2) * (RAD - 0.5), 9, PAL[4], 0.12)
			an2 += 0.55
		var hx: float = x + M.cos(head) * (RAD - 0.5)
		var hy: float = y + M.sin(head) * (RAD - 0.5)
		p.glow(hx, hy, 14, PAL[5], 0.5)
		if not flash:
			SIM.sparkle(p, hx, hy, 2 + 1.5 * (0.5 + 0.5 * M.sin(t * 40)), PAL[6], PAL[5], 0.4)
		return head

	func update(dt: float) -> void:
		t += dt
		var i := int(floor(t / STEP))
		if t < go_at and i != beat:
			beat = i
			lights.add(0, 0, 54, PAL[5], 0.6, 0.35)
			for j in 14:
				var an: float = (j / 14.0) * M.TAU + Rg.range(-0.1, 0.1)
				var sp: float = Rg.range(90, 200)
				ps.spawn(SIM.P.SPARK, M.cos(an) * (RAD + 2), M.sin(an) * (RAD + 2), M.cos(an) * sp, M.sin(an) * sp, minf(Rg.range(0.12, 0.3), reach(sp, 26)))
		if t < go_at:
			var k := fmod(t, STEP) / STEP
			var f: float = 1 - M.seg(k, 0.06, 0.97)
			var head: float = TOP + M.TAU * (1 - f)
			if f > 0.01 and f < 0.99 and Rg.chance(0.7):
				var hx: float = M.cos(head) * RAD
				var hy: float = M.sin(head) * RAD
				var tx := -M.sin(head)
				var ty := M.cos(head)
				var po: float = Rg.range(-0.4, 1)
				var sp: float = Rg.range(60, 150)
				ps.spawn(SIM.P.SPARK, hx, hy, (-tx * 0.8 + M.cos(head) * po) * sp, (-ty * 0.8 + M.sin(head) * po) * sp - 20, Rg.range(0.12, 0.28))
				if Rg.chance(0.15):
					ps.spawn(SIM.P.EMBER, hx, hy, M.cos(head) * Rg.range(5, 20), M.sin(head) * Rg.range(5, 20), Rg.range(0.4, 0.8), PAL[5], 1)
		if not went and t >= go_at:
			went = true
			lights.add(0, 0, 70, C.WHITE, 0.9, 0.18)
			lights.add(0, 0, 64, GO_PAL[5], 0.7, 0.8)
			for j in 36:
				var an: float = Rg.range(0, M.TAU)
				var sp: float = Rg.range(120, 300)
				gs.spawn(SIM.P.SPARK, M.cos(an) * RAD, M.sin(an) * RAD, M.cos(an) * sp, M.sin(an) * sp - 40, minf(Rg.range(0.18, 0.36), reach(sp, 24)))
			for j in 18:
				var an: float = Rg.range(0, M.TAU)
				var sp: float = Rg.range(30, 80)
				var r: float = Rg.range(10, 28)
				gs.spawn(SIM.P.STAR, M.cos(an) * r, M.sin(an) * r, M.cos(an) * sp, M.sin(an) * sp - 10, Rg.range(0.5, 1), Rg.pick([GO_PAL[7], GO_PAL[6], GO_PAL[5]]), Rg.range(1.5, 2.5) if Rg.chance(0.4) else 0.6)
		if t > go_at + 0.2 and t < out_at - 0.1 and Rg.chance(0.12):
			var an: float = Rg.range(0, M.TAU)
			var r: float = Rg.range(30, 46)
			gs.spawn(SIM.P.STAR, M.cos(an) * r, M.sin(an) * r * 0.8, 0, -Rg.range(4, 12), Rg.range(0.3, 0.6), Rg.pick([GO_PAL[7], GO_PAL[6]]), 1.6 if Rg.chance(0.3) else 0.6)
		if not popped and t >= out_at + 0.05:
			popped = true
			lights.add(0, 0, 40, GO_PAL[6], 0.6, 0.25)
			for j in 14:
				var an: float = (j / 14.0) * M.TAU + Rg.range(-0.15, 0.15)
				var sp: float = Rg.range(60, 130)
				gs.spawn(SIM.P.STAR, M.cos(an) * 12, M.sin(an) * 8, M.cos(an) * sp, M.sin(an) * sp * 0.8 - 10, minf(Rg.range(0.3, 0.45), end - t), Rg.pick([GO_PAL[7], GO_PAL[6], GO_PAL[5]]), 0.6 if j % 3 else Rg.range(1.3, 2))
		ps.update(dt)
		gs.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < go_at:
			var i := int(floor(t / STEP))
			var u := t - i * STEP
			var k := u / STEP
			var shk: Array = L.shake(t, 3, i * STEP, 0.22, o.seed + i)
			var sx: float = shk[0]
			var sy: float = shk[1]
			var f: float = 1 - M.seg(k, 0.06, 0.97)
			var flash := u < 0.07
			var rk := u / 0.3
			if rk < 1:
				p.ring(sx, sy, RAD + 6 + 22 * M.ease("outCubic", rk), 1.5 * (1 - rk) + 1, C.WHITE if rk < 0.3 else PAL[5], 1.3 * (1 - rk))
			timer(p, sx, sy, f, flash)
			if u < 0.035:
				p.circle(sx, sy, RAD - 3, C.WHITE)
			elif u < 0.07:
				p.ring(sx, sy, RAD - 3, 3, PAL[6])
			var s: float = size_at(u, 5, 2)
			var d: Dictionary = digits[i]
			var W: float = d.w * s
			var H: float = 7 * s
			var x0: float = sx - W / 2
			var y0: float = sy - H / 2
			var fl: float = 1.0 if u < 0.035 else (0.4 if u < 0.07 else 0.0)
			var items := []
			for lt in d.letters:
				if lt.g == null:
					continue
				items.append({ g = lt.g, x = x0 + lt.x * s, y = y0, sx = s, sy = s, flash = fl })
			L.draw_word(p, items, { fill = [PAL[4], PAL[5], PAL[6], PAL[7]], edge = C.WHITE, under = PAL[3], outline = PAL[0], ow = 2, shadow = C.scale(PAL[0], 0.5) })
			p.glow(sx, sy, 30, PAL[4], 0.22 + (0.6 * (1 - u / 0.12) if u < 0.12 else 0.0))
			p.glow(sx, sy, RAD + 8, PAL[3], 0.2 * (1 - k) + 0.08)
		else:
			var u := t - go_at
			var shk: Array = L.shake(t, 4, go_at, 0.3, o.seed + 9)
			var sx: float = shk[0]
			var sy: float = shk[1]
			var bk := u / 0.4
			if bk < 1:
				var r: float = RAD + 4 + 30 * M.ease("outCubic", bk)
				var w: float = maxf(1.0, 7 * (1 - bk))
				p.ring(0, 0, r, w, func(v: float, _ang: float) -> int: return C.WHITE if (bk < 0.2 or v > 0.6) else GO_PAL[6], 1.4 * (1 - bk))
				p.glow_ring(0, 0, r - w / 2, 8, GO_PAL[5], 0.5 * (1 - bk))
			var ik := (u - 0.05) / 0.3
			if ik > 0 and ik < 1:
				p.ring(0, 0, RAD + 22 * M.ease("outCubic", ik), 1, GO_PAL[5], 1.2 * (1 - ik))
			var rk: float = M.ease("outExpo", M.clamp(u / 0.18)) * (1 - M.ease("inQuad", M.seg(t, out_at - 0.25, out_at + 0.05)))
			for ry in rays:
				if rk <= 0.02:
					break
				var an: float = ry.a + u * 0.35
				var ca := M.cos(an)
				var sa := M.sin(an)
				var r0: float = 1 / sqrt(M.pow(ca / 40.0, 2) + M.pow(sa / 23.0, 2)) + 3 * rk
				var r1: float = r0 + ry.L * 0.7 * rk
				p.line(ca * r0, sa * r0, ca * r1, sa * r1, func(q: float, _v: float) -> int: return C.WHITE if q < 0.3 else (GO_PAL[6] if q < 0.65 else GO_PAL[5]), func(q: float, _v: float) -> float: return 1.3 if q < 0.6 else (1.3 * (1 - q)) / 0.4)
			var pu := (t - out_at) / 0.06
			if pu < 1:
				var s: float = size_at(u, 5, 3.5)
				var fl: float = 1.0 if u < 0.035 else (0.4 if u < 0.07 else 0.0)
				var throb: float = maxf(0.0, M.sin((u - 0.25) * 9)) * M.smooth(0.25, 0.35, u)
				if pu > 0:
					s = 5 * (1 + 0.25 * pu)
					fl = 1
				var W: float = word.w * s
				var H: float = 7 * s
				var x0: float = sx - W / 2
				var y0: float = sy - H / 2
				var items := []
				for lt in word.letters:
					if lt.g == null:
						continue
					items.append({ g = lt.g, x = x0 + lt.x * s, y = y0, sx = s, sy = s, slant = 1, flash = fl })
				var sh: float = M.seg(u, 0.32, 0.56)
				var shine = x0 - 8 + (W + 22) * M.ease("inOutSine", sh) if (sh > 0 and sh < 1) else null
				L.draw_word(p, items, { fill = [GO_PAL[4], GO_PAL[5], GO_PAL[6], GO_PAL[7]], edge = C.WHITE, under = GO_PAL[3], outline = GO_PAL[0], ow = 2, shadow = C.scale(GO_PAL[0], 0.5), shine = shine, shineY = y0, glint = GO_PAL[6] })
				p.glow(sx, sy, 46, GO_PAL[5], 0.25 + 0.15 * throb + (0.7 * (1 - u / 0.12) if u < 0.12 else 0.0))
			else:
				var k := (t - out_at - 0.06) / 0.22
				if k > 0 and k < 1:
					p.ring(0, 0, 8 + 26 * M.ease("outCubic", k), 1, C.WHITE if k < 0.4 else GO_PAL[6], 1.3 * (1 - k))
		ps.draw(p)
		gs.draw(p)
		lights.draw(p)
