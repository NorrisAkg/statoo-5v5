# Lecture des preuves

## Résultats finaux à utiliser

- green-final.txt : 214 tests ciblés (99 nouveaux +115 historiques).
- accessibility.txt : 41 tests de commandes accessibles, assertions conservées.
- full-final.txt :régression features/accessibility/core sur source finale ; consulter la ligne de fin.
- startup-final.txt :startup + browser_app_frame + navigation_responsive sur source finale.
- analyze-final.txt :analyse des10 fichiers ; 15 infos de dépréciation SDK, aucun autre diagnostic.
- build-web-final.txt :build release main_web.dart.
- shell-build.txt : 19 tests du shell et build du portail.
- package.txt :paquet universel provenant du build final.

## RED fonctionnels

- red.txt : 72 nouveaux scénarios échouent avant implémentation.
- nickname-red.txt :information sans affectation masquée par un surnom.
- edge-framing-red.txt :état zéro présent et recommandation grand texte.
- compact-commands-red.txt :commandes inutilement empilées à393/100%.
- reference-refresh-red.txt :valeur de référence périmée après erreur fraîche.
- reference-retry-red.txt :nouvel essai bloqué par le cache en erreur.
- scope-red.txt : 24 échecs fonctionnels de connexion avant correction des gardes.

## Étapes intermédiaires, non assimilées à des preuves finales

Les fichiers *compile-not-red*, intermediate.txt, green.txt, full.txt et les premières analyses restent des traces de diagnostic. full.txt a2796 PASS/4 échecs de finder lazy ; le harnais concerné est adapté et relu séparément, sans retrait d'assertions. green.txt est l'étape190 tests avant ajout CO09 et correction finale de référence.

lint-final.txt décrit une tentative trop large de dart fix abandonnée (migration d'imports SDK et transformation invalide d'unawaited). Ces modifications ont été remplacées par les sources sauvegardées puis des corrections compatibles ciblées. Aucune migration SDK/dépendances ni modification hors owned-files n'a été conservée. Les copies finales sont reconstruites depuis HEAD et les seuls10 fichiers explicitement possédés ; source-checks.json vérifie leurs empreintes.
