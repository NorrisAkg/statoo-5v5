# Coup de sifflet final V2

## Contrat avant code

Flutter commun mobile/web. Sources : CDC § séances/statistiques, design-system.md, maquettes coup_de_sifflet_final et coup_de_sifflet_final_clair, MatchMvpCard et parcours de clôture existant.

- En-tête explicite « Coup de sifflet final », état clôturé, variante classée/amicale et 2/3 équipes réelles.
- Résultat final en carte : chaque équipe et valeur, buts en classique / victoires en tournoi. Noms complets, aucun score inventé : — pour absent et message indisponible. Victoire A/B, nul et leaders multiples tournoi réutilisent les résultats calculés.
- Performances : buts, passes et buts non attribués conservés, aucune participation étrangère à la séance. MVP calculé avec poids métier existants, co-MVP conservés ; état vide explicite sans joueur inventé.
- Partage secondaire seulement si disponible, continuation primaire selon droits déjà vérifiés par le parent ; fermeture explicite sans déclencher une destination. Un seul choix par ouverture ; aucun callback sur une route recouverte.
- Actions verticales pleine largeur, cible >=48dp, contenu défilant, sans plafonner le texte. Clair/sombre, 320/393/1280dp, texte100/130/200%, noms longs, tournoi et classique. Animation facultative/réduction système conservées.
- Pas de migration ni de nouvelle écriture. Les 7 fichiers exclus sont suivis par SHA256 ; validation isolée HEAD + owned-files uniquement.

Tests écrits avant application : nouvelle suite celebration_v2_test.dart + régressions session_celebration, match_summary_poster et sport_close_continuation. Les tests RED doivent échouer sur les éléments V2 absents (pas sur compilation/fixture).

Écarts intentionnels maquette : dialogue accessible conservé ; partage système existant (aucune promesse WhatsApp), points MVP réels (aucune note fictive /10), avatar existant ; tournoi adapté en liste et grand texte empilé.

## Implémentation livrée

- `SessionCelebration` : titre stable, contexte classé/amical et format réel, carte des résultats et valeurs mises en avant sans répétition, MVP métier existant, vide explicite.
- Scores absents : `—` et « Résultat indisponible » ; aucune victoire déduite d'un zéro fictif.
- Partage secondaire optionnel, continuation primaire et fermeture explicite. Choix unique et route courante contrôlés dans le widget ; droits et transitions parent inchangés.
- Dialogue borné sur desktop ; marges adaptées à 320dp/200%, contenu défilant et sorties empilées >=48dp. Pas de changement de stockage ou de règles comptables.

## TDD et reproductibilité

`evidence/red.txt` : 3 PASS / 44 échecs fonctionnels attendus (éléments V2 absents, scores inconnus et sorties à protéger). `evidence/review-red.txt` : CF09 échoue avant simplification du score. Aucun échec de compilation utilisé comme RED.

`evidence/intermediate.txt` conserve une régression intermédiaire : mot « particulièrement » coupé à 320dp/200%. Correction par marges adaptées, sans plafonnement du texte. Les fixtures historiques sans thème ont été alignées sur AppTheme, requis par AppCard/context.colors.

Isolation : `python3 docs/tdd-results/celebration-v2/isolate.py /tmp/statoo-celebration-full`, puis depuis son `mobile/` :

```bash
flutter test --no-pub test/features test/accessibility test/core --reporter expanded
flutter test --no-pub test/startup test/design/browser_app_frame_test.dart test/design/navigation_responsive_test.dart --reporter expanded
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub --no-wasm-dry-run
```

Chaque commande utilise une archive distincte (full/startup/build) avec le même manifeste. Le binaire SQLite natif déjà en cache est réutilisé après SHA256 vérifié, sans téléchargement ni DB applicative. `owned-files.json` délimite exactement le lot ; `excluded-work-check.json` vérifie les 7 fichiers concurrents inchangés.

## Périmètre des preuves

120 captures de widgets, dans [la galerie](index.html), incluant les positions résultat/MVP/actions de la matrice 320/393/1280dp,100/130/200%,clair/sombre,classique/tournoi, ainsi que 12 régressions de nom très long. Révélation du MVP et de son nom vérifiée par défilement/hit-test dans CF01.

Revues distinctes design puis code : [PASS](reviews.md).

SDK disponible : Flutter3.50.1 / Dart3.14.0 ; pin projet Flutter3.47.5 / Dart3.13.4. L'analyse ciblée conserve 3 infos de dépréciation Material du SDK installé, sans erreur ni avertissement. Pas de migration vers material_ui dans ce lot.

La recette sur appareils Android/iOS et PWA installée, lecteur d'écran réel et mesure instrumentée de contraste ne sont pas couverts par ces captures de widgets. Le périmètre historique `test/design` complet + `test/widget_test.dart` comporte des finders V1 obsolètes signalés dans les lots précédents ; il n'est pas annoncé vert par ce lot.

Aucun commit ni push réalisé pour ce lot.

## Résultats finaux

| Vérification | Résultat |
|---|---|
| Nouveaux scénarios | 48 |
| Ciblés + régressions sportives | 85 PASS |
| Features / accessibilité / core | 2650 PASS |
| Démarrage et navigation responsive | 20 PASS |
| Shell PWA | 19 PASS |
| Build Flutter web release | PASS |
| Paquet universel | 40 assets, version `3cd3d3e78c815f00` |
| Analyse ciblée | 0 erreur, 0 avertissement ; 3 infos Material liées au SDK |
| Captures | 120 |
| Revues design / code | PASS / PASS |
| Même source ciblés / full / startup / build | Vérifié par SHA256 |
| 7 fichiers exclus | Tous inchangés |

Le premier processus de tests startup a été interrompu (code143, journal conservé dans `evidence/startup-interrupted.txt`) ; la relance complète termine à20PASS. La régression générale finale termine à2650PASS (code0). Résultats structurés dans `results.json`, preuves détaillées dans `evidence/`.
