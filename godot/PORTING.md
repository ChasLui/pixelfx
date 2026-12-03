# GDScript 移植契约（pixelfx → Godot 4.7.2）

本文件是 `src/core/*.js` → `godot/addons/pixelfx/core/*.gd` 与全部 effect 移植的唯一契约。
移植目标：语义 1:1。同一个 id、同一组 options（palette/seed/flip/angle/light…），JS 与 GDScript 渲染出的帧在容差内逐像素一致。

## 目录与文件

- core 模块一个文件对一个 JS 文件：`math.gd`、`color.gd`、`painter.gd`（含 Frame）、`font.gd`、`shapes.gd`、`particles.gd`（fly/cycle/stream/burst）、`sim.gd`（Particles/Lights/Blazes/Bits/P/PF/B/sparkle/flare/band/crystal）、`scene.gd`、`fx.gd`（Frame 创建/composite/createFx/resolveOptions）、`actor.gd`、`rig.gd`、`poses.gd`、`chain.gd`、`act.gd`。
- 不设 facade。effect 按需 preload，别名固定：
  ```gdscript
  const M = preload("res://addons/pixelfx/core/math.gd")       # clamp/lerp/seg/smooth/bump/noise/fbm/tile_fbm/loop_noise/ease/jround
  const C = preload("res://addons/pixelfx/core/color.gd")     # rgb/red/green/blue/alpha/hex/to_hex/mix/scale/luma/ramp/fit/at/blend/PAL/RAMP/WHITE/BLACK
  const PX = preload("res://addons/pixelfx/core/fx.gd")       # create_frame/clear_frame/painter_for/composite/resolve_options/create_fx
  const SIM = preload("res://addons/pixelfx/core/sim.gd")     # Particles/Lights/Blazes/Bits/P/PF/B/GRAVITY/FIRE_RAMP/SMOKE_RAMP/sparkle/flare/band/crystal
  const FLY = preload("res://addons/pixelfx/core/particles.gd") # fly/flyV/burst/cycle/stream
  const SH = preload("res://addons/pixelfx/core/shapes.gd")   # bolt/forks/star/ngon/trail
  const SC = preload("res://addons/pixelfx/core/scene.gd")    # backdrop/BACKDROPS
  const FT = preload("res://addons/pixelfx/core/font.gd")     # FONTS/text_width/raster_text
  const A = preload("res://addons/pixelfx/core/actor.gd")     # stock_actor/draw_actor/actor_alpha_of/HERO2/DUMMY_PAL
  const RIG = preload("res://addons/pixelfx/core/rig.gd")     # posed/skeleton/STAND/shortfall/posedParts
  const ACT = preload("res://addons/pixelfx/core/act.gd")     # create_act/act_timing/act_bounds/pose_at/lerp_pose/Target/SKINS
  const CH = preload("res://addons/pixelfx/core/chain.gd")    # chain/shift_keys/shift_hits
  const RNG = preload("res://addons/pixelfx/core/rng.gd")     # hash/rand/rng/Rng
  const BITS = preload("res://addons/pixelfx/core/bits.gd")   # i32/ushr/imul/wrap32/xor32
- effect 一个文件一个效果：`godot/addons/pixelfx/fx/<category>/<name>.gd`，id 不变（`fire/torch`）。`<category>/_lib.gd` 对应 `src/fx/<category>/_lib.js`，同目录效果共用。

## effect 文件形态

```gdscript
const PX = preload("res://addons/pixelfx/core/all.gd")

const META := {
    name = "Torch",
    desc = "…12..180 chars…",
    tags = ["fire", "torch"],
    size = Vector2i(72, 120),
    origin = Vector2i(36, 94),
    duration = 2.0,
    loop = true,
    fps = 30,
    bg = "dark",
    options = { palette = ["#4a1712", "..."], seed = 4 },
}

static func draw(p, t, o) -> void:
    var F = PX.fit(o.palette, 9)
    ...

# 模拟类（JS 导出 create）改为：
static func create(o) -> Inst:
    return Inst.new(o)

class Inst extends RefCounted:
    var t := 0.0
    func update(dt: float) -> void: ...
    func draw(p, t, o) -> void: ...
    # 可选：func draw_back(p, t, o) -> void
