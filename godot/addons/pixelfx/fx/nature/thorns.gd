extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const COLOR = preload("res://addons/pixelfx/core/color.gd")
const MATH = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

const META := {
	name = "Thorns",
	desc = "A seam races along the floor and hooked thorns punch up out of it one after another, each bigger than the last, in bursts of dirt and green light; they hold, then sink.",
	tags = ["nature", "thorns", "plant", "spikes", "ground", "attack", "one-shot"],
	size = Vector2i(232, 92),
	origin = Vector2i(48, 78),
	duration = 2.4,
	loop = false,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#160c0e", "#2e1418", "#4e2224", "#743a30", "#9a5a3e", "#c08458", "#e2b484", "#fbe8c8"],
		glow = ["#123818", "#2f7a2a", "#6cb83a", "#c8f070"],
		soil = ["#120c0c", "#251917", "#3b2a24", "#553d31", "#715440", "#8f6e52", "#b8966e", "#e6d0a8"],
		count = 6,
		seed = 8,
	},
}

const RISE := 0.11
const SINK := 0.36

static func thorn(p, s: Dictionary, h: float, C: Array, opts := {}) -> void:
	if h < 1.5:
		return
	var x: float = s.x
	var w: float = s.w
	var hook: float = s.hook
	var lean: float = s.lean
	var base: float = 0.0
	if opts.get("base") != null:
		base = opts.get("base")
	var white := bool(opts.get("white", false))
	var alpha: float = 1.0
	if opts.get("a") != null:
		alpha = opts.get("a")
	var inv_h := 1.0 / h
	var half_w := w * 0.5
	var used_nat := false
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var c_i := PackedInt32Array()
			c_i.resize(C.size())
			for ci in C.size():
				c_i[ci] = int(C[ci])
			nat.nature_thorns_thorn(p.C, c_i, PackedInt32Array([p.w, p.h, p.ox, p.oy, 1 if white else 0, int(s.seed)]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, x, w, hook, lean, h, base, alpha]))
			used_nat = true
	if not used_nat:
		var y_min := int(floor(base - h)) - 1
		var y_max := mini(0, int(ceil(base)))
		var ny := y_max - y_min + 3
		var rc := PackedFloat64Array()
		var rr := PackedFloat64Array()
		var rok := PackedByteArray()
		rc.resize(ny)
		rr.resize(ny)
		rok.resize(ny)
		for idx_y in ny:
			var py_v := y_min - 1 + idx_y
			var py5 := py_v + 0.5
			var u := (base - py5) * inv_h
			if u >= 0.0 and u <= 1.0 and py5 <= 0.0:
				rok[idx_y] = 1
				rc[idx_y] = x + lean * u + hook * pow(u, 2.4)
				rr[idx_y] = half_w * pow(1.0 - u, 0.9) + 0.25
		var X0 := int(floor(x - w - 6.0))
		var X1 := int(ceil(x + w / 2.0 + absf(lean) + absf(hook) + 2.0))
		var s_seed: int = s.seed
		var c0_col: int = C[0]
		var white_col: int = COLOR.WHITE
		for py in range(y_min, y_max + 1):
			var iy := py - (y_min - 1)
			var ok_cur: bool = rok[iy] != 0
			var c_cur: float = rc[iy]
			var r_cur: float = rr[iy]
			var ok_up: bool = rok[iy - 1] != 0
			var c_up: float = rc[iy - 1]
			var r_up: float = rr[iy - 1]
			var ok_dn: bool = rok[iy + 1] != 0
			var c_dn: float = rc[iy + 1]
			var r_dn: float = rr[iy + 1]
			if not ok_cur and not ok_up and not ok_dn:
				continue
			var row_x0 := X1 + 1
			var row_x1 := X0 - 1
			if ok_cur:
				row_x0 = mini(row_x0, int(floor(c_cur - r_cur - 2.0)))
				row_x1 = maxi(row_x1, int(ceil(c_cur + r_cur + 2.0)))
			if ok_up:
				row_x0 = mini(row_x0, int(floor(c_up - r_up - 1.0)))
				row_x1 = maxi(row_x1, int(ceil(c_up + r_up + 1.0)))
			if ok_dn:
				row_x0 = mini(row_x0, int(floor(c_dn - r_dn - 1.0)))
				row_x1 = maxi(row_x1, int(ceil(c_dn + r_dn + 1.0)))
			row_x0 = maxi(X0, row_x0)
			row_x1 = mini(X1, row_x1)
			var u := (base - (py + 0.5)) * inv_h
			var row_band := int(floor((py + 0.5 - base) / 3.0))
			var inv_2r := (0.5 / r_cur) if ok_cur else 0.0
			var c_minus_r := c_cur - r_cur
			for px in range(row_x0, row_x1 + 1):
				var px5 := px + 0.5
				var is_in: bool = ok_cur and absf(px5 - c_cur) <= r_cur
				if not is_in:
					if py <= 0 and ((ok_cur and (absf(px5 - 1.0 - c_cur) <= r_cur or absf(px5 + 1.0 - c_cur) <= r_cur)) or (ok_dn and absf(px5 - c_dn) <= r_dn) or (ok_up and absf(px5 - c_up) <= r_up)):
						p.dot(px, py, c0_col, alpha)
					continue
				if white:
					p.px(px, py, white_col)
					continue
				var q: float = (px5 - c_minus_r) * inv_2r
				var i: int
				if q < 0.0:
					i = 4
				elif q < 0.16:
					i = 6
				elif q < 0.36:
					i = 5
				elif q < 0.46:
					i = 7
				elif q < 0.7:
					i = 4
				elif q < 0.86:
					i = 3
				else:
					i = 2
				if u > 0.86:
					i = 7 if q < 0.6 else 5
				if i < 7 and i > 2 and RNG.rand(px, row_band, s_seed) < 0.12:
					i -= 1
				p.px(px, py, C[i])
	if not white and h > 14.0:
		var u0 := 0.34
		var u1 := 0.46
		var y0 := base - u0 * h
		var y1 := base - u1 * h
		var e0: float = (x + lean * u0 + hook * pow(u0, 2.4)) - (half_w * pow(1.0 - u0, 0.9) + 0.25)
		var e1: float = (x + lean * u1 + hook * pow(u1, 2.4)) - (half_w * pow(1.0 - u1, 0.9) + 0.25)
		var L := w * 0.45
		if y0 <= 0.0:
			p.tri(e0 + 0.5, y0, e1 + 0.5, y1, e1 - L, y1 - L * 0.7, C[3])
			p.line(e1, y1, e1 - L, y1 - L * 0.7, C[6])
			p.px(e1 - L, y1 - L * 0.7, C[7])
			p.line(e0, y0 + 1, e1 - L + 1, y1 - L * 0.7 + 1, C[0])

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/nature/thorns.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const COLOR = preload("res://addons/pixelfx/core/color.gd")
	const MATH = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")
	const LIB = preload("res://addons/pixelfx/fx/nature/_lib.gd")

	var C: Array
	var G: Array
	var S: Array
	var R
	var ps
	var lights
	var chips := []
	var list := []
	var reach: float
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C = COLOR.fit(o.palette, 8)
		G = COLOR.fit(o.glow, 4)
		S = COLOR.fit(o.soil, 8)
		R = RNG.Rng.new(o.seed)
		var n: int = maxi(2, int(o.count))
		ps = SIM.Particles.new({ rng = R, ground = func(_x: float) -> float: return 0.0, sparks = [G[3], G[2], G[1], G[0]] })
		lights = SIM.Lights.new()
		for i in n:
			var k := float(i) / (n - 1)
			var h: float = 12.0 + 36.0 * k + R.range(-1.5, 1.5)
			list.append({ x = 10.0 + i * (104.0 / (n - 1)) + R.range(-3, 3), h = h, w = 6.0 + 9.0 * k, lean = R.range(-1, 1.5) + k * 2.0, hook = h * R.range(0.14, 0.22), at = 0.12 + i * 0.075, sink = 1.45 + i * 0.06, seed = R.int_r(1, 999), up = false, down = false })
		reach = float(list[n - 1].x) + 8.0

	func chip(x: float, sp: float, nn: int) -> void:
		for i in nn:
			var a: float = -PI / 2.0 + R.range(-1.1, 1.1)
			var v: float = R.range(60, 210) * sp
			chips.append({ x = x + R.range(-3, 3), y = -1, vx = MATH.cos(a) * v, vy = MATH.sin(a) * v, a = R.range(0, MATH.TAU), va = R.range(-15, 15), s = R.range(1.3, 2.6) * sqrt(sp), pts = LIB.stone_shape(R), life = minf(R.range(0.7, 1.1), SELF.META.duration - 0.05 - t) })

	func grown(s: Dictionary) -> float:
		var at: float = s.at
		if t < at:
			return 0.0
		return MATH.ease("outBack", MATH.clamp((t - at) / RISE), 2.4)

	func sunk(s: Dictionary) -> float:
		var sn: float = s.sink
		return MATH.smooth(sn, sn + SINK, t)

	func update(dt: float) -> void:
		t += dt
		var f := minf(1.0, dt * 120.0)
		for s in list:
			var sx: float = s.x
			var sH: float = s.h
			var sw: float = s.w
			var lean: float = s.lean
			var hook: float = s.hook
			var at: float = s.at
			var k := sH / 48.0
			if not s.up and t >= at:
				s.up = true
				lights.add(sx, -sH * 0.5, 18.0 + 18.0 * k, COLOR.WHITE, 0.45, 0.08)
				lights.add(sx, -sH * 0.4, 26.0 + 26.0 * k, G[2], 0.45, 0.4)
				chip(sx, 0.6 + 0.6 * k, 3 + int(MATH.jround(5.0 * k)))
				var i := 0.0
				while i < 10.0 + 18.0 * k:
					var a: float = -PI / 2.0 + R.range(-1, 1)
					var v: float = R.range(60, 230) * (0.6 + 0.6 * k)
					ps.spawn(SIM.P.GRIT, sx + R.range(-sw / 3.0, sw / 3.0), -1, MATH.cos(a) * v, MATH.sin(a) * v, R.range(0.6, 1.1), R.pick([S[5], S[4], S[3]]), 2 if R.chance(0.3) else 1)
					i += 1.0
				i = 0.0
				while i < 3.0 + 5.0 * k:
					ps.spawn(SIM.P.SMOKE, sx + R.range(-4, 4), -R.range(1, 4), R.sign_r() * R.range(20, 80), -R.range(5, 25), R.range(0.7, 1.2), S[5], R.range(3, 5.5) * (0.6 + 0.5 * k), 0, 0)
					i += 1.0
				i = 0.0
				while i < 2.0 + 3.0 * k:
					ps.spawn(SIM.P.STAR, sx + hook * 0.8 + R.range(-3, 3), -sH * R.range(0.5, 1), R.range(-10, 10), -R.range(5, 20), R.range(0.3, 0.6), G[3], R.range(0.8, 2), R.range(0, 0.12))
					i += 1.0
				for j in 4:
					ps.spawn(SIM.P.MOTE, sx + R.range(-3, 3), -R.range(2, sH * 0.6), R.range(-20, 20), -R.range(30, 70), R.range(0.4, 0.8), G[3], 0.7)
			if not s.down and t >= float(s.sink):
				s.down = true
				chip(sx, 0.35, 2 + int(MATH.jround(2.0 * k)))
				var i := 0.0
				while i < 3.0 + 3.0 * k:
					ps.spawn(SIM.P.DUST, sx + R.range(-sw / 2.0, sw / 2.0), -R.range(0, 3), R.sign_r() * R.range(15, 50), -R.range(2, 10), minf(R.range(0.4, 0.7), SELF.META.duration - 0.05 - t), S[5], R.range(2, 4))
					i += 1.0
			if s.up and not s.down and t > at + 0.2 and R.chance(0.05 * f):
				ps.spawn(SIM.P.STAR, sx + lean * 0.5 - sw * 0.15, -sH * R.range(0.3, 0.8), 0, -3, R.range(0.25, 0.45), C[7], R.range(0.8, 1.8))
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
			if c.y > 0.0 and c.vy > 0.0:
				if c.vy > 120.0:
					c.y = 0.0
					c.vy *= -0.3
					c.vx *= 0.6
					c.va *= 0.5
				else:
					c.y = 0.0
					c.vy = 0.0
					c.vx = 0.0
					c.va = 0.0
		ps.update(dt)
		lights.update(dt)

	func draw_back(p, t2: float, o: Dictionary) -> void:
		var run := MATH.ease("outCubic", MATH.clamp((t - 0.04) / 0.5)) * reach
		var fade := 1.0 - MATH.smooth(1.9, 2.3, t)
		var x := -2
		while x <= run:
			var hot := MATH.clamp(1.0 - (run - x) / 18.0) * (1.0 - MATH.smooth(0.6, 1.2, t))
			var h := RNG.rand(x, 31)
			p.dot(x, 0, G[3] if hot > 0.4 else (G[2] if hot > 0.1 else S[0]), fade)
			if h < 0.5:
				p.dot(x, 1, S[1], fade * 0.8)
			if h < 0.15:
				p.dot(x, -1, S[4], fade)
			if hot > 0.3 and (x & 3) == 0:
				p.glow(x, 0, 6, G[2], 0.3 * hot)
			x += 1
		ps.draw(p, "back")

	func draw(p, t2: float, o: Dictionary) -> void:
		for s in list:
			var g := grown(s)
			var k := sunk(s)
			if g <= 0.0 or k >= 1.0:
				continue
			var sx: float = s.x
			var sH: float = s.h
			var sw: float = s.w
			var at: float = s.at
			SELF.thorn(p, s, sH * g, C, { white = t - at < 0.035, base = k * sH * 1.05 })
			if t - at < 0.3:
				p.glow(sx, -sH * 0.5 * g, sH * 0.6 + 6.0, G[2], 0.35 * (1.0 - (t - at) / 0.3))
			var lk := MATH.clamp((t - at - 0.04) / 0.18) * (1.0 - k)
			var lw := sw * 0.5
			if lk > 0.05:
				for spec in [[-1, -2.5, 1], [1, -0.55, 0.9], [-1, -1.9, 0.7]]:
					var sd: float = spec[0]
					var a0: float = spec[1]
					var sz: float = spec[2]
					var la := a0 + sd * 0.25 * (1.0 - lk) + MATH.sin(t * 4.0 + sx) * 0.06
					var L := (5.0 + sw * 0.45) * sz * lk
					LIB.draw_leaf(p, sx + sd * lw + MATH.cos(la) * L * 0.5, -1.0 + MATH.sin(la) * L * 0.5, L, 1.4 + sw * 0.1 * sz, la, 0.35, [G[0], G[1], G[2], G[3]])
			p.glow(sx, -2, sw + 6.0, G[2], 0.18 * lk)
		for c in chips:
			LIB.draw_rock(p, c.x, c.y, c.s, c.a, c.pts, S, minf(1.0, c.life / 0.25))
		ps.draw(p, "front")
		lights.draw(p)
