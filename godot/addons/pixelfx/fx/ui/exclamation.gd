const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Exclamation",
	desc = "A bold ! springs up off the hero's head, stretching as it shoots up and squashing as it lands; surprise ticks flick out, it wobbles, then pops away.",
	tags = ["ui", "alert", "surprise", "emote", "character", "one-shot"],
	size = Vector2i(84, 104),
	origin = Vector2i(42, 92),
	duration = 1.4,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#2a1405", "#6a2e06", "#b85a0a", "#f08c14", "#ffc23a", "#ffe580", "#fff6c8", "#ffffff"], seed = 3 },
}

const ACT := {
	poses = [
		[-0.08, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
		[0, { turn = 1, y = -5, crouch = -1, fx = -14, fy = -34, bx = 15, by = -34, ffx = -3, ffy = -6, fbx = 4, fby = -6 }, "snap"],
		[0.14, { turn = 1, y = 0, crouch = 4, fx = -14, fy = -26, bx = 15, by = -26, ffx = -3, ffy = -4, fbx = 4, fby = -4 }, "in"],
		[0.3, { turn = 1, fx = -10, fy = -23, bx = 11, by = -23, ffx = -3, fbx = 4 }],
		[1.1, { turn = 1, fx = -10, fy = -23, bx = 11, by = -23, ffx = -3, fbx = 4 }],
		[1.4, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7 }],
	],
	dust = [{ t = 0.14, x = 0, n = 4 }],
}

const HEAD := -40.0
const REST := -45.0
const POP := 1.1

static var _cp_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])

