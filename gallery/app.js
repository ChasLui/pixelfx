// The gallery: 244 Elden Ring-style 3D & 2D code-driven effects.
// Cards default to live 3D animated WebP previews (rendered from Godot 4.7) with a 3D/2D toggle
// and automatic 2D Canvas fallback; clicking any relic opens the detail chamber with live Godot 4.7
// 3D WebGL2 Boss Arena, Godot 2D Web, and Canvas 2D engines.

import { effects, categories } from "../src/fx/index.js";
import { createFrame, clearFrame, createFx, createAct, actBounds, composite, backdrop, drawActor, painterFor, stockActor, actorAlphaOf, PAL, BACKDROPS } from "../src/core/index.js";

const REPO = "https://github.com/ChasLui/pixelfx";
const TILE_MODE_KEY = "pixelfx_tile_mode";
const prefs = { engine: null, lang: null, langLocked: false, physics: true, actcam: true, grid2d: false, inspect2d: false, cast2d: true };
const godot3dReady = fetch("godot3d/index.html", { method: "HEAD", cache: "no-store" }).then((r) => r.ok, () => false);
const godot2dReady = fetch("godot/index.html", { method: "HEAD", cache: "no-store" }).then((r) => r.ok, () => false);

const FX = Object.entries(effects).map(([id, mod]) => {
  const meta = { fps: 30, bg: "dark", loop: false, duration: 1, tags: [], options: {}, ...mod.meta };
  return { id, cat: id.split("/")[0], name: meta.name, mod: { ...mod, meta }, meta };
});
// Match godot/addons/pixelfx3d/core/library_3d.gd lexicographical _ids.sort() 1:1
const SORTED_IDS = FX.map((f) => f.id).sort();
const FX_NUM_BY_ID = new Map(SORTED_IDS.map((id, i) => [id, i + 1]));
for (const fx of FX) fx.num = FX_NUM_BY_ID.get(fx.id);
const FX_BY_ID = new Map(FX.map((f) => [f.id, f]));
const FX_BY_NUM = new Map(FX.map((f) => [f.num, f]));

const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
// full-screen effects (transitions, weather, impact frames) fill a 16:9 stage edge to edge instead of floating in it
const isScreen = (fx) => fx.meta.size[0] >= 320 && Math.abs(fx.meta.size[0] / fx.meta.size[1] - 16 / 9) < 0.05;
const $ = (s) => document.querySelector(s);
function el(tag, props = {}, kids = []) {
  const e = Object.assign(document.createElement(tag), props);
  for (const k of [].concat(kids)) e.append(k);
  return e;
}

// ---- batched imageRendering measurement (eliminates forced reflows across 244 tiles)
const pendingMeasure = new Set();
function flushImageRendering() {
  if (!pendingMeasure.size) return;
  const list = Array.from(pendingMeasure);
  pendingMeasure.clear();
  const dpr = window.devicePixelRatio || 1;
  // Phase 1: batch all layout reads
  const widths = new Float64Array(list.length);
  for (let i = 0; i < list.length; i++) {
    widths[i] = list[i].canvas.getBoundingClientRect().width * dpr;
  }
  // Phase 2: batch all style writes
  for (let i = 0; i < list.length; i++) {
    const p = list[i];
    const next = widths[i] && widths[i] < p.W ? "auto" : "";
    if (p._ir !== next) {
      p._ir = next;
      p.canvas.style.imageRendering = next;
    }
  }
}

// ---- a live effect on a 2D canvas, at an integer scale that fits the stage
class Player {
  constructor(canvas, fx, aspect, pad, { opaque = false, deferMeasure = false } = {}) {
    const wantOpaque = opaque && fx.meta.bg !== "none";
    const ctx = wantOpaque
      ? (canvas.getContext("2d", { alpha: false, desynchronized: true }) ?? canvas.getContext("2d", { alpha: false }) ?? canvas.getContext("2d"))
      : canvas.getContext("2d");
    Object.assign(this, { canvas, fx, ctx, opts: {}, flip: false, actor: true, physics: true, actcam: true, speed: 1, playing: true, _ir: "", extras: [], elapsed: 0, totalDur: fx.meta.duration, tStart: 0 });
    this.bg = fx.meta.bg;
    this.layout(aspect, pad, deferMeasure);
  }
  layout(aspect, pad, deferMeasure = false) {
    Object.assign(this, { aspect, pad });
    const acted = this.acted, b = acted ? { ...actBounds(this.fx.mod) } : null;
    if (b) b.y1 = Math.min(b.y1, 22);
    const [w, h] = acted ? [b.x1 - b.x0, b.y1 - b.y0] : this.fx.meta.size, [ox, oy] = acted ? [-b.x0, -b.y0] : this.fx.meta.origin;
    this.W = Math.ceil(Math.max(w * (acted ? Math.min(pad, 1.1) : pad), h * (acted ? Math.min(pad, 1.1) : pad) * aspect));
    this.H = Math.ceil(this.W / aspect);
    this.x = Math.floor((this.W - w) / 2) + ox;
    this.y = acted ? Math.max(oy + 2, this.H - b.y1 - 2) : Math.floor((this.H - h) / 2) + oy;
    this.canvas.width = this.W;
    this.canvas.height = this.H;
    if (deferMeasure) {
      pendingMeasure.add(this);
    } else {
      const shown = this.canvas.getBoundingClientRect().width * (window.devicePixelRatio || 1);
      const next = shown && shown < this.W ? "auto" : "";
      if (this._ir !== next) {
        this._ir = next;
        this.canvas.style.imageRendering = next;
      }
    }
    this.frame = createFrame(this.W, this.H);
    this.img = this.ctx.createImageData(this.W, this.H);
    this._computeTiming();
    this.setBg(this.bg);
    this.restart();
  }
  _computeTiming() {
    const m = this.fx.meta;
    if (this.acted && this.fx.mod.act?.poses?.length) {
      const poses = this.fx.mod.act.poses;
      const lead = Math.max(0, -poses[0][0]);
      const tail = Math.max(m.duration, poses[poses.length - 1][0]);
      const stops = (this.fx.mod.act.hits ?? []).reduce((s, h) => s + (h.stop || 0), 0);
      this.tStart = -lead;
      this.totalDur = Math.max(0.05, lead + tail + stops);
    } else {
      this.tStart = 0;
      this.totalDur = Math.max(0.05, m.duration);
    }
  }
  setBg(kind) {
    this.bg = kind;
    this.bgBuf = kind === "none" ? null : backdrop(kind, this.W, this.H, this.y);
    this.dirty = true;
  }
  get acted() {
    return !!this.fx.mod.act && this.actor;
  }
  restart() {
    this._computeTiming();
    this.inst = (this.acted ? createAct : createFx)(this.fx.mod, { x: this.x, y: this.y, flip: this.flip, ...this.opts });
    this.acc = 0;
    this.wait = 0;
    this.elapsed = 0;
    this.dirty = true;
  }
  spawnExtra(px, py) {
    const seed = 1 + Math.floor(Math.random() * 99999);
    const ex = createFx(this.fx.mod, { x: Math.round(px), y: Math.round(py), flip: this.flip, ...this.opts, seed });
    this.extras.push({ inst: ex, dur: this.fx.meta.duration, loop: !!this.fx.meta.loop, age: 0 });
    while (this.extras.length > 10) this.extras.shift();
    this.dirty = true;
    return this.extras.length;
  }
  clearExtras() {
    if (!this.extras.length) return;
    this.extras.length = 0;
    this.dirty = true;
  }
  tick(dt) {
    const m = this.fx.meta, step = 1 / m.fps;
    if (this.playing) this.acc = Math.min(this.acc + dt * this.speed, 0.25);
    let moved = false;
    while (this.acc >= step) {
      this.acc -= step;
      if (!m.loop && (this.acted ? this.inst.done() : this.inst.t >= m.duration)) {
        this.wait += step;
        if (this.wait > 0.45) this.restart();
      } else {
        this.inst.update(step);
        this.elapsed = m.loop ? ((this.elapsed + step) % this.totalDur) : Math.min(this.totalDur, this.elapsed + step);
      }
      for (let i = this.extras.length - 1; i >= 0; i--) {
        const ex = this.extras[i];
        ex.inst.update(step);
        ex.age += step;
        if (ex.age >= (ex.loop ? Math.max(ex.dur * 1.5, 1.5) : ex.dur + 0.05)) {
          this.extras.splice(i, 1);
        }
      }
      moved = true;
    }
    if (moved || this.dirty) this.render();
  }
  seek(t) {
    const m = this.fx.meta, step = 1 / m.fps;
    const clamped = Math.max(0, Math.min(this.totalDur, t));
    this.restart();
    const n = Math.max(0, Math.round(clamped * m.fps));
    for (let i = 0; i < n; i++) {
      if (!m.loop && (this.acted ? this.inst.done() : this.inst.t >= m.duration)) break;
      this.inst.update(step);
    }
    this.elapsed = Math.min(this.totalDur, n * step);
    this.render();
  }
  progress() {
    return this.totalDur > 0 ? Math.max(0, Math.min(1, this.elapsed / this.totalDur)) : 0;
  }
  render() {
    const f = clearFrame(this.frame);
    if (this.acted) {
      this.inst.draw(f);
      for (const ex of this.extras) ex.inst.draw(f);
      composite(f, this.img.data, this.bgBuf);
      const [sx, sy] = this.inst.shake;
      if (sx || sy) this.ctx.clearRect(0, 0, this.W, this.H);
      this.ctx.putImageData(this.img, sx, sy);
      this.dirty = false;
      return;
    }
    this.inst.draw(f, "back");
    for (const ex of this.extras) ex.inst.draw(f, "back");
    const m = this.fx.meta, tt = m.loop ? this.inst.t % m.duration : Math.min(this.inst.t, m.duration);
    if (m.actor && this.actor) drawActor(painterFor(f).place(this.x, this.y, this.flip), this.inst.options.actor ?? stockActor(), actorAlphaOf(this.fx.mod, tt, this.inst.options));
    this.inst.draw(f, "front");
    for (const ex of this.extras) ex.inst.draw(f, "front");
    composite(f, this.img.data, this.bgBuf);
    this.ctx.putImageData(this.img, 0, 0);
    this.dirty = false;
  }
}

