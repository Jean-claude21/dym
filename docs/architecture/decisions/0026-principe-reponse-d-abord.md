# 0026 — Principe « La réponse d'abord » et refonte des écrans

**Statut :** Acceptée · 2026-12-30 (porteur)

## Contexte

Les lots 3 à 6 de la refonte avaient surtout changé couleurs, police et titres. L'Accueil est l'écran de référence.

## Décision

Chaque écran suit `docs/design/PRINCIPES.md` : une réponse en haut, le geste à côté, une vraie image, une seule
action forte, un cadre au plus. L'agent peut restructurer, déplacer ou supprimer des éléments sans accord écran par
écran, et montre des images aux étapes clés. Un écran n'est « refait » qu'après comparaison de son image avec ces
principes.

## Conséquences

- L'app cliente d'abord, puis vendeuse, livreur et admin avec le même principe adapté à leur travail.
- Les confirmations et saisies courtes passent par des feuilles du bas (`dym_sheets.dart`), plus de fenêtres.
