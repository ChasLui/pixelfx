#!/usr/bin/env node

import { writeFileSync, mkdirSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { dirname, join } from "node:path";
import os from "node:os";
import { ROOT } from "./lib/fxlib.mjs";

const GD_ROOT = join(ROOT, "godot");
const GODOT = process.env.GODOT ?? "godot";

const argv = process.argv.slice(2);
let count = 244;
let warmup = 5;
let iters = 30;
let jsonOut = false;
let useMetal = false;
let outFile = null;

for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  if (a === "--count" && i + 1 < argv.length) count = Math.max(1, Number(argv[++i]));
  else if (a === "--warmup" && i + 1 < argv.length) warmup = Math.max(1, Number(argv[++i]));
  else if (a === "--iters" && i + 1 < argv.length) iters = Math.max(2, Number(argv[++i]));
  else if (a === "--metal") useMetal = true;
  else if (a === "--json") jsonOut = true;
  else if (a === "--out" && i + 1 < argv.length) outFile = argv[++i];
}

function cmdOutput(cmd, args) {
  const r = spawnSync(cmd, args, { cwd: ROOT, encoding: "utf8", timeout: 10000 });
  return (r.stdout ?? "").trim();
}

const gitSha = cmdOutput("git", ["rev-parse", "HEAD"]) || "unknown";
const godotVersion = cmdOutput(GODOT, ["--version"]) || "unknown";
const cpus = os.cpus();
const envInfo = {
  git_sha: gitSha,
  godot_version: godotVersion,
  driver: useMetal ? "metal" : "headless",
  platform: `${os.platform()} ${os.release()} (${os.arch()})`,
  cpu: cpus.length ? `${cpus[0].model} (${cpus.length} cores)` : "unknown",
  timestamp: new Date().toISOString(),
};

const gdArgs = [
  ...(useMetal
    ? ["--position", "-2000,-2000", "--resolution", "320x240", "--rendering-driver", "metal"]
    : ["--headless"]),
  "--path",
  GD_ROOT,
  "-s",
  "res://bench_3d.gd",
  "--",
  "--count",
  String(count),
  "--warmup",
  String(warmup),
  "--iters",
  String(iters),
];

const run = spawnSync(GODOT, gdArgs, {
  encoding: "utf8",
  timeout: 300000,
  maxBuffer: 16 * 1024 * 1024,
});

const combined = `${run.stdout ?? ""}\n${run.stderr ?? ""}`;
const jsonLine = combined.split("\n").find((line) => line.startsWith("BENCH3D_JSON:"));

if (!jsonLine) {
  console.error("BENCH3D FAILED: no BENCH3D_JSON output from Godot");
  if (run.error) console.error(`Spawn error: ${run.error.message}`);
  if (run.stderr) console.error(run.stderr.slice(0, 2000));
  if (run.stdout) console.error(run.stdout.slice(0, 2000));
  process.exit(1);
}

const report = JSON.parse(jsonLine.slice("BENCH3D_JSON:".length));
const full = { environment: envInfo, benchmark: report };

if (outFile) {
  mkdirSync(dirname(outFile), { recursive: true });
  writeFileSync(outFile, JSON.stringify(full, null, 2) + "\n");
}

if (jsonOut) {
  console.log(JSON.stringify(full, null, 2));
} else {
  const m = report.modes;
  const sp = report.speedups;
  const fmt = (v, d = 3) => Number(v).toFixed(d);
  const pad = (s, w) => String(s).padEnd(w);
  const rpad = (s, w) => String(s).padStart(w);

  console.log(`\nPixelfx3D Benchmark (${report.fx_count} simultaneous 3D effects, ABC-CBA interleaved)`);
  console.log(`  Commit : ${envInfo.git_sha}`);
  console.log(`  Godot  : ${envInfo.godot_version}`);
  console.log(`  Driver : ${useMetal ? "metal (real GPU MultiMesh upload)" : "headless (Dummy RenderingServer)"}`);
  console.log(`  Host   : ${envInfo.cpu} | ${envInfo.platform}`);
  console.log(`  Method : ${report.warmup} warmup + ${report.iters_per_mode} measured ticks/mode (dt=1/60s)`);
  console.log(`  Note   : CPU step + MultiMesh upload; Native uses P-core worker pool vs single-threaded GDScript\n`);

  const header =
    pad("Mode", 28) +
    rpad("Median ms", 11) +
    rpad("Mean ms", 10) +
    rpad("P95 ms", 10) +
    rpad("Instances", 11) +
    rpad("Nodes", 9) +
    rpad("Draws", 8);
  console.log(header);
  console.log("-".repeat(header.length));

  const rows = [
    ["A. Naive Node3D (GDScript)", m.naive],
    ["B. MultiMesh (GDScript)", m.gd_mm],
    ["C. MultiMesh (C++17 Native)", m.native],
  ];
  for (const [label, r] of rows) {
    console.log(
      pad(label, 28) +
        rpad(fmt(r.median_ms), 11) +
        rpad(fmt(r.mean_ms), 10) +
        rpad(fmt(r.p95_ms), 10) +
        rpad(Math.round(r.avg_instances), 11) +
        rpad(r.node_count, 9) +
        rpad(r.draw_calls, 8)
    );
  }
  console.log("-".repeat(header.length));
  console.log(`  Speedup (Naive / C++17 Native)    : ${fmt(sp.naive_vs_native, 2)}x`);
  console.log(`  Speedup (GD-MM / C++17 Native)    : ${fmt(sp.gd_mm_vs_native, 2)}x`);
  console.log(`  Speedup (Naive / GD-MultiMesh)    : ${fmt(sp.naive_vs_gd_mm, 2)}x`);
  console.log(`  Node reduction (Naive -> Native)  : ${m.naive.node_count} -> ${m.native.node_count} (${fmt(m.naive.node_count / Math.max(1, m.native.node_count), 1)}x)`);
  console.log(`  Draw reduction (Naive -> Native)  : ${m.naive.draw_calls} -> ${m.native.draw_calls} (${fmt(m.naive.draw_calls / Math.max(1, m.native.draw_calls), 1)}x)`);
  if (report.instance_parity) {
    const p = report.instance_parity;
    console.log(`  Instance parity (max diff)        : ${fmt(p.max_diff_pct, 2)}% (${p.within_5pct ? "PASS <= 5%" : "FAIL > 5%"})\n`);
  } else {
    console.log("");
  }
}

if (run.status !== 0 || report.errors?.length || !report.native_used || report.modes.native.avg_instances <= 0) {
  if (report.errors?.length) {
    for (const e of report.errors) console.error(`FAIL  ${e}`);
  }
  process.exit(1);
}
