extends RefCounted

# ==============================================================================
# Museum-Grade Procedural 3D VFX Meshes & Articulated Soulsborne Knights
# - Cached 256x256 seamless hammered Damascus dark-iron, gold filigree &
#   riveted chainmail PBR ImageTexture sets (albedo + normal + ORM)
# - 17-joint full-body articulated Tarnished Knight & Horned Crucible Adversary
#   with joint seam seals, Gothic heater shield, blade markers & status/hit hooks
# - HDR weapon trail & spectral ghost afterimage builders
# - 6 core VFX meshes: 100% CW outward winding, 0 degenerate tris, 0 bad normals
# ==============================================================================

# WeakRef cache so textures/shaders bake ONCE across both knights & respawns,
# while releasing cleanly with 0 ObjectDB / RID leaks when the scene exits.
static var _pbr_cache: Dictionary = {}


static func quad_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([
		Vector3(-0.5, -0.5, 0.0),
		Vector3(0.5, -0.5, 0.0),
		Vector3(0.5, 0.5, 0.0),
		Vector3(-0.5, 0.5, 0.0),
	])
	var norms := PackedVector3Array([
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 1.0),
		Vector2(1.0, 1.0),
		Vector2(1.0, 0.0),
		Vector2(0.0, 0.0),
	])
	# Godot 4 CW outward winding for +Z normal: (c - a).cross(b - a) == (0, 0, +1)
	var indices := PackedInt32Array([0, 2, 1, 0, 3, 2])
	return _build_mesh(verts, norms, uvs, indices)


static func ribbon_mesh() -> ArrayMesh:
	# High-craft sculpted 3D calligraphic crescent slash ribbon:
	# 64 segments (36 on Web) along 225 deg centered on +X, subtle vertical blade arch,
	# raised spine bevel & graceful needle-tip taper (0 deg tris).
	var segs := 36 if OS.has_feature("web") else 64
	var arc_rad := deg_to_rad(225.0)
	var rows := 5
	var v_coords := PackedFloat32Array([0.0, 0.26, 0.60, 0.85, 1.0])

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var ang := lerpf(-arc_rad * 0.5, arc_rad * 0.5, u)
		var ca := cos(ang)
		var sa := sin(ang)
		var su := maxf(0.0, sin(u * PI))
		# Graceful calligraphic taper: slender needle tips swelling into sweeping blade belly
		var tip := pow(su, 0.52)
		var r_outer := lerpf(0.90, 1.0, pow(su, 0.34))
		var r_inner := maxf(0.16, r_outer - 0.74 * tip)
		# Subtle vertical sweep arch + crisp vaulted spine bevel
		var y_arch := 0.050 * pow(su, 0.78) - 0.014 * (1.0 - su)
		var y_camber := 0.068 * tip

		for r in range(rows):
			var v := v_coords[r]
			var rad := lerpf(r_inner, r_outer, v)
			var y := y_arch
			var ny := 1.0
			var nr := 0.0
			if r == 0:
				y += -0.024 * tip
				nr = -0.28
				ny = 0.960
			elif r == 1:
				y += 0.015 * tip
				nr = -0.12
				ny = 0.993
			elif r == 2:
				y += y_camber
				nr = 0.04
				ny = 0.999
			elif r == 3:
				y += y_camber * 0.52
				nr = 0.28
				ny = 0.960
			else:
				y += 0.002 * tip
				nr = 0.52
				ny = 0.854
			verts.append(Vector3(ca * rad, y, sa * rad))
			norms.append(Vector3(ca * nr, ny, sa * nr).normalized())
			uvs.append(Vector2(u, v))

	for i in range(segs):
		var base := i * rows
		var next_base := (i + 1) * rows
		for r in range(rows - 1):
			var a := base + r
			var b := next_base + r
			var c := next_base + r + 1
			var d := base + r + 1
			# Skip collapsed needle-tip triangles at i==0 and i==segs-1 for 0 degenerate tris
			if i > 0:
				indices.append(a); indices.append(d); indices.append(c)
			if i < segs - 1:
				indices.append(a); indices.append(c); indices.append(b)

	return _build_mesh(verts, norms, uvs, indices)


static func shell_mesh() -> ArrayMesh:
	# High-resolution smooth UV sphere: 36x24 desktop, 20x14 Web, radius 1.0
	# 100% CW outward winding, exact unit radial normals, 0 degenerate pole tris.
	var is_web := OS.has_feature("web")
	var radial := 20 if is_web else 36
	var rings := 14 if is_web else 24
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for y in range(rings + 1):
		var v := float(y) / float(rings)
		var phi := v * PI
		var sp := sin(phi)
		var cp := cos(phi)
		for x in range(radial + 1):
			var u := float(x) / float(radial)
			var theta := u * TAU
			var n := Vector3(cos(theta) * sp, cp, sin(theta) * sp).normalized()
			verts.append(n)
			norms.append(n)
			uvs.append(Vector2(u, v))

	var stride := radial + 1
	for y in range(rings):
		for x in range(radial):
			var a := y * stride + x
			var b := a + 1
			var c := (y + 1) * stride + x
			var d := c + 1
			if y > 0:
				indices.append(a); indices.append(c); indices.append(b)
			if y < rings - 1:
				indices.append(b); indices.append(c); indices.append(d)

	return _build_mesh(verts, norms, uvs, indices)


static func solid_mesh() -> ArrayMesh:
	# Razor-sharp asymmetric 5-shard faceted crystal / basalt obelisk spire cluster (196 tris):
	# - Slender 8-sided multi-beveled central crystal obelisk (64 flat-faceted tris)
	# - Four sharp asymmetric angled crystal/basalt spurs (36 + 36 + 30 + 30 = 132 tris)
	# Flat beveled facet normals catch dramatic specular glints on ice, glintstone, earth & meteors.
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# 1. Hero slender 8-sided multi-beveled crystal obelisk (4 rings -> 64 tris)
	_append_crystal_spire_4(
		verts, norms, uvs, indices,
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.025, 1.0, -0.020).normalized(),
		8, 1.08, -0.14,
		[0.00, 0.34, 0.66, 0.85],
		[0.245, 0.215, 0.165, 0.088],
		0.15, 0.16, 0.12
	)

	# 2. Primary flanking razor crystal spire (+X/+Z quadrant, 6-sided, 36 tris)
	_append_crystal_spire(
		verts, norms, uvs, indices,
		Vector3(0.125, -0.02, 0.100),
		Vector3(0.42, 0.87, 0.26).normalized(),
		6, 0.76, -0.10,
		0.142, 0.115, 0.058,
		0.01, 0.44, 0.62,
		0.13, 0.12, 0.35
	)

	# 3. Secondary counter-spire (-X/-Z quadrant, 6-sided, 36 tris)
	_append_crystal_spire(
		verts, norms, uvs, indices,
		Vector3(-0.118, -0.02, -0.092),
		Vector3(-0.46, 0.82, -0.34).normalized(),
		6, 0.62, -0.09,
		0.126, 0.100, 0.050,
		0.01, 0.36, 0.50,
		0.13, 0.14, 1.15
	)

	# 4. Forward-left sharp glintstone tooth (+X/-Z quadrant, 5-sided, 30 tris)
	_append_crystal_spire(
		verts, norms, uvs, indices,
		Vector3(0.098, -0.03, -0.115),
		Vector3(0.54, 0.72, -0.44).normalized(),
		5, 0.50, -0.08,
		0.098, 0.076, 0.036,
		0.01, 0.28, 0.40,
		0.12, 0.10, 0.62
	)

	# 5. Low rear-right basal shard (-X/+Z quadrant, 5-sided, 30 tris)
	_append_crystal_spire(
		verts, norms, uvs, indices,
		Vector3(-0.108, -0.03, 0.108),
		Vector3(-0.45, 0.66, 0.60).normalized(),
		5, 0.41, -0.07,
		0.092, 0.070, 0.033,
		0.01, 0.23, 0.33,
		0.12, 0.11, 1.85
	)

	return _build_mesh(verts, norms, uvs, indices, true)


static func beam_mesh() -> ArrayMesh:
	# Open tapered cylinder from y=0.0 to y=1.0:
	# 28x14 desktop, 16x8 Web, smooth subtle taper, 100% CW outward winding
	# and exact analytical frustum normals so tornadoes & lightning bend without kinks.
	var is_web := OS.has_feature("web")
	var radial := 16 if is_web else 28
	var rings := 8 if is_web else 14
	var r_bot := 0.52
	var r_top := 0.44
	var dr := r_top - r_bot

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for y in range(rings + 1):
		var v := float(y) / float(rings)
		var rad := lerpf(r_bot, r_top, v)
		for x in range(radial + 1):
			var u := float(x) / float(radial)
			var ang := u * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			verts.append(Vector3(ca * rad, v, sa * rad))
			norms.append(Vector3(ca, -dr, sa).normalized())
			uvs.append(Vector2(u, v))

	var stride := radial + 1
	for y in range(rings):
		for x in range(radial):
			var a := y * stride + x
			var b := a + 1
			var c := (y + 1) * stride + x
			var d := c + 1
			indices.append(a); indices.append(b); indices.append(c)
			indices.append(b); indices.append(d); indices.append(c)

	return _build_mesh(verts, norms, uvs, indices)


static func decal_mesh() -> ArrayMesh:
	# Horizontal XZ quad (-0.5..0.5 at y=0, UV 0..1, CW outward normal +Y)
	var verts := PackedVector3Array([
		Vector3(-0.5, 0.0, -0.5),
		Vector3(0.5, 0.0, -0.5),
		Vector3(0.5, 0.0, 0.5),
		Vector3(-0.5, 0.0, 0.5),
	])
	var norms := PackedVector3Array([
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 1.0, 0.0),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	return _build_mesh(verts, norms, uvs, indices)


static func knight_dummy_mesh() -> ArrayMesh:
	# Single combined sculpted Tarnished Gothic Knight silhouette ArrayMesh
	# (height ~1.90m, grounded cleanly at y=0.0, facing +X, 100% CW outward, 0 degen tris).
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	_build_lower_iron_geo(verts, norms, uvs, indices, false)
	_build_lower_trim_geo(verts, norms, uvs, indices, false)
	_build_lower_under_geo(verts, norms, uvs, indices, false)
	_build_upper_iron_geo(verts, norms, uvs, indices, false)
	_build_upper_trim_geo(verts, norms, uvs, indices, false)
	_build_upper_under_geo(verts, norms, uvs, indices, false)
	_build_weapon_blade_geo(verts, norms, uvs, indices, false)
	_build_weapon_trim_geo(verts, norms, uvs, indices, false)
	_build_weapon_grip_geo(verts, norms, uvs, indices, false)
	_append_tattered_cloak(verts, norms, uvs, indices, false)

	return _build_mesh(verts, norms, uvs, indices, true)


static func build_tarnished_dummy(parent: Node3D = null, is_enemy: bool = false) -> Node3D:
	# Museum-grade 17-joint full-body articulated Tarnished Knight (caster) or
	# Horned Crucible / Black Knight Adversary (enemy). Preserves 1-child
	# invariant on `parent`, exact resting silhouette at identity rotations,
	# sculpted joint seam seals, offhand Gothic heater shield, blade trail
	# markers, unique per-knight PBR materials, and complete `rig` metadata.
	var enemy_mode := is_enemy or (parent != null and parent.name.to_lower().find("enemy") >= 0)
	var pose := _knight_pose(enemy_mode)
	var torso_origin: Vector3 = pose["torso_origin"]
	var hip_l: Vector3 = pose["hip_l"]
	var hip_r: Vector3 = pose["hip_r"]
	var knee_l: Vector3 = pose["knee_l"]
	var knee_r: Vector3 = pose["knee_r"]
	var ankle_l: Vector3 = pose["ankle_l"]
	var ankle_r: Vector3 = pose["ankle_r"]
	var shld_l: Vector3 = pose["shld_l"]
	var shld_r: Vector3 = pose["shld_r"]
	var elbow_l: Vector3 = pose["elbow_l"]
	var elbow_r: Vector3 = pose["elbow_r"]
	var hand_l: Vector3 = pose["hand_l"]
	var hand_r: Vector3 = pose["hand_r"]
	var head_y: float = pose["head_y"]
	var neck_origin_world := Vector3(0.02, 1.54 + head_y, 0.0)
	var cloak_origin_world := Vector3(-0.14, 1.44, 0.0)

	var sf := _sword_frame(enemy_mode)
	var sw_origin: Vector3 = sf["origin"]
	var sw_dir: Vector3 = sf["dir"]
	var blade_len := 1.38 if enemy_mode else 1.20
	var blade_start := sw_origin + sw_dir * 0.16
	var blade_tip := blade_start + sw_dir * blade_len

	var is_web := OS.has_feature("web")
	var pbr := _get_pbr_textures()

	var root := Node3D.new()
	root.name = "AdversaryKnight" if enemy_mode else "TarnishedKnight"

	# 1. Forged Satin-Hammered Damascus Dark-Iron Armor PBR Material (unified skinned mesh!)
	var iron_base := Color(0.095, 0.082, 0.098) if enemy_mode else Color(0.155, 0.178, 0.212)
	var iron_edge := Color(0.32, 0.185, 0.130) if enemy_mode else Color(0.34, 0.39, 0.46)
	var iron_filigree := Color(0.72, 0.42, 0.18) if enemy_mode else Color(0.80, 0.64, 0.30)
	var iron_met := 0.90 if enemy_mode else 0.88
	var iron_patina := 0.18 if enemy_mode else 0.14
	var iron_mat := _make_armor_material(
		pbr, iron_base, iron_edge, iron_filigree,
		iron_met, 0.33 if enemy_mode else 0.29, iron_patina,
		0.32 if enemy_mode else 0.28, 0.0, 1.0, 0.48
	)

	# 2. Tarnished Gold / Crucible Antique Bronze Filigree PBR Material
	var trim_base := Color(0.54, 0.30, 0.14) if enemy_mode else Color(0.68, 0.53, 0.24)
	var trim_edge := Color(0.86, 0.54, 0.26) if enemy_mode else Color(0.95, 0.80, 0.42)
	var mail_col := Color(0.20, 0.17, 0.19, 1.0) if enemy_mode else Color(0.25, 0.27, 0.31, 1.0)
	var visor_em_col := Color(1.0, 0.38, 0.08, 1.0) if enemy_mode else Color(1.0, 0.78, 0.28, 1.0)
	var visor_em_e := 3.2 if enemy_mode else 2.5
	var trim_mat: ShaderMaterial = null
	if is_web:
		iron_mat.set_shader_parameter("u_trim_base_color", Vector3(trim_base.r, trim_base.g, trim_base.b))
		iron_mat.set_shader_parameter("u_trim_edge_color", Vector3(trim_edge.r, trim_edge.g, trim_edge.b))
		iron_mat.set_shader_parameter("u_mail_color", Vector3(mail_col.r, mail_col.g, mail_col.b))
		iron_mat.set_shader_parameter("u_visor_emission", Vector3(visor_em_col.r * visor_em_e, visor_em_col.g * visor_em_e, visor_em_col.b * visor_em_e))
	else:
		trim_mat = _make_armor_material(
			pbr, trim_base, trim_edge, trim_edge,
			0.94, 0.23, 0.08, 0.08, 0.0, 0.50, 0.36
		)

	# 3. Forged Damascus Greatsword Blade Material (with ember_glow, ember_color & hit_flash)
	var grip_col := Color(0.14, 0.055, 0.05, 1.0) if enemy_mode else Color(0.11, 0.085, 0.07, 1.0)
	var weapon_mat := _make_weapon_material(
		pbr,
		Color(0.24, 0.22, 0.28) if enemy_mode else Color(0.46, 0.52, 0.60),
		Color(0.66, 0.58, 0.68) if enemy_mode else Color(0.90, 0.94, 1.00),
		Color(1.0, 0.34, 0.10, 1.0) if enemy_mode else Color(1.0, 0.72, 0.24, 1.0)
	)
	if is_web:
		weapon_mat.set_shader_parameter("u_grip_color", Vector3(grip_col.r, grip_col.g, grip_col.b))

	# 4. Riveted Iron Chainmail Under-Layer PBR Material (desktop separate draw; Web merges into KnightArmorIron)
	var chainmail_mat: StandardMaterial3D = null
	if not is_web:
		chainmail_mat = _make_chainmail_material(pbr, mail_col)

	# 5. Contoured Dark Leather Sword-Grip Material (desktop separate draw; Web merges into WeaponBlade)
	var grip_mat: StandardMaterial3D = null
	if not is_web:
		grip_mat = StandardMaterial3D.new()
		grip_mat.albedo_color = grip_col
		grip_mat.metallic = 0.08
		grip_mat.roughness = 0.84

	# 6. Subtle Glowing Grace-Gold / Smoldering Amber Visor Eye Slit
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.02, 0.01, 0.01, 1.0)
	visor_mat.emission_enabled = true
	visor_mat.emission = visor_em_col
	visor_mat.emission_energy_multiplier = visor_em_e

	# 7. Wind-Rippled Tattered Heraldic Mantle / Crucible Cape (with wind_gust & cloak_whip)
	var cloak_mat := _make_cloak_material(
		Color(0.18, 0.022, 0.030) if enemy_mode else Color(0.048, 0.068, 0.102),
		Color(0.74, 0.44, 0.18) if enemy_mode else Color(0.80, 0.65, 0.30),
		Color(0.08, 0.012, 0.018) if enemy_mode else Color(0.095, 0.118, 0.165),
		1.18 if enemy_mode else 1.0
	)

	# --- 1..8: Full 17-Joint Node3D Pivot Hierarchy (preserves markers, shield, cloak & verify contract) ---
	var pelvis_pivot := Node3D.new()
	pelvis_pivot.name = "PelvisPivot"
	pelvis_pivot.position = torso_origin
	root.add_child(pelvis_pivot)

	var torso_pivot := Node3D.new()
	torso_pivot.name = "TorsoPivot"
	torso_pivot.position = Vector3.ZERO
	pelvis_pivot.add_child(torso_pivot)

	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = neck_origin_world - torso_origin
	torso_pivot.add_child(head_pivot)

	if not is_web:
		var visor_mi := _make_mesh_node("VisorGlow",
			_build_part_mesh("_build_knight_visor_geo", enemy_mode, -neck_origin_world), visor_mat)
		visor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head_pivot.add_child(visor_mi)

	var cloak_pivot := Node3D.new()
	cloak_pivot.name = "CloakPivot"
	cloak_pivot.position = cloak_origin_world - torso_origin
	torso_pivot.add_child(cloak_pivot)

	var c_verts := PackedVector3Array()
	var c_norms := PackedVector3Array()
	var c_uvs := PackedVector2Array()
	var c_idxs := PackedInt32Array()
	_append_tattered_cloak(c_verts, c_norms, c_uvs, c_idxs, enemy_mode)
	_offset_verts(c_verts, -cloak_origin_world)
	cloak_pivot.add_child(_make_mesh_node("CloakMesh",
		_build_mesh(c_verts, c_norms, c_uvs, c_idxs, true), cloak_mat))

	var shoulder_r_pivot := Node3D.new()
	shoulder_r_pivot.name = "ShoulderRPivot"
	shoulder_r_pivot.position = shld_r - torso_origin
	torso_pivot.add_child(shoulder_r_pivot)

	var elbow_r_pivot := Node3D.new()
	elbow_r_pivot.name = "ElbowRPivot"
	elbow_r_pivot.position = elbow_r - shld_r
	shoulder_r_pivot.add_child(elbow_r_pivot)

	var hand_r_pivot := Node3D.new()
	hand_r_pivot.name = "HandRPivot"
	hand_r_pivot.position = hand_r - elbow_r
	elbow_r_pivot.add_child(hand_r_pivot)

	var weapon_pivot := Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	weapon_pivot.position = Vector3.ZERO
	hand_r_pivot.add_child(weapon_pivot)

	if is_web:
		weapon_pivot.add_child(_make_mesh_node("WeaponBlade",
			_build_merged_weapon_mesh(enemy_mode, -hand_r), weapon_mat))
	else:
		weapon_pivot.add_child(_make_mesh_node("WeaponBlade",
			_build_part_mesh("_build_weapon_blade_geo", enemy_mode, -hand_r), weapon_mat))
		var grip_mi := _make_mesh_node("WeaponGrip",
			_build_part_mesh("_build_weapon_grip_geo", enemy_mode, -hand_r), grip_mat)
		weapon_pivot.add_child(grip_mi)

	var blade_base_marker := Marker3D.new()
	blade_base_marker.name = "WeaponBaseMarker"
	blade_base_marker.position = blade_start - hand_r
	weapon_pivot.add_child(blade_base_marker)

	var blade_tip_marker := Marker3D.new()
	blade_tip_marker.name = "WeaponTipMarker"
	blade_tip_marker.position = blade_tip - hand_r
	weapon_pivot.add_child(blade_tip_marker)

	var shoulder_l_pivot := Node3D.new()
	shoulder_l_pivot.name = "ShoulderLPivot"
	shoulder_l_pivot.position = shld_l - torso_origin
	torso_pivot.add_child(shoulder_l_pivot)

	var elbow_l_pivot := Node3D.new()
	elbow_l_pivot.name = "ElbowLPivot"
	elbow_l_pivot.position = elbow_l - shld_l
	shoulder_l_pivot.add_child(elbow_l_pivot)

	var hand_l_pivot := Node3D.new()
	hand_l_pivot.name = "HandLPivot"
	hand_l_pivot.position = hand_l - elbow_l
	elbow_l_pivot.add_child(hand_l_pivot)

	var offhand_pivot := Node3D.new()
	offhand_pivot.name = "OffhandPivot"
	offhand_pivot.position = Vector3.ZERO
	hand_l_pivot.add_child(offhand_pivot)

	var heater_shield := Node3D.new()
	heater_shield.name = "HeaterShield"
	heater_shield.visible = enemy_mode
	if is_web:
		heater_shield.add_child(_make_mesh_node("ShieldPlate",
			_build_merged_shield_mesh(enemy_mode), iron_mat))
	else:
		heater_shield.add_child(_make_mesh_node("ShieldPlate",
			_build_joint_mesh("shield_iron", enemy_mode, Vector3.ZERO), iron_mat))
		var sh_trim_mi := _make_mesh_node("ShieldTrim",
			_build_joint_mesh("shield_trim", enemy_mode, Vector3.ZERO), trim_mat)
		heater_shield.add_child(sh_trim_mi)
	offhand_pivot.add_child(heater_shield)

	var hip_l_pivot := Node3D.new()
	hip_l_pivot.name = "HipLPivot"
	hip_l_pivot.position = hip_l - torso_origin
	pelvis_pivot.add_child(hip_l_pivot)

	var knee_l_pivot := Node3D.new()
	knee_l_pivot.name = "KneeLPivot"
	knee_l_pivot.position = knee_l - hip_l
	hip_l_pivot.add_child(knee_l_pivot)

	var foot_l_pivot := Node3D.new()
	foot_l_pivot.name = "FootLPivot"
	foot_l_pivot.position = ankle_l - knee_l
	knee_l_pivot.add_child(foot_l_pivot)

	var hip_r_pivot := Node3D.new()
	hip_r_pivot.name = "HipRPivot"
	hip_r_pivot.position = hip_r - torso_origin
	pelvis_pivot.add_child(hip_r_pivot)

	var knee_r_pivot := Node3D.new()
	knee_r_pivot.name = "KneeRPivot"
	knee_r_pivot.position = knee_r - hip_r
	hip_r_pivot.add_child(knee_r_pivot)

	var foot_r_pivot := Node3D.new()
	foot_r_pivot.name = "FootRPivot"
	foot_r_pivot.position = ankle_r - knee_r
	knee_r_pivot.add_child(foot_r_pivot)

	# --- Rigid-Weighted Skeleton3D Batching: collapses 34 armor/trim/chainmail draws -> 3 draws! ---
	var skel := Skeleton3D.new()
	skel.name = "KnightSkeleton"
	root.add_child(skel)

	var bone_specs := [
		["pelvis", -1, torso_origin],
		["torso", 0, Vector3.ZERO],
		["head", 1, neck_origin_world - torso_origin],
		["shoulder_r", 1, shld_r - torso_origin],
		["elbow_r", 3, elbow_r - shld_r],
		["hand_r", 4, hand_r - elbow_r],
		["weapon", 5, Vector3.ZERO],
		["shoulder_l", 1, shld_l - torso_origin],
		["elbow_l", 7, elbow_l - shld_l],
		["hand_l", 8, hand_l - elbow_l],
		["offhand", 9, Vector3.ZERO],
		["hip_l", 0, hip_l - torso_origin],
		["knee_l", 11, knee_l - hip_l],
		["foot_l", 12, ankle_l - knee_l],
		["hip_r", 0, hip_r - torso_origin],
		["knee_r", 14, knee_r - hip_r],
		["foot_r", 15, ankle_r - knee_r],
	]
	var bone_map: Dictionary = {}
	for bi in bone_specs.size():
		var bs: Array = bone_specs[bi]
		var bname: String = bs[0]
		var bparent: int = bs[1]
		var brest: Vector3 = bs[2]
		skel.add_bone(bname)
		if bparent >= 0:
			skel.set_bone_parent(bi, bparent)
		skel.set_bone_rest(bi, Transform3D(Basis.IDENTITY, brest))
		bone_map[bname] = bi
	skel.reset_bone_poses()

	var skin := Skin.new()
	for bi in bone_specs.size():
		skin.add_bind(bi, skel.get_bone_global_rest(bi).affine_inverse())

	var iron_parts := [
		["pelvis_iron", 0, 0.0], ["torso_iron", 1, 0.0], ["head_iron", 2, 0.0],
		["shoulder_r_iron", 3, 0.0], ["elbow_r_iron", 4, 0.0], ["hand_r_iron", 5, 0.0],
		["shoulder_l_iron", 7, 0.0], ["elbow_l_iron", 8, 0.0], ["hand_l_iron", 9, 0.0],
		["hip_l_iron", 11, 0.0], ["knee_l_iron", 12, 0.0], ["foot_l_iron", 13, 0.0],
		["hip_r_iron", 14, 0.0], ["knee_r_iron", 15, 0.0], ["foot_r_iron", 16, 0.0],
	]
	var trim_parts := [
		["pelvis_trim", 0, 1.0], ["torso_trim", 1, 1.0], ["head_trim", 2, 1.0],
		["shoulder_r_trim", 3, 1.0], ["weapon_trim", 6, 1.0],
		["shoulder_l_trim", 7, 1.0], ["knee_l_trim", 12, 1.0], ["knee_r_trim", 15, 1.0],
	]
	var mail_parts := [
		["pelvis_under", 0, 2.0], ["torso_under", 1, 2.0], ["head_under", 2, 2.0],
		["shoulder_r_under", 3, 2.0], ["elbow_r_under", 4, 2.0],
		["shoulder_l_under", 7, 2.0], ["elbow_l_under", 8, 2.0],
		["hip_l_under", 11, 2.0], ["knee_l_under", 12, 2.0],
		["hip_r_under", 14, 2.0], ["knee_r_under", 15, 2.0],
	]
	if is_web:
		# Merge iron + trim + chainmail + glowing visor into 1 single skinned draw call via vertex COLOR.rgb tags
		var combined_parts := iron_parts.duplicate()
		combined_parts.append_array(trim_parts)
		combined_parts.append_array(mail_parts)
		combined_parts.append(["head_visor", 2, 3.0])
		var iron_mesh := _build_skinned_knight_mesh(enemy_mode, combined_parts, true)
		var iron_mi := _make_skinned_mesh_node("KnightArmorIron", iron_mesh, iron_mat, skin, true)
		skel.add_child(iron_mi)
	else:
		var iron_mesh := _build_skinned_knight_mesh(enemy_mode, iron_parts, false)
		var iron_mi := _make_skinned_mesh_node("KnightArmorIron", iron_mesh, iron_mat, skin, true)
		skel.add_child(iron_mi)

		var trim_mesh := _build_skinned_knight_mesh(enemy_mode, trim_parts, false)
		var trim_mi := _make_skinned_mesh_node("KnightArmorTrim", trim_mesh, trim_mat, skin, true)
		skel.add_child(trim_mi)

		var mail_mesh := _build_skinned_knight_mesh(enemy_mode, mail_parts, false)
		var mail_mi := _make_skinned_mesh_node("KnightChainmail", mail_mesh, chainmail_mat, skin, true)
		skel.add_child(mail_mi)

	# --- 9. Expose Backward-Compatible Metas & Full 17-Joint Rig Contract ---
	var armor_mats: Array = [iron_mat] if is_web else [iron_mat, trim_mat]
	root.set_meta("torso_pivot", torso_pivot)
	root.set_meta("weapon_pivot", weapon_pivot)
	root.set_meta("cloak_mat", cloak_mat)
	root.set_meta("weapon_mat", weapon_mat)
	root.set_meta("rig", {
		"root": root,
		"skeleton": skel,
		"bone_map": bone_map,
		"pelvis": pelvis_pivot,
		"torso": torso_pivot,
		"head": head_pivot,
		"cloak": cloak_pivot,
		"shoulder_r": shoulder_r_pivot,
		"elbow_r": elbow_r_pivot,
		"hand_r": hand_r_pivot,
		"weapon": weapon_pivot,
		"shoulder_l": shoulder_l_pivot,
		"elbow_l": elbow_l_pivot,
		"hand_l": hand_l_pivot,
		"offhand": offhand_pivot,
		"hip_l": hip_l_pivot,
		"knee_l": knee_l_pivot,
		"foot_l": foot_l_pivot,
		"hip_r": hip_r_pivot,
		"knee_r": knee_r_pivot,
		"foot_r": foot_r_pivot,
		"pelvis_rest": torso_origin,
		"blade_base": blade_base_marker,
		"blade_tip": blade_tip_marker,
		"shield": heater_shield,
		"armor_mats": armor_mats,
		"cloak_mat": cloak_mat,
		"weapon_mat": weapon_mat,
		"visor_mat": visor_mat,
	})

	if parent != null:
		parent.add_child(root)
	return root


