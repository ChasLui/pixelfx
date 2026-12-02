const RNG = preload("res://addons/pixelfx/core/rng.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const PTC = preload("res://addons/pixelfx/core/particles.gd")
const SIM = preload("res://addons/pixelfx/core/sim.gd")

const META := {
	name = "Ice crystal",
	desc = "A floating ice crystal turning slowly in its own cold light: its facets brighten and darken as they turn, glints flash on them, frost motes circle it.",
	tags = ["ice", "crystal", "gem", "pickup", "float", "magic", "loop"],
	size = Vector2i(96, 100),
	origin = Vector2i(48, 92),
	duration = 3.0,
	loop = true,
	fps = 30,
	bg = "ground",
	options = {
		palette = ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
		height = 34,
		seed = 21,
	},
}

const TIP := 0.28
const LIGHT := [-0.55, -0.75, -0.45]

static func norm3(v: Array) -> Array:
	var l := sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
	if l == 0.0:
		l = 1.0
	return [v[0] / l, v[1] / l, v[2] / l]

static func crystal_faces(th: float, R: float) -> Array:
	var ct := M.cos(TIP)
	var st := M.sin(TIP)
	var project := func(x: float, y: float, z: float) -> Array:
		return [x, y * ct - z * st, y * st + z * ct]
	var ring := func(y: float) -> Array:
		var out := []
		for k in 6:
			var g: float = th + (k * M.TAU) / 6.0
			out.append(project.call(M.cos(g) * R, y, M.sin(g) * R))
		return out
	var top := ring.call(-R * 0.45)
	var bot := ring.call(R * 0.45)
	var A := project.call(0.0, -R * 2.2, 0.0)
	var Z := project.call(0.0, R * 1.7, 0.0)
	var faces := []
	for k in 6:
		var j := (k + 1) % 6
		faces.append([A, top[j], top[k]])
		faces.append([top[k], top[j], bot[j], bot[k]])
		faces.append([bot[k], bot[j], Z])
	var out := []
	var light := norm3(LIGHT)
	var half := norm3([light[0], light[1], light[2] - 1.0])
	for f in faces:
		var a: Array = f[0]
		var b: Array = f[1]
		var c: Array = f[2]
		var u := [b[0] - a[0], b[1] - a[1], b[2] - a[2]]
		var v := [c[0] - a[0], c[1] - a[1], c[2] - a[2]]
		var nrm := norm3([u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]])
		var cx := 0.0
		var cy := 0.0
		var cz := 0.0
		for q in f:
			cx += q[0]
			cy += q[1]
			cz += q[2]
		cx /= f.size()
		cy /= f.size()
		cz /= f.size()
		if nrm[0] * cx + nrm[1] * cy + nrm[2] * cz < 0.0:
			nrm = [-nrm[0], -nrm[1], -nrm[2]]
		if nrm[2] >= -0.02:
			continue
		var lit := maxf(0.0, nrm[0] * light[0] + nrm[1] * light[1] + nrm[2] * light[2])
		var spec := maxf(0.0, nrm[0] * half[0] + nrm[1] * half[1] + nrm[2] * half[2])
		var pts := []
		for q in f:
			pts.append([q[0], q[1]])
		out.append({ pts = pts, lit = lit, spec = spec, cx = cx, cy = cy })
	return out

static func hull_of(pts: Array) -> Array:
	var P := pts.duplicate()
	P.sort_custom(func(a, b) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		return a[1] < b[1])
	var cross := func(o: Array, a: Array, b: Array) -> float:
		return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
	var lo := []
	for q in P:
		while lo.size() >= 2 and cross.call(lo[lo.size() - 2], lo[lo.size() - 1], q) <= 0.0:
			lo.pop_back()
		lo.append(q)
	var hi := []
	for idx in range(P.size() - 1, -1, -1):
		var q = P[idx]
		while hi.size() >= 2 and cross.call(hi[hi.size() - 2], hi[hi.size() - 1], q) <= 0.0:
			hi.pop_back()
		hi.append(q)
	var out := lo.slice(0, lo.size() - 1)
	out.append_array(hi.slice(0, hi.size() - 1))
	return out

