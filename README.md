<p align="center">
  <img src="docs/readme/godot3d-showcase.jpg" width="800" alt="Godot 4.7 3D Elden Ring-style VFX showcase: Earth Stomp seismic upheaval with shield-avoiding sparks, Fireball predictive homing embers, Moonveil Glintstone sword slash with blade-slipstream wisps, and Ancient Dragon chain-lightning neural relay.">
  <br>
  <sub><b>Godot 4.7 3D Elden Ring-Style Boss Arena &amp; VFX</b> — 244 procedural dark-fantasy effects in WebGL2 &amp; native C++17</sub>
</p>

<p align="center">
  <img src="docs/readme/montage.gif" width="800" alt="A grid of pixel art effects playing at once: a campfire, a burning skull, a waterfall, a plasma ball, a portal, a tornado and more.">
  <br>
  <sub><b>2D Pixel Art VFX &amp; Acted Animations</b> — 1:1 parity across JavaScript Canvas &amp; Godot 4.7 GDScript</sub>
</p>

# pixelfx.

**<!-- count -->244<!-- /count --> code-driven VFX across 3D Elden Ring-style Godot 4.7 and 2D pixel art, every one a small piece of code.** Flame of Ruin cataclysms, Destined Death detonations, Hoarfrost refractions, Glintstone slashes, fire, explosions, magic, weather, UI, pickups, critters and more — zero external 3D models or sprite sheets required. Play them live in the WebGL2 3D Boss Arena or 2D pixel stage, recolor and mirror them, drop them into a browser or Godot 4.7+ game, or export sprite sheets for any engine. Plus a Claude Code, Codex, and Antigravity skill that makes new ones the way a picky artist would: draft, render, look, refine.

Every 2D effect that involves a character is **acted out**: he winds up, lets go, freezes on contact and recovers, and a
target takes the hit. Twelve whole moves chain the effects into attacks from wind-up to recovery.

It's also a block on Patch: [play pixelfx on Patch](https://patch.gg/patch/pixel-effects), pick an effect and a
palette, and start a browser game from it.

