extends Node3D

const S = preload("res://addons/pixelfx3d/core/schema.gd")
const SHADERS = preload("res://addons/pixelfx3d/core/shaders_3d.gd")

const MANAGER_PATH := "res://addons/pixelfx3d/manager_3d.gd"
const LIB_PATH := "res://addons/pixelfx3d/core/library_3d.gd"
const MESHES_PATH := "res://addons/pixelfx3d/core/meshes_3d.gd"
const ACT3D_PATH := "res://addons/pixelfx3d/core/act_3d.gd"
const PHYSICS3D_PATH := "res://addons/pixelfx3d/core/physics_3d.gd"
const INTEL3D_PATH := "res://addons/pixelfx3d/core/particle_intel_3d.gd"
const DECLIP3D_PATH := "res://addons/pixelfx3d/core/declip_3d.gd"

const ERDTREE_ANG := -1.46
const ERDTREE_DIST := 114.0
const TRAIL_CAP := 28
const TRAIL_MAX_AGE := 0.22
const GHOST_POOL_SIZE := 4
const BASE_CAM_FOV := 40.0
const STRESS_CAM_FOV := 52.0
const HIT_STOP_WALL_CAP := 0.18
const COLLIDER_STRIDE := 8
const MAX_SCENE_COLLIDERS := 32
const SHIELD_LOCAL_CENTER_CASTER := Vector3(-0.072, -0.025, -0.105)
const SHIELD_LOCAL_CENTER_ENEMY := Vector3(-0.072, -0.025, -0.118)
const SHIELD_LOCAL_NORMAL_RAW := Vector3(0.42, 0.05, -0.905)
const SHIELD_LOCAL_UP_RAW := Vector3(0.04, 1.0, 0.04)
const SHIELD_HALF_EXTENTS := Vector3(0.32, 0.44, 0.08)
const SHIELD_DISC_RADIUS := 0.48


class _MeshBatcher:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	var use_colors: bool = false

	func add_mesh(mesh: Mesh, xf: Transform3D, vcol: Color = Color(1.0, 1.0, 1.0, 1.0), write_color: bool = false) -> void:
		if mesh == null:
			return
		if write_color:
			use_colors = true
		var n_basis := xf.basis.inverse().transposed()
		for s_idx in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s_idx)
			if arrays.is_empty():
				continue
			var v_in: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var vc := v_in.size()
			if vc == 0:
				continue
			var n_raw = arrays[Mesh.ARRAY_NORMAL]
			var n_in: PackedVector3Array = n_raw if n_raw is PackedVector3Array else PackedVector3Array()
			var uv_raw = arrays[Mesh.ARRAY_TEX_UV]
			var uv_in: PackedVector2Array = uv_raw if uv_raw is PackedVector2Array else PackedVector2Array()
			var i_raw = arrays[Mesh.ARRAY_INDEX]
			var i_in: PackedInt32Array = i_raw if i_raw is PackedInt32Array else PackedInt32Array()
			var has_n := n_in.size() == vc
			var has_uv := uv_in.size() == vc
			var base_v := verts.size()
			verts.resize(base_v + vc)
			norms.resize(base_v + vc)
			uvs.resize(base_v + vc)
			if use_colors:
				colors.resize(base_v + vc)
			for k in vc:
				verts[base_v + k] = xf * v_in[k]
				norms[base_v + k] = (n_basis * n_in[k]).normalized() if has_n else Vector3.UP
				uvs[base_v + k] = uv_in[k] if has_uv else Vector2.ZERO
				if use_colors:
					colors[base_v + k] = vcol
			if i_in.size() > 0:
				var ic := i_in.size()
				var base_i := indices.size()
				indices.resize(base_i + ic)
				for k in ic:
					indices[base_i + k] = base_v + i_in[k]
			else:
				var base_i := indices.size()
				indices.resize(base_i + vc)
				for k in vc:
					indices[base_i + k] = base_v + k

	func build(node_name: String, mat: Material, cast_shadow: GeometryInstance3D.ShadowCastingSetting) -> MeshInstance3D:
		if verts.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		if use_colors and colors.size() == verts.size():
			arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = am
		mi.material_override = mat
		mi.cast_shadow = cast_shadow
		return mi


class WeaponTrail:
	var mi: MeshInstance3D = null
	var mesh: ImmediateMesh = null
	var mat: Material = null
	var base_pts: PackedVector3Array = PackedVector3Array()
	var tip_pts: PackedVector3Array = PackedVector3Array()
	var ages: PackedFloat32Array = PackedFloat32Array()
	var head: int = -1
	var count: int = 0
	var fade: float = 0.0
	var was_on: bool = false
	var col: Color = Color(1.0, 0.72, 0.28, 1.0)
	var core: Color = Color(1.0, 0.96, 0.85, 1.0)
	var strength: float = 1.0

	func init_buffers(cap: int) -> void:
		base_pts.resize(cap)
		tip_pts.resize(cap)
		ages.resize(cap)
		head = -1
		count = 0
		fade = 0.0
		was_on = false

	func clear() -> void:
		head = -1
		count = 0
		fade = 0.0
		was_on = false
		if mesh != null:
			mesh.clear_surfaces()
		if is_instance_valid(mi):
			mi.visible = false

var _manager = null
var _lib = null
var _meshes_lib = null
var _act3d = null
var _phys3d = null
var _phys_enabled: bool = true
var _intel3d_script = null
var _intel3d = null
var _intel_enabled: bool = true
var _intel_last_stats: Dictionary = {}
var _intel_profile_id: int = 0
var _declip3d = null
var _declip_enabled: bool = true
var _arena_root: Node3D = null
var _arena_colliders: Dictionary = {
	"floor_y": 0.0,
	"arena_radius": 30.0,
	"pillars": [],
	"braziers": [],
	"drums": [],
	"boxes": [],
}
var _packed_scene_colliders: PackedFloat32Array = PackedFloat32Array()
var _phys_cam_pos_offset: Vector3 = Vector3.ZERO
var _phys_cam_look_offset: Vector3 = Vector3.ZERO
var _phys_cam_roll: float = 0.0
var _phys_cam_fov_kick: float = 0.0
var _phys_last_stats: Dictionary = {}
var _prev_caster_pos: Vector3 = Vector3.ZERO
var _prev_enemy_pos: Vector3 = Vector3(3.2, 0.0, 0.0)
var _prev_caster_blade_base: Vector3 = Vector3.ZERO
var _prev_caster_blade_tip: Vector3 = Vector3.ZERO
var _prev_enemy_blade_base: Vector3 = Vector3.ZERO
var _prev_enemy_blade_tip: Vector3 = Vector3.ZERO
var _has_prev_knight_pos: bool = false
var _shield_local_normal: Vector3 = Vector3(0.42, 0.05, -0.905)
var _shield_local_up: Vector3 = Vector3.UP
var _shield_local_right: Vector3 = Vector3.RIGHT
var _ids: Array[String] = []
var _categories: Array[String] = []
var _cur_idx: int = 0
var _cur_handle: int = -1
var _stress_mode: bool = false
var _stress_slots: Array[Dictionary] = []
var _brazier_lights: Array[Dictionary] = []

var _caster_root: Node3D = null
var _enemy_root: Node3D = null
var _caster_knight: Node3D = null
var _enemy_knight: Node3D = null
var _caster_base_pos: Vector3 = Vector3(0.0, 0.0, 0.0)
var _enemy_base_pos: Vector3 = Vector3(3.2, 0.0, 0.0)
var _cur_fx_id: String = ""
var _cur_fx_cat: String = ""
var _cur_meta: Dictionary = {}
var _cur_act_name: String = ""
var _cur_hit_time: float = -1.0
var _cur_fx_elapsed: float = 0.0

var _caster_trail: WeaponTrail = null
var _enemy_trail: WeaponTrail = null
var _tmp_blade_base: Vector3 = Vector3.ZERO
var _tmp_blade_tip: Vector3 = Vector3.ZERO

var _ghost_nodes: Array[MeshInstance3D] = []
var _ghost_mats: Array[Material] = []
var _ghost_mesh_caster: Mesh = null
var _ghost_mesh_enemy: Mesh = null

var _cam: Camera3D
var _cam_yaw: float = 0.42
var _cam_pitch: float = 0.28
var _cam_dist: float = 7.4
var _cam_target: Vector3 = Vector3(1.1, 1.15, 0.0)
var _cam_yaw_goal: float = 0.42
var _cam_pitch_goal: float = 0.28
var _cam_dist_goal: float = 7.4
var _cam_target_goal: Vector3 = Vector3(1.1, 1.15, 0.0)
var _cam_yaw_vel: float = 0.0
var _cam_pitch_vel: float = 0.0
var _cam_preset: String = "default"
var _cam_turntable: bool = false
var _dragging: bool = false
var _panning: bool = false
var _mouse_down_pos: Vector2 = Vector2.ZERO
var _mouse_down_ms: int = 0
var _mouse_moved: bool = false
var _last_click_ms: int = 0
var _last_click_pos: Vector2 = Vector2.ZERO
var _last_hover_pos: Vector2 = Vector2.ZERO
var _has_hover: bool = false
var _cast_mode: bool = false
var _user_cast_handles: Array[int] = []
var _cast_reticle: Node3D = null
var _cast_reticle_mat: StandardMaterial3D = null
var _cast_reticle_pos: Vector3 = Vector3.ZERO
var _cast_reticle_valid: bool = false
var _cast_reticle_pulse: float = 0.0
var _hud_user_hidden: bool = false
var _hud_scrubber: HSlider = null
var _hud_time_lbl: Label = null
var _hud_scrub_syncing: bool = false
var _touch_points: Dictionary = {}
var _touch_prev_pinch: float = 0.0
var _touch_prev_mid: Vector2 = Vector2.ZERO
var _touch_down_pos: Vector2 = Vector2.ZERO
var _touch_down_ms: int = 0
var _touch_moved: bool = false
var _last_tap_ms: int = 0
var _last_tap_pos: Vector2 = Vector2.ZERO

var _act_cam_enabled: bool = true
var _act_cam_dolly: float = 0.0
var _act_cam_fov_delta: float = 0.0
var _act_cam_kick: Vector3 = Vector3.ZERO
var _act_cam_target_off: Vector3 = Vector3.ZERO

var _hit_stop_id: int = -1
var _hit_stop_wall_timer: float = 0.0
var _in_hit_stop: bool = false
var _prev_hs_active: bool = false
var _prev_hs_scale: float = 1.0
var _prev_hs_id: int = -1

var _hud_layer: CanvasLayer
var _hud_panel: PanelContainer
var _hud_title: Label
var _hud_meta: Label
var _hud_stats: Label
var _hud_controls: Label
var _hud_controls_bar: PanelContainer

var _fps_smooth: float = 60.0
var _frame_ms_smooth: float = 16.6
var _sim_ms_smooth: float = 0.0
var _phys_ms_smooth: float = 0.0
var _intel_ms_smooth: float = 0.0
var _cpu_ms_smooth: float = 0.0
var _hud_timer: float = 0.0
var _cur_pal_name: String = ""
var _js_win = null
var _gothic_stone_shader: Shader = null
var _cloud_sea_shader: Shader = null
var _static_arena_colliders: PackedFloat32Array = PackedFloat32Array()
var _last_static_collider_off: int = -1
var _colliders_cleared: bool = false
var _intel_cleared: bool = false
var _caster_phys_info: Dictionary = {}
var _enemy_phys_info: Dictionary = {}
var _brazier_accum: float = 0.0
var _web_poll_accum: float = 0.0
var _vp_aspect: float = 16.0 / 9.0
var _any_ghost_visible: bool = false
var _web_stone_detail_batch: _MeshBatcher = null
var _web_stone_detail_mat: ShaderMaterial = null
var _replay_timer: float = 0.0
var _cur_duration: float = 1.0
var _cur_loop: bool = false
var _shake_phase: float = 0.0
var _env_time: float = 0.0

var _capture_mode: bool = false
var _capture_dir: String = ""
var _capture_fx: Array[String] = []
var _capture_phases: Array[String] = []
var _capture_stress: bool = false
var _capture_no_hud: bool = false
var _capture_previews: bool = false
var _capture_range_start: int = 0
var _capture_range_end: int = -1

var _web_embed: bool = false
var _web_initial_fx: String = ""
var _web_initial_num: int = 0
var _web_playing: bool = true
var _web_speed: float = 1.0
var _web_seed: int = 0
var _web_knights: bool = true
var _web_palette: Array = []
var _web_stress: bool = false
var _web_cmd_seq: int = 0
var _has_synced_url: bool = false
var _last_synced_url: String = ""
var _last_synced_title: String = ""
var _share_toast_timer: float = 0.0
var _share_toast_text: String = ""
var _web_ui_mode: String = "auto"
var _web_mobile_ui: bool = false
var _web_catalog_pushed: bool = false
var _web_state_push_timer: float = 0.0
var _hud_prims_last: int = 0


func _ready() -> void:
	if OS.has_feature("web"):
		_js_win = JavaScriptBridge.get_interface("window")
	_init_shield_local_frame()
	_parse_cli_args()
	_parse_web_query()
	_load_act3d()
	_build_environment()
	_build_arena()
	_load_phys3d()
	_load_intel3d()
	_load_declip3d()
	_build_dummies()
	_build_weapon_trails()
	_build_ghost_pool()
	_build_cast_reticle()
	_apply_knights_visibility()
	_build_camera()
	_build_manager()
	_build_hud()
	_load_library()
	_is_web_cached = OS.has_feature("web")
	var vp := get_viewport()
	if vp != null:
		if _is_web_cached and not _capture_mode:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 0.85
		var vp_sz := vp.get_visible_rect().size
		if vp_sz.x > 1.0 and vp_sz.y > 1.0:
			_vp_aspect = vp_sz.x / vp_sz.y
		if not vp.size_changed.is_connected(_on_viewport_resized):
			vp.size_changed.connect(_on_viewport_resized)
	_refresh_web_mobile_ui()

	if _capture_mode:
		_run_capture_sequence()
	elif _web_stress:
		if not _ids.is_empty() and (not _web_initial_fx.is_empty() or (_web_initial_num >= 1 and _web_initial_num <= _ids.size())):
			var init_idx := _resolve_web_initial_index()
			_cur_idx = init_idx
			_cur_fx_id = _ids[init_idx]
			_cur_fx_cat = _cur_fx_id.get_slice("/", 0)
		_enter_stress_mode()
	else:
		if not _ids.is_empty():
			_play_index(_resolve_web_initial_index())


func _init_shield_local_frame() -> void:
	# Exact 1:1 Gothic Heater Shield frame from meshes_3d.gd _shield_frame()
	_shield_local_normal = SHIELD_LOCAL_NORMAL_RAW.normalized()
	_shield_local_up = (SHIELD_LOCAL_UP_RAW - _shield_local_normal * _shield_local_normal.dot(SHIELD_LOCAL_UP_RAW)).normalized()
	_shield_local_right = _shield_local_up.cross(_shield_local_normal).normalized()


func _load_act3d() -> void:
	if ResourceLoader.exists(ACT3D_PATH):
		_act3d = load(ACT3D_PATH)
	else:
		_act3d = null


func _load_phys3d() -> void:
	if ResourceLoader.exists(PHYSICS3D_PATH):
		var script = load(PHYSICS3D_PATH)
		if script != null:
			_phys3d = script.new()
			if _phys3d != null and is_instance_valid(_arena_root):
				_phys3d.attach_to_arena(_arena_root, _arena_colliders)
				_phys3d.set_enabled(_phys_enabled)
	else:
		_phys3d = null


func _load_intel3d() -> void:
	if ResourceLoader.exists(INTEL3D_PATH):
		_intel3d_script = load(INTEL3D_PATH)
		if _intel3d_script != null:
			_intel3d = _intel3d_script.new()
			if _intel3d != null and is_instance_valid(_arena_root):
				_intel3d.attach_to_arena(_arena_root, _arena_colliders)
				_intel3d.set_enabled(_intel_enabled)
	else:
		_intel3d_script = null
		_intel3d = null


func _load_declip3d() -> void:
	if ResourceLoader.exists(DECLIP3D_PATH):
		var script = load(DECLIP3D_PATH)
		if script != null:
			_declip3d = script.new()
			if _declip3d != null:
				_declip3d.configure_arena(_arena_colliders)
				_declip3d.set_enabled(_declip_enabled)
	else:
		_declip3d = null


func _exit_tree() -> void:
	if _intel3d != null:
		if _intel3d.has_method("detach_and_free"):
			_intel3d.detach_and_free()
		_intel3d = null
	_intel3d_script = null
	if _phys3d != null:
		if _phys3d.has_method("detach_and_free"):
			_phys3d.detach_and_free()
		_phys3d = null


func _append_csv_items(raw: String, dst: Array[String]) -> void:
	for part in raw.split(",", false):
		var trimmed := part.strip_edges()
		if not trimmed.is_empty():
			dst.append(trimmed)


func _parse_capture_range(raw: String) -> void:
	var parts := raw.strip_edges().split(":", true, 1)
	if parts.size() == 2:
		var s_str := parts[0].strip_edges()
		var e_str := parts[1].strip_edges()
		if s_str.is_valid_int():
			_capture_range_start = int(s_str)
		if e_str.is_valid_int():
			_capture_range_end = int(e_str)


func _parse_cli_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var a := args[i]
		if a == "--capture":
			_capture_mode = true
			if i + 1 < args.size() and not args[i + 1].begins_with("--"):
				_capture_dir = args[i + 1]
				i += 2
			else:
				i += 1
			continue
		elif a.begins_with("--capture="):
			_capture_mode = true
			_capture_dir = a.substr("--capture=".length()).strip_edges()
			i += 1
			continue
		elif a == "--capture-dir" and i + 1 < args.size():
			_capture_mode = true
			_capture_dir = args[i + 1]
			i += 2
			continue
		elif a.begins_with("--capture-dir="):
			_capture_mode = true
			_capture_dir = a.substr("--capture-dir=".length()).strip_edges()
			i += 1
			continue
		elif a == "--capture-previews":
			_capture_previews = true
			_capture_no_hud = true
			_capture_mode = true
			if i + 1 < args.size() and not args[i + 1].begins_with("--"):
				_capture_dir = args[i + 1]
				i += 2
			else:
				i += 1
			continue
		elif a.begins_with("--capture-previews="):
			_capture_previews = true
			_capture_no_hud = true
			_capture_mode = true
			_capture_dir = a.substr("--capture-previews=".length()).strip_edges()
			i += 1
			continue
		elif a == "--capture-range" and i + 1 < args.size():
			_parse_capture_range(args[i + 1])
			i += 2
			continue
		elif a.begins_with("--capture-range="):
			_parse_capture_range(a.substr("--capture-range=".length()))
			i += 1
			continue
		elif (a == "--fx" or a == "--capture-fx") and i + 1 < args.size():
			_append_csv_items(args[i + 1], _capture_fx)
			i += 2
			continue
		elif a.begins_with("--fx="):
			_append_csv_items(a.substr("--fx=".length()), _capture_fx)
			i += 1
			continue
		elif a.begins_with("--capture-fx="):
			_append_csv_items(a.substr("--capture-fx=".length()), _capture_fx)
			i += 1
			continue
		elif a == "--capture-phases" and i + 1 < args.size():
			_append_csv_items(args[i + 1], _capture_phases)
			i += 2
			continue
		elif a.begins_with("--capture-phases="):
			_append_csv_items(a.substr("--capture-phases=".length()), _capture_phases)
			i += 1
			continue
		elif a == "--stress" or a == "--capture-stress":
			_capture_stress = true
			i += 1
			continue
		elif a == "--no-hud":
			_capture_no_hud = true
			i += 1
			continue
		elif a == "--no-declip":
			_declip_enabled = false
			i += 1
			continue
		i += 1


func _parse_bool_param(val: String, default_val: bool) -> bool:
	var s := val.strip_edges().to_lower()
	if s.is_empty():
		return default_val
	return not (s == "0" or s == "false" or s == "no" or s == "off")


func _sample_palette_4(colors: Array) -> Array:
	var n := colors.size()
	if n == 0:
		return []
	if n == 4:
		return colors.duplicate()
	var out: Array = []
	for i in 4:
		var idx := int(round(float(i) * float(n - 1) / 3.0))
		out.append(colors[clampi(idx, 0, n - 1)])
	return out


func _normalize_palette_override(raw) -> Array:
	if raw == null:
		return []
	if raw is String:
		var s := str(raw).strip_edges()
		if s.is_empty():
			return []
		if S.PAL.has(s):
			return (S.PAL[s] as Array).duplicate()
		var parts: Array = []
		for item in s.split(",", false):
			var trimmed := item.strip_edges()
			if not trimmed.is_empty():
				parts.append(trimmed)
		return _sample_palette_4(parts)
	if raw is Array or raw is PackedStringArray:
		var parts: Array = []
		for item in raw:
			var trimmed := str(item).strip_edges()
			if not trimmed.is_empty():
				parts.append(trimmed)
		if parts.is_empty():
			return []
		if parts.size() == 1 and S.PAL.has(parts[0]):
			return (S.PAL[parts[0]] as Array).duplicate()
		return _sample_palette_4(parts)
	return []


func _query() -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var raw: String = str(JavaScriptBridge.eval("location.search", true))
	var query := {}
	for part in raw.trim_prefix("?").split("&", false):
		var pair := part.split("=", true, 1)
		if pair.size() == 2:
			query[pair[0]] = pair[1].uri_decode()
		elif pair.size() == 1 and not pair[0].is_empty():
			query[pair[0]] = "1"
	return query


func _parse_web_query() -> void:
	if not OS.has_feature("web"):
		return
	var q := _query()
	_web_initial_fx = str(q.get("fx", "")).strip_edges()
	if _web_initial_fx.is_empty():
		_web_initial_fx = str(q.get("id", "")).strip_edges()
	_web_initial_num = 0
	if q.has("n"):
		var n_str := str(q["n"]).strip_edges()
		if n_str.is_valid_int():
			_web_initial_num = int(n_str)
	if _web_initial_fx.is_empty() and _web_initial_num <= 0:
		var raw_hash: String = str(JavaScriptBridge.eval("location.hash || ''", true)).strip_edges()
		if raw_hash.begins_with("#"):
			raw_hash = raw_hash.substr(1).strip_edges()
		if not raw_hash.is_empty():
			raw_hash = raw_hash.uri_decode().strip_edges()
			if raw_hash.is_valid_int():
				_web_initial_num = int(raw_hash)
			else:
				_web_initial_fx = raw_hash
	_web_embed = _parse_bool_param(str(q.get("embed", "0")), false)
	_web_playing = _parse_bool_param(str(q.get("playing", "1")), true)
	if q.has("speed"):
		var sp := float(str(q["speed"]))
		if sp > 0.0:
			_web_speed = clampf(sp, 0.1, 4.0)
	if q.has("seed"):
		_web_seed = int(str(q["seed"]))
	_web_knights = _parse_bool_param(str(q.get("knights", "1")), true)
	_act_cam_enabled = _parse_bool_param(str(q.get("actcam", "1")), true)
	_phys_enabled = _parse_bool_param(str(q.get("physics", "1")), true)
	_intel_enabled = _parse_bool_param(str(q.get("intel", "1")), true)
	_declip_enabled = _parse_bool_param(str(q.get("declip", "1")), true)
	if q.has("palette"):
		_web_palette = _normalize_palette_override(str(q["palette"]))
	_web_stress = _parse_bool_param(str(q.get("stress", "0")), false)
	var ui_param := str(q.get("ui", "auto")).strip_edges().to_lower()
	if ui_param == "mobile" or ui_param == "desktop":
		_web_ui_mode = ui_param
	else:
		_web_ui_mode = "auto"


func _resolve_web_initial_index() -> int:
	if _ids.is_empty():
		return 0
	if not _web_initial_fx.is_empty():
		var found := _ids.find(_web_initial_fx)
		if found >= 0:
			return found
	if _web_initial_num >= 1 and _web_initial_num <= _ids.size():
		return _web_initial_num - 1
	return 0


func _build_share_query() -> String:
	var parts: Array[String] = []
	if _stress_mode:
		parts.append("stress=1")
		if not _cur_fx_id.is_empty():
			parts.append("n=%d" % (_cur_idx + 1))
			parts.append("fx=%s" % _cur_fx_id)
	elif not _cur_fx_id.is_empty():
		parts.append("n=%d" % (_cur_idx + 1))
		parts.append("fx=%s" % _cur_fx_id)
	if not _phys_enabled:
		parts.append("physics=0")
	if not _intel_enabled:
		parts.append("intel=0")
	if not _declip_enabled:
		parts.append("declip=0")
	if not _act_cam_enabled:
		parts.append("actcam=0")
	if not _web_knights:
		parts.append("knights=0")
	if absf(_web_speed - 1.0) > 0.01:
		parts.append("speed=%s" % str(snappedf(_web_speed, 0.01)))
	if _web_seed > 0:
		parts.append("seed=%d" % _web_seed)
	if parts.is_empty():
		return ""
	return "?" + "&".join(parts)


func _sync_web_url() -> void:
	if not OS.has_feature("web") or _web_embed or _capture_mode:
		return
	var query := _build_share_query()
	var title := "Stress Mode — pixelfx 3D Boss Arena"
	if not _stress_mode:
		if not _cur_fx_id.is_empty():
			title = "[%d/%d] %s — pixelfx 3D Boss Arena" % [_cur_idx + 1, _ids.size(), _cur_fx_id]
		else:
			title = "pixelfx 3D Boss Arena"
	if _has_synced_url and query == _last_synced_url and title == _last_synced_title:
		return
	_has_synced_url = true
	_last_synced_url = query
	_last_synced_title = title
	var q_json := JSON.stringify(query)
	var t_json := JSON.stringify(title)
	DisplayServer.window_set_title(title)
	var js := "(function(){try{var q=%s,t=%s;var nextUrl=window.location.pathname+q;window.history.replaceState(null,'',nextUrl);document.title=t;setTimeout(function(){if(window.location.search===q)document.title=t;},150);}catch(e){}})();" % [q_json, t_json]
	JavaScriptBridge.eval(js, true)


func _copy_share_link() -> void:
	_sync_web_url()
	var share_q := _build_share_query()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){try{if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(window.location.href);}if(window.__pfx3dOnToast){window.__pfx3dOnToast('Copied '+window.location.search);}}catch(e){}})();", true)
	else:
		var clip_text := share_q if not share_q.is_empty() else ("?n=%d&fx=%s" % [_cur_idx + 1, _cur_fx_id])
		DisplayServer.clipboard_set(clip_text)
	var shown := share_q if not share_q.is_empty() else ("?n=%d&fx=%s" % [_cur_idx + 1, _cur_fx_id])
	_share_toast_timer = 1.8
	_share_toast_text = "  |  Copied %s" % shown
	_update_controls_hud()


func _refresh_web_mobile_ui() -> void:
	if _capture_mode or _capture_no_hud or _web_embed:
		_web_mobile_ui = false
		return
	var want_mobile := false
	if OS.has_feature("web"):
		if _web_ui_mode == "mobile":
			want_mobile = true
		elif _web_ui_mode == "desktop":
			want_mobile = false
		else:
			var probe = JavaScriptBridge.eval("(window.innerWidth <= 860 || (window.matchMedia && window.matchMedia('(pointer: coarse)').matches)) ? 1 : 0", true)
			want_mobile = int(probe) != 0 if probe != null else false
	_web_mobile_ui = want_mobile
	if _hud_layer != null:
		_hud_layer.visible = (not _web_mobile_ui) and (not _hud_user_hidden)
	_push_web_state(false)


func _on_viewport_resized() -> void:
	var vp := get_viewport()
	if vp != null:
		var vp_sz := vp.get_visible_rect().size
		if vp_sz.x > 1.0 and vp_sz.y > 1.0:
			_vp_aspect = vp_sz.x / vp_sz.y
	_refresh_web_mobile_ui()
	_update_camera_transform(0.0)


func _push_web_state(force_catalog: bool = false) -> void:
	if not OS.has_feature("web") or _capture_mode:
		return
	var pst: Dictionary = _phys_last_stats if not _phys_last_stats.is_empty() else (_phys3d.get_stats() if _phys3d != null else {})
	var ist: Dictionary = _intel_last_stats if not _intel_last_stats.is_empty() else (_intel3d.get_stats() if _intel3d != null else {})
	var theme_str := str(_cur_meta.get("theme", ""))
	var t_display := fposmod(_cur_fx_elapsed, _cur_duration) if (_cur_loop and _cur_duration > 0.0) else clampf(_cur_fx_elapsed, 0.0, _cur_duration)
	var prog := clampf(t_display / maxf(0.001, _cur_duration), 0.0, 1.0)
	var payload := {
		"idx": _cur_idx,
		"num": _cur_idx + 1,
		"total": _ids.size(),
		"id": _cur_fx_id,
		"cat": _cur_fx_cat,
		"theme": theme_str,
		"t": snappedf(t_display, 0.001),
		"dur": snappedf(_cur_duration, 0.01),
		"hit_time": snappedf(_cur_hit_time, 0.001),
		"progress": snappedf(prog, 0.001),
		"speed": snappedf(_web_speed, 0.01),
		"loop": _cur_loop,
		"act": _cur_act_name,
		"phys": _phys_enabled,
		"intel_enabled": _intel_enabled,
		"declip": _declip_enabled,
		"intel_profile": str(ist.get("profile_name", "")),
		"intel_agents": int(ist.get("active_agents", 0)),
		"intel_hits": int(ist.get("intercept_hits", 0)),
		"intel_evasions": int(ist.get("evasions_total", 0)),
		"actcam": _act_cam_enabled,
		"cam_preset": _cam_preset,
		"turntable": _cam_turntable,
		"cast_mode": _cast_mode,
		"stress": _stress_mode,
		"knights": _web_knights,
		"playing": _web_playing,
		"prims": _hud_prims_last,
		"fps": int(round(_fps_smooth)),
		"frame_ms": snappedf(_frame_ms_smooth, 0.01),
		"sim_ms": snappedf(_sim_ms_smooth, 0.01),
		"phys_ms": snappedf(_phys_ms_smooth, 0.01),
		"intel_ms": snappedf(_intel_ms_smooth, 0.01),
		"cpu_ms": snappedf(_cpu_ms_smooth, 0.01),
		"deb": int(pst.get("active_debris", 0)),
		"spk": int(pst.get("active_sparks", 0)),
		"cnt": int(pst.get("contacts_total", 0)),
		"field": str(pst.get("field_kind", "none")),
		"query": _build_share_query(),
		"cmd_seq": _web_cmd_seq,
		"mobile_ui": _web_mobile_ui,
		"ui_mode": _web_ui_mode,
	}
	if not _web_embed and (force_catalog or not _web_catalog_pushed) and not _ids.is_empty():
		_web_catalog_pushed = true
		payload["ids"] = _ids
		payload["categories"] = _categories
	var json_str := JSON.stringify(payload)
	JavaScriptBridge.eval("(function(s){window.pixelfx3dState=s;if(s.ids&&s.ids.length){window.pixelfx3dCatalog={ids:s.ids,categories:s.categories||[]};}if(window.__pfx3dOnState){try{window.__pfx3dOnState(s);}catch(e){}}})(%s);" % json_str, true)


func _apply_knights_visibility() -> void:
	if is_instance_valid(_caster_root):
		_caster_root.visible = _web_knights
	if is_instance_valid(_enemy_root):
		_enemy_root.visible = _web_knights
	if not _web_knights:
		if _caster_trail != null and is_instance_valid(_caster_trail.mi):
			_caster_trail.mi.visible = false
		if _enemy_trail != null and is_instance_valid(_enemy_trail.mi):
			_enemy_trail.mi.visible = false
		_hide_all_ghosts()


func _poll_web_cmd() -> void:
	if not OS.has_feature("web") or _manager == null:
		return
	var seq_int := 0
	if _js_win != null:
		var raw_seq = _js_win.pixelfx3dCmdSeq
		if raw_seq != null:
			seq_int = int(raw_seq)
	else:
		var seq = JavaScriptBridge.eval("window.pixelfx3dCmdSeq || 0", true)
		if seq != null:
			seq_int = int(seq)
	if seq_int == _web_cmd_seq:
		return
	_web_cmd_seq = seq_int
	var raw = JavaScriptBridge.eval("JSON.stringify(window.pixelfx3dCmd || null)", true)
	var cmd = JSON.parse_string(str(raw)) if raw != null else null
	if typeof(cmd) == TYPE_DICTIONARY:
		_apply_web_cmd(cmd)


func _apply_web_cmd(cmd: Dictionary) -> void:
	var need_respawn := false

	if cmd.has("playing"):
		_web_playing = bool(cmd["playing"])
	if cmd.has("speed"):
		var sp := float(cmd["speed"])
		if sp > 0.0:
			_web_speed = clampf(sp, 0.1, 4.0)
	if cmd.has("knights"):
		_web_knights = bool(cmd["knights"])
		_apply_knights_visibility()
	if cmd.has("actcam"):
		_act_cam_enabled = bool(cmd["actcam"])
		_update_controls_hud()
	if cmd.has("physics"):
		_phys_enabled = bool(cmd["physics"])
		if _phys3d != null:
			_phys3d.set_enabled(_phys_enabled)
		if not _phys_enabled:
			_reset_phys_cam_offsets()
			_sync_manager_colliders({}, {})
		_update_controls_hud()
	if cmd.has("intel"):
		_set_intel_enabled(bool(cmd["intel"]))
	if cmd.has("declip"):
		_set_declip_enabled(bool(cmd["declip"]))
	if cmd.has("turntable"):
		_set_turntable(bool(cmd["turntable"]), false)
	if cmd.has("cast_mode"):
		_set_cast_mode(bool(cmd["cast_mode"]), false)
	if cmd.has("cam_preset"):
		_apply_camera_preset(str(cmd["cam_preset"]), false)
	if cmd.has("seed"):
		var new_seed := int(cmd["seed"])
		if new_seed != _web_seed:
			_web_seed = new_seed
			need_respawn = true
	if cmd.has("palette"):
		var new_pal := _normalize_palette_override(cmd["palette"])
		if new_pal != _web_palette:
			_web_palette = new_pal
			need_respawn = true

	if cmd.has("stress"):
		var want_stress := bool(cmd["stress"])
		if want_stress:
			if not _stress_mode or bool(cmd.get("restart", false)):
				_enter_stress_mode(not _stress_mode)
			else:
				_sync_web_url()
			return
		elif _stress_mode:
			need_respawn = true

	if cmd.has("action"):
		var act_cmd := str(cmd["action"]).strip_edges().to_lower()
		match act_cmd:
			"prev":
				_play_index(_cur_idx - 1)
				return
			"next":
				_play_index(_cur_idx + 1)
				return
			"replay":
				if _stress_mode:
					_enter_stress_mode(false)
				else:
					_play_index(_cur_idx, false)
				return
			"toggle_play":
				_toggle_playing()
				return
			"cycle_speed":
				_cycle_speed()
				return
			"toggle_turntable":
				_set_turntable(not _cam_turntable, true)
				return
			"toggle_cast":
				_set_cast_mode(not _cast_mode, true)
				return
			"cycle_cam_preset":
				_cycle_camera_preset()
				return
			"step_prev":
				_step_frames(-1)
				return
			"step_next":
				_step_frames(1)
				return
			"clear_casts":
				_clear_user_casts()
				return
			"cycle_cat":
				_cycle_category()
				return
			"reset_cam":
				_apply_camera_preset("default", false)
				return
			"share":
				_copy_share_link()
				return
			"toggle_stress":
				if _stress_mode:
					_play_index(_cur_idx)
				else:
					_enter_stress_mode()
				return
			"toggle_intel":
				_toggle_intel()
				return
			"toggle_declip":
				_toggle_declip()
				return

	if cmd.has("n"):
		var target_n := int(cmd["n"])
		if target_n >= 1 and target_n <= _ids.size():
			_play_index(target_n - 1, true)
			return

	if cmd.has("fx"):
		var target_fx := str(cmd["fx"]).strip_edges()
		if not target_fx.is_empty():
			var new_idx := _ids.find(target_fx)
			if new_idx >= 0 and (new_idx != _cur_idx or _stress_mode):
				_play_index(new_idx, true)
				return

	if cmd.has("seek"):
		_scrub_to(float(cmd["seek"]))
		return
	if cmd.has("seek_norm"):
		_scrub_to(clampf(float(cmd["seek_norm"]), 0.0, 1.0) * _cur_duration)
		return
	if cmd.has("step_frames"):
		_step_frames(int(cmd["step_frames"]))
		return

	var want_restart := bool(cmd.get("restart", false))
	if want_restart:
		if _stress_mode:
			_enter_stress_mode(false)
		else:
			_play_index(_cur_idx, false)
	elif need_respawn and not _stress_mode:
		var prev_elapsed := _cur_fx_elapsed
		_play_index(_cur_idx, false)
		if not _web_playing and _cur_handle >= 0 and prev_elapsed > 0.0:
			_manager.set_fx_time(_cur_handle, prev_elapsed, true)
			_cur_fx_elapsed = prev_elapsed
			_replay_timer = prev_elapsed
	_sync_web_url()
	_push_web_state(false)


