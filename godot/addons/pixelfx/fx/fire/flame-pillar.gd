const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Flame pillar",
	desc = "The floor cracks and glows, a column of fire erupts white-hot and roars, spewing embers and shedding flame, then collapses into rolling smoke.",
	tags = ["fire", "pillar", "eruption", "spell", "ground", "one-shot"],
	size = Vector2i(184, 256),
	origin = Vector2i(92, 232),
	duration = 5.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		stone = "#4a3f69",
		height = 140,
		seed = 5,
	},
}

const ERUPT := 0.55
const RISE := 0.12
const FALL := 1.95
const GONE := 2.45
static var SOOT: int = C.hex("#0d0a12")
static var OUTLINE: int = C.hex("#1a1422")
static var WARM: int = C.rgb(255, 176, 96)

static func stone(c) -> Dictionary:
	var col: int = C.hex(c)
	return {
		light = C.mix(C.scale(col, 1.35), C.WHITE, 0.08),
		body = col,
		shade = C.scale(col, 0.64),
		dust = C.mix(C.scale(col, 1.2), C.rgb(150, 140, 150), 0.3),
	}

static func rock(p, b: Dictionary, st: Dictionary) -> void:
	var r: float = 0.6 + b.s * 0.75
	var fade := minf(1.0, b.life / 0.5)
	var lx: float = M.cos(b.a) * r * 0.4
	var ly: float = M.sin(b.a) * r * 0.4
	p.shade(b.x - r - 1, b.y - r - 1, b.x + r + 1, b.y + r + 1, func(x: float, y: float, o) -> void:
		var dx: float = x - b.x
		var dy: float = y - b.y
		var d := sqrt(dx * 1.15 * (dx * 1.15) + dy * dy)
		if d > r + 0.9:
			return
		var lit: float = dx * lx + dy * ly
		o.c = OUTLINE if d > r else (st.light if lit < -0.4 else (st.shade if lit > 0.6 else st.body))
		o.a = fade)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/fire/flame-pillar.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

	var H: Array
	var HMAX: float
	var st: Dictionary
	var R
	var ps
	var bits
	var lights
	var GLOW: int
	var S = 0
	var cracks := []
	var strands := []
	var t := 0.0
	var erupted := false
	var fell := false

	func _init(o: Dictionary) -> void:
		H = LIB.hot_first(C.fit(o.palette, 9))
		HMAX = o.height
		st = SELF.stone(o.stone)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [H[1], H[2], H[4], H[5]] })
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		GLOW = C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
		S = o.seed * 13
		for i in 9:
			var a: float = (float(i) / 9.0) * M.TAU + R.range(-0.25, 0.25)
			var pts: Array = _crack(R.range(-1.0, 1.0), R.range(-0.3, 0.3), a, R.range(20.0, 40.0), R.range(0.0, 0.16), 1)
			var j: int = 3 + R.int_r(0.0, pts.size() - 6)
			if pts.size() > 8:
				_crack(pts[j][0], pts[j][1], a + R.sign_r() * R.range(0.5, 1.0), R.range(6.0, 14.0), 0.18 + R.range(0.0, 0.15), 0)
		for i in 7:
			var so: float = (RNG.rand(i, S, 1) - 0.5) * 1.4
			var sw: float = 0.05 + RNG.rand(i, S, 2) * 0.06
			var sf: float = 1.0 + RNG.rand(i, S, 3) * 2.0
			strands.append({ o = so, w = sw, f = sf })

	func _crack(x: float, y: float, a: float, len: float, t0: float, w: int) -> Array:
		var pts := [[x, y]]
		var d := 0.0
		while d < len:
			a += R.range(-0.55, 0.55)
			x += M.cos(a) * 2.0
			y += M.sin(a) * 0.76
			pts.append([x, y])
			d += 2.0
		cracks.append({ pts = pts, t0 = t0, grow = R.range(0.22, 0.36), w = w })
		return pts

	func height(tt: float) -> float:
		if tt < SELF.ERUPT:
			return 0.0
		if tt < SELF.ERUPT + SELF.RISE:
			return HMAX * M.ease("outCubic", (tt - SELF.ERUPT) / SELF.RISE)
		if tt < SELF.FALL:
			return HMAX * (1.0 + 0.05 * M.noise(tt * 3.0, S))
		return HMAX * (1.0 - M.ease("inQuad", M.clamp((tt - SELF.FALL) / (SELF.GONE - SELF.FALL))))

	func width(tt: float) -> float:
		if tt < SELF.ERUPT:
			return 0.0
		if tt < SELF.FALL:
			return 12.0 * (1.0 + 0.45 * M.exp(-(tt - SELF.ERUPT) * 7.0)) * (0.94 + 0.06 * M.noise(tt * 9.0, S + 1))
		return 12.0 * (1.0 - M.smooth(SELF.FALL, SELF.GONE, tt)) + 1.5 * (1.0 - M.smooth(SELF.GONE - 0.1, SELF.GONE, tt))

	func heat(tt: float) -> float:
		return M.smooth(0, SELF.ERUPT, tt) * 0.75 + 0.25 * M.smooth(SELF.ERUPT - 0.05, SELF.ERUPT + 0.1, tt) - M.smooth(SELF.GONE - 0.3, SELF.META.duration - 0.6, tt) * 1.05

	func column(p) -> void:
		var h := height(t)
		var w0 := width(t)
		if h < 1 or w0 < 0.3:
			return
		if t < SELF.FALL + 0.25:
			var k: float = M.clamp(w0 / 12.0)
			var NZ := func(rate: float, seed, off: float) -> float:
				return M.noise(t * rate + off, seed)
			for i in 5:
				var n: int = (S + i) * 17
				var dx: float = (i - 2) * w0 * 0.4
				var th: float = (12.0 + 12.0 * (0.5 + 0.5 * M.noise(t * 3.3 + i, n))) * k * (1.2 if i == 2 else (0.6 if i % 4 == 0 else 0.9))
				LIB.flame_tongue(p, dx + M.noise(t * 2.0, n + 2) * 1.5, -h + 12.0, th, 3.4 * k * (0.7 if i % 4 == 0 else 1.0), -dx * 0.3 + M.noise(t * 2.2, n + 1) * 3.0, NZ, n, H, LIB.LAYERS, 0.5, 1.1, t, 0.0)
		var lvlC := PackedInt32Array([H[0], H[1], H[2], H[3], H[4], H[5], H[6], H[7]])
		var sn_cnt := strands.size()
		var s_off := PackedFloat64Array()
		var s_wid := PackedFloat64Array()
		s_off.resize(sn_cnt)
		s_wid.resize(sn_cnt)
		for si in sn_cnt:
			var sd: Dictionary = strands[si]
			var so: float = sd.o
			s_off[si] = so + 0.06 * sin(t * float(sd.f) * 3.0 + so * 9.0)
			s_wid[si] = sd.w
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var sp_ly: int = nat.kfa_flame_pillar_column(p.C, p.L, p.frame.light_x0, p.frame.light_x1, lvlC, s_off, s_wid, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(GLOW), sn_cnt]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, h, w0]))
				LIB._merge_ly(p, sp_ly)
				return
		var t_fr := int(floor(t * 20.0))
		var inv_w0: float = 1.0 / w0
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
		var y := 0
		while y >= -h:
			var v: float = float(-y) / h
			var cx: float = M.noise(-y * 0.04 + t * 1.6, S + 2) * 1.6 * v
			var f0: float = maxf(0.0, 1.0 - float(-y) / 12.0)
			var foot: float = 1.0 + 0.7 * f0 * f0
			var top: float = 1.0 - M.smooth(0.82, 1.0, v) * 0.7
			var wl: float = w0 * foot * top * (1.0 + 0.65 * pow(maxf(0.0, M.noise(y * 0.2 + t * 8.0, S + 3)), 1.5))
			var wr: float = w0 * foot * top * (1.0 + 0.65 * pow(maxf(0.0, M.noise(y * 0.2 + t * 8.0, S + 4)), 1.5))
			var pulse := 1 if fmod(-y * 0.032 + t * 3.6, 1.0) < 0.09 else 0
			var x := int(floor(cx - wl * 1.15))
			var x1 := int(ceil(cx + wr * 1.15))
			if direct:
				var sy: int = int(floor(pty + float(y) + 0.5))
				var ry: int = sy - poy
				if ry >= 0 and ry < ph_h:
					var row: int = ry * pw
					var by_m: int = (sy & 3) << 2
					var inv_wl: float = 1.0 / wl
					var inv_wr: float = 1.0 / wr
					while x <= x1:
						var dx: float = x + 0.5 - cx
						var q: float = (-dx * inv_wl) if dx < 0.0 else (dx * inv_wr)
						if q <= 1.15:
							var lvl := 0 if q < 0.12 else (1 if q < 0.26 else (2 if q < 0.42 else (3 if q < 0.56 else (4 if q < 0.7 else (5 if q < 0.84 else (6 if q < 0.96 else 7))))))
							var dxw: float = dx * inv_w0
							for si in sn_cnt:
								if absf(dxw - s_off[si]) < s_wid[si]:
									lvl = maxi(0, lvl - 1)
							lvl = maxi(0, lvl - pulse)
							if not (lvl == 7 and RNG.rand(x, y, t_fr) < 0.5):
								var sx: int = int(floor(ptx + (float(x) + 0.5) * pfx))
								var rx: int = sx - pox
								if rx >= 0 and rx < pw:
									if fd >= 1.0 or fd > bayer[by_m | (sx & 3)]:
										cbuf[row + rx] = lvlC[lvl]
						x += 1
			else:
				while x <= x1:
					var dx: float = x + 0.5 - cx
					var q: float = absf(dx) / (wl if dx < 0 else wr)
					if q <= 1.15:
						var lvl := 0 if q < 0.12 else (1 if q < 0.26 else (2 if q < 0.42 else (3 if q < 0.56 else (4 if q < 0.7 else (5 if q < 0.84 else (6 if q < 0.96 else 7))))))
						var dxw: float = dx * inv_w0
						for si in sn_cnt:
							if absf(dxw - s_off[si]) < s_wid[si]:
								lvl = maxi(0, lvl - 1)
						lvl = maxi(0, lvl - pulse)
						if not (lvl == 7 and RNG.rand(x, y, t_fr) < 0.5):
							p.px(x, y, lvlC[lvl])
					x += 1
			if y % 12 == 0:
				p.glow(cx, y, w0 * 2.4 + 8.0, GLOW, 0.28 * clampf(w0 / 12.0, 0.0, 1.0))
			y -= 1
		p.glow(0, -h * 0.45, 92, GLOW, 0.3 * clampf(w0 / 12.0, 0.0, 1.0))

	func cracks_draw(p) -> void:
		var k := heat(t)
		if k <= -0.05:
			return
		for c in cracks:
			var n: int = int(floor(c.pts.size() * M.clamp((t - c.t0) / c.grow)))
			var i := 1
			while i < n:
				var u: float = float(i) / c.pts.size()
				var hot: float = k * (1.0 - 0.45 * u)
				var p0: Array = c.pts[i - 1]
				var p1: Array = c.pts[i]
				var x0: float = p0[0]
				var y0: float = p0[1]
				var x1: float = p1[0]
				var y1: float = p1[1]
				if hot < 0:
					var a: float = 1.0 + hot * 3.0
					if a > 0:
						p.line(x0, y0, x1, y1, SELF.SOOT, a)
					i += 1
					continue
				var col: int
				if hot > 0.85:
					col = H[1]
				elif hot > 0.65:
					col = H[2]
				elif hot > 0.45:
					col = H[4]
				elif hot > 0.25:
					col = H[5]
				elif hot > 0.1:
					col = H[6]
				else:
					col = H[7]
				if c.w != 0 and i < c.pts.size() * 0.5 and hot > 0.2:
					p.line(x0, y0 + 1, x1, y1 + 1, H[5] if hot > 0.6 else H[6])
					p.line(x0, y0 - 1, x1, y1 - 1, H[7])
				p.line(x0, y0, x1, y1, col)
				if i % 2 == 0:
					p.glow(x1, y1, 5.0 + 7.0 * hot, GLOW, 0.3 * hot)
				i += 1
		if k > 0:
			LIB.floor_light(p, 0, 0.5, 44, 8, GLOW, 0.35 * k)

	func update(dt: float) -> void:
		t += dt
		if t < SELF.ERUPT and R.chance(0.6 * dt * 60.0 * M.smooth(0.15, SELF.ERUPT, t)):
			ps.spawn(SIM.P.FIRE, R.range(-5.0, 5.0), -1.0, R.range(-6.0, 6.0), -R.range(20.0, 45.0), R.range(0.15, 0.3), 0, R.range(1.0, 2.2))
		if t < SELF.ERUPT and R.chance(0.5 * dt * 60.0 * M.smooth(0.0, SELF.ERUPT, t)):
			var c: Dictionary = R.pick(cracks)
			var i: int = R.int_r(0.0, floorf(c.pts.size() * M.clamp((t - c.t0) / c.grow)) - 1.0)
			if i >= 0:
				var pt: Array = c.pts[i]
				if R.chance(0.5):
					ps.spawn(SIM.P.FIRE, pt[0], pt[1] - 1.0, R.range(-5.0, 5.0), -R.range(15.0, 35.0), R.range(0.15, 0.3), 0, R.range(0.8, 1.6))
				else:
					ps.spawn(SIM.P.EMBER, pt[0], pt[1] - 1.0, R.range(-15.0, 15.0), -R.range(30.0, 70.0), R.range(0.5, 1.0), H[3], 1.0)
		if not erupted and t >= SELF.ERUPT:
			erupted = true
			lights.add(0, -40, 90, SELF.WARM, 0.7, 0.6)
			lights.add(0, -8, 44, C.WHITE, 0.7, 0.1)
			for i in 70:
				var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
				var sp: float = R.range(100.0, 260.0)
				ps.spawn(SIM.P.SPARK, R.range(-4.0, 4.0), -2.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.7))
			for i in 18:
				var bx: float = R.range(-6.0, 6.0)
				var bvx: float = R.range(-110.0, 110.0)
				var bvy: float = -R.range(150.0, 330.0)
				var blife: float = R.range(1.6, 2.4)
				var ba: float = R.range(0.0, M.TAU)
				var bva: float = R.range(-16.0, 16.0)
				var bs: int = R.int_r(1.0, 3.0)
				bits.add({ kind = SIM.B.CHUNK, x = bx, y = -2.0, vx = bvx, vy = bvy, g = 1.0, drag = 0.4, bounce = 0.3, life = blife, a = ba, va = bva, s = bs })
			for i in 60:
				var a: float = -PI / 2.0 + R.range(-0.9, 0.9)
				var sp: float = R.range(80.0, 260.0)
				ps.spawn(SIM.P.GRIT, R.range(-5.0, 5.0), -1.0, M.cos(a) * sp, M.sin(a) * sp, R.range(1.0, 1.8), R.pick([st.light, st.body, st.body, st.shade]), 2.0 if R.chance(0.4) else 1.0)
			for i in 14:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.SMOKE, s * R.range(2.0, 10.0), -R.range(1.0, 4.0), s * R.range(40.0, 110.0), -R.range(2.0, 10.0), R.range(1.0, 1.8), st.dust, R.range(4.0, 7.0), R.range(0.0, 0.06), SIM.PF.BIG)
		var h := height(t)
		var w := width(t)
		if t > SELF.ERUPT and t < SELF.GONE and h > 4:
			if R.chance(0.9 * dt * 60.0):
				var s: int = R.sign_r()
				var y: float = -R.range(4.0, h * 0.9)
				ps.spawn(SIM.P.FIRE, s * w * R.range(0.7, 1.1), y, s * R.range(15.0, 40.0), -R.range(30.0, 70.0), R.range(0.25, 0.5), 0, R.range(1.6, 3.2), 0.0, SIM.PF.SMOKES if R.chance(0.35) else 0)
			if R.chance(0.7 * dt * 60.0):
				ps.spawn(SIM.P.FIRE, R.range(-w, w), -h + R.range(0.0, 6.0), R.range(-20.0, 20.0), -R.range(30.0, 80.0), R.range(0.35, 0.7), 0, R.range(3.0, 5.5), 0.0, (SIM.PF.SMOKES | (SIM.PF.BIG if t < SELF.FALL - 0.3 else 0)) if R.chance(0.6) else 0)
			if t < SELF.FALL and R.chance(0.5 * dt * 60.0):
				ps.spawn(SIM.P.EMBER, R.range(-w, w) * 0.6, -h + 4.0, R.range(-60.0, 60.0), -R.range(50.0, 110.0), R.range(0.7, 1.3), H[3], 2.0 if R.chance(0.2) else 1.0)
		if t >= SELF.FALL and not fell:
			fell = true
		if fell and t < SELF.GONE - 0.1 and R.chance(1.6 * dt * 60.0):
			ps.spawn(SIM.P.FIRE, R.range(-w - 2.0, w + 2.0), -h - R.range(0.0, 8.0), R.range(-30.0, 30.0), -R.range(10.0, 50.0), R.range(0.4, 0.75), 0, R.range(3.5, 6.5), 0.0, SIM.PF.SMOKES)
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 3:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(8.0, 35.0), -R.range(2.0, 18.0), R.range(0.3, 0.6), st.dust, R.range(1.3, 2.6))
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		cracks_draw(p)
		LIB.sim_draw(p, ps, H, "back")
		var k: float = (t - SELF.ERUPT) / 0.45
		if k > 0 and k < 1:
			SIM.band(p, 0, 0.5, 84.0 * M.ease("outCubic", k), 0.18, maxf(1.0, 4.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, H[4], H[1]], func(g: float) -> bool: return M.sin(g) < 0)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		column(p)
		var nb: int = bits.list.size()
		if nb > 0:
			var used_nat_r := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var bx := PackedFloat64Array()
					var by := PackedFloat64Array()
					var ba := PackedFloat64Array()
					var bs := PackedFloat64Array()
					var bl := PackedFloat64Array()
					bx.resize(nb)
					by.resize(nb)
					ba.resize(nb)
					bs.resize(nb)
					bl.resize(nb)
					for bi in nb:
						var bd: Dictionary = bits.list[bi]
						bx[bi] = float(bd.x)
						by[bi] = float(bd.y)
						ba[bi] = float(bd.a)
						bs[bi] = float(bd.s)
						bl[bi] = float(bd.life)
					nat.kfa_fire_rock_batch(p.C, bx, by, ba, bs, bl, PackedInt32Array([nb, p.w, p.h, p.ox, p.oy, int(SELF.OUTLINE), int(st.light), int(st.body), int(st.shade)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade]))
					used_nat_r = true
			if not used_nat_r:
				for b in bits.list:
					SELF.rock(p, b, st)
		LIB.sim_draw(p, ps, H, "front")
		var k: float = (t - SELF.ERUPT) / 0.45
		if k > 0 and k < 1:
			SIM.band(p, 0, 0.5, 84.0 * M.ease("outCubic", k), 0.18, maxf(1.0, 4.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, H[4], H[1]], func(g: float) -> bool: return M.sin(g) >= 0, k < 0.15)
		var f: float = (t - SELF.ERUPT) / 0.08
		if f > 0 and f < 1:
			p.ellipse(0, -2, 16 * (1.0 - f * 0.3), 6, H[2])
			p.ellipse(0, -3, 11 * (1.0 - f * 0.3), 4, C.WHITE if f < 0.5 else H[1])
		lights.draw(p)