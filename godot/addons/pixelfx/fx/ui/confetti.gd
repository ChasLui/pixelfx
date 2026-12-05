const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Confetti",
	desc = "Two party poppers bang one after the other: paper bits and curly streamers burst out, stall, then tumble and flutter down, flipping, and settle on the floor.",
	tags = ["ui", "celebration", "confetti", "party", "reward", "one-shot"],
	size = Vector2i(200, 140),
	origin = Vector2i(100, 126),
	duration = 3.4,
	loop = false,
	fps = 30,
	bg = "ground",
	options = { palette = ["#ff4a5a", "#ff9a2a", "#ffe03c", "#5ad84a", "#3cc8ff", "#7a6cff", "#f53cd1"], seed = 11 },
}

const POPPERS := [
	{ x = -74.0, y = -1.0, a = -PI / 2 + 0.62, t = 0.1 },
	{ x = 74.0, y = -1.0, a = -PI / 2 - 0.62, t = 0.26 },
]

const SELF = preload("res://addons/pixelfx/fx/ui/confetti.gd")

static var INK: int = C.hex("#141019")
static var POP_GREY: int = C.hex("#c8c0d8")

static func popper(p, x: float, y: float, a: float, k: float, Cp: Array, alpha: float) -> void:
	var ca := M.cos(a)
	var sa := M.sin(a)
	var bx := x - ca * k
	var by := y - sa * k
	p.shade(bx - 12, by - 12, bx + 12, by + 12, func(px: float, py: float, o) -> void:
		var dx := px - bx
		var dy := py - by
		var u := dx * ca + dy * sa
		var v := -dx * sa + dy * ca
		if u < 0 or u > 11:
			return
		var hw := 0.8 + u * 0.32
		if absf(v) > hw + 0.6:
			return
		o.a = alpha
		if absf(v) > hw - 0.4 or u > 10.2 or u < 0.8:
			o.c = SELF.INK
			return
		var stripe := fmod(floor((u + v * 0.6) / 2.2), 2.0) == 0
		if stripe:
			o.c = Cp[2] if v < 0 else C.scale(Cp[2], 0.75)
		else:
			o.c = C.WHITE if v < 0 else C.hex("#c8c0d8"))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/confetti.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	var PAL: Array
	var R
	var ps
	var lights
	var paper := []
	var ribbons := []
	var _p_f64 := PackedFloat64Array()
	var _p_i32 := PackedInt32Array()
	var fired := [false, false]
	var t := 0.0
	var end: float

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = ["#ffffff", "#fff3a6", "#ffc23d", "#ff8a2a"] })
		lights = SIM.Lights.new()
		end = SELF.META.duration - 0.05

	func kick(tt: float, pp: Dictionary) -> float:
		return 0.0 if tt < pp.t else 3 * M.exp(-(tt - pp.t) * 14)

	func fire(pp: Dictionary) -> void:
		var mx: float = pp.x + M.cos(pp.a) * 11
		var my: float = pp.y + M.sin(pp.a) * 11
		lights.add(mx, my, 34, C.WHITE, 0.6, 0.12)
		lights.add(mx, my, 50, PAL[2], 0.4, 0.4)
		for i in 6:
			ps.spawn(SIM.P.SMOKE, mx, my, M.cos(pp.a) * R.range(20, 60) + R.range(-10, 10), M.sin(pp.a) * R.range(20, 60), R.range(0.6, 1), C.hex("#5d5660"), R.range(2.5, 4))
		for i in 12:
			var an: float = pp.a + R.range(-0.5, 0.5)
			var sp: float = R.range(120, 260)
			ps.spawn(SIM.P.SPARK, mx, my, M.cos(an) * sp, M.sin(an) * sp, R.range(0.1, 0.25))
		for i in 46:
			var an: float = pp.a + R.range(-0.38, 0.38)
			var sp: float = R.range(200, 380)
			var b := { x = mx, y = my, vx = M.cos(an) * sp, vy = M.sin(an) * sp }
			b.c = R.pick(PAL)
			b.w = R.range(2, 3)
			b.h = R.range(3, 4.6)
			b.ang = R.range(0, M.TAU)
			b.spin = R.range(-14, 14)
			b.flip = R.range(0, M.TAU)
			b.fs = R.range(5, 13)
			b.ph = R.range(0, M.TAU)
			b.amp = R.range(5, 12)
			b.fw = R.range(2, 3.4)
			b.x0 = 0.0
			b.mode = 0
			b.rest = 0.0
			b.fall = R.range(26, 40)
			paper.append(b)
		for i in 4:
			var an: float = pp.a + R.range(-0.25, 0.25)
			var sp: float = R.range(220, 330)
			var pts := []
			for n in 11:
				pts.append([mx, my])
			var r := { pts = pts, vx = M.cos(an) * sp, vy = M.sin(an) * sp }
			r.c = R.pick(PAL)
			r.ph = R.range(0, M.TAU)
			r.amp = R.range(6, 12)
			r.fw = R.range(1.5, 2.4)
			r.mode = 0
			r.x0 = 0.0
			r.curl = R.range(0.7, 1.1)
			r.fall = R.range(22, 32)
			ribbons.append(r)

	func update(dt: float) -> void:
		t += dt
		for i in SELF.POPPERS.size():
			var pp: Dictionary = SELF.POPPERS[i]
			if not fired[i] and t >= pp.t:
				fired[i] = true
				fire(pp)
		for b in paper:
			if b.mode == 2:
				b.rest += dt
				continue
			b.flip += b.fs * dt
			if b.mode == 0:
				b.vx -= b.vx * 3.4 * dt
				b.vy -= b.vy * 3.4 * dt - 140 * dt
				b.x += b.vx * dt
				b.y += b.vy * dt
				b.ang += b.spin * dt
				if sqrt(b.vx * b.vx + b.vy * b.vy) < 40:
					b.mode = 1
					b.x0 = b.x - M.sin(b.ph) * b.amp
			else:
				b.ph += b.fw * dt
				b.x0 += b.vx * dt
				b.vx -= b.vx * 2 * dt
				b.x = b.x0 + M.sin(b.ph) * b.amp
				b.y += b.fall * (0.4 + 0.9 * absf(M.cos(b.ph))) * dt
				b.ang = M.cos(b.ph) * 0.9
				if b.y >= -1:
					b.y = -0.5
					b.mode = 2
					b.ang = R.range(-0.3, 0.3)
					b.flip = 0
		for r in ribbons:
			var h: Array = r.pts[0]
			if r.mode == 0:
				r.vx -= r.vx * 3 * dt
				r.vy -= r.vy * 3 * dt - 120 * dt
				h[0] += r.vx * dt
				h[1] += r.vy * dt
				if sqrt(r.vx * r.vx + r.vy * r.vy) < 35:
					r.mode = 1
					r.x0 = h[0] - M.sin(r.ph) * r.amp
			elif h[1] < -1:
				r.ph += r.fw * dt
				r.x0 += r.vx * dt
				r.vx -= r.vx * 2 * dt
				h[0] = r.x0 + M.sin(r.ph) * r.amp
				h[1] += r.fall * (0.5 + 0.7 * absf(M.cos(r.ph))) * dt
			for i in range(1, r.pts.size()):
				var a: Array = r.pts[i - 1]
				var b: Array = r.pts[i]
				b[1] = minf(-0.5, b[1] + 20 * dt)
				var dx: float = b[0] - a[0]
				var dy: float = b[1] - a[1]
				var d := sqrt(dx * dx + dy * dy)
				if d == 0:
					d = 1
				if d > 2.6:
					b[0] = a[0] + (dx / d) * 2.6
					b[1] = a[1] + (dy / d) * 2.6
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var fade: float = 1 - M.seg(t, end - 0.45, end - 0.05)
		var pop_a: float = 1 - M.seg(t, 2.5, 2.9)
		var nat_cf = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
		if nat_cf != null:
			var p0: Dictionary = SELF.POPPERS[0]
			var p1: Dictionary = SELF.POPPERS[1]
			var k0 := kick(t, p0)
			var k1 := kick(t, p1)
			if _p_f64.size() < 1:
				_p_f64.resize(1)
			if _p_i32.size() < 1:
				_p_i32.resize(1)
			nat_cf.ui_confetti_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _p_f64, _p_i32, PackedInt32Array([0, p.w, p.h, p.ox, p.oy, C.WHITE, SELF.INK, int(PAL[2]), SELF.POP_GREY]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, fade, p0.x, p0.y, p0.a, k0, p1.x, p1.y, p1.a, k1, pop_a]))
			for pp in SELF.POPPERS:
				var ft: float = t - pp.t
				if ft > 0 and ft < 0.12:
					SIM.sparkle(p, pp.x + M.cos(pp.a) * 13, pp.y + M.sin(pp.a) * 13, 7 * (1 - ft / 0.12), C.WHITE, PAL[2], 0.7)
		else:
			for pp in SELF.POPPERS:
				var k := kick(t, pp)
				SELF.popper(p, pp.x, pp.y, pp.a, k, PAL, pop_a)
				var ft: float = t - pp.t
				if ft > 0 and ft < 0.12:
					SIM.sparkle(p, pp.x + M.cos(pp.a) * 13, pp.y + M.sin(pp.a) * 13, 7 * (1 - ft / 0.12), C.WHITE, PAL[2], 0.7)
		for r in ribbons:
			var pts := []
			for i in r.pts.size():
				var pt: Array = r.pts[i]
				pts.append([pt[0] + M.sin(i * r.curl + t * 9 + r.ph) * (1.6 if i else 0.0), pt[1]])
			for i in range(1, pts.size()):
				var x0: float = pts[i - 1][0]
				var y0: float = pts[i - 1][1]
				var x1: float = pts[i][0]
				var y1: float = pts[i][1]
				var front := M.sin(i * r.curl + t * 9 + r.ph) > 0
				p.line(x0, y0, x1, y1, r.c if front else C.scale(r.c, 0.6), fade)
				p.line(x0 + 1, y0, x1 + 1, y1, C.mix(r.c, C.WHITE, 0.35) if front else C.scale(r.c, 0.45), fade)
		if nat_cf != null:
			var np := paper.size()
			if np > 0:
				if _p_f64.size() < np * 6:
					_p_f64.resize(np * 6)
				if _p_i32.size() < np * 2:
					_p_i32.resize(np * 2)
				for i in np:
					var b: Dictionary = paper[i]
					_p_f64[i * 6 + 0] = float(b.x)
					_p_f64[i * 6 + 1] = float(b.y)
					_p_f64[i * 6 + 2] = float(b.w)
					_p_f64[i * 6 + 3] = float(b.h)
					_p_f64[i * 6 + 4] = float(b.ang)
					_p_f64[i * 6 + 5] = float(b.flip)
					_p_i32[i * 2 + 0] = int(b.c)
					_p_i32[i * 2 + 1] = int(b.mode)
				var sp_cf: int = nat_cf.ui_confetti_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _p_f64, _p_i32, PackedInt32Array([np, p.w, p.h, p.ox, p.oy, C.WHITE, SELF.INK, int(PAL[2]), SELF.POP_GREY]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, fade, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]))
				if sp_cf >= 0:
					var ly0 := sp_cf & 65535
					var ly1 := sp_cf >> 16
					if ly0 < p.frame.light_y0:
						p.frame.light_y0 = ly0
					if ly1 > p.frame.light_y1:
						p.frame.light_y1 = ly1
					p.frame.has_light = true
		else:
			for b in paper:
				if b.y > 1:
					continue
				var fw: float = 1.0 if b.mode == 2 else M.cos(b.flip)
				var w: float = maxf(0.5, absf(fw) * b.w)
				var ca := M.cos(b.ang)
				var sa := M.sin(b.ang)
				var c: int = b.c if fw >= 0 else C.scale(b.c, 0.62)
				var a := fade
				if b.mode == 2:
					p.dot(b.x, b.y, C.scale(b.c, 0.8), a)
					p.dot(b.x + 1, b.y, C.scale(b.c, 0.6), a)
					continue
				var bx: float = b.x
				var by: float = b.y
				var bh: float = b.h
				p.shade(bx - 4, by - 4, bx + 4, by + 4, func(x: float, y: float, out) -> void:
					var dx := x - bx
					var dy := y - by
					var u := dx * ca + dy * sa
					var v := -dx * sa + dy * ca
					if absf(u) > w / 2 + 0.2 or absf(v) > bh / 2:
						return
					out.a = a
					out.c = C.WHITE if absf(fw) > 0.92 and v < -bh / 2 + 1 else c)
				if absf(fw) > 0.97:
					p.glow(b.x, b.y, 5, C.mix(b.c, C.WHITE, 0.5), 0.35 * fade)
		ps.draw(p, "front")
		lights.draw(p)
