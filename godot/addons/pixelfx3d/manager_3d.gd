class_name Pixelfx3DManager
extends Node3D

const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")
const LIB = preload("res://addons/pixelfx3d/core/library_3d.gd")
const MESHES = preload("res://addons/pixelfx3d/core/meshes_3d.gd")
const SHADERS = preload("res://addons/pixelfx3d/core/shaders_3d.gd")
const SIM_GD = preload("res://addons/pixelfx3d/core/sim_gd.gd")

@export var use_native := true:
	set(value):
		if use_native == value:
			return
		use_native = value
		if _initialized:
			_clear_backends_and_visuals()
			_select_backend()

@export var auto_process := true
@export var batch_capacities := PackedInt32Array([9216, 5120, 512, 512, 1536, 1536, 1024])

var _initialized := false
var _using_native := false
var _native: Object = null
var _sim_gd = null
var _uploaded_native := false
var _uploaded_gd := false

var _mm_nodes: Array[MultiMeshInstance3D] = []
var _mm_res: Array[MultiMesh] = []
var _mm_rids: Array[RID] = []
var _buffers: Array[PackedFloat32Array] = []
var _caps := PackedInt32Array()
var _lights_buf := PackedFloat32Array()
var _counts := PackedInt32Array()
var _last_counts := PackedInt32Array()
var _last_shake := 0.0
var _light_nodes: Array[OmniLight3D] = []
var _arena_colliders_buf := PackedFloat32Array()
var _intel_state_buf := PackedFloat32Array()

func _enter_tree() -> void:
	if not is_in_group("pixelfx3d_manager"):
		add_to_group("pixelfx3d_manager")

func _ready() -> void:
	if not is_in_group("pixelfx3d_manager"):
		add_to_group("pixelfx3d_manager")
	_ensure_init()

func _process(delta: float) -> void:
	if not auto_process:
		return
	var cam_pos := Vector3(0.0, 3.0, 6.0)
	var vp := get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null:
			cam_pos = cam.global_position
	step(delta, cam_pos)

func _exit_tree() -> void:
	_clear_backends_and_visuals()
	if _native != null:
		if _native.has_method("clear_intel_state"):
			_native.call("clear_intel_state")
		_native.call("clear_recipes")
		_native = null
	if _sim_gd != null:
		_sim_gd.clear_intel_state()
		_sim_gd.clear_recipes()
		_sim_gd = null
	_initialized = false
	_using_native = false
	_uploaded_native = false
	_uploaded_gd = false
	_arena_colliders_buf = PackedFloat32Array()
	_intel_state_buf = PackedFloat32Array()

func _clear_backends_and_visuals() -> void:
	if _native != null:
		_native.call("clear_instances")
	if _sim_gd != null:
		_sim_gd.clear_instances()
	_last_shake = 0.0
	if _last_counts.size() == SCHEMA.BATCH_COUNT:
		_last_counts.fill(0)
	for bi in _mm_res.size():
		var mm := _mm_res[bi]
		if mm != null:
			mm.visible_instance_count = 0
	for ol in _light_nodes:
		if is_instance_valid(ol):
			ol.visible = false

