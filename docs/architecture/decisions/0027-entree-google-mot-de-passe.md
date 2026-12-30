# 0027 — Entrée : Google d'abord, puis email avec mot de passe ou code

**Statut :** Acceptée · 2026-12-30 (porteur). Complète 0007 et remplace la règle FR-003 de la spec 023.

## Décision

1. **Google** est le premier choix sur toutes les pages d'entrée.
2. **Email et mot de passe** : saisi deux fois à la création, 8 caractères au moins, afficher / masquer. Un code
   envoyé par email prouve ensuite l'adresse.
3. **Code par email**, sans mot de passe, pour qui le préfère.
4. **Mot de passe oublié** : code par email, puis nouveau mot de passe.
5. **Conditions** : case à cocher à la création du profil, quelle que soit la façon d'entrer. La base garde la date et
   la version (`legal_acceptances`, migration 0106). Pages publiques servies par les Functions (`/legal/...`).
6. **Langue** : choix visible sur l'écran d'entrée, gardé sur l'appareil.

## Conséquences

- L'app exige le code après l'inscription, mais le service de connexion ouvre aussi une session sans email prouvé.
  Avant la production : activer « vérifier l'email à l'inscription » dans Neon Auth et tester à nouveau le parcours.
- Un changement de fond des conditions demande une nouvelle ligne dans `legal_versions` et la même date dans
  `functions/src/legal/content.ts`.
