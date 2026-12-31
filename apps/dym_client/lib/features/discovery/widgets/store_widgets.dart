part of 'discovery_widgets.dart';

/// Teintes des tuiles, en rotation (tokens `color.tint.*`).
List<Color> tileTints(DymColors c) => [
  c.tintVertTendre,
  c.tintPlantainClair,
  c.tintPeche,
  c.tintPimentClair,
  c.tintIndigoClair,
];

/// Carte d'une boutique (accueil, recherche).
class StoreTile extends StatelessWidget {
  const new({
    required this.store,
    required this.service,
    required this.config,
    required this.onTap,
    super.key,
    this.width = 200,
  });

  final PublicStore store;
  final DiscoveryService service;
  final CountryConfig? config;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final origin = originOf(store.origin) ?? StoreOrigin.marche;
    final fallback = storeFallback(store.origin);
    return DymStoreCard(
      cover: store.coverKey == null ? fallback : service.photo(store.coverKey!),
      avatar: fallback,
      name: store.name,
      origin: origin,
      originLabel: originLabel(config, store.origin, locale),
      meta: storeMeta(context, store),
      width: width,
      onTap: onTap,
    );
  }
}

/// Boutique en liste (design « Raffiné ») : photo carrée aux coins doux,
/// nom, origine, quartier et horaires, note (ou chevron).
class StoreRow extends StatelessWidget {
  const new({
    required this.store,
    required this.service,
    required this.config,
    required this.onTap,
    super.key,
  });

  final PublicStore store;
  final DiscoveryService service;
  final CountryConfig? config;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final locale = Localizations.localeOf(context).languageCode;
    final fallback = storeFallback(store.origin);
    final photo = store.coverKey == null
        ? fallback
        : service.photo(store.coverKey!);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DymTokenRadius.tile),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2 + 2),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(DymTokenRadius.image),
                child: Image(
                  image: DymSizedImage.sized(context, photo, 56),
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 56,
                    height: 56,
                    color: c.muted,
                    child: Icon(
                      Icons.storefront_outlined,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: DymTokenSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      [
                        originLabel(config, store.origin, locale),
                        storeMeta(context, store),
                      ].join(' · '),
                      style: t.label.copyWith(
                        fontWeight: FontWeight.w400,
                        color: store.openNow ? c.textSecondary : c.pimentStrong,
                      ),
                    ),
                  ],
                ),
              ),
              if (store.rating case final rating?) ...[
                const SizedBox(width: DymTokenSpace.s2),
                StoreRating(rating: rating),
              ] else
                Icon(Icons.chevron_right_rounded, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Note d'une boutique : étoile et note, « 4,8 ».
class StoreRating extends StatelessWidget {
  const new({required this.rating, super.key});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final locale = Localizations.localeOf(context).toString();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: 16, color: c.textPrimary),
        const SizedBox(width: 2),
        Text(
          NumberFormat('0.0', locale).format(rating),
          style: t.label.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
