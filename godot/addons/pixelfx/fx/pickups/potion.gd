const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Potion",
	desc = "A round glass flask of glowing brew rocks in the air: the brew sloshes behind the rock, bubbles rise and pop, light glows through the glass, wisps curl off the cork.",
	tags = ["pickup", "potion", "flask", "brew", "magic", "loop"],
	size = Vector2i(56, 72),
	origin = Vector2i(28, 64),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#1a0516", "#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"], seed = 5 },
}

const RB := 7.0
const HOVER := 17.0
const NECK := 2.0
const LIP := -12.0
const CORK_TOP := -16.0

static var INK: int = C.hex("#120d1a")
static var GLASS: int = C.hex("#2a2236")
static var CORK := C.ramp(["#2a160c", "#4e2c16", "#7a4a26", "#a8703a", "#d09a5a"])
static var L = LIB.Layer.new(40, 44)

static func pose(ph: float) -> Dictionary:
	return { y = -HOVER - 1.4 * M.sin(ph * M.TAU), tilt = 0.13 * M.sin(ph * M.TAU + 0.4) }

static func surface(x: float, ph: float) -> float:
	return -0.5 + 0.17 * M.sin(ph * M.TAU - 0.9) * x + 0.45 * M.sin(x * 0.85 + ph * M.TAU * 3.0)

