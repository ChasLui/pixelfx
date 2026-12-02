const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const YC := float(H) / 2.0
const XC := float(W) / 2.0
const SQ0 := 0.06
const SQ1 := 0.34
const LN1 := 0.56
const DOT1 := 0.86
const ON0 := 1.06
const ON1 := 1.16
const OPEN1 := 1.42

const META := {
	name = "CRT off",
	desc = "The picture squeezes into a white-hot glowing line, the line into a dot that lingers as a fading afterglow; then it switches back on, dot to line to picture, with a warm-up glow.",
	tags = ["transition", "screen", "crt", "tv", "retro", "switch", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.0,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		palette = ["#060a14", "#0e1a33", "#1a3360", "#2a5a9a", "#4a8fd0", "#8cc4f0", "#d4ecff", "#ffffff"],
	},
}

static func shape(t: float) -> Dictionary:
	if t < SQ0:
		return { h = float(H), w = XC }
	if t < SQ1:
		return { h = maxf(1.0, H * (1.0 - M.ease("inCubic", (t - SQ0) / (SQ1 - SQ0)))), w = XC }
	if t < LN1:
		return { h = 1.0, w = XC * (1.0 - M.ease("inQuad", (t - SQ1) / (LN1 - SQ1))) }
	if t < ON0:
		return { h = 0.0, w = 0.0 }
	if t < ON1:
		return { h = 1.0, w = XC * M.ease("outExpo", (t - ON0) / (ON1 - ON0)) }
	return { h = maxf(1.0, H * M.ease("outCubic", M.clamp((t - ON1) / (OPEN1 - ON1)))), w = XC }

static func draw(p0, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ink: int = C.hex(o.color)
	var p = LIB.clip_to(p0)
	var sh := shape(t)
	var h: float = sh.h
	var w: float = sh.w
	var fl: float = 0.85 + 0.15 * RNG.rand(int(floor(t * 30.0)), 7, o.seed)
	if t >= OPEN1 + 0.02 and t < OPEN1 + 0.6:
		var u: float = (t - OPEN1) / 0.6
		var band: float = -20.0 + u * (H + 40.0)
		for y in H:
			var k: float = 0.22 * M.pow(1.0 - u, 2.0) + 0.3 * M.pow(maxf(0.0, 1.0 - absf(y - band) / 10.0), 2.0) * (1.0 - u) + (0.05 * (1.0 - u) if (y & 1) else 0.0)
			if k > 0.01:
				for x in W:
					p0.light(x, y, PAL[5], k)
		return
	if h >= H:
		return
	var top: int = int(M.jround(YC - h / 2.0))
	var bot: int = int(M.jround(YC + h / 2.0))
	if top > 0:
		LIB.rect(p0, 0, 0, W, top, ink)
	if bot < H:
		LIB.rect(p0, 0, bot, W, H - bot, ink)
	if h > 2.0:
		var sq: float = 1.0 - h / H
		for y in range(top, bot):
			var e: int = mini(y - top, bot - 1 - y)
			var k: float = 0.55 * sq * sq + (0.08 * sq if (y & 1) else 0.0) + 0.35 * M.pow(maxf(0.0, 1.0 - e / 6.0), 2.0)
			for x in W:
				p0.light(x, y, PAL[5], k * fl)
		for y in [top - 1, bot]:
			if y >= 0 and y < H:
				LIB.rect(p0, 0, y, W, 1, PAL[6] if sq > 0.6 else PAL[5])
		return
	var dot_phase: bool = t >= LN1 and t < ON0
	var x0: int = int(floor(XC - w))
	var x1: int = int(ceil(XC + w))
	var fresh: bool = t < SQ1 + 0.08 or (t > ON0 and t < ON1 + 0.04)
	if h > 0.0 and w >= 1.0:
		var fr: int = int(floor(t * 30.0))
		for x in range(maxi(0, x0), mini(W, x1)):
			var u: float = absf(x + 0.5 - XC) / w
			var y: int = int(M.jround(YC + M.noise(x / 23.0 + t * 9.0, o.seed) * (0.7 + 0.5 * u)))
			p0.px(x, y, C.WHITE if u < 0.85 else PAL[6])
			if u < 0.92:
				p0.px(x, y - 1, PAL[6])
				p0.px(x, y + 1, PAL[6] if u < 0.6 else PAL[5])
			if fresh and u < 0.8:
				p0.dot(x, y - 2, PAL[4], 0.5)
				p0.dot(x, y + 2, PAL[4], 0.5)
			if RNG.rand(x, fr, o.seed + 3) < 0.06:
				var side: int = -1 if RNG.rand(x, fr, o.seed + 4) < 0.5 else 1
				p.px(x, y + side * (2 + int(floor(RNG.rand(x, fr, o.seed + 5) * 4.0))), C.WHITE if RNG.rand(x, fr, 6) < 0.5 else PAL[5])
			p0.light(x, y, PAL[6], 0.5 * fl * (1.0 - u * 0.6))
		for x in range(x0, x1 + 1, 9):
			p.glow(x, YC, 10, PAL[5], 0.35 * fl)
		p.glow(XC, YC, minf(70.0, 16.0 + w * 0.4), PAL[5], 0.4 * fl)
	if dot_phase:
		var u: float = (t - LN1) / (DOT1 - LN1)
		if u < 0.35:
			LIB.glint(p, XC, YC, 10.0 * (1.0 - u / 0.35) + 3.0, 0.2 + u * 2.0, PAL[6], PAL[5])
		if u < 1.0:
			p.px(XC, YC, C.WHITE if u < 0.5 else (PAL[6] if u < 0.75 else PAL[4]))
			p.px(XC - 1, YC, PAL[6] if u < 0.4 else PAL[4])
			var sm: int = int(M.jround(9.0 * (1.0 - u)))
			for k in range(2, sm + 1):
				p.dot(XC - k, YC, PAL[4], 1.0 - k / float(sm + 1))
				p.dot(XC + k - 1, YC, PAL[4], 1.0 - k / float(sm + 1))
			p.glow(XC, YC, 22.0 * (1.0 - u * 0.5), PAL[5], 0.55 * M.pow(1.0 - u, 1.5))
	var s: float = t - ON0
	if s >= 0.0 and s < 0.14:
		LIB.glint(p, XC, YC, 12.0 * (1.0 - s / 0.14) + 2.0, 0.4 + s * 6.0, PAL[6], PAL[5])
		p.glow(XC, YC, 40, C.WHITE, 0.5 * (1.0 - s / 0.14))
