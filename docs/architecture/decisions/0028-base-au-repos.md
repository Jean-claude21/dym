# 0028 · L'app se repose quand personne ne s'en sert

- **Date** : 2026-12-30
- **Statut** : acceptée
- **Spec** : 115

## Contexte

Le temps réel (spec 067) lit la base chaque seconde pour les personnes connectées, et les écrans se
relisent toutes les 10 à 60 s. Une seule app laissée ouverte garde la base Neon éveillée.

## Décision

Sans geste pendant 5 minutes, l'app ferme le temps réel et arrête ses relectures. Un geste, un retour
dans l'app ou un push la réveille. Elle ne se repose que si le push peut prendre le relais.

## Options écartées

- **Supprimer les relectures** : une coupure du temps réel laisserait un écran faux sans le dire.
- **`LISTEN`/`NOTIFY`** : garde une connexion ouverte, donc la base éveillée.
- **Prévenir les Functions entre elles** : chaque instance porte ses propres connexions ; il faudrait
  un service de messages en plus. À revoir quand le nombre de personnes connectées le justifiera.

## Conséquences

Pendant l'usage, la base reste éveillée. Une vendeuse dont le push est autorisé mais n'arrive pas voit
la commande au premier geste, pas avant.
