# Feature Specification: Chaque fonction au vert, app par app

**Feature Branch**: `feat/122-tout-au-vert`

**Created**: 2027-01-02

**Status**: terminée, sauf les deux gestes vocaux à vérifier sur un vrai téléphone

**Input**: demande du porteur du 2027-01-02 : noter chaque fonction encore « codée, pas rejouée », la jouer de
bout en bout dans la vraie app, corriger, et passer à l'app suivante quand tout est vert.

## Moyen

Vraies apps sur des téléphones Android en ligne, contre le staging, avec des comptes et une boutique d'essai.
Un critère est **vert** quand le geste est joué dans l'app et que son effet est vu là où il doit l'être (autre
app, notification ou base). L'argent reste simulé. Ordre : cliente, vendeuse, livreur, admin.

## Méthode d'essai (2027-01-02)

Chaque fonction est prouvée une fois, au niveau le moins cher qui la prouve vraiment.

| Ce qu'on veut savoir | Où on le prouve |
|---|---|
| Règle, montant, droit, cas limite | Base et tests automatiques, déjà lancés par la CI |
| Le geste marche dans l'app | Un seul passage réel, chemin normal |
| Deux apps se répondent | Un seul parcours commun, qui valide les critères des deux apps |

- Parcours communs : L11 et V16 (avis) ; L12 et V15 (marchandage) ; L13 et V14 (groupe) ; V4 et V19 avec la cliente ;
  D7 et L16 (wallet) ; M3, M4, M6, M8 et M9 depuis l'admin, lus chez la cliente.
- Les données de départ sont créées par le serveur, sauf quand leur création est elle-même le critère.
- Un critère vert n'est pas rejoué, sauf si une correction touche son code. Seuls les critères échoués repartent.
- Un passage complet, une seule fois, avant la fusion.

## Critères *(écrits avant le premier lancement)*

### L. Cliente

| N° | Critère | Réussi si |
|---|---|---|
| L1 | Créer un compte avec e-mail et mot de passe | conditions à accepter, mots de passe différents refusés, puis Accueil |
| L2 | Chercher à la voix | la phrase dite est transcrite et des produits sortent |
| L3 | Chercher par photo | le produit de la photo est reconnu et proposé |
| L4 | Composer un panier (« Une sauce gombo pour 4 personnes ») | panier proposé, quantités modifiables, tout ajouté au panier |
| L5 | Vidéo : lire, aimer, commenter, garder la recette, ajouter un produit | la vidéo avance, le commentaire reste, le produit est au panier |
| L6 | Statuts des boutiques | le statut s'ouvre et avance |
| L7 | Studio : ouvrir, publier une recette en photo, la voir, l'archiver | visible dans les vidéos, puis retirée |
| L8 | Liste de courses : créer, rappel, composer | liste gardée, prochain rappel daté, panier proposé |
| L9 | Garder un panier, puis le remettre | mêmes articles au panier |
| L10 | Favoris : boutique et produit | présents dans « Mes favoris », retirés d'un geste |
| L11 | Avis après livraison | visible sur la boutique et chez la vendeuse |
| L12 | Marchander | offre trop basse : contre-proposition ou refus ; offre acceptée : ce prix au panier |
| L13 | Achat groupé à deux | prix de groupe débloqué, part mise au panier à ce prix |
| L14 | Espace : créer, inviter, envoyer un panier, valider | le second compte remplit, le premier valide |
| L15 | Famille : inviter, argent de poche, plafond | l'enfant accepte ; un achat au-dessus du plafond est refusé |
| L16 | Wallet : recharger (simulé), poche, payer une commande | soldes justes après chaque geste |
| L17 | Entre proches : envoyer et demander | reçu chez l'autre, demande payée |
| L18 | Payer par QR (code à 6 chiffres) | payé chez les deux, montant juste |
| L19 | DYM+ | formule active, solde débité |
| L20 | Racheter une commande passée | articles au panier |
| L21 | Moi : prénom, anglais puis français, demande d'aide | changements gardés, demande visible |
| L22 | Supprimer son compte | retour à l'entrée, connexion refusée ensuite |
| L23 | Mot de passe oublié *(déjà codé, à prouver)* | code reçu, nouveau mot de passe accepté, ancien refusé |

### V. Vendeuse

