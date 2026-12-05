const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Chest open",
	desc = "A banded chest rattles with gold light leaking from its seam, the lid kicks open, rays fan up, and coins and gems arc out, bounce, glint and get collected.",
	tags = ["pickup", "chest", "treasure", "loot", "reward", "gold", "one-shot"],
	size = Vector2i(176, 112),
	origin = Vector2i(88, 96),
	duration = 4.6,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1e1206", "#4a2c08", "#86520c", "#c48412", "#f0b424", "#ffe066", "#fff6c4", "#ffffff"],
		wood = ["#110a10", "#24131a", "#3a1f1f", "#552d24", "#73402c", "#925737", "#b07246"],
		coins = 12,
		seed = 3,
	},
}

static var GEMS := [
	C.ramp(["#2a0612", "#6e0f2a", "#b81c3c", "#f0405a", "#ff8a96", "#ffd2d6"]),
	C.ramp(["#06200f", "#0f4a26", "#1a8040", "#34c060", "#8af0a0", "#d8ffe0"]),
	C.ramp(["#0a1030", "#142a70", "#2050c0", "#3a8cf0", "#8ccaff", "#dcf0ff"]),
	C.ramp(["#1a0a2a", "#3e1466", "#6a28a8", "#a050e0", "#d09cff", "#f0e0ff"]),
]

const T_OPEN := 0.8
const T_COLLECT := 2.55
const T_POOF := 3.3
const RATTLES := [[0.1, 0.4], [0.32, 0.62], [0.5, 0.8], [0.64, 1.0]]
const HW := 12.0
const FH := 9.0
const CS := 0.94
const SN := 0.34
const HB := FH / CS
const LA := 6.0
const LB := 5.5
const STRAPS := [-9, 7]

static var L = LIB.Layer.new(40, 44)
static var IL = LIB.Layer.new(16, 16)
static var IRON := C.ramp(["#0e0d16", "#1d1c28", "#2f2e3e", "#474658", "#6a6a7e", "#9898ac"])
static var DUST_COL: int = C.hex("#5e5068")

static func lid_rows(th: float) -> Array:
	var best := {}
	var ct := M.cos(th)
	var st := M.sin(th)
	var i := 0
	while i <= 260:
		var al: float = (i / 260.0) * PI
		var dz: float = LA + LA * M.cos(al)
		var dy: float = LB * M.sin(al)
		var z: float = -LA + dz * ct - dy * st
		var y: float = HB + dz * st + dy * ct
		if y >= HB - 0.05:
			var nz: float = M.cos(al) / LA
			var ny: float = M.sin(al) / LB
			var nl: float = sqrt(nz * nz + ny * ny)
			nz /= nl
			ny /= nl
			var Nz: float = nz * ct - ny * st
			var Ny: float = nz * st + ny * ct
			var v: float = y * CS + (LA - z) * SN
			var dep: float = z * CS + y * SN
			var row := int(floor(-v))
			var cur = best.get(row)
			if cur == null or dep > cur.dep:
				best[row] = { row = row, al = al, dep = dep, out = (Nz * CS + Ny * SN > 0.0), lit = (Ny * 0.95 + Nz * 0.3 - 0.2), seq = i }
		i += 1
	var rows := []
	for k in best:
		rows.append(best[k])
	rows.sort_custom(func(a, b) -> bool:
		if a.row != b.row:
			return a.row < b.row
		return a.seq < b.seq)
	var hi = null
	for r in rows:
		if r.out and (hi == null or r.lit > hi.lit):
			hi = r
	if hi != null and hi.lit > 0.5:
		hi.crest = true
	for s in [PI / 3.0, (2.0 * PI) / 3.0]:
		var k = null
		for r in rows:
			if k == null or absf(r.al - s) < absf(k.al - s):
				k = r
		if k != null and absf(k.al - s) < 0.4:
			k.seam = true
	return rows

static func tone(R: Array, l: float, steps: Array) -> int:
	var idx: int = 0 if l > 0.6 else (1 if l > 0.25 else (2 if l > -0.1 else (3 if l > -0.45 else 4)))
	return R[steps[idx]]

