#!/usr/bin/env node
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { arch, platform } from "node:os";
import { join } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";

const NATIVE_DIR = join(ROOT, "godot", "addons", "pixelfx", "native");
const SRC = join(NATIVE_DIR, "pixelfx_native.cpp");

const plat = platform();
const cpu = arch();

let libName, libKey, compiler, flags;
if (plat === "darwin") {
  libName = `libpixelfx_native.macos.${cpu}.dylib`;
  libKey = "macos";
  compiler = process.env.CXX ?? "clang++";
  flags = ["-std=c++17", "-O3", "-fPIC", "-shared", "-fno-exceptions", "-fno-rtti", "-o", join(NATIVE_DIR, libName), SRC];
} else if (plat === "linux") {
  const gArch = cpu === "x64" ? "x86_64" : cpu;
  libName = `libpixelfx_native.linux.${gArch}.so`;
  libKey = `linux.${gArch}`;
  compiler = process.env.CXX ?? "g++";
  flags = ["-std=c++17", "-O3", "-fPIC", "-shared", "-fno-exceptions", "-fno-rtti", "-o", join(NATIVE_DIR, libName), SRC];
} else {
  console.error(`build-native: unsupported platform ${plat}/${cpu}`);
  process.exit(1);
}

const r = spawnSync(compiler, flags, { stdio: "inherit" });
if (r.status !== 0) process.exit(r.status ?? 1);

const gdext = `[configuration]
entry_symbol = "pixelfx_native_init"
compatibility_minimum = "4.3"
reloadable = false

[libraries]
${libKey} = "res://addons/pixelfx/native/${libName}"
`;
writeFileSync(join(NATIVE_DIR, "pixelfx.gdextension"), gdext);
const extDir = join(ROOT, "godot", ".godot");
mkdirSync(extDir, { recursive: true });
const extList = join(extDir, "extension_list.cfg");
const entry = "res://addons/pixelfx/native/pixelfx.gdextension";
const prev = existsSync(extList) ? readFileSync(extList, "utf8") : "";
if (!prev.split(/\r?\n/).includes(entry)) {
  writeFileSync(extList, (prev ? prev.trimEnd() + "\n" : "") + entry + "\n");
}
console.log(`built ${join("godot/addons/pixelfx/native", libName)} and pixelfx.gdextension`);
