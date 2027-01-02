# Feature Specification: Les quatre apps ensemble

**Feature Branch**: `feat/121-essai-quatre-apps`

**Created**: 2026-12-31

**Status**: terminé le 2027-01-01, 27 étapes réussies deux fois de suite (essais 24 et 25)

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
| B2 | Suivi (cliente) : boutique, porte, livreur et itinéraire ; heure annoncée qui suit le livreur *(ajouté le 2027-01-01)* | tous dans le cadre, minutes cohérentes avec la distance |
| B3 | Le livreur bouge : son épingle bouge chez la cliente | moins de 60 s |
| B4 | Course (livreur) et commande (vendeuse) : même carte | fond et épingles visibles |
| B5 | « Itinéraire » ouvre une carte au bon endroit | coordonnées de la boutique |
| B6 | Lien de suivi partagé, dans un navigateur sans compte | carte, épingles, minutes |
| B7 | Itinéraire indisponible | ligne droite en vert clair, pas d'erreur *(écrit d'abord « en pointillés » : le trait clair se distingue déjà du vrai trajet)* |
| B8 | Le livreur se guide avec une autre app de cartes : il avance toujours chez la cliente *(ajouté le 2027-01-01, avant son premier essai)* | moins de 60 s, notification visible chez le livreur |
| B9 | Cinq retours dans l'app depuis l'accueil du téléphone *(ajouté le 2027-01-01)* | fond de carte présent à chaque fois, le livreur bouge encore |

### C. Quand ça ne se passe pas bien

| N° | Critère | Réussi si |
|---|---|---|
| C1 | La vendeuse refuse, app cliente fermée | notification avec la raison |
| C2 | La cliente annule avant l'acceptation | la vendeuse le voit, moins de 20 s |
| C3 | Commande avec l'app vendeuse fermée | notification, moins de 15 s ; elle ouvre la commande |
| C4 | La cliente signale un problème, l'admin tranche | la cliente voit la décision |
| C5 | Réseau de la cliente coupé puis rétabli pendant la course | message juste, puis suivi à jour seul |
| C6 | Message de la cliente, réponse de la vendeuse | moins de 10 s dans chaque sens |
| C7 | Commande passée quand la vendeuse est sans réseau depuis plus de 90 s, app fermée *(ajouté le 2027-01-01)* | l'alerte arrive au retour du réseau, en 120 s au plus |

## Hors de portée d'un émulateur

Lecture d'un QR par la caméra (le code tapé à la main est essayé), GPS réel en mouvement, plein soleil.

## Résultats (2027-01-01, essais 24 et 25)

La connexion et les 26 critères sont réussis deux fois de suite avec le même code, sans blocage d'une app.

| Mesure | Essai 24 | Essai 25 |
|---|---|---|
| Alerte de commande chez la vendeuse | 2,6 s | 2,0 s |
| Acceptation chez la cliente | 4,8 s | 3,4 s |
| Course proposée au livreur | 0,2 s | 0,2 s |
| En route, puis livrée, chez la cliente | 2,0 s puis 1,5 s | 1,9 s puis 1,9 s |
| Livreur qui bouge sur la carte | 51 s | 21 s |
| Livreur qui bouge, app de cartes ouverte | 34 s | 17 s |
| Notification, app fermée (cliente, vendeuse) | 3,6 s, 3,8 s | 4,0 s, 3,1 s |
| Alerte gardée, après le retour du réseau | 1,2 s | 0,6 s |
| Décision de l'admin chez la cliente | 6,1 s | 5,9 s |

Le livreur met jusqu'à une cinquantaine de secondes à bouger : position envoyée toutes les 30 s au plus,
relue toutes les 10 s. À revoir avec la grande carte de suivi.

## Défauts trouvés par l'essai, corrigés

| Défaut | Correction |
|---|---|
| Pas d'itinéraire vers la boutique pour le livreur | La course porte le point exact de la boutique (migration 0111) |
| Carte et code de remise perdus sans réseau | Dernières valeurs gardées, coupure dite en 15 s au plus |
| Recharger l'admin déconnectait | Session relue d'abord ; le rôle suffit, sans profil de cliente |
| Livreur invisible jusqu'à 30 s après l'acceptation | Premier point envoyé tout de suite |
| Livreur perdu de vue quand il ouvrait son app de cartes, « Gains » ou « Moi » | Suivi tenu par le service (`RunTracker`), service Android visible pendant la course |
| « Arrive dans 48 min » avec un livreur à quelques minutes (vu sur les captures de l'essai 15) | Une fois parti, l'heure suit sa position, sur tous les écrans (migration 0112) |
| App cliente : GPS précis allumé à chaque ouverture pour reconnaître la ville (blocage de l'essai 16) | Position récente ou réseau, sans GPS |
| Onglet « Cuisine » apparu après coup : « Panier » et « Moi » se décalaient sous le doigt | Sa place est gardée dès l'ouverture |
| Carte blanche et livreur figé après être passé par une autre app (essai 18) | Carte dessinée dans l'image de l'app, sans écran virtuel |
| « Pas de connexion » redit après le retour du réseau (essai 18) | Une réponse dépassée par une plus récente est ignorée |
| Alerte de commande, de course ou de message perdue après 60 s sans réseau | Gardée 20 min (commande, course) ou 24 h (message) ; 60 s pour un appel |
| GPS rallumé toutes les 30 s | Un seul suivi ouvert pour toute la course |

## Limites

Le GPS simulé d'Android 14 peut se figer quand on l'éteint (`gnss-service.ranchu`, trace de l'essai 11) :
Android redémarre. Vu deux fois avec l'ancien suivi du livreur, puis une fois dans l'app cliente (essai 16). Les noms de rues manquent sur la carte
des émulateurs (rendu logiciel) ; à confirmer sur un vrai téléphone. Google Play demande de justifier le
suivi en arrière-plan à la publication.
