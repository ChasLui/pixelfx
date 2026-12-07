import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";

const MARKER = "<!-- PIXELFX_WEB3D_MOBILE_SHELL -->";

const DPR_HEAD_SCRIPT = `
<script id="pfx-web3d-dpr">
(function () {
  var nativeDpr = window.devicePixelRatio || 1;
  var params = new URLSearchParams(window.location.search || '');
  var embedParam = (params.get('embed') || '').toLowerCase();
  var isEmbed = embedParam === '1' || embedParam === 'true' || embedParam === 'yes' || embedParam === 'on';
  var dprParam = (params.get('dpr') || '').trim().toLowerCase();
  var effectiveDpr = nativeDpr;
  if (dprParam === 'native' || dprParam === 'full') {
    effectiveDpr = nativeDpr;
  } else if (dprParam) {
    var parsed = parseFloat(dprParam);
    if (isFinite(parsed) && parsed > 0) {
      effectiveDpr = Math.max(0.5, Math.min(nativeDpr, parsed));
    }
  } else {
    var cap = isEmbed ? 1.25 : 1.5;
    if (nativeDpr > cap) effectiveDpr = cap;
  }
  window.__pfx3dNativeDpr = nativeDpr;
  window.__pfx3dDpr = effectiveDpr;
  if (effectiveDpr !== nativeDpr) {
    try {
      Object.defineProperty(window, 'devicePixelRatio', {
        configurable: true,
        get: function () { return effectiveDpr; }
      });
    } catch (e) {}
  }
})();
</script>`;

