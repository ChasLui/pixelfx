extends RefCounted

const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")

const _TWO_PI := TAU
const COLLIDER_STRIDE := 8
const MAX_SCENE_COLLIDERS := 32
const INTEL_STRIDE := 24

var _recipes: Dictionary = {} # recipe_id: int -> PackedFloat32Array
var _instances: Dictionary = {} # handle: int -> Dictionary
var _next_handle := 1

# Packed analytical scene colliders (zero-alloc SOA, max 32)
var _collider_count := 0
var _col_type := PackedInt32Array()
var _col_a := PackedFloat32Array()
var _col_b := PackedFloat32Array()
var _col_c := PackedFloat32Array()
var _col_d := PackedFloat32Array()
var _col_e := PackedFloat32Array()
var _col_f := PackedFloat32Array()
var _col_g := PackedFloat32Array()
var _tmp_col_type := PackedInt32Array()
var _tmp_col_a := PackedFloat32Array()
var _tmp_col_b := PackedFloat32Array()
var _tmp_col_c := PackedFloat32Array()
var _tmp_col_d := PackedFloat32Array()
var _tmp_col_e := PackedFloat32Array()
var _tmp_col_f := PackedFloat32Array()
var _tmp_col_g := PackedFloat32Array()

# Analytical particle intelligence steering state (1:1 parity with pixelfx3d_native.cpp)
var _intel_enabled := false
var _intel_profile_id := 0
var _intel_caster_pos := Vector3.ZERO
var _intel_enemy_pos := Vector3.ZERO
var _intel_enemy_vel := Vector3.ZERO
var _intel_blade_tip := Vector3.ZERO
var _intel_blade_vel := Vector3.ZERO
var _intel_shield_pos := Vector3.ZERO
var _intel_shield_active := false
var _intel_intensity := 1.0
var _intel_fx_phase := 0.0
var _intel_flags := 15

# Reusable light scratch (top 8)
var _l_wx := PackedFloat32Array()
var _l_wy := PackedFloat32Array()
var _l_wz := PackedFloat32Array()
var _l_r := PackedFloat32Array()
var _l_g := PackedFloat32Array()
var _l_b := PackedFloat32Array()
var _l_e := PackedFloat32Array()
var _l_rng := PackedFloat32Array()

func _init() -> void:
	_l_wx.resize(SCHEMA.MAX_LIGHTS)
	_l_wy.resize(SCHEMA.MAX_LIGHTS)
	_l_wz.resize(SCHEMA.MAX_LIGHTS)
	_l_r.resize(SCHEMA.MAX_LIGHTS)
	_l_g.resize(SCHEMA.MAX_LIGHTS)
	_l_b.resize(SCHEMA.MAX_LIGHTS)
	_l_e.resize(SCHEMA.MAX_LIGHTS)
	_l_rng.resize(SCHEMA.MAX_LIGHTS)
	_col_type.resize(MAX_SCENE_COLLIDERS)
	_col_a.resize(MAX_SCENE_COLLIDERS)
	_col_b.resize(MAX_SCENE_COLLIDERS)
	_col_c.resize(MAX_SCENE_COLLIDERS)
	_col_d.resize(MAX_SCENE_COLLIDERS)
	_col_e.resize(MAX_SCENE_COLLIDERS)
	_col_f.resize(MAX_SCENE_COLLIDERS)
	_col_g.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_type.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_a.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_b.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_c.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_d.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_e.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_f.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_g.resize(MAX_SCENE_COLLIDERS)

static func _sanf(v: float, fallback: float = 0.0) -> float:
	if is_nan(v) or is_inf(v):
		return fallback
	return v

func clear_recipes() -> void:
	_recipes.clear()

func register_recipe(recipe_id: int, bytecode: PackedFloat32Array) -> bool:
	if bytecode.size() < SCHEMA.HEADER_FLOATS + SCHEMA.PALETTE_FLOATS:
		return false
	var dur := bytecode[0]
	var nl_f := bytecode[6]
	if is_nan(dur) or is_inf(dur) or dur <= 0.0:
		return false
	if is_nan(nl_f) or is_inf(nl_f) or nl_f < 0.0 or nl_f > 4096.0:
		return false
	var n_layers := int(nl_f)
	var need := SCHEMA.HEADER_FLOATS + SCHEMA.PALETTE_FLOATS + n_layers * SCHEMA.LAYER_STRIDE
	if bytecode.size() < need:
		return false
	_recipes[recipe_id] = bytecode
	return true

func spawn_instance(
	recipe_id: int,
	px: float,
	py: float,
	pz: float,
	yaw: float,
	scale: float,
	speed: float,
	fx_seed: int,
	palette_override: PackedFloat32Array
) -> int:
	if not _recipes.has(recipe_id):
		return -1
	var h := _next_handle
	_next_handle += 1
	_instances[h] = {
		"recipe_id": recipe_id,
		"px": _sanf(px),
		"py": _sanf(py),
		"pz": _sanf(pz),
		"yaw": _sanf(yaw),
		"scale": maxf(0.01, _sanf(scale, 1.0)),
		"speed": maxf(0.0, _sanf(speed, 1.0)),
		"seed": fx_seed & 0xFFFFFFFF,
		"pal": palette_override,
		"t": 0.0,
		"playing": true,
		"done": false,
	}
	return h

func set_instance_transform(handle: int, px: float, py: float, pz: float, yaw: float, scale: float) -> void:
	if not _instances.has(handle):
		return
	var inst: Dictionary = _instances[handle]
	inst["px"] = _sanf(px)
	inst["py"] = _sanf(py)
	inst["pz"] = _sanf(pz)
	inst["yaw"] = _sanf(yaw)
	inst["scale"] = maxf(0.01, _sanf(scale, 1.0))

func set_instance_time(handle: int, t: float, playing: bool) -> void:
	if not _instances.has(handle):
		return
	var inst: Dictionary = _instances[handle]
	inst["t"] = _sanf(t)
	inst["playing"] = playing
	inst["done"] = false

func despawn_instance(handle: int) -> void:
	_instances.erase(handle)

func clear_instances() -> void:
	_instances.clear()

func clear_colliders() -> void:
	_collider_count = 0

func clear_intel_state() -> void:
	_intel_enabled = false

func set_intel_state(data: PackedFloat32Array) -> void:
	if data.size() < INTEL_STRIDE or not _is_fin(data[0]) or data[0] <= 0.5:
		_intel_enabled = false
		return
	_intel_enabled = true
	_intel_profile_id = clampi(int(round(_sanf(data[1], 0.0))), 0, 8)
	_intel_caster_pos = Vector3(_sanf(data[2], 0.0), _sanf(data[3], 0.0), _sanf(data[4], 0.0))
	_intel_enemy_pos = Vector3(_sanf(data[5], 0.0), _sanf(data[6], 0.0), _sanf(data[7], 0.0))
	_intel_enemy_vel = Vector3(
		clampf(_sanf(data[8], 0.0), -40.0, 40.0),
		clampf(_sanf(data[9], 0.0), -40.0, 40.0),
		clampf(_sanf(data[10], 0.0), -40.0, 40.0)
	)
	_intel_blade_tip = Vector3(_sanf(data[11], 0.0), _sanf(data[12], 0.0), _sanf(data[13], 0.0))
	_intel_blade_vel = Vector3(
		clampf(_sanf(data[14], 0.0), -40.0, 40.0),
		clampf(_sanf(data[15], 0.0), -40.0, 40.0),
		clampf(_sanf(data[16], 0.0), -40.0, 40.0)
	)
	_intel_shield_pos = Vector3(_sanf(data[17], 0.0), _sanf(data[18], 0.0), _sanf(data[19], 0.0))
	_intel_shield_active = _is_fin(data[20]) and data[20] > 0.5
	_intel_intensity = clampf(_sanf(data[21], 1.0), 0.0, 2.0)
	_intel_fx_phase = clampf(_sanf(data[22], 0.0), 0.0, 1.0)
	_intel_flags = clampi(int(round(_sanf(data[23], 15.0))), 0, 65535)

func set_colliders(data: PackedFloat32Array) -> void:
	_collider_count = 0
	var n_floats := data.size()
	if n_floats < COLLIDER_STRIDE:
		return

	var n_records := int(n_floats / COLLIDER_STRIDE)
	var tmp_count := 0
	for rec in n_records:
		if tmp_count >= MAX_SCENE_COLLIDERS:
			break
		var off := rec * COLLIDER_STRIDE
		var raw_t := data[off + 0]
		if not _is_fin(raw_t) or raw_t < 0.5 or raw_t > 3.5:
			continue
		var ctype := int(round(raw_t))

		if ctype == 1:
			var cx := _sanf(data[off + 1], 0.0)
			var y_min := _sanf(data[off + 2], 0.0)
			var cz := _sanf(data[off + 3], 0.0)
			var y_max := _sanf(data[off + 4], y_min + 1.0)
			if y_max < y_min:
				var t_swap := y_min
				y_min = y_max
				y_max = t_swap
			if y_max - y_min < 0.05:
				y_max = y_min + 0.05
			var rad := clampf(_sanf(data[off + 5], 0.5), 0.05, 8.0)
			var rest := clampf(_sanf(data[off + 6], 0.5), 0.0, 0.98)
			var flags := _sanf(data[off + 7], 0.0)
			_tmp_col_type[tmp_count] = 1
			_tmp_col_a[tmp_count] = cx
			_tmp_col_b[tmp_count] = y_min
			_tmp_col_c[tmp_count] = cz
			_tmp_col_d[tmp_count] = y_max
			_tmp_col_e[tmp_count] = rad
			_tmp_col_f[tmp_count] = rest
			_tmp_col_g[tmp_count] = flags
			tmp_count += 1
		elif ctype == 2:
			var cx := _sanf(data[off + 1], 0.0)
			var cy := _sanf(data[off + 2], 0.0)
			var cz := _sanf(data[off + 3], 0.0)
			var nx_r := data[off + 4]
			var ny_r := data[off + 5]
			var nz_r := data[off + 6]
			if not (_is_fin(nx_r) and _is_fin(ny_r) and _is_fin(nz_r)):
				continue
			var n2 := nx_r * nx_r + ny_r * ny_r + nz_r * nz_r
			if not _is_fin(n2) or n2 < 1e-10:
				continue
			var inv_n := 1.0 / sqrt(n2)
			var rad := clampf(_sanf(data[off + 7], 0.48), 0.1, 4.0)
			_tmp_col_type[tmp_count] = 2
			_tmp_col_a[tmp_count] = cx
			_tmp_col_b[tmp_count] = cy
			_tmp_col_c[tmp_count] = cz
			_tmp_col_d[tmp_count] = nx_r * inv_n
			_tmp_col_e[tmp_count] = ny_r * inv_n
			_tmp_col_f[tmp_count] = nz_r * inv_n
			_tmp_col_g[tmp_count] = rad
			tmp_count += 1
		elif ctype == 3:
			var cx := _sanf(data[off + 1], 0.0)
			var floor_y := _sanf(data[off + 2], 0.0)
			var cz := _sanf(data[off + 3], 0.0)
			var max_h := clampf(_sanf(data[off + 4], 2.5), 0.05, 100.0)
			var inner_r := clampf(_sanf(data[off + 5], 28.0), 0.5, 500.0)
			var rest := clampf(_sanf(data[off + 6], 0.45), 0.0, 0.98)
			_tmp_col_type[tmp_count] = 3
			_tmp_col_a[tmp_count] = cx
			_tmp_col_b[tmp_count] = floor_y
			_tmp_col_c[tmp_count] = cz
			_tmp_col_d[tmp_count] = max_h
			_tmp_col_e[tmp_count] = inner_r
			_tmp_col_f[tmp_count] = rest
			_tmp_col_g[tmp_count] = 0.0
			tmp_count += 1

	# Order deterministically: Type 2 (Shields) -> Type 1 (Capsules/Cylinders) -> Type 3 (Outer Curbs)
	for want in [2, 1, 3]:
		for i in tmp_count:
			if _tmp_col_type[i] == want:
				_col_type[_collider_count] = _tmp_col_type[i]
				_col_a[_collider_count] = _tmp_col_a[i]
				_col_b[_collider_count] = _tmp_col_b[i]
				_col_c[_collider_count] = _tmp_col_c[i]
				_col_d[_collider_count] = _tmp_col_d[i]
				_col_e[_collider_count] = _tmp_col_e[i]
				_col_f[_collider_count] = _tmp_col_f[i]
				_col_g[_collider_count] = _tmp_col_g[i]
				_collider_count += 1

func active_count() -> int:
	return _instances.size()

func is_instance_done(handle: int) -> bool:
	if not _instances.has(handle):
		return true
	return bool(_instances[handle]["done"])

