# Godot 4.7 3D Elden Ring-Style VFX (`pixelfx3d`)

`godot/addons/pixelfx3d/` is a self-contained Godot 4.7+ 3D dark-fantasy VFX addon covering all **244** effects from `docs/CATALOG.md` across 21 categories (1:1 ID and `loop` parity with `src/fx/`). Every effect is code-driven with procedural meshes, a pre-baked 4-channel VFX noise atlas, screen-space refraction, parallax fissures, 3D normal-mapped volumetric smoke, a 17-joint articulated knight combat choreography engine across 36 archetypes, a deterministic analytical bounce + scene-collider deflection + tactical particle steering + solenoidal curl-noise kernel paired with zero-`RigidBody3D` SOA arena physics/collision (`physics_3d.gd`) and 100× 3D particle intelligence/Boids swarm (`particle_intel_3d.gd`) engines, and an optional C++17 GDExtension native kernel that runs 244 simultaneous 3D effects **84.27×** faster than naive `Node3D` spawning and **147.71×** faster than GDScript `MultiMesh` on Metal 4.0.

<p align="center">
  <img src="readme/godot3d-showcase.jpg" width="800" alt="Godot 4.7 3D Elden Ring-style VFX showcase: Flame of Ruin cataclysm, Maliketh Destined Death detonation, Zamor Hoarfrost Nova refraction, and Moonveil Glintstone crescent slash in the Leyndell twilight boss arena.">
</p>

## Quick Start

### Single Effect Node (`Pixelfx3DPlayer`)

Attach `Pixelfx3DPlayer` anywhere in a 3D scene; it automatically locates or spawns a shared `Pixelfx3DManager` in the scene tree:

```gdscript
var fx := Pixelfx3DPlayer.new()
fx.effect_id = "melee/sword-slash"     # any of the 244 IDs in docs/CATALOG.md
fx.fx_scale = 1.2
fx.fx_seed = 7
fx.speed_scale = 1.0
# Optional palette override (4 hex colors: deep -> mid -> bright -> white-hot)
# fx.palette = PackedStringArray(["#120820", "#5A2EA6", "#B784FF", "#F5ECFF"])
add_child(fx)
fx.finished.connect(fx.queue_free)
```

Available methods on `godot/addons/pixelfx3d/player_3d.gd`: `restart()`, `stop()`, `seek(t)`, `meta()`.

### High-Throughput Manager (`Pixelfx3DManager`)

For combat arenas, bullet hells, or boss encounters spawning dozens to hundreds of effects concurrently, drive `Pixelfx3DManager` directly:

```gdscript
var mgr := Pixelfx3DManager.new()
mgr.use_native = true                  # falls back automatically to GDScript if native lib is absent
add_child(mgr)

var handle := mgr.spawn("explosions/nuke", Vector3(0.0, 0.0, 0.0), 0.0, 1.0, 42)
mgr.set_fx_transform(handle, Vector3(1.0, 0.0, 0.0), PI * 0.5, 1.25)
# mgr.set_fx_time(handle, 0.5, true)
# mgr.despawn(handle) / mgr.clear_all()
```

Query live stats via `mgr.active_count()`, `mgr.is_using_native()`, `mgr.get_last_counts()`, `mgr.get_last_shake()`, and `mgr.is_fx_done(handle)`.

## Boss Arena Demo (`godot/demo3d.tscn`)

Open `godot/` in Godot 4.7+ and run `res://demo3d.tscn`, or launch from the CLI:

```bash
godot --path godot res://demo3d.tscn
```

The arena features a custom twilight skybox with cratered lunar shading, a Cathedral Erdtree rising above a three-tier sea of clouds, distant gothic spires, baked 512x512 weathered ashlar basalt PBR floor tiles with damp reflections and tarnished-gold Great Rune inlays, SSAO, four flickering iron braziers, two Gothic Verlet Cloth Sanctuary War Banners, real-time SOA debris/spark physics, and two 17-joint articulated Damascus-steel PBR knights (`build_tarnished_dummy`) driven by full combat action choreography (`godot/addons/pixelfx3d/core/act_3d.gd`), dual HDR weapon trails, spectral ghost afterimages, real hit-stop time dilation, and a 6-DOF spring-damper camera rig.

