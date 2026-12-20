# Revues distinctes — Effectif et profil joueur V2

## Design-fidelity — PASS

Images réellement examinées : Effectif 393/100 %, profil, progression et historique à 320/200 %, composition desktop à 1440/200 %, avec les maquettes Effectif/Profil V2 et le design system.

- Segmentation et compteurs lisibles, recherche nommée, gestion explicite accessible au web.
- Identité, synthèse, jauge de victoires et statistiques brutes séparées.
- Textes longs, progression, historique et commandes accessibles par défilement à grand texte.
- Série actuelle et seuil réel explicites ; pas d’objectif de carton rouge.

Réserves P2 non bloquantes : empilement important sur desktop à 200 %, identité haute à grand texte, historique uniformément vert plutôt que statuts visuels différenciés. Les règles métier réelles et l’absence de progression fictive dans les cartes d’effectif sont justifiées.

## Statoo-reviewer — FAIL initial, correction TDD, puis PASS final

Bloquant identifié : un résultat classique A pouvait compter comme victoire avec un score contradictoire ou absent, et donc créer un faux badge de série.

Tests AVANT correction : quatre historiques corrompus (score contradictoire, A/B manquants, négatif) et un nul contradictoire échouent ; six classiques valides passent. Preuve `evidence/review-red.txt`.

Correction : vérifier la présence et la validité des scores classiques et la cohérence du résultat A/B/DRAW. Sinon résultat indisponible, aucun booléen victoire/nul/défaite et série interrompue. Tournois indépendants des scores classiques résiduels.

**PASS final**, aucun autre bloquant établi. 151 tests joueurs verts. Les agents n’ont modifié aucun fichier ni lancé Flutter. Une normalisation d’accolades sans changement de comportement a ensuite été effectuée et la garde de mutation revérifiée (`evidence/style-check.txt`).

## Limites

Verdicts issus du code et des widgets QA ; aucune certification Android/iOS physique, navigateur réel, PWA installée ou lecteur d’écran. Régression isolée finale et build consignés dans README.md.


## Dernière retouche de palette — deux PASS reconfirmés

Deux tests RED supplémentaires ont identifié les confirmations retombées sur la couleur primaire du thème. Rétablissement de Danger + onError pour Supprimer, et contour Danger de l’action du profil. Aucun calcul, garde ni mutation changé. 153 tests joueurs verts, build final validé ; 1 908 tests élargis verts avant cette retouche de palette.

Design-fidelity a inspecté `deletion-profile.png` et `deletion-roster.png` : **PASS confirmé**, caractère définitif explicite et séparation d’Annuler. Statoo-reviewer : **PASS final**, trois styles sémantiques cohérents, aucune modification fonctionnelle. Réserves P2 précédentes inchangées.
