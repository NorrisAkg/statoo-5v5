import assert from "node:assert/strict";
import { readFileSync, writeFileSync } from "node:fs";
import { realFixture, click } from "../../../web/tests/final-v2-helpers.mjs";
const x = await realFixture(),
  p = x.page;
try {
  await p.goto(x.base + "/app");
  await p.getByRole("button", { name: "Passer", exact: true }).click();
  await click(
    p,
    p.getByRole("button", { name: "Créer un groupe", exact: true }),
  );
  const png =
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==";
  const payload = {
    version: 2,
    app: "statoo_5v5",
    exported_at: "2026-12-22",
    teams: [
      {
        id: "qa-import",
        name: "Recette fichiers V2",
        created_at: "2026-12-22",
      },
    ],
    players: [
      {
        id: "qa-photo",
        team_id: "qa-import",
        name: "Nora Photo QA",
        created_at: "2026-12-22",
        updated_at: "2026-12-22",
        avatar_url: "data:image/png;base64," + png,
      },
    ],
    sessions: [],
    participations: [],
    meta: {},
  };
  const chooser = p.waitForEvent("filechooser");
  await click(
    p,
    p.getByText("J'ai déjà une sauvegarde Statoo", { exact: true }),
  );
  await (
    await chooser
  ).setFiles({
    name: "recette.json",
    mimeType: "application/json",
    buffer: Buffer.from(JSON.stringify(payload)),
  });
  await click(
    p,
    p.getByRole("button", {
      name: "Remplacer toutes les données",
      exact: true,
    }),
  );
  await p
    .getByRole("button", { name: "Joueurs", exact: true })
    .waitFor({ timeout: 25000 });
  await click(p, p.getByRole("button", { name: "Joueurs", exact: true }));
  await p.getByRole("group", { name: /^Nora Photo QA/ }).waitFor();
  await x.save("files-restored-roster");
  await p.reload();
  await p
    .getByRole("group", { name: /^Nora Photo QA/ })
    .waitFor({ timeout: 45000 });
  await click(p, p.getByRole("button", { name: "Accueil", exact: true }));
  await click(p, p.getByRole("button", { name: "Réglages", exact: true }));
  const pending = p.waitForEvent("download");
  await click(
    p,
    p.getByRole("button", { name: "Exporter la sauvegarde", exact: true }),
  );
  const download = await pending;
  const file = await download.path();
  const exported = JSON.parse(readFileSync(file, "utf8"));
  assert.equal(exported.players[0].name, "Nora Photo QA");
  assert.ok(
    exported.players[0].avatar_url.startsWith("data:image/png;base64,"),
  );
  assert.equal(exported.teams[0].id, "qa-import");
  await x.save("files-exported");
  assert.deepEqual(x.errors, []);
  writeFileSync(
    new URL("evidence/files-result.json", import.meta.url),
    JSON.stringify(
      {
        pass: true,
        imported: 1,
        exported: exported.players.length,
        photo: true,
        reload: true,
        errors: x.errors,
      },
      null,
      2,
    ),
  );
} catch (e) {
  await x.save("files-failure");
  console.log(await p.locator("body").ariaSnapshot());
  throw e;
} finally {
  await x.close();
}
