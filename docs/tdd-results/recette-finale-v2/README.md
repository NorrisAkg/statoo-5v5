# Recette finale V2 — parcours réels et parité PWA/mobile

## Scénarios et résultats attendus avant correction

Version de départ : b227be0. Copie isolée HEAD ; fichiers planning/DB/sauvegarde préexistants exclus et empreintes conservées. Données QA fictives, profils navigateur neufs, backend local isolé ; aucun compte ou serveur de production utilisé. Chaque écart confirmé reçoit un scénario RED fonctionnel avant code, puis GREEN et régressions, revue design et code distinctes. Aucun commit automatique.

- RF01 Entrée : premier lancement, présentation, créer ou rejoindre. Créer un groupe, ajouter des joueurs en série, corriger/annuler ; reprise après fermeture et rechargement direct sans groupe fantôme.
- RF02 Sport classique : Date & Options, reprise/choix des présents, composition manuelle et tirage, confirmation relance/effacement, démarrage. Buteur/passeur/solo/CSC/non attribué, correction et annulation du journal, clôture et poursuite financière selon droits. Aucune étape omise sur web ; score, participants et historique persistés.
- RF03 Tournoi : trois équipes, buts distincts des victoires, correction, clôture et finance. Aucun mélange entre équipes/séances/groupes.
- RF04 Consultation : accueil, historique/filtres, classement/podium, stats, finances/filtres, profil/progression, réglages, changement de groupe. État vide/chargement/erreur et lecture seule distingués, pas de donnée ou de synchronisation inventée.
- RF05 Partagé : créer et rejoindre un groupe sur API QA locale, invitations/identité/rôles, refus en lecture seule, doubles actions et erreurs/reprise. Jamais de connexion de test au serveur réel.
- RF06 PWA réelle : manifeste, scope, installation/contrôles natifs si disponibles, service worker et précache, lancement hors ligne après chargement, fermeture/réouverture, nouvel onglet et persistance SQLite navigateur. Mise à jour sans perte de saisie ; distinguer simulateur de shell et vrai build Flutter.
- RF07 Fichiers : export/import QA via les dialogues réels, confirmations, annulation et erreur, contenu relu ; code DB/sauvegarde de HEAD uniquement, aucune intégration des WIP exclus.
- RF08 UX : 393/320 dp tactiles et 1280 dp souris/clavier, clair/sombre, texte 100/130/200 %, focus visible, commandes atteignables et noms complets ; screenshots des écrans et transitions. Pas d’échelle de texte simulée uniquement par viewport si le produit utilise l’échelle CSS native.
- RF09 Mobile : inventorier appareils/émulateurs et SDK ; exécuter les parcours sur cible réellement disponible, sinon séparer explicitement l’automatisation Flutter de la recette appareil. Tester le SDK épinglé 3.47.5 si disponible sans migrer les dépendances ou intégrer le lockfile WIP.

Le bilan distinguera tests réussis, écarts reproduits/corrigés, blocages d’environnement et points non vérifiés. Une présence de service worker ou des captures widget seules ne certifient pas l’installation native ni la parité sur appareil.

## Reproduire les contrôles finaux

Depuis la racine, créer une copie avec `python3 docs/tdd-results/recette-finale-v2/isolate.py /tmp/statoo-final-repro`. Le script recopie des métadonnées locales de dépendances pour amorçage : exécuter ensuite `flutter pub get --offline --enforce-lockfile` dans `mobile/` avec **le SDK 3.47.5**, avant toute validation épinglée.

```bash
# Dans la copie isolée, mobile/
/tmp/statoo-sdk-3.47.5/bin/flutter pub get --offline --enforce-lockfile
/tmp/statoo-sdk-3.47.5/bin/flutter test --no-pub --concurrency=2 test/features test/accessibility test/core
/tmp/statoo-sdk-3.47.5/bin/flutter build web --release --no-pub --target lib/main_web.dart --no-web-resources-cdn --no-wasm-dry-run
```

Depuis la racine du workspace, avec `RF_BUILD` pointant vers le `mobile/build/web` obtenu :

```bash
npm run test:web
RF_BUILD=/tmp/statoo-final-repro/mobile/build/web node --test --test-concurrency=1 web/tests/final-v2.e2e.mjs
RF_BUILD=/tmp/statoo-final-repro/mobile/build/web RF_WIDTH=320 RF_HEIGHT=760 RF_SCALE=2 RF_DARK=1 RF_CASE=classic RF_OUTPUT=/tmp/statoo-classic-captures node docs/tdd-results/recette-finale-v2/browser-flow-probe.mjs
RF_BUILD=/tmp/statoo-final-repro/mobile/build/web RF_WIDTH=1280 RF_HEIGHT=1000 RF_DARK=1 RF_TOURNAMENT=1 RF_CASE=tournament RF_OUTPUT=/tmp/statoo-tournament-captures node docs/tdd-results/recette-finale-v2/browser-flow-probe.mjs
```

Les pilotes `files-probe.mjs`, `groups-probe.mjs`, `form-layout-probe.mjs`, `update-probe.mjs` et `pwa-install-probe.mjs` acceptent le même `RF_BUILD`. Ils utilisent chacun un profil et un paquet temporaires ; l’installation PWA QA est désinstallée même après erreur.

Le partage requiert l’API isolée lancée avec `web/tests/serve.py` depuis une copie HEAD contenant `backend/`, sans `.env` du workspace. Elle utilise explicitement SQLite en mémoire sur `127.0.0.1:18085`. Exécuter `shared-probe.mjs`, puis `RF_ROLE=admin` pour les invitations. Le pilote redirige les requêtes API avant réseau ; les autres destinations externes sont bloquées.

Pour Android, le pilote et son driver sont archivés dans `mobile/` de ce dossier. L’ajout temporaire du SDK `integration_test` au pubspec a été fait uniquement dans la copie QA, jamais dans le workspace. Voir `rapport.md` pour la distinction entre validation fonctionnelle Android sur SDK installé et contrôles avec le SDK épinglé.
