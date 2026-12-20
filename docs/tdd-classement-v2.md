# Classement V2 — podium et lecture des performances

Périmètre Flutter commun mobile/Web : onglet Points du Championnat. Références :
CDC §6.3, maquettes classement_podium et classement_podium_clair, design-system,
classement existant et ses providers/repositories. Les autres onglets et le MVP
conservent leurs règles, filtres, barèmes et parcours. Aucune migration.

La projection conserve le rang calculé par SQL (points, victoires, matchs,
nom), y compris les archivés déjà classés. Aucun nouveau calcul de rang ou
règle d’éligibilité. Le podium représente les rangs 1/2/3 disponibles, sans
place fictive. Présentation 2/1/3 si lisible ; sinon ordre numérique empilé.
La suite contient les autres rangs sans doublon. Toutes les performances
existantes et les accès aux fiches restent consultables. Photos réelles via
le composant partagé, avec initiales en repli. Pas d’animation obligatoire.
La forme reste celle des cinq derniers matchs classés du groupe, selon la
source existante, et non une nouvelle statistique calculée depuis la maquette.

| Scénario avant code | Résultat attendu |
|---|---|
| R01 0/1/2/3/5 joueurs | Vide sans médaille ; seulement les places réellement présentes ; 2/1/3 à largeur suffisante, suite sans doublon |
| R02 ordre/rangs/égalités/archivés | Rangs canoniques conservés même si points égaux, ordre d’entrée différent ou rang manquant ; aucun filtrage d’archivé ajouté |
| R03 performances | Points, matchs, V/N/D, buts/passes, noms/surnoms complets, forme et mouvement réels conservés ; zéro et grands nombres exacts |
| R04 navigation/clavier | Chaque podium et ligne ouvre la bonne fiche, focus/Entrée et cibles48dp ; consultation sans écriture |
| R05 chargement/erreur/retry/refresh | Pas d’ancien podium pendant reload, message générique récupérable sans erreur SQLite brute ; rafraîchissement relit le classement |
| R06 forme partielle/absente/loading/erreur | Classement reste lisible ; pas de forme ni de progression inventée ; source forme seule relancée au retry |
| R07 groupes/mois/réponses tardives | Providers existants scoped teamId/mois ; ancienne réponse et ancienne forme masquées, aucune donnée étrangère visible |
| R08 photos | Sources réelles transmises au composant partagé ; photo absente/erronée reste un repli d’initiales, sans bloquer le profil |
| R09 responsive | 320/393/1440 dp ×100/130/200% ×clair/sombre, noms courts/longs, grands nombres ; pas de FittedBox, troncature ni mots cassés s’ils tiennent en largeur |
| R10 régression | Autres onglets/règles/forme/archives/isolation et accueil inchangés ; test SQLite existants, build Web, revues design puis code distinctes |

Tests avant code, RED comportemental exigé. Les erreurs de fixture ou compilation
ne valent pas RED. Chaque cas découvert en revue précède son correctif.

R09 revue design : à320dp/200%, le total999999999 se coupe entre chiffres. Test des boîtes de sélection du nombre avant correction, police conservée.

R10 adaptation du banc GT08 : la médaille de liste horizontale est remplacée par le podium ; vérifier avatar/nom/rang de chacun dans la même colonne, centrés et sans recouvrement, au lieu d’une distance verticale <25dp devenue inappropriée. Les deux NoElement ne sont pas des RED produit.
