extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Water orb",
	desc = "A sphere of water floats and wobbles: a current circles inside it, the floor shows upside down through it, it shines, light gathers on the floor under it, and drips fall and plink.",
	tags = ["water", "orb", "sphere", "magic", "float", "ambient", "loop"],
	size = Vector2i(100, 108),
	origin = Vector2i(50, 100),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		radius = 19,
		seed = 2,
	},
}

const D := 3.0
const SY := 0.3
const G := 700.0
const DRIP := 1.5
const LET := 0.5

static func center(ph: float) -> Array:
	return [0.0, -52.0 + M.sin(ph * M.TAU) * 2.0]

static func skin(a: float, R: float, ph: float) -> float:
	var cycle := fmod(ph * D, DRIP) / DRIP
	var sag := M.pow(maxf(0.0, M.sin(a)), 6.0) * 2.2 * M.smooth(0.1, LET, cycle) * (1.0 if cycle < LET else 0.0)
	return R + M.sin(a * 3.0 + ph * M.TAU * 2.0) * 0.6 + M.sin(a * 5.0 - ph * M.TAU * 3.0) * 0.35 + sag

static func motes(ph: float, R: float) -> Array:
	var out := []
	for i in 7:
		var a := (float(i) / 7.0) * M.TAU + ph * M.TAU * (1.0 if i % 2 else -1.0)
		var r := R + 5.0 + (i % 3) * 3.0
		var tilt := (i - 3) * 0.22
		var x := M.cos(a) * r
		var z := M.sin(a)
		out.append({ x = x * M.cos(tilt), y = x * M.sin(tilt) + z * r * 0.28, z = z, i = i })
	return out

static func draw_back(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var R: float = o.radius
	var ctr := center(ph)
	var cx: float = ctr[0]
	var cy: float = ctr[1]
	p.glow(cx, 0, 22, PAL[5], 0.32)
	p.shade(cx - 9, -2, cx + 9, 2, func(x: float, y: float, out) -> void:
		var d := M.pow(x - cx, 2.0) / 64.0 + M.pow(y * 2.5, 2.0) / 9.0
		if d > 1.0:
			return
		out.c = C.WHITE if d < 0.25 else (PAL[6] if d < 0.6 else PAL[5])
		out.a = 1.2 - d)
	for m in motes(ph, R):
		if m.z < 0.0:
			p.px(cx + m.x, cy + m.y, PAL[4])
	p.glow(cx, cy, R * 3.2, PAL[4], 0.3 + 0.05 * M.sin(ph * M.TAU * 2.0))

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var R: float = o.radius
	var ctr := center(ph)
	var cx: float = ctr[0]
	var cy: float = ctr[1]
	var T := ph * M.TAU
	var used_orb_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			nat.water_water_orb_body(p.C, pal_i, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, cx, cy, R, ph, D, DRIP, LET]))
			used_orb_nat = true
	if not used_orb_nat:
		p.shade(cx - R - 4, cy - R - 4, cx + R + 4, cy + R + 6, func(x: float, y: float, out) -> void:
			var dx := x - cx
			var dy := y - cy
			var d := sqrt(dx * dx + dy * dy)
			var a := M.atan2(dy, dx)
			var r := skin(a, R, ph)
			if d > r:
				return
			var q := d / r
			var lit := (-dx - dy) / sqrt(2.0) / maxf(0.5, d)
			if q > 0.9:
				out.c = C.WHITE if lit > 0.35 else (PAL[5] if lit > -0.2 else PAL[3])
				return
			var gather := maxf(0.0, (dx + dy) / sqrt(2.0) / r) * q
			p.blend(x, y, PAL[4] if gather > 0.45 else (PAL[3] if gather > 0.25 else (PAL[2] if q > 0.7 else PAL[1])), 0.7 if gather > 0.25 else 0.35 + 0.3 * q))
		for k in 3:
			var rr: float = R * (0.38 + 0.2 * k)
			var tilt: float = -0.5 + k * 0.35
			var spin: float = T * (-2.0 if k % 2 else 3.0) + k * 2.0
			var s := 0.0
			while s < 1.0:
				var a := spin + s * M.TAU
				var x := M.cos(a) * rr
				var z := M.sin(a)
				var y := x * M.sin(tilt) * 0.6 + z * rr * 0.62
				var dash := fmod(s * 3.0 + k * 0.3, 1.0)
				if dash <= 0.62:
					p.px(cx + x * M.cos(tilt), cy + y, (C.WHITE if dash < 0.1 else (PAL[6] if dash < 0.4 else PAL[5])) if z > 0.0 else PAL[3])
				s += 0.012
	FLY.cycle(t, D, 8, o.seed, func(g) -> float: return g.range(1.0, 1.8), func(age: float, life: float, r, _i: int) -> void:
		var k := age / life
		var x: float = r.range(-0.5, 0.5) * R + M.sin(age * 4.0 + r.range(0.0, M.TAU)) * 1.5
		var y: float = R * 0.6 - k * R * 1.2
		if sqrt(x * x + y * y) > R * 0.8:
			return
		p.px(cx + x, cy + y, PAL[6] if k < 0.8 else C.WHITE)
		if r.next() < 0.35:
			p.px(cx + x + 1.0, cy + y, PAL[5]))
	p.arc(cx, cy, R * 0.74, 1.8, PI * 1.12, PI * 1.4, func(u: float, v: float) -> int: return C.WHITE if u > 0.25 and u < 0.75 and v > 0.4 else PAL[6])
	p.px(cx - R * 0.45, cy - R * 0.62, C.WHITE)
	p.px(cx + R * 0.48, cy + R * 0.5, PAL[6])
	p.px(cx + R * 0.48 + 1.0, cy + R * 0.5, PAL[5])
	for m in motes(ph, R):
		if m.z >= 0.0:
			p.px(cx + m.x, cy + m.y, C.WHITE)
			p.px(cx + m.x - (-1.0 if m.i % 2 else 1.0), cy + m.y, PAL[5])
			p.glow(cx + m.x, cy + m.y, 4, PAL[5], 0.35)
	var dt := fmod(t, DRIP) / DRIP
	var fall := fmod(t, DRIP) - DRIP * LET
	var y0 := cy + R + 3.0
	var land := sqrt((2.0 * -y0) / G)
	if fall < 0.0 and dt > 0.2:
		var s := M.smooth(0.2, LET, dt)
		p.circle(cx, cy + R + 1.0 + s * 1.5, 0.8 + s * 1.2, PAL[5])
		p.px(cx - 0.5, cy + R + s * 1.5, PAL[6])
	elif fall >= 0.0 and fall < land:
		L.bead(p, cx, y0 + 0.5 * G * fall * fall, 0, G * fall, 2, PAL)
	elif fall >= land:
		var since := fall - land
		if since < 0.08:
			p.px(cx, 0, C.WHITE)
		L.ring(p, cx, 0, 1.5 + since * 18.0, SY, 1.1 * (1.0 - since / 0.4), PAL, { n = 1, half = 1, seed = 3, hot = since < 0.05 })
	var fx := cx + R * 0.36
	var fy := cy + R * 0.4
	var pulse := 0.8 + 0.2 * M.sin(T * 4.0)
	p.circle(fx, fy, 1.6, PAL[6])
	p.px(fx, fy, C.WHITE)
	p.glow(fx, fy, 9, PAL[5], 0.45 * pulse)
	p.glow(cx, cy, R * 1.4, PAL[5], 0.22)
	p.glow(cx - R * 0.4, cy - R * 0.5, 6, C.WHITE, 0.25)
