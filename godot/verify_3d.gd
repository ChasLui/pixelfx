extends SceneTree

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const ACT3D_PATH := "res://addons/pixelfx3d/core/act_3d.gd"
const PHYSICS3D_PATH := "res://addons/pixelfx3d/core/physics_3d.gd"
const INTEL3D_PATH := "res://addons/pixelfx3d/core/particle_intel_3d.gd"
const DECLIP3D_PATH := "res://addons/pixelfx3d/core/declip_3d.gd"

const RIG_PIVOT_KEYS := [
	"pelvis", "torso", "head", "cloak",
	"shoulder_r", "elbow_r", "hand_r", "weapon",
	"shoulder_l", "elbow_l", "hand_l", "offhand",
	"hip_l", "knee_l", "foot_l",
	"hip_r", "knee_r", "foot_r",
]

const CORE_SCRIPTS := [
	"res://addons/pixelfx3d/core/schema.gd",
	"res://addons/pixelfx3d/core/library_3d.gd",
	"res://addons/pixelfx3d/core/meshes_3d.gd",
	"res://addons/pixelfx3d/core/shaders_3d.gd",
	"res://addons/pixelfx3d/core/sim_gd.gd",
	"res://addons/pixelfx3d/core/naive_sim.gd",
	"res://addons/pixelfx3d/manager_3d.gd",
	"res://addons/pixelfx3d/player_3d.gd",
	"res://demo3d.gd",
]


func _is_bad_float(v: float) -> bool:
	return is_nan(v) or is_inf(v)


func _check_buf_finite(buf: PackedFloat32Array, count_floats: int) -> int:
	var n := mini(buf.size(), count_floats)
	for i in n:
		if _is_bad_float(buf[i]):
			return i
	return -1


var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_run_verify()
	return true


func _run_verify() -> void:
	var args := OS.get_cmdline_user_args()
	var filter_ids: Array[String] = []
	var require_native := false
	var ci := 0
	while ci < args.size():
		var a := args[ci]
		if a == "--ids" and ci + 1 < args.size():
			for part in args[ci + 1].split(",", false):
				var t := part.strip_edges()
				if not t.is_empty():
					filter_ids.append(t)
			ci += 2
			continue
		elif a == "--require-native":
			require_native = true
			ci += 1
			continue
		ci += 1

	var errors: Array[String] = []
	var loaded_core: Dictionary = {}

	for path in CORE_SCRIPTS:
		if not ResourceLoader.exists(path):
			errors.append("missing core script: %s" % path)
			continue
		var res = load(path)
		if res == null:
			errors.append("failed to load core script: %s" % path)
			continue
		loaded_core[path] = res

	var lib = loaded_core.get("res://addons/pixelfx3d/core/library_3d.gd")
	var meshes_script = loaded_core.get("res://addons/pixelfx3d/core/meshes_3d.gd")
	var mgr_script = loaded_core.get("res://addons/pixelfx3d/manager_3d.gd")
	var sim_gd_script = loaded_core.get("res://addons/pixelfx3d/core/sim_gd.gd")
	var player_script = loaded_core.get("res://addons/pixelfx3d/player_3d.gd")

	var act3d_present := ResourceLoader.exists(ACT3D_PATH)
	var act3d_script = null
	if act3d_present:
		act3d_script = load(ACT3D_PATH)
		if act3d_script == null:
			errors.append("failed to load core script: %s" % ACT3D_PATH)
		else:
			loaded_core[ACT3D_PATH] = act3d_script

	var phys3d_present := ResourceLoader.exists(PHYSICS3D_PATH)
	var phys3d_script = null
	if phys3d_present:
		phys3d_script = load(PHYSICS3D_PATH)
		if phys3d_script == null:
			errors.append("failed to load core script: %s" % PHYSICS3D_PATH)
		else:
			loaded_core[PHYSICS3D_PATH] = phys3d_script

	var intel3d_present := ResourceLoader.exists(INTEL3D_PATH)
	var intel3d_script = null
	if intel3d_present:
		intel3d_script = load(INTEL3D_PATH)
		if intel3d_script == null:
			errors.append("failed to load core script: %s" % INTEL3D_PATH)
		else:
			loaded_core[INTEL3D_PATH] = intel3d_script
	else:
		errors.append("missing core script: %s" % INTEL3D_PATH)

	var declip3d_present := ResourceLoader.exists(DECLIP3D_PATH)
	var declip3d_script = null
	if declip3d_present:
		declip3d_script = load(DECLIP3D_PATH)
		if declip3d_script == null:
			errors.append("failed to load core script: %s" % DECLIP3D_PATH)
		else:
			loaded_core[DECLIP3D_PATH] = declip3d_script
	else:
		errors.append("missing core script: %s" % DECLIP3D_PATH)

	if lib == null or mgr_script == null:
		_finish(errors, {}, 0)
		return

	var all_ids_raw = lib.ids()
	var target_ids: Array[String] = []
	if filter_ids.is_empty():
		for id in all_ids_raw:
			target_ids.append(str(id))
	else:
		for id in filter_ids:
			target_ids.append(id)

	var compiled_map: Dictionary = {}
	var durations: Dictionary = {}

	for id in target_ids:
		var path := "res://addons/pixelfx3d/fx/%s.gd" % id
		if not ResourceLoader.exists(path):
			errors.append("%s: missing script %s" % [id, path])
			continue
		var mod = load(path)
		if mod == null:
			errors.append("%s: failed to load script" % id)
			continue
		var meta = mod.get("META")
		if not (meta is Dictionary):
			errors.append("%s: missing const META Dictionary" % id)
			continue
		if not mod.has_method("spec"):
			errors.append("%s: missing static func spec()" % id)
			continue
		var sp = mod.spec()
		if not (sp is Dictionary):
			errors.append("%s: spec() did not return Dictionary" % id)
			continue
		var v_errs: Array[String] = S.validate_spec(id, meta, sp)
		for ve in v_errs:
			errors.append("%s: %s" % [id, ve])
		if not v_errs.is_empty():
			continue

		var bc: PackedFloat32Array = S.compile(meta, sp)
		var layers_arr: Array = sp["layers"]
		var expected_len: int = S.HEADER_FLOATS + S.PALETTE_FLOATS + layers_arr.size() * S.LAYER_STRIDE
		if bc.size() != expected_len:
			errors.append("%s: compiled bytecode len %d != expected %d" % [id, bc.size(), expected_len])
			continue
		var bad_idx := _check_buf_finite(bc, bc.size())
		if bad_idx >= 0:
			errors.append("%s: NaN/Inf in compiled bytecode at float %d" % [id, bad_idx])
			continue

		compiled_map[id] = bc
		durations[id] = maxf(0.05, float(meta.get("duration", 1.0)))

	var native_disabled_by_env := not OS.get_environment("PFX3D_NO_NATIVE").is_empty()
	var native_class_exists := ClassDB.class_exists(&"Pixelfx3DNative")
	var native_available := native_class_exists and not native_disabled_by_env
	if require_native and not native_available:
		if native_disabled_by_env:
			errors.append("Pixelfx3DNative disabled by PFX3D_NO_NATIVE (--require-native)")
		else:
			errors.append("Pixelfx3DNative GDExtension class not available (--require-native)")

	var gd_total_prims := 0
	var native_total_prims := 0
	var gd_zero_ids: Array[String] = []
	var native_zero_ids: Array[String] = []
	var sample_fracs := [0.15, 0.45, 0.75]
	var cam := Vector3(0.0, 3.0, 6.0)

	# 1. Test Pixelfx3DManager in GDScript fallback mode
	var gd_mgr = mgr_script.new()
	gd_mgr.use_native = false
	gd_mgr.auto_process = false
	root.add_child(gd_mgr)

	if gd_mgr.is_using_native():
		errors.append("Pixelfx3DManager(use_native=false) reported is_using_native() == true")

	for id in compiled_map:
		var dur: float = durations[id]
		var h: int = gd_mgr.spawn(id, Vector3.ZERO, 0.0, 1.0, 1.0, 42)
		if h < 0:
			errors.append("%s [gdscript]: spawn() returned %d" % [id, h])
			continue
		var sum_prims := 0
		for frac in sample_fracs:
			gd_mgr.set_fx_time(h, dur * frac, true)
			var cnt: int = gd_mgr.step(0.0, cam)
			var counts: PackedInt32Array = gd_mgr.get_last_counts()
			if counts.size() < S.BATCH_COUNT:
				errors.append("%s [gdscript]: get_last_counts().size() == %d < %d" % [id, counts.size(), S.BATCH_COUNT])
			var shake: float = float(gd_mgr.get_last_shake())
			if _is_bad_float(shake):
				errors.append("%s [gdscript]: NaN/Inf shake at frac=%.2f" % [id, frac])
			sum_prims += maxi(0, cnt)
		gd_total_prims += sum_prims
		if sum_prims <= 0:
			gd_zero_ids.append(id)
			errors.append("%s [gdscript]: emitted 0 primitives across t=0.15/0.45/0.75*dur" % id)
		gd_mgr.despawn(h)
	gd_mgr.clear_all()
	if gd_mgr.active_count() != 0:
		errors.append("Pixelfx3DManager [gdscript]: active_count() != 0 after clear_all()")
	root.remove_child(gd_mgr)
	gd_mgr.free()

	# If PFX3D_NO_NATIVE is set, confirm use_native=true cleanly falls back to GDScript
	if native_disabled_by_env:
		var env_mgr = mgr_script.new()
		env_mgr.use_native = true
		env_mgr.auto_process = false
		root.add_child(env_mgr)
		if env_mgr.is_using_native():
			errors.append("Pixelfx3DManager(use_native=true) ignored PFX3D_NO_NATIVE env var")
		env_mgr.clear_all()
		root.remove_child(env_mgr)
		env_mgr.free()

	# 2. Test Pixelfx3DManager in Native C++17 mode (if available and not disabled by env)
	var worker_pool_ok := false
	var parity_diff_pct := 0.0
	var floor_bounce_ok := true
	var sim_native = null
	var sim_gd = null
	if native_available:
		var nat_mgr = mgr_script.new()
		nat_mgr.use_native = true
		nat_mgr.auto_process = false
		root.add_child(nat_mgr)

		if not nat_mgr.is_using_native():
			errors.append("Pixelfx3DManager(use_native=true) fell back to GDScript despite Pixelfx3DNative existing")

		for id in compiled_map:
			var dur: float = durations[id]
			var h: int = nat_mgr.spawn(id, Vector3.ZERO, 0.0, 1.0, 1.0, 42)
			if h < 0:
				errors.append("%s [native]: spawn() returned %d" % [id, h])
				continue
			var sum_prims := 0
			for frac in sample_fracs:
				nat_mgr.set_fx_time(h, dur * frac, true)
				var cnt: int = nat_mgr.step(0.0, cam)
				var shake: float = float(nat_mgr.get_last_shake())
				if _is_bad_float(shake):
					errors.append("%s [native]: NaN/Inf shake at frac=%.2f" % [id, frac])
				sum_prims += maxi(0, cnt)
			native_total_prims += sum_prims
			if sum_prims <= 0:
				native_zero_ids.append(id)
				errors.append("%s [native]: emitted 0 primitives across t=0.15/0.45/0.75*dur" % id)
			nat_mgr.despawn(h)
		nat_mgr.clear_all()
		root.remove_child(nat_mgr)
		nat_mgr.free()

		# 2b. GD vs Native total primitive parity within 5% (across full 244-effect suite)
		if filter_ids.is_empty() and (gd_total_prims > 0 or native_total_prims > 0):
			var parity_denom := float(maxi(1, maxi(gd_total_prims, native_total_prims)))
			parity_diff_pct = absf(float(gd_total_prims - native_total_prims)) / parity_denom * 100.0
			if parity_diff_pct > 5.0:
				errors.append("GD vs Native total primitive parity exceeded 5%%: gd=%d native=%d (diff=%.2f%%)" % [gd_total_prims, native_total_prims, parity_diff_pct])

		# 2c. WorkerPool parallel execution (n_active=244 x 5 ticks + 2-manager 32/200 x 50 ticks)
		if not compiled_map.is_empty():
			var wp_errs_before := errors.size()
			_verify_worker_pool(mgr_script, target_ids, compiled_map, durations, cam, errors)
			worker_pool_ok = (errors.size() == wp_errs_before)

		# 3. Direct buffer NaN/Inf inspection + floor-bounce check on Pixelfx3DNative
		var nat = ClassDB.instantiate(&"Pixelfx3DNative")
		if nat != null:
			sim_native = nat
			_verify_direct_sim("native", nat, compiled_map, durations, sample_fracs, cam, errors)
			if not _verify_floor_bounce("native", nat, compiled_map, durations, cam, errors):
				floor_bounce_ok = false
		else:
			errors.append("ClassDB.instantiate(&\"Pixelfx3DNative\") returned null")
			floor_bounce_ok = false

	# 4. Direct buffer NaN/Inf inspection + floor-bounce check on sim_gd if it implements step_and_pack
	if sim_gd_script != null:
		var sgd = sim_gd_script.new()
		if sgd != null and sgd.has_method("step_and_pack") and sgd.has_method("register_recipe") and sgd.has_method("spawn_instance"):
			sim_gd = sgd
			_verify_direct_sim("sim_gd", sgd, compiled_map, durations, sample_fracs, cam, errors)
			if not _verify_floor_bounce("sim_gd", sgd, compiled_map, durations, cam, errors):
				floor_bounce_ok = false

	# 5. Pixelfx3DPlayer lifecycle & zero double-transform test
	var player_ok := false
	if player_script != null and not compiled_map.is_empty():
		var pl_errs_before := errors.size()
		_verify_player_lifecycle(player_script, target_ids, compiled_map, durations, cam, errors)
		player_ok = (errors.size() == pl_errs_before)

	# 6. Articulated Knight Rig + 3D Action Choreography Engine (act_3d.gd) verification
	var act3d_info := {
		"present": act3d_present,
		"ok": not act3d_present,
		"checked": 0,
		"archetypes": 0,
		"rig_joints": 0,
	}
	if act3d_script != null:
		act3d_info = _verify_act3d_and_rig(act3d_script, meshes_script, lib, errors)

	# 7. 3D Arena Physics Engine (physics_3d.gd) verification
	var phys3d_info := {
		"present": phys3d_present,
		"ok": not phys3d_present,
		"checked": 0,
		"field_types": 0,
		"bounces": 0,
		"cloth_verts": 0,
	}
	if phys3d_script != null:
		phys3d_info = _verify_physics3d(phys3d_script, lib, errors)

	# 8. 3D Collision Subsystem & GD<->Native Analytical Deflection Parity verification
	var col3d_info := _verify_collision3d(root, lib, sim_gd, sim_native, compiled_map, durations, errors)

	# 9. 3D Autonomous Particle Intelligence & Boids Swarm + GD<->Native Steering Parity verification
	var intel3d_info := _verify_intel3d(root, intel3d_script, lib, sim_gd, sim_native, compiled_map, durations, errors)

	# 10. 3D 100x Anti-Clipping Solver (declip_3d.gd) + Rig/VFX Non-Penetration verification
	var declip3d_info := _verify_declip3d(root, declip3d_script, meshes_script, act3d_script, lib, sim_gd, sim_native, compiled_map, durations, errors)

	var summary := {
		"checked": target_ids.size(),
		"compiled": compiled_map.size(),
		"native_available": native_available,
		"native_disabled_by_env": native_disabled_by_env,
		"gd_total_prims": gd_total_prims,
		"native_total_prims": native_total_prims,
		"parity_diff_pct": parity_diff_pct,
		"worker_pool_ok": worker_pool_ok,
		"player_lifecycle_ok": player_ok,
		"act3d_present": act3d_present,
		"act3d_ok": bool(act3d_info.get("ok", false)),
		"act3d_checked": int(act3d_info.get("checked", 0)),
		"act3d_archetypes": int(act3d_info.get("archetypes", 0)),
		"physics3d_present": phys3d_present,
		"physics3d_ok": bool(phys3d_info.get("ok", false)),
		"physics3d_checked": int(phys3d_info.get("checked", 0)),
		"physics3d_bounces": int(phys3d_info.get("bounces", 0)),
		"collision3d_ok": bool(col3d_info.get("ok", false)),
		"collision3d_math_checks": int(col3d_info.get("math_checks", 0)),
		"collision3d_contacts": int(col3d_info.get("contacts_total", 0)),
		"collision3d_debris_pairs": int(col3d_info.get("debris_pairs_total", 0)),
		"collision3d_weapon_contacts": int(col3d_info.get("weapon_contacts_total", 0)),
		"collision3d_shatters": int(col3d_info.get("shatters_total", 0)),
		"collision3d_gd_deflected": int(col3d_info.get("gd_deflected", 0)),
		"collision3d_nat_deflected": int(col3d_info.get("nat_deflected", 0)),
		"collision3d_parity_prim_pct": float(col3d_info.get("parity_prim_pct", 0.0)),
		"collision3d_parity_median_m": float(col3d_info.get("parity_median_m", 0.0)),
		"intel3d_present": intel3d_present,
		"intel3d_ok": bool(intel3d_info.get("ok", false)),
		"intel3d": intel3d_info,
		"declip3d_present": declip3d_present,
		"declip3d_ok": bool(declip3d_info.get("ok", false)),
		"declip3d": declip3d_info,
		"floor_bounce_ok": floor_bounce_ok,
		"gd_zero_count": gd_zero_ids.size(),
		"native_zero_count": native_zero_ids.size(),
		"error_count": errors.size(),
		"errors": errors.slice(0, 40),
	}
	_finish(errors, summary, target_ids.size())


