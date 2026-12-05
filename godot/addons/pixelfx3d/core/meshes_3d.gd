extends RefCounted

# ==============================================================================
# High-Craft Procedural 3D VFX Meshes & Sculpted Soulsborne Knight Silhouettes
# All meshes enforce Godot 4 CW outward front-face winding, unit outward normals,
# and zero degenerate triangles.
# ==============================================================================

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
	# High-craft sculpted 3D crescent slash arc ribbon:
	# 64 segments along ~225 deg centered on +X, subtle vertical arch & beveled
	# 5-row cross-section (inner wake v=0 -> vaulted spine -> razor outer edge v=1).
	var segs := 64
	var arc_rad := deg_to_rad(225.0)
	var rows := 5
	var v_coords := PackedFloat32Array([0.0, 0.28, 0.62, 0.86, 1.0])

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
		# Smooth tapered crescent profile: needle-sharp tips, broad sweeping belly
		var tip := pow(su, 0.48)
		var r_outer := lerpf(0.92, 1.0, pow(su, 0.32))
		var r_inner := maxf(0.18, r_outer - 0.72 * tip)
		# Subtle vertical blade arch along the swing sweep
		var y_arch := 0.048 * pow(su, 0.75) - 0.014 * (1.0 - su)
		var y_camber := 0.062 * tip

		for r in range(rows):
			var v := v_coords[r]
			var rad := lerpf(r_inner, r_outer, v)
			var y := y_arch
			var ny := 1.0
			var nr := 0.0
			if r == 0:
				y += -0.026 * tip
				nr = -0.26
				ny = 0.965
			elif r == 1:
				y += 0.012 * tip
				nr = -0.10
				ny = 0.995
			elif r == 2:
				y += y_camber
				nr = 0.04
				ny = 0.999
			elif r == 3:
				y += y_camber * 0.56
				nr = 0.24
				ny = 0.971
			else:
				y += 0.004 * tip
				nr = 0.48
				ny = 0.877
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
			# Skip collapsed tip triangles at i==0 and i==segs-1 for 0 degenerate tris
			if i > 0:
				indices.append(a); indices.append(d); indices.append(c)
			if i < segs - 1:
				indices.append(a); indices.append(c); indices.append(b)

	return _build_mesh(verts, norms, uvs, indices)


static func shell_mesh() -> ArrayMesh:
	# High-resolution smooth UV sphere: 36 radial segments x 24 rings, radius 1.0
	# 100% CW outward winding, exact unit radial normals, 0 degenerate pole tris.
	var radial := 36
	var rings := 24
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
	# Sculpted 3-crystal / basalt obelisk cluster (120 flat-faceted tris):
	# - Tall 8-sided fluted beveled central crystal spire (y = 0..1.0, closed root -0.14)
	# - Two asymmetrical angled 6-sided secondary crystal/basalt spurs emerging from base
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# 1. Central 8-sided fluted beveled crystal spire (48 tris)
	_append_crystal_spire(
		verts, norms, uvs, indices,
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.02, 1.0, -0.015).normalized(),
		8, 1.0, -0.14,
		0.30, 0.26, 0.165,
		0.02, 0.56, 0.80,
		0.09, 0.14, 0.0
	)

	# 2. Taller asymmetrical flanking spur (+X/+Z quadrant, 36 tris)
	_append_crystal_spire(
		verts, norms, uvs, indices,
		Vector3(0.15, -0.02, 0.12),
		Vector3(0.46, 0.84, 0.28).normalized(),
		6, 0.68, -0.10,
		0.175, 0.145, 0.092,
		0.03, 0.41, 0.56,
		0.07, 0.10, 0.35
	)

	# 3. Shorter steeper counter-spur (-X/-Z quadrant, 36 tris)
	_append_crystal_spire(
		verts, norms, uvs, indices,
		Vector3(-0.14, -0.02, -0.10),
		Vector3(-0.50, 0.78, -0.37).normalized(),
		6, 0.52, -0.08,
		0.150, 0.122, 0.076,
		0.03, 0.31, 0.42,
		0.08, 0.12, 1.15
	)

	return _build_mesh(verts, norms, uvs, indices)


static func beam_mesh() -> ArrayMesh:
	# Open tapered cylinder from y=0.0 to y=1.0:
	# 28 radial segments x 14 height rings, smooth subtle taper, 100% CW outward winding
	# and exact analytical frustum normals so tornadoes & lightning bend without kinks.
	var radial := 28
	var rings := 14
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
	# (height ~1.88m, grounded cleanly at y=0.0, facing +X, 100% CW outward, 0 degen tris).
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	_build_knight_iron_geo(verts, norms, uvs, indices, false)
	_build_knight_trim_geo(verts, norms, uvs, indices, false)
	_build_knight_under_geo(verts, norms, uvs, indices, false)
	_build_knight_blade_geo(verts, norms, uvs, indices, false)
	_append_tattered_cloak(verts, norms, uvs, indices, false)

	return _build_mesh(verts, norms, uvs, indices)