```

- `META` 的 key 与 JS `meta` 完全一致；数值字段 duration/fps 用 float；size/origin 用 `Vector2i`。
- 模拟实例的 `draw(p, t, o)` 统一带三个参数（JS 里 createFx 传 `impl.draw(p, tt, opts)`，多余参数忽略）。
- `act` 效果：`const ACT := {...}`，key 与 JS `act` 一致（poses 是 `[t, pose, how]` 数组数组）。
- 禁止修改 `src/` 下任何 JS；移植不改变 JS 的行为。

## 语义规则（必须逐条遵守）

1. **32 位整数**。JS 的颜色/位运算都在 int32 上。GDScript 侧统一用：
   - `PX.i32(v)`：等价 JS `v | 0`（float 截断 + wrap 到 int32）。
   - 无符号右移 `x >>> n` → `(x & 0xFFFFFFFF) >> n`（或对取通道直接 `(x >> n) & 255`，64 位算术右移低位一致）。
   - `Math.imul(a, b)` → `PX.imul(a, b)`。
   - 通道截断 `expr & 255`（expr 为 float）→ `PX.i32(expr) & 255`。
2. **Math.round ≠ round()**。JS `Math.round(-2.5) = -2`，GDScript `round(-2.5) = -3`。统一用 `M.jround(x)`（`floor(x + 0.5)`）。
3. **JS `%`**（保号）→ float 用 `fmod`。JS 的 `wrap(x,m) = ((x%m)+m)%m` **不能**用 `fposmod`：两次加减会扰动 1 ULP（`1.6 + (-5.5e-17)` 让 JS 仍等于 1.6、`% 1.6 == 0`，而 fposmod 保留 epsilon，帧序错位）。一律用 `fmod(fmod(x, m) + m, m)`（见 `LIB.js_wrap`）。整数负数取模 → `((x % m) + m) % m` 用 int 版或 `x & 3` 这类掩码直接等价。
4. **hash/rand/Rng 必须位级一致**：`hash(*ns)` 每个参数先 `i32()`；mulberry32 用 imul + 掩码。harness 的 `rng` 模式必须 EXACT 通过。
5. **lambda 捕获是值快照**（GDScript 语义）。JS 闭包按引用捕获。凡回调内需要"后来"的变量：移植时改为显式参数或在回调内重算。绘制回调（shade/circle/each 的 fn）一般在同一次调用内执行完，不受影响。
6. **JS truthiness**：`fn(...) || o.c`、`if (!c) return`、`a ?? b` → `ret if (ret != null and ret != 0) else o.c`、`if c == 0: return`、`a if a != null else b`。
7. **数组即 GDScript Array**：JS `[x, y]` → `[x, y]`（Array）；点表 `[[x,y],...]` 同。遍历用 `for e in arr`。JS 对象（pose/options）→ Dictionary，key 顺序保持插入序（两边一致）。
8. **Math 函数映射**：`Math.floor→floor(i)`、`Math.ceil→ceil(i)`、`Math.abs→abs`、`Math.sqrt→sqrt`、`Math.atan2→atan2`、`Math.hypot(a,b,c)→sqrt(a*a+b*b+c*c)`、`Math.pow→pow`、`Math.sin/cos/tan/exp/log→同名`、`Math.min/max→min/max`、`Math.sign→sign`。
9. **字符串**：`str[i]` 单字符、`String(str)`→`str()`、`parseInt(s,16)`→`str.hex_to_int()`（ GDScript `"1a".hex_to_int()` 等价）、`padStart(2,"0")`→`"%02x" % v`。
10. **不接受未定义行为**：`$`/`%` 字符串格式化只用于生成字符串，不用于逻辑。
11. **性能注意**：shade/each 每像素回调是热路径；不要在回调里分配 Dictionary，除非 JS 也分配（OUT 除外）。
12. **禁止注释**。解释写进命名。
13. 每个移植完的 effect 必须过 `node tools/godot-diff.mjs <id>`（容差见该工具输出），不过不收工。

## 已定案的实现事实（勿重新发明）

- `rng.gd` 已位级验证（hash/rand/Rng 与 JS 逐位一致）。`Rng.int(a,b)` → `.int_r(a,b)`，`Rng.sign()` → `.sign_r()`。
- 颜色缓冲一律 `PackedInt64Array`（等价 JS Uint32Array 的无符号语义；写入前颜色值已是 0..0xFFFFFFFF，无需再掩码）。
- `math.gd` 已验证 noise/noise2/fbm/tile_noise/tile_fbm/loop_noise/ease/smooth/bump/pingpong 与 JS 一致。
- GDScript 全局内建会截胡未限定的同名调用（`hash/rand/clamp/wrap/lerp` 都有全局版本）。跨模块一律通过 preload 别名调用；同模块内部自调用若与内建撞名，用 `_私有孪生`（见 rng.gd 的 `_hash32`）。
- inner class 看不到外层 static/const/preload。inner class 需要什么就在自己体内 preload（见 fx.gd 的 `class Fx`）。
- 探测脚本方法（含 static）：`REFS.has_method_named(obj, "name")`（`core/refs.gd`）。`has_method` 与 `"x" in script` 对 GDScript 资源不可用。
- lambda 参数必须显式标注类型（`func(x: float, y: float, o) -> void:`），否则内部 `:=` 推断失败；从 Variant 派生的局部变量显式写 `var x: float = ...`。
- const 字典字面量裸 key 会变成 StringName（`META.name`）；运行时 String 与 StringName 作为字典键等价，无需处理。
- 解析检查命令：`godot --headless --path godot --check-only --script res://addons/pixelfx/core/<file>.gd`（必须零 SCRIPT ERROR）。
- `ieee.gd` 是 V8 `src/base/ieee754.cc`（fdlibm）的逐函数移植。`math.gd` 的 sin/cos/tan/asin/acos/atan/atan2/exp/log/log2/cbrt 全部走它；`Math.pow` 的 NaN/Inf/整数特例与 `Math.hypot` 的缩放式实现也在 `math.gd`。11 个函数 × 4096 抽样对比 Node `Math.*`：8 个函数 0 差异；sin/cos/asin/acos/atan2 各有 <7% 抽样差 1 ulp（clang 默认 FMA 收缩所致，视觉无关）。
- **Godot 4.7.2 的十进制字面量解析有 1 ulp 误差**：131 个抽样字面量里 25 个落到相邻 double（源码字面量与 `String.to_float` 同错，如 `1.57079632673412561417e+00` 得到 `0x3FF921FB54400001`）。要求与 JS 位级一致的常量必须 `words(hi, lo)` 位构造；`const` 里不能调函数，就改 `static var X: Array[float] = [...]`。只参与像素量化的普通常量保留十进制。

