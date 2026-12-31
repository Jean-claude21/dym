# DYM — Carte des packages

## Règles

1. Un package existe s'il est **générique** (aucune notion DYM), **partagé par au moins deux apps**,
   ou s'il trace une **frontière nette** (design system).
2. Le reste vit **dans l'app**, rangé par feature : `lib/features/<feature>/{data,ui}`.
3. Les dépendances ne descendent que dans un sens :
   `apps → features → ui · data → domain → infra → foundation`. Jamais l'inverse.
4. `foundation` et `domain` sont en **Dart pur** (testables sans Flutter).
5. Un package qui dépend de Stacked est un package de **feature** ; les autres n'en dépendent pas.
   Ainsi, la logique reste indépendante du framework d'UI.

## Arborescence

```text
dym/
├─ .fvmrc · pubspec.yaml (workspace + melos) · analysis_options.yaml
├─ apps/
│  ├─ dym_client/        # Awa
│  ├─ dym_vendor/        # Fatou
│  ├─ dym_admin/         # Ops, Flutter Web
│  ├─ dym_delivery/      # Kofi, livreur (spec 041)
│  └─ dym_gallery/       # Outil : galerie de validation de dym_ui (non publiée)
├─ packages/
│  ├─ foundation/
│  │  ├─ dym_core/       # Result, Failure, Money, Country, Currency, validateurs, horloge
│  │  └─ dym_l10n/       # ARB fr/en, formats selon la locale
│  ├─ infra/
│  │  ├─ neon_kit/       # Client Neon générique : Auth (Better Auth REST), Data API, Storage, Functions
│  │  └─ dym_platform/   # Push, deep links, images, géolocalisation, stockage sécurisé
│  ├─ domain/
│  │  └─ dym_models/     # Entités freezed + enums reflétant la base
│  ├─ data/
│  │  └─ dym_data/       # Repositories par domaine → Result<T>
│  ├─ ui/
│  │  ├─ dym_ui/         # Design tokens, thème, composants, motion
│  │  └─ dym_map/        # Carte (MapLibre, OpenFreeMap) derrière une interface
│  └─ features/
│     ├─ dym_auth/       # Écrans + viewmodels Stacked d'authentification (4 apps)
│     ├─ dym_notifications/  # Centre de notifications (créé avec order-lifecycle)
│     ├─ dym_order_live/     # Livraison en direct : carte et itinéraire (spec 109)
│     ├─ dym_chat/       # Messagerie (créé avec messaging)
│     └─ dym_account/    # Profil, réglages, FAQ, support, formules (DYM+, Pro)
├─ functions/            # Neon Functions (TypeScript)
├─ db/                   # migrations/ · seeds/ · tests/ (pgTAP)
└─ site/                 # Site léger (Coolify)
```

## Packages internes

| Package | Catégorie | Dépend de | Consommé par | Créé dans |
|---|---|---|---|---|
| `dym_core` | Fondation | — | Tous | `foundation` |
| `dym_l10n` | Fondation | `intl` | Apps, features, ui | `foundation` |
| `neon_kit` | Infra (générique) | `dym_core` (`Result`, `Failure`, `LiveFeed` seulement), `dio`, `postgrest`, `web_socket_channel` | `dym_data`, `dym_platform` | `foundation` (spec 003) |
| `dym_platform` | Infra | `neon_kit`, plugins Flutter | Apps, features | `foundation` (spec 003 : session sécurisée, client Neon) |
| `dym_models` | Domaine | `dym_core`, `json_annotation` (freezed : no-go, décision 0013) | `dym_data`, features, apps | `reference-data` (spec 004) |
| `dym_data` | Données | `neon_kit`, `dym_models` | Features, apps | `reference-data` (spec 004) |
| `dym_ui` | UI (thème généré depuis `docs/design/tokens/dym.tokens.json`) | `dym_core`, `dym_l10n` | Features, apps | `foundation` |
| `dym_map` | UI (carte, décision 0022) | `dym_core`, `dym_ui`, `maplibre_gl` | Client, vendeur (livreur : spec 096) | `carte` (spec 095) |
| `dym_auth` | Feature (entrée, profil et choix du lieu, spec 117) | Stacked, `dym_data`, `dym_map`, `dym_ui` | 4 apps | `auth` |
| `dym_notifications` | Feature | `dym_data`, `dym_ui` | Vendeur, livreur (boîte et cloche, spec 097) | `notifications-appels` |
| `dym_order_live` | Feature | `dym_data`, `dym_map`, `dym_ui` | Cliente, vendeur, livreur (carte de livraison avec itinéraire, spec 109) | `suivi-livraison-complet` |
| `dym_chat` | Feature | idem | Client, vendeur | `messaging` |
| `dym_account` | Feature | idem | Client, vendeur, livreur | `auth` |