func _ensure_init() -> void:
	if _initialized:
		return
	_initialized = true

	_caps.resize(SCHEMA.BATCH_COUNT)
	var default_caps := PackedInt32Array([9216, 5120, 512, 512, 1536, 1536, 1024])
	for bi in SCHEMA.BATCH_COUNT:
		var c: int = default_caps[bi]
		if bi < batch_capacities.size() and batch_capacities[bi] > 0:
			c = batch_capacities[bi]
		_caps[bi] = c

	_buffers.resize(SCHEMA.BATCH_COUNT)
	for bi in SCHEMA.BATCH_COUNT:
		var buf := PackedFloat32Array()
		buf.resize(_caps[bi] * SCHEMA.INSTANCE_STRIDE)
		_buffers[bi] = buf

	_lights_buf.resize(SCHEMA.MAX_LIGHTS * SCHEMA.LIGHT_STRIDE + 1)
	_lights_buf.fill(0.0)
	_counts.resize(SCHEMA.BATCH_COUNT + 1)
	_counts.fill(0)
	_last_counts.resize(SCHEMA.BATCH_COUNT)
	_last_counts.fill(0)

	var can_reuse_mm := _mm_nodes.size() == SCHEMA.BATCH_COUNT and _mm_res.size() == SCHEMA.BATCH_COUNT
	if can_reuse_mm:
		for bi in SCHEMA.BATCH_COUNT:
			if not is_instance_valid(_mm_nodes[bi]) or _mm_res[bi] == null:
				can_reuse_mm = false
				break

	if can_reuse_mm:
		_mm_rids.resize(SCHEMA.BATCH_COUNT)
		for bi in SCHEMA.BATCH_COUNT:
			var mm := _mm_res[bi]
			if mm.instance_count != _caps[bi]:
				mm.instance_count = _caps[bi]
			mm.visible_instance_count = 0
			_mm_rids[bi] = mm.get_rid()
			_mm_nodes[bi].top_level = true
	else:
		for mmi in _mm_nodes:
			if is_instance_valid(mmi):
				mmi.queue_free()
		var meshes: Array[Mesh] = [
			MESHES.quad_mesh(),
			MESHES.quad_mesh(),
			MESHES.ribbon_mesh(),
			MESHES.shell_mesh(),
			MESHES.solid_mesh(),
			MESHES.beam_mesh(),
			MESHES.decal_mesh(),
		]
		var mats := SHADERS.create_all()
		var batch_names := [
			"Batch0_ParticleAdd",
			"Batch1_ParticleAlpha",
			"Batch2_SlashRibbon",
			"Batch3_ShellAdd",
			"Batch4_ShellSolid",
			"Batch5_BeamCyl",
			"Batch6_GroundDecal",
		]
		var big_aabb := AABB(Vector3(-500.0, -500.0, -500.0), Vector3(1000.0, 1000.0, 1000.0))

		_mm_nodes.resize(SCHEMA.BATCH_COUNT)
		_mm_res.resize(SCHEMA.BATCH_COUNT)
		_mm_rids.resize(SCHEMA.BATCH_COUNT)
		for bi in SCHEMA.BATCH_COUNT:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = meshes[bi]
			mm.instance_count = _caps[bi]
			mm.visible_instance_count = 0

			var mmi := MultiMeshInstance3D.new()
			mmi.name = batch_names[bi]
			mmi.top_level = true
			mmi.multimesh = mm
			mmi.material_override = mats[bi]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.extra_cull_margin = 1000.0
			mmi.custom_aabb = big_aabb
			add_child(mmi)

			_mm_res[bi] = mm
			_mm_rids[bi] = mm.get_rid()
			_mm_nodes[bi] = mmi

	var can_reuse_lights := _light_nodes.size() == SCHEMA.MAX_LIGHTS
	if can_reuse_lights:
		for li in SCHEMA.MAX_LIGHTS:
			if not is_instance_valid(_light_nodes[li]):
				can_reuse_lights = false
				break

	if can_reuse_lights:
		for li in SCHEMA.MAX_LIGHTS:
			_light_nodes[li].top_level = true
			_light_nodes[li].visible = false
	else:
		for ol in _light_nodes:
			if is_instance_valid(ol):
				ol.queue_free()
		_light_nodes.resize(SCHEMA.MAX_LIGHTS)
		for li in SCHEMA.MAX_LIGHTS:
			var ol := OmniLight3D.new()
			ol.name = "FxOmniLight_%d" % li
			ol.top_level = true
			ol.shadow_enabled = false
			ol.visible = false
			ol.omni_attenuation = 1.6
			add_child(ol)
			_light_nodes[li] = ol

	_select_backend()

func _select_backend() -> void:
	var allow_native := use_native and OS.get_environment("PFX3D_NO_NATIVE").is_empty()
	if allow_native and ClassDB.class_exists(&"Pixelfx3DNative"):
		if _native == null:
			_native = ClassDB.instantiate(&"Pixelfx3DNative")
		if _native != null:
			_using_native = true
			if not _uploaded_native:
				_upload_recipes_to(_native)
				_uploaded_native = true
			if _native.has_method("set_colliders"):
				if _arena_colliders_buf.is_empty():
					_native.call("clear_colliders")
				else:
					_native.call("set_colliders", _arena_colliders_buf)
			if _native.has_method("set_intel_state"):
				if _intel_state_buf.is_empty():
					_native.call("clear_intel_state")
				else:
					_native.call("set_intel_state", _intel_state_buf)
			return

	_using_native = false
	if _sim_gd == null:
		_sim_gd = SIM_GD.new()
	if not _uploaded_gd:
		_upload_recipes_to(_sim_gd)
		_uploaded_gd = true
	if _arena_colliders_buf.is_empty():
		_sim_gd.clear_colliders()
	else:
		_sim_gd.set_colliders(_arena_colliders_buf)
	if _intel_state_buf.is_empty():
		_sim_gd.clear_intel_state()
	else:
		_sim_gd.set_intel_state(_intel_state_buf)