static func build_tarnished_dummy(parent: Node3D = null, is_enemy: bool = false) -> Node3D:
	# Heroic Soulsborne / Elden Ring Gothic Knight (caster) or Horned Crucible /
	# Night's Cavalry Adversary (enemy). 100% backward compatible with 1-arg callers;
	# auto-detects enemy variant if parent name indicates an enemy dummy.
	var enemy_mode := is_enemy or (parent != null and parent.name.to_lower().find("enemy") >= 0)

	var root := Node3D.new()
	root.name = "AdversaryKnight" if enemy_mode else "TarnishedKnight"

	# 1. Procedural Brushed Dark-Iron Armor PBR ShaderMaterial
	var iron_mat := _make_armor_material(
		Color(0.11, 0.10, 0.12) if enemy_mode else Color(0.17, 0.19, 0.22),
		Color(0.24, 0.15, 0.13) if enemy_mode else Color(0.24, 0.27, 0.32),
		0.88 if enemy_mode else 0.86,
		0.34 if enemy_mode else 0.30,
		0.16 if enemy_mode else 0.12
	)

	# 2. Tarnished Gold / Crucible Bronze Filigree PBR ShaderMaterial
	var trim_mat := _make_armor_material(
		Color(0.56, 0.33, 0.17) if enemy_mode else Color(0.64, 0.50, 0.24),
		Color(0.76, 0.49, 0.26) if enemy_mode else Color(0.84, 0.69, 0.36),
		0.92,
		0.26,
		0.08
	)

	# 3. Forged Brushed Steel Greatsword Blade PBR ShaderMaterial
	var steel_mat := _make_armor_material(
		Color(0.38, 0.37, 0.42) if enemy_mode else Color(0.58, 0.62, 0.68),
		Color(0.68, 0.64, 0.72) if enemy_mode else Color(0.88, 0.91, 0.95),
		0.96,
		0.20,
		0.04
	)

	# 4. Weathered Chainmail / Dark Leather Under-Layer
	var under_mat := StandardMaterial3D.new()
	under_mat.albedo_color = Color(0.08, 0.06, 0.07, 1.0) if enemy_mode else Color(0.09, 0.09, 0.10, 1.0)
	under_mat.metallic = 0.28
	under_mat.roughness = 0.76

	# 5. Faint Ember-Gold / Crimson Visor Eye Slit
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.02, 0.01, 0.02, 1.0)
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.95, 0.24, 0.12, 1.0) if enemy_mode else Color(0.95, 0.72, 0.26, 1.0)
	visor_mat.emission_energy_multiplier = 2.2 if enemy_mode else 1.8

	# 6. Flowing Wind-Animated Tattered Cloak ShaderMaterial
	var cloak_mat := _make_cloak_material(
		Color(0.16, 0.022, 0.032) if enemy_mode else Color(0.055, 0.066, 0.088),
		Color(0.62, 0.36, 0.16) if enemy_mode else Color(0.68, 0.55, 0.28),
		1.15 if enemy_mode else 1.0
	)

	# Build sculpted multi-material meshes
	root.add_child(_make_mesh_node("ArmorIron", _build_part_mesh("_build_knight_iron_geo", enemy_mode), iron_mat))
	root.add_child(_make_mesh_node("ArmorTrim", _build_part_mesh("_build_knight_trim_geo", enemy_mode), trim_mat))
	root.add_child(_make_mesh_node("UnderLayer", _build_part_mesh("_build_knight_under_geo", enemy_mode), under_mat))
	root.add_child(_make_mesh_node("VisorGlow", _build_part_mesh("_build_knight_visor_geo", enemy_mode), visor_mat))
	root.add_child(_make_mesh_node("GreatswordBlade", _build_part_mesh("_build_knight_blade_geo", enemy_mode), steel_mat))

	var c_verts := PackedVector3Array()
	var c_norms := PackedVector3Array()
	var c_uvs := PackedVector2Array()
	var c_idxs := PackedInt32Array()
	_append_tattered_cloak(c_verts, c_norms, c_uvs, c_idxs, enemy_mode)
	var cloak_node := _make_mesh_node("TatteredCloak", _build_mesh(c_verts, c_norms, c_uvs, c_idxs), cloak_mat)
	root.add_child(cloak_node)

	if parent != null:
		parent.add_child(root)
	return root


# ==============================================================================
# Inline PBR Materials (Brushed Dark Iron & Wind-Animated Tattered Cloak)
# ==============================================================================

const _SHADER_ARMOR_PBR := """
shader_type spatial;
render_mode cull_back;

uniform vec3 u_base_color : source_color = vec3(0.17, 0.19, 0.22);
uniform vec3 u_edge_color : source_color = vec3(0.26, 0.29, 0.34);
uniform float u_metallic = 0.86;
uniform float u_roughness = 0.30;
uniform float u_patina = 0.12;

varying vec3 v_obj_pos;
varying vec3 v_obj_nrm;

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);
	float nxy0 = mix(nx00, nx10, u.y);
	float nxy1 = mix(nx01, nx11, u.y);
	return mix(nxy0, nxy1, u.z);
}

void vertex() {
	v_obj_pos = VERTEX;
	v_obj_nrm = NORMAL;
}

void fragment() {
	// Anisotropic brushed steel grain + hammered dark-iron micro-pitting
	float brush = vnoise3(vec3(v_obj_pos.x * 18.0, v_obj_pos.y * 54.0, v_obj_pos.z * 18.0));
	float pits = vnoise3(v_obj_pos * 24.0);
	float macro_wear = vnoise3(v_obj_pos * 6.5);

	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.6);
	float up_catch = clamp(v_obj_nrm.y * 0.5 + 0.5, 0.0, 1.0);
	float ash_dust = smoothstep(0.45, 0.02, v_obj_pos.y) * (0.45 + 0.55 * macro_wear);

	vec3 col = mix(u_base_color, u_edge_color, clamp(rim * 0.55 + up_catch * 0.28 + brush * 0.22, 0.0, 1.0));
	// Tarnished crevice patina in hammered depressions
	float pit_mask = smoothstep(0.32, 0.14, pits) * u_patina;
	col = mix(col, u_base_color * vec3(0.55, 0.48, 0.40), pit_mask);
	// Faint arena ash/soot dusting on lower sabatons & greaves
	col = mix(col, vec3(0.11, 0.105, 0.10), ash_dust * 0.38);

	float rough = clamp(u_roughness + (0.5 - brush) * 0.14 + (0.5 - pits) * 0.16 + ash_dust * 0.24 - rim * 0.08, 0.12, 0.86);

	ALBEDO = col;
	METALLIC = clamp(u_metallic * (1.0 - ash_dust * 0.42), 0.15, 0.98);
	ROUGHNESS = rough;
	SPECULAR = 0.62;
	AO = clamp(0.76 + 0.24 * up_catch - pit_mask * 0.35, 0.42, 1.0);
}
"""

