import {
  realFixture,
  click,
  enter,
} from "../../../web/tests/final-v2-helpers.mjs";
import assert from "node:assert/strict";
import { writeFileSync } from "node:fs";
const x = await realFixture({
    width: Number(process.env.RF_WIDTH || 393),
    height: Number(process.env.RF_HEIGHT || 852),
    dark: process.env.RF_DARK === "1",
    scale: Number(process.env.RF_SCALE || 1),
  }),
  p = x.page;
const tournament = process.env.RF_TOURNAMENT === "1";
let phase = "start";
async function step(name, fn) {
  phase = name;
  console.log("RF_PHASE", name);
  await fn();
  await p.waitForTimeout(250);
  await x.save(name);
}
try {
  await step("flow-01-app", async () => {
    await p.goto(x.base + "/app");
    await p.getByRole("button", { name: "Passer", exact: true }).click();
  });
  await step("flow-02-create", () =>
    click(p, p.getByRole("button", { name: "Créer un groupe", exact: true })),
  );
  await step("flow-03-team", async () => {
    await enter(
      p,
      p.locator('input[data-semantics-role="text-field"]').first(),
      "Statoo QA Web V2",
    );
    await click(
      p,
      p.getByRole("button", { name: "Continuer vers l'effectif", exact: true }),
    );
    await p
      .getByRole("button", { name: "Ajouter ce joueur", exact: true })
      .waitFor();
    await p.waitForTimeout(200);
  });
  for (const [i, name] of [
    "NoraQA",
    "IdrisQA",
    "SalimQA",
    "MayaQA",
    "LeoQA",
    "Samir du quartier particulièrement célèbre",
  ].entries()) {
    await step("flow-04-player-" + i, async () => {
      await enter(
        p,
        p.locator('input[data-semantics-role="text-field"]').first(),
        name,
      );
      await click(
        p,
        p.getByRole("button", { name: "Ajouter ce joueur", exact: true }),
      );
      await p
        .getByRole("button", { name: `Retirer ${name} du groupe`, exact: true })
        .waitFor();
    });
  }
  await step("flow-05-home", () =>
    click(
      p,
      p.getByRole("button", {
        name: "Terminer et aller à l'Accueil",
        exact: true,
      }),
    ),
  );
  await step("flow-06-preparation", () =>
    click(
      p,
      p.getByRole("button", {
        name: "Lancer une nouvelle séance",
        exact: true,
      }),
    ),
  );
  await step("flow-07-composition", async () => {
    if (tournament)
      await click(
        p,
        p.getByRole("button", { name: "Tournoi (3 équipes)", exact: true }),
      );
    await click(p, p.getByRole("button", { name: "Continuer", exact: true }));
  });
  await step("flow-08-draw", async () => {
    await click(p, p.getByRole("button", { name: "Tout cocher", exact: true }));
    await click(
      p,
      p.getByRole("button", { name: "Tirer au sort", exact: true }),
    );
  });
  await step("flow-09-live", async () => {
    await click(
      p,
      p.getByRole("button", { name: "Débuter la séance", exact: true }),
    );
    await p
      .getByRole("button", { name: "+ But", exact: true })
      .first()
      .waitFor();
  });
  await step("flow-10-buteur", () =>
    click(p, p.getByRole("button", { name: "+ But", exact: true }).first()),
  );
  await step("flow-11-passeur", () =>
    click(
      p,
      p.getByRole("button", { name: /Choisir .* comme buteur/ }).first(),
    ),
  );
  await step("flow-12-goal", () =>
    click(
      p,
      p.getByRole("button", { name: /Choisir .* comme passeur/ }).first(),
    ),
  );
  await step("flow-12b-correct", async () => {
    await click(
      p,
      p.getByRole("button", { name: "Modifier ce but", exact: true }).first(),
    );
    // Editing opens the current scorer's assist step. Keep the goal and remove its assist.
    await click(
      p,
      p.getByRole("button", { name: "But solo (sans passeur)", exact: true }),
    );
    await p
      .getByRole("button", { name: "Modifier ce but", exact: true })
      .first()
      .waitFor();
  });
  await step("flow-12c-undo", async () => {
    await click(
      p,
      p.getByRole("button", {
        name: "Annuler la dernière action",
        exact: true,
      }),
    );
  });
  await step("flow-12d-restored-goal", async () => {
    await click(
      p,
      p.getByRole("button", { name: "+ But", exact: true }).first(),
    );
    await click(
      p,
      p.getByRole("button", { name: /Choisir .* comme buteur/ }).first(),
    );
    await click(
      p,
      p.getByRole("button", { name: "But solo (sans passeur)", exact: true }),
    );
  });
  if (tournament)
    await step("flow-12d-win", async () => {
      await click(
        p,
        p.getByRole("button", { name: "Victoire", exact: true }).first(),
      );
    });
  await step("flow-13-close-confirm", () =>
    click(
      p,
      p.getByRole("button", { name: "Clôturer la séance", exact: true }),
    ),
  );
  await step("flow-14-closed", () =>
    click(p, p.getByRole("button", { name: "Clôturer", exact: true })),
  );
  await step("flow-15-finance", () =>
    click(
      p,
      p.getByRole("button", {
        name: "Continuer · Point financier",
        exact: true,
      }),
    ),
  );
  await step("flow-16-paid", async () => {
    await click(
      p,
      p.getByRole("switch", { name: /Marquer .* impayé/ }).first(),
    );
    await click(p, p.getByRole("button", { name: "Tout payé", exact: true }));
    await click(p, p.getByRole("button", { name: "Appliquer", exact: true }));
  });
  await step("flow-17-finance-confirm", () =>
    click(p, p.getByRole("button", { name: "Valider le point", exact: true })),
  );
  await step("flow-18-finance-valid", async () => {
    await click(p, p.getByRole("button", { name: "Confirmer", exact: true }));
    await p
      .getByText("Point enregistré sur ce téléphone.", { exact: true })
      .first()
      .waitFor();
    await p
      .getByRole("button", { name: "Valider le point", exact: true })
      .waitFor();
  });
  await step("flow-19-persist-finance", async () => {
    await p.reload();
    await p
      .getByRole("tab", { name: "Encaissements", exact: true })
      .waitFor({ timeout: 45000 });
    await p
      .getByRole("button", { name: "Valider le point", exact: true })
      .waitFor();
    assert.match(await p.locator("body").ariaSnapshot(), /600 F/);
  });
  await step("flow-20-history", async () => {
    await click(p, p.getByRole("button", { name: "Retour", exact: true }));
    await p.waitForTimeout(400);
  });
  for (const label of [
    "Séances",
    "Classement",
    "Stats",
    "Joueurs",
    "Accueil",
  ]) {
    await step("consult-" + label, async () => {
      await click(p, p.getByRole("button", { name: label, exact: true }));
      await p.waitForTimeout(700);
      assert.ok(
        !(await p.locator("body").ariaSnapshot()).includes("Exception:"),
      );
    });
  }
  await step("flow-21-persist-home", async () => {
    await p.reload();
    await p
      .getByRole("button", { name: "Réglages", exact: true })
      .waitFor({ timeout: 45000 });
    await p.getByRole("heading", { name: /Statoo QA Web V2/ }).waitFor();
  });
  assert.deepEqual(x.errors, []);
  writeFileSync(
    new URL(
      "evidence/flow-result-" + (process.env.RF_CASE || "default") + ".json",
      import.meta.url,
    ),
    JSON.stringify({ pass: true, errors: x.errors }, null, 2),
  );
} catch (error) {
  await x.save("flow-failure-" + phase);
  console.log("FAILED_PHASE", phase);
  console.log((await p.locator("body").ariaSnapshot()).slice(-7000));
  throw error;
} finally {
  await x.close();
}
