# Godot 4.7 3D Elden Ring-Style VFX (`pixelfx3d`)

`godot/addons/pixelfx3d/` is a self-contained Godot 4.7+ 3D dark-fantasy VFX addon covering all **244** effects from `docs/CATALOG.md` across 21 categories (1:1 ID and `loop` parity with `src/fx/`). Every effect is code-driven with procedural meshes, a pre-baked 4-channel VFX noise atlas, screen-space refraction, parallax fissures, 3D normal-mapped volumetric smoke, and an optional C++17 GDExtension native kernel that accelerates 244 simultaneous 3D effects by **103x–153x** over naive `Node3D` spawning.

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

The arena features a custom twilight skybox with cratered lunar shading, a Cathedral Erdtree rising above a three-tier sea of clouds, distant gothic spires, baked 512x512 weathered ashlar basalt PBR floor tiles with damp reflections and tarnished-gold Great Rune inlays, SSAO, four flickering iron braziers, and two articulated Damascus-steel PBR knights (`build_tarnished_dummy`) that react to `hit_time` and shockwaves.

### Interactive Controls

- `Right` / `Space`: next effect
- `Left`: previous effect
- `Tab`: jump to next category
- `R`: replay current effect (or reset 244-effect stress mode)
- `A`: toggle All-244 simultaneous stress mode
- `N`: toggle C++17 Native vs. pure GDScript fallback backend at runtime
- `Left Drag`: orbit camera (`Right` / `Middle Drag`: vertical pan, `Wheel`: zoom)
- `Esc`: quit

### Headless / Metal CLI Capture Flags

```bash
godot --path godot --resolution 1280x720 res://demo3d.tscn -- \
  --capture /tmp/pixelfx3d_cap \
  --fx melee/sword-slash,ice/frost-nova,shadow/dark-explosion \
  --stress
```

