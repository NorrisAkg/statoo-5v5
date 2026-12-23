import assert from "node:assert/strict";
import {
  realFixture,
  click,
  enter,
} from "../../../web/tests/final-v2-helpers.mjs";
import { writeFileSync } from "node:fs";
const api = "http://127.0.0.1:18085";
async function request(path, body, token) {
  const r = await fetch(api + path, {
    method: body ? "POST" : "GET",
    headers: {
      "Content-Type": "application/json",
      ...(token ? { Authorization: "Bearer " + token } : {}),
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  assert.ok(r.ok, await r.clone().text());
  return r.json();
}
const password = "QA-local-recipe-2026";
const manager = process.env.RF_ROLE === "admin";
const admin = await request("/groups", {
  name: "Recette partagée V2",
  username: "admin",
  password,
  shared_username: "membres",
  shared_password: password,
  members: ["NoraQA", "IdrisQA", "MayaQA", "LeoQA"].map((name, i) => ({
    id: "p" + i,
    name,
    is_active: 1,
  })),
});
const x = await realFixture({ api }),
  p = x.page;
try {
  await p.goto(x.base + "/app");
  await p.getByRole("button", { name: "Passer", exact: true }).click();
  await p
    .getByRole("button", { name: "Rejoindre un groupe", exact: true })
    .click();
  await p.getByRole("button", { name: "Se connecter", exact: true }).waitFor();
  for (const [i, value] of [
    admin.group_id,
    manager ? "admin" : "membres",
    password,
  ].entries())
    await enter(
      p,
      p.locator('input[data-semantics-role="text-field"]').nth(i),
      value,
    );
  await click(p, p.getByRole("button", { name: "Se connecter", exact: true }));
  await p
    .getByRole("button", { name: "Réglages", exact: true })
    .waitFor({ timeout: 30000 });
  await p.waitForTimeout(1000);
  await x.save("shared-" + (manager ? "admin" : "member") + "-home");
  assert.match(await p.locator("body").ariaSnapshot(), /Recette partagée V2/);
  await click(p, p.getByRole("button", { name: "Joueurs", exact: true }));
  await p.waitForTimeout(800);
  await x.save("shared-" + (manager ? "admin" : "member") + "-roster");
  const snapshot = await p.locator("body").ariaSnapshot();
  assert.match(snapshot, /NoraQA/);
  assert.equal(
    await p
      .getByRole("button", { name: "Ajouter un joueur", exact: true })
      .isEnabled()
      .catch(() => false),
    manager,
  );
  await p.reload();
  await p
    .getByRole("button", { name: "Accueil", exact: true })
    .waitFor({ timeout: 45000 });
  await x.save("shared-" + (manager ? "admin" : "member") + "-reload");
  assert.deepEqual(x.errors, []);
  if (manager) {
    await p.goto(x.base + "/app#/groupe-partage");
    await p
      .getByRole("heading", { name: "Groupe partagé", exact: true })
      .waitFor({ timeout: 30000 });
    await click(
      p,
      p.getByRole("button", { name: "Gérer l’invitation", exact: true }),
    );
    const generate = p.getByRole("button", {
      name: /^(Activer et générer un code|Régénérer un code)$/,
    });
    await click(p, generate);
    await p
      .getByRole("button", { name: "Copier le code", exact: true })
      .waitFor();
    await x.save("shared-admin-invite");
    await click(
      p,
      p.getByRole("button", { name: "Révoquer l'accès", exact: true }),
    );
    await click(
      p,
      p.getByRole("button", { name: "Confirmer la révocation", exact: true }),
    );
    await p
      .getByRole("button", { name: "Activer et générer un code", exact: true })
      .waitFor();
    await x.save("shared-admin-revoked");
  }
  writeFileSync(
    new URL(
      "evidence/shared-" + (manager ? "admin" : "member") + "-result.json",
      import.meta.url,
    ),
    JSON.stringify(
      {
        pass: true,
        transport:
          "Real local in-memory API; production hostname redirected before network",
        role: manager
          ? "ADMIN, invitation created and revoked"
          : "collective read only",
        errors: x.errors,
      },
      null,
      2,
    ),
  );
} catch (e) {
  await x.save("shared-failure");
  console.log(await p.locator("body").ariaSnapshot());
  throw e;
} finally {
  await x.close();
}
