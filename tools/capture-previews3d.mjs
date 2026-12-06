#!/usr/bin/env node
// Capture all 244 (or selected --fx) Godot 4.7 Metal 4.0 3D animated WebP previews
// into gallery/assets/previews3d/<cat>/<name>.webp.
//
// Usage:
//   node tools/capture-previews3d.mjs
//   node tools/capture-previews3d.mjs --workers 4 --resolution 256x160
//   node tools/capture-previews3d.mjs --fx=moves/earth-stomp,ice/frost-nova

import { existsSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { spawn } from "node:child_process";
import { join } from "node:path";
import os from "node:os";
import { ROOT } from "./lib/fxlib.mjs";
import { effects } from "../src/fx/index.js";

const GD_ROOT = join(ROOT, "godot");
const OUT_ROOT = join(ROOT, "gallery", "assets", "previews3d");
const DEFAULT_TMP_DIR = "/tmp/pixelfx_previews3d_tmp";
const FRAME_COUNT = 7;

function parseArgs(argv) {
  const opts = {
    workers: 4,
    resolution: "256x160",
    width: 256,
    height: 160,
    fx: null,
    quality: 62,
    tmpDir: DEFAULT_TMP_DIR,
    keepTmp: false,
    godot: null,
    help: false,
  };

  const appendFx = (val) => {
    if (!opts.fx) opts.fx = [];
    for (const part of String(val).split(",")) {
      const id = part.trim();
      if (id) opts.fx.push(id);
    }
  };

  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--help" || a === "-h") {
      opts.help = true;
    } else if (a === "--workers" && i + 1 < argv.length) {
      opts.workers = Math.max(1, Number.parseInt(argv[++i], 10) || 4);
    } else if (a.startsWith("--workers=")) {
      opts.workers = Math.max(1, Number.parseInt(a.slice("--workers=".length), 10) || 4);
    } else if (a === "--resolution" && i + 1 < argv.length) {
      opts.resolution = argv[++i];
    } else if (a.startsWith("--resolution=")) {
      opts.resolution = a.slice("--resolution=".length);
    } else if (a === "--fx" && i + 1 < argv.length) {
      appendFx(argv[++i]);
    } else if (a.startsWith("--fx=")) {
      appendFx(a.slice("--fx=".length));
    } else if (a === "--quality" && i + 1 < argv.length) {
      opts.quality = Math.max(1, Math.min(100, Number.parseInt(argv[++i], 10) || 62));
    } else if (a.startsWith("--quality=")) {
      opts.quality = Math.max(1, Math.min(100, Number.parseInt(a.slice("--quality=".length), 10) || 62));
    } else if (a === "--tmp" && i + 1 < argv.length) {
      opts.tmpDir = argv[++i];
    } else if (a.startsWith("--tmp=")) {
      opts.tmpDir = a.slice("--tmp=".length);
    } else if (a === "--keep-tmp") {
      opts.keepTmp = true;
    } else if (a === "--godot" && i + 1 < argv.length) {
      opts.godot = argv[++i];
    } else if (a.startsWith("--godot=")) {
      opts.godot = a.slice("--godot=".length);
    } else {
      throw new Error(`Unknown option: ${a}`);
    }
  }

  const m = /^(\d+)x(\d+)$/.exec(opts.resolution);
  if (!m) {
    throw new Error(`Invalid --resolution "${opts.resolution}" (expected WxH, e.g. 256x160)`);
  }
  opts.width = Number.parseInt(m[1], 10);
  opts.height = Number.parseInt(m[2], 10);
  if (opts.width < 16 || opts.height < 16) {
    throw new Error(`Resolution too small: ${opts.resolution}`);
  }
  return opts;
}

function detectGodotBinary(override) {
  if (override) return override;
  if (process.env.GODOT) return process.env.GODOT;
  const macApp = "/Applications/Godot.app/Contents/MacOS/Godot";
  if (existsSync(macApp)) return macApp;
  return "godot";
}

function sortedEffectIds() {
  return Object.keys(effects).sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
}