func _verify_knight_rig(tag: String, knight: Node3D, errors: Array[String]) -> Dictionary:
	if knight == null or not is_instance_valid(knight):
		errors.append("Rig[%s]: build_tarnished_dummy returned null" % tag)
		return {}
	if not knight.has_meta("rig"):
		errors.append("Rig[%s]: missing required 'rig' metadata on knight root" % tag)
		return {}
	var rig_raw = knight.get_meta("rig")
	if not (rig_raw is Dictionary):
		errors.append("Rig[%s]: 'rig' metadata is not a Dictionary" % tag)
		return {}
	var rig: Dictionary = rig_raw
	for key in RIG_PIVOT_KEYS:
		if not rig.has(key):
			errors.append("Rig[%s]: missing joint '%s'" % [tag, key])
		else:
			var j = rig[key]
			if not is_instance_valid(j) or not (j is Node3D):
				errors.append("Rig[%s]: joint '%s' is not a valid Node3D" % [tag, key])
	for marker_key in ["blade_base", "blade_tip", "shield"]:
		if not rig.has(marker_key):
			errors.append("Rig[%s]: missing required node '%s'" % [tag, marker_key])
		else:
			var m = rig[marker_key]
			if not is_instance_valid(m) or not (m is Node3D):
				errors.append("Rig[%s]: '%s' is not a valid Node3D" % [tag, marker_key])
	if not rig.has("armor_mats") or not (rig["armor_mats"] is Array) or (rig["armor_mats"] as Array).is_empty():
		errors.append("Rig[%s]: missing or empty 'armor_mats' array" % tag)
	if not rig.has("pelvis_rest") or not (rig["pelvis_rest"] is Vector3) or not (rig["pelvis_rest"] as Vector3).is_finite():
		errors.append("Rig[%s]: missing or non-finite 'pelvis_rest' Vector3" % tag)
	return rig


func _verify_rig_transforms_finite(tag: String, wrapper: Node3D, rig: Dictionary, errors: Array[String]) -> void:
	if not wrapper.transform.is_finite() or not wrapper.global_transform.is_finite():
		errors.append("Act3D[%s]: wrapper transform is non-finite" % tag)
	for key in RIG_PIVOT_KEYS:
		var j = rig.get(key)
		if is_instance_valid(j) and j is Node3D:
			var n: Node3D = j
			if not n.transform.is_finite() or not n.global_transform.is_finite():
				errors.append("Act3D[%s]: joint '%s' transform is non-finite" % [tag, key])
	for mkey in ["blade_base", "blade_tip"]:
		var m = rig.get(mkey)
		if is_instance_valid(m) and m is Node3D:
			if not (m as Node3D).global_position.is_finite():
				errors.append("Act3D[%s]: '%s' global_position is non-finite" % [tag, mkey])


func _verify_act3d_and_rig(act3d_script, meshes_script, lib, errors: Array[String]) -> Dictionary:
	var errs_before := errors.size()
	var checked := 0
	var archetypes := 0

	if meshes_script == null or not meshes_script.has_method("build_tarnished_dummy"):
		errors.append("Act3D: meshes_3d.gd missing build_tarnished_dummy")
		return {"present": true, "ok": false, "checked": 0, "archetypes": 0, "rig_joints": 0}

	# 1. Verify helper builders on meshes_3d.gd if exposed
	if meshes_script.has_method("build_weapon_trail_material"):
		var tm = meshes_script.build_weapon_trail_material()
		if not (tm is Material):
			errors.append("Rig: build_weapon_trail_material() did not return a Material")
	if meshes_script.has_method("build_ghost_echo_material"):
		var gm = meshes_script.build_ghost_echo_material()
		if not (gm is Material):
			errors.append("Rig: build_ghost_echo_material() did not return a Material")
	if meshes_script.has_method("build_ghost_silhouette_mesh"):
		var gmesh = meshes_script.build_ghost_silhouette_mesh(false)
		if not (gmesh is Mesh) or (gmesh as Mesh).get_surface_count() <= 0:
			errors.append("Rig: build_ghost_silhouette_mesh(false) returned empty or invalid Mesh")

	# 2. Instantiate caster & enemy articulated rigs and validate all joints + markers + materials
	var caster_wrap := Node3D.new()
	caster_wrap.name = "VerifyCasterWrap"
	var enemy_wrap := Node3D.new()
	enemy_wrap.name = "VerifyEnemyWrap"
	enemy_wrap.position = Vector3(3.2, 0.0, 0.0)
	enemy_wrap.rotation.y = PI
	root.add_child(caster_wrap)
	root.add_child(enemy_wrap)

	var caster_knight = meshes_script.build_tarnished_dummy(caster_wrap, false)
	var enemy_knight = meshes_script.build_tarnished_dummy(enemy_wrap, true)
	var caster_rig := _verify_knight_rig("caster", caster_knight, errors)
	var enemy_rig := _verify_knight_rig("enemy", enemy_knight, errors)

	# 3. Run act3d.verify_all(lib) across all 244 effects x 5 phases
	if not act3d_script.has_method("verify_all"):
		errors.append("Act3D: missing static func verify_all(lib)")
	elif not act3d_script.has_method("evaluate") or not act3d_script.has_method("apply_pose_to_rig"):
		errors.append("Act3D: missing static func evaluate() or apply_pose_to_rig()")
	else:
		var vres = act3d_script.verify_all(lib)
		if not (vres is Dictionary):
			errors.append("Act3D: verify_all(lib) did not return a Dictionary")
		else:
			var vd: Dictionary = vres
			checked = int(vd.get("checked", 0))
			archetypes = int(vd.get("archetypes", 0))
			if not bool(vd.get("ok", false)):
				var verrs = vd.get("errors", [])
				if verrs is Array and not (verrs as Array).is_empty():
					for ve in (verrs as Array).slice(0, 20):
						errors.append("Act3D: %s" % str(ve))
				else:
					errors.append("Act3D: verify_all(lib) returned ok=false")
			var all_n: int = lib.ids().size()
			if checked < all_n:
				errors.append("Act3D: verify_all(lib) checked %d < %d effects" % [checked, all_n])

		# 4. Apply sample evaluated poses to both caster and enemy rigs and verify finite transforms
		var all_ids = lib.ids()
		var sample_ids: Array[String] = []
		for cand in ["melee/sword-slash", "moves/sword-combo", "impacts/parry"]:
			if all_ids.has(cand):
				sample_ids.append(cand)
		if sample_ids.is_empty() and not all_ids.is_empty():
			sample_ids.append(str(all_ids[0]))

		for sid in sample_ids:
			var smeta: Dictionary = lib.meta_of(sid)
			var sdur := maxf(0.1, float(smeta.get("duration", 1.0)))
			var shit := float(smeta.get("hit_time", -1.0))
			var t_sample := shit if shit > 0.0 else sdur * 0.42
			var ev = act3d_script.evaluate(sid, smeta, t_sample, 0.5, false)
			if not (ev is Dictionary):
				errors.append("Act3D: evaluate(%s) did not return Dictionary" % sid)
				continue
			var evd: Dictionary = ev
			if evd.get("caster") is Dictionary and caster_knight is Node3D:
				act3d_script.apply_pose_to_rig(caster_wrap, caster_knight, Vector3.ZERO, 0.0, evd["caster"], false)
			if evd.get("enemy") is Dictionary and enemy_knight is Node3D:
				act3d_script.apply_pose_to_rig(enemy_wrap, enemy_knight, Vector3(3.2, 0.0, 0.0), PI, evd["enemy"], true)
			if not caster_rig.is_empty():
				_verify_rig_transforms_finite("caster:" + sid, caster_wrap, caster_rig, errors)
			if not enemy_rig.is_empty():
				_verify_rig_transforms_finite("enemy:" + sid, enemy_wrap, enemy_rig, errors)

	# 5. Free test knight nodes cleanly so zero orphan nodes leak
	root.remove_child(caster_wrap)
	caster_wrap.free()
	root.remove_child(enemy_wrap)
	enemy_wrap.free()

	var ok := (errors.size() == errs_before)
	if ok:
		print("ACT3D_OK checked=%d archetypes=%d rig_joints=17" % [checked, archetypes])
	return {
		"present": true,
		"ok": ok,
		"checked": checked,
		"archetypes": archetypes,
		"rig_joints": 17,
	}


func _verify_worker_pool(mgr_script, target_ids: Array[String], compiled_map: Dictionary, durations: Dictionary, cam: Vector3, errors: Array[String]) -> void:
	var valid_ids: Array[String] = []
	for id in target_ids:
		if compiled_map.has(id):
			valid_ids.append(id)
	if valid_ids.is_empty():
		return

	var dt := 1.0 / 60.0

	# (a1) n_active = 244, 5 ticks with dt = 1/60s
	var wp_mgr = mgr_script.new()
	wp_mgr.use_native = true
	wp_mgr.auto_process = false
	root.add_child(wp_mgr)
	for i in 244:
		var id := valid_ids[i % valid_ids.size()]
		var dur: float = float(durations[id])
		var ang := float(i) / 244.0 * TAU
		var pos := Vector3(cos(ang) * 12.0, 0.0, sin(ang) * 12.0)
		var h: int = wp_mgr.spawn(id, pos, -ang, 1.0, 0.25, 2000 + i)
		if h >= 0:
			wp_mgr.set_fx_time(h, dur * (0.20 + fposmod(float(i) * 0.137, 0.45)), true)
	if wp_mgr.active_count() != 244:
		errors.append("WorkerPool(244): expected 244 active instances, got %d" % wp_mgr.active_count())
	for tick in 5:
		var cnt: int = wp_mgr.step(dt, cam)
		if cnt <= 0:
			errors.append("WorkerPool(244): tick %d emitted 0 primitives" % tick)
			break
		if _is_bad_float(float(wp_mgr.get_last_shake())):
			errors.append("WorkerPool(244): tick %d produced NaN/Inf shake" % tick)
			break
		var counts: PackedInt32Array = wp_mgr.get_last_counts()
		for bi in mini(counts.size(), S.BATCH_COUNT):
			var buf: PackedFloat32Array = wp_mgr.get_batch_buffer(bi)
			var bad := _check_buf_finite(buf, counts[bi] * S.INSTANCE_STRIDE)
			if bad >= 0:
				errors.append("WorkerPool(244): tick %d batch %d NaN/Inf at float %d" % [tick, bi, bad])
				break
	wp_mgr.clear_all()
	root.remove_child(wp_mgr)
	wp_mgr.free()

	# (a2) 2-manager 32 / 200 alternation stress test for 50 ticks
	var mgr_a = mgr_script.new()
	mgr_a.use_native = true
	mgr_a.auto_process = false
	root.add_child(mgr_a)

	var mgr_b = mgr_script.new()
	mgr_b.use_native = true
	mgr_b.auto_process = false
	root.add_child(mgr_b)

	for i in 32:
		var id := valid_ids[i % valid_ids.size()]
		var dur: float = float(durations[id])
		var h: int = mgr_a.spawn(id, Vector3(float(i) * 0.5, 0.0, 0.0), 0.0, 1.0, 0.01, 3000 + i)
		if h >= 0:
			mgr_a.set_fx_time(h, dur * 0.25, true)
	for i in 200:
		var id := valid_ids[i % valid_ids.size()]
		var dur: float = float(durations[id])
		var ang := float(i) / 200.0 * TAU
		var h: int = mgr_b.spawn(id, Vector3(cos(ang) * 10.0, 0.0, sin(ang) * 10.0), -ang, 1.0, 0.01, 4000 + i)
		if h >= 0:
			mgr_b.set_fx_time(h, dur * 0.25, true)

	for tick in 50:
		var ca: int = mgr_a.step(dt, cam)
		var cb: int = mgr_b.step(dt, cam)
		if ca <= 0 or cb <= 0:
			errors.append("WorkerPool(32/200): tick %d emitted ca=%d cb=%d" % [tick, ca, cb])
			break
		if _is_bad_float(float(mgr_a.get_last_shake())) or _is_bad_float(float(mgr_b.get_last_shake())):
			errors.append("WorkerPool(32/200): tick %d produced NaN/Inf shake" % tick)
			break
		if mgr_a.active_count() != 32 or mgr_b.active_count() != 200:
			errors.append("WorkerPool(32/200): tick %d active counts drifted (%d, %d)" % [tick, mgr_a.active_count(), mgr_b.active_count()])
			break

	for mgr_pair in [["mgr_a", mgr_a], ["mgr_b", mgr_b]]:
		var tag: String = mgr_pair[0]
		var m = mgr_pair[1]
		var counts: PackedInt32Array = m.get_last_counts()
		for bi in mini(counts.size(), S.BATCH_COUNT):
			var buf: PackedFloat32Array = m.get_batch_buffer(bi)
			var bad := _check_buf_finite(buf, counts[bi] * S.INSTANCE_STRIDE)
			if bad >= 0:
				errors.append("WorkerPool(32/200) %s: batch %d NaN/Inf at float %d" % [tag, bi, bad])
				break

	mgr_a.clear_all()
	root.remove_child(mgr_a)
	mgr_a.free()
	mgr_b.clear_all()
	root.remove_child(mgr_b)
	mgr_b.free()


