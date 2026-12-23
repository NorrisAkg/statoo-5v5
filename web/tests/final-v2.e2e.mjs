import test from "node:test";
import assert from "node:assert/strict";
import { realFixture, output } from "./final-v2-helpers.mjs";
import { writeFileSync } from "node:fs";
import { join } from "node:path";
for (const label of ["Commencer sur le Web", "Ouvrir sur le Web"]) {
  test(
    `RF_ENTRY real landing ${label} opens Flutter`,
    { timeout: 90000 },
    async () => {
      const x = await realFixture();
      try {
        await x.page.goto(x.base);
        await x.page.getByRole("link", { name: label, exact: true }).click();
        await x.page
          .getByRole("button", { name: "Passer", exact: true })
          .waitFor({ timeout: 25000 });
        await x.save("entry-" + label.replaceAll(" ", "-"));
        assert.deepEqual(x.errors, []);
      } catch (e) {
        await x.save("entry-failure-" + label.replaceAll(" ", "-"));
        throw e;
      } finally {
        await x.close();
      }
    },
  );
}
test(
  "RF_PWA actual packaged manifest starts the application online and offline",
  { timeout: 90000 },
  async () => {
    const x = await realFixture();
    try {
      await x.page.goto(x.base + "/app");
      await x.page
        .getByRole("button", { name: "Passer", exact: true })
        .waitFor({ timeout: 45000 });
      const start = await x.page.evaluate(async () => {
        const url = document.querySelector("link[rel=manifest]").href;
        const manifest = await (await fetch(url)).json();
        return new URL(manifest.start_url, url).href;
      });
      assert.equal(new URL(start).pathname, "/app");
      await x.page.evaluate(async () => {
        await navigator.serviceWorker.ready;
      });
      await x.page.waitForFunction(() => !!navigator.serviceWorker.controller);
      await x.context.setOffline(true);
      await x.page.goto(start);
      await x.page
        .getByRole("button", { name: "Passer", exact: true })
        .waitFor({ timeout: 20000 });
      await x.save("pwa-start-offline");
      assert.deepEqual(x.errors, []);
    } catch (e) {
      await x.save("pwa-start-failure");
      throw e;
    } finally {
      await x.close();
    }
  },
);
test(
  "RF_INPUT serial player entry returns keyboard focus to name",
  { timeout: 90000 },
  async () => {
    const x = await realFixture();
    const p = x.page;
    try {
      await p.goto(x.base + "/app");
      await p.getByRole("button", { name: "Passer", exact: true }).click();
      await p
        .getByRole("button", { name: "Créer un groupe", exact: true })
        .click();
      const field = () =>
        p.locator('input[data-semantics-role="text-field"]').first();
      await field().click();
      await p.keyboard.type("QA clavier");
      await p
        .getByRole("button", { name: "Continuer vers l'effectif", exact: true })
        .click();
      await p
        .getByRole("button", { name: "Ajouter ce joueur", exact: true })
        .waitFor();
      await field().waitFor();
      await p.waitForTimeout(300);
      await field().click();
      await p.keyboard.type("NoraQA");
      await p.keyboard.press("Tab");
      await p
        .getByRole("button", { name: "Ajouter ce joueur", exact: true })
        .click();
      await p
        .getByRole("button", { name: "Retirer NoraQA du groupe", exact: true })
        .waitFor();
      await p.waitForTimeout(350);
      writeFileSync(
        join(output, "serial-focus-before.json"),
        JSON.stringify(
          await p.evaluate(() => ({
            active: {
              tag: document.activeElement?.tagName,
              label: document.activeElement?.getAttribute("aria-label"),
              id: document.activeElement?.id,
              value: document.activeElement?.value,
            },
            inputs: [...document.querySelectorAll("input")].map((n) => ({
              role: n.getAttribute("data-semantics-role"),
              label: n.getAttribute("aria-label"),
              value: n.value,
            })),
          })),
          null,
          2,
        ),
      );
      await p.keyboard.type("NextQA");
      await x.save("serial-after-typing");
      await p
        .getByRole("button", { name: "Ajouter ce joueur", exact: true })
        .click();
      await p
        .getByRole("button", { name: "Retirer NextQA du groupe", exact: true })
        .waitFor({ timeout: 5000 });
      await x.save("serial-keyboard");
    } catch (e) {
      await x.save("serial-keyboard-failure");
      throw e;
    } finally {
      await x.close();
    }
  },
);
