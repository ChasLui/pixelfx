#!/usr/bin/env node

import { existsSync, readdirSync, readFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { join } from "node:path";
import { ROOT, allIds, resolveIds, loadEffect } from "./lib/fxlib.mjs";

const GD_ROOT = join(ROOT, "godot");
const GD_ADDON = join(GD_ROOT, "addons", "pixelfx");
const GD_FX = join(GD_ADDON, "fx");

const argv = process.argv.slice(2);
const parseCheck = argv.includes("--parse");
const exprs = argv.filter((arg) => arg !== "--parse");

const jsIds = exprs.length ? resolveIds(exprs) : allIds();
const errors = [];

function listAllGdFiles(dir, out = []) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const full = join(dir, entry.name);
    if (entry.isDirectory()) listAllGdFiles(full, out);
    else if (entry.name.endsWith(".gd")) out.push(full);
  }
  return out;
}

if (!exprs.length) {
  const jsSet = new Set(jsIds);
  for (const cat of readdirSync(GD_FX, { withFileTypes: true })) {
    if (!cat.isDirectory()) continue;
    for (const file of readdirSync(join(GD_FX, cat.name))) {
      if (!file.endsWith(".gd") || file.startsWith("_")) continue;
      const id = `${cat.name}/${file.slice(0, -3)}`;
      if (!jsSet.has(id)) errors.push(`${id}: orphan Godot port without matching src/fx/${id}.js`);
    }
  }
}

