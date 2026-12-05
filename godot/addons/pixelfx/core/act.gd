extends RefCounted

const SELF = preload("res://addons/pixelfx/core/act.gd")
const M = preload("res://addons/pixelfx/core/math.gd")
const C = preload("res://addons/pixelfx/core/color.gd")
const BITS = preload("res://addons/pixelfx/core/bits.gd")
const PX = preload("res://addons/pixelfx/core/fx.gd")
const A = preload("res://addons/pixelfx/core/actor.gd")
const RIG = preload("res://addons/pixelfx/core/rig.gd")

const TW := 38
const TH := 52
const GHOST_LIFE := 0.16
const BODY_W := 24
const BODY_H := 38

const POSE_KEYS := ["fx", "fy", "bx", "by", "crouch", "lean", "x", "y"]
const SOFTER_KEYS := ["hx", "hy", "lean", "crouch"]

static var TP := {}
static var DUST := []
static var SKINS := {}
static var STRAW := []
static var DUMMY := PackedInt64Array()
static var REST_MASK := PackedByteArray()
static var REST_PX := PackedInt64Array()
static var NEAREST := PackedInt32Array()

static func _static_init() -> void:
	TP = {
		ink = C.hex("#0b0a1a"), wood = C.hex("#724c2e"), woodL = C.hex("#a0703a"), woodD = C.hex("#4e331f"),
		straw = C.hex("#d2aa55"), strawL = C.hex("#f0d98a"), burlapD = C.hex("#86643a"), burlap = C.hex("#b38b57"),
		burlapL = C.hex("#c9a26c"), red = C.hex("#9a2f3c"), redL = C.hex("#c4434f"), white = C.hex("#ffffff"),
	}
	DUST = [C.hex("#efe7dc"), C.hex("#c9bfb8"), C.hex("#8f8693"), C.hex("#5a5468")]
	DUMMY = PackedInt64Array()
	DUMMY.resize(TW * TH)
	_build_dummy()
	SKINS = {
		flash = [TP.white, 1.0], char = [C.hex("#1a0c0e"), 0.72], ice = [C.hex("#a8e8ff"), 0.72],
		shadow = [C.hex("#3a1a70"), 0.5], holy = [C.hex("#fff4c0"), 0.5], red = [C.hex("#ff2040"), 0.45],
		shock = [C.hex("#8fd6ff"), 0.6], poison = [C.hex("#58c43a"), 0.5],
	}
	STRAW = [TP.strawL, TP.straw, TP.straw, TP.burlapD, TP.burlapD]
	REST_MASK = PackedByteArray()
	REST_MASK.resize(BODY_W * BODY_H)
	REST_PX = PackedInt64Array()
	REST_PX.resize(BODY_W * BODY_H)
	for r in A.HERO2.size():
		var row: String = A.HERO2[r]
		for c in row.length():
			var ch := row[c]
			if ch != ".":
				REST_MASK[r * BODY_W + c] = 1
				REST_PX[r * BODY_W + c] = C.hex(A.DUMMY_PAL[ch])
	NEAREST = PackedInt32Array()
	NEAREST.resize(BODY_W * BODY_H)
	NEAREST.fill(-1)
	for r in BODY_H:
		for c in BODY_W:
			var best := -1
			var bd := 1e9
			for y in range(maxi(0, r - 7), mini(BODY_H, r + 8)):
				for x in range(maxi(0, c - 7), mini(BODY_W, c + 8)):
					var d := (x - c) * (x - c) + (y - r) * (y - r)
					if REST_MASK[y * BODY_W + x] == 1 and float(d) < bd:
						bd = float(d)
						best = y * BODY_W + x
			NEAREST[r * BODY_W + c] = best

