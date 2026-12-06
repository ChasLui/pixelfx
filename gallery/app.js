// The gallery: 244 Elden Ring-style 3D & 2D code-driven effects.
// Cards default to live 3D animated WebP previews (rendered from Godot 4.7) with a 3D/2D toggle
// and automatic 2D Canvas fallback; clicking any relic opens the detail chamber with live Godot 4.7
// 3D WebGL2 Boss Arena, Godot 2D Web, and Canvas 2D engines.

import { effects, categories } from "../src/fx/index.js";
import { createFrame, clearFrame, createFx, createAct, actBounds, composite, backdrop, drawActor, painterFor, stockActor, actorAlphaOf, PAL, BACKDROPS } from "../src/core/index.js";

const REPO = "https://github.com/ChasLui/pixelfx";
const TILE_MODE_KEY = "pixelfx_tile_mode";
const prefs = { engine: null, lang: null, langLocked: false, physics: true, actcam: true };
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
    Object.assign(this, { canvas, fx, ctx, opts: {}, flip: false, actor: true, physics: true, actcam: true, speed: 1, playing: true, _ir: "" });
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
    this.setBg(this.bg);
    this.restart();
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
    this.inst = (this.acted ? createAct : createFx)(this.fx.mod, { x: this.x, y: this.y, flip: this.flip, ...this.opts });
    this.acc = 0;
    this.wait = 0;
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
      } else this.inst.update(step);
      moved = true;
    }
    if (moved || this.dirty) this.render();
  }
  seek(t) {
    this.restart();
    this.inst.update(t);
    this.render();
  }
  render() {
    const f = clearFrame(this.frame);
    if (this.acted) {
      this.inst.draw(f);
      composite(f, this.img.data, this.bgBuf);
      const [sx, sy] = this.inst.shake;
      if (sx || sy) this.ctx.clearRect(0, 0, this.W, this.H);
      this.ctx.putImageData(this.img, sx, sy);
      this.dirty = false;
      return;
    }
    this.inst.draw(f, "back");
    const m = this.fx.meta, tt = m.loop ? this.inst.t % m.duration : Math.min(this.inst.t, m.duration);
    if (m.actor && this.actor) drawActor(painterFor(f).place(this.x, this.y, this.flip), this.inst.options.actor ?? stockActor(), actorAlphaOf(this.fx.mod, tt, this.inst.options));
    this.inst.draw(f, "front");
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
  big.parentElement.classList.toggle("screen", screen);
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
  $("#d-speed").replaceChildren(...[0.25, 0.5, 1].map((s) => btn(`${s}×`, () => { detail.speed = s; code(detail.fx); syncGodot(); syncLoop(); }, s === 1, "speed")));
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
  $("#d-play").setAttribute("aria-pressed", "true");
  $("#d-play").textContent = "pause";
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
  $("#big").hidden = is3d || is2d;
  g2.hidden = !is2d;
  g3.hidden = !is3d;
  $("#d-orbit-hint").hidden = !is3d;
  const fs = $("#d-fullscreen");
  fs.hidden = !is3d;
  const shareBtn = $("#d-share");
  if (shareBtn) {
    shareBtn.hidden = !is3d;
    shareBtn.textContent = "share 3d link";
    shareBtn.classList.remove("is-copied");
  }
  if (is3d) updateFullscreenHref();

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

function godot3dSend(restart = false) {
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
    };
    w.pixelfx3dCmdSeq = (w.pixelfx3dCmdSeq || 0) + 1;
  } catch { /* iframe still initializing */ }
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

function godot2dSend(restart = false) {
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
    };
    w.pixelfxCmdSeq = (w.pixelfxCmdSeq || 0) + 1;
  } catch { /* iframe still initializing */ }
}

function syncGodot(restart = false) {
  if (!detail) return;
  if (detail.engine === "godot3d") godot3dSend(restart);
  else if (detail.engine === "godot2d") godot2dSend(restart);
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
    detail = null;
    syncLoop();
  });
  d.addEventListener("click", (e) => e.target === d && d.close());
  $("#d-godot").addEventListener("load", () => godot2dSend(true));
  $("#d-godot3d").addEventListener("load", () => godot3dSend(true));

  $("#d-play").addEventListener("click", (e) => {
    detail.playing = !detail.playing;
    e.target.setAttribute("aria-pressed", String(detail.playing));
    e.target.textContent = detail.playing ? "pause" : "play";
    syncGodot();
    syncLoop();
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
    if (detail.engine !== "godot3d" && detail.fx.mod.act) detail.layout(detail.aspect, detail.pad);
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
    if (!detail || detail.engine !== "godot3d" || e.metaKey || e.ctrlKey || e.altKey) return;
    const tag = e.target?.tagName;
    if (tag === "INPUT" || tag === "SELECT" || tag === "TEXTAREA") return;
    const k = e.key.toLowerCase();
    if (k === "p") {
      e.preventDefault();
      $("#d-physics").click();
    } else if (k === "c") {
      e.preventDefault();
      $("#d-actcam").click();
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
    return detail.engine === "canvas" && (detail.playing || detail.dirty);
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
    if (detail.engine === "canvas") detail.tick(dt);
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
