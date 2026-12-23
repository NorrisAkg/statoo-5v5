import assert from "node:assert/strict";
import {
  realFixture,
  click,
  enter,
  reveal,
} from "../../../web/tests/final-v2-helpers.mjs";
for (const cfg of [
  { width: 320, height: 760, scale: 2, dark: true },
  { width: 393, height: 852, scale: 1.3, dark: false },
]) {
  const x = await realFixture(cfg),
    p = x.page,
    name = `form-${cfg.width}-${cfg.scale}-${cfg.dark ? "dark" : "light"}`;
  try {
    await p.goto(x.base + "/app");
    await p.getByRole("button", { name: "Passer", exact: true }).click();
    await click(
      p,
      p.getByRole("button", { name: "Créer un groupe", exact: true }),
    );
    const fields = () => p.locator('input[data-semantics-role="text-field"]');
    await enter(p, fields().first(), "Recette cadrage");
    await click(
      p,
      p.getByRole("button", { name: "Continuer vers l'effectif", exact: true }),
    );
    await p
      .getByRole("button", { name: "Ajouter ce joueur", exact: true })
      .waitFor();
    await p.waitForTimeout(500);
    for (let i = 0; i < 2; i++) {
      await enter(p, fields().first(), "NoraQA");
      await click(
        p,
        p.getByRole("button", { name: "Ajouter ce joueur", exact: true }),
      );
      if (i === 0)
        await p
          .getByRole("button", {
            name: "Retirer NoraQA du groupe",
            exact: true,
          })
          .waitFor();
    }
    const error = p
      .getByText(
        "Un joueur nommé « NoraQA » existe déjà. Modifiez légèrement le nom.",
        { exact: true },
      )
      .first();
    await error.waitFor();
    await reveal(p, error);
    await x.save(name + "-duplicate");
    await p.mouse.wheel(0, 170);
    await p.waitForTimeout(150);
    await x.save(name + "-duplicate-end");
    assert.deepEqual(x.errors, []);
    await click(
      p,
      p.getByRole("button", {
        name: "Terminer et aller à l'Accueil",
        exact: true,
      }),
    );
    await p.getByRole("button", { name: "Réglages", exact: true }).waitFor();
    await x.save(name + "-home");
  } catch (e) {
    await x.save(name + "-failure");
    throw e;
  } finally {
    await x.close();
  }
}