func _verify_player_lifecycle(player_script, target_ids: Array[String], compiled_map: Dictionary, durations: Dictionary, cam: Vector3, errors: Array[String]) -> void:
	var valid_ids: Array[String] = []
	for id in target_ids:
		if compiled_map.has(id):
			valid_ids.append(id)
	if valid_ids.is_empty():
		return

	var test_id := "explosions/small-explosion" if compiled_map.has("explosions/small-explosion") else valid_ids[0]
	var other_id := "fire/fireball" if (compiled_map.has("fire/fireball") and test_id != "fire/fireball") else valid_ids[(valid_ids.find(test_id) + 1) % valid_ids.size()]
	var dur: float = float(durations.get(test_id, 1.0))

	var player = player_script.new()
	player.position = Vector3(5.0, 0.0, 0.0)
	player.rotation.y = PI * 0.5
	player.scale = Vector3(2.0, 2.0, 2.0)
	player.effect_id = test_id
	player.playing = true
	root.add_child(player)

	var local_mgr = player.get_node_or_null("LocalPixelfx3DManager")
	if local_mgr == null:
		for ch in player.get_children():
			if ch.has_method("step") and ch.has_method("get_batch_buffer"):
				local_mgr = ch
				break
	if local_mgr == null:
		errors.append("Pixelfx3DPlayer: failed to create LocalPixelfx3DManager")
		root.remove_child(player)
		player.free()
		return

	local_mgr.auto_process = false

	# Non-origin transform check -> zero double-transform
	player.seek(dur * 0.35)
	var prims: int = local_mgr.step(0.0, cam)
	if prims <= 0:
		errors.append("Pixelfx3DPlayer: emitted 0 primitives after seek(0.35*dur)")
	else:
		var mmi_nodes: Array[MultiMeshInstance3D] = []
		var light_nodes: Array[OmniLight3D] = []
		for ch in local_mgr.get_children():
			if ch is MultiMeshInstance3D:
				mmi_nodes.append(ch)
			elif ch is OmniLight3D:
				light_nodes.append(ch)

		var counts: PackedInt32Array = local_mgr.get_last_counts()
		var sum_pos := Vector3.ZERO
		var n_samples := 0
		for bi in mini(mini(counts.size(), S.BATCH_COUNT), mmi_nodes.size()):
			var c: int = counts[bi]
			if c <= 0:
				continue
			var buf: PackedFloat32Array = local_mgr.get_batch_buffer(bi)
			var mmi: MultiMeshInstance3D = mmi_nodes[bi]
			var sample_n := mini(c, 8)
			for si in sample_n:
				var o := si * S.INSTANCE_STRIDE
				if o + 11 >= buf.size():
					break
				var buf_pos := Vector3(buf[o + 3], buf[o + 7], buf[o + 11])
				var world_pos: Vector3 = mmi.global_transform * buf_pos
				if _is_bad_float(world_pos.x) or _is_bad_float(world_pos.y) or _is_bad_float(world_pos.z):
					errors.append("Pixelfx3DPlayer: NaN/Inf world_pos in batch %d" % bi)
					break
				sum_pos += world_pos
				n_samples += 1
		var max_local_xz := 0.0
		var test_bc: PackedFloat32Array = compiled_map.get(test_id, PackedFloat32Array())
		if test_bc.size() >= S.HEADER_FLOATS + S.PALETTE_FLOATS:
			var l_cnt := int(test_bc[5])
			for li in l_cnt:
				var lb := S.HEADER_FLOATS + S.PALETTE_FLOATS + li * S.LAYER_STRIDE
				if lb + 11 >= test_bc.size():
					break
				var r0 := Vector2(test_bc[lb + 5], test_bc[lb + 7]).length()
				var r1 := Vector2(test_bc[lb + 8], test_bc[lb + 10]).length()
				max_local_xz = maxf(max_local_xz, maxf(r0, r1))
		var xz_limit := 4.5 + max_local_xz * 2.0

		if n_samples > 0:
			var centroid := sum_pos / float(n_samples)
			var xz_err := Vector2(centroid.x, centroid.z).distance_to(Vector2(5.0, 0.0))
			if xz_err > xz_limit or absf(centroid.x - 5.0) > 4.5 + max_local_xz * 2.0:
				errors.append("Pixelfx3DPlayer: double-transform detected! centroid=%s expected near (5, y, 0) limit=%.2f" % [str(centroid), xz_limit])

		for ol in light_nodes:
			if ol.visible:
				var l_err := Vector2(ol.global_position.x, ol.global_position.z).distance_to(Vector2(5.0, 0.0))
				if l_err > xz_limit:
					errors.append("Pixelfx3DPlayer: OmniLight double-transform detected! pos=%s expected near (5, y, 0) limit=%.2f" % [str(ol.global_position), xz_limit])
					break

	# seek() check
	player.seek(dur * 0.55)
	var seek_prims: int = local_mgr.step(0.0, cam)
	if seek_prims <= 0:
		errors.append("Pixelfx3DPlayer: seek(0.55*dur) emitted 0 primitives")

	# stop() check
	player.stop()
	var stop_prims: int = local_mgr.step(0.0, cam)
	if local_mgr.active_count() != 0 or stop_prims != 0:
		errors.append("Pixelfx3DPlayer: stop() left active=%d prims=%d" % [local_mgr.active_count(), stop_prims])

	# restart() check
	player.playing = true
	player.restart()
	if local_mgr.active_count() != 1:
		errors.append("Pixelfx3DPlayer: restart() expected active_count()==1, got %d" % local_mgr.active_count())
	player.seek(dur * 0.35)
	var restart_prims: int = local_mgr.step(0.0, cam)
	if restart_prims <= 0:
		errors.append("Pixelfx3DPlayer: restart() + seek() emitted 0 primitives")

	# remove_child() + detached setter + clean teardown check
	root.remove_child(player)
	var children_after_detach: int = player.get_child_count()
	player.effect_id = other_id
	player.playing = false
	player.seek(0.1)
	if player.get_child_count() > children_after_detach:
		errors.append("Pixelfx3DPlayer: detached setter spawned orphan child (%d -> %d)" % [children_after_detach, player.get_child_count()])
	player.free()


func _verify_direct_sim(tag: String, sim, compiled_map: Dictionary, durations: Dictionary, sample_fracs: Array, cam: Vector3, errors: Array[String]) -> void:
	var cap := 512
	var b0 := PackedFloat32Array(); b0.resize(cap * S.INSTANCE_STRIDE)
	var b1 := PackedFloat32Array(); b1.resize(cap * S.INSTANCE_STRIDE)
	var b2 := PackedFloat32Array(); b2.resize(cap * S.INSTANCE_STRIDE)
	var b3 := PackedFloat32Array(); b3.resize(cap * S.INSTANCE_STRIDE)
	var b4 := PackedFloat32Array(); b4.resize(cap * S.INSTANCE_STRIDE)
	var b5 := PackedFloat32Array(); b5.resize(cap * S.INSTANCE_STRIDE)
	var b6 := PackedFloat32Array(); b6.resize(cap * S.INSTANCE_STRIDE)
	var lights := PackedFloat32Array(); lights.resize(S.MAX_LIGHTS * S.LIGHT_STRIDE + 1)
	var counts := PackedInt32Array(); counts.resize(S.BATCH_COUNT + 1)
	var empty_pal := PackedFloat32Array()
	var bufs := [b0, b1, b2, b3, b4, b5, b6]

	sim.clear_recipes()
	var rid := 0
	for id in compiled_map:
		sim.register_recipe(rid, compiled_map[id])
		var dur: float = durations[id]
		var h: int = sim.spawn_instance(rid, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)
		if h < 0:
			errors.append("%s [%s direct]: spawn_instance failed" % [id, tag])
			rid += 1
			continue
		for frac in sample_fracs:
			sim.set_instance_time(h, dur * frac, true)
			sim.step_and_pack(0.0, cam.x, cam.y, cam.z, b0, b1, b2, b3, b4, b5, b6, lights, counts)
			for bi in S.BATCH_COUNT:
				var c := counts[bi]
				if c < 0 or c > cap:
					errors.append("%s [%s direct]: invalid batch %d count %d" % [id, tag, bi, c])
					break
				var bad := _check_buf_finite(bufs[bi], c * S.INSTANCE_STRIDE)
				if bad >= 0:
					errors.append("%s [%s direct]: NaN/Inf in batch %d float %d" % [id, tag, bi, bad])
					break
			var lbad := _check_buf_finite(lights, lights.size())
			if lbad >= 0:
				errors.append("%s [%s direct]: NaN/Inf in lights float %d" % [id, tag, lbad])
		sim.despawn_instance(h)
		rid += 1
	sim.clear_instances()


func _verify_node_tree_transforms_finite(tag: String, node: Node, errors: Array[String]) -> void:
	if node is Node3D:
		var n3: Node3D = node
		if not n3.transform.is_finite() or not n3.global_transform.is_finite():
			errors.append("Physics3D[%s]: node '%s' transform is non-finite" % [tag, n3.name])
	for ch in node.get_children():
		_verify_node_tree_transforms_finite(tag, ch, errors)


func _verify_phys_step_dict_finite(tag: String, res, errors: Array[String]) -> void:
	if not (res is Dictionary):
		errors.append("Physics3D[%s]: step/presample did not return Dictionary" % tag)
		return
	var d: Dictionary = res
	for vkey in ["cam_pos_offset", "cam_look_offset"]:
		if d.has(vkey):
			var v = d[vkey]
			if not (v is Vector3) or not (v as Vector3).is_finite():
				errors.append("Physics3D[%s]: '%s' is not a finite Vector3" % [tag, vkey])
	for fkey in ["cam_roll", "cam_fov_kick", "caster_cloak_whip", "caster_wind_gust", "enemy_cloak_whip", "enemy_wind_gust"]:
		if d.has(fkey):
			var f := float(d[fkey])
			if _is_bad_float(f):
				errors.append("Physics3D[%s]: '%s' is NaN/Inf" % [tag, fkey])


func _verify_physics3d(phys3d_script, lib, errors: Array[String]) -> Dictionary:
	var errs_before := errors.size()
	var checked := 0
	var field_types := 0
	var total_bounces := 0
	var cloth_verts := 0

	# 1. Run static verify_all(lib) across all 244 effects
	if not phys3d_script.has_method("verify_all"):
		errors.append("Physics3D: missing static func verify_all(lib)")
	else:
		var vres = phys3d_script.verify_all(lib)
		if not (vres is Dictionary):
			errors.append("Physics3D: verify_all(lib) did not return a Dictionary")
		else:
			var vd: Dictionary = vres
			checked = int(vd.get("checked", 0))
			field_types = int(vd.get("field_types", 0))
			total_bounces = int(vd.get("total_bounces", 0))
			cloth_verts = int(vd.get("cloth_verts", 0))
			if not bool(vd.get("ok", false)):
				var verrs = vd.get("errors", [])
				if verrs is Array and not (verrs as Array).is_empty():
					for ve in (verrs as Array).slice(0, 20):
						errors.append("Physics3D: %s" % str(ve))
				else:
					errors.append("Physics3D: verify_all(lib) returned ok=false")
			var all_n: int = lib.ids().size()
			if checked < all_n:
				errors.append("Physics3D: verify_all(lib) checked %d < %d effects" % [checked, all_n])

	# 2. Instantiate physics_3d.new(), attach to test arena, step 15 ticks, presample, detach cleanly
	var test_arena := Node3D.new()
	test_arena.name = "VerifyPhysicsArena"
	root.add_child(test_arena)

	var test_colliders := {
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [
			{"pos": Vector3(23.0, 0.0, 0.0), "radius": 0.85, "height": 5.5},
			{"pos": Vector3(-23.0, 0.0, 0.0), "radius": 0.85, "height": 5.5},
			{"pos": Vector3(0.0, 0.0, 23.0), "radius": 0.85, "height": 5.5},
			{"pos": Vector3(0.0, 0.0, -23.0), "radius": 0.85, "height": 5.5},
		],
		"braziers": [
			{"pos": Vector3(7.42, 0.0, 7.42), "radius": 0.65, "height": 1.6},
			{"pos": Vector3(-7.42, 0.0, 7.42), "radius": 0.65, "height": 1.6},
			{"pos": Vector3(7.42, 0.0, -7.42), "radius": 0.65, "height": 1.6},
			{"pos": Vector3(-7.42, 0.0, -7.42), "radius": 0.65, "height": 1.6},
		],
	}

	var phys = phys3d_script.new()
	if phys == null:
		errors.append("Physics3D: physics_3d.new() returned null")
	else:
		phys.attach_to_arena(test_arena, test_colliders)
		phys.set_enabled(false)
		if phys.is_enabled():
			errors.append("Physics3D: set_enabled(false) did not update is_enabled()")
		phys.set_enabled(true)
		if not phys.is_enabled():
			errors.append("Physics3D: set_enabled(true) did not update is_enabled()")

		var all_ids = lib.ids()
		var sample_id := "explosions/small-explosion"
		if not all_ids.has(sample_id) and not all_ids.is_empty():
			sample_id = str(all_ids[0])
		var sample_meta: Dictionary = lib.meta_of(sample_id)
		var sample_dur := maxf(0.1, float(sample_meta.get("duration", 1.0)))
		var sample_hit := float(sample_meta.get("hit_time", -1.0))

		phys.reset_for_effect(sample_id, sample_meta, 101, Vector3.ZERO, false)
		var dt := 1.0 / 60.0
		for tick in 15:
			var t_fx := float(tick + 1) * dt
			var caster_info := {
				"pos": Vector3(0.15 * sin(t_fx * 8.0), 0.0, 0.0),
				"vel": Vector3(1.2 * cos(t_fx * 8.0), 0.0, 0.0),
				"yaw": 0.0,
				"radius": 0.45,
				"height": 1.85,
				"blade_base": Vector3(0.35, 0.95, 0.25),
				"blade_tip": Vector3(1.25, 1.45, 0.15),
				"active": true,
			}
			var enemy_info := {
				"pos": Vector3(3.2, 0.0, 0.0),
				"vel": Vector3.ZERO,
				"yaw": PI,
				"radius": 0.45,
				"height": 1.85,
				"blade_base": Vector3(2.85, 0.95, -0.25),
				"blade_tip": Vector3(1.95, 1.45, -0.15),
				"active": true,
			}
			var sres = phys.step(dt, t_fx, caster_info, enemy_info, false)
			_verify_phys_step_dict_finite("step:%d" % tick, sres, errors)
		_verify_node_tree_transforms_finite("after_step", test_arena, errors)

		var t_pre := sample_hit if sample_hit > 0.0 else sample_dur * 0.42
		var pres = phys.presample_to(sample_id, sample_meta, 101, Vector3.ZERO, t_pre)
		_verify_phys_step_dict_finite("presample_to", pres, errors)
		var st = phys.get_stats()
		if not (st is Dictionary):
			errors.append("Physics3D: get_stats() did not return Dictionary")
		else:
			var std: Dictionary = st
			if int(std.get("cloth_verts", 0)) > cloth_verts:
				cloth_verts = int(std.get("cloth_verts", 0))
		_verify_node_tree_transforms_finite("after_presample", test_arena, errors)

		phys.detach_and_free()
		if test_arena.get_child_count() != 0:
			errors.append("Physics3D: detach_and_free() left %d child node(s) attached to test_arena" % test_arena.get_child_count())

	root.remove_child(test_arena)
	test_arena.free()

	var ok := (errors.size() == errs_before)
	if ok:
		print("PHYSICS3D_OK checked=%d fields=%d bounces=%d cloth_verts=%d" % [checked, field_types, total_bounces, cloth_verts])
	return {
		"present": true,
		"ok": ok,
		"checked": checked,
		"field_types": field_types,
		"bounces": total_bounces,
		"cloth_verts": cloth_verts,
	}


