# Groupe partagé V2 — accès, invitations et rôles lisibles

## Contrat écrit avant implémentation

Références : `groupe_partag_r_les/code.html`, `changer_de_groupe/code.html`, `docs/design-system.md`. Flutter partagé mobile/web. Aucun changement des droits métier ni du transport d'invitation.

- Identité : nom réel, compte connecté, rôles traduits ; un accès collectif reste explicitement en lecture seule même si sa liste de rôles est incohérente. Aucun compte fictif ni secret affiché dans la carte.
- Synchronisation : les huit états du provider existant sont rendus textuellement, réactifs ; « À jour » uniquement lorsque ce provider le confirme. Le groupe affiché est celui de la connexion, même si un autre groupe local est actif.
- ID : bouton explicite, copie uniquement l'ID ; succès après confirmation du presse-papiers, erreur lisible en cas de refus. Double clic, fermeture, changement de groupe/compte/serveur pendant la copie : aucun succès attribué à un autre contexte.
- Invitation : carte autonome avant la synchronisation et les comptes ; administrateurs individuels uniquement. Réutiliser le dialogue canonique (activation, rotation, révocation et message à copier), sans simuler un envoi WhatsApp. Pas de génération à l'ouverture de l'écran.
- Sélecteur : création et nouvelle entrée « Rejoindre un groupe » disponibles avec groupes, sans groupe, pendant chargement et erreur. Toutes les commandes restent accessibles en défilement à 320/393/1440 dp, textes 100/130/200 %, deux thèmes.
- Rejoindre depuis une connexion existante : formulaire explicite via URL dédiée, sans déconnexion à l'ouverture ou au retour ; après connexion réussie, présentation du groupe rejoint. Validation, mode lecture seule/gestionnaire et reprise d'erreur conservés.
- Non-régression : suites accès collectif, invitation, récupération, rôles, groupe/sélecteur ; aucun changement DB, réseau ou règle de permission.

Les captures sont issues de fixtures de test, pas d'un appareil physique ni d'une PWA installée.

## Précisions d'implémentation

- Le statut de synchronisation vient du provider existant, avec sa validation des données et son expiration, pour le groupe de la connexion affichée.
- L'invitation existante est un secret affiché une seule fois. La nouvelle carte ouvre son dialogue de gestion ; elle ne régénère pas automatiquement un code et ne prétend pas avoir envoyé de message WhatsApp.
- Un formulaire Rejoindre explicite est accessible par `/groupe-partage?rejoindre=1`, même lorsqu'un groupe est déjà connecté. Les changements de paramètres de cette route mettent à jour le mode présenté.
- La revue a ajouté un scénario bloquant : une tentative de connexion B refusée doit laisser A utilisable. Tests écrits avant la correction, puis transport d'authentification séparé sans bearer de A et publication cohérente du contexte après validation.
- Le bouton principal commun conserve désormais la police du thème. Son test échouait auparavant avec une famille Ahem au rendu des fixtures.
- Les tests historiques des commandes de gestion défilent maintenant jusqu'aux éléments construits paresseusement ; leurs assertions de permission et de mutation sont conservées.

## Environnement et périmètre

Flutter installé : 3.50.1 / Dart 3.14.0 ; le projet reste prévu pour Flutter 3.47.5 / Dart 3.13.4. Les informations de dépréciation Material provenant de ce décalage de SDK ne justifient pas de migration d'API dans ce lot.

Régressions et compilation Web dans des archives de HEAD avec superposition des seuls fichiers du lot. Les modifications préexistantes DB/sauvegarde, dépendances et planning sont exclues. Les captures sont des rendus Flutter de fixtures avec Poppins et Remix embarquées ; les tableaux de scénarios ne constituent pas une recette sur appareil ou navigateur installé.

## Preuves TDD et revues

