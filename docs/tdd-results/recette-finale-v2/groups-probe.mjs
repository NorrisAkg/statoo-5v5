import assert from "node:assert/strict";
import { writeFileSync } from "node:fs";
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
  const payload = {
    version: 2,
    app: "statoo_5v5",
    exported_at: "2026-12-22",
    teams: ["A", "B"].map((id) => ({
      id: "qa-" + id,
      name: "Groupe QA " + id,
      created_at: "2026-12-22",
    })),
    players: ["A", "B"].map((id) => ({
      id: "player-" + id,
      team_id: "qa-" + id,
      name: id === "A" ? "Nora groupe A" : "Idris groupe B",
      created_at: "2026-12-22",
      updated_at: "2026-12-22",
    })),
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
    name: "groupes.json",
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
    .waitFor({ timeout: 30000 });
  await click(p, p.getByRole("button", { name: "Joueurs", exact: true }));
  for (const id of ["B", "A"]) {
    await click(
      p,
      p.getByRole("button", { name: "Changer de groupe", exact: true }),
    );
    await click(
      p,
      p.getByRole("button", { name: new RegExp("Groupe QA " + id) }),
    );
    await p
      .getByRole("group", {
        name: new RegExp(id === "A" ? "Nora groupe A" : "Idris groupe B"),
      })
      .waitFor();
    let snapshot = await p.locator("body").ariaSnapshot();
    assert.ok(
      !snapshot.includes(id === "A" ? "Idris groupe B" : "Nora groupe A"),
    );
    await x.save("groups-isolation-" + id);
  }
  await p.reload();
  await p
    .getByRole("group", { name: /Nora groupe A/ })
    .waitFor({ timeout: 45000 });
  assert.ok(
    !(await p.locator("body").ariaSnapshot()).includes("Idris groupe B"),
  );
  await x.save("groups-persisted-selection");
  const second=await x.context.newPage();
  await second.goto(x.base+'/app#/joueurs');
  await second.getByRole('group',{name:/Nora groupe A/}).waitFor({timeout:45000});
  assert.ok(!(await second.locator('body').ariaSnapshot()).includes('Idris groupe B'));
  await x.save('groups-new-tab',second);await second.close();
  assert.deepEqual(x.errors, []);
  writeFileSync(
    new URL("evidence/groups-result.json", import.meta.url),
    JSON.stringify(
      {
        pass: true,
        switches: ["B", "A"],
        persisted: true,
        noForeignPlayers: true,
    newTab: true,
        errors: x.errors,
      },
      null,
      2,
    ),
  );
} catch (e) {
  await x.save("groups-failure");
  console.log(await p.locator("body").ariaSnapshot());
  throw e;
} finally {
  await x.close();
}
