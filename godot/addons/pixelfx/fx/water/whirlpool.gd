extends RefCounted

const PX = preload("res://addons/pixelfx/core/fx.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Whirlpool",
	desc = "Seen from above, dark water winds into a vortex: foam arms spiral in, darkening as they're drawn down into a deep eye with a lit far rim, flecks of foam circling in after them.",
	tags = ["water", "whirlpool", "vortex", "maelstrom", "swirl", "top-down", "loop"],
	size = Vector2i(128, 84),
	origin = Vector2i(64, 42),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"],
		seed = 5,
	},
}

const D := 3.0
const R := 60.0
const SY := 0.6
const K := 2.4
const EYE := 0.16

const STRIDE := 15
const T_RHO := 0
const T_K := 1
const T_FADE := 2
const T_BLEND := 3
const T_TH9 := 4
const T_S4 := 5
const T_S22 := 6
const T_B1 := 7
const T_B2 := 8
const T_B3 := 9
const T_M3 := 10
const T_SA := 11
const T_ISIN := 12
const T_KMIN := 13
const T_EYE := 14

static var _geo: Dictionary = {}

static func geometry(p) -> PackedFloat64Array:
	var key := str(p.w, "|", p.h, "|", p.ox, "|", p.oy, "|", p.tx, "|", p.ty, "|", p.fx, "|", p.cs, "|", p.sn)
	if _geo.has(key):
		return _geo[key]
	if _geo.size() >= 8:
		_geo.clear()
	var g := PackedFloat64Array()
	g.resize(p.w * p.h * STRIDE)
	var nat = PX.native()
	if nat != null and p.w > 0 and p.h > 0:
		nat.water_whirlpool_geometry(g, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.cs, p.sn, R, SY, K, EYE]))
		_geo[key] = g
		return g
	var ry := R * SY
	for sy in range(p.oy, p.oy + p.h):
		for sx in range(p.ox, p.ox + p.w):
			var x: float = p.fromX(sx + 0.5, sy + 0.5)
			var y: float = p.fromY(sx + 0.5, sy + 0.5)
			var dx := x / R
			var dy := y / ry
			var rho := sqrt(dx * dx + dy * dy)
			var i: int = ((sy - p.oy) * p.w + (sx - p.ox)) * STRIDE
			g[i + T_RHO] = rho
			if rho > 1.0:
				continue
			var th := M.atan2(dy, dx)
			if rho < EYE:
				var far := -dy / rho
				var wall := (rho / EYE - 0.35) / 0.65
				var e := 0
				if far > 0.0:
					if wall > 0.8:
						e = 5 if far > 0.6 else 4
					elif wall > 0.45:
						e = 3
					elif wall > 0.15:
						e = 2
				elif wall > 0.85 and far > -0.5:
					e = 2
				g[i + T_EYE] = e
				continue
			var k := (rho - EYE) / (1.0 - EYE)
			g[i + T_K] = k
			g[i + T_FADE] = 1.0 - M.smooth(0.62, 1.0, k)
			g[i + T_BLEND] = (0.75 - 0.25 * k) * (1.0 - M.smooth(0.8, 1.0, k))
			g[i + T_TH9] = th * 9.0
			if k < 0.035:
				continue
			var s := M.log(maxf(rho, 0.02))
			g[i + T_S4] = s * 4.0
			g[i + T_S22] = s * 22.0
			g[i + T_B1] = th + K * s
			g[i + T_B2] = th + K * 1.35 * s
			g[i + T_B3] = th + K * 0.8 * s
			g[i + T_M3] = maxf(0.0, 1.0 - (rho - EYE) * 2.2)
			g[i + T_SA] = M.sin((PI * (k - 0.3)) / 0.5)
			g[i + T_ISIN] = M.sin(PI * minf(1.0, k * 1.25))
			g[i + T_KMIN] = minf(1.0, (k - 0.08) * 4.0)
	_geo[key] = g
	return g

static func foam(rho: float, th: float, ph: float) -> float:
	var s := M.log(maxf(rho, 0.02))
	var a := th + K * s + ph * M.TAU
	var b := th + K * 1.35 * s + ph * M.TAU * 2.0
	var one := M.pow(0.5 + 0.5 * M.cos(7.0 * a + 0.9 * M.sin(3.0 * a + s * 4.0)), 26.0)
	var two := M.pow(0.5 + 0.5 * M.cos(11.0 * b + 1.3), 34.0) * 0.7
	var three := M.pow(0.5 + 0.5 * M.cos(17.0 * (th + K * 0.8 * s + ph * M.TAU * 3.0)), 30.0) * 0.8 * maxf(0.0, 1.0 - (rho - EYE) * 2.2)
	var dash := 0.55 + 0.45 * M.sin(s * 22.0 - ph * M.TAU * 4.0 + a * 2.0)
	return (one + two + three) * dash

