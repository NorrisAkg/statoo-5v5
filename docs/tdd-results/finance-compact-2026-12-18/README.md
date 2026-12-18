# Point financier V2 compact — 18 décembre 2026

Lot Flutter partagé mobile/web, validé et inclus dans le commit associé à ce rapport. Références : point_financier_s_ance
et point_financier_clair de la nouvelle maquette, design-system Poppins/Remix.
Scénarios avant code : [C01–C12](../../tdd-point-financier-compact-2026-12-18.md).

## Comportement livré

- Cartes compactes au chargement : identité, reçu/statut Payé/Partiel/Impayé,
  pénalités reçues et dues visibles. Pas de champs monétaires permanents.
- Montant libre / Retard déplie les contrôleurs existants ; replier, rechercher ou
  changer d’onglet conserve les saisies. Consultation détaillée en lecture seule.
- Tout payé sur les membres affichés appartenant au groupe et présents dans le
  point ; confirmation du nombre réellement modifié. Complète au tarif les
  cotisations inférieures, conserve les montants supérieurs et toutes pénalités.
  Tarif nul, annulation, lecture seule ou recherche vide : aucune action collective.
  Tous déjà payés : commande désactivée. Double confirmation protégée.
- Toute opération reste un brouillon jusqu’à Valider le point. Confirmation,
  motif de correction, erreurs de sauvegarde et protection des saisies conservés.
- Droits/groupe/contexte revérifiés au retour des confirmations. Mutations
  verrouillées pendant validation ; les montants ne changent pas sous le résumé.
- Aucun schéma, dépôt, calcul comptable ou contrat API modifié ; pas de dépendance
  aux WIP de DB, sauvegardes, planning ou pubspec.lock des autres chats.
- Un formulaire possède une identité de séance immuable grâce à sa clé interne.
  FinancialPointSaver dans la couche application termine les invalidations même
  après remplacement du formulaire ; aucune notification de A ne s’affiche sur B.

## TDD et validation

Premier run avant code : 4 succès / 29 échecs dans le journal brut. Preuves RED
retenues : champs encore visibles au chargement, commandes absentes et mutation
possible pendant confirmation. Les erreurs de fixture (défilement/transition) et
de compilation ne sont pas des preuves RED. RED supplémentaires avant correctifs :
pénalité due absente du compact ; trois dialogues modifiant le brouillon après
retrait des droits (tarif, sanction, don).

- Écran financier : **89 scénarios**, dont 54 nouveaux et 35 régressions.
  Les anciens tests ouvrent le détail explicitement tout en conservant les
  assertions de montants, saisies, erreurs, annulations et confirmations.
- Cadrages initiaux : **36/36 PASS**. Confirmation grand texte : **12/12 PASS**.
- Les six cas d’identité/sauvegarde tardive découverts en revue passent après RED.
- Régression complète finale sur HEAD isolé + les quatre fichiers Flutter du lot : **1 232/1 232 PASS**, dont les 89 scénarios de l’écran.
- Build Web final sans CDN après déplacement des invalidations : **PASS sur copie isolée finale** (206,1 s).
- Shell PWA : **80/80** tests, PASS ; assemblage universel final : **40 assets**, PASS.
- Analyse : aucune erreur/avertissement ; trois infos material.dart déprécié dues
  au SDK installé 3.50.1 (le dépôt annonce 3.47.5). Pas de nouvelle dépendance.
- Revue design distincte : **PASS final**, y compris les 12 confirmations à grand texte.
- Revue de code distincte : **PASS** après correction des deux bloquants
  d’identité de séance et de fraîcheur des agrégats. Régression finale validée.

## Captures et limites

[Galerie QA](index.html) : 62 captures, matrice 320/393 dp, texte100/130/200 %, clair
et sombre : 38 vues compact/détail/confirmation et 24 vues des régressions
financières adaptées. Noms et montants longs, ainsi que partiel et
confirmation collective, dont 12 vues du dialogue aux tailles de la matrice. Données fictives ; cadres défilés, champs accessibles
avec inset clavier simulé. Poppins et Remix chargés ; PrimaryButton peut montrer
Ahem en test, ce n’est pas une preuve du rendu réel de ce bouton.

Aucun appareil mobile, lecteur d’écran ni PWA installée n’a été recetté ici.
Le build et les widgets communs ne prouvent pas le clavier physique, le tactile,
l’installation ni le service worker en conditions réelles. Les interfaces
financières du groupe, le Bento d’accueil et le podium ne font pas partie du lot.

Réserve esthétique non bloquante de la revue design : à393/100 %, les cartes à
nom court restent plus hautes que la maquette (statut sous identité). Le seuil
n’a pas été abaissé globalement au détriment des longs noms et grands montants.
