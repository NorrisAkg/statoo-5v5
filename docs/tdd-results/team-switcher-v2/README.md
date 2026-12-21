# Changer de groupe V2 — identité et bascule fiables

## Contrat et résultats attendus écrits AVANT code

Références : maquette changer_de_groupe/code.html, accueil et carte shared_group_identity_card.dart, docs/design-system.md. Poppins/Remix, données de démonstration jamais recopiées. Le CDC v1.1 ne spécifie pas de nouveau protocole de bascule multi-groupe ; réutiliser les repositories et identifiants existants, aucune évolution DB/planning/sauvegarde.

- En-tête avec nombre réel de groupes, état actif explicite et accessible. Nom complet consultable si un nom court est utilisé ; format/localité et effectifs réellement chargés par teamId, singulier/pluriel. Un échec/chargement de compteurs ne vaut jamais zéro joueur.
- Groupe local : « Local sur cet appareil », aucune promesse de synchronisation. Groupe protégé/identité correspondante : ID réel et état via sharedSyncStatusProvider(id), tous les états conservés. Ne jamais projeter le rôle du compte connecté sur un autre groupe. Rôle connu seulement pour identité valide correspondante ; accès collectif toujours lecture seule ; ancien/absent/inconnu => rôle à vérifier/non renseigné.
- Un clic sur actif ferme sans écriture. Bascule vers un autre groupe : vérifier sa présence avant écriture, persister avant publication du nouvel activeTeamId, verrou applicatif et UI contre doubles clics. Succès : une seule bascule, fermeture et confirmation unique. Échec lecture/écriture/disparition : groupe courant conservé, message récupérable sans détails techniques, réessai possible. Aucun score/participation/préparation copié, aucune commande sportive/comptable ajoutée.
- Pendant bascule : progression et commandes désactivées ; la lecture de l’ancien groupe reste cohérente jusqu’à persistance. Un callback tardif ne dépile pas une autre route ; fermeture de feuille/disposition du provider ne provoque pas de mutation Riverpod après disposal. La persistance interne du repository existant n’est pas modifiée et ne reçoit aucune nouvelle promesse d’atomicité DB.
- Liste vide, chargement et erreur : Créer et Rejoindre restent accessibles ; vrai bouton Réessayer sur erreur. Créer/Rejoindre ferment une seule fois et ouvrent les routes existantes, y compris double callback. Retour/fermeture sans mutation.
- Cadrage : 320/393/1440 dp, texte 100/130/200 %, clair/sombre, noms/lieux longs, statut et rôles complets, cibles >=48 dp, focus clavier, défilement jusqu’aux actions et largeur bornée desktop. Pas de réduction de texte.
- Tests provider et widgets écrits avant code puis preuve RED fonctionnelle. Revues design puis code distinctes. Régression/build sur archive HEAD + fichiers owned-files.json uniquement ; empreintes des travaux exclus vérifiées. Aucun commit automatique.

Complément avant code : rejeter une réponse de repository pour un autre identifiant ; si le contexte actif a changé pendant la lecture préalable, ne pas écrire une bascule devenue périmée.

Complément de cadrage avant correction : erreur de liste à 320 dp / texte 200 %, mot « Réessayer » entier, commande atteignable et réessai fonctionnel dans les deux thèmes.

## Scénarios de concurrence ajoutés en revue, avant correction

La sélection directe (connexion/récupération) et le sélecteur doivent partager une file de persistance : B en cours puis C demandé => B puis C persistés et C actif en fin ; pas de publication avant persistance. Échec de C => dernier succès B cohérent, file réutilisable. Retour A pendant B respecté ; doublon B en file sans écriture inutile ; disposal abandonne les opérations encore en file sans toucher Riverpod après fermeture. Le repository existant et son schéma restent inchangés.

Cas SWP13 ajouté avant correction : réserver l’ordre dès la demande du sélecteur, avant la lecture du groupe ; une sélection directe plus récente ne doit pas passer devant puis être écrasée quand cette lecture se termine. La coordination doit inclure lecture préalable et persistance.

## Comportement livré

- Feuille bornée à640 dp sur desktop, compteur réel de groupes, identité active explicite, nom court et nom complet, format/localité et compteurs par identifiant.
- Identité partagée : numéro, statut réel du service et rôles de la seule identité valide correspondante. Les autres groupes protégés annoncent un rôle à vérifier ; le mode collectif annonce lecture seule ; les groupes locaux restent explicitement locaux.
- Sélections du sélecteur et des chemins connexion/récupération coordonnées dans une file applicative, y compris la lecture préalable. Une erreur conserve le dernier groupe persisté et laisse les demandes suivantes fonctionner.
- Progression pendant bascule, récupération après erreur sans faux succès, garde contre doubles clics et callbacks tardifs. Création/rejoindre conservent les routes existantes et leur fonctionnement sans données chargées.

