extends SceneTree

const S = preload("res://addons/pixelfx3d/core/schema.gd")
const NAIVE = preload("res://addons/pixelfx3d/core/naive_sim.gd")

const LIB_PATH := "res://addons/pixelfx3d/core/library_3d.gd"
const MGR_PATH := "res://addons/pixelfx3d/manager_3d.gd"


static func _count_subtree(node: Node) -> int:
	var c := 1
	for ch in node.get_children():
		c += _count_subtree(ch)
	return c


static func _stats(samples: Array[float]) -> Dictionary:
	if samples.is_empty():
		return {"median_ms": 0.0, "mean_ms": 0.0, "p95_ms": 0.0, "min_ms": 0.0, "max_ms": 0.0, "n": 0}
	var sorted := samples.duplicate()
	sorted.sort()
	var n := sorted.size()
	var sum := 0.0
	for v in sorted:
		sum += v
	var mid: int = n / 2
	var median: float = float(sorted[mid]) if (n % 2 == 1) else (float(sorted[mid - 1]) + float(sorted[mid])) * 0.5
	var p95_idx := mini(n - 1, int(ceil(float(n) * 0.95)) - 1)
	return {
		"median_ms": median,
		"mean_ms": sum / float(n),
		"p95_ms": sorted[maxi(0, p95_idx)],
		"min_ms": sorted[0],
		"max_ms": sorted[n - 1],
		"n": n,
	}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var fx_count := 244
	var warmup := 5
	var total_iters := 30
	var ci := 0
	while ci < args.size():
		var a := args[ci]
		if a == "--count" and ci + 1 < args.size():
			fx_count = maxi(1, int(args[ci + 1]))
			ci += 2
			continue
		elif a == "--warmup" and ci + 1 < args.size():
			warmup = maxi(1, int(args[ci + 1]))
			ci += 2
			continue
		elif a == "--iters" and ci + 1 < args.size():
			total_iters = maxi(2, int(args[ci + 1]))
			ci += 2
			continue
		ci += 1

	if not ResourceLoader.exists(LIB_PATH) or not ResourceLoader.exists(MGR_PATH):
		printerr("BENCH3D ERROR missing library_3d.gd or manager_3d.gd")
		quit(1)
		return

	var lib = load(LIB_PATH)
	var mgr_script = load(MGR_PATH)
	var raw_ids = lib.ids()
	if raw_ids.is_empty():
		printerr("BENCH3D ERROR no 3D effects found")
		quit(1)
		return

	var ids: Array[String] = []
	for id in raw_ids:
		ids.append(str(id))

	if fx_count == 244 and ids.size() != 244:
		fx_count = ids.size()

	# Build deterministic arena spawn table (shared identically across all 3 modes)
	var spawns: Array[Dictionary] = []
	var rings := [
		{"r": 4.8, "n": 18},
		{"r": 8.4, "n": 30},
		{"r": 12.2, "n": 42},
		{"r": 16.0, "n": 50},
		{"r": 19.8, "n": 52},
		{"r": 23.6, "n": 56},
	]
	var ring_idx := 0
	var slot := 0
	for i in fx_count:
		while ring_idx < rings.size() - 1 and slot >= int(rings[ring_idx]["n"]):
			slot = 0
			ring_idx += 1
		var rc: Dictionary = rings[ring_idx]
		var rad: float = float(rc["r"])
		var rn: int = int(rc["n"])
		var ang := float(slot) / float(rn) * TAU + float(ring_idx) * 0.31
		slot += 1

		var id := ids[i % ids.size()]
		var meta: Dictionary = lib.meta_of(id)
		var dur := maxf(0.1, float(meta.get("duration", 1.0)))
		var t_init := dur * (0.20 + fposmod(float(i) * 0.137, 0.45))
		spawns.append({
			"id": id,
			"pos": Vector3(cos(ang) * rad, 0.0, sin(ang) * rad),
			"yaw": -ang + PI * 0.5,
			"scale": 1.0,
			"speed": 0.25,
			"seed": 1000 + i,
			"t_init": t_init,
		})

	var iters_per_block := maxi(1, int(ceil(float(total_iters) / 2.0)))
	var dt := 1.0 / 60.0
	var cam := Vector3(0.0, 14.0, 28.0)

	var mode_times := {
		"naive": [] as Array[float],
		"gd_mm": [] as Array[float],
		"native": [] as Array[float],
	}
	var mode_prims := {
		"naive": 0,
		"gd_mm": 0,
		"native": 0,
	}
	var mode_ticks := {
		"naive": 0,
		"gd_mm": 0,
		"native": 0,
	}
	var mode_nodes := {
		"naive": 0,
		"gd_mm": 0,
		"native": 0,
	}
	var mode_draws := {
		"naive": 0,
		"gd_mm": 0,
		"native": 0,
	}
	var native_used := false
	var errors: Array[String] = []

	# ABC-CBA interleaved schedule to cancel thermal/turbo/cache drift
	var schedule := ["naive", "gd_mm", "native", "native", "gd_mm", "naive"]

	for mode in schedule:
		if mode == "naive":
			var naive = NAIVE.new()
			root.add_child(naive)
			for sp in spawns:
				var h: int = naive.spawn(sp["id"], sp["pos"], sp["yaw"], sp["scale"], sp["speed"], sp["seed"])
				if h >= 0:
					naive.set_fx_time(h, sp["t_init"], true)
			mode_nodes["naive"] = naive.node_count()

			for _w in warmup:
				naive.step(dt, cam)

			for _it in iters_per_block:
				var t0 := Time.get_ticks_usec()
				var prims: int = naive.step(dt, cam)
				var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
				mode_times["naive"].append(elapsed_ms)
				mode_prims["naive"] += prims
				mode_ticks["naive"] += 1
				mode_draws["naive"] = maxi(mode_draws["naive"], naive.get_last_visible_meshes())

			naive.clear_all()
			root.remove_child(naive)
			naive.free()
		else:
			var want_native: bool = (mode == "native")
			var mgr = mgr_script.new()
			mgr.use_native = want_native
			mgr.auto_process = false
			if fx_count > 244:
				var mul := int(ceil(float(fx_count) / 244.0))
				mgr.batch_capacities = PackedInt32Array([
					16384 * mul, 16384 * mul, 4096 * mul, 4096 * mul, 8192 * mul, 8192 * mul, 4096 * mul
				])
			root.add_child(mgr)

			if want_native:
				native_used = mgr.is_using_native()
				if not native_used:
					errors.append("Native mode requested but Pixelfx3DManager fell back to GDScript")

			for sp in spawns:
				var h: int = mgr.spawn(sp["id"], sp["pos"], sp["yaw"], sp["scale"], sp["speed"], sp["seed"])
				if h >= 0:
					mgr.set_fx_time(h, sp["t_init"], true)
			mode_nodes[mode] = _count_subtree(mgr)

			for _w in warmup:
				mgr.step(dt, cam)

			for _it in iters_per_block:
				var t0 := Time.get_ticks_usec()
				var prims: int = mgr.step(dt, cam)
				var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
				mode_times[mode].append(elapsed_ms)
				mode_prims[mode] += prims
				mode_ticks[mode] += 1
				var counts: PackedInt32Array = mgr.get_last_counts()
				var active_batches := 0
				for bi in mini(counts.size(), S.BATCH_COUNT):
					if counts[bi] > 0:
						active_batches += 1
				mode_draws[mode] = maxi(mode_draws[mode], active_batches)

			mgr.clear_all()
			root.remove_child(mgr)
			mgr.free()

	var naive_st := _stats(mode_times["naive"])
	var gd_st := _stats(mode_times["gd_mm"])
	var nat_st := _stats(mode_times["native"])

	var naive_avg_prims := float(mode_prims["naive"]) / float(maxi(1, mode_ticks["naive"]))
	var gd_avg_prims := float(mode_prims["gd_mm"]) / float(maxi(1, mode_ticks["gd_mm"]))
	var nat_avg_prims := float(mode_prims["native"]) / float(maxi(1, mode_ticks["native"]))

	if nat_avg_prims <= 0.0:
		errors.append("Native mode emitted 0 instances")
	if not native_used:
		errors.append("Pixelfx3DNative backend was not active")

	var parity_max_diff_pct := 0.0
	var parity_pairs := [
		["naive", naive_avg_prims, "native", nat_avg_prims],
		["gd_mm", gd_avg_prims, "native", nat_avg_prims],
		["naive", naive_avg_prims, "gd_mm", gd_avg_prims],
	]
	for pair in parity_pairs:
		var a_name: String = pair[0]
		var a_val: float = float(pair[1])
		var b_name: String = pair[2]
		var b_val: float = float(pair[3])
		var denom := maxf(1.0, maxf(a_val, b_val))
		var diff_pct := absf(a_val - b_val) / denom * 100.0
		parity_max_diff_pct = maxf(parity_max_diff_pct, diff_pct)
		if diff_pct > 5.0:
			errors.append("Instance-count parity exceeded 5%%: %s=%.1f vs %s=%.1f (diff=%.2f%%)" % [a_name, a_val, b_name, b_val, diff_pct])

	var speedup_naive_native := float(naive_st["median_ms"]) / maxf(0.0001, float(nat_st["median_ms"]))
	var speedup_gd_native := float(gd_st["median_ms"]) / maxf(0.0001, float(nat_st["median_ms"]))
	var speedup_naive_gd := float(naive_st["median_ms"]) / maxf(0.0001, float(gd_st["median_ms"]))

	var report := {
		"fx_count": fx_count,
		"unique_effects": ids.size(),
		"warmup": warmup,
		"iters_per_mode": mode_ticks["native"],
		"schedule": schedule,
		"native_used": native_used,
		"instance_parity": {
			"max_diff_pct": parity_max_diff_pct,
			"within_5pct": parity_max_diff_pct <= 5.0,
		},
		"modes": {
			"naive": {
				"median_ms": naive_st["median_ms"],
				"mean_ms": naive_st["mean_ms"],
				"p95_ms": naive_st["p95_ms"],
				"min_ms": naive_st["min_ms"],
				"max_ms": naive_st["max_ms"],
				"avg_instances": naive_avg_prims,
				"node_count": mode_nodes["naive"],
				"draw_calls": mode_draws["naive"],
			},
			"gd_mm": {
				"median_ms": gd_st["median_ms"],
				"mean_ms": gd_st["mean_ms"],
				"p95_ms": gd_st["p95_ms"],
				"min_ms": gd_st["min_ms"],
				"max_ms": gd_st["max_ms"],
				"avg_instances": gd_avg_prims,
				"node_count": mode_nodes["gd_mm"],
				"draw_calls": mode_draws["gd_mm"],
			},
			"native": {
				"median_ms": nat_st["median_ms"],
				"mean_ms": nat_st["mean_ms"],
				"p95_ms": nat_st["p95_ms"],
				"min_ms": nat_st["min_ms"],
				"max_ms": nat_st["max_ms"],
				"avg_instances": nat_avg_prims,
				"node_count": mode_nodes["native"],
				"draw_calls": mode_draws["native"],
			},
		},
		"speedups": {
			"naive_vs_native": speedup_naive_native,
			"gd_mm_vs_native": speedup_gd_native,
			"naive_vs_gd_mm": speedup_naive_gd,
		},
		"errors": errors,
	}

	print("BENCH3D_JSON:" + JSON.stringify(report))
	if not errors.is_empty():
		for e in errors:
			printerr("BENCH3D FAIL  %s" % e)
		quit(1)
		return
	quit(0)