static func _build_dummy() -> void:
	var px := func(x: int, y: int, c: int) -> void:
		if x >= 0 and y >= 0 and x < TW and y < TH:
			DUMMY[y * TW + x] = c
	var rect := func(x: int, y: int, w: int, h: int, c: int) -> void:
		for j in h:
			for i in w:
				px.call(x + i, y + j, c)
	var sack := func(x: int, y: int, w: int, h: int) -> void:
		rect.call(x + 1, y, w - 2, 1, TP.ink)
		rect.call(x + 1, y + h - 1, w - 2, 1, TP.ink)
		rect.call(x, y + 1, 1, h - 2, TP.ink)
		rect.call(x + w - 1, y + 1, 1, h - 2, TP.ink)
		rect.call(x + 1, y + 1, w - 2, h - 2, TP.burlap)
		rect.call(x + w - 4, y + 1, 3, h - 2, TP.burlapD)
		rect.call(x + 1, y + h - 3, w - 2, 2, TP.burlapD)
		rect.call(x + 1, y + 1, 1, h - 4, TP.burlapL)
		rect.call(x + 1, y + 1, w - 6, 1, TP.burlapL)
		var j := y + 2
		while j < y + h - 2:
			var i := x + 3 + (j % 2)
			while i < x + w - 4:
				px.call(i, j, TP.burlapD)
				i += 4
			j += 3
	rect.call(15, 38, 8, 14, TP.ink)
	rect.call(16, 34, 6, 18, TP.wood)
	rect.call(16, 34, 2, 18, TP.woodL)
	rect.call(20, 34, 2, 18, TP.woodD)
	rect.call(1, 18, 36, 1, TP.ink)
	rect.call(1, 23, 36, 1, TP.ink)
	rect.call(1, 19, 36, 4, TP.wood)
	rect.call(1, 19, 36, 1, TP.woodL)
	rect.call(1, 22, 36, 1, TP.woodD)
	for arm in [[0, -1], [33, 1]]:
		var bx: int = arm[0]
		var s: int = arm[1]
		rect.call(bx, 17, 5, 8, TP.straw)
		var tufts := [
			[2, 16, TP.straw], [3, 15, TP.strawL], [1, 17, TP.strawL], [2, 25, TP.straw], [1, 26, TP.strawL],
			[3, 25, TP.burlapD], [2, 19, TP.strawL], [3, 21, TP.strawL], [1, 22, TP.burlapD], [2, 23, TP.strawL],
		]
		for tuft in tufts:
			px.call(bx + tuft[0], tuft[1], tuft[2])
		px.call(bx - 1 if s < 0 else bx + 5, 19, TP.straw)
		px.call(bx - 1 if s < 0 else bx + 5, 22, TP.strawL)
	sack.call(9, 17, 20, 24)
	for y in range(19, 36):
		for x in range(11, 27):
			var d := sqrt((x - 18.5) * (x - 18.5) + (y - 27) * (y - 27))
			if (d > 4.0 and d < 5.4) or d < 1.9:
				px.call(x, y, TP.redL if x + y < 45 else TP.red)
	for x in range(10, 28):
		px.call(x, 36, TP.woodL if (x & 1) != 0 else TP.straw)
		px.call(x, 37, TP.woodD if (x & 1) != 0 else TP.wood)
	for tuft in [[11, 41, TP.straw], [12, 42, TP.strawL], [14, 41, TP.strawL], [15, 42, TP.straw], [23, 41, TP.straw], [24, 42, TP.strawL], [26, 41, TP.straw], [13, 43, TP.straw], [25, 43, TP.straw]]:
		px.call(tuft[0], tuft[1], tuft[2])
	sack.call(10, 1, 18, 16)
	for ex in [14, 23]:
		for d in range(-2, 3):
			px.call(ex + d, 7 + d, TP.ink)
			px.call(ex - d, 7 + d, TP.ink)
	for x in range(14, 24):
		px.call(x, 12, TP.ink if (x & 1) != 0 else TP.burlapD)
	for x in [15, 18, 21]:
		px.call(x, 11, TP.ink)
		px.call(x, 13, TP.ink)
	for x in range(12, 26):
		px.call(x, 16, TP.woodL if (x & 1) != 0 else TP.straw)
		px.call(x, 17, TP.wood if (x & 1) != 0 else TP.woodD)
	for tuft in [[13, 0, TP.straw], [15, 0, TP.strawL], [18, 0, TP.straw], [21, 0, TP.strawL], [24, 0, TP.straw], [9, 4, TP.straw], [28, 6, TP.straw], [8, 7, TP.strawL], [29, 3, TP.strawL]]:
		px.call(tuft[0], tuft[1], tuft[2])

static func truthy(v) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String or v is StringName:
		return not String(v).is_empty()
	return true

static func num_or(v, d) -> float:
	return float(d) if v == null else float(v)

static func is_number(v) -> bool:
	return v is int or v is float

static func ease_how(how, u: float) -> float:
	if how == "out":
		return 1.0 - (1.0 - u) * (1.0 - u)
	if how == "in":
		return u * u
	if how == "line":
		return u
	return u * u * (3.0 - 2.0 * u)

static func merge_stand(pose: Dictionary) -> Dictionary:
	var out: Dictionary = RIG.STAND.duplicate()
	for k in pose:
		out[k] = pose[k]
	return out

