const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Heart lost",
	desc = "A HUD heart is hit: it flashes white and jolts, a crack runs down it, it splits into two halves that tumble away, leaving an empty socket that fades.",
	tags = ["ui", "health", "heart", "hud", "damage", "one-shot"],
	size = Vector2i(96, 88),
	origin = Vector2i(48, 34),
	duration = 1.5,
	loop = false,
	fps = 30,
	bg = "dark",
	options = { palette = ["#1a0508", "#4a0b12", "#8c1420", "#d42a2e", "#ff5a4a", "#ff9a86", "#ffd8cc", "#ffffff"], seed = 5 },
}

const HIT := 0.14
const CRACK := 0.24
const SPLIT := 0.5
const MASK := [
	"....xxxx...xxxx....",
	"..xxxxxxx.xxxxxxx..",
	".xxxxxxxxxxxxxxxxx.",
	"xxxxxxxxxxxxxxxxxxx",
	"xxxxxxxxxxxxxxxxxxx",
	"xxxxxxxxxxxxxxxxxxx",
	"xxxxxxxxxxxxxxxxxxx",
	".xxxxxxxxxxxxxxxxx.",
	"..xxxxxxxxxxxxxxx..",
	"...xxxxxxxxxxxxx...",
	"....xxxxxxxxxxx....",
	".....xxxxxxxxx.....",
	"......xxxxxxx......",
	".......xxxxx.......",
	"........xxx........",
	".........x.........",
]
const MW := 19
const MH := 16
const OX := -9.5
const OY := -8.0
const CRACK_X := [9, 9, 10, 9, 8, 8, 9, 10, 10, 9, 8, 9, 9, 10, 9, 9]

static var SOCKET := [C.hex("#0d0a14"), C.hex("#2a2338"), C.hex("#3c3350")]
static var _cp_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])

static func in_mask(i: int, j: int) -> bool:
	return i >= 0 and j >= 0 and i < MW and j < MH and MASK[j][i] == "x"

static func shade_at(Cp: Array, i: int, j: int) -> int:
	var u := (i - 9) / 9.5
	var v := (j - 7) / 8.0
	if (i == 3 or i == 4) and (j == 2 or j == 3) and not (i == 4 and j == 3):
		return C.WHITE
	if i >= 2 and i <= 5 and j >= 2 and j <= 5 and u + v < -0.75:
		return Cp[5]
	var l := -(u * 0.55 + v * 0.65)
	return Cp[4] if l > 0.25 else (Cp[3] if l > -0.3 else (Cp[2] if l > -0.6 else Cp[1]))

