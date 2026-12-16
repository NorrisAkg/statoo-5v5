# Parcours sportif V2 — TDD avant code

## Périmètre et décisions

Flutter partagé mobile/web : création/composition existantes → séance active →
buts/cartons/victoires/journal → clôture → point financier selon droits.
Références : CDC, `docs/design-system.md`, maquettes V2 séance en cours,
tournoi, attribution but/passeur, coup de sifflet final ; audit sport du 15/12.
Aucune règle d'effectif, de comptabilité ou de synchronisation n'est remplacée.

Une seule feuille Buteur → Passeur pour ajouter, ajouter depuis un joueur ou
modifier une action. Les accès par équipe sont les commandes principales ; les
raccourcis joueur ouvrent ce même flux. Tournoi : chaque équipe dispose de ses
actions But et Victoire regroupées, sans commande générique du tournoi. Le
raccourci historique classique de l’onglet reste secondaire et ouvre la même feuille.
Édition : conserver le score global, corriger l'attribution atomiquement et
permettre de changer le buteur ; aucune écriture avant validation explicite.
CSC/non attribué : aucun passeur, compteur non attribué de l'équipe bénéficiaire.

Après clôture réellement réussie : résumé final relu à la source, buteurs/MVP,
partage existant et Continuer. Le CTA vers le point financier n'est proposé que
si la permission financière de la séance est confirmée. Sinon, continuer garde
une sortie de consultation. Annulation/retour ne déclenchent pas de navigation
financière ni d'écriture. Une erreur de résumé n'annule pas la clôture persistée.

## Scénarios et résultats attendus

| ID | Scénario | Résultat attendu |
|---|---|---|
| SP01 | Création classique/tournoi, sélection, tirage, démarrage | Même minimum/équilibre et équipe active unique ; séance et participations persistées, route détail correcte |
| SP02 | But par équipe A/B/C | Bonne équipe sans dépendre de l'onglet sélectionné, buteur puis passeur, mutation unique |
| SP03 | Raccourci joueur, correction depuis journal | Même feuille ; joueur initial reconnu, possibilité Changer, score inchangé en édition, attribution/passe remplacées atomiquement |
| SP04 | But solo, CSC, non attribué, aucune sélection/annuler/retour | Payload exact, pas d'auto-passe ni de passeur sur CSC/non attribué ; annulation sans mutation |
| SP05 | Joueurs étrangers (équipe/séance), joueur initial absent/retiré | Choix exclus ou retour sûr au choix du buteur, aucune mutation hors groupe/séance |
| SP06 | Double tap, modal ouvert, sauvegarde lente, erreur dépôt | Une seule feuille et une seule écriture ; commandes protégées, erreur explicite, reprise possible |
| SP07 | Permission retirée, séance/groupe changé pendant la feuille | Résultat périmé ignoré ; aucun but enregistré pour le nouveau contexte |
| SP08 | Tournoi, +Victoire / retrait / +But pour A/B/C | Victoires indépendantes des buts, retrait à zéro désactivé, journal et annulation cohérents |
| SP09 | Cartons +/− et annulation ciblée | Discipline et dernières actions conservées ; pas d'annulation d'une action étrangère |
| SP10 | Clôture valide classique/tournoi | Transactions existantes, statut CLOSED et session active effacée, résultat/égalité corrects, résumé final exact |
| SP11 | Score absent, effectif insuffisant/déséquilibré, doublon, but/score incohérent | Clôture refusée, aucun résumé de succès ni route finance ; possibilité de corriger |
| SP12 | Échec de clôture, annulation de confirmation, double confirmation | Aucun faux succès ; pas de double transaction/route, écran récupérable |
| SP13 | Continuer avec permission finance confirmée | Route du point de la séance clôturée, mêmes données et groupe ; lecture/validation standard du point |
| SP14 | Lecture seule, permission refusée/en erreur/chargement, propriétaire différent | Pas de commande de mutation ni accès financier forcé ; droits revérifiés avant la transition |
| SP15 | Partager le résumé, retour/barrière/sortie pendant célébration | Partage existant correct ; pas de navigation financière déclenchée implicitement |
| SP16 | Données modifiées avant fermeture, lecture finale en erreur, changement de groupe | Résumé utilise données clôturées fraîches ; erreur explicite sinon, pas de fuite entre groupes ni navigation périmée |
| SP17 | 320/393 dp, texte100/130/200, clair/sombre, noms longs, vide/erreur | Libellés complets, pas de réduction du texte ni d'overflow ; cibles≥48dp ; accès par défilement et focus conservés |
| SP18 | Parcours intégral SQLite réelle en mémoire, classique et tournoi | Création → live → ajout/correction/annulation/carton/victoire → clôture → point financier ; statistiques/finance relues et cohérentes |
| SP19 | Déconnexion réseau avec données locales, refus de droit et conflit concurrent | Logique offline/outbox existante conservée ; refus sans écritures partielles, données de l'autre groupe intactes |

Tous les tests correspondant aux corrections prévues précèdent le code applicatif.
Les suites existantes de démarrage, journal, clôture, droits et isolation complètent
les nouveaux tests UI/E2E ; les anciens sélecteurs de dialogue sont adaptés au
flux unique en conservant leurs assertions métier, pas supprimés.
Les erreurs de compilation ou de fixture ne prouvent pas le RED.

## Revue et corrections complémentaires

- Revue design distincte : deux P1 détectés sur les captures alors que les tests
  d’overflow passaient. Tests de mots entiers ajoutés avant correction : Alice
  dans l’étape Passeur ; Association / particulièrement dans la clôture et le MVP.
- À grand texte : Changer passe sous le titre ; la célébration a un titre court,
  des marges réduites et conserve l’identité complète dans le contenu défilant.
- Double validation du passeur : RED prouvant la fermeture indue de la route,
  puis verrou de complétion de la feuille ; une seule écriture.
- Clôture lente : RED avant feedback de sauvegarde et garde de route ; quitter
  l’écran ne fait pas apparaître la célébration au-dessus du nouvel écran.
- Grand montant financier : régression PF03/04 existante (8 débordements), puis
  assertions ajoutées sur l’identité, le statut et la cible de 48 dp avant code.
  Identité et statut s’empilent, montant flexible sans réduction de police.
- Filtre défensif du résumé et du MVP par session.id ajouté après RED dédié.

Résultats, commandes et limites :
[rapport de validation](tdd-results/sport-v2-2026-12-16/README.md).