static func heat(k: float, g: float, C8: Array) -> int:
	return C8[clampi(int(M.jround(k + g * 2.2)), 0, 7)]

static func paint_hoard(C8: Array, W: Array, g: float) -> void:
	var y := -13
	while y <= -10:
		var x := -12
		while x < 12:
			var h: float = RNG.rand(x, y, 7)
			var k: int = 5 if h < 0.18 else (4 if h < 0.55 else 3)
			var cc: int = W[2] if y == -13 and absf(x + 0.5) > 9.0 else heat(k - (1 if y == -13 else 0), g, C8)
			L.set_px(x, y, cc)
			x += 1
		y += 1
	var x2 := -9
	while x2 < 9:
		var top: int = -13 - int(M.jround(2.2 * M.pow(M.cos(((x2 + 0.5) / 10.0) * (PI / 2.0)), 1.4)))
		var yy := top
		while yy < -13:
			L.set_px(x2, yy, heat(5.0 if yy == top else 4.0 + (1.0 if RNG.rand(x2, yy, 3) < 0.3 else 0.0), g, C8))
			yy += 1
		x2 += 1

static func paint_lid(C8: Array, W: Array, th: float, g: float) -> void:
	var rows := lid_rows(th)
	var top: int = rows[0].row if rows.size() > 0 else 0
	for r in rows:
		var u: float = r.al
		var x := -12
		while x < 12:
			var strap: bool = false
			var left: bool = false
			for s in STRAPS:
				if x == s or x == s + 1:
					strap = true
				if x == s:
					left = true
			var side: float = (x + HW + 0.5) / (2.0 * HW)
			var corner: bool = x == -12 or x == 11
			var cc := 0
			if r.out:
				if r.row == top and corner and th < 0.6:
					x += 1
					continue
				var l: float = r.lit + 0.2 - side * 0.35 - (0.45 if r.row == top else 0.0)
				if u < 0.3 or (u < 0.55 and x >= -2 and x <= 1):
					cc = tone(C8, l + (0.15 if x >= -2 and x <= 1 else 0.1), [6, 5, 5, 4, 3])
				elif corner:
					cc = IRON[4] if x < 0 else IRON[2]
				elif strap:
					cc = tone(IRON, l + (0.3 if left else -0.3), [5, 4, 3, 2, 1])
				elif r.get("seam", false):
					cc = W[0]
				else:
					cc = W[6] if r.get("crest", false) and side < 0.62 else tone(W, l, [5, 4, 3, 2, 1])
					if RNG.rand(x >> 1, int(M.jround(u * 6.0)), 11) < 0.2:
						cc = W[maxi(0, W.find(cc) - 1)]
			else:
				var k: float = g * M.pow(u / PI, 1.3)
				if u < 0.3:
					cc = heat(1.0, g, C8)
				elif r.get("seam", false):
					cc = W[0]
				else:
					cc = C.mix(W[4], C8[5], 0.3) if k > 0.6 else (W[3] if k > 0.35 else (W[2] if k > 0.15 else W[1]))
				if corner:
					cc = W[0]
			L.set_px(x, r.row, cc)
			x += 1

static func paint_front(C8: Array, W: Array, g: float) -> void:
	var y := -9
	while y <= -1:
		var x := -12
		while x < 12:
			var side: float = (x + HW + 0.5) / (2.0 * HW)
			var cc := 0
			if y == -9:
				cc = C8[6] if side < 0.3 else (C8[5] if side < 0.7 else C8[4])
			elif y == -1:
				cc = W[1]
			elif y == -5:
				cc = W[0]
			else:
				var is_top: bool = y == -8 or y == -4
				var is_bot: bool = y == -6 or y == -2
				cc = W[(4 if side < 0.45 else 3) if is_top else (2 if is_bot else 3)]
				if not is_top and RNG.rand(x >> 1, y, 5) < 0.2:
					cc = W[1 if is_bot else 2]
			if x == -12:
				cc = C8[5] if y == -9 else IRON[4]
			if x == 11:
				cc = C8[3] if y == -9 else IRON[2]
			for s in STRAPS:
				if x == s and y > -9:
					cc = IRON[5] if y == -7 or y == -3 else IRON[4]
				if x == s + 1 and y > -9:
					cc = IRON[2]
			L.set_px(x, y, cc)
			x += 1
		y += 1
	y = -9
	while y <= -4:
		var x := -2
		while x <= 1:
			L.set_px(x, y, C8[3] if x == 1 or y == -4 else (C8[7] if x == -2 and y == -9 else C8[5]))
			x += 1
		y += 1
	var kh: int = W[0] if g < 0.15 else (C8[4] if g < 0.4 else (C8[6] if g < 0.7 else C.WHITE))
	L.set_px(-1, -7, kh)
	L.set_px(0, -7, kh)
	L.set_px(-1, -6, kh)
	L.set_px(0, -6, C.scale(kh, 0.85))

