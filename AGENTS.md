# AGENTS.md

Pixel art effects in `src/fx/<category>/<name>.js` with 1:1 Godot 4.7 2D ports in `godot/addons/pixelfx/fx/<category>/<name>.gd` and 3D Elden Ring-style VFX in `godot/addons/pixelfx3d/fx/<category>/<name>.gd`.

- Types & API signatures: `src/core/types.d.ts` and `src/core/index.js`
- Scripts & checks (2D): `package.json` (`npm run check:all`, `node tools/check.mjs <id>`, `node tools/check-godot.mjs --parse <id>`, `node tools/godot-diff.mjs [--act] <id>`, `node tools/index.mjs`, `node tools/render.mjs <id>`, `node tools/act.mjs <id>`)
- Scripts & checks (Godot 3D & site): `docs/GODOT_3D.md`, `npm run build:native3d`, `npm run build:godot-web3d`, `npm run check:godot3d`, `npm run check:godot3d:native`, `npm run bench:godot3d`, `node tools/bench-godot3d.mjs --metal`, `npm run gallery` (`gallery/index.html`, `gallery/docs.html`)
- Godot 3D core subsystems: 17-joint knight rig (`godot/addons/pixelfx3d/core/meshes_3d.gd`), 244-effect / 36-archetype 3D combat choreography (`godot/addons/pixelfx3d/core/act_3d.gd`), zero-`RigidBody3D` SOA arena physics & 100× collision engine (`godot/addons/pixelfx3d/core/physics_3d.gd`: spatial-hash debris-vs-debris, swept CCD, secondary fracture, articulated shield/blade/helm & combat contacts, cloth-vs-geometry, 64 contact marks), zero-`RigidBody3D` SOA 100× 3D particle intelligence & Boids swarm engine (`godot/addons/pixelfx3d/core/particle_intel_3d.gd`: 256 autonomous agents, 128 tactical trails/relays, 9 AI profiles, 4-state FSM, Reynolds Boids, predictive intercept, obstacle/shield flanking, blade slipstream), 1:1 analytical multi-bounce + scene-collider deflection (`set_colliders`) + tactical particle steering (`set_intel_state`) + solenoidal curl-noise kernels (`godot/addons/pixelfx3d/native/pixelfx3d_native.cpp`, `godot/addons/pixelfx3d/core/sim_gd.gd`), multi-phase capture (`godot/demo3d.gd` `--capture-phases=windup,peak,follow --no-hud`), and verification suite (`godot/verify_3d.gd`: `ACT3D_OK`, `PHYSICS3D_OK`, `COLLISION3D_OK`, `INTEL3D_OK`, GD↔Native parity)
- Godot JS↔GDScript semantic traps: `godot/PORTING.md`

## Visual craft bar

Read `src/fx/melee/sword-slash.js`, `src/fx/ice/frost-nova.js`, and `src/fx/explosions/small-explosion.js` as visual references. Render `records/<id>/contact.png` (and `act.png` for acts) and visually inspect at least 2–3 rounds.

- Lines and light, not flat fills: 1 px rims, rings, arcs, streaks, white-hot cores, dark outer steps, soft additive glow pools (`Lights`, `p.glow`).
- Translucent volumes: smoke, vapour, dust, mist must use `P.SMOKE` / `P.VAPOUR` / `P.DUST` or `p.disc`, never dithered checkerboards.
- Choreography in phases: anticipation/charge → 1–2 frame white hero flash → spread → lingering decay. Vary particle size, speed, delay, and life.
- Coordinates & depth: `(0, 0)` is anchor (feet/impact/base), `y = 0` is floor, directional faces right. Split tilted floor rings (`sy ~ 0.16`) with far half in `drawBack` and near half in `draw`.
- Acts: opposite-direction wind-up before `t = 0`, bold silhouette change on release, hit-stop `0.03..0.2 s` aligned to the effect's hit constant, overshoot follow-through, blade lag on swings, `yaw` for body turns, `onBody: true` when using `o.actor`.
- 3D choreography, physics, collision & particle intelligence: keep `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` and `godot/addons/pixelfx3d/core/sim_gd.gd` mathematically 1:1 (including `set_colliders` deflection and `set_intel_state` tactical steering) and deterministic/time-scrubbable (`set_fx_time`); keep `godot/addons/pixelfx3d/core/physics_3d.gd` and `godot/addons/pixelfx3d/core/particle_intel_3d.gd` zero-`RigidBody3D` SOA for WebGL2 + Metal safety; verify 3D edits with `npm run check:godot3d:native` (`ACT3D_OK`, `PHYSICS3D_OK`, `COLLISION3D_OK`, `INTEL3D_OK`) and `--capture-phases=windup,peak,follow`.
- Credit Hugo Duprez / Sprite Fusion MIT header if adapting one of his recipes; never copy a specific game's sprite or logo.
