import 'dart:async';

import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/discovery_viewmodels.dart';
import 'package:dym_client/features/discovery/map/store_map_view.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Onglet « Marché » (design « Raffiné », modèle « Vitrine ») : recherche,
/// rayons, achats groupés, boutiques du quartier en liste ou sur la carte
/// (spec 095).
class MarketView extends StackedView<DiscoveryHomeViewModel> {
  const new({
    required this.service,
    required this.onSearch,
    required this.onOpenAisle,
    required this.onOpenStore,
    super.key,
    this.onGroupBuys,
    this.floating,
  });

  /// Élément flottant en bas (mini-panier).
  final Widget? floating;

  final DiscoveryService service;
  final VoidCallback onSearch;
  final ValueChanged<String> onOpenAisle;
  final ValueChanged<String> onOpenStore;

  /// Achats groupés près de moi (spec 051) ; absent : ligne masquée.
  final VoidCallback? onGroupBuys;

  @override
  DiscoveryHomeViewModel viewModelBuilder(BuildContext context) =>
      DiscoveryHomeViewModel(service: service);

  @override
  void onViewModelReady(DiscoveryHomeViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(
    BuildContext context,
    DiscoveryHomeViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final toggle = _ViewToggle(
      map: vm.showMap,
      onChanged: (value) => vm.setShowMap(value: value),
    );
    if (!vm.ready) {
      return DymShowcasePage(
        title: l10n.navMarket,
        blocks: const [],
        status: switch (vm.failure) {
          final failure? when !vm.isBusy => DymPageError(
            title: failure is NetworkFailure
                ? l10n.errorOffline
                : l10n.errorGeneric,
            message: l10n.errorLoadMessage,
            retryLabel: l10n.retry,
            onRetry: () => unawaited(vm.load()),
            offline: failure is NetworkFailure,
          ),
          _ => DymPageLoading(label: l10n.startupPreparing),
        },
      );
    }
    if (vm.showMap) {
      return ColoredBox(
        color: c.card,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DymPageMetrics.gutter,
                  12,
                  DymPageMetrics.gutter - 8,
                  12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(l10n.navMarket, style: t.display),
                      ),
                    ),
                    toggle,
                  ],
                ),
              ),
              Expanded(
                child: StoreMapView(
                  service: vm.service,
                  config: vm.config,
                  onOpenStore: onOpenStore,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final locale = Localizations.localeOf(context).languageCode;
    final stores = [
      ...vm.result.openStores,
      ...vm.result.stores.where((s) => !s.openNow),
    ];
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return DymShowcasePage(
      title: l10n.navMarket,
      actions: [toggle],
      onRefresh: vm.load,
      floating: floating,
      header: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DymPageMetrics.gutter),
        child: DymSearchBar(
          hint: l10n.homeSearchHint,
          onTap: onSearch,
          onMic: onSearch,
          micLabel: l10n.voiceSearchAction,
        ),
      ),
      blocks: [
        if (vm.aisles.isNotEmpty)
          DymShowcaseBlock(
            title: l10n.homeAisles,
            child: LayoutBuilder(
              builder: (context, box) {
                const spacing = 12.0;
                final columns = DymLayout.columns(
                  box.maxWidth,
                  minTileWidth: 76 * scale,
                  spacing: spacing,
                  max: 8,
                  itemCount: vm.aisles.length,
                );
                final tile = (box.maxWidth - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: 16,
                  children: [
                    for (final aisle in vm.aisles)
                      SizedBox(
                        width: tile,
                        height: tile + 36 * scale.clamp(1, 1.3),
                        child: DymAisleTile(
                          image:
                              DymIllustrations.aisle(aisle.icon) ??
                              DymIllustrations.storeOpened,
                          label: aisle.label.resolve(locale),
                          tint: c.muted,
                          onTap: () => onOpenAisle(aisle.id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        if (onGroupBuys case final groups?)
          DymShowcaseBlock(child: _GroupBuysRow(onTap: groups)),
        DymShowcaseBlock(
          title: l10n.homeOpenStores,
          child: stores.isEmpty
              ? Text(
                  l10n.homeNoOpenStore,
                  style: t.body.copyWith(color: c.textSecondary),
                )
              : Column(
                  children: [
                    for (final store in stores)
                      StoreRow(
                        store: store,
                        service: vm.service,
                        config: vm.config,
                        onTap: () => onOpenStore(store.id),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Achats groupés entre voisins : carte à filet, titre et principe.
class _GroupBuysRow extends StatelessWidget {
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
              Icon(Icons.diversity_3_outlined, color: c.textPrimary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.groupBuyTitle,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      l10n.groupBuyHint,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

/// Bascule Liste / Carte : un bouton qui propose l'autre vue (icône et
/// libellé, cible de 48 dp).
class _ViewToggle extends StatelessWidget {
  const new({required this.map, required this.onChanged});

  final bool map;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return TextButton.icon(
      onPressed: () => onChanged(!map),
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.textPrimary,
      ),
      icon: Icon(map ? Icons.view_list_rounded : Icons.map_outlined, size: 20),
      label: Text(
        map ? l10n.marketViewList : l10n.marketViewMap,
        style: t.label.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