## effect 文件形态（以三个已通过的参考为准，写之前先读）

- `godot/addons/pixelfx/fx/explosions/small-explosion.gd`（模拟类 + Bits/Blazes/Lights/scorch）
- `godot/addons/pixelfx/fx/ice/frost-nova.gd`（sim + crystal/band/flare + act）
- `godot/addons/pixelfx/fx/melee/sword-slash.gd`（纯绘制 + act + 闭包→成员方法）

硬规则（全部来自真实踩坑）：
1. JS `for (let i = 0; i < R.range(a, b); i++)` 的条件**每次迭代都消耗随机数**（包括最后失败的那次求值）。必须移植成 `var i := 0` + `while i < int(round(R.range(a, b) ...)):` + `i += 1`，不能改成一次性的 for。
2. Particles/Bits 的 `ground` Callable 签名是 `(x) -> float`（JS 里 `() => 0` 会被多参调用；GDScript 严格）。默认 `func(_x) -> float: return INF`。
3. 颜色常量禁止手写打包字面量（`0xFF60B0FF` 这类手算错过一次）。用 `static var WARM: int = C.rgb(255, 176, 96)` / `C.hex("#...")`，static var 必须显式 `: int` 标注。
4. 模拟类实例：`static func create(o) -> Inst`，`class Inst extends RefCounted`，方法 `update(dt)`（单参数）、`draw(p, t, o)`、可选 `draw_back(p, t, o)`。Fx 会传三参调 draw。
5. inner class 引用外层：`const SELF = preload(<本文件路径>)`，外层常量/静态用 `SELF.X`（见参考）。
6. JS 里"先声明后赋值"的闭包捕获（如 `onLand` 引用尚未创建的 `blazes`）→ 改成实例方法 `func _on_land(x, y)`，通过成员访问。
7. `act` 导出必须是 `const ACT := {...}`（core 用 get_script_constant_map 读）；pose 字典直接写字面量（不要 merge），数值从 READY/STAND 抄进字面量。
8. `<category>/_lib.js` 移植为 `<category>/_lib.gd`，同一 category 效果共用（library 扫描会跳过 `_` 开头文件）。

# 收工门槛

