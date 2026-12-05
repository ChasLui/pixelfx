extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Necro skulls",
	desc = "Spectral skulls circle a cold green flame on a tilted orbit, passing behind and before it, eyes lit, trailing curls of ghost smoke.",
	tags = ["shadow", "necromancy", "skull", "orbit", "ghost", "spectral", "magic", "loop"],
	size = Vector2i(136, 116),
	origin = Vector2i(68, 108),
	duration = 3.0,
	loop = true,
	fps = 30.0,
	bg = "ground",
	options = {
		palette = ["#040e10", "#0a2228", "#0f3d44", "#16615f", "#23907f", "#45c4a0", "#9af0c8", "#e8fff4"],
		bone = ["#0c1a1c", "#2c4a4a", "#5c847c", "#a6cdb8", "#e4fff0"],
		seed = 6,
	},
}

const CY := -52.0
const FB := -32.0
const FH := 34.0
const ORBIT_X := 42.0
const ORBIT_Y := 11.0
const TILT := -0.12
const D := 3.0
const N := 5

const SKULL := [
	"...kkkkk...",
	".kkhhhllkk.",
	"khhhhlllmmk",
	"khhllllllmk",
	"kleeeleeemk",
	"kleeeleeedk",
	"kmleelleedk",
	".kmllnllmk.",
	".kmmlnlmdk.",
	"..kmmmmmk..",
	"..ktgtgtk..",
	"...kkkkk...",
]

static func skull_at(i: int, t: float) -> Dictionary:
	var a: float = (M.TAU * t) / D + (i * M.TAU) / N
	var ex: float = M.cos(a) * ORBIT_X
	var ey: float = M.sin(a) * ORBIT_Y
	var bob: float = M.sin((M.TAU * 2.0 * t) / D + i * 1.7) * 2.0
	return { x = ex * M.cos(TILT) - ey * M.sin(TILT), y = CY + ex * M.sin(TILT) + ey * M.cos(TILT) + bob, z = M.sin(a), a = a }

static func tail(p, pal: Array, i: int, t: float) -> void:
	for k in range(8, 0, -1):
		var tt: float = t - k * 0.05
		var s: Dictionary = skull_at(i, tt)
		var age: float = k / 8.0
		var r: float = 2.0 + age * 3.6
		var a: float = (1.0 - age) * 0.5 * (0.6 + 0.4 * (s.z + 1.0) / 2.0)
		p.disc(s.x, s.y - age * 7.0 + 2.0, r, pal[5] if age < 0.4 else (pal[4] if age < 0.7 else pal[3]), a)

static func draw_skull(p, pal: Array, K: Array, s: Dictionary, t: float, i: int) -> void:
	var front: bool = s.z >= 0.0
	var depth: float = 0.55 + 0.45 * (s.z + 1.0) / 2.0
	var PAL := {}
	if front:
		PAL = { k = K[0], d = K[1], m = K[2], l = K[3], h = K[4], e = pal[0], n = pal[0], t = K[3], g = K[0] }
	else:
		PAL = { k = K[0], d = K[0], m = K[1], l = K[2], h = K[3], e = pal[0], n = pal[0], t = K[2], g = K[0] }
	var x0: int = int(M.jround(s.x)) - 5
	var y0: int = int(M.jround(s.y)) - 6
	p.sprite(SKULL, PAL, x0, y0)
	var k: float = (0.5 + 0.5 * M.sin((M.TAU * 3.0 * t) / D + i * 2.1)) * 0.5 + 0.5
	for ex in [3, 7]:
		p.px(x0 + ex + 0.5, y0 + 5.5, (C.WHITE if k > 0.75 else pal[7]) if front else pal[6])
		if front:
			p.px(x0 + ex + 0.5, y0 + 4.5, pal[5])
		p.glow(x0 + ex + 1, y0 + 6, 6, pal[5], 0.45 * depth * k)
	p.glow(s.x, s.y, 11, pal[4], 0.18 * depth)

static func flame(p, pal: Array, t: float) -> void:
	var W := 10.0
	var scroll: float = t / D
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.khss_shadow_necro_flame(p.C, p.L, p._lx0, p._lx1, PackedInt32Array(pal), PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, scroll, FB, FH, W]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			used_nat = true
	if not used_nat:
		p.shade(-W - 4.0, FB - FH - 4.0, W + 4.0, FB + 2.0, func(x: float, y: float, out) -> void:
			var u: float = (FB - y) / FH
			if u < -0.04 or u >= 1.0:
				return
			var n1: float = M.tile_noise(x * 0.3, y * 0.2 + scroll * 8.0, 0, 8, 3)
			var n2: float = M.tile_noise(x * 0.6, y * 0.45 + scroll * 16.0, 0, 16, 5)
			var prof: float = (0.35 + 0.65 * sqrt(maxf(0.0, u) / 0.22)) if u < 0.22 else M.pow(1.0 - (u - 0.22) / 0.78, 0.85)
			var w: float = W * prof * (1.0 + 0.3 * n1) + n2 * 2.2 * u
			var sway: float = n1 * 3.0 * u * u
			var d: float = absf(x - sway) / maxf(0.6, w)
			if d > 1.0:
				return
			var heat: float = M.pow(1.0 - d, 0.7) * M.pow(maxf(0.0, 1.0 - u), 0.55) + n2 * 0.12
			if ((int(floor(x)) + int(floor(y))) & 1) == 0:
				out.k = 0.16 * heat
			out.c = C.WHITE if heat > 0.82 else (pal[7] if heat > 0.66 else (pal[6] if heat > 0.46 else (pal[5] if heat > 0.27 else (pal[4] if heat > 0.12 else pal[3])))))
	p.glow(0, FB - FH * 0.35, 40, pal[5], 0.45)
	p.glow(0, FB - 5.0, 12, pal[7], 0.25)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var K := C.fit(o.bone, 5)
	p.glow(0, -1, 40, C8[4], 0.2)
	var order := []
	for i in N:
		var s: Dictionary = skull_at(i, t)
		if s.z < 0.0:
			order.append([i, s])
	order.sort_custom(func(a, b) -> bool: return a[1].z < b[1].z)
	for e in order:
		tail(p, C8, e[0], t)
	for e in order:
		draw_skull(p, C8, K, e[1], t, e[0])

static func draw(p, t: float, o: Dictionary) -> void:
	var C8 := C.fit(o.palette, 8)
	var K := C.fit(o.bone, 5)
	var S = o.seed
	FLY.cycle(t, D, 18, S, func(r) -> float: return r.range(0.8, 1.4), func(age: float, L: float, r, _i: int) -> void:
		var x0: float = r.range(-6, 6)
		var u: float = age / L
		var x: float = x0 + M.sin(u * 5.0 + r.range(0, 6)) * 3.0 * u
		var y: float = FB - 6.0 - u * r.range(36, 56)
		p.dot(x, y, C8[7] if u < 0.5 else C8[6], 1.0 if u < 0.7 else (1.0 - u) * 3.3)
		p.glow(x, y, 3, C8[6], 0.3 * (1.0 - u)))
	flame(p, C8, t)
	var order := []
	for i in N:
		var s: Dictionary = skull_at(i, t)
		if s.z >= 0.0:
			order.append([i, s])
	order.sort_custom(func(a, b) -> bool: return a[1].z < b[1].z)
	for e in order:
		tail(p, C8, e[0], t)
	for e in order:
		draw_skull(p, C8, K, e[1], t, e[0])
	LIB.halo(p, 0, CY, 0, 46, C8[4], 0.12)