func _make_twilight_sky_material() -> ShaderMaterial:
	var sh := Shader.new()
	if OS.has_feature("web"):
		# WebGL2-optimized twilight sky: omits TIME so Godot bakes sky radiance cubemap ONCE,
		# and samples pre-baked noise_atlas instead of procedural multi-octave FBM.
		sh.code = """
shader_type sky;

uniform sampler2D u_noise_atlas : repeat_enable, filter_linear_mipmap;

float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.73));
	p += dot(p, p + 34.57);
	return fract(p.x * p.y);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float ey = dir.y;

	vec3 erdtree_dir = normalize(vec3(0.110, 0.125, -0.986));
	vec2 erd_xz = normalize(erdtree_dir.xz);
	vec2 dir_xz = normalize(dir.xz + vec2(1e-5, 0.0));
	float az_erd = max(0.0, dot(dir_xz, erd_xz));

	vec3 zenith_col = vec3(0.0020, 0.0048, 0.024);
	vec3 mid_col = vec3(0.010, 0.015, 0.048);
	vec3 horizon_cool = vec3(0.022, 0.020, 0.042);
	vec3 horizon_warm = vec3(0.135, 0.060, 0.022);
	vec3 horizon_col = mix(horizon_cool, horizon_warm, az_erd * az_erd);
	vec3 abyss_col = vec3(0.010, 0.012, 0.024);

	float h_band = pow(max(0.0, 1.0 - clamp(ey * 2.6, 0.0, 1.0)), 2.9);
	float z_band = smoothstep(0.022, 0.24, ey);
	vec3 col = mix(mix(mid_col, zenith_col, z_band), horizon_col, h_band);
	if (ey < 0.0) {
		col = mix(horizon_col * 0.62, abyss_col, smoothstep(0.0, -0.18, ey));
	}

	float erd_dot = max(0.0, dot(dir, erdtree_dir));
	col += vec3(0.16, 0.075, 0.022) * pow(erd_dot, 6.5) * smoothstep(-0.08, 0.18, ey) * 0.62;
	col += vec3(0.44, 0.23, 0.058) * pow(erd_dot, 22.0) * smoothstep(-0.04, 0.16, ey) * 0.52;
	col += vec3(0.72, 0.46, 0.15) * pow(erd_dot, 68.0) * smoothstep(-0.02, 0.14, ey) * 0.45;
	col += vec3(0.11, 0.050, 0.016) * pow(az_erd, 3.8) * pow(max(0.0, 1.0 - abs(ey) * 5.6), 2.4) * 0.48;

	float cloud_alpha = 0.0;
	if (!AT_CUBEMAP_PASS && ey > 0.003) {
		vec2 dome_uv = dir.xz / (ey + 0.17);
		float horizon_mask = smoothstep(0.003, 0.048, ey) * smoothstep(0.84, 0.16, ey);
		vec4 cn1 = texture(u_noise_atlas, dome_uv * 0.095 + vec2(0.21, -0.14));
		vec4 cn2 = texture(u_noise_atlas, dome_uv * 0.21 + vec2(cn1.r * 0.18, cn1.b * 0.14));
		float clouds = clamp(smoothstep(0.38, 0.78, cn1.r) + smoothstep(0.46, 0.84, cn2.r) * 0.45, 0.0, 1.0) * horizon_mask;
		cloud_alpha = clouds;
		float under_rim = clamp((cn1.r - cn2.r) * 2.2 + 0.34, 0.0, 1.0);
		float erd_facing = 0.14 + 0.86 * pow(erd_dot, 2.2);
		vec3 cloud_col = mix(vec3(0.008, 0.012, 0.028), vec3(0.026, 0.028, 0.052), cn2.r);
		float gold_kiss = under_rim * erd_facing * (0.24 + 0.76 * (1.0 - smoothstep(0.04, 0.25, ey)));
		cloud_col = mix(cloud_col, vec3(0.48, 0.25, 0.072), clamp(gold_kiss * 0.62, 0.0, 0.78));
		col = mix(col, cloud_col, clouds * 0.84);
	}

	if (!AT_CUBEMAP_PASS && ey > 0.045) {
		vec2 sky_proj = dir.xz / (ey + 0.26);
		vec2 cell_uv = sky_proj * 108.0;
		vec2 cid = floor(cell_uv);
		vec2 cf = fract(cell_uv) - 0.5;
		float rnd = hash21(cid);
		if (rnd > 0.935) {
			vec2 jitter = vec2(hash21(cid + 17.3) - 0.5, hash21(cid + 43.1) - 0.5) * 0.58;
			float star = smoothstep(mix(0.065, 0.125, fract(rnd * 29.0)), 0.012, length(cf - jitter));
			vec3 star_tint = mix(vec3(0.74, 0.84, 1.0), vec3(1.0, 0.90, 0.72), fract(rnd * 113.0));
			col += star_tint * star * smoothstep(0.045, 0.15, ey) * (1.0 - cloud_alpha * 0.85) * 0.88;
		}
	}

	vec3 moon_dir = normalize(vec3(-0.172, 0.128, -0.977));
	float m_dot = dot(dir, moon_dir);
	if (m_dot > 0.80) {
		vec3 m_right = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
		vec3 m_up = normalize(cross(m_right, moon_dir));
		vec3 delta = dir - moon_dir * m_dot;
		vec2 mp = vec2(dot(delta, m_right), dot(delta, m_up));
		float md = length(mp);
		float halo = exp(-md * 25.0) * 0.26 + exp(-md * 6.5) * 0.075;
		col += vec3(0.46, 0.58, 0.82) * halo * (1.0 - cloud_alpha * 0.38);
		if (!AT_CUBEMAP_PASS) {
			float r_moon = 0.035;
			float disc = smoothstep(r_moon + 0.0012, r_moon - 0.0012, md);
			if (disc > 0.001) {
				vec2 lp = mp / r_moon;
				float z_s = sqrt(max(0.0, 1.0 - dot(lp, lp)));
				vec3 n_sph = normalize(vec3(lp.x, lp.y, z_s));
				vec2 muv = lp / (0.62 + 0.38 * z_s);
				vec4 mn = texture(u_noise_atlas, muv * 0.48 + vec2(0.32, -0.22));
				float maria = smoothstep(0.35, 0.72, mn.r);
				float ndl = dot(n_sph, normalize(vec3(0.84, -0.20, 0.14)));
				float term = smoothstep(-0.07, 0.17, ndl);
				float lit = term * pow(clamp(ndl * 0.84 + 0.16, 0.0, 1.0), 0.66);
				float limb = pow(clamp(z_s, 0.0, 1.0), 0.38);
				vec3 regolith = mix(vec3(0.88, 0.86, 0.81), vec3(0.30, 0.33, 0.40), maria * 0.64) * (0.88 + 0.24 * mn.a);
				vec3 earthshine = vec3(0.068, 0.095, 0.185) * (0.45 + 0.55 * limb);
				vec3 moon_surface = regolith * vec3(1.04, 0.98, 0.89) * lit * (0.56 + 0.44 * limb) * 1.28 + earthshine * (1.0 - term * 0.88);
				col = mix(col, mix(moon_surface, mix(col, vec3(0.34, 0.38, 0.52), 0.52), cloud_alpha * 0.42), disc);
			}
		}
	}

	COLOR = max(col, vec3(0.0));
}
"""
		var wmat := ShaderMaterial.new()
		wmat.shader = sh
		wmat.set_shader_parameter("u_noise_atlas", SHADERS.get_noise_atlas())
		return wmat
	sh.code = """
shader_type sky;

float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.73));
	p += dot(p, p + 34.57);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.04 + vec2(1.7, 3.1);
		a *= 0.5;
	}
	return v;
}

// Multi-scale lunar impact crater relief (returns vec2(height_delta, rim_highlight))
vec2 lunar_craters(vec2 uv, float scale) {
	vec2 gp = uv * scale;
	vec2 id = floor(gp);
	vec2 f = fract(gp);
	float relief = 0.0;
	float rim = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 off = vec2(float(x), float(y));
			vec2 cid = id + off;
			vec2 rnd = hash22(cid);
			if (rnd.x > 0.36) {
				vec2 center = off + 0.18 + rnd * 0.64;
				float rad = 0.16 + hash21(cid + 19.7) * 0.28;
				float d = length(f - center) / rad;
				if (d < 1.35) {
					float bowl = smoothstep(1.0, 0.15, d) * -0.55;
					float wall = exp(-pow((d - 0.96) * 5.2, 2.0)) * 0.42;
					relief += (bowl + wall) * (0.55 + 0.45 * rnd.y);
					rim += wall;
				}
			}
		}
	}
	return vec2(relief, rim);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float ey = dir.y;

	// Erdtree direction (ERDTREE_ANG = -1.46, crown centered around elevation ~0.125)
	vec3 erdtree_dir = normalize(vec3(0.110, 0.125, -0.986));
	vec2 erd_xz = normalize(erdtree_dir.xz);
	vec2 dir_xz = normalize(dir.xz + vec2(1e-5, 0.0));
	float az_erd = max(0.0, dot(dir_xz, erd_xz));

	// Deep nocturnal Leyndell indigo zenith -> moody violet-slate mid -> directional molten-amber horizon
	vec3 zenith_col = vec3(0.0020, 0.0048, 0.024);
	vec3 mid_col = vec3(0.010, 0.015, 0.048);
	vec3 horizon_cool = vec3(0.022, 0.020, 0.042);
	vec3 horizon_warm = vec3(0.135, 0.060, 0.022);
	vec3 horizon_col = mix(horizon_cool, horizon_warm, pow(az_erd, 2.0));
	vec3 abyss_col = vec3(0.010, 0.012, 0.024);

	float h_band = pow(max(0.0, 1.0 - clamp(ey * 2.6, 0.0, 1.0)), 2.9);
	float z_band = smoothstep(0.022, 0.24, ey);
	vec3 col = mix(mid_col, zenith_col, z_band);
	col = mix(col, horizon_col, h_band);

	if (ey < 0.0) {
		float g_fade = smoothstep(0.0, -0.18, ey);
		col = mix(horizon_col * 0.62, abyss_col, g_fade);
	}

	// Seamless distant horizon cloud-bank belt bridging 3D cloud sea cleanly into sky (eliminates flat horizon seam)
	float hor_belt = exp(-pow((ey - 0.012) * 28.0, 2.0));
	if (hor_belt > 0.005) {
		float az_ang = (dot(dir.xz, dir.xz) > 1e-8) ? atan(dir.z, dir.x) : 0.0;
		float h_wave1 = fbm(vec2(az_ang * 4.2 + TIME * 0.006, ey * 16.0 + 1.3));
		float h_wave2 = vnoise(vec2(az_ang * 11.5 - TIME * 0.009, ey * 24.0));
		float h_puff = smoothstep(0.32, 0.78, h_wave1 * 0.72 + h_wave2 * 0.28);
		vec3 belt_dark = vec3(0.022, 0.024, 0.048);
		vec3 belt_lit = mix(vec3(0.065, 0.062, 0.095), vec3(0.38, 0.21, 0.078), pow(az_erd, 1.7));
		vec3 belt_col = mix(belt_dark, belt_lit, h_puff * smoothstep(-0.02, 0.032, ey));
		col = mix(col, belt_col, hor_belt * (0.45 + 0.45 * h_puff));
	}

	// Atmospheric golden Erdtree scattering glow
	float erd_dot = max(0.0, dot(dir, erdtree_dir));
	float erd_wide = pow(erd_dot, 6.5) * smoothstep(-0.08, 0.18, ey);
	float erd_mid = pow(erd_dot, 22.0) * smoothstep(-0.04, 0.16, ey);
	float erd_core = pow(erd_dot, 68.0) * smoothstep(-0.02, 0.14, ey);
	col += vec3(0.16, 0.075, 0.022) * erd_wide * 0.62;
	col += vec3(0.44, 0.23, 0.058) * erd_mid * 0.52;
	col += vec3(0.72, 0.46, 0.15) * erd_core * 0.45;
	col += vec3(0.11, 0.050, 0.016) * pow(az_erd, 3.8) * pow(max(0.0, 1.0 - abs(ey) * 5.6), 2.4) * 0.48;

	// Faint golden crepuscular god-rays fanning from the Erdtree behind distant clouds
	float crep_rays = 0.0;
	if (!AT_CUBEMAP_PASS && erd_dot > 0.55) {
		vec3 e_right = normalize(cross(vec3(0.0, 1.0, 0.0), erdtree_dir));
		vec3 e_up = normalize(cross(erdtree_dir, e_right));
		vec3 e_delta = dir - erdtree_dir * erd_dot;
		vec2 ep = vec2(dot(e_delta, e_right), dot(e_delta, e_up));
		float ray_r = length(ep);
		float ray_ang = (ray_r > 1e-5) ? atan(ep.y, ep.x) : 0.0;
		float r_n1 = vnoise(vec2(ray_ang * 7.5 + 1.4, 0.8 + TIME * 0.012));
		float r_n2 = vnoise(vec2(ray_ang * 16.5 - 2.2, 2.3 - TIME * 0.008));
		float shafts = pow(clamp(r_n1 * 0.62 + r_n2 * 0.38, 0.0, 1.0), 2.2);
		float up_fan = smoothstep(-0.10, 0.09, ep.y);
		float radial_fade = smoothstep(0.025, 0.12, ray_r) * exp(-ray_r * 2.55);
		crep_rays = shafts * up_fan * radial_fade;
		col += vec3(0.55, 0.34, 0.10) * crep_rays * 0.32;
	}

	// Layered drifting twilight storm clouds + high-altitude wispy cirrus
	float cloud_alpha = 0.0;
	float cirrus_alpha = 0.0;
	if (ey > 0.003) {
		vec2 dome_uv = dir.xz / (ey + 0.17);
		float horizon_mask = smoothstep(0.003, 0.048, ey) * smoothstep(0.84, 0.16, ey);

		vec2 uv1 = dome_uv * 0.44 + vec2(TIME * 0.006, -TIME * 0.0035);
		float warp1 = fbm(uv1 * 0.82 + vec2(2.1, -1.4));
		float c1 = fbm(uv1 + vec2(warp1 * 0.92, -warp1 * 0.62));

		vec2 uv2 = dome_uv * 1.04 + vec2(-TIME * 0.010, TIME * 0.005);
		float c2 = fbm(uv2 + vec2(c1 * 0.68, 1.3));

		float density1 = smoothstep(0.42, 0.76, c1);
		float density2 = smoothstep(0.48, 0.82, c2) * 0.62;
		float clouds = clamp(density1 + density2 * (1.0 - density1 * 0.45), 0.0, 1.0) * horizon_mask;
		cloud_alpha = clouds;

		// Burnished gold under-lighting on storm cloud rims facing Erdtree
		vec2 to_erd = erd_xz * 0.24;
		float c_lit = fbm(uv1 + to_erd + vec2(warp1 * 0.92, -warp1 * 0.62));
		float under_rim = clamp((c1 - c_lit) * 3.1 + 0.24, 0.0, 1.0);
		float erd_facing = 0.14 + 0.86 * pow(erd_dot, 2.2);

		vec3 cloud_dark = vec3(0.008, 0.012, 0.028);
		vec3 cloud_mid = vec3(0.026, 0.028, 0.052);
		vec3 cloud_gold = vec3(0.48, 0.25, 0.072);

		vec3 cloud_col = mix(cloud_dark, cloud_mid, density2);
		float gold_kiss = under_rim * erd_facing * (0.24 + 0.76 * (1.0 - smoothstep(0.04, 0.25, ey)));
		cloud_col = mix(cloud_col, cloud_gold, clamp(gold_kiss * 0.62, 0.0, 0.78));
		col = mix(col, cloud_col, clouds * 0.86);

		// High-altitude wispy twilight cirrus filaments (softly veil the moon & upper sky)
		vec2 c_uv = dome_uv * vec2(0.62, 1.75) + vec2(TIME * 0.008, -TIME * 0.0025);
		float cw = fbm(c_uv * 0.7 + vec2(-1.8, 3.2));
		float cn = fbm(c_uv + vec2(cw * 1.15, -cw * 0.35));
		cirrus_alpha = smoothstep(0.46, 0.80, cn) * smoothstep(0.04, 0.14, ey) * smoothstep(0.65, 0.18, ey) * 0.68;
		vec3 cirrus_col = mix(vec3(0.045, 0.052, 0.088), vec3(0.32, 0.21, 0.11), pow(erd_dot, 2.5) * 0.72);
		col = mix(col, cirrus_col, cirrus_alpha * 0.42);
	}

	// Crisp twinkling twilight starfield high in clear indigo sky
	if (!AT_CUBEMAP_PASS && ey > 0.045) {
		vec2 sky_proj = dir.xz / (ey + 0.26);
		vec2 cell_uv = sky_proj * 108.0;
		vec2 cid = floor(cell_uv);
		vec2 cf = fract(cell_uv) - 0.5;
		float rnd = hash21(cid);
		if (rnd > 0.935) {
			vec2 jitter = vec2(hash21(cid + 17.3) - 0.5, hash21(cid + 43.1) - 0.5) * 0.58;
			float d = length(cf - jitter);
			float star_sz = mix(0.065, 0.125, fract(rnd * 29.0));
			float star = smoothstep(star_sz, 0.012, d);
			float twinkle = 0.72 + 0.28 * sin(TIME * (1.3 + fract(rnd * 37.0) * 2.5) + rnd * 90.0);
			float alt_fade = smoothstep(0.045, 0.15, ey);
			vec3 star_tint = mix(vec3(0.74, 0.84, 1.0), vec3(1.0, 0.90, 0.72), fract(rnd * 113.0));
			float sky_clear = (1.0 - cloud_alpha * 0.85) * (1.0 - cirrus_alpha * 0.55);
			col += star_tint * star * twinkle * alt_fade * sky_clear * 0.92;
		}
	}

	// Photorealistic tarnished-silver Elden Ring twilight moon with 3D spherical lighting,
	// lunar maria, impact craters, soft limb-darkening, Earthshine & drifting cirrus veiling
	vec3 moon_dir = normalize(vec3(-0.172, 0.128, -0.977));
	float m_dot = dot(dir, moon_dir);
	if (m_dot > 0.80) {
		// m_right points toward screen-right (+X) when facing -Z
		vec3 m_right = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.0)));
		vec3 m_up = normalize(cross(m_right, moon_dir));
		vec3 delta = dir - moon_dir * m_dot;
		vec2 mp = vec2(dot(delta, m_right), dot(delta, m_up));
		float md = length(mp);

		// Multi-scale atmospheric lunar corona & subtle twilight ice-halo ring
		float inner_halo = exp(-md * 25.0) * 0.26;
		float corona_ring = exp(-pow((md - 0.068) * 30.0, 2.0)) * 0.042;
		float wide_halo = exp(-md * 6.5) * 0.075;
		float cirrus_scatter = cirrus_alpha * exp(-md * 10.5) * 0.34;
		vec3 halo_col = vec3(0.46, 0.58, 0.82) * (inner_halo + wide_halo)
			+ vec3(0.72, 0.76, 0.88) * (corona_ring + cirrus_scatter);
		col += halo_col * (1.0 - cloud_alpha * 0.38);

		if (!AT_CUBEMAP_PASS) {
			float r_moon = 0.035;
			float disc = smoothstep(r_moon + 0.0012, r_moon - 0.0012, md);
			if (disc > 0.001) {
				vec2 lp = mp / r_moon;
				float r2 = dot(lp, lp);
				float z_s = sqrt(max(0.0, 1.0 - r2));
				vec3 n_sph = normalize(vec3(lp.x, lp.y, z_s));

				// Spherical projection UV so maria & craters curve realistically around the globe
				vec2 muv = lp / (0.62 + 0.38 * z_s);

				// Dark basaltic lunar maria + highland regolith + 2-scale impact craters
				float maria_n = fbm(muv * 2.45 + vec2(0.72, -0.52));
				float maria = smoothstep(0.38, 0.70, maria_n);
				float highland = fbm(muv * 7.6 + vec2(-2.1, 3.4));
				vec2 cr1 = lunar_craters(muv + vec2(0.18, -0.12), 4.8);
				vec2 cr2 = lunar_craters(muv + vec2(-0.42, 0.31), 11.0);
				float crater_h = cr1.x * 0.62 + cr2.x * 0.38;
				float crater_rim = clamp(cr1.y * 0.52 + cr2.y * 0.36, 0.0, 1.0);

				// Finite-difference crater slope for realistic grazing light along the lunar terminator
				vec2 cr_dx = lunar_craters(muv + vec2(0.18 + 0.014, -0.12), 4.8);
				vec2 cr_dy = lunar_craters(muv + vec2(0.18, -0.12 + 0.014), 4.8);
				vec3 n_lunar = normalize(n_sph + vec3((cr1.x - cr_dx.x) * 1.35, (cr1.x - cr_dy.x) * 1.35, 0.0));

				// Sunlight from the Erdtree/right-lower side -> natural sculptural crescent-gibbous phase!
				vec3 sun_l = normalize(vec3(0.84, -0.20, 0.14));
				float ndl = dot(n_lunar, sun_l);
				float term = smoothstep(-0.07, 0.17, ndl);
				float lit = term * pow(clamp(ndl * 0.84 + 0.16, 0.0, 1.0), 0.66);

				// Soft limb-darkening & subtle silver atmospheric rim
				float limb = pow(clamp(z_s, 0.0, 1.0), 0.38);
				float lit_rim = pow(1.0 - clamp(z_s, 0.0, 1.0), 2.5) * smoothstep(-0.02, 0.35, ndl) * 0.24;

				// Tarnished antique silver-ivory highlands & deep slate-basalt lunar seas
				vec3 sea_col = vec3(0.30, 0.33, 0.40);
				vec3 high_col = vec3(0.88, 0.86, 0.81);
				vec3 regolith = mix(high_col, sea_col, maria * 0.64);
				regolith *= 0.88 + 0.24 * highland + crater_h * 0.20;
				regolith += vec3(0.18, 0.17, 0.16) * crater_rim * term;

				// Warm silver-ivory lit face + cool twilight indigo Earthshine on shadowed hemisphere
				vec3 sun_tint = vec3(1.04, 0.98, 0.89);
				vec3 earthshine_col = vec3(0.068, 0.095, 0.185) * (0.48 + 0.52 * (1.0 - maria * 0.45)) * (0.45 + 0.55 * limb);

				vec3 moon_surface = regolith * sun_tint * lit * (0.56 + 0.44 * limb) * 1.28
					+ vec3(0.92, 0.94, 1.0) * lit_rim
					+ earthshine_col * (1.0 - term * 0.88);

				// Delicate drifting high-altitude twilight cirrus veil across the lower lunar limb
				float moon_wisp = smoothstep(0.42, 0.78, fbm(lp * vec2(1.4, 3.6) + vec2(TIME * 0.035 + 1.2, -0.6)));
				float veil = clamp(cirrus_alpha * 0.58 + moon_wisp * 0.32 * smoothstep(0.45, -0.75, lp.y) + cloud_alpha * 0.42, 0.0, 0.78);
				vec3 veil_col = mix(col, vec3(0.34, 0.38, 0.52), 0.52);
				vec3 moon_final = mix(moon_surface, veil_col, veil);

				col = mix(col, moon_final, disc);
			}
		}
	}

	COLOR = max(col, vec3(0.0));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _build_environment() -> void:
	var is_web := OS.has_feature("web")
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	sky.sky_material = _make_twilight_sky_material()
	sky.radiance_size = Sky.RADIANCE_SIZE_64 if is_web else Sky.RADIANCE_SIZE_256
	if is_web:
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.64
	env.ambient_light_color = Color(0.14, 0.14, 0.18)
	env.ambient_light_energy = 0.46 if is_web else 0.38

	# Lightweight SSAO to ground knights' sabatons, colonnade plinths, fallen drums & braziers
	env.ssao_enabled = not is_web
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.45
	env.ssao_power = 1.40
	env.ssao_detail = 0.45
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.16

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.tonemap_white = 7.8

	# Refined dual-threshold cinematic bloom so highlights gleam without blowing out
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_bloom = 0.14 if is_web else 0.13
	env.glow_hdr_threshold = 1.16
	env.glow_hdr_scale = 2.0
	env.glow_hdr_luminance_cap = 10.0
	env.glow_intensity = 0.60 if is_web else 0.56
	env.glow_strength = 0.90 if is_web else 0.88
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	if is_web:
		# WebGL2: active bloom levels 1 & 2 (skipping level 3 = 80x45 cuts 2 full FBO passes while keeping lush golden bloom)
		env.set_glow_level(1, 0.72)
		env.set_glow_level(2, 0.82)
		env.set_glow_level(3, 0.0)
		env.set_glow_level(4, 0.0)
		env.set_glow_level(5, 0.0)
	else:
		env.set_glow_level(1, 0.36)
		env.set_glow_level(2, 0.74)
		env.set_glow_level(3, 0.58)
		env.set_glow_level(4, 0.32)
		env.set_glow_level(5, 0.14)

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.068, 0.054, 0.072)
	env.fog_light_energy = 0.46
	env.fog_sun_scatter = 0.08
	env.fog_density = 0.0056
	env.fog_aerial_perspective = 0.72

	we.environment = env
	add_child(we)

	# Low-angle golden Erdtree rim DirectionalLight3D
	var rim := DirectionalLight3D.new()
	rim.name = "ErdtreeRimLight"
	rim.light_color = Color(1.0, 0.80, 0.48)
	rim.light_energy = 0.84
	rim.shadow_enabled = true
	if is_web:
		# WebGL2: 1 orthogonal shadow pass (vs 4 cascades) = 4x fewer shadow draws & FBO switches
		rim.shadow_blur = 1.0
		rim.shadow_bias = 0.045
		rim.shadow_opacity = 0.72
		rim.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		rim.directional_shadow_max_distance = 26.0
	else:
		rim.shadow_blur = 2.2
		rim.shadow_bias = 0.035
		rim.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		rim.directional_shadow_max_distance = 72.0
	var rim_ang := ERDTREE_ANG + 0.32
	var rim_dir := Vector3(-cos(rim_ang), -0.44, -sin(rim_ang)).normalized()
	rim.basis = Basis.looking_at(rim_dir, Vector3.UP)
	add_child(rim)

	# Cool moonlit indigo fill light modeling dark armor shadow planes & puddle speculars.
	# In Godot 4.7 gl_compatibility, multiple DirectionalLight3Ds are evaluated in a single base pass (0 extra draws).
	var fill := DirectionalLight3D.new()
	fill.name = "MoonIndigoFillLight"
	fill.light_color = Color(0.46, 0.60, 0.92)
	fill.light_energy = 0.42
	fill.shadow_enabled = false
	var fill_dir := Vector3(0.56, -0.58, 0.59).normalized()
	fill.basis = Basis.looking_at(fill_dir, Vector3.UP)
	add_child(fill)


func _bake_stone_pbr_textures() -> Dictionary:
	# Bake a crisp seamless procedural weathered ashlar basalt PBR ImageTexture pair ONCE:
	# - albedo: RGB weathered dark basalt + chisel mineral grain, A = grime/moss crevice mask
	# - normal_rough: RGB tangent-space normal map, A = micro-roughness
	var is_web := OS.has_feature("web")
	var sz: int = 64 if is_web else 512
	var n_pix := sz * sz
	var freq_scale := 512.0 / float(sz)

	var n_macro := FastNoiseLite.new()
	n_macro.noise_type = FastNoiseLite.TYPE_SIMPLEX if is_web else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_macro.fractal_type = FastNoiseLite.FRACTAL_FBM
	n_macro.fractal_octaves = 2 if is_web else 4
	n_macro.fractal_lacunarity = 2.05
	n_macro.fractal_gain = 0.52
	n_macro.frequency = 0.014 * freq_scale
	n_macro.seed = 104729

	var n_cell := FastNoiseLite.new()
	n_cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	n_cell.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN_SQUARED if is_web else FastNoiseLite.DISTANCE_EUCLIDEAN
	n_cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n_cell.cellular_jitter = 0.85
	n_cell.frequency = 0.032 * freq_scale
	n_cell.seed = 204913

	var d_macro := n_macro.get_seamless_image(sz, sz, false, false, 0.25).get_data()
	var d_cell := n_cell.get_seamless_image(sz, sz, false, false, 0.25).get_data()
	var d_grain: PackedByteArray
	var d_moss: PackedByteArray
	if not is_web:
		var n_grain := FastNoiseLite.new()
		n_grain.noise_type = FastNoiseLite.TYPE_PERLIN
		n_grain.fractal_type = FastNoiseLite.FRACTAL_FBM
		n_grain.fractal_octaves = 3
		n_grain.frequency = 0.095 * freq_scale
		n_grain.seed = 309127
		var n_moss := FastNoiseLite.new()
		n_moss.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n_moss.fractal_type = FastNoiseLite.FRACTAL_FBM
		n_moss.fractal_octaves = 3
		n_moss.frequency = 0.020 * freq_scale
		n_moss.seed = 419231
		d_grain = n_grain.get_seamless_image(sz, sz, false, false, 0.25).get_data()
		d_moss = n_moss.get_seamless_image(sz, sz, false, false, 0.25).get_data()

	var height_bytes := PackedByteArray()
	height_bytes.resize(n_pix)
	var albedo_bytes := PackedByteArray()
	albedo_bytes.resize(n_pix * 4)
	var rough_bytes := PackedByteArray()
	rough_bytes.resize(n_pix)

	const INV255 := 1.0 / 255.0
	var course := sz >> 2
	var course_mask := course - 1
	var half_course := course >> 1
	var course_shift_bits := 4 if sz == 64 else (5 if sz == 128 else (6 if sz == 256 else 7))
	var seam_y_w := 1 if sz <= 128 else (2 if sz == 256 else 4)
	var seam_y_inv := 1.0 / float(seam_y_w)
	var seam_x_w := 1 if sz <= 128 else (2 if sz == 256 else 3)
	var seam_x_inv := 1.0 / float(seam_x_w)
	for y in sz:
		var row_off := y * sz
		var y_mod := y & course_mask
		var ashlar_y := 1.0
		if y_mod < seam_y_w:
			ashlar_y = float(y_mod) * seam_y_inv
		elif y_mod > course_mask - seam_y_w:
			ashlar_y = float(course_mask - y_mod) * seam_y_inv
		var course_shift := (y >> course_shift_bits) * half_course

		for x in sz:
			var idx := row_off + x
			var x_mod := (x + course_shift) & course_mask
			var ashlar_x := 1.0
			if x_mod < seam_x_w:
				ashlar_x = float(x_mod) * seam_x_inv
			elif x_mod > course_mask - seam_x_w:
				ashlar_x = float(course_mask - x_mod) * seam_x_inv
			var block_seam := ashlar_x * ashlar_y

			var mac := float(d_macro[idx]) * INV255
			var cel := float(d_cell[idx]) * INV255
			var grn: float
			var mos: float
			if is_web:
				var h_g := ((x * 73856093) ^ (y * 19349663)) & 255
				grn = float(h_g) * INV255 * 0.45 + mac * 0.55
				mos = clampf(1.0 - mac * 0.72 + (1.0 - cel) * 0.25, 0.0, 1.0)
			else:
				grn = float(d_grain[idx]) * INV255
				mos = float(d_moss[idx]) * INV255

			# Pitted basalt cavities & micro-fractures from cellular distance2-sub
			var pit := clampf((cel - 0.08) * 3.8, 0.0, 1.0)
			# Subtle horizontal chisel dressing marks
			var chisel := 0.5 + 0.5 * sin(float(x) * (0.14726 * freq_scale) + mac * 5.2 + float(y) * (0.04909 * freq_scale))
			var h_val := (0.42 * mac + 0.28 * pit + 0.22 * grn + 0.08 * chisel) * (0.78 + 0.22 * block_seam)
			height_bytes[idx] = clampi(int(h_val * 255.0), 0, 255)

			# Grime & crevice moss accumulation in low cavities and ashlar micro-seams
			var cavity := clampf(1.0 - pit * 0.85, 0.0, 1.0)
			var grime_a := clampf((1.0 - block_seam) * 0.65 + cavity * 0.45 + maxf(0.0, mos - 0.42) * 1.15, 0.0, 1.0)

			# Weathered Leyndell ashlar basalt albedo with warm mineral flecks & slate cool tones
			var shade := (0.64 + 0.44 * mac) * (0.82 + 0.26 * grn) * (0.78 + 0.22 * pit) * (0.74 + 0.26 * block_seam)
			var r_f := clampf(shade * (0.48 + 0.08 * chisel) - grime_a * 0.06, 0.05, 0.95)
			var g_f := clampf(shade * (0.47 + 0.06 * grn) + maxf(0.0, mos - 0.55) * 0.08, 0.05, 0.95)
			var b_f := clampf(shade * (0.51 - 0.04 * mac) - grime_a * 0.07, 0.05, 0.95)

			var o4 := idx * 4
			albedo_bytes[o4] = int(r_f * 255.0)
			albedo_bytes[o4 + 1] = int(g_f * 255.0)
			albedo_bytes[o4 + 2] = int(b_f * 255.0)
			albedo_bytes[o4 + 3] = int(grime_a * 255.0)

			# Micro-roughness: worn stone tops smoother, cavities/grime rougher
			var rough_f := clampf(0.54 + cavity * 0.24 + (1.0 - block_seam) * 0.22 + (0.5 - grn) * 0.16 + grime_a * 0.14, 0.26, 0.96)
			rough_bytes[idx] = int(rough_f * 255.0)

	var albedo_img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, albedo_bytes)
	albedo_img.generate_mipmaps()
	var albedo_tex := ImageTexture.create_from_image(albedo_img)

	# Native C++ Sobel normal-map conversion from seamless height field, then pack roughness into Alpha
	var norm_img := Image.create_from_data(sz, sz, false, Image.FORMAT_L8, height_bytes)
	norm_img.bump_map_to_normal_map(4.8)
	norm_img.convert(Image.FORMAT_RGBA8)
	var norm_bytes := norm_img.get_data()
	for i in n_pix:
		norm_bytes[i * 4 + 3] = rough_bytes[i]
	var norm_rough_img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, norm_bytes)
	norm_rough_img.generate_mipmaps()
	var norm_rough_tex := ImageTexture.create_from_image(norm_rough_img)

	return {
		"albedo": albedo_tex,
		"normal_rough": norm_rough_tex,
	}


func _make_arena_floor_material(stone_tex: Dictionary) -> ShaderMaterial:
	var sh := Shader.new()
	if OS.has_feature("web"):
		# WebGL2-optimized Leyndell basalt floor: samples pre-baked noise_atlas for puddle basins
		# (eliminating procedural vnoise ALU) & skips inlay evaluation outside r > 15.6m.
		sh.code = """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_stone_albedo : filter_linear_mipmap, repeat_enable;
uniform sampler2D u_stone_norm_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D u_noise_atlas : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float inlay_pattern(vec2 p, float r, float ang) {
	float outer1 = smoothstep(0.095, 0.015, abs(r - 15.0));
	float outer2 = smoothstep(0.060, 0.010, abs(r - 14.62));
	float duel1 = smoothstep(0.088, 0.014, abs(r - 5.50));
	float duel2 = smoothstep(0.056, 0.010, abs(r - 5.16));
	float inner1 = smoothstep(0.056, 0.010, abs(r - 2.45));
	float tick_a24 = abs(fract((ang + 3.14159265) / 6.2831853 * 24.0 + 0.5) - 0.5);
	float duel_ticks = smoothstep(0.06, 0.012, tick_a24) * smoothstep(0.18, 0.04, abs(r - 5.33));
	float tick_a36 = abs(fract((ang + 3.14159265) / 6.2831853 * 36.0 + 0.5) - 0.5);
	float outer_ticks = smoothstep(0.05, 0.010, tick_a36) * smoothstep(0.20, 0.04, abs(r - 14.81));
	float rib_a = abs(fract((ang + 3.14159265) / 6.2831853 * 8.0 + 0.5) - 0.5) * max(r, 1.0) * 0.7854;
	float radial_ribs = smoothstep(0.052, 0.012, rib_a) * smoothstep(5.45, 5.75, r) * smoothstep(14.70, 14.40, r);
	float inside_duel = smoothstep(5.20, 5.05, r);
	float great_rune = 0.0;
	if (inside_duel > 0.001) {
		float gr1 = smoothstep(0.052, 0.010, abs(length(p - vec2(0.0, -1.05)) - 2.35));
		float gr2 = smoothstep(0.052, 0.010, abs(length(p - vec2(-0.92, 0.78)) - 2.25));
		float gr3 = smoothstep(0.052, 0.010, abs(length(p - vec2(0.92, 0.78)) - 2.25));
		float gr_arc = smoothstep(0.050, 0.010, abs(length(p - vec2(0.0, 2.35)) - 2.95)) * smoothstep(0.4, 2.2, p.y);
		float gr_spine = smoothstep(0.048, 0.010, abs(p.x)) * smoothstep(4.65, 4.35, abs(p.y));
		great_rune = max(max(gr1, max(gr2, gr3)), max(gr_arc, gr_spine)) * inside_duel * 0.85;
	}
	float gold = max(max(outer1, outer2), max(duel1, duel2));
	gold = max(gold, max(inner1, max(duel_ticks, outer_ticks)));
	return clamp(max(gold, max(radial_ribs * 0.78, great_rune)), 0.0, 1.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);
	float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;

	float ring_id = floor(r / 1.85);
	float ring_f = fract(r / 1.85);
	float segs = max(8.0, floor(6.28318 * max(1.0, ring_id) * 0.72));
	float seg_ang = (ang + 3.14159265) / 6.2831853 * segs + ring_id * 0.37;
	float seg_id = floor(seg_ang);
	float seg_f = fract(seg_ang);

	float stone_h = hash21(vec2(ring_id, seg_id));
	float seam_r = smoothstep(0.0, 0.052, ring_f) * smoothstep(0.0, 0.052, 1.0 - ring_f);
	float seam_a = smoothstep(0.0, 0.046, seg_f) * smoothstep(0.0, 0.046, 1.0 - seg_f);
	float mortar = seam_r * seam_a;
	float gold_raw = r < 15.5 ? inlay_pattern(p, r, ang) : 0.0;

	vec2 uv_stone = p * 0.28 + vec2(stone_h * 0.31, stone_h * 0.19);
	vec4 tex_a = texture(u_stone_albedo, uv_stone);
	vec4 tex_nr = texture(u_stone_norm_rough, uv_stone);

	vec3 baked_alb = tex_a.rgb;
	float baked_grime = tex_a.a;
	float baked_rough = clamp(tex_nr.a, 0.25, 0.96);
	vec2 tex_grad = tex_nr.rg * 2.0 - 1.0;

	float basin_n = vnoise(p * 0.21 + vec2(-2.7, 3.9)) * 0.72 + tex_a.g * 0.28;
	float puddle_ring_bias = smoothstep(1.1, 2.6, r) * smoothstep(29.5, 22.0, r);
	float puddle = clamp(smoothstep(0.55, 0.70, basin_n - stone_h * 0.07) * puddle_ring_bias * (1.0 - gold_raw * 0.72), 0.0, 1.0);
	float damp_halo = smoothstep(0.45, 0.62, basin_n - stone_h * 0.05) * puddle_ring_bias;

	float ash_mask = smoothstep(0.52, 0.84, tex_a.r * 0.6 + basin_n * 0.4) * (1.0 - damp_halo * 0.88);
	float moss_mask = smoothstep(0.44, 0.78, (1.0 - basin_n) * 0.65 + baked_grime * 0.45) * smoothstep(5.4, 16.5, r) * mix(1.0, 0.24, mortar) * (1.0 - puddle * 0.85);

	vec3 basalt_tint = mix(vec3(0.095, 0.096, 0.112), vec3(0.185, 0.175, 0.165), stone_h * 0.55 + tex_a.g * 0.45);
	vec3 col = basalt_tint * (0.42 + 1.25 * baked_alb);
	col = mix(col, vec3(0.155, 0.140, 0.125), ash_mask * 0.34);
	col = mix(col, vec3(0.038, 0.068, 0.042), moss_mask * 0.46);
	col *= mix(mix(0.36, 0.56, smoothstep(10.0, 28.0, r)), 1.0, mortar);
	col *= mix(1.0, 0.78, baked_grime * 0.45);

	float gold_inlay = gold_raw * (0.52 + 0.48 * tex_a.r) * (1.0 - ash_mask * 0.35);
	vec3 gold_col = mix(vec3(0.40, 0.28, 0.10), vec3(0.78, 0.58, 0.22), tex_a.r);
	col = mix(col, gold_col, clamp(gold_inlay * 0.88, 0.0, 0.92));
	col *= mix(1.0, 0.74, damp_halo * 0.5) * mix(1.0, 0.48, puddle);
	col *= mix(0.42, 1.0, smoothstep(32.0, 28.2, r));

	float top_mask = smoothstep(0.60, 0.95, world_norm.y);
	vec2 eff_grad = mix(tex_grad * 0.36 * mix(1.0, 0.35, gold_inlay), vec2(0.0), puddle * 0.96);
	vec3 n_world = normalize(mix(world_norm, normalize(vec3(-eff_grad.x, 1.0, -eff_grad.y)), top_mask));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	float dry_rough = clamp(baked_rough * 0.84 + (1.0 - mortar) * 0.26 + ash_mask * 0.18 - gold_inlay * 0.28 - damp_halo * 0.14, 0.24, 0.96);
	ALBEDO = col;
	METALLIC = mix(mix(0.05, 0.82, gold_inlay), 0.12, puddle * 0.65);
	ROUGHNESS = mix(dry_rough, mix(0.14, 0.075, puddle), puddle);
	SPECULAR = mix(0.48, 0.88, max(puddle, damp_halo * 0.45));
	EMISSION = gold_col * gold_inlay * 0.15;
}
"""
		var wmat := ShaderMaterial.new()
		wmat.shader = sh
		wmat.set_shader_parameter("u_stone_albedo", stone_tex["albedo"])
		wmat.set_shader_parameter("u_stone_norm_rough", stone_tex["normal_rough"])
		wmat.set_shader_parameter("u_noise_atlas", SHADERS.get_noise_atlas())
		return wmat
	sh.code = """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_stone_albedo : filter_linear_mipmap, repeat_enable;
