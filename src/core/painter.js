// The painter draws into a frame's two buffers: `color` (opaque pixels, faded with ordered dither, never
// blended) and `light` (additive glow, composited on top). Effects draw in local coordinates around their
// origin; the painter places, mirrors and rotates them, so an effect never needs to know where it is.

import { clamp } from "./math.js";
import { hex } from "./color.js";
import { rasterText, textWidth, FONTS } from "./font.js";

// 4x4 ordered (Bayer) thresholds: a pixel at alpha a is drawn when a is above its cell's threshold.
const BAYER = new Float64Array([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16));
const ALPHA_F = new Float64Array(256);
for (let i = 0; i < 256; i++) ALPHA_F[i] = i / 255;
const OUT = { c: 0, a: 1, l: 0, k: 0 };
const POLY_XS = new Float64Array(64);
const sprites = new WeakMap();

export class Painter {
  constructor(frame) {
    this.frame = frame;
    this.reset();
  }

  /** Re-read the frame and clear placement, fade and light strength. */
  reset() {
    const f = this.frame;
    this.w = f.w; this.h = f.h; this.ox = f.ox | 0; this.oy = f.oy | 0; this.C = f.color; this.L = f.light;
    this._lr = f.lightRows ?? null;
    this.tx = 0; this.ty = 0; this.fx = 1; this.cs = 1; this.sn = 0;
    this._unrot = true; this._intT = true;
    this._txOx = -this.ox; this._txOxFlip = -1 - this.ox; this._tyOy = -this.oy;
    this.fade = 1; this.lightK = 1; this.layer = "front";
    return this;
  }

  /** Put the effect's origin at (x, y) in frame space, mirrored if flip, rotated by angle (radians). */
  place(x, y, flip = false, angle = 0) {
    this.tx = x; this.ty = y; this.fx = flip ? -1 : 1;
    if (angle === 0) { this.cs = 1; this.sn = 0; this._unrot = true; }
    else { this.cs = Math.cos(angle); this.sn = Math.sin(angle); this._unrot = false; }
    this._intT = this._unrot && x === (x | 0) && y === (y | 0);
    if (this._intT) {
      this._txOx = x - this.ox;
      this._txOxFlip = x - 1 - this.ox;
      this._tyOy = y - this.oy;
    }
    return this;
  }

  // ---- transforms: local (effect) space <-> screen (frame) space
  toX(x, y) { return this.tx + x * this.fx * this.cs - y * this.sn; }
  toY(x, y) { return this.ty + x * this.fx * this.sn + y * this.cs; }
  fromX(sx, sy) { const dx = sx - this.tx, dy = sy - this.ty; return (dx * this.cs + dy * this.sn) * this.fx; }
  fromY(sx, sy) { const dx = sx - this.tx, dy = sy - this.ty; return -dx * this.sn + dy * this.cs; }
  // the screen pixel of the local pixel cell holding (x, y): mirrors and rotations land on whole cells
  cellX(x, y) {
    if (this._intT) return this.fx === 1 ? this.tx + Math.floor(x) : this.tx - Math.floor(x) - 1;
    if (this.sn === 0 && this.cs === 1) return Math.floor(this.tx + (Math.floor(x) + 0.5) * this.fx);
    return Math.floor(this.toX(Math.floor(x) + 0.5, Math.floor(y) + 0.5));
  }
  cellY(x, y) {
    if (this._intT) return this.ty + Math.floor(y);
    if (this.sn === 0 && this.cs === 1) return Math.floor(this.ty + Math.floor(y) + 0.5);
    return Math.floor(this.toY(Math.floor(x) + 0.5, Math.floor(y) + 0.5));
  }

