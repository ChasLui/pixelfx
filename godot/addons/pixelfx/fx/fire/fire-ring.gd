const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Fire ring",
	desc = "A white flash at the feet, then flames race outward along the floor in a ring, flaring as the front passes and burning down behind it over a smouldering scorch.",
	tags = ["fire", "ring", "nova", "aoe", "spell", "ground", "one-shot"],
	size = Vector2i(224, 128),
	origin = Vector2i(112, 92),
	duration = 3.9,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		reach = 92,
		seed = 6,
	},
}

const ACT := {
	target = { x = 70 },
	poses = [
		[-0.32, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0.02, { turn = 1.15, crouch = 0, fx = -7, fy = -44, bx = 8, by = -44, ffx = -5, fbx = 6 }],
		[0.27, { turn = 1.15, crouch = 0, fx = -7, fy = -44, bx = 8, by = -44, ffx = -5, fbx = 6, y = -1 }],
		[0.32, { turn = 1.15, crouch = 8, lean = 3, fx = -9, fy = -8, bx = 11, by = -8, ffx = -8, fbx = 9 }, "snap"],
		[0.85, { turn = 1.15, crouch = 7, lean = 3, fx = -9, fy = -8, bx = 11, by = -8, ffx = -8, fbx = 9 }],
		[1.5, { turn = 1, crouch = 2, fx = -8, fy = -17, bx = 9, by = -17, ffx = -4, fbx = 5 }],
		[2.4, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[3.9, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	hits = [
		{ t = 0.32, stop = 0.1, shake = 0.28, amp = 3, target = false },
		{ t = 0.6, push = 1.2, straw = 10, y = -8, skin = "char" },
		{ t = 3.5, push = 0, straw = 0, flash = 0, skin = null },
	],
	dust = [{ t = 0.32, x = 10, n = 6, dir = 1 }, { t = 0.32, x = -10, n = 6, dir = -1 }],
}

const SY := 0.2
const CHARGE := 0.32
const SPREAD := 0.75
static var SOOT: int = C.hex("#0d0a12")
static var SOOT2: int = C.hex("#17121d")
static var WARM: int = C.rgb(255, 176, 96)
const EMBER_LAYERS := [[1, 1, 7], [0.7, 0.8, 6], [0.4, 0.55, 5]]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/fire/fire-ring.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

	var H: Array
	var GLOW: int
	var REACH: float
	var R
	var ps
	var lights
	var S = 0
	var sites := []
	var _h_i32 := PackedInt32Array()
	var _sx := PackedFloat64Array()
	var _sy := PackedFloat64Array()
	var _sback := PackedInt32Array()
	var _st0 := PackedFloat64Array()
	var _slife := PackedFloat64Array()
	var _sh := PackedFloat64Array()
	var _sw := PackedFloat64Array()
	var _sn := PackedInt32Array()
	var t := 0.0
	var burst := false

	func _init(o: Dictionary) -> void:
		H = LIB.hot_first(C.fit(o.palette, 9))
		GLOW = C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
		REACH = o.reach
		S = o.seed * 7
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [H[1], H[2], H[4], H[5]] })
		lights = SIM.Lights.new()
		var r := 10.0
		while r <= REACH:
			var per: float = M.TAU * sqrt((r * r + M.pow(r * SELF.SY, 2.0)) / 2.0)
			var n: int = maxi(5, int(M.jround(per / 8.5)))
			for k in n:
				var a: float = ((k + R.range(0.15, 0.85)) / n) * M.TAU
				var rr: float = r + R.range(-3.0, 3.0)
				var q: float = minf(1.0, rr / REACH)
				var t0: float = reached_at(rr) + R.range(0.0, 0.04)
				var life: float = (0.3 + 1.0 * q * q) * R.range(0.85, 1.2)
				var h: float = R.range(9.0, 15.0) * (0.6 + 0.55 * q)
				var w: float = R.range(1.8, 2.7) * (0.75 + 0.3 * q)
				var nn: int = R.int_r(0.0, 1e5)
				sites.append({ x = M.cos(a) * rr, y = M.sin(a) * rr * SELF.SY, back = M.sin(a) < 0, t0 = t0, life = life, h = h, w = w, n = nn })
			r += 9.0
		sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.y < b.y)
		_h_i32 = LIB._pack_i32(H)
		var ns := sites.size()
		_sx.resize(ns)
		_sy.resize(ns)
		_sback.resize(ns)
		_st0.resize(ns)
		_slife.resize(ns)
		_sh.resize(ns)
		_sw.resize(ns)
		_sn.resize(ns)
		for si in ns:
			var sd: Dictionary = sites[si]
			_sx[si] = float(sd.x)
			_sy[si] = float(sd.y)
			_sback[si] = 1 if sd.back else 0
			_st0[si] = float(sd.t0)
			_slife[si] = float(sd.life)
			_sh[si] = float(sd.h)
			_sw[si] = float(sd.w)
			_sn[si] = int(sd.n)

	func front(tt: float) -> float:
		return REACH * M.ease("outCubic", M.clamp((tt - SELF.CHARGE) / SELF.SPREAD))

	func reached_at(d: float) -> float:
		return SELF.CHARGE + SELF.SPREAD * (1.0 - M.pow(1.0 - minf(1.0, d / REACH), 1.0 / 3.0))

	func flames(p, back: bool) -> void:
		if sites.size() > 0 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.kfa_fire_ring_flames(p.C, _h_i32, _sx, _sy, _sback, _st0, _slife, _sh, _sw, _sn, PackedInt32Array([sites.size(), p.w, p.h, p.ox, p.oy, 1 if back else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t]))
				return
		var NZ := func(rate: float, seed := 0, off := 0.0) -> float:
			return M.noise(t * rate + off, seed)
		for s in sites:
			if s.back != back:
				continue
			var age: float = t - s.t0
			if age < 0 or age > s.life:
				continue
			var u: float = age / s.life
			var rise: float = M.ease("outBack", M.clamp(age / 0.08), 2.0)
			var fade: float = 1.0 - M.pow(maxf(0.0, (u - 0.1) / 0.9), 1.3)
			var h: float = s.h * rise * fade * (0.85 + 0.15 * M.noise(t * 3.3, s.n)) * (1.0 + 0.5 * maxf(0.0, M.noise(t * 2.6, s.n + 70) - 0.55))
			if h < 1:
				continue
			var layers = (LIB.BACK_LAYERS if back else LIB.LAYERS) if u < 0.3 else (LIB.BACK_LAYERS if u < 0.65 else SELF.EMBER_LAYERS)
			LIB.flame_tongue(p, s.x, s.y, h, s.w * (0.6 + 0.4 * fade), NZ.call(2.2, s.n + 40) * 1.5 - s.x * 0.02, NZ, s.n, H, layers, 0.5, 1.1, t, 0.0)

	func scorch(p) -> void:
		var fr := front(t)
		var end := 1.0 - M.smooth(SELF.META.duration - 1.2, SELF.META.duration - 0.15, t)
		if fr < 1 or end <= 0:
			return
		if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
			var nat = p._get_nat()
			if nat != null:
				var hp := PackedInt32Array()
				hp.resize(H.size())
				for hi in H.size():
					hp[hi] = int(H[hi])
				var sp: int = nat.fire_ring_scorch(p.C, p.L, p.frame.light_x0, p.frame.light_x1, hp, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, fr, REACH, SELF.CHARGE, SELF.SPREAD, SELF.SY, int(S), end, SELF.SOOT, SELF.SOOT2)
				if sp >= 0:
					var ly0 := sp & 0xFFFF
					var ly1 := sp >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
				return
		var y0 := int(floor(-fr * SELF.SY))
		var y1 := int(ceil(fr * SELF.SY))
		for y in range(y0, y1 + 1):
			var x0 := int(floor(-fr))
			var x1 := int(ceil(fr))
			for x in range(x0, x1 + 1):
				var d := sqrt((x + 0.5) * (x + 0.5) + ((y + 0.5) / SELF.SY) * ((y + 0.5) / SELF.SY))
				if d > fr:
					continue
				var since := t - reached_at(d)
				var hh := RNG.rand(x, y, S)
				var hot := 1.0 - since / (1.2 + hh * 0.9)
				if hot > 0 and hh < 0.03 + 0.06 * hot:
					p.px(x, y, H[3] if hot > 0.7 else (H[4] if hot > 0.45 else (H[5] if hot > 0.2 else H[6])))
					p.light(x, y, H[4], 0.3 * hot)
					continue
				p.blend(x, y, SELF.SOOT if hh < 0.5 else SELF.SOOT2, minf(1.0, since * 3.0) * (0.55 - (d / REACH) * 0.25) * end)

	func ring(p, back: bool) -> void:
		var k: float = (t - SELF.CHARGE) / (SELF.SPREAD + 0.1)
		if k < 0 or k >= 1:
			return
		SIM.band_half(p, 0, 0, front(t) + 1.5, SELF.SY, maxf(1.5, 6.0 * (1.0 - k)), 1.0 if k < 0.75 else (1.0 - k) / 0.25, [H[6], H[4], H[2], H[1]], -1 if back else 1, k < 0.12)

	func update(dt: float) -> void:
		t += dt
		if t < SELF.CHARGE - 0.05 and R.chance(0.9 * dt * 60.0):
			var a: float = R.range(0.0, M.TAU)
			var d: float = R.range(26.0, 54.0)
			var T: float = R.range(0.18, 0.26)
			var v: float = (d * 3.0) / (M.exp(3.0 * T) - 1.0)
			var x: float = M.cos(a) * d
			var y: float = minf(-2.0, -6.0 + M.sin(a) * d * 0.45)
			var l := sqrt(x * x + (y + 4.0) * (y + 4.0))
			if l == 0:
				l = 1.0
			ps.spawn(SIM.P.STREAK, x, y, (-x / l) * v, ((-4.0 - y) / l) * v, T, H[2] if R.chance(0.5) else H[3])
		if t < SELF.CHARGE and R.chance(0.5 * dt * 60.0 * (t / SELF.CHARGE)):
			ps.spawn(SIM.P.FIRE, R.range(-4.0, 4.0), -1.0, R.range(-8.0, 8.0), -R.range(20.0, 40.0), R.range(0.12, 0.24), 0, R.range(1.0, 2.2))
		if not burst and t >= SELF.CHARGE:
			burst = true
			lights.add(0, -18, 64, SELF.WARM, 0.85, 0.5)
			lights.add(0, -6, 30, C.WHITE, 0.8, 0.08)
			for i in 40:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(80.0, 220.0)
				ps.spawn(SIM.P.SPARK, M.cos(a) * 3.0, -2.0, M.cos(a) * sp, M.sin(a) * sp * 0.4 - R.range(40.0, 120.0), R.range(0.2, 0.5))
		if t > SELF.CHARGE and t < SELF.CHARGE + SELF.SPREAD + 1.2:
			for i in 3:
				if not R.chance(0.75 * dt * 60.0):
					continue
				var s: Dictionary = R.pick(sites)
				var age: float = t - s.t0
				if age < 0 or age > s.life * 0.7:
					continue
				var px0: float = s.x + R.range(-1.0, 1.0)
				var py0: float = s.y - s.h * 0.6
				var vx0: float = R.range(-5.0, 5.0)
				var vy0: float = -R.range(20.0, 40.0)
				var life0: float = R.range(0.2, 0.4)
				var size0: float = R.range(1.2, 2.4)
				var flag := (SIM.PF.SMOKES | (SIM.PF.BACK if s.back else 0)) if R.chance(0.5) else (SIM.PF.BACK if s.back else 0)
				ps.spawn(SIM.P.FIRE, px0, py0, vx0, vy0, life0, 0, size0, 0.0, flag)
				if R.chance(0.12):
					ps.spawn(SIM.P.EMBER, s.x, s.y - s.h * 0.5, R.range(-15.0, 15.0), -R.range(30.0, 70.0), R.range(0.6, 1.3), H[3], 1.0, 0.0, SIM.PF.BACK if s.back else 0)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		scorch(p)
		ring(p, true)
		flames(p, true)
		LIB.sim_draw(p, ps, H, "back")
		var fr := front(t)
		var k := 0.0 if t < SELF.CHARGE else 1.0 - M.smooth(SELF.CHARGE + SELF.SPREAD, SELF.CHARGE + SELF.SPREAD + 1.4, t)
		if k > 0:
			for i in 16:
				p.glow(M.cos((float(i) / 16.0) * M.TAU) * fr, M.sin((float(i) / 16.0) * M.TAU) * fr * SELF.SY - 3.0, 16, GLOW, 0.2 * k)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		ring(p, false)
		flames(p, false)
		LIB.sim_draw(p, ps, H, "front")
		if t < SELF.CHARGE:
			p.glow(0, -3, 8 + 22 * (t / SELF.CHARGE), GLOW, 0.6 * (t / SELF.CHARGE))
		if t >= SELF.CHARGE and t < SELF.CHARGE + 0.1:
			var k := 1.0 - (t - SELF.CHARGE) / 0.1
			p.ellipse(0, -1, 14 * (0.6 + 0.4 * k), 4, H[2])
			p.ellipse(0, -1, 9 * (0.6 + 0.4 * k), 2.6, C.WHITE if k > 0.5 else H[1])
		var k2 := M.smooth(SELF.CHARGE - 0.05, SELF.CHARGE, t) * (1.0 - M.smooth(SELF.CHARGE + SELF.SPREAD * 0.5, SELF.CHARGE + SELF.SPREAD + 1.2, t))
		if k2 > 0:
			p.glow(0, -6, 92, GLOW, 0.3 * k2)
		lights.draw(p)
