extends RefCounted

const MATH = preload("res://addons/pixelfx/core/math.gd")

static func bolt(r, x0: float, y0: float, x1: float, y1: float, opts := {}) -> Array:
	var jag: float = opts.get("jag", 0.22)
	var depth := int(opts.get("depth", 5))
	var pts := [[x0, y0], [x1, y1]]
	for _d in depth:
		var next := [pts[0]]
		for i in range(1, pts.size()):
			var a: Array = pts[i - 1]
			var b: Array = pts[i]
			var dx: float = b[0] - a[0]
			var dy: float = b[1] - a[1]
			var length := sqrt(dx * dx + dy * dy)
			var off: float = (r.next() * 2.0 - 1.0) * jag * length
			var span := length if length != 0.0 else 1.0
			next.append([(a[0] + b[0]) / 2.0 + (-dy / span) * off, (a[1] + b[1]) / 2.0 + (dx / span) * off])
			next.append(pts[i])
		pts = next
	return pts

static func forks(r, path: Array, opts := {}) -> Array:
	var count := int(opts.get("count", 3))
	var length: float = opts.get("len", 20.0)
	var jag: float = opts.get("jag", 0.3)
	var spread: float = opts.get("spread", 0.9)
	var out := []
	for _k in count:
		var i := 1 + int(floor(r.next() * (path.size() - 2)))
		var base: Array = path[i]
		var prev: Array = path[i - 1]
		var x: float = base[0]
		var y: float = base[1]
		var side := -1.0 if r.next() < 0.5 else 1.0
		var angle: float = MATH.atan2(y - prev[1], x - prev[0]) + side * spread * (0.4 + 0.6 * r.next())
		var ln: float = length * (0.4 + 0.6 * r.next())
		out.append(bolt(r, x, y, x + MATH.cos(angle) * ln, y + MATH.sin(angle) * ln, { jag = jag, depth = 3 }))
	return out

static func star(cx: float, cy: float, r0: float, r1: float, n := 5, rot := -PI / 2.0) -> Array:
	var pts := []
	for i in n * 2:
		var a := rot + (i * PI) / n
		var rr := r0 if i % 2 else r1
		pts.append([cx + MATH.cos(a) * rr, cy + MATH.sin(a) * rr])
	return pts

static func ngon(cx: float, cy: float, r: float, n := 6, rot := 0.0) -> Array:
	var pts := []
	for i in n:
		var a := rot + (i * MATH.TAU) / n
		pts.append([cx + MATH.cos(a) * r, cy + MATH.sin(a) * r])
	return pts

static func trail(pos: Callable, t: float, n: int, dt: float) -> Array:
	var out := []
	for i in n:
		out.append(pos.call(maxf(0.0, t - i * dt)))
	return out
