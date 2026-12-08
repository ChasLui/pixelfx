extends RefCounted

# ==============================================================================
# Museum-Grade Procedural 3D VFX Meshes & Articulated Soulsborne Knights
# ==============================================================================
# Thin orchestrator preserving 100% public API compatibility while delegating
# 100x character sculpture & procedural PBR lookdev to modular specialists:
#   - knight_geo_utils_3d.gd   (pose/frames, GeoBuckets, CW-outward primitives)
#   - knight_body_geo_3d.gd    (14 body & limb bones: armor, gauntlets, belt, spurs)
#   - knight_head_geo_3d.gd    (armet/sallet/Crucible helm, visor, crown, plume, horns)
#   - knight_weapons_geo_3d.gd (greatswords, shields, fittings, back straps)
#   - knight_cloth_geo_3d.gd   (tattered cape, layered mantle, cowl, split surcoat)
#   - knight_materials_3d.gd   (C++ FastNoiseLite PBR textures & Compatibility shaders)
# ==============================================================================

const U = preload("res://addons/pixelfx3d/core/knight_geo_utils_3d.gd")
const KBody = preload("res://addons/pixelfx3d/core/knight_body_geo_3d.gd")
const KHead = preload("res://addons/pixelfx3d/core/knight_head_geo_3d.gd")
const KWeapons = preload("res://addons/pixelfx3d/core/knight_weapons_geo_3d.gd")
const KCloth = preload("res://addons/pixelfx3d/core/knight_cloth_geo_3d.gd")
const KM = preload("res://addons/pixelfx3d/core/knight_materials_3d.gd")

# WeakRef cache so shaders & immutable ArrayMeshes build once across respawns,
# releasing cleanly with 0 ObjectDB / RID leaks when the scene exits.
static var _pbr_cache: Dictionary = {}

const _BODY_BONE_SPECS := [
	["pelvis", 0], ["torso", 1],
	["shoulder_r", 3], ["elbow_r", 4], ["hand_r", 5],
	["shoulder_l", 7], ["elbow_l", 8], ["hand_l", 9],
	["hip_l", 11], ["knee_l", 12], ["foot_l", 13],
	["hip_r", 14], ["knee_r", 15], ["foot_r", 16],
]


# ==============================================================================
# 6 Core 3D VFX Meshes (100% CW Outward, 0 Degenerate Tris, 0 Bad Normals)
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
	return U.build_mesh(verts, norms, uvs, indices)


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
		var tip := pow(su, 0.52)
		var r_outer := lerpf(0.90, 1.0, pow(su, 0.34))
		var r_inner := maxf(0.16, r_outer - 0.74 * tip)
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
			if i > 0:
				indices.append(a); indices.append(d); indices.append(c)
			if i < segs - 1:
				indices.append(a); indices.append(c); indices.append(b)

	return U.build_mesh(verts, norms, uvs, indices)


static func shell_mesh() -> ArrayMesh:
	# High-resolution smooth UV sphere: 36x24 desktop, 20x14 Web, radius 1.0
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

	return U.build_mesh(verts, norms, uvs, indices)


static func solid_mesh() -> ArrayMesh:
	# Razor-sharp asymmetric 5-shard faceted crystal / basalt obelisk spire cluster (196 tris)
	var b := U.make_bucket()
	_append_crystal_spire_4(
		b, Vector3(0.0, 0.0, 0.0), Vector3(0.025, 1.0, -0.020).normalized(),
		8, 1.08, -0.14, [0.00, 0.34, 0.66, 0.85], [0.245, 0.215, 0.165, 0.088],
		0.15, 0.16, 0.12
	)
	_append_crystal_spire(
		b, Vector3(0.125, -0.02, 0.100), Vector3(0.42, 0.87, 0.26).normalized(),
		6, 0.76, -0.10, 0.142, 0.115, 0.058, 0.01, 0.44, 0.62, 0.13, 0.12, 0.35
	)
	_append_crystal_spire(
		b, Vector3(-0.118, -0.02, -0.092), Vector3(-0.46, 0.82, -0.34).normalized(),
		6, 0.62, -0.09, 0.126, 0.100, 0.050, 0.01, 0.36, 0.50, 0.13, 0.14, 1.15
	)
	_append_crystal_spire(
		b, Vector3(0.098, -0.03, -0.115), Vector3(0.54, 0.72, -0.44).normalized(),
		5, 0.50, -0.08, 0.098, 0.076, 0.036, 0.01, 0.28, 0.40, 0.12, 0.10, 0.62
	)
	_append_crystal_spire(
		b, Vector3(-0.108, -0.03, 0.108), Vector3(-0.45, 0.66, 0.60).normalized(),
		5, 0.41, -0.07, 0.092, 0.070, 0.033, 0.01, 0.23, 0.33, 0.12, 0.11, 1.85
	)
	return U.build_mesh(b["v"], b["n"], b["uv"], b["idx"], true)


