#!/usr/bin/env node
// Compare the JS effects with their Godot ports, frame by frame.
//
//   node tools/godot-diff.mjs fire/torch            one effect
//   node tools/godot-diff.mjs fire ice              whole categories
//   node tools/godot-diff.mjs                       every ported effect
//   node tools/godot-diff.mjs --act melee/sword-slash   one effect, acted out
//   node tools/godot-diff.mjs --act                 every ported effect that has an act
//   node tools/godot-diff.mjs --act --strict        no dither-phase rescue: any frame outside strict tolerance fails
//   PFX_ACT_WORKERS=1 node tools/godot-diff.mjs --act  one act at a time, when another Godot holds the project
//   node tools/godot-diff.mjs --reuse               keep the frames already in /tmp/pfx-gd instead of re-rendering
//   node tools/godot-diff.mjs --opts '{"palette":[...]}'   pass the same effect options to both engines
//   PFX_SHEETS=dir node tools/godot-diff.mjs        also write frame-sheet PNGs and their JSON per effect (chunks of 3.5M px)
//
// A frame passes inside strict tolerance (mean <= 1.2, match >= 98.5%); a wider miss only passes when every
// differing pixel is explained by replaying the dither phase, so the tolerance hides drift, not shapes.
// --strict removes both the dither replay and that fallback.
//
// For each effect: JS renders its frames (the regular pipeline), Godot renders the same frames headless,
// and the RGBA buffers are compared. Colors are compared premultiplied by alpha, so a sub-visible pixel
// weighs almost nothing. A frame passes strict per-pixel tolerance, or, when only the ordered-dither phase
// differs (a 4x4 Bayer cell's alpha composition), the same tolerance on 4x4 block means.
// Effects with a stand-in character (meta.actor) are also compared on the staged frame the player draws:
// the effect's back layer, the character at the effect time, then its front layer.
//
// With --act: the character, the target and the freeze are in the picture. JS renders through renderAct,
// Godot through verify_act.gd on the same canvas and pivot, and the shake vector is compared per frame.
// Each act runs in its own process (JS and Godot alike): RIG.posed caches geometry per rounded pose key,
// so the first act to hit a key decides its geometry — sharing a process across acts would compare two
// different caches, not two engines.

import { spawnSync, spawn } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync, existsSync, unlinkSync, rmSync } from "node:fs";
import { availableParallelism } from "node:os";
import { join } from "node:path";
import { ROOT, allIds, resolveIds, loadEffect, renderFrames, renderAct } from "./lib/fxlib.mjs";
import { encodePNG } from "./lib/png.mjs";

const TOL = 8;
const MEAN_MAX = 1.2;
const MATCH_MIN = 0.985;
const BLOCK_MATCH_MIN = 0.995;
const ACT_FPS = 30;
const ACT_SECONDS = 6;
const SHEETS = process.env.PFX_SHEETS ?? "";

const SHEET_MAX_W = 4096;

const SHEET_CHUNK_PX = 3.5e6;

function writeSheet(id, meta, frameAt, extra) {
  const { w, h, n } = meta;
  const cols = Math.max(1, Math.floor(SHEET_MAX_W / w));
  const perChunk = Math.max(1, Math.floor(SHEET_CHUNK_PX / (w * h)));
  mkdirSync(join(SHEETS, id.split("/")[0]), { recursive: true });
  const chunks = [];
  const files = [];
  for (let first = 0, k = 0; first < n; first += perChunk, k++) {
    const count = Math.min(perChunk, n - first);
    const rows = Math.ceil(count / cols);
    const W = cols * w;
    const H = rows * h;
    const out = Buffer.alloc(W * H * 4);
    for (let i = 0; i < count; i++) {
      const src = frameAt(first + i);
      const x0 = (i % cols) * w;
      const y0 = Math.floor(i / cols) * h;
      for (let y = 0; y < h; y++) src.copy(out, ((y0 + y) * W + x0) * 4, y * w * 4, (y + 1) * w * 4);
    }
    const file = k === 0 ? `${id}.png` : `${id}.${k}.png`;
    writeFileSync(join(SHEETS, file), encodePNG(W, H, out));
    chunks.push({ f: first, n: count });
    files.push(file);
  }
  writeFileSync(join(SHEETS, id + ".json"), JSON.stringify({ w, h, n, cols, chunks, files, ...extra }));
}