// ---- hero showcase interactions
function wireHero() {
  const hero = $("#hero"), body = $("#hero-body"), toggle = $("#hero-toggle");
  if (hero && body && toggle) {
    const applyFold = (folded) => {
      body.hidden = folded;
      hero.classList.toggle("is-collapsed", folded);
      toggle.setAttribute("aria-expanded", String(!folded));
      toggle.textContent = folded ? "expand 3d showcase" : "fold showcase";
    };
    try {
      if (sessionStorage.getItem("pixelfx_hero_folded") === "1") applyFold(true);
    } catch { /* ignore storage restrictions */ }
    toggle.addEventListener("click", () => {
      const folded = !body.hidden;
      applyFold(folded);
      try { sessionStorage.setItem("pixelfx_hero_folded", folded ? "1" : "0"); } catch { /* ignore */ }
    });
  }
  document.querySelectorAll("[data-spotlight]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const fx = FX_BY_ID.get(btn.dataset.spotlight);
      if (fx) openDetail(fx);
    });
  });
  const plate = $("#hero-plate");
  if (plate) {
    const openShowcase = () => {
      const fx = FX_BY_ID.get("moves/earth-stomp") ?? FX_BY_ID.get("explosions/small-explosion");
      if (fx) openDetail(fx);
    };
    plate.addEventListener("click", openShowcase);
    plate.addEventListener("keydown", (e) => {
      if (e.key === "Enter" || e.key === " ") {
        e.preventDefault();
        openShowcase();
      }
    });
  }
}

// ---- tiles & 3D/2D card preview mode
const tiles = [];
const tileByFig = new Map();
const tileByFx = new Map();
const visible2dTiles = new Set();
const sections = [];
let tileMode = "3d";
let fallback2dCount = 0;
try {
  const savedMode = sessionStorage.getItem(TILE_MODE_KEY);
  if (savedMode === "2d" || savedMode === "3d") tileMode = savedMode;
} catch { /* ignore storage restrictions */ }

function ensurePlayer(t, deferMeasure = false) {
  if (t.player) return t.player;
  const opts = { opaque: true, deferMeasure };
  t.player = isScreen(t.fx) ? new Player(t.cv, t.fx, 16 / 9, 1, opts) : new Player(t.cv, t.fx, 6 / 5, 1.25, opts);
  if (reduced) t.player.seek(t.fx.meta.duration * 0.4);
  return t.player;
}

function updateTileActive(t, deferMeasure = false) {
  const active = (tileMode === "2d" || t.fallback2d) && t.visible && !t.fig.hidden;
  if (active) {
    visible2dTiles.add(t);
    ensurePlayer(t, deferMeasure);
  } else {
    visible2dTiles.delete(t);
  }
}

function applyTileVisual(t, deferMeasure = false) {
  const show2d = tileMode === "2d" || t.fallback2d;
  t.img.hidden = show2d;
  t.cv.hidden = !show2d;
  t.fig.classList.toggle("is-2d-fallback", tileMode === "3d" && t.fallback2d);
  updateTileActive(t, deferMeasure);
}

function setTileMode(mode, persist = true) {
  tileMode = mode === "2d" ? "2d" : "3d";
  const main = $("#grid");
  if (main) main.dataset.tileMode = tileMode;
  const btn3d = $("#mode-3d"), btn2d = $("#mode-2d");
  if (btn3d) btn3d.setAttribute("aria-pressed", String(tileMode === "3d"));
  if (btn2d) btn2d.setAttribute("aria-pressed", String(tileMode === "2d"));
  if (persist) {
    try { sessionStorage.setItem(TILE_MODE_KEY, tileMode); } catch { /* ignore */ }
  }
  // Phase 1: toggle visibility without forcing layout inside loop
  for (const t of tiles) {
    const show2d = tileMode === "2d" || t.fallback2d;
    t.img.hidden = show2d;
    t.cv.hidden = !show2d;
    t.fig.classList.toggle("is-2d-fallback", tileMode === "3d" && t.fallback2d);
  }
  // Phase 2: activate visible 2D players and batch-measure once
  for (const t of tiles) updateTileActive(t, true);
  flushImageRendering();
  syncLoop();
}

function wireTileMode() {
  const wrap = $("#tile-mode");
  if (!wrap) return;
  wrap.querySelectorAll("[data-tile-mode]").forEach((b) => {
    b.addEventListener("click", () => setTileMode(b.dataset.tileMode));
  });
  setTileMode(tileMode, false);
}

function build() {
  $("#count").textContent = FX.length;
  const main = $("#grid");
  main.dataset.tileMode = tileMode;
  for (const c of categories) {
    const list = FX.filter((f) => f.cat === c.id);
    if (!list.length) continue;
    const grid = el("div", { className: "grid" });
    const sec = el("section", { id: c.id }, [
      el("div", { className: "section-head" }, [
        el("h2", { textContent: c.name }),
        el("p", { textContent: c.blurb }),
      ]),
      grid,
    ]);
    sections.push({ c, sec, list });
    for (const fx of list) {
      const img = el("img", {
        className: "preview3d",
        src: `assets/previews3d/${fx.id}.webp`,
        loading: "lazy",
        decoding: "async",
        alt: `${fx.name} 3D animated preview`,
        hidden: tileMode === "2d",
      });
      const cv = el("canvas", {
        className: "preview2d",
        ariaLabel: fx.name,
        hidden: tileMode !== "2d",
      });
      const b = fx.mod.act ? actBounds(fx.mod) : null, [fw, fh] = b ? [b.x1 - b.x0, b.y1 - b.y0] : fx.meta.size;
      const numLabel = `#${String(fx.num).padStart(3, "0")}`;
      const fig = el("figure", {
        className: isScreen(fx) ? "tile big screen" : fw > 200 || fh > 170 || (b && (fw > 130 || fx.mod.act.target || fx.mod.act.targets)) ? "tile big" : "tile",
        tabIndex: 0,
      }, [
        el("div", { className: "stage" }, [img, cv]),
        el("figcaption", {}, [
          el("span", { className: "fx-title" }, [
            el("span", { className: "fx-num", textContent: numLabel }),
            el("b", { textContent: fx.name }),
          ]),
          el("small", { textContent: fx.meta.loop ? "loop" : `${+fx.meta.duration.toFixed(2)}s` }),
        ]),
      ]);
      const t = { fx, fig, img, cv, player: null, visible: false, hover: false, fallback2d: false };
      img.addEventListener("error", () => {
        if (t.fallback2d) return;
        t.fallback2d = true;
        fallback2dCount++;
        applyTileVisual(t, false);
        syncLoop();
      });
      fig.addEventListener("click", () => openDetail(fx));
      fig.addEventListener("keydown", (e) => (e.key === "Enter" || e.key === " ") && (e.preventDefault(), openDetail(fx)));
      fig.addEventListener("pointerenter", () => { t.hover = true; if (reduced) syncLoop(); });
      fig.addEventListener("pointerleave", () => { t.hover = false; if (reduced) syncLoop(); });
      grid.append(fig);
      tiles.push(t);
      tileByFig.set(fig, t);
      tileByFx.set(fx, t);
    }
    main.append(sec);
  }
  const io = new IntersectionObserver((entries) => {
    for (const e of entries) {
      const t = tileByFig.get(e.target);
      if (!t) continue;
      t.visible = e.isIntersecting;
      updateTileActive(t, true);
    }
    flushImageRendering();
    syncLoop();
  }, { rootMargin: "200px" });
  tiles.forEach((t) => io.observe(t.fig));
}

// ---- filters
const state = { cat: "all", q: "" };
function chips() {
  const box = $("#chips");
  const mk = (id, label, n) => {
    const b = el("button", { className: "chip", type: "button" }, [label, el("span", { textContent: n })]);
    b.dataset.cat = id;
    b.addEventListener("click", () => setCat(id));
    box.append(b);
  };
  mk("all", "all", FX.length);
  for (const s of sections) mk(s.c.id, s.c.name, s.list.length);
}
function setCat(id, fromHash = false) {
  state.cat = sections.some((s) => s.c.id === id) ? id : "all";
  document.querySelectorAll(".chip").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.cat === state.cat)));
  if (!fromHash) history.replaceState(null, "", state.cat === "all" ? location.pathname : "#" + state.cat);
  filter();
  if (!fromHash) {
    const bar = $(".bar");
    const top = bar ? Math.max(0, bar.getBoundingClientRect().top + window.scrollY - 8) : 0;
    window.scrollTo({ top: state.cat === "all" ? 0 : top });
  }
}
function filter() {
  const q = state.q.trim().toLowerCase();
  let shown = 0;
  for (const s of sections) {
    let any = false;
    for (const fx of s.list) {
      const t = tileByFx.get(fx);
      const hit = (state.cat === "all" || state.cat === s.c.id) && (!q || [fx.id, `#${fx.num}`, `#${String(fx.num).padStart(3, "0")}`, fx.name, fx.meta.desc, ...fx.meta.tags].join(" ").toLowerCase().includes(q));
      t.fig.hidden = !hit;
      updateTileActive(t, true);
      any ||= hit;
      shown += hit;
    }
    s.sec.hidden = !any;
  }
  $("#none").hidden = shown > 0;
  flushImageRendering();
  syncLoop();
}

// ---- detail modal & 3-engine bridge (godot3d / godot2d / canvas)
let detail = null, godot3dOk = null, godot2dOk = null, last3dFxId = "";
const stage2d = {
  zoom: 1, zoomGoal: 1,
  panX: 0, panY: 0, panXGoal: 0, panYGoal: 0,
  vx: 0, vy: 0,
  pointers: new Map(),
  panning: false, moved: false,
  downX: 0, downY: 0, downMs: 0,
  lastClickMs: 0, lastClickX: 0, lastClickY: 0,
  pinchDist: 0, pinchMidX: 0, pinchMidY: 0,
  hoverPx: -1, hoverPy: -1, hoverIn: false,
  ripples: [],
  toast: "", toastUntil: 0,
  spaceHeld: false,
};
const stage3d = {
  camPreset: "default",
  turntable: false,
  castMode: false,
  t: 0,
  dur: 1,
  hitTime: -1,
  progress: 0,
  scrubbing: false,
  lastValText: "",
  sentSeq: 0,
};

