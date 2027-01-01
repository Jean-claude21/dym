# Feature Specification: Les quatre apps ensemble

**Feature Branch**: `feat/121-essai-quatre-apps`

**Created**: 2026-12-31

**Status**: Critères écrits avant l'essai

**Input**: demande du porteur du 2026-12-31 : prouver que les apps marchent ensemble et se synchronisent,
et que les cartes fonctionnent.

## Moyen

Trois téléphones Android 14 en ligne (cliente, vendeuse, livreur) et l'admin dans un navigateur, en même
temps, contre le staging. Boutique et comptes d'essai créés pour l'occasion, puis rangés. Le GPS du livreur
est déplacé pendant la course. Les délais sont mesurés entre le geste et l'affichage sur l'autre écran.

## Critères de réussite *(écrits avant le premier lancement)*

### A. Une livraison complète

| N° | Critère | Réussi si |
|---|---|---|
| A1 | La cliente trouve le produit, le met au panier et commande en cash | « Commande envoyée ! » |
| A2 | La vendeuse, app ouverte, reçoit l'alerte | moins de 10 s |
| A3 | L'admin voit la commande | moins de 60 s ou à l'actualisation |
| A4 | La vendeuse accepte : la cliente le voit sans toucher l'écran | moins de 15 s |
| A5 | Le livreur en ligne reçoit la course et l'accepte | moins de 60 s |
| A6 | La cliente et la vendeuse voient le nom du livreur | moins de 20 s |
| A7 | En préparation puis prête : la cliente et le livreur le voient | moins de 60 s |
| A8 | La vendeuse tape le code du livreur : la commande part, « En route » chez la cliente | moins de 20 s |
| A9 | Un mauvais code de remise est refusé, le bon livre la commande | « Livrée » chez les quatre |
| A10 | Les montants concordent : total, cash à encaisser, dû à la vendeuse, gain du livreur | mêmes chiffres qu'en base |

### B. Cartes

| N° | Critère | Réussi si |
|---|---|---|
| B1 | Carte des boutiques (cliente) : fond, épingles, fiche au toucher | rues visibles, fiche ouverte |
| B2 | Suivi (cliente) : boutique, porte, livreur et itinéraire | tous dans le cadre |
| B3 | Le livreur bouge : son épingle bouge chez la cliente | moins de 60 s |
| B4 | Course (livreur) et commande (vendeuse) : même carte | fond et épingles visibles |
| B5 | « Itinéraire » ouvre une carte au bon endroit | coordonnées de la boutique |
| B6 | Lien de suivi partagé, dans un navigateur sans compte | carte, épingles, minutes |
| B7 | Itinéraire indisponible | ligne en pointillés, pas d'erreur |
| B8 | Le livreur se guide avec une autre app de cartes : il avance toujours chez la cliente *(ajouté le 2027-01-01, avant son premier essai)* | moins de 60 s, notification visible chez le livreur |

### C. Quand ça ne se passe pas bien

| N° | Critère | Réussi si |
|---|---|---|
| C1 | La vendeuse refuse, app cliente fermée | notification avec la raison |
| C2 | La cliente annule avant l'acceptation | la vendeuse le voit, moins de 20 s |
| C3 | Commande avec l'app vendeuse fermée | notification, moins de 15 s ; elle ouvre la commande |
| C4 | La cliente signale un problème, l'admin tranche | la cliente voit la décision |
| C5 | Réseau de la cliente coupé puis rétabli pendant la course | message juste, puis suivi à jour seul |
| C6 | Message de la cliente, réponse de la vendeuse | moins de 10 s dans chaque sens |

## Hors de portée d'un émulateur

Lecture d'un QR par la caméra (le code tapé à la main est essayé), GPS réel en mouvement, plein soleil.