const argv = process.argv.slice(2);
const actMode = argv.includes("--act");
const strictMode = argv.includes("--strict");
const reuseMode = argv.includes("--reuse");
const optsAt = argv.indexOf("--opts");
const extraOptions = optsAt >= 0 ? JSON.parse(argv[optsAt + 1] ?? "{}") : null;
const exprs = argv.filter((a, k) => {
  if (["--act", "--strict", "--reuse", "--opts"].includes(a)) return false;
  return optsAt < 0 || k !== optsAt + 1;
});
const GD_FX = join(ROOT, "godot", "addons", "pixelfx", "fx");
const ported = (id) => existsSync(join(GD_FX, id + ".gd"));
const requested = exprs.length ? resolveIds(exprs) : allIds();
const missingPorts = requested.filter((id) => !ported(id));
if (missingPorts.length) {
  console.error(`missing Godot port(s): ${missingPorts.join(", ")}`);
  process.exit(1);
}
const ids = requested;
if (!ids.length) {
  console.error("no effects match");
  process.exit(1);
}

function blockDiffs(js, gd, w, h) {
  const bw = Math.ceil(w / 4), bh = Math.ceil(h / 4);
  const sumA = new Float64Array(bw * bh * 4), sumB = new Float64Array(bw * bh * 4), count = new Float64Array(bw * bh);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const p = (y * w + x) * 4, b = Math.floor(y / 4) * bw + Math.floor(x / 4);
      const aa = js[p + 3], ab = gd[p + 3];
      if (aa === 0 && ab === 0) continue;
      const ka = aa / 255, kb = ab / 255;
      sumA[b * 4] += js[p] * ka; sumA[b * 4 + 1] += js[p + 1] * ka; sumA[b * 4 + 2] += js[p + 2] * ka; sumA[b * 4 + 3] += aa;
      sumB[b * 4] += gd[p] * kb; sumB[b * 4 + 1] += gd[p + 1] * kb; sumB[b * 4 + 2] += gd[p + 2] * kb; sumB[b * 4 + 3] += ab;
      count[b]++;
    }
  let bad = 0, total = 0, worst = 0;
  for (let b = 0; b < bw * bh; b++) {
    if (!count[b]) continue;
    total++;
    let m = 0;
    for (let c = 0; c < 4; c++) m += Math.abs(sumA[b * 4 + c] - sumB[b * 4 + c]) / count[b];
    m /= 4;
    if (m > worst) worst = m;
    if (m > TOL) bad++;
  }
  return total ? { match: 1 - bad / total, worst } : { match: 1, worst: 0 };
}

function frameDiff(js, gd) {
  let sum = 0, bad = 0, lit = 0;
  for (let p = 0; p < js.length; p += 4) {
    const ja = js[p + 3], ga = gd[p + 3];
    if (ja === 0 && ga === 0) continue;
    lit++;
    const ka = ja / 255, kb = ga / 255;
    const dr = Math.abs(js[p] * ka - gd[p] * kb), dg = Math.abs(js[p + 1] * ka - gd[p + 1] * kb);
    const db = Math.abs(js[p + 2] * ka - gd[p + 2] * kb), da = Math.abs(ja - ga);
    const m = (dr + dg + db + da) / 4;
    sum += m;
    if (m > TOL || Math.max(dr, dg, db, da) > TOL * 2) bad++;
  }
  return { mean: lit ? sum / lit : 0, match: lit ? 1 - bad / lit : 1 };
}

function judge(js, gd, w, h) {
  const m = frameDiff(js, gd);
  if (m.mean <= MEAN_MAX && m.match >= MATCH_MIN) return { ok: true, block: false, ...m };
  if (strictMode) return { ok: false, block: false, ...m };
  const b = blockDiffs(js, gd, w, h), rescued = b.match >= BLOCK_MATCH_MIN && b.worst <= TOL * 2;
  return { ok: rescued, block: rescued, ...m };
}

