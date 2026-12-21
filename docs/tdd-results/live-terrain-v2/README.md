# Séance en cours V2 — tableau de score et commandes terrain

## Contrat et résultats attendus AVANT code

Sources : CDC §5/6.2 (participations, score, clôture), design-system.md, maquettes s_ance_en_cours / s_ance_en_cours_clair / tournoi_3_quipes ; références Flutter SessionHeader et SessionCelebration.

- LT01 : écran complet actif, classique/tournoi,320/393/1280dp,100/130/200 %,clair/sombre. Tableau de score avant commandes et effectif. Équipes/noms longs complets, score réel ou —, aucun FittedBox de texte ; cible48dp, défilement jusqu'aux actions et effectif, captures réelles Poppins/Remix. Un seul chemin de but par équipe en tête, aucun bouton générique redondant. Pas de chronomètre ou de synchronisation distante fictive.
- LT02 : match buts A/B ; tournoi victoires A/B/C + buts dérivés des participations de la séance et non attribués, indépendants des victoires. Retrait victoire désactivé à0. Aucun effet métier nouveau.
- LT03 : attribution A/B/C réutilise buteur→passeur ; annulation sans écriture ; doubleouverture bloquée ; joueur étranger exclu des noms/comptages/buts/MVP et des feuilles. Changements groupe, séance, droits ou route avant retour ne doivent pas écrire.
- LT04 : victoire +/- enregistre payload existant, annulation dernière action seulement si journal chargé sans erreur et non vide. Une écriture à la fois ; but/victoire/annulation/discipline/clôture désactivés pendant écriture. Erreur récupérable et nouvel essai possible ; pas de succès tardif après changement de contexte.
- LT05 : lecture seule/droits en chargement ou erreur : scores/joueurs/journal lisibles, aucune mutation. Journal absent, chargé vide ou en erreur distingués ; nouvelle lecture possible sans perdre les statistiques.
- LT06 : journal accessible directement, clôture conserve confirmation, blocages et continuation financière existants ; retardataires conservés. Brouillon non actif et séance clôturée gardent leurs actions Démarrer/Rouvrir et aucun tableau terrain.
- LT07 : chargement séance/participants, introuvable, erreurs et nouvelle lecture ; aucune donnée technique affichée dans les nouveaux états d'erreur. Changement de séance/groupe pendant feuille discipline protégé comme pour le but.

Périmètre UI/application appelante, aucune DB/migration/sauvegarde/planning. Tests de la suite nouvelle écrits avant application ; tests RED sur SessionDetailScreen existant (sans référence à un widget encore absent). Régressions sportives et persistance SQLite existantes conservées.

Écarts intentionnels Stitch : pas de faux chrono, pas de badge À jour distant ; disposition empilée à grand texte ; commandes dans le contenu défilant pour éviter un pied fixe envahissant. Points et statistiques réels uniquement.

## Scénarios ajoutés lors de la revue code, avant correction

LT13 : annulation ciblée d'un carton via SnackBar garde le même verrou jusqu'à persistance. LT14 : callbacks de clôture/suppression capturés avant une écriture n'ouvrent pas de confirmation pendant celle-ci (fixture clôturable, résultat et effectif valides). LT15 : annulation proposée dans l'ancien groupe ignorée après bascule. LT16 : annulation ciblée conservée après départ de la route, dans le même groupe. LT17 : pendant une autre écriture, proposer de réessayer l'annulation, sans écriture concurrente ni perte de la cible. LT18 : une confirmation de suppression tardive après changement de groupe ou retrait de droit ne supprime rien.

## Implémentation

- Vue active dédiée dans SessionDetailScreen, titre adapté au grand texte ; brouillon non actif et séance clôturée gardent leurs parcours.
- LiveTerrainScoreboard présente les valeurs réelles, sans réduction automatique de police, noms complets et commandes propres à chaque équipe. Tournoi : victoires principales, buts des participations de cette séance + non attribués en secondaire ; aucune nouvelle règle ni cumul statistique.
- LiveStatsPanel en mode terrain mutualise l'écriture, les commandes, les erreurs et le verrou. Annulation du journal et annulation ciblée d'un carton restent distinctes ; la seconde garde son entrée d'origine et propose Réessayer si une autre écriture est en cours. Le groupe source est revérifié, y compris après changement de route.
- Les callbacks de clôture et suppression sont protégés à l'entrée. La suppression recontrôle groupe, séance, droits et route après confirmation. Clôture, validations métier et continuation vers la finance réutilisent le parcours existant.
- Journal chargé/vide/erreur/chargement distingués, annulation désactivée si l'état ne permet pas de connaître la cible. Erreurs de lecture réessayables, statistiques conservées quand seul le journal est indisponible.

## TDD observé

- `evidence/red.txt` : 3 PASS / 58 échecs fonctionnels attendus, avant code applicatif. Aucun échec de compilation/fixture retenu comme RED.
- `evidence/review-red.txt` : 4 PASS / 1 échec du scénario LT08 avant correction du double signe+ ; LT09–12 vérifient les gardes déjà présentes.
- `evidence/code-review-red.txt` : annulation hors verrou, suppression capturée, groupe source et annulation concurrente reproduits. `code-review-close-red.txt` isole le callback de clôture avec un résultat et une composition valides. `delete-scope-red.txt` reproduit les deux confirmations de suppression périmées.
- `evidence/intermediate.txt` conserve les mots coupés dans les boutons et sélecteurs trop étroits. Correction par bouton compact contextualisé et empilement, sans plafonnement du texte.
- `evidence/intermediate-snackbar-transition.txt` conserve le test observant Réessayer avant la transition native ; attente corrigée par deux pumps bornés de300 ms, sans pumpAndSettle pendant l'écriture volontairement bloquée. `retry-transition-green.txt` confirme ce scénario.