func step_and_pack(
	dt: float,
	cam_x: float,
	cam_y: float,
	cam_z: float,
	b0: PackedFloat32Array,
	b1: PackedFloat32Array,
	b2: PackedFloat32Array,
	b3: PackedFloat32Array,
	b4: PackedFloat32Array,
	b5: PackedFloat32Array,
	b6: PackedFloat32Array,
	lights: PackedFloat32Array,
	counts: PackedInt32Array
) -> int:
	var dt_s := _sanf(dt, 0.0)
	var bufs: Array[PackedFloat32Array] = [b0, b1, b2, b3, b4, b5, b6]
	var caps := PackedInt32Array()
	caps.resize(SCHEMA.BATCH_COUNT)
	var cnt := PackedInt32Array()
	cnt.resize(SCHEMA.BATCH_COUNT)
	for bi in SCHEMA.BATCH_COUNT:
		caps[bi] = int(bufs[bi].size() / SCHEMA.INSTANCE_STRIDE)
		cnt[bi] = 0

	var light_count := 0
	var max_shake := 0.0
	var cam := Vector3(_sanf(cam_x), _sanf(cam_y), _sanf(cam_z))
	var expired: Array[int] = []

	for handle_key in _instances.keys():
		var h: int = handle_key
		var inst: Dictionary = _instances[h]
		var bc: PackedFloat32Array = _recipes.get(int(inst["recipe_id"]), PackedFloat32Array())
		if bc.is_empty():
			expired.append(h)
			continue

		var dur: float = maxf(0.05, bc[0])
		var is_loop: bool = bc[1] > 0.5
		var recipe_scale: float = maxf(0.05, bc[2])
		var origin_y: float = bc[3]
		var hit_time: float = bc[4]
		var shake: float = bc[5]
		var n_layers: int = int(bc[6])

		var t: float = float(inst["t"])
		if bool(inst["playing"]) and dt_s > 0.0:
			t += dt_s * float(inst["speed"])
			inst["t"] = t

		var t_eval := t
		if is_loop:
			t_eval = fposmod(t, dur)
			if bool(inst["playing"]):
				inst["t"] = t_eval
		else:
			if t >= dur:
				inst["done"] = true
				expired.append(h)
				continue
			if t < 0.0:
				continue

		var norm_t := clampf(t_eval / dur, 0.0, 1.0)
		if shake > 0.0:
			var s_val := 0.0
			if hit_time >= 0.0:
				var dt_h := t_eval - hit_time
				if dt_h >= -1e-6 and dt_h < 0.45:
					s_val = shake * exp(-maxf(0.0, dt_h) * 8.0)
			else:
				s_val = shake * _alpha_env(norm_t, 0.08, 0.65)
			if s_val > max_shake:
				max_shake = s_val

		var ipos := Vector3(float(inst["px"]), float(inst["py"]), float(inst["pz"]))
		var yaw: float = float(inst["yaw"])
		var cy := cos(yaw)
		var sy := sin(yaw)
		var total_scale: float = float(inst["scale"]) * recipe_scale
		var fx_seed: int = int(inst["seed"]) & 0xFFFFFFFF
		var pal_ovr: PackedFloat32Array = inst["pal"]
		var use_ovr := pal_ovr.size() >= 16

		for li in n_layers:
			var b := SCHEMA.HEADER_FLOATS + SCHEMA.PALETTE_FLOATS + li * SCHEMA.LAYER_STRIDE
			var t0 := bc[b + 2]
			var t1 := bc[b + 3]
			if norm_t < t0 or norm_t > t1:
				continue

			var kind := int(bc[b + 0])
			var batch_mode := int(bc[b + 1])
			var count := clampi(int(bc[b + 4]), 1, 128)
			var seed_off := int(bc[b + 5]) & 0xFFFFFFFF

			var dt_layer := maxf(t1 - t0, 1e-5)
			var u := (norm_t - t0) / dt_layer
			var ease_id := int(bc[b + 37])
			var ue := _ease(ease_id, u)

			var alpha_in := bc[b + 26]
			var alpha_out := bc[b + 27]

			var c0_idx := int(bc[b + 24])
			var c1_idx := int(bc[b + 25])
			var col0: Color
			var col1: Color
			if c0_idx < 0:
				col0 = Color(bc[b + 44], bc[b + 45], bc[b + 46], bc[b + 47])
				col1 = col0
			else:
				col0 = _pal_color(bc, pal_ovr, use_ovr, c0_idx)
				col1 = _pal_color(bc, pal_ovr, use_ovr, c1_idx)

			var col_u := col0.lerp(col1, ue)
			var lseed := _hash32(fx_seed ^ _mul32(seed_off, 0x9e3779b1) ^ ((li * 97) & 0xFFFFFFFF))

			var p0 := Vector3(bc[b + 6], bc[b + 7], bc[b + 8])
			var p1 := Vector3(bc[b + 9], bc[b + 10], bc[b + 11])
			var s0 := Vector3(bc[b + 12], bc[b + 13], bc[b + 14])
			var s1 := Vector3(bc[b + 15], bc[b + 16], bc[b + 17])
			var r0 := Vector3(bc[b + 18], bc[b + 19], bc[b + 20])
			var r1 := Vector3(bc[b + 21], bc[b + 22], bc[b + 23])

			var hdr := bc[b + 28]
			var style := int(bc[b + 29])
			var spread := bc[b + 30]
			var spd := bc[b + 31]
			var grav := bc[b + 32]
			var drag := bc[b + 33]
			var swirl := bc[b + 34]
			var turb := bc[b + 35]
			var arc_span := bc[b + 36]
			var stretch := bc[b + 38]
			var dark_core := bc[b + 39]
			var light_range := bc[b + 40]
			var emit_mode := int(bc[b + 41])
			var life_min := clampf(bc[b + 42], 0.05, 1.0)
			var life_max := clampf(bc[b + 43], life_min, 1.0)
			var layer_dur := dt_layer * dur

			if kind == SCHEMA.KIND_RIBBON:
				var env := _alpha_env(u, alpha_in, alpha_out)
				if env <= 1e-4:
					continue
				var lp_base := p0.lerp(p1, ue)
				lp_base.y += origin_y
				var ls_base := s0.lerp(s1, ue)
				var lr_base := r0.lerp(r1, ue)
				var cw := -1.0 if dark_core > 0.5 else turb
				var col := Color(col_u.r, col_u.g, col_u.b, col_u.a * env)

				if count <= 1:
					var wp := _to_world(ipos, cy, sy, total_scale, lp_base)
					var ws := ls_base * total_scale
					var wr := Vector3(lr_base.x, yaw + lr_base.y, lr_base.z)
					_emit_euler(bufs[SCHEMA.BATCH_SLASH_RIBBON], cnt, caps, SCHEMA.BATCH_SLASH_RIBBON,
						wp, wr, ws, col, ue, stretch, hdr, cw)
				else:
					var inv_nm1 := 1.0 / float(count - 1)
					for i in count:
						var h1 := _hash32(lseed + i * 37)
						var h2 := _hash32(h1 + 17)
						var h3 := _hash32(h2 + 53)
						var r1_v := _hash01(h1)
						var r2_v := _hash01(h2)
						var r3_v := _hash01(h3)
						var frac := float(i) * inv_nm1 - 0.5
						var sp := maxf(0.25, spread)
						var lp := Vector3(
							lp_base.x + (r1_v - 0.5) * sp * 0.35,
							lp_base.y + frac * sp * 0.45 + (r2_v - 0.5) * sp * 0.15,
							lp_base.z + (r3_v - 0.5) * sp * 0.35
						)
						var sc_mul := 0.84 + 0.32 * r3_v
						var ws := Vector3(ls_base.x * total_scale * sc_mul, ls_base.y * total_scale, ls_base.z * total_scale * sc_mul)
						var wr := Vector3(
							lr_base.x + frac * sp * 0.55,
							yaw + lr_base.y + frac * sp * 1.4 + (r1_v - 0.5) * 0.3,
							lr_base.z + (r2_v - 0.5) * sp * 0.65
						)
						_emit_euler(bufs[SCHEMA.BATCH_SLASH_RIBBON], cnt, caps, SCHEMA.BATCH_SLASH_RIBBON,
							_to_world(ipos, cy, sy, total_scale, lp), wr, ws, col, ue, stretch, hdr, cw)

			elif kind == SCHEMA.KIND_SHELL:
				var env := _alpha_env(u, alpha_in, alpha_out)
				if env <= 1e-4:
					continue
				var lp_base := p0.lerp(p1, ue)
				lp_base.y += origin_y
				var ls_base := s0.lerp(s1, ue)
				var lr_base := r0.lerp(r1, ue)
				var col := Color(col_u.r, col_u.g, col_u.b, col_u.a * env)

				if count <= 1:
					var wp := _to_world(ipos, cy, sy, total_scale, lp_base)
					var ws := ls_base * total_scale
					var wr := Vector3(lr_base.x, yaw + lr_base.y, lr_base.z)
					_emit_euler(bufs[SCHEMA.BATCH_SHELL_ADD], cnt, caps, SCHEMA.BATCH_SHELL_ADD,
						wp, wr, ws, col, u, float(style), hdr, turb)
				else:
					for i in count:
						var h1 := _hash32(lseed + i * 41)
						var h2 := _hash32(h1 + 29)
						var h3 := _hash32(h2 + 61)
						var r1_v := _hash01(h1)
						var r2_v := _hash01(h2)
						var r3_v := _hash01(h3)
						var phi := r1_v * _TWO_PI
						var rad := spread * sqrt(r2_v)
						var lp := Vector3(
							lp_base.x + cos(phi) * rad,
							lp_base.y + (r3_v - 0.5) * spread * 0.6,
							lp_base.z + sin(phi) * rad
						)
						var sc_mul := 0.65 + 0.55 * (float(i + 1) / float(count))
						var ws := ls_base * (total_scale * sc_mul)
						var wr := Vector3(lr_base.x + r2_v * 0.6, yaw + lr_base.y + phi, lr_base.z + r3_v * 0.6)
						_emit_euler(bufs[SCHEMA.BATCH_SHELL_ADD], cnt, caps, SCHEMA.BATCH_SHELL_ADD,
							_to_world(ipos, cy, sy, total_scale, lp), wr, ws, col, u, float(style), hdr, turb)

			elif kind == SCHEMA.KIND_SOLID:
				if count <= 1:
					var env := _alpha_env(u, alpha_in, alpha_out)
					if env <= 1e-4:
						continue
					var lp := p0.lerp(p1, ue)
					lp.y += origin_y
					var ls := s0.lerp(s1, ue)
					var lr := r0.lerp(r1, ue)
					var ws := ls * total_scale
					var wr := Vector3(lr.x, yaw + lr.y, lr.z)
					var col := Color(col_u.r, col_u.g, col_u.b, col_u.a * env)
					_emit_euler(bufs[SCHEMA.BATCH_SHELL_SOLID], cnt, caps, SCHEMA.BATCH_SHELL_SOLID,
						_to_world(ipos, cy, sy, total_scale, lp), wr, ws, col, u, float(style), hdr, dark_core)
				else:
					var base_p := Vector3(p0.x, p0.y + origin_y, p0.z)
					var base_w := _to_world(ipos, cy, sy, total_scale, base_p)
					var use_intel := _intel_enabled
					var use_scene_col := (_collider_count > 0
						and emit_mode != SCHEMA.EMIT_ORBIT
						and emit_mode != SCHEMA.EMIT_IMPLODE)
					var span := p1 - p0
					var span_len := span.length()
					var dir_axis := span / span_len if span_len > 1e-4 else Vector3.UP
					var has_motion := (absf(spd) > 1e-3 or absf(grav) > 1e-3 or absf(swirl) > 1e-3
						or emit_mode == SCHEMA.EMIT_ORBIT or emit_mode == SCHEMA.EMIT_IMPLODE)
					for i in count:
						var h1 := _hash32(lseed + i * 73 + 13)
						var h2 := _hash32(h1 + 31)
						var h3 := _hash32(h2 + 59)
						var h4 := _hash32(h3 + 83)
						var h5 := _hash32(h4 + 101)
						var h6 := _hash32(h5 + 127)
						var r1_v := _hash01(h1)
						var r2_v := _hash01(h2)
						var r3_v := _hash01(h3)
						var r4_v := _hash01(h4)
						var r5_v := _hash01(h5)
						var r6_v := _hash01(h6)

						var sub_life := lerpf(life_min, life_max, r6_v)
						var delay := (1.0 - sub_life) * r5_v * 0.55
						var pu := (u - delay) / sub_life
						if pu <= 0.0 or pu >= 1.0:
							continue

						var penv := _alpha_env(pu, alpha_in, alpha_out)
						if penv <= 1e-4:
							continue

						var pue := _ease(ease_id, pu)
						var age_s := pu * sub_life * layer_dur
						var ev := _eval_emitted_motion(
							kind, style, batch_mode, s0,
							emit_mode, p0, p1, spread, spd, grav, drag, swirl, turb, arc_span,
							i, count, pu, age_s, origin_y, base_p, dir_axis, span_len,
							r1_v, r2_v, r3_v, r4_v
						)
						var lp: Vector3 = ev[0]
						var lv: Vector3 = ev[1]
						var bounce_count: int = ev[2]
						var grounded: bool = ev[3]

						var ls := s0.lerp(s1, pue)
						var s_var := 0.70 + 0.60 * r4_v
						var ws := ls * (total_scale * s_var)
						var pcol := col0.lerp(col1, pue)
						pcol.a *= penv

						var wp := _to_world(ipos, cy, sy, total_scale, lp)
						var wv_def := Vector3.ZERO
						var has_wv := false
						var steered := false
						var deflected := false
						var hdr_eval := hdr
						if use_intel:
							wv_def = _rot_y(lv, cy, sy)
							has_wv = true
							var solid_w := 0.20 if style == SCHEMA.SOLID_ROCK else 0.35
							var intel_res := _apply_particle_intel(
								wp, wv_def, pu, age_s, i, count, r1_v, r2_v, r3_v, r4_v,
								false, solid_w
							)
							if intel_res[2]:
								wp = intel_res[0]
								wv_def = intel_res[1]
								steered = true
								hdr_eval = hdr * float(intel_res[3])
								if wv_def.y > 0.45:
									grounded = false
						if use_scene_col:
							if not has_wv:
								wv_def = _rot_y(lv, cy, sy)
								has_wv = true
							var launch_w := Vector3(wp.x, wp.y + 0.5, wp.z) if emit_mode == SCHEMA.EMIT_BOX_RAIN else base_w
							var col_res := _apply_scene_colliders(launch_w, wp, wv_def, false, r1_v, r2_v, r3_v)
							wp = col_res[0]
							wv_def = col_res[1]
							deflected = col_res[2]
							if deflected:
								bounce_count += 1
								if wv_def.y > 0.35:
									grounded = false

						if grounded:
							var wdir: Vector3
							if deflected or steered:
								var vh2 := wv_def.x * wv_def.x + wv_def.z * wv_def.z
								var ax := 1.0
								var az := 0.0
								if vh2 > 0.0064:
									var inv_vh := 1.0 / sqrt(vh2)
									ax = wv_def.x * inv_vh
									az = wv_def.z * inv_vh
								else:
									var rest_ang := r1_v * _TWO_PI + float(bounce_count) * 1.15
									ax = cos(rest_ang)
									az = sin(rest_ang)
								wdir = Vector3(ax, 0.16 + 0.18 * r3_v, az)
							else:
								var vh2 := lv.x * lv.x + lv.z * lv.z
								var ax := 1.0
								var az := 0.0
								if vh2 > 0.0064:
									var inv_vh := 1.0 / sqrt(vh2)
									ax = lv.x * inv_vh
									az = lv.z * inv_vh
								else:
									var rest_ang := r1_v * _TWO_PI + float(bounce_count) * 1.15
									ax = cos(rest_ang)
									az = sin(rest_ang)
								var rest_dir := Vector3(ax, 0.16 + 0.18 * r3_v, az)
								wdir = _rot_y(rest_dir, cy, sy)
							var spin := lerpf(r0.y, r1.y, pue) * 0.25 + r2_v * _TWO_PI + float(bounce_count) * 1.37
							_emit_aligned_solid(bufs[SCHEMA.BATCH_SHELL_SOLID], cnt, caps,
								wp, wdir, spin, ws, pcol, pu, float(style), hdr_eval, dark_core)
						elif (grav < -0.05 and (style == SCHEMA.SOLID_ROCK or style == SCHEMA.SOLID_SHARD)) or bounce_count > 0:
							var omega_t := (3.2 + 4.8 * r3_v) * (1.0 if r1_v > 0.5 else -1.0)
							var kick_rate := omega_t * (1.0 + 0.35 * float(bounce_count))
							var tumble_ang := r1_v * _TWO_PI + age_s * kick_rate + float(bounce_count) * (1.2 + 1.4 * r2_v)
							var st := sin(tumble_ang)
							var ct := cos(tumble_ang)
							var az_ang := r2_v * _TWO_PI + float(bounce_count) * 1.7
							var sp2 := sin(az_ang)
							var cp2 := cos(az_ang)
							var tumble_dir := Vector3(ct * cp2, st, ct * sp2)
							var wdir := _rot_y(tumble_dir, cy, sy)
							var spin := lerpf(r0.y, r1.y, pue) + r2_v * _TWO_PI + age_s * (2.6 + 3.4 * r4_v) * (1.0 + 0.25 * float(bounce_count))
							_emit_aligned_solid(bufs[SCHEMA.BATCH_SHELL_SOLID], cnt, caps,
								wp, wdir, spin, ws, pcol, pu, float(style), hdr_eval, dark_core)
						elif has_motion and (steered or lv.length() > 0.05):
							var wv := wv_def if (deflected or steered) else _rot_y(lv, cy, sy)
							var spin := lerpf(r0.y, r1.y, pue) + r2_v * _TWO_PI
							_emit_aligned_solid(bufs[SCHEMA.BATCH_SHELL_SOLID], cnt, caps,
								wp, wv, spin, ws, pcol, pu, float(style), hdr_eval, dark_core)
						else:
							var radial := Vector3(lp.x - p0.x, 0.7 + 0.5 * r3_v, lp.z - p0.z)
							var wdir := _rot_y(radial, cy, sy)
							var spin := lerpf(r0.y, r1.y, pue) + r1_v * _TWO_PI
							_emit_aligned_solid(bufs[SCHEMA.BATCH_SHELL_SOLID], cnt, caps,
								wp, wdir, spin, ws, pcol, pu, float(style), hdr_eval, dark_core)

			elif kind == SCHEMA.KIND_BEAM:
				var env := _alpha_env(u, alpha_in, alpha_out)
				if env <= 1e-4:
					continue
				var ls := s0.lerp(s1, ue)
				var lr := r0.lerp(r1, ue)
				var col := Color(col_u.r, col_u.g, col_u.b, col_u.a * env)

				var a_local := Vector3(p0.x, p0.y + origin_y, p0.z)
				var b_local := Vector3(p1.x, p1.y + origin_y, p1.z)
				var diff := b_local - a_local
				if diff.length() < 1e-4:
					diff = Vector3(0.0, 3.0, 0.0)
				if absf(lr.x) > 1e-4 or absf(lr.z) > 1e-4:
					var cxr := cos(lr.x)
					var sxr := sin(lr.x)
					var czr := cos(lr.z)
					var szr := sin(lr.z)
					var x1 := diff.x * czr - diff.y * szr
					var y1 := diff.x * szr + diff.y * czr
					var z1 := diff.z
					diff = Vector3(x1, y1 * cxr - z1 * sxr, y1 * sxr + z1 * cxr)
				b_local = a_local + diff

				if count <= 1:
					var wa := _to_world(ipos, cy, sy, total_scale, a_local)
					var wb := _to_world(ipos, cy, sy, total_scale, b_local)
					_emit_beam_segment(bufs[SCHEMA.BATCH_BEAM_CYL], cnt, caps, SCHEMA.BATCH_BEAM_CYL,
						wa, wb, ls.x * total_scale, ls.z * total_scale, ls.y, lr.y,
						col, u, float(style), hdr, swirl)
				else:
					var axis := diff.normalized() if diff.length_squared() > 1e-10 else Vector3.UP
					var frame := _build_perp_frame(axis)
					var tx: Vector3 = frame[0]
					var tz: Vector3 = frame[1]
					for i in count:
						var h1 := _hash32(lseed + i * 47)
						var h2 := _hash32(h1 + 23)
						var h3 := _hash32(h2 + 67)
						var r1_v := _hash01(h1)
						var r2_v := _hash01(h2)
						var r3_v := _hash01(h3)
						var phi := (float(i) / float(count)) * _TWO_PI + r1_v * 0.4
						var rad := maxf(0.15, spread) * (0.4 + 0.6 * r2_v)
						var ox := cos(phi) * rad
						var oz := sin(phi) * rad
						var off := tx * ox + tz * oz
						var wa := _to_world(ipos, cy, sy, total_scale, a_local + off)
						var wb := _to_world(ipos, cy, sy, total_scale, b_local + off * 1.15)
						var thick := 0.70 + 0.55 * r3_v
						_emit_beam_segment(bufs[SCHEMA.BATCH_BEAM_CYL], cnt, caps, SCHEMA.BATCH_BEAM_CYL,
							wa, wb, ls.x * total_scale * thick, ls.z * total_scale * thick, ls.y, lr.y + phi,
							col, u, float(style), hdr, swirl)

			elif kind == SCHEMA.KIND_DECAL:
				var env := _alpha_env(u, alpha_in, alpha_out)
				if env <= 1e-4:
					continue
				# Ground decals stay anchored to floor (y = pos.y * total_scale), no origin_y lift
				var lp_base := p0.lerp(p1, ue)
				var ls := s0.lerp(s1, ue)
				var lr := r0.lerp(r1, ue)
				var col := Color(col_u.r, col_u.g, col_u.b, col_u.a * env)

				if count <= 1:
					var wp := _to_world(ipos, cy, sy, total_scale, lp_base)
					var ws := ls * total_scale
					var wr := Vector3(lr.x, yaw + lr.y, lr.z)
					_emit_euler(bufs[SCHEMA.BATCH_GROUND_DECAL], cnt, caps, SCHEMA.BATCH_GROUND_DECAL,
						wp, wr, ws, col, u, float(style), hdr, arc_span)
				else:
					for i in count:
						var h1 := _hash32(lseed + i * 59)
						var h2 := _hash32(h1 + 19)
						var h3 := _hash32(h2 + 43)
						var r1_v := _hash01(h1)
						var r2_v := _hash01(h2)
						var r3_v := _hash01(h3)
						var phi := r1_v * _TWO_PI
						var rad := spread * sqrt(r2_v)
						var lp := Vector3(
							lp_base.x + cos(phi) * rad,
							lp_base.y + float(i) * 0.002,
							lp_base.z + sin(phi) * rad
						)
						var sc_mul := 0.72 + 0.56 * r3_v
						var ws := Vector3(ls.x * total_scale * sc_mul, ls.y * total_scale, ls.z * total_scale * sc_mul)
						var wr := Vector3(lr.x, yaw + lr.y + phi, lr.z)
						_emit_euler(bufs[SCHEMA.BATCH_GROUND_DECAL], cnt, caps, SCHEMA.BATCH_GROUND_DECAL,
							_to_world(ipos, cy, sy, total_scale, lp), wr, ws, col, u, float(style), hdr, arc_span)

			elif kind == SCHEMA.KIND_BURST or kind == SCHEMA.KIND_STREAM:
				var target_batch := SCHEMA.BATCH_PARTICLE_ALPHA if batch_mode == SCHEMA.MODE_ALPHA else SCHEMA.BATCH_PARTICLE_ADD
				var is_stream := (kind == SCHEMA.KIND_STREAM)
				var seamless_loop := is_stream and is_loop and t0 <= 0.001 and t1 >= 0.999
				var is_streak := (style == SCHEMA.PARTICLE_STREAK) or (stretch > 1.05)
				var inv_count := 1.0 / float(maxi(1, count))
				var base_p := Vector3(p0.x, p0.y + origin_y, p0.z)
				var base_w := _to_world(ipos, cy, sy, total_scale, base_p)
				var use_intel := _intel_enabled
				var use_scene_col := (_collider_count > 0
					and emit_mode != SCHEMA.EMIT_ORBIT
					and emit_mode != SCHEMA.EMIT_IMPLODE)
				var is_soft := (target_batch == SCHEMA.BATCH_PARTICLE_ALPHA)
				var span := p1 - p0
				var span_len := span.length()
				var dir_axis := span / span_len if span_len > 1e-4 else Vector3.UP

				var cr_vec := Vector3.RIGHT
				var cu_vec := Vector3.UP
				if is_streak:
					var to_cam := cam - base_w
					var clen := to_cam.length()
					if clen > 1e-4:
						var cf := to_cam / clen
						var ref_up := Vector3.UP if absf(cf.y) < 0.96 else Vector3.RIGHT
						var cr_raw := ref_up.cross(cf)
						cr_vec = cr_raw.normalized() if cr_raw.length_squared() > 1e-10 else Vector3.RIGHT
						cu_vec = cf.cross(cr_vec)

				for i in count:
					var h1 := _hash32(lseed + i * 97 + 11)
					var h2 := _hash32(h1 + 37)
					var h3 := _hash32(h2 + 71)
					var h4 := _hash32(h3 + 109)
					var h5 := _hash32(h4 + 149)
					var h6 := _hash32(h5 + 193)
					var r1_v := _hash01(h1)
					var r2_v := _hash01(h2)
					var r3_v := _hash01(h3)
					var r4_v := _hash01(h4)
					var r5_v := _hash01(h5)
					var r6_v := _hash01(h6)

					var sub_life := lerpf(life_min, life_max, r6_v)
					var pu := 0.0
					var age_s := 0.0

					if seamless_loop:
						var phase0 := float(i) * inv_count + r5_v * inv_count * 0.5
						var cycles := maxi(1, int(1.0 / sub_life + 0.5))
						var f := u * float(cycles) + phase0
						pu = f - floor(f)
						age_s = pu * (layer_dur / float(cycles))
					elif is_stream:
						var phase0 := float(i) * inv_count + r5_v * inv_count * 0.5
						var spawn_u := phase0 * maxf(0.05, 1.0 - sub_life * 0.35)
						pu = (u - spawn_u) / sub_life
						if pu <= 0.0 or pu >= 1.0:
							continue
						age_s = pu * sub_life * layer_dur
					else:
						var delay := r5_v * 0.15 * (1.0 - sub_life * 0.5)
						pu = (u - delay) / sub_life
						if pu <= 0.0 or pu >= 1.0:
							continue
						age_s = pu * sub_life * layer_dur

					var penv := _alpha_env(pu, alpha_in, alpha_out)
					if penv <= 1e-4:
						continue

					var pue := _ease(ease_id, pu)
					var ev := _eval_emitted_motion(
						kind, style, batch_mode, s0,
						emit_mode, p0, p1, spread, spd, grav, drag, swirl, turb, arc_span,
						i, count, pu, age_s, origin_y, base_p, dir_axis, span_len,
						r1_v, r2_v, r3_v, r4_v
					)
					var lp: Vector3 = ev[0]
					var lv: Vector3 = ev[1]

					var wp := _to_world(ipos, cy, sy, total_scale, lp)
					var wv := Vector3.ZERO
					var has_wv := false
					var hdr_eval := hdr
					if use_intel:
						wv = _rot_y(lv, cy, sy)
						has_wv = true
						var intel_res := _apply_particle_intel(
							wp, wv, pu, age_s, i, count, r1_v, r2_v, r3_v, r4_v,
							is_soft, 1.0
						)
						if intel_res[2]:
							wp = intel_res[0]
							wv = intel_res[1]
							hdr_eval = hdr * float(intel_res[3])
					if use_scene_col:
						if not has_wv:
							wv = _rot_y(lv, cy, sy)
							has_wv = true
						var launch_w := Vector3(wp.x, wp.y + 0.5, wp.z) if emit_mode == SCHEMA.EMIT_BOX_RAIN else base_w
						var col_res := _apply_scene_colliders(launch_w, wp, wv, is_soft, r1_v, r2_v, r3_v)
						wp = col_res[0]
						wv = col_res[1]

					var ls := s0.lerp(s1, pue)
					var size_jit := 0.72 + 0.56 * r4_v
					var sx := ls.x * total_scale * size_jit
					var sy_p := ls.y * total_scale * size_jit
					var sz := ls.z * total_scale * size_jit

					var cr := 1.0
					var sr := 0.0
					if is_streak:
						if not has_wv:
							wv = _rot_y(lv, cy, sy)
						var vmag := wv.length()
						var stretch_mul := maxf(1.0, stretch * clampf(vmag * 0.32, 0.70, 2.40))
						sy_p *= stretch_mul
						var vr := wv.dot(cr_vec)
						var vu := wv.dot(cu_vec)
						var v2 := vr * vr + vu * vu
						if v2 > 1e-8:
							var inv_v := 1.0 / sqrt(v2)
							cr = vu * inv_v
							sr = -vr * inv_v
						else:
							var a_fb := r2_v * _TWO_PI
							cr = cos(a_fb)
							sr = sin(a_fb)
					else:
						var base_spin := lerpf(r0.z, r1.z, pue)
						var roll := base_spin + r2_v * _TWO_PI + (r3_v - 0.5) * 2.2 * age_s
						cr = cos(roll)
						sr = sin(roll)

					var pcol := col0.lerp(col1, pue)
					pcol.a *= penv
					_pack_raw(bufs[target_batch], cnt, caps, target_batch,
						sx * cr, -sy_p * sr, 0.0, wp.x,
						sx * sr,  sy_p * cr, 0.0, wp.y,
						0.0,      0.0,       sz,  wp.z,
						pcol.r, pcol.g, pcol.b, pcol.a,
						pu, float(style), hdr_eval, stretch)

			elif kind == SCHEMA.KIND_BOLTS:
				var env := _alpha_env(u, alpha_in, alpha_out)
				if env <= 1e-4:
					continue
				var segs := 6 if count < 2 else clampi(count, 2, 64)
				var tick := int(floor(clampf(t_eval * maxf(1.0, spd), 0.0, 2147483000.0))) & 0xFFFFFFFF
				var bseed := _hash32(lseed ^ _mul32(tick, 0x9e3779b9))

				var a_local := Vector3(p0.x, p0.y + origin_y, p0.z)
				var b_local := Vector3(p1.x, p1.y + origin_y, p1.z)
				var span := b_local - a_local
				var span_len := span.length()
				if span_len < 1e-4:
					b_local.y += 3.0
					span = Vector3(0.0, 3.0, 0.0)
					span_len = 3.0
				var axis := span / span_len
				var frame := _build_perp_frame(axis)
				var tx: Vector3 = frame[0]
				var tz: Vector3 = frame[1]

				var amp := maxf(0.08, spread) * maxf(0.25, turb)
				var ls := s0.lerp(s1, ue)
				var base_rad_x := ls.x * total_scale
				var base_rad_z := ls.z * total_scale
				var inv_segs := 1.0 / float(segs)
				var col := Color(col_u.r, col_u.g, col_u.b, col_u.a * env)

				var prev_w := _to_world(ipos, cy, sy, total_scale, a_local)
				var fork_pts: Array[Vector3] = []
				var fork_k0 := int(segs / 3)
				var fork_k1 := int((segs * 2) / 3)

				for k in range(1, segs + 1):
					var frac := float(k) * inv_segs
					var p_local := a_local.lerp(b_local, frac)
					if k < segs:
						var hk1 := _hash32(bseed + k * 61)
						var hk2 := _hash32(hk1 + 37)
						var j1 := (_hash01(hk1) - 0.5) * 2.0
						var j2 := (_hash01(hk2) - 0.5) * 2.0
						var mid := sin(frac * PI)
						var d1 := j1 * amp * mid
						var d2 := j2 * amp * mid
						p_local += tx * d1 + tz * d2
					var curr_w := _to_world(ipos, cy, sy, total_scale, p_local)
					var mid_w := 0.85 + 0.30 * sin(frac * PI)
					_emit_beam_segment(bufs[SCHEMA.BATCH_BEAM_CYL], cnt, caps, SCHEMA.BATCH_BEAM_CYL,
						prev_w, curr_w, base_rad_x * mid_w, base_rad_z * mid_w, 1.04, 0.0,
						col, u, float(SCHEMA.BEAM_LIGHTNING), hdr, swirl)
					if segs >= 4 and arc_span > 0.1 and fork_pts.size() < 2 and (k == fork_k0 or k == fork_k1):
						fork_pts.append(p_local)
					prev_w = curr_w

				for fk in fork_pts.size():
					var hf := _hash32(bseed + (fk + 1) * 211)
					var ang := _hash01(hf) * _TWO_PI
					var flen := span_len * (0.20 + 0.14 * _hash01(_hash32(hf + 19)))
					var ca := cos(ang)
					var sa := sin(ang)
					var fdir := axis * 0.65 + (tx * ca + tz * sa) * 0.76
					var fp0: Vector3 = fork_pts[fk]
					var fj1 := (_hash01(_hash32(hf + 41)) - 0.5) * amp * 0.6
					var fj2 := (_hash01(_hash32(hf + 53)) - 0.5) * amp * 0.6
					var fp1 := fp0 + fdir * (flen * 0.55) + tx * fj1 + tz * fj2
					var fp2 := fp0 + fdir * flen
					var w0 := _to_world(ipos, cy, sy, total_scale, fp0)
					var w1 := _to_world(ipos, cy, sy, total_scale, fp1)
					var w2 := _to_world(ipos, cy, sy, total_scale, fp2)
					var fcol1 := Color(col.r, col.g, col.b, col.a * 0.85)
					var fcol2 := Color(col.r, col.g, col.b, col.a * 0.65)
					_emit_beam_segment(bufs[SCHEMA.BATCH_BEAM_CYL], cnt, caps, SCHEMA.BATCH_BEAM_CYL,
						w0, w1, base_rad_x * 0.58, base_rad_z * 0.58, 1.03, 0.0,
						fcol1, u, float(SCHEMA.BEAM_LIGHTNING), hdr * 0.85, swirl)
					_emit_beam_segment(bufs[SCHEMA.BATCH_BEAM_CYL], cnt, caps, SCHEMA.BATCH_BEAM_CYL,
						w1, w2, base_rad_x * 0.38, base_rad_z * 0.38, 1.03, 0.0,
						fcol2, u, float(SCHEMA.BEAM_LIGHTNING), hdr * 0.75, swirl)

			elif kind == SCHEMA.KIND_LIGHT:
				var env := _alpha_env(u, alpha_in, alpha_out)
				if env <= 1e-4:
					continue
				var lp := p0.lerp(p1, ue)
				lp.y += origin_y
				var wp := _to_world(ipos, cy, sy, total_scale, lp)
				var flicker := maxf(0.2, 1.0 + turb * 0.25 * sin(t_eval * 27.0 + float(fx_seed & 255)))
				var energy := hdr * env * flicker
				if energy <= 1e-4:
					continue
				var rng := light_range * total_scale * (0.75 + 0.25 * ue)

				if light_count < SCHEMA.MAX_LIGHTS:
					_l_wx[light_count] = wp.x
					_l_wy[light_count] = wp.y
					_l_wz[light_count] = wp.z
					_l_r[light_count] = col_u.r
					_l_g[light_count] = col_u.g
					_l_b[light_count] = col_u.b
					_l_e[light_count] = energy
					_l_rng[light_count] = rng
					light_count += 1
				else:
					var min_i := 0
					var min_e := _l_e[0]
					for k in range(1, SCHEMA.MAX_LIGHTS):
						if _l_e[k] < min_e:
							min_e = _l_e[k]
							min_i = k
					if energy > min_e:
						_l_wx[min_i] = wp.x
						_l_wy[min_i] = wp.y
						_l_wz[min_i] = wp.z
						_l_r[min_i] = col_u.r
						_l_g[min_i] = col_u.g
						_l_b[min_i] = col_u.b
						_l_e[min_i] = energy
						_l_rng[min_i] = rng

				# Emit soft ground glow pool into Batch 6 so every active effect visibly lights the stone floor
				var glow_rad := clampf(light_range * 0.58, 1.2, 6.5) * total_scale * (0.72 + 0.28 * ue)
				var glow_hdr := minf(hdr * 0.62, 3.0)
				_pack_raw(bufs[SCHEMA.BATCH_GROUND_DECAL], cnt, caps, SCHEMA.BATCH_GROUND_DECAL,
					glow_rad, 0.0, 0.0, wp.x,
					0.0,      1.0, 0.0, ipos.y + 0.025,
					0.0,      0.0, glow_rad, wp.z,
					col_u.r, col_u.g, col_u.b, clampf(col_u.a * env * 0.55, 0.0, 1.0),
					u, float(SCHEMA.DECAL_GLOW), glow_hdr, 1.0)

	for eh in expired:
		_instances.erase(eh)

	# Write top-8 lights + max shake into lights buffer
	var max_l_slots := mini(light_count, int(lights.size() / SCHEMA.LIGHT_STRIDE))
	for k in max_l_slots:
		var o := k * SCHEMA.LIGHT_STRIDE
		lights[o + 0] = _l_wx[k]
		lights[o + 1] = _l_wy[k]
		lights[o + 2] = _l_wz[k]
		lights[o + 3] = _l_r[k]
		lights[o + 4] = _l_g[k]
		lights[o + 5] = _l_b[k]
		lights[o + 6] = _l_e[k]
		lights[o + 7] = _l_rng[k]
	for k in range(max_l_slots, mini(SCHEMA.MAX_LIGHTS, int(lights.size() / SCHEMA.LIGHT_STRIDE))):
		var o := k * SCHEMA.LIGHT_STRIDE
		lights[o + 6] = 0.0
	if lights.size() >= 65:
		lights[64] = max_shake

	var total := 0
	for bi in SCHEMA.BATCH_COUNT:
		if bi < counts.size():
			counts[bi] = cnt[bi]
		total += cnt[bi]
	if counts.size() >= 8:
		counts[7] = max_l_slots
	return total