static func toadstool_mesh() -> ArrayMesh:
	# Museum-grade sculpted 3D bioluminescent toadstool (Amanita / Siofra Ancestral Fungal form):
	#   UV.y zone encoding (no mesh vertex colors, so MultiMesh instance COLOR stays 100% pure):
	#     [0.00 .. 0.10] Flared mycelial root buttresses & swollen volva base (extends to y=-0.06)
	#     [0.10 .. 0.36] Gently S-curved organic fibrous stalk (stipe)
	#     [0.36 .. 0.46] Ruffled pleated veil skirt (annulus collar)
	#     [0.46 .. 0.68] Deeply fluted radial bioluminescent underside gills (lamellae)
	#     [0.68 .. 0.95] Thick rolled undulating cap lip & domed velvety pileus crown
	#     [0.96 .. 1.00] Sculpted 3D raised velar spots/scales nestled on the upper cap dome
	# 100% CW outward normals, zero degenerate tris, desktop & Web LOD.
	var is_web := OS.has_feature("web")
	var cache_key := "toadstool_mesh_web" if is_web else "toadstool_mesh_desktop"
	var wr = _pbr_cache.get(cache_key, null)
	if wr is WeakRef:
		var cached = wr.get_ref()
		if cached is ArrayMesh:
			return cached

	var sides := 20 if is_web else 36
	var b := U.make_bucket()

	# Organic subtle S-curve spine offset for a living, sculpted silhouette
	var spine := func(h: float) -> Vector3:
		var t := clampf(h, 0.0, 1.05)
		return Vector3(
			sin(t * 2.55) * 0.042 + t * 0.018,
			0.0,
			cos(t * 2.10 + 0.5) * 0.024 - 0.020
		)

	# 1. Continuous watertight main body loft: roots -> volva -> stalk -> fluted gills -> rolled lip -> dome
	# Proportions crafted so the curved ivory stalk, pleated veil skirt, and 36 fluted glowing gills
	# remain clearly visible beneath the overhanging velvet cap from 3/4 arena camera angles.
	# Each profile entry: [height_y, base_radius, uv_v, root_amp, flute_amp, gill_amp, cap_lobe_amp]
	var profile: Array = [
		[-0.060, 0.230, 0.00, 0.24, 0.00, 0.00, 0.00],  # Embedded mycelial root flare
		[ 0.015, 0.185, 0.05, 0.18, 0.02, 0.00, 0.00],  # Root buttress collar
		[ 0.090, 0.158, 0.10, 0.08, 0.03, 0.00, 0.00],  # Swollen lower volva bulb
		[ 0.200, 0.122, 0.16, 0.02, 0.04, 0.00, 0.00],  # Lower stalk waist
		[ 0.340, 0.104, 0.23, 0.00, 0.04, 0.00, 0.00],  # Mid stalk
		[ 0.480, 0.096, 0.30, 0.00, 0.035, 0.00, 0.00], # Upper stalk below annulus
		[ 0.610, 0.104, 0.36, 0.00, 0.025, 0.00, 0.00], # Stalk neck approaching gills
		[ 0.695, 0.120, 0.46, 0.00, 0.00, 0.012, 0.00], # Inner gill attachment collar
		[ 0.715, 0.215, 0.51, 0.00, 0.00, 0.030, 0.01], # Vaulted inner gill chamber
		[ 0.695, 0.345, 0.57, 0.00, 0.00, 0.038, 0.02], # Mid fluted gill lamellae
		[ 0.652, 0.475, 0.63, 0.00, 0.00, 0.032, 0.032],# Outer flared gills
		[ 0.616, 0.558, 0.68, 0.00, 0.00, 0.010, 0.042],# Underside cap margin curl
		[ 0.642, 0.588, 0.72, 0.00, 0.00, 0.00, 0.046], # Rolled overhanging cap rim
		[ 0.702, 0.568, 0.76, 0.00, 0.00, 0.00, 0.038], # Lower cap shoulder
		[ 0.782, 0.495, 0.81, 0.00, 0.00, 0.00, 0.026], # Mid cap dome slope
		[ 0.868, 0.388, 0.86, 0.00, 0.00, 0.00, 0.015], # Upper dome curve
		[ 0.942, 0.255, 0.90, 0.00, 0.00, 0.00, 0.008], # Crown shoulder
		[ 0.992, 0.125, 0.93, 0.00, 0.00, 0.00, 0.004], # Umbo crown ring
		[ 1.018, 0.042, 0.95, 0.00, 0.00, 0.00, 0.001], # Apex ring
	]
	if is_web:
		profile = [
			[-0.060, 0.230, 0.00, 0.22, 0.00, 0.00, 0.00],
			[ 0.065, 0.165, 0.08, 0.12, 0.02, 0.00, 0.00],
			[ 0.250, 0.114, 0.18, 0.00, 0.035, 0.00, 0.00],
			[ 0.460, 0.098, 0.29, 0.00, 0.030, 0.00, 0.00],
			[ 0.615, 0.106, 0.36, 0.00, 0.020, 0.00, 0.00],
			[ 0.700, 0.135, 0.47, 0.00, 0.00, 0.015, 0.00],
			[ 0.702, 0.310, 0.56, 0.00, 0.00, 0.034, 0.02],
			[ 0.630, 0.525, 0.65, 0.00, 0.00, 0.020, 0.038],
			[ 0.646, 0.586, 0.72, 0.00, 0.00, 0.00, 0.044],
			[ 0.742, 0.532, 0.79, 0.00, 0.00, 0.00, 0.030],
			[ 0.865, 0.390, 0.86, 0.00, 0.00, 0.00, 0.015],
			[ 0.958, 0.210, 0.91, 0.00, 0.00, 0.00, 0.006],
			[ 1.015, 0.048, 0.95, 0.00, 0.00, 0.00, 0.001],
		]

	var body_rings: Array = []
	var body_uvs: Array[float] = []
	var gill_freq := float(sides) * 0.5
	for row in profile:
		var hy: float = row[0]
		var br: float = row[1]
		var uv_v: float = row[2]
		var root_a: float = row[3]
		var flute_a: float = row[4]
		var gill_a: float = row[5]
		var lobe_a: float = row[6]
		var center: Vector3 = spine.call(hy)
		var ring := PackedVector3Array()
		ring.resize(sides)
		for i in sides:
			var ang := float(i) / float(sides) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var r_mod := 1.0
			var y_mod := 0.0
			if root_a > 0.0:
				r_mod += root_a * (0.5 + 0.5 * cos(ang * 7.0 + 0.4))
				r_mod += root_a * 0.35 * sin(ang * 3.0 - 0.8)
			if flute_a > 0.0:
				r_mod += flute_a * cos(ang * 12.0 + hy * 6.0)
			if lobe_a > 0.0:
				var lob := 0.65 * sin(ang * 5.0 + 0.35) + 0.35 * cos(ang * 3.0 - 0.9)
				r_mod += lobe_a * lob
				y_mod += lobe_a * 0.45 * sin(ang * 5.0 + 0.55)
			if gill_a > 0.0:
				var lam := sin(ang * gill_freq)
				y_mod -= gill_a * (0.55 + 0.45 * lam)
				r_mod += gill_a * 0.16 * lam
			var rr := maxf(0.012, br * r_mod)
			ring[i] = Vector3(center.x + ca * rr, hy + y_mod, center.z + sa * rr)
		body_rings.append(ring)
		body_uvs.append(uv_v)

	var bot_center: Vector3 = spine.call(-0.06) + Vector3(0.0, -0.065, 0.0)
	var top_center: Vector3 = spine.call(1.03) + Vector3(0.0, 1.030, 0.0)
	U.append_loft(b, body_rings, body_uvs, true, true, true, bot_center, top_center)

	# 2. Delicate pleated veil skirt (annulus collar) around mid-upper stalk (UV.y 0.37..0.45)
	# Positioned slightly lower so the 36 fluted bioluminescent underside gills shine cleanly beneath the cap!
	var ann_profile: Array = [
		[0.490, 0.104, 0.37, 0.00],
		[0.460, 0.158, 0.40, 0.055],
		[0.410, 0.206, 0.43, 0.115],
		[0.376, 0.218, 0.45, 0.135],
	]
	if is_web:
		ann_profile = [
			[0.490, 0.104, 0.37, 0.00],
			[0.438, 0.178, 0.41, 0.085],
			[0.378, 0.214, 0.45, 0.125],
		]
	var ann_rings: Array = []
	var ann_uvs: Array[float] = []
	for arow in ann_profile:
		var hy: float = arow[0]
		var br: float = arow[1]
		var uv_v: float = arow[2]
		var pleat: float = arow[3]
		var center: Vector3 = spine.call(hy)
		var ring := PackedVector3Array()
		ring.resize(sides)
		for i in sides:
			var ang := float(i) / float(sides) * TAU
			var wave := sin(ang * 10.0 + 0.3) * 0.65 + cos(ang * 6.0 - 0.7) * 0.35
			var rr := br * (1.0 + pleat * wave)
			var yy := hy + pleat * 0.16 * wave
			ring[i] = Vector3(center.x + cos(ang) * rr, yy, center.z + sin(ang) * rr)
		ann_rings.append(ring)
		ann_uvs.append(uv_v)
	# Order rings from bottom hem up to stalk attachment so outward normals face outward/upward
	ann_rings.reverse()
	ann_uvs.reverse()
	U.append_loft(b, ann_rings, ann_uvs, true, false, false)

	# 3. Sculpted 3D raised Amanita velar spots/scales sampled DIRECTLY on the actual cap dome profile
	#    (exact surface point + exact analytical tangent/normal -> 100% flush, zero floating!).
	var cap_start := 0
	for pi in profile.size():
		if float(profile[pi][2]) >= 0.72:
			cap_start = pi
			break
	var cap_count := profile.size() - cap_start

	var sample_cap_pt := func(saz: float, u_frac: float) -> Vector3:
		var fidx := clampf(u_frac, 0.0, 1.0) * float(cap_count - 1)
		var i0 := cap_start + clampi(int(floorf(fidx)), 0, cap_count - 2)
		var i1 := i0 + 1
		var frac: float = fidx - floorf(fidx)
		var r0: Array = profile[i0]
		var r1: Array = profile[i1]
		var hy := lerpf(float(r0[0]), float(r1[0]), frac)
		var br := lerpf(float(r0[1]), float(r1[1]), frac)
		var lobe_a := lerpf(float(r0[6]), float(r1[6]), frac)
		var lob := 0.65 * sin(saz * 5.0 + 0.35) + 0.35 * cos(saz * 3.0 - 0.9)
		var rr := br * (1.0 + lobe_a * lob)
		var yy := hy + lobe_a * 0.45 * sin(saz * 5.0 + 0.55)
		var c: Vector3 = spine.call(hy)
		return Vector3(c.x + cos(saz) * rr, yy, c.z + sin(saz) * rr)

	# Each spot: [azimuth_rad, cap_frac (0.18=lower dome .. 0.80=near crown), radius, height]
	var spots: Array = [
		[0.40, 0.74, 0.056, 0.017],
		[2.35, 0.68, 0.054, 0.016],
		[4.45, 0.72, 0.052, 0.016],
		[1.15, 0.46, 0.050, 0.015],
		[2.95, 0.42, 0.048, 0.015],
		[4.95, 0.48, 0.052, 0.015],
		[5.85, 0.30, 0.044, 0.013],
		[0.72, 0.24, 0.042, 0.013],
		[3.78, 0.28, 0.046, 0.014],
		[1.82, 0.22, 0.040, 0.012],
	]
	if is_web:
		spots = spots.slice(0, 6)
	var spot_sides := 6 if is_web else 8
	for sp in spots:
		var saz: float = sp[0]
		var cf: float = sp[1]
		var sr: float = sp[2]
		var sh: float = sp[3]
		var spos: Vector3 = sample_cap_pt.call(saz, cf)
		var p_du: Vector3 = sample_cap_pt.call(saz + 0.04, cf) - sample_cap_pt.call(saz - 0.04, cf)
		var p_dv: Vector3 = sample_cap_pt.call(saz, minf(0.98, cf + 0.04)) - sample_cap_pt.call(saz, maxf(0.02, cf - 0.04))
		var snrm := p_dv.cross(p_du).normalized()
		if snrm.y < 0.0:
			snrm = -snrm
		var sframe := U.ortho_frame_from_up(snrm)
		var sax_x: Vector3 = sframe[0]
		var sax_y: Vector3 = sframe[1]
		var sax_z: Vector3 = sframe[2]
		var sr0 := PackedVector3Array()
		var sr1 := PackedVector3Array()
		sr0.resize(spot_sides)
		sr1.resize(spot_sides)
		for k in spot_sides:
			var a := float(k) / float(spot_sides) * TAU
			var irreg := 1.0 + 0.12 * sin(a * 3.0 + saz * 2.0)
			var d := sax_x * cos(a) + sax_z * sin(a)
			# Embed base ring -0.022 inside the cap so spots sit 100% flush with zero floating gap
			sr0[k] = spos - sax_y * 0.022 + d * (sr * irreg)
			sr1[k] = spos + sax_y * (sh * 0.72) + d * (sr * 0.62 * irreg)
		U.append_loft(
			b, [sr0, sr1], [0.968, 0.988], true, false, true,
			null, spos + sax_y * sh
		)

	var mesh := U.build_mesh(b["v"], b["n"], b["uv"], b["idx"], false)
	_pbr_cache[cache_key] = weakref(mesh)
	return mesh


