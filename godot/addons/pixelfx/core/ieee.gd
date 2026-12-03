extends RefCounted

# fdlibm-derived double math, ported from V8 src/base/ieee754.cc.
# Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
# Developed at SunSoft, a Sun Microsystems, Inc. business.
# Permission to use, copy, modify, and distribute this software is freely granted,
# provided that this notice is preserved.

static var _bits := PackedByteArray()

static func b64(x: float) -> int:
	if _bits.is_empty():
		_bits.resize(8)
	_bits.encode_double(0, x)
	return _bits.decode_u64(0)

static func f64(bits: int) -> float:
	if _bits.is_empty():
		_bits.resize(8)
	_bits.encode_u64(0, bits)
	return _bits.decode_double(0)

static func hi(x: float) -> int:
	return b64(x) >> 32

static func lo(x: float) -> int:
	return b64(x) & 0xFFFFFFFF

static func words(h: int, l: int) -> float:
	return f64(((h & 0xFFFFFFFF) << 32) | (l & 0xFFFFFFFF))

static func set_hi(x: float, h: int) -> float:
	return f64((b64(x) & 0xFFFFFFFF) | ((h & 0xFFFFFFFF) << 32))

static func set_lo(x: float, l: int) -> float:
	return f64((b64(x) & -4294967296) | (l & 0xFFFFFFFF))

static func scalbn(x: float, n: int) -> float:
	var two54 := 1.80143985094819840000e+16
	var twom54 := words(0x3C900000, 0x00000000)
	var huge := 1.0e300
	var tiny := words(0x01A56E1F, 0xC2F8F359)
	var hx := hi(x)
	var lx := lo(x)
	var k := (hx & 0x7FF00000) >> 20
	if k == 0:
		if (lx | (hx & 0x7FFFFFFF)) == 0:
			return x
		x *= two54
		hx = hi(x)
		k = ((hx & 0x7FF00000) >> 20) - 54
		if n < -50000:
			return tiny * x
	if k == 0x7FF:
		return x + x
	k = k + n
	if k > 0x7FE:
		return huge * _copysign(huge, x)
	if k > 0:
		return set_hi_exact(x, (hx & 0x800FFFFF) | (k << 20))
	if k <= -54:
		if n > 50000:
			return huge * _copysign(huge, x)
		return tiny * _copysign(tiny, x)
	k += 54
	x *= twom54
	return set_hi_exact(x, (hx & 0x800FFFFF) | (k << 20))

static func _copysign(mag: float, src: float) -> float:
	return absf(mag) if src >= 0.0 or (src == 0.0 and not is_negative_zero(src)) else -absf(mag)

static func is_negative_zero(x: float) -> bool:
	return x == 0.0 and (b64(x) & -4294967296) != 0

static func set_hi_exact(x: float, h: int) -> float:
	return f64((b64(x) & 0xFFFFFFFF) | ((h & 0xFFFFFFFF) << 32))

const TWO_OVER_PI := [
	0xA2F983, 0x6E4E44, 0x1529FC, 0x2757D1, 0xF534DD, 0xC0DB62, 0x95993C,
	0x439041, 0xFE5163, 0xABDEBB, 0xC561B7, 0x246E3A, 0x424DD2, 0xE00649,
	0x2EEA09, 0xD1921C, 0xFE1DEB, 0x1CB129, 0xA73EE8, 0x8235F5, 0x2EBB44,
	0x84E99C, 0x7026B4, 0x5F7E41, 0x3991D6, 0x398353, 0x39F49C, 0x845F8B,
	0xBDF928, 0x3B1FF8, 0x97FFDE, 0x05980F, 0xEF2F11, 0x8B5A0A, 0x6D1F6D,
	0x367ECF, 0x27CB09, 0xB74F46, 0x3F669E, 0x5FEA2D, 0x7527BA, 0xC7EBE5,
	0xF17B3D, 0x0739F7, 0x8A5292, 0xEA6BFB, 0x5FB11F, 0x8D5D08, 0x560330,
	0x46FC7B, 0x6BABF0, 0xCFBC20, 0x9AF436, 0x1DA9E3, 0x91615E, 0xE61B08,
	0x659985, 0x5F14A0, 0x68408D, 0xFFD880, 0x4D7327, 0x310606, 0x1556CA,
	0x73A8C9, 0x60E27B, 0xC08C6B,
]