static func build_weapon_trail_material() -> ShaderMaterial:
	var is_web := OS.has_feature("web")
	var sh := _get_cached_shader(
		"sh_weapon_trail_web" if is_web else "sh_weapon_trail_desktop",
		_SHADER_WEAPON_TRAIL if is_web else _SHADER_WEAPON_TRAIL_DESKTOP
	)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("trail_color", Color(1.0, 0.72, 0.28, 1.0))
	mat.set_shader_parameter("core_color", Color(1.0, 0.96, 0.85, 1.0))
	mat.set_shader_parameter("intensity", 1.0)
	return mat


static func build_ghost_echo_material(tint: Color = Color(0.55, 0.82, 1.0, 1.0)) -> ShaderMaterial:
	var sh := _get_cached_shader("sh_ghost_echo", _SHADER_GHOST_ECHO)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("ghost_color", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("ghost_alpha", 0.0)
	return mat


static func build_ghost_silhouette_mesh(is_enemy: bool = false) -> ArrayMesh:
	var cache_key := "ghost_mesh_enemy" if is_enemy else "ghost_mesh_caster"
	var wr = _pbr_cache.get(cache_key, null)
	if wr is WeakRef:
		var cached = wr.get_ref()
		if cached is ArrayMesh:
			return cached

	var mesh: ArrayMesh
	if not is_enemy:
		mesh = knight_dummy_mesh()
	else:
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		_build_lower_iron_geo(verts, norms, uvs, indices, true)
		_build_lower_trim_geo(verts, norms, uvs, indices, true)
		_build_lower_under_geo(verts, norms, uvs, indices, true)
		_build_upper_iron_geo(verts, norms, uvs, indices, true)
		_build_upper_trim_geo(verts, norms, uvs, indices, true)
		_build_upper_under_geo(verts, norms, uvs, indices, true)
		_build_weapon_blade_geo(verts, norms, uvs, indices, true)
		_build_weapon_trim_geo(verts, norms, uvs, indices, true)
		_build_weapon_grip_geo(verts, norms, uvs, indices, true)
		_append_tattered_cloak(verts, norms, uvs, indices, true)
		mesh = _build_mesh(verts, norms, uvs, indices, false)

	_pbr_cache[cache_key] = weakref(mesh)
	return mesh


static func _get_cached_shader(cache_key: String, code: String) -> Shader:
	var wr = _pbr_cache.get(cache_key, null)
	if wr is WeakRef:
		var obj = wr.get_ref()
		if obj is Shader:
			return obj
	var sh := Shader.new()
	sh.code = code
	_pbr_cache[cache_key] = weakref(sh)
	return sh


# ==============================================================================
# Cached 256x256 Seamless Procedural PBR ImageTexture Baking
# Satin-Hammered Damascus Dark-Iron + Gold Filigree Relief + Riveted Chainmail
# ==============================================================================

static func _get_pbr_textures() -> Dictionary:
	var keys := [
		"armor_albedo", "armor_normal", "armor_orm",
		"mail_albedo", "mail_normal", "mail_orm",
		"sh_armor", "sh_weapon", "sh_cloak",
	]
	var all_alive := true
	var out: Dictionary = {}
	for k in keys:
		var wr = _pbr_cache.get(k, null)
		if wr is WeakRef:
			var obj = wr.get_ref()
			if obj != null:
				out[k] = obj
				continue
		all_alive = false
		break
	if all_alive:
		return out

	var is_web := OS.has_feature("web")
	var SZ := 64 if is_web else 256
	var MASK := SZ - 1
	var TOTAL := SZ * SZ
	var freq_scale := 256.0 / float(SZ)

	# 1. Native C++ FastNoiseLite seamless base layers
	var fn_hammer := FastNoiseLite.new()
	fn_hammer.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn_hammer.seed = 4109
	fn_hammer.frequency = 0.044 * freq_scale
	fn_hammer.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN_SQUARED if is_web else FastNoiseLite.DISTANCE_EUCLIDEAN
	fn_hammer.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var img_hammer := fn_hammer.get_seamless_image(SZ, SZ, false, false, 0.15, true)
	var d_hammer := img_hammer.get_data()

	var fn_damascus := FastNoiseLite.new()
	fn_damascus.noise_type = FastNoiseLite.TYPE_SIMPLEX if is_web else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn_damascus.seed = 7331
	fn_damascus.frequency = 0.024 * freq_scale
	fn_damascus.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	fn_damascus.fractal_octaves = 2 if is_web else 4
	fn_damascus.fractal_lacunarity = 2.05
	fn_damascus.fractal_gain = 0.50
	if not is_web:
		fn_damascus.domain_warp_enabled = true
		fn_damascus.domain_warp_amplitude = 34.0 / freq_scale
		fn_damascus.domain_warp_frequency = 0.016 * freq_scale
	var img_damascus := fn_damascus.get_seamless_image(SZ, SZ, false, false, 0.15, true)
	var d_damascus := img_damascus.get_data()

	var fn_grit := FastNoiseLite.new()
	fn_grit.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fn_grit.seed = 9001
	fn_grit.frequency = 0.12 * freq_scale
	fn_grit.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn_grit.fractal_octaves = 2 if is_web else 3
	var img_grit := fn_grit.get_seamless_image(SZ, SZ, false, false, 0.12, true)
	var d_grit := img_grit.get_data()

	# 2. Build Satin-Hammered Damascus + Engraved Gothic Filigree heightfield & maps
	var heights := PackedFloat32Array()
	var height_l8 := PackedByteArray()
	if is_web:
		height_l8.resize(TOTAL)
	else:
		heights.resize(TOTAL)
	var alb_bytes := PackedByteArray()
	alb_bytes.resize(TOTAL * 4)
	var orm_bytes := PackedByteArray()
	orm_bytes.resize(TOTAL * 3)

	var inv_255 := 1.0 / 255.0
	var tau_inv_sz := TAU / float(SZ)

	for y in range(SZ):
		var vy := float(y) * tau_inv_sz
		var v_norm := float(y) / float(SZ)
		# Crisp Gothic filigree ornamental bands near top/bottom plate borders + subtle scrollwork
		var band_edge := exp(-pow((v_norm - 0.09) * 28.0, 2.0)) + exp(-pow((v_norm - 0.91) * 28.0, 2.0))
		var band_twin := exp(-pow((v_norm - 0.155) * 48.0, 2.0)) + exp(-pow((v_norm - 0.845) * 48.0, 2.0))
		var s_scroll_y := sin(vy * 4.0)
		var c_scroll_y := cos(vy * 8.0)
		var row_off := y * SZ
		for x in range(SZ):
			var idx := row_off + x
			var ux := float(x) * tau_inv_sz

			var h_cell := float(d_hammer[idx]) * inv_255
			# Subtle peened blacksmith dimple: smooth curved dish, never harsh stucco
			var dimple := smoothstep(0.08, 0.95, h_cell)

			var dam_raw := float(d_damascus[idx]) * inv_255
			# Silky folded Damascus steel contour ripples (rich albedo & roughness modulation)
			var dam_wave := 0.5 + 0.5 * sin(dam_raw * 20.0 + ux * 2.0 + vy * 1.0)
			var dam := dam_raw * 0.52 + dam_wave * 0.48

			var grit := float(d_grit[idx]) * inv_255
			var brush := 0.5 + 0.5 * sin(ux * 28.0 + grit * 3.8)

			# Seamless Gothic scrollwork filigree relief (border lace + fine vine etching)
			var lace := 0.5 + 0.5 * cos(ux * 16.0) * c_scroll_y
			var vine := clampf(1.0 - absf(sin(ux * 8.0 + s_scroll_y * 1.4)) * 3.6, 0.0, 1.0)
			var filigree := clampf(band_edge * (0.45 + 0.55 * lace) + band_twin * 0.68 + vine * 0.12, 0.0, 1.0)

			# Refined low-relief heightfield so forged plates gleam cleanly with micro-peening
			var h := dimple * 0.26 + dam * 0.16 + grit * 0.08 + brush * 0.04 + filigree * 0.34
			if is_web:
				height_l8[idx] = clampi(int(h * 255.0), 0, 255)
			else:
				heights[idx] = h

			# Albedo luminance with rich Damascus watered-steel bands
			var pit_dark := lerpf(0.76, 1.0, dimple)
			var lum := clampf((0.64 + dam * 0.30 + (brush - 0.5) * 0.07 + (grit - 0.5) * 0.06) * pit_dark, 0.38, 1.0)
			var r_b := clampi(int((lum * 0.985) * 255.0), 0, 255)
			var g_b := clampi(int((lum * 0.992) * 255.0), 0, 255)
			var b_b := clampi(int((lum * 1.015) * 255.0), 0, 255)
			var a_b := clampi(int(filigree * 255.0), 0, 255)
			var p4 := idx * 4
			alb_bytes[p4] = r_b
			alb_bytes[p4 + 1] = g_b
			alb_bytes[p4 + 2] = b_b
			alb_bytes[p4 + 3] = a_b

			# ORM: R=AO, G=Roughness, B=Metallic
			var ao := clampf(0.68 + dimple * 0.22 + dam * 0.10, 0.48, 1.0)
			var rough := clampf(0.54 - dimple * 0.16 - dam * 0.18 + (1.0 - grit) * 0.12 - filigree * 0.14, 0.16, 0.84)
			var metal := clampf(0.84 + dimple * 0.08 + dam * 0.06 + filigree * 0.05 - (1.0 - grit) * 0.05, 0.65, 1.0)
			var p3 := idx * 3
			orm_bytes[p3] = clampi(int(ao * 255.0), 0, 255)
			orm_bytes[p3 + 1] = clampi(int(rough * 255.0), 0, 255)
			orm_bytes[p3 + 2] = clampi(int(metal * 255.0), 0, 255)

	# 3. Seamless tangent-space Normal Map
	var armor_nrm_tex: ImageTexture
	if is_web:
		var a_nimg := Image.create_from_data(SZ, SZ, false, Image.FORMAT_L8, height_l8)
		a_nimg.bump_map_to_normal_map(2.2)
		a_nimg.generate_mipmaps()
		armor_nrm_tex = ImageTexture.create_from_image(a_nimg)
	else:
		var nrm_bytes := PackedByteArray()
		nrm_bytes.resize(TOTAL * 3)
		var nrm_strength := 1.85
		for y in range(SZ):
			var ym := ((y - 1) & MASK) * SZ
			var y0 := y * SZ
			var yp := ((y + 1) & MASK) * SZ
			for x in range(SZ):
				var xm := (x - 1) & MASK
				var xp := (x + 1) & MASK
				var dx := (heights[y0 + xp] - heights[y0 + xm]) * nrm_strength
				var dy := (heights[yp + x] - heights[ym + x]) * nrm_strength
				var inv_l := 1.0 / sqrt(dx * dx + dy * dy + 1.0)
				var p3 := (y0 + x) * 3
				nrm_bytes[p3] = clampi(int((-dx * inv_l * 0.5 + 0.5) * 255.0), 0, 255)
				nrm_bytes[p3 + 1] = clampi(int((-dy * inv_l * 0.5 + 0.5) * 255.0), 0, 255)
				nrm_bytes[p3 + 2] = clampi(int((inv_l * 0.5 + 0.5) * 255.0), 0, 255)
		armor_nrm_tex = _make_mip_texture(SZ, SZ, Image.FORMAT_RGB8, nrm_bytes)

	# 4. Seamless Riveted Interlocking Iron Chainmail PBR Set (16x16 link grid)
	var m_heights := PackedFloat32Array()
	var m_height_l8 := PackedByteArray()
	if is_web:
		m_height_l8.resize(TOTAL)
	else:
		m_heights.resize(TOTAL)
	var m_alb := PackedByteArray()
	m_alb.resize(TOTAL * 4)
	var m_orm := PackedByteArray()
	m_orm.resize(TOTAL * 3)
	const CELLS := 16.0
	for y in range(SZ):
		var fy := float(y) / float(SZ) * CELLS
		var row_i := int(floor(fy))
		var row_off := y * SZ
		for x in range(SZ):
			var fx := float(x) / float(SZ) * CELLS
			var idx := row_off + x
			var grit := float(d_grit[idx]) * inv_255

			var best_h := 0.0
			for dr in range(-1, 2):
				var rr := row_i + dr
				var shift := 0.5 if ((rr & 1) == 1) else 0.0
				var lx := fposmod(fx + shift, 1.0) - 0.5
				var ly := (fy - (float(rr) + 0.5)) * 1.15
				var dist := sqrt(lx * lx + ly * ly)
				var wire := absf(dist - 0.36)
				if wire < 0.145:
					var t := 1.0 - wire / 0.145
					var arch := sqrt(maxf(0.0, 1.0 - (1.0 - t) * (1.0 - t)))
					var tilt := 0.86 + 0.14 * (lx * 1.4 if ((rr & 1) == 0) else -lx * 1.4)
					var ring_h := arch * tilt
					if ring_h > best_h:
						best_h = ring_h

			var mh := best_h + grit * 0.04
			if is_web:
				m_height_l8[idx] = clampi(int(mh * 240.0), 0, 255)
			else:
				m_heights[idx] = mh
			var is_metal := clampf(best_h * 1.45, 0.0, 1.0)
			var base_v := lerpf(0.15, 0.84 + (grit - 0.5) * 0.16, is_metal) * (0.68 + 0.32 * best_h)
			var p4 := idx * 4
			m_alb[p4] = clampi(int(base_v * 0.97 * 255.0), 0, 255)
			m_alb[p4 + 1] = clampi(int(base_v * 0.99 * 255.0), 0, 255)
			m_alb[p4 + 2] = clampi(int(base_v * 1.04 * 255.0), 0, 255)
			m_alb[p4 + 3] = 255

			var p3 := idx * 3
			var ao := lerpf(0.24, 1.0, best_h)
			var rough := lerpf(0.92, 0.34 + (1.0 - grit) * 0.14, is_metal)
			var met := lerpf(0.05, 0.92, is_metal)
			m_orm[p3] = clampi(int(ao * 255.0), 0, 255)
			m_orm[p3 + 1] = clampi(int(rough * 255.0), 0, 255)
			m_orm[p3 + 2] = clampi(int(met * 255.0), 0, 255)

	var mail_nrm_tex: ImageTexture
	if is_web:
		var m_nimg := Image.create_from_data(SZ, SZ, false, Image.FORMAT_L8, m_height_l8)
		m_nimg.bump_map_to_normal_map(4.2)
		m_nimg.generate_mipmaps()
		mail_nrm_tex = ImageTexture.create_from_image(m_nimg)
	else:
		var m_nrm := PackedByteArray()
		m_nrm.resize(TOTAL * 3)
		var m_str := 4.4
		for y in range(SZ):
			var ym := ((y - 1) & MASK) * SZ
			var y0 := y * SZ
			var yp := ((y + 1) & MASK) * SZ
			for x in range(SZ):
				var xm := (x - 1) & MASK
				var xp := (x + 1) & MASK
				var dx := (m_heights[y0 + xp] - m_heights[y0 + xm]) * m_str
				var dy := (m_heights[yp + x] - m_heights[ym + x]) * m_str
				var inv_l := 1.0 / sqrt(dx * dx + dy * dy + 1.0)
				var p3 := (y0 + x) * 3
				m_nrm[p3] = clampi(int((-dx * inv_l * 0.5 + 0.5) * 255.0), 0, 255)
				m_nrm[p3 + 1] = clampi(int((-dy * inv_l * 0.5 + 0.5) * 255.0), 0, 255)
				m_nrm[p3 + 2] = clampi(int((inv_l * 0.5 + 0.5) * 255.0), 0, 255)
		mail_nrm_tex = _make_mip_texture(SZ, SZ, Image.FORMAT_RGB8, m_nrm)

	out["armor_albedo"] = _make_mip_texture(SZ, SZ, Image.FORMAT_RGBA8, alb_bytes)
	out["armor_normal"] = armor_nrm_tex
	out["armor_orm"] = _make_mip_texture(SZ, SZ, Image.FORMAT_RGB8, orm_bytes)
	out["mail_albedo"] = _make_mip_texture(SZ, SZ, Image.FORMAT_RGBA8, m_alb)
	out["mail_normal"] = mail_nrm_tex
	out["mail_orm"] = _make_mip_texture(SZ, SZ, Image.FORMAT_RGB8, m_orm)

	var sh_armor := Shader.new()
	sh_armor.code = _SHADER_ARMOR_PBR_WEB if is_web else _SHADER_ARMOR_PBR
	out["sh_armor"] = sh_armor

	var sh_weapon := Shader.new()
	sh_weapon.code = _SHADER_WEAPON_PBR_WEB if is_web else _SHADER_WEAPON_PBR
	out["sh_weapon"] = sh_weapon

	var sh_cloak := Shader.new()
	sh_cloak.code = _SHADER_CLOAK_WIND
	out["sh_cloak"] = sh_cloak

	for k in out.keys():
		_pbr_cache[k] = weakref(out[k])
	return out


static func _make_mip_texture(w: int, h: int, fmt: Image.Format, bytes: PackedByteArray) -> ImageTexture:
	var img := Image.create_from_data(w, h, false, fmt, bytes)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ==============================================================================
# Inline PBR & VFX Shaders (Damascus Armor, Ash-of-War Greatsword, Wind-Gust
# Cloak, HDR Sweeping Blade Trail, Spectral Ghost Afterimage)
# ==============================================================================

const _SHADER_ARMOR_PBR := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.155, 0.178, 0.212);
uniform vec3 u_edge_color : source_color = vec3(0.34, 0.39, 0.46);
uniform vec3 u_filigree_color : source_color = vec3(0.80, 0.64, 0.30);
uniform float u_metallic = 0.88;
uniform float u_roughness = 0.29;
uniform float u_patina = 0.14;
uniform float u_filigree_strength = 0.30;
uniform float u_y_offset = 0.0;
uniform float u_ash_strength = 1.0;
uniform float u_normal_depth = 0.48;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying vec3 v_obj_pos;
varying vec3 v_obj_nrm;

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_nrm = NORMAL;
}

