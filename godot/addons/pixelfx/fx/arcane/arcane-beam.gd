extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Arcane beam",
	desc = "A beam fires right from the hand: a white core, strands twisting round it, pulses running down it, a flaring source and an end that sprays sparks.",
	tags = ["arcane", "beam", "laser", "ray", "magic", "directional", "loop"],
	size = Vector2i(264, 100),
	origin = Vector2i(26, 84),
	duration = 1.2,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 10,
	},
}

const ACT := {
	target = { x = 186 },
	poses = [
		[-0.62, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -3 }],
		[-0.3, { crouch = 4, fx = 1, fy = -20, bx = 4, by = -22, ffx = 9, fbx = -7, x = -3, lean = -3 }],
		[-0.04, { crouch = 5, fx = 1, fy = -20, bx = 4, by = -22, ffx = 9, fbx = -7, x = -3, lean = -4 }],
		[0, { crouch = 3, fx = 18, fy = -24, bx = 13, by = -20, ffx = 11, fbx = -9, x = -3, lean = 4, toeB = true }, "snap"],
		[0.3, { crouch = 4, fx = 18, fy = -24, bx = 13, by = -20, ffx = 11, fbx = -9, x = -3, lean = 4, toeB = true }],
		[0.6, { crouch = 5, fx = 18, fy = -24, bx = 13, by = -20, ffx = 11, fbx = -9, x = -3, lean = 3, toeB = true }],
		[0.9, { crouch = 4, fx = 18, fy = -24, bx = 13, by = -20, ffx = 11, fbx = -9, x = -3, lean = 4, toeB = true }],
		[1.2, { crouch = 3, fx = 18, fy = -24, bx = 13, by = -20, ffx = 11, fbx = -9, x = -3, lean = 4, toeB = true }],
	],
	hits = [{ t = 0.1, push = 0.5, straw = 3, flash = 0.02, y = -24 }, { t = 0.7, push = 0.5, straw = 3, flash = 0.02, y = -24 }],
	dust = [{ t = 0, x = -10, n = 5, dir = -1 }],
}

