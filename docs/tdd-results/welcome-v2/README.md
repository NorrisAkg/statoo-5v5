# Bienvenue V2 — créer ou rejoindre sans ambiguïté

## Contrat AVANT code

Références : bienvenue/code.html, écran onboarding et docs/design-system.md, docs/tdd-group-entry-2026-10-17.md. Même application Flutter mobile/web. Illustration de terrain locale existante réutilisée dans une carte rectangulaire compacte ; aucune photo externe non embarquée ou dépendance réseau ajoutée. Écart intentionnel à la photographie Stitch, à signaler en revue.

- Marque STATOO, titre Prêts pour le coup d’envoi ?, illustration de terrain176dp au maximum, deux cartes distinctes et message honnête : création locale utilisable hors connexion, rejoindre/synchroniser demandent une connexion.
- Aucun délai promis (ni30secondes ni2minutes), aucun rôle/ID/effectif fictif, aucun indicateur de connexion inventé. Formats et fonctionnalité existants uniquement.
- Libellés boutons Créer un groupe/Rejoindre un groupe conservés. Routes /creer-equipe et /groupe-partage?installation=1 inchangées ; aucune étape onboarding/groupe/effectif/accès Admin retirée ; aucune mutation DB ni changement de groupe actif depuis Bienvenue.
- Double clic/callback tardif : une seule navigation. Retour vers Bienvenue réactive le choix ; pendant route suivante les anciens callbacks ne poussent pas d’autre route. Clavier Tab/Enter sur boutons natifs.
- 320/393/1440dp, hauteurs568/900, texte100/130/200%, clair/sombre ; mots essentiels entiers, Poppins/Remix, actions48dp atteignables par défilement, largeur640maximum desktop. Contenu dans SafeArea, style système adapté au thème, aucune réduction du texte.
- TDD : scénarios écrits avant code, RED fonctionnel puis vert minimal. Revues design puis code. Aucune modification planning/DB/sauvegarde/dépendances ; archives HEAD+seuls fichiers owned et sept empreintes exclues conservées. Aucun commit automatique.

## Traçabilité TDD

- red.txt :1PASS/41FAIL avant modification applicative,42 nouveaux scénarios compilables. La première commande de lancement avait un mauvais répertoire de redirection et n’est pas revendiquée comme RED.
- typography-red.txt :2FAIL avant correction de la ponctuation orpheline ; espace insécable appliquée, deux thèmes revérifiés.
- green.txt :86PASS, dont44 nouveaux scénarios et42 tests historiques. Les fixtures historiques ont été adaptées aux nouvelles accroches et au défilement réel avant le clic Rejoindre ; aucune assertion métier supprimée.
- La boucle de matrice a reçu ensuite des accolades de style ; source finale rejouée en régression et compilée, sans changement de comportement.

## Reproduire et limites

`python3 docs/tdd-results/welcome-v2/isolate.py /tmp/welcome-validation` crée HEAD+seuls fichiers owned, réutilise le package_config local et le binaire SQLite existant dont l’empreinte est connue. Aucun pub get ni nouveau téléchargement.

```sh
cd /tmp/welcome-validation/mobile
flutter test --no-pub test/features/onboarding/welcome_v2_test.dart test/features/onboarding/group_entry_screen_test.dart test/features/shared/group_entry_test.dart
flutter test --no-pub test/features test/accessibility test/core
flutter test --no-pub test/startup test/design/browser_app_frame_test.dart test/design/navigation_responsive_test.dart
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub --no-wasm-dry-run
```

Captures : ajouter --dart-define=SPORT_CAPTURE_DIR=/chemin/absolu/captures au lancement ciblé. Galerie index.html :72 captures,36 configurations àdeux positions. Ne pas lancer deux opérations Flutter concurrentes dans le même dossier.

Sources identiques pour les archives de régression/démarrage/build ; quatre fichiers applicatifs/tests et aucun fichier DB/sauvegarde/planning/dépendances repris. Sept empreintes exclues inchangées. Aucun nouveau modèle ou annotation, donc aucune génération nécessaire.

SDK disponible Flutter3.50.1/Dart3.14.0 au lieu du pin3.47.5/3.13.4 ; cache existant, analyse sans erreur/avertissement ni nouveau style, trois dépréciations Material héritées. Illustration locale au lieu de photographie distante intentionnelle et relue, pas d’asset réseau requis.

Captures QA avec fontes Poppins/Remix réelles, pas de recette physique/PWA installée, lecteur d’écran ou contraste instrumenté. Les25 échecs historiques d’anciens harnais design/smoke documentés dans preparation-v2 ne sont pas réparés ou intégralement rejoués ici ; les suites exécutées sont nommées ci-dessus, sans prétendre que flutter test par défaut est entièrement vert.

Aucun commit, push ou déploiement automatique.

## Validation de livraison

- **86/86 tests ciblés PASS**, dont44 nouveaux scénarios et42 historiques.
- **20/20 tests de démarrage/navigation PASS**.
- **19/19 tests du shell PWA PASS**.
- **Flutter Web release construit**, paquet universel40 ressources, version `8b48f79f2f1d4541`.
- **Design/code PASS final**, réserve ponctuation levée ;72 captures.
- Sources de travail identiques aux snapshots de régression/démarrage/build ; sept fichiers exclus inchangés.

**Régression finale : 2 602/2 602 tests features/accessibility/core PASS**, sur archive HEAD + seuls fichiers du lot. Sources finales inchangées et identiques au build/démarrage. Aucun commit, push ou déploiement effectué.
