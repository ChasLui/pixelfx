extends Node3D

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const LIB_PATH := "res://addons/pixelfx3d/core/library_3d.gd"
const MESHES_PATH := "res://addons/pixelfx3d/core/meshes_3d.gd"

var _recipes: Dictionary = {}
var _lib_ref = null
var _instances: Dictionary = {}
var _next_handle: int = 1
var _total_nodes: int = 0
var _last_visible_meshes: int = 0
var _last_visible_lights: int = 0

var _mesh_quad: Mesh
var _mesh_ribbon: Mesh
var _mesh_shell: Mesh
var _mesh_solid: Mesh
var _mesh_beam: Mesh
var _mesh_decal: Mesh
var _meshes_ready: bool = false


func _ready() -> void:
	_ensure_meshes()


func _exit_tree() -> void:
	clear_all()


func _ensure_meshes() -> void:
	if _meshes_ready:
		return
	_meshes_ready = true
	var mlib = load(MESHES_PATH) if ResourceLoader.exists(MESHES_PATH) else null
	if mlib != null:
		if mlib.has_method("quad_mesh"):
			_mesh_quad = mlib.quad_mesh()
		if mlib.has_method("ribbon_mesh"):
			_mesh_ribbon = mlib.ribbon_mesh()
		if mlib.has_method("shell_mesh"):
			_mesh_shell = mlib.shell_mesh()
		if mlib.has_method("solid_mesh"):
			_mesh_solid = mlib.solid_mesh()
		if mlib.has_method("beam_mesh"):
			_mesh_beam = mlib.beam_mesh()
		if mlib.has_method("decal_mesh"):
			_mesh_decal = mlib.decal_mesh()
	if _mesh_quad == null:
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		_mesh_quad = q
	if _mesh_ribbon == null:
		var r := QuadMesh.new()
		r.size = Vector2(2.0, 0.5)
		_mesh_ribbon = r
	if _mesh_shell == null:
		var sp := SphereMesh.new()
		sp.radius = 0.5
		sp.height = 1.0
		sp.radial_segments = 16
		sp.rings = 10
		_mesh_shell = sp
	if _mesh_solid == null:
		var pr := PrismMesh.new()
		pr.size = Vector3(1.0, 1.0, 1.0)
		_mesh_solid = pr
	if _mesh_beam == null:
		var cy := CylinderMesh.new()
		cy.top_radius = 0.5
		cy.bottom_radius = 0.5
		cy.height = 1.0
		cy.radial_segments = 12
		cy.rings = 2
		_mesh_beam = cy
	if _mesh_decal == null:
		var pl := PlaneMesh.new()
		pl.size = Vector2(1.0, 1.0)
		_mesh_decal = pl


func register_recipe(effect_id: String, bytecode: PackedFloat32Array) -> void:
	_recipes[effect_id] = bytecode


func _get_recipe(effect_id: String) -> PackedFloat32Array:
	if _recipes.has(effect_id):
		return _recipes[effect_id]
	if _lib_ref == null and ResourceLoader.exists(LIB_PATH):
		_lib_ref = load(LIB_PATH)
	if _lib_ref != null and _lib_ref.has_method("bytecode_of"):
		var bc: PackedFloat32Array = _lib_ref.bytecode_of(effect_id)
		if bc.size() >= S.HEADER_FLOATS + S.PALETTE_FLOATS:
			_recipes[effect_id] = bc
			return bc
	return PackedFloat32Array()


