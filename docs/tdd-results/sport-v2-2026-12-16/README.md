# Parcours sportif Flutter partagé — validation du 16 décembre 2026

Les corrections UI déjà validées sont commitées dans `c064b80` (376 tests sur
HEAD + index). Ce rapport concerne le lot sportif suivant, commun mobile/web, **validé et inclus dans le commit sportif associé à ce rapport**.

## Livré

- Une seule feuille Buteur → Passeur pour l’équipe, le raccourci joueur et la
  correction du journal. Édition avec buteur initial, changement possible et
  score conservé par la transaction existante. CSC / non attribué sans passeur.
- Tournoi : commandes But et Victoire explicites par équipe, total de buts,
  retrait de victoire désactivé à zéro ; buts et victoires indépendants.
- Une feuille / une validation ; annulation explicite, erreur récupérable,
  protection pendant écriture et contre les retours d’un contexte périmé.
- Après clôture persistée : séance et participants relus, résumé buts/passes,
  non attribués et MVP, partage conservé. Continuer vers le point financier
  uniquement si les droits sont confirmés, puis revérifiés avant navigation.
- Droits financiers absents, en erreur ou en chargement : Continuer reste une
  sortie sportive. Retour / barrière / partage ne déclenchent pas de finance.
- Clôture lente signalée ; autre écran / groupe / séance : aucun dialogue tardif.
- Cadrage des titres passeur/clôture et du MVP à grand texte, ainsi que du statut
  financier avec de grands montants. Aucune police réduite pour cacher un défaut.

## TDD et preuves

Scénarios écrits avant le code :
[SP01–SP19](../../tdd-parcours-sportif-v2-2026-12-16.md).

Les RED retenus sont des échecs fonctionnels : ancien dialogue au raccourci
joueur, participant d’une autre séance proposé, résumé encore DRAFT, double
validation quittant la route, mots coupés malgré absence d’overflow, résumé
incluant une autre séance et dialogue tardif après navigation. Les erreurs de
compilation/fixture rencontrées pendant la préparation ne sont pas des RED.
Le journal RED-cloture inclut le témoin SQLite et les tests d’action qui passaient.

Nouveaux tests : sport_flow_v2, sport_close_continuation, sport_persistence_e2e.
Les anciens tests des sélecteurs sont adaptés à la feuille commune tout en
conservant leurs assertions de payload, refus de droit et annulation ciblée.
SQLite réelle en mémoire : création classique/tournoi → but/passe → correction
→ carton → annulation ciblée/dernière action → clôture → point financier validé
puis relu ; session active effacée et autre groupe intact.

## Vérifications

- Régression isolée HEAD + 18 fichiers du lot : **1 178 cas validés**.
  Run élargi : 1 177 succès et un échec de fixture (le snapshot web était absent
  de la copie limitée initialement à mobile). Fixture restaurée depuis HEAD,
  puis test WEB-41 rejoué : **1/1 PASS**. Aucun correctif applicatif nécessaire.
  Après le dernier cadrage financier et la MediaQuery de célébration corrigée,
  reprise des deux fichiers sur la copie finale : **53/53 PASS**.
- Cadrages sport/célébration : 45/45 ; clôture et continuation : 14/14.
- Point financier : **35/35** tests ; dont **12/12** configurations de captures.
- Célébration finale : **18/18** tests, avec vraie taille MediaQuery 320/393 dp.
- Flutter Web release `lib/main_web.dart`, ressources CDN désactivées : **PASS sur copie isolée finale** (110,8 s).
- Shell PWA : 80/80 tests ; assemblage universel : PASS (40 assets).
- Analyse Dart : aucun diagnostic applicatif nouveau après gardes explicites.
  Huit infos de dépréciation material.dart proviennent du SDK installé 3.50.1 ; le projet
  annonce 3.47.5. Aucune migration de dépendance n’est incluse dans ce lot.
- Revue design distincte : PASS après correction des deux P1 de lisibilité.
  Revue de code distincte : **PASS final après régression**.

Commandes principales :

```sh
cd mobile
flutter test --no-pub test/features/sessions test/features/finance test/features/home test/features/shared test/accessibility/v2_large_text_test.dart
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub
cd ..
npm run build:web
node scripts/package-universal-web.mjs
```

## Rendus et limites

[Galerie des captures QA](index.html) : 320/393 dp, texte100/130/200 %, clair/sombre.
Données fictives ; widgets Flutter, Poppins et Remix chargés. Les boutons
PrimaryButton peuvent encore montrer des blocs Ahem dans le harnais ; cet
artefact ne certifie pas le rendu du produit. Certaines captures montrent une
position défilée, complétée par une vue identité/statut pour le financier.

Aucun appareil Android/iOS ni PWA installée n’a été vérifié dans ce lot.
Le build et les tests communs ne prouvent pas le focus clavier réel, le tactile,
le lecteur d’écran ou le cycle d’installation/hors ligne du navigateur.

La parité fonctionnelle du chemin traité est assurée par le Flutter commun.
La fidélité V2 reste partielle : célébration en dialogue plutôt que pleine page,
hiérarchie des compteurs tournoi et carte MVP plus verticale. Les raccourcis de
créneau, formats 4v4/6v6 et habitués des prototypes ne sont pas implémentés ici :
aucune nouvelle règle métier n’a été inventée. Les travaux DB/sauvegarde/planning
et leur pubspec.lock préexistants sont exclus du lot et de la copie isolée.
