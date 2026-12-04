# AGENTS.md

pixelfx is a Node library of pixel art effects, packaged as a skill for Claude Code (`.claude-plugin/`), Codex
(`.codex-plugin/`, `.agents/plugins/`) and Antigravity (`.antigravity-plugin/`). pi installs the repo as a package,
which exposes `skills/`; opencode, dsh and omp read `.agents/skills/pixelfx`, a copy of `skills/pixelfx/SKILL.md`.

Measured performance facts live in `CONTEXT.md`: the per-pixel budget, the noise lattice cache, and what does not pay.

## Commands

| Task | Command |
|---|---|
| One effect | `node tools/check.mjs fire/torch` |
| Every effect | `node tools/check.mjs` |
| See an effect | `node tools/render.mjs fire/torch` then open `records/fire/torch/contact.png` |
| See the motion | `node tools/render.mjs fire/torch --gif` |
| Search effects | `node tools/list.mjs frost` |
| Start a new effect | `node tools/new.mjs arcane/my-spell` |
| Verify the Godot ports | `node tools/godot-diff.mjs fire ice` |
| Verify the Godot acts | `node tools/godot-diff.mjs --act` |
| Godot gallery | open `godot/` in Godot 4.7 |
| Godot web demo | `node tools/build-godot-web.mjs` → `dist/gallery/godot/` |
| Regenerate registry and catalog | `node tools/index.mjs` |
| Plugin manifests | `node tools/check-plugins.mjs` |

## Rules

- One effect is one file: `src/fx/<category>/<name>.js`, kebab-case. Shared code lives in `src/core/` and
  `src/fx/<category>/_lib.js`; effects import them.
- Deterministic: never `Math.random()` or `Date`. Use `rng`, `rand`, `burst`, `cycle` and `o.seed`.
- Fill `meta`: `name`, `desc` (12..180 chars), `tags`, `size` `[w, h]` whole pixels 8..480, `origin` `[x, y]`,
  `duration` 0..12 s, `bg` from the backdrops. `x`, `y`, `flip`, `angle`, `light` are reserved option names.
- One-shots draw nothing at `t = duration`. Loops are seamless.
- Honour `o.palette` (`fit(o.palette, n)` accepts any length) and `o.seed`.
- Report errors and warnings. Fix what `node tools/check.mjs <id>` reports, then look at the render.
- `src/fx/index.js` and `docs/CATALOG.md` are generated. Edit the effect, then run `node tools/index.mjs`.
- The version lives in `package.json`, `.claude-plugin/plugin.json`, `.codex-plugin/plugin.json` and
  `.antigravity-plugin/plugin.json`. Change all four, then run `node tools/check-plugins.mjs`.
- Keep `README.md` and `skills/pixelfx/SKILL.md` commands true. A command that fails is a bug.
- Keep `godot/addons/pixelfx` in pixel parity with `src/`: port every new or changed effect there, and keep
  `node tools/godot-diff.mjs` passing for the whole library. Rules live in `godot/PORTING.md`.
- The quality bar is `docs/AUTHORING.md` ("The bar"): lines and light, not fills. Credit an adapted recipe.
