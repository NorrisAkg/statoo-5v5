# Ajout de joueurs V2 — saisie rapide et ajout en série

## Contrat et résultats attendus AVANT code

Références : ajouter_l_effectif/code.html, capture10-formulaire-nouveau-joueur.png, formulaire voisin edit_player_bottom_sheet.dart et design-system.md. CDC6.1 : gestion/création de joueurs ; règles existantes de nom par groupe, droits et photo conservées. Le clavier dessiné dans Stitch est une illustration ; utiliser le clavier natif. Poppins/Remix et thèmes existants priment sur les fontes/icônes du HTML.

- En-tête compact photo48 dp + titre « Ajouter à l’effectif » et « Ajout rapide en série ». Avatar facultatif, sans portrait fictif ; photo modifiable et retirable. Champs à libellés permanents Nom /Surnom facultatif, autofocus nom et passage clavier vers surnom.
- Deux actions visibles : Créer et Créer et suivant, avec nom sémantique historique « Créer et ajouter un autre joueur » conservé. Création simple ferme une seule fois ; création en série reste ouverte, vide nom/surnom/photo, revient au focus nom et confirme le nombre effectivement ajouté. Masquer le clavier n’abandonne pas la saisie. Annuler ferme sans écriture.
- Nom vide/espaces => aucune soumission ; nom et surnom trimés, surnom vide=>null. Doublon dans le même groupe, y compris archivé, garde champs/photo et propose de modifier le nom ; nom identique dans un autre groupe permis via la règle du repository existant. Erreur de contrôle ou d’enregistrement récupérable, aucune fuite de détail technique.
- Double clic et touche clavier durant requête => une création. Saisie et photo figées durant création ; requête photo en cours => pas de création ni deuxième picker. Photo annulée/invalide/trop volumineuse ne perd pas la saisie ; aucun chemin local persistant, PlayerPhoto encode inchangé. Photo tardive après fermeture/contexte changé ne s’applique pas. Photo retirable sans ouvrir la galerie.
- Groupe de la feuille et identité/service/compte capturés à l’ouverture. Groupe absent, groupe/compte changé ou droit perdu avant création => aucune mutation depuis l’ancien formulaire, message explicite et saisie conservée. Revalider après contrôle du doublon. Les callbacks de fermeture sont à décision unique ; réponse tardive après fermeture ne dépile pas la route en dessous.
- Contrôleur : groupe et service capturés avant requireWrite ; revalider contexte et droit après cette attente avant createPlayer. Groupe changé pendant persistance : la création déjà engagée reste scopée au groupe d’origine, sans injection dans la liste du nouveau groupe ni faux succès UI. Disposal pendant permission => aucune écriture ; après écriture => pas de mutation Riverpod tardive. Compteurs du groupe d’origine invalidés après succès. Aucun nouveau protocole d’unicité/transaction DB inter-clients revendiqué.
- UI commune :320/393/1440 dp, texte100/130/200 %, clair/sombre, avec/sans clavier ; commandes atteignables sans réduire le texte, largeur640 sur desktop, focus et noms sémantiques stables, mots entiers et cibles48 dp. Captures QA avec vraies fontes, aucune donnée utilisateur modifiée.
- TDD : tous les tests du contrat avant code applicatif, RED fonctionnel puis implémentation minimale/régression. Revues design puis code distinctes. Aucune annotation/schema ajoutée ; DB/sauvegarde/planning/verrou de dépendances exclus et empreintes conservées. Aucun commit automatique.

Avant code : remplacement annulé/invalide/en erreur conserve le portrait existant ; absence de groupe reste bloquante après saisie non vide. Le test historique de refus tardif attend désormais le message générique, sans réponse brute du serveur.

## Compléments de revue avant correction

Design P2 : remplacer l’objectif camera_lens_line par l’icône de prise de photo camera_line plus immédiate, test d’icône avant modification. Contrôle des transitions : après fermeture de route mais avant disposal de la feuille, une réponse de doublon ne doit pas démarrer l’écriture et une photo ne doit pas modifier le portrait ; deux tests paramètrent cette fenêtre d’animation avant la correction.

Revue code avant correction : un callback Annuler capturé avant Retour/Escape ne doit pas dépiler la route parent pendant la fermeture ; test PEW23 ajouté avant garde supplémentaire de _dismiss.

## Comportement livré

- Photo facultative compacte48 dp dans l’en-tête, choix/remplacement/retrait, contrôles photo désactivés pendant chargement ou création. PlayerPhoto et ses limites portables inchangés.
- Actions Créer /Créer et suivant explicites ; libellé sémantique historique de l’ajout en série conservé. Après succès en série : nom, surnom et photo vidés, focus nom rétabli, compteur de créations réelles.
- Champs/portrait conservés après doublon ou erreur, messages sans détails techniques. Pas de saisie ni modification photo pendant création ; aucun envoi dupliqué.
- Feuille et contrôleur vérifient le contexte aux frontières asynchrones. Création déjà engagée dans A non injectée dans la liste B ; fermeture/retour ne déclenchent aucun dépilage ou mise àjour de portrait tardifs. Compteurs du groupe d’origine rafraîchis après succès.

