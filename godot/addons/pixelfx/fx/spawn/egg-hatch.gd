const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Egg hatch",
	desc = "A speckled egg rocks three times, each rock cracking it further with warm light leaking out, then pops: light pours out of the opening and lit shell halves tumble away.",
	tags = ["spawn", "egg", "hatch", "birth", "crack", "shell", "light", "ground", "one-shot"],
	size = Vector2i(120, 96),
	origin = Vector2i(60, 84),
	duration = 3.1,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1e1826", "#4a3e52", "#857684", "#c4b4ac", "#ece0d2", "#fffaf0"],
		glow = ["#ff8a2a", "#ffd25a", "#fff3c0"],
		speckle = "#9a6a52",
		seed = 31,
	},
}

const WOBBLES := [[0.3, 0.11], [0.85, 0.19], [1.4, 0.28]]
const POP := 1.98
const EW := 16
const EH := 20
const ZY := 11.0
const LIGHT := [-0.72, 0.5, 0.48]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/spawn/egg-hatch.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	const WOBBLES := [[0.3, 0.11], [0.85, 0.19], [1.4, 0.28]]
	const POP := 1.98
	const EW := 16
	const EH := 20
	const ZY := 11.0
	const LIGHT := [-0.72, 0.5, 0.48]

	var F: Array
	var G: Array
	var SPK: int
	var R
	var egg: Array
	var egg_at := {}
	var zig := []
	var near: Array
	var ps
	var lights
	var bits
	var _crack := {}
	var pieces := []
	var t := 0.0
	var popped := false
	var crumbled := false
	var cup_a := 0.0
	var cup_v := 0.0
	var done := [false, false, false]
	var CRUMBLE := 2.55
	var _egg_c := PackedInt32Array()
	var _egg_lit := PackedFloat64Array()
	var _egg_crack := PackedInt32Array()
	var _egg_near := PackedFloat64Array()
	var _zig_i32 := PackedInt32Array()
	var _f_i32 := PackedInt32Array()
	var _g_i32 := PackedInt32Array()

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 6)
		G = C.fit(o.glow, 3)
		SPK = C.hex(o.speckle)
		R = RNG.Rng.new(o.seed)
		CRUMBLE = SELF.META.duration - 0.55
		egg = []
		for y in EH:
			for x in range(-EW / 2, EW / 2):
				var v: float = (y + 0.5) / EH
				var u: float = (x + 0.5) / (EW / 2.0)
				var half: float = sqrt(maxf(0.0, 1.0 - M.pow(2.0 * v - 1.0, 2.0))) * (1.08 - 0.22 * v)
				if abs(u) <= half:
					egg.append({ x = x, y = y, u = u, v = v, half = half })
		for e in egg:
			egg_at["%d,%d" % [e.x, e.y]] = e
		for e in egg:
			var nx: float = M.clamp(e.u / maxf(0.05, e.half), -1.0, 1.0)
			var ny: float = (2.0 * e.v - 1.0) * 0.9
			var nz: float = sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny))
			var d: float = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
			var edge: bool = not _has(e.x - 1, e.y) or not _has(e.x + 1, e.y) or not _has(e.x, e.y - 1) or not _has(e.x, e.y + 1)
			var col: int = C.WHITE if d > 0.9 else (F[5] if d > 0.62 else (F[4] if d > 0.32 else (F[3] if d > 0.02 else (F[2] if d > -0.3 else F[1]))))
			if edge and nx > 0.25 and ny < 0.55:
				col = F[3]
			elif RNG.rand(e.x, e.y, 3) < 0.08 and e.v > 0.12 and not edge:
				col = SPK if d > 0.2 else C.mix(SPK, F[1], 0.5)
			e.c = col
			e.lit = d
		var crack := {}
		_walk(2, 15, -2.2, 3, 0, crack)
		_walk(2, 15, 0.3, 2, 0, crack)
		_walk(-2, 13, -0.6, 3, 1, crack)
		_walk(-2, 13, 2.7, 3, 1, crack)
		_walk(3, 11, 1.9, 2, 1, crack)
		_walk(2, 15, 1.5, 2, 1, crack)
		for x in range(-EW / 2, EW / 2):
			var m := (x + EW / 2) % 3
			var y := int(ZY) + (1 if m == 0 else (0 if m == 1 else -1))
			zig.append(y)
			if _has(x, y):
				crack["%d,%d" % [x, y]] = 2
		_crack = crack
		near = []
		for s in 3:
			var pts := []
			for k in crack:
				if crack[k] <= s:
					var parts: PackedStringArray = str(k).split(",")
					pts.append([parts[0].to_int(), parts[1].to_int()])
			var m2 := {}
			for e in egg:
				var best := 9.0
				for pt in pts:
					best = minf(best, sqrt(M.pow(pt[0] - e.x, 2.0) + M.pow(pt[1] - e.y, 2.0)))
				m2["%d,%d" % [e.x, e.y]] = best
			near.append(m2)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C.WHITE, G[2], G[1], G[0]] })
		lights = SIM.Lights.new()
		bits = SIM.Bits.new({ ground = func(_x: float) -> float: return 0.0 })
		_egg_c.resize(EW * EH)
		_egg_c.fill(0)
		_egg_lit.resize(EW * EH)
		_egg_lit.fill(0.0)
		_egg_crack.resize(EW * EH)
		_egg_crack.fill(-1)
		_egg_near.resize(3 * EW * EH)
		_egg_near.fill(9.0)
		for e in egg:
			var idx: int = int(e.y) * EW + (int(e.x) + EW / 2)
			_egg_c[idx] = int(e.c)
			_egg_lit[idx] = float(e.lit)
			var cs = _get_crack(e.x, e.y)
			if cs != null:
				_egg_crack[idx] = int(cs)
			for s in 3:
				_egg_near[s * EW * EH + idx] = float(near[s].get("%d,%d" % [e.x, e.y], 9.0))
		_zig_i32.resize(zig.size())
		for zi in zig.size():
			_zig_i32[zi] = int(zig[zi])
		_f_i32.resize(F.size())
		for fi in F.size():
			_f_i32[fi] = int(F[fi])
		_g_i32.resize(G.size())
		for gi in G.size():
			_g_i32[gi] = int(G[gi])

	func _has(x: int, y: int) -> bool:
		return egg_at.has("%d,%d" % [x, y])

	func _walk(x: float, y: float, a: float, ln: int, s: int, crack: Dictionary) -> void:
		var px := int(M.jround(x))
		var py := int(M.jround(y))
		for i in ln:
			var side: float = (1.0 if i % 2 else -1.0) * R.range(0.6, 1.3)
			a += R.range(-0.25, 0.25)
			x += M.cos(a) * 1.8 - M.sin(a) * side * 0.6
			y += M.sin(a) * 1.8 + M.cos(a) * side * 0.6
			var nx := int(M.jround(x))
			var ny := int(M.jround(y))
			var n := maxi(absi(nx - px), absi(ny - py))
			for j in range(1, n + 1):
				var k := "%d,%d" % [int(M.jround(px + (nx - px) * float(j) / n)), int(M.jround(py + (ny - py) * float(j) / n))]
				if not egg_at.has(k):
					return
				if not crack.has(k):
					crack[k] = s
			px = nx
			py = ny

	func _zig_at(x: int) -> int:
		return zig[mini(maxi(x + EW / 2, 0), zig.size() - 1)]

	func _stage(tt: float) -> int:
		return 3 if tt > WOBBLES[2][0] + 0.05 else (2 if tt > WOBBLES[1][0] + 0.05 else (1 if tt > WOBBLES[0][0] + 0.05 else 0))

	func _angle(tt: float) -> float:
		var a := 0.0
		for w in WOBBLES:
			var u: float = tt - w[0]
			if u > 0 and u < 0.55:
				a += w[1] * M.sin(u * 22.0) * M.exp(-u * 5.0)
		if tt > POP - 0.14 and tt < POP:
			a += 0.05 * M.sin(tt * 120.0)
		return a

	func _inner(tt: float) -> float:
		if tt < POP:
			return _stage(tt) / 3.0 + 0.25 * maxf(0.0, M.sin(tt * 9.0)) * (_stage(tt) / 3.0)
		return 1.6 * M.exp(-(tt - POP) * 2.6)

	func _break_up(keep: Callable, n: int, v: Callable, life: Callable) -> void:
		var seeds := []
		for i in n:
			seeds.append([R.range(-EW / 2.0 + 1, EW / 2.0 - 1), R.range(0, EH)])
		var cells := {}
		var order := []
		for e in egg:
			if not keep.call(e.x, e.y):
				continue
			var best := 0
			var bd := 1e9
			for i in seeds.size():
				var sd: Array = seeds[i]
				var d: float = sqrt(M.pow(e.x - sd[0], 2.0) + M.pow(e.y - sd[1], 2.0))
				if d < bd:
					bd = d
					best = i
			if not cells.has(best):
				cells[best] = []
				order.append(best)
			cells[best].append(e)
		for key in order:
			var px: Array = cells[key]
			var cx := 0.0
			var cy := 0.0
			for e in px:
				cx += e.x + 0.5
				cy += e.y + 0.5
			cx /= px.size()
			cy /= px.size()
			var map := {}
			var mine := {}
			for e in px:
				mine["%d,%d" % [e.x, e.y]] = true
			for e in px:
				var is_edge := false
				for dd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					if not mine.has("%d,%d" % [e.x + dd[0], e.y + dd[1]]) and _has(e.x + dd[0], e.y + dd[1]):
						is_edge = true
				var col: int = F[3] if e.c == F[1] or e.c == F[2] else e.c
				map["%d,%d" % [int(M.jround(e.x + 0.5 - cx)), int(M.jround(-(e.y + 0.5 - cy)))]] = [col, is_edge]
			var rr := 0.0
			for e in px:
				rr = maxf(rr, sqrt(M.pow(e.x + 0.5 - cx, 2.0) + M.pow(e.y + 0.5 - cy, 2.0)))
			rr += 1.0
			var vxy: Array = v.call(cx, cy)
			var l: float = life.call()
			pieces.append({ id = pieces.size() + 1, x = cx, y = -cy, vx = vxy[0], vy = vxy[1], a = 0.0, va = R.range(-10, 10), r = rr, map = map, life = l, max = l, rest = false, born = t })

	func _pop() -> void:
		popped = true
		_break_up(func(x: int, y: int) -> bool: return y >= _zig_at(x), 6, func(cx: float, _cy: float) -> Array: return [cx * R.range(8, 13) + R.range(-14, 14), -R.range(140, 210)], func() -> float: return R.range(0.95, 1.15))
		for i in 14:
			var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
			var sp: float = R.range(70, 170)
			bits.add({ kind = SIM.B.SHARD, x = R.range(-5, 5), y = -ZY - R.range(0, 4), vx = M.cos(a) * sp, vy = M.sin(a) * sp, g = 0.9, drag = 0.6, bounce = 0.3, life = R.range(0.55, 0.85), a = R.range(0, M.TAU), va = R.range(-20, 20), s = R.range(1.2, 2.4), c = R.pick([F[5], F[5], F[4], G[2]]) })
		for i in 12:
			var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
			var sp: float = R.range(50, 110)
			ps.spawn(SIM.P.STAR, R.range(-3, 3), -ZY - 2, M.cos(a) * sp, M.sin(a) * sp, R.range(0.4, 0.9), R.pick([C.WHITE, G[2], G[1]]), R.range(1, 2.2))
		for i in 10:
			var a: float = -PI / 2.0 + R.range(-1, 1)
			var sp: float = R.range(100, 200)
			ps.spawn(SIM.P.SPARK, R.range(-3, 3), -ZY - 1, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.45))
		for i in 4:
			var s: int = R.sign_r()
			ps.spawn(SIM.P.DUST, s * R.range(5, 8), -1, s * R.range(25, 50), -R.range(2, 6), R.range(0.15, 0.25), F[5], R.range(1, 1.8))
		lights.add(0, -ZY - 10, 40, G[1], 0.9, 0.55)
		lights.add(0, -ZY - 2, 18, C.WHITE, 0.9, 0.12)
		cup_v = R.sign_r() * 3

	func update(dt: float) -> void:
		t += dt
		for i in WOBBLES.size():
			if not done[i] and t >= WOBBLES[i][0] + 0.05:
				done[i] = true
				lights.add(-3 if i == 1 else 2, -14 + i, 8 + i * 2, G[1], 0.25 + i * 0.08, 0.18)
				for j in 2 + i * 2:
					ps.spawn(SIM.P.STAR, R.range(-5, 5), -R.range(8, 17), R.range(-20, 20), -R.range(10, 30), R.range(0.25, 0.5), R.pick([C.WHITE, G[2]]), R.range(0.6, 1.4))
				for j in i + 1:
					bits.add({ kind = SIM.B.SHARD, x = R.range(-4, 4), y = -R.range(10, 16), vx = R.range(-50, 50), vy = -R.range(40, 90), g = 0.9, drag = 0.5, bounce = 0.3, life = R.range(0.5, 0.8), a = R.range(0, M.TAU), va = R.range(-20, 20), s = R.range(1, 1.6), c = F[4] })
				ps.spawn(SIM.P.DUST, R.sign_r() * R.range(5, 7), -0.5, R.sign_r() * R.range(8, 18), -R.range(1, 3), R.range(0.15, 0.25), F[5], R.range(0.8, 1.4))
		if not popped and t >= POP:
			_pop()
		if popped and t < POP + 0.6 and R.chance(0.35):
			ps.spawn(SIM.P.MOTE, R.range(-4, 4), -ZY - 1, R.range(-8, 8), -R.range(40, 80), minf(R.range(0.4, 0.8), SELF.META.duration - 0.1 - t), R.pick([G[2], G[1], C.WHITE]), 0.7)
		if popped and not crumbled and t >= CRUMBLE:
			crumbled = true
			_break_up(func(x: int, y: int) -> bool: return y < _zig_at(x), 4, func(cx: float, _cy: float) -> Array: return [cx * R.range(4, 8), -R.range(40, 80)], func() -> float: return R.range(0.38, 0.48))
			for i in 3:
				ps.spawn(SIM.P.DUST, R.range(-6, 6), -1, R.sign_r() * R.range(10, 25), -R.range(2, 6), R.range(0.15, 0.25), F[5], R.range(1, 1.6))
		if popped:
			cup_v += (-cup_a * 90.0 - cup_v * 4.0) * dt
			cup_a += cup_v * dt
		for i in range(pieces.size() - 1, -1, -1):
			var q: Dictionary = pieces[i]
			q.life -= dt
			if q.life <= 0.0:
				pieces.remove_at(i)
				continue
			if q.rest:
				continue
			q.vy += 900.0 * dt
			q.vx -= q.vx * 0.6 * dt
			q.x += q.vx * dt
			q.y += q.vy * dt
			q.a += q.va * dt
			var g: float = -q.r * 0.45
			if q.y > g and q.vy > 0.0:
				q.y = g
				if q.vy > 80.0:
					q.vy *= -0.35
					q.vx *= 0.6
					q.va *= 0.5
				else:
					q.rest = true
					q.vx = 0.0
					q.vy = 0.0
		bits.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		if not crumbled:
			var sx: float = 0.0 if popped else -_angle(t) * 8.0
			var k: float = (1.0 - M.smooth(POP, CRUMBLE, t) * 0.4) if popped else 1.0
			for y in range(-1, 2):
				for x in range(-10, 11):
					var d: float = M.pow((x + 0.5 - sx) / 9.5, 2.0) + M.pow((y + 0.5) / 1.8, 2.0)
					if d < 1:
						p.blend(x, y, F[0], 0.5 * k * (1.0 - d))
		var g: float = _inner(t)
		if g > 0.05:
			p.glow(0, -3, 22, G[0], 0.18 * minf(1.2, g))
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var st: int = _stage(t)
		var a: float = cup_a * 0.03 if popped else _angle(t)
		var ca: float = M.cos(a)
		var sa: float = M.sin(a)
		var g: float = _inner(t)
		if not crumbled:
			var used_nat_e := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var sp_ly: int = nat.kfa_egg_hatch_draw(p.C, p.L, p.frame.light_x0, p.frame.light_x1, _egg_c, _egg_lit, _egg_crack, _egg_near, _zig_i32, _f_i32, _g_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, st, 1 if popped else 0, SPK]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, ca, sa, g, t, WOBBLES[0][0], WOBBLES[1][0], WOBBLES[2][0]]))
					if sp_ly >= 0:
						var ly0 := sp_ly & 0xFFFF
						var ly1 := sp_ly >> 16
						if ly0 < p.frame.light_y0:
							p.frame.light_y0 = ly0
						if ly1 > p.frame.light_y1:
							p.frame.light_y1 = ly1
						p.frame.has_light = true
					used_nat_e = true
			if not used_nat_e:
				p.shade(-12, -EH - 4, 12, 1, func(x: float, y: float, out) -> void:
					var ux: int = int(floor(x * ca + y * sa))
					var uy: int = int(floor(x * sa - y * ca))
					var e = egg_at.get("%d,%d" % [ux, uy])
					var inside: bool = e != null and not (popped and uy >= _zig_at(ux))
					if not inside:
						var n := false
						for dd in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
							var f = egg_at.get("%d,%d" % [ux + dd[0], uy + dd[1]])
							if f != null and not (popped and uy + dd[1] >= _zig_at(ux + dd[0])):
								n = true
						if n and not (popped and uy >= _zig_at(ux) and uy <= _zig_at(ux) + 1):
							out.c = F[0]
						return
					var cs = _get_crack(ux, uy)
					if popped:
						if uy >= _zig_at(ux) - 1:
							out.c = C.WHITE if g > 0.9 else (G[2] if g > 0.4 else (G[1] if g > 0.12 else F[4]))
							out.k = 0.25 * g
							out.l = G[1]
						else:
							out.c = e.c
						return
					if cs != null and cs < st:
						var fresh: bool = t - WOBBLES[cs][0] < 0.17
						out.c = C.WHITE if fresh else (G[1] if RNG.rand(ux, uy, int(t * 20)) < 0.25 + 0.1 * st else G[0])
						out.k = 0.14 + 0.06 * st
						out.l = G[1]
						return
					if _crack_less(ux, uy + 1, st) or _crack_less(ux + 1, uy, st):
						out.c = F[2] if e.lit > 0.3 else F[1]
						return
					var dn: float = near[st - 1].get("%d,%d" % [ux, uy]) if st > 0 else 9.0
					var k: float = minf(1.0, g * 1.5)
					var base: int = C.mix(e.c, G[0], 0.05 * st * k) if st > 0 and e.c != SPK else e.c
					out.c = C.mix(base, G[1], (0.32 if st >= 2 else 0.2) * k) if dn < 1.6 else (C.mix(base, G[1], 0.14 * k) if dn < 2.7 and st >= 2 else base))
		var q: float = t - POP
		if popped and q < 1.2 and not crumbled and g > 0.22:
			var k: float = M.clamp(q / 1.2)
			var oy: float = -ZY + 0.5
			var rx := 7.0
			for y in range(-2, 3):
				for x in range(-7, 8):
					var d: float = sqrt(M.pow((x + 0.5) / rx, 2.0) + M.pow((y + 0.5) / 2.2, 2.0))
					if d > 1:
						continue
					if g < 0.6 and d > 0.75:
						continue
					p.px(x, oy + y, (C.WHITE if d < 0.7 else G[2]) if g > 1 else ((G[2] if d < 0.5 else G[1]) if g > 0.6 else (G[1] if d < 0.45 else G[0])))
			p.glow(0, oy, 16, G[1], 0.6 * g)
			if q < 0.65:
				var rk: float = q / 0.65
				var L: float = 36.0 * M.ease("outCubic", M.clamp(q / 0.1)) * (1.0 - rk * 0.6)
				for i in 7:
					var an: float = -PI / 2.0 + (i - 3) * 0.24 + 0.05 * M.sin(t * 6.0 + i)
					var ln: float = L * (0.65 if i % 2 else 1.0)
					var w := 1 if i % 2 else 2
					var x1: float = M.cos(an) * ln
					var y1: float = oy + M.sin(an) * ln
					for j in w:
						p.line(j * 0.8 - 0.4, oy - 1, x1 + j * 0.8 - 0.4, y1, func(u: float, _v: float) -> int: return C.WHITE if u < 0.3 else (G[2] if u < 0.65 else G[1]), func(u: float, _v: float) -> float: return (1.0 - u * u) * (1.1 - rk))
					p.glow_line(0, oy, x1, y1, 5, G[1], 0.35 * (1.0 - rk))
			if q < 0.1:
				p.glow(0, oy - 4, 30, C.WHITE, 0.6 * (1.0 - q / 0.1))
			p.glow_line(0, oy, 0, oy - 26, 8, G[1], 0.25 * g)
		if not popped and g > 0:
			p.glow(0, -EH * 0.55, 7 + 2 * st, G[1], 0.05 * g)
		for s in pieces:
			var c2: float = M.cos(s.a)
			var s2: float = M.sin(s.a)
			var f: float = minf(1.0, s.life / 0.4)
			var r := int(ceil(s.r))
			var hot: bool = t - s.born < 0.35
			for py in range(-r, r + 1):
				for px in range(-r, r + 1):
					var ux: int = int(M.jround(px * c2 + py * s2))
					var uy: int = int(M.jround(-px * s2 + py * c2))
					var m = s.map.get("%d,%d" % [ux, uy])
					if m != null and RNG.rand(ux, uy, s.id) < f:
						p.px(int(floor(s.x)) + px, int(floor(s.y)) + py, (G[2] if hot else F[4]) if m[1] else m[0])
			if hot:
				p.glow(s.x, s.y, 6, G[1], 0.3)
		bits.draw(p)
		if popped and q < 0.9:
			SIM.sparkle(p, -3, -ZY - 6, int(M.jround(4 * (1 - q / 0.9))), C.WHITE, G[1], 0.4)
		ps.draw(p, "front")
		lights.draw(p)

	func _get_crack(x: int, y: int):
		return _crack.get("%d,%d" % [x, y])

	func _crack_less(x: int, y: int, st: int) -> bool:
		var v = _crack.get("%d,%d" % [x, y])
		return v != null and v < st

