extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Arcane orb",
	desc = "A floating orb of smoky violet glass with a swirl turning round a white-hot heart, two tilted rings of light orbiting behind and in front.",
	tags = ["arcane", "orb", "sphere", "magic", "floating", "loop"],
	size = Vector2i(136, 112),
	origin = Vector2i(68, 104),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 6,
	},
}

const D := 2.4
const RAD := 17.0
const Y0 := -52.0
const RINGS := [
	{ r = 31.0, sy = 0.24, rot = 0.36, beads = 3, turn = 2.0, c = 0 },
	{ r = 27.0, sy = 0.3, rot = -0.55, beads = 2, turn = -3.0, c = 1 },
]

static func setup(t: float) -> Dictionary:
	var ph := t / D
	return { ph = ph, cx = 0.0, cy = Y0 + M.sin(ph * M.TAU) * 2.0 }

static func ring(p, F: Array, s: Dictionary, R: Dictionary, near: bool) -> void:
	var ph: float = s.ph
	var cx: float = s.cx
	var cy: float = s.cy
	var rot: float = R.rot + 0.12 * M.sin(ph * M.TAU + R.c)
	var cr := M.cos(rot)
	var sr := M.sin(rot)
	var n := int(ceil(R.r * M.TAU * 1.5))
	var pos := func(g: float) -> Array:
		var lx: float = M.cos(g) * R.r
		var ly: float = M.sin(g) * R.r * R.sy
		return [cx + lx * cr - ly * sr, cy + lx * sr + ly * cr]
	for j in n:
		var g := (float(j) / n) * M.TAU
		var z := M.sin(g)
		if (z > 0.0) != near:
			continue
		var xy: Array = pos.call(g)
		p.dot(xy[0], xy[1], F[5] if near else F[4], 0.7 if near else 0.4)
	for b in R.beads:
		var g: float = ph * M.TAU * R.turn + (b * M.TAU) / R.beads
		for k in 7:
			var gg := g - signf(R.turn) * k * 0.07
			var z := M.sin(gg)
			if (z > 0.0) != near:
				continue
			var xy: Array = pos.call(gg)
			p.dot(xy[0], xy[1], C.WHITE if k == 0 else (F[6] if k < 3 else F[5]), 1.0 if k < 4 else 1.0 - (k - 3) / 4.0)
			if k == 0:
				p.glow(xy[0], xy[1], 7.0 if near else 5.0, F[6], 0.5 if near else 0.25)

static func orb(p, F: Array, s: Dictionary) -> void:
	var ph: float = s.ph
	var cx: float = s.cx
	var cy: float = s.cy
	p.disc(cx, cy, RAD, func(d: float, _a: float) -> int: return F[2] if d > 0.82 else F[1], func(d: float, _a: float) -> float: return 0.32 + 0.5 * d * d)
	for arm in [[0.0, 1], [PI, 1], [PI / 2.0, 0], [(3.0 * PI) / 2.0, 0]]:
		var s0: float = arm[0]
		var main: int = arm[1]
		var u := 0.08
		while u <= 0.85:
			var a := ph * M.TAU * 2.0 + s0 + u * 3.4
			var r := u * RAD * 0.92
			var x := cx + M.cos(a) * r
			var y := cy + M.sin(a) * r
			var fade := 1.0 if u < 0.6 else 1.0 - (u - 0.6) / 0.25
			if main == 0:
				p.dot(x, y, F[4], fade * 0.8)
				u += 0.012
				continue
			var b := a - 0.16
			p.dot(cx + M.cos(b) * r, cy + M.sin(b) * r, F[6] if u < 0.4 else F[5], fade)
			p.dot(x, y, C.WHITE if u < 0.3 else (F[6] if u < 0.55 else F[5]), fade)
			u += 0.012
	var pulse := 0.85 + 0.15 * M.sin(ph * M.TAU * 3.0)
	p.circle(cx, cy, 3.6 * pulse + 1.0, F[5])
	p.circle(cx, cy, 2.8 * pulse, F[6])
	p.circle(cx, cy, 1.7 * pulse, C.WHITE)
	p.ring(cx, cy, RAD + 0.4, 1.0, F[5])
	p.ring(cx, cy, RAD + 1.3, 1.0, F[2], 0.8)
	var a := 3.5
	while a < 4.7:
		p.dot(cx + M.cos(a) * (RAD - 2.4), cy + M.sin(a) * (RAD - 2.4), C.WHITE if a > 3.85 and a < 4.35 else F[6])
		a += 0.03
	p.circle(cx - RAD * 0.42, cy - RAD * 0.5, 1.3, C.WHITE)
	p.dot(cx + RAD * 0.52, cy + RAD * 0.55, F[6])
	p.glow(cx, cy, 20.0, F[6], 0.26 * pulse)
	p.glow_ring(cx, cy, RAD, 6.0, F[5], 0.25)

