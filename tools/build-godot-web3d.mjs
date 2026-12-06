#!/usr/bin/env node
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readFileSync, rmSync, statSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";
import { injectWeb3dMobileShell } from "./web3d-mobile-shell.mjs";

const NATIVE_DIR = join(ROOT, "godot", "addons", "pixelfx3d", "native");
const NATIVE_SRC = join(NATIVE_DIR, "pixelfx3d_native.cpp");
const WEB_WASM = join(NATIVE_DIR, "libpixelfx3d_native.web.wasm32.nothreads.wasm");
const GDEXT_CFG = join(NATIVE_DIR, "pixelfx3d.gdextension");
const disableNativeWeb = process.env.PFX3D_NO_NATIVE === "1" || process.env.GODOT_WEB3D_NATIVE === "0";

if (
  !disableNativeWeb &&
  existsSync(NATIVE_SRC) &&
  (!existsSync(WEB_WASM) || statSync(NATIVE_SRC).mtimeMs > statSync(WEB_WASM).mtimeMs)
) {
  spawnSync(process.execPath, [join(ROOT, "tools", "build-native3d.mjs"), "--web-only"], {
    stdio: "inherit",
  });
}

const hasWebNative =
  !disableNativeWeb &&
  existsSync(WEB_WASM) &&
  existsSync(GDEXT_CFG) &&
  readFileSync(GDEXT_CFG, "utf8").includes("web.release.wasm32");
const preset = hasWebNative ? "Web3DNative" : "Web3D";

const OUT = join(ROOT, "dist", "gallery", "godot3d");
rmSync(OUT, { recursive: true, force: true });
mkdirSync(OUT, { recursive: true });
const godot = process.env.GODOT ?? "godot";
const target = join(OUT, "index.html");
const r = spawnSync(godot, ["--headless", "--path", join(ROOT, "godot"), "--export-release", preset, target], {
  encoding: "utf8",
  maxBuffer: 1 << 26,
});
const log = (r.stdout ?? "") + (r.stderr ?? "");
if (r.status !== 0 || !existsSync(target)) {
  console.error(log.trim().split("\n").slice(-20).join("\n"));
  console.error("godot web3d export failed: needs godot 4.7 and the 4.7.2 export templates");
  process.exit(1);
}
for (const line of log.split("\n")) if (/ERROR|WARNING/i.test(line)) console.error(line);
injectWeb3dMobileShell(target);
console.log(`dist/gallery/godot3d built from ${target} (preset=${preset})`);
