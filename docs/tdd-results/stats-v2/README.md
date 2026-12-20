# Statistiques du groupe V2 — scénarios et résultats attendus avant code

Références : CDC §6.3 et §7 ; `statistiques_du_groupe/code.html`, `accueil_five_du_mercredi/code.html`, `statoo-captures/06-stats.jpg`, `docs/design-system.md`. Flutter commun mobile et main_web.dart, sans migration ni modification des autres travaux locaux.

## Règles de la projection

- Périmètre : séances clôturées du groupe, classées et amicales ; participations de joueurs de ce groupe, archivés inclus. Tournois distingués des matchs classiques, même si des scores classiques résiduels existent.
- Bento : séances (classées/amicales), buts et moyenne, passes décisives et rapport passes/buts enregistré, joueurs uniques mobilisés et moyenne de participations par séance clôturée. Joueurs actifs ≠ mobilisés ; effectif actif/inscrit conservé en complément. Zéro but ou donnée incomplète : ratio/moyenne non définis affichés « — », aucune division par zéro ni faux pourcentage.
- Totaux classiques : scores A+B ; tournois : buts individuels + buts sans attribution A/B/C. Score classique absent : total de buts/moyenne/ratio non certifiables, pas de zéro fictif. Pas de sparklines inventées.
- Intégrité par séance ET par équipe : comparer score et buts attribués + explicitement non attribués. Un écart positif et négatif ne se compensent pas. Buts sans buteur signalés même si comptabilité équilibrée. Participations étrangères/orphelines ou négatives : ne jamais afficher un succès. Pas de « 100 % » si aucune séance classique vérifiable ; buts de tournoi déclarés sans prétendre les comparer à un score indépendant.
- Records : conserver les quatre catégories existantes, ajouter Muraille et Suspense total. Muraille = série ACTUELLE de participations classées consécutives sans défaite, victoire/nul, absences ignorées, amicales exclues, résultat inconnu interrompt, défaites de troisième équipe sur égalité partielle incluses. Minimum 2 pour une série ; aucun nom de démonstration.
- Homonymes séparés par player_id ; égalités annoncées, ordre déterministe (date puis id), une participation par joueur/séance. Suspense = nombre de classiques à un but d’écart. Records de scores : classiques avec scores connus seulement. Records avec date réelle et accès à la séance s’il y a une référence unique ; consultation accessible en lecture seule.
- États : chargement ≠ vide, vide global explicite, erreur récupérable sans détails techniques, succès ; sans groupe aucune lecture ; groupe changé aucune donnée précédente, callback ancien inopérant ; actualiser attend la fin du rechargement, erreurs récupérables. Sauvegarde/clôture/synchro/archivage réutilisent les invalidations existantes de groupTotalsProvider.
- Data : snapshot cohérent en transaction, requêtes groupées et filtrées team_id ; aucun calcul stocké, aucune écriture, 500 séances. Échec SQL propagé sans faux zéro.
- UI : Bento 2×2 à largeur normale, empilé si texte/espace requis ; records en cartes éditoriales, discipline/intégrité regroupées ; toutes informations existantes utiles conservées. 320/393/1440 ×100/130/200 % ×clair/sombre ; noms longs, nombres longs, glyphes et mots non rognés, accès clavier, cibles ≥48.

Les nouveaux calculs sont une projection de lecture. Les vues SQL historiques et leurs consommateurs hors écran Stats ne sont pas réécrits dans ce lot. Les contrats compilables vides ne constituent pas une preuve RED ; seules les assertions comportementales échouées après compilation sont retenues.

## Implémentation

`GroupStats` est une projection pure de lecture, non persistée. `GroupStatsRepository` prend un snapshot SQLite cohérent en transaction avec trois requêtes groupées : effectif, séances clôturées, participations. Aucun compteur stocké ni migration. Les membres archivés sont inclus ; les liens étrangers/orphelins ne révèlent aucune identité et empêchent un faux succès.

Le provider attend `groupTotalsProvider.future` comme signal des invalidations existantes (clôture, sauvegarde, modifications de joueurs, synchro/import), puis recalcule depuis les faits frais ; il n’utilise pas les totaux historiques dont les écarts sont plafonnés. L’API historique de records délègue au même snapshot.

Les moyennes et ratios indéfinis affichent « — ». Les passes impossibles sont détectées avec les mêmes bornes que la clôture : somme des passes <= buts attribués de l’équipe et, par joueur, buts + passes <= buts attribués de son équipe. Les valeurs enregistrées restent visibles, l’intégrité avertit et aucun record de passes invalide n’est publié.

L’écran commun utilise AppCard, ResponsiveGrid, Poppins, Remix et les couleurs du thème : Bento 2×2 à 393 dp/100 %, empilé lorsque nécessaire, records éditoriaux avec dates réelles et navigation de consultation, discipline/intégrité regroupées, largeur desktop de 1040 dp. La commande Actualiser est accessible au clavier et le geste attend le rechargement. Pas de bouton de partage ou de courbe sans parcours/données implémentés.

## Cycle TDD et preuves