### Interactive Controls

- `Right` / `Space`: next effect
- `Left`: previous effect
- `Tab`: jump to next category
- `R`: replay current effect (or reset 244-effect stress mode)
- `A`: toggle All-244 simultaneous stress mode
- `C`: toggle non-intrusive Action Camera (`actcam`)
- `P`: toggle real-time Arena Physics (`physics_3d.gd`: debris, ricochet sparks, force fields, Verlet banners, 6-DOF camera impulse)
- `I`: toggle 100× 3D Particle Intelligence AI (`particle_intel_3d.gd` + `set_intel_state`: 256-agent Reynolds Boids swarm, predictive lead pursuit, obstacle/shield flanking, blade slipstream, chain-arc relays)
- `K`: toggle 100× 3D Anti-Clipping Solver (`declip_3d.gd`: foot/blade/cloak/shield/camera/trail/ghost non-penetration)
- `N`: toggle C++17 Native vs. pure GDScript fallback backend at runtime
- `Left Drag`: orbit camera (`Right` / `Middle Drag`: vertical pan, `Wheel`: zoom)
- `Esc`: quit

### Headless / Metal CLI Capture Flags

```bash
godot --path godot --resolution 1280x720 res://demo3d.tscn -- \
  --capture /tmp/pixelfx3d_cap \
  --fx melee/sword-slash,ice/frost-nova,shadow/dark-explosion \
  --capture-phases=windup,peak,follow \
  --no-hud \
  --stress
```

Supported user args after `--`: `--capture <dir>` (or `--capture=<dir>` / `--capture-dir`), `--fx <id1,id2,...>` (or `--fx=...`), `--capture-phases=windup,peak,follow` (multi-phase combat choreography capture), `--stress`, `--no-hud`.

## WebGL2 3D Boss Arena & Elden Ring Demo Site (`gallery/` & `godot3d/`)

The 3D Boss Arena also exports to WebGL2 (`gl_compatibility`) and ships embedded inside the Elden Ring-styled gallery and documentation site.

### Building & Local Preview

```bash
npm run build:godot-web3d               # node tools/build-godot-web3d.mjs -> dist/gallery/godot3d/
node tools/build-gallery.mjs            # full static site -> dist/gallery/ (+ docs.html, godot/, godot3d/) & dist/page/
npm run gallery                         # node tools/serve.mjs: local preview of gallery, docs.html, godot/, godot3d/
```

- `node tools/build-godot-web3d.mjs` runs Godot's `[preset.1]` `"Web3D"` export from `godot/export_presets.cfg` (`custom_features="web3d"`) and writes the standalone WebGL2 Boss Arena bundle to `dist/gallery/godot3d/`.
- `node tools/build-gallery.mjs` bundles the full static site into `dist/gallery/` (including `dist/gallery/index.html`, `dist/gallery/docs.html`, `dist/gallery/godot/`, and `dist/gallery/godot3d/`) plus the single-page embed output in `dist/page/`.
- `npm run gallery` (`node tools/serve.mjs`) serves the interactive gallery (`gallery/index.html`), the styled docs portal (`gallery/docs.html`), and both browser Godot builds (`godot/` and `godot3d/`) locally.

### URL Query Parameters (`godot/demo3d.gd`)

Open `godot3d/index.html` directly or inside an iframe with URL parameters:

```text
godot3d/?fx=shadow/dark-explosion&embed=1&seed=42&speed=0.5&playing=1&knights=1&actcam=1&physics=1&intel=1&palette=%23120820,%235A2EA6,%23B784FF,%23F5ECFF&stress=1
```

