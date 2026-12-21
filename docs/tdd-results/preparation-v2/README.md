# Préparation de séance V2 — créneaux rapides et reprise de l’effectif

## Contrat et scénarios AVANT code

Références : `nouvelle_s_ance_1_2/code.html`, `composition_tirage_2_2/code.html`, capture `04-seances-nouvelle.jpg`, design system Statoo et CDC création/composition. Les valeurs des maquettes sont des exemples, pas des règles de planification.

- Raccourcis : Maintenant reprend l’instant réel ; Aujourd’hui et Demain ne changent que le jour et préservent l’heure choisie. Arithmétique calendaire, fins de mois/année, années bissextiles, datepicker compatible après 2030. Aucun horaire habituel déduit/inventé, aucune planification ou écriture ajoutée.
- Dernière séance : dernière séance clôturée déjà jouée du groupe courant ; exclure brouillons et dates futures ; ordre déterministe en cas d’égalité. Vérifier sa présence dans le repository scopé avant lecture des participations.
- Effectif : reprendre uniquement les identifiants uniques des participants de cette séance encore actifs dans ce groupe. Exclure archivés, supprimés, inconnus, autre groupe et lignes d’une autre séance. Ne copier ni équipes historiques, ni scores, ni événements.
- Présents vides : reprise en un clic. Présents déjà choisis et différents : confirmation explicite, Annuler ne change rien. Conserver les affectations des joueurs présents dans les deux sélections, retirer seulement celles des joueurs écartés. Sélection déjà identique : aucune perte d’affectation.
- La recherche reste intacte et ne limite pas la reprise. Le nombre N est calculé depuis les joueurs réellement éligibles, jamais « 10 habitués » fictifs. Séance source/date et caractère clôturé explicites.
- Chargement/vide/aucun joueur actif/erreur/retry : commandes manuelles disponibles, pas d’action sur une valeur ancienne pendant rechargement. Aucun détail technique dans l’erreur.
- Concurrence : double clic protégé ; groupe, rôle, séance source ou joueurs modifiés pendant confirmation : pas d’application périmée. Un changement de groupe remet la préparation à zéro ; aucun setState après fermeture d’un sélecteur de date/heure sur l’ancien formulaire.
- Classique/tournoi, recherche/tout cocher/tirage, paramètres, minimum, équilibre, noms d’équipes, démarrage ou brouillon si séance active : étapes et validations existantes conservées. Aucun départ automatique à la reprise.
- TDD : UI existante en RED fonctionnel, puis contrats domaine/provider minimaux compilables et RED métier avant leurs implémentations. Aucun échec de compilation utilisé comme preuve RED.
- Recette : 320/393/1440 dp, texte 100/130/200 %, clair/sombre ; mots entiers, actions >=48 dp, clavier, fermeture et reprise. Captures de fixtures Poppins/Remix uniquement.
- Isolation : aucun import du module planning, aucune modification DB/sauvegarde/dépendances. Empreintes des travaux exclus dans excluded-work.json. Régression et build en archive HEAD avec les seuls fichiers du lot.

### Scénario ajouté en revue code, avant correction

Une décision de confirmation est unique : validation doublée et annulation suivie d’une validation tardive ne doivent ni fermer la route de préparation ni appliquer deux décisions. Le premier choix fait foi, aucune séance démarrée. Deux tests paramétrés reproduisent les callbacks en attente pendant la fermeture du dialogue.

## Résultat fonctionnel livré

- Date & Options : Maintenant, Aujourd’hui et Demain ; heure conservée sur les raccourcis de jour, sélecteurs natifs accordés au thème.
- Composition : carte « Reprendre la dernière séance » avec date source et nombre réel de joueurs actifs éligibles. Préparation manuelle disponible lorsque la source est vide, en chargement ou en erreur ; réessai explicite.
- Confirmation si une sélection différente existe ; affectations manuelles des joueurs conservés préservées ; historique sportif jamais recopié ; aucune séance créée par la reprise.
- Formulaire remis à zéro au changement de groupe, contrôle des permissions et du contexte après confirmation, protection des réponses tardives et décisions multiples.
- Largeur du contenu plafonnée à 760 dp sur desktop ; format de séance et champs adaptatifs, Poppins, thèmes et commandes d’équipe de 48 dp.

## Traçabilité TDD

| Preuve | Résultat avant correction |
|---|---|
| evidence/ui-red-baseline.txt | 2 échecs fonctionnels sur HEAD, fixture historique réellement passée |
| evidence/domain-provider-red.txt | 8 PASS, 12 échecs métier, contrats compilables |
| evidence/framing-red.txt | 8 échecs : mots de confirmation à grand texte et largeur desktop |
| evidence/format-red.txt | 1 échec : palette/typographie du sélecteur de format |
| evidence/design-review-red.txt | 3 échecs : Date entière clair/sombre et libellé singulier |
| evidence/commands-red.txt | 2 échecs : commandes d’équipe mesurées à 40 dp au lieu de 48 |
| evidence/decision-red.txt | 2 échecs : callback tardif dépilant la préparation |