const NPIO2_HW := [
	0x3FF921FB, 0x400921FB, 0x4012D97C, 0x401921FB, 0x401F6A7A, 0x4022D97C,
	0x4025FDBB, 0x402921FB, 0x402C463A, 0x402F6A7A, 0x4031475C, 0x4032D97C,
	0x40346B9C, 0x4035FDBB, 0x40378FDB, 0x403921FB, 0x403AB41B, 0x403C463A,
	0x403DD85A, 0x403F6A7A, 0x40407E4C, 0x4041475C, 0x4042106C, 0x4042D97C,
	0x4043A28C, 0x40446B9C, 0x404534AC, 0x4045FDBB, 0x4046C6CB, 0x40478FDB,
	0x404858EB, 0x404921FB,
]

static func rem_pio2(x: float) -> Array:
	var zero := 0.0
	var half := 5.00000000000000000000e-01
	var two24 := 1.67772160000000000000e+07
	var invpio2 := words(0x3FE45F30, 0x6DC9C883)
	var pio2_1 := words(0x3FF921FB, 0x54400000)
	var pio2_1t := 6.07710050650619224932e-11
	var pio2_2 := 6.07710050630396597660e-11
	var pio2_2t := 2.02226624879595063154e-21
	var pio2_3 := 2.02226624871116645580e-21
	var pio2_3t := 8.47842766036889956997e-32
	var y0 := 0.0
	var y1 := 0.0
	var hx := hi(x)
	var ix := hx & 0x7FFFFFFF
	if ix <= 0x3FE921FB:
		return [0, x, 0.0]
	if ix < 0x4002D97C:
		var z := 0.0
		if hx > 0:
			z = x - pio2_1
			if ix != 0x3FF921FB:
				y0 = z - pio2_1t
				y1 = (z - y0) - pio2_1t
			else:
				z -= pio2_2
				y0 = z - pio2_2t
				y1 = (z - y0) - pio2_2t
			return [1, y0, y1]
		else:
			z = x + pio2_1
			if ix != 0x3FF921FB:
				y0 = z + pio2_1t
				y1 = (z - y0) + pio2_1t
			else:
				z += pio2_2
				y0 = z + pio2_2t
				y1 = (z - y0) + pio2_2t
			return [-1, y0, y1]
	if ix <= 0x413921FB:
		var t := absf(x)
		var n := int(floor(t * invpio2 + half))
		var fn := float(n)
		var r := t - fn * pio2_1
		var w := fn * pio2_1t
		if n < 32 and ix != NPIO2_HW[n - 1]:
			y0 = r - w
		else:
			var j := ix >> 20
			y0 = r - w
			var high := hi(y0)
			var i := j - ((high >> 20) & 0x7FF)
			if i > 16:
				t = r
				w = fn * pio2_2
				r = t - w
				w = fn * pio2_2t - ((t - r) - w)
				y0 = r - w
				high = hi(y0)
				i = j - ((high >> 20) & 0x7FF)
				if i > 49:
					t = r
					w = fn * pio2_3
					r = t - w
					w = fn * pio2_3t - ((t - r) - w)
					y0 = r - w
		y1 = (r - y0) - w
		if hx < 0:
			return [-n, -y0, -y1]
		return [n, y0, y1]
	if ix >= 0x7FF00000:
		var nanv := x - x
		return [0, nanv, nanv]
	var low := lo(x)
	var z := set_lo(0.0, low)
	var e0 := (ix >> 20) - 1046
	z = set_hi(z, ix - ((e0 << 20) & 0xFFFFFFFF))
	var tx := [0.0, 0.0, 0.0]
	for i in 2:
		tx[i] = float(int(z))
		z = (z - tx[i]) * two24
	tx[2] = z
	var nx := 3
	while tx[nx - 1] == zero:
		nx -= 1
	var n2 := k_rem_pio2(tx, e0, nx, 2)
	y0 = tx[3]
	y1 = tx[4]
	if hx < 0:
		return [-n2, -y0, -y1]
	return [n2, y0, y1]

const INIT_JK := [2, 3, 4, 6]

static var PIO2: Array[float] = [
	1.57079625129699707031e+00,
	words(0x3E74442D, 0x00000000),
	words(0x3CF84698, 0x80000000),
	words(0x3B78CC51, 0x60000000),
	1.27065575308067607349e-29,
	1.22933308981111328932e-36,
	2.73370053816464559624e-44,
	2.16741683877804819444e-51,
]

