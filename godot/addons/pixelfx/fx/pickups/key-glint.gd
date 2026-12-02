const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Key glint",
	desc = "An ornate silver key hovering and rocking; a glint runs from its bow down the shaft to the teeth and bursts off the tip as falling sparks.",
	tags = ["pickup", "key", "unlock", "item", "loop"],
	size = Vector2i(72, 60),
	origin = Vector2i(36, 54),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#0e1018", "#222838", "#3c4660", "#5e6d8e", "#8c9cbc", "#bccae2", "#e6eeff", "#ffffff"], seed = 7 },
}

static var L = LIB.Layer.new(48, 40)
const HOVER := 19.0
const MID := 8.0
const TIP := 17.5
const G0 := 0.18
const G1 := 0.5

static func pose(ph: float) -> Dictionary:
	return { y = -HOVER - 1.6 * M.sin(ph * M.TAU), a = 0.42 + 0.11 * M.sin(ph * M.TAU + 0.9) }

static func to_world(u: float, v: float, cx: float, cy: float, a: float) -> Array:
	return [cx + (u - MID) * M.cos(a) - v * M.sin(a), cy + (u - MID) * M.sin(a) + v * M.cos(a)]

static func part(u: float, v: float) -> int:
	var rb: float = sqrt(u * u + v * v)
	if rb <= 4.6 and rb >= 2.1:
		return 1
	if u >= 4.3 and u <= 6.0 and absf(v) <= 1.9:
		return 2
	if u >= 6.0 and u <= TIP and absf(v) <= 1.0:
		return 3
	if u >= 12.6 and u <= TIP - 0.3 and v > 1.0 and v <= 4.6 and not (u > 14.3 and u < 15.4 and v > 2.7):
		return 4
	return 0

static func key(p, C8: Array, cx: float, cy: float, a: float, gu: float) -> void:
	var ca := M.cos(a)
	var sa := M.sin(a)
	L.begin(floorf(cx) - 24.0, floorf(cy) - 20.0)
	L.fill(floorf(cx) - 24.0, floorf(cy) - 20.0, floorf(cx) + 23.0, floorf(cy) + 19.0, func(px: float, py: float) -> int:
		var dx: float = px - cx
		var dy: float = py - cy
		var u: float = dx * ca + dy * sa + MID
		var v: float = -dx * sa + dy * ca
		var k: int = part(u, v)
		if k == 0:
			return 0
		var ny: float
		if k == 1:
			var rb: float = sqrt(u * u + v * v)
			var out: float = 1.0 if rb > 3.4 else -1.0
			var wx: float = (u / rb) * out
			var wy: float = (v / rb) * out
			ny = -(((wx * ca - wy * sa) * -0.6) + (wx * sa + wy * ca) * -0.8)
		elif v < -0.35:
			ny = 0.8
		elif v > 0.35 and k != 4:
			ny = -0.6
		elif k == 4:
			ny = -0.5 if v > 3.6 else 0.1
		else:
			ny = 0.2
		var ci: int = 6 if ny > 0.55 else (4 if ny > 0.15 else (3 if ny > -0.3 else 2))
		if k == 2:
			ci = mini(7, ci + 1)
		var g: float = absf(u + v * 0.45 - gu)
		if g < 0.8:
			return C.WHITE
		if g < 2.0:
			ci = mini(7, ci + 2)
		return C8[ci])
	L.outline(C8[0]).draw(p)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var ps: Dictionary = pose(t / META.duration)
	var y: float = ps.y
	LIB.blobShadow(p, 0.0, 10.0, 0.8 - (-y - HOVER + 1.6) * 0.06)

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var T: float = META.duration
	var ph: float = t / T
	var ps: Dictionary = pose(ph)
	var y: float = ps.y
	var a: float = ps.a
	var q: float = (ph - G0) / (G1 - G0)
	var gu: float = -5.0 + (TIP + 7.0) * M.ease("inOutSine", q) if q > 0.0 and q < 1.0 else -100.0
	var b: Array = to_world(0.0, 0.0, 0.0, y, a)
	var e: Array = to_world(TIP, 0.0, 0.0, y, a)
	p.glow(0.0, y, 24.0, C8[4], 0.3)
	p.glow_line(b[0], b[1], e[0], e[1], 7.0, C8[5], 0.16)
	key(p, C8, 0.0, y, a, gu)
	var i := 0
	while i < 4:
		var life := 0.4
		var age: float = LIB.wrap(t - ((i + 0.6) / 4.0) * T, T)
		if age <= life:
			var an: float = RNG.rand(i, o.seed, 8) * M.TAU
			var d: float = 9.0 + RNG.rand(i, o.seed, 9) * 6.0
			var k: float = M.sin((age / life) * PI)
			LIB.glint(p, M.cos(an) * d, y + M.sin(an) * d * 0.8 - age * 6.0, int(M.jround(1.8 * k)), C8[6] if i % 2 else C.WHITE, 0.35 * k)
		i += 1
	if gu > -6.0:
		var g: Array = to_world(M.clamp(gu, 0.0, TIP), 0.0, 0.0, y, a)
		p.glow(g[0], g[1], 10.0, C8[6], 0.45 * M.sin(q * PI))
	var tp: Array = to_world(TIP, 0.0, 0.0, y, a)
	var at: float = (ph - G1 + 0.02) * T
	if at > 0.0 and at < 0.3:
		LIB.glint(p, tp[0], tp[1], 4.5 * (1.0 - at / 0.3), C8[6], 0.6 * (1.0 - at / 0.3))
	i = 0
	while i < 9:
		var life: float = 0.32 + RNG.rand(i, o.seed, 4) * 0.3
		var age: float = at - RNG.rand(i, o.seed, 5) * 0.05
		if age >= 0.0 and age <= life:
			var sp: float = 25.0 + RNG.rand(i, o.seed, 1) * 45.0
			var an: float = a + (RNG.rand(i, o.seed, 2) - 0.5) * 2.2
			var vx: float = M.cos(an) * sp
			var vy: float = M.sin(an) * sp - 25.0
			var xy: Array = FLY.fly(tp[0], tp[1], vx, vy, age, 380.0, 2.5)
			var vv: Array = FLY.flyV(vx, vy, age, 380.0, 2.5)
			if xy[1] <= -0.5:
				var s: float = sqrt(vv[0] * vv[0] + vv[1] * vv[1])
				if s == 0.0:
					s = 1.0
				var L2: float = minf(4.0, 1.0 + s * 0.03)
				var k: float = 1.0 - age / life
				p.line(xy[0] - (vv[0] / s) * L2, xy[1] - (vv[1] / s) * L2, xy[0], xy[1], func(u: float, _v: float) -> int:
					return C.WHITE if u > 0.6 else C8[5], k * 1.6)
				p.glow(xy[0], xy[1], 3.0, C8[5], 0.4 * k)
		i += 1