static func paint_chest(C8: Array, W: Array, th: float, g: float) -> void:
	var nat = LIB.PX.native()
	if nat != null:
		nat.pickups_chest_paint(L.f.color, LIB._pi32(C8), LIB._pi32(W), LIB._pi32(IRON), PackedInt32Array([int(L.f.w), int(L.f.h), int(L.f.ox), int(L.f.oy)]), PackedFloat64Array([th, g]))
		return
	if th > 1.2:
		paint_lid(C8, W, th, g)
		paint_hoard(C8, W, g)
	else:
		paint_hoard(C8, W, g)
		paint_lid(C8, W, th, g)
	paint_front(C8, W, g)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/pickups/chest-open.gd")
	const LIB = preload("res://addons/pixelfx/fx/pickups/_lib.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var C8: Array
	var W: Array
	var R
	var ps
	var lights
	var dust
	var loot: Array = []
	var rings: Array = []
	var bits: Array = []
	var rays: Array = []
	var t := 0.0
	var opened := false
	var poofed := false

	func _init(o: Dictionary) -> void:
		C8 = LIB.fit(o.palette, 8)
		W = LIB.fit(o.wood, 7)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C8[7], C8[6], C8[5], C8[4]], haze = C8[4] })
		lights = SIM.Lights.new()
		dust = SIM.Particles.new({ rng = R, sparks = [C8[5], C8[5], C8[4], C8[3]] })
		var i := 0
		while i < 9:
			var u: float = (i / 8.0) * 2.0 - 1.0
			rays.append({ a = u * 1.05 + R.range(-0.06, 0.06), len = R.range(46, 64) * (1.2 - 0.4 * absf(u)), w = R.range(0.035, 0.08), d = R.range(0, 0.06), f = R.range(5, 10), ph = R.range(0, M.TAU) })
			i += 1
		var n: int = o.coins
		i = 0
		while i < n + 4:
			var gem: bool = i >= n
			var s: float = 1.0 if i % 2 else -1.0
			var a: float = s * R.range(0.1, 0.5)
			var sp: float = R.range(190, 270)
			loot.append({
				gem = gem,
				G = SELF.GEMS[(i - n) % SELF.GEMS.size()] if gem else null,
				x = R.range(-7, 7),
				y = -12.0,
				vx = M.sin(a) * sp,
				vy = -M.cos(a) * sp,
				t0 = SELF.T_OPEN + 0.03 + R.range(0, 0.2),
				up = false,
				rest = false,
				r = 2.6 if gem else 3.0,
				ax = R.range(-0.6, 0.6),
				spin = R.range(0, M.TAU),
				vs = R.sign_r() * R.range(14, 24),
				settle = 0.0,
				ph = R.next(),
				pop = 0.0,
				gone = false,
			})
			i += 1
		var order := []
		for idx in loot.size():
			order.append(idx)
		order.sort_custom(func(a, b) -> bool:
			var da: float = absf(loot[b].vx) - absf(loot[a].vx)
			if da != 0.0:
				return da < 0.0
			return a < b)
		var k := 0
		while k < order.size():
			loot[order[k]].pop = SELF.T_COLLECT + k * 0.04 + R.range(0, 0.02)
			k += 1

	func inner() -> float:
		if t < SELF.T_OPEN:
			var k: float = 0.1 + 0.45 * M.smooth(0, SELF.T_OPEN, t) + 0.5 * M.smooth(SELF.T_OPEN - 0.14, SELF.T_OPEN, t)
			for rr in SELF.RATTLES:
				if t > rr[0]:
					k += 0.45 * rr[1] * M.exp(-(t - rr[0]) * 9.0)
			return k
		return (0.62 + 0.3 * M.exp(-(t - SELF.T_OPEN) * 5.0)) * (1.0 - M.smooth(SELF.T_COLLECT - 0.3, SELF.T_POOF, t)) + 0.05 * M.sin(t * 9.0)

	func ray_k(r: Dictionary) -> float:
		var u: float = t - SELF.T_OPEN - r.d
		if u < 0.0:
			return 0.0
		return M.ease("outCubic", M.clamp(u / 0.1)) * (1.0 - M.smooth(1.0, 2.1, u)) * (0.72 + 0.28 * M.sin(t * r.f + r.ph))

	func shake() -> Dictionary:
		var dx := 0.0
		var hop := 0.0
		var lid := 0.0
		for rr in SELF.RATTLES:
			var u: float = t - rr[0]
			if u < 0.0 or u > 0.18:
				continue
			var e: float = 1.0 - u / 0.18
			dx += M.sin(u * 90.0) * 1.6 * rr[1] * e
			if u < 0.06 and rr[1] > 0.5:
				hop = 1.0
			lid = maxf(lid, maxf(0.0, M.sin(u * 38.0)) * 0.13 * rr[1] * e)
		if t >= SELF.T_OPEN and t < SELF.T_OPEN + 0.08:
			hop = 1.0
		var strain: float = M.smooth(SELF.T_OPEN - 0.14, SELF.T_OPEN, t)
		if t < SELF.T_OPEN:
			lid = maxf(lid, 0.07 * strain)
			if strain > 0.2:
				dx += (1.0 if int(floor(t * 60.0)) % 2 else -1.0) * 0.6
		return { dx = M.jround(dx), hop = hop, lid = lid }

	func lid_angle(lid: float) -> float:
		if t < SELF.T_OPEN:
			return lid
		var u: float = t - SELF.T_OPEN
		var w := 30.0
		var z := 0.55
		var wd: float = w * sqrt(1.0 - z * z)
		return 1.98 * (1.0 - M.exp(-z * w * u) * (M.cos(wd * u) + ((z * w) / wd) * M.sin(wd * u)))

	func update(dt: float) -> void:
		t += dt
		var g: float = inner()
		for rr in SELF.RATTLES:
			if rr[1] > 0.5 and t - dt < rr[0] + 0.05 and t >= rr[0] + 0.05:
				var i := 0
				while i < 4:
					var sd: float = 1.0 if i % 2 else -1.0
					ps.spawn(SIM.P.DUST, sd * R.range(9, 13), -1.0, sd * R.range(20, 50), -R.range(2, 8), R.range(0.3, 0.5), SELF.DUST_COL, R.range(1.2, 2.2) * rr[1])
					i += 1
		if t < SELF.T_OPEN and R.chance(g * 0.08):
			var x: float = R.range(-11, 11)
			var vy: float = -R.range(8, 30)
			var life: float = R.range(0.3, 0.6)
			var col: int = C8[6] if R.chance(0.5) else C8[5]
			ps.spawn(SIM.P.STAR, x, -10.0, x * 1.5, vy, life, col, R.range(0.4, 1.2))
		if not opened and t >= SELF.T_OPEN:
			opened = true
			lights.add(0, -18, 64, C8[5], 0.45, 0.7)
			lights.add(0, -16, 22, C.WHITE, 0.35, 0.1)
			var i := 0
			while i < 7:
				var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
				var sp: float = R.range(120, 260)
				ps.spawn(SIM.P.SPARK, R.range(-8, 8), -13.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.12, 0.26))
				i += 1
			i = 0
			while i < 8:
				var s: int = R.sign_r()
				ps.spawn(SIM.P.DUST, s * R.range(10, 14), -1.0, s * R.range(30, 80), -R.range(2, 10), R.range(0.4, 0.7), SELF.DUST_COL, R.range(1.6, 3))
				i += 1
		if t > SELF.T_OPEN and t < SELF.T_COLLECT:
			if R.chance(0.22):
				ps.spawn(SIM.P.EMBER, R.range(-9, 9), -13.0, R.range(-12, 12), -R.range(25, 60), R.range(0.8, 1.5), C8[5], R.range(0.8, 1.6))
			if R.chance(0.12):
				var a: float = R.range(-1, 1)
				var d: float = R.range(10, 40)
				ps.spawn(SIM.P.STAR, M.sin(a) * d, -12.0 - M.cos(a) * d, 0.0, -R.range(4, 12), R.range(0.3, 0.7), C.WHITE if R.chance(0.5) else C8[6], R.range(0.5, 2))
		for it in loot:
			if it.gone or t < it.t0:
				continue
			it.up = true
			if t >= it.pop + 0.13:
				it.gone = true
				var y: float = it.y - 6.0
				if it.gem:
					rings.append({ x = it.x, y = y, t0 = t })
				lights.add(it.x, y, 18, it.G[4] if it.gem else C8[5], 0.65, 0.25)
				var i := 0
				while i < 4:
					var a: float = R.range(0, M.TAU)
					var sp: float = R.range(25, 55)
					ps.spawn(SIM.P.STAR, it.x, y, M.cos(a) * sp - it.x * 0.25, M.sin(a) * sp - 20.0, R.range(0.3, 0.55), (it.G[5] if it.gem else C8[6]) if i else C.WHITE, R.range(0.6, 1.5))
					i += 1
				continue
			if it.rest:
				it.settle += dt
				it.vx -= it.vx * 9.0 * dt
				it.x = M.clamp(it.x + it.vx * dt, -74.0, 74.0)
				continue
			it.vy += 950.0 * dt
			it.x += it.vx * dt
			if absf(it.x) > 74.0:
				it.x = signf(it.x) * 74.0
				it.vx *= -0.3
			it.y += it.vy * dt
			it.spin += it.vs * dt
			var bottom: float = it.y + it.r
			if bottom >= -0.5 and it.vy > 0.0:
				it.y = -0.5 - it.r
				if it.vy > 110.0:
					ps.spawn(SIM.P.DUST, it.x, -1.0, R.range(-20, 20), -R.range(4, 12), R.range(0.25, 0.45), SELF.DUST_COL, R.range(1, 1.8))
					if it.vy > 220.0:
						var i := 0
						while i < 2:
							ps.spawn(SIM.P.SPARK, it.x, -1.0, R.range(-90, 90), -R.range(60, 140), R.range(0.1, 0.22))
							i += 1
						lights.add(it.x, -2, 9, C8[5], 0.5, 0.12)
					it.vy = -it.vy * 0.42
					it.vx *= 0.5
					it.vs *= 0.55
				else:
					it.rest = true
					it.vy = 0.0
		var ri := rings.size() - 1
		while ri >= 0:
			if t - rings[ri].t0 > 0.3:
				rings.remove_at(ri)
			ri -= 1
		if not poofed and t >= SELF.T_POOF:
			poofed = true
			lights.add(0, -12, 40, C8[5], 0.5, 0.6)
			SELF.L.begin(-20.0, -32.0)
			SELF.paint_chest(C8, W, lid_angle(0.0), 0.3)
			SELF.L.outline(W[0])
			var col: PackedInt32Array = SELF.L.f.color
			var fw: int = SELF.L.f.w
			var fox: int = SELF.L.f.ox
			var foy: int = SELF.L.f.oy
			var top := 0
			for idx in col.size():
				if col[idx] != 0:
					top = mini(top, int(floor(idx / float(fw))) + foy)
			for idx in col.size():
				if col[idx] == 0:
					continue
				var bx: int = (idx % fw) + fox
				var by: int = int(floor(idx / float(fw))) + foy
				bits.append({
					x = bx,
					y = by,
					c = col[idx],
					td = SELF.T_POOF + (float(by - top) / float(-top)) * 0.32 + RNG.rand(bx, by, 21) * 0.05,
					mote = RNG.rand(bx, by, 23) < 0.14,
					done = false,
				})
		for b in bits:
			if not b.done and t >= b.td:
				b.done = true
				if b.mote:
					dust.spawn(SIM.P.EMBER, b.x + 0.5, b.y + 0.5, R.range(-28, 28), -R.range(14, 50), R.range(0.4, 0.8), C8[5], R.range(0.5, 1.1))
		ps.update(dt)
		dust.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		if t < SELF.T_POOF + 0.2:
			LIB.blobShadow(p, 0.0, 15.0, 1.0 - M.smooth(SELF.T_POOF, SELF.T_POOF + 0.2, t))
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		var g: float = inner()
		var sh: Dictionary = shake()
		var th: float = lid_angle(sh.lid)
		var open_k: float = 1.0 if t >= SELF.T_OPEN else 0.0
		LIB.pool(p, 0.0, 0.0, 30.0 + 10.0 * g, 4.0, C8[4], (0.1 + 0.18 * open_k) * g)
		p.glow(0.0, -16.0, 24.0 + 8.0 * g, C8[4], (0.1 + 0.2 * open_k) * g)
		if t < SELF.T_POOF:
			SELF.L.begin(-20.0, -32.0)
			SELF.paint_chest(C8, W, th, minf(1.2, g))
			SELF.L.outline(W[0])
			SELF.L.draw(p, sh.dx, -sh.hop)
		else:
			for b in bits:
				if not b.done:
					p.px(b.x, b.y, C8[6] if b.td - t < 0.04 else b.c)
		if t < SELF.T_OPEN:
			p.glow_line(-11.0, -9.5 - sh.hop, 11.0, -9.5 - sh.hop, 5.0, C8[5], 0.22 * g)
			if g > 0.35 and sh.lid < 0.015:
				p.line(-10.0 + sh.dx, -10.0 - sh.hop, 9.0 + sh.dx, -10.0 - sh.hop, func(u: float, _v: float) -> int:
					return C.WHITE if absf(u - 0.5) < 0.2 else C8[6], func(u: float, _v: float) -> float:
					return (g - 0.35) * 2.2 * (1.0 - absf(u - 0.5) * 0.9))
			p.glow(sh.dx, -7.0 - sh.hop, 6.0, C8[6], 0.35 * g)
			if sh.lid > 0.015:
				var i := 0
				while i < 8:
					var x: float = -10.5 + i * 3.0 + sh.dx + (RNG.rand(i, 3) - 0.5) * 1.5
					var a: float = -PI / 2.0 + (x / 11.0) * 1.25
					var ln: float = (7.0 + RNG.rand(i, int(floor(t * 30.0)), 1) * 12.0) * minf(1.0, sh.lid / 0.05)
					var y0: float = -10.0 - sh.hop
					p.line(x, y0, x + M.cos(a) * ln, y0 + M.sin(a) * ln, func(u: float, _v: float) -> int:
						return C.WHITE if u < 0.25 else (C8[6] if u < 0.6 else C8[5]), func(u: float, _v: float) -> float:
						return 1.15 - u)
					p.glow_line(x, y0, x + M.cos(a) * ln * 0.7, y0 + M.sin(a) * ln * 0.7, 3.0, C8[5], 0.25)
					i += 1
		for r in rays:
			var k: float = ray_k(r)
			if k <= 0.01:
				continue
			var ox: float = M.sin(r.a) * 7.0
			var oy := -12.0
			var dx: float = M.sin(r.a)
			var dy: float = -M.cos(r.a)
			var ln: float = r.len * (0.88 + 0.12 * M.sin(t * r.f * 0.7 + r.ph))
			var tw: float = M.tan(r.w)
			var x1: float = ox + dx * ln
			var y1: float = oy + dy * ln
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var sp_r: int = nat.pickups_chest_ray(p.L, p._lx0, p._lx1, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(C8[6]), int(C8[5])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade * p.lightK, ox, oy, dx, dy, ln, tw, k, x1, y1]))
					if sp_r >= 0:
						var ly0_r := sp_r & 0xFFFF
						var ly1_r := sp_r >> 16
						if ly0_r < p.frame.light_y0:
							p.frame.light_y0 = ly0_r
						if ly1_r > p.frame.light_y1:
							p.frame.light_y1 = ly1_r
						p.frame.has_light = true
					continue
			p.shade(minf(ox, x1) - 8.0, minf(oy, y1) - 8.0, maxf(ox, x1) + 8.0, maxf(oy, y1) + 8.0, func(x: float, y: float, out) -> void:
				var rx: float = x - ox
				var ry: float = y - oy
				var d: float = rx * dx + ry * dy
				if d < 0.0 or d > ln:
					return
				var q: float = absf(rx * dy - ry * dx)
				var hw: float = 0.6 + d * tw
				var f: float = (1.0 - 0.35 * (q / hw)) if q < hw else 0.65 * (1.0 - (q - hw) / 1.6)
				if f <= 0.0:
					return
				out.l = C8[6] if q < hw * 0.45 else C8[5]
				out.k = k * 0.55 * f * M.pow(1.0 - d / ln, 1.4) * M.smooth(5.0, 14.0, d))
		if t >= SELF.T_OPEN and t < SELF.T_OPEN + 0.2:
			var a: float = (t - SELF.T_OPEN) / 0.2
			SIM.flare(p, 0.0, -14.0, 22.0 * M.pow(1.0 - a, 1.4), 1.0 - a, C8)
		for it in loot:
			if not it.up or it.gone:
				continue
			var pu: float = t - it.pop
			var lift: float = 6.0 * M.ease("outCubic", M.clamp(pu / 0.1)) if pu > 0.0 else 0.0
			var wh: bool = pu > 0.095
			var y: float = it.y - lift
			var ax: float = it.ax
			var spin: float = it.spin
			var flat := false
			if it.rest and not it.gem:
				var w: float = M.exp(-it.settle * 8.0) * absf(M.cos(it.settle * 22.0))
				ax = 0.0
				spin = M.acos(M.clamp(0.5 + 0.5 * w, 0.0, 1.0))
				flat = w < 0.12
				y = -1.5 - lift if flat else -it.r * M.cos(spin) - lift
			if it.y > -10.0:
				LIB.blobShadow(p, it.x, 3.0, 0.7 * (1.0 - M.clamp(-it.y / 30.0)))
			if it.gem:
				LIB.gemlet(SELF.IL, p, it.x, y, it.r, 0.4 * signf(it.vs) if it.rest else it.spin, it.G, wh)
			else:
				LIB.coin(SELF.IL, p, M.jround(it.x) + 0.5 if flat else it.x, y, it.r, ax, M.acos(0.5) if flat else spin, C8, wh, 1.0, not flat)
			p.glow(it.x, y, 9.0, it.G[4] if it.gem else C8[5], 0.26 if it.rest else 0.18)
			p.glow(it.x, y, 3.0, C.WHITE, 0.12)
			if it.rest and t < it.pop:
				var u: float = fmod(t * 0.9 + it.ph, 1.0)
				if u < 0.16:
					LIB.glint(p, it.x - 1.0, y - 1.5, 2.6 * M.sin((u / 0.16) * PI), it.G[5] if it.gem else C8[6], 0.5)
		for r in rings:
			var k: float = (t - r.t0) / 0.3
			var e: float = M.ease("outCubic", k)
			p.ring(r.x, r.y, 2.0 + 5.0 * e, 1.0, C.WHITE if k < 0.3 else C8[6], 1.15 - k)
			p.glow(r.x, r.y, 12.0, C8[5], 0.45 * (1.0 - k))
			if k < 0.5:
				LIB.glint(p, r.x, r.y, 3.4 * (1.0 - k / 0.5), C8[6], 0.55)
		ps.draw(p, "front")
		dust.draw(p)
		lights.draw(p)