static func ice_spire_mesh() -> ArrayMesh:
	# Museum-grade sculpted 3D Hoarfrost Glacier Spire Cluster (Elden Ring Zamor / Crystalline Ice Blade):
	#   UV.y zone encoding (no mesh vertex colors, so MultiMesh instance COLOR stays 100% pure):
	#     [0.00 .. 0.14] Fractured basal hoarfrost rime-ice collar & heaved stone-ice wedges (embedded to y=-0.075)
	#     [0.14 .. 0.98] Faceted asymmetric glacial greatsword-blade + 4 flanking jagged crystal sub-spires
	# 100% CW outward flat-cleaved crystal normals, zero degenerate tris, Desktop & Web LOD.
	var is_web := OS.has_feature("web")
	var cache_key := "ice_spire_mesh_web" if is_web else "ice_spire_mesh_desktop"
	var wr = _pbr_cache.get(cache_key, null)
	if wr is WeakRef:
		var cached = wr.get_ref()
		if cached is ArrayMesh:
			return cached

	var b := U.make_bucket()

	# 1. Hero Central Chiseled Glacial Greatsword-Blade (swept diamond-blade section with stepped cleavage ledges)
	var hero_prof: Array = [
		[-0.075, 0.255, 0.145, 0.000, 0.15, 0.00],  # Embedded root base
		[ 0.040, 0.275, 0.155, 0.015, 0.20, 0.02],  # Flared basal haunch
		[ 0.220, 0.245, 0.135, 0.048, 0.34, 0.05],  # Lower blade shaft
		[ 0.380, 0.268, 0.142, 0.088, 0.46, 0.08],  # First serrated cleavage barb flare
		[ 0.445, 0.192, 0.112, 0.105, 0.52, 0.10],  # Cleavage notch step-in
		[ 0.640, 0.208, 0.114, 0.158, 0.67, 0.14],  # Second jagged glacial shoulder
		[ 0.705, 0.138, 0.082, 0.178, 0.74, 0.17],  # Upper cleavage step-in
		[ 0.920, 0.076, 0.048, 0.242, 0.89, 0.21],  # Tapered dagger neck
	]
	if is_web:
		hero_prof = [
			[-0.075, 0.255, 0.145, 0.000, 0.15, 0.00],
			[ 0.180, 0.248, 0.138, 0.040, 0.31, 0.04],
			[ 0.395, 0.262, 0.140, 0.092, 0.48, 0.08],
			[ 0.460, 0.186, 0.108, 0.110, 0.54, 0.10],
			[ 0.680, 0.165, 0.094, 0.170, 0.72, 0.15],
			[ 0.915, 0.078, 0.048, 0.240, 0.89, 0.20],
		]
	_append_glacial_blade(
		b, Vector3(0.0, 0.0, 0.0), Vector3(0.14, 0.99, -0.02).normalized(),
		Vector3(1.0, 0.0, 0.0), hero_prof, 1.12, 0.295, -0.085, 0.16
	)

	# 2. Rear Swept Talon Blade (leaning boldly forward behind the hero blade, twin serrated silhouette)
	var rear_prof: Array = [
		[-0.065, 0.178, 0.102, 0.000, 0.16, 0.10],
		[ 0.150, 0.168, 0.096, 0.032, 0.34, 0.14],
		[ 0.360, 0.176, 0.094, 0.082, 0.54, 0.18],
		[ 0.420, 0.118, 0.068, 0.098, 0.61, 0.21],
		[ 0.620, 0.062, 0.038, 0.152, 0.84, 0.26],
	]
	_append_glacial_blade(
		b, Vector3(0.145, -0.015, 0.095), Vector3(0.46, 0.86, 0.22).normalized(),
		Vector3(0.92, 0.0, 0.39), rear_prof, 0.78, 0.195, -0.075, 0.12
	)

	# 3. Lateral Crystal Buttress Blade (+Z/-X flank for dramatic 3D silhouette from all camera angles)
	var lat1_prof: Array = [
		[-0.060, 0.152, 0.092, 0.000, 0.16, -0.15],
		[ 0.160, 0.142, 0.084, 0.025, 0.38, -0.10],
		[ 0.360, 0.106, 0.064, 0.060, 0.65, -0.04],
		[ 0.510, 0.052, 0.034, 0.092, 0.86,  0.02],
	]
	_append_glacial_blade(
		b, Vector3(-0.105, -0.018, -0.125), Vector3(-0.34, 0.84, -0.42).normalized(),
		Vector3(0.68, 0.0, -0.73), lat1_prof, 0.63, 0.115, -0.070, 0.14
	)

	# 4. Opposing Lateral Buttress Fang (-X/+Z flank)
	var lat2_prof: Array = [
		[-0.055, 0.132, 0.082, 0.000, 0.16, 0.24],
		[ 0.150, 0.120, 0.074, 0.020, 0.42, 0.28],
		[ 0.340, 0.064, 0.042, 0.052, 0.76, 0.34],
	]
	_append_glacial_blade(
		b, Vector3(-0.085, -0.020, 0.138), Vector3(-0.26, 0.78, 0.57).normalized(),
		Vector3(0.54, 0.0, 0.84), lat2_prof, 0.49, 0.072, -0.065, 0.12
	)

	# 5. Low Aggressive Front Guard Fang jutting forward at the base
	var guard_prof: Array = [
		[-0.050, 0.125, 0.076, 0.000, 0.15, 0.05],
		[ 0.130, 0.112, 0.068, 0.028, 0.42, 0.08],
		[ 0.295, 0.055, 0.036, 0.062, 0.78, 0.12],
	]
	_append_glacial_blade(
		b, Vector3(-0.155, -0.020, -0.015), Vector3(-0.56, 0.82, -0.08).normalized(),
		Vector3(0.98, 0.0, -0.18), guard_prof, 0.43, 0.085, -0.060, 0.10
	)

	# 6. Fractured Basal Hoarfrost Rime-Ice Collar Wedges (UV.y 0.00..0.135) bursting out of the stone floor
	var n_wedges := 4 if is_web else 6
	for wi in n_wedges:
		var ang := float(wi) / float(n_wedges) * TAU + 0.32
		var ca := cos(ang)
		var sa := sin(ang)
		var w_orig := Vector3(ca * 0.21, -0.040, sa * 0.21)
		var w_up := Vector3(ca * 0.64, 0.77, sa * 0.64).normalized()
		var w_chord := Vector3(-sa, 0.0, ca)
		var w_h := 0.21 + 0.07 * sin(float(wi) * 2.4 + 0.5)
		var w_prof: Array = [
			[-0.040, 0.135, 0.078, 0.000, 0.00, ang * 0.3],
			[ w_h * 0.45, 0.105, 0.058, 0.018, 0.065, ang * 0.3 + 0.05],
			[ w_h * 0.80, 0.054, 0.032, 0.032, 0.115, ang * 0.3 + 0.10],
		]
		_append_glacial_blade(
			b, w_orig, w_up, w_chord, w_prof, w_h, 0.044, -0.045, 0.08, 0.135
		)

	var mesh := U.build_mesh(b["v"], b["n"], b["uv"], b["idx"], true)
	_pbr_cache[cache_key] = weakref(mesh)
	return mesh