function syncSliderVars(slider) {
  if (!slider) return;
  slider.style.setProperty("--attr-min", slider.min || "0");
  slider.style.setProperty("--attr-max", slider.max || "1000");
  slider.style.setProperty("--control-value", slider.value || "0");
}

function setPlayButtonsState(playing) {
  const b1 = $("#d-play"), b2 = $("#d-t-play");
  if (b1) {
    b1.setAttribute("aria-pressed", String(playing));
    b1.textContent = playing ? "pause" : "play";
  }
  if (b2) {
    b2.setAttribute("aria-pressed", String(playing));
    b2.textContent = playing ? "❚❚" : "▶";
    b2.setAttribute("aria-label", playing ? "Pause" : "Play");
  }
}

function updateTimelineUI(tSec, durSec, fps = 30) {
  const scrub = $("#d-scrub"), tc = $("#d-timecode");
  if (!scrub || !tc) return;
  const safeDur = Math.max(0.05, durSec || 1);
  const clamped = Math.max(0, Math.min(safeDur, tSec || 0));
  const prog = clamped / safeDur;
  const totalF = Math.max(1, Math.round(safeDur * fps));
  const curF = Math.min(totalF, Math.round(clamped * fps));
  if (!stage3d.scrubbing) {
    scrub.value = String(Math.round(prog * 1000));
    syncSliderVars(scrub);
  }
  const vt = `Frame ${curF} of ${totalF}, ${clamped.toFixed(2)} seconds`;
  if (stage3d.lastValText !== vt) {
    stage3d.lastValText = vt;
    scrub.setAttribute("aria-valuetext", vt);
  }
  tc.textContent = `F ${String(curF).padStart(2, "0")}/${String(totalF).padStart(2, "0")} · ${clamped.toFixed(2)}s`;
}

function renderScrubMarkers(fx, engine) {
  const box = $("#d-scrub-markers");
  if (!box || !fx) return;
  box.replaceChildren();
  const marks = [];
  if (engine === "godot3d") {
    if (stage3d.hitTime > 0 && stage3d.dur > 0) {
      marks.push(Math.max(0.02, Math.min(0.98, stage3d.hitTime / stage3d.dur)));
    }
  } else if (detail && detail.acted && fx.mod.act?.hits?.length) {
    const lead = -detail.tStart;
    for (const h of fx.mod.act.hits) {
      const p = (lead + h.t) / detail.totalDur;
      if (p > 0.01 && p < 0.99) marks.push(p);
    }
  }
  for (const p of marks) {
    const m = el("span", { className: "scrub-mark" });
    m.style.left = `${(p * 100).toFixed(2)}%`;
    box.append(m);
  }
}

function clampStage2dPan(stageRect, panX, panY, zoom) {
  const w = stageRect.width, h = stageRect.height;
  if (zoom <= 1.001) return [0, 0];
  const minX = w - w * zoom, minY = h - h * zoom;
  return [Math.max(minX, Math.min(0, panX)), Math.max(minY, Math.min(0, panY))];
}

function resetStage2dView(snap = false) {
  stage2d.zoomGoal = 1;
  stage2d.panXGoal = 0;
  stage2d.panYGoal = 0;
  stage2d.vx = 0;
  stage2d.vy = 0;
  if (snap) {
    stage2d.zoom = 1;
    stage2d.panX = 0;
    stage2d.panY = 0;
    applyStage2dTransform();
  }
  updateStage2dCursorAndHud();
}

function applyStage2dTransform() {
  const vp = $("#d-viewport");
  if (!vp) return;
  if (Math.abs(stage2d.zoom - 1) < 0.002 && Math.abs(stage2d.panX) < 0.25 && Math.abs(stage2d.panY) < 0.25) {
    vp.style.transform = "";
  } else {
    vp.style.transform = `translate3d(${stage2d.panX.toFixed(2)}px, ${stage2d.panY.toFixed(2)}px, 0) scale(${stage2d.zoom.toFixed(4)})`;
  }
  const zb = $("#d-zoom-reset");
  if (zb) zb.textContent = `${stage2d.zoom.toFixed(1)}×`;
}

function clientToCanvasPx(clientX, clientY) {
  const stage = $("#d-stage");
  if (!stage || !detail) return null;
  const r = stage.getBoundingClientRect();
  if (r.width <= 0 || r.height <= 0) return null;
  const sx = (clientX - r.left - stage2d.panX) / stage2d.zoom;
  const sy = (clientY - r.top - stage2d.panY) / stage2d.zoom;
  const px = (sx / r.width) * detail.W;
  const py = (sy / r.height) * detail.H;
  return { px, py, sx, sy, rect: r };
}

function zoomStage2dAt(factor, clientX, clientY) {
  const stage = $("#d-stage");
  if (!stage || !detail) return;
  const r = stage.getBoundingClientRect();
  const ax = clientX !== undefined ? (clientX - r.left) : r.width * 0.5;
  const ay = clientY !== undefined ? (clientY - r.top) : r.height * 0.5;
  const prevZ = stage2d.zoomGoal;
  const nextZ = Math.max(1, Math.min(12, prevZ * factor));
  const worldX = (ax - stage2d.panXGoal) / prevZ;
  const worldY = (ay - stage2d.panYGoal) / prevZ;
  const rawX = ax - worldX * nextZ;
  const rawY = ay - worldY * nextZ;
  const [cx, cy] = clampStage2dPan(r, rawX, rawY, nextZ);
  stage2d.zoomGoal = nextZ;
  stage2d.panXGoal = cx;
  stage2d.panYGoal = cy;
  stage2d.vx = 0;
  stage2d.vy = 0;
  syncLoop();
}

function sampleStage2dColor(px, py) {
  if (!detail?.img?.data) return null;
  const ix = Math.floor(px), iy = Math.floor(py);
  if (ix < 0 || iy < 0 || ix >= detail.W || iy >= detail.H) return null;
  const idx = (iy * detail.W + ix) * 4;
  const d = detail.img.data;
  const r = d[idx], g = d[idx + 1], b = d[idx + 2], a = d[idx + 3];
  const hex = "#" + [r, g, b].map((v) => v.toString(16).padStart(2, "0")).join("").toUpperCase();
  return { ix, iy, r, g, b, a, hex };
}

function updateStage2dCursorAndHud() {
  const stage = $("#d-stage"), hud = $("#d-hud-readout"), clrBtn = $("#d-clear-casts");
  if (!stage || !hud) return;
  const is2d = detail && detail.engine === "canvas";
  stage.classList.toggle("is-2d-panning", is2d && stage2d.panning);
  stage.classList.toggle("is-2d-pan", is2d && !stage2d.panning && (stage2d.spaceHeld || (stage2d.zoom > 1.05 && !prefs.inspect2d && !prefs.cast2d)));
  stage.classList.toggle("is-2d-inspect", is2d && !stage2d.panning && !stage2d.spaceHeld && prefs.inspect2d);
  stage.classList.toggle("is-2d-cast", is2d && !stage2d.panning && !stage2d.spaceHeld && !prefs.inspect2d && prefs.cast2d);

  if (clrBtn) clrBtn.hidden = !(is2d && detail.extras.length > 0);
  if (!is2d) {
    hud.hidden = true;
    return;
  }
  const now = performance.now();
  const hasToast = stage2d.toast && now < stage2d.toastUntil;
  const showHud = hasToast || stage2d.zoom > 1.03 || prefs.inspect2d || detail.extras.length > 0;
  hud.hidden = !showHud;
  if (!showHud) return;
  if (hasToast) {
    hud.textContent = stage2d.toast;
    return;
  }
  const parts = [];
  if (stage2d.zoom > 1.03) parts.push(`${stage2d.zoom.toFixed(1)}×`);
  if (prefs.inspect2d && stage2d.hoverIn) {
    const c = sampleStage2dColor(stage2d.hoverPx, stage2d.hoverPy);
    if (c) {
      const sw = el("span", { className: "hud-swatch" });
      sw.style.background = c.hex;
      hud.replaceChildren(sw, document.createTextNode(`(${c.ix}, ${c.iy}) ${c.hex}${parts.length ? " · " + parts.join(" · ") : ""}`));
      return;
    }
  }
  if (detail.extras.length > 0) parts.push(`${detail.extras.length} burst${detail.extras.length > 1 ? "s" : ""}`);
  hud.textContent = parts.join(" · ");
}