func _verify_floor_bounce(tag: String, sim, compiled_map: Dictionary, durations: Dictionary, cam: Vector3, errors: Array[String]) -> bool:
	var errs_before := errors.size()
	var bounce_ids: Array[String] = []
	for cand in ["explosions/small-explosion", "moves/ground-pound", "moves/earth-stomp", "impacts/parry"]:
		if compiled_map.has(cand):
			bounce_ids.append(cand)
	if bounce_ids.is_empty():
		return true

	var cap := 512
	var b0 := PackedFloat32Array(); b0.resize(cap * S.INSTANCE_STRIDE)
	var b1 := PackedFloat32Array(); b1.resize(cap * S.INSTANCE_STRIDE)
	var b2 := PackedFloat32Array(); b2.resize(cap * S.INSTANCE_STRIDE)
	var b3 := PackedFloat32Array(); b3.resize(cap * S.INSTANCE_STRIDE)
	var b4 := PackedFloat32Array(); b4.resize(cap * S.INSTANCE_STRIDE)
	var b5 := PackedFloat32Array(); b5.resize(cap * S.INSTANCE_STRIDE)
	var b6 := PackedFloat32Array(); b6.resize(cap * S.INSTANCE_STRIDE)
	var lights := PackedFloat32Array(); lights.resize(S.MAX_LIGHTS * S.LIGHT_STRIDE + 1)
	var counts := PackedInt32Array(); counts.resize(S.BATCH_COUNT + 1)
	var empty_pal := PackedFloat32Array()
	var bufs := [b0, b1, b2, b3, b4, b5, b6]
	var check_batches := [S.BATCH_PARTICLE_ADD, S.BATCH_PARTICLE_ALPHA, S.BATCH_SHELL_SOLID]
	var bounce_fracs := [0.25, 0.55, 0.85]

	sim.clear_recipes()
	var rid := 0
	var total_checked_prims := 0
	for id in bounce_ids:
		sim.register_recipe(rid, compiled_map[id])
		var dur: float = float(durations[id])
		var h: int = sim.spawn_instance(rid, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)
		if h < 0:
			errors.append("%s [%s floor_bounce]: spawn_instance failed" % [id, tag])
			rid += 1
			continue
		for frac in bounce_fracs:
			sim.set_instance_time(h, dur * float(frac), true)
			sim.step_and_pack(0.0, cam.x, cam.y, cam.z, b0, b1, b2, b3, b4, b5, b6, lights, counts)
			for bi in check_batches:
				var c := counts[bi]
				if c < 0 or c > cap:
					errors.append("%s [%s floor_bounce]: invalid batch %d count %d" % [id, tag, bi, c])
					break
				var buf: PackedFloat32Array = bufs[bi]
				var bad := _check_buf_finite(buf, c * S.INSTANCE_STRIDE)
				if bad >= 0:
					errors.append("%s [%s floor_bounce]: NaN/Inf in batch %d float %d at frac=%.2f" % [id, tag, bi, bad, float(frac)])
					break
				for si in c:
					var y := buf[si * S.INSTANCE_STRIDE + 7]
					total_checked_prims += 1
					if y < -0.6:
						errors.append("%s [%s floor_bounce]: underground clipping y=%.3f < -0.6 in batch %d at frac=%.2f" % [id, tag, y, bi, float(frac)])
						break
		sim.despawn_instance(h)
		rid += 1
	sim.clear_instances()

	if total_checked_prims <= 0:
		errors.append("[%s floor_bounce]: checked 0 particle/solid primitives across %d effects" % [tag, bounce_ids.size()])
	return errors.size() == errs_before


func _col_sim_snapshot(sim, cap: int, cam: Vector3, tag: String, errors: Array[String]) -> Dictionary:
	var b0 := PackedFloat32Array(); b0.resize(cap * S.INSTANCE_STRIDE)
	var b1 := PackedFloat32Array(); b1.resize(cap * S.INSTANCE_STRIDE)
	var b2 := PackedFloat32Array(); b2.resize(cap * S.INSTANCE_STRIDE)
	var b3 := PackedFloat32Array(); b3.resize(cap * S.INSTANCE_STRIDE)
	var b4 := PackedFloat32Array(); b4.resize(cap * S.INSTANCE_STRIDE)
	var b5 := PackedFloat32Array(); b5.resize(cap * S.INSTANCE_STRIDE)
	var b6 := PackedFloat32Array(); b6.resize(cap * S.INSTANCE_STRIDE)
	var lights := PackedFloat32Array(); lights.resize(S.MAX_LIGHTS * S.LIGHT_STRIDE + 1)
	var counts := PackedInt32Array(); counts.resize(S.BATCH_COUNT + 1)
	var bufs := [b0, b1, b2, b3, b4, b5, b6]
	sim.step_and_pack(0.0, cam.x, cam.y, cam.z, b0, b1, b2, b3, b4, b5, b6, lights, counts)
	var total := 0
	for bi in S.BATCH_COUNT:
		var c := counts[bi]
		if c < 0 or c > cap:
			errors.append("Collision3D[%s]: invalid batch %d count %d" % [tag, bi, c])
			continue
		total += c
		var bad := _check_buf_finite(bufs[bi], c * S.INSTANCE_STRIDE)
		if bad >= 0:
			errors.append("Collision3D[%s]: NaN/Inf in batch %d float %d" % [tag, bi, bad])
	var lbad := _check_buf_finite(lights, lights.size())
	if lbad >= 0:
		errors.append("Collision3D[%s]: NaN/Inf in lights float %d" % [tag, lbad])
	return {"bufs": bufs, "counts": counts, "total": total}