static func _append_glacial_blade(
	b: Dictionary,
	origin: Vector3,
	axis_up: Vector3,
	chord_hint: Vector3,
	profile: Array,
	tip_h: float,
	tip_sweep: float,
	root_h: float,
	edge_sharp: float = 0.14,
	tip_uv: float = 0.98
) -> void:
	# Builds a crisp 6-sided asymmetric diamond-blade glacial spire with stepped cleavage ledges
	# and swept organic crest curve. Each profile entry: [h, rx_chord, rz_thick, sweep_x, uv_v, twist_rad].
	var up := axis_up.normalized()
	var ax_x := chord_hint - up * chord_hint.dot(up)
	if ax_x.length_squared() < 1e-6:
		var ref := Vector3(0.0, 0.0, 1.0) if absf(up.z) < 0.9 else Vector3(1.0, 0.0, 0.0)
		ax_x = up.cross(ref)
	ax_x = ax_x.normalized()
	var ax_z := ax_x.cross(up).normalized()

	# 6-sided diamond-dagger cross-section: razor leading/trailing edges (+ax_x/-ax_x) + beveled diamond cheeks
	var base_pts: Array[Vector2] = [
		Vector2( 1.0 + edge_sharp,  0.00),
		Vector2( 0.36,              0.92),
		Vector2(-0.42,              0.86),
		Vector2(-1.0 - edge_sharp * 0.65, 0.00),
		Vector2(-0.42,             -0.86),
		Vector2( 0.36,             -0.92),
	]

	var rings: Array = []
	var uv_vs: Array[float] = []
	for row in profile:
		var h_loc: float = float(row[0])
		var rx: float = float(row[1])
		var rz: float = float(row[2])
		var sw: float = float(row[3])
		var uv_v: float = float(row[4])
		var tw: float = float(row[5])
		var ct := cos(tw)
		var st := sin(tw)
		var center := origin + up * h_loc + ax_x * sw
		var ring := PackedVector3Array()
		ring.resize(6)
		for i in 6:
			var bp := base_pts[i]
			var lx := bp.x * rx
			var lz := bp.y * rz
			var rx_t := lx * ct - lz * st
			var rz_t := lx * st + lz * ct
			ring[i] = center + ax_x * rx_t + ax_z * rz_t
		rings.append(ring)
		uv_vs.append(uv_v)

	var root_pt := origin + up * root_h
	var tip_pt := origin + up * tip_h + ax_x * tip_sweep
	U.append_loft(b, rings, uv_vs, false, true, true, root_pt, tip_pt)
	# Ensure apex cap vertices carry accurate tip_uv for razor tip highlight zone
	if tip_uv < 0.96 and b.has("uv"):
		var uvs: PackedVector2Array = b["uv"]
		var sz := uvs.size()
		for k in range(maxi(0, sz - 18), sz):
			if uvs[k].y > tip_uv:
				uvs[k] = Vector2(uvs[k].x, tip_uv)
		b["uv"] = uvs