void fragment() {
	vec2 uv = UV * vec2(2.0, 2.0);
	vec4 alb_sample = texture(u_albedo_tex, uv);
	vec3 orm = texture(u_orm_tex, uv).rgb;
	vec3 nrm_sample = texture(u_normal_tex, uv).rgb;

	// Secondary macro-scale Damascus watered-steel modulation in object coordinates
	vec2 macro_uv = v_obj_pos.xy * 1.65 + vec2(v_obj_pos.z * 1.35, -v_obj_pos.z * 0.85);
	float macro_tex = texture(u_albedo_tex, macro_uv).r;

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.5);
	float up_catch = clamp(v_obj_nrm.y * 0.5 + 0.5, 0.0, 1.0);
	float world_y = v_obj_pos.y + u_y_offset;
	float ash_dust = smoothstep(0.46, 0.02, world_y) * (0.45 + 0.55 * macro_tex) * u_ash_strength;

	// Satin-forged Damascus dark-iron with subtle hammered sheen & weathered wear
	vec3 col = mix(u_base_color, u_edge_color, clamp(rim * 0.54 + up_catch * 0.26 + (alb_sample.r - 0.5) * 0.44, 0.0, 1.0));
	col *= (0.76 + 0.36 * alb_sample.rgb) * (0.88 + 0.22 * macro_tex);

	// Oxidized charcoal/bronze crevice patina in peened depressions
	float pit_mask = clamp((1.0 - orm.r) * 1.35 * u_patina, 0.0, 0.65);
	col = mix(col, u_base_color * vec3(0.46, 0.40, 0.34), pit_mask);

	// Engraved tarnished gold-leaf Gothic filigree inlay strictly framing plate top/bottom borders (1x V)
	float filigree_sample = texture(u_albedo_tex, vec2(UV.x * 2.0, UV.y)).a;
	float filigree = smoothstep(0.38, 0.84, filigree_sample) * u_filigree_strength;
	col = mix(col, u_filigree_color * (0.84 + 0.34 * up_catch), filigree);

	// Arena ash/soot dusting on lower sabatons & greaves
	col = mix(col, vec3(0.10, 0.095, 0.092), ash_dust * 0.42);

	float rough = clamp(u_roughness * (0.64 + 0.72 * orm.g) + ash_dust * 0.28 - rim * 0.07 - filigree * 0.08, 0.14, 0.86);
	float met = clamp(u_metallic * orm.b * (1.0 - ash_dust * 0.44) + filigree * 0.10, 0.20, 0.98);

	// Sculpted elemental status coating (richly colored Fresnel frost/ember/arc rim — preserves Damascus plate detail!)
	float st = clamp(status_strength, 0.0, 1.5);
	float st_pulse = 0.82 + 0.18 * sin(TIME * 6.4 + world_y * 9.5 + macro_tex * 6.28318);
	float st_vein = smoothstep(0.50, 0.88, macro_tex) * 0.26 + pow(1.0 - ndv, 2.0) * 0.88;
	col = mix(col, col * 0.48 + status_tint * 0.52, clamp(st * 0.34, 0.0, 0.48));
	rough = mix(rough, clamp(rough * 0.72, 0.14, 0.62), clamp(st * 0.42, 0.0, 0.50));
	vec3 st_em = status_tint * st_vein * st_pulse * min(st, 1.15) * 0.78;

	// Sculpted rim-weighted white-gold impact flash (blazing beveled edges, zero milky washout on armor plates!)
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 flash_col = vec3(1.0, 0.88, 0.64);
	float flash_rim = pow(1.0 - ndv, 2.0);
	col = mix(col, mix(col, flash_col, 0.45), clamp(hf * 0.18, 0.0, 0.22));
	vec3 hf_em = flash_col * (0.04 + 0.96 * flash_rim) * hf * 0.88;

	ALBEDO = col;
	METALLIC = met;
	ROUGHNESS = rough;
	SPECULAR = 0.64;
	AO = clamp(orm.r * (0.80 + 0.20 * up_catch), 0.44, 1.0);
	NORMAL_MAP = nrm_sample;
	NORMAL_MAP_DEPTH = u_normal_depth;
	EMISSION = st_em + hf_em;
}
"""

const _SHADER_WEAPON_PBR := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.46, 0.52, 0.60);
uniform vec3 u_edge_color : source_color = vec3(0.90, 0.94, 1.00);
uniform float ember_glow = 0.0;
uniform vec4 ember_color : source_color = vec4(1.0, 0.72, 0.24, 1.0);
uniform float hit_flash = 0.0;

varying vec3 v_obj_nrm;

void vertex() {
	v_obj_nrm = NORMAL;
}

void fragment() {
	// Elongated folded Damascus watered-steel grain running down the blade fuller & bevels
	vec2 uv = vec2(UV.x * 2.0, UV.y * 5.0);
	vec4 alb = texture(u_albedo_tex, uv);
	vec3 orm = texture(u_orm_tex, uv).rgb;
	vec3 nrm = texture(u_normal_tex, uv).rgb;

	// Blade cross-section UV.x: 0.25 & 0.75 = honed razor cutting edges; 0.0 & 0.5 = central fuller
	float edge_mask = pow(max(0.0, abs(sin(UV.x * PI * 2.0))), 2.6);
	float fuller_mask = pow(max(0.0, abs(cos(UV.x * PI * 2.0))), 4.0) * smoothstep(0.86, 0.64, UV.y);

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.4);
	float up_catch = clamp(v_obj_nrm.y * 0.5 + 0.5, 0.0, 1.0);

	vec3 col = mix(u_base_color, u_edge_color, clamp(edge_mask * 0.72 + rim * 0.40 + up_catch * 0.18, 0.0, 1.0));
	col *= (0.72 + 0.42 * alb.rgb);
	// Darkened forged central fuller channel for unmistakable medieval greatsword readability
	col = mix(col, u_base_color * 0.30, fuller_mask * 0.74);

	// Ash-of-War incandescent runic blade glow (preserves steel contrast without washing out!)
	float eg = clamp(ember_glow, 0.0, 2.5);
	float pulse = 0.76 + 0.24 * sin(TIME * 7.2 - UV.y * 8.5);
	float rune_veins = smoothstep(0.56, 0.88, alb.r) * (0.28 + 0.72 * fuller_mask) + smoothstep(0.35, 0.82, alb.a) * 0.55;
	float heat_mask = clamp(edge_mask * 0.72 + rune_veins * 0.88 + rim * 0.40, 0.0, 1.2) * pulse;
	vec3 hot_core = mix(ember_color.rgb, vec3(1.0, 0.94, 0.82), clamp(eg * 0.22 * edge_mask, 0.0, 0.55));

	// Sculpted rim-weighted white-gold impact / clash flash
	float hf = clamp(hit_flash, 0.0, 1.2);
	vec3 flash_col = vec3(1.0, 0.90, 0.70);
	col = mix(col, mix(col, flash_col, 0.44), clamp(hf * 0.18, 0.0, 0.22));
	vec3 hf_em = flash_col * (0.05 + 0.95 * rim) * hf * 0.90;

	ALBEDO = col;
	METALLIC = clamp(0.95 * orm.b - fuller_mask * 0.14, 0.55, 0.98);
	ROUGHNESS = clamp(mix(0.32, 0.14, edge_mask) * (0.74 + 0.52 * orm.g) + fuller_mask * 0.20, 0.10, 0.66);
	SPECULAR = 0.78;
	AO = clamp(orm.r * (1.0 - fuller_mask * 0.42), 0.35, 1.0);
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 0.34;
	EMISSION = hot_core * heat_mask * eg * 1.95 + hf_em;
}
"""

const _SHADER_CLOAK_WIND := """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 u_cloth_color : source_color = vec3(0.048, 0.068, 0.102);
uniform vec3 u_trim_color : source_color = vec3(0.80, 0.65, 0.30);
uniform vec3 u_accent_color : source_color = vec3(0.095, 0.118, 0.165);
uniform float u_wind_amp = 1.0;
uniform float wind_gust = 0.0;
uniform float cloak_whip = 0.0;
uniform float u_declip_on = 0.0;
uniform float u_floor_y = 0.0;
uniform vec4 u_body_a = vec4(0.0, 0.95, 0.0, 0.21);
uniform vec4 u_body_b = vec4(0.0, 1.45, 0.0, 0.22);
uniform vec4 u_leg_l_a = vec4(0.0, 0.90, -0.12, 0.13);
uniform vec4 u_leg_l_b = vec4(0.0, 0.10, -0.15, 0.11);
uniform vec4 u_leg_r_a = vec4(0.0, 0.90, 0.12, 0.13);
uniform vec4 u_leg_r_b = vec4(0.0, 0.10, 0.15, 0.11);

varying float v_tatter_band;

vec3 cloak_push_capsule(vec3 p, vec4 ca, vec4 cb, float weight) {
	vec3 ab = cb.xyz - ca.xyz;
	float l2 = max(dot(ab, ab), 1e-5);
	float u = clamp(dot(p - ca.xyz, ab) / l2, 0.0, 1.0);
	vec3 q = ca.xyz + ab * u;
	float rad = mix(ca.w, cb.w, u);
	vec3 d = p - q;
	float d2 = dot(d, d);
	if (d2 < rad * rad) {
		float dist = sqrt(max(d2, 0.0));
		vec3 fb = normalize(vec3(p.x - ca.x, 0.0, p.z - ca.z) + vec3(0.0, 0.15, 1e-4));
		vec3 n = d2 > 1e-8 ? (d / dist) : fb;
		p += n * ((rad - dist) * weight);
	}
	return p;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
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

void vertex() {
	// Pinned across shoulders at UV.y == 0.0; gravity-weighted horizontal billow & lateral flare (never flips above head)
	float gust = clamp(wind_gust, 0.0, 2.2);
	float whip = clamp(cloak_whip, -2.0, 2.0);
	float whip_abs = abs(whip);
	float v = clamp(UV.y, 0.0, 1.0);
	float v_curve = pow(v, 1.45);
	float w = v_curve * (u_wind_amp + gust * 0.52 + whip_abs * 0.42);
	float t = TIME * (1.0 + gust * 0.35 + whip_abs * 0.48);
	float p1 = t * 2.45 - v * 5.6 + UV.x * 3.2;
	float p2 = t * 4.35 - v * 9.5 - UV.x * 5.4;
	float wave1 = sin(p1) * 0.048;
	float wave2 = sin(p2) * 0.020;
	float flutter = sin(t * 8.2 + UV.x * 15.0 - v * 11.0) * (0.010 + gust * 0.012 + whip_abs * 0.014) * smoothstep(0.55, 1.0, v);
	float whip_snap = sin(t * 11.5 - v * 13.0 + UV.x * 6.5) * 0.016 * whip_abs * smoothstep(0.35, 1.0, v);

	VERTEX.x -= (wave1 + wave2 + flutter) * w + (gust * 0.11 + whip_abs * 0.14) * v_curve + whip_snap;
	VERTEX.z += cos(t * 1.95 - v * 4.4 + UV.x * 2.6) * 0.036 * w + whip * 0.10 * v_curve;
	VERTEX.y += clamp(wave1 * 0.18 * w + (gust * 0.024 + whip_abs * 0.032) * v_curve, -0.06, 0.14);

	// Analytical GPU Anti-Clipping: push cloak vertices out of torso/leg capsules & strictly above floor
	if (u_declip_on > 0.5 && v > 0.06) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float bw = smoothstep(0.06, 0.28, v);
		wp = cloak_push_capsule(wp, u_body_a, u_body_b, bw);
		wp = cloak_push_capsule(wp, u_leg_l_a, u_leg_l_b, bw);
		wp = cloak_push_capsule(wp, u_leg_r_a, u_leg_r_b, bw);
		float floor_min = u_floor_y + 0.036;
		if (wp.y < floor_min) {
			float dip = floor_min - wp.y;
			vec2 away_xz = wp.xz - u_body_a.xz;
			float alen = length(away_xz);
			vec2 slide_xz = alen > 1e-4 ? (away_xz / alen) : normalize(-MODEL_MATRIX[0].xz + vec2(1e-4, 0.0));
			wp.xz += slide_xz * (dip * 0.65);
			wp.y = floor_min;
		}
		if (abs(determinant(MODEL_MATRIX)) > 1e-8) {
			VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		}
	}

	// Analytical slope perturbation so rim light glides smoothly over moving cloth folds
	float d_wave = (-5.6 * cos(p1) * 0.060 - 9.5 * cos(p2) * 0.024) * w;
	NORMAL = normalize(NORMAL + vec3(0.0, d_wave * 0.45, -cos(p1) * 0.16 * w));
	v_tatter_band = v;
}

void fragment() {
	// Heavy woven medieval wool/velvet warp & weft micro-grain
	float weave_x = 0.5 + 0.5 * sin(UV.x * 168.0);
	float weave_y = 0.5 + 0.5 * sin(UV.y * 204.0);
	float weave = weave_x * 0.55 + weave_y * 0.45;
	float wear = vnoise(UV * vec2(10.0, 14.0));
	float fine = vnoise(UV * vec2(36.0, 46.0));

	// Subtle vertical heraldic tapestry center panel
	float heraldic_band = smoothstep(0.19, 0.14, abs(UV.x - 0.5)) * smoothstep(0.05, 0.18, v_tatter_band) * smoothstep(0.84, 0.72, v_tatter_band);
	float heraldic_trim = smoothstep(0.014, 0.004, abs(abs(UV.x - 0.5) - 0.155)) * smoothstep(0.06, 0.16, v_tatter_band) * smoothstep(0.82, 0.74, v_tatter_band);

	// Embroidered Gothic tarnished-gold border band near tattered hem + twin hairline
	float border_main = smoothstep(0.030, 0.009, abs(v_tatter_band - 0.805));
	float border_thin = smoothstep(0.014, 0.004, abs(v_tatter_band - 0.742)) * 0.78;
	float filigree = 0.62 + 0.38 * sin(UV.x * 52.0);
	float edge_fade = smoothstep(0.025, 0.075, UV.x) * smoothstep(0.975, 0.925, UV.x);
	float gold_mask = clamp(((border_main + border_thin) * filigree + heraldic_trim * 0.68) * edge_fade, 0.0, 1.0);

	// Velvet grazing sheen + scorched tattered hem grime
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float sheen = pow(1.0 - ndv, 2.9) * 0.16;
	float hem_grime = smoothstep(0.75, 1.0, v_tatter_band) * (0.46 + 0.54 * wear);

	vec3 base_cloth = mix(u_cloth_color, u_accent_color, heraldic_band * 0.48);
	vec3 cloth = base_cloth * (0.68 + 0.32 * wear + 0.12 * weave + 0.08 * fine);
	cloth += base_cloth * sheen * 1.15;
	cloth = mix(cloth, vec3(0.020, 0.018, 0.022), hem_grime * 0.64);

	vec3 col = mix(cloth, u_trim_color * (0.74 + 0.38 * fine), gold_mask * (1.0 - hem_grime * 0.32));
	ALBEDO = col;
	METALLIC = mix(0.02, 0.84, gold_mask);
	ROUGHNESS = mix(clamp(0.88 + (0.5 - weave) * 0.10 - sheen * 0.20, 0.64, 0.97), 0.30, gold_mask);
	SPECULAR = mix(0.24, 0.72, gold_mask);
}
"""

const _SHADER_WEAPON_TRAIL := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec4 trail_color = vec4(1.0, 0.72, 0.28, 1.0);
uniform vec4 core_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform float intensity = 1.0;

varying float v_world_y;

void vertex() {
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	// UV.x: 0 = fresh leading edge, 1 = faded tail
	// UV.y: 0 = hilt, 1 = blade tip razor edge
	// COLOR.a: per-vertex ribbon fade
	float u = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);

	float lead_in = smoothstep(0.0, 0.035, u);
	float tail_fade = pow(clamp(1.0 - u, 0.0, 1.0), 2.10);

	float hilt_fade = smoothstep(0.22, 0.60, v);
	float tip_feather = smoothstep(1.0, 0.92, v);
	float edge_focus = mix(0.18, 1.0, pow(v, 1.65));
	float floor_soft = smoothstep(-0.02, 0.09, v_world_y);

	// Calligraphic wind-sheared flame/energy ribbons sweeping along the swing arc
	float s1 = 0.5 + 0.5 * sin(v * 24.0 - u * 13.0 + TIME * 11.0);
	float s2 = 0.5 + 0.5 * sin(v * 48.0 - u * 21.0 - TIME * 16.5);
	float wisps = mix(0.62, 1.18, s1 * 0.65 + s2 * 0.35);

	// Blazing leading razor core along the outer blade tip edge
	float razor_core = smoothstep(0.58, 0.94, v) * pow(clamp(1.0 - u, 0.0, 1.0), 2.8) * tip_feather;

	float alpha = clamp(lead_in * tail_fade * hilt_fade * tip_feather * edge_focus * wisps * floor_soft * COLOR.a * trail_color.a, 0.0, 1.0);
	if (alpha < 0.002) {
		discard;
	}

	vec3 col = mix(trail_color.rgb, core_color.rgb, clamp(razor_core * 0.88 + (1.0 - u) * 0.24 * v, 0.0, 1.0));
	float energy = clamp(intensity, 0.0, 4.5) * (0.85 + razor_core * 1.35);

	ALBEDO = col * energy;
	ALPHA = alpha;
}
"""

const _SHADER_WEAPON_TRAIL_DESKTOP := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 trail_color = vec4(1.0, 0.72, 0.28, 1.0);
uniform vec4 core_color = vec4(1.0, 0.96, 0.85, 1.0);
uniform float intensity = 1.0;

varying float v_world_y;

float linearize_depth(float raw_depth, vec2 screen_uv, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 vp = inv_proj * vec4(ndc, 1.0);
	if (abs(vp.w) < 1e-5) {
		return 1000.0;
	}
	return clamp(-vp.z / vp.w, 0.0, 1000.0);
}

void vertex() {
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float u = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);

	float raw_depth = textureLod(depth_tex, SCREEN_UV, 0.0).x;
	float scene_z = linearize_depth(raw_depth, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = max(0.0, -VERTEX.z);
	float depth_soft = smoothstep(0.0, 0.16, scene_z - frag_z);
	float floor_soft = smoothstep(-0.02, 0.09, v_world_y);

	float lead_in = smoothstep(0.0, 0.035, u);
	float tail_fade = pow(clamp(1.0 - u, 0.0, 1.0), 2.10);
	float hilt_fade = smoothstep(0.22, 0.60, v);
	float tip_feather = smoothstep(1.0, 0.92, v);
	float edge_focus = mix(0.18, 1.0, pow(v, 1.65));

	float s1 = 0.5 + 0.5 * sin(v * 24.0 - u * 13.0 + TIME * 11.0);
	float s2 = 0.5 + 0.5 * sin(v * 48.0 - u * 21.0 - TIME * 16.5);
	float wisps = mix(0.62, 1.18, s1 * 0.65 + s2 * 0.35);
	float razor_core = smoothstep(0.58, 0.94, v) * pow(clamp(1.0 - u, 0.0, 1.0), 2.8) * tip_feather;

	float alpha = clamp(lead_in * tail_fade * hilt_fade * tip_feather * edge_focus * wisps * floor_soft * depth_soft * COLOR.a * trail_color.a, 0.0, 1.0);
	if (alpha < 0.002) {
		discard;
	}

	vec3 col = mix(trail_color.rgb, core_color.rgb, clamp(razor_core * 0.88 + (1.0 - u) * 0.24 * v, 0.0, 1.0));
	float energy = clamp(intensity, 0.0, 4.5) * (0.85 + razor_core * 1.35);

	ALBEDO = col * energy;
	ALPHA = alpha;
}
"""

const _SHADER_GHOST_ECHO := """
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back;

uniform vec3 ghost_color = vec3(0.55, 0.82, 1.0);
uniform float ghost_alpha = 0.0;

varying vec3 v_obj_pos;

void vertex() {
	v_obj_pos = VERTEX;
}

void fragment() {
	float ga = clamp(ghost_alpha, 0.0, 2.0);
	if (ga < 0.002) {
		discard;
	}
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);
	float shimmer = 0.82 + 0.18 * sin(v_obj_pos.y * 14.0 - TIME * 8.0);

	float alpha = clamp((0.18 + 0.90 * fresnel) * shimmer * ga, 0.0, 1.0);
	vec3 col = mix(ghost_color, vec3(0.92, 0.97, 1.0), fresnel * 0.55) * (1.20 + fresnel * 1.45);

	ALBEDO = col;
	ALPHA = alpha;
}
"""

