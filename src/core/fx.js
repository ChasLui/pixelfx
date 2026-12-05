// Frames and live effect instances.

import { Painter } from "./painter.js";
import { clamp } from "./math.js";
import { stockActor } from "./actor.js";
import { fit, toHex } from "./color.js";

/**
 * A frame: w x h pixels whose top-left sits at (ox, oy) in world space. `color` holds opaque pixels,
 * `light` additive glow; composite() puts them together. Same shape as Sprite Fusion's VFX frames.
 */
export function createFrame(w, h, ox = 0, oy = 0) {
  return { w, h, ox, oy, color: new Uint32Array(w * h), light: new Uint32Array(w * h), lightRows: new Uint8Array(h), hasLight: false };
}
export function clearFrame(f) {
  f.color.fill(0);
  if (f.hasLight) {
    f.light.fill(0);
    if (f.lightRows) f.lightRows.fill(0);
    f.hasLight = false;
  }
  return f;
}

const painters = new WeakMap();
/** The painter for a frame (one per frame, reused). */
export function painterFor(frame) {
  let p = painters.get(frame);
  if (!p) painters.set(frame, (p = new Painter(frame)));
  return p.reset();
}

const FADE = 0.3;

const DIV_LUT = (() => {
  const lut = new Uint8Array(65536), u = new Uint8ClampedArray(1);
  for (let m = 1; m < 256; m++) {
    const na = m / 255, base = m << 8;
    lut[base] = 0;
    lut[base | m] = 255;
    for (let v = 1; v < m; v++) {
      u[0] = v / na;
      lut[base | v] = u[0];
    }
  }
  return lut;
})();

