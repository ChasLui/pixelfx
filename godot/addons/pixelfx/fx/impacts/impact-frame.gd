const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")

const META := {
	name = "Impact frame",
	desc = "An anime impact: two frames of white with black burst lines rushing at the hit, two frames inverted, then the lines pull out past the edges and vanish.",
	tags = ["impact", "hit", "anime", "manga", "flash", "speed-lines", "screen", "one-shot"],
	size = Vector2i(320, 180),
	origin = Vector2i(160, 90),
	duration = 0.3,
	loop = false,
	fps = 30,
	bg = "black",
	options = {
		palette = ["#000000", "#ffffff"],
		lines = 64,
		seed = 19,
	},
}

const FRAME := 1.0 / 30.0
const W := 320
const H := 180
const OX := 160
const OY := 90

static func burst(R, n: int) -> Array:
	var out := []
	for i in n:
		var thick: bool = R.chance(0.18)
		out.append({
			a = ((i + R.range(0.1, 0.9)) / n) * M.TAU,
			inner = R.range(30, 48) if thick else R.range(18, 70),
			w = R.range(5, 8) if thick else R.range(1.2, 3.6),
		})
	return out

static func core_spikes(a: float, ph: float) -> float:
	return 10 + 6 * absf(M.sin(a * 5 + ph)) + 4 * absf(M.sin(a * 11 + ph * 2.7)) + 2 * M.sin(a * 23 + ph)

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/impact-frame.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")

	var INK: int
	var PAPER: int
	var masks: Array
	var t := 0.0

	func _init(o: Dictionary) -> void:
		var C_: Array = C.fit(o.palette, 3)
		INK = C_[0]
		PAPER = C_[2]
		var R = RNG.Rng.new(o.seed)
		var x0: int = -SELF.OX
		var y0: int = -SELF.OY
		var sets := [SELF.burst(R, o.lines), SELF.burst(R, o.lines)]
		var jit := [
			[int(M.jround(R.range(-2, 2))), int(M.jround(R.range(-1, 1)))],
			[int(M.jround(R.range(-2, 2))), int(M.jround(R.range(-1, 1)))],
		]
		var ph := [R.range(0, M.TAU), R.range(0, M.TAU), R.range(0, M.TAU), R.range(0, M.TAU)]
		masks = []
		for f in 8:
			var m := PackedByteArray()
			m.resize(SELF.W * SELF.H)
			var set: Array = sets[f % 2]
			var n: int = set.size()
			var jx: int = jit[f % 2][0] if f < 4 else 0
			var jy: int = jit[f % 2][1] if f < 4 else 0
			var reach: float = 0.0 if f < 4 else M.pow((f - 3) / 4.5, 1.5)
			var thin: float = 1.0 if f < 4 else 1.0 - (f - 3) / 5.5
			for j in SELF.H:
				for i in SELF.W:
					var X: float = x0 + i + 0.5 - jx
					var Y: float = y0 + j + 0.5 - jy
					var rho: float = sqrt(X * X + (Y * 1.35) * (Y * 1.35))
					var ang: float = M.atan2(Y * 1.35, X)
					var slot: int = int(floor(fposmod(ang, M.TAU) / (M.TAU / n)))
					var line := false
					var k := -1
					while k <= 1 and not line:
						var l: Dictionary = set[(slot + k + n) % n]
						var d: float = fposmod(ang - l.a, M.TAU)
						if d > PI:
							d = M.TAU - d
						var inner: float = l.inner + reach * 150
						var hw: float = l.w * M.clamp((rho - inner) / 40.0) * thin
						line = rho > inner and d * rho < maxf(0.5, hw)
						k += 1
					if f < 4:
						var r2: float = sqrt(X * X + (Y * 1.1) * (Y * 1.1))
						var core: float = SELF.core_spikes(M.atan2(Y * 1.1, X), ph[f]) * (0.85 if f == 0 else 1.0 + f * 0.08)
						m[j * SELF.W + i] = (2 if r2 < 4 + f else 1) if r2 < core else (1 if line else 2)
					else:
						m[j * SELF.W + i] = 2 if line else 0
			masks.append(m)

	func update(dt: float) -> void:
		t += dt

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var f: int = int(floor(t / SELF.FRAME + 1e-6))
		if f >= 8:
			return
		var m: PackedByteArray = masks[f]
		var inv: bool = f == 2 or f == 3
		var ink: int = PAPER if inv else INK
		var paper: int = INK if inv else PAPER
		if p.sn == 0.0 and p.cs == 1.0 and not p._clipped:
			var nat = p._get_nat()
			if nat != null:
				nat.blit_mask3(p.C, m, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, p.fade, ink, paper if f < 4 else PAPER, SELF.W, SELF.H, SELF.OX, SELF.OY)
				return
		p.shade(-SELF.OX, -SELF.OY, -SELF.OX + SELF.W, -SELF.OY + SELF.H, func(x: float, y: float, _out) -> int:
			var i: int = int(floor(x + SELF.OX))
			var j: int = int(floor(y + SELF.OY))
			if i < 0 or j < 0 or i >= SELF.W or j >= SELF.H:
				return 0
			var v: int = m[j * SELF.W + i]
			return ink if v == 1 else (paper if f < 4 else PAPER) if v == 2 else 0)
