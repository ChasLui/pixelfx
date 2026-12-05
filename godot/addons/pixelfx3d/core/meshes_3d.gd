extends RefCounted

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
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	return _build_mesh(verts, norms, uvs, indices)

static func ribbon_mesh() -> ArrayMesh:
	# 3D curved crescent slash arc ribbon: radius 1.0, 36 segments along 210 deg
	# centered around +X so directional slashes sweep cleanly toward the target.
	# 4-row beveled cross-section: inner wake (v=0) -> inner slope -> thick ridge -> sharp outer edge (v=1).
	var segs := 36
	var arc_rad := deg_to_rad(210.0)
	var rows := 4
	var v_coords := PackedFloat32Array([0.0, 0.36, 0.76, 1.0])

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var ang := lerpf(-arc_rad * 0.5, arc_rad * 0.5, u)
		var ca := cos(ang)
		var sa := sin(ang)
		# Tapered crescent profile: narrow razor tips, bold broad belly
		var tip := pow(maxf(0.0, sin(u * PI)), 0.52)
		var r_outer := 1.0
		var r_inner := maxf(0.16, r_outer - 0.68 * tip)
		var y_camber := 0.055 * tip

		for r in range(rows):
			var v := v_coords[r]
			var rad := lerpf(r_inner, r_outer, v)
			var y := 0.0
			var ny := 1.0
			var nr := 0.0
			if r == 0:
				y = -0.025 * tip
				nr = -0.22
				ny = 0.975
			elif r == 1:
				y = 0.015 * tip
				nr = -0.08
				ny = 0.996
			elif r == 2:
				y = y_camber
				nr = 0.14
				ny = 0.99
			else:
				y = 0.005 * tip
				nr = 0.45
				ny = 0.893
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
			if i > 0:
				indices.append(a); indices.append(d); indices.append(c)
			if i < segs - 1:
				indices.append(a); indices.append(c); indices.append(b)

	return _build_mesh(verts, norms, uvs, indices)

static func shell_mesh() -> ArrayMesh:
	# Smooth UV sphere: 24 radial segments x 16 rings, radius 1.0
	var radial := 24
	var rings := 16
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
			var n := Vector3(cos(theta) * sp, cp, sin(theta) * sp)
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
	# Sharp faceted 6-sided crystal / octahedral-prism spire with crisp flat normals.
	# Tapered tip at +Y (1.0), faceted bevel shoulders, pointed base at -0.35.
	var sides := 6
	var apex := Vector3(0.0, 1.0, 0.0)
	var base := Vector3(0.0, -0.38, 0.0)
	var r_lo := 0.36
	var r_hi := 0.44
	var y_lo := -0.06
	var y_hi := 0.48

	var lo_ring: Array[Vector3] = []
	var hi_ring: Array[Vector3] = []
	for i in range(sides):
		var a0 := float(i) / float(sides) * TAU
		var a1 := a0 + (TAU / float(sides)) * 0.25
		lo_ring.append(Vector3(cos(a0) * r_lo, y_lo, sin(a0) * r_lo))
		hi_ring.append(Vector3(cos(a1) * r_hi, y_hi, sin(a1) * r_hi))

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in range(sides):
		var j := (i + 1) % sides
		var u0 := float(i) / float(sides)
		var u1 := float(i + 1) / float(sides)
		var um := 0.5 * (u0 + u1)

		# Upper pyramid crystal tip
		_push_flat_tri(verts, norms, uvs, indices, hi_ring[i], hi_ring[j], apex,
			Vector2(u0, 0.65), Vector2(u1, 0.65), Vector2(um, 1.0))
		# Faceted bevel mid-band (2 crisp triangles per face)
		_push_flat_tri(verts, norms, uvs, indices, lo_ring[i], lo_ring[j], hi_ring[j],
			Vector2(u0, 0.25), Vector2(u1, 0.25), Vector2(u1, 0.65))
		_push_flat_tri(verts, norms, uvs, indices, lo_ring[i], hi_ring[j], hi_ring[i],
			Vector2(u0, 0.25), Vector2(u1, 0.65), Vector2(u0, 0.65))
		# Lower base pyramid
		_push_flat_tri(verts, norms, uvs, indices, base, lo_ring[j], lo_ring[i],
			Vector2(um, 0.0), Vector2(u1, 0.25), Vector2(u0, 0.25))

	return _build_mesh(verts, norms, uvs, indices)

