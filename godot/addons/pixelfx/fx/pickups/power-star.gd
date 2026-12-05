const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")

const META := {
	name = "Power star",
	desc = "A fat bevelled star rocks side to side and swells on each beat, rays of light turning slowly behind it, sparks spinning off its points.",
	tags = ["pickup", "star", "power-up", "invincible", "bonus", "loop"],
	size = Vector2i(88, 84),
	origin = Vector2i(44, 76),
	duration = 1.6,
	loop = true,
	fps = 30,
	bg = "ground",
	options = { palette = ["#2a1604", "#5e3208", "#a05c0c", "#e09414", "#ffc626", "#ffe866", "#fff8c4", "#ffffff"], seed = 9 },
}

static var L = LIB.Layer.new(44, 44)
static var INK: int = C.hex("#1a0e04")
const HOVER := 25.0
const RO := 11.5
const RI := 5.2
const BEATS := [0.25, 0.75]
const RAYS := 10
static var LA := M.atan2(-0.8, -0.6)

static func swell(ph: float) -> float:
	var s := 0.0
	for b in BEATS:
		var u: float = LIB.wrap(ph - b, 1.0)
		s += M.exp(-u * 14.0) * (1.0 if 1.0 - u * 2.5 > 0.0 else 0.0)
	return s

static func star(p, C8: Array, cx: float, cy: float, rot: float, sc: float) -> void:
	L.begin(floorf(cx) - 21.0, floorf(cy) - 21.0)
	var nat = LIB.PX.native()
	if nat != null:
		nat.pickups_power_star_body(L.f.color, LIB._pi32(C8), PackedInt32Array([int(L.f.w), int(L.f.h), int(L.f.ox), int(L.f.oy)]), PackedFloat64Array([cx, cy, rot, sc]))
		L.outline(INK).draw(p)
		return
	L.fill(floorf(cx) - 21.0, floorf(cy) - 21.0, floorf(cx) + 20.0, floorf(cy) + 20.0, func(px: float, py: float) -> int:
		var dx: float = (px - cx) / sc
		var dy: float = (py - cy) / sc
		var r: float = sqrt(dx * dx + dy * dy)
		if r > RO + 0.5:
			return 0
		var a: float = M.atan2(dy, dx) - rot + PI / 2.0
		a = LIB.wrap(a, M.TAU)
		var k: int = int(floor(a / (PI / 5.0)))
		var half: int = k % 2
		var tip: float = (floori(k / 2.0) + half) * ((2.0 * PI) / 5.0)
		var tA: float = tip - PI / 2.0 + rot
		var iA: float = tA + (-1.0 if half else 1.0) * (PI / 5.0)
		var tx: float = M.cos(tA) * RO
		var ty: float = M.sin(tA) * RO
		var ix: float = M.cos(iA) * RI
		var iy: float = M.sin(iA) * RI
		var ex: float = ix - tx
		var ey: float = iy - ty
		var side: float = (dx - tx) * ey - (dy - ty) * ex
		var cside: float = -tx * ey + ty * ex
		if side * cside < 0.0:
			return 0
		var n: float = tA + (-1.0 if half else 1.0) * (PI / 2.0)
		var l: float = M.cos(n - LA)
		var ridge: bool = absf(M.sin(M.atan2(dy, dx) - tA)) * r < 0.6
		if r < 1.2:
			return C.WHITE
		var to_light: float = M.cos(tA - LA)
		if ridge:
			return C.WHITE if to_light > 0.3 else (C8[6] if to_light > -0.4 else C8[5])
		return C8[6] if l > 0.6 else (C8[5] if l > 0.15 else (C8[4] if l > -0.35 else (C8[3] if l > -0.75 else C8[2])))
	)
	L.outline(INK).draw(p)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var y: float = -HOVER - 1.5 * M.sin(ph * M.TAU * 2.0)
	var sw: float = swell(ph)
	LIB.blobShadow(p, 0.0, 9.0 + 2.0 * sw, 0.7)
	var spin: float = ph * ((M.TAU / RAYS) * 2.0)
	var done_rays := false
	if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.pickups_power_star_rays(p.L, p.frame.light_x0, p.frame.light_x1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade * p.lightK, y, sw, spin, RAYS, int(C8[5]), int(C8[6]))
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			done_rays = true
	var i := 0
	while i < RAYS:
		var a: float = spin + (i * M.TAU) / RAYS
		var ln: float = (22.0 if i % 2 else 34.0) * (1.0 + 0.18 * sw)
		var ca := M.cos(a)
		var sa := M.sin(a)
		var w: float = 0.06 if i % 2 else 0.09
		if not done_rays:
			p.shade(-ln - 2.0, y - ln - 2.0, ln + 2.0, y + ln + 2.0, func(x: float, yy: float, out) -> void:
				var rx: float = x
				var ry: float = yy - y
				var d: float = rx * ca + ry * sa
				if d < 8.0 or d > ln:
					return
				var q: float = absf(rx * sa - ry * ca)
				var hw: float = 0.5 + d * w
				if q > hw + 1.5:
					return
				out.l = C8[6] if q < hw * 0.5 else C8[5]
				out.k = (0.32 + 0.22 * sw) * (1.0 if q < hw else 1.0 - (q - hw) / 1.5) * M.pow(1.0 - d / ln, 1.2) * minf(1.0, (d - 8.0) / 4.0))
		if i % 2 == 0:
			var d0: float = RO + 3.0
			var d1: float = minf(ln * 0.88, (-2.0 - y) / sa if sa > 0.05 else INF)
			if d1 > d0:
				p.line(ca * d0, y + sa * d0, ca * d1, y + sa * d1, func(u: float, _v: float) -> int:
					return C8[6] if u < 0.35 else C8[5], func(u: float, _v: float) -> float:
					return (1.0 if u < 0.5 else 1.6 - u * 1.4) * (0.75 + 0.35 * sw))
		i += 1