# WebGL2-optimized armor shader: merges Iron + Gold Trim into 1 draw via vertex COLOR.r and trims 5->3 texture taps
const _SHADER_ARMOR_PBR_WEB := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.155, 0.178, 0.212);
uniform vec3 u_edge_color : source_color = vec3(0.34, 0.39, 0.46);
uniform vec3 u_filigree_color : source_color = vec3(0.80, 0.64, 0.30);
uniform vec3 u_trim_base_color : source_color = vec3(0.68, 0.53, 0.24);
uniform vec3 u_trim_edge_color : source_color = vec3(0.95, 0.80, 0.42);
uniform vec3 u_mail_color : source_color = vec3(0.25, 0.27, 0.31);
uniform vec3 u_visor_emission = vec3(2.5, 1.95, 0.70);
uniform float u_metallic = 0.88;
uniform float u_roughness = 0.29;
uniform float u_patina = 0.14;
uniform float u_filigree_strength = 0.30;
uniform float u_y_offset = 0.0;
uniform float u_ash_strength = 1.0;
uniform float u_normal_depth = 0.48;

uniform vec3 status_tint = vec3(1.0, 1.0, 1.0);
uniform float status_strength = 0.0;
uniform float hit_flash = 0.0;

varying vec3 v_obj_pos;
varying vec3 v_obj_nrm;
varying vec3 v_mat_tag;

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_nrm = NORMAL;
	v_mat_tag = COLOR.rgb;
}

void fragment() {
	if (v_mat_tag.b > 0.5) {
		ALBEDO = vec3(0.02, 0.01, 0.01);
		METALLIC = 0.0;
		ROUGHNESS = 0.5;
		EMISSION = u_visor_emission;
	} else {
		vec2 uv = UV * vec2(2.0, 2.0);
		vec4 alb_sample = texture(u_albedo_tex, uv);
		vec3 orm = texture(u_orm_tex, uv).rgb;
		vec3 nrm_sample = texture(u_normal_tex, uv).rgb;

		float is_trim = step(0.5, v_mat_tag.r);
		float is_mail = step(0.5, v_mat_tag.g);
		vec3 base_c = mix(mix(u_base_color, u_trim_base_color, is_trim), u_mail_color, is_mail);
		vec3 edge_c = mix(mix(u_edge_color, u_trim_edge_color, is_trim), u_mail_color * 1.35, is_mail);
		float base_met = mix(mix(u_metallic, 0.94, is_trim), 0.74, is_mail);
		float base_rgh = mix(mix(u_roughness, 0.23, is_trim), 0.52, is_mail);
		float pat = mix(mix(u_patina, 0.08, is_trim), 0.22, is_mail);
		float fil_s = mix(mix(u_filigree_strength, 0.08, is_trim), 0.0, is_mail);

		float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float rim = pow(1.0 - ndv, 2.5);
		float up_catch = clamp(v_obj_nrm.y * 0.5 + 0.5, 0.0, 1.0);
		float world_y = v_obj_pos.y + u_y_offset;
		float ash_dust = smoothstep(0.46, 0.02, world_y) * (0.45 + 0.55 * alb_sample.r) * mix(u_ash_strength, 0.50, is_trim);

		vec3 col = mix(base_c, edge_c, clamp(rim * 0.54 + up_catch * 0.26 + (alb_sample.r - 0.5) * 0.44, 0.0, 1.0));
		col *= (0.76 + 0.36 * alb_sample.rgb);
		col = mix(col, base_c * vec3(0.46, 0.40, 0.34), clamp((1.0 - orm.r) * 1.35 * pat, 0.0, 0.65));

		float filigree = smoothstep(0.38, 0.84, alb_sample.a) * fil_s;
		col = mix(col, u_filigree_color * (0.84 + 0.34 * up_catch), filigree);
		col = mix(col, vec3(0.10, 0.095, 0.092), ash_dust * 0.42);

		float rough = clamp(base_rgh * (0.64 + 0.72 * orm.g) + ash_dust * 0.28 - rim * 0.07 - filigree * 0.08, 0.14, 0.86);
		float met = clamp(base_met * orm.b * (1.0 - ash_dust * 0.44) + filigree * 0.10, 0.20, 0.98);

		float st = clamp(status_strength, 0.0, 1.5);
		vec3 st_em = vec3(0.0);
		if (st > 0.005) {
			float st_pulse = 0.82 + 0.18 * sin(TIME * 6.4 + world_y * 9.5 + alb_sample.r * 6.28318);
			float st_vein = smoothstep(0.50, 0.88, alb_sample.r) * 0.26 + pow(1.0 - ndv, 2.0) * 0.88;
			col = mix(col, col * 0.48 + status_tint * 0.52, clamp(st * 0.34, 0.0, 0.48));
			rough = mix(rough, clamp(rough * 0.72, 0.14, 0.62), clamp(st * 0.42, 0.0, 0.50));
			st_em = status_tint * st_vein * st_pulse * min(st, 1.15) * 0.78;
		}

		float hf = clamp(hit_flash, 0.0, 1.2);
		vec3 hf_em = vec3(0.0);
		if (hf > 0.005) {
			vec3 flash_col = vec3(1.0, 0.88, 0.64);
			float flash_rim = pow(1.0 - ndv, 2.0);
			col = mix(col, mix(col, flash_col, 0.45), clamp(hf * 0.18, 0.0, 0.22));
			hf_em = flash_col * (0.04 + 0.96 * flash_rim) * hf * 0.88;
		}

		ALBEDO = col;
		METALLIC = met;
		ROUGHNESS = rough;
		SPECULAR = 0.64;
		AO = clamp(orm.r * (0.80 + 0.20 * up_catch), 0.44, 1.0);
		NORMAL_MAP = nrm_sample;
		NORMAL_MAP_DEPTH = u_normal_depth;
		EMISSION = st_em + hf_em;
	}
}
"""

# WebGL2-optimized weapon shader: merges Damascus Blade + Leather Grip into 1 draw via vertex COLOR.a
const _SHADER_WEAPON_PBR_WEB := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_orm_tex : repeat_enable, filter_linear_mipmap;

uniform vec3 u_base_color : source_color = vec3(0.46, 0.52, 0.60);
uniform vec3 u_edge_color : source_color = vec3(0.90, 0.94, 1.00);
uniform vec3 u_grip_color : source_color = vec3(0.11, 0.085, 0.07);
uniform float ember_glow = 0.0;
uniform vec4 ember_color : source_color = vec4(1.0, 0.72, 0.24, 1.0);
uniform float hit_flash = 0.0;

varying vec3 v_obj_nrm;
varying float v_is_blade;

void vertex() {
	v_obj_nrm = NORMAL;
	v_is_blade = COLOR.a;
}

void fragment() {
	if (v_is_blade < 0.5) {
		ALBEDO = u_grip_color;
		METALLIC = 0.08;
		ROUGHNESS = 0.84;
		SPECULAR = 0.35;
		EMISSION = vec3(0.0);
	} else {
		vec2 uv = vec2(UV.x * 2.0, UV.y * 5.0);
		vec4 alb = texture(u_albedo_tex, uv);
		vec3 orm = texture(u_orm_tex, uv).rgb;
		vec3 nrm = texture(u_normal_tex, uv).rgb;

		float edge_mask = pow(max(0.0, abs(sin(UV.x * PI * 2.0))), 2.6);
		float fuller_mask = pow(max(0.0, abs(cos(UV.x * PI * 2.0))), 4.0) * smoothstep(0.86, 0.64, UV.y);

		float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float rim = pow(1.0 - ndv, 2.4);
		float up_catch = clamp(v_obj_nrm.y * 0.5 + 0.5, 0.0, 1.0);

		vec3 col = mix(u_base_color, u_edge_color, clamp(edge_mask * 0.72 + rim * 0.40 + up_catch * 0.18, 0.0, 1.0));
		col *= (0.72 + 0.42 * alb.rgb);
		col = mix(col, u_base_color * 0.30, fuller_mask * 0.74);

		float eg = clamp(ember_glow, 0.0, 2.5);
		vec3 em = vec3(0.0);
		if (eg > 0.005) {
			float pulse = 0.76 + 0.24 * sin(TIME * 7.2 - UV.y * 8.5);
			float rune_veins = smoothstep(0.56, 0.88, alb.r) * (0.28 + 0.72 * fuller_mask) + smoothstep(0.35, 0.82, alb.a) * 0.55;
			float heat_mask = clamp(edge_mask * 0.72 + rune_veins * 0.88 + rim * 0.40, 0.0, 1.2) * pulse;
			vec3 hot_core = mix(ember_color.rgb, vec3(1.0, 0.94, 0.82), clamp(eg * 0.22 * edge_mask, 0.0, 0.55));
			em = hot_core * heat_mask * eg * 1.95;
		}
		float hf = clamp(hit_flash, 0.0, 1.2);
		if (hf > 0.005) {
			vec3 flash_col = vec3(1.0, 0.90, 0.70);
			col = mix(col, mix(col, flash_col, 0.44), clamp(hf * 0.18, 0.0, 0.22));
			em += flash_col * (0.05 + 0.95 * rim) * hf * 0.90;
		}

		ALBEDO = col;
		METALLIC = clamp(0.95 * orm.b - fuller_mask * 0.14, 0.55, 0.98);
		ROUGHNESS = clamp(mix(0.32, 0.14, edge_mask) * (0.74 + 0.52 * orm.g) + fuller_mask * 0.20, 0.10, 0.66);
		SPECULAR = 0.78;
		AO = clamp(orm.r * (1.0 - fuller_mask * 0.42), 0.35, 1.0);
		NORMAL_MAP = nrm;
		NORMAL_MAP_DEPTH = 0.34;
		EMISSION = em;
	}
}
"""


static func _make_armor_material(
	pbr: Dictionary,
	base_col: Color,
	edge_col: Color,
	filigree_col: Color,
	metallic: float,
	roughness: float,
	patina: float,
	filigree_strength: float,
	y_offset: float,
	ash_strength: float,
	normal_depth: float = 0.48
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_armor"]
	mat.set_shader_parameter("u_albedo_tex", pbr["armor_albedo"])
	mat.set_shader_parameter("u_normal_tex", pbr["armor_normal"])
	mat.set_shader_parameter("u_orm_tex", pbr["armor_orm"])
	mat.set_shader_parameter("u_base_color", Vector3(base_col.r, base_col.g, base_col.b))
	mat.set_shader_parameter("u_edge_color", Vector3(edge_col.r, edge_col.g, edge_col.b))
	mat.set_shader_parameter("u_filigree_color", Vector3(filigree_col.r, filigree_col.g, filigree_col.b))
	mat.set_shader_parameter("u_metallic", metallic)
	mat.set_shader_parameter("u_roughness", roughness)
	mat.set_shader_parameter("u_patina", patina)
	mat.set_shader_parameter("u_filigree_strength", filigree_strength)
	mat.set_shader_parameter("u_y_offset", y_offset)
	mat.set_shader_parameter("u_ash_strength", ash_strength)
	mat.set_shader_parameter("u_normal_depth", normal_depth)
	mat.set_shader_parameter("status_tint", Vector3(1.0, 1.0, 1.0))
	mat.set_shader_parameter("status_strength", 0.0)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


static func _make_weapon_material(
	pbr: Dictionary,
	base_col: Color,
	edge_col: Color,
	default_ember_col: Color
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_weapon"]
	mat.set_shader_parameter("u_albedo_tex", pbr["armor_albedo"])
	mat.set_shader_parameter("u_normal_tex", pbr["armor_normal"])
	mat.set_shader_parameter("u_orm_tex", pbr["armor_orm"])
	mat.set_shader_parameter("u_base_color", Vector3(base_col.r, base_col.g, base_col.b))
	mat.set_shader_parameter("u_edge_color", Vector3(edge_col.r, edge_col.g, edge_col.b))
	mat.set_shader_parameter("ember_glow", 0.0)
	mat.set_shader_parameter("ember_color", default_ember_col)
	mat.set_shader_parameter("hit_flash", 0.0)
	return mat


static func _make_chainmail_material(pbr: Dictionary, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = pbr["mail_albedo"]
	mat.normal_enabled = true
	mat.normal_texture = pbr["mail_normal"]
	mat.normal_scale = 0.95
	mat.ao_enabled = true
	mat.ao_texture = pbr["mail_orm"]
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness = 1.0
	mat.roughness_texture = pbr["mail_orm"]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.metallic = 0.92
	mat.metallic_texture = pbr["mail_orm"]
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.uv1_scale = Vector3(2.8, 2.8, 1.0)
	return mat


static func _make_cloak_material(
	cloth_col: Color,
	trim_col: Color,
	accent_col: Color,
	wind_amp: float
) -> ShaderMaterial:
	var pbr := _get_pbr_textures()
	var mat := ShaderMaterial.new()
	mat.shader = pbr["sh_cloak"]
	mat.set_shader_parameter("u_cloth_color", Vector3(cloth_col.r, cloth_col.g, cloth_col.b))
	mat.set_shader_parameter("u_trim_color", Vector3(trim_col.r, trim_col.g, trim_col.b))
	mat.set_shader_parameter("u_accent_color", Vector3(accent_col.r, accent_col.g, accent_col.b))
	mat.set_shader_parameter("u_wind_amp", wind_amp)
	mat.set_shader_parameter("wind_gust", 0.0)
	mat.set_shader_parameter("cloak_whip", 0.0)
	return mat


static func _make_mesh_node(node_name: String, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	return mi


static func _make_skinned_mesh_node(
	node_name: String,
	mesh: ArrayMesh,
	mat: Material,
	skin: Skin,
	casts_shadow: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.skin = skin
	mi.skeleton = NodePath("..")
	mi.extra_cull_margin = 2.2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build_skinned_knight_mesh(is_enemy: bool, part_bones: Array, with_trim_color: bool = false) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var colors := PackedColorArray()

	for entry in part_bones:
		var part_name: String = entry[0]
		var bone_idx: int = entry[1]
		var trim_flag: float = float(entry[2]) if entry.size() >= 3 else 0.0
		var v_start := verts.size()
		if part_name == "weapon_trim":
			_build_weapon_trim_geo(verts, norms, uvs, indices, is_enemy)
		elif part_name == "head_visor":
			_build_knight_visor_geo(verts, norms, uvs, indices, is_enemy)
		else:
			_append_joint_geo(verts, norms, uvs, indices, part_name, is_enemy)
		var v_added := verts.size() - v_start
		if v_added > 0:
			var b_old := bones.size()
			bones.resize(b_old + v_added * 4)
			weights.resize(b_old + v_added * 4)
			for i in v_added:
				var o := b_old + i * 4
				bones[o] = bone_idx
				bones[o + 1] = 0
				bones[o + 2] = 0
				bones[o + 3] = 0
				weights[o] = 1.0
				weights[o + 1] = 0.0
				weights[o + 2] = 0.0
				weights[o + 3] = 0.0
			if with_trim_color:
				var c_old := colors.size()
				colors.resize(c_old + v_added)
				var vcol := Color(0.0, 0.0, 0.0, 1.0)
				if trim_flag >= 2.5:
					vcol = Color(0.0, 0.0, 1.0, 1.0)
				elif trim_flag >= 1.5:
					vcol = Color(0.0, 1.0, 0.0, 1.0)
				elif trim_flag >= 0.5:
					vcol = Color(1.0, 0.0, 0.0, 1.0)
				for i in v_added:
					colors[c_old + i] = vcol

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	if with_trim_color and colors.size() == verts.size():
		arrays[Mesh.ARRAY_COLOR] = colors
	if verts.size() > 0:
		arrays[Mesh.ARRAY_TANGENT] = _compute_tangents(verts, norms, uvs, indices)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _build_merged_weapon_mesh(is_enemy: bool, offset: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()

	_build_weapon_blade_geo(verts, norms, uvs, indices, is_enemy)
	var blade_v := verts.size()
	_build_weapon_grip_geo(verts, norms, uvs, indices, is_enemy)
	var total_v := verts.size()
	_offset_verts(verts, offset)

	colors.resize(total_v)
	var c_blade := Color(1.0, 1.0, 1.0, 1.0)
	var c_grip := Color(0.0, 0.0, 0.0, 0.0)
	for i in blade_v:
		colors[i] = c_blade
	for i in range(blade_v, total_v):
		colors[i] = c_grip

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if total_v > 0:
		arrays[Mesh.ARRAY_TANGENT] = _compute_tangents(verts, norms, uvs, indices)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _build_merged_shield_mesh(is_enemy: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()

	_append_joint_geo(verts, norms, uvs, indices, "shield_iron", is_enemy)
	var iron_v := verts.size()
	_append_joint_geo(verts, norms, uvs, indices, "shield_trim", is_enemy)
	var total_v := verts.size()

	colors.resize(total_v)
	var c_iron := Color(0.0, 0.0, 0.0, 1.0)
	var c_trim := Color(1.0, 0.0, 0.0, 1.0)
	for i in iron_v:
		colors[i] = c_iron
	for i in range(iron_v, total_v):
		colors[i] = c_trim

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if total_v > 0:
		arrays[Mesh.ARRAY_TANGENT] = _compute_tangents(verts, norms, uvs, indices)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _offset_verts(verts: PackedVector3Array, delta: Vector3) -> void:
	if delta == Vector3.ZERO:
		return
	for i in range(verts.size()):
		verts[i] += delta


static func _build_part_mesh(builder_name: String, is_enemy: bool, offset: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	match builder_name:
		"_build_lower_iron_geo":
			_build_lower_iron_geo(verts, norms, uvs, indices, is_enemy)
		"_build_lower_trim_geo":
			_build_lower_trim_geo(verts, norms, uvs, indices, is_enemy)
		"_build_lower_under_geo":
			_build_lower_under_geo(verts, norms, uvs, indices, is_enemy)
		"_build_upper_iron_geo":
			_build_upper_iron_geo(verts, norms, uvs, indices, is_enemy)
		"_build_upper_trim_geo":
			_build_upper_trim_geo(verts, norms, uvs, indices, is_enemy)
		"_build_upper_under_geo":
			_build_upper_under_geo(verts, norms, uvs, indices, is_enemy)
		"_build_knight_visor_geo":
			_build_knight_visor_geo(verts, norms, uvs, indices, is_enemy)
		"_build_weapon_blade_geo":
			_build_weapon_blade_geo(verts, norms, uvs, indices, is_enemy)
		"_build_weapon_trim_geo":
			_build_weapon_trim_geo(verts, norms, uvs, indices, is_enemy)
		"_build_weapon_grip_geo":
			_build_weapon_grip_geo(verts, norms, uvs, indices, is_enemy)
	_offset_verts(verts, offset)
	return _build_mesh(verts, norms, uvs, indices, true)


static func _build_joint_mesh(part: String, is_enemy: bool, offset: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	_append_joint_geo(verts, norms, uvs, indices, part, is_enemy)
	_offset_verts(verts, offset)
	return _build_mesh(verts, norms, uvs, indices, true)


static func _append_joint_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	part: String,
	is_enemy: bool
) -> void:
	# Per-joint articulated mesh builder with sculpted seam-sealing balls/cuffs
	# so extreme 90..130 deg combat poses never expose hollow gaps or detached limbs.

	var pose := _knight_pose(is_enemy)
	var torso_origin: Vector3 = pose["torso_origin"]
	var hip_l: Vector3 = pose["hip_l"]
	var hip_r: Vector3 = pose["hip_r"]
	var knee_l: Vector3 = pose["knee_l"]
	var knee_r: Vector3 = pose["knee_r"]
	var ankle_l: Vector3 = pose["ankle_l"]
	var ankle_r: Vector3 = pose["ankle_r"]
	var shld_l: Vector3 = pose["shld_l"]
	var shld_r: Vector3 = pose["shld_r"]
	var elbow_l: Vector3 = pose["elbow_l"]
	var elbow_r: Vector3 = pose["elbow_r"]
	var wrist_l: Vector3 = pose["wrist_l"]
	var wrist_r: Vector3 = pose["wrist_r"]
	var hand_l: Vector3 = pose["hand_l"]
	var hand_r: Vector3 = pose["hand_r"]
	var head_y: float = pose["head_y"]
	var sc: float = pose["bulk"]
	var hy: float = torso_origin.y

	match part:
		"pelvis_iron":
			_append_faulds_and_tassets(verts, norms, uvs, indices, is_enemy, pose)
		"pelvis_trim":
			_append_ring_band(verts, norms, uvs, indices,
				Vector3(0.002, hy - 0.18, 0.0), 0.194 * sc, 0.240 * sc, 0.020, 0.014, 16)
		"pelvis_under":
			# Chainmail hauberk skirt + waist-seam core overlapping into lower cuirass
			_append_limb_tube(verts, norms, uvs, indices,
				Vector3(0.0, hy - 0.22, 0.0), Vector3(0.0, hy + 0.045, 0.0),
				[0.165 * sc, 0.162 * sc, 0.148 * sc],
				[0.200 * sc, 0.194 * sc, 0.178 * sc], 14)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				Vector3(0.005, hy + 0.02, 0.0), 0.132 * sc, 0.078 * sc, 0.162 * sc, 12)
		"torso_iron":
			_append_cuirass(verts, norms, uvs, indices, is_enemy, pose)
			_append_gorget(verts, norms, uvs, indices, pose)
		"torso_trim":
			var k_bot := _cuirass_front_pt(0, 0.0, pose) + Vector3(0.010, 0.04, 0.0)
			var k_mid := _cuirass_front_pt(3, 0.0, pose) + Vector3(0.012, 0.0, 0.0)
			var k_top := _cuirass_front_pt(4, 0.0, pose) + Vector3(0.010, 0.01, 0.0)
			var v_left := _cuirass_front_pt(4, -0.82, pose) + Vector3(0.008, 0.01, -0.006)
			var v_right := _cuirass_front_pt(4, 0.82, pose) + Vector3(0.008, 0.01, 0.006)
			_append_oriented_bevel_strip(verts, norms, uvs, indices, k_bot, k_mid, 0.016, 0.014)
			_append_oriented_bevel_strip(verts, norms, uvs, indices, k_mid, k_top, 0.016, 0.014)
			_append_oriented_bevel_strip(verts, norms, uvs, indices, k_mid + Vector3(-0.005, 0.025, 0.0), v_left, 0.014, 0.012)
			_append_oriented_bevel_strip(verts, norms, uvs, indices, k_mid + Vector3(-0.005, 0.025, 0.0), v_right, 0.014, 0.012)
			_append_ring_band(verts, norms, uvs, indices,
				Vector3(0.022, 1.548 + head_y, 0.0), 0.124 * sc, 0.118 * sc, 0.024, 0.014, 14)
			_append_diamond_medallion(verts, norms, uvs, indices,
				_cuirass_front_pt(4, -0.78, pose) + Vector3(0.012, 0.032, -0.008), 0.024, 0.028, 0.014)
			_append_diamond_medallion(verts, norms, uvs, indices,
				_cuirass_front_pt(4, 0.78, pose) + Vector3(0.012, 0.032, 0.008), 0.024, 0.028, 0.014)
			var belt_y := hy + 0.015
			_append_diamond_medallion(verts, norms, uvs, indices,
				Vector3(0.175 * sc, belt_y, 0.0), 0.044, 0.048, 0.022)
			_append_oriented_box(verts, norms, uvs, indices,
				Vector3(0.035, belt_y, -0.198 * sc), Vector3(0.054, 0.048, 0.024), Vector3.ZERO)
			_append_oriented_box(verts, norms, uvs, indices,
				Vector3(0.010, belt_y, 0.198 * sc), Vector3(0.054, 0.048, 0.024), Vector3.ZERO)
		"torso_under":
			var belt_y := hy + 0.015
			_append_ring_band(verts, norms, uvs, indices,
				Vector3(0.005, belt_y, 0.0), 0.164 * sc, 0.196 * sc, 0.068, 0.020, 16)
			_append_limb_tube(verts, norms, uvs, indices,
				Vector3(0.015, 1.46 + head_y, 0.0), Vector3(0.025, 1.60 + head_y, 0.0),
				[0.092 * sc, 0.086 * sc, 0.082 * sc],
				[0.092 * sc, 0.086 * sc, 0.082 * sc], 12)
			# Armpit / clavicle chainmail socket gussets sealing extreme overhead arm raises
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				shld_l + Vector3(0.0, -0.015, 0.030), 0.084 * sc, 0.082 * sc, 0.072 * sc, 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				shld_r + Vector3(0.0, -0.015, -0.030), 0.086 * sc, 0.082 * sc, 0.072 * sc, 10)
		"head_iron":
			_append_greathelm(verts, norms, uvs, indices, is_enemy, pose)
			if is_enemy:
				_append_crucible_horn(verts, norms, uvs, indices, -1.0, pose)
				_append_crucible_horn(verts, norms, uvs, indices, 1.0, pose)
		"head_trim":
			_append_helm_crest_and_brow(verts, norms, uvs, indices, is_enemy, pose)
		"head_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				Vector3(0.02, 1.54 + head_y, 0.0), 0.088 * sc, 0.072 * sc, 0.086 * sc, 10)
		"shoulder_r_iron":
			_append_pauldron(verts, norms, uvs, indices, shld_r, 1.0, is_enemy)
			_append_limb_tube(verts, norms, uvs, indices, shld_r, elbow_r,
				[0.078 * sc, 0.072 * sc, 0.066 * sc, 0.059 * sc],
				[0.074 * sc, 0.068 * sc, 0.062 * sc, 0.056 * sc], 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				shld_r, 0.082 * sc, 0.080 * sc, 0.080 * sc, 10)
		"shoulder_r_trim":
			_append_pauldron_trim(verts, norms, uvs, indices, shld_r, 1.0, is_enemy)
		"shoulder_r_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				shld_r + Vector3(0.0, -0.012, -0.014), 0.076 * sc, 0.074 * sc, 0.078 * sc, 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				elbow_r, 0.058 * sc, 0.058 * sc, 0.056 * sc, 8)
		"elbow_r_iron":
			_append_limb_tube(verts, norms, uvs, indices, elbow_r, wrist_r,
				[0.059 * sc, 0.067 * sc, 0.062 * sc, 0.054 * sc],
				[0.056 * sc, 0.063 * sc, 0.058 * sc, 0.052 * sc], 10)
			_append_couter(verts, norms, uvs, indices, elbow_r + Vector3(-0.022, -0.008, 0.016 * sc), 1.0, sc)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				elbow_r, 0.060 * sc, 0.060 * sc, 0.058 * sc, 10)
		"elbow_r_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				elbow_r, 0.056 * sc, 0.056 * sc, 0.054 * sc, 8)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				wrist_r, 0.050 * sc, 0.048 * sc, 0.048 * sc, 8)
		"hand_r_iron":
			_append_gauntlet(verts, norms, uvs, indices, wrist_r, hand_r, 1.0, sc)
		"shoulder_l_iron":
			_append_pauldron(verts, norms, uvs, indices, shld_l, -1.0, is_enemy)
			_append_limb_tube(verts, norms, uvs, indices, shld_l, elbow_l,
				[0.076 * sc, 0.070 * sc, 0.064 * sc, 0.057 * sc],
				[0.072 * sc, 0.066 * sc, 0.060 * sc, 0.054 * sc], 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				shld_l, 0.080 * sc, 0.078 * sc, 0.078 * sc, 10)
		"shoulder_l_trim":
			_append_pauldron_trim(verts, norms, uvs, indices, shld_l, -1.0, is_enemy)
		"shoulder_l_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				shld_l + Vector3(0.0, -0.012, 0.014), 0.074 * sc, 0.072 * sc, 0.076 * sc, 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				elbow_l, 0.056 * sc, 0.056 * sc, 0.054 * sc, 8)
		"elbow_l_iron":
			_append_limb_tube(verts, norms, uvs, indices, elbow_l, wrist_l,
				[0.057 * sc, 0.065 * sc, 0.060 * sc, 0.052 * sc],
				[0.054 * sc, 0.061 * sc, 0.056 * sc, 0.050 * sc], 10)
			_append_couter(verts, norms, uvs, indices, elbow_l + Vector3(-0.022, -0.008, -0.016 * sc), -1.0, sc)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				elbow_l, 0.058 * sc, 0.058 * sc, 0.056 * sc, 10)
		"elbow_l_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				elbow_l, 0.054 * sc, 0.054 * sc, 0.052 * sc, 8)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				wrist_l, 0.048 * sc, 0.046 * sc, 0.046 * sc, 8)
		"hand_l_iron":
			_append_gauntlet(verts, norms, uvs, indices, wrist_l, hand_l, -1.0, sc)
		"shield_iron":
			_append_heater_shield_plate(verts, norms, uvs, indices, is_enemy)
		"shield_trim":
			_append_heater_shield_trim(verts, norms, uvs, indices, is_enemy)
		"hip_l_iron":
			_append_limb_tube(verts, norms, uvs, indices, knee_l, hip_l,
				[0.072 * sc, 0.090 * sc, 0.100 * sc, 0.094 * sc],
				[0.068 * sc, 0.086 * sc, 0.096 * sc, 0.092 * sc], 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				hip_l, 0.096 * sc, 0.092 * sc, 0.094 * sc, 10)
		"hip_l_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				hip_l + Vector3(0.0, 0.012, 0.016), 0.092 * sc, 0.090 * sc, 0.092 * sc, 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				knee_l, 0.072 * sc, 0.072 * sc, 0.068 * sc, 8)
		"knee_l_iron":
			_append_limb_tube(verts, norms, uvs, indices, ankle_l, knee_l,
				[0.056 * sc, 0.074 * sc, 0.082 * sc, 0.070 * sc],
				[0.052 * sc, 0.068 * sc, 0.076 * sc, 0.065 * sc], 10)
			_append_poleyn(verts, norms, uvs, indices, knee_l + Vector3(0.050 * sc, 0.005, -0.006), -1.0, sc)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				knee_l, 0.073 * sc, 0.073 * sc, 0.069 * sc, 10)
		"knee_l_trim":
			_append_oriented_bevel_strip(verts, norms, uvs, indices,
				knee_l + Vector3(0.098 * sc, -0.058, -0.006), knee_l + Vector3(0.098 * sc, 0.064, -0.006), 0.013, 0.015)
			_append_oriented_bevel_strip(verts, norms, uvs, indices,
				ankle_l + Vector3(0.066 * sc, 0.06, -0.004), knee_l + Vector3(0.076 * sc, -0.065, -0.006), 0.010, 0.011)
		"knee_l_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				knee_l + Vector3(-0.014, 0.0, 0.0), 0.068 * sc, 0.068 * sc, 0.064 * sc, 8)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				ankle_l, 0.058 * sc, 0.056 * sc, 0.054 * sc, 8)
		"foot_l_iron":
			_append_sabaton(verts, norms, uvs, indices, ankle_l, deg_to_rad(12.0), sc)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				ankle_l, 0.060 * sc, 0.056 * sc, 0.056 * sc, 8)
		"hip_r_iron":
			_append_limb_tube(verts, norms, uvs, indices, knee_r, hip_r,
				[0.072 * sc, 0.090 * sc, 0.100 * sc, 0.094 * sc],
				[0.068 * sc, 0.086 * sc, 0.096 * sc, 0.092 * sc], 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				hip_r, 0.096 * sc, 0.092 * sc, 0.094 * sc, 10)
		"hip_r_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				hip_r + Vector3(0.0, 0.012, -0.016), 0.092 * sc, 0.090 * sc, 0.092 * sc, 10)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				knee_r, 0.072 * sc, 0.072 * sc, 0.068 * sc, 8)
		"knee_r_iron":
			_append_limb_tube(verts, norms, uvs, indices, ankle_r, knee_r,
				[0.056 * sc, 0.074 * sc, 0.082 * sc, 0.070 * sc],
				[0.052 * sc, 0.068 * sc, 0.076 * sc, 0.065 * sc], 10)
			_append_poleyn(verts, norms, uvs, indices, knee_r + Vector3(0.050 * sc, 0.005, 0.008), 1.0, sc)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				knee_r, 0.073 * sc, 0.073 * sc, 0.069 * sc, 10)
		"knee_r_trim":
			_append_oriented_bevel_strip(verts, norms, uvs, indices,
				knee_r + Vector3(0.098 * sc, -0.058, 0.008), knee_r + Vector3(0.098 * sc, 0.064, 0.008), 0.013, 0.015)
			_append_oriented_bevel_strip(verts, norms, uvs, indices,
				ankle_r + Vector3(0.064 * sc, 0.06, 0.006), knee_r + Vector3(0.076 * sc, -0.065, 0.008), 0.010, 0.011)
		"knee_r_under":
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				knee_r + Vector3(-0.014, 0.0, 0.0), 0.068 * sc, 0.068 * sc, 0.064 * sc, 8)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				ankle_r, 0.058 * sc, 0.056 * sc, 0.054 * sc, 8)
		"foot_r_iron":
			_append_sabaton(verts, norms, uvs, indices, ankle_r, deg_to_rad(-26.0), sc)
			_append_joint_ellipsoid(verts, norms, uvs, indices,
				ankle_r, 0.060 * sc, 0.056 * sc, 0.056 * sc, 8)