uniform sampler2D u_stone_norm_rough : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

float inlay_pattern(vec2 p, float r, float ang) {
	// Outer sanctuary double ring (r = 15.0 & 14.62)
	float outer1 = smoothstep(0.095, 0.015, abs(r - 15.0));
	float outer2 = smoothstep(0.060, 0.010, abs(r - 14.62));

	// Dueling circle double ring (r = 5.50 & 5.16)
	float duel1 = smoothstep(0.088, 0.014, abs(r - 5.50));
	float duel2 = smoothstep(0.056, 0.010, abs(r - 5.16));

	// Inner sanctum ring (r = 2.45)
	float inner1 = smoothstep(0.056, 0.010, abs(r - 2.45));

	// Engraved compass serifs along dueling band (24 ticks) & outer band (36 ticks)
	float tick_a24 = abs(fract((ang + 3.14159265) / 6.2831853 * 24.0 + 0.5) - 0.5);
	float duel_ticks = smoothstep(0.06, 0.012, tick_a24) * smoothstep(0.18, 0.04, abs(r - 5.33));

	float tick_a36 = abs(fract((ang + 3.14159265) / 6.2831853 * 36.0 + 0.5) - 0.5);
	float outer_ticks = smoothstep(0.05, 0.010, tick_a36) * smoothstep(0.20, 0.04, abs(r - 14.81));

	// 8 radial masonry sanctuary ribs between dueling circle and outer sanctuary ring
	float rib_a = abs(fract((ang + 3.14159265) / 6.2831853 * 8.0 + 0.5) - 0.5) * max(r, 1.0) * 0.7854;
	float radial_ribs = smoothstep(0.052, 0.012, rib_a) * smoothstep(5.45, 5.75, r) * smoothstep(14.70, 14.40, r);

	// Geometric Great Rune interlocking arcs inside the dueling circle (r <= 5.15)
	float inside_duel = smoothstep(5.20, 5.05, r);
	float gr1 = smoothstep(0.052, 0.010, abs(length(p - vec2(0.0, -1.05)) - 2.35));
	float gr2 = smoothstep(0.052, 0.010, abs(length(p - vec2(-0.92, 0.78)) - 2.25));
	float gr3 = smoothstep(0.052, 0.010, abs(length(p - vec2(0.92, 0.78)) - 2.25));
	float gr_arc = smoothstep(0.050, 0.010, abs(length(p - vec2(0.0, 2.35)) - 2.95)) * smoothstep(0.4, 2.2, p.y);
	float gr_spine = smoothstep(0.048, 0.010, abs(p.x)) * smoothstep(4.65, 4.35, abs(p.y));
	float great_rune = max(max(gr1, max(gr2, gr3)), max(gr_arc, gr_spine)) * inside_duel * 0.85;

	float gold = max(max(outer1, outer2), max(duel1, duel2));
	gold = max(gold, max(inner1, max(duel_ticks, outer_ticks)));
	gold = max(gold, max(radial_ribs * 0.78, great_rune));
	return clamp(gold, 0.0, 1.0);
}

float floor_height(vec2 p, out float out_mortar, out float out_stone_h, out float out_gold) {
	float r = length(p);
	float ang = r > 1e-5 ? atan(p.y, p.x) : 0.0;

	float ring_id = floor(r / 1.85);
	float ring_f = fract(r / 1.85);
	float segs = max(8.0, floor(6.28318 * max(1.0, ring_id) * 0.72));
	float seg_ang = (ang + 3.14159265) / 6.2831853 * segs + ring_id * 0.37;
	float seg_id = floor(seg_ang);
	float seg_f = fract(seg_ang);

	out_stone_h = hash21(vec2(ring_id, seg_id));

	// Crisp chiseled beveled Leyndell flagstone joints
	float seam_r = smoothstep(0.0, 0.052, ring_f) * smoothstep(0.0, 0.052, 1.0 - ring_f);
	float seam_a = smoothstep(0.0, 0.046, seg_f) * smoothstep(0.0, 0.046, 1.0 - seg_f);
	out_mortar = seam_r * seam_a;

	out_gold = inlay_pattern(p, r, ang);

	float h = out_mortar * (0.62 + 0.14 * out_stone_h) + out_gold * 0.055;
	return h;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);

	float mortar = 1.0;
	float stone_h = 0.5;
	float gold_raw = 0.0;
	float h0 = floor_height(p, mortar, stone_h, gold_raw);

	// Analytical finite-difference bevel normals for radial flagstones & Great Rune inlay
	float eps = 0.016;
	float d1; float d2; float d3;
	float hx = floor_height(p + vec2(eps, 0.0), d1, d2, d3);
	float hz = floor_height(p + vec2(0.0, eps), d1, d2, d3);
	vec2 bevel_grad = vec2(hx - h0, hz - h0) / eps;

	// Dual-scale seamless 512x512 baked ashlar basalt PBR textures (eliminates tiling across 64m arena)
	vec2 uv_macro = p * 0.175 + vec2(stone_h * 0.31, stone_h * 0.19);
	vec2 uv_micro = p * 0.62;
	vec4 tex_a_mac = texture(u_stone_albedo, uv_macro);
	vec4 tex_a_mic = texture(u_stone_albedo, uv_micro);
	vec4 tex_nr_mac = texture(u_stone_norm_rough, uv_macro);
	vec4 tex_nr_mic = texture(u_stone_norm_rough, uv_micro);

	vec3 baked_alb = mix(tex_a_mac.rgb, tex_a_mic.rgb, 0.45);
	float baked_grime = clamp(tex_a_mac.a * 0.60 + tex_a_mic.a * 0.40, 0.0, 1.0);
	float baked_rough = clamp(tex_nr_mac.a * 0.55 + tex_nr_mic.a * 0.45, 0.25, 0.96);

	// Unpack tangent-space micro-normals from baked 512x512 seamless normal map
	vec2 n_mac = (tex_nr_mac.rg * 2.0 - 1.0);
	vec2 n_mic = (tex_nr_mic.rg * 2.0 - 1.0);
	vec2 tex_grad = n_mac * 0.58 + n_mic * 0.42;

	float n_fine = fbm(p * 0.42);

	// Smooth reflective rain-damp puddle basins (clean dark mirror pools catching braziers & VFX)
	float basin_n = fbm(p * 0.21 + vec2(-2.7, 3.9));
	float puddle_raw = smoothstep(0.55, 0.68, basin_n - stone_h * 0.07);
	float puddle_ring_bias = smoothstep(1.1, 2.6, r) * smoothstep(29.5, 22.0, r);
	float puddle = clamp(puddle_raw * puddle_ring_bias * (1.0 - gold_raw * 0.72), 0.0, 1.0);
	float damp_halo = smoothstep(0.46, 0.62, basin_n - stone_h * 0.05) * puddle_ring_bias;

	// Drifted volcanic ash & outer mossy mortar crevices
	float ash_n = fbm(p * 0.18 + vec2(4.1, 2.7));
	float ash_mask = smoothstep(0.52, 0.84, ash_n) * (1.0 - damp_halo * 0.88);
	float moss_n = fbm(p * 0.24 + vec2(-7.3, 5.2));
	float moss_seam = mix(1.0, 0.24, mortar);
	float moss_mask = smoothstep(0.42, 0.78, moss_n + baked_grime * 0.18) * smoothstep(5.4, 16.5, r) * moss_seam * (1.0 - puddle * 0.85);

	// Weathered dark Leyndell basalt albedo driven by baked 512x512 stone grain
	vec3 basalt_tint = mix(vec3(0.095, 0.096, 0.112), vec3(0.185, 0.175, 0.165), stone_h * 0.55 + n_fine * 0.45);
	vec3 col = basalt_tint * (0.42 + 1.25 * baked_alb);
	vec3 ash_col = vec3(0.155, 0.140, 0.125);
	vec3 moss_col = vec3(0.038, 0.068, 0.042);

	col = mix(col, ash_col, ash_mask * 0.34);
	col = mix(col, moss_col, moss_mask * 0.46);
	float dist_mortar_soft = smoothstep(10.0, 28.0, r);
	col *= mix(mix(0.36, 0.56, dist_mortar_soft), 1.0, mortar);
	col *= mix(1.0, 0.78, baked_grime * 0.45);

	// Tarnished-gold Great Rune sanctuary medallion inlay with brushed patina
	float patina = 0.52 + 0.48 * tex_a_mic.r;
	float gold_inlay = gold_raw * patina * (1.0 - ash_mask * 0.35);
	vec3 gold_col = mix(vec3(0.40, 0.28, 0.10), vec3(0.78, 0.58, 0.22), tex_a_mic.r);
	col = mix(col, gold_col, clamp(gold_inlay * 0.88, 0.0, 0.92));

	// Darken damp halo & standing rain puddles
	col *= mix(1.0, 0.74, damp_halo * 0.5);
	col *= mix(1.0, 0.48, puddle);

	// Outer cliff drop vignette
	float edge_fade = smoothstep(32.0, 28.2, r);
	col *= mix(0.42, 1.0, edge_fade);

	// Compose bevel normal + baked 512x512 stone micro-normal; mirror-flat inside rain puddles
	float top_mask = smoothstep(0.60, 0.95, world_norm.y);
	vec2 combined_grad = bevel_grad * 0.11 + tex_grad * 0.34 * mix(1.0, 0.35, gold_inlay);
	vec2 eff_grad = mix(combined_grad, vec2(0.0), puddle * 0.96);
	vec3 n_top = normalize(vec3(-eff_grad.x, 1.0, -eff_grad.y));
	vec3 n_world = normalize(mix(world_norm, n_top, top_mask));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	float dry_rough = clamp(baked_rough * 0.84 + (1.0 - mortar) * 0.26 + ash_mask * 0.18 - gold_inlay * 0.28 - damp_halo * 0.14, 0.24, 0.96);
	float wet_rough = mix(0.14, 0.075, puddle);

	ALBEDO = col;
	METALLIC = mix(mix(0.05, 0.82, gold_inlay), 0.12, puddle * 0.65);
	ROUGHNESS = mix(dry_rough, wet_rough, puddle);
	SPECULAR = mix(0.48, 0.88, max(puddle, damp_halo * 0.45));
	EMISSION = gold_col * gold_inlay * 0.15;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("u_stone_albedo", stone_tex["albedo"])
	mat.set_shader_parameter("u_stone_norm_rough", stone_tex["normal_rough"])
	return mat


func _make_gothic_stone_material(base_tint: Color, moss_strength := 0.35, stone_tex: Dictionary = {}) -> ShaderMaterial:
	if _gothic_stone_shader == null:
		var sh := Shader.new()
		if OS.has_feature("web"):
			sh.code = """
shader_type spatial;
render_mode cull_back;

uniform vec3 base_tint = vec3(0.11, 0.10, 0.095);
uniform float moss_strength = 0.35;
uniform float use_stone_tex = 0.0;
uniform float use_vcol = 0.0;
uniform sampler2D u_stone_albedo : filter_linear_mipmap, repeat_enable;
uniform sampler2D u_stone_norm_rough : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_norm;
varying vec4 v_tint;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_tint = COLOR;
}

void fragment() {
	vec3 eff_tint = use_vcol > 0.5 ? v_tint.rgb : base_tint;
	float eff_moss = use_vcol > 0.5 ? v_tint.a : moss_strength;
	vec2 tri_uv = abs(world_norm.y) > 0.7 ? world_pos.xz : vec2(world_pos.x + world_pos.z, world_pos.y);
	float course = smoothstep(0.0, 0.06, fract(world_pos.y * 1.15)) * smoothstep(0.0, 0.06, 1.0 - fract(world_pos.y * 1.15));
	vec4 ta = texture(u_stone_albedo, tri_uv * 0.34);
	vec4 tnr = texture(u_stone_norm_rough, tri_uv * 0.34);
	float n1 = ta.r;

	vec3 stone = eff_tint * (0.45 + 1.30 * ta.rgb) * (0.84 + 0.30 * n1);
	float rough_val = clamp(tnr.a * 0.92, 0.44, 0.96);

	if (use_stone_tex > 0.5) {
		vec2 ng = (tnr.rg * 2.0 - 1.0) * 0.24;
		vec3 up_ref = abs(world_norm.y) > 0.85 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
		vec3 t_ax = normalize(cross(up_ref, world_norm));
		vec3 b_ax = normalize(cross(world_norm, t_ax));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(world_norm + t_ax * ng.x + b_ax * ng.y), 0.0)).xyz);
	}

	stone *= mix(0.66, 1.0, course);
	float ash_top = smoothstep(0.55, 0.92, world_norm.y) * smoothstep(0.35, 0.78, n1);
	stone = mix(stone, vec3(0.165, 0.150, 0.136), ash_top * 0.42);
	float moss = smoothstep(1.85, 0.15, world_pos.y) * smoothstep(0.40, 0.78, n1) * eff_moss;
	stone = mix(stone, vec3(0.042, 0.072, 0.044), moss);

	ALBEDO = stone;
	METALLIC = 0.07;
	ROUGHNESS = clamp(rough_val + ash_top * 0.10, 0.44, 0.96);
	SPECULAR = 0.44;
}
"""
		else:
			sh.code = """
shader_type spatial;
render_mode cull_back;

uniform vec3 base_tint = vec3(0.11, 0.10, 0.095);
uniform float moss_strength = 0.35;
uniform float use_stone_tex = 0.0;
uniform sampler2D u_stone_albedo : filter_linear_mipmap, repeat_enable;
uniform sampler2D u_stone_norm_rough : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.09;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 tri_uv = abs(world_norm.y) > 0.7 ? world_pos.xz : vec2(world_pos.x + world_pos.z, world_pos.y);
	float course = smoothstep(0.0, 0.06, fract(world_pos.y * 1.15)) * smoothstep(0.0, 0.06, 1.0 - fract(world_pos.y * 1.15));
	float n1 = fbm(tri_uv * 0.85);
	float n2 = vnoise(tri_uv * 4.2);

	vec3 stone = base_tint * (0.72 + 0.56 * n1) * (0.88 + 0.24 * n2);
	float rough_val = clamp(0.84 - n2 * 0.14, 0.56, 0.96);

	if (use_stone_tex > 0.5) {
		vec4 ta = texture(u_stone_albedo, tri_uv * 0.34);
		vec4 tnr = texture(u_stone_norm_rough, tri_uv * 0.34);
		stone = base_tint * (0.45 + 1.30 * ta.rgb) * (0.82 + 0.34 * n1);
		rough_val = clamp(tnr.a * 0.92, 0.44, 0.96);
		vec2 ng = (tnr.rg * 2.0 - 1.0) * 0.24;
		vec3 up_ref = abs(world_norm.y) > 0.85 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
		vec3 t_ax = normalize(cross(up_ref, world_norm));
		vec3 b_ax = normalize(cross(world_norm, t_ax));
		vec3 perturbed = normalize(world_norm + t_ax * ng.x + b_ax * ng.y);
		NORMAL = normalize((VIEW_MATRIX * vec4(perturbed, 0.0)).xyz);
	}

	stone *= mix(0.66, 1.0, course);

	// Drifted volcanic ash on upward-facing carved ledges
	float ash_top = smoothstep(0.55, 0.92, world_norm.y) * smoothstep(0.35, 0.78, n1);
	stone = mix(stone, vec3(0.165, 0.150, 0.136), ash_top * 0.42);

	// Moss creeping near column bases
	float moss = smoothstep(1.85, 0.15, world_pos.y) * smoothstep(0.40, 0.78, n1) * moss_strength;
	stone = mix(stone, vec3(0.042, 0.072, 0.044), moss);

	ALBEDO = stone;
	METALLIC = 0.07;
	ROUGHNESS = clamp(rough_val + ash_top * 0.10, 0.44, 0.96);
	SPECULAR = 0.44;
}
"""
		_gothic_stone_shader = sh
	var mat := ShaderMaterial.new()
	mat.shader = _gothic_stone_shader
	mat.set_shader_parameter("base_tint", Vector3(base_tint.r, base_tint.g, base_tint.b))
	mat.set_shader_parameter("moss_strength", moss_strength)
	if stone_tex.has("albedo") and stone_tex.has("normal_rough"):
		mat.set_shader_parameter("use_stone_tex", 1.0)
		mat.set_shader_parameter("u_stone_albedo", stone_tex["albedo"])
		mat.set_shader_parameter("u_stone_norm_rough", stone_tex["normal_rough"])
	return mat


func _make_erdtree_trunk_material() -> ShaderMaterial:
	var sh := Shader.new()
	if OS.has_feature("web"):
		sh.code = """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_noise_atlas : repeat_enable, filter_linear_mipmap;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 ns = texture(u_noise_atlas, vec2(UV.x * 2.2 + UV.y * 0.4, UV.y * 1.1 - TIME * 0.015));
	float bark_ridge = ns.r * 0.65 + ns.b * 0.35;
	float filigree = smoothstep(0.55, 0.88, ns.b) * smoothstep(0.32, 0.78, ns.r);
	float sap_vein = max(smoothstep(0.58, 0.88, bark_ridge) * 0.72, filigree * 1.05);

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.4);
	float pulse = 0.90 + 0.10 * sin(TIME * 1.05 - world_pos.y * 0.22);
	float root_vis = smoothstep(-9.8, -0.5, world_pos.y);
	float height_glow = smoothstep(-4.0, 18.0, world_pos.y);

	vec3 wood_col = mix(vec3(0.16, 0.085, 0.022), vec3(0.56, 0.32, 0.070), bark_ridge);
	vec3 glow_col = mix(vec3(0.92, 0.48, 0.08), vec3(1.68, 1.16, 0.36), clamp(filigree * 0.75 + fresnel * 0.48 + height_glow * 0.35, 0.0, 1.0));

	ALBEDO = mix(vec3(0.065, 0.046, 0.052), wood_col, root_vis);
	ROUGHNESS = 0.64;
	METALLIC = 0.22;
	EMISSION = glow_col * (0.58 + 0.65 * sap_vein + 0.72 * fresnel) * pulse * root_vis * (0.76 + 0.42 * height_glow);
}
"""
		var wmat := ShaderMaterial.new()
		wmat.shader = sh
		wmat.set_shader_parameter("u_noise_atlas", SHADERS.get_noise_atlas())
		return wmat
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 29.7);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Organic gnarled golden-bark channels & patchy glowing filigree sap veins (no uniform pinstripes)
	float warp_x = vnoise(vec2(UV.x * 5.0, UV.y * 3.2)) * 1.35;
	vec2 bark_uv = vec2(UV.x * 14.0 + UV.y * 2.6 + warp_x, UV.y * 5.2);
	float stria1 = vnoise(bark_uv * vec2(1.0, 0.45));
	float stria2 = vnoise(bark_uv * vec2(2.4, 0.85) + vec2(0.0, -TIME * 0.06));
	float bark_ridge = stria1 * 0.65 + stria2 * 0.35;

	float vein_patch = smoothstep(0.32, 0.78, vnoise(vec2(UV.x * 6.5 + 1.7, UV.y * 2.4 - 0.8)));
	float vein_line = 1.0 - abs(fract(UV.x * 6.0 + UV.y * 1.6 + stria1 * 0.85 + warp_x * 0.4) - 0.5) * 2.0;
	float filigree = pow(clamp(vein_line, 0.0, 1.0), 4.8) * vein_patch * smoothstep(0.34, 0.78, stria2);
	float sap_vein = max(smoothstep(0.58, 0.88, bark_ridge) * 0.72, filigree * 1.05);

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.4);

	// Living ascending golden grace pulse
	float pulse = 0.90 + 0.10 * sin(TIME * 1.05 - world_pos.y * 0.22);

	// Soft blend at deep roots where trunk rises out of the sea of clouds
	float root_vis = smoothstep(-9.8, -0.5, world_pos.y);
	float height_glow = smoothstep(-4.0, 18.0, world_pos.y);

	vec3 wood_dark = vec3(0.16, 0.085, 0.022);
	vec3 wood_gold = vec3(0.56, 0.32, 0.070);
	vec3 wood_col = mix(wood_dark, wood_gold, bark_ridge);
	vec3 cloud_mist = vec3(0.065, 0.046, 0.052);

	vec3 emit_amber = vec3(0.92, 0.48, 0.08);
	vec3 emit_hot = vec3(1.68, 1.16, 0.36);
	vec3 glow_col = mix(emit_amber, emit_hot, clamp(filigree * 0.75 + fresnel * 0.48 + height_glow * 0.35, 0.0, 1.0));

	ALBEDO = mix(cloud_mist, wood_col, root_vis);
	ROUGHNESS = 0.64;
	METALLIC = 0.22;
	float emit_str = (0.58 + 0.65 * sap_vein + 0.72 * fresnel) * pulse * root_vis * (0.76 + 0.42 * height_glow);
	EMISSION = glow_col * emit_str;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_erdtree_frond_material() -> ShaderMaterial:
	var sh := Shader.new()
	if OS.has_feature("web"):
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D u_noise_atlas : repeat_enable, filter_linear_mipmap;
varying vec3 world_pos;
varying float v_seed;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway_w = pow(clamp(UV.y, 0.0, 1.0), 1.35);
	float phase = wp.x * 0.14 + wp.z * 0.11 + wp.y * 0.09;
	VERTEX.x += sin(TIME * 0.90 + phase) * 0.36 * sway_w;
	VERTEX.z += cos(TIME * 0.75 + phase * 1.3) * 0.28 * sway_w;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_seed = fract(sin(dot(floor(wp.xz * 0.5), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float x_fade = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x);
	float top_fade = smoothstep(0.0, 0.14, uv.y);

	vec4 n1 = texture(u_noise_atlas, vec2(uv.x * 1.35 + world_pos.x * 0.02, uv.y * 0.85 + world_pos.y * 0.015));
	vec4 n2 = texture(u_noise_atlas, vec2(uv.x * 2.4 + world_pos.z * 0.02, uv.y * 0.65 - TIME * 0.008));
	float canopy_vol = n1.r;
	float strands = n2.b;
	float fine_leaves = n2.a;
	float sparkle = smoothstep(0.76, 0.95, n1.a);

	float density_field = mix(canopy_vol * 0.75 + fine_leaves * 0.35, strands * 0.65 + fine_leaves * 0.42, smoothstep(0.35, 0.85, uv.y));
	float hem_cutoff = 0.66 + 0.34 * strands;
	float bot_fade = smoothstep(hem_cutoff, hem_cutoff - 0.34, uv.y);
	float leaf_mask = smoothstep(0.20, 0.66, density_field);

	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float alpha = x_fade * top_fade * bot_fade * leaf_mask * smoothstep(0.04, 0.28, ndv) * 0.84;
	if (alpha < 0.015) { discard; }

	float height_t = smoothstep(4.0, 23.0, world_pos.y);
	float crown_sun = smoothstep(0.65, 0.08, uv.y);
	float pulse = 0.93 + 0.07 * sin(TIME * 0.85 + world_pos.y * 0.15 + v_seed * 6.28);

	vec3 col = mix(vec3(0.66, 0.27, 0.032), vec3(1.42, 0.82, 0.14), clamp(canopy_vol * 0.52 + height_t * 0.38 + crown_sun * 0.34, 0.0, 1.0));
	col = mix(col, vec3(1.98, 1.44, 0.48), clamp(sparkle * 0.65 + height_t * 0.30 * crown_sun + fine_leaves * 0.20, 0.0, 1.0));
	ALBEDO = col * pulse;
	ALPHA = clamp(alpha, 0.0, 0.86);
}
"""
		var wmat := ShaderMaterial.new()
		wmat.shader = sh
		wmat.set_shader_parameter("u_noise_atlas", SHADERS.get_noise_atlas())
		return wmat
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

varying vec3 world_pos;
varying float v_seed;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 31.7);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.08;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway_w = pow(clamp(UV.y, 0.0, 1.0), 1.35);
	float phase = wp.x * 0.14 + wp.z * 0.11 + wp.y * 0.09;
	VERTEX.x += sin(TIME * 0.90 + phase) * 0.36 * sway_w;
	VERTEX.z += cos(TIME * 0.75 + phase * 1.3) * 0.28 * sway_w;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_seed = fract(sin(dot(floor(wp.xz * 0.5), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// Lush translucent golden Erdtree leaf-bough drapes with wispy weeping fringes (NO hard blobs, NO palm spikes)
	vec2 uv = UV;
	float x_fade = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x);
	float top_fade = smoothstep(0.0, 0.14, uv.y);

	// Soft lush dappled foliage canopy above transitioning into delicate hanging golden leaf strands below
	vec2 canopy_uv = vec2(uv.x * 6.2 + world_pos.x * 0.08, uv.y * 3.8 + world_pos.y * 0.05);
	vec2 strand_uv = vec2(uv.x * 10.5 + world_pos.z * 0.08, uv.y * 2.1 - TIME * 0.014);
	float canopy_vol = fbm(canopy_uv);
	float strands = fbm(strand_uv);
	float fine_leaves = vnoise(vec2(uv.x * 22.0 + world_pos.x * 0.14, uv.y * 16.0 + canopy_vol * 1.3));
	float sparkle = smoothstep(0.74, 0.95, vnoise(vec2(uv.x * 34.0, uv.y * 20.0 - TIME * 0.16)));

	float density_field = mix(canopy_vol * 0.75 + fine_leaves * 0.35, strands * 0.65 + fine_leaves * 0.42, smoothstep(0.35, 0.85, uv.y));
	float hem_cutoff = 0.66 + 0.34 * strands;
	float bot_fade = smoothstep(hem_cutoff, hem_cutoff - 0.34, uv.y);
	float leaf_mask = smoothstep(0.20, 0.66, density_field);

	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float view_soft = smoothstep(0.04, 0.28, ndv);

	float alpha = x_fade * top_fade * bot_fade * leaf_mask * view_soft * 0.84;
	if (alpha < 0.015) {
		discard;
	}

	float height_t = smoothstep(4.0, 23.0, world_pos.y);
	float crown_sun = smoothstep(0.65, 0.08, uv.y);
	float pulse = 0.93 + 0.07 * sin(TIME * 0.85 + world_pos.y * 0.15 + v_seed * 6.28);

	// Rich molten Elden Ring Erdtree amber-gold palette (deep burnished gold core -> luminous sunlit gold tips)
	vec3 amber_deep = vec3(0.66, 0.27, 0.032);
	vec3 gold_rich = vec3(1.42, 0.82, 0.14);
	vec3 crown_incand = vec3(1.98, 1.44, 0.48);

	vec3 col = mix(amber_deep, gold_rich, clamp(canopy_vol * 0.52 + height_t * 0.38 + crown_sun * 0.34, 0.0, 1.0));
	col = mix(col, crown_incand, clamp(sparkle * 0.65 + height_t * 0.30 * crown_sun + fine_leaves * 0.20, 0.0, 1.0));

	ALBEDO = col * pulse;
	ALPHA = clamp(alpha, 0.0, 0.86);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_erdtree_grace_ribbon_material() -> ShaderMaterial:
	var sh := Shader.new()
	if OS.has_feature("web"):
		sh.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform sampler2D u_noise_atlas : repeat_enable, filter_linear_mipmap;

void vertex() {
	float h_t = clamp(UV.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * 0.85 + h_t * 4.2 + VERTEX.z * 0.25) * 0.45 * h_t;
	VERTEX.z += cos(TIME * 0.72 + h_t * 3.6 - VERTEX.x * 0.25) * 0.45 * h_t;
}

void fragment() {
	float x_env = pow(max(0.0, sin(clamp(UV.x, 0.0, 1.0) * 3.14159265)), 1.7);
	float y_env = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.22, UV.y);
	vec4 ns = texture(u_noise_atlas, vec2(UV.x * 1.2, UV.y * 1.1 - TIME * 0.12));
	float filament = smoothstep(0.28, 0.86, ns.b * 0.65 + ns.r * 0.45);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float strength = x_env * y_env * filament * smoothstep(0.04, 0.28, ndv);
	ALBEDO = mix(vec3(1.10, 0.65, 0.14), vec3(1.85, 1.46, 0.72), ns.a) * strength * 0.46;
	ALPHA = clamp(strength * 0.52, 0.0, 0.55);
}
"""
		var wmat := ShaderMaterial.new()
		wmat.shader = sh
		wmat.set_shader_parameter("u_noise_atlas", SHADERS.get_noise_atlas())
		return wmat
	sh.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.3);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	float h_t = clamp(UV.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * 0.85 + h_t * 4.2 + VERTEX.z * 0.25) * 0.45 * h_t;
	VERTEX.z += cos(TIME * 0.72 + h_t * 3.6 - VERTEX.x * 0.25) * 0.45 * h_t;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Rising ethereal golden energy filaments ascending from the Erdtree crown into twilight sky
	float x_env = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	x_env = pow(max(0.0, x_env), 1.7);
	float y_env = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.22, UV.y);

	float flow1 = vnoise(vec2(UV.x * 5.0, UV.y * 4.5 - TIME * 0.42));
	float flow2 = vnoise(vec2(UV.x * 11.0 + 2.3, UV.y * 9.0 - TIME * 0.78));
	float filament = smoothstep(0.28, 0.86, flow1 * 0.65 + flow2 * 0.45);

	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float view_soft = smoothstep(0.04, 0.28, ndv);

	float strength = x_env * y_env * filament * view_soft;
	vec3 col = mix(vec3(1.10, 0.65, 0.14), vec3(1.85, 1.46, 0.72), flow2);

	ALBEDO = col * strength * 0.46;
	ALPHA = clamp(strength * 0.52, 0.0, 0.55);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_erdtree_halo_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

void vertex() {
	// Full camera-facing soft billboard preserving node scale (zero hard sphere silhouette)
	vec3 sc = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sc.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sc.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sc.z, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r2 = dot(p, p);
	float r = sqrt(r2);
	float ang = (r > 1e-5) ? atan(p.y, p.x) : 0.0;

	// Smooth Gaussian atmospheric halo + subtle cathedral ray shimmer
	float gauss = exp(-r2 * 4.2) * smoothstep(1.0, 0.28, r);
	float rays = 0.88 + 0.12 * sin(ang * 9.0 + TIME * 0.25) * cos(ang * 5.0 - TIME * 0.18);
	float pulse = 0.92 + 0.08 * sin(TIME * 0.75);

	vec3 inner_col = vec3(1.25, 0.88, 0.32);
	vec3 outer_col = vec3(0.68, 0.34, 0.07);
	vec3 col = mix(inner_col, outer_col, smoothstep(0.0, 0.72, r));

	ALBEDO = col * gauss * rays * pulse * 0.30;
	ALPHA = clamp(gauss * 0.34, 0.0, 0.36);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_cloud_sea_material(layer_speed: float, layer_alpha: float, warm_boost: float, seed_off: Vector2) -> ShaderMaterial:
	var is_web := OS.has_feature("web")
	if _cloud_sea_shader == null:
		var sh := Shader.new()
		if is_web:
			sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D u_noise_atlas : repeat_enable, filter_linear_mipmap;
uniform float u_speed = 0.012;
uniform float u_alpha = 0.88;
uniform float u_warm_boost = 1.22;
uniform vec2 u_seed_off = vec2(0.0, 0.0);
uniform float u_inner_r = 25.0;
uniform float u_outer_r = 176.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);
	float radial_env = smoothstep(u_inner_r, u_inner_r + 14.0, r) * smoothstep(u_outer_r, u_outer_r - 36.0, r);
	if (radial_env < 0.005) { discard; }

	vec2 drift = vec2(TIME * u_speed, -TIME * u_speed * 0.55);
	vec2 uv_c = p * 0.0055 + u_seed_off * 0.1 + drift * 0.25;
	vec4 n1 = texture(u_noise_atlas, uv_c);
	vec4 n2 = texture(u_noise_atlas, uv_c * 2.1 - drift * 0.45 + vec2(n1.r * 0.16, -n1.b * 0.12));
	float billow = smoothstep(0.24, 0.78, n1.r * 0.72 + n2.r * 0.28);

	vec2 erd_dir = normalize(vec2(0.110, -0.986));
	vec2 moon_dir = normalize(vec2(-0.228, -0.966));
	vec2 p_dir = normalize(p + vec2(1e-4, 0.0));
	float erd_az = pow(max(0.0, dot(p_dir, erd_dir)), 1.75);
	float moon_az = pow(max(0.0, dot(p_dir, moon_dir)), 2.2);
	float crest_lit = clamp((n1.r - n2.r) * 2.4 + 0.42, 0.0, 1.0);

	vec3 col = mix(vec3(0.015, 0.019, 0.042), vec3(0.044, 0.042, 0.068), billow);
	float gold_kiss = crest_lit * (0.18 + 0.82 * erd_az) * smoothstep(26.0, 75.0, r);
	col = mix(col, vec3(0.46, 0.25, 0.082) * u_warm_boost, clamp(gold_kiss * 0.66, 0.0, 0.82));
	col += vec3(0.14, 0.18, 0.30) * crest_lit * moon_az * 0.32;

	vec3 horizon_mist = mix(vec3(0.024, 0.022, 0.042), vec3(0.11, 0.055, 0.026), erd_az);
	col = mix(col, horizon_mist, smoothstep(82.0, u_outer_r - 12.0, r) * 0.55);

	ALBEDO = col;
	ALPHA = clamp(billow * radial_env * u_alpha, 0.0, 0.96);
}
"""
		else:
			sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float u_speed = 0.012;
uniform float u_alpha = 0.84;
uniform float u_warm_boost = 1.0;
uniform vec2 u_seed_off = vec2(0.0, 0.0);
uniform float u_inner_r = 28.0;
uniform float u_outer_r = 165.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.73));
	p += dot(p, p + 34.57);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.02 + vec2(1.7, 2.9);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);
	float inner_fade = smoothstep(u_inner_r, u_inner_r + 14.0, r);
	float outer_fade = smoothstep(u_outer_r, u_outer_r - 36.0, r);
	float radial_env = inner_fade * outer_fade;
	if (radial_env < 0.005) {
		discard;
	}

	vec2 drift = vec2(TIME * u_speed, -TIME * u_speed * 0.55);
	vec2 uv_c = p * 0.024 + u_seed_off + drift;
	float warp = fbm(uv_c * 0.72 + vec2(3.1, -2.4));
	float c0 = fbm(uv_c + vec2(warp * 0.85, -warp * 0.60));
	float c_detail = vnoise(p * 0.085 - drift * 1.8 + vec2(warp * 1.2, 0.7));

	float billow = smoothstep(0.26, 0.76, c0 * 0.78 + c_detail * 0.22);

	// Directional derivative lighting facing the golden Erdtree & cool moon
	vec2 erd_dir = normalize(vec2(0.110, -0.986));
	vec2 moon_dir = normalize(vec2(-0.228, -0.966));
	vec2 p_dir = normalize(p + vec2(1e-4, 0.0));
	float erd_az = pow(max(0.0, dot(p_dir, erd_dir)), 1.75);
	float moon_az = pow(max(0.0, dot(p_dir, moon_dir)), 2.2);

	float c_towards_erd = fbm(uv_c + erd_dir * 0.22 + vec2(warp * 0.85, -warp * 0.60));
	float crest_lit = clamp((c0 - c_towards_erd) * 3.4 + 0.34, 0.0, 1.0);

	// Deep nocturnal indigo cloud troughs -> smoky twilight violet -> sunlit molten-gold crests
	vec3 trough_col = vec3(0.015, 0.019, 0.042);
	vec3 mid_col = vec3(0.044, 0.042, 0.068);
	vec3 gold_rim = vec3(0.46, 0.25, 0.082) * u_warm_boost;
	vec3 moon_rim = vec3(0.14, 0.18, 0.30);

	vec3 col = mix(trough_col, mid_col, billow);
	float gold_kiss = crest_lit * (0.18 + 0.82 * erd_az) * smoothstep(26.0, 75.0, r);
	col = mix(col, gold_rim, clamp(gold_kiss * 0.66, 0.0, 0.82));
	col += moon_rim * crest_lit * moon_az * 0.32;

	// Blend gently into twilight horizon mist at extreme outer distance
	vec3 horizon_mist = mix(vec3(0.024, 0.022, 0.042), vec3(0.11, 0.055, 0.026), erd_az);
	float dist_blend = smoothstep(82.0, u_outer_r - 12.0, r);
	col = mix(col, horizon_mist, dist_blend * 0.55);

	ALBEDO = col;
	ALPHA = clamp(billow * radial_env * u_alpha, 0.0, 0.96);
}
"""
		_cloud_sea_shader = sh
	var mat := ShaderMaterial.new()
	mat.shader = _cloud_sea_shader
	if is_web:
		mat.set_shader_parameter("u_noise_atlas", SHADERS.get_noise_atlas())
	mat.set_shader_parameter("u_speed", layer_speed)
	mat.set_shader_parameter("u_alpha", layer_alpha)
	mat.set_shader_parameter("u_warm_boost", warm_boost)
	mat.set_shader_parameter("u_seed_off", seed_off)
	return mat