| Parameter | Behavior |
| --- | --- |
| `fx` | Initial effect ID (e.g. `shadow/dark-explosion`) or comma-separated subset |
| `embed=1` | Hides the standalone HUD chrome for clean iframe embedding inside the gallery modal |
| `seed` | Deterministic integer seed (`fx_seed`) |
| `palette` | Comma-separated 4-color hex ramp override (dark -> mid -> bright -> white-hot) |
| `speed` | Playback `speed_scale` multiplier (e.g. `0.5`, `1.0`, `2.0`) |
| `playing` | `1` to play, `0` to start paused |
| `knights` | `1` to show the 17-joint articulated Damascus-steel PBR knights, `0` to hide them |
| `actcam` | `1` to enable non-intrusive Action Camera framing during combat acts, `0` to disable |
| `physics` | `1` to enable the real-time SOA Arena Physics engine (debris, sparks, Verlet cloth, 6-DOF camera impulse), `0` to disable |
| `intel` | `1` to enable the 100× 3D Particle Intelligence & Boids Swarm engine + analytical tactical steering, `0` to disable |
| `declip` | `1` to enable the 100× 3D Anti-Clipping solver (`declip_3d.gd`: articulated rig, cloak, camera, trail, and ghost non-penetration), `0` to disable |
| `stress=1` | Starts directly in All-244 simultaneous stress mode |

### Zero-Reload Iframe Control Bridge (`window.pixelfx3dCmd`)

When embedded inside `gallery/index.html` (`gallery/app.js`), the parent modal drives the running WebGL2 iframe without reloading WASM or reinitializing the arena by writing a command payload to `iframe.contentWindow.pixelfx3dCmd` and incrementing `iframe.contentWindow.pixelfx3dCmdSeq`. `godot/demo3d.gd` polls `window.pixelfx3dCmdSeq` on Web builds and applies updates immediately — including zero-reload `fx` hot-swapping, replay, play/pause, `speed`, `seed`, `palette`, `knights`, `actcam`, `physics`, and `stress` toggles.

### WebGL2 (`gl_compatibility`) Automatic Pure-GDScript Fallback

Browser WebGL2 exports run on Godot's `gl_compatibility` renderer without native C++ GDExtension libraries. At startup, `Pixelfx3DManager` detects that `Pixelfx3DNative` is unavailable and automatically selects the 1:1 analytical pure-GDScript kernel (`godot/addons/pixelfx3d/core/sim_gd.gd`) while preserving the 7-batch `MultiMesh` rendering architecture and shader visual fidelity.

### Styled Web Documentation Portal & GitHub Pages CI

- **Web Docs Portal**: `gallery/docs.html` renders the Elden Ring 3D Grimoire (live architecture guide, API reference, verified M1 Max benchmarks, and authoring workflow) styled to match `gallery/index.html` and `gallery/style.css`, paired with `gallery/assets/godot3d-showcase.jpg`.
- **GitHub Pages CI**: `.github/workflows/gallery.yml` installs Godot 4.7 web export templates, builds both the 2D (`Web`) and 3D (`Web3D`) browser exports alongside the gallery and `docs.html`, and deploys the complete `dist/gallery/` site to GitHub Pages.

## 3D Combat Action Choreography & 17-Joint Knight Rig

### 17-Joint Articulated Knight Rig (`godot/addons/pixelfx3d/core/meshes_3d.gd`)

`build_tarnished_dummy(parent, is_enemy)` builds a procedural 17-joint articulated knight skeleton with sculpted joint seam seals and a Gothic Heater Shield:

- **Spine & Cape**: `PelvisPivot`, `TorsoPivot`, `HeadPivot`, `CloakPivot`
- **Weapon Arm**: `ShoulderRPivot` -> `ElbowRPivot` -> `HandRPivot` -> `WeaponPivot` (with `WeaponBaseMarker` and `WeaponTipMarker` for exact blade-arc sampling)
- **Shield Arm**: `ShoulderLPivot` -> `ElbowLPivot` -> `HandLPivot` -> `OffhandPivot` / `HeaterShield`
- **Legs**: `HipLPivot` -> `KneeLPivot` -> `FootLPivot` and `HipRPivot` -> `KneeRPivot` -> `FootRPivot`

