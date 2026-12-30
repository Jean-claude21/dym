# Principes UX et UI de DYM

Référence de toutes les pages des quatre apps (décision 0026). Un écran n'est « refait » que s'il
passe la grille du bas **et** que le porteur produit a vu son image. Référence visuelle : l'Accueil
de l'app cliente et les maquettes Raffiné (`apps/dym_gallery`, m1 à m6, r00, r01).

## Les principes

| # | Principe | Ce que ça veut dire |
|---|---|---|
| 1 | **La réponse d'abord** | Le premier bloc répond à la question avec laquelle la personne arrive. Aucun texte d'explication avant. |
| 2 | **Le geste à côté de la réponse** | L'action utile est dans ce bloc ou juste dessous, à portée du pouce. |
| 3 | **Une seule action forte** | Un seul bouton vert plein par écran. Les autres gestes sont des lignes, des liens ou des icônes. |
| 4 | **Une image vraie** | Un visage, une boutique ou un produit porte la page. Jamais d'image inventée ; sans photo, une initiale ou un fond doux. |
| 5 | **Le cadre se mérite** | Un cadre au plus par écran, pour l'essentiel. Le reste : du blanc et des filets. |
| 6 | **Une information, un endroit** | Pas de doublon entre pages. Une page qui ne répond à aucune question propre rejoint une autre. |
| 7 | **Dire peu, dire vrai** | Une phrase au plus par bloc, aucune promesse non garantie, aucun bouton qui ne fait rien. |
| 8 | **L'ordre de la vie** | Ce qui est en cours, puis ce qui revient souvent, puis ce qui est rare (replié ou en bas). |
| 9 | **Rien ne se perd** | Vide, chargement, erreur et hors ligne sont dessinés ; le vide propose le geste qui le remplit. |
| 10 | **Pour le terrain** | Lisible au soleil (AA), cibles de 48 dp, texte de 13 px au moins, une main, 3G. |

## Le langage visuel

- Fond blanc, texte `#2B2B2B`, un seul vert `#0E4632`. Le rouge pour l'échec, l'orangé pâle pour attirer
  une seule fois par écran.
- Manrope : titre de page 700, titre de bloc 700, texte 500. Deux tailles de titre au plus par écran.
- Coins de 6 px partout (boutons, puces, champs) ; ronds réservés aux personnes et aux boutiques.
- Marge latérale de 20 px, 32 px entre deux blocs, filet entre deux lignes.
- Une photo de produit a un seul fond doux, jamais deux cadres.
- Feuille du bas pour choisir ou confirmer ; jamais de boîte de dialogue au milieu de l'écran.
- Aucune bordure de couleur à gauche d'un bloc.

## Avant de dessiner une page

1. Qui arrive ici, d'où, et avec quelle question ?
2. Que sait déjà la base sans le montrer ?
3. Qu'est-ce qui appartient à une autre page ? On le déplace.
4. Qu'est-ce qui ne sert à personne ? On le supprime.
5. Que voit-on sans faire défiler ?

## Grille de contrôle (oui ou non)

| Critère | Principe |
|---|---|
| La question est résolue sans faire défiler | 1 |
| Un seul bouton vert plein | 3 |
| Une image vraie, ou une raison de ne pas en avoir | 4 |
| Un cadre au plus | 5 |
| Rien n'est répété depuis une autre page | 6 |
| Aucun paragraphe, aucune promesse non garantie, aucun bouton mort | 7 |
| Vide, chargement, erreur et hors ligne traités | 9 |
| Aucun texte coupé en 360 px de large et en anglais | 10 |

Exception au critère du cadre : une liste d'objets que l'on tient séparément (boutiques du panier) peut
garder un cadre par objet.
