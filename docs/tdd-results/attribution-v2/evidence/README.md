# Index des preuves — Attribution V2

## Résultats finaux

- green-final.txt : 200 tests ciblés, dont 109 nouveaux et 91 historiques.
- full.txt : régression finale features/accessibility/core ; consulter sa ligne de fin.
- startup.txt : startup et cadre/navigation.
- analyze-final.txt : huit fichiers, huit dépréciations Material SDK uniquement.
- build-web.txt : release Flutter main_web.dart, CDN désactivé.
- shell-build.txt : 19 tests shell et portail.
- package.txt : assemblage universel issu du build final.

## TDD

red.txt : 108 scénarios avant code applicatif, 31 PASS et 77 échecs fonctionnels. Contexte de score manquant, transition/états/layout V2 et contexte périmé testés. review-red.txt : deux échecs avant remplacement de la coche et visibilité de l’attente ; AT07 est le 109e scénario, le pending existant a été renforcé.

red-initial-fixture.txt et red-before-final-fixtures.txt contiennent les premières passes de harnais, avec sélecteurs de tournoi/lecture seule et portée de bouton corrigés avant la preuve finale. Ils ne servent pas à compter le RED final.

green-intermediate.txt conserve la première passe après application (sélecteurs de nom confondus avec l’écran derrière la feuille, titre grand texte trop grand, repères historiques à conserver). green.txt est la passe 199 PASS précédant AT07. review-compile-not-red.txt et build-compile-not-red.txt conservent une déclaration Semantics non const corrigée : compilation non comptée comme RED.

Les expirations ponctuelles de la revue automatique d’autorisation ont été réessayées ; aucun changement ni test fonctionnel n’est déduit d’une erreur d’outillage. Formatage/analyse peuvent être exécutés directement avec le Dart embarqué et --suppress-analytics, sans écriture de télémétrie hors workspace.
