extends RefCounted

const BITS = preload("res://addons/pixelfx/core/bits.gd")

static func hash(ns: Array) -> int:
	return _hash32(ns)

static func _hash32(ns: Array) -> int:
	var h: int = 0x9e3779b9
	for n in ns:
		h = ((h ^ (int(n) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	return h

static func packed(ns: Array) -> Array:
	var out := []
	for n in ns:
		if n != null:
			out.append(n)
	return out

static func _hash_args(a, b, c, d, e) -> int:
	var h: int = 0x9e3779b9
	if a != null:
		h = ((h ^ (int(a) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if b != null:
		h = ((h ^ (int(b) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if c != null:
		h = ((h ^ (int(c) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if d != null:
		h = ((h ^ (int(d) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if e != null:
		h = ((h ^ (int(e) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	return h

static func rand(a, b = null, c = null, d = null, e = null) -> float:
	var h: int = 0x9e3779b9
	if a != null:
		h = ((h ^ (int(a) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if b != null:
		h = ((h ^ (int(b) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if c != null:
		h = ((h ^ (int(c) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if d != null:
		h = ((h ^ (int(d) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	if e != null:
		h = ((h ^ (int(e) & 0xFFFFFFFF)) * -2048144789) & 0xFFFFFFFF
		h = h ^ (h >> 13)
		h = (h * -1028477387) & 0xFFFFFFFF
		h = h ^ (h >> 16)
	return h / 4294967296.0

static func rng(a, b = null, c = null, d = null, e = null) -> Rng:
	return Rng.new(_hash_args(a, b, c, d, e))

class Rng extends RefCounted:
	var s: int = 1

	func _init(seed = 1) -> void:
		var u: int = int(seed) & 0xFFFFFFFF
		s = u if u != 0 else 1

	func next() -> float:
		s = (s + 0x6d2b79f5) & 0xFFFFFFFF
		var a1: int = s ^ (s >> 15)
		var b1: int = s | 1
		var t: int = ((a1 & 0xFFFF) * b1 + (((a1 >> 16) & 0xFFFF) * (b1 & 0xFFFF) << 16)) & 0xFFFFFFFF
		var a2: int = t ^ (t >> 7)
		var b2: int = t | 61
		var m2: int = ((a2 & 0xFFFF) * b2 + (((a2 >> 16) & 0xFFFF) * (b2 & 0xFFFF) << 16)) & 0xFFFFFFFF
		t = (t ^ ((t + m2) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

	func range(a: float, b: float) -> float:
		return a + (b - a) * next()

	func int_r(a: float, b: float) -> int:
		return int(floor(a + (b + 1.0 - a) * next()))

	func chance(p: float) -> bool:
		return next() < p

	func sign_r() -> int:
		return -1 if next() < 0.5 else 1

	func pick(list: Array):
		return list[int(floor(next() * list.size()))]

	func gauss() -> float:
		return (next() + next() + next() + next() - 2.0) * 1.732