static func beam_mesh() -> ArrayMesh:
	# Open tapered cylinder from y=0.0 to y=1.0: 28x14 desktop, 16x8 Web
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

	return U.build_mesh(verts, norms, uvs, indices)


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
	return U.build_mesh(verts, norms, uvs, indices)


# ==============================================================================
# 100x Articulated Tarnished & Crucible Knight Orchestrator
# ==============================================================================

static func knight_dummy_mesh() -> ArrayMesh:
	# Single combined sculpted Tarnished Gothic Knight silhouette ArrayMesh
	# (height ~1.90m, grounded cleanly at y=0.0, facing +X, 100% CW outward, 0 degen tris).
	return _build_static_knight_mesh(false, U.LOD_GHOST)


static func build_ghost_silhouette_mesh(is_enemy: bool = false) -> ArrayMesh:
	var cache_key := "ghost_mesh_enemy" if is_enemy else "ghost_mesh_caster"
	var wr = _pbr_cache.get(cache_key, null)
	if wr is WeakRef:
		var cached = wr.get_ref()
		if cached is ArrayMesh:
			return cached

	var mesh := _build_static_knight_mesh(is_enemy, U.LOD_GHOST)
	_pbr_cache[cache_key] = weakref(mesh)
	return mesh


static func _build_static_knight_mesh(is_enemy: bool, lod: int) -> ArrayMesh:
	var pose := U.knight_pose(is_enemy)
	var b_all := U.make_bucket()
	var buckets := U.make_buckets()

	for spec in _BODY_BONE_SPECS:
		KBody.append_bone_geo(str(spec[0]), buckets, is_enemy, lod)
	KHead.append_head_geo(buckets, is_enemy, lod)
	KCloth.append_surcoat_geo(buckets, "pelvis", is_enemy, lod)
	KCloth.append_surcoat_geo(buckets, "torso", is_enemy, lod)
	KWeapons.append_weapon_trim_geo(buckets, is_enemy, lod)

	for mk in ["iron", "trim", "mail", "leather", "cloth"]:
		U.append_bucket(b_all, buckets[mk])

	var b_blade := U.make_bucket()
	KWeapons.append_weapon_blade_geo(b_blade, is_enemy, lod)
	U.append_bucket(b_all, b_blade)

	var b_grip := U.make_bucket()
	KWeapons.append_weapon_grip_geo(b_grip, is_enemy, lod)
	U.append_bucket(b_all, b_grip)

	var b_cloak := U.make_bucket()
	KCloth.append_cloak_geo(b_cloak, is_enemy, lod)
	U.append_bucket(b_all, b_cloak, pose["cloak_origin"])

	return U.build_mesh(b_all["v"], b_all["n"], b_all["uv"], b_all["idx"], false)