const _SHADER_CLOAK_WIND := """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 u_cloth_color : source_color = vec3(0.11, 0.125, 0.155);
uniform vec3 u_trim_color : source_color = vec3(0.66, 0.54, 0.28);
uniform float u_wind_amp = 1.0;

varying float v_tatter_band;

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
	// Shoulders pinned at UV.y == 0.0; billowing dark-fantasy wind swells smoothly toward hem
	float w = pow(clamp(UV.y, 0.0, 1.0), 1.42) * u_wind_amp;
	float t = TIME;
	float p1 = t * 2.35 - UV.y * 5.4 + UV.x * 3.0;
	float p2 = t * 4.15 - UV.y * 9.2 - UV.x * 5.2;
	float wave1 = sin(p1) * 0.058;
	float wave2 = sin(p2) * 0.022;
	float flutter = sin(t * 7.6 + UV.x * 14.0 - UV.y * 10.5) * 0.010 * smoothstep(0.60, 1.0, UV.y);

	VERTEX.x -= (wave1 + wave2 + flutter) * w;
	VERTEX.z += cos(t * 1.85 - UV.y * 4.2 + UV.x * 2.4) * 0.036 * w;
	VERTEX.y += wave1 * 0.22 * w;

	// Approximate slope derivative so rim lighting glides across moving ripples
	float d_wave = (-5.4 * cos(p1) * 0.058 - 9.2 * cos(p2) * 0.022) * w;
	NORMAL = normalize(NORMAL + vec3(0.0, d_wave * 0.45, -cos(p1) * 0.14 * w));
	v_tatter_band = UV.y;
}

void fragment() {
	// Woven wool/velvet warp & weft micro-grain
	float weave_x = 0.5 + 0.5 * sin(UV.x * 155.0);
	float weave_y = 0.5 + 0.5 * sin(UV.y * 190.0);
	float weave = weave_x * 0.55 + weave_y * 0.45;
	float wear = vnoise(UV * vec2(10.0, 14.0));
	float fine = vnoise(UV * vec2(32.0, 42.0));

	// Embroidered Gothic gold border band near lower hem + twin hairline
	float border_main = smoothstep(0.028, 0.008, abs(v_tatter_band - 0.81));
	float border_thin = smoothstep(0.014, 0.004, abs(v_tatter_band - 0.75)) * 0.72;
	float filigree = 0.65 + 0.35 * sin(UV.x * 48.0);
	float gold_mask = clamp((border_main + border_thin) * filigree * smoothstep(0.03, 0.08, UV.x) * smoothstep(0.97, 0.92, UV.x), 0.0, 1.0);

	// Velvet grazing sheen + hem soot weathering
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float sheen = pow(1.0 - ndv, 3.0) * 0.14;
	float hem_grime = smoothstep(0.76, 1.0, v_tatter_band) * (0.45 + 0.55 * wear);

	vec3 cloth = u_cloth_color * (0.68 + 0.32 * wear + 0.12 * weave + 0.08 * fine);
	cloth += u_cloth_color * sheen * 0.95;
	cloth = mix(cloth, vec3(0.022, 0.020, 0.024), hem_grime * 0.62);

	vec3 col = mix(cloth, u_trim_color * (0.72 + 0.38 * fine), gold_mask * (1.0 - hem_grime * 0.35));
	ALBEDO = col;
	METALLIC = mix(0.02, 0.80, gold_mask);
	ROUGHNESS = mix(clamp(0.88 + (0.5 - weave) * 0.10 - sheen * 0.18, 0.66, 0.97), 0.32, gold_mask);
	SPECULAR = mix(0.22, 0.68, gold_mask);
}
"""


static func _make_armor_material(
	base_col: Color,
	edge_col: Color,
	metallic: float,
	roughness: float,
	patina: float
) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _SHADER_ARMOR_PBR
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("u_base_color", Vector3(base_col.r, base_col.g, base_col.b))
	mat.set_shader_parameter("u_edge_color", Vector3(edge_col.r, edge_col.g, edge_col.b))
	mat.set_shader_parameter("u_metallic", metallic)
	mat.set_shader_parameter("u_roughness", roughness)
	mat.set_shader_parameter("u_patina", patina)
	return mat


