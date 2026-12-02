const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const FLY = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")
const L = preload("res://addons/pixelfx/fx/status/_lib.gd")

const META := {
	name = "Confused",
	desc = "Head in a spin: a glowing spiral whirls over the head, question marks pop up round it and bob, the eyes dart left and right.",
	tags = ["status", "confused", "confusion", "dizzy", "debuff", "loop"],
	size = Vector2i(60, 78),
	origin = Vector2i(30, 70),
	duration = 2.4,
	loop = true,
	fps = 30,
	bg = "ground",
	actor = 2,
	options = {
		palette = ["#1e0f2e", "#4b2070", "#8a3ab0", "#c66ae0", "#f0a8ff", "#ffffff"],
		marks = ["#2a1608", "#b0701a", "#ffd84a", "#fff4b8"],
		seed = 6,
	},
}

const SHRUG := { turn = 1.0, fx = -13, fy = -26, bx = 14, by = -26, ffx = -3, fbx = 4 }

const ACT := {
	onBody = true,
	poses = [
		[0.0, { turn = 1.0, fx = -13, fy = -26, bx = 14, by = -26, ffx = -3, fbx = 4, x = 0, lean = -2 }],
		[0.6, { turn = 1.0, fx = -13, fy = -23, bx = 14, by = -29, ffx = -3, fbx = 5, fby = -6, x = 1, lean = 1, crouch = 1 }],
		[1.2, { turn = 1.0, fx = -13, fy = -26, bx = 14, by = -26, ffx = -3, fbx = 4, x = 2, lean = 2 }],
		[1.8, { turn = 1.0, fx = -13, fy = -29, bx = 14, by = -23, ffx = -4, fbx = 4, ffy = -6, x = 1, lean = -1, crouch = 1 }],
		[2.4, { turn = 1.0, fx = -13, fy = -26, bx = 14, by = -26, ffx = -3, fbx = 4, x = 0, lean = -2 }],
	],
}

const D := 2.4

static var INK: int = C.rgb(31, 18, 23)

const QS_ROWS := [
	[".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
	[".####.", "##..##", "....##", "...##.", "..##..", "..##..", "......", "..##..", "..##.."],
	[".#####.", "##...##", "##...##", ".....##", "....##.", "...##..", "...##..", ".......", "...##..", "...##.."],
]

const MARKS := [
	{ x = -12.0, y = -5.0, t0 = 0.0, big = 2 },
	{ x = 12.0, y = -8.0, t0 = 0.8, big = 1 },
	{ x = 1.0, y = -17.0, t0 = 1.6, big = 2 },
]

static func spiral(p, F: Array, cx: float, cy: float, t: float) -> void:
	var rot := (t / D) * M.TAU * 2.0
	var turns := 1.8
	var n := 72
	var breathe := 1.0 + 0.08 * M.sin((t / D) * M.TAU * 4.0)
	var at := func(u: float) -> Array:
		var th := u * turns * M.TAU - rot
		var r := (0.8 + 6.6 * u) * breathe
		return [cx + M.cos(th) * r, cy + M.sin(th) * r * 0.9]
	for i in range(1, n + 1):
		var u := float(i) / n
		var a0: Array = at.call(float(i - 1) / n)
		var a1: Array = at.call(u)
		if u > 0.45:
			p.line(a0[0] + 0.5, a0[1] + 0.7, a1[0] + 0.5, a1[1] + 0.7, F[1])
	for i in range(1, n + 1):
		var u := float(i) / n
		var a0: Array = at.call(float(i - 1) / n)
		var a1: Array = at.call(u)
		p.line(a0[0], a0[1], a1[0], a1[1], F[5] if u > 0.88 else (F[4] if u > 0.62 else (F[3] if u > 0.3 else F[2])))
		if i % 6 == 0:
			p.light(a1[0], a1[1], F[3], 0.4 * u)
	var head: Array = at.call(1.0)
	SIM.sparkle(p, head[0], head[1], 2, F[4], F[3], 0.5)
	p.glow(cx, cy, 13, F[3], 0.28)

static func draw_back(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 6)
	var a: Dictionary = o.actor
	p.glow(0, a.y - 7, 16, F[3], 0.22)

static func draw(p, t: float, o: Dictionary) -> void:
	var F := C.fit(o.palette, 6)
	var MM := C.fit(o.marks, 4)
	var a: Dictionary = o.actor
	var look := 1 if int(floor((t / D) * 6.0)) % 2 else -1
	for e in L.eyes(a):
		for px in e.px:
			p.px(a.x + px[0], a.y + px[1], INK)
		p.px(a.x + (e.x0 if look < 0 else e.x1), a.y + e.y0, C.WHITE)
	spiral(p, F, 0, a.y - 7, t)
	var qs := []
	for rows in QS_ROWS:
		qs.append(L.bitmap(rows))
	for m in MARKS:
		var age := L.wpos(t - float(m.t0), D)
		var life := 1.9
		if age > life:
			continue
		var u := age / life
		var pop: float = M.ease("outBack", M.clamp(age / 0.16), 3.0)
		var out := M.clamp((u - 0.82) / 0.18)
		var size := maxi(0, int(M.jround(float(m.big) * pop * (1.0 - out) + (1.0 if pop > 1.1 else 0.0))))
		var bob := M.sin(age * 5.0 + float(m.t0) * 3.0) * 1.6
		var tilt := M.sin(age * 3.3 + float(m.t0)) * 0.8
		if pop < 0.3 or (out > 0.0 and size == 0 and out > 0.6):
			continue
		var x: float = m.x + tilt
		var y: float = a.y + m.y + bob - age * 2.0
		if age < 0.2:
			var k := age / 0.2
			for j in 8:
				var an := (j / 8.0) * M.TAU + 0.2
				var d0 := 4.0 + 7.0 * k
				var d1 := d0 + 3.0 * (1.0 - k)
				p.line(x + M.cos(an) * d0, y + M.sin(an) * d0, x + M.cos(an) * d1, y + M.sin(an) * d1, MM[2] if j % 2 else MM[3], 1.0 - k)
			p.glow(x, y, 16, MM[2], 0.45 * (1.0 - k))
		L.icon(p, x, y, 7, qs[mini(2, size)], [MM[0], MM[1], MM[2], MM[3]])
		p.glow(x, y, 10 + size * 2, MM[2], 0.28 * (1.0 - out))
	FLY.cycle(t, D, 10, o.seed + 2, func(r) -> float: return r.range(0.35, 0.6), func(age: float, life: float, r, _i: int) -> void:
		var th: float = r.range(0, M.TAU)
		var u := age / life
		var d: float = 6.0 + age * r.range(12, 22)
		var x: float = M.cos(th) * d
		var y: float = a.y - 7 + M.sin(th) * d * 0.8
		if M.sin(PI * u) > 0.6 and r.next() < 0.5:
			SIM.sparkle(p, x, y, 1, F[4], F[3], 0.3)
		else:
			p.dot(x, y, F[5] if u < 0.5 else F[4], 1.2 - u))
