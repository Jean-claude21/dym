part of 'products_view.dart';

class _ProductCard extends StatelessWidget {
  const new({required this.viewModel, required this.product});

  final ProductsViewModel viewModel;
  final Product product;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final price = viewModel.price(product);
    final unit = viewModel.unitLabel(product, locale);
    final stock = product.trackedStock;
    final faded = !viewModel.available(product) || product.isArchived;
    final pending = viewModel.isPending(product.id);
    final photo = product.photoKeys.isEmpty
        ? null
        : viewModel.service.photo(product.photoKeys.first);
    final info = switch (product) {
      Product(isArchived: true) => null,
      Product(status: ProductStatus.draft) => _Badge(
        label: l10n.productDraft,
        background: c.muted,
        foreground: c.textSecondary,
      ),
      Product(isAvailable: false) => Text(
        l10n.productOutOfStock,
        style: t.label.copyWith(color: c.pimentStrong),
      ),
      _ => Text(
        product.variants.length > 1
            ? l10n.productVariantCount(product.variants.length)
            : stock == null
            ? ''
            : l10n.productStockCount(stock),
        style: t.label.copyWith(
          color: c.brandDeep,
          fontWeight: FontWeight.w500,
        ),
      ),
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => viewModel.edit(product),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
          child: Row(
            children: [
              Opacity(
                opacity: faded ? 0.55 : 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(DymTokenRadius.image),
                  child: SizedBox.square(
                    dimension: 64,
                    child: photo == null
                        ? ColoredBox(
                            color: c.tintVertTendre,
                            child: Icon(
                              Icons.photo_camera_outlined,
                              color: c.brandDeep,
                              size: 26,
                            ),
                          )
                        // Fond menthe pendant le chargement : jamais de trou.
                        : ColoredBox(
                            color: c.tintVertTendre,
                            child: Image(
                              image: photo,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.eco_outlined,
                                color: c.brandDeep,
                                size: 26,
                              ),
                            ),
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
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (product.arrivalOn case final arrival?)
                      Text(
                        l10n.productArrivalOn(
                          MaterialLocalizations.of(context)
                              .formatMediumDate(arrival),
                        ),
                        style: t.label.copyWith(color: c.brandDeep),
                      ),
                    if (price != null)
                      Text.rich(
                        TextSpan(
                          text: price.format(),
                          style: t.label.copyWith(
                            color: c.textSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                          children: [
                            if (unit != null) TextSpan(text: ' / $unit'),
                          ],
                        ),
                      ),
                    ?info,
                  ],
                ),
              ),
              const SizedBox(width: DymTokenSpace.s2),
              if (!product.isArchived)
                IconButton(
                  tooltip: product.arrivalOn == null
                      ? l10n.productArrivalSet
                      : l10n.productArrivalClear,
                  onPressed: pending
                      ? null
                      : () async {
                          if (product.arrivalOn != null) {
                            await viewModel.setArrival(product, null);
                            return;
                          }
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            helpText: l10n.productArrivalHint,
                            initialDate: now.add(const Duration(days: 1)),
                            firstDate: DateTime(now.year, now.month, now.day),
                            lastDate: now.add(const Duration(days: 30)),
                          );
                          if (picked != null) {
                            await viewModel.setArrival(product, picked);
                          }
                        },
                  icon: Icon(
                    product.arrivalOn == null
                        ? Icons.event_available_outlined
                        : Icons.event_busy_outlined,
                    color: c.textSecondary,
                  ),
                ),
              if (product.isArchived)
                TextButton(
                  onPressed: pending
                      ? null
                      : () => viewModel.archive(product, archived: false),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: Text(l10n.productRestore),
                )
              else
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      label: '${l10n.productInStock}, ${product.name}',
                      child: Switch(
                        value: viewModel.available(product),
                        activeTrackColor: c.brand,
                        onChanged: pending
                            ? null
                            : (value) => viewModel.setAvailable(
                                product,
                                available: value,
                              ),
                      ),
                    ),
                    // Libellé qui suit l'état de l'interrupteur (spec 076).
                    ExcludeSemantics(
                      child: Text(
                        viewModel.available(product)
                            ? l10n.productInStock
                            : l10n.productOutOfStockShort,
                        style: t.label.copyWith(
                          fontSize: 13,
                          color: viewModel.available(product)
                              ? c.textPrimary
                              : c.pimentStrong,
                          fontWeight: viewModel.available(product)
                              ? null
                              : FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const new({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: DymTokenSpace.s1),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(DymTokenRadius.chip),
      ),
      child: Text(
        label,
        style: context.dym.text.label.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    ),
  );
}