function drawStage2dOverlay() {
  const ov = $("#big-overlay"), stage = $("#d-stage");
  if (!ov || !stage) return;
  const ctx = ov.getContext("2d");
  if (!ctx) return;
  if (!detail || detail.engine !== "canvas") {
    if (ov.width && ov.height) ctx.clearRect(0, 0, ov.width, ov.height);
    return;
  }
  const needGrid = prefs.grid2d;
  const needInspect = prefs.inspect2d && stage2d.hoverIn;
  const needRipples = stage2d.ripples.length > 0;
  if (!needGrid && !needInspect && !needRipples) {
    if (ov.width && ov.height) ctx.clearRect(0, 0, ov.width, ov.height);
    return;
  }
  const dpr = window.devicePixelRatio || 1;
  const r = stage.getBoundingClientRect();
  const cw = Math.max(1, Math.round(r.width * dpr));
  const ch = Math.max(1, Math.round(r.height * dpr));
  if (ov.width !== cw || ov.height !== ch) {
    ov.width = cw;
    ov.height = ch;
  }
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  ctx.clearRect(0, 0, r.width, r.height);

  const scaleX = (r.width * stage2d.zoom) / detail.W;
  const scaleY = (r.height * stage2d.zoom) / detail.H;
  const ox = stage2d.panX;
  const oy = stage2d.panY;

  if (needGrid) {
    if (scaleX >= 3.2 && scaleY >= 3.2) {
      ctx.strokeStyle = "rgba(231, 200, 126, 0.14)";
      ctx.lineWidth = 1;
      ctx.beginPath();
      const x0 = Math.max(0, Math.floor(-ox / scaleX));
      const x1 = Math.min(detail.W, Math.ceil((r.width - ox) / scaleX));
      for (let x = x0; x <= x1; x++) {
        const sx = Math.round(ox + x * scaleX) + 0.5;
        ctx.moveTo(sx, 0);
        ctx.lineTo(sx, r.height);
      }
      const y0 = Math.max(0, Math.floor(-oy / scaleY));
      const y1 = Math.min(detail.H, Math.ceil((r.height - oy) / scaleY));
      for (let y = y0; y <= y1; y++) {
        const sy = Math.round(oy + y * scaleY) + 0.5;
        ctx.moveTo(0, sy);
        ctx.lineTo(r.width, sy);
      }
      ctx.stroke();
    }
    // Origin crosshair
    const cx = ox + detail.x * scaleX;
    const cy = oy + detail.y * scaleY;
    ctx.strokeStyle = "rgba(231, 200, 126, 0.62)";
    ctx.lineWidth = 1;
    ctx.setLineDash([4, 4]);
    ctx.beginPath();
    ctx.moveTo(cx, 0);
    ctx.lineTo(cx, r.height);
    ctx.moveTo(0, cy);
    ctx.lineTo(r.width, cy);
    ctx.stroke();
    ctx.setLineDash([]);
  }

  if (needInspect) {
    const ix = Math.floor(stage2d.hoverPx);
    const iy = Math.floor(stage2d.hoverPy);
    if (ix >= 0 && iy >= 0 && ix < detail.W && iy < detail.H) {
      const rx = ox + ix * scaleX;
      const ry = oy + iy * scaleY;
      ctx.strokeStyle = "#f7f1e3";
      ctx.lineWidth = 1.5;
      ctx.strokeRect(rx + 0.5, ry + 0.5, Math.max(2, scaleX - 1), Math.max(2, scaleY - 1));
    }
  }

  if (needRipples) {
    const now = performance.now();
    for (let i = stage2d.ripples.length - 1; i >= 0; i--) {
      const rp = stage2d.ripples[i];
      const u = (now - rp.t0) / 360;
      if (u >= 1) {
        stage2d.ripples.splice(i, 1);
        continue;
      }
      const sx = ox + rp.px * scaleX;
      const sy = oy + rp.py * scaleY;
      const rad = 5 + u * 26;
      ctx.strokeStyle = `rgba(231, 200, 126, ${(1 - u) * 0.85})`;
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.arc(sx, sy, rad, 0, Math.PI * 2);
      ctx.stroke();
    }
  }
}

function stepStage2dPhysics(dt) {
  if (!detail || detail.engine !== "canvas") return false;
  let moving = false;
  const stage = $("#d-stage");
  const r = stage ? stage.getBoundingClientRect() : null;
  if (!stage2d.panning && stage2d.pointers.size === 0 && (Math.abs(stage2d.vx) > 0.5 || Math.abs(stage2d.vy) > 0.5)) {
    stage2d.panXGoal += stage2d.vx * dt;
    stage2d.panYGoal += stage2d.vy * dt;
    const decay = Math.exp(-dt * 8.5);
    stage2d.vx *= decay;
    stage2d.vy *= decay;
    if (r) {
      const [cx, cy] = clampStage2dPan(r, stage2d.panXGoal, stage2d.panYGoal, stage2d.zoomGoal);
      stage2d.panXGoal = cx;
      stage2d.panYGoal = cy;
    }
    moving = true;
  }
  const alpha = 1 - Math.exp(-dt * 18);
  const dz = Math.abs(stage2d.zoomGoal - stage2d.zoom);
  const dx = Math.abs(stage2d.panXGoal - stage2d.panX);
  const dy = Math.abs(stage2d.panYGoal - stage2d.panY);
  if (dz > 0.001 || dx > 0.1 || dy > 0.1) {
    stage2d.zoom += (stage2d.zoomGoal - stage2d.zoom) * alpha;
    stage2d.panX += (stage2d.panXGoal - stage2d.panX) * alpha;
    stage2d.panY += (stage2d.panYGoal - stage2d.panY) * alpha;
    applyStage2dTransform();
    moving = true;
  } else if (stage2d.zoom !== stage2d.zoomGoal || stage2d.panX !== stage2d.panXGoal || stage2d.panY !== stage2d.panYGoal) {
    stage2d.zoom = stage2d.zoomGoal;
    stage2d.panX = stage2d.panXGoal;
    stage2d.panY = stage2d.panYGoal;
    applyStage2dTransform();
  }
  if (stage2d.ripples.length > 0) moving = true;
  if (stage2d.toast && performance.now() < stage2d.toastUntil) moving = true;
  drawStage2dOverlay();
  updateStage2dCursorAndHud();
  return moving;
}

function getBrowsableList() {
  const visible = tiles.filter((t) => !t.fig.hidden).map((t) => t.fx);
  return visible.length ? visible : FX;
}

function navigateDetail(step) {
  if (!detail) return;
  const list = getBrowsableList();
  const idx = list.findIndex((f) => f.id === detail.fx.id);
  const nextIdx = (idx < 0 ? 0 : idx + step + list.length) % list.length;
  openDetail(list[nextIdx]);
}

function sync3dToolbarFromState(s) {
  if (!s || !detail || detail.engine !== "godot3d") return;
  if (typeof s.cmd_seq === "number" && s.cmd_seq < stage3d.sentSeq) return;
  if (s.id && s.id !== detail.fx.id) return;
  if (typeof s.dur === "number" && s.dur > 0) stage3d.dur = s.dur;
  if (typeof s.t === "number") stage3d.t = s.t;
  if (typeof s.hit_time === "number" && s.hit_time !== stage3d.hitTime) {
    stage3d.hitTime = s.hit_time;
    renderScrubMarkers(detail.fx, "godot3d");
  }
  if (typeof s.playing === "boolean" && s.playing !== detail.playing) {
    detail.playing = s.playing;
    setPlayButtonsState(detail.playing);
  }
  if (typeof s.cam_preset === "string") {
    stage3d.camPreset = s.cam_preset;
    document.querySelectorAll("[data-cam-preset]").forEach((b) => {
      const on = b.dataset.camPreset === stage3d.camPreset;
      b.setAttribute("aria-pressed", String(on));
      b.classList.toggle("is-on", on);
    });
  }
  if (typeof s.turntable === "boolean") {
    stage3d.turntable = s.turntable;
    const tb = $("#d-turntable");
    if (tb) { tb.setAttribute("aria-pressed", String(s.turntable)); tb.classList.toggle("is-on", s.turntable); }
  }
  if (typeof s.cast_mode === "boolean") {
    stage3d.castMode = s.cast_mode;
    const cb = $("#d-cast3d");
    if (cb) { cb.setAttribute("aria-pressed", String(s.cast_mode)); cb.classList.toggle("is-on", s.cast_mode); }
  }
  updateTimelineUI(stage3d.t, stage3d.dur, detail.fx.meta.fps || 30);
}

function attachGodot3dStateBridge() {
  const g3 = $("#d-godot3d"), w = g3?.contentWindow;
  if (!w) return;
  try {
    w.__pfx3dOnState = (s) => sync3dToolbarFromState(s);
    if (w.pixelfx3dState && (!w.pixelfx3dState.cmd_seq || w.pixelfx3dState.cmd_seq >= stage3d.sentSeq)) {
      sync3dToolbarFromState(w.pixelfx3dState);
    }
  } catch { /* iframe still initializing */ }
}

function defaultLangForEngine(engine) {
  if (engine === "godot3d") return "gd3d";
  if (engine === "godot2d") return "gd";
  return "js";
}

function showEngineNote(msg) {
  const note = $("#d-engine-note");
  if (!note) return;
  note.textContent = msg || "";
  note.hidden = !msg;
}

