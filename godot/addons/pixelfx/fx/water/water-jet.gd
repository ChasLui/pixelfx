extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const L = preload("res://addons/pixelfx/fx/water/_lib.gd")

const META := {
	name = "Water jet",
	desc = "A pressurised stream blasts right: a tight glassy rod with surges running down it that swells, roughens, bends under its weight and breaks into chunks, spray and mist.",
	tags = ["water", "jet", "stream", "hose", "spray", "directional", "loop"],
	size = Vector2i(188, 80),
	origin = Vector2i(14, 32),
	duration = 1.0,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		length = 118,
		seed = 3,
	},
}

const D := 1.0
const G := 520.0
const SPEED := 260.0

static func drop(x: float, length: float) -> float:
	return M.pow(x / length, 2.0) * 9.0

static func thick(x: float, length: float) -> float:
	return 2.6 + 5.4 * M.pow(x / length, 1.1)

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var length: float = o.length
	var S: float = o.seed
	var T := ph * M.TAU
	var used_jet_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pal_i := PackedInt32Array()
			pal_i.resize(PAL.size())
			for pi_i in PAL.size():
				pal_i[pi_i] = int(PAL[pi_i])
			var sp: int = nat.water_water_jet_stream(p.C, p.L, p._lx0, p._lx1, pal_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, length, SPEED]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			used_jet_nat = true
	if not used_jet_nat:
		var X := 0
		while X <= int(length) + 3:
			var x := X + 0.5
			var u := x / length
			if u > 1.0:
				break
			var yc := drop(x, length)
			var rough := M.smooth(0.25, 1.0, u)
			var sd := fmod(fmod(x - ph * SPEED * 2.0, 130.0) + 130.0, 130.0) - 65.0
			var w0 := thick(x, length) + M.exp(-(sd * sd) / 90.0) * 1.4 * (1.0 - u * 0.5)
			var up := w0 + M.tile_noise(x * 0.18 - ph * 30.0, 9, 30, 0, S + 1) * 2.2 * rough
			var dn := w0 + M.tile_noise(x * 0.18 - ph * 30.0, 3, 30, 0, S + 1) * 2.2 * rough
			for Y in range(int(floor(yc - up)), int(ceil(yc + dn)) + 1):
				var y := Y + 0.5
				var q := (y - yc) / maxf(0.8, up if y < yc else dn)
				var aq := absf(q)
				if aq > 1.0:
					continue
				if u > 0.55 and M.tile_noise(x * 0.12 - ph * 25.0, (y - yc) * 0.25, 25, 0, S + 2) < -0.9 + 1.6 * M.smooth(0.55, 1.0, u):
					continue
				var streak := M.tile_noise(x * 0.06 - ph * 40.0, floorf(y - yc + 20.0) * 1.7, 40, 0, S)
				var lvl := 0 if aq < 0.2 else (1 if aq < 0.48 else (2 if aq < 0.78 else 3))
				if streak > 0.35:
					lvl = maxi(0, lvl - 1)
				if q > 0.4:
					lvl = mini(3, lvl + 1)
				p.px(X, Y, [C.WHITE, PAL[6], PAL[5], PAL[4]][lvl])
				if lvl == 0:
					p.light(x, y, PAL[5], 0.12)
			X += 1
	var fl := 0.85 + 0.15 * M.sin(T * 6.0)
	p.circle(0, 0, 4.4 * fl, PAL[5])
	p.circle(0, 0, 3.4 * fl, PAL[6])
	p.circle(0, 0, 2.2 * fl, C.WHITE)
	var na := 0.0
	while na < M.TAU:
		p.dot(M.cos(na + T * 2.0) * 5.2 * fl, M.sin(na + T * 2.0) * 5.2 * fl, PAL[5], 0.6)
		na += 0.35
	p.glow(0, 0, 24, PAL[5], 0.6 * fl)
	p.glow(0, 0, 8, C.WHITE, 0.4 * fl)
	for bk in 6:
		var bx := length * 0.82 + fmod(bk * 13 + ph * SPEED, 78.0)
		var by := drop(minf(bx, length), length) + (M.pow((bx - length) / 60.0, 2.0) * 10.0 if bx > length else 0.0) + M.sin(bk * 2.1) * 1.5
		if bx < length + 34.0:
			L.bead(p, bx, by, SPEED, 40, 3 if bk % 3 == 0 else 2, PAL)
	FLY.cycle(t, D, 70, S + 3, func(g) -> float: return g.range(0.2, 0.42), func(age: float, life: float, r, _i: int) -> void:
		var vf: float = sqrt(r.next())
		var sx0: float = length * (0.3 + 0.7 * vf)
		var sy0: float = drop(sx0, length) + r.range(-1.0, 1.0) * thick(sx0, length)
		var svx: float = r.range(150.0, 270.0) * (0.55 + 0.45 * vf)
		var svy: float = r.range(-1.0, 1.0) * 110.0 * vf + r.range(-10.0, 20.0)
		var sxp: float = sx0 + svx * age
		var syp: float = sy0 + svy * age + 0.5 * G * age * age
		var sk: float = age / life
		if sxp > length + 50.0 or syp > 40.0 or syp < -28.0 or (sk > 0.75 and r.next() < (sk - 0.75) * 4.0):
			return
		if r.next() < 0.45:
			p.px(sxp, syp, C.WHITE if sk < 0.5 else PAL[6])
		else:
			L.bead(p, sxp, syp, svx, svy + G * age, 2 if r.next() < 0.2 else 1, PAL))
	FLY.cycle(t, D, 12, S + 4, func(g) -> float: return g.range(0.7, 1.0), func(age: float, life: float, r, _i: int) -> void:
		var km: float = age / life
		var mx: float = length * r.range(0.7, 1.0) + age * r.range(20.0, 45.0)
		var my: float = drop(minf(mx, length), length) + r.range(-5.0, 5.0) + age * r.range(4.0, 14.0)
		var mrad: float = r.range(3.0, 5.0) + km * r.range(5.0, 9.0)
		var ma: float = r.range(0.1, 0.18) * minf(1.0, km / 0.15) * M.pow(1.0 - km, 1.5)
		p.disc_falloff(mx, my, mrad, PAL[6], ma, 2))
	var xx := 0
	while xx < int(length):
		p.glow(xx, drop(xx, length), 14.0 + xx * 0.1, PAL[4], 0.26 * (1.0 - (xx / length) * 0.5))
		xx += 10
	p.glow(length * 0.9, drop(length * 0.9, length), 26, PAL[5], 0.22)