每个效果必须 `node tools/godot-diff.mjs <id>` 输出 `pass`（163 帧以内的逐像素对比，阈值 mean≤1.2、match≥98.5%）。整个 category：`node tools/godot-diff.mjs <category>` 全 pass 才算完成。诚实移植后仍超容差的（混沌系统 libm 级漂移）不要放宽阈值，报告出来。
有 `meta.actor` 的效果（带替身小人的 73 个）还要比对角色同框帧：`godot-diff` 默认同时比较 `clear` 帧和带 actor 的 staged 帧，角色位置、alpha 与小人的绘制都要逐像素一致。
`META` 里没有 `act` 键：act 数据是脚本常量 `ACT`，运行时判定用 `ACT.act_of(mod)`，不要写 `meta.has("act")`（web demo 曾因此把 73 个 act 效果当普通效果播）。
有 act 的效果还要 `node tools/godot-diff.mjs --act <id>` 输出 `pass`（30 fps、最多 6 s，角色与靶子同框，逐帧像素 + shake 向量比对）。

## RNG 流陷阱（wave-2 补充，来自 lightning 全绿复盘）

- **fresh generator 陷阱**：JS `zigzag(rng(o.seed, 4, f), ...)` 这类调用点是**新建**生成器，不是复用效果里的共享 `r`。移植时逐调用点核对；用共享 r 会让每帧 bolt 全错位。
- **实参求值序**：JS 函数实参从左到右求值，`ps.spawn(..., R.range(a,b), R.range(c,d), R.pick(STONE), R.chance(p))` 先消耗 range 再 pick/chance；GDScript 里不要把 pick/chance 提前存变量。
- **Float32Array 语义**：JS `Float32Array` 是 32 位浮点累加，GDScript 用 `PackedFloat32Array`（不是普通 float 数组），否则云雾类逐像素累加会漂移。

## 回调等参（wave-2 新增）

GDScript 的 Callable 调用参数个数严格。JS 里多余的实参会被忽略，GDScript 会运行时报错。所有回调形参表必须与 JS 调用点完全一致：
- `FLY.cycle` / `FLY.stream` / `FLY.burst` 的 fn 是 `(age, life, r, i)` 四参（r 是 Rng，i 是粒子序号），即使 JS 源里写三个参数，GDScript 也要写四个（第四个用 `_i`）。
- painter 回调：`shade/each` 的 fn 是 `(x, y, sx, sy)` 或 `(lx, ly, out)` 四参；`circle/disc/ellipse/ring` 的 c/a 是 `(d, ang)` 两参；`beam/arc` 是 `(u, v)` 两参；`line` 是 `(u)` 一参（或纯值）。
- `ground` 是 `(x) -> float`；`onLand` 是 `(x, y)`；`keep`（band）是 `(ang) -> bool`。

## 颜色符号陷阱（位点清单）

JS 的 `hex()/rgb()` 常量是 **int32 有符号**（alpha=255 时必然为负），而颜色缓冲是 `Uint32Array`，读回**无符号**。
因此 JS 里：

- `bufColor !== W[0]` → 对任何不透明调色板颜色**恒为真**；
- `bufColor === W[0]` → **恒为假**。

GDScript 侧 `PackedInt64Array` 全程无符号，同一行代码会变成"相等时成立"——语义相反。若该条件还门控了
RNG 消耗（如 `mote = c != W[0] and rand(...) < 0.14`），随机流从该帧起整条错位，直到粒子死亡才重新汇合。

规则：**不要归一化符号**（`BITS.i32(CONST)` 只修复 `!==` 方向）。直接移植 JS 的等效分支：
删除该比较，`!==` 情形保留恒真分支，`===` 情形保留恒假分支。

已修复位点（改动前被 godot-diff 阈值放行，sweep 全绿不能证明忠实）：

| 位置 | JS 表达式 | JS 实际语义 | GD 修法 |
|---|---|---|---|
| `fx/pickups/chest-open.gd` mote | `c !== W[0]` | 恒真，且每像素消耗 rand | 删除比较，`rand(bx,by,23) < 0.14` |
| `fx/pickups/chest-open.gd` flash | `b.c === W[0]` | 恒假 | 恒取亮色分支 |
| `fx/spawn/shatter-death.gd` glint | `c !== C[3]` | 恒真 | `col0 != BITS.i32(F[3])` |
| `core/rig.gd` ink | `Col[i] === INK` | 恒假 | `c == BITS.i32(INK)` |