static func _make_cloak_material(cloth_col: Color, trim_col: Color, wind_amp: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _SHADER_CLOAK_WIND
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("u_cloth_color", Vector3(cloth_col.r, cloth_col.g, cloth_col.b))
	mat.set_shader_parameter("u_trim_color", Vector3(trim_col.r, trim_col.g, trim_col.b))
	mat.set_shader_parameter("u_wind_amp", wind_amp)
	return mat


static func _make_mesh_node(node_name: String, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	return mi


static func _build_part_mesh(builder_name: String, is_enemy: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	match builder_name:
		"_build_knight_iron_geo":
			_build_knight_iron_geo(verts, norms, uvs, indices, is_enemy)
		"_build_knight_trim_geo":
			_build_knight_trim_geo(verts, norms, uvs, indices, is_enemy)
		"_build_knight_under_geo":
			_build_knight_under_geo(verts, norms, uvs, indices, is_enemy)
		"_build_knight_visor_geo":
			_build_knight_visor_geo(verts, norms, uvs, indices, is_enemy)
		"_build_knight_blade_geo":
			_build_knight_blade_geo(verts, norms, uvs, indices, is_enemy)
	return _build_mesh(verts, norms, uvs, indices)


# ==============================================================================
# Sculpted Soulsborne Knight Anatomy & Armor Geometry
# Athletic combat stance: left lead leg forward (+X,-Z), right rear brace (-X,+Z),
# heroic V-tapered Gothic cuirass, multi-lame pauldrons, pointed sallet/greathelm
# (with sweeping Crucible horns for enemy), forged claymore in dueling guard.
# ==============================================================================

const _HIP_L := Vector3(0.03, 0.93, -0.115)
const _HIP_R := Vector3(-0.03, 0.93, 0.115)
const _KNEE_L := Vector3(0.15, 0.50, -0.145)
const _KNEE_R := Vector3(-0.02, 0.49, 0.155)
const _ANKLE_L := Vector3(0.10, 0.10, -0.155)
const _ANKLE_R := Vector3(-0.14, 0.10, 0.165)

const _SHLD_L := Vector3(0.04, 1.41, -0.255)
const _SHLD_R := Vector3(-0.01, 1.41, 0.255)
const _ELBOW_L := Vector3(0.00, 1.13, -0.335)
const _ELBOW_R := Vector3(-0.04, 1.13, 0.340)
const _WRIST_L := Vector3(0.21, 1.05, -0.255)
const _WRIST_R := Vector3(0.26, 1.08, 0.285)
const _HAND_L := Vector3(0.27, 1.04, -0.220)
const _HAND_R := Vector3(0.32, 1.08, 0.265)


static func _sword_frame() -> Dictionary:
	# Forged claymore held forward-upward in a heroic Soulsborne dueling guard
	var origin := _HAND_R
	var dir := Vector3(0.90, 0.39, -0.16).normalized()
	var up_ref := Vector3(-0.22, 0.94, 0.25).normalized()
	var side := dir.cross(up_ref).normalized()
	var blade_up := side.cross(dir).normalized()
	return {
		"origin": origin,
		"dir": dir,
		"up": blade_up,
		"side": side,
	}


static func _build_knight_iron_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# 1. Pointed Gothic Sabatons planted cleanly at y = 0.0
	_append_sabaton(verts, norms, uvs, indices, _ANKLE_L, deg_to_rad(10.0))
	_append_sabaton(verts, norms, uvs, indices, _ANKLE_R, deg_to_rad(-24.0))

	# 2. Anatomically Contoured Greaves (ankle -> knee) & Thigh Cuisses (knee -> hip)
	_append_limb_tube(verts, norms, uvs, indices, _ANKLE_L, _KNEE_L,
		[0.056, 0.072, 0.080, 0.068], [0.052, 0.066, 0.074, 0.064], 10)
	_append_limb_tube(verts, norms, uvs, indices, _ANKLE_R, _KNEE_R,
		[0.056, 0.072, 0.080, 0.068], [0.052, 0.066, 0.074, 0.064], 10)
	_append_limb_tube(verts, norms, uvs, indices, _KNEE_L, _HIP_L,
		[0.070, 0.088, 0.098, 0.092], [0.066, 0.084, 0.095, 0.090], 10)
	_append_limb_tube(verts, norms, uvs, indices, _KNEE_R, _HIP_R,
		[0.070, 0.088, 0.098, 0.092], [0.066, 0.084, 0.095, 0.090], 10)

	# 3. Sculpted Pointed Gothic Knee Poleyns (front armored knee cap + side fan)
	_append_poleyn(verts, norms, uvs, indices, _KNEE_L + Vector3(0.048, 0.005, -0.005), -1.0)
	_append_poleyn(verts, norms, uvs, indices, _KNEE_R + Vector3(0.048, 0.005, 0.008), 1.0)

	# 4. Fluted Gothic Breastplate / Cuirass (tapered waist -> vaulted ribcage -> shoulders)
	_append_cuirass(verts, norms, uvs, indices, is_enemy)

	# 5. Layered Fluted Gorget Collar (throat & jaw guard)
	_append_gorget(verts, norms, uvs, indices)

	# 6. Articulated Steel Faulds & Layered Hanging Tasset Plates
	_append_faulds_and_tassets(verts, norms, uvs, indices, is_enemy)

	# 7. Multi-Lame Curved Gothic Pauldrons (+ upturned haute-piece neck guard)
	_append_pauldron(verts, norms, uvs, indices, _SHLD_L, -1.0, is_enemy)
	_append_pauldron(verts, norms, uvs, indices, _SHLD_R, 1.0, is_enemy)

	# 8. Articulated Arms: Rerebraces, Pointed Elbow Couters, Vambraces & Flared Gauntlets
	_append_limb_tube(verts, norms, uvs, indices, _SHLD_L, _ELBOW_L,
		[0.076, 0.070, 0.064, 0.058], [0.072, 0.066, 0.060, 0.056], 10)
	_append_limb_tube(verts, norms, uvs, indices, _SHLD_R, _ELBOW_R,
		[0.078, 0.072, 0.066, 0.060], [0.074, 0.068, 0.062, 0.058], 10)
	_append_limb_tube(verts, norms, uvs, indices, _ELBOW_L, _WRIST_L,
		[0.058, 0.065, 0.060, 0.052], [0.056, 0.062, 0.058, 0.050], 10)
	_append_limb_tube(verts, norms, uvs, indices, _ELBOW_R, _WRIST_R,
		[0.060, 0.068, 0.062, 0.054], [0.058, 0.064, 0.060, 0.052], 10)
	# Flared gauntlet cuffs & sculpted armored knuckle gauntlets
	_append_gauntlet(verts, norms, uvs, indices, _WRIST_L, _HAND_L, -1.0)
	_append_gauntlet(verts, norms, uvs, indices, _WRIST_R, _HAND_R, 1.0)
	# Elbow couter shields
	_append_couter(verts, norms, uvs, indices, _ELBOW_L + Vector3(-0.03, -0.01, -0.025), -1.0)
	_append_couter(verts, norms, uvs, indices, _ELBOW_R + Vector3(-0.03, -0.01, 0.025), 1.0)

	# 9. Sculpted Gothic Fluted Greathelm / Pointed Sallet Visor
	_append_greathelm(verts, norms, uvs, indices, is_enemy)

	# 10. Enemy Boss Variant: Sweeping Crucible / Night's Cavalry Twin Curved Horns
	if is_enemy:
		_append_crucible_horn(verts, norms, uvs, indices, -1.0)
		_append_crucible_horn(verts, norms, uvs, indices, 1.0)


static func _build_knight_trim_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# 1. Breastplate central gold keel ridge & contoured V-collar filigree (proud of cuirass)
	var bulk := 1.07 if is_enemy else 1.0
	var keel_x_bot := 0.012 + 0.148 * bulk + 0.028
	var keel_x_mid := 0.016 + 0.186 * bulk + 0.052
	var keel_x_top := 0.008 + 0.165 * bulk + 0.036
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		Vector3(keel_x_bot, 1.05, 0.0), Vector3(keel_x_mid, 1.30, 0.0), 0.018, 0.016)
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		Vector3(keel_x_mid, 1.30, 0.0), Vector3(keel_x_top, 1.425, 0.0), 0.018, 0.016)
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		Vector3(keel_x_mid - 0.008, 1.335, 0.0), Vector3(0.115 * bulk, 1.445, -0.175 * bulk), 0.016, 0.014)
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		Vector3(keel_x_mid - 0.008, 1.335, 0.0), Vector3(0.110 * bulk, 1.445, 0.175 * bulk), 0.016, 0.014)

	# 2. Gorget upper tarnished-gold rim ring
	_append_ring_band(verts, norms, uvs, indices, Vector3(0.02, 1.545, 0.0), 0.122, 0.118, 0.024, 0.014, 14)

	# 3. Sword-belt tarnished-gold buckle + side clasps
	_append_oriented_box(verts, norms, uvs, indices, Vector3(0.168, 0.965, 0.0), Vector3(0.032, 0.075, 0.082), Vector3.ZERO)
	_append_oriented_box(verts, norms, uvs, indices, Vector3(0.04, 0.965, -0.195), Vector3(0.055, 0.052, 0.026), Vector3.ZERO)
	_append_oriented_box(verts, norms, uvs, indices, Vector3(0.01, 0.965, 0.195), Vector3(0.055, 0.052, 0.026), Vector3.ZERO)

	# 4. Pauldron gold rim arches & haute-piece trim
	for side in [-1.0, 1.0]:
		var sh := _SHLD_L if side < 0.0 else _SHLD_R
		_append_pauldron_trim(verts, norms, uvs, indices, sh, side, is_enemy)

	# 5. Knee poleyn gold medial ridges
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		_KNEE_L + Vector3(0.095, -0.055, -0.005), _KNEE_L + Vector3(0.095, 0.060, -0.005), 0.014, 0.016)
	_append_oriented_bevel_strip(verts, norms, uvs, indices,
		_KNEE_R + Vector3(0.095, -0.055, 0.008), _KNEE_R + Vector3(0.095, 0.060, 0.008), 0.014, 0.016)

	# 6. Greathelm tarnished-gold brow filigree crown & swept Gothic comb crest
	_append_helm_crest_and_brow(verts, norms, uvs, indices, is_enemy)

	# 7. Forged Greatsword Crossguard (swept flared quillons), Languet & Faceted Pommel
	var sf := _sword_frame()
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]
	var guard_pos := o + d * 0.14
	var quillon_span := 0.21 if is_enemy else 0.18

	# Swept curved crossguard arms flaring slightly forward toward the blade
	for qside_v in [-1.0, 1.0]:
		var qside: float = qside_v
		var rings: Array = []
		var uv_vs: Array[float] = []
		var segs := 5
		for k in range(segs + 1):
			var t := float(k) / float(segs)
			var q_center: Vector3 = guard_pos + u * (qside * t * quillon_span) + d * (t * t * 0.052)
			var w_d := lerpf(0.028, 0.016, t) + (0.010 if k == segs else 0.0)
			var w_s := lerpf(0.024, 0.014, t) + (0.008 if k == segs else 0.0)
			# Ring lies in (d, s) plane advancing along qside * u
			var ax_up: Vector3 = u * qside
			var ax_x := d
			var ax_z := ax_x.cross(ax_up).normalized()
			rings.append(_ellipse_ring(q_center, ax_x, ax_z, w_d, w_s, 6))
			uv_vs.append(t)
		_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true)

	# Central crossguard medallion / languet
	_append_basis_box(verts, norms, uvs, indices, guard_pos + d * 0.02, d, u, s, Vector3(0.095, 0.072, 0.044))

	# Grip metallic spacer ring
	var ring_pos := o - d * 0.02
	_append_basis_cylinder(verts, norms, uvs, indices, ring_pos - d * 0.015, ring_pos + d * 0.015, d, u, s, 0.024, 0.024, 8)

	# Faceted octagonal tarnished-gold pommel (advancing along -d; (-s) x (-d) == +u)
	var pom_start := o - d * 0.145
	var pom_rings_rh: Array = [
		_ellipse_ring(pom_start, -s, u, 0.022, 0.020, 8),
		_ellipse_ring(pom_start - d * 0.034, -s, u, 0.045, 0.038, 8),
		_ellipse_ring(pom_start - d * 0.072, -s, u, 0.026, 0.022, 8),
	]
	_append_loft(verts, norms, uvs, indices, pom_rings_rh, [0.0, 0.5, 1.0], false, true, true,
		pom_start + d * 0.005, pom_start - d * 0.092)