static func _web_tag_map() -> Dictionary:
	return {
		"iron": KM.MAT_TAG_IRON,
		"trim": KM.MAT_TAG_TRIM,
		"mail": KM.MAT_TAG_MAIL,
		"visor": KM.MAT_TAG_VISOR,
		"leather": KM.MAT_TAG_LEATHER,
		"cloth": KM.MAT_TAG_CLOTH,
	}


static func _get_or_build_knight_meshes(enemy_mode: bool, is_web: bool) -> Dictionary:
	var prefix := ("w_" if is_web else "d_") + ("e_" if enemy_mode else "c_")
	var req_keys: Array = (
		["body_web", "cloak", "weapon_web", "shield_web"]
		if is_web else
		[
			"body_iron", "body_trim", "body_mail", "body_leather", "body_cloth",
			"visor", "cloak", "weapon_blade", "weapon_grip",
			"shield_iron", "shield_trim", "shield_leather",
		]
	)
	var cached_out: Dictionary = {}
	var all_alive := true
	for k in req_keys:
		var wr = _pbr_cache.get(prefix + k, null)
		if wr is WeakRef:
			var obj = wr.get_ref()
			if obj is ArrayMesh:
				cached_out[k] = obj
				continue
		all_alive = false
		break
	if all_alive:
		return cached_out

	var lod := U.LOD_WEB if is_web else U.LOD_HIGH
	var pose := U.knight_pose(enemy_mode)
	var hand_r: Vector3 = pose["hand_r"]
	var neck_origin: Vector3 = pose["neck_origin"]

	# Assemble per-bone GeoBuckets across all 17 bones (canonical world rest-pose)
	var entries_by_mat := {
		"iron": [] as Array,
		"trim": [] as Array,
		"mail": [] as Array,
		"leather": [] as Array,
		"cloth": [] as Array,
	}
	var all_web_entries: Array = []

	# 1. Body & Limb bones (14 bones) + Pelvis/Torso Surcoat
	for spec in _BODY_BONE_SPECS:
		var bname: String = spec[0]
		var bi: int = spec[1]
		var bks := U.make_buckets()
		KBody.append_bone_geo(bname, bks, enemy_mode, lod)
		if bname == "pelvis" or bname == "torso":
			KCloth.append_surcoat_geo(bks, bname, enemy_mode, lod)
		for mk in ["iron", "trim", "mail", "leather", "cloth"]:
			if not (bks[mk]["v"] as PackedVector3Array).is_empty():
				var ent := [bks[mk], bi, mk]
				entries_by_mat[mk].append(ent)
				if is_web:
					all_web_entries.append(ent)

	# 2. Head bone (bone 2)
	var head_bks := U.make_buckets()
	KHead.append_head_geo(head_bks, enemy_mode, lod)
	for mk in ["iron", "trim", "mail", "leather", "cloth"]:
		if not (head_bks[mk]["v"] as PackedVector3Array).is_empty():
			var ent := [head_bks[mk], 2, mk]
			entries_by_mat[mk].append(ent)
			if is_web:
				all_web_entries.append(ent)

	var b_visor := U.make_bucket()
	KHead.append_visor_geo(b_visor, enemy_mode, lod)
	if is_web and not (b_visor["v"] as PackedVector3Array).is_empty():
		all_web_entries.append([b_visor, 2, "visor"])

	# 3. Weapon trim/fittings bound to weapon bone (bone 6)
	var wp_trim_bks := U.make_buckets()
	KWeapons.append_weapon_trim_geo(wp_trim_bks, enemy_mode, lod)
	for mk in ["iron", "trim", "mail", "leather", "cloth"]:
		if not (wp_trim_bks[mk]["v"] as PackedVector3Array).is_empty():
			var ent := [wp_trim_bks[mk], 6, mk]
			entries_by_mat[mk].append(ent)
			if is_web:
				all_web_entries.append(ent)

	# 4. Weapon Blade & Grip (WeaponPivot local space: offset -hand_r)
	var b_blade := U.make_bucket()
	KWeapons.append_weapon_blade_geo(b_blade, enemy_mode, lod)
	var b_grip := U.make_bucket()
	KWeapons.append_weapon_grip_geo(b_grip, enemy_mode, lod)

	# 5. Multi-layered Cloak, Mantle & Cowl (already CloakPivot local space)
	var b_cloak := U.make_bucket()
	KCloth.append_cloak_geo(b_cloak, enemy_mode, lod)

	# 6. Ornate Heater / Crucible Shield (already HeaterShield local space)
	var sh_bks := U.make_buckets()
	KWeapons.append_shield_geo(sh_bks, enemy_mode, lod)

	var out: Dictionary = {}
	out["cloak"] = U.build_bucket_mesh(b_cloak, Vector3.ZERO, true, true)

	if is_web:
		var tags := _web_tag_map()
		out["body_web"] = U.merge_buckets_to_skinned_arrays(all_web_entries, tags, true)
		out["weapon_web"] = U.merge_buckets_to_mesh(
			[[b_blade, "blade"], [b_grip, "grip"]], {}, -hand_r, true, true
		)
		out["shield_web"] = U.merge_buckets_to_mesh(
			[[sh_bks["iron"], "iron"], [sh_bks["trim"], "trim"], [sh_bks["leather"], "leather"]],
			tags, Vector3.ZERO, true, false
		)
	else:
		out["body_iron"] = U.merge_buckets_to_skinned_arrays(entries_by_mat["iron"], {}, true)
		out["body_trim"] = U.merge_buckets_to_skinned_arrays(entries_by_mat["trim"], {}, true)
		out["body_mail"] = U.merge_buckets_to_skinned_arrays(entries_by_mat["mail"], {}, true)
		out["body_leather"] = U.merge_buckets_to_skinned_arrays(entries_by_mat["leather"], {}, true)
		out["body_cloth"] = U.merge_buckets_to_skinned_arrays(entries_by_mat["cloth"], {}, true)
		out["visor"] = U.build_bucket_mesh(b_visor, -neck_origin, false, true)
		out["weapon_blade"] = U.build_bucket_mesh(b_blade, -hand_r, true, true)
		out["weapon_grip"] = U.build_bucket_mesh(b_grip, -hand_r, true, true)
		out["shield_iron"] = U.build_bucket_mesh(sh_bks["iron"], Vector3.ZERO, true, true, U.PHYS_UV_FREQ_PLATE)
		out["shield_trim"] = U.build_bucket_mesh(sh_bks["trim"], Vector3.ZERO, true, true, U.PHYS_UV_FREQ_PLATE)
		out["shield_leather"] = U.build_bucket_mesh(sh_bks["leather"], Vector3.ZERO, true, true)

	for k in out:
		_pbr_cache[prefix + k] = weakref(out[k])
	return out


