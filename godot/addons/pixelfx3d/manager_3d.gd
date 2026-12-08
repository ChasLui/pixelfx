class_name Pixelfx3DManager
extends Node3D

const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")
const LIB = preload("res://addons/pixelfx3d/core/library_3d.gd")
const MESHES = preload("res://addons/pixelfx3d/core/meshes_3d.gd")
const SHADERS = preload("res://addons/pixelfx3d/core/shaders_3d.gd")
const SIM_GD = preload("res://addons/pixelfx3d/core/sim_gd.gd")

const _DESKTOP_DEFAULT_CAPS := [9216, 5120, 512, 512, 1536, 1536, 1024]
const _WEB_DEFAULT_CAPS := [256, 256, 64, 64, 128, 128, 64]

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
var _use_compact_caps := false
var _native: Object = null
var _sim_gd: SIM_GD = null
var _uploaded_native_flags := PackedByteArray()
var _uploaded_gd_flags := PackedByteArray()

var _mm_nodes: Array[MultiMeshInstance3D] = []
var _mm_res: Array[MultiMesh] = []
var _mm_rids: Array[RID] = []
var _mm_fungal_node: MultiMeshInstance3D = null
var _mm_fungal_res: MultiMesh = null
var _mm_fungal_rid: RID
var _fungal_buf := PackedFloat32Array()
var _mm_ice_spire_node: MultiMeshInstance3D = null
var _mm_ice_spire_res: MultiMesh = null
var _mm_ice_spire_rid: RID
var _ice_spire_buf := PackedFloat32Array()
var _solid_split_buf := PackedFloat32Array()
var _fungal_cap: int = 0
var _last_fungal_count: int = 0
var _ice_spire_cap: int = 0
var _last_ice_spire_count: int = 0
var _last_solid_vis_count: int = 0
var _buffers: Array[PackedFloat32Array] = []
var _v4_buffers: Array[PackedVector4Array] = []
var _caps := PackedInt32Array()
var _initial_caps := PackedInt32Array()
var _lights_buf := PackedFloat32Array()
var _counts := PackedInt32Array()
var _last_counts := PackedInt32Array()
var _last_shake := 0.0
var _last_total := 0
var _last_cam_pos := Vector3(INF, INF, INF)
var _state_dirty := true
var _has_visible_state := false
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
	_uploaded_native_flags.clear()
	_uploaded_gd_flags.clear()
	_arena_colliders_buf = PackedFloat32Array()
	_intel_state_buf = PackedFloat32Array()

func _clear_backends_and_visuals() -> void:
	if _native != null:
		_native.call("clear_instances")
	if _sim_gd != null:
		_sim_gd.clear_instances()
	_last_shake = 0.0
	_last_total = 0
	_state_dirty = true
	_has_visible_state = false
	if _last_counts.size() == SCHEMA.BATCH_COUNT:
		_last_counts.fill(0)
	_last_fungal_count = 0
	_last_ice_spire_count = 0
	_last_solid_vis_count = 0
	for bi in _mm_res.size():
		var mm := _mm_res[bi]
		if mm != null:
			mm.visible_instance_count = 0
	if _mm_fungal_res != null:
		_mm_fungal_res.visible_instance_count = 0
	if _use_compact_caps and _fungal_cap > 32:
		_resize_fungal_batch(16)
	if _mm_ice_spire_res != null:
		_mm_ice_spire_res.visible_instance_count = 0
	if _use_compact_caps and _ice_spire_cap > 32:
		_resize_ice_spire_batch(16)
	for ol in _light_nodes:
		if is_instance_valid(ol) and ol.visible:
			ol.visible = false
	# On Web / compact mode, reclaim oversized GPU buffers when clearing all effects
	# so returning from stress mode to single-FX mode drops upload bandwidth back to ~76 KB/frame.
	if _use_compact_caps and _initial_caps.size() == SCHEMA.BATCH_COUNT and _caps.size() == SCHEMA.BATCH_COUNT:
		for bi in SCHEMA.BATCH_COUNT:
			var init_c: int = _initial_caps[bi]
			if _caps[bi] > init_c * 2:
				_resize_batch(bi, init_c)