func _upload_recipes_to(backend: Object) -> void:
	backend.call("clear_recipes")
	var all_ids := LIB.ids()
	for i in all_ids.size():
		var bc := LIB.bytecode_of(all_ids[i])
		if not bc.is_empty():
			backend.call("register_recipe", i, bc)

func _backend() -> Object:
	_ensure_init()
	return _native if _using_native else _sim_gd

func reload_recipes() -> void:
	_ensure_init()
	LIB.reload()
	_uploaded_native = false
	_uploaded_gd = false
	if _native != null:
		_upload_recipes_to(_native)
		_uploaded_native = true
	if _sim_gd != null:
		_upload_recipes_to(_sim_gd)
		_uploaded_gd = true

func is_using_native() -> bool:
	_ensure_init()
	return _using_native

func active_count() -> int:
	return int(_backend().call("active_count"))

func get_last_counts() -> PackedInt32Array:
	_ensure_init()
	return _last_counts.duplicate()

func get_last_shake() -> float:
	return _last_shake

func get_batch_buffer(batch_idx: int) -> PackedFloat32Array:
	_ensure_init()
	if batch_idx < 0 or batch_idx >= _buffers.size():
		return PackedFloat32Array()
	return _buffers[batch_idx]

func _active_backend_if_ready() -> Object:
	if not _initialized:
		return null
	return _native if _using_native else _sim_gd

func is_fx_done(handle: int) -> bool:
	if handle < 0 or not _initialized:
		return true
	var b := _active_backend_if_ready()
	if b == null:
		return true
	return bool(b.call("is_instance_done", handle))

func spawn(
	effect_id: String,
	pos := Vector3.ZERO,
	yaw := 0.0,
	fx_scale := 1.0,
	speed := 1.0,
	fx_seed := 0,
	palette: Array = []
) -> int:
	var b := _backend()
	var idx := LIB.recipe_index_of(effect_id)
	if idx < 0:
		LIB.reload()
		idx = LIB.recipe_index_of(effect_id)
		if idx < 0:
			push_warning("Pixelfx3DManager: unknown effect_id '%s'" % effect_id)
			return -1
		_upload_recipes_to(b)
		if _using_native:
			_uploaded_native = true
		else:
			_uploaded_gd = true

	var pal_buf := _pack_palette(palette)
	return int(b.call(
		"spawn_instance",
		idx,
		pos.x,
		pos.y,
		pos.z,
		yaw,
		fx_scale,
		speed,
		fx_seed,
		pal_buf
	))

func set_fx_transform(handle: int, pos: Vector3, yaw: float, fx_scale := 1.0) -> void:
	if handle < 0 or not _initialized:
		return
	var b := _active_backend_if_ready()
	if b != null:
		b.call("set_instance_transform", handle, pos.x, pos.y, pos.z, yaw, fx_scale)

func set_fx_time(handle: int, t: float, playing := true) -> void:
	if handle < 0 or not _initialized:
		return
	var b := _active_backend_if_ready()
	if b != null:
		b.call("set_instance_time", handle, t, playing)

func despawn(handle: int) -> void:
	if handle < 0 or not _initialized:
		return
	var b := _active_backend_if_ready()
	if b != null:
		b.call("despawn_instance", handle)

func clear_all() -> void:
	_ensure_init()
	_clear_backends_and_visuals()

func set_arena_colliders(data: PackedFloat32Array) -> void:
	_arena_colliders_buf = data.duplicate() if not data.is_empty() else PackedFloat32Array()
	if _native != null and _native.has_method("set_colliders"):
		if _arena_colliders_buf.is_empty():
			_native.call("clear_colliders")
		else:
			_native.call("set_colliders", _arena_colliders_buf)
	if _sim_gd != null:
		if _arena_colliders_buf.is_empty():
			_sim_gd.clear_colliders()
		else:
			_sim_gd.set_colliders(_arena_colliders_buf)

func clear_arena_colliders() -> void:
	_arena_colliders_buf = PackedFloat32Array()
	if _native != null and _native.has_method("clear_colliders"):
		_native.call("clear_colliders")
	if _sim_gd != null:
		_sim_gd.clear_colliders()

