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
- Godot porting traps: `godot/PORTING.md`
- Verification: `npm run check:all`, `node tools/godot-diff.mjs [--act] <id>`
