const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Nuke",
	desc = "A blinding white frame, then a fireball lifts on a thin stem into a wide rolling cap that glows from inside; a white skirt flashes and a dust surge sweeps the floor.",
	tags = ["explosion", "nuke", "mushroom", "cloud", "big", "ground", "one-shot"],
	size = Vector2i(400, 320),
	origin = Vector2i(200, 284),
	duration = 9.0,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		dust = "#8a7466",
		seed = 5,
	},
}

const FLASH := 0.05
const LIFT := 0.07
const SKIRT := [0.55, 1.75]

static var CAP: Array = ["#a0918c", "#7c6f6e", "#5f5458", "#40373f", "#271f27"].map(func(h: String) -> int: return C.hex(h))

static func wash(p, OX: float, OY: float, W: float, H: float, cx: float, cy: float, c, k: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var span: int = nat.explosions_nuke_wash(p.L, p.frame.light_x0, p.frame.light_x1, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(c)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade * p.lightK, OX, OY, W, H, cx, cy, k]))
			if span >= 0:
				var ly0 := span & 65535
				var ly1 := span >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	var rx: float = minf(OX + cx, W - OX - cx) - 4.0
	var up: float = OY + cy - 4.0
	var down: float = H - OY - cy - 4.0
	p.shade(-OX, -OY, W - OX - 1.0, H - OY - 1.0, func(x: float, y: float, out) -> void:
		var d: float = sqrt(((x - cx) / rx) * ((x - cx) / rx) + ((y - cy) / (up if y < cy else down)) * ((y - cy) / (up if y < cy else down)))
		out.l = c
		out.k = k * (1.0 - M.smooth(0.0, 1.0, d)))