static func bang(p, Cp: Array, x: float, y: float, sx: float, sy: float, a: float, white: bool) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_b = p._get_nat()
		if nat_b != null:
			for ci in 8:
				_cp_i32[ci] = int(Cp[ci])
			nat_b.ui_exclamation_bang(p.C, _cp_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if white else 0, C.WHITE]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, sx, sy, a]))
			return
	var ca := M.cos(a)
	var sa := M.sin(a)
	var hw := func(V: float) -> float: return 2.3 + (-V - 10) * 0.09
	var in_bar := func(U: float, V: float) -> bool: return V > -24 and V < -9.5 and absf(U) < hw.call(V)
	var in_dot := func(U: float, V: float) -> bool: return sqrt(U * U + (V + 3.6) * (V + 3.6)) < 3.3
	var inside := func(U: float, V: float) -> bool: return in_bar.call(U, V) or in_dot.call(U, V)
	p.shade(x - 16, y - 34, x + 16, y + 6, func(px: float, py: float, o) -> void:
		var dx := px - x
		var dy := py - y
		var u := (dx * ca + dy * sa) / sx
		var v := (-dx * sa + dy * ca) / sy
		var ex := 1 / sx
		var ey := 1 / sy
		if not inside.call(u, v):
			if inside.call(u - ex, v) or inside.call(u + ex, v) or inside.call(u, v - ey) or inside.call(u, v + ey):
				o.c = Cp[0]
			return
		if white:
			o.c = C.WHITE
			return
		if in_dot.call(u, v):
			if sqrt((u + 1.2) * (u + 1.2) + (v + 4.8) * (v + 4.8)) < 1.2:
				o.c = C.WHITE
			else:
				o.c = Cp[6] if u + v + 3.6 < -0.5 else (Cp[5] if u + v + 3.6 < 1.5 else Cp[4])
			return
		var w: float = hw.call(v)
		var q := (u + w) / (2 * w)
		if q < 0.28:
			o.c = C.WHITE if v < -20 else Cp[7]
			return
		if q > 0.74:
			o.c = Cp[4]
			return
		o.c = Cp[6] if v < -18 else (Cp[5] if v < -13 else Cp[5]))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/exclamation.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const HEAD := -40.0
	const REST := -45.0
	const POP := 1.1

	var PAL: Array
	var R
	var ps
	var lights
	var m: Dictionary
	var t := 0.0
	var popped := false
	var sprung := false
	var end: float

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		lights = SIM.Lights.new()
		m = { y = HEAD, vy = -420.0, sq = 0.0, landed = false }
		end = SELF.META.duration - 0.05

	func update(dt: float) -> void:
		t += dt
		if t < POP:
			m.vy += (-(m.y - REST) * 900 - m.vy * 14) * dt
			m.y += m.vy * dt
			if not m.landed and m.vy > 0:
				m.landed = true
				m.sq = 1.0
		m.sq = maxf(0.0, m.sq - dt / 0.12)
		if not sprung and t >= 0.04:
			sprung = true
			lights.add(0, HEAD - 4, 26, PAL[5], 0.6, 0.25)
			for i in 8:
				var an: float = -PI / 2 + R.range(-1.3, 1.3)
				var sp: float = R.range(40, 90)
				ps.spawn(SIM.P.STAR, R.range(-4, 4), HEAD - 2, M.cos(an) * sp, M.sin(an) * sp, R.range(0.2, 0.4), R.pick([PAL[7], PAL[6], PAL[5]]), 0.6 if i % 3 else 1.3)
		if not popped and t >= POP + 0.05:
			popped = true
			lights.add(0, REST - 13, 28, PAL[5], 0.5, 0.2)
			for i in 7:
				var an: float = (i / 7.0) * M.TAU + R.range(-0.2, 0.2)
				var sp: float = R.range(30, 60)
				ps.spawn(SIM.P.STAR, M.cos(an) * 5, REST - 13 + M.sin(an) * 9, M.cos(an) * sp, M.sin(an) * sp, minf(R.range(0.2, 0.35), end - t), R.pick([PAL[7], PAL[6], PAL[5]]), 0.6 if i % 3 else 1.4)
		ps.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var k := t
		for cfg in [[0.04, 6.0], [0.48, 4.5]]:
			var t0: float = cfg[0]
			var len: float = cfg[1]
			var u := (k - t0) / 0.24
			if u <= 0 or u >= 1:
				continue
			for s in [-1, 1]:
				for i in 3:
					var an: float = -PI / 2 + s * (0.55 + i * 0.42)
					var r0: float = 14 + 7 * M.ease("outCubic", u)
					var Lg: float = len * M.sin(u * PI) * (1.0 if i == 1 else 0.75)
					var cx := 0.0
					var cy := REST - 13
					var ca := M.cos(an)
					var sa := M.sin(an)
					if Lg < 0.8:
						continue
					p.line(cx + ca * r0, cy + sa * r0, cx + ca * (r0 + Lg), cy + sa * (r0 + Lg), func(q: float, _v: float) -> int: return C.WHITE if q < 0.5 else PAL[5])
		var pu := (k - POP) / 0.06
		if pu < 1:
			var speed: float = minf(1.0, absf(m.vy) / 420)
			var up: float = speed if m.vy < 0 else 0.0
			var sx: float = 1 - 0.3 * up + 0.3 * m.sq
			var sy: float = 1 + 0.45 * up - 0.28 * m.sq
			if k < 0.05:
				sx *= k / 0.05
				sy *= k / 0.05
			if pu > 0:
				sx = 1 + 0.3 * pu
				sy = sx
			var wob: float = 0.28 * M.exp(-k * 4) * M.sin(k * 26)
			var white := k < 0.06 or pu > 0
			if sx > 0.1:
				SELF.bang(p, PAL, 0, m.y, sx, sy, wob, white)
			p.glow(0, m.y - 13, 20, PAL[5], 0.35 + (0.3 if white else 0.0))
			if k > 0.6 and k < 0.85:
				SIM.sparkle(p, -3, m.y - 22, 3.5 * M.sin(((k - 0.6) / 0.25) * PI), PAL[7], PAL[6], 0.4)
		ps.draw(p)
		lights.draw(p)
