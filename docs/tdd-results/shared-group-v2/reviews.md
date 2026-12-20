# Revues distinctes — Groupe partagé V2

## Design-fidelity — PASS final

Références : maquettes V2 Groupe partagé & Rôles et Changer de groupe, design system Statoo.

Identité, compte, rôles et synchronisation séparés et lisibles. Invitation explicitement en lecture seule. Cartes et sélecteur lisibles à grand texte.

Une première preuve de dialogue capturait uniquement l'écran dessous : le cadre de capture a été déplacé au-dessus du Navigator et les images régénérées. Revue réelle des dialogues à 393/100 %, 320/200 % dans les deux thèmes et 1440/200 % : titre, explication, état Désactivé, Activer et Fermer lisibles, aucun bloquant de cadrage.

Le contrôle de police du bouton principal a échoué en RED, puis passé après héritage du style Poppins du thème. Le reviewer confirme la police dans les captures corrigées.

Réserves P2 : identité haute à 200 %, rôles peu différenciés visuellement et composition moins compacte que la maquette. Aucun appareil physique ou PWA installée validé ici.

## Statoo-reviewer — FAIL initial, puis PASS après correction TDD

Bloquant : le nouveau parcours Rejoindre depuis une connexion existante exposait une mutation prématurée du serveur et du jeton par `_authenticateWith`. Un refus pouvait laisser l'identité A avec un jeton absent ou l'URL B.

Avant correction : 18 échecs fonctionnels sur 19 scénarios supplémentaires (`evidence/auth-preservation-red.txt`).

Correction : transport d'authentification explicite sans bearer de A ; aucune mutation de la connexion existante avant acceptation ; validation du jeton et du groupe ; publication cohérente identité/URL/jeton ; effacement du snapshot de A à la bascule ; garde de génération conservée.

Contre-revue : **PASS**, aucun autre bloquant établi. Les scénarios couvrent refus, panne réseau, réponse invalide, gestionnaire/lecture seule, même/autre serveur, utilisation de A pendant l'attente et réponses concurrentes B/C.

Les deux revues ont été effectuées par des agents distincts de l'implémentation, en lecture seule. Aucun commit demandé pour ce lot.