static func k_rem_pio2(x: Array, e0: int, nx: int, prec: int) -> int:
	var one := 1.0
	var two24 := 1.67772160000000000000e+07
	var twon24 := 5.96046447753906250000e-08
	var jk: int = INIT_JK[prec]
	var jp := jk
	var jx := nx - 1
	var jv := (e0 - 3) / 24
	if jv < 0:
		jv = 0
	var q0 := e0 - 24 * (jv + 1)
	var f := []
	var q := []
	var fq := []
	var iq := []
	f.resize(40)
	q.resize(40)
	fq.resize(40)
	iq.resize(40)
	var j := jv - jx
	var m := jx + jk
	for i in range(m + 1):
		f[i] = 0.0 if j < 0 else float(TWO_OVER_PI[j])
		j += 1
	for i in range(jk + 1):
		var fw := 0.0
		for jj in range(jx + 1):
			fw += x[jj] * f[jx + i - jj]
		q[i] = fw
	var jz := jk
	var z := 0.0
	var n := 0
	var ih := 0
	var carry := 0
	while true:
		j = jz
		z = q[jz]
		var i := 0
		while j > 0:
			var fw := float(int(twon24 * z))
			iq[i] = int(z - two24 * fw)
			z = q[j - 1] + fw
			i += 1
			j -= 1
		z = scalbn(z, q0)
		z -= 8.0 * floor(z * 0.125)
		n = int(z)
		z -= float(n)
		ih = 0
		if q0 > 0:
			i = iq[jz - 1] >> (24 - q0)
			n += i
			iq[jz - 1] -= i << (24 - q0)
			ih = iq[jz - 1] >> (23 - q0)
		elif q0 == 0:
			ih = iq[jz - 1] >> 23
		elif z >= 0.5:
			ih = 2
		if ih > 0:
			n += 1
			carry = 0
			for ii in range(jz):
				var jj2 = iq[ii]
				if carry == 0:
					if jj2 != 0:
						carry = 1
						iq[ii] = 0x1000000 - jj2
				else:
					iq[ii] = 0xFFFFFF - jj2
			if q0 > 0:
				if q0 == 1:
					iq[jz - 1] &= 0x7FFFFF
				elif q0 == 2:
					iq[jz - 1] &= 0x3FFFFF
			if ih == 2:
				z = one - z
				if carry != 0:
					z -= scalbn(one, q0)
		if z == 0.0:
			var jjv := 0
			for ii in range(jz - 1, jk - 1, -1):
				jjv |= iq[ii]
			if jjv == 0:
				var k := 1
				while jk >= k and iq[jk - k] == 0:
					k += 1
				for ii in range(jz + 1, jz + k + 1):
					f[jx + ii] = float(TWO_OVER_PI[jv + ii])
					var fw2 := 0.0
					for jj3 in range(jx + 1):
						fw2 += x[jj3] * f[jx + ii - jj3]
					q[ii] = fw2
				jz += k
				continue
		break
	if z == 0.0:
		jz -= 1
		q0 -= 24
		while iq[jz] == 0:
			jz -= 1
			q0 -= 24
	else:
		z = scalbn(z, -q0)
		if z >= two24:
			var fw3 := float(int(twon24 * z))
			iq[jz] = int(z - two24 * fw3)
			jz += 1
			q0 += 24
			iq[jz] = int(fw3)
		else:
			iq[jz] = int(z)
	var fw4 := scalbn(one, q0)
	for i2 in range(jz, -1, -1):
		q[i2] = fw4 * float(iq[i2])
		fw4 *= twon24
	for i3 in range(jz, -1, -1):
		var fw5 := 0.0
		var k2 := 0
		while k2 <= jp and k2 <= jz - i3:
			fw5 += PIO2[k2] * q[i3 + k2]
			k2 += 1
		fq[jz - i3] = fw5
	var fw6 := 0.0
	for i4 in range(jz, -1, -1):
		fw6 += fq[i4]
	var y0 := fw6 if ih == 0 else -fw6
	var fw7: float = fq[0] - fw6
	for i5 in range(1, jz + 1):
		fw7 += fq[i5]
	var y1: float = fw7 if ih == 0 else -fw7
	x.append(y0)
	x.append(y1)
	return n & 7

static func k_cos(x: float, y: float) -> float:
	var one := 1.0
	var C1 := 4.16666666666666019037e-02
	var C2 := -1.38888888888741095749e-03
	var C3 := 2.48015872894767294178e-05
	var C4 := -2.75573143513906633035e-07
	var C5 := words(0x3E21EE9E, 0xBDB4B1C4)
	var C6 := -words(0x3DA8FAE9, 0xBE8838D4)
	var ix := hi(x) & 0x7FFFFFFF
	if ix < 0x3E400000:
		if int(x) == 0:
			return one
	var z := x * x
	var r := z * (C1 + z * (C2 + z * (C3 + z * (C4 + z * (C5 + z * C6)))))
	if ix < 0x3FD33333:
		return one - (0.5 * z - (z * r - x * y))
	var qx := 0.0
	if ix > 0x3FE90000:
		qx = 0.28125
	else:
		qx = words(ix - 0x00200000, 0)
	var iz := 0.5 * z - qx
	var a := one - qx
	return a - (iz - (z * r - x * y))

