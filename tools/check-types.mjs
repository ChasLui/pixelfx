#!/usr/bin/env node
// Verify src/core/types.d.ts declares every runtime export of src/core/index.js (no missing or stale exports).

import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";
import * as core from "../src/core/index.js";

const dtsPath = join(ROOT, "src", "core", "types.d.ts");
const dts = readFileSync(dtsPath, "utf8");

const runtimeExports = new Set(Object.keys(core));
const declaredExports = new Set();
for (const m of dts.matchAll(/^export\s+declare\s+(?:const|function|class)\s+([A-Za-z0-9_]+)\b/gm)) {
  declaredExports.add(m[1]);
}

const errors = [];
for (const name of [...runtimeExports].sort()) {
  if (!declaredExports.has(name)) {
    errors.push(`src/core/types.d.ts: missing declaration for runtime export "${name}"`);
  }
}
for (const name of [...declaredExports].sort()) {
  if (!runtimeExports.has(name)) {
    errors.push(`src/core/types.d.ts: declared "${name}" is not exported by src/core/index.js`);
  }
}

if (errors.length) {
  for (const err of errors) console.error(`FAIL  ${err}`);
  console.error(`\n${errors.length} type coverage error(s)`);
  process.exit(1);
}

console.log(`types ok: ${runtimeExports.size}/${runtimeExports.size} core exports declared in src/core/types.d.ts`);
