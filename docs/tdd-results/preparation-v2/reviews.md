# Revues distinctes — Préparation de séance V2

## Design-fidelity

- Première revue : FAIL sur « Date » coupé à 320 dp / texte 200 %.
- Tests ajoutés avant correction : libellé et date entière en clair/sombre ; singulier réel pour un joueur ; cible d’équipe 48 dp et Poppins.
- Correction : champs empilés lorsque nécessaire, boutons d’équipe à 48 dp sans densité compacte, libellé singulier.
- Contre-revue finale sur captures QA régénérées : **PASS**, aucun nouveau bloquant observé. Confirmation lisible et actions distinctes, largeur desktop plafonnée.
- Réserve P2 : cartes de composition hautes sur desktop avec texte 200 %. Pas de recette physique ni de PWA installée dans cette revue.

## Statoo-reviewer

- Première revue : FAIL sur double décision du dialogue (second callback pouvant dépiler la préparation).
- Avant correction : deux tests première décision Annuler/Remplacer, puis callbacks tardifs ; RED reproduisant le dépilage de la route.
- Correction minimale : décision unique locale partagée par les deux boutons, fixée avant Navigator.pop, garde mounted.
- Contre-revue finale : **PASS sur le correctif**, aucun autre bloquant établi ; tests à terminer avant clôture.
- Agents en lecture seule : aucun fichier modifié ni commande Flutter lancée par les relecteurs.

## Vérification après contre-revue

69 tests ciblés et 2415 tests métier/accessibilité/core PASS ; compilation Web et 19 tests shell PASS. Le complément de cadrage/démarrage conserve 25 échecs reproduits sur HEAD, documentés dans historical-failures.json, sans nouvel échec du lot.
