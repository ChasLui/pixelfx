const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const FT = preload("res://addons/pixelfx/core/font.gd")
const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

const META := {
	name = "Cartoon POW",
	desc = "A comic-book hit: a jagged two-tone burst star slams in with a shake and boiling edges, POW! drops in letter by letter, action lines fly, then it all snaps away.",
	tags = ["cartoon", "comic", "pow", "hit", "impact", "text", "one-shot"],
	size = Vector2i(184, 144),
	origin = Vector2i(92, 72),
	duration = 1.05,
	loop = false,
	fps = 30,
	bg = "dark",
	options = {
		palette = ["#1a0e14", "#6e1a12", "#c8361a", "#f47a24", "#ffc23c", "#fff07a", "#ffffff"],
		text = "POW!",
		seed = 5,
	},
}

const N := 14
const IN := 0.05
const GO := 0.66
const END := 0.8

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/explosions/cartoon-pow.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const CL = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const FT = preload("res://addons/pixelfx/core/font.gd")
	const LIB = preload("res://addons/pixelfx/fx/explosions/_lib.gd")

	const N := 14
	const IN := 0.05
	const GO := 0.66
	const END := 0.8

	var PAL: Array
	var R
	var INK: int
	var ps
	var spikes := []
	var lines := []
	var word := ""
	var t := 0.0
	var popped := false
	var burst := false

	func _init(o: Dictionary) -> void:
		PAL = CL.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		INK = PAL[0]
		ps = SIM.Particles.new({ rng = R, sparks = [PAL[6], PAL[5], PAL[4], PAL[3]] })
		for i in N * 2:
			spikes.append({ r = R.range(0.5, 0.6) if i % 2 != 0 else R.range(0.85, 1.05), j = R.next() * 100.0 })
		for i in 16:
			lines.append({ a = ((i + R.range(0.2, 0.8)) / 16.0) * M.TAU, r = R.range(0.92, 1.08), L = R.range(10.0, 17.0), t0 = R.range(0.0, 0.06) })
		var txt = o.get("text")
		word = "POW!" if txt == null else str(txt)

	func update(dt: float) -> void:
		t += dt
		if not burst and t >= IN:
			burst = true
			for i in 22:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(180.0, 360.0)
				ps.spawn(SIM.P.SPARK, M.cos(a) * 14.0, M.sin(a) * 10.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.12, 0.3))
		if not popped and t >= GO:
			popped = true
			for i in 14:
				var a: float = R.range(0.0, M.TAU)
				var sp: float = R.range(60.0, 150.0)
				ps.spawn(SIM.P.STAR, M.cos(a) * 26.0, M.sin(a) * 18.0, M.cos(a) * sp, M.sin(a) * sp, R.range(0.25, 0.42), R.pick([PAL[6], PAL[5], PAL[4]]), R.range(1.2, 2.4))
		ps.update(dt)
		LIB.cull(ps, -SELF.META.origin[0] + 3, -SELF.META.origin[1] + 3, SELF.META.size[0] - SELF.META.origin[0] - 3, SELF.META.size[1] - SELF.META.origin[1] - 3)

	func draw(p, t2: float, o: Dictionary) -> void:
		var k: float = M.clamp(t / IN)
		var s: float
		if t < IN:
			s = 0.25 + 0.95 * M.ease("outCubic", k)
		elif t < GO:
			s = 1.0 + 0.18 * M.exp(-(t - IN) * 18.0) * M.cos((t - IN) * 40.0)
		else:
			s = 1.0 - M.ease("inBack", M.clamp((t - GO) / (END - GO)), 2.0)
		var shake: float = (1.0 - t / 0.3) * 2.2 if t < 0.3 else 0.0
		var sx: int = int(M.jround(M.sin(t * 97.0) * shake))
		var sy: int = int(M.jround(M.cos(t * 83.0) * shake))
		if s > 0.02:
			var boil: int = int(floor(t * 12.0))
			var outer: float = 50.0 * s
			var rot: float = -0.1 + ((t - GO) * 3.0 if t > GO else 0.0)
			var MM: int = N * 2
			var rad := []
			for i in spikes.size():
				rad.append(spikes[i].r * (1.0 + (RNG.rand(i, boil, 7) - 0.5) * 0.08))
			var used_nat := false
			if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
				var nat = p._get_nat()
				if nat != null:
					var pal_i := PackedInt32Array()
					pal_i.resize(PAL.size())
					for pi_i in PAL.size():
						pal_i[pi_i] = int(PAL[pi_i])
					var rad_f := PackedFloat64Array()
					rad_f.resize(MM)
					for ri in MM:
						rad_f[ri] = float(rad[ri])
					nat.explosions_cartoon_pow_burst(p.C, pal_i, rad_f, PackedInt32Array([p.w, p.h, p.ox, p.oy, sx, sy, MM, int(INK)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, outer, rot]))
					used_nat = true
			if not used_nat:
				p.shade(sx - outer - 4.0, sy - outer - 4.0, sx + outer + 4.0, sy + outer + 4.0, func(x: float, y: float, out) -> void:
					var dx: float = x - sx
					var dy: float = (y - sy) / 0.82
					var d: float = sqrt(dx * dx + dy * dy)
					var u: float = fposmod((M.atan2(dy, dx) - rot) / M.TAU, 1.0) * MM
					var i: int = int(floor(u)) % MM
					var f: float = u - floor(u)
					var r: float = rad[i] + (rad[(i + 1) % MM] - rad[i]) * f
					var e: float = d / r
					if e > outer + 2.5:
						return
					if e > outer:
						out.c = INK
						return
					if e > outer * 0.66 + 2.0:
						if dx * 0.6 + dy * 0.8 > outer * 0.25 and (int(floor(x)) + int(floor(y)) * 2) % 4 == 0 and int(floor(y)) % 2 == 0:
							out.c = PAL[4]
						else:
							out.c = PAL[5]
						return
					if e > outer * 0.66:
						out.c = INK
						return
					out.c = PAL[3] if e > outer * 0.44 else PAL[4])
			p.glow(sx, sy, outer * 1.3, PAL[5], 0.3 * minf(1.0, s))
		for q in lines:
			var u: float = (t - IN - q.t0) / 0.32
			if u <= 0.0 or u >= 1.0:
				continue
			var r0: float = (46.0 + 22.0 * M.ease("outCubic", u)) * q.r
			var L: float = q.L * 0.7 * (1.0 - u)
			var ca: float = M.cos(q.a)
			var sa: float = M.sin(q.a) * 0.82
			p.line(ca * r0, sa * r0, ca * (r0 + L), sa * (r0 + L), func(v: float, _w: float) -> int: return CL.WHITE if v < 0.5 else PAL[5])
		var ru: float = (t - IN) / 0.24
		if ru > 0.0 and ru < 1.0:
			p.ring(0, 0, 30.0 + 34.0 * M.ease("outCubic", ru), maxf(1.0, 2.5 * (1.0 - ru)), CL.WHITE if ru < 0.4 else PAL[5], 1.1 - ru)
		var scale := 3
		var widths := []
		var chars := []
		for i in word.length():
			var ch := word[i]
			chars.append(ch)
			widths.append(FT.text_width(ch, "big") * scale)
		var total := -scale
		for w in widths:
			total += w + scale
		var x := -float(total) / 2.0
		for i in chars.size():
			var ch: String = chars[i]
			var u: float = (t - IN - 0.04 - i * 0.05) / 0.12
			var away: float = M.clamp((t - GO) / (END - GO - 0.04))
			if u > 0.0 and away < 1.0:
				var drop: float = (1.0 - M.ease("outBack", M.clamp(u), 2.4)) * -14.0
				var y: int = int(M.jround(-11.0 + drop - i * 1.5 + sy + away * 6.0))
				var lx: int = int(M.jround(x + sx))
				var a: float = 1.0 - away
				for d in range(4, 0, -1):
					_text(p, ch, lx + d, y + d, INK if d >= 3 else PAL[1], scale, a, INK if d == 4 else null)
				for off in [[-2, 0], [2, 0], [0, -2], [0, 2], [-1, -1], [1, -1], [-1, 1], [1, 1]]:
					_text(p, ch, lx + off[0], y + off[1], INK, scale, a, null)
				_text(p, ch, lx, y, func(gx: int, gy: int) -> int: return PAL[6] if gy < 4 else (PAL[5] if gy < 6 else PAL[4]), scale, a, null)
			x += widths[i] + scale
		ps.draw(p)
		if t > IN and t < IN + 0.12:
			SIM.sparkle(p, sx + 34, sy - 22, 6.0 * (1.0 - (t - IN) / 0.12), PAL[6], PAL[5], 0.6)

	func _text(p, ch: String, x: int, y: int, c, scale: int, a: float, outline) -> void:
		var left: int = x
		var top: int = y
		if outline != null:
			FT.raster_text(ch, "big", func(gx: int, gy: int) -> void:
				p.rect(left + gx * scale - 1, top + gy * scale - 1, scale + 2, scale + 2, outline, a))
		if c is Callable:
			FT.raster_text(ch, "big", func(gx: int, gy: int) -> void:
				p.rect(left + gx * scale, top + gy * scale, scale, scale, c.call(gx, gy), a))
		else:
			FT.raster_text(ch, "big", func(gx: int, gy: int) -> void:
				p.rect(left + gx * scale, top + gy * scale, scale, scale, c, a))