static func _append_joint_ellipsoid(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	rx: float,
	ry: float,
	rz: float,
	sides: int = 10
) -> void:
	# Smooth CW outward ellipsoidal joint seal (0 degenerate tris)
	var lat_fracs: Array[float] = [-0.74, -0.34, 0.34, 0.74]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for k in range(lat_fracs.size()):
		var sf := lat_fracs[k]
		var r_ring := sqrt(maxf(0.04, 1.0 - sf * sf))
		rings.append(_ellipse_ring(
			center + Vector3(0.0, sf * ry, 0.0),
			Vector3.RIGHT, Vector3.BACK,
			rx * r_ring, rz * r_ring, sides
		))
		uv_vs.append(0.15 + 0.70 * float(k) / float(lat_fracs.size() - 1))
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true,
		center - Vector3(0.0, ry, 0.0), center + Vector3(0.0, ry, 0.0))


static func _shield_frame(is_enemy: bool) -> Dictionary:
	# Sculpted Gothic Heater Shield frame in OffhandPivot local space (origin = hand_l):
	# Hugs the outer left forearm facing outward-left-forward at rest, and swings cleanly
	# forward (+X) to guard the chest when the left arm raises for block / parry.
	var sc := 1.08 if is_enemy else 0.94
	var center := Vector3(-0.072, -0.025, -0.118 if is_enemy else -0.105)
	var sh_out := Vector3(0.42, 0.05, -0.905).normalized()
	var up_raw := Vector3(0.04, 1.0, 0.04)
	var sh_up := (up_raw - sh_out * sh_out.dot(up_raw)).normalized()
	# Right-handed frame (ax_x = sh_out, ax_y = sh_up, ax_z = sh_lat = sh_out x sh_up)
	var sh_lat := sh_out.cross(sh_up).normalized()
	return {
		"center": center,
		"out": sh_out,
		"up": sh_up,
		"lat": sh_lat,
		"half_h": 0.365 * sc,
		"width": 0.455 * sc,
		"thick": 0.026 * sc,
		"curve_d": 0.058 * sc,
		"keel": 0.024 * sc,
	}


static func _shield_half_width(v: float, full_w: float) -> float:
	# Authentic Gothic heater contour: sharp pointed bottom tip swelling into broad upper cheeks
	if v < 0.22:
		return lerpf(0.055, 0.265, v / 0.22) * full_w
	elif v < 0.50:
		return lerpf(0.265, 0.435, (v - 0.22) / 0.28) * full_w
	elif v < 0.78:
		return lerpf(0.435, 0.500, (v - 0.50) / 0.28) * full_w
	elif v < 0.94:
		return 0.500 * full_w
	return lerpf(0.500, 0.468, (v - 0.94) / 0.06) * full_w


static func _shield_surface_pt(sf: Dictionary, v: float, u_lat: float, out_extra: float = 0.0) -> Vector3:
	var center: Vector3 = sf["center"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var half_h: float = sf["half_h"]
	var full_w: float = sf["width"]
	var thick: float = sf["thick"]
	var curve_d: float = sf["curve_d"]
	var keel: float = sf["keel"]
	var y_loc := lerpf(-half_h * 0.92, half_h, v)
	var hw := _shield_half_width(v, full_w)
	var wrap := -curve_d * (u_lat * u_lat)
	var front := thick * 0.55 + keel * (1.0 - absf(u_lat)) + wrap + out_extra
	return center + sh_up * y_loc + sh_lat * (u_lat * hw) + sh_out * front


static func _append_heater_shield_plate(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var sf := _shield_frame(is_enemy)
	var center: Vector3 = sf["center"]
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var half_h: float = sf["half_h"]
	var full_w: float = sf["width"]
	var thick: float = sf["thick"]
	var curve_d: float = sf["curve_d"]
	var keel: float = sf["keel"]

	var vs: Array[float] = [0.00, 0.22, 0.48, 0.74, 0.92, 1.00]
	var rings: Array = []
	for v in vs:
		var y_loc := lerpf(-half_h * 0.92, half_h, v)
		var hw := _shield_half_width(v, full_w)
		var w_mid := hw * 0.55
		var wrap_mid := -curve_d * (0.55 * 0.55)
		var wrap_edge := -curve_d
		var fx0 := thick * 0.55 + keel
		var fxm := thick * 0.55 + keel * 0.45 + wrap_mid
		var fxe := thick * 0.12 + wrap_edge
		var bx0 := -thick * 0.45
		var bxm := -thick * 0.45 + wrap_mid
		var base_c := center + sh_up * y_loc
		# 8-vertex closed perimeter ordered +sh_out -> +sh_lat -> -sh_out -> -sh_lat (CW outward!)
		rings.append(PackedVector3Array([
			base_c + sh_out * fx0,
			base_c + sh_out * fxm + sh_lat * w_mid,
			base_c + sh_out * fxe + sh_lat * hw,
			base_c + sh_out * bxm + sh_lat * w_mid,
			base_c + sh_out * bx0,
			base_c + sh_out * bxm - sh_lat * w_mid,
			base_c + sh_out * fxe - sh_lat * hw,
			base_c + sh_out * fxm - sh_lat * w_mid,
		]))

	var bot_apex := center - sh_up * half_h + sh_out * (thick * 0.20)
	var top_apex := center + sh_up * (half_h + 0.014) + sh_out * (thick * 0.12 - curve_d * 0.25)
	_append_loft(verts, norms, uvs, indices, rings, vs, false, true, true, bot_apex, top_apex)

	# Inner forearm grip handle & steel bracer strap on the back face (-sh_out)
	var strap_c := center - sh_out * (thick * 0.45 + 0.024)
	_append_basis_box(verts, norms, uvs, indices,
		strap_c, sh_out, sh_up, sh_lat, Vector3(0.024, 0.16, 0.048))


static func _append_heater_shield_trim(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var sf := _shield_frame(is_enemy)
	var sh_out: Vector3 = sf["out"]
	var sh_up: Vector3 = sf["up"]
	var sh_lat: Vector3 = sf["lat"]
	var sc := 1.18 if is_enemy else 1.0

	# 1. Central vertical gilded Gothic keel rib
	var v_bot := _shield_surface_pt(sf, 0.04, 0.0, 0.008)
	var v_mid := _shield_surface_pt(sf, 0.62, 0.0, 0.010)
	var v_top := _shield_surface_pt(sf, 0.98, 0.0, 0.008)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, v_bot, v_mid, 0.013 * sc, 0.012 * sc)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, v_mid, v_top, 0.013 * sc, 0.012 * sc)

	# 2. Horizontal gilded Gothic cross-rib across upper third following concave shield wrap
	var h_l := _shield_surface_pt(sf, 0.62, -0.94, 0.008)
	var h_lm := _shield_surface_pt(sf, 0.62, -0.48, 0.009)
	var h_rm := _shield_surface_pt(sf, 0.62, 0.48, 0.009)
	var h_r := _shield_surface_pt(sf, 0.62, 0.94, 0.008)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, h_l, h_lm, 0.012 * sc, 0.011 * sc)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, h_lm, v_mid, 0.013 * sc, 0.012 * sc)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, v_mid, h_rm, 0.013 * sc, 0.012 * sc)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, h_rm, h_r, 0.012 * sc, 0.011 * sc)

	# 3. Faceted central Gothic diamond shield boss (umbo) at the cross intersection
	# Right-handed frame advancing along +sh_out: (ax_x = sh_lat, ax_y = sh_out, ax_z = sh_up)
	var boss_c := _shield_surface_pt(sf, 0.62, 0.0, 0.006)
	var br := 0.048 * sc
	var bh := 0.058 * sc
	var boss_r0 := PackedVector3Array([
		boss_c + sh_lat * br,
		boss_c + sh_up * bh,
		boss_c - sh_lat * br,
		boss_c - sh_up * bh,
	])
	var boss_r1 := PackedVector3Array([
		boss_c + sh_out * (0.020 * sc) + sh_lat * (br * 0.52),
		boss_c + sh_out * (0.020 * sc) + sh_up * (bh * 0.52),
		boss_c + sh_out * (0.020 * sc) - sh_lat * (br * 0.52),
		boss_c + sh_out * (0.020 * sc) - sh_up * (bh * 0.52),
	])
	_append_loft(verts, norms, uvs, indices, [boss_r0, boss_r1], [0.0, 1.0], false, true, true,
		boss_c - sh_out * (0.008 * sc), boss_c + sh_out * (0.036 * sc))

	# 4. Gilded outer rim framing strips (top brow + left/right tapered heater flanks)
	var top_l := _shield_surface_pt(sf, 0.99, -0.96, 0.005)
	var top_r := _shield_surface_pt(sf, 0.99, 0.96, 0.005)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, top_l, v_top, 0.012 * sc, 0.012 * sc)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, v_top, top_r, 0.012 * sc, 0.012 * sc)

	var flank_vs: Array[float] = [0.02, 0.25, 0.55, 0.85, 0.99]
	for side_v in [-1.0, 1.0]:
		var u_edge: float = side_v * 0.96
		for k in range(flank_vs.size() - 1):
			var p0 := _shield_surface_pt(sf, flank_vs[k], u_edge, 0.004)
			var p1 := _shield_surface_pt(sf, flank_vs[k + 1], u_edge, 0.004)
			_append_oriented_bevel_strip(verts, norms, uvs, indices, p0, p1, 0.011 * sc, 0.011 * sc)


# ==============================================================================
# Distinct Heroic Dark-Fantasy Combat Poses (Caster vs. Crucible Boss)
# ==============================================================================

static func _knight_pose(is_enemy: bool) -> Dictionary:
	if is_enemy:
		# Imposing Crucible / Black Knight boss stance: wider braced legs, broader
		# squared shoulders, coiled heavy executioner greatsword poised to cleave.
		return {
			"torso_origin": Vector3(0.0, 0.99, 0.0),
			"hip_l": Vector3(0.03, 0.96, -0.132),
			"hip_r": Vector3(-0.04, 0.96, 0.132),
			"knee_l": Vector3(0.14, 0.51, -0.172),
			"knee_r": Vector3(-0.05, 0.50, 0.180),
			"ankle_l": Vector3(0.10, 0.10, -0.185),
			"ankle_r": Vector3(-0.17, 0.10, 0.195),
			"shld_l": Vector3(0.045, 1.46, -0.282),
			"shld_r": Vector3(-0.025, 1.46, 0.282),
			"elbow_l": Vector3(0.05, 1.17, -0.365),
			"elbow_r": Vector3(-0.06, 1.17, 0.370),
			"wrist_l": Vector3(0.24, 1.09, -0.285),
			"wrist_r": Vector3(0.24, 1.14, 0.300),
			"hand_l": Vector3(0.30, 1.08, -0.245),
			"hand_r": Vector3(0.31, 1.15, 0.280),
			"head_y": 0.055,
			"bulk": 1.08,
		}
	# Dynamic combat-ready Tarnished Knight dueling stance: angled shoulders
	# (left shoulder forward, sword arm coiled in forward-angled guard), braced legs.
	return {
		"torso_origin": Vector3(0.0, 0.95, 0.0),
		"hip_l": Vector3(0.04, 0.93, -0.115),
		"hip_r": Vector3(-0.04, 0.93, 0.115),
		"knee_l": Vector3(0.17, 0.50, -0.148),
		"knee_r": Vector3(-0.03, 0.49, 0.160),
		"ankle_l": Vector3(0.13, 0.10, -0.158),
		"ankle_r": Vector3(-0.16, 0.10, 0.172),
		"shld_l": Vector3(0.068, 1.41, -0.248),
		"shld_r": Vector3(-0.032, 1.41, 0.252),
		"elbow_l": Vector3(0.05, 1.15, -0.330),
		"elbow_r": Vector3(-0.06, 1.14, 0.338),
		"wrist_l": Vector3(0.25, 1.11, -0.248),
		"wrist_r": Vector3(0.24, 1.09, 0.275),
		"hand_l": Vector3(0.31, 1.12, -0.208),
		"hand_r": Vector3(0.30, 1.10, 0.252),
		"head_y": 0.0,
		"bulk": 1.0,
	}


