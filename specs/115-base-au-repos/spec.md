# Feature Specification: Base au repos

**Feature Branch**: `feat/115-base-au-repos`

**Created**: 2026-12-30

**Status**: Fait ; mesuré le 2026-12-31 : staging passé de 16,5 à 17,1 CU-h en un jour d’essais, base endormie

**Input**: Revue du 2026-12-30 : les écrans se relisent toutes les 10 à 60 s et la passerelle temps
réel (spec 067) lit `live_events` chaque seconde tant qu'une personne est connectée. Un téléphone
posé, app ouverte, empêche donc la base de dormir. Règle Kete : ne jamais empêcher la base de dormir.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Un téléphone posé ne coûte rien (Priority: P1)

Sans geste pendant 5 minutes, l'app se repose : temps réel fermé, relectures arrêtées. Un geste, un
retour dans l'app ou un push reçu la réveille ; le temps réel se reconnecte et les écrans se relisent.

### User Story 2 - Aucune commande manquée (Priority: P1)

L'app cliente, la vendeuse et le livreur ne se reposent que si le push peut prendre le relais :
notifications autorisées et jeton enregistré. Sinon, rien ne change pour ces personnes.

### Edge Cases

- Course en cours : la position du livreur continue de partir, écran touché ou non.
- SOS des livreurs (admin) : la page garde sa relecture de 30 s, sans repos.
- Suivi en direct sur la carte et paiement par QR ouverts : relecture maintenue jusqu'à la fin.
- Push autorisé mais perdu en route : la commande apparaît au premier geste ; le risque est assumé.

## Requirements *(mandatory)*

- **FR-001**: `AppPresence` (`dym_core`) dit si l'app est active ; repos après 5 min sans geste,
  permis seulement avec un relais.
- **FR-002**: `LiveConnection` (`dym_platform`) se ferme au repos et se rouvre au réveil.
- **FR-003**: les relectures de filet passent par `activeTimer`, en pause au repos.
- **FR-004**: un push reçu au premier plan réveille l'app.

## Success Criteria *(mandatory)*

- **SC-001**: tests de `AppPresence` (4) et de `LiveConnection` (repos puis réveil).
- **SC-002**: en staging, une app ouverte et non touchée laisse la base s'endormir (mesure :
  `node bases.mjs status` et état du calcul dans Neon).