const MOBILE_CSS = `
<style id="pfx-web3d-mobile-css">
html, body {
  width: 100%;
  height: 100%;
  height: 100dvh;
  margin: 0;
  padding: 0;
  background: #07060a;
  overflow: hidden;
  overscroll-behavior: none;
  -webkit-user-select: none;
  user-select: none;
  -webkit-touch-callout: none;
  -webkit-tap-highlight-color: transparent;
}
#canvas {
  display: block;
  width: 100% !important;
  height: 100% !important;
  touch-action: none;
  will-change: transform;
  contain: strict;
}
#status {
  background: radial-gradient(circle at 50% 42%, #191522 0%, #07060a 72%);
  margin: 0;
  padding: 0;
}
#status-progress {
  width: min(72vw, 340px);
  height: 6px;
  accent-color: #d8b566;
}
#pfx-m-root {
  position: fixed;
  inset: 0;
  z-index: 40;
  pointer-events: none;
  display: none;
  flex-direction: column;
  justify-content: space-between;
  contain: layout style;
  font-family: ui-sans-serif, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
  color: #f4ece0;
}
#pfx-m-root.is-active {
  display: flex;
}
#pfx-m-root * {
  box-sizing: border-box;
}
.pfx-top {
  pointer-events: auto;
  display: flex;
  align-items: center;
  gap: 8px;
  padding: max(10px, env(safe-area-inset-top)) max(10px, env(safe-area-inset-right)) 6px max(10px, env(safe-area-inset-left));
  background: linear-gradient(180deg, rgba(7,6,10,0.90) 0%, rgba(7,6,10,0.48) 78%, rgba(7,6,10,0) 100%);
}
.pfx-icon-btn {
  appearance: none;
  flex: 0 0 auto;
  min-width: 40px;
  height: 40px;
  padding: 0 10px;
  border-radius: 6px;
  border: 1px solid rgba(200, 162, 83, 0.48);
  background: linear-gradient(180deg, rgba(22, 18, 29, 0.92), rgba(12, 10, 16, 0.94));
  box-shadow: inset 0 1px 0 rgba(231, 200, 126, 0.14);
  color: #e7c87e;
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.02em;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  text-decoration: none;
  cursor: pointer;
}
.pfx-icon-btn:active {
  background: rgba(200, 162, 83, 0.26);
  transform: scale(0.97);
}
.pfx-title-pill {
  appearance: none;
  flex: 1 1 auto;
  min-width: 0;
  height: 40px;
  padding: 4px 10px;
  border-radius: 6px;
  border: 1px solid rgba(200, 162, 83, 0.56);
  background: linear-gradient(180deg, rgba(22, 18, 29, 0.93), rgba(11, 9, 15, 0.95));
  box-shadow: inset 0 1px 0 rgba(231, 200, 126, 0.16);
  color: #f4ece0;
  text-align: left;
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 1px;
  cursor: pointer;
}
.pfx-title-pill:active {
  background: rgba(200, 162, 83, 0.18);
}
.pfx-title-row {
  display: flex;
  align-items: center;
  gap: 6px;
  min-width: 0;
  font-size: 13px;
  font-weight: 600;
  line-height: 1.15;
}
.pfx-num {
  flex: 0 0 auto;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 11px;
  color: #e7c87e;
  background: rgba(200, 162, 83, 0.16);
  border: 1px solid rgba(200, 162, 83, 0.34);
  border-radius: 3px;
  padding: 1px 4px;
}
.pfx-fxid {
  flex: 1 1 auto;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.pfx-chev {
  flex: 0 0 auto;
  color: #c8a253;
  font-size: 11px;
}
.pfx-sub {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 10px;
  color: #9fd0bc;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  line-height: 1.15;
}
.pfx-bottom-wrap {
  pointer-events: none;
  display: flex;
  flex-direction: column;
  align-items: stretch;
  gap: 7px;
  padding: 8px max(10px, env(safe-area-inset-right)) max(12px, env(safe-area-inset-bottom)) max(10px, env(safe-area-inset-left));
  background: linear-gradient(0deg, rgba(7,6,10,0.90) 0%, rgba(7,6,10,0.52) 72%, rgba(7,6,10,0) 100%);
}
.pfx-hint {
  align-self: center;
  pointer-events: none;
  padding: 4px 10px;
  border-radius: 999px;
  border: 1px solid rgba(200, 162, 83, 0.32);
  background: rgba(12, 10, 16, 0.78);
  color: rgba(235, 224, 204, 0.88);
  font-size: 11px;
  letter-spacing: 0.01em;
  transition: opacity 0.35s ease;
}
.pfx-hint.is-gone {
  opacity: 0;
}
.pfx-toast {
  position: fixed;
  top: calc(max(10px, env(safe-area-inset-top)) + 48px);
  left: 50%;
  transform: translateX(-50%) translateY(-6px);
  z-index: 60;
  pointer-events: none;
  padding: 6px 12px;
  border-radius: 999px;
  border: 1px solid rgba(231, 200, 126, 0.65);
  background: rgba(18, 15, 22, 0.94);
  color: #f7e6b7;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 11px;
  opacity: 0;
  transition: opacity 0.2s ease, transform 0.2s ease;
  white-space: nowrap;
  max-width: 92vw;
  overflow: hidden;
  text-overflow: ellipsis;
}
.pfx-toast.is-show {
  opacity: 1;
  transform: translateX(-50%) translateY(0);
}
.pfx-pills {
  pointer-events: auto;
  display: flex;
  align-items: center;
  gap: 5px;
  overflow-x: auto;
  -webkit-overflow-scrolling: touch;
  scrollbar-width: none;
}
.pfx-pills::-webkit-scrollbar { display: none; }
.pfx-scrub-row {
  pointer-events: auto;
  display: flex;
  align-items: center;
  gap: 7px;
  padding: 2px 6px;
  border-radius: 7px;
  border: 1px solid rgba(200, 162, 83, 0.36);
  background: linear-gradient(180deg, rgba(18, 15, 24, 0.90), rgba(10, 8, 14, 0.94));
}
.pfx-scrub-row.is-hidden { display: none; }
.pfx-mini-btn {
  appearance: none;
  flex: 0 0 auto;
  width: 30px;
  height: 28px;
  border-radius: 5px;
  border: 1px solid rgba(200, 162, 83, 0.42);
  background: rgba(12, 10, 16, 0.88);
  color: #e7c87e;
  font-size: 11px;
  font-weight: 600;
  cursor: pointer;
}
.pfx-scrub {
  --slider-track-size: 4px;
  --slider-thumb-size: 14px;
  --slider-track-radius: 999px;
  --slider-thumb-radius: 2px;
  --slider-track-color: #342e40;
  --slider-fill-color: #c8a253;
  --slider-thumb-color: #e7c87e;
  --slider-direction: to right;
  --attr-min: 0;
  --attr-max: 1000;
  --control-value: 0;
  --slider-progress: calc(progress(var(--control-value), var(--attr-min), var(--attr-max)) * 100%);
  appearance: none;
  flex: 1 1 auto;
  min-width: 0;
  block-size: 28px;
  margin: 0;
  padding: 0;
  border: 0;
  background: transparent;
  cursor: pointer;
}
@supports not (opacity: progress(1, 0, 100)) {
  .pfx-scrub {
    --slider-progress: calc((var(--control-value) - var(--attr-min)) / max(1, (var(--attr-max) - var(--attr-min))) * 100%);
  }
}
.pfx-scrub:focus-visible { outline: 2px solid #e7c87e; outline-offset: 2px; }
.pfx-scrub::-webkit-slider-runnable-track {
  block-size: var(--slider-track-size);
  border: 0;
  border-radius: var(--slider-track-radius);
  background: linear-gradient(var(--slider-direction), var(--slider-fill-color) var(--slider-progress), var(--slider-track-color) var(--slider-progress));
}
.pfx-scrub::-webkit-slider-thumb {
  -webkit-appearance: none;
  appearance: none;
  inline-size: var(--slider-thumb-size);
  block-size: var(--slider-thumb-size);
  margin-block-start: calc((var(--slider-track-size) - var(--slider-thumb-size)) / 2);
  border: 1px solid #09070b;
  border-radius: var(--slider-thumb-radius);
  background: var(--slider-thumb-color);
}
.pfx-scrub::-moz-range-track {
  block-size: var(--slider-track-size);
  border: 0;
  border-radius: var(--slider-track-radius);
  background: var(--slider-track-color);
}
.pfx-scrub::-moz-range-progress {
  block-size: var(--slider-track-size);
  border-radius: var(--slider-track-radius);
  background: var(--slider-fill-color);
}
.pfx-scrub::-moz-range-thumb {
  inline-size: var(--slider-thumb-size);
  block-size: var(--slider-thumb-size);
  border: 1px solid #09070b;
  border-radius: var(--slider-thumb-radius);
  background: var(--slider-thumb-color);
}
.pfx-time {
  flex: 0 0 auto;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 10.5px;
  font-variant-numeric: tabular-nums;
  color: #e7c87e;
  min-width: 68px;
  text-align: right;
}
.pfx-pill {
  appearance: none;
  flex: 1 0 auto;
  height: 34px;
  padding: 0 8px;
  border-radius: 999px;
  border: 1px solid rgba(200, 162, 83, 0.40);
  background: linear-gradient(180deg, rgba(21, 18, 28, 0.91), rgba(11, 9, 15, 0.93));
  box-shadow: inset 0 1px 0 rgba(231, 200, 126, 0.12);
  color: #d8ccb8;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 11px;
  font-weight: 500;
  white-space: nowrap;
  cursor: pointer;
}
.pfx-pill.is-on {
  border-color: rgba(231, 200, 126, 0.78);
  background: linear-gradient(180deg, rgba(168, 132, 62, 0.34), rgba(88, 66, 28, 0.36));
  color: #f7e5b4;
}
.pfx-pill:active {
  transform: scale(0.96);
}
.pfx-dock {
  pointer-events: auto;
  display: grid;
  grid-template-columns: 1fr 1fr 1fr 1fr;
  gap: 7px;
}
.pfx-btn {
  appearance: none;
  height: 46px;
  border-radius: 7px;
  border: 1px solid rgba(200, 162, 83, 0.54);
  background: linear-gradient(180deg, rgba(22, 18, 29, 0.93), rgba(12, 10, 16, 0.95));
  box-shadow: inset 0 1px 0 rgba(231, 200, 126, 0.14);
  color: #f4ece0;
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.02em;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 4px;
  cursor: pointer;
}
.pfx-btn-primary {
  border-color: rgba(231, 200, 126, 0.85);
  background: linear-gradient(180deg, rgba(200,162,83,0.28) 0%, rgba(124,95,42,0.24) 100%);
  color: #fbf0cf;
}
.pfx-btn:active {
  background: rgba(200, 162, 83, 0.34);
  transform: scale(0.97);
}
.pfx-restore {
  position: fixed;
  top: max(10px, env(safe-area-inset-top));
  right: max(10px, env(safe-area-inset-right));
  z-index: 45;
  pointer-events: auto;
  display: none;
}
#pfx-m-root.is-hud-hidden .pfx-top,
#pfx-m-root.is-hud-hidden .pfx-bottom-wrap {
  display: none;
}
#pfx-m-root.is-hud-hidden .pfx-restore {
  display: inline-flex;
}
.pfx-drawer-bg {
  position: fixed;
  inset: 0;
  z-index: 50;
  background: rgba(4, 3, 7, 0.64);
  display: none;
  align-items: flex-end;
  justify-content: center;
  pointer-events: auto;
}
.pfx-drawer-bg.is-open {
  display: flex;
}
.pfx-drawer {
  width: 100%;
  max-width: 560px;
  max-height: 70dvh;
  display: flex;
  flex-direction: column;
  background: linear-gradient(180deg, rgba(18, 15, 24, 0.98), rgba(10, 8, 14, 0.99));
  box-shadow: 0 -12px 36px rgba(0, 0, 0, 0.72), inset 0 1px 0 rgba(231, 200, 126, 0.18);
  border-top: 1px solid rgba(231, 200, 126, 0.62);
  border-left: 1px solid rgba(200, 162, 83, 0.32);
  border-right: 1px solid rgba(200, 162, 83, 0.32);
  border-radius: 14px 14px 0 0;
  padding: 12px max(12px, env(safe-area-inset-right)) max(12px, env(safe-area-inset-bottom)) max(12px, env(safe-area-inset-left));
  gap: 8px;
}
.pfx-drawer-head {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}
.pfx-drawer-title {
  font-size: 14px;
  font-weight: 700;
  color: #e7c87e;
  letter-spacing: 0.04em;
}
.pfx-search {
  flex: 0 0 auto;
  width: 100%;
  height: 40px;
  padding: 0 11px;
  border-radius: 6px;
  border: 1px solid rgba(200, 162, 83, 0.45);
  background: rgba(22, 19, 28, 0.92);
  color: #f4ece0;
  font-size: 14px;
  outline: none;
  -webkit-user-select: text;
  user-select: text;
}
.pfx-search:focus {
  border-color: #e7c87e;
}
.pfx-cats {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  gap: 6px;
  min-height: 34px;
  overflow-x: auto;
  -webkit-overflow-scrolling: touch;
  padding: 2px 0;
  scrollbar-width: none;
}
.pfx-cats::-webkit-scrollbar { display: none; }
.pfx-cat {
  appearance: none;
  flex: 0 0 auto;
  height: 30px;
  padding: 0 10px;
  border-radius: 999px;
  border: 1px solid rgba(200, 162, 83, 0.34);
  background: rgba(20, 17, 26, 0.85);
  color: #cfc4b2;
  font-size: 12px;
  cursor: pointer;
}
.pfx-cat.is-sel {
  border-color: #e7c87e;
  background: rgba(200, 162, 83, 0.28);
  color: #fff3d1;
  font-weight: 600;
}
.pfx-list {
  flex: 1 1 auto;
  min-height: 140px;
  overflow-y: auto;
  -webkit-overflow-scrolling: touch;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.pfx-item {
  appearance: none;
  width: 100%;
  min-height: 42px;
  padding: 8px 10px;
  border-radius: 6px;
  border: 1px solid rgba(200, 162, 83, 0.16);
  background: rgba(20, 18, 25, 0.72);
  color: #efe7da;
  display: flex;
  align-items: center;
  gap: 8px;
  text-align: left;
  font-size: 13px;
  cursor: pointer;
}
.pfx-item.is-cur {
  border-color: rgba(231, 200, 126, 0.82);
  background: rgba(200, 162, 83, 0.24);
  color: #fff6dc;
  font-weight: 600;
}
.pfx-item-num {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 11px;
  color: #d8b566;
  min-width: 34px;
}
.pfx-empty {
  padding: 20px 8px;
  text-align: center;
  color: #a89d8c;
  font-size: 12px;
}
@media (max-height: 500px) {
  .pfx-top {
    padding-top: max(6px, env(safe-area-inset-top));
    padding-bottom: 4px;
  }
  .pfx-icon-btn, .pfx-title-pill { height: 34px; }
  .pfx-title-pill { flex-direction: row; align-items: center; gap: 8px; padding: 0 10px; }
  .pfx-sub { flex: 0 1 auto; max-width: 44%; font-size: 10px; }
  .pfx-bottom-wrap {
    gap: 4px;
    padding-top: 4px;
    padding-bottom: max(6px, env(safe-area-inset-bottom));
  }
  .pfx-pill { height: 28px; font-size: 10px; padding: 0 8px; }
  .pfx-btn { height: 36px; font-size: 12px; }
  .pfx-hint { display: none; }
  .pfx-drawer { max-height: 84dvh; }
}
</style>
`;

