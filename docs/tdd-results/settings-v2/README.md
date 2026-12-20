# Réglages V2 — préférences, règles et sauvegarde lisibles

## Scénarios et résultats attendus AVANT le code

Références : maquettes `r_glages_sauvegarde/code.html` et `groupe_partag_r_les/code.html`, `statoo-captures/07-reglages.jpg`, `docs/design-system.md`, CDC sauvegardes. Le CDC historique décrit une restauration locale ; les protections multigroupes et confirmations actuelles restent prioritaires.

- Apparence & Confort en tête : Sombre/Clair/Système accessibles, sélection réelle et persistante ; erreur d'enregistrement explicite, aucun succès optimiste. Valeur stockée inconnue : Système. Réponses de chargement tardives : aucune annulation du choix utilisateur.
- Joueur du mois : préférence personnelle existante, persistance et erreurs, attente/double clic protégés. Le calcul et le classement restent inchangés.
- Effets de célébration : préférence personnelle persistante réellement appliquée à la prochaine clôture ; réduction des animations du système prioritaire ; aucune modification des scores ni du résultat.
- Sections Terrain & Calcul du MVP, Caisse & Cotisations, Sauvegarde locale & Portabilité identifiables et ordonnées. Valeurs réelles et portée des réglages explicites ; aucun tarif, format ou coefficient fictif. Les contrôles existants sont conservés, avec aides distinguant personnel/local/commun et droits financiers.
- Sauvegarde : périmètre tous les groupes locaux explicite ; aucune date de dernière sauvegarde inventée. L'API actuelle confirme la préparation/remise au système, pas la conservation du fichier. Message fidèle après retour, refus/erreur récupérables sans détail technique. Attente, double clic, fermeture et annulation du sélecteur : pas de faux succès ni de pop d'une autre route.
- Restauration : choix du fichier, aperçu, fusion/remplacement, confirmation destructive et invalidations conservés. Grand texte, noms/comptes longs et compteurs empilables ; commandes complètes accessibles au clavier et par défilement.
- Matrice : 320/393/1440 dp, 100/130/200 %, clair/sombre ; absence de groupe, groupe local/partagé/protégé, rôle finance/administration/lecture seule, erreurs et chargements.
- Isolation : aucune modification de app_database.dart, backup_service.dart, backup_payload.dart ou pubspec.lock. Leurs empreintes préexistantes sont dans excluded-work.json. Validation en archive HEAD avec superposition exclusive des fichiers du lot.

Les captures seront issues de fixtures Poppins/Remix, sans données réelles. Le SDK installé et la recette physique/PWA restent documentés séparément.

## Réalisation et arbitrages

- Sections : Apparence & Confort, Terrain & Calcul du MVP, Caisse & Cotisations, Sauvegarde locale & Portabilité, Groupe & Équipes, À propos. Largeur de lecture bornée sur le web, contenu et commandes défilants.
- Préférences personnelles indépendantes du groupe : thème, affichage du joueur du mois, effets de célébration. La nouvelle préférence d’effets est réellement utilisée à la clôture ; la réduction des animations du système reste prioritaire.
- Les tarifs, pondérations et minimums viennent des providers existants. Le minimum partagé reste en consultation comme auparavant ; les barèmes locaux/MVP sont nommés comme tels. Le détail des pondérations existantes est conservé dans un bloc dépliable. Aucun calcul ou droit financier modifié.
- La date de dernière sauvegarde est non vérifiée : le moteur existant ne distingue pas une remise au système d’un fichier effectivement conservé. L’interface annonce un fichier préparé et invite à vérifier l’enregistrement. Aucune date fictive ni faux succès après annulation du choix de fichier.
- Fusion et remplacement réutilisent le moteur et ses protections existantes. Pendant une restauration, une route d’attente dédiée bloque le retour système ; seul son retrait est autorisé à la fin. Une actualisation ratée après mutation n’est plus présentée comme un échec de la restauration elle-même.
- Les tuiles de groupe et l’accès collectif restent disponibles plus bas. Les deux tests historiques concernés défilent jusqu’aux commandes, avec dépendances isolées ; assertions conservées.

