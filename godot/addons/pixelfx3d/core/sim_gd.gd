extends RefCounted

const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")

const _TWO_PI := TAU
const _INV_16M := 1.0 / 16777216.0
const COLLIDER_STRIDE := 8
const MAX_SCENE_COLLIDERS := 32
const INTEL_STRIDE := 24
const _MAX_FAST_RECIPES := 4096

# Pre-baked 3-LUT 3D solenoidal curl-noise tables (4096 entries, air 0.78 Y-scale baked in)
const _CURL_LUT_N := 4096
const _CURL_LUT_MASK := 4095
const _CURL_LUT_K := 4096.0 / TAU
const _CURL_MC := Basis(
	Vector3(1.35 * _CURL_LUT_K, -0.75 * _CURL_LUT_K,  0.95 * _CURL_LUT_K),
	Vector3(0.85 * _CURL_LUT_K,  1.40 * _CURL_LUT_K, -0.70 * _CURL_LUT_K),
	Vector3(-0.65 * _CURL_LUT_K, 0.90 * _CURL_LUT_K,  1.30 * _CURL_LUT_K)
)
const _CURL_TC := Vector3(2.1 * _CURL_LUT_K, 1.7 * _CURL_LUT_K, 2.5 * _CURL_LUT_K)
const _CURL_OC := Vector3(
	1048576.5,
	2.0943951 * _CURL_LUT_K + 1048576.5,
	4.1887902 * _CURL_LUT_K + 1048576.5
)
const _CURL_XF := Transform3D(_CURL_MC, _CURL_OC)
const _TURB_GND_P_ADJ := Vector3(0.45, 0.45 * 0.20 / 0.78, 0.45)
const _TURB_VGND_P_ADJ := Vector3(0.45, 0.45 * 0.15 / 0.78, 0.45)
const _TURB_GND_S_ADJ := Vector3(0.08, 0.08 * 0.20 / 0.78, 0.08)
const _TURB_VGND_S_ADJ := Vector3(0.08, 0.08 * 0.15 / 0.78, 0.08)

static var _curl_ready := false
static var _curl_va := PackedVector3Array()
static var _curl_vb := PackedVector3Array()
static var _curl_vc := PackedVector3Array()

static func _ensure_curl_luts() -> void:
	if _curl_ready:
		return
	_curl_ready = true
	_curl_va.resize(_CURL_LUT_N)
	_curl_vb.resize(_CURL_LUT_N)
	_curl_vc.resize(_CURL_LUT_N)
	var step := TAU / float(_CURL_LUT_N)
	for i in _CURL_LUT_N:
		var a := float(i) * step
		var sa := sin(a); var ca := cos(a)
		var ds := 0.70 * ca + 0.36 * (2.0 * ca * ca - 1.0)
		var dc := (-0.50 + 0.56 * ca) * sa
		_curl_va[i] = Vector3(0.85 * ds + 0.65 * dc, (-1.35 * ds) * 0.78, 1.35 * dc)
		_curl_vb[i] = Vector3(1.40 * dc, (0.90 * ds + 0.75 * dc) * 0.78, -1.40 * ds)
		_curl_vc[i] = Vector3(-1.30 * ds, (1.30 * dc) * 0.78, 0.95 * ds + 0.70 * dc)

# Pre-parsed layer data (zero per-frame bytecode parsing or perp-frame allocs)
class LayerData extends RefCounted:
	var kind: int = 0
	var batch_mode: int = 0
	var target_batch: int = 0
	var count: int = 1
	var inv_count: float = 1.0
	var inv_nm1: float = 1.0
	var seed_off: int = 0
	var lseed_base: int = 0
	var ease_id: int = 0
	var style: int = 0
	var style_f: float = 0.0
	var emit_mode: int = 0
	var t0: float = 0.0
	var t1: float = 1.0
	var inv_dt: float = 1.0
	var layer_dur: float = 1.0

	var p0x: float = 0.0
	var p0y: float = 0.0
	var p0z: float = 0.0
	var p1x: float = 0.0
	var p1y: float = 0.0
	var p1z: float = 0.0
	var dpx: float = 0.0
	var dpy: float = 0.0
	var dpz: float = 0.0
	var base_py: float = 0.0

	var s0x: float = 1.0
	var s0y: float = 1.0
	var s0z: float = 1.0
	var s1x: float = 1.0
	var s1y: float = 1.0
	var s1z: float = 1.0
	var dsx: float = 0.0
	var dsy: float = 0.0
	var dsz: float = 0.0

	var r0x: float = 0.0
	var r0y: float = 0.0
	var r0z: float = 0.0
	var r1x: float = 0.0
	var r1y: float = 0.0
	var r1z: float = 0.0
	var drx: float = 0.0
	var dry: float = 0.0
	var drz: float = 0.0

	var c0_idx: int = 0
	var c1_idx: int = 0
	var c0r: float = 1.0
	var c0g: float = 1.0
	var c0b: float = 1.0
	var c0a: float = 1.0
	var c1r: float = 1.0
	var c1g: float = 1.0
	var c1b: float = 1.0
	var c1a: float = 1.0
	var dcr: float = 0.0
	var dcg: float = 0.0
	var dcb: float = 0.0
	var dca: float = 0.0

	var alpha_in: float = 0.0
	var alpha_out: float = 0.0
	var has_ain: bool = false
	var has_aout: bool = false
	var ain_thr: float = 0.0
	var aout_thr: float = 1.0
	var inv_ain: float = 1.0
	var inv_aout: float = 1.0
	var p0_v3: Vector3 = Vector3.ZERO
	var s0_v3: Vector3 = Vector3.ONE
	var ds_v3: Vector3 = Vector3.ZERO
	var c0_v4: Vector4 = Vector4.ONE
	var dc_v4: Vector4 = Vector4.ZERO
	var is_iso_scale: bool = true
	var has_ds: bool = false
	var has_dc: bool = false
	var has_drz: bool = false

	var hdr: float = 1.0
	var spread: float = 0.0
	var spd: float = 0.0
	var grav: float = 0.0
	var drag: float = 0.0
	var inv_drag: float = 0.0
	var has_drag: bool = false
	var swirl: float = 0.0
	var has_swirl: bool = false
	var turb: float = 0.0
	var has_turb: bool = false
	var arc_span: float = 1.0
	var stretch: float = 0.0
	var dark_core: float = 0.0
	var ribbon_cw: float = 0.0
	var light_range: float = 4.0
	var life_min: float = 0.5
	var life_max: float = 1.0

	var is_stream: bool = false
	var seamless_loop: bool = false
	var is_streak: bool = false
	var is_soft: bool = false
	var has_motion: bool = false
	var can_scene_col: bool = true
	var solid_grav_tumble: bool = false
	var solid_intel_w: float = 0.35

	var span_len: float = 0.0
	var dir_x: float = 0.0
	var dir_y: float = 1.0
	var dir_z: float = 0.0
	var ptx_x: float = 1.0
	var ptx_y: float = 0.0
	var ptx_z: float = 0.0
	var ptz_x: float = 0.0
	var ptz_y: float = 0.0
	var ptz_z: float = 1.0

	var floor_y: float = 0.03
	var restitution: float = 0.58
	var friction: float = 0.24
	var yaw_scatter: float = 0.18
	var is_fluid: bool = false
	var dip_check_grav: bool = false
	var rain_y_lo: float = 0.05
	var rain_y_span: float = 0.5
	var min_s0_xz: float = 0.0

class LayerParticleCache extends RefCounted:
	var min_u: float = 0.0
	var max_u: float = 1.0
	var t_pack := PackedVector4Array()
	var p_init := PackedVector3Array()
	var v_init := PackedVector3Array()
	var r_pack := PackedVector4Array()
	var vis_pack := PackedVector4Array()
	# Lazy analytical bounce timeline (built once per layer on first floor candidate)
	var bounce_ready: bool = false
	var bounce_has_any: bool = false
	var b_t0 := PackedFloat32Array()
	var b_seg_cnt := PackedByteArray()
	var b_seg_t := PackedVector4Array()
	var b_seg_p := PackedVector3Array()
	var b_seg_v := PackedVector3Array()
	# Lazy world-space initial-state cache for pure ballistic layers (no swirl/turb/floor/rain)
	var w_valid: bool = false
	var w_px: float = 0.0
	var w_py: float = 0.0
	var w_pz: float = 0.0
	var w_yaw: float = 0.0
	var w_scale: float = 0.0
	var wp_init := PackedVector3Array()
	var wv_init := PackedVector3Array()

class SimpleLayerCache extends RefCounted:
	var a := PackedVector3Array()
	var b := PackedVector4Array()

class BoltLayerCache extends RefCounted:
	var last_tick: int = -1
	var segs: int = 0
	var pts := PackedVector3Array()
	var mid_w := PackedFloat32Array()
	var fork_n: int = 0
	var f0 := PackedVector3Array()
	var f1 := PackedVector3Array()
	var f2 := PackedVector3Array()

class RecipeData extends RefCounted:
	var dur: float = 1.0
	var inv_dur: float = 1.0
	var is_loop: bool = false
	var recipe_scale: float = 1.0
	var origin_y: float = 0.0
	var hit_time: float = -1.0
	var shake: float = 0.0
	var n_layers: int = 0
	var layers: Array[LayerData] = []
	var gen: int = 0

# Fast recipe lookup (O(1) array for 0..4095, fallback dictionary for out-of-range)
var _recipes_fast: Array = []
var _recipes_extra: Dictionary = {}
var _recipe_gen := 1

# Flat SOA active instance pool (zero Dictionary lookups or .keys() allocs in step_and_pack)
var _inst_count := 0
var _inst_cap := 0
var _next_handle := 1
var _handle_to_slot: Dictionary = {}
var _inst_handle := PackedInt32Array()
var _inst_rid := PackedInt32Array()
var _inst_px := PackedFloat32Array()
var _inst_py := PackedFloat32Array()
var _inst_pz := PackedFloat32Array()
var _inst_pos := PackedVector3Array()
var _inst_yaw := PackedFloat32Array()
var _inst_cy := PackedFloat32Array()
var _inst_sy := PackedFloat32Array()
var _inst_rot: Array[Basis] = []
var _inst_xf: Array[Transform3D] = []
var _inst_xf_scale := PackedFloat32Array()
var _inst_scale := PackedFloat32Array()
var _inst_speed := PackedFloat32Array()
var _inst_t := PackedFloat32Array()
var _inst_seed := PackedInt32Array()
var _inst_playing := PackedByteArray()
var _inst_pal: Array[PackedFloat32Array] = []
var _inst_caches: Array = [] # slot -> Array[LayerParticleCache/SimpleLayerCache]
var _inst_cache_gen := PackedInt32Array()
var _expired_handles: Array[int] = []

# Reusable PackedVector4Array scratch buffers for legacy PackedFloat32Array step_and_pack()
var _compat_v0 := PackedVector4Array()
var _compat_v1 := PackedVector4Array()
var _compat_v2 := PackedVector4Array()
var _compat_v3 := PackedVector4Array()
var _compat_v4 := PackedVector4Array()
var _compat_v5 := PackedVector4Array()
var _compat_v6 := PackedVector4Array()

# Pre-allocated batch overflow / needed counts for 1-shot growth in Pixelfx3DManager
var _needed_counts := PackedInt32Array()
var _has_overflow := false

# Packed analytical scene colliders (zero-alloc SOA + precomputed constants, max 32)
var _collider_count := 0
var _col_type := PackedInt32Array()
var _col_a := PackedFloat32Array()
var _col_b := PackedFloat32Array()
var _col_c := PackedFloat32Array()
var _col_d := PackedFloat32Array()
var _col_e := PackedFloat32Array()
var _col_f := PackedFloat32Array()
var _col_g := PackedFloat32Array()
# Precomputed collider helper fields (sorted: [0..n_shields) Type 2, [n_shields..n_cyl_end) Type 1, [n_cyl_end..count) Type 3)
var _col_n_shields := 0
var _col_n_cyl_end := 0
var _col_rad2 := PackedFloat32Array()
var _col_surf_r := PackedFloat32Array()
var _col_surf_r2 := PackedFloat32Array()
var _col_xmin := PackedFloat32Array()
var _col_xmax := PackedFloat32Array()
var _col_zmin := PackedFloat32Array()
var _col_zmax := PackedFloat32Array()
var _col_ylo_p := PackedFloat32Array()
var _col_yhi_p := PackedFloat32Array()
var _col_axmin := PackedFloat32Array()
var _col_axmax := PackedFloat32Array()
var _col_azmin := PackedFloat32Array()
var _col_azmax := PackedFloat32Array()
var _col_tx_x := PackedFloat32Array()
var _col_tx_y := PackedFloat32Array()
var _col_tx_z := PackedFloat32Array()
var _col_tz_x := PackedFloat32Array()
var _col_tz_y := PackedFloat32Array()
var _col_tz_z := PackedFloat32Array()
var _col_infl_r := PackedFloat32Array()
var _col_infl_r2 := PackedFloat32Array()
var _col_mid_y := PackedFloat32Array()
var _col_ymax_curb := PackedFloat32Array()

var _tmp_col_type := PackedInt32Array()
var _tmp_col_a := PackedFloat32Array()
var _tmp_col_b := PackedFloat32Array()
var _tmp_col_c := PackedFloat32Array()
var _tmp_col_d := PackedFloat32Array()
var _tmp_col_e := PackedFloat32Array()
var _tmp_col_f := PackedFloat32Array()
var _tmp_col_g := PackedFloat32Array()

# Analytical particle intelligence steering state (flat floats, 1:1 parity with pixelfx3d_native.cpp)
var _intel_enabled := false
var _intel_profile_id := 0
var _intel_cx := 0.0
var _intel_cy := 0.0
var _intel_cz := 0.0
var _intel_ex := 0.0
var _intel_ey := 0.0
var _intel_ez := 0.0
var _intel_evx := 0.0
var _intel_evy := 0.0
var _intel_evz := 0.0
var _intel_has_ev := false
var _intel_btx := 0.0
var _intel_bty := 0.0
var _intel_btz := 0.0
var _intel_bvx := 0.0
var _intel_bvy := 0.0
var _intel_bvz := 0.0
var _intel_bv_len := 0.0
var _intel_sx := 0.0
var _intel_sy := 0.0
var _intel_sz := 0.0
var _intel_shield_active := false
var _intel_intensity := 1.0
var _intel_fx_phase := 0.0
var _intel_fx_phase_tau := 0.0
var _intel_flags := 15
var _intel_use_lead := true
var _intel_use_avoid := true
var _intel_use_wave := true
var _intel_use_hdr := true
# Precomputed intel frame caches (hoisted out of particle loops)
var _intel_side_x := 0.0
var _intel_side_z := 1.0
var _intel_bv_dx := 1.0
var _intel_bv_dy := 0.0
var _intel_bv_dz := 0.0
var _intel_bv_tx_x := 0.0
var _intel_bv_tx_y := 0.0
var _intel_bv_tx_z := 1.0
var _intel_bv_tz_x := 0.0
var _intel_bv_tz_y := -1.0
var _intel_bv_tz_z := 0.0
var _intel_bv_use_vel := false

# Zero-alloc scalar scratch outputs for floor bounce / intel / collider helpers
var _out_px := 0.0
var _out_py := 0.0
var _out_pz := 0.0
var _out_vx := 0.0
var _out_vy := 0.0
var _out_vz := 0.0
var _out_bcount := 0
var _out_grounded := false
var _out_energy_boost := 1.0

# Reusable light scratch (top 8)
var _l_wx := PackedFloat32Array()
var _l_wy := PackedFloat32Array()
var _l_wz := PackedFloat32Array()
var _l_r := PackedFloat32Array()
var _l_g := PackedFloat32Array()
var _l_b := PackedFloat32Array()
var _l_e := PackedFloat32Array()
var _l_rng := PackedFloat32Array()

# Scratch fork points for KIND_BOLTS (max 2 forks -> 6 floats)
var _fork_x := PackedFloat32Array()
var _fork_y := PackedFloat32Array()
var _fork_z := PackedFloat32Array()

func _init() -> void:
	_ensure_curl_luts()
	_l_wx.resize(SCHEMA.MAX_LIGHTS)
	_l_wy.resize(SCHEMA.MAX_LIGHTS)
	_l_wz.resize(SCHEMA.MAX_LIGHTS)
	_l_r.resize(SCHEMA.MAX_LIGHTS)
	_l_g.resize(SCHEMA.MAX_LIGHTS)
	_l_b.resize(SCHEMA.MAX_LIGHTS)
	_l_e.resize(SCHEMA.MAX_LIGHTS)
	_l_rng.resize(SCHEMA.MAX_LIGHTS)
	_needed_counts.resize(SCHEMA.BATCH_COUNT)
	_needed_counts.fill(0)
	_fork_x.resize(2)
	_fork_y.resize(2)
	_fork_z.resize(2)
	_col_type.resize(MAX_SCENE_COLLIDERS)
	_col_a.resize(MAX_SCENE_COLLIDERS)
	_col_b.resize(MAX_SCENE_COLLIDERS)
	_col_c.resize(MAX_SCENE_COLLIDERS)
	_col_d.resize(MAX_SCENE_COLLIDERS)
	_col_e.resize(MAX_SCENE_COLLIDERS)
	_col_f.resize(MAX_SCENE_COLLIDERS)
	_col_g.resize(MAX_SCENE_COLLIDERS)
	_col_rad2.resize(MAX_SCENE_COLLIDERS)
	_col_surf_r.resize(MAX_SCENE_COLLIDERS)
	_col_surf_r2.resize(MAX_SCENE_COLLIDERS)
	_col_xmin.resize(MAX_SCENE_COLLIDERS)
	_col_xmax.resize(MAX_SCENE_COLLIDERS)
	_col_zmin.resize(MAX_SCENE_COLLIDERS)
	_col_zmax.resize(MAX_SCENE_COLLIDERS)
	_col_ylo_p.resize(MAX_SCENE_COLLIDERS)
	_col_yhi_p.resize(MAX_SCENE_COLLIDERS)
	_col_axmin.resize(MAX_SCENE_COLLIDERS)
	_col_axmax.resize(MAX_SCENE_COLLIDERS)
	_col_azmin.resize(MAX_SCENE_COLLIDERS)
	_col_azmax.resize(MAX_SCENE_COLLIDERS)
	_col_tx_x.resize(MAX_SCENE_COLLIDERS)
	_col_tx_y.resize(MAX_SCENE_COLLIDERS)
	_col_tx_z.resize(MAX_SCENE_COLLIDERS)
	_col_tz_x.resize(MAX_SCENE_COLLIDERS)
	_col_tz_y.resize(MAX_SCENE_COLLIDERS)
	_col_tz_z.resize(MAX_SCENE_COLLIDERS)
	_col_infl_r.resize(MAX_SCENE_COLLIDERS)
	_col_infl_r2.resize(MAX_SCENE_COLLIDERS)
	_col_mid_y.resize(MAX_SCENE_COLLIDERS)
	_col_ymax_curb.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_type.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_a.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_b.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_c.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_d.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_e.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_f.resize(MAX_SCENE_COLLIDERS)
	_tmp_col_g.resize(MAX_SCENE_COLLIDERS)
	_grow_instance_pool(64)

func _grow_instance_pool(min_cap: int) -> void:
	var new_cap := maxi(64, _inst_cap * 2)
	while new_cap < min_cap:
		new_cap *= 2
	_inst_cap = new_cap
	_inst_handle.resize(new_cap)
	_inst_rid.resize(new_cap)
	_inst_px.resize(new_cap)
	_inst_py.resize(new_cap)
	_inst_pz.resize(new_cap)
	_inst_pos.resize(new_cap)
	_inst_yaw.resize(new_cap)
	_inst_cy.resize(new_cap)
	_inst_sy.resize(new_cap)
	_inst_rot.resize(new_cap)
	_inst_xf.resize(new_cap)
	_inst_xf_scale.resize(new_cap)
	_inst_scale.resize(new_cap)
	_inst_speed.resize(new_cap)
	_inst_t.resize(new_cap)
	_inst_seed.resize(new_cap)
	_inst_playing.resize(new_cap)
	_inst_pal.resize(new_cap)
	_inst_caches.resize(new_cap)
	_inst_cache_gen.resize(new_cap)

static func _sanf(v: float, fallback: float = 0.0) -> float:
	return v if is_finite(v) else fallback

static func _hash32(x: int) -> int:
	var u: int = x & 0xFFFFFFFF
	u = u ^ (u >> 16)
	u = (u * 0x7feb352d) & 0xFFFFFFFF
	u = u ^ (u >> 15)
	u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
	u = u ^ (u >> 16)
	return u

static func _mul32(a: int, b: int) -> int:
	var ua: int = a & 0xFFFFFFFF
	var ub: int = b & 0xFFFFFFFF
	var lo: int = (ua & 0xFFFF) * ub
	var hi: int = (((ua >> 16) * ub) & 0xFFFF) << 16
	return (lo + hi) & 0xFFFFFFFF

static func _hash01(h: int) -> float:
	return float(h & 0x00FFFFFF) * _INV_16M

func _get_recipe(recipe_id: int) -> RecipeData:
	if recipe_id >= 0 and recipe_id < _recipes_fast.size():
		return _recipes_fast[recipe_id]
	return _recipes_extra.get(recipe_id, null)

func clear_recipes() -> void:
	_recipes_fast.clear()
	_recipes_extra.clear()
	_recipe_gen += 1

func register_recipe(recipe_id: int, bytecode: PackedFloat32Array) -> bool:
	if bytecode.size() < SCHEMA.HEADER_FLOATS + SCHEMA.PALETTE_FLOATS:
		return false
	var dur := bytecode[0]
	var nl_f := bytecode[6]
	if not is_finite(dur) or dur <= 0.0:
		return false
	if not is_finite(nl_f) or nl_f < 0.0 or nl_f > 4096.0:
		return false
	var n_layers := int(nl_f)
	var need := SCHEMA.HEADER_FLOATS + SCHEMA.PALETTE_FLOATS + n_layers * SCHEMA.LAYER_STRIDE
	if bytecode.size() < need:
		return false

	_recipe_gen += 1
	var rec := RecipeData.new()
	rec.dur = maxf(0.05, dur)
	rec.inv_dur = 1.0 / rec.dur
	rec.is_loop = bytecode[1] > 0.5
	rec.recipe_scale = maxf(0.05, bytecode[2])
	rec.origin_y = bytecode[3]
	rec.hit_time = bytecode[4]
	rec.shake = bytecode[5]
	rec.n_layers = n_layers
	rec.gen = _recipe_gen
	rec.layers.resize(n_layers)

	var h_off := SCHEMA.HEADER_FLOATS
	for li in n_layers:
		var b := SCHEMA.HEADER_FLOATS + SCHEMA.PALETTE_FLOATS + li * SCHEMA.LAYER_STRIDE
		var ld := LayerData.new()
		ld.kind = int(bytecode[b + 0])
		ld.batch_mode = int(bytecode[b + 1])
		ld.target_batch = SCHEMA.BATCH_PARTICLE_ALPHA if ld.batch_mode == SCHEMA.MODE_ALPHA else SCHEMA.BATCH_PARTICLE_ADD
		ld.t0 = bytecode[b + 2]
		ld.t1 = bytecode[b + 3]
		var dt_l := maxf(ld.t1 - ld.t0, 1e-5)
		ld.inv_dt = 1.0 / dt_l
		ld.layer_dur = dt_l * rec.dur
		ld.count = clampi(int(bytecode[b + 4]), 1, 128)
		ld.inv_count = 1.0 / float(maxi(1, ld.count))
		ld.inv_nm1 = 1.0 / float(ld.count - 1) if ld.count > 1 else 1.0
		ld.seed_off = int(bytecode[b + 5]) & 0xFFFFFFFF
		var so_mul: int = ((ld.seed_off * 0x1e3779b1) + ((ld.seed_off & 1) << 31)) & 0xFFFFFFFF
		ld.lseed_base = (so_mul ^ ((li * 97) & 0xFFFFFFFF)) & 0xFFFFFFFF

		ld.p0x = bytecode[b + 6]; ld.p0y = bytecode[b + 7]; ld.p0z = bytecode[b + 8]
		ld.p1x = bytecode[b + 9]; ld.p1y = bytecode[b + 10]; ld.p1z = bytecode[b + 11]
		ld.dpx = ld.p1x - ld.p0x; ld.dpy = ld.p1y - ld.p0y; ld.dpz = ld.p1z - ld.p0z
		ld.base_py = ld.p0y + rec.origin_y

		ld.s0x = bytecode[b + 12]; ld.s0y = bytecode[b + 13]; ld.s0z = bytecode[b + 14]
		ld.s1x = bytecode[b + 15]; ld.s1y = bytecode[b + 16]; ld.s1z = bytecode[b + 17]
		ld.dsx = ld.s1x - ld.s0x; ld.dsy = ld.s1y - ld.s0y; ld.dsz = ld.s1z - ld.s0z

		ld.r0x = bytecode[b + 18]; ld.r0y = bytecode[b + 19]; ld.r0z = bytecode[b + 20]
		ld.r1x = bytecode[b + 21]; ld.r1y = bytecode[b + 22]; ld.r1z = bytecode[b + 23]
		ld.drx = ld.r1x - ld.r0x; ld.dry = ld.r1y - ld.r0y; ld.drz = ld.r1z - ld.r0z

		ld.c0_idx = int(bytecode[b + 24])
		ld.c1_idx = int(bytecode[b + 25])
		if ld.c0_idx < 0:
			ld.c0r = bytecode[b + 44]; ld.c0g = bytecode[b + 45]; ld.c0b = bytecode[b + 46]; ld.c0a = bytecode[b + 47]
			ld.c1r = ld.c0r; ld.c1g = ld.c0g; ld.c1b = ld.c0b; ld.c1a = ld.c0a
		else:
			var po0 := h_off + clampi(ld.c0_idx, 0, 3) * 4
			var po1 := h_off + clampi(ld.c1_idx, 0, 3) * 4
			ld.c0r = bytecode[po0]; ld.c0g = bytecode[po0 + 1]; ld.c0b = bytecode[po0 + 2]; ld.c0a = bytecode[po0 + 3]
			ld.c1r = bytecode[po1]; ld.c1g = bytecode[po1 + 1]; ld.c1b = bytecode[po1 + 2]; ld.c1a = bytecode[po1 + 3]
		ld.dcr = ld.c1r - ld.c0r; ld.dcg = ld.c1g - ld.c0g; ld.dcb = ld.c1b - ld.c0b; ld.dca = ld.c1a - ld.c0a

		ld.alpha_in = bytecode[b + 26]
		ld.alpha_out = bytecode[b + 27]
		ld.has_ain = ld.alpha_in > 1e-4
		ld.has_aout = ld.alpha_out > 1e-4
		ld.ain_thr = ld.alpha_in if ld.has_ain else 0.0
		ld.aout_thr = (1.0 - ld.alpha_out) if ld.has_aout else 1.0
		ld.inv_ain = (1.0 / ld.alpha_in) if ld.has_ain else 0.0
		ld.inv_aout = (1.0 / ld.alpha_out) if ld.has_aout else 0.0
		ld.p0_v3 = Vector3(ld.p0x, ld.base_py, ld.p0z)
		ld.s0_v3 = Vector3(ld.s0x, ld.s0y, ld.s0z)
		ld.ds_v3 = Vector3(ld.dsx, ld.dsy, ld.dsz)
		ld.c0_v4 = Vector4(ld.c0r, ld.c0g, ld.c0b, ld.c0a)
		ld.dc_v4 = Vector4(ld.dcr, ld.dcg, ld.dcb, ld.dca)
		ld.is_iso_scale = (ld.s0x == ld.s0y and ld.s0x == ld.s0z and ld.dsx == ld.dsy and ld.dsx == ld.dsz)
		ld.has_ds = (ld.ds_v3 != Vector3.ZERO)
		ld.has_dc = (ld.dc_v4 != Vector4.ZERO)
		ld.has_drz = (absf(ld.drz) > 1e-6)

		ld.hdr = bytecode[b + 28]
		ld.style = int(bytecode[b + 29])
		ld.style_f = float(ld.style)
		ld.spread = bytecode[b + 30]
		ld.spd = bytecode[b + 31]
		ld.grav = bytecode[b + 32]
		ld.drag = bytecode[b + 33]
		ld.has_drag = ld.drag > 1e-4
		ld.inv_drag = (1.0 / ld.drag) if ld.has_drag else 0.0
		ld.swirl = bytecode[b + 34]
		ld.has_swirl = absf(ld.swirl) > 1e-4
		ld.turb = bytecode[b + 35]
		ld.has_turb = absf(ld.turb) > 1e-4
		ld.arc_span = bytecode[b + 36]
		ld.ease_id = int(bytecode[b + 37])
		ld.stretch = bytecode[b + 38]
		ld.dark_core = bytecode[b + 39]
		ld.ribbon_cw = -1.0 if ld.dark_core > 0.5 else ld.turb
		ld.light_range = bytecode[b + 40]
		ld.emit_mode = int(bytecode[b + 41])
		ld.life_min = clampf(bytecode[b + 42], 0.05, 1.0)
		ld.life_max = clampf(bytecode[b + 43], ld.life_min, 1.0)

		ld.is_stream = (ld.kind == SCHEMA.KIND_STREAM)
		ld.seamless_loop = ld.is_stream and rec.is_loop and ld.t0 <= 0.001 and ld.t1 >= 0.999
		ld.is_streak = (ld.style == SCHEMA.PARTICLE_STREAK) or (ld.stretch > 1.05)
		ld.is_soft = (ld.target_batch == SCHEMA.BATCH_PARTICLE_ALPHA)
		ld.can_scene_col = true
		ld.has_motion = (absf(ld.spd) > 1e-3 or absf(ld.grav) > 1e-3 or absf(ld.swirl) > 1e-3
			or ld.emit_mode == SCHEMA.EMIT_ORBIT or ld.emit_mode == SCHEMA.EMIT_IMPLODE)
		ld.solid_grav_tumble = (ld.grav < -0.05 and (ld.style == SCHEMA.SOLID_ROCK or ld.style == SCHEMA.SOLID_SHARD))
		ld.solid_intel_w = 0.20 if ld.style == SCHEMA.SOLID_ROCK else 0.35

		var slen := sqrt(ld.dpx * ld.dpx + ld.dpy * ld.dpy + ld.dpz * ld.dpz)
		ld.span_len = slen
		if slen > 1e-4:
			var inv_s := 1.0 / slen
			ld.dir_x = ld.dpx * inv_s
			ld.dir_y = ld.dpy * inv_s
			ld.dir_z = ld.dpz * inv_s
		else:
			ld.dir_x = 0.0; ld.dir_y = 1.0; ld.dir_z = 0.0

		# Precompute orthonormal perp frame for dir_axis once per recipe layer
		var rx: float = 0.0; var ry: float = 1.0; var rz: float = 0.0
		if absf(ld.dir_y) >= 0.92:
			rx = 1.0; ry = 0.0; rz = 0.0
		var tx_x := ry * ld.dir_z - rz * ld.dir_y
		var tx_y := rz * ld.dir_x - rx * ld.dir_z
		var tx_z := rx * ld.dir_y - ry * ld.dir_x
		var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
		if tx2 > 1e-10:
			var inv_tx := 1.0 / sqrt(tx2)
			tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
		else:
			tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
		ld.ptx_x = tx_x; ld.ptx_y = tx_y; ld.ptx_z = tx_z
		ld.ptz_x = tx_y * ld.dir_z - tx_z * ld.dir_y
		ld.ptz_y = tx_z * ld.dir_x - tx_x * ld.dir_z
		ld.ptz_z = tx_x * ld.dir_y - tx_y * ld.dir_x

		ld.min_s0_xz = minf(absf(ld.s0x), absf(ld.s0z))
		if ld.kind == SCHEMA.KIND_SOLID:
			ld.floor_y = 0.08
			ld.restitution = 0.42
			ld.friction = 0.50
			ld.yaw_scatter = 0.14
			ld.is_fluid = false
		elif ld.style == SCHEMA.PARTICLE_BLOOD or ld.style == SCHEMA.PARTICLE_FROST:
			ld.floor_y = 0.03
			ld.restitution = 0.22
			ld.friction = 0.62
			ld.yaw_scatter = 0.08
			ld.is_fluid = false
		elif ld.style == SCHEMA.PARTICLE_SMOKE or ld.style == SCHEMA.PARTICLE_ASH or ld.batch_mode == SCHEMA.MODE_ALPHA:
			ld.floor_y = 0.06
			ld.restitution = 0.58
			ld.friction = 0.24
			ld.yaw_scatter = 0.18
			ld.is_fluid = true
		else:
			ld.floor_y = 0.03
			ld.restitution = 0.58
			ld.friction = 0.24
			ld.yaw_scatter = 0.18
			ld.is_fluid = false

		ld.dip_check_grav = (ld.grav > 1e-5)
		ld.rain_y_lo = maxf(0.05, minf(ld.p0y, ld.p1y) + rec.origin_y)
		var rain_y_hi := maxf(ld.rain_y_lo + 0.5, maxf(ld.p0y, ld.p1y) + rec.origin_y)
		ld.rain_y_span = rain_y_hi - ld.rain_y_lo

		rec.layers[li] = ld

	if recipe_id >= 0 and recipe_id < _MAX_FAST_RECIPES:
		if recipe_id >= _recipes_fast.size():
			_recipes_fast.resize(recipe_id + 1)
		_recipes_fast[recipe_id] = rec
	else:
		_recipes_extra[recipe_id] = rec
	return true

