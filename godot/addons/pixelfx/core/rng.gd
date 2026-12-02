extends RefCounted

const BITS = preload("res://addons/pixelfx/core/bits.gd")

static func hash(ns: Array) -> int:
	return _hash32(ns)

static func _hash32(ns: Array) -> int:
	var h := 0x9e3779b9
	for n in ns:
		h = BITS.imul(h ^ BITS.i32(n), 0x85ebca6b)
		h = BITS.xor32(h, BITS.ushr(h, 13))
		h = BITS.imul(h, 0xc2b2ae35)
		h = BITS.xor32(h, BITS.ushr(h, 16))
	return h & 0xFFFFFFFF

static func packed(ns: Array) -> Array:
	var out := []
	for n in ns:
		if n != null:
			out.append(n)
	return out

static func rand(a, b = null, c = null, d = null, e = null) -> float:
	return _hash32(packed([a, b, c, d, e])) / 4294967296.0

static func rng(a, b = null, c = null, d = null, e = null) -> Rng:
	return Rng.new(_hash32(packed([a, b, c, d, e])))

class Rng extends RefCounted:
	var s := 1

	func _init(seed = 1) -> void:
		var u: int = seed
		if seed is float:
			u = int(seed)
		u = BITS.wrap32(u)
		s = u if u != 0 else 1

	func next() -> float:
		s = (s + 0x6d2b79f5) & 0xFFFFFFFF
		var t: int = BITS.imul(BITS.xor32(s, BITS.ushr(s, 15)), s | 1)
		t = BITS.xor32(t, BITS.wrap32(t + BITS.imul(BITS.xor32(t, BITS.ushr(t, 7)), t | 61)))
		return ((t ^ BITS.ushr(t, 14)) & 0xFFFFFFFF) / 4294967296.0

	func range(a: float, b: float) -> float:
		return a + (b - a) * next()

	func int_r(a: float, b: float) -> int:
		return int(floor(self.range(a, b + 1.0)))

	func chance(p: float) -> bool:
		return next() < p

	func sign_r() -> int:
		return -1 if next() < 0.5 else 1

	func pick(list: Array):
		return list[int(floor(next() * list.size()))]

	func gauss() -> float:
		return (next() + next() + next() + next() - 2.0) * 1.732