async function openDetail(fx) {
  const d = $("#detail");
  const big = $("#big"), screen = isScreen(fx);
  $("#d-stage").classList.toggle("screen", screen);
  detail = screen ? new Player(big, fx, 16 / 9, 1) : new Player(big, fx, 16 / 10, 1.6);
  detail.physics = prefs.physics;
  detail.actcam = prefs.actcam;
  const m = fx.meta;
  $("#d-name").textContent = m.name;
  $("#d-id").textContent = `#${String(fx.num).padStart(3, "0")} · ${fx.id}`;
  $("#d-desc").textContent = m.desc;
  const frames = Math.round(m.duration * m.fps) + (m.loop ? 0 : 1);
  $("#d-facts").replaceChildren(
    ...[
      ["kind", m.loop ? "loop" : "one-shot"],
      ["length", `${+m.duration.toFixed(2)} s, ${frames} frames at ${m.fps} fps`],
      ...(fx.mod.act ? [["acted", actFacts(fx.mod)]] : []),
      ["canvas", `${m.size[0]} × ${m.size[1]} px (2D) · 3D procedural`],
      ["tags", m.tags.join(", ")],
    ].flatMap(([k, v]) => [el("dt", { textContent: k }), el("dd", { textContent: v })]),
  );

  if (godot3dOk === null || godot2dOk === null) {
    [godot3dOk, godot2dOk] = await Promise.all([godot3dReady, godot2dReady]);
  }

  const engines = [
    { id: "godot3d", label: "godot 3d", ok: godot3dOk, hint: "Godot 3D WebGL2 Boss Arena is not exported on this host yet — run `npm run build:godot-web3d` to build `dist/gallery/godot3d/`." },
    { id: "godot2d", label: "godot 2d", ok: godot2dOk, hint: "Godot 2D Web export is not built on this host yet — run `npm run build:godot-web` to build `dist/gallery/godot/`." },
    { id: "canvas", label: "canvas 2d", ok: true, hint: "" },
  ];

  $("#d-engine").replaceChildren(...engines.map((eng) => {
    const b = el("button", { className: "btn", type: "button", textContent: eng.label });
    b.dataset.engine = eng.id;
    if (!eng.ok) {
      b.dataset.avail = "false";
      b.title = eng.hint;
    }
    b.addEventListener("click", () => {
      if (!eng.ok) {
        showEngineNote(eng.hint);
        return;
      }
      prefs.engine = eng.id;
      showEngineNote("");
      setEngine(eng.id);
    });
    return b;
  }));

  $("#d-bg").replaceChildren(...BACKDROPS.concat("none").map((b) => btn(b, () => { detail.setBg(b); syncGodot(); syncLoop(); }, b === m.bg, "bg")));
  $("#d-speed").replaceChildren(...[0.1, 0.25, 0.5, 1, 1.5].map((s) => btn(`${s}×`, () => { detail.speed = s; code(detail.fx); syncGodot(); syncLoop(); }, s === 1, "speed")));
  const pal = $("#d-pal");
  pal.replaceChildren(el("option", { value: "", textContent: "its own" }), ...Object.keys(PAL).map((k) => el("option", { value: k, textContent: k })));
  pal.value = "";
  $("#d-actor").setAttribute("aria-pressed", "true");
  $("#d-actor").classList.add("on");
  $("#d-physics").setAttribute("aria-pressed", String(detail.physics));
  $("#d-physics").classList.toggle("on", detail.physics);
  $("#d-actcam").setAttribute("aria-pressed", String(detail.actcam));
  $("#d-actcam").classList.toggle("on", detail.actcam);
  $("#d-flip").setAttribute("aria-pressed", "false");
  $("#d-flip").classList.remove("on");
  setPlayButtonsState(true);
  stage3d.t = 0;
  stage3d.dur = m.duration;
  stage3d.hitTime = -1;
  stage3d.camPreset = "default";
  resetStage2dView(true);
  $("#d-grid").setAttribute("aria-pressed", String(prefs.grid2d));
  $("#d-grid").classList.toggle("is-on", prefs.grid2d);
  $("#d-inspect").setAttribute("aria-pressed", String(prefs.inspect2d));
  $("#d-inspect").classList.toggle("is-on", prefs.inspect2d);
  $("#d-cast2d").setAttribute("aria-pressed", String(prefs.cast2d));
  $("#d-cast2d").classList.toggle("is-on", prefs.cast2d);
  $("#d-shortcuts").hidden = true;
  $("#d-help-btn").setAttribute("aria-pressed", "false");
  $("#d-sheet").replaceChildren();
  showEngineNote("");

  const pick = (prefs.engine && engines.find((e) => e.id === prefs.engine && e.ok)?.id)
    ?? (godot3dOk ? "godot3d" : godot2dOk ? "godot2d" : "canvas");
  setEngine(pick);
  document.body.classList.add("is-modal-open");
  if (!d.open) d.showModal();
  d.scrollTop = 0;
  syncLoop();
}

function buildGodot3dUrl(fx, { embed = false, physics = true, actcam = true } = {}) {
  const id = encodeURIComponent(fx.id).replace(/%2F/g, "/");
  const parts = [`n=${fx.num}`, `fx=${id}`];
  if (embed) parts.push("embed=1");
  if (!physics) parts.push("physics=0");
  if (!actcam) parts.push("actcam=0");
  return `godot3d/?${parts.join("&")}`;
}

function updateFullscreenHref() {
  if (!detail || detail.engine !== "godot3d") return;
  const fs = $("#d-fullscreen");
  if (!fs) return;
  fs.href = buildGodot3dUrl(detail.fx, { embed: false, physics: detail.physics, actcam: detail.actcam });
}

function setEngine(engine) {
  if (!detail) return;
  const g2 = $("#d-godot"), g3 = $("#d-godot3d");
  const is3d = engine === "godot3d", is2d = engine === "godot2d";
  detail.engine = engine;

  $("#d-engine").querySelectorAll(".btn").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.engine === engine)));

  // Stage visibility
  const vp = $("#d-viewport");
  if (vp) vp.hidden = is3d || is2d;
  $("#big").hidden = is3d || is2d;
  $("#big-overlay").hidden = is3d || is2d;
  g2.hidden = !is2d;
  g3.hidden = !is3d;
  const hint = $("#d-orbit-hint");
  if (hint) {
    hint.hidden = is2d;
    hint.classList.remove("is-subtle");
    hint.textContent = is3d
      ? "drag orbit · shift/right pan · wheel zoom · alt+click cast · dbl-click focus"
      : "click canvas to cast · wheel zoom · drag pan · dbl-click reset";
  }
  $("#d-tools-3d").hidden = !is3d;
  $("#d-tools-2d").hidden = is3d || is2d;
  $("#d-tools-g2").hidden = !is2d;
  const fs = $("#d-fullscreen");
  fs.hidden = !is3d;
  const shareBtn = $("#d-share");
  if (shareBtn) {
    shareBtn.hidden = !is3d;
    shareBtn.textContent = "share 3d link";
    shareBtn.classList.remove("is-copied");
  }
  if (is3d) updateFullscreenHref();
  renderScrubMarkers(detail.fx, engine);
  updateTimelineUI(is3d ? stage3d.t : detail.elapsed, is3d ? stage3d.dur : detail.totalDur, detail.fx.meta.fps || 30);
  updateStage2dCursorAndHud();
  drawStage2dOverlay();

  // Engine-appropriate controls
  $("#d-bg-row").hidden = is3d;
  $("#d-flip").hidden = is3d;
  const actorBtn = $("#d-actor");
  actorBtn.textContent = is3d ? "knights" : "character";
  actorBtn.hidden = is3d ? false : !detail.fx.meta.actor;
  actorBtn.setAttribute("aria-pressed", String(detail.actor));
  actorBtn.classList.toggle("on", detail.actor);

  const physBtn = $("#d-physics");
  physBtn.hidden = !is3d;
  physBtn.setAttribute("aria-pressed", String(detail.physics));
  physBtn.classList.toggle("on", detail.physics);

  const actCamBtn = $("#d-actcam");
  actCamBtn.hidden = !is3d;
  actCamBtn.setAttribute("aria-pressed", String(detail.actcam));
  actCamBtn.classList.toggle("on", detail.actcam);

  if (is3d) {
    // Keep the 2D iframe unloaded while in 3D mode
    g2.removeAttribute("src");
    delete g2.dataset.url;
    // Mount 3D WebGL2 Boss Arena once and reuse across all 244 effects via hot-swap bridge!
    if (g3.dataset.loaded !== "1") {
      g3.dataset.loaded = "1";
      g3.src = buildGodot3dUrl(detail.fx, { embed: true, physics: detail.physics, actcam: detail.actcam });
    }
    godot3dSend(true);
  } else {
    // Pause 3D engine while hidden without tearing down its WASM instance
    pauseGodot3d();
    if (is2d) {
      const url = `godot/?fx=${encodeURIComponent(detail.fx.id)}&once=1`;
      if (g2.dataset.url !== url) {
        g2.dataset.url = url;
        g2.src = url;
      }
      godot2dSend(true);
    } else {
      g2.removeAttribute("src");
      delete g2.dataset.url;
      detail.dirty = true;
    }
  }

  if (!prefs.langLocked) prefs.lang = defaultLangForEngine(engine);
  code(detail.fx);
  syncLoop();
}

function godot3dSend(restart = false, extra = null) {
  const g3 = $("#d-godot3d"), w = g3.contentWindow;
  if (!detail || detail.engine !== "godot3d" || g3.hidden || !w) return;
  last3dFxId = detail.fx.id;
  try {
    w.pixelfx3dCmd = {
      fx: detail.fx.id,
      playing: detail.playing,
      speed: detail.speed,
      seed: detail.opts.seed ?? 0,
      palette: detail.opts.palette ?? [],
      knights: detail.actor,
      physics: detail.physics,
      actcam: detail.actcam,
      restart: Boolean(restart),
      ...(extra || {}),
    };
    const nextSeq = (w.pixelfx3dCmdSeq || 0) + 1;
    w.pixelfx3dCmdSeq = nextSeq;
    stage3d.sentSeq = nextSeq;
  } catch { /* iframe still initializing */ }
  attachGodot3dStateBridge();
}

function pauseGodot3d() {
  const g3 = $("#d-godot3d");
  if (!g3 || g3.dataset.loaded !== "1" || !g3.contentWindow) return;
  try {
    const w = g3.contentWindow;
    w.pixelfx3dCmd = {
      fx: detail?.fx.id || last3dFxId || "melee/sword-slash",
      playing: false,
      speed: 1,
      seed: 0,
      palette: [],
      knights: detail?.actor ?? true,
      physics: detail?.physics ?? prefs.physics,
      actcam: detail?.actcam ?? prefs.actcam,
      restart: false,
    };
    w.pixelfx3dCmdSeq = (w.pixelfx3dCmdSeq || 0) + 1;
  } catch { /* ignore */ }
}

function godot2dSend(restart = false, extra = null) {
  const g2 = $("#d-godot"), w = g2.contentWindow;
  if (!detail || detail.engine !== "godot2d" || g2.hidden || !w) return;
  try {
    w.pixelfxCmd = {
      playing: detail.playing,
      speed: detail.speed,
      flip: detail.flip,
      seed: detail.opts.seed ?? 0,
      palette: detail.opts.palette ?? [],
      actor: detail.actor,
      bg: detail.bg,
      restart: Boolean(restart),
      ...(extra || {}),
    };
    w.pixelfxCmdSeq = (w.pixelfxCmdSeq || 0) + 1;
  } catch { /* iframe still initializing */ }
}

function syncGodot(restart = false, extra = null) {
  if (!detail) return;
  if (detail.engine === "godot3d") godot3dSend(restart, extra);
  else if (detail.engine === "godot2d") godot2dSend(restart, extra);
}

// what the body does around the effect, in a line: the wind-up, the freeze, the recovery
function actFacts(mod) {
  const k = mod.act.poses, lead = Math.max(0, -k[0][0]), end = k[k.length - 1][0] - mod.meta.duration, hits = (mod.act.hits ?? []).filter((h) => h.stop);
  const parts = [];
  if (lead > 0) parts.push(`${lead.toFixed(2)} s wind-up`);
  if (hits.length) parts.push(`${hits.length === 1 ? `${Math.round(hits[0].stop * 1000)} ms freeze` : `${hits.length} freezes`} at ${hits[0].t.toFixed(2)} s`);
  if (!mod.meta.loop && end > 0.02) parts.push(`${end.toFixed(2)} s recovery`);
  return parts.join(", ") || "the body moves with it";
}

