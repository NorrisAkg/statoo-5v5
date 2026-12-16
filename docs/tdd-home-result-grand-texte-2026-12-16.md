# Carte résultat accueil — scénarios avant code

Périmètre : disposition Flutter commune mobile/web, sans mutation de données ni
changement de sélection de la séance, des droits ou de la navigation.
Références : design-system.md, maquettes V2 accueil, capture avant du lot du 15/12
`docs/tdd-results/v2-grand-texte/captures-home/home-320-x2.0-light.png`.

| ID | Scénario | Résultat attendu |
|---|---|---|
| HR01 | Date + statut + effectif, 320/393 dp, texte 100/130/200, clair/sombre | Date dispose d'une largeur naturelle ; aucun mot découpé par une colonne résiduelle ; badges visibles, aucune réduction de police |
| HR02 | Résultat classique, équipes longues | À largeur insuffisante, identités empilées avec largeur utile ; score intégral, pas de FittedBox réducteur ni ellipsis |
| HR03 | Score nul, absent, deux/quatre chiffres ; noms vides/défaut | Valeurs et comportements actuels conservés (absent = 0), retours naturels sans débordement |
| HR04 | Tournoi, trois équipes et victoires à trois chiffres | Identité ne concurrence pas les victoires ; équipes, gains et buteurs restent associés |
| HR05 | Buteurs longs, 0/1/2/plusieurs buts et buts non attribués | Groupes A/B/C conservés, noms lisibles en pleine largeur en mode empilé, indicateurs conservés |
| HR06 | Participants en chargement/erreur/vide ou d'une autre séance | Information d'état conservée ; aucune donnée d'autre séance affichée ; pas d'overflow |
| HR07 | Séance en cours / dernière clôturée / historique vide | Même sélection et mêmes états ; reprise/détail accessible après défilement, cible >=48 dp |
| HR08 | Redimensionnement 393→320 et texte 100→200, web1440 | Disposition recalculée sans perte de données ni opération supplémentaire ; disposition horizontale normale conservée quand la place suffit |
| HR09 | Navigation classique et tournoi | Carte ouvre exactement la séance affichée ; aucune écriture réseau/SQLite |

Tests widget de géométrie avec Poppins réelle : absence d'exception seule insuffisante.
Mesurer largeur réelle de date/noms à 200 %, absence de réduction de texte et
association des buteurs. Régression des tests accueil, du statut et des résultats.
La carte est en lecture seule : concurrence/isolation vérifiées par mise à jour
du provider et filtrage des participations ; pas de nouveau protocole ni transaction.

## Précision HR05 à la régression
+
+En disposition empilée, l'identité est reprise comme en-tête du groupe de buteurs afin de conserver l'association après défilement. Le test BUT-08b cherchait exactement une occurrence de chaque nom : adapter cette attente à deux occurrences et vérifier spécifiquement l'en-tête du bon groupe A/B. Les buteurs et leurs chiffres restent inchangés.
+HR08 vérifie aussi une réponse tardive d'une ancienne séance après changement de résultat et passage simultané 393/100 → 320/200 ; elle ne doit pas remplacer les buteurs courants.

## Intégration du commit autonome

ACC-10 conserve la vérification `Détail cup` et cible désormais la date du tournoi réellement affiché, après défilement, au lieu du libellé historique « Dernière séance » retiré de la présentation V2. Valider cette suite sur HEAD + index avec les 364 tests des corrections regroupées.
