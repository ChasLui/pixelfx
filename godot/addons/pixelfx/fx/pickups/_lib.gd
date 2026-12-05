extends RefCounted

const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")
const RNG = preload("res://addons/pixelfx/core/rng.gd")

static func fit(palette, n := 8) -> Array:
	var r: Array = C.ramp(palette if palette is Array else [palette])
	if r.is_empty():
		var blank := []
		for i in n:
			blank.append(C.WHITE)
		return blank
	if r.size() >= n - 1:
		while r.size() < n:
			r.append(r[r.size() - 1])
		return r
	var out := []
	for i in n:
		out.append(r[int(M.jround((i * (r.size() - 1)) / float(n - 1)))])
	return out

static func wrap(x: float, m: float) -> float:
	var v := fmod(x, m)
	if v < 0.0:
		v += m
	return 0.0 if v >= m else v

static var BLOB_INK: int = C.hex("#0b0814")

static func blobShadow(p, x: float, rx: float, k := 1.0, y := 0.0) -> void:
	if rx < 0.8 or k <= 0.0:
		return
	var i := int(floor(x - rx))
	var i1 := int(ceil(x + rx))
	while i <= i1:
		var u: float = absf(i + 0.5 - x) / rx
		if u <= 1.0:
			var a: float = k * (1.0 - u * u)
			p.dot(i, y, BLOB_INK, a * 1.1)
			if u < 0.6:
				p.dot(i, y + 1, BLOB_INK, a * 0.6)
		i += 1

static func glint(p, x: float, y: float, arm: float, c, k := 0.4, tip = null) -> void:
	if tip == null:
		tip = C.scale(c, 0.8)
	var n := int(M.jround(arm))
	var X := int(floor(x))
	var Y := int(floor(y))
	if n < 0:
		return
	var d := 1
	while d <= n:
		var cc = tip if d == n and n > 1 else c
		p.px(X + d, Y, cc)
		p.px(X - d, Y, cc)
		p.px(X, Y + d, cc)
		p.px(X, Y - d, cc)
		d += 1
	p.px(X, Y, C.WHITE if n > 0 else c)
	p.glow(X + 0.5, Y + 0.5, 3.0 + n * 2.5, c, k)

static func pool(p, x: float, y: float, rx: float, ry: float, c, k: float) -> void:
	if k <= 0.004 or rx < 1.0:
		return
	if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
		var nat = p._get_nat()
		if nat != null:
			var sp: int = nat.explosions_pool(p.L, p._lx0, p._lx1, p.w, p.h, p.ox, p.oy, p.tx, p.ty, p.fx, x, y, rx, ry, int(c), k, p.fade * p.lightK)
			if sp >= 0:
				var ly0 := sp & 0xFFFF
				var ly1 := sp >> 16
				if ly0 < p.frame.light_y0:
					p.frame.light_y0 = ly0
				if ly1 > p.frame.light_y1:
					p.frame.light_y1 = ly1
				p.frame.has_light = true
			return
	p.shade(x - rx, y - ry, x + rx, y + ry, func(px: float, py: float, out) -> void:
		var dx: float = (px - x) / rx
		var dy: float = (py - y) / ry
		var d: float = dx * dx + dy * dy
		if d >= 1.0:
			return
		var f: float = 1.0 - sqrt(d)
		out.l = c
		out.k = f * f * k)

static func heartSdf(x: float, y: float, cx: float, cy: float, w: float, h := -1.0) -> float:
	if h < 0.0:
		h = w
	var S: float = w / 1.14
	var X: float = (x - cx) / S
	var Y: float = -(y - cy) / (h / 1.14) + 0.12
	var q: float = X * X + Y * Y - 1.0
	var f: float = q * q * q - X * X * Y * Y * Y
	var gx: float = 6.0 * X * q * q - 2.0 * X * Y * Y * Y
	var gy: float = 6.0 * Y * q * q - 3.0 * X * X * Y * Y
	return (f / maxf(sqrt(gx * gx + gy * gy), 0.6)) * S

