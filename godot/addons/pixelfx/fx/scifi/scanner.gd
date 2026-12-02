const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const LIB = preload("res://addons/pixelfx/fx/scifi/_lib.gd")

const META := {
	name = "Scanner",
	desc = "Brackets snap onto the hero, a scan line sweeps head to toe leaving a cooling outline, and a readout counts up to OK before it all lets go.",
	tags = ["scifi", "scan", "target", "hud", "tech", "status", "ui", "loop"],
	size = Vector2i(112, 78),
	origin = Vector2i(42, 58),
	duration = 3.2,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = { palette = ["#03140a", "#06301a", "#0c5a2c", "#16893e", "#2cc256", "#7cf08c", "#d0ffd4", "#ffffff"], seed = 22 },
}

const STIFF := { turn = 0.9, crouch = -1, fx = -7, fy = -14, bx = 8, by = -14, ffx = -3, fbx = 4 }
const OK_ := { turn = 0.9, fx = -9, fy = -37, bx = 8, by = -15, ffx = -3, fbx = 4 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, {}],
		[0.3, STIFF, "snap"],
		[1.75, STIFF],
		[1.85, OK_, "snap"],
		[2.5, OK_],
		[2.8, {}],
		[3.2, {}],
	],
}

const D := 3.2
const LOCK := 0.3
const SCAN0 := 0.42
const SCAN1 := 1.6
const DONE := 1.75
const LET := 2.5

static var _gcache := {}

