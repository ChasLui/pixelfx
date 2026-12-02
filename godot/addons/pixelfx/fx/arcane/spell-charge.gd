extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Spell charge",
	desc = "Energy gathers in the caster's hand: streaks and motes spiral in, rings collapse into a swelling orb that crackles with arcs, ready to fire.",
	tags = ["arcane", "charge", "spell", "orb", "cast", "magic", "loop"],
	size = Vector2i(120, 86),
	origin = Vector2i(44, 80),
	duration = 1.6,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 5,
	},
}

const ACT := {
	poses = [
		[-0.46, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = -3 }],
		[-0.12, { crouch = 3, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 2 }],
		[0.0, { crouch = 4, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 2 }],
		[0.4, { crouch = 5, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 2 }],
		[0.8, { crouch = 4, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 3 }],
		[1.2, { crouch = 5, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 2 }],
		[1.6, { crouch = 4, fx = 18, fy = -22, bx = 11, by = -17, ffx = 10, fbx = -8, x = -3, lean = 2 }],
	],
}

const D := 1.6
const HX := 15.0
const HY := -22.0
const RINGS := 4
const RT := 0.5

static func _since_last(t: float) -> float:
	var m := INF
	for k in RINGS:
		var l := (k * D) / RINGS + RT
		var v := fmod(t - l, D)
		v = fmod(v + D, D)
		m = minf(m, v)
	return m

static func _orb(p, F: Array, x: float, y: float, r: float, t: float, ph: float) -> void:
	for i in 8:
		var a := (float(i) / 8.0) * M.TAU + ph * (M.TAU / 8.0) * 3.0
		var l := (1.5 + 4.5 * absf(M.loop_noise(ph, 3.0, i * 7 + 1))) * (0.7 if i % 2 else 1.0)
		var x0 := x + M.cos(a) * (r + 1.2)
		var y0 := y + M.sin(a) * (r + 1.2)
		p.line(x0, y0, x0 + M.cos(a) * l, y0 + M.sin(a) * l, func(u: float, _v: float) -> int: return F[6] if u < 0.4 else (F[4] if i % 2 else F[5]), func(u: float, _v: float) -> float: return 1.0 if u < 0.6 else 1.6 - u)
	p.circle(x, y, r + 1.3, F[4])
	p.circle(x, y, r + 0.3, F[5])
	p.circle(x - r * 0.12, y - r * 0.12, r * 0.8, F[6])
	p.circle(x, y, r * 0.5, C.WHITE)
	var Rw = RNG.rng(int(floor(t * 15.0)), 77)
	for _i in 3:
		var a := Rw.range(0, M.TAU)
		var paths: Array = LIB.arc(Rw, x + M.cos(a) * r * 0.4, y + M.sin(a) * r * 0.4, x + M.cos(a + Rw.range(-0.6, 0.6)) * (r + 0.6), y + M.sin(a + Rw.range(-0.6, 0.6)) * (r + 0.6), { jag = 0.45, forks = 0 })
		p.polyline(paths[0].pts, func(u: float, _v: float) -> int: return C.WHITE if u < 0.6 else F[6])
	p.px(x - r * 0.5, y - r * 0.62, C.WHITE)

