const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/projectiles/_lib.gd")

const META := {
	name = "Plasma shot",
	desc = "A glowing plasma blob: hot knots churning in its core, a corona crackling over its skin, its tail necking into droplets that tear off, cool and wink out behind.",
	tags = ["projectile", "plasma", "energy", "sci-fi", "directional", "loop"],
	size = Vector2i(144, 60),
	origin = Vector2i(108, 30),
	duration = 0.8,
	loop = true,
	fps = 30,
	bg = "sky",
	options = {
		palette = ["#061a1c", "#0b3b34", "#0f6a4a", "#18a05a", "#3fd46a", "#8cf57e", "#d6ffc4", "#ffffff"],
		size = 6,
		speed = 200,
		seed = 3,
	},
}

static func _tail(x: float, w: float, T0: float) -> float:
	return M.sin(x * 0.2 + w * 2.0) * (0.3 + ((T0 - x) / 44.0) * 1.8)

static func draw(p, t: float, o: Dictionary) -> void:
	var Cc: Array = C.fit(o.palette, 8)
	var R = o.size
	var V = o.speed
	var S = o.seed
	var D: float = META.duration
	var w: float = (M.TAU * t) / D
	var fr := int(floor(t * 30.0 + 1e-6))
	var left: float = -META.origin[0] + 2
	var T0: float = -R * 3.2
	var x: float = T0
	while x > T0 - 44:
		var u: float = (T0 - x) / 44.0
		var y := _tail(x, w, T0)
		p.dot(x, y, Cc[6] if u < 0.2 else (Cc[5] if u < 0.45 else Cc[4]), 1.0 if u < 0.55 else (1.0 - u) / 0.45)
		if u < 0.3:
			p.px(x, y + 1, Cc[5] if u < 0.15 else Cc[4])
		x -= 1
	var balls := [{ x = 0.0, y = 0.0, r = R, h = 1.0, core = 0.8 }]
	for i in 3:
		var a: float = w * [2.0, -3.0, 5.0][i] + (i * M.TAU) / 3.0
		var d: float = R * (0.5 + 0.1 * M.sin(w * 3.0 + i * 2.0))
		balls.append({ x = M.cos(a) * d - 0.4, y = M.sin(a) * d * 0.8, r = R * 0.32, h = 1.0, core = 1.0 })
	for i in range(1, 7):
		var bx: float = -R * (0.5 + i * 0.42)
		var wag: float = M.sin(w * 2.0 - i * 0.9) * (0.3 + i * 0.28)
		var br: float = R * (0.62 - i * 0.08)
		balls.append({ x = bx, y = wag, r = br, h = 0.96 - i * 0.05, core = sqrt((5.2 - i * 0.65) * 0.3) / br })
	var drops := []
	FLY.cycle(t, D, 11, S, func(r) -> float: return r.range(0.34, 0.5), func(age: float, life: float, r, _i) -> void:
		var k := age / life
		var pull: float = r.range(450.0, 800.0)
		var dx: float = -R * 2.9 - 0.5 * pull * age * age - r.range(0.0, 16.0) * age
		var dy: float = M.sin(w * 2.0 - 5.4 + age * 12.0) * 2.0 + r.range(-30.0, 30.0) * age * (0.4 + age)
		var rad: float = R * r.range(0.3, 0.48) * (1.0 - k * 0.6)
		drops.append({ x = dx, y = dy, r = rad, h = 0.97 * (1.0 - k * 0.75), core = sqrt(maxf(0.0, 1.0 - k * 1.3) * 7.0 * 0.3) / rad, k = k })
	)
	var all := balls + drops
	var bn := all.size()
	var bx_a := PackedFloat64Array()
	var by_a := PackedFloat64Array()
	var b4r2 := PackedFloat64Array()
	var bh_a := PackedFloat64Array()
	var bc2r2 := PackedFloat64Array()
	bx_a.resize(bn)
	by_a.resize(bn)
	b4r2.resize(bn)
	bh_a.resize(bn)
	bc2r2.resize(bn)
	for bi in bn:
		var b: Dictionary = all[bi]
		var br: float = b.r
		var bcore: float = b.core
		bx_a[bi] = b.x
		by_a[bi] = b.y
		b4r2[bi] = 4.0 * br * br
		bh_a[bi] = b.h
		bc2r2[bi] = bcore * bcore * br * br
	var done_nat := false
	if not p._clipped and bn > 0:
		var nat = p._get_nat()
		if nat != null:
			var cc_i := PackedInt32Array()
			cc_i.resize(Cc.size())
			for ci_i in Cc.size():
				cc_i[ci_i] = int(Cc[ci_i])
			nat.projectiles_plasma_shot(p.C, bx_a, by_a, b4r2, bh_a, bc2r2, bn, cc_i, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.cs, p.sn, p.fade, float(R)]))
			done_nat = true
	if done_nat:
		pass
	elif p.sn == 0.0 and p.cs == 1.0:
		var ptx: float = p.tx
		var pty: float = p.ty
		var pfx: float = p.fx
		var pox: int = p.ox
		var poy: int = p.oy
		var pw: int = p.w
		var ph: int = p.h
		var x0_l: float = -R * 2.6 - 60.0
		var x1_l: float = R * 1.6
		var y0_l: float = -R * 2.0 - 8.0
		var y1_l: float = R * 2.0 + 8.0
		var ax: float = ptx + x0_l * pfx
		var bx: float = ptx + x1_l * pfx
		var sx0: int = maxi(int(floor(minf(ax, bx))), pox)
		var sx1: int = mini(int(ceil(maxf(ax, bx))), pox + pw - 1)
		var sy0: int = maxi(int(floor(pty + y0_l)), poy)
		var sy1: int = mini(int(ceil(pty + y1_l)), poy + ph - 1)
		var cbuf: PackedInt32Array = p.C
		var fd: float = p.fade
		var bayer: PackedFloat64Array = p.BAYER
		var r03: float = R * 0.3
		var dy2_a := PackedFloat64Array()
		dy2_a.resize(bn)
		for sy in range(sy0, sy1 + 1):
			var py: float = sy + 0.5 - pty
			for bi in bn:
				var ddy: float = py - by_a[bi]
				dy2_a[bi] = ddy * ddy
			var row: int = (sy - poy) * pw - pox
			var by_m: int = (sy & 3) << 2
			for sx in range(sx0, sx1 + 1):
				var px: float = (sx + 0.5 - ptx) * pfx
				var f := 0.0
				var heat := 0.0
				var hh := 0.0
				for bi in bn:
					var ddx: float = px - bx_a[bi]
					var d2: float = ddx * ddx + dy2_a[bi]
					var r4: float = b4r2[bi]
					if d2 < r4:
						var oq: float = 1.0 - d2 / r4
						var cc: float = (oq * oq) / 0.5625
						f += cc
						heat += cc * bh_a[bi]
					var c2: float = bc2r2[bi]
					if c2 != 0.0:
						hh += c2 / (d2 + 0.3)
				if f < 1.0:
					continue
				if fd < 1.0 and fd <= bayer[by_m | (sx & 3)]:
					continue
				var lvl: int = 7 if hh > 10.0 else (6 if hh > 4.6 else (5 if hh > 2.2 else (4 if f > 1.4 else 3)))
				var cap := int(floor(2.0 + (heat / f) * 5.4 + 0.5))
				var hot_lvl: int = lvl + 1 if (px > r03 and lvl < 5) else lvl
				var ci: int = hot_lvl if hot_lvl < cap else cap
				cbuf[row + sx] = Cc[2 if ci < 2 else ci]
	else:
		p.shade(-R * 2.6 - 60, -R * 2 - 8, R * 1.6, R * 2 + 8, func(px: float, py: float, _o) -> Variant:
			var f := 0.0
			var heat := 0.0
			var hh := 0.0
			for b in all:
				var ddx: float = px - b.x
				var ddy: float = py - b.y
				var d2: float = ddx * ddx + ddy * ddy
				var q: float = d2 / (4.0 * b.r * b.r)
				if q < 1.0:
					var cc: float = ((1.0 - q) * (1.0 - q)) / 0.5625
					f += cc
					heat += cc * b.h
				if b.core != 0.0:
					hh += (b.core * b.core * b.r * b.r) / (d2 + 0.3)
			if f < 1.0:
				return null
			var lvl: int = 7 if hh > 10.0 else (6 if hh > 4.6 else (5 if hh > 2.2 else (4 if f > 1.4 else 3)))
			var cap := int(M.jround(2.0 + (heat / f) * 5.4))
			var hot_lvl: int = lvl + 1 if (px > R * 0.3 and lvl < 5) else lvl
			return Cc[maxi(2, mini(hot_lvl, cap))])
	for j in 3:
		var g = RNG.rng(fr, j, S)
		var a0: float = g.range(-2.3, 2.3)
		var span: float = g.range(0.45, 0.9) * g.sign_r()
		var n := 6
		var hgt: float = g.range(1.5, 3.5)
		var pts := []
		for i in range(0, n + 1):
			var a: float = a0 + (span * i) / n
			var rr: float = R + 0.6 + hgt * M.sin((PI * i) / n) + (g.range(-0.5, 0.5) if i % n != 0 else 0.0)
			pts.append([M.cos(a) * rr - 0.4, M.sin(a) * rr * 0.92])
		p.polyline(pts, Cc[5] if j != 0 else Cc[6])
		p.px(pts[3][0], pts[3][1], C.WHITE)
		p.glow(pts[3][0], pts[3][1], 6, Cc[5], 0.4)
	for j in 4:
		var g = RNG.rng(fr, j + 9, S)
		var a: float = g.range(-2.2, 2.2)
		var l: float = g.range(1.5, 4.0)
		var r0: float = R + 1
		var x0: float = M.cos(a) * r0 - 0.4
		var y0: float = M.sin(a) * r0 * 0.92
		p.line(x0, y0, x0 + M.cos(a) * l, y0 + M.sin(a) * l, Cc[4] if j % 2 != 0 else Cc[5])
	var SP := [C.WHITE, Cc[6], Cc[5], Cc[3]]
	LIB.beat(t, D, 14, S + 5, func(r) -> float: return r.range(0.12, 0.3), func(age: float, life: float, r, _i) -> void:
		var a: float = r.range(-2.4, 2.4)
		var sp: float = r.range(60.0, 130.0)
		var w2 := LIB.wake(M.cos(a) * (R + 1), M.sin(a) * (R + 1), M.cos(a) * sp, M.sin(a) * sp, age, V * 0.7, 4.0, 0.0)
		if w2[0] > left + 4 and absf(w2[1]) < 26:
			LIB.spark(p, w2[0], w2[1], w2[2], w2[3], 1.0 - age / life, SP, 0.4, 0.015, 6.0)
	)
	var pulse := 0.85 + 0.15 * M.sin(w * 4.0)
	p.glow(-2, 0, 34, Cc[3], 0.8 * pulse)
	p.glow(0, 0, 16, Cc[4], 0.35 * pulse)
	p.glow(1, 0, 7, Cc[6], 0.3 * pulse)
	p.glow_line(-R, 0, -R * 4.6, 0, 7, Cc[3], 0.3)
	for d in drops:
		if d.x < left + 4:
			continue
		if d.k < 0.6 and d.x < -R * 3.5:
			p.px(d.x, d.y, Cc[7] if d.k < 0.3 else Cc[6])
		p.glow(d.x, d.y, 3 + d.r * 2, Cc[2], 0.6 * (1.0 - d.k))