static func _sword_frame(is_enemy: bool) -> Dictionary:
	var pose := _knight_pose(is_enemy)
	var origin: Vector3 = pose["hand_r"]
	# Caster: sleek forward-upward dueling guard; Enemy: imposing higher sweeping executioner angle
	var dir := (Vector3(0.84, 0.51, -0.18) if is_enemy else Vector3(0.90, 0.40, -0.16)).normalized()
	var up_ref := (Vector3(-0.28, 0.92, 0.26) if is_enemy else Vector3(-0.22, 0.94, 0.25)).normalized()
	var side := dir.cross(up_ref).normalized()
	var blade_up := side.cross(dir).normalized()
	return {
		"origin": origin,
		"dir": dir,
		"up": blade_up,
		"side": side,
	}


# ==============================================================================
# Lower Body Geometry (Grounded Sabatons, Greaves, Poleyns, Cuisses, Tassets)
# ==============================================================================

static func _build_lower_iron_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var pose := _knight_pose(is_enemy)
	var hip_l: Vector3 = pose["hip_l"]
	var hip_r: Vector3 = pose["hip_r"]
	var knee_l: Vector3 = pose["knee_l"]
	var knee_r: Vector3 = pose["knee_r"]
	var ankle_l: Vector3 = pose["ankle_l"]
	var ankle_r: Vector3 = pose["ankle_r"]
	var sc: float = pose["bulk"]

	# 1. Pointed Gothic Sabatons planted cleanly at y = 0.0
	_append_sabaton(verts, norms, uvs, indices, ankle_l, deg_to_rad(12.0), sc)
	_append_sabaton(verts, norms, uvs, indices, ankle_r, deg_to_rad(-26.0), sc)

	# 2. Anatomically Contoured Fluted Greaves & Thigh Cuisses
	_append_limb_tube(verts, norms, uvs, indices, ankle_l, knee_l,
		[0.056 * sc, 0.074 * sc, 0.082 * sc, 0.070 * sc],
		[0.052 * sc, 0.068 * sc, 0.076 * sc, 0.065 * sc], 10)
	_append_limb_tube(verts, norms, uvs, indices, ankle_r, knee_r,
		[0.056 * sc, 0.074 * sc, 0.082 * sc, 0.070 * sc],
		[0.052 * sc, 0.068 * sc, 0.076 * sc, 0.065 * sc], 10)
	_append_limb_tube(verts, norms, uvs, indices, knee_l, hip_l,
		[0.072 * sc, 0.090 * sc, 0.100 * sc, 0.094 * sc],
		[0.068 * sc, 0.086 * sc, 0.096 * sc, 0.092 * sc], 10)
	_append_limb_tube(verts, norms, uvs, indices, knee_r, hip_r,
		[0.072 * sc, 0.090 * sc, 0.100 * sc, 0.094 * sc],
		[0.068 * sc, 0.086 * sc, 0.096 * sc, 0.092 * sc], 10)

	# 3. Sculpted Pointed Gothic Knee Poleyns (front armored knee cap + outer fan wing)
	_append_poleyn(verts, norms, uvs, indices, knee_l + Vector3(0.050 * sc, 0.005, -0.006), -1.0, sc)
	_append_poleyn(verts, norms, uvs, indices, knee_r + Vector3(0.050 * sc, 0.005, 0.008), 1.0, sc)

	# 4. Articulated Stepped Steel Faulds & Hanging Beveled Tasset Plates
	_append_faulds_and_tassets(verts, norms, uvs, indices, is_enemy, pose)


static func _build_lower_trim_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var pose := _knight_pose(is_enemy)
	var knee_l: Vector3 = pose["knee_l"]
	var knee_r: Vector3 = pose["knee_r"]
	var ankle_l: Vector3 = pose["ankle_l"]
	var ankle_r: Vector3 = pose["ankle_r"]
	var sc: float = pose["bulk"]

	# 1. Knee poleyn tarnished-gold medial ridges & shin guard strips
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		knee_l + Vector3(0.098 * sc, -0.058, -0.006), knee_l + Vector3(0.098 * sc, 0.064, -0.006), 0.013, 0.015)
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		knee_r + Vector3(0.098 * sc, -0.058, 0.008), knee_r + Vector3(0.098 * sc, 0.064, 0.008), 0.013, 0.015)

	# 2. Greave front bronze/gold crest ridges down the shin
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		ankle_l + Vector3(0.066 * sc, 0.06, -0.004), knee_l + Vector3(0.076 * sc, -0.065, -0.006), 0.010, 0.011)
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		ankle_r + Vector3(0.064 * sc, 0.06, 0.006), knee_r + Vector3(0.076 * sc, -0.065, 0.008), 0.010, 0.011)

	# 3. Fauld lower scalloped gold-trim band
	var hy: float = pose["torso_origin"].y
	_append_ring_band(verts, norms, uvs, indices,
		Vector3(0.002, hy - 0.18, 0.0), 0.194 * sc, 0.240 * sc, 0.020, 0.014, 16)


static func _build_lower_under_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var pose := _knight_pose(is_enemy)
	var hy: float = pose["torso_origin"].y
	var sc: float = pose["bulk"]
	# Riveted iron chainmail hauberk skirt & pelvis under-layer sealing thigh/hip joints
	_append_limb_tube(verts, norms, uvs, indices,
		Vector3(0.0, hy - 0.22, 0.0), Vector3(0.0, hy + 0.02, 0.0),
		[0.165 * sc, 0.162 * sc, 0.148 * sc],
		[0.200 * sc, 0.194 * sc, 0.178 * sc], 14)


# ==============================================================================
# Upper Body Geometry (Cuirass, Pauldrons, Arms, Gauntlets, Sallet/Crucible Helm)
# ==============================================================================

static func _build_upper_iron_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var pose := _knight_pose(is_enemy)
	var shld_l: Vector3 = pose["shld_l"]
	var shld_r: Vector3 = pose["shld_r"]
	var elbow_l: Vector3 = pose["elbow_l"]
	var elbow_r: Vector3 = pose["elbow_r"]
	var wrist_l: Vector3 = pose["wrist_l"]
	var wrist_r: Vector3 = pose["wrist_r"]
	var hand_l: Vector3 = pose["hand_l"]
	var hand_r: Vector3 = pose["hand_r"]
	var sc: float = pose["bulk"]

	# 1. Layered Fluted Gothic Breastplate / Cuirass
	_append_cuirass(verts, norms, uvs, indices, is_enemy, pose)

	# 2. Layered Fluted Gorget Collar (throat & jaw guard)
	_append_gorget(verts, norms, uvs, indices, pose)

	# 3. Multi-Lame Curved Gothic Pauldrons (+ sculpted winged Crucible fins for enemy)
	_append_pauldron(verts, norms, uvs, indices, shld_l, -1.0, is_enemy)
	_append_pauldron(verts, norms, uvs, indices, shld_r, 1.0, is_enemy)

	# 4. Articulated Arms: Rerebraces, Sleek Pointed Couters, Vambraces & Flared Gauntlets
	_append_limb_tube(verts, norms, uvs, indices, shld_l, elbow_l,
		[0.076 * sc, 0.070 * sc, 0.064 * sc, 0.057 * sc],
		[0.072 * sc, 0.066 * sc, 0.060 * sc, 0.054 * sc], 10)
	_append_limb_tube(verts, norms, uvs, indices, shld_r, elbow_r,
		[0.078 * sc, 0.072 * sc, 0.066 * sc, 0.059 * sc],
		[0.074 * sc, 0.068 * sc, 0.062 * sc, 0.056 * sc], 10)
	_append_limb_tube(verts, norms, uvs, indices, elbow_l, wrist_l,
		[0.057 * sc, 0.065 * sc, 0.060 * sc, 0.052 * sc],
		[0.054 * sc, 0.061 * sc, 0.056 * sc, 0.050 * sc], 10)
	_append_limb_tube(verts, norms, uvs, indices, elbow_r, wrist_r,
		[0.059 * sc, 0.067 * sc, 0.062 * sc, 0.054 * sc],
		[0.056 * sc, 0.063 * sc, 0.058 * sc, 0.052 * sc], 10)

	# Flared Gothic gauntlet cuffs & armored knuckle fists
	_append_gauntlet(verts, norms, uvs, indices, wrist_l, hand_l, -1.0, sc)
	_append_gauntlet(verts, norms, uvs, indices, wrist_r, hand_r, 1.0, sc)

	# Sleek contoured elbow couters hugging the elbow joint (never bulbous balls)
	_append_couter(verts, norms, uvs, indices, elbow_l + Vector3(-0.022, -0.008, -0.016 * sc), -1.0, sc)
	_append_couter(verts, norms, uvs, indices, elbow_r + Vector3(-0.022, -0.008, 0.016 * sc), 1.0, sc)

	# 5. Sculpted Gothic Sallet / Armet Greathelm with Overhanging Visor Brow & Swept Tail
	_append_greathelm(verts, norms, uvs, indices, is_enemy, pose)

	# 6. Enemy Boss Variant: Sweeping Muscular Crucible Twin Curved Horns
	if is_enemy:
		_append_crucible_horn(verts, norms, uvs, indices, -1.0, pose)
		_append_crucible_horn(verts, norms, uvs, indices, 1.0, pose)


static func _build_upper_trim_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var pose := _knight_pose(is_enemy)
	var shld_l: Vector3 = pose["shld_l"]
	var shld_r: Vector3 = pose["shld_r"]
	var hy: float = pose["head_y"]
	var bulk: float = pose["bulk"]

	# 1. Breastplate central gold keel spine & contoured V-collar filigree (flush to cuirass!)
	var k_bot := _cuirass_front_pt(0, 0.0, pose) + Vector3(0.010, 0.04, 0.0)
	var k_mid := _cuirass_front_pt(3, 0.0, pose) + Vector3(0.012, 0.0, 0.0)
	var k_top := _cuirass_front_pt(4, 0.0, pose) + Vector3(0.010, 0.01, 0.0)
	var v_left := _cuirass_front_pt(4, -0.82, pose) + Vector3(0.008, 0.01, -0.006)
	var v_right := _cuirass_front_pt(4, 0.82, pose) + Vector3(0.008, 0.01, 0.006)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, k_bot, k_mid, 0.016, 0.014)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, k_mid, k_top, 0.016, 0.014)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, k_mid + Vector3(-0.005, 0.025, 0.0), v_left, 0.014, 0.012)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, k_mid + Vector3(-0.005, 0.025, 0.0), v_right, 0.014, 0.012)

	# 2. Gorget upper tarnished-gold rim ring & diamond mantle brooches
	_append_ring_band(verts, norms, uvs, indices,
		Vector3(0.022, 1.548 + hy, 0.0), 0.124 * bulk, 0.118 * bulk, 0.024, 0.014, 14)
	_append_diamond_medallion(verts, norms, uvs, indices,
		_cuirass_front_pt(4, -0.78, pose) + Vector3(0.012, 0.032, -0.008), 0.024, 0.028, 0.014)
	_append_diamond_medallion(verts, norms, uvs, indices,
		_cuirass_front_pt(4, 0.78, pose) + Vector3(0.012, 0.032, 0.008), 0.024, 0.028, 0.014)

	# 3. Sword-belt ornate diamond buckle + side clasps
	var belt_y: float = pose["torso_origin"].y + 0.015
	_append_diamond_medallion(verts, norms, uvs, indices,
		Vector3(0.175 * bulk, belt_y, 0.0), 0.044, 0.048, 0.022)
	_append_oriented_box(verts, norms, uvs, indices,
		Vector3(0.035, belt_y, -0.198 * bulk), Vector3(0.054, 0.048, 0.024), Vector3.ZERO)
	_append_oriented_box(verts, norms, uvs, indices,
		Vector3(0.010, belt_y, 0.198 * bulk), Vector3(0.054, 0.048, 0.024), Vector3.ZERO)

	# 4. Pauldron gold rim arches, dorsal rim ridge & haute-piece trim
	_append_pauldron_trim(verts, norms, uvs, indices, shld_l, -1.0, is_enemy)
	_append_pauldron_trim(verts, norms, uvs, indices, shld_r, 1.0, is_enemy)

	# 5. Greathelm tarnished-gold brow filigree crown, seamless Gothic comb crest & horn ferrules
	_append_helm_crest_and_brow(verts, norms, uvs, indices, is_enemy, pose)


static func _build_upper_under_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var pose := _knight_pose(is_enemy)
	var hy: float = pose["head_y"]
	var belt_y: float = pose["torso_origin"].y + 0.015
	var sc: float = pose["bulk"]

	# 1. Thick armored belt encircling waist
	_append_ring_band(verts, norms, uvs, indices,
		Vector3(0.005, belt_y, 0.0), 0.164 * sc, 0.196 * sc, 0.068, 0.020, 16)

	# 2. Riveted chainmail aventail neck under-layer sealing gorget & helm
	_append_limb_tube(verts, norms, uvs, indices,
		Vector3(0.015, 1.46 + hy, 0.0), Vector3(0.025, 1.60 + hy, 0.0),
		[0.092 * sc, 0.086 * sc, 0.082 * sc],
		[0.092 * sc, 0.086 * sc, 0.082 * sc], 12)


static func _build_knight_visor_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var pose := _knight_pose(is_enemy)
	var hy: float = pose["head_y"]
	var h_sc := 1.04 if is_enemy else 1.0
	# Curved glowing V-slit visor nestled flush inside the recessed helm ocular groove (li=3)
	# beneath the overhanging brow ridge — menacing Soulsborne eyes peering from shadow!
	var y_eye := 1.700 + hy
	var slit_h := 0.017 if is_enemy else 0.014
	var segs := 10
	var max_ang := 0.92 if is_enemy else 0.84
	var top_pts := PackedVector3Array()
	var bot_pts := PackedVector3Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var ang := lerpf(-max_ang, max_ang, t)
		var ca := cos(ang)
		var sa := sin(ang)
		var az := absf(ang) / max_ang
		# Follow exact li=3 ocular recess contour with slightly proud lateral wrap so the glowing
		# eye-slit glints unmistakably from 3/4 arena views without ever protruding past the nose prow
		var prow := (0.056 if is_enemy else 0.048) * pow(maxf(0.0, ca), 2.4)
		var x := 0.026 + ca * (0.122 * h_sc) + prow + 0.005
		var z := sa * (0.120 * h_sc)
		# Predatory V-dip at nose bridge, tapering smoothly to hairline at temples
		var y_dip := (-0.011 if is_enemy else -0.007) * (1.0 - az)
		var h_loc := slit_h * (1.0 - 0.50 * az * az)
		top_pts.append(Vector3(x, y_eye + y_dip + h_loc * 0.5, z))
		bot_pts.append(Vector3(x, y_eye + y_dip - h_loc * 0.5, z))

	# Emit CW outward curved glowing visor ribbon
	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var bl := bot_pts[i]
		var br := bot_pts[i + 1]
		var tr := top_pts[i + 1]
		var tl := top_pts[i]
		_push_flat_tri(verts, norms, uvs, indices, bl, tl, tr, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0))
		_push_flat_tri(verts, norms, uvs, indices, bl, tr, br, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0))


# ==============================================================================
# Forged Greatsword / Crucible Executioner Blade Geometry (WeaponPivot Children)
# ==============================================================================

static func _build_weapon_blade_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# Forged tapered double-edged Claymore (caster) or heavy Executioner Greatsword (enemy)
	# with deep sculpted central fuller groove, razor bevel edges & integrated ricasso flare.
	var sf := _sword_frame(is_enemy)
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]

	var start := o + d * 0.16
	var blade_len := 1.38 if is_enemy else 1.20
	var base_w := 0.068 if is_enemy else 0.050

	var stations: Array
	if is_enemy:
		# Heavy Executioner Greatsword with integrated flared ricasso parrying shoulders
		stations = [
			[0.00, base_w * 0.92, 0.018, 0.009],
			[0.14, base_w * 0.96, 0.017, 0.008],
			[0.21, base_w * 1.48, 0.017, 0.008],
			[0.26, base_w * 0.98, 0.016, 0.007],
			[0.54, base_w * 0.90, 0.014, 0.007],
			[0.80, base_w * 0.70, 0.011, 0.008],
			[0.93, base_w * 0.34, 0.007, 0.006],
		]
	else:
		# Sleek Tarnished Claymore tapering gracefully to a needle thrusting point
		stations = [
			[0.00, base_w * 0.98, 0.016, 0.008],
			[0.14, base_w * 1.02, 0.016, 0.008],
			[0.40, base_w * 0.88, 0.014, 0.007],
			[0.68, base_w * 0.72, 0.012, 0.008],
			[0.86, base_w * 0.48, 0.009, 0.008],
			[0.95, base_w * 0.22, 0.006, 0.005],
		]

	var rings: Array = []
	var uv_vs: Array[float] = []
	for st in stations:
		var frac: float = st[0]
		var hw: float = st[1]
		var ht: float = st[2]
		var ft: float = st[3]
		var c := start + d * (frac * blade_len)
		# 8-vertex symmetric double-edge fuller cross-section in CW order around +d
		var ring := PackedVector3Array([
			c + s * ft,                        # 0: +s fuller center
			c + s * ht + u * (hw * 0.34),      # 1: +s upper fuller shoulder
			c + u * hw,                        # 2: +u razor cutting edge
			c - s * ht + u * (hw * 0.34),      # 3: -s upper fuller shoulder
			c - s * ft,                        # 4: -s fuller center
			c - s * ht - u * (hw * 0.34),      # 5: -s lower fuller shoulder
			c - u * hw,                        # 6: -u razor cutting edge
			c + s * ht - u * (hw * 0.34),      # 7: +s lower fuller shoulder
		])
		rings.append(ring)
		uv_vs.append(frac)

	var tip_pt := start + d * blade_len
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true, start - d * 0.005, tip_pt)


static func _build_weapon_trim_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var sf := _sword_frame(is_enemy)
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]
	var guard_pos := o + d * 0.145
	var quillon_span := 0.24 if is_enemy else 0.195

	# 1. Swept ornate Gothic crossguard quillons with flared finials
	for qside_v in [-1.0, 1.0]:
		var qside: float = qside_v
		var rings: Array = []
		var uv_vs: Array[float] = []
		var segs := 6
		for k in range(segs + 1):
			var t := float(k) / float(segs)
			var sweep := (t * t * 0.072 - sin(t * PI) * 0.018) if is_enemy else (t * t * 0.056)
			var q_center: Vector3 = guard_pos + u * (qside * t * quillon_span) + d * sweep
			var flare := 0.012 if k == segs else (0.005 if k == segs - 1 else 0.0)
			var w_d := lerpf(0.032, 0.017, t) + flare
			var w_s := lerpf(0.026, 0.015, t) + flare * 0.8
			var ax_up: Vector3 = u * qside
			var ax_x := d
			var ax_z := ax_x.cross(ax_up).normalized()
			rings.append(_ellipse_ring(q_center, ax_x, ax_z, w_d, w_s, 6))
			uv_vs.append(t)
		_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true)

	# 2. Central ornate crossguard diamond languet hugging the ricasso
	var lan_rings: Array = [
		_ellipse_ring(guard_pos - d * 0.028, s, u, 0.026, 0.042, 4),
		_ellipse_ring(guard_pos + d * 0.018, s, u, 0.032, 0.058, 4),
		_ellipse_ring(guard_pos + d * (0.095 if is_enemy else 0.078), s, u, 0.018, 0.022, 4),
	]
	_append_loft(verts, norms, uvs, indices, lan_rings, [0.0, 0.45, 1.0], false, true, true,
		guard_pos - d * 0.036, guard_pos + d * (0.118 if is_enemy else 0.096))

	# 3. Grip metallic spacer rings
	var ring_pos := o - d * 0.015
	_append_basis_cylinder(verts, norms, uvs, indices,
		ring_pos - d * 0.016, ring_pos + d * 0.016, d, u, s, 0.025, 0.025, 8)
	var ring2_pos := o + d * 0.085
	_append_basis_cylinder(verts, norms, uvs, indices,
		ring2_pos - d * 0.010, ring2_pos + d * 0.010, d, u, s, 0.024, 0.024, 8)

	# 4. Faceted octagonal tarnished-gold pommel (advancing along -d; (-s) x (-d) == +u)
	var pom_start := o - d * 0.155
	var p_sc := 1.18 if is_enemy else 1.0
	var pom_rings_rh: Array = [
		_ellipse_ring(pom_start, -s, u, 0.022 * p_sc, 0.020 * p_sc, 8),
		_ellipse_ring(pom_start - d * 0.036, -s, u, 0.048 * p_sc, 0.040 * p_sc, 8),
		_ellipse_ring(pom_start - d * 0.076, -s, u, 0.028 * p_sc, 0.024 * p_sc, 8),
	]
	_append_loft(verts, norms, uvs, indices, pom_rings_rh, [0.0, 0.5, 1.0], false, true, true,
		pom_start + d * 0.006, pom_start - d * (0.105 if is_enemy else 0.094))


static func _build_weapon_grip_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	var sf := _sword_frame(is_enemy)
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]
	var grip_rings: Array = [
		_ellipse_ring(o - d * 0.158, s, u, 0.017, 0.020, 8),
		_ellipse_ring(o - d * 0.055, s, u, 0.022, 0.026, 8),
		_ellipse_ring(o + d * 0.050, s, u, 0.023, 0.027, 8),
		_ellipse_ring(o + d * 0.135, s, u, 0.020, 0.024, 8),
	]
	_append_loft(verts, norms, uvs, indices, grip_rings, [0.0, 0.35, 0.70, 1.0], true, true, true)


# ==============================================================================
# Individual Sculpted Armor Piece Builders
# ==============================================================================

static func _cuirass_levels(pose: Dictionary) -> Array:
	var bulk: float = pose["bulk"]
	var hy: float = pose["head_y"] * 0.55
	return [
		# [y, x_off, rx, rz, keel, flute]
		[0.95 + hy * 0.2, 0.005, 0.136 * bulk, 0.170 * bulk, 0.016, 0.004],
		[1.06 + hy * 0.4, 0.012, 0.150 * bulk, 0.192 * bulk, 0.030, 0.008],
		[1.19 + hy * 0.6, 0.018, 0.176 * bulk, 0.234 * bulk, 0.046, 0.011],
		[1.31 + hy * 0.7, 0.018, 0.190 * bulk, 0.264 * bulk, 0.054, 0.012],
		[1.42 + hy * 0.8, 0.010, 0.168 * bulk, 0.264 * bulk, 0.036, 0.008],
		[1.49 + hy * 0.9, 0.008, 0.120 * bulk, 0.166 * bulk, 0.014, 0.003],
	]


