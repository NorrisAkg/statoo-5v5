# Composition V2 — équipes, tirage et démarrage lisibles

## Contrat et résultats attendus AVANT code

Références : CDC §5/6.2 ; design-system.md ; maquettes composition_tirage_2_2 et composition_tirage_clair ; références Flutter NewSessionScreen et LiveTerrainScoreboard. Les noms aléatoires existants et couleurs sont conservés pendant un nouveau tirage. Aucun habitué, horaire ou format supplémentaire inventé.

- CO01 : composition complète classique/tournoi ; aperçu noms réels + lettres + effectifs et présents à placer, contexte de validation à proximité de l'action finale.320/393/1280 dp,100/130/200%,clair/sombre, clavier, noms longs et mots entiers. Actions >=48 dp et accessibles par défilement. Recherche et cartes d'équipes adaptatives ; personnalisation des couleurs accessible sans trois grandes cartes permanentes.
- CO02 : première répartition en un geste, aucun appel repository ; tout l'effectif sélectionné est pris en compte indépendamment de la recherche. Répartition équilibrée selon l'algorithme existant ; aucune garantie que deux tirages donnent des permutations différentes.
- CO03 : relancer un tirage ou remplacer des affectations manuelles demande confirmation. Effacer les affectations demande une confirmation distincte et garde les présents, la recherche, les noms et les couleurs. Annulation/barrière/retour ne changent rien. Première décision seule appliquée ; une seule modale ; contexte groupe/rôle/joueurs changé => pas d'application périmée.
- CO04 : validité lisible : minimum, joueurs sans équipe, équilibre (dérogation conservée), identité/couleurs invalides et joueurs devenus indisponibles. Bouton final désactivé tant que la préparation n'est pas valide ; nettoyage explicite des joueurs indisponibles sans perdre les affectations encore valides. Règles de minimum/équilibre réutilisées depuis startBlockers.
- CO05 : sans séance active connue => démarrer ; avec séance active connue => brouillon. Chargement/erreur de cette information => aucun démarrage implicite, état explicite et réessai. Si une séance devient active pendant l'attente de référence, enregistrer en brouillon ; une intention initiale de brouillon ne devient jamais automatiquement un démarrage.
- CO06 : pendant la création : un seul appel, indicateur d'attente, mutations locales/retour bloqués, payload copié. Avant l'appel après attente : groupe/rôle/effectif/validité revérifiés. Changement de groupe/page pendant écriture => aucun retour ou message tardif dans le nouveau contexte. Erreur de référence/création récupérable, aucune donnée technique exposée ; sélection conservée.
- CO07 : effectif chargement/vide/erreur/retry et recherche sans résultat ; manuel et reprise de la dernière séance conservés ; archivés/autre groupe exclus. Retour étape1 puis2 conserve saisie. Aucun changement de DB, sauvegarde, planning ou dépendances.

Tests écrits avant application : nouvelle suite CO01–CO07, helper d'actions des tests historiques, adaptations ciblées des anciens sélecteurs au nouveau contexte de confirmation/couleurs. RED fonctionnel sur écran existant, aucun échec de compilation/fixture compté comme RED.

Isolation : HEAD + owned-files uniquement, empreintes des7 fichiers préexistants exclus. Skill new-feature, revue design distincte puis code, aucun commit automatique.

## Compléments TDD découverts avant leurs corrections

- CO08 : aucune sélection n'annonce pas une composition complète ; commandes côte à côte à393/100%, cibles48 dp ; recommandation15 joueurs lisible à320/200%. RED dédiés dans edge-framing-red.txt et compact-commands-red.txt.
- CO09 (revue code) : six changements de connexion (service, identité, compte en place, token, URL, groupe distant) pendant relance, effacement, attente de référence ou écriture. Les24 scénarios attendent aucune affectation périmée, aucun nouvel appel avant création et aucune navigation tardive après écriture déjà lancée. Connexion QA fictive, aucun accès réseau/DB.
- Référence : une erreur fraîche ne réutilise pas la valeur précédente ; le réessai fonctionne sans invalidation manuelle de la fixture. RED distincts reference-refresh-red.txt et reference-retry-red.txt.

