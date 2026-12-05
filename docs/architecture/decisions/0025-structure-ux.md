# 0025 — Structure UX des apps cliente et vendeuse

**Statut :** Acceptée · 2026-12-04 · Complète 0024 (design « Raffiné »)

## Contexte

Le code de la branche `dev` (17 novembre) a été relu écran par écran, puis comparé à PARCOURS.md. La
carte complète, avec les notes avant et après, est dans [`docs/design/ux/carte-ux.html`](../../design/ux/carte-ux.html).
Le porteur a accepté les sept propositions le 2026-12-04.

## Décision

1. **Cuisine** : l'onglet est toujours visible. Il commence par « Composer » (le Copilote), puis
   montre les vidéos et les recettes. Seules les vidéos dépendent du réglage des contenus.
2. **Mes courses** : « Mes listes de courses » et « Mes paniers » ne font plus qu'un. Les favoris
   restent à part. L'Accueil montre « Racheter ».
3. **Boîte de réception** en haut de l'Accueil : messages et notifications réunis, avec une pastille.
   « Mes messages » sort de Moi.
4. **Moi** est rangé en groupes titrés : Mes courses, Argent, Ensemble, Créer, Réglages. Les achats
   groupés ne sont plus que dans Marché.
5. **Vendeuse** :
   - Argent tient sur un seul écran, avec trois onglets (caisse, ardoise, cash des livreurs).
   - La fin de marché et le marchandage passent dans Catalogue.
   - « Ouverte / Fermée » passe en haut d'Aujourd'hui.
6. **Photo exigée** pour publier un produit, avec détourage automatique. Sans photo, le produit
   reste en brouillon.
7. **Inscription de la vendeuse en trois étapes** : nom et origine, où et zones, paiement. Le reste
   se complète après.

## Conséquences

- L'Accueil s'appelle « Bonjour {prénom} » et ne montre plus les rayons (ils restent dans Marché).
- La livraison se change dans le panier, par une feuille du bas, et non plus sur un écran à part.
- PARCOURS.md sera mis à jour par la spec de refonte. Elle reprend chaque écran avec ses quatre
  états.

## Précision du 5 décembre 2026 (lot 3, Cuisine)

- L'onglet Cuisine s'affiche si le copilote **ou** les contenus sont activés pour le pays.
- « Composer » suit le flag du copilote (`intent_copilot`). « Vidéos » et « Recettes » suivent le
  réglage des contenus : les recettes gardées sont des contenus, elles en dépendent aussi.
- Sur la vidéo, pas de mini-panier (il cachait les produits de la vidéo). La pastille de l'onglet
  Panier donne le nombre d'articles, sur tous les onglets (maquettes m1 à m6).
- La barre du bas reste blanche sur la vidéo, comme la maquette m6.