func _verify_collision3d(scene_root, lib, sim_gd, sim_native, compiled_map: Dictionary, durations: Dictionary, errors: Array[String]) -> Dictionary:
	var errs_before := errors.size()
	var math_checks := 0
	var contacts_total := 0
	var debris_pairs_total := 0
	var weapon_contacts_total := 0
	var shatters_total := 0
	var gd_deflected := 0
	var nat_deflected := 0
	var gd_max_deflect := 0.0
	var nat_max_deflect := 0.0
	var parity_prim_pct := 0.0
	var parity_median_m := 0.0
	var max_restore_err := 0.0

	# ------------------------------------------------------------------
	# Check A — Physics3D Collision Math Unit Tests
	# ------------------------------------------------------------------
	var phys3d_script = load(PHYSICS3D_PATH) if ResourceLoader.exists(PHYSICS3D_PATH) else null
	if phys3d_script == null:
		errors.append("Collision3D[A]: failed to load %s" % PHYSICS3D_PATH)
	elif not phys3d_script.has_method("verify_collision_math"):
		errors.append("Collision3D[A]: missing static func verify_collision_math()")
	else:
		var mres = phys3d_script.verify_collision_math()
		if not (mres is Dictionary):
			errors.append("Collision3D[A]: verify_collision_math() did not return Dictionary")
		else:
			var md: Dictionary = mres
			math_checks = int(md.get("checks", 0))
			if math_checks < 5:
				errors.append("Collision3D[A]: verify_collision_math() ran only %d < 5 checks" % math_checks)
			if not bool(md.get("ok", false)):
				var merrs = md.get("errors", [])
				if merrs is Array and not (merrs as Array).is_empty():
					for me in (merrs as Array).slice(0, 20):
						errors.append("Collision3D[A]: %s" % str(me))
				else:
					errors.append("Collision3D[A]: verify_collision_math() returned ok=false")

	# ------------------------------------------------------------------
	# Check B — Live Multi-Collider Arena Simulation (45 ticks x 3 FX)
	# ------------------------------------------------------------------
	if phys3d_script != null:
		var test_arena := Node3D.new()
		test_arena.name = "VerifyCollisionArena"
		scene_root.add_child(test_arena)

		var full_colliders := {
			"floor_y": 0.0,
			"arena_radius": 30.0,
			"pillars": [
				{"pos": Vector3(5.2, 0.0, 2.2), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.22, 0.44, 1.22), "yaw": 0.25},
				{"pos": Vector3(-5.2, 0.0, 2.2), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.22, 0.44, 1.22), "yaw": -0.25},
				{"pos": Vector3(5.2, 0.0, -2.2), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.22, 0.44, 1.22), "yaw": -0.25},
				{"pos": Vector3(-5.2, 0.0, -2.2), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.22, 0.44, 1.22), "yaw": 0.25},
			],
			"braziers": [
				{"pos": Vector3(3.1, 0.0, 2.1), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
				{"pos": Vector3(-3.1, 0.0, 2.1), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
				{"pos": Vector3(3.1, 0.0, -2.1), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
				{"pos": Vector3(-3.1, 0.0, -2.1), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
			],
			"drums": [
				{"a": Vector3(3.4, 0.45, -1.2), "b": Vector3(4.8, 0.45, -0.4), "radius": 0.45},
				{"a": Vector3(-3.4, 0.45, -1.2), "b": Vector3(-4.8, 0.45, -0.4), "radius": 0.45},
			],
			"boxes": [
				{"pos": Vector3(0.0, 0.35, 3.2), "half": Vector3(1.15, 0.35, 0.65), "yaw": 0.18},
				{"pos": Vector3(0.0, 0.35, -3.2), "half": Vector3(1.15, 0.35, 0.65), "yaw": -0.18},
				{"pos": Vector3(30.4, 0.42, 0.0), "half": Vector3(0.62, 0.42, 3.1), "yaw": 0.0},
				{"pos": Vector3(-30.4, 0.42, 0.0), "half": Vector3(0.62, 0.42, 3.1), "yaw": PI},
			],
		}

		var phys = phys3d_script.new()
		if phys == null:
			errors.append("Collision3D[B]: physics_3d.new() returned null")
		else:
			phys.attach_to_arena(test_arena, full_colliders)
			var all_ids = lib.ids()
			var live_fx: Array[String] = []
			for cand in ["explosions/small-explosion", "moves/earth-stomp", "impacts/parry"]:
				if all_ids.has(cand):
					live_fx.append(cand)
			if live_fx.is_empty() and not all_ids.is_empty():
				live_fx.append(str(all_ids[0]))

			var dt := 1.0 / 60.0
			for fx_idx in live_fx.size():
				var fx_id: String = live_fx[fx_idx]
				var fx_meta: Dictionary = lib.meta_of(fx_id)
				phys.reset_for_effect(fx_id, fx_meta, 700 + fx_idx, Vector3.ZERO, false)

				var prev_cb := Vector3(0.55, 1.05, 0.35)
				var prev_ct := Vector3(1.65, 1.35, 0.35)
				var prev_eb := Vector3(2.35, 1.05, -0.35)
				var prev_et := Vector3(1.25, 1.25, -0.35)

				for tick in 45:
					var t_fx := float(tick + 1) * dt
					var phase := float(tick) / 44.0
					# Sweep caster blade across enemy blade and Gothic Heater Shield for real geometric contacts
					var swing_z := lerpf(0.65, -0.65, phase)
					var clash_x := 1.85 if fx_id == "impacts/parry" else 1.55
					var c_pos := Vector3(0.25 * sin(t_fx * 5.0), 0.0, 0.0)
					var c_vel := Vector3(1.25 * cos(t_fx * 5.0), 0.0, 0.0)
					var c_bb := Vector3(0.65, 1.05, swing_z * 0.45)
					var c_bt := Vector3(clash_x + 0.30 * sin(phase * PI), 1.12 + 0.12 * cos(phase * TAU), swing_z)

					var e_pos := Vector3(2.55, 0.0, 0.0)
					var e_vel := Vector3(-0.35 * sin(t_fx * 4.0), 0.0, 0.0)
					var e_swing_z := lerpf(-0.55, 0.55, phase)
					var e_bb := Vector3(2.25, 1.08, e_swing_z * 0.40)
					var e_bt := Vector3(1.42, 1.12, e_swing_z)

					var caster_info := {
						"pos": c_pos,
						"vel": c_vel,
						"yaw": 0.0,
						"radius": 0.45,
						"height": 1.85,
						"helm_pos": c_pos + Vector3(0.0, 1.66, 0.0),
						"helm_rad": 0.24,
						"blade_base": c_bb,
						"blade_tip": c_bt,
						"prev_blade_base": prev_cb if tick > 0 else c_bb,
						"prev_blade_tip": prev_ct if tick > 0 else c_bt,
						"shield_active": false,
						"active": true,
					}
					var enemy_info := {
						"pos": e_pos,
						"vel": e_vel,
						"yaw": PI,
						"radius": 0.45,
						"height": 1.85,
						"helm_pos": e_pos + Vector3(0.0, 1.66, 0.0),
						"helm_rad": 0.24,
						"blade_base": e_bb,
						"blade_tip": e_bt,
						"prev_blade_base": prev_eb if tick > 0 else e_bb,
						"prev_blade_tip": prev_et if tick > 0 else e_bt,
						"shield_active": true,
						"shield_pos": Vector3(1.98, 1.10, -0.08),
						"shield_normal": Vector3(-1.0, 0.0, 0.0),
						"shield_right": Vector3(0.0, 0.0, 1.0),
						"shield_up": Vector3(0.0, 1.0, 0.0),
						"shield_half": Vector3(0.32, 0.44, 0.08),
						"active": true,
					}
					prev_cb = c_bb
					prev_ct = c_bt
					prev_eb = e_bb
					prev_et = e_bt

					var sres = phys.step(dt, t_fx, caster_info, enemy_info, false)
					_verify_phys_step_dict_finite("colB:%s:%d" % [fx_id, tick], sres, errors)
					if sres is Dictionary:
						var sd: Dictionary = sres
						for stat_k in ["contacts_total", "debris_pairs_total", "weapon_contacts_total", "shatters_total", "active_marks"]:
							if not sd.has(stat_k):
								errors.append("Collision3D[B]: step() missing key '%s'" % stat_k)
								break
							elif int(sd[stat_k]) < 0:
								errors.append("Collision3D[B]: step() negative '%s'=%d" % [stat_k, int(sd[stat_k])])
								break

				_verify_node_tree_transforms_finite("colB:%s" % fx_id, test_arena, errors)
				var st = phys.get_stats()
				if not (st is Dictionary):
					errors.append("Collision3D[B]: get_stats() did not return Dictionary for %s" % fx_id)
				else:
					var std: Dictionary = st
					contacts_total += int(std.get("contacts_total", 0))
					debris_pairs_total += int(std.get("debris_pairs_total", 0))
					weapon_contacts_total += int(std.get("weapon_contacts_total", 0))
					shatters_total += int(std.get("shatters_total", 0))

			if contacts_total <= 0:
				errors.append("Collision3D[B]: expected contacts_total > 0 across 45-tick multi-collider sim, got %d" % contacts_total)
			if debris_pairs_total < 0:
				errors.append("Collision3D[B]: expected debris_pairs_total >= 0, got %d" % debris_pairs_total)
			if weapon_contacts_total <= 0:
				errors.append("Collision3D[B]: expected weapon_contacts_total > 0 on clash/shield sweep, got %d" % weapon_contacts_total)

			phys.detach_and_free()
			if test_arena.get_child_count() != 0:
				errors.append("Collision3D[B]: detach_and_free() leaked %d child node(s)" % test_arena.get_child_count())

		scene_root.remove_child(test_arena)
		test_arena.free()

	# ------------------------------------------------------------------
	# Check C — 1:1 GD<->Native Analytical Collider Deflection Parity
	# ------------------------------------------------------------------
	var col_fx_ids: Array[String] = []
	for cand in ["fire/fireball", "explosions/small-explosion", "moves/earth-stomp", "ice/frost-nova", "melee/sword-slash"]:
		if compiled_map.has(cand):
			col_fx_ids.append(cand)

	if not col_fx_ids.is_empty():
		var col_buf := PackedFloat32Array([
			# Type 1: Enemy Knight capsule at (2.4, 0..1.85, 0)
			1.0, 2.4, 0.0, 0.0, 1.85, 0.45, 0.62, 1.0,
			# Type 2: Enemy Shield disc at (1.95, 1.1, 0) normal (-1, 0, 0) radius 0.55
			2.0, 1.95, 1.1, 0.0, -1.0, 0.0, 0.0, 0.55,
			# Type 1: Brazier at (3.0, 0..1.6, 1.5)
			1.0, 3.0, 0.0, 1.5, 1.6, 0.55, 0.55, 2.0,
			# Type 3: Arena outer curb r = 28.8
			3.0, 0.0, 0.0, 0.0, 2.5, 28.8, 0.45, 0.0,
		])

		if sim_gd == null:
			errors.append("Collision3D[C]: sim_gd is null")
		elif not sim_gd.has_method("set_colliders") or not sim_gd.has_method("clear_colliders"):
			errors.append("Collision3D[C]: sim_gd missing set_colliders/clear_colliders")
		if sim_native != null and (not sim_native.has_method("set_colliders") or not sim_native.has_method("clear_colliders")):
			errors.append("Collision3D[C]: sim_native missing set_colliders/clear_colliders")

		if sim_gd != null and sim_gd.has_method("set_colliders") and sim_gd.has_method("clear_colliders"):
			var has_nat_col: bool = sim_native != null and sim_native.has_method("set_colliders") and sim_native.has_method("clear_colliders")
			var cap := 512
			var cam := Vector3(0.0, 3.0, 6.0)
			var empty_pal := PackedFloat32Array()
			var col_fracs := [0.22, 0.42, 0.62, 0.82]
			var check_batches := [S.BATCH_PARTICLE_ADD, S.BATCH_PARTICLE_ALPHA, S.BATCH_SHELL_SOLID]

			sim_gd.clear_recipes()
			sim_gd.clear_instances()
			sim_gd.clear_colliders()
			if has_nat_col:
				sim_native.clear_recipes()
				sim_native.clear_instances()
				sim_native.clear_colliders()

			var gd_col_total_prims := 0
			var nat_col_total_prims := 0
			var parity_dists: Array[float] = []

			for rid in col_fx_ids.size():
				var fx_id: String = col_fx_ids[rid]
				var bc: PackedFloat32Array = compiled_map[fx_id]
				var dur: float = float(durations[fx_id])
				sim_gd.register_recipe(rid, bc)
				var h_gd: int = sim_gd.spawn_instance(rid, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)
				var h_nat := -1
				if has_nat_col:
					sim_native.register_recipe(rid, bc)
					h_nat = sim_native.spawn_instance(rid, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)

				for frac in col_fracs:
					var t_s := dur * float(frac)

					# 1) Uncollided baseline
					sim_gd.clear_colliders()
					sim_gd.set_instance_time(h_gd, t_s, true)
					var gd_base := _col_sim_snapshot(sim_gd, cap, cam, "gd_base:%s:%.2f" % [fx_id, float(frac)], errors)

					var nat_base: Dictionary = {}
					if has_nat_col:
						sim_native.clear_colliders()
						sim_native.set_instance_time(h_nat, t_s, true)
						nat_base = _col_sim_snapshot(sim_native, cap, cam, "nat_base:%s:%.2f" % [fx_id, float(frac)], errors)

					# 2) With colliders active
					sim_gd.set_colliders(col_buf)
					sim_gd.set_instance_time(h_gd, t_s, true)
					var gd_col := _col_sim_snapshot(sim_gd, cap, cam, "gd_col:%s:%.2f" % [fx_id, float(frac)], errors)
					gd_col_total_prims += int(gd_col["total"])

					# Measure GD deflection delta vs baseline
					for bi in check_batches:
						var c_b: int = gd_base["counts"][bi]
						var c_c: int = gd_col["counts"][bi]
						var buf_b: PackedFloat32Array = gd_base["bufs"][bi]
						var buf_c: PackedFloat32Array = gd_col["bufs"][bi]
						for si in mini(c_b, c_c):
							var o := si * S.INSTANCE_STRIDE
							var p_b := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
							var p_c := Vector3(buf_c[o + 3], buf_c[o + 7], buf_c[o + 11])
							var d := p_b.distance_to(p_c)
							if d > 0.005:
								gd_deflected += 1
							if d > gd_max_deflect:
								gd_max_deflect = d

					var nat_col: Dictionary = {}
					if has_nat_col:
						sim_native.set_colliders(col_buf)
						sim_native.set_instance_time(h_nat, t_s, true)
						nat_col = _col_sim_snapshot(sim_native, cap, cam, "nat_col:%s:%.2f" % [fx_id, float(frac)], errors)
						nat_col_total_prims += int(nat_col["total"])

						# Measure Native deflection delta vs baseline
						for bi in check_batches:
							var c_b: int = nat_base["counts"][bi]
							var c_c: int = nat_col["counts"][bi]
							var buf_b: PackedFloat32Array = nat_base["bufs"][bi]
							var buf_c: PackedFloat32Array = nat_col["bufs"][bi]
							for si in mini(c_b, c_c):
								var o := si * S.INSTANCE_STRIDE
								var p_b := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
								var p_c := Vector3(buf_c[o + 3], buf_c[o + 7], buf_c[o + 11])
								var d := p_b.distance_to(p_c)
								if d > 0.005:
									nat_deflected += 1
								if d > nat_max_deflect:
									nat_max_deflect = d

						# Measure GD<->Native 3D position parity WITH colliders active
						for bi in S.BATCH_COUNT:
							var cg: int = gd_col["counts"][bi]
							var cn: int = nat_col["counts"][bi]
							var bufg: PackedFloat32Array = gd_col["bufs"][bi]
							var bufn: PackedFloat32Array = nat_col["bufs"][bi]
							for si in mini(cg, cn):
								var o := si * S.INSTANCE_STRIDE
								var pg := Vector3(bufg[o + 3], bufg[o + 7], bufg[o + 11])
								var pn := Vector3(bufn[o + 3], bufn[o + 7], bufn[o + 11])
								parity_dists.append(pg.distance_to(pn))

					# 3) Verify clear_colliders() restores uncollided behavior cleanly
					sim_gd.clear_colliders()
					sim_gd.set_instance_time(h_gd, t_s, true)
					var gd_rest := _col_sim_snapshot(sim_gd, cap, cam, "gd_rest:%s:%.2f" % [fx_id, float(frac)], errors)
					for bi in S.BATCH_COUNT:
						var c_b: int = gd_base["counts"][bi]
						var c_r: int = gd_rest["counts"][bi]
						if c_b != c_r:
							errors.append("Collision3D[C]: sim_gd clear_colliders() count mismatch on %s b%d (%d != %d)" % [fx_id, bi, c_r, c_b])
							break
						var buf_b: PackedFloat32Array = gd_base["bufs"][bi]
						var buf_r: PackedFloat32Array = gd_rest["bufs"][bi]
						for si in c_b:
							var o := si * S.INSTANCE_STRIDE
							var pb := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
							var pr := Vector3(buf_r[o + 3], buf_r[o + 7], buf_r[o + 11])
							var re := pb.distance_to(pr)
							if re > max_restore_err:
								max_restore_err = re

					if has_nat_col:
						sim_native.clear_colliders()
						sim_native.set_instance_time(h_nat, t_s, true)
						var nat_rest := _col_sim_snapshot(sim_native, cap, cam, "nat_rest:%s:%.2f" % [fx_id, float(frac)], errors)
						for bi in S.BATCH_COUNT:
							var c_b: int = nat_base["counts"][bi]
							var c_r: int = nat_rest["counts"][bi]
							if c_b != c_r:
								errors.append("Collision3D[C]: sim_native clear_colliders() count mismatch on %s b%d (%d != %d)" % [fx_id, bi, c_r, c_b])
								break
							var buf_b: PackedFloat32Array = nat_base["bufs"][bi]
							var buf_r: PackedFloat32Array = nat_rest["bufs"][bi]
							for si in c_b:
								var o := si * S.INSTANCE_STRIDE
								var pb := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
								var pr := Vector3(buf_r[o + 3], buf_r[o + 7], buf_r[o + 11])
								var re := pb.distance_to(pr)
								if re > max_restore_err:
									max_restore_err = re

				sim_gd.despawn_instance(h_gd)
				if has_nat_col and h_nat >= 0:
					sim_native.despawn_instance(h_nat)

			sim_gd.clear_instances()
			sim_gd.clear_colliders()
			if has_nat_col:
				sim_native.clear_instances()
				sim_native.clear_colliders()

			if gd_deflected <= 0 or gd_max_deflect < 0.01:
				errors.append("Collision3D[C]: sim_gd showed no collider deflection (count=%d max=%.4fm)" % [gd_deflected, gd_max_deflect])
			if has_nat_col and (nat_deflected <= 0 or nat_max_deflect < 0.01):
				errors.append("Collision3D[C]: sim_native showed no collider deflection (count=%d max=%.4fm)" % [nat_deflected, nat_max_deflect])
			if max_restore_err > 0.001:
				errors.append("Collision3D[C]: clear_colliders() failed to restore baseline (max_err=%.5fm)" % max_restore_err)

			if has_nat_col:
				var denom := float(maxi(1, maxi(gd_col_total_prims, nat_col_total_prims)))
				parity_prim_pct = absf(float(gd_col_total_prims - nat_col_total_prims)) / denom * 100.0
				if parity_prim_pct >= 0.5:
					errors.append("Collision3D[C]: GD<->Native collided prim count diff %.3f%% >= 0.5%% (gd=%d nat=%d)" % [parity_prim_pct, gd_col_total_prims, nat_col_total_prims])
				if not parity_dists.is_empty():
					parity_dists.sort()
					parity_median_m = parity_dists[parity_dists.size() / 2]
					if parity_median_m >= 0.01:
						errors.append("Collision3D[C]: GD<->Native collided median 3D pos diff %.5fm >= 0.01m" % parity_median_m)

	var ok := (errors.size() == errs_before)
	if ok:
		print("COLLISION3D_OK math_checks=%d contacts=%d pairs=%d weapon=%d shatters=%d gd_deflect=%d nat_deflect=%d parity_prim=%.3f%% parity_med=%.5fm restore_err=%.5fm" % [
			math_checks,
			contacts_total,
			debris_pairs_total,
			weapon_contacts_total,
			shatters_total,
			gd_deflected,
			nat_deflected,
			parity_prim_pct,
			parity_median_m,
			max_restore_err,
		])
	return {
		"ok": ok,
		"math_checks": math_checks,
		"contacts_total": contacts_total,
		"debris_pairs_total": debris_pairs_total,
		"weapon_contacts_total": weapon_contacts_total,
		"shatters_total": shatters_total,
		"gd_deflected": gd_deflected,
		"nat_deflected": nat_deflected,
		"parity_prim_pct": parity_prim_pct,
		"parity_median_m": parity_median_m,
		"max_restore_err": max_restore_err,
	}


func _verify_intel3d(scene_root, intel3d_script, lib, sim_gd, sim_native, compiled_map: Dictionary, durations: Dictionary, errors: Array[String]) -> Dictionary:
	var errs_before := errors.size()
	var checked := 0
	var profiles := 0
	var math_checks := 0
	var max_agents := 0
	var total_neighbors := 0
	var total_evasions := 0
	var total_hits := 0
	var gd_steered := 0
	var nat_steered := 0
	var gd_max_disp := 0.0
	var nat_max_disp := 0.0
	var parity_prim_pct := 0.0
	var parity_median_m := 0.0
	var max_restore_err := 0.0
	var live_profiles_seen: Dictionary = {}

	# ------------------------------------------------------------------
	# Check A — ParticleIntel3D Static & Math Unit Tests
	# ------------------------------------------------------------------
	if intel3d_script == null:
		errors.append("Intel3D[A]: particle_intel_3d.gd script is null")
	else:
		if not intel3d_script.has_method("verify_all"):
			errors.append("Intel3D[A]: missing static func verify_all(lib)")
		else:
			var vres = intel3d_script.verify_all(lib)
			if not (vres is Dictionary):
				errors.append("Intel3D[A]: verify_all(lib) did not return Dictionary")
			else:
				var vd: Dictionary = vres
				checked = int(vd.get("checked", 0))
				profiles = int(vd.get("profiles", 0))
				if not bool(vd.get("ok", false)):
					var verrs = vd.get("errors", [])
					if verrs is Array and not (verrs as Array).is_empty():
						for ve in (verrs as Array).slice(0, 20):
							errors.append("Intel3D[A]: %s" % str(ve))
					else:
						errors.append("Intel3D[A]: verify_all(lib) returned ok=false")
				var all_n: int = lib.ids().size()
				if checked < maxi(244, all_n):
					errors.append("Intel3D[A]: verify_all(lib) checked %d < %d" % [checked, maxi(244, all_n)])
				if profiles < 9:
					errors.append("Intel3D[A]: verify_all(lib) covered %d < 9 profiles" % profiles)

		if not intel3d_script.has_method("verify_intel_math"):
			errors.append("Intel3D[A]: missing static func verify_intel_math()")
		else:
			var mres = intel3d_script.verify_intel_math()
			if not (mres is Dictionary):
				errors.append("Intel3D[A]: verify_intel_math() did not return Dictionary")
			else:
				var md: Dictionary = mres
				math_checks = int(md.get("checks", 0))
				if math_checks < 9:
					errors.append("Intel3D[A]: verify_intel_math() ran only %d < 9 checks" % math_checks)
				if not bool(md.get("ok", false)):
					var merrs = md.get("errors", [])
					if merrs is Array and not (merrs as Array).is_empty():
						for me in (merrs as Array).slice(0, 20):
							errors.append("Intel3D[A]: %s" % str(me))
					else:
						errors.append("Intel3D[A]: verify_intel_math() returned ok=false")

		if not intel3d_script.has_method("pack_intel_state"):
			errors.append("Intel3D[A]: missing static func pack_intel_state()")
		else:
			var empty_buf: PackedFloat32Array = intel3d_script.pack_intel_state(true, 1, {}, {}, 1.0, 0.5, 15)
			if empty_buf.size() != 24:
				errors.append("Intel3D[A]: pack_intel_state({}, {}) returned size %d != 24" % empty_buf.size())
			else:
				var bad_p := _check_buf_finite(empty_buf, 24)
				if bad_p >= 0:
					errors.append("Intel3D[A]: pack_intel_state({}, {}) produced NaN/Inf at float %d" % bad_p)

	# ------------------------------------------------------------------
	# Check B — Live Multi-Profile Swarm Arena Simulation (45 ticks x >=4 profiles)
	# ------------------------------------------------------------------
	if intel3d_script != null:
		var test_arena := Node3D.new()
		test_arena.name = "VerifyIntelArena"
		scene_root.add_child(test_arena)

		var full_colliders := {
			"floor_y": 0.0,
			"arena_radius": 30.0,
			"pillars": [
				{"pos": Vector3(2.1, 0.0, 1.3), "radius": 0.65, "height": 5.5, "plinth_half": Vector3(0.95, 0.44, 0.95), "yaw": 0.2},
				{"pos": Vector3(-3.8, 0.0, 2.0), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.22, 0.44, 1.22), "yaw": -0.25},
				{"pos": Vector3(4.2, 0.0, -1.8), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.22, 0.44, 1.22), "yaw": -0.25},
				{"pos": Vector3(-4.2, 0.0, -2.0), "radius": 0.85, "height": 5.5, "plinth_half": Vector3(1.22, 0.44, 1.22), "yaw": 0.25},
			],
			"braziers": [
				{"pos": Vector3(1.8, 0.0, -1.4), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
				{"pos": Vector3(-2.6, 0.0, 1.8), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
				{"pos": Vector3(3.4, 0.0, 2.2), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
				{"pos": Vector3(-2.6, 0.0, -1.8), "radius": 0.52, "height": 1.65, "bowl_y": 1.38, "bowl_radius": 0.72, "is_brazier": true},
			],
			"drums": [
				{"a": Vector3(2.8, 0.45, -1.2), "b": Vector3(4.2, 0.45, -0.4), "radius": 0.45},
				{"a": Vector3(-3.0, 0.45, -1.2), "b": Vector3(-4.4, 0.45, -0.4), "radius": 0.45},
			],
			"boxes": [
				{"pos": Vector3(0.0, 0.35, 3.0), "half": Vector3(1.15, 0.35, 0.65), "yaw": 0.18},
				{"pos": Vector3(0.0, 0.35, -3.0), "half": Vector3(1.15, 0.35, 0.65), "yaw": -0.18},
				{"pos": Vector3(30.4, 0.42, 0.0), "half": Vector3(0.62, 0.42, 3.1), "yaw": 0.0},
				{"pos": Vector3(-30.4, 0.42, 0.0), "half": Vector3(0.62, 0.42, 3.1), "yaw": PI},
			],
		}

		var intel = intel3d_script.new()
		if intel == null:
			errors.append("Intel3D[B]: particle_intel_3d.new() returned null")
		else:
			intel.attach_to_arena(test_arena, full_colliders)

			intel.set_enabled(false)
			if intel.is_enabled():
				errors.append("Intel3D[B]: set_enabled(false) did not update is_enabled()")
			intel.set_enabled(true)
			if not intel.is_enabled():
				errors.append("Intel3D[B]: set_enabled(true) did not update is_enabled()")

			var all_ids = lib.ids()
			var live_fx: Array[String] = []
			for cand in ["fire/fireball", "lightning/chain-lightning", "melee/sword-slash", "ice/frost-nova", "moves/earth-stomp"]:
				if all_ids.has(cand):
					live_fx.append(cand)
			if live_fx.is_empty() and not all_ids.is_empty():
				live_fx.append(str(all_ids[0]))

			var dt := 1.0 / 60.0
			var required_stat_keys := [
				"profile_id", "profile_name", "active_agents", "active_links",
				"flocking_neighbors", "intercept_hits", "evasions_total",
				"state_gather", "state_hunt", "state_evade", "state_disperse",
			]

			for fx_idx in live_fx.size():
				var fx_id: String = live_fx[fx_idx]
				var fx_meta: Dictionary = lib.meta_of(fx_id)
				intel.reset_for_effect(fx_id, fx_meta, 900 + fx_idx, Vector3.ZERO, false)

				var prev_cb := Vector3(0.45, 1.05, 0.35)
				var prev_ct := Vector3(1.55, 1.30, 0.35)
				var prev_eb := Vector3(2.45, 1.05, -0.35)
				var prev_et := Vector3(1.45, 1.25, -0.35)

				for tick in 45:
					var t_fx := float(tick + 1) * dt
					var phase := float(tick) / 44.0
					var swing_z := lerpf(0.65, -0.65, phase)
					var c_pos := Vector3(0.20 * sin(t_fx * 4.5), 0.0, 0.0)
					var c_vel := Vector3(0.90 * cos(t_fx * 4.5), 0.0, 0.0)
					var c_bb := Vector3(0.55, 1.05, swing_z * 0.40)
					var c_bt := Vector3(1.65 + 0.25 * sin(phase * PI), 1.15 + 0.10 * cos(phase * TAU), swing_z)

					var e_pos := Vector3(2.75, 0.0, 0.35 * sin(t_fx * 3.0))
					var e_vel := Vector3(0.0, 0.0, 1.05 * cos(t_fx * 3.0))
					var e_bb := Vector3(2.35, 1.08, -swing_z * 0.35)
					var e_bt := Vector3(1.55, 1.12, -swing_z * 0.70)

					var caster_info := {
						"pos": c_pos,
						"vel": c_vel,
						"yaw": 0.0,
						"radius": 0.45,
						"height": 1.85,
						"blade_base": c_bb,
						"blade_tip": c_bt,
						"prev_blade_base": prev_cb if tick > 0 else c_bb,
						"prev_blade_tip": prev_ct if tick > 0 else c_bt,
						"shield_active": false,
						"active": true,
					}
					var enemy_info := {
						"pos": e_pos,
						"vel": e_vel,
						"yaw": PI,
						"radius": 0.45,
						"height": 1.85,
						"blade_base": e_bb,
						"blade_tip": e_bt,
						"prev_blade_base": prev_eb if tick > 0 else e_bb,
						"prev_blade_tip": prev_et if tick > 0 else e_bt,
						"shield_active": true,
						"shield_pos": Vector3(2.15, 1.10, e_pos.z),
						"shield_normal": Vector3(-1.0, 0.0, 0.0),
						"shield_right": Vector3(0.0, 0.0, 1.0),
						"shield_up": Vector3(0.0, 1.0, 0.0),
						"shield_half": Vector3(0.32, 0.44, 0.08),
						"active": true,
					}
					prev_cb = c_bb
					prev_ct = c_bt
					prev_eb = e_bb
					prev_et = e_bt

					var sres = intel.step(dt, t_fx, caster_info, enemy_info, false)
					if not (sres is Dictionary):
						errors.append("Intel3D[B]: step() did not return Dictionary on %s:%d" % [fx_id, tick])
						break
					var sd: Dictionary = sres
					for sk in required_stat_keys:
						if not sd.has(sk):
							errors.append("Intel3D[B]: step() missing key '%s' on %s" % [sk, fx_id])
							break
						if sk != "profile_name" and int(sd[sk]) < 0:
							errors.append("Intel3D[B]: step() negative '%s'=%d on %s" % [sk, int(sd[sk]), fx_id])
							break
					var aa := int(sd.get("active_agents", 0))
					if aa > max_agents:
						max_agents = aa
					total_neighbors += int(sd.get("flocking_neighbors", 0))

				_verify_node_tree_transforms_finite("intelB:%s" % fx_id, test_arena, errors)
				var st = intel.get_stats()
				if not (st is Dictionary):
					errors.append("Intel3D[B]: get_stats() did not return Dictionary for %s" % fx_id)
				else:
					var std: Dictionary = st
					live_profiles_seen[int(std.get("profile_id", -1))] = true
					total_evasions += int(std.get("evasions_total", 0))
					total_hits += int(std.get("intercept_hits", 0))

			if live_profiles_seen.size() < 4:
				errors.append("Intel3D[B]: expected >= 4 distinct profiles in live swarm test, got %d" % live_profiles_seen.size())
			if max_agents <= 0:
				errors.append("Intel3D[B]: expected active_agents > 0 across live swarm sim, got %d" % max_agents)
			if total_neighbors < 0:
				errors.append("Intel3D[B]: expected flocking_neighbors >= 0, got %d" % total_neighbors)
			if total_evasions <= 0 and total_hits <= 0:
				errors.append("Intel3D[B]: expected evasions_total > 0 or intercept_hits > 0, got evasions=%d hits=%d" % [total_evasions, total_hits])

			# Deterministic presample_to exact replay test
			var replay_id: String = live_fx[0]
			var replay_meta: Dictionary = lib.meta_of(replay_id)
			var replay_pose_cb := func(t_s: float) -> Dictionary:
				return {
					"caster": {
						"pos": Vector3(0.15 * sin(t_s * 4.0), 0.0, 0.0),
						"vel": Vector3(0.60 * cos(t_s * 4.0), 0.0, 0.0),
						"yaw": 0.0,
						"radius": 0.45,
						"height": 1.85,
						"blade_base": Vector3(0.55, 1.05, 0.2 * sin(t_s * 6.0)),
						"blade_tip": Vector3(1.55, 1.25, -0.3 * sin(t_s * 6.0)),
						"shield_active": false,
						"active": true,
					},
					"enemy": {
						"pos": Vector3(2.8, 0.0, 0.25 * sin(t_s * 3.0)),
						"vel": Vector3(0.0, 0.0, 0.75 * cos(t_s * 3.0)),
						"yaw": PI,
						"radius": 0.45,
						"height": 1.85,
						"blade_base": Vector3(2.4, 1.05, 0.0),
						"blade_tip": Vector3(1.6, 1.15, 0.0),
						"shield_active": true,
						"shield_pos": Vector3(2.2, 1.1, 0.25 * sin(t_s * 3.0)),
						"shield_normal": Vector3(-1.0, 0.0, 0.0),
						"shield_right": Vector3(0.0, 0.0, 1.0),
						"shield_up": Vector3(0.0, 1.0, 0.0),
						"shield_half": Vector3(0.32, 0.44, 0.08),
						"active": true,
					},
				}
			var rep1 = intel.presample_to(replay_id, replay_meta, 1337, Vector3.ZERO, 0.45, replay_pose_cb)
			var rep2 = intel.presample_to(replay_id, replay_meta, 1337, Vector3.ZERO, 0.45, replay_pose_cb)
			if not (rep1 is Dictionary) or not (rep2 is Dictionary):
				errors.append("Intel3D[B]: presample_to() did not return Dictionary")
			else:
				var r1: Dictionary = rep1
				var r2: Dictionary = rep2
				for sk in required_stat_keys:
					if r1.get(sk) != r2.get(sk):
						errors.append("Intel3D[B]: presample_to() non-deterministic on '%s' (%s != %s)" % [sk, str(r1.get(sk)), str(r2.get(sk))])
						break
			_verify_node_tree_transforms_finite("intelB:presample", test_arena, errors)

			intel.detach_and_free()
			if test_arena.get_child_count() != 0:
				errors.append("Intel3D[B]: detach_and_free() leaked %d child node(s)" % test_arena.get_child_count())

		scene_root.remove_child(test_arena)
		test_arena.free()

	# ------------------------------------------------------------------
	# Check C — 1:1 GD<->Native Analytical Particle Intelligence Steering Parity
	# ------------------------------------------------------------------
	var intel_fx_profiles := [
		["fire/fireball", 1],
		["melee/sword-slash", 3],
		["moves/earth-stomp", 5],
		["explosions/small-explosion", 6],
		["ice/frost-nova", 7],
	]
	var test_pairs: Array = []
	for pair in intel_fx_profiles:
		var cand: String = pair[0]
		if compiled_map.has(cand):
			test_pairs.append(pair)

	if not test_pairs.is_empty():
		var col_buf := PackedFloat32Array([
			# Type 1: Enemy Knight capsule at (2.8, 0..1.85, 0)
			1.0, 2.8, 0.0, 0.0, 1.85, 0.45, 0.62, 1.0,
			# Type 2: Enemy Shield disc at (2.15, 1.1, 0) normal (-1, 0, 0) radius 0.52
			2.0, 2.15, 1.1, 0.0, -1.0, 0.0, 0.0, 0.52,
			# Type 1: Brazier near flank at (2.2, 0..1.65, 1.4)
			1.0, 2.2, 0.0, 1.4, 1.65, 0.52, 0.55, 2.0,
			# Type 1: Pillar at (4.5, 0..5.5, -1.6)
			1.0, 4.5, 0.0, -1.6, 5.5, 0.85, 0.50, 0.0,
			# Type 3: Arena outer curb r = 28.8
			3.0, 0.0, 0.0, 0.0, 2.5, 28.8, 0.45, 0.0,
		])

		if sim_gd == null:
			errors.append("Intel3D[C]: sim_gd is null")
		elif not sim_gd.has_method("set_intel_state") or not sim_gd.has_method("clear_intel_state"):
			errors.append("Intel3D[C]: sim_gd missing set_intel_state/clear_intel_state")
		if sim_native != null and (not sim_native.has_method("set_intel_state") or not sim_native.has_method("clear_intel_state")):
			errors.append("Intel3D[C]: sim_native missing set_intel_state/clear_intel_state")

		if sim_gd != null and sim_gd.has_method("set_intel_state") and sim_gd.has_method("clear_intel_state"):
			var has_nat_intel: bool = sim_native != null and sim_native.has_method("set_intel_state") and sim_native.has_method("clear_intel_state")
			var cap := 512
			var cam := Vector3(0.0, 3.0, 6.0)
			var empty_pal := PackedFloat32Array()
			var intel_fracs := [0.22, 0.42, 0.62, 0.82]
			var check_batches := [S.BATCH_PARTICLE_ADD, S.BATCH_PARTICLE_ALPHA, S.BATCH_SHELL_SOLID]

			sim_gd.clear_recipes()
			sim_gd.clear_instances()
			sim_gd.clear_intel_state()
			if sim_gd.has_method("set_colliders"):
				sim_gd.set_colliders(col_buf)
			if has_nat_intel:
				sim_native.clear_recipes()
				sim_native.clear_instances()
				sim_native.clear_intel_state()
				if sim_native.has_method("set_colliders"):
					sim_native.set_colliders(col_buf)

			var gd_intel_total_prims := 0
			var nat_intel_total_prims := 0
			var parity_dists: Array[float] = []

			var c_info_c := {
				"pos": Vector3(0.0, 0.0, 0.0),
				"vel": Vector3(0.4, 0.0, 0.0),
				"blade_tip": Vector3(1.45, 1.25, 0.25),
				"prev_blade_tip": Vector3(1.15, 1.35, 0.65),
				"blade_vel": Vector3(4.5, -1.2, -6.0),
				"active": true,
			}
			var e_info_c := {
				"pos": Vector3(2.8, 0.0, 0.0),
				"vel": Vector3(-0.3, 0.0, 1.6),
				"shield_active": true,
				"shield_pos": Vector3(2.15, 1.1, 0.0),
				"active": true,
			}

			for rid in test_pairs.size():
				var fx_id: String = test_pairs[rid][0]
				var prof_id: int = int(test_pairs[rid][1])
				var bc: PackedFloat32Array = compiled_map[fx_id]
				var dur: float = float(durations[fx_id])

				sim_gd.register_recipe(rid, bc)
				var h_gd: int = sim_gd.spawn_instance(rid, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)
				var h_nat := -1
				if has_nat_intel:
					sim_native.register_recipe(rid, bc)
					h_nat = sim_native.spawn_instance(rid, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)

				for frac in intel_fracs:
					var f_val := float(frac)
					var t_s := dur * f_val
					var intel_buf: PackedFloat32Array
					if intel3d_script != null and intel3d_script.has_method("pack_intel_state"):
						intel_buf = intel3d_script.pack_intel_state(true, prof_id, c_info_c, e_info_c, 1.35, f_val, 15)
					else:
						intel_buf = PackedFloat32Array([
							1.0, float(prof_id),
							0.0, 1.1, 0.0,
							2.8, 1.15, 0.0,
							-0.3, 0.0, 1.6,
							1.45, 1.25, 0.25,
							4.5, -1.2, -6.0,
							2.15, 1.1, 0.0,
							1.0, 1.35, f_val, 15.0,
						])

					# 1) Unsteered baseline (clear_intel_state, colliders loaded)
					sim_gd.clear_intel_state()
					sim_gd.set_instance_time(h_gd, t_s, true)
					var gd_base := _col_sim_snapshot(sim_gd, cap, cam, "intel_gd_base:%s:%.2f" % [fx_id, f_val], errors)

					var nat_base: Dictionary = {}
					if has_nat_intel:
						sim_native.clear_intel_state()
						sim_native.set_instance_time(h_nat, t_s, true)
						nat_base = _col_sim_snapshot(sim_native, cap, cam, "intel_nat_base:%s:%.2f" % [fx_id, f_val], errors)

					# 2) With set_intel_state(buf) active
					sim_gd.set_intel_state(intel_buf)
					sim_gd.set_instance_time(h_gd, t_s, true)
					var gd_int := _col_sim_snapshot(sim_gd, cap, cam, "intel_gd_on:%s:p%d:%.2f" % [fx_id, prof_id, f_val], errors)
					gd_intel_total_prims += int(gd_int["total"])

					for bi in check_batches:
						var c_b: int = gd_base["counts"][bi]
						var c_i: int = gd_int["counts"][bi]
						var buf_b: PackedFloat32Array = gd_base["bufs"][bi]
						var buf_i: PackedFloat32Array = gd_int["bufs"][bi]
						for si in mini(c_b, c_i):
							var o := si * S.INSTANCE_STRIDE
							var p_b := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
							var p_i := Vector3(buf_i[o + 3], buf_i[o + 7], buf_i[o + 11])
							var d := p_b.distance_to(p_i)
							if d > 0.005:
								gd_steered += 1
							if d > gd_max_disp:
								gd_max_disp = d

					var nat_int: Dictionary = {}
					if has_nat_intel:
						sim_native.set_intel_state(intel_buf)
						sim_native.set_instance_time(h_nat, t_s, true)
						nat_int = _col_sim_snapshot(sim_native, cap, cam, "intel_nat_on:%s:p%d:%.2f" % [fx_id, prof_id, f_val], errors)
						nat_intel_total_prims += int(nat_int["total"])

						for bi in check_batches:
							var c_b: int = nat_base["counts"][bi]
							var c_i: int = nat_int["counts"][bi]
							var buf_b: PackedFloat32Array = nat_base["bufs"][bi]
							var buf_i: PackedFloat32Array = nat_int["bufs"][bi]
							for si in mini(c_b, c_i):
								var o := si * S.INSTANCE_STRIDE
								var p_b := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
								var p_i := Vector3(buf_i[o + 3], buf_i[o + 7], buf_i[o + 11])
								var d := p_b.distance_to(p_i)
								if d > 0.005:
									nat_steered += 1
								if d > nat_max_disp:
									nat_max_disp = d

						# Measure GD<->Native 3D position parity WITH intel active
						for bi in S.BATCH_COUNT:
							var cg: int = gd_int["counts"][bi]
							var cn: int = nat_int["counts"][bi]
							var bufg: PackedFloat32Array = gd_int["bufs"][bi]
							var bufn: PackedFloat32Array = nat_int["bufs"][bi]
							for si in mini(cg, cn):
								var o := si * S.INSTANCE_STRIDE
								var pg := Vector3(bufg[o + 3], bufg[o + 7], bufg[o + 11])
								var pn := Vector3(bufn[o + 3], bufn[o + 7], bufn[o + 11])
								parity_dists.append(pg.distance_to(pn))

					# 3) Verify clear_intel_state() restores unsteered baseline identically
					sim_gd.clear_intel_state()
					sim_gd.set_instance_time(h_gd, t_s, true)
					var gd_rest := _col_sim_snapshot(sim_gd, cap, cam, "intel_gd_rest:%s:%.2f" % [fx_id, f_val], errors)
					for bi in S.BATCH_COUNT:
						var c_b: int = gd_base["counts"][bi]
						var c_r: int = gd_rest["counts"][bi]
						if c_b != c_r:
							errors.append("Intel3D[C]: sim_gd clear_intel_state() count mismatch on %s b%d (%d != %d)" % [fx_id, bi, c_r, c_b])
							break
						var buf_b: PackedFloat32Array = gd_base["bufs"][bi]
						var buf_r: PackedFloat32Array = gd_rest["bufs"][bi]
						for si in c_b:
							var o := si * S.INSTANCE_STRIDE
							var pb := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
							var pr := Vector3(buf_r[o + 3], buf_r[o + 7], buf_r[o + 11])
							var re := pb.distance_to(pr)
							if re > max_restore_err:
								max_restore_err = re

					if has_nat_intel:
						sim_native.clear_intel_state()
						sim_native.set_instance_time(h_nat, t_s, true)
						var nat_rest := _col_sim_snapshot(sim_native, cap, cam, "intel_nat_rest:%s:%.2f" % [fx_id, f_val], errors)
						for bi in S.BATCH_COUNT:
							var c_b: int = nat_base["counts"][bi]
							var c_r: int = nat_rest["counts"][bi]
							if c_b != c_r:
								errors.append("Intel3D[C]: sim_native clear_intel_state() count mismatch on %s b%d (%d != %d)" % [fx_id, bi, c_r, c_b])
								break
							var buf_b: PackedFloat32Array = nat_base["bufs"][bi]
							var buf_r: PackedFloat32Array = nat_rest["bufs"][bi]
							for si in c_b:
								var o := si * S.INSTANCE_STRIDE
								var pb := Vector3(buf_b[o + 3], buf_b[o + 7], buf_b[o + 11])
								var pr := Vector3(buf_r[o + 3], buf_r[o + 7], buf_r[o + 11])
								var re := pb.distance_to(pr)
								if re > max_restore_err:
									max_restore_err = re

				sim_gd.despawn_instance(h_gd)
				if has_nat_intel and h_nat >= 0:
					sim_native.despawn_instance(h_nat)

			sim_gd.clear_instances()
			sim_gd.clear_intel_state()
			if sim_gd.has_method("clear_colliders"):
				sim_gd.clear_colliders()
			if has_nat_intel:
				sim_native.clear_instances()
				sim_native.clear_intel_state()
				if sim_native.has_method("clear_colliders"):
					sim_native.clear_colliders()

			if gd_steered <= 0 or gd_max_disp < 0.02:
				errors.append("Intel3D[C]: sim_gd showed insufficient intel steering (count=%d max_disp=%.4fm < 0.02m)" % [gd_steered, gd_max_disp])
			if has_nat_intel and (nat_steered <= 0 or nat_max_disp < 0.02):
				errors.append("Intel3D[C]: sim_native showed insufficient intel steering (count=%d max_disp=%.4fm < 0.02m)" % [nat_steered, nat_max_disp])
			if max_restore_err >= 0.001:
				errors.append("Intel3D[C]: clear_intel_state() failed to restore baseline (max_err=%.5fm >= 0.001m)" % max_restore_err)

			if has_nat_intel:
				var denom := float(maxi(1, maxi(gd_intel_total_prims, nat_intel_total_prims)))
				parity_prim_pct = absf(float(gd_intel_total_prims - nat_intel_total_prims)) / denom * 100.0
				if parity_prim_pct >= 0.5:
					errors.append("Intel3D[C]: GD<->Native intel prim count diff %.3f%% >= 0.5%% (gd=%d nat=%d)" % [parity_prim_pct, gd_intel_total_prims, nat_intel_total_prims])
				if not parity_dists.is_empty():
					parity_dists.sort()
					parity_median_m = parity_dists[parity_dists.size() / 2]
					if parity_median_m >= 0.01:
						errors.append("Intel3D[C]: GD<->Native intel median 3D pos diff %.5fm >= 0.01m" % parity_median_m)

	var ok := (errors.size() == errs_before)
	if ok:
		print("INTEL3D_OK checked=%d profiles=%d math_checks=%d agents=%d neighbors=%d evasions=%d hits=%d gd_steered=%d nat_steered=%d parity_prim=%.3f%% parity_med=%.5fm restore_err=%.5fm" % [
			checked,
			profiles,
			math_checks,
			max_agents,
			total_neighbors,
			total_evasions,
			total_hits,
			gd_steered,
			nat_steered,
			parity_prim_pct,
			parity_median_m,
			max_restore_err,
		])
	return {
		"ok": ok,
		"checked": checked,
		"profiles": profiles,
		"math_checks": math_checks,
		"agents": max_agents,
		"neighbors": total_neighbors,
		"evasions": total_evasions,
		"hits": total_hits,
		"gd_steered": gd_steered,
		"nat_steered": nat_steered,
		"gd_max_disp_m": gd_max_disp,
		"nat_max_disp_m": nat_max_disp,
		"parity_prim_pct": parity_prim_pct,
		"parity_median_m": parity_median_m,
		"max_restore_err": max_restore_err,
	}


func _verify_declip3d(
	scene_root: Node,
	declip3d_script,
	meshes_script,
	act3d_script,
	lib,
	sim_gd,
	sim_native,
	compiled_map: Dictionary,
	durations: Dictionary,
	errors: Array[String]
) -> Dictionary:
	var errs_before := errors.size()
	var math_checks := 0
	var poses_checked := 0
	var foot_clips := 0
	var blade_floor := 0
	var blade_self := 0
	var cloak_floor := 0
	var knight_overlap := 0
	var vfx_floor_gd := 0
	var vfx_floor_nat := 0
	var fx_checked := 0

	if declip3d_script == null:
		errors.append("Declip3D: declip_3d.gd not loaded")
		return {"ok": false}

	# Check A: Deterministic math & rig solver unit tests (14 checks)
	var mres: Dictionary = declip3d_script.verify_math(scene_root)
	math_checks = int(mres.get("checks", 0))
	if not bool(mres.get("ok", false)) or math_checks < 14:
		errors.append("Declip3D[A]: verify_math failed checks=%d errs=%s" % [math_checks, str(mres.get("errors", []))])

	# Check B: Full-catalog 244-FX x 5-phase x 2-knight rig non-penetration audit
	if meshes_script != null and act3d_script != null and lib != null:
		var c_wrap := Node3D.new()
		var e_wrap := Node3D.new()
		e_wrap.position = Vector3(3.2, 0.0, 0.0)
		e_wrap.rotation.y = PI
		scene_root.add_child(c_wrap)
		scene_root.add_child(e_wrap)
		var c_k: Node3D = meshes_script.build_tarnished_dummy(c_wrap, false)
		var e_k: Node3D = meshes_script.build_tarnished_dummy(e_wrap, true)
		var c_rig: Dictionary = c_k.get_meta("rig")
		var e_rig: Dictionary = e_k.get_meta("rig")
		var solver = declip3d_script.new()
		solver.configure_arena({
			"floor_y": 0.0,
			"arena_radius": 30.0,
			"pillars": [{"pos": Vector3(8.5, 0.0, 4.5), "radius": 0.72, "height": 6.0}],
			"braziers": [{"pos": Vector3(7.42, 0.0, 7.42), "radius": 0.65, "height": 1.6, "bowl_y": 1.4, "bowl_radius": 0.85}],
			"drums": [],
			"boxes": [],
		})
		for id in compiled_map:
			fx_checked += 1
			var meta: Dictionary = lib.meta_of(id)
			var dur: float = maxf(0.1, float(durations.get(id, 1.0)))
			var raw_hit := float(meta.get("hit_time", -1.0))
			var hit_t := clampf(raw_hit, 0.02, dur * 0.92) if raw_hit > 0.0 else dur * 0.38
			var samples: Array[float] = [
				maxf(0.01, hit_t - 0.11),
				maxf(0.01, hit_t - 0.03),
				hit_t,
				minf(dur * 0.92, hit_t + 0.16),
				dur * 0.96,
			]
			for ts in samples:
				var ev: Dictionary = act3d_script.evaluate(id, meta, ts, ts + 1.0, false)
				act3d_script.apply_pose_to_rig(c_wrap, c_k, Vector3.ZERO, 0.0, ev["caster"], false)
				act3d_script.apply_pose_to_rig(e_wrap, e_k, Vector3(3.2, 0.0, 0.0), PI, ev["enemy"], true)
				solver.resolve_duel(c_wrap, c_k, e_wrap, e_k)
				if c_wrap.visible and e_wrap.visible:
					var hsep := Vector2(e_wrap.position.x - c_wrap.position.x, e_wrap.position.z - c_wrap.position.z).length()
					if hsep < 0.85:
						knight_overlap += 1
				for ki in 2:
					var rig: Dictionary = c_rig if ki == 0 else e_rig
					var pose: Dictionary = ev["caster"] if ki == 0 else ev["enemy"]
					if float(pose["alpha"]) <= 0.1:
						continue
					poses_checked += 1
					var fl: Node3D = rig["foot_l"]
					var fr: Node3D = rig["foot_r"]
					var min_fy := minf(
						minf((fl.global_transform * Vector3(-0.04, -0.10, 0.0)).y, (fl.global_transform * Vector3(0.17, -0.10, 0.0)).y),
						minf((fr.global_transform * Vector3(-0.04, -0.10, 0.0)).y, (fr.global_transform * Vector3(0.17, -0.10, 0.0)).y)
					)
					if min_fy < -0.012:
						foot_clips += 1
					var bb: Vector3 = (rig["blade_base"] as Node3D).global_position
					var bt: Vector3 = (rig["blade_tip"] as Node3D).global_position
					if minf(bb.y, bt.y) < 0.02:
						blade_floor += 1
					var ta := (rig["pelvis"] as Node3D).global_position + Vector3(0.0, 0.08, 0.0)
					var tb := (rig["head"] as Node3D).global_position - Vector3(0.0, 0.06, 0.0)
					var d_self: float = float(declip3d_script._closest_seg_seg(bb.lerp(bt, 0.15), bt, ta, tb)[2])
					if d_self < 0.17:
						blade_self += 1
					var hem_y := ((rig["cloak"] as Node3D).global_transform * Vector3(-0.26, -1.32, 0.0)).y
					if hem_y < 0.01:
						cloak_floor += 1
		scene_root.remove_child(c_wrap)
		c_wrap.free()
		scene_root.remove_child(e_wrap)
		e_wrap.free()

		if foot_clips > 0:
			errors.append("Declip3D[B]: foot floor clips=%d across %d poses" % [foot_clips, poses_checked])
		if blade_floor > 0:
			errors.append("Declip3D[B]: blade floor clips=%d across %d poses" % [blade_floor, poses_checked])
		if blade_self > 0:
			errors.append("Declip3D[B]: blade self-torso clips=%d across %d poses" % [blade_self, poses_checked])
		if cloak_floor > 0:
			errors.append("Declip3D[B]: cloak floor clips=%d across %d poses" % [cloak_floor, poses_checked])
		if knight_overlap > 0:
			errors.append("Declip3D[B]: knight-vs-knight overlaps=%d" % knight_overlap)

	# Check C: Full-catalog VFX underground primitive audit (both sim_gd and sim_native)
	var cap := 512
	var b0 := PackedFloat32Array(); b0.resize(cap * S.INSTANCE_STRIDE)
	var b1 := PackedFloat32Array(); b1.resize(cap * S.INSTANCE_STRIDE)
	var b2 := PackedFloat32Array(); b2.resize(cap * S.INSTANCE_STRIDE)
	var b3 := PackedFloat32Array(); b3.resize(cap * S.INSTANCE_STRIDE)
	var b4 := PackedFloat32Array(); b4.resize(cap * S.INSTANCE_STRIDE)
	var b5 := PackedFloat32Array(); b5.resize(cap * S.INSTANCE_STRIDE)
	var b6 := PackedFloat32Array(); b6.resize(cap * S.INSTANCE_STRIDE)
	var lights := PackedFloat32Array(); lights.resize(S.MAX_LIGHTS * S.LIGHT_STRIDE + 1)
	var counts := PackedInt32Array(); counts.resize(S.BATCH_COUNT + 1)
	var empty_pal := PackedFloat32Array()
	var bufs := [b0, b1, b2, b3, b4, b5, b6]
	var sample_fracs := [0.15, 0.45, 0.75]

	for sim_pair in [["gd", sim_gd], ["nat", sim_native]]:
		var tag: String = sim_pair[0]
		var sim = sim_pair[1]
		if sim == null:
			continue
		if sim.has_method("clear_colliders"):
			sim.clear_colliders()
		if sim.has_method("clear_intel_state"):
			sim.clear_intel_state()
		sim.clear_recipes()
		var rid := 0
		var clips := 0
		for id in compiled_map:
			sim.register_recipe(rid, compiled_map[id])
			var dur: float = durations[id]
			var h: int = sim.spawn_instance(rid, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)
			if h >= 0:
				for frac in sample_fracs:
					sim.set_instance_time(h, dur * frac, true)
					sim.step_and_pack(0.0, 0.0, 3.0, 6.0, b0, b1, b2, b3, b4, b5, b6, lights, counts)
					for bi in S.BATCH_COUNT:
						var c := mini(counts[bi], cap)
						var buf: PackedFloat32Array = bufs[bi]
						for pi in c:
							var py := buf[pi * S.INSTANCE_STRIDE + 7]
							if py < -0.005:
								clips += 1
				sim.despawn_instance(h)
			rid += 1
		sim.clear_instances()
		if tag == "gd":
			vfx_floor_gd = clips
			if clips > 0:
				errors.append("Declip3D[C]: sim_gd emitted %d underground VFX primitives (y < -0.005m)" % clips)
		else:
			vfx_floor_nat = clips
			if clips > 0:
				errors.append("Declip3D[C]: sim_native emitted %d underground VFX primitives (y < -0.005m)" % clips)

	# Check D: WebGL2 zero-FBO-copy shader guardrail (ZERO hint_depth_texture / hint_screen_texture in *_WEB & _SHADER_WEAPON_TRAIL)
	var shaders_src := FileAccess.get_file_as_string("res://addons/pixelfx3d/core/shaders_3d.gd")
	var meshes_src := FileAccess.get_file_as_string("res://addons/pixelfx3d/core/meshes_3d.gd")
	for web_const in [
		"_SHADER_PARTICLE_ADD_WEB",
		"_SHADER_PARTICLE_ALPHA_WEB",
		"_SHADER_SLASH_RIBBON_WEB",
		"_SHADER_SHELL_ADD_WEB",
		"_SHADER_SHELL_SOLID_WEB",
		"_SHADER_BEAM_CYL_WEB",
		"_SHADER_GROUND_DECAL_WEB",
	]:
		var idx := shaders_src.find("const %s" % web_const)
		if idx < 0:
			errors.append("Declip3D[D]: missing Web shader constant %s" % web_const)
		else:
			var q0 := shaders_src.find('"""', idx)
			var q1 := shaders_src.find('"""', q0 + 3) if q0 >= 0 else -1
			var body := shaders_src.substr(q0 + 3, q1 - q0 - 3) if (q0 >= 0 and q1 > q0) else ""
			if body.find("hint_depth_texture") >= 0 or body.find("hint_screen_texture") >= 0:
				errors.append("Declip3D[D]: Web shader %s contains forbidden depth/screen texture copy" % web_const)
	var wt_idx := meshes_src.find("const _SHADER_WEAPON_TRAIL :=")
	if wt_idx >= 0:
		var wq0 := meshes_src.find('"""', wt_idx)
		var wq1 := meshes_src.find('"""', wq0 + 3) if wq0 >= 0 else -1
		var wbody := meshes_src.substr(wq0 + 3, wq1 - wq0 - 3) if (wq0 >= 0 and wq1 > wq0) else ""
		if wbody.find("hint_depth_texture") >= 0 or wbody.find("hint_screen_texture") >= 0:
			errors.append("Declip3D[D]: _SHADER_WEAPON_TRAIL (Web) contains forbidden depth/screen texture copy")

	# Check E: EMIT_ORBIT / EMIT_IMPLODE + overlapping shield/cylinder 2-pass GD<->Native parity
	if sim_gd != null and sim_native != null:
		var ov_cols := PackedFloat32Array([
			2.0, 1.0, 1.0, 0.0, -1.0, 0.0, 0.0, 0.65,
			1.0, 1.15, 0.0, 0.0, 2.2, 0.55, 0.55, 0.0,
		])
		var orbit_ids := ["shadow/black-hole", "explosions/implosion", "water/whirlpool"]
		var gd_b0 := PackedFloat32Array(); gd_b0.resize(cap * S.INSTANCE_STRIDE)
		var nat_b0 := PackedFloat32Array(); nat_b0.resize(cap * S.INSTANCE_STRIDE)
		var gd_cnt := PackedInt32Array(); gd_cnt.resize(S.BATCH_COUNT + 1)
		var nat_cnt := PackedInt32Array(); nat_cnt.resize(S.BATCH_COUNT + 1)
		for oid in orbit_ids:
			if not compiled_map.has(oid):
				continue
			var odur: float = durations[oid]
			sim_gd.clear_recipes(); sim_native.clear_recipes()
			sim_gd.register_recipe(0, compiled_map[oid]); sim_native.register_recipe(0, compiled_map[oid])
			sim_gd.set_colliders(ov_cols); sim_native.set_colliders(ov_cols)
			var hg: int = sim_gd.spawn_instance(0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)
			var hn: int = sim_native.spawn_instance(0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 42, empty_pal)
			sim_gd.set_instance_time(hg, odur * 0.45, true)
			sim_native.set_instance_time(hn, odur * 0.45, true)
			sim_gd.step_and_pack(0.0, 0.0, 3.0, 6.0, gd_b0, b1, b2, b3, b4, b5, b6, lights, gd_cnt)
			sim_native.step_and_pack(0.0, 0.0, 3.0, 6.0, nat_b0, b1, b2, b3, b4, b5, b6, lights, nat_cnt)
			var cg := mini(gd_cnt[0], cap)
			var cn := mini(nat_cnt[0], cap)
			if cg != cn:
				errors.append("Declip3D[E]: %s orbit/implode collider count mismatch gd=%d nat=%d" % [oid, cg, cn])
			else:
				var max_err := 0.0
				for pi in cg:
					var o := pi * S.INSTANCE_STRIDE
					var pg := Vector3(gd_b0[o + 3], gd_b0[o + 7], gd_b0[o + 11])
					var pn := Vector3(nat_b0[o + 3], nat_b0[o + 7], nat_b0[o + 11])
					if pg.y < -0.005 or pn.y < -0.005:
						errors.append("Declip3D[E]: %s underground after collider 2-pass gd_y=%.4f nat_y=%.4f" % [oid, pg.y, pn.y])
						break
					max_err = maxf(max_err, pg.distance_to(pn))
				if max_err > 0.02:
					errors.append("Declip3D[E]: %s GD<->Native 2-pass max pos diff %.4fm > 0.02m" % [oid, max_err])
			sim_gd.despawn_instance(hg); sim_native.despawn_instance(hn)
		sim_gd.clear_colliders(); sim_native.clear_colliders()
		sim_gd.clear_instances(); sim_native.clear_instances()

	var ok := (errors.size() == errs_before)
	if ok:
		print("DECLIP3D_OK checked=%d math_checks=%d poses=%d foot_clips=%d blade_floor=%d blade_self=%d cloak_floor=%d vfx_floor_gd=%d vfx_floor_nat=%d" % [
			fx_checked,
			math_checks,
			poses_checked,
			foot_clips,
			blade_floor,
			blade_self,
			cloak_floor,
			vfx_floor_gd,
			vfx_floor_nat,
		])
	return {
		"ok": ok,
		"checked": fx_checked,
		"math_checks": math_checks,
		"poses": poses_checked,
		"foot_clips": foot_clips,
		"blade_floor": blade_floor,
		"blade_self": blade_self,
		"cloak_floor": cloak_floor,
		"knight_overlap": knight_overlap,
		"vfx_floor_gd": vfx_floor_gd,
		"vfx_floor_nat": vfx_floor_nat,
	}


func _finish(errors: Array[String], summary: Dictionary, checked: int) -> void:
	if summary.is_empty():
		summary = {
			"checked": checked,
			"compiled": 0,
			"native_available": ClassDB.class_exists(&"Pixelfx3DNative"),
			"error_count": errors.size(),
			"errors": errors.slice(0, 40),
		}
	print("VERIFY3D_JSON:" + JSON.stringify(summary))
	if errors.is_empty():
		print("VERIFY3D OK checked=%d native=%s gd_prims=%d native_prims=%d" % [
			int(summary.get("checked", 0)),
			str(summary.get("native_available", false)),
			int(summary.get("gd_total_prims", 0)),
			int(summary.get("native_total_prims", 0)),
		])
		quit(0)
	else:
		for e in errors.slice(0, 40):
			printerr("VERIFY3D FAIL  %s" % e)
		printerr("VERIFY3D FAILED errors=%d" % errors.size())
		quit(1)