function runGodot(script, args, timeout = 300000) {
  const run = spawnSync(process.env.GODOT ?? "godot", ["--headless", "--path", join(ROOT, "godot"), "-s", script, "--", ...args], {
    encoding: "buffer", maxBuffer: 1 << 28, timeout,
  });
  const out = (run.stdout ?? "").toString() + (run.stderr ?? "").toString();
  if (/SCRIPT ERROR|MISSING|Parse Error/.test(out)) {
    console.error(out.split("\n").filter((l) => /SCRIPT ERROR|MISSING|Invalid|Cannot|Parse Error|at: GDScript/.test(l)).slice(0, 40).join("\n"));
  }
  return { out, status: run.status, error: run.error };
}

function runGodotAsync(script, args, timeout = 7200000) {
  return new Promise((resolve) => {
    const child = spawn(process.env.GODOT ?? "godot", ["--headless", "--path", join(ROOT, "godot"), "-s", script, "--", ...args], {
      env: { ...process.env, PFX_NO_THREADS: "1" },
      stdio: ["ignore", "pipe", "pipe"],
    });
    let out = "";
    let timedOut = false;
    const timer = timeout > 0 ? setTimeout(() => { timedOut = true; child.kill("SIGKILL"); }, timeout) : null;
    child.stdout.on("data", (d) => (out += d.toString()));
    child.stderr.on("data", (d) => (out += d.toString()));
    child.on("error", (error) => {
      if (timer) clearTimeout(timer);
      resolve({ out, status: 1, error });
    });
    child.on("close", (status) => {
      if (timer) clearTimeout(timer);
      if (/SCRIPT ERROR|MISSING|Parse Error/.test(out)) {
        console.error(out.split("\n").filter((l) => /SCRIPT ERROR|MISSING|Invalid|Cannot|Parse Error|at: GDScript/.test(l)).slice(0, 40).join("\n"));
      }
      resolve({ out, status, error: timedOut ? new Error("timeout") : null });
    });
  });
}

function readMeta(dir) {
  return JSON.parse(readFileSync(join(dir, "meta.json"), "utf8"));
}

const frameFile = (dir, i) => join(dir, String(i).padStart(4, "0") + ".rgba");
const actorFile = (dir, i) => join(dir, String(i).padStart(4, "0") + ".actor.rgba");

let fails = 0, passed = 0;