func _make_cloud_bank_material() -> ShaderMaterial:
	var sh := Shader.new()
	if OS.has_feature("web"):
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D u_noise_atlas : repeat_enable, filter_linear_mipmap;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float x_env = smoothstep(0.0, 0.28, uv.x) * smoothstep(1.0, 0.72, uv.x);
	float y_env = smoothstep(0.0, 0.34, uv.y) * smoothstep(1.0, 0.26, uv.y);

	float n1 = texture(u_noise_atlas, vec2(uv.x * 0.95 + TIME * 0.005 + world_pos.x * 0.008, uv.y * 0.65)).r;
	float puff = smoothstep(0.28, 0.78, n1) * x_env * y_env;
	if (puff < 0.01) { discard; }

	vec2 erd_dir = normalize(vec2(0.110, -0.986));
	float erd_az = pow(max(0.0, dot(normalize(world_pos.xz + vec2(1e-4, 0.0)), erd_dir)), 1.8);
	float top_lit = smoothstep(0.25, 0.88, 1.0 - uv.y);

	vec3 rim_c = mix(vec3(0.09, 0.11, 0.19), vec3(0.42, 0.23, 0.085), erd_az);
	ALBEDO = mix(vec3(0.022, 0.025, 0.050), rim_c, top_lit * (0.45 + 0.55 * n1));
	ALPHA = clamp(puff * 0.62, 0.0, 0.68);
}
"""
		var wmat := ShaderMaterial.new()
		wmat.shader = sh
		wmat.set_shader_parameter("u_noise_atlas", SHADERS.get_noise_atlas())
		return wmat
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 31.3);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float x_env = smoothstep(0.0, 0.28, uv.x) * smoothstep(1.0, 0.72, uv.x);
	float y_env = smoothstep(0.0, 0.34, uv.y) * smoothstep(1.0, 0.26, uv.y);

	float n1 = fbm(vec2(uv.x * 3.8 + TIME * 0.015 + world_pos.x * 0.03, uv.y * 2.6));
	float puff = smoothstep(0.28, 0.78, n1) * x_env * y_env;
	if (puff < 0.01) {
		discard;
	}

	vec2 erd_dir = normalize(vec2(0.110, -0.986));
	float erd_az = pow(max(0.0, dot(normalize(world_pos.xz + vec2(1e-4, 0.0)), erd_dir)), 1.8);
	float top_lit = smoothstep(0.25, 0.88, 1.0 - uv.y);

	vec3 base_c = vec3(0.022, 0.025, 0.050);
	vec3 rim_c = mix(vec3(0.09, 0.11, 0.19), vec3(0.42, 0.23, 0.085), erd_az);
	vec3 col = mix(base_c, rim_c, top_lit * (0.45 + 0.55 * n1));

	ALBEDO = col;
	ALPHA = clamp(puff * 0.62, 0.0, 0.68);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_distant_crag_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 world_pos;
varying vec3 world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 37.9);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 erd_dir = normalize(vec3(0.110, 0.24, -0.96));
	vec3 moon_dir = normalize(vec3(-0.228, 0.22, -0.95));
	float rim_erd = pow(max(0.0, dot(world_norm, erd_dir)), 2.0);
	float rim_moon = pow(max(0.0, dot(world_norm, moon_dir)), 2.6);
	float mist_h = smoothstep(-6.5, 13.5, world_pos.y);

	vec3 rock = vec3(0.032, 0.030, 0.042);
	vec3 mist = vec3(0.055, 0.045, 0.062);
	vec3 col = mix(mist, rock, mist_h);

	// Faint distant citadel warm torch/lancet window glints on vertical masonry faces
	float is_wall = 1.0 - smoothstep(0.35, 0.72, abs(world_norm.y));
	vec2 win_grid = vec2(world_pos.x * 0.42 + world_pos.z * 0.42, world_pos.y * 0.35);
	vec2 wid = floor(win_grid);
	vec2 wf = fract(win_grid) - 0.5;
	float wrnd = hash21(wid);
	float win_slit = step(0.92, wrnd) * smoothstep(0.14, 0.04, abs(wf.x)) * smoothstep(0.28, 0.06, abs(wf.y)) * is_wall * smoothstep(1.0, 9.0, world_pos.y);

	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.05;
	EMISSION = vec3(0.48, 0.27, 0.09) * rim_erd * mist_h * 0.42
		+ vec3(0.14, 0.20, 0.36) * rim_moon * mist_h * 0.24
		+ vec3(1.15, 0.70, 0.24) * win_slit * 0.55;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_ember_coal_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.9);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = local_pos.xz * 7.8;
	float n1 = vnoise(p);
	float n2 = vnoise(p * 2.4 + vec2(TIME * 0.32, -TIME * 0.22));
	float crack = 1.0 - smoothstep(0.16, 0.58, n1);
	float breathe = 0.78 + 0.22 * sin(TIME * 3.8 + n1 * 6.28318);
	float radial = smoothstep(0.48, 0.04, length(local_pos.xz));

	vec3 char_col = vec3(0.035, 0.028, 0.026);
	vec3 ember_hot = mix(vec3(1.35, 0.36, 0.04), vec3(2.15, 1.18, 0.34), n2);
	float glow = clamp((crack * 0.88 + 0.28) * radial * breathe, 0.0, 1.0);

	ALBEDO = char_col;
	ROUGHNESS = 0.86;
	EMISSION = ember_hot * glow * 1.85;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_brazier_flame_material(billboard_y: bool = true) -> ShaderMaterial:
	var sh := Shader.new()
	var bill_code := ""
	if billboard_y:
		bill_code = """
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - world_origin;
	to_cam.y = 0.0;
	vec3 fwd = length(to_cam) > 1e-4 ? normalize(to_cam) : vec3(0.0, 0.0, 1.0);
	vec3 right_v = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right_v * sc.x, 0.0),
		vec4(vec3(0.0, 1.0, 0.0) * sc.y, 0.0),
		vec4(fwd * sc.z, 0.0),
		vec4(world_origin, 1.0)
	);
"""
	sh.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

varying float v_phase;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 33.1);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	v_phase = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 2.3;
%s
}

void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y;
	float x_c = (uv.x - 0.5) * 2.0;
	float t = TIME + v_phase;

	// Multi-tongue lively Gothic brazier flame
	float sway = sin(t * 5.6 + y * 5.2) * 0.16 * y + cos(t * 9.4 - y * 7.8) * 0.06 * y;
	float n1 = vnoise(vec2((uv.x + sway * 0.6) * 4.2, y * 4.8 - t * 3.4));
	float n2 = vnoise(vec2((uv.x - sway * 0.4) * 8.6, y * 8.5 - t * 5.6));
	float turb = n1 * 0.62 + n2 * 0.38;

	// Split flame into central roaring main tongue + two flanking licking wisps
	float main_w = mix(0.86, 0.06, pow(max(0.0, y), 0.72));
	float main_t = smoothstep(main_w, main_w * 0.12, abs(x_c + sway + (turb - 0.5) * 0.52 * y));
	float side_l = smoothstep(0.36, 0.06, abs(x_c + 0.34 - sway * 0.7 + (n2 - 0.5) * 0.28)) * smoothstep(0.76, 0.18, y);
	float side_r = smoothstep(0.36, 0.06, abs(x_c - 0.34 + sway * 0.6 + (n1 - 0.5) * 0.28)) * smoothstep(0.72, 0.18, y);
	float shape = max(main_t, max(side_l, side_r) * 0.78);

	float v_mask = smoothstep(0.0, 0.14, y) * smoothstep(1.0, 0.18, y);
	float flame = shape * v_mask * smoothstep(0.16, 0.74, turb + (1.0 - y) * 0.48);

	// Incandescent white-gold heart -> molten amber-orange -> deep crimson curling tips
	vec3 tip_col = vec3(1.25, 0.22, 0.02);
	vec3 mid_col = vec3(1.85, 0.84, 0.16);
	vec3 hot_col = vec3(2.35, 1.85, 0.96);
	vec3 col = mix(tip_col, mid_col, smoothstep(0.18, 0.68, flame));
	col = mix(col, hot_col, smoothstep(0.62, 0.95, flame * (1.0 - y * 0.55)));

	ALBEDO = col * flame * 1.18;
	ALPHA = clamp(flame * 0.94, 0.0, 0.96);
}
""" % bill_code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_brazier_ember_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

varying float v_phase;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.3);
	return fract(p.x * p.y);
}

void vertex() {
	v_phase = MODEL_MATRIX[3].x * 2.1 - MODEL_MATRIX[3].z * 1.3;
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - world_origin;
	to_cam.y = 0.0;
	vec3 fwd = length(to_cam) > 1e-4 ? normalize(to_cam) : vec3(0.0, 0.0, 1.0);
	vec3 right_v = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right_v * sc.x, 0.0),
		vec4(vec3(0.0, 1.0, 0.0) * sc.y, 0.0),
		vec4(fwd * sc.z, 0.0),
		vec4(world_origin, 1.0)
	);
}

void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y;
	float x_c = (uv.x - 0.5) * 2.0;
	float t = TIME + v_phase;

	// Soft warm atmospheric torchlight halo above the fire bowl
	float halo_d = length(vec2(x_c * 1.15, (y - 0.24) * 1.55));
	float halo = exp(-halo_d * halo_d * 3.8) * 0.24;

	// Rising drifting glowing ember motes & heat shimmer sparks
	float sparks = 0.0;
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		vec2 grid = vec2(6.5 + fi * 4.0, 8.0 + fi * 4.5);
		vec2 suv = vec2(uv.x + sin(y * 5.0 + t * (1.8 + fi) + fi * 2.1) * 0.08, y - t * (0.45 + fi * 0.22));
		vec2 cell = floor(suv * grid);
		vec2 cf = fract(suv * grid) - 0.5;
		float rnd = hash21(cell + vec2(fi * 17.3, v_phase));
		if (rnd > 0.72) {
			vec2 off = vec2(hash21(cell + 13.7) - 0.5, hash21(cell + 29.1) - 0.5) * 0.65;
			float d = length((cf - off) * vec2(1.0, 0.65));
			float spark = smoothstep(0.16, 0.02, d) * smoothstep(0.04, 0.22, y) * smoothstep(0.98, 0.30, y);
			float x_keep = smoothstep(0.95, 0.25, abs(x_c));
			float flicker = 0.65 + 0.35 * sin(t * 14.0 + rnd * 40.0);
			sparks += spark * x_keep * flicker;
		}
	}

	vec3 col = vec3(1.15, 0.45, 0.08) * halo + vec3(2.2, 1.35, 0.42) * sparks * 1.35;
	float alpha = clamp(halo * 0.9 + sparks, 0.0, 0.95);
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


# --- Procedural CW-Outward Architectural & Sculpted Mesh Helpers ---

func _build_array_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _append_curved_limb(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	pts: Array[Vector3],
	radii: Array[float],
	radial_segs: int,
	flute_count: int = 0,
	flute_amp: float = 0.0
) -> void:
	var n_pts := pts.size()
	if n_pts < 2 or radii.size() != n_pts:
		return

	var base_v := verts.size()
	var stride := radial_segs + 1

	var prev_t := (pts[1] - pts[0]).normalized()
	var ref_up := Vector3.RIGHT if absf(prev_t.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var cur_r := prev_t.cross(ref_up).normalized()
	var cur_f := cur_r.cross(prev_t).normalized()

	for k in n_pts:
		var t_vec: Vector3
		if k == 0:
			t_vec = (pts[1] - pts[0]).normalized()
		elif k == n_pts - 1:
			t_vec = (pts[k] - pts[k - 1]).normalized()
		else:
			t_vec = (pts[k + 1] - pts[k - 1]).normalized()
		if t_vec.length_squared() < 1e-6:
			t_vec = prev_t

		# Parallel transport frame to avoid twisting along curved limbs
		var axis := prev_t.cross(t_vec)
		var sin_a := axis.length()
		if sin_a > 1e-5:
			var cos_a := clampf(prev_t.dot(t_vec), -1.0, 1.0)
			var rot_b := Basis(axis / sin_a, atan2(sin_a, cos_a))
			cur_r = (rot_b * cur_r).normalized()
			cur_f = cur_r.cross(t_vec).normalized()
			cur_r = t_vec.cross(cur_f).normalized()
		prev_t = t_vec

		var v_coord := float(k) / float(n_pts - 1)
		var rad_base := radii[k]
		var center := pts[k]

		for j in range(radial_segs + 1):
			var u := float(j) / float(radial_segs)
			var theta := u * TAU
			var radial_dir := (cur_r * cos(theta) + cur_f * sin(theta)).normalized()
			var r_mod := 1.0
			if flute_count > 0 and flute_amp > 0.0:
				r_mod += flute_amp * cos(theta * float(flute_count) + v_coord * 2.2)
			var pos := center + radial_dir * (rad_base * r_mod)
			verts.append(pos)
			norms.append(radial_dir)
			uvs.append(Vector2(u, v_coord))

	# CW outward winding verified: (a, d, c) and (a, c, b)
	for k in range(n_pts - 1):
		var row0 := base_v + k * stride
		var row1 := base_v + (k + 1) * stride
		for j in range(radial_segs):
			var a := row0 + j
			var b := row1 + j
			var c := row1 + j + 1
			var d := row0 + j + 1
			indices.append(a); indices.append(d); indices.append(c)
			indices.append(a); indices.append(c); indices.append(b)


func _build_fluted_pillar_mesh(r_bot: float, r_top: float, height: float, broken: bool, seed_val: int) -> ArrayMesh:
	var is_web := OS.has_feature("web")
	var segs := 24 if is_web else 36
	var rings := 6 if is_web else 10
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var break_dir := rng.randf_range(0.0, TAU)
	var break_tilt := rng.randf_range(0.22, 0.52) if broken else 0.0

	var stride := segs + 1
	for i in range(rings + 1):
		var vf := float(i) / float(rings)
		var base_r := lerpf(r_bot, r_top, vf)
		for j in range(segs + 1):
			var uf := float(j) / float(segs)
			var theta := uf * TAU
			# 12 carved concave Gothic flutes
			var flute := 1.0 - 0.075 * pow(maxf(0.0, sin(theta * 6.0)), 2.0)
			# Subtle carved mid-shaft banding collar
			var band := 0.0
			if absf(vf - 0.50) < 0.06:
				band = 0.055 * cos((vf - 0.50) / 0.06 * PI * 0.5)
			var rad := base_r * (flute + band)
			var y := vf * height
			if broken and i == rings:
				var jag := sin(theta - break_dir) * break_tilt + cos(theta * 3.0 + break_dir * 2.0) * 0.14
				y = maxf(height * 0.62, y + jag)
			var nx := cos(theta)
			var nz := sin(theta)
			verts.append(Vector3(nx * rad, y, nz * rad))
			norms.append(Vector3(nx, 0.0, nz))
			uvs.append(Vector2(uf, vf))

	for i in range(rings):
		var row0 := i * stride
		var row1 := (i + 1) * stride
		for j in range(segs):
			var a := row0 + j
			var b := row1 + j
			var c := row1 + j + 1
			var d := row0 + j + 1
			indices.append(a); indices.append(d); indices.append(c)
			indices.append(a); indices.append(c); indices.append(b)

	# Top cap closing the shattered or intact top face (CW outward looking from +Y)
	var top_center_y := height
	if broken:
		top_center_y = height - 0.12
	var center_idx := verts.size()
	verts.append(Vector3(0.0, top_center_y, 0.0))
	norms.append(Vector3.UP)
	uvs.append(Vector2(0.5, 0.5))

	var top_row_start := rings * stride
	for j in range(segs):
		var p0 := verts[top_row_start + j]
		var p1 := verts[top_row_start + j + 1]
		var vi0 := verts.size()
		verts.append(p0); norms.append(Vector3.UP); uvs.append(Vector2(0.0, 0.0))
		verts.append(p1); norms.append(Vector3.UP); uvs.append(Vector2(1.0, 0.0))
		# Viewed from +Y: theta increases from +X toward +Z (CW), so (center, p0, p1) is CW outward +Y
		indices.append(center_idx); indices.append(vi0); indices.append(vi0 + 1)

	return _build_array_mesh(verts, norms, uvs, indices)


func _build_arch_rib_mesh(span: float, rise: float, width: float, thickness: float, frac: float = 1.0) -> ArrayMesh:
	# Pointed Gothic stone arch rib springing from (0, 0, 0) toward (span, 0, 0)
	var steps := maxi(4, int(round(14.0 * clampf(frac, 0.25, 1.0))))
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	for i in range(steps + 1):
		var t := (float(i) / float(steps)) * clampf(frac, 0.25, 1.0)
		var x := t * span
		# Pointed Gothic arch profile (sharp apex at t = 0.5)
		var s := 1.0 - absf(t * 2.0 - 1.0)
		var y := rise * pow(maxf(0.0, s), 0.72)
		pts.append(Vector3(x, y, 0.0))
		var taper := 1.0 - 0.18 * (1.0 - absf(t * 2.0 - 1.0))
		radii.append(maxf(width, thickness) * 0.5 * taper)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	_append_curved_limb(verts, norms, uvs, indices, pts, radii, 6, 0, 0.0)
	return _build_array_mesh(verts, norms, uvs, indices)


func _build_crag_mesh(base_r: float, height: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# Compose 3 jagged volcanic rock spires into a rugged Farum Azula crag massif
	var spire_specs := [
		{"off": Vector3(0.0, 0.0, 0.0), "r": base_r, "h": height},
		{"off": Vector3(base_r * 0.72, -1.5, base_r * 0.22), "r": base_r * 0.68, "h": height * rng.randf_range(0.55, 0.78)},
		{"off": Vector3(-base_r * 0.65, -2.0, -base_r * 0.28), "r": base_r * 0.60, "h": height * rng.randf_range(0.42, 0.68)},
	]

	for sp in spire_specs:
		var off: Vector3 = sp["off"]
		var sr: float = float(sp["r"])
		var sh: float = float(sp["h"])
		var pts: Array[Vector3] = [
			off + Vector3(0.0, 0.0, 0.0),
			off + Vector3(rng.randf_range(-0.8, 0.8), sh * 0.38, rng.randf_range(-0.8, 0.8)),
			off + Vector3(rng.randf_range(-1.4, 1.4), sh * 0.76, rng.randf_range(-1.4, 1.4)),
			off + Vector3(rng.randf_range(-1.8, 1.8), sh, rng.randf_range(-1.8, 1.8)),
		]
		var rads: Array[float] = [sr, sr * 0.68, sr * 0.34, sr * 0.04]
		_append_curved_limb(verts, norms, uvs, indices, pts, rads, 7, 5, 0.22)

	return _build_array_mesh(verts, norms, uvs, indices)


func _append_weeping_frond_curtain(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	top_center: Vector3,
	width_dir: Vector3,
	out_dir: Vector3,
	width: float,
	drop: float,
	bow: float,
	flare: float
) -> void:
	# Curved, cupped vertical weeping leaf-curtain ribbon (UV.y = 0 at bough top, 1 at trailing tip)
	var is_web := OS.has_feature("web")
	var cols := 3 if is_web else 5
	var rows := 4 if is_web else 7
	var base_v := verts.size()
	var stride := cols + 1
	var w_dir := width_dir.normalized()
	var o_dir := out_dir.normalized()
	if o_dir.length_squared() < 1e-4:
		o_dir = Vector3.FORWARD

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		# Gentle tapering silhouette near the hanging bottom, slightly wider in upper-middle drape
		var row_w := width * (0.72 + 0.36 * sin(v * PI * 0.78)) * (1.0 - 0.32 * pow(v, 1.8))
		var y_off := -drop * v
		# Graceful weeping arch outward then gently cascading downward
		var out_off := sin(v * PI * 0.65) * flare + bow * (1.0 - pow(v * 2.0 - 1.0, 2.0)) * 0.45
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var xc := (u - 0.5) * 2.0
			# Subtle horizontal cupping so the curtain reads volumetrically from side angles
			var cup := (1.0 - xc * xc) * bow
			var arch_y := (1.0 - xc * xc) * (width * 0.12) * (1.0 - v * 0.65)
			var pos := top_center + w_dir * (xc * row_w * 0.5) + o_dir * (out_off + cup) + Vector3(0.0, y_off + arch_y, 0.0)
			var nrm := (o_dir + w_dir * (xc * 0.35) + Vector3(0.0, 0.18 * (1.0 - v), 0.0)).normalized()
			verts.append(pos)
			norms.append(nrm)
			uvs.append(Vector2(u, v))

	for r in range(rows):
		var r0 := base_v + r * stride
		var r1 := base_v + (r + 1) * stride
		for c in range(cols):
			var a := r0 + c
			var b := r1 + c
			var cc := r1 + c + 1
			var d := r0 + c + 1
			indices.append(a); indices.append(d); indices.append(cc)
			indices.append(a); indices.append(cc); indices.append(b)


func _append_grace_ribbon(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	ang_start: float,
	radius_bot: float,
	radius_top: float,
	y_bot: float,
	y_top: float,
	twist: float,
	ribbon_w: float
) -> void:
	# Rising spiraling translucent golden energy ribbon ascending from Erdtree into twilight sky
	var steps := 14
	var base_v := verts.size()
	for i in range(steps + 1):
		var v := float(i) / float(steps)
		var ang := ang_start + twist * v
		var rad := lerpf(radius_bot, radius_top, pow(v, 0.85))
		var y := lerpf(y_bot, y_top, v)
		var ca := cos(ang)
		var sa := sin(ang)
		var center := Vector3(ca * rad, y, sa * rad)
		var tan_dir := Vector3(-sa, 0.0, ca)
		var rad_dir := Vector3(ca, 0.0, sa)
		var w_half := ribbon_w * 0.5 * (0.65 + 0.55 * sin(v * PI))
		verts.append(center - tan_dir * w_half)
		norms.append(rad_dir)
		uvs.append(Vector2(0.0, v))
		verts.append(center + tan_dir * w_half)
		norms.append(rad_dir)
		uvs.append(Vector2(1.0, v))

	for i in range(steps):
		var r0 := base_v + i * 2
		var r1 := base_v + (i + 1) * 2
		indices.append(r0); indices.append(r0 + 1); indices.append(r1 + 1)
		indices.append(r0); indices.append(r1 + 1); indices.append(r1)


func _build_erdtree(arena: Node3D) -> void:
	var erd_root := Node3D.new()
	erd_root.name = "DistantErdtree"
	# Deep base nested inside the sea of clouds; soaring cathedral crown reaches high into twilight sky
	erd_root.position = Vector3(cos(ERDTREE_ANG) * ERDTREE_DIST, -10.5, sin(ERDTREE_ANG) * ERDTREE_DIST)
	erd_root.rotation.y = -ERDTREE_ANG + PI * 0.5
	arena.add_child(erd_root)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# 1. Monolithic soaring fluted cathedral central heart-trunk rising from the cloud chasm
	var trunk_pts: Array[Vector3] = [
		Vector3(0.0, -2.5, 0.0),
		Vector3(0.28, 3.8, 0.14),
		Vector3(-0.22, 10.4, -0.10),
		Vector3(0.16, 16.6, 0.08),
		Vector3(-0.08, 22.4, -0.05),
		Vector3(0.04, 27.8, 0.0),
		Vector3(0.0, 32.8, 0.0),
	]
	var trunk_rad: Array[float] = [5.40, 3.45, 2.38, 1.82, 1.28, 0.68, 0.20]
	_append_curved_limb(verts, norms, uvs, indices, trunk_pts, trunk_rad, 18, 10, 0.14)

	# 2. 6 Colossal sculpted buttress roots hugged tightly into the trunk waist & flaring smoothly into the clouds
	for r_idx in 6:
		var ra0 := float(r_idx) / 6.0 * TAU + 0.30
		var root_pts: Array[Vector3] = []
		var root_rads: Array[float] = []
		var steps := 7
		for s in range(steps):
			var t := float(s) / float(steps - 1)
			var ang := ra0 + t * 0.78
			# Stay closely embraced against the main trunk above y = 5, flaring broadly at base into clouds
			var rad := lerpf(9.6, 1.25, pow(t, 0.44))
			var y := lerpf(-2.8, 17.5, t)
			root_pts.append(Vector3(cos(ang) * rad, y, sin(ang) * rad))
			root_rads.append(lerpf(1.55, 0.72, t))
		_append_curved_limb(verts, norms, uvs, indices, root_pts, root_rads, 9, 5, 0.09)

	# Collect foliage drape anchor definitions along every soaring bough (ZERO spheres!)
	var f_verts := PackedVector3Array()
	var f_norms := PackedVector3Array()
	var f_uvs := PackedVector2Array()
	var f_indices := PackedInt32Array()

	# 3. Three ascending tiers of soaring gothic-cathedral weeping boughs (majestic layered Erdtree silhouette!)
	var bough_tiers := [
		# Tier 1: Grand sweeping lower cathedral arches
		{"a": 0.06, "y0": 14.6, "reach": 14.2, "apex": 24.4, "tip_y": 21.8, "r0": 1.05, "drop": 9.2, "w": 8.4},
		{"a": 3.08, "y0": 14.8, "reach": 14.8, "apex": 24.8, "tip_y": 22.2, "r0": 1.08, "drop": 9.4, "w": 8.6},
		{"a": 0.84, "y0": 15.4, "reach": 12.6, "apex": 25.0, "tip_y": 22.8, "r0": 0.94, "drop": 8.6, "w": 7.8},
		{"a": 2.30, "y0": 15.2, "reach": 12.8, "apex": 25.2, "tip_y": 22.8, "r0": 0.94, "drop": 8.6, "w": 7.8},
		{"a": -0.78, "y0": 15.0, "reach": 12.2, "apex": 24.4, "tip_y": 22.2, "r0": 0.92, "drop": 8.4, "w": 7.6},
		{"a": -2.36, "y0": 15.1, "reach": 12.4, "apex": 24.6, "tip_y": 22.4, "r0": 0.92, "drop": 8.4, "w": 7.6},
		# Tier 2: High cathedral rib boughs forming a lush gilded mid-crown
		{"a": 0.34, "y0": 19.0, "reach": 11.8, "apex": 30.2, "tip_y": 28.6, "r0": 0.84, "drop": 9.6, "w": 8.2},
		{"a": 2.80, "y0": 19.2, "reach": 12.0, "apex": 30.6, "tip_y": 28.8, "r0": 0.84, "drop": 9.8, "w": 8.2},
		{"a": 1.32, "y0": 19.8, "reach": 10.2, "apex": 31.0, "tip_y": 29.4, "r0": 0.78, "drop": 9.0, "w": 7.6},
		{"a": -1.36, "y0": 19.6, "reach": 10.4, "apex": 30.8, "tip_y": 29.2, "r0": 0.78, "drop": 9.0, "w": 7.6},
		{"a": -0.44, "y0": 19.4, "reach": 11.2, "apex": 30.0, "tip_y": 28.4, "r0": 0.80, "drop": 9.2, "w": 7.8},
		{"a": -2.70, "y0": 19.5, "reach": 11.4, "apex": 30.4, "tip_y": 28.6, "r0": 0.80, "drop": 9.2, "w": 7.8},
		# Tier 3: Soaring cathedral spire crown tapering gracefully skyward
		{"a": 0.15, "y0": 24.2, "reach": 7.8, "apex": 34.8, "tip_y": 34.2, "r0": 0.62, "drop": 9.2, "w": 7.6},
		{"a": 2.98, "y0": 24.4, "reach": 8.0, "apex": 35.2, "tip_y": 34.6, "r0": 0.62, "drop": 9.4, "w": 7.6},
		{"a": 1.12, "y0": 25.2, "reach": 6.6, "apex": 36.0, "tip_y": 35.4, "r0": 0.56, "drop": 8.8, "w": 7.0},
		{"a": -1.16, "y0": 25.0, "reach": 6.6, "apex": 35.8, "tip_y": 35.2, "r0": 0.56, "drop": 8.8, "w": 7.0},
		{"a": 2.08, "y0": 25.8, "reach": 5.8, "apex": 36.8, "tip_y": 36.4, "r0": 0.50, "drop": 8.6, "w": 6.8},
		{"a": -2.10, "y0": 25.8, "reach": 5.8, "apex": 36.6, "tip_y": 36.2, "r0": 0.50, "drop": 8.6, "w": 6.8},
	]

	for idx in bough_tiers.size():
		var bd: Dictionary = bough_tiers[idx]
		var a: float = float(bd["a"])
		var y0: float = float(bd["y0"])
		var reach: float = float(bd["reach"])
		var apex: float = float(bd["apex"])
		var tip_y: float = float(bd["tip_y"])
		var r0: float = float(bd["r0"])
		var drop: float = float(bd["drop"])
		var fw: float = float(bd["w"])

		var dir2 := Vector3(cos(a), 0.0, sin(a))
		var side2 := Vector3(-sin(a), 0.0, cos(a))

		# Graceful gothic-cathedral S-arch bough curve
		var b_pts: Array[Vector3] = [
			Vector3(0.0, y0, 0.0) + dir2 * 0.65,
			dir2 * (reach * 0.28) + side2 * 0.45 + Vector3(0.0, lerpf(y0, apex, 0.52), 0.0),
			dir2 * (reach * 0.64) - side2 * 0.25 + Vector3(0.0, apex, 0.0),
			dir2 * (reach * 0.88) + Vector3(0.0, lerpf(apex, tip_y, 0.42), 0.0),
			dir2 * reach + Vector3(0.0, tip_y, 0.0),
		]
		var b_rad: Array[float] = [r0, r0 * 0.72, r0 * 0.48, r0 * 0.26, r0 * 0.10]
		_append_curved_limb(verts, norms, uvs, indices, b_pts, b_rad, 8, 4, 0.07)

		# Forked ascending gothic filigree branchlet
		var fork_start := b_pts[1]
		var fork_dir := (dir2 * 0.72 + side2 * 0.48).normalized()
		var f_pts: Array[Vector3] = [
			fork_start,
			fork_start + fork_dir * (reach * 0.28) + Vector3(0.0, 3.8, 0.0),
			fork_start + fork_dir * (reach * 0.50) + Vector3(0.0, 6.2, 0.0),
		]
		var f_rad: Array[float] = [r0 * 0.46, r0 * 0.24, r0 * 0.08]
		_append_curved_limb(verts, norms, uvs, indices, f_pts, f_rad, 6, 0, 0.0)

		# Rich multi-layered arched golden foliage drapes along inner, mid & outer bough
		var p_in := b_pts[1] + Vector3(0.0, 2.2, 0.0)
		var p_mid := b_pts[2] + Vector3(0.0, 0.85, 0.0)
		var p_tip := b_pts[4] + Vector3(0.0, 0.55, 0.0)
		var p_fork := f_pts[2] + Vector3(0.0, 0.65, 0.0)

		_append_weeping_frond_curtain(f_verts, f_norms, f_uvs, f_indices, p_tip, side2, dir2, fw * 1.12, drop * 1.05, 1.55, 1.85)
		_append_weeping_frond_curtain(f_verts, f_norms, f_uvs, f_indices, p_tip - dir2 * 1.0, (side2 * 0.55 + dir2 * 0.83).normalized(), (dir2 * 0.55 - side2 * 0.83).normalized(), fw * 1.02, drop * 0.96, 1.25, 1.35)
		_append_weeping_frond_curtain(f_verts, f_norms, f_uvs, f_indices, p_mid, side2, dir2, fw * 1.28, drop * 0.96, 1.65, 1.25)
		_append_weeping_frond_curtain(f_verts, f_norms, f_uvs, f_indices, p_in, (side2 * 0.80 + dir2 * 0.60).normalized(), (dir2 * 0.80 - side2 * 0.60).normalized(), fw * 1.15, drop * 0.82, 1.35, 0.95)
		_append_weeping_frond_curtain(f_verts, f_norms, f_uvs, f_indices, p_fork, (side2 * 0.72 - dir2 * 0.69).normalized(), (dir2 * 0.72 + side2 * 0.69).normalized(), fw * 0.98, drop * 0.88, 1.20, 1.05)

	# Central soaring cathedral spire pinnacle drapes (lush golden radiant crown)
	for s_i in 8:
		var sa := float(s_i) / 8.0 * TAU + 0.22
		var s_dir := Vector3(cos(sa), 0.0, sin(sa))
		var s_side := Vector3(-sin(sa), 0.0, cos(sa))
		var top_anchor := s_dir * (2.6 + float(s_i % 2) * 1.4) + Vector3(0.0, 37.6 + float(s_i % 3) * 1.2, 0.0)
		_append_weeping_frond_curtain(f_verts, f_norms, f_uvs, f_indices, top_anchor, s_side, s_dir, 7.6, 12.2, 1.7, 1.6)

	var trunk_mi := MeshInstance3D.new()
	trunk_mi.name = "ErdtreeTrunkAndBoughs"
	trunk_mi.mesh = _build_array_mesh(verts, norms, uvs, indices)
	trunk_mi.material_override = _make_erdtree_trunk_material()
	trunk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	erd_root.add_child(trunk_mi)

	# Single batched ArrayMesh for all cascading translucent golden leaf curtains
	var fronds_mi := MeshInstance3D.new()
	fronds_mi.name = "ErdtreeFoliageCurtains"
	fronds_mi.mesh = _build_array_mesh(f_verts, f_norms, f_uvs, f_indices)
	fronds_mi.material_override = _make_erdtree_frond_material()
	fronds_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	erd_root.add_child(fronds_mi)

	# 4. Rising ethereal golden grace energy ribbons ascending from trunk & crown
	var g_verts := PackedVector3Array()
	var g_norms := PackedVector3Array()
	var g_uvs := PackedVector2Array()
	var g_indices := PackedInt32Array()
	for gr_i in 8:
		var ga := float(gr_i) / 8.0 * TAU + 0.15
		var r_bot := 2.6 + float(gr_i % 3) * 1.8
		var r_top := 5.4 + float(gr_i % 3) * 2.4
		var y_b := 6.0 + float(gr_i % 2) * 5.0
		var y_t := 35.5 + float(gr_i % 3) * 2.8
		var twist := 0.95 if (gr_i % 2 == 0) else -0.85
		_append_grace_ribbon(g_verts, g_norms, g_uvs, g_indices, ga, r_bot, r_top, y_b, y_t, twist, 2.8)

	var grace_mi := MeshInstance3D.new()
	grace_mi.name = "ErdtreeGraceRibbons"
	grace_mi.mesh = _build_array_mesh(g_verts, g_norms, g_uvs, g_indices)
	grace_mi.material_override = _make_erdtree_grace_ribbon_material()
	grace_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	erd_root.add_child(grace_mi)

	# 5. Soft camera-facing Gaussian atmospheric sky-blending halo (NO bulbous sphere edges!)
	var halo_mat := _make_erdtree_halo_material()
	var halo_quad := QuadMesh.new()
	halo_quad.size = Vector2(1.0, 1.0)

	if OS.has_feature("web"):
		var halo_xfs: Array[Transform3D] = [
			Transform3D(Basis.IDENTITY.scaled(Vector3(38.0, 42.0, 1.0)), Vector3(0.0, 26.0, -2.5)),
			Transform3D(Basis.IDENTITY.scaled(Vector3(22.0, 28.0, 1.0)), Vector3(0.0, 13.5, -2.0)),
		]
		erd_root.add_child(_make_static_multimesh("ErdtreeHalos", halo_quad, halo_mat, halo_xfs, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	else:
		var crown_halo := MeshInstance3D.new()
		crown_halo.name = "ErdtreeCrownHalo"
		crown_halo.mesh = halo_quad
		crown_halo.position = Vector3(0.0, 26.0, -2.5)
		crown_halo.scale = Vector3(38.0, 42.0, 1.0)
		crown_halo.material_override = halo_mat
		crown_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		erd_root.add_child(crown_halo)

		var trunk_halo := MeshInstance3D.new()
		trunk_halo.name = "ErdtreeTrunkHalo"
		trunk_halo.mesh = halo_quad
		trunk_halo.position = Vector3(0.0, 13.5, -2.0)
		trunk_halo.scale = Vector3(22.0, 28.0, 1.0)
		trunk_halo.material_override = halo_mat
		trunk_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		erd_root.add_child(trunk_halo)


func _build_cloud_ring_mesh(r_in: float, r_out: float, segs_r: int, segs_a: int, wave_amp: float, seed_val: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var stride := segs_a + 1

	for ir in range(segs_r + 1):
		var vr := float(ir) / float(segs_r)
		var rad := lerpf(r_in, r_out, pow(vr, 1.15))
		for ia in range(segs_a + 1):
			var ua := float(ia) / float(segs_a)
			var theta := ua * TAU
			var ca := cos(theta)
			var sa := sin(theta)
			# Sculpted gentle rolling billow height so cloud sea has 3D horizon swells
			var swell := sin(theta * 5.0 + float(seed_val) * 0.7 + vr * 4.2) * 0.55 \
				+ cos(theta * 11.0 - float(seed_val) * 1.3 + vr * 7.5) * 0.35
			var y := swell * wave_amp * sin(vr * PI)
			verts.append(Vector3(ca * rad, y, sa * rad))
			norms.append(Vector3.UP)
			uvs.append(Vector2(ua * 6.0, vr * 4.0))

	for ir in range(segs_r):
		var r0 := ir * stride
		var r1 := (ir + 1) * stride
		for ia in range(segs_a):
			var a := r0 + ia
			var b := r1 + ia
			var c := r1 + ia + 1
			var d := r0 + ia + 1
			indices.append(a); indices.append(d); indices.append(c)
			indices.append(a); indices.append(c); indices.append(b)

	return _build_array_mesh(verts, norms, uvs, indices)


func _build_cloud_sea(arena: Node3D) -> void:
	var sea_root := Node3D.new()
	sea_root.name = "VolumetricCloudSea"
	arena.add_child(sea_root)

	var is_web := OS.has_feature("web")
	# Multi-layered gently drifting sunlit twilight cloud-sea decks surrounding & below the sanctuary
	# On Web, collapse to 1 single rich dual-tap cloud deck to eliminate 2x full-horizon transparent overdraw!
	var deck_specs: Array = []
	if is_web:
		deck_specs = [
			{"name": "CloudDeckUpper", "y": -2.20, "r_in": 25.0, "r_out": 176.0, "wave": 2.05, "speed": 0.010, "alpha": 0.90, "warm": 1.24, "off": Vector2(1.4, -2.1), "seed": 11},
		]
	else:
		deck_specs = [
			{"name": "CloudDeckUpper", "y": -1.25, "r_in": 27.5, "r_out": 162.0, "wave": 1.65, "speed": 0.011, "alpha": 0.68, "warm": 1.28, "off": Vector2(1.4, -2.1), "seed": 11},
			{"name": "CloudDeckMid", "y": -3.95, "r_in": 24.0, "r_out": 174.0, "wave": 2.35, "speed": -0.008, "alpha": 0.90, "warm": 1.12, "off": Vector2(-5.2, 3.7), "seed": 23},
			{"name": "CloudDeckAbyss", "y": -8.20, "r_in": 20.0, "r_out": 186.0, "wave": 2.80, "speed": 0.0055, "alpha": 0.96, "warm": 0.90, "off": Vector2(8.6, 6.2), "seed": 37},
		]
	var seg_r := 10 if is_web else 14
	var seg_a := 40 if is_web else 56
	for ds in deck_specs:
		var mi := MeshInstance3D.new()
		mi.name = str(ds["name"])
		mi.mesh = _build_cloud_ring_mesh(float(ds["r_in"]), float(ds["r_out"]), seg_r, seg_a, float(ds["wave"]), int(ds["seed"]))
		mi.position = Vector3(0.0, float(ds["y"]), 0.0)
		var mat := _make_cloud_sea_material(float(ds["speed"]), float(ds["alpha"]), float(ds["warm"]), ds["off"])
		mat.set_shader_parameter("u_inner_r", float(ds["r_in"]))
		mat.set_shader_parameter("u_outer_r", float(ds["r_out"]))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sea_root.add_child(mi)

	# Batch all 20 horizon cloud-billow banks into 1 single ArrayMesh (20 draws -> 1 draw!)
	var bank_mat := _make_cloud_bank_material()
	var bank_quad := QuadMesh.new()
	bank_quad.size = Vector2(1.0, 1.0)
	var bank_batch := _MeshBatcher.new()
	var bank_count := 20
	for bi in bank_count:
		var ang := float(bi) / float(bank_count) * TAU + 0.10
		var dist := 62.0 + float(bi % 4) * 16.0
		var bank_h := 14.5 + float(bi % 4) * 3.4
		var bank_w := 52.0 + float(bi % 3) * 14.0
		var pos := Vector3(cos(ang) * dist, -0.5 + float(bi % 3) * 1.4, sin(ang) * dist)
		var b_xf := Transform3D(Basis(Vector3.UP, -ang + PI * 0.5).scaled(Vector3(bank_w, bank_h, 1.0)), pos)
		bank_batch.add_mesh(bank_quad, b_xf)
	var banks_mi := bank_batch.build("HorizonCloudBanks", bank_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if banks_mi != null:
		sea_root.add_child(banks_mi)


func _batch_citadel_tower(batch: _MeshBatcher, root_xf: Transform3D, base_w: float, tower_h: float, ruined: bool, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Stepped Farum Azula / Leyndell Gothic buttressed keep shaft
	var base_box := BoxMesh.new()
	base_box.size = Vector3(base_w * 1.35, tower_h * 0.42, base_w * 1.35)
	batch.add_mesh(base_box, root_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, tower_h * 0.21, 0.0)))

	var shaft_box := BoxMesh.new()
	shaft_box.size = Vector3(base_w, tower_h * 0.58, base_w)
	batch.add_mesh(shaft_box, root_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, tower_h * 0.62, 0.0)))

	# 4 corner Gothic flying-buttress fins
	var fin_box := BoxMesh.new()
	fin_box.size = Vector3(base_w * 0.34, tower_h * 0.72, base_w * 0.52)
	for f_i in 4:
		var fa := float(f_i) * PI * 0.5 + PI * 0.25
		var f_xf := Transform3D(Basis(Vector3.UP, -fa), Vector3(cos(fa) * base_w * 0.68, tower_h * 0.34, sin(fa) * base_w * 0.68))
		batch.add_mesh(fin_box, root_xf * f_xf)

	# Tall gothic cathedral spire crown OR shattered jagged crenellations
	if not ruined:
		var sp_cyl := CylinderMesh.new()
		sp_cyl.top_radius = 0.08
		sp_cyl.bottom_radius = base_w * 0.56
		sp_cyl.height = tower_h * 0.44
		sp_cyl.radial_segments = 6
		batch.add_mesh(sp_cyl, root_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, tower_h * 0.91 + tower_h * 0.22, 0.0)))

		var pin_cyl := CylinderMesh.new()
		pin_cyl.top_radius = 0.05
		pin_cyl.bottom_radius = base_w * 0.16
		pin_cyl.height = tower_h * 0.24
		pin_cyl.radial_segments = 5
		for p_i in 4:
			var pa := float(p_i) * PI * 0.5
			batch.add_mesh(pin_cyl, root_xf * Transform3D(Basis.IDENTITY, Vector3(cos(pa) * base_w * 0.52, tower_h * 0.92 + tower_h * 0.10, sin(pa) * base_w * 0.52)))
	else:
		for j_i in 4:
			var ja := float(j_i) * PI * 0.5 + 0.3
			var t_box := BoxMesh.new()
			var th := tower_h * rng.randf_range(0.10, 0.24)
			t_box.size = Vector3(base_w * 0.32, th, base_w * 0.32)
			var tz := rng.randf_range(-0.10, 0.10)
			var t_xf := Transform3D(Basis(Vector3.BACK, tz), Vector3(cos(ja) * base_w * 0.36, tower_h * 0.90 + th * 0.4, sin(ja) * base_w * 0.36))
			batch.add_mesh(t_box, root_xf * t_xf)

		for sh_i in 3:
			var s_box := BoxMesh.new()
			s_box.size = Vector3(rng.randf_range(1.1, 2.2), rng.randf_range(0.7, 1.5), rng.randf_range(1.0, 2.0))
			var sp := Vector3(
				rng.randf_range(-base_w * 1.4, base_w * 1.4),
				tower_h * rng.randf_range(0.88, 1.24),
				rng.randf_range(-base_w * 1.1, base_w * 1.1)
			)
			var sr := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, TAU), rng.randf_range(-0.5, 0.5))
			batch.add_mesh(s_box, root_xf * Transform3D(Basis.from_euler(sr), sp))


