# CONTEXT

Durable facts that are expensive to re-measure. Every number here comes from a local run on an Apple Silicon Mac with
native Godot 4.7.2 (`godot --headless`), and every optimisation listed as landed passed
`node tools/godot-diff.mjs --strict <id>` with worst mean 0.00 and match 100.0 %.

## Render budget

- A 320×180 effect is 57,600 pixels. 60 fps allows 16.7 ms per frame, so **0.29 µs per pixel**.
- The interpreted cost of one pixel: one `Callable` dispatch, the shader record writes and the composite branch.
  Measured floor is 0.68 µs per pixel (see below), which is 2.4× over the 60 fps budget before any effect math.

## Weather effect families (320×180, live path, ms per frame)

| Effect | ms | Note |
|---|---|---|
| `weather/shooting-stars` | 67.8 | closest to the floor |
| `weather/rain` | 203 | precipitation: cost sits in `L.trips` per-drop strokes and `L.field` samples |
| `weather/fog` | 211 | row_pass everywhere |
| `weather/snow` | 211 | precipitation |
| `weather/aurora` | 222 | row_pass |
| `weather/god-rays` | 227 | row_pass |
| `weather/storm` | 253 | row_pass |
| `weather/blizzard` | 291 | precipitation |

Machinery floor, measured on a copy of `weather/fog.gd` with both per-pixel lambda bodies replaced by `pass` and driven
through `PX.create_fx` (20 warm frames): **39.1–39.4 ms per frame**, while the original runs 193–194 ms per frame.
The effect math is 154 ms (79 %). The floor alone is 2.4× the 60 fps budget, so the sky/ambient family cannot reach
60 fps live at 320×180; its ceiling is about 26 fps.

Precipitation split, measured on `weather/rain.gd` copies in one interleaved run (20 warm frames each, two rounds):

| Rain variant | ms per frame |
|---|---|
| original | 186–192 |
| three `pixel_pass` bodies emptied, `L.trips` intact | 74–78 |
| passes and the `L.trips` callback body emptied | 42–44 |

So the machinery floor is 42–44 ms (0.74 µs per pixel, close to the fog figure), the pass math is 31 ms, and the drop
strokes with their field samples are 112 ms (60 %). The floor alone is 2.6× the 60 fps budget, so this family cannot
reach 60 fps either; its ceiling is about 23 fps. Do not quote the intermediate 74 ms line as a floor: it still
contains every drop.

Reaching 60 fps needs one of: pre-rendered frame sheets (0 ms per frame, the default gallery path), a GPU shader
variant (per-pixel cost drops to nanoseconds, but the frames stop matching the CPU reference), or a canvas of at most
about 16k pixels.

## Noise lattice cache (the largest landed win)

`RNG.rand(a, b, c)` is a pure integer hash. The four corner values of `tile_noise` therefore depend only on the lattice
index and the seed, never on the frame. Build a static `PackedFloat64Array` of corner values once, then read four
entries per pixel and reassemble `lerp(lerp(a, b, ux), lerp(c, d, ux), uy) * 2.0 - 1.0` in the original order.
The result is bit-identical.

| Effect | before ms | after ms |
|---|---|---|
| `lightning/storm-cloud` | 586 | 57.5 |
| `ice/frost-breath` | 443 | 88.6 |
| `water/waterfall` | 447 | 126 |
| `nature/poison-cloud` | 309 | 115.6 |
| `scifi/laser-grid` | 308 | 76.9 |
| `weather/shooting-stars` | 255 | 67.8 |
| `nature/tornado` | 240 | 155 |
| `arcane/portal` | 233 | 168 |

Apply the same cache to any new per-pixel `tile_noise` or `tile_fbm` call. `tile_fbm` is four octaves, so cache each
octave with its own `(px * k, seed + o * 101)` key.

## What does not pay

- Tables for `M.pow`: it is the native builtin. Replacing it with a table made `ice/frost-breath` slower (443 → 478 ms).
- `a / b` rewritten as `a * (1.0 / b)`: saves a divide and loses bit parity.
- Merging the two callables of `LIB.haze` into one record callback: the only caller covers about 1.1k pixels per frame,
  and the A/B run showed no gain (450 vs 455 ms). Reverted.
- Packing the four composite byte writes into one `encode_u32`: no gain. Reverted.

## Remaining big effects

`explosions/nuke` runs 566–615 ms per frame. `plume` is 49 % (per-pixel closure with two `sqrt` calls, a branch chain
and one or two blends), `draw_ps` 17 %, composite 120 ms. Inlining the fast-path pixel body would save about 1.02×.
That is below the noise of this machine, so it is not done.

## Measurement caveat

Timings move 10–15 % between runs, and the host load ranged from 14 to 122 during these measurements. Treat deltas
under 15 % as noise and prefer the ratios above 1.3×.
