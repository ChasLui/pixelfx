const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const S := 32.0
const HD := S / 2.0 + 1.0
const GROW := 0.24
const IN0 := 0.04
const IN1 := 0.66
const OUT0 := 1.05
const OUT1 := 1.56

const META := {
	name = "Diamond wipe",
	desc = "A wave of faceted diamonds swells across the screen, rims bright and ridges lit, cooling to black as they lock; then they rise as gems again and shrink away with glints.",
	tags = ["transition", "screen", "diamond", "lattice", "geometric", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.0,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
	},
}

static var _lattice := {}

static func lattice(seed) -> Array:
	if _lattice.has(seed):
		return _lattice[seed]
	var out := []
	for j in range(-1, int(ceil(H / (S / 2.0))) + 2):
		for i in range(-1, int(ceil(W / S)) + 2):
			var cx: float = i * S + (S / 2.0 if (j & 1) else 0.0)
			var cy: float = (j * S) / 2.0
			if cx + HD < 0.0 or cy + HD < 0.0 or cx - HD > W or cy - HD > H:
				continue
			var u: float = M.clamp((cx + 0.45 * cy) / (W + 0.45 * H))
			var jr: float = RNG.rand(i, j, seed)
			out.append({
				cx = cx,
				cy = cy,
				tin = IN0 + (IN1 - IN0) * M.clamp(u + (jr - 0.5) * 0.08),
				tout = OUT0 + (OUT1 - OUT0) * M.clamp(u + (RNG.rand(i, j, seed + 1) - 0.5) * 0.08),
				glint = jr < 0.3,
				spin = RNG.rand(i, j, seed + 2) * 3.0,
			})
	_lattice[seed] = out
	return out

static func draw(p0, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ink: int = C.hex(o.color)
	var p = LIB.clip_to(p0)
	var L := lattice(o.seed)
	var glints := []
	var FACE := [[PAL[2], PAL[1], PAL[0]], [PAL[1], PAL[0], PAL[0]], [PAL[1], PAL[0], PAL[0]], [PAL[0], PAL[0], ink]]
	for d in L:
		var ki: float = (t - d.tin) / GROW
		var ko: float = (t - d.tout) / GROW
		if d.glint and ko > 0.7 and ko < 1.5:
			glints.append([d, (ko - 0.7) / 0.8, 0.0])
		if ki <= 0.0 or ko >= 1.0:
			continue
		var hd: float = HD * ((1.0 - M.ease("inBack", ko, 2.0)) if ko > 0.0 else M.ease("outBack", minf(1.0, ki), 2.2))
		var heat: float = M.smooth(0.0, 0.35, ko) if ko > 0.0 else 1.0 - M.smooth(0.45, 1.25, ki)
		if hd < 0.5:
			continue
		var settled: bool = heat <= 0.0
		var y0: int = maxi(0, int(floor(d.cy - hd)))
		var y1: int = mini(H - 1, int(ceil(d.cy + hd)))
		for y in range(y0, y1 + 1):
			var dy: float = y + 0.5 - d.cy
			var w: float = hd - absf(dy)
			if w <= 0.0:
				continue
			var x0: int = maxi(0, int(ceil(d.cx - w - 0.5)))
			var x1: int = mini(W - 1, int(floor(d.cx + w - 0.5)))
			if x1 < x0:
				continue
			if settled:
				LIB.rect(p0, x0, y, x1 - x0 + 1, 1, ink)
				continue
			var st: int = 0 if heat > 0.66 else (1 if heat > 0.33 else 2)
			for x in range(x0, x1 + 1):
				var dx: float = x + 0.5 - d.cx
				var e: float = hd - absf(dx) - absf(dy)
				var q: int = (0 if dy < 0.0 else 2) + (0 if dx < 0.0 else 1)
				var vr: bool = dx > -1.0 and dx <= 0.0
				var hr: bool = dy > -1.0 and dy <= 0.0
				var col: int
				if e < 1.0:
					var rim := [C.WHITE if heat > 0.5 else PAL[6], PAL[6] if heat > 0.5 else PAL[5], PAL[5] if heat > 0.5 else PAL[4], PAL[4] if heat > 0.5 else PAL[3]]
					col = rim[q] if heat > 0.15 else ink
					if heat > 0.15:
						p0.light(x, y, PAL[5], 0.4 * heat * (1.0 if q == 0 else 0.6))
				elif e < 2.0 and q == 0 and heat > 0.4:
					col = PAL[5]
				elif (vr or hr) and heat > 0.3:
					var tip: bool = vr and dy < -hd + 4.0
					var sheen: bool = absf(fposmod(float(x + y) - t * 260.0, 90.0) - 45.0) < 3.0
					col = C.WHITE if (tip or (sheen and heat > 0.5)) else ((PAL[6] if heat > 0.6 else PAL[5]) if (vr and dy < 0.0) else (PAL[3] if heat > 0.6 else PAL[2]))
				else:
					col = FACE[q][st] if heat > 0.15 else ink
				p0.px(x, y, col)
		if not settled:
			p.glow(d.cx, d.cy, hd + 6.0, PAL[4], 0.22 * heat)
		if ki > 0.6 and ki < 1.8 and d.glint:
			glints.append([d, (ki - 0.6) / 1.2, hd])
	for g in glints:
		var u: float = g[1]
		if u <= 0.0 or u >= 1.0:
			continue
		var yy: float = (g[0].cy - g[2]) if g[2] != 0.0 else g[0].cy
		LIB.glint(p, g[0].cx, yy, 9.0 * M.pow(M.sin(PI * u), 0.7), g[0].spin + u * 1.5, PAL[6], PAL[5])