func _build_distant_silhouettes(arena: Node3D, stone_tex: Dictionary) -> void:
	var crag_mat := _make_distant_crag_material()
	var bridge_mat := _make_gothic_stone_material(Color(0.062, 0.058, 0.066), 0.14, stone_tex)

	# Batch all 9 Farum Azula crags + 6 citadel spire-towers (~81 meshes -> 1 single ArrayMesh!)
	var crag_batch := _MeshBatcher.new()
	var crag_specs := [
		{"ang": -2.44, "dist": 90.0, "r": 7.6, "h": 27.0, "seed": 701},
		{"ang": -2.06, "dist": 98.0, "r": 8.0, "h": 29.0, "seed": 702},
		{"ang": -1.78, "dist": 106.0, "r": 5.4, "h": 17.5, "seed": 703},
		{"ang": -1.10, "dist": 100.0, "r": 6.2, "h": 21.0, "seed": 704},
		{"ang": -0.78, "dist": 92.0, "r": 8.4, "h": 29.5, "seed": 705},
		{"ang": -0.32, "dist": 88.0, "r": 7.2, "h": 24.0, "seed": 706},
		{"ang": 0.72, "dist": 92.0, "r": 7.8, "h": 25.0, "seed": 707},
		{"ang": 2.38, "dist": 90.0, "r": 8.0, "h": 26.5, "seed": 708},
		{"ang": 2.88, "dist": 94.0, "r": 6.8, "h": 21.0, "seed": 709},
	]
	for idx in crag_specs.size():
		var cs: Dictionary = crag_specs[idx]
		var ang: float = float(cs["ang"])
		var dist: float = float(cs["dist"])
		var c_xf := Transform3D(Basis(Vector3.UP, -ang + float(idx) * 0.45), Vector3(cos(ang) * dist, -6.5, sin(ang) * dist))
		crag_batch.add_mesh(_build_crag_mesh(float(cs["r"]), float(cs["h"]), int(cs["seed"])), c_xf)

	var citadel_specs := [
		{"ang": -2.26, "dist": 76.0, "w": 4.2, "h": 22.0, "ruined": true, "seed": 811},
		{"ang": -1.94, "dist": 86.0, "w": 3.8, "h": 24.5, "ruined": false, "seed": 822},
		{"ang": -1.23, "dist": 84.0, "w": 3.8, "h": 22.5, "ruined": false, "seed": 828},
		{"ang": -1.12, "dist": 76.0, "w": 4.5, "h": 25.5, "ruined": true, "seed": 833},
		{"ang": -0.88, "dist": 74.0, "w": 4.0, "h": 21.0, "ruined": true, "seed": 844},
		{"ang": 2.66, "dist": 80.0, "w": 4.2, "h": 23.0, "ruined": true, "seed": 855},
	]
	for c_idx in citadel_specs.size():
		var ct: Dictionary = citadel_specs[c_idx]
		var ang: float = float(ct["ang"])
		var dist: float = float(ct["dist"])
		var ct_xf := Transform3D(Basis(Vector3.UP, -ang + 0.35), Vector3(cos(ang) * dist, -7.2, sin(ang) * dist))
		_batch_citadel_tower(crag_batch, ct_xf, float(ct["w"]), float(ct["h"]), bool(ct["ruined"]), int(ct["seed"]))

	var crags_mi := crag_batch.build("DistantCragsAndCitadels", crag_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if crags_mi != null:
		arena.add_child(crags_mi)

	# Batch all 3 Broken Gothic Viaduct / Bridge Arch Spans (18 meshes -> 1 single ArrayMesh; merged into ArenaStoneDetail on Web!)
	var is_web_sil := OS.has_feature("web")
	var bridge_batch: _MeshBatcher = _web_stone_detail_batch if (is_web_sil and _web_stone_detail_batch != null) else _MeshBatcher.new()
	var bridge_vcol := Color(0.062, 0.058, 0.066, 0.14)
	var bridge_specs := [
		{"ang": -2.14, "dist": 58.0, "yaw": 0.42, "span": 8.4, "pier_h": 12.2},
		{"ang": -0.98, "dist": 62.0, "yaw": -0.52, "span": 8.2, "pier_h": 12.6},
		{"ang": 2.52, "dist": 64.0, "yaw": 0.85, "span": 8.4, "pier_h": 12.0},
	]
	for b_idx in bridge_specs.size():
		var bs: Dictionary = bridge_specs[b_idx]
		var ang: float = float(bs["ang"])
		var dist: float = float(bs["dist"])
		var span: float = float(bs["span"])
		var pier_h: float = float(bs["pier_h"])
		var b_xf := Transform3D(Basis(Vector3.UP, float(bs["yaw"])), Vector3(cos(ang) * dist, -7.0, sin(ang) * dist))

		var pier_box := BoxMesh.new()
		pier_box.size = Vector3(2.2, pier_h, 2.8)
		for p_i in 3:
			var ph_scale := 1.0 if p_i < 2 else 0.72
			var p_xf := Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, ph_scale, 1.0)), Vector3(float(p_i - 1) * span, pier_h * 0.5 * ph_scale, 0.0))
			bridge_batch.add_mesh(pier_box, b_xf * p_xf, bridge_vcol, is_web_sil)

		bridge_batch.add_mesh(_build_arch_rib_mesh(span, 4.4, 1.35, 1.15, 1.0), b_xf * Transform3D(Basis.IDENTITY, Vector3(-span, pier_h - 3.6, 0.0)), bridge_vcol, is_web_sil)
		bridge_batch.add_mesh(_build_arch_rib_mesh(span, 4.4, 1.35, 1.15, 0.58), b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, pier_h - 3.6, 0.0)), bridge_vcol, is_web_sil)

		var deck_box := BoxMesh.new()
		deck_box.size = Vector3(span * 1.48, 1.05, 3.2)
		bridge_batch.add_mesh(deck_box, b_xf * Transform3D(Basis.IDENTITY, Vector3(-span * 0.34, pier_h + 0.55, 0.0)), bridge_vcol, is_web_sil)

	if not (is_web_sil and _web_stone_detail_batch != null):
		var bridges_mi := bridge_batch.build("DistantBridges", bridge_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if bridges_mi != null:
			arena.add_child(bridges_mi)


func _make_static_multimesh(node_name: String, mesh: Mesh, mat: Material, xfs: Array[Transform3D], cast_shadow: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = cast_shadow
	mmi.extra_cull_margin = 4.0
	return mmi


func _build_iron_braziers(arena: Node3D, stone_tex: Dictionary) -> void:
	_brazier_lights.clear()
	if not _arena_colliders.has("braziers") or not (_arena_colliders["braziers"] is Array):
		_arena_colliders["braziers"] = []
	else:
		(_arena_colliders["braziers"] as Array).clear()

	var is_web := OS.has_feature("web")
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.085, 0.082, 0.088)
	iron_mat.metallic = 0.86
	iron_mat.roughness = 0.42

	var bronze_trim := StandardMaterial3D.new()
	bronze_trim.albedo_color = Color(0.38, 0.28, 0.14)
	bronze_trim.metallic = 0.86
	bronze_trim.roughness = 0.34

	var stone_ped_mat := _make_gothic_stone_material(Color(0.095, 0.090, 0.088), 0.25, stone_tex)
	var coal_mat := _make_ember_coal_material()
	var flame_bill_mat := _make_brazier_flame_material(true)
	var flame_cross_mat := _make_brazier_flame_material(false)
	var ember_mat := _make_brazier_ember_material()

	# 4 standing wrought-iron braziers cleanly framing the dueling circle at r = 10.5m
	var brazier_angles := [-2.35, -0.78, 0.78, 2.35]
	var brazier_dist := 10.5

	var ped_mesh := CylinderMesh.new()
	ped_mesh.top_radius = 0.56
	ped_mesh.bottom_radius = 0.68
	ped_mesh.height = 0.26
	ped_mesh.radial_segments = 8

	var leg_mesh := CylinderMesh.new()
	leg_mesh.top_radius = 0.042
	leg_mesh.bottom_radius = 0.055
	leg_mesh.height = 1.08
	leg_mesh.radial_segments = 6

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.36
	ring_mesh.outer_radius = 0.43
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8

	var bowl_mesh := CylinderMesh.new()
	bowl_mesh.top_radius = 0.56
	bowl_mesh.bottom_radius = 0.26
	bowl_mesh.height = 0.38
	bowl_mesh.radial_segments = 12

	var coal_mesh := SphereMesh.new()
	coal_mesh.radius = 0.44
	coal_mesh.height = 0.32
	coal_mesh.radial_segments = 14
	coal_mesh.rings = 8

	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.008
	spike_mesh.bottom_radius = 0.032
	spike_mesh.height = 0.22
	spike_mesh.radial_segments = 5

	var hero_flame_quad := QuadMesh.new()
	hero_flame_quad.size = Vector2(0.88, 1.42)

	var inner_flame_quad := QuadMesh.new()
	inner_flame_quad.size = Vector2(0.72, 1.12)

	var ember_quad := QuadMesh.new()
	ember_quad.size = Vector2(1.42, 2.35)

	# Batch all 4 braziers (on Web: merge iron+bronze into 1 vertex-colored metal mesh, shadow OFF on iron/bronze, ON on pedestals)
	var ped_batch := _MeshBatcher.new()
	var iron_batch := _MeshBatcher.new()
	var bronze_batch: _MeshBatcher = iron_batch if is_web else _MeshBatcher.new()
	var iron_vcol := Color(0.085, 0.082, 0.088, 1.0)
	var bronze_vcol := Color(0.38, 0.28, 0.14, 1.0)
	var coal_xfs: Array[Transform3D] = []
	var flame_bill_xfs: Array[Transform3D] = []
	var flame_cross_xfs: Array[Transform3D] = []
	var ember_xfs: Array[Transform3D] = []

	for i in brazier_angles.size():
		var ang: float = brazier_angles[i]
		var b_pos := Vector3(cos(ang) * brazier_dist, 0.0, sin(ang) * brazier_dist)
		var b_xf := Transform3D(Basis(Vector3.UP, -ang), b_pos)

		ped_batch.add_mesh(ped_mesh, b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.13, 0.0)))

		# 3 angled wrought-iron tripod legs
		for l_i in 3:
			var la := float(l_i) / 3.0 * TAU + 0.5
			var l_rot := Basis.from_euler(Vector3(-sin(la) * 0.16, 0.0, cos(la) * 0.16))
			iron_batch.add_mesh(leg_mesh, b_xf * Transform3D(l_rot, Vector3(cos(la) * 0.32, 0.72, sin(la) * 0.32)), iron_vcol, is_web)

		# Forged iron collar band around legs
		bronze_batch.add_mesh(ring_mesh, b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, 0.0)), bronze_vcol, is_web)

		# Flared ribbed fire-bowl
		iron_batch.add_mesh(bowl_mesh, b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.24, 0.0)), iron_vcol, is_web)
		bronze_batch.add_mesh(ring_mesh, b_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(1.38, 0.85, 1.38)), Vector3(0.0, 1.42, 0.0)), bronze_vcol, is_web)

		# 8 Gothic finial spikes around brazier crown
		for s_i in 8:
			var sa := float(s_i) / 8.0 * TAU
			var s_rot := Basis.from_euler(Vector3(sin(sa) * 0.25, 0.0, -cos(sa) * 0.25))
			iron_batch.add_mesh(spike_mesh, b_xf * Transform3D(s_rot, Vector3(cos(sa) * 0.54, 1.50, sin(sa) * 0.54)), iron_vcol, is_web)

		# MultiMesh transforms preserve per-brazier local VERTEX (coals) & MODEL_MATRIX[3] (flames/embers)
		coal_xfs.append(b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.39, 0.0)))
		flame_bill_xfs.append(b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.02, 0.0)))
		for f_i in 2:
			flame_cross_xfs.append(b_xf * Transform3D(Basis(Vector3.UP, float(f_i) * PI * 0.5 + 0.35), Vector3(0.0, 1.88, 0.0)))
		ember_xfs.append(b_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.45, 0.0)))

		# Warm dancing OmniLight3D: cap to the 2 front-facing braziers on Web to cut per-pixel forward lighting cost
		if (not is_web) or i < 2:
			var light := OmniLight3D.new()
			light.name = "BrazierLight_%d" % i
			var base_lpos := b_pos + Vector3(0.0, 1.86, 0.0)
			light.position = base_lpos
			light.light_color = Color("#FF8D32")
			var base_e := 2.85 if is_web else 2.65
			light.light_energy = base_e
			light.omni_range = 13.0 if is_web else 11.8
			light.omni_attenuation = 1.45
			light.shadow_enabled = false
			arena.add_child(light)
			_brazier_lights.append({
				"light": light,
				"base_energy": base_e,
				"base_pos": base_lpos,
				"phase": float(i) * 1.93 + 0.4,
			})

		(_arena_colliders["braziers"] as Array).append({
			"pos": b_pos,
			"radius": 0.52,
			"height": 1.65,
			"bowl_y": 1.38,
			"bowl_radius": 0.72,
			"is_brazier": true,
		})

	var ped_mi := ped_batch.build("ArenaBrazierPedestals", stone_ped_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if ped_mi != null:
		arena.add_child(ped_mi)
	if is_web:
		var metal_mat := StandardMaterial3D.new()
		metal_mat.vertex_color_use_as_albedo = true
		metal_mat.albedo_color = Color.WHITE
		metal_mat.metallic = 0.86
		metal_mat.roughness = 0.38
		var metal_mi := iron_batch.build("ArenaBrazierMetal", metal_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if metal_mi != null:
			arena.add_child(metal_mi)
	else:
		var iron_mi := iron_batch.build("ArenaBrazierIron", iron_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if iron_mi != null:
			arena.add_child(iron_mi)
		var bronze_mi := bronze_batch.build("ArenaBrazierBronze", bronze_trim, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if bronze_mi != null:
			arena.add_child(bronze_mi)

	arena.add_child(_make_static_multimesh("ArenaBrazierCoals", coal_mesh, coal_mat, coal_xfs, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	arena.add_child(_make_static_multimesh("ArenaBrazierFlamesBill", hero_flame_quad, flame_bill_mat, flame_bill_xfs, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	if not is_web:
		arena.add_child(_make_static_multimesh("ArenaBrazierFlamesCross", inner_flame_quad, flame_cross_mat, flame_cross_xfs, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	arena.add_child(_make_static_multimesh("ArenaBrazierEmbers", ember_quad, ember_mat, ember_xfs, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))


func _build_arena() -> void:
	var arena := Node3D.new()
	arena.name = "BossArena"
	add_child(arena)
	_arena_root = arena
	_arena_colliders = {
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [],
		"braziers": [],
		"drums": [],
		"boxes": [],
	}

	var is_web := OS.has_feature("web")
	var web_far_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_web else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# Bake seamless weathered ashlar basalt PBR ImageTexture pair ONCE
	var stone_tex := _bake_stone_pbr_textures()

	# 1. Baked PBR + normal-mapped weathered Leyndell basalt & inlaid tarnished-gold sanctuary floor
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "ArenaFloor"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 32.0
	cyl.bottom_radius = 33.8
	cyl.height = 1.6
	cyl.radial_segments = 48 if is_web else 72
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0.0, -0.8, 0.0)
	floor_mi.material_override = _make_arena_floor_material(stone_tex)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(floor_mi)

	var stone_dark_mat := _make_gothic_stone_material(Color(0.092, 0.088, 0.088), 0.38, stone_tex)
	var stone_trim_mat := _make_gothic_stone_material(Color(0.130, 0.118, 0.106), 0.26, stone_tex)
	var stone_rubble_mat := _make_gothic_stone_material(Color(0.080, 0.076, 0.074), 0.44, stone_tex)
	var trim_vcol := Color(0.130, 0.118, 0.106, 0.26)
	var rubble_vcol := Color(0.080, 0.076, 0.074, 0.44)

	var stone_dark_batch := _MeshBatcher.new()
	var stone_trim_batch := _MeshBatcher.new()
	var rubble_batch: _MeshBatcher = stone_trim_batch if is_web else _MeshBatcher.new()
	if is_web:
		stone_trim_mat.set_shader_parameter("use_vcol", 1.0)
		_web_stone_detail_batch = stone_trim_batch
		_web_stone_detail_mat = stone_trim_mat
	else:
		_web_stone_detail_batch = null
		_web_stone_detail_mat = null

	var rng := RandomNumberGenerator.new()
	rng.seed = 421973

	# 2. Weathered perimeter balustrade curb with ruined broken gaps around r = 30.3m (batched!)
	var curb_count := 24
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(1.15, 0.72, 6.2)
	var curb_cap_mesh := BoxMesh.new()
	curb_cap_mesh.size = Vector3(1.38, 0.18, 6.35)
	for ci in curb_count:
		var ang := float(ci) / float(curb_count) * TAU + 0.06
		if ci == 18 or ci == 19 or ci == 7 or ci == 13:
			continue
		var c_xf := Transform3D(Basis(Vector3.UP, -ang), Vector3(cos(ang) * 30.4, 0.0, sin(ang) * 30.4))
		var h_sc := rng.randf_range(0.68, 1.12)
		var z_sc := rng.randf_range(0.84, 1.0)
		stone_dark_batch.add_mesh(curb_mesh, c_xf * Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, h_sc, z_sc)), Vector3(0.0, 0.36 * h_sc, 0.0)))
		if h_sc > 0.86:
			stone_trim_batch.add_mesh(curb_cap_mesh, c_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72 * h_sc + 0.08, 0.0)), trim_vcol, is_web)

		var c_world := Vector3(cos(ang) * 30.4, 0.42 * h_sc, sin(ang) * 30.4)
		(_arena_colliders["boxes"] as Array).append({
			"pos": c_world,
			"half": Vector3(0.62, 0.42 * h_sc, 3.1 * z_sc),
			"yaw": -ang,
		})

	# 3. Fluted broken Gothic stone colonnade pillars & broken overhead arch ribs (batched!)
	var pillar_count := 16
	var pillar_data: Array[Dictionary] = []
	var ring_r := 23.2

	for i in pillar_count:
		var ang := float(i) / float(pillar_count) * TAU + 0.19
		var d_erd := absf(wrapf(ang - ERDTREE_ANG, -PI, PI))
		if d_erd < 0.24:
			pillar_data.append({"present": false})
			continue

		var dist := ring_r + rng.randf_range(-0.65, 0.95)
		var px := cos(ang) * dist
		var pz := sin(ang) * dist
		var is_tall := (i % 3 != 1)
		var h := rng.randf_range(4.6, 6.2) if is_tall else rng.randf_range(2.6, 4.1)
		var r := rng.randf_range(0.68, 0.86)
		var broken := (not is_tall) or (i % 4 == 0)

		var p_xf := Transform3D(Basis(Vector3.UP, -ang), Vector3(px, 0.0, pz))

		# 2-tier stepped carved Gothic plinth
		var p1_box := BoxMesh.new()
		p1_box.size = Vector3(r * 2.85, 0.46, r * 2.85)
		stone_dark_batch.add_mesh(p1_box, p_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.23, 0.0)))

		var p2_box := BoxMesh.new()
		p2_box.size = Vector3(r * 2.30, 0.42, r * 2.30)
		stone_trim_batch.add_mesh(p2_box, p_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.67, 0.0)), trim_vcol, is_web)

		var bc_torus := TorusMesh.new()
		bc_torus.inner_radius = r * 0.78
		bc_torus.outer_radius = r * 1.12
		bc_torus.rings = 14 if is_web else 18
		bc_torus.ring_segments = 6 if is_web else 8
		stone_trim_batch.add_mesh(bc_torus, p_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.92, 0.0)), trim_vcol, is_web)

		# Custom fluted Gothic column shaft
		var shaft_mesh := _build_fluted_pillar_mesh(r, r * 0.86, h, broken, 9100 + i * 37)
		var shaft_rz := rng.randf_range(-0.025, 0.025)
		stone_dark_batch.add_mesh(shaft_mesh, p_xf * Transform3D(Basis(Vector3.BACK, shaft_rz), Vector3(0.0, 0.88, 0.0)))

		# Carved Gothic capital atop intact tall columns
		if not broken:
			var c1_box := BoxMesh.new()
			c1_box.size = Vector3(r * 2.15, 0.34, r * 2.15)
			stone_trim_batch.add_mesh(c1_box, p_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.88 + h + 0.17, 0.0)), trim_vcol, is_web)

			var c2_box := BoxMesh.new()
			c2_box.size = Vector3(r * 2.55, 0.24, r * 2.55)
			stone_trim_batch.add_mesh(c2_box, p_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.88 + h + 0.44, 0.0)), trim_vcol, is_web)

		# Scattered fractured masonry slabs & fallen column drums near broken pillars
		if broken or i % 2 == 0:
			var slab_box := BoxMesh.new()
			var slab_size := Vector3(r * 2.4, 0.48, r * 1.35)
			slab_box.size = slab_size
			var slab_pos := Vector3(rng.randf_range(-2.2, -1.2), 0.22, rng.randf_range(-1.8, 2.2))
			var slab_rot := Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(0.0, TAU), rng.randf_range(-0.14, 0.14))
			rubble_batch.add_mesh(slab_box, p_xf * Transform3D(Basis.from_euler(slab_rot), slab_pos), rubble_vcol, is_web)
			var slab_world_pos: Vector3 = p_xf * slab_pos
			(_arena_colliders["boxes"] as Array).append({
				"pos": slab_world_pos,
				"half": slab_size * 0.5,
				"yaw": -ang + slab_rot.y,
			})

		if broken:
			var drum_cyl := CylinderMesh.new()
			drum_cyl.top_radius = r * 0.86
			drum_cyl.bottom_radius = r * 0.90
			var drum_h := rng.randf_range(1.2, 2.1)
			drum_cyl.height = drum_h
			drum_cyl.radial_segments = 12
			var drum_pos := Vector3(rng.randf_range(-2.8, -1.5), r * 0.72, rng.randf_range(-1.6, 1.6))
			var drum_rot := Vector3(PI * 0.5 + rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), 0.0)
			var drum_local_xf := Transform3D(Basis.from_euler(drum_rot), drum_pos)
			var drum_xf: Transform3D = p_xf * drum_local_xf
			rubble_batch.add_mesh(drum_cyl, drum_xf, rubble_vcol, is_web)
			var drum_r := r * 0.88
			var drum_half_seg := maxf(0.10, drum_h * 0.5 - drum_r * 0.45)
			var p_start: Vector3 = drum_xf * Vector3(0.0, -drum_half_seg, 0.0)
			var p_end: Vector3 = drum_xf * Vector3(0.0, drum_half_seg, 0.0)
			(_arena_colliders["drums"] as Array).append({
				"a": p_start,
				"b": p_end,
				"radius": drum_r,
			})

		pillar_data.append({
			"present": true,
			"pos": Vector3(px, 0.0, pz),
			"top_y": 0.88 + h,
			"tall": is_tall,
			"broken": broken,
		})
		var plinth_w := r * 2.85
		var plinth_h := 0.88
		(_arena_colliders["pillars"] as Array).append({
			"pos": Vector3(px, 0.0, pz),
			"radius": r * 0.98,
			"height": 0.88 + h + (0.0 if broken else 0.56),
			"plinth_half": Vector3(plinth_w * 0.5, plinth_h * 0.5, plinth_w * 0.5),
			"yaw": -ang,
		})

	# 4. Broken & intact pointed Gothic arch ribs curving overhead across select colonnade bays
	for i in pillar_count:
		var a_d: Dictionary = pillar_data[i]
		var b_d: Dictionary = pillar_data[(i + 1) % pillar_count]
		if not bool(a_d.get("present", false)) or not bool(b_d.get("present", false)):
			continue
		if not bool(a_d.get("tall", false)):
			continue
		var pa: Vector3 = a_d["pos"]
		var pb: Vector3 = b_d["pos"]
		var span := pa.distance_to(pb)
		var spring_y := minf(float(a_d["top_y"]), float(b_d["top_y"])) - 0.35
		var both_tall := bool(b_d.get("tall", false)) and (not bool(a_d.get("broken", false))) and (not bool(b_d.get("broken", false)))
		var arch_frac := 1.0 if both_tall else rng.randf_range(0.42, 0.64)
		var rise := rng.randf_range(2.2, 3.0)
		var dir_ab := (pb - pa).normalized()
		var arch_xf := Transform3D(Basis(Vector3.UP, atan2(-dir_ab.z, dir_ab.x)), Vector3(pa.x, spring_y, pa.z))
		stone_trim_batch.add_mesh(_build_arch_rib_mesh(span, rise, 0.78, 0.62, arch_frac), arch_xf, trim_vcol, is_web)

	var stone_dark_mi := stone_dark_batch.build("ArenaStoneDark", stone_dark_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if stone_dark_mi != null:
		arena.add_child(stone_dark_mi)
	if not is_web:
		var stone_trim_mi := stone_trim_batch.build("ArenaStoneTrim", stone_trim_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if stone_trim_mi != null:
			arena.add_child(stone_trim_mi)
		var rubble_mi := rubble_batch.build("ArenaStoneRubble", stone_rubble_mat, web_far_shadow)
		if rubble_mi != null:
			arena.add_child(rubble_mi)

	# 5. Four wrought-iron standing braziers with vivid flames, embers & dancing firelight
	_build_iron_braziers(arena, stone_tex)

	# 6. Multi-layered volumetric sea of clouds surrounding & below the floating sanctuary
	_build_cloud_sea(arena)

	# 7. Colossal Cathedral Erdtree & flanking Farum Azula crags + citadel spires + broken viaducts
	_build_erdtree(arena)
	_build_distant_silhouettes(arena, stone_tex)
	if is_web and _web_stone_detail_batch != null:
		var detail_mi := _web_stone_detail_batch.build("ArenaStoneDetail", _web_stone_detail_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if detail_mi != null:
			arena.add_child(detail_mi)
		_web_stone_detail_batch = null
		_web_stone_detail_mat = null

	# Pre-pack static arena colliders once so _sync_manager_colliders avoids per-frame arena loops
	_bake_static_arena_colliders()


func _build_tarnished_fallback(parent: Node3D, is_enemy: bool) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.11, 0.115, 0.13) if not is_enemy else Color(0.14, 0.09, 0.095)
	iron.metallic = 0.78
	iron.roughness = 0.38

	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.08, 0.06, 0.065) if not is_enemy else Color(0.16, 0.05, 0.06)
	cloth.roughness = 0.9

	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.55, 0.42, 0.18)
	trim.metallic = 0.85
	trim.roughness = 0.32

	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var l_cyl := CylinderMesh.new()
		l_cyl.top_radius = 0.11
		l_cyl.bottom_radius = 0.09
		l_cyl.height = 0.85
		leg.mesh = l_cyl
		leg.position = Vector3(0.0, 0.425, side * 0.14)
		leg.material_override = iron
		parent.add_child(leg)

	var torso := MeshInstance3D.new()
	var t_box := BoxMesh.new()
	t_box.size = Vector3(0.34, 0.62, 0.44)
	torso.mesh = t_box
	torso.position = Vector3(0.0, 1.12, 0.0)
	torso.material_override = iron
	parent.add_child(torso)

	for side in [-1.0, 1.0]:
		var pauldron := MeshInstance3D.new()
		var p_sp := SphereMesh.new()
		p_sp.radius = 0.16
		p_sp.height = 0.24
		pauldron.mesh = p_sp
		pauldron.position = Vector3(0.0, 1.38, side * 0.28)
		pauldron.material_override = iron
		parent.add_child(pauldron)

	var helm := MeshInstance3D.new()
	var h_cyl := CylinderMesh.new()
	h_cyl.top_radius = 0.11
	h_cyl.bottom_radius = 0.14
	h_cyl.height = 0.30
	helm.mesh = h_cyl
	helm.position = Vector3(0.0, 1.62, 0.0)
	helm.material_override = iron
	parent.add_child(helm)

	var crest := MeshInstance3D.new()
	var c_box := BoxMesh.new()
	c_box.size = Vector3(0.24, 0.05, 0.05)
	crest.mesh = c_box
	crest.position = Vector3(0.02, 1.78, 0.0)
	crest.material_override = trim
	parent.add_child(crest)

	var cape := MeshInstance3D.new()
	var cp_box := BoxMesh.new()
	cp_box.size = Vector3(0.06, 1.12, 0.50)
	cape.mesh = cp_box
	cape.position = Vector3(-0.24, 0.88, 0.0)
	cape.rotation.z = -0.14
	cape.material_override = cloth
	parent.add_child(cape)

	var blade := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.08, 1.25, 0.03)
	blade.mesh = b_box
	blade.position = Vector3(0.32, 1.15, 0.34)
	blade.rotation = Vector3(0.18, 0.0, -0.58)
	blade.material_override = iron
	parent.add_child(blade)

	var guard := MeshInstance3D.new()
	var g_box := BoxMesh.new()
	g_box.size = Vector3(0.05, 0.05, 0.30)
	guard.mesh = g_box
	guard.position = Vector3(0.05, 0.78, 0.32)
	guard.material_override = trim
	parent.add_child(guard)


func _spawn_tarnished_dummy(mlib, parent: Node3D, is_enemy: bool) -> Node3D:
	if mlib != null and mlib.has_method("build_tarnished_dummy"):
		var takes_two := false
		for m in mlib.get_script_method_list():
			if str(m.get("name", "")) == "build_tarnished_dummy":
				var args: Array = m.get("args", [])
				if args.size() >= 2:
					takes_two = true
				break
		var res = mlib.build_tarnished_dummy(parent, is_enemy) if takes_two else mlib.build_tarnished_dummy(parent)
		if res is Node3D:
			return res
	else:
		_build_tarnished_fallback(parent, is_enemy)
	for ch in parent.get_children():
		if ch is Node3D:
			return ch
	return null


func _build_dummies() -> void:
	_meshes_lib = load(MESHES_PATH) if ResourceLoader.exists(MESHES_PATH) else null

	_caster_base_pos = Vector3(0.0, 0.0, 0.0)
	_caster_root = Node3D.new()
	_caster_root.name = "TarnishedCaster"
	_caster_root.position = _caster_base_pos
	add_child(_caster_root)
	_caster_knight = _spawn_tarnished_dummy(_meshes_lib, _caster_root, false)

	_enemy_base_pos = Vector3(3.2, 0.0, 0.0)
	_enemy_root = Node3D.new()
	_enemy_root.name = "ArenaEnemyDummy"
	_enemy_root.position = _enemy_base_pos
	_enemy_root.rotation.y = PI
	add_child(_enemy_root)
	_enemy_knight = _spawn_tarnished_dummy(_meshes_lib, _enemy_root, true)


func _make_weapon_trail_material() -> Material:
	if _meshes_lib != null and _meshes_lib.has_method("build_weapon_trail_material"):
		var sm = _meshes_lib.build_weapon_trail_material()
		if sm is Material:
			return (sm as Material).duplicate()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 0.78, 0.35, 0.9)
	return mat


func _create_weapon_trail(node_name: String) -> WeaponTrail:
	var tr := WeaponTrail.new()
	tr.init_buffers(TRAIL_CAP)
	tr.mesh = ImmediateMesh.new()
	tr.mat = _make_weapon_trail_material()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = tr.mesh
	mi.material_override = tr.mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16.0
	mi.visible = false
	add_child(mi)
	tr.mi = mi
	return tr


func _build_weapon_trails() -> void:
	_caster_trail = _create_weapon_trail("CasterWeaponTrail")
	_enemy_trail = _create_weapon_trail("EnemyWeaponTrail")


func _clear_weapon_trails() -> void:
	if _caster_trail != null:
		_caster_trail.clear()
	if _enemy_trail != null:
		_enemy_trail.clear()


func _make_ghost_echo_material() -> Material:
	if _meshes_lib != null and _meshes_lib.has_method("build_ghost_echo_material"):
		var gm = _meshes_lib.build_ghost_echo_material()
		if gm is Material:
			return (gm as Material).duplicate()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.82, 1.0, 0.0)
	return mat


func _ensure_ghost_meshes() -> void:
	if _ghost_mesh_caster != null and _ghost_mesh_enemy != null:
		return
	if _meshes_lib != null and _meshes_lib.has_method("build_ghost_silhouette_mesh"):
		_ghost_mesh_caster = _meshes_lib.build_ghost_silhouette_mesh(false)
		_ghost_mesh_enemy = _meshes_lib.build_ghost_silhouette_mesh(true)
	elif _meshes_lib != null and _meshes_lib.has_method("knight_dummy_mesh"):
		_ghost_mesh_caster = _meshes_lib.knight_dummy_mesh()
		_ghost_mesh_enemy = _ghost_mesh_caster
	else:
		var cap := CapsuleMesh.new()
		cap.radius = 0.24
		cap.height = 1.65
		_ghost_mesh_caster = cap
		_ghost_mesh_enemy = cap


func _build_ghost_pool() -> void:
	_ghost_nodes.clear()
	_ghost_mats.clear()
	_any_ghost_visible = false

	# On Web, defer building the 2 extra full-knight ghost meshes until an effect actually spawns ghosts!
	if not OS.has_feature("web"):
		_ensure_ghost_meshes()

	for i in GHOST_POOL_SIZE:
		var mat := _make_ghost_echo_material()
		var mi := MeshInstance3D.new()
		mi.name = "GhostEcho_%d" % i
		if _ghost_mesh_caster != null:
			mi.mesh = _ghost_mesh_caster
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_ghost_nodes.append(mi)
		_ghost_mats.append(mat)


