extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Shadow flames",
	desc = "Inside-out fire on the floor: a black heart wrapped in violet flame with pale skin and tips, shedding embers and dark smoke.",
	tags = ["shadow", "fire", "flame", "ground", "dark", "magic", "loop"],
	size = Vector2i(104, 112),
	origin = Vector2i(52, 102),
	duration = 2.4,
	loop = true,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, seed = 12 },
}

const D := 2.4
const GX := 22
const GY := 60

const TONGUES := [
	[-11, 20, 4.2, 1],
	[11, 22, 4.4, 2],
	[-6, 31, 5.4, 3],
	[6, 29, 5.2, 4],
	[0, 40, 6.6, 5],
]

const LAYERS := [
	[1.0, 1.0, 0],
	[0.8, 0.88, 1],
	[0.54, 0.68, 2],
	[0.32, 0.48, 3],
]

static func lnoise(t: float, v: float, seed: int, speed := 5.0) -> float:
	return M.noise2(M.cos((M.TAU * t) / D) * speed + v, M.sin((M.TAU * t) / D) * speed, seed)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var S = o.seed
	p.ellipse(0, 0.5, 22, 3.2, func(d: float, _a: float) -> int: return C8[0] if d < 0.6 else C8[1], func(d: float, _a: float) -> float: return 1.0 if d < 0.85 else (1.0 - d) * 6.0)
	p.glow(0, -2, 46, C8[4], 0.3)
	FLY.cycle(t, D, 14, S + 1, func(r) -> float: return r.range(1.2, 1.9), func(age: float, L: float, r, _i: int) -> void:
		var u: float = age / L
		var x: float = r.range(-6, 6) + M.sin(u * 4.0 + r.range(0, 6)) * 5.0 * u
		var y: float = -30.0 - u * r.range(36, 52)
		var rad: float = 3.0 + u * 6.0
		var a: float = minf(1.0, u * 6.0) * (1.0 - u) * 0.7
		p.disc(x, y, rad, C.mix(C.mix(C8[3], C8[2], 0.5), C8[1], u), a)
		p.disc(x - rad * 0.2, y - rad * 0.3, rad * 0.5, C8[3], a * 0.4)
		p.disc(x, y + rad * 0.45, rad * 0.55, C8[5], a * 0.45 * (1.0 - u)))

static func draw(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var S = o.seed
	var TONE := [C8[6], C8[4], C8[2], C8[0]]
	var grid := PackedInt32Array()
	grid.resize(GX * 2 * GY)
	var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
	var nat = p._get_nat() if direct else null
	var c8_p := PackedInt32Array(C8) if nat != null else PackedInt32Array()
	if nat != null:
		nat.khss_shadow_flames_body(p.C, p.L, grid, c8_p, PackedInt32Array([p.w, p.h, p.ox, p.oy, 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, D]))
	else:
		grid.fill(-1)
		var order := [0, 1, 2, 3, 4]
		order.sort_custom(func(a, b) -> bool:
			var ka := absf(TONGUES[a][0])
			var kb := absf(TONGUES[b][0])
			if ka == kb:
				return a < b
			return ka > kb)
		for idx in order:
			var tng: Array = TONGUES[idx]
			var dx: float = tng[0]
			var H0: float = tng[1]
			var w: float = tng[2]
			var n: int = tng[3]
			var h: float = H0 * (0.78 + 0.22 * lnoise(t, n * 3.0, n, 4.0))
			var sway: float = lnoise(t, n * 7.0, n + 9, 3.0) * 3.0
			for layer in LAYERS:
				var lw: float = layer[0]
				var lh: float = layer[1]
				var tone: int = layer[2]
				var Hl: float = h * lh
				var ri := 0
				while ri <= Hl:
					var r := float(ri)
					var u: float = r / maxf(1.0, Hl)
					var half: float = w * lw * M.pow(1.0 - u, 0.85) * minf(1.0, (r + 1.5) / 3.5) + lnoise(t, r * 0.45 + n, n + 20, 6.0) * 1.1 + lnoise(t, r * 1.3 + n * 5.0, n + 50, 9.0) * 0.6
					var cx: float = dx + sway * u * u * lh + lnoise(t, r * 0.2 + n * 2.0, n + 30, 5.0) * u * 1.4
					if half < 0.3:
						ri += 1
						continue
					var xi: int = int(M.jround(cx - half))
					var xe: int = int(M.jround(cx + half))
					while xi <= xe:
						if not (tone == 0 and u > 0.45 and lnoise(t, xi * 0.9 + r * 0.7 + n, n + 60, 8.0) > 0.35):
							var gi: int = xi + GX
							var gj: int = -ri + GY
							if gi >= 0 and gj >= 0 and gi < GX * 2 and gj < GY:
								grid[gj * GX * 2 + gi] = tone
						xi += 1
					ri += 1
		for j in GY:
			for i in GX * 2:
				var v: int = grid[j * GX * 2 + i]
				if v < 0:
					continue
				var x: int = i - GX
				var y: int = j - GY
				var c: int = TONE[v]
				if v == 0 and y < -24:
					var up: int = grid[(j - 1) * GX * 2 + i] if j > 0 else -1
					if up < 0:
						c = C.WHITE if y < -32 else C8[7]
				p.px(x + 0.5, y + 0.5, c)
	FLY.cycle(t, D, 34, S, func(r) -> float: return r.range(0.25, 0.5), func(age: float, L: float, r, _i: int) -> void:
		var u: float = age / L
		var k: int = r.int_r(0, 4)
		var tng: Array = TONGUES[k]
		var x: float = tng[0] + r.range(-4, 4) + u * r.range(-5, 5)
		var y: float = -tng[1] * r.range(0.45, 0.85) - u * r.range(10, 20)
		var rad: float = r.range(1, 2.2) * (1.0 - u) + 0.3
		p.circle(x, y, rad + 0.6, C8[6] if u < 0.5 else C8[4])
		if rad > 1.0:
			p.circle(x, y + 0.4, rad * 0.5, C8[2] if u < 0.3 else C8[4]))
	FLY.cycle(t, D, 30, S + 2, func(r) -> float: return r.range(1, 1.8), func(age: float, L: float, r, _i: int) -> void:
		var u: float = age / L
		var x: float = r.range(-12, 12) + M.sin(u * 6.0 + r.range(0, 6)) * 5.0 * u
		var y: float = -10.0 - u * r.range(40, 70)
		if u > 0.7 and M.sin(age * 40.0 + x) < 0.0:
			return
		p.px(x, y, C.WHITE if u < 0.3 else (C8[7] if u < 0.6 else C8[6]))
		p.glow(x, y, 3, C8[6], 0.35 * (1.0 - u)))
	var fl: float = 0.85 + 0.15 * lnoise(t, 0.0, 77, 6.0)
	p.glow(0, -16, 52, C8[4], 0.5 * fl)
	p.glow(0, -12, 26, C8[6], 0.34 * fl)
	if nat != null:
		nat.khss_shadow_flames_body(p.C, p.L, grid, c8_p, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t, D]))
	else:
		for j in GY:
			for i in GX * 2:
				if grid[j * GX * 2 + i] == 3:
					var sx: int = p.cellX(i - GX + 0.5, j - GY + 0.5) - p.ox
					var sy: int = p.cellY(i - GX + 0.5, j - GY + 0.5) - p.oy
					if sx >= 0 and sy >= 0 and sx < p.w and sy < p.h:
						p.L[sy * p.w + sx] = 0
