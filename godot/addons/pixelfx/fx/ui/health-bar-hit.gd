const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

const META := {
	name = "Health bar hit",
	desc = "A segmented health bar takes a hit: it jolts and dips, the lost chunk flashes white and sheds chips, holds, then drains away behind a sparking edge.",
	tags = ["ui", "health", "hud", "damage", "bar", "one-shot"],
	size = Vector2i(160, 64),
	origin = Vector2i(80, 30),
	duration = 2.0,
	loop = false,
	fps = 30,
	bg = "dark",
	options = { palette = ["#1a0508", "#4a0b12", "#8c1420", "#d42a2e", "#ff5a4a", "#ff9a86", "#ffd8cc", "#ffffff"], from = 0.8, to = 0.45, seed = 3 },
}

const HIT := 0.2
const DRAIN := 0.62
const DRAINED := 1.05
const FOLD := 1.62
const BX := -48.0
const BW := 104.0
const BY := -4.0
const BH := 8.0
const CELLS := 10

static var INK := { outline = C.hex("#0d0a14"), rim = C.hex("#4a4060"), top = C.hex("#2a2338"), body = C.hex("#1e1929"), low = C.hex("#141019") }
static var TRACK: int = C.hex("#0d0a14")
static var EMPTY_TOP: int = C.hex("#2a2338")
static var EMPTY_LOW: int = C.hex("#191424")

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/ui/health-bar-hit.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const L = preload("res://addons/pixelfx/fx/ui/_lib.gd")

	const HIT := 0.2
	const DRAIN := 0.62
	const DRAINED := 1.05
	const FOLD := 1.62
	const BX := -48.0
	const BW := 104.0
	const BY := -4.0
	const BH := 8.0
	const CELLS := 10

	var PAL: Array
	var _pal_i32 := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var R
	var from: float
	var to: float
	var ps
	var bits
	var lights
	var PALE: int
	var pal: Dictionary
	var t := 0.0
	var hit := false

	func _init(o: Dictionary) -> void:
		PAL = C.fit(o.palette, 8)
		for ci in 8:
			_pal_i32[ci] = int(PAL[ci])
		R = RNG.Rng.new(o.seed)
		from = M.clamp(o.from)
		to = M.clamp(minf(o.to, from))
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[7], PAL[6], PAL[5], PAL[3]] })
		bits = SIM.Bits.new()
		lights = SIM.Lights.new()
		PALE = C.mix(PAL[6], C.hex("#ffe9a8"), 0.5)
		pal = L.heart_pal(PAL)

	func ghost_at(tt: float) -> float:
		return from if tt < DRAIN else from - (from - to) * M.ease("inOutQuad", M.seg(tt, DRAIN, DRAINED))

	func update(dt: float) -> void:
		t += dt
		if not hit and t >= HIT:
			hit = true
			lights.add(BX + BW * (to + from) / 2, BY + 4, 50, PAL[5], 0.7, 0.3)
			lights.add(BX + BW * (to + from) / 2, BY + 4, 24, C.WHITE, 0.6, 0.08)
			for i in 12:
				var x: float = BX + BW * R.range(to, from)
				var an: float = -PI / 2 + R.range(-1.2, 1.2)
				var sp: float = R.range(50, 130)
				bits.add({ kind = SIM.B.SHARD, x = x, y = BY + R.range(1, 7), vx = M.cos(an) * sp, vy = M.sin(an) * sp, g = 0.45, drag = 1.2, life = R.range(0.35, 0.6), a = R.range(0, M.TAU), va = R.range(-20, 20), s = R.range(1.5, 3), c = R.pick([PAL[7], PAL[6], PAL[5], PAL[4]]) })
			for i in 10:
				var an: float = R.range(0, M.TAU)
				var sp: float = R.range(60, 160)
				ps.spawn(SIM.P.SPARK, BX + BW * R.range(to, from), BY + 4, M.cos(an) * sp, M.sin(an) * sp * 0.6 - 30, R.range(0.12, 0.26))
		if t > DRAIN and t < DRAINED and R.chance(0.5):
			var x: float = BX + BW * ghost_at(t)
			ps.spawn(SIM.P.SPARK, x, BY + R.range(1, 7), R.range(-20, 60), -R.range(20, 70), R.range(0.1, 0.22))
		bits.update(dt)
		ps.update(dt)
		lights.update(dt)

	func draw(p, t2: float, o: Dictionary) -> void:
		var sh: Array = L.shake(t, 3, HIT, 0.28, o.seed)
		var jx: float = sh[0]
		var jy: float = sh[1]
		var dip := int(M.jround(3 * M.exp(-(t - HIT) * 10) * M.cos((t - HIT) * 24))) if t > HIT else 0
		var open: float = M.ease("outBack", M.seg(t, 0, 0.14), 2.0) * (1 - M.ease("inBack", M.seg(t, FOLD, FOLD + 0.18), 2.0))
		if open > 0.04:
			var ox := jx
			var oy := jy + dip
			var h: float = 18 * open
			var y0: float = -9 + (18 - h) / 2
			var red := t >= HIT and t < HIT + 0.07
			var ink: Dictionary = SELF.INK
			if red:
				ink = SELF.INK.duplicate()
				ink.outline = PAL[4]
				ink.rim = PAL[6]
			L.panel(p, BX - 22 + ox, y0 + oy, BW + 26, h, ink, { r = minf(5.0, h / 2) })
			if open > 0.75:
				var val: float = from if t < HIT else to
				var ghost: float = from if t < HIT else ghost_at(t)
				var white := t >= HIT and t < HIT + 0.07
				p.rect(BX + ox, BY + oy, BW, BH, SELF.TRACK)
				var nat_hb = p._get_nat() if (not p._clipped and p.sn == 0.0 and p.cs == 1.0) else null
				if nat_hb != null:
					nat_hb.ui_health_bar(p.C, _pal_i32, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if white else 0, C.WHITE, PALE, SELF.EMPTY_TOP, SELF.EMPTY_LOW]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, BX + ox, BY + oy, BW, BH, val, ghost]))
				else:
					p.shade(BX + ox, BY + oy, BX + BW + ox, BY + BH + oy, func(x: float, y: float, out) -> void:
						var u := (x - BX - ox) / BW
						var v := y - BY - oy
						if u < val:
							out.c = PAL[6] if v < 1 else (PAL[5] if v < 2 else (PAL[4] if v < 5 else (PAL[3] if v < 7 else PAL[2])))
						elif u < ghost:
							out.c = C.WHITE if white else (C.WHITE if v < 1 else (PALE if v < 6 else PAL[5]))
						else:
							out.c = SELF.EMPTY_TOP if v < 1 else SELF.EMPTY_LOW)
				for i in range(1, CELLS):
					p.rect(BX + ox + int(M.jround((BW * i) / CELLS)), BY + oy, 1, BH, SELF.TRACK)
				if t > HIT:
					p.rect(BX + ox + int(M.jround(BW * val)) - 1, BY + oy, 1, BH, PAL[7])
				if t > DRAIN and t < DRAINED:
					var gx: float = BX + ox + BW * ghost
					p.rect(gx - 1, BY + oy - 1, 2, BH + 2, C.WHITE)
					p.glow(gx, BY + oy + 4, 10, PAL[5], 0.6)
				p.glow(BX + ox + BW * val * 0.5, BY + oy + 4, BW * 0.4, PAL[3], 0.12)
				var hk := t - HIT
				var hop := int(M.jround(-3 * M.exp(-hk * 12) * absf(M.cos(hk * 22)))) if hk > 0 else 0
				p.sprite(L.HEART, pal, BX - 17 + ox, oy - 6 + hop)
				if hk > 0 and hk < 0.07:
					var flash_pal := pal.duplicate()
					flash_pal.k = 0
					flash_pal.w = C.WHITE
					flash_pal.h = C.WHITE
					flash_pal.o = C.WHITE
					flash_pal.m = C.WHITE
					flash_pal.d = PAL[6]
					p.sprite(L.HEART, flash_pal, BX - 17 + ox, oy - 6 + hop)
				p.glow(BX - 11 + ox, oy, 10, PAL[4], 0.25 + (0.4 if hk > 0 and hk < 0.2 else 0.0))
				if t < HIT and fmod(t * 2.5, 1.0) < 0.3:
					SIM.sparkle(p, BX - 14 + ox, oy - 3, 2, PAL[7], PAL[6], 0.3)
		bits.draw(p)
		ps.draw(p)
		lights.draw(p)