func _hide_all_ghosts() -> void:
	if not _any_ghost_visible:
		return
	_any_ghost_visible = false
	for mi in _ghost_nodes:
		if is_instance_valid(mi) and mi.visible:
			mi.visible = false


func _update_ghosts(ghosts_raw) -> void:
	if not _web_knights or _stress_mode or not (ghosts_raw is Array):
		_hide_all_ghosts()
		return
	var arr: Array = ghosts_raw
	if arr.is_empty():
		_hide_all_ghosts()
		return
	_ensure_ghost_meshes()
	var pool_n := _ghost_nodes.size()
	var any_vis := false
	for i in pool_n:
		var mi: MeshInstance3D = _ghost_nodes[i]
		var mat: Material = _ghost_mats[i]
		if not is_instance_valid(mi):
			continue
		if i >= arr.size() or not (arr[i] is Dictionary):
			mi.visible = false
			continue
		var g: Dictionary = arr[i]
		var alpha := float(g.get("alpha", 0.0))
		if is_nan(alpha) or is_inf(alpha):
			mi.visible = false
			continue
		alpha = clampf(alpha, 0.0, 1.0)
		if alpha <= 0.01:
			mi.visible = false
			continue
		var who := str(g.get("who", "caster"))
		var is_en := (who == "enemy")
		var want_mesh: Mesh = _ghost_mesh_enemy if is_en else _ghost_mesh_caster
		if mi.mesh != want_mesh:
			mi.mesh = want_mesh
		var rel_pos = g.get("pos", Vector3.ZERO)
		if not (rel_pos is Vector3) or not (rel_pos as Vector3).is_finite():
			mi.visible = false
			continue
		var base_pos := _enemy_base_pos if is_en else _caster_base_pos
		var base_yaw := PI if is_en else 0.0
		var yaw := float(g.get("yaw", 0.0))
		var t_pitch := float(g.get("torso_pitch", 0.0))
		if is_nan(yaw) or is_inf(yaw):
			yaw = 0.0
		if is_nan(t_pitch) or is_inf(t_pitch):
			t_pitch = 0.0
		var ghost_pos := base_pos + (rel_pos as Vector3)
		if _declip3d != null and _declip_enabled:
			ghost_pos = _declip3d.clamp_ghost_pos(ghost_pos)
		mi.position = ghost_pos
		mi.rotation = Vector3(0.0, base_yaw + yaw, t_pitch)
		var col_raw = g.get("color", Color(0.55, 0.82, 1.0, 1.0))
		var col: Color = col_raw if col_raw is Color else Color(0.55, 0.82, 1.0, 1.0)
		if mat is ShaderMaterial:
			var sm: ShaderMaterial = mat
			sm.set_shader_parameter("ghost_color", Vector3(col.r, col.g, col.b))
			sm.set_shader_parameter("ghost_alpha", alpha)
		elif mat is StandardMaterial3D:
			(mat as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, alpha)
		mi.visible = true
		any_vis = true
	_any_ghost_visible = any_vis


func _get_blade_world_endpoints(wrapper: Node3D, knight: Node3D) -> bool:
	if is_instance_valid(knight) and knight.has_meta("rig"):
		var rig = knight.get_meta("rig")
		if rig is Dictionary:
			var m_base = rig.get("blade_base")
			var m_tip = rig.get("blade_tip")
			if is_instance_valid(m_base) and is_instance_valid(m_tip) and m_base is Node3D and m_tip is Node3D:
				_tmp_blade_base = (m_base as Node3D).global_position
				_tmp_blade_tip = (m_tip as Node3D).global_position
				return _tmp_blade_base.is_finite() and _tmp_blade_tip.is_finite()
	if is_instance_valid(knight) and knight.has_meta("weapon_pivot"):
		var wp = knight.get_meta("weapon_pivot")
		if is_instance_valid(wp) and wp is Node3D:
			var xf: Transform3D = (wp as Node3D).global_transform
			_tmp_blade_base = xf * Vector3(0.0, 0.08, 0.0)
			_tmp_blade_tip = xf * Vector3(0.0, 1.32, 0.0)
			return _tmp_blade_base.is_finite() and _tmp_blade_tip.is_finite()
	if is_instance_valid(wrapper):
		var xf2: Transform3D = wrapper.global_transform
		_tmp_blade_base = xf2 * Vector3(0.28, 0.85, 0.34)
		_tmp_blade_tip = xf2 * Vector3(1.18, 1.55, 0.34)
		return _tmp_blade_base.is_finite() and _tmp_blade_tip.is_finite()
	return false


func _emit_trail_quad(
	mesh: ImmediateMesh,
	b0: Vector3,
	t0: Vector3,
	u0: float,
	a0: float,
	b1: Vector3,
	t1: Vector3,
	u1: float,
	a1: float
) -> void:
	var c0 := Color(1.0, 1.0, 1.0, a0)
	var c1 := Color(1.0, 1.0, 1.0, a1)
	mesh.surface_set_uv(Vector2(u0, 0.0))
	mesh.surface_set_color(c0)
	mesh.surface_add_vertex(b0)
	mesh.surface_set_uv(Vector2(u0, 1.0))
	mesh.surface_set_color(c0)
	mesh.surface_add_vertex(t0)
	mesh.surface_set_uv(Vector2(u1, 1.0))
	mesh.surface_set_color(c1)
	mesh.surface_add_vertex(t1)

	mesh.surface_set_uv(Vector2(u0, 0.0))
	mesh.surface_set_color(c0)
	mesh.surface_add_vertex(b0)
	mesh.surface_set_uv(Vector2(u1, 1.0))
	mesh.surface_set_color(c1)
	mesh.surface_add_vertex(t1)
	mesh.surface_set_uv(Vector2(u1, 0.0))
	mesh.surface_set_color(c1)
	mesh.surface_add_vertex(b1)


func _update_single_weapon_trail(
	tr: WeaponTrail,
	wrapper: Node3D,
	knight: Node3D,
	is_on: bool,
	strength_in: float,
	col_in: Color,
	core_in: Color,
	dt_step: float
) -> void:
	if tr == null or tr.mesh == null or not is_instance_valid(tr.mi):
		return
	if not _web_knights or _stress_mode:
		if tr.mi.visible:
			tr.mi.visible = false
		return
	if not is_on and tr.count == 0 and tr.fade <= 0.005:
		if tr.mi.visible:
			tr.mi.visible = false
		return

	if dt_step > 0.0 and tr.count > 0:
		for i in tr.count:
			var idx := posmod(tr.head - i, TRAIL_CAP)
			tr.ages[idx] += dt_step
		while tr.count > 0:
			var tail_idx := posmod(tr.head - (tr.count - 1), TRAIL_CAP)
			if tr.ages[tail_idx] >= TRAIL_MAX_AGE:
				tr.count -= 1
			else:
				break

	var has_blade := is_on and _get_blade_world_endpoints(wrapper, knight)
	if has_blade:
		if not tr.was_on:
			tr.count = 0
		tr.was_on = true
		tr.fade = 1.0
		tr.col = col_in
		tr.core = core_in
		tr.strength = clampf(strength_in, 0.05, 3.0)
		var should_push := (tr.count == 0)
		if not should_push:
			var d_tip := _tmp_blade_tip.distance_squared_to(tr.tip_pts[tr.head])
			var d_base := _tmp_blade_base.distance_squared_to(tr.base_pts[tr.head])
			if d_tip > 16.0:
				tr.count = 0
				should_push = true
			elif d_tip > 0.00015 or d_base > 0.00015:
				should_push = true
		if should_push:
			tr.head = (tr.head + 1) % TRAIL_CAP
			tr.base_pts[tr.head] = _tmp_blade_base
			tr.tip_pts[tr.head] = _tmp_blade_tip
			tr.ages[tr.head] = 0.0
			tr.count = mini(tr.count + 1, TRAIL_CAP)
	else:
		tr.was_on = false
		if dt_step > 0.0:
			tr.fade = maxf(0.0, tr.fade - dt_step * 7.5)
		if tr.fade <= 0.005:
			tr.count = 0

	tr.mesh.clear_surfaces()
	if tr.count < 2 or tr.fade <= 0.005:
		tr.mi.visible = false
		return

	var eff_intensity := clampf(tr.strength * tr.fade, 0.0, 3.0)
	if tr.mat is ShaderMaterial:
		var sm: ShaderMaterial = tr.mat
		sm.set_shader_parameter("trail_color", tr.col)
		sm.set_shader_parameter("core_color", tr.core)
		sm.set_shader_parameter("intensity", eff_intensity)
	elif tr.mat is StandardMaterial3D:
		(tr.mat as StandardMaterial3D).albedo_color = Color(tr.col.r, tr.col.g, tr.col.b, clampf(eff_intensity, 0.0, 1.0))

	var denom := float(maxi(1, tr.count - 1))
	var started := false
	for i in (tr.count - 1):
		var i0 := posmod(tr.head - maxi(0, i - 1), TRAIL_CAP)
		var i1 := posmod(tr.head - i, TRAIL_CAP)
		var i2 := posmod(tr.head - (i + 1), TRAIL_CAP)
		var i3 := posmod(tr.head - mini(tr.count - 1, i + 2), TRAIL_CAP)

		var b1 := tr.base_pts[i1]
		var t1 := tr.tip_pts[i1]
		var b2 := tr.base_pts[i2]
		var t2 := tr.tip_pts[i2]
		if not b1.is_finite() or not t1.is_finite() or not b2.is_finite() or not t2.is_finite():
			continue
		if t1.distance_squared_to(t2) > 16.0:
			continue
		if _declip3d != null and _declip_enabled:
			b1 = _declip3d.clamp_trail_point(b1)
			t1 = _declip3d.clamp_trail_point(t1)
			b2 = _declip3d.clamp_trail_point(b2)
			t2 = _declip3d.clamp_trail_point(t2)

		if not started:
			tr.mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			started = true

		var u1 := float(i) / denom
		var u2 := float(i + 1) / denom
		var age_f1 := clampf(1.0 - (tr.ages[i1] / TRAIL_MAX_AGE) * 0.65, 0.0, 1.0)
		var age_f2 := clampf(1.0 - (tr.ages[i2] / TRAIL_MAX_AGE) * 0.65, 0.0, 1.0)
		var a1 := clampf((1.0 - u1) * age_f1 * tr.fade, 0.0, 1.0)
		var a2 := clampf((1.0 - u2) * age_f2 * tr.fade, 0.0, 1.0)

		if tr.count >= 3:
			var bm := (b1 * 9.0 + b2 * 9.0 - tr.base_pts[i0] - tr.base_pts[i3]) * 0.0625
			var tm := (t1 * 9.0 + t2 * 9.0 - tr.tip_pts[i0] - tr.tip_pts[i3]) * 0.0625
			if _declip3d != null and _declip_enabled:
				bm = _declip3d.clamp_trail_point(bm)
				tm = _declip3d.clamp_trail_point(tm)
			var um := (u1 + u2) * 0.5
			var am := (a1 + a2) * 0.5
			_emit_trail_quad(tr.mesh, b1, t1, u1, a1, bm, tm, um, am)
			_emit_trail_quad(tr.mesh, bm, tm, um, am, b2, t2, u2, a2)
		else:
			_emit_trail_quad(tr.mesh, b1, t1, u1, a1, b2, t2, u2, a2)

	if started:
		tr.mesh.surface_end()
		tr.mi.visible = true
	else:
		tr.mi.visible = false


func _update_weapon_trails_from_ev(ev: Dictionary, dt_step: float) -> void:
	var tr_ev = ev.get("trail")
	if not (tr_ev is Dictionary):
		_update_single_weapon_trail(_caster_trail, _caster_root, _caster_knight, false, 0.0, Color.WHITE, Color.WHITE, dt_step)
		_update_single_weapon_trail(_enemy_trail, _enemy_root, _enemy_knight, false, 0.0, Color.WHITE, Color.WHITE, dt_step)
		return
	var td: Dictionary = tr_ev
	var col_raw = td.get("color")
	var core_raw = td.get("core_color")
	var col: Color = col_raw if col_raw is Color else Color(1.0, 0.72, 0.28, 1.0)
	var core: Color = core_raw if core_raw is Color else Color(1.0, 0.96, 0.85, 1.0)
	var c_on := bool(td.get("caster_on", false))
	var c_str := float(td.get("caster_strength", 1.0))
	var e_on := bool(td.get("enemy_on", false))
	var e_str := float(td.get("enemy_strength", 1.0))
	_update_single_weapon_trail(_caster_trail, _caster_root, _caster_knight, c_on, c_str, col, core, dt_step)
	_update_single_weapon_trail(_enemy_trail, _enemy_root, _enemy_knight, e_on, e_str, col, core, dt_step)


func _apply_act3d_poses(ev: Dictionary) -> void:
	if _act3d == null or ev.is_empty():
		return
	var caster_pose = ev.get("caster")
	if caster_pose is Dictionary:
		_act3d.apply_pose_to_rig(_caster_root, _caster_knight, _caster_base_pos, 0.0, caster_pose, false)
	var enemy_pose = ev.get("enemy")
	if enemy_pose is Dictionary:
		_act3d.apply_pose_to_rig(_enemy_root, _enemy_knight, _enemy_base_pos, PI, enemy_pose, true)
	if _declip3d != null and _declip_enabled:
		_declip3d.resolve_duel(_caster_root, _caster_knight, _enemy_root, _enemy_knight)


func _reset_phys_cam_offsets() -> void:
	_phys_cam_pos_offset = Vector3.ZERO
	_phys_cam_look_offset = Vector3.ZERO
	_phys_cam_roll = 0.0
	_phys_cam_fov_kick = 0.0


func _build_knight_phys_info(
	wrapper: Node3D,
	knight: Node3D,
	prev_pos: Vector3,
	prev_blade_base: Vector3,
	prev_blade_tip: Vector3,
	dt: float,
	is_active: bool,
	has_prev: bool,
	is_enemy: bool = false,
	out_dict: Dictionary = {}
) -> Dictionary:
	var pos := wrapper.global_position if is_instance_valid(wrapper) else prev_pos
	if not pos.is_finite():
		pos = Vector3.ZERO
	var vel := Vector3.ZERO
	if has_prev and dt > 0.0001:
		vel = (pos - prev_pos) / dt
		if not vel.is_finite():
			vel = Vector3.ZERO
		elif vel.length() > 25.0:
			vel = vel.normalized() * 25.0
	var yaw := wrapper.rotation.y if is_instance_valid(wrapper) else 0.0
	if is_nan(yaw) or is_inf(yaw):
		yaw = 0.0
	var b_base := pos + Vector3(0.28, 0.85, 0.34)
	var b_tip := pos + Vector3(1.18, 1.55, 0.34)
	if _get_blade_world_endpoints(wrapper, knight):
		b_base = _tmp_blade_base
		b_tip = _tmp_blade_tip
	var pb_base := prev_blade_base if (has_prev and prev_blade_base.is_finite()) else b_base
	var pb_tip := prev_blade_tip if (has_prev and prev_blade_tip.is_finite()) else b_tip

	var helm_pos := pos + Vector3(0.0, 1.66, 0.0)
	var shield_active := false
	var shield_pos := pos + Vector3(0.0, 1.12, 0.0)
	var shield_normal := Vector3(cos(yaw), 0.0, -sin(yaw))
	var shield_right := Vector3(sin(yaw), 0.0, cos(yaw))
	var shield_up := Vector3.UP

	if is_instance_valid(knight) and knight.has_meta("rig"):
		var rig_raw = knight.get_meta("rig")
		if rig_raw is Dictionary:
			var rig: Dictionary = rig_raw
			var head_node = rig.get("head")
			if is_instance_valid(head_node) and head_node is Node3D:
				var hp := (head_node as Node3D).global_position + Vector3(0.0, 0.12, 0.0)
				if hp.is_finite():
					helm_pos = hp
			var shield_node = rig.get("shield")
			if is_active and is_instance_valid(shield_node) and shield_node is Node3D:
				var sn: Node3D = shield_node
				if sn.is_visible_in_tree():
					var s_xf: Transform3D = sn.global_transform
					var local_c := SHIELD_LOCAL_CENTER_ENEMY if is_enemy else SHIELD_LOCAL_CENTER_CASTER
					var sp := s_xf * local_c
					var s_norm_raw := s_xf.basis * _shield_local_normal
					var s_up_raw := s_xf.basis * _shield_local_up
					if sp.is_finite() and s_norm_raw.is_finite() and s_norm_raw.length_squared() > 1e-6 and s_up_raw.is_finite() and s_up_raw.length_squared() > 1e-6:
						shield_active = true
						shield_pos = sp
						shield_normal = s_norm_raw.normalized()
						var up_ortho := s_up_raw - shield_normal * shield_normal.dot(s_up_raw)
						shield_up = up_ortho.normalized() if up_ortho.length_squared() > 1e-6 else Vector3.UP
						shield_right = shield_up.cross(shield_normal).normalized()

	var d := out_dict
	d["pos"] = pos
	d["vel"] = vel
	d["yaw"] = yaw
	d["radius"] = 0.45
	d["height"] = 1.85
	d["blade_base"] = b_base
	d["blade_tip"] = b_tip
	d["prev_blade_base"] = pb_base
	d["prev_blade_tip"] = pb_tip
	d["helm_pos"] = helm_pos
	d["helm_rad"] = 0.24
	d["shield_active"] = shield_active
	d["shield_pos"] = shield_pos
	d["shield_normal"] = shield_normal
	d["shield_right"] = shield_right
	d["shield_up"] = shield_up
	d["shield_half"] = SHIELD_HALF_EXTENTS
	d["active"] = is_active
	return d


func _bake_static_arena_colliders() -> void:
	var braziers_raw = _arena_colliders.get("braziers")
	var braziers: Array = braziers_raw if braziers_raw is Array else []
	var pillars_raw = _arena_colliders.get("pillars")
	var pillars: Array = pillars_raw if pillars_raw is Array else []
	var count := braziers.size() + pillars.size() + 1
	_static_arena_colliders.resize(count * COLLIDER_STRIDE)
	var off := 0
	for item in braziers:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var bp_raw = d.get("pos", Vector3.ZERO)
		var bp: Vector3 = bp_raw if (bp_raw is Vector3 and (bp_raw as Vector3).is_finite()) else Vector3.ZERO
		var br := clampf(float(d.get("radius", 0.52)), 0.05, 8.0)
		var bh := clampf(float(d.get("height", 1.65)), 0.2, 20.0)
		_static_arena_colliders[off + 0] = 1.0
		_static_arena_colliders[off + 1] = bp.x
		_static_arena_colliders[off + 2] = bp.y
		_static_arena_colliders[off + 3] = bp.z
		_static_arena_colliders[off + 4] = bp.y + bh
		_static_arena_colliders[off + 5] = br
		_static_arena_colliders[off + 6] = 0.55
		_static_arena_colliders[off + 7] = 2.0
		off += COLLIDER_STRIDE
	for item in pillars:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var pp_raw = d.get("pos", Vector3.ZERO)
		var pp: Vector3 = pp_raw if (pp_raw is Vector3 and (pp_raw as Vector3).is_finite()) else Vector3.ZERO
		var pr := clampf(float(d.get("radius", 0.80)), 0.05, 8.0)
		var ph := clampf(float(d.get("height", 5.0)), 0.2, 20.0)
		_static_arena_colliders[off + 0] = 1.0
		_static_arena_colliders[off + 1] = pp.x
		_static_arena_colliders[off + 2] = pp.y
		_static_arena_colliders[off + 3] = pp.z
		_static_arena_colliders[off + 4] = pp.y + ph
		_static_arena_colliders[off + 5] = pr
		_static_arena_colliders[off + 6] = 0.50
		_static_arena_colliders[off + 7] = 0.0
		off += COLLIDER_STRIDE
	var fy := float(_arena_colliders.get("floor_y", 0.0))
	if is_nan(fy) or is_inf(fy):
		fy = 0.0
	_static_arena_colliders[off + 0] = 3.0
	_static_arena_colliders[off + 1] = 0.0
	_static_arena_colliders[off + 2] = fy
	_static_arena_colliders[off + 3] = 0.0
	_static_arena_colliders[off + 4] = 2.5
	_static_arena_colliders[off + 5] = 28.8
	_static_arena_colliders[off + 6] = 0.45
	_static_arena_colliders[off + 7] = 0.0
	off += COLLIDER_STRIDE
	if off < _static_arena_colliders.size():
		_static_arena_colliders.resize(off)


func _write_collider_rec(
	off: int,
	c0: float,
	c1: float,
	c2: float,
	c3: float,
	c4: float,
	c5: float,
	c6: float,
	c7: float
) -> int:
	_packed_scene_colliders[off + 0] = c0
	_packed_scene_colliders[off + 1] = c1
	_packed_scene_colliders[off + 2] = c2
	_packed_scene_colliders[off + 3] = c3
	_packed_scene_colliders[off + 4] = c4
	_packed_scene_colliders[off + 5] = c5
	_packed_scene_colliders[off + 6] = c6
	_packed_scene_colliders[off + 7] = c7
	return off + COLLIDER_STRIDE


func _sync_manager_colliders(caster_info: Dictionary, enemy_info: Dictionary) -> void:
	if _manager == null:
		return
	if _stress_mode or not _phys_enabled:
		if not _colliders_cleared:
			_colliders_cleared = true
			if _manager.has_method("clear_arena_colliders"):
				_manager.clear_arena_colliders()
		return
	if not _manager.has_method("set_arena_colliders"):
		return
	_colliders_cleared = false

	var e_active := bool(enemy_info.get("active", false))
	var e_shield := e_active and bool(enemy_info.get("shield_active", false))
	var c_active := bool(caster_info.get("active", false))
	var c_shield := c_active and bool(caster_info.get("shield_active", false))

	var dyn_count := 0
	if e_active:
		dyn_count += 1 + (1 if e_shield else 0)
	if c_active:
		dyn_count += 1 + (1 if c_shield else 0)
	var static_count := _static_arena_colliders.size() / COLLIDER_STRIDE
	var count := mini(dyn_count + static_count, MAX_SCENE_COLLIDERS)
	var needed := count * COLLIDER_STRIDE
	var resized := false
	if _packed_scene_colliders.size() != needed:
		_packed_scene_colliders.resize(needed)
		resized = true

	var off := 0
	var cap_off := needed

	if e_active and off < cap_off:
		var ep: Vector3 = enemy_info["pos"]
		off = _write_collider_rec(off, 1.0, ep.x, ep.y, ep.z, ep.y + 1.85, 0.45, 0.62, 1.0)
		if e_shield and off < cap_off:
			var sp: Vector3 = enemy_info["shield_pos"]
			var sn: Vector3 = enemy_info["shield_normal"]
			off = _write_collider_rec(off, 2.0, sp.x, sp.y, sp.z, sn.x, sn.y, sn.z, SHIELD_DISC_RADIUS)

	if c_active and off < cap_off:
		var cp: Vector3 = caster_info["pos"]
		off = _write_collider_rec(off, 1.0, cp.x, cp.y, cp.z, cp.y + 1.85, 0.45, 0.58, 1.0)
		if c_shield and off < cap_off:
			var csp: Vector3 = caster_info["shield_pos"]
			var csn: Vector3 = caster_info["shield_normal"]
			off = _write_collider_rec(off, 2.0, csp.x, csp.y, csp.z, csn.x, csn.y, csn.z, SHIELD_DISC_RADIUS)

	var copy_n := mini(_static_arena_colliders.size(), cap_off - off)
	if resized or off != _last_static_collider_off:
		for k in copy_n:
			_packed_scene_colliders[off + k] = _static_arena_colliders[k]
		_last_static_collider_off = off
	off += copy_n

	if off < _packed_scene_colliders.size():
		_packed_scene_colliders.resize(off)
		_last_static_collider_off = -1
	_manager.set_arena_colliders(_packed_scene_colliders)


func _sync_manager_intel(caster_info: Dictionary, enemy_info: Dictionary, t_fx: float) -> void:
	if _manager == null:
		return
	if _stress_mode or not _intel_enabled or _intel3d == null or _intel3d_script == null:
		if not _intel_cleared:
			_intel_cleared = true
			if _manager.has_method("clear_intel_state"):
				_manager.clear_intel_state()
		return
	if not _manager.has_method("set_intel_state"):
		return
	_intel_cleared = false
	var dur := maxf(0.1, _cur_duration)
	var fx_phase := fposmod(maxf(0.0, t_fx), dur) / dur if _cur_loop else clampf(t_fx / dur, 0.0, 1.0)
	var buf: PackedFloat32Array = _intel3d_script.pack_intel_state(
		true,
		_intel_profile_id,
		caster_info,
		enemy_info,
		1.0,
		fx_phase,
		15
	)
	_manager.set_intel_state(buf)


func _add_knight_cloak_impulse(wrapper: Node3D, knight: Node3D, gust_add: float, whip_add: float) -> void:
	var ga := 0.0 if (is_nan(gust_add) or is_inf(gust_add)) else gust_add
	var wa := 0.0 if (is_nan(whip_add) or is_inf(whip_add)) else whip_add
	if absf(ga) < 0.0001 and absf(wa) < 0.0001:
		return
	var cm: ShaderMaterial = null
	if is_instance_valid(knight):
		if knight.has_meta("rig"):
			var rig = knight.get_meta("rig")
			if rig is Dictionary and rig.get("cloak_mat") is ShaderMaterial:
				cm = rig["cloak_mat"]
		if cm == null and knight.has_meta("cloak_mat"):
			var raw_cm = knight.get_meta("cloak_mat")
			if raw_cm is ShaderMaterial:
				cm = raw_cm
	if cm == null and is_instance_valid(wrapper) and wrapper.has_meta("cloak_mat"):
		var raw_wcm = wrapper.get_meta("cloak_mat")
		if raw_wcm is ShaderMaterial:
			cm = raw_wcm
	if cm != null:
		var cur_g_raw = cm.get_shader_parameter("wind_gust")
		var cur_w_raw = cm.get_shader_parameter("cloak_whip")
		var cur_g := float(cur_g_raw) if cur_g_raw != null else 0.0
		var cur_w := float(cur_w_raw) if cur_w_raw != null else 0.0
		if is_nan(cur_g) or is_inf(cur_g):
			cur_g = 0.0
		if is_nan(cur_w) or is_inf(cur_w):
			cur_w = 0.0
		cm.set_shader_parameter("wind_gust", clampf(cur_g + ga, 0.0, 2.2))
		cm.set_shader_parameter("cloak_whip", clampf(cur_w + wa, -2.0, 2.0))
		if is_instance_valid(knight) and knight.has_meta("rig"):
			var rig_d = knight.get_meta("rig")
			if rig_d is Dictionary:
				rig_d["_cloak_dirty"] = true


func _apply_phys_outputs(phys_res: Dictionary) -> void:
	if not phys_res.is_empty():
		_phys_last_stats = phys_res
	if not _phys_enabled or phys_res.is_empty():
		_reset_phys_cam_offsets()
		return

	if _web_knights:
		_add_knight_cloak_impulse(
			_caster_root,
			_caster_knight,
			float(phys_res.get("caster_wind_gust", 0.0)),
			float(phys_res.get("caster_cloak_whip", 0.0))
		)
		_add_knight_cloak_impulse(
			_enemy_root,
			_enemy_knight,
			float(phys_res.get("enemy_wind_gust", 0.0)),
			float(phys_res.get("enemy_cloak_whip", 0.0))
		)

	if _act_cam_enabled and not _stress_mode:
		var pos_raw = phys_res.get("cam_pos_offset", Vector3.ZERO)
		var pos_off: Vector3 = pos_raw if (pos_raw is Vector3 and (pos_raw as Vector3).is_finite()) else Vector3.ZERO
		if pos_off.length() > 1.2:
			pos_off = pos_off.normalized() * 1.2

		var look_raw = phys_res.get("cam_look_offset", Vector3.ZERO)
		var look_off: Vector3 = look_raw if (look_raw is Vector3 and (look_raw as Vector3).is_finite()) else Vector3.ZERO
		if look_off.length() > 1.2:
			look_off = look_off.normalized() * 1.2

		var roll_v := float(phys_res.get("cam_roll", 0.0))
		if is_nan(roll_v) or is_inf(roll_v):
			roll_v = 0.0
		roll_v = clampf(roll_v, -0.045, 0.045)

		var fov_v := float(phys_res.get("cam_fov_kick", 0.0))
		if is_nan(fov_v) or is_inf(fov_v):
			fov_v = 0.0
		fov_v = clampf(fov_v, -4.0, 6.0)

		_phys_cam_pos_offset = pos_off
		_phys_cam_look_offset = look_off
		_phys_cam_roll = roll_v
		_phys_cam_fov_kick = fov_v
	else:
		_reset_phys_cam_offsets()


func _reset_action_state(reset_cam_offsets: bool) -> void:
	_hit_stop_id = -1
	_hit_stop_wall_timer = 0.0
	_in_hit_stop = false
	_prev_hs_active = false
	_prev_hs_scale = 1.0
	_prev_hs_id = -1
	_has_prev_knight_pos = false
	_prev_caster_blade_base = Vector3.ZERO
	_prev_caster_blade_tip = Vector3.ZERO
	_prev_enemy_blade_base = Vector3.ZERO
	_prev_enemy_blade_tip = Vector3.ZERO
	_clear_weapon_trails()
	_hide_all_ghosts()
	if reset_cam_offsets:
		_act_cam_dolly = 0.0
		_act_cam_fov_delta = 0.0
		_act_cam_kick = Vector3.ZERO
		_act_cam_target_off = Vector3.ZERO
		_reset_phys_cam_offsets()


func _update_action_camera_offsets(ev, dt_wall: float, snap: bool = false) -> void:
	var damp := 1.0 if snap else (1.0 - exp(-dt_wall * 12.0))
	if _act_cam_enabled and not _stress_mode and ev is Dictionary and not (ev as Dictionary).is_empty():
		var cam_raw = (ev as Dictionary).get("camera")
		if cam_raw is Dictionary:
			var cam_ev: Dictionary = cam_raw
			var tgt_dolly := float(cam_ev.get("dolly", 0.0))
			if is_nan(tgt_dolly) or is_inf(tgt_dolly):
				tgt_dolly = 0.0
			tgt_dolly = clampf(tgt_dolly, -2.5, 3.0)

			var tgt_fov := float(cam_ev.get("fov_delta", 0.0))
			if is_nan(tgt_fov) or is_inf(tgt_fov):
				tgt_fov = 0.0
			tgt_fov = clampf(tgt_fov, -6.0, 8.0)

			var kick_raw = cam_ev.get("kick_dir", Vector3.ZERO)
			var tgt_kick: Vector3 = kick_raw if (kick_raw is Vector3 and (kick_raw as Vector3).is_finite()) else Vector3.ZERO
			if tgt_kick.length() > 1.2:
				tgt_kick = tgt_kick.normalized() * 1.2

			var off_raw = cam_ev.get("target_offset", Vector3.ZERO)
			var tgt_off: Vector3 = off_raw if (off_raw is Vector3 and (off_raw as Vector3).is_finite()) else Vector3.ZERO
			if tgt_off.length() > 2.0:
				tgt_off = tgt_off.normalized() * 2.0

			_act_cam_dolly = lerpf(_act_cam_dolly, tgt_dolly, damp)
			_act_cam_fov_delta = lerpf(_act_cam_fov_delta, tgt_fov, damp)
			_act_cam_kick = _act_cam_kick.lerp(tgt_kick, damp)
			_act_cam_target_off = _act_cam_target_off.lerp(tgt_off, damp)
			return

	_act_cam_dolly = lerpf(_act_cam_dolly, 0.0, damp)
	_act_cam_fov_delta = lerpf(_act_cam_fov_delta, 0.0, damp)
	_act_cam_kick = _act_cam_kick.lerp(Vector3.ZERO, damp)
	_act_cam_target_off = _act_cam_target_off.lerp(Vector3.ZERO, damp)


func _build_cast_reticle() -> void:
	if _capture_mode or is_instance_valid(_cast_reticle):
		return
	var root := Node3D.new()
	root.name = "FloorCastReticle"
	root.visible = false
	add_child(root)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idxs := PackedInt32Array()
	var ring_radii := [Vector2(0.46, 0.52), Vector2(0.18, 0.22)]
	var segs := 36
	for rr in ring_radii:
		var r0: float = rr.x
		var r1: float = rr.y
		var base := verts.size()
		for i in segs:
			var a := float(i) / float(segs) * TAU
			var ca := cos(a)
			var sa := sin(a)
			verts.append(Vector3(ca * r0, 0.025, sa * r0))
			verts.append(Vector3(ca * r1, 0.025, sa * r1))
			norms.append(Vector3.UP)
			norms.append(Vector3.UP)
		for i in segs:
			var i0 := base + i * 2
			var i1 := base + ((i + 1) % segs) * 2
			idxs.append(i0)
			idxs.append(i1)
			idxs.append(i0 + 1)
			idxs.append(i0 + 1)
			idxs.append(i1)
			idxs.append(i1 + 1)

	# 4 cardinal rune ticks
	for k in 4:
		var a := float(k) * PI * 0.5
		var ca := cos(a)
		var sa := sin(a)
		var px := -sa * 0.032
		var pz := ca * 0.032
		var b := verts.size()
		verts.append(Vector3(ca * 0.30 - px, 0.028, sa * 0.30 - pz))
		verts.append(Vector3(ca * 0.30 + px, 0.028, sa * 0.30 + pz))
		verts.append(Vector3(ca * 0.68 + px * 0.55, 0.028, sa * 0.68 + pz * 0.55))
		verts.append(Vector3(ca * 0.68 - px * 0.55, 0.028, sa * 0.68 - pz * 0.55))
		for _n in 4:
			norms.append(Vector3.UP)
		idxs.append(b)
		idxs.append(b + 1)
		idxs.append(b + 2)
		idxs.append(b)
		idxs.append(b + 2)
		idxs.append(b + 3)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idxs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.96, 0.80, 0.36, 0.78)
	mat.no_depth_test = false

	var mi := MeshInstance3D.new()
	mi.name = "ReticleMesh"
	mi.mesh = am
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	_cast_reticle = root
	_cast_reticle_mat = mat


func _show_toast(msg: String, duration: float = 1.6) -> void:
	if msg.is_empty():
		return
	_share_toast_timer = duration
	_share_toast_text = "  |  %s" % msg
	_update_controls_hud()
	if _is_web_cached and not _web_embed:
		JavaScriptBridge.eval("(function(m){try{if(window.__pfx3dOnToast)window.__pfx3dOnToast(m);}catch(e){}})(%s);" % JSON.stringify(msg), true)


func _set_cam_goal(target: Vector3, dist: float, pitch: float, yaw: float, snap: bool = false) -> void:
	_cam_target_goal = target
	_cam_dist_goal = clampf(dist, 1.8, 62.0)
	_cam_pitch_goal = clampf(pitch, 0.04, 1.42)
	if snap or _capture_mode:
		_cam_yaw_goal = yaw
		_cam_yaw = yaw
		_cam_pitch = _cam_pitch_goal
		_cam_dist = _cam_dist_goal
		_cam_target = _cam_target_goal
		_cam_yaw_vel = 0.0
		_cam_pitch_vel = 0.0
		_update_camera_transform(0.0)
	else:
		# Always take the shortest angular arc around Y so presets never spin the long way
		_cam_yaw_goal = _cam_yaw + wrapf(yaw - _cam_yaw, -PI, PI)
		_cam_yaw_vel = 0.0
		_cam_pitch_vel = 0.0


func _pan_camera_screen(delta_px: Vector2) -> void:
	var cy := cos(_cam_yaw)
	var sy := sin(_cam_yaw)
	var cp := cos(_cam_pitch)
	var sp := sin(_cam_pitch)
	var cam_r := Vector3(cy, 0.0, -sy)
	var cam_u := Vector3(-sy * sp, cp, -cy * sp)
	var scale := clampf(_cam_dist_goal, 2.0, 48.0) * 0.00145
	_cam_target_goal += (-cam_r * delta_px.x + cam_u * delta_px.y) * scale
	_cam_target_goal.y = clampf(_cam_target_goal.y, 0.15, 8.5)
	var horiz := Vector2(_cam_target_goal.x, _cam_target_goal.z)
	if horiz.length() > 18.0:
		horiz = horiz.normalized() * 18.0
		_cam_target_goal.x = horiz.x
		_cam_target_goal.z = horiz.y
	_cam_preset = "custom"


func _step_camera_motion(raw_dt: float) -> void:
	if _capture_mode or raw_dt <= 0.0:
		return
	var active_input := _dragging or _panning or not _touch_points.is_empty()
	if not active_input:
		if absf(_cam_yaw_vel) > 1e-4 or absf(_cam_pitch_vel) > 1e-4:
			_cam_yaw_goal += _cam_yaw_vel * raw_dt
			_cam_pitch_goal = clampf(_cam_pitch_goal + _cam_pitch_vel * raw_dt, 0.04, 1.42)
			var decay := exp(-raw_dt * 7.2)
			_cam_yaw_vel *= decay
			_cam_pitch_vel *= decay
			if absf(_cam_yaw_vel) < 1e-4:
				_cam_yaw_vel = 0.0
			if absf(_cam_pitch_vel) < 1e-4:
				_cam_pitch_vel = 0.0
		if _cam_turntable and not _stress_mode:
			_cam_yaw_goal += raw_dt * 0.44
	var k := 16.5 if active_input else 9.5
	var alpha := 1.0 - exp(-raw_dt * k)
	_cam_yaw = lerpf(_cam_yaw, _cam_yaw_goal, alpha)
	_cam_pitch = clampf(lerpf(_cam_pitch, _cam_pitch_goal, alpha), 0.04, 1.42)
	_cam_dist = clampf(lerpf(_cam_dist, _cam_dist_goal, alpha), 1.8, 62.0)
	_cam_target = _cam_target.lerp(_cam_target_goal, alpha)


func _raycast_arena_floor(screen_pos: Vector2) -> Dictionary:
	if _cam == null:
		return {"hit": false}
	var origin := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 1e-4:
		return {"hit": false}
	var t := (0.02 - origin.y) / dir.y
	if t < 0.05 or t > 120.0:
		return {"hit": false}
	var p := origin + dir * t
	if Vector2(p.x, p.z).length() > 19.5:
		return {"hit": false}
	return {"hit": true, "pos": Vector3(p.x, 0.0, p.z)}


