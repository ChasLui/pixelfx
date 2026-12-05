const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

const META := {
	name = "Blunt hit",
	desc = "A heavy, soft thud: a white-hot lumpy blob cools to cream in a warm pool of light, inked wedges jab out and snap back, a squashed ring of dust puffs swells and drifts, clods drop.",
	tags = ["impact", "hit", "blunt", "punch", "club", "thump", "dust", "comic", "one-shot"],
	size = Vector2i(128, 88),
	origin = Vector2i(64, 72),
	duration = 0.9,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#1d1620", "#4a3a3c", "#7d6a66", "#b09c90", "#dccab4", "#f6ead2", "#ffffff"],
		warm = "#ffc98a",
		dust = "#b7a8a6",
		clod = "#6e5a5a",
		height = 22,
		seed = 9,
	},
}

static func lump(r: float, a: float, ph: float) -> float:
	return r * (1.0 + 0.15 * M.sin(5.0 * a + ph) + 0.08 * M.sin(9.0 * a + ph * 2.3))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/blunt-hit.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/impacts/_lib.gd")

	var C_: Array
	var WARM: int
	var DUST: int
	var st: Dictionary
	var R
	var X := 0.0
	var Y: float
	var PH: float
	var ps
	var bits
	var lights
	var wedges := []
	var puffs := []
	var kicks := []
	var _pf_arr := PackedFloat64Array()
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		Y = -float(o.height)
		PH = R.range(0, M.TAU)
		WARM = C.hex(o.warm)
		DUST = C.hex(o.dust)
		st = LIB.stone(o.clod)
		var floor := func(_x) -> float: return 0.0
		lights = SIM.Lights.new()
		bits = SIM.Bits.new({ ground = floor })
		lights.add(X, Y, 48, WARM, 0.6, 0.4)
		lights.add(X, Y, 16, C.WHITE, 0.6, 0.07)
		lights.add(X, -2, 36, WARM, 0.25, 0.4)
		for i in 9:
			wedges.append({
				a = (float(i) / 9) * M.TAU + R.range(-0.2, 0.2),
				len = R.range(6, 15),
				w = R.range(3.2, 5),
				r0 = R.range(13, 16),
				t0 = R.range(0.015, 0.04),
				out = R.range(0.04, 0.06),
				back = R.range(0.09, 0.14),
			})
		for i in 30:
			var a: float = (float(i) / 30) * M.TAU + R.range(-0.12, 0.12)
			var side: float = absf(M.cos(a))
			var v: float = R.range(40, 140) * (0.6 + 0.5 * side)
			puffs.append({
				x = X + M.cos(a) * 9,
				y = Y + M.sin(a) * 6,
				vx = M.cos(a) * v,
				vy = M.sin(a) * v * 0.5,
				r = R.range(2.4, 6.2) * (0.75 + 0.35 * side),
				life = R.range(0.35, 0.85),
				max = 0.0,
				t0 = R.range(0.03, 0.1),
				lift = R.range(4, 16),
			})
		for i in 5:
			puffs.append({
				x = X + R.range(-6, 6),
				y = Y - R.range(3, 6),
				vx = R.range(-30, 30),
				vy = -R.range(20, 45),
				r = R.range(3.5, 5.5),
				life = R.range(0.6, 0.85),
				max = 0.0,
				t0 = R.range(0.05, 0.1),
				lift = R.range(14, 24),
			})
		for q in puffs:
			q.max = q.life
		for i in 5:
			var s: int = R.sign_r()
			var a: float = -PI / 2 + s * R.range(0.5, 1.3)
			var v: float = R.range(70, 140)
			bits.add({
				kind = SIM.B.CHUNK,
				x = X + s * R.range(4, 8),
				y = Y + R.range(-3, 3),
				vx = M.cos(a) * v,
				vy = M.sin(a) * v,
				g = 1,
				drag = 0.6,
				bounce = 0.28,
				life = R.range(0.65, 0.85),
				a = R.range(0, M.TAU),
				va = s * R.range(8, 16),
				s = 2 if R.chance(0.4) else 1,
				pts = LIB.rockShape(R),
				pvy = 0,
			})

	func update(dt: float) -> void:
		t += dt
		for q in puffs:
			if t < q.t0:
				continue
			q.life -= dt
			q.vx -= q.vx * 4.5 * dt
			q.vy -= q.vy * 4.5 * dt + q.lift * dt
			q.x += q.vx * dt
			q.y += q.vy * dt
		for b in bits.list:
			b.pvy = b.vy
		bits.update(dt)
		for b in bits.list:
			if b.pvy > 60 and b.vy <= 0:
				for i in 2:
					kicks.append({ x = b.x, y = -1, vx = R.sign_r() * R.range(8, 22), vy = -R.range(3, 10), r = R.range(1.2, 2), life = 0.4, max = 0.4, t0 = 0.0 })
				b.pvy = 0
		for q in kicks:
			q.life -= dt
			q.vx -= q.vx * 4 * dt
			q.vy -= q.vy * 4 * dt
			q.x += q.vx * dt
			q.y += q.vy * dt
		lights.update(dt)

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var np := puffs.size() + kicks.size()
		var drew_puffs := false
		if np > 0 and not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat_bp = p._get_nat()
			if nat_bp != null:
				if _pf_arr.size() < np * 6:
					_pf_arr.resize(np * 6)
				var pi_i := 0
				for q in puffs:
					_pf_arr[pi_i * 6 + 0] = float(q.x)
					_pf_arr[pi_i * 6 + 1] = float(q.y)
					_pf_arr[pi_i * 6 + 2] = float(q.r)
					_pf_arr[pi_i * 6 + 3] = float(q.life)
					_pf_arr[pi_i * 6 + 4] = float(q.max)
					_pf_arr[pi_i * 6 + 5] = float(q.t0)
					pi_i += 1
				for q in kicks:
					_pf_arr[pi_i * 6 + 0] = float(q.x)
					_pf_arr[pi_i * 6 + 1] = float(q.y)
					_pf_arr[pi_i * 6 + 2] = float(q.r)
					_pf_arr[pi_i * 6 + 3] = float(q.life)
					_pf_arr[pi_i * 6 + 4] = float(q.max)
					_pf_arr[pi_i * 6 + 5] = float(q.t0)
					pi_i += 1
				var c_p: int = C.mix(DUST, WARM, M.clamp(1 - (t - 0.03) / 0.25) * 0.55)
				var c_lit: int = C.mix(c_p, C.WHITE, 0.55)
				nat_bp.impacts_blunt_puffs(p.C, _pf_arr, PackedInt32Array([np, p.w, p.h, p.ox, p.oy, c_p, c_lit]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, t]))
				drew_puffs = true
		if not drew_puffs:
			var all: Array = []
			for q in puffs:
				all.append(q)
			for q in kicks:
				all.append(q)
			for q in all:
				var k: float = q.life / q.max
				if t < q.t0 or k <= 0:
					continue
				var r: float = q.r * (0.7 + (1 - k) * 0.85)
				var a: float = M.pow(k, 1.25) * minf(1.0, (t - q.t0) / 0.03)
				var c: int = C.mix(DUST, WARM, M.clamp(1 - (t - 0.03) / 0.25) * 0.55)
				var ca := func(d: float, _ang: float) -> float: return 0.58 * a * (1 - d * d * 0.75)
				p.disc(q.x, q.y, r, c, ca)
				var cb := func(d: float, _ang: float) -> float: return 0.48 * a * (1 - d * d)
				p.disc(q.x - r * 0.22, q.y - r * 0.32, r * 0.58, C.mix(c, C.WHITE, 0.55), cb)
		for b in bits.list:
			LIB.rock(p, b, st)
		if t < 0.058:
			var f: int = 0 if t < 0.025 else 1
			var R0: float = 13.5 if f else 11.5
			var ph: float = PH + f * 0.6
			p.shade(X - R0 * 1.4, Y - R0 * 1.4, X + R0 * 1.4, Y + R0 * 1.4, func(x: float, y: float, _out) -> int:
				var dx: float = x - X
				var dy: float = (y - Y) * (1.25 if f else 1.1)
				var d: float = sqrt(dx * dx + dy * dy)
				var ro: float = SELF.lump(R0, M.atan2(dy, dx), ph)
				if d > ro:
					return 0
				var q: float = d / ro
				if f == 0:
					return C.WHITE if q < 0.55 else (C_[5] if q < 0.86 else C_[4])
				return C.WHITE if q < 0.3 else (C_[5] if q < 0.72 else (C_[4] if q < 0.9 else C_[3])))
		for w in wedges:
			var u: float = t - w.t0
			if u < 0 or u > w.out + w.back:
				continue
			var s: float = M.ease("outCubic", u / w.out) if u < w.out else 1.0 - M.ease("inQuad", (u - w.out) / w.back)
			var L: float = w.len * s
			if L < 1.5:
				continue
			var ca: float = M.cos(w.a)
			var sa: float = M.sin(w.a)
			var r0: float = w.r0 + 2 * s
			var hw: float = (w.w * (0.6 + 0.4 * s)) / 2
			var tipx: float = X + ca * r0
			var tipy: float = Y + sa * r0
			var endx: float = X + ca * (r0 + L)
			var endy: float = Y + sa * (r0 + L)
			var nx: float = -sa * hw
			var ny: float = ca * hw
			var wedge := func(g: float) -> Array:
				return [[tipx - ca * g, tipy - sa * g], [endx + nx * (1 + g * 0.45) + ca * g, endy + ny * (1 + g * 0.45) + sa * g], [endx - nx * (1 + g * 0.45) + ca * g, endy - ny * (1 + g * 0.45) + sa * g]]
			p.poly(wedge.call(1), C_[1])
			p.poly(wedge.call(0), C.WHITE if u < w.out + 0.02 else C_[5])
		var pop: float = M.exp(-t / 0.06)
		if pop > 0.02:
			p.glow(X, Y, 28, WARM, 0.5 * pop)
		lights.draw(p)