- Scénarios et tests avant les changements applicatifs. Contrats compilables initialement vides ; seuls les échecs d’assertion après compilation sont retenus comme RED.
- `evidence/red.txt` : premier périmètre, 7 PASS / 62 FAIL (69 nouveaux tests initiaux).
- `evidence/glyph-red.txt` : hauteur de glyphes Poppins dépassant la ligne des KPI ; correction locale de hauteur de ligne, sans réduction du texte. Ce passage contient aussi un ajustement de finder de fixture, qui n’est pas présenté comme un défaut produit.
- `evidence/integrity-red.txt` : passes qui se compensent entre équipes et avertissement trompeur « 0 séance » en cas de participation invalide seule.
- `evidence/records-red.txt` : résultat contradictoire créant une fausse série et record de passes impossible.
- `evidence/review-red.txt`, `legacy-red.txt` : cas remontés en revue et ancien chemin de lecture, avant correctif.
- `evidence/green.txt` : **89 PASS** : 80 nouveaux tests (domaine, snapshot, interface), 7 tests Stats existants et 2 tests de régression classement/Stats. Nominaux, variantes classiques/tournois/amicales/archivés, limites, erreurs, identité/groupe, lectures concurrentes, 500 séances, reprise, clavier, callbacks tardifs et matrice responsive.

[Galerie des 56 captures QA](index.html) : 18 configurations (320/393/1440 ×100/130/200 % ×clair/sombre), chacune avec vue initiale, records défilés et intégrité défilée ; deux vues supplémentaires avertissement/vérifié. Textes testés par paragraphes, boîtes de glyphes et mots qui tiennent dans la largeur, en plus des exceptions de layout. Les données à 200 % incluent de grands nombres et un nom long.

[Revues design et code : PASS après correction](reviews.md). Les cartes restent plus hautes que la maquette et les hauteurs du Bento sont naturelles ; ces réserves sont non bloquantes.

## Validation isolée et limites

Archive de HEAD `1e897f8` enrichie des 12 fichiers listés dans `source-manifest.json`. Les autres WIP (base de données, sauvegarde, calendrier, pubspec.lock, audits) sont exclus. Cache de paquets réutilisé sans pub get ni réseau : les versions résolues sont celles de l’environnement. Flutter 3.50.1 / Dart 3.14.0 installés, projet prescrit 3.47.5 / 3.13.4.

Analyse ciblée : zéro erreur, zéro avertissement ; quatre infos préexistantes de dépréciation de Material par le SDK installé, sur les deux écrans et deux anciens harnais. L’import du nouveau harnais est annoté pour conserver la compatibilité avec le SDK prescrit. Les valeurs explicites des cas limites dans le nouveau test de domaine sont documentées.

Deux adaptations d’anciens harnais : nouveau provider pour l’écran Stats et cible de description du nouveau Bento. L’ancien essai étendu antérieur au correctif de revue a échoué sur le libellé supprimé « Score global des séances » ; ces échecs ne sont pas revendiqués comme défauts produit. L’essai parallèle partageant le dossier build a été rejeté après collision de shaders ; tests et build sont finalement lancés dans des arbres distincts, sans changement applicatif destiné à contourner le harnais.

Pas de recette Android/iOS physique, navigateur réel, PWA installée, lecture d’écran ni export/partage dans ce lot. Les routes des nouveaux tests widget utilisent des destinations QA ; cela ne remplace pas une recette manuelle du détail de séance. Validation effectuée avant commit ; aucun push ni déploiement demandé.


## Contrôles finaux déjà terminés

- `npm run build:web` : **19/19 modules Web**, tests et paquet du portail statique validés.
- Build JavaScript release `lib/main_web.dart` : **PASS en 127,9 s**, sans CDN et sans dry-run WebAssembly (aucun build Wasm revendiqué).
- Assemblage PWA depuis le build isolé : **40 ressources**, version `ffac6c1648b44122`, sortie locale ignorée `web/universal-dist`. Aucune publication.
- `flutter test --no-pub test/design/small_screen_responsive_test.dart --plain-name 'RSP stats'` : **24/24 PASS**, sur copie dédiée avec les mêmes sources ; viewport 320×568 et 393×852, texte 100/130/200 %, clair/sombre, états vide et riche.
- Manifeste SHA-256 : les **12 fichiers** du workspace et des copies de régression, build et petits écrans sont identiques.


## Régression finale — PASS

`flutter test --no-pub test/features/finance test/features/home test/features/ranking test/features/stats test/features/sessions test/features/shared test/accessibility/v2_large_text_test.dart test/accessibility/v2_home_sync_test.dart test/accessibility/v2_avatar_test.dart test/accessibility/commands_test.dart test/core/media/player_photo_test.dart --reporter expanded`

**1 757 / 1 757 tests verts en 5 min 43 s**, aucun échec ni test ignoré dans cette exécution. Preuve : `evidence/regression.txt`. Les 24 scénarios petits écrans sont une exécution séparée, sans recouvrement avec ce périmètre. Les 89 tests ciblés sont inclus dans la régression, pas ajoutés à son total.

Le périmètre ne représente pas tous les tests du monorepo ; backend, paramètres et autres fonctionnalités hors des chemins ci-dessus ne sont pas revendiqués. Les dossiers build de régression, de Web et de petits écrans sont indépendants ; leurs sources correspondent au même manifeste.

Revues design et code PASS, aucun changement applicatif après leur contre-vérification. Source, trois copies et manifeste vérifiés identiques (12/12). À la fin de la validation : index Git vide ; aucun push ni déploiement. Les autres travaux locaux sont préservés.
