#!/usr/bin/env node
// Serve the repo so the gallery can load the effects as modules: node tools/serve.mjs [port]
// then open http://localhost:8080/gallery/

import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { join, extname, normalize, sep } from "node:path";
import { ROOT } from "./lib/fxlib.mjs";

const PORT = +(process.argv[2] ?? 8080);
const TYPES = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".mjs": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8", ".json": "application/json", ".png": "image/png", ".gif": "image/gif",
  ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".svg": "image/svg+xml", ".ico": "image/x-icon",
  ".woff2": "font/woff2", ".md": "text/plain; charset=utf-8", ".mp4": "video/mp4",
  ".wasm": "application/wasm", ".pck": "application/octet-stream",
};
const DIST_GALLERY = join(ROOT, "dist", "gallery");

createServer(async (req, res) => {
  const url = new URL(req.url, "http://x");
  let path = decodeURIComponent(url.pathname);
  if (path === "/") return res.writeHead(302, { location: "/gallery/" }).end();
  if (path === "/gallery/godot" || path === "/gallery/godot3d") {
    return res.writeHead(302, { location: `${path}/${url.search}` }).end();
  }
  if (path.endsWith("/")) path += "index.html";
  const file = normalize(join(ROOT, path));
  if (!file.startsWith(ROOT + sep)) return res.writeHead(403).end();
  try {
    const body = await readFile(file);
    res.writeHead(200, { "content-type": TYPES[extname(file)] ?? "application/octet-stream", "cache-control": "no-store" }).end(body);
  } catch {
    if (path.startsWith("/gallery/godot/") || path.startsWith("/gallery/godot3d/")) {
      const fallback = normalize(join(ROOT, "dist", path));
      if (fallback.startsWith(DIST_GALLERY + sep)) {
        try {
          const body = await readFile(fallback);
          res.writeHead(200, { "content-type": TYPES[extname(fallback)] ?? "application/octet-stream", "cache-control": "no-store" }).end(body);
          return;
        } catch {}
      }
    }
    res.writeHead(404).end("not found");
  }
}).listen(PORT, () => console.log(`gallery: http://localhost:${PORT}/gallery/`));