static func k_sin(x: float, y: float, iy: int) -> float:
	var half := 5.00000000000000000000e-01
	var S1 := -1.66666666666666324348e-01
	var S2 := 8.33333333332248946124e-03
	var S3 := -1.98412698298579493134e-04
	var S4 := 2.75573137070700676789e-06
	var S5 := -words(0x3E5AE5E6, 0x8A2B9CEB)
	var S6 := 1.58969099521155010221e-10
	var ix := hi(x) & 0x7FFFFFFF
	if ix < 0x3E400000:
		if int(x) == 0:
			return x
	var z := x * x
	var v := z * x
	var r := S2 + z * (S3 + z * (S4 + z * (S5 + z * S6)))
	if iy == 0:
		return x + v * (S1 + z * r)
	return x - ((z * (half * y - v * r) - y) - v * S1)

static func k_tan(x: float, y: float, iy: int) -> float:
	var t0 := 3.33333333333334091986e-01
	var t1 := 1.33333333333201242699e-01
	var t2 := 5.39682539762260521377e-02
	var t3 := 2.18694882948595424599e-02
	var t4 := 8.86323982359930005737e-03
	var t5 := words(0x3F6D6D22, 0xC9560328)
	var t6 := 1.45620945432529025516e-03
	var t7 := 5.88041240820264096874e-04
	var t8 := 2.46463134818469906812e-04
	var t9 := 7.81794442939557092300e-05
	var t10 := 7.14072491382608190305e-05
	var t11 := -1.85586374855275456654e-05
	var t12 := 2.59073051863633712884e-05
	var one := 1.0
	var pio4 := 7.85398163397448278999e-01
	var pio4lo := words(0x3C81A626, 0x33145C07)
	var hx := hi(x)
	var ix := hx & 0x7FFFFFFF
	if ix < 0x3E300000:
		if int(x) == 0:
			var low := lo(x)
			if (ix | low | (iy + 1)) == 0:
				return one / absf(x)
			if iy == 1:
				return x
			var z0 := x + y
			var w0 := z0
			var zz := set_lo(z0, 0)
			var vv := y - (zz - x)
			var t := -one / w0
			var aa := t
			t = set_lo(t, 0)
			var ss := one + t * zz
			return t + aa * (ss + t * vv)
	if ix >= 0x3FE59428:
		if hx < 0:
			x = -x
			y = -y
		var zx := pio4 - x
		var wx := pio4lo - y
		x = zx + wx
		y = 0.0
	var z := x * x
	var w := z * z
	var r := t1 + w * (t3 + w * (t5 + w * (t7 + w * (t9 + w * t11))))
	var v := z * (t2 + w * (t4 + w * (t6 + w * (t8 + w * (t10 + w * t12)))))
	var s := z * x
	r = y + z * (s * (r + v) + y)
	r += t0 * s
	w = x + r
	if ix >= 0x3FE59428:
		v = float(iy)
		var signv := 1.0 - float((hx >> 30) & 2)
		return signv * (v - 2.0 * (x - (w * w / (w + v) - r)))
	if iy == 1:
		return w
	z = w
	z = set_lo(z, 0)
	v = r - (z - x)
	var t2v := -1.0 / w
	var a2 := t2v
	t2v = set_lo(t2v, 0)
	s = 1.0 + t2v * z
	return t2v + a2 * (s + t2v * v)

static func sin(x: float) -> float:
	var z := 0.0
	var ix := hi(x) & 0x7FFFFFFF
	if ix <= 0x3FE921FB:
		return k_sin(x, z, 0)
	if ix >= 0x7FF00000:
		return x - x
	var y := rem_pio2(x)
	var n: int = y[0]
	var y0: float = y[1]
	var y1: float = y[2]
	match n & 3:
		0:
			return k_sin(y0, y1, 1)
		1:
			return k_cos(y0, y1)
		2:
			return -k_sin(y0, y1, 1)
		_:
			return -k_cos(y0, y1)

static func cos(x: float) -> float:
	var z := 0.0
	var ix := hi(x) & 0x7FFFFFFF
	if ix <= 0x3FE921FB:
		return k_cos(x, z)
	if ix >= 0x7FF00000:
		return x - x
	var y := rem_pio2(x)
	var n: int = y[0]
	var y0: float = y[1]
	var y1: float = y[2]
	match n & 3:
		0:
			return k_cos(y0, y1)
		1:
			return -k_sin(y0, y1, 1)
		2:
			return -k_cos(y0, y1)
		_:
			return k_sin(y0, y1, 1)