static func beam_mesh() -> ArrayMesh:
	# Open cylinder from y=0.0 to y=1.0, radius 0.5, 20 radial segments, 10 vertical rings.
	var radial := 20
	var rings := 10
	var radius := 0.5

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for y in range(rings + 1):
		var v := float(y) / float(rings)
		for x in range(radial + 1):
			var u := float(x) / float(radial)
			var ang := u * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			verts.append(Vector3(ca * radius, v, sa * radius))
			norms.append(Vector3(ca, 0.0, sa))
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
	# Horizontal XZ quad (-0.5..0.5 at y=0, UV 0..1, normal +Y)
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
	# Combined dark-iron Tarnished knight silhouette ArrayMesh (height ~1.85m, feet at y=0, facing +X).
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# Boots & greaves
	_append_box(verts, norms, uvs, indices, Vector3(0.0, 0.42, -0.14), Vector3(0.18, 0.84, 0.16))
	_append_box(verts, norms, uvs, indices, Vector3(0.0, 0.42, 0.14), Vector3(0.18, 0.84, 0.16))
	# Cuirass torso
	_append_box(verts, norms, uvs, indices, Vector3(0.0, 1.14, 0.0), Vector3(0.30, 0.62, 0.44))
	# Pauldrons
	_append_box(verts, norms, uvs, indices, Vector3(0.0, 1.38, -0.31), Vector3(0.24, 0.22, 0.22))
	_append_box(verts, norms, uvs, indices, Vector3(0.0, 1.38, 0.31), Vector3(0.24, 0.22, 0.22))
	# Arms
	_append_box(verts, norms, uvs, indices, Vector3(0.04, 1.05, -0.31), Vector3(0.14, 0.50, 0.14))
	_append_box(verts, norms, uvs, indices, Vector3(0.16, 1.06, 0.31), Vector3(0.24, 0.16, 0.14))
	# Greathelm
	_append_box(verts, norms, uvs, indices, Vector3(0.02, 1.66, 0.0), Vector3(0.26, 0.32, 0.24))
	# Tattered cape silhouette behind (-X)
	_append_box(verts, norms, uvs, indices, Vector3(-0.22, 0.82, 0.0), Vector3(0.08, 1.16, 0.46))
	# Broadsword held forward-right
	_append_box(verts, norms, uvs, indices, Vector3(0.66, 1.10, 0.31), Vector3(0.95, 0.06, 0.03))
	_append_box(verts, norms, uvs, indices, Vector3(0.24, 1.10, 0.31), Vector3(0.05, 0.26, 0.05))

	return _build_mesh(verts, norms, uvs, indices)