Each knight owns a cloned PBR `ShaderMaterial` featuring Fresnel rim-weighted `hit_flash` and elemental `status_tint` / `status_strength` coatings, plus gravity-clamped `_SHADER_CLOAK_WIND` driven by `cloak_whip`. `meshes_3d.gd` also provides `build_weapon_trail_material()`, `build_ghost_echo_material()`, and `build_ghost_silhouette_mesh()` for combat trails and afterimages.

### 3D Action Choreography Engine (`godot/addons/pixelfx3d/core/act_3d.gd`)

`godot/addons/pixelfx3d/core/act_3d.gd` provides a deterministic, time-scrubbable keyframe + easing + blade-lag choreography engine covering all **244** effects across **36** Elden Ring combat and ceremonial archetypes (`melee/*`, `moves/*`, `impacts/parry`, `impacts/shield-block`, `impacts/heavy-landing`, `ice/frost-nova`, teleports, `status/*`, `ui/*`, `pickups/*`, `weather/*`, and more).

In `godot/demo3d.gd`, choreography couples directly with:

- **Dual 28-sample Catmull-Rom HDR weapon trails** anchored to `WeaponBaseMarker` / `WeaponTipMarker`
- **4-slot spectral ghost afterimage pool** for dashes, teleports, and high-velocity swings
- **Real hit-stop time dilation** (`0.04..1.0`, capped at `0.18s` wall-clock) aligned to impact contact
- **Non-intrusive Action Camera** (`C` hotkey, `?actcam=0/1`, `window.pixelfx3dCmd.actcam`)

## 100x 3D Physics & Collision Engine

### Core Analytic Particle, Fluid, Solid & Scene-Collider Physics (`pixelfx3d_native.cpp` & `sim_gd.gd`)

Both `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` and `godot/addons/pixelfx3d/core/sim_gd.gd` implement 1:1 identical deterministic analytical physics with **zero extra draw calls** and **100% time-scrubbability** (`set_fx_time`):

- **Analytical Multi-Bounce Ground Plane Collision**: Closed-form / 2-iteration Newton solver resolving up to 3 ground bounces followed by Coulomb sliding deceleration to rest, with material-differentiated restitution and friction across `KIND_SOLID` tumbling rocks/crystals, rough-basalt ricocheting sparks, droplets, and fluid wall-jet radial ground impingement + Kelvin-Helmholtz roll-up for smoke and ash.
- **1:1 Analytical Particle-vs-Scene Collider Deflection (`set_colliders` / `clear_colliders`)**: Cache-friendly 8-float packed collider buffer (up to 32 colliders, forwarded through `Pixelfx3DManager.set_arena_colliders`) with zero-overhead fast path when empty:
  - **Type 1 (Vertical Capsule/Cylinder)**: Knight bodies, 15 Gothic pillars, and 4 standing braziers — swept entry chord + penetration normal reflection for hard sparks/shards, smooth tangential silhouette wrap-around for volumetric smoke/dust.
  - **Type 2 (Oriented Shield Disc / Deflector Plane)**: Knight Gothic Heater Shield — swept segment-plane intersection + specular reflection (`e = 0.78`) spraying fireballs, sparks, and shards off the shield face.
  - **Type 3 (Arena Outer Curb Containment)**: Inward cylindrical containment reflection keeping high-speed particles inside the sanctuary perimeter.
- **Divergence-Free 3D Solenoidal Curl-Noise Turbulence**: Analytical `∇ × ψ` vector-potential turbulence (`max|∇·v| = 4.77e-4`) keeping volumetric smoke, embers, and arcane streams incompressible and swirl-coherent.

### Real-Time Arena Physics & 100x Collision Engine (`godot/addons/pixelfx3d/core/physics_3d.gd`)

`godot/addons/pixelfx3d/core/physics_3d.gd` runs a zero-`RigidBody3D`, zero-hot-loop-allocation Structure-of-Arrays (SOA) collision & physics engine safe across both **WebGL 2.0** and **Metal 4.0** (toggled via `P`, `?physics=0/1`, or `window.pixelfx3dCmd.physics`):

