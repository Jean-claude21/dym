part of 'discovery_home_view.dart';

/// Boîte de réception : icône et pastille des non-lus.
class _InboxButton extends StatelessWidget {
  const new({required this.onPressed, this.unread});

  final VoidCallback onPressed;
  final ValueListenable<int>? unread;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    Widget button(int count) => IconButton(
      onPressed: onPressed,
      tooltip: count > 0 ? l10n.inboxUnreadLabel(count) : l10n.inboxTitle,
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        backgroundColor: c.brand,
        textColor: c.onBrand,
        child: const Icon(Icons.inbox_outlined),
      ),
    );
    final listenable = unread;
    if (listenable == null) return button(0);
    return ValueListenableBuilder<int>(
      valueListenable: listenable,
      builder: (context, count, _) => button(count),
    );
  }
}

/// « Qu'est-ce qu'on mange ? » : carte pêche qui ouvre le copilote.
class _WhatToEat extends StatelessWidget {
  const new({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.tintPeche,
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.homeWhatToEat, style: t.title),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.homeCopilotPitch,
            style: t.body.copyWith(color: c.originMaisonFg),
          ),
          const SizedBox(height: 14),
          // Exemple réel de demande au copilote, sur une pastille blanche.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(DymTokenRadius.chip),
            ),
            child: Text(l10n.copilotExample, style: t.label),
          ),
          const SizedBox(height: 16),
          DymButton(
            label: l10n.homeCopilotShort,
            icon: Icons.auto_awesome_outlined,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

/// Mes listes de courses, quand il n'y a rien à racheter.
class _ListsRow extends StatelessWidget {
  const new({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        side: BorderSide(color: c.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.checklist_rounded, color: c.textPrimary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.shoppingHomeTile,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      l10n.shoppingHomeTileHint,
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Boutique à la une : grande photo, étiquette « Sponsorisé », nom, origine,
/// note et délai.
class _StoreCover extends StatelessWidget {
  const new({
    required this.store,
    required this.service,
    required this.config,
    required this.onTap,
    this.sponsored = false,
  });

  final PublicStore store;
  final DiscoveryService service;
  final CountryConfig? config;
  final VoidCallback onTap;

  /// Étiquette « Sponsorisé » sur la photo.
  final bool sponsored;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final fallback = storeFallback(store.origin);
    final cover = store.coverKey == null
        ? fallback
        : service.photo(store.coverKey!);
    final origin = originLabel(config, store.origin, locale);
    final meta = origin.isEmpty
        ? storeMeta(context, store)
        : l10n.placeAndMeta(origin, storeMeta(context, store));
    return Semantics(
      button: true,
      container: true,
      label: '${store.name}. $meta. ${l10n.homeMinutes(store.deliveryMinutes)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DymTokenRadius.card),
                  child: AspectRatio(
                    aspectRatio: 2,
                    child: ColoredBox(
                      color: c.muted,
                      child: DymSizedImage(
                        image: cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
                // Portrait de la vendeuse posé sur la photo (spec 113).
                if (store.portraitKey case final key?)
                  Positioned(
                    left: 12,
                    bottom: -22,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: c.card,
                        shape: BoxShape.circle,
                      ),
                      child: ClipOval(
                        child: Image(
                          image: DymSizedImage.sized(
                            context,
                            service.photo(key),
                            48,
                          ),
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const SizedBox(width: 48, height: 48),
                        ),
                      ),
                    ),
                  ),
                if (sponsored)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        l10n.homeSponsoredLabel,
                        style: t.label.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: store.portraitKey == null ? 10 : 30),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.body.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (store.rating case final rating?)
                      StoreRating(rating: rating),
                    Text(
                      l10n.homeMinutes(store.deliveryMinutes),
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte « Racheter tes dernières courses » (spec 027).
class _ReorderCard extends StatelessWidget {
  const new({required this.order, required this.onReorder});

  final LastOrder order;
  final VoidCallback onReorder;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        border: Border.all(color: c.hairline),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.muted,
              borderRadius: BorderRadius.circular(DymTokenRadius.image),
            ),
            child: Icon(Icons.replay_rounded, color: c.textPrimary, size: 22),
          ),
          const SizedBox(width: DymTokenSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Le bloc s'appelle déjà « Racheter » : la boutique d'abord.
                Text(
                  order.storeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.body.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  l10n.orderItems(order.itemCount),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(
                    fontWeight: FontWeight.w400,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: DymTokenSpace.s2),
          DymButton(
            label: l10n.homeReorderAction,
            expanded: false,
            compact: true,
            variant: DymButtonVariant.secondary,
            onPressed: onReorder,
          ),
        ],
      ),
    );
  }
}

/// « Tu es à Rouen » : la position est ailleurs que le lieu affiché.
class _ElsewhereBanner extends StatelessWidget {
  const new({
    required this.city,
    required this.onMove,
    required this.onDismiss,
  });

  final String city;
  final Future<void> Function() onMove;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.tintVertTendre,
          borderRadius: BorderRadius.circular(DymTokenRadius.tile),
        ),
        child: Padding(
          padding: const EdgeInsets.all(DymTokenSpace.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.near_me_rounded, color: c.brandDeep),
                  const SizedBox(width: DymTokenSpace.s2),
                  Expanded(
                    child: Text(
                      l10n.homeElsewhereTitle(city),
                      style: t.title.copyWith(fontSize: 18),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.chatDismiss,
                    onPressed: onDismiss,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              DymButton(
                label: l10n.homeElsewhereAction(city),
                icon: Icons.storefront_rounded,
                onPressed: () => unawaited(onMove()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
