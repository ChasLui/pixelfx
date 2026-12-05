const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

const META := {
	name = "Lightning strike",
	desc = "A targeted strike: a sigil charges on the floor, the scene darkens, a thick bolt slams into it, arcs race out along the cracks it splits, the channel crumbles to a scorch.",
	tags = ["lightning", "electric", "strike", "spell", "target", "impact", "ground", "one-shot"],
	size = Vector2i(240, 264),
	origin = Vector2i(120, 228),
	duration = 3.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"],
		sparks = ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"],
		seed = 5,
	},
}

const W := 120.0
const TOP := -224.0
const RX := 28.0
const SY := 0.22
const REACH := 52.0
const LEAD0 := 0.48
const STEPS := 9
const MEET := -30.0
const STROKES := [{ t = 0.76, k = 1.0 }, { t = 1.04, k = 0.8 }, { t = 1.26, k = 0.55 }]
const FLICK := [1.0, 0.72, 0.3, 0.95, 0.5, 0.8, 0.22]
const S1 := 0.76

static var NIGHT: int = C.hex("#04030a")
static var DUST: int = C.hex("#6e6382")
static var ASH: int = C.hex("#5b5566")
static var STONE: Array = C.ramp(["#655b7a", "#4a4263", "#342d45"])

static func level_of(a: float) -> float:
	if a < 0.0:
		return 0.0
	var i := int(floor(a * 30.0 + 1e-4))
	return FLICK[i] if i >= 0 and i < FLICK.size() else 0.0

static func keep_paths(b: Dictionary) -> Dictionary:
	var paths := []
	for q in b.paths:
		var pts := []
		for pt in q.pts:
			if absf(pt[0]) > W - 5.0 or pt[1] > -3.0 or pt[1] < TOP + 6.0:
				break
			pts.append(pt)
		if q.w >= 1 or pts.size() > 3:
			paths.append({ w = q.w, pts = q.pts if q.w >= 1 else pts })
	return { paths = paths }

static func grow_crack(R, out: Array, x0: float, y0: float, a0: float, ln: float, w: float, d0: float, depth: int) -> void:
	var x := x0
	var y := y0
	var a := a0
	var d := d0
	var pts := [[x, y, d]]
	var s := 0.0
	while s < ln:
		a += R.range(-0.32, 0.32)
		x += M.cos(a) * 1.5
		y = M.clamp(y + M.sin(a) * 0.45, 0.0, 5.0)
		d += 1.5
		pts.append([x, y, d])
		if depth < 2 and s > 3.0 and R.chance(0.09):
			var sgn: int = R.sign_r()
			var r1: float = R.range(0.5, 1.2)
			var r2: float = R.range(0.3, 0.6)
			grow_crack(R, out, x, y, a + sgn * r1, (ln - s) * r2, w * 0.6, d, depth + 1)
		s += 1.5
	out.append({ pts = pts, w = w })

static func cracks(R) -> Array:
	var out := []
	for i in 6:
		var x: float = R.range(-1.0, 1.0)
		var y: float = R.range(0.0, 1.0)
		var a: float = R.range(-0.5, 0.7) if i % 2 != 0 else PI + R.range(-0.7, 0.5)
		var ln: float = REACH * R.range(0.55, 1.0)
		grow_crack(R, out, x, y, a, ln, 1.0, 0.0, 0)
	return out

static func sigil_from(a: float) -> float:
	return absf(fposmod(fposmod(a - PI / 2.0, M.TAU) + M.TAU + PI, M.TAU) - PI) / PI