static func skirt_draw(p, t: float, S: Dictionary, veil: Array, skirt: Array, back: bool) -> void:
	var u: float = (t - SKIRT[0]) / (SKIRT[1] - SKIRT[0])
	if u <= 0.0 or u >= 1.0:
		return
	var a: float = minf(1.0, u / 0.06) * M.pow(1.0 - u, 1.5) * 0.6
	var cap_r: float = (S.ring + S.tube) * 1.1
	var y0: float = S.y + S.tube * 0.3
	var y1: float = S.y * 0.55
	if not back:
		for q in veil:
			var ev: float = u * u * q.e
			var R: float = cap_r * q.w * (1.0 + ev * 0.2)
			p.disc(M.cos(q.a) * R + q.dx * ev * 10.0, S.y + M.sin(q.a) * (S.tube * 1.15 + 6.0) * q.w + q.dy * ev * 8.0, q.s * (1.0 - 0.5 * u), C.WHITE, a * 0.38)
	for q in skirt:
		var z: float = M.sin(q.ph)
		if (z < 0.0) != back:
			continue
		var R: float = lerpf(cap_r * 0.82, 13.0, M.pow(q.v, 0.6)) * q.w
		var ev: float = u * u * q.e
		var x: float = M.cos(q.ph) * R * (1.0 + ev * 0.25) + q.dx * ev * 10.0
		var y: float = lerpf(y0, y1, q.v) + z * R * 0.18 + q.dy * ev * 8.0
		p.disc(x, y, q.s * (1.0 - 0.55 * u), C.WHITE, a * (0.3 if back else 0.55) * (1.0 - q.v * 0.3))
	if u < 0.7:
		var R: float = 13.0 * 1.25
		var kk: float = 1.0 - u / 0.7
		for i in 64:
			var g: float = (float(i) / 64.0) * M.TAU
			var z: float = M.sin(g)
			if (z < 0.0) != back:
				continue
			p.dot(M.cos(g) * R * (1.0 + u * 0.6), y1 + 2.0 + z * R * 0.22, C.WHITE, kk * (0.6 if back else 1.0))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/nuke.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const FLASH := 0.05
	const LIFT := 0.07
	const SKIRT := [0.55, 1.75]

	var F: Array
	var FR: Array
	var R
	var dust: int
	var DUST: Array
	var X0: float
	var X1: float
	var Y0: float
	var Y1: float
	var ps
	var lights
	var plume
	var column
	var veil := []
	var skirt := []
	var _veil_f64 := PackedFloat64Array()
	var _skirt_f64 := PackedFloat64Array()
	var t := 0.0
	var boomed := false

	func _init(o: Dictionary) -> void:
		F = CL.fit(o.palette, 8)
		FR = LIB.fire_ramp(F)
		R = RNG.Rng.new(o.seed)
		dust = CL.hex(o.dust)
		DUST = [
			CL.mix(dust, CL.WHITE, 0.22), dust,
			CL.mix(dust, CL.hex("#3a3040"), 0.35),
			CL.mix(dust, CL.hex("#2a2330"), 0.6),
			CL.mix(dust, CL.hex("#1c1720"), 0.8),
		]
		X0 = -SELF.META.origin[0] + 3
		X1 = SELF.META.size[0] - SELF.META.origin[0] - 3
		Y0 = -SELF.META.origin[1] + 3
		Y1 = SELF.META.size[1] - SELF.META.origin[1] - 3
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [F[6], F[5], F[3], F[2]] })
		lights = SIM.Lights.new()
		plume = LIB.Plume.new(R, {
			x = 0.0, y = -26.0, rise = 152.0, tau = 1.7, drift = 3.0, tube = [14.0, 26.0], ring = [4.0, 46.0], grow = 1.6,
			n = 50, size = [9.5, 14.5], swell = 0.45, spin = 2.4, spinTau = 2.4, heat = 1.25, cool = 0.42, under = 0.6,
			tilt = 0.16, squash = 0.48, fade = [6.0, 8.3], spread = 26.0, style = 1, inner = true, hollow = true, fray = [4.0, 1.6, 6.4],
		})
		plume.onFray = _on_fray
		column = LIB.Column.new(R, { w = 3.5, foot = 22.0, speed = 125.0, size = [5.5, 7.0], n = 84, sway = 1.4, style = 1 })
		_veil_f64.resize(72 * 6)
		for i in 72:
			var vq := { a = -PI * ((i + R.range(0.2, 0.8)) / 72.0), s = R.range(6.0, 10.0), w = R.range(0.97, 1.06), e = R.range(0.6, 1.3), dx = R.range(-1.0, 1.0), dy = R.range(-1.0, 0.2) }
			veil.append(vq)
			_veil_f64[i * 6 + 0] = float(vq.a)
			_veil_f64[i * 6 + 1] = float(vq.s)
			_veil_f64[i * 6 + 2] = float(vq.w)
			_veil_f64[i * 6 + 3] = float(vq.e)
			_veil_f64[i * 6 + 4] = float(vq.dx)
			_veil_f64[i * 6 + 5] = float(vq.dy)
		_skirt_f64.resize(110 * 7)
		for i in 110:
			var sq := { ph = R.range(0.0, M.TAU), v = R.range(0.0, 1.0), s = R.range(5.0, 9.0), w = R.range(0.9, 1.06), e = R.range(0.6, 1.3), dx = R.range(-1.0, 1.0), dy = R.range(-1.0, 0.4) }
			skirt.append(sq)
			_skirt_f64[i * 7 + 0] = float(sq.ph)
			_skirt_f64[i * 7 + 1] = float(sq.v)
			_skirt_f64[i * 7 + 2] = float(sq.s)
			_skirt_f64[i * 7 + 3] = float(sq.w)
			_skirt_f64[i * 7 + 4] = float(sq.e)
			_skirt_f64[i * 7 + 5] = float(sq.dx)
			_skirt_f64[i * 7 + 6] = float(sq.dy)

	func _on_fray(x: float, y: float, r: float, ux: float, uy: float) -> void:
		ps.spawn(SIM.P.SMOKE, x, y, ux * R.range(10.0, 26.0), uy * R.range(4.0, 12.0) - R.range(2.0, 8.0), R.range(1.0, 1.7), SELF.CAP[R.int_r(0, 1)], r * R.range(0.3, 0.45))

	func top() -> float:
		var S: Dictionary = plume.shape()
		return S.y + S.tube * 0.3

	func boom() -> void:
		lights.add(0, -60, 150, F[4], 0.7, 1.6)
		for i in 26:
			var a: float = R.range(-PI, 0.0)
			var d: float = R.range(4.0, 22.0)
			var sp: float = R.range(40.0, 160.0)
			ps.spawn(SIM.P.FIRE, M.cos(a) * d, -26.0 + M.sin(a) * d, M.cos(a) * sp, M.sin(a) * sp * 0.7 - 30.0, R.range(0.6, 1.1), 0, R.range(7.0, 12.0), 0, (SIM.PF.SMOKES | SIM.PF.BIG) if R.chance(0.5) else 0)
		for i in 90:
			var a: float = R.range(-PI - 0.3, 0.3)
			var sp: float = R.range(200.0, 420.0)
			ps.spawn(SIM.P.SPARK, M.cos(a) * 18.0, -26.0 + M.sin(a) * 18.0, M.cos(a) * sp, M.sin(a) * sp - 60.0, R.range(0.3, 0.8))
		for i in 50:
			var a: float = R.range(-PI, 0.0)
			var sp: float = R.range(30.0, 140.0)
			ps.spawn(SIM.P.EMBER, M.cos(a) * 20.0, -26.0 + M.sin(a) * 20.0, M.cos(a) * sp, M.sin(a) * sp - 60.0, R.range(1.6, 3.4), F[3])
		for i in 120:
			var slow: bool = i >= 92
			var a: float = R.range(0.0, M.TAU)
			var c: float = M.cos(a)
			var s: float = M.sin(a)
			var sp: float = R.range(110.0, 200.0) if slow else R.range(240.0, 440.0)
			ps.spawn(SIM.P.SMOKE, c * 14.0, s * 14.0 * 0.16 - R.range(1.0, 3.0), c * sp, s * sp * (0.06 if s > 0.0 else 0.14) - R.range(0.0, 6.0 if slow else 3.0), R.range(1.8, 3.0), dust, R.range(8.0, 11.0) if slow else R.range(5.0, 9.0), R.range(0.05, 0.2))
		for i in 40:
			var u: float = R.range(-1.0, 1.0)
			var a: float = -PI / 2.0 + u * 0.7
			var sp: float = R.range(150.0, 380.0) * (1.0 - 0.4 * absf(u))
			ps.spawn(SIM.P.GRIT, u * 12.0, -1, M.cos(a) * sp, M.sin(a) * sp, R.range(1.2, 2.0), R.pick([DUST[0], DUST[1], DUST[2]]), 2.0 if R.chance(0.4) else 1.0)

	func update(dt: float) -> void:
		t += dt
		if not boomed and t >= LIFT:
			boomed = true
			boom()
		if t >= LIFT:
			plume.update(dt)
		var S: Dictionary = plume.shape()
		var hot: float = plume.hot()
		column.update(dt, top(), 1.0 if (t > 0.35 and t < 4.9) else 0.0)
		if t > 0.9 and t < 4.6 and R.chance(9.0 * dt):
			var s: int = R.sign_r()
			ps.spawn(SIM.P.VAPOUR, s * R.range(50.0, 160.0), -R.range(2.0, 6.0), -s * R.range(20.0, 45.0), -R.range(0.0, 6.0), R.range(1.2, 1.8), DUST[1], R.range(5.0, 8.0))
		if t > 0.3 and t < 3.4 and R.chance(14.0 * hot * dt):
			var a: float = R.range(0.0, M.TAU)
			ps.spawn(SIM.P.EMBER, S.x + M.cos(a) * (S.ring + S.tube), S.y + M.sin(a) * S.tube * 0.5, M.cos(a) * R.range(30.0, 80.0), -R.range(10.0, 50.0), R.range(1.4, 2.6), F[3])
		LIB.draft(ps, dt, { x = 0.0, top = S.y + S.tube * 0.3, w = 9.0, up = 160.0, pull = 120.0, low = 14.0, reach = 170.0, k = 1.0 - M.smooth(4.4, 5.4, t) })
		ps.update(dt)
		LIB.cull(ps, X0, Y0, X1, Y1)
		LIB.fade_edges(ps, X0, X1, 34.0, Y1)
		lights.update(dt)

	func _draw_skirt(p, S: Dictionary, back: bool) -> void:
		var u: float = (t - SKIRT[0]) / (SKIRT[1] - SKIRT[0])
		if u <= 0.0 or u >= 1.0:
			return
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat_sk = p._get_nat()
			if nat_sk != null:
				nat_sk.explosions_nuke_skirt(p.C, _veil_f64, _skirt_f64, PackedInt32Array([72, 110, p.w, p.h, p.ox, p.oy, 1 if back else 0, CL.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, u, S.y, S.tube, S.ring]))
				return
		SELF.skirt_draw(p, t, S, veil, skirt, back)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		if t < FLASH:
			return
		var S: Dictionary = plume.shape()
		var k: float = (t - LIFT) / 0.8
		if k > 0.0 and k < 1.0:
			SIM.band(p, 0, 0.5, 196.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 5.0 * (1.0 - k)), 1.15 - k, [DUST[2], DUST[0], F[5], F[7]], func(g: float) -> bool: return M.sin(g) < 0.0)
		LIB.draw_ps(p, ps, "back", FR)
		_draw_skirt(p, S, true)
		plume.draw(p, FR, SELF.CAP)
		var E: float = plume.ember()
		var gone: float = M.smooth(plume.o.fade[0], plume.o.fade[1] - 0.6, t - LIFT)
		if gone < 1.0:
			var hy: float = S.y + S.tube * 0.42
			var rx: float = S.ring * 0.7 + 5.0
			var ry: float = S.tube * 0.28 + 2.0
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat_h = p._get_nat()
				if nat_h != null:
					nat_h.explosions_nuke_haze(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(SELF.CAP[4]), int(FR[5]), int(FR[6])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, hy, rx, ry, E, gone]))
				else:
					LIB.haze(p, 0, hy, rx, ry,
						func(d: float) -> int: return CL.mix(SELF.CAP[4], FR[5 if d < 0.3 * E else 6], 0.75 * E) if d < 0.55 * E else SELF.CAP[4],
						func(d: float) -> float: return (0.8 if d < 0.6 else (0.5 if d < 0.85 else 0.22)) * (1.0 - gone))
			else:
				LIB.haze(p, 0, hy, rx, ry,
					func(d: float) -> int: return CL.mix(SELF.CAP[4], FR[5 if d < 0.3 * E else 6], 0.75 * E) if d < 0.55 * E else SELF.CAP[4],
					func(d: float) -> float: return (0.8 if d < 0.6 else (0.5 if d < 0.85 else 0.22)) * (1.0 - gone))
		column.draw(p, top(), FR, DUST, M.clamp(1.0 - t / 1.8), E * 0.8)
		_draw_skirt(p, S, false)
		LIB.pool(p, 0, 1, 140.0, 16.0, F[3], 0.3 * plume.hot())

	func draw(p, t2: float, o: Dictionary) -> void:
		if t < FLASH:
			SELF.wash(p, SELF.META.origin[0], SELF.META.origin[1], SELF.META.size[0], SELF.META.size[1], 0.0, -40.0, CL.WHITE, 1.6)
			p.circle(0, -40, 64, CL.WHITE)
			return
		var k: float = (t - LIFT) / 0.8
		if k > 0.0 and k < 1.0:
			SIM.band(p, 0, 0.5, 196.0 * M.ease("outCubic", k), 0.16, maxf(1.0, 5.0 * (1.0 - k)), 1.15 - k, [DUST[2], DUST[0], F[5], F[7]], func(g: float) -> bool: return M.sin(g) >= 0.0)
		var f: float = (t - FLASH) / 0.13
		if f < 1.0:
			var r: float = 22.0 + 8.0 * f
			p.circle(0, -26, r + 1.5, F[2])
			p.circle(0, -26, r, F[6] if f < 0.5 else F[5])
			p.circle(0, -26, r * 0.62, CL.WHITE if f < 0.5 else F[6])
		LIB.draw_ps(p, ps, "front", FR)
		var u: float = (t - FLASH) / 0.7
		if u < 1.0:
			var r: float = 30.0 + 250.0 * M.ease("outCubic", u)
			var cy: float = -26.0
			var OX: float = SELF.META.origin[0]
			var OY: float = SELF.META.origin[1]
			var rc_n: int = CL.WHITE if u < 0.3 else F[6]
			var rwd_n: float = maxf(1.0, 2.5 * (1.0 - u))
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
				p._get_nat().explosions_ring_clipped(p.C, PackedInt32Array([1, p.w, p.h, p.ox, p.oy, rc_n]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, cy, r, rwd_n, u, OX, OY]))
			else:
				p.ring(0, cy, r, rwd_n, rc_n, func(_v: float, a: float) -> float: return 0.0 if (cy + M.sin(a) * r > 0.0 or absf(M.cos(a) * r) > OX - 3 or cy + M.sin(a) * r < 3.0 - OY) else 1.1 - u)
			LIB.glow_dome(p, 0, cy, r, 7, F[5], 0.3 * (1.0 - u), [3.0 - OX, 3.0 - OY, SELF.META.size[0] - OX - 4.0, 0.0])
		var w: float = M.exp(-(t - FLASH) / 0.13)
		if w > 0.02:
			SELF.wash(p, SELF.META.origin[0], SELF.META.origin[1], SELF.META.size[0], SELF.META.size[1], 0.0, -40.0, CL.WHITE, 0.9 * w)
		lights.draw(p)