function btn(label, fn, on, group) {
  const b = el("button", { className: "btn", type: "button", textContent: label });
  b.setAttribute("aria-pressed", String(!!on));
  b.addEventListener("click", () => {
    if (group) b.parentElement.querySelectorAll(".btn").forEach((x) => x.setAttribute("aria-pressed", String(x === b)));
    fn();
  });
  return b;
}

function code(fx) {
  const lang = prefs.lang || defaultLangForEngine(detail?.engine || "godot3d");
  $("#d-gd3d").setAttribute("aria-pressed", String(lang === "gd3d"));
  $("#d-gd").setAttribute("aria-pressed", String(lang === "gd"));
  $("#d-js").setAttribute("aria-pressed", String(lang === "js"));
  if (lang === "gd3d") {
    $("#d-code").textContent = gd3dSnippet(fx);
    $("#d-src").href = `${REPO}/blob/main/godot/addons/pixelfx3d/fx/${fx.id}.gd`;
  } else if (lang === "gd") {
    $("#d-code").textContent = gdSnippet(fx);
    $("#d-src").href = `${REPO}/blob/main/godot/addons/pixelfx/fx/${fx.id}.gd`;
  } else {
    $("#d-code").textContent = jsSnippet(fx);
    $("#d-src").href = `${REPO}/blob/main/src/fx/${fx.id}.js`;
  }
}

function gd3dSnippet(fx) {
  const opts = detail.opts;
  const lines = [
    `# godot/addons/pixelfx3d, 3D Elden Ring-style VFX`,
    `var fx := Pixelfx3DPlayer.new()`,
    `fx.effect_id = "${fx.id}"`,
    `fx.fx_scale = 1.0`,
  ];
  if (detail.speed !== 1) lines.push(`fx.speed_scale = ${detail.speed}`);
  if (opts.seed) lines.push(`fx.fx_seed = ${opts.seed}`);
  if (opts.palette) lines.push(`fx.palette = PackedStringArray(${JSON.stringify(opts.palette).replace(/,/g, ", ")})`);
  lines.push(`add_child(fx)`);
  if (!fx.meta.loop) lines.push(`fx.finished.connect(fx.queue_free)`);
  return lines.join("\n");
}

function gdSnippet(fx) {
  const acted = !!fx.mod.act, opts = detail.opts;
  const lines = [
    `# godot/addons/pixelfx, the 2D GDScript port`,
    `var fx := ${acted ? "PixelfxActPlayer" : "PixelfxPlayer"}.new()`,
    `fx.effect_id = "${fx.id}"`,
    `fx.position = Vector2(160, 120)`,
    `fx.pixel_scale = 2`,
  ];
  if (opts.palette) lines.push(`fx.palette = PackedStringArray(${JSON.stringify(opts.palette).replace(/,/g, ", ")})`);
  if (opts.seed) lines.push(`fx.fx_seed = ${opts.seed}`);
  if (detail.flip) lines.push(`fx.flip = true`);
  lines.push(`add_child(fx)`);
  if (acted) lines.push(`# the body and the target come with it; fx.finished fires at the end`);
  return lines.join("\n");
}

function jsSnippet(fx) {
  const v = fx.id.split("/")[1].replace(/-(\w)/g, (_, c) => c.toUpperCase());
  const opts = { x: 160, y: 120, ...(detail.opts.palette ? { palette: "[…]" } : {}), ...(detail.flip ? { flip: true } : {}) };
  const acted = !!fx.mod.act, make = acted ? "createAct" : "createFx";
  return [
    `import { createFrame, ${make}, composite } from "pixelfx";`,
    `import * as ${v} from "pixelfx/fx/${fx.id}";`,
    ``,
    `const frame = createFrame(320, 180);`,
    `const fx = ${make}(${v}, ${JSON.stringify(opts).replace(/"\[…\]"/, "[…]").replace(/"(\w+)":/g, "$1: ").replace(/,/g, ", ")});`,
    ``,
    `// every tick`,
    `fx.update(dt);`,
    `fx.draw(frame);          // color + light buffers`,
    `composite(frame, imageData.data, null);`,
    ...(acted ? [``, `// your own character? read the timing: ${v}.act (poses, hits, freezes)`] : []),
  ].join("\n");
}

function sheet() {
  const fx = detail.fx, m = fx.meta, [w, h] = m.size, n = Math.max(1, Math.round(m.duration * m.fps) + (m.loop ? 0 : 1));
  const cols = Math.min(n, Math.max(1, Math.ceil(Math.sqrt((n * h) / w)))), rows = Math.ceil(n / cols);
  const cv = el("canvas", { width: cols * w, height: rows * h }), ctx = cv.getContext("2d");
  const frame = createFrame(w, h), img = ctx.createImageData(w, h);
  const inst = createFx(fx.mod, { x: m.origin[0], y: m.origin[1], ...detail.opts, flip: detail.flip });
  for (let i = 0; i < n; i++) {
    if (i) inst.update(1 / m.fps);
    inst.draw(clearFrame(frame));
    composite(frame, img.data, null);
    ctx.putImageData(img, (i % cols) * w, Math.floor(i / cols) * h);
  }
  const k = Math.max(1, Math.min(4, Math.floor(1100 / (cols * w))));
  const pic = el("img", { src: cv.toDataURL("image/png"), alt: `${m.name} sprite sheet`, width: cols * w * k, height: rows * h * k });
  $("#d-sheet").replaceChildren(pic, el("p", { textContent: `${n} frames of ${w} × ${h} px, ${cols} across, ${m.fps} fps, ${m.loop ? "loops" : "plays once"}. Save the image, or run: node tools/render.mjs ${fx.id} --sheet` }));
}