static func tan(x: float) -> float:
	var z := 0.0
	var ix := hi(x) & 0x7FFFFFFF
	if ix <= 0x3FE921FB:
		return k_tan(x, z, 1)
	if ix >= 0x7FF00000:
		return x - x
	var y := rem_pio2(x)
	var n: int = y[0]
	return k_tan(y[1], y[2], 1 - ((n & 1) << 1))

static func asin(x: float) -> float:
	var one := 1.0
	var huge := 1.000e+300
	var pio2_hi := 1.57079632679489655800e+00
	var pio2_lo := words(0x3C91A626, 0x33145C07)
	var pio4_hi := 7.85398163397448278999e-01
	var pS0 := 1.66666666666666657415e-01
	var pS1 := -3.25565818622400915405e-01
	var pS2 := words(0x3FC9C155, 0x0E884455)
	var pS3 := -4.00555345006794114027e-02
	var pS4 := 7.91534994289814532176e-04
	var pS5 := 3.47933107596021167570e-05
	var qS1 := -2.40339491173441421878e+00
	var qS2 := 2.02094576023350569471e+00
	var qS3 := -6.88283971605453293030e-01
	var qS4 := 7.70381505559019352791e-02
	var t := 0.0
	var hx := hi(x)
	var ix := hx & 0x7FFFFFFF
	if ix >= 0x3FF00000:
		var lx := lo(x)
		if ((ix - 0x3FF00000) | lx) == 0:
			return x * pio2_hi + x * pio2_lo
		return NAN
	elif ix < 0x3FE00000:
		if ix < 0x3E400000:
			if huge + x > one:
				return x
		else:
			t = x * x
		var p := t * (pS0 + t * (pS1 + t * (pS2 + t * (pS3 + t * (pS4 + t * pS5)))))
		var q := one + t * (qS1 + t * (qS2 + t * (qS3 + t * qS4)))
		var w := p / q
		return x + x * w
	var w2 := one - absf(x)
	t = w2 * 0.5
	var p2 := t * (pS0 + t * (pS1 + t * (pS2 + t * (pS3 + t * (pS4 + t * pS5)))))
	var q2 := one + t * (qS1 + t * (qS2 + t * (qS3 + t * qS4)))
	var s := sqrt(t)
	if ix >= 0x3FEF3333:
		var w3 := p2 / q2
		t = pio2_hi - (2.0 * (s + s * w3) - pio2_lo)
	else:
		var w4 := set_lo(s, 0)
		var c := (t - w4 * w4) / (s + w4)
		var r := p2 / q2
		var p3 := 2.0 * s * r - (pio2_lo - 2.0 * c)
		var q3 := pio4_hi - 2.0 * w4
		t = pio4_hi - (p3 - q3)
	return t if hx > 0 else -t

static func acos(x: float) -> float:
	var one := 1.0
	var pi := 3.14159265358979311600e+00
	var pio2_hi := 1.57079632679489655800e+00
	var pio2_lo := words(0x3C91A626, 0x33145C07)
	var pS0 := 1.66666666666666657415e-01
	var pS1 := -3.25565818622400915405e-01
	var pS2 := words(0x3FC9C155, 0x0E884455)
	var pS3 := -4.00555345006794114027e-02
	var pS4 := 7.91534994289814532176e-04
	var pS5 := 3.47933107596021167570e-05
	var qS1 := -2.40339491173441421878e+00
	var qS2 := 2.02094576023350569471e+00
	var qS3 := -6.88283971605453293030e-01
	var qS4 := 7.70381505559019352791e-02
	var hx := hi(x)
	var ix := hx & 0x7FFFFFFF
	if ix >= 0x3FF00000:
		var lx := lo(x)
		if ((ix - 0x3FF00000) | lx) == 0:
			if hx > 0:
				return 0.0
			return pi + 2.0 * pio2_lo
		return NAN
	if ix < 0x3FE00000:
		if ix <= 0x3C600000:
			return pio2_hi + pio2_lo
		var z := x * x
		var p := z * (pS0 + z * (pS1 + z * (pS2 + z * (pS3 + z * (pS4 + z * pS5)))))
		var q := one + z * (qS1 + z * (qS2 + z * (qS3 + z * qS4)))
		var r := p / q
		return pio2_hi - (x - (pio2_lo - x * r))
	elif hx < 0:
		var z2 := (one + x) * 0.5
		var p2 := z2 * (pS0 + z2 * (pS1 + z2 * (pS2 + z2 * (pS3 + z2 * (pS4 + z2 * pS5)))))
		var q2 := one + z2 * (qS1 + z2 * (qS2 + z2 * (qS3 + z2 * qS4)))
		var s2 := sqrt(z2)
		var r2 := p2 / q2
		var w2 := r2 * s2 - pio2_lo
		return pi - 2.0 * (s2 + w2)
	else:
		var z3 := (one - x) * 0.5
		var s3 := sqrt(z3)
		var df := set_lo(s3, 0)
		var c := (z3 - df * df) / (s3 + df)
		var p4 := z3 * (pS0 + z3 * (pS1 + z3 * (pS2 + z3 * (pS3 + z3 * (pS4 + z3 * pS5)))))
		var q4 := one + z3 * (qS1 + z3 * (qS2 + z3 * (qS3 + z3 * qS4)))
		var r4 := p4 / q4
		var w4 := r4 * s3 + c
		return 2.0 * (df + w4)

