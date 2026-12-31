import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/catalog/catalog_service.dart';
import 'package:dym_vendor/features/catalog/products/products_viewmodel.dart';
import 'package:dym_vendor/features/store/widgets/store_widgets.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'product_card.dart';

/// Écran 24 : « Mes produits ».
class ProductsView extends StackedView<ProductsViewModel> {
  const new({
    required this.service,
    required this.onEdit,
    required this.onCategories,
    super.key,
    this.onImport,
    this.offline,
    this.onLowStock,
    this.onEndOfMarket,
    this.onHaggling,
  });

  /// Alerte de stock bas (spec 021) ; nul : masqué.
  final VoidCallback? onLowStock;

  /// Prix de fin de marché (spec 048) ; nul : masqué.
  final VoidCallback? onEndOfMarket;

  /// Marchandage (spec 050) ; nul : masqué.
  final VoidCallback? onHaggling;

  final CatalogService service;
  final Future<void> Function(Product? product) onEdit;
  final Future<void> Function() onCategories;

  /// Import en masse (spec 081) ; au retour, le catalogue est relu.
  final Future<void> Function()? onImport;

  /// File hors ligne (spec 107) ; nulle : échec affiché sans réseau.
  final OfflineQueue? offline;

  @override
  ProductsViewModel viewModelBuilder(BuildContext context) => ProductsViewModel(
    service: service,
    onEdit: onEdit,
    onCategories: onCategories,
    onImport: onImport,
    offline: offline,
  );

  @override
  void onViewModelReady(ProductsViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    ProductsViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    if (!viewModel.ready) {
      return SafeArea(
        child: viewModel.loadFailure == null
            ? Center(
                child: Semantics(
                  label: l10n.startupPreparing,
                  child: CircularProgressIndicator(color: c.brand),
                ),
              )
            : DymStateView(
                kind: viewModel.offline
                    ? DymStateKind.offline
                    : DymStateKind.error,
                title: viewModel.offline
                    ? l10n.errorOffline
                    : l10n.errorGeneric,
                message: l10n.errorLoadMessage,
                actionLabel: l10n.retry,
                onAction: viewModel.load,
              ),
      );
    }
    // Les outils du catalogue, nommés, dans un seul menu.
    final menu = PopupMenuButton<VoidCallback>(
      tooltip: l10n.catalogMenu,
      icon: Icon(Icons.more_vert_rounded, color: c.textPrimary),
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        for (final (icon, label, run) in [
          (
            Icons.sell_outlined,
            l10n.categoriesTitle,
            viewModel.manageCategories,
          ),
          if (onLowStock case final low?)
            (Icons.notifications_outlined, l10n.lowStockTitle, low),
          if (onEndOfMarket case final eom?)
            (Icons.local_offer_outlined, l10n.eomTitle, eom),
          if (onHaggling case final haggling?)
            (Icons.handshake_outlined, l10n.hagglingTitle, haggling),
          if (viewModel.canImport)
            (
              Icons.upload_file_outlined,
              l10n.importTitle,
              viewModel.importProducts,
            ),
        ])
          PopupMenuItem<VoidCallback>(
            value: run,
            child: Row(
              children: [
                Icon(icon, color: c.textPrimary),
                const SizedBox(width: DymTokenSpace.s3),
                Flexible(child: Text(label)),
              ],
            ),
          ),
      ],
    );
    final add = DymContentWidth.form(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          DymLayout.gutter(context),
          4,
          DymLayout.gutter(context),
          12,
        ),
        child: DymButton(
          label: l10n.productsAdd,
          icon: Icons.add_rounded,
          onPressed: viewModel.add,
        ),
      ),
    );
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: viewModel.isEmpty && !viewModel.showArchived
                ? _Header(
                    viewModel: viewModel,
                    menu: menu,
                    child: DymStateView(
                      kind: DymStateKind.empty,
                      title: l10n.productsEmpty,
                      message: l10n.productsEmptyHint,
                    ),
                  )
                : _List(viewModel: viewModel, menu: menu),
          ),
          add,
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const new({required this.viewModel, required this.menu, this.child});

  final Widget menu;

  final ProductsViewModel viewModel;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final header = Padding(
      padding: EdgeInsets.symmetric(horizontal: DymLayout.gutter(context)),
      child: DymContentWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: DymTokenSpace.s4),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(l10n.navCatalog, style: t.display),
                  ),
                ),
                menu,
              ],
            ),
          ],
        ),
      ),
    );
    if (child == null) return header;
    return Column(
      children: [
        header,
        Expanded(child: child!),
      ],
    );
  }
}

class _List extends StatelessWidget {
  const new({required this.viewModel, required this.menu});

  final Widget menu;

  final ProductsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final products = viewModel.visible;
    return LayoutBuilder(
      builder: (context, box) {
        final gutter = DymLayout.gutter(context);
        final inset = DymLayout.sideInset(box.maxWidth, gutter: gutter);
        const spacing = DymTokenSpace.s3;
        final inner = box.maxWidth - inset * 2;
        final columns = DymLayout.columns(
          inner,
          minTileWidth: 360,
          spacing: spacing,
          max: 2,
        );
        final width = (inner - spacing * (columns - 1)) / columns;
        return ListView(
          padding: const EdgeInsets.only(bottom: DymTokenSpace.s4),
          children: [
            _Header(viewModel: viewModel, menu: menu),
            const SizedBox(height: DymTokenSpace.s3),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: Row(
                spacing: DymTokenSpace.s2,
                children: [
                  DymFilterChip(
                    label: l10n.productsAll,
                    selected:
                        viewModel.filter == null && !viewModel.showArchived,
                    onTap: () => viewModel.selectFilter(null),
                  ),
                  for (final category in viewModel.categories)
                    DymFilterChip(
                      label: category.name,
                      selected: viewModel.filter == category.id,
                      onTap: () => viewModel.selectFilter(category.id),
                    ),
                  if (viewModel.hasArchived)
                    DymFilterChip(
                      label: l10n.productsArchived,
                      selected: viewModel.showArchived,
                      onTap: viewModel.selectArchived,
                    ),
                ],
              ),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StoreErrorBanner(failure: viewModel.actionFailure),
                  if (viewModel.offlineCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
                      child: Row(
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 18,
                            color: c.textSecondary,
                          ),
                          const SizedBox(width: DymTokenSpace.s2),
                          Expanded(
                            child: Text(
                              l10n.catalogOfflinePending(
                                viewModel.offlineCount,
                              ),
                              style: context.dym.text.label.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  // Rupture en un geste (planche 04) : lignes à filets.
                  Wrap(
                    spacing: spacing,
                    children: [
                      for (final (i, product) in products.indexed)
                        SizedBox(
                          width: width,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: i < columns
                                  ? null
                                  : Border(top: BorderSide(color: c.hairline)),
                            ),
                            child: _ProductCard(
                              viewModel: viewModel,
                              product: product,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
