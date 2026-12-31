# Feature Specification: « On livre où ? » — un point sur la carte, pas un quartier à choisir

**Feature Branch**: `feat/117-lieu-de-livraison`

**Created**: 2026-12-31

**Status**: Fait ; essai réel du 2026-12-31 sur Android 14 en ligne : 10 critères sur 10 (`scripts/trials/places.py`)

**Input**: Retours du porteur (2026-12-31) : le choix du pays et du quartier est incompréhensible et
ne fonctionne pas toujours (France vide, quartier choisi ignoré) ; on commande aussi pour d'autres ;
« lorsqu'on vient sélectionner sa localité, qu'on propose les boutiques de cette localité, s'il n'y en
a pas, on dit, et bien d'autres… il faut que la passation soit fluide ». Suite des specs 093 à 096 et 110.

## Décisions du porteur

- La latitude et la longitude décident des boutiques affichées. Le quartier n'est plus qu'un nom :
  il s'affiche, se retrouve dans la recherche et aide le livreur. Les quartiers cochés par les
  vendeuses comptent toujours.
- La question est « On livre où ? » (« Chez toi ou chez un proche. Tu peux changer à chaque commande. »).
- Pays, devise et ville des tarifs sont déduits du point.
- Avant de payer : « Pour moi » ou « Pour un proche », avec son nom et son téléphone.
- Rien n'est retiré du panier sans accord.

## Analyse UX

| Écran | Question de la personne | Avant | Après |
|---|---|---|---|
| Entrée sans compte | « Est-ce que ça livre chez moi ? » | Pays, puis liste de quartiers | Deux boutons : ma position, ou la carte |
| Carte du lieu | « C'est bien ici ? » | N'existe pas pour la découverte | Recherche en haut, épingle fixe, nom du lieu en bas, un seul bouton |
| Inscription | « Pourquoi me redemander ? » | Quartier obligatoire | Le lieu déjà choisi est repris |
| Accueil, haut | « Où livre-t-on ? » | « Livraison à Bè, Lomé » ouvre des quartiers | Le même bouton ouvre les lieux enregistrés, ma position, la carte |
| Accueil sans boutique | « Et maintenant ? » | « Aucune boutique ouverte » (faux) | « Aucune boutique ne livre ici », les plus proches avec leur distance, « Changer de lieu » |
| Adresse | « C'est pour qui ? » | Maison, Bureau, Autre | « Pour moi » ou « Pour un proche », puis le point, le repère, le téléphone |

## Critères de réussite *(écrits avant les essais)*

| N° | Critère | Preuve |
|---|---|---|
| 1 | À l'entrée, aucune liste de pays ni de quartiers ; la position n'est demandée qu'au toucher | Flutter, essai |
| 2 | Le lieu choisi est celui affiché sur l'Accueil, aussi après un redémarrage (défaut Tokoin → Bè) | Flutter |
| 3 | Accueil, recherche, rayon et fiche produit suivent le point, pas le centre du quartier | pgTAP |
| 4 | Lomé, Abidjan, Paris : les boutiques qui livrent ce point, les plus proches d'abord | pgTAP, essai |
| 5 | Lyon (aucune boutique) : message juste, boutiques les plus proches avec distance | pgTAP, Flutter, essai |
| 6 | Position refusée, GPS éteint, panne : trois messages différents, la carte reste possible | Flutter, essai |
| 7 | Recherche d'un lieu par son nom, sans accent, dans tous les pays ouverts | pgTAP |
| 8 | Panier rempli et nouveau lieu non livré : les boutiques sont nommées ; garder l'ancien lieu ou retirer leurs produits | pgTAP, Flutter |
| 9 | « Pour un proche » : le livreur voit son nom et son téléphone ; « Maison » reste le lieu habituel | pgTAP, Flutter |

## Autres défauts du premier essai corrigés ici

- Entrée : trois boutons cohérents (Google, e-mail, WhatsApp avec son vrai logo).
- Vide sous la recherche de l'Accueil quand il n'y a ni story ni commande en cours.
- Distance « 0 m » masquée ; « Mes listes de courses » cachée à la visiteuse.

## Requirements

- **FR-001** Migration 0108 : `app.store_serves_here`, position dans `search_catalog`, `home_feed` et
  `product_page`, boutiques proches dans `discover_stores`, `search_places`, `cart_unserved`,
  `cart_remove_stores`, destinataire des adresses, repris dans l'achat, la course et la commande.
- **FR-002** Le point choisi reste sur le téléphone (jamais dans le profil ni dans les événements).
- **FR-003** Événement `place_chosen` : moyen (position ou carte) et nombre de boutiques.
- **FR-004** Textes FR et EN.

## Hors périmètre

- Recherche d'une adresse exacte (rue, numéro) : demande un service de cartographie, à choisir avec
  le porteur. La recherche porte sur les quartiers et villes connus de DYM.
- Le Composer, les vidéos et les listes utilisent encore le quartier le plus proche du point, pas le
  point lui-même.