Les logs de compilation/fixtures ou passes intermédiaires restent identifiés comme tels et ne servent pas de preuve RED fonctionnelle.

## Comportement livré

- Recherche et sélection des présents avant l'aperçu ; seules les données réelles du groupe alimentent les équipes. Compteurs A/B/C, noms et couleurs cohérents avec le parcours sportif.
- Premier tirage direct ; relance et effacement avec confirmations distinctes. La recherche ne limite pas les joueurs répartis. Présents, noms et couleurs sont conservés ; personnalisation des couleurs regroupée dans une section repliable.
- État de préparation près du CTA : minimum, affectations, équilibre, joueurs indisponibles, connaissance de la séance active. Nettoyage explicite des indisponibles.
- « Débuter la séance » ou « Enregistrer en brouillon » selon le contexte réellement connu. Chargement/erreur ne sont jamais assimilés à une absence de séance.
- Attente visible, un seul appel, mutations bloquées et payload copié ; nouvelle tentative après erreur sans perdre la composition. Changement de groupe, connexion, droits ou page contrôlé autour des attentes.

## Fidélité et écarts assumés

Les maquettes HTML servent à la hiérarchie visuelle, pas à importer des données fictives ni changer les règles du CDC. Pas de nouveaux créneaux/formats/habitués. Les identités d'équipe existantes sont attribuées une fois ; une relance change les affectations, conserve les noms/couleurs. Le passage à trois équipes garde son comportement historique. À320 dp et texte200%, contenu et commandes passent dans le défilement au lieu de réduire la police. À393 dp/100%, les deux commandes du tirage restent côte à côte.

## Méthode et limites de recette

Les captures sont des rendus du code Flutter avec données QA fictives et polices embarquées réelles (Poppins, Remix, Material pour contrôles natifs). La matrice des36 compositions couvre classique/tournoi,320/393/1280 dp,100/130/200%,clair/sombre. Quatre positions sont capturées par configuration ; états actifs, brouillon, attente et erreurs complètent la galerie. La suite historique d'accessibilité couvre clavier/insets et commandes sémantiques. Un nom long est vérifié par les boîtes de rendu du mot « particulièrement », pas seulement par absence de RenderFlex.

La preuve concerne tests widget, revue de captures et compilation du point d'entrée web commun. Aucune recette manuelle sur Android/iOS physique ou PWA installée, ni certification lecteur d'écran/contrastes. Le SDK installé est Flutter 3.50.1/Dart 3.14.0 ; le dépôt épingle Flutter 3.47.5/Dart 3.13.4. Les 15 infos de dépréciation Material/Cupertino du SDK récent sont conservées pour ne pas migrer les imports du projet hors périmètre.

Les suites générales test/design, widget_test et E2 E navigateur ne sont pas présentées comme globalement vertes : le périmètre élargi vérifié est explicitement features/accessibility/core, complété par startup et les deux suites de cadre/navigation. L'ancien lot signalait des sélecteurs V1 périmés hors de ce périmètre.

Lot commité après validation explicite de l’utilisateur. Aucun push ou déploiement automatique. Les travaux préexistants de planning/DB/sauvegarde restent hors lot.

## Résultats finaux

- TDD : 99 nouveaux scénarios ; RED fonctionnels conservés, dont 24 cas de connexion ajoutés en revue.
- 214 PASS ciblés (99 nouveaux +115 historiques) ; 41 PASS pour les commandes accessibles.
- 2 824 PASS sur features/accessibility/core ; 20 PASS sur startup et cadre/navigation.
- 19 PASS pour le shell PWA ; build Flutter web release et paquet universel 40 assets validés.
- Analyse 10 fichiers : 0 erreur, 0 warning, 15 infos de dépréciation SDK uniquement.
- 207 captures QA, dont 151 Composition ; revues design et code PASS.
- Sources des quatre validations finales identiques au workspace ; 7 empreintes préexistantes inchangées.

Voir [galerie](index.html), [revues](reviews.md), [résultats structurés](results.json), [index des preuves](evidence/README.md) et [environnement](environment.json).