static func draw(p, t: float, o: Dictionary) -> void:
	var C8: Array = LIB.fit(o.palette, 8)
	var ph: float = t / META.duration
	var y: float = -HOVER - 1.5 * M.sin(ph * M.TAU * 2.0)
	var sw: float = swell(ph)
	var rot: float = 0.22 * M.sin(ph * M.TAU)
	var sc: float = 1.0 + 0.13 * sw
	p.glow_ring(0.0, y, RO * sc + 3.0, 13.0, C8[4], 0.32 + 0.25 * sw)
	p.glow(0.0, y, 6.0, C8[6], 0.12 + 0.2 * sw)
	star(p, C8, 0.0, y, rot, sc)
	for b in BEATS:
		var age: float = LIB.wrap(ph - b, 1.0) * META.duration
		if age > 0.45:
			continue
		var i := 0
		while i < 5:
			var a: float = rot + (i * M.TAU) / 5.0 - PI / 2.0
			var sp: float = 70.0 + RNG.rand(i, b * 10.0, 3) * 30.0
			var tan: float = 35.0
			var vx: float = M.cos(a) * sp - M.sin(a) * tan
			var vy: float = M.sin(a) * sp + M.cos(a) * tan
			var xy: Array = FLY.fly(M.cos(a) * RO * sc, y + M.sin(a) * RO * sc, vx, vy, age, 60.0, 4.0)
			var k: float = 1.0 - age / 0.45
			LIB.glint(p, xy[0], xy[1], int(M.jround(2.0 * k)), C.WHITE if k > 0.5 else C8[6], 0.45 * k)
			i += 1
	var f: int = int(floor(ph * 24.0))
	var i := 0
	while i < 18:
		if RNG.rand(f + i * 3, i, o.seed) <= 0.32:
			var a: float = RNG.rand(i, 1, o.seed) * M.TAU
			var d: float = 13.0 + RNG.rand(i, 2, o.seed) * 20.0
			var sy: float = y + M.sin(a) * d * 0.85
			if sy < -2.0:
				p.px(M.cos(a) * d, sy, C.WHITE if RNG.rand(f, i, 5) < 0.5 else C8[6])
		i += 1
	i = 0
	while i < 4:
		var life := 0.3
		var age: float = LIB.wrap(t - ((i + 0.3) / 4.0) * META.duration, META.duration)
		if age <= life:
			var a: float = RNG.rand(i, 7, o.seed) * M.TAU
			var d: float = 15.0 + RNG.rand(i, 8, o.seed) * 12.0
			var k: float = M.sin((age / life) * PI)
			LIB.glint(p, M.cos(a) * d, y + M.sin(a) * d * 0.85, int(M.jround(2.5 * k)), C8[6] if i % 2 else C.WHITE, 0.4 * k)
		i += 1
	var g: float = fmod(ph + 0.1, 0.5) / 0.5
	if g < 0.14:
		LIB.glint(p, -2.0 + rot * 4.0, y - 6.0, 3.0 * M.sin((g / 0.14) * PI), C.WHITE, 0.5)