  // ---- raw writes, screen space, whole pixels. Color 0 means "nothing": it never erases what's there.
  put(sx, sy, c, a = 1) {
    if (!c) return;
    a *= this.fade;
    if (a < 1 && a <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
    const x = sx - this.ox, y = sy - this.oy;
    if (x < 0 || y < 0 || x >= this.w || y >= this.h) return;
    this.C[y * this.w + x] = c;
  }
  add(sx, sy, c, k = 1) {
    k *= this.fade * this.lightK;
    if (k <= 0.004) return;
    const x = sx - this.ox, y = sy - this.oy;
    if (x < 0 || y < 0 || x >= this.w || y >= this.h) return;
    const i = y * this.w + x, d = this.L[i];
    if (d === 0 && k <= 1) {
      this.L[i] = (255 << 24) | ((((c >>> 16) & 255) * k | 0) << 16) | ((((c >>> 8) & 255) * k | 0) << 8) | (((c & 255) * k) | 0);
    } else {
      let r = ((d & 255) + (c & 255) * k) | 0; r = (r | ((255 - r) >> 31)) & 255;
      let g = (((d >>> 8) & 255) + ((c >>> 8) & 255) * k) | 0; g = (g | ((255 - g) >> 31)) & 255;
      let b = (((d >>> 16) & 255) + ((c >>> 16) & 255) * k) | 0; b = (b | ((255 - b) >> 31)) & 255;
      this.L[i] = -16777216 | (b << 16) | (g << 8) | r;
    }
    if (this._lr) this._lr[y] = 1;
    this.frame.hasLight = true;
  }
  /**
   * Blend a color over what's there at alpha a (0..1), keeping the result's own alpha: soft smoke, vapour and
   * mist. Use dithered dot() for hard pixel fades and blend() for translucent volumes.
   */
  blendPx(sx, sy, c, a) {
    a *= this.fade;
    if (!c || a <= 0.004) return;
    const x = sx - this.ox, y = sy - this.oy;
    if (x < 0 || y < 0 || x >= this.w || y >= this.h) return;
    const i = y * this.w + x, d = this.C[i];
    if (d === 0) {
      this.C[i] = (((a * 255) & 255) << 24) | (c & 0xffffff);
      return;
    }
    const da = ALPHA_F[d >>> 24], oa = a + da * (1 - a), k = a / oa, ik = 1 - k;
    const cr = (((c >>> 16) & 255) * k + ((d >>> 16) & 255) * ik) & 255;
    const cg = (((c >>> 8) & 255) * k + ((d >>> 8) & 255) * ik) & 255;
    const cb = ((c & 255) * k + (d & 255) * ik) & 255;
    this.C[i] = (((oa * 255) & 255) << 24) | (cr << 16) | (cg << 8) | cb;
  }
  /** Translucent pixel at a local point. */
  blend(x, y, c, a) {
    if (!c) return;
    if (this._intT && this.blendPx === BASE_BLEND) {
      const aa = a * this.fade;
      if (!(aa > 0.004)) return;
      const rx = this.fx === 1 ? this._txOx + Math.floor(x) : this._txOxFlip - Math.floor(x);
      const ry = this._tyOy + Math.floor(y);
      const pw = this.w;
      if (rx < 0 || ry < 0 || rx >= pw || ry >= this.h) return;
      const C = this.C, i = ry * pw + rx, d = C[i];
      if (d === 0) {
        C[i] = (((aa * 255) & 255) << 24) | (c & 0xffffff);
        return;
      }
      const da = ALPHA_F[d >>> 24], oa = aa + da * (1 - aa), k = aa / oa, ik = 1 - k;
      C[i] = (((oa * 255) & 255) << 24)
        | (((((c >>> 16) & 255) * k + ((d >>> 16) & 255) * ik) & 255) << 16)
        | (((((c >>> 8) & 255) * k + ((d >>> 8) & 255) * ik) & 255) << 8)
        | (((c & 255) * k + (d & 255) * ik) & 255);
      return;
    }
    this.blendPx(this.cellX(x, y), this.cellY(x, y), c, a);
  }
  /** A translucent disc: puffs of smoke, vapour, dust. c and a may be functions of (d: 0 center..1 rim, angle). */
  disc(cx, cy, r, c, a) {
    const fc = typeof c === "function", fa = typeof a === "function";
    if (r < 0.5) return this.blend(cx, cy, fc ? c(0, 0) : c, fa ? a(0, 0) : a);
    const rr = r * r, fd = this.fade, C = this.C, pw = this.w, pox = this.ox, poy = this.oy;
    if (this.sn === 0 && this.cs === 1 && this.blendPx === BASE_BLEND) {
      const ptx = this.tx, pty = this.ty, pfx = this.fx, scx = ptx + cx * pfx;
      const ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
      const sx0 = Math.max(Math.floor(Math.min(ax, bx)), pox), sx1 = Math.min(Math.ceil(Math.max(ax, bx)), pox + pw - 1);
      const sy0 = Math.max(Math.floor(pty + cy - r), poy), sy1 = Math.min(Math.ceil(pty + cy + r), poy + this.h - 1);
      if (sx0 > sx1 || sy0 > sy1) return;
      if (!fc && !fa) {
        const aa = a * fd;
        if (!c || aa <= 0.004) return;
        const emptyPx = (((aa * 255) & 255) << 24) | (c & 0xffffff);
        const sr = (c >>> 16) & 255, sg = (c >>> 8) & 255, sb = c & 255, oma = 1 - aa;
        let lastDa = -1, lastOaMask = 0, lastIk = 0, lastSrK = 0, lastSgK = 0, lastSbK = 0;
        for (let sy = sy0; sy <= sy1; sy++) {
          const dy = sy + 0.5 - pty - cy, dy2 = dy * dy;
          if (dy2 > rr) continue;
          const hw = Math.sqrt(rr - dy2);
          let ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
          while (ex0 <= ex1) {
            const dx = (ex0 + 0.5 - ptx) * pfx - cx;
            if (dx * dx + dy2 <= rr) break;
            ex0++;
          }
          while (ex1 >= ex0) {
            const dx = (ex1 + 0.5 - ptx) * pfx - cx;
            if (dx * dx + dy2 <= rr) break;
            ex1--;
          }
          if (ex0 > ex1) continue;
          const row = (sy - poy) * pw - pox;
          for (let i = row + ex0, iEnd = row + ex1; i <= iEnd; i++) {
            const d = C[i];
            if (d === 0) { C[i] = emptyPx; continue; }
            const daByte = d >>> 24;
            if (daByte !== lastDa) {
              lastDa = daByte;
              const da = ALPHA_F[daByte], oa = aa + da * oma, k = aa / oa;
              lastIk = 1 - k;
              lastSrK = sr * k; lastSgK = sg * k; lastSbK = sb * k;
              lastOaMask = ((oa * 255) & 255) << 24;
            }
            const cr = (lastSrK + ((d >>> 16) & 255) * lastIk) & 255;
            const cg = (lastSgK + ((d >>> 8) & 255) * lastIk) & 255;
            const cb = (lastSbK + (d & 255) * lastIk) & 255;
            C[i] = lastOaMask | (cr << 16) | (cg << 8) | cb;
          }
        }
        return;
      }
      const needAng = (fc && c.length !== 1) || (fa && a.length !== 1);
      for (let sy = sy0; sy <= sy1; sy++) {
        const dy = sy + 0.5 - pty - cy, dy2 = dy * dy;
        if (dy2 > rr) continue;
        const hw = Math.sqrt(rr - dy2);
        const ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
        const row = (sy - poy) * pw - pox;
        for (let sx = ex0; sx <= ex1; sx++) {
          const dx = (sx + 0.5 - ptx) * pfx - cx, d2 = dx * dx + dy2;
          if (d2 > rr) continue;
          const d = Math.sqrt(d2) / r, ang = needAng ? Math.atan2(dy, dx) : 0;
          const cc = fc ? c(d, ang) : c, aa = (fa ? a(d, ang) : a) * fd;
          if (!cc || aa <= 0.004) continue;
          const i = row + sx, dd = C[i];
          if (dd === 0) { C[i] = (((aa * 255) & 255) << 24) | (cc & 0xffffff); continue; }
          const da = ALPHA_F[dd >>> 24], oa = aa + da * (1 - aa), k = aa / oa, ik = 1 - k;
          const cr = (((cc >>> 16) & 255) * k + ((dd >>> 16) & 255) * ik) & 255;
          const cg = (((cc >>> 8) & 255) * k + ((dd >>> 8) & 255) * ik) & 255;
          const cb = ((cc & 255) * k + (dd & 255) * ik) & 255;
          C[i] = (((oa * 255) & 255) << 24) | (cr << 16) | (cg << 8) | cb;
        }
      }
      return;
    }
    this.each(cx - r, cy - r, cx + r, cy + r, (x, y, sx, sy) => {
      const dx = x - cx, dy = y - cy, d2 = dx * dx + dy * dy;
      if (d2 > rr) return;
      const d = fc || fa ? Math.sqrt(d2) / r : 0, ang = fc || fa ? Math.atan2(dy, dx) : 0;
      this.blendPx(sx, sy, fc ? c(d, ang) : c, fa ? a(d, ang) : a);
    });
  }
  /** Read back the color under a local point (0 if empty). */
  get(x, y) {
    const sx = this.cellX(x, y) - this.ox, sy = this.cellY(x, y) - this.oy;
    return sx < 0 || sy < 0 || sx >= this.w || sy >= this.h ? 0 : this.C[sy * this.w + sx];
  }

  // ---- pixels
  /** One opaque pixel. */
  px(x, y, c) {
    if (this._intT && this.put === BASE_PUT) {
      if (!c) return;
      const rx = this.fx === 1 ? this._txOx + Math.floor(x) : this._txOxFlip - Math.floor(x);
      const ry = this._tyOy + Math.floor(y);
      const pw = this.w;
      if (rx < 0 || ry < 0 || rx >= pw || ry >= this.h) return;
      if (this.fade < 1) {
        const sx = rx + this.ox, sy = ry + this.oy;
        if (this.fade <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
      }
      this.C[ry * pw + rx] = c;
      return;
    }
    this.put(this.cellX(x, y), this.cellY(x, y), c, 1);
  }
  /** One pixel at alpha a (0..1), faded by ordered dither. */
  dot(x, y, c, a = 1) {
    if (!(a > 0)) return;
    if (this._intT && this.put === BASE_PUT) {
      if (!c) return;
      const rx = this.fx === 1 ? this._txOx + Math.floor(x) : this._txOxFlip - Math.floor(x);
      const ry = this._tyOy + Math.floor(y);
      const pw = this.w;
      if (rx < 0 || ry < 0 || rx >= pw || ry >= this.h) return;
      const al = a * this.fade;
      if (al < 1) {
        const sx = rx + this.ox, sy = ry + this.oy;
        if (al <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
      }
      this.C[ry * pw + rx] = c;
      return;
    }
    this.put(this.cellX(x, y), this.cellY(x, y), c, a);
  }
  /** Add light to one pixel. */
  light(x, y, c, k = 1) {
    if (this._intT && this.add === BASE_ADD) {
      const kk = k * this.fade * this.lightK;
      if (!(kk > 0.004)) return;
      const rx = this.fx === 1 ? this._txOx + Math.floor(x) : this._txOxFlip - Math.floor(x);
      const ry = this._tyOy + Math.floor(y);
      const pw = this.w;
      if (rx < 0 || ry < 0 || rx >= pw || ry >= this.h) return;
      const L = this.L, i = ry * pw + rx, d = L[i];
      if (d === 0 && kk <= 1) {
        L[i] = -16777216 | ((((c >>> 16) & 255) * kk | 0) << 16) | ((((c >>> 8) & 255) * kk | 0) << 8) | (((c & 255) * kk) | 0);
      } else {
        let r = ((d & 255) + (c & 255) * kk) | 0; r = (r | ((255 - r) >> 31)) & 255;
        let g = (((d >>> 8) & 255) + ((c >>> 8) & 255) * kk) | 0; g = (g | ((255 - g) >> 31)) & 255;
        let b = (((d >>> 16) & 255) + ((c >>> 16) & 255) * kk) | 0; b = (b | ((255 - b) >> 31)) & 255;
        L[i] = -16777216 | (b << 16) | (g << 8) | r;
      }
      if (this._lr) this._lr[ry] = 1;
      this.frame.hasLight = true;
      return;
    }
    this.add(this.cellX(x, y), this.cellY(x, y), c, k);
  }

  /**
   * Visit every screen pixel whose center falls in the local box [x0, x1] x [y0, y1], with that center in
   * local space: fn(lx, ly, sx, sy). The basis of every filled shape, so shapes mirror and rotate exactly.
   */
  each(x0, y0, x1, y1, fn) {
    if (this.sn === 0 && this.cs === 1) {
      const ptx = this.tx, pty = this.ty, pfx = this.fx;
      const ax = ptx + x0 * pfx, bx = ptx + x1 * pfx;
      const sx0 = Math.max(Math.floor(Math.min(ax, bx)), this.ox), sx1 = Math.min(Math.ceil(Math.max(ax, bx)), this.ox + this.w - 1);
      const sy0 = Math.max(Math.floor(pty + y0), this.oy), sy1 = Math.min(Math.ceil(pty + y1), this.oy + this.h - 1);
      if (pfx === 1) {
        const baseX = 0.5 - ptx;
        for (let sy = sy0; sy <= sy1; sy++) {
          const ly = sy + 0.5 - pty;
          for (let sx = sx0; sx <= sx1; sx++) fn(sx + baseX, ly, sx, sy);
        }
      } else {
        for (let sy = sy0; sy <= sy1; sy++) {
          const ly = sy + 0.5 - pty;
          for (let sx = sx0; sx <= sx1; sx++) fn(-(sx + 0.5 - ptx), ly, sx, sy);
        }
      }
      return;
    }
    let ax = Infinity, bx = -Infinity, ay = Infinity, by = -Infinity;
    for (let k = 0; k < 4; k++) {
      const x = k & 1 ? x1 : x0, y = k & 2 ? y1 : y0, sx = this.toX(x, y), sy = this.toY(x, y);
      if (sx < ax) ax = sx; if (sx > bx) bx = sx; if (sy < ay) ay = sy; if (sy > by) by = sy;
    }
    const sx0 = Math.max(Math.floor(ax), this.ox), sx1 = Math.min(Math.ceil(bx), this.ox + this.w - 1);
    const sy0 = Math.max(Math.floor(ay), this.oy), sy1 = Math.min(Math.ceil(by), this.oy + this.h - 1);
    const ptx = this.tx, pty = this.ty, pfx = this.fx, pcs = this.cs, psn = this.sn;
    for (let sy = sy0; sy <= sy1; sy++) {
      const sdy = sy + 0.5 - pty;
      for (let sx = sx0; sx <= sx1; sx++) {
        const sdx = sx + 0.5 - ptx;
        fn((sdx * pcs + sdy * psn) * pfx, -sdx * psn + sdy * pcs, sx, sy);
      }
    }
  }

  /**
   * A pixel shader over a local box. fn(x, y, out) returns a color, or sets out.c (color), out.a (alpha),
   * out.l (light color, defaults to out.c) and out.k (light amount). Return nothing to leave the pixel alone.
   */
  shade(x0, y0, x1, y1, fn) {
    const o = OUT;
    if (this.put === BASE_PUT && this.add === BASE_ADD) {
      const unrot = this.sn === 0 && this.cs === 1;
      const ptx = this.tx, pty = this.ty, pfx = this.fx, pcs = this.cs, psn = this.sn;
      const pox = this.ox, poy = this.oy, pw = this.w;
      let sx0, sx1, sy0, sy1;
      if (unrot) {
        const ax = ptx + x0 * pfx, bx = ptx + x1 * pfx;
        sx0 = Math.max(Math.floor(Math.min(ax, bx)), pox); sx1 = Math.min(Math.ceil(Math.max(ax, bx)), pox + pw - 1);
        sy0 = Math.max(Math.floor(pty + y0), poy); sy1 = Math.min(Math.ceil(pty + y1), poy + this.h - 1);
      } else {
        let ax = Infinity, bx = -Infinity, ay = Infinity, by = -Infinity;
        for (let k = 0; k < 4; k++) {
          const x = k & 1 ? x1 : x0, y = k & 2 ? y1 : y0, sx = this.toX(x, y), sy = this.toY(x, y);
          if (sx < ax) ax = sx; if (sx > bx) bx = sx; if (sy < ay) ay = sy; if (sy > by) by = sy;
        }
        sx0 = Math.max(Math.floor(ax), pox); sx1 = Math.min(Math.ceil(bx), pox + pw - 1);
        sy0 = Math.max(Math.floor(ay), poy); sy1 = Math.min(Math.ceil(by), poy + this.h - 1);
      }
      if (sx0 > sx1 || sy0 > sy1) return;
      const C = this.C, L = this.L, lrows = this._lr, fd = this.fade, lk = fd * this.lightK;
      if (unrot) {
        let anyLit = false;
        const baseX = 0.5 - ptx;
        if (pfx === 1) {
          for (let sy = sy0; sy <= sy1; sy++) {
            const ry = sy - poy, by = (sy & 3) << 2, sdy = sy + 0.5 - pty;
            let idx = ry * pw + sx0 - pox, rowLit = false;
            for (let sx = sx0; sx <= sx1; sx++, idx++) {
              o.c = 0; o.a = 1; o.l = 0; o.k = 0;
              const c = fn(sx + baseX, sdy, o) || o.c;
              if (c) {
                const al = o.a * fd;
                if (al >= 1 || al > BAYER[by | (sx & 3)]) C[idx] = c;
              }
              if (o.k > 0) {
                const kk = o.k * lk;
                if (kk > 0.004) {
                  const lc = o.l || c, d = L[idx];
                  if (d === 0 && kk <= 1) {
                    L[idx] = -16777216 | ((((lc >>> 16) & 255) * kk | 0) << 16) | ((((lc >>> 8) & 255) * kk | 0) << 8) | (((lc & 255) * kk) | 0);
                  } else {
                    let r = ((d & 255) + (lc & 255) * kk) | 0; r = (r | ((255 - r) >> 31)) & 255;
                    let g = (((d >>> 8) & 255) + ((lc >>> 8) & 255) * kk) | 0; g = (g | ((255 - g) >> 31)) & 255;
                    let b = (((d >>> 16) & 255) + ((lc >>> 16) & 255) * kk) | 0; b = (b | ((255 - b) >> 31)) & 255;
                    L[idx] = -16777216 | (b << 16) | (g << 8) | r;
                  }
                  rowLit = true;
                }
              }
            }
            if (rowLit) { if (lrows) lrows[ry] = 1; anyLit = true; }
          }
        } else {
          for (let sy = sy0; sy <= sy1; sy++) {
            const ry = sy - poy, by = (sy & 3) << 2, sdy = sy + 0.5 - pty;
            let idx = ry * pw + sx0 - pox, rowLit = false;
            for (let sx = sx0; sx <= sx1; sx++, idx++) {
              o.c = 0; o.a = 1; o.l = 0; o.k = 0;
              const c = fn(-(sx + baseX), sdy, o) || o.c;
              if (c) {
                const al = o.a * fd;
                if (al >= 1 || al > BAYER[by | (sx & 3)]) C[idx] = c;
              }
              if (o.k > 0) {
                const kk = o.k * lk;
                if (kk > 0.004) {
                  const lc = o.l || c, d = L[idx];
                  if (d === 0 && kk <= 1) {
                    L[idx] = -16777216 | ((((lc >>> 16) & 255) * kk | 0) << 16) | ((((lc >>> 8) & 255) * kk | 0) << 8) | (((lc & 255) * kk) | 0);
                  } else {
                    let r = ((d & 255) + (lc & 255) * kk) | 0; r = (r | ((255 - r) >> 31)) & 255;
                    let g = (((d >>> 8) & 255) + ((lc >>> 8) & 255) * kk) | 0; g = (g | ((255 - g) >> 31)) & 255;
                    let b = (((d >>> 16) & 255) + ((lc >>> 16) & 255) * kk) | 0; b = (b | ((255 - b) >> 31)) & 255;
                    L[idx] = -16777216 | (b << 16) | (g << 8) | r;
                  }
                  rowLit = true;
                }
              }
            }
            if (rowLit) { if (lrows) lrows[ry] = 1; anyLit = true; }
          }
        }
        if (anyLit) this.frame.hasLight = true;
      } else {
        let anyLit = false;
        for (let sy = sy0; sy <= sy1; sy++) {
          const ry = sy - poy, by = (sy & 3) << 2, sdy = sy + 0.5 - pty;
          let idx = ry * pw + sx0 - pox, rowLit = false;
          for (let sx = sx0; sx <= sx1; sx++, idx++) {
            o.c = 0; o.a = 1; o.l = 0; o.k = 0;
            const sdx = sx + 0.5 - ptx;
            const c = fn((sdx * pcs + sdy * psn) * pfx, -sdx * psn + sdy * pcs, o) || o.c;
            if (c) {
              const al = o.a * fd;
              if (al >= 1 || al > BAYER[by | (sx & 3)]) C[idx] = c;
            }
            if (o.k > 0) {
              const kk = o.k * lk;
              if (kk > 0.004) {
                const lc = o.l || c, d = L[idx];
                if (d === 0 && kk <= 1) {
                  L[idx] = -16777216 | ((((lc >>> 16) & 255) * kk | 0) << 16) | ((((lc >>> 8) & 255) * kk | 0) << 8) | (((lc & 255) * kk) | 0);
                } else {
                  let r = ((d & 255) + (lc & 255) * kk) | 0; if (r > 255) r = 255;
                  let g = (((d >>> 8) & 255) + ((lc >>> 8) & 255) * kk) | 0; if (g > 255) g = 255;
                  let b = (((d >>> 16) & 255) + ((lc >>> 16) & 255) * kk) | 0; if (b > 255) b = 255;
                  L[idx] = -16777216 | (b << 16) | (g << 8) | r;
                }
                rowLit = true;
              }
            }
          }
          if (rowLit) { if (lrows) lrows[ry] = 1; anyLit = true; }
        }
        if (anyLit) this.frame.hasLight = true;
      }
      return;
    }
    this.each(x0, y0, x1, y1, (lx, ly, sx, sy) => {
      o.c = 0; o.a = 1; o.l = 0; o.k = 0;
      const c = fn(lx, ly, o) || o.c;
      if (c) this.put(sx, sy, c, o.a);
      if (o.k > 0) this.add(sx, sy, o.l || c, o.k);
    });
  }

  // ---- shapes. Colors (c) and alphas (a) can be numbers or functions of the shape's own coordinates.
  /** 1 px line. c and a may be functions of u (0 at the start, 1 at the end). */
  line(x0, y0, x1, y1, c, a = 1) {
    let sx = this.cellX(x0, y0), sy = this.cellY(x0, y0);
    const ex = this.cellX(x1, y1), ey = this.cellY(x1, y1);
    const dx = Math.abs(ex - sx), dy = -Math.abs(ey - sy), stepx = sx < ex ? 1 : -1, stepy = sy < ey ? 1 : -1;
    const fc = typeof c === "function", fa = typeof a === "function";
    if (!fc && !fa && this.put === BASE_PUT) {
      if (!c) return;
      const al = a * this.fade, pox = this.ox, poy = this.oy, pw = this.w, ph = this.h, C = this.C;
      const inBounds = sx >= pox && sx < pox + pw && ex >= pox && ex < pox + pw && sy >= poy && sy < poy + ph && ey >= poy && ey < poy + ph;
      let err = dx + dy;
      if (al >= 1 && inBounds) {
        let idx = (sy - poy) * pw + (sx - pox);
        const stepIdxY = stepy * pw;
        for (;;) {
          C[idx] = c;
          if (sx === ex && sy === ey) break;
          const e2 = 2 * err;
          if (e2 >= dy) { err += dy; sx += stepx; idx += stepx; }
          if (e2 <= dx) { err += dx; sy += stepy; idx += stepIdxY; }
        }
      } else if (al >= 1) {
        const xMax = pox + pw, yMax = poy + ph, stepIdxY = stepy * pw;
        let idx = (sy - poy) * pw + (sx - pox);
        for (;;) {
          if (sx >= pox && sx < xMax && sy >= poy && sy < yMax) C[idx] = c;
          if (sx === ex && sy === ey) break;
          const e2 = 2 * err;
          if (e2 >= dy) { err += dy; sx += stepx; idx += stepx; }
          if (e2 <= dx) { err += dx; sy += stepy; idx += stepIdxY; }
        }
      } else {
        const xMax = pox + pw, yMax = poy + ph, stepIdxY = stepy * pw;
        let idx = (sy - poy) * pw + (sx - pox);
        for (;;) {
          if (al > BAYER[((sy & 3) << 2) | (sx & 3)] && sx >= pox && sx < xMax && sy >= poy && sy < yMax) C[idx] = c;
          if (sx === ex && sy === ey) break;
          const e2 = 2 * err;
          if (e2 >= dy) { err += dy; sx += stepx; idx += stepx; }
          if (e2 <= dx) { err += dx; sy += stepy; idx += stepIdxY; }
        }
      }
      return;
    }
    const n = Math.max(dx, -dy) || 1;
    let err = dx + dy, i = 0;
    for (;;) {
      const u = i++ / n;
      this.put(sx, sy, fc ? c(u) : c, fa ? a(u) : a);
      if (sx === ex && sy === ey) break;
      const e2 = 2 * err;
      if (e2 >= dy) { err += dy; sx += stepx; }
      if (e2 <= dx) { err += dx; sy += stepy; }
    }
  }
  /** Lines through a list of points [[x, y], ...]. */
  polyline(pts, c, a = 1) {
    for (let i = 1; i < pts.length; i++) this.line(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], c, a);
  }
  /** Thick segment with round ends. c and a may be functions of (u along, v across: 0 center, 1 edge). */
  beam(x0, y0, x1, y1, width, c, a = 1) {
    const r = width / 2, rr = r * r, dx = x1 - x0, dy = y1 - y0, L2 = dx * dx + dy * dy || 1e-9;
    const fc = typeof c === "function", fa = typeof a === "function";
    this.shade(Math.min(x0, x1) - r, Math.min(y0, y1) - r, Math.max(x0, x1) + r, Math.max(y0, y1) + r, (x, y, o) => {
      const u = clamp(((x - x0) * dx + (y - y0) * dy) / L2), px = x0 + dx * u - x, py = y0 + dy * u - y;
      const d2 = px * px + py * py;
      if (d2 > rr) return;
      const v = fc || fa ? Math.sqrt(d2) / r : 0;
      o.c = fc ? c(u, v) : c;
      o.a = fa ? a(u, v) : a;
    });
  }
  /** Filled disc. c and a may be functions of (d: 0 center to 1 rim, angle). */
  circle(cx, cy, r, c, a = 1) {
    const fc = typeof c === "function", fa = typeof a === "function";
    if (r < 0.6) return this.dot(cx, cy, fc ? c(0, 0) : c, fa ? a(0, 0) : a);
    const rr = r * r;
    if (this.sn === 0 && this.cs === 1 && this.put === BASE_PUT) {
      const ptx = this.tx, pty = this.ty, pfx = this.fx, scx = ptx + cx * pfx;
      const pox = this.ox, poy = this.oy, pw = this.w, C = this.C, fd = this.fade;
      const ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
      const sx0 = Math.max(Math.floor(Math.min(ax, bx)), pox), sx1 = Math.min(Math.ceil(Math.max(ax, bx)), pox + pw - 1);
      const sy0 = Math.max(Math.floor(pty + cy - r), poy), sy1 = Math.min(Math.ceil(pty + cy + r), poy + this.h - 1);
      if (sx0 > sx1 || sy0 > sy1) return;
      if (!fc && !fa) {
        if (!c) return;
        const al = a * fd;
        if (al >= 1) {
          for (let sy = sy0; sy <= sy1; sy++) {
            const dy = sy + 0.5 - pty - cy, dy2 = dy * dy;
            if (dy2 > rr) continue;
            const hw = Math.sqrt(rr - dy2);
            let ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
            while (ex0 <= ex1) {
              const dx = (ex0 + 0.5 - ptx) * pfx - cx;
              if (dx * dx + dy2 <= rr) break;
              ex0++;
            }
            while (ex1 >= ex0) {
              const dx = (ex1 + 0.5 - ptx) * pfx - cx;
              if (dx * dx + dy2 <= rr) break;
              ex1--;
            }
            if (ex0 <= ex1) {
              const row = (sy - poy) * pw - pox;
              C.fill(c, row + ex0, row + ex1 + 1);
            }
          }
        } else {
          for (let sy = sy0; sy <= sy1; sy++) {
            const dy = sy + 0.5 - pty - cy, dy2 = dy * dy;
            if (dy2 > rr) continue;
            const hw = Math.sqrt(rr - dy2);
            const ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
            const row = (sy - poy) * pw - pox, by = (sy & 3) << 2;
            for (let sx = ex0; sx <= ex1; sx++) {
              const dx = (sx + 0.5 - ptx) * pfx - cx;
              if (dx * dx + dy2 <= rr && al > BAYER[by | (sx & 3)]) C[row + sx] = c;
            }
          }
        }
        return;
      }
      const needAng = (fc && c.length !== 1) || (fa && a.length !== 1);
      for (let sy = sy0; sy <= sy1; sy++) {
        const dy = sy + 0.5 - pty - cy, dy2 = dy * dy;
        if (dy2 > rr) continue;
        const hw = Math.sqrt(rr - dy2);
        const ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
        const row = (sy - poy) * pw - pox, by = (sy & 3) << 2;
        for (let sx = ex0; sx <= ex1; sx++) {
          const dx = (sx + 0.5 - ptx) * pfx - cx, d2 = dx * dx + dy2;
          if (d2 > rr) continue;
          const d = Math.sqrt(d2) / r, ang = needAng ? Math.atan2(dy, dx) : 0;
          const cc = fc ? c(d, ang) : c;
          if (!cc) continue;
          const al = (fa ? a(d, ang) : a) * fd;
          if (al >= 1 || al > BAYER[by | (sx & 3)]) C[row + sx] = cc;
        }
      }
      return;
    }
    this.shade(cx - r, cy - r, cx + r, cy + r, (x, y, o) => {
      const dx = x - cx, dy = y - cy, d2 = dx * dx + dy * dy;
      if (d2 > rr) return;
      const d = fc || fa ? Math.sqrt(d2) / r : 0, ang = fc || fa ? Math.atan2(dy, dx) : 0;
      o.c = fc ? c(d, ang) : c;
      o.a = fa ? a(d, ang) : a;
    });
  }
  /** Ellipse. c and a may be functions of (d: 0 center to 1 rim, angle). */
  ellipse(cx, cy, rx, ry, c, a = 1) {
    if (rx <= 0 || ry <= 0) return;
    const fc = typeof c === "function", fa = typeof a === "function";
    if (this.sn === 0 && this.cs === 1 && this.put === BASE_PUT) {
      const ptx = this.tx, pty = this.ty, pfx = this.fx, scx = ptx + cx * pfx;
      const pox = this.ox, poy = this.oy, pw = this.w, C = this.C, fd = this.fade;
      const ax = ptx + (cx - rx) * pfx, bx = ptx + (cx + rx) * pfx;
      const sx0 = Math.max(Math.floor(Math.min(ax, bx)), pox), sx1 = Math.min(Math.ceil(Math.max(ax, bx)), pox + pw - 1);
      const sy0 = Math.max(Math.floor(pty + cy - ry), poy), sy1 = Math.min(Math.ceil(pty + cy + ry), poy + this.h - 1);
      if (sx0 > sx1 || sy0 > sy1) return;
      if (!fc && !fa) {
        if (!c) return;
        const al = a * fd;
        if (al >= 1) {
          for (let sy = sy0; sy <= sy1; sy++) {
            const dy = (sy + 0.5 - pty - cy) / ry, dy2 = dy * dy;
            if (dy2 > 1) continue;
            const hw = rx * Math.sqrt(1 - dy2);
            let ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
            while (ex0 <= ex1) {
              const dx = ((ex0 + 0.5 - ptx) * pfx - cx) / rx;
              if (dx * dx + dy2 <= 1) break;
              ex0++;
            }
            while (ex1 >= ex0) {
              const dx = ((ex1 + 0.5 - ptx) * pfx - cx) / rx;
              if (dx * dx + dy2 <= 1) break;
              ex1--;
            }
            if (ex0 <= ex1) {
              const row = (sy - poy) * pw - pox;
              C.fill(c, row + ex0, row + ex1 + 1);
            }
          }
        } else {
          for (let sy = sy0; sy <= sy1; sy++) {
            const dy = (sy + 0.5 - pty - cy) / ry, dy2 = dy * dy;
            if (dy2 > 1) continue;
            const hw = rx * Math.sqrt(1 - dy2);
            const ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
            const row = (sy - poy) * pw - pox, by = (sy & 3) << 2;
            for (let sx = ex0; sx <= ex1; sx++) {
              const dx = ((sx + 0.5 - ptx) * pfx - cx) / rx;
              if (dx * dx + dy2 <= 1 && !(al < 1 && al <= BAYER[by | (sx & 3)])) C[row + sx] = c;
            }
          }
        }
        return;
      }
      const needAng = (fc && c.length !== 1) || (fa && a.length !== 1);
      for (let sy = sy0; sy <= sy1; sy++) {
        const dy = (sy + 0.5 - pty - cy) / ry, dy2 = dy * dy;
        if (dy2 > 1) continue;
        const hw = rx * Math.sqrt(1 - dy2);
        const ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
        const row = (sy - poy) * pw - pox, by = (sy & 3) << 2;
        for (let sx = ex0; sx <= ex1; sx++) {
          const dx = ((sx + 0.5 - ptx) * pfx - cx) / rx, d2 = dx * dx + dy2;
          if (d2 > 1) continue;
          const d = Math.sqrt(d2), ang = needAng ? Math.atan2(dy, dx) : 0;
          const cc = fc ? c(d, ang) : c;
          if (!cc) continue;
          const al = (fa ? a(d, ang) : a) * fd;
          if (!(al < 1 && al <= BAYER[by | (sx & 3)])) C[row + sx] = cc;
        }
      }
      return;
    }
    this.shade(cx - rx, cy - ry, cx + rx, cy + ry, (x, y, o) => {
      const dx = (x - cx) / rx, dy = (y - cy) / ry, d2 = dx * dx + dy * dy;
      if (d2 > 1) return;
      const d = fc || fa ? Math.sqrt(d2) : 0, ang = fc || fa ? Math.atan2(dy, dx) : 0;
      o.c = fc ? c(d, ang) : c;
      o.a = fa ? a(d, ang) : a;
    });
  }
  /** Ring from radius r - w to r. c and a may be functions of (v: 0 inner to 1 outer, angle). */
  ring(cx, cy, r, w, c, a = 1) {
    const r0 = Math.max(0, r - w), rr = r * r, r02 = r0 * r0;
    const fc = typeof c === "function", fa = typeof a === "function";
    if (this.sn === 0 && this.cs === 1 && this.put === BASE_PUT) {
      const ptx = this.tx, pty = this.ty, pfx = this.fx, scx = ptx + cx * pfx;
      const pox = this.ox, poy = this.oy, pw = this.w, C = this.C, fd = this.fade;
      const ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
      const sx0 = Math.max(Math.floor(Math.min(ax, bx)), pox), sx1 = Math.min(Math.ceil(Math.max(ax, bx)), pox + pw - 1);
      const sy0 = Math.max(Math.floor(pty + cy - r), poy), sy1 = Math.min(Math.ceil(pty + cy + r), poy + this.h - 1);
      if (sx0 > sx1 || sy0 > sy1) return;
      const spanR = r - r0 || 1;
      const needAng = (fc && c.length !== 1) || (fa && a.length !== 1);
      for (let sy = sy0; sy <= sy1; sy++) {
        const dy = sy + 0.5 - pty - cy, dy2 = dy * dy;
        if (dy2 > rr) continue;
        const hw = Math.sqrt(rr - dy2);
        const ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
        const row = (sy - poy) * pw - pox, by = (sy & 3) << 2;
        let skip0 = ex1 + 1, skip1 = ex0 - 1;
        if (dy2 < r02) {
          const hiw = Math.sqrt(r02 - dy2);
          skip0 = Math.ceil(scx - hiw + 1);
          skip1 = Math.floor(scx + hiw - 1);
        }
        if (!fc && !fa) {
          if (!c) return;
          const al = a * fd;
          for (let sx = ex0; sx <= ex1; sx++) {
            if (sx === skip0 && skip0 <= skip1) { sx = skip1; continue; }
            const dx = (sx + 0.5 - ptx) * pfx - cx, d2 = dx * dx + dy2;
            if (d2 > rr || d2 < r02) continue;
            if (!(al < 1 && al <= BAYER[by | (sx & 3)])) C[row + sx] = c;
          }
        } else {
          for (let sx = ex0; sx <= ex1; sx++) {
            if (sx === skip0 && skip0 <= skip1) { sx = skip1; continue; }
            const dx = (sx + 0.5 - ptx) * pfx - cx, d2 = dx * dx + dy2;
            if (d2 > rr || d2 < r02) continue;
            const v = w > 0 ? (Math.sqrt(d2) - r0) / spanR : 1;
            const ang = needAng ? Math.atan2(dy, dx) : 0;
            const cc = fc ? c(v, ang) : c;
            if (!cc) continue;
            const al = (fa ? a(v, ang) : a) * fd;
            if (!(al < 1 && al <= BAYER[by | (sx & 3)])) C[row + sx] = cc;
          }
        }
      }
      return;
    }
    this.shade(cx - r, cy - r, cx + r, cy + r, (x, y, o) => {
      const dx = x - cx, dy = y - cy, d2 = dx * dx + dy * dy;
      if (d2 > rr || d2 < r02) return;
      const v = fc || fa ? (w > 0 ? (Math.sqrt(d2) - r0) / (r - r0 || 1) : 1) : 0;
      const ang = fc || fa ? Math.atan2(dy, dx) : 0;
      o.c = fc ? c(v, ang) : c;
      o.a = fa ? a(v, ang) : a;
    });
  }
  /**
   * Band of a ring from angle a0 to a1 (radians, a1 > a0), radius r - w to r: the slash and smear shape.
   * c and a may be functions of (u: 0 at a0 to 1 at a1, v: 0 inner to 1 outer). w can be a function of u
   * for a crescent that tapers at both ends.
   */
  arc(cx, cy, r, w, a0, a1, c, a = 1) {
    const span = a1 - a0, wf = typeof w === "function", fc = typeof c === "function", fa = typeof a === "function";
    const rr = r * r, tau = Math.PI * 2;
    if (this.sn === 0 && this.cs === 1 && this.put === BASE_PUT) {
      const ptx = this.tx, pty = this.ty, pfx = this.fx, scx = ptx + cx * pfx;
      const pox = this.ox, poy = this.oy, pw = this.w, C = this.C, fd = this.fade;
      const ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
      const sx0 = Math.max(Math.floor(Math.min(ax, bx)), pox), sx1 = Math.min(Math.ceil(Math.max(ax, bx)), pox + pw - 1);
      const sy0 = Math.max(Math.floor(pty + cy - r), poy), sy1 = Math.min(Math.ceil(pty + cy + r), poy + this.h - 1);
      if (sx0 > sx1 || sy0 > sy1) return;
      const invSpan = 1 / span, invTau = 1 / tau;
      for (let sy = sy0; sy <= sy1; sy++) {
        const dy = sy + 0.5 - pty - cy, dy2 = dy * dy;
        if (dy2 > rr) continue;
        const hw = Math.sqrt(rr - dy2);
        const ex0 = Math.max(sx0, Math.floor(scx - hw - 1)), ex1 = Math.min(sx1, Math.ceil(scx + hw + 1));
        const row = (sy - poy) * pw - pox, by = (sy & 3) << 2;
        for (let sx = ex0; sx <= ex1; sx++) {
          const dx = (sx + 0.5 - ptx) * pfx - cx, d2 = dx * dx + dy2;
          if (d2 > rr) continue;
          const d = Math.sqrt(d2);
          if (d > r) continue;
          let ang = Math.atan2(dy, dx) - a0;
          ang -= Math.floor(ang * invTau) * tau;
          if (ang > span) continue;
          const u = ang * invSpan, ww = wf ? w(u) : w;
          if (ww <= 0 || d < r - ww) continue;
          const v = (d - (r - ww)) / ww;
          const cc = fc ? c(u, v) : c;
          if (!cc) continue;
          const al = (fa ? a(u, v) : a) * fd;
          if (!(al < 1 && al <= BAYER[by | (sx & 3)])) C[row + sx] = cc;
        }
      }
      return;
    }
    this.shade(cx - r, cy - r, cx + r, cy + r, (x, y, o) => {
      const dx = x - cx, dy = y - cy, d2 = dx * dx + dy * dy;
      if (d2 > rr) return;
      const d = Math.sqrt(d2);
      if (d > r) return;
      let ang = Math.atan2(dy, dx) - a0;
      ang -= Math.floor(ang / tau) * tau;
      if (ang > span) return;
      const u = ang / span, ww = wf ? w(u) : w;
      if (ww <= 0 || d < r - ww) return;
      const v = (d - (r - ww)) / ww;
      o.c = fc ? c(u, v) : c;
      o.a = fa ? a(u, v) : a;
    });
  }
  /** Filled rectangle. */
  rect(x, y, w, h, c, a = 1) {
    if (this.sn === 0) {
      const X0 = Math.round(x), Y0 = Math.round(y), X1 = Math.round(x + w), Y1 = Math.round(y + h);
      if (this.cs === 1 && this.put === BASE_PUT) {
        if (!c || X0 >= X1 || Y0 >= Y1) return;
        const ptx = this.tx, pty = this.ty, pfx = this.fx;
        const pox = this.ox, poy = this.oy, pw = this.w, ph = this.h, C = this.C, al = a * this.fade;
        if (al >= 1 && ptx === (ptx | 0) && pty === (pty | 0)) {
          const sxA = Math.floor(ptx + (X0 + 0.5) * pfx), sxB = Math.floor(ptx + (X1 - 0.5) * pfx);
          const rx0 = Math.max(0, Math.min(sxA, sxB) - pox), rx1 = Math.min(pw - 1, Math.max(sxA, sxB) - pox);
          if (rx0 > rx1) return;
          const ry0 = Math.max(0, Math.floor(pty + Y0 + 0.5) - poy), ry1 = Math.min(ph - 1, Math.floor(pty + Y1 - 0.5) - poy);
          for (let ry = ry0; ry <= ry1; ry++) C.fill(c, ry * pw + rx0, ry * pw + rx1 + 1);
          return;
        }
        for (let yy = Y0; yy < Y1; yy++) {
          const sy = Math.floor(pty + yy + 0.5), ry = sy - poy;
          if (ry < 0 || ry >= ph) continue;
          const row = ry * pw - pox, by = (sy & 3) << 2;
          for (let xx = X0; xx < X1; xx++) {
            const sx = Math.floor(ptx + (xx + 0.5) * pfx);
            if (sx < pox || sx >= pox + pw) continue;
            if (!(al < 1 && al <= BAYER[by | (sx & 3)])) C[row + sx] = c;
          }
        }
        return;
      }
      for (let yy = Y0; yy < Y1; yy++) for (let xx = X0; xx < X1; xx++) this.put(this.cellX(xx, yy), this.cellY(xx, yy), c, a);
      return;
    }
    this.shade(x, y, x + w, y + h, (lx, ly, o) => {
      if (lx < x || ly < y || lx >= x + w || ly >= y + h) return;
      o.c = c; o.a = a;
    });
  }
  /** Filled polygon from points [[x, y], ...] (even-odd rule). */
  poly(pts, c, a = 1) {
    const n = pts.length;
    if (!n) return;
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (let i = 0; i < n; i++) {
      const x = pts[i][0], y = pts[i][1];
      if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
    }
    const fc = typeof c === "function", fa = typeof a === "function";
    if (this.sn === 0 && this.cs === 1 && this.put === BASE_PUT) {
      if (!fc && !c) return;
      const ptx = this.tx, pty = this.ty, pfx = this.fx;
      const pox = this.ox, poy = this.oy, pw = this.w, C = this.C, fd = this.fade;
      const ax = ptx + x0 * pfx, bx = ptx + x1 * pfx;
      const sx0 = Math.max(Math.floor(Math.min(ax, bx)), pox), sx1 = Math.min(Math.ceil(Math.max(ax, bx)), pox + pw - 1);
      const sy0 = Math.max(Math.floor(pty + y0), poy), sy1 = Math.min(Math.ceil(pty + y1), poy + this.h - 1);
      if (sx0 > sx1 || sy0 > sy1) return;
      const xs = n <= POLY_XS.length ? POLY_XS : new Float64Array(n);
      const constOpaque = !fc && !fa && a * fd >= 1;
      for (let sy = sy0; sy <= sy1; sy++) {
        const ly = sy + 0.5 - pty;
        let nx = 0;
        for (let i = 0, j = n - 1; i < n; j = i++) {
          const pi = pts[i], pj = pts[j], yi = pi[1], yj = pj[1];
          if ((yi > ly) !== (yj > ly)) xs[nx++] = ((pj[0] - pi[0]) * (ly - yi)) / (yj - yi) + pi[0];
        }
        if (nx < 2) continue;
        // insertion sort (nx is typically 2..6)
        for (let i = 1; i < nx; i++) {
          const v = xs[i];
          let j = i - 1;
          while (j >= 0 && xs[j] > v) { xs[j + 1] = xs[j]; j--; }
          xs[j + 1] = v;
        }
        const row = (sy - poy) * pw - pox, by = (sy & 3) << 2;
        for (let m = 0; m + 1 < nx; m += 2) {
          const l0 = xs[m], l1 = xs[m + 1];
          if (l0 >= l1) continue;
          let bx0, bx1;
          if (pfx === 1) {
            bx0 = Math.max(sx0, Math.ceil(ptx + l0 - 0.5));
            bx1 = Math.min(sx1, Math.ceil(ptx + l1 - 0.5) - 1);
            // exact verification at span ends for IEEE-754 boundary parity
            while (bx0 > sx0 && (bx0 - 0.5 - ptx) >= l0 && (bx0 - 0.5 - ptx) < l1) bx0--;
            while (bx0 <= bx1 && (bx0 + 0.5 - ptx) < l0) bx0++;
            while (bx1 < sx1 && (bx1 + 1.5 - ptx) < l1 && (bx1 + 1.5 - ptx) >= l0) bx1++;
            while (bx1 >= bx0 && (bx1 + 0.5 - ptx) >= l1) bx1--;
          } else {
            bx0 = Math.max(sx0, Math.floor(ptx - l1 - 0.5));
            bx1 = Math.min(sx1, Math.ceil(ptx - l0 - 0.5));
            while (bx0 <= bx1 && (bx0 + 0.5 - ptx) * -1 >= l1) bx0++;
            while (bx1 >= bx0 && (bx1 + 0.5 - ptx) * -1 < l0) bx1--;
          }
          if (bx0 > bx1) continue;
          if (constOpaque) {
            C.fill(c, row + bx0, row + bx1 + 1);
          } else {
            for (let sx = bx0; sx <= bx1; sx++) {
              const lx = (sx + 0.5 - ptx) * pfx;
              const cc = fc ? c(lx, ly) : c;
              if (!cc) continue;
              const al = (fa ? a(lx, ly) : a) * fd;
              if (!(al < 1 && al <= BAYER[by | (sx & 3)])) C[row + sx] = cc;
            }
          }
        }
      }
      return;
    }
    this.shade(x0, y0, x1, y1, (x, y, o) => {
      let inside = false;
      for (let i = 0, j = n - 1; i < n; j = i++) {
        const [xi, yi] = pts[i], [xj, yj] = pts[j];
        if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
      }
      if (!inside) return;
      o.c = fc ? c(x, y) : c;
      o.a = fa ? a(x, y) : a;
    });
  }
  tri(x0, y0, x1, y1, x2, y2, c, a = 1) { this.poly([[x0, y0], [x1, y1], [x2, y2]], c, a); }

  // ---- light
  /** Radial glow into the light buffer: k at the center, falling to 0 at radius r. */
  glow(x, y, r, c, k = 0.5) {
    if (r < 1 || k <= 0.004) return;
    const fk = this.fade * this.lightK, kfk = k * fk;
    if (kfk <= 0.004) return;
    const cx = this.toX(x, y), cy = this.toY(x, y);
    const dLim = Math.min(1, 1 - Math.sqrt(0.004 / kfk) + 1e-5), rLim = r * dLim;
    const pox = this.ox, poy = this.oy, pw = this.w;
    const x0 = Math.max(Math.floor(cx - rLim), pox), x1 = Math.min(Math.ceil(cx + rLim), pox + pw - 1);
    const y0 = Math.max(Math.floor(cy - rLim), poy), y1 = Math.min(Math.ceil(cy + rLim), poy + this.h - 1);
    if (x0 > x1 || y0 > y1) return;
    if (this.add === BASE_ADD) {
      const L = this.L, lrows = this._lr, cr = c & 255, cg = (c >>> 8) & 255, cb = (c >>> 16) & 255;
      const rLim2 = rLim * rLim, dLim2 = dLim * dLim, unitK = kfk <= 1, invR = 1 / r, baseDx = 0.5 - cx;
      let anyLit = false;
      for (let sy = y0; sy <= y1; sy++) {
        const dys = sy + 0.5 - cy, dys2 = dys * dys;
        if (dys2 >= rLim2) continue;
        const dy = dys * invR, dy2 = dy * dy;
        const hw = Math.sqrt(rLim2 - dys2);
        const ex0 = Math.max(x0, Math.floor(cx - hw - 0.5)), ex1 = Math.min(x1, Math.ceil(cx + hw - 0.5));
        const ry = sy - poy;
        let idx = ry * pw + ex0 - pox, rowLit = false;
        if (unitK) {
          if (lrows !== null && lrows[ry] === 0) {
            for (let sx = ex0; sx <= ex1; sx++, idx++) {
              const dx = (sx + baseDx) * invR, d = dx * dx + dy2;
              if (d >= dLim2) continue;
              const f = 1 - Math.sqrt(d), kk = f * f * kfk;
              if (kk <= 0.004) continue;
              L[idx] = -16777216 | (((cb * kk) | 0) << 16) | (((cg * kk) | 0) << 8) | ((cr * kk) | 0);
              rowLit = true;
            }
          } else {
            for (let sx = ex0; sx <= ex1; sx++, idx++) {
              const dx = (sx + baseDx) * invR, d = dx * dx + dy2;
              if (d >= dLim2) continue;
              const f = 1 - Math.sqrt(d), kk = f * f * kfk;
              if (kk <= 0.004) continue;
              const dd = L[idx];
              if (dd === 0) {
                L[idx] = -16777216 | (((cb * kk) | 0) << 16) | (((cg * kk) | 0) << 8) | ((cr * kk) | 0);
              } else {
                let rr = ((dd & 255) + cr * kk) | 0; rr = (rr | ((255 - rr) >> 31)) & 255;
                let gg = (((dd >>> 8) & 255) + cg * kk) | 0; gg = (gg | ((255 - gg) >> 31)) & 255;
                let bb = (((dd >>> 16) & 255) + cb * kk) | 0; bb = (bb | ((255 - bb) >> 31)) & 255;
                L[idx] = -16777216 | (bb << 16) | (gg << 8) | rr;
              }
              rowLit = true;
            }
          }
        } else {
          for (let sx = ex0; sx <= ex1; sx++, idx++) {
            const dx = (sx + baseDx) * invR, d = dx * dx + dy2;
            if (d >= dLim2) continue;
            const f = 1 - Math.sqrt(d), kk = f * f * kfk;
            if (kk <= 0.004) continue;
            const dd = L[idx];
            let rr = ((dd & 255) + cr * kk) | 0; if (rr > 255) rr = 255;
            let gg = (((dd >>> 8) & 255) + cg * kk) | 0; if (gg > 255) gg = 255;
            let bb = (((dd >>> 16) & 255) + cb * kk) | 0; if (bb > 255) bb = 255;
            L[idx] = -16777216 | (bb << 16) | (gg << 8) | rr;
            rowLit = true;
          }
        }
        if (rowLit) { if (lrows) lrows[ry] = 1; anyLit = true; }
      }
      if (anyLit) this.frame.hasLight = true;
      return;
    }
    for (let sy = y0; sy <= y1; sy++) {
      const dy = (sy + 0.5 - cy) / r, dy2 = dy * dy;
      if (dy2 >= 1) continue;
      for (let sx = x0; sx <= x1; sx++) {
        const dx = (sx + 0.5 - cx) / r, d = dx * dx + dy2;
        if (d >= 1) continue;
        const f = 1 - Math.sqrt(d);
        this.add(sx, sy, c, f * f * k);
      }
    }
  }
  /** Glow around a segment (a soft beam of light). */
  glowLine(x0, y0, x1, y1, r, c, k = 0.5) {
    if (r < 1 || k <= 0.004) return;
    const fk = this.fade * this.lightK, kfk = k * fk;
    if (kfk <= 0.004) return;
    const ax = this.toX(x0, y0), ay = this.toY(x0, y0), bx = this.toX(x1, y1), by = this.toY(x1, y1);
    const dx = bx - ax, dy = by - ay, L2 = dx * dx + dy * dy || 1e-9;
    const rLim = r * Math.min(1, 1 - Math.sqrt(0.004 / kfk) + 1e-5);
    const pox = this.ox, poy = this.oy, pw = this.w;
    const X0 = Math.max(Math.floor(Math.min(ax, bx) - rLim), pox), X1 = Math.min(Math.ceil(Math.max(ax, bx) + rLim), pox + pw - 1);
    const Y0 = Math.max(Math.floor(Math.min(ay, by) - rLim), poy), Y1 = Math.min(Math.ceil(Math.max(ay, by) + rLim), poy + this.h - 1);
    if (X0 > X1 || Y0 > Y1) return;
    const rr = rLim * rLim, hasDy = Math.abs(dy) > 1e-6, invDy = hasDy ? 1 / dy : 0;
    if (this.add === BASE_ADD) {
      const L = this.L, lrows = this._lr, cr = c & 255, cg = (c >>> 8) & 255, cb = (c >>> 16) & 255, unitK = kfk <= 1;
      let anyLit = false;
      for (let sy = Y0; sy <= Y1; sy++) {
        const py = sy + 0.5;
        let ex0 = X0, ex1 = X1;
        if (hasDy) {
          let u0 = (py - rLim - ay) * invDy, u1 = (py + rLim - ay) * invDy;
          if (u0 < 0) u0 = 0; else if (u0 > 1) u0 = 1;
          if (u1 < 0) u1 = 0; else if (u1 > 1) u1 = 1;
          const xa = ax + dx * u0, xb = ax + dx * u1;
          ex0 = Math.max(X0, Math.floor(Math.min(xa, xb) - rLim - 1));
          ex1 = Math.min(X1, Math.ceil(Math.max(xa, xb) + rLim + 1));
          if (ex0 > ex1) continue;
        }
        const ry = sy - poy, row = ry * pw - pox, pyAyDy = (py - ay) * dy;
        let rowLit = false;
        for (let sx = ex0; sx <= ex1; sx++) {
          const px = sx + 0.5;
          let u = ((px - ax) * dx + pyAyDy) / L2;
          if (u < 0) u = 0; else if (u > 1) u = 1;
          const ex = ax + dx * u - px, ey = ay + dy * u - py, d2 = ex * ex + ey * ey;
          if (d2 >= rr) continue;
          const f = 1 - Math.sqrt(d2) / r, kk = f * f * k * fk;
          if (kk <= 0.004) continue;
          const i = row + sx, dd = L[i];
          if (dd === 0 && unitK) {
            L[i] = (255 << 24) | (((cb * kk) | 0) << 16) | (((cg * kk) | 0) << 8) | ((cr * kk) | 0);
          } else {
            let rr0 = ((dd & 255) + cr * kk) | 0; rr0 = (rr0 | ((255 - rr0) >> 31)) & 255;
            let gg0 = (((dd >>> 8) & 255) + cg * kk) | 0; gg0 = (gg0 | ((255 - gg0) >> 31)) & 255;
            let bb0 = (((dd >>> 16) & 255) + cb * kk) | 0; bb0 = (bb0 | ((255 - bb0) >> 31)) & 255;
            L[i] = -16777216 | (bb0 << 16) | (gg0 << 8) | rr0;
          }
          rowLit = true;
        }
        if (rowLit) { if (lrows) lrows[ry] = 1; anyLit = true; }
      }
      if (anyLit) this.frame.hasLight = true;
      return;
    }
    for (let sy = Y0; sy <= Y1; sy++)
      for (let sx = X0; sx <= X1; sx++) {
        const px = sx + 0.5, py = sy + 0.5, u = clamp(((px - ax) * dx + (py - ay) * dy) / L2);
        const ex = ax + dx * u - px, ey = ay + dy * u - py, d2 = ex * ex + ey * ey;
        if (d2 >= rr) continue;
        const f = 1 - Math.sqrt(d2) / r;
        this.add(sx, sy, c, f * f * k);
      }
  }
  /** Glow hugging a circle of radius R (a shockwave's light), falling off over width r. */
  glowRing(x, y, R, r, c, k = 0.5) {
    if (r < 1 || k <= 0.004) return;
    const fk = this.fade * this.lightK, kfk = k * fk;
    if (kfk <= 0.004) return;
    const cx = this.toX(x, y), cy = this.toY(x, y), rLim = r * Math.min(1, 1 - Math.sqrt(0.004 / kfk) + 1e-5);
    const E = R + rLim, E2 = E * E, rIn = Math.max(0, R - rLim), rIn2 = rIn * rIn;
    const pox = this.ox, poy = this.oy, pw = this.w;
    const X0 = Math.max(Math.floor(cx - E), pox), X1 = Math.min(Math.ceil(cx + E), pox + pw - 1);
    const Y0 = Math.max(Math.floor(cy - E), poy), Y1 = Math.min(Math.ceil(cy + E), poy + this.h - 1);
    if (X0 > X1 || Y0 > Y1) return;
    if (this.add === BASE_ADD) {
      const L = this.L, lrows = this._lr, cr = c & 255, cg = (c >>> 8) & 255, cb = (c >>> 16) & 255, unitK = kfk <= 1;
      let anyLit = false;
      for (let sy = Y0; sy <= Y1; sy++) {
        const dy = sy + 0.5 - cy, dy2 = dy * dy;
        if (dy2 >= E2) continue;
        const hw = Math.sqrt(E2 - dy2);
        const ex0 = Math.max(X0, Math.floor(cx - hw - 1)), ex1 = Math.min(X1, Math.ceil(cx + hw + 1));
        const ry = sy - poy, row = ry * pw - pox;
        let skip0 = ex1 + 1, skip1 = ex0 - 1;
        if (rIn > 0 && dy2 < rIn2) {
          const hiw = Math.sqrt(rIn2 - dy2);
          skip0 = Math.ceil(cx - hiw + 1);
          skip1 = Math.floor(cx + hiw - 1);
        }
        let rowLit = false;
        for (let sx = ex0; sx <= ex1; sx++) {
          if (sx === skip0 && skip0 <= skip1) { sx = skip1; continue; }
          const dx = sx + 0.5 - cx, d2 = dx * dx + dy2;
          if (d2 >= E2 || (rIn > 0 && d2 <= rIn2)) continue;
          const d = Math.abs(Math.sqrt(d2) - R) / r;
          if (d >= 1) continue;
          const f = 1 - d, kk = f * f * k * fk;
          if (kk <= 0.004) continue;
          const i = row + sx, dd = L[i];
          if (dd === 0 && unitK) {
            L[i] = (255 << 24) | (((cb * kk) | 0) << 16) | (((cg * kk) | 0) << 8) | ((cr * kk) | 0);
          } else {
            let rr0 = ((dd & 255) + cr * kk) | 0; rr0 = (rr0 | ((255 - rr0) >> 31)) & 255;
            let gg0 = (((dd >>> 8) & 255) + cg * kk) | 0; gg0 = (gg0 | ((255 - gg0) >> 31)) & 255;
            let bb0 = (((dd >>> 16) & 255) + cb * kk) | 0; bb0 = (bb0 | ((255 - bb0) >> 31)) & 255;
            L[i] = -16777216 | (bb0 << 16) | (gg0 << 8) | rr0;
          }
          rowLit = true;
        }
        if (rowLit) { if (lrows) lrows[ry] = 1; anyLit = true; }
      }
      if (anyLit) this.frame.hasLight = true;
      return;
    }
    for (let sy = Y0; sy <= Y1; sy++) {
      const dy = sy + 0.5 - cy, dy2 = dy * dy;
      if (dy2 >= E2) continue;
      const hw = Math.sqrt(E2 - dy2);
      const ex0 = Math.max(X0, Math.floor(cx - hw - 1)), ex1 = Math.min(X1, Math.ceil(cx + hw + 1));
      for (let sx = ex0; sx <= ex1; sx++) {
        const dx = sx + 0.5 - cx, d2 = dx * dx + dy2;
        if (d2 >= E2 || (rIn > 0 && d2 <= rIn2)) continue;
        const d = Math.abs(Math.sqrt(d2) - R) / r;
        if (d >= 1) continue;
        const f = 1 - d;
        this.add(sx, sy, c, f * f * k);
      }
    }
  }

  // ---- sprites, text, masks
  /**
   * A little sprite from strings: rows like ["..##..", ".#oo#."], pal maps characters to colors
   * ({ "#": "#222034", o: 0xff... }); "." and " " are empty. Top-left at (x, y).
   * opts: { scale, a, flip (mirror left-right), flipY (upside down), tint (draw every pixel in one color) }.
   */
  sprite(rows, pal, x, y, opts = {}) {
    let s = sprites.get(rows);
    if (!s) sprites.set(rows, (s = rows.map((r) => [...r])));
    const k = opts.scale ?? 1, a = opts.a ?? 1, W = s[0]?.length ?? 0, cache = {};
    for (let r = 0; r < s.length; r++)
      for (let q = 0; q < s[r].length; q++) {
        const ch = s[r][q];
        if (ch === "." || ch === " ") continue;
        let c = opts.tint;
        if (c === undefined) {
          c = cache[ch];
          if (c === undefined) c = cache[ch] = pal[ch] === undefined ? 0 : hex(pal[ch]);
        }
        if (!c) continue;
        const col = opts.flip ? W - 1 - q : q, row = opts.flipY ? s.length - 1 - r : r;
        if (k === 1) this.dot(x + col, y + row, c, a);
        else this.rect(x + col * k, y + row * k, k, k, c, a);
      }
  }
  /**
   * Pixel text. opts: { font: "mini" (3x5) | "big" (5x7), scale, align: "left" | "center" | "right",
   * outline: color, shadow: color, a }. (x, y) is the top of the text, at the left, center or right.
   */
  text(str, x, y, c, opts = {}) {
    const font = opts.font ?? "mini", k = opts.scale ?? 1, a = opts.a ?? 1, w = textWidth(str, font) * k;
    const left = Math.round(opts.align === "center" ? x - w / 2 : opts.align === "right" ? x - w : x), top = Math.round(y);
    const ol = opts.outline, sh = opts.shadow, fc = typeof c === "function";
    if (ol !== undefined) rasterText(str, font, (gx, gy) => this.rect(left + gx * k - 1, top + gy * k - 1, k + 2, k + 2, ol, a));
    if (sh !== undefined) rasterText(str, font, (gx, gy) => this.rect(left + gx * k + 1, top + gy * k + 1, k, k, sh, a));
    rasterText(str, font, (gx, gy) => this.rect(left + gx * k, top + gy * k, k, k, fc ? c(gx, gy) : c, a));
  }
  /** Size of text in pixels: [w, h]. */
  measure(str, opts = {}) {
    const k = opts.scale ?? 1;
    return [textWidth(str, opts.font ?? "mini") * k, FONTS[opts.font ?? "mini"].h * k];
  }
  /** Fill a mask ({ w, h, data }) with its top-left at (x, y). c may be a function of (mx, my). */
  mask(m, x, y, c, a = 1) {
    const fc = typeof c === "function", fa = typeof a === "function";
    for (let my = 0; my < m.h; my++)
      for (let mx = 0; mx < m.w; mx++) if (m.data[my * m.w + mx]) this.dot(x + mx, y + my, fc ? c(mx, my) : c, fa ? a(mx, my) : a);
  }
  /** The 1 px outline just outside a mask. */
  outline(m, x, y, c, a = 1) {
    const fc = typeof c === "function", fa = typeof a === "function";
    const at = (mx, my) => mx >= 0 && my >= 0 && mx < m.w && my < m.h && m.data[my * m.w + mx];
    for (let my = -1; my <= m.h; my++)
      for (let mx = -1; mx <= m.w; mx++)
        if (!at(mx, my) && (at(mx - 1, my) || at(mx + 1, my) || at(mx, my - 1) || at(mx, my + 1)))
          this.dot(x + mx, y + my, fc ? c(mx, my) : c, fa ? a(mx, my) : a);
  }
}

const BASE_PUT = Painter.prototype.put;
const BASE_ADD = Painter.prototype.add;
const BASE_BLEND = Painter.prototype.blendPx;