func spawn_instance(
	recipe_id: int,
	px: float,
	py: float,
	pz: float,
	yaw: float,
	scale: float,
	speed: float,
	fx_seed: int,
	palette_override: PackedFloat32Array
) -> int:
	var rec := _get_recipe(recipe_id)
	if rec == null:
		return -1
	var slot := _inst_count
	if slot >= _inst_cap:
		_grow_instance_pool(slot + 1)
	var h := _next_handle
	_next_handle += 1
	_inst_count = slot + 1
	_handle_to_slot[h] = slot

	var y_clean := _sanf(yaw)
	var px_c := _sanf(px)
	var py_c := _sanf(py)
	var pz_c := _sanf(pz)
	var cy_c := cos(y_clean)
	var sy_c := sin(y_clean)
	var sc_c := maxf(0.01, _sanf(scale, 1.0))
	var rot_b := Basis(Vector3(cy_c, 0.0, -sy_c), Vector3(0.0, 1.0, 0.0), Vector3(sy_c, 0.0, cy_c))
	_inst_handle[slot] = h
	_inst_rid[slot] = recipe_id
	_inst_px[slot] = px_c
	_inst_py[slot] = py_c
	_inst_pz[slot] = pz_c
	_inst_pos[slot] = Vector3(px_c, py_c, pz_c)
	_inst_yaw[slot] = y_clean
	_inst_cy[slot] = cy_c
	_inst_sy[slot] = sy_c
	_inst_rot[slot] = rot_b
	var ts_init := sc_c * rec.recipe_scale
	_inst_xf[slot] = Transform3D(Basis(Vector3(cy_c * ts_init, 0.0, -sy_c * ts_init), Vector3(0.0, ts_init, 0.0), Vector3(sy_c * ts_init, 0.0, cy_c * ts_init)), Vector3(px_c, py_c, pz_c))
	_inst_xf_scale[slot] = ts_init
	_inst_scale[slot] = sc_c
	_inst_speed[slot] = maxf(0.0, _sanf(speed, 1.0))
	_inst_t[slot] = 0.0
	_inst_seed[slot] = fx_seed & 0xFFFFFFFF
	_inst_playing[slot] = 1
	_inst_pal[slot] = palette_override
	_inst_caches[slot] = null
	_inst_cache_gen[slot] = 0
	return h

func set_instance_transform(handle: int, px: float, py: float, pz: float, yaw: float, scale: float) -> void:
	var slot: int = _handle_to_slot.get(handle, -1)
	if slot < 0:
		return
	var y_clean := _sanf(yaw)
	var px_c := _sanf(px)
	var py_c := _sanf(py)
	var pz_c := _sanf(pz)
	var cy_c := cos(y_clean)
	var sy_c := sin(y_clean)
	var sc_c := maxf(0.01, _sanf(scale, 1.0))
	_inst_px[slot] = px_c
	_inst_py[slot] = py_c
	_inst_pz[slot] = pz_c
	_inst_pos[slot] = Vector3(px_c, py_c, pz_c)
	_inst_yaw[slot] = y_clean
	_inst_cy[slot] = cy_c
	_inst_sy[slot] = sy_c
	_inst_rot[slot] = Basis(Vector3(cy_c, 0.0, -sy_c), Vector3(0.0, 1.0, 0.0), Vector3(sy_c, 0.0, cy_c))
	_inst_xf_scale[slot] = -1.0
	_inst_scale[slot] = sc_c

func set_instance_time(handle: int, t: float, playing: bool) -> void:
	var slot: int = _handle_to_slot.get(handle, -1)
	if slot < 0:
		return
	_inst_t[slot] = _sanf(t)
	_inst_playing[slot] = 1 if playing else 0

func despawn_instance(handle: int) -> void:
	var slot: int = _handle_to_slot.get(handle, -1)
	if slot < 0:
		return
	_handle_to_slot.erase(handle)
	var last := _inst_count - 1
	_inst_count = last
	if slot != last:
		var moved_h := _inst_handle[last]
		_inst_handle[slot] = moved_h
		_inst_rid[slot] = _inst_rid[last]
		_inst_px[slot] = _inst_px[last]
		_inst_py[slot] = _inst_py[last]
		_inst_pz[slot] = _inst_pz[last]
		_inst_pos[slot] = _inst_pos[last]
		_inst_yaw[slot] = _inst_yaw[last]
		_inst_cy[slot] = _inst_cy[last]
		_inst_sy[slot] = _inst_sy[last]
		_inst_rot[slot] = _inst_rot[last]
		_inst_xf[slot] = _inst_xf[last]
		_inst_xf_scale[slot] = _inst_xf_scale[last]
		_inst_scale[slot] = _inst_scale[last]
		_inst_speed[slot] = _inst_speed[last]
		_inst_t[slot] = _inst_t[last]
		_inst_seed[slot] = _inst_seed[last]
		_inst_playing[slot] = _inst_playing[last]
		_inst_pal[slot] = _inst_pal[last]
		_inst_caches[slot] = _inst_caches[last]
		_inst_cache_gen[slot] = _inst_cache_gen[last]
		_handle_to_slot[moved_h] = slot
	_inst_pal[last] = PackedFloat32Array()
	_inst_caches[last] = null

func clear_instances() -> void:
	for i in _inst_count:
		_inst_pal[i] = PackedFloat32Array()
		_inst_caches[i] = null
	_inst_count = 0
	_handle_to_slot.clear()

func clear_colliders() -> void:
	_collider_count = 0
	_col_n_shields = 0
	_col_n_cyl_end = 0

func clear_intel_state() -> void:
	_intel_enabled = false

func has_overflow() -> bool:
	return _has_overflow

func get_needed_counts() -> PackedInt32Array:
	return _needed_counts

func set_intel_state(data: PackedFloat32Array) -> void:
	if data.size() < INTEL_STRIDE or not is_finite(data[0]) or data[0] <= 0.5:
		_intel_enabled = false
		return
	_intel_enabled = true
	_intel_profile_id = clampi(int(round(_sanf(data[1], 0.0))), 0, 8)
	_intel_cx = _sanf(data[2], 0.0); _intel_cy = _sanf(data[3], 0.0); _intel_cz = _sanf(data[4], 0.0)
	_intel_ex = _sanf(data[5], 0.0); _intel_ey = _sanf(data[6], 0.0); _intel_ez = _sanf(data[7], 0.0)
	_intel_evx = clampf(_sanf(data[8], 0.0), -40.0, 40.0)
	_intel_evy = clampf(_sanf(data[9], 0.0), -40.0, 40.0)
	_intel_evz = clampf(_sanf(data[10], 0.0), -40.0, 40.0)
	_intel_has_ev = (_intel_evx * _intel_evx + _intel_evy * _intel_evy + _intel_evz * _intel_evz) > 1e-12
	_intel_btx = _sanf(data[11], 0.0); _intel_bty = _sanf(data[12], 0.0); _intel_btz = _sanf(data[13], 0.0)
	_intel_bvx = clampf(_sanf(data[14], 0.0), -40.0, 40.0)
	_intel_bvy = clampf(_sanf(data[15], 0.0), -40.0, 40.0)
	_intel_bvz = clampf(_sanf(data[16], 0.0), -40.0, 40.0)
	_intel_bv_len = sqrt(_intel_bvx * _intel_bvx + _intel_bvy * _intel_bvy + _intel_bvz * _intel_bvz)
	_intel_sx = _sanf(data[17], 0.0); _intel_sy = _sanf(data[18], 0.0); _intel_sz = _sanf(data[19], 0.0)
	_intel_shield_active = is_finite(data[20]) and data[20] > 0.5
	_intel_intensity = clampf(_sanf(data[21], 1.0), 0.0, 2.0)
	_intel_fx_phase = clampf(_sanf(data[22], 0.0), 0.0, 1.0)
	_intel_fx_phase_tau = _intel_fx_phase * _TWO_PI
	_intel_flags = clampi(int(round(_sanf(data[23], 15.0))), 0, 65535)
	_intel_use_lead = (_intel_flags & 1) != 0
	_intel_use_avoid = (_intel_flags & 2) != 0
	_intel_use_wave = (_intel_flags & 4) != 0
	_intel_use_hdr = (_intel_flags & 8) != 0

	# Precompute profile-specific invariants (pid 3 & pid 5)
	var fx := _intel_ex - _intel_cx
	var fy := _intel_ey - _intel_cy
	var fz := _intel_ez - _intel_cz
	var fl2 := fx * fx + fy * fy + fz * fz
	var fwd_x := 1.0; var fwd_z := 0.0
	if fl2 > 1e-10:
		var inv_fl := 1.0 / sqrt(fl2)
		fwd_x = fx * inv_fl
		fwd_z = fz * inv_fl
	var s2 := fwd_z * fwd_z + fwd_x * fwd_x
	if s2 > 1e-10:
		var inv_s := 1.0 / sqrt(s2)
		_intel_side_x = -fwd_z * inv_s
		_intel_side_z = fwd_x * inv_s
	else:
		_intel_side_x = 0.0
		_intel_side_z = 1.0

	if _intel_bv_len > 0.15:
		_intel_bv_use_vel = true
		var inv_bv := 1.0 / _intel_bv_len
		var bdx := _intel_bvx * inv_bv
		var bdy := _intel_bvy * inv_bv
		var bdz := _intel_bvz * inv_bv
		_intel_bv_dx = bdx; _intel_bv_dy = bdy; _intel_bv_dz = bdz
		var rx: float = 0.0; var ry: float = 1.0; var rz: float = 0.0
		if absf(bdy) >= 0.92:
			rx = 1.0; ry = 0.0; rz = 0.0
		var tx_x := ry * bdz - rz * bdy
		var tx_y := rz * bdx - rx * bdz
		var tx_z := rx * bdy - ry * bdx
		var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
		if tx2 > 1e-10:
			var inv_tx := 1.0 / sqrt(tx2)
			tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
		else:
			tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
		_intel_bv_tx_x = tx_x; _intel_bv_tx_y = tx_y; _intel_bv_tx_z = tx_z
		_intel_bv_tz_x = tx_y * bdz - tx_z * bdy
		_intel_bv_tz_y = tx_z * bdx - tx_x * bdz
		_intel_bv_tz_z = tx_x * bdy - tx_y * bdx
	else:
		_intel_bv_use_vel = false

func set_colliders(data: PackedFloat32Array) -> void:
	_collider_count = 0
	_col_n_shields = 0
	_col_n_cyl_end = 0
	var n_floats := data.size()
	if n_floats < COLLIDER_STRIDE:
		return

	var n_records := int(n_floats / COLLIDER_STRIDE)
	var tmp_count := 0
	for rec in n_records:
		if tmp_count >= MAX_SCENE_COLLIDERS:
			break
		var off := rec * COLLIDER_STRIDE
		var raw_t := data[off + 0]
		if not is_finite(raw_t) or raw_t < 0.5 or raw_t > 3.5:
			continue
		var ctype := int(round(raw_t))

		if ctype == 1:
			var cx := _sanf(data[off + 1], 0.0)
			var y_min := _sanf(data[off + 2], 0.0)
			var cz := _sanf(data[off + 3], 0.0)
			var y_max := _sanf(data[off + 4], y_min + 1.0)
			if y_max < y_min:
				var t_swap := y_min
				y_min = y_max
				y_max = t_swap
			if y_max - y_min < 0.05:
				y_max = y_min + 0.05
			var rad := clampf(_sanf(data[off + 5], 0.5), 0.05, 8.0)
			var rest := clampf(_sanf(data[off + 6], 0.5), 0.0, 0.98)
			var flags := _sanf(data[off + 7], 0.0)
			_tmp_col_type[tmp_count] = 1
			_tmp_col_a[tmp_count] = cx
			_tmp_col_b[tmp_count] = y_min
			_tmp_col_c[tmp_count] = cz
			_tmp_col_d[tmp_count] = y_max
			_tmp_col_e[tmp_count] = rad
			_tmp_col_f[tmp_count] = rest
			_tmp_col_g[tmp_count] = flags
			tmp_count += 1
		elif ctype == 2:
			var cx := _sanf(data[off + 1], 0.0)
			var cy := _sanf(data[off + 2], 0.0)
			var cz := _sanf(data[off + 3], 0.0)
			var nx_r := data[off + 4]
			var ny_r := data[off + 5]
			var nz_r := data[off + 6]
			if not is_finite(nx_r + ny_r + nz_r):
				continue
			var n2 := nx_r * nx_r + ny_r * ny_r + nz_r * nz_r
			if not is_finite(n2) or n2 < 1e-10:
				continue
			var inv_n := 1.0 / sqrt(n2)
			var rad := clampf(_sanf(data[off + 7], 0.48), 0.1, 4.0)
			_tmp_col_type[tmp_count] = 2
			_tmp_col_a[tmp_count] = cx
			_tmp_col_b[tmp_count] = cy
			_tmp_col_c[tmp_count] = cz
			_tmp_col_d[tmp_count] = nx_r * inv_n
			_tmp_col_e[tmp_count] = ny_r * inv_n
			_tmp_col_f[tmp_count] = nz_r * inv_n
			_tmp_col_g[tmp_count] = rad
			tmp_count += 1
		elif ctype == 3:
			var cx := _sanf(data[off + 1], 0.0)
			var floor_y := _sanf(data[off + 2], 0.0)
			var cz := _sanf(data[off + 3], 0.0)
			var max_h := clampf(_sanf(data[off + 4], 2.5), 0.05, 100.0)
			var inner_r := clampf(_sanf(data[off + 5], 28.0), 0.5, 500.0)
			var rest := clampf(_sanf(data[off + 6], 0.45), 0.0, 0.98)
			_tmp_col_type[tmp_count] = 3
			_tmp_col_a[tmp_count] = cx
			_tmp_col_b[tmp_count] = floor_y
			_tmp_col_c[tmp_count] = cz
			_tmp_col_d[tmp_count] = max_h
			_tmp_col_e[tmp_count] = inner_r
			_tmp_col_f[tmp_count] = rest
			_tmp_col_g[tmp_count] = 0.0
			tmp_count += 1

	# Order deterministically: Type 2 (Shields) -> Type 1 (Capsules/Cylinders) -> Type 3 (Outer Curbs)
	for want in [2, 1, 3]:
		for i in tmp_count:
			if _tmp_col_type[i] == want:
				var ci := _collider_count
				_col_type[ci] = want
				_col_a[ci] = _tmp_col_a[i]
				_col_b[ci] = _tmp_col_b[i]
				_col_c[ci] = _tmp_col_c[i]
				_col_d[ci] = _tmp_col_d[i]
				_col_e[ci] = _tmp_col_e[i]
				_col_f[ci] = _tmp_col_f[i]
				_col_g[ci] = _tmp_col_g[i]
				if want == 2:
					var rad := _col_g[ci]
					_col_rad2[ci] = rad * rad
					var pad := rad + 0.13
					_col_xmin[ci] = _col_a[ci] - pad
					_col_xmax[ci] = _col_a[ci] + pad
					_col_ylo_p[ci] = _col_b[ci] - pad
					_col_yhi_p[ci] = _col_b[ci] + pad
					_col_zmin[ci] = _col_c[ci] - pad
					_col_zmax[ci] = _col_c[ci] + pad
					var infl := rad + 0.75
					_col_infl_r[ci] = infl
					_col_infl_r2[ci] = infl * infl
					var apad := infl + 1.15
					_col_axmin[ci] = _col_a[ci] - apad
					_col_axmax[ci] = _col_a[ci] + apad
					_col_azmin[ci] = _col_c[ci] - apad
					_col_azmax[ci] = _col_c[ci] + apad
					var nx := _col_d[ci]; var ny := _col_e[ci]; var nz := _col_f[ci]
					var rx: float = 0.0; var ry: float = 1.0; var rz: float = 0.0
					if absf(ny) >= 0.92:
						rx = 1.0; ry = 0.0; rz = 0.0
					var tx_x := ry * nz - rz * ny
					var tx_y := rz * nx - rx * nz
					var tx_z := rx * ny - ry * nx
					var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
					if tx2 > 1e-10:
						var inv_tx := 1.0 / sqrt(tx2)
						tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
					else:
						tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
					_col_tx_x[ci] = tx_x; _col_tx_y[ci] = tx_y; _col_tx_z[ci] = tx_z
					_col_tz_x[ci] = tx_y * nz - tx_z * ny
					_col_tz_y[ci] = tx_z * nx - tx_x * nz
					_col_tz_z[ci] = tx_x * ny - tx_y * nx
				elif want == 1:
					var rad := _col_e[ci]
					_col_rad2[ci] = rad * rad
					var sr := rad + 0.03
					_col_surf_r[ci] = sr
					_col_surf_r2[ci] = sr * sr
					_col_xmin[ci] = _col_a[ci] - rad
					_col_xmax[ci] = _col_a[ci] + rad
					_col_zmin[ci] = _col_c[ci] - rad
					_col_zmax[ci] = _col_c[ci] + rad
					_col_ylo_p[ci] = _col_b[ci] - 0.05
					_col_yhi_p[ci] = _col_d[ci] + 0.05
					var infl := rad + 0.85
					_col_infl_r[ci] = infl
					_col_infl_r2[ci] = infl * infl
					_col_axmin[ci] = _col_a[ci] - infl
					_col_axmax[ci] = _col_a[ci] + infl
					_col_azmin[ci] = _col_c[ci] - infl
					_col_azmax[ci] = _col_c[ci] + infl
					_col_mid_y[ci] = clampf(0.5 * (_col_b[ci] + _col_d[ci]), 0.6, 2.2)
				else:
					var ir := _col_e[ci]
					_col_rad2[ci] = ir * ir
					_col_ymax_curb[ci] = _col_b[ci] + _col_d[ci]
				_collider_count = ci + 1
		if want == 2:
			_col_n_shields = _collider_count
		elif want == 1:
			_col_n_cyl_end = _collider_count

func active_count() -> int:
	return _inst_count

func is_instance_done(handle: int) -> bool:
	return not _handle_to_slot.has(handle)

# =========================================================================
# Lazy per-instance-per-layer precomputed time-invariant particle cache
# =========================================================================

static func _build_particle_cache(ld: LayerData, fx_seed: int, is_solid: bool) -> LayerParticleCache:
	var count := ld.count
	var cache := LayerParticleCache.new()
	var t_pack := PackedVector4Array()
	var p_init := PackedVector3Array()
	var v_init := PackedVector3Array()
	var r_pack := PackedVector4Array()
	var vis_pack := PackedVector4Array()
	t_pack.resize(count)
	p_init.resize(count)
	v_init.resize(count)
	r_pack.resize(count)
	vis_pack.resize(count)

	var u_ls: int = (fx_seed ^ ld.lseed_base) & 0xFFFFFFFF
	u_ls = u_ls ^ (u_ls >> 16)
	u_ls = (u_ls * 0x7feb352d) & 0xFFFFFFFF
	u_ls = u_ls ^ (u_ls >> 15)
	u_ls = ((u_ls * 0x046ca68b) + ((u_ls & 1) << 31)) & 0xFFFFFFFF
	var lseed: int = u_ls ^ (u_ls >> 16)

	var emit_mode := ld.emit_mode
	var p0x := ld.p0x; var p0y := ld.p0y; var p0z := ld.p0z
	var dpx := ld.dpx; var dpy := ld.dpy; var dpz := ld.dpz
	var base_py := ld.base_py
	var origin_y := base_py - p0y
	var spread := ld.spread
	var speed := ld.spd
	var swirl := ld.swirl
	var arc_span := ld.arc_span
	var span_len := ld.span_len
	var dir_x := ld.dir_x; var dir_y := ld.dir_y; var dir_z := ld.dir_z
	var ptx_x := ld.ptx_x; var ptx_y := ld.ptx_y; var ptx_z := ld.ptx_z
	var ptz_x := ld.ptz_x; var ptz_y := ld.ptz_y; var ptz_z := ld.ptz_z
	var life_min := ld.life_min
	var life_diff := ld.life_max - life_min
	var layer_dur := ld.layer_dur
	var inv_count := ld.inv_count
	var seamless_loop := ld.seamless_loop
	var is_stream := ld.is_stream
	var min_s0_xz := ld.min_s0_xz
	var rain_y_lo := ld.rain_y_lo
	var rain_y_span := ld.rain_y_span
	var r0z := ld.r0z

	var step_mul: int = 73 if is_solid else 97
	var step_add: int = 13 if is_solid else 11
	var d2_add: int = 31 if is_solid else 37
	var d3_add: int = 59 if is_solid else 71
	var d4_add: int = 83 if is_solid else 109
	var d5_add: int = 101 if is_solid else 149
	var d6_add: int = 127 if is_solid else 193

	var cone_ang := maxf(0.12, arc_span * 1.15)
	var ring_span_ang := maxf(0.1, arc_span) * _TWO_PI
	var orbit_span_h := maxf(0.2, span_len) * 0.5
	var cyl_span_h := maxf(0.2, span_len)
	var helix_span_h := maxf(0.2, span_len) * 0.35
	var hx_rain := maxf(0.5, spread)

	var min_u := 1e9
	var max_u := -1e9

	for i in count:
		var u: int = (lseed + i * step_mul + step_add) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h1: int = u ^ (u >> 16)

		u = (h1 + d2_add) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h2: int = u ^ (u >> 16)

		u = (h2 + d3_add) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h3: int = u ^ (u >> 16)

		u = (h3 + d4_add) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h4: int = u ^ (u >> 16)

		u = (h4 + d5_add) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h5: int = u ^ (u >> 16)

		u = (h5 + d6_add) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h6: int = u ^ (u >> 16)

		var r1 := float(h1 & 0x00FFFFFF) * _INV_16M
		var r2 := float(h2 & 0x00FFFFFF) * _INV_16M
		var r3 := float(h3 & 0x00FFFFFF) * _INV_16M
		var r4 := float(h4 & 0x00FFFFFF) * _INV_16M
		var r5 := float(h5 & 0x00FFFFFF) * _INV_16M
		var r6 := float(h6 & 0x00FFFFFF) * _INV_16M

		var sub_life := life_min + life_diff * r6
		var inv_sub := 1.0 / sub_life
		var delay_or_phase0 := 0.0
		var age_scale := sub_life * layer_dur
		var slot3 := 0.0

		if is_solid:
			delay_or_phase0 = (1.0 - sub_life) * r5 * 0.55
			var s_var := 0.70 + 0.60 * r4
			slot3 = clampf(maxf(0.08, 0.22 * min_s0_xz * s_var), 0.08, 0.24)
		elif seamless_loop:
			delay_or_phase0 = float(i) * inv_count + r5 * inv_count * 0.5
			var cycles := maxi(1, int(1.0 / sub_life + 0.5))
			var cycles_f := float(cycles)
			age_scale = layer_dur / cycles_f
			slot3 = cycles_f
		elif is_stream:
			var phase0 := float(i) * inv_count + r5 * inv_count * 0.5
			delay_or_phase0 = phase0 * maxf(0.05, 1.0 - sub_life * 0.35)
		else:
			delay_or_phase0 = r5 * 0.15 * (1.0 - sub_life * 0.5)

		if not seamless_loop:
			if delay_or_phase0 < min_u:
				min_u = delay_or_phase0
			var end_u := delay_or_phase0 + sub_life
			if end_u > max_u:
				max_u = end_u

		var spd := speed * (0.65 + 0.70 * r4)
		var pix := p0x; var piy := base_py; var piz := p0z
		var vix := 0.0; var viy := 0.0; var viz := 0.0

		if emit_mode == SCHEMA.EMIT_ORBIT:
			var rad := maxf(0.25, spread) * (0.70 + 0.55 * r2)
			var omega := swirl if absf(swirl) > 1e-3 else maxf(1.5, spd)
			var incl := (r3 - 0.5) * 0.75
			pix = rad
			piy = rad * incl
			piz = (r3 - 0.5) * orbit_span_h
			vix = omega
			viy = r1 * _TWO_PI
			viz = r4 * _TWO_PI
		elif emit_mode == SCHEMA.EMIT_IMPLODE:
			var z_sph := r1 * 2.0 - 1.0
			var phi_sph := r2 * _TWO_PI
			var r_xy := sqrt(maxf(0.0, 1.0 - z_sph * z_sph))
			var rad := maxf(0.4, spread) * (0.65 + 0.65 * r3)
			pix = r_xy * cos(phi_sph) * rad
			piy = z_sph * rad
			piz = r_xy * sin(phi_sph) * rad
			vix = -pix
			viy = -piy
			viz = -piz
		elif emit_mode == SCHEMA.EMIT_CONE:
			var theta := cone_ang * sqrt(r1)
			var phi := r2 * _TWO_PI
			var st := sin(theta); var ct := cos(theta)
			var sp := sin(phi); var cp := cos(phi)
			var cdx := dir_x * ct + (ptx_x * cp + ptz_x * sp) * st
			var cdy := dir_y * ct + (ptx_y * cp + ptz_y * sp) * st
			var cdz := dir_z * ct + (ptx_z * cp + ptz_z * sp) * st
			var p_off := spread * r3 * 0.35
			pix = p0x + cdx * p_off
			piy = base_py + cdy * p_off
			piz = p0z + cdz * p_off
			vix = cdx * spd; viy = cdy * spd; viz = cdz * spd
		elif emit_mode == SCHEMA.EMIT_RING:
			var phi := ((float(i) + r1 * 0.45) * inv_count) * ring_span_ang
			var rad := maxf(0.15, spread) * (0.82 + 0.34 * r3)
			var sp := sin(phi); var cp := cos(phi)
			pix = p0x + cp * rad
			piy = base_py + (r2 - 0.5) * spread * 0.14
			piz = p0z + sp * rad
			vix = cp * spd; viy = (r3 - 0.25) * spd * 0.35; viz = sp * spd
		elif emit_mode == SCHEMA.EMIT_CYLINDER:
			var rad := maxf(0.1, spread) * sqrt(r1)
			var phi := r2 * _TWO_PI
			var sp := sin(phi); var cp := cos(phi)
			pix = p0x + cp * rad
			piy = base_py + r3 * cyl_span_h
			piz = p0z + sp * rad
			vix = dir_x * spd + cp * spd * 0.22
			viy = dir_y * spd
			viz = dir_z * spd + sp * spd * 0.22
		elif emit_mode == SCHEMA.EMIT_HELIX:
			var phi := float(i) * 2.3999632 + r1 * 0.5
			var rad := maxf(0.15, spread) * (0.72 + 0.50 * r2)
			var sp := sin(phi); var cp := cos(phi)
			pix = p0x + cp * rad
			piy = base_py + r3 * helix_span_h
			piz = p0z + sp * rad
			vix = -sp * spd * 0.35; viy = spd; viz = cp * spd * 0.35
		elif emit_mode == SCHEMA.EMIT_BOX_RAIN:
			pix = p0x + (r1 - 0.5) * 2.0 * hx_rain
			piy = rain_y_lo + r2 * rain_y_span
			piz = p0z + (r3 - 0.5) * 2.0 * hx_rain
			vix = dir_x * spd; viy = dir_y * spd; viz = dir_z * spd
		elif emit_mode == SCHEMA.EMIT_LINE:
			var z_sph := r1 * 2.0 - 1.0
			var phi_sph := r2 * _TWO_PI
			var r_xy := sqrt(maxf(0.0, 1.0 - z_sph * z_sph))
			var ux := r_xy * cos(phi_sph); var uy := z_sph; var uz := r_xy * sin(phi_sph)
			var jx := (r2 - 0.5) * spread * 0.5
			var jz := (r3 - 0.5) * spread * 0.5
			pix = p0x + dpx * r1 + ptx_x * jx + ptz_x * jz
			piy = p0y + dpy * r1 + origin_y + ptx_y * jx + ptz_y * jz
			piz = p0z + dpz * r1 + ptx_z * jx + ptz_z * jz
			vix = dir_x * (spd * 0.45) + ux * (spd * 0.55)
			viy = dir_y * (spd * 0.45) + uy * (spd * 0.55)
			viz = dir_z * (spd * 0.45) + uz * (spd * 0.55)
		else:
			var z_sph := r1 * 2.0 - 1.0
			var phi_sph := r2 * _TWO_PI
			var r_xy := sqrt(maxf(0.0, 1.0 - z_sph * z_sph))
			var ux := r_xy * cos(phi_sph); var uy := z_sph; var uz := r_xy * sin(phi_sph)
			var r_rad := spread * sqrt(r3)
			pix = p0x + ux * r_rad
			piy = base_py + uy * r_rad
			piz = p0z + uz * r_rad
			vix = ux * spd; viy = uy * spd; viz = uz * spd

		t_pack[i] = Vector4(inv_sub, delay_or_phase0, age_scale, slot3)
		p_init[i] = Vector3(pix, piy, piz)
		v_init[i] = Vector3(vix, viy, viz)
		r_pack[i] = Vector4(r1, r2, r3, r4)
		var r2_tau := r2 * _TWO_PI
		if is_solid:
			vis_pack[i] = Vector4(
				0.70 + 0.60 * r4,
				r1 * _TWO_PI,
				r2_tau,
				(3.2 + 4.8 * r3) * (1.0 if r1 > 0.5 else -1.0)
			)
		else:
			vis_pack[i] = Vector4(
				0.72 + 0.56 * r4,
				r0z + r2_tau,
				(r3 - 0.5) * 2.2,
				r2_tau
			)

	cache.min_u = 0.0 if seamless_loop else min_u
	cache.max_u = 1.0 if seamless_loop else max_u
	cache.t_pack = t_pack
	cache.p_init = p_init
	cache.v_init = v_init
	cache.r_pack = r_pack
	cache.vis_pack = vis_pack
	return cache