static func motes(p, col: Array, t: float, o: Dictionary, Y: float, front: bool) -> void:
	var D: float = META.duration
	PTC.cycle(t, D, 16, o.seed, func(g: RNG.Rng) -> float: return g.range(1.6, 2.6), func(age: float, life: float, r: RNG.Rng, i: int) -> void:
		var th: float = r.range(0.0, M.TAU) + age * r.range(1.6, 2.6)
		var R: float = r.range(14.0, 22.0)
		var y: float = Y + r.range(-14.0, 12.0) - age * r.range(3.0, 7.0)
		var s := M.sin(th)
		var k := age / life
		if (s >= 0.0) != front:
			return
		var x := M.cos(th) * R
		var yy := y + s * R * 0.3
		var a := minf(1.0, age / 0.2) * ((1.0 - k) / 0.25 if k > 0.75 else 1.0)
		if front:
			p.dot(x, yy, C.WHITE if i % 4 == 0 else col[6], a)
			if i % 4 == 0:
				for e in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					p.dot(x + e[0], yy + e[1], col[5], a)
			p.glow(x, yy, 4.0, col[5], 0.3 * a)
		else:
			p.dot(x, yy, col[4], a * 0.9))

static func draw_back(p, t: float, o: Dictionary) -> void:
	var col := C.fit(o.palette, 8)
	var ph := t / META.duration
	var bob := M.sin(M.TAU * ph) * 2.5
	var Y: float = -o.height + bob
	var s := 1.0 - bob / 12.0
	var rx := 11.0 * s
	for x in range(int(floor(-rx)), int(rx) + 1):
		var f := 1.0 - M.pow(x / rx, 2.0)
		p.blend(x + 0.5, 0.0, col[0], 0.65 * f)
		if absf(x) < rx * 0.6:
			p.blend(x + 0.5, 1.0, col[0], 0.4 * f)
	p.glow(0.0, -1.0, 24.0, col[4], 0.2 + 0.05 * M.sin(M.TAU * ph * 2.0))
	motes(p, col, t, o, Y, false)

static func draw(p, t: float, o: Dictionary) -> void:
	var col := C.fit(o.palette, 8)
	var ph := t / META.duration
	var bob := M.sin(M.TAU * ph) * 2.5
	var Y: float = -o.height + bob
	var R := 8.0
	p.glow(0.0, Y, 34.0, col[3], 0.26)
	p.glow(0.0, Y, 14.0, col[5], 0.18 + 0.08 * M.sin(M.TAU * ph * 3.0))
	var faces := crystal_faces((M.TAU / 6.0) * ph, R)
	var all_pts := []
	for f in faces:
		all_pts.append_array(f.pts)
	var hull := hull_of(all_pts)
	var mx := 0.0
	var my := 0.0
	for pt in hull:
		mx += pt[0]
		my += pt[1]
	mx /= hull.size()
	my /= hull.size()
	var rim := []
	for pt in hull:
		var d := sqrt((pt[0] - mx) * (pt[0] - mx) + (pt[1] - my) * (pt[1] - my))
		if d == 0.0:
			d = 1.0
		rim.append([pt[0] + ((pt[0] - mx) / d) * 1.2, pt[1] + Y + ((pt[1] - my) / d) * 1.2])
	p.poly(rim, col[1])
	for f in faces:
		var ci: int = C.WHITE if f.spec > 0.985 else col[int(M.clamp(M.jround(1.0 + M.pow(f.lit, 1.4) * 6.6), 1, 7))]
		var pts := []
		for pt in f.pts:
			pts.append([pt[0], pt[1] + Y])
		p.poly(pts, ci)
	for f in faces:
		for i in f.pts.size():
			var a: Array = f.pts[i]
			var b: Array = f.pts[(i + 1) % f.pts.size()]
			p.line(a[0], a[1] + Y, b[0], b[1] + Y, col[7] if f.lit > 0.6 else (col[6] if f.lit > 0.3 else col[4]))
	for f in faces:
		if f.spec > 0.96:
			SIM.sparkle(p, f.cx, f.cy + Y, int(M.jround(2.0 + (f.spec - 0.96) * 150.0)), col[6], col[4], 0.5)
	var g := fmod(ph * 2.0, 1.0)
	if g < 0.12:
		SIM.sparkle(p, 0.0, Y - R * 2.2 * M.cos(TIP), int(M.jround(5.0 * M.sin((g / 0.12) * PI))), col[6], col[4], 0.6)
	motes(p, col, t, o, Y, true)
