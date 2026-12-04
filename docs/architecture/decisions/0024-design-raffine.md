# 0024 — Design « Raffiné »

**Statut :** Proposée · 2026-12-04 · Remplacera 0016 une fois validée par le porteur et sur le terrain

## Contexte

« Épuré » (0016) a rendu les apps propres, mais pas reconnaissables. Le 2026-12-04, le porteur a
comparé les interfaces de DYM, Cresco et Alimo. Il a retenu une direction issue d'Alimo, la mieux
notée, affinée sur le modèle d'une app de courses de référence : beaucoup de vide, une couleur rare,
un personnage de marque, de vraies vendeuses. Les maquettes générées sont dans
[`docs/design/maquettes-raffinees/`](../../design/maquettes-raffinees/). Les écrans
reconstruits en Flutter sont dans la galerie (`apps/dym_gallery`, section « Direction raffinée »).

## Décision

- **Couleur** : un seul vert, `#0E4632`, rare : action principale, onglet actif, liens. Fond blanc
  `#FFFFFF`. Texte `#2B2B2B` et secondaire `#6B6F6C`. Filets `#ECEDEA`. Un seul aplat d'attention,
  pêche `#FFF1E6` (texte `#674832`).
- **Exceptions de sens** : rouge pour les erreurs et les ruptures, jaune soleil pour l'argent à
  encaisser dans l'app vendeuse. Jamais pour décorer.
- **Typographie** : Manrope (variable, OFL), embarquée dans `dym_ui`. Titres 700, jamais 800. Texte
  courant 500 en 15 px. 13 px minimum.
- **Boutons** : rectangles de 48, coins de 6, aucune ombre. Principal plein vert ; secondaire blanc à
  contour vert de 1,5 px. Deux boutons côte à côte seulement si les deux choix se valent.
- **« + » d'ajout** : carré de 36, coins de 6, contour vert, à droite et aligné sur le prix ; plein
  vert avec la quantité une fois ajouté (`DymAddButton`).
- **Formes** : 6 px pour les contrôles, 8 px pour les cartes et les images. Ronds seulement pour les
  portraits et les stories (`DymStoryAvatar`).
- **Images** : deux familles qui ne se mélangent jamais. L'illustration plate de la marque (splash,
  bienvenue, commande en cours, états vides) ; les photos réelles des vendeuses, des boutiques et
  des produits détourés.
- **Logo** : le sac au trait sans les feuilles, suivi du mot « DYM » (`DymLogo`).
- **Navigation cliente** : Accueil, Marché, Cuisine, Panier (pastille), Moi. Onglet actif en vert,
  sans trait ni pastille de fond.

## Conséquences

- Les tokens gardent leurs noms par rôle : les apps héritent des couleurs, de la police et des
  formes en régénérant le thème. `accent.indigo` prend la valeur du vert (liens en vert) ;
  `origin.boutique-*` devient neutre. Nouveau token : `size.border-control` (1,5 px).
- Contrastes : blanc sur vert 10,6:1 ; texte sur blanc 14,4:1 ; secondaire sur blanc 5,1:1.
- Inter est retirée du dépôt.
- Les captures golden des apps sont à refaire. Les écrans qui codent des valeurs en dur sont repris
  dans la spec de refonte, écran par écran.
- **À faire avant d'accepter** : logo vectoriel et série d'illustrations définitifs ; écrans de
  l'app vendeuse et des états (vide, chargement, erreur, hors ligne) ; détourage des photos envoyées
  par les vendeuses ; essai sur un Android d'entrée de gamme en plein soleil.