Supported user args after `--`: `--capture <dir>`, `--fx <id1,id2,...>`, `--stress`, `--no-hud`.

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
godot3d/?fx=shadow/dark-explosion&embed=1&seed=42&speed=0.5&playing=1&knights=1&palette=%23120820,%235A2EA6,%23B784FF,%23F5ECFF&stress=1
```

| Parameter | Behavior |
| --- | --- |
| `fx` | Initial effect ID (e.g. `shadow/dark-explosion`) or comma-separated subset |
| `embed=1` | Hides the standalone HUD chrome for clean iframe embedding inside the gallery modal |
| `seed` | Deterministic integer seed (`fx_seed`) |
| `palette` | Comma-separated 4-color hex ramp override (dark -> mid -> bright -> white-hot) |
| `speed` | Playback `speed_scale` multiplier (e.g. `0.5`, `1.0`, `2.0`) |
| `playing` | `1` to play, `0` to start paused |
| `knights` | `1` to show the articulated Damascus-steel PBR knights, `0` to hide them |
| `stress=1` | Starts directly in All-244 simultaneous stress mode |

### Zero-Reload Iframe Control Bridge (`window.pixelfx3dCmd`)

When embedded inside `gallery/index.html` (`gallery/app.js`), the parent modal drives the running WebGL2 iframe without reloading WASM or reinitializing the arena by writing a command payload to `iframe.contentWindow.pixelfx3dCmd` and incrementing `iframe.contentWindow.pixelfx3dCmdSeq`. `godot/demo3d.gd` polls `window.pixelfx3dCmdSeq` on Web builds and applies updates immediately — including zero-reload `fx` hot-swapping, replay, play/pause, `speed`, `seed`, `palette`, `knights`, and `stress` toggles.

### WebGL2 (`gl_compatibility`) Automatic Pure-GDScript Fallback

Browser WebGL2 exports run on Godot's `gl_compatibility` renderer without native C++ GDExtension libraries. At startup, `Pixelfx3DManager` detects that `Pixelfx3DNative` is unavailable and automatically selects the 1:1 analytical pure-GDScript kernel (`godot/addons/pixelfx3d/core/sim_gd.gd`) while preserving the 7-batch `MultiMesh` rendering architecture and shader visual fidelity.

### Styled Web Documentation Portal & GitHub Pages CI

- **Web Docs Portal**: `gallery/docs.html` renders the Elden Ring 3D Grimoire (live architecture guide, API reference, verified M1 Max benchmarks, and authoring workflow) styled to match `gallery/index.html` and `gallery/style.css`, paired with `gallery/assets/godot3d-showcase.jpg`.
- **GitHub Pages CI**: `.github/workflows/gallery.yml` installs Godot 4.7 web export templates, builds both the 2D (`Web`) and 3D (`Web3D`) browser exports alongside the gallery and `docs.html`, and deploys the complete `dist/gallery/` site to GitHub Pages.

## Architecture

| Component | Path | Responsibility |
| --- | --- | --- |
| Bytecode schema & palettes | `godot/addons/pixelfx3d/core/schema.gd` | Layer builders (`ribbon`, `shell`, `solid`, `beam`, `decal`, `burst`, `stream`, `bolts`, `light`), 9 emit modes, 7 easings, Elden Ring linear palettes, compiles layers to 48-float/layer flat bytecode |
| Effect catalog loader | `godot/addons/pixelfx3d/core/library_3d.gd` | Discovers and compiles all 244 scripts under `godot/addons/pixelfx3d/fx/` with zero runtime dictionary allocation |
| 7-batch HDR shaders + noise atlas | `godot/addons/pixelfx3d/core/shaders_3d.gd` | `WeakRef`-cached seamless mipmapped 256x256 RGBA8 noise atlas (FBM / toroidal Voronoi / curl streak / grit) driving 7 spatial shaders: `PARTICLE_ADD`, `PARTICLE_ALPHA` (3D normal-mapped smoke + depth fade), `SLASH_RIBBON` (calligraphic crescent + `dark_core`), `SHELL_ADD` (`hint_screen_texture` refraction + contact rim), `SHELL_SOLID` (crystal & magma parallax), `BEAM_CYL` (double-helix + soft floor fade), `GROUND_DECAL` (4-layer parallax cracks, 24-glyph Great Rune, frost, ripples, hex) |
| Procedural meshes & knights | `godot/addons/pixelfx3d/core/meshes_3d.gd` | 100% CW outward procedural meshes (`quad`, 504-tri beveled `ribbon`, 1656-tri `shell`, 196-tri 5-shard `solid`, 784-tri `beam`, `decal`) + `WeakRef`-cached 256x256 Damascus/chainmail PBR articulated Tarnished Knight & Crucible Adversary |
| C++17 native kernel | `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` | Analytical deterministic physics (4th-order Taylor small-drag expansion), P-core worker pool with `seq_cst` wake & `dispatch_mu_` serialization, strict type & `std::isfinite` guards, writes 20-float/instance `MultiMesh` buffers directly |
| Pure GDScript fallback | `godot/addons/pixelfx3d/core/sim_gd.gd` | 1:1 analytical fallback automatically selected when no native library is built or when `use_native = false` / `PFX3D_NO_NATIVE=1` |
| Scene manager & player | `godot/addons/pixelfx3d/manager_3d.gd`, `godot/addons/pixelfx3d/player_3d.gd` | Manages the 7 `MultiMeshInstance3D` batches (`top_level = true`, zero-wipe dynamic resize), Top-8 dynamic `OmniLight3D` pool, and per-node playback lifecycle |

## Building, Verification & Benchmarks

### Build the C++17 GDExtension (Optional — Automatic GDScript Fallback)

```bash
npm run build:native3d
```

`tools/build-native3d.mjs` compiles `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` with `-O3 -std=c++17` (omitting `-ffast-math` and `-mcpu=native` for IEEE/portability safety) and generates `godot/addons/pixelfx3d/native/pixelfx3d.gdextension` (`compatibility_minimum = "4.4"`). Built binaries (`libpixelfx3d_native.*`) and the generated `.gdextension` manifest are gitignored.

### Verify All 244 3D Effects

```bash
PFX3D_NO_NATIVE=1 npm run check:godot3d    # GDScript fallback: 244/244 parse + sim + 0 NaN/Inf
npm run check:godot3d:native               # C++17 native + GDScript parity + worker pool + lifecycle
```

Both scripts drive `godot/verify_3d.gd` via `tools/check-godot3d.mjs`.

### Performance Benchmark (244 Simultaneous 3D Effects)

```bash
npm run bench:godot3d                      # Headless ABC-CBA benchmark
node tools/bench-godot3d.mjs --metal       # Real Metal GPU MultiMesh buffer upload benchmark
```

Measured on Apple M1 Max (10 cores, macOS arm64, Godot `4.7.2.stable.official.ed1daf0bf`), ABC-CBA interleaved, 5 warmup + 30 measured ticks/mode (`dt = 1/60s`), measuring CPU simulation + `MultiMesh` upload across all 244 simultaneous effects (0.23% instance parity vs. Naive):

| Mode | Headless Median (ms) | Metal 4.0 Median (ms) | Active 3D Primitives | Scene Nodes | Draw Calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| A. Naive Node3D (GDScript) | 88.132 | 95.047 | 15,280 | 21,401 | 15,296 |
| B. MultiMesh (GDScript) | 117.821 | 118.141 | 15,315 | 16 | 7 |
| C. MultiMesh (C++17 Native) | 0.576 | 0.922 | 15,315 | 16 | 7 |

- **Speedup (Naive / C++17 Native)**: **153.01x** (Headless) / **103.03x** (Metal 4.0)
- **Speedup (GD-MultiMesh / C++17 Native)**: **204.55x** (Headless) / **128.07x** (Metal 4.0)
- **Scene Node Reduction**: `21,401 -> 16` (**1,337.6x**)
- **Draw Call Reduction**: `15,296 -> 7` (**2,185.1x**)

## Authoring & Craft Rules for 3D Effects

Each 3D effect lives at `godot/addons/pixelfx3d/fx/<category>/<name>.gd` and exports `const META := { ... }` and `static func spec() -> Dictionary`.

- **Strict parity**: `META.id` and `META.loop` must match `src/fx/<category>/<name>.js` 1:1.
- **Timing bounds**: Set `hit_time` to `-1.0` for loops/ambient effects, and `0.0 < hit_time < duration` aligned to the climax flash for one-shots. Keep layer `t0`/`t1` in `[0.0, 1.0]` with `t0 < t1`.
- **Ground decals**: Keep `S.decal` `pos0[1]` and `pos1[1]` >= `0.015` to avoid Z-fighting or burying decals underground.
- **Smoke & non-streak bursts**: Use `batch_mode: S.MODE_ALPHA`, isotropic scales, and `stretch: 1.0` for `PARTICLE_SMOKE` (and `S.burst` automatically resets `stretch` to `1.0` for non-streak styles unless overridden).
- **Primitive budget**: Target 6–12 choreographed layers (~55–150 peak primitives) per effect so all 244 effects stay locked at 60 FPS even in simultaneous stress mode.
- **2D / 3D Web Export isolation**: `godot/export_presets.cfg` cleanly isolates both browser targets — `Web` (`preset.0`, `dist/gallery/godot/`) excludes `addons/pixelfx3d/*`, `demo3d.*`, `bench_3d.gd`, and `verify_3d.gd`, while `Web3D` (`preset.1`, `custom_features="web3d"`, `dist/gallery/godot3d/`) excludes the 2D `addons/pixelfx/*` library and 2D demo scenes so each WebAssembly bundle ships only what it needs.