## Dépendances externes

Versions confirmées par une résolution réelle sur la version Flutter retenue (voir
`decisions/0006-flutter-version.md`).

| Usage | Package | Où |
|---|---|---|
| MVVM, routes, injection | `stacked`, `stacked_services`, `stacked_generator` | Apps, features |
| Modèles | `json_serializable`, `json_annotation` (freezed différé, décision 0013) | `dym_models` |
| Data API | `postgrest` (client PostgREST autonome) | `neon_kit` |
| HTTP (Auth, Functions) | `dio` | `neon_kit` |
| Temps réel (passerelle des Functions) | `web_socket_channel` | `neon_kit` |
| Jetons | `flutter_secure_storage` | `dym_platform` |
| Connexion Google | `google_sign_in` | `dym_platform` |
| Push | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` | `dym_platform` |
| Images | `image_picker`, `flutter_image_compress`, `cached_network_image` | `dym_platform`, `dym_ui` |
| Localisation | `geolocator` | `dym_platform` |
| Micro (recherche vocale, spec 018 ; vocaux, spec 035) | `record` | `dym_platform` |
| Lecture des vocaux (spec 035) | `audioplayers` (derrière `AudioPlayback`) | `dym_platform` |
| Média des appels (spec 035, 084) | `livekit_client` derrière `CallProvider` (décision 0019) ; simulé quand le flag `calls_livekit` est coupé | `dym_platform` |
| QR : affichage et lecture (spec 046) | `qr_flutter`, `mobile_scanner` (derrière `DymQrImage`, `QrScanView`) | `dym_platform` |
| Identifiant d'installation (spec 039) | UUID aléatoire dans `flutter_secure_storage` (derrière `InstallIdProvider`) | `dym_platform` |
| Import TikTok (spec 040) | oEmbed public dans la Function (derrière `VideoImportProvider`) ; Login Kit et Share Kit à l'ouverture de l'accès | Functions |
| Carte (spec 095) | `maplibre_gl` + tuiles OpenFreeMap, derrière `DymMapEngine` (décision 0022) | `dym_map` |
| Lecture vidéo (contenus shoppables, spec 020 ; vidéo dans le chat, spec 111 derrière `InlineVideo`) | `video_player` | `apps/dym_client`, `dym_platform` |
| Documents du chat (spec 111) | `file_picker` (derrière `DocumentPicker`) | `dym_platform` |
| Vidéo légère gardée (économie de données, spec 103) | `flutter_cache_manager` | `apps/dym_client` |
| Cache local et file hors ligne (spec 107) | `path_provider` (fichiers JSON, décision 0023) | `dym_platform`, `neon_kit` (interface) |
| Deep links, paiement | `app_links`, `url_launcher` | `dym_platform` |
| i18n | `intl`, `flutter_localizations` | `dym_l10n` |
| Motion et illustration | `lottie` (marque : splash et scènes, décision 0018), `flutter_animate`, `flutter_svg` | `dym_ui` |
| Catalogue de composants | `widgetbook` | `apps/dym_widgetbook` (outil, non livré) |
| Erreurs | `sentry` (client Dart pur, compatible GlitchTip) ; `sentry_flutter` écarté : ses versions compatibles imposent Android 8 (minSdk 26) | `dym_platform` |
| Tests | `mocktail`, `patrol` | Tous |
| Monorepo | `melos` | Racine |
| Lints | `very_good_analysis` | Racine |

**Écartés :** `supabase_flutter` (inutile, on garde seulement `postgrest`) ; `flutter_neon` (connexion
directe à la base depuis l'appareil, donc identifiants dans l'app) ; `fpdart` (les classes scellées
de Dart suffisent pour `Result`) ; `riverpod`/`go_router` (Stacked est retenu) ; base locale de type
Hive/Drift (le panier est côté serveur).

## Functions (TypeScript)

`ai` + `@ai-sdk/openai` (IA, sorties structurées validées par `zod`) · `@neondatabase/serverless` ·
SDK S3 + presigner · `sharp` (miniatures) · FCM HTTP v1 · `zod` (validation des entrées et webhooks).