const ATANHI := [
	4.63647609000806093515e-01,
	7.85398163397448278999e-01,
	9.82793723247329054082e-01,
	1.57079632679489655800e+00,
]

static var ATANLO: Array[float] = [
	words(0x3C7A2B7F, 0x222F65E2),
	words(0x3C81A626, 0x33145C07),
	1.39033110312309984516e-17,
	words(0x3C91A626, 0x33145C07),
]

static var AT: Array[float] = [
	3.33333333333329318027e-01,
	-1.99999999998764832476e-01,
	1.42857142725034663711e-01,
	-1.11111104054623557880e-01,
	9.09088713343650656196e-02,
	-7.69187620504482999495e-02,
	6.66107313738753120669e-02,
	-words(0x3FADDE2D, 0x52DEFD9A),
	4.97687799461593236017e-02,
	-3.65315727442169155270e-02,
	1.62858201153657823623e-02,
]

static func atan(x: float) -> float:
	var one := 1.0
	var huge := 1.0e300
	var hx := hi(x)
	var ix := hx & 0x7FFFFFFF
	if ix >= 0x44100000:
		var low := lo(x)
		if ix > 0x7FF00000 or (ix == 0x7FF00000 and low != 0):
			return x + x
		if hx > 0:
			return ATANHI[3] + ATANLO[3]
		return -ATANHI[3] - ATANLO[3]
	var id := -1
	if ix < 0x3FDC0000:
		if ix < 0x3E400000:
			if huge + x > one:
				return x
		id = -1
	else:
		x = absf(x)
		if ix < 0x3FF30000:
			if ix < 0x3FE60000:
				id = 0
				x = (2.0 * x - one) / (2.0 + x)
			else:
				id = 1
				x = (x - one) / (x + one)
		else:
			if ix < 0x40038000:
				id = 2
				x = (x - 1.5) / (one + 1.5 * x)
			else:
				id = 3
				x = -1.0 / x
	var z := x * x
	var w := z * z
	var s1 := z * (AT[0] + w * (AT[2] + w * (AT[4] + w * (AT[6] + w * (AT[8] + w * AT[10])))))
	var s2 := w * (AT[1] + w * (AT[3] + w * (AT[5] + w * (AT[7] + w * AT[9]))))
	if id < 0:
		return x - x * (s1 + s2)
	z = ATANHI[id] - ((x * (s1 + s2) - ATANLO[id]) - x)
	return -z if hx < 0 else z

static func atan2(y: float, x: float) -> float:
	var tiny := words(0x01A56E1F, 0xC2F8F359)
	var zero := 0.0
	var pi_o_4 := 7.8539816339744827900E-01
	var pi_o_2 := 1.5707963267948965580E+00
	var pi := 3.1415926535897931160E+00
	var pi_lo := words(0x3CA1A626, 0x33145C07)
	var hx := hi(x)
	var lx := lo(x)
	var ix := hx & 0x7FFFFFFF
	var hy := hi(y)
	var ly := lo(y)
	var iy := hy & 0x7FFFFFFF
	var lx_bad := lx != 0
	if (lx == 0 and ix > 0x7FF00000) or (ly == 0 and iy > 0x7FF00000):
		return x + y
	if hx == 0x3FF00000 and lx == 0:
		return atan(y)
	var m := ((hy >> 31) & 1) | ((hx >> 30) & 2)
	if (iy | ly) == 0:
		match m:
			0, 1:
				return y
			2:
				return pi + tiny
			_:
				return -pi - tiny
	if (ix | lx) == 0:
		return -pi_o_2 - tiny if hy < 0 else pi_o_2 + tiny
	if ix == 0x7FF00000:
		if iy == 0x7FF00000:
			match m:
				0:
					return pi_o_4 + tiny
				1:
					return -pi_o_4 - tiny
				2:
					return 3.0 * pi_o_4 + tiny
				_:
					return -3.0 * pi_o_4 - tiny
		else:
			match m:
				0:
					return zero
				1:
					return -zero
				2:
					return pi + tiny
				_:
					return -pi - tiny
	if iy == 0x7FF00000:
		return -pi_o_2 - tiny if hy < 0 else pi_o_2 + tiny
	var k := (iy - ix) >> 20
	var z := 0.0
	if k > 60:
		z = pi_o_2 + 0.5 * pi_lo
		m &= 1
	elif hx < 0 and k < -60:
		z = 0.0
	else:
		z = atan(absf(y / x))
	match m:
		0:
			return z
		1:
			return -z
		2:
			return pi - (z - pi_lo)
		_:
			return (z - pi_lo) - pi