- **256-Slot Rigid-Body Debris `MultiMesh` + 3D Spatial-Hash Broadphase + Secondary Shattering**: Zero-alloc flat SOA spatial grid (`0.65 m` cells, 512-entry power-of-2 bitmask) resolving true pairwise debris-vs-debris rigid-body collisions (Baumgarte positional separation, restitution, Coulomb tangential friction, real angular velocity torque coupling, and sleep-island wake-up for 28 persistent ambient floor pebbles). High-energy impacts (`vn > 6.5 m/s`) fracture large basalt/ice/magma chunks into 2–3 spinning secondary splinters + spark fans.
- **Swept-Segment Continuous Collision Detection (CCD)**: Tracks `prev_pos -> pos` for both debris and `384`-slot ricochet sparks so `35+ m/s` fragments and sparks never tunnel through thin `0.08 m` Gothic shields, swinging blades, braziers, or pillars.
- **Articulated Multi-Primitive Combat Colliders & Geometric Weapon Contact Solver**: Collides debris and sparks against each knight's Torso capsule, Helm sphere, world-aligned Gothic Heater Shield OBB, and linearly-interpolated Swept Greatsword Capsule (`prev_blade -> blade`, physically batting mid-air rocks with real blade velocity). Automatically detects `blade-vs-blade`, `blade-vs-shield`, `blade-vs-armor`, and `blade-vs-floor` contacts, erupting pinpoint spark fans and contact marks.
- **Complete Static Arena Geometry**: Collides debris, sparks, and cloth against 15 fluted pillars + square plinth OBBs, 4 standing braziers + elevated fire bowls (impacts knock loose glowing golden embers), 7 fallen column drum capsules, and 30 masonry slab & ruined balustrade curb OBBs (preserving the 4 open sanctuary gaps).
- **Verlet Cloth-vs-Geometry & Cloak Coupling**: 2 Gothic Verlet Cloth Sanctuary War Banners (`6x9` each = `108` vertices with live smooth normals) colliding against their own iron flagpoles, stone plinths, knights, and fast flying debris, plus 2-chain knight cloak coupling.
- **64-Slot Surface-Aligned Contact Impact Marks `MultiMesh`**: Lightweight additive contact rings, shield parry flares, blade clash stars, and stone chip flashes stamped directly onto the exact 3D collision plane normal.
- **9 Dynamic 3D Force Field Archetypes & 6-DOF Spring-Damper Camera Rig**: Mapped across all 244 effects with damped recoil, look lag, roll tilt, and FOV impulse.

## 100x 3D Particle Intelligence & Boids Swarm Engine

### A. 1:1 Analytical Tactical Steering (`set_intel_state` / `clear_intel_state`)

Both `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` and `godot/addons/pixelfx3d/core/sim_gd.gd` implement 1:1 identical analytical particle intelligence steering (24-float packed `INTEL_STRIDE = 24` buffer forwarded through `Pixelfx3DManager.set_intel_state` / `clear_intel_state`) with a zero-overhead fast path when disabled:

- **9 Tactical Combat Profiles (`0..8`)** mapped across all 244 effects: `passive`, `homing_intercept` (predictive lead pursuit toward moving targets), `orbit_lock_swarm` (golden-angle 3D helical orbital lock), `blade_slipstream` (greatsword swing wake entrainment), `vortex_converge` (spiral singularity capture & slingshot), `shield_flow_avoid` (predictive flanking around raised Gothic Heater Shields), `chain_arc_seek` (multi-hop magnetic relay across knights & braziers), `flock_murmuration` (phase-coupled 3D coherent flocking waves), and `tactical_guard_aura` (threat-biased protective orbiters).
- **Predictive Scene-Collider Potential-Field Avoidance & Adaptive HDR**: Particles proactively curve around pillars, braziers, and raised shields before hard-collider contact, with optional adaptive HDR modulation (`[1.0, 1.38]`) and exact baseline restoration (`0.00000 m`) on `clear_intel_state()`.

### B. Real-Time Autonomous Swarm-AI Engine (`godot/addons/pixelfx3d/core/particle_intel_3d.gd`)

