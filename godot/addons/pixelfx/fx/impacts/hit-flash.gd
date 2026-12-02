const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Hit flash",
	desc = "The character takes damage: a white frame, then their own colors flushed red and blinking white, cooling off, while comic hit lines jab in at them.",
	tags = ["impact", "hit", "damage", "hurt", "flash", "blink", "actor", "comic", "one-shot"],
	size = Vector2i(80, 64),
	origin = Vector2i(40, 54),
	duration = 0.5,
	loop = false,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#14040a", "#3a0a14", "#6a101c", "#a01824", "#d42a30", "#ff5a50", "#ff9a8a"],
		lines = 7,
		side = 1,
		seed = 17,
	},
}

const ACT := {
	onBody = true,
	poses = [
		[-0.26, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = 0 }],
		[0.0, { x = -5, crouch = 4, lean = -5, hx = -1, fx = 8, fy = -33, bx = -11, by = -27, ffx = 9, ffy = -7, fbx = -6 }, "snap"],
		[0.16, { x = -8, crouch = 5, lean = -5, hx = -1, fx = 8, fy = -33, bx = -11, by = -27, ffx = 9, ffy = -7, fbx = -6 }],
		[0.42, { x = -8, crouch = 5, lean = -2, hx = -1, fx = 9, fy = -22, bx = 6, by = -20, ffx = 9, ffy = -4, fbx = -6 }],
		[0.86, { crouch = 3, fx = 11, fy = -21, bx = 9, by = -21, ffx = 7, fbx = -7, x = 0 }],
	],
	hits = [{ t = 0.0, stop = 0.07, shake = 0.14, amp = 2 }],
}

const BEATS := [[0.025, "white"], [0.058, "white2"], [0.125, "red"], [0.158, "rim"], [0.36, "cool"]]

static func create(o: Dictionary) -> Inst:
	return Inst.new(o)

class Inst extends RefCounted:
	const SELF = preload("res://addons/pixelfx/fx/impacts/hit-flash.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const SIM = preload("res://addons/pixelfx/core/sim.gd")

	var C_: Array
	var R
	var A: Dictionary
	var MASK: Dictionary
	var PX: PackedInt32Array
	var S: float
	var cx: float
	var cy: float
	var hx: float
	var hy: float
	var lights
	var reds := PackedInt64Array()
	var tints := PackedInt64Array()
	var lines := []
	var t := 0.0

	func _init(o: Dictionary) -> void:
		C_ = C.fit(o.palette, 7)
		R = RNG.Rng.new(o.seed)
		A = o.actor
		MASK = A.mask
		PX = A.pixels
		S = o.side
		cx = A.chest[0]
		cy = A.chest[1]
		hx = cx + S * 12
		hy = cy - 5
		lights = SIM.Lights.new()
		lights.add(hx, hy, 34, C.WHITE, 0.6, 0.1)
		lights.add(cx, cy, 30, C_[4], 0.5, 0.35)
		reds.resize(PX.size())
		tints.resize(PX.size())
		for i in PX.size():
			if PX[i] == 0:
				continue
			var l: float = C.luma(PX[i])
			reds[i] = C_[int(M.clamp(M.jround(2 + l * 5), 2, 6))]
			tints[i] = C.mix(PX[i], C_[4], 0.55)
		for i in o.lines:
			var a: float = -PI - 0.3 + ((i + R.range(0.25, 0.75)) / o.lines) * (PI + 0.6)
			lines.append({ a = a, d = R.range(15, 19), len = R.range(6, 9), t0 = R.range(0, 0.04) })

	func update(dt: float) -> void:
		t += dt
		lights.update(dt)

	func beat():
		for b in SELF.BEATS:
			if t < b[0]:
				return b[1]
		return null

	func draw(p, _tt: float, _o: Dictionary) -> void:
		var b = beat()
		if b == "white" or b == "white2":
			_body(p, func(_i: int) -> int: return C.WHITE)
			p.outline(MASK, A.x, A.y, C_[6] if b == "white" else C_[5])
		elif b == "red":
			_body(p, func(i: int) -> int: return reds[i])
			p.outline(MASK, A.x, A.y, C_[5])
		elif b == "rim":
			p.outline(MASK, A.x, A.y, C.WHITE)
		elif b == "cool":
			var k: float = 1 - (t - 0.158) / (0.36 - 0.158)
			_body(p, func(i: int) -> int: return C.mix(PX[i], tints[i], k))
			if k > 0.5:
				p.outline(MASK, A.x, A.y, C_[4], (k - 0.5) * 2)
		if t < 0.07:
			var big: float = 1.0 if t < 0.035 else 1.3
			var k: int = 0 if t < 0.035 else 1
			for i in 8:
				var a: float = (float(i) / 8) * M.TAU + 0.2
				var L: float = (4.0 if i % 2 else 9.0) * big
				var col := func(u: float, _v: float) -> int:
					return C.WHITE if u < 0.45 and k == 0 else (C_[6] if u < 0.75 else C_[4])
				p.line(hx + M.cos(a) * L * 0.45 * k, hy + M.sin(a) * L * 0.45 * k, hx + M.cos(a) * L, hy + M.sin(a) * L, col)
			if k == 0:
				for e in [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]:
					p.px(hx + e[0], hy + e[1], C.WHITE)
			p.glow(hx, hy, 14, C_[6], 0.5 * (1 - t / 0.07))
		for l in lines:
			var u: float = (t - l.t0) / 0.16
			if u < 0 or u >= 1:
				continue
			var d0: float = l.d - 6 * M.ease("outCubic", u)
			var L: float = l.len * (1 - u)
			var ca: float = M.cos(l.a)
			var sa: float = M.sin(l.a) * 1.15
			if L < 1:
				continue
			var w: float = (2.8 - 1.6 * u) / 2
			var nx: float = -sa * w
			var ny: float = ca * w
			var ex: float = cx + ca * (d0 + L)
			var ey: float = cy + sa * (d0 + L)
			var px0: float = cx + ca * d0
			var py0: float = cy + sa * d0
			p.poly([[px0 - ca, py0 - sa], [ex + nx * 1.5 + ca, ey + ny * 1.5 + sa], [ex - nx * 1.5 + ca, ey - ny * 1.5 + sa]], C_[3])
			p.poly([[px0, py0], [ex + nx, ey + ny], [ex - nx, ey - ny]], C.WHITE if u < 0.5 else C_[6])
		var kk: float = M.exp(-t / 0.08)
		if kk > 0.02:
			p.glow(cx, cy, 26, C.WHITE if b == "white" or b == "white2" else C_[5], 0.35 * kk)
		lights.draw(p)

	func _body(p, color: Callable) -> void:
		var w: int = MASK.w
		p.mask(MASK, A.x, A.y, func(mx: int, my: int) -> int: return color.call(my * w + mx))