const isRamp = (v) => Array.isArray(v) && v.length > 0 && v.every((c) => typeof c === "number" || /^#[0-9a-f]{3,8}$/i.test(c));

/**
 * An effect's options: its defaults with the caller's on top. Any color ramp (palette, or another ramp option
 * like dust or smoke) of a different length than its default is resampled to the default's length, so effects
 * can index steps by number whatever a caller passes.
 */
export function resolveOptions(meta, o = {}) {
  const opts = { ...(meta.options ?? {}), ...o };
  for (const [k, def] of Object.entries(meta.options ?? {}))
    if (isRamp(def) && isRamp(o[k]) && o[k].length !== def.length) opts[k] = fit(o[k], def.length).map(toHex);
  if (meta.actor && !opts.actor) opts.actor = stockActor(meta.actor === 2 ? 2 : 1);
  return opts;
}

/**
 * A live instance of an effect module: { update(dt), draw(frame, layer), stop(), done() }.
 * o: { x, y, flip, angle, seed, palette, light (glow strength), actor, ...the effect's own options }.
 * draw(frame, "back") draws what goes behind a character, "front" what goes in front, nothing both.
 */
export function createFx(mod, o = {}) {
  const meta = mod.meta ?? {};
  const opts = resolveOptions(meta, o);
  const impl = mod.create ? mod.create(opts) : mod;
  const D = meta.duration ?? 1;
  let t = 0, stopAt = Infinity;
  return {
    meta,
    options: opts,
    get t() {
      return t;
    },
    update(dt) {
      t += dt;
      if (!impl.update) return;
      // simulations step at 120 Hz or finer whatever the caller's frame rate, so they look the same everywhere
      const n = Math.max(1, Math.ceil(dt * 120 - 1e-9));
      for (let i = 0; i < n; i++) impl.update(dt / n, opts);
    },
    draw(frame, layer) {
      const p = painterFor(frame);
      p.place(opts.x ?? 0, opts.y ?? 0, !!opts.flip, opts.angle ?? 0);
      p.fade = stopAt === Infinity ? 1 : clamp(1 - (t - stopAt) / FADE);
      p.lightK = opts.light ?? 1;
      const tt = meta.loop ? t % D : Math.min(t, D);
      if (layer !== "front" && impl.drawBack) {
        p.layer = "back";
        impl.drawBack(p, tt, opts);
      }
      if (layer !== "back") {
        p.layer = "front";
        impl.draw(p, tt, opts);
      }
    },
    /** Let it end: loops fade out, one-shots cut short. */
    stop() {
      if (stopAt === Infinity) stopAt = t;
    },
    done() {
      return t - stopAt >= FADE || (!meta.loop && t >= D);
    },
  };
}

/**
 * Color over a background, plus light, into RGBA bytes (a Uint8ClampedArray or Buffer, w * h * 4).
 * bg: null for transparent, a color number, or a Uint32Array of the frame's size. Over transparency, light
 * becomes color with alpha (its brightest channel), which reads as additive over dark backgrounds.
 */
export function composite(f, out, bg = null, lightK = 1) {
  const w = f.w, h = f.h, n = w * h, C = f.color, L = f.light;
  if (bg === null) {
    if ((out.byteOffset & 3) === 0) {
      new Uint32Array(out.buffer, out.byteOffset, n).set(C);
    } else {
      for (let i = 0; i < n; i++) {
        const c = C[i], j = i * 4;
        out[j] = c & 255; out[j + 1] = (c >>> 8) & 255; out[j + 2] = (c >>> 16) & 255; out[j + 3] = c >>> 24;
      }
    }
    if (f.hasLight === false || lightK <= 0) return out;
    const lrows = f.lightRows, lk1 = lightK === 1;
    const out32 = (out.byteOffset & 3) === 0 ? new Uint32Array(out.buffer, out.byteOffset, n) : null;
    for (let y = 0; y < h; y++) {
      if (lrows && !lrows[y]) continue;
      const rowEnd = (y + 1) * w;
      for (let i = y * w; i < rowEnd; i++) {
        const l = L[i] & 0xffffff;
        if (!l) continue;
        const c = C[i], ca = c >>> 24;
        if (ca === 255 && lk1) {
          let r = (c & 255) + (l & 255); if (r > 255) r = 255;
          let g = ((c >>> 8) & 255) + ((l >>> 8) & 255); if (g > 255) g = 255;
          let b = ((c >>> 16) & 255) + ((l >>> 16) & 255); if (b > 255) b = 255;
          if (out32) out32[i] = (0xff000000 | (b << 16) | (g << 8) | r) >>> 0;
          else { const j = i * 4; out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = 255; }
          continue;
        }
        if (c === 0 && lk1) {
          const lr = l & 255, lg = (l >>> 8) & 255, lb = (l >>> 16) & 255;
          const m = lr >= lg ? (lr >= lb ? lr : lb) : (lg >= lb ? lg : lb);
          const base = m << 8;
          const r = DIV_LUT[base | lr], g = DIV_LUT[base | lg], b = DIV_LUT[base | lb];
          if (out32) out32[i] = ((m << 24) | (b << 16) | (g << 8) | r) >>> 0;
          else { const j = i * 4; out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = m; }
          continue;
        }
        let r = c & 255, g = (c >>> 8) & 255, b = (c >>> 16) & 255, a = ca;
        const lr = (l & 255) * lightK, lg = ((l >>> 8) & 255) * lightK, lb = ((l >>> 16) & 255) * lightK;
        if (a < 255) {
          const pa = a / 255, pr = r * pa + lr, pg = g * pa + lg, pb = b * pa + lb;
          const na = Math.min(1, Math.max(pa, Math.max(lr, lg, lb) / 255));
          if (na > 0) { r = Math.min(255, pr / na); g = Math.min(255, pg / na); b = Math.min(255, pb / na); a = na * 255; }
        } else {
          r = Math.min(255, r + lr); g = Math.min(255, g + lg); b = Math.min(255, b + lb);
        }
        const j = i * 4;
        out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = a;
      }
    }
    return out;
  }
  const flat = typeof bg === "number", hasL = f.hasLight !== false && lightK > 0, lk1 = lightK === 1;
  const out32 = (out.byteOffset & 3) === 0 ? new Uint32Array(out.buffer, out.byteOffset, n) : null;
  const bgOpaque = flat ? ((0xff000000 | (bg & 0xffffff)) >>> 0) : 0;
  if (out32 && !hasL) {
    for (let i = 0; i < n; i++) {
      const c = C[i];
      if (c === 0) { out32[i] = flat ? bgOpaque : ((0xff000000 | bg[i]) >>> 0); continue; }
      const ca = c >>> 24;
      if (ca === 255) { out32[i] = c; continue; }
      const k = flat ? bg : bg[i], fv = ca / 255, ifv = 1 - fv;
      const j = i * 4;
      out[j] = (c & 255) * fv + (k & 255) * ifv;
      out[j + 1] = ((c >>> 8) & 255) * fv + ((k >>> 8) & 255) * ifv;
      out[j + 2] = ((c >>> 16) & 255) * fv + ((k >>> 16) & 255) * ifv;
      out[j + 3] = 255;
    }
    return out;
  }
  for (let i = 0; i < n; i++) {
    const c = C[i], l = hasL ? L[i] & 0xffffff : 0;
    if (out32 && l === 0) {
      if (c === 0) { out32[i] = flat ? bgOpaque : ((0xff000000 | bg[i]) >>> 0); continue; }
      if ((c >>> 24) === 255) { out32[i] = c; continue; }
    }
    if (out32 && lk1) {
      const ca = c >>> 24;
      if (ca === 255) {
        let r = (c & 255) + (l & 255); if (r > 255) r = 255;
        let g = ((c >>> 8) & 255) + ((l >>> 8) & 255); if (g > 255) g = 255;
        let b = ((c >>> 16) & 255) + ((l >>> 16) & 255); if (b > 255) b = 255;
        out32[i] = (0xff000000 | (b << 16) | (g << 8) | r) >>> 0;
        continue;
      }
      if (c === 0) {
        const k = flat ? bg : bg[i];
        let r = (k & 255) + (l & 255); if (r > 255) r = 255;
        let g = ((k >>> 8) & 255) + ((l >>> 8) & 255); if (g > 255) g = 255;
        let b = ((k >>> 16) & 255) + ((l >>> 16) & 255); if (b > 255) b = 255;
        out32[i] = (0xff000000 | (b << 16) | (g << 8) | r) >>> 0;
        continue;
      }
    }
    let r, g, b;
    const ca = c >>> 24;
    if (ca === 255) {
      r = c & 255; g = (c >>> 8) & 255; b = (c >>> 16) & 255;
    } else {
      const k = flat ? bg : bg[i], fv = ca / 255, ifv = 1 - fv;
      r = (c & 255) * fv + (k & 255) * ifv; g = ((c >>> 8) & 255) * fv + ((k >>> 8) & 255) * ifv;
      b = ((c >>> 16) & 255) * fv + ((k >>> 16) & 255) * ifv;
    }
    if (l) {
      r = Math.min(255, r + (l & 255) * lightK); g = Math.min(255, g + ((l >>> 8) & 255) * lightK); b = Math.min(255, b + ((l >>> 16) & 255) * lightK);
    }
    const j = i * 4;
    out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = 255;
  }
  return out;
}
