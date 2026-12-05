const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const TICK := 1.0 / 18.0
const IN0 := 0.03
const IN1 := 0.78
const OUT0 := 0.98
const OUT1 := 1.66

const META := {
	name = "Glitch wipe",
	desc = "Torn bands of black stutter across the screen, freezing and jerking back, their ragged edges split into magenta and cyan ghosts spitting data slivers; then they tear on through.",
	tags = ["transition", "screen", "glitch", "digital", "rgb", "bands", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 1.8,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		split = "#ff2d6f",
		palette = ["#041418", "#08303a", "#0c5260", "#108088", "#18b4b0", "#4ce8d8", "#b4fff0", "#ffffff"],
	},
}

static var _bands := {}
static var _bands_soa := {}

static func bands(seed) -> Array:
	if _bands.has(seed):
		return _bands[seed]
	var out := []
	var y := 0
	var i := 0
	while y < H:
		var r: float = RNG.rand(i, seed)
		var hraw: float = 5.0 + floor(RNG.rand(i, seed + 1) * 6.0) if r < 0.4 else (10.0 + floor(RNG.rand(i, seed + 1) * 10.0) if r < 0.85 else 20.0 + floor(RNG.rand(i, seed + 1) * 12.0))
		var h: float = minf(H - y, hraw)
		var a: float = M.clamp(0.5 + 0.55 * M.noise(y / 40.0, seed + 9) + (RNG.rand(i, seed + 2) - 0.5) * 0.25)
		var b: float = M.clamp(0.5 + 0.55 * M.noise(y / 40.0, seed + 19) + (RNG.rand(i, seed + 3) - 0.5) * 0.25)
		var span: float = 0.32 + RNG.rand(i, seed + 6) * 0.12
		out.append({
			i = i,
			y = y,
			h = h,
			dir = 1 if RNG.rand(i, seed + 4) < 0.82 else -1,
			off = RNG.rand(i, seed + 5),
			t0 = IN0 + a * (IN1 - IN0 - span),
			t1 = IN0 + a * (IN1 - IN0 - span) + span,
			o0 = OUT0 + b * (OUT1 - OUT0 - span),
			o1 = OUT0 + b * (OUT1 - OUT0 - span) + span,
		})
		y += int(h)
		i += 1
	_bands[seed] = out
	var nb := out.size()
	var bi := PackedInt32Array()
	var bf := PackedFloat64Array()
	bi.resize(nb * 4)
	bf.resize(nb * 5)
	for k in nb:
		var b: Dictionary = out[k]
		bi[k * 4 + 0] = int(b.i)
		bi[k * 4 + 1] = int(b.y)
		bi[k * 4 + 2] = int(b.h)
		bi[k * 4 + 3] = int(b.dir)
		bf[k * 5 + 0] = float(b.off)
		bf[k * 5 + 1] = float(b.t0)
		bf[k * 5 + 2] = float(b.t1)
		bf[k * 5 + 3] = float(b.o0)
		bf[k * 5 + 4] = float(b.o1)
	_bands_soa[seed] = { n = nb, bi = bi, bf = bf }
	return out

static func tear(b: Dictionary, t: float, t0: float, t1: float, salt: int) -> float:
	if t <= t0:
		return 0.0
	if t >= t1:
		return 1.0
	var n: int = int(floor((t + b.off * TICK) / TICK))
	while n > 0 and RNG.rand(n, b.i, salt) < 0.22:
		n -= 1
	var tq: float = n * TICK - b.off * TICK
	var u: float = M.clamp((tq - t0) / (t1 - t0))
	return M.clamp(M.ease("inOutQuad", u) + (RNG.rand(n, b.i, salt + 1) - 0.6) * 0.12 * M.sin(PI * u))