static func _pack_raw(
	buf: PackedFloat32Array,
	cnt: PackedInt32Array,
	caps: PackedInt32Array,
	bi: int,
	xx: float, yx: float, zx: float, ox: float,
	xy: float, yy: float, zy: float, oy: float,
	xz: float, yz: float, zz: float, oz: float,
	r: float, g: float, b: float, a: float,
	cx: float, cy: float, cz: float, cw: float
) -> void:
	if is_nan(a) or is_inf(a) or a <= 1e-4:
		return
	if not (_is_fin(ox) and _is_fin(oy) and _is_fin(oz)):
		return
	var idx := cnt[bi]
	if idx >= caps[bi]:
		return
	cnt[bi] = idx + 1
	var o := idx * SCHEMA.INSTANCE_STRIDE
	buf[o + 0] = xx;  buf[o + 1] = yx;  buf[o + 2] = zx;  buf[o + 3] = ox
	buf[o + 4] = xy;  buf[o + 5] = yy;  buf[o + 6] = zy;  buf[o + 7] = oy
	buf[o + 8] = xz;  buf[o + 9] = yz;  buf[o + 10] = zz; buf[o + 11] = oz
	buf[o + 12] = r;  buf[o + 13] = g;  buf[o + 14] = b;  buf[o + 15] = a
	buf[o + 16] = cx; buf[o + 17] = cy; buf[o + 18] = cz; buf[o + 19] = cw