static func _build_knight_under_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	_is_enemy: bool
) -> void:
	# 1. Thick leather sword belt encircling waist
	_append_ring_band(verts, norms, uvs, indices, Vector3(0.005, 0.965, 0.0), 0.162, 0.194, 0.064, 0.018, 16)

	# 2. Inner chainmail neck/pelvis under-layer sealing armor joints
	_append_limb_tube(verts, norms, uvs, indices, Vector3(0.0, 0.78, 0.0), Vector3(0.0, 0.99, 0.0),
		[0.145, 0.155, 0.142], [0.175, 0.185, 0.172], 12)
	_append_limb_tube(verts, norms, uvs, indices, Vector3(0.015, 1.46, 0.0), Vector3(0.025, 1.59, 0.0),
		[0.088, 0.082, 0.080], [0.088, 0.082, 0.080], 10)

	# 3. Contoured leather-wrapped greatsword grip
	var sf := _sword_frame()
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]
	var grip_rings: Array = [
		_ellipse_ring(o - d * 0.15, s, u, 0.017, 0.020, 8),
		_ellipse_ring(o - d * 0.05, s, u, 0.021, 0.025, 8),
		_ellipse_ring(o + d * 0.05, s, u, 0.022, 0.026, 8),
		_ellipse_ring(o + d * 0.13, s, u, 0.020, 0.024, 8),
	]
	# Advancing along +d: right-handed basis is (s, d, -u) because s x d = (d x u) x d = u? Wait:
	# Earlier: side = dir.cross(up_ref), blade_up = side.cross(dir).
	# Check: side x dir = blade_up! So (side, dir, blade_up) IS right-handed (ax_x = side, ax_y = dir, ax_z = blade_up)!
	_append_loft(verts, norms, uvs, indices, grip_rings, [0.0, 0.35, 0.70, 1.0], true, true, true)


static func _build_knight_visor_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# Curved glowing V-slit visor nestled proud along the pointed sallet prow
	var y_eye := 1.692
	var slit_h := 0.016 if is_enemy else 0.014
	var segs := 6
	var half_span := 0.086
	var top_pts := PackedVector3Array()
	var bot_pts := PackedVector3Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var z := lerpf(-half_span, half_span, t)
		var az := absf(z) / half_span
		var x := (0.214 if is_enemy else 0.208) - az * az * 0.056
		var y_dip := -0.009 * (1.0 - az)
		top_pts.append(Vector3(x, y_eye + y_dip + slit_h * 0.5, z))
		bot_pts.append(Vector3(x, y_eye + y_dip - slit_h * 0.5, z))

	# Emit CW outward front ribbon (+X normal)
	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var bl := bot_pts[i]
		var br := bot_pts[i + 1]
		var tr := top_pts[i + 1]
		var tl := top_pts[i]
		# Viewed from +X: bl is bottom-left (-Z), br is bottom-right (+Z), tl top-left, tr top-right
		# CW from +X: bl -> tl -> tr and bl -> tr -> br
		_push_flat_tri(verts, norms, uvs, indices, bl, tl, tr, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0))
		_push_flat_tri(verts, norms, uvs, indices, bl, tr, br, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0))