## Traçabilité TDD et fixtures

- `evidence/red.txt` : 4 PASS /47 échecs observés avant code applicatif. Notamment publication trop tôt, erreurs avalées, doublons, groupe absent/hors contexte, métadonnées manquantes. Un test en échec ne représente pas nécessairement un défaut distinct.
- Le premier lancement comportait un override Riverpod mal ciblé : corrigé avant le RED compilable, conservé dans fixture-setup.txt, pas revendiqué comme RED fonctionnel.
- L’assertion de navigation a été corrigée pour observer l’écran poussé et son paramètre rejoindre, puis le retour en un seul pop. L’URI publique de GoRouter ne reflète pas par défaut les push impératifs ; cette assertion de fixture n’est pas revendiquée comme défaut applicatif.
- `selection-race-red.txt` : 1 PASS /5 FAIL avant la première coordination des demandes directes ; `read-write-order-red.txt` : SWP13 FAIL avant réservation de l’ordre dès la lecture préalable.
- `error-framing-check.txt` : les deux variantes erreur à320/200 passaient sans correction spécifique ; vérification de cadrage, pas preuve RED.
- `green.txt` final : **61 PASS**, soit60 nouveaux scénarios (16 applicatifs et44 widgets) et le test historique du sélecteur.

## Reproduire et périmètre de validation

Archive `git archive HEAD mobile web/tests/fixtures` puis superposer uniquement les5 fichiers de owned-files.json. Réutiliser le package_config du cache local avec `--no-pub`. Les archives de régression, démarrage et build ont exactement les mêmes empreintes que source-manifest.json.

```sh
cd mobile
flutter test --no-pub test/features/team/team_switcher_v2_provider_test.dart test/features/team/team_switcher_v2_test.dart test/features/team/team_switcher_test.dart
flutter test --no-pub test/features test/accessibility test/core
flutter test --no-pub test/startup test/design/browser_app_frame_test.dart test/design/navigation_responsive_test.dart
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub --no-wasm-dry-run
```

Ajouter `--dart-define=SPORT_CAPTURE_DIR=/chemin/absolu/captures` au lancement ciblé pour les preuves QA. Ne pas lancer deux opérations Flutter concurrentes dans le même dossier.

## Limites et exclusions

- Aucune modification ni import du planning, aucune modification DB/sauvegarde/dépendances. Sept empreintes de travaux préexistants conservées dans excluded-work.json et excluded-work-check.json. La persistance interne de setActiveTeamId reste celle du repository commité : aucune nouvelle garantie d’atomicité DB revendiquée.
- SDK installé Flutter3.50.1 /Dart3.14.0 au lieu du pin3.47.5 /3.13.4. Cache de paquets réutilisé, sans pub get ; analyse ciblée : zéro erreur/avertissement, une dépréciation Material héritée du SDK installé, aucun nouveau diagnostic de style.
- L’archive a d’abord tenté le téléchargement SQLite indisponible (log native-assets-initial.txt). Relance avec le binaire déjà en cache, empreinte identique à celle publiée dans le package sqlite3-3.5.2 ; voir native-assets-cache.json. Aucun paquet ou binaire téléchargé par le lot.
- 56 captures de widgets Flutter :18 ouvertures,18 positions premier groupe,18 actions et2 erreurs. Données QA fictives, véritables polices Poppins/Remix. Revues statiques et captures ne remplacent pas une recette appareil physique/PWA installée, lecteur d’écran ou contraste instrumenté.
- Réserve design P2 : cartes plus denses que Stitch pour préserver nom complet, lieu et plusieurs rôles.
- La commande Flutter par défaut n’est pas revendiquée entièrement verte : les25 échecs historiques des anciens harnais de cadrage/smoke, confirmés dans le lot Préparation V2, ne sont pas réparés ni intégralement rejoués ici. Les suites exécutées dans ce lot sont nommées ci-dessus.
- Aucun commit, push ou déploiement automatique pour ce lot.

## Validation de livraison

- **61/61 tests ciblés PASS**, dont60 nouveaux scénarios ;16 applicatifs et44 widgets couvrant les règles métier du lot.
- **20/20 tests de démarrage/navigation PASS**, sur une archive sans travaux DB/planning non validés.
- **19/19 tests du shell PWA PASS**, portail statique construit.
- **Build Flutter Web release PASS**, paquet universel de40 ressources, version `71695c4aa4c9ea94`.
- **Revues design et code PASS final** après les corrections TDD de concurrence ; ouverture à grand texte également relue.
- **56 captures** ; sept fichiers exclus inchangés ; même source finale pour la régression, le démarrage et le build (source-checks.json).

**Régression finale achevée : 2 475/2 475 tests features/accessibility/core PASS**, sur archive HEAD + seuls fichiers du lot. Les sources testées, compilées et relues correspondent aux sources de travail finales. Aucun commit, push ou déploiement effectué.