**[live 3d & 2d gallery](https://chaslui.github.io/pixelfx/)** · [3d boss arena (webgl2)](https://chaslui.github.io/pixelfx/godot3d/) · [elden ring 3d grimoire (web docs)](https://chaslui.github.io/pixelfx/docs.html) · [godot 3d guide](docs/GODOT_3D.md) · [catalog](docs/CATALOG.md) · [acting](#acting) · [the skill](#the-skill) · [how it works](#how-it-works)

The method is [Hugo Duprez](https://x.com/HugoDuprez)'s, from [How to make (good) pixel art effects with
Claude](https://www.spritefusion.com/blog/how-to-make-good-pixel-art-effects-with-claude): code is clay, trust your
eyes, feed your references. His [open-source effects](https://www.spritefusion.com/pixel-art-vfx) at Sprite Fusion
set the bar, and `src/core/sim.js` and the effects that say so at the top adapt his code. This repo is our take on
the idea at library scale, with a skill to keep going.

## what's in it.

<!-- catalog -->
| category | effects | some of them |
|---|---|---|
| **moves** | 12 | arrow shot, dash strike, earth stomp, fireball throw, ground pound, holy smite… |
| **fire** | 12 | brazier, campfire, candle, fire breath, fire ring, fire tornado… |
| **explosions** | 12 | barrel explosion, big explosion, cartoon pow, dirt explosion, firework burst, firework rocket… |
| **water** | 12 | bubbles, drip, fountain, geyser, rain splash, ripples… |
| **ice** | 10 | blizzard vortex, freeze, frost breath, frost nova, ice crystal, ice lance… |
| **lightning** | 11 | ball lightning, chain lightning, charge up, electrified, lightning strike, plasma ball… |
| **sci-fi** | 12 | emp blast, energy core, force field, glitch, hologram, jetpack… |
| **melee** | 12 | claw swipe, dagger flurry, double slash, hammer smash, heavy cleave, scythe reap… |
| **impacts** | 11 | blunt hit, bullet impact, critical hit, ground slam, heavy landing, hit flash… |
| **projectiles** | 13 | arrow, bullet tracer, cannon shot, energy disc, signal flare, homing missile… |
| **spawn & death** | 10 | coin drop, disintegrate, dissolve burn, egg hatch, poof, respawn beam… |
| **arcane** | 12 | arcane beam, arcane missiles, arcane orb, blink in, blink out, magic circle cast… |
| **holy** | 10 | blessing, divine shield, feather burst, halo, heal, healing ring… |
| **shadow** | 12 | black hole, curse, dark explosion, eclipse, grasping hands, hex sigil… |
| **status** | 13 | bleeding, burning, charmed, confused, cursed, frozen… |
| **nature** | 13 | acid splash, boulder, earth spike, healing bloom, leaf storm, poison cloud… |
| **weather** | 12 | aurora, blizzard, cherry blossoms, clouds, falling leaves, fireflies… |
| **ui** | 12 | achievement, coin collect, combo counter, confetti, countdown, crit number… |
| **pickups** | 11 | chest open, coin spin, collect burst, crystal shard, gem spin, heart pickup… |
| **transitions** | 10 | blinds, burn away, crt off, diamond wipe, glitch wipe, iris… |
| **critters** | 12 | bat, bird, butterfly, eyeball, fish school, flying skull… |
<!-- /catalog -->

Every effect lives in `src/fx/<category>/<name>.js` (2D JS), `godot/addons/pixelfx/fx/<category>/<name>.gd` (2D Godot 4.7), and `godot/addons/pixelfx3d/fx/<category>/<name>.gd` (3D Elden Ring Godot 4.7). The [catalog](docs/CATALOG.md) lists them all.

## use one.

**In a browser game** (canvas, Phaser, PixiJS, Kaplay, three.js), use the code. No dependencies.

```js
import { createFrame, clearFrame, createFx, composite } from "pixelfx";
import * as frostNova from "pixelfx/fx/ice/frost-nova";

const frame = createFrame(320, 180);                   // your game's pixel resolution
const img = new ImageData(320, 180);
const fx = createFx(frostNova, { x: 160, y: 140 });   // also: flip, angle, seed, palette, light...

function tick(dt) {
  fx.update(dt);
  clearFrame(frame);
  fx.draw(frame, "back");                              // behind characters
  drawCharacters();
  fx.draw(frame, "front");
  composite(frame, img.data, backgroundColor);         // color, then light added on top
  ctx.putImageData(img, 0, 0);                         // scale up with image-rendering: pixelated
}
```

Install from GitHub with `npm i github:ChasLui/pixelfx`, or copy `src/core` and the effects you want.

**In any engine** (Godot, Unity, GameMaker, Defold, LÖVE, Bevy), use sprite sheets:

```bash
node tools/render.mjs ice/frost-nova --sheet
```

That writes a transparent PNG of every frame in a grid and an Aseprite-style JSON (frame rects, durations, and
`meta.pixelfx` with fps, loop, columns and the pivot). Phaser's atlas loader and the Aseprite importers for Godot
and Unity read it. `node tools/sheets.mjs` exports the whole library to `sheets/`.

**In Godot 4.7+** the effects run as native GDScript. `godot/` is a Godot project with the `pixelfx` addon: the
whole core and all 244 effects ported, a `PixelfxPlayer` node, and `PixelfxActPlayer` for the 73 acted-out ones.
The ports route their math through a GDScript port of V8's fdlibm (`core/ieee.gd`), so sin, cos, exp and the rest
match the JS originals to the last bit or one ulp. `node tools/godot-diff.mjs` renders both engines headless and
diffs every frame pixel by pixel: 244 effects pass. `node tools/godot-diff.mjs --act` does the same with the
character, the target and the freeze in the picture: 73 acts pass. Adding or changing an effect means porting it
too; the rules are in `godot/PORTING.md`.

Open `godot/` in Godot 4.7 for the desktop galleries, or copy `godot/addons/pixelfx` (2D) or `godot/addons/pixelfx3d` (3D) into a project. Both Godot viewers also run directly in the browser:

- **3D Elden Ring Boss Arena (WebGL2)**: `node tools/build-godot-web3d.mjs` (`npm run build:godot-web3d`) exports the `Web3D` preset to `dist/gallery/godot3d/` (linked as `godot3d/` on the live site). Pass `?fx=shadow/dark-explosion&embed=1` or drive it live via `window.pixelfx3dCmd` without reloading WebGL2.
- **2D Godot Viewer**: `node tools/build-godot-web.mjs` exports the `Web` preset to `dist/gallery/godot/` (linked as `godot/`), showing one 2D effect or acted performance at a time on the gallery stage. Click, wheel, or arrow keys step through effects, and `?fx=fire/torch` pins a subset.

Run `node tools/serve.mjs` (`npm run gallery`) to preview the Elden Ring gallery (`gallery/index.html`), the styled web docs portal (`gallery/docs.html`), and both exported Godot Web viewers (`godot3d/` and `godot/`) locally. On the site, every effect modal lets you switch between `godot 3d`, `godot 2d`, and `canvas 2d` engines alongside `gdscript 3d`, `gdscript 2d`, and `javascript` code tabs.

```gdscript
var fx := PixelfxPlayer.new()
fx.effect_id = "fire/torch"     # any id from docs/CATALOG.md
add_child(fx)                   # plays at the node's position, nearest-neighbour, loop or one-shot
fx.palette = PackedStringArray(["#102", "#215", "#43a", "#8cf", "#cff", "#fff"])
fx.fx_seed = 3
fx.flip = true
fx.light = 1.5
fx.finished.connect(fx.queue_free)
```

A player created with `playing = false` draws nothing until it plays; set `playing` back to `false` to freeze it
on its last frame.

Acts play through `PixelfxActPlayer` the same way: wind-up, freeze on contact, shake and straw target included.
Simulations step at 120 Hz inside, so the effects look the same as the JS at any frame rate.

Any effect takes a `palette` (a dark-to-bright ramp of hex colors), so a fire can burn blue and a heal can glow
pink without touching its code:

```bash
node tools/render.mjs fire/torch --gif --opts '{"palette": ["#102","#215","#43a","#8cf","#cff","#fff"]}'
```

## godot 3d (elden ring style).

`godot/addons/pixelfx3d/` reimagines all **244** effects in **Godot 4.7 3D** with a dark-fantasy Elden Ring aesthetic — code-driven from start to finish with zero external 3D asset files. Every effect compiles into flat 48-float/layer bytecode and renders through 7 `MultiMeshInstance3D` batches backed by a pre-baked 256×256 seamless 4-channel VFX noise atlas, screen-space refraction domes (`hint_screen_texture`), 4-layer parallax molten fissures, 3D normal-mapped volumetric smoke, and calligraphic `dark_core` Ash of War ribbons.

Explore it right in the browser via the **[live 3D & 2D gallery](https://chaslui.github.io/pixelfx/)** (`gallery/index.html`), the standalone **[3D Boss Arena (WebGL2)](https://chaslui.github.io/pixelfx/godot3d/)** (`node tools/build-godot-web3d.mjs` / `npm run build:godot-web3d` -> `dist/gallery/godot3d/`), and the **[Elden Ring 3D Grimoire](https://chaslui.github.io/pixelfx/docs.html)** (`gallery/docs.html`). Inside the gallery modal, switch seamlessly across `godot 3d`, `godot 2d`, and `canvas 2d` engines and copy snippets from the `gdscript 3d`, `gdscript 2d`, and `javascript` code tabs.

```gdscript
var fx := Pixelfx3DPlayer.new()
fx.effect_id = "shadow/dark-explosion"  # any of the 244 ids from docs/CATALOG.md
fx.fx_scale = 1.0
add_child(fx)                           # auto-binds a shared Pixelfx3DManager (C++17 native or GDScript)
fx.finished.connect(fx.queue_free)
```

Open `godot/demo3d.tscn` in Godot 4.7+ to explore all 244 effects inside a twilight Leyndell/Farum Azula Boss Arena (Cathedral Erdtree over a sea of clouds, cratered moon, baked 512×512 PBR ashlar basalt floor, SSAO, flickering braziers, 2 Gothic Verlet cloth war banners, 256-slot spatial-hash colliding fractured debris with secondary shattering, 384-slot swept-CCD ricochet sparks, 64-slot surface-aligned contact marks, a 256-agent / 9-profile 100× 3D Particle Intelligence & Boids Swarm engine with silky motion trails and electric chain-arc relays, and two 17-joint articulated Damascus-steel PBR knights performing 36 Elden Ring combat choreography archetypes with dual Catmull-Rom HDR weapon trails, real geometric blade/shield/armor/floor contact detection, spectral ghost afterimages, hit-stop time dilation, Action Camera `[C]`, Arena Physics `[P]`, Particle Intelligence AI `[I]`, and All-244 simultaneous stress mode `[A]`).

Every particle, fluid, and solid layer runs 1:1 analytical multi-bounce ground collision (up to 3 bounces + Coulomb sliding + fluid wall-jet/Kelvin-Helmholtz roll-up), 1:1 analytical particle-vs-scene collider deflection (knights, Gothic Heater Shield disc, braziers, pillars, arena curb via `set_arena_colliders`), 1:1 analytical tactical particle intelligence steering (9 combat profiles, predictive lead pursuit, obstacle potential-field avoidance, blade slipstream & adaptive HDR via `set_intel_state`), and divergence-free 3D solenoidal curl-noise turbulence (`∇ × ψ`) in both `godot/addons/pixelfx3d/native/pixelfx3d_native.cpp` and `godot/addons/pixelfx3d/core/sim_gd.gd` — with zero extra draw calls and 100% deterministic time-scrubbing — paired with the zero-`RigidBody3D` SOA Arena Physics (`godot/addons/pixelfx3d/core/physics_3d.gd`) and Particle Intelligence (`godot/addons/pixelfx3d/core/particle_intel_3d.gd`) engines (WebGL2 + Metal safe).

With full analytical bounce, scene-collider fast path, particle intelligence fast path, and solenoidal curl physics active, the optional C++17 GDExtension native kernel (`npm run build:native3d`, with automatic pure-GDScript fallback) runs all 244 simultaneous 3D effects **147.71×** faster than GDScript `MultiMesh` and **84.27×** faster than naive `Node3D` spawning on Metal 4.0 (M1 Max, `0.23%` instance parity), while cutting scene nodes from `21,401 -> 16` (**1,337.6×**) and draw calls from `15,296 -> 7` (**2,185.1×**):

| mode (244 simultaneous 3D FX, Metal 4.0) | median frame | scene nodes | draw calls | speedup vs native |
|---|---:|---:|---:|---:|
| naive `Node3D` (GDScript) | 99.646 ms | 21,401 | 15,296 | **84.27×** |
| 7-batch `MultiMesh` (GDScript) | 174.667 ms | 16 | 7 | **147.71×** |
| 7-batch `MultiMesh` (C++17 Native) | **1.183 ms** | **16** | **7** | **1.00×** |

```bash
npm run build:native3d                  # optional: compile C++17 GDExtension (macOS/Linux/Windows)
npm run build:godot-web3d               # export WebGL2 3D Boss Arena -> dist/gallery/godot3d/
npm run check:godot3d                   # verify all 244 3D effects (works without native lib)
npm run check:godot3d:native            # verify all 244 3D effects + C++17/GDScript parity
npm run bench:godot3d                   # headless ABC-CBA benchmark (add --metal for GPU upload)
npm run gallery                         # local preview of gallery, docs.html, godot/, and godot3d/
```

Full architecture, WebGL2 iframe bridge, API reference, Boss Arena controls, CLI capture flags, and 3D authoring rules live in [docs/GODOT_3D.md](docs/GODOT_3D.md) and the styled [Elden Ring 3D Grimoire](https://chaslui.github.io/pixelfx/docs.html).

## acting.

<p align="center">
  <img src="docs/readme/acts.gif" width="800" alt="A grey dummy fighting a straw target: a three-stroke sword combo, a hammer smash, a ground pound, a holy smite, a frost nova and a run with after-images, each with a wind-up, a freeze on contact and a recovery.">
</p>

An effect on its own looks like a sticker. What sells a hit is the body around it: the wind-up that says something is
coming, the freeze on contact, the target rocking back, the recovery. So the 61 effects with a character, and the 12
moves, say what the body does and when:

```js
export const act = {
  target: { x: 58 },
  poses: [
    [-0.55, GUARD],            // he starts before the effect does (t = 0 is the effect's first frame)
    [-0.3, WIND_UP],
    [0, CUT, "snap"],          // "snap" holds the last pose and jumps on the key
    [0.06, FOLLOW_THROUGH, "snap"],
    [0.86, GUARD],
  ],
  hits: [{ t: 0.06, stop: 0.14, shake: 0.18, amp: 2, push: 2.8, straw: 18 }],   // freeze for 0.14 s on contact
};
```

**Play the whole thing**, character and target included, by swapping `createFx` for `createAct`:

```js
import { createFrame, clearFrame, createAct, composite } from "pixelfx";
import * as slash from "pixelfx/fx/melee/sword-slash";

const act = createAct(slash, { x: 80, y: 140 });

function tick(dt) {
  act.update(dt);                                  // holds still by itself during a freeze
  clearFrame(frame);
  act.draw(frame);                                 // { body: false } and { target: false } leave them out
  composite(frame, img.data, backgroundColor);
  const [sx, sy] = act.shake;                      // throw the picture this far
  ctx.putImageData(img, sx, sy);
}
```

**Got your own character?** Effect ids haven't changed and a sprite sheet is still the effect alone, so existing games
keep working. (Effects drawn on the body paint the stock dummy, so regenerate those if you ship them.) The timing is plain data: read `slash.act`, or `meta.pixelfx.act` in a sprite sheet's
JSON (`windup`, `recovery`, `hits` with `t` and `freeze`, `poses`). Start your own wind-up animation that long before the effect, and
stop updating everything for `freeze` seconds at each hit.

Effects drawn on the body (frost, poison, a scan line) are written against the standing character and follow him
wherever he goes: each pixel of a pose knows which pixel of the standing body it came from. `node tools/act.mjs
<id> --sheet` bakes a whole act, character included, into a sprite sheet.

The body is yours to use too: `skeleton(pose)` gives you every joint of a pose in 3D, to hang your own things on, and
`posedParts(pose)` gives you each part drawn on its own.

## the skill.

The `pixelfx` skill teaches Claude Code, Codex, Antigravity, pi, opencode, dsh and omp to find, use, export and
make effects. Install it as a plugin:

```
/plugin marketplace add ChasLui/pixelfx
/plugin install pixelfx@pixelfx
```

In Codex:

```
codex plugin marketplace add ChasLui/pixelfx
codex plugin add pixelfx@pixelfx
```

In Antigravity:

```
agy plugin install https://github.com/ChasLui/pixelfx
```

In pi:

```
pi install git:github.com/ChasLui/pixelfx
```

pi reads only the `skills/` directory of an installed package; the `.agents/skills` copy is for opencode, dsh and omp.

opencode, dsh and omp need no install: inside this repo they read the skill from `.agents/skills/pixelfx`, a copy
of the real thing that `tools/check-plugins.mjs` keeps identical. Anywhere else, copy `skills/pixelfx` into
`~/.agents/skills/`; opencode also reads `~/.claude/skills/`, omp and dsh do not. Then ask for what you want:

- "Add a frost nova to my mage's ultimate."
- "Make five takes on a coin pickup sparkle and show me the best two."
- "Export the fire and explosions categories as sprite sheets for Godot."
- "This hit effect feels floaty. Make it punchier."
- "Give this spell a wind-up and make the enemy react to it."

## make your own.

```bash
node tools/new.mjs arcane/my-spell       # a working starting point (add --loop for a loop)
node tools/render.mjs arcane/my-spell    # records/arcane/my-spell/contact.png: look at it
node tools/check.mjs arcane/my-spell     # spills, seams, unseeded randomness, slow frames
```

Then go round: look at the contact sheet, fix the worst thing, render again. `--gif` and `--mp4` show the motion,
`--all` shows every frame. `node tools/act.mjs arcane/my-spell` shows an act as consecutive 12 fps steps, because motion
bugs don't show in samples. [AGENTS.md](AGENTS.md) and [src/core/types.d.ts](src/core/types.d.ts) cover the API types, craft bar and verification commands. `node tools/serve.mjs` runs the gallery locally with your effects in it.

## publish it on patch.

Made a browser game with these? Put it on [Patch](https://patch.gg), where people play and remix browser games and
mods. Install `pch`, Patch's command line, then restart your coding agent and ask it to publish the game: the install
gives every agent on your PC Patch's tools. Or run it yourself:

```bash
npm i -g @patchgg/cli      # or: curl -fsSL https://patch.gg/install.sh | sh
pch login
pch init                   # in your game's folder; it says what's next
pch publish
```

Publishing needs [Patch Desktop](https://docs.patch.gg/get-started) open on a Windows PC: it plays your game once to
test it before it goes live. The [quickstart](https://docs.patch.gg/quickstart) has the rest.

## how it works.

- **Two kinds of effect, no images.** Pure effects export `draw(p, t, o)`, the frame at `t` seconds from `t` alone, so
  loops tile with no seam. Simulated effects export `create(o)` and step real particles, debris and lights at 120 Hz,
  so sparks bounce and smoke rolls the same at any frame rate.
- **Two buffers.** `color` takes pixels: opaque, dithered or truly translucent. `light` takes additive glow, added on
  top. Hot things look hot because of the light buffer.
- **Seeded everything.** Every random number comes from the effect's seed, so frame 40 is the same every time.
- **Local space.** Effects draw around their own origin; the painter places, mirrors and rotates them. Directional
  effects face right. A 24×38 stock character stands in for status effects, auras and hits.
- **A real skeleton, drawn down to pixels.** The grey dummy is neutral on purpose, so the eye goes to the move and any effect's
  colors read on it. He's a 3D skeleton with fixed-length bones, pelvis to spine to shoulders, rendered in a few flat tones with one clean
  ink line, the way Dead Cells makes its sprites. So he can twist, bend and really turn round, and depth decides what's in front. Poses hold on 12 fps
  steps, the way hand-drawn sprites do, while particles run at full rate.
- **Same frame shape as Sprite Fusion's VFX** (`{ w, h, ox, oy, color, light }`), so both libraries can draw into
  one frame.

## license.

MIT, code and effects. Use them in anything, commercial included. Parts are adapted from Hugo Duprez's MIT effects
and from Hollow Crown's MIT source, and the Patch Pixel font in `gallery/fonts` is Patch's own and not covered: see
[NOTICE.md](NOTICE.md).

Made by [Patch](https://patch.gg).