func set_intel_state(data: PackedFloat32Array) -> void:
	_intel_state_buf = data.duplicate() if not data.is_empty() else PackedFloat32Array()
	if _native != null and _native.has_method("set_intel_state"):
		if _intel_state_buf.is_empty():
			_native.call("clear_intel_state")
		else:
			_native.call("set_intel_state", _intel_state_buf)
	if _sim_gd != null:
		if _intel_state_buf.is_empty():
			_sim_gd.clear_intel_state()
		else:
			_sim_gd.set_intel_state(_intel_state_buf)

func clear_intel_state() -> void:
	_intel_state_buf = PackedFloat32Array()
	if _native != null and _native.has_method("clear_intel_state"):
		_native.call("clear_intel_state")
	if _sim_gd != null:
		_sim_gd.clear_intel_state()

func step(dt: float, cam_pos := Vector3(0.0, 3.0, 6.0)) -> int:
	var b := _backend()
	_counts.fill(0)
	_lights_buf[64] = 0.0

	var total := int(b.call(
		"step_and_pack",
		dt,
		cam_pos.x,
		cam_pos.y,
		cam_pos.z,
		_buffers[0],
		_buffers[1],
		_buffers[2],
		_buffers[3],
		_buffers[4],
		_buffers[5],
		_buffers[6],
		_lights_buf,
		_counts
	))

	# Dynamic growth BEFORE GPU upload: grow any saturated batch and re-pack with dt=0.0
	# so grown buffers are immediately populated with zero dropped prims and zero blank frames.
	var grow_iters := 0
	while grow_iters < 14:
		var grew := false
		for bi in SCHEMA.BATCH_COUNT:
			var raw_count: int = _counts[bi]
			var cap: int = _caps[bi]
			if raw_count >= cap and cap < 65536:
				var new_cap := mini(65536, cap * 2)
				_caps[bi] = new_cap
				var new_buf := PackedFloat32Array()
				new_buf.resize(new_cap * SCHEMA.INSTANCE_STRIDE)
				_buffers[bi] = new_buf
				_mm_res[bi].instance_count = new_cap
				_mm_rids[bi] = _mm_res[bi].get_rid()
				grew = true
		if not grew:
			break
		grow_iters += 1
		_counts.fill(0)
		_lights_buf[64] = 0.0
		total = int(b.call(
			"step_and_pack",
			0.0,
			cam_pos.x,
			cam_pos.y,
			cam_pos.z,
			_buffers[0],
			_buffers[1],
			_buffers[2],
			_buffers[3],
			_buffers[4],
			_buffers[5],
			_buffers[6],
			_lights_buf,
			_counts
		))

	for bi in SCHEMA.BATCH_COUNT:
		var raw_count: int = _counts[bi]
		var cap: int = _caps[bi]
		var count := mini(maxi(0, raw_count), cap)
		_last_counts[bi] = count
		var rid: RID = _mm_rids[bi]
		if not rid.is_valid():
			continue
		if count > 0:
			RenderingServer.multimesh_set_buffer(rid, _buffers[bi])
		_mm_res[bi].visible_instance_count = count

	var active_lights := clampi(_counts[7], 0, SCHEMA.MAX_LIGHTS) if _counts.size() >= 8 else SCHEMA.MAX_LIGHTS
	for li in SCHEMA.MAX_LIGHTS:
		var ol := _light_nodes[li]
		var o := li * SCHEMA.LIGHT_STRIDE
		var energy := _lights_buf[o + 6] if li < active_lights else 0.0
		if energy > 0.01:
			ol.position = Vector3(_lights_buf[o + 0], _lights_buf[o + 1], _lights_buf[o + 2])
			ol.light_color = Color(_lights_buf[o + 3], _lights_buf[o + 4], _lights_buf[o + 5], 1.0)
			ol.light_energy = energy
			ol.omni_range = maxf(0.5, _lights_buf[o + 7])
			ol.visible = true
		else:
			ol.visible = false

	_last_shake = _lights_buf[64] if _lights_buf.size() >= 65 else 0.0
	return total

static func _pack_palette(palette: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if palette.is_empty():
		return out
	out.resize(16)
	var n := palette.size()
	for i in 4:
		var idx := int(round(float(i) * float(n - 1) / 3.0)) if n > 4 else mini(i, n - 1)
		var col := SCHEMA.parse_color(palette[idx])
		var o := i * 4
		out[o + 0] = col.r
		out[o + 1] = col.g
		out[o + 2] = col.b
		out[o + 3] = col.a
	return out