| N° | Critère | Réussi si |
|---|---|---|
| V1 | Inscription puis ouverture de la boutique | boutique trouvée par une cliente à cet endroit |
| V2 | Produit créé depuis une photo | nom et rayon proposés par l'IA, produit visible chez la cliente |
| V3 | Import de plusieurs produits | lignes vérifiées, brouillons créés |
| V4 | Prix, stock et rupture | la cliente voit le changement |
| V5 | Aujourd'hui | chiffres égaux à ceux de la base |
| V6 | Caisse : vente tapée et vente dictée | vente comptée, stock baissé |
| V7 | Ardoise : dette, relance, remboursement | solde juste à chaque étape |
| V8 | Équipe : inviter une préparatrice | elle voit les commandes, pas l'argent |
| V9 | Seconde boutique | bascule de l'une à l'autre |
| V10 | Publier un statut et une vidéo | vus par la cliente |
| V11 | Relancer ses clientes | notification reçue par la cliente |
| V12 | Partager la boutique | le lien public s'ouvre sans compte |
| V13 | Achat de gros | offre créée, rejointe par une autre boutique |
| V14 | Offre groupée | visible et joignable par la cliente |
| V15 | Marchandage : limite par produit | appliquée à la cliente |
| V16 | Répondre à un avis | réponse visible par la cliente |
| V17 | Argent : versement (simulé), cash des livreurs | soldes justes |
| V18 | Offre Pro | active, payée |
| V19 | Fermer, horaires, fin de marché | la cliente voit « fermée » et les invendus |

### D. Livreur

| N° | Critère | Réussi si |
|---|---|---|
| D1 | Inscription puis mise en ligne | reçoit une course |
| D2 | Hors ligne | ne reçoit plus de course |
| D3 | Historique et gains | égaux à la base après une course |
| D4 | Cash à remettre | la remise est comptée des deux côtés |
| D5 | Client injoignable | durée d'attente affichée, la cliente est prévenue |
| D6 | SOS | l'admin le voit |
| D7 | Recharger le wallet d'une cliente en cash | solde juste des deux côtés |
| D8 | Retrait (simulé) | solde juste |
| D9 | Partager ma course | le lien s'ouvre sans compte |
| D10 | Récupération par QR scanné | commande remise sans taper le code |

### M. Admin

| N° | Critère | Réussi si |
|---|---|---|
| M1 | Tableau de bord | chiffres égaux à la base |
| M2 | Opérations en direct | la commande du moment y est |
| M3 | Commande : forcer un statut, annuler | vu par la cliente et la vendeuse, journalisé |
| M4 | Boutique : suspendre puis rouvrir | disparaît puis revient chez la cliente |
| M5 | Clientes et livreurs : chercher, ouvrir | fiche juste |
| M6 | Support : répondre | la cliente lit la réponse |
| M7 | Finances | totaux égaux au grand livre |
| M8 | Modération : retirer un contenu | il disparaît chez la cliente |
| M9 | Réglages : changer un tarif | le prix de livraison change chez la cliente |
| M10 | Rôles : compte support | ne voit ni finances ni réglages |
| M11 | Journal | chaque geste ci-dessus y est |

## Suite prévue, après ces essais

Connexion Google à configurer avec le porteur, puis les manques notés : grande carte de
suivi et position plus rapide, recherche d'une rue, commande sans réseau, contrôle des livreurs et production.

## Résultats (2027-01-02)

Chaque critère a été joué au moins une fois jusqu'au vert, puis un passage complet a été lancé sur le code final.

| App | Au vert | Reste sur un vrai téléphone |
|---|---|---|
| Cliente | 22 sur 23 | L2, recherche à la voix : un téléphone simulé ne transmet pas le son |
| Vendeuse | 19 sur 19 | La moitié « vente dictée » de V6, pour la même raison |
| Livreur | 10 sur 10 | |
| Admin | 11 sur 11 | |

Passage complet : D1 à D10 verts du premier coup. L10 et L13 ont révélé deux défauts, corrigés puis rejoués. Les
autres échecs venaient des scripts et ont été rejoués, sauf V11, V15 et V17 : verts plus tôt le même jour, ils
butent ensuite sur leurs propres règles (une relance par jour, nombre d'offres limité, solde déjà versé).

### Défauts trouvés en jouant les vraies apps, tous corrigés

| Défaut | App |
|---|---|
| Inscription par e-mail et mot de passe oublié refusés sur téléphone (en-tête d'origine absent) | Cliente, vendeuse, livreur |
| Le code de confirmation effaçait le mot de passe choisi | Cliente, vendeuse, livreur |
| Le bouton e-mail bougeait sous le doigt à l'arrivée du bouton WhatsApp | Cliente, vendeuse, livreur |
| Vidéos noires quand l'hébergeur les refuse : repli sur l'original | Cliente |
| « Aucune boutique ne livre ici » affiché pendant le chargement | Cliente |
| Le Composer pouvait choisir une boutique fermée | Cliente |
| Part d'achat groupé ajoutée à la ligne existante : tout repassait au plein tarif | Cliente |
| Cœur des favoris éteint par une liste arrivée après le geste | Cliente |
| Motif d'un retrait refusé caché ou absent | Cliente, livreur |
| « Publier l'offre » possible sans produit choisi | Vendeuse |
| Journal sans nom lisible pour certains gestes et auteurs ; « Configuration » montrée à un rôle sans accès | Admin |
| Carte de suivi en retard d'une étape | Cliente, vendeuse, livreur |
