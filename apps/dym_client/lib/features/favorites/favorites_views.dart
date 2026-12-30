import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/favorites/favorites_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

// ------------------------------------------------------------------ cœur

/// Cœur d'une boutique ou d'un produit (spec 030), sur photo.
class FavoriteButton extends StatelessWidget {
  const new({
    required this.service,
    required this.kind,
    required this.id,
    super.key,
  });

  final FavoritesService service;
  final FavoriteKind kind;
  final String id;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: service.ids,
      builder: (context, ids, _) {
        final on = ids.contains(kind, id);
        return Material(
          color: c.card,
          shape: const CircleBorder(),
          elevation: 1,
          child: IconButton(
            tooltip: on ? l10n.favoriteRemove : l10n.favoriteAdd,
            isSelected: on,
            onPressed: () async {
              final messenger = ScaffoldMessenger.maybeOf(context);
              final result = await service.toggle(kind, id);
              if (result case Err(:final failure)) {
                messenger?.showSnackBar(
                  SnackBar(
                    content: Text(
                      failure is NetworkFailure
                          ? l10n.errorOffline
                          : l10n.errorGeneric,
                    ),
                  ),
                );
              }
            },
            icon: Icon(
              on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: on ? c.pimentStrong : c.textPrimary,
            ),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ favoris

class FavoritesViewModel extends BaseViewModel {
  new({required this.service, required this.discovery});

  final FavoritesService service;
  final DiscoveryService discovery;
  Favorites favorites = const Favorites();
  CountryConfig? config;
  bool ready = false;
  Failure? failure;

  Future<void> load() async {
    failure = null;
    setBusy(true);
    config = (await discovery.countryConfig()).valueOrNull;
    switch (await service.favorites()) {
      case Ok(:final value):
        favorites = value;
        ready = true;
      case Err(failure: final f):
        failure = f;
    }
    setBusy(false);
  }
}

/// « Mes favoris » : boutiques et produits gardés d'un cœur.
class FavoritesView extends StackedView<FavoritesViewModel> {
  const new({
    required this.service,
    required this.discovery,
    required this.onBack,
    required this.onOpenStore,
    required this.onOpenProduct,
    super.key,
  });

  final FavoritesService service;
  final DiscoveryService discovery;
  final VoidCallback onBack;
  final ValueChanged<String> onOpenStore;
  final ValueChanged<String> onOpenProduct;

  @override
  FavoritesViewModel viewModelBuilder(BuildContext context) =>
      FavoritesViewModel(service: service, discovery: discovery);

  @override
  void onViewModelReady(FavoritesViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, FavoritesViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final f = vm.favorites;
    final Widget body;
    if (!vm.ready) {
      body = DiscoveryState(
        failure: vm.isBusy ? null : vm.failure,
        onRetry: vm.load,
      );
    } else if (f.isEmpty) {
      body = DymStateView(
        kind: DymStateKind.empty,
        icon: Icons.favorite_border_rounded,
        title: l10n.favoritesTitle,
        message: l10n.favoritesEmpty,
      );
    } else {
      body = RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (f.stores.isNotEmpty) ...[
              DymSectionHeader(title: l10n.favoritesStores),
              for (final (i, store) in f.stores.indexed) ...[
                if (i > 0) Divider(height: 1, color: c.hairline),
                StoreRow(
                  store: store,
                  service: discovery,
                  config: vm.config,
                  onTap: () => onOpenStore(store.id),
                ),
              ],
              const SizedBox(height: DymTokenSpace.s4),
            ],
            if (f.products.isNotEmpty) ...[
              DymSectionHeader(title: l10n.favoritesProducts),
              ProductList(
                items: f.products,
                service: discovery,
                config: vm.config,
                onOpen: onOpenProduct,
              ),
            ],
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: l10n.favoritesTitle, onBack: onBack),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