func _is_default_desktop_caps() -> bool:
	if batch_capacities.is_empty():
		return true
	if batch_capacities.size() != SCHEMA.BATCH_COUNT:
		return false
	for bi in SCHEMA.BATCH_COUNT:
		if batch_capacities[bi] != _DESKTOP_DEFAULT_CAPS[bi]:
			return false
	return true

func _resize_batch(bi: int, new_cap: int) -> void:
	_caps[bi] = new_cap
	var new_buf := PackedFloat32Array()
	new_buf.resize(new_cap * SCHEMA.INSTANCE_STRIDE)
	_buffers[bi] = new_buf
	if bi < _v4_buffers.size():
		var new_v4 := PackedVector4Array()
		new_v4.resize(new_cap * 5)
		_v4_buffers[bi] = new_v4
	if bi < _mm_res.size() and _mm_res[bi] != null:
		_mm_res[bi].instance_count = new_cap
		_mm_res[bi].visible_instance_count = 0
		_mm_rids[bi] = _mm_res[bi].get_rid()
		if bi == SCHEMA.BATCH_SHELL_SOLID:
			_last_solid_vis_count = 0
			_solid_split_buf = PackedFloat32Array()
	_state_dirty = true


func _resize_fungal_batch(new_cap: int) -> void:
	_fungal_cap = maxi(16, new_cap)
	_fungal_buf = PackedFloat32Array()
	_fungal_buf.resize(_fungal_cap * SCHEMA.INSTANCE_STRIDE)
	if _mm_fungal_res != null:
		_mm_fungal_res.instance_count = _fungal_cap
		_mm_fungal_res.visible_instance_count = 0
		_mm_fungal_rid = _mm_fungal_res.get_rid()
	_last_fungal_count = 0
	_state_dirty = true


func _resize_ice_spire_batch(new_cap: int) -> void:
	_ice_spire_cap = maxi(16, new_cap)
	_ice_spire_buf = PackedFloat32Array()
	_ice_spire_buf.resize(_ice_spire_cap * SCHEMA.INSTANCE_STRIDE)
	if _mm_ice_spire_res != null:
		_mm_ice_spire_res.instance_count = _ice_spire_cap
		_mm_ice_spire_res.visible_instance_count = 0
		_mm_ice_spire_rid = _mm_ice_spire_res.get_rid()
	_last_ice_spire_count = 0
	_state_dirty = true

static func _next_pow2_cap(needed: int, cur_cap: int) -> int:
	var cap := maxi(cur_cap * 2, 16)
	while cap < needed and cap < 65536:
		cap *= 2
	return mini(65536, cap)

