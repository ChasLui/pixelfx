const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/critters/_lib.gd")

const META := {
	name = "Wisp",
	desc = "A will-o'-the-wisp loops a figure-eight over the floor: a little soul-flame with a face, its flame tail licking up and streaming behind, shedding puffs and sparks.",
	tags = ["critter", "wisp", "spirit", "flame", "magic", "flying", "loop"],
	size = Vector2i(128, 104),
	origin = Vector2i(64, 96),
	duration = 3.2,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#0a1f2e", "#0f3d52", "#14707e", "#1fa8a8", "#4fe0c8", "#a8fff0", "#ffffff"], hover = 36, seed = 1 },
}

const D := 3.2
const TAILS := [[-3.5, 13.0, 2.5, 3.0], [3.5, 14.0, 2.5, 7.0], [0.0, 20.0, 3.2, 11.0]]

static var SWARM = null

static func at(t: float, hover: float) -> Dictionary:
	var a: float = (t / D) * M.TAU
	return { x = 34.0 * M.sin(a), y = -hover - 10.0 * M.sin(2.0 * a), vx = ((34.0 * M.TAU) / D) * M.cos(a), vy = ((-20.0 * M.TAU) / D) * M.cos(2.0 * a) }

static func draw(p, time: float, o: Dictionary) -> void:
	if SWARM == null:
		SWARM = LIB.Swarm.new()
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var S := at(t, o.hover)
	var heat := [PAL[6], PAL[6], PAL[5], PAL[5], PAL[4], PAL[4], PAL[3], PAL[3], PAL[3]]
	var lean: float = M.clamp(-S.vx / 80.0, -0.9, 0.9)
	var stretch: float = M.clamp(S.vy / 120.0, -0.3, 0.4)
	var X: float = S.x
	var Y: float = S.y
	FLY.cycle(t, D, 30, o.seed * 7 + 1, func(r) -> float: return r.range(0.3, 0.6), func(age: float, L: float, r, _i: int) -> void:
		var S0 := at(LIB.js_wrap(t - age, D), o.hover)
		var xy: Array = FLY.fly(S0.x + r.range(-3.0, 3.0), S0.y - r.range(0.0, 4.0), r.range(-8.0, 8.0), -r.range(6.0, 16.0), age, -40.0, 2.5)
		LIB.fire_puff(p, xy[0], xy[1], 1.0 - age / L, r.range(1.2, 2.6), r.next() * 100.0, heat))
	for li in 4:
		for tail in TAILS:
			var hh: float = (tail[1] + 0.25 * tail[1] * LIB.lnoise(t, D, 9.0, tail[3], 5.0)) * (1.0 + stretch)
			LIB.tongue(p, X + tail[0], Y - 2.0, hh, tail[2], LIB.lnoise(t, D, 6.0, tail[3], 40.0) * 1.5 + lean * hh * 0.9, t, D, tail[3], heat, li)
	var R := 7.5
	p.shade(X - R - 2.0, Y - R - 2.0, X + R + 2.0, Y + R + 2.0, func(x: float, y: float, _out):
		var dx: float = x - X
		var dy: float = y - Y
		var ang: float = M.atan2(dy, dx)
		var rr: float = R + 0.7 * LIB.lnoise(t, D, 16.0, ang * 1.6 + 10.0, 3.0) + (-0.6 if dy > 0.0 else 0.0)
		var d: float = sqrt(dx * dx + dy * dy) / rr
		if d > 1.0:
			return 0
		return PAL[6] if d < 0.42 else (PAL[5] if d < 0.68 else (PAL[4] if d < 0.88 else PAL[3])))
	var look := int(M.jround(M.clamp(S.vx / 60.0, -1.0, 1.0)))
	var tt: float = LIB.js_wrap(t, D)
	var blink: bool = tt > 2.2 and tt < 2.28
	for s in [-1.0, 1.0]:
		var ex: float = M.jround(X) + s * 2.0 - (0.0 if s > 0.0 else 1.0) + look
		var ey: float = M.jround(Y) - 1.0
		if blink:
			p.px(ex, ey + 1.0, PAL[1])
			p.px(ex + 1.0, ey + 1.0, PAL[1])
		else:
			for k in 3:
				p.px(ex, ey + k, PAL[1])
				p.px(ex + 1.0, ey + k, PAL[1])
			p.px(ex + (1.0 if look > 0 else 0.0), ey, PAL[6])
	p.px(M.jround(X) + look, M.jround(Y) + 3.0, PAL[2])
	p.px(M.jround(X) - 1.0 + look, M.jround(Y) + 3.0, PAL[2])
	var sw = SWARM.begin(t)
	sw.ps.sparks = [PAL[6], PAL[5], PAL[4], PAL[3]]
	FLY.cycle(t, D, 26, o.seed * 7 + 2, func(r) -> float: return r.range(0.8, 1.6), func(age: float, L: float, r, _i: int) -> void:
		var S0 := at(LIB.js_wrap(t - age, D), o.hover)
		var s: float = r.next() * 100.0
		var xy: Array = FLY.fly(S0.x + r.range(-5.0, 5.0), S0.y - r.range(4.0, 12.0), r.range(-20.0, 20.0), -r.range(20.0, 45.0), age, -15.0, 1.6)
		sw.add(SIM.P.EMBER, xy[0] + M.sin(age * 2.3 + s) * 3.0 * minf(1.0, age), xy[1], 0.0, 0.0, age, L, PAL[4], 2.0 if r.chance(0.3) else 1.0, 0, s))
	sw.draw(p)
	var fl: float = 0.85 + 0.15 * LIB.lnoise(t, D, 22.0, 0.0, 9.0)
	p.glow(X + lean * 3.0, Y - 6.0, 46.0 * fl, PAL[4], 0.38)
	p.glow(X, Y - 1.0, 13.0, PAL[5], 0.35 * fl)

static func draw_back(p, time: float, o: Dictionary) -> void:
	var t: float = LIB.shift(time, D, o.seed)
	var PAL: Array = C.fit(o.palette, 7)
	var S := at(t, o.hover)
	var near: float = M.clamp(1.0 - (-S.y - 24.0) / 30.0)
	LIB.shadow(p, S.x, 0.0, 7.0, 1.2, PAL[0], 0.4)
	var x := -24
	while x <= 24:
		p.glow(S.x + x, -1.0, 16.0, PAL[4], (0.08 + 0.1 * near) * (1.0 - absf(x) / 32.0))
		x += 6
