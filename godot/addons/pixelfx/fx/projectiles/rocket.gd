const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Rocket",
	desc = "A steel rocket roars along: a flickering jet with shock diamonds and a white-hot nozzle, a thick billowing smoke trail lit by the flame, sparks shed behind.",
	tags = ["projectile", "rocket", "missile", "smoke", "fire", "directional", "loop"],
	size = Vector2i(288, 76),
	origin = Vector2i(252, 42),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
		metal = ["#0f0d16", "#25243a", "#3e4058", "#61667f", "#8e97b0", "#c4cce0", "#f2f6ff"],
		paint = ["#3a0d14", "#7c1a22", "#bd2f2c", "#ec5a45", "#ff9b7e"],
		smoke = ["#26222e", "#3d3846", "#5a5463", "#7e7887", "#a7a1ad", "#d0cad2", "#f1ecee"],
		speed = 120,
		seed = 5,
	},
}

static var OUTLINE: int = C.hex("#100d17")

const NOZZLE := -14.0
const J0 := 22.0

static func _build_ship() -> Dictionary:
	return LIB.pixel_shape(-15, -9, 30, 19, func(set: Callable) -> void:
		var body := ["4", "6", "5", "4", "3", "2", "1"]
		var seam := ["3", "4", "4", "3", "2", "1", "1"]
		var paint := ["d", "e", "e", "d", "c", "b", "a"]
		for y in range(-3, 4):
			for x in range(-11, 6):
				set.call(x, y, body[y + 3])
			set.call(-3, y, seam[y + 3])
			set.call(-9, y, paint[y + 3])
			set.call(-8, y, paint[y + 3])
		for e in [[6, 3], [7, 3], [8, 2], [9, 2], [10, 1], [11, 1], [12, 0], [13, 0]]:
			for y in range(-e[1], e[1] + 1):
				set.call(e[0], y, paint[y + 3])
		set.call(7, -2, "w")
		set.call(8, -2, "w")
		set.call(9, -1, "e")
		set.call(13, 0, "e")
		var fins := [[-13, -8], [-13, -9], [-13, -10], [-13, -11]]
		for i in fins.size():
			var a: int = fins[i][0]
			var b: int = fins[i][1]
			for x in range(a, b + 1):
				set.call(x, -4 - i, "5" if x == b else ("4" if i > 1 else "3"))
				set.call(x, 4 + i, "3" if x == b else ("1" if i > 1 else "2"))
		for y in range(-2, 3):
			set.call(-12, y, "3" if y < 0 else "2")
		for y in range(-3, 4):
			set.call(-13, y, "2" if y < -1 else "1")
		set.call(-14, -3, "h")
		set.call(-14, 3, "h")
		for y in range(-2, 3):
			set.call(-14, y, "x" if absi(y) < 2 else "h"))

static var SHIP: Dictionary = _build_ship()

static func _bob(tt: float, D: float) -> float:
	return M.jround(M.sin((tt / D) * M.TAU) * 0.62)

