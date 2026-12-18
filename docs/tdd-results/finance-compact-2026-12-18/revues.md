# Revues distinctes — 18 décembre 2026

## Design-fidelity : PASS final

Cartes compactes/détaillées et actions observées à320/200 ; nom entier, montants,
statuts et pénalités lisibles. Douze cas du dialogue collectif ajoutés en revue,
deux RED à320/200 sur cotisations puis marges adaptées :12/12 PASS. Annuler et
Appliquer accessibles. Réserve P2 non bloquante : densité nominale, statut sous
identité à393/100 plutôt qu’alignement de la maquette. Ahem de PrimaryButton
exclu de la certification, appareil/PWA installée non vérifiés.

## Statoo-reviewer : PASS après corrections

Premier FAIL : état non ancré à la séance, montants de A risquant de partir dans B.
Quatre RED puis frontière de formulaire keyed par sessionId, quatre GREEN.
Second FAIL : invalidations via WidgetRef démontée après sauvegarde déjà lancée.
RED cache288 au lieu303, variante erreur correcte ; FinancialPointSaver de portée
application puis deux GREEN. Succès tardif écrit A uniquement, ne modifie pas B,
rafraîchit les agrégats et n’affiche pas de toast A sur B. Aucun autre bloquant
établi. Les reviewers n’ont modifié aucun fichier. Régression finale :1 232/1 232 PASS sur HEAD isolé avec les quatre fichiers du lot ; build Web final PASS, shell80/80 et assemblage40assets PASS.
