extends RefCounted

const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

const META := {
	name = "Mana burst",
	desc = "Energy rushes into a point and blows out in a white flash and rings, flinging glowing runes that flare and pop into sparks one after another.",
	tags = ["arcane", "burst", "mana", "rune", "nova", "magic", "ground", "one-shot"],
	size = Vector2i(208, 150),
	origin = Vector2i(104, 124),
	duration = 1.8,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
		seed = 9,
	},
}

const CY := -28.0
const GATHER := 0.22
const N := 9

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/arcane/_lib.gd")

	const CY := -28.0
	const GATHER := 0.22
	const N := 9

	var F: Array
	var R: RNG.Rng
	var ps
	var lights
	var runes := []
	var pops := []
	var t := 0.0
	var released := false

	func _init(o: Dictionary) -> void:
		F = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, ground = func(_x) -> float: return 0.0, sparks = [C.WHITE, F[6], F[5], F[4]] })
		lights = SIM.Lights.new()
		for i in N:
			var a: float = (float(i) / N) * M.TAU + R.range(-0.25, 0.25) - PI / 2.0
			var sp := R.range(150, 210)
			var vx := M.cos(a) * sp
			var vy := M.sin(a) * sp * (0.42 if M.sin(a) > 0 else 0.85)
			var pop := GATHER + 0.42 + i * 0.065 + R.range(0, 0.05)
			var ph := R.range(0, M.TAU)
			runes.append({ g = i, x = 0.0, y = CY, vx = vx, vy = vy, pop = pop, popped = false, ph = ph })

	func update(dt: float) -> void:
		t += dt
		if t < GATHER - 0.03:
			for _i in 2:
				var a := R.range(0, M.TAU)
				var D := R.range(24, 52)
				var T := R.range(0.12, 0.18)
				var v := (D * 3.0) / (M.exp(3.0 * T) - 1.0)
				var x := M.cos(a) * D
				var y := minf(-2.0, CY + M.sin(a) * D * 0.85)
				var l := sqrt(x * x + (y - CY) * (y - CY))
				if l == 0.0:
					l = 1.0
				ps.spawn(SIM.P.STREAK, x, y, (-x / l) * v, ((CY - y) / l) * v, T, F[6] if R.chance(0.5) else F[5])
		if t >= GATHER and not released:
			released = true
			lights.add(0, CY - 12, 96.0, F[5], 1.0, 0.5)
			lights.add(0, CY, 40.0, C.WHITE, 0.9, 0.1)
			for _i in 96:
				var a := R.range(0, M.TAU)
				var sp := R.range(100, 250)
				var dn := 0.45 if M.sin(a) > 0 else 1.0
				var kind: int = SIM.P.MOTE if R.chance(0.65) else SIM.P.STAR
				var life := R.range(0.25, 0.55)
				var col = R.pick([C.WHITE, F[6], F[5]])
				var sz := R.range(0.8, 1.8)
				ps.spawn(kind, 0, CY, M.cos(a) * sp, M.sin(a) * sp * dn, life, col, sz)
			for _i in 20:
				var a := R.range(0, M.TAU)
				var sp := R.range(130, 280)
				ps.spawn(SIM.P.SPARK, 0, CY, M.cos(a) * sp, M.sin(a) * sp, R.range(0.2, 0.45))
		if released:
			for r in runes:
				if r.popped:
					continue
				r.vx -= r.vx * 4.2 * dt
				r.vy -= r.vy * 4.2 * dt + 8.0 * dt
				r.x += r.vx * dt
				r.y += r.vy * dt
				if R.chance(0.35):
					ps.spawn(SIM.P.MOTE, r.x + R.range(-1.5, 1.5), r.y, r.vx * 0.2 + R.range(-10, 10), r.vy * 0.2 - R.range(5, 25), R.range(0.2, 0.4), F[5], 0.5)
				if t >= r.pop:
					r.popped = true
					pops.append({ t = t, x = r.x, y = r.y })
					lights.add(r.x, r.y, 34.0, F[5], 0.9, 0.22)
					lights.add(r.x, r.y, 12.0, C.WHITE, 0.8, 0.06)
					for _i in 9:
						var a := R.range(0, M.TAU)
						var sp := R.range(70, 200)
						ps.spawn(SIM.P.SPARK, r.x, r.y, M.cos(a) * sp, M.sin(a) * sp - 40.0, R.range(0.15, 0.4))
					for i in 5:
						var a := R.range(0, M.TAU)
						var sp := R.range(20, 80)
						var kind: int = SIM.P.STAR if i % 2 else SIM.P.MOTE
						var life := R.range(0.3, 0.6)
						var col = R.pick([C.WHITE, F[6]])
						var sz := R.range(0.8, 1.6)
						ps.spawn(kind, r.x, r.y, M.cos(a) * sp, M.sin(a) * sp - 20.0, life, col, sz)
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, _t2: float, _o: Dictionary) -> void:
		var k := 0.4 * (t / GATHER) if t < GATHER else maxf(0.0, 1.0 - (t - GATHER) / 1.1)
		if k > 0:
			p.glow(0, -1, 50.0, F[4], 0.3 * k)

	func draw(p, _t2: float, _o: Dictionary) -> void:
		if t < GATHER:
			var k := t / GATHER
			var r := 1.0 + 3.5 * k * k
			p.circle(0, CY, r + 1.2, F[4])
			p.circle(0, CY, r, F[6])
			p.circle(0, CY, r * 0.5, C.WHITE)
			p.glow(0, CY, 10.0 + 20.0 * k, F[5], 0.4 + 0.4 * k)
			var q := M.clamp((t - GATHER * 0.35) / (GATHER * 0.65))
			if q > 0 and q < 1:
				p.ring(0, CY, r + 2.0 + 16.0 * (1.0 - M.ease("outCubic", q)), 1.0, C.WHITE if q > 0.6 else F[6], 1.0 - q * 0.5)
		else:
			var q := (t - GATHER) / 0.6
			if q < 1:
				var e := M.ease("outCubic", q)
				if q < 0.12:
					p.circle(0, CY, 12.0 * (1.0 - q / 0.12) + 2.0, F[5])
					p.circle(0, CY, 12.0 * (1.0 - q / 0.12), C.WHITE)
				if q < 0.32:
					SIM.flare(p, 0, CY, 30.0 * (1.0 - q / 0.32) + 4.0, 1.0 - q / 0.32, F)
				var used_nat_r := false
				if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
					var nat = p._get_nat()
					if nat != null:
						var r1 := 4.0 + 62.0 * e
						var r2 := 2.0 + 38.0 * M.ease("outCubic", minf(1.0, q * 1.4))
						nat.kfa_mana_burst_ring(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(C.WHITE if q < 0.2 else F[6])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, CY, r1, maxf(1.0, 5.0 * (1.0 - q)), r1, 1.2 - q]))
						nat.kfa_mana_burst_ring(p.C, PackedInt32Array([p.w, p.h, p.ox, p.oy, int(F[5])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, CY, r2, maxf(1.0, 2.0 * (1.0 - q)), 40.0, 1.0 - q]))
						used_nat_r = true
				if not used_nat_r:
					p.ring(0, CY, 4.0 + 62.0 * e, maxf(1.0, 5.0 * (1.0 - q)), C.WHITE if q < 0.2 else F[6], func(_v: float, ang: float) -> float: return 0.0 if CY + M.sin(ang) * (4.0 + 62.0 * e) > 0 else 1.2 - q)
					p.ring(0, CY, 2.0 + 38.0 * M.ease("outCubic", minf(1.0, q * 1.4)), maxf(1.0, 2.0 * (1.0 - q)), F[5], func(_v: float, ang: float) -> float: return 0.0 if CY + M.sin(ang) * 40.0 > 0 else 1.0 - q)
				p.glow(0, CY, 60.0 * (0.4 + 0.6 * e), F[5], 0.9 * (1.0 - q))
		for r in runes:
			if not released or r.popped:
				continue
			var left: float = r.pop - t
			var hot: bool = t - GATHER < 0.08 or left < 0.06
			var bob := M.sin(t * 9.0 + r.ph) * 0.6
			LIB.sigil(p, r.g, r.x, r.y + bob, C.WHITE if hot else F[6], 1.0, F[4] if hot else F[3])
			p.glow(r.x, r.y + bob, 10.0, F[5], 0.7 if hot else 0.35)
			if left < 0.06:
				SIM.sparkle(p, r.x, r.y + bob, 3.0 + 4.0 * (1.0 - left / 0.06), F[6], F[5], 0.5)
		for q in pops:
			var k: float = (t - q.t) / 0.32
			if k >= 1:
				continue
			if k < 0.35:
				SIM.flare(p, q.x, q.y, 11.0 * (1.0 - k / 0.35) + 2.0, 1.0 - k / 0.35, F)
			p.ring(q.x, q.y, 2.0 + 11.0 * M.ease("outCubic", k), maxf(1.0, 2.0 * (1.0 - k)), C.WHITE if k < 0.3 else F[6], 1.15 - k)
		ps.draw(p)
		lights.draw(p)
