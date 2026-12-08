extends RefCounted

# ==============================================================================
# 100x Real-Time 3D Autonomous Particle Intelligence & Boids Swarm Engine
# (WebGL 2.0 + Metal 4.0 Safe | Zero RigidBody3D | Zero Hot-Loop Allocations)
# - Flat-SOA 256-Agent Swarm + 128-Link Neural/Arcane/Lightning Synapse Web
# - O(N) Zero-Alloc 3D Spatial Hash Broadphase (256 buckets, 1.1m cell) for
#   exact Reynolds Boids (Separation + Alignment + Cohesion + Leader-Follow)
# - Predictive Lead-Pursuit Intercept with Proportional Navigation (PN)
# - Potential-Field Obstacle Avoidance (Pillars, Braziers, Drums, Masonry OBBs,
#   Knight Capsules) & Gothic Heater Shield OBB Flanking
# - Swept Greatsword Blade Slipstream Entrainment & Vortex Wake
# - Dynamic Multi-Hop Chain-Arc Neural Relay Discovery
# - 9 Deterministic Tactical Profiles (0..8) covering all 244 3D VFX
# - 4-State Per-Agent Tactical FSM (GATHER -> HUNT -> EVADE -> DISPERSE)
# - Fully Deterministic xorshift32 PRNG & Scrubbable presample_to()
# ==============================================================================

const MESHES = preload("res://addons/pixelfx3d/core/meshes_3d.gd")
const SHADERS = preload("res://addons/pixelfx3d/core/shaders_3d.gd")
const SCHEMA = preload("res://addons/pixelfx3d/core/schema.gd")

const MAX_AGENTS := 256
const MAX_LINKS := 128
const INTEL_STRIDE := 24
const INSTANCE_STRIDE := 20

const GRID_CELL_SIZE := 1.1
const GRID_INV_CELL := 1.0 / 1.1
const GRID_TABLE_SIZE := 256
const GRID_TABLE_MASK := 255

const MAX_SUBSTEP := 1.0 / 60.0
const MAX_SUBSTEPS_PER_CALL := 2

const NEIGHBOR_RAD := 1.05
const NEIGHBOR_RAD2 := NEIGHBOR_RAD * NEIGHBOR_RAD
const SEP_RAD := 0.52
const SEP_RAD2 := SEP_RAD * SEP_RAD
const MAX_RELAY_ANCHORS := 8
const MAX_LEADERS := 32

# 9 Tactical Profiles (0..8)
const PROFILE_PASSIVE := 0
const PROFILE_HOMING := 1
const PROFILE_ORBIT_SWARM := 2
const PROFILE_BLADE_SLIP := 3
const PROFILE_VORTEX := 4
const PROFILE_SHIELD_AVOID := 5
const PROFILE_CHAIN_ARC := 6
const PROFILE_FLOCK_BOIDS := 7
const PROFILE_GUARD_AURA := 8

const PROFILE_NAMES: Array[String] = [
	"passive",
	"homing_intercept",
	"orbit_lock_swarm",
	"blade_slipstream",
	"vortex_converge",
	"shield_flow_avoid",
	"chain_arc_seek",
	"flock_murmuration",
	"tactical_guard_aura",
]

# 4-State Per-Agent Tactical FSM
const STATE_GATHER := 0
const STATE_HUNT := 1
const STATE_EVADE := 2
const STATE_DISPERSE := 3

# Synapse link shader styles (packed in INSTANCE_CUSTOM.y)
const LINK_STYLE_SYNAPSE := 0
const LINK_STYLE_ARC := 1
const LINK_STYLE_TRAIL := 2

# --- Engine state ---
var _enabled: bool = true
var _attached: bool = false
var _is_web: bool = false
var _web_frame: int = 0
var _web_full_accum: float = 0.0
var _web_first_step: bool = true
var _in_presample: bool = false
var _boids_cached_n: int = -1
var _rng_state: int = 0x6A09E667

# --- Arena Geometry Colliders (Flat SOA, sorted by ascending inner_r) ---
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

# --- Scene Nodes & MultiMesh Buffers (EXACTLY 2 MultiMeshInstance3D nodes) ---
var _root: Node3D = null
var _agents_mmi: MultiMeshInstance3D = null
var _agents_mm: MultiMesh = null
var _agents_rid: RID = RID()
var _agents_buf: PackedFloat32Array = PackedFloat32Array()
var _agents_cap: int = MAX_AGENTS
var _prev_agents_cnt: int = -1
var _agents_packed_idx: PackedInt32Array = PackedInt32Array()

var _links_mmi: MultiMeshInstance3D = null
var _links_mm: MultiMesh = null
var _links_rid: RID = RID()
var _links_buf: PackedFloat32Array = PackedFloat32Array()
var _links_cap: int = MAX_LINKS
var _prev_links_cnt: int = -1
var _links_owner_agent: PackedInt32Array = PackedInt32Array()
var _links_packed_agent: PackedInt32Array = PackedInt32Array()
var _links_has_trails: bool = false

# --- Active Effect & Profile Parameters ---
var _fx_id: String = ""
var _fx_origin: Vector3 = Vector3.ZERO
var _fx_duration: float = 1.6
var _fx_hit_time: float = 0.25
var _fx_scale: float = 1.0
var _is_stress: bool = false

var _profile_id: int = PROFILE_PASSIVE
var _profile_name: String = "passive"
var _col_primary: Color = Color(1.0, 0.72, 0.28, 1.0)
var _col_secondary: Color = Color(0.42, 0.85, 1.0, 1.0)
var _spawn_count: int = 72
var _link_budget: int = 32
var _is_frost_theme: bool = false
var _is_rune_theme: bool = false

# --- Simulation Counters & Telemetry ---
var _sim_time: float = 0.0
var _last_fx_time: float = 0.0
var _active_agents_count: int = 0
var _active_links_count: int = 0
var _flocking_neighbors: int = 0
var _intercept_hits: int = 0
var _evasions_total: int = 0
var _state_gather: int = 0
var _state_hunt: int = 0
var _state_evade: int = 0
var _state_disperse: int = 0

# --- Zero-Alloc 3D Spatial Hash Broadphase SOA ---
var _grid_head: PackedInt32Array = PackedInt32Array()
var _grid_next: PackedInt32Array = PackedInt32Array()
var _a_cell_x: PackedInt32Array = PackedInt32Array()
var _a_cell_y: PackedInt32Array = PackedInt32Array()
var _a_cell_z: PackedInt32Array = PackedInt32Array()
var _active_list: PackedInt32Array = PackedInt32Array()
var _active_n: int = 0
var _leader_list: PackedInt32Array = PackedInt32Array()
var _leader_n: int = 0

# --- Autonomous Agent Flat SOA (256 Pool) ---
var _a_active: PackedByteArray = PackedByteArray()
var _a_state: PackedByteArray = PackedByteArray()
var _a_role: PackedByteArray = PackedByteArray()
var _a_style: PackedByteArray = PackedByteArray()
var _a_pos: PackedVector3Array = PackedVector3Array()
var _a_vel: PackedVector3Array = PackedVector3Array()
var _a_acc: PackedVector3Array = PackedVector3Array()
var _a_age: PackedFloat32Array = PackedFloat32Array()
var _a_life: PackedFloat32Array = PackedFloat32Array()
var _a_size: PackedFloat32Array = PackedFloat32Array()
var _a_max_spd: PackedFloat32Array = PackedFloat32Array()
var _a_max_frc: PackedFloat32Array = PackedFloat32Array()
var _a_phase: PackedFloat32Array = PackedFloat32Array()
var _a_state_t: PackedFloat32Array = PackedFloat32Array()
var _a_evade_cd: PackedFloat32Array = PackedFloat32Array()
var _a_hit_cd: PackedFloat32Array = PackedFloat32Array()
var _a_hdr: PackedFloat32Array = PackedFloat32Array()
var _a_cr: PackedFloat32Array = PackedFloat32Array()
var _a_cg: PackedFloat32Array = PackedFloat32Array()
var _a_cb: PackedFloat32Array = PackedFloat32Array()

# --- Synapse / Neural / Lightning Link Flat SOA (128 Pool) ---
var _l_a: PackedVector3Array = PackedVector3Array()
var _l_b: PackedVector3Array = PackedVector3Array()
var _l_width: PackedFloat32Array = PackedFloat32Array()
var _l_alpha: PackedFloat32Array = PackedFloat32Array()
var _l_hdr: PackedFloat32Array = PackedFloat32Array()
var _l_style: PackedByteArray = PackedByteArray()
var _l_phase: PackedFloat32Array = PackedFloat32Array()
var _l_cr: PackedFloat32Array = PackedFloat32Array()
var _l_cg: PackedFloat32Array = PackedFloat32Array()
var _l_cb: PackedFloat32Array = PackedFloat32Array()

# --- Relay Anchor Scratch (Zero Alloc) ---
var _relay_pts: PackedVector3Array = PackedVector3Array()
var _relay_n: int = 0
var _relay_used: PackedByteArray = PackedByteArray()

# --- Unpacked Knight State (Zero-Alloc Per-Step Scratch) ---
var _ck_active: bool = true
var _ck_pos: Vector3 = Vector3.ZERO
var _ck_vel: Vector3 = Vector3.ZERO
var _ck_yaw: float = 0.0
var _ck_rad: float = 0.45
var _ck_h: float = 1.85
var _ck_b0: Vector3 = Vector3(0.45, 1.12, 0.0)
var _ck_b1: Vector3 = Vector3(1.25, 1.22, 0.0)
var _ck_b0_prev: Vector3 = Vector3(0.45, 1.12, 0.0)
var _ck_b1_prev: Vector3 = Vector3(1.25, 1.22, 0.0)
var _ck_b0_sub: Vector3 = Vector3(0.45, 1.12, 0.0)
var _ck_b1_sub: Vector3 = Vector3(1.25, 1.22, 0.0)
var _ck_vbase: Vector3 = Vector3.ZERO
var _ck_vtip: Vector3 = Vector3.ZERO
var _ck_shield_active: bool = false
var _ck_shield_pos: Vector3 = Vector3.ZERO
var _ck_shield_n: Vector3 = Vector3.RIGHT
var _ck_shield_r: Vector3 = Vector3.BACK
var _ck_shield_u: Vector3 = Vector3.UP
var _ck_shield_half: Vector3 = Vector3(0.32, 0.44, 0.08)

var _ek_active: bool = true
var _ek_pos: Vector3 = Vector3(3.2, 0.0, 0.0)
var _ek_vel: Vector3 = Vector3.ZERO
var _ek_yaw: float = PI
var _ek_rad: float = 0.45
var _ek_h: float = 1.85
var _ek_b0: Vector3 = Vector3(2.75, 1.12, 0.0)
var _ek_b1: Vector3 = Vector3(1.95, 1.22, 0.0)
var _ek_b0_prev: Vector3 = Vector3(2.75, 1.12, 0.0)
var _ek_b1_prev: Vector3 = Vector3(1.95, 1.22, 0.0)
var _ek_b0_sub: Vector3 = Vector3(2.75, 1.12, 0.0)
var _ek_b1_sub: Vector3 = Vector3(1.95, 1.22, 0.0)
var _ek_vbase: Vector3 = Vector3.ZERO
var _ek_vtip: Vector3 = Vector3.ZERO
var _ek_shield_active: bool = false
var _ek_shield_pos: Vector3 = Vector3(2.75, 1.10, 0.0)
var _ek_shield_n: Vector3 = Vector3.LEFT
var _ek_shield_r: Vector3 = Vector3.FORWARD
var _ek_shield_u: Vector3 = Vector3.UP
var _ek_shield_half: Vector3 = Vector3(0.32, 0.44, 0.08)

# --- Zero-Alloc Steering Scratch Registers & Sweep-and-Prune Boids SOA ---
var _tmp_avoid_frc: Vector3 = Vector3.ZERO
var _tmp_avoid_triggered: bool = false
var _tmp_shield_triggered: bool = false
var _tmp_boids_frc: Vector3 = Vector3.ZERO
var _tmp_boids_cnt: int = 0

var _sort_idx: PackedInt32Array = PackedInt32Array()
var _sort_prev_n: int = -1
var _b_px: PackedFloat32Array = PackedFloat32Array()
var _b_py: PackedFloat32Array = PackedFloat32Array()
var _b_pz: PackedFloat32Array = PackedFloat32Array()
var _b_vx: PackedFloat32Array = PackedFloat32Array()
var _b_vy: PackedFloat32Array = PackedFloat32Array()
var _b_vz: PackedFloat32Array = PackedFloat32Array()
var _b_lw: PackedFloat32Array = PackedFloat32Array()
var _b_sep_x: PackedFloat32Array = PackedFloat32Array()
var _b_sep_y: PackedFloat32Array = PackedFloat32Array()
var _b_sep_z: PackedFloat32Array = PackedFloat32Array()
var _b_sep_n: PackedInt32Array = PackedInt32Array()
var _b_ali_x: PackedFloat32Array = PackedFloat32Array()
var _b_ali_y: PackedFloat32Array = PackedFloat32Array()
var _b_ali_z: PackedFloat32Array = PackedFloat32Array()
var _b_ali_w: PackedFloat32Array = PackedFloat32Array()
var _b_coh_x: PackedFloat32Array = PackedFloat32Array()
var _b_coh_y: PackedFloat32Array = PackedFloat32Array()
var _b_coh_z: PackedFloat32Array = PackedFloat32Array()
var _b_cnt: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_is_web = OS.has_feature("web")
	if _is_web:
		_agents_cap = 96
		_links_cap = 64
	else:
		_agents_cap = MAX_AGENTS
		_links_cap = MAX_LINKS
	_alloc_soa()


func _alloc_soa() -> void:
	_agents_buf.resize(_agents_cap * INSTANCE_STRIDE)
	_agents_buf.fill(0.0)
	_links_buf.resize(_links_cap * INSTANCE_STRIDE)
	_links_buf.fill(0.0)

	_sort_idx.resize(MAX_AGENTS); _sort_idx.fill(0)
	_sort_prev_n = -1
	_agents_packed_idx.resize(MAX_AGENTS); _agents_packed_idx.fill(0)
	_links_owner_agent.resize(MAX_LINKS); _links_owner_agent.fill(-1)
	_links_packed_agent.resize(MAX_LINKS); _links_packed_agent.fill(-1)
	_links_has_trails = false
	_b_px.resize(MAX_AGENTS); _b_px.fill(0.0)
	_b_py.resize(MAX_AGENTS); _b_py.fill(0.0)
	_b_pz.resize(MAX_AGENTS); _b_pz.fill(0.0)
	_b_vx.resize(MAX_AGENTS); _b_vx.fill(0.0)
	_b_vy.resize(MAX_AGENTS); _b_vy.fill(0.0)
	_b_vz.resize(MAX_AGENTS); _b_vz.fill(0.0)
	_b_lw.resize(MAX_AGENTS); _b_lw.fill(1.0)
	_b_sep_x.resize(MAX_AGENTS); _b_sep_x.fill(0.0)
	_b_sep_y.resize(MAX_AGENTS); _b_sep_y.fill(0.0)
	_b_sep_z.resize(MAX_AGENTS); _b_sep_z.fill(0.0)
	_b_sep_n.resize(MAX_AGENTS); _b_sep_n.fill(0)
	_b_ali_x.resize(MAX_AGENTS); _b_ali_x.fill(0.0)
	_b_ali_y.resize(MAX_AGENTS); _b_ali_y.fill(0.0)
	_b_ali_z.resize(MAX_AGENTS); _b_ali_z.fill(0.0)
	_b_ali_w.resize(MAX_AGENTS); _b_ali_w.fill(0.0)
	_b_coh_x.resize(MAX_AGENTS); _b_coh_x.fill(0.0)
	_b_coh_y.resize(MAX_AGENTS); _b_coh_y.fill(0.0)
	_b_coh_z.resize(MAX_AGENTS); _b_coh_z.fill(0.0)
	_b_cnt.resize(MAX_AGENTS); _b_cnt.fill(0)

	_grid_head.resize(GRID_TABLE_SIZE)
	_grid_head.fill(-1)
	_grid_next.resize(MAX_AGENTS)
	_grid_next.fill(-1)
	_a_cell_x.resize(MAX_AGENTS)
	_a_cell_x.fill(0)
	_a_cell_y.resize(MAX_AGENTS)
	_a_cell_y.fill(0)
	_a_cell_z.resize(MAX_AGENTS)
	_a_cell_z.fill(0)
	_active_list.resize(MAX_AGENTS)
	_active_list.fill(0)
	_active_n = 0
	_leader_list.resize(MAX_LEADERS)
	_leader_list.fill(0)
	_leader_n = 0

	_a_active.resize(MAX_AGENTS)
	_a_active.fill(0)
	_a_state.resize(MAX_AGENTS)
	_a_state.fill(STATE_GATHER)
	_a_role.resize(MAX_AGENTS)
	_a_role.fill(0)
	_a_style.resize(MAX_AGENTS)
	_a_style.fill(0)
	_a_pos.resize(MAX_AGENTS)
	_a_vel.resize(MAX_AGENTS)
	_a_acc.resize(MAX_AGENTS)
	_a_age.resize(MAX_AGENTS)
	_a_age.fill(0.0)
	_a_life.resize(MAX_AGENTS)
	_a_life.fill(1.6)
	_a_size.resize(MAX_AGENTS)
	_a_size.fill(0.16)
	_a_max_spd.resize(MAX_AGENTS)
	_a_max_spd.fill(6.5)
	_a_max_frc.resize(MAX_AGENTS)
	_a_max_frc.fill(18.0)
	_a_phase.resize(MAX_AGENTS)
	_a_phase.fill(0.0)
	_a_state_t.resize(MAX_AGENTS)
	_a_state_t.fill(0.0)
	_a_evade_cd.resize(MAX_AGENTS)
	_a_evade_cd.fill(0.0)
	_a_hit_cd.resize(MAX_AGENTS)
	_a_hit_cd.fill(0.0)
	_a_hdr.resize(MAX_AGENTS)
	_a_hdr.fill(2.8)
	_a_cr.resize(MAX_AGENTS)
	_a_cr.fill(1.0)
	_a_cg.resize(MAX_AGENTS)
	_a_cg.fill(0.72)
	_a_cb.resize(MAX_AGENTS)
	_a_cb.fill(0.28)

	_l_a.resize(MAX_LINKS)
	_l_b.resize(MAX_LINKS)
	_l_width.resize(MAX_LINKS)
	_l_width.fill(0.04)
	_l_alpha.resize(MAX_LINKS)
	_l_alpha.fill(0.75)
	_l_hdr.resize(MAX_LINKS)
	_l_hdr.fill(3.0)
	_l_style.resize(MAX_LINKS)
	_l_style.fill(LINK_STYLE_SYNAPSE)
	_l_phase.resize(MAX_LINKS)
	_l_phase.fill(0.0)
	_l_cr.resize(MAX_LINKS)
	_l_cr.fill(0.5)
	_l_cg.resize(MAX_LINKS)
	_l_cg.fill(0.85)
	_l_cb.resize(MAX_LINKS)
	_l_cb.fill(1.0)

	_relay_pts.resize(MAX_RELAY_ANCHORS)
	_relay_n = 0
	_relay_used.resize(64)
	_relay_used.fill(0)


# ==============================================================================
# Deterministic PRNG & Math Guards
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


