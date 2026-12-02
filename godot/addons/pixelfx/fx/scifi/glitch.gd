const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")

const META := {
	name = "Glitch",
	desc = "The hero's signal breaks up in bursts: an RGB split, slices torn sideways, rows smeared out, junk blocks and dead pixels, then snaps back clean.",
	tags = ["scifi", "glitch", "digital", "corrupt", "hologram", "status", "loop"],
	size = Vector2i(88, 64),
	origin = Vector2i(44, 54),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#14101f", "#3b1f5c", "#ff2e63", "#ff7aa8", "#2ef2ff", "#b4fbff", "#ffffff"], seed = 7 },
}

const ACT := {
	onBody = true,
	poses = [
		[0.0, {}],
		[0.3, { turn = 0.3, lean = 3, crouch = 1, fx = 13, fy = -31, bx = 6, by = -14, hx = 1 }, "snap"],
		[0.37, { turn = 1.2, lean = -3, crouch = 0, fx = -9, fy = -14, bx = 14, by = -31, hx = -1 }, "snap"],
		[0.44, { turn = 0.3, lean = 3, crouch = 1, fx = 13, fy = -31, bx = 6, by = -14, hx = 1 }, "snap"],
		[0.53, {}, "snap"],
		[1.1, { turn = 1.2, lean = -3, crouch = 0, fx = -9, fy = -14, bx = 14, by = -31, hx = -1 }, "snap"],
		[1.23, {}, "snap"],
		[1.7, { turn = 0.3, lean = 3, crouch = 1, fx = 13, fy = -31, bx = 6, by = -14, hx = 1 }, "snap"],
		[1.8, { turn = 1.2, lean = -3, crouch = 3, fx = -9, fy = -14, bx = 14, by = -31, hx = -1 }, "snap"],
		[1.9, { turn = 0.3, lean = 3, crouch = 1, fx = 13, fy = -31, bx = 6, by = -14, hx = 1 }, "snap"],
		[2.0, { turn = 1.2, lean = -3, crouch = 0, fx = -9, fy = -14, bx = 14, by = -31, hx = -1 }, "snap"],
		[2.07, {}, "snap"],
		[2.4, {}],
	],
}

const FPS := 30
const NF := 72
const BURSTS := [[9, 16, 0.8], [33, 37, 0.5], [51, 62, 1.0]]