function spawnGodotWorker(godotBin, workerIdx, extraDemoArgs, opts) {
  const gdArgs = [
    "--path",
    GD_ROOT,
    "--rendering-driver",
    "metal",
    "--windowed",
    "--resolution",
    opts.resolution,
    "res://demo3d.tscn",
    "--",
    "--capture",
    opts.tmpDir,
    "--capture-previews",
    ...extraDemoArgs,
  ];

  return new Promise((resolve, reject) => {
    const t0 = performance.now();
    const child = spawn(godotBin, gdArgs, {
      cwd: ROOT,
      stdio: ["ignore", "pipe", "pipe"],
    });

    let stdout = "";
    let stderr = "";
    let capturedCount = 0;

    child.stdout.setEncoding("utf8");
    child.stdout.on("data", (chunk) => {
      stdout += chunk;
      for (const line of chunk.split("\n")) {
        if (line.startsWith("PREVIEW_OK ") || line.startsWith("CAPTURE_OK")) {
          capturedCount++;
        }
      }
    });

    child.stderr.setEncoding("utf8");
    child.stderr.on("data", (chunk) => {
      stderr += chunk;
    });

    child.on("error", (err) => {
      reject(new Error(`Worker ${workerIdx} spawn failed (${godotBin}): ${err.message}`));
    });

    child.on("close", (code, signal) => {
      const elapsedSec = ((performance.now() - t0) / 1000).toFixed(2);
      if (code !== 0) {
        const tail = `${stderr}\n${stdout}`.trim().slice(-2000);
        reject(
          new Error(
            `Worker ${workerIdx} exited with code=${code} signal=${signal ?? "none"} (${elapsedSec}s)\n${tail}`
          )
        );
        return;
      }
      resolve({ workerIdx, elapsedSec: Number(elapsedSec), capturedCount });
    });
  });
}