static func _emit_euler(
	buf: PackedFloat32Array,
	cnt: PackedInt32Array,
	caps: PackedInt32Array,
	bi: int,
	wp: Vector3,
	rot_yxz: Vector3,
	scale_xyz: Vector3,
	col: Color,
	cx: float, cy: float, cz: float, cw: float
) -> void:
	var cyr := cos(rot_yxz.y)
	var syr := sin(rot_yxz.y)
	var cxr := cos(rot_yxz.x)
	var sxr := sin(rot_yxz.x)
	var czr := cos(rot_yxz.z)
	var szr := sin(rot_yxz.z)

	var xx := (cyr * czr + syr * sxr * szr) * scale_xyz.x
	var xy := (cxr * szr) * scale_xyz.x
	var xz := (-syr * czr + cyr * sxr * szr) * scale_xyz.x

	var yx := (-cyr * szr + syr * sxr * czr) * scale_xyz.y
	var yy := (cxr * czr) * scale_xyz.y
	var yz := (syr * szr + cyr * sxr * czr) * scale_xyz.y

	var zx := (syr * cxr) * scale_xyz.z
	var zy := (-sxr) * scale_xyz.z
	var zz := (cyr * cxr) * scale_xyz.z

	_pack_raw(buf, cnt, caps, bi,
		xx, yx, zx, wp.x,
		xy, yy, zy, wp.y,
		xz, yz, zz, wp.z,
		col.r, col.g, col.b, col.a,
		cx, cy, cz, cw)

static func _emit_beam_segment(
	buf: PackedFloat32Array,
	cnt: PackedInt32Array,
	caps: PackedInt32Array,
	bi: int,
	a_pt: Vector3,
	b_pt: Vector3,
	rad_x: float,
	rad_z: float,
	len_scale: float,
	roll_y: float,
	col: Color,
	cx: float, cy: float, cz: float, cw: float
) -> void:
	var d := b_pt - a_pt
	var seg_len := d.length()
	if seg_len < 1e-5:
		return
	var uy := d / seg_len
	var frame := _build_perp_frame(uy)
	var ux: Vector3 = frame[0]
	var uz: Vector3 = frame[1]
	if absf(roll_y) > 1e-4:
		var cr := cos(roll_y)
		var sr := sin(roll_y)
		var nux := ux * cr + uz * sr
		var nuz := -ux * sr + uz * cr
		ux = nux
		uz = nuz
	var slen := seg_len * len_scale
	_pack_raw(buf, cnt, caps, bi,
		ux.x * rad_x, uy.x * slen, uz.x * rad_z, a_pt.x,
		ux.y * rad_x, uy.y * slen, uz.y * rad_z, a_pt.y,
		ux.z * rad_x, uy.z * slen, uz.z * rad_z, a_pt.z,
		col.r, col.g, col.b, col.a,
		cx, cy, cz, cw)

static func _emit_aligned_solid(
	buf: PackedFloat32Array,
	cnt: PackedInt32Array,
	caps: PackedInt32Array,
	wp: Vector3,
	dir_y: Vector3,
	roll_y: float,
	scale_xyz: Vector3,
	col: Color,
	cx: float, cy: float, cz: float, cw: float
) -> void:
	var uy := dir_y.normalized() if dir_y.length_squared() > 1e-10 else Vector3.UP
	var frame := _build_perp_frame(uy)
	var ux: Vector3 = frame[0]
	var uz: Vector3 = frame[1]
	if absf(roll_y) > 1e-4:
		var cr := cos(roll_y)
		var sr := sin(roll_y)
		var nux := ux * cr + uz * sr
		var nuz := -ux * sr + uz * cr
		ux = nux
		uz = nuz
	_pack_raw(buf, cnt, caps, SCHEMA.BATCH_SHELL_SOLID,
		ux.x * scale_xyz.x, uy.x * scale_xyz.y, uz.x * scale_xyz.z, wp.x,
		ux.y * scale_xyz.x, uy.y * scale_xyz.y, uz.y * scale_xyz.z, wp.y,
		ux.z * scale_xyz.x, uy.z * scale_xyz.y, uz.z * scale_xyz.z, wp.z,
		col.r, col.g, col.b, col.a,
		cx, cy, cz, cw)

static func _build_perp_frame(uy: Vector3) -> Array:
	var ref := Vector3.UP if absf(uy.y) < 0.92 else Vector3.RIGHT
	var tx_raw := ref.cross(uy)
	var tx := tx_raw.normalized() if tx_raw.length_squared() > 1e-10 else Vector3.RIGHT
	var tz := tx.cross(uy)
	return [tx, tz]

static func _pal_color(bc: PackedFloat32Array, ovr: PackedFloat32Array, use_ovr: bool, idx: int) -> Color:
	var ci := clampi(idx, 0, 3)
	if use_ovr:
		var po := ci * 4
		return Color(ovr[po], ovr[po + 1], ovr[po + 2], ovr[po + 3])
	var po := SCHEMA.HEADER_FLOATS + ci * 4
	return Color(bc[po], bc[po + 1], bc[po + 2], bc[po + 3])

static func _to_world(ipos: Vector3, cy: float, sy: float, scl: float, local: Vector3) -> Vector3:
	return Vector3(
		ipos.x + (local.x * cy + local.z * sy) * scl,
		ipos.y + local.y * scl,
		ipos.z + (-local.x * sy + local.z * cy) * scl
	)

static func _rot_y(v: Vector3, cy: float, sy: float) -> Vector3:
	return Vector3(v.x * cy + v.z * sy, v.y, -v.x * sy + v.z * cy)

