# Recette finale V2 — parcours réels PWA / Flutter

État de départ : `b227be0`, branche `feat/ui-refonte-v2`. Travail réalisé sur des copies de HEAD avec surcouche explicite des fichiers du lot. Les travaux planning, DB, sauvegarde et lockfile préexistants sont exclus ; leurs sept empreintes sont contrôlées dans `excluded-work-check.json`. Aucun commit ou push automatique.

## Écarts confirmés et corrigés

| Constat réel | Correction commune ou frontière web | Preuve TDD |
|---|---|---|
| Les liens web locaux repartaient vers la landing au lieu d’ouvrir Flutter. | Suppression de la réécriture des liens ; conservation des liens `/app` et du téléchargement APK existant. | 3 scénarios navigateur initialement en échec ; entrée en ligne/hors ligne ensuite verte. |
| La PWA universelle démarrait à la racine, occupée par la landing. | `start_url: ./app`, identité d’installation conservée, manifeste source intact ; validation du manifeste avant copie. | 9 tests unitaires dont 7 échecs fonctionnels avant correction, puis 9 PASS. Installation réelle Chrome et lancement `/app` vérifiés. |
| La landing annonçait un chronomètre et un équilibrage selon le niveau absents du produit. | Textes alignés sur la saisie réelle et le tirage aléatoire avec effectifs équilibrés. | Assertion de contenu incluse dans les 9 tests. |
| Après ajout d’un joueur, le clavier web ne permettait pas de saisir directement le suivant ; doublons, erreurs et changements de contexte étaient insuffisamment protégés. | Focus après réactivation des champs, verrou de soumission, doublon explicite, erreur récupérable avec saisie conservée, vérification groupe/compte/jeton/droits/route. | 14 scénarios widget, 12 échecs fonctionnels avant correction ; 14 PASS et scénario clavier Chrome PASS. |
| Après rechargement direct du point financier, aucune sortie dans l’application. | Retour explicite : pile précédente ou historique ; confirmation des modifications et blocage pendant enregistrement conservés. Décision unique et reprise après sortie différée interrompue. | 8 scénarios initiaux ; 3 cas supplémentaires de callbacks tardifs/doubles puis 1 d’abandon différé trouvés en revue, chacun reproduit en RED. 12 scénarios finaux PASS. |
| Android réel signalait un débordement de 24 px dans la notification de bienvenue. | Texte flexible et retours à la ligne ; couleurs `onPrimary`. | 12 cas RED puis GREEN : 320/393 dp × 100/130/200 % × clair/sombre. Parcours Android final sans exception de rendu. |

Les premiers journaux marqués `compile-not-red`, `fixture-not-red` ou `fixture` ne sont pas des preuves RED. Les erreurs de sélecteur, de langue du harnais, de boutons masqués temporairement par une notification et d’éléments de liste non construits hors écran ont été corrigées dans les pilotes QA, sans être classées comme défauts produit.

## Parcours et preuves

- Navigateur : vrai build Flutter release via `lib/main_web.dart`, packaging universel, SQLite navigateur et service worker. Profils neufs et données QA ; requêtes externes bloquées.
- Classique : création du groupe, six joueurs dont un nom long, préparation, composition, tirage, démarrage, buteur/passeur, modification du but, annulation, clôture, point financier, enregistrement et rechargement. Consultation de l’historique, du classement, des statistiques, de l’effectif et de l’accueil.
- Tournoi : trois équipes, buts et victoires distincts, modification/annulation, clôture et finance ; affichage desktop sombre.
- Partage : API locale réelle en mémoire. Le nom d’hôte de production est intercepté avant réseau et redirigé vers cette API ; aucune réponse métier simulée et aucun compte de production. Connexion collective en lecture seule et reprise après rechargement vérifiées ; connexion administrateur, génération et révocation d’une invitation vérifiées. Les bascules A → B → A, le rechargement et un nouvel onglet conservent le groupe choisi sans joueur étranger.
- Fichiers : import réel d’une sauvegarde QA avec photo intégrée, lecture de l’effectif après rechargement, export réel puis contrôle du JSON et de la photo. Les services de sauvegarde exécutés sont ceux de HEAD.
- Mise à jour PWA réelle : nouveau service worker installé pendant une saisie, report « Plus tard » sans effacer le nom, puis confirmation et rechargement conservant le groupe enregistré.
- PWA : installation Chrome dans un profil temporaire, lancement de sa fenêtre sur `/app`, puis fonctionnement hors ligne. L’application QA installée est désinstallée à la fin.
- Android : véritable APK debug sur un AVD QA dédié, SQLite native et routes de production. Création → effectif → préparation → composition → but/passe → clôture → finance. Assertions finales sur les données enregistrées : 1 but, 1 passe et 600 F. Captures dans `mobile/captures/`.