static func _build_bounce_cache(cache: LayerParticleCache, ld: LayerData, is_solid: bool) -> void:
	cache.bounce_ready = true
	var count := ld.count
	var b_t0 := PackedFloat32Array()
	var b_seg_cnt := PackedByteArray()
	var b_seg_t := PackedVector4Array()
	var b_seg_p := PackedVector3Array()
	var b_seg_v := PackedVector3Array()
	b_t0.resize(count)
	b_seg_cnt.resize(count)
	b_seg_t.resize(count * 4)
	b_seg_p.resize(count * 4)
	b_seg_v.resize(count * 4)

	var t_pack := cache.t_pack
	var p_init := cache.p_init
	var v_init := cache.v_init
	var r_pack := cache.r_pack
	var grav := ld.grav
	var drag := ld.drag
	var inv_drag := ld.inv_drag
	var has_drag := ld.has_drag
	var p0x := ld.p0x; var p0z := ld.p0z
	var restitution := 0.42 if is_solid else ld.restitution
	var friction := 0.50 if is_solid else ld.friction
	var yaw_scatter := 0.14 if is_solid else ld.yaw_scatter
	var is_fluid := false if is_solid else ld.is_fluid
	var any_hit := false

	for i in count:
		var tp := t_pack[i]
		var max_age := tp.z
		var floor_y := tp.w if is_solid else ld.floor_y
		var pi := p_init[i]
		var vi := v_init[i]
		var rp := cache.r_pack[i]
		var pcx := pi.x; var pcy := pi.y; var pcz := pi.z
		var vcx := vi.x; var vcy := vi.y; var vcz := vi.z
		var lifted_init := false
		if pcy < floor_y:
			pcy = floor_y
			lifted_init = true

		var base := i << 2

		if is_fluid:
			var dint: float; var gdisp: float
			if max_age <= 0.0:
				dint = 0.0; gdisp = 0.0
			elif has_drag:
				var x := drag * max_age
				if x < 0.15:
					dint = max_age * (1.0 - x * (0.5 - x * (0.16666666666666666 - x * (0.041666666666666664 - x * 0.008333333333333333))))
					gdisp = 0.5 * max_age * max_age * (1.0 - x * (0.3333333333333333 - x * (0.08333333333333333 - x * (0.016666666666666666 - x * 0.002777777777777778))))
				else:
					var e := 0.0 if x >= 16.0 else exp(-x)
					dint = (1.0 - e) * inv_drag
					gdisp = (max_age - dint) * inv_drag
			else:
				dint = max_age; gdisp = 0.5 * max_age * max_age

			var pey := pcy + vcy * dint + grav * gdisp
			var will_hit := (pey < floor_y) or (pcy <= floor_y + 1e-5 and vcy < -0.02)
			var search_hi := max_age
			var y_hi_hint := pey - floor_y
			if not will_hit and grav > 1e-5 and vcy < -1e-4:
				var t_min := (log(1.0 + (drag * (-vcy)) / grav) * inv_drag) if has_drag else (-vcy / grav)
				if is_finite(t_min) and t_min > 0.0 and t_min < max_age:
					var dintm: float; var gdism: float
					if has_drag:
						var xm := drag * t_min
						if xm < 0.15:
							dintm = t_min * (1.0 - xm * (0.5 - xm * (0.16666666666666666 - xm * (0.041666666666666664 - xm * 0.008333333333333333))))
							gdism = 0.5 * t_min * t_min * (1.0 - xm * (0.3333333333333333 - xm * (0.08333333333333333 - xm * (0.016666666666666666 - xm * 0.002777777777777778))))
						else:
							var em := 0.0 if xm >= 16.0 else exp(-xm)
							dintm = (1.0 - em) * inv_drag
							gdism = (t_min - dintm) * inv_drag
					else:
						dintm = t_min; gdism = 0.5 * t_min * t_min
					var pm_y := pcy + vcy * dintm + grav * gdism
					if pm_y < floor_y:
						will_hit = true
						search_hi = t_min
						y_hi_hint = pm_y - floor_y

			if will_hit:
				any_hit = true
				var t_hit := _solve_floor_hit_time(pcy - floor_y, vcy, grav, drag, inv_drag, search_hi, y_hi_hint, 4)
				if t_hit > 0.0:
					var dinth: float; var gdish: float; var eh: float
					if has_drag:
						var xh := drag * t_hit
						if xh < 0.15:
							dinth = t_hit * (1.0 - xh * (0.5 - xh * (0.16666666666666666 - xh * (0.041666666666666664 - xh * 0.008333333333333333))))
							gdish = 0.5 * t_hit * t_hit * (1.0 - xh * (0.3333333333333333 - xh * (0.08333333333333333 - xh * (0.016666666666666666 - xh * 0.002777777777777778))))
							eh = 1.0 - xh * (1.0 - xh * (0.5 - xh * (0.16666666666666666 - xh * (0.041666666666666664 - xh * 0.008333333333333333))))
						else:
							eh = 0.0 if xh >= 16.0 else exp(-xh)
							dinth = (1.0 - eh) * inv_drag
							gdish = (t_hit - dinth) * inv_drag
					else:
						dinth = t_hit; gdish = 0.5 * t_hit * t_hit; eh = 1.0
					pcx += vcx * dinth; pcz += vcz * dinth
					vcx *= eh; vcy = vcy * eh + grav * dinth; vcz *= eh
				var v_down := maxf(0.0, -vcy)
				var dx := pcx - p0x; var dz := pcz - p0z
				var r2_xz := dx * dx + dz * dz
				var rx := 1.0; var rz := 0.0
				if r2_xz > 1e-6:
					var inv_r := 1.0 / sqrt(r2_xz)
					rx = dx * inv_r; rz = dz * inv_r
				else:
					rx = cos(rp.y * _TWO_PI); rz = sin(rp.y * _TWO_PI)
				var jet_boost := v_down * (0.68 + 0.24 * rp.z)
				var vx0 := vcx * 0.78 + rx * jet_boost
				var vz0 := vcz * 0.78 + rz * jet_boost
				var d_jet := maxf(drag, 1.35) + 0.65
				var rollup_amp := minf(0.85, 0.14 + v_down * 0.12) * (0.65 + 0.70 * rp.w)
				b_seg_cnt[i] = 255
				b_t0[i] = -1.0 if lifted_init else t_hit
				b_seg_p[base] = Vector3(pcx, floor_y, pcz)
				b_seg_v[base] = Vector3(vx0, rollup_amp, vz0)
				b_seg_t[base] = Vector4(t_hit, d_jet, 1.0 / d_jet, rp.x * _TWO_PI)
			elif lifted_init:
				any_hit = true
				b_seg_cnt[i] = 0
				b_t0[i] = -1.0
			else:
				b_seg_cnt[i] = 0
				b_t0[i] = 1e9
			continue

		# Rigid / Ballistic Multi-Bounce Timeline (up to 3 bounces + Coulomb floor skidding)
		var t_cur := 0.0
		var bcount := 0
		for b in 4:
			var rem := max_age - t_cur
			if rem <= 1e-5:
				break
			var dint: float; var gdisp: float
			if has_drag:
				var x := drag * rem
				if x < 0.15:
					dint = rem * (1.0 - x * (0.5 - x * (0.16666666666666666 - x * (0.041666666666666664 - x * 0.008333333333333333))))
					gdisp = 0.5 * rem * rem * (1.0 - x * (0.3333333333333333 - x * (0.08333333333333333 - x * (0.016666666666666666 - x * 0.002777777777777778))))
				else:
					var e := 0.0 if x >= 16.0 else exp(-x)
					dint = (1.0 - e) * inv_drag
					gdisp = (rem - dint) * inv_drag
			else:
				dint = rem; gdisp = 0.5 * rem * rem

			var pey := pcy + vcy * dint + grav * gdisp
			var will_hit := (pey < floor_y) or (pcy <= floor_y + 1e-5 and vcy < -0.02)
			var search_hi := rem
			var y_hi_hint := pey - floor_y
			if not will_hit and grav > 1e-5 and vcy < -1e-4:
				var t_min := (log(1.0 + (drag * (-vcy)) / grav) * inv_drag) if has_drag else (-vcy / grav)
				if is_finite(t_min) and t_min > 0.0 and t_min < rem:
					var dintm: float; var gdism: float
					if has_drag:
						var xm := drag * t_min
						if xm < 0.15:
							dintm = t_min * (1.0 - xm * (0.5 - xm * (0.16666666666666666 - xm * (0.041666666666666664 - xm * 0.008333333333333333))))
							gdism = 0.5 * t_min * t_min * (1.0 - xm * (0.3333333333333333 - xm * (0.08333333333333333 - xm * (0.016666666666666666 - xm * 0.002777777777777778))))
						else:
							var em := 0.0 if xm >= 16.0 else exp(-xm)
							dintm = (1.0 - em) * inv_drag
							gdism = (t_min - dintm) * inv_drag
					else:
						dintm = t_min; gdism = 0.5 * t_min * t_min
					var pm_y := pcy + vcy * dintm + grav * gdism
					if pm_y < floor_y:
						will_hit = true
						search_hi = t_min
						y_hi_hint = pm_y - floor_y

			if not will_hit:
				break

			var t_hit := _solve_floor_hit_time(pcy - floor_y, vcy, grav, drag, inv_drag, search_hi, y_hi_hint, 4)
			if t_hit > 0.0:
				var dinth: float; var gdish: float; var eh: float
				if has_drag:
					var xh := drag * t_hit
					if xh < 0.15:
						dinth = t_hit * (1.0 - xh * (0.5 - xh * (0.16666666666666666 - xh * (0.041666666666666664 - xh * 0.008333333333333333))))
						gdish = 0.5 * t_hit * t_hit * (1.0 - xh * (0.3333333333333333 - xh * (0.08333333333333333 - xh * (0.016666666666666666 - xh * 0.002777777777777778))))
						eh = 1.0 - xh * (1.0 - xh * (0.5 - xh * (0.16666666666666666 - xh * (0.041666666666666664 - xh * 0.008333333333333333))))
					else:
						eh = 0.0 if xh >= 16.0 else exp(-xh)
						dinth = (1.0 - eh) * inv_drag
						gdish = (t_hit - dinth) * inv_drag
				else:
					dinth = t_hit; gdish = 0.5 * t_hit * t_hit; eh = 1.0
				pcx += vcx * dinth; pcz += vcz * dinth
				vcx *= eh; vcy = vcy * eh + grav * dinth; vcz *= eh
			pcy = floor_y
			t_cur += t_hit
			bcount += 1

			var impact_vy := maxf(0.0, -vcy)
			var new_vy := impact_vy * restitution
			var tang_keep := 1.0 - friction
			vcx *= tang_keep; vcz *= tang_keep

			if yaw_scatter > 1e-4:
				var jb := ((rp.y - 0.5) if (b & 1) == 0 else (rp.z - 0.5)) * 2.0
				var ang_def := jb * yaw_scatter
				var sd := sin(ang_def); var cd := cos(ang_def)
				var nvx := vcx * cd - vcz * sd
				var nvz := vcx * sd + vcz * cd
				vcx = nvx; vcz = nvz

			var seg_idx := base + bcount - 1
			b_seg_p[seg_idx] = Vector3(pcx, floor_y, pcz)
			if b == 3 or new_vy < 0.35:
				var vh2 := vcx * vcx + vcz * vcz
				if vh2 > 1e-8:
					var vh := sqrt(vh2)
					var inv_vh := 1.0 / vh
					var g_mag := maxf(4.0, -grav)
					var a_fric := (0.35 + friction * 1.40) * g_mag
					b_seg_v[seg_idx] = Vector3(vcx * inv_vh, vh, vcz * inv_vh)
					b_seg_t[seg_idx] = Vector4(t_cur, vh / a_fric, a_fric, -float(bcount))
				else:
					b_seg_v[seg_idx] = Vector3.ZERO
					b_seg_t[seg_idx] = Vector4(t_cur, 0.0, 1.0, -float(bcount))
				break
			vcy = new_vy
			b_seg_v[seg_idx] = Vector3(vcx, vcy, vcz)
			b_seg_t[seg_idx] = Vector4(t_cur, 0.0, 0.0, float(bcount))

		if bcount > 0:
			any_hit = true
			b_seg_cnt[i] = bcount
			b_t0[i] = -1.0 if lifted_init else b_seg_t[base].x
		elif lifted_init:
			any_hit = true
			b_seg_cnt[i] = 0
			b_t0[i] = -1.0
		else:
			b_seg_cnt[i] = 0
			b_t0[i] = 1e9

	cache.bounce_has_any = any_hit
	if any_hit:
		cache.b_t0 = b_t0
		cache.b_seg_cnt = b_seg_cnt
		cache.b_seg_t = b_seg_t
		cache.b_seg_p = b_seg_p
		cache.b_seg_v = b_seg_v

static func _build_simple_cache(ld: LayerData, fx_seed: int) -> SimpleLayerCache:
	var count := ld.count
	var sc := SimpleLayerCache.new()
	var va := PackedVector3Array()
	var vb := PackedVector4Array()
	va.resize(count)
	vb.resize(count)

	var u_ls: int = (fx_seed ^ ld.lseed_base) & 0xFFFFFFFF
	u_ls = u_ls ^ (u_ls >> 16)
	u_ls = (u_ls * 0x7feb352d) & 0xFFFFFFFF
	u_ls = u_ls ^ (u_ls >> 15)
	u_ls = ((u_ls * 0x046ca68b) + ((u_ls & 1) << 31)) & 0xFFFFFFFF
	var lseed: int = u_ls ^ (u_ls >> 16)

	var kind := ld.kind
	var m_i := 37; var d2 := 17; var d3 := 53
	if kind == SCHEMA.KIND_SHELL:
		m_i = 41; d2 = 29; d3 = 61
	elif kind == SCHEMA.KIND_BEAM:
		m_i = 47; d2 = 23; d3 = 67
	elif kind == SCHEMA.KIND_DECAL:
		m_i = 59; d2 = 19; d3 = 43

	var spread := ld.spread
	var inv_nm1 := ld.inv_nm1
	var inv_count := ld.inv_count
	var rad_beam_base := maxf(0.15, spread)

	for i in count:
		var u: int = (lseed + i * m_i) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h1: int = u ^ (u >> 16)

		u = (h1 + d2) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h2: int = u ^ (u >> 16)

		u = (h2 + d3) & 0xFFFFFFFF
		u = u ^ (u >> 16); u = (u * 0x7feb352d) & 0xFFFFFFFF; u = u ^ (u >> 15)
		u = ((u * 0x046ca68b) + ((u & 1) << 31)) & 0xFFFFFFFF
		var h3: int = u ^ (u >> 16)

		var r1 := float(h1 & 0x00FFFFFF) * _INV_16M
		var r2 := float(h2 & 0x00FFFFFF) * _INV_16M
		var r3 := float(h3 & 0x00FFFFFF) * _INV_16M

		if kind == SCHEMA.KIND_RIBBON:
			va[i] = Vector3(r1, r2, r3)
			vb[i] = Vector4(float(i) * inv_nm1 - 0.5, 0.84 + 0.32 * r3, 0.0, 0.0)
		elif kind == SCHEMA.KIND_SHELL:
			var phi := r1 * _TWO_PI
			var rad := spread * sqrt(r2)
			va[i] = Vector3(cos(phi) * rad, (r3 - 0.5) * spread * 0.6, sin(phi) * rad)
			vb[i] = Vector4(0.65 + 0.55 * (float(i + 1) * inv_count), phi, r2 * 0.6, r3 * 0.6)
		elif kind == SCHEMA.KIND_BEAM:
			var phi := (float(i) * inv_count) * _TWO_PI + r1 * 0.4
			var rad := rad_beam_base * (0.4 + 0.6 * r2)
			va[i] = Vector3(cos(phi) * rad, sin(phi) * rad, 0.70 + 0.55 * r3)
			vb[i] = Vector4(phi, 0.0, 0.0, 0.0)
		elif kind == SCHEMA.KIND_DECAL:
			var phi := r1 * _TWO_PI
			var rad := spread * sqrt(r2)
			va[i] = Vector3(cos(phi) * rad, float(i) * 0.002, sin(phi) * rad)
			vb[i] = Vector4(0.72 + 0.56 * r3, phi, 0.0, 0.0)
	sc.a = va
	sc.b = vb
	return sc

# =========================================================================
# Main simulation & MultiMesh packing entry points
# =========================================================================

func step_and_pack(
	dt: float,
	cam_x: float,
	cam_y: float,
	cam_z: float,
	b0: PackedFloat32Array,
	b1: PackedFloat32Array,
	b2: PackedFloat32Array,
	b3: PackedFloat32Array,
	b4: PackedFloat32Array,
	b5: PackedFloat32Array,
	b6: PackedFloat32Array,
	lights: PackedFloat32Array,
	counts: PackedInt32Array
) -> int:
	var n0 := int(b0.size() / SCHEMA.INSTANCE_STRIDE) * 5
	var n1 := int(b1.size() / SCHEMA.INSTANCE_STRIDE) * 5
	var n2 := int(b2.size() / SCHEMA.INSTANCE_STRIDE) * 5
	var n3 := int(b3.size() / SCHEMA.INSTANCE_STRIDE) * 5
	var n4 := int(b4.size() / SCHEMA.INSTANCE_STRIDE) * 5
	var n5 := int(b5.size() / SCHEMA.INSTANCE_STRIDE) * 5
	var n6 := int(b6.size() / SCHEMA.INSTANCE_STRIDE) * 5
	if _compat_v0.size() != n0: _compat_v0.resize(n0)
	if _compat_v1.size() != n1: _compat_v1.resize(n1)
	if _compat_v2.size() != n2: _compat_v2.resize(n2)
	if _compat_v3.size() != n3: _compat_v3.resize(n3)
	if _compat_v4.size() != n4: _compat_v4.resize(n4)
	if _compat_v5.size() != n5: _compat_v5.resize(n5)
	if _compat_v6.size() != n6: _compat_v6.resize(n6)

	var total := step_and_pack_v4(
		dt, cam_x, cam_y, cam_z,
		_compat_v0, _compat_v1, _compat_v2, _compat_v3, _compat_v4, _compat_v5, _compat_v6,
		lights, counts
	)
	var c0 := counts[0]
	if c0 > 0: _copy_v4_to_f32(_compat_v0, b0, c0)
	var c1 := counts[1]
	if c1 > 0: _copy_v4_to_f32(_compat_v1, b1, c1)
	var c2 := counts[2]
	if c2 > 0: _copy_v4_to_f32(_compat_v2, b2, c2)
	var c3 := counts[3]
	if c3 > 0: _copy_v4_to_f32(_compat_v3, b3, c3)
	var c4 := counts[4]
	if c4 > 0: _copy_v4_to_f32(_compat_v4, b4, c4)
	var c5 := counts[5]
	if c5 > 0: _copy_v4_to_f32(_compat_v5, b5, c5)
	var c6 := counts[6]
	if c6 > 0: _copy_v4_to_f32(_compat_v6, b6, c6)
	return total

static func _copy_v4_to_f32(src: PackedVector4Array, dst: PackedFloat32Array, count: int) -> void:
	var f := src.slice(0, count * 5).to_byte_array().to_float32_array()
	var n := mini(f.size(), dst.size())
	for i in n:
		dst[i] = f[i]