static func flask(p, C8: Array, t: float, ph: float, cy: float, tilt: float, seed: int) -> void:
	var ct := M.cos(tilt)
	var st := M.sin(tilt)
	L.begin(-20.0, floorf(cy) - 22.0)
	L.fill(-20.0, floorf(cy) - 22.0, 19.0, floorf(cy) + 12.0, func(px: float, py: float) -> int:
		var wx: float = px
		var wy: float = py - cy
		var fx: float = wx * ct + wy * st
		var fy: float = -wx * st + wy * ct
		var d: float = sqrt(fx * fx + fy * fy)
		if fy < LIP - 0.5 and fy >= CORK_TOP and absf(fx) <= NECK + 0.2:
			return CORK[4] if fy < CORK_TOP + 1.0 else (CORK[3] if fx < -0.6 else (CORK[1] if fx > 1.0 else CORK[2]))
		if fy >= LIP - 0.5 and fy < LIP + 1.0 and absf(fx) <= NECK + 1.4:
			return C.mix(C.WHITE, C8[6], 0.4) if fx < 0.0 else C.mix(GLASS, C8[5], 0.45)
		var in_neck: bool = fy >= LIP + 1.0 and fy < -RB + 2.0 and absf(fx) <= NECK + 0.6
		if d > RB and not in_neck:
			return 0
		var wall: bool = (absf(fx) > NECK - 0.5) if in_neck else (d > RB - 1.0)
		var s: float = surface(wx, ph)
		var depth: float = wy - s
		if not wall and not in_neck and depth > 0.0:
			var core: float = 1.0 - sqrt((wx * 0.85) * (wx * 0.85) + (wy - 1.8) * (wy - 1.8)) / RB
			if depth < 0.9:
				return C.WHITE if wx < -1.5 and wx > -4.5 else C8[6]
			var k: int = 5 if core > 0.62 else (4 if core > 0.38 else (3 if core > 0.18 else 2))
			if depth < 1.9 and k < 5:
				k += 1
			if wx > 1.5 and wy > 2.0:
				k -= 1
			return C8[maxi(2, mini(6, k))]
		if wall:
			var lit: float = (-fx * 0.75 - fy * 0.66) / maxf(1.0, d)
			if in_neck:
				return C.mix(GLASS, C8[6], 0.55) if fx < 0.0 else C.mix(GLASS, C8[5], 0.3)
			if lit > 0.82:
				return C.mix(C.WHITE, C8[6], 0.3)
			if lit > 0.3:
				return C.mix(GLASS, C8[6], 0.5)
			return C8[3] if depth > 0.0 else C.mix(GLASS, C8[5], 0.28)
		return GLASS)
	L.outline(INK).draw(p)
	var a := 3.45
	while a < 4.35:
		var lx: float = M.cos(a + tilt) * (RB - 2.2)
		var ly: float = M.sin(a + tilt) * (RB - 2.2)
		p.px(lx, cy + ly, C.WHITE if a > 3.7 and a < 4.1 else C.mix(C.WHITE, C8[6], 0.5))
		a += 0.04
	p.px(M.jround(2.0 * M.cos(tilt) + 3.0 * M.sin(tilt)), M.jround(cy - 3.0), C.WHITE)
	FLY.cycle(t, META.duration, 10, seed, func(g) -> float:
		return g.range(0.7, 1.3), func(age: float, life: float, r, i: int) -> void:
		var x0: float = r.range(-4, 4)
		var r0: float = r.range(0.6, 1.7)
		var vy: float = r.range(7, 13)
		var x: float = x0 + M.sin(age * r.range(5, 9) + r.range(0, M.TAU)) * 0.7
		var y: float = cy + 5.5 - vy * age
		var ph2: float = (t + age) / META.duration
		var top: float = cy + surface(x, ph2)
		if y > top + 0.8:
			var rr: float = r0 * (0.7 + 0.5 * (age / life))
			if sqrt(x * x + (y - cy) * (y - cy)) > RB - 1.5:
				return
			if rr < 0.95:
				p.px(x, y, C8[6])
			else:
				p.px(x, y, C8[3])
				p.px(x + 1.0, y, C8[6])
				p.px(x, y - 1.0, C.WHITE)
				p.px(x + 1.0, y - 1.0, C8[6])
				if rr > 1.4:
					p.px(x - 1.0, y, C8[5])
					p.px(x, y + 1.0, C8[4])
			p.glow(x + 0.5, y, 3.0, C8[6], 0.15)
		else:
			var k: float = M.clamp((top + 0.8 - y) / 3.0)
			if k < 1.0:
				var aa := PI
				while aa < M.TAU:
					p.dot(x + M.cos(aa) * (1.0 + k * 2.0), top - 0.5 + M.sin(aa) * (1.0 + k * 2.0) * 0.5, C.WHITE if k < 0.5 else C8[6], 1.2 - k)
					aa += 0.6
				p.dot(x - 1.0, top - 1.5 - k * 3.0, C8[6], 1.0 - k)
				p.dot(x + 1.5, top - 2.0 - k * 4.0, C.WHITE, 1.0 - k))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var ps: Dictionary = pose(ph)
	var y: float = ps.y
	LIB.blobShadow(p, 0.0, 7.5, 0.8 - (-y - HOVER + 1.4) * 0.06)
	LIB.pool(p, 0.0, 0.5, 18.0, 3.0, C8[5], 0.3)
	FLY.cycle(t, META.duration, 7, o.seed + 1, func(g) -> float:
		return g.range(1.2, 1.8), func(age: float, life: float, r, i: int) -> void:
		var side: int = r.sign_r()
		var f: float = r.range(3, 4.5)
		var ph0: float = r.range(0, M.TAU)
		var vy: float = r.range(11, 16)
		var x0: float = r.range(-1, 1)
		var j := 0
		while j < 9:
			var a: float = age - j * 0.04
			if a < 0.0:
				break
			var x: float = x0 + M.sin(a * f + ph0) * (0.8 + a * 3.2) * side
			var yy: float = y + CORK_TOP - 1.0 - a * vy
			var k: float = (1.0 - a / life) * minf(1.0, a / 0.15) * (1.0 - j / 9.0)
			p.dot(x, yy, C.WHITE if j == 0 else (C8[6] if j < 3 else C8[5]), k * 1.4)
			if j == 0:
				p.glow(x, yy, 4.0, C8[5], 0.3 * k)
			j += 1)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var ps: Dictionary = pose(ph)
	var y: float = ps.y
	var tilt: float = ps.tilt
	p.glow(0.0, y + 1.5, 26.0, C8[4], 0.22)
	flask(p, C8, t, ph, y, tilt, o.seed)
	p.glow(0.0, y + 2.0, 10.0, C8[5], 0.38 + 0.08 * M.sin(ph * M.TAU * 2.0))
	var g: float = fmod(ph + 0.2, 0.5) / 0.5
	if g < 0.16:
		LIB.glint(p, -4.0, y - 4.0, 2.6 * M.sin((g / 0.16) * PI), C.WHITE, 0.4)
