# Attribution V2 — buteur, passeur et correction lisibles

## Contrat écrit avant application

Références : CDC §6.2 et intégrité des participations ; design-system.md ; maquettes attribution_du_but et attribution_du_passeur_2_2 ; LiveTerrainScoreboard et SessionCelebration. Mobile et web partagent la feuille et les transitions existantes. Aucun stockage, règle de score, victoire ou sauvegarde modifiés.

- AT01 : les deux étapes en classique/tournoi, 320/393/1280 dp × 100/130/200 % × clair/sombre. Équipe et score actuel contextualisés sans annoncer un score projeté ou une réussite avant écriture. Victoires de tournoi explicitement distinctes des buts. Valeurs absentes = — ; correction annonce score inchangé. Étape sélectionnée, noms et commandes lisibles, mots complets sans réduction de police. Feuille bornée sur desktop ; SafeArea/clavier ; cibles >=48 dp, tous contrôles atteignables par défilement. Captures avec polices Poppins/Remix/Material réelles.
- AT02 : grille régulière de deux colonnes à393/100% et desktop ; une colonne sur petit écran/grand texte ; dernière tuile impaire sur toute la largeur. Identité complète et statistiques réelles ; aucune troncature ni portrait inventé. Choisir le buteur ne valide pas le but. Le passeur exclut le buteur ; choix d'un passeur ou sans passeur finalise une fois.
- AT03 : retour explicite « Changer de buteur » conserve le contexte et ne produit aucune écriture ; annulation à chaque étape, retour système et barrière ne valident rien. Callbacks capturés/doubles clics ne doivent ni valider deux fois ni fermer la route parent. Contrôles joueurs activables au clavier et sémantiques contextuelles explicites.
- AT04 : CSC/non attribué sautent la seconde étape ; payloads existants conservés pour A/B/C, sans passeur ni joueur attribué. Correction utilise l'équipe et l'entrée de journal d'origine, score inchangé. Valeur initiale invalide : retour au choix et message explicite. Aucun présent => état vide explicite, actions non attribuées et annulation conservées ; un joueur => état sans coéquipier et action solo. Joueurs des autres équipes/séances exclus.
- AT05 : saisie depuis commandes équipe, joueur, correction et tournoi transmet le vrai contexte. Chargement/erreur de droits et lecture seule ne permettent pas de mutation. Une feuille/une écriture ; indicateur d'attente, erreur récupérable sans détails techniques. Écriture contrôlée par les couches existantes, régressions de persistance maintenues.
- AT06 : après attente de feuille : groupe, séance, droits, route, service, identité, compte, token et URL stables ; buteur/passeur encore présents dans la bonne équipe/séance. Un changement de contexte ou d'effectif ne doit pas écrire. Après écriture déjà lancée, aucun message/navigation tardif dans un autre contexte. Isolation multi-groupe et requêtes étrangères vérifiées sans accès aux données réelles.

Les tests et adaptations des sélecteurs historiques précèdent le code applicatif. RED fonctionnel requis ; compilation/fixture ne comptent pas. Copies isolées HEAD + owned-files uniquement ; empreintes des sept fichiers préexistants exclues. Revues design puis code distinctes. Aucun commit automatique.

Écarts intentionnels : score actuel, aucune projection inventée ; noms et couleurs réels ; pas d'animations imposées, de troncature HTML ou de changement de comptabilisation des buts/victoires. Deux maquettes traitées dans un même lot.

## Compléments TDD issus de la revue

AT07 : l’indicateur d’étape terminée doit utiliser une icône Remix embarquée, pas une coche Unicode absente de Poppins. Après fermeture effective de la feuille, la commande en attente doit afficher « Enregistrement en cours… » et une progression visibles sur le parent. Deux échecs fonctionnels dédiés observés avant correction (review-red.txt). Le nombre de nouveaux scénarios passe de 108 à 109 ; la passe ciblée finale est green-final.txt (200 PASS), et non green.txt (199 PASS avant ces retouches).

