# Revues distinctes — Réglages V2

## Design-fidelity — FAIL initial, puis PASS final

Constats réels à 320 dp / texte 200 % : les interrupteurs comprimaient les mots « classements », « Animations » et « célébration » ; le bouton d’export et le titre de restauration coupaient « sauvegarde ». La première palette ChoiceChip héritait également d’un orange SDK.

Tests écrits avant correction : palette et hiérarchie, puis boîtes de sélection RenderParagraph par mot dans les deux thèmes. RED conservés dans `evidence/palette-red.txt` et `evidence/words-red.txt`.

Corrections : commandes des préférences empilées sous les textes quand la largeur et le facteur de texte l’exigent ; export sans icône comprimant son texte ; en-tête de restauration empilé ; palette sémantique explicite et titres 18 dp. Les captures Terrain/Caisse/Sauvegarde ont été recadrées sur les sections annoncées.

Contre-revue réelle : **PASS final** sur Confort 320/200 % clair/sombre, export, restauration, Terrain 320/200 %, Caisse desktop et préférences 393/100 %. Aucun nouveau bloquant observé.

Réserves : cartes hautes et explications longues à grand texte. Pas de recette sur appareil physique ou PWA installée, ni certification lecteur d’écran.

## Statoo-reviewer — PASS

Aucun bloquant concret établi dans le périmètre relu :

- écritures des préférences sérialisées, erreurs explicites, choix du thème protégé contre une ancienne lecture ;
- effet réel sur la prochaine clôture, avec priorité à la réduction des animations du système ;
- exclusivité export/restauration, sans fausse confirmation de conservation du fichier ;
- confirmation destructive conservée ; route d’attente protégée et retirée précisément ;
- distinction entre erreur de mutation et actualisation échouée après restauration ;
- aucun changement du moteur de sauvegarde, du schéma ni des calculs.

Revues effectuées en lecture seule par des agents distincts de l’implémentation. Après ces revues : seulement nettoyage mécanique de deux arguments de padding redondants et du style de fixtures, sans changement de logique ni de rendu ; tests ciblés et build final repris sur les sources nettoyées.