static func draw(p, t: float, o) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := t / D
	var ry := R * SY
	var G := geometry(p)
	var phT := ph * M.TAU
	var phT2 := phT * 2.0
	var phT3 := phT * 3.0
	var phT4 := phT * 4.0
	var phT6 := phT * 6.0
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped and p._get_nat() != null:
		var ax_w: float = p.tx + (-R) * p.fx
		var bx_w: float = p.tx + R * p.fx
		var sx0_w: int = maxi(int(floor(minf(ax_w, bx_w))), p.ox)
		var sx1_w: int = mini(int(ceil(maxf(ax_w, bx_w))), p.ox + p.w - 1)
		var sy0_w: int = maxi(int(floor(p.ty - ry)), p.oy)
		var sy1_w: int = mini(int(ceil(p.ty + ry)), p.oy + p.h - 1)
		if sx0_w <= sx1_w and sy0_w <= sy1_w:
			var pal_w := PackedInt32Array()
			pal_w.resize(8)
			for pi in 8:
				pal_w[pi] = int(PAL[pi])
			if p._get_nat().water_whirlpool_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, G, pal_w, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, phT, sx0_w, sx1_w, sy0_w, sy1_w) != 0:
				p.frame.light_y0 = 0
				p.frame.light_y1 = p.h - 1
				p.frame.has_light = true
	else:
		p.each(-R, -ry, R, ry, func(x: float, y: float, sx: int, sy: int) -> void:
			var i: int = ((sy - p.oy) * p.w + (sx - p.ox)) * STRIDE
			var rho := G[i + T_RHO]
			if rho > 1.0:
				return
			if rho < EYE:
				p.put(sx, sy, PAL[int(G[i + T_EYE])])
				return
			var k := G[i + T_K]
			var fade := G[i + T_FADE]
			p.blend(x, y, PAL[0] if k < 0.25 else PAL[1], G[i + T_BLEND])
			if k > 0.3 and k < 0.8:
				p.blend(x, y, PAL[2], 0.18 * G[i + T_SA])
			if k < 0.035:
				var g := 0.5 + 0.5 * M.cos(G[i + T_TH9] - phT6)
				p.put(sx, sy, C.WHITE if g > 0.7 else (PAL[6] if g > 0.3 else PAL[4]))
				return
			var a := G[i + T_B1] + phT
			var one := M.pow(0.5 + 0.5 * M.cos(7.0 * a + 0.9 * M.sin(3.0 * a + G[i + T_S4])), 26.0)
			var b := G[i + T_B2] + phT2
			var two := M.pow(0.5 + 0.5 * M.cos(11.0 * b + 1.3), 34.0) * 0.7
			var c3 := G[i + T_B3] + phT3
			var three := M.pow(0.5 + 0.5 * M.cos(17.0 * c3), 30.0) * 0.8 * G[i + T_M3]
			var dash := 0.55 + 0.45 * M.sin(G[i + T_S22] - phT4 + a * 2.0)
			var I := (one + two + three) * dash
			I = I * fade
			I = I * G[i + T_KMIN]
			I = I * (0.45 + 0.55 * G[i + T_ISIN])
			if I > 0.12:
				p.put(sx, sy, C.WHITE if I > 0.75 else (PAL[6] if I > 0.45 else (PAL[5] if I > 0.25 else PAL[4])))
				if I > 0.25:
					p.add(sx, sy, PAL[5], 0.08 + 0.14 * minf(1.0, I)))
	FLY.cycle(t, D, 30, o.seed, func(g) -> float: return g.range(1.2, 2.2), func(age: float, life: float, r, _i: int) -> void:
		var u := age / life
		var rho: float = 0.8 - 0.62 * u * u
		var a0: float = r.range(0.0, M.TAU)
		var th: float = a0 - K * M.log(rho)
		var ang: float = th - age * (1.5 + 2.2 / rho)
		var x: float = M.cos(ang) * rho * R
		var y: float = M.sin(ang) * rho * ry
		var ang2: float = ang + 0.12 / rho
		var x2: float = M.cos(ang2) * rho * R
		var y2: float = M.sin(ang2) * rho * ry
		if u > 0.85 and r.next() < (u - 0.85) * 6.0:
			return
		p.line(x2, y2, x, y, PAL[5] if u < 0.2 else (C.WHITE if u < 0.6 else PAL[6])))
	FLY.cycle(t, D, 8, o.seed + 3, func(g) -> float: return g.range(0.25, 0.45), func(age: float, life: float, r, _i: int) -> void:
		var rho: float = r.range(0.35, 0.8)
		var th: float = r.range(0.0, M.TAU) - age * 2.5
		var k := M.sin((PI * age) / life)
		var x := M.cos(th) * rho * R
		var y := M.sin(th) * rho * ry
		if foam(rho, th, ph) < 0.35:
			return
		p.px(x, y, C.WHITE)
		if k > 0.55:
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				p.px(x + d[0], y + d[1], PAL[6])
		p.glow(x, y, 5, PAL[5], 0.4 * k))
	p.glow(0, 0, R * 0.9, PAL[4], 0.2)
	p.glow(0, 0, R * EYE * 1.6 + 6.0, PAL[5], 0.28)
	p.glow(0, -ry * EYE * 0.8, 14, PAL[5], 0.32)