static func _cuirass_front_pt(level_idx: int, ang: float, pose: Dictionary) -> Vector3:
	var levels := _cuirass_levels(pose)
	var lv: Array = levels[clampi(level_idx, 0, levels.size() - 1)]
	var y: float = lv[0]
	var x_off: float = lv[1]
	var rx: float = lv[2]
	var rz: float = lv[3]
	var keel: float = lv[4]
	var flute: float = lv[5]
	var ca := cos(ang)
	var sa := sin(ang)
	var front := maxf(0.0, ca)
	var back := maxf(0.0, -ca)
	var ridge := pow(front, 2.8) * keel
	var groove := sin(ang * 6.0) * flute * (0.3 + 0.7 * front)
	var x := x_off + ca * rx + ridge - back * 0.018 + ca * groove
	var z := sa * rz * (1.0 - 0.08 * back) + sa * groove
	return Vector3(x, y, z)


static func _append_cuirass(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	_is_enemy: bool,
	pose: Dictionary
) -> void:
	# Heroic V-tapered Gothic fluted breastplate with pronounced +X chest keel
	var sides := 16
	var levels := _cuirass_levels(pose)
	var rings: Array = []
	var uv_vs: Array[float] = []
	for li in range(levels.size()):
		var ring := PackedVector3Array()
		for i in range(sides):
			var ang := float(i) / float(sides) * TAU
			ring.append(_cuirass_front_pt(li, ang, pose))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))

	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_gorget(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	pose: Dictionary
) -> void:
	# Flared layered Gothic neck-guard rising around the throat & lower jaw
	var sides := 14
	var hy: float = pose["head_y"]
	var bulk: float = pose["bulk"]
	var levels := [
		[1.44 + hy * 0.85, 0.014, 0.158 * bulk, 0.198 * bulk, 0.024],
		[1.495 + hy * 0.92, 0.018, 0.134 * bulk, 0.154 * bulk, 0.020],
		[1.550 + hy, 0.022, 0.120 * bulk, 0.118 * bulk, 0.016],
	]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for li in range(levels.size()):
		var lv: Array = levels[li]
		var ring := PackedVector3Array()
		for i in range(sides):
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var front := pow(maxf(0.0, ca), 2.4) * float(lv[4])
			ring.append(Vector3(float(lv[1]) + ca * float(lv[2]) + front, float(lv[0]), sa * float(lv[3])))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_faulds_and_tassets(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool,
	pose: Dictionary
) -> void:
	# Stepped scalloped steel hip faulds (crisp overlapping armor lames)
	var sides := 16
	var sc: float = pose["bulk"]
	var hy: float = pose["torso_origin"].y
	var levels := [
		[hy - 0.20, 0.000, 0.198 * sc, 0.246 * sc],
		[hy - 0.12, 0.005, 0.184 * sc, 0.224 * sc],
		[hy - 0.05, 0.008, 0.164 * sc, 0.198 * sc],
		[hy + 0.01, 0.008, 0.150 * sc, 0.184 * sc],
	]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for li in range(levels.size()):
		var lv: Array = levels[li]
		var ring := PackedVector3Array()
		var flare_frac := 1.0 - float(li) / float(levels.size() - 1)
		for i in range(sides):
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var scallop := 1.0 + 0.050 * cos(ang * 8.0) * flare_frac
			ring.append(Vector3(float(lv[1]) + ca * float(lv[2]) * scallop, float(lv[0]), sa * float(lv[3]) * scallop))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)

	# 4 articulated beveled hanging tasset plates over front & side thighs
	var tasset_len := 0.30 if is_enemy else 0.25
	var tasset_specs := [
		[Vector3(0.135 * sc, hy - 0.07, -0.125 * sc), Vector3(0.04, 0.35, -0.22)],
		[Vector3(0.115 * sc, hy - 0.07, 0.125 * sc), Vector3(-0.04, -0.35, -0.22)],
		[Vector3(0.02, hy - 0.08, -0.215 * sc), Vector3(-0.24, 1.35, -0.06)],
		[Vector3(-0.02, hy - 0.08, 0.215 * sc), Vector3(0.24, -1.35, -0.06)],
	]
	for spec in tasset_specs:
		var pos: Vector3 = spec[0]
		var rot: Vector3 = spec[1]
		var b := Basis.from_euler(rot)
		var p_rings: Array = []
		var p_vs: Array[float] = [0.0, 0.45, 0.85, 1.0]
		var ws := [0.068 * sc, 0.082 * sc, 0.076 * sc, 0.038 * sc]
		var ts := [0.017, 0.019, 0.016, 0.011]
		for k in range(4):
			var drop := -p_vs[k] * tasset_len
			var c := pos + b.y * drop + b.x * (p_vs[k] * 0.034)
			var hw: float = ws[k]
			var ht: float = ts[k]
			p_rings.append(PackedVector3Array([
				c + (-b.x) * ht,
				c + b.z * hw,
				c + b.x * (ht * 1.50),
				c - b.z * hw,
			]))
		_append_loft(verts, norms, uvs, indices, p_rings, p_vs, false, true, true)


static func _append_pauldron(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	shoulder_pos: Vector3,
	side: float,
	is_enemy: bool
) -> void:
	# Multi-lame Gothic beveled pauldron with curved haute-piece neck guard
	# (+ broad swept Crucible wing-blades for enemy adversary)
	var sc := 1.14 if is_enemy else 1.02
	var pivot := shoulder_pos + Vector3(0.0, 0.024, side * 0.022)

	# 1. Main vaulted Gothic shoulder dome (smoothly rounded apex, zero flat-cap pinch)
	var dome_tilt := Basis(Vector3.RIGHT, side * 0.42)
	var d_rings: Array = []
	var d_vs: Array[float] = [0.0, 0.34, 0.68, 0.90, 1.0]
	var d_hs: Array[float] = [-0.038, 0.020, 0.068, 0.094, 0.104]
	var d_rxs: Array[float] = [0.136, 0.128, 0.100, 0.056, 0.022]
	var d_rzs: Array[float] = [0.118, 0.110, 0.086, 0.048, 0.019]
	for k in range(5):
		var ring := PackedVector3Array()
		var segs := 14
		var h_k := d_hs[k] * sc
		var rx_k := d_rxs[k] * sc
		var rz_k := d_rzs[k] * sc
		for i in range(segs):
			var ang := float(i) / float(segs) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var ridge := pow(maxf(0.0, sa * side), 2.0) * 0.016 * sc * (1.0 - float(k) * 0.18)
			var local_p := Vector3(ca * rx_k, h_k, sa * rz_k + side * ridge)
			ring.append(pivot + dome_tilt * local_p)
		d_rings.append(ring)
	_append_loft(verts, norms, uvs, indices, d_rings, d_vs, true, true, true,
		null, pivot + dome_tilt * Vector3(0.0, 0.109 * sc, 0.0))

	# 2. Two overlapping curved lower lames hugging smoothly down the deltoid
	for lame in range(2):
		var lf := float(lame + 1)
		var l_tilt := Basis(Vector3.RIGHT, side * (0.64 + lf * 0.20))
		var l_center := pivot + Vector3(0.0, -0.040 * lf * sc, side * (0.040 + lf * 0.015) * sc)
		var l_rx := (0.120 - lf * 0.012) * sc
		var l_rz := (0.096 - lf * 0.010) * sc
		var l_rings: Array = []
		var l_vs: Array[float] = [0.0, 0.55, 1.0]
		var l_hs: Array[float] = [-0.030, 0.002, 0.030]
		var l_scs: Array[float] = [1.03, 0.99, 0.86]
		for k in range(3):
			var ring := PackedVector3Array()
			var segs := 12
			var sc_k := l_scs[k]
			var h_k := l_hs[k] * sc
			for i in range(segs):
				var ang := float(i) / float(segs) * TAU
				var local_p := Vector3(cos(ang) * l_rx * sc_k, h_k, sin(ang) * l_rz * sc_k)
				ring.append(l_center + l_tilt * local_p)
			l_rings.append(ring)
		_append_loft(verts, norms, uvs, indices, l_rings, l_vs, true, true, true)

	# 3. Sculpted Curved Beveled Gothic Haute-Piece Neck Guard (tapered arched plate, not flat box)
	var hp_rings: Array = []
	var hp_h := 0.125 if is_enemy else 0.088
	var hp_base := shoulder_pos + Vector3(0.0, 0.045, -side * 0.045)
	for k in range(4):
		var t := float(k) / 3.0
		var c := hp_base + Vector3(-t * 0.015, t * hp_h, -side * (t * 0.025))
		var hx := lerpf(0.072, 0.038, t * t) * sc
		var hz := lerpf(0.016, 0.008, t)
		hp_rings.append(PackedVector3Array([
			c + Vector3(hx, 0.0, 0.0),
			c + Vector3(0.0, 0.0, hz),
			c + Vector3(-hx, 0.0, 0.0),
			c + Vector3(0.0, 0.0, -hz),
		]))
	_append_loft(verts, norms, uvs, indices, hp_rings, [0.0, 0.35, 0.72, 1.0], false, true, true,
		hp_base - Vector3(0.0, 0.008, 0.0), hp_base + Vector3(-0.022, hp_h + 0.018, -side * 0.032))

	# 4. Enemy Boss Variant: Broad Sculpted Swept Crucible Wing-Fin Crest (forged blade silhouette!)
	if is_enemy:
		var w_pts := [
			shoulder_pos + Vector3(0.055, 0.060, side * 0.055),
			shoulder_pos + Vector3(0.000, 0.115, side * 0.092),
			shoulder_pos + Vector3(-0.068, 0.175, side * 0.135),
			shoulder_pos + Vector3(-0.145, 0.242, side * 0.165),
		]
		var w_widths := [0.045, 0.064, 0.052, 0.016]
		var w_thicks := [0.018, 0.016, 0.012, 0.006]
		var w_rings: Array = []
		var w_vs: Array[float] = [0.0, 0.35, 0.72, 1.0]
		for k in range(4):
			var p: Vector3 = w_pts[k]
			var prev_p: Vector3 = w_pts[maxi(0, k - 1)]
			var next_p: Vector3 = w_pts[mini(3, k + 1)]
			var tang := (next_p - prev_p).normalized()
			var lat := tang.cross(Vector3.UP).normalized()
			var up_n := lat.cross(tang).normalized()
			# Right-handed frame advancing along tang: ax_x = lat, ax_y = tang, ax_z = up_n (lat x tang = up_n)
			var hw: float = w_widths[k]
			var ht: float = w_thicks[k]
			w_rings.append(PackedVector3Array([
				p + lat * ht,
				p + up_n * hw,
				p - lat * ht,
				p - up_n * (hw * 0.45),
			]))
		_append_loft(verts, norms, uvs, indices, w_rings, w_vs, false, true, true,
			w_pts[0] + Vector3(0.015, -0.015, -side * 0.01),
			w_pts[3] + Vector3(-0.032, 0.028, side * 0.014))


static func _append_pauldron_trim(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	shoulder_pos: Vector3,
	side: float,
	is_enemy: bool
) -> void:
	# 1. Tilted tarnished-gold lower pauldron rim arch following deltoid curve
	var sc := 1.14 if is_enemy else 1.02
	var tilt := Basis(Vector3.RIGHT, side * 1.04)
	var c := shoulder_pos + Vector3(0.0, -0.072 * sc, side * 0.088 * sc)
	var rx := 0.105 * sc
	var rz := 0.085 * sc
	var rings: Array = []
	var ys: Array[float] = [-0.013, 0.0, 0.013]
	var r_mul: Array[float] = [1.0, 1.08, 1.0]
	for k in range(3):
		var ring := PackedVector3Array()
		for i in range(12):
			var ang := float(i) / 12.0 * TAU
			var lp := Vector3(cos(ang) * rx * r_mul[k], ys[k], sin(ang) * rz * r_mul[k])
			ring.append(c + tilt * lp)
		rings.append(ring)
	_append_loft(verts, norms, uvs, indices, rings, [0.0, 0.5, 1.0], true, true, true)

	# 2. Raised tarnished-gold Gothic dorsal ridge arching cleanly over pauldron crown
	var r_start := shoulder_pos + Vector3(0.0, 0.116 * sc, -side * 0.012)
	var r_mid := shoulder_pos + Vector3(0.0, 0.070 * sc, side * 0.098 * sc)
	var r_end := shoulder_pos + Vector3(0.0, -0.030 * sc, side * 0.128 * sc)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, r_start, r_mid, 0.014, 0.014)
	_append_oriented_bevel_strip(verts, norms, uvs, indices, r_mid, r_end, 0.012, 0.012)


static func _append_gauntlet(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	wrist_pos: Vector3,
	hand_pos: Vector3,
	side: float,
	sc: float
) -> void:
	# Flared Gothic gauntlet cuff + sculpted domed knuckle guard + curled armored fist & thumb
	var fwd := (hand_pos - wrist_pos).normalized()
	var up := Vector3.UP
	var lat := fwd.cross(up).normalized()
	up = lat.cross(fwd).normalized()
	var cuff_back := wrist_pos - fwd * 0.066
	var knuckle := hand_pos + fwd * 0.024
	var fist_tip := hand_pos + fwd * 0.070

	var c_rings: Array = [
		_ellipse_ring(cuff_back, lat, up, 0.063 * sc, 0.059 * sc, 10),
		_ellipse_ring(wrist_pos, lat, up, 0.051 * sc, 0.047 * sc, 10),
		_ellipse_ring(hand_pos - fwd * 0.005, lat, up, 0.053 * sc, 0.043 * sc, 10),
		_ellipse_ring(knuckle, lat, up, 0.050 * sc, 0.040 * sc, 10),
		_ellipse_ring(fist_tip - up * 0.012, lat, up, 0.034 * sc, 0.028 * sc, 10),
	]
	_append_loft(verts, norms, uvs, indices, c_rings, [0.0, 0.28, 0.58, 0.80, 1.0], true, true, true,
		cuff_back - fwd * 0.008, fist_tip + fwd * 0.014 - up * 0.018)

	# Contoured dorsal knuckle plate & thumb guard
	_append_basis_box(verts, norms, uvs, indices,
		knuckle + up * 0.025 * sc, fwd, up, lat, Vector3(0.054 * sc, 0.022 * sc, 0.082 * sc))
	_append_basis_box(verts, norms, uvs, indices,
		hand_pos + fwd * 0.018 - lat * (side * 0.042 * sc) - up * 0.006,
		fwd, up, lat, Vector3(0.050 * sc, 0.028 * sc, 0.028 * sc))


static func _append_poleyn(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	side: float,
	sc: float
) -> void:
	# Pointed Gothic knee guard dome + outer fan wing
	var rings: Array = []
	var uv_vs: Array[float] = [0.0, 0.5, 1.0]
	var ys := [-0.075 * sc, 0.0, 0.075 * sc]
	var rxs := [0.042 * sc, 0.070 * sc, 0.044 * sc]
	var rzs := [0.058 * sc, 0.080 * sc, 0.060 * sc]
	for k in range(3):
		var ring := PackedVector3Array()
		for i in range(10):
			var ang := float(i) / 10.0 * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var prow := pow(maxf(0.0, ca), 2.5) * 0.030 * sc
			var wing := maxf(0.0, sa * side) * 0.036 * sc
			ring.append(center + Vector3(ca * rxs[k] + prow, ys[k], sa * rzs[k] + side * wing))
		rings.append(ring)
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_couter(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	side: float,
	sc: float
) -> void:
	# Sleek contoured pointed Gothic elbow shell hugging the joint
	var rings: Array = []
	var uv_vs: Array[float] = [0.0, 0.5, 1.0]
	var ys := [-0.048 * sc, 0.0, 0.048 * sc]
	var rxs := [0.032 * sc, 0.052 * sc, 0.034 * sc]
	var rzs := [0.034 * sc, 0.050 * sc, 0.036 * sc]
	for k in range(3):
		var ring := PackedVector3Array()
		for i in range(8):
			var ang := float(i) / 8.0 * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var spike := pow(maxf(0.0, -ca), 2.2) * 0.026 * sc
			ring.append(center + Vector3(ca * rxs[k] - spike, ys[k], sa * rzs[k] + side * 0.008 * sc))
		rings.append(ring)
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_sabaton(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	ankle_pos: Vector3,
	yaw_rad: float,
	sc: float
) -> void:
	# Armored ankle cuff bridging the greave cleanly into the pointed Gothic sabaton
	_append_limb_tube(verts, norms, uvs, indices,
		Vector3(ankle_pos.x, 0.055, ankle_pos.z),
		Vector3(ankle_pos.x, 0.145, ankle_pos.z),
		[0.066 * sc, 0.070 * sc, 0.062 * sc],
		[0.062 * sc, 0.066 * sc, 0.058 * sc], 10)

	# Sculpted pointed Gothic armored boot grounded cleanly with flat sole at y = 0.0
	var b := Basis(Vector3.UP, yaw_rad)
	var heel_base := Vector3(ankle_pos.x, 0.0, ankle_pos.z) - b.x * (0.064 * sc)
	var stations := [
		[0.00, 0.094 * sc, 0.050 * sc],
		[0.060 * sc, 0.122 * sc, 0.062 * sc],
		[0.148 * sc, 0.092 * sc, 0.064 * sc],
		[0.224 * sc, 0.054 * sc, 0.050 * sc],
		[0.284 * sc, 0.024 * sc, 0.025 * sc],
	]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for si in range(stations.size()):
		var st: Array = stations[si]
		var dx: float = st[0]
		var yt: float = st[1]
		var hw: float = st[2]
		var c_base := heel_base + b.x * dx
		var ring := PackedVector3Array([
			c_base + b.z * hw + b.y * 0.002,
			c_base + b.z * (hw * 0.78) + b.y * (yt * 0.74),
			c_base + b.y * yt,
			c_base - b.z * (hw * 0.78) + b.y * (yt * 0.74),
			c_base - b.z * hw + b.y * 0.002,
			c_base + b.y * 0.000,
		])
		rings.append(ring)
		uv_vs.append(float(si) / float(stations.size() - 1))

	var toe_tip := heel_base + b.x * (0.314 * sc) + b.y * 0.012
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true,
		heel_base - b.x * 0.016 + b.y * 0.044, toe_tip)


static func _append_greathelm(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool,
	pose: Dictionary
) -> void:
	# Sculpted Gothic Sallet / Armet Greathelm with refined jawline, pointed visor prow,
	# recessed ocular channel, overhanging brow ridge & swept lobster-tail nape guard!
	var sides := 16
	var hy: float = pose["head_y"]
	var h_sc := 1.04 if is_enemy else 1.0
	var levels := [
		# [y, x_off, rx, rz, visor_prow, tail_flare, flute]
		[1.545 + hy, 0.018, 0.112 * h_sc, 0.104 * h_sc, 0.022, 0.056, 0.003],
		[1.615 + hy, 0.026, 0.118 * h_sc, 0.108 * h_sc, 0.062, 0.032, 0.005],
		[1.668 + hy, 0.030, 0.126 * h_sc, 0.116 * h_sc, 0.078 if is_enemy else 0.068, 0.010, 0.007],
		[1.700 + hy, 0.026, 0.118 * h_sc, 0.112 * h_sc, 0.056 if is_enemy else 0.048, 0.004, 0.004],
		[1.734 + hy, 0.026, 0.132 * h_sc, 0.122 * h_sc, 0.056 if is_enemy else 0.048, 0.000, 0.008],
		[1.802 + hy, 0.010, 0.116 * h_sc, 0.106 * h_sc, 0.020, 0.000, 0.006],
		[1.852 + hy, 0.000, 0.066 * h_sc, 0.060 * h_sc, 0.006, 0.000, 0.002],
	]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for li in range(levels.size()):
		var lv: Array = levels[li]
		var y: float = lv[0]
		var x_off: float = lv[1]
		var rx: float = lv[2]
		var rz: float = lv[3]
		var prow: float = lv[4]
		var tail: float = lv[5]
		var flute: float = lv[6]
		var ring := PackedVector3Array()
		for i in range(sides):
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var back := maxf(0.0, -ca)
			var x := x_off + ca * rx + pow(front, 2.4) * prow - pow(back, 2.0) * tail
			var z := sa * rz + sin(ang * 8.0) * flute * (0.2 + 0.8 * (1.0 - front))
			ring.append(Vector3(x, y, z))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))

	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true,
		Vector3(0.02, 1.54 + hy, 0.0), Vector3(-0.004, 1.872 + hy, 0.0))


static func _append_helm_crest_and_brow(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool,
	pose: Dictionary
) -> void:
	var hy: float = pose["head_y"]
	var h_sc := 1.04 if is_enemy else 1.0

	# 1. Tarnished-gold brow filigree coronet hugging the overhanging brow ridge above visor
	_append_ring_band(verts, norms, uvs, indices,
		Vector3(0.032, 1.734 + hy, 0.0), 0.146 * h_sc, 0.126 * h_sc, 0.020, 0.015, 16)

	# 2. Seamless tapered Gothic comb crest rooted solidly into the skull crown (zero gap!)
	var crest_pts := [
		Vector3(0.145, 1.768 + hy, 0.0),
		Vector3(0.082, 1.832 + hy, 0.0),
		Vector3(0.000, 1.855 + hy, 0.0),
		Vector3(-0.088, 1.842 + hy, 0.0),
		Vector3(-0.158, 1.775 + hy, 0.0),
	]
	var crest_hs := [0.022, 0.048, 0.068 if is_enemy else 0.050, 0.056 if is_enemy else 0.042, 0.024]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for k in range(crest_pts.size()):
		var p: Vector3 = crest_pts[k]
		var prev_p: Vector3 = crest_pts[maxi(0, k - 1)]
		var next_p: Vector3 = crest_pts[mini(crest_pts.size() - 1, k + 1)]
		var tang := (next_p - prev_p).normalized()
		var n_up := tang.cross(Vector3(0.0, 0.0, 1.0)).normalized()
		var h: float = crest_hs[k]
		var w := 0.015 if k > 0 and k < crest_pts.size() - 1 else 0.007
		rings.append(PackedVector3Array([
			p + n_up * h,
			p + Vector3(0.0, 0.0, w),
			p - n_up * 0.032,
			p - Vector3(0.0, 0.0, w),
		]))
		uv_vs.append(float(k) / float(crest_pts.size() - 1))
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true)

	# 3. Enemy Crucible sculpted bronze horn temple sockets + thin bladed heraldic crest
	if is_enemy:
		# Sleek thin bladed Crucible crown crest sweeping gracefully above the comb
		var fin_rings: Array = [
			PackedVector3Array([
				Vector3(0.110, 1.845 + hy, 0.0),
				Vector3(0.005, 1.855 + hy, 0.008),
				Vector3(-0.105, 1.835 + hy, 0.0),
				Vector3(0.005, 1.855 + hy, -0.008),
			]),
			PackedVector3Array([
				Vector3(0.095, 1.930 + hy, 0.0),
				Vector3(-0.010, 1.938 + hy, 0.005),
				Vector3(-0.115, 1.908 + hy, 0.0),
				Vector3(-0.010, 1.938 + hy, -0.005),
			]),
		]
		_append_loft(verts, norms, uvs, indices, fin_rings, [0.0, 1.0], false, true, true,
			Vector3(0.000, 1.835 + hy, 0.0), Vector3(-0.025, 1.978 + hy, 0.0))

		# Sculpted circular bronze horn ferrules wrapping the base of each Crucible horn
		for side_v in [-1.0, 1.0]:
			var s_f: float = side_v
			var h_dir := Vector3(0.28, 0.36, s_f * 0.88).normalized()
			var h_ref := Vector3.UP
			var h_x := h_dir.cross(h_ref).normalized()
			var h_z := h_x.cross(h_dir).normalized()
			var base_p := Vector3(0.028, 1.768 + hy, s_f * 0.108)
			_append_basis_cylinder(verts, norms, uvs, indices,
				base_p - h_dir * 0.016, base_p + h_dir * 0.036, h_dir, h_z, h_x, 0.044, 0.038, 10)


