# Revues distinctes — Historique des séances V2

## Design-fidelity — PASS

Revue distincte réalisée après les tests et les 54 captures Poppins QA. Références : historique V2, accueil V2, capture historique 03, design system. Aucun fichier modifié par le relecteur.

- 393/100 : séance active identifiable et épinglée, cartes classique/tournoi lisibles, suivi financier distinct du statut sportif.
- 320/200 : dates, scores, équipes et actions reviennent à la ligne sans réduction du texte ni mots cassés dans les vues inspectées.
- 1440/200 : largeur de lecture maîtrisée, filtres et cartes structurés.
- « Point financier à faire/renseigné » ne signifie pas cotisations réglées.

Réserves P2 non bloquantes : cartes plus hautes que la maquette ; filtres supplémentaires accessibles par défilement horizontal, peu évident au premier regard ; bouton flottant proche de l’action financière pendant certains défilements. Le contenu défile avec une marge inférieure de 96 dp pour accéder aux dernières commandes.

## Statoo-reviewer — PASS

Revue du diff, des règles métier, des erreurs, du scoping et des tests, après le PASS design. Aucun fichier modifié ni Flutter relancé par le relecteur.

- Lecture financière batch filtrée par groupe, résolution des alias canoniques, sans écriture.
- Statuts cohérents avec les dates et la reprise comptable ; renseigné ≠ payé.
- Filtres réinitialisés au changement de groupe ; anciennes valeurs masquées pendant les chargements.
- Erreurs financières indépendantes des filtres sportifs, avec réessai des sources concernées.
- Consultation conservée ; mutations soumises aux contrôles existants.

Aucun bloquant concret établi. `git diff --check` propre. Les revues étaient conditionnées au résultat de la régression isolée, consigné dans README.md.

## Limites et écarts assumés

Rendus de widgets et code commun Flutter examinés ; aucune validation sur téléphone, PWA installée, navigateur réel ou lecteur d’écran. La police est Poppins embarquée, les icônes Remix et les couleurs proviennent du thème du projet. Pas de MVP fictif, de faux compteur ni d’état « cotisations réglées » déduit de l’existence d’un point financier.

Le filtre financier compte les séances à renseigner, pas les occurrences comptables distinctes ; deux séances explicitement liées à un même point peuvent apparaître toutes deux. La finance n’est pas conditionnée à la clôture sportive : la projection conserve les règles existantes des périodes manquantes.
