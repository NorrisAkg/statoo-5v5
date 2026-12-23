import { chromium } from "playwright";
import { writeFileSync, mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
const out = fileURLToPath(new URL("browser/", import.meta.url));
mkdirSync(out, { recursive: true });
const browser = await chromium.launch({ channel: "chrome", headless: true });
const context = await browser.newContext({
  viewport: { width: 393, height: 852 },
  deviceScaleFactor: 1,
  colorScheme: "light",
});
await context.route("**/*", (route) => {
  const u = new URL(route.request().url());
  return ["127.0.0.1", "localhost"].includes(u.hostname) ||
    !/^https?:/.test(u.protocol)
    ? route.continue()
    : route.abort();
});
const page = await context.newPage();
page.setDefaultTimeout(15000);
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
async function save(name) {
  writeFileSync(out + name + ".txt", await page.locator("body").ariaSnapshot());
  await page.screenshot({ path: out + name + ".png" });
}
try {
  await page.goto("http://127.0.0.1:19331/app");
  await page
    .getByRole("button", { name: "Passer", exact: true })
    .waitFor({ timeout: 45000 });
  await save("01-intro");
  await page.getByRole("button", { name: "Passer", exact: true }).click();
  await page.waitForTimeout(500);
  await save("02-welcome");
  console.log(await page.locator("body").ariaSnapshot());
  const manifest = await page.evaluate(async () => {
    const url = new URL(document.querySelector("link[rel=manifest]").href);
    const data = await (await fetch(url)).json();
    return { url: url.href, ...data, start: new URL(data.start_url, url).href };
  });
  writeFileSync(out + "manifest.json", JSON.stringify(manifest, null, 2));
  console.log("MANIFEST_START", manifest.start);
  await page.goto(manifest.start);
  await page.waitForTimeout(400);
  await save("03-manifest-start");
  console.log(
    "START_PAGE",
    (await page.locator("body").ariaSnapshot()).slice(0, 2200),
  );
  writeFileSync(out + "errors.json", JSON.stringify(errors, null, 2));
} finally {
  await context.close();
  await browser.close();
}
