const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Jetpack",
	desc = "Twin thrusters fire straight down: white-hot cores with shock diamonds inside ragged flames, puffs that cool into smoke billowing below, lit by the fire.",
	tags = ["scifi", "jetpack", "thrust", "rocket", "fire", "smoke", "flight", "loop"],
	size = Vector2i(96, 116),
	origin = Vector2i(48, 30),
	duration = 2.0,
	loop = true,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#2a0e12", "#5c1818", "#a02818", "#e0501a", "#ff8a2a", "#ffc23d", "#fff3a6", "#ffffff"],
		metal = ["#0e0d14", "#1e1c27", "#312e3e", "#4b4759", "#6f6a82", "#9d98b0"],
		length = 26,
		seed = 30,
	},
}

const D := 2.0
const GAP := 8
const FR := 30

static var _cache := {}

static func ghosts(o: Dictionary, F: Array):
	var key := "%s:%s:%s" % [o.seed, str(o.palette), o.length]
	if _cache.has(key):
		return _cache[key]
	var rn = RNG.Rng.new(o.seed)
	var L: float = o.length
	var gh = LIB.Ghosts.new(D, { sparks = [C.WHITE, F[6], F[5], F[4]], box = [-46, -28, 46, 84] })
	for s in [-1, 1]:
		for i in 26:
			gh.add(rn.range(0, D), SIM.P.FIRE, s * GAP + rn.range(-1.5, 1.5), L * rn.range(0.55, 0.85), rn.range(-10, 10), rn.range(70, 130), rn.range(0.22, 0.4), 0, rn.range(2.2, 3.4), SIM.PF.SMOKES | (SIM.PF.BIG if rn.chance(0.5) else 0))
		for i in 10:
			gh.add(rn.range(0, D), SIM.P.SMOKE, s * GAP + rn.range(-3, 3), L + rn.range(2, 8), s * rn.range(0, 14), rn.range(40, 80), rn.range(1.1, 1.6), 0, rn.range(3, 5), SIM.PF.BIG)
		for i in 10:
			gh.add(rn.range(0, D), SIM.P.SPARK, s * GAP + rn.range(-1, 1), L * rn.range(0.3, 0.7), s * rn.range(-40, 60), rn.range(80, 200), rn.range(0.2, 0.45))
		for i in 5:
			gh.add(rn.range(0, D), SIM.P.EMBER, s * GAP + rn.range(-2, 2), L * rn.range(0.6, 1), s * rn.range(10, 40), rn.range(20, 60), rn.range(0.6, 1.1), F[4], rn.range(0.8, 1.6))
	_cache[key] = gh
	return gh

static func pack(p, H: Array, F: Array, dy: float) -> void:
	for s in [-1, 1]:
		var cx: float = s * GAP
		p.shade(cx - 5, -24 + dy, cx + 5, -3 + dy, func(x: float, y: float, out) -> void:
			var u: float = (x - cx) / 4.5
			var top: float = -19.0 + dy
			var v: float = (y - top) / 4.5 if y < top else 0.0
			if u * u + v * v > 1.0:
				return
			var l := -u * 0.8 - v * 0.6
			out.c = H[0] if u * u + v * v > 0.78 else (H[1] if absf(y - (-12.0 + dy)) < 0.6 else (H[5] if l > 0.55 else (H[4] if l > 0.15 else (H[3] if l > -0.35 else H[2]))))
		)
		for y in range(-3, 1):
			var w: float = 2.0 + (y + 3) * 0.7
			for x in range(int(floor(cx - w)), int(ceil(cx + w)) + 1):
				var inner: bool = absf(x + 0.5 - cx) < w - 1.2 and y >= -1
				p.px(x, y + dy, (F[6] if y == 0 else F[4]) if inner else (H[0] if absf(x + 0.5 - cx) > w - 0.6 else (H[3] if x < cx else H[1])))
	for y in range(-20, -5):
		p.px(-1, y + dy, H[1])
		p.px(0, y + dy, H[2])
		p.px(1, y + dy, H[0])
	p.px(0, -16 + dy, F[5])

static func draw(p, t: float, o: Dictionary) -> void:
	var F: Array = C.fit(o.palette, 8)
	var H: Array = C.fit(o.metal, 6)
	var ph: float = t / D
	var f := int(floor(t * FR)) % int(M.jround(D * FR))
	var S = o.seed
	var dy: float = M.jround(M.sin(M.TAU * 12.0 * ph) * 0.6)
	var gh = ghosts(o, F).at(t)
	gh.draw(p, "back")
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0 and p._get_nat() != null:
		var sp: int = p._get_nat().khss_scifi_jetpack(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(F), PackedInt32Array(H), PackedInt32Array([p.w, p.h, p.ox, p.oy, f, int(S)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ph, dy, float(o.length), float(GAP)]))
		if sp >= 0:
			var ly0 := sp & 0xFFFF
			var ly1 := sp >> 16
			if ly0 < p.frame.light_y0:
				p.frame.light_y0 = ly0
			if ly1 > p.frame.light_y1:
				p.frame.light_y1 = ly1
			p.frame.has_light = true
	else:
		for s in [-1, 1]:
			var cx: float = s * GAP + (s * 0.5 if RNG.rand(S, f, s) < 0.15 else 0.0)
			var L: float = o.length * (0.92 + 0.08 * M.sin(M.TAU * 7.0 * ph + s) + 0.06 * (RNG.rand(S, f, s, 1) - 0.5))
			p.shade(cx - 7, dy, cx + 7, dy + L + 4, func(x: float, y: float, out) -> void:
				var v: float = (y - dy) / L
				var w: float = M.lerp(3.4, 0.6, v) + 1.4 * M.sin(v * PI) * (1.0 if v < 1.0 else 0.0)
				var n: float = M.tile_fbm((x - cx) / 3.0 + s * 5.0, (y - dy) / 4.0 - ph * 20.0, 0.0, 10.0, S + (9 if s > 0 else 0), 2)
				var q: float = absf(x - cx) / w + n * 0.45
				if v > 1.15 or q > 1.2:
					return
				var heat: float = (1.0 - v) * 1.15 - q * 0.9 + n * 0.25
				if q > 0.95:
					out.c = F[3] if heat > 0.2 else F[2]
					if heat < -0.3:
						out.a = 0.5
					return
				out.c = C.WHITE if heat > 0.82 else (F[6] if heat > 0.62 else (F[5] if heat > 0.42 else (F[4] if heat > 0.22 else (F[3] if heat > 0.02 else F[2]))))
			)
			for i in 3:
				var y := int(M.jround(dy + 5.0 + i * 6.5 + M.sin(M.TAU * 4.0 * ph + i) * 0.5))
				var r := int(M.jround(2.2 - i * 0.45 + 0.4 * M.sin(M.TAU * 8.0 * ph + i * 2.0)))
				if y > dy + L * 0.75 or r < 1:
					break
				for yy in range(-r, r + 1):
					for xx in range(-r, r + 1):
						var d := absi(xx) + absi(yy)
						if d <= r:
							p.px(cx + xx, y + yy, C.WHITE if d < r else (F[6] if i == 0 else F[5]))
				p.glow(cx, y, 6, F[6], 0.35)
			p.glow(cx, dy + 2, 9, C.WHITE, 0.45)
			p.glow(cx, dy + L * 0.45, L * 0.8, F[4], 0.35)
		pack(p, H, F, dy)
	gh.draw(p, "front")
	p.glow(0, o.length + 14, 34, F[4], 0.16)
	p.glow(0, o.length * 0.4, 30, F[5], 0.18)
