class_name Pixelfx3DPlayer
extends Node3D

const LIB = preload("res://addons/pixelfx3d/core/library_3d.gd")
const MGR = preload("res://addons/pixelfx3d/manager_3d.gd")

signal finished

@export var effect_id: String = "":
	set(value):
		if effect_id == value:
			return
		effect_id = value
		if is_node_ready() and is_inside_tree():
			restart()

@export var playing := true:
	set(value):
		playing = value
		if not (is_node_ready() and is_inside_tree()):
			return
		if _mgr != null and is_instance_valid(_mgr) and _handle >= 0:
			_mgr.set_fx_time(_handle, _clock, playing)
		elif playing and not effect_id.is_empty():
			var start_t := 0.0 if _done_emitted else _clock
			_spawn_at(start_t, true)

@export var speed_scale := 1.0:
	set(value):
		if is_equal_approx(speed_scale, value):
			return
		speed_scale = value
		if is_node_ready() and is_inside_tree() and _handle >= 0 and not effect_id.is_empty():
			_spawn_at(_clock, playing)

@export var fx_scale := 1.0:
	set(value):
		if is_equal_approx(fx_scale, value):
			return
		fx_scale = value
		if is_node_ready() and is_inside_tree() and _mgr != null and is_instance_valid(_mgr) and _handle >= 0:
			var gscl := _world_scale()
			_mgr.set_fx_transform(_handle, global_position, global_rotation.y, gscl)
			_last_scale = gscl

@export var fx_seed := 0:
	set(value):
		if fx_seed == value:
			return
		fx_seed = value
		if is_node_ready() and is_inside_tree() and _handle >= 0 and not effect_id.is_empty():
			_spawn_at(_clock, playing)

@export var palette: PackedStringArray = []:
	set(value):
		palette = value
		if is_node_ready() and is_inside_tree() and _handle >= 0 and not effect_id.is_empty():
			_spawn_at(_clock, playing)

var _mgr: MGR = null
var _owns_manager := false
var _handle := -1
var _clock := 0.0
var _done_emitted := false
var _last_pos := Vector3.INF
var _last_yaw := NAN
var _last_scale := -1.0

func _enter_tree() -> void:
	if is_node_ready() and not effect_id.is_empty() and _handle < 0 and playing:
		var start_t := 0.0 if _done_emitted else _clock
		_spawn_at(start_t, true)

func _ready() -> void:
	_resolve_manager()
	if not effect_id.is_empty():
		restart()

func _world_scale() -> float:
	return fx_scale * ((global_basis.x.length() + global_basis.y.length() + global_basis.z.length()) / 3.0)

func _process(delta: float) -> void:
	if _mgr == null or not is_instance_valid(_mgr) or _handle < 0:
		return
	var gpos := global_position
	var gyaw := global_rotation.y
	var gscl := _world_scale()
	if gpos != _last_pos or gyaw != _last_yaw or not is_equal_approx(gscl, _last_scale):
		_mgr.set_fx_transform(_handle, gpos, gyaw, gscl)
		_last_pos = gpos
		_last_yaw = gyaw
		_last_scale = gscl

	if playing:
		_clock += delta * speed_scale
		if not _done_emitted and _mgr.is_fx_done(_handle):
			_done_emitted = true
			_handle = -1
			finished.emit()

func _exit_tree() -> void:
	if _mgr != null and is_instance_valid(_mgr) and _handle >= 0:
		_mgr.despawn(_handle)
	_handle = -1
	if _owns_manager and _mgr != null and is_instance_valid(_mgr):
		_mgr.queue_free()
	_mgr = null
	_owns_manager = false

func _spawn_at(t: float, play: bool) -> void:
	if not is_inside_tree():
		return
	_resolve_manager()
	if _mgr == null:
		return
	if _handle >= 0:
		_mgr.despawn(_handle)
		_handle = -1
	_clock = maxf(0.0, t)
	_done_emitted = false
	if effect_id.is_empty():
		return
	var pal_arr: Array = []
	for s in palette:
		pal_arr.append(s)
	var gscl := _world_scale()
	_handle = _mgr.spawn(effect_id, global_position, global_rotation.y, gscl, speed_scale, fx_seed, pal_arr)
	_last_pos = global_position
	_last_yaw = global_rotation.y
	_last_scale = gscl
	if _handle >= 0 and (_clock > 0.0 or not play):
		_mgr.set_fx_time(_handle, _clock, play)

func restart() -> void:
	_spawn_at(0.0, playing)

func stop() -> void:
	playing = false
	_clock = 0.0
	_done_emitted = false
	if _mgr != null and is_instance_valid(_mgr) and _handle >= 0:
		_mgr.despawn(_handle)
		_handle = -1

func seek(t: float) -> void:
	_clock = maxf(0.0, t)
	_done_emitted = false
	if not is_inside_tree():
		return
	if _mgr != null and is_instance_valid(_mgr) and _handle >= 0:
		_mgr.set_fx_time(_handle, _clock, playing)
	elif not effect_id.is_empty():
		_spawn_at(_clock, playing)

func meta() -> Dictionary:
	if effect_id.is_empty():
		return {}
	return LIB.meta_of(effect_id)

func _resolve_manager() -> void:
	if _mgr != null and is_instance_valid(_mgr):
		return
	var p := get_parent()
	while p != null:
		if p is MGR:
			_mgr = p
			_owns_manager = false
			return
		p = p.get_parent()
	var tree := get_tree()
	if tree != null:
		var grouped := tree.get_first_node_in_group("pixelfx3d_manager")
		if grouped is MGR:
			_mgr = grouped
			_owns_manager = false
			return
	_mgr = MGR.new()
	_mgr.name = "LocalPixelfx3DManager"
	_owns_manager = true
	add_child(_mgr)