static func pillow(L, x0: float, y0: float, x1: float, y1: float, sdf: Callable, color: Callable, bevel := 3.0, light := [-0.5, -0.6, 0.62], clip = null) -> void:
	L.fill(x0, y0, x1, y1, func(x: float, y: float) -> int:
		var d: float = sdf.call(x, y)
		if d > 0.0 or (clip != null and bool(clip.call(x, y))):
			return 0
		var e: float = -d
		var gx: float = sdf.call(x + 0.5, y) - sdf.call(x - 0.5, y)
		var gy: float = sdf.call(x, y + 0.5) - sdf.call(x, y - 0.5)
		var gl: float = sqrt(gx * gx + gy * gy)
		if gl == 0.0:
			gl = 1.0
		gx /= gl
		gy /= gl
		var k: float = maxf(0.0, 1.0 - e / bevel) * 1.25
		var sn := M.sin(k)
		var cs := M.cos(k)
		return color.call(gx * sn * light[0] + gy * sn * light[1] + cs * light[2], e, x, y))

static func _pi32(a: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(a.size())
	for i in a.size():
		out[i] = int(a[i])
	return out

static func coin(L, p, x: float, y: float, r: float, ax: float, spin: float, C8: Array, white := false, a := 1.0, snap := true) -> void:
	var X: float = M.jround(x) if snap else x
	var Y: float = M.jround(y) if snap else y
	var R := int(ceil(r)) + 2
	var fx0 := int(floor(X)) - R
	var fy0 := int(floor(Y)) - R
	var fx1 := int(floor(X)) + R
	var fy1 := int(floor(Y)) + R
	L.begin(fx0, fy0)
	var nat = PX.native()
	if nat != null:
		nat.pickups_coin(L.f.color, _pi32(C8), PackedInt32Array([int(L.f.w), int(L.f.h), int(L.f.ox), int(L.f.oy), fx0, fy0, fx1, fy1, 1 if white else 0]), PackedFloat64Array([X, Y, r, ax, spin]))
		L.outline(C8[1]).draw(p, 0.0, 0.0, a)
		return
	var cs := M.cos(spin)
	var sn := M.sin(spin)
	var b: float = maxf(0.5, r * absf(cs))
	var th: float = 1.2 * sn * (-1.0 if cs < 0.0 else 1.0)
	var ca := M.cos(ax)
	var sa := M.sin(ax)
	var face: float = absf(cs)
	L.fill(fx0, fy0, fx1, fy1, func(px: float, py: float) -> int:
		var dx: float = px - X
		var dy: float = py - Y
		var u: float = dx * ca + dy * sa
		var w: float = -dx * sa + dy * ca
		var ef: float = sqrt((u / r) * (u / r) + (w / b) * (w / b))
		var er: float = sqrt((u / r) * (u / r) + ((w - th) / b) * ((w - th) / b))
		if white and (ef <= 1.0 or er <= 1.0):
			return C.WHITE
		if ef <= 1.0:
			var lit: float = -(dx * 0.62 + dy * 0.78) / maxf(1.0, sqrt(dx * dx + dy * dy))
			var dim: int = 1 if face < 0.45 else 0
			if b < 1.1:
				return C8[6] if lit > 0.0 else C8[4]
			if ef > 0.72:
				return C8[(6 if lit > 0.3 else (5 if lit > -0.35 else 3)) - dim]
			if b > 2.2 and ef > 0.42:
				return C8[(4 if lit > 0.2 else 5) - dim]
			if face > 0.6 and lit > 0.5:
				return C8[7]
			return C8[5 - dim]
		if er <= 1.0:
			return C8[2] if absf(w - th) < absf(w) else C8[3]
		return 0)
	L.outline(C8[1]).draw(p, 0.0, 0.0, a)

static func gemlet(L, p, x: float, y: float, r: float, ang: float, G: Array, white := false, a := 1.0) -> void:
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	var n: int = G.size()
	var R := int(ceil(r * 1.4)) + 2
	L.begin(X - R, Y - R)
	var nat = PX.native()
	if nat != null and n > 0:
		nat.pickups_gemlet(L.f.color, _pi32(G), PackedInt32Array([int(L.f.w), int(L.f.h), int(L.f.ox), int(L.f.oy), X, Y, R, n, 1 if white else 0]), PackedFloat64Array([r, ang]))
		L.outline(G[0]).draw(p, 0.0, 0.0, a)
		return
	var ca := M.cos(ang)
	var sa := M.sin(ang)
	var ct: float = r * 0.75
	var tw: float = r * 0.5
	var pv: float = r * 1.3
	var norms := [[0.0, -1.0], [-0.7, -0.7], [0.7, -0.7], [-0.6, 0.8], [0.0, 1.0], [0.6, 0.8]]
	L.fill(X - R, Y - R, X + R - 1, Y + R - 1, func(px: float, py: float) -> int:
		var dx: float = px - X
		var dy: float = py - Y
		var u: float = dx * ca + dy * sa
		var w: float = -dx * sa + dy * ca
		var facet: int
		if w < 0.0:
			if w < -ct or absf(u) > r - ((-w) / ct) * (r - tw):
				return 0
			facet = 0 if (w < -ct * 0.45 and absf(u) < tw * 0.95) else (1 if u < 0.0 else 2)
		else:
			if w > pv or absf(u) > r * (1.0 - w / pv):
				return 0
			facet = 4 if absf(u) < 0.5 else (3 if u < 0.0 else 5)
		if white:
			return C.WHITE
		var nn: Array = norms[facet]
		var nx: float = nn[0] * ca - nn[1] * sa
		var ny: float = nn[0] * sa + nn[1] * ca
		var l: float = -(nx * 0.62 + ny * 0.78)
		if facet == 0 and l > 0.3 and u < 0.0:
			return C.WHITE
		if l > 0.6:
			return G[n - 1]
		if l > 0.2:
			return G[n - 2]
		if l > -0.2:
			return G[n - 3]
		if l > -0.6:
			return G[n - 4]
		return G[n - 5])
	L.outline(G[0]).draw(p, 0.0, 0.0, a)

static func brilliant(r := 7.5, crown := 3.6, table := 0.52, pavilion := 8.0, girdle := 0.8, n := 8) -> Dictionary:
	var planes := [{ n = [0.0, 1.0, 0.0], d = crown + girdle / 2.0, kind = 0 }]
	var cs := M.atan2(crown, r * (1.0 - table))
	var ps := M.atan2(pavilion, r)
	for i in n * 2:
		var a: float = (i * PI) / n
		var half := i % 2
		var cc: float = minf(1.45, cs + 0.22) if half else cs
		var pv: float = ps - 0.1 if half else ps
		planes.append({ n = [M.sin(cc) * M.cos(a), M.cos(cc), M.sin(cc) * M.sin(a)], d = r * M.sin(cc) * (1.012 if half else 1.0) + (girdle / 2.0) * M.cos(cc), kind = 2 if half else 1 })
		planes.append({ n = [M.cos(a), 0.0, M.sin(a)], d = r, kind = 3 })
		planes.append({ n = [M.sin(pv) * M.cos(a), -M.cos(pv), M.sin(pv) * M.sin(a)], d = r * M.sin(pv) * (1.03 if half else 1.0) + (girdle / 2.0) * M.cos(pv), kind = 5 if half else 4 })
	return { planes = planes, r = r, top = crown + girdle / 2.0, bottom = pavilion + girdle / 2.0 }

static func drawGem(L, p, g: Dictionary, x: float, y: float, spin: float, C8: Array, tilt := 0.32, white := false, a := 1.0, edges := true, gain := 1.0) -> Dictionary:
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	var R := int(ceil(g.r)) + 2
	var top := int(ceil(g.top + 2.0))
	var bot := int(ceil(g.bottom + 2.0))
	var nat = PX.native()
	var np: int = g.planes.size()
	if nat != null and np > 0:
		if not g.has("_pn"):
			var pn := PackedFloat64Array()
			pn.resize(np * 3)
			var pd := PackedFloat64Array()
			pd.resize(np)
			var pk := PackedInt32Array()
			pk.resize(np)
			for pi in np:
				var q = g.planes[pi]
				var qn: Array = q.n
				pn[pi * 3] = qn[0]
				pn[pi * 3 + 1] = qn[1]
				pn[pi * 3 + 2] = qn[2]
				pd[pi] = q.d
				pk[pi] = q.kind
			g["_pn"] = pn
			g["_pd"] = pd
			g["_pk"] = pk
		L.begin(X - R, Y - top)
		var out_best := PackedFloat64Array([-1.0, float(X), float(Y)])
		nat.pickups_draw_gem(L.f.color, _pi32(C8), g["_pn"], g["_pd"], g["_pk"], PackedInt32Array([int(L.f.w), int(L.f.h), int(L.f.ox), int(L.f.oy), X, Y, R, top, bot, np, 1 if white else 0, 1 if edges else 0]), PackedFloat64Array([spin, tilt, gain]), out_best)
		L.outline(C8[0]).draw(p, 0.0, 0.0, a)
		return { x = out_best[1], y = out_best[2], k = out_best[0] }
	var cs := M.cos(spin)
	var sn := M.sin(spin)
	var ct := M.cos(tilt)
	var st := M.sin(tilt)
	var P := []
	for q in g.planes:
		var qn: Array = q.n
		P.append({ n = [qn[0] * cs - qn[2] * sn, qn[1], qn[0] * sn + qn[2] * cs], d = q.d, kind = q.kind })
	var Lx := -0.55
	var Ly := 0.72
	var Lz := 0.42
	var D := [0.0, -st, -ct]
	var V := [0.0, st, ct]
	var Hl: float = sqrt((Lx + V[0]) * (Lx + V[0]) + (Ly + V[1]) * (Ly + V[1]) + (Lz + V[2]) * (Lz + V[2]))
	var H := [(Lx + V[0]) / Hl, (Ly + V[1]) / Hl, (Lz + V[2]) / Hl]
	var best := [-1.0]
	var bxy := [X, Y]
	var ids := {}
	L.begin(X - R, Y - top)
	L.fill(X - R, Y - top, X + R, Y + bot, func(px: float, py: float) -> int:
		var sx: float = px - X
		var sy: float = -(py - Y)
		var o := [sx, sy * ct, -sy * st]
		var t0 := -1e9
		var t1 := 1e9
		var hit = null
		for q in P:
			var qn: Array = q.n
			var nd: float = qn[0] * D[0] + qn[1] * D[1] + qn[2] * D[2]
			var no: float = qn[0] * o[0] + qn[1] * o[1] + qn[2] * o[2]
			if absf(nd) < 1e-6:
				if no > q.d:
					return 0
				continue
			var tt: float = (q.d - no) / nd
			if nd < 0.0:
				if tt > t0:
					t0 = tt
					hit = q
			elif tt < t1:
				t1 = tt
		if hit == null or t0 > t1:
			return 0
		if white:
			return C.WHITE
		var hkey := (int(floor(px)) + 500) * 1000 + int(floor(py)) + 500
		ids[hkey] = P.find(hit)
		var n: Array = hit.n
		var pav: bool = hit.kind == 4 or hit.kind == 5 or hit.kind == 8
		var m := [n[0], -n[1] * 0.6, n[2]] if pav else n
		var ml: float = sqrt(m[0] * m[0] + m[1] * m[1] + m[2] * m[2])
		var lam: float = maxf(0.0, (m[0] * Lx + m[1] * Ly + m[2] * Lz) / ml)
		var spec: float = M.pow(maxf(0.0, (m[0] * H[0] + m[1] * H[1] + m[2] * H[2]) / ml), 18.0)
		var b: float
		if pav:
			b = 0.02 + 0.72 * M.pow(lam, 2.4)
		elif hit.kind == 3:
			b = 0.12 + 0.4 * lam
		else:
			b = 0.04 + 0.66 * M.pow(lam, 1.8)
		if hit.kind == 6:
			b = 0.16 + 0.66 * M.pow(maxf(0.0, (n[0] * Lx + n[2] * Lz) / sqrt(Lx * Lx + Lz * Lz)), 1.3)
		elif hit.kind == 7:
			b = 0.22 + 0.62 * M.pow(lam, 1.2)
		elif hit.kind == 9:
			b = 0.62 + 0.25 * lam
		elif hit.kind == 10:
			b = 0.3 + 0.5 * lam + (RNG.rand(int(floor(px - X)), int(floor(py - Y)), 43) - 0.5) * 0.08
		if hit.kind != 9:
			b *= gain
		if hit.kind == 0:
			b -= 0.04
		var s: float = b + spec * 0.6
		if s > best[0]:
			best[0] = s
			bxy[0] = px
			bxy[1] = py
		if spec > 0.8:
			return C8[6] if pav else C.WHITE
		return C8[maxi(1, mini(6, int(M.jround(1.0 + s * 5.6))))])
	if not white and edges:
		var out := []
		for key in ids:
			var id: int = ids[key]
			var kx := int(floor(key / 1000.0))
			var ky: int = key - kx * 1000
			var ex: int = kx - 500
			var ey: int = ky - 500
			var rr = ids.get(key + 1000)
			var dd = ids.get(key + 1)
			if (rr != null and rr != id) or (dd != null and dd != id):
				var col: int = L.get_px(ex, ey)
				var i := C8.find(col)
				var pav: bool = P[id].kind == 4 or P[id].kind == 5 or P[id].kind == 8
				if i > 0:
					out.append([ex, ey, C8[maxi(1, i - 1)] if pav else C8[mini(7, i + 1)]])
		for e in out:
			L.set_px(e[0], e[1], e[2])
	L.outline(C8[0]).draw(p, 0.0, 0.0, a)
	return { x = bxy[0], y = bxy[1], k = best[0] }

static func coin3d(L, p, x: float, y: float, r: float, th: float, theta: float, C8: Array, a := 1.0, white := false) -> float:
	var X := int(M.jround(x))
	var Y := int(M.jround(y))
	var B := int(ceil(r + th)) + 2
	L.begin(X - B, Y - B)
	var nat = PX.native()
	if nat != null:
		var out_f := PackedFloat64Array([0.0])
		nat.pickups_coin3d(L.f.color, _pi32(C8), PackedInt32Array([int(L.f.w), int(L.f.h), int(L.f.ox), int(L.f.oy), X, Y, B, 1 if white else 0]), PackedFloat64Array([r, th, theta]), out_f)
		L.outline(C8[1]).draw(p, 0.0, 0.0, a)
		return out_f[0]
	var ct := M.cos(theta)
	var st := M.sin(theta)
	var sg := -1.0 if ct < 0.0 else 1.0
	var act := absf(ct)
	var ast := absf(st)
	var xc: float = (th / 2.0) * st * sg
	var nfx: float = st * sg
	var Lx := -0.55
	var Ly := 0.45
	var Lz := 0.7
	var Ln: float = sqrt(Lx * Lx + Ly * Ly + Lz * Lz)
	var lam: float = (nfx * Lx + act * Lz) / Ln
	var Hx: float = Lx / Ln
	var Hz: float = Lz / Ln + 1.0
	var Hn: float = sqrt(Hx * Hx + Hz * Hz)
	var base := maxi(2, mini(5, int(M.jround(2.0 + lam * 3.2))))
	var flash := [0.0]
	L.fill(X - B, Y - B, X + B, Y + B, func(px: float, py: float) -> int:
		var sx: float = px - X
		var sy: float = -(py - Y)
		if absf(sy) > r:
			return 0
		var s: float = sqrt(1.0 - (sy / r) * (sy / r))
		var hw: float = r * s * act
		var xr: float = -(-1.0 if st < 0.0 else 1.0) * s * r * ct
		var rw: float = (th / 2.0) * ast
		if white and (absf(sx - xc) <= hw or absf(sx - xr) <= rw + 0.05):
			return C.WHITE
		if absf(sx - xc) <= hw and act > 0.08:
			var fx: float = (sx - xc) / act
			var fy: float = sy
			var d: float = sqrt(fx * fx + fy * fy) / r
			var tx: float = nfx + (fx / r) * 0.3 * act
			var sp: float = M.pow(maxf(0.0, (tx * Hx + act * Hz) / Hn / sqrt(tx * tx + act * act)), 130.0)
			flash[0] = maxf(flash[0], sp)
			var lit: float = (-fx * 0.6 + fy * 0.8) / maxf(0.5, sqrt(fx * fx + fy * fy))
			var k: int
			if d > 0.76:
				k = base + (2 if lit > 0.75 else (1 if lit > 0.3 else (-1 if lit < -0.35 else 0)))
			else:
				var q: float = (absf(fx) + absf(fy)) / (r * 0.52)
				k = base - 1 if q >= 1.0 else (base + 1 if q < 0.45 else (base + 1 if fx <= 0.0 and fy >= 0.0 else (base - 2 if fx > 0.0 and fy < 0.0 else base)))
			if sp > 0.5:
				return C.WHITE if sp > 0.8 else C8[mini(7, k + 2)]
			return C8[maxi(2, mini(6, k))]
		if absf(sx - xr) <= rw + 0.05:
			var cphi: float = -s if xr < 0.0 else s
			var nx: float = cphi * ct
			var ny: float = sy / r
			var nz: float = -cphi * st
			var l: float = (nx * Lx + ny * Ly + nz * Lz) / Ln
			var groove := int(floor((M.asin(sy / r) + PI) * 9.0)) % 2
			var edge: bool = absf(sx - xr) > rw - 0.6 and signf(sx - xr) == signf(xc - xr)
			return C8[maxi(1, mini(6, int(M.jround(2.6 + l * 2.6)) - groove + (1 if edge else 0)))]
		return 0)
	L.outline(C8[1]).draw(p, 0.0, 0.0, a)
	return flash[0]

class Layer extends RefCounted:
	const PX = preload("res://addons/pixelfx/core/fx.gd")

	var f
	var q
	var tmp: PackedInt32Array

	func _init(w := 64, h := 64) -> void:
		f = PX.create_frame(w, h)
		q = PX.painter_for(f)
		tmp = PackedInt32Array()
		tmp.resize(w * h)

	func begin(x0: float, y0: float):
		f.ox = int(floor(x0))
		f.oy = int(floor(y0))
		PX.clear_frame(f)
		q.reset()
		return q.place(0.0, 0.0)

	func idx(x: float, y: float) -> int:
		var i := int(floor(x)) - int(f.ox)
		var j := int(floor(y)) - int(f.oy)
		if i < 0 or j < 0 or i >= int(f.w) or j >= int(f.h):
			return -1
		return j * int(f.w) + i

	func get_px(x: float, y: float) -> int:
		var i := idx(x, y)
		return 0 if i < 0 else (int(f.color[i]) & 0xFFFFFFFF)

	func set_px(x: float, y: float, c: int) -> void:
		var i := idx(x, y)
		if i >= 0:
			f.color[i] = c

	func fill(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
		var y := int(floor(y0))
		while y <= y1:
			var x := int(floor(x0))
			while x <= x1:
				var c = fn.call(x + 0.5, y + 0.5)
				if c != null and c != 0:
					set_px(x, y, c)
				x += 1
			y += 1

	func outline(c, corners := false) -> Layer:
		var col: PackedInt32Array = f.color
		var w := int(f.w)
		var h := int(f.h)
		if not (c is Callable):
			var nat = PX.native()
			if nat != null and w > 0 and h > 0:
				nat.pickups_layer_outline(col, tmp, w, h, int(c) if c != null else 0, corners)
				return self
		var T := tmp
		T.fill(0)
		for j in h:
			for i in w:
				var k := j * w + i
				if col[k] != 0:
					continue
				var n := (i > 0 and col[k - 1] != 0) or (i < w - 1 and col[k + 1] != 0) or (j > 0 and col[k - w] != 0) or (j < h - 1 and col[k + w] != 0)
				if not n and corners:
					n = (i > 0 and j > 0 and col[k - w - 1] != 0) or (i < w - 1 and j > 0 and col[k - w + 1] != 0) or (i > 0 and j < h - 1 and col[k + w - 1] != 0) or (i < w - 1 and j < h - 1 and col[k + w + 1] != 0)
				if n:
					T[k] = c.call(i + int(f.ox), j + int(f.oy), n) if c is Callable else c
		for k in w * h:
			if T[k] != 0:
				col[k] = T[k]
		return self

	func draw(p, dx := 0.0, dy := 0.0, a := 1.0, clip = null) -> Layer:
		var col: PackedInt32Array = f.color
		var w := int(f.w)
		var h := int(f.h)
		if not p._clipped and p.sn == 0.0 and p.cs == 1.0:
			var nat = p._get_nat()
			if nat != null and w > 0 and h > 0:
				var has_clip := clip != null
				var c0: float = float(clip[0]) if has_clip else 0.0
				var c1: float = float(clip[1]) if has_clip else 0.0
				nat.pickups_layer_draw(p.C, col, PackedInt32Array([p.w, p.h, p.ox, p.oy, w, h, int(f.ox), int(f.oy), 1 if has_clip else 0]), PackedFloat64Array([p.tx, p.ty, p.fx, p.fade, dx, dy, a, c0, c1]))
				return self
		for k in col.size():
			if col[k] == 0:
				continue
			var x: float = (k % w) + int(f.ox) + dx
			if clip != null and (x < clip[0] or x >= clip[1]):
				continue
			p.dot(x, floori(k / w) + int(f.oy) + dy, col[k], a)
		return self