Zero-`RigidBody3D`, zero-hot-loop-alloc SOA swarm intelligence engine (WebGL 2.0 + Metal 4.0 safe, toggled via `I`, `?intel=0/1`, `window.pixelfx3dCmd.toggle_intel`, or mobile `AI` chip):

- **256 Autonomous Micro-Agents + 128 Tactical Trails/Relays (+2 Draw Calls)**: `IntelAgentsMM` renders theme-matched `SCHEMA.PAL` wisps/seekers/sparks; `IntelSynapseLinksMM` renders delicate crimson/gold electric chain-arc relays on `chain_arc_seek`, subtle constellation threads on orbital/guard profiles, and sleek tapered velocity motion-ribbon tails on all other profiles.
- **Zero-Alloc 3D Spatial-Hash Reynolds Boids & 4-State Tactical FSM**: 256-bucket spatial grid (`1.1 m` cells) computing O(N) Separation + Alignment + Cohesion + Leader-Follow alongside a per-agent 4-state tactical FSM (`GATHER -> HUNT -> EVADE -> DISPERSE`), predictive lead-intercept, look-ahead obstacle & shield-OBB flanking, blade slipstream entrainment, and deterministic `presample_to()` for CLI captures.

## Architecture

| Component | Path | Responsibility |
| --- | --- | --- |
| Bytecode schema & palettes | `godot/addons/pixelfx3d/core/schema.gd` | Layer builders (`ribbon`, `shell`, `solid`, `beam`, `decal`, `burst`, `stream`, `bolts`, `light`), 9 emit modes, 7 easings, Elden Ring linear palettes, compiles layers to 48-float/layer flat bytecode |
| Effect catalog loader | `godot/addons/pixelfx3d/core/library_3d.gd` | Discovers and compiles all 244 scripts under `godot/addons/pixelfx3d/fx/` with zero runtime dictionary allocation |
| 7-batch HDR shaders + noise atlas | `godot/addons/pixelfx3d/core/shaders_3d.gd` | `WeakRef`-cached seamless mipmapped 256x256 RGBA8 noise atlas (FBM / toroidal Voronoi / curl streak / grit) driving 7 spatial shaders: `PARTICLE_ADD`, `PARTICLE_ALPHA` (3D normal-mapped smoke + depth fade), `SLASH_RIBBON` (calligraphic crescent + `dark_core`), `SHELL_ADD` (`hint_screen_texture` refraction + contact rim), `SHELL_SOLID` (crystal & magma parallax), `BEAM_CYL` (double-helix + soft floor fade), `GROUND_DECAL` (4-layer parallax cracks, 24-glyph Great Rune, frost, ripples, hex) |
| Procedural meshes & 17-joint knights | `godot/addons/pixelfx3d/core/meshes_3d.gd` | 100% CW outward procedural meshes (`quad`, 504-tri beveled `ribbon`, 1656-tri `shell`, 196-tri 5-shard `solid`, 784-tri `beam`, `decal`) + 17-joint articulated Damascus-steel PBR knights (`build_tarnished_dummy`) with Gothic Heater Shield, cloned Fresnel `hit_flash`/`status_tint` shader materials, `_SHADER_CLOAK_WIND`, and trail/ghost helpers |
| 3D combat choreography | `godot/addons/pixelfx3d/core/act_3d.gd` | Deterministic, time-scrubbable keyframe + easing + blade-lag engine mapping all 244 effects across 36 Elden Ring combat & ceremonial archetypes |
| Real-time SOA arena physics & collision | `godot/addons/pixelfx3d/core/physics_3d.gd` | Zero-`RigidBody3D` SOA collision & physics engine (WebGL2 + Metal safe): 3D spatial-hash broadphase, 256-slot colliding/shattering debris + 28 ambient pebbles, 384-slot swept-CCD sparks/dust, articulated shield/blade/helm & combat contact solver, 56 static arena obstacles, cloth-vs-geometry (`108` verts), 64 surface-aligned contact marks, 9 force fields, and 6-DOF spring camera |
| 100× 3D particle intelligence & Boids swarm | `godot/addons/pixelfx3d/core/particle_intel_3d.gd` | Zero-`RigidBody3D` SOA swarm-AI engine (WebGL2 + Metal safe): 256 autonomous agents + 128 tactical motion-ribbon trails/chain-arc relays, 256-bucket spatial-hash Reynolds Boids, 9 tactical profiles across all 244 effects, 4-state FSM, predictive lead-intercept, obstacle/shield flanking, blade slipstream, and deterministic `presample_to` |
| 100× 3D anti-clipping solver | `godot/addons/pixelfx3d/core/declip_3d.gd` | Zero-`RigidBody3D` deterministic non-penetration engine (WebGL2 + Metal safe): foot/sabaton ground locking, damped-Jacobian blade-vs-floor / self-torso / opponent-shield solver, shield/limb/cloak clearance + GPU cloak capsule uniforms, knight-vs-knight & arena obstacle separation, spring-arm camera anti-clip, and weapon-trail/ghost clamping |
| C++17 native kernel | `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` | Deterministic analytical multi-bounce ground collision, 1:1 analytical particle-vs-scene collider deflection (`set_colliders`), 1:1 analytical tactical particle intelligence steering (`set_intel_state`, 9 profiles), 3D solenoidal curl-noise turbulence (`∇ × ψ`), P-core worker pool with `seq_cst` wake & `dispatch_mu_` serialization, strict `std::isfinite` guards |
| Pure GDScript fallback | `godot/addons/pixelfx3d/core/sim_gd.gd` | 1:1 analytical fallback (matching ground bounce, scene-collider deflection, tactical particle steering, fluid impingement, and curl-noise physics) automatically selected when no native library is built or when `use_native = false` / `PFX3D_NO_NATIVE=1` |
| Scene manager & player | `godot/addons/pixelfx3d/manager_3d.gd`, `godot/addons/pixelfx3d/player_3d.gd` | Manages the 7 `MultiMeshInstance3D` batches (`top_level = true`, zero-wipe dynamic resize), `set_arena_colliders` / `set_intel_state`, Top-8 dynamic `OmniLight3D` pool, and per-node playback lifecycle |

