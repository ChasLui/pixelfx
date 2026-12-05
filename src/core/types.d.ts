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

export interface Painter {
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

export declare const GRAVITY: number;
export declare const FIRE_RAMP: number[];
export declare const SMOKE_RAMP: number[];
export declare const BACKDROPS: readonly Backdrop[];
export declare const READY: Pose;
export declare const STAND: Pose;
export declare const SKINS: Record<SkinName, [number, number]>;
export declare const WHITE: number;
export declare const PAL: Record<string, string[]>;

export declare function createFrame(w: number, h: number, ox?: number, oy?: number): Frame;
export declare function clearFrame(f: Frame): Frame;
export declare function painterFor(frame: Frame): Painter;
export declare function resolveOptions(meta: EffectMeta, o?: EffectOptions): EffectOptions;
export declare function createFx(mod: EffectModule, o?: EffectOptions): LiveFx;
export declare function createAct(mod: EffectModule, o?: EffectOptions): LiveAct;
export declare function composite(f: Frame, out: Uint8ClampedArray | Buffer, bg?: null | number | Uint32Array, lightK?: number): Uint8ClampedArray | Buffer;
export declare function fit(palette: readonly ColorInput[], n: number): number[];
export declare function hex(s: ColorInput): number;
export declare function rgb(r: number, g: number, b: number, a?: number): number;
export declare function mix(a: number, b: number, t: number): number;
export declare function scale(c: number, k: number): number;
export declare function at(ramp: readonly number[], t: number): number;
export declare function rng(...ns: number[]): Rng;
export declare function rand(...ns: number[]): number;
export declare function clamp(x: number, a?: number, b?: number): number;
export declare function lerp(a: number, b: number, t: number): number;
export declare function seg(t: number, t0: number, t1: number): number;
export declare function smooth(e0: number, e1: number, x: number): number;
export declare function bump(t: number, t0: number, t1: number): number;
export declare const TAU: number;
export declare const ease: Record<string, (u: number) => number>;