static func _hash_str(s: String) -> int:
	var h: int = 216613626
	for i in s.length():
		h = ((h ^ s.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h


static func _grid_hash(cx: int, cy: int, cz: int) -> int:
	return ((cx * 73856093) ^ (cy * 19349663) ^ (cz * 83492791)) & GRID_TABLE_MASK


static func _is_bad_f(v: float) -> bool:
	return is_nan(v) or is_inf(v)


static func _is_bad_v3(v: Vector3) -> bool:
	return is_nan(v.x) or is_inf(v.x) or is_nan(v.y) or is_inf(v.y) or is_nan(v.z) or is_inf(v.z)


static func _safe_f(v: float, fallback: float = 0.0) -> float:
	return fallback if _is_bad_f(v) else v


static func _safe_v3(v: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if v is Vector3:
		var vv: Vector3 = v
		return fallback if _is_bad_v3(vv) else vv
	return fallback


static func _clamp_len(v: Vector3, max_len: float) -> Vector3:
	var l2 := v.length_squared()
	if l2 > max_len * max_len and l2 > 1e-10:
		return v * (max_len / sqrt(l2))
	return v


static func _extract_knight_dict(src: Dictionary, k1: String, k2: String, fallback: Dictionary) -> Dictionary:
	if src.has(k1) and src[k1] is Dictionary:
		return src[k1]
	if src.has(k2) and src[k2] is Dictionary:
		return src[k2]
	return fallback


# ==============================================================================
# 1. Tactical Profile Classifier (Covers ALL 244 effects across all 9 profiles)
# ==============================================================================

static func classify_effect(fx_id: String, meta: Dictionary) -> Dictionary:
	var low := fx_id.to_lower()
	var slash := low.find("/")
	var cat := low.substr(0, slash) if slash >= 0 else str(meta.get("category", "")).to_lower()
	var nm := low.substr(slash + 1) if slash >= 0 else low
	var theme := str(meta.get("theme", "")).to_lower()

	var pid := PROFILE_PASSIVE
	var spawn_cnt := 48
	var link_bud := 24

	# 1. Tactical Profile Assignment (deterministic, covers 0..8 across 244 FX)
	if cat == "lightning" or nm.contains("lightning") or nm.contains("thunder") \
			or nm.contains("spark-arc") or nm.contains("tesla") or nm.contains("zap") \
			or nm.contains("emp-blast") or nm.contains("electrified") or nm.contains("plasma-ball") \
			or nm.contains("laser-grid"):
		pid = PROFILE_CHAIN_ARC
		spawn_cnt = 56
		link_bud = 34
	elif nm.contains("black-hole") or nm.contains("implosion") or nm.contains("whirlpool") \
			or nm.contains("tornado") or nm.contains("vortex") or nm.contains("tractor-beam") \
			or nm.contains("gravity") or nm.contains("void-orb") or nm.contains("soul-drain") \
			or nm.contains("life-steal") or nm.contains("eclipse") or nm.contains("portal") \
			or nm.contains("warp-in") or nm.contains("warp-out") or nm.contains("time-stop"):
		pid = PROFILE_VORTEX
		spawn_cnt = 76
		link_bud = 52
	elif cat == "melee" or nm.contains("slash") or nm.contains("cleave") or nm.contains("reap") \
			or nm.contains("sweep") or nm.contains("thrust") or nm.contains("uppercut") \
			or nm.contains("whip-crack") or nm.contains("sword") or nm.contains("dagger") \
			or nm.contains("claw-swipe") or nm.contains("dash-strike") or nm.contains("hammer-smash"):
		pid = PROFILE_BLADE_SLIP
		spawn_cnt = 64
		link_bud = 52
	elif cat == "impacts" or nm.contains("parry") or nm.contains("shield") or nm.contains("ricochet") \
			or nm.contains("force-field") or nm.contains("earth-stomp") or nm.contains("ground-pound") \
			or nm.contains("ground-slam") or nm.contains("heavy-landing") or nm.contains("quake") \
			or nm.contains("earth-spike") or nm.contains("ice-shatter") or nm.contains("ice-spikes"):
		pid = PROFILE_SHIELD_AVOID
		spawn_cnt = 64
		link_bud = 52
	elif cat == "projectiles" or nm.contains("fireball") or nm.contains("missile") or nm.contains("arrow") \
			or nm.contains("rocket") or nm.contains("meteor") or nm.contains("lance") \
			or nm.contains("star-fall") or nm.contains("smite") or nm.contains("shooting-stars") \
			or nm.contains("pistol") or nm.contains("cannonball") or nm.contains("grenade") \
			or nm.contains("flamethrower") or nm.contains("fire-breath") or nm.contains("frost-breath") \
			or nm.contains("water-jet") or nm.contains("arcane-beam") or nm.contains("acid-splash") \
			or nm.contains("boulder"):
		pid = PROFILE_HOMING
		spawn_cnt = 68
		link_bud = 56
	elif cat == "arcane" or cat == "explosions" or cat == "ice" or nm.contains("frost-nova") \
			or nm.contains("fire-ring") or nm.contains("sunburst") or nm.contains("halo") \
			or nm.contains("energy-core") or nm.contains("crystal"):
		pid = PROFILE_ORBIT_SWARM
		spawn_cnt = 64
		link_bud = 24
	elif cat == "critters" or cat == "nature" or cat == "weather" or cat == "shadow" \
			or nm.contains("feather") or nm.contains("spirit-flame") or nm.contains("soul-rise") \
			or nm.contains("fireflies") or nm.contains("leaf"):
		pid = PROFILE_FLOCK_BOIDS
		spawn_cnt = 80
		link_bud = 56
	elif cat == "holy" or cat == "status" or cat == "spawn" or cat == "scifi" \
			or nm.contains("brazier") or nm.contains("campfire") or nm.contains("candle") \
			or nm.contains("torch") or nm.contains("flame-pillar"):
		pid = PROFILE_GUARD_AURA
		spawn_cnt = 56
		link_bud = 22
	else:
		# ui, transitions, pickups, ambient water
		pid = PROFILE_PASSIVE
		spawn_cnt = 48
		link_bud = 24

	# 2. True Effect Palette Matching via SCHEMA.PAL (meta.theme first, then category/keyword)
	var pal_key := _resolve_pal_key(cat, nm, theme)
	var pal_arr: Variant = SCHEMA.PAL.get(pal_key, SCHEMA.PAL["giants_flame"])
	var col_p := Color(1.0, 0.48, 0.14, 1.0)
	var col_s := Color(0.85, 0.34, 0.10, 1.0)
	if pal_arr is Array and (pal_arr as Array).size() >= 4:
		var c1: Color = SCHEMA.parse_color(pal_arr[1])
		var c2: Color = SCHEMA.parse_color(pal_arr[2])
		var c3: Color = SCHEMA.parse_color(pal_arr[3])
		if pal_key == "earth" or pal_key == "blackflame" or pal_key == "steel":
			col_p = c2.lerp(c3, 0.22)
			col_s = c1.lerp(c2, 0.55)
		else:
			col_p = c2
			col_s = c1.lerp(c2, 0.42)

	return {
		"profile_id": pid,
		"profile_name": PROFILE_NAMES[pid],
		"color_primary": col_p,
		"color_secondary": col_s,
		"spawn_count": spawn_cnt,
		"link_budget": link_bud,
	}


static func _resolve_pal_key(cat: String, nm: String, theme: String) -> String:
	if not theme.is_empty():
		if SCHEMA.PAL.has(theme):
			return theme
		if theme.contains("ancient") and (theme.contains("dragon") or theme.contains("lightning") or theme.contains("bolt")):
			return "ancient_lightning"
		if theme.contains("destined") or theme.contains("maliketh") or theme.contains("black blade"):
			return "destined_death"
		if theme.contains("blackflame") or theme.contains("godskin"):
			return "blackflame"
		if theme.contains("bloodflame") or theme.contains("mohg") or theme.contains("hemorrhage") or theme.contains("bleed"):
			return "bloodflame"
		if theme.contains("messmer"):
			return "messmer"
		if theme.contains("giantsflame") or theme.contains("giant") or theme.contains("magma") or theme.contains("volcan"):
			return "giants_flame"
		if theme.contains("frenzied") or theme.contains("madness") or theme.contains("flame of frenzy"):
			return "frenzied"
		if theme.contains("glintstone") or theme.contains("moonveil") or theme.contains("azur") or theme.contains("comet") or theme.contains("lusat"):
			return "glintstone"
		if theme.contains("carian") or theme.contains("ranni") or theme.contains("moon") or theme.contains("star"):
			return "carian"
		if theme.contains("frost") or theme.contains("zamor") or theme.contains("ice") or theme.contains("snow") or theme.contains("blizzard"):
			return "frostbite"
		if theme.contains("spore") or theme.contains("fungal") or theme.contains("mycel"):
			return "spore_bloom"
		if theme.contains("scarlet") or theme.contains("rot") or theme.contains("aeonia") or theme.contains("malenia"):
			return "scarlet_rot"
		if theme.contains("poison") or theme.contains("venom") or theme.contains("acid") or theme.contains("toxic"):
			return "poison"
		if theme.contains("gravity") or theme.contains("void") or theme.contains("astel") or theme.contains("radahn") or theme.contains("abyss") or theme.contains("shadow") or theme.contains("eclipse"):
			return "void_gravity"
		if theme.contains("hoarah") or theme.contains("earth") or theme.contains("seismic") or theme.contains("boulder") or theme.contains("stone") or theme.contains("quake"):
			return "earth"
		if theme.contains("gold") and theme.contains("lightning"):
			return "gold_lightning"
		if theme.contains("grace") or theme.contains("erdtree") or theme.contains("holy") or theme.contains("golden") or theme.contains("crucible") or theme.contains("leyndell"):
			return "grace"
		if theme.contains("spirit") or theme.contains("ghost") or theme.contains("soul") or theme.contains("wisp") or theme.contains("spectral"):
			return "spirit_ash"
		if theme.contains("water") or theme.contains("tidal") or theme.contains("wave") or theme.contains("rain") or theme.contains("ocean"):
			return "water"
		if theme.contains("nature") or theme.contains("leaf") or theme.contains("bloom") or theme.contains("thorn") or theme.contains("vine"):
			return "nature_gold"
		if theme.contains("steel") or theme.contains("iron") or theme.contains("parry") or theme.contains("blade") or theme.contains("slash"):
			return "steel"

	# Fallback to category / effect filename
	if cat == "ice" or nm.contains("frost") or nm.contains("ice") or nm.contains("snow") or nm.contains("blizzard") or nm.contains("freeze") or nm.contains("frozen"):
		return "frostbite"
	if cat == "lightning" or nm.contains("lightning") or nm.contains("thunder") or nm.contains("spark-arc") or nm.contains("tesla") or nm.contains("zap"):
		return "ancient_lightning" if (nm.contains("chain") or nm.contains("strike") or nm.contains("ancient")) else "gold_lightning"
	if cat == "shadow" or nm.contains("black-hole") or nm.contains("void") or nm.contains("eclipse") or nm.contains("curse") or nm.contains("hex") or nm.contains("dark"):
		return "void_gravity"
	if cat == "arcane" or nm.contains("glint") or nm.contains("mana") or nm.contains("rune") or nm.contains("portal") or nm.contains("spell"):
		return "glintstone"
	if cat == "scifi" or nm.contains("laser") or nm.contains("plasma") or nm.contains("emp") or nm.contains("hologram") or nm.contains("warp"):
		return "scifi_gold"
	if cat == "holy" or cat == "pickups" or cat == "ui" or nm.contains("gold") or nm.contains("grace") or nm.contains("sun") or nm.contains("heal") or nm.contains("bless"):
		return "grace"
	if nm.contains("earth") or nm.contains("quake") or nm.contains("boulder") or nm.contains("ground-") or nm.contains("dirt") or nm.contains("petrified"):
		return "earth"
	if nm.contains("spore"):
		return "spore_bloom"
	if cat == "nature" or nm.contains("poison") or nm.contains("acid") or nm.contains("toxic") or nm.contains("leaf") or nm.contains("vine"):
		return "poison" if (nm.contains("poison") or nm.contains("acid") or nm.contains("toxic")) else "nature_gold"
	if cat == "water" or nm.contains("water") or nm.contains("wave") or nm.contains("rain") or nm.contains("bubble") or nm.contains("geyser") or nm.contains("whirlpool"):
		return "water"
	if nm.contains("bleed") or nm.contains("blood"):
		return "bloodflame"
	if cat == "melee" or cat == "impacts":
		return "glintstone" if nm.contains("sword-slash") else "steel"
	if cat == "critters" or cat == "weather":
		return "nature_gold" if nm.contains("fireflies") else "spirit_ash"
	return "giants_flame"


# ==============================================================================
# 2. Shared 24-Float Intel State Packer (for Pixelfx3DManager GD + Native)
# ==============================================================================

static func pack_intel_state(
	enabled: bool,
	profile_id: int,
	caster_info: Dictionary,
	enemy_info: Dictionary,
	intensity: float,
	fx_phase: float,
	flags: int = 15
) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(INTEL_STRIDE)

	var pid := clampi(profile_id, PROFILE_PASSIVE, PROFILE_GUARD_AURA)
	var c_pos := _safe_v3(caster_info.get("pos", Vector3.ZERO), Vector3.ZERO)
	var c_yaw := _safe_f(float(caster_info.get("yaw", 0.0)), 0.0)
	var c_fwd := Vector3(cos(c_yaw), 0.0, -sin(c_yaw))
	var c_torso := c_pos + Vector3(0.0, 1.15, 0.0)

	var e_pos := _safe_v3(enemy_info.get("pos", Vector3(3.2, 0.0, 0.0)), Vector3(3.2, 0.0, 0.0))
	var e_yaw := _safe_f(float(enemy_info.get("yaw", PI)), PI)
	var e_fwd := Vector3(cos(e_yaw), 0.0, -sin(e_yaw))
	var e_chest := e_pos + Vector3(0.0, 1.15, 0.0)
	var e_vel := _clamp_len(_safe_v3(enemy_info.get("vel", Vector3.ZERO), Vector3.ZERO), 35.0)

	var def_tip := c_pos + c_fwd * 1.15 + Vector3(0.0, 1.18, 0.0)
	var b_tip := _safe_v3(caster_info.get("blade_tip", def_tip), def_tip)
	var b_vel := Vector3.ZERO
	if caster_info.has("blade_vel"):
		b_vel = _safe_v3(caster_info.get("blade_vel", Vector3.ZERO), Vector3.ZERO)
	elif caster_info.has("prev_blade_tip"):
		var pb_tip := _safe_v3(caster_info.get("prev_blade_tip", b_tip), b_tip)
		b_vel = (b_tip - pb_tip) * 60.0
	b_vel = _clamp_len(b_vel, 35.0)

	var e_active := bool(enemy_info.get("active", not enemy_info.is_empty()))
	var c_active := bool(caster_info.get("active", not caster_info.is_empty()))
	var e_sh_on := e_active and bool(enemy_info.get("shield_active", false))
	var c_sh_on := c_active and bool(caster_info.get("shield_active", false))
	var sh_on := e_sh_on or c_sh_on

	var sh_pos := e_pos + e_fwd * 0.45 + Vector3(0.0, 1.12, 0.0)
	if e_sh_on:
		sh_pos = _safe_v3(enemy_info.get("shield_pos", sh_pos), sh_pos)
	elif c_sh_on:
		var c_sh_def := c_pos + c_fwd * 0.45 + Vector3(0.0, 1.12, 0.0)
		sh_pos = _safe_v3(caster_info.get("shield_pos", c_sh_def), c_sh_def)
	elif enemy_info.has("shield_pos"):
		sh_pos = _safe_v3(enemy_info.get("shield_pos", sh_pos), sh_pos)
	elif caster_info.has("shield_pos"):
		sh_pos = _safe_v3(caster_info.get("shield_pos", sh_pos), sh_pos)

	var safe_int := clampf(_safe_f(intensity, 1.0), 0.0, 2.0)
	var safe_ph := clampf(_safe_f(fx_phase, 0.0), 0.0, 1.0)
	var safe_flags := clampi(flags, 0, 65535)

	buf[0] = 1.0 if enabled else 0.0
	buf[1] = float(pid)
	buf[2] = c_torso.x
	buf[3] = c_torso.y
	buf[4] = c_torso.z
	buf[5] = e_chest.x
	buf[6] = e_chest.y
	buf[7] = e_chest.z
	buf[8] = e_vel.x
	buf[9] = e_vel.y
	buf[10] = e_vel.z
	buf[11] = b_tip.x
	buf[12] = b_tip.y
	buf[13] = b_tip.z
	buf[14] = b_vel.x
	buf[15] = b_vel.y
	buf[16] = b_vel.z
	buf[17] = sh_pos.x
	buf[18] = sh_pos.y
	buf[19] = sh_pos.z
	buf[20] = 1.0 if sh_on else 0.0
	buf[21] = safe_int
	buf[22] = safe_ph
	buf[23] = float(safe_flags)
	return buf


# ==============================================================================
# 3. Arena Lifecycle (2 MultiMeshInstance3D nodes under Pixelfx3DIntelRoot)
# ==============================================================================

func attach_to_arena(arena_root: Node3D, colliders: Dictionary) -> void:
	detach_and_free()
	_ingest_colliders(colliders)

	if arena_root == null or not is_instance_valid(arena_root):
		return

	_root = Node3D.new()
	_root.name = "Pixelfx3DIntelRoot"
	_root.visible = _enabled
	arena_root.add_child(_root)

	var big_aabb := AABB(Vector3(-500.0, -500.0, -500.0), Vector3(1000.0, 1000.0, 1000.0))
	var noise_atlas := SHADERS.get_noise_atlas()

	# 1. IntelAgentsMM (quad_mesh + SHADERS additive particle shader)
	_agents_mm = MultiMesh.new()
	_agents_mm.transform_format = MultiMesh.TRANSFORM_3D
	_agents_mm.use_colors = true
	_agents_mm.use_custom_data = true
	_agents_mm.mesh = MESHES.quad_mesh()
	_agents_mm.instance_count = _agents_cap
	_agents_mm.visible_instance_count = 0
	_agents_rid = _agents_mm.get_rid()
	_prev_agents_cnt = 0

	_agents_mmi = MultiMeshInstance3D.new()
	_agents_mmi.name = "IntelAgentsMM"
	_agents_mmi.multimesh = _agents_mm
	_agents_mmi.material_override = _make_agent_material(noise_atlas)
	_agents_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_agents_mmi.custom_aabb = big_aabb
	_agents_mmi.top_level = true
	_agents_mmi.extra_cull_margin = 64.0
	_root.add_child(_agents_mmi)

	# 2. IntelSynapseLinksMM (axis-billboarded additive neural/lightning beams)
	_links_mm = MultiMesh.new()
	_links_mm.transform_format = MultiMesh.TRANSFORM_3D
	_links_mm.use_colors = true
	_links_mm.use_custom_data = true
	_links_mm.mesh = MESHES.quad_mesh()
	_links_mm.instance_count = _links_cap
	_links_mm.visible_instance_count = 0
	_links_rid = _links_mm.get_rid()
	_prev_links_cnt = 0

	_links_mmi = MultiMeshInstance3D.new()
	_links_mmi.name = "IntelSynapseLinksMM"
	_links_mmi.multimesh = _links_mm
	_links_mmi.material_override = _make_link_material(noise_atlas)
	_links_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_links_mmi.custom_aabb = big_aabb
	_links_mmi.top_level = true
	_links_mmi.extra_cull_margin = 64.0
	_root.add_child(_links_mmi)

	_attached = true
	_upload_render_state()


func detach_and_free() -> void:
	if _root != null and is_instance_valid(_root):
		var parent := _root.get_parent()
		if parent != null:
			parent.remove_child(_root)
		if not _root.is_queued_for_deletion():
			_root.free()
	_root = null
	_agents_mmi = null
	_agents_mm = null
	_agents_rid = RID()
	_links_mmi = null
	_links_mm = null
	_links_rid = RID()
	_attached = false


func set_enabled(on: bool) -> void:
	_enabled = on
	if _root != null and is_instance_valid(_root):
		_root.visible = _enabled
	if not _enabled:
		if _agents_mm != null:
			_agents_mm.visible_instance_count = 0
		if _links_mm != null:
			_links_mm.visible_instance_count = 0
		_prev_agents_cnt = 0
		_prev_links_cnt = 0
	elif _attached:
		_upload_render_state()


func is_enabled() -> bool:
	return _enabled


# ==============================================================================
# 4. Collider Ingestion (Matches physics_3d.gd Flat SOA Format)
# ==============================================================================

func _ingest_colliders(colliders: Dictionary) -> void:
	_floor_y = _safe_f(float(colliders.get("floor_y", 0.0)), 0.0)
	_arena_radius = clampf(_safe_f(float(colliders.get("arena_radius", 30.0)), 30.0), 8.0, 120.0)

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

	var pillars: Variant = colliders.get("pillars", [])
	if pillars is Array:
		for item in pillars:
			if not (item is Dictionary):
				continue
			var p := _safe_v3(item.get("pos", Vector3.ZERO), Vector3.ZERO)
			var r := clampf(_safe_f(float(item.get("radius", 0.75)), 0.75), 0.15, 4.0)
			var h := clampf(_safe_f(float(item.get("height", 3.5)), 3.5), 0.4, 20.0)
			_cyl_pos.append(p)
			_cyl_rad.append(r)
			_cyl_h.append(h)
			_cyl_is_brazier.append(0)
			_cyl_bowl_y.append(p.y + minf(h * 0.52, 2.0))
			_cyl_bowl_r.append(r)
			_cyl_max_r.append(r)

			if item.has("plinth_half"):
				var ph_raw: Variant = item.get("plinth_half")
				var ph := Vector3.ZERO
				if ph_raw is Vector3:
					ph = _safe_v3(ph_raw, Vector3.ZERO)
				elif ph_raw is float or ph_raw is int:
					var pv := _safe_f(float(ph_raw), 0.0)
					ph = Vector3(pv, 0.35, pv)
				if ph.x > 0.05 and ph.y > 0.05 and ph.z > 0.05:
					ph = Vector3(clampf(ph.x, 0.05, 8.0), clampf(ph.y, 0.05, 4.0), clampf(ph.z, 0.05, 8.0))
					var pyaw := _safe_f(float(item.get("plinth_yaw", item.get("yaw", 0.0))), 0.0)
					_append_box_collider(Vector3(p.x, p.y + ph.y, p.z), ph, pyaw)

	var braziers: Variant = colliders.get("braziers", [])
	if braziers is Array:
		for item in braziers:
			if not (item is Dictionary):
				continue
			var p := _safe_v3(item.get("pos", Vector3.ZERO), Vector3.ZERO)
			var r := clampf(_safe_f(float(item.get("radius", 0.55)), 0.55), 0.15, 4.0)
			var h := clampf(_safe_f(float(item.get("height", 1.65)), 1.65), 0.4, 12.0)
			var is_braz := 1 if bool(item.get("is_brazier", true)) else 0
			var bowl_y := maxf(p.y + 0.25, _safe_f(float(item.get("bowl_y", p.y + h * 0.84)), p.y + h * 0.84))
			var bowl_r := clampf(_safe_f(float(item.get("bowl_radius", r * 1.35)), r * 1.35), r, 4.0)
			_cyl_pos.append(p)
			_cyl_rad.append(r)
			_cyl_h.append(maxf(h, bowl_y - p.y + 0.28))
			_cyl_is_brazier.append(is_braz)
			_cyl_bowl_y.append(bowl_y)
			_cyl_bowl_r.append(bowl_r)
			_cyl_max_r.append(maxf(r, bowl_r))

	var drums: Variant = colliders.get("drums", [])
	if drums is Array:
		for item in drums:
			if not (item is Dictionary):
				continue
			var pa := _safe_v3(item.get("a", Vector3.ZERO), Vector3.ZERO)
			var pb := _safe_v3(item.get("b", pa + Vector3(1.0, 0.0, 0.0)), pa + Vector3(1.0, 0.0, 0.0))
			var dr := clampf(_safe_f(float(item.get("radius", 0.65)), 0.65), 0.10, 4.0)
			_drum_a.append(pa)
			_drum_b.append(pb)
			_drum_rad.append(dr)
			_drum_mid.append((pa + pb) * 0.5)
			_drum_bound_r.append(pa.distance_to(pb) * 0.5 + dr)

	var boxes: Variant = colliders.get("boxes", [])
	if boxes is Array:
		for item in boxes:
			if not (item is Dictionary):
				continue
			var bp := _safe_v3(item.get("pos", Vector3.ZERO), Vector3.ZERO)
			var bh := _safe_v3(item.get("half", Vector3(0.5, 0.3, 0.5)), Vector3(0.5, 0.3, 0.5))
			bh = Vector3(clampf(absf(bh.x), 0.04, 12.0), clampf(absf(bh.y), 0.04, 12.0), clampf(absf(bh.z), 0.04, 12.0))
			var byaw := _safe_f(float(item.get("yaw", 0.0)), 0.0)
			_append_box_collider(bp, bh, byaw)

	if _relay_used.size() < _cyl_pos.size():
		_relay_used.resize(_cyl_pos.size())
		_relay_used.fill(0)
	_finalize_collider_accel()


func _finalize_collider_accel() -> void:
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
	_static_min_inner_r = minf(_cyl_min_inner_r, minf(_drum_min_inner_r, _box_min_inner_r))


func _append_box_collider(pos: Vector3, half: Vector3, yaw: float) -> void:
	_box_pos.append(pos)
	_box_half.append(half)
	_box_cos.append(cos(yaw))
	_box_sin.append(sin(yaw))
	_box_bound_r.append(half.length())


# ==============================================================================
# 5. Effect Reset & Intelligent Swarm Seeding
# ==============================================================================

func reset_for_effect(
	fx_id: String,
	meta: Dictionary,
	fx_seed: int,
	origin: Vector3,
	is_stress: bool = false
) -> void:
	_fx_id = fx_id
	_fx_origin = _safe_v3(origin, Vector3.ZERO)
	_is_stress = is_stress

	_fx_duration = maxf(0.30, _safe_f(float(meta.get("duration", 1.6)), 1.6))
	var raw_hit := _safe_f(float(meta.get("hit_time", _fx_duration * 0.18)), _fx_duration * 0.18)
	if raw_hit < 0.0:
		raw_hit = _fx_duration * 0.18
	_fx_hit_time = clampf(raw_hit, 0.0, _fx_duration * 0.80)
	_fx_scale = clampf(_safe_f(float(meta.get("scale", 1.0)), 1.0), 0.45, 3.0)

	_seed_rng((fx_seed * 73856093) ^ _hash_str(fx_id))

	var prof := classify_effect(fx_id, meta)
	_profile_id = int(prof["profile_id"])
	_profile_name = str(prof["profile_name"])
	_col_primary = prof["color_primary"]
	_col_secondary = prof["color_secondary"]
	_spawn_count = clampi(int(prof["spawn_count"]), 16, MAX_AGENTS)
	_link_budget = clampi(int(prof["link_budget"]), 0, MAX_LINKS)

	var low := fx_id.to_lower()
	_is_frost_theme = low.contains("ice") or low.contains("frost") or low.contains("snow") or low.contains("blizzard")
	_is_rune_theme = low.contains("holy") or low.contains("arcane") or low.contains("rune") or low.contains("heal") or low.contains("bless") or low.contains("circle")

	_sim_time = 0.0
	_last_fx_time = 0.0
	_active_agents_count = 0
	_active_links_count = 0
	_flocking_neighbors = 0
	_intercept_hits = 0
	_evasions_total = 0
	_state_gather = 0
	_state_hunt = 0
	_state_evade = 0
	_state_disperse = 0
	_relay_n = 0
	_sort_prev_n = -1
	_boids_cached_n = -1
	_web_frame = 0
	_web_full_accum = 0.0
	_web_first_step = true
	_links_has_trails = false

	_a_active.fill(0)
	_a_state.fill(STATE_GATHER)
	_a_evade_cd.fill(0.0)
	_a_hit_cd.fill(0.0)

	_spawn_initial_swarm(is_stress)
	_recount_stats()

	if _attached and _enabled:
		_upload_render_state()


func _spawn_initial_swarm(is_stress: bool) -> void:
	var count := 36 if is_stress else mini(_spawn_count, 128)
	count = clampi(count, 16, MAX_AGENTS)
	var center := Vector3(_fx_origin.x, maxf(_floor_y + 1.15, _fx_origin.y + 1.05), _fx_origin.z)
	var leader_stride := maxi(7, count / 8)
	var golden_ang := 2.39996323

	for i in count:
		var fi := float(i)
		var frac := fi / float(maxi(count, 1))
		var is_leader := (i % leader_stride == 0) and (i < leader_stride * 10)
		var is_vanguard := (not is_leader) and ((i % 3) == 1)

		var pos := center
		var vel := Vector3.ZERO
		var max_spd := 6.8
		var max_frc := 22.0
		var sz := _randf_range(0.075, 0.135)
		var style := 1
		var hdr := _randf_range(1.35, 2.25)

		if is_stress:
			var ang := fi * golden_ang
			var rad := lerpf(1.4, 7.2, sqrt(frac))
			pos = Vector3(cos(ang) * rad, _floor_y + _randf_range(0.55, 2.85), sin(ang) * rad)
			vel = Vector3(-sin(ang), _randf_range(-0.2, 0.2), cos(ang)) * _randf_range(1.6, 3.2)
			max_spd = 4.2
			max_frc = 11.0
			sz = _randf_range(0.065, 0.115)
			style = 0
			hdr = 1.25
		else:
			match _profile_id:
				PROFILE_HOMING:
					var ang := fi * golden_ang + _randf_range(-0.2, 0.2)
					var rr := _randf_range(0.35, 1.45)
					pos = Vector3(_randf_range(-0.6, 0.8), _floor_y + _randf_range(0.75, 2.15), 0.0) \
						+ Vector3(cos(ang) * rr * 0.55, sin(ang) * rr * 0.45, sin(ang * 1.7) * rr)
					vel = Vector3(_randf_range(3.5, 6.8), _randf_range(-0.8, 1.4), _randf_range(-2.2, 2.2))
					max_spd = _randf_range(9.5, 13.8)
					max_frc = _randf_range(30.0, 44.0)
					style = 2 if (is_leader and (i % (leader_stride * 2) == 0)) else (0 if (i % 4 == 0) else 1)
					sz = _randf_range(0.080, 0.145) if not is_leader else 0.165
					hdr = _randf_range(1.55, 2.45)
				PROFILE_ORBIT_SWARM:
					var ang := fi * golden_ang
					var rr := lerpf(0.85, 2.35, frac)
					var y_off := (frac - 0.5) * 1.55
					pos = Vector3(1.5 + cos(ang) * rr, _floor_y + 1.25 + y_off, sin(ang) * rr)
					vel = Vector3(-sin(ang), _randf_range(-0.35, 0.35), cos(ang)) * _randf_range(4.2, 6.8)
					max_spd = _randf_range(7.2, 10.2)
					max_frc = _randf_range(24.0, 34.0)
					style = 7 if _is_frost_theme else (3 if is_leader else 0)
					sz = _randf_range(0.085, 0.155)
					hdr = _randf_range(1.45, 2.25)
				PROFILE_BLADE_SLIP:
					var t_b := frac
					pos = Vector3(0.45, _floor_y + 1.15, 0.0).lerp(Vector3(1.45, _floor_y + 1.35, 0.0), t_b) \
						+ Vector3(_randf_range(-0.45, 0.45), _randf_range(-0.45, 0.55), _randf_range(-0.65, 0.65))
					vel = Vector3(_randf_range(2.0, 5.2), _randf_range(-0.5, 1.0), _randf_range(-1.8, 1.8))
					max_spd = _randf_range(10.5, 15.5)
					max_frc = _randf_range(34.0, 52.0)
					style = 0 if (i % 3 == 0) else 1
					sz = _randf_range(0.075, 0.138)
					hdr = _randf_range(1.50, 2.35)
				PROFILE_VORTEX:
					var ang := fi * golden_ang
					var rr := lerpf(1.4, 3.8, sqrt(frac))
					pos = Vector3(center.x + cos(ang) * rr, _floor_y + _randf_range(0.35, 2.75), center.z + sin(ang) * rr)
					vel = Vector3(-sin(ang), 0.25, cos(ang)) * _randf_range(4.5, 7.5)
					max_spd = _randf_range(8.5, 12.2)
					max_frc = _randf_range(28.0, 40.0)
					style = 0 if (i & 1) == 0 else 1
					sz = _randf_range(0.082, 0.152)
					hdr = _randf_range(1.40, 2.20)
				PROFILE_SHIELD_AVOID:
					var spread := (frac - 0.5) * 1.9
					pos = Vector3(_randf_range(-0.55, 0.55), _floor_y + _randf_range(0.65, 1.85), spread)
					vel = Vector3(_randf_range(1.6, 3.2), _randf_range(-0.3, 0.6), _randf_range(-0.8, 0.8))
					max_spd = _randf_range(9.2, 13.0)
					max_frc = _randf_range(34.0, 48.0)
					style = 7 if _is_frost_theme else (0 if (i % 3 == 0) else 1)
					sz = _randf_range(0.078, 0.142)
					hdr = _randf_range(1.45, 2.30)
				PROFILE_CHAIN_ARC:
					var ang := fi * golden_ang
					var rr := _randf_range(0.25, 1.65)
					pos = Vector3(lerpf(0.6, 2.8, frac) + cos(ang) * rr * 0.35, _floor_y + _randf_range(0.75, 2.15), sin(ang) * rr * 0.65)
					vel = Vector3(_randf_range(4.5, 8.5), _randf_range(-1.2, 1.2), _randf_range(-2.2, 2.2))
					max_spd = _randf_range(11.0, 16.0)
					max_frc = _randf_range(40.0, 58.0)
					style = 2 if (is_leader and (i % (leader_stride * 2) == 0)) else 1
					sz = _randf_range(0.072, 0.132)
					hdr = _randf_range(1.60, 2.50)
				PROFILE_FLOCK_BOIDS:
					var ang := fi * golden_ang
					var rr := _randf_range(0.65, 2.65)
					pos = Vector3(1.2 + cos(ang) * rr, _floor_y + _randf_range(0.85, 2.65), sin(ang) * rr)
					vel = Vector3(_randf_range(2.5, 5.2), _randf_range(-0.6, 0.8), _randf_range(-2.5, 2.5))
					max_spd = _randf_range(6.8, 9.8)
					max_frc = _randf_range(22.0, 32.0)
					style = 0 if (i % 3 == 0) else 1
					sz = _randf_range(0.078, 0.145)
					hdr = _randf_range(1.35, 2.10)
				PROFILE_GUARD_AURA:
					var ang := frac * TAU
					var rr := _randf_range(0.85, 1.55)
					pos = Vector3(cos(ang) * rr, _floor_y + _randf_range(0.75, 2.05), sin(ang) * rr)
					vel = Vector3(-sin(ang), 0.12, cos(ang)) * _randf_range(2.8, 4.6)
					max_spd = _randf_range(6.0, 8.6)
					max_frc = _randf_range(20.0, 30.0)
					style = 3 if (is_leader or _is_rune_theme or (i % 5 == 0)) else 0
					sz = _randf_range(0.088, 0.160)
					hdr = _randf_range(1.35, 2.20)
				_:
					# PROFILE_PASSIVE
					var ang := fi * golden_ang
					var rr := _randf_range(0.8, 3.2)
					pos = Vector3(center.x + cos(ang) * rr, _floor_y + _randf_range(0.55, 2.35), center.z + sin(ang) * rr)
					vel = Vector3(-sin(ang), _randf_range(-0.25, 0.35), cos(ang)) * _randf_range(1.4, 3.0)
					max_spd = _randf_range(4.2, 6.2)
					max_frc = _randf_range(12.0, 18.0)
					style = 7 if _is_frost_theme else (3 if _is_rune_theme and is_leader else 0)
					sz = _randf_range(0.072, 0.130)
					hdr = _randf_range(1.15, 1.80)

		var blend := _randf_range(0.0, 1.0)
		var col := _col_primary.lerp(_col_secondary, blend * (0.35 if is_leader else 0.72))

		_a_active[i] = 1
		_a_state[i] = STATE_GATHER
		_a_role[i] = 1 if is_leader else (2 if is_vanguard else 0)
		_a_style[i] = style
		_a_pos[i] = pos
		_a_vel[i] = vel
		_a_acc[i] = Vector3.ZERO
		_a_age[i] = _randf_range(0.0, 0.12)
		_a_life[i] = maxf(_fx_duration * _randf_range(1.15, 1.85), 1.8)
		_a_size[i] = sz * clampf(_fx_scale, 0.75, 1.45)
		_a_max_spd[i] = max_spd
		_a_max_frc[i] = max_frc
		_a_phase[i] = fi * golden_ang
		_a_state_t[i] = 0.0
		_a_evade_cd[i] = 0.0
		_a_hit_cd[i] = 0.0
		_a_hdr[i] = hdr
		_a_cr[i] = col.r
		_a_cg[i] = col.g
		_a_cb[i] = col.b


# ==============================================================================
# 6. Core Simulation Step & Deterministic Scrub (presample_to)
# ==============================================================================

func step(
	dt: float,
	t_fx: float,
	caster_info: Dictionary,
	enemy_info: Dictionary,
	is_stress: bool = false
) -> Dictionary:
	_is_stress = is_stress
	var safe_dt := clampf(_safe_f(dt, 0.0), 0.0, 0.10)
	var safe_tfx := _safe_f(t_fx, _last_fx_time)

	if not _enabled:
		if _agents_mm != null:
			_agents_mm.visible_instance_count = 0
		if _links_mm != null:
			_links_mm.visible_instance_count = 0
		return get_stats()

	# Detect clean loop wrap and softly re-engage swarm into GATHER
	var loop_wrapped := safe_tfx < _last_fx_time - 0.15
	if loop_wrapped:
		for i in MAX_AGENTS:
			if _a_active[i] == 1:
				_a_state[i] = STATE_GATHER
				_a_state_t[i] = 0.0
	_last_fx_time = safe_tfx

	# High-FPS decoupled cadence on Web (>65Hz / uncapped displays, never during presample_to):
	# Run full Boids/avoidance/FSM/synapse step at crisp 60Hz while intermediate frames do
	# ultra-lightweight kinematic extrapolation for butter-smooth 120-400Hz motion!
	var web_decoupled_full := false
	var web_sim_dt := safe_dt
	if _is_web and (not _in_presample) and safe_dt > 1e-6 and safe_dt < (1.0 / 65.0):
		_web_full_accum += safe_dt
		var run_full := _web_first_step or loop_wrapped or (_web_full_accum >= (1.0 / 60.0))
		if not run_full:
			_step_web_kinematic_extrap(safe_dt)
			return get_stats()
		web_sim_dt = safe_dt if _web_first_step else minf(_web_full_accum, 1.0 / 30.0)
		_web_full_accum = 0.0
		_web_first_step = false
		web_decoupled_full = true
	else:
		_web_full_accum = 0.0
		_web_first_step = false

	_unpack_knights(caster_info, enemy_info, web_sim_dt if web_decoupled_full else safe_dt)

	if safe_dt > 1e-6:
		var n_steps: int
		var sub_dt: float
		var t_start: float
		if _is_web:
			n_steps = 1
			sub_dt = minf(web_sim_dt if web_decoupled_full else safe_dt, 1.0 / 30.0)
			t_start = maxf(0.0, safe_tfx - sub_dt)
		else:
			n_steps = clampi(int(ceil(safe_dt / MAX_SUBSTEP)), 1, MAX_SUBSTEPS_PER_CALL)
			sub_dt = safe_dt / float(n_steps)
			t_start = maxf(0.0, safe_tfx - safe_dt)

		for si in n_steps:
			var frac := float(si + 1) / float(n_steps)
			_ck_b0_sub = _ck_b0_prev.lerp(_ck_b0, frac)
			_ck_b1_sub = _ck_b1_prev.lerp(_ck_b1, frac)
			_ek_b0_sub = _ek_b0_prev.lerp(_ek_b0, frac)
			_ek_b1_sub = _ek_b1_prev.lerp(_ek_b1, frac)

			var t_sub := t_start + sub_dt * float(si + 1)
			_sim_time += sub_dt
			_step_substep(sub_dt, t_sub, is_stress)

		# Visual-only synapse links built ONCE per frame (not per substep!)
		if not is_stress and _link_budget > 0 and _active_n > 1:
			if _profile_id == PROFILE_ORBIT_SWARM or _profile_id == PROFILE_GUARD_AURA:
				_build_spatial_hash()
			_build_synapse_links(safe_tfx, is_stress)
		else:
			_active_links_count = 0
	else:
		_build_spatial_hash()
		if _profile_id == PROFILE_CHAIN_ARC:
			_discover_relay_anchors()
		_build_synapse_links(safe_tfx, is_stress)
		_recount_stats()

	if _attached:
		_upload_render_state()
	if _is_web and (not _in_presample):
		_web_frame += 1

	return get_stats()


func _step_web_kinematic_extrap(dt: float) -> void:
	# Ultra-fast smooth kinematic extrapolation for >65Hz Web intermediate frames (zero allocations)
	if not _attached:
		return
	var a_vel := _a_vel
	var y_min := _floor_y + 0.06
	var r_lim := maxf(4.0, _arena_radius - 0.85)
	var r_lim2 := r_lim * r_lim
	if _prev_agents_cnt > 0 and _agents_rid.is_valid():
		var abuf := _agents_buf
		var pidx := _agents_packed_idx
		var acnt := _prev_agents_cnt
		for k in acnt:
			var i := pidx[k]
			var v: Vector3 = a_vel[i]
			var o := k * INSTANCE_STRIDE
			var nx := abuf[o + 3] + v.x * dt
			var ny := abuf[o + 7] + v.y * dt
			var nz := abuf[o + 11] + v.z * dt
			var hr2 := nx * nx + nz * nz
			if hr2 > r_lim2:
				var rs := r_lim / sqrt(hr2)
				nx *= rs; nz *= rs
			abuf[o + 3] = nx
			abuf[o + 7] = ny if ny >= y_min else y_min
			abuf[o + 11] = nz
		RenderingServer.multimesh_set_buffer(_agents_rid, abuf)
	if _links_has_trails and _prev_links_cnt > 0 and _links_rid.is_valid():
		var lbuf := _links_buf
		var lpidx := _links_packed_agent
		var lcnt := _prev_links_cnt
		for k in lcnt:
			var ag := lpidx[k]
			if ag < 0:
				continue
			var v: Vector3 = a_vel[ag]
			var o := k * INSTANCE_STRIDE
			var nx := lbuf[o + 3] + v.x * dt
			var ny := lbuf[o + 7] + v.y * dt
			var nz := lbuf[o + 11] + v.z * dt
			var hr2 := nx * nx + nz * nz
			if hr2 > r_lim2:
				var rs := r_lim / sqrt(hr2)
				nx *= rs; nz *= rs
			lbuf[o + 3] = nx
			lbuf[o + 7] = ny if ny >= y_min else y_min
			lbuf[o + 11] = nz
		RenderingServer.multimesh_set_buffer(_links_rid, lbuf)


func presample_to(
	fx_id: String,
	meta: Dictionary,
	fx_seed: int,
	origin: Vector3,
	t_target: float,
	pose_cb: Callable = Callable()
) -> Dictionary:
	reset_for_effect(fx_id, meta, fx_seed, origin, false)
	var target := maxf(0.0, _safe_f(t_target, 0.0))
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
		var res_zero := step(MAX_SUBSTEP, 0.0, c0, e0, false)
		_in_presample = false
		return res_zero

	var frames := clampi(int(ceil(target * 60.0)), 1, 180)
	var step_dt := target / float(frames)
	var out: Dictionary = get_stats()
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
		"profile_id": _profile_id,
		"profile_name": _profile_name,
		"active_agents": _active_agents_count,
		"active_links": _active_links_count,
		"flocking_neighbors": _flocking_neighbors,
		"intercept_hits": _intercept_hits,
		"evasions_total": _evasions_total,
		"state_gather": _state_gather,
		"state_hunt": _state_hunt,
		"state_evade": _state_evade,
		"state_disperse": _state_disperse,
	}


# ==============================================================================
# 7. Knight Unpacking & Zero-Alloc Spatial Hash Broadphase
# ==============================================================================

func _unpack_knights(caster_info: Dictionary, enemy_info: Dictionary, dt: float) -> void:
	var inv_dt := 1.0 / maxf(dt, 1e-4)

	# --- Caster ---
	_ck_active = bool(caster_info.get("active", true))
	_ck_pos = _safe_v3(caster_info.get("pos", Vector3.ZERO), Vector3.ZERO)
	_ck_vel = _clamp_len(_safe_v3(caster_info.get("vel", Vector3.ZERO), Vector3.ZERO), 25.0)
	_ck_yaw = _safe_f(float(caster_info.get("yaw", 0.0)), 0.0)
	_ck_rad = clampf(_safe_f(float(caster_info.get("radius", 0.45)), 0.45), 0.15, 1.5)
	_ck_h = clampf(_safe_f(float(caster_info.get("height", 1.85)), 1.85), 0.6, 4.0)
	var c_fwd := Vector3(cos(_ck_yaw), 0.0, -sin(_ck_yaw))

	var cb0_def := _ck_pos + c_fwd * 0.45 + Vector3(0.0, 1.12, 0.0)
	var cb1_def := _ck_pos + c_fwd * 1.15 + Vector3(0.0, 1.18, 0.0)
	_ck_b0 = _safe_v3(caster_info.get("blade_base", cb0_def), cb0_def)
	_ck_b1 = _safe_v3(caster_info.get("blade_tip", cb1_def), cb1_def)
	_ck_b0_prev = _safe_v3(caster_info.get("prev_blade_base", _ck_b0), _ck_b0)
	_ck_b1_prev = _safe_v3(caster_info.get("prev_blade_tip", _ck_b1), _ck_b1)
	_ck_b0_sub = _ck_b0
	_ck_b1_sub = _ck_b1
	_ck_vbase = _clamp_len((_ck_b0 - _ck_b0_prev) * inv_dt, 32.0)
	_ck_vtip = _clamp_len((_ck_b1 - _ck_b1_prev) * inv_dt, 32.0)

	_ck_shield_active = _ck_active and bool(caster_info.get("shield_active", false))
	if _ck_shield_active:
		var csh_def := _ck_pos + c_fwd * 0.45 + Vector3(0.0, 1.10, 0.0)
		_ck_shield_pos = _safe_v3(caster_info.get("shield_pos", csh_def), csh_def)
		var cn := _safe_v3(caster_info.get("shield_normal", c_fwd), c_fwd)
		var cr := _safe_v3(caster_info.get("shield_right", Vector3.ZERO), Vector3.ZERO)
		var cu := _safe_v3(caster_info.get("shield_up", Vector3.UP), Vector3.UP)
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
		var ch := _safe_v3(caster_info.get("shield_half", Vector3(0.32, 0.44, 0.08)), Vector3(0.32, 0.44, 0.08))
		_ck_shield_half = Vector3(clampf(absf(ch.x), 0.03, 1.5), clampf(absf(ch.y), 0.03, 1.5), clampf(absf(ch.z), 0.02, 1.0))

	# --- Enemy ---
	_ek_active = bool(enemy_info.get("active", true))
	_ek_pos = _safe_v3(enemy_info.get("pos", Vector3(3.2, 0.0, 0.0)), Vector3(3.2, 0.0, 0.0))
	_ek_vel = _clamp_len(_safe_v3(enemy_info.get("vel", Vector3.ZERO), Vector3.ZERO), 25.0)
	_ek_yaw = _safe_f(float(enemy_info.get("yaw", PI)), PI)
	_ek_rad = clampf(_safe_f(float(enemy_info.get("radius", 0.45)), 0.45), 0.15, 1.5)
	_ek_h = clampf(_safe_f(float(enemy_info.get("height", 1.85)), 1.85), 0.6, 4.0)
	var e_fwd := Vector3(cos(_ek_yaw), 0.0, -sin(_ek_yaw))

	var eb0_def := _ek_pos + e_fwd * 0.45 + Vector3(0.0, 1.12, 0.0)
	var eb1_def := _ek_pos + e_fwd * 1.15 + Vector3(0.0, 1.18, 0.0)
	_ek_b0 = _safe_v3(enemy_info.get("blade_base", eb0_def), eb0_def)
	_ek_b1 = _safe_v3(enemy_info.get("blade_tip", eb1_def), eb1_def)
	_ek_b0_prev = _safe_v3(enemy_info.get("prev_blade_base", _ek_b0), _ek_b0)
	_ek_b1_prev = _safe_v3(enemy_info.get("prev_blade_tip", _ek_b1), _ek_b1)
	_ek_b0_sub = _ek_b0
	_ek_b1_sub = _ek_b1
	_ek_vbase = _clamp_len((_ek_b0 - _ek_b0_prev) * inv_dt, 32.0)
	_ek_vtip = _clamp_len((_ek_b1 - _ek_b1_prev) * inv_dt, 32.0)

	_ek_shield_active = _ek_active and bool(enemy_info.get("shield_active", false))
	if _ek_shield_active:
		var esh_def := _ek_pos + e_fwd * 0.45 + Vector3(0.0, 1.10, 0.0)
		_ek_shield_pos = _safe_v3(enemy_info.get("shield_pos", esh_def), esh_def)
		var en := _safe_v3(enemy_info.get("shield_normal", e_fwd), e_fwd)
		var er := _safe_v3(enemy_info.get("shield_right", Vector3.ZERO), Vector3.ZERO)
		var eu := _safe_v3(enemy_info.get("shield_up", Vector3.UP), Vector3.UP)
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
		var eh := _safe_v3(enemy_info.get("shield_half", Vector3(0.32, 0.44, 0.08)), Vector3(0.32, 0.44, 0.08))
		_ek_shield_half = Vector3(clampf(absf(eh.x), 0.03, 1.5), clampf(absf(eh.y), 0.03, 1.5), clampf(absf(eh.z), 0.02, 1.0))


func _build_spatial_hash() -> void:
	_grid_head.fill(-1)
	_active_n = 0
	_leader_n = 0
	for i in MAX_AGENTS:
		if _a_active[i] == 0:
			continue
		var p: Vector3 = _a_pos[i]
		var cx := int(floor(p.x * GRID_INV_CELL))
		var cy := int(floor(p.y * GRID_INV_CELL))
		var cz := int(floor(p.z * GRID_INV_CELL))
		_a_cell_x[i] = cx
		_a_cell_y[i] = cy
		_a_cell_z[i] = cz
		var h := ((cx * 73856093) ^ (cy * 19349663) ^ (cz * 83492791)) & GRID_TABLE_MASK
		_grid_next[i] = _grid_head[h]
		_grid_head[h] = i
		_active_list[_active_n] = i
		_active_n += 1
		if _a_role[i] == 1 and _leader_n < MAX_LEADERS:
			_leader_list[_leader_n] = i
			_leader_n += 1


# ==============================================================================
# 8. Autonomous Substep: Sweep-and-Prune Boids + Lead-Pursuit + Avoidance + FSM
# ==============================================================================

func _compute_boids_sweep_and_prune() -> int:
	# Pack active agents + leaders in one pass, then 1D X-sorted symmetric sweep-and-prune
	# (Localized PackedArrays + persistent sorted order -> O(N) insertion sort, 100% exact neighbor parity!)
	var a_act := _a_active
	var a_pos := _a_pos
	var a_vel := _a_vel
	var a_role := _a_role
	var act_l := _active_list
	var lead_l := _leader_list
	var s_idx := _sort_idx
	var b_px := _b_px; var b_py := _b_py; var b_pz := _b_pz
	var b_vx := _b_vx; var b_vy := _b_vy; var b_vz := _b_vz
	var b_lw := _b_lw
	var b_sepx := _b_sep_x; var b_sepy := _b_sep_y; var b_sepz := _b_sep_z; var b_sepn := _b_sep_n
	var b_alix := _b_ali_x; var b_aliy := _b_ali_y; var b_aliz := _b_ali_z; var b_aliw := _b_ali_w
	var b_cohx := _b_coh_x; var b_cohy := _b_coh_y; var b_cohz := _b_coh_z
	var b_cnt := _b_cnt

	var n := 0
	var ln := 0
	for i in MAX_AGENTS:
		if a_act[i] == 0:
			continue
		act_l[n] = i
		var p: Vector3 = a_pos[i]
		var v: Vector3 = a_vel[i]
		var is_lead := a_role[i] == 1
		var lw := 1.9 if is_lead else 1.0
		b_px[n] = p.x; b_py[n] = p.y; b_pz[n] = p.z
		b_vx[n] = v.x * lw; b_vy[n] = v.y * lw; b_vz[n] = v.z * lw
		b_lw[n] = lw
		b_sepx[n] = 0.0; b_sepy[n] = 0.0; b_sepz[n] = 0.0; b_sepn[n] = 0
		b_alix[n] = 0.0; b_aliy[n] = 0.0; b_aliz[n] = 0.0; b_aliw[n] = 0.0
		b_cohx[n] = 0.0; b_cohy[n] = 0.0; b_cohz[n] = 0.0
		b_cnt[n] = 0
		if is_lead and ln < MAX_LEADERS:
			lead_l[ln] = i
			ln += 1
		n += 1
	_active_n = n
	_leader_n = ln
	if n < 2:
		_sort_prev_n = n
		if n == 1:
			s_idx[0] = 0
		return 0

	if _sort_prev_n != n:
		for k in n:
			s_idx[k] = k
		_sort_prev_n = n

	# Deterministic insertion sort on ascending X (O(N) on temporally coherent persistent order!)
	for k in range(1, n):
		var key_s := s_idx[k]
		var key_x := b_px[key_s]
		var j := k - 1
		while j >= 0 and b_px[s_idx[j]] > key_x:
			s_idx[j + 1] = s_idx[j]
			j -= 1
		s_idx[j + 1] = key_s

	var neighbor_sum := 0
	for sa in n:
		var a := s_idx[sa]
		var ax := b_px[a]; var ay := b_py[a]; var az := b_pz[a]
		var x_lim := ax + NEIGHBOR_RAD
		var lw_a := b_lw[a]
		var avxw := b_vx[a]; var avyw := b_vy[a]; var avzw := b_vz[a]
		var axw := ax * lw_a; var ayw := ay * lw_a; var azw := az * lw_a
		var a_sepx := b_sepx[a]; var a_sepy := b_sepy[a]; var a_sepz := b_sepz[a]; var a_sepn := b_sepn[a]
		var a_alix := b_alix[a]; var a_aliy := b_aliy[a]; var a_aliz := b_aliz[a]; var a_w := b_aliw[a]
		var a_cohx := b_cohx[a]; var a_cohy := b_cohy[a]; var a_cohz := b_cohz[a]
		var a_cnt := b_cnt[a]

		for sb in range(sa + 1, n):
			var b := s_idx[sb]
			var bx := b_px[b]
			if bx >= x_lim:
				break
			var bz := b_pz[b]
			var dz := az - bz
			if absf(dz) >= NEIGHBOR_RAD:
				continue
			var by := b_py[b]
			var dy := ay - by
			if absf(dy) >= NEIGHBOR_RAD:
				continue
			var dx := ax - bx
			var d2 := dx * dx + dy * dy + dz * dz
			if d2 < NEIGHBOR_RAD2:
				a_cnt += 1
				b_cnt[b] += 1
				var lw_b := b_lw[b]
				a_alix += b_vx[b]; a_aliy += b_vy[b]; a_aliz += b_vz[b]; a_w += lw_b
				b_alix[b] += avxw; b_aliy[b] += avyw; b_aliz[b] += avzw; b_aliw[b] += lw_a
				a_cohx += bx * lw_b; a_cohy += by * lw_b; a_cohz += bz * lw_b
				b_cohx[b] += axw; b_cohy[b] += ayw; b_cohz[b] += azw
				if d2 < SEP_RAD2:
					var inv_d := 1.0 / (d2 if d2 > 0.012 else 0.012)
					var sdx := dx; var sdy := dy; var sdz := dz
					if d2 < 1e-6:
						var ia := act_l[a]
						var ib := act_l[b]
						var ang_b := float((ia * 37 + ib * 17) & 255) * (TAU / 256.0)
						sdx = cos(ang_b) * 0.08; sdy = 0.012; sdz = sin(ang_b) * 0.08
					var fx := sdx * inv_d; var fy := sdy * inv_d; var fz := sdz * inv_d
					a_sepx += fx; a_sepy += fy; a_sepz += fz; a_sepn += 1
					b_sepx[b] -= fx; b_sepy[b] -= fy; b_sepz[b] -= fz; b_sepn[b] += 1

		b_sepx[a] = a_sepx; b_sepy[a] = a_sepy; b_sepz[a] = a_sepz; b_sepn[a] = a_sepn
		b_alix[a] = a_alix; b_aliy[a] = a_aliy; b_aliz[a] = a_aliz; b_aliw[a] = a_w
		b_cohx[a] = a_cohx; b_cohy[a] = a_cohy; b_cohz[a] = a_cohz
		b_cnt[a] = a_cnt
		neighbor_sum += a_cnt

	return neighbor_sum


func _step_substep(dt: float, t_fx: float, is_stress: bool) -> void:
	# On Web (live render only, never Desktop or presample_to), refresh O(N*k) Boids neighbor tables
	# at crisp 30Hz (agents move <0.08m vs 1.05m neighbor radius in 16ms) while keeping obstacle
	# avoidance, shield flanking, lead-intercept, FSM & integration at full 60Hz!
	var neighbor_sum: int
	if _is_web and (not _in_presample) and ((_web_frame & 1) == 1) and _boids_cached_n == _active_n and _active_n > 0:
		neighbor_sum = _flocking_neighbors
	else:
		neighbor_sum = _compute_boids_sweep_and_prune()
		_boids_cached_n = _active_n
	if _profile_id == PROFILE_CHAIN_ARC:
		_discover_relay_anchors()

	var fx_phase := clampf(t_fx / maxf(_fx_duration, 0.25), 0.0, 1.0)
	var caster_torso := _ck_pos + Vector3(0.0, 1.15, 0.0)
	var enemy_chest := _ek_pos + Vector3(0.0, 1.15, 0.0) if _ek_active else (_fx_origin + Vector3(0.0, 1.15, 0.0))
	var target_vel := _ek_vel if _ek_active else Vector3.ZERO
	var duel_mid := caster_torso.lerp(enemy_chest, 0.5)
	var threat_dir := enemy_chest - caster_torso
	if threat_dir.length_squared() > 1e-6:
		threat_dir = threat_dir.normalized()
	else:
		threat_dir = Vector3(cos(_ck_yaw), 0.0, -sin(_ck_yaw))

	# Profile Reynolds Boids weights
	var w_sep := 2.4
	var w_ali := 1.0
	var w_coh := 0.9
	match _profile_id:
		PROFILE_FLOCK_BOIDS:
			w_sep = 2.8; w_ali = 1.65; w_coh = 1.45
		PROFILE_ORBIT_SWARM:
			w_sep = 2.2; w_ali = 1.15; w_coh = 0.85
		PROFILE_HOMING:
			w_sep = 2.1; w_ali = 0.75; w_coh = 0.45
		PROFILE_CHAIN_ARC:
			w_sep = 2.4; w_ali = 0.65; w_coh = 0.50
		PROFILE_GUARD_AURA:
			w_sep = 2.6; w_ali = 0.95; w_coh = 0.70
		PROFILE_SHIELD_AVOID:
			w_sep = 2.5; w_ali = 1.10; w_coh = 0.65
		PROFILE_BLADE_SLIP:
			w_sep = 2.0; w_ali = 1.20; w_coh = 0.70
		PROFILE_VORTEX:
			w_sep = 2.1; w_ali = 0.80; w_coh = 0.60
		_:
			w_sep = 2.0; w_ali = 0.85; w_coh = 0.85

	if is_stress:
		w_sep = 1.6; w_ali = 0.6; w_coh = 0.6

	# Hoist per-substep invariants (drag, arena radius, blade slipstream AABB, clearance gate)
	var drag_norm := exp(-0.18 * dt)
	var drag_disp := exp(-0.45 * dt)
	var max_r := _arena_radius - 1.2
	var max_r2 := max_r * max_r
	var cyl_n := _cyl_pos.size()
	var cyl_min_r := _cyl_min_inner_r
	var hit_r := 0.82 if (_profile_id == PROFILE_HOMING or _profile_id == PROFILE_CHAIN_ARC) else 0.68
	var hit_r2 := hit_r * hit_r
	var lead_gain := 0.65 if _profile_id == PROFILE_FLOCK_BOIDS else 0.30

	var slip_r := 2.45 if _profile_id == PROFILE_BLADE_SLIP else 1.35
	var slip_on := (not is_stress) and _ck_active and (_ck_vbase.length_squared() > 0.1225 or _ck_vtip.length_squared() > 0.1225)
	var bs_min_x := minf(_ck_b0_sub.x, _ck_b1_sub.x) - slip_r
	var bs_max_x := maxf(_ck_b0_sub.x, _ck_b1_sub.x) + slip_r
	var bs_min_y := minf(_ck_b0_sub.y, _ck_b1_sub.y) - slip_r
	var bs_max_y := maxf(_ck_b0_sub.y, _ck_b1_sub.y) + slip_r
	var bs_min_z := minf(_ck_b0_sub.z, _ck_b1_sub.z) - slip_r
	var bs_max_z := maxf(_ck_b0_sub.z, _ck_b1_sub.z) + slip_r

	var st_g := 0; var st_h := 0; var st_e := 0; var st_d := 0
	var act_l := _active_list
	var a_pos := _a_pos; var a_vel := _a_vel; var a_acc := _a_acc
	var a_state := _a_state; var a_role := _a_role
	var a_mspd := _a_max_spd; var a_mfrc := _a_max_frc
	var a_phase := _a_phase; var a_age := _a_age; var a_st := _a_state_t
	var a_ecd := _a_evade_cd; var a_hcd := _a_hit_cd; var a_hdr := _a_hdr
	var b_sepn := _b_sep_n; var b_sepx := _b_sep_x; var b_sepy := _b_sep_y; var b_sepz := _b_sep_z
	var b_aliw := _b_ali_w; var b_alix := _b_ali_x; var b_aliy := _b_ali_y; var b_aliz := _b_ali_z
	var b_cohx := _b_coh_x; var b_cohy := _b_coh_y; var b_cohz := _b_coh_z
	var lead_l := _leader_list

	for ai in _active_n:
		var i: int = act_l[ai]
		var pi: Vector3 = a_pos[i]
		var vi: Vector3 = a_vel[i]
		var st: int = a_state[i]
		var role: int = a_role[i]
		var max_spd: float = a_mspd[i]
		var max_frc: float = a_mfrc[i]
		var max_frc2 := max_frc * max_frc
		var ph: float = a_phase[i]

		a_age[i] += dt
		a_st[i] += dt
		var ecd := a_ecd[i]
		if ecd > 0.0:
			a_ecd[i] = maxf(0.0, ecd - dt)
		var hcd := a_hcd[i]
		if hcd > 0.0:
			a_hcd[i] = maxf(0.0, hcd - dt)

		# 1. Resolve Sweep-and-Prune Reynolds Boids steering from pre-accumulated SOA (pure scalar!)
		var acc_x := 0.0; var acc_y := 0.0; var acc_z := 0.0
		if b_sepn[ai] > 0:
			var sx := b_sepx[ai]; var sy := b_sepy[ai]; var sz := b_sepz[ai]
			var sl2 := sx * sx + sy * sy + sz * sz
			if sl2 > 1e-8:
				var ss := max_spd / sqrt(sl2)
				var dsvx := sx * ss - vi.x; var dsvy := sy * ss - vi.y; var dsvz := sz * ss - vi.z
				var dl2 := dsvx * dsvx + dsvy * dsvy + dsvz * dsvz
				if dl2 > max_frc2:
					var ds_s := max_frc / sqrt(dl2)
					dsvx *= ds_s; dsvy *= ds_s; dsvz *= ds_s
				acc_x += dsvx * w_sep; acc_y += dsvy * w_sep; acc_z += dsvz * w_sep
		var aw := b_aliw[ai]
		if aw > 0.0:
			var inv_aw := 1.0 / aw
			var ax := b_alix[ai] * inv_aw; var ay := b_aliy[ai] * inv_aw; var az := b_aliz[ai] * inv_aw
			var al2 := ax * ax + ay * ay + az * az
			if al2 > 1e-6:
				var as_ := max_spd / sqrt(al2)
				var davx := ax * as_ - vi.x; var davy := ay * as_ - vi.y; var davz := az * as_ - vi.z
				var dl2 := davx * davx + davy * davy + davz * davz
				if dl2 > max_frc2:
					var da_s := max_frc / sqrt(dl2)
					davx *= da_s; davy *= da_s; davz *= da_s
				acc_x += davx * w_ali; acc_y += davy * w_ali; acc_z += davz * w_ali
			var tx := b_cohx[ai] * inv_aw - pi.x
			var ty := b_cohy[ai] * inv_aw - pi.y
			var tz := b_cohz[ai] * inv_aw - pi.z
			var td2 := tx * tx + ty * ty + tz * tz
			if td2 >= 1e-8:
				var cs := max_spd / sqrt(td2)
				var dcvx := tx * cs - vi.x; var dcvy := ty * cs - vi.y; var dcvz := tz * cs - vi.z
				var dl2 := dcvx * dcvx + dcvy * dcvy + dcvz * dcvz
				if dl2 > max_frc2:
					var dc_s := max_frc / sqrt(dl2)
					dcvx *= dc_s; dcvy *= dc_s; dcvz *= dc_s
				acc_x += dcvx * w_coh; acc_y += dcvy * w_coh; acc_z += dcvz * w_coh

		var acc := Vector3(acc_x, acc_y, acc_z)

		# Leader-follow cohesion for non-leader flockmates
		if role == 0 and _leader_n > 0 and not is_stress:
			var lead_idx := lead_l[i % _leader_n]
			var lp: Vector3 = a_pos[lead_idx]
			var lv: Vector3 = a_vel[lead_idx]
			var lv2 := lv.length_squared()
			var follow_pt := lp - (lv * (0.42 / sqrt(lv2)) if lv2 > 0.25 else Vector3.ZERO)
			var to_l := follow_pt - pi
			var ld2 := to_l.length_squared()
			if ld2 > 0.1225 and ld2 < 30.25:
				var des := to_l * ((max_spd * 0.9) / sqrt(ld2)) - vi
				var dl2 := des.length_squared()
				if dl2 > max_frc2:
					des *= max_frc / sqrt(dl2)
				acc += des * lead_gain

		# 2. Potential-Field Obstacle Avoidance + Gothic Heater Shield OBB Flanking
		_compute_obstacle_avoidance(i, pi, vi, max_frc, ph, st)
		acc += _tmp_avoid_frc

		# 3. 4-State Tactical FSM Transitions
		if _tmp_avoid_triggered:
			if st != STATE_EVADE:
				st = STATE_EVADE
				a_state[i] = STATE_EVADE
				a_st[i] = 0.0
			if a_ecd[i] <= 0.0:
				_evasions_total += 1
				a_ecd[i] = 0.42
		else:
			if st == STATE_EVADE:
				if a_st[i] >= 0.18:
					st = STATE_DISPERSE if fx_phase >= 0.78 else STATE_HUNT
					a_state[i] = st
					a_st[i] = 0.0
			elif st == STATE_GATHER:
				if t_fx >= _fx_hit_time * 0.85 or (fx_phase >= 0.14 and a_st[i] >= 0.12):
					st = STATE_HUNT
					a_state[i] = STATE_HUNT
					a_st[i] = 0.0
			elif st == STATE_HUNT:
				if fx_phase >= 0.80:
					st = STATE_DISPERSE
					a_state[i] = STATE_DISPERSE
					a_st[i] = 0.0
			elif st == STATE_DISPERSE:
				if fx_phase < 0.25 and a_st[i] >= 0.35:
					st = STATE_GATHER
					a_state[i] = STATE_GATHER
					a_st[i] = 0.0

		# 4. State-Specific & Profile-Specific Tactical Steering
		if is_stress:
			var ang_s := ph + _sim_time * 0.9
			var ring_pt := Vector3(cos(ang_s) * 4.2, _floor_y + 1.45 + sin(ang_s * 1.7) * 0.65, sin(ang_s) * 4.2)
			acc += _steer_seek(pi, vi, ring_pt, max_spd, max_frc) * 0.65
		elif st == STATE_GATHER:
			var g_ang := ph + _sim_time * 3.4
			var g_rad := 0.85 if _profile_id == PROFILE_BLADE_SLIP else 1.25
			var g_anchor := _ck_b1_sub if _profile_id == PROFILE_BLADE_SLIP else (caster_torso if _profile_id == PROFILE_GUARD_AURA else duel_mid.lerp(caster_torso, 0.55))
			var g_pt := g_anchor + Vector3(cos(g_ang) * g_rad, sin(g_ang * 1.3) * 0.45, sin(g_ang) * g_rad)
			acc += _steer_seek(pi, vi, g_pt, max_spd * 0.85, max_frc) * 1.15
		elif st == STATE_DISPERSE:
			var ox := pi.x - duel_mid.x
			var oz := pi.z - duel_mid.z
			var ol2 := ox * ox + oz * oz
			if ol2 < 1e-4:
				ox = cos(ph); oz = sin(ph)
			else:
				var inv_ol := 1.0 / sqrt(ol2)
				ox *= inv_ol; oz *= inv_ol
			var des_disp := Vector3(ox * 0.72 - oz * 0.48, 0.45 * 0.48, oz * 0.72 + ox * 0.48).normalized() * (max_spd * 0.62)
			var dd := des_disp - vi
			var lim := max_frc * 0.75
			var ddl2 := dd.length_squared()
			if ddl2 > lim * lim:
				dd *= lim / sqrt(ddl2)
			acc += dd
		elif st == STATE_EVADE:
			acc += _steer_seek(pi, vi, enemy_chest, max_spd * 0.65, max_frc) * 0.35
		else:
			acc += _compute_profile_hunt_force(i, pi, vi, max_spd, max_frc, ph, role, fx_phase, caster_torso, enemy_chest, target_vel, duel_mid, threat_dir)

		# 5. Blade Slipstream Entrainment (AABB-gated + motion-gated!)
		if slip_on and pi.x >= bs_min_x and pi.x <= bs_max_x and pi.z >= bs_min_z and pi.z <= bs_max_z and pi.y >= bs_min_y and pi.y <= bs_max_y:
			acc += _compute_blade_slipstream(pi, vi, max_spd, max_frc)

		# 6. Gentle Vertical Envelope & Arena Perimeter Containment
		if pi.y < _floor_y + 0.35:
			acc.y += (_floor_y + 0.45 - pi.y) * 26.0
		elif pi.y > _floor_y + 4.4:
			acc.y -= (pi.y - (_floor_y + 4.4)) * 14.0

		var horiz_r2 := pi.x * pi.x + pi.z * pi.z
		if horiz_r2 > max_r2:
			var hr := sqrt(horiz_r2)
			var pull := (hr - max_r) * 16.0 / hr
			acc.x -= pi.x * pull
			acc.z -= pi.z * pull

		# 7. Symplectic Euler Integration with Clamped Acceleration & Speed
		var acc_lim := max_frc * 2.15
		var acc_l2 := acc.length_squared()
		if acc_l2 > acc_lim * acc_lim:
			acc *= acc_lim / sqrt(acc_l2)
		a_acc[i] = acc
		var drag := drag_disp if st == STATE_DISPERSE else drag_norm
		vi.x = (vi.x + acc.x * dt) * drag
		vi.y = (vi.y + acc.y * dt) * drag
		vi.z = (vi.z + acc.z * dt) * drag
		var vl2 := vi.length_squared()
		if vl2 > max_spd * max_spd:
			vi *= max_spd / sqrt(vl2)
		if not vi.is_finite():
			vi = Vector3.ZERO
		pi.x += vi.x * dt
		pi.y += vi.y * dt
		pi.z += vi.z * dt

		# Hard floor & obstacle non-penetration safety projection (fast-path gated!)
		if pi.y < _floor_y + 0.06:
			pi.y = _floor_y + 0.06
			if vi.y < 0.0:
				vi.y = -vi.y * 0.35
		if _ek_shield_active or (cyl_n > 0 and (absf(pi.x) + absf(pi.z) + 0.08) >= cyl_min_r):
			pi = _enforce_hard_geometry_clearance(pi)
		if not pi.is_finite():
			pi = Vector3(_fx_origin.x, _floor_y + 1.15, _fx_origin.z)
			vi = Vector3.ZERO

		a_pos[i] = pi
		a_vel[i] = vi

		# 8. Intercept Hit Detection (Homing / Chain / Shield-Avoid / Blade-Slip / Flock)
		if (st == STATE_HUNT or st == STATE_EVADE) and a_hcd[i] <= 0.0 and not is_stress:
			if pi.distance_squared_to(enemy_chest) <= hit_r2:
				_intercept_hits += 1
				a_hcd[i] = 0.45
				a_hdr[i] = minf(a_hdr[i] + 0.55, 3.0)
				if _profile_id == PROFILE_HOMING and fx_phase > 0.45:
					st = STATE_DISPERSE
					a_state[i] = STATE_DISPERSE
					a_st[i] = 0.0

		if st == STATE_GATHER:
			st_g += 1
		elif st == STATE_HUNT:
			st_h += 1
		elif st == STATE_EVADE:
			st_e += 1
		else:
			st_d += 1

	_flocking_neighbors = neighbor_sum
	_active_agents_count = _active_n
	_state_gather = st_g
	_state_hunt = st_h
	_state_evade = st_e
	_state_disperse = st_d


func _compute_boids_for_agent(
	i: int,
	pi: Vector3,
	vi: Vector3,
	max_spd: float,
	max_frc: float,
	w_sep: float,
	w_ali: float,
	w_coh: float
) -> void:
	var cx: int = _a_cell_x[i]
	var cy: int = _a_cell_y[i]
	var cz: int = _a_cell_z[i]

	var sep := Vector3.ZERO
	var ali := Vector3.ZERO
	var coh := Vector3.ZERO
	var sep_n := 0
	var ali_w := 0.0
	var coh_w := 0.0
	var cnt := 0

	for dx in range(-1, 2):
		var nx := cx + dx
		var hx := nx * 73856093
		for dy in range(-1, 2):
			var ny := cy + dy
			var hxy := hx ^ (ny * 19349663)
			for dz in range(-1, 2):
				var nz := cz + dz
				var j: int = _grid_head[(hxy ^ (nz * 83492791)) & GRID_TABLE_MASK]
				while j >= 0:
					if j != i and _a_cell_x[j] == nx and _a_cell_y[j] == ny and _a_cell_z[j] == nz:
						var diff := pi - _a_pos[j]
						var d2 := diff.length_squared()
						if d2 < NEIGHBOR_RAD2:
							cnt += 1
							var lw := 1.9 if _a_role[j] == 1 else 1.0
							ali += _a_vel[j] * lw
							ali_w += lw
							coh += _a_pos[j] * lw
							coh_w += lw
							if d2 < SEP_RAD2:
								var inv_d := 1.0 / maxf(d2, 0.012)
								if d2 < 1e-6:
									var ang_b := float((i * 37 + j * 17) & 255) * (TAU / 256.0)
									diff = Vector3(cos(ang_b), 0.15, sin(ang_b)) * 0.08
								sep += diff * inv_d
								sep_n += 1
					j = _grid_next[j]

	var total := Vector3.ZERO
	if sep_n > 0 and sep.length_squared() > 1e-8:
		var sep_des := sep.normalized() * max_spd
		total += _clamp_len(sep_des - vi, max_frc) * w_sep
	if ali_w > 0.0:
		var ali_avg := ali / ali_w
		if ali_avg.length_squared() > 1e-6:
			var ali_des := ali_avg.normalized() * max_spd
			total += _clamp_len(ali_des - vi, max_frc) * w_ali
	if coh_w > 0.0:
		var center := coh / coh_w
		total += _steer_seek(pi, vi, center, max_spd, max_frc) * w_coh

	_tmp_boids_frc = total
	_tmp_boids_cnt = cnt


func _compute_profile_hunt_force(
	i: int,
	pi: Vector3,
	vi: Vector3,
	max_spd: float,
	max_frc: float,
	ph: float,
	role: int,
	fx_phase: float,
	caster_torso: Vector3,
	enemy_chest: Vector3,
	target_vel: Vector3,
	duel_mid: Vector3,
	threat_dir: Vector3
) -> Vector3:
	match _profile_id:
		PROFILE_HOMING:
			return _compute_lead_intercept(pi, vi, enemy_chest, target_vel, max_spd, max_frc, ph)

		PROFILE_ORBIT_SWARM:
			var orb_dir := 1.0 if (i & 1) == 0 else -1.0
			var ang := ph + _sim_time * (2.6 + 0.5 * float(role)) * orb_dir
			var rad := lerpf(1.95, 1.05, fx_phase) + 0.35 * sin(ph * 2.0 + _sim_time * 1.9)
			var y_h := _floor_y + 1.25 + 0.72 * sin(ang * 1.5 + ph)
			var orbit_center := duel_mid.lerp(enemy_chest, 0.38)
			var orb_pt := Vector3(orbit_center.x + cos(ang) * rad, y_h, orbit_center.z + sin(ang) * rad)
			var tang := Vector3(-sin(ang) * orb_dir, 0.0, cos(ang) * orb_dir) * (max_spd * 0.45)
			return _steer_seek(pi, vi, orb_pt, max_spd, max_frc) * 1.25 + _clamp_len(tang - vi * 0.35, max_frc * 0.45)

		PROFILE_BLADE_SLIP:
			# Converge tightly onto caster's blade wake and lash forward toward enemy on peak
			var u_b := clampf(float(i % 16) / 15.0, 0.05, 1.0)
			var blade_pt := _ck_b0_sub.lerp(_ck_b1_sub, u_b)
			var tip_spd := _ck_vtip.length()
			if tip_spd > 2.2:
				var wake_pt := blade_pt + _ck_vtip.normalized() * (0.35 + 0.55 * u_b)
				return _steer_seek(pi, vi, wake_pt, max_spd, max_frc) * 1.45
			var swirl_a := ph + _sim_time * 4.5
			var target_pt := blade_pt.lerp(enemy_chest, clampf(fx_phase * 0.55, 0.0, 0.55)) \
				+ Vector3(cos(swirl_a) * 0.42, sin(swirl_a * 1.3) * 0.32, sin(swirl_a) * 0.42)
			return _steer_seek(pi, vi, target_pt, max_spd, max_frc) * 1.15

		PROFILE_VORTEX:
			var core := Vector3(_fx_origin.x, maxf(_floor_y + 1.25, _fx_origin.y + 1.20), _fx_origin.z)
			var to_c := core - pi
			var dist := maxf(to_c.length(), 0.15)
			var rad_dir := to_c / dist
			var tang_v := Vector3(-rad_dir.z, 0.18 * sin(_sim_time * 3.0 + ph), rad_dir.x).normalized()
			# Collapse inward up to fx_phase=0.62, then radial slingshot outward!
			var pull_sign := 1.0 if fx_phase < 0.62 else -0.85
			var desired := (tang_v * 0.78 + rad_dir * (0.62 * pull_sign)).normalized() * max_spd
			return _clamp_len(desired - vi, max_frc) * 1.35

		PROFILE_SHIELD_AVOID:
			# Aggressive advance toward enemy chest/shield so shield OBB flanking dramatically parts the flow
			var lead := _compute_lead_intercept(pi, vi, enemy_chest, target_vel, max_spd, max_frc, ph)
			return lead * 1.10

		PROFILE_CHAIN_ARC:
			if _relay_n >= 2:
				var hop_count := _relay_n - 1
				var hop_idx := int(floor(fx_phase * float(hop_count) * 1.65 + float(i % hop_count))) % hop_count
				var p_dest: Vector3 = _relay_pts[hop_idx + 1]
				var p_src: Vector3 = _relay_pts[hop_idx]
				var seg := p_dest - p_src
				var seg_len := maxf(seg.length(), 0.25)
				var u_hop := clampf(fposmod(_sim_time * 2.4 + ph * 0.15, 1.0), 0.0, 1.0)
				var jitter := Vector3(sin(ph * 5.0 + _sim_time * 18.0), cos(ph * 3.7 + _sim_time * 15.0), sin(ph * 2.3 - _sim_time * 16.0)) * minf(0.32, seg_len * 0.12)
				var arc_pt := p_src.lerp(p_dest, u_hop) + jitter
				return _steer_seek(pi, vi, arc_pt, max_spd, max_frc) * 1.45
			return _compute_lead_intercept(pi, vi, enemy_chest, target_vel, max_spd, max_frc, ph)

		PROFILE_FLOCK_BOIDS:
			# Sweeping starling murmuration: alpha leaders carve 3D figure-8 sweeps above combat
			if role == 1:
				var t_s := _sim_time * 1.65 + ph * 0.35
				var sweep := Vector3(
					duel_mid.x + cos(t_s) * 2.8,
					_floor_y + 1.55 + sin(t_s * 2.0) * 0.75,
					duel_mid.z + sin(t_s * 1.5) * 2.3
				)
				return _steer_seek(pi, vi, sweep, max_spd, max_frc) * 1.15
			# Followers blend boids with gentle attraction toward duel theater
			return _steer_seek(pi, vi, duel_mid + Vector3(0.0, 0.35, 0.0), max_spd * 0.8, max_frc) * 0.38

		PROFILE_GUARD_AURA:
			# Sentinel formation orbiting caster, dynamically crowding toward threat_dir
			var ang := ph + _sim_time * 2.15
			var base_dir := Vector3(cos(ang), 0.0, sin(ang))
			var guard_dir := (base_dir + threat_dir * 0.58).normalized()
			var r_guard := 1.05 + 0.32 * sin(ph * 3.0 + _sim_time * 2.0)
			var y_guard := _floor_y + 1.18 + 0.55 * sin(ang * 2.0 + ph)
			var guard_pt := Vector3(caster_torso.x + guard_dir.x * r_guard, y_guard, caster_torso.z + guard_dir.z * r_guard)
			return _steer_seek(pi, vi, guard_pt, max_spd, max_frc) * 1.35

		_:
			# PROFILE_PASSIVE: serene floating constellation around effect center
			var ang := ph + _sim_time * 0.85
			var rad := 1.65 + 0.85 * sin(ph * 1.3)
			var pt := Vector3(_fx_origin.x + cos(ang) * rad, _floor_y + 1.35 + 0.55 * sin(ang * 1.4), _fx_origin.z + sin(ang) * rad)
			return _steer_seek(pi, vi, pt, max_spd * 0.72, max_frc) * 0.65


func _compute_lead_intercept(
	pi: Vector3,
	vi: Vector3,
	target_pos: Vector3,
	target_vel: Vector3,
	max_spd: float,
	max_frc: float,
	ph: float
) -> Vector3:
	var to_t := target_pos - pi
	var dist := to_t.length()
	var spd := maxf(vi.length(), max_spd * 0.72)
	var t_lead := clampf(dist / maxf(spd, 0.5), 0.0, 0.55)
	var p_lead := target_pos + target_vel * t_lead

	# Slight organic corkscrew dispersion when far so swarm converges like living projectiles
	if dist > 1.2:
		var spread := minf(0.45, (dist - 1.2) * 0.14)
		var ang := ph + _sim_time * 5.0
		p_lead.y += sin(ang) * spread
		p_lead.z += cos(ang) * spread

	var seek_f := Vector3.ZERO
	var to_l := p_lead - pi
	var ld2 := to_l.length_squared()
	if ld2 >= 1e-8:
		seek_f = to_l * (max_spd / sqrt(ld2)) - vi
		var sfl2 := seek_f.length_squared()
		if sfl2 > max_frc * max_frc:
			seek_f *= max_frc / sqrt(sfl2)
		seek_f *= 1.25

	# Proportional Navigation (PN) lateral acceleration
	if dist > 0.12:
		var r_hat := to_t / dist
		var v_rel := target_vel - vi
		var omega_los := to_t.cross(v_rel) / maxf(dist * dist, 0.08)
		var v_close := maxf(-r_hat.dot(v_rel), spd * 0.5)
		var pn_f := omega_los.cross(r_hat) * (3.2 * v_close)
		var pn_lim := max_frc * 1.35
		var pnl2 := pn_f.length_squared()
		if pnl2 > pn_lim * pn_lim:
			pn_f *= pn_lim / sqrt(pnl2)
		seek_f += pn_f

	return seek_f


static func _steer_seek(pi: Vector3, vi: Vector3, target: Vector3, max_spd: float, max_frc: float) -> Vector3:
	var to_t := target - pi
	var d2 := to_t.length_squared()
	if d2 < 1e-8:
		return Vector3.ZERO
	var st := to_t * (max_spd / sqrt(d2)) - vi
	var l2 := st.length_squared()
	if l2 > max_frc * max_frc:
		return st * (max_frc / sqrt(l2))
	return st


# ==============================================================================
# 9. Potential-Field Obstacle Avoidance & Gothic Heater Shield OBB Flanking
# ==============================================================================

func _compute_obstacle_avoidance(
	i: int,
	pi: Vector3,
	vi: Vector3,
	max_frc: float,
	ph: float,
	st: int
) -> void:
	var spd := vi.length()
	var dir := (vi / spd) if spd > 0.15 else Vector3(cos(ph), 0.0, sin(ph))
	var look_len := clampf(spd * 0.14, 0.30, 0.75) if st == STATE_GATHER else clampf(spd * 0.24, 0.55, 1.95)
	var p_ahead := pi + dir * look_len

	var frc := Vector3.ZERO
	var triggered := false
	var shield_hit := false
	var gain := 1.65 if _profile_id == PROFILE_SHIELD_AVOID else 1.15
	var side_pref := 1.0 if ((i & 1) == 0) else -1.0

	var p_l1 := absf(pi.x) + absf(pi.z) + look_len

	# 1..3. Static Arena Colliders (Single combined L1 early-out skips all 3 loops in duel center!)
	if p_l1 + 0.85 >= _static_min_inner_r:
		var p_r_look := sqrt(pi.x * pi.x + pi.z * pi.z) + look_len

		# 1. Pillars & Braziers (Sorted Early-Break)
		var cyl_n := _cyl_pos.size()
		if cyl_n > 0 and p_r_look + 0.68 >= _cyl_min_inner_r:
			var p_r_cyl := p_r_look + 0.68
			for ci in cyl_n:
				if p_r_cyl < _cyl_inner_r[ci]:
					break
				var cp: Vector3 = _cyl_pos[ci]
				var ch: float = _cyl_h[ci]
				if pi.y < cp.y - 0.25 or pi.y > cp.y + ch + 0.45:
					continue
				var cr: float = _cyl_max_r[ci]
				var clear_r := cr + 0.68
				var ax := pi.x - cp.x
				var az := pi.z - cp.z
				var sx := p_ahead.x - pi.x
				var sz := p_ahead.z - pi.z
				var seg_l2 := sx * sx + sz * sz
				var u := 0.0
				if seg_l2 > 1e-6:
					u = clampf(-(ax * sx + az * sz) / seg_l2, 0.0, 1.0)
				var qx := ax + sx * u
				var qz := az + sz * u
				var d2 := qx * qx + qz * qz
				if d2 < clear_r * clear_r:
					var dist := sqrt(maxf(d2, 1e-6))
					var pen := clampf(1.0 - (dist - cr) / 0.68, 0.0, 1.6)
					var nx := qx / dist
					var nz := qz / dist
					var cross_y := dir.x * nz - dir.z * nx
					var flank_s := 1.0 if cross_y > 0.08 else (-1.0 if cross_y < -0.08 else side_pref)
					var tx := -nz * flank_s
					var tz := nx * flank_s
					var push := (max_frc * 1.45) * (0.45 + pen * 1.45) * gain
					frc.x += (nx * 0.72 + tx * 0.68) * push
					frc.z += (nz * 0.72 + tz * 0.68) * push
					if _cyl_is_brazier[ci] == 1:
						frc.y += push * 0.25
					triggered = true

		# 2. Fallen Column Drums (Sorted Early-Break)
		var drum_n := _drum_a.size()
		if drum_n > 0 and p_r_look + 0.85 >= _drum_min_inner_r:
			var p_r_drum := p_r_look + 0.85
			for di in drum_n:
				if p_r_drum < _drum_inner_r[di]:
					break
				var dm: Vector3 = _drum_mid[di]
				var b_rad: float = _drum_bound_r[di] + 0.85
				if pi.distance_squared_to(dm) > b_rad * b_rad and p_ahead.distance_squared_to(dm) > b_rad * b_rad:
					continue
				var da: Vector3 = _drum_a[di]
				var db: Vector3 = _drum_b[di]
				var ab := db - da
				var ab2 := maxf(ab.length_squared(), 1e-6)
				var ut := clampf((p_ahead - da).dot(ab) / ab2, 0.0, 1.0)
				var closest := da + ab * ut
				var diff := p_ahead - closest
				var d2 := diff.length_squared()
				var clear_r: float = _drum_rad[di] + 0.55
				if d2 < clear_r * clear_r:
					var dist := sqrt(maxf(d2, 1e-6))
					var n := diff / dist
					var pen := clampf(1.0 - (dist - _drum_rad[di]) / 0.55, 0.0, 1.5)
					frc += (n + Vector3(0.0, 0.45, 0.0)).normalized() * (max_frc * (0.55 + pen * 1.2) * gain)
					triggered = true

		# 3. Masonry Slabs, Plinths & Perimeter Curbs (Sorted Early-Break)
		var box_n := _box_pos.size()
		if box_n > 0 and p_r_look + 0.75 >= _box_min_inner_r:
			var p_r_box := p_r_look + 0.75
			for bi in box_n:
				if p_r_box < _box_inner_r[bi]:
					break
				var bp: Vector3 = _box_pos[bi]
				var br: float = _box_bound_r[bi] + 0.75
				if pi.distance_squared_to(bp) > br * br and p_ahead.distance_squared_to(bp) > br * br:
					continue
				var bh: Vector3 = _box_half[bi]
				var c_y: float = _box_cos[bi]
				var s_y: float = _box_sin[bi]
				var d_rel := p_ahead - bp
				var lx := d_rel.x * c_y - d_rel.z * s_y
				var lz := d_rel.x * s_y + d_rel.z * c_y
				var ly := d_rel.y
				var pad := 0.42
				if absf(lx) < bh.x + pad and absf(ly) < bh.y + pad and absf(lz) < bh.z + pad:
					var cx_l := clampf(lx, -bh.x, bh.x)
					var cy_l := clampf(ly, -bh.y, bh.y)
					var cz_l := clampf(lz, -bh.z, bh.z)
					var nl := Vector3(lx - cx_l, ly - cy_l, lz - cz_l)
					if nl.length_squared() < 1e-6:
						nl = Vector3(0.0, 1.0, 0.0)
					else:
						nl = nl.normalized()
					var nw := Vector3(nl.x * c_y + nl.z * s_y, maxf(nl.y, 0.35), -nl.x * s_y + nl.z * c_y).normalized()
					frc += nw * (max_frc * 1.15 * gain)
					triggered = true

	# 4. Active Gothic Heater Shield OBB Flanking (Bounding-Sphere Gated)
	if _ek_shield_active:
		var sh_r := look_len + 1.85
		if pi.distance_squared_to(_ek_shield_pos) <= sh_r * sh_r:
			var sh_f := _shield_obb_flank_force(
				pi, p_ahead, dir, max_frc, gain, side_pref,
				_ek_shield_pos, _ek_shield_r, _ek_shield_u, _ek_shield_n, _ek_shield_half
			)
			if sh_f.length_squared() > 1e-4:
				frc += sh_f
				triggered = true
				shield_hit = true

	if _ck_shield_active:
		var sh_r := look_len + 1.85
		if pi.distance_squared_to(_ck_shield_pos) <= sh_r * sh_r:
			var sh_f2 := _shield_obb_flank_force(
				pi, p_ahead, dir, max_frc, gain * 0.85, side_pref,
				_ck_shield_pos, _ck_shield_r, _ck_shield_u, _ck_shield_n, _ck_shield_half
			)
			if sh_f2.length_squared() > 1e-4:
				frc += sh_f2
				triggered = true
				shield_hit = true

	# 5. Gentle Knight Torso Capsule Clearance (keeps caster/enemy silhouettes crisp)
	if _ck_active and _profile_id != PROFILE_GUARD_AURA and _profile_id != PROFILE_BLADE_SLIP:
		var dc_x := pi.x - _ck_pos.x
		var dc_z := pi.z - _ck_pos.z
		var dc2 := dc_x * dc_x + dc_z * dc_z
		var kc_r := _ck_rad + 0.32
		if dc2 < kc_r * kc_r and pi.y < _ck_pos.y + _ck_h + 0.2:
			var dist := sqrt(maxf(dc2, 1e-6))
			frc.x += (dc_x / dist) * max_frc * 0.55
			frc.z += (dc_z / dist) * max_frc * 0.55

	if _ek_active and (_profile_id == PROFILE_SHIELD_AVOID or _profile_id == PROFILE_GUARD_AURA):
		var de_x := pi.x - _ek_pos.x
		var de_z := pi.z - _ek_pos.z
		var de2 := de_x * de_x + de_z * de_z
		var ke_r := _ek_rad + 0.36
		if de2 < ke_r * ke_r and pi.y < _ek_pos.y + _ek_h + 0.2:
			var dist := sqrt(maxf(de2, 1e-6))
			frc.x += (de_x / dist) * max_frc * 0.65
			frc.z += (de_z / dist) * max_frc * 0.65

	var fl2 := frc.length_squared()
	if fl2 <= 1e-8:
		_tmp_avoid_frc = Vector3.ZERO
		_tmp_avoid_triggered = false
		_tmp_shield_triggered = false
		return
	var lim := max_frc * 2.2
	if fl2 > lim * lim:
		frc *= lim / sqrt(fl2)
	_tmp_avoid_frc = frc
	_tmp_avoid_triggered = triggered and (fl2 > 3.24 or shield_hit)
	_tmp_shield_triggered = shield_hit


func _shield_obb_flank_force(
	pi: Vector3,
	p_ahead: Vector3,
	dir: Vector3,
	max_frc: float,
	gain: float,
	side_pref: float,
	s_pos: Vector3,
	s_r: Vector3,
	s_u: Vector3,
	s_n: Vector3,
	s_half: Vector3
) -> Vector3:
	# Check midpoint between current position & look-ahead feeler in shield OBB local coordinates
	var d_cur := pi - s_pos
	var d_ah := p_ahead - s_pos
	var lx0 := d_cur.dot(s_r)
	var ly0 := d_cur.dot(s_u)
	var lz0 := d_cur.dot(s_n)
	var lx1 := d_ah.dot(s_r)
	var ly1 := d_ah.dot(s_u)
	var lz1 := d_ah.dot(s_n)

	# Closest parametric sample along feeler in Z (shield normal direction)
	var t_plane := 0.5
	var dz := lz1 - lz0
	if absf(dz) > 1e-4:
		t_plane = clampf(-lz0 / dz, 0.0, 1.0)
	var lx := lerpf(lx0, lx1, t_plane)
	var ly := lerpf(ly0, ly1, t_plane)
	var lz := lerpf(lz0, lz1, t_plane)

	var pad_xy := 0.58
	var pad_z := 1.05
	var near_cur := absf(lx0) < s_half.x + pad_xy and absf(ly0) < s_half.y + pad_xy and absf(lz0) < s_half.z + pad_z
	var near_hit := absf(lx) < s_half.x + pad_xy and absf(ly) < s_half.y + pad_xy and absf(lz) < s_half.z + pad_z
	if not (near_cur or near_hit):
		return Vector3.ZERO

	# Only strongly flank if close or moving toward shield face
	var approaching := dir.dot(s_n) * signf(lz0 if absf(lz0) > 0.02 else 1.0) < 0.25
	if not approaching and absf(lz0) > s_half.z + 0.42:
		return Vector3.ZERO

	var flank_sign := 1.0 if lx0 > 0.04 else (-1.0 if lx0 < -0.04 else side_pref)
	var normal_sign := 1.0 if lz0 >= 0.0 else -1.0
	var vault_bias := 0.62 if ly0 > 0.05 else 0.28
	var proximity := clampf(1.0 - absf(lz) / (s_half.z + pad_z), 0.2, 1.4)

	var flank_dir := (s_r * (flank_sign * 1.15) + s_u * vault_bias + s_n * (normal_sign * 0.85)).normalized()
	return flank_dir * (max_frc * (1.35 + proximity * 1.25) * gain)


func _enforce_hard_geometry_clearance(pi: Vector3) -> Vector3:
	var p := pi
	# 1. Hard cylinder clearance (Exact L1 Radial Early-Out + Sorted Early-Break)
	var cyl_n := _cyl_pos.size()
	if cyl_n > 0 and (absf(p.x) + absf(p.z) + 0.08) >= _cyl_min_inner_r:
		var p_r := sqrt(p.x * p.x + p.z * p.z) + 0.08
		for ci in cyl_n:
			if p_r < _cyl_inner_r[ci]:
				break
			var cp: Vector3 = _cyl_pos[ci]
			var ch: float = _cyl_h[ci]
			if p.y < cp.y - 0.1 or p.y > cp.y + ch + 0.15:
				continue
			var cr: float = _cyl_max_r[ci] + 0.08
			var dx := p.x - cp.x
			var dz := p.z - cp.z
			var d2 := dx * dx + dz * dz
			if d2 < cr * cr:
				var dist := sqrt(d2)
				var nx := dx / dist if d2 > 1e-8 else 1.0
				var nz := dz / dist if d2 > 1e-8 else 0.0
				p.x = cp.x + nx * cr
				p.z = cp.z + nz * cr

	# 2. Hard enemy & caster shield OBB clearance (fast radial reject first)
	if _ek_shield_active:
		var d := p - _ek_shield_pos
		if d.length_squared() < 1.0:
			var lx := d.dot(_ek_shield_r)
			var ly := d.dot(_ek_shield_u)
			var lz := d.dot(_ek_shield_n)
			var hx: float = _ek_shield_half.x + 0.06
			var hy: float = _ek_shield_half.y + 0.06
			var hz: float = _ek_shield_half.z + 0.08
			if absf(lx) < hx and absf(ly) < hy and absf(lz) < hz:
				var push_n := 1.0 if lz >= 0.0 else -1.0
				p += _ek_shield_n * (push_n * (hz - absf(lz) + 0.04))

	if _ck_shield_active:
		var d := p - _ck_shield_pos
		if d.length_squared() < 1.0:
			var lx := d.dot(_ck_shield_r)
			var ly := d.dot(_ck_shield_u)
			var lz := d.dot(_ck_shield_n)
			var hx: float = _ck_shield_half.x + 0.06
			var hy: float = _ck_shield_half.y + 0.06
			var hz: float = _ck_shield_half.z + 0.08
			if absf(lx) < hx and absf(ly) < hy and absf(lz) < hz:
				var push_n := 1.0 if lz >= 0.0 else -1.0
				p += _ck_shield_n * (push_n * (hz - absf(lz) + 0.04))

	# 3. Hard fallen column drum capsule clearance
	var drum_n := _drum_a.size()
	if drum_n > 0 and (absf(p.x) + absf(p.z) + 0.08) >= _drum_min_inner_r:
		var p_r := sqrt(p.x * p.x + p.z * p.z) + 0.08
		for di in drum_n:
			if p_r < _drum_inner_r[di]:
				break
			var mid: Vector3 = _drum_mid[di]
			var br: float = _drum_bound_r[di] + 0.08
			if p.distance_squared_to(mid) > br * br:
				continue
			var da: Vector3 = _drum_a[di]
			var db: Vector3 = _drum_b[di]
			var ab := db - da
			var ab2 := maxf(ab.length_squared(), 1e-6)
			var t := clampf((p - da).dot(ab) / ab2, 0.0, 1.0)
			var q := da + ab * t
			var diff := p - q
			var dr := _drum_rad[di] + 0.08
			var d2 := diff.length_squared()
			if d2 < dr * dr:
				var dist := sqrt(d2)
				var n := diff / dist if d2 > 1e-8 else Vector3.UP
				p = q + n * dr

	# 4. Hard plinth / masonry box OBB clearance
	var box_n := _box_pos.size()
	if box_n > 0 and (absf(p.x) + absf(p.z) + 0.08) >= _box_min_inner_r:
		var p_r := sqrt(p.x * p.x + p.z * p.z) + 0.08
		for bi in box_n:
			if p_r < _box_inner_r[bi]:
				break
			var bp: Vector3 = _box_pos[bi]
			var br: float = _box_bound_r[bi] + 0.08
			if p.distance_squared_to(bp) > br * br:
				continue
			var bh: Vector3 = _box_half[bi]
			var ca: float = _box_cos[bi]
			var sa: float = _box_sin[bi]
			var rel := p - bp
			var lx := rel.x * ca - rel.z * sa
			var ly := rel.y
			var lz := rel.x * sa + rel.z * ca
			var hx := bh.x + 0.08; var hy := bh.y + 0.08; var hz := bh.z + 0.08
			if absf(lx) < hx and absf(ly) < hy and absf(lz) < hz:
				var ox := hx - absf(lx); var oy := hy - absf(ly); var oz := hz - absf(lz)
				if oy <= ox and oy <= oz:
					ly = hy if ly >= 0.0 else -hy
				elif ox <= oz:
					lx = hx if lx >= 0.0 else -hx
				else:
					lz = hz if lz >= 0.0 else -hz
				p = Vector3(bp.x + lx * ca + lz * sa, bp.y + ly, bp.z - lx * sa + lz * ca)

	# 5. Floor & outer arena perimeter containment
	var y_min := _floor_y + 0.06
	if p.y < y_min:
		p.y = y_min
	var r_lim := maxf(4.0, _arena_radius - 0.85)
	var hr2 := p.x * p.x + p.z * p.z
	if hr2 > r_lim * r_lim:
		var rs := r_lim / sqrt(hr2)
		p.x *= rs; p.z *= rs

	return p


# ==============================================================================
# 10. Swept Blade Slipstream Entrainment
# ==============================================================================

func _compute_blade_slipstream(pi: Vector3, vi: Vector3, max_spd: float, max_frc: float) -> Vector3:
	var slip_r := 2.45 if _profile_id == PROFILE_BLADE_SLIP else 1.35
	var slip_w := 1.85 if _profile_id == PROFILE_BLADE_SLIP else 0.55
	var total := Vector3.ZERO

	if _ck_active:
		var ab := _ck_b1_sub - _ck_b0_sub
		var ab2 := maxf(ab.length_squared(), 1e-6)
		var u := clampf((pi - _ck_b0_sub).dot(ab) / ab2, 0.0, 1.0)
		var q := _ck_b0_sub + ab * u
		var diff := pi - q
		var d2 := diff.length_squared()
		if d2 < slip_r * slip_r:
			var v_blade := _ck_vbase.lerp(_ck_vtip, u)
			var b_spd := v_blade.length()
			if b_spd > 0.35:
				var dist := sqrt(maxf(d2, 1e-6))
				var falloff := pow(maxf(0.0, 1.0 - dist / slip_r), 1.4)
				var blade_dir := ab / sqrt(ab2)
				var vortex := blade_dir.cross(diff)
				var v_dir := vortex.normalized() if vortex.length_squared() > 1e-6 else Vector3.UP
				var target_v := _clamp_len(v_blade * 0.92 + v_dir * minf(b_spd * 0.25, 3.5), max_spd)
				total += _clamp_len(target_v - vi, max_frc * 1.65) * (falloff * slip_w)

	return total


# ==============================================================================
# 11. Multi-Hop Chain-Arc Relay Discovery & Synapse Link Network Builder
# ==============================================================================

func _discover_relay_anchors() -> void:
	_relay_n = 0
	var p0 := _ck_b1_sub if _ck_active else (_fx_origin + Vector3(0.0, 1.2, 0.0))
	_relay_pts[0] = p0
	_relay_n = 1

	if _ek_active:
		_relay_pts[1] = _ek_pos + Vector3(0.0, 1.18, 0.0)
		_relay_n = 2

	var cyl_n := _cyl_pos.size()
	if cyl_n <= 0:
		return
	if _relay_used.size() < cyl_n:
		_relay_used.resize(cyl_n)
	for k in cyl_n:
		_relay_used[k] = 0

	var max_hops := mini(MAX_RELAY_ANCHORS, 2 + mini(cyl_n, 4))
	while _relay_n < max_hops:
		var prev_p: Vector3 = _relay_pts[_relay_n - 1]
		var best_ci := -1
		var best_d2 := 16.0 * 16.0
		for ci in cyl_n:
			if _relay_used[ci] != 0:
				continue
			var anchor_p := Vector3(_cyl_pos[ci].x, _cyl_bowl_y[ci], _cyl_pos[ci].z)
			var d2 := prev_p.distance_squared_to(anchor_p)
			if d2 < best_d2 and d2 > 0.25:
				best_d2 = d2
				best_ci = ci
		if best_ci < 0:
			break
		_relay_used[best_ci] = 1
		_relay_pts[_relay_n] = Vector3(_cyl_pos[best_ci].x, _cyl_bowl_y[best_ci], _cyl_pos[best_ci].z)
		_relay_n += 1


func _add_link(
	a: Vector3,
	b: Vector3,
	width: float,
	alpha: float,
	hdr: float,
	style: int,
	phase: float,
	col: Color
) -> void:
	if _active_links_count >= MAX_LINKS:
		return
	if _is_bad_v3(a) or _is_bad_v3(b):
		return
	var d2 := a.distance_squared_to(b)
	if d2 < 0.0025 or d2 > 625.0:
		return
	var li := _active_links_count
	_l_a[li] = a
	_l_b[li] = b
	_l_width[li] = width
	_l_alpha[li] = alpha
	_l_hdr[li] = hdr
	_l_style[li] = style
	_l_phase[li] = phase
	_l_cr[li] = col.r
	_l_cg[li] = col.g
	_l_cb[li] = col.b
	_links_owner_agent[li] = -1
	_active_links_count += 1


func _build_synapse_links(t_fx: float, is_stress: bool) -> void:
	_active_links_count = 0
	if is_stress or _link_budget <= 0 or _active_n <= 1:
		return

	var budget := mini(_link_budget, MAX_LINKS)
	var fx_phase := clampf(t_fx / maxf(_fx_duration, 0.25), 0.0, 1.0)
	var env_alpha := smoothstep(0.0, 0.10, fx_phase + 0.04) * (1.0 - smoothstep(0.84, 1.0, fx_phase))
	if env_alpha <= 0.04:
		env_alpha = 0.20

	# 1. PROFILE_CHAIN_ARC: Delicate multi-hop electric relay arcs (blade -> enemy -> braziers/pillars) + tight local spark jumps
	if _profile_id == PROFILE_CHAIN_ARC:
		if _relay_n >= 2:
			for ri in _relay_n - 1:
				if _active_links_count >= budget:
					break
				var pa: Vector3 = _relay_pts[ri]
				var pb: Vector3 = _relay_pts[ri + 1]
				# Crisp delicate primary relay arc (radius ~0.014..0.022m, moderate HDR 1.5..2.1)
				_add_link(pa, pb, 0.036, 0.78 * env_alpha, 2.05, LINK_STYLE_ARC, float(ri) * 1.37 + _sim_time * 3.4, _col_primary)
				if _active_links_count + 1 < budget:
					var mid := pa.lerp(pb, 0.5) + Vector3(0.0, 0.16 * sin(_sim_time * 14.0 + float(ri)), 0.14 * cos(_sim_time * 11.0 + float(ri)))
					_add_link(pa, mid, 0.022, 0.52 * env_alpha, 1.55, LINK_STYLE_ARC, float(ri) * 2.1 + _sim_time * 4.4, _col_secondary)
					_add_link(mid, pb, 0.022, 0.52 * env_alpha, 1.55, LINK_STYLE_ARC, float(ri) * 2.7 + _sim_time * 4.4, _col_secondary)

		# Short local electric jumps from fastest agents near relay anchors (<= 1.25m, never cross-screen webs)
		var jump_r2 := 1.25 * 1.25
		for ai in _active_n:
			if _active_links_count >= budget:
				break
			var idx: int = _active_list[ai]
			if _a_role[idx] == 0 and (idx & 1) != 0:
				continue
			var ap: Vector3 = _a_pos[idx]
			var best_ri := -1
			var best_d2 := jump_r2
			for ri in _relay_n:
				var d2 := ap.distance_squared_to(_relay_pts[ri])
				if d2 > 0.06 and d2 < best_d2:
					best_d2 = d2
					best_ri = ri
			if best_ri >= 0:
				var fall := 1.0 - sqrt(best_d2) / 1.25
				_add_link(ap, _relay_pts[best_ri], lerpf(0.018, 0.028, fall), (0.35 + 0.35 * fall) * env_alpha, lerpf(1.40, 1.95, fall), LINK_STYLE_ARC, float(idx) * 0.41 + _sim_time * 3.8, _col_primary)
		return

	# 2. PROFILE_ORBIT_SWARM & PROFILE_GUARD_AURA: Subtle delicate constellation / rune threads (<= 1.35m, max 18..28 links)
	if _profile_id == PROFILE_ORBIT_SWARM or _profile_id == PROFILE_GUARD_AURA:
		var max_const_links := mini(budget, 26 if _profile_id == PROFILE_ORBIT_SWARM else 22)
		var max_d2 := 1.35 * 1.35
		for li in _leader_n:
			if _active_links_count >= max_const_links:
				break
			var idx: int = _leader_list[li]
			var lp: Vector3 = _a_pos[idx]
			var cx: int = _a_cell_x[idx]
			var cy: int = _a_cell_y[idx]
			var cz: int = _a_cell_z[idx]
			var per_lead := 0
			for dx in range(-1, 2):
				var nx := cx + dx
				var hx := nx * 73856093
				for dy in range(-1, 2):
					var ny := cy + dy
					var hxy := hx ^ (ny * 19349663)
					for dz in range(-1, 2):
						var nz := cz + dz
						var j: int = _grid_head[(hxy ^ (nz * 83492791)) & GRID_TABLE_MASK]
						while j >= 0 and per_lead < 3 and _active_links_count < max_const_links:
							if j > idx and _a_cell_x[j] == nx and _a_cell_y[j] == ny and _a_cell_z[j] == nz:
								var d2 := lp.distance_squared_to(_a_pos[j])
								if d2 > 0.09 and d2 < max_d2:
									var f := 1.0 - sqrt(d2) / 1.35
									var w := lerpf(0.014, 0.024, f)
									var col := _col_primary.lerp(_col_secondary, 0.45)
									_add_link(lp, _a_pos[j], w, (0.28 + 0.32 * f) * env_alpha, lerpf(0.55, 0.95, f), LINK_STYLE_SYNAPSE, float(idx + j) * 0.37 + _sim_time * 1.8, col)
									per_lead += 1
							j = _grid_next[j]
		return

	# 3. ALL OTHER PROFILES (homing_intercept, blade_slipstream, vortex_converge, shield_flow_avoid, flock_murmuration, passive):
	#    Sleek velocity motion-ribbon tails trailing behind fastest/evading agents — ZERO spiderweb triangulation!
	var act_l := _active_list
	var a_pos := _a_pos; var a_vel := _a_vel; var a_acc := _a_acc
	var a_state := _a_state; var a_phase := _a_phase
	var a_cr := _a_cr; var a_cg := _a_cg; var a_cb := _a_cb
	var la := _l_a; var lb := _l_b; var lw := _l_width; var lalp := _l_alpha
	var lhdr := _l_hdr; var lsty := _l_style; var lph := _l_phase
	var lcr := _l_cr; var lcg := _l_cg; var lcb := _l_cb; var lown := _links_owner_agent
	var sec_r := _col_secondary.r; var sec_g := _col_secondary.g; var sec_b := _col_secondary.b
	var fl_min := _floor_y + 0.04
	var st16 := _sim_time * 1.6
	var lc := 0
	for ai in _active_n:
		if lc >= budget:
			break
		var idx: int = act_l[ai]
		var vi: Vector3 = a_vel[idx]
		var spd2 := vi.x * vi.x + vi.y * vi.y + vi.z * vi.z
		if spd2 < 1.3225:
			continue
		var spd := sqrt(spd2)
		var inv_spd := 1.0 / spd
		var vdx := vi.x * inv_spd; var vdy := vi.y * inv_spd; var vdz := vi.z * inv_spd
		var pi: Vector3 = a_pos[idx]
		var st: int = a_state[idx]
		var tail_len := clampf(spd * 0.055, 0.18, 0.68)
		# Slight curvature along lateral acceleration so homing/flanking/vortex tails bend organically
		var ac: Vector3 = a_acc[idx]
		var ac_dot := ac.x * vdx + ac.y * vdy + ac.z * vdz
		var c_scale := -0.0022 * tail_len
		var cox := (ac.x - vdx * ac_dot) * c_scale
		var coy := (ac.y - vdy * ac_dot) * c_scale
		var coz := (ac.z - vdz * ac_dot) * c_scale
		var col2 := cox * cox + coy * coy + coz * coz
		var c_lim := tail_len * 0.22
		if col2 > c_lim * c_lim:
			var cs := c_lim / sqrt(col2)
			cox *= cs; coy *= cs; coz *= cs
		var tx := pi.x - vdx * tail_len + cox
		var ty := pi.y - vdy * tail_len + coy
		if ty < fl_min:
			ty = fl_min
		var tz := pi.z - vdz * tail_len + coz
		var ddx := pi.x - tx; var ddy := pi.y - ty; var ddz := pi.z - tz
		var d2 := ddx * ddx + ddy * ddy + ddz * ddz
		if d2 < 0.0025 or d2 > 625.0:
			continue
		var spd_n := clampf((spd - 1.15) * 0.1, 0.0, 1.0)
		var cr := a_cr[idx]; var cg := a_cg[idx]; var cb := a_cb[idx]
		if st == STATE_EVADE:
			cr = lerpf(cr, sec_r, 0.38)
			cg = lerpf(cg, sec_g, 0.38)
			cb = lerpf(cb, sec_b, 0.38)
		la[lc] = Vector3(tx, ty, tz)
		lb[lc] = pi
		lw[lc] = lerpf(0.018, 0.032, spd_n)
		lalp[lc] = (0.40 + 0.32 * spd_n) * env_alpha * (0.68 if st == STATE_GATHER else 1.0)
		lhdr[lc] = lerpf(0.65, 1.35, spd_n) * (1.12 if st == STATE_EVADE else 1.0)
		lsty[lc] = LINK_STYLE_TRAIL
		lph[lc] = a_phase[idx] + st16
		lcr[lc] = cr; lcg[lc] = cg; lcb[lc] = cb
		lown[lc] = idx
		lc += 1
	_active_links_count = lc


func _recount_stats() -> void:
	var act := 0
	var g := 0
	var h := 0
	var e := 0
	var d := 0
	for i in MAX_AGENTS:
		if _a_active[i] == 0:
			continue
		_active_list[act] = i
		act += 1
		var st: int = _a_state[i]
		if st == STATE_GATHER:
			g += 1
		elif st == STATE_HUNT:
			h += 1
		elif st == STATE_EVADE:
			e += 1
		else:
			d += 1
	_active_n = act
	_active_agents_count = act
	_state_gather = g
	_state_hunt = h
	_state_evade = e
	_state_disperse = d


# ==============================================================================
# 12. MultiMesh Buffer Packing (20 Floats/Instance -> RenderingServer)
# ==============================================================================

func _upload_render_state() -> void:
	if not _attached:
		return
	if not _enabled:
		if _agents_mm != null:
			_agents_mm.visible_instance_count = 0
		if _links_mm != null:
			_links_mm.visible_instance_count = 0
		_prev_agents_cnt = 0
		_prev_links_cnt = 0
		return

	# 1. Pack Autonomous Agents -> IntelAgentsMM (dense _active_list + localized arrays + dynamic Web cap growth)
	if _agents_mm != null and _agents_rid.is_valid():
		if _active_n > _agents_cap:
			_agents_cap = MAX_AGENTS
			_agents_buf.resize(_agents_cap * INSTANCE_STRIDE)
			_agents_mm.instance_count = _agents_cap
			_agents_rid = _agents_mm.get_rid()
		var cnt := 0
		if _active_n > 0:
			var abuf := _agents_buf
			var act_l := _active_list
			var a_act := _a_active
			var a_pos := _a_pos; var a_vel := _a_vel
			var a_age := _a_age; var a_life := _a_life
			var a_state := _a_state; var a_st := _a_state_t
			var a_size := _a_size; var a_style := _a_style
			var a_hdr := _a_hdr; var a_hcd := _a_hit_cd
			var a_cr := _a_cr; var a_cg := _a_cg; var a_cb := _a_cb
			var a_phase := _a_phase
			var pidx := _agents_packed_idx
			var sec_r := _col_secondary.r; var sec_g := _col_secondary.g; var sec_b := _col_secondary.b
			var st45 := _sim_time * 0.45
			var an := _active_n
			for ai in an:
				var i: int = act_l[ai]
				if a_act[i] == 0:
					continue
				var p: Vector3 = a_pos[i]
				var v: Vector3 = a_vel[i]
				if not p.is_finite() or not v.is_finite():
					continue

				var age_v := a_age[i]
				var lf := a_life[i]
				var age_n := clampf(age_v / (lf if lf > 0.1 else 0.1), 0.0, 1.0)
				var st: int = a_state[i]
				var fade := 0.82
				if st == STATE_DISPERSE:
					fade = clampf(0.80 - a_st[i] * 1.25, 0.10, 0.80)
				elif st == STATE_GATHER:
					fade = smoothstep(0.0, 0.08, age_v + 0.04) * 0.66
				else:
					fade = smoothstep(0.0, 0.06, age_v + 0.04) * (1.0 - smoothstep(0.86, 1.0, age_n) * 0.45) * 0.84

				var spd2 := v.x * v.x + v.y * v.y + v.z * v.z
				var sz: float = a_size[i]
				var style: int = a_style[i]
				var ux := 0.0; var uy := 1.0; var uz := 0.0
				var sx := sz
				var sy := sz

				if style == 1:
					var spd := 0.0
					if spd2 > 0.0625:
						spd = sqrt(spd2)
						var inv_s := 1.0 / spd
						ux = v.x * inv_s; uy = v.y * inv_s; uz = v.z * inv_s
					var stretch := 1.0 + clampf(spd * 0.16, 0.0, 2.35)
					sx = sz * 0.68
					sy = sz * stretch
				elif style == 2:
					if spd2 > 0.1225:
						var inv_s := 1.0 / sqrt(spd2)
						ux = v.x * inv_s; uy = v.y * inv_s; uz = v.z * inv_s
					sx = sz * 1.12
					sy = sx
				else:
					var spd := 0.0
					if spd2 > 0.1225:
						spd = sqrt(spd2)
						var inv_s := 1.0 / spd
						ux = v.x * inv_s; uy = v.y * inv_s; uz = v.z * inv_s
					sy = sz * (1.0 + clampf(spd * 0.06, 0.0, 1.15))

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

				# Crisp saturated HDR lift when evading or intercepting (never white-blown-out)
				var hdr_v: float = a_hdr[i]
				var cr: float = a_cr[i]
				var cg: float = a_cg[i]
				var cb: float = a_cb[i]
				if st == STATE_EVADE:
					hdr_v *= 1.15
					cr = lerpf(cr, sec_r, 0.32)
					cg = lerpf(cg, sec_g, 0.32)
					cb = lerpf(cb, sec_b, 0.32)
				elif a_hcd[i] > 0.28:
					hdr_v *= 1.24

				var o := cnt * INSTANCE_STRIDE
				abuf[o + 0] = vxx * sx
				abuf[o + 1] = ux * sy
				abuf[o + 2] = vzx
				abuf[o + 3] = p.x
				abuf[o + 4] = vxy * sx
				abuf[o + 5] = uy * sy
				abuf[o + 6] = vzy
				abuf[o + 7] = p.y
				abuf[o + 8] = vxz * sx
				abuf[o + 9] = uz * sy
				abuf[o + 10] = vzz
				abuf[o + 11] = p.z
				abuf[o + 12] = cr
				abuf[o + 13] = cg
				abuf[o + 14] = cb
				abuf[o + 15] = fade
				abuf[o + 16] = fposmod(st45 + a_phase[i] * 0.1, 1.0)
				abuf[o + 17] = float(style)
				abuf[o + 18] = hdr_v
				abuf[o + 19] = float(st)
				pidx[cnt] = i
				cnt += 1

		if cnt > 0:
			RenderingServer.multimesh_set_buffer(_agents_rid, _agents_buf)
		if cnt != _prev_agents_cnt:
			_agents_mm.visible_instance_count = cnt
			_prev_agents_cnt = cnt

	# 2. Pack Tactical Synapse / Lightning / Tether Links -> IntelSynapseLinksMM (scalar basis, zero Vector3 allocs)
	if _links_mm != null and _links_rid.is_valid():
		if _active_links_count > _links_cap:
			_links_cap = MAX_LINKS
			_links_buf.resize(_links_cap * INSTANCE_STRIDE)
			_links_mm.instance_count = _links_cap
			_links_rid = _links_mm.get_rid()
		var lcnt := 0
		var has_trails := false
		if _active_links_count > 0:
			var lbuf := _links_buf
			var la := _l_a; var lb := _l_b; var lw := _l_width
			var lcr := _l_cr; var lcg := _l_cg; var lcb := _l_cb
			var lalp := _l_alpha; var lph := _l_phase; var lsty := _l_style; var lhdr := _l_hdr
			var lown := _links_owner_agent
			var lpidx := _links_packed_agent
			var ln := _active_links_count
			for li in ln:
				var pa: Vector3 = la[li]
				var pb: Vector3 = lb[li]
				var segx := pb.x - pa.x; var segy := pb.y - pa.y; var segz := pb.z - pa.z
				var slen2 := segx * segx + segy * segy + segz * segz
				if slen2 < 0.0016:
					continue
				var slen := sqrt(slen2)
				var inv_sl := 1.0 / slen
				var ux := segx * inv_sl; var uy := segy * inv_sl; var uz := segz * inv_sl
				var sx: float; var sy: float; var sz: float
				var fx: float; var fy: float; var fz: float
				if absf(uy) <= 0.92:
					var inv_l := 1.0 / sqrt(ux * ux + uz * uz)
					sx = uz * inv_l; sy = 0.0; sz = -ux * inv_l
					fx = -sz * uy
					fy = sz * ux - sx * uz
					fz = sx * uy
				else:
					var inv_l := 1.0 / sqrt(uy * uy + uz * uz)
					sx = 0.0; sy = -uz * inv_l; sz = uy * inv_l
					fx = sy * uz - sz * uy
					fy = sz * ux
					fz = -sy * ux
				var w: float = lw[li]

				var o := lcnt * INSTANCE_STRIDE
				lbuf[o + 0] = sx * w
				lbuf[o + 1] = segx
				lbuf[o + 2] = fx
				lbuf[o + 3] = (pa.x + pb.x) * 0.5
				lbuf[o + 4] = sy * w
				lbuf[o + 5] = segy
				lbuf[o + 6] = fy
				lbuf[o + 7] = (pa.y + pb.y) * 0.5
				lbuf[o + 8] = sz * w
				lbuf[o + 9] = segz
				lbuf[o + 10] = fz
				lbuf[o + 11] = (pa.z + pb.z) * 0.5
				lbuf[o + 12] = lcr[li]
				lbuf[o + 13] = lcg[li]
				lbuf[o + 14] = lcb[li]
				lbuf[o + 15] = lalp[li]
				lbuf[o + 16] = lph[li]
				lbuf[o + 17] = float(lsty[li])
				lbuf[o + 18] = lhdr[li]
				lbuf[o + 19] = clampf(slen * 0.25, 0.2, 4.0)
				var own_ag := lown[li]
				lpidx[lcnt] = own_ag
				if own_ag >= 0:
					has_trails = true
				lcnt += 1

		_links_has_trails = has_trails
		if lcnt > 0:
			RenderingServer.multimesh_set_buffer(_links_rid, _links_buf)
		if lcnt != _prev_links_cnt:
			_links_mm.visible_instance_count = lcnt
			_prev_links_cnt = lcnt


# ==============================================================================
# 13. Shaders (WebGL 2.0 + Metal 4.0 Safe)
# ==============================================================================

func _make_agent_material(atlas: ImageTexture) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADERS._SHADER_PARTICLE_ADD
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = 7
	mat.set_shader_parameter("noise_atlas", atlas)
	return mat


func _make_link_material(atlas: ImageTexture) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = _SHADER_SYNAPSE_LINK
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.render_priority = 6
	mat.set_shader_parameter("noise_atlas", atlas)
	return mat


# Axis-Billboarded Additive Neural / Arcane / Chain-Lightning Synapse Filament Shader
const _SHADER_SYNAPSE_LINK := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;

uniform sampler2D noise_atlas : repeat_enable, filter_linear_mipmap;

varying vec4 v_color;
varying vec4 v_custom;

void vertex() {
	v_color = COLOR;
	v_custom = INSTANCE_CUSTOM;

	vec3 mid_w = MODEL_MATRIX[3].xyz;
	vec3 seg_w = MODEL_MATRIX[1].xyz;
	float seg_len = max(length(seg_w), 0.0005);
	vec3 seg_dir = seg_w / seg_len;
	float width = max(length(MODEL_MATRIX[0].xyz), 0.004);

	vec3 cam_w = INV_VIEW_MATRIX[3].xyz;
	vec3 to_cam = cam_w - mid_w;
	vec3 side_raw = cross(to_cam, seg_dir);
	float side_len = length(side_raw);
	vec3 side_dir = side_len > 0.0005 ? (side_raw / side_len) : INV_VIEW_MATRIX[0].xyz;
	vec3 fwd_dir = cross(seg_dir, side_dir);

	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(side_dir * width, 0.0),
		vec4(seg_w, 0.0),
		vec4(fwd_dir, 0.0),
		vec4(mid_w, 1.0)
	);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float v = UV.y;
	float phase = v_custom.x;
	int style = int(floor(v_custom.y + 0.5));
	float hdr = max(v_custom.z, 0.5);
	float tile_y = max(v_custom.w, 0.35);

	float end_fade = smoothstep(0.0, 0.10, v) * smoothstep(1.0, 0.90, v);
	float mask = 0.0;
	float hot = 0.0;

	if (style == 1) {
		// Delicate jagged electric relay arc filament
		vec4 n1 = texture(noise_atlas, vec2(v * tile_y * 1.4 - phase * 0.85, phase * 0.27));
		vec4 n2 = texture(noise_atlas, vec2(v * tile_y * 2.8 + phase * 1.25, 0.61 - phase * 0.19));
		float jag = ((n1.g - 0.5) * 0.68 + sin(v * 22.0 + phase * 9.0) * 0.22) * sin(v * 3.14159);
		float dx = x - jag;
		float bx = x + jag * 0.60;
		float bolt = exp(-dx * dx * 46.0) * 1.28;
		float branch = exp(-(bx * bx) * 26.0) * smoothstep(0.38, 0.86, n2.b) * 0.52;
		float corona = exp(-dx * dx * 8.5) * (0.22 + 0.28 * n1.b);
		float crackle = smoothstep(0.72, 0.95, n2.a) * exp(-dx * dx * 12.0) * 0.55;
		mask = (bolt + branch + corona + crackle) * end_fade;
		hot = clamp(bolt * 0.82 + crackle * 0.45, 0.0, 1.0);
	} else if (style == 2) {
		// Silky tapered velocity motion-ribbon tail (v=0 is agent head, v=1 fades to razor tip)
		float head_in = smoothstep(0.0, 0.10, v);
		float tail_out = max(0.0, 1.0 - v);
		float tail_fade = tail_out * tail_out * head_in;
		vec4 nt = texture(noise_atlas, vec2(v * tile_y * 1.3 - phase * 0.8, 0.37 + phase * 0.13));
		float wisp_x = x + (nt.b - 0.5) * 0.26 * v;
		float sharp_x = mix(22.0, 72.0, v);
		float core = exp(-wisp_x * wisp_x * sharp_x) * (0.85 + 0.25 * nt.b);
		float halo = exp(-wisp_x * wisp_x * 9.0) * 0.24;
		mask = (core + halo) * tail_fade;
		hot = clamp(core * tail_out * 0.65, 0.0, 1.0);
	} else {
		// Style 0: Delicate constellation / arcane rune thread with gentle pulse
		float dp = (v - fract(phase * 0.55)) * 6.0;
		float pulse = exp(-(dp * dp));
		vec4 ns = texture(noise_atlas, vec2(v * tile_y * 0.85 - phase * 0.45, 0.33));
		float sway = (ns.b - 0.5) * 0.18 * sin(v * 3.14159);
		float dx = x - sway;
		float thread = exp(-dx * dx * 42.0) * (0.62 + 0.48 * pulse);
		float glow = exp(-dx * dx * 9.0) * (0.16 + 0.20 * pulse);
		mask = (thread + glow) * end_fade;
		hot = clamp(thread * 0.50 + pulse * exp(-dx * dx * 20.0) * 0.65, 0.0, 1.0);
	}

	float a = clamp(mask * v_color.a, 0.0, 0.92);
	if (a < 0.004) {
		discard;
	}
	vec3 lin_rgb = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	vec3 incand = mix(vec3(1.0, 0.95, 0.84), vec3(0.90, 0.97, 1.0), smoothstep(0.06, 0.45, lin_rgb.b - lin_rgb.r));
	vec3 col = mix(lin_rgb, incand, pow(max(hot, 0.0), 2.4) * 0.46) * (0.38 + log2(1.0 + hdr) * 0.50);
	ALBEDO = col;
	ALPHA = a;
}
"""


# ==============================================================================
# 14. Automated Verification Suites (verify_all & verify_intel_math)
# ==============================================================================

static func verify_all(lib) -> Dictionary:
	var errors: Array[String] = []
	var profiles_seen: Dictionary = {}
	var total_agents := 0
	var checked := 0

	if lib == null:
		errors.append("verify_all: lib is null")
		return {
			"ok": false,
			"checked": 0,
			"profiles": 0,
			"total_agents": 0,
			"errors": errors,
		}

	var all_ids: Array = lib.ids()
	var script_res = load("res://addons/pixelfx3d/core/particle_intel_3d.gd")
	var eng = script_res.new()
	eng._ingest_colliders({
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [
			{"pos": Vector3(6.5, 0.0, 4.5), "radius": 0.85, "height": 5.5},
			{"pos": Vector3(-6.0, 0.0, -5.0), "radius": 0.85, "height": 5.5},
		],
		"braziers": [
			{"pos": Vector3(4.8, 0.0, -3.2), "radius": 0.55, "height": 1.65},
			{"pos": Vector3(-4.8, 0.0, 3.2), "radius": 0.55, "height": 1.65},
		],
		"drums": [
			{"a": Vector3(-2.5, 0.55, 5.2), "b": Vector3(-0.8, 0.55, 5.6), "radius": 0.55},
		],
		"boxes": [
			{"pos": Vector3(4.2, 0.35, 4.8), "half": Vector3(0.8, 0.35, 0.6), "yaw": 0.35},
		],
	})

	var caster := {
		"pos": Vector3(0.0, 0.0, 0.0),
		"vel": Vector3(1.2, 0.0, 0.1),
		"yaw": 0.0,
		"radius": 0.45,
		"height": 1.85,
		"prev_blade_base": Vector3(0.45, 1.12, -0.18),
		"prev_blade_tip": Vector3(1.25, 1.25, -0.35),
		"blade_base": Vector3(0.48, 1.14, 0.02),
		"blade_tip": Vector3(1.38, 1.24, 0.18),
		"shield_active": false,
		"active": true,
	}
	var enemy := {
		"pos": Vector3(3.2, 0.0, 0.0),
		"vel": Vector3(-0.4, 0.0, 1.2),
		"yaw": PI,
		"radius": 0.45,
		"height": 1.85,
		"blade_base": Vector3(2.75, 1.12, 0.0),
		"blade_tip": Vector3(1.95, 1.22, -0.1),
		"shield_active": true,
		"shield_pos": Vector3(2.70, 1.15, 0.0),
		"shield_normal": Vector3(-1.0, 0.0, 0.0),
		"shield_right": Vector3(0.0, 0.0, 1.0),
		"shield_up": Vector3(0.0, 1.0, 0.0),
		"shield_half": Vector3(0.32, 0.44, 0.08),
		"active": true,
	}

	var deep_tested: Dictionary = {}
	for idx in all_ids.size():
		var fx_id := str(all_ids[idx])
		var meta: Dictionary = lib.meta_of(fx_id)
		var prof := classify_effect(fx_id, meta)
		var pid := int(prof.get("profile_id", -1))
		var pname := str(prof.get("profile_name", ""))
		if pid < 0 or pid >= PROFILE_NAMES.size() or pname != PROFILE_NAMES[pid]:
			errors.append("%s: invalid profile (%d, '%s')" % [fx_id, pid, pname])
			continue
		profiles_seen[pid] = int(profiles_seen.get(pid, 0)) + 1

		var is_deep := not deep_tested.has(pid)
		if is_deep:
			deep_tested[pid] = true

		eng.reset_for_effect(fx_id, meta, 203 + idx, Vector3(1.4, 0.0, 0.0), false)
		var ticks := 18 if is_deep else 2
		var dt_tick := 1.0 / 30.0
		var t_base := maxf(0.0, float(eng._fx_hit_time) * 0.75)
		var st_res: Dictionary = {}
		for ti in ticks:
			st_res = eng.step(dt_tick, t_base + float(ti) * dt_tick, caster, enemy, false)

		var bad_stat := _validate_stats(st_res)
		if not bad_stat.is_empty():
			errors.append("%s: %s" % [fx_id, bad_stat])

		# Validate pack_intel_state finiteness & stride
		var packed := pack_intel_state(true, pid, caster, enemy, 1.0, 0.5, 15)
		if packed.size() != INTEL_STRIDE:
			errors.append("%s: pack_intel_state len=%d expected %d" % [fx_id, packed.size(), INTEL_STRIDE])
		else:
			for k in INTEL_STRIDE:
				if _is_bad_f(packed[k]):
					errors.append("%s: NaN/Inf in packed[%d]" % [fx_id, k])
					break

		# Validate all active agents finite & above floor
		for ai in MAX_AGENTS:
			if eng._a_active[ai] == 0:
				continue
			var ap: Vector3 = eng._a_pos[ai]
			var av: Vector3 = eng._a_vel[ai]
			if _is_bad_v3(ap) or _is_bad_v3(av):
				errors.append("%s: NaN/Inf in agent[%d]" % [fx_id, ai])
				break
			if ap.y < -0.05:
				errors.append("%s: agent[%d] below floor y=%.3f" % [fx_id, ai, ap.y])
				break

		total_agents += int(st_res.get("active_agents", 0))
		checked += 1

	# Verify deterministic presample_to exact replay
	var hero_id := "fire/fireball" if lib.has("fire/fireball") else str(all_ids[0])
	var hero_meta: Dictionary = lib.meta_of(hero_id)
	var ps1: Dictionary = eng.presample_to(hero_id, hero_meta, 991, Vector3(1.2, 0.0, 0.0), 0.65)
	var snap_pos: PackedVector3Array = eng._a_pos.duplicate()
	var ps2: Dictionary = eng.presample_to(hero_id, hero_meta, 991, Vector3(1.2, 0.0, 0.0), 0.65)
	if int(ps1.get("active_agents", -1)) != int(ps2.get("active_agents", -2)) \
			or int(ps1.get("intercept_hits", -1)) != int(ps2.get("intercept_hits", -2)) \
			or int(ps1.get("evasions_total", -1)) != int(ps2.get("evasions_total", -2)):
		errors.append("presample_to stats mismatch: %s vs %s" % [str(ps1), str(ps2)])
	else:
		var max_pos_err := 0.0
		for ai in MAX_AGENTS:
			if eng._a_active[ai] == 1:
				max_pos_err = maxf(max_pos_err, snap_pos[ai].distance_to(eng._a_pos[ai]))
		if max_pos_err > 1e-5:
			errors.append("presample_to position drift %.6fm" % max_pos_err)

	if profiles_seen.size() < PROFILE_NAMES.size():
		errors.append("expected all %d profiles covered, got %d" % [PROFILE_NAMES.size(), profiles_seen.size()])

	return {
		"ok": errors.is_empty(),
		"checked": checked,
		"profiles": profiles_seen.size(),
		"total_agents": total_agents,
		"errors": errors,
	}


static func _validate_stats(d: Dictionary) -> String:
	var req := [
		"profile_id", "profile_name", "active_agents", "active_links",
		"flocking_neighbors", "intercept_hits", "evasions_total",
		"state_gather", "state_hunt", "state_evade", "state_disperse",
	]
	for k in req:
		if not d.has(k):
			return "missing stat key '%s'" % k
	var sum_states := int(d["state_gather"]) + int(d["state_hunt"]) + int(d["state_evade"]) + int(d["state_disperse"])
	if sum_states != int(d["active_agents"]):
		return "state sum %d != active_agents %d" % [sum_states, int(d["active_agents"])]
	return ""


static func verify_intel_math() -> Dictionary:
	var errors: Array[String] = []
	var checks := 0
	var script_res = load("res://addons/pixelfx3d/core/particle_intel_3d.gd")

	# ------------------------------------------------------------------
	# Check 1: Predictive Lead-Pursuit Intercept Convergence
	# ------------------------------------------------------------------
	var e1 = script_res.new()
	e1.reset_for_effect("fire/fireball", {"duration": 2.0, "hit_time": 0.05}, 1001, Vector3.ZERO, false)
	e1._a_active.fill(0)
	for i in 12:
		e1._a_active[i] = 1
		e1._a_state[i] = STATE_HUNT
		e1._a_pos[i] = Vector3(0.0, 1.2 + float(i % 3) * 0.12, -0.3 + float(i / 3) * 0.15)
		e1._a_vel[i] = Vector3(6.5, 0.0, 0.0)
		e1._a_max_spd[i] = 13.5
		e1._a_max_frc[i] = 42.0
		e1._a_life[i] = 3.0
	var t_pos := Vector3(3.4, 0.0, 0.0)
	var t_vel := Vector3(0.0, 0.0, 4.8)
	var lead_z_seen := false
	var min_dist := 999.0
	for step_i in 38:
		var dt_s := 1.0 / 60.0
		var cur_t := Vector3(t_pos.x, 0.0, t_pos.z + t_vel.z * float(step_i) * dt_s)
		e1.step(dt_s, 0.15 + float(step_i) * dt_s, {"active": false}, {"active": true, "pos": cur_t, "vel": t_vel, "yaw": PI, "shield_active": false}, false)
		var chest := cur_t + Vector3(0.0, 1.15, 0.0)
		for i in 12:
			if e1._a_vel[i].z > 1.2:
				lead_z_seen = true
			min_dist = minf(min_dist, e1._a_pos[i].distance_to(chest))
	checks += 1
	if not lead_z_seen or min_dist > 0.78 or e1._intercept_hits <= 0:
		errors.append("lead_intercept: failed convergence lead_z=%s min_dist=%.3f hits=%d" % [str(lead_z_seen), min_dist, e1._intercept_hits])

	# ------------------------------------------------------------------
	# Check 2: Reynolds Separation Prevents Collapse
	# ------------------------------------------------------------------
	var e2 = script_res.new()
	e2.reset_for_effect("critters/wisp", {"duration": 2.0, "hit_time": 0.05}, 2002, Vector3.ZERO, false)
	e2._a_active.fill(0)
	var n2 := 16
	for i in n2:
		e2._a_active[i] = 1
		e2._a_state[i] = STATE_HUNT
		var ang := float(i) * (TAU / float(n2))
		e2._a_pos[i] = Vector3(1.5 + cos(ang) * 0.06, 1.4 + float(i % 2) * 0.03, sin(ang) * 0.06)
		e2._a_vel[i] = Vector3.ZERO
		e2._a_max_spd[i] = 8.0
		e2._a_max_frc[i] = 28.0
	var mean_before := _mean_pair_dist(e2._a_pos, n2)
	for si in 14:
		e2.step(1.0 / 60.0, 0.25 + float(si) / 60.0, {"active": false}, {"active": false}, false)
	var mean_after := _mean_pair_dist(e2._a_pos, n2)
	checks += 1
	if _is_bad_f(mean_after) or mean_after <= mean_before * 2.5:
		errors.append("boids_separation: insufficient expansion %.4f -> %.4f" % [mean_before, mean_after])

	# ------------------------------------------------------------------
	# Check 3: Reynolds Cohesion Bounds Flock
	# ------------------------------------------------------------------
	var e3 = script_res.new()
	e3.reset_for_effect("critters/bird", {"duration": 2.5, "hit_time": 0.05}, 3003, Vector3(1.5, 0.0, 0.0), false)
	e3._a_active.fill(0)
	var n3 := 24
	for i in n3:
		e3._a_active[i] = 1
		e3._a_state[i] = STATE_HUNT
		e3._a_role[i] = 1 if i == 0 else 0
		var ang := float(i) * 2.39996323
		var rr := 0.35 + float(i) * 0.065
		e3._a_pos[i] = Vector3(1.5 + cos(ang) * rr, 1.55 + sin(ang) * 0.25, sin(ang) * rr)
		e3._a_vel[i] = Vector3(2.2, 0.0, 0.4)
		e3._a_max_spd[i] = 7.5
		e3._a_max_frc[i] = 24.0
	for si in 36:
		e3.step(1.0 / 60.0, 0.25 + float(si) / 60.0, {"active": false}, {"active": false}, false)
	var centroid := Vector3.ZERO
	for i in n3:
		centroid += e3._a_pos[i]
	centroid /= float(n3)
	var max_rad := 0.0
	for i in n3:
		max_rad = maxf(max_rad, e3._a_pos[i].distance_to(centroid))
	checks += 1
	if _is_bad_f(max_rad) or max_rad > 4.2 or e3._flocking_neighbors <= 0:
		errors.append("boids_cohesion: flock dispersed max_rad=%.3f neighbors=%d" % [max_rad, e3._flocking_neighbors])

	# ------------------------------------------------------------------
	# Check 4: Spatial-Hash Neighbor Parity vs Brute-Force O(N^2)
	# ------------------------------------------------------------------
	var e4 = script_res.new()
	e4._a_active.fill(0)
	e4._seed_rng(0x55AA1234)
	var n4 := 64
	for i in n4:
		e4._a_active[i] = 1
		e4._a_pos[i] = Vector3(e4._randf_range(-2.1, 2.1), e4._randf_range(0.3, 2.8), e4._randf_range(-2.1, 2.1))
	e4._build_spatial_hash()

	var brute_pairs: Dictionary = {}
	for i in n4:
		for j in range(i + 1, n4):
			if e4._a_pos[i].distance_squared_to(e4._a_pos[j]) < NEIGHBOR_RAD2:
				brute_pairs[i * 512 + j] = true

	var hash_pairs: Dictionary = {}
	var dup_cnt := 0
	for ai in e4._active_n:
		var i: int = e4._active_list[ai]
		var cx: int = e4._a_cell_x[i]
		var cy: int = e4._a_cell_y[i]
		var cz: int = e4._a_cell_z[i]
		var pi: Vector3 = e4._a_pos[i]
		for dx in range(-1, 2):
			var nx := cx + dx
			for dy in range(-1, 2):
				var ny := cy + dy
				for dz in range(-1, 2):
					var nz := cz + dz
					var h := _grid_hash(nx, ny, nz)
					var j: int = e4._grid_head[h]
					while j >= 0:
						if j > i and e4._a_cell_x[j] == nx and e4._a_cell_y[j] == ny and e4._a_cell_z[j] == nz:
							if pi.distance_squared_to(e4._a_pos[j]) < NEIGHBOR_RAD2:
								var key := i * 512 + j
								if hash_pairs.has(key):
									dup_cnt += 1
								hash_pairs[key] = true
						j = e4._grid_next[j]
	checks += 1
	if brute_pairs.is_empty():
		errors.append("spatial_hash: 0 test pairs generated")
	elif dup_cnt > 0 or hash_pairs.size() != brute_pairs.size():
		errors.append("spatial_hash: mismatch hash=%d brute=%d dups=%d" % [hash_pairs.size(), brute_pairs.size(), dup_cnt])
	else:
		for k in brute_pairs:
			if not hash_pairs.has(k):
				errors.append("spatial_hash: missed pair key=%d" % int(k))
				break

	# ------------------------------------------------------------------
	# Check 5: Potential-Field Pillar Avoidance Prevents Penetration
	# ------------------------------------------------------------------
	var e5 = script_res.new()
	var pillar_pos := Vector3(1.6, 0.0, 0.0)
	var pillar_r := 0.72
	e5._ingest_colliders({
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [{"pos": pillar_pos, "radius": pillar_r, "height": 5.0}],
	})
	e5.reset_for_effect("fire/fireball", {"duration": 2.0, "hit_time": 0.05}, 5005, Vector3.ZERO, false)
	e5._a_active.fill(0)
	for i in 12:
		e5._a_active[i] = 1
		e5._a_state[i] = STATE_HUNT
		e5._a_pos[i] = Vector3(0.0, 1.25, -0.25 + float(i) * 0.045)
		e5._a_vel[i] = Vector3(7.5, 0.0, 0.0)
		e5._a_max_spd[i] = 10.5
		e5._a_max_frc[i] = 36.0
	var penetrated := false
	for si in 34:
		e5.step(1.0 / 60.0, 0.2 + float(si) / 60.0, {"active": false}, {"active": true, "pos": Vector3(3.8, 0.0, 0.0), "vel": Vector3.ZERO, "yaw": PI, "shield_active": false}, false)
		for i in 12:
			var dx: float = e5._a_pos[i].x - pillar_pos.x
			var dz: float = e5._a_pos[i].z - pillar_pos.z
			if sqrt(dx * dx + dz * dz) < pillar_r - 0.01:
				penetrated = true
	checks += 1
	if penetrated or e5._evasions_total <= 0:
		errors.append("pillar_avoidance: penetrated=%s evasions=%d" % [str(penetrated), e5._evasions_total])

	# ------------------------------------------------------------------
	# Check 6: Shield-OBB Flanking Evasion
	# ------------------------------------------------------------------
	var e6 = script_res.new()
	e6.reset_for_effect("impacts/parry", {"duration": 2.0, "hit_time": 0.05}, 6006, Vector3.ZERO, false)
	e6._a_active.fill(0)
	for i in 14:
		e6._a_active[i] = 1
		e6._a_state[i] = STATE_HUNT
		e6._a_pos[i] = Vector3(0.25, 1.15 + float(i % 3 - 1) * 0.08, float(i - 7) * 0.04)
		e6._a_vel[i] = Vector3(8.5, 0.0, 0.0)
		e6._a_max_spd[i] = 11.5
		e6._a_max_frc[i] = 42.0
	var sh_enemy := {
		"active": true,
		"pos": Vector3(2.2, 0.0, 0.0),
		"vel": Vector3.ZERO,
		"yaw": PI,
		"shield_active": true,
		"shield_pos": Vector3(1.55, 1.15, 0.0),
		"shield_normal": Vector3(-1.0, 0.0, 0.0),
		"shield_right": Vector3(0.0, 0.0, 1.0),
		"shield_up": Vector3(0.0, 1.0, 0.0),
		"shield_half": Vector3(0.36, 0.48, 0.09),
	}
	var evade_state_seen := false
	var max_lat := 0.0
	for si in 26:
		var res6: Dictionary = e6.step(1.0 / 60.0, 0.2 + float(si) / 60.0, {"active": false}, sh_enemy, false)
		if int(res6["state_evade"]) > 0:
			evade_state_seen = true
		for i in 14:
			max_lat = maxf(max_lat, absf(e6._a_pos[i].z))
	checks += 1
	if not evade_state_seen or e6._evasions_total <= 0 or max_lat < 0.35:
		errors.append("shield_flank: evade_seen=%s evasions=%d max_lat=%.3f" % [str(evade_state_seen), e6._evasions_total, max_lat])

	# ------------------------------------------------------------------
	# Check 7: Blade Slipstream Entrainment Along Swept Greatsword
	# ------------------------------------------------------------------
	var e7 = script_res.new()
	e7.reset_for_effect("melee/sword-slash", {"duration": 2.0, "hit_time": 0.05}, 7007, Vector3.ZERO, false)
	e7._a_active.fill(0)
	for i in 10:
		e7._a_active[i] = 1
		e7._a_state[i] = STATE_HUNT
		e7._a_pos[i] = Vector3(0.75 + float(i) * 0.07, 1.22, 0.12)
		e7._a_vel[i] = Vector3.ZERO
		e7._a_max_spd[i] = 14.0
		e7._a_max_frc[i] = 48.0
	for si in 10:
		var z_prev := -0.4 + float(si) * 0.38
		var z_cur := z_prev + 0.38
		var slash_c := {
			"active": true,
			"pos": Vector3.ZERO,
			"vel": Vector3.ZERO,
			"yaw": 0.0,
			"prev_blade_base": Vector3(0.45, 1.15, z_prev * 0.35),
			"prev_blade_tip": Vector3(1.45, 1.25, z_prev),
			"blade_base": Vector3(0.45, 1.15, z_cur * 0.35),
			"blade_tip": Vector3(1.45, 1.25, z_cur),
			"shield_active": false,
		}
		e7.step(1.0 / 60.0, 0.2 + float(si) / 60.0, slash_c, {"active": false}, false)
	var avg_vz := 0.0
	for i in 10:
		avg_vz += e7._a_vel[i].z
	avg_vz /= 10.0
	checks += 1
	if avg_vz < 2.2:
		errors.append("blade_slipstream: insufficient +Z entrainment avg_vz=%.3f" % avg_vz)

	# ------------------------------------------------------------------
	# Check 8: Chain-Arc Multi-Hop Anchor Discovery & Synapse Links
	# ------------------------------------------------------------------
	var e8 = script_res.new()
	e8._ingest_colliders({
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [
			{"pos": Vector3(6.2, 0.0, 3.0), "radius": 0.85, "height": 5.5},
			{"pos": Vector3(8.5, 0.0, -3.5), "radius": 0.85, "height": 5.5},
		],
		"braziers": [
			{"pos": Vector3(4.5, 0.0, -2.5), "radius": 0.55, "height": 1.65},
		],
	})
	e8.reset_for_effect("lightning/chain-lightning", {"duration": 2.0, "hit_time": 0.1}, 8008, Vector3(1.2, 0.0, 0.0), false)
	var res8: Dictionary = e8.step(1.0 / 60.0, 0.35, {
		"active": true, "pos": Vector3.ZERO, "yaw": 0.0,
		"blade_base": Vector3(0.45, 1.12, 0.0), "blade_tip": Vector3(1.25, 1.22, 0.0),
	}, {
		"active": true, "pos": Vector3(3.2, 0.0, 0.0), "yaw": PI,
	}, false)
	checks += 1
	if e8._relay_n < 4 or int(res8["active_links"]) < 3:
		errors.append("chain_arc_relay: relay_n=%d active_links=%d" % [e8._relay_n, int(res8["active_links"])])

	# ------------------------------------------------------------------
	# Check 9: 4-State FSM Transitions & Deterministic presample_to Replay
	# ------------------------------------------------------------------
	var e9 = script_res.new()
	e9._ingest_colliders({
		"floor_y": 0.0,
		"arena_radius": 30.0,
		"pillars": [{"pos": Vector3(1.8, 0.0, 0.1), "radius": 0.72, "height": 5.0}],
	})
	var fsm_meta := {"duration": 1.2, "hit_time": 0.25}
	e9.reset_for_effect("moves/earth-stomp", fsm_meta, 9009, Vector3(1.0, 0.0, 0.0), false)
	var seen_g := false
	var seen_h := false
	var seen_e := false
	var seen_d := false
	var c9 := {"active": true, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "yaw": 0.0}
	var en9 := {
		"active": true, "pos": Vector3(3.2, 0.0, 0.0), "vel": Vector3.ZERO, "yaw": PI,
		"shield_active": true, "shield_pos": Vector3(2.55, 1.15, 0.0),
		"shield_normal": Vector3(-1.0, 0.0, 0.0), "shield_right": Vector3(0.0, 0.0, 1.0),
		"shield_up": Vector3(0.0, 1.0, 0.0), "shield_half": Vector3(0.36, 0.48, 0.09),
	}
	for fi in 72:
		var t_s := float(fi) * (1.0 / 60.0)
		var r9: Dictionary = e9.step(1.0 / 60.0, t_s, c9, en9, false)
		if int(r9["state_gather"]) > 0:
			seen_g = true
		if int(r9["state_hunt"]) > 0:
			seen_h = true
		if int(r9["state_evade"]) > 0:
			seen_e = true
		if int(r9["state_disperse"]) > 0:
			seen_d = true

	var ps_a: Dictionary = e9.presample_to("moves/earth-stomp", fsm_meta, 9009, Vector3(1.0, 0.0, 0.0), 0.72)
	var pos_a: PackedVector3Array = e9._a_pos.duplicate()
	var vel_a: PackedVector3Array = e9._a_vel.duplicate()
	var ps_b: Dictionary = e9.presample_to("moves/earth-stomp", fsm_meta, 9009, Vector3(1.0, 0.0, 0.0), 0.72)
	var max_replay_err := 0.0
	for ai in MAX_AGENTS:
		if e9._a_active[ai] == 1:
			max_replay_err = maxf(max_replay_err, pos_a[ai].distance_to(e9._a_pos[ai]))
			max_replay_err = maxf(max_replay_err, vel_a[ai].distance_to(e9._a_vel[ai]))

	checks += 1
	if not (seen_g and seen_h and seen_e and seen_d):
		errors.append("fsm_states: missing states g=%s h=%s e=%s d=%s" % [str(seen_g), str(seen_h), str(seen_e), str(seen_d)])
	elif max_replay_err > 1e-6 or ps_a != ps_b:
		errors.append("presample_replay: nondeterministic err=%.6f" % max_replay_err)

	# ------------------------------------------------------------------
	# Check 10: pack_intel_state Empty-Dict & NaN/Inf Sanitization Safety
	# ------------------------------------------------------------------
	var p_empty := pack_intel_state(true, 99, {}, {}, NAN, INF, -5)
	checks += 1
	if p_empty.size() != INTEL_STRIDE:
		errors.append("pack_intel_state: wrong size %d" % p_empty.size())
	else:
		var any_bad := false
		for k in INTEL_STRIDE:
			if _is_bad_f(p_empty[k]):
				any_bad = true
				break
		if any_bad or int(p_empty[1]) != PROFILE_GUARD_AURA or p_empty[0] != 1.0:
			errors.append("pack_intel_state: sanitization failed")

	return {
		"ok": errors.is_empty(),
		"checks": checks,
		"errors": errors,
	}


static func _mean_pair_dist(arr: PackedVector3Array, n: int) -> float:
	if n < 2:
		return 0.0
	var s := 0.0
	var cnt := 0
	for i in n:
		for j in range(i + 1, n):
			s += arr[i].distance_to(arr[j])
			cnt += 1
	return s / float(maxi(cnt, 1))