Résultats finaux : **2 971/2 971 tests Flutter**, **16/16 démarrage/navigation**, **89/89 tests unitaires web**, **4/4 acceptations navigateur**. Analyse statique ciblée : aucun problème. Parcours Android, classique320/200%, tournoi desktop, partage membre/admin, fichiers, isolation/nouvel onglet, installation et mise à jour PWA : PASS. Les journaux associés figurent dans `results.json`. La galerie ne doit sélectionner que les captures finales réussies ; les captures `failure` conservées servent au diagnostic.

## SDK et environnement

Le SDK épinglé **Flutter 3.47.5 / Dart 3.13.4** a été installé séparément dans `/tmp`, sans migration du projet. Le lockfile HEAD est utilisé avec `pub get --offline --enforce-lockfile`. Le build web final et les tests d’acceptation Flutter sont exécutés avec ce SDK. Une compilation APK debug x64 supplémentaire a été tentée sans contournement AGP ; elle a été interrompue volontairement (code130) après environ628secondes de tâche Gradle en attente réseau prolongée. Aucun échec de compilation applicatif n’a été conclu. Cette production d’APK3.47 n’est donc pas certifiée.

Le parcours Android a utilisé le SDK déjà installé **Flutter 3.50.1 / Dart 3.14.0**, avec contournement QA de son contrôle de version AGP. Cela vérifie le parcours natif sur émulateur, pas la production d’une release Android avec le SDK épinglé. Aucun fichier Android ni dépendance du workspace n’a été modifié pour ce diagnostic.

L’ancien outil AVD avait généré `target=android-0` pour l’image Android 36.1, entraînant des erreurs système et un utilisateur non déverrouillé. Seul le descripteur de l’AVD QA a été corrigé. Ce problème d’outillage est documenté dans [runner-images #14484](https://github.com/actions/runner-images/issues/14484). Il n’a donné lieu à aucune correction du code Android du produit.

La vérification sur Flutter 3.47 a révélé des timers encore vivants dans quatre anciens harnais : nettoyage explicite avant les invariants Flutter pour Finance/Groupe partagé/Bento ; date QA fixe pour les scénarios écran d’historique. Les assertions métier et visuelles sont conservées. Ces échecs de harnais et le défaut de taille d’avatar uniquement observé sur SDK 3.50 sont distingués des écarts UX corrigés.

## Limites et finitions

- Aucun iPhone physique ni Safari/iOS n’a été testé ; les résultats Chrome ne constituent pas leur certification.
- Le dialogue natif de partage/restauration de fichiers Android n’a pas été recetté ; import/export vérifiés sur le web et services communs couverts par les suites Flutter de HEAD.
- Le tournoi a été recetté en navigateur ; le parcours Android réel de ce lot est le classique.
- Finitions P2 : astérisque du champ nom isolé sur une ligne à 320/200 % ; formulation financière « sur ce téléphone » encore affichée sur le web ; calcul de version SW fondé sur le manifeste source plutôt que sur sa transformation publiée. Aucun de ces points n’est présenté comme corrigé dans ce lot.

## Relectures

Les revues design et code sont distinctes. La revue code a reproduit deux cas de navigation supplémentaires, corrigés avec tests RED puis GREEN. Les derniers deltas de formulaire, de retour financier, de notification et de nettoyage des fixtures ont reçu un PASS sans bloquant ; les preuves finales de build web, de régression et de navigateur sont vertes. La limite de compilation APK épinglée reste explicite.
