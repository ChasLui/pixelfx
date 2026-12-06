#!/usr/bin/env node
// Bundle the gallery into dist/gallery (a static site: GitHub Pages or any host) and dist/page (one page plus
// one script, fonts inlined, for hosts that take a page body).
//
//   node tools/index.mjs && node tools/build-gallery.mjs

import { build } from "esbuild";
import { spawnSync } from "node:child_process";
import { readFileSync, writeFileSync, mkdirSync, cpSync, existsSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";

const G = join(ROOT, "gallery"), OUT = join(ROOT, "dist", "gallery"), PAGE = join(ROOT, "dist", "page");
mkdirSync(OUT, { recursive: true });
mkdirSync(PAGE, { recursive: true });

await build({ entryPoints: [join(G, "app.js")], bundle: true, format: "esm", minify: true, outfile: join(OUT, "app.js"), legalComments: "none" });
cpSync(join(G, "fonts"), join(OUT, "fonts"), { recursive: true });
writeFileSync(join(OUT, "style.css"), readFileSync(join(G, "style.css")));
writeFileSync(join(OUT, "index.html"), readFileSync(join(G, "index.html")));
for (const name of ["docs.html", "docs.css", "docs.js"]) {
  const src = join(G, name);
  if (existsSync(src)) writeFileSync(join(OUT, name), readFileSync(src));
}
if (existsSync(join(G, "assets"))) {
  cpSync(join(G, "assets"), join(OUT, "assets"), { recursive: true });
  cpSync(join(G, "assets"), join(PAGE, "assets"), { recursive: true });
}

// the one-page version: <title> and <style> first, then the body markup, the font as a data URI
const html = readFileSync(join(G, "index.html"), "utf8");
const body = html.slice(html.indexOf("<!--BODY-->") + 11, html.indexOf("<!--/BODY-->"));
const font = readFileSync(join(G, "fonts", "PatchPixel-Regular.woff2")).toString("base64");
const css = readFileSync(join(G, "style.css"), "utf8").replace("url(fonts/PatchPixel-Regular.woff2)", `url(data:font/woff2;base64,${font})`);
writeFileSync(
  join(PAGE, "index.html"),
  [
    "<title>pixelfx</title>",
    '<meta name="claude:viewport-fit-sides" content="cover">',
    '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cinzel:wght@400;500;600;700&family=Funnel+Sans:wght@400;500&family=Red+Hat+Mono:wght@400;500&display=swap">',
    `<style>\n${css}\n</style>`,
    body.trim(),
    '<script type="module" src="app.js"></script>',
  ].join("\n"),
);
cpSync(join(OUT, "app.js"), join(PAGE, "app.js"));
const godot = process.env.GODOT ?? "godot";
const strict = process.env.GODOT_WEB === "strict";
if (spawnSync(godot, ["--version"], { encoding: "utf8" }).status === 0) {
  for (const [name, script] of [
    ["dist/gallery/godot", "build-godot-web.mjs"],
    ["dist/gallery/godot3d", "build-godot-web3d.mjs"],
  ]) {
    const r = spawnSync(process.execPath, [join(ROOT, "tools", script)], { encoding: "utf8" });
    process.stdout.write(r.stdout ?? "");
    if (r.status !== 0) {
      const why = (r.stderr ?? "").trim().split("\n").pop();
      if (strict) { console.error(r.stderr); process.exit(r.status ?? 1); }
      console.log(`${name} skipped: ${why}`);
    }
  }
} else {
  if (strict) {
    console.error("GODOT_WEB=strict: no godot binary found (install godot 4.7 or set GODOT)");
    process.exit(1);
  }
  console.log("no godot binary: dist/gallery/godot and dist/gallery/godot3d skipped (install godot 4.7 or set GODOT)");
}
console.log(`dist/gallery and dist/page built (${(readFileSync(join(OUT, "app.js")).length / 1024).toFixed(0)} KB of script)`);
