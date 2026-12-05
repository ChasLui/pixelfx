extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Vine whip",
	desc = "A thorny vine bursts from the floor, rears back coiled, then lashes out right in a whip crack that sprays sap and tears off leaves, before sliding back into the ground.",
	tags = ["nature", "vine", "plant", "whip", "melee", "directional", "one-shot"],
	size = Vector2i(216, 128),
	origin = Vector2i(60, 114),
	duration = 1.4,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#0c1a10", "#173a1a", "#24582a", "#357a34", "#52a03e", "#86c84e", "#c4ec7a", "#f4ffd0"],
		thorn = ["#2a1410", "#5e2a1a", "#a04c2e", "#e89a6a"],
		soil = ["#120c0c", "#251917", "#3b2a24", "#553d31", "#715440", "#8f6e52", "#b8966e", "#e6d0a8"],
		seed = 3,
	},
}

const N := 24
const LS := 3.3
const LASH := 0.36
const LAG := 0.0052
const TAU_S := 0.055
const OMEGA := PI * 2.0 / 0.21
static var CRACK: float = LASH + LAG * N + (PI - MATH.atan(OMEGA * TAU_S)) / OMEGA

static func spring(u: float) -> float:
	if u <= 0.0:
		return 0.0
	return 1.0 - MATH.exp(-u / TAU_S) * (MATH.cos(OMEGA * u) + MATH.sin(OMEGA * u) / (OMEGA * TAU_S))

static func pose(t: float) -> Array:
	var grow := MATH.ease("outCubic", MATH.clamp(t / 0.14)) * (1.0 - MATH.ease("inCubic", MATH.clamp((t - 1.0) / 0.3)))
	var rear := MATH.smooth(0.1, LASH, t)
	var relax := MATH.smooth(0.82, 1.0, t)
	var pts := [[0.0, (1.0 - grow) * (N * LS + 6.0)]]
	for i in N:
		var s := float(i) / N
		var stand := -PI / 2.0 + 0.25 * MATH.sin(s * 3.0 + t * 7.0) * s
		var back := -PI / 2.0 - 0.3 - 1.65 * MATH.pow(s, 1.3)
		var out := -1.0 + 0.9 * MATH.pow(s, 0.6)
		var a := MATH.lerp(stand, back, rear)
		a = MATH.lerp(a, out, spring(t - LASH - LAG * i))
		a = MATH.lerp(a, stand, relax)
		var prev: Array = pts[i]
		pts.append([float(prev[0]) + MATH.cos(a) * LS, float(prev[1]) + MATH.sin(a) * LS])
	return pts

