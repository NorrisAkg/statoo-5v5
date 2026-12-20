# Classement V2 — podium et lecture des performances

Implémentation Flutter commune mobile/Web, onglet Points du Championnat.
Références : CDC §6.3, maquettes classement_podium / classement_podium_clair,
design-system et composants partagés du dépôt.

## Livré

- Podium 2/1/3 lorsque la largeur et les textes le permettent ; présentation
  numérique empilée sinon. Seulement les rangs réellement présents, sans place
  fictive ni doublon avec la suite du classement.
- Rangs du provider conservés ; aucune nouvelle formule, vue SQL ou éligibilité.
  Archivés classés conservés. Explication de départage conforme au SQL existant.
- Points, matchs, résultats V/N/D, buts/passes, surnoms, photos via PlayerAvatar,
  forme récente et mouvements de rang préservés. Chaque joueur ouvre sa fiche,
  avec navigation au clavier. Les autres onglets et le MVP sont inchangés.
- États de chargement, vide, erreur, reprise et actualisation explicites ;
  aucune ancienne donnée pendant un rechargement ou un changement de groupe.
  La forme peut échouer sans masquer le classement, avec sa propre reprise.
- Liste de la suite construite à la demande. Aucun changement de stockage,
  dépendance ou requête SQL. La forme conserve sa portée historique existante :
  cinq derniers matchs classés du groupe, pas un nouveau calcul mensuel.

## TDD et revues

[Scénarios R01–R10 écrits avant code](../../tdd-classement-v2.md).
Premier RED : 59 échecs fonctionnels et 5 succès, sans erreur de compilation.
Les scénarios asynchrones complémentaires ont été écrits avant implémentation.
Une erreur d’import pendant le premier essai GREEN n’est pas retenue comme RED.

Revue design : premier FAIL sur le nombre999999999 à320/200%, coupé entre
chiffres. Test de sélection numérique ajouté avant correction : largeur251,73dp
pour zone244dp, deux boîtes de sélection. Padding horizontal récupéré seulement
en mode empilé, police inchangée ; nombre entier sur une ligne, unité dessous
si nécessaire. **67/67 tests PASS**, dont 36 configurations de cadrage.

**Revue design PASS final**, vérification des captures corrigées. Réserves
esthétiques non bloquantes : podium plus haut et plus riche que la maquette,
statistiques secondaires denses et forme sur deux lignes dans les colonnes.
**Revue code distincte PASS**, aucun bloquant établi sur rangs, isolation,
performances, permissions de consultation, chargements, reprises ou navigation.

Régression étendue isolée : **1 487 succès / 2 échecs de harnais GT08** sur
1 489 cas. Le contrôle ancien cherchait Remix.medal_fill à moins de25dp de
l’avatar dans une liste horizontale ; cette composition est remplacée par le
podium. Banc adapté pour vérifier, pour chacun des trois joueurs, portrait,
nom et rang dans la même carte, centres alignés et absence de recouvrement.
Les deux cas393/100clair-sombre repassent **2/2**. Cette erreur de sélecteur ne
constitue pas un RED produit. Adaptation relue : **revue code PASS confirmé**.

Revalidation isolée finale classement + matrice accessibilité + photos :
**319/319 PASS**, comprenant les67cas dédiés et les deux GT08 adaptés. Aucun
correctif applicatif supplémentaire après les revues. Le test GT08 est le
quatrième fichier du lot, ajouté au manifeste ; les deux sources applicatives
restent exactement celles compilées et capturées.

Build Web JavaScript de production commun : **PASS (84,3s)**, CDN désactivé,
sans dry-run Wasm. Assemblage universel PWA : **PASS,40assets**.
Base isolée `8c030d0` + quatre fichiers du lot ; empreintes comparées au
checkout dans [source-manifest.json](source-manifest.json). Aucune modification
concurrente DB/settings/schedule/pubspec intégrée à cette copie.
Analyse des trois fichiers : aucune erreur/avertissement, trois infos
material.dart du SDK installé ; aucun diagnostic de style nouveau.
Shell PWA : 19 modules PASS et portail assemblé.

## Preuves et limites

[Galerie des 74 captures](index.html). Données QA synthétiques ; Poppins et
Remix embarquées. Noms/surnoms et grands nombres complets, sans FittedBox ni
troncature. Les tests vérifient les mots lorsqu’ils peuvent tenir dans la zone,
et le nombre entier du cas limite confirmé en revue.

Les règles et SQL antérieurs sont préservés ; le widget ne recalcule pas les
rangs. Le bouton « Règles & Barème » de la maquette et la refonte des autres
onglets ne font pas partie de ce lot. Aucun faux portrait ni nombre Stitch.

Pas de recette sur appareil, lecteur d’écran ou PWA installée. Les tests de
widgets, le clavier simulé et le build Web ne certifient pas le tactile, le
clavier physique, les annonces vocales ni le service worker en conditions réelles.
Les modifications concurrentes DB/settings/schedule/pubspec restent exclues du
lot isolé. Aucun commit demandé pour ce lot.

[RED initial](evidence/red-initial.txt), [RED async](evidence/red-async.txt),
[RED nombre](evidence/red-number.txt), [GREEN captures](evidence/green-67-captures.txt),
[analyse](evidence/analysis.txt), [shell](evidence/shell-pwa.txt).


SDK réellement utilisé : Flutter3.50.1 / Dart3.14.0 ; le dépôt annonce
Flutter3.47.5 / Dart3.13.4. Aucune mise à jour de SDK ou de dépendance livrée.
Analyse finale des quatre fichiers : zéro erreur/avertissement, quatre infos
material.dart liées au SDK et une info de boucle sans accolades préexistante
dans le banc accessibilité. [Diagnostic complet](evidence/analysis-complete.txt).

[Régression initiale](evidence/regression-initial.txt),
[GT08 corrigé](evidence/gt08-green.txt),
[revalidation finale319](evidence/regression-final-319.txt),
[build Web](evidence/build-web.txt), [package PWA](evidence/package-pwa.txt).