static func draw_part(p, Cp: Array, side: int, x: float, y: float, a: float, white: bool, crack_k: float, alpha: float) -> void:
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat_hl = p._get_nat()
		if nat_hl != null:
			for ci in 8:
				_cp_i32[ci] = int(Cp[ci])
			nat_hl.ui_heart_lost(p.C, _cp_i32, PackedInt32Array([1, p.w, p.h, p.ox, p.oy, side, 1 if white else 0, C.WHITE, int(SOCKET[0]), int(SOCKET[1]), int(SOCKET[2])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, y, a, crack_k, alpha]))
			return
	var ca := M.cos(a)
	var sa := M.sin(a)
	var px0: float = -4.5 if side < 0 else (4.5 if side > 0 else 0.0)
	var own := func(i: int, j: int) -> bool:
		if not in_mask(i, j):
			return false
		if side == 0:
			return true
		return i < CRACK_X[j] if side < 0 else i >= CRACK_X[j]
	p.shade(x - 13, y - 13, x + 13, y + 13, func(sx: float, sy: float, out) -> void:
		var dx := sx - x
		var dy := sy - y
		var lx := dx * ca + dy * sa + px0
		var ly := -dx * sa + dy * ca
		var i := int(floor(lx - OX))
		var j := int(floor(ly - OY))
		if not own.call(i, j):
			return
		out.a = alpha
		var edge: bool = not own.call(i - 1, j) or not own.call(i + 1, j) or not own.call(i, j - 1) or not own.call(i, j + 1)
		if white:
			out.c = Cp[6] if edge else C.WHITE
			return
		if edge:
			out.c = Cp[0]
			return
		if side == 0 and float(j) / MH < crack_k:
			if i == CRACK_X[j]:
				out.c = Cp[0]
				return
			if i == CRACK_X[j] - 1:
				out.c = Cp[6]
				return
		out.c = shade_at(Cp, i, j))

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/heart-lost.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const HIT := 0.14
	const CRACK := 0.24
	const SPLIT := 0.5

	var PAL: Array
	var R
	var ps
	var bits
	var lights
	var halves := []
	var t := 0.0
	var hit := false
	var split := false
	var gone := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		R = RNG.Rng.new(o.seed)
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		bits = SIM.Bits.new()
		lights = SIM.Lights.new()
		for s in [-1, 1]:
			halves.append({ s = s, x = s * 4.5, y = 0.0, vx = s * R.range(55, 70), vy = -R.range(60, 80), a = 0.0, va = s * R.range(2.2, 3.2) })

	func update(dt: float) -> void:
		t += dt
		if not hit and t >= HIT:
			hit = true
			lights.add(0, 0, 40, PAL[5], 0.6, 0.3)
			for i in 8:
				var an: float = R.range(0, M.TAU)
				var sp: float = R.range(80, 170)
				ps.spawn(SIM.P.SPARK, M.cos(an) * 9, M.sin(an) * 7, M.cos(an) * sp, M.sin(an) * sp - 30, R.range(0.1, 0.22))
		if not split and t >= SPLIT:
			split = true
			lights.add(0, 0, 44, C.WHITE, 0.6, 0.12)
			lights.add(0, 0, 50, PAL[5], 0.5, 0.4)
			for i in 12:
				var j: int = R.int_r(1, 14)
				var an: float = -PI / 2 + R.range(-1.4, 1.4)
				var sp: float = R.range(40, 100)
				bits.add({ kind = SIM.B.SHARD, x = SELF.CRACK_X[j] + SELF.OX, y = j + SELF.OY, vx = M.cos(an) * sp, vy = M.sin(an) * sp, g = 0.5, drag = 1.0, life = R.range(0.35, 0.55), a = R.range(0, M.TAU), va = R.range(-20, 20), s = R.range(1.5, 3), c = R.pick([PAL[6], PAL[5], PAL[4], PAL[3]]) })
			for i in 5:
				ps.spawn(SIM.P.DUST, R.range(-2, 2), R.range(-6, 6), R.range(-25, 25), R.range(-20, 5), R.range(0.35, 0.6), PAL[2], R.range(2, 3.5))
			for i in 6:
				var an: float = R.range(0, M.TAU)
				var sp: float = R.range(30, 70)
				ps.spawn(SIM.P.STAR, M.cos(an) * 4, M.sin(an) * 4, M.cos(an) * sp, M.sin(an) * sp, R.range(0.25, 0.45), R.pick([PAL[7], PAL[6]]), 0.6 if i % 2 else 1.4)
		if split and not gone and t >= 0.95:
			gone = true
			for h in halves:
				for i in 5:
					var an: float = R.range(0, M.TAU)
					var sp: float = R.range(20, 50)
					ps.spawn(SIM.P.STAR, h.x + M.cos(an) * 4, h.y + M.sin(an) * 4, M.cos(an) * sp, M.sin(an) * sp - 10, minf(R.range(0.2, 0.35), SELF.META.duration - 0.05 - t), R.pick([PAL[7], PAL[6], PAL[5]]), 0.6 if i else 1.3)
		if split:
			for h in halves:
				h.vy += 520.0 * dt
				h.vx -= h.vx * 0.6 * dt
				h.x += h.vx * dt
				h.y += h.vy * dt
				h.a += h.va * dt
				if t < 0.92 and R.chance(0.05):
					ps.spawn(SIM.P.EMBER, h.x, h.y, R.range(-10, 10), R.range(-10, 5), minf(R.range(0.3, 0.5), SELF.META.duration - 0.05 - t), PAL[4], 1)
		bits.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var sh: Array = L.shake(t, 3, HIT, 0.25, o.seed)
		var jx: float = sh[0]
		var jy: float = sh[1]
		var tremble := int(M.jround(M.sin(t * 90))) if (t > CRACK and t < SPLIT) else 0
		var sk: float = M.seg(t, SPLIT - 0.05, SPLIT + 0.1) * (1 - M.seg(t, 1.15, 1.4))
		if sk > 0:
			var nat_sk = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
			if nat_sk != null:
				nat_sk.ui_heart_lost(p.C, SELF._cp_i32, PackedInt32Array([0, p.w, p.h, p.ox, p.oy, 0, 0, C.WHITE, int(SELF.SOCKET[0]), int(SELF.SOCKET[1]), int(SELF.SOCKET[2])]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, 0.0, 0.0, 0.0, 0.0, sk]))
			else:
				p.shade(-12, -10, 12, 10, func(sx: float, sy: float, out) -> void:
					var i := int(floor(sx - SELF.OX))
					var j := int(floor(sy - SELF.OY))
					if not SELF.in_mask(i, j):
						return
					out.a = sk
					var edge: bool = not SELF.in_mask(i - 1, j) or not SELF.in_mask(i + 1, j) or not SELF.in_mask(i, j - 1) or not SELF.in_mask(i, j + 1)
					out.c = SELF.SOCKET[2] if edge else (SELF.SOCKET[1] if j < 3 else SELF.SOCKET[0]))
		if t < SPLIT:
			var beat: float = 1 + 0.08 * maxf(0.0, M.sin(t * 22)) if t < HIT else 1.0
			var white := t >= HIT and t < HIT + 0.07
			SELF.draw_part(p, PAL, 0, jx + tremble, jy, 0, white, M.seg(t, CRACK, SPLIT - 0.06), 1)
			p.glow(0, 0, 18 * beat, PAL[4], 0.3 + (0.5 if white else 0.0))
			if t < HIT:
				SIM.sparkle(p, -6, -5, 2.5 * maxf(0.0, M.sin(t * 22)), PAL[7], PAL[6], 0.3)
		else:
			var fade: float = 1 - M.seg(t, 0.9, 1.0)
			var white := t < SPLIT + 0.05
			if fade > 0:
				for h in halves:
					SELF.draw_part(p, PAL, h.s, h.x, h.y, h.a, white, 0, fade)
			var rk := (t - SPLIT) / 0.3
			if rk < 1:
				p.ring(0, 0, 8 + 16 * M.ease("outCubic", rk), maxf(1.0, 2 * (1 - rk)), C.WHITE if rk < 0.3 else PAL[5], 1.2 - rk)
		bits.draw(p)
		ps.draw(p)
		lights.draw(p)
