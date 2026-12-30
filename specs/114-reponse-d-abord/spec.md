# Feature Specification: La réponse d'abord (refonte UX et UI des quatre apps)

**Feature Branch**: `feat/lot7-compte-createurs`

**Created**: 2026-12-30

**Status**: In review

**Input**: Demande du porteur du 2026-12-30 : définir les meilleurs principes et les appliquer
partout ; restructurer, déplacer ou supprimer au besoin ; connexion par Google d'abord. Principes :
`docs/design/PRINCIPES.md` (décision 0026). Entrée dans l'app : décision 0027.

## User Scenarios & Testing

- **US1 (P1)** Chaque écran des quatre apps répond d'abord à la question de la personne, avec le
  geste utile à côté et une seule action forte.
- **US2 (P1)** À l'entrée : Google en premier, puis e-mail avec mot de passe, ou code reçu par
  e-mail. Mot de passe saisi deux fois à la création, affichable, réinitialisable. Conditions
  acceptées par une case, avec liens vers les pages réelles ; acceptation datée en base.
- **US3 (P2)** Vendeuse : ouvrir sa boutique en trois pages ; une seule page « Argent » (caisse,
  ardoise, livreurs).
- **US4 (P2)** Livreur : la prochaine étape en grand, l'autre sur une ligne ; une course proposée
  commence par ce qu'elle rapporte.
- **US5 (P2)** Équipe : le tableau de bord commence par « À traiter » et six chiffres comparés à la
  période précédente.

## Requirements

- **FR-001** Un écran respecte la grille de contrôle de `PRINCIPES.md`.
- **FR-002** Aucune fonction n'est perdue : ce qui quitte un écran est déplacé (réglages dans « Ma
  fiche », stock faible dans le Catalogue, commission dans une feuille).
  Un produit existant se modifie sur une seule page ; un nouveau produit ne compte pas son stock
  d'office (à zéro, il serait en rupture dès sa publication).
- **FR-003** Un geste grave reste discret jusqu'à sa confirmation avec raison (suspendre, annuler).
- **FR-004** Les données (droits, montants, statuts) restent décidées par la base ; aucun prix n'est
  calculé dans l'app.

## Preuves

Voir la pull request : tests par app, captures refaites, pgTAP.

## Reste à vérifier hors machine

Vrai téléphone (carte du livreur, caméra du QR, vidéos), inscription réelle sur staging après le
déploiement des migrations 0104 à 0106 et des Functions.