static func exp(x: float) -> float:
	var one := 1.0
	var o_threshold := 7.09782712893383973096e+02
	var u_threshold := -7.45133219101941108420e+02
	var ln2HI := 6.93147180369123816490e-01
	var ln2LO := 1.90821492927058770002e-10
	var invln2 := words(0x3FF71547, 0x652B82FE)
	var P1 := 1.66666666666666019037e-01
	var P2 := -2.77777777770155933842e-03
	var P3 := 6.61375632143793436117e-05
	var P4 := -1.65339022054652515390e-06
	var P5 := words(0x3E663769, 0x72BEA4D0)
	var E := 2.718281828459045
	var huge := 1.0e+300
	var twom1000 := words(0x01700000, 0x00000000)
	var two1023 := words(0x7FE00000, 0x00000000)
	var y := 0.0
	var hi_v := 0.0
	var lo_v := 0.0
	var k := 0
	var hx := hi(x)
	var xsb := (hx >> 31) & 1
	hx &= 0x7FFFFFFF
	if hx >= 0x40862E42:
		if hx >= 0x7FF00000:
			var lx := lo(x)
			if ((hx & 0xFFFFF) | lx) != 0:
				return x + x
			return x if xsb == 0 else 0.0
		if x > o_threshold:
			return huge * huge
		if x < u_threshold:
			return twom1000 * twom1000
	if hx > 0x3FD62E42:
		if hx < 0x3FF0A2B2:
			if x == 1.0:
				return E
			hi_v = x - (ln2HI if xsb == 0 else -ln2HI)
			lo_v = ln2LO if xsb == 0 else -ln2LO
			k = 1 - xsb - xsb
		else:
			var half := 0.5 if xsb == 0 else -0.5
			k = int(invln2 * x + half)
			var t := float(k)
			hi_v = x - t * ln2HI
			lo_v = t * ln2LO
		x = hi_v - lo_v
	elif hx < 0x3E300000:
		if huge + x > one:
			return one + x
	else:
		k = 0
	var t2 := x * x
	var twopk := 0.0
	if k >= -1021:
		twopk = words(0x3FF00000 + ((k << 20) & 0xFFFFFFFF), 0)
	else:
		twopk = words(0x3FF00000 + (((k + 1000) << 20) & 0xFFFFFFFF), 0)
	var c := x - t2 * (P1 + t2 * (P2 + t2 * (P3 + t2 * (P4 + t2 * P5))))
	if k == 0:
		return one - ((x * c) / (c - 2.0) - x)
	y = one - ((lo_v - (x * c) / (2.0 - c)) - hi_v)
	if k >= -1021:
		if k == 1024:
			return y * 2.0 * two1023
		return y * twopk
	return y * twopk * twom1000

static func log(x: float) -> float:
	var ln2_hi := 6.93147180369123816490e-01
	var ln2_lo := 1.90821492927058770002e-10
	var two54 := 1.80143985094819840000e+16
	var Lg1 := 6.666666666666735130e-01
	var Lg2 := 3.999999999940941908e-01
	var Lg3 := 2.857142874366239149e-01
	var Lg4 := words(0x3FCC71C5, 0x1D8E78AF)
	var Lg5 := 1.818357216161805012e-01
	var Lg6 := 1.531383769920937332e-01
	var Lg7 := 1.479819860511658591e-01
	var zero := 0.0
	var b := b64(x)
	var hx := (b >> 32) & 0xFFFFFFFF
	var lx := b & 0xFFFFFFFF
	var k := 0
	if hx < 0x00100000:
		if ((hx & 0x7FFFFFFF) | lx) == 0:
			return -INF
		if (b >> 63) != 0:
			return NAN
		k -= 54
		x *= two54
		hx = hi(x)
	if hx >= 0x7FF00000:
		return x + x
	k += (hx >> 20) - 1023
	hx &= 0x000FFFFF
	var i := (hx + 0x95F64) & 0x100000
	x = set_hi_exact(x, hx | (i ^ 0x3FF00000))
	k += i >> 20
	var f := x - 1.0
	if (0x000FFFFF & (2 + hx)) < 3:
		if f == zero:
			if k == 0:
				return zero
			var dk := float(k)
			return dk * ln2_hi + dk * ln2_lo
		var R0 := f * f * (0.5 - 0.33333333333333333 * f)
		if k == 0:
			return f - R0
		var dk0 := float(k)
		return dk0 * ln2_hi - ((R0 - dk0 * ln2_lo) - f)
	var s := f / (2.0 + f)
	var dk1 := float(k)
	var z := s * s
	i = hx - 0x6147A
	var w := z * z
	var j := 0x6B851 - hx
	var t1 := w * (Lg2 + w * (Lg4 + w * Lg6))
	var t2 := z * (Lg1 + w * (Lg3 + w * (Lg5 + w * Lg7)))
	i |= j
	var R := t2 + t1
	if i > 0:
		var hfsq := 0.5 * f * f
		if k == 0:
			return f - (hfsq - s * (hfsq + R))
		return dk1 * ln2_hi - ((hfsq - (s * (hfsq + R) + dk1 * ln2_lo)) - f)
	if k == 0:
		return f - s * (f - R)
	return dk1 * ln2_hi - ((s * (f - R) - dk1 * ln2_lo) - f)

