---
name: pixelfx
description: Use, recolor, export, and author code-driven pixel art VFX and acted animations in pixelfx (JS + Godot 4.7).
license: MIT
compatibility: Node 18 or newer. ffmpeg is optional (GIF and MP4 previews).
---

# pixelfx

- Find existing effects: `node tools/list.mjs <words>`
- Render contact sheet / GIF / sprite sheet: `node tools/render.mjs <id> [--gif|--sheet|--opts '{"palette":[...]}']`
- Preview an act: `node tools/act.mjs <id>`
- Authoring bar & workflow: `AGENTS.md`
- API types: `src/core/types.d.ts`
- Godot porting traps (2D): `godot/PORTING.md`
- Godot 3D Elden Ring VFX addon (`godot/addons/pixelfx3d/`): `docs/GODOT_3D.md` (17-joint knight rig in `godot/addons/pixelfx3d/core/meshes_3d.gd`, 244-effect / 36-archetype combat choreography in `godot/addons/pixelfx3d/core/act_3d.gd`, zero-`RigidBody3D` SOA arena physics & 100× collision engine in `godot/addons/pixelfx3d/core/physics_3d.gd`, zero-`RigidBody3D` SOA 100× 3D particle intelligence & Boids swarm engine in `godot/addons/pixelfx3d/core/particle_intel_3d.gd`, 1:1 analytical multi-bounce + scene-collider deflection + tactical particle steering (`set_intel_state`) + solenoidal curl-noise kernels in `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` and `godot/addons/pixelfx3d/core/sim_gd.gd`)
- 3D multi-phase capture & WebGL2 controls: `godot --path godot res://demo3d.tscn -- --capture <dir> --fx <id> --capture-phases=windup,peak,follow --no-hud`; live arena hotkeys `[C]` Action Camera / `[P]` Arena Physics / `[I]` Particle Intelligence AI (`?actcam=0/1&physics=0/1&intel=0/1`, `window.pixelfx3dCmd`)
- 3D WebGL2 export & Elden Ring gallery/docs portal: `npm run build:godot-web3d`, `npm run gallery` (`gallery/index.html`, `gallery/docs.html`)
- Verification: `npm run check:all`, `node tools/godot-diff.mjs [--act] <id>`, `npm run check:godot3d`, `npm run check:godot3d:native`, `npm run bench:godot3d`, `node tools/bench-godot3d.mjs --metal`