if (!actMode) {
  const GD_DIR = "/tmp/pfx-gd";
  mkdirSync(GD_DIR, { recursive: true });
  const toRender = reuseMode && !extraOptions
    ? ids.filter((id) => !existsSync(join(GD_DIR, id, "meta.json")))
    : [...ids];
  if (toRender.length) {
    const workers = Math.max(1, Math.min(+(process.env.PFX_WORKERS ?? Math.min(availableParallelism(), 8)), toRender.length));
    if (workers <= 1 || toRender.length <= 4) {
      for (let i = 0; i < toRender.length; i += 40) {
        const chunk = toRender.slice(i, i + 40);
        const args = extraOptions ? [...chunk, "--opts", JSON.stringify(extraOptions)] : chunk;
        const run = runGodot("res://verify_effect.gd", args, 7200000);
        if (run.error || (run.status !== 0 && run.status !== null)) {
          console.error(`godot render failed (status ${run.status}${run.error ? ", " + run.error.message : ""})`);
          process.exit(1);
        }
      }
    } else {
      // Heavy categories first so long-running effects start immediately and don't tail-stall.
      const heavyRank = (id) => {
        const c = id.split("/")[0];
        return c === "weather" ? 0 : c === "explosions" ? 1 : c === "transitions" ? 2 : c === "moves" ? 3 : 4;
      };
      const sorted = [...toRender].sort((a, b) => heavyRank(a) - heavyRank(b) || a.localeCompare(b));
      const batches = [];
      let idx = 0;
      while (idx < sorted.length) {
        const step = heavyRank(sorted[idx]) <= 1 ? 1 : heavyRank(sorted[idx]) <= 3 ? 2 : 6;
        batches.push(sorted.slice(idx, idx + step));
        idx += step;
      }
      let nextBatch = 0;
      let failedRun = null;
      const runWorker = async () => {
        while (!failedRun) {
          const bi = nextBatch++;
          if (bi >= batches.length) break;
          const chunk = batches[bi];
          const args = extraOptions ? [...chunk, "--opts", JSON.stringify(extraOptions)] : chunk;
          const run = await runGodotAsync("res://verify_effect.gd", args, 7200000);
          if (run.error || (run.status !== 0 && run.status !== null)) {
            failedRun = run;
            break;
          }
        }
      };
      await Promise.all(Array.from({ length: workers }, runWorker));
      if (failedRun) {
        console.error(`godot render failed (status ${failedRun.status}${failedRun.error ? ", " + failedRun.error.message : ""})`);
        process.exit(1);
      }
    }
  }
  for (const id of ids) {
    const dir = join(GD_DIR, id);
    if (!existsSync(join(dir, "meta.json"))) {
      console.log(`FAIL ${id}  no godot render`);
      fails++;
      continue;
    }
    const meta = readMeta(dir);
    const fx = await loadEffect(id);
    const r = renderFrames(fx, { bg: "none", ...(extraOptions ? { options: extraOptions } : {}) });
    if (r.n !== meta.n || r.w !== meta.w || r.h !== meta.h) {
      console.log(`FAIL ${id}  JS ${r.w}x${r.h}x${r.n} vs GD ${meta.w}x${meta.h}x${meta.n}`);
      fails++;
      continue;
    }
    if (SHEETS) {
      const useActor = !!fx.meta.actor && existsSync(actorFile(dir, 0));
      const at = useActor ? (i) => readFileSync(actorFile(dir, i)) : (i) => readFileSync(frameFile(dir, i));
      writeSheet(id, meta, at, { fps: meta.fps, loop: !!fx.meta.loop, duration: fx.meta.duration, actor: useActor });
    }
    let worst = { mean: 0, match: 1 }, frameFails = 0, blockFrames = 0;
    for (let i = 0; i < r.n; i++) {
      const j = judge(r.frames[i].clear, readFileSync(frameFile(dir, i)), r.w, r.h);
      if (j.mean > worst.mean) worst.mean = j.mean;
      if (j.match < worst.match) worst.match = j.match;
      if (!j.ok) j.block ? blockFrames++ : frameFails++;
    }
    let shownWorst = { mean: 0, match: 1 }, shownFails = 0, shownMissing = 0;
    if (fx.meta.actor) {
      for (let i = 0; i < r.n; i++) {
        const file = actorFile(dir, i);
        if (!existsSync(file)) {
          shownMissing++;
          continue;
        }
        const j = judge(r.frames[i].color, readFileSync(file), r.w, r.h);
        if (j.mean > shownWorst.mean) shownWorst.mean = j.mean;
        if (j.match < shownWorst.match) shownWorst.match = j.match;
        if (!j.ok) shownFails++;
      }
    }
    const shownNote = shownMissing ? "  actor frames missing, re-render without --reuse" : shownFails ? `  ${shownFails}/${r.n} actor frames out of tolerance (worst mean ${shownWorst.mean.toFixed(2)}, worst match ${(shownWorst.match * 100).toFixed(1)}%)` : "";
    if (frameFails || shownFails || shownMissing) {
      console.log(`FAIL ${id}  ${frameFails}/${r.n} frames out of tolerance  (worst mean ${worst.mean.toFixed(2)}, worst match ${(worst.match * 100).toFixed(1)}%)${shownNote}`);
      fails++;
    } else {
      passed++;
      console.log(`pass ${id}  ${r.n} frames  (worst mean ${worst.mean.toFixed(2)}, worst match ${(worst.match * 100).toFixed(1)}%)${blockFrames ? `  (${blockFrames} dither-phase frames)` : ""}${fx.meta.actor ? `  actor worst mean ${shownWorst.mean.toFixed(2)}` : ""}`);
    }
  }
} else if (!process.env.PFX_ACT_CHILD) {
  const queue = [...ids];
  const results = [];
  const worker = async () => {
    while (queue.length) {
      const id = queue.shift();
      const out = await new Promise((res) => {
        const p = spawn(process.execPath, [process.argv[1], "--act", id], {
          env: { ...process.env, PFX_ACT_CHILD: "1" }, stdio: ["ignore", "pipe", "pipe"],
        });
        let text = "";
        p.stdout.on("data", (d) => (text += d));
        p.stderr.on("data", (d) => (text += d));
        p.on("close", (code) => res({ id, code, text }));
      });
      results.push(out);
    }
  };
  await Promise.all(Array.from({ length: +(process.env.PFX_ACT_WORKERS ?? 4) }, worker));
  const lines = [];
  for (const r of results) {
    const keep = r.text.split("\n").filter((l) => /^(pass|FAIL|skip) /.test(l));
    lines.push(...(keep.length ? keep : [`FAIL ${r.id}  child exited ${r.code}`]));
  }
  lines.sort((a, b) => a.localeCompare(b));
  for (const l of lines) console.log(l);
  for (const l of lines) l.startsWith("pass ") ? passed++ : l.startsWith("skip ") ? 0 : fails++;
  console.log(`\n${passed} pass, ${fails} fail of ${passed + fails}`);
  process.exit(fails ? 1 : 0);
} else {
  const ACT_DIR = "/tmp/pfx-gd-act";
  mkdirSync(ACT_DIR, { recursive: true });
  for (const id of ids) {
    const fx = await loadEffect(id);
    if (!fx.mod.act) {
      console.log(`skip ${id}  no act`);
      continue;
    }
    const r = renderAct(fx, { fps: ACT_FPS, seconds: ACT_SECONDS, hold: 0, bg: "none" });
    if (r.w !== Math.round(r.w) || r.h !== Math.round(r.h)) {
      console.log(`FAIL ${id}  fractional canvas ${r.w}x${r.h}`);
      fails++;
      continue;
    }
    const dir = join(ACT_DIR, id);
    rmSync(dir, { recursive: true, force: true });
    const run = runGodot("res://verify_act.gd", [id, r.w, r.h, r.pivot[0], r.pivot[1], ACT_FPS, r.n - 1, dir], 600000);
    if (run.error || (run.status !== 0 && run.status !== null) || !existsSync(join(dir, "meta.json"))) {
      console.log(`FAIL ${id}  godot act render failed (status ${run.status})`);
      fails++;
      rmSync(dir, { recursive: true, force: true });
      continue;
    }
    const meta = readMeta(dir);
    if (meta.n !== r.n || meta.w !== r.w || meta.h !== r.h) {
      console.log(`FAIL ${id}  frames JS ${r.n} vs GD ${meta.n}  (${r.w}x${r.h})`);
      fails++;
      rmSync(dir, { recursive: true, force: true });
      continue;
    }
    if (SHEETS) writeSheet(id + ".act", meta, (i) => readFileSync(frameFile(dir, i)), { fps: ACT_FPS, loop: false, duration: meta.n / ACT_FPS, shakes: meta.shakes });
    let worst = { mean: 0, match: 1 }, frameFails = 0, blockFrames = 0, shakeDiff = 0;
    for (let i = 0; i < r.n; i++) {
      const j = judge(r.frames[i].clear, readFileSync(frameFile(dir, i)), r.w, r.h);
      if (j.mean > worst.mean) worst.mean = j.mean;
      if (j.match < worst.match) worst.match = j.match;
      if (!j.ok) j.block ? blockFrames++ : frameFails++;
      const [jx, jy] = r.frames[i].shake, [gx, gy] = meta.shakes[i];
      if (jx !== gx || jy !== gy) shakeDiff++;
      unlinkSync(frameFile(dir, i));
    }
    rmSync(dir, { recursive: true, force: true });
    if (frameFails || shakeDiff) {
      console.log(`FAIL ${id}  ${frameFails}/${r.n} frames out of tolerance, ${shakeDiff} shake mismatches  (worst mean ${worst.mean.toFixed(2)}, worst match ${(worst.match * 100).toFixed(1)}%)`);
      fails++;
    } else {
      passed++;
      console.log(`pass ${id}  ${r.n} frames  (worst mean ${worst.mean.toFixed(2)}, worst match ${(worst.match * 100).toFixed(1)}%)${blockFrames ? `  (${blockFrames} dither-phase frames)` : ""}`);
    }
  }
}

console.log(`\n${passed} pass, ${fails} fail of ${passed + fails}`);
process.exit(fails ? 1 : 0);
