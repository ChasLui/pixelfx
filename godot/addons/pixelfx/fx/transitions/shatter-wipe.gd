const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

const W := LIB.W
const H := LIB.H
const LAND := 0.55
const GP := (2.0 * H) / (LAND * LAND)
const REST := 0.3
const CRACK := 1.32
const BREAK := 1.62
const WAVE := 520.0
const LX := -0.6
const LY := -0.8
const L3 := [-0.42, -0.56, 0.71]
const NR := 13
const RING := [0, 9, 21, 37, 58, 86, 122, 168, 232]

const META := {
	name = "Shatter wipe",
	desc = "A dark glass pane drops over the screen and bounces; cracks race out from an impact with a flash, then it bursts into tumbling glass shards with lit edges that fall away.",
	tags = ["transition", "screen", "shatter", "glass", "break", "shards", "wipe", "one-shot"],
	size = Vector2i(W, H),
	origin = Vector2i(0, 0),
	duration = 2.8,
	loop = false,
	fps = 30,
	bg = "sky",
	options = {
		color = "#0b0a10",
		seed = 2,
		palette = ["#0c1430", "#162c5c", "#1f4f94", "#2f7fcc", "#58b4ec", "#9bdcff", "#d8f4ff", "#ffffff"],
	},
}

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/transitions/shatter-wipe.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const LIB = preload("res://addons/pixelfx/fx/transitions/_lib.gd")

	var PAL: Array
	var ink: int
	var R
	var ps
	var bits
	var lights
	var bounces: Array
	var ix: float
	var iy: float
	var ang: Array
	var speed: Array
	var verts: Array
	var rad: Array
	var ringpts: Array
	var keep: Array
	var cracks: Array
	var _crack_x := PackedInt32Array()
	var _crack_y := PackedInt32Array()
	var _crack_t0 := PackedFloat64Array()
	var _pal_i32 := PackedInt32Array()
	var cells: Array
	var t := 0.0
	var bounce := -1
	var struck := false
	var burst := false
	var end: float = SELF.META.duration - 0.05

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		_pal_i32.resize(8)
		for pi_i in 8:
			_pal_i32[pi_i] = int(PAL[pi_i])
		ink = C.hex(o.color)
		R = RNG.Rng.new(o.seed)
		bounces = []
		var bt0: float = SELF.LAND
		var bv: float = SELF.GP * SELF.LAND * SELF.REST
		for k in 3:
			bounces.append({ t0 = bt0, v = bv, T = (2.0 * bv) / SELF.GP })
			bt0 += (2.0 * bv) / SELF.GP
			bv *= SELF.REST
		_pattern()
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[5], PAL[4]], haze = PAL[5] })
		bits = SIM.Bits.new()
		lights = SIM.Lights.new()

	func _pattern() -> void:
		ix = LIB.W * R.range(0.4, 0.6)
		iy = LIB.H * R.range(0.36, 0.54)
		ang = []
		for i in SELF.NR:
			ang.append(((i + R.range(-0.3, 0.3)) / SELF.NR) * M.TAU)
		speed = []
		for i in SELF.NR:
			speed.append(R.range(800.0, 1300.0))
		verts = []
		for i in SELF.NR:
			var row := []
			for j in SELF.RING.size():
				if j == 0:
					row.append([ix, iy])
				else:
					var rr: float = SELF.RING[j] * R.range(0.84, 1.16)
					var aa: float = ang[i] + R.range(-0.07, 0.07)
					row.append([ix + M.cos(aa) * rr, iy + M.sin(aa) * rr])
			verts.append(row)
		rad = []
		for i in SELF.NR:
			var row := []
			for j in SELF.RING.size() - 1:
				row.append(_jag(verts[i][j], verts[i][j + 1]))
			rad.append(row)
		ringpts = []
		for i in SELF.NR:
			var row := []
			for j in SELF.RING.size():
				row.append(null if j == 0 else _jag(verts[i][j], verts[(i + 1) % SELF.NR][j]))
			ringpts.append(row)
		keep = []
		for i in SELF.NR:
			var row := []
			for j in SELF.RING.size():
				if j <= 2 or j == SELF.RING.size() - 1:
					row.append(true)
				else:
					row.append(R.chance(0.78 - 0.07 * j))
			keep.append(row)
		cracks = []
		for i in SELF.NR:
			for e in rad[i]:
				_trace_ray(e, i)
		for i in SELF.NR:
			for j in range(1, SELF.RING.size() - 1):
				if not keep[i][j]:
					continue
				var i2 := (i + 1) % SELF.NR
				var start: float = maxf(_reach(i, verts[i][j][0], verts[i][j][1]), _reach(i2, verts[i2][j][0], verts[i2][j][1])) + R.range(0.02, 0.07)
				_trace_ring(ringpts[i][j], start)
		var order := []
		for k in cracks.size():
			order.append(k)
		order.sort_custom(func(a: int, b: int) -> bool:
			if cracks[a].t0 == cracks[b].t0:
				return a < b
			return cracks[a].t0 < cracks[b].t0)
		var sorted := []
		for k in order:
			sorted.append(cracks[k])
		cracks = sorted
		var ncr := cracks.size()
		_crack_x.resize(maxi(1, ncr))
		_crack_y.resize(maxi(1, ncr))
		_crack_t0.resize(maxi(1, ncr))
		for ci in ncr:
			_crack_x[ci] = int(cracks[ci].x)
			_crack_y[ci] = int(cracks[ci].y)
			_crack_t0[ci] = float(cracks[ci].t0)
		cells = []
		for i in SELF.NR:
			var j := 0
			while j < SELF.RING.size() - 1:
				var jb := j
				while not keep[i][jb + 1]:
					jb += 1
				var i2 := (i + 1) % SELF.NR
				var pts := _side(rad[i], j, jb)
				for q in ringpts[i][jb + 1].slice(1):
					pts.append(q)
				var s2 := _side(rad[i2], j, jb)
				s2.reverse()
				for q in s2.slice(1):
					pts.append(q)
				if j:
					var tail: Array = ringpts[i][j].duplicate()
					tail.reverse()
					for q in tail.slice(1, tail.size() - 1):
						pts.append(q)
				else:
					pts.pop_back()
				var x0 := INF
				var y0 := INF
				var x1 := -INF
				var y1 := -INF
				for q in pts:
					x0 = minf(x0, q[0])
					x1 = maxf(x1, q[0])
					y0 = minf(y0, q[1])
					y1 = maxf(y1, q[1])
				if x1 < 0.0 or y1 < 0.0 or x0 >= LIB.W or y0 >= LIB.H:
					j = jb + 1
					continue
				var cx: float = (M.clamp(x0, 0.0, LIB.W) + M.clamp(x1, 0.0, LIB.W)) / 2.0
				var cy: float = (M.clamp(y0, 0.0, LIB.H) + M.clamp(y1, 0.0, LIB.H)) / 2.0
				var d := sqrt((cx - ix) * (cx - ix) + (cy - iy) * (cy - iy))
				var lp := []
				for q in pts:
					lp.append([q[0] - cx, q[1] - cy])
				cells.append({ pts = pts, lp = lp, cx = cx, cy = cy, d = d, r = sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)) / 2.0, tb = SELF.BREAK + d / SELF.WAVE + R.range(0.0, 0.04) })
				j = jb + 1

	func _side(rows: Array, j: int, jb: int) -> Array:
		var out := []
		for k in range(j, jb + 1):
			var e: Array = rows[k]
			var from := 0 if k == j else 1
			for q in range(from, e.size()):
				out.append(e[q])
		return out

	func _jag(a: Array, b: Array) -> Array:
		var dx: float = b[0] - a[0]
		var dy: float = b[1] - a[1]
		var l := sqrt(dx * dx + dy * dy)
		if l == 0.0:
			l = 1.0
		var n: int = 2 if l > 18.0 else 1
		var out := [a]
		for k in range(1, n + 1):
			var f: float = float(k) / (n + 1) + R.range(-0.08, 0.08)
			var off: float = R.range(-1.0, 1.0) * minf(3.0, l * 0.07)
			out.append([a[0] + dx * f - (dy / l) * off, a[1] + dy * f + (dx / l) * off])
		out.append(b)
		return out

	func _reach(i: int, x: float, y: float) -> float:
		return SELF.CRACK + sqrt((x - ix) * (x - ix) + (y - iy) * (y - iy)) / speed[i]

	func _trace_ray(pts: Array, i: int) -> void:
		for k in range(1, pts.size()):
			var ax: float = pts[k - 1][0]
			var ay: float = pts[k - 1][1]
			var bx: float = pts[k][0]
			var by: float = pts[k][1]
			var n := int(ceil(sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)) * 2.0))
			for s in n:
				var x: float = ax + ((bx - ax) * s) / n
				var y: float = ay + ((by - ay) * s) / n
				if x >= 0.0 and y >= 0.0 and x < LIB.W and y < LIB.H:
					cracks.append({ x = int(floor(x)), y = int(floor(y)), t0 = _reach(i, x, y) })

	func _trace_ring(pts: Array, start: float) -> void:
		var ax0: float = pts[0][0]
		var ay0: float = pts[0][1]
		for k in range(1, pts.size()):
			var ax: float = pts[k - 1][0]
			var ay: float = pts[k - 1][1]
			var bx: float = pts[k][0]
			var by: float = pts[k][1]
			var n := int(ceil(sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)) * 2.0))
			for s in n:
				var x: float = ax + ((bx - ax) * s) / n
				var y: float = ay + ((by - ay) * s) / n
				if x >= 0.0 and y >= 0.0 and x < LIB.W and y < LIB.H:
					cracks.append({ x = int(floor(x)), y = int(floor(y)), t0 = start + sqrt((x - ax0) * (x - ax0) + (y - ay0) * (y - ay0)) / 420.0 })

	func _pane_y(tt: float) -> float:
		if tt < SELF.LAND:
			return -H + 0.5 * SELF.GP * tt * tt
		for b in bounces:
			if tt < b.t0 + b.T:
				return -(b.v * (tt - b.t0) - 0.5 * SELF.GP * (tt - b.t0) * (tt - b.t0))
		return 0.0

	func _splinters(x: float, y: float, count: int, vx: float, vy: float, spread: float, sp0: float, sp1: float) -> void:
		for i in count:
			var a: float = M.atan2(vy, vx) + R.range(-spread, spread)
			var sp: float = R.range(sp0, sp1)
			var life: float = minf(R.range(0.6, 1.2), end - t)
			if life > 0.2:
				bits.add({ kind = SIM.B.SHARD, x = x, y = y, vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 0.8, drag = 0.6, life = life, a = R.range(0.0, M.TAU), va = R.range(-20.0, 20.0), s = R.range(1.5, 3.5), c = R.pick([PAL[7], PAL[6], PAL[5]]) })

	func _glint_star(x: float, y: float, s: float) -> void:
		var vx: float = R.range(-8.0, 8.0)
		var vy: float = R.range(-10.0, 4.0)
		var life: float = minf(R.range(0.3, 0.6), end - t)
		var col: int = C.WHITE if R.chance(0.5) else PAL[6]
		ps.spawn(SIM.P.STAR, x, y, vx, vy, life, col, s)

	func update(dt: float) -> void:
		t += dt
		while bounce + 1 < bounces.size() and t >= bounces[bounce + 1].t0:
			bounce += 1
			var k: float = bounces[bounce].v / bounces[0].v
			if k < 0.05:
				continue
			for i in 5:
				lights.add(LIB.W * (i + 0.5) / 5.0, LIB.H - 2, 70, PAL[5], 0.5 * k, 0.35)
			for i in int(round(26.0 * k)):
				var sx: float = R.range(4.0, LIB.W - 4.0)
				_splinters(sx, LIB.H - 1, 1, R.range(-0.4, 0.4), -1.0, 0.5, 120.0 * k, 330.0 * k)
			for i in int(round(9.0 * k)):
				var gx: float = R.range(8.0, LIB.W - 8.0)
				var gy: float = LIB.H - R.range(2.0, 10.0)
				var gs: float = R.range(1.0, 2.4)
				_glint_star(gx, gy, gs)
		if not struck and t >= SELF.CRACK:
			struck = true
			lights.add(ix, iy, 90, PAL[5], 0.8, 0.35)
			lights.add(ix, iy, 34, C.WHITE, 0.9, 0.1)
			_splinters(ix, iy, 16, 0.0, -1.0, PI, 60.0, 240.0)
			for i in 5:
				var vx: float = R.range(-40.0, 40.0)
				var vy: float = R.range(-40.0, 30.0)
				var life: float = R.range(0.35, 0.6)
				var sz: float = R.range(2.0, 3.5)
				ps.spawn(SIM.P.VAPOUR, ix, iy, vx, vy, life, PAL[6], sz)
		if t > SELF.CRACK and t < SELF.BREAK and R.chance(0.12):
			var c: Dictionary = cracks[R.int_r(0, cracks.size() - 1)]
			if c.t0 < t:
				_glint_star(c.x, c.y, R.range(0.6, 1.6))
		if not burst and t >= SELF.BREAK:
			burst = true
			lights.add(ix, iy, 170, PAL[4], 0.55, 0.5)
			lights.add(ix, iy, 60, C.WHITE, 0.8, 0.14)
			_splinters(ix, iy, 46, 0.0, -1.0, PI, 90.0, 340.0)
			for i in 14:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(30.0, 110.0)
				ps.spawn(SIM.P.VAPOUR, ix + M.cos(a) * 4.0, iy + M.sin(a) * 4.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.45, 0.8), PAL[6] if R.chance(0.6) else PAL[5], R.range(3.0, 6.0))
		for s in cells:
			if not s.get("broke", false) and t >= s.tb:
				s.broke = true
				var dx: float = s.cx - ix
				var dy: float = s.cy - iy
				var dd := sqrt(dx * dx + dy * dy)
				if dd == 0.0:
					dd = 1.0
				var sp: float = R.range(40.0, 130.0) * (1.15 - minf(1.0, s.d / 260.0))
				s.vx = (dx / dd) * sp + R.range(-15.0, 15.0)
				s.vy = (dy / dd) * sp * 0.6 - R.range(20.0, 90.0)
				s.a = 0.0
				s.va = R.range(-2.5, 2.5) * (1.0 + 20.0 / (s.r + 10.0))
				s.phi = 0.0
				s.vphi = R.sign_r() * R.range(3.0, 9.0)
				s.psi = R.range(0.0, M.TAU)
				s.z = 0.0
				s.vz = R.range(0.25, 0.7)
				s.g = R.range(0.85, 1.1)
				s.edgeOn = false
				_splinters(s.cx, s.cy, 4 if s.r > 24.0 else 2, s.vx, s.vy, 1.2, 60.0, 220.0)
				if R.chance(0.15):
					var gx: float = s.cx + R.range(-4.0, 4.0)
					var gy: float = s.cy + R.range(-4.0, 4.0)
					_glint_star(gx, gy, R.range(1.0, 2.4))
			if not s.get("broke", false) or s.get("gone", false):
				continue
			s.vy += 950.0 * s.g * dt
			s.vx -= s.vx * 0.3 * dt
			s.cx += s.vx * dt
			s.cy += s.vy * dt
			s.a += s.va * dt
			s.phi += s.vphi * dt
			s.z += s.vz * dt
			var on: bool = absf(M.cos(s.phi)) < 0.2
			if on and not s.edgeOn and t < end - 0.3:
				_glint_star(s.cx, s.cy, R.range(1.4, 2.6))
			s.edgeOn = on
			if s.cy - s.r / (1.0 + s.z) > LIB.H + 2:
				s.gone = true
		ps.update(dt)
		bits.update(dt)
		lights.update(dt)

	func draw(p0, tt: float, o: Dictionary) -> void:
		var p = LIB.clip_to(p0)
		if t < SELF.BREAK:
			var yb: float = _pane_y(t) + LIB.H
			var r1: int = mini(LIB.H, int(floor(yb)))
			var shine: float = 1.0 - M.smooth(0.98, 1.22, t) if r1 > 0 else 0.0
			var gx: float = LIB.W * M.clamp(t / (SELF.LAND + 0.25)) * 1.2 - 20.0
			if r1 > 0:
				LIB.rect(p0, 0, 0, LIB.W, r1, ink)
			var nat_sp = p0._get_nat() if (not p0._clipped and p0.sn == 0.0 and p0.cs == 1.0) else null
			if nat_sp != null:
				if r1 > 0 and shine > 0.0:
					var sp1: int = nat_sp.transitions_shatter_pane(p0.C, p0.L, p0.frame.light_x0, p0.frame.light_x1, _crack_x, _crack_y, _crack_t0, _pal_i32, PackedInt32Array([p0.w, p0.h, p0.ox, p0.oy, r1, cracks.size(), C.WHITE, 1, 0]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, p0.fade * p0.lightK, t, yb, shine, gx, SELF.BREAK]))
					if sp1 >= 0:
						var ly0 := sp1 & 65535
						var ly1 := sp1 >> 16
						if ly0 < p0.frame.light_y0:
							p0.frame.light_y0 = ly0
						if ly1 > p0.frame.light_y1:
							p0.frame.light_y1 = ly1
						p0.frame.has_light = true
					if t < SELF.LAND + 0.25 and gx > 0.0 and gx < LIB.W and r1 - 1 < LIB.H:
						SIM.sparkle(p, gx, r1 - 1, 6, PAL[6], PAL[4], 0.5)
				if t >= SELF.CRACK:
					var sp2: int = nat_sp.transitions_shatter_pane(p0.C, p0.L, p0.frame.light_x0, p0.frame.light_x1, _crack_x, _crack_y, _crack_t0, _pal_i32, PackedInt32Array([p0.w, p0.h, p0.ox, p0.oy, r1, cracks.size(), C.WHITE, 0, 1]), PackedFloat64Array([p0.tx, p0.ty, p0.fx, p0.fade, p0.fade * p0.lightK, t, yb, shine, gx, SELF.BREAK]))
					if sp2 >= 0:
						var ly0_2 := sp2 & 65535
						var ly1_2 := sp2 >> 16
						if ly0_2 < p0.frame.light_y0:
							p0.frame.light_y0 = ly0_2
						if ly1_2 > p0.frame.light_y1:
							p0.frame.light_y1 = ly1_2
						p0.frame.has_light = true
					var u_c: float = (t - SELF.CRACK) / 0.22
					if u_c < 1.0:
						SIM.flare(p, ix, iy, 30.0 * M.pow(1.0 - u_c, 1.5), 1.0 - u_c, PAL)
						p.glow(ix, iy, 50, C.WHITE, 0.7 * (1.0 - u_c))
			else:
				if r1 > 0:
					if shine > 0.0:
						for tri in [[0.0, 16.0, 0.05], [22.0, 3.0, 0.1], [30.0, 1.0, 0.12]]:
							var off: float = tri[0]
							var ww: float = tri[1]
							var aa: float = tri[2]
							for y in r1:
								var xc: float = LIB.W * 0.18 + off + (LIB.H - (y - (yb - LIB.H))) * 0.7
								for x in range(maxi(0, int(floor(xc - ww / 2.0))), mini(LIB.W, int(ceil(xc + ww / 2.0)))):
									p0.blend(x + 0.5, y + 0.5, PAL[6], aa * shine)
						var st: int = 0 if shine > 0.66 else (1 if shine > 0.33 else 2)
						for edge in [[1, PAL[6 - st * 2]], [2, PAL[4 - st]], [3, PAL[maxi(1, 2 - st)]]]:
							var dy: int = edge[0]
							if r1 - dy >= 0 and r1 - dy < LIB.H:
								LIB.rect(p0, 0, r1 - dy, LIB.W, 1, edge[1])
						for x in LIB.W:
							var kk: float = maxf(0.0, 1.0 - absf(x - gx) / 28.0)
							if kk > 0.0 and r1 - 1 < LIB.H:
								p0.px(x, r1 - 1, C.WHITE if kk > 0.5 else PAL[6])
								p0.light(x, r1 - 1, PAL[6], 0.5 * kk)
							for d in 14:
								if r1 + d < LIB.H:
									p0.light(x, r1 + d, PAL[5], 0.3 * shine * M.pow(1.0 - d / 14.0, 2.0) * (0.6 + 0.8 * kk))
						if t < SELF.LAND + 0.25 and gx > 0.0 and gx < LIB.W and r1 - 1 < LIB.H:
							SIM.sparkle(p, gx, r1 - 1, 6, PAL[6], PAL[4], 0.5)
				if t >= SELF.CRACK:
					for c in cracks:
						if c.t0 > t:
							break
						var age: float = t - c.t0
						if c.x + 1 < LIB.W and c.y + 1 < LIB.H:
							p0.px(c.x + 1, c.y + 1, PAL[1])
						p0.px(c.x, c.y, C.WHITE if age < 0.04 else (PAL[6] if age < 0.18 else PAL[5]))
						if age < 0.3:
							p0.light(c.x, c.y, PAL[5], 0.55 * (1.0 - age / 0.3))
					var u: float = (t - SELF.CRACK) / 0.22
					if u < 1.0:
						SIM.flare(p, ix, iy, 30.0 * M.pow(1.0 - u, 1.5), 1.0 - u, PAL)
						p.glow(ix, iy, 50, C.WHITE, 0.7 * (1.0 - u))
					var w: float = (t - (SELF.BREAK - 0.07)) / 0.07
					if w > 0.0:
						for c in cracks:
							p0.px(c.x, c.y, C.WHITE)
							p0.light(c.x, c.y, PAL[6], 0.4 * w)
		else:
			var fall := []
			for s in cells:
				if s.get("broke", false) and not s.get("gone", false):
					fall.append(s)
			fall.sort_custom(func(a, b) -> bool: return a.z > b.z)
			for s in cells:
				if not s.get("broke", false):
					draw_shard(p, p0, s, PAL, ink, true)
			for s in fall:
				draw_shard(p, p0, s, PAL, ink, false)
		bits.draw(p)
		ps.draw(p)
		lights.draw(p)

	func draw_shard(p, p0, s: Dictionary, pal: Array, inkk: int, still: bool) -> void:
		var pts: Array
		var face: int = inkk
		var sliver := false
		var gl := 0.0
		if still:
			pts = s.pts
		else:
			var cp := M.cos(s.phi)
			var sp := M.sin(s.phi)
			var ci := M.cos(s.psi)
			var si := M.sin(s.psi)
			var ca := M.cos(s.a)
			var sa := M.sin(s.a)
			var k: float = 1.0 / (1.0 + s.z)
			pts = []
			for q in s.lp:
				var x: float = q[0]
				var y: float = q[1]
				var u: float = x * ci + y * si
				var v: float = (-x * si + y * ci) * cp
				var qx: float = u * ci - v * si
				var qy: float = u * si + v * ci
				pts.append([s.cx + (qx * ca - qy * sa) * k, s.cy + (qx * sa + qy * ca) * k])
			var nx0: float = si * sp
			var ny0: float = -ci * sp
			var nz: float = cp
			var nx: float = nx0 * ca - ny0 * sa
			var ny: float = nx0 * sa + ny0 * ca
			var d: float = absf(nx * SELF.L3[0] + ny * SELF.L3[1] + nz * SELF.L3[2])
			gl = M.pow(d, 6.0)
			var graze: float = M.pow(M.clamp(1.0 - absf(cp) / 0.3), 2.0)
			face = C.mix(C.mix(inkk, pal[2], 0.12 + 0.4 * gl), pal[3], 0.55 * graze)
			sliver = absf(cp) < 0.2
			if absf(cp) * s.r < 1.5:
				face = pal[5]
		LIB.fill_convex(p0, pts, face)
		var a2 := 0.0
		var j := pts.size() - 1
		for i in pts.size():
			a2 += pts[j][0] * pts[i][1] - pts[i][0] * pts[j][1]
			j = i
		var sg: float = 1.0 if a2 > 0.0 else -1.0
		j = pts.size() - 1
		for i in pts.size():
			var ax: float = pts[j][0]
			var ay: float = pts[j][1]
			var bx: float = pts[i][0]
			var by: float = pts[i][1]
			j = i
			var dx: float = bx - ax
			var dy: float = by - ay
			var L := sqrt(dx * dx + dy * dy)
			if L < 0.5:
				continue
			var mx: float = (dy / L) * sg
			var my: float = (-dx / L) * sg
			var el: float = mx * SELF.LX + my * SELF.LY
			if still:
				p.line(ax, ay, bx, by, pal[5] if el > 0.0 else pal[4])
				continue
			if el > 0.2 or sliver:
				p.line(ax - mx, ay - my, bx - mx, by - my, pal[4])
				p.line(ax, ay, bx, by, C.WHITE if (gl > 0.5 or sliver) else pal[6])
				p.glow((ax + bx) / 2.0, (ay + by) / 2.0, minf(12.0, 4.0 + L * 0.3), pal[5], 0.12 + 0.3 * gl)
			else:
				p.line(ax, ay, bx, by, pal[4] if el > -0.3 else pal[2])
