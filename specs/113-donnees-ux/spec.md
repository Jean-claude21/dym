# Feature Specification: Données pour l'UX (racheter, portrait de boutique)

**Feature Branch**: `feat/design-raffine`

**Created**: 2026-12-04

**Status**: Done

**Input**: Revue « UX en profondeur » du lot 1 Raffiné (`docs/design/ux/carte-ux.html`), validée
par le porteur : « Applique tes recommandations ». Propositions A5 (racheter en un geste) et A6
(visage de la boutique). Maquette : galerie `apps/dym_gallery`, m1 Accueil.

## User Scenarios & Testing

- **US1 (P1)** Sur l'accueil, « Racheter » montre les produits de la dernière commande encore
  disponibles (10 au plus, une seule fois chacun) ; un toucher les ajoute comme partout ailleurs.
  Sans produit disponible : l'ancienne carte de la commande reste.
- **US2 (P2)** La propriétaire d'une boutique pose une photo de portrait (caméra ou galerie) dans
  « Ma boutique » ; elle peut la changer ou la retirer. Le portrait apparaît dans les histoires et
  sur la couverture de la boutique à l'accueil client.

## Requirements

- **FR-001** `home_feed.last_order.items` : produits distincts de la dernière commande, publiés,
  disponibles, d'une boutique active, au format `app.catalog_item`.
- **FR-002** `stores.portrait_key` (clé `stores/<id>/…`, 300 caractères au plus) posée par
  `set_store_portrait(p_key)`, propriétaire seulement (fonction non associée à une permission
  d'équipe) ; clé d'une autre boutique ou contenant `..` refusée (22023) ; `null` retire.
- **FR-003** Le portrait est exposé par `app.store_summary`, `app.content_json` et `my_store()`.

## Hors périmètre (déconseillé par la revue)

A7 heure d'arrivée (donnée absente), O2 avatar client, O3 « membre depuis ».

## Preuves

- pgTAP `db/tests/910_donnees_ux.sql` (10 assertions), local : 1668 tests, 0 échec.
- Tests Flutter : modèles, `home_feed_test` (racheter), vendeuse (portrait annulé, échec signalé).