static func k_log1p(f: float) -> float:
	var Lg1 := 6.666666666666735130e-01
	var Lg2 := 3.999999999940941908e-01
	var Lg3 := 2.857142874366239149e-01
	var Lg4 := words(0x3FCC71C5, 0x1D8E78AF)
	var Lg5 := 1.818357216161805012e-01
	var Lg6 := 1.531383769920937332e-01
	var Lg7 := 1.479819860511658591e-01
	var s := f / (2.0 + f)
	var z := s * s
	var w := z * z
	var t1 := w * (Lg2 + w * (Lg4 + w * Lg6))
	var t2 := z * (Lg1 + w * (Lg3 + w * (Lg5 + w * Lg7)))
	var R := t2 + t1
	var hfsq := 0.5 * f * f
	return s * (hfsq + R)

static func log2(x: float) -> float:
	var two54 := 1.80143985094819840000e+16
	var ivln2hi := words(0x3FF71547, 0x65200000)
	var ivln2lo := 1.67517131648865118353e-10
	var b := b64(x)
	var hx := (b >> 32) & 0xFFFFFFFF
	var lx := b & 0xFFFFFFFF
	var k := 0
	if hx < 0x00100000:
		if ((hx & 0x7FFFFFFF) | lx) == 0:
			return -INF
		if (b >> 63) != 0:
			return NAN
		k -= 54
		x *= two54
		hx = hi(x)
	if hx >= 0x7FF00000:
		return x + x
	if hx == 0x3FF00000 and lx == 0:
		return 0.0
	k += (hx >> 20) - 1023
	hx &= 0x000FFFFF
	var i := (hx + 0x95F64) & 0x100000
	x = set_hi_exact(x, hx | (i ^ 0x3FF00000))
	k += i >> 20
	var y := float(k)
	var f := x - 1.0
	var hfsq := 0.5 * f * f
	var r := k_log1p(f)
	var hi_v := set_lo(f - hfsq, 0)
	var lo_v := (f - hi_v) - hfsq + r
	var val_hi := hi_v * ivln2hi
	var val_lo := (lo_v + hi_v) * ivln2lo + lo_v * ivln2hi
	var w := y + val_hi
	val_lo += (y - w) + val_hi
	val_hi = w
	return val_lo + val_hi

static func cbrt(x: float) -> float:
	var B1 := 715094163
	var B2 := 696219795
	var P0 := words(0x3FFE03E6, 0x0F61E692)
	var P1 := -words(0x3FFE28E0, 0x92F02420)
	var P2 := 1.621429720105354466140
	var P3 := -0.758397934778766047437
	var P4 := 0.145996192886612446982
	var b := b64(x)
	var hx := (b >> 32) & 0xFFFFFFFF
	var low := b & 0xFFFFFFFF
	var sgn := hx & 0x80000000
	hx = (hx ^ sgn) & 0xFFFFFFFF
	if hx >= 0x7FF00000:
		return x + x
	var t := 0.0
	if hx < 0x00100000:
		if (hx | low) == 0:
			return x
		t = words(0x43500000, 0)
		t *= x
		var high := hi(t)
		t = words(sgn | ((high & 0x7FFFFFFF) / 3 + B2), 0)
	else:
		t = words(sgn | (hx / 3 + B1), 0)
	var r := (t * t) * (t / x)
	t = t * ((P0 + r * (P1 + r * P2)) + ((r * r) * r) * (P3 + r * P4))
	var bits := b64(t)
	bits = (bits + 0x80000000) & -1073741824
	t = f64(bits)
	var s := t * t
	r = x / s
	var w := t + t
	r = (r - t) / (w + r)
	t = t + t * r
	return t
