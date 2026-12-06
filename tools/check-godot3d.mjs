#!/usr/bin/env node

import { existsSync, readdirSync, readFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { join } from "node:path";
import { ROOT, allIds, resolveIds, loadEffect } from "./lib/fxlib.mjs";

const GD_ROOT = join(ROOT, "godot");
const GD_ADDON = join(GD_ROOT, "addons", "pixelfx3d");
const GD_FX = join(GD_ADDON, "fx");

const argv = process.argv.slice(2);
const parseCheck = argv.includes("--parse");
const requireNative = argv.includes("--require-native");
const jsonOut = argv.includes("--json");
const exprs = argv.filter((arg) => !arg.startsWith("--"));

const jsIds = exprs.length ? resolveIds(exprs) : allIds();
const errors = [];

function listAllGdFiles(dir, out = []) {
  if (!existsSync(dir)) return out;
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const full = join(dir, entry.name);
    if (entry.isDirectory()) listAllGdFiles(full, out);
    else if (entry.name.endsWith(".gd")) out.push(full);
  }
  return out;
}

if (!existsSync(GD_FX)) {
  errors.push(`missing 3D effects directory: godot/addons/pixelfx3d/fx`);
} else if (!exprs.length) {
  const jsSet = new Set(jsIds);
  for (const cat of readdirSync(GD_FX, { withFileTypes: true })) {
    if (!cat.isDirectory()) continue;
    for (const file of readdirSync(join(GD_FX, cat.name))) {
      if (!file.endsWith(".gd") || file.startsWith("_")) continue;
      const id = `${cat.name}/${file.slice(0, -3)}`;
      if (!jsSet.has(id)) {
        errors.push(`${id}: orphan 3D effect without matching src/fx/${id}.js`);
      }
    }
  }
}

const EXTRA_3D_SCRIPTS = ["bench_3d.gd", "verify_3d.gd", "demo3d.gd"].map((f) => join(GD_ROOT, f));
const preloadFiles = [...listAllGdFiles(GD_ADDON)];
for (const extra of EXTRA_3D_SCRIPTS) {
  if (!existsSync(extra)) {
    errors.push(`missing 3D script: ${extra.slice(ROOT.length + 1)}`);
  } else {
    preloadFiles.push(extra);
  }
}

for (const file of preloadFiles) {
  const rel = file.slice(ROOT.length + 1);
  const src = readFileSync(file, "utf8");
  for (const match of src.matchAll(/preload\(\s*"res:\/\/([^"]+)"\s*\)/g)) {
    const target = join(GD_ROOT, match[1]);
    if (!existsSync(target)) {
      errors.push(`${rel}: preload target res://${match[1]} does not exist`);
    }
  }
  if (file.startsWith(GD_ADDON)) {
    for (const [idx, line] of src.split("\n").entries()) {
      const code = line.replace(/#.*$/, "");
      if (/\bRigidBody3D\b/.test(code)) {
        errors.push(`${rel}:${idx + 1}: RigidBody3D is forbidden in pixelfx3d (must remain zero-RigidBody3D SOA for WebGL2 + Metal safety)`);
      }
    }
  }
}

const exportPresetsPath = join(GD_ROOT, "export_presets.cfg");
if (existsSync(exportPresetsPath)) {
  const presetsText = readFileSync(exportPresetsPath, "utf8");
  const blocks = presetsText.split(/(?=^\[preset\.\d+\])/m).filter((b) => b.startsWith("[preset."));
  for (const block of blocks) {
    const name = block.match(/^name="([^"]+)"/m)?.[1];
    const ex = block.match(/^exclude_filter="([^"]*)"/m)?.[1] ?? "";
    if (name === "Web" && !ex.includes("addons/pixelfx3d/*")) {
      errors.push(`godot/export_presets.cfg: preset "Web" must exclude addons/pixelfx3d/*`);
    }
    if ((name === "Web3D" || name === "Web3DNative") && !ex.includes("addons/pixelfx/*")) {
      errors.push(`godot/export_presets.cfg: preset "${name}" must exclude addons/pixelfx/*`);
    }
  }
}