static func lerp_pose(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var out: Dictionary = RIG.STAND.duplicate()
	for k in a:
		out[k] = a[k]
	var bb: Dictionary = RIG.STAND.duplicate()
	for k in b:
		bb[k] = b[k]
	for k in bb:
		var v = bb[k]
		if is_number(v) and is_number(out.get(k)):
			out[k] = M.lerp(float(out[k]), float(v), u)
		elif not out.has(k) and is_number(v):
			out[k] = v
	for k in SOFTER_KEYS:
		if not bb.has(k) and is_number(out.get(k)):
			out[k] = M.lerp(float(out[k]), 0.0, u)
	if not bb.has("wl") and is_number(out.get("wl")):
		out["wl"] = M.lerp(float(out["wl"]), 1.0, u)
	return out

static func key_how(key: Array):
	return key[2] if key.size() > 2 else null

static func pose_at(track: Array, t: float) -> Dictionary:
	if t <= float(track[0][0]):
		return track[0][1]
	for i in track.size() - 1:
		var t0: float = float(track[i][0])
		var a: Dictionary = track[i][1]
		var t1: float = float(track[i + 1][0])
		var b: Dictionary = track[i + 1][1]
		var how = key_how(track[i + 1])
		if t >= t1:
			continue
		if how == "snap":
			return a
		var stepped: float = t0 + floorf((t - t0) * 12.0 + 1e-6) / 12.0
		var out: Dictionary = lerp_pose(a, b, ease_how(how, (stepped - t0) / (t1 - t0)))
		var u := ease_how(how, (t - t0) / (t1 - t0))
		out["x"] = M.lerp(num_or(a.get("x"), 0.0), num_or(b.get("x"), 0.0), u)
		out["y"] = M.lerp(num_or(a.get("y"), 0.0), num_or(b.get("y"), 0.0), u)
		return out
	return track[track.size() - 1][1]

static func is_held(track: Array, t: float) -> bool:
	if t >= float(track[track.size() - 1][0]) or t < float(track[0][0]):
		return true
	for i in track.size() - 1:
		if t >= float(track[i + 1][0]):
			continue
		var a: Dictionary = merge_stand(track[i][1])
		var b: Dictionary = merge_stand(track[i + 1][1])
		if not (float(track[i + 1][0]) - float(track[i][0]) > 0.4):
			return false
		for k in POSE_KEYS:
			if abs(num_or(a.get(k), 0.0) - num_or(b.get(k), 0.0)) >= 1.5:
				return false
		return true
	return true

static func lum(c: int) -> float:
	return (0.3 * float(c & 255) + 0.59 * float(BITS.ushr(c, 8) & 255) + 0.11 * float(BITS.ushr(c, 16) & 255)) / 255.0

static func carry(v: int, rest: int, own: int) -> int:
	if lum(v) > 0.9 or BITS.ushr(v, 24) < 255:
		return v
	var k := maxf(0.45, minf(1.5, lum(own) / maxf(0.08, lum(rest))))
	var r := mini(255, int(M.jround(float(v & 255) * k)))
	var g := mini(255, int(M.jround(float(BITS.ushr(v, 8) & 255) * k)))
	var b := mini(255, int(M.jround(float(BITS.ushr(v, 16) & 255) * k)))
	return (255 << 24) | (b << 16) | (g << 8) | r

static func act_of(mod) -> Dictionary:
	var v = mod.get_script_constant_map().get("ACT")
	return {} if v == null else v

static func act_span(mod) -> Dictionary:
	var a := act_of(mod)
	var meta: Dictionary = mod.META
	var d: float = num_or(meta.get("duration"), 1.0)
	var k = a.get("poses")
	var first := 0.0
	var last := 0.0
	if k is Array and not (k as Array).is_empty():
		first = float(k[0][0])
		last = float(k[k.size() - 1][0])
	return {from = minf(0.0, first), to = INF if truthy(meta.get("loop")) else maxf(d, last)}

static func target_list(a: Dictionary) -> Array:
	var list = a.get("targets")
	if list != null:
		return list
	return [a["target"]] if a.get("target") != null else []

static func stable_by_t(list: Array) -> Array:
	var out: Array = []
	for h in list:
		var ht: float = num_or(h.get("t"), 0.0)
		var i := out.size()
		while i > 0 and num_or(out[i - 1].get("t"), 0.0) > ht:
			i -= 1
		out.insert(i, h)
	return out

static func create_act(mod, o: Dictionary = {}) -> Act:
	return Act.new(mod, o)

static func act_timing(mod):
	var a = mod.get_script_constant_map().get("ACT")
	if a == null:
		return null
	var span := act_span(mod)
	var meta: Dictionary = mod.META
	var d: float = num_or(meta.get("duration"), 1.0)
	var targets: Array = []
	for g in target_list(a):
		targets.append(num_or(g.get("x"), 66.0))
	var hits: Array = []
	var raw_hits = a.get("hits")
	if raw_hits != null:
		for h in raw_hits:
			var tg = h.get("target")
			hits.append({
				t = h.get("t"),
				freeze = num_or(h.get("stop"), 0.0),
				shake = num_or(h.get("shake"), 0.0),
				amp = num_or(h.get("amp"), 0.0),
				push = 0.0 if (tg is bool and tg == false) else num_or(h.get("push"), 1.2),
				skin = h.get("skin"),
				at = h.get("at"),
			})
	var poses: Array = []
	var raw_poses = a.get("poses")
	if raw_poses != null:
		for key in raw_poses:
			var how = key_how(key)
			poses.append({t = key[0], how = "smooth" if how == null else how, pose = key[1]})
	return {
		windup = -float(span["from"]),
		recovery = 0.0 if truthy(meta.get("loop")) else maxf(0.0, float(span["to"]) - d),
		onBody = truthy(a.get("onBody")),
		targets = targets,
		hits = hits,
		poses = poses,
	}

static func act_bounds(mod) -> Dictionary:
	var a := act_of(mod)
	var meta: Dictionary = mod.META
	var size: Vector2i = meta["size"]
	var origin: Vector2i = meta["origin"]
	var box := {
		x0 = -float(origin.x), y0 = -float(origin.y),
		x1 = float(size.x - origin.x), y1 = float(size.y - origin.y),
	}
	var see := func(p: Dictionary) -> void:
		var r: Dictionary = RIG.posed(p)
		var cx := M.jround(num_or(p.get("x"), 0.0))
		var cy := M.jround(num_or(p.get("y"), 0.0))
		box["x0"] = minf(float(box["x0"]), float(r["x0"]) + cx - 1.0)
		box["x1"] = maxf(float(box["x1"]), float(r["x1"]) + cx + 1.0)
		box["y0"] = minf(float(box["y0"]), float(r["y0"]) + cy - 1.0)
		box["y1"] = maxf(float(box["y1"]), float(r["y1"]) + cy + 1.0)
	var k = a.get("poses")
	if k is Array and not (k as Array).is_empty():
		var t := float(k[0][0])
		var last := float(k[k.size() - 1][0])
		while t <= last:
			see.call(pose_at(k, t))
			t += 1.0 / 12.0
		for key in k:
			see.call(key[1])
	else:
		see.call(RIG.STAND)
	for g in target_list(a):
		var tx: float = num_or(g.get("x"), 66.0)
		box["x0"] = minf(float(box["x0"]), tx - 30.0)
		box["x1"] = maxf(float(box["x1"]), tx + 36.0)
		box["y0"] = minf(float(box["y0"]), -56.0)
	return box

class Target extends RefCounted:
	const SELF = preload("res://addons/pixelfx/core/act.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")

	var x := 0.0
	var theta := 0.0
	var omega := 0.0
	var flash_t := 0.0
	var skin = null
	var skin_fade := 0.0
	var shiver := 0.0
	var clock := 0.0
	var R
	var straw: Array = []

	func _init(x_: float = 0.0, seed := 5) -> void:
		x = x_
		R = RNG.Rng.new(seed)

	func hit(h: Dictionary = {}) -> void:
		var push := SELF.num_or(h.get("push"), 1.2)
		var straw_n := int(SELF.num_or(h.get("straw"), 8.0))
		var flash := SELF.num_or(h.get("flash"), 0.05)
		var shiver_v = h.get("shiver")
		var y0 := SELF.num_or(h.get("y"), -26.0)
		omega += push
		flash_t = maxf(flash_t, flash)
		if h.has("skin"):
			skin = h["skin"]
		if SELF.truthy(shiver_v):
			shiver = float(shiver_v)
		for k in straw_n:
			var back: bool = R.next() < 0.3
			var sx: float = x + R.range(-3.0, 3.0)
			var sy: float = y0 + R.range(-3.0, 3.0)
			var vx: float = R.range(-60.0, -5.0) if back else R.range(10.0, 130.0)
			var vy: float = R.range(-120.0, -5.0)
			var life: float = R.range(1.2, 2.2)
			var big: bool = R.next() < 0.5
			straw.append({x = sx, y = sy, vx = vx, vy = vy, age = 0.0, life = life, big = big})

	func step(dt: float) -> void:
		clock += dt
		omega += (-60.0 * theta - 3.4 * omega) * dt
		theta = M.clamp(theta + omega * dt, -0.4, 0.42)
		if flash_t > 0.0:
			flash_t -= dt
		if shiver > 0.0:
			shiver -= dt
		for s in straw:
			s["age"] += dt
			s["vy"] += 210.0 * dt
			s["x"] += s["vx"] * dt
			s["y"] += s["vy"] * dt
			if s["y"] >= 0.0:
				s["y"] = 0.0
				s["vx"] *= 0.2
				s["vy"] = 0.0
		var kept: Array = []
		for s in straw:
			if s["age"] < s["life"]:
				kept.append(s)
		straw = kept

	func draw(buf: PackedInt32Array, w: int, h: int, ox: float, oy: float, flipped: bool) -> void:
		var tan_v := M.tan(theta)
		var sv := 0
		if shiver > 0.0:
			sv = 1 if (int(floor(clock * 30.0)) & 1) != 0 else -1
		var skin_name = "flash" if flash_t > 0.0 else skin
		var sk = null
		if SELF.truthy(skin_name):
			sk = SELF.SKINS.get(skin_name)
		var base := ox + (-x - 1.0 if flipped else x)
		for r in TH:
			var o: float = M.jround(float(TH - 1 - r) * tan_v * 0.8) + float(sv)
			for cx in TW:
				var c: int = SELF.DUMMY[r * TW + cx]
				if c == 0:
					continue
				var px := base + (-(float(cx) - 19.0 + o) - 1.0 if flipped else float(cx) - 19.0 + o)
				var py := oy - float(TH) + float(r)
				if px >= 0.0 and py >= 0.0 and px < float(w) and py < float(h):
					buf[int(py) * w + int(px)] = C.mix(c, sk[0], sk[1]) if sk != null else c

	func draw_straw(buf: PackedInt32Array, w: int, h: int, ox: float, oy: float, flipped: bool) -> void:
		for s in straw:
			var c: int = SELF.STRAW[mini(4, int(floor((float(s["age"]) / float(s["life"])) * 5.0)))]
			var lx := int(M.jround(float(s["x"])))
			var ly := int(M.jround(float(s["y"]))) - 1
			for i in (2 if s["big"] else 1):
				var px := ox + (-(float(lx + i)) - 1.0 if flipped else float(lx + i))
				var py := oy + float(ly)
				if px >= 0.0 and py >= 0.0 and px < float(w) and py < float(h):
					buf[int(py) * w + int(px)] = c

class Act extends RefCounted:
	const SELF = preload("res://addons/pixelfx/core/act.gd")
	const M = preload("res://addons/pixelfx/core/math.gd")
	const C = preload("res://addons/pixelfx/core/color.gd")
	const BITS = preload("res://addons/pixelfx/core/bits.gd")
	const PX = preload("res://addons/pixelfx/core/fx.gd")
	const A = preload("res://addons/pixelfx/core/actor.gd")
	const RIG = preload("res://addons/pixelfx/core/rig.gd")
	const RNG = preload("res://addons/pixelfx/core/rng.gd")

	var module
	var fx
	var meta: Dictionary
	var act: Dictionary
	var targets: Array = []
	var on_hit: Callable = Callable()

	var _track: Array = []
	var _span: Dictionary = {}
	var _x := 0.0
	var _y := 0.0
	var _flip := false
	var _duration := 1.0
	var _looping := false
	var _hits: Array = []
	var _dust: Array = []
	var _rng
	var _specks: Array = []
	var _ghosts: Array = []
	var _gc := 0
	var _t := 0.0
	var _stop := 0.0
	var _stopped := false
	var _shake_t := 0.0
	var _shake0 := 0.0
	var _amp := 0.0
	var _nh := 0
	var _nd := 0
	var _loop_n := 0
	var _g_acc := 0.0
	var _last: Dictionary = {}
	var _scratch = null

	func _init(module_: Object, o: Dictionary = {}) -> void:
		module = module_
		meta = module.META
		act = SELF.act_of(module)
		_duration = SELF.num_or(meta.get("duration"), 1.0)
		_looping = SELF.truthy(meta.get("loop"))
		_flip = SELF.truthy(o.get("flip"))
		var seed_v = o.get("seed")
		if seed_v == null:
			var meta_opts = meta.get("options")
			if meta_opts != null:
				seed_v = meta_opts.get("seed")
		var seed_i := int(1 if seed_v == null else seed_v)
		fx = PX.create_fx(module, o)
		var poses = act.get("poses")
		_track = poses if poses != null else [[0.0, RIG.STAND.duplicate()]]
		_span = SELF.act_span(module)
		_x = SELF.num_or(o.get("x"), 0.0)
		_y = SELF.num_or(o.get("y"), 0.0)
		var tlist: Array = SELF.target_list(act)
		for i in tlist.size():
			var g: Dictionary = tlist[i]
			targets.append(SELF.Target.new(SELF.num_or(g.get("x"), 66.0), seed_i + 4 + i))
		var raw_hits = act.get("hits")
		if raw_hits != null:
			for h in raw_hits:
				_hits.append(h.duplicate())
			_hits = SELF.stable_by_t(_hits)
		var raw_dust = act.get("dust")
		if raw_dust != null:
			_dust = raw_dust.duplicate()
		_rng = RNG.Rng.new(seed_i + 9)
		var ramp = o.get("palette")
		if ramp == null:
			var meta_opts2 = meta.get("options")
			ramp = null if meta_opts2 == null else meta_opts2.get("palette")
		var ghost_src = act.get("ghost")
		if ghost_src == null and ramp is Array and not (ramp as Array).is_empty():
			ghost_src = (ramp as Array)[int(floor(float((ramp as Array).size()) * 0.7))]
		_gc = C.hex("#8fb4ff" if ghost_src == null else ghost_src)
		_t = float(_span["from"])
		_pose_now()

	func _pose_now() -> Dictionary:
		var tt := _t
		if _looping and _t >= _duration:
			tt = fmod(_t, _duration)
		var q: Dictionary = SELF.pose_at(_track, tt)
		if not _looping and SELF.is_held(_track, tt):
			var up := float(int(floor(tt * 3.0)) & 1)
			var merged: Dictionary = RIG.STAND.duplicate()
			for k in q:
				merged[k] = q[k]
			merged["crouch"] = SELF.num_or(q.get("crouch"), 0.0) + up
			merged["fy"] = SELF.num_or(q.get("fy"), RIG.STAND["fy"]) + up
			merged["by"] = SELF.num_or(q.get("by"), RIG.STAND["by"]) + up
			q = merged
		_last = q
		return q

	func shake() -> Array:
		if _shake_t <= 0.0:
			return [0, 0]
		var k := _amp * (_shake_t / _shake0)
		var f := floor(_shake_t * 60.0)
		return [M.jround(M.sin(f * 2.4) * k), M.jround(M.cos(f * 3.7) * k * 0.7)]

	func frozen() -> bool:
		return _stop > 0.0

	func pose() -> Dictionary:
		return _last

	func get_t() -> float:
		return _t

	func update(dt: float) -> void:
		if _shake_t > 0.0:
			_shake_t -= dt
		if _stop > 0.0:
			_stop -= dt
			return
		var t0 := _t
		_t += dt
		if _t >= 0.0:
			fx.update(_t if t0 < 0.0 else dt)
		if _looping and _t >= _duration:
			var n := int(floor(_t / _duration))
			if n != _loop_n:
				_loop_n = n
				_nh = 0
				_nd = 0
		var tt := fmod(_t, _duration) if _looping and _t >= _duration else _t
		while _nh < _hits.size() and SELF.num_or(_hits[_nh].get("t"), 0.0) <= tt:
			var h: Dictionary = _hits[_nh]
			var stop_v = h.get("stop")
			if SELF.truthy(stop_v):
				_stop = maxf(_stop, float(stop_v))
			var shake_v = h.get("shake")
			if SELF.truthy(shake_v):
				_shake_t = float(shake_v)
				_shake0 = float(shake_v)
				_amp = SELF.num_or(h.get("amp"), 2.0)
			var tg = h.get("target")
			if not (tg is bool and tg == false):
				var at = h.get("at")
				for i in targets.size():
					if at == null or int(at) == i:
						targets[i].hit(h)
			if on_hit.is_valid():
				on_hit.call(h)
			_nh += 1
		while _nd < _dust.size() and SELF.num_or(_dust[_nd].get("t"), 0.0) <= tt:
			var d: Dictionary = _dust[_nd]
			var n := int(SELF.num_or(d.get("n"), 6.0))
			for i in n:
				var dir
				if d.get("dir") == null:
					dir = -1 if _rng.next() < 0.5 else 1
				else:
					dir = d["dir"]
				var sx: float = SELF.num_or(d.get("x"), 0.0) + _rng.range(-3.0, 3.0)
				var sy: float = -1.0 - _rng.range(0.0, 2.0)
				var vx: float = float(dir) * _rng.range(22.0, 90.0)
				var vy: float = _rng.range(-34.0, -6.0)
				var life: float = _rng.range(0.16, 0.4)
				var big: bool = _rng.next() < 0.45
				var dc = d.get("c")
				var c: int = C.hex(dc) if SELF.truthy(dc) else 0
				_specks.append({x = sx, y = sy, vx = vx, vy = vy, age = 0.0, life = life, big = big, c = c})
			_nd += 1
		for k in _specks:
			k["age"] += dt
			k["vx"] *= 1.0 - 5.0 * dt
			k["vy"] += 110.0 * dt
			k["x"] += k["vx"] * dt
			k["y"] = minf(-1.0, float(k["y"]) + float(k["vy"]) * dt)
		for i in range(_specks.size() - 1, -1, -1):
			if _specks[i]["age"] >= _specks[i]["life"]:
				_specks.remove_at(i)
		var q := _pose_now()
		for g in targets:
			g.step(dt)
		_g_acc += dt
		if SELF.truthy(q.get("ghost")) and _g_acc >= 1.0 / 30.0:
			_g_acc = 0.0
			_ghosts.append({q = q, age = 0.0})
			if _ghosts.size() > 7:
				_ghosts.pop_front()
		for g in _ghosts:
			g["age"] += dt
		while not _ghosts.is_empty() and float(_ghosts[0]["age"]) > SELF.GHOST_LIFE:
			_ghosts.pop_front()

	func _scratch_for(f) -> Dictionary:
		if _scratch == null or int(_scratch["a"].w) != int(f.w) or int(_scratch["a"].h) != int(f.h):
			_scratch = {a = PX.create_frame(f.w, f.h, f.ox, f.oy), b = PX.create_frame(f.w, f.h, f.ox, f.oy)}
		return _scratch

	func draw(frame, opts: Dictionary = {}) -> void:
		var body: bool = opts.get("body", true)
		var show_target: bool = opts.get("target", true)
		var W: int = frame.w
		var H: int = frame.h
		var q: Dictionary = _last
		var active := _t >= 0.0
		var flipped := _flip
		var tgt: Array = targets if show_target else []
		var FX: float = _x - float(frame.ox)
		var FY: float = _y - float(frame.oy)
		var frame_color: PackedInt32Array = frame.color
		var frame_light: PackedInt32Array = frame.light
		var frame_lx0: PackedInt32Array = frame.light_x0
		var frame_lx1: PackedInt32Array = frame.light_x1
		var ghosts: Array = _ghosts
		var has_ghosts := not ghosts.is_empty()
		var gc_v := _gc
		var draw_targets := func() -> void:
			for g in tgt:
				g.draw(frame_color, W, H, FX, FY, flipped)
		var draw_straw := func() -> void:
			for g in tgt:
				g.draw_straw(frame_color, W, H, FX, FY, flipped)
		var draw_dust := func() -> void:
			for k in _specks:
				var c := 0
				if int(k["c"]) != 0:
					c = int(k["c"])
				else:
					c = int(SELF.DUST[mini(3, int(floor((float(k["age"]) / float(k["life"])) * 4.0)))])
				var lx := int(M.jround(float(k["x"])))
				var py := FY + M.jround(float(k["y"]))
				for i in (2 if k["big"] else 1):
					var px := (FX - float(lx + i) - 1.0) if flipped else (FX + float(lx + i))
					if px >= 0.0 and py >= 0.0 and px < float(W) and py < float(H):
						frame_color[int(py) * W + int(px)] = c
		if not body:
			if active:
				fx.draw(frame, "back")
			draw_targets.call()
			if active:
				fx.draw(frame, "front")
			draw_straw.call()
			return
		var rx := M.jround(SELF.num_or(q.get("x"), 0.0))
		var ry := M.jround(SELF.num_or(q.get("y"), 0.0))
		var bx := FX + (-rx if flipped else rx)
		var by := FY + ry
		var r: Dictionary = RIG.posed(q)
		var rn: int = int(r["n"])
		var rxs = r["xs"]
		var rys = r["ys"]
		var rcol = r["color"]
		var rsrc = r["src"]
		var paint := func(i: int, color: int) -> void:
			var px := (bx - float(rxs[i]) - 1.0) if flipped else (bx + float(rxs[i]))
			var py := by + float(rys[i])
			if px < 0.0 or py < 0.0 or px >= float(W) or py >= float(H):
				return
			var idx := int(py) * W + int(px)
			frame_color[idx] = color
			if has_ghosts:
				frame_light[idx] = 0
		var draw_ghosts := func() -> void:
			for g in ghosts:
				var gq: Dictionary = g["q"]
				var gr: Dictionary = RIG.posed(gq)
				var grx := M.jround(SELF.num_or(gq.get("x"), 0.0))
				var gry := M.jround(SELF.num_or(gq.get("y"), 0.0))
				var gx := FX + (-grx if flipped else grx)
				var gy := FY + gry
				var k := 0.5 * (1.0 - float(g["age"]) / SELF.GHOST_LIFE)
				var r0 := float(gc_v & 255) * k
				var g0 := float(BITS.ushr(gc_v, 8) & 255) * k
				var b0 := float(BITS.ushr(gc_v, 16) & 255) * k
				var gn: int = int(gr["n"])
				var gxs = gr["xs"]
				var gys = gr["ys"]
				for i in gn:
					var px := (gx - float(gxs[i]) - 1.0) if flipped else (gx + float(gxs[i]))
					var py := gy + float(gys[i])
					if px < 0.0 or py < 0.0 or px >= float(W) or py >= float(H):
						continue
					var ix := int(px)
					var iy := int(py)
					var j := iy * W + ix
					var d: int = frame_light[j]
					var rr := int(minf(255.0, float(d & 255) + r0))
					var gg := int(minf(255.0, float(BITS.ushr(d, 8) & 255) + g0))
					var bb := int(minf(255.0, float(BITS.ushr(d, 16) & 255) + b0))
					frame_light[j] = (255 << 24) | (bb << 16) | (gg << 8) | rr
					if ix < frame_lx0[iy]:
						frame_lx0[iy] = ix
					if ix > frame_lx1[iy]:
						frame_lx1[iy] = ix
					if iy < frame.light_y0:
						frame.light_y0 = iy
					if iy > frame.light_y1:
						frame.light_y1 = iy
					frame.has_light = true
		var shadow := func() -> void:
			var sy := FY
			var cx := FX + (-rx if flipped else rx)
			var hw := 10.0 + float(int(abs(SELF.num_or(q.get("ffx"), 0.0) - SELF.num_or(q.get("fbx"), 0.0))) >> 1) - float(mini(8, int(abs(ry)) >> 1))
			if sy < 0.0 or sy >= float(H):
				return
			var iy := int(sy)
			for dy in 2:
				var x := -hw + float(dy * 2)
				while x <= hw - float(dy * 2):
					var px := cx + x
					if px >= 0.0 and px < float(W) and iy + dy < H:
						var idx := (iy + dy) * W + int(px)
						var cc: int = frame_color[idx]
						frame_color[idx] = (cc & 0xffffff) | (maxi(BITS.ushr(cc, 24), 110) << 24)
					x += 1.0
		if not SELF.truthy(act.get("onBody")):
			if active:
				fx.draw(frame, "back")
			draw_targets.call()
			shadow.call()
			draw_ghosts.call()
			for i in rn:
				paint.call(i, int(rcol[i]))
			if active:
				fx.draw(frame, "front")
			draw_straw.call()
			draw_dust.call()
			return
		var scratch: Dictionary = _scratch_for(frame)
		var fa = scratch["a"]
		var fb = scratch["b"]
		PX.clear_frame(fa)
		PX.clear_frame(fb)
		if active:
			fx.draw(fa, "back")
		fb.color = fa.color.duplicate()
		fb.light = fa.light.duplicate()
		fb.light_x0 = fa.light_x0.duplicate()
		fb.light_x1 = fa.light_x1.duplicate()
		fb.light_y0 = fa.light_y0
		fb.light_y1 = fa.light_y1
		fb.has_light = fa.has_light
		var tt_actor := M.clamp(_t, 0.0, _duration)
		if _looping:
			tt_actor = 0.0 if _t < 0.0 else fmod(_t, _duration)
		var alpha := 1.0
		if active:
			alpha = A.actor_alpha_of(module, tt_actor, fx.options)
		var actor_o = fx.options.get("actor")
		if actor_o == null:
			actor_o = A.stock_actor(2)
		A.draw_actor(PX.painter_for(fb).place(FX, FY, flipped), actor_o, alpha)
		if active:
			fx.draw(fb, "front")
		var follow: float = SELF.num_or(act.get("follow"), 1.0)
		var lean: float = SELF.num_or(q.get("lean"), 0.0) * follow
		var cr: float = SELF.num_or(q.get("crouch"), 0.0) * follow
		var shift_of := func(ly: float) -> Array:
			var kk: float = M.clamp((-11.0 - ly) / 7.0, 0.0, 1.0)
			var ff: float = M.clamp((-1.0 - ly) / 6.0, 0.0, 1.0)
			return [M.jround(lean * kk + rx * ff), M.jround(cr * kk + ry * ff)]
		var rest := func(sx: int, sy: int) -> bool:
			var c := ((FX - float(sx) - 1.0) if flipped else (float(sx) - FX)) + 12.0
			var r0 := float(sy) - FY + 38.0
			if c < 0.0 or r0 < 0.0 or c >= 24.0 or r0 >= 38.0:
				return false
			return SELF.REST_MASK[int(r0) * 24 + int(c)] == 1
		var copy := func(light_buf: bool, sx: int, sy: int, s: int) -> void:
			var sh: Array = shift_of.call(float(sy) - FY)
			var dx: float = sh[0]
			var dy: float = sh[1]
			var px := float(sx) + (-dx if flipped else dx)
			var py := float(sy) + dy
			if px < 0.0 or py < 0.0 or px >= float(W) or py >= float(H):
				return
			var ix := int(px)
			var iy := int(py)
			var i := iy * W + ix
			if light_buf:
				var dl: int = frame_light[i]
				var rr := int(minf(255.0, float(dl & 255) + float(s & 255)))
				var gg := int(minf(255.0, float((dl >> 8) & 255) + float((s >> 8) & 255)))
				var bb := int(minf(255.0, float((dl >> 16) & 255) + float((s >> 16) & 255)))
				frame_light[i] = (255 << 24) | (bb << 16) | (gg << 8) | rr
				if ix < frame_lx0[iy]:
					frame_lx0[iy] = ix
				if ix > frame_lx1[iy]:
					frame_lx1[iy] = ix
				if iy < frame.light_y0:
					frame.light_y0 = iy
				if iy > frame.light_y1:
					frame.light_y1 = iy
				frame.has_light = true
			elif BITS.ushr(s, 24) == 255 or frame_color[i] == 0:
				frame_color[i] = s
			else:
				var kk := float(BITS.ushr(s, 24)) / 255.0
				var dc: int = frame_color[i]
				var crr := int(M.jround(float(BITS.ushr(s, 16) & 255) * kk + float((dc >> 16) & 255) * (1.0 - kk)))
				var cgg := int(M.jround(float(BITS.ushr(s, 8) & 255) * kk + float((dc >> 8) & 255) * (1.0 - kk)))
				var cbb := int(M.jround(float(s & 255) * kk + float(dc & 255) * (1.0 - kk)))
				frame_color[i] = (maxi(BITS.ushr(s, 24), BITS.ushr(dc, 24)) << 24) | (crr << 16) | (cgg << 8) | cbb
		var rest_index := func(s: int) -> int:
			var c := s % 24
			var r0 := int(float(s) / 24.0)
			var sx := (FX - float(c - 12) - 1.0) if flipped else (FX + float(c - 12))
			var sy := FY + float(r0 - 38)
			if sx < 0.0 or sy < 0.0 or sx >= float(W) or sy >= float(H):
				return -1
			return int(sy) * W + int(sx)
		var ac = fa.color
		var al = fa.light
		var bc = fb.color
		var bl = fb.light
		draw_targets.call()
		shadow.call()
		for sy in H:
			for sx in W:
				var c: int = ac[sy * W + sx]
				if c != 0:
					copy.call(false, sx, sy, c)
		draw_ghosts.call()
		for i in rn:
			var src_v: int = int(rsrc[i])
			var s: int = int(SELF.NEAREST[src_v]) if src_v >= 0 else -1
			if s < 0:
				if alpha > 0.5:
					paint.call(i, int(rcol[i]))
				continue
			var j := rest_index.call(s)
			var rest_px: int = int(SELF.REST_PX[s])
			var v: int = int(bc[j]) if j >= 0 else rest_px
			if v == 0:
				continue
			if BITS.i32(v) == BITS.i32(rest_px):
				paint.call(i, int(rcol[i]))
			else:
				paint.call(i, SELF.carry(v, rest_px, int(rcol[i])))
		for sy in H:
			for sx in W:
				var j := sy * W + sx
				if bc[j] != 0 and bc[j] != ac[j] and not rest.call(sx, sy):
					copy.call(false, sx, sy, int(bc[j]))
				if (bl[j] & 0xffffff) != 0:
					copy.call(true, sx, sy, int(bl[j]))
		draw_straw.call()
		draw_dust.call()

	func stop() -> void:
		fx.stop()
		_stopped = true

	func done() -> bool:
		return fx.done() if _stopped else (_t >= float(_span["to"]) and _stop <= 0.0)