static func draw(p0, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ink: int = C.hex(o.color)
	var RED: int = C.hex(o.split)
	var p = LIB.clip_to(p0)
	var B := bands(o.seed)
	var fr: int = int(floor(t / TICK))
	var out: bool = t >= OUT0
	if p.exact and not p0._clipped and p0.sn == 0.0 and p0.cs == 1.0:
		var nat_gw = p0._get_nat()
		if nat_gw != null:
			var soa: Dictionary = _bands_soa[o.seed]
			var pal_i := PackedInt32Array([int(PAL[0]), int(PAL[1]), int(PAL[2]), int(PAL[3]), int(PAL[4]), int(PAL[5]), int(PAL[6]), int(PAL[7])])
			var sp_gw: int = nat_gw.transitions_glitch_wipe(p0.C, p0.L, p0.frame.light_x0, p0.frame.light_x1, soa.bi, soa.bf, pal_i, PackedInt32Array([soa.n, p0.w, p0.h, p0.ox, p0.oy, ink, RED, C.WHITE, fr, 1 if out else 0]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, p0.fade * p0.lightK, t]))
			if sp_gw >= 0:
				var ly0 := sp_gw & 65535
				var ly1 := sp_gw >> 16
				if ly0 < p0.frame.light_y0:
					p0.frame.light_y0 = ly0
				if ly1 > p0.frame.light_y1:
					p0.frame.light_y1 = ly1
				p0.frame.has_light = true
			return
	for b in B:
		var k: float = tear(b, t, b.o0, b.o1, 7) if out else tear(b, t, b.t0, b.t1, 3)
		if (not out and k <= 0.0) or (out and k >= 1.0):
			continue
		var moving: bool = k > 0.0 and k < 1.0
		var slip: int = 0
		if moving and RNG.rand(fr, b.i, 11) < 0.12:
			slip = int(M.jround((RNG.rand(fr, b.i, 12) - 0.5) * 18.0))
		var fwd: int = b.dir
		var e: float = (k * W if b.dir > 0 else W - k * W) + slip
		for y in range(b.y, b.y + int(b.h)):
			var jag: int = 0
			if moving:
				jag = int(M.jround((RNG.rand(fr, y, 14) - 0.5) * 6.0 + (RNG.rand(fr >> 1, b.i, 15) - 0.5) * 6.0))
			var ex: int = clampi(int(M.jround(e + jag)), 0, W)
			var behind: bool = (fwd > 0) != out
			if behind:
				if ex > 0:
					LIB.rect(p0, 0, y, ex, 1, ink)
			else:
				if ex < W:
					LIB.rect(p0, ex, y, W - ex, 1, ink)
			if not moving:
				continue
			var e1: int = ex - 1 if behind else ex
			var side: int = 1 if behind else -1
			var sp: int = 2 + ((b.i + fr) % 3)
			p.px(e1, y, C.WHITE)
			p.px(e1 + side * sp, y, RED)
			p.px(e1 + side * (sp + 1), y, RED)
			p.px(e1 - side * (sp + 1), y, PAL[5])
			p.px(e1 - side * (sp + 2), y, PAL[4])
			p.light(e1, y, C.WHITE, 0.45)
			p.light(e1 + side * (sp + 1), y, RED, 0.5)
			p.light(e1 + side * (sp + 3), y, RED, 0.22)
			p.light(e1 - side * (sp + 1), y, PAL[5], 0.45)
			p.light(e1 - side * (sp + 3), y, PAL[5], 0.22)
		if not moving:
			continue
		var ex2: int = clampi(int(M.jround(e)), 0, W)
		var op: int = 1 if ((fwd > 0) != out) else -1
		p.glow(ex2, b.y + b.h / 2.0, b.h * 0.7 + 7.0, RED if (b.i & 1) else PAL[5], 0.28)
		for s in int(b.h):
			if RNG.rand(fr, b.i, 100 + s) > 0.55:
				continue
			var x: int = ex2 + op * int(M.jround(M.pow(RNG.rand(fr, b.i, 200 + s), 2.0) * 22.0 - 4.0))
			var y: int = b.y + int(floor(RNG.rand(fr, b.i, 300 + s) * b.h))
			p.px(x, y, [C.WHITE, PAL[6], PAL[5], RED][int(floor(RNG.rand(fr, b.i, 400 + s) * 4.0))])
		for s in 4:
			if RNG.rand(fr, b.i, 20 + s) > 0.5:
				continue
			var ln: int = 2 + int(floor(M.pow(RNG.rand(fr, b.i, 30 + s), 2.0) * 60.0))
			var ahead: bool = RNG.rand(fr, b.i, 40 + s) < 0.6
			var d: int = int(floor(M.pow(RNG.rand(fr, b.i, 50 + s), 1.5) * 70.0)) + 4
			var y: int = b.y + int(floor(RNG.rand(fr, b.i, 60 + s) * b.h))
			var x: int
			if ahead:
				x = ex2 + d if op > 0 else ex2 - d - ln
			else:
				x = ex2 - d - ln if op > 0 else ex2 + d
			var c: int = [C.WHITE, PAL[6], PAL[5], RED][int(floor(RNG.rand(fr, b.i, 70 + s) * 4.0))]
			p.rect(x, y, ln, 1, c)
			for q in range(0, ln, 3):
				p.light(x + q, y, c, 0.35)
		if b.h >= 8 and RNG.rand(fr, b.i, 80) < 0.35:
			var bw: int = 6 + int(floor(RNG.rand(fr, b.i, 81) * 10.0))
			var bh: int = 3 + int(floor(RNG.rand(fr, b.i, 82) * minf(6.0, b.h - 3.0)))
			var x: int = ex2 + op * int(floor(RNG.rand(fr, b.i, 83) * 24.0 - 4.0)) - (bw if op < 0 else 0)
			var y: int = b.y + int(floor(RNG.rand(fr, b.i, 84) * (b.h - bh)))
			var c: int = PAL[5] if RNG.rand(fr, b.i, 85) < 0.5 else RED
			p.rect(x, y, bw, 1, c)
			p.rect(x, y + bh - 1, bw, 1, c)
			p.rect(x, y, 1, bh, c)
			p.rect(x + bw - 1, y, 1, bh, c)
			for q in range(0, bw, 2):
				p.light(x + q, y, c, 0.25)
	if t > IN1 and t < OUT0 + 0.05:
		for s in 3:
			if RNG.rand(fr, s, 90) > 0.4:
				continue
			var y: int = int(floor(RNG.rand(fr, s, 91) * H))
			var x: int = int(floor(RNG.rand(fr, s, 92) * W))
			var ln: int = 3 + int(floor(M.pow(RNG.rand(fr, s, 93), 2.0) * 40.0))
			p.rect(x, y, ln, 1, PAL[4] if s == 0 else (PAL[3] if s == 1 else RED))
