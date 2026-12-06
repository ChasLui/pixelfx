extends SceneTree

const S = preload("res://addons/pixelfx3d/core/schema.gd")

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
	var mgr_script = loaded_core.get("res://addons/pixelfx3d/manager_3d.gd")
	var sim_gd_script = loaded_core.get("res://addons/pixelfx3d/core/sim_gd.gd")
	var player_script = loaded_core.get("res://addons/pixelfx3d/player_3d.gd")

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

		# 3. Direct buffer NaN/Inf inspection on Pixelfx3DNative
		var nat = ClassDB.instantiate(&"Pixelfx3DNative")
		if nat != null:
			_verify_direct_sim("native", nat, compiled_map, durations, sample_fracs, cam, errors)
		else:
			errors.append("ClassDB.instantiate(&\"Pixelfx3DNative\") returned null")

	# 4. Direct buffer NaN/Inf inspection on sim_gd if it implements step_and_pack
	if sim_gd_script != null:
		var sgd = sim_gd_script.new()
		if sgd != null and sgd.has_method("step_and_pack") and sgd.has_method("register_recipe") and sgd.has_method("spawn_instance"):
			_verify_direct_sim("sim_gd", sgd, compiled_map, durations, sample_fracs, cam, errors)

	# 5. Pixelfx3DPlayer lifecycle & zero double-transform test
	var player_ok := false
	if player_script != null and not compiled_map.is_empty():
		var pl_errs_before := errors.size()
		_verify_player_lifecycle(player_script, target_ids, compiled_map, durations, cam, errors)
		player_ok = (errors.size() == pl_errs_before)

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
		"gd_zero_count": gd_zero_ids.size(),
		"native_zero_count": native_zero_ids.size(),
		"error_count": errors.size(),
		"errors": errors.slice(0, 40),
	}
	_finish(errors, summary, target_ids.size())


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
		if n_samples > 0:
			var centroid := sum_pos / float(n_samples)
			var xz_err := Vector2(centroid.x, centroid.z).distance_to(Vector2(5.0, 0.0))
			if xz_err > 4.5:
				errors.append("Pixelfx3DPlayer: double-transform detected! centroid=%s expected near (5, y, 0)" % str(centroid))

		for ol in light_nodes:
			if ol.visible:
				var l_err := Vector2(ol.global_position.x, ol.global_position.z).distance_to(Vector2(5.0, 0.0))
				if l_err > 4.5:
					errors.append("Pixelfx3DPlayer: OmniLight double-transform detected! pos=%s expected near (5, y, 0)" % str(ol.global_position))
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
