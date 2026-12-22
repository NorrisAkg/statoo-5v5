# Revues distinctes — Composition V2

## Design — design-fidelity — PASS final

Revue en lecture seule après les190 tests ciblés. Commandes côte à côte à393/100%, empilées à grand texte ; glyphes natifs chargés dans le harnais. Noms et effectifs lisibles ; trois colonnes en tournoi desktop ; adaptation320/200% sans réduction du texte. Démarrage/brouillon distingués par message et CTA ; chargement/erreur/réessai/enregistrement explicites.

Observé : sept captures complémentaires active-loading/error, draft-true/false, saving, error-reference/store ; classique393/100 clair ; tournoi320/200 sombre et1280/100 clair. Cartes parfois partiellement hors viewport à une position de défilement, sans troncature permanente observée.

Limites : captures Flutter QA ; aucune recette appareil/PWA installée, lecteur d'écran ou mesure instrumentée des contrastes.

## Code — statoo-reviewer — FAIL initial puis PASS

Blocage initial : groupe et droits inchangés ne suffisent pas si le compte change au sein du même groupe pendant une attente.

24 tests CO09 écrits puis24 échecs fonctionnels observés. Correctif minimal : _confirmCompositionChange et _startSession réutilisent _preparationScope (service, identité, URL, groupe distant, compte, token, groupe actif). Scope vérifié après confirmation/référence et après écriture avant navigation/message. Aucun nouvel appel ne part avec un contexte périmé ; une écriture déjà lancée n'est pas présentée dans un nouveau contexte.

Contre-revue PASS : garde corrigée, couverture des six changements aux quatre étapes sensibles ; pas d'autre bloquant établi. Payload copié ; minimum/équilibre/effectif et statut actif revalidés ; brouillon conservé. CompositionOverview purement présentatif. Recommandation existante de passage à trois équipes conserve son comportement historique. Diff propre. Attente de la fin de la régression avant clôture.

Aucun fichier modifié ni commande Flutter exécutée par les deux agents de revue. Les modifications de lint ultérieures sont limitées aux imports/cascades/commentaire de tests.

## Complément de revue code — PASS

Après la régression élargie, revue additionnelle du dixième fichier test/accessibility/commands_test.dart. Extraction de reveal depuis visibleTap et révélation du nom avant ensureVisible : aucune assertion retirée et aucun changement applicatif. Suite complète de commandes accessibles : 41 PASS.
