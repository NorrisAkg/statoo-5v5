# Finances du groupe V2 — lecture des soldes et filtres

Flutter commun mobile/Web, après le commit Classement V2 `a5a1f8a`.
Références : finances_du_groupe, point_financier_clair et design-system.

## Livré

- Caisse réelle et date conservées, indépendamment de la recherche et du filtre.
- Filtres Tous / À régulariser / À jour / En avance, compteurs calculés sur le
  groupe entier. Recherche nom/surnom sans accents ni casse intersectée au filtre.
- Membres connus du groupe seulement, archivés inclus ; tri nom/id conservé.
  Vide explicite et réinitialisation ; sélection accessible et navigation clavier.
- Cartes lisibles avec noms/surnoms complets, Payé/Attendu/Écart, dettes et
  avances distinctes. Les valeurs ne sont plus compactées en k, et les groupes
  de chiffres peuvent revenir à la ligne. Détail conservé et actualisé depuis
  les sources courantes, reports initiaux inclus ; crédit de pénalités nommé.
- Erreurs récupérables sans détails techniques bruts ; une erreur connue reste
  actionnable même si une autre source charge encore. Reprise des points,
  bilan et échéances, y compris erreur persistante dans une dépendance en cache.
- État de recherche/filtre propre au groupe ; anciennes réponses ignorées.
  Détails et échéances ouverts ne mélangent jamais deux groupes. Une sauvegarde
  de point financier existante actualise caisse et compteurs sans remonter l’écran.
- Droits finance courants dans la feuille d’échéances, expiration réactive,
  ancien callback de création bloqué avant ouverture du sélecteur de date.
  La validation métier existante du repository est conservée.

## Classification explicite

Les montants viennent toujours de FinancialReport / MemberFinancialPosition,
sans modification de leur calcul ni de stockage.

| Vue | Critère |
|---|---|
| À régulariser | amountToSettle > 0 |
| En avance | advance > 0 : avance de cotisation |
| À jour | rapport complet, aucune somme à régulariser et aucune avance de cotisation |

Une avance et une dette peuvent coexister : les filtres ne s’additionnent pas.
Un crédit de pénalités ne devient pas une avance de cotisation et ne règle pas
une cotisation due. S’il n’existe ni dette ni avance de cotisation, le statut
À jour conserve le sens de l’ancienne vue, y compris un crédit de pénalités.
Les zéros et crédits ne deviennent jamais une compensation entre comptes.
Un bilan incomplet n’annonce aucun À jour ; les cartes et bilan sont provisoires.

## TDD et validation

[Scénarios et attentes avant code](../../tdd-finances-groupe-v2.md).

- RED UI initial : 42 échecs fonctionnels / 8 succès, sans erreur de compilation.
- Contrat de filtres compilable minimal : 22 échecs de comportement, puis prédicats.
- Titre à320/200% : RED de troncature avant calcul de hauteur et texte complet.
- Auto-relecture : trois RED d’erreur masquée par un autre chargement ; deux RED
  de callback périmé (groupe/droit) ; un RED d’erreur d’échéances masquée par le
  chargement du bilan. Corrections seulement après ces tests.
- **82/82 cas dédiés PASS** : 22 contrats purs et60cas widgets, dont18configurations
  de cadrage. Première régression financière192/192 avant les derniers compléments.
- **Revue design PASS** sur captures nominales et grand texte ; **revue code
  distincte PASS**, aucun bloquant établi. Aucune écriture par les reviewers.
- **Régression étendue isolée : 1 571/1 571 PASS**, dont les82cas dédiés,
  les tests financiers existants, accueil/Bento, classement, statistiques,
  sessions, partage, matrice accessibilité et photos.
- **Build Web JavaScript release commun PASS (87,5s)**, CDN désactivé et
  sans dry-run Wasm ; **package universel PWA PASS,40assets**.
- **Shell PWA : 19 modules PASS**, portail assemblé.
- Base isolée `a5a1f8a` + sept fichiers du lot. Les quatre sources applicatives
  et trois fichiers de tests sont identiques entre copie testée/compilée et
  checkout ; [empreintes source](source-manifest.json).
- Analyse : aucune erreur/avertissement ; seules dépréciations SDK material.dart
  et hasFlag dans les tests. Pas de nouveau diagnostic de style évitable.

## Preuves et limites

[Galerie de56captures](index.html) : filtres, carte et détail à320/393/1440dp,
texte100/130/200%, clair/sombre, montants/noms longs, avances et dettes simultanées,
bilan incomplet. Deux vues nominales complètent les54vues de matrice.

Poppins et Remix embarquées, données QA synthétiques. Les tests vérifient aussi
les mots lorsqu’ils peuvent tenir en largeur, pas seulement l’absence d’overflow.
Réserves design P2 : cartes plus hautes que la maquette, filtres empilés volumineux
à grand texte, unitéF parfois isolée et couleurs dette/avance différentes de la
référence, avec libellés explicites. Aucun blocage de lecture/action observé.

Pas de graphique de flux, de gouvernance d’ouverture inventée ou de nouveau
barème. La création d’échéance garde son parcours antérieur, renforcé au départ
contre les callbacks périmés. Aucun changement de schéma, API ou dépendance.

Aucun appareil, lecteur d’écran ou PWA installée recetté. Les tests de widgets,
clavier simulé et compilation ne certifient pas l’interaction physique ni le
service worker réel. SDK installé Flutter3.50.1 / Dart3.14.0, alors que le dépôt
annonce Flutter3.47.5 / Dart3.13.4 ; aucune mise à jour de SDK livrée.
Travaux DB/settings/schedule/pubspec préexistants exclus du lot isolé.
Aucun commit demandé pour ce lot.

[RED UI](evidence/red-ui.txt), [contrat](evidence/red-filter-contract.txt),
[titre](evidence/red-title.txt), [erreurs concurrentes](evidence/red-concurrent-errors.txt),
[callbacks](evidence/red-stale-create.txt), [échéances](evidence/red-period-error.txt),
[GREEN82](evidence/green-82-captures.txt), [analyse](evidence/analysis.txt).


[Régression1571](evidence/regression-1571.txt), [build](evidence/build-web.txt),
[assemblage PWA](evidence/package-pwa.txt), [analyse finale](evidence/analysis-complete.txt).
Les cinq informations de dépréciation SDK ne sont pas présentées comme une
analyse sans diagnostics. Aucun changement applicatif après les revues, hors
une paire d’accolades de style, incluse dans la copie isolée finale.
