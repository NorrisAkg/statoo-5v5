# Point financier V2 compact — TDD du 18 décembre 2026

Références : maquettes point_financier_s_ance et point_financier_clair, design-system,
modèle FinancialPoint, règles existantes de trésorerie/cotisations. Flutter partagé.

Décisions : carte compacte au chargement ; détail explicite dépliable sans perdre
les contrôleurs ; lecture seule consultable ; aucun enregistrement au toggle/détail.
Tout payé porte sur les membres affichés appartenant au groupe et présents dans le
point. Confirmation du nombre : seules les cotisations sous le tarif sont remontées
au tarif ; montants supérieurs, pénalités et membres hors recherche inchangés.
La validation finale reste nécessaire ; les corrections validées gardent leur motif.
Aucun schéma, calcul comptable ni contrat API nouveau.

| Scénario | Résultat attendu avant code |
|---|---|
| C01 compact prérempli/enregistré/partiel/tarif nul | Identité, statut, montant et accès au détail ; aucun champ monétaire initial |
| C02 détailler/replier/rechercher/changer onglet | Valeurs exactes conservées, détails locaux sans sauvegarde |
| C03 Payé/Impayé | Une action sans clavier, recalcul immédiat, pas de sauvegarde implicite |
| C04 Tout payé filtré | Nombre/périmètre annoncés, consentement, tarif minimum, aucune pénalité changée |
| C05 retour/annuler/double validation | Aucune mutation sur annulation ; une application sur double tap, route conservée |
| C06 groupe/rôle/route changés durant confirmation | Résultat périmé ignoré, pas d’écriture étrangère |
| C07 chargement/erreur/vide/recherche vide | Aucun faux zéro, ni commande collective active hors données disponibles |
| C08 tarif nul/point annulé/lecture seule/écriture lente | Pas de mutation ; détail en consultation, actions désactivées |
| C09 validation/erreur/reprise/motif/dirty/annulation séance | Pipeline existant conservé, saisies préservées, baseline correcte |
| C10 groupe étranger et filtre | Identités et mutations limitées au groupe/point source |
| C11 320/393, texte100/130/200, clair/sombre, nom/montant longs | Mots entiers, montant complet, cible48, focus/champs/actions accessibles |
| C12 persistance et hors ligne | Régressions SQLite/finance/shared existantes + widget sauvegarde via pipeline réel inchangé |

Les scénarios nouveaux et adaptations des tests historiques précèdent le code.
Les échecs de compilation/fixture ne constituent jamais le RED. Revues design
puis code distinctes, captures fictives, build Flutter Web et régressions ciblées.

## Cas découverts en revue

- Pénalité due : RED quand repliée, puis information conservée dans la carte compacte.
- Confirmations tarif/sanction/don : trois RED après retrait du droit pendant
  l’attente, puis résultat obsolète ignoré et gardes de mutation.
- Dialogue collectif : 12 configurations ajoutées à la demande de la revue design.
  Deux RED à320/200 sur le mot cotisations ; marges adaptées sans réduction du
  texte, 12/12 verts et Annuler/Appliquer atteignables. Aucun changement comptable.

- Revue code : identité de séance non ancrée lors de la réutilisation d’une page.
  Quatre RED avant correction (formulaire chargé, chargement, confirmation Tout
  payé et validation finale). Une enveloppe cléée par sessionId possède désormais
  les contrôleurs et les futures ; l’ancienne séance ne peut plus écrire dans la nouvelle.
- Revue code : sauvegarde déjà lancée lors du démontage. RED sur un cache resté
  à288 au lieu303 après succès ; variante erreur déjà correcte. Sauvegarde et
  invalidations déplacées dans FinancialPointSaver (application, provider normal
  non autoDispose). Succès tardif de A : A seul écrit, B inchangé, caches rafraîchis
  et aucun toast A sur B ; erreur : cache inchangé. Les deux cas passent.