## Implémentation

Les deux vues partagent une feuille bornée à 640 dp, défilante et tenant compte de SafeArea/clavier. Contexte réel transmis par les points d’entrée existants : score actuel classique ou victoires actuelles du tournoi ; valeur absente —, aucun but ni victoire projeté. Indicateurs d’étape et titre visibles, noms complets et statistiques existantes ; grille régulière de deux colonnes à taille normale, dernière case impaire pleine largeur, une colonne sur petit écran/grand texte. Initiales et repères visuels existants conservés.

Une action sur un joueur ouvre l’étape passeur, sans enregistrer. Passeur/solo finalisent le payload existant ; CSC/non attribué ignorent la seconde étape. Correction conserve l’identifiant de journal et annonce score inchangé. Retour, annulation, premier choix et callbacks périmés sont contrôlés. Effectif vide/seul, contexte absent et buteur initial indisponible expliqués.

La connexion, le groupe, la route, les droits, la séance et les joueurs sont revérifiés après le retour de la feuille. Une écriture à la fois, retour d’attente proche des commandes, erreurs génériques récupérables et aucun retour tardif dans un nouveau contexte. Les transactions, calculs et invalidations métier existants restent dans leurs couches.

## Recette et limites

La matrice nouvelle comprend 36 configurations : classique/tournoi × 320/393/1280 dp × texte 100/130/200 % × clair/sombre. Six positions sont capturées par configuration (contexte, choix et actions aux deux étapes), avec noms longs et mesure des boîtes de rendu du mot « particulièrement ». Cas complémentaires : vide, seul, initial invalide, correction, contexte absent, attente, erreur et statistiques longues. Les commandes natives sont exercées par sémantique/clavier et les actions de sortie restent atteignables avec insets.

Références HTML reprises pour la hiérarchie, pas pour leurs noms/chiffres fictifs ni leur troncature. Le score est volontairement actuel ; aucune promesse de but déjà enregistré. Les valeurs du tournoi sont les victoires, indépendantes des buts. Les portraits inventés, animations imposées et règles de comptabilisation nouvelles restent absents.

Recette automatisée de widgets QA avec Poppins, Remix et Material réels ; aucune base utilisateur ou requête distante. Le build web valide main_web.dart, partagé avec mobile. Aucune recette manuelle sur appareil Android/iOS ou PWA installée, ni certification lecteur d’écran/contrastes. SDK installé Flutter 3.50.1/Dart 3.14.0, distinct du pin 3.47.5/3.13.4 ; huit infos de dépréciation Material du SDK récent conservées, sans migration d’imports ou de dépendances.

Les résultats élargis concernent features/accessibility/core, complétés par startup et les deux suites de cadre/navigation. Ils ne déclarent pas toutes les anciennes suites test/design, widget_test ou tous les E2E navigateur verts.

Lot commité après validation explicite de l’utilisateur. Aucun push ou déploiement automatique. Les travaux préexistants planning/DB/sauvegarde et leur lockfile sont exclus.

## Résultats finaux

- 109 nouveaux scénarios TDD ; preuves RED avant application, puis deux RED complémentaires de revue.
- 200 PASS ciblés : 109 nouveaux et 91 historiques.
- 2 933 PASS sur features/accessibility/core ; 20 PASS sur startup et cadre/navigation.
- 19 PASS shell PWA ; build Flutter web release et paquet universel de 40 assets validés.
- Analyse des huit fichiers : zéro erreur/warning, huit infos de dépréciation SDK uniquement.
- 261 captures QA, dont 225 Attribution ; 36 configurations des deux étapes.
- Revues design et code PASS ; sources finales identiques au workspace et sept empreintes préexistantes inchangées.

Voir [galerie](index.html), [revues](reviews.md), [résultats structurés](results.json), [preuves](evidence/README.md) et [environnement](environment.json).
