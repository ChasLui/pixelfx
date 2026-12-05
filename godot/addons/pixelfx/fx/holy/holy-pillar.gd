extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

const META := {
	name = "Holy pillar",
	desc = "Light breaks through from above: a sun opens at the top and a fan of shafts converges on the mark, pulsing, while a sigil burns on the floor; then the fan folds shut.",
	tags = ["holy", "pillar", "light", "rays", "aoe", "sigil", "ground", "one-shot"],
	size = Vector2i(192, 232),
	origin = Vector2i(96, 204),
	duration = 3.5,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"], shafts = 7, seed = 3 },
}

const TOP := -204.0
const PY := -1.0
const SUN := TOP + 38.0
const SY := 0.24
const RX := 26.0
const OPEN := 0.3
const HIT := 0.66
const FOLD := 2.05
const SHUT := 2.45
const LIFT := 2.75
const DMAX := PY - TOP

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/holy/holy-pillar.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/holy/_lib.gd")

	const TOP := -204.0
	const PY := -1.0
	const SUN := TOP + 38.0
	const SY := 0.24
	const RX := 26.0
	const OPEN := 0.3
	const HIT := 0.66
	const FOLD := 2.05
	const SHUT := 2.45
	const LIFT := 2.75
	const DMAX := PY - TOP

	var PAL: Array
	var _pal_p: PackedInt32Array
	var _mt_f := PackedFloat64Array()
	var _sh_f := PackedFloat64Array()
	var WING: Array
	var R
	var ps
	var lights
	var feathers
	var shafts := []
	var motes := []
	var row := PackedFloat32Array()
	var core := PackedByteArray()
	var t := 0.0
	var hit := false
	var shut := false
	var glinted := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		_pal_p = PackedInt32Array(PAL)
		var N := maxi(3, int(o.shafts))
		R = RNG.Rng.new(o.seed)
		var mid := (N - 1) / 2.0
		WING = [PAL[2], PAL[3], PAL[4], PAL[5], PAL[6], C.WHITE]
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, PAL[6], PAL[5], PAL[3]] })
		lights = SIM.Lights.new()
		feathers = LIB.Feathers.new(R, 0.0)
		for i in N:
			var off := i - mid
			var far := absf(off) / mid
			var th: float = off * (0.4 / mid) + R.range(-0.02, 0.02)
			var spread: float = R.range(0.05, 0.085) * (1.0 - far * 0.25)
			var b: float = (1.0 - far * 0.35) * R.range(0.8, 1.0)
			var ph: float = R.range(0.0, 1.0)
			shafts.append({ th = th, spread = spread, b = b, ph = ph, far = far })
		for i in 72:
			motes.append({ x = R.range(-80.0, 80.0), y = R.range(0.0, 1.0), v = R.range(7.0, 18.0), amp = R.range(0.5, 2.5), f = R.range(0.6, 1.5), ph = R.range(0.0, M.TAU) })
		_mt_f.resize(motes.size() * 6)
		for mi in motes.size():
			var m: Dictionary = motes[mi]
			_mt_f[mi * 6] = float(m.x)
			_mt_f[mi * 6 + 1] = float(m.y)
			_mt_f[mi * 6 + 2] = float(m.v)
			_mt_f[mi * 6 + 3] = float(m.amp)
			_mt_f[mi * 6 + 4] = float(m.f)
			_mt_f[mi * 6 + 5] = float(m.ph)
		_sh_f.resize(shafts.size() * 5)
		for i in 6:
			var x: float = R.range(-46.0, 46.0)
			var y: float = R.range(-150.0, -100.0)
			var vx: float = R.range(-8.0, 8.0)
			var vy: float = R.range(0.0, 8.0)
			var a: float = R.range(-0.4, 0.4)
			var ln: float = R.range(7.0, 9.0)
			var wid: float = R.range(1.9, 2.3)
			var life: float = R.range(1.4, 1.7)
			var sink: float = R.range(26.0, 36.0)
			var delay: float = HIT + 0.1 + i * 0.16 + R.range(0.0, 0.08)
			feathers.add({ x = x, y = y, vx = vx, vy = vy, a = a, len = ln, wid = wid, life = life, sink = sink, back = i % 3 == 0, delay = delay })
		row.resize(192)
		core.resize(192)

	func _angle(s: Dictionary, tt: float) -> float:
		var st: float = s.far * 0.1
		var open := M.ease("outBack", M.seg(tt, OPEN + st, OPEN + st + 0.42), 1.5)
		var fold := M.ease("inOutCubic", M.seg(tt, FOLD - s.far * 0.1, SHUT))
		return s.th * open * (1.0 - fold)

	func _front_d(s: Dictionary, tt: float) -> float:
		return DMAX * (1.0 - M.ease("inQuad", M.seg(tt, OPEN + s.far * 0.06, HIT + s.far * 0.06)))

	func _lift_d(tt: float) -> float:
		return DMAX * M.ease("inQuad", M.seg(tt, SHUT + 0.05, LIFT))

	func _fade(tt: float) -> float:
		return M.smooth(OPEN, OPEN + 0.1, tt) * (1.0 - M.smooth(LIFT - 0.05, LIFT + 0.05, tt))

	func _width(s: Dictionary, d: float, tt: float) -> float:
		return (1.4 + d * s.spread) * M.lerp(1.0, 0.25, M.smooth(SHUT, LIFT, tt))

	func _pulse(s: Dictionary, d: float, tt: float) -> float:
		if tt < HIT or tt > SHUT:
			return 1.0
		var D := DMAX * (1.0 - M.fract((tt - HIT) / 0.6 + s.ph))
		return 1.0 + 0.9 * M.exp(-M.pow((d - D) / 12.0, 2.0))

	func _light_at(x: float, y: float) -> float:
		var dy := PY - y
		if dy <= 0.0:
			return 0.0
		var I := 0.0
		for s in shafts:
			var a := _angle(s, t)
			var d := dy / M.cos(a)
			var xc := M.tan(a) * dy
			var hw: float = _width(s, d, t) / 2.0 / M.cos(a)
			if d < _lift_d(t) or d < _front_d(s, t):
				continue
			var v := (x - xc) / hw
			if absf(v) < 1.0:
				I += (1.0 - v * v) * s.b
		return I * _fade(t)

	func _fan(p) -> void:
		var k := _fade(t)
		if k <= 0.0:
			return
		var lift := _lift_d(t)
		var sn := shafts.size()
		var s_ca := PackedFloat64Array()
		var s_ta := PackedFloat64Array()
		var s_fr := PackedFloat64Array()
		var s_sp := PackedFloat64Array()
		var s_b := PackedFloat64Array()
		var s_pd := PackedFloat64Array()
		s_ca.resize(sn)
		s_ta.resize(sn)
		s_fr.resize(sn)
		s_sp.resize(sn)
		s_b.resize(sn)
		s_pd.resize(sn)
		var w_scale: float = M.lerp(1.0, 0.25, M.smooth(SHUT, LIFT, t))
		var pulse_on: bool = t >= HIT and t <= SHUT
		for si in sn:
			var s: Dictionary = shafts[si]
			var a := _angle(s, t)
			s_ca[si] = cos(a)
			s_ta[si] = tan(a)
			s_fr[si] = _front_d(s, t)
			s_sp[si] = s.spread
			s_b[si] = float(s.b) * k
			var pf: float = (t - HIT) / 0.6 + float(s.ph)
			s_pd[si] = DMAX * (1.0 - (pf - floor(pf)))
		var p4: int = PAL[4]
		var p6: int = PAL[6]
		var white: int = C.WHITE
		var p6_rgb: int = p6 & 0xFFFFFF
		var p6_16: float = float((p6 >> 16) & 255)
		var p6_8: float = float((p6 >> 8) & 255)
		var p6_0: float = float(p6 & 255)
		var p4r: float = float(p4 & 255)
		var p4g: float = float((p4 >> 8) & 255)
		var p4b: float = float((p4 >> 16) & 255)
		var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
		if direct:
			var nat = p._get_nat()
			if nat != null:
				var sp: int = nat.holy_pillar_fan(p.C, p.L, p._lx0, p._lx1, s_ca, s_ta, s_fr, s_sp, s_b, s_pd, PackedInt32Array([p.w, p.h, p.ox, p.oy, sn, int(ceil(TOP)), int(PY), 1 if pulse_on else 0, p4, p6, white]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, PY, lift, w_scale]))
				if sp >= 0:
					var ly0_f := sp & 0xFFFF
					var ly1_f := sp >> 16
					if ly0_f < p.frame.light_y0:
						p.frame.light_y0 = ly0_f
					if ly1_f > p.frame.light_y1:
						p.frame.light_y1 = ly1_f
					p.frame.has_light = true
				if t > HIT - 0.05:
					p.glow(0.0, PY - 3.0, 20.0, PAL[5], 0.5 * k)
				return
		var cbuf: PackedInt32Array = p.C
		var lbuf: PackedInt32Array = p.L
		var lx0: PackedInt32Array = p.frame.light_x0
		var lx1: PackedInt32Array = p.frame.light_x1
		var pw: int = p.w
		var ph_h: int = p.h
		var pox: int = p.ox
		var poy: int = p.oy
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var fd: float = p.fade
		var lk: float = fd * p.lightK
		var bayer: PackedFloat64Array = p.BAYER
		var row_b: PackedFloat32Array = row
		var core_b: PackedByteArray = core
		var ly_min: int = ph_h
		var ly_max: int = -1
		var sx0_i: int = int(floor(ptx + (-96.0 + 0.5) * pfx))
		var step_x: int = 1 if pfx > 0.0 else -1
		var y := int(ceil(TOP))
		while y < int(PY):
			var dy := PY - (y + 0.5)
			row_b.fill(0.0)
			core_b.fill(0)
			var any := false
			var i_lo := 192
			var i_hi := -1
			for si in sn:
				var ca: float = s_ca[si]
				var d: float = dy / ca
				var front: float = s_fr[si]
				if d < lift or d < front - 6.0:
					continue
				var xc: float = s_ta[si] * dy
				var hw: float = ((1.4 + d * s_sp[si]) * w_scale) * 0.5 / ca
				var sf1: float = clampf((d - (front - 6.0)) * 0.1, 0.0, 1.0)
				var sf2: float = clampf((d - lift) / 6.0, 0.0, 1.0)
				var soft: float = (sf1 * sf1 * (3.0 - 2.0 * sf1)) * (sf2 * sf2 * (3.0 - 2.0 * sf2))
				var pl := 1.0
				if pulse_on:
					var du: float = (d - s_pd[si]) / 12.0
					pl = 1.0 + 0.9 * exp(-(du * du))
				var I0: float = s_b[si] * pl * soft
				var x0_i: int = maxi(-96, int(floor(xc - hw)))
				var x1_i: int = mini(95, int(ceil(xc + hw)))
				var inv_hw: float = 1.0 / hw
				for x in range(x0_i, x1_i + 1):
					var v: float = (x + 0.5 - xc) * inv_hw
					var v2: float = v * v
					if v2 >= 1.0:
						continue
					var i := x + 96
					row_b[i] += I0 * pow(1.0 - v2, 1.3)
					if i < i_lo:
						i_lo = i
					if i > i_hi:
						i_hi = i
					any = true
				var ci := int(floor(xc - 0.5 + 0.5)) + 96
				if ci >= 0 and ci < 192:
					var cv := int(minf(255.0, I0 * 200.0))
					if cv > core_b[ci]:
						core_b[ci] = cv
					if ci < i_lo:
						i_lo = ci
					if ci > i_hi:
						i_hi = ci
			if not any:
				y += 1
				continue
			if direct:
				var sy: int = int(floor(pty + float(y) + 0.5))
				var ry: int = sy - poy
				if ry >= 0 and ry < ph_h:
					var rbase: int = ry * pw
					var by_m: int = (sy & 3) << 2
					var rmin: int = pw
					var rmax: int = -1
					for i in range(i_lo, i_hi + 1):
						var Iv: float = row_b[i]
						if Iv < 0.02:
							continue
						var sx: int = sx0_i + i * step_x
						var rx: int = sx - pox
						if rx < 0 or rx >= pw:
							continue
						var idx: int = rbase + rx
						var ba: float = minf(0.6, Iv * 0.38) * fd
						if ba > 0.004:
							var dd: int = cbuf[idx]
							if dd == 0:
								cbuf[idx] = ((int(ba * 255.0) & 255) << 24) | p6_rgb
							else:
								var da: float = float((dd >> 24) & 255) / 255.0
								var oa: float = ba + da * (1.0 - ba)
								var kb: float = ba / oa
								var ik: float = 1.0 - kb
								var cr: int = int(p6_16 * kb + float((dd >> 16) & 255) * ik) & 255
								var cg: int = int(p6_8 * kb + float((dd >> 8) & 255) * ik) & 255
								var cb: int = int(p6_0 * kb + float(dd & 255) * ik) & 255
								cbuf[idx] = ((int(oa * 255.0) & 255) << 24) | (cr << 16) | (cg << 8) | cb
						var kv: float = minf(0.9, Iv * 0.32) * lk
						if kv > 0.004:
							var dl: int = lbuf[idx]
							var lr: int = int(minf(255.0, float(dl & 255) + p4r * kv))
							var lg: int = int(minf(255.0, float((dl >> 8) & 255) + p4g * kv))
							var lb: int = int(minf(255.0, float((dl >> 16) & 255) + p4b * kv))
							lbuf[idx] = (255 << 24) | (lb << 16) | (lg << 8) | lr
							if rx < rmin:
								rmin = rx
							if rx > rmax:
								rmax = rx
						var cv2: int = core_b[i]
						if cv2 != 0:
							var al: float = minf(1.0, float(cv2) / 180.0) * fd
							if al >= 1.0 or al > bayer[by_m | (sx & 3)]:
								cbuf[idx] = white if cv2 > 150 else p6
					if rmin <= rmax:
						if rmin < lx0[ry]:
							lx0[ry] = rmin
						if rmax > lx1[ry]:
							lx1[ry] = rmax
						if ry < ly_min:
							ly_min = ry
						if ry > ly_max:
							ly_max = ry
			else:
				for i in range(i_lo, i_hi + 1):
					var Iv: float = row_b[i]
					if Iv < 0.02:
						continue
					var x := i - 96
					p.blend(x, y, p6, minf(0.6, Iv * 0.38))
					p.light(x, y, p4, minf(0.9, Iv * 0.32))
					if core_b[i] != 0:
						p.dot(x, y, white if core_b[i] > 150 else p6, minf(1.0, core_b[i] / 180.0))
			y += 1
		if ly_min <= ly_max:
			if ly_min < p.frame.light_y0:
				p.frame.light_y0 = ly_min
			if ly_max > p.frame.light_y1:
				p.frame.light_y1 = ly_max
			p.frame.has_light = true
		if t > HIT - 0.05:
			p.glow(0.0, PY - 3.0, 20.0, PAL[5], 0.5 * k)

	func _sun(p) -> void:
		var r := 15.0 * M.ease("outBack", M.seg(t, 0.02, 0.45), 1.8) * (1.0 - M.ease("inBack", M.seg(t, SHUT, LIFT + 0.1), 1.5))
		if r > 0.5:
			var spin := t * 0.6
			p.glow(0.0, SUN, minf(32.0, r * 3.0), PAL[4], 0.5)
			p.glow(0.0, SUN, r * 1.4, C.WHITE, 0.35)
			p.circle(0.0, SUN, r * 0.45, C.WHITE)
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				p._get_nat().khss_holy_pillar(p.C, p.L, p._lx0, p._lx1, _pal_p, _sh_f, _mt_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 2, 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, r, SUN, spin]))
			else:
				LIB.oval(p, 0.0, SUN, r * 0.62, r * 0.62, PAL[6], 1.0)
				LIB.oval(p, 0.0, SUN, r, r, func(g: float) -> int: return C.WHITE if M.sin(g * 6.0 + spin * 4.0) > 0.5 else PAL[5], 1.0)
				for j in 16:
					var g := spin + (j * M.TAU) / 16.0
					var l := 3.0 if j % 2 else 6.0
					p.line(M.cos(g) * (r + 2.0), SUN + M.sin(g) * (r + 2.0), M.cos(g) * (r + 2.0 + l), SUN + M.sin(g) * (r + 2.0 + l), func(u: float, _v: float) -> int: return PAL[6] if u < 0.4 else PAL[4], func(u: float, _v: float) -> float: return 1.1 - u)
		if t > LIFT and t < LIFT + 0.3:
			SIM.sparkle(p, 0.0, SUN, 10.0 * (1.0 - (t - LIFT) / 0.3), C.WHITE, PAL[5], 0.6)

	func _sigil(p, back: bool) -> void:
		if t < HIT:
			return
		var u := M.seg(t, HIT, HIT + 0.2)
		var heat := 1.0 - M.smooth(SHUT, SHUT + 0.8, t)
		var out := 1.0 - M.smooth(SHUT + 0.4, SHUT + 1.0, t)
		if out <= 0.0:
			return
		var used_nat := false
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.khss_holy_pillar(p.C, p.L, p._lx0, p._lx1, _pal_p, _sh_f, _mt_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0, 1 if back else 0, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, RX, SY, HIT, SHUT]))
				used_nat = true
		if not used_nat:
			var keep = (func(g: float) -> bool: return M.sin(g) < 0.0) if back else (func(g: float) -> bool: return M.sin(g) >= 0.0)
			var burnt := func(g: float) -> bool: return absf(fposmod(g - PI / 2.0 + PI, M.TAU) - PI) <= u * PI + 0.01
			var col := func(g: float, hot: bool) -> int:
				if not burnt.call(g):
					return 0
				var flick := RNG.rand(int(M.jround(g * 40.0)), int(floor(t * 20.0))) < 0.18
				if t < HIT + 0.08 or (flick and heat > 0.4):
					return C.WHITE
				if heat > 0.6:
					return PAL[6] if hot else PAL[5]
				if heat > 0.3:
					return PAL[4]
				if heat > 0.1:
					return PAL[3]
				return PAL[2]
			var keep_burnt := func(g: float) -> bool: return keep.call(g) and burnt.call(g)
			LIB.oval(p, 0.0, 0.0, RX, RX * SY, func(g: float) -> int: return col.call(g, true), out, keep_burnt)
			LIB.oval(p, 0.0, 0.0, RX * 0.72, RX * 0.72 * SY, func(g: float) -> int: return col.call(g, false), out, keep_burnt)
			for j in 12:
				var g := t * 0.35 + (j * M.TAU) / 12.0
				if not keep.call(g) or not burnt.call(g):
					continue
				var c: int = col.call(g, j % 2 == 0)
				var r0 := RX * 0.78
				var r1 := RX * (0.95 if j % 3 == 0 else 0.88)
				if c != 0:
					p.line(M.cos(g) * r0, M.sin(g) * r0 * SY, M.cos(g) * r1, M.sin(g) * r1 * SY, c, out)
		if not back:
			for i in range(-2, 3):
				p.glow(i * RX * 0.45, -2.0, 16.0, PAL[4], (0.34 - absf(i) * 0.05) * out * (0.5 + 0.5 * heat))
			p.glow(0.0, -1.0, 10.0, C.WHITE, 0.3 * heat * out)

	func update(dt: float) -> void:
		t += dt
		if t < OPEN + 0.1 and R.chance(0.5):
			var a: float = R.range(0.0, M.TAU)
			var D: float = R.range(22.0, 34.0)
			var x := M.cos(a) * D
			var y := SUN + M.sin(a) * D
			var T2: float = R.range(0.18, 0.28)
			var v := ((D - 10.0) * 3.0) / (M.exp(3.0 * T2) - 1.0)
			ps.spawn(SIM.P.STREAK, x, y, (-x / D) * v, ((SUN - y) / D) * v, T2, PAL[6] if R.chance(0.5) else PAL[5])
		if not hit and t >= HIT:
			hit = true
			lights.add(0.0, -30.0, 64.0, PAL[5], 0.85, 0.5)
			lights.add(0.0, -6.0, 30.0, C.WHITE, 0.8, 0.12)
			for i in 26:
				var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
				var sp: float = R.range(70.0, 190.0)
				ps.spawn(SIM.P.SPARK, R.range(-3.0, 3.0), -2.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.6))
		if t > HIT and t < SHUT + 0.1 and R.chance(0.35):
			var g: float = R.range(0.0, M.TAU)
			var r := RX * (1.0 if R.chance(0.5) else 0.72)
			ps.spawn(SIM.P.EMBER, M.cos(g) * r, M.sin(g) * r * SY - 1.0, R.range(-6.0, 6.0), -R.range(12.0, 30.0), R.range(0.5, 0.8), PAL[5], 1.0, 0.0, 4 if M.sin(g) < 0.0 else 0)
		if t > HIT and t < FOLD and R.chance(0.05):
			var x: float = R.range(-1.0, 1.0) * 40.0
			var y: float = -R.range(20.0, 160.0)
			var vx: float = 0.0
			var vy: float = R.range(2.0, 8.0)
			var life: float = R.range(0.3, 0.6)
			var col: int = C.WHITE if R.chance(0.5) else PAL[6]
			ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, R.range(0.8, 1.8))
		if not shut and t >= SHUT:
			shut = true
			lights.add(0.0, -60.0, 70.0, PAL[5], 0.7, 0.35)
			for i in 12:
				var x: float = R.range(-4.0, 4.0)
				var y: float = -R.range(10.0, 170.0)
				var vx: float = R.range(-25.0, 25.0)
				var vy: float = R.range(-10.0, 10.0)
				var life: float = R.range(0.4, 0.8)
				var col: int = C.WHITE if R.chance(0.5) else PAL[6]
				ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, R.range(0.8, 2.0))
		if not glinted and t >= LIFT:
			glinted = true
			lights.add(0.0, SUN, 40.0, C.WHITE, 0.6, 0.2)
		ps.update(dt)
		feathers.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		_fan(p)
		_sigil(p, true)
		feathers.draw(p, WING, "back")
		ps.draw(p, "back")

	func draw(p, _t2: float, _o: Dictionary) -> void:
		_sigil(p, false)
		var used_motes := false
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var sn := shafts.size()
				for si in sn:
					var s: Dictionary = shafts[si]
					var a := _angle(s, t)
					_sh_f[si * 5] = M.cos(a)
					_sh_f[si * 5 + 1] = M.tan(a)
					_sh_f[si * 5 + 2] = _front_d(s, t)
					_sh_f[si * 5 + 3] = float(s.spread)
					_sh_f[si * 5 + 4] = float(s.b)
				var sp: int = nat.khss_holy_pillar(p.C, p.L, p._lx0, p._lx1, _pal_p, _sh_f, _mt_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1, sn, motes.size()]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, TOP, PY, DMAX, _fade(t), _lift_d(t), M.lerp(1.0, 0.25, M.smooth(SHUT, LIFT, t))]))
				if sp >= 0:
					var ly0 := sp & 0xFFFF
					var ly1 := sp >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				used_motes = true
		if not used_motes:
			for m in motes:
				var y := TOP + fposmod(m.y * DMAX + t * m.v, DMAX)
				var x: float = m.x + M.sin(t * m.f + m.ph) * m.amp
				var I := _light_at(x, y)
				if I < 0.2:
					continue
				p.dot(x, y, C.WHITE if I > 0.7 else PAL[6], minf(1.0, I * 1.3))
				p.light(x, y, PAL[5], 0.4 * minf(1.0, I))
		_sun(p)
		if t > HIT - 0.02 and t < HIT + 0.25:
			SIM.sparkle(p, 0.0, PY - 2.0, 12.0 * (1.0 - (t - HIT) / 0.25), C.WHITE, PAL[5], 0.7)
		if t > SHUT and t < SHUT + 0.2:
			SIM.sparkle(p, 0.0, PY - 2.0, 8.0 * (1.0 - (t - SHUT) / 0.2), C.WHITE, PAL[5], 0.5)
		feathers.draw(p, WING, "front")
		ps.draw(p, "front")
		lights.draw(p)
