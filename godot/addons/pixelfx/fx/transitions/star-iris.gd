const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const CLOSE := 0.98
const OPEN0 := 1.16
const OPEN1 := 2.0
const RMAX := 430.0
const INNER := 0.46
const RW := 4.0

const META := {
	name = "Star iris",
	desc = "A five-point star iris spins shut on the middle of the screen, its gold rim lit and its tips twinkling and shedding motes; it closes on a glint and spins open again from a flash.",
	tags = ["transition", "screen", "iris", "star", "gold", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.2,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 1,
		focus = [160, 96],
		palette = ["#1e1206", "#4a2c08", "#86520c", "#c48412", "#f0b424", "#ffe066", "#fff6c4", "#ffffff"],
	},
}

static func star_at(t: float) -> Dictionary:
	if t < CLOSE:
		return { r = RMAX * M.pow(1.0 - M.ease("inOutQuad", t / CLOSE), 1.3), a = -PI / 2.0 + M.ease("inOutCubic", t / CLOSE) * 1.6 * M.TAU }
	if t < OPEN0:
		return { r = 0.0, a = 0.0 }
	var u: float = M.clamp((t - OPEN0) / (OPEN1 - OPEN0))
	return { r = RMAX * M.pow(M.ease("inOutCubic", u), 1.15), a = -PI / 2.0 - M.ease("inOutCubic", u) * 1.6 * M.TAU }