static func haze(p, pts: Array, c, a: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var np := pts.size()
			if np < 3:
				return
			var pa := PackedFloat64Array()
			pa.resize(np * 2)
			for i in np:
				pa[i * 2] = float(pts[i][0])
				pa[i * 2 + 1] = float(pts[i][1])
			nat.nature_vine_whip_haze(p.C, pa, PackedInt32Array([p.w, p.h, p.ox, p.oy, np, int(c)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, a]))
			return
	var x0 := INF
	var y0 := INF
	var x1 := -INF
	var y1 := -INF
	for pt in pts:
		x0 = minf(x0, float(pt[0]))
		x1 = maxf(x1, float(pt[0]))
		y0 = minf(y0, float(pt[1]))
		y1 = maxf(y1, float(pt[1]))
	for y in range(int(floor(y0)), int(ceil(y1)) + 1):
		for x in range(int(floor(x0)), int(ceil(x1)) + 1):
			var inside := false
			var j := pts.size() - 1
			for i in pts.size():
				var xi: float = pts[i][0]
				var yi: float = pts[i][1]
				var xj: float = pts[j][0]
				var yj: float = pts[j][1]
				if (yi > y + 0.5) != (yj > y + 0.5) and x + 0.5 < ((xj - xi) * (y + 0.5 - yi)) / (yj - yi) + xi:
					inside = not inside
				j = i
			if inside:
				p.blend(x, y, c, a)

static func seg_width(s: float) -> float:
	return 1.2 + 4.8 * MATH.pow(1.0 - s, 0.7)

static func vine(p, pts: Array, C: Array) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var pa := PackedFloat64Array()
			pa.resize((N + 1) * 2)
			for i in N + 1:
				pa[i * 2] = float(pts[i][0])
				pa[i * 2 + 1] = float(pts[i][1])
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			nat.nature_vine_whip_vine(p.C, c_i, pa, PackedInt32Array([p.w, p.h, p.ox, p.oy, N]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, LS]))
			return
	for i in N:
		var A: Array = pts[i]
		var B: Array = pts[i + 1]
		var ax: float = A[0]
		var ay: float = A[1]
		var dx: float = B[0] - ax
		var dy: float = B[1] - ay
		var L := sqrt(dx * dx + dy * dy)
		if L == 0.0:
			L = 1.0
		var nx := -dy / L
		var ny := dx / L
		var w0 := seg_width(float(i) / N) / 2.0
		var w1 := seg_width(float(i + 1) / N) / 2.0
		var up := 1 if nx * -0.6 + ny * -0.8 > 0.0 else -1
		var X0 := int(floor(minf(ax, float(B[0])) - 4.0))
		var X1 := int(ceil(maxf(ax, float(B[0])) + 4.0))
		var Y0 := int(floor(minf(ay, float(B[1])) - 4.0))
		var Y1 := int(ceil(maxf(ay, float(B[1])) + 4.0))
		for y in range(Y0, Y1 + 1):
			for x in range(X0, X1 + 1):
				if y > 0:
					continue
				var px := x + 0.5 - ax
				var py := y + 0.5 - ay
				var u := (px * dx + py * dy) / (L * L)
				if u < -0.15 or u > 1.15:
					continue
				var d := px * nx + py * ny
				var w := MATH.lerp(w0, w1, MATH.clamp(u)) + 0.35
				if absf(d) > w:
					continue
				var side: float = sign(d) * up
				var q := absf(d) / w
				var arc := (i + u) * LS
				var c: int
				if q > 0.8:
					c = C[5] if side > 0.0 else C[1]
				elif side > 0.0:
					c = C[4] if q > 0.35 else C[3]
				elif q > 0.4:
					c = C[2]
				else:
					c = C[3]
				if w > 1.6 and absf(fmod(arc + d * 0.8, 5.0) - 2.5) < 0.45 and q < 0.8:
					c = C[2]
				p.px(x, y, c)

