# Finances du groupe V2 — lecture des soldes et filtres

Références : maquettes finances_du_groupe et point_financier_clair, design-system,
FinancialReport / MemberFinancialPosition et parcours financier existants. Le CDC
initial ne définit pas les extensions comptables actuelles : leurs règles déjà
implémentées restent la source, sans nouveau calcul de caisse ni mutation.

Périmètre commun Flutter mobile/Web : lecture, filtres et cartes de membres.
Pas de graphique de flux, de gouvernance inventée, de nouveau schéma ou barème.

Filtres à écrire/tester avant le code :
- Tous : membres connus du groupe, actifs ou archivés.
- À régulariser : amountToSettle > 0 (cotisations + pénalités dues, sans compensation).
- En avance : advance > 0, donc avance de cotisation. Une dette peut coexister.
- À jour : rapport complet, aucune somme à régulariser et aucune avance de cotisation.
  Un crédit de pénalités sans dette conserve le statut actuel À jour, sans devenir
  une avance de cotisation. Un rapport incomplet n’affiche aucun À jour.

Les compteurs concernent le groupe entier, indépendamment de la recherche. Les
filtres ne sont pas une partition : un membre mixte peut figurer dans deux vues.
La recherche nom/surnom, sans accents et casse, s’intersecte avec le filtre.
La caisse et sa date ne changent pas quand on filtre. Chaque montant reste exact,
non compacté, en F. Les cartes et détails distinguent les deux comptes.

| Cas avant code | Résultat attendu |
|---|---|
| FG01 prédicats purs | Tous, à régler, avance, à jour ; complet/incomplet ; zéro, dette, avances, crédits, reports initiaux et cas mixtes conformes aux getters existants |
| FG02 groupe réel et compteurs | Actifs/archivés inclus, étrangers exclus, tri nom/id conservé ; compteurs exacts, dette + avance visibles ensemble |
| FG03 filtres/recherche | Intersection nom/surnom/accent/casse, compteurs stables, état sélectionné accessible, vide explicite et réinitialisation ; caisse/date inchangées |
| FG04 cartes/détails | Noms, surnoms, montants complets, Payé/Attendu/Écart conservés ; dettes/avances non compensées ; rapports initiaux et crédits de pénalités explicites |
| FG05 incomplet | Bilan et cartes provisoires, À jour=0, soldes connus consultables, échéances accessibles sans affirmer une régularité absente |
| FG06 loading/erreur/reprise | Pas de faux zéro, de valeur ancienne ou d’erreur brute ; retry à la bonne source, y compris erreur cachée dans financialPointsProvider |
| FG07 groupes/réponses tardives | Ancien report/roster ignorés, filtre et recherche réinitialisés ; détail et échéances ouverts ne mélangent pas deux groupes ; sans groupe aucune lecture financière |
| FG08 fraîcheur/concurrence | Sauvegarde existante actualise caisse/compteurs ; refresh tardif d’un ancien groupe sans notification/invalidation du nouveau ; échecs récupérables |
| FG09 droits/navigation | Lecture partagée tous rôles, création d’échéance seulement si droit finance courant ; expiration/révocation prises en compte dans la feuille ; parcours existants conservés |
| FG10 accessibilité | Clavier, cibles48dp ; 320/393/1440dp ×100/130/200% ×clair/sombre ; valeurs longues, cartes mixtes, recherche et détails atteignables, pas de FittedBox/troncature ni mots cassés s’ils tiennent |
| FG11 régression | Domain/report, compact financier, Bento, session et partage inchangés ; SQLite existant, Web release et revues design puis code distinctes |

Les erreurs de compilation ou de fixture ne constituent pas un RED. Les nouveaux
cas découverts en revue précèdent leurs corrections. Tests et attentes écrits avant
les changements applicatifs ; livraison non commitée tant que non demandée.

FG06 auto-relecture : si une source échoue et que l’autre charge encore, l’erreur connue doit proposer Réessayer immédiatement, y compris dans le détail. Tests ajoutés avant correction de la priorité des états.

FG09 auto-relecture : callback de création capturé sous droit valide, puis groupe modifié ou droit expiré avant le prochain frame → aucun sélecteur de date ni mutation du nouveau contexte. Tests avant garde de démarrage.

FG06 extension avant correction : feuille des échéances en erreur pendant le chargement du bilan → erreur immédiatement récupérable, puis liste relue sans message technique brut.