## Building, Verification & Benchmarks

### Build the C++17 GDExtension (Optional — Automatic GDScript Fallback)

```bash
npm run build:native3d
```

`tools/build-native3d.mjs` compiles `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` with `-O3 -std=c++17` (omitting `-ffast-math` and `-mcpu=native` for IEEE/portability safety) and generates `godot/addons/pixelfx3d/native/pixelfx3d.gdextension` (`compatibility_minimum = "4.4"`). Built binaries (`libpixelfx3d_native.*`) and the generated `.gdextension` manifest are gitignored.

### Verify All 244 3D Effects

```bash
PFX3D_NO_NATIVE=1 npm run check:godot3d    # GDScript fallback: 244/244 parse + sim + choreography + physics + collision
npm run check:godot3d:native               # C++17 native + GDScript parity + collision + worker pool + lifecycle
```

Both scripts drive `godot/verify_3d.gd` via `tools/check-godot3d.mjs`, verifying:

- `ACT3D_OK checked=244 archetypes=36 rig_joints=17` (all 244 effects mapped to 36 archetypes on the 17-joint rig)
- `PHYSICS3D_OK checked=244 fields=9 bounces=6984 cloth_verts=108` (`floor_bounce_ok=true`, 9 force field archetypes, 2 Verlet banners)
- `COLLISION3D_OK math_checks=9 contacts=7055 pairs=92 weapon=25 shatters=7 gd_deflect=104 nat_deflect=104 parity_prim=0.000% parity_med=0.00170m restore_err=0.00000m` (spatial-hash equivalence, 2-rock momentum/separation, `35 m/s` swept CCD anti-tunneling, blade/shield/cloth contacts, and 1:1 GD↔Native analytical collider deflection parity)
- `INTEL3D_OK checked=244 profiles=9 math_checks=10 agents=68 neighbors=281142 evasions=427 hits=29 gd_steered=1295 nat_steered=1295 parity_prim=0.000% parity_med=0.00125m restore_err=0.00000m` (244-FX 9-profile coverage, 10 swarm/Boids/intercept/flanking math tests, live multi-profile arena sim, and 1:1 GD↔Native analytical tactical steering parity)
- `DECLIP3D_OK checked=244 math_checks=14 poses=2424 foot_clips=0 blade_floor=0 blade_self=0 cloak_floor=0 vfx_floor_gd=0 vfx_floor_nat=0` (14 rig/camera/cloak/shield/opponent unit checks, WebGL2 zero-FBO-copy shader guardrail, `EMIT_ORBIT`/`EMIT_IMPLODE` 2-pass collider parity, 2,424-pose full-catalog non-penetration audit, and 0 underground VFX primitives across both GDScript and C++17 native)
- GD↔Native primitive parity (`0.000%`), `0 NaN/Inf`, and `0` orphan leaks

