# Effectif et profil joueur V2 — scénarios avant code

Références : CDC §6.1 et règles classement/archivage, maquettes `effectif_joueurs` et `profil_joueur_lucas`, captures historiques joueurs/profil, design-system.md. Flutter commun mobile/main_web.dart. Aucun changement des seuils métier ni migration.

## Résultats attendus

- Onglets Actifs/Archivés explicites, sélection sémantique, compteurs du groupe indépendants de la recherche, photos/initiales/tri et navigation conservés. Recherche nom/surnom dans l’onglet sélectionné, effacement ; vide global, onglet vide et aucun résultat distingués. État/recherche réinitialisés au changement de groupe ; aucune donnée d’un autre groupe, même si une fixture renvoie des lignes étrangères.
- Information statistique de la liste fondée sur le classement réel ; aucun badge, jauge ni objectif fictif ajouté à chaque joueur. Droits de création/modification/archivage/suppression conservés, cibles 48 dp et clavier ; suppression réservée au joueur sans participation confirmée. Bouton de gestion explicite en plus du geste long, pas d’action dépendant uniquement d’un geste mobile.
- Profil : identité/photo, synthèse et efficacité, statistiques brutes, badges, chimie et historique conservés. Ratio de victoire et points/match calculés sur séances classées ; sans dénominateur « — ». Chargement/erreur stats ou historique distincts de zéro/absence ; erreurs récupérables sans détails techniques. Ne jamais autoriser la suppression par défaut pendant une vérification.
- Prochain badge déterministe parmi objectifs non acquis : Série de feu 3 victoires classées consécutives, Fidèle au poste 5 apparitions clôturées, Hat-trick 3 buts en une séance, Chef d’orchestre 3 passes en une séance, Muraille victoire sans encaisser. Le badge historique de carton rouge reste affichable s’il est acquis, mais n’est pas proposé comme objectif.
- Série actuelle ≠ record acquis : perte/nul/résultat inconnu cassent la progression ; amicaux et brouillons ignorés pour la série, amicaux comptent dans les apparitions. Un badge débloqué le reste après perte de série. Objectifs de séance = meilleure séance, pas somme des buts/passes entre séances. Seuils de la maquette 5 victoires non repris.
- Progression bornée 0..cible et libellé explicite, vide => 0/5 apparitions, objectifs terminés => aucun faux prochain badge. Tri date/id déterministe, aucun double comptage de séance ; rejeter un historique ambigu doublonné plutôt que fabriquer un progrès. Données du joueur uniquement. Tournoi C et égalités partielles/complètes correctement qualifiés ; pas de clean-sheet déduit d’un tournoi sans score indépendant.
- Sans groupe pas de lecture joueurs ; arrivée à froid du groupe prise en charge ; réponses tardives ignorées ; anciennes commandes et confirmations ne peuvent ni ouvrir ni muter un autre groupe. Révocation de rôle reflétée, contrôle au clic et avant mutation. Erreurs de mutation visibles et contexte préservé.
- Matrice 320/393/1440 ×100/130/200 % ×clair/sombre, noms/surnoms/nombres longs, champs avec clavier, défilement et actions atteignables, glyphes/mots non rognés. Captures QA Poppins/Remix ; aucune recette appareil/PWA installée revendiquée.

TDD : tous les tests sont écrits avant le code du lot ; contrats vides compilables possibles, seuls les échecs fonctionnels après compilation constituent le RED. Revues design puis code distinctes, sans commit automatique. Les WIP existants sont exclus de la validation isolée.

## Implémentation

Effectif : état local recréé par groupe, onglets Actifs/Archivés avec vrais compteurs indépendants du filtre texte, recherche nom/surnom, tri existant, photos/initiales et points réels conservés. Le menu de gestion est explicite pour souris/clavier en plus du geste long ; aucune progression fictive ajoutée aux cartes. Pendant chargement et erreur les compteurs sont inconnus « — », pas zéro.

Profil : identité et avatar, synthèse responsive avec taux de victoire des séances classées, points/ratio/apparitions, statistiques brutes, trophées, prochain objectif, affinités et historique conservés. Les sources asynchrones ont leurs propres chargements et reprises ; aucune valeur zéro ni absence de badge supposée pendant une erreur. Suppression affichée seulement après confirmation du droit de suppression et de l’absence de toute participation, avec contrôle canonique dans le dépôt lors de l’action.

`PlayerBadgeRules` centralise les seuils existants : 3 buts, 3 passes, 3 victoires, 5 apparitions. La progression conserve la meilleure séance pour buts/passes, la série actuelle pour victoires et les apparitions clôturées. Un badge acquis reste fondé sur son record historique. Le choix du prochain objectif est déterministe ; sans historique, 0/5 apparitions ; lorsque les objectifs positifs sont acquis, aucun prochain badge artificiel. Les cartons rouges acquis restent consultables sans être proposés comme objectif.

L’historique transmet le type de séance en une lecture SQL existante, toujours filtrée joueur/groupe. Tournoi C et égalités partielles sont qualifiés ; aucun clean-sheet déduit des anciens scores d’un tournoi. Les classiques manquants, négatifs ou contradictoires ne créent pas de victoire ni de série. Tri date/id stable et détection des doublons avant le calcul.

Les commandes vérifient groupe et droits avant ouverture/confirmation/mutation ; les formulaires et feuilles ouverts affichent le changement de contexte. La suppression reste soumise à l’autorité existante du repository. Aucun nouveau schéma, compteur stocké ou appel par joueur dans la liste.

