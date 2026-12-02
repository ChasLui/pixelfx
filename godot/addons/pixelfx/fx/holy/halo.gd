extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Halo",
	desc = "A ring of gold light floats over the head with a glint running round it; fine dust sifts down from it and the head catches its light.",
	tags = ["holy", "halo", "saint", "buff", "glow", "character", "loop"],
	size = Vector2i(56, 80),
	origin = Vector2i(28, 70),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#3b1d2a", "#7a3a2c", "#c4652e", "#f0a040", "#ffd25e", "#fff0a0", "#fffbe0", "#ffffff"], seed = 5 },
}

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 1.1, fx = -1, fy = -26, bx = 2, by = -26, armsFront = true, hy = 1, ffx = -3, fbx = 4 }],
		[0.5, { turn = 1.1, crouch = 1, fx = -1, fy = -26, bx = 2, by = -26, armsFront = true, hy = 1, ffx = -3, fbx = 4 }],
		[1.0, { turn = 1.1, crouch = 1, fx = -1, fy = -26, bx = 2, by = -26, armsFront = true, hy = 2, ffx = -3, fbx = 4 }],
		[1.5, { turn = 1.1, crouch = 1, fx = -1, fy = -26, bx = 2, by = -26, armsFront = true, hy = 1, ffx = -3, fbx = 4 }],
		[2.0, { turn = 1.1, fx = -1, fy = -26, bx = 2, by = -26, armsFront = true, hy = 1, ffx = -3, fbx = 4 }],
	],
}

const HY := -46.0
const RX := 9.5
const RY := 2.6
const T := 2.0

static func apart(a: float, b: float) -> float:
	return absf(fposmod(a - b + PI, M.TAU) - PI)

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var ph := (t / T) * M.TAU
	var A = o.get("actor")
	var y0 := HY + (-1.0 if M.sin(ph) > 0.55 else 0.0)
	var gl := PI / 2.0 + ph
	if A != null:
		var m: Dictionary = A.mask
		var px: PackedInt32Array = A.pixels
		for i in m.w:
			for j in mini(m.h, 9):
				var c: int = px[j * m.w + i]
				if c == 0 or C.luma(c) < 0.15:
					continue
				var x: int = A.x + i
				var y: int = A.y + j
				p.px(x, y, C.mix(c, PAL[6], 0.45))
				var c2: int = px[(j + 1) * m.w + i] if j + 1 < m.h else 0
				if c2 != 0 and C.luma(c2) >= 0.15:
					p.px(x, y + 1, C.mix(c2, PAL[5], 0.18))
				for d in 5:
					p.light(x, y + d, PAL[4], 0.3 * (1.0 - d / 5.0))
				break
	var n := 92
	for j in n:
		var g := (float(j) / n) * M.TAU
		var x := M.cos(g) * RX
		var y := y0 + M.sin(g) * RY
		var near := M.sin(g) >= 0.0
		var shimmer := M.sin(g * 3.0 - ph * 2.0) > 0.7
		var hot := apart(g, gl) < 0.3
		if near:
			p.px(x, y, C.WHITE if hot else (C.WHITE if shimmer else PAL[6]))
			p.px(x, y + 1.0, PAL[6] if hot else PAL[4])
		else:
			p.dot(x, y, C.WHITE if hot else (PAL[6] if shimmer else PAL[5]), 0.9)
	p.glow(0.0, y0, 20.0, PAL[4], 0.4)
	p.glow(0.0, y0 + 1.0, 9.0, C.WHITE, 0.16)
	var gx := M.cos(gl) * RX
	var gy := y0 + M.sin(gl) * RY
	if M.sin(gl) > -0.2:
		SIM.sparkle(p, gx, gy + 0.5, 1.5 + 2.5 * maxf(0.0, M.sin(gl)), C.WHITE, PAL[6], 0.45)
	else:
		p.glow(gx, gy, 5.0, PAL[6], 0.3)
	p.glow_line(0.0, y0 + 2.0, 0.0, y0 + 9.0, 9.0, PAL[4], 0.16)
	FLY.cycle(t, T, 6, o.seed + 3, func(g) -> float: return g.range(0.3, 0.5), func(age: float, life: float, R, _i: int) -> void:
		var g: float = R.range(0.0, M.TAU)
		var d: float = R.range(1.1, 1.5)
		var k := M.sin((age / life) * PI)
		SIM.sparkle(p, M.cos(g) * RX * d, y0 + M.sin(g) * RY * d - R.range(1.0, 4.0), 1.0 + 2.0 * k, C.WHITE, PAL[6], 0.4 * k))
	FLY.cycle(t, T, 16, o.seed, func(g) -> float: return g.range(0.8, 1.5), func(age: float, life: float, R, _i: int) -> void:
		var g: float = R.range(0.0, M.TAU)
		var u := age / life
		var x: float = M.cos(g) * RX * R.range(0.8, 1.0) + M.sin(u * 5.0 + g) * 1.2
		var y: float = y0 + M.sin(g) * RY + 1.0 + u * R.range(7.0, 14.0)
		var tw := 0.6 + 0.4 * M.sin(age * 18.0 + g * 7.0)
		var k := M.sin(u * PI) * tw
		p.dot(x, y, C.WHITE if tw > 0.85 else PAL[6], minf(1.0, k * 1.5))
		p.light(x, y, PAL[5], 0.5 * k))