func step_and_pack_v4(
	dt: float,
	cam_x: float,
	cam_y: float,
	cam_z: float,
	b0: PackedVector4Array,
	b1: PackedVector4Array,
	b2: PackedVector4Array,
	b3: PackedVector4Array,
	b4: PackedVector4Array,
	b5: PackedVector4Array,
	b6: PackedVector4Array,
	lights: PackedFloat32Array,
	counts: PackedInt32Array
) -> int:
	var dt_s := _sanf(dt, 0.0)
	var cap0: int = int(b0.size() / 5)
	var cap1: int = int(b1.size() / 5)
	var cap2: int = int(b2.size() / 5)
	var cap3: int = int(b3.size() / 5)
	var cap4: int = int(b4.size() / 5)
	var cap5: int = int(b5.size() / 5)
	var cap6: int = int(b6.size() / 5)
	var c0 := 0; var c1 := 0; var c2 := 0; var c3 := 0; var c4 := 0; var c5 := 0; var c6 := 0
	var n0 := 0; var n1 := 0; var n2 := 0; var n3 := 0; var n4 := 0; var n5 := 0; var n6 := 0

	var light_count := 0
	var max_shake := 0.0
	var cam_v := Vector3(_sanf(cam_x), _sanf(cam_y), _sanf(cam_z))
	var expired_n := 0
	var use_intel_global := _intel_enabled
	var has_colliders := _collider_count > 0
	var curl_va := _curl_va
	var curl_vb := _curl_vb
	var curl_vc := _curl_vc

	for slot in _inst_count:
		var rid := _inst_rid[slot]
		var rec: RecipeData = _recipes_fast[rid] if (rid >= 0 and rid < _recipes_fast.size()) else _recipes_extra.get(rid, null)
		if rec == null:
			if expired_n >= _expired_handles.size():
				_expired_handles.append(_inst_handle[slot])
			else:
				_expired_handles[expired_n] = _inst_handle[slot]
			expired_n += 1
			continue

		var dur := rec.dur
		var is_loop := rec.is_loop
		var t := _inst_t[slot]
		var playing := _inst_playing[slot] != 0
		if playing and dt_s > 0.0:
			t += dt_s * _inst_speed[slot]
			_inst_t[slot] = t

		var t_eval := t
		if is_loop:
			t_eval = fposmod(t, dur)
			if playing:
				_inst_t[slot] = t_eval
		else:
			if t >= dur:
				if expired_n >= _expired_handles.size():
					_expired_handles.append(_inst_handle[slot])
				else:
					_expired_handles[expired_n] = _inst_handle[slot]
				expired_n += 1
				continue
			if t < 0.0:
				continue

		var norm_t := clampf(t_eval * rec.inv_dur, 0.0, 1.0)
		var shake := rec.shake
		if shake > 0.0:
			var s_val := 0.0
			var hit_time := rec.hit_time
			if hit_time >= 0.0:
				var dt_h := t_eval - hit_time
				if dt_h >= -1e-6 and dt_h < 0.45:
					s_val = shake * exp(-maxf(0.0, dt_h) * 8.0)
			else:
				s_val = shake * _alpha_env(norm_t, 0.08, 0.65)
			if s_val > max_shake:
				max_shake = s_val

		var ip := _inst_pos[slot]
		var ipx := ip.x; var ipy := ip.y; var ipz := ip.z
		var yaw := _inst_yaw[slot]
		var cy := _inst_cy[slot]
		var sy := _inst_sy[slot]
		var rot_b: Basis = _inst_rot[slot]
		var total_scale := _inst_scale[slot] * rec.recipe_scale
		var xform: Transform3D
		if _inst_xf_scale[slot] == total_scale:
			xform = _inst_xf[slot]
		else:
			var cy_s := cy * total_scale
			var sy_s := sy * total_scale
			xform = Transform3D(Basis(Vector3(cy_s, 0.0, -sy_s), Vector3(0.0, total_scale, 0.0), Vector3(sy_s, 0.0, cy_s)), ip)
			_inst_xf[slot] = xform
			_inst_xf_scale[slot] = total_scale
		var fx_seed := _inst_seed[slot]
		var pal_ovr := _inst_pal[slot]
		var use_ovr := pal_ovr.size() >= 16
		var origin_y := rec.origin_y
		var layers := rec.layers
		var n_layers := rec.n_layers

		var slot_caches = _inst_caches[slot]
		if _inst_cache_gen[slot] != rec.gen or slot_caches == null:
			slot_caches = []
			slot_caches.resize(n_layers)
			_inst_caches[slot] = slot_caches
			_inst_cache_gen[slot] = rec.gen

		for li in n_layers:
			var ld: LayerData = layers[li]
			var t0 := ld.t0
			var t1 := ld.t1
			if norm_t < t0 or norm_t > t1:
				continue

			var kind := ld.kind
			var u := (norm_t - t0) * ld.inv_dt
			var ease_id := ld.ease_id

			# Fast color resolution (zero allocations)
			var c0_v4: Vector4
			var dc_v4: Vector4
			if use_ovr and ld.c0_idx >= 0:
				var po0 := clampi(ld.c0_idx, 0, 3) * 4
				var po1 := clampi(ld.c1_idx, 0, 3) * 4
				c0_v4 = Vector4(pal_ovr[po0], pal_ovr[po0 + 1], pal_ovr[po0 + 2], pal_ovr[po0 + 3])
				dc_v4 = Vector4(pal_ovr[po1] - c0_v4.x, pal_ovr[po1 + 1] - c0_v4.y, pal_ovr[po1 + 2] - c0_v4.z, pal_ovr[po1 + 3] - c0_v4.w)
			else:
				c0_v4 = ld.c0_v4
				dc_v4 = ld.dc_v4
			var c0a := c0_v4.w
			var dca := dc_v4.w

			# ===============================================================
			# HOTTEST PATH FIRST: KIND_BURST (5) & KIND_STREAM (6)
			# ===============================================================
			if kind == SCHEMA.KIND_BURST or kind == SCHEMA.KIND_STREAM:
				var cache: LayerParticleCache = slot_caches[li]
				if cache == null:
					cache = _build_particle_cache(ld, fx_seed, false)
					slot_caches[li] = cache

				var seamless_loop := ld.seamless_loop
				if not seamless_loop and (u <= cache.min_u or u >= cache.max_u):
					continue

				var is_soft := ld.is_soft
				var tbuf: PackedVector4Array = b1 if is_soft else b0
				var cur_cnt: int = c1 if is_soft else c0
				var cur_cap: int = cap1 if is_soft else cap0
				var cur_need: int = n1 if is_soft else n0
				var o5: int = cur_cnt * 5

				var count := ld.count
				var is_streak := ld.is_streak
				var emit_mode := ld.emit_mode
				var use_intel := use_intel_global
				var use_scene_col := has_colliders and ld.can_scene_col
				var need_vel := is_streak or use_intel or use_scene_col

				var ain_thr := ld.ain_thr
				var aout_thr := ld.aout_thr
				var inv_ain := ld.inv_ain
				var inv_aout := ld.inv_aout
				var drz := ld.drz
				var hdr := ld.hdr
				var style_f := ld.style_f
				var stretch := ld.stretch
				var p0_v3 := ld.p0_v3
				var grav := ld.grav
				var drag := ld.drag
				var inv_drag := ld.inv_drag
				var has_drag := ld.has_drag
				var swirl := ld.swirl
				var has_swirl := ld.has_swirl
				var turb := ld.turb
				var has_turb := ld.has_turb
				var floor_y := ld.floor_y
				var is_box_rain := (emit_mode == SCHEMA.EMIT_BOX_RAIN)
				var can_floor := not is_box_rain
				var grav_neg := grav < -0.05

				var base_wpos := xform * p0_v3 if (is_streak or use_scene_col) else Vector3.ZERO
				var cr_v := Vector3.RIGHT
				var cu_v := Vector3.UP
				if is_streak:
					var tc := cam_v - base_wpos
					var clen := tc.length()
					if clen > 1e-4:
						var cf := tc / clen
						var ru := Vector3.RIGHT if absf(cf.y) >= 0.96 else Vector3.UP
						var rx_v := ru.cross(cf)
						var rl2 := rx_v.length_squared()
						if rl2 > 1e-10:
							cr_v = rx_v / sqrt(rl2)
						cu_v = cf.cross(cr_v)

				var t_pack := cache.t_pack
				var p_init := cache.p_init
				var v_init := cache.v_init
				var vis_pack := cache.vis_pack
				var turb_disp := turb * 0.72
				var td0 := turb_disp * 0.25
				var td1 := turb_disp * 0.75
				var tv0 := turb * 0.85
				var tv1 := turb * 0.65
				var grav_inv_drag := grav * inv_drag
				var half_grav := grav * 0.5
				var ts0_v3 := ld.s0_v3 * total_scale
				var tds_v3 := ld.ds_v3 * total_scale
				var is_iso := ld.is_iso_scale
				var ts0_s := ts0_v3.x
				var tds_s := tds_v3.x
				var has_drz := ld.has_drz
				var has_dc := ld.has_dc or use_ovr
				var has_ds := ld.has_ds

				if emit_mode == SCHEMA.EMIT_ORBIT:
					for i in count:
						var tp := t_pack[i]
						var pu: float
						if seamless_loop:
							var f := u * tp.w + tp.y
							pu = f - floor(f)
							if pu <= 0.0 or pu >= 1.0:
								continue
						else:
							pu = (u - tp.y) * tp.x
							if pu <= 0.0 or pu >= 1.0:
								continue

						var penv := 1.0
						if pu < ain_thr:
							var fi := pu * inv_ain
							penv = fi * fi * (3.0 - 2.0 * fi)
						if pu > aout_thr:
							var fo := (1.0 - pu) * inv_aout
							penv *= fo * fo * (3.0 - 2.0 * fo)
						if penv <= 1e-4:
							continue

						var pue := pu
						if ease_id != 0:
							if ease_id == 1:
								var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p
							elif ease_id == 2:
								var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p * inv_p
							elif ease_id == 3:
								pue = pu * pu
							elif ease_id == 4:
								pue = pu * pu * (3.0 - 2.0 * pu)
							elif ease_id == 5:
								pue = sin(pu * PI)
							elif ease_id == 6:
								var m := pu - 1.0
								var pv := 1.0 + 2.70158 * m * m * m + 1.70158 * m * m
								pue = 0.0 if pv < 0.0 else pv

						var pa := (c0a + dca * pue) * penv
						if not (pa > 1e-4):
							continue

						var age_s := pu * tp.z
						var pi := p_init[i]
						var vi := v_init[i]
						var ang := vi.y + age_s * vi.x
						var sa := sin(ang); var ca := cos(ang)
						var ang_y := ang + vi.z
						var lpos := Vector3(p0_v3.x + ca * pi.x, p0_v3.y + sin(ang_y) * pi.y + pi.z, p0_v3.z + sa * pi.x)
						var lvy := cos(ang_y) * pi.y * vi.x
						if lpos.y < floor_y:
							lpos.y = floor_y
							if lvy < 0.0:
								lvy = 0.0
						var wpos := xform * lpos
						var wvel := Vector3.ZERO
						var hdr_eval := hdr

						if need_vel:
							wvel = rot_b * Vector3(-sa * pi.x * vi.x, lvy, ca * pi.x * vi.x)
							if use_intel:
								var rp := cache.r_pack[i]
								if _apply_particle_intel_fast(
									wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
									pu, age_s, i, count, rp.x, rp.y, rp.z, rp.w, is_soft, 1.0
								):
									wpos = Vector3(_out_px, _out_py, _out_pz)
									wvel = Vector3(_out_vx, _out_vy, _out_vz)
									hdr_eval = hdr * _out_energy_boost
							if use_scene_col:
								var rp := cache.r_pack[i]
								_apply_scene_colliders_fast(
									base_wpos.x, base_wpos.y, base_wpos.z,
									wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
									is_soft, rp.x, rp.y, rp.z
								)
								wpos = Vector3(_out_px, _out_py, _out_pz)
								wvel = Vector3(_out_vx, _out_vy, _out_vz)
							if not wpos.is_finite():
								continue

						cur_need += 1
						if cur_cnt >= cur_cap:
							continue

						var vp := vis_pack[i]
						var sz_v := (ts0_v3 + tds_v3 * pue) * vp.x
						var cr: float; var sr: float
						if is_streak:
							var vmag := wvel.length()
							sz_v.y *= maxf(1.0, stretch * clampf(vmag * 0.32, 0.70, 2.40))
							var vr := wvel.dot(cr_v)
							var vu := wvel.dot(cu_v)
							var v2 := vr * vr + vu * vu
							if v2 > 1e-8:
								var inv_v := 1.0 / sqrt(v2)
								cr = vu * inv_v; sr = -vr * inv_v
							else:
								cr = cos(vp.w); sr = sin(vp.w)
						else:
							var roll := vp.y + drz * pue + vp.z * age_s
							cr = cos(roll); sr = sin(roll)

						var col := c0_v4 + dc_v4 * pue
						col.w = pa
						tbuf[o5]     = Vector4(sz_v.x * cr, -sz_v.y * sr, 0.0,    wpos.x)
						tbuf[o5 + 1] = Vector4(sz_v.x * sr,  sz_v.y * cr, 0.0,    wpos.y)
						tbuf[o5 + 2] = Vector4(0.0,          0.0,         sz_v.z, wpos.z)
						tbuf[o5 + 3] = col
						tbuf[o5 + 4] = Vector4(pu, style_f, hdr_eval, stretch)
						o5 += 5
						cur_cnt += 1

				elif emit_mode == SCHEMA.EMIT_IMPLODE:
					for i in count:
						var tp := t_pack[i]
						var pu: float
						if seamless_loop:
							var f := u * tp.w + tp.y
							pu = f - floor(f)
							if pu <= 0.0 or pu >= 1.0:
								continue
						else:
							pu = (u - tp.y) * tp.x
							if pu <= 0.0 or pu >= 1.0:
								continue

						var penv := 1.0
						if pu < ain_thr:
							var fi := pu * inv_ain
							penv = fi * fi * (3.0 - 2.0 * fi)
						if pu > aout_thr:
							var fo := (1.0 - pu) * inv_aout
							penv *= fo * fo * (3.0 - 2.0 * fo)
						if penv <= 1e-4:
							continue

						var pue := pu
						if ease_id != 0:
							if ease_id == 1:
								var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p
							elif ease_id == 2:
								var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p * inv_p
							elif ease_id == 3:
								pue = pu * pu
							elif ease_id == 4:
								pue = pu * pu * (3.0 - 2.0 * pu)
							elif ease_id == 5:
								pue = sin(pu * PI)
							elif ease_id == 6:
								var m := pu - 1.0
								var pv := 1.0 + 2.70158 * m * m * m + 1.70158 * m * m
								pue = 0.0 if pv < 0.0 else pv

						var pa := (c0a + dca * pue) * penv
						if not (pa > 1e-4):
							continue

						var age_s := pu * tp.z
						var uv := p_init[i]
						var rdx := uv.x; var rdz := uv.z
						if has_swirl:
							var ang_sw := swirl * pu * 2.0
							var ss := sin(ang_sw); var cs := cos(ang_sw)
							rdx = uv.x * cs - uv.z * ss
							rdz = uv.x * ss + uv.z * cs
						var rem := 1.0 - pu * pu
						var lpos := Vector3(p0_v3.x + rdx * rem, p0_v3.y + uv.y * rem, p0_v3.z + rdz * rem)
						var vm := -(0.6 + 2.0 * pu)
						var lvy := uv.y * vm
						if lpos.y < floor_y:
							lpos.y = floor_y
							if lvy < 0.0:
								lvy = 0.0
						var wpos := xform * lpos
						var wvel := Vector3.ZERO
						var hdr_eval := hdr

						if need_vel:
							wvel = rot_b * Vector3(rdx * vm, lvy, rdz * vm)
							if use_intel:
								var rp := cache.r_pack[i]
								if _apply_particle_intel_fast(
									wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
									pu, age_s, i, count, rp.x, rp.y, rp.z, rp.w, is_soft, 1.0
								):
									wpos = Vector3(_out_px, _out_py, _out_pz)
									wvel = Vector3(_out_vx, _out_vy, _out_vz)
									hdr_eval = hdr * _out_energy_boost
							if use_scene_col:
								var rp := cache.r_pack[i]
								_apply_scene_colliders_fast(
									base_wpos.x, base_wpos.y, base_wpos.z,
									wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
									is_soft, rp.x, rp.y, rp.z
								)
								wpos = Vector3(_out_px, _out_py, _out_pz)
								wvel = Vector3(_out_vx, _out_vy, _out_vz)
							if not wpos.is_finite():
								continue

						cur_need += 1
						if cur_cnt >= cur_cap:
							continue

						var vp := vis_pack[i]
						var sz_v := (ts0_v3 + tds_v3 * pue) * vp.x
						var cr: float; var sr: float
						if is_streak:
							var vmag := wvel.length()
							sz_v.y *= maxf(1.0, stretch * clampf(vmag * 0.32, 0.70, 2.40))
							var vr := wvel.dot(cr_v)
							var vu := wvel.dot(cu_v)
							var v2 := vr * vr + vu * vu
							if v2 > 1e-8:
								var inv_v := 1.0 / sqrt(v2)
								cr = vu * inv_v; sr = -vr * inv_v
							else:
								cr = cos(vp.w); sr = sin(vp.w)
						else:
							var roll := vp.y + drz * pue + vp.z * age_s
							cr = cos(roll); sr = sin(roll)

						var col := c0_v4 + dc_v4 * pue
						col.w = pa
						tbuf[o5]     = Vector4(sz_v.x * cr, -sz_v.y * sr, 0.0,    wpos.x)
						tbuf[o5 + 1] = Vector4(sz_v.x * sr,  sz_v.y * cr, 0.0,    wpos.y)
						tbuf[o5 + 2] = Vector4(0.0,          0.0,         sz_v.z, wpos.z)
						tbuf[o5 + 3] = col
						tbuf[o5 + 4] = Vector4(pu, style_f, hdr_eval, stretch)
						o5 += 5
						cur_cnt += 1

				else:
					# Ballistic path (~80% of all burst/stream particles!)
					if can_floor and not cache.bounce_ready:
						_build_bounce_cache(cache, ld, false)

					# Fast world-space initial-state path for pure ballistic layers (no swirl/turb/rain/floor hits)
					var pure_world := (not has_swirl and not has_turb and not is_box_rain
						and (not can_floor or (cache.bounce_ready and not cache.bounce_has_any)))
					if pure_world:
						if not cache.w_valid or cache.w_px != ipx or cache.w_py != ipy or cache.w_pz != ipz or cache.w_yaw != yaw or cache.w_scale != total_scale:
							var wp := PackedVector3Array()
							var wv := PackedVector3Array()
							wp.resize(count)
							wv.resize(count)
							var rot_s := xform.basis
							for wi in count:
								wp[wi] = xform * p_init[wi]
								wv[wi] = rot_s * v_init[wi]
							cache.wp_init = wp
							cache.wv_init = wv
							cache.w_px = ipx; cache.w_py = ipy; cache.w_pz = ipz
							cache.w_yaw = yaw; cache.w_scale = total_scale
							cache.w_valid = true
						var wp_init := cache.wp_init
						var wv_init := cache.wv_init
						var grav_s := grav * total_scale
						var inv_ts := 1.0 / total_scale
						for i in count:
							var tp := t_pack[i]
							var pu: float
							if seamless_loop:
								var f := u * tp.w + tp.y
								pu = f - floor(f)
								if pu <= 0.0 or pu >= 1.0:
									continue
							else:
								pu = (u - tp.y) * tp.x
								if pu <= 0.0 or pu >= 1.0:
									continue

							var penv := 1.0
							if pu < ain_thr:
								var fi := pu * inv_ain
								penv = fi * fi * (3.0 - 2.0 * fi)
							if pu > aout_thr:
								var fo := (1.0 - pu) * inv_aout
								penv *= fo * fo * (3.0 - 2.0 * fo)
							if penv <= 1e-4:
								continue

							var pue := pu
							if ease_id != 0:
								if ease_id == 1:
									var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p
								elif ease_id == 2:
									var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p * inv_p
								elif ease_id == 3:
									pue = pu * pu
								elif ease_id == 4:
									pue = pu * pu * (3.0 - 2.0 * pu)
								elif ease_id == 5:
									pue = sin(pu * PI)
								elif ease_id == 6:
									var m := pu - 1.0
									var pv := 1.0 + 2.70158 * m * m * m + 1.70158 * m * m
									pue = 0.0 if pv < 0.0 else pv

							var pa := (c0a + dca * pue) * penv
							if not (pa > 1e-4):
								continue

							var age_s := pu * tp.z
							var dint: float; var gdisp: float; var edrag: float
							if has_drag:
								var xd := drag * age_s
								if xd >= 0.001:
									edrag = exp(-xd)
									dint = (1.0 - edrag) * inv_drag
									gdisp = (age_s - dint) * inv_drag
								else:
									edrag = 1.0 - xd
									dint = age_s * (1.0 - 0.5 * xd)
									gdisp = 0.5 * age_s * age_s
							else:
								dint = age_s; gdisp = 0.5 * age_s * age_s; edrag = 1.0

							var wpos := wp_init[i] + wv_init[i] * dint
							wpos.y += grav_s * gdisp
							var wvel := Vector3.ZERO
							var hdr_eval := hdr

							if need_vel:
								wvel = wv_init[i] * (edrag * inv_ts)
								wvel.y += grav * dint
								if use_intel:
									var rp := cache.r_pack[i]
									if _apply_particle_intel_fast(
										wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
										pu, age_s, i, count, rp.x, rp.y, rp.z, rp.w, is_soft, 1.0
									):
										wpos = Vector3(_out_px, _out_py, _out_pz)
										wvel = Vector3(_out_vx, _out_vy, _out_vz)
										hdr_eval = hdr * _out_energy_boost
								if use_scene_col:
									var rp := cache.r_pack[i]
									_apply_scene_colliders_fast(
										base_wpos.x, base_wpos.y, base_wpos.z,
										wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
										is_soft, rp.x, rp.y, rp.z
									)
									wpos = Vector3(_out_px, _out_py, _out_pz)
									wvel = Vector3(_out_vx, _out_vy, _out_vz)
								if not wpos.is_finite():
									continue

							cur_need += 1
							if cur_cnt >= cur_cap:
								continue

							var vp := vis_pack[i]
							var sz_v := (ts0_v3 + tds_v3 * pue) * vp.x
							var cr: float; var sr: float
							if is_streak:
								var vmag := wvel.length()
								sz_v.y *= maxf(1.0, stretch * clampf(vmag * 0.32, 0.70, 2.40))
								var vr := wvel.dot(cr_v)
								var vu := wvel.dot(cu_v)
								var v2 := vr * vr + vu * vu
								if v2 > 1e-8:
									var inv_v := 1.0 / sqrt(v2)
									cr = vu * inv_v; sr = -vr * inv_v
								else:
									cr = cos(vp.w); sr = sin(vp.w)
							else:
								var roll := vp.y + drz * pue + vp.z * age_s
								cr = cos(roll); sr = sin(roll)

							var col := c0_v4 + dc_v4 * pue
							col.w = pa
							tbuf[o5]     = Vector4(sz_v.x * cr, -sz_v.y * sr, 0.0,    wpos.x)
							tbuf[o5 + 1] = Vector4(sz_v.x * sr,  sz_v.y * cr, 0.0,    wpos.y)
							tbuf[o5 + 2] = Vector4(0.0,          0.0,         sz_v.z, wpos.z)
							tbuf[o5 + 3] = col
							tbuf[o5 + 4] = Vector4(pu, style_f, hdr_eval, stretch)
							o5 += 5
							cur_cnt += 1
					else:
						# General ballistic path (with precomputed floor bounce + 3-LUT curl + swirl)
						var p0x := ld.p0x; var p0z := ld.p0z
						var b_t0 := cache.b_t0
						var b_seg_cnt := cache.b_seg_cnt
						var b_seg_t := cache.b_seg_t
						var b_seg_p := cache.b_seg_p
						var b_seg_v := cache.b_seg_v
						var has_b_data := cache.bounce_ready and cache.bounce_has_any

						if not is_streak and not use_intel and not use_scene_col and not is_box_rain and cur_cnt + count <= cur_cap:
							# Ultra-lean fast path for non-streak ballistic particles (~55% of all particles!)
							var start_cnt := cur_cnt
							if not has_b_data and not has_swirl and has_drag and has_turb and is_iso and not has_drz:
								for i in count:
									var tp := t_pack[i]
									var pu: float = (u * tp.w + tp.y) if seamless_loop else ((u - tp.y) * tp.x)
									if seamless_loop:
										pu -= floor(pu)
									if pu <= 0.0 or pu >= 1.0:
										continue

									var penv := 1.0
									if pu < ain_thr:
										var fi := pu * inv_ain
										penv = fi * fi * (3.0 - 2.0 * fi)
									if pu > aout_thr:
										var fo := (1.0 - pu) * inv_aout
										penv *= fo * fo * (3.0 - 2.0 * fo)
									if penv <= 1e-4:
										continue

									var pue := pu
									if ease_id == 1:
										pue = pu * (2.0 - pu)
									elif ease_id != 0:
										pue = _ease(ease_id, pu)

									var pa := (c0a + dca * pue) * penv
									if not (pa > 1e-4):
										continue

									var age_s := pu * tp.z
									var xd := drag * age_s
									var dint: float
									var lpos: Vector3
									if xd >= 0.001:
										dint = (1.0 - exp(-xd)) * inv_drag
										lpos = p_init[i] + v_init[i] * dint
										lpos.y += (age_s - dint) * grav_inv_drag
									else:
										dint = age_s * (1.0 - 0.5 * xd)
										lpos = p_init[i] + v_init[i] * dint
										lpos.y += half_grav * age_s * age_s

									var abc: Vector3 = _CURL_XF * lpos + _CURL_TC * age_s
									lpos += (curl_va[int(abc.x) & _CURL_LUT_MASK] + curl_vb[int(abc.y) & _CURL_LUT_MASK] + curl_vc[int(abc.z) & _CURL_LUT_MASK]) * (td0 + td1 * pu)
									if lpos.y < floor_y:
										lpos.y = floor_y

									var wpos := xform * lpos
									var vp := vis_pack[i]
									var roll := vp.y + vp.z * age_s
									var s := (ts0_s + tds_s * pue) * vp.x
									var scr := s * cos(roll); var ssr := s * sin(roll)
									var col := (c0_v4 + dc_v4 * pue) if has_dc else c0_v4
									col.w = pa
									tbuf[o5]     = Vector4(scr, -ssr, 0.0, wpos.x)
									tbuf[o5 + 1] = Vector4(ssr,  scr, 0.0, wpos.y)
									tbuf[o5 + 2] = Vector4(0.0,  0.0, s,   wpos.z)
									tbuf[o5 + 3] = col
									tbuf[o5 + 4] = Vector4(pu, style_f, hdr, stretch)
									o5 += 5
									cur_cnt += 1
							else:
								for i in count:
									var tp := t_pack[i]
									var pu: float
									if seamless_loop:
										var f := u * tp.w + tp.y
										pu = f - floor(f)
									else:
										pu = (u - tp.y) * tp.x
									if pu <= 0.0 or pu >= 1.0:
										continue

									var penv := 1.0
									if pu < ain_thr:
										var fi := pu * inv_ain
										penv = fi * fi * (3.0 - 2.0 * fi)
									if pu > aout_thr:
										var fo := (1.0 - pu) * inv_aout
										penv *= fo * fo * (3.0 - 2.0 * fo)
									if penv <= 1e-4:
										continue

									var pue := pu
									if ease_id == 1:
										pue = pu * (2.0 - pu)
									elif ease_id != 0:
										pue = _ease(ease_id, pu)

									var pa := (c0a + dca * pue) * penv
									if not (pa > 1e-4):
										continue

									var age_s := pu * tp.z
									var dint: float; var gdisp: float
									if has_drag:
										var xd := drag * age_s
										if xd >= 0.001:
											dint = (1.0 - exp(-xd)) * inv_drag
											gdisp = (age_s - dint) * inv_drag
										else:
											dint = age_s * (1.0 - 0.5 * xd)
											gdisp = 0.5 * age_s * age_s
									else:
										dint = age_s; gdisp = 0.5 * age_s * age_s

									var lpos := p_init[i] + v_init[i] * dint
									lpos.y += grav * gdisp

									var out_grounded := false
									if has_b_data and age_s >= b_t0[i] and (grav_neg or lpos.y < floor_y):
										var sc: int = b_seg_cnt[i]
										var bi0: int = i << 2
										if sc == 255:
											var st := b_seg_t[bi0]
											if age_s < st.x:
												var lpi := p_init[i]; lpi.y = floor_y
												lpos = lpi + v_init[i] * dint
												lpos.y += grav * gdisp
											else:
												var t_jet := age_s - st.x
												var ej := exp(-st.y * t_jet)
												var dint_j := (1.0 - ej) * st.z
												var eroll := exp(-t_jet * 2.2)
												var kh_mod := 0.80 + 0.20 * sin(t_jet * 3.8 + st.w)
												var sp := b_seg_p[bi0]
												var sv := b_seg_v[bi0]
												lpos = Vector3(sp.x + sv.x * dint_j, sp.y + sv.y * (1.0 - eroll) * kh_mod, sp.z + sv.z * dint_j)
												out_grounded = true
										elif sc == 0:
											var lpi := p_init[i]; lpi.y = floor_y
											lpos = lpi + v_init[i] * dint
											lpos.y += grav * gdisp
										else:
											var st0 := b_seg_t[bi0]
											if age_s < st0.x:
												var lpi := p_init[i]; lpi.y = floor_y
												lpos = lpi + v_init[i] * dint
												lpos.y += grav * gdisp
											else:
												var si := bi0
												var st := st0
												for s_k in range(1, sc):
													var stn := b_seg_t[bi0 + s_k]
													if age_s >= stn.x:
														si = bi0 + s_k; st = stn
													else:
														break
												var dt_seg := age_s - st.x
												var sp := b_seg_p[si]
												var sv := b_seg_v[si]
												if st.w < 0.0:
													out_grounded = true
													var vh := sv.y
													if vh > 1e-4:
														var ts := minf(dt_seg, st.y)
														var dist := (vh - 0.5 * st.z * ts) * ts
														lpos = Vector3(sp.x + sv.x * dist, sp.y, sp.z + sv.z * dist)
													else:
														lpos = sp
												else:
													var d_b: float; var g_b: float
													if dt_seg <= 0.0:
														d_b = 0.0; g_b = 0.0
													elif has_drag:
														var xb := drag * dt_seg
														if xb >= 0.001:
															d_b = (1.0 - exp(-xb)) * inv_drag
															g_b = (dt_seg - d_b) * inv_drag
														else:
															d_b = dt_seg * (1.0 - 0.5 * xb)
															g_b = 0.5 * dt_seg * dt_seg
													else:
														d_b = dt_seg; g_b = 0.5 * dt_seg * dt_seg
													lpos = sp + sv * d_b
													lpos.y += grav * g_b
													if lpos.y < sp.y:
														lpos.y = sp.y

									if has_swirl:
										var ang_s := swirl * age_s
										var sa := sin(ang_s); var ca := cos(ang_s)
										var rx := lpos.x - p0x; var rz := lpos.z - p0z
										lpos.x = p0x + (rx * ca - rz * sa)
										lpos.z = p0z + (rx * sa + rz * ca)

									if has_turb:
										var abc: Vector3 = _CURL_XF * lpos + _CURL_TC * age_s
										var vc: Vector3 = curl_va[int(abc.x) & _CURL_LUT_MASK] + curl_vb[int(abc.y) & _CURL_LUT_MASK] + curl_vc[int(abc.z) & _CURL_LUT_MASK]
										var dmul := td0 + td1 * pu
										if out_grounded:
											lpos += vc * (_TURB_GND_P_ADJ * dmul)
										else:
											lpos += vc * dmul
										if lpos.y < floor_y:
											lpos.y = floor_y

									var wpos := xform * lpos
									var vp := vis_pack[i]
									var roll := (vp.y + drz * pue + vp.z * age_s) if has_drz else (vp.y + vp.z * age_s)
									var cr := cos(roll); var sr := sin(roll)
									var col := (c0_v4 + dc_v4 * pue) if has_dc else c0_v4
									col.w = pa
									if is_iso:
										var s := ((ts0_s + tds_s * pue) * vp.x) if has_ds else (ts0_s * vp.x)
										var scr := s * cr; var ssr := s * sr
										tbuf[o5]     = Vector4(scr, -ssr, 0.0, wpos.x)
										tbuf[o5 + 1] = Vector4(ssr,  scr, 0.0, wpos.y)
										tbuf[o5 + 2] = Vector4(0.0,  0.0, s,   wpos.z)
									else:
										var sz_v := (ts0_v3 + tds_v3 * pue) * vp.x if has_ds else ts0_v3 * vp.x
										tbuf[o5]     = Vector4(sz_v.x * cr, -sz_v.y * sr, 0.0,    wpos.x)
										tbuf[o5 + 1] = Vector4(sz_v.x * sr,  sz_v.y * cr, 0.0,    wpos.y)
										tbuf[o5 + 2] = Vector4(0.0,          0.0,         sz_v.z, wpos.z)
									tbuf[o5 + 3] = col
									tbuf[o5 + 4] = Vector4(pu, style_f, hdr, stretch)
									o5 += 5
									cur_cnt += 1
							cur_need += cur_cnt - start_cnt

						elif is_streak and not use_intel and not use_scene_col and not is_box_rain and cur_cnt + count <= cur_cap:
							# Lean fast path for streak ballistic particles (~25% of all particles!)
							var start_cnt := cur_cnt
							for i in count:
								var tp := t_pack[i]
								var pu: float
								if seamless_loop:
									var f := u * tp.w + tp.y
									pu = f - floor(f)
								else:
									pu = (u - tp.y) * tp.x
								if pu <= 0.0 or pu >= 1.0:
									continue

								var penv := 1.0
								if pu < ain_thr:
									var fi := pu * inv_ain
									penv = fi * fi * (3.0 - 2.0 * fi)
								if pu > aout_thr:
									var fo := (1.0 - pu) * inv_aout
									penv *= fo * fo * (3.0 - 2.0 * fo)
								if penv <= 1e-4:
									continue

								var pue := pu
								if ease_id == 1:
									pue = pu * (2.0 - pu)
								elif ease_id != 0:
									pue = _ease(ease_id, pu)

								var pa := (c0a + dca * pue) * penv
								if not (pa > 1e-4):
									continue

								var age_s := pu * tp.z
								var dint: float; var gdisp: float; var edrag: float
								if has_drag:
									var xd := drag * age_s
									if xd >= 0.001:
										edrag = exp(-xd)
										dint = (1.0 - edrag) * inv_drag
										gdisp = (age_s - dint) * inv_drag
									else:
										edrag = 1.0 - xd
										dint = age_s * (1.0 - 0.5 * xd)
										gdisp = 0.5 * age_s * age_s
								else:
									dint = age_s; gdisp = 0.5 * age_s * age_s; edrag = 1.0

								var lpos := p_init[i] + v_init[i] * dint
								lpos.y += grav * gdisp
								var cvel := v_init[i] * edrag
								cvel.y += grav * dint

								var out_grounded := false
								if has_b_data and age_s >= b_t0[i] and (grav_neg or lpos.y < floor_y):
									var sc: int = b_seg_cnt[i]
									var bi0: int = i << 2
									if sc == 255:
										var st := b_seg_t[bi0]
										if age_s < st.x:
											var lpi := p_init[i]; lpi.y = floor_y
											lpos = lpi + v_init[i] * dint
											lpos.y += grav * gdisp
										else:
											var t_jet := age_s - st.x
											var ej := exp(-st.y * t_jet)
											var dint_j := (1.0 - ej) * st.z
											var eroll := exp(-t_jet * 2.2)
											var kh_mod := 0.80 + 0.20 * sin(t_jet * 3.8 + st.w)
											var sp := b_seg_p[bi0]
											var sv := b_seg_v[bi0]
											lpos = Vector3(sp.x + sv.x * dint_j, sp.y + sv.y * (1.0 - eroll) * kh_mod, sp.z + sv.z * dint_j)
											cvel = Vector3(sv.x * ej, sv.y * 2.2 * eroll * 0.80, sv.z * ej)
											out_grounded = true
									elif sc == 0:
										var lpi := p_init[i]; lpi.y = floor_y
										lpos = lpi + v_init[i] * dint
										lpos.y += grav * gdisp
									else:
										var st0 := b_seg_t[bi0]
										if age_s < st0.x:
											var lpi := p_init[i]; lpi.y = floor_y
											lpos = lpi + v_init[i] * dint
											lpos.y += grav * gdisp
										else:
											var si := bi0
											var st := st0
											for s_k in range(1, sc):
												var stn := b_seg_t[bi0 + s_k]
												if age_s >= stn.x:
													si = bi0 + s_k; st = stn
												else:
													break
											var dt_seg := age_s - st.x
											var sp := b_seg_p[si]
											var sv := b_seg_v[si]
											if st.w < 0.0:
												out_grounded = true
												var vh := sv.y
												if vh > 1e-4:
													var ts := minf(dt_seg, st.y)
													var dist := (vh - 0.5 * st.z * ts) * ts
													lpos = Vector3(sp.x + sv.x * dist, sp.y, sp.z + sv.z * dist)
													var vh_end := maxf(0.0, vh - st.z * dt_seg)
													cvel = Vector3(sv.x * vh_end, 0.0, sv.z * vh_end)
												else:
													lpos = sp; cvel = Vector3.ZERO
											else:
												var d_b: float; var g_b: float; var e_b: float
												if dt_seg <= 0.0:
													d_b = 0.0; g_b = 0.0; e_b = 1.0
												elif has_drag:
													var xb := drag * dt_seg
													if xb >= 0.001:
														e_b = exp(-xb)
														d_b = (1.0 - e_b) * inv_drag
														g_b = (dt_seg - d_b) * inv_drag
													else:
														e_b = 1.0 - xb
														d_b = dt_seg * (1.0 - 0.5 * xb)
														g_b = 0.5 * dt_seg * dt_seg
												else:
													d_b = dt_seg; g_b = 0.5 * dt_seg * dt_seg; e_b = 1.0
												lpos = sp + sv * d_b
												lpos.y += grav * g_b
												if lpos.y < sp.y:
													lpos.y = sp.y
												cvel = sv * e_b
												cvel.y += grav * d_b

								if has_swirl:
									var ang_s := swirl * age_s
									var sa := sin(ang_s); var ca := cos(ang_s)
									var rx := lpos.x - p0x; var rz := lpos.z - p0z
									var nrx := rx * ca - rz * sa; var nrz := rx * sa + rz * ca
									lpos.x = p0x + nrx; lpos.z = p0z + nrz
									var nvx := cvel.x * ca - cvel.z * sa - nrz * swirl
									cvel.z = cvel.x * sa + cvel.z * ca + nrx * swirl
									cvel.x = nvx

								if has_turb:
									var abc: Vector3 = _CURL_XF * lpos + _CURL_TC * age_s
									var vc: Vector3 = curl_va[int(abc.x) & _CURL_LUT_MASK] + curl_vb[int(abc.y) & _CURL_LUT_MASK] + curl_vc[int(abc.z) & _CURL_LUT_MASK]
									var dmul := td0 + td1 * pu
									var vmul := tv0 + tv1 * pu
									if out_grounded:
										lpos += vc * (_TURB_GND_P_ADJ * dmul)
										cvel += vc * (_TURB_VGND_P_ADJ * vmul)
									else:
										lpos += vc * dmul
										cvel += vc * vmul
									if lpos.y < floor_y:
										lpos.y = floor_y
										if cvel.y < 0.0:
											cvel.y = 0.0

								var wpos := xform * lpos
								var wvel := rot_b * cvel
								var vp := vis_pack[i]
								var sz_v := (ts0_v3 + tds_v3 * pue) * vp.x if has_ds else ts0_v3 * vp.x
								var vmag := wvel.length()
								sz_v.y *= maxf(1.0, stretch * clampf(vmag * 0.32, 0.70, 2.40))
								var vr := wvel.dot(cr_v)
								var vu := wvel.dot(cu_v)
								var v2 := vr * vr + vu * vu
								var cr: float; var sr: float
								if v2 > 1e-8:
									var inv_v := 1.0 / sqrt(v2)
									cr = vu * inv_v; sr = -vr * inv_v
								else:
									cr = cos(vp.w); sr = sin(vp.w)
								var col := (c0_v4 + dc_v4 * pue) if has_dc else c0_v4
								col.w = pa
								tbuf[o5]     = Vector4(sz_v.x * cr, -sz_v.y * sr, 0.0,    wpos.x)
								tbuf[o5 + 1] = Vector4(sz_v.x * sr,  sz_v.y * cr, 0.0,    wpos.y)
								tbuf[o5 + 2] = Vector4(0.0,          0.0,         sz_v.z, wpos.z)
								tbuf[o5 + 3] = col
								tbuf[o5 + 4] = Vector4(pu, style_f, hdr, stretch)
								o5 += 5
								cur_cnt += 1
							cur_need += cur_cnt - start_cnt

						else:
							for i in count:
								var tp := t_pack[i]
								var pu: float
								if seamless_loop:
									var f := u * tp.w + tp.y
									pu = f - floor(f)
									if pu <= 0.0 or pu >= 1.0:
										continue
								else:
									pu = (u - tp.y) * tp.x
									if pu <= 0.0 or pu >= 1.0:
										continue

								var penv := 1.0
								if pu < ain_thr:
									var fi := pu * inv_ain
									penv = fi * fi * (3.0 - 2.0 * fi)
								if pu > aout_thr:
									var fo := (1.0 - pu) * inv_aout
									penv *= fo * fo * (3.0 - 2.0 * fo)
								if penv <= 1e-4:
									continue

								var pue := pu
								if ease_id != 0:
									if ease_id == 1:
										var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p
									elif ease_id == 2:
										var inv_p := 1.0 - pu; pue = 1.0 - inv_p * inv_p * inv_p
									elif ease_id == 3:
										pue = pu * pu
									elif ease_id == 4:
										pue = pu * pu * (3.0 - 2.0 * pu)
									elif ease_id == 5:
										pue = sin(pu * PI)
									elif ease_id == 6:
										var m := pu - 1.0
										var pv := 1.0 + 2.70158 * m * m * m + 1.70158 * m * m
										pue = 0.0 if pv < 0.0 else pv

								var pa := (c0a + dca * pue) * penv
								if not (pa > 1e-4):
									continue

								var age_s := pu * tp.z
								var dint: float; var gdisp: float; var edrag: float
								if has_drag:
									var xd := drag * age_s
									if xd >= 0.001:
										edrag = exp(-xd)
										dint = (1.0 - edrag) * inv_drag
										gdisp = (age_s - dint) * inv_drag
									else:
										edrag = 1.0 - xd
										dint = age_s * (1.0 - 0.5 * xd)
										gdisp = 0.5 * age_s * age_s
								else:
									dint = age_s; gdisp = 0.5 * age_s * age_s; edrag = 1.0

								var lpos := p_init[i] + v_init[i] * dint
								lpos.y += grav * gdisp
								var cvel := Vector3.ZERO
								if need_vel:
									cvel = v_init[i] * edrag
									cvel.y += grav * dint

								var out_grounded := false
								var floor_active := false
								if can_floor and (grav_neg or lpos.y < floor_y):
									floor_active = true
									if not cache.bounce_ready:
										_build_bounce_cache(cache, ld, false)
										b_t0 = cache.b_t0
										b_seg_cnt = cache.b_seg_cnt
										b_seg_t = cache.b_seg_t
										b_seg_p = cache.b_seg_p
										b_seg_v = cache.b_seg_v
										has_b_data = cache.bounce_has_any
									if has_b_data and age_s >= b_t0[i]:
										var sc: int = b_seg_cnt[i]
										var bi0: int = i << 2
										if sc == 255:
											var st := b_seg_t[bi0]
											if age_s < st.x:
												var lpi := p_init[i]; lpi.y = floor_y
												lpos = lpi + v_init[i] * dint
												lpos.y += grav * gdisp
											else:
												var t_jet := age_s - st.x
												var ej := exp(-st.y * t_jet)
												var dint_j := (1.0 - ej) * st.z
												var eroll := exp(-t_jet * 2.2)
												var kh_mod := 0.80 + 0.20 * sin(t_jet * 3.8 + st.w)
												var sp := b_seg_p[bi0]
												var sv := b_seg_v[bi0]
												lpos = Vector3(sp.x + sv.x * dint_j, sp.y + sv.y * (1.0 - eroll) * kh_mod, sp.z + sv.z * dint_j)
												if need_vel:
													cvel = Vector3(sv.x * ej, sv.y * 2.2 * eroll * 0.80, sv.z * ej)
												out_grounded = true
										elif sc == 0:
											var lpi := p_init[i]; lpi.y = floor_y
											lpos = lpi + v_init[i] * dint
											lpos.y += grav * gdisp
										else:
											var st0 := b_seg_t[bi0]
											if age_s < st0.x:
												var lpi := p_init[i]; lpi.y = floor_y
												lpos = lpi + v_init[i] * dint
												lpos.y += grav * gdisp
											else:
												var si := bi0
												var st := st0
												for s_k in range(1, sc):
													var stn := b_seg_t[bi0 + s_k]
													if age_s >= stn.x:
														si = bi0 + s_k
														st = stn
													else:
														break
												var dt_seg := age_s - st.x
												var sp := b_seg_p[si]
												var sv := b_seg_v[si]
												if st.w < 0.0:
													out_grounded = true
													var vh := sv.y
													if vh > 1e-4:
														var ts := minf(dt_seg, st.y)
														var dist := (vh - 0.5 * st.z * ts) * ts
														lpos = Vector3(sp.x + sv.x * dist, sp.y, sp.z + sv.z * dist)
														if need_vel:
															var vh_end := maxf(0.0, vh - st.z * dt_seg)
															cvel = Vector3(sv.x * vh_end, 0.0, sv.z * vh_end)
													else:
														lpos = sp
														if need_vel:
															cvel = Vector3.ZERO
												else:
													var d_b: float; var g_b: float; var e_b: float
													if dt_seg <= 0.0:
														d_b = 0.0; g_b = 0.0; e_b = 1.0
													elif has_drag:
														var xb := drag * dt_seg
														if xb >= 0.001:
															e_b = exp(-xb)
															d_b = (1.0 - e_b) * inv_drag
															g_b = (dt_seg - d_b) * inv_drag
														else:
															e_b = 1.0 - xb
															d_b = dt_seg * (1.0 - 0.5 * xb)
															g_b = 0.5 * dt_seg * dt_seg
													else:
														d_b = dt_seg; g_b = 0.5 * dt_seg * dt_seg; e_b = 1.0
													lpos = sp + sv * d_b
													lpos.y += grav * g_b
													if lpos.y < sp.y:
														lpos.y = sp.y
													if need_vel:
														cvel = sv * e_b
														cvel.y += grav * d_b
									elif lpos.y < floor_y:
										lpos.y = floor_y
										if need_vel and cvel.y < 0.0:
											cvel.y = 0.0

								if has_swirl:
									var ang_s := swirl * age_s
									var sa := sin(ang_s); var ca := cos(ang_s)
									var rx := lpos.x - p0x; var rz := lpos.z - p0z
									var nrx := rx * ca - rz * sa
									var nrz := rx * sa + rz * ca
									lpos.x = p0x + nrx; lpos.z = p0z + nrz
									if need_vel:
										var nvx := cvel.x * ca - cvel.z * sa - nrz * swirl
										cvel.z = cvel.x * sa + cvel.z * ca + nrx * swirl
										cvel.x = nvx

								if has_turb:
									var abc: Vector3 = _CURL_XF * lpos + _CURL_TC * age_s
									var vc: Vector3 = curl_va[int(abc.x) & _CURL_LUT_MASK] + curl_vb[int(abc.y) & _CURL_LUT_MASK] + curl_vc[int(abc.z) & _CURL_LUT_MASK]
									var dmul := turb_disp * (0.25 + 0.75 * pu)
									if out_grounded:
										lpos += vc * (_TURB_GND_P_ADJ * dmul)
										if need_vel:
											cvel += vc * (_TURB_VGND_P_ADJ * (turb * (0.85 + 0.65 * pu)))
									else:
										lpos += vc * dmul
										if need_vel:
											cvel += vc * (turb * (0.85 + 0.65 * pu))
									if can_floor and lpos.y < floor_y:
										lpos.y = floor_y
										if need_vel and cvel.y < 0.0:
											cvel.y = 0.0

								if is_box_rain:
									lpos.y = ld.rain_y_lo + fposmod(lpos.y - ld.rain_y_lo, ld.rain_y_span)

								if not lpos.is_finite():
									lpos = p0_v3
									if floor_active and lpos.y < floor_y:
										lpos.y = floor_y

								var wpos := xform * lpos
								var wvel := Vector3.ZERO
								var hdr_eval := hdr

								if need_vel:
									wvel = rot_b * cvel if cvel.is_finite() else Vector3.ZERO
									if use_intel:
										var rp := cache.r_pack[i]
										if _apply_particle_intel_fast(
											wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
											pu, age_s, i, count, rp.x, rp.y, rp.z, rp.w, is_soft, 1.0
										):
											wpos = Vector3(_out_px, _out_py, _out_pz)
											wvel = Vector3(_out_vx, _out_vy, _out_vz)
											hdr_eval = hdr * _out_energy_boost
									if use_scene_col:
										var rp := cache.r_pack[i]
										var lx_w := wpos.x if is_box_rain else base_wpos.x
										var ly_w := (wpos.y + 0.5) if is_box_rain else base_wpos.y
										var lz_w := wpos.z if is_box_rain else base_wpos.z
										_apply_scene_colliders_fast(
											lx_w, ly_w, lz_w, wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
											is_soft, rp.x, rp.y, rp.z
										)
										wpos = Vector3(_out_px, _out_py, _out_pz)
										wvel = Vector3(_out_vx, _out_vy, _out_vz)
									if not wpos.is_finite():
										continue

								cur_need += 1
								if cur_cnt >= cur_cap:
									continue

								var vp := vis_pack[i]
								var sz_v := (ts0_v3 + tds_v3 * pue) * vp.x
								var cr: float; var sr: float
								if is_streak:
									var vmag := wvel.length()
									sz_v.y *= maxf(1.0, stretch * clampf(vmag * 0.32, 0.70, 2.40))
									var vr := wvel.dot(cr_v)
									var vu := wvel.dot(cu_v)
									var v2 := vr * vr + vu * vu
									if v2 > 1e-8:
										var inv_v := 1.0 / sqrt(v2)
										cr = vu * inv_v; sr = -vr * inv_v
									else:
										cr = cos(vp.w); sr = sin(vp.w)
								else:
									var roll := vp.y + drz * pue + vp.z * age_s
									cr = cos(roll); sr = sin(roll)

								var col := c0_v4 + dc_v4 * pue
								col.w = pa
								tbuf[o5]     = Vector4(sz_v.x * cr, -sz_v.y * sr, 0.0,    wpos.x)
								tbuf[o5 + 1] = Vector4(sz_v.x * sr,  sz_v.y * cr, 0.0,    wpos.y)
								tbuf[o5 + 2] = Vector4(0.0,          0.0,         sz_v.z, wpos.z)
								tbuf[o5 + 3] = col
								tbuf[o5 + 4] = Vector4(pu, style_f, hdr_eval, stretch)
								o5 += 5
								cur_cnt += 1

				if is_soft:
					c1 = cur_cnt; n1 = cur_need
				else:
					c0 = cur_cnt; n0 = cur_need

			# ===============================================================
			# KIND_SOLID (2)
			# ===============================================================
			elif kind == SCHEMA.KIND_SOLID:
				var count := ld.count
				if count <= 1:
					var env := _alpha_env_fast(u, ld.has_ain, ld.inv_ain, ld.has_aout, ld.inv_aout)
					if env <= 1e-4:
						continue
					var ue := _ease(ease_id, u)
					var pa := (c0a + dca * ue) * env
					if not (pa > 1e-4):
						continue
					var wpos := xform * Vector3(ld.p0x + ld.dpx * ue, ld.base_py + ld.dpy * ue, ld.p0z + ld.dpz * ue)
					var sol_floor := ipy + 0.05 * total_scale
					if wpos.y < sol_floor:
						wpos.y = sol_floor
					if not wpos.is_finite():
						continue
					n4 += 1
					if c4 < cap4:
						var sz_v := (ld.s0_v3 + ld.ds_v3 * ue) * total_scale
						var col := c0_v4 + dc_v4 * ue
						col.w = pa
						_write_euler_v4(b4, c4, wpos,
							ld.r0x + ld.drx * ue, yaw + ld.r0y + ld.dry * ue, ld.r0z + ld.drz * ue,
							sz_v, col, Vector4(u, ld.style_f, ld.hdr, ld.dark_core))
						c4 += 1
				else:
					var cache: LayerParticleCache = slot_caches[li]
					if cache == null:
						cache = _build_particle_cache(ld, fx_seed, true)
						slot_caches[li] = cache
					if u <= cache.min_u or u >= cache.max_u:
						continue

					var emit_mode := ld.emit_mode
					var use_intel := use_intel_global
					var use_scene_col := has_colliders and ld.can_scene_col
					var has_motion := ld.has_motion
					var solid_grav_tumble := ld.solid_grav_tumble
					var solid_intel_w := ld.solid_intel_w
					var ain_thr := ld.ain_thr; var aout_thr := ld.aout_thr
					var inv_ain := ld.inv_ain; var inv_aout := ld.inv_aout
					var p0_v3 := ld.p0_v3; var p0x := ld.p0x; var p0z := ld.p0z
					var s0_v3 := ld.s0_v3; var ds_v3 := ld.ds_v3
					var ts0_v3 := s0_v3 * total_scale; var tds_v3 := ds_v3 * total_scale
					var r0y := ld.r0y; var dry := ld.dry
					var grav := ld.grav; var drag := ld.drag; var inv_drag := ld.inv_drag; var has_drag := ld.has_drag
					var swirl := ld.swirl; var has_swirl := ld.has_swirl
					var turb := ld.turb; var has_turb := ld.has_turb
					var is_box_rain := (emit_mode == SCHEMA.EMIT_BOX_RAIN)
					var can_floor := not is_box_rain
					var grav_neg := grav < -0.05
					var is_orbit := (emit_mode == SCHEMA.EMIT_ORBIT)
					var is_implode := (emit_mode == SCHEMA.EMIT_IMPLODE)
					var rain_y_lo := ld.rain_y_lo; var rain_y_span := ld.rain_y_span
					var hdr := ld.hdr; var style_f := ld.style_f; var dark_core := ld.dark_core
					var base_wpos := xform * p0_v3 if use_scene_col else Vector3.ZERO
					var turb_disp := turb * 0.72

					if not is_orbit and not is_implode and can_floor and grav_neg and not cache.bounce_ready:
						_build_bounce_cache(cache, ld, true)

					var t_pack := cache.t_pack
					var p_init := cache.p_init
					var v_init := cache.v_init
					var r_pack := cache.r_pack
					var vis_pack := cache.vis_pack
					var b_t0 := cache.b_t0
					var b_seg_cnt := cache.b_seg_cnt
					var b_seg_t := cache.b_seg_t
					var b_seg_p := cache.b_seg_p
					var b_seg_v := cache.b_seg_v
					var has_b_data := cache.bounce_ready and cache.bounce_has_any
					var o5_s: int = c4 * 5

					for i in count:
						var tp := t_pack[i]
						var pu := (u - tp.y) * tp.x
						if pu <= 0.0 or pu >= 1.0:
							continue
						var penv := 1.0
						if pu < ain_thr:
							var fi := pu * inv_ain
							penv = fi * fi * (3.0 - 2.0 * fi)
						if pu > aout_thr:
							var fo := (1.0 - pu) * inv_aout
							penv *= fo * fo * (3.0 - 2.0 * fo)
						if penv <= 1e-4:
							continue
						var pue := pu
						if ease_id != 0:
							pue = _ease(ease_id, pu)
						var pa := (c0a + dca * pue) * penv
						if not (pa > 1e-4):
							continue

						var age_s := pu * tp.z
						var floor_y := tp.w
						var lpos: Vector3
						var cvel: Vector3
						var bcount := 0
						var grounded := false

						if is_orbit:
							var pi := p_init[i]; var vi := v_init[i]
							var ang := vi.y + age_s * vi.x
							var sa := sin(ang); var ca := cos(ang)
							var ang_y := ang + vi.z
							lpos = Vector3(p0_v3.x + ca * pi.x, p0_v3.y + sin(ang_y) * pi.y + pi.z, p0_v3.z + sa * pi.x)
							cvel = Vector3(-sa * pi.x * vi.x, cos(ang_y) * pi.y * vi.x, ca * pi.x * vi.x)
							if lpos.y < floor_y:
								lpos.y = floor_y
								if cvel.y < 0.0:
									cvel.y = 0.0
						elif is_implode:
							var uv := p_init[i]
							var rdx := uv.x; var rdz := uv.z
							if has_swirl:
								var ang_sw := swirl * pu * 2.0
								var ss := sin(ang_sw); var cs := cos(ang_sw)
								rdx = uv.x * cs - uv.z * ss; rdz = uv.x * ss + uv.z * cs
							var rem := 1.0 - pu * pu
							lpos = Vector3(p0_v3.x + rdx * rem, p0_v3.y + uv.y * rem, p0_v3.z + rdz * rem)
							var vm := -(0.6 + 2.0 * pu)
							cvel = Vector3(rdx * vm, uv.y * vm, rdz * vm)
							if lpos.y < floor_y:
								lpos.y = floor_y
								if cvel.y < 0.0:
									cvel.y = 0.0
						else:
							var dint: float; var gdisp: float; var edrag: float
							if has_drag:
								var xd := drag * age_s
								if xd >= 0.001:
									edrag = exp(-xd)
									dint = (1.0 - edrag) * inv_drag
									gdisp = (age_s - dint) * inv_drag
								else:
									edrag = 1.0 - xd
									dint = age_s * (1.0 - 0.5 * xd)
									gdisp = 0.5 * age_s * age_s
							else:
								dint = age_s; gdisp = 0.5 * age_s * age_s; edrag = 1.0

							lpos = p_init[i] + v_init[i] * dint
							lpos.y += grav * gdisp
							cvel = v_init[i] * edrag
							cvel.y += grav * dint

							var floor_active := false
							if can_floor and (grav_neg or lpos.y < floor_y):
								floor_active = true
								if not cache.bounce_ready:
									_build_bounce_cache(cache, ld, true)
									b_t0 = cache.b_t0
									b_seg_cnt = cache.b_seg_cnt
									b_seg_t = cache.b_seg_t
									b_seg_p = cache.b_seg_p
									b_seg_v = cache.b_seg_v
									has_b_data = cache.bounce_has_any
								if has_b_data and age_s >= b_t0[i]:
									var sc: int = b_seg_cnt[i]
									var bi0: int = i << 2
									if sc == 0:
										var lpi := p_init[i]; lpi.y = floor_y
										lpos = lpi + v_init[i] * dint
										lpos.y += grav * gdisp
									else:
										var st0 := b_seg_t[bi0]
										if age_s < st0.x:
											var lpi := p_init[i]; lpi.y = floor_y
											lpos = lpi + v_init[i] * dint
											lpos.y += grav * gdisp
										else:
											var si := bi0
											var st := st0
											for s_k in range(1, sc):
												var stn := b_seg_t[bi0 + s_k]
												if age_s >= stn.x:
													si = bi0 + s_k
													st = stn
												else:
													break
											var dt_seg := age_s - st.x
											var sp := b_seg_p[si]
											var sv := b_seg_v[si]
											if st.w < 0.0:
												grounded = true
												bcount = int(-st.w)
												var vh := sv.y
												if vh > 1e-4:
													var ts := minf(dt_seg, st.y)
													var dist := (vh - 0.5 * st.z * ts) * ts
													lpos = Vector3(sp.x + sv.x * dist, sp.y, sp.z + sv.z * dist)
													var vh_end := maxf(0.0, vh - st.z * dt_seg)
													cvel = Vector3(sv.x * vh_end, 0.0, sv.z * vh_end)
												else:
													lpos = sp
													cvel = Vector3.ZERO
											else:
												bcount = int(st.w)
												var d_b: float; var g_b: float; var e_b: float
												if dt_seg <= 0.0:
													d_b = 0.0; g_b = 0.0; e_b = 1.0
												elif has_drag:
													var xb := drag * dt_seg
													if xb < 0.15:
														d_b = dt_seg * (1.0 - xb * (0.5 - xb * (0.16666666666666666 - xb * (0.041666666666666664 - xb * 0.008333333333333333))))
														g_b = 0.5 * dt_seg * dt_seg * (1.0 - xb * (0.3333333333333333 - xb * (0.08333333333333333 - xb * (0.016666666666666666 - xb * 0.002777777777777778))))
														e_b = 1.0 - xb * (1.0 - xb * (0.5 - xb * (0.16666666666666666 - xb * (0.041666666666666664 - xb * 0.008333333333333333))))
													else:
														e_b = 0.0 if xb >= 16.0 else exp(-xb)
														d_b = (1.0 - e_b) * inv_drag
														g_b = (dt_seg - d_b) * inv_drag
												else:
													d_b = dt_seg; g_b = 0.5 * dt_seg * dt_seg; e_b = 1.0
												lpos = sp + sv * d_b
												lpos.y += grav * g_b
												if lpos.y < sp.y:
													lpos.y = sp.y
												cvel = sv * e_b
												cvel.y += grav * d_b
								elif lpos.y < floor_y:
									lpos.y = floor_y
									if cvel.y < 0.0:
										cvel.y = 0.0

							if has_swirl:
								var ang_s := swirl * age_s
								var sa := sin(ang_s); var ca := cos(ang_s)
								var rx := lpos.x - p0x; var rz := lpos.z - p0z
								var nrx := rx * ca - rz * sa; var nrz := rx * sa + rz * ca
								lpos.x = p0x + nrx; lpos.z = p0z + nrz
								var nvx := cvel.x * ca - cvel.z * sa - nrz * swirl
								cvel.z = cvel.x * sa + cvel.z * ca + nrx * swirl
								cvel.x = nvx

							if has_turb:
								var abc: Vector3 = _CURL_XF * lpos + _CURL_TC * age_s
								var vc: Vector3 = curl_va[int(abc.x) & _CURL_LUT_MASK] + curl_vb[int(abc.y) & _CURL_LUT_MASK] + curl_vc[int(abc.z) & _CURL_LUT_MASK]
								var dmul := turb_disp * (0.25 + 0.75 * pu)
								var vmul := turb * (0.85 + 0.65 * pu)
								if grounded:
									lpos += vc * (_TURB_GND_S_ADJ * dmul)
									cvel += vc * (_TURB_VGND_S_ADJ * vmul)
								else:
									lpos += vc * dmul
									cvel += vc * vmul
								if can_floor and lpos.y < floor_y:
									lpos.y = floor_y
									if cvel.y < 0.0:
										cvel.y = 0.0

							if is_box_rain:
								lpos.y = rain_y_lo + fposmod(lpos.y - rain_y_lo, rain_y_span)

							if not lpos.is_finite():
								lpos = p0_v3
								if floor_active and lpos.y < floor_y:
									lpos.y = floor_y
							if not cvel.is_finite():
								cvel = Vector3.ZERO

						var wpos := xform * lpos
						var wvel := Vector3.ZERO
						var has_wv := false
						var steered := false
						var deflected := false
						var hdr_eval := hdr

						if use_intel:
							wvel = rot_b * cvel
							has_wv = true
							var rp := cache.r_pack[i]
							if _apply_particle_intel_fast(
								wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
								pu, age_s, i, count, rp.x, rp.y, rp.z, rp.w, false, solid_intel_w
							):
								wpos = Vector3(_out_px, _out_py, _out_pz)
								wvel = Vector3(_out_vx, _out_vy, _out_vz)
								steered = true
								hdr_eval = hdr * _out_energy_boost
								if wvel.y > 0.45:
									grounded = false
						if use_scene_col:
							if not has_wv:
								wvel = rot_b * cvel
								has_wv = true
							var rp := cache.r_pack[i]
							var lx_w := wpos.x if is_box_rain else base_wpos.x
							var ly_w := (wpos.y + 0.5) if is_box_rain else base_wpos.y
							var lz_w := wpos.z if is_box_rain else base_wpos.z
							deflected = _apply_scene_colliders_fast(
								lx_w, ly_w, lz_w, wpos.x, wpos.y, wpos.z, wvel.x, wvel.y, wvel.z,
								false, rp.x, rp.y, rp.z
							)
							wpos = Vector3(_out_px, _out_py, _out_pz)
							wvel = Vector3(_out_vx, _out_vy, _out_vz)
							if deflected:
								bcount += 1
								if wvel.y > 0.35:
									grounded = false

						if not wpos.is_finite():
							continue
						n4 += 1
						if c4 >= cap4:
							continue

						var rp := cache.r_pack[i]
						var vp := vis_pack[i]
						var sz_v := (ts0_v3 + tds_v3 * pue) * vp.x
						var dy_v: Vector3
						var spin: float

						if grounded:
							var ax := 1.0; var az := 0.0
							if deflected or steered:
								var vh2 := wvel.x * wvel.x + wvel.z * wvel.z
								if vh2 > 0.0064:
									var inv_vh := 1.0 / sqrt(vh2)
									ax = wvel.x * inv_vh; az = wvel.z * inv_vh
								else:
									var rest_ang := vp.y + float(bcount) * 1.15
									ax = cos(rest_ang); az = sin(rest_ang)
								dy_v = Vector3(ax, 0.16 + 0.18 * rp.z, az)
							else:
								var vh2 := cvel.x * cvel.x + cvel.z * cvel.z
								if vh2 > 0.0064:
									var inv_vh := 1.0 / sqrt(vh2)
									ax = cvel.x * inv_vh; az = cvel.z * inv_vh
								else:
									var rest_ang := vp.y + float(bcount) * 1.15
									ax = cos(rest_ang); az = sin(rest_ang)
								dy_v = Vector3(ax * cy + az * sy, 0.16 + 0.18 * rp.z, -ax * sy + az * cy)
							spin = (r0y + dry * pue) * 0.25 + vp.z + float(bcount) * 1.37
						elif solid_grav_tumble or bcount > 0:
							var bc_f := float(bcount)
							var kick_rate := vp.w * (1.0 + 0.35 * bc_f)
							var tumble_ang := vp.y + age_s * kick_rate + bc_f * (1.2 + 1.4 * rp.y)
							var st_a := sin(tumble_ang); var ct_a := cos(tumble_ang)
							var az_ang := vp.z + bc_f * 1.7
							var tdx := ct_a * cos(az_ang); var tdz := ct_a * sin(az_ang)
							dy_v = Vector3(tdx * cy + tdz * sy, st_a, -tdx * sy + tdz * cy)
							spin = (r0y + dry * pue) + vp.z + age_s * (2.6 + 3.4 * rp.w) * (1.0 + 0.25 * bc_f)
						elif has_motion and (steered or cvel.length_squared() > 0.0025):
							dy_v = wvel if (deflected or steered) else (rot_b * cvel)
							spin = (r0y + dry * pue) + vp.z
						else:
							var rdx := lpos.x - p0x; var rdz := lpos.z - p0z
							dy_v = Vector3(rdx * cy + rdz * sy, 0.7 + 0.5 * rp.z, -rdx * sy + rdz * cy)
							spin = (r0y + dry * pue) + vp.y

						# Inlined aligned-solid 5-Vector4 write (zero 20-arg call overhead!)
						var l2 := dy_v.length_squared()
						var uy := (dy_v / sqrt(l2)) if l2 > 1e-10 else Vector3.UP
						var rfv := Vector3.RIGHT if absf(uy.y) >= 0.92 else Vector3.UP
						var ux := rfv.cross(uy)
						var ux2 := ux.length_squared()
						ux = (ux / sqrt(ux2)) if ux2 > 1e-10 else Vector3.RIGHT
						var uz := ux.cross(uy)
						if absf(spin) > 1e-4:
							var cr_s := cos(spin); var sr_s := sin(spin)
							var nux := ux * cr_s + uz * sr_s
							uz = -ux * sr_s + uz * cr_s
							ux = nux
						var sx_v := ux * sz_v.x
						var sy_v := uy * sz_v.y
						var sz_v3 := uz * sz_v.z
						var col := c0_v4 + dc_v4 * pue
						col.w = pa
						b4[o5_s]     = Vector4(sx_v.x, sy_v.x, sz_v3.x, wpos.x)
						b4[o5_s + 1] = Vector4(sx_v.y, sy_v.y, sz_v3.y, wpos.y)
						b4[o5_s + 2] = Vector4(sx_v.z, sy_v.z, sz_v3.z, wpos.z)
						b4[o5_s + 3] = col
						b4[o5_s + 4] = Vector4(pu, style_f, hdr_eval, dark_core)
						o5_s += 5
						c4 += 1

			# ===============================================================
			# KIND_LIGHT (8)
			# ===============================================================
			elif kind == SCHEMA.KIND_LIGHT:
				if u <= 0.0 or u >= 1.0:
					continue
				var env := 1.0
				if u < ld.ain_thr:
					var fi := u * ld.inv_ain
					env = fi * fi * (3.0 - 2.0 * fi)
				if u > ld.aout_thr:
					var fo := (1.0 - u) * ld.inv_aout
					env *= fo * fo * (3.0 - 2.0 * fo)
				if env <= 1e-4:
					continue
				var ue := u if ease_id == 0 else _ease(ease_id, u)
				var wpos := xform * Vector3(ld.p0x + ld.dpx * ue, ld.base_py + ld.dpy * ue, ld.p0z + ld.dpz * ue)
				var flicker := maxf(0.2, 1.0 + ld.turb * 0.25 * sin(t_eval * 27.0 + float(fx_seed & 255)))
				var energy := ld.hdr * env * flicker
				if energy <= 1e-4:
					continue
				var col := c0_v4 + dc_v4 * ue
				var rng := ld.light_range * total_scale * (0.75 + 0.25 * ue)

				if light_count < SCHEMA.MAX_LIGHTS:
					_l_wx[light_count] = wpos.x; _l_wy[light_count] = wpos.y; _l_wz[light_count] = wpos.z
					_l_r[light_count] = col.x; _l_g[light_count] = col.y; _l_b[light_count] = col.z
					_l_e[light_count] = energy; _l_rng[light_count] = rng
					light_count += 1
				else:
					var min_i := 0
					var min_e := _l_e[0]
					for lk in range(1, SCHEMA.MAX_LIGHTS):
						if _l_e[lk] < min_e:
							min_e = _l_e[lk]
							min_i = lk
					if energy > min_e:
						_l_wx[min_i] = wpos.x; _l_wy[min_i] = wpos.y; _l_wz[min_i] = wpos.z
						_l_r[min_i] = col.x; _l_g[min_i] = col.y; _l_b[min_i] = col.z
						_l_e[min_i] = energy; _l_rng[min_i] = rng

				var ga := clampf(col.w * env * 0.55, 0.0, 1.0)
				if ga > 1e-4 and is_finite(wpos.x + ipy + wpos.z):
					n6 += 1
					if c6 < cap6:
						var glow_rad := clampf(ld.light_range * 0.58, 1.2, 6.5) * total_scale * (0.72 + 0.28 * ue)
						var glow_hdr := minf(ld.hdr * 0.62, 3.0)
						var o5 := c6 * 5
						c6 += 1
						b6[o5]     = Vector4(glow_rad, 0.0, 0.0, wpos.x)
						b6[o5 + 1] = Vector4(0.0, 1.0, 0.0, ipy + 0.024 + float(li & 15) * 0.0015)
						b6[o5 + 2] = Vector4(0.0, 0.0, glow_rad, wpos.z)
						b6[o5 + 3] = Vector4(col.x, col.y, col.z, ga)
						b6[o5 + 4] = Vector4(u, float(SCHEMA.DECAL_GLOW), glow_hdr, 1.0)

			# ===============================================================
			# KIND_RIBBON (0)
			# ===============================================================
			elif kind == SCHEMA.KIND_RIBBON:
				if u <= 0.0 or u >= 1.0:
					continue
				var env := 1.0
				if u < ld.ain_thr:
					var fi := u * ld.inv_ain
					env = fi * fi * (3.0 - 2.0 * fi)
				if u > ld.aout_thr:
					var fo := (1.0 - u) * ld.inv_aout
					env *= fo * fo * (3.0 - 2.0 * fo)
				if env <= 1e-4:
					continue
				var ue := u if ease_id == 0 else _ease(ease_id, u)
				var pa := (c0a + dca * ue) * env
				if not (pa > 1e-4):
					continue
				var col := c0_v4 + dc_v4 * ue
				col.w = pa
				var lp_b := Vector3(ld.p0x + ld.dpx * ue, ld.base_py + ld.dpy * ue, ld.p0z + ld.dpz * ue)
				var ls_b := (ld.s0_v3 + ld.ds_v3 * ue) * total_scale
				var lrx_b := ld.r0x + ld.drx * ue
				var lry_b := yaw + ld.r0y + ld.dry * ue
				var lrz_b := ld.r0z + ld.drz * ue
				var cust := Vector4(ue, ld.stretch, ld.hdr, ld.ribbon_cw)
				var count := ld.count

				var rib_floor := ipy + 0.06 * total_scale
				if count <= 1:
					var wpos := xform * lp_b
					if wpos.y < rib_floor:
						wpos.y = rib_floor
					if wpos.is_finite():
						n2 += 1
						if c2 < cap2:
							_write_euler_v4(b2, c2, wpos, lrx_b, lry_b, lrz_b, ls_b, col, cust)
							c2 += 1
				else:
					var sc: SimpleLayerCache = slot_caches[li]
					if sc == null:
						sc = _build_simple_cache(ld, fx_seed)
						slot_caches[li] = sc
					var va := sc.a; var vb := sc.b
					var sp := maxf(0.25, ld.spread)
					for i in count:
						var rv := va[i]; var fv := vb[i]
						var frac := fv.x; var sc_mul := fv.y
						var lpos := Vector3(
							lp_b.x + (rv.x - 0.5) * sp * 0.35,
							lp_b.y + frac * sp * 0.45 + (rv.y - 0.5) * sp * 0.15,
							lp_b.z + (rv.z - 0.5) * sp * 0.35
						)
						var wpos := xform * lpos
						if wpos.y < rib_floor:
							wpos.y = rib_floor
						if not wpos.is_finite():
							continue
						n2 += 1
						if c2 < cap2:
							_write_euler_v4(b2, c2, wpos,
								lrx_b + frac * sp * 0.55,
								lry_b + frac * sp * 1.4 + (rv.x - 0.5) * 0.3,
								lrz_b + (rv.y - 0.5) * sp * 0.65,
								Vector3(ls_b.x * sc_mul, ls_b.y, ls_b.z * sc_mul),
								col, cust)
							c2 += 1

			# ===============================================================
			# KIND_SHELL (1)
			# ===============================================================
			elif kind == SCHEMA.KIND_SHELL:
				if u <= 0.0 or u >= 1.0:
					continue
				var env := 1.0
				if u < ld.ain_thr:
					var fi := u * ld.inv_ain
					env = fi * fi * (3.0 - 2.0 * fi)
				if u > ld.aout_thr:
					var fo := (1.0 - u) * ld.inv_aout
					env *= fo * fo * (3.0 - 2.0 * fo)
				if env <= 1e-4:
					continue
				var ue := u if ease_id == 0 else _ease(ease_id, u)
				var pa := (c0a + dca * ue) * env
				if not (pa > 1e-4):
					continue
				var col := c0_v4 + dc_v4 * ue
				col.w = pa
				var lp_b := Vector3(ld.p0x + ld.dpx * ue, ld.base_py + ld.dpy * ue, ld.p0z + ld.dpz * ue)
				var ls_b := (ld.s0_v3 + ld.ds_v3 * ue) * total_scale
				var lrx_b := ld.r0x + ld.drx * ue
				var lry_b := yaw + ld.r0y + ld.dry * ue
				var lrz_b := ld.r0z + ld.drz * ue
				var cust := Vector4(u, ld.style_f, ld.hdr, ld.turb)
				var count := ld.count

				var sh_floor := ipy + 0.04 * total_scale
				if count <= 1:
					var wpos := xform * lp_b
					if wpos.y < sh_floor:
						wpos.y = sh_floor
					if wpos.is_finite():
						n3 += 1
						if c3 < cap3:
							_write_euler_v4(b3, c3, wpos, lrx_b, lry_b, lrz_b, ls_b, col, cust)
							c3 += 1
				else:
					var sc: SimpleLayerCache = slot_caches[li]
					if sc == null:
						sc = _build_simple_cache(ld, fx_seed)
						slot_caches[li] = sc
					var va := sc.a; var vb := sc.b
					for i in count:
						var off := va[i]; var meta_v := vb[i]
						var wpos := xform * (lp_b + off)
						if wpos.y < sh_floor:
							wpos.y = sh_floor
						if not wpos.is_finite():
							continue
						n3 += 1
						if c3 < cap3:
							_write_euler_v4(b3, c3, wpos,
								lrx_b + meta_v.z, lry_b + meta_v.y, lrz_b + meta_v.w,
								ls_b * meta_v.x, col, cust)
							c3 += 1

			# ===============================================================
			# KIND_DECAL (4)
			# ===============================================================
			elif kind == SCHEMA.KIND_DECAL:
				if u <= 0.0 or u >= 1.0:
					continue
				var env := 1.0
				if u < ld.ain_thr:
					var fi := u * ld.inv_ain
					env = fi * fi * (3.0 - 2.0 * fi)
				if u > ld.aout_thr:
					var fo := (1.0 - u) * ld.inv_aout
					env *= fo * fo * (3.0 - 2.0 * fo)
				if env <= 1e-4:
					continue
				var ue := u if ease_id == 0 else _ease(ease_id, u)
				var pa := (c0a + dca * ue) * env
				if not (pa > 1e-4):
					continue
				var col := c0_v4 + dc_v4 * ue
				col.w = pa
				var lp_b := Vector3(ld.p0x + ld.dpx * ue, ld.p0y + ld.dpy * ue, ld.p0z + ld.dpz * ue)
				var ls_b := (ld.s0_v3 + ld.ds_v3 * ue) * total_scale
				var lrx_b := ld.r0x + ld.drx * ue
				var lry_b := yaw + ld.r0y + ld.dry * ue
				var lrz_b := ld.r0z + ld.drz * ue
				var cust := Vector4(u, ld.style_f, ld.hdr, ld.arc_span)
				var count := ld.count

				var decal_floor := ipy + 0.014
				var decal_bias := float(li & 15) * 0.0018
				if count <= 1:
					var wpos := xform * lp_b
					wpos.y = maxf(wpos.y, decal_floor) + decal_bias
					if wpos.is_finite():
						n6 += 1
						if c6 < cap6:
							_write_euler_v4(b6, c6, wpos, lrx_b, lry_b, lrz_b, ls_b, col, cust)
							c6 += 1
				else:
					var sc: SimpleLayerCache = slot_caches[li]
					if sc == null:
						sc = _build_simple_cache(ld, fx_seed)
						slot_caches[li] = sc
					var va := sc.a; var vb := sc.b
					for i in count:
						var wpos := xform * (lp_b + va[i])
						wpos.y = maxf(wpos.y, decal_floor + float(i) * 0.002 * total_scale) + decal_bias
						if not wpos.is_finite():
							continue
						n6 += 1
						if c6 < cap6:
							var meta_v := vb[i]
							var sc_mul := meta_v.x
							_write_euler_v4(b6, c6, wpos,
								lrx_b, lry_b + meta_v.y, lrz_b,
								Vector3(ls_b.x * sc_mul, ls_b.y, ls_b.z * sc_mul),
								col, cust)
							c6 += 1

			# ===============================================================
			# KIND_BEAM (3)
			# ===============================================================
			elif kind == SCHEMA.KIND_BEAM:
				if u <= 0.0 or u >= 1.0:
					continue
				var env := 1.0
				if u < ld.ain_thr:
					var fi := u * ld.inv_ain
					env = fi * fi * (3.0 - 2.0 * fi)
				if u > ld.aout_thr:
					var fo := (1.0 - u) * ld.inv_aout
					env *= fo * fo * (3.0 - 2.0 * fo)
				if env <= 1e-4:
					continue
				var ue := u if ease_id == 0 else _ease(ease_id, u)
				var pa := (c0a + dca * ue) * env
				if not (pa > 1e-4):
					continue
				var col := c0_v4 + dc_v4 * ue
				col.w = pa
				var lsx := (ld.s0x + ld.dsx * ue) * total_scale
				var lsy := ld.s0y + ld.dsy * ue
				var lsz := (ld.s0z + ld.dsz * ue) * total_scale
				var lrx := ld.r0x + ld.drx * ue
				var lry := ld.r0y + ld.dry * ue
				var lrz := ld.r0z + ld.drz * ue
				var cust := Vector4(u, ld.style_f, ld.hdr, ld.swirl)

				var av := ld.p0_v3
				var dv := Vector3(ld.dpx, ld.dpy, ld.dpz)
				if dv.length_squared() < 1e-8:
					dv = Vector3(0.0, 3.0, 0.0)
				if absf(lrx) > 1e-4 or absf(lrz) > 1e-4:
					var cxr := cos(lrx); var sxr := sin(lrx)
					var czr := cos(lrz); var szr := sin(lrz)
					var x1 := dv.x * czr - dv.y * szr
					var y1 := dv.x * szr + dv.y * czr
					dv = Vector3(x1, y1 * cxr - dv.z * sxr, y1 * sxr + dv.z * cxr)
				var bv := av + dv
				var count := ld.count

				var beam_floor := ipy + 0.02
				if count <= 1:
					var wa := xform * av
					var wb := xform * bv
					if wa.y < beam_floor:
						wa.y = beam_floor
					if wb.y < beam_floor:
						wb.y = beam_floor
					if wa.is_finite() and (wb - wa).length_squared() >= 1e-10:
						n5 += 1
						if c5 < cap5:
							_write_beam_v4(b5, c5, wa, wb, lsx, lsz, lsy, lry, col, cust)
							c5 += 1
				else:
					var sc: SimpleLayerCache = slot_caches[li]
					if sc == null:
						sc = _build_simple_cache(ld, fx_seed)
						slot_caches[li] = sc
					var va := sc.a; var vb := sc.b
					var d2 := dv.length_squared()
					var uv := (dv / sqrt(d2)) if d2 > 1e-10 else Vector3.UP
					var ref := Vector3.RIGHT if absf(uv.y) >= 0.92 else Vector3.UP
					var tx_v := ref.cross(uv)
					var tx2 := tx_v.length_squared()
					tx_v = (tx_v / sqrt(tx2)) if tx2 > 1e-10 else Vector3.RIGHT
					var tz_v := tx_v.cross(uv)
					for i in count:
						var ov := va[i]
						var ofv := tx_v * ov.x + tz_v * ov.y
						var wa := xform * (av + ofv)
						var wb := xform * (bv + ofv * 1.15)
						if wa.y < beam_floor:
							wa.y = beam_floor
						if wb.y < beam_floor:
							wb.y = beam_floor
						if wa.is_finite() and (wb - wa).length_squared() >= 1e-10:
							n5 += 1
							if c5 < cap5:
								_write_beam_v4(b5, c5, wa, wb, lsx * ov.z, lsz * ov.z, lsy, lry + vb[i].x, col, cust)
								c5 += 1

			# ===============================================================
			# KIND_BOLTS (7)
			# ===============================================================
			elif kind == SCHEMA.KIND_BOLTS:
				if u <= 0.0 or u >= 1.0:
					continue
				var env := 1.0
				if u < ld.ain_thr:
					var fi := u * ld.inv_ain
					env = fi * fi * (3.0 - 2.0 * fi)
				if u > ld.aout_thr:
					var fo := (1.0 - u) * ld.inv_aout
					env *= fo * fo * (3.0 - 2.0 * fo)
				if env <= 1e-4:
					continue
				var ue := u if ease_id == 0 else _ease(ease_id, u)
				var pa := (c0a + dca * ue) * env
				if not (pa > 1e-4):
					continue
				var col := c0_v4 + dc_v4 * ue
				col.w = pa
				var segs := 6 if ld.count < 2 else clampi(ld.count, 2, 64)
				var tick: int = int(floor(clampf(t_eval * maxf(1.0, ld.spd), 0.0, 2147483000.0))) & 0xFFFFFFFF
				var bc: BoltLayerCache = slot_caches[li]
				if bc == null:
					bc = BoltLayerCache.new()
					slot_caches[li] = bc

				if bc.last_tick != tick or bc.segs != segs:
					bc.last_tick = tick
					bc.segs = segs
					var u_ls: int = (fx_seed ^ ld.lseed_base) & 0xFFFFFFFF
					u_ls = u_ls ^ (u_ls >> 16); u_ls = (u_ls * 0x7feb352d) & 0xFFFFFFFF; u_ls = u_ls ^ (u_ls >> 15)
					u_ls = ((u_ls * 0x046ca68b) + ((u_ls & 1) << 31)) & 0xFFFFFFFF
					var lseed: int = u_ls ^ (u_ls >> 16)
					var t_mul: int = ((tick * 0x1e3779b9) + ((tick & 1) << 31)) & 0xFFFFFFFF
					var bseed := _hash32(lseed ^ t_mul)

					var av := ld.p0_v3
					var bv := Vector3(ld.p1x, ld.p1y + origin_y, ld.p1z)
					var spv := bv - av
					var span_len := spv.length()
					if span_len < 1e-4:
						bv.y += 3.0; spv = Vector3(0.0, 3.0, 0.0); span_len = 3.0
					var uv := spv / span_len
					var ref := Vector3.RIGHT if absf(uv.y) >= 0.92 else Vector3.UP
					var tx_v := ref.cross(uv)
					var tx2 := tx_v.length_squared()
					tx_v = (tx_v / sqrt(tx2)) if tx2 > 1e-10 else Vector3.RIGHT
					var tz_v := tx_v.cross(uv)

					var amp := maxf(0.08, ld.spread) * maxf(0.25, ld.turb)
					var inv_segs := 1.0 / float(segs)
					if bc.pts.size() != segs + 1:
						bc.pts.resize(segs + 1)
						bc.mid_w.resize(segs)
					bc.pts[0] = av
					var fork_n := 0
					var fork_k0 := int(segs / 3)
					var fork_k1 := int((segs * 2) / 3)
					var can_fork := (segs >= 4 and ld.arc_span > 0.1)
					for sk in range(1, segs + 1):
						var frac := float(sk) * inv_segs
						var pl := av + spv * frac
						var mid_s := sin(frac * PI)
						if sk < segs:
							var hk1 := _hash32(bseed + sk * 61)
							var hk2 := _hash32(hk1 + 37)
							var d1 := ((float(hk1 & 0x00FFFFFF) * _INV_16M) - 0.5) * 2.0 * amp * mid_s
							var d2 := ((float(hk2 & 0x00FFFFFF) * _INV_16M) - 0.5) * 2.0 * amp * mid_s
							pl += tx_v * d1 + tz_v * d2
						bc.pts[sk] = pl
						bc.mid_w[sk - 1] = 0.85 + 0.30 * mid_s
						if can_fork and fork_n < 2 and (sk == fork_k0 or sk == fork_k1):
							_fork_x[fork_n] = pl.x; _fork_y[fork_n] = pl.y; _fork_z[fork_n] = pl.z
							fork_n += 1
					bc.fork_n = fork_n
					if fork_n > 0:
						if bc.f0.size() < 2:
							bc.f0.resize(2); bc.f1.resize(2); bc.f2.resize(2)
						for fk in fork_n:
							var hf := _hash32(bseed + (fk + 1) * 211)
							var ang := (float(hf & 0x00FFFFFF) * _INV_16M) * _TWO_PI
							var flen := span_len * (0.20 + 0.14 * (float(_hash32(hf + 19) & 0x00FFFFFF) * _INV_16M))
							var fdv := uv * 0.65 + (tx_v * cos(ang) + tz_v * sin(ang)) * 0.76
							var fp0 := Vector3(_fork_x[fk], _fork_y[fk], _fork_z[fk])
							var fj1 := ((float(_hash32(hf + 41) & 0x00FFFFFF) * _INV_16M) - 0.5) * amp * 0.6
							var fj2 := ((float(_hash32(hf + 53) & 0x00FFFFFF) * _INV_16M) - 0.5) * amp * 0.6
							bc.f0[fk] = fp0
							bc.f1[fk] = fp0 + fdv * (flen * 0.55) + tx_v * fj1 + tz_v * fj2
							bc.f2[fk] = fp0 + fdv * flen

				var base_rad_x := (ld.s0x + ld.dsx * ue) * total_scale
				var base_rad_z := (ld.s0z + ld.dsz * ue) * total_scale
				var bolt_style_f := float(SCHEMA.BEAM_LIGHTNING)
				var cust_main := Vector4(u, bolt_style_f, ld.hdr, ld.swirl)
				var b_pts := bc.pts
				var b_mw := bc.mid_w
				var bolt_floor := ipy + 0.02
				var prev_w := xform * b_pts[0]
				if prev_w.y < bolt_floor:
					prev_w.y = bolt_floor
				for sk in range(1, segs + 1):
					var cw := xform * b_pts[sk]
					if cw.y < bolt_floor:
						cw.y = bolt_floor
					var mid_w := b_mw[sk - 1]
					if prev_w.is_finite() and (cw - prev_w).length_squared() >= 1e-10:
						n5 += 1
						if c5 < cap5:
							_write_beam_v4(b5, c5, prev_w, cw, base_rad_x * mid_w, base_rad_z * mid_w, 1.04, 0.0, col, cust_main)
							c5 += 1
					prev_w = cw

				for fk in bc.fork_n:
					var w0 := xform * bc.f0[fk]
					var w1 := xform * bc.f1[fk]
					var w2 := xform * bc.f2[fk]
					if w0.y < bolt_floor:
						w0.y = bolt_floor
					if w1.y < bolt_floor:
						w1.y = bolt_floor
					if w2.y < bolt_floor:
						w2.y = bolt_floor
					var fa1 := pa * 0.85
					if fa1 > 1e-4 and w0.is_finite() and (w1 - w0).length_squared() >= 1e-10:
						n5 += 1
						if c5 < cap5:
							_write_beam_v4(b5, c5, w0, w1, base_rad_x * 0.58, base_rad_z * 0.58, 1.03, 0.0,
								Vector4(col.x, col.y, col.z, fa1), Vector4(u, bolt_style_f, ld.hdr * 0.85, ld.swirl))
							c5 += 1
					var fa2 := pa * 0.65
					if fa2 > 1e-4 and w1.is_finite() and (w2 - w1).length_squared() >= 1e-10:
						n5 += 1
						if c5 < cap5:
							_write_beam_v4(b5, c5, w1, w2, base_rad_x * 0.38, base_rad_z * 0.38, 1.03, 0.0,
								Vector4(col.x, col.y, col.z, fa2), Vector4(u, bolt_style_f, ld.hdr * 0.75, ld.swirl))
							c5 += 1

	for ei in expired_n:
		despawn_instance(_expired_handles[ei])

	# Write top-8 lights + max shake into lights buffer
	var max_l_slots := mini(light_count, int(lights.size() / SCHEMA.LIGHT_STRIDE))
	for lk in max_l_slots:
		var o := lk * SCHEMA.LIGHT_STRIDE
		lights[o + 0] = _l_wx[lk]
		lights[o + 1] = _l_wy[lk]
		lights[o + 2] = _l_wz[lk]
		lights[o + 3] = _l_r[lk]
		lights[o + 4] = _l_g[lk]
		lights[o + 5] = _l_b[lk]
		lights[o + 6] = _l_e[lk]
		lights[o + 7] = _l_rng[lk]
	var max_clear := mini(SCHEMA.MAX_LIGHTS, int(lights.size() / SCHEMA.LIGHT_STRIDE))
	for lk in range(max_l_slots, max_clear):
		lights[lk * SCHEMA.LIGHT_STRIDE + 6] = 0.0
	if lights.size() >= 65:
		lights[64] = max_shake

	_needed_counts[0] = n0; _needed_counts[1] = n1; _needed_counts[2] = n2
	_needed_counts[3] = n3; _needed_counts[4] = n4; _needed_counts[5] = n5; _needed_counts[6] = n6
	_has_overflow = (n0 > cap0 or n1 > cap1 or n2 > cap2 or n3 > cap3 or n4 > cap4 or n5 > cap5 or n6 > cap6)

	if counts.size() >= 7:
		counts[0] = c0; counts[1] = c1; counts[2] = c2
		counts[3] = c3; counts[4] = c4; counts[5] = c5; counts[6] = c6
	if counts.size() >= 8:
		counts[7] = max_l_slots
	return c0 + c1 + c2 + c3 + c4 + c5 + c6