static func thorn_rows(p, pts: Array, T: Array, C: Array, t: float) -> void:
	for i in range(2, N - 1, 2):
		var A: Array = pts[i]
		var B: Array = pts[i + 1]
		var ax: float = A[0]
		var ay: float = A[1]
		var dx: float = B[0] - ax
		var dy: float = B[1] - ay
		var L := sqrt(dx * dx + dy * dy)
		if L == 0.0:
			L = 1.0
		var side := 1 if (int(i / 2) % 2) != 0 else -1
		var nx := (-dy / L) * side
		var ny := (dx / L) * side
		var w := seg_width(float(i) / N) / 2.0
		var ln := 1.8 + 2.4 * (1.0 - float(i) / N)
		var tx0 := dx / L
		var ty0 := dy / L
		var x0 := ax + nx * (w - 0.5)
		var y0 := ay + ny * (w - 0.5)
		var tx := x0 + nx * ln - tx0 * ln * 0.7
		var ty := y0 + ny * ln - ty0 * ln * 0.7
		if y0 > 0.0:
			continue
		p.tri(x0 - tx0 * 1.6, y0 - ty0 * 1.6, x0 + tx0 * 1.4, y0 + ty0 * 1.4, tx, ty, T[1])
		p.line(x0 + tx0 * 0.8, y0 + ty0 * 0.8, tx, ty, T[2])
		p.px(tx, ty, T[3])
	for k in [7, 13, 18]:
		var A: Array = pts[k]
		var B: Array = pts[k + 1]
		var ax: float = A[0]
		var ay: float = A[1]
		var a := MATH.atan2(float(B[1]) - ay, float(B[0]) - ax)
		var side := 1 if k % 2 != 0 else -1
		if ay > -2.0:
			continue
		var la := a + side * 1.1 + MATH.sin(t * 9.0 + k) * 0.2
		var lx := ax + MATH.cos(la) * 4.0
		var ly := ay + MATH.sin(la) * 4.0
		LIB.draw_leaf(p, lx, ly, 7, 2.2, la, 0.3 + MATH.sin(t * 5.0 + k) * 0.4, [C[1], C[3], C[5], C[6]])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/vine-whip.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var C: Array
	var T: Array
	var S: Array
	var R
	var ps
	var drops
	var lights
	var chips := []
	var torn := []
	var spots := []
	var t := 0.0
	var burst := false
	var cracked := false
	var sunk := false

	func _init(o: Dictionary) -> void:
		C = COLOR.fit(o.palette, 8)
		T = COLOR.fit(o.thorn, 4)
		S = COLOR.fit(o.soil, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [C[7], C[6], C[5], C[4]] })
		drops = LIB.Drops.new(func(_x: float) -> float: return 0.0)
		lights = SIM.Lights.new()

	func dirt(n: int, sp: float) -> void:
		for i in n:
			var a: float = -PI / 2.0 + R.range(-1.2, 1.2)
			var v: float = R.range(60, 200) * sp
			chips.append({ x = R.range(-3, 3), y = -1, vx = MATH.cos(a) * v, vy = MATH.sin(a) * v, a = R.range(0, MATH.TAU), va = R.range(-15, 15), s = R.range(1.4, 2.6), pts = LIB.stone_shape(R), life = minf(R.range(0.6, 0.9), SELF.META.duration - 0.05 - t) })
		for i in n * 3:
			var a: float = -PI / 2.0 + R.range(-1, 1)
			var v: float = R.range(50, 200) * sp
			ps.spawn(SIM.P.GRIT, R.range(-3, 3), -1, MATH.cos(a) * v, MATH.sin(a) * v, minf(R.range(0.5, 0.9), SELF.META.duration - 0.05 - t), R.pick([S[5], S[4], S[3]]), 2 if R.chance(0.3) else 1)
		for i in n:
			ps.spawn(SIM.P.DUST, R.range(-4, 4), -R.range(0, 3), R.sign_r() * R.range(15, 60), -R.range(4, 20), minf(R.range(0.4, 0.8), SELF.META.duration - 0.05 - t), S[5], R.range(2, 4))

	func _on_drop(d: Dictionary, _g: float) -> void:
		spots.append({ x = d.x, t0 = t, w = d.s * 0.7 + R.range(0.2, 1) })

	func update(dt: float) -> void:
		t += dt
		if not burst:
			burst = true
			dirt(6, 1.0)
		if not cracked and t >= SELF.CRACK:
			cracked = true
			var a := SELF.pose(t)
			var b := SELF.pose(t - 0.01)
			var tip: Array = a[N]
			var tipb: Array = b[N]
			var x: float = tip[0]
			var y: float = tip[1]
			var vx := (x - float(tipb[0])) / 0.01
			var vy := (y - float(tipb[1])) / 0.01
			var sp := sqrt(vx * vx + vy * vy)
			if sp == 0.0:
				sp = 1.0
			lights.add(x, y, 22, COLOR.WHITE, 0.5, 0.08)
			lights.add(x, y, 50, C[5], 0.35, 0.4)
			for i in 18:
				var ang: float = MATH.atan2(vy, vx) + R.range(-0.7, 0.7)
				var v: float = R.range(80, 260)
				drops.add(x, y, MATH.cos(ang) * v, MATH.sin(ang) * v - R.range(0, 60), 2 if R.chance(0.3) else 1)
			for i in 4:
				torn.append({ x = x, y = y, vx = (vx / sp) * R.range(40, 120) + R.range(-30, 30), vy = R.range(-90, -20), a = R.range(0, MATH.TAU), va = R.range(-12, 12), fl = R.range(0, MATH.TAU), vf = R.range(8, 16), life = R.range(0.65, 0.8), max = 0.0 })
			for l in torn:
				l.max = l.life
			for i in 8:
				ps.spawn(SIM.P.STAR, x + R.range(-6, 6), y + R.range(-6, 6), R.range(-20, 20), R.range(-20, 20), R.range(0.15, 0.35), C[7], R.range(0.6, 1.6))
		if not sunk and t >= 1.08:
			sunk = true
			dirt(3, 0.5)
		drops.update(dt, _on_drop)
		for i in range(chips.size() - 1, -1, -1):
			var c: Dictionary = chips[i]
			c.life -= dt
			if c.life <= 0.0:
				chips.remove_at(i)
				continue
			c.vy += 950.0 * dt
			c.x += c.vx * dt
			c.y += c.vy * dt
			c.a += c.va * dt
			if c.y > 0.0:
				c.y = 0.0
				c.vy *= -0.3
				c.vx *= 0.6
		for i in range(torn.size() - 1, -1, -1):
			var l: Dictionary = torn[i]
			l.life -= dt
			if l.life <= 0.0:
				torn.remove_at(i)
			l.vy += 160.0 * dt
			l.vx -= l.vx * 2.5 * dt
			l.vy -= l.vy * 2.0 * dt
			l.x += l.vx * dt + MATH.sin(l.fl) * 20.0 * dt
			l.y += l.vy * dt
			l.a += l.va * dt
			l.fl += l.vf * dt
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var k := 1.0 - MATH.smooth(1.15, 1.35, t)
		for x in range(-5, 6):
			p.dot(x, 0, S[0] if absi(x) < 3 else S[1], k * (1.0 - absi(x) / 7.0))
		for s in spots:
			var a := (1.0 - MATH.smooth(0.25, 0.6, t - float(s.t0))) * (1.0 - MATH.smooth(1.2, 1.35, t))
			for x in range(int(floor(float(s.x) - float(s.w))), int(ceil(float(s.x) + float(s.w))) + 1):
				p.dot(x, 0, C[6] if t - float(s.t0) < 0.1 else C[4], a)
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var pts := SELF.pose(t)
		if t > LASH + 0.04 and t < SELF.CRACK + 0.1:
			var age := MATH.clamp((t - SELF.CRACK + 0.02) / 0.12)
			var hist := []
			for k in 12:
				hist.append(SELF.pose(t - k * 0.0045))
			for k in 6:
				SELF.haze(p, [hist[k][N], hist[k + 1][N], hist[k + 1][N - 12], hist[k][N - 12]], C[6] if k < 2 else C[5], 0.4 * (1.0 - k / 6.0) * (1.0 - age))
			var i := N - 12
			while i <= N:
				var q := float(N - i) / 12.0
				var col: int = COLOR.WHITE if q < 0.1 else (C[7] if q < 0.3 else (C[6] if q < 0.55 else (C[5] if q < 0.8 else C[4])))
				var ln := int(MATH.jround(11.0 * (1.0 - q * 0.6)))
				for k in ln:
					var kA: Array = hist[k][i]
					var kB: Array = hist[k + 1][i]
					p.line(kA[0], kA[1], kB[0], kB[1], COLOR.WHITE if k < 2 and q < 0.1 else col, (1.0 - age) * (1.0 if k < ln * 0.5 else 2.0 * (1.0 - k / float(ln))))
				i += 2
			var h0: Array = hist[0][N]
			var h6: Array = hist[6][N]
			p.glow_line(h0[0], h0[1], h6[0], h6[1], 14, C[5], 0.35 * (1.0 - age))
		SELF.vine(p, pts, C)
		SELF.thorn_rows(p, pts, T, C, t)
		var lk := MATH.smooth(LASH, SELF.CRACK, t) * (1.0 - MATH.smooth(SELF.CRACK, SELF.CRACK + 0.35, t))
		if lk > 0.0:
			var i := 6
			while i <= N:
				p.glow(pts[i][0], pts[i][1], 12, C[5], 0.18 * lk)
				i += 6
		var e := t - SELF.CRACK
		if e >= 0.0 and e < 0.12:
			var tip: Array = pts[N]
			var x: float = tip[0]
			var y: float = tip[1]
			var k := 1.0 - e / 0.12
			for j in 7:
				var a := (float(j) / 7.0) * MATH.TAU + 0.3
				var r0 := 4.0 + 10.0 * (1.0 - k)
				var r1 := r0 + 5.0 * k
				p.line(x + MATH.cos(a) * r0, y + MATH.sin(a) * r0, x + MATH.cos(a) * r1, y + MATH.sin(a) * r1, COLOR.WHITE if k > 0.5 else C[6])
			p.ring(x, y, 3.0 + 8.0 * (1.0 - k), 1, C[7], k)
			SIM.sparkle(p, x, y, 7.0 * k, C[7], C[5], 0.4)
		for c in chips:
			LIB.draw_rock(p, c.x, c.y, c.s, c.a, c.pts, S, minf(1.0, c.life / 0.25))
		for l in torn:
			LIB.draw_leaf(p, l.x, l.y, 6, 2, l.a, l.fl, [C[1], C[3], C[5], C[6]], minf(1.0, l.life / 0.3))
		drops.draw(p, C)
		ps.draw(p, "front")
		lights.draw(p)