const MOBILE_HTML_JS = `
${MARKER}
<div id="pfx-m-root" aria-label="Mobile 3D Boss Arena Controls">
  <div class="pfx-top">
    <a class="pfx-icon-btn" id="pfx-back" href="../" aria-label="Back to Gallery" title="Back to 244-Effect Gallery">←</a>
    <button class="pfx-title-pill" id="pfx-open-drawer" type="button" aria-label="Choose 3D Effect">
      <div class="pfx-title-row">
        <span class="pfx-num" id="pfx-num">#001</span>
        <span class="pfx-fxid" id="pfx-fxid">Loading Boss Arena…</span>
        <span class="pfx-chev">▾</span>
      </div>
      <div class="pfx-sub" id="pfx-sub">Tap to browse all 244 effects</div>
    </button>
    <button class="pfx-icon-btn" id="pfx-hide-hud" type="button" aria-label="Hide HUD">Hide</button>
  </div>

  <button class="pfx-icon-btn pfx-restore" id="pfx-show-hud" type="button" aria-label="Show HUD">HUD</button>

  <div class="pfx-bottom-wrap">
    <div class="pfx-hint" id="pfx-hint">1-finger orbit · 2-finger pinch/pan · double-tap focus/replay</div>
    <div class="pfx-scrub-row" id="pfx-scrub-row">
      <button class="pfx-mini-btn" id="pfx-play" type="button" aria-label="Pause">❚❚</button>
      <input class="pfx-scrub" id="pfx-scrub" type="range" min="0" max="1000" step="1" value="0" aria-label="Effect timeline">
      <span class="pfx-time" id="pfx-time">0.00/1.00s</span>
    </div>
    <div class="pfx-pills">
      <button class="pfx-pill" id="pfx-preset" type="button">View: Duel</button>
      <button class="pfx-pill" id="pfx-orbit" type="button">Orbit</button>
      <button class="pfx-pill" id="pfx-cast" type="button">Floor Cast</button>
      <button class="pfx-pill" id="pfx-speed" type="button">1×</button>
      <button class="pfx-pill is-on" id="pfx-phys" type="button">Phys: ON</button>
      <button class="pfx-pill is-on" id="pfx-intel" type="button" data-cmd="toggle_intel">AI: ON</button>
      <button class="pfx-pill is-on" id="pfx-cam" type="button">Cam: ON</button>
      <button class="pfx-pill" id="pfx-stress" type="button">Stress</button>
      <button class="pfx-pill" id="pfx-reset" type="button">Reset Cam</button>
      <button class="pfx-pill" id="pfx-share" type="button">Share</button>
    </div>
    <div class="pfx-dock">
      <button class="pfx-btn" id="pfx-prev" type="button">‹ Prev</button>
      <button class="pfx-btn" id="pfx-replay" type="button">↻ Replay</button>
      <button class="pfx-btn" id="pfx-list" type="button">☰ 244</button>
      <button class="pfx-btn pfx-btn-primary" id="pfx-next" type="button">Next ›</button>
    </div>
  </div>

  <div class="pfx-drawer-bg" id="pfx-drawer-bg" role="dialog" aria-modal="true" aria-label="Effect Catalog">
    <div class="pfx-drawer" id="pfx-drawer">
      <div class="pfx-drawer-head">
        <span class="pfx-drawer-title" id="pfx-drawer-title">All 244 3D Effects</span>
        <button class="pfx-icon-btn" id="pfx-close-drawer" type="button" aria-label="Close">✕</button>
      </div>
      <input class="pfx-search" id="pfx-search" type="search" inputmode="search" placeholder="Search effect name or #number (e.g. 105, frost)…" autocomplete="off" spellcheck="false">
      <div class="pfx-cats" id="pfx-cats"></div>
      <div class="pfx-list" id="pfx-list-body"></div>
    </div>
  </div>
</div>
<div class="pfx-toast" id="pfx-toast" role="status" aria-live="polite"></div>

<script>
(function () {
  var params = new URLSearchParams(window.location.search || '');
  var embedParam = (params.get('embed') || '').toLowerCase();
  var isEmbed = embedParam === '1' || embedParam === 'true' || embedParam === 'yes' || embedParam === 'on';
  var uiParam = (params.get('ui') || 'auto').toLowerCase();

  var root = document.getElementById('pfx-m-root');
  if (!root || isEmbed) return;

  var numEl = document.getElementById('pfx-num');
  var fxidEl = document.getElementById('pfx-fxid');
  var subEl = document.getElementById('pfx-sub');
  var physBtn = document.getElementById('pfx-phys');
  var intelBtn = document.getElementById('pfx-intel');
  var camBtn = document.getElementById('pfx-cam');
  var presetBtn = document.getElementById('pfx-preset');
  var orbitBtn = document.getElementById('pfx-orbit');
  var castBtn = document.getElementById('pfx-cast');
  var speedBtn = document.getElementById('pfx-speed');
  var playBtn = document.getElementById('pfx-play');
  var scrubRow = document.getElementById('pfx-scrub-row');
  var scrubEl = document.getElementById('pfx-scrub');
  var timeEl = document.getElementById('pfx-time');
  var stressBtn = document.getElementById('pfx-stress');
  var resetBtn = document.getElementById('pfx-reset');
  var shareBtn = document.getElementById('pfx-share');
  var prevBtn = document.getElementById('pfx-prev');
  var replayBtn = document.getElementById('pfx-replay');
  var listBtn = document.getElementById('pfx-list');
  var nextBtn = document.getElementById('pfx-next');
  var openDrawerBtn = document.getElementById('pfx-open-drawer');
  var closeDrawerBtn = document.getElementById('pfx-close-drawer');
  var drawerBg = document.getElementById('pfx-drawer-bg');
  var drawerTitle = document.getElementById('pfx-drawer-title');
  var searchEl = document.getElementById('pfx-search');
  var catsEl = document.getElementById('pfx-cats');
  var listBody = document.getElementById('pfx-list-body');
  var hideHudBtn = document.getElementById('pfx-hide-hud');
  var showHudBtn = document.getElementById('pfx-show-hud');
  var hintEl = document.getElementById('pfx-hint');
  var toastEl = document.getElementById('pfx-toast');

  var state = {
    num: 1, total: 244, id: '', cat: '', theme: '', t: 0, dur: 1.0, speed: 1.0, playing: true,
    cam_preset: 'default', turntable: false, cast_mode: false,
    phys: true, intel_enabled: true, intel_profile: '', intel_agents: 0, intel_hits: 0, intel_evasions: 0,
    actcam: true, stress: false, deb: 0, spk: 0, cnt: 0, fps: 0, prims: 0,
    ids: [], categories: []
  };
  var scrubbing = false;
  var activeCat = 'all';
  var toastTimer = 0;
  var mobileActive = false;
  var hudHidden = false;
  var prevUI = {
    num: null, fxid: null, sub: null,
    phys: null, intel: null, actcam: null, stress: null, total: null,
    preset: null, turntable: null, cast_mode: null, speed: null, playing: null
  };
  var PRESET_LABELS = { default: 'Duel', caster: 'Knight', enemy: 'Boss', low: 'Low', top: 'Top', custom: 'Free' };
  function syncScrubVars() {
    if (!scrubEl) return;
    scrubEl.style.setProperty('--attr-min', scrubEl.min || '0');
    scrubEl.style.setProperty('--attr-max', scrubEl.max || '1000');
    scrubEl.style.setProperty('--control-value', scrubEl.value || '0');
  }

  function isMobileMode() {
    if (uiParam === 'mobile') return true;
    if (uiParam === 'desktop') return false;
    return window.innerWidth <= 860 || (window.matchMedia && window.matchMedia('(pointer: coarse)').matches);
  }

  function syncMode() {
    var next = isMobileMode();
    if (next !== mobileActive) {
      mobileActive = next;
      root.classList.toggle('is-active', mobileActive);
      if (mobileActive && !hudHidden) flushUI();
    }
  }
  syncMode();
  window.addEventListener('resize', syncMode, { passive: true });
  window.addEventListener('orientationchange', function () { setTimeout(syncMode, 120); }, { passive: true });

  function showToast(msg) {
    if (!toastEl || !msg) return;
    toastEl.textContent = msg;
    toastEl.classList.add('is-show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { toastEl.classList.remove('is-show'); }, 2000);
  }
  window.__pfx3dOnToast = showToast;

  function sendCmd(cmd) {
    window.pixelfx3dCmd = cmd;
    window.pixelfx3dCmdSeq = (window.pixelfx3dCmdSeq || 0) + 1;
  }

  function pad3(n) {
    var s = String(n || 0);
    while (s.length < 3) s = '0' + s;
    return '#' + s;
  }

  function renderCats() {
    if (!catsEl) return;
    var cats = ['all'].concat(state.categories || []);
    catsEl.innerHTML = '';
    for (var i = 0; i < cats.length; i++) {
      (function (cat) {
        var b = document.createElement('button');
        b.type = 'button';
        b.className = 'pfx-cat' + (activeCat === cat ? ' is-sel' : '');
        b.textContent = cat;
        b.addEventListener('click', function () {
          activeCat = cat;
          renderCats();
          renderList();
        });
        catsEl.appendChild(b);
      })(cats[i]);
    }
  }

  function renderList() {
    if (!listBody) return;
    var q = (searchEl ? searchEl.value : '').trim().toLowerCase().replace(/^#/, '');
    var ids = state.ids || [];
    var frag = document.createDocumentFragment();
    var matched = 0;
    for (var i = 0; i < ids.length; i++) {
      var id = ids[i];
      var num = i + 1;
      var cat = id.split('/')[0];
      if (activeCat !== 'all' && cat !== activeCat) continue;
      if (q && id.toLowerCase().indexOf(q) === -1 && String(num) !== q && pad3(num).indexOf(q) === -1) continue;
      matched++;
      (function (fxNum, fxId) {
        var btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'pfx-item' + (!state.stress && state.num === fxNum ? ' is-cur' : '');
        btn.innerHTML = '<span class="pfx-item-num">' + pad3(fxNum) + '</span><span>' + fxId + '</span>';
        btn.addEventListener('click', function () {
          sendCmd({ n: fxNum, stress: false });
          closeDrawer();
        });
        frag.appendChild(btn);
      })(num, id);
    }
    listBody.innerHTML = '';
    if (matched === 0) {
      var empty = document.createElement('div');
      empty.className = 'pfx-empty';
      empty.textContent = ids.length ? 'No matching effects' : 'Loading effect catalog…';
      listBody.appendChild(empty);
    } else {
      listBody.appendChild(frag);
    }
    if (drawerTitle) {
      drawerTitle.textContent = activeCat === 'all' && !q
        ? 'All ' + (ids.length || state.total || 244) + ' 3D Effects'
        : matched + ' Matching Effects';
    }
  }

  function openDrawer() {
    if (!drawerBg) return;
    drawerBg.classList.add('is-open');
    renderCats();
    renderList();
    setTimeout(function () {
      var cur = listBody && listBody.querySelector('.pfx-item.is-cur');
      if (cur && cur.scrollIntoView) cur.scrollIntoView({ block: 'center' });
    }, 30);
  }
  function closeDrawer() {
    if (drawerBg) drawerBg.classList.remove('is-open');
  }

  function flushUI() {
    if (!mobileActive || hudHidden) return;
    var numText = state.stress ? 'STRESS' : pad3(state.num);
    if (numEl && prevUI.num !== numText) {
      prevUI.num = numText;
      numEl.textContent = numText;
    }
    var fxidText = state.stress ? 'Web Stress Mode (36 FX)' : (state.id || 'Loading…');
    if (fxidEl && prevUI.fxid !== fxidText) {
      prevUI.fxid = fxidText;
      fxidEl.textContent = fxidText;
    }
    if (subEl) {
      var subText;
      if (state.stress) {
        subText = '36 concurrent 3D FX · ' + (state.fps || 0) + ' FPS · ' + (state.prims || 0) + ' prims';
      } else {
        var physTag = state.phys ? ('Phys ' + state.deb + 'd/' + state.spk + 's/' + state.cnt + 'c') : 'Phys OFF';
        var aiTag = state.intel_enabled
          ? ('AI ' + (state.intel_profile ? (state.intel_profile + ' ') : '') + state.intel_agents + 'a/' + state.intel_hits + 'h')
          : 'AI OFF';
        subText = (state.cat || 'fx') + ' · ' + Number(state.dur || 0).toFixed(2) + 's · ' + aiTag + ' · ' + physTag;
      }
      if (prevUI.sub !== subText) {
        prevUI.sub = subText;
        subEl.textContent = subText;
      }
    }
    if (physBtn && prevUI.phys !== state.phys) {
      prevUI.phys = state.phys;
      physBtn.textContent = state.phys ? 'Phys: ON' : 'Phys: OFF';
      physBtn.classList.toggle('is-on', state.phys);
    }
    if (intelBtn && prevUI.intel !== state.intel_enabled) {
      prevUI.intel = state.intel_enabled;
      intelBtn.textContent = state.intel_enabled ? 'AI: ON' : 'AI: OFF';
      intelBtn.classList.toggle('is-on', state.intel_enabled);
    }
    if (camBtn && prevUI.actcam !== state.actcam) {
      prevUI.actcam = state.actcam;
      camBtn.textContent = state.actcam ? 'Cam: ON' : 'Cam: OFF';
      camBtn.classList.toggle('is-on', state.actcam);
    }
    if (stressBtn && prevUI.stress !== state.stress) {
      prevUI.stress = state.stress;
      stressBtn.textContent = state.stress ? 'Stress: ON' : 'Stress';
      stressBtn.classList.toggle('is-on', state.stress);
    }
    if (scrubRow) scrubRow.classList.toggle('is-hidden', state.stress);
    if (playBtn && prevUI.playing !== state.playing) {
      prevUI.playing = state.playing;
      playBtn.textContent = state.playing ? '❚❚' : '▶';
      playBtn.setAttribute('aria-label', state.playing ? 'Pause' : 'Play');
    }
    if (presetBtn && prevUI.preset !== state.cam_preset) {
      prevUI.preset = state.cam_preset;
      presetBtn.textContent = 'View: ' + (PRESET_LABELS[state.cam_preset] || 'Free');
      presetBtn.classList.toggle('is-on', state.cam_preset !== 'default' && state.cam_preset !== 'custom');
    }
    if (orbitBtn && prevUI.turntable !== state.turntable) {
      prevUI.turntable = state.turntable;
      orbitBtn.textContent = state.turntable ? 'Orbit: ON' : 'Orbit';
      orbitBtn.classList.toggle('is-on', state.turntable);
    }
    if (castBtn && prevUI.cast_mode !== state.cast_mode) {
      prevUI.cast_mode = state.cast_mode;
      castBtn.textContent = state.cast_mode ? 'Cast: ON' : 'Floor Cast';
      castBtn.classList.toggle('is-on', state.cast_mode);
    }
    if (speedBtn && prevUI.speed !== state.speed) {
      prevUI.speed = state.speed;
      speedBtn.textContent = state.speed + '×';
      speedBtn.classList.toggle('is-on', Math.abs(state.speed - 1) > 0.01);
    }
    if (!state.stress && scrubEl && timeEl) {
      var dur = Math.max(0.05, Number(state.dur || 1));
      var curT = Math.max(0, Math.min(dur, Number(state.t || 0)));
      if (!scrubbing) {
        scrubEl.value = String(Math.round((curT / dur) * 1000));
        syncScrubVars();
      }
      timeEl.textContent = curT.toFixed(2) + '/' + dur.toFixed(2) + 's';
    }
    var totalVal = state.total || 244;
    if (listBtn && prevUI.total !== totalVal) {
      prevUI.total = totalVal;
      listBtn.textContent = '☰ ' + totalVal;
    }
  }

  function updateUI(s) {
    if (!s) return;
    if (Array.isArray(s.ids) && s.ids.length) state.ids = s.ids;
    if (Array.isArray(s.categories) && s.categories.length) state.categories = s.categories;
    state.num = s.num || state.num;
    state.total = s.total || state.total;
    state.id = s.id || state.id;
    state.cat = s.cat || state.cat;
    state.theme = s.theme || '';
    state.t = s.t !== undefined ? Number(s.t) : state.t;
    state.dur = s.dur || state.dur;
    state.speed = s.speed !== undefined ? Number(s.speed) : state.speed;
    state.playing = s.playing !== undefined ? !!s.playing : state.playing;
    state.cam_preset = s.cam_preset !== undefined ? String(s.cam_preset || 'default') : state.cam_preset;
    state.turntable = s.turntable !== undefined ? !!s.turntable : state.turntable;
    state.cast_mode = s.cast_mode !== undefined ? !!s.cast_mode : state.cast_mode;
    state.phys = s.phys !== undefined ? !!s.phys : state.phys;
    state.intel_enabled = s.intel_enabled !== undefined ? !!s.intel_enabled : state.intel_enabled;
    state.intel_profile = s.intel_profile !== undefined ? String(s.intel_profile || '') : state.intel_profile;
    state.intel_agents = s.intel_agents || 0;
    state.intel_hits = s.intel_hits || 0;
    state.intel_evasions = s.intel_evasions || 0;
    state.actcam = s.actcam !== undefined ? !!s.actcam : state.actcam;
    state.stress = !!s.stress;
    state.deb = s.deb || 0;
    state.spk = s.spk || 0;
    state.cnt = s.cnt || 0;
    state.fps = s.fps || 0;
    state.prims = s.prims || 0;
    flushUI();
  }

  window.__pfx3dOnState = updateUI;
  if (window.pixelfx3dState) updateUI(window.pixelfx3dState);

  function copyFallback(text) {
    try {
      var ta = document.createElement('textarea');
      ta.value = text;
      ta.style.position = 'fixed';
      ta.style.opacity = '0';
      document.body.appendChild(ta);
      ta.select();
      document.execCommand('copy');
      document.body.removeChild(ta);
      return true;
    } catch (e) {
      return false;
    }
  }

  function copyWithToast(url) {
    var label = window.location.search || url;
    var done = false;
    function finish() {
      if (done) return;
      done = true;
      showToast('Copied ' + label);
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      var guard = setTimeout(function () {
        copyFallback(url);
        finish();
      }, 220);
      navigator.clipboard.writeText(url).then(function () {
        clearTimeout(guard);
        finish();
      }).catch(function () {
        clearTimeout(guard);
        copyFallback(url);
        finish();
      });
    } else {
      copyFallback(url);
      finish();
    }
  }

  function doShare() {
    var url = window.location.href;
    var title = document.title || 'pixelfx 3D Boss Arena';
    copyWithToast(url);
    if (navigator.share && isMobileMode()) {
      try {
        navigator.share({ title: title, url: url }).catch(function () {});
      } catch (e) {}
    }
  }

  prevBtn.addEventListener('click', function () { sendCmd({ action: 'prev' }); });
  nextBtn.addEventListener('click', function () { sendCmd({ action: 'next' }); });
  replayBtn.addEventListener('click', function () { sendCmd({ action: 'replay' }); });
  if (playBtn) playBtn.addEventListener('click', function () { sendCmd({ action: 'toggle_play' }); });
  if (presetBtn) presetBtn.addEventListener('click', function () { sendCmd({ action: 'cycle_cam_preset' }); });
  if (orbitBtn) orbitBtn.addEventListener('click', function () { sendCmd({ action: 'toggle_turntable' }); });
  if (castBtn) castBtn.addEventListener('click', function () { sendCmd({ action: 'toggle_cast' }); });
  if (speedBtn) speedBtn.addEventListener('click', function () { sendCmd({ action: 'cycle_speed' }); });
  if (scrubEl) {
    scrubEl.addEventListener('pointerdown', function () { scrubbing = true; });
    scrubEl.addEventListener('pointerup', function () { scrubbing = false; });
    scrubEl.addEventListener('change', function () { scrubbing = false; });
    scrubEl.addEventListener('input', function () {
      syncScrubVars();
      var norm = Number(scrubEl.value) / 1000;
      sendCmd({ seek_norm: norm });
    });
  }
  physBtn.addEventListener('click', function () { sendCmd({ physics: !state.phys }); });
  if (intelBtn) intelBtn.addEventListener('click', function () { sendCmd({ action: 'toggle_intel' }); });
  camBtn.addEventListener('click', function () { sendCmd({ actcam: !state.actcam }); });
  stressBtn.addEventListener('click', function () { sendCmd({ action: 'toggle_stress' }); });
  resetBtn.addEventListener('click', function () { sendCmd({ action: 'reset_cam' }); showToast('Camera reset'); });
  shareBtn.addEventListener('click', doShare);
  listBtn.addEventListener('click', openDrawer);
  openDrawerBtn.addEventListener('click', openDrawer);
  closeDrawerBtn.addEventListener('click', closeDrawer);
  drawerBg.addEventListener('click', function (e) { if (e.target === drawerBg) closeDrawer(); });
  searchEl.addEventListener('input', renderList);
  hideHudBtn.addEventListener('click', function () {
    hudHidden = true;
    root.classList.add('is-hud-hidden');
  });
  showHudBtn.addEventListener('click', function () {
    hudHidden = false;
    root.classList.remove('is-hud-hidden');
    flushUI();
  });

  // Prevent touch/pointer/keyboard interaction inside mobile controls from leaking to WebGL canvas
  ['touchstart', 'touchmove', 'touchend', 'pointerdown', 'pointermove', 'wheel'].forEach(function (ev) {
    root.addEventListener(ev, function (e) { e.stopPropagation(); }, { passive: true });
  });
  ['keydown', 'keyup', 'keypress'].forEach(function (ev) {
    searchEl.addEventListener(ev, function (e) {
      e.stopPropagation();
      if (ev === 'keydown' && e.key === 'Escape') closeDrawer();
    });
  });

  // Auto-fade gesture hint after first canvas touch or 5 seconds
  var canvas = document.getElementById('canvas');
  function dismissHint() {
    if (hintEl) hintEl.classList.add('is-gone');
  }
  if (canvas) {
    canvas.addEventListener('touchstart', dismissHint, { passive: true, once: true });
    canvas.addEventListener('pointerdown', dismissHint, { passive: true, once: true });
  }
  setTimeout(dismissHint, 5200);
})();
</script>
`;

