# Feature Specification: Le point exact partout

**Feature Branch**: `feat/120-point-partout`

**Created**: 2026-12-31

**Status**: Fait, en staging le 2026-12-31 ; vérifié sur cinq villes et 11 parcours réels

**Input**: demande du porteur du 2026-12-31 : la latitude et la longitude décident de tout, le quartier
ne sert plus qu'à nommer. La spec 117 l'a fait pour l'Accueil, la recherche et la fiche produit ; restaient
le Composer, les recettes, les vidéos, les stories, les listes, les achats groupés et les suggestions.

## Règle

Une boutique est proposée si elle livre **le point choisi** (`app.store_serves_here`, spec 117). Sans point
(lieu enregistré avant la spec 117, ancienne version de l'app), le quartier sert comme avant.

« Près de toi » devient une distance : une boutique à 200 m passe devant une boutique à 4 km, même si la
seconde est dans le même quartier. Sans point, le quartier identique compte comme avant.

## Critères de réussite *(écrits avant le code)*

| N° | Critère | Preuve |
|---|---|---|
| 1 | Composer : un produit d'une boutique qui livre le point est proposé ; à 50 km, il est « introuvable » | pgTAP |
| 2 | Recette « Tout pour la faire » et liste de courses : même règle | pgTAP |
| 3 | Vidéos (deux fils) et stories : boutique absente à 50 km | pgTAP |
| 4 | Achats groupés et suggestions de recherche : même règle | pgTAP |
| 5 | À besoin égal, la boutique la plus proche du point passe devant | pgTAP |
| 6 | Sans point, tout marche comme avant (anciennes apps) | pgTAP existants |
| 7 | L'app envoie le point dans les sept appels ; le serveur refuse un point impossible | Dart, Functions |
| 8 | Le point n'est écrit ni dans un événement ni dans un journal | Relecture, pgTAP |

## Requirements

- **FR-001** Migration 0110 : position facultative dans `copilot_pick`, `recipe_basket`,
  `shopping_list_proposal`, `content_feed`, `content_feed_ranked`, `content_stories`, `group_offers_near`
  et `search_suggestions` ; `app.store_closeness` pour le classement.
- **FR-002** `POST /v1/copilot/propose` accepte `latitude` et `longitude`, ensemble ou pas du tout.
- **FR-003** L'app envoie le lieu choisi, jamais le seul quartier.

## Hors périmètre

- La photo d'illustration d'une liste enregistrée suit toujours le quartier de la liste : elle ne
  promet pas de livraison.
- Recherche d'une rue ou d'un numéro : service d'adresses à choisir avec le porteur.
