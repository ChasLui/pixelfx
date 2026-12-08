extends RefCounted

# ==============================================================================
# Real-Time 3D Combat Arena Physics & Collision Engine (WebGL 2.0 + Metal 4.0)
# - Zero-Allocation 3D Spatial-Hash Broadphase (512-bucket flat SOA, 0.65m cell)
#   + Rigid-Body Debris-vs-Debris Baumgarte + Coulomb + Spin Coupling (256 pool)
# - Analytical Swept-Segment CCD (Debris & Sparks vs Shields, Blades, Pillars,
#   Plinths, Braziers, Fallen Drums, Masonry Slabs & 20 Perimeter Curbs)
# - High-Energy Secondary Fracture (Shattering) into 2-3 high-spin splinters
# - Articulated Multi-Primitive Knight Colliders (Torso Capsule, Helm Sphere,
#   Gothic Heater Shield OBB, Swept Greatsword Capsule) + Geometric Weapon
#   Contact Solver (blade-vs-blade, blade-vs-shield, blade-vs-armor, blade-vs-floor)
# - 28 Ambient Loose Basalt Pebbles with collision-driven sleep-island wake-up
# - High-Velocity Ricochet Spark & Floor-Dust Solver (384 pool, full geometry CCD)
# - Real-Time 3D Verlet Cloth-vs-Geometry (2 Gothic Banners vs flagpoles,
#   cylinders, knight capsules, fast flying debris momentum transfer, floor friction)
# - Zero-Allocation Contact Impact Flash/Ring MultiMesh (64 pool, surface-aligned)
# - 6-DOF Second-Order Spring-Damper Camera Physics
# - Zero RigidBody3D, zero hot-loop heap allocations, deterministic/scrubbable
# ==============================================================================

const MESHES = preload("res://addons/pixelfx3d/core/meshes_3d.gd")
const SHADERS = preload("res://addons/pixelfx3d/core/shaders_3d.gd")

const MAX_DEBRIS := 256
const AMBIENT_PEBBLE_COUNT := 28
const MAX_SPARKS := 384
const MAX_CONTACT_MARKS := 64
const INSTANCE_STRIDE := 20

const GRID_CELL_SIZE := 0.65
const GRID_INV_CELL := 1.0 / 0.65
const GRID_TABLE_SIZE := 512
const GRID_TABLE_MASK := 511

const WEAPON_CONTACT_COOLDOWN := 0.055
const BRAZIER_EMBER_COOLDOWN := 0.035

const MAX_SUBSTEP := 1.0 / 60.0
const MAX_SUBSTEPS_PER_CALL := 2
const GRAVITY := 18.5
const SPARK_GRAVITY := 14.2
const SPARK_FLOOR_RESTITUTION := 0.62

const BANNER_COUNT := 2
const BANNER_COLS := 6
const BANNER_ROWS := 9
const BANNER_VERTS := BANNER_COLS * BANNER_ROWS # 54 per banner
const TOTAL_CLOTH_VERTS := BANNER_COUNT * BANNER_VERTS # 108 total
const BANNER_WIDTH := 1.12
const BANNER_HEIGHT := 2.42
const BANNER_TOP_Y := 3.84
const CLOTH_ITERATIONS := 3

# Debris visual material styles (packed in INSTANCE_CUSTOM.x)
const STYLE_BASALT_MAGMA := 0
const STYLE_ICE_CRYSTAL := 1
const STYLE_IRON_CHARCOAL := 2
const STYLE_ARCANE_RUNE := 3
const STYLE_HOLY_GOLD := 4
const STYLE_ABYSS_OBSIDIAN := 5

# Spark visual styles (packed in INSTANCE_CUSTOM.y)
const SPARK_NEEDLE := 0
const SPARK_EMBER := 1
const SPARK_DUST := 2

# Contact impact mark styles (packed in INSTANCE_CUSTOM.y)
const MARK_FLOOR := 0
const MARK_SHIELD := 1
const MARK_CLASH := 2
const MARK_CHIP := 3

const FIELD_SHOCKWAVE := "shockwave"
const FIELD_VORTEX := "vortex_suction"
const FIELD_DIRECTIONAL := "directional_gust"
const FIELD_CRATER := "crater_upheaval"
const FIELD_CLASH := "clash_deflect"
const FIELD_FROST := "frost_shatter"
const FIELD_SKY := "sky_impact"
const FIELD_CEREMONIAL := "ceremonial_updraft"
const FIELD_AMBIENT := "ambient_wind"

const FF_SHOCKWAVE := 0
const FF_VORTEX := 1
const FF_DIRECTIONAL := 2
const FF_CRATER := 3
const FF_CLASH := 4
const FF_FROST := 5
const FF_SKY := 6
const FF_CEREMONIAL := 7
const FF_AMBIENT := 8

# --- Engine state ---
var _enabled: bool = true
var _attached: bool = false
var _is_web: bool = false
var _web_frame: int = 0
var _web_full_accum: float = 0.0
var _web_first_step: bool = true
var _in_presample: bool = false
var _rng_state: int = 0x51A7F00D

# --- Complete Arena Geometry Colliders (SOA, sorted by ascending inner_r) ---
var _floor_y: float = 0.0
var _arena_radius: float = 30.0
var _cyl_pos: PackedVector3Array = PackedVector3Array()
var _cyl_rad: PackedFloat32Array = PackedFloat32Array()
var _cyl_h: PackedFloat32Array = PackedFloat32Array()
var _cyl_is_brazier: PackedByteArray = PackedByteArray()
var _cyl_bowl_y: PackedFloat32Array = PackedFloat32Array()
var _cyl_bowl_r: PackedFloat32Array = PackedFloat32Array()
var _cyl_max_r: PackedFloat32Array = PackedFloat32Array()
var _cyl_inner_r: PackedFloat32Array = PackedFloat32Array()
var _cyl_min_inner_r: float = 1e9

var _drum_a: PackedVector3Array = PackedVector3Array()
var _drum_b: PackedVector3Array = PackedVector3Array()
var _drum_rad: PackedFloat32Array = PackedFloat32Array()
var _drum_mid: PackedVector3Array = PackedVector3Array()
var _drum_bound_r: PackedFloat32Array = PackedFloat32Array()
var _drum_inner_r: PackedFloat32Array = PackedFloat32Array()
var _drum_min_inner_r: float = 1e9

var _box_pos: PackedVector3Array = PackedVector3Array()
var _box_half: PackedVector3Array = PackedVector3Array()
var _box_cos: PackedFloat32Array = PackedFloat32Array()
var _box_sin: PackedFloat32Array = PackedFloat32Array()
var _box_bound_r: PackedFloat32Array = PackedFloat32Array()
var _box_inner_r: PackedFloat32Array = PackedFloat32Array()
var _box_min_inner_r: float = 1e9
var _static_min_inner_r: float = 1e9

var _banner_near_cyls: Array[PackedInt32Array] = []

# --- Scene nodes & rendering buffers ---
var _root: Node3D = null
var _debris_mmi: MultiMeshInstance3D = null
var _debris_mm: MultiMesh = null
var _debris_rid: RID = RID()
var _debris_buf: PackedFloat32Array = PackedFloat32Array()
var _debris_cap: int = MAX_DEBRIS
var _prev_debris_cnt: int = -1
var _debris_packed_idx: PackedInt32Array = PackedInt32Array()
var _debris_awake_packed: int = 0
var _debris_buf_dirty: bool = true

var _sparks_mmi: MultiMeshInstance3D = null
var _sparks_mm: MultiMesh = null
var _sparks_rid: RID = RID()
var _sparks_buf: PackedFloat32Array = PackedFloat32Array()
var _sparks_cap: int = MAX_SPARKS
var _prev_sparks_cnt: int = -1
var _sparks_packed_idx: PackedInt32Array = PackedInt32Array()

var _marks_mmi: MultiMeshInstance3D = null
var _marks_mm: MultiMesh = null
var _marks_rid: RID = RID()
var _marks_buf: PackedFloat32Array = PackedFloat32Array()
var _marks_cap: int = MAX_CONTACT_MARKS
var _prev_marks_cnt: int = -1

var _banner_meshes: Array[ArrayMesh] = []
var _banner_nodes: Array[MeshInstance3D] = []
var _banner_verts_buf: Array[PackedVector3Array] = []
var _banner_norms_buf: Array[PackedVector3Array] = []
var _banner_uvs: PackedVector2Array = PackedVector2Array()
var _banner_indices: PackedInt32Array = PackedInt32Array()
var _banner_cloth_mesh: ArrayMesh = null
var _banner_cloth_node: MeshInstance3D = null
var _banner_cloth_rid: RID = RID()
var _banner_uvs_all: PackedVector2Array = PackedVector2Array()
var _banner_indices_all: PackedInt32Array = PackedInt32Array()
var _banner_c0_init: PackedFloat32Array = PackedFloat32Array()
var _banner_attr_bytes: PackedByteArray = PackedByteArray()
var _banner_dynamic_ok: bool = false

# --- Active effect parameters ---
var _fx_id: String = ""
var _fx_origin: Vector3 = Vector3.ZERO
var _fx_duration: float = 1.6
var _fx_hit_time: float = 0.25
var _fx_shake: float = 0.35
var _fx_scale: float = 1.0
var _fx_flags: int = 0
var _is_stress: bool = false

var _field_kind: String = FIELD_AMBIENT
var _field_kind_id: int = FF_AMBIENT
var _debris_style: int = STYLE_BASALT_MAGMA
var _theme_color: Color = Color(1.0, 0.48, 0.16, 1.0)
var _spark_color: Color = Color(1.0, 0.72, 0.28, 1.0)
var _dust_color: Color = Color(0.52, 0.46, 0.40, 1.0)

var _sim_time: float = 0.0
var _last_fx_time: float = 0.0
var _hit_triggered: bool = false
var _pre_tremor_done: bool = false
var _next_emit_t: float = 0.0
var _bounces_total: int = 0
var _contacts_total: int = 0
var _debris_pairs_total: int = 0
var _weapon_contacts_total: int = 0
var _shatters_total: int = 0
var _active_debris_count: int = 0
var _active_sparks_count: int = 0
var _active_marks_count: int = 0

# --- Deterministic Contact Throttles (indexed in _sim_time) ---
var _cd_blade_blade: float = -1.0
var _cd_c_blade_shield: float = -1.0
var _cd_e_blade_shield: float = -1.0
var _cd_c_blade_armor: float = -1.0
var _cd_e_blade_armor: float = -1.0
var _cd_c_blade_floor: float = -1.0
var _cd_e_blade_floor: float = -1.0
var _cd_brazier_ember: float = -1.0

# --- Blast wavefront state ---
var _wave_active: bool = false
var _wave_t0: float = 0.0
var _wave_origin: Vector3 = Vector3.ZERO
var _wave_speed: float = 14.0
var _wave_strength: float = 18.0
var _wave_thickness: float = 2.6

# --- Zero-Allocation 3D Spatial Hash Broadphase SOA ---
var _grid_head: PackedInt32Array = PackedInt32Array()
var _grid_next: PackedInt32Array = PackedInt32Array()
var _d_cell_x: PackedInt32Array = PackedInt32Array()
var _d_cell_y: PackedInt32Array = PackedInt32Array()
var _d_cell_z: PackedInt32Array = PackedInt32Array()
var _active_d_list: PackedInt32Array = PackedInt32Array()
var _active_d_n: int = 0
var _awake_d_list: PackedInt32Array = PackedInt32Array()
var _awake_d_n: int = 0
var _d_was_awake: PackedByteArray = PackedByteArray()
var _d_sort_idx: PackedInt32Array = PackedInt32Array()
var _d_px: PackedFloat32Array = PackedFloat32Array()
var _d_py: PackedFloat32Array = PackedFloat32Array()
var _d_pz: PackedFloat32Array = PackedFloat32Array()
var _d_pr: PackedFloat32Array = PackedFloat32Array()
var _d_sort_slots: PackedInt32Array = PackedInt32Array()
var _d_in_sort: PackedByteArray = PackedByteArray()
var _d_sort_n: int = 0
var _active_s_list: PackedInt32Array = PackedInt32Array()
var _active_s_n: int = 0
var _active_m_list: PackedInt32Array = PackedInt32Array()
var _active_m_n: int = 0

# --- Hoisted Per-Substep Force Field & Knight AABB Scratch ---
var _ff_wave_on: bool = false
var _ff_r_wave: float = 0.0
var _ff_inv_thick: float = 0.4
var _ff_wave_amp: float = 0.0
var _ff_wave_uplift: float = 0.26
var _ff_env: float = 0.0
var _ff_fwd_x: float = 1.0
var _ff_fwd_z: float = 0.0
var _ff_st_145: float = 0.0
var _ff_st_295: float = 0.0
var _ff_st_210: float = 0.0
var _ff_st_125: float = 0.0
var _ff_st_340: float = 0.0
var _ff_amb_wx: float = 1.35
var _ff_amb_wy: float = 0.0
var _ff_amb_wz: float = 0.85
var _tmp_ffx: float = 0.0
var _tmp_ffy: float = 0.0
var _tmp_ffz: float = 0.0

var _ck_min_x: float = 0.0; var _ck_max_x: float = 0.0
var _ck_min_y: float = 0.0; var _ck_max_y: float = 0.0
var _ck_min_z: float = 0.0; var _ck_max_z: float = 0.0
var _ck_shield_bound: float = 0.7
var _ek_min_x: float = 0.0; var _ek_max_x: float = 0.0
var _ek_min_y: float = 0.0; var _ek_max_y: float = 0.0
var _ek_min_z: float = 0.0; var _ek_max_z: float = 0.0
var _ek_shield_bound: float = 0.7

# --- Debris SOA arrays (256 rigid bodies) ---
var _d_active: PackedByteArray = PackedByteArray()
var _d_ambient: PackedByteArray = PackedByteArray()
var _d_sleeping: PackedByteArray = PackedByteArray()
var _d_gen: PackedByteArray = PackedByteArray()
var _d_style: PackedInt32Array = PackedInt32Array()
var _d_pos: PackedVector3Array = PackedVector3Array()
var _d_prev_pos: PackedVector3Array = PackedVector3Array()
var _d_vel: PackedVector3Array = PackedVector3Array()
var _d_omega: PackedVector3Array = PackedVector3Array()
var _d_quat_x: PackedFloat32Array = PackedFloat32Array()
var _d_quat_y: PackedFloat32Array = PackedFloat32Array()
var _d_quat_z: PackedFloat32Array = PackedFloat32Array()
var _d_quat_w: PackedFloat32Array = PackedFloat32Array()
var _d_scale: PackedVector3Array = PackedVector3Array()
var _d_mass: PackedFloat32Array = PackedFloat32Array()
var _d_rest: PackedFloat32Array = PackedFloat32Array()
var _d_fric: PackedFloat32Array = PackedFloat32Array()
var _d_rad: PackedFloat32Array = PackedFloat32Array()
var _d_sleep_t: PackedFloat32Array = PackedFloat32Array()
var _d_age: PackedFloat32Array = PackedFloat32Array()
var _d_life: PackedFloat32Array = PackedFloat32Array()
var _d_glow: PackedFloat32Array = PackedFloat32Array()
var _d_seed: PackedFloat32Array = PackedFloat32Array()
var _d_cr: PackedFloat32Array = PackedFloat32Array()
var _d_cg: PackedFloat32Array = PackedFloat32Array()
var _d_cb: PackedFloat32Array = PackedFloat32Array()
var _d_cursor: int = AMBIENT_PEBBLE_COUNT

# --- Ricochet Sparks SOA arrays (384 micro-bodies) ---
var _s_active: PackedByteArray = PackedByteArray()
var _s_kind: PackedByteArray = PackedByteArray()
var _s_pos: PackedVector3Array = PackedVector3Array()
var _s_prev_pos: PackedVector3Array = PackedVector3Array()
var _s_vel: PackedVector3Array = PackedVector3Array()
var _s_size: PackedFloat32Array = PackedFloat32Array()
var _s_age: PackedFloat32Array = PackedFloat32Array()
var _s_life: PackedFloat32Array = PackedFloat32Array()
var _s_drag: PackedFloat32Array = PackedFloat32Array()
var _s_grav: PackedFloat32Array = PackedFloat32Array()
var _s_hdr: PackedFloat32Array = PackedFloat32Array()
var _s_cr: PackedFloat32Array = PackedFloat32Array()
var _s_cg: PackedFloat32Array = PackedFloat32Array()
var _s_cb: PackedFloat32Array = PackedFloat32Array()
var _s_cursor: int = 0

# --- Contact Impact Flash/Ring Marks SOA (64 surface-aligned additive decals) ---
var _m_active: PackedByteArray = PackedByteArray()
var _m_kind: PackedByteArray = PackedByteArray()
var _m_pos: PackedVector3Array = PackedVector3Array()
var _m_norm: PackedVector3Array = PackedVector3Array()
var _m_age: PackedFloat32Array = PackedFloat32Array()
var _m_life: PackedFloat32Array = PackedFloat32Array()
var _m_rad: PackedFloat32Array = PackedFloat32Array()
var _m_hdr: PackedFloat32Array = PackedFloat32Array()
var _m_seed: PackedFloat32Array = PackedFloat32Array()
var _m_cr: PackedFloat32Array = PackedFloat32Array()
var _m_cg: PackedFloat32Array = PackedFloat32Array()
var _m_cb: PackedFloat32Array = PackedFloat32Array()
var _m_cursor: int = 0

# --- Unpacked Articulated Knight Collider State (Zero-Alloc Per-Step Scratch) ---
var _ck_active: bool = true
var _ck_pos: Vector3 = Vector3.ZERO
var _ck_vel: Vector3 = Vector3.ZERO
var _ck_yaw: float = 0.0
var _ck_rad: float = 0.45
var _ck_h: float = 1.85
var _ck_helm_pos: Vector3 = Vector3(0.0, 1.66, 0.0)
var _ck_helm_rad: float = 0.24
var _ck_shield_active: bool = false
var _ck_shield_pos: Vector3 = Vector3.ZERO
var _ck_shield_n: Vector3 = Vector3.RIGHT
var _ck_shield_r: Vector3 = Vector3.BACK
var _ck_shield_u: Vector3 = Vector3.UP
var _ck_shield_half: Vector3 = Vector3(0.32, 0.44, 0.08)
var _ck_b0: Vector3 = Vector3(0.45, 1.12, 0.0)
var _ck_b1: Vector3 = Vector3(1.25, 1.22, 0.0)
var _ck_b0_prev: Vector3 = Vector3(0.45, 1.12, 0.0)
var _ck_b1_prev: Vector3 = Vector3(1.25, 1.22, 0.0)
var _ck_b0_sub: Vector3 = Vector3(0.45, 1.12, 0.0)
var _ck_b1_sub: Vector3 = Vector3(1.25, 1.22, 0.0)
var _ck_vbase: Vector3 = Vector3.ZERO
var _ck_vtip: Vector3 = Vector3.ZERO

var _ek_active: bool = true
var _ek_pos: Vector3 = Vector3(3.2, 0.0, 0.0)
var _ek_vel: Vector3 = Vector3.ZERO
var _ek_yaw: float = PI
var _ek_rad: float = 0.45
var _ek_h: float = 1.85
var _ek_helm_pos: Vector3 = Vector3(3.2, 1.66, 0.0)
var _ek_helm_rad: float = 0.24
var _ek_shield_active: bool = false
var _ek_shield_pos: Vector3 = Vector3(2.75, 1.10, 0.0)
var _ek_shield_n: Vector3 = Vector3.LEFT
var _ek_shield_r: Vector3 = Vector3.FORWARD
var _ek_shield_u: Vector3 = Vector3.UP
var _ek_shield_half: Vector3 = Vector3(0.32, 0.44, 0.08)
var _ek_b0: Vector3 = Vector3(2.75, 1.12, 0.0)
var _ek_b1: Vector3 = Vector3(1.95, 1.22, 0.0)
var _ek_b0_prev: Vector3 = Vector3(2.75, 1.12, 0.0)
var _ek_b1_prev: Vector3 = Vector3(1.95, 1.22, 0.0)
var _ek_b0_sub: Vector3 = Vector3(2.75, 1.12, 0.0)
var _ek_b1_sub: Vector3 = Vector3(1.95, 1.22, 0.0)
var _ek_vbase: Vector3 = Vector3.ZERO
var _ek_vtip: Vector3 = Vector3.ZERO

# --- Zero-Allocation Geometric Intersection Scratch Registers ---
var _tmp_hit_t: float = 0.0
var _tmp_hit_u: float = 0.0
var _tmp_hit_p: Vector3 = Vector3.ZERO
var _tmp_hit_n: Vector3 = Vector3.UP
var _tmp_seg_s: float = 0.0
var _tmp_seg_u: float = 0.0
var _tmp_seg_pa: Vector3 = Vector3.ZERO
var _tmp_seg_pb: Vector3 = Vector3.ZERO
var _tmp_seg_d2: float = 0.0

# --- Verlet Cloth (2 Gothic War Banners, 6x9 = 54 verts each -> 108 total) ---
var _c_pos: PackedVector3Array = PackedVector3Array()
var _c_prev: PackedVector3Array = PackedVector3Array()
var _c_px: PackedFloat32Array = PackedFloat32Array()
var _c_py: PackedFloat32Array = PackedFloat32Array()
var _c_pz: PackedFloat32Array = PackedFloat32Array()
var _c_prev_x: PackedFloat32Array = PackedFloat32Array()
var _c_prev_y: PackedFloat32Array = PackedFloat32Array()
var _c_prev_z: PackedFloat32Array = PackedFloat32Array()
var _c_pin: PackedByteArray = PackedByteArray()
var _c_edge_a: PackedInt32Array = PackedInt32Array()
var _c_edge_b: PackedInt32Array = PackedInt32Array()
var _c_edge_rest: PackedFloat32Array = PackedFloat32Array()
var _c_edge_stiff: PackedFloat32Array = PackedFloat32Array()
var _c_pin_edge_a: PackedInt32Array = PackedInt32Array()
var _c_pin_edge_b: PackedInt32Array = PackedInt32Array()
var _c_pin_edge_rest2: PackedFloat32Array = PackedFloat32Array()
var _c_pin_edge_stiff: PackedFloat32Array = PackedFloat32Array()
var _c_free_edge_a: PackedInt32Array = PackedInt32Array()
var _c_free_edge_b: PackedInt32Array = PackedInt32Array()
var _c_free_edge_rest2: PackedFloat32Array = PackedFloat32Array()
var _c_free_edge_hstiff: PackedFloat32Array = PackedFloat32Array()
var _c_shear_edge_a: PackedInt32Array = PackedInt32Array()
var _c_shear_edge_b: PackedInt32Array = PackedInt32Array()
var _c_shear_edge_rest2: PackedFloat32Array = PackedFloat32Array()
var _c_shear_edge_hstiff: PackedFloat32Array = PackedFloat32Array()
var _c_bend_edge_a: PackedInt32Array = PackedInt32Array()
var _c_bend_edge_b: PackedInt32Array = PackedInt32Array()
var _c_bend_edge_rest2: PackedFloat32Array = PackedFloat32Array()
var _c_bend_edge_hstiff: PackedFloat32Array = PackedFloat32Array()
var _c_rest_x: float = BANNER_WIDTH / float(BANNER_COLS - 1)
var _c_rest_y: float = BANNER_HEIGHT / float(BANNER_ROWS - 1)
var _c_rest_diag: float = 0.0
var _banner_anchors: PackedVector3Array = PackedVector3Array([
	Vector3(-3.8, 0.0, -3.6),
	Vector3(5.6, 0.0, -3.5),
])
var _banner_yaws: PackedFloat32Array = PackedFloat32Array([0.30, -0.32])

# --- 2-Chain Knight Cloak Physics (Caster [0], Enemy [1], 2 dynamic nodes each) ---
var _k_cloak_pos: PackedVector3Array = PackedVector3Array() # 4 entries: c0, c1, e0, e1
var _k_cloak_vel: PackedVector3Array = PackedVector3Array()
var _caster_cloak_whip: float = 0.0
var _caster_wind_gust: float = 0.0
var _enemy_cloak_whip: float = 0.0
var _enemy_wind_gust: float = 0.0

# --- 6-DOF Second-Order Spring-Damper Camera Physics ---
var _cam_pos: Vector3 = Vector3.ZERO
var _cam_pos_vel: Vector3 = Vector3.ZERO
var _cam_look: Vector3 = Vector3.ZERO
var _cam_look_vel: Vector3 = Vector3.ZERO
var _cam_roll: float = 0.0
var _cam_roll_vel: float = 0.0
var _cam_fov: float = 0.0
var _cam_fov_vel: float = 0.0


func _init() -> void:
	_is_web = OS.has_feature("web")
	if _is_web:
		_debris_cap = 128
		_sparks_cap = 256
		_marks_cap = 48
	else:
		_debris_cap = MAX_DEBRIS
		_sparks_cap = MAX_SPARKS
		_marks_cap = MAX_CONTACT_MARKS
	_c_rest_diag = sqrt(_c_rest_x * _c_rest_x + _c_rest_y * _c_rest_y)
	_alloc_soa()
	_build_banner_topology()
	_reset_banners_pose()
	_reset_cloaks(Vector3.ZERO, 0.0, Vector3(3.2, 0.0, 0.0), PI)
	_seed_ambient_pebbles()


func _alloc_soa() -> void:
	_debris_buf.resize(_debris_cap * INSTANCE_STRIDE)
	_debris_buf.fill(0.0)
	_sparks_buf.resize(_sparks_cap * INSTANCE_STRIDE)
	_sparks_buf.fill(0.0)
	_marks_buf.resize(_marks_cap * INSTANCE_STRIDE)
	_marks_buf.fill(0.0)

	_grid_head.resize(GRID_TABLE_SIZE); _grid_head.fill(-1)
	_grid_next.resize(MAX_DEBRIS); _grid_next.fill(-1)
	_d_cell_x.resize(MAX_DEBRIS); _d_cell_x.fill(0)
	_d_cell_y.resize(MAX_DEBRIS); _d_cell_y.fill(0)
	_d_cell_z.resize(MAX_DEBRIS); _d_cell_z.fill(0)
	_active_d_list.resize(MAX_DEBRIS); _active_d_list.fill(0)
	_active_d_n = 0
	_awake_d_list.resize(MAX_DEBRIS); _awake_d_list.fill(0)
	_awake_d_n = 0
	_d_was_awake.resize(MAX_DEBRIS); _d_was_awake.fill(0)
	_d_sort_idx.resize(MAX_DEBRIS); _d_sort_idx.fill(0)
	_d_px.resize(MAX_DEBRIS); _d_px.fill(0.0)
	_d_py.resize(MAX_DEBRIS); _d_py.fill(0.0)
	_d_pz.resize(MAX_DEBRIS); _d_pz.fill(0.0)
	_d_pr.resize(MAX_DEBRIS); _d_pr.fill(0.1)
	_d_sort_slots.resize(MAX_DEBRIS); _d_sort_slots.fill(0)
	_d_in_sort.resize(MAX_DEBRIS); _d_in_sort.fill(0)
	_d_sort_n = 0
	_debris_packed_idx.resize(MAX_DEBRIS); _debris_packed_idx.fill(0)
	_sparks_packed_idx.resize(MAX_SPARKS); _sparks_packed_idx.fill(0)
	_active_s_list.resize(MAX_SPARKS); _active_s_list.fill(0)
	_active_s_n = 0
	_active_m_list.resize(MAX_CONTACT_MARKS); _active_m_list.fill(0)
	_active_m_n = 0

	_d_active.resize(MAX_DEBRIS); _d_active.fill(0)
	_d_ambient.resize(MAX_DEBRIS); _d_ambient.fill(0)
	_d_sleeping.resize(MAX_DEBRIS); _d_sleeping.fill(0)
	_d_gen.resize(MAX_DEBRIS); _d_gen.fill(0)
	_d_style.resize(MAX_DEBRIS); _d_style.fill(0)
	_d_pos.resize(MAX_DEBRIS)
	_d_prev_pos.resize(MAX_DEBRIS)
	_d_vel.resize(MAX_DEBRIS)
	_d_omega.resize(MAX_DEBRIS)
	_d_quat_x.resize(MAX_DEBRIS); _d_quat_x.fill(0.0)
	_d_quat_y.resize(MAX_DEBRIS); _d_quat_y.fill(0.0)
	_d_quat_z.resize(MAX_DEBRIS); _d_quat_z.fill(0.0)
	_d_quat_w.resize(MAX_DEBRIS); _d_quat_w.fill(1.0)
	_d_scale.resize(MAX_DEBRIS)
	_d_mass.resize(MAX_DEBRIS); _d_mass.fill(1.0)
	_d_rest.resize(MAX_DEBRIS); _d_rest.fill(0.35)
	_d_fric.resize(MAX_DEBRIS); _d_fric.fill(0.62)
	_d_rad.resize(MAX_DEBRIS); _d_rad.fill(0.1)
	_d_sleep_t.resize(MAX_DEBRIS); _d_sleep_t.fill(0.0)
	_d_age.resize(MAX_DEBRIS); _d_age.fill(0.0)
	_d_life.resize(MAX_DEBRIS); _d_life.fill(1.0)
	_d_glow.resize(MAX_DEBRIS); _d_glow.fill(0.0)
	_d_seed.resize(MAX_DEBRIS); _d_seed.fill(0.0)
	_d_cr.resize(MAX_DEBRIS); _d_cr.fill(0.8)
	_d_cg.resize(MAX_DEBRIS); _d_cg.fill(0.4)
	_d_cb.resize(MAX_DEBRIS); _d_cb.fill(0.15)

	_s_active.resize(MAX_SPARKS); _s_active.fill(0)
	_s_kind.resize(MAX_SPARKS); _s_kind.fill(0)
	_s_pos.resize(MAX_SPARKS)
	_s_prev_pos.resize(MAX_SPARKS)
	_s_vel.resize(MAX_SPARKS)
	_s_size.resize(MAX_SPARKS); _s_size.fill(0.06)
	_s_age.resize(MAX_SPARKS); _s_age.fill(0.0)
	_s_life.resize(MAX_SPARKS); _s_life.fill(0.5)
	_s_drag.resize(MAX_SPARKS); _s_drag.fill(1.2)
	_s_grav.resize(MAX_SPARKS); _s_grav.fill(SPARK_GRAVITY)
	_s_hdr.resize(MAX_SPARKS); _s_hdr.fill(3.2)
	_s_cr.resize(MAX_SPARKS); _s_cr.fill(1.0)
	_s_cg.resize(MAX_SPARKS); _s_cg.fill(0.75)
	_s_cb.resize(MAX_SPARKS); _s_cb.fill(0.30)

	_m_active.resize(MAX_CONTACT_MARKS); _m_active.fill(0)
	_m_kind.resize(MAX_CONTACT_MARKS); _m_kind.fill(0)
	_m_pos.resize(MAX_CONTACT_MARKS)
	_m_norm.resize(MAX_CONTACT_MARKS)
	_m_age.resize(MAX_CONTACT_MARKS); _m_age.fill(0.0)
	_m_life.resize(MAX_CONTACT_MARKS); _m_life.fill(0.25)
	_m_rad.resize(MAX_CONTACT_MARKS); _m_rad.fill(0.35)
	_m_hdr.resize(MAX_CONTACT_MARKS); _m_hdr.fill(4.0)
	_m_seed.resize(MAX_CONTACT_MARKS); _m_seed.fill(0.0)
	_m_cr.resize(MAX_CONTACT_MARKS); _m_cr.fill(1.0)
	_m_cg.resize(MAX_CONTACT_MARKS); _m_cg.fill(0.78)
	_m_cb.resize(MAX_CONTACT_MARKS); _m_cb.fill(0.35)

	_c_pos.resize(TOTAL_CLOTH_VERTS)
	_c_prev.resize(TOTAL_CLOTH_VERTS)
	_c_px.resize(TOTAL_CLOTH_VERTS); _c_px.fill(0.0)
	_c_py.resize(TOTAL_CLOTH_VERTS); _c_py.fill(0.0)
	_c_pz.resize(TOTAL_CLOTH_VERTS); _c_pz.fill(0.0)
	_c_prev_x.resize(TOTAL_CLOTH_VERTS); _c_prev_x.fill(0.0)
	_c_prev_y.resize(TOTAL_CLOTH_VERTS); _c_prev_y.fill(0.0)
	_c_prev_z.resize(TOTAL_CLOTH_VERTS); _c_prev_z.fill(0.0)
	_c_pin.resize(TOTAL_CLOTH_VERTS); _c_pin.fill(0)
	_banner_near_cyls.clear()
	for _bi in BANNER_COUNT:
		_banner_near_cyls.append(PackedInt32Array())

	_k_cloak_pos.resize(4)
	_k_cloak_vel.resize(4)


func _build_banner_topology() -> void:
	_banner_uvs.resize(BANNER_VERTS)
	for r in BANNER_ROWS:
		var v := float(r) / float(BANNER_ROWS - 1)
		for c in BANNER_COLS:
			var u := float(c) / float(BANNER_COLS - 1)
			_banner_uvs[r * BANNER_COLS + c] = Vector2(u, v)

	_banner_indices.clear()
	for r in BANNER_ROWS - 1:
		for c in BANNER_COLS - 1:
			var a := r * BANNER_COLS + c
			var b := a + 1
			var d := (r + 1) * BANNER_COLS + c
			var e := d + 1
			_banner_indices.append(a); _banner_indices.append(b); _banner_indices.append(e)
			_banner_indices.append(a); _banner_indices.append(e); _banner_indices.append(d)

	_banner_verts_buf.clear()
	_banner_norms_buf.clear()
	for _bi in BANNER_COUNT:
		var vb := PackedVector3Array()
		vb.resize(BANNER_VERTS)
		var nb := PackedVector3Array()
		nb.resize(BANNER_VERTS)
		_banner_verts_buf.append(vb)
		_banner_norms_buf.append(nb)

	# Combined 2-banner UV, index, and initial CUSTOM0 normal tables for single-draw-call merged cloth mesh
	_banner_uvs_all.resize(TOTAL_CLOTH_VERTS)
	_banner_indices_all.clear()
	_banner_c0_init.resize(TOTAL_CLOTH_VERTS * 3)
	for bi in BANNER_COUNT:
		var v_off := bi * BANNER_VERTS
		for vi in BANNER_VERTS:
			_banner_uvs_all[v_off + vi] = _banner_uvs[vi]
			var c_off := (v_off + vi) * 3
			_banner_c0_init[c_off + 0] = 0.0
			_banner_c0_init[c_off + 1] = 0.0
			_banner_c0_init[c_off + 2] = 1.0
		for k in _banner_indices.size():
			_banner_indices_all.append(v_off + _banner_indices[k])

	# Precompute flat structural + shear + bend constraint tables (pinned vs free vs bend, rest^2 for Jakobsen sqrt-free relaxation)
	_c_edge_a.clear()
	_c_edge_b.clear()
	_c_edge_rest.clear()
	_c_edge_stiff.clear()
	_c_pin_edge_a.clear()
	_c_pin_edge_b.clear()
	_c_pin_edge_rest2.clear()
	_c_pin_edge_stiff.clear()
	_c_free_edge_a.clear()
	_c_free_edge_b.clear()
	_c_free_edge_rest2.clear()
	_c_free_edge_hstiff.clear()
	_c_shear_edge_a.clear()
	_c_shear_edge_b.clear()
	_c_shear_edge_rest2.clear()
	_c_shear_edge_hstiff.clear()
	_c_bend_edge_a.clear()
	_c_bend_edge_b.clear()
	_c_bend_edge_rest2.clear()
	_c_bend_edge_hstiff.clear()
	var rx := _c_rest_x
	var ry := _c_rest_y
	var rd := _c_rest_diag
	var r2x := rx * 2.0
	var r2y := ry * 2.0
	for bi in BANNER_COUNT:
		var base_idx := bi * BANNER_VERTS
		for r in BANNER_ROWS:
			var row_off := base_idx + r * BANNER_COLS
			for c in BANNER_COLS:
				var i0 := row_off + c
				if c + 1 < BANNER_COLS:
					_add_cloth_edge(i0, i0 + 1, rx, 1.0, r == 0, r == 0, 0)
				if r + 1 < BANNER_ROWS:
					_add_cloth_edge(i0, i0 + BANNER_COLS, ry, 1.0, r == 0, false, 0)
				if c + 1 < BANNER_COLS and r + 1 < BANNER_ROWS:
					_add_cloth_edge(i0, i0 + BANNER_COLS + 1, rd, 0.65, r == 0, false, 1)
					_add_cloth_edge(i0 + 1, i0 + BANNER_COLS, rd, 0.65, r == 0, false, 1)
				if c + 2 < BANNER_COLS:
					_add_cloth_edge(i0, i0 + 2, r2x, 0.35, r == 0, r == 0, 2)
				if r + 2 < BANNER_ROWS:
					_add_cloth_edge(i0, i0 + BANNER_COLS * 2, r2y, 0.35, r == 0, false, 2)


func _add_cloth_edge(a: int, b: int, rest_len: float, stiff: float, pin_a: bool = false, pin_b: bool = false, kind: int = 0) -> void:
	_c_edge_a.append(a)
	_c_edge_b.append(b)
	_c_edge_rest.append(rest_len)
	_c_edge_stiff.append(stiff)
	if pin_a and pin_b:
		return
	var r2 := rest_len * rest_len
	if pin_a:
		_c_pin_edge_a.append(a)
		_c_pin_edge_b.append(b)
		_c_pin_edge_rest2.append(r2)
		_c_pin_edge_stiff.append(stiff)
	elif pin_b:
		_c_pin_edge_a.append(b)
		_c_pin_edge_b.append(a)
		_c_pin_edge_rest2.append(r2)
		_c_pin_edge_stiff.append(stiff)
	elif kind == 2:
		_c_bend_edge_a.append(a)
		_c_bend_edge_b.append(b)
		_c_bend_edge_rest2.append(r2)
		_c_bend_edge_hstiff.append(stiff * 0.5)
	elif kind == 1:
		_c_shear_edge_a.append(a)
		_c_shear_edge_b.append(b)
		_c_shear_edge_rest2.append(r2)
		_c_shear_edge_hstiff.append(stiff * 0.5)
	else:
		_c_free_edge_a.append(a)
		_c_free_edge_b.append(b)
		_c_free_edge_rest2.append(r2)
		_c_free_edge_hstiff.append(stiff * 0.5)


# ==============================================================================
# Deterministic PRNG (xorshift32, zero global RNG mutation)
# ==============================================================================

func _seed_rng(s: int) -> void:
	var v := (s ^ 0x6D2B79F5) & 0x7FFFFFFF
	if v == 0:
		v = 0x13579BDF
	_rng_state = v


func _rand_u32() -> int:
	var x := _rng_state
	x = (x ^ ((x << 13) & 0x7FFFFFFF)) & 0x7FFFFFFF
	x = (x ^ (x >> 17)) & 0x7FFFFFFF
	x = (x ^ ((x << 5) & 0x7FFFFFFF)) & 0x7FFFFFFF
	if x == 0:
		x = 0x2468ACE1
	_rng_state = x
	return x


func _randf() -> float:
	return float(_rand_u32() & 0x00FFFFFF) * (1.0 / 16777216.0)


func _randf_range(lo: float, hi: float) -> float:
	return lo + (hi - lo) * _randf()


func _hash_str(s: String) -> int:
	var h: int = 216613626
	for i in s.length():
		h = ((h ^ s.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h


static func _is_bad_f(v: float) -> bool:
	return is_nan(v) or is_inf(v)


static func _is_bad_v3(v: Vector3) -> bool:
	return is_nan(v.x) or is_inf(v.x) or is_nan(v.y) or is_inf(v.y) or is_nan(v.z) or is_inf(v.z)


static func _safe_v3(v: Vector3, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	return fallback if _is_bad_v3(v) else v


# ==============================================================================
# Public Frozen API
# ==============================================================================

func attach_to_arena(arena_parent: Node3D, colliders: Dictionary) -> void:
	detach_and_free()
	_ingest_colliders(colliders)

	if arena_parent == null or not is_instance_valid(arena_parent):
		return

	_root = Node3D.new()
	_root.name = "ArenaPhysics3D"
	_root.visible = _enabled
	arena_parent.add_child(_root)

	var big_aabb := AABB(Vector3(-80.0, -10.0, -80.0), Vector3(160.0, 50.0, 160.0))
	var noise_atlas := SHADERS.get_noise_atlas()

	# 1. Rigid-Body Shattered Debris MultiMeshInstance3D (1 draw call)
	_debris_mm = MultiMesh.new()
	_debris_mm.transform_format = MultiMesh.TRANSFORM_3D
	_debris_mm.use_colors = true
	_debris_mm.use_custom_data = true
	_debris_mm.mesh = _build_fractured_rock_mesh()
	_debris_mm.instance_count = _debris_cap
	_debris_mm.visible_instance_count = 0
	_debris_rid = _debris_mm.get_rid()
	_prev_debris_cnt = 0

	_debris_mmi = MultiMeshInstance3D.new()
	_debris_mmi.name = "DebrisRigidBatch"
	_debris_mmi.multimesh = _debris_mm
	_debris_mmi.material_override = _make_debris_material(noise_atlas)
	_debris_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris_mmi.extra_cull_margin = 64.0
	_debris_mmi.custom_aabb = big_aabb
	_root.add_child(_debris_mmi)

	# 2. Ricochet Spark & Floor-Dust MultiMeshInstance3D (1 draw call)
	_sparks_mm = MultiMesh.new()
	_sparks_mm.transform_format = MultiMesh.TRANSFORM_3D
	_sparks_mm.use_colors = true
	_sparks_mm.use_custom_data = true
	_sparks_mm.mesh = MESHES.quad_mesh()
	_sparks_mm.instance_count = _sparks_cap
	_sparks_mm.visible_instance_count = 0
	_sparks_rid = _sparks_mm.get_rid()
	_prev_sparks_cnt = 0

	_sparks_mmi = MultiMeshInstance3D.new()
	_sparks_mmi.name = "RicochetSparksBatch"
	_sparks_mmi.multimesh = _sparks_mm
	_sparks_mmi.material_override = _make_spark_material(noise_atlas)
	_sparks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks_mmi.extra_cull_margin = 64.0
	_sparks_mmi.custom_aabb = big_aabb
	_root.add_child(_sparks_mmi)

	# 3. Contact Impact Flash/Ring MultiMeshInstance3D (1 draw call)
	_marks_mm = MultiMesh.new()
	_marks_mm.transform_format = MultiMesh.TRANSFORM_3D
	_marks_mm.use_colors = true
	_marks_mm.use_custom_data = true
	_marks_mm.mesh = MESHES.quad_mesh()
	_marks_mm.instance_count = _marks_cap
	_marks_mm.visible_instance_count = 0
	_marks_rid = _marks_mm.get_rid()
	_prev_marks_cnt = 0

	_marks_mmi = MultiMeshInstance3D.new()
	_marks_mmi.name = "ContactImpactMarks"
	_marks_mmi.multimesh = _marks_mm
	_marks_mmi.material_override = _make_contact_mark_material(noise_atlas)
	_marks_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks_mmi.extra_cull_margin = 64.0
	_marks_mmi.custom_aabb = big_aabb
	_root.add_child(_marks_mmi)

	# 4. Two Gothic Sanctuary War Banner Standards + Live Verlet Cloth Meshes
	_build_banner_standards(noise_atlas)

	_attached = true
	_reset_banners_pose()
	_recount_active()
	_upload_render_state(true)


func detach_and_free() -> void:
	if _root != null and is_instance_valid(_root):
		var parent := _root.get_parent()
		if parent != null:
			parent.remove_child(_root)
		if not _root.is_queued_for_deletion():
			_root.free()
	_root = null
	_debris_mmi = null
	_debris_mm = null
	_debris_rid = RID()
	_sparks_mmi = null
	_sparks_mm = null
	_sparks_rid = RID()
	_marks_mmi = null
	_marks_mm = null
	_marks_rid = RID()
	_banner_meshes.clear()
	_banner_nodes.clear()
	_banner_cloth_mesh = null
	_banner_cloth_node = null
	_banner_cloth_rid = RID()
	_banner_attr_bytes = PackedByteArray()
	_banner_dynamic_ok = false
	_attached = false


func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	if _root != null and is_instance_valid(_root):
		_root.visible = _enabled
	if not _enabled:
		_zero_camera_spring()
		_caster_cloak_whip = 0.0
		_caster_wind_gust = 0.0
		_enemy_cloak_whip = 0.0
		_enemy_wind_gust = 0.0
		if _debris_mm != null:
			_debris_mm.visible_instance_count = 0
		if _sparks_mm != null:
			_sparks_mm.visible_instance_count = 0
		if _marks_mm != null:
			_marks_mm.visible_instance_count = 0
		_prev_debris_cnt = 0
		_prev_sparks_cnt = 0
		_prev_marks_cnt = 0
	elif _attached:
		_recount_active()
		_upload_render_state(true)


func is_enabled() -> bool:
	return _enabled


func reset_for_effect(fx_id: String, meta: Dictionary, fx_seed: int, fx_origin: Vector3, is_stress: bool) -> void:
	_fx_id = fx_id
	_fx_origin = _safe_v3(fx_origin, Vector3.ZERO)
	_is_stress = is_stress

	_fx_duration = maxf(0.25, float(meta.get("duration", 1.6)))
	var raw_hit := float(meta.get("hit_time", _fx_duration * 0.16))
	if _is_bad_f(raw_hit) or raw_hit < 0.0:
		raw_hit = _fx_duration * 0.16
	_fx_hit_time = clampf(raw_hit, 0.0, _fx_duration * 0.85)
	_fx_shake = clampf(float(meta.get("shake", 0.30)), 0.0, 2.5)
	_fx_scale = clampf(float(meta.get("scale", 1.0)), 0.35, 3.5)
	_fx_flags = int(meta.get("flags", 0))

	_seed_rng(fx_seed * 73856093 ^ _hash_str(fx_id))

	var profile := classify_effect(fx_id, meta)
	_field_kind = str(profile["field_kind"])
	_field_kind_id = _field_kind_to_id(_field_kind)
	_debris_style = int(profile["debris_style"])
	_theme_color = profile["theme_color"]
	_spark_color = profile["spark_color"]
	_dust_color = profile["dust_color"]
	_wave_speed = float(profile["wave_speed"])
	_wave_strength = float(profile["wave_strength"])
	_wave_thickness = float(profile["wave_thickness"])

	_sim_time = 0.0
	_last_fx_time = 0.0
	_hit_triggered = false
	_pre_tremor_done = false
	_next_emit_t = _fx_hit_time + 0.06
	_bounces_total = 0
	_contacts_total = 0
	_debris_pairs_total = 0
	_weapon_contacts_total = 0
	_shatters_total = 0
	_active_marks_count = 0
	_cd_blade_blade = -1.0
	_cd_c_blade_shield = -1.0
	_cd_e_blade_shield = -1.0
	_cd_c_blade_armor = -1.0
	_cd_e_blade_armor = -1.0
	_cd_c_blade_floor = -1.0
	_cd_e_blade_floor = -1.0
	_cd_brazier_ember = -1.0
	_wave_active = false
	_wave_t0 = _fx_hit_time
	_wave_origin = Vector3(_fx_origin.x, _floor_y + 0.65, _fx_origin.z)

	_d_active.fill(0)
	_d_ambient.fill(0)
	_d_sleeping.fill(0)
	_d_gen.fill(0)
	_d_in_sort.fill(0)
	_d_sort_n = 0
	_d_cursor = AMBIENT_PEBBLE_COUNT
	_s_active.fill(0)
	_s_cursor = 0
	_active_s_n = 0
	_m_active.fill(0)
	_m_cursor = 0
	_active_m_n = 0
	_debris_buf_dirty = true
	_debris_awake_packed = 0

	_seed_ambient_pebbles()
	_reset_banners_pose()
	_reset_cloaks(Vector3.ZERO, 0.0, Vector3(3.2, 0.0, 0.0), PI)
	_zero_camera_spring()

	# Warm up banners briefly with ambient twilight breeze so t=0 has organic drape
	_ck_active = false
	_ek_active = false
	_prepare_force_field(0.0, Vector3.ZERO, 0.0)
	for _i in 2:
		_step_cloth_substep(1.0 / 60.0, 0.0, Vector3.ZERO, Vector3(3.2, 0.0, 0.0), 0.0)

	_web_frame = 0
	_web_full_accum = 0.0
	_web_first_step = true
	_recount_active()
	if _attached and _enabled:
		_upload_render_state(true)


func step(dt: float, t_fx: float, caster_info: Dictionary, enemy_info: Dictionary, is_stress: bool) -> Dictionary:
	_is_stress = is_stress
	if _is_bad_f(dt):
		dt = 0.0
	if _is_bad_f(t_fx):
		t_fx = _last_fx_time
	var clamped_dt := clampf(dt, 0.0, 0.10)

	if not _enabled:
		return {
			"cam_pos_offset": Vector3.ZERO,
			"cam_look_offset": Vector3.ZERO,
			"cam_roll": 0.0,
			"cam_fov_kick": 0.0,
			"caster_cloak_whip": 0.0,
			"caster_wind_gust": 0.0,
			"enemy_cloak_whip": 0.0,
			"enemy_wind_gust": 0.0,
			"active_debris": 0,
			"active_sparks": 0,
			"bounces_total": _bounces_total,
			"contacts_total": _contacts_total,
			"debris_pairs_total": _debris_pairs_total,
			"weapon_contacts_total": _weapon_contacts_total,
			"shatters_total": _shatters_total,
			"active_marks": 0,
			"field_kind": _field_kind,
		}

	# Detect clean effect loop wrap
	var loop_wrapped := t_fx < _last_fx_time - 0.15
	if loop_wrapped:
		_hit_triggered = false
		_pre_tremor_done = false
		_wave_active = false
		_next_emit_t = _fx_hit_time + 0.06
	_last_fx_time = t_fx

	# High-FPS decoupled cadence on Web (>65Hz / uncapped displays, never during presample_to):
	# Run full collision/cloth/sparks physics at crisp 60Hz while intermediate frames do
	# ultra-lightweight kinematic extrapolation + 240Hz camera spring for butter-smooth motion!
	var web_decoupled_full := false
	var web_sim_dt := clamped_dt
	if _is_web and (not _in_presample) and clamped_dt > 1e-6 and clamped_dt < (1.0 / 65.0):
		_web_full_accum += clamped_dt
		var hit_due := (not _hit_triggered) and (t_fx >= _fx_hit_time)
		var run_full := _web_first_step or loop_wrapped or hit_due or (_web_full_accum >= (1.0 / 60.0))
		if not run_full:
			_step_web_kinematic_extrap(clamped_dt, is_stress)
			return _make_step_result()
		web_sim_dt = clamped_dt if _web_first_step else minf(_web_full_accum, 1.0 / 30.0)
		_web_full_accum = 0.0
		_web_first_step = false
		web_decoupled_full = true
	else:
		_web_full_accum = 0.0
		_web_first_step = false

	# Unpack articulated Caster & Enemy multi-primitive collider state safely (zero alloc)
	var unpack_dt := web_sim_dt if web_decoupled_full else clamped_dt
	_unpack_knight_colliders(caster_info, enemy_info, unpack_dt)

	var cloth_stepped := false
	if clamped_dt > 1e-6:
		var n_steps: int
		var sub_dt: float
		var t_start: float
		var step_cloth_now := true
		if _is_web:
			# Single tightly-clamped substep on Web: eliminates substep spiral-of-death while preserving analytical CCD
			n_steps = 1
			sub_dt = minf(web_sim_dt if web_decoupled_full else clamped_dt, 1.0 / 30.0)
			t_start = maxf(0.0, t_fx - sub_dt)
			step_cloth_now = ((_web_frame & 1) == 0)
		else:
			n_steps = clampi(int(ceil(clamped_dt / MAX_SUBSTEP)), 1, MAX_SUBSTEPS_PER_CALL)
			sub_dt = clamped_dt / float(n_steps)
			t_start = maxf(0.0, t_fx - clamped_dt)

		for si in n_steps:
			var frac := float(si + 1) / float(n_steps)
			_ck_b0_sub = _ck_b0_prev.lerp(_ck_b0, frac)
			_ck_b1_sub = _ck_b1_prev.lerp(_ck_b1, frac)
			_ek_b0_sub = _ek_b0_prev.lerp(_ek_b0, frac)
			_ek_b1_sub = _ek_b1_prev.lerp(_ek_b1, frac)

			var t_sub := t_start + sub_dt * float(si + 1)
			_sim_time += sub_dt
			_handle_fx_triggers(t_sub, _ck_pos, _ck_yaw, _ck_b0_sub, _ck_b1_sub, _ek_pos, _ek_active, is_stress)
			_prepare_force_field(t_sub, _ck_pos, _ck_yaw)
			_update_knight_aabbs()
			_step_debris_substep(sub_dt, t_sub, is_stress)
			_solve_debris_pair_collisions(is_stress)
			_step_sparks_substep(sub_dt, t_sub, is_stress)
			if not is_stress:
				_step_weapon_contacts_substep()
			if step_cloth_now:
				var cloth_dt := minf(sub_dt * 2.0, 1.0 / 30.0) if _is_web else sub_dt
				_step_cloth_substep(cloth_dt, t_sub, _ck_pos, _ek_pos, _ck_yaw, true)
				cloth_stepped = true
			_step_cloaks_substep(sub_dt, t_sub, _ck_active, _ck_pos, _ck_vel, _ck_yaw, _ek_active, _ek_pos, _ek_vel, _ek_yaw)
			_step_marks_substep(sub_dt)
			var cam_dt := clamped_dt if web_decoupled_full else sub_dt
			if is_stress:
				_zero_camera_spring()
			elif cam_dt > 0.022:
				_step_camera_spring(cam_dt * 0.5)
				_step_camera_spring(cam_dt * 0.5)
			else:
				_step_camera_spring(cam_dt)
		_active_debris_count = _active_d_n
		_active_sparks_count = _active_s_n
		_active_marks_count = _active_m_n
	else:
		_recount_active()

	if is_stress:
		_zero_camera_spring()

	if _attached:
		_upload_render_state(cloth_stepped)
		_web_frame += 1

	return _make_step_result()


func _step_web_kinematic_extrap(dt: float, is_stress: bool) -> void:
	# Ultra-fast smooth kinematic extrapolation for >65Hz Web intermediate frames (zero allocations)
	if is_stress:
		_zero_camera_spring()
	else:
		_step_camera_spring(dt)

	if not _attached:
		return

	if _debris_awake_packed > 0 and _prev_debris_cnt > 0 and _debris_rid.is_valid():
		var dbuf := _debris_buf
		var pidx := _debris_packed_idx
		var d_slp := _d_sleeping
		var d_vel := _d_vel
		var d_rad := _d_rad
		var fl_y := _floor_y
		var cnt := _prev_debris_cnt
		for k in cnt:
			var i := pidx[k]
			if d_slp[i] != 0:
				continue
			var v: Vector3 = d_vel[i]
			var o := k * INSTANCE_STRIDE
			dbuf[o + 3] += v.x * dt
			var ny := dbuf[o + 7] + v.y * dt
			var y_min := fl_y + d_rad[i] * 0.65
			dbuf[o + 7] = ny if ny >= y_min else y_min
			dbuf[o + 11] += v.z * dt
		RenderingServer.multimesh_set_buffer(_debris_rid, dbuf)

	if _prev_sparks_cnt > 0 and _sparks_rid.is_valid():
		var sbuf := _sparks_buf
		var spidx := _sparks_packed_idx
		var s_vel := _s_vel
		var y_fl := _floor_y + 0.025
		var scnt := _prev_sparks_cnt
		for k in scnt:
			var i := spidx[k]
			var v: Vector3 = s_vel[i]
			var o := k * INSTANCE_STRIDE
			sbuf[o + 3] += v.x * dt
			var ny := sbuf[o + 7] + v.y * dt
			sbuf[o + 7] = ny if ny >= y_fl else y_fl
			sbuf[o + 11] += v.z * dt
		RenderingServer.multimesh_set_buffer(_sparks_rid, sbuf)


func presample_to(
	fx_id: String,
	meta: Dictionary,
	fx_seed: int,
	fx_origin: Vector3,
	t_target: float,
	pose_cb: Callable = Callable()
) -> Dictionary:
	reset_for_effect(fx_id, meta, fx_seed, fx_origin, false)
	var target := maxf(0.0, t_target) if not _is_bad_f(t_target) else 0.0
	_in_presample = true

	var default_c := {
		"pos": Vector3.ZERO,
		"vel": Vector3.ZERO,
		"yaw": 0.0,
		"radius": 0.45,
		"height": 1.85,
		"blade_base": Vector3(0.45, 1.12, 0.0),
		"blade_tip": Vector3(1.25, 1.22, 0.0),
		"active": true,
	}
	var default_e := {
		"pos": Vector3(3.2, 0.0, 0.0),
		"vel": Vector3.ZERO,
		"yaw": PI,
		"radius": 0.45,
		"height": 1.85,
		"blade_base": Vector3(2.75, 1.12, 0.0),
		"blade_tip": Vector3(1.95, 1.22, 0.0),
		"active": true,
	}

	if target <= 1e-4:
		var c0 := default_c
		var e0 := default_e
		if pose_cb.is_valid():
			var res0: Variant = pose_cb.call(0.0)
			if res0 is Dictionary:
				c0 = _extract_knight_dict(res0, "caster", "caster_info", default_c)
				e0 = _extract_knight_dict(res0, "enemy", "enemy_info", default_e)
		var res_zero := step(1.0 / 60.0, 0.0, c0, e0, false)
		_in_presample = false
		return res_zero

	var frames := clampi(int(ceil(target * 60.0)), 1, 120)
	var step_dt := target / float(frames)
	var out: Dictionary = _make_step_result()
	for fi in range(1, frames + 1):
		var t_s := step_dt * float(fi)
		var ci := default_c
		var ei := default_e
		if pose_cb.is_valid():
			var res: Variant = pose_cb.call(t_s)
			if res is Dictionary:
				ci = _extract_knight_dict(res, "caster", "caster_info", default_c)
				ei = _extract_knight_dict(res, "enemy", "enemy_info", default_e)
		out = step(step_dt, t_s, ci, ei, false)
	_in_presample = false
	return out


func get_stats() -> Dictionary:
	return {
		"active_debris": _active_debris_count,
		"active_sparks": _active_sparks_count,
		"bounces_total": _bounces_total,
		"contacts_total": _contacts_total,
		"debris_pairs_total": _debris_pairs_total,
		"weapon_contacts_total": _weapon_contacts_total,
		"shatters_total": _shatters_total,
		"active_marks": _active_marks_count,
		"cloth_verts": TOTAL_CLOTH_VERTS,
		"field_kind": _field_kind,
	}


static func verify_collision_math() -> Dictionary:
	var errors: Array[String] = []
	var checks := 0
	var script_res = load("res://addons/pixelfx3d/core/physics_3d.gd")

	# ------------------------------------------------------------------
	# (a) Spatial Hash Broadphase vs Brute-Force Exact Pair Equivalence
	# ------------------------------------------------------------------
	var eng_a = script_res.new()
	eng_a._d_active.fill(0)
	eng_a._d_ambient.fill(0)
	eng_a._d_sleeping.fill(0)
	eng_a._seed_rng(0x1234ABCD)
	var n_test := 48
	for i in n_test:
		eng_a._d_active[i] = 1
		eng_a._d_rad[i] = eng_a._randf_range(0.11, 0.24)
		eng_a._d_pos[i] = Vector3(
			eng_a._randf_range(-1.1, 1.1),
			eng_a._randf_range(0.3, 1.6),
			eng_a._randf_range(-1.1, 1.1)
		)
		eng_a._d_prev_pos[i] = eng_a._d_pos[i]
		eng_a._d_vel[i] = Vector3.ZERO
	eng_a._build_debris_spatial_hash()

	var brute_pairs: Dictionary = {}
	for i in n_test:
		for j in range(i + 1, n_test):
			var min_d: float = eng_a._d_rad[i] + eng_a._d_rad[j]
			if eng_a._d_pos[i].distance_squared_to(eng_a._d_pos[j]) < min_d * min_d:
				brute_pairs[i * 1024 + j] = true

	var hash_pairs: Dictionary = {}
	var dup_count := 0
	for ai in eng_a._active_d_n:
		var i: int = eng_a._active_d_list[ai]
		var cx: int = eng_a._d_cell_x[i]
		var cy: int = eng_a._d_cell_y[i]
		var cz: int = eng_a._d_cell_z[i]
		var pi: Vector3 = eng_a._d_pos[i]
		var ri: float = eng_a._d_rad[i]
		for dx in range(-1, 2):
			var nx := cx + dx
			for dy in range(-1, 2):
				var ny := cy + dy
				for dz in range(-1, 2):
					var nz := cz + dz
					var h := _grid_hash(nx, ny, nz)
					var j: int = eng_a._grid_head[h]
					while j >= 0:
						if j > i and eng_a._d_cell_x[j] == nx and eng_a._d_cell_y[j] == ny and eng_a._d_cell_z[j] == nz:
							var min_d: float = ri + float(eng_a._d_rad[j])
							if pi.distance_squared_to(eng_a._d_pos[j]) < min_d * min_d:
								var key := i * 1024 + j
								if hash_pairs.has(key):
									dup_count += 1
								hash_pairs[key] = true
						j = eng_a._grid_next[j]

	checks += 1
	if brute_pairs.is_empty():
		errors.append("spatial_hash: test cluster produced 0 overlapping pairs")
	elif dup_count > 0:
		errors.append("spatial_hash: produced %d duplicate pair visits" % dup_count)
	elif hash_pairs.size() != brute_pairs.size():
		errors.append("spatial_hash: pair count mismatch hash=%d vs brute=%d" % [hash_pairs.size(), brute_pairs.size()])
	else:
		for k in brute_pairs:
			if not hash_pairs.has(k):
				errors.append("spatial_hash: missed pair key=%d present in brute-force" % int(k))
				break

	# ------------------------------------------------------------------
	# (b) 2-Rock Head-On Collision Momentum, Separation & Sleep Wake-Up
	# ------------------------------------------------------------------
	var eng_b = script_res.new()
	eng_b._d_active.fill(0)
	eng_b._d_ambient.fill(0)
	eng_b._d_sleeping.fill(0)
	eng_b._d_gen.fill(1) # disable shatter so pure elastic impulse momentum is exact
	eng_b._debris_pairs_total = 0
	eng_b._contacts_total = 0
	var i0 := 30
	var i1 := 31
	eng_b._d_active[i0] = 1; eng_b._d_active[i1] = 1
	eng_b._d_pos[i0] = Vector3(-0.10, 1.0, 0.0); eng_b._d_prev_pos[i0] = eng_b._d_pos[i0]
	eng_b._d_pos[i1] = Vector3(0.10, 1.0, 0.0); eng_b._d_prev_pos[i1] = eng_b._d_pos[i1]
	eng_b._d_vel[i0] = Vector3(8.0, 0.0, 0.0)
	eng_b._d_vel[i1] = Vector3(-6.0, 0.0, 0.0)
	eng_b._d_omega[i0] = Vector3.ZERO; eng_b._d_omega[i1] = Vector3.ZERO
	eng_b._d_mass[i0] = 2.0; eng_b._d_mass[i1] = 1.5
	eng_b._d_rad[i0] = 0.16; eng_b._d_rad[i1] = 0.16
	eng_b._d_rest[i0] = 0.70; eng_b._d_rest[i1] = 0.70
	eng_b._d_fric[i0] = 0.50; eng_b._d_fric[i1] = 0.50
	var p_before: Vector3 = eng_b._d_vel[i0] * eng_b._d_mass[i0] + eng_b._d_vel[i1] * eng_b._d_mass[i1]
	var dist_before: float = eng_b._d_pos[i0].distance_to(eng_b._d_pos[i1])
	eng_b._solve_debris_pair_collisions(false)
	var p_after: Vector3 = eng_b._d_vel[i0] * eng_b._d_mass[i0] + eng_b._d_vel[i1] * eng_b._d_mass[i1]
	var dist_after: float = eng_b._d_pos[i0].distance_to(eng_b._d_pos[i1])
	checks += 1
	if eng_b._debris_pairs_total != 1:
		errors.append("rock_collision: expected debris_pairs_total=1, got %d" % eng_b._debris_pairs_total)
	if (p_after - p_before).length() > 1e-3:
		errors.append("rock_collision: momentum not conserved err=%.5f" % (p_after - p_before).length())
	if dist_after <= dist_before + 0.05:
		errors.append("rock_collision: insufficient Baumgarte separation %.3f -> %.3f" % [dist_before, dist_after])
	if (eng_b._d_vel[i1] - eng_b._d_vel[i0]).x <= 0.0:
		errors.append("rock_collision: rocks did not separate after head-on impulse")

	# Sleep-island wake-up check: flying rock strikes sleeping ambient pebble
	eng_b._d_active.fill(0)
	eng_b._d_active[0] = 1; eng_b._d_ambient[0] = 1; eng_b._d_sleeping[0] = 1
	eng_b._d_pos[0] = Vector3(0.0, 0.10, 0.0); eng_b._d_vel[0] = Vector3.ZERO; eng_b._d_mass[0] = 0.8; eng_b._d_rad[0] = 0.10
	eng_b._d_active[32] = 1; eng_b._d_ambient[32] = 0; eng_b._d_sleeping[32] = 0; eng_b._d_gen[32] = 1
	eng_b._d_pos[32] = Vector3(-0.14, 0.12, 0.0); eng_b._d_vel[32] = Vector3(6.0, 0.0, 0.0); eng_b._d_mass[32] = 1.4; eng_b._d_rad[32] = 0.12
	eng_b._solve_debris_pair_collisions(false)
	checks += 1
	if eng_b._d_sleeping[0] != 0 or eng_b._d_vel[0].x <= 0.5:
		errors.append("sleep_wakeup: sleeping ambient pebble failed to wake on impact (sleep=%d vx=%.3f)" % [eng_b._d_sleeping[0], eng_b._d_vel[0].x])

	# ------------------------------------------------------------------
	# (c) Swept-Segment CCD Anti-Tunneling (35 m/s vs 0.08m Thin Shield)
	# ------------------------------------------------------------------
	var eng_c = script_res.new()
	eng_c._d_active.fill(0)
	eng_c._s_active.fill(0)
	eng_c._hit_triggered = true
	eng_c._pre_tremor_done = true
	eng_c._fx_duration = 0.01 # suppress sustained emission during clean unit test
	var r_idx := 40
	eng_c._d_active[r_idx] = 1
	eng_c._d_ambient[r_idx] = 0
	eng_c._d_sleeping[r_idx] = 0
	eng_c._d_gen[r_idx] = 1
	eng_c._d_pos[r_idx] = Vector3(-0.22, 1.20, 0.0)
	eng_c._d_prev_pos[r_idx] = Vector3(-0.22, 1.20, 0.0)
	eng_c._d_vel[r_idx] = Vector3(35.0, 0.0, 0.0)
	eng_c._d_omega[r_idx] = Vector3.ZERO
	eng_c._d_rad[r_idx] = 0.08
	eng_c._d_mass[r_idx] = 1.0
	eng_c._d_rest[r_idx] = 0.65
	eng_c._d_fric[r_idx] = 0.40
	eng_c._d_age[r_idx] = 0.0
	eng_c._d_life[r_idx] = 2.0

	var s_idx := 0
	eng_c._s_active[s_idx] = 1
	eng_c._s_kind[s_idx] = SPARK_NEEDLE
	eng_c._s_pos[s_idx] = Vector3(-0.22, 1.25, 0.05)
	eng_c._s_prev_pos[s_idx] = Vector3(-0.22, 1.25, 0.05)
	eng_c._s_vel[s_idx] = Vector3(35.0, 0.0, 0.0)
	eng_c._s_age[s_idx] = 0.0
	eng_c._s_life[s_idx] = 1.0
	eng_c._s_drag[s_idx] = 0.0
	eng_c._s_grav[s_idx] = 0.0
	eng_c._s_hdr[s_idx] = 3.5

	var shield_enemy := {
		"active": true,
		"pos": Vector3(0.75, 0.0, 0.0),
		"vel": Vector3.ZERO,
		"yaw": PI,
		"radius": 0.40,
		"height": 1.85,
		"blade_base": Vector3(0.75, 1.10, 0.65),
		"blade_tip": Vector3(0.75, 1.60, 1.25),
		"shield_active": true,
		"shield_pos": Vector3(0.0, 1.20, 0.0),
		"shield_normal": Vector3(-1.0, 0.0, 0.0),
		"shield_right": Vector3(0.0, 0.0, 1.0),
		"shield_up": Vector3(0.0, 1.0, 0.0),
		"shield_half": Vector3(0.32, 0.44, 0.08),
	}
	var dummy_caster := {
		"active": false,
		"pos": Vector3(-5.0, 0.0, 0.0),
		"vel": Vector3.ZERO,
		"yaw": 0.0,
	}
	eng_c.step(1.0 / 60.0, 0.5, dummy_caster, shield_enemy, false)
	checks += 1
	if eng_c._d_pos[r_idx].x >= 0.0 or eng_c._d_vel[r_idx].x >= 0.0:
		errors.append("ccd_debris: 35 m/s rock tunneled thin 0.08m shield (x=%.3f vx=%.3f)" % [eng_c._d_pos[r_idx].x, eng_c._d_vel[r_idx].x])
	checks += 1
	if eng_c._s_pos[s_idx].x >= 0.0 or eng_c._s_vel[s_idx].x >= 0.0:
		errors.append("ccd_spark: 35 m/s spark tunneled thin 0.08m shield (x=%.3f vx=%.3f)" % [eng_c._s_pos[s_idx].x, eng_c._s_vel[s_idx].x])

	# ------------------------------------------------------------------
	# (d) Segment-Segment Blade Clash & Segment-OBB Shield Hit
	# ------------------------------------------------------------------
	var eng_d = script_res.new()
	eng_d._d_active.fill(0)
	eng_d._s_active.fill(0)
	eng_d._m_active.fill(0)
	eng_d._hit_triggered = true
	eng_d._pre_tremor_done = true
	eng_d._fx_duration = 0.01

	# Blade-vs-Blade crossing at (1.2, 1.2, 0.0) with high relative swing speed
	var clash_c := {
		"active": true, "pos": Vector3(0.0, 0.0, 0.0), "vel": Vector3.ZERO, "yaw": 0.0,
		"prev_blade_base": Vector3(0.80, 1.15, -0.55), "prev_blade_tip": Vector3(1.55, 1.35, 0.15),
		"blade_base": Vector3(0.80, 1.15, -0.35), "blade_tip": Vector3(1.60, 1.25, 0.45),
		"shield_active": false,
	}
	var clash_e := {
		"active": true, "pos": Vector3(2.4, 0.0, 0.0), "vel": Vector3.ZERO, "yaw": PI,
		"prev_blade_base": Vector3(1.60, 1.15, -0.25), "prev_blade_tip": Vector3(0.85, 1.35, 0.55),
		"blade_base": Vector3(1.60, 1.15, -0.35), "blade_tip": Vector3(0.80, 1.25, 0.45),
		"shield_active": false,
	}
	eng_d.step(1.0 / 60.0, 0.5, clash_c, clash_e, false)
	checks += 1
	var wc_after_clash: int = eng_d._weapon_contacts_total
	if wc_after_clash <= 0:
		errors.append("weapon_contact: blade-vs-blade clash did not register")

	# Blade-vs-Shield OBB intersection
	var shield_c := {
		"active": true, "pos": Vector3(0.0, 0.0, 0.0), "vel": Vector3.ZERO, "yaw": 0.0,
		"prev_blade_base": Vector3(0.70, 1.20, -0.25), "prev_blade_tip": Vector3(1.30, 1.20, -0.20),
		"blade_base": Vector3(0.85, 1.20, 0.0), "blade_tip": Vector3(1.75, 1.20, 0.0),
		"shield_active": false,
	}
	var shield_e := {
		"active": true, "pos": Vector3(2.2, 0.0, 0.0), "vel": Vector3.ZERO, "yaw": PI,
		"prev_blade_base": Vector3(2.2, 1.0, 0.8), "prev_blade_tip": Vector3(2.2, 1.6, 1.4),
		"blade_base": Vector3(2.2, 1.0, 0.8), "blade_tip": Vector3(2.2, 1.6, 1.4),
		"shield_active": true,
		"shield_pos": Vector3(1.50, 1.20, 0.0),
		"shield_normal": Vector3(-1.0, 0.0, 0.0),
		"shield_right": Vector3(0.0, 0.0, 1.0),
		"shield_up": Vector3(0.0, 1.0, 0.0),
		"shield_half": Vector3(0.32, 0.44, 0.08),
	}
	eng_d.step(1.0 / 60.0, 0.6, shield_c, shield_e, false)
	checks += 1
	if eng_d._weapon_contacts_total <= wc_after_clash:
		errors.append("weapon_contact: blade-vs-shield OBB hit did not register")

	# ------------------------------------------------------------------
	# (e) Cloth-vs-Debris Deflection & Secondary Shattering Sanity
	# ------------------------------------------------------------------
	var eng_e0 = script_res.new()
	var eng_e1 = script_res.new()
	eng_e0._d_active.fill(0); eng_e1._d_active.fill(0)
	eng_e0._reset_banners_pose(); eng_e1._reset_banners_pose()
	var target_vi := 4 * BANNER_COLS + 2
	var b_mid: Vector3 = eng_e1._c_pos[target_vi]
	var bd := 50
	eng_e1._d_active[bd] = 1
	eng_e1._d_ambient[bd] = 0
	eng_e1._d_sleeping[bd] = 0
	eng_e1._d_pos[bd] = b_mid + Vector3(0.0, 0.0, -0.10)
	eng_e1._d_prev_pos[bd] = eng_e1._d_pos[bd]
	eng_e1._d_vel[bd] = Vector3(0.0, 0.0, 14.0)
	eng_e1._d_rad[bd] = 0.22
	eng_e1._d_mass[bd] = 2.0
	eng_e1._d_life[bd] = 2.0
	eng_e0._ck_active = false; eng_e0._ek_active = false
	eng_e1._ck_active = false; eng_e1._ek_active = false
	for _k in 4:
		eng_e0._step_cloth_substep(1.0 / 120.0, 0.0, Vector3(-10, 0, 0), Vector3(10, 0, 0), 0.0)
		eng_e1._d_prev_pos[bd] = eng_e1._d_pos[bd]
		eng_e1._d_pos[bd] += eng_e1._d_vel[bd] * (1.0 / 120.0)
		eng_e1._step_cloth_substep(1.0 / 120.0, 0.0, Vector3(-10, 0, 0), Vector3(10, 0, 0), 0.0)
	var cloth_delta: float = eng_e1._c_pos[target_vi].z - eng_e0._c_pos[target_vi].z
	checks += 1
	if _is_bad_v3(eng_e1._c_pos[target_vi]) or cloth_delta < 0.02:
		errors.append("cloth_debris: expected +Z deflection >= 0.02m, got %.4f" % cloth_delta)

	# Secondary shattering on high-energy floor impact (vn > 6.5, rad >= 0.125, gen == 0)
	var eng_s = script_res.new()
	eng_s._d_active.fill(0)
	eng_s._hit_triggered = true
	eng_s._pre_tremor_done = true
	eng_s._fx_duration = 0.01
	var sh_i := 42
	eng_s._d_active[sh_i] = 1
	eng_s._d_ambient[sh_i] = 0
	eng_s._d_sleeping[sh_i] = 0
	eng_s._d_gen[sh_i] = 0
	eng_s._d_pos[sh_i] = Vector3(0.0, 0.20, 0.0)
	eng_s._d_prev_pos[sh_i] = Vector3(0.0, 0.20, 0.0)
	eng_s._d_vel[sh_i] = Vector3(2.0, -11.5, 0.0)
	eng_s._d_rad[sh_i] = 0.18
	eng_s._d_mass[sh_i] = 2.4
	eng_s._d_life[sh_i] = 2.0
	eng_s._d_rest[sh_i] = 0.35
	eng_s._d_fric[sh_i] = 0.62
	eng_s.step(1.0 / 60.0, 0.5, dummy_caster, {"active": false, "pos": Vector3(8.0, 0.0, 0.0)}, false)
	checks += 1
	if eng_s._shatters_total < 1:
		errors.append("shatter: high-energy impact vn=11.5 on rad=0.18 gen=0 did not fracture")

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"checks": checks,
	}


static func verify_all(lib) -> Dictionary:
	var errors: Array[String] = []
	var field_seen: Dictionary = {}
	var total_bounces: int = 0
	var checked: int = 0

	if lib == null:
		errors.append("verify_all: lib is null")
		return {
			"ok": false,
			"checked": 0,
			"field_types": 0,
			"total_bounces": 0,
			"cloth_verts": TOTAL_CLOTH_VERTS,
			"errors": errors,
		}

	var all_ids: Array = lib.ids()
	var eng = load("res://addons/pixelfx3d/core/physics_3d.gd").new()
	eng._ingest_colliders({
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [
			{"pos": Vector3(12.0, 0.0, 8.0), "radius": 0.85, "height": 5.5},
			{"pos": Vector3(-10.0, 0.0, -9.0), "radius": 0.85, "height": 5.5},
		],
		"braziers": [
			{"pos": Vector3(7.4, 0.0, 7.4), "radius": 0.65, "height": 1.65},
			{"pos": Vector3(-7.4, 0.0, 7.4), "radius": 0.65, "height": 1.65},
		],
	})

	var caster := {
		"pos": Vector3(0.0, 0.0, 0.0),
		"vel": Vector3(1.8, 0.0, 0.2),
		"yaw": 0.0,
		"radius": 0.45,
		"height": 1.85,
		"blade_base": Vector3(0.5, 1.15, 0.0),
		"blade_tip": Vector3(1.45, 1.25, 0.1),
		"active": true,
	}
	var enemy := {
		"pos": Vector3(3.2, 0.0, 0.0),
		"vel": Vector3(-0.6, 0.0, 0.0),
		"yaw": PI,
		"radius": 0.45,
		"height": 1.85,
		"blade_base": Vector3(2.7, 1.15, 0.0),
		"blade_tip": Vector3(1.85, 1.22, -0.1),
		"active": true,
	}

	var deep_tested_fields: Dictionary = {}
	for idx in all_ids.size():
		var fx_id := str(all_ids[idx])
		var meta: Dictionary = lib.meta_of(fx_id)
		var prof := classify_effect(fx_id, meta)
		var fk := str(prof.get("field_kind", ""))
		if fk.is_empty():
			errors.append("%s: empty field_kind" % fx_id)
			continue
		field_seen[fk] = int(field_seen.get(fk, 0)) + 1

		var is_deep := not deep_tested_fields.has(fk)
		if is_deep:
			deep_tested_fields[fk] = true

		eng.reset_for_effect(fx_id, meta, 101 + idx, Vector3(1.4, 0.0, 0.0), false)
		var hit_t := float(eng._fx_hit_time)
		var ticks := 20 if is_deep else 3
		var dt_tick := (1.0 / 30.0) if is_deep else (1.0 / 30.0)
		var t_base := maxf(0.0, hit_t - 0.01)

		var last_res: Dictionary = {}
		for ti in ticks:
			var t_cur := t_base + float(ti) * dt_tick
			last_res = eng.step(dt_tick, t_cur, caster, enemy, false)

		# Validate step output finiteness
		var bad_out := _validate_step_output(last_res)
		if not bad_out.is_empty():
			errors.append("%s: %s" % [fx_id, bad_out])

		# Validate debris floor containment & finiteness
		for di in MAX_DEBRIS:
			if eng._d_active[di] == 0:
				continue
			var dp: Vector3 = eng._d_pos[di]
			var dv: Vector3 = eng._d_vel[di]
			if _is_bad_v3(dp) or _is_bad_v3(dv):
				errors.append("%s: NaN/Inf in debris[%d]" % [fx_id, di])
				break
			if dp.y < -0.05:
				errors.append("%s: debris[%d] fell below floor y=%.3f" % [fx_id, di, dp.y])
				break

		# Validate sparks finiteness & floor containment
		for si in MAX_SPARKS:
			if eng._s_active[si] == 0:
				continue
			var sp: Vector3 = eng._s_pos[si]
			var sv: Vector3 = eng._s_vel[si]
			if _is_bad_v3(sp) or _is_bad_v3(sv):
				errors.append("%s: NaN/Inf in spark[%d]" % [fx_id, si])
				break
			if sp.y < -0.05:
				errors.append("%s: spark[%d] fell below floor y=%.3f" % [fx_id, si, sp.y])
				break

		# Validate Verlet cloth finiteness & constraint bounds
		for bi in BANNER_COUNT:
			var anchor := Vector3(eng._banner_anchors[bi].x, eng._floor_y + BANNER_TOP_Y, eng._banner_anchors[bi].z)
			var base_idx := bi * BANNER_VERTS
			for vi in BANNER_VERTS:
				var cp: Vector3 = eng._c_pos[base_idx + vi]
				if _is_bad_v3(cp):
					errors.append("%s: NaN/Inf in cloth[%d]" % [fx_id, base_idx + vi])
					break
				if cp.y < -0.05:
					errors.append("%s: cloth[%d] clipped floor y=%.3f" % [fx_id, base_idx + vi, cp.y])
					break
				if cp.distance_to(anchor) > 5.0:
					errors.append("%s: cloth[%d] exploded dist=%.2f" % [fx_id, base_idx + vi, cp.distance_to(anchor)])
					break

		total_bounces += int(last_res.get("bounces_total", 0))
		checked += 1

	# Verify presample_to determinism on hero crater effect
	var hero_id := "explosions/small-explosion" if lib.has("explosions/small-explosion") else str(all_ids[0])
	var hero_meta: Dictionary = lib.meta_of(hero_id)
	var ps1: Dictionary = eng.presample_to(hero_id, hero_meta, 777, Vector3(1.6, 0.0, 0.0), 0.75)
	var ps2: Dictionary = eng.presample_to(hero_id, hero_meta, 777, Vector3(1.6, 0.0, 0.0), 0.75)
	if int(ps1.get("bounces_total", -1)) != int(ps2.get("bounces_total", -2)):
		errors.append("presample_to nondeterministic bounces: %d vs %d" % [int(ps1.get("bounces_total", 0)), int(ps2.get("bounces_total", 0))])
	total_bounces += int(ps1.get("bounces_total", 0))

	if total_bounces <= 0:
		errors.append("expected >0 total bounces across suite, got 0")
	if field_seen.size() < 7:
		errors.append("expected >=7 distinct force field archetypes, got %d" % field_seen.size())

	return {
		"ok": errors.is_empty(),
		"checked": checked,
		"field_types": field_seen.size(),
		"total_bounces": total_bounces,
		"cloth_verts": TOTAL_CLOTH_VERTS,
		"errors": errors,
	}


static func _validate_step_output(d: Dictionary) -> String:
	var req_keys := [
		"cam_pos_offset", "cam_look_offset", "cam_roll", "cam_fov_kick",
		"caster_cloak_whip", "caster_wind_gust", "enemy_cloak_whip", "enemy_wind_gust",
		"active_debris", "active_sparks", "bounces_total", "contacts_total",
		"debris_pairs_total", "weapon_contacts_total", "shatters_total", "active_marks",
		"field_kind",
	]
	for k in req_keys:
		if not d.has(k):
			return "missing key '%s'" % k
	if _is_bad_v3(d["cam_pos_offset"]) or _is_bad_v3(d["cam_look_offset"]):
		return "NaN/Inf in camera Vector3 offset"
	for fk in ["cam_roll", "cam_fov_kick", "caster_cloak_whip", "caster_wind_gust", "enemy_cloak_whip", "enemy_wind_gust"]:
		if _is_bad_f(float(d[fk])):
			return "NaN/Inf in '%s'" % fk
	return ""


# ==============================================================================
# 3D Dynamic Force Field Classification (Covers ALL 244 effects deterministically)
# ==============================================================================

static func classify_effect(fx_id: String, meta: Dictionary) -> Dictionary:
	var low := fx_id.to_lower()
	var slash := low.find("/")
	var cat := low.substr(0, slash) if slash >= 0 else str(meta.get("category", "")).to_lower()
	var nm := low.substr(slash + 1) if slash >= 0 else low
	var theme := str(meta.get("theme", "")).to_lower()

	var field_kind := FIELD_AMBIENT
	var style := STYLE_BASALT_MAGMA
	var theme_col := Color(1.0, 0.46, 0.14, 1.0)
	var spark_col := Color(1.0, 0.78, 0.34, 1.0)
	var dust_col := Color(0.48, 0.44, 0.38, 1.0)
	var wave_speed := 13.5
	var wave_strength := 16.0
	var wave_thickness := 2.4

	# --- 1. Force-Field Archetype Classification ---
	if nm.contains("black-hole") or nm.contains("implosion") or nm.contains("whirlpool") \
			or nm.contains("tornado") or nm.contains("vortex") or nm.contains("tractor-beam") \
			or nm.contains("gravity") or nm.contains("void-orb") or nm.contains("soul-drain") \
			or nm.contains("life-steal") or nm.contains("eclipse") or nm.contains("portal") \
			or nm.contains("warp-in") or nm.contains("warp-out"):
		field_kind = FIELD_VORTEX
		wave_speed = 11.0
		wave_strength = 22.0
		wave_thickness = 3.2
	elif nm.contains("ground-pound") or nm.contains("ground-slam") or nm.contains("earth-stomp") \
			or nm.contains("heavy-landing") or nm.contains("quake") or nm.contains("boulder") \
			or nm.contains("earth-spike") or nm.contains("hammer-smash") or nm.contains("dirt-explosion") \
			or nm.contains("petrified") or nm.contains("root-snare") or nm.contains("thorns"):
		field_kind = FIELD_CRATER
		wave_speed = 15.0
		wave_strength = 28.0
		wave_thickness = 2.8
	elif nm.contains("meteor") or nm.contains("star-fall") or nm.contains("lightning-strike") \
			or nm.contains("lightning-call") or nm.contains("smite") or nm.contains("icicle-fall") \
			or nm.contains("shooting-stars") or nm.contains("storm-cloud") or nm.contains("waterfall"):
		field_kind = FIELD_SKY
		wave_speed = 17.5
		wave_strength = 26.0
		wave_thickness = 2.6
	elif nm.contains("frost-nova") or nm.contains("ice-shatter") or nm.contains("shatter-death") \
			or nm.contains("shatter-wipe") or nm.contains("freeze") or nm.contains("frozen") \
			or nm.contains("ice-crystal") or nm.contains("ice-spikes") or nm.contains("crystal-shard") \
			or nm.contains("snowflake-burst") or (cat == "ice" and not nm.contains("breath") and not nm.contains("lance")):
		field_kind = FIELD_FROST
		wave_speed = 15.5
		wave_strength = 20.0
		wave_thickness = 2.5
	elif nm.contains("parry") or nm.contains("shield-block") or nm.contains("ricochet") \
			or nm.contains("crit-hit") or nm.contains("hit-spark") or nm.contains("hit-flash") \
			or nm.contains("impact-frame") or nm.contains("blunt-hit") or nm.contains("bullet-impact") \
			or nm.contains("zap-hit") or nm.contains("spark-arc") or nm.contains("chain-lightning") \
			or nm.contains("double-slash") or nm.contains("sword-combo") or nm.contains("dagger-flurry") \
			or nm.contains("spin-slash") or nm.contains("uppercut") or nm.contains("divine-shield") \
			or nm.contains("force-field"):
		field_kind = FIELD_CLASH
		wave_speed = 18.0
		wave_strength = 17.5
		wave_thickness = 2.0
	elif cat == "explosions" or nm.contains("explosion") or nm.contains("nuke") or nm.contains("grenade") \
			or nm.contains("firework") or nm.contains("thunderclap") or nm.contains("emp-blast") \
			or nm.contains("mana-burst") or nm.contains("sunburst") or nm.contains("smoke-bomb") \
			or nm.contains("cartoon-pow") or nm.contains("acid-splash") \
			or nm.contains("energy-core") or nm.contains("charge-up") or nm.contains("ball-lightning") \
			or nm.contains("plasma-ball") or nm.contains("tesla-coil") or nm.contains("fire-ring"):
		field_kind = FIELD_SHOCKWAVE
		wave_speed = 16.5
		wave_strength = 26.5 if (nm.contains("big") or nm.contains("nuke") or nm.contains("dark")) else 21.0
		wave_thickness = 2.9
	elif cat == "melee" or cat == "projectiles" or cat == "moves" \
			or nm.contains("breath") or nm.contains("flamethrower") or nm.contains("water-jet") \
			or nm.contains("arcane-beam") or nm.contains("arcane-missiles") or nm.contains("ice-lance") \
			or nm.contains("fireball") or nm.contains("wave-crash") or nm.contains("leaf-storm") \
			or nm.contains("blizzard") or nm.contains("vine-whip") or nm.contains("slash-wipe") \
			or nm.contains("jetpack") or nm.contains("laser-grid") or nm.contains("geyser") \
			or nm.contains("fountain") or nm.contains("splash") or nm.contains("water-orb"):
		field_kind = FIELD_DIRECTIONAL
		wave_speed = 17.0
		wave_strength = 16.5
		wave_thickness = 2.3
	elif cat == "holy" or cat == "arcane" or cat == "fire" or cat == "spawn" or cat == "pickups" \
			or cat == "status" or cat == "shadow" or cat == "lightning" or cat == "scifi" \
			or nm.contains("bloom") or nm.contains("poison") or nm.contains("toxic") or nm.contains("spore-burst"):
		field_kind = FIELD_CEREMONIAL
		wave_speed = 11.5
		wave_strength = 12.5
		wave_thickness = 2.6
	else:
		# weather, critters, water/ambient, ui, transitions
		field_kind = FIELD_AMBIENT
		wave_speed = 9.5
		wave_strength = 9.0
		wave_thickness = 3.0

	# --- 2. Material Style & Palette Theme ---
	if cat == "ice" or nm.contains("frost") or nm.contains("ice") or nm.contains("snow") \
			or nm.contains("blizzard") or nm.contains("freeze") or nm.contains("frozen"):
		style = STYLE_ICE_CRYSTAL
		theme_col = Color(0.54, 0.86, 1.0, 1.0)
		spark_col = Color(0.80, 0.96, 1.0, 1.0)
		dust_col = Color(0.68, 0.86, 0.98, 1.0)
	elif cat == "shadow" or nm.contains("dark") or nm.contains("black") or nm.contains("void") \
			or nm.contains("curse") or nm.contains("necro") or nm.contains("hex") or nm.contains("eclipse"):
		style = STYLE_ABYSS_OBSIDIAN
		theme_col = Color(0.72, 0.22, 0.96, 1.0) if not theme.contains("death") else Color(0.92, 0.16, 0.24, 1.0)
		spark_col = Color(0.86, 0.44, 1.0, 1.0)
		dust_col = Color(0.28, 0.18, 0.36, 1.0)
	elif cat == "arcane" or cat == "scifi" or nm.contains("plasma") or nm.contains("glint") \
			or nm.contains("mana") or nm.contains("laser") or nm.contains("crystal") or nm.contains("warp"):
		style = STYLE_ARCANE_RUNE
		theme_col = Color(0.32, 0.78, 1.0, 1.0)
		spark_col = Color(0.62, 0.92, 1.0, 1.0)
		dust_col = Color(0.34, 0.56, 0.78, 1.0)
	elif cat == "holy" or cat == "pickups" or cat == "ui" or nm.contains("gold") or nm.contains("grace") \
			or nm.contains("sun") or nm.contains("coin") or nm.contains("loot"):
		style = STYLE_HOLY_GOLD
		theme_col = Color(1.0, 0.84, 0.36, 1.0)
		spark_col = Color(1.0, 0.94, 0.62, 1.0)
		dust_col = Color(0.76, 0.64, 0.38, 1.0)
	elif cat == "lightning" or nm.contains("lightning") or nm.contains("thunder") or nm.contains("zap") \
			or nm.contains("spark") or nm.contains("tesla") or nm.contains("emp"):
		style = STYLE_ARCANE_RUNE
		theme_col = Color(1.0, 0.82, 0.32, 1.0) if not nm.contains("ancient") else Color(1.0, 0.34, 0.26, 1.0)
		spark_col = Color(1.0, 0.96, 0.68, 1.0)
		dust_col = Color(0.56, 0.54, 0.48, 1.0)
	elif cat == "melee" or cat == "impacts" or cat == "projectiles":
		style = STYLE_IRON_CHARCOAL
		theme_col = Color(1.0, 0.68, 0.28, 1.0)
		spark_col = Color(1.0, 0.88, 0.52, 1.0)
		dust_col = Color(0.50, 0.46, 0.42, 1.0)
	elif cat == "water":
		style = STYLE_ICE_CRYSTAL
		theme_col = Color(0.34, 0.76, 0.95, 1.0)
		spark_col = Color(0.75, 0.95, 1.0, 1.0)
		dust_col = Color(0.58, 0.82, 0.92, 1.0)
	elif cat == "nature" and nm.contains("spore"):
		style = STYLE_BASALT_MAGMA
		theme_col = Color(0.22, 0.82, 0.66, 1.0)
		spark_col = Color(0.68, 0.98, 0.88, 1.0)
		dust_col = Color(0.14, 0.36, 0.34, 1.0)
	elif cat == "nature" and (nm.contains("poison") or nm.contains("acid") or nm.contains("toxic") or nm.contains("leaf")):
		style = STYLE_BASALT_MAGMA
		theme_col = Color(0.48, 0.86, 0.28, 1.0)
		spark_col = Color(0.74, 0.96, 0.46, 1.0)
		dust_col = Color(0.36, 0.48, 0.30, 1.0)
	else:
		# Explosions, Fire, Earth/Crater, Heavy moves -> Volcanic basalt slabs with molten amber seams
		style = STYLE_BASALT_MAGMA
		theme_col = Color(1.0, 0.46, 0.14, 1.0)
		spark_col = Color(1.0, 0.78, 0.32, 1.0)
		dust_col = Color(0.52, 0.44, 0.36, 1.0)

	return {
		"field_kind": field_kind,
		"debris_style": style,
		"theme_color": theme_col,
		"spark_color": spark_col,
		"dust_color": dust_col,
		"wave_speed": wave_speed,
		"wave_strength": wave_strength,
		"wave_thickness": wave_thickness,
	}


# ==============================================================================
# Colliders & Initialization Helpers
# ==============================================================================

func _ingest_colliders(colliders: Dictionary) -> void:
	_floor_y = float(colliders.get("floor_y", 0.0))
	if _is_bad_f(_floor_y):
		_floor_y = 0.0
	_arena_radius = clampf(float(colliders.get("arena_radius", 30.0)), 8.0, 120.0)

	_cyl_pos.clear()
	_cyl_rad.clear()
	_cyl_h.clear()
	_cyl_is_brazier.clear()
	_cyl_bowl_y.clear()
	_cyl_bowl_r.clear()
	_cyl_max_r.clear()
	_cyl_inner_r.clear()
	_cyl_min_inner_r = 1e9

	_drum_a.clear()
	_drum_b.clear()
	_drum_rad.clear()
	_drum_mid.clear()
	_drum_bound_r.clear()
	_drum_inner_r.clear()
	_drum_min_inner_r = 1e9

	_box_pos.clear()
	_box_half.clear()
	_box_cos.clear()
	_box_sin.clear()
	_box_bound_r.clear()
	_box_inner_r.clear()
	_box_min_inner_r = 1e9

	# 1. Pillars (shaft cylinder + optional square plinth OBB at base)
	var pillars: Variant = colliders.get("pillars", [])
	if pillars is Array:
		for item in pillars:
			if not (item is Dictionary):
				continue
			var p: Vector3 = _safe_v3(item.get("pos", Vector3.ZERO), Vector3.ZERO)
			var r := clampf(float(item.get("radius", 0.75)), 0.15, 4.0)
			var h := clampf(float(item.get("height", 3.5)), 0.4, 20.0)
			_cyl_pos.append(p)
			_cyl_rad.append(r)
			_cyl_h.append(h)
			_cyl_is_brazier.append(0)
			_cyl_bowl_y.append(0.0)
			_cyl_bowl_r.append(0.0)
			_cyl_max_r.append(r)

			if item.has("plinth_half"):
				var ph_raw: Variant = item.get("plinth_half")
				var ph := Vector3.ZERO
				if ph_raw is Vector3:
					ph = _safe_v3(ph_raw, Vector3.ZERO)
				elif ph_raw is float or ph_raw is int:
					var pv := float(ph_raw)
					ph = Vector3(pv, 0.35, pv)
				if ph.x > 0.05 and ph.y > 0.05 and ph.z > 0.05:
					ph = Vector3(clampf(ph.x, 0.05, 8.0), clampf(ph.y, 0.05, 4.0), clampf(ph.z, 0.05, 8.0))
					var pyaw := float(item.get("plinth_yaw", item.get("yaw", 0.0)))
					if _is_bad_f(pyaw):
						pyaw = 0.0
					_append_box_collider(Vector3(p.x, p.y + ph.y, p.z), ph, pyaw)

	# 2. Standing Wrought-Iron Braziers (pedestal cylinder + elevated fire bowl cylinder)
	var braziers: Variant = colliders.get("braziers", [])
	if braziers is Array:
		for item in braziers:
			if not (item is Dictionary):
				continue
			var p: Vector3 = _safe_v3(item.get("pos", Vector3.ZERO), Vector3.ZERO)
			var r := clampf(float(item.get("radius", 0.55)), 0.15, 4.0)
			var h := clampf(float(item.get("height", 1.65)), 0.4, 12.0)
			var is_braz := 1 if bool(item.get("is_brazier", true)) else 0
			var bowl_y_raw := float(item.get("bowl_y", p.y + h * 0.84))
			if _is_bad_f(bowl_y_raw):
				bowl_y_raw = p.y + h * 0.84
			var bowl_y := maxf(p.y + 0.25, bowl_y_raw)
			var bowl_r := clampf(float(item.get("bowl_radius", r * 1.35)), r, 4.0)
			_cyl_pos.append(p)
			_cyl_rad.append(r)
			_cyl_h.append(maxf(h, bowl_y - p.y + 0.28))
			_cyl_is_brazier.append(is_braz)
			_cyl_bowl_y.append(bowl_y)
			_cyl_bowl_r.append(bowl_r)
			_cyl_max_r.append(maxf(r, bowl_r))

	# 3. Fallen Column Drums (arbitrary 3D capsules {a, b, radius})
	var drums: Variant = colliders.get("drums", [])
	if drums is Array:
		for item in drums:
			if not (item is Dictionary):
				continue
			var pa: Vector3 = _safe_v3(item.get("a", Vector3.ZERO), Vector3.ZERO)
			var pb: Vector3 = _safe_v3(item.get("b", pa + Vector3(1.0, 0.0, 0.0)), pa + Vector3(1.0, 0.0, 0.0))
			var dr := clampf(float(item.get("radius", 0.65)), 0.10, 4.0)
			var mid := (pa + pb) * 0.5
			var bound := pa.distance_to(pb) * 0.5 + dr
			_drum_a.append(pa)
			_drum_b.append(pb)
			_drum_rad.append(dr)
			_drum_mid.append(mid)
			_drum_bound_r.append(bound)

	# 4. Fractured Masonry Slabs & 20 Perimeter Curb OBB Segments ({pos, half, yaw})
	var boxes: Variant = colliders.get("boxes", [])
	if boxes is Array:
		for item in boxes:
			if not (item is Dictionary):
				continue
			var bp: Vector3 = _safe_v3(item.get("pos", Vector3.ZERO), Vector3.ZERO)
			var bh: Vector3 = _safe_v3(item.get("half", Vector3(0.5, 0.3, 0.5)), Vector3(0.5, 0.3, 0.5))
			bh = Vector3(clampf(absf(bh.x), 0.04, 12.0), clampf(absf(bh.y), 0.04, 12.0), clampf(absf(bh.z), 0.04, 12.0))
			var byaw := float(item.get("yaw", 0.0))
			if _is_bad_f(byaw):
				byaw = 0.0
			_append_box_collider(bp, bh, byaw)

	_finalize_collider_accel()


func _finalize_collider_accel() -> void:
	# Compute inner_r = max(0, hypot(x, z) - bound_r) and sort ascending for exact O(1) early-out + early break
	var cn := _cyl_pos.size()
	_cyl_inner_r.resize(cn)
	for i in cn:
		var p := _cyl_pos[i]
		_cyl_inner_r[i] = maxf(0.0, sqrt(p.x * p.x + p.z * p.z) - _cyl_max_r[i])
	for i in range(1, cn):
		var key_r := _cyl_inner_r[i]
		var kp := _cyl_pos[i]; var krad := _cyl_rad[i]; var kh := _cyl_h[i]
		var kb := _cyl_is_brazier[i]; var kby := _cyl_bowl_y[i]; var kbr := _cyl_bowl_r[i]; var kmr := _cyl_max_r[i]
		var j := i - 1
		while j >= 0 and _cyl_inner_r[j] > key_r:
			_cyl_inner_r[j + 1] = _cyl_inner_r[j]
			_cyl_pos[j + 1] = _cyl_pos[j]; _cyl_rad[j + 1] = _cyl_rad[j]; _cyl_h[j + 1] = _cyl_h[j]
			_cyl_is_brazier[j + 1] = _cyl_is_brazier[j]; _cyl_bowl_y[j + 1] = _cyl_bowl_y[j]
			_cyl_bowl_r[j + 1] = _cyl_bowl_r[j]; _cyl_max_r[j + 1] = _cyl_max_r[j]
			j -= 1
		_cyl_inner_r[j + 1] = key_r
		_cyl_pos[j + 1] = kp; _cyl_rad[j + 1] = krad; _cyl_h[j + 1] = kh
		_cyl_is_brazier[j + 1] = kb; _cyl_bowl_y[j + 1] = kby; _cyl_bowl_r[j + 1] = kbr; _cyl_max_r[j + 1] = kmr
	_cyl_min_inner_r = _cyl_inner_r[0] if cn > 0 else 1e9

	var dn := _drum_a.size()
	_drum_inner_r.resize(dn)
	for i in dn:
		var m := _drum_mid[i]
		_drum_inner_r[i] = maxf(0.0, sqrt(m.x * m.x + m.z * m.z) - _drum_bound_r[i])
	for i in range(1, dn):
		var key_r := _drum_inner_r[i]
		var ka := _drum_a[i]; var kb := _drum_b[i]; var kr := _drum_rad[i]; var km := _drum_mid[i]; var kbr := _drum_bound_r[i]
		var j := i - 1
		while j >= 0 and _drum_inner_r[j] > key_r:
			_drum_inner_r[j + 1] = _drum_inner_r[j]
			_drum_a[j + 1] = _drum_a[j]; _drum_b[j + 1] = _drum_b[j]; _drum_rad[j + 1] = _drum_rad[j]
			_drum_mid[j + 1] = _drum_mid[j]; _drum_bound_r[j + 1] = _drum_bound_r[j]
			j -= 1
		_drum_inner_r[j + 1] = key_r
		_drum_a[j + 1] = ka; _drum_b[j + 1] = kb; _drum_rad[j + 1] = kr; _drum_mid[j + 1] = km; _drum_bound_r[j + 1] = kbr
	_drum_min_inner_r = _drum_inner_r[0] if dn > 0 else 1e9

	var bn := _box_pos.size()
	_box_inner_r.resize(bn)
	for i in bn:
		var p := _box_pos[i]
		_box_inner_r[i] = maxf(0.0, sqrt(p.x * p.x + p.z * p.z) - _box_bound_r[i])
	for i in range(1, bn):
		var key_r := _box_inner_r[i]
		var kp := _box_pos[i]; var kh := _box_half[i]; var kc := _box_cos[i]; var ks := _box_sin[i]; var kbr := _box_bound_r[i]
		var j := i - 1
		while j >= 0 and _box_inner_r[j] > key_r:
			_box_inner_r[j + 1] = _box_inner_r[j]
			_box_pos[j + 1] = _box_pos[j]; _box_half[j + 1] = _box_half[j]
			_box_cos[j + 1] = _box_cos[j]; _box_sin[j + 1] = _box_sin[j]; _box_bound_r[j + 1] = _box_bound_r[j]
			j -= 1
		_box_inner_r[j + 1] = key_r
		_box_pos[j + 1] = kp; _box_half[j + 1] = kh; _box_cos[j + 1] = kc; _box_sin[j + 1] = ks; _box_bound_r[j + 1] = kbr
	_box_min_inner_r = _box_inner_r[0] if bn > 0 else 1e9

	# Pre-filter cylinders within static reach of each fixed Gothic banner standard
	_banner_near_cyls.clear()
	for bi in BANNER_COUNT:
		var list := PackedInt32Array()
		var bx := _banner_anchors[bi].x
		var bz := _banner_anchors[bi].z
		for ci in cn:
			var cp := _cyl_pos[ci]
			var lim := 4.35 + _cyl_max_r[ci]
			var dx := cp.x - bx
			var dz := cp.z - bz
			if dx * dx + dz * dz <= lim * lim:
				list.append(ci)
		_banner_near_cyls.append(list)
	_static_min_inner_r = minf(_cyl_min_inner_r, minf(_drum_min_inner_r, _box_min_inner_r))


static func _field_kind_to_id(fk: String) -> int:
	match fk:
		FIELD_SHOCKWAVE: return FF_SHOCKWAVE
		FIELD_VORTEX: return FF_VORTEX
		FIELD_DIRECTIONAL: return FF_DIRECTIONAL
		FIELD_CRATER: return FF_CRATER
		FIELD_CLASH: return FF_CLASH
		FIELD_FROST: return FF_FROST
		FIELD_SKY: return FF_SKY
		FIELD_CEREMONIAL: return FF_CEREMONIAL
		_: return FF_AMBIENT


func _append_box_collider(pos: Vector3, half: Vector3, yaw: float) -> void:
	_box_pos.append(pos)
	_box_half.append(half)
	_box_cos.append(cos(yaw))
	_box_sin.append(sin(yaw))
	_box_bound_r.append(half.length())


func _unpack_knight_colliders(caster_info: Dictionary, enemy_info: Dictionary, dt: float) -> void:
	var inv_dt := 1.0 / maxf(dt, 1e-4)

	# --- Caster ---
	_ck_active = bool(caster_info.get("active", true))
	_ck_pos = _safe_v3(caster_info.get("pos", Vector3.ZERO), Vector3.ZERO)
	_ck_vel = _safe_v3(caster_info.get("vel", Vector3.ZERO), Vector3.ZERO)
	if _ck_vel.length_squared() > 625.0:
		_ck_vel = _ck_vel.normalized() * 25.0
	_ck_yaw = float(caster_info.get("yaw", 0.0))
	if _is_bad_f(_ck_yaw):
		_ck_yaw = 0.0
	_ck_rad = clampf(float(caster_info.get("radius", 0.45)), 0.15, 1.5)
	_ck_h = clampf(float(caster_info.get("height", 1.85)), 0.6, 4.0)
	var c_fwd := Vector3(cos(_ck_yaw), 0.0, -sin(_ck_yaw))

	_ck_helm_pos = _safe_v3(caster_info.get("helm_pos", _ck_pos + Vector3(0.0, 1.66, 0.0)), _ck_pos + Vector3(0.0, 1.66, 0.0))
	_ck_helm_rad = clampf(float(caster_info.get("helm_rad", 0.24)), 0.10, 0.60)

	_ck_b0 = _safe_v3(caster_info.get("blade_base", _ck_pos + c_fwd * 0.45 + Vector3(0.0, 1.12, 0.0)), _ck_pos + Vector3(0.45, 1.12, 0.0))
	_ck_b1 = _safe_v3(caster_info.get("blade_tip", _ck_pos + c_fwd * 1.15 + Vector3(0.0, 1.18, 0.0)), _ck_pos + Vector3(1.15, 1.18, 0.0))
	_ck_b0_prev = _safe_v3(caster_info.get("prev_blade_base", _ck_b0), _ck_b0)
	_ck_b1_prev = _safe_v3(caster_info.get("prev_blade_tip", _ck_b1), _ck_b1)
	_ck_b0_sub = _ck_b0
	_ck_b1_sub = _ck_b1
	_ck_vbase = (_ck_b0 - _ck_b0_prev) * inv_dt
	if _ck_vbase.length_squared() > 1024.0:
		_ck_vbase = _ck_vbase.normalized() * 32.0
	_ck_vtip = (_ck_b1 - _ck_b1_prev) * inv_dt
	if _ck_vtip.length_squared() > 1024.0:
		_ck_vtip = _ck_vtip.normalized() * 32.0

	_ck_shield_active = _ck_active and bool(caster_info.get("shield_active", false))
	if _ck_shield_active:
		_ck_shield_pos = _safe_v3(caster_info.get("shield_pos", _ck_pos + c_fwd * 0.45 + Vector3(0.0, 1.10, 0.0)), _ck_pos + c_fwd * 0.45 + Vector3(0.0, 1.10, 0.0))
		var cn: Vector3 = _safe_v3(caster_info.get("shield_normal", c_fwd), c_fwd)
		var cr: Vector3 = _safe_v3(caster_info.get("shield_right", Vector3.ZERO), Vector3.ZERO)
		var cu: Vector3 = _safe_v3(caster_info.get("shield_up", Vector3.UP), Vector3.UP)
		_ck_shield_n = cn.normalized() if cn.length_squared() > 1e-6 else c_fwd
		cr = cr - _ck_shield_n * cr.dot(_ck_shield_n)
		if cr.length_squared() > 1e-6:
			_ck_shield_r = cr.normalized()
		else:
			var ref_u := Vector3.RIGHT if absf(_ck_shield_n.y) > 0.92 else Vector3.UP
			_ck_shield_r = ref_u.cross(_ck_shield_n).normalized()
		_ck_shield_u = _ck_shield_n.cross(_ck_shield_r).normalized()
		if _ck_shield_u.dot(cu) < 0.0:
			_ck_shield_u = -_ck_shield_u
		var ch: Vector3 = _safe_v3(caster_info.get("shield_half", Vector3(0.32, 0.44, 0.08)), Vector3(0.32, 0.44, 0.08))
		_ck_shield_half = Vector3(clampf(absf(ch.x), 0.03, 1.5), clampf(absf(ch.y), 0.03, 1.5), clampf(absf(ch.z), 0.02, 1.0))

	# --- Enemy ---
	_ek_active = bool(enemy_info.get("active", true))
	_ek_pos = _safe_v3(enemy_info.get("pos", Vector3(3.2, 0.0, 0.0)), Vector3(3.2, 0.0, 0.0))
	_ek_vel = _safe_v3(enemy_info.get("vel", Vector3.ZERO), Vector3.ZERO)
	if _ek_vel.length_squared() > 625.0:
		_ek_vel = _ek_vel.normalized() * 25.0
	_ek_yaw = float(enemy_info.get("yaw", PI))
	if _is_bad_f(_ek_yaw):
		_ek_yaw = PI
	_ek_rad = clampf(float(enemy_info.get("radius", 0.45)), 0.15, 1.5)
	_ek_h = clampf(float(enemy_info.get("height", 1.85)), 0.6, 4.0)
	var e_fwd := Vector3(cos(_ek_yaw), 0.0, -sin(_ek_yaw))

	_ek_helm_pos = _safe_v3(enemy_info.get("helm_pos", _ek_pos + Vector3(0.0, 1.66, 0.0)), _ek_pos + Vector3(0.0, 1.66, 0.0))
	_ek_helm_rad = clampf(float(enemy_info.get("helm_rad", 0.24)), 0.10, 0.60)

	_ek_b0 = _safe_v3(enemy_info.get("blade_base", _ek_pos + e_fwd * 0.45 + Vector3(0.0, 1.12, 0.0)), _ek_pos + e_fwd * 0.45 + Vector3(0.0, 1.12, 0.0))
	_ek_b1 = _safe_v3(enemy_info.get("blade_tip", _ek_pos + e_fwd * 1.15 + Vector3(0.0, 1.18, 0.0)), _ek_pos + e_fwd * 1.15 + Vector3(0.0, 1.18, 0.0))
	_ek_b0_prev = _safe_v3(enemy_info.get("prev_blade_base", _ek_b0), _ek_b0)
	_ek_b1_prev = _safe_v3(enemy_info.get("prev_blade_tip", _ek_b1), _ek_b1)
	_ek_b0_sub = _ek_b0
	_ek_b1_sub = _ek_b1
	_ek_vbase = (_ek_b0 - _ek_b0_prev) * inv_dt
	if _ek_vbase.length_squared() > 1024.0:
		_ek_vbase = _ek_vbase.normalized() * 32.0
	_ek_vtip = (_ek_b1 - _ek_b1_prev) * inv_dt
	if _ek_vtip.length_squared() > 1024.0:
		_ek_vtip = _ek_vtip.normalized() * 32.0

	_ek_shield_active = _ek_active and bool(enemy_info.get("shield_active", false))
	if _ek_shield_active:
		_ek_shield_pos = _safe_v3(enemy_info.get("shield_pos", _ek_pos + e_fwd * 0.45 + Vector3(0.0, 1.10, 0.0)), _ek_pos + e_fwd * 0.45 + Vector3(0.0, 1.10, 0.0))
		var en: Vector3 = _safe_v3(enemy_info.get("shield_normal", e_fwd), e_fwd)
		var er: Vector3 = _safe_v3(enemy_info.get("shield_right", Vector3.ZERO), Vector3.ZERO)
		var eu: Vector3 = _safe_v3(enemy_info.get("shield_up", Vector3.UP), Vector3.UP)
		_ek_shield_n = en.normalized() if en.length_squared() > 1e-6 else e_fwd
		er = er - _ek_shield_n * er.dot(_ek_shield_n)
		if er.length_squared() > 1e-6:
			_ek_shield_r = er.normalized()
		else:
			var ref_u := Vector3.RIGHT if absf(_ek_shield_n.y) > 0.92 else Vector3.UP
			_ek_shield_r = ref_u.cross(_ek_shield_n).normalized()
		_ek_shield_u = _ek_shield_n.cross(_ek_shield_r).normalized()
		if _ek_shield_u.dot(eu) < 0.0:
			_ek_shield_u = -_ek_shield_u
		var eh: Vector3 = _safe_v3(enemy_info.get("shield_half", Vector3(0.32, 0.44, 0.08)), Vector3(0.32, 0.44, 0.08))
		_ek_shield_half = Vector3(clampf(absf(eh.x), 0.03, 1.5), clampf(absf(eh.y), 0.03, 1.5), clampf(absf(eh.z), 0.02, 1.0))


func _seed_ambient_pebbles() -> void:
	# 28 weathered loose basalt pebbles scattered around duel center (1.6, floor_y, 0.0)
	var duel_center := Vector3(1.6, _floor_y, 0.0)
	for i in AMBIENT_PEBBLE_COUNT:
		var t_ring := float(i) / float(AMBIENT_PEBBLE_COUNT)
		var ang := t_ring * TAU + _randf_range(-0.14, 0.14)
		var dist := lerpf(1.05, 5.15, sqrt(_randf()))
		var px := duel_center.x + cos(ang) * dist
		var pz := duel_center.z + sin(ang) * dist

		# Keep clear of initial knight boots at (0,0,0) and (3.2,0,0)
		var dc := Vector2(px, pz)
		if dc.length() < 0.72:
			dc = dc.normalized() * 0.85 if dc.length_squared() > 1e-4 else Vector2(-0.85, 0.35)
			px = dc.x; pz = dc.y
		var de := Vector2(px - 3.2, pz)
		if de.length() < 0.72:
			de = de.normalized() * 0.85 if de.length_squared() > 1e-4 else Vector2(0.85, -0.35)
			px = 3.2 + de.x; pz = de.y

		var rad := _randf_range(0.055, 0.118)
		var sx := rad * _randf_range(1.15, 1.85)
		var sy := rad * _randf_range(0.55, 0.92)
		var sz := rad * _randf_range(1.05, 1.65)
		var q := _quat_from_euler_xyz(
			_randf_range(-0.35, 0.35),
			_randf_range(0.0, TAU),
			_randf_range(-0.35, 0.35)
		)

		_d_active[i] = 1
		_d_ambient[i] = 1
		_d_sleeping[i] = 1
		_d_gen[i] = 0
		_d_style[i] = STYLE_BASALT_MAGMA
		var y_rest := _floor_y + clampf(sy * 0.92, rad * 0.65, rad * 0.92)
		var p_init := Vector3(px, y_rest, pz)
		_d_pos[i] = p_init
		_d_prev_pos[i] = p_init
		_d_vel[i] = Vector3.ZERO
		_d_omega[i] = Vector3.ZERO
		_d_quat_x[i] = q.x; _d_quat_y[i] = q.y; _d_quat_z[i] = q.z; _d_quat_w[i] = q.w
		_d_scale[i] = Vector3(sx, sy, sz)
		_d_mass[i] = clampf(rad * 12.0, 0.45, 2.2)
		_d_rest[i] = _randf_range(0.32, 0.48)
		_d_fric[i] = _randf_range(0.58, 0.76)
		_d_rad[i] = rad
		_d_sleep_t[i] = 0.5
		_d_age[i] = 0.0
		_d_life[i] = 9999.0
		_d_glow[i] = 0.06
		_d_seed[i] = _randf()
		_d_cr[i] = 0.78; _d_cg[i] = 0.42; _d_cb[i] = 0.18


func _reset_banners_pose() -> void:
	for bi in BANNER_COUNT:
		var base_pos := Vector3(_banner_anchors[bi].x, _floor_y + BANNER_TOP_Y, _banner_anchors[bi].z)
		var yaw: float = _banner_yaws[bi]
		var right_v := Vector3(cos(yaw), 0.0, -sin(yaw))
		var fwd_v := Vector3(sin(yaw), 0.0, cos(yaw))
		var base_idx := bi * BANNER_VERTS
		for r in BANNER_ROWS:
			var fy := float(r) * _c_rest_y
			var billow := sin(float(r) * 0.48 + float(bi) * 1.1) * 0.055 * (float(r) / float(BANNER_ROWS - 1))
			for c in BANNER_COLS:
				var fx := (float(c) / float(BANNER_COLS - 1) - 0.5) * BANNER_WIDTH
				var idx := base_idx + r * BANNER_COLS + c
				var wp := base_pos + right_v * fx + Vector3(0.0, -fy, 0.0) + fwd_v * billow
				_c_pos[idx] = wp
				_c_prev[idx] = wp
				_c_px[idx] = wp.x; _c_py[idx] = wp.y; _c_pz[idx] = wp.z
				_c_prev_x[idx] = wp.x; _c_prev_y[idx] = wp.y; _c_prev_z[idx] = wp.z
				_c_pin[idx] = 1 if r == 0 else 0


func _reset_cloaks(c_pos: Vector3, c_yaw: float, e_pos: Vector3, e_yaw: float) -> void:
	var c_back := Vector3(-cos(c_yaw), 0.0, sin(c_yaw))
	var e_back := Vector3(-cos(e_yaw), 0.0, sin(e_yaw))
	_k_cloak_pos[0] = c_pos + Vector3(0.0, 1.05, 0.0) + c_back * 0.24
	_k_cloak_pos[1] = c_pos + Vector3(0.0, 0.62, 0.0) + c_back * 0.34
	_k_cloak_pos[2] = e_pos + Vector3(0.0, 1.05, 0.0) + e_back * 0.24
	_k_cloak_pos[3] = e_pos + Vector3(0.0, 0.62, 0.0) + e_back * 0.34
	for i in 4:
		_k_cloak_vel[i] = Vector3.ZERO
	_caster_cloak_whip = 0.0
	_caster_wind_gust = 0.0
	_enemy_cloak_whip = 0.0
	_enemy_wind_gust = 0.0


func _zero_camera_spring() -> void:
	_cam_pos = Vector3.ZERO
	_cam_pos_vel = Vector3.ZERO
	_cam_look = Vector3.ZERO
	_cam_look_vel = Vector3.ZERO
	_cam_roll = 0.0
	_cam_roll_vel = 0.0
	_cam_fov = 0.0
	_cam_fov_vel = 0.0


# ==============================================================================
# Effect Event Triggers, Debris & Spark Spawning
# ==============================================================================

func _handle_fx_triggers(
	t_fx: float,
	c_pos: Vector3,
	c_yaw: float,
	c_blade_base: Vector3,
	c_blade_tip: Vector3,
	e_pos: Vector3,
	e_active: bool,
	is_stress: bool
) -> void:
	var fwd := Vector3(cos(c_yaw), 0.0, -sin(c_yaw))
	var impact_pos := _fx_origin
	if _field_kind == FIELD_CLASH or _field_kind == FIELD_DIRECTIONAL:
		if e_active:
			impact_pos = c_blade_tip.lerp(e_pos + Vector3(0.0, 1.15, 0.0), 0.35)
		else:
			impact_pos = c_blade_tip

	# Pre-hit seismic tremor / suction wake-up for ambient pebbles
	if not _pre_tremor_done and t_fx >= maxf(0.0, _fx_hit_time - 0.14):
		_pre_tremor_done = true
		if _field_kind == FIELD_CRATER or _field_kind == FIELD_VORTEX or _field_kind == FIELD_FROST:
			_wake_nearby_pebbles(impact_pos, 5.5, 1.6 if _field_kind == FIELD_VORTEX else 2.2)

	# Primary hit_time detonation / strike / shatter / impact
	if not _hit_triggered and t_fx >= _fx_hit_time:
		_hit_triggered = true
		_wave_active = true
		_wave_t0 = t_fx
		_wave_origin = Vector3(impact_pos.x, maxf(_floor_y + 0.5, impact_pos.y), impact_pos.z)

		_spawn_primary_event(impact_pos, c_pos, fwd, c_blade_base, c_blade_tip, is_stress)
		if not is_stress:
			_inject_camera_impulse(fwd)

	# Sustained secondary emission during active effect window
	if _hit_triggered and t_fx >= _next_emit_t and t_fx < _fx_duration * 0.84:
		var interval := 0.11 if not is_stress else 0.22
		_next_emit_t = t_fx + interval
		_spawn_sustained_particles(t_fx, impact_pos, fwd, c_blade_tip, is_stress)


func _wake_nearby_pebbles(center: Vector3, radius: float, lift: float) -> void:
	var r2 := radius * radius
	for i in AMBIENT_PEBBLE_COUNT:
		if _d_active[i] == 0:
			continue
		var d := _d_pos[i] - center
		d.y = 0.0
		var dist2 := d.length_squared()
		if dist2 < r2:
			_d_sleeping[i] = 0
			_d_sleep_t[i] = 0.0
			var f := 1.0 - sqrt(dist2) / radius
			_d_vel[i] += Vector3(_randf_range(-0.6, 0.6), lift * (0.45 + 0.55 * f), _randf_range(-0.6, 0.6))
			_d_omega[i] += Vector3(_randf_range(-5.0, 5.0), _randf_range(-5.0, 5.0), _randf_range(-5.0, 5.0))


func _spawn_primary_event(
	impact_pos: Vector3,
	c_pos: Vector3,
	fwd: Vector3,
	blade_base: Vector3,
	blade_tip: Vector3,
	is_stress: bool
) -> void:
	var stress_mul := 0.35 if is_stress else 1.0
	var pwr := clampf(0.75 + _fx_shake * 0.85, 0.55, 2.2) * clampf(_fx_scale, 0.6, 1.8)
	var floor_p := Vector3(impact_pos.x, _floor_y + 0.12, impact_pos.z)

	match _field_kind:
		FIELD_CRATER:
			# Dramatic basalt crater upheaval + molten amber slabs + heavy dust & sparks
			var n_deb := int(round(42.0 * stress_mul))
			for _i in n_deb:
				var ang := _randf_range(0.0, TAU)
				var rr := _randf_range(0.18, 1.45)
				var sp := floor_p + Vector3(cos(ang) * rr, _randf_range(0.05, 0.25), sin(ang) * rr)
				var spd := _randf_range(3.2, 8.8) * pwr
				var vy := _randf_range(5.4, 12.2) * pwr
				var vel := Vector3(cos(ang) * spd, vy, sin(ang) * spd)
				var rad := _randf_range(0.10, 0.23)
				_spawn_debris(sp, vel, rad, _debris_style, _theme_color, _randf_range(1.4, 3.2), _randf_range(1.8, 3.4), 0.34, 0.66)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.15, 0.0), int(round(54.0 * stress_mul)), 5.0 * pwr, 13.5 * pwr, Vector3.UP, 1.2, SPARK_NEEDLE, _spark_color, 4.2)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.10, 0.0), int(round(20.0 * stress_mul)), 2.2 * pwr, 5.8 * pwr, Vector3.UP, 1.4, SPARK_DUST, _dust_color, 1.2)
			_blast_ambient_pebbles(floor_p, 7.2, 7.5 * pwr, 6.2 * pwr)

		FIELD_SHOCKWAVE:
			var n_deb := int(round(36.0 * stress_mul))
			for _i in n_deb:
				var ang := _randf_range(0.0, TAU)
				var elev := _randf_range(0.28, 1.15)
				var spd := _randf_range(4.2, 11.5) * pwr
				var dir := Vector3(cos(ang) * cos(elev), sin(elev), sin(ang) * cos(elev))
				var sp := floor_p + Vector3(cos(ang) * _randf_range(0.1, 0.85), _randf_range(0.1, 0.65), sin(ang) * _randf_range(0.1, 0.85))
				var rad := _randf_range(0.08, 0.20)
				_spawn_debris(sp, dir * spd, rad, _debris_style, _theme_color, _randf_range(1.8, 3.8), _randf_range(1.6, 3.2), 0.42, 0.60)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.45, 0.0), int(round(68.0 * stress_mul)), 6.5 * pwr, 16.5 * pwr, Vector3.UP, 1.5, SPARK_NEEDLE, _spark_color, 4.8)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.25, 0.0), int(round(18.0 * stress_mul)), 2.5 * pwr, 6.5 * pwr, Vector3.UP, 1.4, SPARK_DUST, _dust_color, 1.3)
			_blast_ambient_pebbles(floor_p, 8.0, 9.2 * pwr, 5.4 * pwr)

		FIELD_FROST:
			# Jagged sapphire-white crystalline ice shards skittering across basalt
			var n_deb := int(round(38.0 * stress_mul))
			for _i in n_deb:
				var ang := _randf_range(0.0, TAU)
				var spd := _randf_range(4.5, 11.0) * pwr
				var vy := _randf_range(2.2, 7.6) * pwr
				var sp := floor_p + Vector3(cos(ang) * _randf_range(0.15, 1.1), _randf_range(0.08, 0.55), sin(ang) * _randf_range(0.15, 1.1))
				var rad := _randf_range(0.08, 0.19)
				# Low friction so ice shards skitter crisply across the stone floor!
				_spawn_debris(sp, Vector3(cos(ang) * spd, vy, sin(ang) * spd), rad, STYLE_ICE_CRYSTAL, _theme_color, _randf_range(1.6, 3.0), _randf_range(1.7, 3.2), 0.52, 0.22)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.4, 0.0), int(round(52.0 * stress_mul)), 4.5 * pwr, 12.5 * pwr, Vector3.UP, 1.4, SPARK_EMBER, _spark_color, 3.8)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.15, 0.0), int(round(18.0 * stress_mul)), 2.0 * pwr, 5.4 * pwr, Vector3.UP, 1.5, SPARK_DUST, _dust_color, 1.5)
			_blast_ambient_pebbles(floor_p, 6.8, 6.4 * pwr, 3.2 * pwr)

		FIELD_SKY:
			# Meteor / Lightning-Strike / Smite descending sky impact -> splash crater + embers
			var n_deb := int(round(40.0 * stress_mul))
			for _i in n_deb:
				var ang := _randf_range(0.0, TAU)
				var spd := _randf_range(4.0, 10.5) * pwr
				var vy := _randf_range(4.8, 11.4) * pwr
				var sp := floor_p + Vector3(cos(ang) * _randf_range(0.15, 1.15), _randf_range(0.08, 0.35), sin(ang) * _randf_range(0.15, 1.15))
				var rad := _randf_range(0.09, 0.22)
				_spawn_debris(sp, Vector3(cos(ang) * spd, vy, sin(ang) * spd), rad, _debris_style, _theme_color, _randf_range(2.0, 4.0), _randf_range(1.8, 3.3), 0.38, 0.62)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.65, 0.0), int(round(64.0 * stress_mul)), 6.0 * pwr, 16.0 * pwr, Vector3.UP, 1.3, SPARK_NEEDLE, _spark_color, 5.0)
			_blast_ambient_pebbles(floor_p, 8.2, 8.8 * pwr, 6.5 * pwr)

		FIELD_CLASH:
			# Weapon clash / parry / melee hit sparks erupting from exact 3D contact zone!
			var clash_p := blade_base.lerp(blade_tip, 0.72)
			if impact_pos.distance_to(c_pos) > 0.25:
				clash_p = clash_p.lerp(impact_pos, 0.5)
			var n_deb := int(round(18.0 * stress_mul))
			for _i in n_deb:
				var spread_v := (fwd * _randf_range(0.2, 1.0) + Vector3(_randf_range(-0.9, 0.9), _randf_range(0.2, 1.1), _randf_range(-0.9, 0.9))).normalized()
				var spd := _randf_range(3.6, 8.8) * pwr
				var rad := _randf_range(0.055, 0.125)
				_spawn_debris(clash_p, spread_v * spd, rad, _debris_style, _theme_color, _randf_range(1.6, 3.4), _randf_range(1.2, 2.4), 0.55, 0.48)
			_spawn_spark_burst(clash_p, int(round(76.0 * stress_mul)), 6.5 * pwr, 18.0 * pwr, (fwd + Vector3(0.0, 0.45, 0.0)).normalized(), 1.25, SPARK_NEEDLE, _spark_color, 5.4)
			_blast_ambient_pebbles(Vector3(clash_p.x, _floor_y, clash_p.z), 4.6, 4.2 * pwr, 2.6 * pwr)

		FIELD_DIRECTIONAL:
			# Sweeping slash / breath / projectile jet hurling sparks & chips downwind
			var jet_p := Vector3(blade_tip.x, maxf(_floor_y + 0.55, blade_tip.y), blade_tip.z)
			var n_deb := int(round(20.0 * stress_mul))
			for _i in n_deb:
				var cone := (fwd * _randf_range(0.75, 1.35) + Vector3(_randf_range(-0.45, 0.45), _randf_range(0.05, 0.72), _randf_range(-0.55, 0.55))).normalized()
				var spd := _randf_range(4.8, 11.2) * pwr
				var rad := _randf_range(0.06, 0.14)
				_spawn_debris(jet_p + Vector3(_randf_range(-0.2, 0.2), _randf_range(-0.2, 0.2), _randf_range(-0.2, 0.2)), cone * spd, rad, _debris_style, _theme_color, _randf_range(1.3, 2.8), _randf_range(1.3, 2.6), 0.46, 0.52)
			_spawn_spark_burst(jet_p, int(round(56.0 * stress_mul)), 6.0 * pwr, 16.5 * pwr, fwd, 0.72, SPARK_NEEDLE, _spark_color, 4.4)
			_blast_ambient_pebbles(floor_p, 5.2, 4.8 * pwr, 2.4 * pwr)

		FIELD_VORTEX:
			# Gravity-well / black-hole / tornado lifting pebbles & orbiting shards inward!
			var n_deb := int(round(30.0 * stress_mul))
			for _i in n_deb:
				var ang := _randf_range(0.0, TAU)
				var rr := _randf_range(1.4, 4.2)
				var sp := floor_p + Vector3(cos(ang) * rr, _randf_range(0.15, 0.85), sin(ang) * rr)
				var tang := Vector3(-sin(ang), 0.0, cos(ang))
				var inward := Vector3(-cos(ang), 0.0, -sin(ang))
				var vel := tang * _randf_range(4.5, 8.5) + inward * _randf_range(2.0, 4.8) + Vector3(0.0, _randf_range(3.2, 7.2), 0.0)
				var rad := _randf_range(0.075, 0.17)
				_spawn_debris(sp, vel, rad, _debris_style, _theme_color, _randf_range(1.5, 3.2), _randf_range(2.0, 3.6), 0.40, 0.52)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.8, 0.0), int(round(50.0 * stress_mul)), 4.0, 10.5, Vector3.UP, 1.6, SPARK_EMBER, _spark_color, 4.0)
			_wake_nearby_pebbles(floor_p, 7.0, 3.8 * pwr)

		FIELD_CEREMONIAL:
			var n_deb := int(round(16.0 * stress_mul))
			for _i in n_deb:
				var ang := _randf_range(0.0, TAU)
				var rr := _randf_range(0.35, 2.1)
				var sp := floor_p + Vector3(cos(ang) * rr, _randf_range(0.08, 0.45), sin(ang) * rr)
				var vel := Vector3(cos(ang) * _randf_range(1.2, 3.8), _randf_range(3.4, 7.8) * pwr, sin(ang) * _randf_range(1.2, 3.8))
				var rad := _randf_range(0.06, 0.13)
				_spawn_debris(sp, vel, rad, _debris_style, _theme_color, _randf_range(1.5, 3.2), _randf_range(1.6, 2.8), 0.42, 0.56)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.4, 0.0), int(round(44.0 * stress_mul)), 3.2, 9.0, Vector3.UP, 1.3, SPARK_EMBER, _spark_color, 4.0)
			_wake_nearby_pebbles(floor_p, 4.5, 2.4 * pwr)

		_:
			# Ambient wind / weather / subtle burst
			var n_deb := int(round(10.0 * stress_mul))
			for _i in n_deb:
				var ang := _randf_range(0.0, TAU)
				var sp := floor_p + Vector3(cos(ang) * _randf_range(0.4, 2.4), _randf_range(0.15, 0.6), sin(ang) * _randf_range(0.4, 2.4))
				var vel := Vector3(cos(ang) * _randf_range(1.5, 3.8), _randf_range(2.6, 5.8), sin(ang) * _randf_range(1.5, 3.8))
				_spawn_debris(sp, vel, _randf_range(0.055, 0.11), _debris_style, _theme_color, 1.2, _randf_range(1.3, 2.4), 0.44, 0.58)
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.5, 0.0), int(round(28.0 * stress_mul)), 2.5, 7.2, Vector3.UP, 1.5, SPARK_EMBER, _spark_color, 3.0)
			_wake_nearby_pebbles(floor_p, 3.8, 1.8)


func _spawn_sustained_particles(
	_t_fx: float,
	impact_pos: Vector3,
	fwd: Vector3,
	blade_tip: Vector3,
	is_stress: bool
) -> void:
	var count_mul := 0.35 if is_stress else 1.0
	var floor_p := Vector3(impact_pos.x, _floor_y + 0.12, impact_pos.z)
	match _field_kind:
		FIELD_SKY:
			var ang := _randf_range(0.0, TAU)
			var rr := _randf_range(0.3, 2.2)
			var p := floor_p + Vector3(cos(ang) * rr, 0.12, sin(ang) * rr)
			_spawn_spark_burst(p, maxi(2, int(round(10.0 * count_mul))), 4.0, 11.0, Vector3.UP, 1.2, SPARK_NEEDLE, _spark_color, 4.4)
			if not is_stress:
				_spawn_debris(p, Vector3(cos(ang) * 3.5, _randf_range(4.2, 7.6), sin(ang) * 3.5), _randf_range(0.07, 0.14), _debris_style, _theme_color, 2.2, 1.8, 0.40, 0.60)
		FIELD_DIRECTIONAL, FIELD_CLASH:
			_spawn_spark_burst(blade_tip, maxi(2, int(round(10.0 * count_mul))), 5.0, 13.5, fwd, 0.85, SPARK_NEEDLE, _spark_color, 4.4)
		FIELD_VORTEX:
			var ang := _randf_range(0.0, TAU)
			var p := floor_p + Vector3(cos(ang) * _randf_range(1.2, 3.4), _randf_range(0.15, 0.9), sin(ang) * _randf_range(1.2, 3.4))
			_spawn_spark_burst(p, maxi(2, int(round(8.0 * count_mul))), 2.5, 6.5, Vector3(-sin(ang), 0.7, cos(ang)).normalized(), 0.9, SPARK_EMBER, _spark_color, 3.6)
		FIELD_CEREMONIAL:
			var ang := _randf_range(0.0, TAU)
			var p := floor_p + Vector3(cos(ang) * _randf_range(0.2, 2.0), 0.15, sin(ang) * _randf_range(0.2, 2.0))
			_spawn_spark_burst(p, maxi(2, int(round(7.0 * count_mul))), 1.8, 5.2, Vector3.UP, 0.9, SPARK_EMBER, _spark_color, 3.6)
		FIELD_CRATER, FIELD_SHOCKWAVE, FIELD_FROST:
			_spawn_spark_burst(floor_p + Vector3(0.0, 0.2, 0.0), maxi(2, int(round(6.0 * count_mul))), 2.5, 7.5, Vector3.UP, 1.4, SPARK_EMBER, _spark_color, 3.4)
		_:
			pass


func _blast_ambient_pebbles(center: Vector3, radius: float, radial_imp: float, up_imp: float) -> void:
	for i in AMBIENT_PEBBLE_COUNT:
		if _d_active[i] == 0:
			continue
		var delta := _d_pos[i] - center
		delta.y = 0.0
		var dist := delta.length()
		if dist < radius:
			var dir := delta / dist if dist > 0.05 else Vector3(_randf_range(-1.0, 1.0), 0.0, _randf_range(-1.0, 1.0)).normalized()
			var falloff := pow(1.0 - dist / radius, 1.15)
			var inv_m := 1.0 / maxf(_d_mass[i], 0.4)
			_d_sleeping[i] = 0
			_d_sleep_t[i] = 0.0
			_d_vel[i] += (dir * radial_imp + Vector3(0.0, up_imp, 0.0)) * falloff * clampf(inv_m, 0.55, 1.5)
			_d_omega[i] += Vector3(_randf_range(-11.0, 11.0), _randf_range(-9.0, 9.0), _randf_range(-11.0, 11.0)) * (0.4 + 0.6 * falloff)
			_d_glow[i] = maxf(_d_glow[i], 1.1 * falloff)


func _spawn_debris(
	pos: Vector3,
	vel: Vector3,
	rad: float,
	style: int,
	col: Color,
	glow: float,
	life: float,
	rest: float,
	fric: float,
	gen: int = 0
) -> void:
	# Slots [0 .. AMBIENT_PEBBLE_COUNT-1] reserved for persistent ambient pebbles;
	# slots [AMBIENT_PEBBLE_COUNT .. MAX_DEBRIS-1] ring-buffer for dynamic burst shards!
	var pool_len := MAX_DEBRIS - AMBIENT_PEBBLE_COUNT
	var slot := -1
	for k in pool_len:
		var cand := AMBIENT_PEBBLE_COUNT + ((_d_cursor - AMBIENT_PEBBLE_COUNT + k) % pool_len)
		if _d_active[cand] == 0:
			slot = cand
			break
	if slot < 0:
		slot = _d_cursor
	_d_cursor = AMBIENT_PEBBLE_COUNT + ((slot - AMBIENT_PEBBLE_COUNT + 1) % pool_len)

	var sx := rad * _randf_range(0.85, 1.75)
	var sy := rad * _randf_range(0.65, 1.45)
	var sz := rad * _randf_range(0.85, 1.65)
	if style == STYLE_ICE_CRYSTAL:
		sy *= 1.38
		sx *= 0.82
		sz *= 0.82

	var q := _quat_from_euler_xyz(_randf_range(0.0, TAU), _randf_range(0.0, TAU), _randf_range(0.0, TAU))

	_d_active[slot] = 1
	_d_ambient[slot] = 0
	_d_sleeping[slot] = 0
	_debris_buf_dirty = true
	_d_gen[slot] = gen
	_d_style[slot] = style
	var y_rest := _floor_y + clampf(sy * 0.88, rad * 0.68, rad * 0.95)
	var p_init := Vector3(pos.x, maxf(pos.y, y_rest), pos.z)
	_d_pos[slot] = p_init
	_d_prev_pos[slot] = p_init
	_d_vel[slot] = vel
	var spin_amp := 22.0 if gen > 0 else 14.0
	_d_omega[slot] = Vector3(_randf_range(-spin_amp, spin_amp), _randf_range(-spin_amp * 0.85, spin_amp * 0.85), _randf_range(-spin_amp, spin_amp))
	_d_quat_x[slot] = q.x; _d_quat_y[slot] = q.y; _d_quat_z[slot] = q.z; _d_quat_w[slot] = q.w
	_d_scale[slot] = Vector3(sx, sy, sz)
	_d_mass[slot] = clampf(rad * 14.0, 0.35, 3.8)
	_d_rest[slot] = rest
	_d_fric[slot] = fric
	_d_rad[slot] = rad
	_d_sleep_t[slot] = 0.0
	_d_age[slot] = 0.0
	_d_life[slot] = maxf(0.4, life)
	_d_glow[slot] = glow
	_d_seed[slot] = _randf()
	_d_cr[slot] = col.r; _d_cg[slot] = col.g; _d_cb[slot] = col.b


func _spawn_spark_burst(
	origin: Vector3,
	count: int,
	speed_min: float,
	speed_max: float,
	axis: Vector3,
	spread: float,
	kind: int,
	col: Color,
	hdr: float
) -> void:
	var dir_base := axis.normalized() if axis.length_squared() > 1e-4 else Vector3.UP
	for _i in count:
		var jitter := Vector3(_randf_range(-1.0, 1.0), _randf_range(-0.6, 1.0), _randf_range(-1.0, 1.0))
		var d := (dir_base + jitter * spread)
		if d.length_squared() < 1e-4:
			d = Vector3.UP
		else:
			d = d.normalized()
		var spd := _randf_range(speed_min, speed_max)
		var sz := _randf_range(0.032, 0.072) if kind == SPARK_NEEDLE else (
			_randf_range(0.055, 0.115) if kind == SPARK_EMBER else _randf_range(0.18, 0.42)
		)
		var life := _randf_range(0.38, 1.05) if kind == SPARK_NEEDLE else (
			_randf_range(0.55, 1.45) if kind == SPARK_EMBER else _randf_range(0.45, 0.95)
		)
		var drag := 0.85 if kind == SPARK_NEEDLE else (1.35 if kind == SPARK_EMBER else 3.2)
		var grav := SPARK_GRAVITY if kind == SPARK_NEEDLE else (5.5 if kind == SPARK_EMBER else -1.1)
		_spawn_one_spark(origin, d * spd, sz, life, drag, grav, kind, col, hdr)


func _spawn_one_spark(
	pos: Vector3,
	vel: Vector3,
	size: float,
	life: float,
	drag: float,
	grav: float,
	kind: int,
	col: Color,
	hdr: float
) -> void:
	var slot := -1
	for k in MAX_SPARKS:
		var cand := (_s_cursor + k) % MAX_SPARKS
		if _s_active[cand] == 0:
			slot = cand
			break
	if slot < 0:
		slot = _s_cursor
	_s_cursor = (slot + 1) % MAX_SPARKS

	var was_inactive := _s_active[slot] == 0
	_s_active[slot] = 1
	if was_inactive and _active_s_n < MAX_SPARKS:
		_active_s_list[_active_s_n] = slot
		_active_s_n += 1
	_s_kind[slot] = kind
	var sp_init := Vector3(pos.x, maxf(pos.y, _floor_y + 0.025), pos.z)
	_s_pos[slot] = sp_init
	_s_prev_pos[slot] = sp_init
	_s_vel[slot] = vel
	_s_size[slot] = size
	_s_age[slot] = 0.0
	_s_life[slot] = maxf(0.15, life)
	_s_drag[slot] = drag
	_s_grav[slot] = grav
	_s_hdr[slot] = hdr
	_s_cr[slot] = col.r; _s_cg[slot] = col.g; _s_cb[slot] = col.b


func _spawn_floor_bounce_sparks(impact_pt: Vector3, vn: float, style: int) -> void:
	# Secondary floor-skimming micro-sparks & basalt dust puffs on heavy chunk impacts!
	var n := 3 if vn > 4.5 else 2
	var col := _spark_color if style != STYLE_ICE_CRYSTAL else Color(0.82, 0.96, 1.0, 1.0)
	for i in n:
		var ang := _randf_range(0.0, TAU)
		var hspd := _randf_range(1.8, 5.2) * clampf(vn * 0.22, 0.6, 1.8)
		var vy := _randf_range(1.4, 3.8)
		var kind := SPARK_DUST if (i == n - 1 and vn > 3.2) else SPARK_NEEDLE
		var sz := _randf_range(0.14, 0.28) if kind == SPARK_DUST else _randf_range(0.028, 0.056)
		var life := _randf_range(0.32, 0.62)
		var c := _dust_color if kind == SPARK_DUST else col
		var hdr := 1.15 if kind == SPARK_DUST else 3.6
		_spawn_one_spark(
			Vector3(impact_pt.x, _floor_y + 0.035, impact_pt.z),
			Vector3(cos(ang) * hspd, vy, sin(ang) * hspd),
			sz, life, 2.4 if kind == SPARK_DUST else 0.95,
			-0.8 if kind == SPARK_DUST else SPARK_GRAVITY,
			kind, c, hdr
		)


# ==============================================================================
# 3D Dynamic Force Field Evaluation
# ==============================================================================

func _prepare_force_field(t_fx: float, _c_pos: Vector3, c_yaw: float) -> void:
	_ff_st_145 = _sim_time * 1.45
	_ff_st_295 = _sim_time * 2.95
	_ff_st_210 = _sim_time * 2.10
	_ff_st_125 = _sim_time * 1.25
	_ff_st_340 = _sim_time * 3.40
	_ff_fwd_x = cos(c_yaw)
	_ff_fwd_z = -sin(c_yaw)
	_ff_amb_wx = 1.35 + 0.72 * sin(_ff_st_145 + _fx_origin.z * 0.35) + 0.38 * cos(_ff_st_295 + _fx_origin.x * 0.28)
	_ff_amb_wy = 0.22 * sin(_ff_st_210 + _fx_origin.x * 0.55)
	_ff_amb_wz = 0.85 + 0.55 * cos(_ff_st_125 - _fx_origin.x * 0.30) + 0.32 * sin(_ff_st_340 + 0.65)

	_ff_wave_on = false
	if _wave_active and t_fx >= _wave_t0:
		var dt_w := t_fx - _wave_t0
		if dt_w < 2.2:
			_ff_wave_on = true
			_ff_r_wave = _wave_speed * dt_w
			_ff_inv_thick = 1.0 / maxf(_wave_thickness, 0.5)
			_ff_wave_amp = _wave_strength * exp(-dt_w * 1.15)
			_ff_wave_uplift = 0.42 if _field_kind_id == FF_CRATER else 0.26

	_ff_env = 0.0
	var t_on := maxf(0.0, _fx_hit_time - 0.12)
	if t_fx >= t_on and t_fx <= _fx_duration * 0.92:
		var u := clampf((t_fx - t_on) / maxf(_fx_duration * 0.75, 0.25), 0.0, 1.0)
		_ff_env = sin(u * PI)


func _update_knight_aabbs() -> void:
	if _ck_active:
		var m := _ck_rad + 0.15
		var min_x := minf(_ck_pos.x - m, minf(_ck_b0_sub.x, _ck_b1_sub.x) - 0.15)
		var max_x := maxf(_ck_pos.x + m, maxf(_ck_b0_sub.x, _ck_b1_sub.x) + 0.15)
		var min_y := minf(_ck_pos.y - 0.15, minf(_ck_b0_sub.y, _ck_b1_sub.y) - 0.15)
		var max_y := maxf(maxf(_ck_pos.y + _ck_h + 0.15, _ck_helm_pos.y + _ck_helm_rad + 0.15), maxf(_ck_b0_sub.y, _ck_b1_sub.y) + 0.15)
		var min_z := minf(_ck_pos.z - m, minf(_ck_b0_sub.z, _ck_b1_sub.z) - 0.15)
		var max_z := maxf(_ck_pos.z + m, maxf(_ck_b0_sub.z, _ck_b1_sub.z) + 0.15)
		if _ck_shield_active:
			_ck_shield_bound = _ck_shield_half.length() + 0.15
			min_x = minf(min_x, _ck_shield_pos.x - _ck_shield_bound)
			max_x = maxf(max_x, _ck_shield_pos.x + _ck_shield_bound)
			min_y = minf(min_y, _ck_shield_pos.y - _ck_shield_bound)
			max_y = maxf(max_y, _ck_shield_pos.y + _ck_shield_bound)
			min_z = minf(min_z, _ck_shield_pos.z - _ck_shield_bound)
			max_z = maxf(max_z, _ck_shield_pos.z + _ck_shield_bound)
		_ck_min_x = min_x; _ck_max_x = max_x
		_ck_min_y = min_y; _ck_max_y = max_y
		_ck_min_z = min_z; _ck_max_z = max_z

	if _ek_active:
		var m := _ek_rad + 0.15
		var min_x := minf(_ek_pos.x - m, minf(_ek_b0_sub.x, _ek_b1_sub.x) - 0.15)
		var max_x := maxf(_ek_pos.x + m, maxf(_ek_b0_sub.x, _ek_b1_sub.x) + 0.15)
		var min_y := minf(_ek_pos.y - 0.15, minf(_ek_b0_sub.y, _ek_b1_sub.y) - 0.15)
		var max_y := maxf(maxf(_ek_pos.y + _ek_h + 0.15, _ek_helm_pos.y + _ek_helm_rad + 0.15), maxf(_ek_b0_sub.y, _ek_b1_sub.y) + 0.15)
		var min_z := minf(_ek_pos.z - m, minf(_ek_b0_sub.z, _ek_b1_sub.z) - 0.15)
		var max_z := maxf(_ek_pos.z + m, maxf(_ek_b0_sub.z, _ek_b1_sub.z) + 0.15)
		if _ek_shield_active:
			_ek_shield_bound = _ek_shield_half.length() + 0.15
			min_x = minf(min_x, _ek_shield_pos.x - _ek_shield_bound)
			max_x = maxf(max_x, _ek_shield_pos.x + _ek_shield_bound)
			min_y = minf(min_y, _ek_shield_pos.y - _ek_shield_bound)
			max_y = maxf(max_y, _ek_shield_pos.y + _ek_shield_bound)
			min_z = minf(min_z, _ek_shield_pos.z - _ek_shield_bound)
			max_z = maxf(max_z, _ek_shield_pos.z + _ek_shield_bound)
		_ek_min_x = min_x; _ek_max_x = max_x
		_ek_min_y = min_y; _ek_max_y = max_y
		_ek_min_z = min_z; _ek_max_z = max_z


func _sample_force_field_particle_tmp(px: float, py: float, pz: float, cx: float, cz: float) -> void:
	# Zero-Vector3-allocation force field sampler writing directly into _tmp_ffx/_tmp_ffy/_tmp_ffz
	var wx := _ff_amb_wx
	var wy := _ff_amb_wy
	var wz := _ff_amb_wz

	if _ff_wave_on:
		var rx := px - _wave_origin.x
		var ry := py - _wave_origin.y
		var rz := pz - _wave_origin.z
		var dist := sqrt(rx * rx + ry * ry + rz * rz)
		var shell_err := (dist - _ff_r_wave) * _ff_inv_thick
		if absf(shell_err) < 2.6:
			var wmag := _ff_wave_amp * exp(-shell_err * shell_err)
			if dist > 0.05:
				var inv_d := wmag / dist
				wx += rx * inv_d
				wy += ry * inv_d + _ff_wave_uplift * wmag
				wz += rz * inv_d
			else:
				wy += (1.0 + _ff_wave_uplift) * wmag

	var env := _ff_env
	if env <= 0.01:
		_tmp_ffx = wx; _tmp_ffy = wy; _tmp_ffz = wz
		return

	match _field_kind_id:
		FF_VORTEX:
			var rx := px - _fx_origin.x
			var ry := py - (_floor_y + 1.35)
			var rz := pz - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 > 0.0064 and r2 < 132.25:
				var r := sqrt(r2)
				var inv_r := 1.0 / r
				var rdx := rx * inv_r
				var rdz := rz * inv_r
				var fall := clampf(1.0 - r * (1.0 / 11.5), 0.0, 1.0)
				var fe := fall * env
				wx += (-rdx * 16.5 - rdz * 20.5) * fe
				wy += (11.5 * fall * fall - ry * 2.2) * env
				wz += (-rdz * 16.5 + rdx * 20.5) * fe
		FF_DIRECTIONAL:
			var rx := px - cx
			var ry := py - (_ck_pos.y + 1.1)
			var rz := pz - cz
			var proj := rx * _ff_fwd_x + rz * _ff_fwd_z
			if proj > -0.6 and proj < 9.5:
				var opx := rx - _ff_fwd_x * proj
				var opz := rz - _ff_fwd_z * proj
				var perp2 := opx * opx + ry * ry + opz * opz
				var cone_r := 1.45 + maxf(0.0, proj) * 0.38
				if perp2 < cone_r * cone_r:
					var fall := (1.0 - sqrt(perp2) / cone_r) * (1.0 - maxf(0.0, proj) * (1.0 / 9.5)) * env
					wx += _ff_fwd_x * (18.0 * fall)
					wy += 2.4 * fall
					wz += _ff_fwd_z * (18.0 * fall)
		FF_CRATER:
			var rx := px - _fx_origin.x
			var rz := pz - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 42.25:
				var r := sqrt(r2)
				var fall := 1.0 - r * (1.0 / 6.5)
				var fe := fall * env
				if r2 > 1e-4:
					var s := 7.5 * fe / r
					wx += rx * s
					wz += rz * s
				wy += 9.5 * fall * fe
		FF_SKY:
			var rx := px - _fx_origin.x
			var rz := pz - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 56.25:
				var r := sqrt(r2)
				var fall := 1.0 - r * (1.0 / 7.5)
				var fe := fall * env
				if py < _floor_y + 1.4:
					if r2 > 1e-4:
						var s := 14.5 * fe / r
						wx += rx * s
						wz += rz * s
					wy += 2.8 * fe
				else:
					if r2 > 1e-4:
						var s := 6.0 * fe / r
						wx += rx * s
						wz += rz * s
					wy -= 6.5 * fall * fe
		FF_FROST:
			var rx := px - _fx_origin.x
			var rz := pz - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 64.0 and r2 > 0.0025:
				var r := sqrt(r2)
				var fe := (1.0 - r * 0.125) * env
				var s := 10.5 * fe / r
				wx += rx * s
				wy += 1.4 * fe
				wz += rz * s
		FF_CEREMONIAL:
			var rx := px - _fx_origin.x
			var rz := pz - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 36.0:
				var r := sqrt(r2)
				var fe := (1.0 - r * (1.0 / 6.0)) * env
				if r2 > 1e-4:
					var s := 5.2 * fe / r
					wx -= rz * s
					wz += rx * s
				wy += 9.5 * fe
		FF_CLASH:
			var rx := px - _wave_origin.x
			var ry := py - _wave_origin.y
			var rz := pz - _wave_origin.z
			var r2 := rx * rx + ry * ry + rz * rz
			if r2 < 30.25 and r2 > 0.0025:
				var r := sqrt(r2)
				var s := 9.5 * (1.0 - r * (1.0 / 5.5)) * env / r
				wx += rx * s
				wy += ry * s
				wz += rz * s
		_:
			pass
	_tmp_ffx = wx; _tmp_ffy = wy; _tmp_ffz = wz


func _sample_force_field_particle(pos: Vector3, c_pos: Vector3) -> Vector3:
	# Hoisted ambient breeze (eliminates 5 trig calls per particle x 360 particles/substep)
	var wx := _ff_amb_wx
	var wy := _ff_amb_wy
	var wz := _ff_amb_wz

	# 1. Expanding Spherical Blast Wavefront (r_wave(t) = c_wave * (t - t_hit))
	if _ff_wave_on:
		var rx := pos.x - _wave_origin.x
		var ry := pos.y - _wave_origin.y
		var rz := pos.z - _wave_origin.z
		var dist := sqrt(rx * rx + ry * ry + rz * rz)
		var shell_err := (dist - _ff_r_wave) * _ff_inv_thick
		if absf(shell_err) < 2.6:
			var wmag := _ff_wave_amp * exp(-shell_err * shell_err)
			if dist > 0.05:
				var inv_d := wmag / dist
				wx += rx * inv_d
				wy += ry * inv_d + _ff_wave_uplift * wmag
				wz += rz * inv_d
			else:
				wy += (1.0 + _ff_wave_uplift) * wmag

	# 2. Archetype-specific sustained 3D force field (hoisted env, integer enum dispatch)
	var env := _ff_env
	if env <= 0.01:
		return Vector3(wx, wy, wz)

	match _field_kind_id:
		FF_VORTEX:
			var rx := pos.x - _fx_origin.x
			var ry := pos.y - (_floor_y + 1.35)
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 > 0.0064 and r2 < 132.25:
				var r := sqrt(r2)
				var inv_r := 1.0 / r
				var rdx := rx * inv_r
				var rdz := rz * inv_r
				var fall := clampf(1.0 - r * (1.0 / 11.5), 0.0, 1.0)
				var fe := fall * env
				wx += (-rdx * 16.5 - rdz * 20.5) * fe
				wy += (11.5 * fall * fall - ry * 2.2) * env
				wz += (-rdz * 16.5 + rdx * 20.5) * fe

		FF_DIRECTIONAL:
			var rx := pos.x - c_pos.x
			var ry := pos.y - (c_pos.y + 1.1)
			var rz := pos.z - c_pos.z
			var proj := rx * _ff_fwd_x + rz * _ff_fwd_z
			if proj > -0.6 and proj < 9.5:
				var px := rx - _ff_fwd_x * proj
				var pz := rz - _ff_fwd_z * proj
				var perp2 := px * px + ry * ry + pz * pz
				var cone_r := 1.45 + maxf(0.0, proj) * 0.38
				if perp2 < cone_r * cone_r:
					var fall := (1.0 - sqrt(perp2) / cone_r) * (1.0 - maxf(0.0, proj) * (1.0 / 9.5)) * env
					wx += _ff_fwd_x * (18.0 * fall)
					wy += 2.4 * fall
					wz += _ff_fwd_z * (18.0 * fall)

		FF_CRATER:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 42.25:
				var r := sqrt(r2)
				var fall := 1.0 - r * (1.0 / 6.5)
				var fe := fall * env
				if r2 > 1e-4:
					var s := 7.5 * fe / r
					wx += rx * s
					wz += rz * s
				wy += 9.5 * fall * fe

		FF_SKY:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 56.25:
				var r := sqrt(r2)
				var fall := 1.0 - r * (1.0 / 7.5)
				var fe := fall * env
				if pos.y < _floor_y + 1.4:
					if r2 > 1e-4:
						var s := 14.5 * fe / r
						wx += rx * s
						wz += rz * s
					wy += 2.8 * fe
				else:
					if r2 > 1e-4:
						var s := 6.0 * fe / r
						wx += rx * s
						wz += rz * s
					wy -= 6.5 * fall * fe

		FF_FROST:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 64.0 and r2 > 0.0025:
				var r := sqrt(r2)
				var fe := (1.0 - r * 0.125) * env
				var s := 10.5 * fe / r
				wx += rx * s
				wy += 1.4 * fe
				wz += rz * s

		FF_CEREMONIAL:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 36.0:
				var r := sqrt(r2)
				var fe := (1.0 - r * (1.0 / 6.0)) * env
				if r2 > 1e-4:
					var s := 5.2 * fe / r
					wx -= rz * s
					wz += rx * s
				wy += 9.5 * fe

		FF_CLASH:
			var rx := pos.x - _wave_origin.x
			var ry := pos.y - _wave_origin.y
			var rz := pos.z - _wave_origin.z
			var r2 := rx * rx + ry * ry + rz * rz
			if r2 < 30.25 and r2 > 0.0025:
				var r := sqrt(r2)
				var s := 9.5 * (1.0 - r * (1.0 / 5.5)) * env / r
				wx += rx * s
				wy += ry * s
				wz += rz * s

		_:
			pass

	return Vector3(wx, wy, wz)


func _sample_force_field(pos: Vector3, _t_fx: float, c_pos: Vector3, _e_pos: Vector3, _c_yaw: float) -> Vector3:
	# Baseline twilight sanctuary breeze (hoisted time phases)
	var wx := 1.35 + 0.72 * sin(_ff_st_145 + pos.z * 0.35) + 0.38 * cos(_ff_st_295 + pos.x * 0.28)
	var wy := 0.22 * sin(_ff_st_210 + pos.x * 0.55)
	var wz := 0.85 + 0.55 * cos(_ff_st_125 - pos.x * 0.30) + 0.32 * sin(_ff_st_340 + pos.y * 0.65)

	# 1. Expanding Spherical Blast Wavefront (r_wave(t) = c_wave * (t - t_hit))
	if _ff_wave_on:
		var rx := pos.x - _wave_origin.x
		var ry := pos.y - _wave_origin.y
		var rz := pos.z - _wave_origin.z
		var dist := sqrt(rx * rx + ry * ry + rz * rz)
		var shell_err := (dist - _ff_r_wave) * _ff_inv_thick
		if absf(shell_err) < 2.6:
			var wmag := _ff_wave_amp * exp(-shell_err * shell_err)
			if dist > 0.05:
				var inv_d := wmag / dist
				wx += rx * inv_d
				wy += ry * inv_d + _ff_wave_uplift * wmag
				wz += rz * inv_d
			else:
				wy += (1.0 + _ff_wave_uplift) * wmag

	# 2. Archetype-specific sustained 3D force field (hoisted env, integer enum dispatch)
	var env := _ff_env
	if env <= 0.01:
		return Vector3(wx, wy, wz)

	match _field_kind_id:
		FF_VORTEX:
			var rx := pos.x - _fx_origin.x
			var ry := pos.y - (_floor_y + 1.35)
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 > 0.0064 and r2 < 132.25:
				var r := sqrt(r2)
				var inv_r := 1.0 / r
				var rdx := rx * inv_r
				var rdz := rz * inv_r
				var fall := clampf(1.0 - r * (1.0 / 11.5), 0.0, 1.0)
				var fe := fall * env
				wx += (-rdx * 16.5 - rdz * 20.5) * fe
				wy += (11.5 * fall * fall - ry * 2.2) * env
				wz += (-rdz * 16.5 + rdx * 20.5) * fe

		FF_DIRECTIONAL:
			var rx := pos.x - c_pos.x
			var ry := pos.y - (c_pos.y + 1.1)
			var rz := pos.z - c_pos.z
			var proj := rx * _ff_fwd_x + rz * _ff_fwd_z
			if proj > -0.6 and proj < 9.5:
				var px := rx - _ff_fwd_x * proj
				var pz := rz - _ff_fwd_z * proj
				var perp2 := px * px + ry * ry + pz * pz
				var cone_r := 1.45 + maxf(0.0, proj) * 0.38
				if perp2 < cone_r * cone_r:
					var fall := (1.0 - sqrt(perp2) / cone_r) * (1.0 - maxf(0.0, proj) * (1.0 / 9.5)) * env
					wx += _ff_fwd_x * (18.0 * fall)
					wy += 2.4 * fall
					wz += _ff_fwd_z * (18.0 * fall)

		FF_CRATER:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 42.25:
				var r := sqrt(r2)
				var fall := 1.0 - r * (1.0 / 6.5)
				var fe := fall * env
				if r2 > 1e-4:
					var s := 7.5 * fe / r
					wx += rx * s
					wz += rz * s
				wy += 9.5 * fall * fe

		FF_SKY:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 56.25:
				var r := sqrt(r2)
				var fall := 1.0 - r * (1.0 / 7.5)
				var fe := fall * env
				if pos.y < _floor_y + 1.4:
					if r2 > 1e-4:
						var s := 14.5 * fe / r
						wx += rx * s
						wz += rz * s
					wy += 2.8 * fe
				else:
					if r2 > 1e-4:
						var s := 6.0 * fe / r
						wx += rx * s
						wz += rz * s
					wy -= 6.5 * fall * fe

		FF_FROST:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 64.0 and r2 > 0.0025:
				var r := sqrt(r2)
				var fe := (1.0 - r * 0.125) * env
				var s := 10.5 * fe / r
				wx += rx * s
				wy += 1.4 * fe
				wz += rz * s

		FF_CEREMONIAL:
			var rx := pos.x - _fx_origin.x
			var rz := pos.z - _fx_origin.z
			var r2 := rx * rx + rz * rz
			if r2 < 36.0:
				var r := sqrt(r2)
				var fe := (1.0 - r * (1.0 / 6.0)) * env
				if r2 > 1e-4:
					var s := 5.2 * fe / r
					wx -= rz * s
					wz += rx * s
				wy += 9.5 * fe

		FF_CLASH:
			var rx := pos.x - _wave_origin.x
			var ry := pos.y - _wave_origin.y
			var rz := pos.z - _wave_origin.z
			var r2 := rx * rx + ry * ry + rz * rz
			if r2 < 30.25 and r2 > 0.0025:
				var r := sqrt(r2)
				var s := 9.5 * (1.0 - r * (1.0 / 5.5)) * env / r
				wx += rx * s
				wy += ry * s
				wz += rz * s

		_:
			pass

	return Vector3(wx, wy, wz)


# ==============================================================================
# Zero-Allocation Analytical Geometry & Swept-Segment CCD Primitives
# ==============================================================================

static func _grid_hash(cx: int, cy: int, cz: int) -> int:
	return ((cx * 73856093) ^ (cy * 19349663) ^ (cz * 83492791)) & GRID_TABLE_MASK


func _closest_seg_seg(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> float:
	var d1 := a1 - a0
	var d2 := b1 - b0
	var r := a0 - b0
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(r)
	var s := 0.0
	var t := 0.0
	if a <= 1e-8 and e <= 1e-8:
		s = 0.0
		t = 0.0
	elif a <= 1e-8:
		s = 0.0
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(r)
		if e <= 1e-8:
			t = 0.0
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			if denom > 1e-8:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			else:
				s = 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	var pa := a0 + d1 * s
	var pb := b0 + d2 * t
	_tmp_seg_s = s
	_tmp_seg_u = t
	_tmp_seg_pa = pa
	_tmp_seg_pb = pb
	_tmp_seg_d2 = pa.distance_squared_to(pb)
	return _tmp_seg_d2


func _sweep_seg_vs_obb(
	p0: Vector3,
	p1: Vector3,
	r: float,
	box_c: Vector3,
	ax_x: Vector3,
	ax_y: Vector3,
	ax_z: Vector3,
	half: Vector3
) -> bool:
	var ex := half.x + r
	var ey := half.y + r
	var ez := half.z + r
	var rel0 := p0 - box_c
	var d := p1 - p0
	var ox := rel0.dot(ax_x)
	var oy := rel0.dot(ax_y)
	var oz := rel0.dot(ax_z)
	var dx := d.dot(ax_x)
	var dy := d.dot(ax_y)
	var dz := d.dot(ax_z)

	# Already overlapping expanded OBB at t = 0: resolve along minimum penetration axis
	if absf(ox) <= ex and absf(oy) <= ey and absf(oz) <= ez:
		var pen_x := ex - absf(ox)
		var pen_y := ey - absf(oy)
		var pen_z := ez - absf(oz)
		_tmp_hit_t = 0.0
		if pen_z <= pen_x and pen_z <= pen_y:
			var sz := (1.0 if oz >= 0.0 else -1.0) if absf(oz) > 1e-5 else (-1.0 if dz > 0.0 else 1.0)
			_tmp_hit_n = ax_z * sz
			_tmp_hit_p = box_c + ax_x * ox + ax_y * oy + ax_z * (sz * (ez + 0.004))
		elif pen_x <= pen_y:
			var sx := (1.0 if ox >= 0.0 else -1.0) if absf(ox) > 1e-5 else (-1.0 if dx > 0.0 else 1.0)
			_tmp_hit_n = ax_x * sx
			_tmp_hit_p = box_c + ax_x * (sx * (ex + 0.004)) + ax_y * oy + ax_z * oz
		else:
			var sy := (1.0 if oy >= 0.0 else -1.0) if absf(oy) > 1e-5 else (-1.0 if dy > 0.0 else 1.0)
			_tmp_hit_n = ax_y * sy
			_tmp_hit_p = box_c + ax_x * ox + ax_y * (sy * (ey + 0.004)) + ax_z * oz
		return true

	# Kay-Kajiya slab intersection on t in [0, 1]
	var t_min := 0.0
	var t_max := 1.0
	var hit_axis := -1
	var hit_sign := 1.0

	if absf(dx) < 1e-7:
		if ox < -ex or ox > ex:
			return false
	else:
		var inv := 1.0 / dx
		var t1 := (-ex - ox) * inv
		var t2 := (ex - ox) * inv
		var sgn := -1.0
		if t1 > t2:
			var tmp := t1; t1 = t2; t2 = tmp
			sgn = 1.0
		if t1 > t_min:
			t_min = t1; hit_axis = 0; hit_sign = sgn
		if t2 < t_max:
			t_max = t2
		if t_min > t_max:
			return false

	if absf(dy) < 1e-7:
		if oy < -ey or oy > ey:
			return false
	else:
		var inv := 1.0 / dy
		var t1 := (-ey - oy) * inv
		var t2 := (ey - oy) * inv
		var sgn := -1.0
		if t1 > t2:
			var tmp := t1; t1 = t2; t2 = tmp
			sgn = 1.0
		if t1 > t_min:
			t_min = t1; hit_axis = 1; hit_sign = sgn
		if t2 < t_max:
			t_max = t2
		if t_min > t_max:
			return false

	if absf(dz) < 1e-7:
		if oz < -ez or oz > ez:
			return false
	else:
		var inv := 1.0 / dz
		var t1 := (-ez - oz) * inv
		var t2 := (ez - oz) * inv
		var sgn := -1.0
		if t1 > t2:
			var tmp := t1; t1 = t2; t2 = tmp
			sgn = 1.0
		if t1 > t_min:
			t_min = t1; hit_axis = 2; hit_sign = sgn
		if t2 < t_max:
			t_max = t2
		if t_min > t_max:
			return false

	if hit_axis < 0 or t_min < 0.0 or t_min > 1.0:
		return false

	var wn := ax_x * hit_sign if hit_axis == 0 else (ax_y * hit_sign if hit_axis == 1 else ax_z * hit_sign)
	_tmp_hit_t = t_min
	_tmp_hit_n = wn
	_tmp_hit_p = p0 + d * t_min + wn * 0.004
	return true


func _sweep_seg_vs_yaw_box(p0: Vector3, p1: Vector3, r: float, bi: int) -> bool:
	var bp: Vector3 = _box_pos[bi]
	var cy: float = _box_cos[bi]
	var sy: float = _box_sin[bi]
	var ax_x := Vector3(cy, 0.0, -sy)
	var ax_z := Vector3(sy, 0.0, cy)
	return _sweep_seg_vs_obb(p0, p1, r, bp, ax_x, Vector3.UP, ax_z, _box_half[bi])


func _sweep_seg_vs_cylinder(
	p0: Vector3,
	p1: Vector3,
	r: float,
	cx: float,
	cz: float,
	y_min: float,
	y_max: float,
	cyl_r: float
) -> bool:
	if maxf(p0.y, p1.y) < y_min - r or minf(p0.y, p1.y) > y_max + r:
		return false
	var r_eff := cyl_r + r
	var r2 := r_eff * r_eff
	var ox := p0.x - cx
	var oz := p0.z - cz
	var dx := p1.x - p0.x
	var dz := p1.z - p0.z

	var c := ox * ox + oz * oz - r2
	if c < 0.0:
		if p0.y >= y_min - r and p0.y <= y_max + r:
			_tmp_hit_t = 0.0
			if p0.y > y_max - 0.12 and p1.y <= p0.y:
				_tmp_hit_n = Vector3.UP
				_tmp_hit_p = Vector3(p0.x, y_max + r + 0.004, p0.z)
			else:
				var d0 := sqrt(ox * ox + oz * oz)
				var nx := ox / d0 if d0 > 1e-5 else 1.0
				var nz := oz / d0 if d0 > 1e-5 else 0.0
				_tmp_hit_n = Vector3(nx, 0.0, nz)
				_tmp_hit_p = Vector3(cx + nx * (r_eff + 0.004), p0.y, cz + nz * (r_eff + 0.004))
			return true
		elif p0.y > y_max + r and p1.y <= y_max + r:
			var t_top := clampf((y_max + r - p0.y) / minf(p1.y - p0.y, -1e-6), 0.0, 1.0)
			var tx := ox + dx * t_top
			var tz := oz + dz * t_top
			if tx * tx + tz * tz <= r2:
				_tmp_hit_t = t_top
				_tmp_hit_n = Vector3.UP
				_tmp_hit_p = Vector3(cx + tx, y_max + r + 0.004, cz + tz)
				return true

	var a := dx * dx + dz * dz
	if a > 1e-8:
		var b := ox * dx + oz * dz
		var disc := b * b - a * c
		if disc >= 0.0:
			var t_hit := (-b - sqrt(disc)) / a
			if t_hit >= 0.0 and t_hit <= 1.0:
				var hy := p0.y + (p1.y - p0.y) * t_hit
				if hy >= y_min - r and hy <= y_max + r:
					var hx := ox + dx * t_hit
					var hz := oz + dz * t_hit
					var hl := sqrt(hx * hx + hz * hz)
					var nx := hx / hl if hl > 1e-5 else 1.0
					var nz := hz / hl if hl > 1e-5 else 0.0
					_tmp_hit_t = t_hit
					_tmp_hit_n = Vector3(nx, 0.0, nz)
					_tmp_hit_p = Vector3(cx + nx * (r_eff + 0.004), hy, cz + nz * (r_eff + 0.004))
					return true

	if p0.y > y_max + r and p1.y <= y_max + r:
		var t_top := clampf((y_max + r - p0.y) / minf(p1.y - p0.y, -1e-6), 0.0, 1.0)
		var tx := ox + dx * t_top
		var tz := oz + dz * t_top
		if tx * tx + tz * tz <= r2:
			_tmp_hit_t = t_top
			_tmp_hit_n = Vector3.UP
			_tmp_hit_p = Vector3(cx + tx, y_max + r + 0.004, cz + tz)
			return true

	return false


func _sweep_seg_vs_capsule(p0: Vector3, p1: Vector3, r: float, a: Vector3, b: Vector3, cap_r: float) -> bool:
	var r_eff := cap_r + r
	var d2 := _closest_seg_seg(p0, p1, a, b)
	if d2 >= r_eff * r_eff:
		return false
	var d := sqrt(d2)
	var n: Vector3
	if d > 1e-4:
		n = (_tmp_seg_pa - _tmp_seg_pb) / d
	else:
		var motion := p1 - p0
		var axis := b - a
		var perp := motion - axis * (motion.dot(axis) / maxf(axis.length_squared(), 1e-6))
		if perp.length_squared() > 1e-6:
			n = -perp.normalized()
		else:
			n = Vector3.UP
	_tmp_hit_t = _tmp_seg_s
	_tmp_hit_u = _tmp_seg_u
	_tmp_hit_n = n
	_tmp_hit_p = _tmp_seg_pb + n * (r_eff + 0.004)
	return true


func _sweep_seg_vs_sphere(p0: Vector3, p1: Vector3, r: float, sc: Vector3, sr: float) -> bool:
	var r_eff := sr + r
	var r2 := r_eff * r_eff
	var m := p0 - sc
	var c := m.dot(m) - r2
	if c <= 0.0:
		var d0 := m.length()
		var n0 := m / d0 if d0 > 1e-5 else Vector3.UP
		_tmp_hit_t = 0.0
		_tmp_hit_n = n0
		_tmp_hit_p = sc + n0 * (r_eff + 0.004)
		return true
	var d := p1 - p0
	var a := d.dot(d)
	if a <= 1e-8:
		return false
	var b := m.dot(d)
	if b > 0.0:
		return false
	var disc := b * b - a * c
	if disc < 0.0:
		return false
	var t_hit := (-b - sqrt(disc)) / a
	if t_hit < 0.0 or t_hit > 1.0:
		return false
	var hp := p0 + d * t_hit
	var hm := hp - sc
	var hl := hm.length()
	var n := hm / hl if hl > 1e-5 else Vector3.UP
	_tmp_hit_t = t_hit
	_tmp_hit_n = n
	_tmp_hit_p = sc + n * (r_eff + 0.004)
	return true


# ==============================================================================
# Secondary Fracture (Shattering) & Brazier Ember Bursts
# ==============================================================================

func _shatter_debris(idx: int, hit_p: Vector3, hit_n: Vector3, vel_after: Vector3) -> void:
	var rad: float = _d_rad[idx]
	var style: int = _d_style[idx]
	var col := Color(_d_cr[idx], _d_cg[idx], _d_cb[idx], 1.0)
	var glow := maxf(_d_glow[idx], 1.8)
	var rem_life := maxf(0.55, _d_life[idx] - _d_age[idx])
	var rest: float = _d_rest[idx]
	var fric: float = _d_fric[idx]

	_d_active[idx] = 0
	_shatters_total += 1

	var n_splinters := 3 if rad >= 0.165 else 2
	var s_rad := maxf(0.045, rad * 0.56)
	var ref_a := Vector3.RIGHT if absf(hit_n.y) > 0.92 else Vector3.UP
	var t1 := ref_a.cross(hit_n).normalized()
	var t2 := hit_n.cross(t1).normalized()
	var base_spd := clampf(vel_after.length(), 2.8, 12.5)
	var base_ang := _randf_range(0.0, TAU)

	for k in n_splinters:
		var ang := base_ang + (TAU * float(k) / float(n_splinters)) + _randf_range(-0.35, 0.35)
		var radial := t1 * cos(ang) + t2 * sin(ang)
		var sp := hit_p + hit_n * (s_rad * 1.15) + radial * (s_rad * 1.05)
		sp.y = maxf(sp.y, _floor_y + s_rad * 0.65)
		var sv := vel_after * _randf_range(0.55, 0.95) + radial * _randf_range(1.8, 4.6) + hit_n * _randf_range(1.2, 3.2) + Vector3(0.0, _randf_range(0.8, 2.4), 0.0)
		if sv.length_squared() > 900.0:
			sv = sv.normalized() * 30.0
		_spawn_debris(sp, sv, s_rad, style, col, glow * 1.15, rem_life * _randf_range(0.65, 0.95), rest, fric, 1)

	# Directional spark fan + dust puff + contact impact mark
	var sp_col := _spark_color if style != STYLE_ICE_CRYSTAL else Color(0.84, 0.97, 1.0, 1.0)
	_spawn_spark_burst(hit_p + hit_n * 0.04, 5, base_spd * 0.45, base_spd * 1.15 + 3.5, (hit_n + vel_after.normalized() * 0.4).normalized(), 0.95, SPARK_NEEDLE, sp_col, 4.4)
	_spawn_spark_burst(hit_p + hit_n * 0.05, 2, 1.4, 3.6, hit_n, 1.1, SPARK_DUST, _dust_color, 1.2)
	var mk := MARK_FLOOR if hit_n.y > 0.75 else MARK_CHIP
	_spawn_contact_mark(hit_p, hit_n, mk, rad * 2.4, _randf_range(0.24, 0.38), sp_col, 4.2)


func _spawn_brazier_embers(hit_p: Vector3, hit_n: Vector3, is_stress: bool) -> void:
	if is_stress:
		return
	if _sim_time - _cd_brazier_ember < BRAZIER_EMBER_COOLDOWN:
		return
	_cd_brazier_ember = _sim_time
	var n_emb := 3 + (_rand_u32() % 3) # 3..5 glowing golden embers
	var ember_col := Color(1.0, 0.72, 0.22, 1.0)
	for _k in n_emb:
		var dir := (hit_n * 0.65 + Vector3(_randf_range(-0.85, 0.85), _randf_range(0.55, 1.35), _randf_range(-0.85, 0.85))).normalized()
		var spd := _randf_range(2.4, 6.8)
		_spawn_one_spark(
			hit_p + hit_n * 0.04,
			dir * spd,
			_randf_range(0.055, 0.105),
			_randf_range(0.55, 1.25),
			1.15,
			3.8,
			SPARK_EMBER,
			ember_col,
			4.8
		)
	_spawn_contact_mark(hit_p, hit_n, MARK_CHIP, 0.34, 0.26, ember_col, 4.5)


# ==============================================================================
# Subsystem 1: 3D Rigid-Body Shattered Debris Solver (Swept-Segment CCD)
# ==============================================================================

func _step_debris_substep(dt: float, t_fx: float, is_stress: bool) -> void:
	var r_curb := _arena_radius - 0.8
	var r_curb2 := r_curb * r_curb
	var cyl_n := _cyl_pos.size()
	var drum_n := _drum_a.size()
	var box_n := _box_pos.size()
	var cyl_min_r := _cyl_min_inner_r
	var drum_min_r := _drum_min_inner_r
	var box_min_r := _box_min_inner_r
	var static_min_r := _static_min_inner_r

	var c_y_lo := _ck_pos.y + _ck_rad
	var c_y_hi := maxf(c_y_lo + 0.05, _ck_pos.y + _ck_h - _ck_rad)
	var c_cap_a := Vector3(_ck_pos.x, c_y_lo, _ck_pos.z)
	var c_cap_b := Vector3(_ck_pos.x, c_y_hi, _ck_pos.z)
	var e_y_lo := _ek_pos.y + _ek_rad
	var e_y_hi := maxf(e_y_lo + 0.05, _ek_pos.y + _ek_h - _ek_rad)
	var e_cap_a := Vector3(_ek_pos.x, e_y_lo, _ek_pos.z)
	var e_cap_b := Vector3(_ek_pos.x, e_y_hi, _ek_pos.z)

	var air_damp := maxf(0.0, 1.0 - 0.18 * dt)
	var omega_damp := maxf(0.0, 1.0 - 0.32 * dt)
	var half_dt := 0.5 * dt
	var glow_dec_dyn := 1.0 - dt * 0.42
	var glow_dec_amb := 1.0 - dt * 0.65
	var ck_moving := _ck_active and _ck_vel.length_squared() > 0.25
	var ek_moving := _ek_active and _ek_vel.length_squared() > 0.25
	var quiet_field := (not _ff_wave_on) and (_ff_env <= 0.01)
	var f_amb := Vector3(_ff_amb_wx, _ff_amb_wy, _ff_amb_wz)
	var f_amb_mag2 := f_amb.length_squared()
	var d_act := _d_active
	var d_amb := _d_ambient
	var d_age := _d_age
	var d_life := _d_life
	var d_glow := _d_glow
	var d_pos := _d_pos
	var d_prev := _d_prev_pos
	var d_rad := _d_rad
	var d_mass := _d_mass
	var d_slp := _d_sleeping
	var d_slpt := _d_sleep_t
	var d_vel := _d_vel
	var d_omega := _d_omega
	var d_qx := _d_quat_x; var d_qy := _d_quat_y; var d_qz := _d_quat_z; var d_qw := _d_quat_w

	for i in MAX_DEBRIS:
		if d_act[i] == 0:
			continue

		var is_amb := d_amb[i] != 0
		if not is_amb:
			var age := d_age[i] + dt
			if age >= d_life[i]:
				d_act[i] = 0
				_debris_buf_dirty = true
				continue
			d_age[i] = age
			d_glow[i] = maxf(0.05, d_glow[i] * glow_dec_dyn)
		else:
			d_glow[i] = maxf(0.05, d_glow[i] * glow_dec_amb)

		var p0: Vector3 = d_pos[i]
		d_prev[i] = p0
		var rad: float = d_rad[i]
		var inv_m := 1.0 / maxf(d_mass[i], 0.35)

		var fex: float; var fey: float; var fez: float
		var f_mag2: float
		if d_slp[i] != 0:
			var wake := false
			if quiet_field:
				fex = f_amb.x; fey = f_amb.y; fez = f_amb.z
				f_mag2 = f_amb_mag2
				var wake_thr := 5.2 / inv_m
				if f_mag2 > wake_thr * wake_thr:
					wake = true
			else:
				_sample_force_field_particle_tmp(p0.x, p0.y, p0.z, _ck_pos.x, _ck_pos.z)
				fex = _tmp_ffx; fey = _tmp_ffy; fez = _tmp_ffz
				f_mag2 = fex * fex + fey * fey + fez * fez
				var wake_thr := 5.2 / inv_m
				if f_mag2 > wake_thr * wake_thr:
					wake = true
			if not wake and ck_moving:
				var dcx := p0.x - _ck_pos.x
				var dcz := p0.z - _ck_pos.z
				var wr := _ck_rad + rad + 0.18
				if dcx * dcx + dcz * dcz < wr * wr:
					wake = true
			if not wake and ek_moving:
				var dex := p0.x - _ek_pos.x
				var dez := p0.z - _ek_pos.z
				var wr := _ek_rad + rad + 0.18
				if dex * dex + dez * dez < wr * wr:
					wake = true
			if not wake:
				continue
			d_slp[i] = 0
			d_slpt[i] = 0.0
			_debris_buf_dirty = true
		else:
			if quiet_field:
				fex = f_amb.x; fey = f_amb.y; fez = f_amb.z
				f_mag2 = f_amb_mag2
			else:
				_sample_force_field_particle_tmp(p0.x, p0.y, p0.z, _ck_pos.x, _ck_pos.z)
				fex = _tmp_ffx; fey = _tmp_ffy; fez = _tmp_ffz
				f_mag2 = fex * fex + fey * fey + fez * fez

		var v: Vector3 = d_vel[i]
		var w: Vector3 = d_omega[i]

		# Integrate forces: gravity + 3D force field + air drag
		var f_gain := 0.48 * inv_m * dt
		v.x = (v.x + fex * f_gain) * air_damp
		v.y = (v.y + (-GRAVITY * dt + fey * f_gain)) * air_damp
		v.z = (v.z + fez * f_gain) * air_damp
		w *= omega_damp
		var p := Vector3(p0.x + v.x * dt, p0.y + v.y * dt, p0.z + v.z * dt)
		var seg_max := absf(p.x - p0.x) + absf(p.y - p0.y) + absf(p.z - p0.z)
		var shattered := false

		# --- 1. Arena Stone Floor Collision + Coulomb Friction + Real Angular Torque ---
		var y_contact := _floor_y + clampf(_d_scale[i].y * 0.88, rad * 0.68, rad * 0.95)
		if p.y < y_contact:
			var hit_p := Vector3(p.x, y_contact, p.z)
			p.y = y_contact
			if v.y < -0.05:
				var vn := -v.y
				var e: float = _d_rest[i]
				var mu: float = _d_fric[i]
				if vn > 0.45:
					_bounces_total += 1
					_contacts_total += 1
				if vn > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
					var v_ref := Vector3(v.x * 0.72, vn * maxf(e, 0.38), v.z * 0.72)
					_shatter_debris(i, hit_p, Vector3.UP, v_ref)
					shattered = true
				else:
					if vn > 2.4 and not is_stress:
						_spawn_floor_bounce_sparks(hit_p, vn, _d_style[i])
						if vn > 4.2:
							_spawn_contact_mark(Vector3(hit_p.x, _floor_y, hit_p.z), Vector3.UP, MARK_FLOOR, rad * 2.2, 0.30, _spark_color, 3.4)
					v.y = vn * e if vn > 0.55 else 0.0
					var vt_len2 := v.x * v.x + v.z * v.z
					if vt_len2 > 1e-8:
						var vt_len := sqrt(vt_len2)
						var j_fric := minf(vt_len, mu * (1.0 + e) * vn + mu * GRAVITY * dt)
						var inv_vt := 1.0 / vt_len
						var vx_before := v.x
						var vz_before := v.z
						v.x -= vx_before * inv_vt * j_fric
						v.z -= vz_before * inv_vt * j_fric
						var tg := (1.45 / maxf(rad, 0.05)) * 0.65
						var lf := clampf(0.32 + mu * 0.45, 0.0, 0.85)
						# Vector3(0, -1, 0).cross(Vector3(vx, 0, vz)) = Vector3(-vz, 0, vx)
						w.x = lerpf(w.x, -vz_before * tg, lf)
						w.y = lerpf(w.y, 0.0, lf)
						w.z = lerpf(w.z, vx_before * tg, lf)
					else:
						w *= 0.82
			else:
				var f_damp := maxf(0.0, 1.0 - _d_fric[i] * 4.5 * dt)
				v.x *= f_damp
				v.z *= f_damp
				w *= maxf(0.0, 1.0 - 5.5 * dt)
				if v.y < 0.0:
					v.y = 0.0

		if shattered:
			continue

		var reach := rad + seg_max + 0.08

		# --- 2. Articulated Multi-Primitive Knight Colliders (AABB-Gated Swept-Segment CCD) ---
		if _ek_active and p0.x + reach >= _ek_min_x and p0.x - reach <= _ek_max_x and p0.z + reach >= _ek_min_z and p0.z - reach <= _ek_max_z and p0.y + reach >= _ek_min_y and p0.y - reach <= _ek_max_y:
			if _ek_shield_active:
				var sh_bound := _ek_shield_bound + rad + seg_max
				if p0.distance_squared_to(_ek_shield_pos) <= sh_bound * sh_bound:
					if _sweep_seg_vs_obb(p0, p, rad, _ek_shield_pos, _ek_shield_r, _ek_shield_u, _ek_shield_n, _ek_shield_half):
						var hn := _tmp_hit_n
						var hp := _tmp_hit_p
						var ht := _tmp_hit_t
						var v_rel := v - _ek_vel
						var vn := v_rel.dot(hn)
						var imp := maxf(0.0, -vn)
						_bounces_total += 1
						_contacts_total += 1
						if vn < 0.0:
							v = v - (1.0 + maxf(_d_rest[i], 0.58)) * vn * hn + _ek_vel * 0.25
							var tang := v_rel - hn * vn
							w += hn.cross(tang) * (2.2 / maxf(rad, 0.05))
						p = hp + v * ((1.0 - ht) * dt * 0.45)
						if imp > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
							_shatter_debris(i, hp, hn, v)
							shattered = true
						elif not is_stress and imp > 1.8:
							_spawn_spark_burst(hp, 5, 4.5, 11.5, hn, 0.85, SPARK_NEEDLE, Color(1.0, 0.92, 0.58), 5.2)
							_spawn_contact_mark(hp, hn, MARK_SHIELD, 0.42, 0.28, Color(1.0, 0.88, 0.48), 5.0)
			if shattered:
				continue
			if _sweep_seg_vs_capsule(p0, p, rad, _ek_b0_sub, _ek_b1_sub, 0.095):
				var hn := _tmp_hit_n
				var hp := _tmp_hit_p
				var v_blade := _ek_vbase.lerp(_ek_vtip, _tmp_hit_u)
				var v_rel := v - v_blade
				var vn := v_rel.dot(hn)
				var imp := maxf(0.0, -vn)
				_bounces_total += 1
				_contacts_total += 1
				if vn < 0.0:
					v = v - 1.72 * vn * hn + v_blade * 0.45
					w += hn.cross(v_rel - hn * vn) * (2.6 / maxf(rad, 0.05))
				elif v_blade.length_squared() > 2.0:
					v += v_blade * 0.75 + hn * 2.5
				p = hp
				if imp > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
					_shatter_debris(i, hp, hn, v)
					shattered = true
				elif not is_stress and (imp > 2.0 or v_blade.length_squared() > 4.0):
					_spawn_spark_burst(hp, 4, 5.0, 12.0, hn, 0.9, SPARK_NEEDLE, Color(1.0, 0.95, 0.65), 5.0)
					_spawn_contact_mark(hp, hn, MARK_CLASH, 0.36, 0.22, Color(1.0, 0.92, 0.60), 4.8)
			if shattered:
				continue
			if _sweep_seg_vs_sphere(p0, p, rad, _ek_helm_pos, _ek_helm_rad):
				var hn := _tmp_hit_n; var hp := _tmp_hit_p
				var v_rel := v - _ek_vel; var vn := v_rel.dot(hn)
				_bounces_total += 1; _contacts_total += 1
				if vn < 0.0:
					v = v - 1.62 * vn * hn + _ek_vel * 0.25
					w += hn.cross(v_rel - hn * vn) * (2.0 / maxf(rad, 0.05))
				p = hp
				if not is_stress and -vn > 2.0:
					_spawn_one_spark(hp, v.normalized() * _randf_range(4.5, 9.5), 0.045, 0.38, 0.9, SPARK_GRAVITY, SPARK_NEEDLE, Color(1.0, 0.90, 0.56), 4.8)
					_spawn_contact_mark(hp, hn, MARK_CHIP, 0.28, 0.22, Color(1.0, 0.88, 0.52), 4.2)
			elif _sweep_seg_vs_capsule(p0, p, rad, e_cap_a, e_cap_b, _ek_rad):
				var hn := _tmp_hit_n; var hp := _tmp_hit_p
				var v_rel := v - _ek_vel; var vn := v_rel.dot(hn)
				_bounces_total += 1; _contacts_total += 1
				if vn < 0.0:
					v = v - 1.58 * vn * hn + _ek_vel * 0.25
					w += hn.cross(v_rel - hn * vn) * (1.8 / maxf(rad, 0.05))
				elif _ek_vel.length_squared() > 0.5:
					v += hn * 1.4 + _ek_vel * 0.35
				p = hp
				if not is_stress and -vn > 2.2:
					_spawn_one_spark(hp, v.normalized() * _randf_range(4.0, 9.0), 0.045, 0.38, 0.9, SPARK_GRAVITY, SPARK_NEEDLE, Color(1.0, 0.88, 0.52), 4.6)

		if _ck_active and p0.x + reach >= _ck_min_x and p0.x - reach <= _ck_max_x and p0.z + reach >= _ck_min_z and p0.z - reach <= _ck_max_z and p0.y + reach >= _ck_min_y and p0.y - reach <= _ck_max_y:
			if _ck_shield_active:
				var sh_bound := _ck_shield_bound + rad + seg_max
				if p0.distance_squared_to(_ck_shield_pos) <= sh_bound * sh_bound:
					if _sweep_seg_vs_obb(p0, p, rad, _ck_shield_pos, _ck_shield_r, _ck_shield_u, _ck_shield_n, _ck_shield_half):
						var hn := _tmp_hit_n
						var hp := _tmp_hit_p
						var ht := _tmp_hit_t
						var v_rel := v - _ck_vel
						var vn := v_rel.dot(hn)
						var imp := maxf(0.0, -vn)
						_bounces_total += 1
						_contacts_total += 1
						if vn < 0.0:
							v = v - (1.0 + maxf(_d_rest[i], 0.58)) * vn * hn + _ck_vel * 0.25
							var tang := v_rel - hn * vn
							w += hn.cross(tang) * (2.2 / maxf(rad, 0.05))
						p = hp + v * ((1.0 - ht) * dt * 0.45)
						if imp > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
							_shatter_debris(i, hp, hn, v)
							shattered = true
						elif not is_stress and imp > 1.8:
							_spawn_spark_burst(hp, 5, 4.5, 11.5, hn, 0.85, SPARK_NEEDLE, Color(1.0, 0.92, 0.58), 5.2)
							_spawn_contact_mark(hp, hn, MARK_SHIELD, 0.42, 0.28, Color(1.0, 0.88, 0.48), 5.0)
			if shattered:
				continue
			if _sweep_seg_vs_capsule(p0, p, rad, _ck_b0_sub, _ck_b1_sub, 0.095):
				var hn := _tmp_hit_n
				var hp := _tmp_hit_p
				var v_blade := _ck_vbase.lerp(_ck_vtip, _tmp_hit_u)
				var v_rel := v - v_blade
				var vn := v_rel.dot(hn)
				var imp := maxf(0.0, -vn)
				_bounces_total += 1
				_contacts_total += 1
				if vn < 0.0:
					v = v - 1.72 * vn * hn + v_blade * 0.45
					w += hn.cross(v_rel - hn * vn) * (2.6 / maxf(rad, 0.05))
				elif v_blade.length_squared() > 2.0:
					v += v_blade * 0.75 + hn * 2.5
				p = hp
				if imp > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
					_shatter_debris(i, hp, hn, v)
					shattered = true
				elif not is_stress and (imp > 2.0 or v_blade.length_squared() > 4.0):
					_spawn_spark_burst(hp, 4, 5.0, 12.0, hn, 0.9, SPARK_NEEDLE, Color(1.0, 0.95, 0.65), 5.0)
					_spawn_contact_mark(hp, hn, MARK_CLASH, 0.36, 0.22, Color(1.0, 0.92, 0.60), 4.8)
			if shattered:
				continue
			if _sweep_seg_vs_sphere(p0, p, rad, _ck_helm_pos, _ck_helm_rad):
				var hn := _tmp_hit_n; var hp := _tmp_hit_p
				var v_rel := v - _ck_vel; var vn := v_rel.dot(hn)
				_bounces_total += 1; _contacts_total += 1
				if vn < 0.0:
					v = v - 1.62 * vn * hn + _ck_vel * 0.25
					w += hn.cross(v_rel - hn * vn) * (2.0 / maxf(rad, 0.05))
				p = hp
				if not is_stress and -vn > 2.0:
					_spawn_one_spark(hp, v.normalized() * _randf_range(4.5, 9.5), 0.045, 0.38, 0.9, SPARK_GRAVITY, SPARK_NEEDLE, Color(1.0, 0.92, 0.60), 4.8)
					_spawn_contact_mark(hp, hn, MARK_CHIP, 0.28, 0.22, Color(1.0, 0.90, 0.55), 4.2)
			elif _sweep_seg_vs_capsule(p0, p, rad, c_cap_a, c_cap_b, _ck_rad):
				var hn := _tmp_hit_n; var hp := _tmp_hit_p
				var v_rel := v - _ck_vel; var vn := v_rel.dot(hn)
				_bounces_total += 1; _contacts_total += 1
				if vn < 0.0:
					v = v - 1.58 * vn * hn + _ck_vel * 0.25
					w += hn.cross(v_rel - hn * vn) * (1.8 / maxf(rad, 0.05))
				elif _ck_vel.length_squared() > 0.5:
					v += hn * 1.4 + _ck_vel * 0.35
				p = hp
				if not is_stress and -vn > 2.2:
					_spawn_one_spark(hp, v.normalized() * _randf_range(4.0, 9.0), 0.045, 0.38, 0.9, SPARK_GRAVITY, SPARK_NEEDLE, Color(1.0, 0.90, 0.55), 4.6)

		# --- 3..5. Static Arena Colliders (Combined L1 Radial Early-Out + Sorted Early-Break) ---
		var p_l1 := absf(p0.x) + absf(p0.z) + reach
		if p_l1 >= static_min_r:
			var p_r_reach := sqrt(p0.x * p0.x + p0.z * p0.z) + reach

			if cyl_n > 0 and p_r_reach >= cyl_min_r:
				for ci in cyl_n:
					if p_r_reach < _cyl_inner_r[ci]:
						break
					var cp: Vector3 = _cyl_pos[ci]
					var max_r := _cyl_max_r[ci] + reach
					var qdx := p0.x - cp.x
					var qdz := p0.z - cp.z
					if qdx * qdx + qdz * qdz > max_r * max_r:
						continue
					var hit_cyl := false
					var hit_bowl := false
					if _cyl_is_brazier[ci] != 0:
						var by := _cyl_bowl_y[ci]
						if _sweep_seg_vs_cylinder(p0, p, rad, cp.x, cp.z, by - 0.22, by + 0.28, _cyl_bowl_r[ci]):
							hit_cyl = true
							hit_bowl = true
					if not hit_cyl:
						if _sweep_seg_vs_cylinder(p0, p, rad, cp.x, cp.z, cp.y, cp.y + _cyl_h[ci], _cyl_rad[ci]):
							hit_cyl = true
					if hit_cyl:
						var hn := _tmp_hit_n
						var hp := _tmp_hit_p
						var ht := _tmp_hit_t
						var vn := v.dot(hn)
						var imp := maxf(0.0, -vn)
						_bounces_total += 1
						_contacts_total += 1
						if vn < 0.0:
							var e_cyl := _d_rest[i] + 0.12
							v -= (1.0 + e_cyl) * vn * hn
							w += hn.cross(v) * (1.4 / maxf(rad, 0.05))
						p = hp + v * ((1.0 - ht) * dt * 0.4)
						if hit_bowl or (_cyl_is_brazier[ci] != 0 and hp.y >= _cyl_bowl_y[ci] - 0.35):
							if imp > 1.2:
								_spawn_brazier_embers(hp, hn, is_stress)
						if imp > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
							_shatter_debris(i, hp, hn, v)
							shattered = true
							break
						elif not is_stress and imp > 3.2:
							_spawn_contact_mark(hp, hn, MARK_CHIP, rad * 2.1, 0.26, _spark_color, 3.8)
			if shattered:
				continue

			if drum_n > 0 and p_r_reach >= drum_min_r:
				for di in drum_n:
					if p_r_reach < _drum_inner_r[di]:
						break
					var dbound := _drum_bound_r[di] + reach
					if p0.distance_squared_to(_drum_mid[di]) > dbound * dbound:
						continue
					if _sweep_seg_vs_capsule(p0, p, rad, _drum_a[di], _drum_b[di], _drum_rad[di]):
						var hn := _tmp_hit_n; var hp := _tmp_hit_p; var ht := _tmp_hit_t
						var vn := v.dot(hn); var imp := maxf(0.0, -vn)
						_bounces_total += 1; _contacts_total += 1
						if vn < 0.0:
							v -= (1.0 + _d_rest[i] + 0.08) * vn * hn
							w += hn.cross(v) * (1.5 / maxf(rad, 0.05))
						p = hp + v * ((1.0 - ht) * dt * 0.4)
						if imp > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
							_shatter_debris(i, hp, hn, v)
							shattered = true
							break
						elif not is_stress and imp > 3.2:
							_spawn_contact_mark(hp, hn, MARK_CHIP, rad * 2.0, 0.24, _spark_color, 3.6)
			if shattered:
				continue

			if box_n > 0 and p_r_reach >= box_min_r:
				for bi in box_n:
					if p_r_reach < _box_inner_r[bi]:
						break
					var bbound := _box_bound_r[bi] + reach
					if p0.distance_squared_to(_box_pos[bi]) > bbound * bbound:
						continue
					if _sweep_seg_vs_yaw_box(p0, p, rad, bi):
						var hn := _tmp_hit_n; var hp := _tmp_hit_p; var ht := _tmp_hit_t
						var vn := v.dot(hn); var imp := maxf(0.0, -vn)
						_bounces_total += 1; _contacts_total += 1
						if vn < 0.0:
							v -= (1.0 + _d_rest[i] + 0.06) * vn * hn
							var vt := v - hn * v.dot(hn)
							w += hn.cross(vt) * (1.3 / maxf(rad, 0.05))
						p = hp + v * ((1.0 - ht) * dt * 0.4)
						if imp > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
							_shatter_debris(i, hp, hn, v)
							shattered = true
							break
						elif not is_stress and imp > 3.2:
							_spawn_contact_mark(hp, hn, MARK_CHIP, rad * 2.0, 0.24, _spark_color, 3.6)
			if shattered:
				continue

		# --- 6. Outer Escape Safety Net (r = arena_radius - 0.8) ---
		var h2 := p.x * p.x + p.z * p.z
		if h2 > r_curb2:
			var hdist := sqrt(h2)
			var nx := p.x / hdist
			var nz := p.z / hdist
			p.x = nx * r_curb
			p.z = nz * r_curb
			var v_out := v.x * nx + v.z * nz
			if v_out > 0.0:
				v.x -= 1.45 * v_out * nx
				v.z -= 1.45 * v_out * nz
				w += Vector3(-nz, 0.4, nx) * (v_out * 1.4)
				_bounces_total += 1
				_contacts_total += 1
				if v_out > 6.5 and not is_amb and rad >= 0.125 and _d_gen[i] < 1 and not is_stress:
					_shatter_debris(i, p, Vector3(-nx, 0.0, -nz), v)
					continue

		# Re-clamp floor after lateral collisions so chunks never dip beneath stone
		if p.y < y_contact:
			p.y = y_contact
			if v.y < 0.0:
				v.y = 0.0

		# Integrate 3D quaternion orientation from angular velocity w
		var qx := d_qx[i]
		var qy := d_qy[i]
		var qz := d_qz[i]
		var qw := d_qw[i]
		var dqx := half_dt * (w.x * qw + w.y * qz - w.z * qy)
		var dqy := half_dt * (w.y * qw + w.z * qx - w.x * qz)
		var dqz := half_dt * (w.z * qw + w.x * qy - w.y * qx)
		var dqw := half_dt * (-w.x * qx - w.y * qy - w.z * qz)
		qx += dqx; qy += dqy; qz += dqz; qw += dqw
		var qlen := sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
		if qlen > 1e-5:
			var inv_ql := 1.0 / qlen
			qx *= inv_ql; qy *= inv_ql; qz *= inv_ql; qw *= inv_ql
		else:
			qx = 0.0; qy = 0.0; qz = 0.0; qw = 1.0

		# Settling sleep test (zero micro-jitter at rest!)
		var v_len2 := v.length_squared()
		var w_len2 := w.length_squared()
		var sleep_f_thr := 4.5 / inv_m
		if p.y <= y_contact + 0.018 and v_len2 < 0.085 and w_len2 < 0.40 and f_mag2 < sleep_f_thr * sleep_f_thr:
			var st := d_slpt[i] + dt
			d_slpt[i] = st
			if st >= 0.28:
				d_slp[i] = 1
				v = Vector3.ZERO
				w = Vector3.ZERO
				p.y = y_contact
				_debris_buf_dirty = true
		else:
			d_slpt[i] = 0.0

		# Guard speed & finiteness (C++ Vector3.is_finite())
		if not p.is_finite() or not v.is_finite() or not w.is_finite():
			d_act[i] = 0
			_debris_buf_dirty = true
			continue
		if v_len2 > 1600.0:
			v *= 40.0 / sqrt(v_len2)
		if w_len2 > 900.0:
			w *= 30.0 / sqrt(w_len2)

		d_pos[i] = p
		d_vel[i] = v
		d_omega[i] = w
		d_qx[i] = qx; d_qy[i] = qy; d_qz[i] = qz; d_qw[i] = qw


# ==============================================================================
# Subsystem 1B: Zero-Allocation 3D Spatial-Hash Broadphase + Debris-vs-Debris
# ==============================================================================

func _build_debris_spatial_hash() -> void:
	_grid_head.fill(-1)
	var n_act := 0
	var n_awake := 0
	for i in MAX_DEBRIS:
		if _d_active[i] == 0:
			_d_was_awake[i] = 0
			continue
		var p: Vector3 = _d_pos[i]
		var cx := int(floor(p.x * GRID_INV_CELL))
		var cy := int(floor(p.y * GRID_INV_CELL))
		var cz := int(floor(p.z * GRID_INV_CELL))
		_d_cell_x[i] = cx
		_d_cell_y[i] = cy
		_d_cell_z[i] = cz
		var h := ((cx * 73856093) ^ (cy * 19349663) ^ (cz * 83492791)) & GRID_TABLE_MASK
		_grid_next[i] = _grid_head[h]
		_grid_head[h] = i
		_active_d_list[n_act] = i
		n_act += 1
		if _d_sleeping[i] == 0:
			_awake_d_list[n_awake] = i
			n_awake += 1
			_d_was_awake[i] = 1
		else:
			_d_was_awake[i] = 0
	_active_d_n = n_act
	_awake_d_n = n_awake


func _solve_debris_pair_collisions(is_stress: bool) -> void:
	# Persistent X-sorted Sweep-and-Prune broadphase (O(N) temporal coherence, 100% exact pair parity!)
	var d_act := _d_active
	var d_slp := _d_sleeping
	var d_pos := _d_pos
	var d_rad := _d_rad
	var s_slots := _d_sort_slots
	var in_sort := _d_in_sort
	var px := _d_px
	var py := _d_py
	var pz := _d_pz
	var pr := _d_pr
	var act_l := _active_d_list
	var awk_l := _awake_d_list

	# 1. Compact surviving active slots in previous sorted order
	var n := 0
	var prev_n := _d_sort_n
	for k in prev_n:
		var slot := s_slots[k]
		if d_act[slot] != 0:
			s_slots[n] = slot
			n += 1
		else:
			in_sort[slot] = 0

	# 2. Append any newly activated slots (including shatters or direct test writes)
	for i in MAX_DEBRIS:
		if d_act[i] != 0 and in_sort[i] == 0:
			s_slots[n] = i
			in_sort[i] = 1
			n += 1
	_d_sort_n = n

	# 3. Populate flat scalar position/radius caches + active & awake dense lists
	var n_awake := 0
	var max_rad := 0.0
	for k in n:
		var slot := s_slots[k]
		var p: Vector3 = d_pos[slot]
		var r: float = d_rad[slot]
		px[slot] = p.x; py[slot] = p.y; pz[slot] = p.z
		pr[slot] = r
		act_l[k] = slot
		if r > max_rad:
			max_rad = r
		if d_slp[slot] == 0:
			awk_l[n_awake] = slot
			n_awake += 1
	_active_d_n = n
	_awake_d_n = n_awake
	if n < 2 or n_awake == 0:
		return

	# 4. Deterministic insertion sort on ascending X (O(N) on nearly-sorted persistent order!)
	for k in range(1, n):
		var ks := s_slots[k]
		var kx := px[ks]
		var j := k - 1
		while j >= 0 and px[s_slots[j]] > kx:
			s_slots[j + 1] = s_slots[j]
			j -= 1
		s_slots[j + 1] = ks

	var any_pair_hit := false
	for sa in n:
		var i := s_slots[sa]
		if d_act[i] == 0:
			continue
		var ax := px[i]; var ay := py[i]; var az := pz[i]; var ar := pr[i]
		var a_sleep := d_slp[i] != 0
		var x_lim := ax + ar + max_rad

		for sb in range(sa + 1, n):
			var j := s_slots[sb]
			var bx := px[j]
			if bx >= x_lim:
				break
			if d_act[j] == 0:
				continue
			if a_sleep and d_slp[j] != 0:
				continue
			var min_d := ar + pr[j]
			var dx := bx - ax
			if dx >= min_d:
				continue
			var dz := pz[j] - az
			if absf(dz) >= min_d:
				continue
			var dy := py[j] - ay
			if absf(dy) >= min_d:
				continue
			if dx * dx + dy * dy + dz * dz < min_d * min_d:
				_resolve_debris_pair(i, j, is_stress)
				any_pair_hit = true
				if d_act[i] == 0:
					break
				var pi_new := d_pos[i]
				ax = pi_new.x; ay = pi_new.y; az = pi_new.z
				px[i] = ax; py[i] = ay; pz[i] = az
				a_sleep = d_slp[i] != 0
				x_lim = ax + ar + max_rad
				if d_act[j] != 0:
					var pj_new := d_pos[j]
					px[j] = pj_new.x; py[j] = pj_new.y; pz[j] = pj_new.z

	# Fast 2nd positional relaxation pass + static cylinder non-penetration (only when pass 1 collided)
	if any_pair_hit:
		for sa in n:
			var i := s_slots[sa]
			if d_act[i] == 0 or d_slp[i] != 0:
				continue
			var pi: Vector3 = d_pos[i]
			var ri: float = pr[i]
			var yi_min := _floor_y + clampf(_d_scale[i].y * 0.88, ri * 0.68, ri * 0.95)
			if pi.y < yi_min:
				pi.y = yi_min
			if (absf(pi.x) + absf(pi.z) + ri) >= _cyl_min_inner_r:
				var p_r := sqrt(pi.x * pi.x + pi.z * pi.z) + ri
				for ci in _cyl_pos.size():
					if p_r < _cyl_inner_r[ci]:
						break
					var cp: Vector3 = _cyl_pos[ci]
					if pi.y > cp.y + _cyl_h[ci] + ri:
						continue
					var cr := _cyl_max_r[ci] + ri
					var cdx := pi.x - cp.x; var cdz := pi.z - cp.z
					var cd2 := cdx * cdx + cdz * cdz
					if cd2 < cr * cr:
						if cd2 > 1e-8:
							var inv_cd := cr / sqrt(cd2)
							pi.x = cp.x + cdx * inv_cd
							pi.z = cp.z + cdz * inv_cd
						else:
							pi.x = cp.x + cr
							pi.z = cp.z
						p_r = sqrt(pi.x * pi.x + pi.z * pi.z) + ri
			d_pos[i] = pi
			px[i] = pi.x; py[i] = pi.y; pz[i] = pi.z


func _resolve_debris_pair(i: int, j: int, is_stress: bool) -> void:
	var pi: Vector3 = _d_pos[i]
	var pj: Vector3 = _d_pos[j]
	var ri: float = _d_rad[i]
	var rj: float = _d_rad[j]
	var min_d := ri + rj
	var delta := pj - pi
	var d2 := delta.length_squared()
	if d2 >= min_d * min_d:
		return

	var dist := sqrt(d2)
	var n := delta / dist if dist > 1e-5 else Vector3(1.0, 0.0, 0.0)
	var pen := min_d - dist

	# Collision-driven sleep-island wake-up!
	var vi: Vector3 = _d_vel[i]
	var vj: Vector3 = _d_vel[j]
	var wi: Vector3 = _d_omega[i]
	var wj: Vector3 = _d_omega[j]
	if _d_sleeping[i] != 0 and (vj.length_squared() > 0.12 or pen > 0.004):
		_d_sleeping[i] = 0
		_d_sleep_t[i] = 0.0
	if _d_sleeping[j] != 0 and (vi.length_squared() > 0.12 or pen > 0.004):
		_d_sleeping[j] = 0
		_d_sleep_t[j] = 0.0

	var mi := maxf(_d_mass[i], 0.35)
	var mj := maxf(_d_mass[j], 0.35)
	var inv_mi := 1.0 / mi
	var inv_mj := 1.0 / mj
	var inv_sum := inv_mi + inv_mj

	# Exact Baumgarte positional separation weighted by inverse mass
	var slop_pen := maxf(pen - 0.002, 0.0)
	if slop_pen > 0.0:
		var corr := slop_pen * 0.82 / inv_sum
		pi -= n * (corr * inv_mi)
		pj += n * (corr * inv_mj)
		var yi_min := _floor_y + clampf(_d_scale[i].y * 0.88, ri * 0.68, ri * 0.95)
		var yj_min := _floor_y + clampf(_d_scale[j].y * 0.88, rj * 0.68, rj * 0.95)
		if pi.y < yi_min:
			pi.y = yi_min
		if pj.y < yj_min:
			pj.y = yj_min

	# Impulse response with combined restitution + Coulomb tangential friction + spin coupling
	var r_i := n * ri
	var r_j := -n * rj
	var vp_i := vi + wi.cross(r_i)
	var vp_j := vj + wj.cross(r_j)
	var v_rel := vp_j - vp_i
	var vn := v_rel.dot(n)
	var impact_spd := maxf(0.0, -vn)

	if vn < 0.0:
		var e := 0.5 * (_d_rest[i] + _d_rest[j]) if impact_spd > 0.45 else 0.0
		var jn := -(1.0 + e) * vn / inv_sum
		vi -= n * (jn * inv_mi)
		vj += n * (jn * inv_mj)

		# Tangential Coulomb friction + angular spin coupling (omega += r x j_t / I)
		var vt := v_rel - n * vn
		var vt_len := vt.length()
		if vt_len > 1e-4:
			var t_dir := vt / vt_len
			var mu := 0.5 * (_d_fric[i] + _d_fric[j])
			var inv_Ii := 1.0 / maxf(0.4 * mi * ri * ri, 1e-4)
			var inv_Ij := 1.0 / maxf(0.4 * mj * rj * rj, 1e-4)
			var rni := r_i.cross(t_dir)
			var rnj := r_j.cross(t_dir)
			var denom_t := inv_sum + rni.length_squared() * inv_Ii + rnj.length_squared() * inv_Ij
			var jt := clampf(-vt_len / maxf(denom_t, 1e-4), -mu * jn, mu * jn)
			var j_vec := t_dir * jt
			vi -= j_vec * inv_mi
			vj += j_vec * inv_mj
			wi -= r_i.cross(j_vec) * inv_Ii
			wj += r_j.cross(j_vec) * inv_Ij
			if wi.length_squared() > 900.0:
				wi = wi.normalized() * 30.0
			if wj.length_squared() > 900.0:
				wj = wj.normalized() * 30.0

		_debris_pairs_total += 1
		_contacts_total += 1

	_d_pos[i] = pi; _d_vel[i] = vi; _d_omega[i] = wi
	_d_pos[j] = pj; _d_vel[j] = vj; _d_omega[j] = wj

	if impact_spd > 3.2 and not is_stress:
		var mid := (pi + pj) * 0.5
		_spawn_one_spark(mid, (Vector3.UP + n * _randf_range(-0.6, 0.6)).normalized() * _randf_range(3.2, 7.5), 0.04, 0.34, 1.0, SPARK_GRAVITY, SPARK_NEEDLE, _spark_color, 4.0)
		_spawn_contact_mark(mid, n, MARK_CHIP, (ri + rj) * 1.15, 0.22, _spark_color, 3.6)

	# High-energy rock-vs-rock secondary shattering
	if impact_spd > 6.5 and not is_stress:
		var mid := (pi + pj) * 0.5
		if _d_ambient[i] == 0 and ri >= 0.125 and _d_gen[i] < 1:
			_shatter_debris(i, mid, -n, vi)
		if _d_ambient[j] == 0 and rj >= 0.125 and _d_gen[j] < 1:
			_shatter_debris(j, mid, n, vj)


# ==============================================================================
# Subsystem 2: High-Velocity Ricochet Spark & Floor-Dust Solver (Full CCD)
# ==============================================================================

func _step_sparks_substep(dt: float, t_fx: float, is_stress: bool) -> void:
	var r_curb := _arena_radius - 0.8
	var r_curb2 := r_curb * r_curb
	var y_floor := _floor_y + 0.025
	var cyl_n := _cyl_pos.size()
	var drum_n := _drum_a.size()
	var box_n := _box_pos.size()
	var cyl_min_r := _cyl_min_inner_r
	var drum_min_r := _drum_min_inner_r
	var box_min_r := _box_min_inner_r
	var static_min_r := _static_min_inner_r

	var c_y_lo := _ck_pos.y + _ck_rad
	var c_y_hi := maxf(c_y_lo + 0.05, _ck_pos.y + _ck_h - _ck_rad)
	var c_cap_a := Vector3(_ck_pos.x, c_y_lo, _ck_pos.z)
	var c_cap_b := Vector3(_ck_pos.x, c_y_hi, _ck_pos.z)
	var e_y_lo := _ek_pos.y + _ek_rad
	var e_y_hi := maxf(e_y_lo + 0.05, _ek_pos.y + _ek_h - _ek_rad)
	var e_cap_a := Vector3(_ek_pos.x, e_y_lo, _ek_pos.z)
	var e_cap_b := Vector3(_ek_pos.x, e_y_hi, _ek_pos.z)

	var quiet_field := (not _ff_wave_on) and (_ff_env <= 0.01)
	var f_amb_x := _ff_amb_wx; var f_amb_y := _ff_amb_wy; var f_amb_z := _ff_amb_wz
	var s_act := _s_active
	var s_age := _s_age
	var s_life := _s_life
	var s_pos := _s_pos
	var s_prev := _s_prev_pos
	var s_vel := _s_vel
	var s_kind := _s_kind
	var s_drag := _s_drag
	var s_grav := _s_grav
	var s_list := _active_s_list
	var sn := 0

	for i in MAX_SPARKS:
		if s_act[i] == 0:
			continue
		var age := s_age[i] + dt
		if age >= s_life[i]:
			s_act[i] = 0
			continue
		s_age[i] = age

		var p0: Vector3 = s_pos[i]
		s_prev[i] = p0
		var v: Vector3 = s_vel[i]
		var kind: int = s_kind[i]
		var fex: float; var fey: float; var fez: float
		if quiet_field:
			fex = f_amb_x; fey = f_amb_y; fez = f_amb_z
		else:
			_sample_force_field_particle_tmp(p0.x, p0.y, p0.z, _ck_pos.x, _ck_pos.z)
			fex = _tmp_ffx; fey = _tmp_ffy; fez = _tmp_ffz
		var field_dt := (0.72 if kind == SPARK_DUST else 0.42) * dt
		var drag_f := maxf(0.0, 1.0 - s_drag[i] * dt)

		v.x = (v.x + fex * field_dt) * drag_f
		v.y = (v.y - s_grav[i] * dt + fey * field_dt) * drag_f
		v.z = (v.z + fez * field_dt) * drag_f
		var p := Vector3(p0.x + v.x * dt, p0.y + v.y * dt, p0.z + v.z * dt)

		# 1. Floor ricochet with exact e = 0.62 + basalt micro-roughness deflection
		if p.y < y_floor:
			p.y = y_floor
			if v.y < -0.15:
				var spd_h := sqrt(v.x * v.x + v.z * v.z)
				v.y = -v.y * SPARK_FLOOR_RESTITUTION
				var rough := 0.18 * (spd_h + 1.2)
				v.x = v.x * 0.86 + _randf_range(-rough, rough)
				v.z = v.z * 0.86 + _randf_range(-rough, rough)
				_bounces_total += 1
				_contacts_total += 1
			elif v.y < 0.0:
				v.y = 0.0

		# 2. Full-Geometry Swept-Segment CCD for Needles & Embers (AABB + Radial Accelerated)
		if kind != SPARK_DUST:
			var hit_geom := false
			var seg_max := absf(p.x - p0.x) + absf(p.y - p0.y) + absf(p.z - p0.z)
			var reach := seg_max + 0.08

			# 2a. Enemy Knight AABB-Gated Shield OBB, Blade, Helm, Torso
			if _ek_active and p0.x + reach >= _ek_min_x and p0.x - reach <= _ek_max_x and p0.z + reach >= _ek_min_z and p0.z - reach <= _ek_max_z and p0.y + reach >= _ek_min_y and p0.y - reach <= _ek_max_y:
				if _ek_shield_active:
					var sh_b := _ek_shield_bound + seg_max
					if p0.distance_squared_to(_ek_shield_pos) <= sh_b * sh_b:
						if _sweep_seg_vs_obb(p0, p, 0.02, _ek_shield_pos, _ek_shield_r, _ek_shield_u, _ek_shield_n, _ek_shield_half):
							var hn := _tmp_hit_n
							var vn := (v - _ek_vel).dot(hn)
							if vn < 0.0:
								v = v - 1.74 * vn * hn + _ek_vel * 0.25
							p = _tmp_hit_p + v * ((1.0 - _tmp_hit_t) * dt * 0.45)
							_s_hdr[i] = minf(6.8, _s_hdr[i] * 1.25)
							_bounces_total += 1; _contacts_total += 1
							hit_geom = true
				if not hit_geom:
					if _sweep_seg_vs_capsule(p0, p, 0.02, _ek_b0_sub, _ek_b1_sub, 0.08):
						var hn := _tmp_hit_n
						var vb := _ek_vbase.lerp(_ek_vtip, _tmp_hit_u)
						var vn := (v - vb).dot(hn)
						if vn < 0.0:
							v = v - 1.76 * vn * hn + vb * 0.45
						p = _tmp_hit_p
						_s_hdr[i] = minf(6.8, _s_hdr[i] * 1.24)
						_bounces_total += 1; _contacts_total += 1
						hit_geom = true
					elif _sweep_seg_vs_sphere(p0, p, 0.02, _ek_helm_pos, _ek_helm_rad):
						var hn := _tmp_hit_n
						var vn := (v - _ek_vel).dot(hn)
						if vn < 0.0:
							v = v - 1.68 * vn * hn + _ek_vel * 0.2
						p = _tmp_hit_p
						_s_hdr[i] = minf(6.5, _s_hdr[i] * 1.18)
						_bounces_total += 1; _contacts_total += 1
						hit_geom = true
					elif _sweep_seg_vs_capsule(p0, p, 0.02, e_cap_a, e_cap_b, _ek_rad + 0.02):
						var hn := _tmp_hit_n
						var vn := (v - _ek_vel).dot(hn)
						if vn < 0.0:
							v = v - 1.68 * vn * hn + _ek_vel * 0.2
						p = _tmp_hit_p
						_s_hdr[i] = minf(6.5, _s_hdr[i] * 1.18)
						_bounces_total += 1; _contacts_total += 1
						hit_geom = true

			# 2b. Caster Knight AABB-Gated Shield OBB, Blade, Helm, Torso
			if not hit_geom and _ck_active and p0.x + reach >= _ck_min_x and p0.x - reach <= _ck_max_x and p0.z + reach >= _ck_min_z and p0.z - reach <= _ck_max_z and p0.y + reach >= _ck_min_y and p0.y - reach <= _ck_max_y:
				if _ck_shield_active:
					var sh_b := _ck_shield_bound + seg_max
					if p0.distance_squared_to(_ck_shield_pos) <= sh_b * sh_b:
						if _sweep_seg_vs_obb(p0, p, 0.02, _ck_shield_pos, _ck_shield_r, _ck_shield_u, _ck_shield_n, _ck_shield_half):
							var hn := _tmp_hit_n
							var vn := (v - _ck_vel).dot(hn)
							if vn < 0.0:
								v = v - 1.74 * vn * hn + _ck_vel * 0.25
							p = _tmp_hit_p + v * ((1.0 - _tmp_hit_t) * dt * 0.45)
							_s_hdr[i] = minf(6.8, _s_hdr[i] * 1.25)
							_bounces_total += 1; _contacts_total += 1
							hit_geom = true
				if not hit_geom:
					if _sweep_seg_vs_capsule(p0, p, 0.02, _ck_b0_sub, _ck_b1_sub, 0.08):
						var hn := _tmp_hit_n
						var vb := _ck_vbase.lerp(_ck_vtip, _tmp_hit_u)
						var vn := (v - vb).dot(hn)
						if vn < 0.0:
							v = v - 1.76 * vn * hn + vb * 0.45
						p = _tmp_hit_p
						_s_hdr[i] = minf(6.8, _s_hdr[i] * 1.24)
						_bounces_total += 1; _contacts_total += 1
						hit_geom = true
					elif _sweep_seg_vs_sphere(p0, p, 0.02, _ck_helm_pos, _ck_helm_rad):
						var hn := _tmp_hit_n
						var vn := (v - _ck_vel).dot(hn)
						if vn < 0.0:
							v = v - 1.68 * vn * hn + _ck_vel * 0.2
						p = _tmp_hit_p
						_s_hdr[i] = minf(6.5, _s_hdr[i] * 1.18)
						_bounces_total += 1; _contacts_total += 1
						hit_geom = true
					elif _sweep_seg_vs_capsule(p0, p, 0.02, c_cap_a, c_cap_b, _ck_rad + 0.02):
						var hn := _tmp_hit_n
						var vn := (v - _ck_vel).dot(hn)
						if vn < 0.0:
							v = v - 1.68 * vn * hn + _ck_vel * 0.2
						p = _tmp_hit_p
						_s_hdr[i] = minf(6.5, _s_hdr[i] * 1.18)
						_bounces_total += 1; _contacts_total += 1
						hit_geom = true

			# 2c..2e. Static Pillars, Braziers, Drums & Boxes (Combined L1 Radial Early-Out + Sorted Early-Break)
			if not hit_geom:
				var p_l1 := absf(p0.x) + absf(p0.z) + reach
				if p_l1 >= static_min_r:
					var p_r_reach := sqrt(p0.x * p0.x + p0.z * p0.z) + reach

					if cyl_n > 0 and p_r_reach >= cyl_min_r:
						for ci in cyl_n:
							if p_r_reach < _cyl_inner_r[ci]:
								break
							var cp: Vector3 = _cyl_pos[ci]
							var max_r := _cyl_max_r[ci] + reach
							var qdx := p0.x - cp.x
							var qdz := p0.z - cp.z
							if qdx * qdx + qdz * qdz > max_r * max_r:
								continue
							var hit_c := false
							var hit_bowl := false
							if _cyl_is_brazier[ci] != 0:
								var by := _cyl_bowl_y[ci]
								if _sweep_seg_vs_cylinder(p0, p, 0.02, cp.x, cp.z, by - 0.22, by + 0.28, _cyl_bowl_r[ci]):
									hit_c = true
									hit_bowl = true
							if not hit_c:
								if _sweep_seg_vs_cylinder(p0, p, 0.02, cp.x, cp.z, cp.y, cp.y + _cyl_h[ci], _cyl_rad[ci]):
									hit_c = true
							if hit_c:
								var hn := _tmp_hit_n
								var vn := v.dot(hn)
								if vn < 0.0:
									v -= 1.62 * vn * hn
								p = _tmp_hit_p
								_bounces_total += 1; _contacts_total += 1
								hit_geom = true
								if (hit_bowl or (_cyl_is_brazier[ci] != 0 and p.y >= _cyl_bowl_y[ci] - 0.35)) and kind == SPARK_NEEDLE:
									_spawn_brazier_embers(p, hn, is_stress)
								break

					if not hit_geom and drum_n > 0 and p_r_reach >= drum_min_r:
						for di in drum_n:
							if p_r_reach < _drum_inner_r[di]:
								break
							var db := _drum_bound_r[di] + reach
							if p0.distance_squared_to(_drum_mid[di]) > db * db:
								continue
							if _sweep_seg_vs_capsule(p0, p, 0.02, _drum_a[di], _drum_b[di], _drum_rad[di]):
								var hn := _tmp_hit_n
								var vn := v.dot(hn)
								if vn < 0.0:
									v -= 1.60 * vn * hn
								p = _tmp_hit_p
								_bounces_total += 1; _contacts_total += 1
								hit_geom = true
								break

					if not hit_geom and box_n > 0 and p_r_reach >= box_min_r:
						for bi in box_n:
							if p_r_reach < _box_inner_r[bi]:
								break
							var bb := _box_bound_r[bi] + reach
							if p0.distance_squared_to(_box_pos[bi]) > bb * bb:
								continue
							if _sweep_seg_vs_yaw_box(p0, p, 0.02, bi):
								var hn := _tmp_hit_n
								var vn := v.dot(hn)
								if vn < 0.0:
									v -= 1.60 * vn * hn
								p = _tmp_hit_p
								_bounces_total += 1; _contacts_total += 1
								break

		# 3. Outer Escape Safety Net (r = arena_radius - 0.8)
		var h2 := p.x * p.x + p.z * p.z
		if h2 > r_curb2:
			var hd := sqrt(h2)
			var nx := p.x / hd
			var nz := p.z / hd
			p.x = nx * r_curb
			p.z = nz * r_curb
			var vo := v.x * nx + v.z * nz
			if vo > 0.0:
				v.x -= 1.6 * vo * nx
				v.z -= 1.6 * vo * nz
				_contacts_total += 1

		if not p.is_finite() or not v.is_finite():
			s_act[i] = 0
			continue
		if p.y < _floor_y:
			p.y = _floor_y
		s_pos[i] = p
		s_vel[i] = v
		s_list[sn] = i
		sn += 1
	_active_s_n = sn


# ==============================================================================
# Subsystem 3: Real Geometric Weapon Contact Solver
# (blade-vs-blade, blade-vs-shield, blade-vs-armor, blade-vs-floor)
# ==============================================================================

func _step_weapon_contacts_substep() -> void:
	if not _ck_active and not _ek_active:
		return

	var steel_col := Color(1.0, 0.90, 0.52, 1.0)
	var parry_col := Color(1.0, 0.84, 0.36, 1.0)

	# 1. Blade-vs-Blade Clash (closest segment-segment distance < 0.14, rel speed > 1.8)
	if _ck_active and _ek_active and (_sim_time - _cd_blade_blade) >= WEAPON_CONTACT_COOLDOWN:
		var d2 := _closest_seg_seg(_ck_b0_sub, _ck_b1_sub, _ek_b0_sub, _ek_b1_sub)
		if d2 < 0.14 * 0.14:
			var vc := _ck_vbase.lerp(_ck_vtip, _tmp_seg_s)
			var ve := _ek_vbase.lerp(_ek_vtip, _tmp_seg_u)
			var v_rel := vc - ve
			if v_rel.length_squared() > 1.8 * 1.8:
				_cd_blade_blade = _sim_time
				_weapon_contacts_total += 1
				_contacts_total += 1
				var pt := (_tmp_seg_pa + _tmp_seg_pb) * 0.5
				var n_clash := (_ck_b1_sub - _ck_b0_sub).cross(_ek_b1_sub - _ek_b0_sub)
				if n_clash.length_squared() < 1e-5:
					n_clash = v_rel
				n_clash = n_clash.normalized() if n_clash.length_squared() > 1e-5 else Vector3.UP
				_spawn_spark_burst(pt, 12, 7.0, 17.5, (n_clash + Vector3(0.0, 0.35, 0.0)).normalized(), 1.15, SPARK_NEEDLE, steel_col, 5.8)
				_spawn_contact_mark(pt, n_clash, MARK_CLASH, 0.50, 0.24, steel_col, 5.5)

	# 2. Blade-vs-Shield OBB (Caster blade -> Enemy shield & Enemy blade -> Caster shield)
	if _ck_active and _ek_shield_active and (_sim_time - _cd_c_blade_shield) >= WEAPON_CONTACT_COOLDOWN:
		if _sweep_seg_vs_obb(_ck_b0_sub, _ck_b1_sub, 0.06, _ek_shield_pos, _ek_shield_r, _ek_shield_u, _ek_shield_n, _ek_shield_half):
			var v_blade := _ck_vbase.lerp(_ck_vtip, _tmp_hit_t) - _ek_vel
			if v_blade.length_squared() > 0.64:
				_cd_c_blade_shield = _sim_time
				_weapon_contacts_total += 1
				_contacts_total += 1
				var hp := _tmp_hit_p
				var hn := _tmp_hit_n
				_spawn_spark_burst(hp, 12, 6.5, 16.5, (hn + Vector3(0.0, 0.25, 0.0)).normalized(), 0.95, SPARK_NEEDLE, parry_col, 5.6)
				_spawn_contact_mark(hp, hn, MARK_SHIELD, 0.56, 0.28, parry_col, 5.4)

	if _ek_active and _ck_shield_active and (_sim_time - _cd_e_blade_shield) >= WEAPON_CONTACT_COOLDOWN:
		if _sweep_seg_vs_obb(_ek_b0_sub, _ek_b1_sub, 0.06, _ck_shield_pos, _ck_shield_r, _ck_shield_u, _ck_shield_n, _ck_shield_half):
			var v_blade := _ek_vbase.lerp(_ek_vtip, _tmp_hit_t) - _ck_vel
			if v_blade.length_squared() > 0.64:
				_cd_e_blade_shield = _sim_time
				_weapon_contacts_total += 1
				_contacts_total += 1
				var hp := _tmp_hit_p
				var hn := _tmp_hit_n
				_spawn_spark_burst(hp, 12, 6.5, 16.5, (hn + Vector3(0.0, 0.25, 0.0)).normalized(), 0.95, SPARK_NEEDLE, parry_col, 5.6)
				_spawn_contact_mark(hp, hn, MARK_SHIELD, 0.56, 0.28, parry_col, 5.4)

	# 3. Blade-vs-Armor (Torso Capsule + Helm Sphere)
	if _ck_active and _ek_active and (_sim_time - _cd_c_blade_armor) >= WEAPON_CONTACT_COOLDOWN:
		var e_lo := Vector3(_ek_pos.x, _ek_pos.y + _ek_rad, _ek_pos.z)
		var e_hi := Vector3(_ek_pos.x, maxf(e_lo.y + 0.05, _ek_pos.y + _ek_h - _ek_rad), _ek_pos.z)
		var hit_a := _sweep_seg_vs_sphere(_ck_b0_sub, _ck_b1_sub, 0.06, _ek_helm_pos, _ek_helm_rad)
		if not hit_a:
			hit_a = _sweep_seg_vs_capsule(_ck_b0_sub, _ck_b1_sub, 0.06, e_lo, e_hi, _ek_rad)
		if hit_a:
			var vb := _ck_vbase.lerp(_ck_vtip, _tmp_hit_t) - _ek_vel
			if vb.length_squared() > 1.44:
				_cd_c_blade_armor = _sim_time
				_weapon_contacts_total += 1
				_contacts_total += 1
				_spawn_spark_burst(_tmp_hit_p, 8, 5.5, 14.0, _tmp_hit_n, 0.9, SPARK_NEEDLE, steel_col, 4.9)
				_spawn_contact_mark(_tmp_hit_p, _tmp_hit_n, MARK_CHIP, 0.42, 0.24, steel_col, 4.6)

	if _ek_active and _ck_active and (_sim_time - _cd_e_blade_armor) >= WEAPON_CONTACT_COOLDOWN:
		var c_lo := Vector3(_ck_pos.x, _ck_pos.y + _ck_rad, _ck_pos.z)
		var c_hi := Vector3(_ck_pos.x, maxf(c_lo.y + 0.05, _ck_pos.y + _ck_h - _ck_rad), _ck_pos.z)
		var hit_a := _sweep_seg_vs_sphere(_ek_b0_sub, _ek_b1_sub, 0.06, _ck_helm_pos, _ck_helm_rad)
		if not hit_a:
			hit_a = _sweep_seg_vs_capsule(_ek_b0_sub, _ek_b1_sub, 0.06, c_lo, c_hi, _ck_rad)
		if hit_a:
			var vb := _ek_vbase.lerp(_ek_vtip, _tmp_hit_t) - _ck_vel
			if vb.length_squared() > 1.44:
				_cd_e_blade_armor = _sim_time
				_weapon_contacts_total += 1
				_contacts_total += 1
				_spawn_spark_burst(_tmp_hit_p, 8, 5.5, 14.0, _tmp_hit_n, 0.9, SPARK_NEEDLE, steel_col, 4.9)
				_spawn_contact_mark(_tmp_hit_p, _tmp_hit_n, MARK_CHIP, 0.42, 0.24, steel_col, 4.6)

	# 4. Blade-vs-Floor Scraping (y <= floor_y + 0.14 with lateral speed > 1.5)
	if _ck_active and (_sim_time - _cd_c_blade_floor) >= WEAPON_CONTACT_COOLDOWN:
		var low_is_tip := _ck_b1_sub.y <= _ck_b0_sub.y
		var low_p := _ck_b1_sub if low_is_tip else _ck_b0_sub
		if low_p.y <= _floor_y + 0.14:
			var low_v := _ck_vtip if low_is_tip else _ck_vbase
			var lat_spd2 := low_v.x * low_v.x + low_v.z * low_v.z
			if lat_spd2 > 1.5 * 1.5:
				_cd_c_blade_floor = _sim_time
				_weapon_contacts_total += 1
				_contacts_total += 1
				var fp := Vector3(low_p.x, _floor_y + 0.03, low_p.z)
				var trail_dir := (Vector3(-low_v.x, 0.0, -low_v.z).normalized() * 0.75 + Vector3(0.0, 0.65, 0.0)).normalized()
				_spawn_spark_burst(fp, 6, 4.0, 10.5, trail_dir, 0.65, SPARK_NEEDLE, steel_col, 4.6)
				_spawn_spark_burst(fp, 2, 1.2, 3.0, Vector3.UP, 1.0, SPARK_DUST, _dust_color, 1.1)
				_spawn_contact_mark(Vector3(low_p.x, _floor_y, low_p.z), Vector3.UP, MARK_FLOOR, 0.36, 0.26, steel_col, 3.8)

	if _ek_active and (_sim_time - _cd_e_blade_floor) >= WEAPON_CONTACT_COOLDOWN:
		var low_is_tip := _ek_b1_sub.y <= _ek_b0_sub.y
		var low_p := _ek_b1_sub if low_is_tip else _ek_b0_sub
		if low_p.y <= _floor_y + 0.14:
			var low_v := _ek_vtip if low_is_tip else _ek_vbase
			var lat_spd2 := low_v.x * low_v.x + low_v.z * low_v.z
			if lat_spd2 > 1.5 * 1.5:
				_cd_e_blade_floor = _sim_time
				_weapon_contacts_total += 1
				_contacts_total += 1
				var fp := Vector3(low_p.x, _floor_y + 0.03, low_p.z)
				var trail_dir := (Vector3(-low_v.x, 0.0, -low_v.z).normalized() * 0.75 + Vector3(0.0, 0.65, 0.0)).normalized()
				_spawn_spark_burst(fp, 6, 4.0, 10.5, trail_dir, 0.65, SPARK_NEEDLE, steel_col, 4.6)
				_spawn_spark_burst(fp, 2, 1.2, 3.0, Vector3.UP, 1.0, SPARK_DUST, _dust_color, 1.1)
				_spawn_contact_mark(Vector3(low_p.x, _floor_y, low_p.z), Vector3.UP, MARK_FLOOR, 0.36, 0.26, steel_col, 3.8)


# ==============================================================================
# Subsystem 4: Real-Time 3D Verlet Cloth-vs-Geometry Physics (2 Banners + Cloaks)
# ==============================================================================

func _step_cloth_substep(dt: float, t_fx: float, c_pos: Vector3, e_pos: Vector3, c_yaw: float, use_awake_list: bool = false) -> void:
	var dt2 := dt * dt
	var damp := 0.986
	var floor_min := _floor_y + 0.08
	var ry := _c_rest_y
	var st := _sim_time
	var st52 := st * 5.2
	var st41 := st * 4.1
	var st47 := st * 4.7

	var px := _c_px
	var py := _c_py
	var pz := _c_pz
	var prx := _c_prev_x
	var pry := _c_prev_y
	var prz := _c_prev_z
	var c_pos_arr := _c_pos

	# 1. Flat-Scalar Verlet Integration with gravity + twilight turbulence + live 3D force field
	#    (Precomputed per-row wave trig cuts 288 -> 36 trig calls, zero Vector3 allocations!)
	for bi in BANNER_COUNT:
		var base_idx := bi * BANNER_VERTS
		var anchor_x := _banner_anchors[bi].x
		var anchor_z := _banner_anchors[bi].z
		var f_top := _sample_force_field(Vector3(anchor_x, _floor_y + BANNER_TOP_Y - 0.4, anchor_z), t_fx, c_pos, e_pos, c_yaw)
		var f_mid := _sample_force_field(Vector3(anchor_x, _floor_y + BANNER_TOP_Y - 1.2, anchor_z), t_fx, c_pos, e_pos, c_yaw)
		var f_bot := _sample_force_field(Vector3(anchor_x, _floor_y + BANNER_TOP_Y - 2.1, anchor_z), t_fx, c_pos, e_pos, c_yaw)
		var b_phase := float(bi) * 2.1
		var fx_col_base := cos(st41 + anchor_x * 3.1) * 0.28

		for r in range(1, BANNER_ROWS):
			var v_frac := float(r) / float(BANNER_ROWS - 1)
			var f_band := f_top.lerp(f_mid, v_frac * 2.0) if v_frac < 0.5 else f_mid.lerp(f_bot, (v_frac - 0.5) * 2.0)
			var fbx := f_band.x * 1.42
			var fby := -9.8 + f_band.y * 1.42
			var fbz := f_band.z * 1.42
			var row_y := _floor_y + BANNER_TOP_Y - float(r) * ry
			var wave_x := 0.95 * sin(st52 + row_y * 2.8 + b_phase)
			var wave_z_s := sin(st47 + row_y * 2.4 - anchor_x * 1.9)
			var wave_z_c := cos(st47 + row_y * 2.4 - anchor_x * 1.9)
			var row_off := base_idx + r * BANNER_COLS
			for c in BANNER_COLS:
				var idx := row_off + c
				var cx := px[idx]; var cy := py[idx]; var cz := pz[idx]
				var vx := (cx - prx[idx]) * damp
				var vy := (cy - pry[idx]) * damp
				var vz := (cz - prz[idx]) * damp
				var vlen2 := vx * vx + vy * vy + vz * vz
				if vlen2 > 0.0324:
					var vs := 0.18 / sqrt(vlen2)
					vx *= vs; vy *= vs; vz *= vs
				var col_t := (float(c) - 2.5) * 0.38
				var fx := wave_x + col_t * 0.14
				var fy := fx_col_base * (1.0 - col_t * 0.25)
				var fz := 1.25 * (wave_z_c - col_t * 0.42 * wave_z_s)
				prx[idx] = cx; pry[idx] = cy; prz[idx] = cz
				px[idx] = cx + vx + (fbx + fx) * dt2
				var ny := cy + vy + (fby + fy) * dt2
				py[idx] = ny if ny >= floor_min else floor_min
				pz[idx] = cz + vz + (fbz + fz) * dt2

	# 2. Jakobsen Sqrt-Free Flat Scalar Constraint Relaxation (Web: 2x struct + 1x shear; Desktop: full 3x + bend)
	var pin_a := _c_pin_edge_a; var pin_b := _c_pin_edge_b
	var pin_r2 := _c_pin_edge_rest2; var pin_st := _c_pin_edge_stiff
	var free_a := _c_free_edge_a; var free_b := _c_free_edge_b
	var free_r2 := _c_free_edge_rest2; var free_hs := _c_free_edge_hstiff
	var shear_a := _c_shear_edge_a; var shear_b := _c_shear_edge_b
	var shear_r2 := _c_shear_edge_rest2; var shear_hs := _c_shear_edge_hstiff
	var bend_a := _c_bend_edge_a; var bend_b := _c_bend_edge_b
	var bend_r2 := _c_bend_edge_rest2; var bend_hs := _c_bend_edge_hstiff
	var pin_n := pin_a.size()
	var free_n := free_a.size()
	var shear_n := shear_a.size()
	var bend_n := bend_a.size()
	var n_iters := 2 if _is_web else CLOTH_ITERATIONS
	for it in n_iters:
		for ei in pin_n:
			var i0 := pin_a[ei]
			var i1 := pin_b[ei]
			var dx := px[i1] - px[i0]
			var dy := py[i1] - py[i0]
			var dz := pz[i1] - pz[i0]
			var d2 := dx * dx + dy * dy + dz * dz
			var r2 := pin_r2[ei]
			var diff := (d2 - r2) / (d2 + r2) * pin_st[ei]
			px[i1] -= dx * diff
			py[i1] -= dy * diff
			pz[i1] -= dz * diff
		for ei in free_n:
			var i0 := free_a[ei]
			var i1 := free_b[ei]
			var dx := px[i1] - px[i0]
			var dy := py[i1] - py[i0]
			var dz := pz[i1] - pz[i0]
			var d2 := dx * dx + dy * dy + dz * dz
			var r2 := free_r2[ei]
			var hdiff := (d2 - r2) / (d2 + r2) * free_hs[ei]
			var cx := dx * hdiff
			var cy := dy * hdiff
			var cz := dz * hdiff
			px[i0] += cx; py[i0] += cy; pz[i0] += cz
			px[i1] -= cx; py[i1] -= cy; pz[i1] -= cz
		if (not _is_web) or it == 0:
			for ei in shear_n:
				var i0 := shear_a[ei]
				var i1 := shear_b[ei]
				var dx := px[i1] - px[i0]
				var dy := py[i1] - py[i0]
				var dz := pz[i1] - pz[i0]
				var d2 := dx * dx + dy * dy + dz * dz
				var r2 := shear_r2[ei]
				var hdiff := (d2 - r2) / (d2 + r2) * shear_hs[ei]
				var cx := dx * hdiff
				var cy := dy * hdiff
				var cz := dz * hdiff
				px[i0] += cx; py[i0] += cy; pz[i0] += cz
				px[i1] -= cx; py[i1] -= cy; pz[i1] -= cz
		if (not _is_web) and it == 0:
			for ei in bend_n:
				var i0 := bend_a[ei]
				var i1 := bend_b[ei]
				var dx := px[i1] - px[i0]
				var dy := py[i1] - py[i0]
				var dz := pz[i1] - pz[i0]
				var d2 := dx * dx + dy * dy + dz * dz
				var r2 := bend_r2[ei]
				var hdiff := (d2 - r2) / (d2 + r2) * bend_hs[ei]
				var cx := dx * hdiff
				var cy := dy * hdiff
				var cz := dz * hdiff
				px[i0] += cx; py[i0] += cy; pz[i0] += cz
				px[i1] -= cx; py[i1] -= cy; pz[i1] -= cz

	# 3a. Single-pass fast flying debris striking either banner -> swept momentum ripple into cloth vertices!
	var b0x := _banner_anchors[0].x; var b0z := _banner_anchors[0].z
	var b1x := _banner_anchors[1].x; var b1z := _banner_anchors[1].z
	var y_lim := _floor_y + BANNER_TOP_Y + 0.5
	var deb_n := _awake_d_n if use_awake_list else MAX_DEBRIS
	var awk_l := _awake_d_list
	var d_act := _d_active
	var d_slp := _d_sleeping
	var d_pos := _d_pos
	var d_prev := _d_prev_pos
	var d_vel := _d_vel
	var d_rad := _d_rad
	for dk in deb_n:
		var di := awk_l[dk] if use_awake_list else dk
		if not use_awake_list and (d_act[di] == 0 or d_slp[di] != 0):
			continue
		var dp: Vector3 = d_pos[di]
		if dp.y > y_lim:
			continue
		var hit_bi := -1
		if absf(dp.x - b0x) <= 2.6 and absf(dp.z - b0z) <= 2.6:
			hit_bi = 0
		elif absf(dp.x - b1x) <= 2.6 and absf(dp.z - b1z) <= 2.6:
			hit_bi = 1
		if hit_bi < 0:
			continue
		var base_idx := hit_bi * BANNER_VERTS
		var dp0: Vector3 = d_prev[di]
		var dv: Vector3 = d_vel[di]
		var dv_len2 := dv.length_squared()
		var v_dir := dv / sqrt(dv_len2) if dv_len2 > 1e-4 else Vector3.ZERO
		var seg := dp - dp0
		var seg_len2 := seg.length_squared()
		var min_dr := d_rad[di] + 0.08
		var min_dr2 := min_dr * min_dr
		var hit_any := false
		for vi in range(BANNER_COLS, BANNER_VERTS):
			var idx := base_idx + vi
			var cp := Vector3(px[idx], py[idx], pz[idx])
			var t_s := clampf((cp - dp0).dot(seg) / seg_len2, 0.0, 1.0) if seg_len2 > 1e-8 else 1.0
			var closest_d := dp0 + seg * t_s
			var d := cp - closest_d
			var d2 := d.length_squared()
			if d2 < min_dr2:
				var dist := sqrt(d2)
				var n: Vector3
				if dv_len2 > 2.0:
					var n_raw := d / dist if dist > 1e-4 else v_dir
					if n_raw.dot(v_dir) < 0.35:
						n = (n_raw + v_dir * 1.35).normalized()
					else:
						n = n_raw
				else:
					n = d / dist if dist > 1e-4 else Vector3.BACK
				cp = dp + n * min_dr
				var imp_step := dv * (dt * 0.45)
				if imp_step.length_squared() > 0.0144:
					imp_step = imp_step.normalized() * 0.12
				px[idx] = cp.x; py[idx] = cp.y; pz[idx] = cp.z
				prx[idx] = cp.x - imp_step.x; pry[idx] = cp.y - imp_step.y; prz[idx] = cp.z - imp_step.z
				hit_any = true
		if hit_any:
			d_vel[di] = dv * 0.94
			_contacts_total += 1

	# 3b. Per-vertex collision vs own iron flagpole, pre-filtered nearby cylinders, knight capsules & floor friction
	#     Works directly on flat scalar px/py/pz and writes _c_pos ONCE at the end!
	for bi in BANNER_COUNT:
		var base_idx := bi * BANNER_VERTS
		var anchor_x := _banner_anchors[bi].x
		var anchor_y := _floor_y + BANNER_TOP_Y
		var anchor_z := _banner_anchors[bi].z
		var check_ck := _ck_active and absf(_ck_pos.x - anchor_x) < 4.5 and absf(_ck_pos.z - anchor_z) < 4.5
		var check_ek := _ek_active and absf(_ek_pos.x - anchor_x) < 4.5 and absf(_ek_pos.z - anchor_z) < 4.5
		var near_cyls: PackedInt32Array = _banner_near_cyls[bi] if bi < _banner_near_cyls.size() else PackedInt32Array()
		var near_cn := near_cyls.size()
		var byaw_sin := sin(_banner_yaws[bi])
		var byaw_cos := cos(_banner_yaws[bi])
		var ck_ylo := _ck_pos.y + _ck_rad
		var ck_yhi := maxf(ck_ylo + 0.05, _ck_pos.y + _ck_h - _ck_rad)
		var ck_kr := _ck_rad + 0.06
		var ck_kr2 := ck_kr * ck_kr
		var ek_ylo := _ek_pos.y + _ek_rad
		var ek_yhi := maxf(ek_ylo + 0.05, _ek_pos.y + _ek_h - _ek_rad)
		var ek_kr := _ek_rad + 0.06
		var ek_kr2 := ek_kr * ek_kr

		for vi in range(BANNER_COLS, BANNER_VERTS):
			var idx := base_idx + vi
			var x := px[idx]; var y := py[idx]; var z := pz[idx]
			if not (is_finite(x) and is_finite(y) and is_finite(z)):
				x = anchor_x; y = anchor_y - float(int(vi) / BANNER_COLS) * ry; z = anchor_z

			# Swept greatsword blade capsule clearance FIRST (before solid pole/pillar/knight constraints)
			if check_ck:
				var cb_ab := _ck_b1_sub - _ck_b0_sub
				var cb_ab2 := cb_ab.length_squared()
				if cb_ab2 > 1e-6:
					var tu := clampf(((x - _ck_b0_sub.x) * cb_ab.x + (y - _ck_b0_sub.y) * cb_ab.y + (z - _ck_b0_sub.z) * cb_ab.z) / cb_ab2, 0.0, 1.0)
					var qx := _ck_b0_sub.x + cb_ab.x * tu
					var qy := _ck_b0_sub.y + cb_ab.y * tu
					var qz := _ck_b0_sub.z + cb_ab.z * tu
					var bdx := x - qx; var bdy := y - qy; var bdz := z - qz
					var bd2 := bdx * bdx + bdy * bdy + bdz * bdz
					if bd2 < 0.0324: # (0.18m)^2 blade clearance
						if bd2 > 1e-8:
							var inv_bd := 0.18 / sqrt(bd2)
							x = qx + bdx * inv_bd; y = qy + bdy * inv_bd; z = qz + bdz * inv_bd
						else:
							y = qy + 0.18
						prx[idx] = lerpf(prx[idx], x, 0.72)
						pry[idx] = lerpf(pry[idx], y, 0.72)
						prz[idx] = lerpf(prz[idx], z, 0.72)
			if check_ek:
				var eb_ab := _ek_b1_sub - _ek_b0_sub
				var eb_ab2 := eb_ab.length_squared()
				if eb_ab2 > 1e-6:
					var tu := clampf(((x - _ek_b0_sub.x) * eb_ab.x + (y - _ek_b0_sub.y) * eb_ab.y + (z - _ek_b0_sub.z) * eb_ab.z) / eb_ab2, 0.0, 1.0)
					var qx := _ek_b0_sub.x + eb_ab.x * tu
					var qy := _ek_b0_sub.y + eb_ab.y * tu
					var qz := _ek_b0_sub.z + eb_ab.z * tu
					var bdx := x - qx; var bdy := y - qy; var bdz := z - qz
					var bd2 := bdx * bdx + bdy * bdy + bdz * bdz
					if bd2 < 0.0324:
						if bd2 > 1e-8:
							var inv_bd := 0.18 / sqrt(bd2)
							x = qx + bdx * inv_bd; y = qy + bdy * inv_bd; z = qz + bdz * inv_bd
						else:
							y = qy + 0.18
						prx[idx] = lerpf(prx[idx], x, 0.72)
						pry[idx] = lerpf(pry[idx], y, 0.72)
						prz[idx] = lerpf(prz[idx], z, 0.72)

			# Own iron flagpole (r = 0.068) & stone plinth at base (r = 0.46, y <= floor_y + 0.36)
			var pdx := x - anchor_x
			var pdz := z - anchor_z
			var pole_r := 0.46 if y < _floor_y + 0.36 else 0.068
			var pd2 := pdx * pdx + pdz * pdz
			if pd2 < pole_r * pole_r:
				var pd := sqrt(pd2)
				var pnx := pdx / pd if pd > 1e-4 else byaw_sin
				var pnz := pdz / pd if pd > 1e-4 else byaw_cos
				x = anchor_x + pnx * pole_r
				z = anchor_z + pnz * pole_r

			# Pre-filtered static pillars & braziers within banner reach (typically 0 in real arena!)
			for nci in near_cn:
				var ci := near_cyls[nci]
				var cyl_p: Vector3 = _cyl_pos[ci]
				var cr := _cyl_max_r[ci] + 0.06
				var cdx := x - cyl_p.x
				var cdz := z - cyl_p.z
				if absf(cdx) > cr or absf(cdz) > cr:
					continue
				if y <= cyl_p.y + _cyl_h[ci] + 0.06:
					var cd2 := cdx * cdx + cdz * cdz
					if cd2 < cr * cr:
						var cd := sqrt(cd2)
						var cnx := cdx / cd if cd > 1e-4 else 1.0
						var cnz := cdz / cd if cd > 1e-4 else 0.0
						x = cyl_p.x + cnx * cr
						z = cyl_p.z + cnz * cr

			# Active Caster & Enemy capsules sweeping past banners
			if check_ck:
				var cly := clampf(y, ck_ylo, ck_yhi)
				var kdx := x - _ck_pos.x; var kdy := y - cly; var kdz := z - _ck_pos.z
				var kd2 := kdx * kdx + kdy * kdy + kdz * kdz
				if kd2 < ck_kr2:
					var d := sqrt(kd2)
					var inv_d := ck_kr / d if d > 1e-4 else 0.0
					if inv_d > 0.0:
						x = _ck_pos.x + kdx * inv_d; y = cly + kdy * inv_d; z = _ck_pos.z + kdz * inv_d
					else:
						z = _ck_pos.z + ck_kr
					prx[idx] -= _ck_vel.x * (dt * 0.28)
					pry[idx] -= _ck_vel.y * (dt * 0.28)
					prz[idx] -= _ck_vel.z * (dt * 0.28)

			if check_ek:
				var cly := clampf(y, ek_ylo, ek_yhi)
				var kdx := x - _ek_pos.x; var kdy := y - cly; var kdz := z - _ek_pos.z
				var kd2 := kdx * kdx + kdy * kdy + kdz * kdz
				if kd2 < ek_kr2:
					var d := sqrt(kd2)
					var inv_d := ek_kr / d if d > 1e-4 else 0.0
					if inv_d > 0.0:
						x = _ek_pos.x + kdx * inv_d; y = cly + kdy * inv_d; z = _ek_pos.z + kdz * inv_d
					else:
						z = _ek_pos.z + ek_kr
					prx[idx] -= _ek_vel.x * (dt * 0.28)
					pry[idx] -= _ek_vel.y * (dt * 0.28)
					prz[idx] -= _ek_vel.z * (dt * 0.28)

			# Anchor-radius finite safety bound
			var off_x := x - anchor_x
			var off_y := y - anchor_y
			var off_z := z - anchor_z
			var off2 := off_x * off_x + off_y * off_y + off_z * off_z
			if off2 > 17.64:
				var s := 4.2 / sqrt(off2)
				x = anchor_x + off_x * s
				y = anchor_y + off_y * s
				z = anchor_z + off_z * s

			# Floor clamp + horizontal floor sliding friction
			if y <= floor_min + 0.01:
				y = floor_min
				prx[idx] = lerpf(prx[idx], x, 0.35)
				pry[idx] = maxf(floor_min, pry[idx])
				prz[idx] = lerpf(prz[idx], z, 0.35)

			px[idx] = x; py[idx] = y; pz[idx] = z
			c_pos_arr[idx] = Vector3(x, y, z)


# ==============================================================================
# Subsystem 4B: Contact Impact Flash / Ring Marks (Surface-Aligned MultiMesh)
# ==============================================================================

func _spawn_contact_mark(pos: Vector3, norm: Vector3, kind: int, rad: float, life: float, col: Color, hdr: float) -> void:
	if _is_bad_v3(pos) or _is_bad_v3(norm):
		return
	var slot := -1
	for k in MAX_CONTACT_MARKS:
		var cand := (_m_cursor + k) % MAX_CONTACT_MARKS
		if _m_active[cand] == 0:
			slot = cand
			break
	if slot < 0:
		slot = _m_cursor
	_m_cursor = (slot + 1) % MAX_CONTACT_MARKS

	var n := norm.normalized() if norm.length_squared() > 1e-6 else Vector3.UP
	var was_inactive := _m_active[slot] == 0
	_m_active[slot] = 1
	if was_inactive and _active_m_n < MAX_CONTACT_MARKS:
		_active_m_list[_active_m_n] = slot
		_active_m_n += 1
	_m_kind[slot] = kind
	_m_pos[slot] = Vector3(pos.x, maxf(pos.y, _floor_y), pos.z)
	_m_norm[slot] = n
	_m_age[slot] = 0.0
	_m_life[slot] = clampf(life, 0.14, 0.45)
	_m_rad[slot] = clampf(rad, 0.14, 1.45)
	_m_hdr[slot] = clampf(hdr, 1.0, 6.5)
	_m_seed[slot] = _randf()
	_m_cr[slot] = col.r
	_m_cg[slot] = col.g
	_m_cb[slot] = col.b


func _step_marks_substep(dt: float) -> void:
	var m_act := _m_active
	var m_age := _m_age
	var m_life := _m_life
	var m_list := _active_m_list
	var mn := 0
	for i in MAX_CONTACT_MARKS:
		if m_act[i] == 0:
			continue
		var age := m_age[i] + dt
		if age >= m_life[i]:
			m_act[i] = 0
		else:
			m_age[i] = age
			m_list[mn] = i
			mn += 1
	_active_m_n = mn


func _step_cloaks_substep(
	dt: float,
	t_fx: float,
	c_active: bool, c_pos: Vector3, c_vel: Vector3, c_yaw: float,
	e_active: bool, e_pos: Vector3, e_vel: Vector3, e_yaw: float
) -> void:
	var c_out := _step_one_cloak_chain(0, dt, t_fx, c_active, c_pos, c_vel, c_yaw, c_pos, e_pos, c_yaw)
	_caster_wind_gust = clampf(c_out.x, 0.0, 2.2)
	_caster_cloak_whip = clampf(c_out.y, -2.0, 2.0)

	var e_out := _step_one_cloak_chain(2, dt, t_fx, e_active, e_pos, e_vel, e_yaw, c_pos, e_pos, c_yaw)
	_enemy_wind_gust = clampf(e_out.x, 0.0, 2.2)
	_enemy_cloak_whip = clampf(e_out.y, -2.0, 2.0)


func _step_one_cloak_chain(
	base_i: int,
	dt: float,
	t_fx: float,
	active: bool,
	k_pos: Vector3,
	k_vel: Vector3,
	k_yaw: float,
	c_pos: Vector3,
	e_pos: Vector3,
	c_yaw: float
) -> Vector2:
	if not active:
		return Vector2.ZERO
	var fwd := Vector3(cos(k_yaw), 0.0, -sin(k_yaw))
	var right := Vector3(sin(k_yaw), 0.0, cos(k_yaw))
	var shoulder := k_pos + Vector3(0.0, 1.42, 0.0) - fwd * 0.16

	# Target rest points for the 2-chain cloak (mid-back & hem)
	var rest0 := shoulder + Vector3(0.0, -0.40, 0.0) - fwd * 0.08
	var rest1 := shoulder + Vector3(0.0, -0.84, 0.0) - fwd * 0.16

	var f_field := _sample_force_field(rest1, t_fx, c_pos, e_pos, c_yaw)
	# Inertial wind from knight movement + live 3D arena force field
	var aero := f_field * 0.65 - k_vel * 1.45

	var p0: Vector3 = _k_cloak_pos[base_i]
	var v0: Vector3 = _k_cloak_vel[base_i]
	var p1: Vector3 = _k_cloak_pos[base_i + 1]
	var v1: Vector3 = _k_cloak_vel[base_i + 1]

	# Snap if teleported between effects
	if p0.distance_squared_to(rest0) > 6.25:
		p0 = rest0; v0 = Vector3.ZERO
		p1 = rest1; v1 = Vector3.ZERO

	# Damped 2-node spring-chain integration
	var a0 := (rest0 - p0) * 62.0 - v0 * 9.5 + aero * 0.45
	v0 += a0 * dt
	p0 += v0 * dt
	var seg0 := p0 - shoulder
	if seg0.length() > 0.56:
		p0 = shoulder + seg0.normalized() * 0.56

	var target1 := p0 + Vector3(0.0, -0.44, 0.0) - fwd * 0.08
	var a1 := (target1 - p1) * 48.0 - v1 * 7.8 + aero * 0.95
	v1 += a1 * dt
	p1 += v1 * dt
	var seg1 := p1 - p0
	if seg1.length() > 0.58:
		p1 = p0 + seg1.normalized() * 0.58
	if p1.y < _floor_y + 0.08:
		p1.y = _floor_y + 0.08

	_k_cloak_pos[base_i] = p0
	_k_cloak_vel[base_i] = v0
	_k_cloak_pos[base_i + 1] = p1
	_k_cloak_vel[base_i + 1] = v1

	# Project hem deflection relative to rest into local gust (backward billow) & whip (lateral snap)
	var defl := p1 - rest1
	var back_billow := maxf(0.0, defl.dot(-fwd) * 2.6) + defl.length() * 0.85 + clampf(f_field.length() * 0.045, 0.0, 0.95)
	var lat_whip := defl.dot(right) * 3.4 + clampf(aero.dot(right) * 0.06, -0.8, 0.8)
	return Vector2(clampf(back_billow, 0.0, 2.2), clampf(lat_whip, -2.0, 2.0))


# ==============================================================================
# Subsystem 5: 6-DOF Second-Order Spring-Damper Camera Physics
# ==============================================================================

func _inject_camera_impulse(fwd: Vector3) -> void:
	var gain := clampf(0.35 + _fx_shake * 1.15, 0.25, 1.85)
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var sign_r := -1.0 if _randf() < 0.5 else 1.0

	match _field_kind:
		FIELD_CRATER:
			# Heavy downward slam -> camera punches down & forward then rebounds up
			_cam_pos_vel += Vector3(0.0, -2.25, 0.85) * gain
			_cam_look_vel += Vector3(0.0, -1.35, 0.0) * gain
			_cam_roll_vel += sign_r * 0.22 * gain
			_cam_fov_vel += 14.0 * gain
		FIELD_SHOCKWAVE:
			# Concussive blast kick backward + radial tilt + punchy FOV widen
			_cam_pos_vel += Vector3(_randf_range(-0.6, 0.6), -0.95, 2.15) * gain
			_cam_look_vel += Vector3(_randf_range(-0.4, 0.4), 0.55, 0.0) * gain
			_cam_roll_vel += sign_r * 0.28 * gain
			_cam_fov_vel += 18.5 * gain
		FIELD_SKY:
			# Colossal overhead meteor/lightning impact
			_cam_pos_vel += Vector3(0.0, -2.65, 1.25) * gain
			_cam_look_vel += Vector3(0.0, -1.60, 0.0) * gain
			_cam_roll_vel += sign_r * 0.24 * gain
			_cam_fov_vel += 16.5 * gain
		FIELD_CLASH:
			# Crisp steel parry/clash recoil along strike axis
			_cam_pos_vel += (-fwd * 1.15 + right * (0.75 * sign_r) + Vector3(0.0, 0.45, 0.0)) * gain
			_cam_look_vel += (right * (0.55 * sign_r)) * gain
			_cam_roll_vel += sign_r * 0.30 * gain
			_cam_fov_vel -= 12.0 * gain
		FIELD_VORTEX:
			# Gravity pull inward then snap
			_cam_pos_vel += Vector3(0.0, 0.55, -1.65) * gain
			_cam_look_vel += Vector3(0.0, 0.35, 0.0) * gain
			_cam_roll_vel += 0.22 * gain
			_cam_fov_vel -= 13.5 * gain
		FIELD_FROST:
			_cam_pos_vel += Vector3(0.0, -0.75, 1.45) * gain
			_cam_look_vel += Vector3(0.0, 0.30, 0.0) * gain
			_cam_roll_vel += sign_r * 0.18 * gain
			_cam_fov_vel += 12.0 * gain
		FIELD_DIRECTIONAL:
			_cam_pos_vel += (fwd * 0.95 + Vector3(0.0, -0.35, 0.55)) * gain
			_cam_look_vel += (fwd * 0.65) * gain
			_cam_roll_vel += sign_r * 0.16 * gain
			_cam_fov_vel += 9.0 * gain
		FIELD_CEREMONIAL:
			_cam_pos_vel += Vector3(0.0, 0.72, 0.35) * (gain * 0.65)
			_cam_look_vel += Vector3(0.0, 0.45, 0.0) * (gain * 0.65)
			_cam_fov_vel += 5.5 * (gain * 0.65)
		_:
			_cam_pos_vel += Vector3(0.0, -0.25, 0.20) * (gain * 0.35)


func _step_camera_spring(dt: float) -> void:
	# True second-order damped harmonic oscillator: a = -k * x - c * v
	const K_POS := 190.0
	const C_POS := 19.5
	var a_pos := -K_POS * _cam_pos - C_POS * _cam_pos_vel
	_cam_pos_vel += a_pos * dt
	_cam_pos += _cam_pos_vel * dt
	if _cam_pos.length_squared() > 0.32 * 0.32:
		_cam_pos = _cam_pos.normalized() * 0.32

	const K_LOOK := 210.0
	const C_LOOK := 21.0
	var a_look := -K_LOOK * _cam_look - C_LOOK * _cam_look_vel
	_cam_look_vel += a_look * dt
	_cam_look += _cam_look_vel * dt
	if _cam_look.length_squared() > 0.24 * 0.24:
		_cam_look = _cam_look.normalized() * 0.24

	const K_ROLL := 175.0
	const C_ROLL := 18.0
	var a_roll := -K_ROLL * _cam_roll - C_ROLL * _cam_roll_vel
	_cam_roll_vel += a_roll * dt
	_cam_roll = clampf(_cam_roll + _cam_roll_vel * dt, -0.035, 0.035)

	const K_FOV := 160.0
	const C_FOV := 17.5
	var a_fov := -K_FOV * _cam_fov - C_FOV * _cam_fov_vel
	_cam_fov_vel += a_fov * dt
	_cam_fov = clampf(_cam_fov + _cam_fov_vel * dt, -2.2, 2.2)

	if _is_bad_v3(_cam_pos) or _is_bad_v3(_cam_look) or _is_bad_f(_cam_roll) or _is_bad_f(_cam_fov):
		_zero_camera_spring()


# ==============================================================================
# GPU Packing & Dynamic Banner Mesh Update (Zero Leak, WebGL 2.0 + Metal 4.0)
# ==============================================================================

func _recount_active() -> void:
	var dc := 0
	var aw := 0
	for i in MAX_DEBRIS:
		if _d_active[i] != 0:
			_active_d_list[dc] = i
			dc += 1
			if _d_sleeping[i] == 0:
				_awake_d_list[aw] = i
				aw += 1
	var sc := 0
	for i in MAX_SPARKS:
		if _s_active[i] != 0:
			_active_s_list[sc] = i
			sc += 1
	var mc := 0
	for i in MAX_CONTACT_MARKS:
		if _m_active[i] != 0:
			_active_m_list[mc] = i
			mc += 1
	_active_d_n = dc
	_awake_d_n = aw
	_active_s_n = sc
	_active_m_n = mc
	_active_debris_count = dc
	_active_sparks_count = sc
	_active_marks_count = mc
	_debris_buf_dirty = true


func _upload_render_state(update_banners: bool = true) -> void:
	# 1. Pack active Rigid-Body Debris -> DebrisBatch MultiMesh buffer (dense active list, skip if all sleeping & unchanged)
	if _debris_mm != null and _debris_rid.is_valid():
		if _active_d_n > _debris_cap:
			_debris_cap = MAX_DEBRIS
			_debris_buf.resize(_debris_cap * INSTANCE_STRIDE)
			_debris_mm.instance_count = _debris_cap
			_debris_rid = _debris_mm.get_rid()
			_debris_buf_dirty = true
		var skip_debris := (_awake_d_n == 0) and (_prev_debris_cnt == _active_d_n) and (not _debris_buf_dirty)
		if not skip_debris:
			var cnt := 0
			var awk_cnt := 0
			if _active_d_n > 0:
				var dbuf := _debris_buf
				var d_list := _active_d_list
				var d_act := _d_active
				var d_slp := _d_sleeping
				var d_pos := _d_pos
				var d_scale := _d_scale
				var d_qx := _d_quat_x; var d_qy := _d_quat_y; var d_qz := _d_quat_z; var d_qw := _d_quat_w
				var d_amb := _d_ambient; var d_age := _d_age; var d_life := _d_life
				var d_cr := _d_cr; var d_cg := _d_cg; var d_cb := _d_cb
				var d_style := _d_style; var d_glow := _d_glow; var d_seed := _d_seed
				var pidx := _debris_packed_idx
				var dn := _active_d_n
				for di in dn:
					var i := d_list[di]
					if d_act[i] == 0:
						continue
					if cnt >= _debris_cap:
						_debris_cap = MAX_DEBRIS
						_debris_buf.resize(_debris_cap * INSTANCE_STRIDE)
						dbuf = _debris_buf
						_debris_mm.instance_count = _debris_cap
						_debris_rid = _debris_mm.get_rid()
					var p: Vector3 = d_pos[i]
					var sc: Vector3 = d_scale[i]
					var qx := d_qx[i]; var qy := d_qy[i]; var qz := d_qz[i]; var qw := d_qw[i]

					# Quaternion -> 3x3 rotation matrix columns scaled by sc
					var xx2 := 2.0 * qx * qx; var yy2 := 2.0 * qy * qy; var zz2 := 2.0 * qz * qz
					var xy2 := 2.0 * qx * qy; var xz2 := 2.0 * qx * qz; var yz2 := 2.0 * qy * qz
					var wx2 := 2.0 * qw * qx; var wy2 := 2.0 * qw * qy; var wz2 := 2.0 * qw * qz

					var alpha := 1.0
					var is_amb := d_amb[i] != 0
					if not is_amb:
						var lf := d_life[i]
						var life_frac := clampf(d_age[i] / (lf if lf > 0.01 else 0.01), 0.0, 1.0)
						if life_frac > 0.78:
							alpha = clampf((1.0 - life_frac) * (1.0 / 0.22), 0.0, 1.0)

					var o := cnt * INSTANCE_STRIDE
					dbuf[o + 0] = (1.0 - yy2 - zz2) * sc.x; dbuf[o + 1] = (xy2 - wz2) * sc.y; dbuf[o + 2] = (xz2 + wy2) * sc.z; dbuf[o + 3] = p.x
					dbuf[o + 4] = (xy2 + wz2) * sc.x; dbuf[o + 5] = (1.0 - xx2 - zz2) * sc.y; dbuf[o + 6] = (yz2 - wx2) * sc.z; dbuf[o + 7] = p.y
					dbuf[o + 8] = (xz2 - wy2) * sc.x; dbuf[o + 9] = (yz2 + wx2) * sc.y; dbuf[o + 10] = (1.0 - xx2 - yy2) * sc.z; dbuf[o + 11] = p.z
					dbuf[o + 12] = d_cr[i]
					dbuf[o + 13] = d_cg[i]
					dbuf[o + 14] = d_cb[i]
					dbuf[o + 15] = 0.25 if is_amb else 0.92
					dbuf[o + 16] = float(d_style[i])
					dbuf[o + 17] = d_glow[i]
					dbuf[o + 18] = alpha
					dbuf[o + 19] = d_seed[i]
					pidx[cnt] = i
					if d_slp[i] == 0:
						awk_cnt += 1
					cnt += 1

			_debris_awake_packed = awk_cnt
			_debris_buf_dirty = false
			if cnt > 0:
				RenderingServer.multimesh_set_buffer(_debris_rid, _debris_buf)
			if cnt != _prev_debris_cnt:
				_debris_mm.visible_instance_count = cnt
				_prev_debris_cnt = cnt

	# 2. Pack active Ricochet Sparks & Dust -> RicochetSparksBatch MultiMesh buffer (dense active list, scalar basis)
	if _sparks_mm != null and _sparks_rid.is_valid():
		if _active_s_n > _sparks_cap:
			_sparks_cap = MAX_SPARKS
			_sparks_buf.resize(_sparks_cap * INSTANCE_STRIDE)
			_sparks_mm.instance_count = _sparks_cap
			_sparks_rid = _sparks_mm.get_rid()
		var cnt := 0
		if _active_s_n > 0:
			var sbuf := _sparks_buf
			var s_list := _active_s_list
			var s_act := _s_active
			var s_pos := _s_pos
			var s_vel := _s_vel
			var s_kind := _s_kind
			var s_age := _s_age
			var s_life := _s_life
			var s_size := _s_size
			var s_cr := _s_cr; var s_cg := _s_cg; var s_cb := _s_cb
			var s_hdr := _s_hdr
			var spidx := _sparks_packed_idx
			var sn := _active_s_n
			for si in sn:
				var i := s_list[si]
				if s_act[i] == 0:
					continue
				if cnt >= _sparks_cap:
					_sparks_cap = MAX_SPARKS
					_sparks_buf.resize(_sparks_cap * INSTANCE_STRIDE)
					sbuf = _sparks_buf
					_sparks_mm.instance_count = _sparks_cap
					_sparks_rid = _sparks_mm.get_rid()
				var lf := s_life[i]
				var age_n := clampf(s_age[i] / (lf if lf > 0.01 else 0.01), 0.0, 1.0)
				var fade := (age_n * (1.0 / 0.06) if age_n < 0.06 else 1.0) * ((1.0 - age_n) * (1.0 / 0.45) if age_n > 0.55 else 1.0)
				if fade <= 0.005:
					continue

				var p: Vector3 = s_pos[i]
				var kind: int = s_kind[i]
				var sz: float = s_size[i]
				var o := cnt * INSTANCE_STRIDE

				if kind == SPARK_DUST:
					var s_d := sz * (0.65 + age_n * 1.15)
					sbuf[o + 0] = s_d; sbuf[o + 1] = 0.0; sbuf[o + 2] = 0.0; sbuf[o + 3] = p.x
					sbuf[o + 4] = 0.0; sbuf[o + 5] = s_d; sbuf[o + 6] = 0.0; sbuf[o + 7] = p.y
					sbuf[o + 8] = 0.0; sbuf[o + 9] = 0.0; sbuf[o + 10] = 1.0; sbuf[o + 11] = p.z
					sbuf[o + 12] = s_cr[i]
					sbuf[o + 13] = s_cg[i]
					sbuf[o + 14] = s_cb[i]
					sbuf[o + 15] = fade
					sbuf[o + 16] = age_n
					sbuf[o + 17] = 2.0
					sbuf[o + 18] = s_hdr[i]
					sbuf[o + 19] = 0.0
					spidx[cnt] = i
					cnt += 1
					continue

				var v: Vector3 = s_vel[i]
				var sx := sz
				var sy := sz
				var ux := 0.0; var uy := 1.0; var uz := 0.0
				var stretch_norm := 0.0

				if kind == SPARK_NEEDLE:
					var spd2 := v.x * v.x + v.y * v.y + v.z * v.z
					var spd := 0.0
					if spd2 > 0.0225:
						spd = sqrt(spd2)
						var inv_s := 1.0 / spd
						ux = v.x * inv_s; uy = v.y * inv_s; uz = v.z * inv_s
					var stretch := 1.0 + clampf(spd * 0.34, 0.0, 6.2)
					sx = sz * (1.0 - age_n * 0.35)
					sy = sz * stretch * (1.0 - age_n * 0.25)
					stretch_norm = clampf(spd * (1.0 / 14.0), 0.0, 1.0)
				else:
					var spd2 := v.x * v.x + v.y * v.y + v.z * v.z
					var spd := 0.0
					if spd2 > 0.0625:
						spd = sqrt(spd2)
						var inv_s := 1.0 / spd
						ux = v.x * inv_s; uy = v.y * inv_s; uz = v.z * inv_s
					sx = sz * (1.0 - age_n * 0.45)
					sy = sx * (1.0 + clampf(spd * 0.10, 0.0, 1.6))

				var vxx: float; var vxy: float; var vxz: float
				var vzx: float; var vzy: float; var vzz: float
				if absf(uy) <= 0.92:
					var inv_l := 1.0 / sqrt(ux * ux + uz * uz)
					vxx = uz * inv_l; vxy = 0.0; vxz = -ux * inv_l
					vzx = -vxz * uy
					vzy = vxz * ux - vxx * uz
					vzz = vxx * uy
				else:
					var inv_l := 1.0 / sqrt(uy * uy + uz * uz)
					vxx = 0.0; vxy = -uz * inv_l; vxz = uy * inv_l
					vzx = vxy * uz - vxz * uy
					vzy = vxz * ux
					vzz = -vxy * ux

				sbuf[o + 0] = vxx * sx; sbuf[o + 1] = ux * sy; sbuf[o + 2] = vzx; sbuf[o + 3] = p.x
				sbuf[o + 4] = vxy * sx; sbuf[o + 5] = uy * sy; sbuf[o + 6] = vzy; sbuf[o + 7] = p.y
				sbuf[o + 8] = vxz * sx; sbuf[o + 9] = uz * sy; sbuf[o + 10] = vzz; sbuf[o + 11] = p.z
				sbuf[o + 12] = s_cr[i]
				sbuf[o + 13] = s_cg[i]
				sbuf[o + 14] = s_cb[i]
				sbuf[o + 15] = fade
				sbuf[o + 16] = age_n
				sbuf[o + 17] = float(kind)
				sbuf[o + 18] = s_hdr[i]
				sbuf[o + 19] = stretch_norm
				spidx[cnt] = i
				cnt += 1

		if cnt > 0:
			RenderingServer.multimesh_set_buffer(_sparks_rid, _sparks_buf)
		if cnt != _prev_sparks_cnt:
			_sparks_mm.visible_instance_count = cnt
			_prev_sparks_cnt = cnt

	# 3. Pack active Surface-Aligned Contact Impact Flash/Ring Marks -> ContactImpactMarks (dense active list)
	if _marks_mm != null and _marks_rid.is_valid():
		if _active_m_n > _marks_cap:
			_marks_cap = MAX_CONTACT_MARKS
			_marks_buf.resize(_marks_cap * INSTANCE_STRIDE)
			_marks_mm.instance_count = _marks_cap
			_marks_rid = _marks_mm.get_rid()
		var cnt := 0
		if _active_m_n > 0:
			var mbuf := _marks_buf
			var m_list := _active_m_list
			var m_act := _m_active
			var m_age := _m_age; var m_life := _m_life
			var m_norm := _m_norm; var m_pos := _m_pos
			var m_rad := _m_rad; var m_kind := _m_kind; var m_hdr := _m_hdr; var m_seed := _m_seed
			var m_cr := _m_cr; var m_cg := _m_cg; var m_cb := _m_cb
			var mn := _active_m_n
			for mi in mn:
				var i := m_list[mi]
				if m_act[i] == 0:
					continue
				if cnt >= _marks_cap:
					_marks_cap = MAX_CONTACT_MARKS
					_marks_buf.resize(_marks_cap * INSTANCE_STRIDE)
					mbuf = _marks_buf
					_marks_mm.instance_count = _marks_cap
					_marks_rid = _marks_mm.get_rid()
				var lf := m_life[i]
				var age_n := clampf(m_age[i] / (lf if lf > 0.01 else 0.01), 0.0, 1.0)
				var fade := smoothstep(0.0, 0.08, age_n) * (1.0 - smoothstep(0.32, 1.0, age_n))
				if fade <= 0.004:
					continue
				var n: Vector3 = m_norm[i]
				var nx := n.x; var ny := n.y; var nz := n.z
				if nx * nx + ny * ny + nz * nz < 1e-6:
					nx = 0.0; ny = 1.0; nz = 0.0
				var txx: float; var txy: float; var txz: float
				var tyx: float; var tyy: float; var tyz: float
				if absf(ny) <= 0.92:
					var inv_l := 1.0 / sqrt(nx * nx + nz * nz)
					txx = nz * inv_l; txy = 0.0; txz = -nx * inv_l
					tyx = -txz * ny
					tyy = txz * nx - txx * nz
					tyz = txx * ny
				else:
					var inv_l := 1.0 / sqrt(ny * ny + nz * nz)
					txx = 0.0; txy = -nz * inv_l; txz = ny * inv_l
					tyx = txy * nz - txz * ny
					tyy = txz * nx
					tyz = -txy * nx
				var ease_grow := 1.0 - (1.0 - age_n) * (1.0 - age_n)
				var diam := m_rad[i] * 2.0 * (0.42 + 0.88 * ease_grow)
				var mp: Vector3 = m_pos[i]

				var m_lift := 0.024 + float(i & 31) * 0.00055
				var o := cnt * INSTANCE_STRIDE
				mbuf[o + 0] = txx * diam; mbuf[o + 1] = tyx * diam; mbuf[o + 2] = nx; mbuf[o + 3] = mp.x + nx * m_lift
				mbuf[o + 4] = txy * diam; mbuf[o + 5] = tyy * diam; mbuf[o + 6] = ny; mbuf[o + 7] = mp.y + ny * m_lift
				mbuf[o + 8] = txz * diam; mbuf[o + 9] = tyz * diam; mbuf[o + 10] = nz; mbuf[o + 11] = mp.z + nz * m_lift
				mbuf[o + 12] = m_cr[i]
				mbuf[o + 13] = m_cg[i]
				mbuf[o + 14] = m_cb[i]
				mbuf[o + 15] = fade
				mbuf[o + 16] = age_n
				mbuf[o + 17] = float(m_kind[i])
				mbuf[o + 18] = m_hdr[i]
				mbuf[o + 19] = m_seed[i]
				cnt += 1

		if cnt > 0:
			RenderingServer.multimesh_set_buffer(_marks_rid, _marks_buf)
		if cnt != _prev_marks_cnt:
			_marks_mm.visible_instance_count = cnt
			_prev_marks_cnt = cnt

	# 4. Update Merged Dynamic Verlet War Banner Mesh IN-PLACE (zero ArrayMesh reallocation / gl.bufferData churn!)
	if not update_banners:
		return
	_upload_banner_cloth()


func _upload_banner_cloth() -> void:
	if _banner_cloth_mesh == null or not _banner_cloth_rid.is_valid():
		return
	var px := _c_px
	var py := _c_py
	var pz := _c_pz
	if _banner_dynamic_ok:
		var ab := _banner_attr_bytes
		for bi in BANNER_COUNT:
			var base_idx := bi * BANNER_VERTS
			for r in BANNER_ROWS:
				var r_lo := base_idx + (r - 1 if r > 0 else 0) * BANNER_COLS
				var r_hi := base_idx + (r + 1 if r + 1 < BANNER_ROWS else BANNER_ROWS - 1) * BANNER_COLS
				var r_cur := base_idx + r * BANNER_COLS
				for c in BANNER_COLS:
					var c_lo := r_cur + (c - 1 if c > 0 else 0)
					var c_hi := r_cur + (c + 1 if c + 1 < BANNER_COLS else BANNER_COLS - 1)
					var dvx := px[r_hi + c] - px[r_lo + c]
					var dvy := py[r_hi + c] - py[r_lo + c]
					var dvz := pz[r_hi + c] - pz[r_lo + c]
					var dux := px[c_hi] - px[c_lo]
					var duy := py[c_hi] - py[c_lo]
					var duz := pz[c_hi] - pz[c_lo]
					var nx := dvy * duz - dvz * duy
					var ny := dvz * dux - dvx * duz
					var nz := dvx * duy - dvy * dux
					var l2 := nx * nx + ny * ny + nz * nz
					if l2 > 1e-8:
						var inv_l := 1.0 / sqrt(l2)
						nx *= inv_l; ny *= inv_l; nz *= inv_l
					else:
						nx = 0.0; ny = 0.0; nz = 1.0
					var bo := (r_cur + c) * 20
					ab.encode_float(bo + 8, nx)
					ab.encode_float(bo + 12, ny)
					ab.encode_float(bo + 16, nz)
		RenderingServer.mesh_surface_update_vertex_region(_banner_cloth_rid, 0, 0, _c_pos.to_byte_array())
		RenderingServer.mesh_surface_update_attribute_region(_banner_cloth_rid, 0, 0, ab)
	else:
		# Defensive fallback if backend surface stride differs
		var c0 := _banner_c0_init
		for bi in BANNER_COUNT:
			var base_idx := bi * BANNER_VERTS
			for r in BANNER_ROWS:
				var r_lo := base_idx + (r - 1 if r > 0 else 0) * BANNER_COLS
				var r_hi := base_idx + (r + 1 if r + 1 < BANNER_ROWS else BANNER_ROWS - 1) * BANNER_COLS
				var r_cur := base_idx + r * BANNER_COLS
				for c in BANNER_COLS:
					var c_lo := r_cur + (c - 1 if c > 0 else 0)
					var c_hi := r_cur + (c + 1 if c + 1 < BANNER_COLS else BANNER_COLS - 1)
					var dvx := px[r_hi + c] - px[r_lo + c]
					var dvy := py[r_hi + c] - py[r_lo + c]
					var dvz := pz[r_hi + c] - pz[r_lo + c]
					var dux := px[c_hi] - px[c_lo]
					var duy := py[c_hi] - py[c_lo]
					var duz := pz[c_hi] - pz[c_lo]
					var nx := dvy * duz - dvz * duy
					var ny := dvz * dux - dvx * duz
					var nz := dvx * duy - dvy * dux
					var l2 := nx * nx + ny * ny + nz * nz
					if l2 > 1e-8:
						var inv_l := 1.0 / sqrt(l2)
						nx *= inv_l; ny *= inv_l; nz *= inv_l
					else:
						nx = 0.0; ny = 0.0; nz = 1.0
					var co := (r_cur + c) * 3
					c0[co + 0] = nx; c0[co + 1] = ny; c0[co + 2] = nz
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _c_pos
		arrays[Mesh.ARRAY_TEX_UV] = _banner_uvs_all
		arrays[Mesh.ARRAY_CUSTOM0] = c0
		arrays[Mesh.ARRAY_INDEX] = _banner_indices_all
		var flags := Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		_banner_cloth_mesh.clear_surfaces()
		_banner_cloth_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)


# ==============================================================================
# Gothic Sanctuary War Banner Standards Builder (Merged ArrayMesh Hardware + Cloth)
# ==============================================================================

class _BannerMeshBatcher:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()

	func add_mesh(mesh: Mesh, xf: Transform3D) -> void:
		if mesh == null:
			return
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
			for k in vc:
				verts[base_v + k] = xf * v_in[k]
				norms[base_v + k] = (n_basis * n_in[k]).normalized() if has_n else Vector3.UP
				uvs[base_v + k] = uv_in[k] if has_uv else Vector2.ZERO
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

	func append_surface_to(am: ArrayMesh, mat: Material) -> void:
		if verts.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var s_idx := am.get_surface_count()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		am.surface_set_material(s_idx, mat)


func _build_banner_standards(noise_atlas: ImageTexture) -> void:
	_banner_meshes.clear()
	_banner_nodes.clear()

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.085, 0.088, 0.098)
	iron_mat.metallic = 0.84
	iron_mat.roughness = 0.36

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.64, 0.49, 0.21)
	gold_mat.metallic = 0.88
	gold_mat.roughness = 0.30

	var plinth_mat := StandardMaterial3D.new()
	plinth_mat.albedo_color = Color(0.11, 0.105, 0.102)
	plinth_mat.roughness = 0.86

	var banner_mat := _make_banner_material(noise_atlas)

	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 0.34
	plinth_mesh.bottom_radius = 0.44
	plinth_mesh.height = 0.30
	plinth_mesh.radial_segments = 8

	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.036
	pole_mesh.bottom_radius = 0.052
	pole_mesh.height = 4.10
	pole_mesh.radial_segments = 10

	var crossbar_mesh := CylinderMesh.new()
	crossbar_mesh.top_radius = 0.026
	crossbar_mesh.bottom_radius = 0.026
	crossbar_mesh.height = 1.38
	crossbar_mesh.radial_segments = 8

	var finial_mesh := CylinderMesh.new()
	finial_mesh.top_radius = 0.005
	finial_mesh.bottom_radius = 0.056
	finial_mesh.height = 0.44
	finial_mesh.radial_segments = 6

	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.045
	collar_mesh.outer_radius = 0.088
	collar_mesh.rings = 14
	collar_mesh.ring_segments = 6

	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.055
	cap_mesh.height = 0.11
	cap_mesh.radial_segments = 10
	cap_mesh.rings = 6

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.028
	ring_mesh.outer_radius = 0.044
	ring_mesh.rings = 10
	ring_mesh.ring_segments = 6

	# Merge all 22 static banner hardware parts across both banners by material into 2 named ArrayMesh nodes:
	# 1. WarBannerStandardsIron (poles + crossbars, casts crisp shadow on both Web & Desktop)
	# 2. WarBannerStandardsTrim (gold finials/collars/caps/rings + stone pedestals, shadow OFF on Web)
	var iron_batcher := _BannerMeshBatcher.new()
	var gold_batcher := _BannerMeshBatcher.new()
	var plinth_batcher := _BannerMeshBatcher.new()
	var rot_crossbar := Basis.from_euler(Vector3(0.0, 0.0, PI * 0.5))
	var rot_ring := Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0))

	for bi in BANNER_COUNT:
		var std_xf := Transform3D(
			Basis(Vector3.UP, _banner_yaws[bi]),
			Vector3(_banner_anchors[bi].x, _floor_y, _banner_anchors[bi].z)
		)
		plinth_batcher.add_mesh(plinth_mesh, std_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)))
		iron_batcher.add_mesh(pole_mesh, std_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.05, 0.0)))
		iron_batcher.add_mesh(crossbar_mesh, std_xf * Transform3D(rot_crossbar, Vector3(0.0, BANNER_TOP_Y + 0.04, 0.0)))
		gold_batcher.add_mesh(collar_mesh, std_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, BANNER_TOP_Y + 0.06, 0.0)))
		gold_batcher.add_mesh(finial_mesh, std_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.30, 0.0)))
		for side in [-1.0, 1.0]:
			gold_batcher.add_mesh(cap_mesh, std_xf * Transform3D(Basis.IDENTITY, Vector3(side * 0.70, BANNER_TOP_Y + 0.04, 0.0)))
		for ri in 4:
			var rx := lerpf(-BANNER_WIDTH * 0.46, BANNER_WIDTH * 0.46, float(ri) / 3.0)
			gold_batcher.add_mesh(ring_mesh, std_xf * Transform3D(rot_ring, Vector3(rx, BANNER_TOP_Y + 0.02, 0.0)))

	var iron_am := ArrayMesh.new()
	iron_batcher.append_surface_to(iron_am, iron_mat)
	var iron_mi := MeshInstance3D.new()
	iron_mi.name = "WarBannerStandardsIron"
	iron_mi.mesh = iron_am
	iron_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_root.add_child(iron_mi)

	var trim_am := ArrayMesh.new()
	gold_batcher.append_surface_to(trim_am, gold_mat)
	plinth_batcher.append_surface_to(trim_am, plinth_mat)
	var trim_mi := MeshInstance3D.new()
	trim_mi.name = "WarBannerStandardsTrim"
	trim_mi.mesh = trim_am
	trim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _is_web else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_root.add_child(trim_mi)

	# Single merged dynamic Verlet cloth ArrayMesh for both banners (1 draw call, in-place bufferSubData updates!)
	var cmesh := ArrayMesh.new()
	var init_arr := []
	init_arr.resize(Mesh.ARRAY_MAX)
	init_arr[Mesh.ARRAY_VERTEX] = _c_pos
	init_arr[Mesh.ARRAY_TEX_UV] = _banner_uvs_all
	init_arr[Mesh.ARRAY_CUSTOM0] = _banner_c0_init
	init_arr[Mesh.ARRAY_INDEX] = _banner_indices_all
	var dyn_flags := Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	cmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, init_arr, [], {}, dyn_flags)
	_banner_cloth_mesh = cmesh
	_banner_cloth_rid = cmesh.get_rid()

	var sd := RenderingServer.mesh_get_surface(_banner_cloth_rid, 0)
	var v_bytes: PackedByteArray = sd.get("vertex_data", PackedByteArray())
	var a_bytes: PackedByteArray = sd.get("attribute_data", PackedByteArray())
	if v_bytes.size() == TOTAL_CLOTH_VERTS * 12 and a_bytes.size() == TOTAL_CLOTH_VERTS * 20:
		_banner_attr_bytes = a_bytes.duplicate()
		_banner_dynamic_ok = true
	else:
		_banner_attr_bytes = PackedByteArray()
		_banner_dynamic_ok = false

	var cnode := MeshInstance3D.new()
	cnode.name = "WarBannerClothBatch"
	cnode.mesh = cmesh
	cnode.material_override = banner_mat
	cnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cnode.custom_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(18.0, 10.0, 16.0))
	_root.add_child(cnode)
	_banner_cloth_node = cnode
	_banner_meshes.append(cmesh)
	_banner_nodes.append(cnode)


# ==============================================================================
# Helper Math & Result Builders
# ==============================================================================

func _make_step_result() -> Dictionary:
	return {
		"cam_pos_offset": _cam_pos,
		"cam_look_offset": _cam_look,
		"cam_roll": _cam_roll,
		"cam_fov_kick": _cam_fov,
		"caster_cloak_whip": _caster_cloak_whip,
		"caster_wind_gust": _caster_wind_gust,
		"enemy_cloak_whip": _enemy_cloak_whip,
		"enemy_wind_gust": _enemy_wind_gust,
		"active_debris": _active_debris_count,
		"active_sparks": _active_sparks_count,
		"bounces_total": _bounces_total,
		"contacts_total": _contacts_total,
		"debris_pairs_total": _debris_pairs_total,
		"weapon_contacts_total": _weapon_contacts_total,
		"shatters_total": _shatters_total,
		"active_marks": _active_marks_count,
		"field_kind": _field_kind,
	}


static func _extract_knight_dict(src: Dictionary, k1: String, k2: String, fallback: Dictionary) -> Dictionary:
	if src.has(k1) and src[k1] is Dictionary:
		return src[k1]
	if src.has(k2) and src[k2] is Dictionary:
		return src[k2]
	return fallback


static func _quat_from_euler_xyz(rx: float, ry: float, rz: float) -> Quaternion:
	var cx := cos(rx * 0.5); var sx := sin(rx * 0.5)
	var cy := cos(ry * 0.5); var sy := sin(ry * 0.5)
	var cz := cos(rz * 0.5); var sz := sin(rz * 0.5)
	return Quaternion(
		sx * cy * cz - cx * sy * sz,
		cx * sy * cz + sx * cy * sz,
		cx * cy * sz - sx * sy * cz,
		cx * cy * cz + sx * sy * sz
	).normalized()


# ==============================================================================
# Bespoke Elden Ring Shaders (WebGL 2.0 + Metal 4.0 Safe)
# ==============================================================================

static func _build_fractured_rock_mesh() -> ArrayMesh:
	# Sculpted irregular chiseled basalt boulder / angular masonry shard (flat-shaded crisp facets, CW outward)
	# Built from a perturbed icosahedron with faceted split vertices so rock chunks read unmistakably as stone slabs.
	var phi := 1.61803398875
	var raw_pts: Array[Vector3] = [
		Vector3(-1.0,  phi,  0.0), Vector3( 1.0,  phi,  0.0), Vector3(-1.0, -phi,  0.0), Vector3( 1.0, -phi,  0.0),
		Vector3( 0.0, -1.0,  phi), Vector3( 0.0,  1.0,  phi), Vector3( 0.0, -1.0, -phi), Vector3( 0.0,  1.0, -phi),
		Vector3( phi,  0.0, -1.0), Vector3( phi,  0.0,  1.0), Vector3(-phi,  0.0, -1.0), Vector3(-phi,  0.0,  1.0),
	]
	# Chisel asymmetry (angular fractured stone slab silhouette, unit-ish radius ~0.55)
	var radii: Array[float] = [0.56, 0.48, 0.44, 0.54, 0.58, 0.50, 0.46, 0.57, 0.53, 0.45, 0.55, 0.49]
	var pts: Array[Vector3] = []
	pts.resize(raw_pts.size())
	for i in raw_pts.size():
		var p := raw_pts[i].normalized() * radii[i]
		# Slightly flatten bottom & shear top for authentic fractured masonry slab look
		p.y *= 0.78
		p.x *= 1.12
		pts[i] = p

	var faces: Array[int] = [
		0, 11, 5,   0, 5, 1,    0, 1, 7,    0, 7, 10,   0, 10, 11,
		1, 5, 9,    5, 11, 4,   11, 10, 2,  10, 7, 6,   7, 1, 8,
		3, 9, 4,    3, 4, 2,    3, 2, 6,    3, 6, 8,    3, 8, 9,
		4, 9, 5,    2, 4, 11,   6, 2, 10,   8, 6, 7,    9, 8, 1,
	]

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idxs := PackedInt32Array()
	var vi := 0

	for fi in range(0, faces.size(), 3):
		var a := pts[faces[fi]]
		var b := pts[faces[fi + 1]]
		var c := pts[faces[fi + 2]]
		# Ensure outward CW winding for Godot front-face culling (normal = (c - a) x (b - a) points outward)
		var n := (c - a).cross(b - a)
		var center := (a + b + c) * (1.0 / 3.0)
		if n.dot(center) < 0.0:
			var tmp := b
			b = c
			c = tmp
			n = (c - a).cross(b - a)
		n = n.normalized() if n.length_squared() > 1e-8 else Vector3.UP

		verts.append(a); verts.append(b); verts.append(c)
		norms.append(n); norms.append(n); norms.append(n)
		# Tri-planar-ish face UVs for seamless Voronoi magma cracks
		uvs.append(Vector2(a.x + a.z, a.y + a.x) * 0.85 + Vector2(0.5, 0.5))
		uvs.append(Vector2(b.x + b.z, b.y + b.x) * 0.85 + Vector2(0.5, 0.5))
		uvs.append(Vector2(c.x + c.z, c.y + c.x) * 0.85 + Vector2(0.5, 0.5))
		idxs.append(vi); idxs.append(vi + 1); idxs.append(vi + 2)
		vi += 3

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _make_debris_material(atlas: ImageTexture) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _SHADER_DEBRIS
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("noise_atlas", atlas)
	return mat


func _make_spark_material(atlas: ImageTexture) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _SHADER_RICOCHET_SPARK
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = 6
	mat.set_shader_parameter("noise_atlas", atlas)
	return mat


func _make_banner_material(atlas: ImageTexture) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _SHADER_BANNER_CLOTH
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("noise_atlas", atlas)
	return mat


func _make_contact_mark_material(atlas: ImageTexture) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _SHADER_CONTACT_MARK
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = 7
	mat.set_shader_parameter("noise_atlas", atlas)
	return mat


# Shader 1: Fractured Basalt / Magma-Seam / Glacial Ice / Dark-Iron / Glintstone / Gold / Obsidian Debris
const _SHADER_DEBRIS := """
shader_type spatial;
render_mode cull_back, unshaded, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;
varying vec3 v_world_n;
varying vec3 v_local_p;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
	v_local_p = VERTEX;
	vec3 wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_world_n = length(wn) > 1e-4 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	int style = int(floor(v_custom.x + 0.5));
	float glow = max(v_custom.y, 0.0);
	float alpha = clamp(v_custom.z, 0.0, 1.0);
	float seed = v_custom.w;

	vec2 uv_off = vec2(seed * 3.17, seed * 5.43);
	vec2 rock_uv = UV * vec2(1.5, 1.9) + v_local_p.xz * 0.72 + uv_off;
	vec4 ns = texture(noise_atlas, rock_uv);

	// Smooth ash-ember dissolution in final lifetime window
	float dissolve_edge = 0.0;
	if (alpha < 0.98) {
		float cut = 1.0 - alpha;
		float d = ns.r * 0.68 + ns.a * 0.32;
		if (d < cut) {
			discard;
		}
		dissolve_edge = smoothstep(cut + 0.16, cut, d);
	}

	// Micro-facet normal perturbation from Voronoi fracture channel (.g)
	vec3 base_n = length(v_world_n) > 1e-4 ? normalize(v_world_n) : vec3(0.0, 1.0, 0.0);
	vec3 ref_u = abs(base_n.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 t_raw = cross(ref_u, base_n);
	vec3 tang = length(t_raw) > 1e-4 ? normalize(t_raw) : vec3(1.0, 0.0, 0.0);
	vec3 bitang = cross(base_n, tang);

	float gx = texture(noise_atlas, rock_uv + vec2(0.02, 0.0)).g;
	float gy = texture(noise_atlas, rock_uv + vec2(0.0, 0.02)).g;
	vec2 vgrad = clamp(vec2(ns.g - gx, ns.g - gy) * 9.5, vec2(-0.7), vec2(0.7));
	vec3 n_pert = base_n + (tang * vgrad.x + bitang * vgrad.y) * 0.34;
	vec3 nrm = length(n_pert) > 1e-4 ? normalize(n_pert) : base_n;

	vec3 n_view = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_view = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(n_view, v_view)), 0.0, 1.0);
	float fresnel = pow(max(0.0, 1.0 - ndv), 2.6);

	vec3 vw_raw = (INV_VIEW_MATRIX * vec4(v_view, 0.0)).xyz;
	vec3 view_w = length(vw_raw) > 1e-4 ? normalize(vw_raw) : vec3(0.0, 0.0, 1.0);
	vec3 key_dir = normalize(vec3(0.44, 0.80, 0.38));
	vec3 fill_dir = normalize(vec3(-0.62, 0.24, -0.74));
	float ndl = max(dot(nrm, key_dir), 0.0);
	float fill = max(dot(nrm, fill_dir), 0.0);
	vec3 hv_raw = key_dir + view_w;
	vec3 half_v = length(hv_raw) > 1e-4 ? normalize(hv_raw) : key_dir;
	float spec = pow(max(dot(nrm, half_v), 0.0), 42.0);

	float seam = smoothstep(0.18, 0.022, ns.g);
	float deep_seam = smoothstep(0.10, 0.010, ns.g);
	vec3 seam_tint = pow(max(v_color.rgb, vec3(0.02)), vec3(2.0));
	float grit = 0.72 + 0.42 * ns.a;

	vec3 col;
	if (style == 1) {
		// Glacial sapphire-white faceted ice shard
		vec3 ice_body = mix(vec3(0.16, 0.36, 0.56), vec3(0.68, 0.90, 1.0), 0.35 + 0.55 * ndl + 0.25 * ns.r);
		vec3 rim = vec3(0.84, 0.97, 1.0) * (fresnel * 1.45 + spec * 1.65);
		vec3 crack_glow = mix(seam_tint, vec3(0.95, 0.99, 1.0), 0.55) * seam * (0.45 + glow * 0.52);
		col = ice_body * (0.55 + 0.55 * ndl + 0.25 * fill) + rim + crack_glow;
	} else if (style == 2) {
		// Hammered dark-iron splinter / glowing slag chunk
		vec3 iron = vec3(0.075, 0.078, 0.088) * (0.45 + 1.15 * ndl + 0.35 * fill) * grit;
		vec3 edge_heat = mix(seam_tint, vec3(1.0, 0.92, 0.72), deep_seam * 0.65) * (seam * glow * 0.85 + fresnel * glow * 0.38);
		col = iron + vec3(0.55, 0.58, 0.66) * spec * 1.15 + edge_heat;
	} else if (style == 3) {
		// Glowing Glintstone / Carian arcane rune crystal
		vec3 stone = vec3(0.05, 0.08, 0.16) * (0.45 + 0.95 * ndl + 0.35 * fill) * grit;
		vec3 rune_glow = mix(seam_tint, vec3(0.92, 0.98, 1.0), deep_seam * 0.55) * (seam * (0.65 + glow * 0.95) + fresnel * (0.55 + glow * 0.45));
		col = stone + rune_glow + seam_tint * spec * 0.9;
	} else if (style == 4) {
		// Tarnished Leyndell gold & gilded stone shard
		vec3 gold_stone = mix(vec3(0.14, 0.11, 0.07), vec3(0.56, 0.42, 0.16), 0.38 + 0.52 * ns.r) * (0.42 + 1.05 * ndl + 0.28 * fill);
		vec3 holy_vein = mix(seam_tint, vec3(1.0, 0.98, 0.86), deep_seam * 0.6) * (seam * (0.55 + glow * 0.85) + fresnel * (0.40 + glow * 0.35));
		col = gold_stone + vec3(1.0, 0.88, 0.55) * spec * 1.15 + holy_vein;
	} else if (style == 5) {
		// Abyssal obsidian with violet/crimson event-horizon fissures
		vec3 obs = vec3(0.015, 0.012, 0.026) * (0.5 + 0.8 * ndl) + vec3(0.18, 0.10, 0.28) * spec * 1.1;
		vec3 rift = mix(seam_tint, vec3(1.0, 0.90, 0.96), deep_seam * 0.55) * (seam * (0.75 + glow * 1.05) + fresnel * (0.65 + glow * 0.50));
		col = obs + rift;
	} else {
		// Style 0: Deep weathered Leyndell volcanic basalt slab with fiery recessed magma veins
		float shade = (0.14 + 0.64 * ndl + 0.16 * fill) * (0.62 + 0.48 * ns.r) * grit;
		vec3 basalt = vec3(0.088, 0.080, 0.074) * shade + vec3(0.20, 0.17, 0.14) * spec * 0.52;
		vec3 magma = mix(seam_tint, vec3(1.0, 0.90, 0.56), deep_seam * 0.72) * seam * glow * 1.45;
		vec3 warm_rim = vec3(0.28, 0.19, 0.12) * fresnel * (0.32 + glow * 0.34);
		col = basalt + magma + warm_rim;
	}

	col += mix(seam_tint, vec3(1.0, 0.92, 0.72), 0.45) * dissolve_edge * (1.2 + glow * 0.5);
	ALBEDO = clamp(col, vec3(0.0), vec3(8.0));
}
"""


# Shader 2: Camera-Billboarded & Velocity-Stretched Additive Ricochet Sparks & Impact Dust
const _SHADER_RICOCHET_SPARK := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	vec3 bx = MODEL_MATRIX[0].xyz;
	vec3 by = MODEL_MATRIX[1].xyz;
	vec3 bz = MODEL_MATRIX[2].xyz;
	float sx = length(bx);
	float sy = length(by);
	float sz = max(length(bz), 0.001);

	vec2 up2 = vec2(0.0, 1.0);
	vec2 right2 = vec2(1.0, 0.0);
	vec2 vy = (VIEW_MATRIX * vec4(by, 0.0)).xy;
	float lvy = length(vy);
	if (lvy > 0.0005) {
		up2 = vy / lvy;
		right2 = vec2(up2.y, -up2.x);
	}

	vec3 cam_r = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u = INV_VIEW_MATRIX[1].xyz;
	vec3 cam_f = INV_VIEW_MATRIX[2].xyz;
	vec3 wr = (cam_r * right2.x + cam_u * right2.y) * sx;
	vec3 wu = (cam_r * up2.x + cam_u * up2.y) * sy;
	vec3 wf = cam_f * sz;

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(wr, 0.0),
		vec4(wu, 0.0),
		vec4(wf, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = clamp(v_custom.x, 0.0, 1.0);
	int kind = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.35);
	float stretch = clamp(v_custom.w, 0.0, 1.0);

	float mask = 0.0;
	float hot = 0.0;

	if (kind == 2) {
		// Floor-impact basalt dust / frost mist puff
		float n = texture(noise_atlas, UV * 1.15 + vec2(age * 0.35, -age * 0.28)).r;
		float rad_m = exp(-r * r * 3.8) * smoothstep(1.0, 0.25, r);
		mask = rad_m * (0.48 + 0.65 * n) * 0.42;
		hot = 0.05;
	} else if (kind == 1) {
		// Glowing ember mote with subtle pinpoint cross-flare
		float core = exp(-r * r * 24.0) * 1.35;
		float halo = exp(-r * r * 4.8) * 0.36;
		float cross_g = (exp(-abs(p.x) * 24.0) * exp(-abs(p.y) * 5.0) + exp(-abs(p.y) * 24.0) * exp(-abs(p.x) * 5.0)) * 0.42;
		mask = (core + halo + cross_g) * smoothstep(1.0, 0.72, r);
		hot = clamp(core * 0.95, 0.0, 1.0);
	} else {
		// Kind 0: High-velocity ricochet spark streak with white-hot leading head & tapered tail
		float taper = smoothstep(-1.0, -0.05, p.y) * smoothstep(1.0, 0.25, p.y);
		float sharp_x = mix(34.0, 14.0, smoothstep(-0.85, 0.45, p.y));
		float core_x = exp(-p.x * p.x * sharp_x);
		float halo_x = exp(-p.x * p.x * 7.5);
		float dy_head = p.y - 0.34;
		float head = exp(-(p.x * p.x * 26.0 + dy_head * dy_head * 12.0));
		mask = (core_x * 1.35 + halo_x * 0.34 + head * 1.15) * taper;
		hot = clamp(head * 1.1 + core_x * (0.55 + 0.45 * stretch), 0.0, 1.0);
	}

	float a = clamp(mask * v_color.a, 0.0, 1.0);
	if (a < 0.004) {
		discard;
	}

	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 incand = vec3(1.0, 0.97, 0.88);
	vec3 col = mix(lin_rgb, incand, pow(hot, 2.2) * 0.72) * (0.45 + log2(1.0 + hdr) * 0.62);
	ALBEDO = col * a;
	ALPHA = a;
}
"""


# Shader 3: Tattered Elden Ring Crimson-and-Gold Gothic Sanctuary War Banner Cloth
const _SHADER_BANNER_CLOTH := """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

void vertex() {
	NORMAL = CUSTOM0.xyz;
}

void fragment() {
	vec2 uv = UV;
	float ux = abs(uv.x - 0.5) * 2.0; // 0 at centerline, 1 at side edges
	vec4 weave = texture(noise_atlas, uv * vec2(8.0, 16.0));
	vec4 grime = texture(noise_atlas, uv * vec2(2.2, 3.6) + vec2(0.19, 0.37));

	// Battle-frayed swallowtail hem cutout (opaque depth via alpha scissor, zero sort glitches)
	float swallowtail = (1.0 - ux) * 0.125;
	float tatter = (weave.a - 0.5) * 0.055 + sin(uv.x * 38.0) * 0.014;
	float hem_cut = 0.96 - swallowtail + tatter;
	float edge_fray = smoothstep(0.955, 1.0, ux) * (0.35 + 0.65 * weave.a);
	float alpha_mask = (uv.y < hem_cut && edge_fray < 0.62) ? 1.0 : 0.0;

	// Deep weathered royal crimson woven sanctuary linen
	float fabric_grain = 0.84 + 0.24 * weave.a;
	float weathering = 0.72 + 0.36 * grime.r - smoothstep(0.55, 0.96, uv.y) * 0.26;
	vec3 crimson = vec3(0.30, 0.048, 0.058) * fabric_grain * weathering;

	// Tarnished antique gold side border trim + upper heraldic frieze
	float border_outer = smoothstep(0.82, 0.85, ux) * smoothstep(0.96, 0.93, ux);
	float border_inner = smoothstep(0.73, 0.755, ux) * smoothstep(0.785, 0.76, ux);
	float top_band = smoothstep(0.04, 0.06, uv.y) * smoothstep(0.11, 0.09, uv.y) * smoothstep(0.86, 0.80, ux);

	// Central Elden-style Gothic Golden Ring & Twin-Lance Heraldic Crest
	vec2 ep = vec2((uv.x - 0.5) * 1.0, (uv.y - 0.39) * 2.15);
	float er = length(ep);
	float crest_ring1 = smoothstep(0.024, 0.008, abs(er - 0.22));
	float crest_ring2 = smoothstep(0.018, 0.006, abs(er - 0.145));
	float crest_lance = smoothstep(0.022, 0.008, abs(ep.x)) * smoothstep(0.42, 0.34, abs(ep.y));
	float crest_cross = smoothstep(0.018, 0.006, abs(ep.y + 0.05)) * smoothstep(0.28, 0.22, abs(ep.x));
	float lower_chevron = smoothstep(0.020, 0.007, abs((uv.y - 0.66) - ux * 0.16)) * smoothstep(0.76, 0.70, ux);
	float gold_mask = clamp(
		border_outer + border_inner * 0.85 + top_band * 0.9
		+ (crest_ring1 + crest_ring2 * 0.85 + crest_lance * 0.95 + crest_cross * 0.90 + lower_chevron * 0.85) * 0.95,
		0.0, 1.0
	);

	vec3 tarnished_gold = vec3(0.68, 0.52, 0.21) * (0.76 + 0.38 * grime.r);
	vec3 col = mix(crimson, tarnished_gold, gold_mask);

	// Subtle backlit golden Erdtree rim sheen on curved cloth folds
	vec3 nn = length(NORMAL) > 1e-4 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 vv = length(VIEW) > 1e-4 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndv = clamp(abs(dot(nn, vv)), 0.0, 1.0);
	float rim = pow(max(0.0, 1.0 - ndv), 2.4);

	ALBEDO = col;
	METALLIC = mix(0.04, 0.78, gold_mask);
	ROUGHNESS = mix(0.88, 0.34, gold_mask);
	EMISSION = mix(vec3(0.07, 0.022, 0.015), vec3(0.18, 0.12, 0.04), gold_mask) * (0.28 + rim * 0.85);
	ALPHA = alpha_mask;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""


# Shader 4: Surface-Aligned Additive Contact Impact Flash, Parry Flare & Blade Clash Star
const _SHADER_CONTACT_MARK := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = clamp(v_custom.x, 0.0, 1.0);
	int kind = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);
	float seed = v_custom.w;

	float ang = atan(p.y, p.x) + seed * 6.283185;
	float n_val = texture(noise_atlas, UV * 1.4 + vec2(seed * 2.13, age * 0.45)).r;
	float edge_fade = smoothstep(1.0, 0.68, r);
	float mask = 0.0;
	float hot = 0.0;

	if (kind == 0) {
		// Floor impact shock ring + fractured radial rim
		float ring_r = mix(0.28, 0.78, age);
		float ring = exp(-pow((r - ring_r) * 11.0, 2.0)) * (0.72 + 0.45 * n_val);
		float core = exp(-r * r * 18.0) * (1.0 - age) * 0.95;
		mask = (ring * 1.15 + core) * edge_fade;
		hot = clamp(core * 0.9 + ring * 0.45, 0.0, 1.0);
	} else if (kind == 1) {
		// Shield parry flare: crisp golden-steel specular ring + cross glint
		float ring_r = mix(0.22, 0.72, age);
		float ring = exp(-pow((r - ring_r) * 14.0, 2.0)) * 1.35;
		float flare_h = exp(-abs(p.y) * 26.0) * exp(-abs(p.x) * 3.8);
		float flare_v = exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 5.2);
		float core = exp(-r * r * 22.0) * 1.6;
		mask = (ring + core + (flare_h + flare_v) * 0.85) * edge_fade;
		hot = clamp(core + (flare_h + flare_v) * 0.6, 0.0, 1.0);
	} else if (kind == 2) {
		// Blade clash incandescent 4-point star + tight shock halo
		float ca = abs(cos(ang * 2.0));
		float rays = pow(ca, 10.0) * exp(-r * 3.0) * 1.5;
		float ring = exp(-pow((r - mix(0.18, 0.68, age)) * 13.0, 2.0)) * 1.05;
		float core = exp(-r * r * 26.0) * 1.8;
		mask = (core + rays + ring) * edge_fade;
		hot = clamp(core + rays * 0.75, 0.0, 1.0);
	} else {
		// Stone / pillar / armor chip spark burst
		float spokes = pow(abs(cos(ang * 3.0 + n_val * 1.8)), 6.0) * exp(-r * 3.4);
		float core = exp(-r * r * 20.0) * 1.35;
		mask = (core + spokes * 1.1) * edge_fade;
		hot = clamp(core * 0.95 + spokes * 0.4, 0.0, 1.0);
	}

	float a = clamp(mask * v_color.a, 0.0, 1.0);
	if (a < 0.004) {
		discard;
	}
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 incand = vec3(1.0, 0.98, 0.90);
	vec3 col = mix(lin_rgb, incand, pow(hot, 2.0) * 0.78) * (0.45 + log2(1.0 + hdr) * 0.65);
	ALBEDO = col * a;
	ALPHA = a;
}
"""
