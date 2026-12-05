extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Leaf storm",
	desc = "Leaves tumble up a rising spiral round the character, passing behind and in front, turning and flipping, wrapped in bright bands of wind; litter swirls at their feet.",
	tags = ["nature", "wind", "leaves", "buff", "aura", "actor", "loop"],
	size = Vector2i(112, 104),
	origin = Vector2i(56, 92),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#1a2420", "#2e4038", "#4a6656", "#7a9a84", "#b4d0b8", "#eef8e8"],
		leaves = ["#123818", "#2f7a2a", "#6cb83a", "#c8f070", "#4a2a08", "#a8701c", "#e8b42e", "#fff09a", "#3a1010", "#9a2e1c", "#e0642a", "#ffb070"],
		seed = 5,
	},
}

const ACT := {
	poses = [
		[0, { turn = 1.1, crouch = 0, fx = -13, fy = -37, bx = 13, by = -37, ffx = -3, fbx = 4 }],
		[0.6, { turn = 1.1, crouch = 0, fx = -13, fy = -40, bx = 13, by = -33, ffx = -3, fbx = 4, lean = 2 }],
		[1.2, { turn = 1.1, crouch = -1, fx = -13, fy = -37, bx = 13, by = -37, ffx = -3, fbx = 4 }],
		[1.8, { turn = 1.1, crouch = 0, fx = -13, fy = -33, bx = 13, by = -40, ffx = -3, fbx = 4, lean = -2 }],
		[2.4, { turn = 1.1, crouch = 0, fx = -13, fy = -37, bx = 13, by = -37, ffx = -3, fbx = 4 }],
	],
}

const SY := 0.3
const TOP := 64.0

static func ring_r(y: float) -> float:
	return 15.0 + 9.0 * MATH.clamp(-y / TOP)

static func leaves(p, L: Array, t: float, seed, back: bool) -> void:
	FLY.cycle(t, META.duration, 28, seed, func(g: RNG.Rng) -> float: return g.range(1.5, 2.3), func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var k := age / life
		var turns: float = R.range(1.4, 2.2)
		var th := R.range(0, MATH.TAU) + turns * MATH.TAU * k
		var sn := MATH.sin(th)
		if (sn > 0.0) == back:
			return
		var y := -MATH.lerp(1.0, TOP, MATH.pow(k, 0.9)) - R.range(0, 6)
		var fling := MATH.smooth(0.75, 1, k)
		var rr := ring_r(y) * R.range(0.85, 1.15) + fling * 22.0
		var x := MATH.cos(th) * rr
		var yy := y + sn * rr * SY
		var a := minf(1.0, k * 7.0) * (1.0 - MATH.smooth(0.85, 1, k))
		var spin: float = R.range(-9, 9) * age + th
		var fl: float = age * R.range(5, 11)
		var o: int = R.int_r(0, 2) * 4
		var pal: Array
		if back:
			pal = [L[o], L[o], L[o + 1], L[o + 2]]
		else:
			pal = [L[o], L[o + 1], L[o + 2], L[o + 3]]
		LIB.draw_leaf(p, x, yy, R.range(6.5, 9), R.range(2.4, 3.3), spin, fl, pal, a)
		if not back and absf(MATH.cos(fl)) > 0.97:
			p.px(x, yy, COLOR.WHITE)
			p.glow(x, yy, 5, L[o + 3], 0.35 * a))

static func wind(p, C: Array, t: float, seed, back: bool) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			var sp: int = nat.nature_leaf_storm_wind(p.C, p.L, p._lx0, p._lx1, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if back else 0, int(seed), 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, META.duration, SY, TOP]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	for j in 16:
		var R = RNG.rng(seed, j)
		var y0: float = -R.range(4, TOP - 4)
		var r: float = ring_r(y0) * R.range(1.0, 1.25)
		var K: int = R.int_r(2, 3)
		var span: float = R.range(1.1, 2.4)
		var head: float = R.range(0, MATH.TAU) + (MATH.TAU * K * t) / META.duration
		var rise: float = R.range(-0.18, 0.18)
		var s := 0.0
		while s <= span:
			var th := head - s
			var sn := MATH.sin(th)
			if (sn > 0.0) == back:
				s += 0.45 / r
				continue
			var k := s / span
			var x := MATH.cos(th) * r
			var y := y0 + sn * r * SY + (th - head) * rise * 4.0
			var c: int
			if back:
				c = C[3] if k < 0.3 else C[2]
			elif k < 0.06 and R.next() < 2.0:
				c = COLOR.WHITE
			elif k < 0.15:
				c = C[5]
			elif k < 0.4:
				c = C[4]
			else:
				c = C[3]
			if k < 0.45:
				p.dot(x, y, c)
			else:
				p.blend(x, y, c, 1.6 * (1.0 - k))
			s += 0.45 / r
		if not back and MATH.sin(head) > 0.0:
			p.glow(MATH.cos(head) * r, y0 + MATH.sin(head) * r * SY, 5, C[4], 0.25)

static func swirl(p, C: Array, L: Array, t: float, seed, back: bool) -> void:
	FLY.cycle(t, META.duration, 14, seed, func(g: RNG.Rng) -> float: return g.range(0.6, 1.1), func(age: float, life: float, R: RNG.Rng, _i: int) -> void:
		var k := age / life
		var th := R.range(0, MATH.TAU) + R.range(6, 9) * age
		var sn := MATH.sin(th)
		if (sn > 0.0) == back:
			return
		var rr := R.range(10, 22) + k * 8.0
		var x := MATH.cos(th) * rr
		var y := -1.0 - k * R.range(2, 8) + sn * rr * 0.25
		var s := R.range(2, 3.5) * (0.6 + k)
		p.disc(x, y, s, C[2] if back else C[3], (1.0 - k) * minf(1.0, k * 6.0) * 0.3))
	for j in 6:
		var R = RNG.rng(seed + 9, j)
		var rr: float = R.range(12, 24)
		var th0: float = R.range(0, MATH.TAU) + (MATH.TAU * 3.0 * t) / META.duration
		var span: float = R.range(0.5, 1)
		var s := 0.0
		while s < span:
			var th := th0 - s
			if (MATH.sin(th) > 0.0) == back:
				s += 0.6 / rr
				continue
			p.dot(MATH.cos(th) * rr, 0.5 + rr * 0.2 * MATH.sin(th), C[3] if s < span * 0.4 else C[2], 1.0 - s / span)
			s += 0.6 / rr

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 6)
	var L = COLOR.fit(o.leaves, 12)
	p.glow(0, -30, 46, C[4], 0.12)
	p.glow(0, -2, 26, L[2], 0.12)
	swirl(p, C, L, t, o.seed * 3 + 1, true)
	wind(p, C, t, o.seed * 5 + 2, true)
	leaves(p, L, t, o.seed * 7 + 3, true)

static func draw(p, t: float, o: Dictionary) -> void:
	var C = COLOR.fit(o.palette, 6)
	var L = COLOR.fit(o.leaves, 12)
	swirl(p, C, L, t, o.seed * 3 + 1, false)
	wind(p, C, t, o.seed * 5 + 2, false)
	leaves(p, L, t, o.seed * 7 + 3, false)