### Performance Benchmark (244 Simultaneous 3D Effects)

```bash
npm run bench:godot3d                      # Headless ABC-CBA benchmark
node tools/bench-godot3d.mjs --metal       # Real Metal GPU MultiMesh buffer upload benchmark
```

Measured on Apple M1 Max (10 cores, macOS arm64, Metal 4.0), ABC-CBA interleaved, 5 warmup + 30 measured ticks/mode (`dt = 1/60s`), measuring CPU simulation + `MultiMesh` upload across all 244 simultaneous effects with full analytical multi-bounce, scene-collider & particle-intelligence fast paths, and solenoidal curl-noise physics active (`0.23%` instance parity vs. Naive):

| Mode | Metal 4.0 Median (ms) | Scene Nodes | Draw Calls | Speedup vs. C++17 Native |
| --- | ---: | ---: | ---: | ---: |
| A. Naive `Node3D` (GDScript) | 99.646 | 21,401 | 15,296 | **84.27×** |
| B. `MultiMesh` (GDScript) | 174.667 | 16 | 7 | **147.71×** |
| C. `MultiMesh` (C++17 Native) | **1.183** | **16** | **7** | **1.00×** |

- **Speedup (GD-MultiMesh / C++17 Native)**: **147.71×** (Metal 4.0, analytical bounce + solenoidal curl active)
- **Speedup (Naive / C++17 Native)**: **84.27×** (Metal 4.0, `0.23%` instance parity)
- **Scene Node Reduction**: `21,401 -> 16` (**1,337.6×**)
- **Draw Call Reduction**: `15,296 -> 7` (**2,185.1×**)

## Authoring & Craft Rules for 3D Effects

Each 3D effect lives at `godot/addons/pixelfx3d/fx/<category>/<name>.gd` and exports `const META := { ... }` and `static func spec() -> Dictionary`.

- **Strict parity**: `META.id` and `META.loop` must match `src/fx/<category>/<name>.js` 1:1.
- **Timing bounds**: Set `hit_time` to `-1.0` for loops/ambient effects, and `0.0 < hit_time < duration` aligned to the climax flash for one-shots. Keep layer `t0`/`t1` in `[0.0, 1.0]` with `t0 < t1`.
- **Ground decals**: Keep `S.decal` `pos0[1]` and `pos1[1]` >= `0.015` to avoid Z-fighting or burying decals underground.
- **Smoke & non-streak bursts**: Use `batch_mode: S.MODE_ALPHA`, isotropic scales, and `stretch: 1.0` for `PARTICLE_SMOKE` (and `S.burst` automatically resets `stretch` to `1.0` for non-streak styles unless overridden).
- **Primitive budget**: Target 6–12 choreographed layers (~55–150 peak primitives) per effect so all 244 effects stay locked at 60 FPS even in simultaneous stress mode.
- **2D / 3D Web Export isolation**: `godot/export_presets.cfg` cleanly isolates both browser targets — `Web` (`preset.0`, `dist/gallery/godot/`) excludes `addons/pixelfx3d/*`, `demo3d.*`, `bench_3d.gd`, and `verify_3d.gd`, while `Web3D` (`preset.1`, `custom_features="web3d"`, `dist/gallery/godot3d/`) excludes the 2D `addons/pixelfx/*` library and 2D demo scenes so each WebAssembly bundle ships only what it needs.