static func sigil(p, t: float, PAL: Array, k: float, near: bool) -> void:
	var reveal := M.clamp(t / 0.22)
	var spin := t * 0.8
	var burnt := t - S1 if t > S1 else -1.0
	if burnt > 0.45:
		return
	var a0: float
	if burnt < 0.0 or burnt < 0.07:
		a0 = 1.0
	else:
		a0 = 1.0 - (burnt - 0.07) / 0.38
	var hot := burnt >= 0.0 and burnt < 0.07
	for i in 22:
		var a := (i / 22.0) * M.TAU + spin
		if (M.sin(a) >= 0.0) != near or sigil_from(a) > reveal:
			continue
		for da in [0.0, 0.06, 0.12]:
			var x := M.cos(a + da) * RX
			var y := M.sin(a + da) * RX * SY
			p.dot(x, y, C.WHITE if hot else ((PAL[6] if k > 0.7 else PAL[5]) if near else (PAL[4] if k > 0.7 else PAL[3])), a0)
			if near:
				p.dot(x, y + 1.0, PAL[6] if hot else PAL[2], a0)
		if i % 3 == 0:
			p.glow(M.cos(a) * RX, M.sin(a) * RX * SY, 5.0, PAL[4], 0.3 * k * a0)
	for j in 4:
		var a := spin * -0.5 + (j * M.TAU) / 4.0 + PI / 4.0
		if (M.sin(a) >= 0.0) != near or reveal < 1.0:
			continue
		p.line(M.cos(a) * (RX - 5.0), M.sin(a) * (RX - 5.0) * SY, M.cos(a) * (RX + 5.0), M.sin(a) * (RX + 5.0) * SY, C.WHITE if hot else (PAL[6] if near else PAL[4]), a0)
	if t > 0.3:
		var aa := 0.0
		while aa < M.TAU:
			if (M.sin(aa) >= 0.0) == near:
				p.dot(M.cos(aa) * 14.0, M.sin(aa) * 14.0 * SY, C.WHITE if hot else (PAL[4] if near else PAL[2]), a0 * M.clamp((t - 0.3) / 0.12))
			aa += 0.09
	if near and burnt < 0.0:
		var pulse := 0.6 + 0.4 * M.sin(t * (10.0 + 30.0 * k))
		p.px(0.0, 0.0, C.WHITE if k > 0.5 else PAL[6])
		for e in [[1.0, 0.0], [-1.0, 0.0], [0.0, -1.0]]:
			p.px(e[0], e[1], PAL[5])
		p.glow(0.0, -1.0, 10.0 + 10.0 * k, PAL[5], 0.3 + 0.4 * k * pulse)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/lightning/lightning-strike.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/lightning/_lib.gd")

	var PAL: Array
	var PAL_I32: PackedInt32Array
	var _crack_xyd: PackedFloat64Array
	var _crack_meta: PackedInt32Array
	var _crack_n := 0
	var R
	var ps
	var hot
	var lights
	var X0: float
	var main: Dictionary
	var trunk: Array
	var bolts: Array
	var tree: Array
	var gone: Array = []
	var t := 0.0
	var struck := -1
	var SEED

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		SEED = o.seed
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = o.sparks })
		hot = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0 })
		lights = SIM.Lights.new()
		X0 = R.range(8.0, 18.0) * (1.0 if R.chance(0.5) else -1.0)
		main = SELF.keep_paths(LIB.zigzag(R, X0, SELF.TOP, 0.0, -1.0, 0.17, 0.5))
		trunk = main.paths[0].pts
		var d1 := 1.5
		var d3 := 3.0
		var bent1 := LIB.bend({ paths = [{ pts = trunk, w = 1.0 }] }, func(x, y) -> Array: return [x + d1 * M.sin((PI * y) / SELF.TOP), y])
		var bent3 := LIB.bend({ paths = [{ pts = trunk, w = 1.0 }] }, func(x, y) -> Array: return [x + d3 * M.sin((PI * y) / SELF.TOP), y])
		bolts = [main, bent1, bent3]
		tree = SELF.cracks(R)
		PAL_I32 = PackedInt32Array()
		PAL_I32.resize(PAL.size())
		for pi_i in PAL.size():
			PAL_I32[pi_i] = int(PAL[pi_i])
		var total_c := 0
		for br in tree:
			total_c += (br.pts as Array).size()
		_crack_n = tree.size()
		_crack_xyd = PackedFloat64Array()
		_crack_meta = PackedInt32Array()
		if total_c > 0 and _crack_n > 0:
			_crack_xyd.resize(total_c * 3)
			_crack_meta.resize(_crack_n * 3)
			var cur_c := 0
			for bi in _crack_n:
				var br: Dictionary = tree[bi]
				var pts: Array = br.pts
				var blen := pts.size()
				_crack_meta[bi * 3] = cur_c
				_crack_meta[bi * 3 + 1] = blen
				_crack_meta[bi * 3 + 2] = 1 if br.w >= 1 else 0
				for pj in blen:
					var pt: Array = pts[pj]
					var idx := (cur_c + pj) * 3
					_crack_xyd[idx] = float(pt[0])
					_crack_xyd[idx + 1] = float(pt[1])
					_crack_xyd[idx + 2] = float(pt[2])
				cur_c += blen
		var last: Dictionary = SELF.STROKES[SELF.STROKES.size() - 1]
		var end: Array = bolts[SELF.STROKES.size() - 1].paths[0].pts
		for i in end.size():
			gone.append(last.t + 0.25 + 0.75 * (0.55 * RNG.rand(o.seed, i, 5) + 0.45 * (1.0 - end[i][1] / SELF.TOP)))

	func now():
		var i := SELF.STROKES.size() - 1
		while i >= 0:
			if t >= SELF.STROKES[i].t:
				return { i = i, s = SELF.STROKES[i], a = t - SELF.STROKES[i].t, k = SELF.level_of(t - SELF.STROKES[i].t) * SELF.STROKES[i].k }
			i -= 1
		return null

	func charge() -> float:
		return M.pow(M.clamp(t / SELF.S1), 1.5)

	func heat_at() -> float:
		if struck < 0:
			return 0.0
		var m := 0.0
		for i in range(struck + 1):
			var s: Dictionary = SELF.STROKES[i]
			m = maxf(m, s.k * M.pow(M.clamp(1.0 - (t - s.t) / 1.6), 1.4))
		return m

	func update(dt: float) -> void:
		t += dt
		for i in SELF.STROKES.size():
			var s: Dictionary = SELF.STROKES[i]
			if struck >= i or t < s.t:
				continue
			struck = i
			var k: float = s.k
			lights.add(0.0, -50.0, 120.0, PAL[4], 0.55 * k, 0.4)
			lights.add(0.0, -3.0, 24.0, C.WHITE, 0.5 * k, 0.1)
			for j in int(M.jround(44.0 * k)):
				var a: float = -PI / 2.0 + R.range(-1.3, 1.3)
				var sp: float = R.range(110.0, 320.0) * (0.65 + 0.35 * k)
				ps.spawn(SIM.P.SPARK, R.range(-1.5, 1.5), -2.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.55))
			for j in int(M.jround(12.0 * k)):
				var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
				var sp: float = R.range(70.0, 220.0)
				hot.spawn(SIM.P.SPARK, R.range(-2.0, 2.0), -1.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.5, 1.0))
			for j in int(M.jround(5.0 * k)):
				hot.spawn(SIM.P.EMBER, R.range(-4.0, 4.0), -2.0, R.range(-25.0, 25.0), -R.range(30.0, 80.0), R.range(0.8, 1.5))
			for j in int(M.jround(18.0 * k)):
				var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
				var sp: float = R.range(50.0, 190.0)
				var xj: float = R.range(-3.0, 3.0)
				var life: float = R.range(1.0, 1.5)
				var stone: int = R.pick(SELF.STONE)
				var size := 2.0 if R.chance(0.35) else 1.0
				ps.spawn(SIM.P.GRIT, xj, -1.0, M.cos(a) * sp, M.sin(a) * sp, life, stone, size)
			for j in 8:
				ps.spawn(SIM.P.DUST, R.range(-3.0, 3.0), -1.0, R.sign_r() * R.range(30.0, 110.0), -R.range(4.0, 24.0), R.range(0.4, 0.8), SELF.DUST, R.range(1.5, 3.0))
			for j in int(M.jround(4.0 * k)):
				ps.spawn(SIM.P.SMOKE, R.range(-8.0, 8.0), -4.0, R.range(-10.0, 10.0), -R.range(10.0, 25.0), R.range(1.1, 1.6), C.mix(SELF.ASH, PAL[2], 0.3), R.range(3.0, 6.0), R.range(0.05, 0.25))
		if struck >= 0 and t < 1.7 and R.chance(6.0 * dt):
			ps.spawn(SIM.P.SMOKE, R.range(-8.0, 8.0), -2.0, R.range(-4.0, 4.0), -R.range(9.0, 17.0), R.range(1.0, 1.3), 0, R.range(2.0, 3.5))
		for i in gone.size() - 1:
			if gone[i] <= t and gone[i] > t - dt and RNG.rand(SEED, i, 6) < 0.5:
				var pt: Array = bolts[2].paths[0].pts[i]
				ps.spawn(SIM.P.MOTE, pt[0], pt[1], R.range(-8.0, 8.0), R.range(6.0, 22.0), R.range(0.4, 0.8), PAL[5] if R.chance(0.5) else PAL[4], R.range(0.5, 0.9))
		ps.update(dt)
		hot.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var dark := 0.5 * M.smooth(0.46, 0.66, t) * (1.0 - M.smooth(SELF.S1 - 0.01, SELF.S1 + 0.02, t))
		if dark > 0.01:
			var used_nat := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					nat.lightning_strike_dark(p.C, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, SELF.W, dark, int(SELF.NIGHT))
					used_nat = true
			if not used_nat:
				for y in range(-228, 36):
					for x in range(-int(SELF.W), int(SELF.W)):
						var d := sqrt((x / SELF.W) * (x / SELF.W) + ((y + 96.0) / 132.0) * ((y + 96.0) / 132.0))
						var a := dark * (1.0 - M.smooth(0.55, 1.0, d))
						if a > 0.01:
							p.blend(x + 0.5, y + 0.5, SELF.NIGHT, a)
		SELF.sigil(p, t, PAL, charge(), false)
		if struck >= 0:
			var s = now()
			var front := SELF.REACH * M.ease("outCubic", M.clamp((t - SELF.S1) / 0.35))
			var T0 := heat_at()
			var fade := 1.0 - M.smooth(2.3, 2.95, t)
			var elec: float = s.s.k * (1.0 - s.a / 0.14) if s.a < 0.14 else 0.0
			var used_cr := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and _crack_n > 0 and _crack_xyd.size() > 0:
				var nat = p._get_nat()
				if nat != null:
					var pi32 := PackedInt32Array([p.w, p.h, p.ox, p.oy, _crack_n, SIM.FIRE_I32.size(), int(LIB.SOOT), int(LIB.SOOT2), int(C.WHITE)])
					var pf64 := PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, SELF.REACH, front, T0, fade, elec])
					var span: int = nat.lightning_strike_cracks(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _crack_xyd, _crack_meta, PAL_I32, SIM.FIRE_I32, pi32, pf64)
					LIB._apply_light_span(p, span)
					used_cr = true
			if not used_cr:
				for br in tree:
					var pts: Array = br.pts
					for pt in pts:
						var x: float = pt[0]
						var y: float = pt[1]
						var d: float = pt[2]
						if d > front:
							break
						var q := d / SELF.REACH
						var n := RNG.rand(M.jround(x * 2.0), M.jround(y * 2.0), 9)
						var fresh := d > front - 6.0 and front < SELF.REACH
						var T := T0 * (1.15 - q) * (0.8 if br.w < 1 else 1.0) - n * 0.25
						var c: int
						if fresh or (elec > 0.3 and n < 0.85):
							c = C.WHITE if q < 0.5 else PAL[6]
						else:
							c = LIB.heat(T)
							if c == 0:
								c = LIB.SOOT2
						p.dot(x, y + 1.0, LIB.SOOT, fade)
						p.dot(x, y, c, fade)
						if br.w >= 1 and d < 9.0:
							p.dot(x, y + 2.0, LIB.SOOT, fade)
						if (fresh or elec > 0.3) and (int(M.jround(d)) & 3) == 0:
							p.glow(x, y, 7.0, PAL[5], 0.4)
						elif T > 0.2 and (int(M.jround(d)) & 3) == 0:
							p.glow(x, y, 5.0, c, 0.2 * T)
			LIB.scorch(p, 0.0, 0.0, 12.0, T0, fade)
			if T0 > 0.0:
				p.glow(0.0, -2.0, 34.0, LIB.heat(0.55), 0.3 * T0)
		ps.draw(p, "back")
		hot.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var s = now()
		var f := int(floor(t * 30.0 + 1e-4))
		var k := charge()
		SELF.sigil(p, t, PAL, k, true)
		if t > 0.15 and t < SELF.S1:
			var r = RNG.rng(o.seed, 61, f)
			for i in int(M.jround(1.0 + 4.0 * k)):
				var a: float = r.range(0.0, M.TAU)
				var x := M.cos(a) * SELF.RX
				var y := M.sin(a) * SELF.RX * SELF.SY
				var x1 := x + r.range(-2.5, 2.5)
				var y1 := y - r.range(4.0, 9.0) * (0.6 + k)
				var bolt := LIB.zigzag(r, x, y, x1, y1, 0.45, 0.3)
				LIB.crackle(p, bolt, 0.45 + 0.4 * k, PAL, 0.3)
			p.glow(0.0, -2.0, 36.0, PAL[4], 0.12 + 0.3 * k)
		if t >= SELF.LEAD0 and t < SELF.S1:
			var u := M.clamp((t - SELF.LEAD0) / (SELF.S1 - SELF.LEAD0))
			var st := mini(SELF.STEPS, int(floor(u * SELF.STEPS)) + 1)
			var fresh := 1.0 - fposmod(u * SELF.STEPS, 1.0)
			var reach := SELF.TOP + (SELF.MEET - SELF.TOP) * M.pow(st / float(SELF.STEPS), 1.2)
			var prev := SELF.TOP + (SELF.MEET - SELF.TOP) * M.pow((st - 1) / float(SELF.STEPS), 1.2)
			for q in main.paths:
				var tk: bool = q.w >= 1
				var pts: Array = q.pts
				for i in range(pts.size() - 1):
					var ax: float = pts[i][0]
					var ay: float = pts[i][1]
					var bx: float = pts[i + 1][0]
					var by: float = pts[i + 1][1]
					if by > reach:
						if ay <= reach and i > 0:
							p.px(ax, ay, C.WHITE)
							p.glow(ax, ay, 7.0, PAL[5], 0.5 * fresh + 0.15)
						break
					var young := by > prev
					var c: int
					if young:
						c = (PAL[6] if tk else PAL[5]) if fresh > 0.4 else PAL[4]
					else:
						c = PAL[3] if tk else PAL[2]
					p.line(ax, ay, bx, by, c)
					if i % 4 == 0 and ay > SELF.TOP + 14.0:
						p.glow(ax, ay, 8.0 if young else 5.0, PAL[4], 0.3 * fresh + 0.1 if young else 0.12)
			if t > 0.62:
				var h := -SELF.MEET * M.ease("outQuad", (t - 0.62) / (SELF.S1 - 0.62))
				var r = RNG.rng(o.seed, 77, f)
				var tip_x := r.range(-2.0, 2.0)
				var bolt := LIB.zigzag(r, 0.0, -1.0, tip_x, -maxf(3.0, h), 0.3, 0.3)
				var tip: Array = bolt.paths[0].pts[bolt.paths[0].pts.size() - 1]
				LIB.crackle(p, bolt, 0.85, PAL, 0.45)
				p.px(tip[0], tip[1], C.WHITE)
				p.glow(tip[0], tip[1], 9.0, PAL[5], 0.5)
		var next = null
		var next_i := -1
		for i in SELF.STROKES.size():
			if SELF.STROKES[i].t > t:
				next = SELF.STROKES[i]
				next_i = i
				break
		if next != null and next_i != 0 and t > next.t - 0.06:
			var tr: Array = bolts[next_i].paths[0].pts
			var u: float = (t - (next.t - 0.06)) / 0.06
			var i1 := int(floor(u * tr.size()))
			LIB.trace(p, tr, PAL[3], 1.0)
			LIB.trace(p, tr, PAL[6], 1.0, i1 - 18, i1)
			var i := maxi(0, i1 - 18)
			while i < mini(tr.size(), i1):
				if tr[i][1] > SELF.TOP + 14.0:
					p.glow(tr[i][0], tr[i][1], 9.0, PAL[4], 0.35)
				i += 4
		elif s != null and s.k > 0.0:
			var hero: bool = s.i == 0 and s.a < 1.0 / 30.0
			var core := (1.2 if hero else 0.8) if s.k > 0.6 else 0.0
			LIB.stroke(p, bolts[s.i], s.k, PAL, 1.5 if s.i == 0 else 1.2, { hero = hero, core = core, minY = SELF.TOP + 14.0 })
			var r: float = 4.5 * s.k
			p.circle(0.0, -1.0, r + 1.5, PAL[2])
			p.circle(0.0, -1.0, r + 0.5, PAL[5])
			p.circle(0.0, -1.0, r * 0.65, C.WHITE)
			if s.a < 0.07:
				SIM.sparkle(p, 0.0, -2.0, M.jround(12.0 * s.k * (1.0 - s.a / 0.07)), PAL[6], PAL[4], 0.25)
			p.glow(0.0, -16.0, 96.0, PAL[3], 0.42 * s.k)
			p.glow(0.0, -3.0, 22.0, PAL[5], 0.3 * s.k)
			if hero:
				p.glow(X0 * 0.5, -110.0, 170.0, PAL[3], 0.3)
		elif s != null:
			var crumble: bool = s.i == SELF.STROKES.size() - 1
			var cool := M.clamp((s.a - 0.23) / 0.45)
			var tr: Array = bolts[s.i].paths[0].pts
			var last: Dictionary = SELF.STROKES[SELF.STROKES.size() - 1]
			for i in range(tr.size() - 1):
				if crumble and t >= gone[i]:
					continue
				var h: float
				if crumble:
					h = 1.0 - M.clamp((t - last.t - 0.23) / (gone[i] - last.t - 0.23))
				else:
					h = 1.0 - cool
				var c: int
				if h > 0.7:
					c = PAL[5]
				elif h > 0.4:
					c = PAL[4]
				elif h > 0.15:
					c = PAL[3]
				else:
					c = PAL[2]
				p.line(tr[i][0], tr[i][1], tr[i + 1][0], tr[i + 1][1], c)
				if i % 6 == 0 and h > 0.3 and tr[i][1] > SELF.TOP + 14.0:
					p.glow(tr[i][0], tr[i][1], 6.0, PAL[4], 0.15 * h)
		if s != null and s.a < 0.4:
			var r = RNG.rng(o.seed, 91, f)
			var run: float = SELF.REACH * M.ease("outCubic", M.clamp(s.a / 0.35)) if s.i == 0 else SELF.REACH * M.clamp(s.a / 0.22)
			for br in tree:
				if br.w < 1 or r.next() < 0.3:
					continue
				var i1 := -1
				for kk in br.pts.size():
					if br.pts[kk][2] > run:
						i1 = kk
						break
				var j1: int = br.pts.size() if i1 < 0 else i1
				var j0 := maxi(0, j1 - r.int_r(7, 13))
				var pts := []
				for kk in range(j0, j1):
					pts.append([br.pts[kk][0] + r.range(-0.6, 0.6), br.pts[kk][1] - 1.5 - r.range(0.0, 2.5)])
				if pts.size() > 1:
					LIB.crackle(p, { paths = [{ pts = pts, w = 1.0 }] }, 0.9 * (1.0 - s.a / 0.4) + 0.1, PAL, 0.35)
		ps.draw(p, "front")
		hot.draw(p, "front")
		lights.draw(p)
