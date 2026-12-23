# Revues distinctes

## Design — PASS final

Revue dédiée en lecture seule, sans exécution Flutter ni modification. Références : design system, maquettes/captures existantes et captures de la release finale.

Constats finaux : notification complète à320/200% sombre et393/130% clair ; doublon entièrement lisible après défilement ; flèche et titre financiers distincts à320/200% ; aucune collision nouvelle établie. Le second onglet financier appartient à une barre défilante, donc une image seule ne prouve pas son activation par balayage/clavier. Les tests widget de tabulation/changement d’onglet complètent ces captures.

## Code — PASS final

Revue dédiée en lecture seule, sans exécution Flutter ni modification. Contrôle du diff, des règles métier, des droits, du contexte groupe/identité, des erreurs, des retours différés, des tests et des exclusions.

Deux blocages successifs trouvés dans le retour financier ont chacun reçu un test RED avant correction : double callback/callback tardif (3cas), puis abandon différé interrompu par une route recouvrante (1cas). Les flags sont décidés une seule fois puis réinitialisés si cette sortie est interrompue.

Les deltas finaux de notification et de fixtures ont été relus : texte flexible et couleurs sémantiques ; nettoyage après assertions en `finally` pour Bento, nettoyage explicite Finance/Partage, date fixe de scénario pour Historique. Aucune assertion supprimée, aucun changement de provider de production pour rendre les tests verts. La revue a confirmé le rapport ciblé134/134PASS sous SDK épinglé.

P2 documenté : version SW basée sur le manifeste source plutôt que sur sa transformation publiée. Pas de panne actuelle de mise à jour reproduite ; le scénario réel de mise à jour avec saisie différée passe.

La validation des revues reste distincte des résultats de compilation et de régression, consignés dans `results.json`.