func _ensure_init() -> void:
	if _initialized:
		return
	_initialized = true

	var will_use_native := use_native and OS.get_environment("PFX3D_NO_NATIVE").is_empty() and ClassDB.class_exists(&"Pixelfx3DNative")
	_use_compact_caps = OS.has_feature("web") or not OS.get_environment("PFX3D_COMPACT_CAPS").is_empty() or not will_use_native
	_caps.resize(SCHEMA.BATCH_COUNT)
	_initial_caps.resize(SCHEMA.BATCH_COUNT)
	var use_web_defaults := _use_compact_caps and _is_default_desktop_caps()
	for bi in SCHEMA.BATCH_COUNT:
		var c: int
		if use_web_defaults:
			c = _WEB_DEFAULT_CAPS[bi]
		elif bi < batch_capacities.size() and batch_capacities[bi] > 0:
			c = batch_capacities[bi]
		else:
			c = _DESKTOP_DEFAULT_CAPS[bi]
		_caps[bi] = c
		_initial_caps[bi] = c

	_buffers.resize(SCHEMA.BATCH_COUNT)
	_v4_buffers.resize(SCHEMA.BATCH_COUNT)
	for bi in SCHEMA.BATCH_COUNT:
		var buf := PackedFloat32Array()
		buf.resize(_caps[bi] * SCHEMA.INSTANCE_STRIDE)
		_buffers[bi] = buf
		var v4b := PackedVector4Array()
		v4b.resize(_caps[bi] * 5)
		_v4_buffers[bi] = v4b

	_lights_buf.resize(SCHEMA.MAX_LIGHTS * SCHEMA.LIGHT_STRIDE + 1)
	_lights_buf.fill(0.0)
	_counts.resize(SCHEMA.BATCH_COUNT + 1)
	_counts.fill(0)
	_last_counts.resize(SCHEMA.BATCH_COUNT)
	_last_counts.fill(0)
	_has_visible_state = false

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

	var fungal_big_aabb := AABB(Vector3(-500.0, -500.0, -500.0), Vector3(1000.0, 1000.0, 1000.0))
	if is_instance_valid(_mm_fungal_node) and _mm_fungal_res != null:
		if _fungal_cap < 16:
			_resize_fungal_batch(16)
		else:
			_mm_fungal_res.visible_instance_count = 0
			_mm_fungal_rid = _mm_fungal_res.get_rid()
		_mm_fungal_node.top_level = true
	else:
		if is_instance_valid(_mm_fungal_node):
			_mm_fungal_node.queue_free()
		_fungal_cap = 16
		_fungal_buf = PackedFloat32Array()
		_fungal_buf.resize(_fungal_cap * SCHEMA.INSTANCE_STRIDE)
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.use_colors = true
		fmm.use_custom_data = true
		fmm.mesh = MESHES.toadstool_mesh()
		fmm.instance_count = _fungal_cap
		fmm.visible_instance_count = 0

		var fmmi := MultiMeshInstance3D.new()
		fmmi.name = "Batch4b_FungalSolid"
		fmmi.top_level = true
		fmmi.multimesh = fmm
		fmmi.material_override = SHADERS.create_fungal_material()
		fmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmmi.extra_cull_margin = 1000.0
		fmmi.custom_aabb = fungal_big_aabb
		add_child(fmmi)

		_mm_fungal_res = fmm
		_mm_fungal_rid = fmm.get_rid()
		_mm_fungal_node = fmmi
	if is_instance_valid(_mm_ice_spire_node) and _mm_ice_spire_res != null:
		if _ice_spire_cap < 16:
			_resize_ice_spire_batch(16)
		else:
			_mm_ice_spire_res.visible_instance_count = 0
			_mm_ice_spire_rid = _mm_ice_spire_res.get_rid()
		_mm_ice_spire_node.top_level = true
	else:
		if is_instance_valid(_mm_ice_spire_node):
			_mm_ice_spire_node.queue_free()
		_ice_spire_cap = 16
		_ice_spire_buf = PackedFloat32Array()
		_ice_spire_buf.resize(_ice_spire_cap * SCHEMA.INSTANCE_STRIDE)
		var imm := MultiMesh.new()
		imm.transform_format = MultiMesh.TRANSFORM_3D
		imm.use_colors = true
		imm.use_custom_data = true
		imm.mesh = MESHES.ice_spire_mesh()
		imm.instance_count = _ice_spire_cap
		imm.visible_instance_count = 0

		var immi := MultiMeshInstance3D.new()
		immi.name = "Batch4c_IceSpireSolid"
		immi.top_level = true
		immi.multimesh = imm
		immi.material_override = SHADERS.create_ice_spire_material()
		immi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		immi.extra_cull_margin = 1000.0
		immi.custom_aabb = fungal_big_aabb
		add_child(immi)

		_mm_ice_spire_res = imm
		_mm_ice_spire_rid = imm.get_rid()
		_mm_ice_spire_node = immi
	_last_fungal_count = 0
	_last_ice_spire_count = 0
	_last_solid_vis_count = 0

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
				_native.call("clear_recipes")
				_uploaded_native_flags.clear()
		if _native != null:
			_using_native = true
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
		_uploaded_gd_flags.clear()
	if _arena_colliders_buf.is_empty():
		_sim_gd.clear_colliders()
	else:
		_sim_gd.set_colliders(_arena_colliders_buf)
	if _intel_state_buf.is_empty():
		_sim_gd.clear_intel_state()
	else:
		_sim_gd.set_intel_state(_intel_state_buf)

