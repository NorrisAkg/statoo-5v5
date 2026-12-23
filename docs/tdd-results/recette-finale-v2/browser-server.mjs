import { createServer } from "node:http";
import { readFileSync, writeFileSync } from "node:fs";
import { resolve, extname, sep } from "node:path";
import { pathToFileURL } from "node:url";
const root = "/tmp/statoo-recette-finale-v2";
const { packageUniversal } = await import(
  pathToFileURL(root + "/scripts/package-universal-web.mjs")
);
const output = root + "/universal";
const metadata = packageUniversal({
  build: root + "/mobile/build/web",
  output,
  legacy: root + "/no-legacy",
});
writeFileSync(
  new URL("evidence/baseline-package.json", import.meta.url),
  JSON.stringify(metadata, null, 2),
);
const mime = {
  ".js": "application/javascript",
  ".css": "text/css",
  ".html": "text/html",
  ".json": "application/json",
  ".wasm": "application/wasm",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".ttf": "font/ttf",
  ".otf": "font/otf",
};
createServer((req, res) => {
  try {
    const u = new URL(req.url, "http://127.0.0.1");
    let pathname = u.pathname;
    if (["/app", "/app/"].includes(pathname)) pathname = "/app.html";
    else if (pathname === "/") pathname = "/index.html";
    const file = resolve(output, "." + pathname);
    if (!file.startsWith(output + sep)) throw Error("outside");
    let bytes = readFileSync(file);
    if (extname(file) === ".html" && u.searchParams.has("scale"))
      bytes = Buffer.from(
        bytes
          .toString()
          .replace(
            "<head>",
            `<head><style>html{font-size:${16 * Number(u.searchParams.get("scale"))}px}</style>`,
          ),
      );
    res.writeHead(200, {
      "Content-Type": mime[extname(file)] || "application/octet-stream",
      "Cache-Control": "no-store",
    });
    res.end(bytes);
  } catch {
    res.writeHead(404);
    res.end("Not found");
  }
}).listen(19331, "127.0.0.1", () =>
  console.log("QA Flutter PWA http://127.0.0.1:19331/app"),
);
