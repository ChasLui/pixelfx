# Godot 4.7 Porting Traps

Static structure and pixel parity are checked by `tools/check-godot.mjs --parse` and `tools/godot-diff.mjs [--act]`. Read `godot/addons/pixelfx/fx/explosions/small-explosion.gd`, `ice/frost-nova.gd`, and `melee/sword-slash.gd` for module layout.

Non-obvious JS↔GDScript semantic differences that cause silent drift:

- 32-bit int ops: use `BITS.i32(v)` for `v | 0`, `BITS.imul(a, b)` for `Math.imul`, `BITS.i32(expr) & 255` for float channel masks.
- Rounding & wrap: JS `Math.round(-2.5) = -2` differs from GDScript `round`; use `M.jround(x)`. For JS `((x % m) + m) % m`, use `fmod(fmod(x, m) + m, m)` rather than `fposmod` when 1-ULP wrap matters.
- Zero-guard: preserve JS `len || 1` as `x if x != 0.0 else 1.0` (not `maxf(x, 1e-6)`).
- Closures & inner classes: GDScript lambdas capture values by snapshot (not JS reference); move mutated captured state to `class Inst` methods/fields. Inner classes cannot see outer `const`/`static func`: use `const SELF = preload("res://...")`.
- RNG stream parity: preserve left-to-right argument evaluation order for `R.range`/`R.pick`/`R.chance`; keep fresh `RNG.rng(...)` vs shared `R` identical to JS; keep `RNG.rand(x, y, s)` as pure hash.
- Color sign mismatch: JS `hex()`/`rgb()` are signed int32 while `Uint32Array` reads unsigned; GDScript `PackedInt64Array` is unsigned (`PackedInt32Array` sign-extends). Compare buffer colors with `BITS.i32(...)` on both sides or mirror the JS branch.
- Strict types & arity: annotate lambda params and Variant dictionary reads (`var x: float = ...`); `FLY.cycle`/`stream`/`burst` callbacks must take 4 args `(age, life, r, _i)`; use `PackedFloat32Array` for JS `Float32Array`.
- Acts & headless exit: call `ACT.act_bounds(mod)` before `create_act` so `RIG.posed` cache warms in JS order. `WARNING: N ObjectDB instances were leaked at exit` on `godot --headless` exit is benign static-cache teardown noise.