## Preuves TDD

| Étape | Résultat observé avant correction |
|---|---|
| RED initial | 29 échecs fonctionnels sur 43 scénarios, dont les effets non appliqués |
| Erreurs / aperçu | 3 échecs fonctionnels |
| Thème | 4 échecs sur 5 : refus d’écriture, exception de stockage, indices inconnus |
| Cache des préférences | 2 échecs sur 7 : un refus de persistance polluait le cache SharedPreferences |
| Restauration en attente | 2 échecs : concurrence et retour système |
| Restauration / actualisation | 1 échec : mutation réussie mal distinguée d’une actualisation ratée |
| Palette / hiérarchie | 1 échec avant couleurs sémantiques et titres 18 dp |
| Mots entiers | 2 échecs à 320/200 %, clair/sombre |

Passe ciblée finale : **61/61 PASS** (`evidence/focused-final.txt`). Cela inclut 37 tests Réglages V2, 7 tests de préférences, 15 scénarios de clôture dont la nouvelle préférence et 2 tests de tuiles de groupe existants. Les échecs initiaux, intermédiaires et les corrections de revue restent consultables ; la passe finale fait foi.

Revues : **design et code PASS final** (`reviews.md`). Analyse statique : aucune erreur, aucun avertissement ni diagnostic nouveau ; seules les informations Material dues au SDK installé restent présentes.

## Isolation et environnement

`excluded-work.json` conserve les empreintes initiales de app_database.dart, backup_service.dart, backup_payload.dart, pubspec.lock et du rapport navigateur préexistant. Ces fichiers n’ont pas été modifiés par le lot. Les sources de planning non suivies ne sont pas superposées aux archives de validation.

Les copies de validation proviennent de HEAD avec uniquement les fichiers de `owned-files.json`. La régression utilise donc la DB et le moteur de sauvegarde déjà commités, sans prétendre valider les modifications en cours.

SDK disponible : Flutter 3.50.1 / Dart 3.14.0 ; projet épinglé sur Flutter 3.47.5 / Dart 3.13.4. `--no-pub` réutilise le cache résolu : Riverpod 3.4.3 et GoRouter 18.0.1, avec les transitifs meta 1.19.0, test_api 0.7.14 et vector_math 2.4.4 du SDK installé. Aucun changement du verrou de dépendances inclus. Validation sur SDK épinglé, appareil physique et PWA installée distincte.

## Résultat final

- **2 346/2 346 tests Flutter PASS** : `test/features test/accessibility test/core` sur copie isolée. Cela inclut les tests de restauration, de migrations et de portabilité de HEAD.
- **61/61 tests ciblés PASS**, dont **45 nouveaux scénarios** du lot.
- **110 captures** : 18 Préférences, 18 Confort, 18 Terrain, 18 Caisse, 18 Sauvegarde, 18 commandes Sauvegarde et 2 aperçus de restauration.
- **19/19 tests du shell PWA PASS**, portail statique construit.
- **Flutter Web release JavaScript construit**, paquet universel de **40 ressources**, version `0f4736f4291d7063`.
- **Revues design et code PASS final** ; aucun bloquant restant établi.
- Les **5 empreintes exclues sont inchangées**. Aucun commit, push ou déploiement effectué.

`source-manifest.json` correspond aux sources actuelles et au build Web final. `regression-source-manifest.json` conserve le snapshot exact de la régression complète : seuls deux arguments de padding déjà égaux à leur valeur par défaut et deux `await` de style dans une fixture ont été nettoyés ensuite. Les 61 tests ciblés et le build ont été repris sur ces sources exactes ; aucun changement de comportement ou de rendu.
