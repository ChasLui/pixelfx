#!/usr/bin/env node

import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";

const DOC_CANDIDATES = [
  "AGENTS.md",
  "README.md",
  "docs/CATALOG.md",
];

const errors = [];
const pkg = JSON.parse(readFileSync(join(ROOT, "package.json"), "utf8"));
const npmScripts = new Set(Object.keys(pkg.scripts ?? {}));
let checkedFiles = 0;
let checkedCommands = 0;
let checkedPaths = 0;

for (const rel of DOC_CANDIDATES) {
  const full = join(ROOT, rel);
  if (!existsSync(full)) continue;
  checkedFiles++;
  const text = readFileSync(full, "utf8");

  for (const match of text.matchAll(/node\s+(tools\/[a-z0-9/_-]+\.mjs)\b/g)) {
    checkedCommands++;
    const scriptRel = match[1];
    if (!existsSync(join(ROOT, scriptRel))) {
      errors.push(`${rel}: referenced command script ${scriptRel} does not exist`);
    }
  }

  for (const match of text.matchAll(/\bnpm\s+run\s+([a-z0-9:_-]+)\b/g)) {
    checkedCommands++;
    const scriptName = match[1];
    if (!npmScripts.has(scriptName)) {
      errors.push(`${rel}: referenced npm script "npm run ${scriptName}" does not exist in package.json`);
    }
  }

  for (const match of text.matchAll(/`((?:src|tools|docs|godot|skills|\.agents|gallery)\/[A-Za-z0-9_./-]+\.(?:js|mjs|gd|md|json|cfg|tscn|html|css|jpg))`/g)) {
    const refPath = match[1];
    if (refPath.includes("<") || refPath.includes("*") || refPath.includes("my-spell")) continue;
    checkedPaths++;
    if (!existsSync(join(ROOT, refPath))) {
      errors.push(`${rel}: referenced path ${refPath} does not exist`);
    }
  }

  for (const match of text.matchAll(/res:\/\/([A-Za-z0-9_./-]+\.(?:gd|tscn|json))/g)) {
    const resRel = match[1];
    if (resRel.includes("<") || resRel.includes("*")) continue;
    checkedPaths++;
    if (!existsSync(join(ROOT, "godot", resRel))) {
      errors.push(`${rel}: referenced Godot resource res://${resRel} does not exist`);
    }
  }

  for (const match of text.matchAll(/\[[^\]]+\]\(([^)#:\s]+(?:\.md|\.html|\.js|\.mjs|\.gd|\.ts|\.json|\.jpg|\.png|\.gif))\)/g)) {
    const linkTarget = match[1];
    if (linkTarget.startsWith("http") || linkTarget.startsWith("#")) continue;
    checkedPaths++;
    const resolved = resolve(dirname(full), linkTarget);
    if (!existsSync(resolved)) {
      errors.push(`${rel}: broken markdown link target "${linkTarget}"`);
    }
  }
}

if (errors.length) {
  for (const err of errors) console.error(`FAIL  ${err}`);
  console.error(`\n${errors.length} doc verification error(s)`);
  process.exit(1);
}

console.log(`docs ok: ${checkedFiles} files, ${checkedCommands} commands, ${checkedPaths} paths verified`);