static func _ring_at(p, F: Array, x: float, y: float, rr: float, sy: float, rot: float, q: float) -> void:
	var n := int(ceil(rr * M.TAU * 1.4))
	var c := M.cos(rot)
	var s := M.sin(rot)
	var col: int = C.WHITE if q > 0.85 else (F[6] if q > 0.55 else F[5])
	var a := minf(1.0, q * 3.0)
	for j in n:
		var g := (float(j) / n) * M.TAU
		var lx := M.cos(g) * rr
		var ly := M.sin(g) * rr * sy
		var px := x + lx * c - ly * s
		var py := y + lx * s + ly * c
		if py > -0.5:
			continue
		p.dot(px, py, col, a)
		if j % 10 == 0:
			p.glow(px, py, 5.0, F[5], 0.12 * a)

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 8)
	var ph := t / D
	var S: int = o.seed
	var f := int(floor(t * 30.0))
	var since := _since_last(t)
	var swell := M.exp(-M.pow(since / 0.07, 2.0)) + 0.5 * M.exp(-M.pow(since / 0.18, 2.0))
	var r := 6.1 + 0.5 * M.sin(ph * M.TAU * 4.0) + 1.4 * swell
	var jit := (1 if f % 2 else -1) if swell > 0.4 else 0
	var x := HX + jit
	var y := HY
	FLY.cycle(t, D, 110, S * 3 + 1, func(g: RNG.Rng) -> float: return g.range(0.2, 0.34), func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var a0 := R.range(2.8, 5.75)
		var d0 := R.range(20, 52)
		var spin := R.range(0.6, 1.3)
		var q := age / life
		var dq := d0 * (1.0 - q * q) + r
		var px := HX + M.cos(a0 + spin * q * q) * dq
		var py := HY + M.sin(a0 + spin * q * q) * dq * 0.92
		var q2 := minf(1.0, q + 0.02)
		var dq2 := d0 * (1.0 - q2 * q2) + r
		var qx := HX + M.cos(a0 + spin * q2 * q2) * dq2
		var qy := HY + M.sin(a0 + spin * q2 * q2) * dq2 * 0.92
		var col: int = F[6] if R.chance(0.55) else F[5]
		LIB.streak(p, px, py, (qx - px) / (0.02 * life), (qy - py) / (0.02 * life), col, minf(1.0, q * 4.0) * (1.0 - M.smooth(0.9, 1.0, q)), 7.0, 0.4 * (1.0 - M.smooth(0.6, 0.9, q))))
	FLY.cycle(t, D, 56, S * 3 + 2, func(g: RNG.Rng) -> float: return g.range(0.4, 0.7), func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var a0 := R.range(2.6, 5.2)
		var d0 := R.range(12, 32)
		var spin := R.range(1.0, 2.2)
		var size := R.range(0.6, 1.0)
		var q := age / life
		var dq := d0 * (1.0 - M.ease("inQuad", q)) + r
		var px := HX + M.cos(a0 + spin * q) * dq
		var py := HY + M.sin(a0 + spin * q) * dq
		var q2 := minf(1.0, q + 0.02)
		var dq2 := d0 * (1.0 - M.ease("inQuad", q2)) + r
		var qx := HX + M.cos(a0 + spin * q2) * dq2
		var qy := HY + M.sin(a0 + spin * q2) * dq2
		var col = R.pick([F[5], F[6], F[6], C.WHITE])
		var k := minf(1.0, q * 3.0) * ((1.0 - q) / 0.1 if q > 0.9 else 1.0)
		LIB.mote(p, px, py, (qx - px) / (0.02 * life), (qy - py) / (0.02 * life), col, size, k, 0.3 * (1.0 - M.smooth(0.55, 0.85, q))))
	for k in RINGS:
		for off in [-D, 0.0]:
			var q: float = (t - (k * D) / RINGS - off) / RT
			if q < 0 or q >= 1:
				continue
			var rr := r + 1.5 + 22.0 * (1.0 - M.ease("inQuad", q))
			var shape: Array = [[1.0, 0.0], [0.38, 0.55], [1.0, 0.0], [0.42, -0.7]][k]
			_ring_at(p, F, x, y, rr, shape[0], shape[1], q)
	_orb(p, F, x, y, r, t, ph)
	var w := int(floor(f / 2.0))
	var Rw = RNG.rng(S, w, 3)
	var n := (1 if Rw.next() < 0.6 else 0) + (1 if swell > 0.3 else 0)
	var fresh := 0.8 if f % 2 == 0 else 0.4
	for _i in n:
		var a := Rw.range(0, M.TAU)
		var L := Rw.range(5, 10) * (1.0 + swell * 0.4)
		var a1 := a + Rw.range(-0.5, 0.5)
		var x0 := x + M.cos(a) * (r + 0.5)
		var y0 := y + M.sin(a) * (r + 0.5)
		var x1 := x0 + M.cos(a1) * L
		var y1 := minf(-2.0, y0 + M.sin(a1) * L)
		var forks := 1 if Rw.next() < 0.5 else 0
		LIB.draw_arc(p, LIB.arc(Rw, x0, y0, x1, y1, { jag = 0.35, forks = forks }), { core = C.WHITE, body = F[5], halo = F[3], glow = F[5] }, fresh, 0.3)
	FLY.cycle(t, D, 7, S * 3 + 4, 0.22, func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var a := R.range(0, M.TAU)
		var d := R.range(r + 5.0, r + 15.0)
		var k := M.sin((age / life) * PI)
		SIM.sparkle(p, x + M.cos(a) * d, y + M.sin(a) * d * 0.9, 1.0 + 2.5 * k, F[6], F[4], 0.4 * k))
	if since < 0.07:
		SIM.sparkle(p, x, y, 4.0 + 6.0 * (1.0 - since / 0.07), F[6], F[5], 0.5)
	var pulse := 0.85 + 0.15 * M.sin(ph * M.TAU * 4.0) + 0.2 * swell
	p.glow(x, y, 46.0, F[4], 0.26 * pulse)
	p.glow_ring(x, y, r + 3.0, 8.0, F[5], 0.3 * pulse)
	p.glow(x, y, r, F[6], 0.12)
	p.glow(HX, -1, 22.0, F[5], 0.16 * pulse)
