# Feature Specification: Appels qui sonnent vraiment, audio et vidéo

**Feature Branch**: `feat/118-appels-fiables`

**Created**: 2026-12-31

**Status**: Fait ; essai réel du 2026-12-31 entre deux Android 14 en ligne : 14 critères sur 14
(`scripts/trials/calls.py`). Reste à écouter le son sur deux vrais téléphones

**Input**: Demande du porteur (2026-12-31) : « L'appel vidéo, il faut tester ça correctement… le son,
le fait que l'appel doit se lancer quand on est en dehors et autres doivent être corrigés proprement. »
Features C-CHAT-03, V-CHAT-03. Suite des specs 084, 089 et 097.

## Causes constatées (staging, 2026-11-18)

- La notification d'appel attendait le geste d'une autre personne : 5 à 30 s de retard.
- « Décrocher » ouvrait la conversation, pas l'appel ; « Refuser » ne faisait rien app fermée.
- La sonnerie continuait quand la personne qui appelle raccrochait.
- Aucun service Android ne gardait le micro actif hors de l'app ; l'écran s'éteignait en vidéo.
- Un appel mal terminé restait « en cours » et bloquait tous les suivants.
- Micro refusé : message « vérifie ta connexion », faux.

## Critères de réussite *(écrits avant les essais)*

| N° | Critère | Preuve |
|---|---|---|
| 1 | La notification part dès l'appel, sans attendre un autre geste | Functions, essai |
| 2 | Le nom de la personne qui appelle est affiché | pgTAP |
| 3 | « Décrocher » ouvre l'appel et le prend | Flutter, essai |
| 4 | « Refuser » fonctionne app fermée, sans session | pgTAP, Functions |
| 5 | La sonnerie s'arrête quand l'autre raccroche ou qu'un autre téléphone décroche | Functions, Flutter |
| 6 | Un appel resté ouvert ne bloque plus le suivant | pgTAP |
| 7 | L'appel continue hors de l'app, avec une notification | Essai |
| 8 | Vidéo : les deux images, couper et changer de caméra, écran allumé | Flutter, essai |
| 9 | Micro ou caméra refusés : message juste, l'appel vidéo continue en voix | Flutter |
| 10 | L'autre quitte (réseau, app tuée) : l'appel se termine des deux côtés | Flutter, essai |
| 11 | Personne ne répond : « Appel manqué » arrive tout de suite | pgTAP, Functions |

## Requirements

- **FR-001** Migration 0107 : jeton de refus par appel, nom de l'appelant, `app.call_signal`,
  `app.decline_call`, clôture d'un appel resté ouvert, vidéo ouverte.
- **FR-002** Functions : `POST /v1/calls/:id/signal` (sonner, arrêter de sonner) et
  `POST /v1/calls/:id/decline` (jeton de la notification).
- **FR-003** Apps : écran d'appel ouvert depuis la notification, splash sauté, service au premier
  plan pendant l'appel, tonalité pour la personne qui appelle, commandes vidéo.

## Hors périmètre

- CallKit et sonnerie iPhone app fermée : exigent le compte Apple.