function wireDetail() {
  const d = $("#detail");
  $("#d-close").addEventListener("click", () => d.close());
  d.addEventListener("close", () => {
    if (d.open) return;
    document.body.classList.remove("is-modal-open");
    // Pause 3D WebGL2 Boss Arena while keeping its WASM instance warm for instant reopening
    pauseGodot3d();
    const g2 = $("#d-godot");
    g2.removeAttribute("src");
    g2.hidden = true;
    delete g2.dataset.url;
    $("#d-godot3d").hidden = true;
    stage2d.pointers.clear();
    stage2d.panning = false;
    stage2d.spaceHeld = false;
    stage2d.ripples.length = 0;
    stage3d.scrubbing = false;
    $("#d-sheet-wrap")?.classList.remove("is-expanded");
    $("#d-expand")?.setAttribute("aria-pressed", "false");
    detail = null;
    syncLoop();
  });
  // Mandatory light-dismiss fallback for browsers without native dialog closedBy (e.g. Safari)
  if (!("closedBy" in HTMLDialogElement.prototype)) {
    d.addEventListener("click", (e) => {
      if (e.target !== d) return;
      const sheet = $("#d-sheet-wrap");
      if (sheet) {
        const rect = sheet.getBoundingClientRect();
        const inside = rect.top <= e.clientY && e.clientY <= rect.bottom && rect.left <= e.clientX && e.clientX <= rect.right;
        if (inside) return;
      }
      d.close();
    });
  }
  $("#d-godot").addEventListener("load", () => godot2dSend(true));
  $("#d-godot3d").addEventListener("load", () => {
    attachGodot3dStateBridge();
    godot3dSend(true);
  });

  const togglePlay = () => {
    if (!detail) return;
    detail.playing = !detail.playing;
    setPlayButtonsState(detail.playing);
    syncGodot();
    syncLoop();
  };
  const stepFrames = (delta) => {
    if (!detail) return;
    detail.playing = false;
    setPlayButtonsState(false);
    const fps = detail.fx.meta.fps || 30;
    if (detail.engine === "godot3d") {
      godot3dSend(false, { step_frames: delta });
      return;
    }
    if (detail.engine === "godot2d") {
      godot2dSend(false, { step_frames: delta });
      return;
    }
    const nextT = detail.fx.meta.loop
      ? ((detail.elapsed + delta / fps) % detail.totalDur + detail.totalDur) % detail.totalDur
      : Math.max(0, Math.min(detail.totalDur, detail.elapsed + delta / fps));
    detail.seek(nextT);
    updateTimelineUI(detail.elapsed, detail.totalDur, fps);
    syncLoop();
  };

  $("#d-play").addEventListener("click", togglePlay);
  $("#d-t-play").addEventListener("click", togglePlay);
  $("#d-step-prev").addEventListener("click", () => stepFrames(-1));
  $("#d-step-next").addEventListener("click", () => stepFrames(1));
  $("#d-prev").addEventListener("click", () => navigateDetail(-1));
  $("#d-next").addEventListener("click", () => navigateDetail(1));
  $("#d-expand").addEventListener("click", (e) => {
    const sheet = $("#d-sheet-wrap");
    if (!sheet) return;
    const on = !sheet.classList.contains("is-expanded");
    sheet.classList.toggle("is-expanded", on);
    e.currentTarget.setAttribute("aria-pressed", String(on));
    drawStage2dOverlay();
  });
  const setHelpOpen = (open) => {
    const pop = $("#d-shortcuts"), hb = $("#d-help-btn");
    if (!pop || !hb) return;
    pop.hidden = !open;
    hb.setAttribute("aria-pressed", String(open));
  };
  $("#d-help-btn").addEventListener("click", () => setHelpOpen($("#d-shortcuts").hidden));
  $("#d-help-close").addEventListener("click", () => setHelpOpen(false));

  // Native accessible timeline scrubber
  const scrub = $("#d-scrub");
  const handleScrub = () => {
    if (!detail) return;
    syncSliderVars(scrub);
    const norm = Number(scrub.value) / 1000;
    detail.playing = false;
    setPlayButtonsState(false);
    const fps = detail.fx.meta.fps || 30;
    if (detail.engine === "godot3d") {
      stage3d.t = norm * stage3d.dur;
      updateTimelineUI(stage3d.t, stage3d.dur, fps);
      godot3dSend(false, { seek_norm: norm });
    } else if (detail.engine === "godot2d") {
      const tSec = norm * detail.totalDur;
      updateTimelineUI(tSec, detail.totalDur, fps);
      godot2dSend(false, { seek: tSec });
    } else {
      detail.seek(norm * detail.totalDur);
      updateTimelineUI(detail.elapsed, detail.totalDur, fps);
      syncLoop();
    }
  };
  scrub.addEventListener("pointerdown", () => { stage3d.scrubbing = true; });
  scrub.addEventListener("pointerup", () => { stage3d.scrubbing = false; });
  scrub.addEventListener("change", () => { stage3d.scrubbing = false; });
  scrub.addEventListener("input", handleScrub);

  // 3D Stage Toolbar controls
  document.querySelectorAll("[data-cam-preset]").forEach((b) => {
    b.addEventListener("click", () => {
      if (!detail || detail.engine !== "godot3d") return;
      const p = b.dataset.camPreset;
      stage3d.camPreset = p;
      document.querySelectorAll("[data-cam-preset]").forEach((x) => {
        const on = x === b;
        x.setAttribute("aria-pressed", String(on));
        x.classList.toggle("is-on", on);
      });
      godot3dSend(false, { cam_preset: p });
    });
  });
  $("#d-turntable").addEventListener("click", (e) => {
    if (!detail || detail.engine !== "godot3d") return;
    stage3d.turntable = !stage3d.turntable;
    e.currentTarget.setAttribute("aria-pressed", String(stage3d.turntable));
    e.currentTarget.classList.toggle("is-on", stage3d.turntable);
    godot3dSend(false, { turntable: stage3d.turntable });
  });
  $("#d-cast3d").addEventListener("click", (e) => {
    if (!detail || detail.engine !== "godot3d") return;
    stage3d.castMode = !stage3d.castMode;
    e.currentTarget.setAttribute("aria-pressed", String(stage3d.castMode));
    e.currentTarget.classList.toggle("is-on", stage3d.castMode);
    godot3dSend(false, { cast_mode: stage3d.castMode });
  });

  // 2D Stage Toolbar controls
  $("#d-zoom-in").addEventListener("click", () => zoomStage2dAt(1.35));
  $("#d-zoom-out").addEventListener("click", () => zoomStage2dAt(1 / 1.35));
  $("#d-zoom-reset").addEventListener("click", () => { resetStage2dView(false); syncLoop(); });
  $("#d-grid").addEventListener("click", (e) => {
    prefs.grid2d = !prefs.grid2d;
    e.currentTarget.setAttribute("aria-pressed", String(prefs.grid2d));
    e.currentTarget.classList.toggle("is-on", prefs.grid2d);
    drawStage2dOverlay();
  });
  $("#d-inspect").addEventListener("click", (e) => {
    prefs.inspect2d = !prefs.inspect2d;
    e.currentTarget.setAttribute("aria-pressed", String(prefs.inspect2d));
    e.currentTarget.classList.toggle("is-on", prefs.inspect2d);
    updateStage2dCursorAndHud();
    drawStage2dOverlay();
  });
  $("#d-cast2d").addEventListener("click", (e) => {
    prefs.cast2d = !prefs.cast2d;
    e.currentTarget.setAttribute("aria-pressed", String(prefs.cast2d));
    e.currentTarget.classList.toggle("is-on", prefs.cast2d);
    updateStage2dCursorAndHud();
  });
  $("#d-clear-casts").addEventListener("click", () => {
    if (!detail) return;
    detail.clearExtras();
    updateStage2dCursorAndHud();
    syncLoop();
  });

  // Direct 2D Canvas Pointer / Wheel / Pinch / Click-to-Cast / Eyedropper engine
  const stage = $("#d-stage");
  stage.addEventListener("wheel", (e) => {
    if (!detail || detail.engine !== "canvas") return;
    e.preventDefault();
    const hint = $("#d-orbit-hint");
    if (hint) hint.classList.add("is-subtle");
    const factor = Math.exp(-e.deltaY * 0.0022);
    zoomStage2dAt(factor, e.clientX, e.clientY);
  }, { passive: false });

  stage.addEventListener("pointerdown", (e) => {
    if (!detail || detail.engine !== "canvas") return;
    if (e.target.closest("button, a, .shortcuts-pop")) return;
    stage.setPointerCapture(e.pointerId);
    stage2d.pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    stage2d.vx = 0;
    stage2d.vy = 0;
    if (stage2d.pointers.size === 1) {
      stage2d.downX = e.clientX;
      stage2d.downY = e.clientY;
      stage2d.downMs = performance.now();
      stage2d.moved = false;
      stage2d.panning = e.button === 1 || e.button === 2 || stage2d.spaceHeld || (stage2d.zoom > 1.03 && !prefs.inspect2d);
      updateStage2dCursorAndHud();
    } else if (stage2d.pointers.size === 2) {
      const pts = Array.from(stage2d.pointers.values());
      stage2d.pinchDist = Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
      stage2d.pinchMidX = (pts[0].x + pts[1].x) * 0.5;
      stage2d.pinchMidY = (pts[0].y + pts[1].y) * 0.5;
      stage2d.moved = true;
      stage2d.panning = true;
    }
  });

  stage.addEventListener("pointermove", (e) => {
    if (!detail || detail.engine !== "canvas") return;
    const hit = clientToCanvasPx(e.clientX, e.clientY);
    if (hit) {
      stage2d.hoverPx = hit.px;
      stage2d.hoverPy = hit.py;
      stage2d.hoverIn = true;
    }
    if (stage2d.pointers.has(e.pointerId)) {
      const prev = stage2d.pointers.get(e.pointerId);
      const dx = e.clientX - prev.x;
      const dy = e.clientY - prev.y;
      stage2d.pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
      if (stage2d.pointers.size === 1) {
        if (Math.hypot(e.clientX - stage2d.downX, e.clientY - stage2d.downY) > 6) {
          stage2d.moved = true;
        }
        if (stage2d.panning && stage2d.zoomGoal > 1.01) {
          const r = stage.getBoundingClientRect();
          const [cx, cy] = clampStage2dPan(r, stage2d.panXGoal + dx, stage2d.panYGoal + dy, stage2d.zoomGoal);
          stage2d.panXGoal = cx;
          stage2d.panYGoal = cy;
          stage2d.vx = dx * 28;
          stage2d.vy = dy * 28;
          syncLoop();
        }
      } else if (stage2d.pointers.size >= 2) {
        const pts = Array.from(stage2d.pointers.values());
        const dist = Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
        const midX = (pts[0].x + pts[1].x) * 0.5;
        const midY = (pts[0].y + pts[1].y) * 0.5;
        if (stage2d.pinchDist > 8 && dist > 8) {
          zoomStage2dAt(dist / stage2d.pinchDist, midX, midY);
          const r = stage.getBoundingClientRect();
          const [cx, cy] = clampStage2dPan(r, stage2d.panXGoal + (midX - stage2d.pinchMidX), stage2d.panYGoal + (midY - stage2d.pinchMidY), stage2d.zoomGoal);
          stage2d.panXGoal = cx;
          stage2d.panYGoal = cy;
        }
        stage2d.pinchDist = dist;
        stage2d.pinchMidX = midX;
        stage2d.pinchMidY = midY;
        syncLoop();
      }
    }
    if (prefs.inspect2d) {
      drawStage2dOverlay();
      updateStage2dCursorAndHud();
    }
  });

  const endPointer = async (e) => {
    if (!stage2d.pointers.has(e.pointerId)) return;
    const wasSingle = stage2d.pointers.size === 1;
    stage2d.pointers.delete(e.pointerId);
    if (stage2d.pointers.size === 0) stage2d.panning = false;
    if (!detail || detail.engine !== "canvas") return;
    if (wasSingle && !stage2d.moved && e.button === 0) {
      const now = performance.now();
      const isDouble = (now - stage2d.lastClickMs <= 320) && Math.hypot(e.clientX - stage2d.lastClickX, e.clientY - stage2d.lastClickY) < 18;
      const hint = $("#d-orbit-hint");
      if (hint) hint.classList.add("is-subtle");
      if (isDouble) {
        stage2d.lastClickMs = 0;
        if (stage2d.zoomGoal > 1.05) {
          resetStage2dView(false);
        } else {
          zoomStage2dAt(3.5, e.clientX, e.clientY);
        }
        syncLoop();
      } else {
        stage2d.lastClickMs = now;
        stage2d.lastClickX = e.clientX;
        stage2d.lastClickY = e.clientY;
        const hit = clientToCanvasPx(e.clientX, e.clientY);
        if (hit && prefs.inspect2d) {
          const c = sampleStage2dColor(hit.px, hit.py);
          if (c) {
            try { await navigator.clipboard.writeText(c.hex); } catch { /* ignore */ }
            stage2d.toast = `Copied ${c.hex} at (${c.ix}, ${c.iy})`;
            stage2d.toastUntil = now + 1500;
            syncLoop();
          }
        } else if (hit && prefs.cast2d) {
          detail.spawnExtra(hit.px, hit.py);
          stage2d.ripples.push({ px: hit.px, py: hit.py, t0: now });
          if (!detail.playing) {
            detail.playing = true;
            setPlayButtonsState(true);
          }
          syncLoop();
        }
      }
    }
    updateStage2dCursorAndHud();
  };
  stage.addEventListener("pointerup", endPointer);
  stage.addEventListener("pointercancel", endPointer);
  stage.addEventListener("pointerleave", () => {
    stage2d.hoverIn = false;
    if (prefs.inspect2d) {
      drawStage2dOverlay();
      updateStage2dCursorAndHud();
    }
  });
  stage.addEventListener("contextmenu", (e) => {
    if (detail && detail.engine === "canvas") e.preventDefault();
  });
  $("#d-again").addEventListener("click", () => {
    detail.restart();
    syncGodot(true);
    syncLoop();
  });
  $("#d-flip").addEventListener("click", (e) => {
    detail.flip = !detail.flip;
    e.target.setAttribute("aria-pressed", String(detail.flip));
    detail.restart();
    code(detail.fx);
    syncGodot();
    syncLoop();
  });
  $("#d-actor").addEventListener("click", (e) => {
    detail.actor = !detail.actor;
    e.target.setAttribute("aria-pressed", String(detail.actor));
    e.target.classList.toggle("on", detail.actor);
    if (detail.engine !== "godot3d" && detail.fx.mod.act) {
      detail.layout(detail.aspect, detail.pad);
      renderScrubMarkers(detail.fx, detail.engine);
      updateTimelineUI(detail.elapsed, detail.totalDur, detail.fx.meta.fps || 30);
    }
    detail.dirty = true;
    syncGodot();
    syncLoop();
  });
  $("#d-physics").addEventListener("click", (e) => {
    if (!detail) return;
    detail.physics = !detail.physics;
    prefs.physics = detail.physics;
    e.currentTarget.setAttribute("aria-pressed", String(detail.physics));
    e.currentTarget.classList.toggle("on", detail.physics);
    updateFullscreenHref();
    godot3dSend(false);
  });
  $("#d-actcam").addEventListener("click", (e) => {
    if (!detail) return;
    detail.actcam = !detail.actcam;
    prefs.actcam = detail.actcam;
    e.currentTarget.setAttribute("aria-pressed", String(detail.actcam));
    e.currentTarget.classList.toggle("on", detail.actcam);
    updateFullscreenHref();
    godot3dSend(false);
  });
  d.addEventListener("keydown", (e) => {
    if (!detail) return;
    if (e.key === "Escape" && !$("#d-shortcuts").hidden) {
      e.preventDefault();
      e.stopPropagation();
      setHelpOpen(false);
      return;
    }
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    const tag = e.target?.tagName;
    if (tag === "INPUT" || tag === "SELECT" || tag === "TEXTAREA") return;
    const k = e.key.toLowerCase();
    if (e.key === " ") {
      e.preventDefault();
      if (!e.repeat) togglePlay();
      return;
    }
    if (e.repeat) return;
    if (k === "?" || (e.shiftKey && e.key === "/")) {
      e.preventDefault();
      setHelpOpen($("#d-shortcuts").hidden);
    } else if (k === "r") {
      e.preventDefault();
      $("#d-again").click();
    } else if (k === "f") {
      e.preventDefault();
      $("#d-expand").click();
    } else if (k === "j" || (e.shiftKey && e.key === "ArrowLeft")) {
      e.preventDefault();
      navigateDetail(-1);
    } else if (k === "k" || (e.shiftKey && e.key === "ArrowRight")) {
      e.preventDefault();
      navigateDetail(1);
    } else if (e.key === "," || e.key === "[") {
      e.preventDefault();
      stepFrames(-1);
    } else if (e.key === "." || e.key === "]") {
      e.preventDefault();
      stepFrames(1);
    } else if (detail.engine === "godot3d") {
      if (k === "p") { e.preventDefault(); $("#d-physics").click(); }
      else if (k === "c") { e.preventDefault(); $("#d-actcam").click(); }
      else if (k === "o") { e.preventDefault(); $("#d-turntable").click(); }
      else if (k === "g") { e.preventDefault(); $("#d-cast3d").click(); }
      else if (["1", "2", "3", "4", "5", "0"].includes(k)) {
        e.preventDefault();
        const map = { "1": "default", "2": "caster", "3": "enemy", "4": "low", "5": "top", "0": "default" };
        document.querySelector(`[data-cam-preset="${map[k]}"]`)?.click();
      }
    } else if (detail.engine === "canvas") {
      if (k === "g") { e.preventDefault(); $("#d-grid").click(); }
      else if (k === "i") { e.preventDefault(); $("#d-inspect").click(); }
      else if (k === "x") { e.preventDefault(); $("#d-cast2d").click(); }
      else if (k === "0") { e.preventDefault(); resetStage2dView(false); syncLoop(); }
      else if (e.key === "+" || e.key === "=") { e.preventDefault(); zoomStage2dAt(1.35); }
      else if (e.key === "-") { e.preventDefault(); zoomStage2dAt(1 / 1.35); }
    }
  });
  d.addEventListener("keyup", (e) => {
    if (e.key === " " && stage2d.spaceHeld) {
      stage2d.spaceHeld = false;
      updateStage2dCursorAndHud();
    }
  });
  $("#d-seed").addEventListener("click", () => {
    detail.opts.seed = 1 + Math.floor(Math.random() * 9999);
    detail.restart();
    code(detail.fx);
    syncGodot(true);
    syncLoop();
  });
  $("#d-pal").addEventListener("change", (e) => {
    if (e.target.value) detail.opts.palette = PAL[e.target.value];
    else delete detail.opts.palette;
    detail.restart();
    code(detail.fx);
    syncGodot(true);
    syncLoop();
  });
  $("#d-gd3d").addEventListener("click", () => {
    prefs.lang = "gd3d";
    prefs.langLocked = true;
    code(detail.fx);
  });
  $("#d-gd").addEventListener("click", () => {
    prefs.lang = "gd";
    prefs.langLocked = true;
    code(detail.fx);
  });
  $("#d-js").addEventListener("click", () => {
    prefs.lang = "js";
    prefs.langLocked = true;
    code(detail.fx);
  });
  $("#d-make").addEventListener("click", sheet);
  let shareTimer = 0;
  $("#d-share").addEventListener("click", async (e) => {
    const fs = $("#d-fullscreen");
    const btnEl = e.currentTarget;
    if (!fs || !detail) return;
    updateFullscreenHref();
    const url = new URL(fs.getAttribute("href"), location.href).href;
    let copied = false;
    try {
      await navigator.clipboard.writeText(url);
      copied = true;
    } catch {
      const ta = el("textarea", { value: url, readOnly: true });
      ta.style.cssText = "position:fixed;opacity:0;pointer-events:none";
      document.body.append(ta);
      ta.select();
      try { copied = document.execCommand("copy"); } catch { /* ignore */ }
      ta.remove();
    }
    btnEl.textContent = copied ? "link copied" : "copy failed";
    btnEl.classList.toggle("is-copied", copied);
    clearTimeout(shareTimer);
    shareTimer = setTimeout(() => {
      btnEl.textContent = "share 3d link";
      btnEl.classList.remove("is-copied");
    }, 1600);
  });
  $("#d-copy").addEventListener("click", async (e) => {
    const text = $("#d-code").textContent;
    try {
      await navigator.clipboard.writeText(text);
      e.target.textContent = "copied";
    } catch {
      getSelection().selectAllChildren($("#d-code"));
      e.target.textContent = "selected";
    }
    setTimeout(() => (e.target.textContent = "copy"), 1400);
  });
}