func _ensure_recipe_uploaded(idx: int, effect_id: String) -> bool:
	if _using_native:
		if idx < _uploaded_native_flags.size() and _uploaded_native_flags[idx] != 0:
			return true
		var bc := LIB.bytecode_of(effect_id)
		if bc.is_empty():
			return false
		_native.call("register_recipe", idx, bc)
		if idx >= _uploaded_native_flags.size():
			_uploaded_native_flags.resize(maxi(idx + 1, LIB.ids().size()))
		_uploaded_native_flags[idx] = 1
		return true

	if idx < _uploaded_gd_flags.size() and _uploaded_gd_flags[idx] != 0:
		return true
	var bc_gd := LIB.bytecode_of(effect_id)
	if bc_gd.is_empty():
		return false
	_sim_gd.register_recipe(idx, bc_gd)
	if idx >= _uploaded_gd_flags.size():
		_uploaded_gd_flags.resize(maxi(idx + 1, LIB.ids().size()))
	_uploaded_gd_flags[idx] = 1
	return true

func _backend() -> Object:
	_ensure_init()
	return _native if _using_native else _sim_gd

func reload_recipes() -> void:
	_ensure_init()
	LIB.reload()
	_uploaded_native_flags.clear()
	_uploaded_gd_flags.clear()
	if _native != null:
		_native.call("clear_recipes")
	if _sim_gd != null:
		_sim_gd.clear_recipes()

func is_using_native() -> bool:
	_ensure_init()
	return _using_native

func active_count() -> int:
	_ensure_init()
	if _using_native:
		return int(_native.call("active_count"))
	return _sim_gd.active_count()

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

func get_batch_capacities() -> PackedInt32Array:
	_ensure_init()
	return _caps.duplicate()

func is_fx_done(handle: int) -> bool:
	if handle < 0 or not _initialized:
		return true
	if _using_native:
		return true if _native == null else bool(_native.call("is_instance_done", handle))
	return true if _sim_gd == null else _sim_gd.is_instance_done(handle)

