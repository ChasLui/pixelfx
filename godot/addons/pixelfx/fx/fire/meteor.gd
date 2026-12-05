const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

const META := {
	name = "Meteor",
	desc = "A burning rock streaks in from the upper left in a comet of fire and smashes into the floor: a white flash, a fireball, rocks and brands thrown, a glowing crater that cools.",
	tags = ["fire", "meteor", "impact", "explosion", "spell", "debris", "one-shot"],
	size = Vector2i(272, 232),
	origin = Vector2i(150, 208),
	duration = 5.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		stone = "#4a3f69",
		rock = ["#120e16", "#2a2230", "#463a4a", "#6a5a66"],
		seed = 9,
	},
}

const HIT := 0.62
const FROM_X := -112.0
const FROM_Y := -142.0
static var SOOT: int = C.hex("#0d0a12")
static var SOOT2: int = C.hex("#17121d")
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
	const SELF = preload("res://addons/pixelfx/fx/fire/meteor.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/fire/_lib.gd")

	var H: Array
	var RK: Array
	var st: Dictionary
	var R
	var ps
	var bits
	var blazes
	var lights
	var GLOW: int
	var S = 0
	var LEN := 1.0
	var UX := 0.0
	var UY := 0.0
	var t := 0.0
	var hit := false
	var last := []
	var _h_i32 := PackedInt32Array()
	var _rk_i32 := PackedInt32Array()
	var _landed := PackedFloat64Array()

	func _init(o: Dictionary) -> void:
		H = LIB.hot_first(C.fit(o.palette, 9))
		RK = C.fit(o.rock, 4)
		_h_i32 = LIB._pack_i32(H)
		_rk_i32 = LIB._pack_i32(RK)
		_landed.resize(32 * 5)
		st = SELF.stone(o.stone)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [H[1], H[2], H[4], H[5]], onLand = _on_land })
		blazes = SIM.Blazes.new(ps)
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		lights = SIM.Lights.new()
		GLOW = C.mix(C.mix(H[3], H[4], 0.5), C.WHITE, 0.25)
		S = o.seed * 11
		LEN = sqrt(SELF.FROM_X * SELF.FROM_X + SELF.FROM_Y * SELF.FROM_Y)
		UX = -SELF.FROM_X / LEN
		UY = -SELF.FROM_Y / LEN
		last = pos(0.0)

	func _on_land(x: float, y: float) -> void:
		blazes.add(x, y - 0.25, R.range(0.9, 1.6), R.range(0.5, 0.85))

	func pos(tt: float) -> Array:
		var c := M.clamp(tt / SELF.HIT)
		var k := M.ease("inQuad", c) * 0.35 + c * 0.65
		return [SELF.FROM_X * (1.0 - k), SELF.FROM_Y * (1.0 - k)]

	func meteor(p, x: float, y: float, R0: float, cool: float, alpha := 1.0) -> void:
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				nat.kfa_meteor_head(p.C, _h_i32, _rk_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(SELF.OUTLINE)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, R0, cool, alpha, UX, UY]))
				return
		p.shade(x - R0 - 2, y - R0 - 2, x + R0 + 2, y + R0 + 2, func(px: float, py: float, o) -> void:
			o.a = alpha
			var dx: float = px - x
			var dy: float = py - y
			var d := sqrt(dx * dx + dy * dy)
			var a := M.atan2(dy, dx)
			var rr: float = R0 * (1.0 + 0.18 * M.noise(a * 2.2 + 3.0, S) + 0.1 * M.noise(a * 5.0, S + 1))
			if d > rr + 1:
				return
			if d > rr:
				o.c = SELF.OUTLINE
				return
			var face: float = (dx * UX + dy * UY) / maxf(1.0, d)
			var heat: float = (1.0 - cool) * (face * 0.6 + 0.5 - (d / rr) * 0.25)
			if heat > 0.62:
				o.c = H[0] if heat > 0.85 else (H[1] if heat > 0.74 else H[2])
				return
			if heat > 0.42:
				o.c = H[4]
				return
			var h := RNG.rand(floorf(px - x), floorf(py - y), S + 3)
			if h < 0.22 * (1.0 - cool * 0.7):
				o.c = H[4] if (1.0 - cool) > 0.5 else H[6]
				return
			o.c = RK[2] if dx * -0.6 + dy * -0.8 > 0 else (RK[0] if d / rr > 0.6 else RK[1]))

	func crater(p) -> void:
		if t < SELF.HIT:
			return
		var a := t - SELF.HIT
		var end := 1.0 - M.smooth(SELF.META.duration - 1.0, SELF.META.duration - 0.15, t)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null:
				var sp_ly: int = nat.kfa_meteor_crater(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _h_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S), int(SELF.SOOT), int(SELF.SOOT2), int(SELF.OUTLINE), int(st.light), int(st.shade)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, a, end]))
				LIB._merge_ly(p, sp_ly)
				return
		var rx := 36.0 * minf(1.0, a / 0.08)
		var ry := 6.0
		for y in range(-1, 4):
			var x0 := int(floor(-rx))
			var x1 := int(ceil(rx))
			for x in range(x0, x1 + 1):
				var dx := (x + 0.5) / rx
				var dy := (y + 0.5) / ry
				var d := sqrt(dx * dx + dy * dy)
				if d > 1:
					continue
				var k := RNG.rand(x * 31 + y, S + 5)
				var T := M.pow(M.clamp(1.0 - a / 2.6), 1.3) * (1.25 - d) - k * 0.35
				if T > 0.06:
					var ramp := [H[0], H[1], H[2], H[3], H[4], H[5], H[6], H[7], H[8]]
					var c: int = ramp[mini(8, int(floor((1.0 - minf(1.0, T)) * 8.0)))]
					p.dot(x, y, c, end)
					if (x & 3) == 0:
						p.glow(x + 0.5, y, 7, c, 0.2 * T * end)
				else:
					p.dot(x, y, SELF.SOOT if d < 0.55 else SELF.SOOT2, (1.0 if d < 0.95 - k * 0.3 else 1.0 - d) * end)
		for x in range(-40, 41):
			var e: float = absf(x) / 40.0
			var hh := 0 if e < 0.7 else int(M.jround(2.4 * M.sin(((e - 0.7) / 0.3) * PI) * (0.6 + 0.4 * RNG.rand(x, S + 7))))
			for j in hh:
				p.dot(x, -1 - j, C.mix(st.light, H[4], 0.5 * M.clamp(1.0 - a / 2.0)) if j == hh - 1 else st.shade, end)
			if hh != 0:
				p.dot(x, 0, SELF.OUTLINE, end)

	func update(dt: float) -> void:
		t += dt
		if t < SELF.HIT:
			var xy := pos(t)
			var vx: float = (xy[0] - last[0]) / dt
			var vy: float = (xy[1] - last[1]) / dt
			last = [xy[0], xy[1]]
			for i in 3:
				if not R.chance(0.8 * dt * 60.0):
					continue
				ps.spawn(SIM.P.FIRE, xy[0] - UX * R.range(2.0, 8.0) + R.range(-3.0, 3.0), xy[1] - UY * R.range(2.0, 8.0) + R.range(-3.0, 3.0), vx * 0.15 + R.range(-20.0, 20.0), vy * 0.15 + R.range(-30.0, 10.0), R.range(0.3, 0.6), 0, R.range(3.0, 6.0), 0.0, (SIM.PF.SMOKES | SIM.PF.BIG) if R.chance(0.65) else 0)
			if R.chance(0.6 * dt * 60.0):
				ps.spawn(SIM.P.SPARK, xy[0], xy[1], vx * 0.35 + R.range(-80.0, 80.0), vy * 0.35 + R.range(-80.0, 40.0), R.range(0.2, 0.5))
			if R.chance(0.3 * dt * 60.0):
				ps.spawn(SIM.P.EMBER, xy[0], xy[1], vx * 0.1 + R.range(-30.0, 30.0), vy * 0.1 + R.range(-40.0, 0.0), R.range(0.8, 1.6), H[3], 2.0 if R.chance(0.2) else 1.0)
		elif not hit:
			hit = true
			lights.add(0, -40, 100, SELF.WARM, 0.95, 0.9)
			lights.add(0, -20, 46, C.WHITE, 0.9, 0.12)
			for i in 34:
				var a: float = -PI / 2.0 + R.range(-1.3, 1.3) + 0.25
				var sp: float = R.range(50.0, 210.0)
				ps.spawn(SIM.P.FIRE, R.range(-6.0, 6.0), -R.range(2.0, 10.0), M.cos(a) * sp, M.sin(a) * sp * 0.75 - 30.0, R.range(0.5, 1.1), 0, R.range(5.0, 9.0), 0.0, (SIM.PF.SMOKES | SIM.PF.BIG) if R.chance(0.5) else 0)
			for i in 9:
				ps.spawn(SIM.P.FIRE, R.range(-6.0, 6.0), -6.0, R.range(-14.0, 14.0), -R.range(130.0, 220.0), R.range(0.8, 1.2), 0, R.range(6.0, 8.5), R.range(0.0, 0.12), SIM.PF.SMOKES | SIM.PF.BIG)
			for i in 20:
				var a: float = R.range(-PI, 0.0)
				var d: float = R.range(4.0, 18.0)
				ps.spawn(SIM.P.SMOKE, M.cos(a) * d, -R.range(6.0, 24.0), M.cos(a) * R.range(10.0, 40.0), -R.range(30.0, 110.0), R.range(1.8, 2.8), 0, R.range(8.0, 12.0), R.range(0.15, 0.5), SIM.PF.BIG)
			for i in 16:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.SMOKE, s * R.range(4.0, 18.0), -R.range(1.0, 5.0), s * R.range(60.0, 130.0) + 10.0, -R.range(2.0, 12.0), R.range(1.2, 2.0), st.dust, R.range(5.0, 8.0), R.range(0.0, 0.06), SIM.PF.BIG)
			for i in 90:
				var a: float = -PI / 2.0 + R.range(-1.3, 1.3) + 0.15
				var sp: float = R.range(100.0, 300.0)
				ps.spawn(SIM.P.SPARK, 0.0, -4.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.7))
			for i in 36:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(40.0, 150.0)
				ps.spawn(SIM.P.EMBER, M.cos(a) * 8.0, -8.0 + M.sin(a) * 6.0, M.cos(a) * sp, M.sin(a) * sp - 70.0, R.range(1.2, 2.6), H[3])
			for i in 10:
				var a: float = -PI / 2.0 + R.range(-1.0, 1.05)
				var sp: float = R.range(130.0, 240.0)
				ps.spawn(SIM.P.BRAND, 0.0, -6.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.7, 1.3))
			for i in 28:
				var cx0: float = R.range(-8.0, 8.0)
				var cvx: float = R.range(-80.0, 110.0)
				var cvy: float = -R.range(140.0, 340.0)
				var clife: float = R.range(1.8, 2.8)
				var ca: float = R.range(0.0, M.TAU)
				var cva: float = R.range(-16.0, 16.0)
				var cs: int = R.int_r(1.0, 3.0)
				bits.add({ kind = SIM.B.CHUNK, x = cx0, y = -3.0, vx = cvx, vy = cvy, g = 1.0, drag = 0.4, bounce = 0.3, life = clife, a = ca, va = cva, s = cs, ramp = [SELF.OUTLINE, st.shade, st.body, st.light, C.mix(st.light, C.WHITE, 0.3)] })
			for i in 80:
				var u: float = R.range(-1.0, 1.0)
				var a: float = -PI / 2.0 + u * 0.7 + 0.15
				var sp: float = R.range(90.0, 270.0) * (1.0 - 0.4 * absf(u))
				ps.spawn(SIM.P.GRIT, u * 6.0, -1.0, M.cos(a) * sp, M.sin(a) * sp, R.range(1.2, 2.2), R.pick([st.light, st.body, st.body, st.shade]), 2.0 if R.chance(0.45) else 1.0)
		bits.update(dt)
		for b in bits.list:
			if b.rest and not b.get("dusted", false):
				b.dusted = true
				for i in 3:
					ps.spawn(SIM.P.DUST, b.x + R.range(-1.5, 1.5), -0.5, R.sign_r() * R.range(8.0, 35.0), -R.range(2.0, 18.0), R.range(0.3, 0.6), st.dust, R.range(1.3, 2.6))
		blazes.update(dt)
		var nat_u = M._get_nat()
		if ps._soa_active and ps._const_ground and nat_u != null:
			ps.t += dt
			if ps._n > 0:
				ps._ensure_cap(ps._n * 2 + 16)
				var rs: int = R.s
				var pst := PackedInt32Array([ps._n, ps._cap, rs - 0x100000000 if rs >= 0x80000000 else rs, 0, 32])
				nat_u.kfa_meteor_ps_update(ps._k, ps._x, ps._y, ps._vx, ps._vy, ps._life, ps._max, ps._col, ps._sz, ps._sd, ps._delay, ps._flag, pst, PackedFloat64Array([ps.t, dt, ps._g_val]), _landed)
				ps._n = pst[0]
				R.s = int(pst[2]) & 0xFFFFFFFF
				var lcnt := pst[3]
				for li in lcnt:
					var lo := li * 5
					blazes.list.append({ x = _landed[lo], y = _landed[lo + 1], life = _landed[lo + 2], max = _landed[lo + 2], acc = _landed[lo + 4], power = _landed[lo + 3] })
		else:
			ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		crater(p)
		LIB.sim_draw(p, ps, H, "back")
		blazes.drawBack(p)
		var k: float = (t - SELF.HIT) / 0.5
		if k > 0 and k < 1:
			SIM.band(p, 0, 0.5, 110.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 5.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, H[4], H[1]], func(g: float) -> bool: return M.sin(g) < 0)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		var k: float = (t - SELF.HIT) / 0.5
		if k > 0 and k < 1:
			SIM.band(p, 0, 0.5, 110.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 5.0 * (1.0 - k)), 1.15 - k, [st.body, st.light, H[4], H[1]], func(g: float) -> bool: return M.sin(g) >= 0, k < 0.12)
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
		if t < SELF.HIT:
			var xy := pos(t)
			var NZ := func(rate: float, seed, off: float) -> float:
				return M.noise(t * rate + off, seed)
			LIB.floor_light(p, 0, 0.5, 30.0 + 40.0 * (t / SELF.HIT), 7, GLOW, 0.5 * M.pow(t / SELF.HIT, 2.0))
			var rows := [[36, 7, 0], [26, 7.5, -2.5], [26, 7.5, 2.5], [16, 8, 0]]
			for i in rows.size():
				var row: Array = rows[i]
				var n: int = (S + i) * 13
				LIB.flame_blade(p, xy[0] - UY * row[2], xy[1] + UX * row[2], -UX, -UY, row[0] * (0.85 + 0.25 * NZ.call(5, n, 0.0)), row[1], NZ.call(3, n + 3, 0.0) * 3.0, NZ, n, H, LIB.LAYERS, 0.5, 1.6, t, 0.0)
			meteor(p, xy[0], xy[1], 6.5, 0.0)
			p.glow(xy[0], xy[1], 46, GLOW, 0.55)
			p.glow(xy[0], xy[1], 12, H[1], 0.4)
		else:
			var a := t - SELF.HIT
			var cool := M.clamp(a / 2.8)
			var end := 1.0 - M.smooth(SELF.META.duration - 1.1, SELF.META.duration - 0.2, t)
			if end > 0:
				meteor(p, 0, 0, 5.5, cool, end)
				p.glow(0, -2, 22, GLOW, 0.4 * (1.0 - cool) * end)
		LIB.sim_draw(p, ps, H, "front")
		var f: float = (t - SELF.HIT) / 0.08
		if f > 0 and f < 1:
			p.circle(0, -6, 11 * (1.0 - f * 0.3) + 1.5, H[3])
			p.circle(0, -6, 11 * (1.0 - f * 0.3), H[1] if f < 0.5 else H[2])
			p.circle(0, -6, 7 * (1.0 - f * 0.3), C.WHITE if f < 0.5 else H[1])
		var fr: float = (t - SELF.HIT) / 0.24
		if fr > 0 and fr < 1:
			SIM.flare(p, 0, -6, 44.0 * M.pow(1.0 - fr, 1.4), 1.0 - fr, [H[6], H[4], H[2], H[1]])
		lights.draw(p)