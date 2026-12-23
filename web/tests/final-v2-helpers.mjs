import { createServer } from "node:http";
import {
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
  mkdirSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { resolve, join, extname, sep } from "node:path";
import { chromium } from "playwright";
import { packageUniversal } from "../../scripts/package-universal-web.mjs";
export const output = resolve(
  process.env.RF_OUTPUT || "docs/tdd-results/recette-finale-v2/browser",
);
mkdirSync(output, { recursive: true });
export async function realFixture({
  width = 393,
  height = 852,
  dark = false,
  scale = 1,
  persistent = false,
  api = null,
} = {}) {
  const dir = mkdtempSync(join(tmpdir(), "statoo-real-v2-")),
    target = join(dir, "package");
  const build =
    process.env.RF_BUILD || "/tmp/statoo-recette-finale-v2/mobile/build/web";
  packageUniversal({ build, output: target, legacy: join(dir, "none") });
  const mime = {
    ".js": "application/javascript",
    ".html": "text/html",
    ".css": "text/css",
    ".wasm": "application/wasm",
    ".json": "application/json",
    ".png": "image/png",
    ".svg": "image/svg+xml",
    ".ttf": "font/ttf",
    ".otf": "font/otf",
  };
  const server = createServer((req, res) => {
    try {
      const u = new URL(req.url, "http://localhost");
      const path = resolve(
        target,
        "." +
          (["/app", "/app/"].includes(u.pathname)
            ? "/app.html"
            : u.pathname === "/"
              ? "/index.html"
              : u.pathname),
      );
      if (!path.startsWith(target + sep)) throw Error("outside");
      let bytes = readFileSync(path);
      if (extname(path) === ".html" && scale !== 1)
        bytes = Buffer.from(
          bytes
            .toString()
            .replace(
              "<head>",
              `<head><style>html{font-size:${16 * scale}px}</style>`,
            ),
        );
      res.writeHead(200, {
        "Content-Type": mime[extname(path)] || "application/octet-stream",
        "Cache-Control": "no-store",
      });
      res.end(bytes);
    } catch {
      res.writeHead(404).end();
    }
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const options = {
    viewport: { width, height },
    deviceScaleFactor: 1,
    colorScheme: dark ? "dark" : "light",
  };
  const browser = persistent
    ? null
    : await chromium.launch({ channel: "chrome", headless: true });
  const context = persistent
    ? await chromium.launchPersistentContext(join(dir, "profile"), {
        ...options,
        channel: "chrome",
        headless: true,
      })
    : await browser.newContext(options);
  const errors = [];
  await context.route("**/*", async (r) => {
    const u = new URL(r.request().url());
    if (api && u.hostname === "statoo-api.onrender.com") {
      const response = await r.fetch({ url: api + u.pathname + u.search });
      return r.fulfill({
        response,
        headers: {
          ...response.headers(),
          "access-control-allow-origin": "*",
          "access-control-allow-headers": "*",
          "access-control-allow-methods": "*",
        },
      });
    }
    return ["127.0.0.1", "localhost", "10.0.2.2"].includes(u.hostname) ||
      !/^https?:/.test(u.protocol)
      ? r.continue()
      : r.abort();
  });
  context.on("page", (p) => p.on("pageerror", (e) => errors.push(e.message)));
  const page = await context.newPage();
  page.setDefaultTimeout(15000);
  return {
    base,
    browser,
    context,
    page,
    errors,
    package: target,
    async save(name, p = page) {
      writeFileSync(
        join(output, name + ".txt"),
        await p.locator("body").ariaSnapshot(),
      );
      await p.screenshot({ path: join(output, name + ".png") });
    },
    async close() {
      await context.close();
      if (browser) await browser.close();
      await new Promise((r) => server.close(r));
      rmSync(dir, { recursive: true, force: true });
    },
  };
}
export async function reveal(page, locator) {
  let reset = false;
  for (let i = 0; i < 65; i++) {
    const box = (await locator.count())
      ? await locator.boundingBox({ timeout: 1000 }).catch(() => null)
      : null;
    const viewport = page.viewportSize();
    if (!box && !reset) {
      reset = true;
      await page.mouse.move(viewport.width * 0.5, viewport.height * 0.5);
      await page.mouse.wheel(0, -20000);
      await page.waitForTimeout(150);
      continue;
    }
    if (box && box.y >= 65 && box.y + box.height / 2 < viewport.height - 3)
      return;
    await page.mouse.move(viewport.width * 0.5, viewport.height * 0.66);
    await page.mouse.wheel(0, box && box.y < 65 ? -180 : 180);
    await page.waitForTimeout(70);
  }
  throw Error("Action unreachable " + locator);
}
export async function click(page, locator) {
  await reveal(page, locator);
  await locator.click();
}
export async function enter(page, locator, value) {
  await reveal(page, locator);
  await locator.click();
  await page.waitForFunction(
    () =>
      document.activeElement?.tagName === "INPUT" ||
      document.activeElement?.tagName === "TEXTAREA",
  );
  await page.evaluate(
    () =>
      new Promise((resolve) =>
        requestAnimationFrame(() => requestAnimationFrame(resolve)),
      ),
  );
  await page.keyboard.press("ControlOrMeta+A");
  await page.keyboard.type(value, { delay: 8 });
  await page.keyboard.press("Tab");
}
