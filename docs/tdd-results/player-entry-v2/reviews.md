# Revues distinctes — Ajout de joueurs V2

## Design — PASS final

Références : ajouter_l_effectif/code.html,10-formulaire-nouveau-joueur.png et design-system.md. Captures ouverture393/100 sombre, ouverture320/200 sombre/clavier, actions320/200 clair/clavier et1440/100 clair inspectées ; états photo, série et erreurs inspectés en complément.

En-tête/photo48, libellés permanents, deux actions explicites, empilement àgrand texte et largeur640 conformes. Réserve P2 caméra levée : camera_line remplace camera_lens_line après test RED. Compteur d’ajout, formulaire vidé, retrait photo et erreurs conservant la saisie lisibles. Aucun nouveau bloquant.

La zone vide avec clavier correspond àun inset simulé, pas au clavier natif. Photo QA1pixel presque unie : seule la disposition est vérifiée, pas la qualité d’un portrait réel. Aucune recette physique/PWA, lecteur d’écran ou contraste instrumenté.

## Code — FAIL initial, puis PASS final

Constat : callback Annuler encore invocable après fermeture externe et avant disposal, pouvant dépiler le parent. Test PEW23 écrit avant correctif : cancel-red.txt FAIL. Garde route courante ajoutée avant Navigator.pop.

Autres cas de transition ajoutés avant correction : contrôle de doublon fermé avant écriture et photo reçue pendant fermeture, plus icône caméra (review-red.txt3FAIL). _usable inclut désormais la route courante ; contexte métier séparé pour ne pas afficher une fausse perte de droits pendant fermeture.

Contre-revue : PASS, aucun bloquant restant établi. Contexte et autorisation revalidés après requireWrite ; création A jamais injectée dans liste B ; compteurs A invalidés. Pas de nouveau protocole d’unicité atomique inter-clients ou de schéma DB.

Les deux relecteurs ont travaillé en lecture seule, sans Flutter ni modification. Rapport ciblé final consulté :108PASS ; régression générale achevée :2558PASS, démarrage/navigation20PASS, shell19PASS et buildWebPASS.
