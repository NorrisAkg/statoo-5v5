# Revues distinctes — Statistiques du groupe V2

## Design-fidelity : PASS, puis PASS confirmé

Inspection des images QA Poppins/Remix (393/100, 320/200, 1440/200, intégrité avertie/vérifiée), comparées à la maquette Stats V2, l’accueil V2 et au design system.

- Bento lisible ; mobilisation, actifs et inscrits distincts.
- Noms et nombres longs entiers, dates et liens reviennent à la ligne ; largeur desktop bornée.
- État vérifié limité explicitement aux scores classiques ; aucune promesse générale pour les tournois.
- Contre-vérification après correction des fixtures : trois joueurs mobilisés et aucune régression de cadrage.

Réserves P2 non bloquantes : hauteurs inégales du Bento, records plus hauts que la maquette, moyennes extrêmes peu groupées. Courbes décoratives sans données non reproduites.

## Statoo-reviewer : FAIL initial, corrigé en TDD, puis PASS

Le premier passage a identifié des passes impossibles non exclues : auto-passe indirecte et passes justifiées par des buts non attribués.

Tests écrits et échecs fonctionnels constatés AVANT le correctif : classiques et tournoi C, quatre échecs et deux cas valides ; `evidence/review-red.txt`. Vérification supplémentaire de l’ancienne API : `evidence/legacy-red.txt`.

Correctif : comparer les passes aux buts ATTRIBUÉS par équipe, puis vérifier pour chaque joueur `goals + assists <= buts attribués de son équipe`, conformément aux bornes de clôture. Signaler la séance, masquer le ratio et exclure les passes de cette séance des records. Les fixtures nominales ont été corrigées pour représenter des passes réelles entre coéquipiers.

`GroupRecordsRepository` est désormais une façade du même snapshot contrôlé, afin de supprimer le chemin divergent.

**Contre-revue : PASS**, aucun autre bloquant établi. `git diff --check` propre. Les agents n’ont modifié aucun fichier ni lancé Flutter.

## Limites

Lecture du code et rendus de widgets QA ; aucune recette sur appareil, navigateur réel, PWA installée ou lecteur d’écran. Validation finale automatisée consignée dans README.md. Revues effectuées avant commit ; aucune publication.