# =========================================================================
# Fast zero-allocation Vector4 transform writers
# =========================================================================

static func _write_euler_v4(
	buf: PackedVector4Array, idx: int,
	wpos: Vector3,
	rx: float, ry: float, rz: float,
	sz: Vector3,
	col: Vector4, cust: Vector4
) -> void:
	var cyr := cos(ry); var syr := sin(ry)
	var cxr := cos(rx); var sxr := sin(rx)
	var czr := cos(rz); var szr := sin(rz)
	var o5 := idx * 5
	buf[o5]     = Vector4((cyr * czr + syr * sxr * szr) * sz.x, (-cyr * szr + syr * sxr * czr) * sz.y, (syr * cxr) * sz.z, wpos.x)
	buf[o5 + 1] = Vector4((cxr * szr) * sz.x,                   (cxr * czr) * sz.y,                    (-sxr) * sz.z,      wpos.y)
	buf[o5 + 2] = Vector4((-syr * czr + cyr * sxr * szr) * sz.x, (syr * szr + cyr * sxr * czr) * sz.y, (cyr * cxr) * sz.z, wpos.z)
	buf[o5 + 3] = col
	buf[o5 + 4] = cust

static func _write_beam_v4(
	buf: PackedVector4Array, idx: int,
	a: Vector3, b: Vector3,
	rad_x: float, rad_z: float, len_scale: float, roll_y: float,
	col: Vector4, cust: Vector4
) -> void:
	var d := b - a
	var seg_len := d.length()
	var uy := d / seg_len
	var ref := Vector3.RIGHT if absf(uy.y) >= 0.92 else Vector3.UP
	var ux := ref.cross(uy)
	var ux2 := ux.length_squared()
	ux = (ux / sqrt(ux2)) if ux2 > 1e-10 else Vector3.RIGHT
	var uz := ux.cross(uy)
	if absf(roll_y) > 1e-4:
		var cr := cos(roll_y); var sr := sin(roll_y)
		var nx := ux * cr + uz * sr
		uz = -ux * sr + uz * cr
		ux = nx
	var sx := ux * rad_x
	var sy := uy * (seg_len * len_scale)
	var sz := uz * rad_z
	var o5 := idx * 5
	buf[o5]     = Vector4(sx.x, sy.x, sz.x, a.x)
	buf[o5 + 1] = Vector4(sx.y, sy.y, sz.y, a.y)
	buf[o5 + 2] = Vector4(sx.z, sy.z, sz.z, a.z)
	buf[o5 + 3] = col
	buf[o5 + 4] = cust

