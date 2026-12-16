# Badge MVP — tests et attentes avant correction

Flutter commun mobile/web. Références : `docs/design-system.md`, maquette V2
accueil et diagnostic du lot carte résultat (`home-result-2026-12-16/scroll-diagnostic.log`).
Périmètre : disposition du badge du mois, calculs et navigation conservés.

| ID | Scénario | Résultat attendu |
|---|---|---|
| MB01 | 320/393/1440 dp × texte 100/130/200 % × clair/sombre | Aucun overflow du badge ; texte à taille demandée, sans réduction ni ellipsis |
| MB02 | Septembre/Décembre/mai, année longue, mois absent ou invalide | Libellé actuel conservé ; mots entiers quand la largeur permet ; icône et mois restent associés |
| MB03 | Nom/surnom longs et points élevés | Données conservées et navigation atteignable après défilement ; aucune modification de calcul |
| MB04 | MVP nul, chargement, erreur | Comportement d'affichage actuel conservé ; pas de faux MVP ou de crash |
| MB05 | Tap carte renseignée et état en attente | Ouvre `/classement`, sélectionne le mode MVP, même à 320/200 |
| MB06 | Réponse tardive après changement de groupe/largeur/échelle | N'affiche pas l'ancien MVP, layout recalculé sans écriture de données |
| MB07 | Texte normal et espace suffisant | Badge reste compact, non étiré sur toute la largeur ; aucun plafonnement du texte |

Mesurer aussi les paragraphes (mots entiers et absence de FittedBox) : l'absence
d'exception seule ne suffit pas. Conserver Poppins, les couleurs sémantiques et Remix.
Régressions : accueil, carte résultat et statut ; les échecs historiques sont distingués.

MB06 remplace un scope Riverpod pour simuler un autre groupe et vérifie que la réponse tardive de l'ancien scope ne réapparaît pas. Ce test de cycle de vie UI ne prétend pas prouver à lui seul l'isolation métier d'un changement de groupe dans un scope stable ; aucun provider métier n'est modifié par ce lot.

## Intégration du commit autonome

La présentation V2 du bloc MVP est une dépendance non encore présente dans HEAD. Son intégration au commit impose d'adapter le test historique `player_of_the_month_card_test.dart` : libellé `MVP · Octobre 2026` et carte tapable, au lieu de l'ancien titre et AppCard. Conserver toutes les assertions de valeurs, icônes et état en attente ; précharger les polices comme dans les nouvelles fixtures. Vérifier les deux tests historiques et les 52 nouveaux sur HEAD + index, sans dépendre des autres lots WIP.

Validation du commit autonome : 54/54 tests MVP réussis sur une copie HEAD + index (52 nouveaux scénarios et 2 tests historiques), sans les autres lots WIP ni configuration globale de tests non indexée. Contre-revue de l’index : PASS.