static func _append_crucible_horn(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	side: float,
	pose: Dictionary
) -> void:
	# Sweeping muscular segmented Crucible / Black Knight horn rising boldly from bronze temple socket
	var hy: float = pose["head_y"]
	var segs := 10
	var spine: Array[Vector3] = []
	var radii: Array[float] = []
	for k in range(segs + 1):
		var t := float(k) / float(segs)
		# Dramatic forward-outward-then-upward sweep for iconic FromSoftware boss silhouette
		var x := 0.028 + sin(t * PI * 0.90) * 0.088 - t * t * 0.165
		var y := 1.768 + hy + t * 0.090 + pow(t, 1.62) * 0.255
		var z := side * (0.108 + sin(t * PI * 0.72) * 0.192 + t * 0.048)
		spine.append(Vector3(x, y, z))
		var ridge := 1.0 + (0.07 if (k % 2 == 1 and k < segs - 1) else 0.0)
		radii.append(lerpf(0.042, 0.006, pow(t, 0.72)) * ridge)

	var rings: Array = []
	var uv_vs: Array[float] = []
	for k in range(segs):
		var p := spine[k]
		var tang := (spine[k + 1] - spine[maxi(0, k - 1)]).normalized()
		var ref := Vector3(1.0, 0.0, 0.0) if absf(tang.x) < 0.88 else Vector3(0.0, 1.0, 0.0)
		var ax_x := tang.cross(ref).normalized()
		var ax_z := ax_x.cross(tang).normalized()
		rings.append(_ellipse_ring(p, ax_x, ax_z, radii[k], radii[k] * 0.80, 8))
		uv_vs.append(float(k) / float(segs))

	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true,
		spine[0] - (spine[1] - spine[0]).normalized() * 0.01, spine[segs])


static func _append_tattered_cloak(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# Multi-segment draped Gothic tattered mantle / Crucible cape (12x14 grid = 336 tris)
	# Pinned across upper shoulders (v=0) cascading to deeply notched tattered hem (v=1).
	var pose := _knight_pose(is_enemy)
	var hy: float = pose["head_y"]
	var cols := 12
	var rows := 14
	var v_start := verts.size()
	var top_y := 1.472 + hy * 0.72
	var bot_y := 0.09 if is_enemy else 0.12

	# Pre-sculpted organic swallowtail / battle-torn hem notches across 13 columns
	var hem_notches := [0.07, 0.01, 0.12, 0.03, 0.00, 0.09, 0.01, 0.02, 0.11, 0.02, 0.08, 0.01, 0.07]

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		var half_w := lerpf(0.258 if is_enemy else 0.242, 0.48 if is_enemy else 0.42, pow(v, 0.76))
		# Natural drape backward over cuirass and billowing gracefully behind calves
		var base_x := -0.138 - 0.12 * sin(v * PI * 0.65) - 0.25 * pow(v, 1.24)
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var s_u := (u - 0.5) * 2.0  # -1..+1 across width (-Z..+Z)
			var z := s_u * half_w
			# Wrap upper shoulders cleanly onto pauldrons; sculpt deep vertical drapery pleats below
			var wrap_x := (1.0 - v) * (1.0 - v) * (s_u * s_u) * 0.132
			var pleats := sin(u * PI * 4.0) * 0.038 * pow(v, 0.82)
			var x := base_x + wrap_x - pleats
			var notch: float = hem_notches[c] * smoothstep(0.65, 1.0, v)
			var y := lerpf(top_y, bot_y, v) + notch - (1.0 - v) * (s_u * s_u) * 0.026
			verts.append(Vector3(x, y, z))
			norms.append(Vector3(-1.0, 0.0, 0.0))
			uvs.append(Vector2(u, v))

	var stride := cols + 1
	var tri_start := indices.size()
	for r in range(rows):
		for c in range(cols):
			var a := v_start + r * stride + c
			var b := a + 1
			var c_idx := v_start + (r + 1) * stride + c
			var d := c_idx + 1
			# CW outward facing -X (behind knight)
			indices.append(a); indices.append(b); indices.append(c_idx)
			indices.append(b); indices.append(d); indices.append(c_idx)

	# Compute smooth area-weighted outward normals across the draped pleats
	var v_count := (rows + 1) * (cols + 1)
	var acc := PackedVector3Array()
	acc.resize(v_count)
	for k in range(v_count):
		acc[k] = Vector3.ZERO
	var t := tri_start
	while t < indices.size():
		var i0 := indices[t]
		var i1 := indices[t + 1]
		var i2 := indices[t + 2]
		var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
		acc[i0 - v_start] += fn
		acc[i1 - v_start] += fn
		acc[i2 - v_start] += fn
		t += 3
	for k in range(v_count):
		var n := acc[k]
		norms[v_start + k] = n.normalized() if n.length_squared() > 1e-10 else Vector3(-1.0, 0.0, 0.0)


# ==============================================================================
# Core Sculpting Geometry Helpers (Guaranteed 100% CW Outward, 0 Degenerate Tris)
# ==============================================================================

static func _append_diamond_medallion(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	half_z: float,
	half_y: float,
	half_x: float
) -> void:
	# Sculpted beveled Gothic diamond brooch/buckle facing +X
	# Advancing along +X: right-handed frame is (ax_x = +Z, ax_y = +X, ax_z = +Y) because Z x X = Y!
	var r0 := PackedVector3Array([
		center + Vector3(-half_x * 0.4, 0.0, half_z),
		center + Vector3(-half_x * 0.4, half_y, 0.0),
		center + Vector3(-half_x * 0.4, 0.0, -half_z),
		center + Vector3(-half_x * 0.4, -half_y, 0.0),
	])
	var r1 := PackedVector3Array([
		center + Vector3(half_x * 0.55, 0.0, half_z * 0.65),
		center + Vector3(half_x * 0.55, half_y * 0.65, 0.0),
		center + Vector3(half_x * 0.55, 0.0, -half_z * 0.65),
		center + Vector3(half_x * 0.55, -half_y * 0.65, 0.0),
	])
	_append_loft(verts, norms, uvs, indices, [r0, r1], [0.0, 1.0], false, true, true,
		center - Vector3(half_x * 0.65, 0.0, 0.0), center + Vector3(half_x, 0.0, 0.0))


static func _append_crystal_spire_4(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	origin: Vector3,
	axis_up: Vector3,
	sides: int,
	tip_h: float,
	root_h: float,
	hs: Array,
	rs: Array,
	flute_amp: float,
	twist_rad: float,
	phase_rad: float
) -> void:
	# 4-ring multi-beveled flat-faceted crystal obelisk for hero specular glint
	var up := axis_up.normalized()
	var ref := Vector3(0.0, 0.0, 1.0) if absf(up.z) < 0.9 else Vector3(1.0, 0.0, 0.0)
	var ax_x := up.cross(ref).normalized()
	var ax_z := ax_x.cross(up).normalized()

	var rings: Array = []
	var uv_vs: Array[float] = []
	var rcount := hs.size()
	for ri in range(rcount):
		var frac := float(ri) / float(maxi(1, rcount - 1))
		var h_loc: float = hs[ri]
		var rad: float = rs[ri]
		var tw := twist_rad * frac
		var ring := PackedVector3Array()
		for i in range(sides):
			var ang := phase_rad + float(i) / float(sides) * TAU + tw
			var asym := 1.0 + 0.08 * sin(ang * 2.0 + 0.6)
			var flute := (1.0 + (flute_amp if (i % 2 == 0) else -flute_amp)) * asym
			var rr := rad * flute
			ring.append(origin + up * h_loc + ax_x * (cos(ang) * rr) + ax_z * (sin(ang) * rr))
		rings.append(ring)
		uv_vs.append(lerpf(0.12, 0.88, frac))

	var root_pt := origin + up * root_h
	var apex_pt := origin + up * tip_h
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true, root_pt, apex_pt)


static func _append_crystal_spire(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	origin: Vector3,
	axis_up: Vector3,
	sides: int,
	tip_h: float,
	root_h: float,
	r0: float,
	r1: float,
	r2: float,
	h0: float,
	h1: float,
	h2: float,
	flute_amp: float,
	twist_rad: float,
	phase_rad: float
) -> void:
	# Orthonormal right-handed local frame: ax_x.cross(up) == ax_z
	var up := axis_up.normalized()
	var ref := Vector3(0.0, 0.0, 1.0) if absf(up.z) < 0.9 else Vector3(1.0, 0.0, 0.0)
	var ax_x := up.cross(ref).normalized()
	var ax_z := ax_x.cross(up).normalized()

	var r_specs := [
		[h0, r0, 0.0, 0.14],
		[h1, r1, twist_rad * 0.5, 0.62],
		[h2, r2, twist_rad, 0.84],
	]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for ri in range(r_specs.size()):
		var rs: Array = r_specs[ri]
		var h_loc: float = rs[0]
		var rad: float = rs[1]
		var tw: float = rs[2]
		var ring := PackedVector3Array()
		for i in range(sides):
			var ang := phase_rad + float(i) / float(sides) * TAU + tw
			var flute := 1.0 + (flute_amp if (i % 2 == 0) else -flute_amp)
			var rr := rad * flute
			ring.append(origin + up * h_loc + ax_x * (cos(ang) * rr) + ax_z * (sin(ang) * rr))
		rings.append(ring)
		uv_vs.append(float(rs[3]))

	var root_pt := origin + up * root_h
	var apex_pt := origin + up * tip_h
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true, root_pt, apex_pt)


static func _append_limb_tube(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	rx_list: Array,
	rz_list: Array,
	sides: int
) -> void:
	var diff := p1 - p0
	var seg_len := diff.length()
	if seg_len < 1e-4:
		return
	var up := diff / seg_len
	var ref := Vector3(0.0, 0.0, 1.0) if absf(up.z) < 0.9 else Vector3(1.0, 0.0, 0.0)
	var ax_x := up.cross(ref).normalized()
	var ax_z := ax_x.cross(up).normalized()

	var count := rx_list.size()
	var rings: Array = []
	var uv_vs: Array[float] = []
	for k in range(count):
		var t := float(k) / float(count - 1)
		var c := p0.lerp(p1, t)
		rings.append(_ellipse_ring(c, ax_x, ax_z, float(rx_list[k]), float(rz_list[k]), sides))
		uv_vs.append(t)

	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_ring_band(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	rx: float,
	rz: float,
	height: float,
	thick: float,
	sides: int
) -> void:
	var h2 := height * 0.5
	var rings: Array = [
		_ellipse_ring(center + Vector3(0.0, -h2, 0.0), Vector3.RIGHT, Vector3.BACK, rx, rz, sides),
		_ellipse_ring(center + Vector3(0.0, 0.0, 0.0), Vector3.RIGHT, Vector3.BACK, rx + thick * 0.5, rz + thick * 0.5, sides),
		_ellipse_ring(center + Vector3(0.0, h2, 0.0), Vector3.RIGHT, Vector3.BACK, rx, rz, sides),
	]
	_append_loft(verts, norms, uvs, indices, rings, [0.0, 0.5, 1.0], true, true, true)


static func _append_oriented_bevel_strip(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	half_w: float,
	half_d: float
) -> void:
	var diff := p1 - p0
	var seg_len := diff.length()
	if seg_len < 1e-4:
		return
	var up := diff / seg_len
	var ref := Vector3(0.0, 0.0, 1.0) if absf(up.z) < 0.9 else Vector3(1.0, 0.0, 0.0)
	var ax_x := up.cross(ref).normalized()
	var ax_z := ax_x.cross(up).normalized()
	var rings: Array = [
		_ellipse_ring(p0, ax_x, ax_z, half_d * 0.72, half_w * 0.72, 4),
		_ellipse_ring(p0.lerp(p1, 0.5), ax_x, ax_z, half_d, half_w, 4),
		_ellipse_ring(p1, ax_x, ax_z, half_d * 0.72, half_w * 0.72, 4),
	]
	_append_loft(verts, norms, uvs, indices, rings, [0.0, 0.5, 1.0], false, true, true)


static func _append_oriented_box(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	size: Vector3,
	rot_rad: Vector3
) -> void:
	var b := Basis.from_euler(rot_rad)
	_append_basis_box(verts, norms, uvs, indices, center, b.x, b.y, b.z, size)


static func _append_basis_box(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	ax_x: Vector3,
	ax_y: Vector3,
	ax_z: Vector3,
	size: Vector3
) -> void:
	var z_rh := ax_z
	if ax_x.cross(ax_y).dot(z_rh) < 0.0:
		z_rh = -z_rh
	var hx := ax_x * (size.x * 0.5)
	var hy := ax_y * (size.y * 0.5)
	var hz := z_rh * (size.z * 0.5)
	var p := [
		center - hx - hy - hz,
		center + hx - hy - hz,
		center + hx + hy - hz,
		center - hx + hy - hz,
		center - hx - hy + hz,
		center + hx - hy + hz,
		center + hx + hy + hz,
		center - hx + hy + hz,
	]
	var uv_k := 2.4
	var faces := [
		[4, 7, 6, 5, size.y * uv_k, size.x * uv_k],
		[1, 2, 3, 0, size.y * uv_k, size.x * uv_k],
		[5, 6, 2, 1, size.y * uv_k, size.z * uv_k],
		[0, 3, 7, 4, size.y * uv_k, size.z * uv_k],
		[7, 3, 2, 6, size.z * uv_k, size.x * uv_k],
		[0, 4, 5, 1, size.z * uv_k, size.x * uv_k],
	]
	for f in faces:
		var su := maxf(0.15, float(f[4]))
		var sv := maxf(0.15, float(f[5]))
		_push_flat_tri(verts, norms, uvs, indices, p[f[0]], p[f[1]], p[f[2]],
			Vector2(0.0, 0.0), Vector2(su, 0.0), Vector2(su, sv))
		_push_flat_tri(verts, norms, uvs, indices, p[f[0]], p[f[2]], p[f[3]],
			Vector2(0.0, 0.0), Vector2(su, sv), Vector2(0.0, sv))


static func _append_basis_cylinder(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	ax_y: Vector3,
	ax_z: Vector3,
	ax_x: Vector3,
	r0: float,
	r1: float,
	sides: int
) -> void:
	# Ensure right-handedness: ax_x.cross(ax_y) == ax_z
	var z_rh := ax_x.cross(ax_y).normalized()
	if z_rh.length_squared() < 1e-8:
		z_rh = ax_z.normalized()
	var rings: Array = [
		_ellipse_ring(p0, ax_x, z_rh, r0, r0, sides),
		_ellipse_ring(p1, ax_x, z_rh, r1, r1, sides),
	]
	_append_loft(verts, norms, uvs, indices, rings, [0.0, 1.0], false, true, true)


static func _ellipse_ring(
	center: Vector3,
	ax_x: Vector3,
	ax_z: Vector3,
	rx: float,
	rz: float,
	sides: int
) -> PackedVector3Array:
	var ring := PackedVector3Array()
	ring.resize(sides)
	for i in range(sides):
		var ang := float(i) / float(sides) * TAU
		ring[i] = center + ax_x * (cos(ang) * rx) + ax_z * (sin(ang) * rz)
	return ring


static func _ring_centroid(ring: PackedVector3Array) -> Vector3:
	var s := Vector3.ZERO
	for p in ring:
		s += p
	return s / float(maxi(1, ring.size()))


static func _append_loft(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	rings: Array,
	uv_vs: Array,
	smooth: bool = true,
	cap_bot: bool = true,
	cap_top: bool = true,
	bot_apex = null,
	top_apex = null
) -> void:
	var ring_count := rings.size()
	if ring_count < 2:
		return
	var first_ring: PackedVector3Array = rings[0]
	var sides := first_ring.size()
	if sides < 3:
		return

	if smooth:
		var v_start := verts.size()
		var stride := sides + 1
		for r in range(ring_count):
			var ring: PackedVector3Array = rings[r]
			var vv := float(uv_vs[r])
			for i in range(stride):
				var idx := i % sides
				verts.append(ring[idx])
				norms.append(Vector3.UP)
				uvs.append(Vector2(float(i) / float(sides), vv))

		var tri_start := indices.size()
		for r in range(ring_count - 1):
			var row0 := v_start + r * stride
			var row1 := v_start + (r + 1) * stride
			for i in range(sides):
				var a := row0 + i
				var b := row0 + i + 1
				var c := row1 + i
				var d := row1 + i + 1
				indices.append(a); indices.append(b); indices.append(c)
				indices.append(b); indices.append(d); indices.append(c)

		# Smooth area-weighted CW vertex normals with clean wrap-around seam merge
		var v_total := ring_count * stride
		var acc := PackedVector3Array()
		acc.resize(v_total)
		for k in range(v_total):
			acc[k] = Vector3.ZERO
		var t := tri_start
		while t < indices.size():
			var i0 := indices[t]
			var i1 := indices[t + 1]
			var i2 := indices[t + 2]
			var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
			acc[i0 - v_start] += fn
			acc[i1 - v_start] += fn
			acc[i2 - v_start] += fn
			t += 3
		for r in range(ring_count):
			var s0 := r * stride
			var s1 := s0 + sides
			var merged := acc[s0] + acc[s1]
			acc[s0] = merged
			acc[s1] = merged
		for k in range(v_total):
			var n := acc[k]
			norms[v_start + k] = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP
	else:
		for r in range(ring_count - 1):
			var r0: PackedVector3Array = rings[r]
			var r1: PackedVector3Array = rings[r + 1]
			var v0 := float(uv_vs[r])
			var v1 := float(uv_vs[r + 1])
			for i in range(sides):
				var j := (i + 1) % sides
				var u0 := float(i) / float(sides)
				var u1 := float(i + 1) / float(sides)
				_push_flat_tri(verts, norms, uvs, indices, r0[i], r0[j], r1[i],
					Vector2(u0, v0), Vector2(u1, v0), Vector2(u0, v1))
				_push_flat_tri(verts, norms, uvs, indices, r0[j], r1[j], r1[i],
					Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))

	if cap_bot:
		var r_bot: PackedVector3Array = rings[0]
		var c_bot: Vector3 = bot_apex if bot_apex is Vector3 else _ring_centroid(r_bot)
		var vb := float(uv_vs[0])
		for i in range(sides):
			var j := (i + 1) % sides
			var u0 := float(i) / float(sides)
			var u1 := float(i + 1) / float(sides)
			_push_flat_tri(verts, norms, uvs, indices, c_bot, r_bot[j], r_bot[i],
				Vector2(0.5 * (u0 + u1), 0.0), Vector2(u1, vb), Vector2(u0, vb))

	if cap_top:
		var r_top: PackedVector3Array = rings[ring_count - 1]
		var c_top: Vector3 = top_apex if top_apex is Vector3 else _ring_centroid(r_top)
		var vt := float(uv_vs[ring_count - 1])
		for i in range(sides):
			var j := (i + 1) % sides
			var u0 := float(i) / float(sides)
			var u1 := float(i + 1) / float(sides)
			_push_flat_tri(verts, norms, uvs, indices, c_top, r_top[i], r_top[j],
				Vector2(0.5 * (u0 + u1), 1.0), Vector2(u0, vt), Vector2(u1, vt))


static func _push_flat_tri(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	a: Vector3, b: Vector3, c: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2
) -> void:
	# Godot 4 front-face winding is CW; outward normal is (c - a).cross(b - a).
	var n := (c - a).cross(b - a)
	var ln := n.length()
	n = n / ln if ln > 1e-6 else Vector3.UP
	var idx := verts.size()
	verts.append(a); verts.append(b); verts.append(c)
	norms.append(n); norms.append(n); norms.append(n)
	uvs.append(ua); uvs.append(ub); uvs.append(uc)
	indices.append(idx); indices.append(idx + 1); indices.append(idx + 2)


static func _compute_tangents(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> PackedFloat32Array:
	var n_verts := verts.size()
	var tan1 := PackedVector3Array()
	var tan2 := PackedVector3Array()
	tan1.resize(n_verts)
	tan2.resize(n_verts)
	for i in range(n_verts):
		tan1[i] = Vector3.ZERO
		tan2[i] = Vector3.ZERO

	var ti := 0
	while ti < indices.size():
		var i0 := indices[ti]
		var i1 := indices[ti + 1]
		var i2 := indices[ti + 2]
		var v0 := verts[i0]
		var v1 := verts[i1]
		var v2 := verts[i2]
		var w0 := uvs[i0]
		var w1 := uvs[i1]
		var w2 := uvs[i2]
		var e1 := v1 - v0
		var e2 := v2 - v0
		var du1 := w1.x - w0.x
		var dv1 := w1.y - w0.y
		var du2 := w2.x - w0.x
		var dv2 := w2.y - w0.y
		var det := du1 * dv2 - du2 * dv1
		if absf(det) > 1e-8:
			var inv_d := 1.0 / det
			var sdir := (e1 * dv2 - e2 * dv1) * inv_d
			var tdir := (e2 * du1 - e1 * du2) * inv_d
			tan1[i0] += sdir; tan1[i1] += sdir; tan1[i2] += sdir
			tan2[i0] += tdir; tan2[i1] += tdir; tan2[i2] += tdir
		ti += 3

	var tangents := PackedFloat32Array()
	tangents.resize(n_verts * 4)
	for i in range(n_verts):
		var n := norms[i]
		var t := tan1[i]
		var t_orth := t - n * n.dot(t)
		var lsq := t_orth.length_squared()
		if lsq > 1e-10:
			t_orth = t_orth / sqrt(lsq)
		else:
			var ref := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
			t_orth = ref.cross(n).normalized()
		var handed := -1.0 if n.cross(t_orth).dot(tan2[i]) < 0.0 else 1.0
		var base := i * 4
		tangents[base] = t_orth.x
		tangents[base + 1] = t_orth.y
		tangents[base + 2] = t_orth.z
		tangents[base + 3] = handed
	return tangents


static func _build_mesh(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	with_tangents: bool = false
) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	if with_tangents and verts.size() > 0:
		arrays[Mesh.ARRAY_TANGENT] = _compute_tangents(verts, norms, uvs, indices)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