static func _ease(mode: int, u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	if mode == 1:
		var inv := 1.0 - t
		return 1.0 - inv * inv
	elif mode == 2:
		var inv := 1.0 - t
		return 1.0 - inv * inv * inv
	elif mode == 3:
		return t * t
	elif mode == 4:
		return t * t * (3.0 - 2.0 * t)
	elif mode == 5:
		return sin(t * PI)
	elif mode == 6:
		var m := t - 1.0
		var v := 1.0 + 2.70158 * m * m * m + 1.70158 * m * m
		return 0.0 if v < 0.0 else v
	return t

static func _alpha_env(u: float, a_in: float, a_out: float) -> float:
	if u <= 0.0 or u >= 1.0:
		return 0.0
	var fi := clampf(u / a_in, 0.0, 1.0) if a_in > 1e-4 else 1.0
	var fo := clampf((1.0 - u) / a_out, 0.0, 1.0) if a_out > 1e-4 else 1.0
	fi = fi * fi * (3.0 - 2.0 * fi)
	fo = fo * fo * (3.0 - 2.0 * fo)
	return fi * fo

static func _alpha_env_fast(u: float, has_ain: bool, inv_ain: float, has_aout: bool, inv_aout: float) -> float:
	if u <= 0.0 or u >= 1.0:
		return 0.0
	var fi := 1.0
	if has_ain:
		fi = u * inv_ain
		if fi > 1.0:
			fi = 1.0
		fi = fi * fi * (3.0 - 2.0 * fi)
	var fo := 1.0
	if has_aout:
		fo = (1.0 - u) * inv_aout
		if fo > 1.0:
			fo = 1.0
		fo = fo * fo * (3.0 - 2.0 * fo)
	return fi * fo

# =========================================================================
# Analytical Multi-Bounce Ground Plane Hit-Time Solver
# (Exact 1:1 parity with pixelfx3d_native.cpp)
# =========================================================================

static func _solve_floor_hit_time(h: float, vy: float, g: float, d: float, inv_d: float, t_hi: float, y_hi_hint: float, iters: int = 2) -> float:
	if t_hi <= 0.0:
		return 0.0
	if h <= 1e-5 and (vy <= -1e-4 or (vy <= 1e-4 and g < -1e-5)):
		return 0.0
	if h < 0.0:
		h = 0.0

	if d <= 1e-4:
		if absf(g) < 1e-5:
			return clampf(-h / vy, 0.0, t_hi) if vy < -1e-5 else 0.0
		var disc := vy * vy - 2.0 * g * h
		if disc < 0.0:
			return t_hi
		var sq := sqrt(disc)
		var t_hit := 0.0
		if vy >= 0.0 and g < 0.0:
			t_hit = (vy + sq) / (-g)
		else:
			var denom := -vy + sq
			t_hit = (2.0 * h) / denom if denom > 1e-6 else 0.0
		return clampf(_sanf(t_hit, 0.0), 0.0, t_hi)

	var lo := 0.0
	var hi := t_hi
	var y_lo := h
	var y_hi := y_hi_hint
	if vy > 0.0 and g < -1e-5:
		var arg := 1.0 + (d * vy) / (-g)
		if is_finite(arg) and arg > 1.0:
			var t_peak := log(arg) * inv_d
			if is_finite(t_peak) and t_peak > 0.0 and t_peak < hi:
				lo = t_peak
				var x0 := d * lo
				var dint0: float; var gd0: float
				if x0 < 0.15:
					dint0 = lo * (1.0 - x0 * (0.5 - x0 * (0.16666666666666666 - x0 * (0.041666666666666664 - x0 * 0.008333333333333333))))
					gd0 = 0.5 * lo * lo * (1.0 - x0 * (0.3333333333333333 - x0 * (0.08333333333333333 - x0 * (0.016666666666666666 - x0 * 0.002777777777777778))))
				else:
					var e0 := 0.0 if x0 >= 16.0 else exp(-x0)
					dint0 = (1.0 - e0) * inv_d
					gd0 = (lo - dint0) * inv_d
				y_lo = h + vy * dint0 + g * gd0

	if y_lo <= 0.0:
		return lo
	if y_hi >= 0.0:
		return hi

	var span_y := y_lo - y_hi
	var t := lo + (hi - lo) * (y_lo / span_y) if span_y > 1e-6 else 0.5 * (lo + hi)
	t = clampf(_sanf(t, 0.5 * (lo + hi)), lo, hi)

	for _iter in iters:
		var x := d * t
		var dint: float; var gdisp: float; var e: float
		if x < 0.15:
			dint = t * (1.0 - x * (0.5 - x * (0.16666666666666666 - x * (0.041666666666666664 - x * 0.008333333333333333))))
			gdisp = 0.5 * t * t * (1.0 - x * (0.3333333333333333 - x * (0.08333333333333333 - x * (0.016666666666666666 - x * 0.002777777777777778))))
			e = 1.0 - x * (1.0 - x * (0.5 - x * (0.16666666666666666 - x * (0.041666666666666664 - x * 0.008333333333333333))))
		else:
			e = 0.0 if x >= 16.0 else exp(-x)
			dint = (1.0 - e) * inv_d
			gdisp = (t - dint) * inv_d
		var yt := h + vy * dint + g * gdisp
		var vyt := vy * e + g * dint
		if absf(yt) < 1e-4:
			break
		if yt > 0.0:
			lo = t
		else:
			hi = t
		var t_next := (t - yt / vyt) if (is_finite(vyt) and vyt < -1e-5) else (0.5 * (lo + hi))
		if not (is_finite(t_next) and t_next > lo and t_next < hi):
			t_next = 0.5 * (lo + hi)
		t = t_next

	return clampf(_sanf(t, 0.0), 0.0, t_hi)

# =========================================================================
# Analytical 3D Scene-Collider Deflection (Zero-alloc flat float SOA)
# =========================================================================

func _apply_scene_colliders_fast(
	lx: float, ly: float, lz: float,
	wpx_in: float, wpy_in: float, wpz_in: float,
	wvx_in: float, wvy_in: float, wvz_in: float,
	is_soft: bool, r1: float, r2: float, r3: float
) -> bool:
	var floor_clamp := minf(wpy_in, 0.03)
	var wpx := wpx_in; var wpy := wpy_in; var wpz := wpz_in
	var wvx := wvx_in; var wvy := wvy_in; var wvz := wvz_in
	var sgx := lx; var sgy := ly; var sgz := lz
	var deflected := false

	for ci in _col_n_shields:
		# Fast 3D AABB reject for shield disc + 0.12 proximity band
		if (sgx < _col_xmin[ci] and wpx < _col_xmin[ci]) or (sgx > _col_xmax[ci] and wpx > _col_xmax[ci]):
			continue
		if (sgz < _col_zmin[ci] and wpz < _col_zmin[ci]) or (sgz > _col_zmax[ci] and wpz > _col_zmax[ci]):
			continue
		if (sgy < _col_ylo_p[ci] and wpy < _col_ylo_p[ci]) or (sgy > _col_yhi_p[ci] and wpy > _col_yhi_p[ci]):
			continue
		var cx := _col_a[ci]; var cy := _col_b[ci]; var cz := _col_c[ci]
		var nx := _col_d[ci]; var ny := _col_e[ci]; var nz := _col_f[ci]
		var rad2 := _col_rad2[ci]

		var d0 := (sgx - cx) * nx + (sgy - cy) * ny + (sgz - cz) * nz
		var d1 := (wpx - cx) * nx + (wpy - cy) * ny + (wpz - cz) * nz

		var hit := false
		var hpx := wpx; var hpy := wpy; var hpz := wpz
		var remx := 0.0; var remy := 0.0; var remz := 0.0

		if d0 >= -0.02 and d1 < 0.05 and (d0 - d1) > 1e-5:
			var t_hit := clampf(d0 / (d0 - d1), 0.0, 1.0)
			var px_h := sgx + (wpx - sgx) * t_hit - cx
			var py_h := sgy + (wpy - sgy) * t_hit - cy
			var pz_h := sgz + (wpz - sgz) * t_hit - cz
			var off_n := px_h * nx + py_h * ny + pz_h * nz
			var tgx := px_h - nx * off_n
			var tgy := py_h - ny * off_n
			var tgz := pz_h - nz * off_n
			if tgx * tgx + tgy * tgy + tgz * tgz <= rad2:
				hit = true
				hpx = cx + tgx; hpy = cy + tgy; hpz = cz + tgz
				remx = wpx - hpx; remy = wpy - hpy; remz = wpz - hpz

		if not hit:
			if d1 >= -0.12 and d1 <= 0.12:
				var vn_chk := wvx * nx + wvy * ny + wvz * nz
				if vn_chk < -1e-4:
					var tgx := (wpx - cx) - nx * d1
					var tgy := (wpy - cy) - ny * d1
					var tgz := (wpz - cz) - nz * d1
					if tgx * tgx + tgy * tgy + tgz * tgz <= rad2:
						hit = true
						hpx = cx + tgx; hpy = cy + tgy; hpz = cz + tgz
						remx = wpx - hpx; remy = wpy - hpy; remz = wpz - hpz

		if hit:
			deflected = true
			var tx_x := _col_tx_x[ci]; var tx_y := _col_tx_y[ci]; var tx_z := _col_tx_z[ci]
			var tz_x := _col_tz_x[ci]; var tz_y := _col_tz_y[ci]; var tz_z := _col_tz_z[ci]
			var spx := hpx + nx * 0.05; var spy := hpy + ny * 0.05; var spz := hpz + nz * 0.05
			var vn := wvx * nx + wvy * ny + wvz * nz
			var rem_n := remx * nx + remy * ny + remz * nz
			var rtx := remx - nx * rem_n; var rty := remy - ny * rem_n; var rtz := remz - nz * rem_n
			var pen := -rem_n if rem_n < 0.0 else 0.0

			if is_soft:
				var otx := hpx - cx; var oty := hpy - cy; var otz := hpz - cz
				var ot_len := sqrt(otx * otx + oty * oty + otz * otz)
				var rdx := tx_x; var rdy := tx_y; var rdz := tx_z
				if ot_len > 1e-5:
					var inv_ot := 1.0 / ot_len
					rdx = otx * inv_ot; rdy = oty * inv_ot; rdz = otz * inv_ot
				var np := pen * 0.18 + 0.03 * r3
				var rp := pen * 0.55
				wpx = spx + rtx * 0.75 + rdx * rp + nx * np
				wpy = spy + rty * 0.75 + rdy * rp + ny * np
				wpz = spz + rtz * 0.75 + rdz * rp + nz * np
				if vn < 0.0:
					var nv := -vn
					wvx = (wvx - nx * vn) + rdx * (nv * 0.45) + nx * (nv * 0.15)
					wvy = (wvy - ny * vn) + rdy * (nv * 0.45) + ny * (nv * 0.15)
					wvz = (wvz - nz * vn) + rdz * (nv * 0.45) + nz * (nv * 0.15)
			else:
				if vn < 0.0:
					var imp := 1.78 * vn
					var scat := (-vn) * 0.24
					var s1 := (r1 - 0.5) * scat; var s2 := (r2 - 0.5) * scat
					wvx = wvx - nx * imp + tx_x * s1 + tz_x * s2
					wvy = wvy - ny * imp + tx_y * s1 + tz_y * s2
					wvz = wvz - nz * imp + tx_z * s1 + tz_z * s2
				if pen > 1e-5:
					var p1 := (r1 - 0.5) * pen * 0.22; var p2 := (r2 - 0.5) * pen * 0.22
					var pn := pen * 0.78
					wpx = spx + rtx * 0.88 + nx * pn + tx_x * p1 + tz_x * p2
					wpy = spy + rty * 0.88 + ny * pn + tx_y * p1 + tz_y * p2
					wpz = spz + rtz * 0.88 + nz * pn + tx_z * p1 + tz_z * p2
				else:
					var pp := maxf(0.0, 0.12 - d1) * 0.78
					var p1 := (r1 - 0.5) * pp * 0.35; var p2 := (r2 - 0.5) * pp * 0.35
					wpx = spx + nx * pp + tx_x * p1 + tz_x * p2
					wpy = spy + ny * pp + tx_y * p1 + tz_y * p2
					wpz = spz + nz * pp + tx_z * p1 + tz_z * p2
				var d_after := (wpx - cx) * nx + (wpy - cy) * ny + (wpz - cz) * nz
				if d_after < 0.05:
					var fix := 0.05 - d_after
					wpx += nx * fix; wpy += ny * fix; wpz += nz * fix
			if wpy < floor_clamp:
				wpy = floor_clamp
			sgx = spx; sgy = spy; sgz = spz

	for ci in range(_col_n_shields, _col_n_cyl_end):
		# Fast exact 3D AABB reject for segment (sg -> wp) vs vertical cylinder
		if (sgx < _col_xmin[ci] and wpx < _col_xmin[ci]) or (sgx > _col_xmax[ci] and wpx > _col_xmax[ci]):
			continue
		if (sgz < _col_zmin[ci] and wpz < _col_zmin[ci]) or (sgz > _col_zmax[ci] and wpz > _col_zmax[ci]):
			continue
		var y_lo_p := _col_ylo_p[ci]; var y_hi_p := _col_yhi_p[ci]
		if (sgy < y_lo_p and wpy < y_lo_p) or (sgy > y_hi_p and wpy > y_hi_p):
			continue
		var cx := _col_a[ci]; var cz := _col_c[ci]
		var rad2 := _col_rad2[ci]
		var surf_r := _col_surf_r[ci]
		var surf_r2 := _col_surf_r2[ci]
		var rest := _col_f[ci]

		var hit := false
		var hit_py := wpy
		var nx := 1.0; var nz := 0.0
		var rem_x := 0.0; var rem_y := 0.0; var rem_z := 0.0

		var sx := sgx - cx; var sz := sgz - cz
		var c_val := sx * sx + sz * sz - rad2
		if c_val >= 0.0:
			var seg_x := wpx - sgx; var seg_y := wpy - sgy; var seg_z := wpz - sgz
			var a_q := seg_x * seg_x + seg_z * seg_z
			if a_q > 1e-5:
				var b_q := 2.0 * (sx * seg_x + sz * seg_z)
				if b_q <= 0.0:
					var disc := b_q * b_q - 4.0 * a_q * c_val
					if disc >= 0.0:
						var t_hit := (-b_q - sqrt(disc)) / (2.0 * a_q)
						if t_hit >= 0.0 and t_hit <= 1.0:
							var hy := sgy + seg_y * t_hit
							if hy >= y_lo_p and hy <= y_hi_p:
								hit = true
								var hpx := sgx + seg_x * t_hit; var hpz := sgz + seg_z * t_hit
								hit_py = hy
								var hx := hpx - cx; var hz := hpz - cz
								var hlen := sqrt(hx * hx + hz * hz)
								if hlen > 1e-5:
									nx = hx / hlen; nz = hz / hlen
								rem_x = wpx - hpx; rem_y = wpy - hit_py; rem_z = wpz - hpz

		if not hit and wpy >= y_lo_p and wpy <= y_hi_p:
			var dx := wpx - cx; var dz := wpz - cz
			var d2 := dx * dx + dz * dz
			if d2 < rad2:
				hit = true
				var pen := surf_r
				if d2 > 1e-10:
					var dlen := sqrt(d2)
					nx = dx / dlen; nz = dz / dlen
					pen = surf_r - dlen
				else:
					var vh2 := wvx * wvx + wvz * wvz
					if vh2 > 1e-6:
						var inv_vh := 1.0 / sqrt(vh2)
						nx = -wvx * inv_vh; nz = -wvz * inv_vh
					else:
						nx = 1.0 if r1 >= 0.5 else -1.0; nz = 0.0
				hit_py = wpy
				rem_x = -nx * pen; rem_y = 0.0; rem_z = -nz * pen

		if hit:
			deflected = true
			var px_surf := cx + nx * surf_r
			var pz_surf := cz + nz * surf_r
			var tx := -nz; var tz := nx
			var vn := wvx * nx + wvz * nz

			if is_soft:
				var vt := wvx * tx + wvz * tz
				var rem_t := rem_x * tx + rem_z * tz
				var rem_in := -(rem_x * nx + rem_z * nz)
				var pen_in := rem_in if rem_in > 0.0 else 0.0
				var wrap_sign := 1.0 if r1 >= 0.5 else -1.0
				if absf(rem_t) > 1e-4:
					wrap_sign = 1.0 if rem_t >= 0.0 else -1.0
				elif absf(vt) > 1e-4:
					wrap_sign = 1.0 if vt >= 0.0 else -1.0
				var wrap_dist := minf(surf_r * 1.4, absf(rem_t) * 0.85 + pen_in * 0.60)
				var wx := px_surf + tx * (wrap_sign * wrap_dist) + nx * (pen_in * 0.15)
				var wz := pz_surf + tz * (wrap_sign * wrap_dist) + nz * (pen_in * 0.15)
				var ox := wx - cx; var oz := wz - cz
				var o2 := ox * ox + oz * oz
				if o2 > 1e-10 and o2 < surf_r2:
					var s_push := surf_r / sqrt(o2)
					wx = cx + ox * s_push; wz = cz + oz * s_push
				wpx = wx
				wpy = hit_py + rem_y * 0.65 + pen_in * (0.28 + 0.18 * r3)
				wpz = wz
				if vn < 0.0:
					wvx = wvx - vn * nx + tx * (wrap_sign * (-vn) * 0.45)
					wvz = wvz - vn * nz + tz * (wrap_sign * (-vn) * 0.45)
					wvy += (-vn) * 0.25
			else:
				if vn < 0.0:
					var imp := (1.0 + rest) * vn
					var scat := (r2 - 0.5) * 0.22 * (-vn)
					wvx = wvx - imp * nx + tx * scat
					wvz = wvz - imp * nz + tz * scat
					wvy += (r3 - 0.35) * 0.16 * (-vn)
				var rem_n := rem_x * nx + rem_z * nz
				var ref_x := 0.0; var ref_y := 0.0; var ref_z := 0.0
				if rem_n < 0.0:
					var pen_in := -rem_n
					ref_x = (rem_x - rem_n * nx) * 0.85 + (pen_in * rest) * nx + tx * ((r2 - 0.5) * 0.18 * pen_in)
					ref_z = (rem_z - rem_n * nz) * 0.85 + (pen_in * rest) * nz + tz * ((r2 - 0.5) * 0.18 * pen_in)
					ref_y = rem_y * 0.85 + pen_in * (r3 - 0.35) * 0.14
				wpx = px_surf + ref_x; wpy = hit_py + ref_y; wpz = pz_surf + ref_z
				var ox := wpx - cx; var oz := wpz - cz
				var o2 := ox * ox + oz * oz
				if o2 < surf_r2:
					if o2 > 1e-10:
						var inv_o := surf_r / sqrt(o2)
						wpx = cx + ox * inv_o; wpz = cz + oz * inv_o
					else:
						wpx = px_surf; wpz = pz_surf
			if wpy < floor_clamp:
				wpy = floor_clamp
			sgx = px_surf; sgy = hit_py; sgz = pz_surf

	for ci in range(_col_n_cyl_end, _collider_count):
		if wpy <= _col_ymax_curb[ci]:
			var cx := _col_a[ci]; var cz := _col_c[ci]
			var dx := wpx - cx; var dz := wpz - cz
			var d2 := dx * dx + dz * dz
			if d2 > _col_rad2[ci]:
				deflected = true
				var inner_r := _col_e[ci]; var rest := _col_f[ci]
				var dlen := sqrt(d2)
				var rx := dx / dlen; var rz := dz / dlen
				var nx := -rx; var nz := -rz
				var over := dlen - inner_r
				var vn := wvx * nx + wvz * nz
				if is_soft:
					var clamp_r := maxf(0.0, inner_r - 0.04)
					wpx = cx + rx * clamp_r; wpz = cz + rz * clamp_r
					wpy += over * 0.25
					if vn < 0.0:
						wvx -= vn * nx; wvz -= vn * nz; wvy += (-vn) * 0.20
				else:
					if vn < 0.0:
						var imp := (1.0 + rest) * vn
						wvx -= imp * nx; wvz -= imp * nz
					var inward := minf(over * rest, inner_r * 0.5)
					var new_r := maxf(0.0, inner_r - 0.03 - inward)
					wpx = cx + rx * new_r; wpz = cz + rz * new_r
				if wpy < floor_clamp:
					wpy = floor_clamp

	# 2nd-pass strict post-deflection non-penetration (cylinders then shields, 1:1 with pixelfx3d_native.cpp)
	if deflected and _collider_count > 1:
		for ci in range(_col_n_shields, _col_n_cyl_end):
			if wpy < _col_ylo_p[ci] or wpy > _col_yhi_p[ci]:
				continue
			var cx := _col_a[ci]; var cz := _col_c[ci]
			var surf_r := _col_surf_r[ci]
			var dx := wpx - cx; var dz := wpz - cz
			var d2 := dx * dx + dz * dz
			if d2 < _col_surf_r2[ci]:
				if d2 > 1e-10:
					var inv_d := surf_r / sqrt(d2)
					wpx = cx + dx * inv_d
					wpz = cz + dz * inv_d
				else:
					wpx = cx + surf_r
		for ci in _col_n_shields:
			var cx := _col_a[ci]; var cy := _col_b[ci]; var cz := _col_c[ci]
			var nx := _col_d[ci]; var ny := _col_e[ci]; var nz := _col_f[ci]
			var d_sh := (wpx - cx) * nx + (wpy - cy) * ny + (wpz - cz) * nz
			if d_sh >= -0.10 and d_sh < 0.05:
				var tgx := (wpx - cx) - nx * d_sh
				var tgy := (wpy - cy) - ny * d_sh
				var tgz := (wpz - cz) - nz * d_sh
				if tgx * tgx + tgy * tgy + tgz * tgz <= _col_rad2[ci]:
					var fix := 0.05 - d_sh
					wpx += nx * fix; wpy += ny * fix; wpz += nz * fix
		if wpy < floor_clamp:
			wpy = floor_clamp

	if not is_finite(wpx + wpy + wpz):
		wpx = wpx_in; wpy = wpy_in; wpz = wpz_in
		deflected = false
	if not is_finite(wvx + wvy + wvz):
		wvx = wvx_in; wvy = wvy_in; wvz = wvz_in

	_out_px = wpx; _out_py = wpy; _out_pz = wpz
	_out_vx = wvx; _out_vy = wvy; _out_vz = wvz
	return deflected

# =========================================================================
# Analytical 3D Particle Intelligence Steering (Zero-alloc flat float math)
# =========================================================================

func _apply_particle_intel_fast(
	wpx_in: float, wpy_in: float, wpz_in: float,
	wvx_in: float, wvy_in: float, wvz_in: float,
	pu: float, age_s: float, idx: int, count: int,
	r1: float, r2: float, r3: float, r4: float,
	is_soft: bool, layer_weight: float
) -> bool:
	var w_eff := _intel_intensity * layer_weight
	if w_eff <= 1e-4:
		return false

	var wpx := wpx_in; var wpy := wpy_in; var wpz := wpz_in
	var wvx := wvx_in; var wvy := wvy_in; var wvz := wvz_in
	var floor_clamp := minf(wpy_in, 0.03)
	var soft_mul := 0.65 if is_soft else 1.0
	var u := clampf(pu if is_finite(pu) else 0.0, 0.0, 1.0)
	var ramp := u * u * (3.0 - 2.0 * u)
	var engage := clampf(0.18 * u + 0.82 * ramp, 0.0, 1.0)

	var ptx := _intel_ex; var pty := _intel_ey; var ptz := _intel_ez
	if _intel_use_lead and _intel_has_ev:
		var dex := ptx - wpx; var dey := pty - wpy; var dez := ptz - wpz
		var dist_e := sqrt(dex * dex + dey * dey + dez * dez)
		var speed_est := maxf(4.5, sqrt(wvx * wvx + wvy * wvy + wvz * wvz))
		var t_lead := clampf(dist_e / speed_est, 0.0, 0.55)
		ptx += _intel_evx * t_lead; pty += _intel_evy * t_lead; ptz += _intel_evz * t_lead

	var dpx := 0.0; var dpy := 0.0; var dpz := 0.0
	var vax := 0.0; var vay := 0.0; var vaz := 0.0
	var activity := 0.0
	var pid := _intel_profile_id
	var frac := float(idx) / float(maxi(1, count))

	if pid == 0:
		var dx := ptx - wpx; var dy := pty - wpy; var dz := ptz - wpz
		var len_t := sqrt(dx * dx + dy * dy + dz * dz)
		if len_t > 0.08:
			var inv_l := 1.0 / len_t
			var pull := minf(0.55, len_t * 0.16) * engage * w_eff * soft_mul
			var ps := pull * inv_l; var vs := pull * 2.2 * inv_l
			dpx += dx * ps; dpy += dy * ps; dpz += dz * ps
			vax += dx * vs; vay += dy * vs; vaz += dz * vs
			activity = clampf(pull * 0.9, 0.0, 0.45)
	elif pid == 1:
		var dx := ptx - wpx; var dy := pty - wpy; var dz := ptz - wpz
		var dist_t := sqrt(dx * dx + dy * dy + dz * dz)
		if dist_t > 0.05:
			var inv_d := 1.0 / dist_t
			var drx := dx * inv_d; var dry := dy * inv_d; var drz := dz * inv_d
			var rfx: float = 0.0; var rfy: float = 1.0; var rfz: float = 0.0
			if absf(dry) >= 0.92:
				rfx = 1.0; rfy = 0.0; rfz = 0.0
			var tx_x := rfy * drz - rfz * dry; var tx_y := rfz * drx - rfx * drz; var tx_z := rfx * dry - rfy * drx
			var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
			if tx2 > 1e-10:
				var inv_tx := 1.0 / sqrt(tx2)
				tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
			else:
				tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
			var tz_x := tx_y * drz - tx_z * dry; var tz_y := tx_z * drx - tx_x * drz; var tz_z := tx_x * dry - tx_y * drx
			var arc_ang := r1 * _TWO_PI + float(idx) * 2.3999632
			var ca := cos(arc_ang); var sa := sin(arc_ang)
			var arc_env := sin(u * PI) * (1.0 - 0.45 * u)
			var arc_amp := minf(1.35, dist_t * 0.28) * (0.45 + 0.55 * r2) * arc_env
			var homing_k := clampf(0.12 + 0.72 * ramp, 0.0, 0.88) * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
			var ldx := tx_x * ca + tz_x * sa; var ldy := tx_y * ca + tz_y * sa; var ldz := tx_z * ca + tz_z * sa
			var lat_s := arc_amp * clampf(w_eff, 0.0, 1.5) * soft_mul
			dpx += dx * homing_k + ldx * lat_s
			dpy += dy * homing_k + ldy * lat_s
			dpz += dz * homing_k + ldz * lat_s
			var chase_spd := (3.8 + 4.2 * ramp) * clampf(w_eff, 0.0, 1.6) * soft_mul
			var lat_v := arc_amp * 2.1
			vax += drx * chase_spd + ldx * lat_v
			vay += dry * chase_spd + ldy * lat_v
			vaz += drz * chase_spd + ldz * lat_v
			activity = clampf(homing_k * 1.35, 0.0, 1.0)
	elif pid == 2:
		var mx := (_intel_cx + ptx) * 0.5
		var my := maxf(0.9, (_intel_cy + pty) * 0.5)
		var mz := (_intel_cz + ptz) * 0.5
		var ax_x := ptx - _intel_cx; var ax_y := pty - _intel_cy; var ax_z := ptz - _intel_cz
		var al2 := ax_x * ax_x + ax_y * ax_y + ax_z * ax_z
		if al2 > 1e-10:
			var inv_a := 1.0 / sqrt(al2)
			ax_x *= inv_a; ax_y *= inv_a; ax_z *= inv_a
		else:
			ax_x = 1.0; ax_y = 0.0; ax_z = 0.0
		var rfx: float = 0.0; var rfy: float = 1.0; var rfz: float = 0.0
		if absf(ax_y) >= 0.92:
			rfx = 1.0; rfy = 0.0; rfz = 0.0
		var tx_x := rfy * ax_z - rfz * ax_y; var tx_y := rfz * ax_x - rfx * ax_z; var tx_z := rfx * ax_y - rfy * ax_x
		var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
		if tx2 > 1e-10:
			var inv_tx := 1.0 / sqrt(tx2)
			tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
		else:
			tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
		var tz_x := tx_y * ax_z - tx_z * ax_y; var tz_y := tx_z * ax_x - tx_x * ax_z; var tz_z := tx_x * ax_y - tx_y * ax_x
		var phi := float(idx) * 2.3999632 + age_s * (3.8 + 1.6 * r3) + _intel_fx_phase_tau
		var cp := cos(phi); var sp := sin(phi)
		var rad := (0.55 + 1.15 * r2) * (1.15 - 0.55 * ramp)
		var along := (r1 - 0.5) * 1.6 * (1.0 - 0.5 * ramp)
		var opx := mx + ax_x * along + (tx_x * cp + tz_x * sp) * rad
		var opy := my + ax_y * along + (tx_y * cp + tz_y * sp) * rad
		var opz := mz + ax_z * along + (tx_z * cp + tz_z * sp) * rad
		var blend := clampf(0.18 + 0.62 * ramp, 0.0, 0.82) * clampf(w_eff * 0.62, 0.0, 1.0) * soft_mul
		var dfx := opx - wpx; var dfy := opy - wpy; var dfz := opz - wpz
		dpx += dfx * blend; dpy += dfy * blend; dpz += dfz * blend
		var t_mul := rad * 4.2 * blend; var d_mul := 2.0 * blend
		vax += (tx_x * (-sp) + tz_x * cp) * t_mul + dfx * d_mul
		vay += (tx_y * (-sp) + tz_y * cp) * t_mul + dfy * d_mul
		vaz += (tx_z * (-sp) + tz_z * cp) * t_mul + dfz * d_mul
		activity = clampf(blend * 1.25, 0.0, 1.0)
	elif pid == 3:
		var tbx := _intel_btx - wpx; var tby := _intel_bty - wpy; var tbz := _intel_btz - wpz
		var dist_b2 := tbx * tbx + tby * tby + tbz * tbz
		var bv_len := _intel_bv_len
		var bdx: float; var bdy: float; var bdz: float
		var tx_x: float; var tx_y: float; var tx_z: float
		var tz_x: float; var tz_y: float; var tz_z: float
		if _intel_bv_use_vel:
			bdx = _intel_bv_dx; bdy = _intel_bv_dy; bdz = _intel_bv_dz
			tx_x = _intel_bv_tx_x; tx_y = _intel_bv_tx_y; tx_z = _intel_bv_tx_z
			tz_x = _intel_bv_tz_x; tz_y = _intel_bv_tz_y; tz_z = _intel_bv_tz_z
		else:
			var fbx := ptx - _intel_cx; var fby := pty - _intel_cy; var fbz := ptz - _intel_cz
			var fb2 := fbx * fbx + fby * fby + fbz * fbz
			if fb2 > 1e-10:
				var inv_fb := 1.0 / sqrt(fb2)
				bdx = fbx * inv_fb; bdy = fby * inv_fb; bdz = fbz * inv_fb
			else:
				bdx = 1.0; bdy = 0.0; bdz = 0.0
			var rfx: float = 0.0; var rfy: float = 1.0; var rfz: float = 0.0
			if absf(bdy) >= 0.92:
				rfx = 1.0; rfy = 0.0; rfz = 0.0
			tx_x = rfy * bdz - rfz * bdy; tx_y = rfz * bdx - rfx * bdz; tx_z = rfx * bdy - rfy * bdx
			var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
			if tx2 > 1e-10:
				var inv_tx := 1.0 / sqrt(tx2)
				tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
			else:
				tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
			tz_x = tx_y * bdz - tx_z * bdy; tz_y = tx_z * bdx - tx_x * bdz; tz_z = tx_x * bdy - tx_y * bdx
		var prox := 1.0 / (1.0 + dist_b2 * 0.14)
		var entrain := clampf((0.28 + 0.72 * prox) * engage * clampf(w_eff * 0.70, 0.0, 1.1) * soft_mul, 0.0, 0.88)
		var sw_ang := r1 * _TWO_PI + age_s * 7.5 + float(idx) * 1.618034
		var cs := cos(sw_ang); var ss := sin(sw_ang)
		var sw_rad := (0.12 + 0.34 * r2) * (1.0 - 0.35 * u)
		var wake_k := -0.35 * u * (0.5 + 0.5 * r3) * clampf(bv_len * 0.12, 0.4, 2.2)
		var tpx := _intel_btx + bdx * wake_k + (tx_x * cs + tz_x * ss) * sw_rad
		var tpy := _intel_bty + bdy * wake_k + (tx_y * cs + tz_y * ss) * sw_rad
		var tpz := _intel_btz + bdz * wake_k + (tx_z * cs + tz_z * ss) * sw_rad
		var ek := entrain * 0.68
		var bvk := 0.045 * engage * clampf(w_eff, 0.0, 1.5) * soft_mul
		dpx += (tpx - wpx) * ek + _intel_bvx * bvk
		dpy += (tpy - wpy) * ek + _intel_bvy * bvk
		dpz += (tpz - wpz) * ek + _intel_bvz * bvk
		var bv_v := 0.48 * entrain; var sw_v := 3.2 * entrain
		vax += _intel_bvx * bv_v + (tx_x * (-ss) + tz_x * cs) * sw_v
		vay += _intel_bvy * bv_v + (tx_y * (-ss) + tz_y * cs) * sw_v
		vaz += _intel_bvz * bv_v + (tx_z * (-ss) + tz_z * cs) * sw_v
		activity = clampf(entrain * 1.2 + bv_len * 0.03, 0.0, 1.0)
	elif pid == 4:
		var cx := _intel_cx * 0.35 + ptx * 0.65
		var cy := maxf(0.85, _intel_cy * 0.35 + pty * 0.65)
		var cz := _intel_cz * 0.35 + ptz * 0.65
		var rx := wpx - cx; var rz := wpz - cz
		var r_xz := sqrt(rx * rx + rz * rz)
		var base_ang := atan2(rz, rx) if r_xz > 1e-4 else (r1 * _TWO_PI)
		var new_ang := base_ang + (2.6 + 3.4 * r2) * u * clampf(w_eff, 0.0, 1.5)
		var cn := cos(new_ang); var sn := sin(new_ang)
		var w_vor := clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		if u < 0.62:
			var s_in := u / 0.62
			var target_r := maxf(0.12, r_xz * (1.0 - 0.72 * (s_in * s_in) * w_vor))
			var target_y := lerpf(wpy, cy + (r3 - 0.5) * 0.45, 0.55 * s_in * w_vor)
			dpx += (cx + cn * target_r) - wpx
			dpy += target_y - wpy
			dpz += (cz + sn * target_r) - wpz
			var v_s := s_in * clampf(w_eff * 0.6, 0.0, 1.0) * soft_mul
			vax += (-sn * 4.5 - cn * 2.4) * v_s
			vay += (cy - wpy) * 2.0 * v_s
			vaz += (cn * 4.5 - sn * 2.4) * v_s
			activity = clampf(s_in * 0.9, 0.0, 1.0)
		else:
			var s_out := (u - 0.62) / 0.38
			var collapse_r := maxf(0.14, r_xz * (1.0 - 0.72 * w_vor))
			var sling_r := collapse_r + s_out * s_out * (1.8 + 1.4 * r4) * clampf(w_eff * 0.75, 0.0, 1.4) * soft_mul
			dpx += (cx + cn * sling_r) - wpx
			dpy += lerpf(cy + 0.15, wpy + 0.45 * s_out, s_out) - wpy
			dpz += (cz + sn * sling_r) - wpz
			var v_s := clampf(w_eff * 0.65, 0.0, 1.2) * soft_mul
			vax += (cn * 6.5 - sn * 3.5) * v_s
			vay += 1.4 * s_out * v_s
			vaz += (sn * 6.5 + cn * 3.5) * v_s
			activity = 1.0
	elif pid == 5:
		if _intel_shield_active:
			var tsx := wpx - _intel_sx; var tsy := wpy - _intel_sy; var tsz := wpz - _intel_sz
			var d_s2 := tsx * tsx + tsy * tsy + tsz * tsz
			if d_s2 < 4.6225: # 2.15 * 2.15
				var d_s := sqrt(d_s2)
				var falloff := 1.0 - d_s / 2.15
				var nox := 0.0; var noy := 1.0; var noz := 0.0
				if d_s > 1e-4:
					var inv_ds := 1.0 / d_s
					nox = tsx * inv_ds; noy = tsy * inv_ds; noz = tsz * inv_ds
				var flank_sign := 1.0 if r1 >= 0.5 else -1.0
				var p_scale := falloff * falloff * 1.45 * clampf(w_eff, 0.0, 1.6) * soft_mul
				var px_p := (nox * 0.55 + _intel_side_x * flank_sign * 0.85) * p_scale
				var py_p := (noy * 0.55 + 0.35 + 0.25 * r2) * p_scale
				var pz_p := (noz * 0.55 + _intel_side_z * flank_sign * 0.85) * p_scale
				dpx += px_p; dpy += py_p; dpz += pz_p
				vax += px_p * 4.5; vay += py_p * 4.5; vaz += pz_p * 4.5
				activity = clampf(falloff * 1.35, 0.0, 1.0)
		var dx := ptx - wpx; var dy := pty - wpy; var dz := ptz - wpz
		var dist_t := sqrt(dx * dx + dy * dy + dz * dz)
		if dist_t > 0.1:
			var inv_d := 1.0 / dist_t
			var pull := minf(0.85, dist_t * 0.25) * engage * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
			var ps := pull * inv_d; var vs := pull * 2.5 * inv_d
			dpx += dx * ps; dpy += dy * ps; dpz += dz * ps
			vax += dx * vs; vay += dy * vs; vaz += dz * vs
	elif pid == 6:
		var rlx := ptx + 1.4; var rly := maxf(1.1, pty + 0.4); var rlz := ptz + 1.8
		var best_d2 := 1e9
		for ci in range(_col_n_shields, _col_n_cyl_end):
			var dax := _col_a[ci] - ptx; var day := _col_mid_y[ci] - pty; var daz := _col_c[ci] - ptz
			var d2 := dax * dax + day * day + daz * daz
			if d2 > 0.64 and d2 < best_d2:
				best_d2 = d2
				rlx = _col_a[ci]; rly = _col_mid_y[ci]; rlz = _col_c[ci]
		var s_leg: float
		var pax: float; var pay: float; var paz: float
		var ldx: float; var ldy: float; var ldz: float
		if u < 0.58:
			s_leg = u / 0.58
			pax = _intel_btx + (ptx - _intel_btx) * s_leg
			pay = _intel_bty + (pty - _intel_bty) * s_leg
			paz = _intel_btz + (ptz - _intel_btz) * s_leg
			var d01x := ptx - _intel_btx; var d01y := pty - _intel_bty; var d01z := ptz - _intel_btz
			var l2 := d01x * d01x + d01y * d01y + d01z * d01z
			if l2 > 1e-10:
				var inv_l := 1.0 / sqrt(l2)
				ldx = d01x * inv_l; ldy = d01y * inv_l; ldz = d01z * inv_l
			else:
				ldx = 1.0; ldy = 0.0; ldz = 0.0
		else:
			s_leg = (u - 0.58) / 0.42
			pax = ptx + (rlx - ptx) * s_leg
			pay = pty + (rly - pty) * s_leg
			paz = ptz + (rlz - ptz) * s_leg
			var d12x := rlx - ptx; var d12y := rly - pty; var d12z := rlz - ptz
			var l2 := d12x * d12x + d12y * d12y + d12z * d12z
			if l2 > 1e-10:
				var inv_l := 1.0 / sqrt(l2)
				ldx = d12x * inv_l; ldy = d12y * inv_l; ldz = d12z * inv_l
			else:
				ldx = 0.0; ldy = 0.0; ldz = 1.0
		var rfx: float = 0.0; var rfy: float = 1.0; var rfz: float = 0.0
		if absf(ldy) >= 0.92:
			rfx = 1.0; rfy = 0.0; rfz = 0.0
		var tx_x := rfy * ldz - rfz * ldy; var tx_y := rfz * ldx - rfx * ldz; var tx_z := rfx * ldy - rfy * ldx
		var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
		if tx2 > 1e-10:
			var inv_tx := 1.0 / sqrt(tx2)
			tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
		else:
			tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
		var tz_x := tx_y * ldz - tx_z * ldy; var tz_y := tx_z * ldx - tx_x * ldz; var tz_z := tx_x * ldy - tx_y * ldx
		var step_phase := floorf(s_leg * 6.0) + float(idx & 7)
		var zig_ang := step_phase * 1.91 + r1 * _TWO_PI
		var cz_a := cos(zig_ang); var sz_a := sin(zig_ang)
		var zig_amp := sin(s_leg * PI) * (0.22 + 0.32 * r2)
		var zdx := tx_x * cz_a + tz_x * sz_a; var zdy := tx_y * cz_a + tz_y * sz_a; var zdz := tx_z * cz_a + tz_z * sz_a
		pax += zdx * zig_amp; pay += zdy * zig_amp; paz += zdz * zig_amp
		var blend := clampf(0.22 + 0.64 * ramp, 0.0, 0.86) * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		dpx += (pax - wpx) * blend; dpy += (pay - wpy) * blend; dpz += (paz - wpz) * blend
		vax += (ldx * 5.2 + zdx * 2.2) * blend
		vay += (ldy * 5.2 + zdy * 2.2) * blend
		vaz += (ldz * 5.2 + zdz * 2.2) * blend
		activity = clampf(blend * 1.3, 0.0, 1.0)
	elif pid == 7:
		var dx := ptx - wpx; var dy := pty - wpy; var dz := ptz - wpz
		var dist_t := sqrt(dx * dx + dy * dy + dz * dz)
		var hx: float; var hy: float; var hz: float
		if dist_t > 0.1:
			var inv_d := 1.0 / dist_t
			hx = dx * inv_d; hy = dy * inv_d; hz = dz * inv_d
		else:
			var fbx := ptx - _intel_cx; var fby := pty - _intel_cy; var fbz := ptz - _intel_cz
			var fb2 := fbx * fbx + fby * fby + fbz * fbz
			if fb2 > 1e-10:
				var inv_fb := 1.0 / sqrt(fb2)
				hx = fbx * inv_fb; hy = fby * inv_fb; hz = fbz * inv_fb
			else:
				hx = 1.0; hy = 0.0; hz = 0.0
		var rfx: float = 0.0; var rfy: float = 1.0; var rfz: float = 0.0
		if absf(hy) >= 0.92:
			rfx = 1.0; rfy = 0.0; rfz = 0.0
		var tx_x := rfy * hz - rfz * hy; var tx_y := rfz * hx - rfx * hz; var tx_z := rfx * hy - rfy * hx
		var tx2 := tx_x * tx_x + tx_y * tx_y + tx_z * tx_z
		if tx2 > 1e-10:
			var inv_tx := 1.0 / sqrt(tx2)
			tx_x *= inv_tx; tx_y *= inv_tx; tx_z *= inv_tx
		else:
			tx_x = 1.0; tx_y = 0.0; tx_z = 0.0
		var tz_x := tx_y * hz - tx_z * hy; var tz_y := tx_z * hx - tx_x * hz; var tz_z := tx_x * hy - tx_y * hx
		var wave_p := _intel_fx_phase_tau + age_s * 3.1 - frac * 2.4
		var sw_x := sin(wave_p) * 0.72 + 0.28 * cos(wave_p * 1.7 + r1 * 1.2)
		var sw_y := cos(wave_p * 0.85) * 0.48 + 0.22 * sin(wave_p * 1.9 + r2 * 1.2)
		var sw_z := sin(wave_p * 1.15 + PI * 0.5) * 0.72
		var sep_ang := float(idx) * 2.3999632 + r3 * 0.6
		var sep_r := 0.28 + 0.48 * sqrt(r4)
		var coh_pull := minf(1.8, dist_t * 0.48) * engage
		var w_flock := clampf(w_eff * 0.68, 0.0, 1.2) * soft_mul
		var lat_x := sw_x * 0.75 + cos(sep_ang) * sep_r * 0.45
		var lat_z := sw_z * 0.75 + sin(sep_ang) * sep_r * 0.45
		dpx += (hx * coh_pull + tx_x * lat_x + tz_x * lat_z) * w_flock
		dpy += (hy * coh_pull + tx_y * lat_x + tz_y * lat_z + sw_y * 0.55) * w_flock
		dpz += (hz * coh_pull + tx_z * lat_x + tz_z * lat_z) * w_flock
		var cw1 := cos(wave_p) * 2.4
		var cw2 := cos(wave_p * 1.15 + PI * 0.5) * 2.4
		var v_s := engage * w_flock
		vax += (hx * 4.4 + tx_x * cw1 + tz_x * cw2) * v_s
		vay += (hy * 4.4 + tx_y * cw1 + tz_y * cw2) * v_s
		vaz += (hz * 4.4 + tx_z * cw1 + tz_z * cw2) * v_s
		activity = clampf(engage * w_flock * 1.15, 0.0, 1.0)
	else:
		var thx := ptx - _intel_cx; var thz := ptz - _intel_cz
		var th2 := thx * thx + thz * thz
		var tdx := 1.0; var tdz := 0.0
		if th2 > 1e-10:
			var inv_th := 1.0 / sqrt(th2)
			tdx = thx * inv_th; tdz = thz * inv_th
		var threat_ang := atan2(tdz, tdx)
		var base_a := frac * _TWO_PI + age_s * 2.1 + _intel_fx_phase_tau
		var biased_a := base_a - 0.58 * sin(base_a - threat_ang)
		var cb := cos(biased_a); var sb := sin(biased_a)
		var guard_r := 0.85 + 0.55 * r2
		var guard_y := maxf(0.25, _intel_cy + 0.45 + (r3 - 0.35) * 1.15 + 0.18 * sin(biased_a * 2.0 + age_s * 3.0))
		var blend := clampf(0.20 + 0.62 * ramp, 0.0, 0.82) * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		dpx += (_intel_cx + cb * guard_r + tdx * 0.38 - wpx) * blend
		dpy += (guard_y - wpy) * blend
		dpz += (_intel_cz + sb * guard_r + tdz * 0.38 - wpz) * blend
		vax += (-sb * 3.0 + tdx * 1.2) * blend
		vaz += (cb * 3.0 + tdz * 1.2) * blend
		activity = clampf(blend * 1.15, 0.0, 1.0)

	if _intel_use_wave:
		var w_ang := _intel_fx_phase_tau + age_s * 3.6 + frac * 1.85
		var w_scale := (0.10 if pid == 7 else 0.20) * engage * clampf(w_eff * 0.65, 0.0, 1.0) * soft_mul
		var sw := sin(w_ang); var cw := cos(w_ang)
		dpx += sw * w_scale
		dpy += sin(w_ang * 1.3 + r1 * 1.5) * (w_scale * 0.55)
		dpz += cw * w_scale
		vax += cw * 3.6 * w_scale
		vaz += -sw * 3.6 * w_scale

	wpx += dpx; wpy += dpy; wpz += dpz
	wvx += vax; wvy += vay; wvz += vaz

	if _intel_use_avoid and _col_n_cyl_end > 0:
		var avoid_gain := 1.85 if pid == 5 else 1.0
		var avoid_w := clampf(w_eff * 0.75, 0.0, 1.4) * soft_mul * avoid_gain
		if avoid_w > 1e-4:
			for ci in _col_n_shields:
				if wpx < _col_axmin[ci] or wpx > _col_axmax[ci] or wpz < _col_azmin[ci] or wpz > _col_azmax[ci]:
					continue
				var ox := wpx - _col_a[ci]; var oy := wpy - _col_b[ci]; var oz := wpz - _col_c[ci]
				var nx := _col_d[ci]; var ny := _col_e[ci]; var nz := _col_f[ci]
				var dn := ox * nx + oy * ny + oz * nz
				var adn := absf(dn)
				if adn < 1.15:
					var tgx := ox - nx * dn; var tgy := oy - ny * dn; var tgz := oz - nz * dn
					var t2 := tgx * tgx + tgy * tgy + tgz * tgz
					if t2 < _col_infl_r2[ci]:
						var t_len := sqrt(t2)
						var pot := (1.0 - adn / 1.15) * (1.0 - t_len / _col_infl_r[ci])
						var tdx := 0.0; var tdy := 1.0; var tdz := 0.0
						if t_len > 1e-4:
							var inv_t := 1.0 / t_len
							tdx = tgx * inv_t; tdy = tgy * inv_t; tdz = tgz * inv_t
						var n_sign := 0.65 if dn >= 0.0 else -0.65
						var pk := pot * 0.85 * avoid_w
						var spx := (tdx * 0.75 + nx * n_sign) * pk
						var spy := (tdy * 0.75 + ny * n_sign) * pk
						var spz := (tdz * 0.75 + nz * n_sign) * pk
						wpx += spx; wpy += spy; wpz += spz
						wvx += spx * 3.8; wvy += spy * 3.8; wvz += spz * 3.8
						activity = maxf(activity, clampf(pot * 1.4, 0.0, 1.0))
			var skip_enemy_cyl := (pid == 1 or pid == 6)
			for ci in range(_col_n_shields, _col_n_cyl_end):
				if wpx < _col_axmin[ci] or wpx > _col_axmax[ci] or wpz < _col_azmin[ci] or wpz > _col_azmax[ci]:
					continue
				if wpy < _col_b[ci] - 0.35 or wpy > _col_d[ci] + 0.35:
					continue
				var cx := _col_a[ci]; var cz := _col_c[ci]
				if skip_enemy_cyl:
					var ex := cx - _intel_ex; var ez := cz - _intel_ez
					if ex * ex + ez * ez < 0.36:
						continue
				var dx := wpx - cx; var dz := wpz - cz
				var d2 := dx * dx + dz * dz
				if d2 < _col_infl_r2[ci]:
					var d_len := sqrt(d2)
					var nx := 1.0; var nz := 0.0
					if d_len > 1e-4:
						var inv_d := 1.0 / d_len
						nx = dx * inv_d; nz = dz * inv_d
					else:
						nx = 1.0 if r1 >= 0.5 else -1.0; nz = 0.0
					var pot := 1.0 - d_len / _col_infl_r[ci]
					var tx := -nz; var tz := nx
					var vt := wvx * tx + wvz * tz
					var slip_sign := (1.0 if vt >= 0.0 else -1.0) if absf(vt) > 1e-4 else (1.0 if r2 >= 0.5 else -1.0)
					var push_r := pot * pot * 0.72 * avoid_w
					var push_t := pot * 0.42 * avoid_w * slip_sign
					var px_add := nx * push_r + tx * push_t
					var pz_add := nz * push_r + tz * push_t
					wpx += px_add; wpz += pz_add
					wvx += px_add * 3.5; wvz += pz_add * 3.5
					activity = maxf(activity, clampf(pot * 1.25, 0.0, 1.0))

	if wpy < floor_clamp:
		wpy = floor_clamp
		if wvy < 0.0:
			wvy = 0.0

	if not is_finite(wpx + wpy + wpz):
		return false
	if not is_finite(wvx + wvy + wvz):
		wvx = wvx_in; wvy = wvy_in; wvz = wvz_in

	_out_px = wpx; _out_py = wpy; _out_pz = wpz
	_out_vx = wvx; _out_vy = wvy; _out_vz = wvz
	_out_energy_boost = clampf(1.0 + 0.38 * activity, 1.0, 1.38) if _intel_use_hdr else 1.0
	return true