export function injectWeb3dMobileShell(htmlPath) {
  let html = readFileSync(htmlPath, "utf8");
  const hasMarker = html.includes(MARKER);
  const hasSideWasmFile = existsSync(join(dirname(htmlPath), "index.side.wasm"));
  const hasWasmPreload = /<link\s+[^>]*rel="preload"[^>]*href="index\.wasm"/i.test(html);
  const hasSideWasmPreload = !hasSideWasmFile || /<link\s+[^>]*rel="preload"[^>]*href="index\.side\.wasm"/i.test(html);
  const hasPckPreload = /<link\s+[^>]*rel="preload"[^>]*href="index\.pck"/i.test(html);
  if (hasMarker && hasWasmPreload && hasSideWasmPreload && hasPckPreload) return;

  const missingPreloads =
    (hasWasmPreload ? "" : '\n\t\t<link rel="preload" href="index.wasm" as="fetch" crossorigin>') +
    (hasSideWasmPreload ? "" : '\n\t\t<link rel="preload" href="index.side.wasm" as="fetch" crossorigin>') +
    (hasPckPreload ? "" : '\n\t\t<link rel="preload" href="index.pck" as="fetch" crossorigin>');

  if (!hasMarker) {
    const viewportMeta = '<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">';
    if (/<meta\s+name="viewport"[^>]*>/i.test(html)) {
      html = html.replace(/<meta\s+name="viewport"[^>]*>/i, `${viewportMeta}${missingPreloads}${DPR_HEAD_SCRIPT}`);
    } else if (html.includes("<head>")) {
      html = html.replace("<head>", `<head>\n\t${viewportMeta}${missingPreloads}${DPR_HEAD_SCRIPT}`);
    }

    if (html.includes("</head>")) {
      html = html.replace("</head>", `${MOBILE_CSS}\n\t</head>`);
    }
    if (html.includes("</body>")) {
      html = html.replace("</body>", `${MOBILE_HTML_JS}\n\t</body>`);
    }
  } else if (missingPreloads) {
    if (/<meta\s+name="viewport"[^>]*>/i.test(html)) {
      html = html.replace(/<meta\s+name="viewport"[^>]*>/i, (m) => `${m}${missingPreloads}`);
    } else if (html.includes("<head>")) {
      html = html.replace("<head>", `<head>${missingPreloads}`);
    }
  }
  writeFileSync(htmlPath, html, "utf8");
}