func _ray_hits_cylinder(origin: Vector3, dir: Vector3, base_pos: Vector3, height: float, rad: float) -> float:
	# Analytic ray-vs-upright-capsule distance check (zero PhysicsServer3D dependency)
	var seg_a := base_pos + Vector3(0.0, 0.35, 0.0)
	var seg_b := base_pos + Vector3(0.0, height, 0.0)
	var ab := seg_b - seg_a
	var ao := origin - seg_a
	var d_dot_ab := dir.dot(ab)
	var ab_len2 := maxf(1e-5, ab.length_squared())
	var denom := ab_len2 - d_dot_ab * d_dot_ab
	var t_ray := 0.0
	var s_seg := 0.5
	if absf(denom) > 1e-5:
		t_ray = (d_dot_ab * ao.dot(ab) - ab_len2 * ao.dot(dir)) / denom
		s_seg = clampf((d_dot_ab * t_ray + ao.dot(ab)) / ab_len2, 0.0, 1.0)
		t_ray = maxf(0.05, ((seg_a + ab * s_seg) - origin).dot(dir))
	else:
		t_ray = maxf(0.05, ((seg_a + ab * 0.5) - origin).dot(dir))
	var p_ray := origin + dir * t_ray
	var p_seg := seg_a + ab * s_seg
	if p_ray.distance_to(p_seg) <= rad:
		return t_ray
	return -1.0


func _raycast_knights(screen_pos: Vector2) -> String:
	if _cam == null or _stress_mode or not _web_knights:
		return ""
	var origin := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	var best_t := 1e9
	var hit := ""
	if is_instance_valid(_caster_root) and _caster_root.visible:
		var tc := _ray_hits_cylinder(origin, dir, _caster_root.global_position, 1.92, 0.58)
		if tc > 0.0 and tc < best_t:
			best_t = tc
			hit = "caster"
	if is_instance_valid(_enemy_root) and _enemy_root.visible:
		var te := _ray_hits_cylinder(origin, dir, _enemy_root.global_position, 2.08, 0.64)
		if te > 0.0 and te < best_t:
			best_t = te
			hit = "enemy"
	return hit


func _clear_user_casts() -> void:
	if _manager != null:
		for h in _user_cast_handles:
			if h >= 0 and not _manager.is_fx_done(h):
				_manager.despawn(h)
	_user_cast_handles.clear()


func _cast_effect_at_floor(hit_pos: Vector3) -> void:
	if _manager == null or _cur_fx_id.is_empty():
		return
	var alive: Array[int] = []
	for h in _user_cast_handles:
		if h >= 0 and not _manager.is_fx_done(h):
			alive.append(h)
	_user_cast_handles = alive
	while _user_cast_handles.size() >= 12:
		var old_h: int = _user_cast_handles.pop_front()
		_manager.despawn(old_h)
	var to_enemy := _enemy_base_pos - hit_pos
	var yaw := atan2(-to_enemy.z, to_enemy.x) if to_enemy.length_squared() > 0.25 else 0.0
	var cast_seed := 1000 + int(Time.get_ticks_msec() % 8999)
	var h_new: int = _manager.spawn(_cur_fx_id, hit_pos, yaw, 1.0, 1.0, cast_seed, _web_palette)
	if h_new >= 0:
		_user_cast_handles.append(h_new)
	_cast_reticle_pos = hit_pos
	_cast_reticle_valid = true
	_cast_reticle_pulse = 1.0
	if not _web_playing:
		_web_playing = true
	_show_toast("Cast %s (%.1f, %.1f)" % [_cur_fx_id.get_slice("/", 1), hit_pos.x, hit_pos.z], 1.2)
	_push_web_state(false)


func _update_cast_reticle(raw_dt: float) -> void:
	if not is_instance_valid(_cast_reticle):
		return
	var alt_held := Input.is_key_pressed(KEY_ALT)
	var want_show := (not _capture_mode) and (not _stress_mode) and (_cast_mode or alt_held or _cast_reticle_pulse > 0.01)
	if want_show and (_cast_mode or alt_held) and _has_hover and not _dragging and not _panning:
		var hit := _raycast_arena_floor(_last_hover_pos)
		if bool(hit.get("hit", false)):
			_cast_reticle_pos = hit["pos"]
			_cast_reticle_valid = true
		else:
			_cast_reticle_valid = false
	elif not _cast_mode and not alt_held and _cast_reticle_pulse <= 0.01:
		_cast_reticle_valid = false

	_cast_reticle.visible = want_show and _cast_reticle_valid
	if _cast_reticle.visible:
		_cast_reticle.global_position = _cast_reticle_pos
		_cast_reticle.rotation.y = _env_time * 1.15
		if _cast_reticle_pulse > 0.0:
			_cast_reticle_pulse = maxf(0.0, _cast_reticle_pulse - raw_dt * 3.2)
		var sc := 1.0 + _cast_reticle_pulse * 0.42 + sin(_env_time * 4.5) * 0.03
		_cast_reticle.scale = Vector3(sc, 1.0, sc)
		if _cast_reticle_mat != null:
			var a := clampf(0.68 + _cast_reticle_pulse * 0.30, 0.0, 0.98)
			_cast_reticle_mat.albedo_color = Color(1.0, 0.84 + _cast_reticle_pulse * 0.14, 0.42 + _cast_reticle_pulse * 0.25, a)


func _apply_camera_preset(preset_name: String, snap: bool = false) -> void:
	var p := preset_name.strip_edges().to_lower()
	_cam_preset = p
	match p:
		"caster", "knight":
			_cam_preset = "caster"
			var cpos := _caster_root.global_position if is_instance_valid(_caster_root) else _caster_base_pos
			_set_cam_goal(cpos + Vector3(0.0, 1.12, 0.0), 2.95, 0.18, 0.62, snap)
			_show_toast("Cam: Tarnished Knight")
		"enemy", "boss":
			_cam_preset = "enemy"
			var epos := _enemy_root.global_position if is_instance_valid(_enemy_root) else _enemy_base_pos
			_set_cam_goal(epos + Vector3(0.0, 1.22, 0.0), 3.15, 0.16, -2.48, snap)
			_show_toast("Cam: Crucible Knight")
		"low", "heroic":
			_cam_preset = "low"
			_set_cam_goal(Vector3(1.15, 0.92, 0.0), 6.2, 0.07, 0.56, snap)
			_show_toast("Cam: Low Heroic")
		"top", "overhead":
			_cam_preset = "top"
			_set_cam_goal(Vector3(1.1, 0.6, 0.0), 11.4, 1.24, 0.02, snap)
			_show_toast("Cam: Overhead Tactical")
		_:
			_cam_preset = "default"
			if _stress_mode:
				var is_web_cam := OS.has_feature("web")
				_set_cam_goal(Vector3(0.0, 1.8, 0.0), 18.5 if is_web_cam else 31.5, 0.42 if is_web_cam else 0.46, 0.35, snap)
			else:
				_frame_for_effect(_cur_fx_id, snap)
			if not snap:
				_show_toast("Cam: Duel Default")
	_push_web_state(false)


func _cycle_camera_preset() -> void:
	var order: Array[String] = ["default", "caster", "enemy", "low", "top"]
	var idx := order.find(_cam_preset)
	var next_p: String = order[(idx + 1) % order.size()]
	_apply_camera_preset(next_p, false)


func _set_turntable(on: bool, show_msg: bool = true) -> void:
	_cam_turntable = on
	_update_controls_hud()
	if show_msg:
		_show_toast("Turntable: %s" % ("ON" if on else "OFF"))
	_push_web_state(false)


func _set_cast_mode(on: bool, show_msg: bool = true) -> void:
	_cast_mode = on
	_update_controls_hud()
	if show_msg:
		_show_toast("Floor Cast: %s (click arena)" % ("ON" if on else "OFF"))
	_push_web_state(false)


func _toggle_playing() -> void:
	_web_playing = not _web_playing
	_update_controls_hud()
	_show_toast("Playing" if _web_playing else "Paused (use , / . to step)")
	_push_web_state(false)


func _cycle_speed() -> void:
	var speeds := [1.0, 0.5, 0.25, 0.1, 1.5]
	var best_i := 0
	var best_d := 1e9
	for i in speeds.size():
		var d := absf(_web_speed - speeds[i])
		if d < best_d:
			best_d = d
			best_i = i
	_web_speed = speeds[(best_i + 1) % speeds.size()]
	_update_controls_hud()
	_show_toast("Speed: %s×" % str(_web_speed))
	_push_web_state(false)


func _scrub_to(t_sec: float) -> void:
	if _stress_mode or _manager == null or _cur_fx_id.is_empty():
		return
	_web_playing = false
	var t := clampf(t_sec, 0.0, maxf(0.01, _cur_duration))
	_cur_fx_elapsed = t
	_replay_timer = t
	var pos := Vector3(2.8, 0.0, 0.0) if _cur_fx_id.begins_with("impacts/") else Vector3.ZERO
	var fx_seed := _web_seed if _web_seed > 0 else (101 + _cur_idx)
	if _cur_handle < 0 or _manager.is_fx_done(_cur_handle):
		_cur_handle = _manager.spawn(_cur_fx_id, pos, 0.0, 1.0, 1.0, fx_seed, _web_palette)
	_manager.set_fx_time(_cur_handle, t, true)
	if _act3d != null:
		var ev: Dictionary = _act3d.evaluate(_cur_fx_id, _cur_meta, t, _env_time, false)
		_cur_act_name = str(ev.get("act_name", ""))
		_apply_act3d_poses(ev)
		_update_ghosts(ev.get("ghosts"))
		_update_action_camera_offsets(ev, 0.0, true)
	else:
		_update_knight_life(t)
	_manager.step(0.0, _cam.global_position)
	_update_hud(_hud_prims_last)
	_push_web_state(false)


func _step_frames(delta_frames: int) -> void:
	if _stress_mode:
		return
	var fps := maxf(1.0, float(_cur_meta.get("fps", 30.0)))
	var step_s := float(delta_frames) / fps
	var cur_t := fposmod(_cur_fx_elapsed, _cur_duration) if (_cur_loop and _cur_duration > 0.0) else clampf(_cur_fx_elapsed, 0.0, _cur_duration)
	var next_t := fposmod(cur_t + step_s, _cur_duration) if (_cur_loop and _cur_duration > 0.0) else clampf(cur_t + step_s, 0.0, _cur_duration)
	_scrub_to(next_t)


func _on_hud_scrubber_changed(val: float) -> void:
	if _hud_scrub_syncing or _stress_mode:
		return
	_scrub_to(val * _cur_duration)


func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "ArenaCamera"
	_cam.fov = BASE_CAM_FOV
	_cam.near = 0.08
	_cam.far = 320.0
	_cam.current = true
	add_child(_cam)
	_cam_yaw_goal = _cam_yaw
	_cam_pitch_goal = _cam_pitch
	_cam_dist_goal = _cam_dist
	_cam_target_goal = _cam_target
	_update_camera_transform(0.0)


var _last_cam_pos: Vector3 = Vector3(1e9, 1e9, 1e9)
var _last_cam_tgt: Vector3 = Vector3(1e9, 1e9, 1e9)
var _last_cam_roll: float = 1e9
var _last_cam_fov: float = -1.0
var _is_web_cached: bool = false

func _update_camera_transform(shake_amp: float) -> void:
	var cp := cos(_cam_pitch)
	var sp := sin(_cam_pitch)
	var cy := cos(_cam_yaw)
	var sy := sin(_cam_yaw)
	var eff_dist := _cam_dist if _stress_mode else clampf(_cam_dist + _act_cam_dolly, 1.6, 62.0)
	var eff_target := _cam_target if _stress_mode else (_cam_target + _act_cam_target_off)
	if not _capture_mode and _vp_aspect < 0.95:
		var p_scale := clampf(1.06 / maxf(_vp_aspect, 0.42), 1.0, 1.92)
		eff_dist = minf(72.0, eff_dist * p_scale)
		if not _stress_mode and _web_knights:
			eff_target.x = lerpf(eff_target.x, 1.55, clampf((0.95 - _vp_aspect) * 1.4, 0.0, 0.65))
	var eff_kick := Vector3.ZERO if _stress_mode else _act_cam_kick
	var offset := Vector3(sy * cp, sp, cy * cp) * eff_dist
	var shake_v := Vector3.ZERO
	if shake_amp > 0.001:
		shake_v = Vector3(
			sin(_shake_phase * 57.3) * 0.12,
			cos(_shake_phase * 71.9) * 0.10,
			sin(_shake_phase * 43.1) * 0.08
		) * minf(1.6, shake_amp)
	if _in_hit_stop and not _stress_mode and not _capture_mode:
		shake_v += Vector3(
			sin(_shake_phase * 149.0) * 0.042,
			cos(_shake_phase * 173.0) * 0.036,
			sin(_shake_phase * 127.0) * 0.030
		)
	var use_phys_cam := (not _stress_mode) and _act_cam_enabled and _phys_enabled
	var phys_pos_off := _phys_cam_pos_offset if use_phys_cam else Vector3.ZERO
	var phys_look_off := _phys_cam_look_offset if use_phys_cam else Vector3.ZERO
	var phys_roll := clampf(_phys_cam_roll, -0.045, 0.045) if use_phys_cam else 0.0
	var phys_fov_kick := _phys_cam_fov_kick if use_phys_cam else 0.0

	var cam_pos := eff_target + offset + eff_kick + shake_v + phys_pos_off
	var look_tgt := eff_target + eff_kick * 0.25 + shake_v * 0.35 + phys_look_off
	if _declip3d != null and _declip_enabled:
		if _stress_mode:
			if cam_pos.y < 0.35:
				cam_pos.y = 0.35
		else:
			var c_wp := _caster_root.global_position if is_instance_valid(_caster_root) else _caster_base_pos
			var e_wp := _enemy_root.global_position if is_instance_valid(_enemy_root) else _enemy_base_pos
			cam_pos = _declip3d.resolve_camera(look_tgt, cam_pos, c_wp, e_wp, _web_knights)
	if cam_pos.is_finite() and look_tgt.is_finite() and cam_pos.distance_squared_to(look_tgt) > 1e-4:
		if _last_cam_pos.distance_squared_to(cam_pos) > 1e-10 or _last_cam_tgt.distance_squared_to(look_tgt) > 1e-10 or absf(_last_cam_roll - phys_roll) > 1e-6:
			_last_cam_pos = cam_pos
			_last_cam_tgt = look_tgt
			_last_cam_roll = phys_roll
			_cam.global_position = cam_pos
			_cam.look_at(look_tgt, Vector3.UP)
			if absf(phys_roll) > 0.0001:
				_cam.rotate_object_local(Vector3.BACK, phys_roll)
	var target_fov := STRESS_CAM_FOV if _stress_mode else clampf(BASE_CAM_FOV + _act_cam_fov_delta + phys_fov_kick, 34.0, 50.0)
	if absf(_last_cam_fov - target_fov) > 1e-4:
		_last_cam_fov = target_fov
		_cam.fov = target_fov


func _build_manager() -> void:
	if not ResourceLoader.exists(MANAGER_PATH):
		printerr("Pixelfx3DManager missing at %s" % MANAGER_PATH)
		return
	var mgr_script = load(MANAGER_PATH)
	_manager = mgr_script.new()
	_manager.name = "Pixelfx3DManager"
	_manager.use_native = true
	_manager.auto_process = false
	add_child(_manager)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "HUD"
	add_child(_hud_layer)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 16)
	_hud_layer.add_child(margin)

	# Outer Soulsborne antique-gold bordered frame
	_hud_panel = PanelContainer.new()
	var outer_sb := StyleBoxFlat.new()
	outer_sb.bg_color = Color(0.036, 0.032, 0.035, 0.84)
	outer_sb.border_color = Color(0.74, 0.57, 0.28, 0.90)
	outer_sb.set_border_width_all(1)
	outer_sb.set_corner_radius_all(2)
	outer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	outer_sb.shadow_size = 10
	outer_sb.content_margin_left = 3
	outer_sb.content_margin_right = 3
	outer_sb.content_margin_top = 3
	outer_sb.content_margin_bottom = 3
	_hud_panel.add_theme_stylebox_override("panel", outer_sb)
	margin.add_child(_hud_panel)

	# Inner hairline gilded double-border
	var inner_frame := PanelContainer.new()
	var inner_sb := StyleBoxFlat.new()
	inner_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	inner_sb.border_color = Color(0.56, 0.43, 0.21, 0.52)
	inner_sb.set_border_width_all(1)
	inner_sb.set_corner_radius_all(1)
	inner_sb.content_margin_left = 14
	inner_sb.content_margin_right = 16
	inner_sb.content_margin_top = 9
	inner_sb.content_margin_bottom = 9
	inner_frame.add_theme_stylebox_override("panel", inner_sb)
	_hud_panel.add_child(inner_frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	inner_frame.add_child(vb)

	_hud_title = Label.new()
	_hud_title.add_theme_font_size_override("font_size", 18)
	_hud_title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.67))
	vb.add_child(_hud_title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 1)
	divider.color = Color(0.68, 0.52, 0.24, 0.42)
	vb.add_child(divider)

	_hud_meta = Label.new()
	_hud_meta.add_theme_font_size_override("font_size", 13)
	_hud_meta.add_theme_color_override("font_color", Color(0.83, 0.78, 0.70))
	vb.add_child(_hud_meta)

	_hud_stats = Label.new()
	_hud_stats.add_theme_font_size_override("font_size", 13)
	_hud_stats.add_theme_color_override("font_color", Color(0.73, 0.87, 0.80))
	vb.add_child(_hud_stats)

	if not _capture_mode:
		var scrub_row := HBoxContainer.new()
		scrub_row.add_theme_constant_override("separation", 10)
		vb.add_child(scrub_row)

		_hud_scrubber = HSlider.new()
		_hud_scrubber.min_value = 0.0
		_hud_scrubber.max_value = 1.0
		_hud_scrubber.step = 0.002
		_hud_scrubber.value = 0.0
		_hud_scrubber.custom_minimum_size = Vector2(220, 18)
		_hud_scrubber.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hud_scrubber.focus_mode = Control.FOCUS_NONE
		_hud_scrubber.value_changed.connect(_on_hud_scrubber_changed)
		scrub_row.add_child(_hud_scrubber)

		_hud_time_lbl = Label.new()
		_hud_time_lbl.add_theme_font_size_override("font_size", 12)
		_hud_time_lbl.add_theme_color_override("font_color", Color(0.90, 0.82, 0.62))
		_hud_time_lbl.text = "0.00 / 1.00s"
		scrub_row.add_child(_hud_time_lbl)

	var bot_margin := MarginContainer.new()
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.add_theme_constant_override("margin_left", 18)
	bot_margin.add_theme_constant_override("margin_right", 18)
	bot_margin.add_theme_constant_override("margin_bottom", 12)
	_hud_layer.add_child(bot_margin)

	_hud_controls_bar = PanelContainer.new()
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = Color(0.032, 0.028, 0.032, 0.68)
	bar_sb.border_color = Color(0.60, 0.46, 0.22, 0.45)
	bar_sb.border_width_top = 1
	bar_sb.border_width_bottom = 1
	bar_sb.border_width_left = 1
	bar_sb.border_width_right = 1
	bar_sb.set_corner_radius_all(2)
	bar_sb.content_margin_left = 12
	bar_sb.content_margin_right = 12
	bar_sb.content_margin_top = 5
	bar_sb.content_margin_bottom = 5
	_hud_controls_bar.add_theme_stylebox_override("panel", bar_sb)
	bot_margin.add_child(_hud_controls_bar)

	_hud_controls = Label.new()
	_hud_controls.add_theme_font_size_override("font_size", 12)
	_hud_controls.add_theme_color_override("font_color", Color(0.80, 0.74, 0.64, 0.90))
	_update_controls_hud()
	_hud_controls_bar.add_child(_hud_controls)

	if _capture_no_hud or _web_embed:
		_hud_layer.visible = false
	elif _capture_mode:
		_hud_controls_bar.visible = false


func _update_controls_hud() -> void:
	if _hud_controls == null:
		return
	var cam_tag := "ON" if _act_cam_enabled else "OFF"
	var phys_tag := "ON" if _phys_enabled else "OFF"
	var intel_tag := "ON" if _intel_enabled else "OFF"
	var cast_tag := "ON" if _cast_mode else "OFF"
	var orb_tag := "ON" if _cam_turntable else "OFF"
	var play_tag := "PLAY" if _web_playing else "HOLD"
	var txt := "[←/→/Space] FX  [H] %s  [,/.] Step  [S] %s×  [1-5/0] Cam  [O] Orbit:%s  [G/Alt+Click] Cast:%s  [C] ActCam:%s  [P] Phys:%s  [I] AI:%s  [R] Replay  [U] HUD  [LDrag/RDrag/Wheel] Orbit/Pan/Zoom" % [play_tag, str(_web_speed), orb_tag, cast_tag, cam_tag, phys_tag, intel_tag]
	if _share_toast_timer > 0.0 and not _share_toast_text.is_empty():
		txt += _share_toast_text
	_hud_controls.text = txt


func _load_library() -> void:
	if not ResourceLoader.exists(LIB_PATH):
		printerr("library_3d.gd missing at %s" % LIB_PATH)
		return
	_lib = load(LIB_PATH)
	var raw_ids = _lib.ids()
	_ids.clear()
	var cat_set := {}
	for id in raw_ids:
		var s := str(id)
		_ids.append(s)
		var cat := s.get_slice("/", 0)
		cat_set[cat] = true
	_categories.clear()
	var keys := cat_set.keys()
	keys.sort()
	for k in keys:
		_categories.append(str(k))


func _effect_spawn_pos(id: String) -> Vector3:
	if id.begins_with("impacts/"):
		return Vector3(2.8, 0.0, 0.0)
	if id == "nature/spore-burst":
		return Vector3(1.70, 0.0, 0.0)
	return Vector3.ZERO


func _frame_for_effect(id: String, snap: bool = false) -> void:
	var cat := id.get_slice("/", 0)
	_cam_preset = "default"
	var tgt := Vector3(1.1, 1.15, 0.0)
	var dist := 7.4
	var pitch := 0.28
	var yaw := 0.42
	if id == "nature/spore-burst":
		tgt = Vector3(1.62, 1.15, 0.0)
		dist = 6.4
		pitch = 0.23
		yaw = 0.35
		_set_cam_goal(tgt, dist, pitch, yaw, snap or _capture_mode)
		return
	if id == "ice/ice-spikes":
		tgt = Vector3(1.52, 1.04, 0.0)
		dist = 7.1
		pitch = 0.24
		yaw = 0.36
		_set_cam_goal(tgt, dist, pitch, yaw, snap or _capture_mode)
		return
	match cat:
		"weather":
			tgt = Vector3(0.0, 2.2, 0.0)
			dist = 12.5
			pitch = 0.24
			yaw = 0.45
		"explosions", "earth", "lightning", "fire":
			tgt = Vector3(0.9, 1.35, 0.0)
			dist = 8.4
			pitch = 0.28
			yaw = 0.42
		"ui", "pickups":
			tgt = Vector3(0.0, 1.15, 0.0)
			dist = 5.4
			pitch = 0.22
			yaw = 0.35
		"status":
			tgt = Vector3(0.0, 1.05, 0.0)
			dist = 5.2
			pitch = 0.22
			yaw = 0.38
		_:
			pass
	_set_cam_goal(tgt, dist, pitch, yaw, snap or _capture_mode)


func _play_index(idx: int, reset_camera: bool = true) -> void:
	if _ids.is_empty() or _manager == null:
		return
	_stress_mode = false
	_stress_slots.clear()
	_user_cast_handles.clear()
	_manager.clear_all()

	_cur_idx = posmod(idx, _ids.size())
	var id := _ids[_cur_idx]
	var meta: Dictionary = _lib.meta_of(id)
	var sp: Dictionary = _lib.spec_of(id)
	_cur_fx_id = id
	_cur_fx_cat = id.get_slice("/", 0)
	_cur_meta = meta
	_cur_pal_name = str(meta.get("theme", ""))
	if _cur_pal_name.is_empty():
		_cur_pal_name = str(sp.get("palette", "custom")) if sp.get("palette") is String else "custom"
	_cur_act_name = ""
	_colliders_cleared = false
	_intel_cleared = false
	_cur_duration = maxf(0.1, float(meta.get("duration", 1.0)))
	_cur_hit_time = float(meta.get("hit_time", -1.0))
	_cur_loop = bool(meta.get("loop", false))
	_cur_fx_elapsed = 0.0
	_replay_timer = 0.0
	_reset_action_state(reset_camera)

	var pos := _effect_spawn_pos(id)
	var fx_seed := _web_seed if _web_seed > 0 else (101 + _cur_idx)
	_cur_handle = _manager.spawn(id, pos, 0.0, 1.0, 1.0, fx_seed, _web_palette)
	if _phys3d != null:
		_phys3d.reset_for_effect(id, meta, fx_seed, pos, false)
		_phys_last_stats = _phys3d.get_stats()
	if _intel3d != null:
		_intel3d.reset_for_effect(id, meta, fx_seed, pos, false)
		_intel_last_stats = _intel3d.get_stats()
		_intel_profile_id = int(_intel_last_stats.get("profile_id", 0))
	if reset_camera:
		_frame_for_effect(id)
	_update_hud(0)
	_sync_web_url()
	_push_web_state(false)


func _enter_stress_mode(reset_camera := true) -> void:
	if _ids.is_empty() or _manager == null:
		return
	_stress_mode = true
	_stress_slots.clear()
	_user_cast_handles.clear()
	_manager.clear_all()
	_sync_manager_colliders({}, {})
	_sync_manager_intel({}, {}, 0.0)
	_cur_act_name = ""
	_reset_action_state(true)

	var is_web := OS.has_feature("web")
	var spawn_indices: Array[int] = []
	if is_web and _ids.size() > 36:
		for k in 36:
			spawn_indices.append(int(floor(float(k) * float(_ids.size()) / 36.0)))
	else:
		for i in _ids.size():
			spawn_indices.append(i)

	var rings := [
		{"r": 4.8, "n": 18},
		{"r": 8.4, "n": 30},
		{"r": 12.2, "n": 42},
		{"r": 16.0, "n": 50},
		{"r": 19.8, "n": 52},
		{"r": 23.6, "n": 56},
	]
	if is_web:
		rings = [
			{"r": 4.8, "n": 14},
			{"r": 8.8, "n": 22},
		]
	var ring_idx := 0
	var slot_in_ring := 0
	for i in spawn_indices:
		while ring_idx < rings.size() - 1 and slot_in_ring >= int(rings[ring_idx]["n"]):
			slot_in_ring = 0
			ring_idx += 1
		var rc: Dictionary = rings[ring_idx]
		var rad: float = float(rc["r"])
		var rn: int = int(rc["n"])
		var ang := float(slot_in_ring) / float(rn) * TAU + float(ring_idx) * 0.31
		slot_in_ring += 1

		var id := _ids[i]
		var meta: Dictionary = _lib.meta_of(id)
		var dur := maxf(0.1, float(meta.get("duration", 1.0)))
		var is_loop := bool(meta.get("loop", false))
		var pos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var yaw := -ang + PI * 0.5
		var fx_seed := 1000 + i
		var h: int = _manager.spawn(id, pos, yaw, 1.0, 1.0, fx_seed, _web_palette)
		if h >= 0:
			var t_stagger := dur * (0.22 + fposmod(float(i) * 0.137, 0.50))
			_manager.set_fx_time(h, t_stagger, true)
			_stress_slots.append({
				"handle": h,
				"id": id,
				"pos": pos,
				"yaw": yaw,
				"dur": dur,
				"loop": is_loop,
				"seed": fx_seed,
			})

	if _phys3d != null:
		_phys3d.reset_for_effect("stress", {}, 1000, Vector3.ZERO, true)
		_phys_last_stats = _phys3d.get_stats()
	if _intel3d != null:
		_intel3d.reset_for_effect("stress", {}, 1000, Vector3.ZERO, true)
		_intel_last_stats = _intel3d.get_stats()
		_intel_profile_id = int(_intel_last_stats.get("profile_id", 0))
	if reset_camera:
		_cam_preset = "default"
		_set_cam_goal(Vector3(0.0, 1.8, 0.0), 18.5 if is_web else 31.5, 0.42 if is_web else 0.46, 0.35, _capture_mode)
	_update_hud(0)
	_sync_web_url()
	_push_web_state(false)


func _cycle_category() -> void:
	if _categories.is_empty() or _ids.is_empty():
		return
	var cur_cat := _ids[_cur_idx].get_slice("/", 0)
	var ci := _categories.find(cur_cat)
	var next_cat := _categories[(ci + 1) % _categories.size()]
	for i in _ids.size():
		if _ids[i].begins_with(next_cat + "/"):
			_play_index(i)
			return


func _set_intel_enabled(on: bool) -> void:
	_intel_enabled = on
	if _intel3d != null:
		_intel3d.set_enabled(_intel_enabled)
		_intel_last_stats = _intel3d.get_stats()
		_intel_profile_id = int(_intel_last_stats.get("profile_id", _intel_profile_id))
	if not _intel_enabled:
		if _manager != null and _manager.has_method("clear_intel_state"):
			_manager.clear_intel_state()
	_update_controls_hud()
	_update_hud(_hud_prims_last)
	_sync_web_url()
	_push_web_state(false)


func _toggle_intel() -> void:
	_set_intel_enabled(not _intel_enabled)


func _set_declip_enabled(on: bool) -> void:
	_declip_enabled = on
	if _declip3d != null:
		_declip3d.set_enabled(_declip_enabled)
		if not _declip_enabled:
			_declip3d.clear_cloak_declip(_caster_knight, _enemy_knight)
	if not _stress_mode and _act3d != null and not _cur_fx_id.is_empty():
		var ev_now: Dictionary = _act3d.evaluate(_cur_fx_id, _cur_meta, _cur_fx_elapsed, _env_time, false)
		_apply_act3d_poses(ev_now)
	_update_camera_transform(0.0)
	_update_controls_hud()
	_update_hud(_hud_prims_last)
	_sync_web_url()
	_push_web_state(false)


func _toggle_declip() -> void:
	_set_declip_enabled(not _declip_enabled)