| Phase | Résultat observé |
|---|---|
| RED initial (`evidence/red.txt`) | 44 échecs fonctionnels sur 48 scénarios, avant code applicatif |
| RED invitation (`evidence/invitation-red.txt`) | 12 échecs fonctionnels sur 15 scénarios |
| RED contexte/cadrage (`evidence/cadrage-context-red.txt`) | 9 échecs sur 53 scénarios |
| RED retrait de rôle (`evidence/role-refresh-red.txt`) | commande encore visible dans le dialogue ouvert |
| RED police (`evidence/fonts-role-red.txt`) | le texte du bouton principal perdait Poppins |
| RED paramètres de route (`evidence/join-query-red.txt`) | le mode ne suivait pas les changements de paramètres |
| RED préservation de connexion (`evidence/auth-preservation-red.txt`) | 18 échecs sur 19 scénarios supplémentaires |
| Ciblés finaux (`evidence/final-focused.txt`) | **146/146 PASS**, dont matrice complète du sélecteur et 19 scénarios d'authentification |
| Design et code (`reviews.md`) | **PASS final**, après correction TDD du bloquant de connexion |
| Analyse statique (`evidence/analyze-final.txt`) | aucune erreur ni avertissement ; 8 informations Material liées au SDK et 1 boucle sans accolades préexistante, aucun diagnostic nouveau |
| PWA shell (`evidence/shell-build.txt`) | **19/19 PASS**, portail statique construit |
| Flutter Web (`evidence/flutter-web-build.txt`) | release JavaScript construit, ressources locales |
| Paquet universel (`evidence/package.txt`) | **40 assets**, version `57aab6dcf14656f6` |

La première régression large (`evidence/regression.txt`) a identifié 30 échecs de fixtures : commandes maintenant construites après défilement et ancien libellé d'aide du sélecteur. Les assertions sont conservées. Une passe intermédiaire a été arrêtée volontairement pour prendre les dernières adaptations et la matrice complète (`evidence/regression-interrupted.txt`). La passe finale est consignée séparément dans `evidence/regression-final.txt`.

Le manifeste vérifie les sources applicatives utilisées pour la compilation Web et la validation. Aucun changement de source applicative après les revues finales ; seules des adaptations de fixtures et de style de tests ont suivi.

Les copies isolées réutilisent le `package_config` déjà résolu du SDK installé (`--no-pub`) : les paquets de test/transitifs `meta 1.19.0`, `test_api 0.7.14` et `vector_math 2.4.4` diffèrent du verrou HEAD prévu pour le SDK épinglé. Riverpod 3.4.3 et GoRouter 18.0.1 correspondent aux versions du projet. Aucun changement du verrou n'est inclus dans le lot. Détail : `environment.json`. La compatibilité avec le SDK épinglé et la recette sur appareil/PWA installée restent à confirmer dans cet environnement cible.

## Résultat final

**2 301/2 301 tests Flutter PASS** sur `test/features test/accessibility test/core` dans la copie isolée finale. Les migrations et vues SQLite de HEAD passent également. Les erreurs volontairement provoquées par les tests de rollback font partie des scénarios attendus.

**103 nouveaux scénarios** dans ce lot : 72 tests Groupe partagé V2 (dont 21 cas de sélecteur), 12 ajouts au dialogue d’invitation et 19 tests de préservation de connexion. Les 146 tests ciblés finaux incluent aussi les régressions existantes de dialogue et de gestionnaires.

**75 captures** : 18 identités, 18 cartes d’invitation, 18 dialogues et 21 sélecteurs. Galerie : `index.html`.

`source-manifest.json` correspond aux fichiers actuels. `regression-source-manifest.json` conserve le snapshot exact de la passe complète ; la seule différence ultérieure est une cascade de style dans le test HTTP de préservation, sans changement d’assertion. Les 7 fichiers applicatifs sont strictement identiques entre la passe complète, le build Web release et les sources actuelles.

Aucun commit, push ou déploiement effectué.
