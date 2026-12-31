part of 'search_view.dart';

class _Results extends StatelessWidget {
  const new({
    required this.viewModel,
    required this.onOpenProduct,
    required this.onOpenStore,
    this.header,
  });

  final SearchViewModel viewModel;
  final ValueChanged<String> onOpenProduct;
  final ValueChanged<String> onOpenStore;

  /// En-tête d'une recherche par photo (72), qui défile avec les résultats.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final results = vm.results!;
    final showProducts = vm.tab != SearchTab.stores;
    final showStores = vm.tab != SearchTab.products;
    return LayoutBuilder(
      builder: (context, box) {
        final inset = DymLayout.sideInset(
          box.maxWidth,
          gutter: DymLayout.gutter(context),
          maxWidth: DymTokenLayout.formMax,
        );
        final products = showProducts
            ? results.products
            : const <CatalogItem>[];
        final stores = showStores ? results.stores : const <PublicStore>[];
        return ListView(
          padding: EdgeInsets.fromLTRB(inset, 8, inset, 24),
          children: [
            if (header case final h?) ...[
              h,
              const SizedBox(height: DymTokenSpace.s3),
            ],
            for (final (i, item) in products.indexed) ...[
              // Les boutiques s'insèrent après le premier produit (écran 29).
              if (i == 1)
                for (final store in stores) ...[
                  _StoreResult(
                    store: store,
                    viewModel: vm,
                    onTap: () => onOpenStore(store.id),
                  ),
                  const SizedBox(height: DymTokenSpace.s3),
                ],
              _ProductResult(
                item: item,
                viewModel: vm,
                onTap: () => onOpenProduct(item.id),
              ),
              const SizedBox(height: DymTokenSpace.s3),
            ],
            if (products.length <= 1)
              for (final store in stores) ...[
                _StoreResult(
                  store: store,
                  viewModel: vm,
                  onTap: () => onOpenStore(store.id),
                ),
                const SizedBox(height: DymTokenSpace.s3),
              ],
            if (showProducts && vm.hasMore)
              DymButton(
                label: l10n.searchLoadMore,
                variant: DymButtonVariant.secondary,
                loading: vm.loadingMore,
                onPressed: vm.loadMore,
              ),
          ],
        );
      },
    );
  }
}

class _ProductResult extends StatelessWidget {
  const new({required this.item, required this.viewModel, required this.onTap});

  final CatalogItem item;
  final SearchViewModel viewModel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final config = viewModel.config;
    final price = moneyOf(config, item.displayPriceMinor);
    final unit = item.unitLabel?.resolve(locale);
    final origin = originOf(item.store.origin);
    final priceText = price == null
        ? ''
        : item.variantCount > 1
        ? l10n.productFrom(price.format())
        : price.format();
    return Opacity(
      opacity: item.available ? 1 : 0.6,
      child: Material(
        color: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
          side: BorderSide(color: c.hairline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(DymTokenRadius.card),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(DymTokenSpace.s2),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DymTokenRadius.tile),
                  child: SizedBox.square(
                    dimension: 96,
                    child: Image(
                      image: item.photoKey == null
                          ? storeFallback(item.store.origin)
                          : viewModel.service.photo(item.photoKey!),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: DymTokenSpace.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: t.title.copyWith(fontSize: 19)),
                      Wrap(
                        spacing: DymTokenSpace.s2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(item.store.name, style: t.body),
                          if (origin != null)
                            Text(
                              originLabel(config, item.store.origin, locale),
                              style: t.label.copyWith(
                                color: c.textSecondary,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                        ],
                      ),
                      if (!item.available)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: DymPromoBadge(label: l10n.productOutOfStock),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        unit == null ? priceText : '$unit · $priceText',
                        style: t.title.copyWith(
                          fontSize: 17,
                          color: c.brandDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoreResult extends StatelessWidget {
  const new({
    required this.store,
    required this.viewModel,
    required this.onTap,
  });

  final PublicStore store;
  final SearchViewModel viewModel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final locale = Localizations.localeOf(context).languageCode;
    final origin = originOf(store.origin);
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        side: BorderSide(color: c.hairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(DymTokenSpace.s3),
          child: Row(
            children: [
              DymAvatar(
                image: store.coverKey == null
                    ? storeFallback(store.origin)
                    : viewModel.service.photo(store.coverKey!),
                size: 80,
              ),
              const SizedBox(width: DymTokenSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(store.name, style: t.title.copyWith(fontSize: 20)),
                    if (origin != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          originLabel(viewModel.config, store.origin, locale),
                          style: t.label.copyWith(
                            color: c.textSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    Text(
                      storeMeta(context, store),
                      style: t.body.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