static func build_tarnished_dummy(parent: Node3D = null, is_enemy: bool = false) -> Node3D:
	# Museum-grade 17-joint full-body articulated Tarnished Knight (caster) or
	# Horned Crucible Sovereign Adversary (enemy). Preserves 1-child invariant on
	# `parent`, exact resting silhouette & declip anchors, offhand shield, blade
	# markers, unique per-knight PBR materials, and complete 29-key `rig` metadata.
	var enemy_mode := is_enemy or (parent != null and parent.name.to_lower().find("enemy") >= 0)
	var pose := U.knight_pose(enemy_mode)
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
	var neck_origin_world: Vector3 = pose["neck_origin"]
	var cloak_origin_world: Vector3 = pose["cloak_origin"]

	var sf := U.sword_frame(enemy_mode)
	var blade_start: Vector3 = sf["blade_start"]
	var blade_tip: Vector3 = sf["blade_tip"]

	var is_web := OS.has_feature("web")
	var mats := KM.create_knight_materials(enemy_mode, is_web)
	var iron_mat: Material = mats["iron_mat"]
	var trim_mat = mats.get("trim_mat", null)
	var chainmail_mat = mats.get("chainmail_mat", null)
	var leather_mat = mats.get("leather_mat", null)
	var surcoat_mat = mats.get("surcoat_mat", null)
	var weapon_mat: Material = mats["weapon_mat"]
	var grip_mat = mats.get("grip_mat", null)
	var visor_mat: Material = mats["visor_mat"]
	var cloak_mat: Material = mats["cloak_mat"]
	var shield_iron_mat = mats.get("shield_iron_mat", iron_mat)
	var shield_trim_mat = mats.get("shield_trim_mat", trim_mat)
	var shield_leather_mat = mats.get("shield_leather_mat", leather_mat)
	var shield_web_mat = mats.get("shield_web_mat", iron_mat)
	var armor_mats: Array = mats["armor_mats"]

	var meshes := _get_or_build_knight_meshes(enemy_mode, is_web)

	var root := Node3D.new()
	root.name = "AdversaryKnight" if enemy_mode else "TarnishedKnight"

	# --- 1..8: Full 17-Joint Node3D Pivot Hierarchy ---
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
		var visor_mi := _make_mesh_node("VisorGlow", meshes["visor"], visor_mat)
		visor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head_pivot.add_child(visor_mi)

	var cloak_pivot := Node3D.new()
	cloak_pivot.name = "CloakPivot"
	cloak_pivot.position = cloak_origin_world - torso_origin
	torso_pivot.add_child(cloak_pivot)
	cloak_pivot.add_child(_make_mesh_node("CloakMesh", meshes["cloak"], cloak_mat))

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
		weapon_pivot.add_child(_make_mesh_node("WeaponBlade", meshes["weapon_web"], weapon_mat))
	else:
		weapon_pivot.add_child(_make_mesh_node("WeaponBlade", meshes["weapon_blade"], weapon_mat))
		weapon_pivot.add_child(_make_mesh_node("WeaponGrip", meshes["weapon_grip"], grip_mat))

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
	heater_shield.transform = KWeapons.shield_node_transform(enemy_mode)
	if is_web:
		heater_shield.add_child(_make_mesh_node("ShieldPlate", meshes["shield_web"], shield_web_mat))
	else:
		heater_shield.add_child(_make_mesh_node("ShieldPlate", meshes["shield_iron"], shield_iron_mat))
		heater_shield.add_child(_make_mesh_node("ShieldTrim", meshes["shield_trim"], shield_trim_mat))
		var sh_leath_m: ArrayMesh = meshes["shield_leather"]
		if sh_leath_m.get_surface_count() > 0:
			heater_shield.add_child(_make_mesh_node("ShieldLeather", sh_leath_m, shield_leather_mat))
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

	# --- 17-Bone Skeleton3D Batching (5 draws Desktop, 1 draw Web) ---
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

	if is_web:
		skel.add_child(_make_skinned_mesh_node("KnightArmorIron", meshes["body_web"], iron_mat, skin, true))
	else:
		skel.add_child(_make_skinned_mesh_node("KnightArmorIron", meshes["body_iron"], iron_mat, skin, true))
		skel.add_child(_make_skinned_mesh_node("KnightArmorTrim", meshes["body_trim"], trim_mat, skin, true))
		skel.add_child(_make_skinned_mesh_node("KnightChainmail", meshes["body_mail"], chainmail_mat, skin, true))
		if (meshes["body_leather"] as ArrayMesh).get_surface_count() > 0:
			skel.add_child(_make_skinned_mesh_node("KnightLeather", meshes["body_leather"], leather_mat, skin, true))
		if (meshes["body_cloth"] as ArrayMesh).get_surface_count() > 0:
			skel.add_child(_make_skinned_mesh_node("KnightSurcoat", meshes["body_cloth"], surcoat_mat, skin, true))

	# --- Expose Backward-Compatible Metas & Full 29-Key 17-Joint Rig Contract ---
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
	return KM.build_ghost_echo_material(tint)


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


