# Historique des séances V2 — scénarios avant code

Références : CDC §6.2 et §7 (historique local jusqu’à 500 séances), `s_ances_historique/code.html`, `accueil_five_du_mercredi/code.html`, capture historique 03 et design-system.md. Flutter commun mobile et Web.

## Résultats attendus

- Toutes, En direct (brouillon actif seulement), Classées, Tournois, Point financier à faire, Amicales et Brouillons : filtres exclusifs, compteurs réels et stables, sémantique sélectionnée ; conserver les anciens prédicats.
- Reprendre la séance active depuis sa carte mise en avant ; aucune double carte. Garder dates/groupes mensuels, scores, effectifs et tournoi. Consultation sportive pour tous ; création selon droit sport.
- Statut financier calculé sur les points persistés et leurs alias canoniques, jamais sur le score ou la clôture sportive. Un point renseigné, même partiellement payé, ne signifie pas cotisations réglées. Annulation explicitement libellée.
- Point manquant : « à faire » pour une période jusqu’à aujourd’hui et à partir de la reprise comptable ; période future « À venir », antérieure « Avant la reprise ». Un point existant reste consultable quelle que soit sa date.
- Lecture seule : accès « Consulter le point financier » ; écriture autorisée : « Renseigner » ou « Ouvrir ». Contrôle du groupe et des droits au clic ; aucune écriture comptable dans l’historique.
- Chargement / erreur financière : aucun faux zéro ou statut payé ; liste sportive disponible, message et réessai financier indépendant. Échec sportif récupérable, détails techniques masqués. Vide global et vide filtré distincts, retour Toutes.
- Sans groupe : aucune lecture ; changement de groupe : filtre réinitialisé, aucune ancienne carte/point ni action ancienne ; requêtes tardives ignorées. Sauvegarde financière invalide les statuts/compteurs.
- Couche data : lecture groupée sans écriture ; alias, deux séances même date distinctes, groupe étranger, point annulé, données corrompues et volume 500.
- UI : 320/393/1440 dp × 100/130/200 % × clair/sombre ; libellés complets, cibles ≥48, défilement des filtres et contenu, navigation clavier. Captures QA synthétiques et vérification de paragraphes, pas seulement absence d’overflow.

La finance demeure indépendante de la clôture sportive, conformément au calcul existant des périodes manquantes. Le filtre compte les séances concernées, y compris plusieurs séances liées au même point ; il ne prétend pas compter des échéances financières distinctes.


## Implémentation et preuves

- `SessionsScreen` commun à mobile et `main_web.dart` : filtres défilants compacts avec compteurs, reprise de la séance active épinglée sans doublon, cartes paresseuses par séance et mois, largeur desktop limitée à 1040 dp.
- Statuts purement descriptifs, résolus via les alias comptables : point à faire, renseigné, annulé, à venir, avant reprise. Aucune mutation ni conclusion sur le règlement des membres dans l’historique.
- Lecture `FinanceRepository.sessionPoints(group)` en une requête SQL groupée, indépendante du nombre de cartes, sans création de référence. Les points globaux existants sont aussi observés pour invalider après sauvegarde.
- Chargements, erreurs et réessais distincts ; compteurs inconnus « — » ; contrôles des anciens callbacks au changement de groupe ; filtre remis à Toutes.
- Pastilles A/B/C dimensionnées avec le texte après reproduction d’un rognage des glyphes à 200 %. Filtres bornés à la largeur utile sans plafonner la taille du texte.

### TDD constaté

Tests écrits avant l’implémentation. Le contrat `sessionPoints` a d’abord été un stub compilable renvoyant une carte vide ; il ne constituait pas une implémentation de la lecture. Le premier essai présentant des erreurs de fixture/compilation n’a pas été compté comme RED.

- `evidence/red.txt` : échecs fonctionnels des filtres et de la lecture financière avant implémentation (10 PASS / 46 FAIL sur le premier périmètre exécuté).
- `evidence/glyph-red.txt` : lettre A de hauteur 33,64 dp contrainte à 24 dp à texte 200 %, puis adaptation des pastilles.
- `evidence/retry-red.txt` : source financière en échec non reprise, puis invalidation de la source et de la projection.
- `evidence/pills-red.txt` : filtre Toutes large de 361 dp à 393 dp, puis composition compacte laissant voir les filtres voisins.
- `evidence/green.txt` : 67 PASS, dont 65 tests dédiés et 2 tests historiques ; calculs de dates, SQL avec alias et 500 séances, filtres, erreurs/réessais, isolation, requêtes tardives, consultation, création, clavier, invalidations, matrice responsive.

[Galerie des 54 captures QA](index.html) : 18 configurations × vue initiale / tournoi défilé / barre des filtres défilée. Poppins et Remix embarquées ; contrôle des paragraphes, des glyphes et des mots qui tiennent dans leur largeur, en plus des exceptions de layout.

### Isolation et limites

Validation finale sur une archive de HEAD `a2d8f1b` enrichie uniquement des neuf fichiers listés dans `source-manifest.json`. Les modifications parallèles d’`app_database.dart`, de sauvegarde, du calendrier et du verrou de dépendances sont exclues. La configuration du cache de paquets est réutilisée, sans `pub get` ni accès réseau ; les versions effectivement résolues sont celles de l’environnement.

SDK installé : Flutter 3.50.1 / Dart 3.14.0 ; le projet prescrit Flutter 3.47.5 / Dart 3.13.4. Analyse ciblée : zéro erreur et zéro avertissement ; quatre infos préexistantes sur les anciennes lignes (trois imports Material dépréciés par le SDK installé et une boucle sans accolades). L’import du nouveau harnais utilise une suppression locale documentée pour conserver la compatibilité avec le SDK prescrit.

[Revues design puis code : PASS](reviews.md). Pas de recette téléphone, clavier système mobile, lecteur d’écran, navigateur réel ou installation PWA dans ce lot. Les tests de navigation dédiés utilisent des destinations QA ; ils ne constituent pas une recette manuelle du formulaire financier.

Lot validé avant commit. Aucun push ni déploiement demandé. Les autres travaux locaux sont préservés.


### Web et PWA

- `npm run test:web` : 19/19 modules verts, aucun test ignoré.
- `npm run build:web` : tests PWA et paquet du portail statique validés.
- Build JavaScript release `lib/main_web.dart` : PASS en 101,2 s, ressources locales, sans CDN. Le dry-run WebAssembly a été désactivé ; aucune validation d’un build Wasm n’est revendiquée.
- Assemblage depuis le build isolé : 40 ressources précachées, version `63c182dc7bbac3a2`, sortie locale ignorée `web/universal-dist`. Ni publication ni déploiement.
- Fichiers du workspace, de l’archive isolée et du manifeste SHA-256 comparés : 9/9 identiques.


### Régression finale isolée — PASS

`flutter test --no-pub test/features/finance test/features/home test/features/ranking test/features/stats test/features/sessions test/features/shared test/accessibility/v2_large_text_test.dart test/accessibility/v2_home_sync_test.dart test/accessibility/v2_avatar_test.dart test/accessibility/commands_test.dart test/core/media/player_photo_test.dart --reporter expanded`

**1 677 / 1 677 tests verts en 3 min 53 s**, aucun échec. Preuve : `evidence/regression.txt`. Ce périmètre n’est pas la suite de tout le monorepo ; backend et fonctionnalités hors de ces répertoires ne sont pas revendiqués.

Les conditions de validation finale des deux revues sont satisfaites. Aucun changement applicatif après les revues. À la fin de la validation : index Git vide et fichiers tiers préservés.