let presentCount = 0;
for (const id of jsIds) {
  const gdPath = join(GD_FX, `${id}.gd`);
  if (!existsSync(gdPath)) {
    errors.push(`${id}: missing 3D effect godot/addons/pixelfx3d/fx/${id}.gd`);
    continue;
  }
  presentCount++;
  const rel = gdPath.slice(ROOT.length + 1);
  const src = readFileSync(gdPath, "utf8");
  if (!/\bconst\s+META\s*:?=/.test(src)) {
    errors.push(`${rel}: missing const META`);
  } else {
    const { meta } = await loadEffect(id);
    const loopMatch = src.match(/"loop"\s*:\s*(true|false)/);
    if (!loopMatch) {
      errors.push(`${rel}: META missing "loop" boolean`);
    } else if ((loopMatch[1] === "true") !== Boolean(meta.loop)) {
      errors.push(`${rel}: META.loop ${loopMatch[1]} != JS ${Boolean(meta.loop)}`);
    }
  }
  if (!/\bstatic\s+func\s+spec\s*\(\s*\)/.test(src)) {
    errors.push(`${rel}: missing static func spec()`);
  }
  if (!src.includes("addons/pixelfx3d/core/schema.gd")) {
    errors.push(`${rel}: must reference addons/pixelfx3d/core/schema.gd`);
  }
}

let runtimeReport = null;
if (parseCheck && errors.length === 0) {
  const gdArgs = ["--headless", "--path", GD_ROOT, "-s", "res://verify_3d.gd", "--"];
  if (exprs.length) {
    gdArgs.push("--ids", jsIds.join(","));
  }
  if (requireNative) {
    gdArgs.push("--require-native");
  }
  const run = spawnSync(process.env.GODOT ?? "godot", gdArgs, {
    encoding: "utf8",
    timeout: 120000,
    maxBuffer: 16 * 1024 * 1024,
  });
  if (run.error) {
    errors.push(`failed to spawn godot (${process.env.GODOT ?? "godot"}): ${run.error.message}`);
  }
  const combined = `${run.stdout ?? ""}\n${run.stderr ?? ""}`;
  const jsonLine = combined
    .split("\n")
    .find((line) => line.startsWith("VERIFY3D_JSON:"));
  if (jsonLine) {
    try {
      runtimeReport = JSON.parse(jsonLine.slice("VERIFY3D_JSON:".length));
    } catch (e) {
      errors.push(`verify_3d.gd produced invalid JSON: ${e.message}`);
    }
  }
  const scriptErrs = combined
    .split("\n")
    .filter((line) => /SCRIPT ERROR|Parse Error|Compile Error/.test(line));
  for (const se of scriptErrs.slice(0, 20)) {
    errors.push(`godot: ${se.trim()}`);
  }
  if (runtimeReport?.errors?.length) {
    for (const re of runtimeReport.errors) {
      errors.push(re);
    }
  }
  if (run.status !== 0 && errors.length === 0) {
    errors.push(`godot verify_3d.gd exited with status ${run.status ?? "null"}`);
  }
}

const result = {
  ok: errors.length === 0,
  checked: jsIds.length,
  present: presentCount,
  parseCheck,
  runtime: runtimeReport,
  errors,
};

if (jsonOut) {
  console.log(JSON.stringify(result, null, 2));
} else if (errors.length) {
  for (const err of errors.slice(0, 50)) {
    console.error(`FAIL  ${err}`);
  }
  if (errors.length > 50) {
    console.error(`... and ${errors.length - 50} more error(s)`);
  }
  console.error(`\n${errors.length} Godot 3D check issue(s) across ${jsIds.length} effects`);
} else if (parseCheck && runtimeReport) {
  console.log(
    `godot3d check ok: ${runtimeReport.compiled}/${jsIds.length} effects verified ` +
      `(gd_prims=${runtimeReport.gd_total_prims}, native=${runtimeReport.native_available}` +
      `${runtimeReport.native_available ? `, native_prims=${runtimeReport.native_total_prims}` : ""}, 0 NaN/Inf)`
  );
} else {
  console.log(`godot3d static check ok: ${presentCount}/${jsIds.length} effects present`);
}

if (errors.length) {
  process.exit(1);
}