func _make_material(batch_mode: int, is_solid: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if is_solid or batch_mode == S.MODE_SOLID:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		mat.metallic = 0.35
		mat.roughness = 0.45
		mat.emission_enabled = true
	else:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.emission_enabled = true
		if batch_mode == S.MODE_ADD:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		else:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	return mat


func _mesh_for_kind(kind: int) -> Mesh:
	match kind:
		S.KIND_RIBBON:
			return _mesh_ribbon
		S.KIND_SHELL:
			return _mesh_shell
		S.KIND_SOLID:
			return _mesh_solid
		S.KIND_BEAM, S.KIND_BOLTS:
			return _mesh_beam
		S.KIND_DECAL, S.KIND_LIGHT:
			return _mesh_decal
		_:
			return _mesh_quad


func spawn(effect_id: String, pos := Vector3.ZERO, yaw := 0.0, fx_scale := 1.0, speed := 1.0, fx_seed := 0, palette: Array = []) -> int:
	_ensure_meshes()
	var bc := _get_recipe(effect_id)
	if bc.size() < S.HEADER_FLOATS + S.PALETTE_FLOATS:
		return -1

	var handle := _next_handle
	_next_handle += 1

	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	_total_nodes += 1

	var pal_colors: Array[Color] = []
	pal_colors.resize(4)
	for pi in 4:
		if pi < palette.size():
			pal_colors[pi] = S.parse_color(palette[pi])
		else:
			var po := S.HEADER_FLOATS + pi * 4
			pal_colors[pi] = Color(bc[po], bc[po + 1], bc[po + 2], bc[po + 3])

	var n_layers := int(bc[6])
	var layer_nodes: Array = []
	layer_nodes.resize(n_layers)

	for li in n_layers:
		var b := S.HEADER_FLOATS + S.PALETTE_FLOATS + li * S.LAYER_STRIDE
		var kind := int(bc[b + 0])
		var batch_mode := int(bc[b + 1])
		var raw_count := int(bc[b + 4])
		var alloc_count := maxi(1, raw_count)
		if kind == S.KIND_BOLTS:
			var segs := 6 if raw_count < 2 else clampi(raw_count, 2, 64)
			var arc_span := bc[b + 36]
			alloc_count = segs + (4 if segs >= 4 and arc_span > 0.1 else 0)
		var entry := {
			"kind": kind,
			"meshes": [],
			"mats": [],
			"vis": [] as Array[bool],
			"light": null,
			"light_vis": false,
			"layer_any_vis": false,
		}
		var vis_arr: Array[bool] = entry["vis"]
		if kind == S.KIND_LIGHT:
			var omni := OmniLight3D.new()
			omni.shadow_enabled = false
			omni.visible = false
			root.add_child(omni)
			_total_nodes += 1
			entry["light"] = omni

			var glow_mi := MeshInstance3D.new()
			glow_mi.mesh = _mesh_decal
			glow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var glow_mat := _make_material(S.MODE_ADD, false)
			glow_mi.material_override = glow_mat
			glow_mi.visible = false
			root.add_child(glow_mi)
			_total_nodes += 1
			entry["meshes"].append(glow_mi)
			entry["mats"].append(glow_mat)
			vis_arr.append(false)
		else:
			var mesh_res := _mesh_for_kind(kind)
			var is_solid := (kind == S.KIND_SOLID)
			var meshes_arr: Array = entry["meshes"]
			var mats_arr: Array = entry["mats"]
			for _ci in alloc_count:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh_res
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var mat := _make_material(batch_mode, is_solid)
				mi.material_override = mat
				mi.visible = false
				root.add_child(mi)
				_total_nodes += 1
				meshes_arr.append(mi)
				mats_arr.append(mat)
				vis_arr.append(false)
		layer_nodes[li] = entry

	_instances[handle] = {
		"id": effect_id,
		"bc": bc,
		"root": root,
		"pos": pos,
		"yaw": yaw,
		"scale": fx_scale,
		"speed": speed,
		"seed": fx_seed if fx_seed != 0 else handle * 2654435761,
		"t": 0.0,
		"playing": true,
		"palette": pal_colors,
		"layers": layer_nodes,
		"node_count": _count_entry_nodes(layer_nodes) + 1,
	}
	return handle


func _count_entry_nodes(layer_nodes: Array) -> int:
	var c := 0
	for entry in layer_nodes:
		c += entry["meshes"].size()
		if entry["light"] != null:
			c += 1
	return c


func set_fx_transform(handle: int, pos: Vector3, yaw: float, fx_scale := 1.0) -> void:
	if not _instances.has(handle):
		return
	var inst: Dictionary = _instances[handle]
	inst["pos"] = pos
	inst["yaw"] = yaw
	inst["scale"] = fx_scale
	var root: Node3D = inst["root"]
	if is_instance_valid(root):
		root.position = pos
		root.rotation.y = yaw


func set_fx_time(handle: int, t: float, playing := true) -> void:
	if not _instances.has(handle):
		return
	var inst: Dictionary = _instances[handle]
	inst["t"] = maxf(0.0, t)
	inst["playing"] = playing


func despawn(handle: int) -> void:
	if not _instances.has(handle):
		return
	var inst: Dictionary = _instances[handle]
	_total_nodes = maxi(0, _total_nodes - int(inst["node_count"]))
	var root: Node3D = inst["root"]
	if is_instance_valid(root):
		if root.get_parent() == self:
			remove_child(root)
		root.free()
	_instances.erase(handle)


func clear_all() -> void:
	var handles := _instances.keys()
	for h in handles:
		var inst: Dictionary = _instances[h]
		var root: Node3D = inst["root"]
		if is_instance_valid(root):
			if root.get_parent() == self:
				remove_child(root)
			root.free()
	_instances.clear()
	_total_nodes = 0
	_last_visible_meshes = 0
	_last_visible_lights = 0


func active_count() -> int:
	return _instances.size()


func node_count() -> int:
	return _total_nodes + 1


func get_last_visible_meshes() -> int:
	return _last_visible_meshes


func get_last_visible_lights() -> int:
	return _last_visible_lights


static func _hash_u32(x: int) -> int:
	var h := (x ^ (x >> 16)) & 0x7fffffff
	h = ((h * 0x45d9f3b) & 0x7fffffff)
	h = (h ^ (h >> 16)) & 0x7fffffff
	return h


static func _hash_f(seed_val: int, salt: int) -> float:
	return float(_hash_u32(seed_val ^ (salt * 374761393)) & 0xffffff) / 16777216.0


static func _ease(u: float, mode: int) -> float:
	u = clampf(u, 0.0, 1.0)
	match mode:
		S.EASE_OUT_QUAD:
			return 1.0 - (1.0 - u) * (1.0 - u)
		S.EASE_OUT_CUBIC:
			var iv := 1.0 - u
			return 1.0 - iv * iv * iv
		S.EASE_IN_QUAD:
			return u * u
		S.EASE_IN_OUT:
			return u * u * (3.0 - 2.0 * u)
		S.EASE_PULSE:
			return sin(u * PI)
		S.EASE_POP:
			if u < 0.2:
				return u / 0.2
			return 1.0 - (u - 0.2) * 0.25
		_:
			return u


static func _envelope(u: float, a_in: float, a_out: float) -> float:
	if u <= 0.0 or u >= 1.0:
		return 0.0
	var fi := clampf(u / a_in, 0.0, 1.0) if a_in > 1e-4 else 1.0
	var fo := clampf((1.0 - u) / a_out, 0.0, 1.0) if a_out > 1e-4 else 1.0
	fi = fi * fi * (3.0 - 2.0 * fi)
	fo = fo * fo * (3.0 - 2.0 * fo)
	return fi * fo


static func _hide_layer(entry: Dictionary) -> void:
	if not bool(entry["layer_any_vis"]):
		return
	var meshes_arr: Array = entry["meshes"]
	var vis_arr: Array[bool] = entry["vis"]
	for i in meshes_arr.size():
		if vis_arr[i]:
			meshes_arr[i].visible = false
			vis_arr[i] = false
	if entry["light"] != null and bool(entry["light_vis"]):
		entry["light"].visible = false
		entry["light_vis"] = false
	entry["layer_any_vis"] = false


static func _layer_color(bc: PackedFloat32Array, b: int, pal: Array[Color], u: float) -> Color:
	var c0_idx := int(bc[b + 24])
	if c0_idx < 0:
		return Color(bc[b + 44], bc[b + 45], bc[b + 46], bc[b + 47])
	var c1_idx := clampi(int(bc[b + 25]), 0, 3)
	c0_idx = clampi(c0_idx, 0, 3)
	return pal[c0_idx].lerp(pal[c1_idx], clampf(u, 0.0, 1.0))


static func _beam_basis(dir: Vector3, sx: float, sy_len: float, sz: float) -> Basis:
	var up := dir.normalized()
	if up.length_squared() < 0.0001:
		up = Vector3.UP
	var ref := Vector3.RIGHT if absf(up.y) > 0.92 else Vector3.UP
	var right := ref.cross(up).normalized()
	var fwd := up.cross(right).normalized()
	return Basis(right * sx, up * sy_len, fwd * sz)


static func _billboard_basis(local_pos: Vector3, local_cam: Vector3, sx: float, sy: float, roll: float) -> Basis:
	var to_cam := local_cam - local_pos
	if to_cam.length_squared() < 0.0001:
		to_cam = Vector3.BACK
	var fwd := to_cam.normalized()
	var ref := Vector3.RIGHT if absf(fwd.y) > 0.96 else Vector3.UP
	var right := ref.cross(fwd).normalized()
	var up := fwd.cross(right).normalized()
	if absf(roll) > 0.0001:
		var cr := cos(roll)
		var sr := sin(roll)
		var nr := right * cr + up * sr
		var nu := -right * sr + up * cr
		right = nr
		up = nu
	return Basis(right * sx, up * sy, fwd)


static func _emit_particle_init(emit_mode: int, p0: Vector3, p1: Vector3, spread: float, speed: float, r1: float, r2: float, r3: float, r4: float, r5: float, total_scale := 1.0) -> Array:
	var ang := r1 * TAU
	var ca := cos(ang)
	var sa := sin(ang)
	var dir := Vector3.UP
	var off := Vector3.ZERO
	match emit_mode:
		S.EMIT_CONE:
			var axis := (p1 - p0)
			if axis.length_squared() < 0.0001:
				axis = Vector3.UP
			else:
				axis = axis.normalized()
			var ref := Vector3.RIGHT if absf(axis.y) > 0.92 else Vector3.UP
			var tx := ref.cross(axis).normalized()
			var tz := axis.cross(tx).normalized()
			var cone_r := spread * sqrt(r2)
			dir = (axis + (tx * ca + tz * sa) * cone_r).normalized()
			off = (tx * ca + tz * sa) * (spread * 0.15 * r3)
		S.EMIT_RING:
			var rad := maxf(0.05, spread) * (0.75 + 0.25 * r2)
			off = Vector3(ca * rad, (r3 - 0.5) * 0.12, sa * rad)
			dir = Vector3(ca, 0.25 + 0.45 * r4, sa).normalized()
		S.EMIT_CYLINDER:
			var rad := spread * sqrt(r2)
			var h := (p1.y - p0.y)
			off = Vector3(ca * rad, r3 * h, sa * rad)
			dir = Vector3(ca * 0.35, 1.0, sa * 0.35).normalized()
		S.EMIT_HELIX:
			var rad := maxf(0.15, spread)
			off = Vector3(ca * rad, r2 * maxf(0.2, absf(p1.y - p0.y)), sa * rad)
			dir = Vector3(-sa * 0.6, 1.0, ca * 0.6).normalized()
		S.EMIT_BOX_RAIN:
			var box_r := maxf(0.5 * total_scale, spread)
			var y_lo := maxf(0.05 * total_scale, minf(p0.y, p1.y))
			var y_hi := maxf(y_lo + 0.5 * total_scale, maxf(p0.y, p1.y))
			var y_span := y_hi - y_lo
			off = Vector3((r1 - 0.5) * 2.0 * box_r, (y_lo + r2 * y_span) - p0.y, (r3 - 0.5) * 2.0 * box_r)
			var axis_rain := p1 - p0
			dir = axis_rain.normalized() if axis_rain.length_squared() > 1e-8 else Vector3.DOWN
		S.EMIT_LINE:
			off = (p1 - p0) * r1 + Vector3((r2 - 0.5) * spread, (r3 - 0.5) * spread, (r4 - 0.5) * spread)
			dir = Vector3((r2 - 0.5), 0.6 + r5 * 0.6, (r4 - 0.5)).normalized()
		S.EMIT_ORBIT:
			var rad := maxf(0.2, spread) * (0.65 + 0.35 * r2)
			off = Vector3(ca * rad, (r3 - 0.5) * maxf(0.2, spread * 0.5), sa * rad)
			dir = Vector3(-sa, (r4 - 0.5) * 0.3, ca).normalized()
		S.EMIT_IMPLODE:
			var rad := maxf(0.4, spread) * (0.65 + 0.35 * r2)
			var cz := r3 * 2.0 - 1.0
			var sr := sqrt(maxf(0.0, 1.0 - cz * cz))
			var unit := Vector3(sr * ca, cz, sr * sa)
			off = unit * rad
			dir = -unit
		_:
			var cz := r2 * 2.0 - 1.0
			var sr := sqrt(maxf(0.0, 1.0 - cz * cz))
			dir = Vector3(sr * ca, cz, sr * sa)
			off = dir * (spread * r3)
	var spd := speed * (0.6 + 0.8 * r4)
	return [p0 + off, dir * spd]


func step(dt: float, cam_pos := Vector3(0.0, 3.0, 6.0)) -> int:
	var visible_meshes := 0
	var visible_lights := 0
	var to_remove: Array = []

	for handle in _instances:
		var inst: Dictionary = _instances[handle]
		var bc: PackedFloat32Array = inst["bc"]
		var dur: float = maxf(0.05, bc[0])
		var is_loop: bool = bc[1] > 0.5
		var recipe_scale: float = bc[2]
		var origin_y: float = bc[3]
		var n_layers: int = int(bc[6])

		var t: float = float(inst["t"])
		if bool(inst["playing"]):
			t += dt * float(inst["speed"])
			inst["t"] = t

		var layer_nodes: Array = inst["layers"]
		if not is_loop:
			if t >= dur:
				to_remove.append(handle)
				continue
			if t < 0.0:
				for li in n_layers:
					_hide_layer(layer_nodes[li])
				continue

		var local_t := fposmod(t, dur) if is_loop else clampf(t, 0.0, dur)
		var norm_t := clampf(local_t / dur, 0.0, 1.0)
		var total_scale: float = float(inst["scale"]) * recipe_scale
		var inst_pos: Vector3 = inst["pos"]
		var inst_yaw: float = float(inst["yaw"])
		var local_cam := (cam_pos - inst_pos).rotated(Vector3.UP, -inst_yaw)
		var pal: Array[Color] = inst["palette"]
		var inst_seed: int = int(inst["seed"])

		for li in n_layers:
			var b := S.HEADER_FLOATS + S.PALETTE_FLOATS + li * S.LAYER_STRIDE
			var kind := int(bc[b + 0])
			var t0 := bc[b + 2]
			var t1 := bc[b + 3]
			var raw_count := int(bc[b + 4])
			var count := maxi(1, raw_count)
			var seed_off := int(bc[b + 5])
			var entry: Dictionary = layer_nodes[li]
			var meshes_arr: Array = entry["meshes"]
			var mats_arr: Array = entry["mats"]
			var vis_arr: Array[bool] = entry["vis"]

			if norm_t < t0 or norm_t > t1:
				_hide_layer(entry)
				continue

			var u := clampf((norm_t - t0) / maxf(0.0001, t1 - t0), 0.0, 1.0)
			var ease_mode := int(bc[b + 37])
			var ue := _ease(u, ease_mode)
			var a_in := bc[b + 26]
			var a_out := bc[b + 27]
			var hdr := bc[b + 28]
			var env := _envelope(u, a_in, a_out)
			var p0 := Vector3(bc[b + 6], bc[b + 7] + origin_y, bc[b + 8]) * total_scale
			var p1 := Vector3(bc[b + 9], bc[b + 10] + origin_y, bc[b + 11]) * total_scale
			var s0 := Vector3(bc[b + 12], bc[b + 13], bc[b + 14]) * total_scale
			var s1 := Vector3(bc[b + 15], bc[b + 16], bc[b + 17]) * total_scale
			var r0 := Vector3(bc[b + 18], bc[b + 19], bc[b + 20])
			var r1 := Vector3(bc[b + 21], bc[b + 22], bc[b + 23])
			var spread := bc[b + 30] * total_scale
			var speed := bc[b + 31] * total_scale
			var gravity := bc[b + 32] * total_scale
			var drag := bc[b + 33]
			var swirl := bc[b + 34]
			var turb := bc[b + 35]
			var arc_span := bc[b + 36]
			var stretch := bc[b + 38]
			var emit_mode := int(bc[b + 41])
			var life_min := bc[b + 42]
			var life_max := bc[b + 43]
			var col := _layer_color(bc, b, pal, ue)

			match kind:
				S.KIND_LIGHT:
					if env <= 1e-4:
						_hide_layer(entry)
						continue
					var omni: OmniLight3D = entry["light"]
					var flicker := maxf(0.2, 1.0 + sin(local_t * 27.0 + float(inst_seed & 255)) * turb * 0.25)
					var energy := maxf(0.0, hdr * env * flicker)
					var lpos := p0.lerp(p1, ue)
					if energy > 0.01:
						if not bool(entry["light_vis"]):
							omni.visible = true
							entry["light_vis"] = true
						omni.position = lpos
						omni.light_color = col
						omni.light_energy = energy
						omni.omni_range = bc[b + 40] * total_scale * (0.75 + 0.25 * ue)
						visible_lights += 1

						var gmi: MeshInstance3D = meshes_arr[0]
						var gmat: StandardMaterial3D = mats_arr[0]
						var gr := clampf(bc[b + 40] * 0.58, 1.2, 6.5) * total_scale * (0.72 + 0.28 * ue)
						if not vis_arr[0]:
							gmi.visible = true
							vis_arr[0] = true
						gmi.transform = Transform3D(Basis.from_scale(Vector3(gr, 1.0, gr)), Vector3(lpos.x, 0.025, lpos.z))
						gmat.albedo_color = Color(col.r, col.g, col.b, clampf(col.a * env * 0.55, 0.0, 1.0))
						gmat.emission = col
						gmat.emission_energy_multiplier = minf(hdr * 0.62, 3.0) * env
						entry["layer_any_vis"] = true
						visible_meshes += 1
					else:
						_hide_layer(entry)

				S.KIND_RIBBON, S.KIND_SHELL, S.KIND_DECAL:
					if env <= 1e-4:
						_hide_layer(entry)
						continue
					for ci in count:
						var mi: MeshInstance3D = meshes_arr[ci]
						var mat: StandardMaterial3D = mats_arr[ci]
						var frac := float(ci) / float(maxi(1, count))
						var lpos := p0.lerp(p1, ue)
						var lsc := s0.lerp(s1, ue)
						var lrot := r0.lerp(r1, ue)
						if count > 1:
							var h1 := _hash_f(inst_seed + seed_off, ci * 7 + 1)
							var h2 := _hash_f(inst_seed + seed_off, ci * 7 + 2)
							lrot.y += (frac - 0.5) * PI * 0.75 + (h1 - 0.5) * spread * 0.5
							lpos += Vector3((h1 - 0.5) * spread, (h2 - 0.5) * spread * 0.3, (frac - 0.5) * spread)
						if kind == S.KIND_DECAL:
							lpos.y = maxf(0.015, p0.y - origin_y * total_scale)
						var bas := Basis.from_euler(lrot) * Basis.from_scale(lsc)
						if not vis_arr[ci]:
							mi.visible = true
							vis_arr[ci] = true
						mi.transform = Transform3D(bas, lpos)
						mat.albedo_color = Color(col.r, col.g, col.b, col.a * env)
						mat.emission = col
						mat.emission_energy_multiplier = hdr * env
						visible_meshes += 1
					entry["layer_any_vis"] = true

				S.KIND_BEAM:
					if env <= 1e-4:
						_hide_layer(entry)
						continue
					for ci in count:
						var mi: MeshInstance3D = meshes_arr[ci]
						var mat: StandardMaterial3D = mats_arr[ci]
						var a_pt := p0
						var b_pt := p1
						if count > 1:
							var ang := float(ci) / float(count) * TAU + local_t * swirl
							var off := Vector3(cos(ang), 0.0, sin(ang)) * spread
							a_pt += off
							b_pt += off * 1.15
						var delta := b_pt - a_pt
						var blen := maxf(0.05, delta.length())
						var lsc := s0.lerp(s1, ue)
						var bas := _beam_basis(delta, lsc.x, blen * lsc.y, lsc.z)
						if not vis_arr[ci]:
							mi.visible = true
							vis_arr[ci] = true
						mi.transform = Transform3D(bas, (a_pt + b_pt) * 0.5)
						mat.albedo_color = Color(col.r, col.g, col.b, col.a * env)
						mat.emission = col
						mat.emission_energy_multiplier = hdr * env
						visible_meshes += 1
					entry["layer_any_vis"] = true

				S.KIND_BOLTS:
					if env <= 1e-4:
						_hide_layer(entry)
						continue
					var segs := 6 if raw_count < 2 else clampi(raw_count, 2, 64)
					var tick := int(floor(local_t * maxf(1.0, bc[b + 31])))
					var a_pt := p0
					var b_pt := p1
					var bolt_delta := b_pt - a_pt
					var span_len := bolt_delta.length()
					if span_len < 1e-4:
						b_pt.y += 3.0 * total_scale
						bolt_delta = b_pt - a_pt
						span_len = bolt_delta.length()
					var axis := bolt_delta / span_len
					var ref := Vector3.UP if absf(axis.y) < 0.92 else Vector3.RIGHT
					var tx := ref.cross(axis).normalized()
					var tz := tx.cross(axis)
					var amp := maxf(0.08 * total_scale, spread) * maxf(0.25, turb)
					var lsc := s0.lerp(s1, ue)
					var fork_k0 := int(segs / 3)
					var fork_k1 := int((segs * 2) / 3)
					var fork_pts: Array[Vector3] = []
					var prev_pt := a_pt
					var used_meshes := 0

					for k in range(1, segs + 1):
						var frac := float(k) / float(segs)
						var next_pt := a_pt.lerp(b_pt, frac)
						if k < segs:
							var j1 := (_hash_f(inst_seed + seed_off + tick * 97, k * 13 + 1) - 0.5) * 2.0
							var j2 := (_hash_f(inst_seed + seed_off + tick * 97, k * 13 + 2) - 0.5) * 2.0
							var mid := sin(frac * PI)
							next_pt += (tx * j1 + tz * j2) * (amp * mid)
						var seg := next_pt - prev_pt
						var slen := maxf(0.02, seg.length())
						var mid_w := 0.85 + 0.30 * sin(frac * PI)
						if used_meshes < meshes_arr.size():
							var mi: MeshInstance3D = meshes_arr[used_meshes]
							var mat: StandardMaterial3D = mats_arr[used_meshes]
							if not vis_arr[used_meshes]:
								mi.visible = true
								vis_arr[used_meshes] = true
							mi.transform = Transform3D(_beam_basis(seg, lsc.x * mid_w, slen * 1.04, lsc.z * mid_w), (prev_pt + next_pt) * 0.5)
							mat.albedo_color = Color(col.r, col.g, col.b, col.a * env)
							mat.emission = col
							mat.emission_energy_multiplier = hdr * env
							used_meshes += 1
							visible_meshes += 1
						if segs >= 4 and arc_span > 0.1 and fork_pts.size() < 2 and (k == fork_k0 or k == fork_k1):
							fork_pts.append(next_pt)
						prev_pt = next_pt

					for fk in fork_pts.size():
						var hf_salt := 300 + fk * 29
						var ang := _hash_f(inst_seed + seed_off + tick * 97, hf_salt + 1) * TAU
						var flen := span_len * (0.20 + 0.14 * _hash_f(inst_seed + seed_off + tick * 97, hf_salt + 2))
						var ca := cos(ang)
						var sa := sin(ang)
						var fdir := axis * 0.65 + (tx * ca + tz * sa) * 0.76
						var fp0: Vector3 = fork_pts[fk]
						var jx := (_hash_f(inst_seed + seed_off + tick * 97, hf_salt + 3) - 0.5) * amp * 0.6
						var jz := (_hash_f(inst_seed + seed_off + tick * 97, hf_salt + 4) - 0.5) * amp * 0.6
						var fp1 := fp0 + fdir * (flen * 0.55) + tx * jx + tz * jz
						var fp2 := fp0 + fdir * flen

						if used_meshes < meshes_arr.size():
							var seg1 := fp1 - fp0
							var slen1 := maxf(0.02, seg1.length())
							var mi1: MeshInstance3D = meshes_arr[used_meshes]
							var mat1: StandardMaterial3D = mats_arr[used_meshes]
							if not vis_arr[used_meshes]:
								mi1.visible = true
								vis_arr[used_meshes] = true
							mi1.transform = Transform3D(_beam_basis(seg1, lsc.x * 0.58, slen1 * 1.03, lsc.z * 0.58), (fp0 + fp1) * 0.5)
							mat1.albedo_color = Color(col.r, col.g, col.b, col.a * env * 0.85)
							mat1.emission = col
							mat1.emission_energy_multiplier = hdr * 0.85 * env
							used_meshes += 1
							visible_meshes += 1

						if used_meshes < meshes_arr.size():
							var seg2 := fp2 - fp1
							var slen2 := maxf(0.02, seg2.length())
							var mi2: MeshInstance3D = meshes_arr[used_meshes]
							var mat2: StandardMaterial3D = mats_arr[used_meshes]
							if not vis_arr[used_meshes]:
								mi2.visible = true
								vis_arr[used_meshes] = true
							mi2.transform = Transform3D(_beam_basis(seg2, lsc.x * 0.38, slen2 * 1.03, lsc.z * 0.38), (fp1 + fp2) * 0.5)
							mat2.albedo_color = Color(col.r, col.g, col.b, col.a * env * 0.65)
							mat2.emission = col
							mat2.emission_energy_multiplier = hdr * 0.75 * env
							used_meshes += 1
							visible_meshes += 1

					for ri in range(used_meshes, meshes_arr.size()):
						if vis_arr[ri]:
							meshes_arr[ri].visible = false
							vis_arr[ri] = false
					entry["layer_any_vis"] = used_meshes > 0

				S.KIND_SOLID:
					if count == 1:
						if env <= 1e-4:
							_hide_layer(entry)
							continue
						var mi: MeshInstance3D = meshes_arr[0]
						var mat: StandardMaterial3D = mats_arr[0]
						var lpos := p0.lerp(p1, ue)
						var lsc := s0.lerp(s1, ue)
						var lrot := r0.lerp(r1, ue)
						if not vis_arr[0]:
							mi.visible = true
							vis_arr[0] = true
						mi.transform = Transform3D(Basis.from_euler(lrot) * Basis.from_scale(lsc), lpos)
						mat.albedo_color = col
						mat.emission = col
						mat.emission_energy_multiplier = hdr * env
						entry["layer_any_vis"] = true
						visible_meshes += 1
					else:
						var layer_dur := maxf(0.01, (t1 - t0) * dur)
						var layer_has_vis := false
						for ci in count:
							var mi: MeshInstance3D = meshes_arr[ci]
							var mat: StandardMaterial3D = mats_arr[ci]
							var h1 := _hash_f(inst_seed + seed_off, ci * 13 + 1)
							var h2 := _hash_f(inst_seed + seed_off, ci * 13 + 2)
							var h3 := _hash_f(inst_seed + seed_off, ci * 13 + 3)
							var h4 := _hash_f(inst_seed + seed_off, ci * 13 + 4)
							var h5 := _hash_f(inst_seed + seed_off, ci * 13 + 5)
							var h6 := _hash_f(inst_seed + seed_off, ci * 13 + 6)
							var sub_life := maxf(0.05, lerpf(life_min, life_max, h6))
							var delay := (1.0 - sub_life) * h5 * 0.55
							var pu := (u - delay) / sub_life
							if pu <= 0.0 or pu >= 1.0:
								if vis_arr[ci]:
									mi.visible = false
									vis_arr[ci] = false
								continue
							var penv := _envelope(pu, a_in, a_out)
							if penv <= 1e-4:
								if vis_arr[ci]:
									mi.visible = false
									vis_arr[ci] = false
								continue
							var init_pair := _emit_particle_init(emit_mode, p0, p1, spread, speed, h1, h2, h3, h4, h5, total_scale)
							var pos_p: Vector3 = init_pair[0]
							var vel_p: Vector3 = init_pair[1]
							var pt := pu * sub_life * layer_dur
							var df := (1.0 - exp(-drag * pt)) / drag if drag > 0.001 else pt
							pos_p += vel_p * df + Vector3(0.0, 0.5 * gravity * pt * pt, 0.0)
							if absf(swirl) > 0.001:
								pos_p = pos_p.rotated(Vector3.UP, swirl * pt)
							if emit_mode == S.EMIT_BOX_RAIN:
								var y_lo := maxf(0.05 * total_scale, minf(p0.y, p1.y))
								var y_hi := maxf(y_lo + 0.5 * total_scale, maxf(p0.y, p1.y))
								var y_span := y_hi - y_lo
								pos_p.y = y_lo + fposmod(pos_p.y - y_lo, y_span)
							var pue := _ease(pu, ease_mode)
							var psc := s0.lerp(s1, pue) * (0.70 + 0.60 * h4)
							var prot := r0.lerp(r1, pue) + Vector3(h1 * TAU, h2 * TAU, h4 * TAU) + Vector3(pt * 2.5, pt * 3.1, 0.0)
							var pcol := _layer_color(bc, b, pal, pue)
							if not vis_arr[ci]:
								mi.visible = true
								vis_arr[ci] = true
							mi.transform = Transform3D(Basis.from_euler(prot) * Basis.from_scale(psc), pos_p)
							mat.albedo_color = pcol
							mat.emission = pcol
							mat.emission_energy_multiplier = hdr * penv
							layer_has_vis = true
							visible_meshes += 1
						entry["layer_any_vis"] = layer_has_vis

				S.KIND_BURST, S.KIND_STREAM:
					var layer_dur := maxf(0.01, (t1 - t0) * dur)
					var is_stream := (kind == S.KIND_STREAM)
					var seamless_loop := is_stream and is_loop and t0 <= 0.001 and t1 >= 0.999
					var inv_count := 1.0 / float(maxi(1, count))
					var layer_has_vis := false
					for ci in count:
						var mi: MeshInstance3D = meshes_arr[ci]
						var mat: StandardMaterial3D = mats_arr[ci]
						var h1 := _hash_f(inst_seed + seed_off, ci * 13 + 1)
						var h2 := _hash_f(inst_seed + seed_off, ci * 13 + 2)
						var h3 := _hash_f(inst_seed + seed_off, ci * 13 + 3)
						var h4 := _hash_f(inst_seed + seed_off, ci * 13 + 4)
						var h5 := _hash_f(inst_seed + seed_off, ci * 13 + 5)
						var h6 := _hash_f(inst_seed + seed_off, ci * 13 + 6)
						var sub_life := maxf(0.05, lerpf(life_min, life_max, h6))
						var pu := 0.0
						var age_s := 0.0
						if seamless_loop:
							var phase0 := float(ci) * inv_count + h5 * inv_count * 0.5
							var cycles := maxi(1, int(1.0 / sub_life + 0.5))
							var f := u * float(cycles) + phase0
							pu = f - floor(f)
							age_s = pu * (layer_dur / float(cycles))
						elif is_stream:
							var phase0 := float(ci) * inv_count + h5 * inv_count * 0.5
							var spawn_u := phase0 * maxf(0.05, 1.0 - sub_life * 0.35)
							pu = (u - spawn_u) / sub_life
							if pu <= 0.0 or pu >= 1.0:
								if vis_arr[ci]:
									mi.visible = false
									vis_arr[ci] = false
								continue
							age_s = pu * sub_life * layer_dur
						else:
							var delay := h5 * 0.15 * (1.0 - sub_life * 0.5)
							pu = (u - delay) / sub_life
							if pu <= 0.0 or pu >= 1.0:
								if vis_arr[ci]:
									mi.visible = false
									vis_arr[ci] = false
								continue
							age_s = pu * sub_life * layer_dur
						var penv := _envelope(pu, a_in, a_out)
						if penv <= 1e-4:
							if vis_arr[ci]:
								mi.visible = false
								vis_arr[ci] = false
							continue
						var init_pair := _emit_particle_init(emit_mode, p0, p1, spread, speed, h1, h2, h3, h4, h5, total_scale)
						var pos_p: Vector3 = init_pair[0]
						var vel_p: Vector3 = init_pair[1]
						var pt := age_s
						var df := (1.0 - exp(-drag * pt)) / drag if drag > 0.001 else pt
						pos_p += vel_p * df + Vector3(0.0, 0.5 * gravity * pt * pt, 0.0)
						if absf(swirl) > 0.001:
							var rel := pos_p - p0
							pos_p = p0 + rel.rotated(Vector3.UP, swirl * pt)
						if turb > 0.001:
							pos_p.x += sin(pt * 5.3 + h1 * TAU) * turb * 0.35 * total_scale
							pos_p.y += cos(pt * 4.7 + h2 * TAU) * turb * 0.25 * total_scale
							pos_p.z += sin(pt * 6.1 + h3 * TAU) * turb * 0.35 * total_scale
						if emit_mode == S.EMIT_BOX_RAIN:
							var y_lo := maxf(0.05 * total_scale, minf(p0.y, p1.y))
							var y_hi := maxf(y_lo + 0.5 * total_scale, maxf(p0.y, p1.y))
							var y_span := y_hi - y_lo
							pos_p.y = y_lo + fposmod(pos_p.y - y_lo, y_span)
						var pe := _ease(pu, ease_mode)
						var psc := s0.lerp(s1, pe) * (0.72 + 0.56 * h4)
						var sx := psc.x
						var sy := psc.y * maxf(1.0, stretch)
						var roll := (h1 - 0.5) * TAU
						var pcol := _layer_color(bc, b, pal, pe)
						if not vis_arr[ci]:
							mi.visible = true
							vis_arr[ci] = true
						mi.transform = Transform3D(_billboard_basis(pos_p, local_cam, sx, sy, roll), pos_p)
						mat.albedo_color = Color(pcol.r, pcol.g, pcol.b, pcol.a * penv)
						mat.emission = pcol
						mat.emission_energy_multiplier = hdr * penv
						layer_has_vis = true
						visible_meshes += 1
					entry["layer_any_vis"] = layer_has_vis

	for h in to_remove:
		despawn(h)

	_last_visible_meshes = visible_meshes
	_last_visible_lights = visible_lights
	return visible_meshes
