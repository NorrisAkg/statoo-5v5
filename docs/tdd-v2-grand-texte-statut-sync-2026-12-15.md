# Lot V2 : grand texte et statut de synchronisation

Scénarios et résultats attendus écrits avant tout code applicatif, le 15 décembre 2026.

## Cadrage

Code Flutter partagé mobile/web uniquement. Préserver navigation, droits, journal live,
données et règles métier. Pas de podium/Bento, ni migration ou modification du protocole.
Matrice : 320/393 dp × texte 100/130/200 % × clair/sombre, et contrôle desktop 1440 dp.
Polices Poppins réelles dans les tests de géométrie. Aucun texte réduit pour tenir.

| ID | Scénario | Résultat attendu |
|---|---|---|
| GT01 | Classement : points, forme V/N/D et progression, nom/surnom longs | Aucun overflow ; pastilles intrinsèques compactes, retours naturels ; navigation conservée |
| GT02 | Historique classique/tournoi, brouillon/en cours/clôturé, amical, avertissement buts, grands scores | Date, badges, scores, effectif visibles sans débordement ; détail accessible |
| GT03 | Groupes actif/inactif, noms/localités longs, compteurs, zéro groupe, chargement/erreur | Aucun overflow ; sélection et fermeture accessibles ; aucune bascule implicite |
| GT04 | Réglages minimum joueurs et actions Changer/Nouveau | Libellés disposent de la largeur ; contrôles atteignables, limites 2/30 et lecture seule conservées |
| GT05 | Live classique/tournoi, équipes longues, zéro/plusieurs joueurs, écriture/lecture seule, journal vide/erreur | Aucun FittedBox réducteur ; commandes complètes et cibles >=48 dp ; mêmes callbacks et permissions |
| GT06 | Liste joueurs avec statistiques et nom long | Aucun overflow, données et accès fiche conservés |
| GT07 | Redimensionnement et thèmes | Même état sélectionné après changement de largeur/échelle ; contraste sémantique conservé |
| SY01 | Groupe local ou aucun groupe | « Local » ; jamais « À jour » |
| SY02 | Groupe partagé déconnecté/identité expirée | « À reconnecter » ; aucun succès déduit du cache |
| SY03 | Identité connectée, avant premier succès | « À actualiser » |
| SY04 | Synchronisation en cours puis succès complet | « Synchronisation… » puis « À jour » après import et écriture terminés |
| SY05 | Erreur transport/HTTP/import, puis reprise | « À réessayer », jamais faux succès ; prochain succès rétablit le statut |
| SY06 | Écriture locale en attente, refus/conflit | « En attente » ou « À vérifier » ; pas de succès tant que non résolu |
| SY07 | Autre groupe/autre acteur dans l'outbox | Aucun impact sur le statut du groupe courant |
| SY08 | Déconnexion/changement d'identité pendant une requête, appels concurrents | Ancienne réponse ignorée ; pas de statut d'un autre compte/groupe ; un seul cycle actif |
| SY09 | Rafraîchissement du statut seul | Mise à jour réactive de l'accueil sans invalider toutes les données à chaque étape |
| SY10 | Accueil étroit à 200 % avec tous les libellés | Aucun overflow/rognage du statut ; couleur et texte expriment l'état |

Les tests existants de transactions, droits, isolation et journal restent les régressions métier.
Les erreurs de fixture/compilation ne constituent pas une preuve RED. Toute variante découverte
en cours de travail doit recevoir son test avant la correction correspondante.

## Variantes relevées pendant la revue (tests avant correction associée)
+- GT08 : à 393/100, rang et avatar restent groupés ; pas de carte décomposée en six lignes.
+- GT09 : les blocs équipe-score sont atomiques ; le Wrap ne sépare pas une équipe de son score.
+- GT10 : les pilules du détail de séance utilisent le même cadrage que le live (classique/tournoi, lecture seule).

- SY11 : plusieurs notifications successives doivent toutes traverser Riverpod (pas de déduplication des événements null). Test provider : inconnu → synchronisation → à jour → attente sans invalidation globale.

- SY12 : un membre modifié/ajouté localement sans confirmation serveur produit « À vérifier », pas « À jour ». Comparaison du roster chargé avec le snapshot de son groupe ; aucun envoi implicite.
- SY13 : expiration lointaine (30 jours ou plus), délai de réveil borné à un jour pour éviter le dépassement setTimeout PWA ; expiration proche réévaluée.

- SY14 : enqueue bloqué par transaction puis changement de compte ; l'opération ancienne échoue explicitement sans outbox ni attente attribuée au nouveau compte.

- GT11 : l'aide du sélecteur de groupes défile avec la liste et libère la place pour atteindre tous les groupes à 320/200.
- GT12 : les initiales Poppins à 100/130/200 ne sont pas coupées ; le contenant de l'avatar et son enveloppe photo grandissent si nécessaire, sans réduire la police.

- GT13 (revue de non-régression) : les photos réelles restent 48×48 à 100/130/200 %, même si l'initiale de secours est adaptative ; chargement/erreur/source modifiée affichent la bonne initiale. L'adaptation des initiales est activée seulement sur les cartes Points/Joueurs de ce lot ; les autres usages gardent leurs dimensions. Reprendre player_photo_test.dart intégralement.