static func points(fx: float, fy: float, r: float, a: float) -> Array:
	var out := []
	for i in 10:
		var rr: float = r * INNER if i % 2 else r
		var an: float = a + (i * PI) / 5.0
		out.append([fx + M.cos(an) * rr, fy + M.sin(an) * rr])
	return out

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/transitions/star-iris.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

	var PAL: Array
	var _pal_i32 := PackedInt32Array()
	var _pts_f64 := PackedFloat64Array()
	var ink: int
	var R
	var ps
	var lights
	var fx: float
	var fy: float
	var t := 0.0
	var shut := false
	var opened := false
	var prev_a := 0.0
	var end: float = SELF.META.duration - 0.05

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		_pal_i32.resize(8)
		for pi_i in 8:
			_pal_i32[pi_i] = int(PAL[pi_i])
		_pts_f64.resize(20)
		ink = C.hex(o.color)
		R = RNG.Rng.new(o.seed)
		var focus: Array = o.focus
		fx = focus[0]
		fy = focus[1]
		ps = SIM.Particles.new({ rng = R, sparks = [C.WHITE, PAL[6], PAL[5], PAL[4]] })
		lights = SIM.Lights.new()
		prev_a = SELF.star_at(0.0).a

	func update(dt: float) -> void:
		t += dt
		var s := SELF.star_at(t)
		var pts := SELF.points(fx, fy, s.r, s.a)
		var spin: float = (s.a - prev_a) / dt
		if s.r > 2.0:
			for i in range(0, 10, 2):
				var x: float = pts[i][0]
				var y: float = pts[i][1]
				if x < 0.0 or y < 0.0 or x >= LIB.W or y >= LIB.H or not R.chance(0.35):
					continue
				var an: float = s.a + (i * PI) / 5.0
				var v: float = spin * s.r * 0.25
				var kind: int = SIM.P.STAR if R.chance(0.6) else SIM.P.MOTE
				var life: float = minf(R.range(0.25, 0.55), end - t)
				var col: int = PAL[6] if R.chance(0.5) else PAL[5]
				var sz: float = R.range(0.6, 1.8)
				ps.spawn(kind, x, y, -M.sin(an) * v + M.cos(an) * 20.0, M.cos(an) * v + M.sin(an) * 20.0, life, col, sz)
		if not shut and t >= SELF.CLOSE:
			shut = true
			lights.add(fx, fy, 60, PAL[5], 0.7, 0.3)
		if not opened and t >= SELF.OPEN0:
			opened = true
			lights.add(fx, fy, 120, PAL[5], 0.7, 0.4)
			lights.add(fx, fy, 40, C.WHITE, 0.8, 0.12)
			for i in 24:
				var a: float = R.range(0.0, M.TAU)
				var v: float = R.range(60.0, 200.0)
				ps.spawn(SIM.P.STAR, fx, fy, M.cos(a) * v, M.sin(a) * v, R.range(0.3, 0.6), C.WHITE if R.chance(0.5) else PAL[6], R.range(0.6, 2.0))
		prev_a = s.a
		ps.update(dt)
		lights.update(dt)

	func draw(p0, tt: float, o: Dictionary) -> void:
		var p = LIB.clip_to(p0)
		var s := SELF.star_at(t)
		if t >= SELF.CLOSE and t < SELF.OPEN0:
			LIB.rect(p0, 0, 0, LIB.W, LIB.H, ink)
		elif s.r < SELF.RMAX - 2.0:
			var pts := SELF.points(fx, fy, s.r, s.a)
			var nat_si = p0._get_nat() if (p.exact and not p0._clipped and p0.sn == 0.0 and p0.cs == 1.0) else null
			if nat_si != null:
				for pi_k in 10:
					_pts_f64[pi_k * 2] = float(pts[pi_k][0])
					_pts_f64[pi_k * 2 + 1] = float(pts[pi_k][1])
				var sp_si: int = nat_si.transitions_star_iris(p0.C, p0.L, p0.frame.light_x0, p0.frame.light_x1, _pts_f64, _pal_i32, PackedInt32Array([p0.w, p0.h, p0.ox, p0.oy, ink, C.WHITE]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, p0.fade * p0.lightK, SELF.RW]))
				if sp_si >= 0:
					var ly0 := sp_si & 65535
					var ly1 := sp_si >> 16
					if ly0 < p0.frame.light_y0:
						p0.frame.light_y0 = ly0
					if ly1 > p0.frame.light_y1:
						p0.frame.light_y1 = ly1
					p0.frame.has_light = true
			else:
				for y in LIB.H:
					var yc: float = y + 0.5
					var xs := []
					var j := 9
					for i in 10:
						var xi: float = pts[i][0]
						var yi: float = pts[i][1]
						var xj: float = pts[j][0]
						var yj: float = pts[j][1]
						if (yi > yc) != (yj > yc):
							xs.append(xi + ((yc - yi) * (xj - xi)) / (yj - yi))
						j = i
					xs.sort()
					var x := 0
					var k := 0
					while k + 1 < xs.size():
						var a: int = clampi(int(M.jround(xs[k])), 0, LIB.W)
						if a > x:
							LIB.rect(p0, x, y, a - x, 1, ink)
						x = maxi(x, clampi(int(M.jround(xs[k + 1])), 0, LIB.W))
						k += 2
					if x < LIB.W:
						LIB.rect(p0, x, y, LIB.W - x, 1, ink)
				var j2 := 9
				for i in 10:
					var ax: float = pts[j2][0]
					var ay: float = pts[j2][1]
					var bx: float = pts[i][0]
					var by: float = pts[i][1]
					j2 = i
					var L: float = sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))
					if L < 0.5:
						continue
					var ux: float = (bx - ax) / L
					var uy: float = (by - ay) / L
					var nx: float = -uy
					var ny: float = ux
					var lit: bool = nx * -0.6 + ny * -0.8 > 0.1
					var sx := 0.0
					while sx <= L:
						var x0: float = ax + ux * sx
						var y0: float = ay + uy * sx
						if x0 < -SELF.RW or y0 < -SELF.RW or x0 > LIB.W + SELF.RW or y0 > LIB.H + SELF.RW:
							sx += 0.5
							continue
						var d := 0.0
						while d < SELF.RW:
							var col: int
							if d < 1.0:
								col = C.WHITE if lit else PAL[6]
							elif d < 2.0:
								col = PAL[5]
							elif d < 3.0:
								col = PAL[4]
							else:
								col = PAL[3]
							p.px(x0 + nx * d, y0 + ny * d, col)
							d += 0.5
						if fmod(sx, 2.0) == 0.0:
							p.light(x0, y0, PAL[5], 0.5)
						sx += 0.5
			for i in range(0, 10, 2):
				var x: float = pts[i][0]
				var y: float = pts[i][1]
				if x < 2.0 or y < 2.0 or x > LIB.W - 2 or y > LIB.H - 2:
					continue
				LIB.glint(p, x, y, 5.0 + 3.0 * M.sin(t * 13.0 + i), t * 2.0 + i, PAL[6], PAL[5])
			if s.r < 140.0:
				p.glow(fx, fy, s.r * 0.7 + 8.0, PAL[5], 0.35 * (1.0 - s.r / 140.0))
		var u: float = t - SELF.CLOSE
		if u > -0.05 and u < 0.2:
			LIB.glint(p, fx, fy, 14.0 * (1.0 - absf(u) / 0.2), u * 4.0, PAL[6], PAL[5])
		var v: float = t - SELF.OPEN0
		if v >= 0.0 and v < 0.16:
			LIB.glint(p, fx, fy, 18.0 * (1.0 - v / 0.16), 0.3 - v * 5.0, PAL[6], PAL[5])
			p.glow(fx, fy, 50, C.WHITE, 0.5 * (1.0 - v / 0.16))
		ps.draw(p)
		lights.draw(p)
