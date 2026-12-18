# Bento d’accueil réel — TDD du 18 décembre 2026

Références : accueil_five_du_mercredi (Bento2×2), point_financier_clair,
design-system Poppins/Remix, modèles joueurs/séances/FinancialReport existants.
Aucune donnée de démonstration reprise, aucun nouveau calcul comptable ni schéma.

Quatre synthèses : Effectif (actifs du groupe), Séances (clôturées, indépendamment
du filtre historique), Caisse (FinancialReport à la date du rapport, mêmes règles
que Finances), Partage (identifiant/rôle/synchronisation du groupe réellement actif).
Les dettes connues suivent amountToSettle et incluent les membres archivés connus.
Un rapport incomplet reste provisoire ; zéro connu ne devient jamais un statut
« à jour ». L’accès Stats existant est conservé hors de la grille principale.

| Cas avant code | Résultat attendu |
|---|---|
| B01 nominal réel | Quatre tuiles, effectif actif filtré teamId, séances clôturées classiques/tournois, données financières réelles |
| B02 dettes/avances/pénalités/archivés/étrangers | Même montant à régulariser que Finances, pas de compensation inventée, pas de membre d’un autre groupe |
| B03 vide/négatif/grands montants | Zéros seulement après succès, caisse négative possible et exacte, montants complets |
| B04 points manquants | Mention provisoire et nombre à compléter ; absence de promesse de relance exhaustive ou d’état à jour |
| B05 chargement/erreur/reprise | États indépendants, aucun faux zéro ni ancienne valeur ; réessayer la bonne source sans mutation métier |
| B06 changement de groupe/réponses tardives | Pas de valeur, rôle ou ID de l’ancien groupe ; résultat tardif ignoré |
| B07 local/protégé/lecture seule/rôles/expiration/autre identité | Affichage fidèle, pas d’Admin fictif ; lien de consultation distinct du droit d’écriture |
| B08 copie et navigation | ID actif uniquement, aucune écriture/rappel automatique ; destinations effectif/séances/finances/partage/Stats correctes |
| B09 fraîcheur | Actualisation après changement de données et sauvegarde financière sans remonter l’écran ; caches existants respectés |
| B10 pas de groupe | Pas de lecture hors périmètre ; synthèses en attente de sélection, commandes désactivées |
| B11 accessibilité | 320/393 et desktop1440, texte100/130/200, clair/sombre, montants et ID longs : naturel, pas de FittedBox/troncature, cibles48dp |
| B12 régression | Accueil/résultat/MVP/statut synchro/finance/shared ; build Web commun sans changement des couches de stockage |

Tests et adaptations des anciens sélecteurs avant code. RED comportemental requis,
compilation/fixtures exclues des preuves. Revues design puis code distinctes.

B08 complément avant correction : refus du presse-papiers Web/mobile → message récupérable, aucune exception non gérée, accueil conservé.

B05 complément avant correction : échec des points comptables ou des périodes manquantes du repository réel → Réessayer recharge la source défaillante, sans réutiliser son erreur en cache. Retry automatique désactivé dans le banc pour isoler la commande utilisateur.

B08 revue code, avant correction : IDs serveur déjà préfixés (#13120987) et IDs historiques (team_1600000000000) → afficher et copier exactement le même ID, sans inventer un # supplémentaire. Fixture principale désormais canonique.
