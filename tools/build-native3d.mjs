#!/usr/bin/env node
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { arch, platform } from "node:os";
import { join } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";

const NATIVE_DIR = join(ROOT, "godot", "addons", "pixelfx3d", "native");
const SRC = join(NATIVE_DIR, "pixelfx3d_native.cpp");

const plat = platform();
const cpu = arch();

let libName, libKey, compiler, flags;
if (plat === "darwin") {
  libName = `libpixelfx3d_native.macos.${cpu}.dylib`;
  libKey = "macos";
  compiler = process.env.CXX ?? "clang++";
  flags = [
    "-std=c++17",
    "-O3",
    "-fPIC",
    "-shared",
    "-fno-exceptions",
    "-fno-rtti",
    "-pthread",
    "-Wall",
    "-Wextra",
    "-Wno-unused-parameter",
    "-o",
    join(NATIVE_DIR, libName),
    SRC,
  ];
} else if (plat === "linux") {
  const gArch = cpu === "x64" ? "x86_64" : cpu;
  libName = `libpixelfx3d_native.linux.${gArch}.so`;
  libKey = `linux.${gArch}`;
  compiler = process.env.CXX ?? "g++";
  flags = [
    "-std=c++17",
    "-O3",
    "-fPIC",
    "-shared",
    "-fno-exceptions",
    "-fno-rtti",
    "-pthread",
    "-Wall",
    "-Wextra",
    "-Wno-unused-parameter",
    "-o",
    join(NATIVE_DIR, libName),
    SRC,
  ];
} else if (plat === "win32") {
  const gArch = cpu === "x64" ? "x86_64" : cpu;
  libName = `libpixelfx3d_native.windows.${gArch}.dll`;
  libKey = `windows.${gArch}`;
  compiler = process.env.CXX ?? "clang++";
  flags = [
    "-std=c++17",
    "-O3",
    "-shared",
    "-fno-exceptions",
    "-fno-rtti",
    "-pthread",
    "-Wall",
    "-Wextra",
    "-Wno-unused-parameter",
    "-o",
    join(NATIVE_DIR, libName),
    SRC,
  ];
} else {
  console.error(`build-native3d: unsupported platform ${plat}/${cpu}`);
  process.exit(1);
}

const r = spawnSync(compiler, flags, { stdio: "inherit" });
if (r.status !== 0) process.exit(r.status ?? 1);

const gdextPath = join(NATIVE_DIR, "pixelfx3d.gdextension");
const libs = new Map();
if (existsSync(gdextPath)) {
  const existing = readFileSync(gdextPath, "utf8");
  let inLibs = false;
  for (const rawLine of existing.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (line.startsWith("[")) {
      inLibs = line === "[libraries]";
      continue;
    }
    if (!inLibs || !line || line.startsWith(";") || line.startsWith("#")) continue;
    const eq = line.indexOf("=");
    if (eq > 0) {
      const k = line.slice(0, eq).trim();
      const v = line.slice(eq + 1).trim();
      if (k && v) libs.set(k, v);
    }
  }
}
libs.set(libKey, `"res://addons/pixelfx3d/native/${libName}"`);

const libLines = [...libs.entries()]
  .sort(([a], [b]) => a.localeCompare(b))
  .map(([k, v]) => `${k} = ${v}`)
  .join("\n");

const gdext = `[configuration]
entry_symbol = "pixelfx3d_native_init"
compatibility_minimum = "4.4"
reloadable = false

[libraries]
${libLines}
`;
writeFileSync(gdextPath, gdext);

const extDir = join(ROOT, "godot", ".godot");
mkdirSync(extDir, { recursive: true });
const extList = join(extDir, "extension_list.cfg");
const entry = "res://addons/pixelfx3d/native/pixelfx3d.gdextension";
const prev = existsSync(extList) ? readFileSync(extList, "utf8") : "";
if (!prev.split(/\r?\n/).includes(entry)) {
  writeFileSync(extList, (prev ? prev.trimEnd() + "\n" : "") + entry + "\n");
}
console.log(`built ${join("godot/addons/pixelfx3d/native", libName)} and pixelfx3d.gdextension`);
