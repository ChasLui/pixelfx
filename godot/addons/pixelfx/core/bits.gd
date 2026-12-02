extends RefCounted

static func wrap32(v: int) -> int:
	var n := v & 0xFFFFFFFF
	return n if n < 0x80000000 else n - 0x100000000

static func ushr(v: int, n: int) -> int:
	return (v & 0xFFFFFFFF) >> n

static func imul(a: int, b: int) -> int:
	return wrap32(wrap32(a) * wrap32(b))

static func xor32(a: int, b: int) -> int:
	return wrap32(a ^ b)

static func i32(v) -> int:
	return wrap32(int(v))