static func actor_alpha(_t: float, _o: Dictionary) -> float:
	return 0.0

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 7)
	var A: Dictionary = o.actor
	var S = o.seed
	var RED: int = PAL[2]
	var CYAN: int = PAL[4]
	var f := int(floor(t * FPS + 1e-6)) % NF
	var burst = null
	for b in BURSTS:
		if f >= b[0] and f <= b[1]:
			burst = b
			break
	var k: float = 0.0 if burst == null else burst[2]
	var r := func(a, b = null) -> float:
		return RNG.rand(S, f, a, b)
	var split: float = 0.0
	if burst != null:
		split = M.jround(1.0 + r.call(1) * 3.0 * k) * (-1.0 if r.call(2) < 0.5 else 1.0)
	var tears := []
	if burst != null:
		var i := 0
		while i < 1 + int(floor(r.call(3) * 4.0 * k)):
			tears.append([A.y + int(floor(r.call(4, i) * A.h)), 1 + int(floor(r.call(5, i) * 5.0)), M.jround((r.call(6, i) - 0.5) * 16.0 * k), r.call(7, i)])
			i += 1
	if burst == null and r.call(8) < 0.07:
		tears.append([A.y + int(floor(r.call(9) * A.h)), 1, -2.0 if r.call(10) < 0.5 else 2.0, 1.0])
	var interlace: bool = burst != null and r.call(11) < 0.3
	var roll := 0
	if burst != null and r.call(12) < 0.15:
		roll = -2 - int(floor(r.call(13) * 2.0))
	var poster: bool = burst != null and r.call(14) < 0.15 * k
	var tear_at := func(y: float) -> Variant:
		for tr in tears:
			if y >= tr[0] and y < tr[0] + tr[1]:
				return [tr[2], tr[3]]
		return null
	var bar: float = A.y + fmod((t / META.duration) * 2.0 * (A.h + 12.0), A.h + 12.0) - 6.0
	if split != 0.0:
		for my in A.h:
			for mx in A.w:
				if A.mask.data[my * A.w + mx] == 0:
					continue
				var y: float = A.y + my + roll
				var tr = tear_at.call(A.y + my)
				var dx: float = tr[0] if tr != null else 0.0
				p.px(A.x + mx + dx - split, y, RED)
				p.px(A.x + mx + dx + split, y, CYAN)
	for my in A.h:
		var ry: float = A.y + my
		var y: float = ry + roll
		if interlace and (my & 1) != 0:
			continue
		var tr = tear_at.call(ry)
		var dx: float = tr[0] if tr != null else 0.0
		var tint := 0
		if tr != null and tr[1] < 0.35:
			tint = RED if tr[1] < 0.18 else CYAN
		var near: float = absf(ry - bar)
		for mx in A.w:
			var c: int = A.pixels[my * A.w + mx]
			if c == 0:
				continue
			var col := c
			if poster:
				col = PAL[5] if C.luma(c) > 0.32 else PAL[1]
			elif tint != 0:
				col = C.mix(c, tint, 0.6)
			elif near < 1.0:
				col = C.mix(c, PAL[5], 0.35)
			p.px(A.x + mx + dx, y, col)
		if tr != null and absf(dx) > 2.0 and RNG.rand(S, f, ry) < 0.6:
			var right := dx > 0.0
			var smx := -1
			if right:
				for i in A.w:
					if A.mask.data[my * A.w + A.w - 1 - i] != 0:
						smx = A.w - 1 - i
						break
			else:
				for i in A.w:
					if A.mask.data[my * A.w + i] != 0:
						smx = i
						break
			if smx >= 0 and smx < A.w:
				var c2: int = A.pixels[my * A.w + smx]
				var L := 4 + int(floor(RNG.rand(S, f, ry, 1.0) * 10.0))
				for i in range(1, L + 1):
					p.dot(A.x + smx + dx + (i if right else -i), y, c2, 1.0 - float(i) / (L + 1))
	if roll != 0:
		for my in -roll:
			for mx in A.w:
				var c: int = A.pixels[my * A.w + mx]
				if c != 0 and ((mx + my) & 1) != 0:
					p.px(A.x + mx, A.y + A.h + roll + my, C.mix(c, PAL[1], 0.5))
	if burst != null:
		var i := 0
		while i < 2 + int(floor(r.call(20) * 5.0 * k)):
			var w: int = 2 + int(floor(r.call(21, i) * 9.0))
			var h: int = 1 + int(floor(r.call(22, i) * 3.0))
			var x: int = A.x - 6 + int(floor(r.call(23, i) * (A.w + 12.0)))
			var y: int = A.y + int(floor(r.call(24, i) * A.h))
			var colors := [C.WHITE, RED, CYAN, PAL[5], PAL[3]]
			var col: int = colors[int(floor(r.call(25, i) * 5.0))]
			if r.call(26, i) < 0.4:
				for yy in h:
					for xx in w:
						p.px(x + xx, y + yy, col if ((xx + yy) & 1) != 0 else PAL[0])
			else:
				p.rect(x, y, w, h, col)
			i += 1
	for b in BURSTS:
		var age: int = (f - b[0] + NF) % NF
		if age > b[1] - b[0] + 8:
			continue
		var i := 0
		while i < 10.0 * b[2]:
			var life := 4 + int(floor(RNG.rand(S, b[0], i) * 6.0))
			var at := int(floor(RNG.rand(S, b[0], i, 1.0) * (b[1] - b[0] + 1)))
			var q: int = age - at
			if q < 0 or q > life or (q > life / 2.0 and (q & 1) != 0):
				i += 1
				continue
			var x0: float = A.x + RNG.rand(S, b[0], i, 2.0) * A.w
			var y0: float = A.y + RNG.rand(S, b[0], i, 3.0) * A.h
			var side := -1 if RNG.rand(S, b[0], i, 4.0) < 0.5 else 1
			var dots := [C.WHITE, RED, CYAN]
			p.px(x0 + side * q * (1.0 + RNG.rand(S, b[0], i, 5.0) * 2.0), y0 - q * 0.5, dots[i % 3])
			i += 1
	if burst != null:
		if f == burst[0]:
			p.glow(A.x + A.w / 2.0, A.y + A.h / 2.0, 26.0, PAL[5], 0.4)
		p.glow(A.x + A.w / 2.0 - split * 4.0, A.y + A.h / 2.0, 18.0, RED, 0.18 * k)
		p.glow(A.x + A.w / 2.0 + split * 4.0, A.y + A.h / 2.0, 18.0, CYAN, 0.18 * k)
	if absf(bar - (A.y + A.h / 2.0)) < A.h / 2.0 + 3.0:
		p.glow_line(A.x - 2.0, bar, A.x + A.w + 2.0, bar, 4.0, PAL[4], 0.12)
