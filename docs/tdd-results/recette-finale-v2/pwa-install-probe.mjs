import assert from "node:assert/strict";
import { realFixture } from "../../../web/tests/final-v2-helpers.mjs";
import { writeFileSync } from "node:fs";
const x = await realFixture({ persistent: true });
let cdp,
  id,
  installed = false;
try {
  await x.page.goto(x.base + "/app");
  await x.page
    .getByRole("button", { name: "Passer", exact: true })
    .waitFor({ timeout: 45000 });
  await x.page.evaluate(async () => {
    await navigator.serviceWorker.ready;
  });
  cdp = await x.context.newCDPSession(x.page);
  id = await x.page.evaluate(async () => {
    const u = document.querySelector("link[rel=manifest]").href,
      m = await (await fetch(u)).json();
    return new URL(m.id || m.start_url, u).href;
  });
  let before;
  try {
    before = await cdp.send("PWA.getOsAppState", { manifestId: id });
  } catch (e) {
    if (!String(e).includes("Unknown web-app manifest id")) throw e;
    before = { installed: false };
  }
  await cdp.send("PWA.install", {
    manifestId: id,
    installUrlOrBundleUrl: x.base + "/app",
  });
  installed = true;
  const after = await cdp.send("PWA.getOsAppState", { manifestId: id });
  const launched = await cdp.send("PWA.launch", { manifestId: id });
  await new Promise((r) => setTimeout(r, 1200));
  const { targetInfo: app } = await cdp.send("Target.getTargetInfo", {
    targetId: launched.targetId,
  });
  writeFileSync(
    new URL("evidence/pwa-launch-target.json", import.meta.url),
    JSON.stringify({ launched, app }, null, 2),
  );
  assert.equal(new URL(app.url).pathname, "/app");
  await x.page.waitForFunction(() => !!navigator.serviceWorker.controller);
  await x.context.setOffline(true);
  await x.page.reload();
  await x.page
    .getByRole("button", { name: "Passer", exact: true })
    .waitFor({ timeout: 25000 });
  await x.save("pwa-installed-offline");
  writeFileSync(
    new URL("evidence/pwa-install-final.json", import.meta.url),
    JSON.stringify(
      {
        pass: true,
        before,
        after,
        launchPath: new URL(app.url).pathname,
        offline: true,
        errors: x.errors,
      },
      null,
      2,
    ),
  );
  assert.deepEqual(x.errors, []);
} catch (e) {
  writeFileSync(
    new URL("evidence/pwa-install-final-limit.json", import.meta.url),
    JSON.stringify({ error: String(e) }, null, 2),
  );
  await x.save("pwa-install-final-limit");
  throw e;
} finally {
  if (installed) await cdp.send("PWA.uninstall", { manifestId: id });
  await x.close();
}