function encodeWebpsParallel(targetIds, opts) {
  const pyCode = `
import json, os, statistics, sys
from concurrent.futures import ProcessPoolExecutor
from PIL import Image

try:
    RESAMPLE = Image.Resampling.LANCZOS
except AttributeError:
    RESAMPLE = Image.LANCZOS


def encode_one(task):
    fx_id, tmp_dir, out_root, width, height, quality, frame_count, durations = task
    cat, name = fx_id.split("/", 1)
    stem = f"{cat}__{name}"
    frames = []
    for i in range(frame_count):
        p = os.path.join(tmp_dir, f"{stem}_{i}.png")
        if not os.path.isfile(p):
            raise FileNotFoundError(f"Missing frame {p} for {fx_id}")
        with Image.open(p) as im:
            im = im.convert("RGB")
            if im.size != (width, height):
                im = im.resize((width, height), RESAMPLE)
            frames.append(im.copy())

    out_dir = os.path.join(out_root, cat)
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, f"{name}.webp")
    frames[0].save(
        out_path,
        format="WEBP",
        save_all=True,
        append_images=frames[1:],
        duration=durations,
        loop=0,
        quality=quality,
        method=6,
        minimize_size=True,
    )
    return fx_id, os.path.getsize(out_path)


if __name__ == "__main__":
    cfg = json.loads(sys.stdin.read())
    ids = cfg["ids"]
    tasks = [
        (
            fx_id,
            cfg["tmp_dir"],
            cfg["out_root"],
            int(cfg["width"]),
            int(cfg["height"]),
            int(cfg["quality"]),
            int(cfg["frame_count"]),
            cfg["durations"],
        )
        for fx_id in ids
    ]
    max_workers = max(1, min(os.cpu_count() or 4, len(tasks)))
    sizes = []
    with ProcessPoolExecutor(max_workers=max_workers) as pool:
        for fx_id, sz in pool.map(encode_one, tasks):
            sizes.append(sz)

    kb = [s / 1024.0 for s in sizes]
    report = {
        "count": len(sizes),
        "total_bytes": sum(sizes),
        "total_mb": sum(sizes) / (1024.0 * 1024.0),
        "min_kb": min(kb) if kb else 0.0,
        "median_kb": statistics.median(kb) if kb else 0.0,
        "max_kb": max(kb) if kb else 0.0,
    }
    print("ENCODE_JSON:" + json.dumps(report))
`;

  const scriptPath = join(opts.tmpDir, "_encode_webp.py");
  writeFileSync(scriptPath, pyCode, "utf8");

  const payload = JSON.stringify({
    ids: targetIds,
    tmp_dir: opts.tmpDir,
    out_root: OUT_ROOT,
    width: opts.width,
    height: opts.height,
    quality: opts.quality,
    frame_count: FRAME_COUNT,
    durations: [135, 135, 135, 135, 135, 135, 190],
  });

  return new Promise((resolve, reject) => {
    const child = spawn("python3", [scriptPath], {
      cwd: ROOT,
      stdio: ["pipe", "pipe", "pipe"],
    });

    let stdout = "";
    let stderr = "";
    child.stdout.setEncoding("utf8");
    child.stderr.setEncoding("utf8");
    child.stdout.on("data", (d) => (stdout += d));
    child.stderr.on("data", (d) => (stderr += d));
    child.on("error", (err) => reject(new Error(`Python encoder spawn failed: ${err.message}`)));
    child.on("close", (code) => {
      if (code !== 0) {
        reject(new Error(`Python encoder failed (code=${code}):\n${stderr || stdout}`));
        return;
      }
      const line = stdout.split("\n").find((l) => l.startsWith("ENCODE_JSON:"));
      if (!line) {
        reject(new Error(`Python encoder produced no ENCODE_JSON line:\n${stdout}\n${stderr}`));
        return;
      }
      resolve(JSON.parse(line.slice("ENCODE_JSON:".length)));
    });
    child.stdin.end(payload);
  });
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  if (opts.help) {
    console.log(
      [
        "Usage: node tools/capture-previews3d.mjs [options]",
        "",
        "Options:",
        "  --workers N          Parallel Godot Metal workers (default: 4)",
        "  --resolution WxH     Viewport & WebP output size (default: 256x160)",
        "  --fx id1,id2,...     Capture only specific effect IDs (e.g. moves/earth-stomp,ice/frost-nova)",
        "  --quality N          WebP quality 1..100 (default: 62)",
        "  --tmp DIR            Temporary PNG directory (default: /tmp/pixelfx_previews3d_tmp)",
        "  --keep-tmp           Do not delete temporary PNG directory after encoding",
        "  --godot PATH         Explicit Godot binary path",
      ].join("\n")
    );
    return;
  }

  const allIds = sortedEffectIds();
  const idSet = new Set(allIds);
  let targetIds = allIds;

  if (opts.fx && opts.fx.length > 0) {
    const seen = new Set();
    targetIds = [];
    for (const id of opts.fx) {
      if (!idSet.has(id)) {
        throw new Error(`Unknown effect ID in --fx: "${id}"`);
      }
      if (!seen.has(id)) {
        seen.add(id);
        targetIds.push(id);
      }
    }
  }

  const godotBin = detectGodotBinary(opts.godot);
  const workerCount = Math.min(opts.workers, targetIds.length);
  const isFullBatch = !opts.fx || opts.fx.length === 0;

  console.log(
    `[capture-previews3d] target=${targetIds.length}/${allIds.length} effects | workers=${workerCount} | res=${opts.resolution} | quality=${opts.quality}`
  );
  console.log(`[capture-previews3d] godot=${godotBin}`);
  console.log(`[capture-previews3d] tmp=${opts.tmpDir} -> out=${OUT_ROOT}`);

  rmSync(opts.tmpDir, { recursive: true, force: true });
  mkdirSync(opts.tmpDir, { recursive: true });
  mkdirSync(OUT_ROOT, { recursive: true });

  const tStart = performance.now();
  try {
    const workerPromises = [];

    if (isFullBatch) {
      const total = allIds.length;
      const chunk = Math.ceil(total / workerCount);
      for (let w = 0; w < workerCount; w++) {
        const start = w * chunk;
        const end = Math.min(total, start + chunk);
        if (start >= end) break;
        console.log(`  [worker ${w + 1}/${workerCount}] --capture-range=${start}:${end} (${end - start} effects)`);
        workerPromises.push(
          spawnGodotWorker(godotBin, w + 1, [`--capture-range=${start}:${end}`], opts)
        );
      }
    } else {
      const chunk = Math.ceil(targetIds.length / workerCount);
      for (let w = 0; w < workerCount; w++) {
        const slice = targetIds.slice(w * chunk, (w + 1) * chunk);
        if (slice.length === 0) break;
        console.log(`  [worker ${w + 1}/${workerCount}] --fx=${slice.join(",")} (${slice.length} effects)`);
        workerPromises.push(
          spawnGodotWorker(godotBin, w + 1, [`--fx=${slice.join(",")}`], opts)
        );
      }
    }

    const captureResults = await Promise.all(workerPromises);
    const captureSec = ((performance.now() - tStart) / 1000).toFixed(2);
    console.log(
      `[capture-previews3d] Godot capture finished in ${captureSec}s (${captureResults
        .map((r) => `w${r.workerIdx}:${r.elapsedSec}s`)
        .join(", ")})`
    );

    const tEncode = performance.now();
    const report = await encodeWebpsParallel(targetIds, opts);
    const encodeSec = ((performance.now() - tEncode) / 1000).toFixed(2);
    const totalSec = ((performance.now() - tStart) / 1000).toFixed(2);

    console.log(
      `[capture-previews3d] Encoded ${report.count} animated WebPs in ${encodeSec}s (total ${totalSec}s, ${os.cpus().length} CPU threads)`
    );
    console.log(
      `[capture-previews3d] Size: total=${report.total_mb.toFixed(2)} MB | min=${report.min_kb.toFixed(1)} KB | median=${report.median_kb.toFixed(1)} KB | max=${report.max_kb.toFixed(1)} KB`
    );
  } finally {
    if (!opts.keepTmp) {
      rmSync(opts.tmpDir, { recursive: true, force: true });
    }
  }
}

main().catch((err) => {
  console.error(`[capture-previews3d] ERROR: ${err.message}`);
  process.exit(1);
});
