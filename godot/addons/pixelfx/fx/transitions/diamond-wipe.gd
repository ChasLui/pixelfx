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
	var direct: bool = p0.sn == 0.0 and p0.cs == 1.0 and p0.fade >= 1.0
	var Cbuf: PackedInt32Array = p0.C
	var Lbuf: PackedInt32Array = p0.L
	var lx0: PackedInt32Array = p0.frame.light_x0
	var lx1: PackedInt32Array = p0.frame.light_x1
	var PW: int = p0.w
	var PH: int = p0.h
	var pox: int = p0.ox
	var poy: int = p0.oy
	var ptx: float = p0.tx
	var pty: float = p0.ty
	var pfx: float = p0.fx
	var lk: float = p0.fade * p0.lightK
	var pal2: int = PAL[2]
	var pal3: int = PAL[3]
	var pal4: int = PAL[4]
	var pal5: int = PAL[5]
	var pal6: int = PAL[6]
	var p5r: float = float(pal5 & 255)
	var p5g: float = float((pal5 >> 8) & 255)
	var p5b: float = float((pal5 >> 16) & 255)
	var t_sheen: float = t * 260.0
	var any_lit := false
	var nat = p0._get_nat() if (direct and not p0._clipped) else null
	var pal_a := PackedInt32Array()
	if nat != null:
		pal_a.resize(8)
		for pi in 8:
			pal_a[pi] = int(PAL[pi])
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
		if nat != null:
			if nat.transitions_diamond_one(Cbuf, Lbuf, lx0, lx1, pal_a, PW, PH, pox, poy, ptx, pty, pfx, lk, d.cx, d.cy, hd, heat, t_sheen, ink) != 0:
				any_lit = true
			if not settled:
				p.glow(d.cx, d.cy, hd + 6.0, pal4, 0.22 * heat)
			if ki > 0.6 and ki < 1.8 and d.glint:
				glints.append([d, (ki - 0.6) / 1.2, hd])
			continue
		var y0: int = maxi(0, int(floor(d.cy - hd)))
		var y1: int = mini(H - 1, int(ceil(d.cy + hd)))
		var dcx: float = d.cx
		var dcy: float = d.cy
		var st: int = 0 if heat > 0.66 else (1 if heat > 0.33 else 2)
		var f0: int = FACE[0][st] if heat > 0.15 else ink
		var f1: int = FACE[1][st] if heat > 0.15 else ink
		var f2: int = FACE[2][st] if heat > 0.15 else ink
		var f3: int = FACE[3][st] if heat > 0.15 else ink
		var r0: int = (C.WHITE if heat > 0.5 else pal6) if heat > 0.15 else ink
		var r1: int = (pal6 if heat > 0.5 else pal5) if heat > 0.15 else ink
		var r2: int = (pal5 if heat > 0.5 else pal4) if heat > 0.15 else ink
		var r3: int = (pal4 if heat > 0.5 else pal3) if heat > 0.15 else ink
		var k_q0: float = 0.4 * heat * lk
		var k_q1: float = 0.24 * heat * lk
		var heat15 := heat > 0.15
		var heat30 := heat > 0.3
		var heat40 := heat > 0.4
		var heat50 := heat > 0.5
		var heat60 := heat > 0.6
		var vr_col: int = pal6 if heat60 else pal5
		var hr_col: int = pal3 if heat60 else pal2
		for y in range(y0, y1 + 1):
			var dy: float = y + 0.5 - dcy
			var ady: float = absf(dy)
			var w: float = hd - ady
			if w <= 0.0:
				continue
			var x0: int = maxi(0, int(ceil(dcx - w - 0.5)))
			var x1: int = mini(W - 1, int(floor(dcx + w - 0.5)))
			if x1 < x0:
				continue
			if settled:
				if direct:
					var sy_s: int = int(floor(pty + y + 0.5)) - poy
					if sy_s >= 0 and sy_s < PH:
						var row_s: int = sy_s * PW
						for x in range(x0, x1 + 1):
							var sx_s: int = int(floor(ptx + (x + 0.5) * pfx)) - pox
							if sx_s >= 0 and sx_s < PW:
								Cbuf[row_s + sx_s] = ink
				else:
					LIB.rect(p0, x0, y, x1 - x0 + 1, 1, ink)
				continue
			var hr: bool = dy > -1.0 and dy <= 0.0
			var qy: int = 0 if dy < 0.0 else 2
			var dy_neg := dy < 0.0
			var dy_tip := dy < -hd + 4.0
			if direct:
				var sy: int = int(floor(pty + y + 0.5)) - poy
				if sy < 0 or sy >= PH:
					continue
				var row: int = sy * PW
				var row_lit := false
				for x in range(x0, x1 + 1):
					var sx: int = int(floor(ptx + (x + 0.5) * pfx)) - pox
					if sx < 0 or sx >= PW:
						continue
					var dx: float = x + 0.5 - dcx
					var e: float = w - absf(dx)
					var q: int = qy + (0 if dx < 0.0 else 1)
					var idx: int = row + sx
					if e < 1.0:
						Cbuf[idx] = r0 if q == 0 else (r1 if q == 1 else (r2 if q == 2 else r3))
						if heat15:
							var k2: float = k_q0 if q == 0 else k_q1
							if k2 > 0.004:
								var dl: int = Lbuf[idx]
								var lr: int = int(minf(255.0, float(dl & 255) + p5r * k2))
								var lg: int = int(minf(255.0, float((dl >> 8) & 255) + p5g * k2))
								var lb: int = int(minf(255.0, float((dl >> 16) & 255) + p5b * k2))
								Lbuf[idx] = (255 << 24) | (lb << 16) | (lg << 8) | lr
								row_lit = true
					elif e < 2.0 and q == 0 and heat40:
						Cbuf[idx] = pal5
					elif heat30 and ((dx > -1.0 and dx <= 0.0) or hr):
						var vr: bool = dx > -1.0 and dx <= 0.0
						var tip: bool = vr and dy_tip
						var sheen: bool = absf(fposmod(float(x + y) - t_sheen, 90.0) - 45.0) < 3.0
						Cbuf[idx] = C.WHITE if (tip or (sheen and heat50)) else (vr_col if (vr and dy_neg) else hr_col)
					else:
						Cbuf[idx] = f0 if q == 0 else (f1 if q == 1 else (f2 if q == 2 else f3))
				if row_lit:
					lx0[sy] = 0
					lx1[sy] = PW - 1
					any_lit = true
			else:
				for x in range(x0, x1 + 1):
					var dx: float = x + 0.5 - dcx
					var e: float = w - absf(dx)
					var q: int = qy + (0 if dx < 0.0 else 1)
					var vr: bool = dx > -1.0 and dx <= 0.0
					var col: int
					if e < 1.0:
						col = r0 if q == 0 else (r1 if q == 1 else (r2 if q == 2 else r3))
						if heat15:
							p0.light(x, y, pal5, 0.4 * heat * (1.0 if q == 0 else 0.6))
					elif e < 2.0 and q == 0 and heat40:
						col = pal5
					elif (vr or hr) and heat30:
						var tip: bool = vr and dy_tip
						var sheen: bool = absf(fposmod(float(x + y) - t_sheen, 90.0) - 45.0) < 3.0
						col = C.WHITE if (tip or (sheen and heat50)) else (vr_col if (vr and dy_neg) else hr_col)
					else:
						col = f0 if q == 0 else (f1 if q == 1 else (f2 if q == 2 else f3))
					p0.px(x, y, col)
		if not settled:
			p.glow(d.cx, d.cy, hd + 6.0, pal4, 0.22 * heat)
		if ki > 0.6 and ki < 1.8 and d.glint:
			glints.append([d, (ki - 0.6) / 1.2, hd])
	if any_lit:
		p0.frame.light_y0 = 0
		p0.frame.light_y1 = PH - 1
		p0.frame.has_light = true
	for g in glints:
		var u: float = g[1]
		if u <= 0.0 or u >= 1.0:
			continue
		var yy: float = (g[0].cy - g[2]) if g[2] != 0.0 else g[0].cy
		LIB.glint(p, g[0].cx, yy, 9.0 * M.pow(M.sin(PI * u), 0.7), g[0].spin + u * 1.5, PAL[6], PAL[5])