static func _on(m: Dictionary, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < m.w and y < m.h and m.data[y * m.w + x] != 0

static func body(A: Dictionary) -> Dictionary:
	var m: Dictionary = A.mask
	var edge := []
	var rows := {}
	for y in range(-1, m.h + 1):
		for x in range(-1, m.w + 1):
			if _on(m, x, y):
				var yk: int = A.y + y
				var r = rows.get(yk)
				if r == null:
					rows[yk] = [A.x + x, A.x + x]
				else:
					rows[yk] = [mini(r[0], A.x + x), maxi(r[1], A.x + x)]
			elif _on(m, x - 1, y) or _on(m, x + 1, y) or _on(m, x, y - 1) or _on(m, x, y + 1):
				edge.append([A.x + x, A.y + y])
	return { edge = edge, rows = rows }

static func scan_y(t: float, A: Dictionary) -> float:
	return M.lerp(A.y - 3.0, 1.0, M.ease("inOutSine", M.clamp((t - SCAN0) / (SCAN1 - SCAN0))))

static func scan_t(y: float, A: Dictionary) -> float:
	return SCAN0 + ((SCAN1 - SCAN0) * M.acos(1.0 - 2.0 * M.clamp((y + 0.5 - (A.y - 3.0)) / (4.0 - A.y)))) / PI

static func bracket(p, x: float, y: float, sx: int, sy: int, L: int, c, hot, a: float) -> void:
	p.line(x, y, x + sx * L, y, c, a)
	p.line(x, y, x, y + sy * L, c, a)
	p.line(x + sx, y + sy, x + sx * 3, y + sy, c, a * 0.6)
	p.dot(x, y, hot, a)

static func ghosts(o: Dictionary, A: Dictionary, PAL: Array):
	var key := "%s:%s" % [o.seed, str(o.palette)]
	if _gcache.has(key):
		return _gcache[key]
	var b := body(A)
	var rows: Dictionary = b.rows
	var gh = LIB.Ghosts.new(D, { ground = func(_x: float) -> float: return 0.0, box = [-40, -58, 68, 9] })
	var y: int = A.y
	while y < 0:
		var r = rows.get(y)
		if r != null:
			for xs in [[r[0] - 1, -1], [r[1] + 1, 1]]:
				var x: int = xs[0]
				var s: int = xs[1]
				if RNG.rand(o.seed, y, s) < 0.6:
					gh.add(scan_t(y, A), SIM.P.MOTE, x, y, s * (30 + 50 * RNG.rand(y, s, 3)), -10 + 20 * RNG.rand(y, s, 4), 0.2 + 0.15 * RNG.rand(y, s, 5), C.WHITE if RNG.rand(y, s, 6) < 0.4 else PAL[5], 0.6)
		y += 3
	_gcache[key] = gh
	return gh

static func draw(p, t: float, o: Dictionary) -> void:
	var PAL: Array = C.fit(o.palette, 8)
	var A: Dictionary = o.actor
	var b := body(A)
	var edge: Array = b.edge
	var rows: Dictionary = b.rows
	var bx0: float = A.x - 4
	var bx1: float = A.x + A.w + 3
	var by0: float = A.y - 4
	var by1 := 3.0
	var lock: float = M.ease("outBack", M.clamp(t / LOCK), 2.2)
	var out: float = M.ease("inCubic", M.clamp((t - LET) / 0.45))
	var spread: float = (1.0 - lock) * 14.0 + out * 12.0
	var gone: bool = t > LET + 0.45 or (t > LET + 0.25 and int(floor((t - LET) * 20.0)) % 2 == 1)
	var vis := 0.0 if gone else 1.0
	var flash: bool = (t > LOCK and t < LOCK + 0.07) or (t > DONE and t < DONE + 0.05) or (t > DONE + 0.12 and t < DONE + 0.17)
	var bc: int = C.WHITE if flash else PAL[5]
	var L := 7
	if vis > 0.0:
		for corner in [[bx0 - spread, by0 - spread, 1, 1], [bx1 + spread, by0 - spread, -1, 1], [bx0 - spread, by1 + spread, 1, -1], [bx1 + spread, by1 + spread, -1, -1]]:
			bracket(p, corner[0], corner[1], corner[2], corner[3], L, bc, C.WHITE, vis)
			p.glow(corner[0], corner[1], 6, PAL[4], 0.35 * vis)
	var lk: float = (t - LOCK) / 0.3
	if lk >= 0.0 and lk < 1.0:
		var e := 3.0 + 10.0 * M.ease("outCubic", lk)
		var c: int = C.WHITE if lk < 0.25 else (PAL[6] if lk < 0.5 else (PAL[5] if lk < 0.75 else PAL[3]))
		p.line(bx0 - e, by0 - e, bx1 + e, by0 - e, c)
		p.line(bx0 - e, by1 + e, bx1 + e, by1 + e, c)
		p.line(bx0 - e, by0 - e, bx0 - e, by1 + e, c)
		p.line(bx1 + e, by0 - e, bx1 + e, by1 + e, c)
	var pulse := 0.0
	if LIB.since(t, DONE, D) < 0.3:
		pulse = 1.0 - LIB.since(t, DONE, D) / 0.3
	var off_y: float = M.lerp(A.y - 2.0, 2.0, M.clamp((t - LET) / 0.4))
	if t > SCAN0:
		for e2 in edge:
			var x: float = e2[0]
			var y: float = e2[1]
			var a: float = t - scan_t(y, A)
			if a < 0.0 or (t > LET and y < off_y):
				continue
			var c: int = C.WHITE if pulse > 0.4 else (C.WHITE if a < 0.07 else (PAL[6] if a < 0.25 else (PAL[5] if a < 0.6 else (PAL[3] if t > LET - 0.3 else PAL[4]))))
			p.px(x, y, c)
	if t > SCAN0 and t < SCAN1:
		var y := int(floor(scan_y(t, A)))
		for k in range(1, 6):
			var r = rows.get(y - k)
			if r != null:
				for x in range(r[0], r[1] + 1):
					if A.mask.data[(y - k - A.y) * A.w + x - A.x] != 0:
						p.blend(x + 0.5, y - k + 0.5, PAL[6] if k < 2 else PAL[5], 0.55 - k * 0.09)
		var xs := int(floor(bx0 - 2.0))
		while xs <= int(ceil(bx1 + 2.0)):
			var r = rows.get(y)
			var inside: bool = r != null and xs >= r[0] and xs <= r[1]
			p.px(xs, y, C.WHITE if inside else PAL[6])
			p.blend(xs + 0.5, y - 0.5, PAL[5], 0.35)
			xs += 1
		p.glow_line(bx0, y, bx1, y, 6, PAL[5], 0.45)
		var r2 = rows.get(y)
		if r2 != null:
			for x in [r2[0] - 0.5, r2[1] + 1.5]:
				SIM.sparkle(p, x, y + 0.5, 2, PAL[6], PAL[5], 0.3)
	var lead: float = M.clamp((t - LOCK) / 0.1)
	if vis > 0.0 and lead > 0.0:
		var px: float = bx1 + spread + 6.0
		var py: float = by0 - spread + 2.0
		var kk: float = M.clamp((t - SCAN0) / (SCAN1 - SCAN0))
		var ok: bool = t > DONE
		p.line(bx1 + spread, by0 - spread, M.lerp(bx1 + spread, px - 1.0, lead), M.lerp(by0 - spread, py + 4.0, lead), PAL[3])
		if lead < 1.0:
			ghosts(o, A, PAL).at(t).draw(p)
			return
		p.line(px - 1, py + 4, px + 1, py + 4, PAL[3])
		var del: float = M.clamp((t - LET) / 0.25)
		var full := "OK" if ok else str(int(floor(kk * 100.0))) + "%"
		var label := full.substr(0, int(ceil(full.length() * (1.0 - del))))
		var blink_ok: bool = ok and int(floor((t - DONE) * 8.0)) % 2 == 0 and t < DONE + 0.5
		if not label.is_empty():
			p.text(label, px + 2.0, py, C.WHITE if blink_ok else PAL[6], { font = "mini", scale = 2.0, shadow = PAL[1] })
		for i in 10:
			if i >= 10.0 * (1.0 - del):
				break
			var on: bool = (i + 1) / 10.0 <= kk + 1e-6 or ok
			p.rect(px + 2.0 + i * 3.0, py + 13.0, 2.0, 3.0, (PAL[6] if ok else PAL[5]) if on else PAL[2])
		p.glow(px + 16.0, py + 6.0, 18.0, PAL[4], 0.2 * vis)
	ghosts(o, A, PAL).at(t).draw(p)
