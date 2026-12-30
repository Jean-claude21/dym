# Feature Specification: Dernières demandes du Composer

**Feature Branch**: `feat/116-dernieres-demandes`

**Created**: 2026-12-30

**Status**: Fait

**Input**: Revue UX des lots 3 à 6, point C2 : « Composer vide : trois exemples à toucher et mes
dernières demandes ».

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Refaire un plat sans réécrire (Priority: P2)

La cliente ouvre le Composer : ses quatre dernières demandes sont en tête ; un toucher relance.

### Edge Cases

- Demande déjà faite : elle remonte, sans doublon.
- Aucun panier trouvé : la demande n'est pas gardée.
- Téléphone prêté : chaque personne connectée a sa liste.
- Trois demandes ou plus : les exemples s'effacent.
- Web : rien n'est gardé.

## Requirements *(mandatory)*

- **FR-001**: les demandes restent sur le téléphone ; le serveur ne garde pas leur texte (suivi A-AI-03).
- **FR-002**: « Effacer » vide la liste aussitôt.
- **FR-003**: la proposition lancée depuis une liste de courses n'est jamais gardée.

## Success Criteria *(mandatory)*

- **SC-001**: trois tests (`copilot_test.dart`) et la capture `cuisine_composer_recentes`.