## Traçabilité des preuves

| Preuve | Résultat observé avant modification concernée |
| --- | --- |
| red-initial.txt |19 PASS /58 FAIL,77 scénarios compilables avant code |
| red.txt |20 PASS /60 FAIL,80 scénarios après ajout de variantes de conservation photo et absence de groupe |
| review-red.txt |3 FAIL : icône caméra, création après fermeture pendant contrôle et photo pendant fermeture |
| cancel-red.txt |1 FAIL : callback Annuler après Retour avant disposal |

Les tests initiaux ont été écrits avant code applicatif. Les cas de transition découverts ensuite ont reçu leur propre test RED avant correction. L’assertion de nettoyage SemanticsHandle de PEW18 était une erreur de fixture, corrigée sans être revendiquée comme défaut applicatif. La simulation d’une modification déjà en file sans groupe est faite via le contrôleur de texte, car un champ réellement désactivé ne reçoit pas de frappe utilisateur.

`green.txt` final :108 PASS, soit83 nouveaux scénarios et25 tests historiques du formulaire/permissions. Le refus tardif historique attend maintenant le message générique plutôt qu’une réponse brute du service.

## Reproduire

Archive `git archive HEAD mobile web/tests/fixtures`, puis superposer uniquement les six chemins de owned-files.json. Réutiliser le package_config déjà résolu avec `--no-pub` ; source-manifest.json correspond exactement aux sources de régression, démarrage et build.

```sh
cd mobile
flutter test --no-pub test/features/players/player_entry_v2_provider_test.dart test/features/players/player_entry_v2_test.dart test/features/players/new_player_bottom_sheet_test.dart test/features/players/player_permissions_test.dart
flutter test --no-pub test/features test/accessibility test/core
flutter test --no-pub test/startup test/design/browser_app_frame_test.dart test/design/navigation_responsive_test.dart
flutter build web --release --target lib/main_web.dart --no-web-resources-cdn --no-pub --no-wasm-dry-run
```

Captures : ajouter `--dart-define=SPORT_CAPTURE_DIR=/chemin/absolu/captures` au lancement ciblé. Galerie index.html :76 images (72 ouverture/actions,36 configurations avec/sans inset clavier, et4 états photo/série/erreurs). Ne pas lancer plusieurs opérations Flutter concurrentes dans le même dossier.

## Isolation et limites

- Aucun changement DB/sauvegarde/planning/dépendances ; aucune annotation ajoutée. Sept empreintes préexistantes inchangées dans excluded-work-check.json. Les archives utilisent la DB et la sauvegarde de HEAD, pas les travaux en cours.
- Le repository et le protocole d’unicité/transaction inter-clients ne sont pas modifiés. La protection du formulaire ne constitue pas une nouvelle garantie DB globale d’unicité atomique.
- SDK installé Flutter3.50.1 /Dart3.14.0, pin documentaire3.47.5 /3.13.4. Cache de paquets réutilisé, aucun pub get. SQLite natif réutilisé depuis le cache local avec empreinte vérifiée (native-assets-cache.json), aucun nouveau téléchargement.
- Analyse des six fichiers : zéro erreur/avertissement, deux dépréciations Material héritées sur le SDK installé ; aucun nouveau diagnostic de style.
- Captures de fixtures Flutter QA, Poppins/Remix réellement chargés. L’inset simulé ne dessine pas le clavier natif ; photo de1pixel valide uniquement la disposition et les actions. Aucune recette sur appareil physique, galerie native, PWA installée, TalkBack/VoiceOver ou contraste instrumenté. Le build Web ne vaut pas une recette navigateur de tous ces parcours.
- Les25 échecs historiques des anciens harnais design/smoke documentés dans preparation-v2 ne sont pas réparés ni intégralement rejoués ici. Les suites réellement exécutées sont nommées ci-dessus ; la commande Flutter par défaut n’est pas revendiquée entièrement verte.
- Aucun commit, push ou déploiement automatique pour ce lot.

## Validation de livraison

- **108/108 tests ciblés PASS**, dont83 nouveaux scénarios et25 tests historiques.
- **20/20 tests de démarrage/navigation PASS**, sur copie isolée.
- **19/19 tests shell PWA PASS**, portail statique construit.
- **Build Flutter Web release PASS**, paquet universel40 ressources, version `cb52d13f01f53c24`.
- **Revues design et code PASS final**, après tests RED dédiés aux constats.
- **76 captures QA**, six fichiers de code/test identiques aux sources de build/régression ; sept fichiers de travaux exclus inchangés.

**Régression finale : 2 558/2 558 tests features/accessibility/core PASS** (evidence/full-regression-final.txt). La première exécution a été interrompue à1490 tests par disparition de l’environnement temporaire ; archive reconstruite avec HEAD et les seuls fichiers du lot, puis suite intégralement rejouée. Aucun changement de source entre les deux exécutions. Aucun commit, push ou déploiement effectué.