static func build_tarnished_dummy(parent: Node3D = null) -> Node3D:
	var root := Node3D.new()
	root.name = "TarnishedKnight"

	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.14, 0.15, 0.17, 1.0)
	iron.metallic = 0.82
	iron.roughness = 0.36

	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.52, 0.41, 0.20, 1.0)
	trim.metallic = 0.88
	trim.roughness = 0.30

	var cape_mat := StandardMaterial3D.new()
	cape_mat.albedo_color = Color(0.20, 0.08, 0.09, 1.0)
	cape_mat.metallic = 0.05
	cape_mat.roughness = 0.88
	cape_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.56, 0.60, 0.66, 1.0)
	steel.metallic = 0.94
	steel.roughness = 0.22

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.02, 0.02, 0.03, 1.0)
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.85, 0.62, 0.22, 1.0)
	visor_mat.emission_energy_multiplier = 1.6

	# Greaves & Sabatons
	for side in [-1.0, 1.0]:
		var leg := _part_cyl(0.085, 0.072, 0.78, iron, Vector3(0.0, 0.42, side * 0.14))
		root.add_child(leg)
		var boot := _part_box(Vector3(0.24, 0.11, 0.13), iron, Vector3(0.04, 0.055, side * 0.14))
		root.add_child(boot)
		var knee := _part_sphere(0.085, trim, Vector3(0.05, 0.48, side * 0.14))
		root.add_child(knee)

	# Armored Tassets & Cuirass
	var waist := _part_cyl(0.18, 0.22, 0.24, trim, Vector3(0.0, 0.84, 0.0))
	root.add_child(waist)
	var torso := _part_box(Vector3(0.28, 0.52, 0.42), iron, Vector3(0.0, 1.18, 0.0))
	root.add_child(torso)
	var chest_ridge := _part_box(Vector3(0.08, 0.42, 0.28), trim, Vector3(0.13, 1.20, 0.0))
	root.add_child(chest_ridge)

	# Fluted Pauldrons
	for side in [-1.0, 1.0]:
		var pauldron := _part_sphere(0.155, iron, Vector3(0.0, 1.40, side * 0.28))
		pauldron.scale = Vector3(1.0, 0.82, 1.15)
		root.add_child(pauldron)
		var rim := _part_box(Vector3(0.22, 0.04, 0.24), trim, Vector3(0.0, 1.32, side * 0.30))
		root.add_child(rim)

	# Arms
	var l_arm := _part_cyl(0.068, 0.058, 0.56, iron, Vector3(0.04, 1.10, -0.30))
	l_arm.rotation_degrees = Vector3(6.0, 0.0, 12.0)
	root.add_child(l_arm)

	var r_upper := _part_cyl(0.072, 0.062, 0.34, iron, Vector3(0.06, 1.22, 0.30))
	r_upper.rotation_degrees = Vector3(-8.0, 0.0, 26.0)
	root.add_child(r_upper)
	var r_fore := _part_cyl(0.062, 0.055, 0.34, iron, Vector3(0.24, 1.08, 0.30))
	r_fore.rotation_degrees = Vector3(0.0, 0.0, 82.0)
	root.add_child(r_fore)

	# Greathelm + crest + glowing visor slit
	var helm := _part_cyl(0.125, 0.138, 0.30, iron, Vector3(0.02, 1.66, 0.0))
	root.add_child(helm)
	var crown := _part_sphere(0.13, iron, Vector3(0.02, 1.80, 0.0))
	crown.scale = Vector3(1.05, 0.62, 0.96)
	root.add_child(crown)
	var crest := _part_box(Vector3(0.26, 0.09, 0.03), trim, Vector3(-0.02, 1.86, 0.0))
	root.add_child(crest)
	var visor := _part_box(Vector3(0.04, 0.03, 0.17), visor_mat, Vector3(0.14, 1.69, 0.0))
	root.add_child(visor)

	# Draped weathered cape
	var cape := _part_box(Vector3(0.04, 1.24, 0.46), cape_mat, Vector3(-0.22, 0.80, 0.0))
	cape.rotation_degrees = Vector3(0.0, 0.0, -10.0)
	root.add_child(cape)

	# Greatsword / Broadsword angled forward
	var sword := Node3D.new()
	sword.name = "Broadsword"
	sword.position = Vector3(0.38, 1.07, 0.30)
	sword.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	root.add_child(sword)
	sword.add_child(_part_cyl(0.022, 0.022, 0.28, trim, Vector3(-0.14, 0.0, 0.0), Vector3(0.0, 0.0, 90.0)))
	sword.add_child(_part_box(Vector3(0.05, 0.28, 0.05), trim, Vector3(0.0, 0.0, 0.0)))
	sword.add_child(_part_box(Vector3(1.08, 0.075, 0.022), steel, Vector3(0.56, 0.0, 0.0)))
	var tip := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.075, 0.18, 0.022)
	tip.mesh = pm
	tip.material_override = steel
	tip.position = Vector3(1.18, 0.0, 0.0)
	tip.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	sword.add_child(tip)

	if parent != null:
		parent.add_child(root)
	return root

static func _part_box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi

static func _part_cyl(top_r: float, bot_r: float, h: float, mat: Material, pos: Vector3, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	return mi

static func _part_sphere(r: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	return mi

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

static func _append_box(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	uvs: PackedVector2Array,
	indices: PackedInt32Array,
	center: Vector3,
	size: Vector3
) -> void:
	var h := size * 0.5
	var p := [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z),
		center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(h.x, -h.y, h.z),
		center + Vector3(h.x, h.y, h.z),
		center + Vector3(-h.x, h.y, h.z),
	]
	# CW front-facing quads viewed from outside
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
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
		_push_flat_tri(verts, norms, uvs, indices, p[f[0]], p[f[2]], p[f[3]],
			Vector2(0, 0), Vector2(1, 1), Vector2(0, 1))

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