# ==============================================================================
# Weapon Trail Shaders (NOTE: _SHADER_WEAPON_TRAIL MUST remain in meshes_3d.gd
# for verify_3d.gd Check D zero-FBO-copy WebGL2 static verification!)
# ==============================================================================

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
	float inv_u = max(clamp(1.0 - u, 0.0, 1.0), 1e-4);
	float tail_fade = pow(inv_u, 2.10);

	float hilt_fade = smoothstep(0.22, 0.60, v);
	float tip_feather = smoothstep(1.0, 0.92, v);
	float edge_focus = mix(0.18, 1.0, pow(max(v, 1e-4), 1.65));
	float floor_soft = smoothstep(-0.02, 0.09, v_world_y);

	float s1 = 0.5 + 0.5 * sin(v * 24.0 - u * 13.0 + TIME * 11.0);
	float s2 = 0.5 + 0.5 * sin(v * 48.0 - u * 21.0 - TIME * 16.5);
	float wisps = mix(0.62, 1.18, s1 * 0.65 + s2 * 0.35);

	float razor_core = smoothstep(0.58, 0.94, v) * pow(inv_u, 2.8) * tip_feather;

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
	float inv_u = max(clamp(1.0 - u, 0.0, 1.0), 1e-4);
	float tail_fade = pow(inv_u, 2.10);
	float hilt_fade = smoothstep(0.22, 0.60, v);
	float tip_feather = smoothstep(1.0, 0.92, v);
	float edge_focus = mix(0.18, 1.0, pow(max(v, 1e-4), 1.65));

	float s1 = 0.5 + 0.5 * sin(v * 24.0 - u * 13.0 + TIME * 11.0);
	float s2 = 0.5 + 0.5 * sin(v * 48.0 - u * 21.0 - TIME * 16.5);
	float wisps = mix(0.62, 1.18, s1 * 0.65 + s2 * 0.35);
	float razor_core = smoothstep(0.58, 0.94, v) * pow(inv_u, 2.8) * tip_feather;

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


# ==============================================================================
# Crystal Obelisk Spire Helpers (for solid_mesh())
# ==============================================================================

static func _append_crystal_spire_4(
	b: Dictionary,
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

	U.append_loft(b, rings, uv_vs, false, true, true, origin + up * root_h, origin + up * tip_h)


static func _append_crystal_spire(
	b: Dictionary,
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

	U.append_loft(b, rings, uv_vs, false, true, true, origin + up * root_h, origin + up * tip_h)