## TDD et preuves

- `evidence/red.txt` : 102 nouveaux tests initiaux, 7 PASS / 95 FAIL fonctionnels après compilation des contrats vides. Les contrats vides n’étaient pas une implémentation.
- `evidence/layout-red.txt` : glyphes de l’avatar et des badges rognés, ainsi que valeur sémantique de progression non numérique refusée par le SDK. Correction par adaptation de l’avatar, hauteurs de ligne et sémantique native de pourcentage ; pas de plafonnement du texte.
- `evidence/search-hint-red.txt` : 100 PASS / 2 FAIL sur le texte indicatif à 320/200 %. Icône décorative retirée à grand texte pour laisser la place au texte, sans réduire la police.
- `evidence/review-red.txt` : nouveaux cas remontés en revue, ajoutés avant leur correction ; cinq données corrompues échouent, six variantes valides passent.
- `evidence/green-before-palette.txt` : **151 tests joueurs verts**, dont **113 nouveaux** et **38 existants**. Domaine, SQL, erreurs/reprises, lecture seule, rôle révoqué via état partagé, confirmations anciennes, archivage, suppression refusée, groupe/réponse tardive, clavier et matrice responsive.
- `evidence/style-check.txt` : garde de mutation revérifiée après normalisation d’accolades sans changement fonctionnel ; test déjà inclus dans les 151, pas ajouté au total.

[Galerie des 92 captures QA](index.html) : 18 configurations (320/393/1440 ×100/130/200 % ×clair/sombre), chacune avec Effectif/Archivés et Profil/Progression/Historique, plus deux confirmations de suppression. Poppins et Remix embarquées ; noms/surnoms longs et grands chiffres à 200 %. Assertions de paragraphes, boîtes de glyphes et mots qui tiennent dans la largeur, pas seulement absence d’overflow. Les états d’erreur et les mutations sont des tests automatisés, pas une recette visuelle exhaustive de ces états.

[Revues design puis code : PASS après correction](reviews.md). Réserves non bloquantes conservées : hauteur des cartes, empilement à grand texte sur desktop, distinction visuelle des résultats de l’historique.

## Isolation et limites

Archive HEAD `99e63b6` + les 11 fichiers de `source-manifest.json`. Modifications parallèles de la base, sauvegarde, calendrier, dépendances et audits exclues. Configuration du cache de paquets réutilisée sans pub get ; les versions résolues sont celles de l’environnement. SDK installé Flutter 3.50.1 / Dart 3.14.0, projet prescrit 3.47.5 / 3.13.4.

Analyse ciblée : zéro erreur et zéro avertissement ; six infos préexistantes (quatre imports Material dépréciés par le SDK installé et deux dates explicites dans l’ancien harnais). Aucun nouveau lint.

Les deux anciens tests du lot4 ont reçu un groupe actif explicite : un écran sans groupe ne doit pas lire des joueurs. Leurs assertions d’erreur et de marge basse sont conservées.

Aucune recette sur appareil physique, clavier système Android/iOS, lecteur d’écran ou PWA installée. Les nouveaux tests de navigation utilisent des destinations QA et ne valent pas recette manuelle de l’édition ni du détail de séance. Validation consignée avant commit ; aucun push ni déploiement demandé.


## Validation finale — PASS

- Régression élargie dans une archive HEAD enrichie seulement du lot : **1 908 / 1 908 PASS en 7 min 28 s** (`evidence/regression.txt`). Périmètre : finance, accueil, classement, stats, séances, partage, joueurs, matrice accessibilité V2, commandes accessibles et photos.
- Ultime retouche de fidélité : rétablissement du rouge sémantique Danger dans les deux confirmations de suppression et le contour Supprimer du profil. Deux tests écrits et échoués avant correction (`danger-red.txt`). Aucun calcul, garde ou mutation modifié.
- Après cette retouche : **153 / 153 tests joueurs PASS en 1 min 08 s**, dont **115 nouveaux** et **38 anciens** (`green.txt`). Les 151 tests joueurs de la régression sont rejoués, plus les deux nouveaux ; les totaux 1 908 et 153 ne s’additionnent pas.
- 92 captures finales régénérées avec les sources de la retouche ; les deux confirmations ont été inspectées, puis PASS design reconfirmé. PASS code final confirmé sur les trois styles.
- Build JavaScript release `lib/main_web.dart` final : **PASS en 100,4 s**, ressources locales sans CDN. Dry-run WebAssembly désactivé ; aucun build Wasm revendiqué.
- `npm run build:web` : **19/19 modules Web** verts, portail statique empaqueté. Assemblage du build Flutter final : **40 ressources** précachées dans `web/universal-dist` (sortie locale ignorée), version dans `evidence/package.txt`. Aucune publication ni installation PWA.
- Analyse finale : aucune erreur ni avertissement ; six infos préexistantes inchangées.

Le manifeste conserve les hashes de la régression élargie avant la seule retouche de palette (`broad_files`/`broad_isolated`) et ceux des tests joueurs/build finaux (`files`, `isolated`, `build_isolated`). Les autres modules sont inchangés entre ces deux phases. Les fichiers du workspace correspondent à la version finale testée ; aucun résultat de la première régression antérieure au correctif de revue n’est revendiqué comme validation finale.

Le périmètre n’est pas la suite de tout le monorepo ; backend, calendrier et autres fonctionnalités hors des chemins testés ne sont pas revendiqués. À la fin de la validation : index Git vide ; aucun push ni déploiement. Autres travaux locaux préservés.
