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

const ALPHA_F = new Float64Array(256);
const ALPHA_IF = new Float64Array(256);
for (let i = 0; i < 256; i++) {
  ALPHA_F[i] = i / 255;
  ALPHA_IF[i] = 1 - i / 255;
}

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

const out32Cache = new WeakMap();
let lastOutRef = null, lastOut32 = null;
function getOut32(out, n) {
  if ((out.byteOffset & 3) !== 0) return null;
  if (out === lastOutRef && lastOut32.length === n) return lastOut32;
  let v = out32Cache.get(out);
  if (!v || v.length !== n) {
    v = new Uint32Array(out.buffer, out.byteOffset, n);
    out32Cache.set(out, v);
  }
  lastOutRef = out;
  lastOut32 = v;
  return v;
}

const bgOpaqueCache = new WeakMap();
function isBgOpaque(bg, n) {
  let ok = bgOpaqueCache.get(bg);
  if (ok !== undefined) return ok;
  ok = true;
  for (let i = 0; i < n; i++) {
    if ((bg[i] >>> 24) !== 255) { ok = false; break; }
  }
  bgOpaqueCache.set(bg, ok);
  return ok;
}

function compositeTransparent(f, out, out32, lightK) {
  const w = f.w, h = f.h, n = w * h, C = f.color, L = f.light;
  if (out32) {
    out32.set(C);
  } else {
    for (let i = 0; i < n; i++) {
      const c = C[i], j = i * 4;
      out[j] = c & 255; out[j + 1] = (c >>> 8) & 255; out[j + 2] = (c >>> 16) & 255; out[j + 3] = c >>> 24;
    }
  }
  if (f.hasLight === false || lightK <= 0) return out;
  const lrows = f.lightRows, lk1 = lightK === 1;
  for (let y = 0; y < h; y++) {
    if (lrows && !lrows[y]) continue;
    const rowEnd = (y + 1) * w;
    let i = y * w;
    if (out32 && lk1) {
      const end8 = rowEnd - 7;
      for (; i < end8; i += 8) {
        if ((L[i] | L[i + 1] | L[i + 2] | L[i + 3] | L[i + 4] | L[i + 5] | L[i + 6] | L[i + 7]) === 0) continue;
        for (let k = i; k < i + 8; k++) {
          const l = L[k] & 0xffffff;
          if (!l) continue;
          const c = C[k], ca = c >>> 24;
          if (ca === 255) {
            let r = (c & 255) + (l & 255); r = (r | ((255 - r) >> 31)) & 255;
            let g = ((c >>> 8) & 255) + ((l >>> 8) & 255); g = (g | ((255 - g) >> 31)) & 255;
            let b = ((c >>> 16) & 255) + ((l >>> 16) & 255); b = (b | ((255 - b) >> 31)) & 255;
            out32[k] = -16777216 | (b << 16) | (g << 8) | r;
          } else if (c === 0) {
            const lr = l & 255, lg = (l >>> 8) & 255, lb = (l >>> 16) & 255;
            const m = lr >= lg ? (lr >= lb ? lr : lb) : (lg >= lb ? lg : lb);
            const base = m << 8;
            out32[k] = (m << 24) | (DIV_LUT[base | lb] << 16) | (DIV_LUT[base | lg] << 8) | DIV_LUT[base | lr];
          } else {
            const pa = ALPHA_F[ca];
            const lr = l & 255, lg = (l >>> 8) & 255, lb = (l >>> 16) & 255;
            const pr = (c & 255) * pa + lr, pg = ((c >>> 8) & 255) * pa + lg, pb = ((c >>> 16) & 255) * pa + lb;
            const lm = (lr >= lg ? (lr >= lb ? lr : lb) : (lg >= lb ? lg : lb)) / 255;
            const na = Math.min(1, pa >= lm ? pa : lm);
            const j = k * 4;
            if (na > 0) { out[j] = Math.min(255, pr / na); out[j + 1] = Math.min(255, pg / na); out[j + 2] = Math.min(255, pb / na); out[j + 3] = na * 255; }
            else { out[j] = c & 255; out[j + 1] = (c >>> 8) & 255; out[j + 2] = (c >>> 16) & 255; out[j + 3] = ca; }
          }
        }
      }
    }
    for (; i < rowEnd; i++) {
      const l = L[i] & 0xffffff;
      if (!l) continue;
      const c = C[i], ca = c >>> 24;
      if (ca === 255 && lk1) {
        let r = (c & 255) + (l & 255); if (r > 255) r = 255;
        let g = ((c >>> 8) & 255) + ((l >>> 8) & 255); if (g > 255) g = 255;
        let b = ((c >>> 16) & 255) + ((l >>> 16) & 255); if (b > 255) b = 255;
        if (out32) out32[i] = 0xff000000 | (b << 16) | (g << 8) | r;
        else { const j = i * 4; out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = 255; }
        continue;
      }
      if (c === 0 && lk1) {
        const lr = l & 255, lg = (l >>> 8) & 255, lb = (l >>> 16) & 255;
        const m = lr >= lg ? (lr >= lb ? lr : lb) : (lg >= lb ? lg : lb);
        const base = m << 8;
        const r = DIV_LUT[base | lr], g = DIV_LUT[base | lg], b = DIV_LUT[base | lb];
        if (out32) out32[i] = (m << 24) | (b << 16) | (g << 8) | r;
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

function compositeFlat(f, out, out32, bg, lightK) {
  const w = f.w, h = f.h, n = w * h, C = f.color, L = f.light;
  const hasL = f.hasLight !== false && lightK > 0, lk1 = lightK === 1;
  const bgOpaque = (0xff000000 | (bg & 0xffffff)) >>> 0;
  const br = bg & 255, bgG = (bg >>> 8) & 255, bb = (bg >>> 16) & 255;
  if (out32) {
    out32.fill(bgOpaque);
    const lrows = hasL ? f.lightRows : null;
    for (let y = 0; y < h; y++) {
      const rowStart = y * w, rowEnd = rowStart + w, end8 = rowEnd - 7;
      const rowLit = hasL && (!lrows || lrows[y] !== 0);
      let i = rowStart;
      if (!rowLit) {
        for (; i < end8; i += 8) {
          if ((C[i] | C[i + 1] | C[i + 2] | C[i + 3] | C[i + 4] | C[i + 5] | C[i + 6] | C[i + 7]) === 0) continue;
          for (let k = i; k < i + 8; k++) {
            const c = C[k];
            if (c === 0) continue;
            const ca = c >>> 24;
            if (ca === 255) { out32[k] = c; continue; }
            const fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = k * 4;
            out[j] = (c & 255) * fv + br * ifv;
            out[j + 1] = ((c >>> 8) & 255) * fv + bgG * ifv;
            out[j + 2] = ((c >>> 16) & 255) * fv + bb * ifv;
          }
        }
        for (; i < rowEnd; i++) {
          const c = C[i];
          if (c === 0) continue;
          const ca = c >>> 24;
          if (ca === 255) { out32[i] = c; continue; }
          const fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = i * 4;
          out[j] = (c & 255) * fv + br * ifv;
          out[j + 1] = ((c >>> 8) & 255) * fv + bgG * ifv;
          out[j + 2] = ((c >>> 16) & 255) * fv + bb * ifv;
        }
      } else if (lk1) {
        for (; i < rowEnd; i++) {
          const c = C[i], lv = L[i];
          if ((c | lv) === 0) continue;
          const l = lv & 0xffffff;
          if (l === 0) {
            if (c === 0) continue;
            const ca = c >>> 24;
            if (ca === 255) { out32[i] = c; continue; }
            const fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = i * 4;
            out[j] = (c & 255) * fv + br * ifv;
            out[j + 1] = ((c >>> 8) & 255) * fv + bgG * ifv;
            out[j + 2] = ((c >>> 16) & 255) * fv + bb * ifv;
            continue;
          }
          if (c === 0) {
            let r = br + (l & 255); r = (r | ((255 - r) >> 31)) & 255;
            let g = bgG + ((l >>> 8) & 255); g = (g | ((255 - g) >> 31)) & 255;
            let b = bb + ((l >>> 16) & 255); b = (b | ((255 - b) >> 31)) & 255;
            out32[i] = -16777216 | (b << 16) | (g << 8) | r;
            continue;
          }
          const ca = c >>> 24;
          if (ca === 255) {
            let r = (c & 255) + (l & 255); r = (r | ((255 - r) >> 31)) & 255;
            let g = ((c >>> 8) & 255) + ((l >>> 8) & 255); g = (g | ((255 - g) >> 31)) & 255;
            let b = ((c >>> 16) & 255) + ((l >>> 16) & 255); b = (b | ((255 - b) >> 31)) & 255;
            out32[i] = -16777216 | (b << 16) | (g << 8) | r;
            continue;
          }
          const fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = i * 4;
          out[j] = Math.min(255, (c & 255) * fv + br * ifv + (l & 255));
          out[j + 1] = Math.min(255, ((c >>> 8) & 255) * fv + bgG * ifv + ((l >>> 8) & 255));
          out[j + 2] = Math.min(255, ((c >>> 16) & 255) * fv + bb * ifv + ((l >>> 16) & 255));
        }
      } else {
        for (; i < rowEnd; i++) {
          const c = C[i], l = L[i] & 0xffffff;
          if (c === 0 && l === 0) continue;
          let r, g, b;
          const ca = c >>> 24;
          if (ca === 255) {
            r = c & 255; g = (c >>> 8) & 255; b = (c >>> 16) & 255;
          } else if (c === 0) {
            r = br; g = bgG; b = bb;
          } else {
            const fv = ca / 255, ifv = 1 - fv;
            r = (c & 255) * fv + br * ifv; g = ((c >>> 8) & 255) * fv + bgG * ifv; b = ((c >>> 16) & 255) * fv + bb * ifv;
          }
          if (l) {
            r = Math.min(255, r + (l & 255) * lightK); g = Math.min(255, g + ((l >>> 8) & 255) * lightK); b = Math.min(255, b + ((l >>> 16) & 255) * lightK);
          }
          const j = i * 4;
          out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = 255;
        }
      }
    }
    return out;
  }
  for (let i = 0; i < n; i++) {
    const c = C[i], l = hasL ? L[i] & 0xffffff : 0, ca = c >>> 24;
    let r, g, b;
    if (ca === 255) { r = c & 255; g = (c >>> 8) & 255; b = (c >>> 16) & 255; }
    else { const fv = ca / 255, ifv = 1 - fv; r = (c & 255) * fv + br * ifv; g = ((c >>> 8) & 255) * fv + bgG * ifv; b = ((c >>> 16) & 255) * fv + bb * ifv; }
    if (l) { r = Math.min(255, r + (l & 255) * lightK); g = Math.min(255, g + ((l >>> 8) & 255) * lightK); b = Math.min(255, b + ((l >>> 16) & 255) * lightK); }
    const j = i * 4;
    out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = 255;
  }
  return out;
}

function compositeBuf(f, out, out32, bg, lightK) {
  const w = f.w, h = f.h, n = w * h, C = f.color, L = f.light;
  const hasL = f.hasLight !== false && lightK > 0, lk1 = lightK === 1;
  if (out32 && isBgOpaque(bg, n)) {
    out32.set(bg);
    const lrows = hasL ? f.lightRows : null;
    for (let y = 0; y < h; y++) {
      const rowStart = y * w, rowEnd = rowStart + w, end8 = rowEnd - 7;
      const rowLit = hasL && (!lrows || lrows[y] !== 0);
      let i = rowStart;
      if (!rowLit) {
        for (; i < end8; i += 8) {
          if ((C[i] | C[i + 1] | C[i + 2] | C[i + 3] | C[i + 4] | C[i + 5] | C[i + 6] | C[i + 7]) === 0) continue;
          for (let k = i; k < i + 8; k++) {
            const c = C[k];
            if (c === 0) continue;
            const ca = c >>> 24;
            if (ca === 255) { out32[k] = c; continue; }
            const bpx = bg[k], fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = k * 4;
            out[j] = (c & 255) * fv + (bpx & 255) * ifv;
            out[j + 1] = ((c >>> 8) & 255) * fv + ((bpx >>> 8) & 255) * ifv;
            out[j + 2] = ((c >>> 16) & 255) * fv + ((bpx >>> 16) & 255) * ifv;
          }
        }
        for (; i < rowEnd; i++) {
          const c = C[i];
          if (c === 0) continue;
          const ca = c >>> 24;
          if (ca === 255) { out32[i] = c; continue; }
          const bpx = bg[i], fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = i * 4;
          out[j] = (c & 255) * fv + (bpx & 255) * ifv;
          out[j + 1] = ((c >>> 8) & 255) * fv + ((bpx >>> 8) & 255) * ifv;
          out[j + 2] = ((c >>> 16) & 255) * fv + ((bpx >>> 16) & 255) * ifv;
        }
      } else if (lk1) {
        for (; i < rowEnd; i++) {
          const c = C[i], lv = L[i];
          if ((c | lv) === 0) continue;
          const l = lv & 0xffffff;
          if (l === 0) {
            if (c === 0) continue;
            const ca = c >>> 24;
            if (ca === 255) { out32[i] = c; continue; }
            const bpx = bg[i], fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = i * 4;
            out[j] = (c & 255) * fv + (bpx & 255) * ifv;
            out[j + 1] = ((c >>> 8) & 255) * fv + ((bpx >>> 8) & 255) * ifv;
            out[j + 2] = ((c >>> 16) & 255) * fv + ((bpx >>> 16) & 255) * ifv;
            continue;
          }
          if (c === 0) {
            const bpx = bg[i];
            let r = (bpx & 255) + (l & 255); r = (r | ((255 - r) >> 31)) & 255;
            let g = ((bpx >>> 8) & 255) + ((l >>> 8) & 255); g = (g | ((255 - g) >> 31)) & 255;
            let b = ((bpx >>> 16) & 255) + ((l >>> 16) & 255); b = (b | ((255 - b) >> 31)) & 255;
            out32[i] = -16777216 | (b << 16) | (g << 8) | r;
            continue;
          }
          const ca = c >>> 24;
          if (ca === 255) {
            let r = (c & 255) + (l & 255); r = (r | ((255 - r) >> 31)) & 255;
            let g = ((c >>> 8) & 255) + ((l >>> 8) & 255); g = (g | ((255 - g) >> 31)) & 255;
            let b = ((c >>> 16) & 255) + ((l >>> 16) & 255); b = (b | ((255 - b) >> 31)) & 255;
            out32[i] = -16777216 | (b << 16) | (g << 8) | r;
            continue;
          }
          const bpx = bg[i], fv = ALPHA_F[ca], ifv = ALPHA_IF[ca], j = i * 4;
          out[j] = Math.min(255, (c & 255) * fv + (bpx & 255) * ifv + (l & 255));
          out[j + 1] = Math.min(255, ((c >>> 8) & 255) * fv + ((bpx >>> 8) & 255) * ifv + ((l >>> 8) & 255));
          out[j + 2] = Math.min(255, ((c >>> 16) & 255) * fv + ((bpx >>> 16) & 255) * ifv + ((l >>> 16) & 255));
        }
      } else {
        for (; i < rowEnd; i++) {
          const c = C[i], l = L[i] & 0xffffff;
          if (c === 0 && l === 0) continue;
          let r, g, b;
          const ca = c >>> 24;
          if (ca === 255) {
            r = c & 255; g = (c >>> 8) & 255; b = (c >>> 16) & 255;
          } else {
            const bpx = bg[i], fv = ca / 255, ifv = 1 - fv;
            r = (c & 255) * fv + (bpx & 255) * ifv; g = ((c >>> 8) & 255) * fv + ((bpx >>> 8) & 255) * ifv; b = ((c >>> 16) & 255) * fv + ((bpx >>> 16) & 255) * ifv;
          }
          if (l) {
            r = Math.min(255, r + (l & 255) * lightK); g = Math.min(255, g + ((l >>> 8) & 255) * lightK); b = Math.min(255, b + ((l >>> 16) & 255) * lightK);
          }
          const j = i * 4;
          out[j] = r; out[j + 1] = g; out[j + 2] = b; out[j + 3] = 255;
        }
      }
    }
    return out;
  }
  for (let i = 0; i < n; i++) {
    const c = C[i], l = hasL ? L[i] & 0xffffff : 0, ca = c >>> 24;
    if (out32 && l === 0) {
      if (c === 0) { out32[i] = 0xff000000 | bg[i]; continue; }
      if (ca === 255) { out32[i] = c; continue; }
    }
    let r, g, b;
    if (ca === 255) {
      r = c & 255; g = (c >>> 8) & 255; b = (c >>> 16) & 255;
    } else {
      const k = bg[i], fv = ca / 255, ifv = 1 - fv;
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

/**
 * Color over a background, plus light, into RGBA bytes (a Uint8ClampedArray or Buffer, w * h * 4).
 * bg: null for transparent, a color number, or a Uint32Array of the frame's size. Over transparency, light
 * becomes color with alpha (its brightest channel), which reads as additive over dark backgrounds.
 */
export function composite(f, out, bg = null, lightK = 1) {
  const out32 = getOut32(out, f.w * f.h);
  if (bg === null) return compositeTransparent(f, out, out32, lightK);
  if (typeof bg === "number") return compositeFlat(f, out, out32, bg, lightK);
  return compositeBuf(f, out, out32, bg, lightK);
}