for (const file of listAllGdFiles(GD_ROOT)) {
  const rel = file.slice(ROOT.length + 1);
  const src = readFileSync(file, "utf8");
  if (/meta\.has\(\s*["']act["']\s*\)/.test(src)) {
    errors.push(`${rel}: forbidden meta.has("act") — use ACT.act_of(mod)`);
  }
  for (const match of src.matchAll(/preload\(\s*"res:\/\/([^"]+)"\s*\)/g)) {
    const target = join(GD_ROOT, match[1]);
    if (!existsSync(target)) {
      errors.push(`${rel}: preload target res://${match[1]} does not exist`);
    }
  }
}

function checkGdSource(id, gdPath, mod, meta) {
  const rel = gdPath.slice(ROOT.length + 1);
  const src = readFileSync(gdPath, "utf8");

  if (/^\s*#/m.test(src)) {
    errors.push(`${rel}: comments are disallowed in ported effect files`);
  }
  if (/for\s+\w+\s+in\b[^\n]*\bR\.range\(/.test(src)) {
    errors.push(`${rel}: do not use R.range() in a for-loop header; use while to preserve per-iteration RNG consumption`);
  }
  if (/ground\s*=\s*func\s*\(\s*\)/.test(src)) {
    errors.push(`${rel}: ground callable must accept one parameter (_x) -> float`);
  }
  const checkFlyArity = (fnName, expectedArgs) => {
    const re = new RegExp(`\\bFLY\\.${fnName}\\s*\\(`, "g");
    let m;
    while ((m = re.exec(src)) !== null) {
      let depth = 1, i = m.index + m[0].length, lastComma = m.index + m[0].length;
      while (i < src.length && depth > 0) {
        const ch = src[i];
        if (ch === "(" || ch === "[" || ch === "{") depth++;
        else if (ch === ")" || ch === "]" || ch === "}") depth--;
        else if (ch === "," && depth === 1) lastComma = i + 1;
        i++;
      }
      const lastArg = src.slice(lastComma, i - 1).trim();
      const fm = lastArg.match(/^func\s*\(([^)]*)\)/);
      if (fm) {
        const args = fm[1].split(",").map((s) => s.trim()).filter(Boolean);
        if (args.length !== expectedArgs) {
          errors.push(`${rel}: FLY.${fnName}() callback must accept ${expectedArgs} parameters, got ${args.length}`);
        }
      }
    }
  };
  checkFlyArity("cycle", 4);
  checkFlyArity("stream", 4);
  checkFlyArity("burst", 2);
  for (const match of src.matchAll(/(?<![&|^~]\s*)0x([0-9a-fA-F]{8})\b/g)) {
    const hexVal = match[1].toUpperCase();
    if (hexVal !== "FFFFFFFF" && hexVal !== "00FFFFFF" && hexVal !== "FF000000" && hexVal !== "80000000") {
      errors.push(`${rel}: packed color literal 0x${match[1]} is forbidden; use C.rgb() or C.hex()`);
    }
  }

  const metaBlockMatch = src.match(/const\s+META\s*:=\s*\{([\s\S]*?)\n\}/);
  if (!metaBlockMatch) {
    errors.push(`${rel}: missing const META := { ... }`);
  } else {
    const block = metaBlockMatch[1];
    if (/^\s*act\s*=/m.test(block)) {
      errors.push(`${rel}: META must not define an act key; export const ACT := { ... }`);
    }
    const sizeMatch = block.match(/\bsize\s*=\s*Vector2i\(\s*([^,]+?)\s*,\s*([^)]+?)\s*\)/);
    if (!sizeMatch) {
      errors.push(`${rel}: META.size must be Vector2i(w, h)`);
    } else if (/^\d+$/.test(sizeMatch[1]) && /^\d+$/.test(sizeMatch[2])) {
      if (Number(sizeMatch[1]) !== meta.size[0] || Number(sizeMatch[2]) !== meta.size[1]) {
        errors.push(`${rel}: META.size Vector2i(${sizeMatch[1]}, ${sizeMatch[2]}) != JS [${meta.size[0]}, ${meta.size[1]}]`);
      }
    }
    const originMatch = block.match(/\borigin\s*=\s*Vector2i\(\s*([^,]+?)\s*,\s*([^)]+?)\s*\)/);
    if (!originMatch) {
      errors.push(`${rel}: META.origin must be Vector2i(x, y)`);
    } else if (/^-?\d+$/.test(originMatch[1]) && /^-?\d+$/.test(originMatch[2])) {
      if (Number(originMatch[1]) !== meta.origin[0] || Number(originMatch[2]) !== meta.origin[1]) {
        errors.push(`${rel}: META.origin Vector2i(${originMatch[1]}, ${originMatch[2]}) != JS [${meta.origin[0]}, ${meta.origin[1]}]`);
      }
    }
    const bgMatch = block.match(/\bbg\s*=\s*"([^"]+)"/);
    if (!bgMatch || bgMatch[1] !== meta.bg) {
      errors.push(`${rel}: META.bg ${JSON.stringify(bgMatch?.[1])} != JS ${JSON.stringify(meta.bg)}`);
    }
    const loopMatch = block.match(/\bloop\s*=\s*(true|false)/);
    const jsLoop = Boolean(meta.loop);
    if (loopMatch && (loopMatch[1] === "true") !== jsLoop) {
      errors.push(`${rel}: META.loop ${loopMatch[1]} != JS ${jsLoop}`);
    }
    const durMatch = block.match(/\bduration\s*=\s*([0-9.]+)/);
    if (durMatch && Math.abs(Number(durMatch[1]) - meta.duration) > 1e-6) {
      errors.push(`${rel}: META.duration ${durMatch[1]} != JS ${meta.duration}`);
    }
    const fpsMatch = block.match(/\bfps\s*=\s*([0-9.]+)/);
    if (fpsMatch && Math.abs(Number(fpsMatch[1]) - meta.fps) > 1e-6) {
      errors.push(`${rel}: META.fps ${fpsMatch[1]} != JS ${meta.fps}`);
    }
  }

  const hasGdAct = /\bconst\s+ACT\s*:?=/.test(src);
  if (Boolean(mod.act) !== hasGdAct) {
    errors.push(`${rel}: ACT export mismatch (JS has act=${Boolean(mod.act)}, GD has const ACT=${hasGdAct})`);
  }

  if (mod.create) {
    if (!/\bstatic\s+func\s+create\s*\(/.test(src)) {
      errors.push(`${rel}: simulated effect must define static func create(o)`);
    }
    const usesChain = /\bCH\.chain\s*\(/.test(src);
    if (!usesChain) {
      if (!/\bclass\s+Inst\b/.test(src)) {
        errors.push(`${rel}: simulated effect must define class Inst`);
      }
      if (!/\bfunc\s+update\s*\(/.test(src)) {
        errors.push(`${rel}: simulated effect Inst must define func update(dt)`);
      }
      const drawSig = src.match(/\bfunc\s+draw\s*\(([^)]*)\)/);
      if (!drawSig) {
        errors.push(`${rel}: simulated effect Inst must define func draw(p, t, o)`);
      } else if (drawSig[1].split(",").filter((s) => s.trim()).length !== 3) {
        errors.push(`${rel}: simulated effect Inst.draw must take 3 parameters (p, t, o)`);
      }
    }
  } else {
    if (!/\bstatic\s+func\s+draw\s*\(/.test(src)) {
      errors.push(`${rel}: pure effect must define static func draw(p, t, o)`);
    }
  }

  if (parseCheck) {
    const resPath = `res://addons/pixelfx/fx/${id}.gd`;
    const run = spawnSync(process.env.GODOT ?? "godot", ["--headless", "--path", GD_ROOT, "--check-only", "--script", resPath], {
      encoding: "utf8",
      timeout: 30000,
    });
    const combined = (run.stdout ?? "") + (run.stderr ?? "");
    if (run.status !== 0 || /SCRIPT ERROR|Parse Error/.test(combined)) {
      const detail = combined.split("\n").filter((line) => /SCRIPT ERROR|Parse Error|Invalid/.test(line)).slice(0, 5).join(" | ");
      errors.push(`${rel}: godot --check-only failed (${detail || `exit ${run.status}`})`);
    }
  }
}

for (const id of jsIds) {
  const gdPath = join(GD_FX, `${id}.gd`);
  if (!existsSync(gdPath)) {
    errors.push(`${id}: missing Godot port godot/addons/pixelfx/fx/${id}.gd`);
    continue;
  }
  const { mod, meta } = await loadEffect(id);
  checkGdSource(id, gdPath, mod, meta);
}

for (const cat of readdirSync(GD_FX, { withFileTypes: true })) {
  if (!cat.isDirectory()) continue;
  const libPath = join(GD_FX, cat.name, "_lib.gd");
  if (!existsSync(libPath)) continue;
  const src = readFileSync(libPath, "utf8");
  if (/^\s*#/m.test(src)) {
    errors.push(`godot/addons/pixelfx/fx/${cat.name}/_lib.gd: comments are disallowed`);
  }
}

if (errors.length) {
  for (const err of errors) console.error(`FAIL  ${err}`);
  console.error(`\n${errors.length} Godot lint issue(s) across ${jsIds.length} effects`);
  process.exit(1);
}

console.log(`godot lint ok: ${jsIds.length} effects checked${parseCheck ? " (with godot --check-only)" : ""}`);
