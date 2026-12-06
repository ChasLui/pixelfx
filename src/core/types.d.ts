export type Backdrop = "dark" | "ground" | "sky" | "light" | "black";

export type WeaponName =
  | "sword"
  | "greatsword"
  | "dagger"
  | "spear"
  | "hammer"
  | "scythe"
  | "claw"
  | "bow"
  | "pistol"
  | "launcher"
  | "handle";

export type SkinName = "flash" | "char" | "ice" | "shadow" | "holy" | "red" | "shock" | "poison";

export type PoseTransition = "snap" | "out" | "in" | "line";

export type ColorInput = number | string;

export type ReservedOptionName = "x" | "y" | "flip" | "angle" | "light";

export interface EffectOptions {
  palette?: ColorInput[];
  seed?: number;
  x?: number;
  y?: number;
  flip?: boolean;
  angle?: number;
  light?: number;
  actor?: ActorData;
  [key: string]: unknown;
}

export interface EffectMeta {
  name: string;
  desc: string;
  tags: string[];
  size: [number, number];
  origin: [number, number];
  duration: number;
  loop?: boolean;
  fps: number;
  bg: Backdrop;
  actor?: 1 | 2;
  options?: Record<string, unknown>;
}

export interface MaskData {
  w: number;
  h: number;
  data: Uint8Array;
}

export interface ActorData {
  mask: MaskData;
  pixels: Uint32Array;
  x: number;
  y: number;
  w: number;
  h: number;
  head: [number, number];
  chest: [number, number];
}

export interface Frame {
  w: number;
  h: number;
  ox: number;
  oy: number;
  color: Uint32Array;
  light: Uint32Array;
}

export interface ShadeOut {
  c: number;
  a: number;
  l: number;
  k: number;
}

export type ColorOrFn1 = number | ((u: number) => number);
export type AlphaOrFn1 = number | ((u: number) => number);
export type ColorOrFn2 = number | ((a: number, b: number) => number);
export type AlphaOrFn2 = number | ((a: number, b: number) => number);

export interface SpriteOptions {
  scale?: number;
  a?: number;
  flip?: boolean;
  flipY?: boolean;
  tint?: number;
}

export interface TextOptions {
  font?: "mini" | "big";
  scale?: number;
  align?: "left" | "center" | "right";
  outline?: number;
  shadow?: number;
  a?: number;
}