static func motes(p, F: Array, s: Dictionary, S: int, near: bool) -> void:
	var ph: float = s.ph
	var cx: float = s.cx
	var cy: float = s.cy
	for i in 8:
		var a := fposmod(i * 2.4 + S, M.TAU) + ph * M.TAU * (1.0 if i % 2 else -1.0) * (1 + (i % 3))
		var rr := RAD + 5.0 + fmod(i * 0.37, 1.0) * 12.0
		var tilt := (fmod(i * 0.71, 1.0) - 0.5) * 1.4
		var x0 := M.cos(a) * rr
		var z := M.sin(a)
		if (z > 0.0) != near:
			continue
		var x := cx + x0 * M.cos(tilt)
		var y := cy + x0 * M.sin(tilt) + z * rr * 0.28
		var dir := 1.0 if i % 2 else -1.0
		p.dot(x, y, C.WHITE if near else F[5])
		p.dot(x - dir, y, F[6] if near else F[4], 1.0 if near else 0.6)
		if near:
			p.dot(x - 2.0 * dir, y, F[4], 0.6)
			p.glow(x, y, 5.0, F[6], 0.35)
	if not near:
		return
	FLY.cycle(ph * D, D, 10, S * 3 + 1, func(g: RNG.Rng) -> float: return g.range(0.6, 1.0), func(age: float, life: float, r: RNG.Rng, _i: int) -> void:
		var a := r.range(0, M.TAU)
		var q := age / life
		var dd := RAD + 1.0 + q * r.range(8, 18)
		var x := cx + M.cos(a) * dd
		var y := cy + M.sin(a) * dd - q * 10.0
		LIB.mote(p, x, y, M.cos(a) * 25.0, M.sin(a) * 25.0 - 12.0, F[6] if r.chance(0.5) else F[5], 0.6, 1.0 - q, 0.3))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 8)
	var s := setup(t)
	var lift: float = (s.cy - Y0) / 2.0
	p.glow(0, -1, 36.0, F[4], 0.26 - 0.04 * lift)
	for x in range(-20, 21):
		var u := absf(x + 0.5) / 20.0
		p.dot(x, 0, F[6] if u < 0.3 else F[5], (1.1 - u) * (0.9 - 0.15 * lift))
	p.glow(s.cx, s.cy, 60.0, F[4], 0.36)
	var used_nat_b := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_arcane_orb_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(F), PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, s.ph, s.cx, s.cy, RAD]))
			LIB._merge_ly(p, sp_ly)
			used_nat_b = true
	if not used_nat_b:
		for R in RINGS:
			ring(p, F, s, R, false)
	motes(p, F, s, o.seed, false)

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 8)
	var s := setup(t)
	var used_nat_f := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp_ly: int = nat.kfa_arcane_orb_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, LIB._pack_i32(F), PackedInt32Array([p.w, p.h, p.ox, p.oy, 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, s.ph, s.cx, s.cy, RAD]))
			LIB._merge_ly(p, sp_ly)
			p.glow_ring(s.cx, s.cy, RAD, 6.0, F[5], 0.25)
			used_nat_f = true
	if not used_nat_f:
		orb(p, F, s)
		for R in RINGS:
			ring(p, F, s, R, true)
	motes(p, F, s, o.seed, true)
	SIM.sparkle(p, s.cx - RAD * 0.42, s.cy - RAD * 0.5, 1.5 + maxf(0.0, M.sin(s.ph * M.TAU * 2.0)) * 2.0, F[6], F[5], 0.3)
