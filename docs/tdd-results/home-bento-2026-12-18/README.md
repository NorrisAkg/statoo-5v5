# Bento d’accueil réel — 18 décembre 2026

Le Flutter commun mobile/Web présente quatre synthèses : actifs du groupe,
séances clôturées (hors filtre historique), caisse et membres connus à
régulariser selon FinancialReport, puis rôle et synchronisation du groupe actif.
L’accès Stats reste disponible hors Bento. Aucune nouvelle table ni formule comptable.

## TDD

Scénarios écrits avant code : [plan](../../tdd-home-bento-2026-12-18.md).
Premier RED comportemental : 47 échecs, 2 succès, sans erreur de compilation ;
absence des synthèses attendues et de caisse réelle. Les échecs de fixture
antérieurs ne sont pas retenus comme RED.

**56/56 tests ciblés finaux PASS**. Compléments RED → GREEN : refus du
presse-papiers (PlatformException → message récupérable), puis reprise de la
source financière en échec (rapport seul réutilisait l’erreur des points en
cache → invalidation des points puis du rapport). Le scénario d’échec des
périodes manquantes confirme aussi la reprise. Retry automatique désactivé dans
le banc pour isoler la commande utilisateur. La revue code a ajouté deux RED
sur l’affichage des IDs serveur déjà préfixés et des IDs historiques ; l’ID est
maintenant affiché exactement comme il est copié, sans préfixe inventé. La
fixture principale utilise désormais les IDs serveur canoniques.

Régression isolée initiale : **1 303/1 303 PASS** (avant ces deux dernières
gestions d’erreur et de la correction d’ID). Revalidation accueil/accessibilité
sur l’état métier final : **377/377 PASS**. Nettoyage final de style revalidé : **56/56 PASS**
sur la copie isolée finale. Build Web de production final : **PASS (105,2 s)** ;
assemblage universel PWA : **PASS, 40 assets**. Shell PWA : **19 modules PASS**, build du portail PASS.

Revue design distincte : **PASS**, sans bloquant. Réserves P2 conservées : titres
sous les icônes (grille moins compacte), hauteurs naturelles différentes,
montants extrêmes sur plusieurs lignes avec unité parfois isolée, icônes moins
différenciées et absence des badges décoratifs de la maquette. Ces différences
ne masquent ni donnée ni action. **Revue code PASS final**, après correction de
l’ID canonique ; aucun autre bloquant. Revue design PASS reconfirmée sur les
captures finales.

Le rapport financier incomplet est explicitement provisoire. Les dettes
incluent les membres archivés connus et excluent les joueurs étrangers au groupe.
Les états de chargement/erreur ne deviennent jamais zéro ; les anciennes valeurs
ne sont pas affichées pendant un rechargement. Les réponses tardives de l’ancien
groupe restent ignorées. Les rôles réels et leur expiration commandent l’affichage.

## Preuves visuelles et limites

[Galerie](index.html) : 73 captures QA (dont une vue nominale), largeurs 320/393/1440 dp, texte
100/130/200 %, clair/sombre, y compris grands montants, rapport provisoire et
plusieurs rôles. Vérification des mots non cassés et absence de troncature.
Données synthétiques ; polices Poppins et Remix embarquées chargées.

Les tuiles se réorganisent en colonne lorsque le texte exige plus de largeur.
Pas de sparkline fictive ni d’Admin fictif. Les libellés « à régulariser »
remplacent « à relancer » : aucune relance n’est envoyée et le décompte repose
sur les positions comptables connues. Le statut de synchronisation n’est pas
un statut de régularité comptable.

Aucun appareil physique, lecteur d’écran, navigateur installé ou PWA installée
recetté ici. Le build Web et les tests des widgets communs ne certifient pas
le service worker, le tactile ou le presse-papiers réel d’un navigateur.
Les autres changements présents dans le checkout sont exclus du lot isolé.
Aucun commit demandé pour ce lot.

## Reproduction et isolation

Base de la copie isolée : `ffde31b`. Fichiers du lot identifiés dans
`source-manifest.json` (SHA-256), recopiés sur cette base sans les travaux
concurrents de stockage/settings/schedule. Aucun changement de dépendance.
SDK installé : Flutter 3.50.1 / Dart 3.14 ; le dépôt annonce 3.47.5 / 3.13.4.
Analyse : aucune erreur ni avertissement. Restent les infos de dépréciation
material.dart du SDK installé ; les deux infos de boucle sans accolades des
anciens bancs accessibilité préexistaient au lot. Aucun nouveau diagnostic de
style évitable dans le nouveau Bento et ses tests.

Commandes depuis mobile de la copie isolée :

```sh
flutter test --no-pub test/features/finance test/features/sessions test/features/shared test/features/home test/accessibility/v2_large_text_test.dart test/accessibility/v2_home_sync_test.dart --reporter expanded
flutter test --no-pub test/features/home test/accessibility/v2_home_sync_test.dart test/accessibility/v2_large_text_test.dart --reporter expanded
flutter test --no-pub test/features/home/home_bento_data_test.dart --reporter expanded
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub
```

Les deux premières commandes correspondent à la régression étendue initiale
puis à la revalidation du périmètre affecté après corrections. Les cas de refus
de copie, de cache en erreur et d’ID ont chacun été ajoutés avant leur correctif.
[Revues](reviews.md), [RED initial](logs/red-initial.log),
[RED ID](logs/red-canonical-identifiers.log),
[RED reprise](logs/red-finance-retry.log),
[RED copie](logs/red-clipboard.log),
[régression initiale](logs/regression-1303.log),
[revalidation finale](logs/regression-final-377.log).


Le manifeste des neuf fichiers est identique entre le checkout et la copie
isolée testée/compilée. [Build final](logs/web-build-final.log),
[tests ciblés finaux isolés](logs/green-final-isolated-56.log),
[assemblage PWA](logs/pwa-package-final.log).