const D := 1.2
const HX := 15.0
const HY := -24.0
const L := 168.0
const W := 6.0

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 8)
	var ph := t / D
	var S: int = o.seed
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_arcane_beam_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(F), PackedInt32Array([p.w, p.h, p.ox, p.oy, S]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t]))
			LIB._merge_ly(p, sp_ly)
			return
	var EX := HX + L
	var LV := [C.WHITE, F[6], F[5], F[4], F[3], F[2]]
	var d := 0.0
	while d <= L:
		var x := HX + d
		var w: float = W * (1.0 + 0.12 * M.sin(d * 0.35 - ph * M.TAU * 8.0)) * minf(1.0, (d + 3.0) / 7.0)
		var pulse := 1 if M.fract(d * 0.025 - ph * 4.0) < 0.07 else 0
		var q0 := -w * 1.3
		while q0 <= w * 1.3:
			var q: float = absf(q0) / w
			var y := HY + q0
			var lv := 0 if q < 0.2 else (1 if q < 0.4 else (2 if q < 0.62 else (3 if q < 0.85 else (4 if q < 1.0 else 5))))
			lv = maxi(0, lv - pulse)
			if lv == 5 and LIB.bayer(x, y) > (1.3 - q) / 0.3:
				q0 += 0.5
				continue
			p.px(x, y, LV[lv])
			q0 += 0.5
		for s in 3:
			var a := d * 0.17 - ph * M.TAU * 6.0 + (s * M.TAU) / 3.0
			var off := M.sin(a) * w * 1.05
			if M.cos(a) > -0.15:
				p.dot(x, HY + off, C.WHITE if M.cos(a) > 0.55 else F[6])
		if (int(M.jround(d * 2.0)) & 11) == 0:
			p.glow(x, HY, w * 2.2 + 4.0, F[5], 0.2)
		d += 0.5

	var fr := 4.2 + M.sin(ph * M.TAU * 10.0) * 0.6
	for i in 4:
		var a := ph * M.TAU * 2.5 + (i * M.TAU) / 4.0
		var l := 7.0 + 3.0 * M.sin(ph * M.TAU * 6.0 + i)
		p.line(HX, HY, HX + M.cos(a) * l, HY + M.sin(a) * l, func(u: float, _v: float) -> int: return C.WHITE if u < 0.5 else F[6], func(u: float, _v: float) -> float: return 1.0 if u < 0.6 else 1.6 - u)
	p.circle(HX, HY, fr + 1.5, F[4])
	p.circle(HX, HY, fr, F[6])
	p.circle(HX, HY, fr * 0.6, C.WHITE)
	p.glow(HX, HY, 32.0, F[5], 0.8)
	FLY.cycle(t, D, 10, S * 3 + 1, 0.18, func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var a := r.range(0, M.TAU)
		var dd := 16.0 * (1.0 - age / life) + 3.0
		p.dot(HX + M.cos(a) * dd, HY + M.sin(a) * dd, C.WHITE if age / life > 0.6 else F[6]))

	var ir := 5.0 + M.sin(ph * M.TAU * 12.0) * 0.8
	for i in 7:
		var a := PI + (i - 3) * 0.36
		var l := 8.0 + 8.0 * absf(M.loop_noise(ph, 4.0, S * 7 + i))
		p.line(EX, HY, EX + M.cos(a) * l, HY + M.sin(a) * l, func(u: float, _v: float) -> int: return C.WHITE if u < 0.4 else (F[5] if i % 2 else F[6]), func(u: float, _v: float) -> float: return 1.0 if u < 0.6 else 1.6 - u)
	for k in 3:
		var q := M.fract(ph * 3.0 + k / 3.0)
		p.ring(EX, HY, 3.0 + 15.0 * M.ease("outCubic", q), maxf(1.0, 2.0 * (1.0 - q)), C.WHITE if q < 0.25 else F[5], 1.1 - q)
	p.circle(EX, HY, ir + 1.5, F[4])
	p.circle(EX, HY, ir, F[6])
	p.circle(EX, HY, ir * 0.55, C.WHITE)
	p.glow(EX, HY, 40.0, F[5], 0.9)
	p.glow(EX, HY, 12.0, C.WHITE, 0.6)
	FLY.cycle(t, D, 220, S * 3 + 2, func(g: RNG.Rng) -> float: return g.range(0.18, 0.5), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var a := PI * 1.5 + r.range(-1.7, 0.45)
		var sp := r.range(70, 260)
		var vx := M.cos(a) * sp
		var vy := M.sin(a) * sp - 30.0
		var xy := FLY.fly(EX, HY, vx, vy, age, 480.0, 2.2)
		var uv := FLY.flyV(vx, vy, age, 480.0, 2.2)
		var kk := 1.0 - age / life
		var x: float = xy[0]
		var y: float = xy[1]
		if y > -1:
			return
		var head: int = C.WHITE if kk > 0.6 else (F[6] if kk > 0.3 else F[5])
		var ux: float = uv[0]
		var uy: float = uv[1]
		var sp2 := sqrt(ux * ux + uy * uy)
		if sp2 == 0.0:
			sp2 = 1.0
		var ln := minf(8.0, 1.0 + sp2 * 0.022)
		p.line(x - (ux / sp2) * ln, y - (uy / sp2) * ln, x, y, func(u: float, _v: float) -> int: return head if u > 0.5 else F[4])
		p.glow(x, y, 3.0, head, 0.45 * kk))
	FLY.cycle(t, D, 6, S * 3 + 3, 0.3, func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var kk := M.sin((age / life) * PI)
		SIM.sparkle(p, EX + r.range(-12, 4), HY + r.range(-12, 12), 1.0 + 2.5 * kk, F[6], F[5], 0.4 * kk))
	FLY.cycle(t, D, 7, S * 3 + 5, func(g: RNG.Rng) -> float: return g.range(0.8, 1.2), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var q := age / life
		var x := EX + r.range(-8, 4) - q * 6.0
		var y := HY - 4.0 - q * r.range(14, 24)
		var rad := r.range(3, 5) * (0.7 + 0.8 * q)
		p.disc_falloff(x, y, rad, F[4], 0.28 * M.sin(q * PI), 2))
	FLY.cycle(t, D, 16, S * 3 + 4, func(g: RNG.Rng) -> float: return g.range(0.3, 0.6), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var q := age / life
		var x := HX + r.range(10, L - 10) + q * 20.0
		var y := HY + r.sign_r() * (W + 1.0 + q * r.range(4, 10))
		LIB.mote(p, x, y, 40.0, (y - HY) * 1.5, F[6] if r.chance(0.5) else F[5], 0.6, 1.0 - q, 0.3))
	p.glow(EX, -1, 30.0, F[5], 0.25)
	p.glow(HX + L / 2.0, -1, 60.0, F[4], 0.12)