## Reproduction et isolation

`python3 docs/tdd-results/live-terrain-v2/isolate.py /tmp/statoo-live-full` recrée HEAD + les 9 fichiers de `owned-files.json`. Les configurations de packages en cache sont copiées, ainsi que le binaire SQLite natif déjà présent après SHA256 vérifié. Aucune DB applicative, aucun travail planning/DB/sauvegarde ni pubspec.lock local non validé n'est copié.

Depuis le `mobile/` de chaque archive indépendante :

```bash
flutter test --no-pub test/features/sessions/live_terrain_v2_test.dart test/features/sessions/sport_flow_v2_test.dart test/features/sessions/sport_close_continuation_test.dart test/features/sessions/live_stats_panel_test.dart --reporter expanded
flutter test --no-pub test/features test/accessibility test/core --reporter expanded
flutter test --no-pub test/startup test/design/browser_app_frame_test.dart test/design/navigation_responsive_test.dart --reporter expanded
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub --no-wasm-dry-run
```

Captures activées sur la première commande par `--dart-define=SPORT_CAPTURE_DIR=<chemin>/captures`. Source commune vérifiée par SHA256 entre workspace et archives green/full/startup/build/final-analysis ; exclusions vérifiées dans `excluded-work-check.json`.

Une exécution générale a été arrêtée volontairement afin de reprendre sur le harnais de transition corrigé (`full-interrupted.txt`, sans verdict global retenu). `build-before-review.txt` est historique ; seules les preuves finales `green/full/startup/build` et leurs manifestes servent au bilan.

## Rendus et limites

[Galerie](index.html) :270 captures, dont234 de l'écran terrain complet.36 configurations classique/tournoi × 320/393/1280 dp × 100/130/200 % × clair/sombre, avant défilement puis chaque carte d'équipe, commandes et effectif.36 captures supplémentaires couvrent les composants/feuilles sportifs de régression. Données QA, Poppins et Remix embarqués ; aucun écran utilisateur ni réseau utilisateur modifié.

[Revues design puis code](reviews.md) : PASS final après corrections. Pas de chronomètre, de badge de synchronisation distante ni de donnée fictive tirés du HTML.

SDK installé Flutter 3.50.1 / Dart 3.14.0 ; pin projet 3.47.5 / 3.13.4. Analyse ciblée sur les 9 fichiers : 15 infos Material/Cupertino propres au SDK installé ; aucune migration de dépendance vers material_ui dans ce lot.

Les captures de widgets et le build ne certifient pas une recette Android/iOS ou PWA installée, le focus navigateur réel, TalkBack/VoiceOver ou le cycle offline/service worker. Les anciens finders V1 connus dans `test/design` complet et `test/widget_test.dart` ne sont pas annoncés verts ; les scopes validés figurent au bilan final.

Aucun commit ni push réalisé pour ce lot.


## Régression des sélecteurs historiques

`full-legacy-finders.txt` conserve la première passe complète : 2691 PASS / 33 échecs de cibles V1, tous localisés dans les 5 fichiers historiques désormais possédés par le lot. Adaptations : clé But d'équipe, titre actif, retardataires actif, icônes menu limitées aux PopupMenuItem, icônes/compteurs limités à la carte joueur et aux TeamTabPill ; défilement avant activation d'un sélecteur hors viewport. Les 76 tests de ces fichiers et les 75 nouveaux cas passent ensemble dans `legacy-green.txt` (151 PASS), sans test ignoré ni assertion métier/permission/semantics retirée.

LT20 ajoute le cas réel d'un seul but dans le compteur tournoi : RED dans `goal-unit-red.txt`, puis helper d'accord singulier/pluriel sans changement du calcul. Contre-revues design et code finales :PASS maintenu sur ce delta.


## Résultats finaux

| Vérification | Résultat |
|---|---|
| Nouveaux scénarios | 75 |
| Nouveaux + régressions saisie/clôture | 130 PASS |
| Nouveaux + tests historiques adaptés | 151 PASS (dont 76 historiques) |
| Cas ciblés distincts des deux suites | 206 PASS |
| Features / accessibilité / core | 2725 PASS |
| Démarrage et navigation responsive | 20 PASS |
| Shell PWA | 19 PASS |
| Build Flutter web release | PASS |
| Paquet universel | 40 assets, version `e2d0f4e1c7b61c76` |
| Analyse des 9 fichiers | 0 erreur, 0 avertissement ; 15 infos de dépréciation SDK |
| Captures | 270, dont 234 de l'écran terrain complet |
| Revues design / code | PASS / PASS |
| Source workspace / green / full / startup / build / analyse | Identique, SHA256 vérifiés |
| Source effective des 151 tests nouveau/historiques | Identique aux 9 fichiers finaux |
| 7 fichiers exclus | Tous inchangés |

Le bilan général final termine à 2725 PASS, code 0. Les fichiers `green.txt`, `legacy-green.txt`, `startup.txt` et `build.txt` sont les preuves finales, sur la même source. Le détail structuré est dans `results.json`. Les anciens journaux intermédiaires sont conservés comme preuves de diagnostic, sans être comptabilisés comme validations finales.