static func _ease(mode: int, u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	if mode == SCHEMA.EASE_OUT_QUAD:
		var inv := 1.0 - t
		return 1.0 - inv * inv
	elif mode == SCHEMA.EASE_OUT_CUBIC:
		var inv := 1.0 - t
		return 1.0 - inv * inv * inv
	elif mode == SCHEMA.EASE_IN_QUAD:
		return t * t
	elif mode == SCHEMA.EASE_IN_OUT:
		return t * t * (3.0 - 2.0 * t)
	elif mode == SCHEMA.EASE_PULSE:
		return sin(t * PI)
	elif mode == SCHEMA.EASE_POP:
		var m := t - 1.0
		var v := 1.0 + 2.70158 * m * m * m + 1.70158 * m * m
		return 0.0 if v < 0.0 else v
	return t

static func _alpha_env(u: float, a_in: float, a_out: float) -> float:
	if u <= 0.0 or u >= 1.0:
		return 0.0
	var fi := clampf(u / a_in, 0.0, 1.0) if a_in > 1e-4 else 1.0
	var fo := clampf((1.0 - u) / a_out, 0.0, 1.0) if a_out > 1e-4 else 1.0
	fi = fi * fi * (3.0 - 2.0 * fi)
	fo = fo * fo * (3.0 - 2.0 * fo)
	return fi * fo

static func _mul32(a: int, b: int) -> int:
	var ua := a & 0xFFFFFFFF
	var ub := b & 0xFFFFFFFF
	var lo := (ua & 0xFFFF) * ub
	var hi := (((ua >> 16) * ub) & 0xFFFF) << 16
	return (lo + hi) & 0xFFFFFFFF

static func _hash32(x: int) -> int:
	var u := x & 0xFFFFFFFF
	u = (u ^ (u >> 16)) & 0xFFFFFFFF
	u = _mul32(u, 0x7feb352d)
	u = (u ^ (u >> 15)) & 0xFFFFFFFF
	u = _mul32(u, 0x846ca68b)
	u = (u ^ (u >> 16)) & 0xFFFFFFFF
	return u

static func _hash01(h: int) -> float:
	return float(h & 0x00FFFFFF) / 16777216.0

static func _is_fin(v: float) -> bool:
	return not is_nan(v) and not is_inf(v)

static func _ballistic_coeff(dt: float, d: float) -> Vector3:
	if dt <= 0.0:
		return Vector3(0.0, 0.0, 1.0)
	if d > 1e-4:
		var x := d * dt
		if x < 0.15:
			var dint := dt * (1.0 - x * (0.5 - x * (1.0 / 6.0 - x * (1.0 / 24.0 - x * (1.0 / 120.0)))))
			var grav_disp := 0.5 * dt * dt * (1.0 - x * (1.0 / 3.0 - x * (1.0 / 12.0 - x * (1.0 / 60.0 - x * (1.0 / 360.0)))))
			var e := 1.0 - x * (1.0 - x * (0.5 - x * (1.0 / 6.0 - x * (1.0 / 24.0 - x * (1.0 / 120.0)))))
			return Vector3(dint, grav_disp, e)
		var inv_d := 1.0 / d
		var e := 0.0 if x >= 16.0 else exp(-x)
		var dint := (1.0 - e) * inv_d
		return Vector3(dint, (dt - dint) * inv_d, e)
	return Vector3(dt, 0.5 * dt * dt, 1.0)

static func _eval_y_drag(h: float, vy: float, g: float, d: float, t: float) -> Vector2:
	var c := _ballistic_coeff(t, d)
	return Vector2(h + vy * c.x + g * c.y, vy * c.z + g * c.x)

static func _solve_floor_hit_time(h: float, vy: float, g: float, d: float, t_hi: float, y_hi_hint: float) -> float:
	if t_hi <= 0.0:
		return 0.0
	if h <= 1e-5 and (vy <= -1e-4 or (vy <= 1e-4 and g < -1e-5)):
		return 0.0
	if h < 0.0:
		h = 0.0

	if d <= 1e-4:
		if absf(g) < 1e-5:
			return clampf(-h / vy, 0.0, t_hi) if vy < -1e-5 else 0.0
		var disc := vy * vy - 2.0 * g * h
		if disc < 0.0:
			return t_hi
		var sq := sqrt(disc)
		var t_hit := 0.0
		if vy >= 0.0 and g < 0.0:
			t_hit = (vy + sq) / (-g)
		else:
			var denom := -vy + sq
			t_hit = (2.0 * h) / denom if denom > 1e-6 else 0.0
		return clampf(_sanf(t_hit, 0.0), 0.0, t_hi)

	var lo := 0.0
	var hi := t_hi
	var y_lo := h
	var y_hi := y_hi_hint
	if vy > 0.0 and g < -1e-5:
		var arg := 1.0 + (d * vy) / (-g)
		if _is_fin(arg) and arg > 1.0:
			var t_peak := log(arg) / d
			if _is_fin(t_peak) and t_peak > 0.0 and t_peak < hi:
				lo = t_peak
				y_lo = _eval_y_drag(h, vy, g, d, lo).x

	if y_lo <= 0.0:
		return lo
	if y_hi >= 0.0:
		return hi

	var span_y := y_lo - y_hi
	var t := lo + (hi - lo) * (y_lo / span_y) if span_y > 1e-6 else 0.5 * (lo + hi)
	t = clampf(_sanf(t, 0.5 * (lo + hi)), lo, hi)

	for _iter in 2:
		var yvt := _eval_y_drag(h, vy, g, d, t)
		var yt := yvt.x
		var vyt := yvt.y
		if absf(yt) < 1e-4:
			break
		if yt > 0.0:
			lo = t
		else:
			hi = t
		var t_next := (t - yt / vyt) if (_is_fin(vyt) and vyt < -1e-5) else (0.5 * (lo + hi))
		if not (_is_fin(t_next) and t_next > lo and t_next < hi):
			t_next = 0.5 * (lo + hi)
		t = t_next

	return clampf(_sanf(t, 0.0), 0.0, t_hi)

static func _eval_curl_noise_3d(p: Vector3, t: float) -> Vector3:
	var a1 :=  1.35 * p.x + 0.85 * p.y - 0.65 * p.z + t * 2.1
	var b1 := -0.75 * p.x + 1.40 * p.y + 0.90 * p.z + t * 1.7 + 2.0943951
	var c1 :=  0.95 * p.x - 0.70 * p.y + 1.30 * p.z + t * 2.5 + 4.1887902

	var sa1 := sin(a1)
	var ca1 := cos(a1)
	var sb1 := sin(b1)
	var cb1 := cos(b1)
	var sc1 := sin(c1)
	var cc1 := cos(c1)

	var da_s := 0.70 * ca1 + 0.36 * (2.0 * ca1 * ca1 - 1.0)
	var da_c := (-0.50 + 0.56 * ca1) * sa1
	var db_s := 0.70 * cb1 + 0.36 * (2.0 * cb1 * cb1 - 1.0)
	var db_c := (-0.50 + 0.56 * cb1) * sb1
	var dc_s := 0.70 * cc1 + 0.36 * (2.0 * cc1 * cc1 - 1.0)
	var dc_c := (-0.50 + 0.56 * cc1) * sc1

	var vx := (0.85 * da_s + 1.40 * db_c) - (1.30 * dc_s - 0.65 * da_c)
	var vy := (0.90 * db_s + 1.30 * dc_c) - (1.35 * da_s - 0.75 * db_c)
	var vz := (0.95 * dc_s + 1.35 * da_c) - (1.40 * db_s - 0.70 * dc_c)
	return Vector3(vx, vy, vz)

static func _eval_emitted_motion(
	kind: int,
	style: int,
	batch_mode: int,
	s0: Vector3,
	emit_mode: int,
	p0: Vector3,
	p1: Vector3,
	spread: float,
	speed: float,
	grav: float,
	drag: float,
	swirl: float,
	turb: float,
	arc_span: float,
	i: int,
	count: int,
	pu: float,
	age_s: float,
	origin_y: float,
	base_p: Vector3,
	dir_axis: Vector3,
	span_len: float,
	r1: float,
	r2: float,
	r3: float,
	r4: float
) -> Array:
	if not _is_fin(age_s) or age_s < 0.0:
		age_s = 0.0

	var spd := speed * (0.65 + 0.70 * r4)

	if emit_mode == SCHEMA.EMIT_ORBIT:
		var rad := maxf(0.25, spread) * (0.70 + 0.55 * r2)
		var omega := swirl if absf(swirl) > 1e-3 else maxf(1.5, spd)
		var ang := r1 * _TWO_PI + age_s * omega
		var incl := (r3 - 0.5) * 0.75
		var sa := sin(ang)
		var ca := cos(ang)
		var ang_y := ang + r4 * _TWO_PI
		var sy_v := sin(ang_y)
		var cy_v := cos(ang_y)
		var y_off := sy_v * rad * incl + (r3 - 0.5) * maxf(0.2, span_len) * 0.5
		return [
			Vector3(base_p.x + ca * rad, base_p.y + y_off, base_p.z + sa * rad),
			Vector3(-sa * rad * omega, cy_v * rad * incl * omega, ca * rad * omega),
			0,
			false,
		]

	if emit_mode == SCHEMA.EMIT_IMPLODE:
		var z_sph := r1 * 2.0 - 1.0
		var phi_sph := r2 * _TWO_PI
		var r_xy := sqrt(maxf(0.0, 1.0 - z_sph * z_sph))
		var u_dir := Vector3(r_xy * cos(phi_sph), z_sph, r_xy * sin(phi_sph))
		var rad := maxf(0.4, spread) * (0.65 + 0.65 * r3)
		var rem := 1.0 - pu * pu
		var ang_swirl := swirl * pu * 2.0
		var ss := sin(ang_swirl)
		var cs := cos(ang_swirl)
		var rd := Vector3(u_dir.x * cs - u_dir.z * ss, u_dir.y, u_dir.x * ss + u_dir.z * cs)
		return [
			base_p + rd * (rad * rem),
			rd * (-rad * (0.6 + 2.0 * pu)),
			0,
			false,
		]

	var p_init := base_p
	var v_init := Vector3.ZERO
	var rain_y_lo := 0.05
	var rain_y_span := 0.5

	if emit_mode == SCHEMA.EMIT_CONE:
		var cone_ang := maxf(0.12, arc_span * 1.15)
		var frame := _build_perp_frame(dir_axis)
		var tx: Vector3 = frame[0]
		var tz: Vector3 = frame[1]
		var theta := cone_ang * sqrt(r1)
		var phi := r2 * _TWO_PI
		var st := sin(theta)
		var ct := cos(theta)
		var sp := sin(phi)
		var cp := cos(phi)
		var cdir := dir_axis * ct + (tx * cp + tz * sp) * st
		p_init = base_p + cdir * (spread * r3 * 0.35)
		v_init = cdir * spd
	elif emit_mode == SCHEMA.EMIT_RING:
		var span_ang := maxf(0.1, arc_span) * _TWO_PI
		var phi := ((float(i) + r1 * 0.45) / float(maxi(1, count))) * span_ang
		var rad := maxf(0.15, spread) * (0.82 + 0.34 * r3)
		var sp := sin(phi)
		var cp := cos(phi)
		p_init = Vector3(base_p.x + cp * rad, base_p.y + (r2 - 0.5) * spread * 0.14, base_p.z + sp * rad)
		v_init = Vector3(cp * spd, (r3 - 0.25) * spd * 0.35, sp * spd)
	elif emit_mode == SCHEMA.EMIT_CYLINDER:
		var rad := maxf(0.1, spread) * sqrt(r1)
		var phi := r2 * _TWO_PI
		var sp := sin(phi)
		var cp := cos(phi)
		var h := r3 * maxf(0.2, span_len)
		p_init = Vector3(base_p.x + cp * rad, base_p.y + h, base_p.z + sp * rad)
		v_init = dir_axis * spd + Vector3(cp * spd * 0.22, 0.0, sp * spd * 0.22)
	elif emit_mode == SCHEMA.EMIT_HELIX:
		var phi := float(i) * 2.3999632 + r1 * 0.5
		var rad := maxf(0.15, spread) * (0.72 + 0.50 * r2)
		var sp := sin(phi)
		var cp := cos(phi)
		p_init = Vector3(base_p.x + cp * rad, base_p.y + r3 * maxf(0.2, span_len) * 0.35, base_p.z + sp * rad)
		v_init = Vector3(-sp * spd * 0.35, spd, cp * spd * 0.35)
	elif emit_mode == SCHEMA.EMIT_BOX_RAIN:
		var hx := maxf(0.5, spread)
		rain_y_lo = maxf(0.05, minf(p0.y, p1.y) + origin_y)
		var rain_y_hi := maxf(rain_y_lo + 0.5, maxf(p0.y, p1.y) + origin_y)
		rain_y_span = rain_y_hi - rain_y_lo
		p_init = Vector3(
			base_p.x + (r1 - 0.5) * 2.0 * hx,
			rain_y_lo + r2 * rain_y_span,
			base_p.z + (r3 - 0.5) * 2.0 * hx
		)
		v_init = dir_axis * spd
	elif emit_mode == SCHEMA.EMIT_LINE:
		var z_sph := r1 * 2.0 - 1.0
		var phi_sph := r2 * _TWO_PI
		var r_xy := sqrt(maxf(0.0, 1.0 - z_sph * z_sph))
		var u_dir := Vector3(r_xy * cos(phi_sph), z_sph, r_xy * sin(phi_sph))
		var frame := _build_perp_frame(dir_axis)
		var tx: Vector3 = frame[0]
		var tz: Vector3 = frame[1]
		var base_line := p0.lerp(p1, r1)
		base_line.y += origin_y
		var jx := (r2 - 0.5) * spread * 0.5
		var jz := (r3 - 0.5) * spread * 0.5
		p_init = base_line + tx * jx + tz * jz
		v_init = dir_axis * (spd * 0.45) + u_dir * (spd * 0.55)
	else:
		# EMIT_SPHERE (0)
		var z_sph := r1 * 2.0 - 1.0
		var phi_sph := r2 * _TWO_PI
		var r_xy := sqrt(maxf(0.0, 1.0 - z_sph * z_sph))
		var u_dir := Vector3(r_xy * cos(phi_sph), z_sph, r_xy * sin(phi_sph))
		var r_rad := spread * sqrt(r3)
		p_init = base_p + u_dir * r_rad
		v_init = u_dir * spd

	# Physical material properties for ground plane collision
	var floor_y := 0.03
	var restitution := 0.58
	var friction := 0.24
	var yaw_scatter := 0.18
	var is_fluid := false

	if kind == SCHEMA.KIND_SOLID:
		var s_var := 0.70 + 0.60 * r4
		var min_xz := minf(absf(s0.x), absf(s0.z))
		floor_y = clampf(maxf(0.08, 0.22 * min_xz * s_var), 0.08, 0.24)
		restitution = 0.42
		friction = 0.50
		yaw_scatter = 0.14
	elif style == SCHEMA.PARTICLE_BLOOD or style == SCHEMA.PARTICLE_FROST:
		floor_y = 0.03
		restitution = 0.22
		friction = 0.62
		yaw_scatter = 0.08
	elif style == SCHEMA.PARTICLE_SMOKE or style == SCHEMA.PARTICLE_ASH or batch_mode == SCHEMA.MODE_ALPHA:
		floor_y = 0.06
		is_fluid = true

	var bc_init := _ballistic_coeff(age_s, drag)
	var lp := Vector3(p_init.x + v_init.x * bc_init.x, p_init.y + v_init.y * bc_init.x + grav * bc_init.y, p_init.z + v_init.z * bc_init.x)
	var cv := Vector3(v_init.x * bc_init.z, v_init.y * bc_init.z + grav * bc_init.x, v_init.z * bc_init.z)
	var out_bounce_count := 0
	var out_grounded := false

	var floor_active := false
	if emit_mode != SCHEMA.EMIT_BOX_RAIN and (grav < -0.05 or lp.y < floor_y):
		floor_active = true
		var dip_check := (grav > 1e-5 and v_init.y < -1e-4)
		var needs_floor_solve := (p_init.y < floor_y) or (lp.y < floor_y) or dip_check

		if needs_floor_solve:
			var p_cur := p_init
			var v_cur := v_init
			var lifted_init := false
			if p_cur.y < floor_y:
				p_cur.y = floor_y
				lifted_init = true

			if is_fluid:
				var p_end := lp
				var v_end := cv
				if lifted_init:
					p_end = Vector3(p_cur.x + v_cur.x * bc_init.x, p_cur.y + v_cur.y * bc_init.x + grav * bc_init.y, p_cur.z + v_cur.z * bc_init.x)
					v_end = Vector3(v_cur.x * bc_init.z, v_cur.y * bc_init.z + grav * bc_init.x, v_cur.z * bc_init.z)
				var will_hit := (p_end.y < floor_y) or (p_cur.y <= floor_y + 1e-5 and v_cur.y < -0.02)
				var search_hi := age_s
				var y_hi_hint := p_end.y - floor_y
				if not will_hit and dip_check:
					var t_min := (log(1.0 + (drag * (-v_cur.y)) / grav) / drag) if drag > 1e-4 else (-v_cur.y / grav)
					if _is_fin(t_min) and t_min > 0.0 and t_min < age_s:
						var bcm := _ballistic_coeff(t_min, drag)
						var pm_y := p_cur.y + v_cur.y * bcm.x + grav * bcm.y
						if pm_y < floor_y:
							will_hit = true
							search_hi = t_min
							y_hi_hint = pm_y - floor_y

				if will_hit:
					var t_hit := _solve_floor_hit_time(p_cur.y - floor_y, v_cur.y, grav, drag, search_hi, y_hi_hint)
					if t_hit > 0.0:
						var bch := _ballistic_coeff(t_hit, drag)
						p_cur = Vector3(p_cur.x + v_cur.x * bch.x, p_cur.y + v_cur.y * bch.x + grav * bch.y, p_cur.z + v_cur.z * bch.x)
						v_cur = Vector3(v_cur.x * bch.z, v_cur.y * bch.z + grav * bch.x, v_cur.z * bch.z)
					p_cur.y = floor_y
					var t_jet := maxf(0.0, age_s - t_hit)
					var v_down := maxf(0.0, -v_cur.y)

					var dx := p_cur.x - base_p.x
					var dz := p_cur.z - base_p.z
					var r2_xz := dx * dx + dz * dz
					var rx := 1.0
					var rz := 0.0
					if r2_xz > 1e-6:
						var inv_r := 1.0 / sqrt(r2_xz)
						rx = dx * inv_r
						rz = dz * inv_r
					else:
						rx = cos(r2 * _TWO_PI)
						rz = sin(r2 * _TWO_PI)

					var jet_boost := v_down * (0.68 + 0.24 * r3)
					var vx0 := v_cur.x * 0.78 + rx * jet_boost
					var vz0 := v_cur.z * 0.78 + rz * jet_boost

					var d_jet := maxf(drag, 1.35) + 0.65
					var ej := 0.0 if (d_jet * t_jet) >= 16.0 else exp(-d_jet * t_jet)
					var dint_j := (1.0 - ej) / d_jet

					p_cur.x += vx0 * dint_j
					p_cur.z += vz0 * dint_j
					v_cur.x = vx0 * ej
					v_cur.z = vz0 * ej

					var rollup_amp := minf(0.85, 0.14 + v_down * 0.12) * (0.65 + 0.70 * r4)
					var eroll := 0.0 if (t_jet * 2.2) >= 16.0 else exp(-t_jet * 2.2)
					var u_roll := 1.0 - eroll
					var kh_mod := 0.80 + 0.20 * sin(t_jet * 3.8 + r1 * _TWO_PI)
					p_cur.y = floor_y + rollup_amp * u_roll * kh_mod
					v_cur.y = rollup_amp * 2.2 * eroll * 0.80

					out_bounce_count = 1
					out_grounded = true
					lp = p_cur
					cv = v_cur
				else:
					lp = p_end
					cv = v_end
			else:
				var rem := age_s
				var bcount := 0
				var is_grounded := false

				for b in 4:
					if rem <= 1e-5:
						break
					var p_end: Vector3
					var v_end: Vector3
					if b == 0 and not lifted_init:
						p_end = lp
						v_end = cv
					else:
						var bce := _ballistic_coeff(rem, drag)
						p_end = Vector3(p_cur.x + v_cur.x * bce.x, p_cur.y + v_cur.y * bce.x + grav * bce.y, p_cur.z + v_cur.z * bce.x)
						v_end = Vector3(v_cur.x * bce.z, v_cur.y * bce.z + grav * bce.x, v_cur.z * bce.z)

					var will_hit := (p_end.y < floor_y) or (p_cur.y <= floor_y + 1e-5 and v_cur.y < -0.02)
					var search_hi := rem
					var y_hi_hint := p_end.y - floor_y
					if not will_hit and grav > 1e-5 and v_cur.y < -1e-4:
						var t_min := (log(1.0 + (drag * (-v_cur.y)) / grav) / drag) if drag > 1e-4 else (-v_cur.y / grav)
						if _is_fin(t_min) and t_min > 0.0 and t_min < rem:
							var bcm := _ballistic_coeff(t_min, drag)
							var pm_y := p_cur.y + v_cur.y * bcm.x + grav * bcm.y
							if pm_y < floor_y:
								will_hit = true
								search_hi = t_min
								y_hi_hint = pm_y - floor_y

					if not will_hit:
						p_cur = p_end
						v_cur = v_end
						rem = 0.0
						break

					var t_hit := _solve_floor_hit_time(p_cur.y - floor_y, v_cur.y, grav, drag, search_hi, y_hi_hint)
					if t_hit > 0.0:
						var bch := _ballistic_coeff(t_hit, drag)
						p_cur = Vector3(p_cur.x + v_cur.x * bch.x, p_cur.y + v_cur.y * bch.x + grav * bch.y, p_cur.z + v_cur.z * bch.x)
						v_cur = Vector3(v_cur.x * bch.z, v_cur.y * bch.z + grav * bch.x, v_cur.z * bch.z)
					p_cur.y = floor_y
					rem = maxf(0.0, rem - t_hit)
					bcount += 1

					var impact_vy := maxf(0.0, -v_cur.y)
					var new_vy := impact_vy * restitution
					var tang_keep := 1.0 - friction
					v_cur.x *= tang_keep
					v_cur.z *= tang_keep

					if yaw_scatter > 1e-4:
						var jb := ((r2 - 0.5) if (b & 1) == 0 else (r3 - 0.5)) * 2.0
						var ang_def := jb * yaw_scatter
						var sd := sin(ang_def)
						var cd := cos(ang_def)
						var nvx := v_cur.x * cd - v_cur.z * sd
						var nvz := v_cur.x * sd + v_cur.z * cd
						v_cur.x = nvx
						v_cur.z = nvz

					if b == 3 or new_vy < 0.35:
						is_grounded = true
						v_cur.y = 0.0
						break
					v_cur.y = new_vy

				if is_grounded and rem > 1e-5:
					var vh2 := v_cur.x * v_cur.x + v_cur.z * v_cur.z
					if vh2 > 1e-8:
						var vh := sqrt(vh2)
						var g_mag := maxf(4.0, -grav)
						var a_fric := (0.35 + friction * 1.40) * g_mag
						var t_stop := vh / a_fric
						var ts := minf(rem, t_stop)
						var dist := vh * ts - 0.5 * a_fric * ts * ts
						var vh_end := maxf(0.0, vh - a_fric * rem)
						var inv_vh := 1.0 / vh
						p_cur.x += v_cur.x * inv_vh * dist
						p_cur.z += v_cur.z * inv_vh * dist
						v_cur.x *= (vh_end * inv_vh)
						v_cur.z *= (vh_end * inv_vh)
					else:
						v_cur.x = 0.0
						v_cur.z = 0.0
					p_cur.y = floor_y
					v_cur.y = 0.0

				if p_cur.y < floor_y:
					p_cur.y = floor_y
					if v_cur.y < 0.0:
						v_cur.y = 0.0

				out_bounce_count = bcount
				out_grounded = is_grounded
				lp = p_cur
				cv = v_cur

	# Orbital swirl around local Y axis through pos0
	if absf(swirl) > 1e-4:
		var ang := swirl * age_s
		var sa := sin(ang)
		var ca := cos(ang)
		var rx := lp.x - p0.x
		var rz := lp.z - p0.z
		var nrx := rx * ca - rz * sa
		var nrz := rx * sa + rz * ca
		lp.x = p0.x + nrx
		lp.z = p0.z + nrz
		var vx := cv.x * ca - cv.z * sa - nrz * swirl
		var vz := cv.x * sa + cv.z * ca + nrx * swirl
		cv.x = vx
		cv.z = vz

	# True Divergence-Free 3D Solenoidal Curl-Noise Turbulence (v_curl = curl(psi(lp, t)))
	if absf(turb) > 1e-4:
		var vc := _eval_curl_noise_3d(lp, age_s)
		var amp := turb * (0.25 + 0.75 * pu)
		var ground_atten := (0.08 if kind == SCHEMA.KIND_SOLID else 0.45) if out_grounded else 1.0
		var disp_s := amp * 0.72 * ground_atten
		var vel_s := turb * (0.85 + 0.65 * pu) * ground_atten

		lp.x += vc.x * disp_s
		lp.y += vc.y * disp_s * (0.20 if out_grounded else 0.78)
		lp.z += vc.z * disp_s

		cv.x += vc.x * vel_s
		cv.y += vc.y * vel_s * (0.15 if out_grounded else 0.78)
		cv.z += vc.z * vel_s

		if emit_mode != SCHEMA.EMIT_BOX_RAIN and lp.y < floor_y:
			lp.y = floor_y
			if cv.y < 0.0:
				cv.y = 0.0

	# Keep falling weather strictly above floor inside its vertical box span
	if emit_mode == SCHEMA.EMIT_BOX_RAIN:
		lp.y = rain_y_lo + fposmod(lp.y - rain_y_lo, rain_y_span)

	if not (_is_fin(lp.x) and _is_fin(lp.y) and _is_fin(lp.z)):
		lp = base_p
		if floor_active and lp.y < floor_y:
			lp.y = floor_y
	if not (_is_fin(cv.x) and _is_fin(cv.y) and _is_fin(cv.z)):
		cv = Vector3.ZERO

	return [lp, cv, out_bounce_count, out_grounded]

func _apply_scene_colliders(
	launch_p: Vector3,
	wp_in: Vector3,
	wv_in: Vector3,
	is_soft: bool,
	r1: float,
	r2: float,
	r3: float
) -> Array:
	var orig_wp := wp_in
	var orig_wv := wv_in
	var floor_clamp := minf(orig_wp.y, 0.03)
	var wp := wp_in
	var wv := wv_in
	var seg_start := launch_p
	var deflected := false

	for ci in _collider_count:
		var ctype := _col_type[ci]
		if ctype == 2:
			# Type 2: Oriented Shield Disc / Deflector Plane
			var center := Vector3(_col_a[ci], _col_b[ci], _col_c[ci])
			var n := Vector3(_col_d[ci], _col_e[ci], _col_f[ci])
			var rad := _col_g[ci]
			var rad2 := rad * rad

			var d0 := (seg_start - center).dot(n)
			var d1 := (wp - center).dot(n)

			var hit := false
			var hit_p := wp
			var rem := Vector3.ZERO

			if d0 >= -0.02 and d1 < 0.05 and (d0 - d1) > 1e-5:
				var t_hit := clampf(d0 / (d0 - d1), 0.0, 1.0)
				var hp := seg_start.lerp(wp, t_hit)
				var off := hp - center
				var off_n := off.dot(n)
				var tang := off - n * off_n
				if tang.length_squared() <= rad2:
					hit = true
					hit_p = center + tang
					rem = wp - hit_p

			if not hit:
				var vn_chk := wv.dot(n)
				if d1 >= -0.12 and d1 <= 0.12 and vn_chk < -1e-4:
					var off := wp - center
					var tang := off - n * d1
					if tang.length_squared() <= rad2:
						hit = true
						hit_p = center + tang
						rem = wp - hit_p

			if hit:
				deflected = true
				var frame := _build_perp_frame(n)
				var tx: Vector3 = frame[0]
				var tz: Vector3 = frame[1]
				var surf_p := hit_p + n * 0.05
				var vn := wv.dot(n)
				var rem_n := rem.dot(n)
				var rem_t := rem - n * rem_n
				var pen := -rem_n if rem_n < 0.0 else 0.0

				if is_soft:
					var off_t := hit_p - center
					var ot_len := off_t.length()
					var rad_dir := (off_t / ot_len) if ot_len > 1e-5 else tx
					wp = surf_p + rem_t * 0.75 + rad_dir * (pen * 0.55) + n * (pen * 0.18 + 0.03 * r3)
					if vn < 0.0:
						wv = (wv - n * vn) + rad_dir * ((-vn) * 0.45) + n * ((-vn) * 0.15)
				else:
					var e_shield := 0.78
					if vn < 0.0:
						var imp := (1.0 + e_shield) * vn
						wv -= n * imp
						var scat := (-vn) * 0.24
						wv += tx * ((r1 - 0.5) * scat) + tz * ((r2 - 0.5) * scat)
					if pen > 1e-5:
						var ref_disp := rem_t * 0.88 + n * (pen * e_shield)
						ref_disp += tx * ((r1 - 0.5) * pen * 0.22) + tz * ((r2 - 0.5) * pen * 0.22)
						wp = surf_p + ref_disp
					else:
						var pro_push := maxf(0.0, 0.12 - d1) * e_shield
						wp = surf_p + n * pro_push + tx * ((r1 - 0.5) * pro_push * 0.35) + tz * ((r2 - 0.5) * pro_push * 0.35)
					var d_after := (wp - center).dot(n)
					if d_after < 0.05:
						wp += n * (0.05 - d_after)
				if wp.y < floor_clamp:
					wp.y = floor_clamp
				seg_start = surf_p

		elif ctype == 1:
			# Type 1: Vertical Capsule/Cylinder
			var cx := _col_a[ci]
			var y_lo := _col_b[ci]
			var cz := _col_c[ci]
			var y_hi := _col_d[ci]
			var rad := _col_e[ci]
			var rest := _col_f[ci]
			var surf_r := rad + 0.03

			var hit := false
			var hit_py := wp.y
			var nx := 1.0
			var nz := 0.0
			var rem_x := 0.0
			var rem_y := 0.0
			var rem_z := 0.0

			var sx := seg_start.x - cx
			var sz := seg_start.z - cz
			var c_val := sx * sx + sz * sz - rad * rad

			if c_val >= 0.0:
				var seg_x := wp.x - seg_start.x
				var seg_y := wp.y - seg_start.y
				var seg_z := wp.z - seg_start.z
				var a_q := seg_x * seg_x + seg_z * seg_z
				if a_q > 1e-5:
					var b_q := 2.0 * (sx * seg_x + sz * seg_z)
					var disc := b_q * b_q - 4.0 * a_q * c_val
					if disc >= 0.0:
						var t_hit := (-b_q - sqrt(disc)) / (2.0 * a_q)
						if t_hit >= 0.0 and t_hit <= 1.0:
							var hy := seg_start.y + seg_y * t_hit
							if hy >= y_lo - 0.05 and hy <= y_hi + 0.05:
								hit = true
								var hit_px := seg_start.x + seg_x * t_hit
								var hit_pz := seg_start.z + seg_z * t_hit
								hit_py = hy
								var hx := hit_px - cx
								var hz := hit_pz - cz
								var hlen := sqrt(hx * hx + hz * hz)
								if hlen > 1e-5:
									nx = hx / hlen
									nz = hz / hlen
								rem_x = wp.x - hit_px
								rem_y = wp.y - hit_py
								rem_z = wp.z - hit_pz

			if not hit and wp.y >= y_lo - 0.05 and wp.y <= y_hi + 0.05:
				var dx := wp.x - cx
				var dz := wp.z - cz
				var d2 := dx * dx + dz * dz
				if d2 < rad * rad:
					hit = true
					var pen := surf_r
					if d2 > 1e-10:
						var dlen := sqrt(d2)
						nx = dx / dlen
						nz = dz / dlen
						pen = surf_r - dlen
					else:
						var vh2 := wv.x * wv.x + wv.z * wv.z
						if vh2 > 1e-6:
							var inv_vh := 1.0 / sqrt(vh2)
							nx = -wv.x * inv_vh
							nz = -wv.z * inv_vh
						else:
							nx = 1.0 if r1 >= 0.5 else -1.0
							nz = 0.0
					hit_py = wp.y
					rem_x = -nx * pen
					rem_y = 0.0
					rem_z = -nz * pen

			if hit:
				deflected = true
				var px_surf := cx + nx * surf_r
				var pz_surf := cz + nz * surf_r
				var tx := -nz
				var tz := nx
				var vn := wv.x * nx + wv.z * nz

				if is_soft:
					var vt := wv.x * tx + wv.z * tz
					var rem_t := rem_x * tx + rem_z * tz
					var rem_in := -(rem_x * nx + rem_z * nz)
					var pen_in := rem_in if rem_in > 0.0 else 0.0
					var wrap_sign := 1.0 if r1 >= 0.5 else -1.0
					if absf(rem_t) > 1e-4:
						wrap_sign = 1.0 if rem_t >= 0.0 else -1.0
					elif absf(vt) > 1e-4:
						wrap_sign = 1.0 if vt >= 0.0 else -1.0
					var wrap_dist := minf(surf_r * 1.4, absf(rem_t) * 0.85 + pen_in * 0.60)
					var wx := px_surf + tx * (wrap_sign * wrap_dist) + nx * (pen_in * 0.15)
					var wz := pz_surf + tz * (wrap_sign * wrap_dist) + nz * (pen_in * 0.15)
					var ox := wx - cx
					var oz := wz - cz
					var olen := sqrt(ox * ox + oz * oz)
					if olen > 1e-5 and olen < surf_r:
						var s_push := surf_r / olen
						wx = cx + ox * s_push
						wz = cz + oz * s_push
					wp.x = wx
					wp.y = hit_py + rem_y * 0.65 + pen_in * (0.28 + 0.18 * r3)
					wp.z = wz
					if vn < 0.0:
						wv.x = wv.x - vn * nx + tx * (wrap_sign * (-vn) * 0.45)
						wv.z = wv.z - vn * nz + tz * (wrap_sign * (-vn) * 0.45)
						wv.y += (-vn) * 0.25
				else:
					if vn < 0.0:
						var imp := (1.0 + rest) * vn
						wv.x -= imp * nx
						wv.z -= imp * nz
						var scat := (r2 - 0.5) * 0.22 * (-vn)
						wv.x += tx * scat
						wv.z += tz * scat
						wv.y += (r3 - 0.35) * 0.16 * (-vn)
					var rem_n := rem_x * nx + rem_z * nz
					var ref_x := 0.0
					var ref_y := 0.0
					var ref_z := 0.0
					if rem_n < 0.0:
						var pen_in := -rem_n
						ref_x = (rem_x - rem_n * nx) * 0.85 + (pen_in * rest) * nx + tx * ((r2 - 0.5) * 0.18 * pen_in)
						ref_z = (rem_z - rem_n * nz) * 0.85 + (pen_in * rest) * nz + tz * ((r2 - 0.5) * 0.18 * pen_in)
						ref_y = rem_y * 0.85 + pen_in * (r3 - 0.35) * 0.14
					wp.x = px_surf + ref_x
					wp.y = hit_py + ref_y
					wp.z = pz_surf + ref_z
					var ox := wp.x - cx
					var oz := wp.z - cz
					var o2 := ox * ox + oz * oz
					if o2 < surf_r * surf_r:
						if o2 > 1e-10:
							var inv_o := surf_r / sqrt(o2)
							wp.x = cx + ox * inv_o
							wp.z = cz + oz * inv_o
						else:
							wp.x = px_surf
							wp.z = pz_surf
				if wp.y < floor_clamp:
					wp.y = floor_clamp
				seg_start = Vector3(px_surf, hit_py, pz_surf)

		elif ctype == 3:
			# Type 3: Arena Outer Curb Inward Cylinder Containment
			var cx := _col_a[ci]
			var floor_y := _col_b[ci]
			var cz := _col_c[ci]
			var max_h := _col_d[ci]
			var inner_r := _col_e[ci]
			var rest := _col_f[ci]

			if wp.y <= floor_y + max_h:
				var dx := wp.x - cx
				var dz := wp.z - cz
				var d2 := dx * dx + dz * dz
				if d2 > inner_r * inner_r:
					deflected = true
					var dlen := sqrt(d2)
					var rx := dx / dlen
					var rz := dz / dlen
					var nx := -rx
					var nz := -rz
					var over := dlen - inner_r
					var vn := wv.x * nx + wv.z * nz

					if is_soft:
						var clamp_r := maxf(0.0, inner_r - 0.04)
						wp.x = cx + rx * clamp_r
						wp.z = cz + rz * clamp_r
						wp.y += over * 0.25
						if vn < 0.0:
							wv.x -= vn * nx
							wv.z -= vn * nz
							wv.y += (-vn) * 0.20
					else:
						if vn < 0.0:
							var imp := (1.0 + rest) * vn
							wv.x -= imp * nx
							wv.z -= imp * nz
						var inward := minf(over * rest, inner_r * 0.5)
						var new_r := maxf(0.0, inner_r - 0.03 - inward)
						wp.x = cx + rx * new_r
						wp.z = cz + rz * new_r
					if wp.y < floor_clamp:
						wp.y = floor_clamp

	if not (_is_fin(wp.x) and _is_fin(wp.y) and _is_fin(wp.z)):
		wp = orig_wp
		deflected = false
	if not (_is_fin(wv.x) and _is_fin(wv.y) and _is_fin(wv.z)):
		wv = orig_wv
	return [wp, wv, deflected]

func _apply_particle_intel(
	wp_in: Vector3,
	wv_in: Vector3,
	pu: float,
	age_s: float,
	idx: int,
	count: int,
	r1: float,
	r2: float,
	r3: float,
	r4: float,
	is_soft: bool,
	layer_weight: float
) -> Array:
	if not _intel_enabled:
		return [wp_in, wv_in, false, 1.0]

	var w_eff := _intel_intensity * layer_weight
	if w_eff <= 1e-4:
		return [wp_in, wv_in, false, 1.0]

	var orig_wp := wp_in
	var orig_wv := wv_in
	var wp := wp_in
	var wv := wv_in
	var floor_clamp := minf(orig_wp.y, 0.03)
	var soft_mul := 0.65 if is_soft else 1.0
	var u := clampf(_sanf(pu, 0.0), 0.0, 1.0)
	var ramp := u * u * (3.0 - 2.0 * u)
	var engage := clampf(0.18 * u + 0.82 * ramp, 0.0, 1.0)

	var use_lead := (_intel_flags & 1) != 0
	var use_avoid := (_intel_flags & 2) != 0
	var use_wave := (_intel_flags & 4) != 0
	var use_hdr := (_intel_flags & 8) != 0

	var p_target := _intel_enemy_pos
	if use_lead:
		var dist_e := (_intel_enemy_pos - wp).length()
		var speed_est := maxf(4.5, wv.length())
		var t_lead := clampf(dist_e / speed_est, 0.0, 0.55)
		p_target = _intel_enemy_pos + _intel_enemy_vel * t_lead

	var disp := Vector3.ZERO
	var vel_add := Vector3.ZERO
	var activity := 0.0
	var pid := _intel_profile_id
	var frac := float(idx) / float(maxi(1, count))

	if pid == 0:
		# 0 = passive: gentle target curiosity
		var d_tgt := p_target - wp
		var len_t := d_tgt.length()
		if len_t > 0.08:
			var dir_t := d_tgt / len_t
			var pull := minf(0.55, len_t * 0.16) * engage * w_eff * soft_mul
			disp += dir_t * pull
			vel_add += dir_t * (pull * 2.2)
			activity = maxf(activity, clampf(pull * 0.9, 0.0, 0.45))
	elif pid == 1:
		# 1 = homing_intercept: analytical predictive lead-pursuit curve
		var to_t := p_target - wp
		var dist_t := to_t.length()
		if dist_t > 0.05:
			var dir_t := to_t / dist_t
			var frame := _build_perp_frame(dir_t)
			var tx: Vector3 = frame[0]
			var tz: Vector3 = frame[1]
			var arc_ang := r1 * _TWO_PI + float(idx) * 2.3999632
			var ca := cos(arc_ang)
			var sa := sin(arc_ang)
			var arc_env := sin(u * PI) * (1.0 - 0.45 * u)
			var arc_amp := minf(1.35, dist_t * 0.28) * (0.45 + 0.55 * r2) * arc_env
			var homing_k := clampf(0.12 + 0.72 * ramp, 0.0, 0.88) * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
			var lat_dir := tx * ca + tz * sa
			var lat_s := arc_amp * clampf(w_eff, 0.0, 1.5) * soft_mul
			disp += to_t * homing_k + lat_dir * lat_s
			var chase_spd := (3.8 + 4.2 * ramp) * clampf(w_eff, 0.0, 1.6) * soft_mul
			vel_add += dir_t * chase_spd + lat_dir * (arc_amp * 2.1)
			activity = maxf(activity, clampf(homing_k * 1.35, 0.0, 1.0))
	elif pid == 2:
		# 2 = orbit_lock_swarm: golden-angle 3D helical orbital convergence
		var mid := (_intel_caster_pos + p_target) * 0.5
		if mid.y < 0.9:
			mid.y = 0.9
		var ax_raw := p_target - _intel_caster_pos
		var axis := ax_raw.normalized() if ax_raw.length_squared() > 1e-10 else Vector3.RIGHT
		var frame := _build_perp_frame(axis)
		var tx: Vector3 = frame[0]
		var tz: Vector3 = frame[1]
		var phi := float(idx) * 2.3999632 + age_s * (3.8 + 1.6 * r3) + _intel_fx_phase * _TWO_PI
		var cp := cos(phi)
		var sp := sin(phi)
		var rad := (0.55 + 1.15 * r2) * (1.15 - 0.55 * ramp)
		var along := (r1 - 0.5) * 1.6 * (1.0 - 0.5 * ramp)
		var orbit_pt := mid + axis * along + (tx * cp + tz * sp) * rad
		var blend := clampf(0.18 + 0.62 * ramp, 0.0, 0.82) * clampf(w_eff * 0.62, 0.0, 1.0) * soft_mul
		var diff := orbit_pt - wp
		disp += diff * blend
		var tang := tx * (-sp) + tz * cp
		vel_add += tang * (rad * 4.2 * blend) + diff * (2.0 * blend)
		activity = maxf(activity, clampf(blend * 1.25, 0.0, 1.0))
	elif pid == 3:
		# 3 = blade_slipstream: entrainment toward blade_tip + swept blade_vel vortex wake
		var to_blade := _intel_blade_tip - wp
		var dist_b := to_blade.length()
		var bv_len := _intel_blade_vel.length()
		var bv_dir: Vector3
		if bv_len > 0.15:
			bv_dir = _intel_blade_vel / bv_len
		else:
			var fb := p_target - _intel_caster_pos
			bv_dir = fb.normalized() if fb.length_squared() > 1e-10 else Vector3.RIGHT
		var prox := 1.0 / (1.0 + dist_b * dist_b * 0.14)
		var entrain := clampf((0.28 + 0.72 * prox) * engage * clampf(w_eff * 0.70, 0.0, 1.1) * soft_mul, 0.0, 0.88)
		var frame := _build_perp_frame(bv_dir)
		var tx: Vector3 = frame[0]
		var tz: Vector3 = frame[1]
		var sw_ang := r1 * _TWO_PI + age_s * 7.5 + float(idx) * 1.618034
		var cs := cos(sw_ang)
		var ss := sin(sw_ang)
		var sw_rad := (0.12 + 0.34 * r2) * (1.0 - 0.35 * u)
		var wake_trail := bv_dir * (-0.35 * u * (0.5 + 0.5 * r3) * clampf(bv_len * 0.12, 0.4, 2.2))
		var swirl_off := (tx * cs + tz * ss) * sw_rad
		var target_pt := _intel_blade_tip + wake_trail + swirl_off
		disp += (target_pt - wp) * (entrain * 0.68) + _intel_blade_vel * (0.045 * engage * clampf(w_eff, 0.0, 1.5) * soft_mul)
		var sw_tang := tx * (-ss) + tz * cs
		vel_add += _intel_blade_vel * (0.48 * entrain) + sw_tang * (3.2 * entrain)
		activity = maxf(activity, clampf(entrain * 1.2 + bv_len * 0.03, 0.0, 1.0))
	elif pid == 4:
		# 4 = vortex_converge: spiral capture well then outward slingshot
		var center := _intel_caster_pos * 0.35 + p_target * 0.65
		if center.y < 0.85:
			center.y = 0.85
		var rx := wp.x - center.x
		var rz := wp.z - center.z
		var r_xz := sqrt(rx * rx + rz * rz)
		var base_ang := atan2(rz, rx) if r_xz > 1e-4 else (r1 * _TWO_PI)
		var spin_ang := (2.6 + 3.4 * r2) * u * clampf(w_eff, 0.0, 1.5)
		var new_ang := base_ang + spin_ang
		var cn := cos(new_ang)
		var sn := sin(new_ang)
		var w_vor := clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		if u < 0.62:
			var s_in := u / 0.62
			var rad_scale := 1.0 - 0.72 * (s_in * s_in) * w_vor
			var target_r := maxf(0.12, r_xz * rad_scale)
			var target_y := lerpf(wp.y, center.y + (r3 - 0.5) * 0.45, 0.55 * s_in * w_vor)
			var new_p := Vector3(center.x + cn * target_r, target_y, center.z + sn * target_r)
			disp += new_p - wp
			var v_s := s_in * clampf(w_eff * 0.6, 0.0, 1.0) * soft_mul
			vel_add.x += (-sn * 4.5 - cn * 2.4) * v_s
			vel_add.y += (center.y - wp.y) * 2.0 * v_s
			vel_add.z += (cn * 4.5 - sn * 2.4) * v_s
			activity = maxf(activity, clampf(s_in * 0.9, 0.0, 1.0))
		else:
			var s_out := (u - 0.62) / 0.38
			var collapse_r := maxf(0.14, r_xz * (1.0 - 0.72 * w_vor))
			var sling_r := collapse_r + s_out * s_out * (1.8 + 1.4 * r4) * clampf(w_eff * 0.75, 0.0, 1.4) * soft_mul
			var new_p := Vector3(center.x + cn * sling_r, lerpf(center.y + 0.15, wp.y + 0.45 * s_out, s_out), center.z + sn * sling_r)
			disp += new_p - wp
			var v_s := clampf(w_eff * 0.65, 0.0, 1.2) * soft_mul
			vel_add.x += (cn * 6.5 - sn * 3.5) * v_s
			vel_add.y += 1.4 * s_out * v_s
			vel_add.z += (sn * 6.5 + cn * 3.5) * v_s
			activity = 1.0
	elif pid == 5:
		# 5 = shield_flow_avoid: amplified potential-field parting around shield_pos + pillars
		if _intel_shield_active:
			var to_s := wp - _intel_shield_pos
			var d_s := to_s.length()
			var avoid_r := 2.15
			if d_s < avoid_r:
				var falloff := 1.0 - d_s / avoid_r
				var falloff2 := falloff * falloff
				var n_out := (to_s / d_s) if d_s > 1e-4 else Vector3.UP
				var flank_sign := 1.0 if r1 >= 0.5 else -1.0
				var f_raw := _intel_enemy_pos - _intel_caster_pos
				var fwd_s := f_raw.normalized() if f_raw.length_squared() > 1e-10 else Vector3.RIGHT
				var s_raw := Vector3(-fwd_s.z, 0.0, fwd_s.x)
				var side_s := s_raw.normalized() if s_raw.length_squared() > 1e-10 else Vector3.BACK
				var p_scale := falloff2 * 1.45 * clampf(w_eff, 0.0, 1.6) * soft_mul
				var push := Vector3(
					(n_out.x * 0.55 + side_s.x * flank_sign * 0.85) * p_scale,
					(n_out.y * 0.55 + 0.35 + 0.25 * r2) * p_scale,
					(n_out.z * 0.55 + side_s.z * flank_sign * 0.85) * p_scale
				)
				disp += push
				vel_add += push * 4.5
				activity = maxf(activity, clampf(falloff * 1.35, 0.0, 1.0))
		var to_t := p_target - wp
		var dist_t := to_t.length()
		if dist_t > 0.1:
			var dir_t := to_t / dist_t
			var pull := minf(0.85, dist_t * 0.25) * engage * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
			disp += dir_t * pull
			vel_add += dir_t * (pull * 2.5)
	elif pid == 6:
		# 6 = chain_arc_seek: multi-hop stepped magnetic arc caster/blade -> enemy -> nearest pillar
		var relay_pos := Vector3(p_target.x + 1.4, maxf(1.1, p_target.y + 0.4), p_target.z + 1.8)
		var best_d2 := 1e9
		for ci in _collider_count:
			if _col_type[ci] != 1:
				continue
			var ay := clampf(0.5 * (_col_b[ci] + _col_d[ci]), 0.6, 2.2)
			var anchor_c := Vector3(_col_a[ci], ay, _col_c[ci])
			var d_a := anchor_c - p_target
			var d2 := d_a.length_squared()
			if d2 > 0.64 and d2 < best_d2:
				best_d2 = d2
				relay_pos = anchor_c
		var hop0 := _intel_blade_tip
		var hop1 := p_target
		var hop2 := relay_pos
		var s_leg := 0.0
		var p_arc := wp
		var leg_dir := Vector3.RIGHT
		if u < 0.58:
			s_leg = u / 0.58
			p_arc = hop0.lerp(hop1, s_leg)
			var d01 := hop1 - hop0
			leg_dir = d01.normalized() if d01.length_squared() > 1e-10 else Vector3.RIGHT
		else:
			s_leg = (u - 0.58) / 0.42
			p_arc = hop1.lerp(hop2, s_leg)
			var d12 := hop2 - hop1
			leg_dir = d12.normalized() if d12.length_squared() > 1e-10 else Vector3.BACK
		var frame := _build_perp_frame(leg_dir)
		var tx: Vector3 = frame[0]
		var tz: Vector3 = frame[1]
		var step_phase := floorf(s_leg * 6.0) + float(idx & 7)
		var zig_ang := step_phase * 1.91 + r1 * _TWO_PI
		var cz_a := cos(zig_ang)
		var sz_a := sin(zig_ang)
		var zig_amp := sin(s_leg * PI) * (0.22 + 0.32 * r2)
		var zig_dir := tx * cz_a + tz * sz_a
		p_arc += zig_dir * zig_amp
		var blend := clampf(0.22 + 0.64 * ramp, 0.0, 0.86) * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		disp += (p_arc - wp) * blend
		vel_add += leg_dir * (5.2 * blend) + zig_dir * (2.2 * blend)
		activity = maxf(activity, clampf(blend * 1.3, 0.0, 1.0))
	elif pid == 7:
		# 7 = flock_murmuration: analytical phase-coupled 3D coherent flocking wave
		var to_t := p_target - wp
		var dist_t := to_t.length()
		var heading: Vector3
		if dist_t > 0.1:
			heading = to_t / dist_t
		else:
			var fb := p_target - _intel_caster_pos
			heading = fb.normalized() if fb.length_squared() > 1e-10 else Vector3.RIGHT
		var frame := _build_perp_frame(heading)
		var tx: Vector3 = frame[0]
		var tz: Vector3 = frame[1]
		var wave_p := _intel_fx_phase * _TWO_PI + age_s * 3.1 - frac * 2.4
		var sw_x := sin(wave_p) * 0.72 + 0.28 * cos(wave_p * 1.7 + r1 * 1.2)
		var sw_y := cos(wave_p * 0.85) * 0.48 + 0.22 * sin(wave_p * 1.9 + r2 * 1.2)
		var sw_z := sin(wave_p * 1.15 + PI * 0.5) * 0.72
		var sep_ang := float(idx) * 2.3999632 + r3 * 0.6
		var sep_r := 0.28 + 0.48 * sqrt(r4)
		var coh_pull := minf(1.8, dist_t * 0.48) * engage
		var w_flock := clampf(w_eff * 0.68, 0.0, 1.2) * soft_mul
		var lat_x := sw_x * 0.75 + cos(sep_ang) * sep_r * 0.45
		var lat_z := sw_z * 0.75 + sin(sep_ang) * sep_r * 0.45
		disp.x += (heading.x * coh_pull + tx.x * lat_x + tz.x * lat_z) * w_flock
		disp.y += (heading.y * coh_pull + tx.y * lat_x + tz.y * lat_z + sw_y * 0.55) * w_flock
		disp.z += (heading.z * coh_pull + tx.z * lat_x + tz.z * lat_z) * w_flock
		var cw1 := cos(wave_p) * 2.4
		var cw2 := cos(wave_p * 1.15 + PI * 0.5) * 2.4
		var v_s := engage * w_flock
		vel_add.x += (heading.x * 4.4 + tx.x * cw1 + tz.x * cw2) * v_s
		vel_add.y += (heading.y * 4.4 + tx.y * cw1 + tz.y * cw2) * v_s
		vel_add.z += (heading.z * 4.4 + tx.z * cw1 + tz.z * cw2) * v_s
		activity = maxf(activity, clampf(engage * w_flock * 1.15, 0.0, 1.0))
	else:
		# 8 = tactical_guard_aura: sentinel formation orbiting caster_pos, shifting density toward threat
		var threat_h := Vector3(p_target.x - _intel_caster_pos.x, 0.0, p_target.z - _intel_caster_pos.z)
		var threat_dir := threat_h.normalized() if threat_h.length_squared() > 1e-10 else Vector3.RIGHT
		var threat_ang := atan2(threat_dir.z, threat_dir.x)
		var base_a := frac * _TWO_PI + age_s * 2.1 + _intel_fx_phase * _TWO_PI
		var biased_a := base_a - 0.58 * sin(base_a - threat_ang)
		var cb := cos(biased_a)
		var sb := sin(biased_a)
		var guard_r := 0.85 + 0.55 * r2
		var guard_y := maxf(0.25, _intel_caster_pos.y + 0.45 + (r3 - 0.35) * 1.15 + 0.18 * sin(biased_a * 2.0 + age_s * 3.0))
		var sentinel_pt := Vector3(
			_intel_caster_pos.x + cb * guard_r + threat_dir.x * 0.38,
			guard_y,
			_intel_caster_pos.z + sb * guard_r + threat_dir.z * 0.38
		)
		var blend := clampf(0.20 + 0.62 * ramp, 0.0, 0.82) * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		disp += (sentinel_pt - wp) * blend
		vel_add.x += (-sb * 3.0 + threat_dir.x * 1.2) * blend
		vel_add.z += (cb * 3.0 + threat_dir.z * 1.2) * blend
		activity = maxf(activity, clampf(blend * 1.15, 0.0, 1.0))

	# Bit 2: Coherent boids/swarm wave modulation across layer
	if use_wave:
		var w_ang := _intel_fx_phase * _TWO_PI + age_s * 3.6 + frac * 1.85
		var w_scale := (0.10 if pid == 7 else 0.20) * engage * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		var sw := sin(w_ang)
		var cw := cos(w_ang)
		disp.x += sw * w_scale
		disp.y += sin(w_ang * 1.3 + r1 * 1.5) * (w_scale * 0.55)
		disp.z += cw * w_scale
		vel_add.x += cw * 3.6 * w_scale
		vel_add.z += -sw * 3.6 * w_scale

	wp += disp
	wv += vel_add

	# Bit 1: Proactive potential-field obstacle avoidance around loaded scene colliders
	if use_avoid and _collider_count > 0:
		var avoid_gain := 1.85 if pid == 5 else 1.0
		var avoid_w := clampf(w_eff * 0.75, 0.0, 1.4) * soft_mul * avoid_gain
		if avoid_w > 1e-4:
			for ci in _collider_count:
				var ctype := _col_type[ci]
				if ctype == 2:
					var center := Vector3(_col_a[ci], _col_b[ci], _col_c[ci])
					var n := Vector3(_col_d[ci], _col_e[ci], _col_f[ci])
					var infl_r := _col_g[ci] + 0.75
					var off := wp - center
					var dn := off.dot(n)
					var adn := absf(dn)
					if adn < 1.15:
						var tang := off - n * dn
						var t2 := tang.length_squared()
						if t2 < infl_r * infl_r:
							var t_len := sqrt(t2)
							var pot := (1.0 - adn / 1.15) * (1.0 - t_len / infl_r)
							var t_dir := (tang / t_len) if t_len > 1e-4 else Vector3.UP
							var n_sign := 0.65 if dn >= 0.0 else -0.65
							var side_push := (t_dir * 0.75 + n * n_sign) * (pot * 0.85 * avoid_w)
							wp += side_push
							wv += side_push * 3.8
							activity = maxf(activity, clampf(pot * 1.4, 0.0, 1.0))
				elif ctype == 1:
					var cx := _col_a[ci]
					var y_lo := _col_b[ci]
					var cz := _col_c[ci]
					var y_hi := _col_d[ci]
					var rad := _col_e[ci]
					if pid == 1 or pid == 6:
						var ex := cx - _intel_enemy_pos.x
						var ez := cz - _intel_enemy_pos.z
						if ex * ex + ez * ez < 0.36:
							continue
					if wp.y >= y_lo - 0.35 and wp.y <= y_hi + 0.35:
						var dx := wp.x - cx
						var dz := wp.z - cz
						var d2 := dx * dx + dz * dz
						var infl_r := rad + 0.85
						if d2 < infl_r * infl_r:
							var d_len := sqrt(d2)
							var nx := 1.0
							var nz := 0.0
							if d_len > 1e-4:
								nx = dx / d_len
								nz = dz / d_len
							else:
								nx = 1.0 if r1 >= 0.5 else -1.0
								nz = 0.0
							var pot := 1.0 - d_len / infl_r
							var pot2 := pot * pot
							var tx := -nz
							var tz := nx
							var vt := wv.x * tx + wv.z * tz
							var slip_sign := (1.0 if vt >= 0.0 else -1.0) if absf(vt) > 1e-4 else (1.0 if r2 >= 0.5 else -1.0)
							var push_r := pot2 * 0.72 * avoid_w
							var push_t := pot * 0.42 * avoid_w * slip_sign
							var px_add := nx * push_r + tx * push_t
							var pz_add := nz * push_r + tz * push_t
							wp.x += px_add
							wp.z += pz_add
							wv.x += px_add * 3.5
							wv.z += pz_add * 3.5
							activity = maxf(activity, clampf(pot * 1.25, 0.0, 1.0))

	if wp.y < floor_clamp:
		wp.y = floor_clamp
		if wv.y < 0.0:
			wv.y = 0.0

	if not (_is_fin(wp.x) and _is_fin(wp.y) and _is_fin(wp.z)):
		return [orig_wp, orig_wv, false, 1.0]
	if not (_is_fin(wv.x) and _is_fin(wv.y) and _is_fin(wv.z)):
		wv = orig_wv

	var energy_boost := clampf(1.0 + 0.38 * activity, 1.0, 1.38) if use_hdr else 1.0
	return [wp, wv, true, energy_boost]