// ---- deep-linking (?fx=<id> or ?n=<num>)
function resolveFxFromQuery() {
  const sp = new URLSearchParams(location.search);
  const fxParam = sp.get("fx")?.trim();
  if (fxParam) {
    const exact = FX_BY_ID.get(fxParam);
    if (exact) return exact;
    const lower = fxParam.toLowerCase();
    const ci = FX.find((f) => f.id.toLowerCase() === lower);
    if (ci) return ci;
  }
  const nParam = sp.get("n")?.trim();
  if (nParam && /^\d+$/.test(nParam)) {
    const byNum = FX_BY_NUM.get(Number.parseInt(nParam, 10));
    if (byNum) return byNum;
  }
  return null;
}

function applyInitialDeepLink() {
  const sp = new URLSearchParams(location.search);
  const phys = sp.get("physics");
  if (phys === "0" || phys === "false") prefs.physics = false;
  else if (phys === "1" || phys === "true") prefs.physics = true;
  const cam = sp.get("actcam");
  if (cam === "0" || cam === "false") prefs.actcam = false;
  else if (cam === "1" || cam === "true") prefs.actcam = true;
  const target = resolveFxFromQuery();
  if (target) openDetail(target);
}

// ---- on-demand clock (zero idle rAFs in 3D mode, hidden tab, or Godot iframe engines)
let rafId = 0;
let last = 0;

function needsLoop() {
  if (document.hidden) return false;
  if (detail) {
    if (detail.engine !== "canvas") return false;
    const animView = Math.abs(stage2d.zoomGoal - stage2d.zoom) > 0.001 || Math.abs(stage2d.panXGoal - stage2d.panX) > 0.1 || Math.abs(stage2d.panYGoal - stage2d.panY) > 0.1 || Math.abs(stage2d.vx) > 0.5 || Math.abs(stage2d.vy) > 0.5 || stage2d.ripples.length > 0 || (stage2d.toast && performance.now() < stage2d.toastUntil);
    return detail.playing || detail.dirty || animView;
  }
  if (tileMode !== "2d" && fallback2dCount === 0) return false;
  if (visible2dTiles.size === 0) return false;
  if (reduced) {
    for (const t of visible2dTiles) {
      if (t.hover || t.player?.dirty) return true;
    }
    return false;
  }
  return true;
}

function syncLoop() {
  if (needsLoop()) {
    if (!rafId) {
      last = performance.now();
      rafId = requestAnimationFrame(frameLoop);
    }
  } else if (rafId) {
    cancelAnimationFrame(rafId);
    rafId = 0;
  }
}

function frameLoop(now) {
  rafId = 0;
  if (!needsLoop()) return;
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;
  if (detail) {
    if (detail.engine === "canvas") {
      detail.tick(dt);
      stepStage2dPhysics(dt);
      updateTimelineUI(detail.elapsed, detail.totalDur, detail.fx.meta.fps || 30);
    }
  } else {
    for (const t of visible2dTiles) {
      if (t.player && (!reduced || t.hover || t.player.dirty)) {
        t.player.tick(dt);
      }
    }
  }
  if (needsLoop()) rafId = requestAnimationFrame(frameLoop);
}

wireHero();
build();
wireTileMode();
chips();
wireDetail();
$("#q").addEventListener("input", (e) => {
  state.q = e.target.value;
  filter();
});
setCat(location.hash.slice(1) || "all", true);
addEventListener("hashchange", () => setCat(location.hash.slice(1) || "all", true));
document.addEventListener("visibilitychange", syncLoop);
applyInitialDeepLink();
syncLoop();