func _toggle_native() -> void:
	if _manager == null:
		return
	_manager.use_native = not _manager.use_native
	if _stress_mode:
		_enter_stress_mode(false)
	else:
		_play_index(_cur_idx)


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var has_mod: bool = event.ctrl_pressed or event.meta_pressed or event.alt_pressed
		match event.keycode:
			KEY_RIGHT, KEY_SPACE:
				_play_index(_cur_idx + 1)
			KEY_LEFT:
				_play_index(_cur_idx - 1)
			KEY_R:
				if _stress_mode:
					_enter_stress_mode(false)
				else:
					_play_index(_cur_idx, false)
			KEY_H:
				if not has_mod:
					_toggle_playing()
			KEY_COMMA:
				if not has_mod:
					_step_frames(-1)
			KEY_PERIOD:
				if not has_mod:
					_step_frames(1)
			KEY_S:
				if not has_mod:
					_cycle_speed()
			KEY_O:
				if not has_mod:
					_set_turntable(not _cam_turntable, true)
			KEY_G:
				if not has_mod:
					_set_cast_mode(not _cast_mode, true)
			KEY_1:
				if not has_mod:
					_apply_camera_preset("default", false)
			KEY_2:
				if not has_mod:
					_apply_camera_preset("caster", false)
			KEY_3:
				if not has_mod:
					_apply_camera_preset("enemy", false)
			KEY_4:
				if not has_mod:
					_apply_camera_preset("low", false)
			KEY_5:
				if not has_mod:
					_apply_camera_preset("top", false)
			KEY_0, KEY_HOME:
				if not has_mod:
					_apply_camera_preset("default", false)
			KEY_U:
				if not has_mod and not _web_embed and not _web_mobile_ui and _hud_layer != null:
					_hud_user_hidden = not _hud_user_hidden
					_hud_layer.visible = not _hud_user_hidden
			KEY_TAB:
				_cycle_category()
			KEY_A:
				if _stress_mode:
					_play_index(_cur_idx)
				else:
					_enter_stress_mode()
			KEY_C:
				_act_cam_enabled = not _act_cam_enabled
				_update_controls_hud()
				_update_hud(0)
				_sync_web_url()
				_push_web_state(false)
			KEY_P:
				_phys_enabled = not _phys_enabled
				if _phys3d != null:
					_phys3d.set_enabled(_phys_enabled)
				if not _phys_enabled:
					_reset_phys_cam_offsets()
					_sync_manager_colliders({}, {})
				_update_controls_hud()
				_update_hud(0)
				_sync_web_url()
				_push_web_state(false)
			KEY_I:
				if not has_mod:
					_toggle_intel()
			KEY_K:
				if not has_mod:
					_toggle_declip()
			KEY_L:
				_copy_share_link()
			KEY_N:
				_toggle_native()
			KEY_ESCAPE:
				if not OS.has_feature("web"):
					get_tree().quit(0)
	elif event is InputEventMagnifyGesture:
		var factor := clampf(float(event.factor), 0.72, 1.38)
		_cam_dist_goal = clampf(_cam_dist_goal / factor, 1.8, 62.0)
	elif event is InputEventPanGesture:
		var d: Vector2 = event.delta
		if event.ctrl_pressed or event.meta_pressed:
			_cam_dist_goal = clampf(_cam_dist_goal * exp(d.y * 0.14), 1.8, 62.0)
		elif event.shift_pressed:
			_pan_camera_screen(d * 18.0)
		else:
			_cam_yaw_goal -= d.x * 0.085
			_cam_pitch_goal = clampf(_cam_pitch_goal + d.y * 0.070, 0.04, 1.42)
			_cam_preset = "custom"
	elif event is InputEventScreenTouch:
		var tid: int = event.index
		if event.pressed:
			_dragging = false
			_panning = false
			_cam_yaw_vel = 0.0
			_cam_pitch_vel = 0.0
			_touch_points[tid] = event.position
			if _touch_points.size() == 1:
				_touch_down_pos = event.position
				_touch_down_ms = Time.get_ticks_msec()
				_touch_moved = false
				_touch_prev_pinch = 0.0
			elif _touch_points.size() >= 2:
				_touch_moved = true
				var pts := _touch_points.values()
				var p0: Vector2 = pts[0]
				var p1: Vector2 = pts[1]
				_touch_prev_pinch = p0.distance_to(p1)
				_touch_prev_mid = (p0 + p1) * 0.5
		else:
			var was_single := _touch_points.size() == 1 and _touch_points.has(tid)
			var end_pos: Vector2 = event.position
			_touch_points.erase(tid)
			if was_single and not _touch_moved:
				var now_ms := Time.get_ticks_msec()
				if now_ms - _touch_down_ms <= 300 and end_pos.distance_to(_touch_down_pos) < 22.0:
					if _cast_mode and not _stress_mode:
						var hit_f := _raycast_arena_floor(end_pos)
						if bool(hit_f.get("hit", false)):
							_cast_effect_at_floor(hit_f["pos"])
					elif now_ms - _last_tap_ms <= 340 and end_pos.distance_to(_last_tap_pos) < 52.0:
						_last_tap_ms = 0
						var hit_k := _raycast_knights(end_pos)
						if not hit_k.is_empty():
							_apply_camera_preset(hit_k, false)
						elif _stress_mode:
							_enter_stress_mode(false)
						else:
							_play_index(_cur_idx, false)
					else:
						_last_tap_ms = now_ms
						_last_tap_pos = end_pos
			if _touch_points.size() < 2:
				_touch_prev_pinch = 0.0
			else:
				var pts_rem := _touch_points.values()
				var r0: Vector2 = pts_rem[0]
				var r1: Vector2 = pts_rem[1]
				_touch_prev_pinch = r0.distance_to(r1)
				_touch_prev_mid = (r0 + r1) * 0.5
	elif event is InputEventScreenDrag:
		var did: int = event.index
		_touch_points[did] = event.position
		if _touch_points.size() == 1:
			if event.position.distance_to(_touch_down_pos) > 12.0:
				_touch_moved = true
			var dyaw: float = -event.relative.x * 0.0082
			var dpitch: float = event.relative.y * 0.0068
			_cam_yaw_goal += dyaw
			_cam_pitch_goal = clampf(_cam_pitch_goal + dpitch, 0.04, 1.42)
			_cam_yaw_vel = clampf(dyaw * 24.0, -4.5, 4.5)
			_cam_pitch_vel = clampf(dpitch * 18.0, -2.6, 2.6)
			_cam_preset = "custom"
		elif _touch_points.size() >= 2:
			_touch_moved = true
			var pts_d := _touch_points.values()
			var d0: Vector2 = pts_d[0]
			var d1: Vector2 = pts_d[1]
			var cur_dist := d0.distance_to(d1)
			var cur_mid := (d0 + d1) * 0.5
			if _touch_prev_pinch > 12.0 and cur_dist > 12.0:
				var ratio := clampf(_touch_prev_pinch / cur_dist, 0.72, 1.38)
				_cam_dist_goal = clampf(_cam_dist_goal * ratio, 1.8, 62.0)
				_pan_camera_screen(cur_mid - _touch_prev_mid)
			_touch_prev_pinch = cur_dist
			_touch_prev_mid = cur_mid
	elif event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION or not _touch_points.is_empty():
			return
		_last_hover_pos = event.position
		_has_hover = true
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_down_pos = event.position
				_mouse_down_ms = Time.get_ticks_msec()
				_mouse_moved = false
				_cam_yaw_vel = 0.0
				_cam_pitch_vel = 0.0
				if event.shift_pressed:
					_panning = true
					_dragging = false
				else:
					_dragging = true
					_panning = false
			else:
				var was_drag := _dragging
				_dragging = false
				_panning = false
				if was_drag and not _mouse_moved:
					var now_ms := Time.get_ticks_msec()
					var ev_pos: Vector2 = event.position
					var dist_px: float = ev_pos.distance_to(_mouse_down_pos)
					if now_ms - _mouse_down_ms <= 320 and dist_px < 10.0:
						if (event.alt_pressed or _cast_mode) and not _stress_mode:
							var hit_floor := _raycast_arena_floor(event.position)
							if bool(hit_floor.get("hit", false)):
								_cast_effect_at_floor(hit_floor["pos"])
						elif now_ms - _last_click_ms <= 340 and event.position.distance_to(_last_click_pos) < 18.0:
							_last_click_ms = 0
							var hit_knight := _raycast_knights(event.position)
							if not hit_knight.is_empty():
								_apply_camera_preset(hit_knight, false)
							elif _stress_mode:
								_enter_stress_mode(false)
							else:
								_play_index(_cur_idx, false)
						else:
							_last_click_ms = now_ms
							_last_click_pos = event.position
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
			if event.pressed:
				_cam_yaw_vel = 0.0
				_cam_pitch_vel = 0.0
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			var wf := clampf(event.factor if event.factor > 0.0 else 1.0, 0.25, 3.0)
			_cam_dist_goal = clampf(_cam_dist_goal * pow(0.88, wf), 1.8, 62.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			var wf := clampf(event.factor if event.factor > 0.0 else 1.0, 0.25, 3.0)
			_cam_dist_goal = clampf(_cam_dist_goal * pow(1.13, wf), 1.8, 62.0)
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION or not _touch_points.is_empty():
			return
		_last_hover_pos = event.position
		_has_hover = true
		if _dragging:
			if event.position.distance_to(_mouse_down_pos) > 5.0:
				_mouse_moved = true
			var dyaw: float = -event.relative.x * 0.0068
			var dpitch: float = event.relative.y * 0.0058
			_cam_yaw_goal += dyaw
			_cam_pitch_goal = clampf(_cam_pitch_goal + dpitch, 0.04, 1.42)
			_cam_yaw_vel = clampf(dyaw * 26.0, -5.0, 5.0)
			_cam_pitch_vel = clampf(dpitch * 20.0, -2.8, 2.8)
			_cam_preset = "custom"
		elif _panning:
			if event.position.distance_to(_mouse_down_pos) > 5.0:
				_mouse_moved = true
			_pan_camera_screen(event.relative)


func _update_brazier_lights(dt: float, force: bool = false) -> void:
	_env_time += dt
	if not force and OS.has_feature("web") and dt > 0.0:
		_brazier_accum += dt
		if _brazier_accum < 0.016:
			return
		_brazier_accum = 0.0
	for entry in _brazier_lights:
		var l: OmniLight3D = entry["light"]
		if not is_instance_valid(l):
			continue
		var ph: float = float(entry["phase"])
		var base_e: float = float(entry["base_energy"])
		var flicker := 1.0 + 0.14 * sin(_env_time * 5.9 + ph) + 0.08 * sin(_env_time * 13.7 + ph * 2.3) + 0.05 * cos(_env_time * 22.1 + ph * 0.7)
		l.light_energy = base_e * flicker
		if entry.has("base_pos"):
			var bp: Vector3 = entry["base_pos"]
			l.position = bp + Vector3(
				sin(_env_time * 7.3 + ph) * 0.045,
				cos(_env_time * 9.8 + ph * 1.4) * 0.035,
				cos(_env_time * 6.5 + ph * 0.9) * 0.045
			)


func _category_ember_color(cat: String) -> Color:
	match cat:
		"shadow":
			return Color(1.0, 0.16, 0.22)
		"ice", "water":
			return Color(0.38, 0.82, 1.0)
		"lightning":
			return Color(1.0, 0.86, 0.32)
		"arcane", "scifi":
			return Color(0.45, 0.68, 1.0)
		"poison", "nature":
			return Color(0.46, 0.92, 0.34)
		"fire", "explosions", "earth":
			return Color(1.0, 0.44, 0.12)
		"melee", "impacts":
			return Color(0.62, 0.84, 1.0)
		_:
			return Color(1.0, 0.78, 0.32)


func _apply_knight_shader_hooks(
	wrapper: Node3D,
	knight: Node3D,
	base_wind: float,
	gust_amp: float,
	ember_glow: float,
	ember_col: Color,
	torso_pitch: float,
	weapon_swing: float
) -> void:
	var targets: Array[Node3D] = []
	if is_instance_valid(knight):
		targets.append(knight)
	if is_instance_valid(wrapper):
		targets.append(wrapper)

	for node in targets:
		if node.has_meta("cloak_mat"):
			var cm = node.get_meta("cloak_mat")
			if cm is ShaderMaterial:
				cm.set_shader_parameter("wind_gust", gust_amp)
				cm.set_shader_parameter("u_wind_amp", base_wind + gust_amp * 1.45)
				cm.set_shader_parameter("u_gust", gust_amp)
		if node.has_meta("weapon_mat"):
			var wm = node.get_meta("weapon_mat")
			if wm is ShaderMaterial:
				wm.set_shader_parameter("ember_glow", ember_glow)
				wm.set_shader_parameter("ember_color", ember_col)
				wm.set_shader_parameter("u_ember_glow", ember_glow)
				wm.set_shader_parameter("u_emission_energy", ember_glow)
			elif wm is StandardMaterial3D:
				wm.emission_enabled = ember_glow > 0.02
				wm.emission = ember_col
				wm.emission_energy_multiplier = ember_glow
		if node.has_meta("torso_pivot"):
			var tp = node.get_meta("torso_pivot")
			if is_instance_valid(tp) and tp is Node3D:
				tp.rotation.z = -torso_pitch
		if node.has_meta("weapon_pivot"):
			var wp = node.get_meta("weapon_pivot")
			if is_instance_valid(wp) and wp is Node3D:
				wp.rotation.z = weapon_swing


func _update_knight_life(t_fx: float) -> void:
	# Subtle idle breathing bob + combat-synced lunge, enemy recoil, cape shockwave gust & weapon ember glow
	var caster_breath := sin(_env_time * 2.15) * 0.011
	var enemy_breath := sin(_env_time * 1.80 + 1.55) * 0.010

	var lunge_x := 0.0
	var caster_pitch := sin(_env_time * 2.15 - 0.35) * 0.012
	var caster_yaw := 0.0
	var caster_lift := 0.0
	var caster_wswing := 0.0

	var recoil_x := 0.0
	var enemy_pitch := sin(_env_time * 1.80 + 1.1) * 0.010
	var enemy_yaw := PI
	var enemy_wswing := 0.0

	var shock_gust := 0.0
	var weapon_ember := 0.0
	var ember_col := _category_ember_color(_cur_fx_cat)

	if not _stress_mode and not _cur_fx_cat.is_empty():
		var hit_t := _cur_hit_time if _cur_hit_time > 0.0 else _cur_duration * 0.34
		var dt_h := t_fx - hit_t

		# Shockwave gust peaks right at hit_time and decays smoothly
		if dt_h >= -0.05 and dt_h < 0.75:
			shock_gust = exp(-pow(maxf(0.0, dt_h) / 0.24, 2.0)) * smoothstep(-0.05, 0.02, dt_h)

		match _cur_fx_cat:
			"melee", "impacts", "fire", "lightning", "shadow", "earth", "explosions", "ice", "water", "wind", "arcane", "poison":
				# Subtle anticipation pullback just before hit_time -> crisp strike lunge -> smooth recovery
				var windup := exp(-pow((dt_h + 0.14) / 0.09, 2.0)) * 0.055
				var strike := exp(-pow((dt_h - 0.04) / 0.16, 2.0)) * 0.13
				lunge_x = strike - windup
				caster_pitch += (strike * 0.45 - windup * 0.35)
				caster_yaw = -strike * 0.55 + windup * 0.45
				caster_wswing = -strike * 1.15 + windup * 1.60
				weapon_ember = clampf(0.25 + shock_gust * 1.45 + windup * 3.5, 0.0, 1.8)

				# Enemy braces and recoils subtly backward right as impact lands
				var rec := exp(-pow((dt_h - 0.08) / 0.22, 2.0)) * smoothstep(-0.02, 0.04, dt_h)
				recoil_x = rec * 0.12
				enemy_pitch -= rec * 0.075
				enemy_yaw = PI + rec * 0.08
				enemy_wswing = rec * 0.35
			"ui", "status", "pickups":
				# Ceremonial grace channeling lift
				var chan := exp(-pow((dt_h - 0.10) / 0.38, 2.0))
				caster_lift = chan * 0.022
				caster_pitch -= chan * 0.032
				caster_wswing = chan * 0.16
				shock_gust = maxf(shock_gust, chan * 0.65)
				weapon_ember = chan * 1.15
			"weather":
				# Calm stoic stance with gentle wind ripple across cloaks
				shock_gust = 0.28 + 0.16 * sin(_env_time * 1.4)
			_:
				pass

	if is_instance_valid(_caster_root):
		_caster_root.position = _caster_base_pos + Vector3(lunge_x, caster_breath + caster_lift, 0.0)
		_caster_root.rotation = Vector3(0.0, caster_yaw, -caster_pitch)

	if is_instance_valid(_enemy_root):
		_enemy_root.position = _enemy_base_pos + Vector3(recoil_x, enemy_breath, 0.0)
		_enemy_root.rotation = Vector3(0.0, enemy_yaw, enemy_pitch)

	_apply_knight_shader_hooks(_caster_root, _caster_knight, 1.0, shock_gust, weapon_ember, ember_col, caster_pitch * 0.7, caster_wswing)
	_apply_knight_shader_hooks(_enemy_root, _enemy_knight, 1.15, shock_gust * 0.92, weapon_ember * 0.25, ember_col, -enemy_pitch * 0.7, enemy_wswing)


func _process(delta: float) -> void:
	var t_cpu0_us := Time.get_ticks_usec()
	var raw_dt := minf(delta, 0.05)
	if _is_web_cached:
		_web_poll_accum += raw_dt
		if _web_poll_accum >= 0.033:
			_web_poll_accum = 0.0
			_poll_web_cmd()
	if _capture_mode or _manager == null:
		return

	if _share_toast_timer > 0.0:
		_share_toast_timer = maxf(0.0, _share_toast_timer - raw_dt)
		if _share_toast_timer <= 0.0:
			_share_toast_text = ""
			_update_controls_hud()
	var base_dt := raw_dt * _web_speed if _web_playing else 0.0

	var fx_dt := base_dt
	_in_hit_stop = false
	if _act3d != null and not _stress_mode and _web_playing and _prev_hs_active:
		if _prev_hs_id != _hit_stop_id:
			_hit_stop_id = _prev_hs_id
			_hit_stop_wall_timer = 0.0
		if _hit_stop_wall_timer < HIT_STOP_WALL_CAP:
			_hit_stop_wall_timer += raw_dt
			fx_dt = base_dt * clampf(_prev_hs_scale, 0.04, 1.0)
			_in_hit_stop = true
	elif not _prev_hs_active:
		_hit_stop_id = -1
		_hit_stop_wall_timer = 0.0

	_shake_phase += raw_dt if _in_hit_stop else base_dt
	_cur_fx_elapsed += fx_dt
	_update_brazier_lights(base_dt)

	if _stress_mode:
		if _web_playing and not _dragging and not _panning and _touch_points.is_empty():
			_cam_yaw_goal += base_dt * 0.08
		if _web_playing:
			for slot in _stress_slots:
				if not bool(slot["loop"]):
					var h: int = int(slot["handle"])
					if h < 0 or _manager.is_fx_done(h):
						var new_seed: int = int(slot["seed"]) + 1009
						slot["seed"] = new_seed
						slot["handle"] = _manager.spawn(slot["id"], slot["pos"], float(slot["yaw"]), 1.0, 1.0, new_seed, _web_palette)
	elif not _cur_loop and _web_playing:
		_replay_timer += fx_dt
		if _replay_timer > _cur_duration + 0.55:
			_play_index(_cur_idx, false)

	var act_shake := 0.0
	if _act3d != null:
		var ev: Dictionary = _act3d.evaluate(_cur_fx_id, _cur_meta, _cur_fx_elapsed, _env_time, _stress_mode)
		_cur_act_name = str(ev.get("act_name", ""))
		_apply_act3d_poses(ev)
		_update_weapon_trails_from_ev(ev, fx_dt)
		_update_ghosts(ev.get("ghosts"))
		_update_action_camera_offsets(ev, raw_dt, false)

		var hs_raw = ev.get("hit_stop")
		if hs_raw is Dictionary:
			var hs: Dictionary = hs_raw
			_prev_hs_active = bool(hs.get("active", false))
			_prev_hs_scale = float(hs.get("time_scale", 1.0))
			_prev_hs_id = int(hs.get("hit_id", -1))
		else:
			_prev_hs_active = false
			_prev_hs_scale = 1.0
			_prev_hs_id = -1

		if _act_cam_enabled and _web_playing and not _stress_mode:
			var cam_raw = ev.get("camera")
			if cam_raw is Dictionary:
				var sa := float((cam_raw as Dictionary).get("shake_amp", 0.0))
				if not is_nan(sa) and not is_inf(sa):
					act_shake = maxf(0.0, sa)
	else:
		_cur_act_name = ""
		_prev_hs_active = false
		_update_knight_life(_cur_fx_elapsed)
		_hide_all_ghosts()
		_update_action_camera_offsets(null, raw_dt, false)

	var need_phys_step := _phys3d != null and _phys_enabled
	var need_intel_step := _intel3d != null and _intel_enabled
	var need_knight_info := (not _stress_mode) and (need_phys_step or need_intel_step)
	var caster_info: Dictionary = _caster_phys_info
	var enemy_info: Dictionary = _enemy_phys_info
	if need_knight_info:
		var knights_active := _web_knights and (not _stress_mode)
		caster_info = _build_knight_phys_info(
			_caster_root, _caster_knight, _prev_caster_pos,
			_prev_caster_blade_base, _prev_caster_blade_tip,
			fx_dt, knights_active, _has_prev_knight_pos, false, _caster_phys_info
		)
		enemy_info = _build_knight_phys_info(
			_enemy_root, _enemy_knight, _prev_enemy_pos,
			_prev_enemy_blade_base, _prev_enemy_blade_tip,
			fx_dt, knights_active, _has_prev_knight_pos, true, _enemy_phys_info
		)
		_prev_caster_pos = caster_info["pos"]
		_prev_caster_blade_base = caster_info["blade_base"]
		_prev_caster_blade_tip = caster_info["blade_tip"]
		_prev_enemy_pos = enemy_info["pos"]
		_prev_enemy_blade_base = enemy_info["blade_base"]
		_prev_enemy_blade_tip = enemy_info["blade_tip"]
		_has_prev_knight_pos = true

	var phys_ms := 0.0
	if need_phys_step:
		var t_phys0_us := Time.get_ticks_usec()
		var phys_res: Dictionary = _phys3d.step(fx_dt, _cur_fx_elapsed, caster_info, enemy_info, _stress_mode)
		_apply_phys_outputs(phys_res)
		phys_ms = float(Time.get_ticks_usec() - t_phys0_us) / 1000.0

	var intel_ms := 0.0
	if need_intel_step:
		var t_intel0_us := Time.get_ticks_usec()
		var intel_res: Dictionary = _intel3d.step(fx_dt, _cur_fx_elapsed, caster_info, enemy_info, _stress_mode)
		if not intel_res.is_empty():
			_intel_last_stats = intel_res
			_intel_profile_id = int(intel_res.get("profile_id", _intel_profile_id))
		intel_ms = float(Time.get_ticks_usec() - t_intel0_us) / 1000.0

	_sync_manager_colliders(caster_info, enemy_info)
	_sync_manager_intel(caster_info, enemy_info, _cur_fx_elapsed)

	_step_camera_motion(raw_dt)
	_update_cast_reticle(raw_dt)

	var t0_us := Time.get_ticks_usec()
	var total_prims: int = _manager.step(fx_dt, _cam.global_position)
	var sim_ms := float(Time.get_ticks_usec() - t0_us) / 1000.0

	var fx_shake: float = float(_manager.get_last_shake()) if (_web_playing and not _stress_mode) else 0.0
	var combined_shake := minf(1.8, maxf(fx_shake, act_shake) + 0.45 * minf(fx_shake, act_shake))
	_update_camera_transform(combined_shake)

	var cpu_ms := float(Time.get_ticks_usec() - t_cpu0_us) / 1000.0
	var inst_fps := 1.0 / maxf(0.0001, delta)
	_fps_smooth = lerpf(_fps_smooth, inst_fps, 0.12)
	_frame_ms_smooth = lerpf(_frame_ms_smooth, delta * 1000.0, 0.12)
	_sim_ms_smooth = lerpf(_sim_ms_smooth, sim_ms, 0.15)
	_phys_ms_smooth = lerpf(_phys_ms_smooth, phys_ms, 0.15)
	_intel_ms_smooth = lerpf(_intel_ms_smooth, intel_ms, 0.15)
	_cpu_ms_smooth = lerpf(_cpu_ms_smooth, cpu_ms, 0.15)
	_hud_prims_last = total_prims

	_hud_timer += raw_dt
	if _hud_timer >= 0.066:
		_hud_timer = 0.0
		_update_hud(total_prims)
	if _is_web_cached:
		var push_interval := 0.066 if (_web_embed and _web_playing) else (0.16 if _web_playing else 0.50)
		_web_state_push_timer += raw_dt
		if _web_state_push_timer >= push_interval:
			_web_state_push_timer = 0.0
			_push_web_state(false)


func _update_hud(total_prims: int) -> void:
	if _hud_title == null or _manager == null:
		return
	if _hud_layer != null and not _hud_layer.visible:
		return
	var backend := "C++17 Native" if _manager.is_using_native() else "GDScript Fallback"
	if _stress_mode:
		if OS.has_feature("web"):
			_hud_title.text = "ELDEN RING BOSS ARENA — WEB STRESS (%d FX)" % _stress_slots.size()
		else:
			_hud_title.text = "ELDEN RING BOSS ARENA — ALL-%d STRESS MODE" % _ids.size()
		_hud_meta.text = "Active Effects: %d   |   Backend: %s" % [_manager.active_count(), backend]
	elif not _ids.is_empty():
		var id := _cur_fx_id if not _cur_fx_id.is_empty() else _ids[_cur_idx]
		var pal_name := _cur_pal_name if not _cur_pal_name.is_empty() else str(_cur_meta.get("theme", "custom"))
		var cat := _cur_fx_cat if not _cur_fx_cat.is_empty() else id.get_slice("/", 0)
		var loop_str := "LOOP" if _cur_loop else "ONE-SHOT"
		_hud_title.text = "[%d/%d]  %s" % [_cur_idx + 1, _ids.size(), id]
		var meta_text := "Category: %s   |   Theme: %s   |   %.2fs %s   |   Backend: %s" % [cat, pal_name, _cur_duration, loop_str, backend]
		if not _cur_act_name.is_empty():
			meta_text += "   |   Act: %s" % _cur_act_name
		_hud_meta.text = meta_text
	var stats_text := "Primitives: %d   |   FPS: %.0f   |   Frame: %.2f ms   |   Sim: %.3f ms" % [total_prims, _fps_smooth, _frame_ms_smooth, _sim_ms_smooth]
	if _phys3d != null:
		if _phys_enabled:
			var pst: Dictionary = _phys_last_stats if not _phys_last_stats.is_empty() else _phys3d.get_stats()
			var fkind := str(pst.get("field_kind", "none"))
			var adeb := int(pst.get("active_debris", 0))
			var aspk := int(pst.get("active_sparks", 0))
			var contacts := int(pst.get("contacts_total", 0))
			stats_text += "   |   Phys: %s (%dd/%ds/%dc)" % [fkind, adeb, aspk, contacts]
		else:
			stats_text += "   |   Phys: OFF"
	if _intel3d != null:
		if _intel_enabled:
			var ist: Dictionary = _intel_last_stats if not _intel_last_stats.is_empty() else _intel3d.get_stats()
			var pname := str(ist.get("profile_name", "SWARM"))
			var a_agents := int(ist.get("active_agents", 0))
			var i_hits := int(ist.get("intercept_hits", 0))
			var i_evas := int(ist.get("evasions_total", 0))
			stats_text += "   |   AI: %s (%da/%dh/%de)" % [pname, a_agents, i_hits, i_evas]
		else:
			stats_text += "   |   AI: OFF"
	_hud_stats.text = stats_text
	if _hud_scrubber != null and _hud_time_lbl != null:
		_hud_scrubber.visible = not _stress_mode
		_hud_time_lbl.visible = not _stress_mode
		if not _stress_mode:
			var t_disp := fposmod(_cur_fx_elapsed, _cur_duration) if (_cur_loop and _cur_duration > 0.0) else clampf(_cur_fx_elapsed, 0.0, _cur_duration)
			var prog := clampf(t_disp / maxf(0.001, _cur_duration), 0.0, 1.0)
			_hud_scrub_syncing = true
			_hud_scrubber.value = prog
			_hud_scrub_syncing = false
			var state_mark := "" if _web_playing else " [HOLD]"
			_hud_time_lbl.text = "%.2f / %.2fs%s" % [t_disp, _cur_duration, state_mark]


func _resolve_capture_phase_time(phase: String, dur: float, hit_t: float) -> float:
	var p := phase.strip_edges().to_lower()
	match p:
		"windup":
			return maxf(0.01, hit_t - 0.11) if hit_t > 0.0 else dur * 0.16
		"peak":
			return hit_t if hit_t > 0.0 else dur * 0.42
		"follow":
			return minf(dur * 0.92, hit_t + 0.16) if hit_t > 0.0 else dur * 0.68
		_:
			if p.is_valid_float():
				return clampf(float(p), 0.0, 1.0) * dur
			return hit_t if hit_t > 0.0 else dur * 0.42


func _presample_capture_physics(id: String, meta: Dictionary, fx_seed: int, pos: Vector3, t_target: float) -> Dictionary:
	_prev_caster_blade_base = Vector3.ZERO
	_prev_caster_blade_tip = Vector3.ZERO
	_prev_enemy_blade_base = Vector3.ZERO
	_prev_enemy_blade_tip = Vector3.ZERO
	if _phys3d == null or not _phys_enabled:
		_reset_phys_cam_offsets()
		return {}
	var cb_state := {
		"has_prev": false,
		"prev_t": 0.0,
		"prev_c": _caster_base_pos,
		"prev_e": _enemy_base_pos,
		"prev_c_bbase": Vector3.ZERO,
		"prev_c_btip": Vector3.ZERO,
		"prev_e_bbase": Vector3.ZERO,
		"prev_e_btip": Vector3.ZERO,
	}
	var pose_cb := func(t_s: float) -> Dictionary:
		if _act3d != null:
			var ev_s: Dictionary = _act3d.evaluate(id, meta, t_s, _env_time, false)
			_apply_act3d_poses(ev_s)
		else:
			_update_knight_life(t_s)
		var dt_s := maxf(0.001, t_s - float(cb_state["prev_t"])) if bool(cb_state["has_prev"]) else 0.0
		var c_info := _build_knight_phys_info(
			_caster_root, _caster_knight, cb_state["prev_c"],
			cb_state["prev_c_bbase"], cb_state["prev_c_btip"],
			dt_s, _web_knights, bool(cb_state["has_prev"]), false
		)
		var e_info := _build_knight_phys_info(
			_enemy_root, _enemy_knight, cb_state["prev_e"],
			cb_state["prev_e_bbase"], cb_state["prev_e_btip"],
			dt_s, _web_knights, bool(cb_state["has_prev"]), true
		)
		cb_state["prev_c"] = c_info["pos"]
		cb_state["prev_e"] = e_info["pos"]
		cb_state["prev_c_bbase"] = c_info["blade_base"]
		cb_state["prev_c_btip"] = c_info["blade_tip"]
		cb_state["prev_e_bbase"] = e_info["blade_base"]
		cb_state["prev_e_btip"] = e_info["blade_tip"]
		cb_state["prev_t"] = t_s
		cb_state["has_prev"] = true
		return {"caster": c_info, "enemy": e_info}
	var res = _phys3d.presample_to(id, meta, fx_seed, pos, t_target, pose_cb)
	return res if res is Dictionary else {}


func _presample_capture_intel(id: String, meta: Dictionary, fx_seed: int, pos: Vector3, t_target: float) -> Dictionary:
	if _intel3d == null or not _intel_enabled:
		return {}
	var cb_state := {
		"has_prev": false,
		"prev_t": 0.0,
		"prev_c": _caster_base_pos,
		"prev_e": _enemy_base_pos,
		"prev_c_bbase": Vector3.ZERO,
		"prev_c_btip": Vector3.ZERO,
		"prev_e_bbase": Vector3.ZERO,
		"prev_e_btip": Vector3.ZERO,
	}
	var pose_cb := func(t_s: float) -> Dictionary:
		if _act3d != null:
			var ev_s: Dictionary = _act3d.evaluate(id, meta, t_s, _env_time, false)
			_apply_act3d_poses(ev_s)
		else:
			_update_knight_life(t_s)
		var dt_s := maxf(0.001, t_s - float(cb_state["prev_t"])) if bool(cb_state["has_prev"]) else 0.0
		var c_info := _build_knight_phys_info(
			_caster_root, _caster_knight, cb_state["prev_c"],
			cb_state["prev_c_bbase"], cb_state["prev_c_btip"],
			dt_s, _web_knights, bool(cb_state["has_prev"]), false
		)
		var e_info := _build_knight_phys_info(
			_enemy_root, _enemy_knight, cb_state["prev_e"],
			cb_state["prev_e_bbase"], cb_state["prev_e_btip"],
			dt_s, _web_knights, bool(cb_state["has_prev"]), true
		)
		cb_state["prev_c"] = c_info["pos"]
		cb_state["prev_e"] = e_info["pos"]
		cb_state["prev_c_bbase"] = c_info["blade_base"]
		cb_state["prev_c_btip"] = c_info["blade_tip"]
		cb_state["prev_e_bbase"] = e_info["blade_base"]
		cb_state["prev_e_btip"] = e_info["blade_tip"]
		cb_state["prev_t"] = t_s
		cb_state["has_prev"] = true
		return {"caster": c_info, "enemy": e_info}
	var res = _intel3d.presample_to(id, meta, fx_seed, pos, t_target, pose_cb)
	return res if res is Dictionary else {}


func _presample_capture_pose_and_trails(id: String, meta: Dictionary, t_target: float) -> Dictionary:
	_clear_weapon_trails()
	if _act3d == null:
		_cur_act_name = ""
		_update_knight_life(t_target)
		_hide_all_ghosts()
		return {}

	var n_steps := 10
	var t_start := maxf(0.0, t_target - 0.14)
	var span := maxf(0.0, t_target - t_start)
	var step_dt := span / float(n_steps - 1) if n_steps > 1 else 0.0
	var last_ev: Dictionary = {}
	for si in n_steps:
		var frac := float(si) / float(n_steps - 1)
		var ts := t_start + span * frac
		last_ev = _act3d.evaluate(id, meta, ts, _env_time, false)
		_apply_act3d_poses(last_ev)
		var dt_s := step_dt if si > 0 else 0.0
		_update_weapon_trails_from_ev(last_ev, dt_s)

	_cur_act_name = str(last_ev.get("act_name", ""))
	_update_ghosts(last_ev.get("ghosts"))
	return last_ev


func _compute_preview_timestamps(dur: float, hit_t: float) -> PackedFloat32Array:
	var ts := PackedFloat32Array()
	ts.resize(7)
	var t_max := maxf(0.08, dur * 0.96)
	var min_gap := minf(0.02, t_max / 8.0)

	if hit_t > 0.0 and hit_t < dur * 0.85:
		ts[0] = maxf(0.02, hit_t - 0.18)
		ts[1] = maxf(0.04, hit_t - 0.07)
		ts[2] = hit_t
		ts[3] = minf(dur * 0.92, hit_t + 0.12)
		ts[4] = minf(dur * 0.94, hit_t + 0.28)
		ts[5] = minf(dur * 0.96, hit_t + 0.48)
		ts[6] = minf(t_max, maxf(hit_t + 0.72, dur * 0.86))

		if ts[1] > ts[2] - min_gap:
			ts[1] = maxf(min_gap, ts[2] - min_gap)
		if ts[0] > ts[1] - min_gap:
			ts[0] = maxf(0.005, ts[1] - min_gap)

		for k in range(1, 7):
			if ts[k] < ts[k - 1] + min_gap:
				ts[k] = ts[k - 1] + min_gap

		if ts[6] > t_max:
			ts[6] = t_max
			for k in range(5, -1, -1):
				if ts[k] > ts[k + 1] - min_gap:
					ts[k] = maxf(0.005, ts[k + 1] - min_gap)
	else:
		var fracs: Array[float] = [0.08, 0.21, 0.34, 0.48, 0.62, 0.76, 0.90]
		for k in 7:
			ts[k] = clampf(dur * fracs[k], 0.005, t_max)
		for k in range(1, 7):
			if ts[k] < ts[k - 1] + min_gap:
				ts[k] = minf(t_max, ts[k - 1] + min_gap)

	return ts


func _run_capture_previews() -> void:
	var targets: Array[String] = []
	if not _capture_fx.is_empty():
		for id in _capture_fx:
			if _ids.has(id):
				targets.append(id)
			else:
				printerr("CAPTURE_WARN unknown effect id: %s" % id)
	else:
		var r_start := clampi(_capture_range_start, 0, _ids.size())
		var r_end := _ids.size() if _capture_range_end < 0 else clampi(_capture_range_end, r_start, _ids.size())
		targets = _ids.slice(r_start, r_end)

	# One warmup frame so viewport/sky radiance is ready before frame 0 of effect 0.
	await get_tree().process_frame

	for id in targets:
		var idx := _ids.find(id)
		if idx >= 0:
			_cur_idx = idx
		var meta: Dictionary = _lib.meta_of(id)
		var dur := maxf(0.1, float(meta.get("duration", 1.0)))
		var hit_t := float(meta.get("hit_time", -1.0))
		var pos := _effect_spawn_pos(id)
		var fx_seed := 101 + maxi(0, idx)

		_stress_mode = false
		_manager.clear_all()
		_reset_action_state(true)
		_env_time = 0.0
		_update_brazier_lights(0.0)

		_cur_fx_id = id
		_cur_fx_cat = id.get_slice("/", 0)
		_cur_meta = meta
		_cur_duration = dur
		_cur_hit_time = hit_t
		_cur_fx_elapsed = 0.0

		if _phys3d != null:
			_phys3d.reset_for_effect(id, meta, fx_seed, pos, false)
			_phys_last_stats = _phys3d.get_stats()
		if _intel3d != null:
			_intel3d.reset_for_effect(id, meta, fx_seed, pos, false)
			_intel_last_stats = _intel3d.get_stats()
			_intel_profile_id = int(_intel_last_stats.get("profile_id", 0))

		_frame_for_effect(id)
		var h: int = _manager.spawn(id, pos, 0.0, 1.0, 1.0, fx_seed)
		var ts := _compute_preview_timestamps(dur, hit_t)
		var stem := id.replace("/", "__")
		var t_prev := 0.0
		var saved_count := 0

		for k in 7:
			var t_cur: float = ts[k]
			var span := maxf(0.0, t_cur - t_prev)
			var n_sub := maxi(1, int(ceil(span / (1.0 / 60.0))))
			var dt_step := span / float(n_sub)
			var last_ev: Dictionary = {}
			var last_phys_res: Dictionary = {}
			var last_intel_res: Dictionary = {}
			var last_c_info: Dictionary = {}
			var last_e_info: Dictionary = {}

			for si in n_sub:
				var t_s := t_prev + dt_step * float(si + 1)
				_update_brazier_lights(dt_step)
				if _act3d != null:
					last_ev = _act3d.evaluate(id, meta, t_s, _env_time, false)
					_cur_act_name = str(last_ev.get("act_name", ""))
					_apply_act3d_poses(last_ev)
					_update_weapon_trails_from_ev(last_ev, dt_step)
					_update_action_camera_offsets(last_ev, dt_step, false)
				else:
					_cur_act_name = ""
					_update_knight_life(t_s)
					_update_action_camera_offsets(null, dt_step, false)

				var c_info := _build_knight_phys_info(
					_caster_root, _caster_knight, _prev_caster_pos,
					_prev_caster_blade_base, _prev_caster_blade_tip,
					dt_step, _web_knights, _has_prev_knight_pos, false
				)
				var e_info := _build_knight_phys_info(
					_enemy_root, _enemy_knight, _prev_enemy_pos,
					_prev_enemy_blade_base, _prev_enemy_blade_tip,
					dt_step, _web_knights, _has_prev_knight_pos, true
				)
				_prev_caster_pos = c_info["pos"]
				_prev_caster_blade_base = c_info["blade_base"]
				_prev_caster_blade_tip = c_info["blade_tip"]
				_prev_enemy_pos = e_info["pos"]
				_prev_enemy_blade_base = e_info["blade_base"]
				_prev_enemy_blade_tip = e_info["blade_tip"]
				_has_prev_knight_pos = true
				last_c_info = c_info
				last_e_info = e_info

				if _phys3d != null and _phys_enabled:
					last_phys_res = _phys3d.step(dt_step, t_s, c_info, e_info, false)
				if _intel3d != null and _intel_enabled:
					last_intel_res = _intel3d.step(dt_step, t_s, c_info, e_info, false)

			if _act3d != null:
				_update_ghosts(last_ev.get("ghosts"))
			else:
				_hide_all_ghosts()
			_cur_fx_elapsed = t_cur
			_apply_phys_outputs(last_phys_res)
			if not last_intel_res.is_empty():
				_intel_last_stats = last_intel_res
				_intel_profile_id = int(last_intel_res.get("profile_id", _intel_profile_id))
			_update_camera_transform(0.0)
			_sync_manager_colliders(last_c_info, last_e_info)
			_sync_manager_intel(last_c_info, last_e_info, t_cur)
			_manager.set_fx_time(h, t_cur, true)
			_manager.step(0.0001, _cam.global_position)
			t_prev = t_cur

			await get_tree().process_frame
			await RenderingServer.frame_post_draw

			var img := get_viewport().get_texture().get_image()
			var out_path := _capture_dir.path_join("%s_%d.png" % [stem, k])
			var err := img.save_png(out_path)
			if err != OK:
				printerr("CAPTURE_FAIL %s err=%d" % [out_path, err])
			else:
				saved_count += 1

		print("PREVIEW_OK %s frames=%d" % [id, saved_count])


func _run_capture_sequence() -> void:
	if _manager == null or _lib == null:
		printerr("CAPTURE_ERROR missing manager or library")
		get_tree().quit(1)
		return

	if _capture_dir.is_empty():
		printerr("CAPTURE_ERROR missing capture_dir")
		get_tree().quit(1)
		return

	DirAccess.make_dir_recursive_absolute(_capture_dir)

	if _capture_previews:
		await _run_capture_previews()
		_manager.clear_all()
		get_tree().quit(0)
		return

	var targets: Array[String] = []
	for id in _capture_fx:
		if _ids.has(id):
			targets.append(id)
		else:
			printerr("CAPTURE_WARN unknown effect id: %s" % id)

	for id in targets:
		var idx := _ids.find(id)
		if idx >= 0:
			_cur_idx = idx
		var meta: Dictionary = _lib.meta_of(id)
		var dur := maxf(0.1, float(meta.get("duration", 1.0)))
		var hit_t := float(meta.get("hit_time", -1.0))
		var pos := _effect_spawn_pos(id)

		var phase_entries: Array[Dictionary] = []
		if _capture_phases.is_empty():
			var t_peak := hit_t if hit_t > 0.0 else dur * 0.42
			phase_entries.append({"suffix": "", "time": t_peak})
		else:
			for ph in _capture_phases:
				var clean_ph := ph.strip_edges()
				if clean_ph.is_empty():
					continue
				phase_entries.append({
					"suffix": "_" + clean_ph,
					"time": _resolve_capture_phase_time(clean_ph, dur, hit_t),
				})

		for entry in phase_entries:
			var t_target: float = float(entry["time"])
			var suffix: String = str(entry["suffix"])

			_stress_mode = false
			_manager.clear_all()
			_reset_action_state(true)

			_cur_fx_id = id
			_cur_fx_cat = id.get_slice("/", 0)
			_cur_meta = meta
			_cur_duration = dur
			_cur_hit_time = hit_t
			_cur_fx_elapsed = t_target

			var fx_seed := 101 + maxi(0, idx)
			var phys_res := _presample_capture_physics(id, meta, fx_seed, pos, t_target)
			var intel_res := _presample_capture_intel(id, meta, fx_seed, pos, t_target)
			if not intel_res.is_empty():
				_intel_last_stats = intel_res
				_intel_profile_id = int(intel_res.get("profile_id", _intel_profile_id))
			var last_ev := _presample_capture_pose_and_trails(id, meta, t_target)
			_apply_phys_outputs(phys_res)
			_frame_for_effect(id)
			_update_action_camera_offsets(last_ev, 0.0, true)
			_update_camera_transform(0.0)

			var cap_c_info := _build_knight_phys_info(
				_caster_root, _caster_knight, _caster_base_pos,
				_prev_caster_blade_base, _prev_caster_blade_tip,
				0.0, _web_knights, false, false
			)
			var cap_e_info := _build_knight_phys_info(
				_enemy_root, _enemy_knight, _enemy_base_pos,
				_prev_enemy_blade_base, _prev_enemy_blade_tip,
				0.0, _web_knights, false, true
			)
			_sync_manager_colliders(cap_c_info, cap_e_info)
			_sync_manager_intel(cap_c_info, cap_e_info, t_target)

			var h: int = _manager.spawn(id, pos, 0.0, 1.0, 1.0, fx_seed)
			_manager.set_fx_time(h, t_target, true)
			var t0_us := Time.get_ticks_usec()
			var total_prims: int = _manager.step(0.0001, _cam.global_position)
			_sim_ms_smooth = float(Time.get_ticks_usec() - t0_us) / 1000.0
			_update_hud(total_prims)

			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw

			var img := get_viewport().get_texture().get_image()
			var out_path := _capture_dir.path_join(id.replace("/", "_") + suffix + ".png")
			var err := img.save_png(out_path)
			if err != OK:
				printerr("CAPTURE_FAIL %s err=%d" % [out_path, err])
			else:
				print("CAPTURE_OK %s prims=%d t=%.3f" % [out_path, total_prims, t_target])

	if _capture_stress:
		_enter_stress_mode()
		if _act3d != null:
			var sev: Dictionary = _act3d.evaluate("", {}, 0.0, _env_time, true)
			_apply_act3d_poses(sev)
		else:
			_update_knight_life(0.0)
		var sc_info := _build_knight_phys_info(
			_caster_root, _caster_knight, _caster_base_pos,
			Vector3.ZERO, Vector3.ZERO,
			0.0, false, false, false
		)
		var se_info := _build_knight_phys_info(
			_enemy_root, _enemy_knight, _enemy_base_pos,
			Vector3.ZERO, Vector3.ZERO,
			0.0, false, false, true
		)
		if _phys3d != null and _phys_enabled:
			var s_res: Dictionary = {}
			for st_i in 12:
				s_res = _phys3d.step(1.0 / 30.0, float(st_i + 1) / 30.0, sc_info, se_info, true)
			_apply_phys_outputs(s_res)
		if _intel3d != null and _intel_enabled:
			var is_res: Dictionary = {}
			for st_i in 12:
				is_res = _intel3d.step(1.0 / 30.0, float(st_i + 1) / 30.0, sc_info, se_info, true)
			if not is_res.is_empty():
				_intel_last_stats = is_res
				_intel_profile_id = int(is_res.get("profile_id", _intel_profile_id))
		_sync_manager_colliders({}, {})
		_sync_manager_intel({}, {}, 0.0)
		var t0_us := Time.get_ticks_usec()
		var total_prims: int = _manager.step(0.0001, _cam.global_position)
		_sim_ms_smooth = float(Time.get_ticks_usec() - t0_us) / 1000.0
		_update_hud(total_prims)

		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw

		var img := get_viewport().get_texture().get_image()
		var out_path := _capture_dir.path_join("stress_244.png")
		var err := img.save_png(out_path)
		if err != OK:
			printerr("CAPTURE_FAIL %s err=%d" % [out_path, err])
		else:
			print("CAPTURE_OK %s prims=%d active=%d" % [out_path, total_prims, _manager.active_count()])

	_manager.clear_all()
	get_tree().quit(0)