static func _build_knight_blade_geo(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# Forged tapered double-edged Greatsword / Claymore with sculpted central fuller groove
	# Cross-section (8 pts in (s, u) plane, advancing along +d):
	# sharp top edge (+u) -> bevel -> fuller lip -> recessed fuller center -> fuller lip -> bevel -> sharp bot edge (-u)
	var sf := _sword_frame()
	var o: Vector3 = sf["origin"]
	var d: Vector3 = sf["dir"]
	var u: Vector3 = sf["up"]
	var s: Vector3 = sf["side"]

	var start := o + d * 0.155
	var blade_len := 1.28 if is_enemy else 1.16
	var base_w := 0.056 if is_enemy else 0.048

	var stations := [
		[0.00, base_w * 0.96, 0.015, 0.009],
		[0.14, base_w * 1.00, 0.015, 0.008],
		[0.42, base_w * 0.86, 0.013, 0.007],
		[0.68, base_w * 0.72, 0.011, 0.008],
		[0.86, base_w * 0.50, 0.009, 0.009],
		[0.95, base_w * 0.24, 0.006, 0.006],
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
		# Right-handed frame: (ax_x = s, ax_y = d, ax_z = u) since s.cross(d) == u!
		# Angle 0 = +s, pi/2 = +u, pi = -s, 3pi/2 = -u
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
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true, start - d * 0.004, tip_pt)


# ==============================================================================
# Individual Sculpted Armor Piece Builders
# ==============================================================================

static func _append_cuirass(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# Heroic V-tapered Gothic fluted breastplate with pronounced +X chest keel
	var sides := 16
	var bulk := 1.07 if is_enemy else 1.0
	var levels := [
		# [y, x_off, rx, rz, keel, flute]
		[0.95, 0.005, 0.135 * bulk, 0.168 * bulk, 0.014, 0.004],
		[1.06, 0.012, 0.148 * bulk, 0.188 * bulk, 0.026, 0.007],
		[1.18, 0.018, 0.172 * bulk, 0.228 * bulk, 0.042, 0.010],
		[1.30, 0.016, 0.186 * bulk, 0.256 * bulk, 0.048, 0.010],
		[1.41, 0.008, 0.165 * bulk, 0.258 * bulk, 0.032, 0.007],
		[1.48, 0.006, 0.118 * bulk, 0.162 * bulk, 0.012, 0.003],
	]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for li in range(levels.size()):
		var lv: Array = levels[li]
		var y: float = lv[0]
		var x_off: float = lv[1]
		var rx: float = lv[2]
		var rz: float = lv[3]
		var keel: float = lv[4]
		var flute: float = lv[5]
		var ring := PackedVector3Array()
		for i in range(sides):
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			# Pointed Gothic chest ridge toward +X, slight sculpted back taper toward -X
			var front := maxf(0.0, ca)
			var back := maxf(0.0, -ca)
			var ridge := pow(front, 3.0) * keel
			var groove := sin(ang * 6.0) * flute * (0.3 + 0.7 * front)
			var x := x_off + ca * rx + ridge - back * 0.018 + ca * groove
			var z := sa * rz * (1.0 - 0.08 * back) + sa * groove
			ring.append(Vector3(x, y, z))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))

	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_gorget(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array
) -> void:
	# Flared layered Gothic neck-guard rising around the throat
	var sides := 14
	var levels := [
		[1.44, 0.014, 0.156, 0.195, 0.022],
		[1.49, 0.018, 0.132, 0.152, 0.018],
		[1.545, 0.020, 0.118, 0.116, 0.014],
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
			var front := pow(maxf(0.0, ca), 2.5) * float(lv[4])
			ring.append(Vector3(float(lv[1]) + ca * float(lv[2]) + front, float(lv[0]), sa * float(lv[3])))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_faulds_and_tassets(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# Flared scalloped steel hip faulds
	var sides := 16
	var levels := [
		[0.75, 0.00, 0.195, 0.242],
		[0.83, 0.005, 0.180, 0.220],
		[0.91, 0.008, 0.160, 0.194],
		[0.96, 0.008, 0.148, 0.180],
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
			var scallop := 1.0 + 0.045 * cos(ang * 8.0) * flare_frac
			ring.append(Vector3(float(lv[1]) + ca * float(lv[2]) * scallop, float(lv[0]), sa * float(lv[3]) * scallop))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)

	# 4 articulated beveled hanging tasset plates over front & side thighs
	var tasset_len := 0.28 if is_enemy else 0.24
	var tasset_specs := [
		[Vector3(0.13, 0.88, -0.12), Vector3(0.04, 0.35, -0.22)],
		[Vector3(0.11, 0.88, 0.12), Vector3(-0.04, -0.35, -0.22)],
		[Vector3(0.02, 0.87, -0.21), Vector3(-0.24, 1.35, -0.06)],
		[Vector3(-0.02, 0.87, 0.21), Vector3(0.24, -1.35, -0.06)],
	]
	for spec in tasset_specs:
		var pos: Vector3 = spec[0]
		var rot: Vector3 = spec[1]
		var b := Basis.from_euler(rot)
		# Tapered beveled armor plate hanging down along -b.y
		var p_rings: Array = []
		var p_vs: Array[float] = [0.0, 0.45, 0.85, 1.0]
		var ws := [0.065, 0.078, 0.072, 0.036]
		var ts := [0.016, 0.018, 0.015, 0.010]
		for k in range(4):
			var drop := -p_vs[k] * tasset_len
			var c := pos + b.y * drop + b.x * (p_vs[k] * 0.032)
			# Right-handed frame advancing downward (-b.y): ax_x = -b.x, ax_y = -b.y, ax_z = b.z
			# Check: (-b.x) x (-b.y) = +(b.x x b.y) = +b.z!
			var hw: float = ws[k]
			var ht: float = ts[k]
			p_rings.append(PackedVector3Array([
				c + (-b.x) * ht,
				c + b.z * hw,
				c + b.x * (ht * 1.45),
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
	# Sleek deltoid-hugging multi-lame Gothic pauldron:
	# Main vaulted shoulder dome + 2 progressively tilted overlapping arm lames + haute-piece
	var sc := 1.10 if is_enemy else 1.0
	var pivot := shoulder_pos + Vector3(0.0, 0.025, side * 0.02)

	# 1. Main vaulted Gothic shoulder dome tilted naturally over the shoulder joint
	var dome_tilt := Basis(Vector3.RIGHT, side * 0.42)
	var d_rings: Array = []
	var d_vs: Array[float] = [0.0, 0.38, 0.76, 1.0]
	var d_hs: Array[float] = [-0.035, 0.022, 0.068, 0.096]
	var d_rxs: Array[float] = [0.132, 0.124, 0.096, 0.044]
	var d_rzs: Array[float] = [0.114, 0.106, 0.082, 0.038]
	for k in range(4):
		var ring := PackedVector3Array()
		var segs := 14
		var h_k := d_hs[k] * sc
		var rx_k := d_rxs[k] * sc
		var rz_k := d_rzs[k] * sc
		for i in range(segs):
			var ang := float(i) / float(segs) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var ridge := pow(maxf(0.0, sa * side), 2.0) * 0.014 * sc
			var local_p := Vector3(ca * rx_k, h_k, sa * rz_k + side * ridge)
			ring.append(pivot + dome_tilt * local_p)
		d_rings.append(ring)
	_append_loft(verts, norms, uvs, indices, d_rings, d_vs, true, true, true)

	# 2. Two overlapping curved lower lames wrapping smoothly down the deltoid
	for lame in range(2):
		var lf := float(lame + 1)
		var l_tilt := Basis(Vector3.RIGHT, side * (0.64 + lf * 0.22))
		var l_center := pivot + Vector3(0.0, -0.042 * lf * sc, side * (0.044 + lf * 0.016) * sc)
		var l_rx := (0.120 - lf * 0.012) * sc
		var l_rz := (0.096 - lf * 0.010) * sc
		var l_rings: Array = []
		var l_vs: Array[float] = [0.0, 0.55, 1.0]
		var l_hs: Array[float] = [-0.032, 0.002, 0.032]
		var l_scs: Array[float] = [1.03, 0.98, 0.84]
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

	# 3. Upturned Gothic haute-piece flange protecting the neck (+ Crucible boss ridge for enemy)
	var fin_h := 0.135 if is_enemy else 0.088
	var fin_pos := shoulder_pos + Vector3(0.0, 0.098, -side * 0.052)
	var fin_rot := Vector3(side * -0.28, 0.0, 0.0)
	_append_oriented_box(verts, norms, uvs, indices, fin_pos, Vector3(0.145 * sc, fin_h, 0.024), fin_rot)
	if is_enemy:
		_append_oriented_box(verts, norms, uvs, indices,
			shoulder_pos + Vector3(-0.008, 0.118, side * 0.048),
			Vector3(0.032, 0.115, 0.135),
			Vector3(side * 0.58, 0.0, -0.10))


static func _append_pauldron_trim(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	shoulder_pos: Vector3,
	side: float,
	is_enemy: bool
) -> void:
	# Tilted tarnished-gold lower pauldron trim band following the deltoid curve
	var sc := 1.10 if is_enemy else 1.0
	var tilt := Basis(Vector3.RIGHT, side * 1.06)
	var c := shoulder_pos + Vector3(0.0, -0.072 * sc, side * 0.088 * sc)
	var rx := 0.104 * sc
	var rz := 0.084 * sc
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


static func _append_gauntlet(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	wrist_pos: Vector3,
	hand_pos: Vector3,
	side: float
) -> void:
	# Flared Gothic gauntlet cuff + sculpted domed knuckle guard + curled armored fist & thumb
	var fwd := (hand_pos - wrist_pos).normalized()
	var up := Vector3.UP
	var lat := fwd.cross(up).normalized()
	up = lat.cross(fwd).normalized()
	# Right-handed basis advancing along fwd: ax_x = lat, ax_y = fwd, ax_z = up (lat x fwd == up)
	var cuff_back := wrist_pos - fwd * 0.065
	var knuckle := hand_pos + fwd * 0.025
	var fist_tip := hand_pos + fwd * 0.072

	var c_rings: Array = [
		_ellipse_ring(cuff_back, lat, up, 0.064, 0.060, 10),
		_ellipse_ring(wrist_pos, lat, up, 0.052, 0.048, 10),
		_ellipse_ring(hand_pos - fwd * 0.005, lat, up, 0.054, 0.044, 10),
		_ellipse_ring(knuckle, lat, up, 0.052, 0.042, 10),
		_ellipse_ring(fist_tip - up * 0.012, lat, up, 0.036, 0.030, 10),
	]
	_append_loft(verts, norms, uvs, indices, c_rings, [0.0, 0.28, 0.58, 0.80, 1.0], true, true, true,
		cuff_back - fwd * 0.008, fist_tip + fwd * 0.014 - up * 0.018)

	# Armored dorsal knuckle plate & curled thumb guard
	_append_basis_box(verts, norms, uvs, indices,
		knuckle + up * 0.028, fwd, up, lat, Vector3(0.058, 0.026, 0.088))
	_append_basis_box(verts, norms, uvs, indices,
		hand_pos + fwd * 0.018 - lat * (side * 0.044) - up * 0.006,
		fwd, up, lat, Vector3(0.054, 0.032, 0.032))


static func _append_poleyn(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	side: float
) -> void:
	# Pointed Gothic knee guard dome + outer fan wing
	var rings: Array = []
	var uv_vs: Array[float] = [0.0, 0.5, 1.0]
	var ys := [-0.072, 0.0, 0.072]
	var rxs := [0.040, 0.068, 0.042]
	var rzs := [0.056, 0.078, 0.058]
	for k in range(3):
		var ring := PackedVector3Array()
		for i in range(10):
			var ang := float(i) / 10.0 * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var prow := pow(maxf(0.0, ca), 2.5) * 0.028
			var wing := maxf(0.0, sa * side) * 0.032
			ring.append(center + Vector3(ca * rxs[k] + prow, ys[k], sa * rzs[k] + side * wing))
		rings.append(ring)
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_couter(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	side: float
) -> void:
	# Pointed Gothic elbow guard shell
	var rings: Array = []
	var uv_vs: Array[float] = [0.0, 0.5, 1.0]
	var ys := [-0.052, 0.0, 0.052]
	var rs := [0.036, 0.062, 0.038]
	for k in range(3):
		var ring := PackedVector3Array()
		for i in range(8):
			var ang := float(i) / 8.0 * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var spike := pow(maxf(0.0, -ca), 2.0) * 0.025
			ring.append(center + Vector3(ca * rs[k] - spike, ys[k], sa * rs[k] + side * 0.012))
		rings.append(ring)
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true)


static func _append_sabaton(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	ankle_pos: Vector3,
	yaw_rad: float
) -> void:
	# Smooth armored ankle-guard cuff bridging the greave into the pointed Gothic sabaton
	_append_limb_tube(verts, norms, uvs, indices,
		Vector3(ankle_pos.x, 0.055, ankle_pos.z),
		Vector3(ankle_pos.x, 0.145, ankle_pos.z),
		[0.064, 0.068, 0.060], [0.060, 0.064, 0.056], 10)

	# Sculpted pointed Gothic armored boot grounded cleanly with flat sole at y = 0.0
	var b := Basis(Vector3.UP, yaw_rad)
	var heel_base := Vector3(ankle_pos.x, 0.0, ankle_pos.z) - b.x * 0.062
	var stations := [
		# [dist_x, y_top, half_w]
		[0.00, 0.092, 0.048],
		[0.058, 0.120, 0.060],
		[0.145, 0.090, 0.062],
		[0.220, 0.052, 0.048],
		[0.278, 0.022, 0.024],
	]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for si in range(stations.size()):
		var st: Array = stations[si]
		var dx: float = st[0]
		var yt: float = st[1]
		var hw: float = st[2]
		var c_base := heel_base + b.x * dx
		# 6-point flat-sole arched armored boot profile around +b.x (ax_x = b.z, ax_z = b.y)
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

	var toe_tip := heel_base + b.x * 0.308 + b.y * 0.011
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true, heel_base - b.x * 0.016 + b.y * 0.044, toe_tip)


static func _append_greathelm(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# Sculpted Gothic Fluted Greathelm / Pointed Sallet Visor (y = 1.54..1.85)
	var sides := 16
	var levels := [
		# [y, x_off, rx, rz, visor_prow, flute]
		[1.545, 0.022, 0.120, 0.114, 0.018, 0.004],
		[1.615, 0.026, 0.118, 0.110, 0.046, 0.006],
		[1.685, 0.028, 0.124, 0.116, 0.062 if is_enemy else 0.056, 0.007],
		[1.745, 0.022, 0.128, 0.120, 0.036, 0.007],
		[1.805, 0.010, 0.112, 0.105, 0.016, 0.005],
		[1.845, 0.002, 0.066, 0.062, 0.006, 0.002],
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
		var flute: float = lv[5]
		var ring := PackedVector3Array()
		for i in range(sides):
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var front := maxf(0.0, ca)
			var back := maxf(0.0, -ca)
			# Pointed sallet brow/visor keel in front, swept tail in back
			var x := x_off + ca * rx + pow(front, 2.6) * prow - back * (0.022 if li <= 1 else 0.0)
			var z := sa * rz + sin(ang * 8.0) * flute * (0.2 + 0.8 * (1.0 - front))
			ring.append(Vector3(x, y, z))
		rings.append(ring)
		uv_vs.append(float(li) / float(levels.size() - 1))

	_append_loft(verts, norms, uvs, indices, rings, uv_vs, true, true, true,
		Vector3(0.02, 1.54, 0.0), Vector3(0.00, 1.862, 0.0))


static func _append_helm_crest_and_brow(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	is_enemy: bool
) -> void:
	# 1. Tarnished-gold brow filigree band wrapping across the visor brow
	_append_ring_band(verts, norms, uvs, indices, Vector3(0.032, 1.725, 0.0), 0.145, 0.126, 0.022, 0.014, 14)

	# 2. Raised swept Gothic comb crest running front-to-back along the skull crown
	var crest_pts := [
		Vector3(0.135, 1.785, 0.0),
		Vector3(0.080, 1.858, 0.0),
		Vector3(0.000, 1.882, 0.0),
		Vector3(-0.088, 1.872, 0.0),
		Vector3(-0.155, 1.815, 0.0),
	]
	var crest_hs := [0.018, 0.034, 0.042 if is_enemy else 0.036, 0.036, 0.022]
	var rings: Array = []
	var uv_vs: Array[float] = []
	for k in range(crest_pts.size()):
		var p: Vector3 = crest_pts[k]
		var prev_p: Vector3 = crest_pts[maxi(0, k - 1)]
		var next_p: Vector3 = crest_pts[mini(crest_pts.size() - 1, k + 1)]
		var tang := (next_p - prev_p).normalized()
		# Right-handed frame advancing along tang (in XY plane toward -X):
		# ax_x = tang.cross(Vector3(0,0,1)) -> normal in XY plane
		# ax_y = tang, ax_z = Vector3(0,0,1) -> check ax_x.cross(tang) == +Z?
		# If tang = (-1, 0, 0), tang x (0,0,1) = (0, 1, 0). Then (0,1,0) x (-1,0,0) = (0,0,+1)! YES!
		var n_up := tang.cross(Vector3(0.0, 0.0, 1.0)).normalized()
		var h: float = crest_hs[k]
		var w := 0.014 if k > 0 and k < crest_pts.size() - 1 else 0.008
		rings.append(PackedVector3Array([
			p + n_up * h,
			p + Vector3(0.0, 0.0, w),
			p - n_up * (h * 0.45),
			p - Vector3(0.0, 0.0, w),
		]))
		uv_vs.append(float(k) / float(crest_pts.size() - 1))
	_append_loft(verts, norms, uvs, indices, rings, uv_vs, false, true, true)

	# 3. Enemy crown finial & horn base gold ferrules
	if is_enemy:
		_append_oriented_bevel_strip(verts, norms, uvs, indices,
			Vector3(0.06, 1.84, 0.0), Vector3(0.07, 1.945, 0.0), 0.016, 0.016)
		for side in [-1.0, 1.0]:
			_append_oriented_box(verts, norms, uvs, indices,
				Vector3(0.02, 1.77, side * 0.115), Vector3(0.048, 0.046, 0.042), Vector3(side * 0.35, 0.0, 0.0))


static func _append_crucible_horn(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	side: float
) -> void:
	# Sweeping curved dark-iron Crucible / Night's Cavalry horn rising from helm temple
	var segs := 8
	var spine: Array[Vector3] = []
	var radii: Array[float] = []
	for k in range(segs + 1):
		var t := float(k) / float(segs)
		# Sweep outward, slightly forward-then-back, and sharply upward to imposing tip
		var x := 0.028 + sin(t * PI * 0.9) * 0.068 - t * t * 0.130
		var y := 1.765 + t * 0.082 + pow(t, 1.75) * 0.195
		var z := side * (0.105 + sin(t * PI * 0.72) * 0.155 + t * 0.032)
		spine.append(Vector3(x, y, z))
		radii.append(lerpf(0.035, 0.006, pow(t, 0.76)))

	var rings: Array = []
	var uv_vs: Array[float] = []
	for k in range(segs):
		var p := spine[k]
		var tang := (spine[k + 1] - spine[maxi(0, k - 1)]).normalized()
		var ref := Vector3(1.0, 0.0, 0.0) if absf(tang.x) < 0.88 else Vector3(0.0, 1.0, 0.0)
		var ax_x := tang.cross(ref).normalized()
		var ax_z := ax_x.cross(tang).normalized()
		rings.append(_ellipse_ring(p, ax_x, ax_z, radii[k], radii[k] * 0.82, 8))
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
	# Multi-segment draped Gothic tattered cloak (8x10 grid = 9x11 verts, 160 tris)
	# Pinned across upper shoulders (v=0) cascading to notched tattered hem near ankles (v=1).
	var cols := 8
	var rows := 10
	var v_start := verts.size()
	var top_y := 1.465
	var bot_y := 0.10 if is_enemy else 0.13

	# Pre-sculpted organic swallowtail / notched hem profile per column
	var hem_notches := [0.06, 0.01, 0.11, 0.02, 0.00, 0.03, 0.10, 0.01, 0.07]

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		var half_w := lerpf(0.245, 0.43 if is_enemy else 0.39, pow(v, 0.78))
		# Natural drape backward over cuirass and billowing gently away from calves
		var base_x := -0.135 - 0.11 * sin(v * PI * 0.65) - 0.23 * pow(v, 1.25)
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var s_u := (u - 0.5) * 2.0  # -1..+1 across width (-Z..+Z)
			var z := s_u * half_w
			# Wrap upper shoulders slightly forward around pauldrons; drape soft pleats below
			var wrap_x := (1.0 - v) * (1.0 - v) * (s_u * s_u) * 0.11
			var pleats := sin(u * PI * 3.0) * 0.036 * pow(v, 0.85)
			var x := base_x + wrap_x - pleats
			var notch: float = hem_notches[c] * smoothstep(0.68, 1.0, v)
			var y := lerpf(top_y, bot_y, v) + notch - (1.0 - v) * (s_u * s_u) * 0.022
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
			# CW outward facing -X (behind knight): (c-a)x(b-a) = (0,-dy,0)x(0,0,+dz) = (-dy*dz,0,0)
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
	var hx := ax_x * (size.x * 0.5)
	var hy := ax_y * (size.y * 0.5)
	var hz := ax_z * (size.z * 0.5)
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
	var faces := [
		[4, 7, 6, 5],
		[1, 2, 3, 0],
		[5, 6, 2, 1],
		[0, 3, 7, 4],
		[7, 3, 2, 6],
		[0, 4, 5, 1],
	]
	for f in faces:
		_push_flat_tri(verts, norms, uvs, indices, p[f[0]], p[f[1]], p[f[2]],
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0))
		_push_flat_tri(verts, norms, uvs, indices, p[f[0]], p[f[2]], p[f[3]],
			Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))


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


static func _build_mesh(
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
