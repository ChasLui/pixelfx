extends RefCounted

const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Grasping hands",
	desc = "Shadow arms burst up out of a dark pool with a splash, clench their hands into claws, strain, and are dragged back under, fingers clawing at the air.",
	tags = ["shadow", "hands", "arms", "grab", "ground", "dark", "magic", "one-shot"],
	size = Vector2i(200, 116),
	origin = Vector2i(100, 100),
	duration = 3.1,
	loop = false,
	fps = 30.0,
	bg = "ground",
	options = { palette = LIB.VOID, seed = 5 },
}

const RX := 42.0
const OPEN := 0.32
const SHUT := 2.35
const LX := -0.6
const LY := -0.8

static func arm(A: Dictionary, t: float):
	var e: float = M.clamp((t - A.t0) / 0.22)
	var d: float = M.clamp((t - A.td) / 0.34)
	if e <= 0.0 or d >= 1.0:
		return null
	var rise: float = M.ease("outBack", e, 1.6) * (1.0 - M.ease("inQuad", d))
	var hidden: float = (1.0 - rise) * A.L
	var grip: float = grip_of(A, t)
	var strain: float = (M.sin(t * 47.0 + A.ph) * 0.03) if (t > A.t0 + 0.5 and t < A.td) else 0.0
	var elbow: float = A.bend * (0.3 + 0.7 * grip) * (1.0 - d) + strain
	var lean: float = A.lean + 0.06 * M.sin(t * 2.2 + A.ph) + d * A.lean * 0.6
	var th: float = -PI / 2.0 + lean
	var x: float = A.x - M.cos(th) * hidden
	var y: float = A.y - M.sin(th) * hidden
	var pts := []
	var n: int = int(ceil(A.L / 0.5))
	for i in range(0, n + 1):
		var s: float = i * 0.5
		var u: float = s / A.L
		pts.append({ x = x, y = y, th = th, w = A.W * (1.0 - 0.5 * u) + 0.4, u = u })
		th += 0.5 * (elbow * M.exp(-M.pow((u - 0.52) / 0.07, 2.0)) / (0.07 * sqrt(PI) * A.L) + A.curve / A.L)
		x += M.cos(th) * 0.5
		y += M.sin(th) * 0.5
	return pts

static func grip_of(A: Dictionary, t: float) -> float:
	var shut: float = M.ease("outBack", M.clamp((t - A.t0 - 0.3) / 0.12), 2.2)
	var splay: float = M.smooth(A.td, A.td + 0.12, t)
	return shut * (1.0 - splay) - 0.35 * splay

static func draw_arm(p, A: Dictionary, pts: Array, C8: Array) -> void:
	var surf: float = A.y
	for q in pts:
		if q.y > surf:
			continue
		var nx: float = -M.sin(q.th)
		var ny: float = M.cos(q.th)
		var ks: int = 1 if nx * LX + ny * LY >= 0.0 else -1
		var v: float = -q.w
		while v <= q.w:
			var x: float = q.x + nx * v
			var y: float = q.y + ny * v
			var u: float = (v / q.w) * ks
			if y <= surf:
				p.px(x, y, C8[2] if u > 0.55 else (C8[1] if u > -0.45 else C8[0]))
			v += 0.5
	for q in pts:
		if q.y > surf:
			continue
		var nx: float = -M.sin(q.th)
		var ny: float = M.cos(q.th)
		var f: float = nx * LX + ny * LY
		var ks: int = 1 if f >= 0.0 else -1
		var l: float = ks * q.w
		if q.y - ny * l <= surf:
			p.px(q.x - nx * l, q.y - ny * l, C8[3])
		if q.y + ny * l <= surf:
			p.px(q.x + nx * l, q.y + ny * l, C8[7] if absf(f) > 0.8 else C8[6])
	var base = null
	for q in pts:
		if q.y <= surf:
			base = q
			break
	if base != null:
		p.line(base.x - base.w - 1.5, surf, base.x + base.w + 1.5, surf, C8[5])