Le premier ui-red.txt utilisait une date future par rapport à l’horloge réelle : la reprise n’était donc pas un RED concluant. La preuve de référence est ui-red-baseline.txt, rejouée sur HEAD avec une séance passée. Les erreurs de fixture/lecture RenderParagraph et l’assertion d’un compteur réservé à la recherche ont été corrigées dans les tests ; elles ne sont pas revendiquées comme des RED applicatifs.

## Reproduire

Créer une archive `git archive HEAD mobile web/tests/fixtures`, puis superposer uniquement les chemins de owned-files.json. Réutiliser le package_config du SDK/cache local sans pub get. source-manifest.json décrit la source finale ; build-source-manifest.json décrit l’archive compilée. Le seul écart concerne l’assertion de test du compteur ; les fichiers applicatifs sont identiques.

```sh
cd mobile
flutter test --no-pub test/features/sessions/preparation_v2_domain_test.dart test/features/sessions/preparation_v2_provider_test.dart test/features/sessions/preparation_v2_smoke_test.dart test/features/sessions/preparation_v2_test.dart
flutter test --no-pub test/features test/accessibility test/core
flutter test --no-pub test/design test/startup test/widget_test.dart
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub --no-wasm-dry-run
```

Pour les captures, ajouter `--dart-define=SPORT_CAPTURE_DIR=/chemin/absolu/captures` aux tests ciblés. Galerie : index.html. Ne pas lancer deux opérations Flutter concurrentes dans le même répertoire de travail.

## Périmètre et limites

- Archive HEAD + lot uniquement : aucune modification DB/sauvegarde/planning non validée incorporée aux tests de régression ou au build. excluded-work.json et excluded-work-check.json vérifient les empreintes conservées.
- SDK installé : Flutter 3.50.1 / Dart 3.14.0 et dépendances du cache, au lieu du pin documentaire 3.47.5 / 3.13.4. Aucun pub get ni changement de dépendance fait par ce lot. Les imports Material compatibles avec le pin sont conservés ; 9 infos de dépréciation héritées sur le SDK installé, zéro erreur/avertissement et zéro nouveau diagnostic de style.
- Observé : 56 captures QA de widgets Flutter avec Poppins/Remix, dont les confirmations à 320/200 %. Vérification automatisée du code commun et compilation web ; aucune nouvelle recette sur appareil réel, PWA installée, TalkBack ou VoiceOver. La parité fonctionnelle repose sur les mêmes écrans/providers Flutter et les mêmes étapes testées.
- Les cartes de composition restent hautes en desktop avec texte 200 % (réserve design P2).
- Aucun commit, push ou déploiement effectué pour ce lot.

## Suite complémentaire historique de cadrage/démarrage

`test/design test/startup test/widget_test.dart` : **273 PASS / 25 FAIL**. Les 25 mêmes échecs sont reproduits sur HEAD sans le lot, par replays ciblés achevés : 12 variantes Finance + 12 variantes Effectif (`design-startup-baseline.txt`) et 1 smoke d’accueil (`smoke-baseline.txt`). Comparaison exacte des noms dans historical-failures.json ; **aucun nouvel échec introduit**. Les variantes nouvelle séance, avec/sans clavier et texte agrandi, passent.

Le replay général initial de HEAD a été interrompu (code143) après une partie des cas ; son log est conservé dans design-startup-baseline-interrupted.txt, sans être utilisé comme preuve finale d’une suite complète. Les 25 échecs historiques ne sont pas réparés dans ce lot. La suite Flutter globale n’est donc pas entièrement verte, même si les scénarios de préparation le sont.

## Résultat final

- **69/69 scénarios TDD PASS**, intégrés à la régression de **2 415/2 415 tests** `features/accessibility/core` sur HEAD + lot uniquement.
- Complément cadrage/démarrage : **273 PASS / 25 échecs historiques**, tous reproduits sur HEAD ; aucun nouvel échec (détail ci-dessus).
- **19/19 tests du shell PWA PASS**, build Flutter Web release PASS ; paquet universel **40 ressources**, version `5bc9db5dd3a0ead9`.
- **56 captures** et revues design/code **PASS** après corrections TDD des constats.
- Analyse ciblée : zéro erreur/avertissement, 9 infos de dépréciation du SDK installé sur imports hérités ; aucun nouveau diagnostic de style.
- Les **7 empreintes exclues sont inchangées**. Tous les fichiers applicatifs compilés correspondent à la source finale ; l’archive de régression correspond aux 11 fichiers finaux du lot.
- Aucun commit, push ou déploiement effectué.

Fichiers de contrôle : results.json, source-checks.json, historical-failures.json, reviews.md. Les résultats ne prétendent pas valider les travaux DB/sauvegarde/planning en cours.