不需要改的相邻位点：`shatter-death.gd` 的 `col0 == col[i]`（两侧值集不相交，实际等价）；
`rig.gd` 的 `colors[k] = INK` 与 ring 的 `inks[k] = 1` 是赋值/字面量，不是比较。

## wave-3 补充（22 category 全绿后汇总）

- **零保护**：JS `Math.hypot(dx, dy) || 1`、`d / (len || 1)` 必须保留 `|| 1` 语义（`x if x != 0.0 else 1.0`）。
  用 `maxf(x, 1e-6)` 会让归一化向量与 JS 差 1e-6 级，长链运动放大到像素。
- **Dictionary/Variant 推断**：凡从 pose/particle/options 字典取出的数值，`var` 必须显式标注类型（`var x: float = ...`）；
  否则 `:=` 推断失败或推断成 Variant，逐帧运算退化为动态派发且可能改变整数/浮点行为。
- **共享 Rng 实例**：`dust` 与 `ps` 必须是同一个 `Rng`（JS 里都是 `R`）。给某个 Particles 传新生成器会立刻分叉。
- **`rand(x,y,s)` 保持纯哈希**：粒子类的 `rand` 是坐标哈希，不消耗流；不要替换成 `Rng` 调用。
- **JS 常量比较**：缓冲值与 `hex()/rgb()` 常量做 `===` 恒假、`!==` 恒真（见"颜色符号陷阱"）；
  移植时直接写等效分支，不要引入符号归一化。
- **`for (i < R.range(a,b))`**：条件每次求值都消耗随机数，包括最后一次失败求值 → 必须 `while`。已在上面列过，仍是最易踩的一条。
- **inner class 的常量/helper**：外观类（`class Inst`）看不到外层 `const`/`static func`，需要就在 class 体内 `preload` 或复制常量。

## act 路径的两个专属陷阱（act 逐像素比对复盘）

- **int64 缓冲里的 32 位颜色是符号扩展的**：`frame.color` 是 `PackedInt64Array`，而 `actor.gd`/`rig.gd` 的中间容器是
  `PackedInt32Array`，写入时 0xFFxxxxxx 变负数；`REST_PX` 由 `C.hex()` 生成是正值。所以比较缓冲颜色与调色板常量必须
  两侧都 `BITS.i32(...)`（`act.gd` 的 `v == rest_px` 即此坑），不能依赖 int64 相等。
- **`RIG.posed` 的按姿势键缓存与预热顺序**：`key_of` 把姿势数值取整成键，同键的首个命中决定几何。JS `renderAct`
  先调 `actBounds` 再 `createAct`（1/12 步长采样会先填充缓存）。Godot 侧渲染 act 前也必须先 `ACT.act_bounds(mod)`
  （`verify_act.gd`、`act_player.gd` 都如此），否则首帧键命中不同几何，身体错位约 1px、持续十几帧。
- **act 比对必须逐进程隔离**：JS 的 `RIG.posed` 是模块级缓存，键按姿势取整；同一进程里先跑过的 effect 会改变后来
  effect 的首个键命中，参照帧因此漂移。`tools/godot-diff.mjs --act` 为每个 id 起独立子进程（`PFX_ACT_CHILD=1`），
  Godot 侧同样每 id 一个进程；自己写验证脚本时照此隔离。

## headless 退出警告是已知噪音

`godot --headless` 退出时会打印 `WARNING: N ObjectDB instances were leaked at exit` 与
`ERROR: 2 resources still in use at exit`。它们来自 `LIB._scripts` 等 `static var` 持有的 effect 脚本在关闭顺序里晚于
ObjectDB 检查释放，**不是运行时泄漏**：正常运行不增长，帧渲染不受影响。不要为此改静态缓存。

## Player rendering

`PixelfxPlayer` renders only while `playing` is true: a player created paused shows nothing until its first play,
and pausing keeps the last drawn frame. The gallery relies on this to keep hundreds of tiles off the CPU.

## Web demo

`godot/export_presets.cfg` holds one preset, `Web`. `node tools/build-godot-web.mjs` exports `demo.tscn` to
`dist/gallery/godot/` with threads off, so plain static hosting serves it. On web `demo.gd` runs a viewer that
shows one effect at a time (`?fx=` pins ids); the grid mode builds a player only for a tile entering the screen,
because 244 live players exhaust a browser. `tools/build-gallery.mjs` runs that
export when a `godot` binary is on PATH; the gallery workflow installs Godot 4.7.2 and the export templates.