export declare class Painter {
  constructor(frame: Frame);
  frame: Frame;
  fade: number;
  lightK: number;
  layer: "back" | "front";
  reset(): this;
  place(x: number, y: number, flip?: boolean, angle?: number): this;
  px(x: number, y: number, c: number): void;
  dot(x: number, y: number, c: number, a?: number): void;
  blend(x: number, y: number, c: number, a: number): void;
  disc(cx: number, cy: number, r: number, c: ColorOrFn2, a: AlphaOrFn2): void;
  get(x: number, y: number): number;
  light(x: number, y: number, c: number, k?: number): void;
  each(x0: number, y0: number, x1: number, y1: number, fn: (lx: number, ly: number, sx: number, sy: number) => void): void;
  shade(x0: number, y0: number, x1: number, y1: number, fn: (x: number, y: number, out: ShadeOut) => number | void): void;
  line(x0: number, y0: number, x1: number, y1: number, c: ColorOrFn1, a?: AlphaOrFn1): void;
  polyline(pts: [number, number][], c: ColorOrFn1, a?: AlphaOrFn1): void;
  beam(x0: number, y0: number, x1: number, y1: number, width: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  circle(cx: number, cy: number, r: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  ellipse(cx: number, cy: number, rx: number, ry: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  ring(cx: number, cy: number, r: number, w: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  arc(cx: number, cy: number, r: number, w: number | ((u: number) => number), a0: number, a1: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  rect(x: number, y: number, w: number, h: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  poly(pts: [number, number][], c: ColorOrFn2, a?: AlphaOrFn2): void;
  tri(x0: number, y0: number, x1: number, y1: number, x2: number, y2: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  glow(x: number, y: number, r: number, c: number, k?: number): void;
  glowLine(x0: number, y0: number, x1: number, y1: number, r: number, c: number, k?: number): void;
  glowRing(x: number, y: number, R: number, r: number, c: number, k?: number): void;
  sprite(rows: string[], pal: Record<string, ColorInput>, x: number, y: number, opts?: SpriteOptions): void;
  text(str: string, x: number, y: number, c: ColorOrFn2, opts?: TextOptions): void;
  measure(str: string, opts?: TextOptions): { w: number; h: number };
  mask(m: MaskData, x: number, y: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
  outline(m: MaskData, x: number, y: number, c: ColorOrFn2, a?: AlphaOrFn2): void;
}

export interface Pose {
  x?: number;
  y?: number;
  crouch?: number;
  lean?: number;
  twist?: number;
  turn?: number;
  yaw?: number;
  hx?: number;
  hy?: number;
  fx?: number;
  fy?: number;
  fz?: number;
  bx?: number;
  by?: number;
  bz?: number;
  ffx?: number;
  ffy?: number;
  fbx?: number;
  fby?: number;
  fzz?: number;
  bzz?: number;
  weapon?: WeaponName | null;
  sa?: number;
  two?: boolean;
  offWeapon?: WeaponName | null;
  sb?: number;
  armsFront?: boolean;
  toeF?: number;
  toeB?: number;
  face?: string;
  ghost?: number;
  wl?: number;
  wz?: number;
  pull?: number;
  nocked?: boolean;
}

export type PoseKey = [t: number, pose: Pose, how?: PoseTransition];

export interface ActHit {
  t: number;
  stop?: number;
  shake?: number;
  amp?: number;
  push?: number;
  straw?: number;
  flash?: number;
  skin?: SkinName | null;
  shiver?: number;
  at?: number;
  target?: boolean;
}

export interface ActDust {
  t: number;
  x: number;
  n: number;
  dir: number;
}

export interface Act {
  target?: { x: number; y?: number } | false;
  targets?: Array<{ x: number; y?: number }>;
  poses: PoseKey[];
  hits?: ActHit[];
  dust?: ActDust[];
  onBody?: boolean;
  follow?: number;
}

export interface SimulatedInstance {
  update(dt: number, o?: EffectOptions): void;
  draw(p: Painter, t?: number, o?: EffectOptions): void;
  drawBack?(p: Painter, t?: number, o?: EffectOptions): void;
}

export interface PureEffectModule {
  meta: EffectMeta;
  draw(p: Painter, t: number, o: EffectOptions): void;
  drawBack?(p: Painter, t: number, o: EffectOptions): void;
  actorAlpha?(t: number, o: EffectOptions): number;
  act?: Act;
}

export interface SimulatedEffectModule {
  meta: EffectMeta;
  create(o: EffectOptions): SimulatedInstance;
  actorAlpha?(t: number, o: EffectOptions): number;
  act?: Act;
}

export type EffectModule = PureEffectModule | SimulatedEffectModule;

export interface LiveFx {
  meta: EffectMeta;
  options: EffectOptions;
  readonly t: number;
  update(dt: number): void;
  draw(frame: Frame, layer?: "back" | "front"): void;
  stop(): void;
  done(): boolean;
}

export interface LiveAct {
  readonly t: number;
  readonly shake: [number, number];
  update(dt: number): void;
  draw(frame: Frame, opts?: { body?: boolean; target?: boolean }): void;
  done(): boolean;
}

export declare class Rng {
  constructor(seed?: number);
  next(): number;
  range(a: number, b: number): number;
  int(a: number, b: number): number;
  chance(p: number): boolean;
  sign(): -1 | 1;
  pick<T>(arr: readonly T[]): T;
  gauss(): number;
}

export declare const P: {
  readonly SPARK: 0;
  readonly MOTE: 1;
  readonly STREAK: 2;
  readonly FLAKE: 3;
  readonly VAPOUR: 4;
  readonly DUST: 5;
  readonly STAR: 6;
  readonly EMBER: 7;
  readonly SMOKE: 8;
  readonly FIRE: 9;
  readonly BRAND: 10;
  readonly GRIT: 11;
};

export declare const PF: {
  readonly SMOKES: 1;
  readonly BIG: 2;
  readonly BACK: 4;
};

export declare const B: {
  readonly SHARD: 0;
  readonly CHUNK: 1;
  readonly DRIP: 2;
};

export interface ParticlesOptions {
  rng?: Rng;
  seed?: number;
  ground?: (x: number) => number;
  sparks?: readonly ColorInput[];
  haze?: ColorInput | null;
  onLand?: ((x: number, y: number) => void) | null;
}

export declare class Particles {
  R: Rng;
  list: Record<string, unknown>[];
  t: number;
  ground: (x: number) => number;
  sparks: number[];
  haze: number | null;
  onLand: ((x: number, y: number) => void) | null;
  constructor(opts?: ParticlesOptions);
  spawn(k: number, x: number, y: number, vx: number, vy: number, life: number, col?: ColorInput, size?: number, delay?: number, flag?: number): void;
  readonly count: number;
  update(dt: number): void;
  draw(p: Painter, layer?: "back" | "front"): void;
}

export declare class Blazes {
  ps: Particles;
  list: Record<string, unknown>[];
  constructor(ps: Particles);
  add(x: number, y: number, life: number, power: number): void;
  readonly count: number;
  update(dt: number): void;
  drawBack(p: Painter): void;
}

export interface BitSpec {
  kind?: number;
  x: number;
  y: number;
  vx?: number;
  vy?: number;
  a?: number;
  va?: number;
  s?: number;
  c?: ColorInput;
  ramp?: readonly ColorInput[];
  g?: number;
  drag?: number;
  bounce?: number;
  life?: number;
}

export declare class Bits {
  list: Record<string, unknown>[];
  ground: (x: number) => number;
  constructor(opts?: { ground?: (x: number) => number });
  add(b: BitSpec): void;
  readonly count: number;
  update(dt: number): void;
  draw(p: Painter): void;
}

export declare class Lights {
  list: Record<string, unknown>[];
  constructor();
  add(x: number, y: number, r: number, color: ColorInput, k: number, life: number): void;
  update(dt: number): void;
  draw(p: Painter): void;
}

export declare class Target {
  x: number;
  y: number;
  constructor(x?: number, y?: number);
  hit(push: number, straw?: number, flash?: number, skin?: SkinName | null, shiver?: number): void;
  update(dt: number): void;
  draw(p: Painter): void;
}

export interface ChainCue {
  fx: EffectModule;
  t?: number;
  until?: number;
  x?: number | ((t: number) => number);
  y?: number | ((t: number) => number);
  flip?: boolean;
  [key: string]: unknown;
}

export interface BoundsBox {
  x0: number;
  y0: number;
  x1: number;
  y1: number;
}

export declare const GRAVITY: number;
export declare const FIRE_RAMP: number[];
export declare const SMOKE_RAMP: number[];
export declare const BACKDROPS: readonly Backdrop[];
export declare const READY: Pose;
export declare const STAND: Pose;
export declare const SKINS: Record<SkinName, [number, number]>;
export declare const WHITE: number;
export declare const BLACK: number;
export declare const INK: number;
export declare const PATCH: number;
export declare const PAL: Record<string, string[]>;
export declare const RAMP: Record<string, number[]>;
export declare const HERO: string[];
export declare const HERO2: string[];
export declare const HERO_PAL: Record<string, string>;
export declare const DUMMY_PAL: Record<string, string>;
export declare const FONTS: Record<"mini" | "big", Record<string, string[]>>;

export declare function createFrame(w: number, h: number, ox?: number, oy?: number): Frame;
export declare function clearFrame(f: Frame): Frame;
export declare function painterFor(frame: Frame): Painter;
export declare function resolveOptions(meta: EffectMeta, o?: EffectOptions): EffectOptions;
export declare function createFx(mod: EffectModule, o?: EffectOptions): LiveFx;
export declare function createAct(mod: EffectModule, o?: EffectOptions): LiveAct;
export declare function composite(f: Frame, out: Uint8ClampedArray | Buffer, bg?: null | number | Uint32Array, lightK?: number): Uint8ClampedArray | Buffer;
export declare function backdrop(kind: Backdrop, w: number, h: number, groundY?: number): Uint32Array;
export declare function stockActor(k?: 1 | 2): ActorData;
export declare function drawActor(p: Painter, actor?: ActorData, a?: number): void;
export declare function actorAlphaOf(mod: EffectModule, t: number, o: EffectOptions): number;
export declare function actSpan(mod: EffectModule): { from: number; to: number };
export declare function actBounds(mod: EffectModule): BoundsBox;
export declare function actTiming(mod: EffectModule): Record<string, unknown> | null;
export declare function poseAt(track: readonly PoseKey[], t: number): Pose;
export declare function lerpPose(a: Pose, b: Pose, u: number): Pose;
export declare function posed(pose: Pose): Record<string, unknown>;
export declare function skeleton(pose: Pose): Record<string, [number, number, number]>;
export declare function posedParts(pose: Pose): Record<string, unknown>;
export declare function textWidth(str: string, font?: "mini" | "big"): number;
export declare function chain(cues: readonly ChainCue[]): (o: EffectOptions) => SimulatedInstance;
export declare function shiftKeys(keys: readonly PoseKey[], dt: number, over?: Pose & { dx?: number }): PoseKey[];
export declare function shiftHits(hits: readonly ActHit[], dt: number): ActHit[];
export declare function fit(palette: readonly ColorInput[], n: number): number[];
export declare function ramp(list: readonly ColorInput[]): number[];
export declare function hex(s: ColorInput): number;
export declare function toHex(c: number): string;
export declare function rgb(r: number, g: number, b: number, a?: number): number;
export declare function red(c: number): number;
export declare function green(c: number): number;
export declare function blue(c: number): number;
export declare function luma(c: number): number;
export declare function mix(a: number, b: number, t: number): number;
export declare function scale(c: number, k: number): number;
export declare function at(ramp: readonly number[], t: number): number;
export declare function blend(ramp: readonly number[], t: number): number;
export declare function hash(...ns: number[]): number;
export declare function rng(...ns: number[]): Rng;
export declare function rand(...ns: number[]): number;
export declare function noise(x: number, seed?: number): number;
export declare function noise2(x: number, y: number, seed?: number): number;
export declare function fbm(x: number, y: number, seed?: number, octaves?: number): number;
export declare function tileNoise(x: number, y: number, px?: number, py?: number, seed?: number): number;
export declare function tileFbm(x: number, y: number, px?: number, py?: number, seed?: number, octaves?: number): number;
export declare function loopNoise(phase: number, radius?: number, seed?: number): number;
export declare function clamp(x: number, a?: number, b?: number): number;
export declare function lerp(a: number, b: number, t: number): number;
export declare function invLerp(a: number, b: number, x: number): number;
export declare function remap(x: number, a0: number, a1: number, b0: number, b1: number): number;
export declare function fract(x: number): number;
export declare function wrap(x: number, m: number): number;
export declare function seg(t: number, t0: number, t1: number): number;
export declare function smooth(e0: number, e1: number, x: number): number;
export declare function bump(t: number, t0: number, t1: number): number;
export declare function pingpong(x: number): number;
export declare function dist(x0: number, y0: number, x1: number, y1: number): number;
export declare function angleTo(x0: number, y0: number, x1: number, y1: number): number;
export declare function fly(x: number, y: number, vx: number, vy: number, t: number, g?: number, drag?: number): [number, number];
export declare function flyV(vx: number, vy: number, t: number, g?: number, drag?: number): [number, number];
export declare function burst(n: number, seed: number, fn: (r: Rng, i: number) => void): void;
export declare function cycle(t: number, period: number, count: number, seed: number, life: number | ((g: Rng) => number), fn: (age: number, life: number, r: Rng, i: number) => void): void;
export declare function stream(t: number, t0: number, t1: number, rate: number, seed: number, life: number | ((g: Rng) => number), fn: (age: number, life: number, r: Rng, i: number) => void): void;
export declare function bolt(r: Rng, x0: number, y0: number, x1: number, y1: number, opts?: { jag?: number; depth?: number }): [number, number][];
export declare function forks(r: Rng, path: readonly [number, number][], opts?: { count?: number; len?: number; jag?: number; spread?: number }): [number, number][][];
export declare function star(cx: number, cy: number, r0: number, r1: number, n?: number, rot?: number): [number, number][];
export declare function ngon(cx: number, cy: number, r: number, n?: number, rot?: number): [number, number][];
export declare function trail(pos: (t: number) => [number, number], t: number, n: number, dt: number): [number, number][];
export declare function sparkle(p: Painter, x: number, y: number, arm: number, c: number, tip?: number, k?: number): void;
export declare function flare(p: Painter, x: number, y: number, L: number, k: number, ramp: readonly ColorInput[]): void;
export declare function band(p: Painter, cx: number, cy: number, r: number, sy: number, th: number, k: number, ramp: readonly ColorInput[], keep?: (ang: number) => boolean, hot?: boolean): void;
export declare function crystal(p: Painter, x: number, base: number, h: number, w: number, lean: number, ramp: readonly ColorInput[], opts?: { a?: number; white?: number; glint?: number }): void;
export declare const TAU: number;
export declare const ease: Record<string, (u: number) => number>;
