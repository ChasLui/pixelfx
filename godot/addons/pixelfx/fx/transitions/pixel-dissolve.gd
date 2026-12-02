const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const P := 0.17
const IN0 := 0.04
const IN1 := 0.8
const OUT0 := 1.12
const OUT1 := 1.85
const CELL := 20.0
const CROSS := [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]

const META := {
	name = "Pixel dissolve",
	desc = "Clumps of blocks wink in, each drawn in a white outline that fills black and cools, with glints; then they wink out, outlines collapsing, the last small ones sparkling away.",
	tags = ["transition", "screen", "dissolve", "pixel", "blocks", "glint", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.2,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		palette = ["#1a0516", "#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"],
	},
}

static var _layout := {}

static func layout(seed) -> Array:
	if _layout.has(seed):
		return _layout[seed]
	var blocks := []
	for cy in int(H / CELL):
		for cx in int(W / CELL):
			var h: float = RNG.rand(cx, cy, seed)
			var n: int = 1 if h < 0.32 else (2 if h < 0.74 else 4)
			var s: float = CELL / n
			for j in n:
				for i in n:
					blocks.append({ x = cx * CELL + i * s, y = cy * CELL + j * s, s = s })
	var at := func(b: Dictionary, sd: int) -> float:
		return M.fbm((b.x + b.s / 2.0) / 64.0, (b.y + b.s / 2.0) / 64.0, sd, 3)
	var uin := _rank(blocks, func(b: Dictionary) -> float:
		return at.call(b, seed) + 0.22 * RNG.rand(b.x, b.y, seed + 1) + (0.12 if b.s == 20.0 else (-0.08 if b.s == 5.0 else 0.0)))
	var uout := _rank(blocks, func(b: Dictionary) -> float:
		return at.call(b, seed + 7) + 0.22 * RNG.rand(b.x, b.y, seed + 2) + (-0.14 if b.s == 20.0 else (0.1 if b.s == 5.0 else 0.0)))
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		b.tin = IN0 + uin[i] * (IN1 - IN0)
		b.tout = OUT0 + uout[i] * (OUT1 - OUT0)
		b.glint = RNG.rand(b.x, b.y, seed + 3) < (0.32 if b.s >= 10.0 else 0.1)
		b.gx = b.x + (0.0 if RNG.rand(b.x, b.y, seed + 4) < 0.5 else b.s)
		b.gy = b.y + (0.0 if RNG.rand(b.x, b.y, seed + 5) < 0.5 else b.s)
		b.spin = (RNG.rand(b.x, b.y, seed + 6) - 0.5) * 3.0
		b.L = 9.0 + 6.0 * RNG.rand(b.x, b.y, seed + 9) if b.s == 20.0 and RNG.rand(b.x, b.y, seed + 8) < 0.45 else 2.5 + b.s * 0.32
	_layout[seed] = blocks
	return blocks

static func _rank(blocks: Array, key: Callable) -> PackedFloat32Array:
	var v := []
	for b in blocks:
		v.append(key.call(b))
	var order := []
	for i in v.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if v[a] == v[b]:
			return a < b
		return v[a] < v[b])
	var out := PackedFloat32Array()
	out.resize(v.size())
	for k in order.size():
		out[order[k]] = float(k) / (v.size() - 1)
	return out

static func mote(p, x: float, y: float, c: int, cross: bool) -> void:
	p.px(x, y, c)
	if cross:
		for dd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			p.px(x + dd[0], y + dd[1], c)

static func square(p, x: float, y: float, s: float, fill: int, rim: int) -> void:
	var X: int = int(M.jround(x))
	var Y: int = int(M.jround(y))
	var S: int = maxi(1, int(M.jround(s)))
	if fill != 0:
		LIB.rect(p, X, Y, S, S, fill)
	if rim != 0 and S > 2:
		LIB.rect(p, X, Y, S, 1, rim)
		LIB.rect(p, X, Y + S - 1, S, 1, rim)
		LIB.rect(p, X, Y, 1, S, rim)
		LIB.rect(p, X + S - 1, Y, 1, S, rim)

