const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const SH = preload("res://addons/pixelfx/core/shapes.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "EMP blast",
	desc = "A disc charge ticks, pops white, and a bubble of rolling scanlines swells out with arcs crawling its skin; it strobes, tears and shorts out into falling dead pixels.",
	tags = ["scifi", "emp", "pulse", "shockwave", "electric", "grenade", "glitch", "one-shot"],
	size = Vector2i(152, 116),
	origin = Vector2i(76, 84),
	duration = 3.2,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0d0820", "#1c1658", "#2d2aa0", "#3f55e8", "#5a8eff", "#9cc4ff", "#dceaff", "#ffffff"],
		fringe = "#ff5ad8",
		radius = 56,
		seed = 33,
	},
}

const POP := 0.42
const GROW := 0.32
const STROBE := 1.25
const BREAK := 1.58

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/scifi/emp-blast.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const SH = preload("res://addons/pixelfx/core/shapes.gd")
	const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

	var PAL: Array
	var F: int
	var RM: float
	var SEED
	var R
	var ps
	var lights
	var arcs := []
	var dead := []
	var t := 0.0
	var popped := false
	var broke := false
	var next_arc := 0.0
	var star := []
	var star_at := -1

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		F = C.hex(o.fringe)
		RM = o.radius
		SEED = o.seed
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]], haze = PAL[5] })
		lights = SIM.Lights.new()

	func radius() -> float:
		if t < SELF.POP:
			return 0.0
		return RM * (0.12 + 0.88 * M.ease("outExpo", M.clamp((t - SELF.POP) / SELF.GROW))) * (1.0 + 0.04 * M.clamp((t - SELF.POP - SELF.GROW) / 0.8))

	func off() -> bool:
		return t > SELF.STROBE and t < SELF.BREAK and RNG.rand(SEED, int(floor(t * 30.0))) < 0.2 + 0.5 * ((t - SELF.STROBE) / (SELF.BREAK - SELF.STROBE))

	func charge(p) -> void:
		if t >= SELF.POP:
			return
		var k: float = t / SELF.POP
		var r: float = 1.0 + 3.2 * k * k
		var tick: bool = M.sin(M.TAU * (2.0 * t + 10.0 * t * t)) > 0.0
		p.circle(0, -7, r + 1, PAL[4])
		p.circle(0, -7, r, C.WHITE if tick else PAL[6])
		var f := int(floor(t * 30.0))
		var rr = RNG.Rng.new(SEED * 97 + f)
		var i := 0
		while i < 1 + int(floor(k * 3.0)):
			var a: float = rr.range(0, M.TAU)
			var l: float = r + 2.0 + (rr.range(2, 6) * k)
			LIB.stroke_arc(p, SH.bolt(rr, M.cos(a) * r, -7.0 + M.sin(a) * r, M.cos(a) * l, -7.0 + M.sin(a) * l, { jag = 0.4, depth = 2 }), [PAL[2], PAL[5], PAL[4]], 0.7, 0.5)
			i += 1
		p.glow(0, -7, 8 + 16 * k, PAL[4], 0.4 + 0.5 * k * (1.0 if tick else 0.6))

	func bubble(p, near: bool) -> void:
		var r: float = radius()
		if r <= 1.0 or t >= SELF.BREAK or off():
			return
		var age: float = t - SELF.POP
		var slot := int(floor(t * 30.0))
		var roll: float = age * 40.0
		var ry: float = r * 0.16
		var tears := {}
		var i := 0
		while i < 2 + (4 if t > SELF.STROBE else 0):
			tears[int(floor(-RNG.rand(SEED, slot, i) * r))] = (-1 if RNG.rand(SEED, slot, i, 1.0) < 0.5 else 1) * (2 + int(floor(RNG.rand(SEED, slot, i, 2.0) * 4.0)))
			i += 1
		var y := int(floor(-r))
		var y_end := int(ceil(ry))
		var x_start := int(floor(-r))
		var x_end := int(ceil(r))
		var used_nat := false
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and y <= y_end:
			var nat = p._get_nat()
			if nat != null:
				var shifts := PackedInt32Array()
				shifts.resize(y_end - y + 1)
				for ty_k in tears:
					var idx_s: int = int(ty_k) - y
					if idx_s >= 0 and idx_s < shifts.size():
						shifts[idx_s] = int(tears[ty_k])
				var pal_i := PackedInt32Array()
				pal_i.resize(PAL.size())
				for pi_i in PAL.size():
					pal_i[pi_i] = int(PAL[pi_i])
				nat.scifi_emp_dome(p.C, pal_i, shifts, PackedInt32Array([p.w, p.h, p.ox, p.oy, y, y_end, x_start, x_end, int(F), int(C.WHITE), 1 if near else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, r, ry, roll]))
				if near:
					for ty_k in tears:
						var ty_i: int = int(ty_k)
						if ty_i >= y and ty_i <= y_end and int(tears[ty_k]) != 0:
							p.glow_line(-r, ty_i, r, ty_i, 4, PAL[5], 0.3)
				used_nat = true
		while not used_nat and y <= y_end:
			var shift: int = tears.get(y, 0)
			var x := int(floor(-r))
			while x <= int(ceil(r)):
				var sx: float = x - shift
				var d: float = sqrt(M.pow(sx + 0.5, 2.0) + M.pow((y + 0.5) if y < 0 else 0.0, 2.0)) / r
				if d > 1.0:
					if near and y < 0 and d < 1.0 + 1.4 / r and (x + y) % 2 == 0:
						p.px(x, y, F)
					x += 1
					continue
				if y >= 0:
					var e: float = sqrt(M.pow((sx + 0.5) / r, 2.0) + M.pow((y + 0.5) / ry, 2.0))
					if e > 1.0 or e < 0.92 or (y > 0) != near:
						x += 1
						continue
					p.px(x, y, PAL[6] if e > 0.97 else PAL[4])
					x += 1
					continue
				if not near:
					x += 1
					continue
				var rim: float = M.pow(d, 6.0)
				var line: bool = LIB.jmod(y - roll, 4.0) < 1.0
				var band: bool = LIB.jmod(y - roll * 0.5, 22.0) < 4.0
				if d > 0.965:
					p.px(x, y, C.WHITE if shift != 0 else (C.WHITE if -y > r * 0.55 and sx < 0.0 else PAL[6]))
				elif d > 0.93:
					p.px(x, y, PAL[4])
				elif shift != 0:
					p.px(x, y, F if absf(sx) > r * 0.8 else (PAL[6] if (x & 1) != 0 else PAL[5]))
				else:
					p.blend(x + 0.5, y + 0.5, PAL[6] if line and band else (PAL[5] if line else (PAL[4] if band else PAL[3])), 0.06 + 0.42 * rim + (0.14 + 0.24 * rim if line else 0.0) + (0.16 if band else 0.0))
				x += 1
			if shift != 0 and near:
				p.glow_line(-r, y, r, y, 4, PAL[5], 0.3)
			y += 1
		if near:
			var a := 0.15
			while a < PI - 0.1:
				p.glow(M.cos(a) * r, -M.sin(a) * r, 8, PAL[4], 0.12)
				a += 0.35
			var i2 := 0
			while i2 < 3:
				var kk: float = RNG.rand(SEED, slot, i2, 7.0)
				if kk > 0.5:
					i2 += 1
					continue
				var aa: float = RNG.rand(SEED, slot, i2, 8.0) * PI
				var dd: float = RNG.rand(SEED, slot, i2, 9.0) * r * 0.85
				var bx := int(M.jround(M.cos(aa) * dd))
				var by := int(M.jround(-M.sin(aa) * dd))
				p.rect(bx, by, 2 + int(floor(kk * 8.0)), 1 + int(floor(kk * 4.0)), C.WHITE if kk < 0.2 else PAL[5])
				i2 += 1

	func update(dt: float) -> void:
		t += dt
		if t < SELF.POP - 0.05 and R.chance(0.6):
			var a: float = R.range(-PI, 0)
			var dist: float = R.range(16, 40)
			var T: float = R.range(0.14, 0.22)
			var v: float = (dist * 3.0) / (M.exp(3.0 * T) - 1.0)
			ps.spawn(SIM.P.STREAK, M.cos(a) * dist, -5.0 + M.sin(a) * dist * 0.7, -M.cos(a) * v, -M.sin(a) * v * 0.7, T, PAL[6] if R.chance(0.5) else PAL[5])
		var sa: float = t - SELF.POP
		var sf := int(floor(t * 30.0))
		if sa >= 0.0 and sa < 0.26 and sf != star_at:
			star_at = sf
			var ln: float = M.ease("outBack", sa / 0.05, 2.0) if sa < 0.05 else 1.0 - (sa - 0.05) / 0.26
			star = []
			for i in 7:
				var a: float = -PI + (i / 6.0) * PI + RNG.rand(SEED, i, 3) * 0.3 - 0.15 + R.range(-0.1, 0.1)
				var L: float = (20.0 + 16.0 * RNG.rand(SEED, i, 5)) * maxf(0.15, ln)
				star.append(SH.bolt(R, 0, -7, M.cos(a) * L, minf(-1.0, -7.0 + M.sin(a) * L), { jag = 0.28, depth = 4 }))
		if sa >= 0.26:
			star = []
		if t >= SELF.POP and not popped:
			popped = true
			for i in 16:
				var a: float = R.range(-PI, 0)
				var sp: float = R.range(50, 150)
				ps.spawn(SIM.P.MOTE, 0, -7, M.cos(a) * sp, M.sin(a) * sp, R.range(0.3, 0.6), R.pick([C.WHITE, PAL[6], PAL[5]]), 0.8)
			lights.add(0, -20, 72, PAL[4], 0.9, 0.5)
			lights.add(0, -7, 30, C.WHITE, 0.9, 0.12)
			for i in 60:
				var a: float = R.range(-PI, 0)
				var sp: float = R.range(90, 220)
				ps.spawn(SIM.P.SPARK, 0, -7, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.6))
			for i in 6:
				ps.spawn(SIM.P.SMOKE, R.range(-3, 3), -4, R.range(-12, 12), -R.range(10, 24), R.range(1, 1.6), C.hex("#3c3a52"), R.range(2.5, 4), R.range(0.05, 0.3))
		if popped and not broke and t >= next_arc:
			next_arc = t + (R.range(0.02, 0.05) if t > SELF.STROBE else R.range(0.05, 0.11))
			var r: float = radius()
			var a0: float = R.range(0.1, PI - 0.1)
			var a1: float = a0 + R.sign_r() * R.range(0.25, 0.6)
			var rr: float = r * R.range(0.92, 1)
			arcs.append({ t = t, pts = SH.bolt(R, M.cos(a0) * rr, -M.sin(a0) * rr, M.cos(a1) * rr, -maxf(0.05, M.sin(a1)) * rr, { jag = 0.3, depth = 4 }), life = R.range(0.05, 0.1) })
			if R.chance(0.35):
				ps.spawn(SIM.P.SPARK, M.cos(a1) * rr, -maxf(0.05, M.sin(a1)) * rr, R.range(-80, 80), R.range(-90, 10), R.range(0.15, 0.3))
		if t >= SELF.BREAK and not broke:
			broke = true
			var r: float = radius()
			lights.add(0, -r * 0.4, r * 1.3, PAL[5], 0.8, 0.3)
			for i in 70:
				var a: float = R.range(0.05, PI - 0.05)
				var dist: float = r * R.range(0.6, 1)
				dead.append({ x = M.cos(a) * dist, y = -M.sin(a) * dist, vx = M.cos(a) * R.range(5, 25), vy = -R.range(0, 20), life = R.range(0.4, 1), max = 1.0, s = 2 if R.chance(0.3) else 1, c = R.pick([C.WHITE, PAL[6], PAL[5], PAL[4]]), ph = R.range(0, 9) })
			for i in 6:
				var a0: float = R.range(0.1, PI - 0.1)
				var a1: float = a0 + R.range(-0.5, 0.5)
				arcs.append({ t = t, pts = SH.bolt(R, M.cos(a0) * r, -M.sin(a0) * r, M.cos(a1) * r * 0.6, -maxf(0.05, M.sin(a1)) * r * 0.6, { jag = 0.35, depth = 4 }), life = 0.1 })
			for i in 8:
				ps.spawn(SIM.P.SMOKE, R.range(-3, 3), -4, R.range(-6, 6), -R.range(8, 18), R.range(0.8, 1.2), C.hex("#2f2c3c"), R.range(2, 3.4), R.range(0, 0.35))
		if broke and t < SELF.META.duration - 0.8 and R.chance(0.05):
			ps.spawn(SIM.P.SPARK, R.range(-3, 3), -3, R.range(-60, 60), -R.range(40, 120), R.range(0.15, 0.3))
		var ia := arcs.size() - 1
		while ia >= 0:
			if t - arcs[ia].t > arcs[ia].life:
				arcs.remove_at(ia)
			ia -= 1
		var id := dead.size() - 1
		while id >= 0:
			var d = dead[id]
			d.life -= dt
			if d.life <= 0.0:
				dead.remove_at(id)
			else:
				d.vy += 60.0 * dt
				d.x += d.vx * dt
				d.y = minf(-1.0, d.y + d.vy * dt)
			id -= 1
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t: float, _o: Dictionary) -> void:
		bubble(p, false)
		ps.draw(p, "back")

	func draw(p, _t: float, _o: Dictionary) -> void:
		charge(p)
		bubble(p, true)
		var a: float = t - SELF.POP
		if a >= 0.0 and a < 0.06:
			p.circle(0, -7, 12.0 * (1.0 - a / 0.06) + 3.0, PAL[6])
			p.circle(0, -7, 9.0 * (1.0 - a / 0.06) + 1.0, C.WHITE)
		if a >= 0.0 and a < 0.4:
			var kk: float = a / 0.4
			var rr: float = 6.0 + (RM + 14.0) * M.ease("outCubic", kk)
			SIM.band(p, 0, 0, rr, 0.16, maxf(1.0, 3.0 * (1.0 - kk)), 1.2 - kk, [PAL[3], PAL[5], PAL[6], C.WHITE], null, kk < 0.3)
		if a >= 0.0 and a < 0.16:
			SIM.sparkle(p, 0, -7, 10.0 * (1.0 - a / 0.16), PAL[6], PAL[5], 0.6)
		for b in star:
			LIB.stroke_arc(p, b, [PAL[3], PAL[6], PAL[5]], 1.0 - (t - SELF.POP) / 0.3, 1.3)
		for c in arcs:
			LIB.stroke_arc(p, c.pts, [PAL[2], PAL[5], PAL[4]], 1.0 - (t - c.t) / (c.life + 0.03), 0.8)
		for d in dead:
			if M.sin(t * 40.0 + d.ph) < -0.3 and d.life < 0.6:
				continue
			p.rect(d.x, d.y, d.s, d.s, d.c if d.life > 0.5 else PAL[3])
		ps.draw(p, "front")
		lights.draw(p)
