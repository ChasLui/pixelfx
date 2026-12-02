extends RefCounted

const RNG = preload("res://addons/pixelfx/core/rng.gd")
const M = preload("res://addons/pixelfx/core/math.gd")

static func fly(x: float, y: float, vx: float, vy: float, t: float, g := 0.0, drag := 0.0) -> Array:
	if drag <= 0.0:
		return [x + vx * t, y + vy * t + 0.5 * g * t * t]
	var f := (1.0 - M.exp(-drag * t)) / drag
	var vt := g / drag
	return [x + vx * f, y + vt * t + (vy - vt) * f]

static func flyV(vx: float, vy: float, t: float, g := 0.0, drag := 0.0) -> Array:
	if drag <= 0.0:
		return [vx, vy + g * t]
	var e := M.exp(-drag * t)
	var vt := g / drag
	return [vx * e, vt + (vy - vt) * e]

static func burst(n: int, seed, fn: Callable) -> void:
	for i in n:
		fn.call(RNG.rng(seed, i), i)

static func cycle(t: float, period: float, count: int, seed, life, fn: Callable) -> void:
	for i in count:
		var g = RNG.rng(seed, i, 911)
		var born: float = g.next() * period
		var L: float = life.call(g) if life is Callable else float(life)
		var age := fposmod(t - born, period)
		while age < L:
			fn.call(age, L, RNG.rng(seed, i), i)
			age += period

static func stream(t: float, t0: float, t1: float, rate: float, seed, life, fn: Callable) -> void:
	var n := int(floor((minf(t, t1) - t0) * rate))
	for i in range(0, n + 1):
		var born := t0 + i / rate
		var g = RNG.rng(seed, i, 911)
		var L: float = life.call(g) if life is Callable else float(life)
		var age := t - born
		if age >= 0.0 and age < L:
			fn.call(age, L, RNG.rng(seed, i), i)