static func draw(p0, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ink: int = C.hex(o.color)
	var p = LIB.clip_to(p0)
	var blocks := layout(o.seed)
	var glints := []
	var frame: int = int(floor(t * 15.0))
	for n in blocks.size():
		var b: Dictionary = blocks[n]
		var ki: float = (t - b.tin) / P
		var ko: float = (t - b.tout) / P
		var x: float = b.x
		var y: float = b.y
		var s: float = b.s
		var cx: float = x + s / 2.0
		var cy: float = y + s / 2.0
		if ki < 0.0 or ko >= 1.6:
			continue
		if ko < 0.0:
			if ki >= 1.0:
				square(p0, x, y, s, ink, 0)
			else:
				var g: float = (0.35 + 0.65 * M.ease("outBack", ki / 0.35)) if ki < 0.35 else 1.0
				var h: float = s * g
				var rim: int = C.WHITE if ki < 0.45 else (PAL[6] if ki < 0.6 else (PAL[5] if ki < 0.75 else (PAL[4] if ki < 0.9 else PAL[3])))
				square(p, cx - h / 2.0, cy - h / 2.0, h, ink if ki > 0.2 else 0, rim)
				if ki < 0.3 and s >= 10.0:
					for dd in CROSS:
						p.px(cx - 0.5 + dd[0], cy - 0.5 + dd[1], PAL[6] if (dd[0] != 0 or dd[1] != 0) else C.WHITE)
				p.glow(cx, cy, s * 0.8 + 4.0, PAL[5], 0.45 * (1.0 - ki))
			if b.glint and ki > 0.15 and ki < 1.6:
				glints.append([b, (ki - 0.15) / 1.45, 1.0])
			if ki < 1.4 and RNG.rand(frame, n, 9) < 0.35:
				mote(p, x + RNG.rand(frame, n, 10) * (s + 6.0) - 3.0, y + RNG.rand(frame, n, 11) * (s + 6.0) - 3.0, C.WHITE if RNG.rand(frame, n, 12) < 0.5 else PAL[6], RNG.rand(frame, n, 17) < 0.25)
		else:
			if ko < 0.35:
				var q: float = ko / 0.35
				square(p0, x, y, s, ink, PAL[4] if q < 0.4 else (PAL[5] if q < 0.75 else PAL[6]))
				p.glow(cx, cy, s * 0.8 + 3.0, PAL[4], 0.35 * q)
			elif ko < 0.75:
				var q: float = (ko - 0.35) / 0.4
				var h: float = s * (1.0 - M.ease("inQuad", q) * 0.85)
				square(p, cx - h / 2.0, cy - h / 2.0, h, 0, C.WHITE if q < 0.5 else PAL[6])
				p.glow(cx, cy, s * 0.8 + 4.0, PAL[5], 0.45 * (1.0 - q * 0.5))
			elif ko < 1.0:
				var q: float = (ko - 0.75) / 0.25
				for dd in CROSS:
					if (dd[0] == 0 and dd[1] == 0) or q < 0.5:
						p.px(cx - 0.5 + dd[0], cy - 0.5 + dd[1], PAL[6] if (dd[0] != 0 or dd[1] != 0) else C.WHITE)
				p.glow(cx, cy, s * 0.5 + 3.0, PAL[5], 0.35 * (1.0 - q))
			if b.glint and ko > 0.3:
				glints.append([b, (ko - 0.3) / 1.3, -1.0])
			if ko > 0.3 and ko < 1.5 and RNG.rand(frame, n, 13) < 0.3:
				mote(p, x + RNG.rand(frame, n, 14) * (s + 6.0) - 3.0, y + RNG.rand(frame, n, 15) * (s + 6.0) - 3.0, C.WHITE if RNG.rand(frame, n, 16) < 0.5 else PAL[6], RNG.rand(frame, n, 18) < 0.25)
	for g in glints:
		var u: float = g[1]
		if u <= 0.0 or u >= 1.0:
			continue
		var L: float = g[0].L * M.pow(M.sin(PI * u), 0.7)
		LIB.glint(p, g[0].gx, g[0].gy, L, g[0].spin * u * g[2] + 0.4, PAL[5], PAL[4])
		if g[0].L > 8.0:
			p.glow(g[0].gx, g[0].gy, 18.0 + L, PAL[5], 0.25 * M.sin(PI * u))
