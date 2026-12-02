#!/usr/bin/env node
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";

const OUT = join(ROOT, "dist", "gallery", "godot");
mkdirSync(OUT, { recursive: true });
const godot = process.env.GODOT ?? "godot";
const target = join(OUT, "index.html");
const r = spawnSync(godot, ["--headless", "--path", join(ROOT, "godot"), "--export-release", "Web", target], {
  encoding: "utf8",
  maxBuffer: 1 << 26,
});
const log = (r.stdout ?? "") + (r.stderr ?? "");
if (!existsSync(target)) {
  console.error(log.trim().split("\n").slice(-20).join("\n"));
  console.error("godot web export failed: needs godot 4.7 and the 4.7.2 export templates");
  process.exit(1);
}
for (const line of log.split("\n")) if (/ERROR|WARNING/i.test(line)) console.error(line);
console.log(`dist/gallery/godot built from ${target}`);
