# Revues distinctes — Changer de groupe V2

## Design-fidelity — PASS

Références : changer_de_groupe/code.html, design-system.md et SharedGroupIdentityCard. Captures nominales 393/100 sombre,1440/100 clair et actions/erreur320/200 inspectées.

- Identité active claire par teinte/bordure/badge ; fermeture explicite conservée.
- Métadonnées réelles lisibles avec Wrap ; libellés existants conservés.
- Local sur cet appareil cohérent mobile/web ; largeur640 maîtrisée sur desktop.
- Réessayer et actions lisibles à grand texte.
- Réserve P2 : cartes plus denses que Stitch avec nom complet/lieu/rôles ; aucun bloquant observé.
- Limites : en-tête parfois hors capture défilée, pas de recette appareil/PWA ni mesure instrumentée de contraste.
- Relecteur en lecture seule, aucun Flutter lancé ni fichier modifié.

## Code — FAIL initial, puis PASS final

Constat bloquant initial : une sélection directe (connexion/récupération) pendant la persistance B pouvait être écrasée par la fin de B. Six scénarios ajoutés avant correction : 5 FAIL / 1 PASS dans selection-race-red.txt. Un septième entrelacement lecture/persistance (SWP13) a ensuite reproduit le choix final B au lieu de C avant correction dans read-write-order-red.txt.

Correction : file commune dans ActiveTeamIdNotifier, réservation de l’ordre dès la demande avant lecture de validation, persistance sérialisée puis publication ; doublons ignorés dans la file, erreurs propagées sans empoisonner les suivantes, opérations encore en file abandonnées après disposal. switchTeam ne republie plus B lorsque C est devenu actif.

Contre-revue statique finale : PASS, aucun bloquant restant établi. Aucun repository, schéma DB ou protocole de sauvegarde modifié. Aucun fichier modifié ni Flutter lancé par le relecteur. Validation finale terminée :61 ciblés,2475 métier/accessibilité/core,20 démarrage/navigation et19 shell PASS ; build Web PASS et analyse sans nouveau diagnostic.

## Complément design sur ouverture — PASS

18 captures Ouverture avant tout défilement ajoutées. En-tête confirmé en clair/sombre à320/200 ; titre, compteur et fermeture lisibles sans collision. À1440/100, feuille centrée avec deux cartes et actions visibles. Limite d’observation de l’en-tête initial levée. Réserve de densité et limites appareil/PWA/contraste inchangées.
