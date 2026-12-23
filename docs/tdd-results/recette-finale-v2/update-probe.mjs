import assert from "node:assert/strict";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import {
  realFixture,
  click,
  enter,
} from "../../../web/tests/final-v2-helpers.mjs";
const x = await realFixture(),
  p = x.page;
try {
  await p.goto(x.base + "/app");
  await p.getByRole("button", { name: "Passer", exact: true }).click();
  await click(
    p,
    p.getByRole("button", { name: "Créer un groupe", exact: true }),
  );
  const field = () =>
    p.locator('input[data-semantics-role="text-field"]').first();
  await enter(p, field(), "Groupe mise à jour QA");
  await p.evaluate(async () => {
    await navigator.serviceWorker.ready;
  });
  await p.waitForFunction(() => !!navigator.serviceWorker.controller);
  const worker = join(x.package, "sw.js");
  writeFileSync(
    worker,
    readFileSync(worker, "utf8").replace(
      "statoo-universal:",
      "statoo-universal:qa-update-",
    ),
  );
  await p.evaluate(async () => {
    const r = await navigator.serviceWorker.ready;
    await r.update();
  });
  await p.waitForFunction(
    async () => !!(await navigator.serviceWorker.ready).waiting,
  );
  assert.equal(await field().inputValue(), "Groupe mise à jour QA");
  await p.locator("summary").click();
  await p
    .getByRole("button", { name: "Mettre à jour Statoo", exact: true })
    .click();
  await p.getByRole("button", { name: "Plus tard", exact: true }).click();
  assert.equal(await field().inputValue(), "Groupe mise à jour QA");
  await x.save("pwa-update-deferred-input");
  await p.locator("summary").click();
  await click(
    p,
    p.getByRole("button", { name: "Continuer vers l'effectif", exact: true }),
  );
  await p
    .getByRole("button", { name: "Ajouter ce joueur", exact: true })
    .waitFor();
  await click(
    p,
    p.getByRole("button", {
      name: "Terminer et aller à l'Accueil",
      exact: true,
    }),
  );
  await p.getByRole("heading", { name: /Groupe mise à jour QA/ }).waitFor();
  await p.locator("summary").click();
  await p
    .getByRole("button", { name: "Mettre à jour Statoo", exact: true })
    .click();
  const reloaded = p.waitForEvent("framenavigated", {
    predicate: (f) => f === p.mainFrame(),
  });
  await p
    .getByRole("button", { name: "Confirmer la mise à jour", exact: true })
    .click();
  await reloaded;
  await p
    .getByRole("heading", { name: /Groupe mise à jour QA/ })
    .waitFor({ timeout: 45000 });
  await p.waitForTimeout(1000);
  await x.save("pwa-update-persisted");
  assert.deepEqual(x.errors, []);
  writeFileSync(
    new URL("evidence/update-result.json", import.meta.url),
    JSON.stringify(
      {
        pass: true,
        unsavedPreservedBeforeConfirmation: true,
        deferred: true,
        savedGroupAfterActivation: true,
        errors: x.errors,
      },
      null,
      2,
    ),
  );
} catch (e) {
  await x.save("pwa-update-failure");
  console.log(await p.locator("body").ariaSnapshot());
  throw e;
} finally {
  await x.close();
}