func spawn(
	effect_id: String,
	pos := Vector3.ZERO,
	yaw := 0.0,
	fx_scale := 1.0,
	speed := 1.0,
	fx_seed := 0,
	palette: Array = []
) -> int:
	_ensure_init()
	var idx := LIB.recipe_index_of(effect_id)
	if idx < 0:
		LIB.reload()
		_uploaded_native_flags.clear()
		_uploaded_gd_flags.clear()
		if _native != null:
			_native.call("clear_recipes")
		if _sim_gd != null:
			_sim_gd.clear_recipes()
		idx = LIB.recipe_index_of(effect_id)
		if idx < 0:
			push_warning("Pixelfx3DManager: unknown effect_id '%s'" % effect_id)
			return -1
	if not _ensure_recipe_uploaded(idx, effect_id):
		return -1

	_state_dirty = true
	var pal_buf := _pack_palette(palette)
	if _using_native:
		return int(_native.call(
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
	return _sim_gd.spawn_instance(
		idx,
		pos.x,
		pos.y,
		pos.z,
		yaw,
		fx_scale,
		speed,
		fx_seed,
		pal_buf
	)

func set_fx_transform(handle: int, pos: Vector3, yaw: float, fx_scale := 1.0) -> void:
	if handle < 0 or not _initialized:
		return
	_state_dirty = true
	if _using_native:
		if _native != null:
			_native.call("set_instance_transform", handle, pos.x, pos.y, pos.z, yaw, fx_scale)
	elif _sim_gd != null:
		_sim_gd.set_instance_transform(handle, pos.x, pos.y, pos.z, yaw, fx_scale)

func set_fx_time(handle: int, t: float, playing := true) -> void:
	if handle < 0 or not _initialized:
		return
	_state_dirty = true
	if _using_native:
		if _native != null:
			_native.call("set_instance_time", handle, t, playing)
	elif _sim_gd != null:
		_sim_gd.set_instance_time(handle, t, playing)

func despawn(handle: int) -> void:
	if handle < 0 or not _initialized:
		return
	_state_dirty = true
	if _using_native:
		if _native != null:
			_native.call("despawn_instance", handle)
	elif _sim_gd != null:
		_sim_gd.despawn_instance(handle)

func clear_all() -> void:
	_ensure_init()
	_clear_backends_and_visuals()

func set_arena_colliders(data: PackedFloat32Array) -> void:
	_state_dirty = true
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
	_state_dirty = true
	_arena_colliders_buf = PackedFloat32Array()
	if _native != null and _native.has_method("clear_colliders"):
		_native.call("clear_colliders")
	if _sim_gd != null:
		_sim_gd.clear_colliders()

func set_intel_state(data: PackedFloat32Array) -> void:
	_state_dirty = true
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
	_state_dirty = true
	_intel_state_buf = PackedFloat32Array()
	if _native != null and _native.has_method("clear_intel_state"):
		_native.call("clear_intel_state")
	if _sim_gd != null:
		_sim_gd.clear_intel_state()

func step(dt: float, cam_pos := Vector3(0.0, 3.0, 6.0)) -> int:
	_ensure_init()

	if dt == 0.0 and not _state_dirty and cam_pos == _last_cam_pos:
		return _last_total

	var total := 0
	var used_v4 := false
	if not _using_native:
		if _sim_gd.active_count() == 0 and not _has_visible_state:
			_state_dirty = false
			_last_cam_pos = cam_pos
			_last_total = 0
			return 0
		used_v4 = true
		_counts.fill(0)
		_lights_buf[64] = 0.0
		total = _sim_gd.step_and_pack_v4(
			dt,
			cam_pos.x,
			cam_pos.y,
			cam_pos.z,
			_v4_buffers[0],
			_v4_buffers[1],
			_v4_buffers[2],
			_v4_buffers[3],
			_v4_buffers[4],
			_v4_buffers[5],
			_v4_buffers[6],
			_lights_buf,
			_counts
		)
		# One-shot dynamic growth BEFORE GPU upload using exact needed counts from sim_gd:
		# grows directly to next power-of-2 in a single allocation + single dt=0.0 re-pack.
		if _sim_gd.has_overflow():
			var needed := _sim_gd.get_needed_counts()
			var grew := false
			for bi in SCHEMA.BATCH_COUNT:
				var need_c: int = needed[bi]
				var cap: int = _caps[bi]
				if need_c > cap and cap < 65536:
					_resize_batch(bi, _next_pow2_cap(need_c, cap))
					grew = true
			if grew:
				_counts.fill(0)
				_lights_buf[64] = 0.0
				total = _sim_gd.step_and_pack_v4(
					0.0,
					cam_pos.x,
					cam_pos.y,
					cam_pos.z,
					_v4_buffers[0],
					_v4_buffers[1],
					_v4_buffers[2],
					_v4_buffers[3],
					_v4_buffers[4],
					_v4_buffers[5],
					_v4_buffers[6],
					_lights_buf,
					_counts
				)
	else:
		_counts.fill(0)
		_lights_buf[64] = 0.0
		total = int(_native.call(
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
		var grow_iters := 0
		while grow_iters < 14:
			var grew := false
			for bi in SCHEMA.BATCH_COUNT:
				var raw_count: int = _counts[bi]
				var cap: int = _caps[bi]
				if raw_count >= cap and cap < 65536:
					_resize_batch(bi, mini(65536, cap * 2))
					grew = true
			if not grew:
				break
			grow_iters += 1
			_counts.fill(0)
			_lights_buf[64] = 0.0
			total = int(_native.call(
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
		var prev_count: int = _last_counts[bi]
		_last_counts[bi] = count
		var rid: RID = _mm_rids[bi]
		if not rid.is_valid():
			continue
		if bi == SCHEMA.BATCH_SHELL_SOLID:
			if count == 0:
				if _last_solid_vis_count != 0:
					_mm_res[bi].visible_instance_count = 0
					_last_solid_vis_count = 0
				if _last_fungal_count != 0 and _mm_fungal_res != null:
					_mm_fungal_res.visible_instance_count = 0
					_last_fungal_count = 0
				if _last_ice_spire_count != 0 and _mm_ice_spire_res != null:
					_mm_ice_spire_res.visible_instance_count = 0
					_last_ice_spire_count = 0
				continue
			if used_v4:
				_buffers[bi] = _v4_buffers[bi].to_byte_array().to_float32_array()
			var sbuf: PackedFloat32Array = _buffers[bi]
			var stride := SCHEMA.INSTANCE_STRIDE
			var fungal_n := 0
			var ice_spire_n := 0
			for si in count:
				var st := sbuf[si * stride + 17]
				if st > 4.5 and st < 5.5:
					fungal_n += 1
				elif st > 5.5 and st < 6.5:
					ice_spire_n += 1
			if fungal_n == 0 and ice_spire_n == 0:
				RenderingServer.multimesh_set_buffer(rid, sbuf)
				if count != _last_solid_vis_count:
					_mm_res[bi].visible_instance_count = count
					_last_solid_vis_count = count
				if _last_fungal_count != 0 and _mm_fungal_res != null:
					_mm_fungal_res.visible_instance_count = 0
					_last_fungal_count = 0
				if _last_ice_spire_count != 0 and _mm_ice_spire_res != null:
					_mm_ice_spire_res.visible_instance_count = 0
					_last_ice_spire_count = 0
			else:
				if fungal_n > _fungal_cap:
					_resize_fungal_batch(_next_pow2_cap(fungal_n, _fungal_cap))
				if ice_spire_n > _ice_spire_cap:
					_resize_ice_spire_batch(_next_pow2_cap(ice_spire_n, _ice_spire_cap))
				var need_s_floats := cap * stride
				if _solid_split_buf.size() != need_s_floats:
					_solid_split_buf.resize(need_s_floats)
				var solid_n := 0
				var f_idx := 0
				var i_idx := 0
				for si in count:
					var src_o := si * stride
					var st := sbuf[src_o + 17]
					if st > 4.5 and st < 5.5:
						var dst_f := f_idx * stride
						for k in stride:
							_fungal_buf[dst_f + k] = sbuf[src_o + k]
						f_idx += 1
					elif st > 5.5 and st < 6.5:
						var dst_i := i_idx * stride
						for k in stride:
							_ice_spire_buf[dst_i + k] = sbuf[src_o + k]
						i_idx += 1
					else:
						var dst_s := solid_n * stride
						for k in stride:
							_solid_split_buf[dst_s + k] = sbuf[src_o + k]
						solid_n += 1
				if solid_n > 0:
					RenderingServer.multimesh_set_buffer(rid, _solid_split_buf)
				if solid_n != _last_solid_vis_count:
					_mm_res[bi].visible_instance_count = solid_n
					_last_solid_vis_count = solid_n
				if fungal_n > 0 and _mm_fungal_rid.is_valid():
					RenderingServer.multimesh_set_buffer(_mm_fungal_rid, _fungal_buf)
				if fungal_n != _last_fungal_count and _mm_fungal_res != null:
					_mm_fungal_res.visible_instance_count = fungal_n
					_last_fungal_count = fungal_n
				if ice_spire_n > 0 and _mm_ice_spire_rid.is_valid():
					RenderingServer.multimesh_set_buffer(_mm_ice_spire_rid, _ice_spire_buf)
				if ice_spire_n != _last_ice_spire_count and _mm_ice_spire_res != null:
					_mm_ice_spire_res.visible_instance_count = ice_spire_n
					_last_ice_spire_count = ice_spire_n
			continue
		if count > 0:
			if used_v4:
				_buffers[bi] = _v4_buffers[bi].to_byte_array().to_float32_array()
			RenderingServer.multimesh_set_buffer(rid, _buffers[bi])
		if count != prev_count:
			_mm_res[bi].visible_instance_count = count

	var active_lights := clampi(_counts[7], 0, SCHEMA.MAX_LIGHTS) if _counts.size() >= 8 else SCHEMA.MAX_LIGHTS
	var any_light := false
	for li in SCHEMA.MAX_LIGHTS:
		var ol := _light_nodes[li]
		var o := li * SCHEMA.LIGHT_STRIDE
		var energy := _lights_buf[o + 6] if li < active_lights else 0.0
		if energy > 0.01:
			ol.position = Vector3(_lights_buf[o + 0], _lights_buf[o + 1], _lights_buf[o + 2])
			ol.light_color = Color(_lights_buf[o + 3], _lights_buf[o + 4], _lights_buf[o + 5], 1.0)
			ol.light_energy = energy
			ol.omni_range = maxf(0.5, _lights_buf[o + 7])
			if not ol.visible:
				ol.visible = true
			any_light = true
		elif ol.visible:
			ol.visible = false

	_last_shake = _lights_buf[64] if _lights_buf.size() >= 65 else 0.0
	_has_visible_state = (total > 0 or any_light or _last_shake > 0.0)
	_last_total = total
	_last_cam_pos = cam_pos
	_state_dirty = false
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
