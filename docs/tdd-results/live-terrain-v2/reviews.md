# Revues distinctes

## Design — design-fidelity (/root/switcher_design)

PASS final. Captures écran complet avant défilement : contexte, scores dominants, commandes par équipe puis actions générales et effectif. Tournoi desktop comparable sur trois colonnes ;320/200% empilé. Réserves corrigées après tests : libellé But compact et contextualisé, signe+ unique pour Victoire ; sélecteurs lisibles. Pas de pied fixe envahissant. Limites : captures QA, sans appareil/PWA installée ni contraste instrumenté.

## Code — statoo-reviewer (/root/switcher_code)

Première revue FAIL : annulation ciblée du SnackBar hors verrou, callbacks de clôture/suppression non protégés à l'entrée. Scénarios LT13–18 ajoutés avant correction, RED fonctionnels conservés. Annulation sous verrou partagé, réessai conservant la cible, groupe capturé contrôlé ; comportement après sortie de route dans le même groupe conservé. Clôture garde busy/savingClose ; suppression garde entrée puis groupe/séance/droits/route après confirmation.

Contre-revue PASS, aucun nouveau bloquant. Lecture seule, sans Flutter ni modification par les reviewers. Test de transition SnackBar ensuite ajusté par attentes bornées, sans nouvelle modification applicative. Résultats finaux dans README/evidence.

Dernière contre-revue : PASS design maintenu après LT20 (unité singulière, emplacement identique). PASS code final sur helper et cinq fichiers de tests adaptés ; 151 tests PASS vérifiés, aucun contrôle métier, permission ou accessibilité retiré.