static func draw_hand(p, A: Dictionary, pts: Array, C8: Array, t: float) -> void:
	var tip: Dictionary = pts[pts.size() - 1]
	if tip.y > A.y - 2.0:
		return
	var th: float = tip.th
	var dx: float = M.cos(th)
	var dy: float = M.sin(th)
	var nx: float = -dy
	var ny: float = dx
	var g: float = grip_of(A, t)
	var side: float = A.curl
	var cx: float = tip.x + dx * 2.6
	var cy: float = tip.y + dy * 2.6
	p.shade(cx - 5.0, cy - 5.0, cx + 5.0, cy + 5.0, func(x: float, y: float, out) -> void:
		var a: float = (x - cx) * dx + (y - cy) * dy
		var b: float = (x - cx) * nx + (y - cy) * ny
		var d: float = M.pow(a / 3.0, 2.0) + M.pow(b / 2.7, 2.0)
		if d > 1.25:
			return
		if d > 1.0:
			out.c = C8[6] if b * side < 0.0 else C8[3]
			return
		out.c = C8[2] if b * side < -1.0 else C8[1])
	var bone := func(x0: float, y0: float, ang: float, ln: float, last: bool) -> Array:
		var x1: float = x0 + M.cos(ang) * ln
		var y1: float = y0 + M.sin(ang) * ln
		var ox: float = M.jround(-M.sin(ang) * side * -1.0)
		var oy: float = M.jround(M.cos(ang) * side * -1.0)
		p.line(x0, y0, x1, y1, C8[1])
		p.line(x0 + ox, y0 + oy, x1 + ox, y1 + oy, C8[5])
		if last:
			p.px(x1, y1, C.WHITE)
			p.px(x1 + M.cos(ang), y1 + M.sin(ang), C8[7])
		return [x1, y1]
	var spread: float = 1.0 - 0.65 * maxf(0.0, g)
	var curl: float = g * 1.2
	var offs := [-2.2, -0.75, 0.75, 2.2]
	for i in 4:
		var o: float = offs[i]
		var bx: float = cx + dx * 2.6 + nx * o * 0.9
		var by: float = cy + dy * 2.6 + ny * o * 0.9
		var ln: float = 2.6 if (i == 0 or i == 3) else 3.2
		var a0: float = th + o * 0.2 * spread
		var j: Array = bone.call(bx, by, a0 + curl * side * 0.6, ln, false)
		bone.call(j[0], j[1], a0 + curl * side * 1.5, ln * 0.85, true)
	var j2: Array = bone.call(cx - nx * side * 2.4, cy - ny * side * 2.4, th - side * (1.0 - 0.6 * g), 2.4, false)
	bone.call(j2[0], j2[1], th - side * (0.6 - 1.4 * g), 2.0, true)
	p.glow(cx, cy, 8, C8[5], 0.18 + 0.3 * maxf(0.0, g))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/shadow/grasping-hands.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/shadow/_lib.gd")

	var C: Array
	var DIM: Array
	var _cp: PackedInt32Array
	var _dp: PackedInt32Array
	var R
	var ps
	var puffs
	var ripples: Array = []
	var splats: Array = []
	var lights: Array = []
	var drops
	var arms: Array = []
	var t := 0.0
	var acc := 0.0

	func _init(o: Dictionary) -> void:
		C = CL.fit(o.palette, 8)
		DIM = [C[0], C[0], C[1], C[1], C[3], C[4], C[5], C[6]]
		_cp = PackedInt32Array(C)
		_dp = PackedInt32Array(DIM)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C[7], C[6], C[5], C[4]], haze = C[4] })
		puffs = LIB.Puffs.new({ rng = R, flame = [C[7], C[6], C[5], C[4], C[3], C[2], C[1], C[1], C[0]], soot = [CL.mix(C[3], C[2], 0.55), CL.mix(C[2], C[1], 0.5)], cap = CL.mix(C[4], C[2], 0.5), rim = [C[6], C[5], C[4]], floor = func(_x: float) -> float: return 0.0 })
		drops = LIB.Drops.new({ onLand = _on_land })
		var t0s := [1, 3, 0, 2]
		var tds := [2, 0, 3, 1]
		var lay := [[-20, -2.5, 1], [17, -2.5, -1], [-30, 2.5, 1], [28, 2.5, -1]]
		for i in 4:
			var x0: float = lay[i][0]
			var y0: float = lay[i][1]
			var toward: float = lay[i][2]
			var back: bool = y0 < 0.0
			var a := { x = x0 + R.range(-3, 3), y = y0, back = back }
			a.L = R.range(44, 52) if y0 < 0.0 else R.range(36, 44)
			a.W = R.range(3.2, 3.8) if y0 < 0.0 else R.range(3.6, 4.2)
			a.lean = -toward * R.range(0.16, 0.3)
			a.bend = toward * R.range(0.35, 0.6)
			a.curve = toward * R.range(0.05, 0.15)
			a.curl = toward
			a.t0 = 0.3 + t0s[i] * 0.06 + R.range(0, 0.03)
			a.td = 1.45 + tds[i] * 0.09 + R.range(0, 0.05)
			a.ph = R.range(0, M.TAU)
			a.up = false
			a.shut = false
			a.down = false
			arms.append(a)

	func rx(tt: float) -> float:
		return SELF.RX * M.ease("outCubic", M.clamp(tt / SELF.OPEN)) * (1.0 - M.ease("inCubic", M.clamp((tt - SELF.SHUT) / 0.45)))

	func _on_land(x: float, _y: float, _v: float, s: float) -> void:
		if absf(x) < rx(t) * 0.95:
			ripples.append({ x = x, t0 = t, life = 0.5, w = 0.6 })
		else:
			splats.append({ x = x, t0 = t, s = s })

	func splash(x: float, y: float, n: int, k: float) -> void:
		for i in n:
			drops.add(x + R.range(-2, 2), y - 1.0, R.range(-70, 70) * k, -R.range(90, 220) * k, 2.0 if R.chance(0.4) else 1.0)
		ripples.append({ x = x, t0 = t, life = 0.7, w = 1.0 })
		lights.append({ x = x, y = y - 7.0, r = 30, k = 0.55 * k, life = 0.25, max = 0.25 })

	func update(dt: float) -> void:
		t += dt
		for A in arms:
			if not A.up and t >= A.t0:
				A.up = true
				splash(A.x, A.y, 12, 1.0)
			if not A.shut and t >= A.t0 + 0.36:
				A.shut = true
				var pts = SELF.arm(A, t)
				if pts != null:
					var q: Dictionary = pts[pts.size() - 1]
					lights.append({ x = q.x, y = q.y, r = 22, k = 0.7, life = 0.2, max = 0.2 })
					A.snap = { x = q.x + M.cos(q.th) * 4.0, y = q.y + M.sin(q.th) * 4.0, t0 = t }
					for i in 6:
						var a: float = R.range(0, M.TAU)
						var sp: float = R.range(60, 130)
						ps.spawn(SIM.P.SPARK, A.snap.x, A.snap.y, M.cos(a) * sp, M.sin(a) * sp - 20.0, R.range(0.12, 0.3))
					puffs.spawn(LIB.PK.SOOT, A.snap.x, A.snap.y, 0.0, -12.0, 0.6, 3.5)
			if not A.down and t >= A.td + 0.28:
				A.down = true
				splash(A.x, A.y, 8, 0.7)
		var r: float = rx(t)
		if r > 8.0 and t < SELF.SHUT - 0.4:
			acc += dt * 8.0
			while acc > 1.0:
				puffs.spawn(LIB.PK.SOOT, R.range(-0.8, 0.8) * r, -R.range(1, 4), R.range(-8, 8), -R.range(14, 28), R.range(0.6, 0.85), R.range(3, 6))
				acc -= 1.0
			if R.chance(dt * 12.0):
				ps.spawn(SIM.P.MOTE, R.range(-0.8, 0.8) * r, -2.0, R.range(-8, 8), -R.range(30, 70), R.range(0.5, 0.9), R.pick([C[7], C[6], C[5]]), R.range(0.6, 1))
			if R.chance(dt * 6.0):
				ps.spawn(SIM.P.VAPOUR, R.range(-0.7, 0.7) * r, -R.range(2, 8), R.range(-6, 6), -R.range(10, 22), R.range(0.6, 0.9), C[3] if R.chance(0.5) else C[4], R.range(3, 6))
			if R.chance(dt * 3.0):
				ripples.append({ x = R.range(-0.7, 0.7) * r, t0 = t, life = 0.6, w = 0.5 })
		for a in [ripples, splats]:
			for i in range(a.size() - 1, -1, -1):
				if t - a[i].t0 > a[i].get("life", 0.6):
					a.remove_at(i)
		for i in range(lights.size() - 1, -1, -1):
			lights[i].life -= dt
			if lights[i].life <= 0.0:
				lights.remove_at(i)
		drops.update(dt)
		puffs.update(dt)
		ps.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var r: float = rx(t)
		var k: float = r / SELF.RX
		LIB.floor_pool(p, C, r, t, ripples)
		if k > 0.0:
			p.glow(0, -16, 80, C[4], 0.2 * k)
			p.glow(0, -8, r * 1.7 + 12.0, C[4], 0.3 * k)
			p.glow(0, 0, r * 1.15, C[5], 0.16 * k)
		puffs.draw(p, LIB.PK.SOOT, { x = 0, y = 6, k = k, reach = 70 })
		ps.draw(p, "back")
		var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
		var nat = p._get_nat() if direct else null
		for A in arms:
			if A.back:
				if nat != null:
					var sp: int = nat.khss_shadow_arm_hand(p.C, p.L, p._lx0, p._lx1, _dp, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, float(A.x), float(A.y), float(A.L), float(A.W), float(A.lean), float(A.bend), float(A.curve), float(A.curl), float(A.t0), float(A.td), float(A.ph)]))
					if sp >= 0:
						var ly0 := sp & 0xFFFF
						var ly1 := sp >> 16
						if ly0 < p.frame.light_y0:
							p.frame.light_y0 = ly0
						if ly1 > p.frame.light_y1:
							p.frame.light_y1 = ly1
						p.frame.has_light = true
				else:
					var pts = SELF.arm(A, t)
					if pts != null:
						SELF.draw_arm(p, A, pts, DIM)
						SELF.draw_hand(p, A, pts, DIM, t)

	func draw(p, t2: float, o: Dictionary) -> void:
		var direct: bool = not p._clipped and p.sn == 0.0 and p.cs == 1.0
		var nat = p._get_nat() if direct else null
		for A in arms:
			if not A.back:
				if nat != null:
					var sp: int = nat.khss_shadow_arm_hand(p.C, p.L, p._lx0, p._lx1, _cp, PackedInt32Array([p.w, p.h, p.ox, p.oy]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, p.fade * p.lightK, t, float(A.x), float(A.y), float(A.L), float(A.W), float(A.lean), float(A.bend), float(A.curve), float(A.curl), float(A.t0), float(A.td), float(A.ph)]))
					if sp >= 0:
						var ly0 := sp & 0xFFFF
						var ly1 := sp >> 16
						if ly0 < p.frame.light_y0:
							p.frame.light_y0 = ly0
						if ly1 > p.frame.light_y1:
							p.frame.light_y1 = ly1
						p.frame.has_light = true
				else:
					var pts = SELF.arm(A, t)
					if pts != null:
						SELF.draw_arm(p, A, pts, C)
						SELF.draw_hand(p, A, pts, C, t)
		for A in arms:
			var snap = A.get("snap")
			if snap != null and t - snap.t0 < 0.22:
				var u: float = (t - snap.t0) / 0.22
				LIB.ring_fast(p, snap.x, snap.y, 2.0 + 5.0 * M.ease("outCubic", u), 1, C[6] if u < 0.4 else (C[5] if u < 0.7 else C[3]))
		drops.draw(p, C[1], C[5])
		for s in splats:
			var a: float = 1.0 - (t - s.t0) / 0.6
			p.dot(s.x, -0.5, C[1], a * 1.5)
			p.dot(s.x + 1, -0.5, C[2], a)
			p.dot(s.x, -1.5, C[5], a)
		ps.draw(p, "front")
		for l in lights:
			var q: float = l.life / l.max
			p.glow(l.x, l.y, l.r * (0.6 + 0.4 * q), C[5], l.k * q * q)