static func _jet(p, F: Array, x0: float, y0: float, J: float, wob: float, fr) -> void:
	var dia := []
	for i in 4:
		dia.append(3.6 + i * 4.3 + (RNG.rand(fr, i, 41) - 0.5) * 0.7)
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var fi := PackedInt32Array()
			fi.resize(F.size())
			for i in F.size():
				fi[i] = int(F[i])
			var dp := PackedFloat64Array([dia[0], dia[1], dia[2], dia[3]])
			nat.projectiles_rocket_jet(p.C, fi, dp, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(fr)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x0, y0, J, wob]))
			return
	p.shade(x0 - J - 2, y0 - 6, x0, y0 + 6, func(x: float, y: float, _o) -> Variant:
		var u: float = x0 - x
		if u < 0:
			return null
		var q: float = u / J
		if q > 1.05:
			return null
		var ady: float = absf(y - y0)
		var qq: float = minf(q, 1.0)
		var w: float = (2.6 + 2.4 * M.pow(qq, 0.7)) * (1.0 - qq * qq) * wob
		var m: float = w - ady + (RNG.rand(int(floor(x)) * 7 + int(floor(y)) * 131, fr) - 0.5) * 0.9 * minf(1.0, 0.25 + q * 2.0)
		if m < -0.5:
			return null
		if m < 0.5:
			return F[3] if q < 0.45 else F[2]
		for i in dia.size():
			if dia[i] > J * 0.72:
				break
			var d: float = absf(u - dia[i]) / (1.9 - i * 0.15) + ady / (1.7 - i * 0.25)
			if d < 1.0:
				return F[8] if (d < 0.55 and i < 3) else F[7]
		if u < 1.6 and ady < 1.6:
			return F[8]
		var lvl: float = (1.0 - ady / maxf(0.6, w)) * (1.0 - M.pow(qq, 1.5))
		return (F[7] if u < 3.0 else F[5]) if lvl > 0.62 else (F[5] if lvl > 0.38 else (F[4] if lvl > 0.16 else F[3])))

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 9)
	var Mt: Array = C.fit(o.metal, 7)
	var A: Array = C.fit(o.paint, 5)
	var SM: Array = C.fit(o.smoke, 7)
	var S = o.seed
	var D: float = META.duration
	var V = o.speed
	var fr := int(floor(t * 30.0 + 1e-6))
	var by := _bob(t, D)
	var J: float = J0 * (0.84 + 0.32 * RNG.rand(fr, S, 1))
	var wob := 0.92 + 0.16 * RNG.rand(fr, S, 2)
	var fl := J / J0
	var left: float = -META.origin[0] + 2
	var SP := [F[7], F[6], F[4], F[3]]
	var list := []
	LIB.beat(t, D, 66, S + 1, func(r) -> float: return r.range(1.1, 1.45), func(age: float, life: float, r, _i) -> void:
		var w := LIB.wake(NOZZLE - J0 * r.range(0.62, 0.8), _bob(t - age, D) + r.range(-1.0, 1.0), -r.range(75.0, 105.0), r.range(-20.0, 20.0), age, V, 3.0, 0.0)
		var k := age / life
		var rise: float = 0.5 * r.range(6.0, 16.0) * age * age
		var sway: float = M.sin(age * 2.3 + r.range(0.0, M.TAU)) * age * 2.0
		var rad: float = r.range(2.2, 3.0) + ((r.range(14.0, 19.0) if r.chance(0.25) else r.range(8.0, 13.0)) - 2.6) * (1.0 - M.exp(-2.2 * age))
		if w[0] - rad < left + 1:
			return
		var a: float = minf(1.0, age * 16.0) * M.pow(1.0 - k, 1.25) * 0.68 * M.smooth(left, left + 40, w[0] - rad)
		list.append({ x = w[0], y = w[1] - rise + sway, r = rad, a = a, b = M.clamp(0.95 - k * 0.75 + r.range(-0.08, 0.08)), w = M.exp(-age * r.range(3.5, 6.0)) })
	)
	LIB.cloud(p, list, SM, [C.mix(F[0], SM[0], 0.5), C.mix(F[1], SM[1], 0.45), C.mix(F[2], SM[2], 0.35), F[3], F[4], F[6], F[7]], { dens = 1.3, lit = 1.5 })
	p.glow(NOZZLE - J0 - 6, by, 26, F[4], 0.24 * fl)
	LIB.beat(t, D, 9, S + 4, func(r) -> float: return r.range(0.6, 1.1), func(age: float, life: float, r, _i) -> void:
		var k := 1.0 - age / life
		var w := LIB.wake(NOZZLE - J0 * 0.6, _bob(t - age, D), -r.range(40.0, 120.0), r.range(-40.0, 30.0), age, V, 2.5, -8.0)
		if w[0] < left + 2 or (k < 0.3 and RNG.rand(fr, r.int_r(0, 999)) < 0.5):
			return
		var c: int = F[6] if k > 0.6 else (F[4] if k > 0.3 else F[2])
		p.px(w[0], w[1], c)
		p.glow(w[0], w[1], 3, c, 0.35 * k)
	)
	LIB.beat(t, D, 30, S + 3, func(r) -> float: return r.range(0.08, 0.16), func(age: float, life: float, r, _i) -> void:
		var k := age / life
		var w := LIB.wake(NOZZLE - J0 * r.range(0.6, 0.9), _bob(t - age, D) + r.range(-1.5, 1.5), -r.range(10.0, 50.0), r.range(-12.0, 12.0), age, V, 4.0, -30.0)
		var idx := 7 - int(floor(M.pow(k, 0.7) * 4.0))
		var rad: float = r.range(1.2, 2.2) * (1.0 - k * 0.6)
		p.circle(w[0], w[1], rad, F[idx - 2])
		p.circle(w[0] + rad * 0.25, w[1] - rad * 0.1, rad * 0.65, F[idx])
		p.glow(w[0], w[1], rad * 2.4 + 2, F[idx], 0.2 * (1.0 - k))
	)
	LIB.beat(t, D, 30, S + 2, func(r) -> float: return r.range(0.18, 0.45), func(age: float, life: float, r, _i) -> void:
		var w := LIB.wake(NOZZLE - r.range(2.0, J0 * 0.7), _bob(t - age, D) + r.range(-1.5, 1.5), -r.range(20.0, 190.0), r.range(-80.0, 50.0), age, V, 2.6, 160.0)
		if w[0] > left + 10:
			LIB.spark(p, w[0], w[1], w[2], w[3], 1.0 - age / life, SP)
	)
	LIB.beat(t, D, 8, S + 6, func(r) -> float: return r.range(0.5, 0.8), func(age: float, life: float, r, _i) -> void:
		var w := LIB.wake(NOZZLE - r.range(4.0, J0 * 0.8), _bob(t - age, D) + r.range(-1.0, 1.0), -r.range(10.0, 80.0), r.range(-60.0, 10.0), age, V, 1.8, 170.0)
		if w[0] > left + 10:
			LIB.spark(p, w[0], w[1], w[2], w[3], 1.0 - age / life, SP, 0.5)
	)
	_jet(p, F, NOZZLE, by + 0.5, J, wob, fr + S * 31)
	p.sprite(SHIP.rows, { "o": OUTLINE, "1": Mt[1], "2": Mt[2], "3": Mt[3], "4": Mt[4], "5": Mt[5], "6": Mt[6], "a": A[0], "b": A[1], "c": A[2], "d": A[3], "e": A[4], "w": C.WHITE, "h": F[5], "x": F[8] }, SHIP.x0, SHIP.y0 + by)
	p.glow(NOZZLE - 10, by, 60, F[4], 0.28 * fl)
	p.glow_line(NOZZLE - 3, by + 0.5, NOZZLE - J * 0.9, by + 0.5, 11, F[4], 0.2)
	p.glow(NOZZLE - 1, by + 0.5, 8, F[7], 0.45)
	p.glow(NOZZLE + 3, by + 5, 12, F[4], 0.22 * fl)
