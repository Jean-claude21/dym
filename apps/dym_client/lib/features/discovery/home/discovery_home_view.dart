import 'dart:async';

import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/discovery_viewmodels.dart';
import 'package:dym_client/features/discovery/home/place_sheet.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'home_sections.dart';

/// Accueil de la cliente (design « Raffiné », décision 0025) : modèle
/// « Vitrine ». Bonjour et lieu de livraison, boîte de réception, recherche ;
/// puis commande en cours, stories, « Qu'est-ce qu'on mange ? », racheter,
/// produits, « À la une » et boutiques près de toi. Les rayons vivent dans
/// « Marché ».
class DiscoveryHomeView extends StackedView<DiscoveryHomeViewModel> {
  const new({
    required this.service,
    required this.onSearch,
    required this.onOpenStore,
    super.key,
    this.onVoice,
    this.firstName,
    this.onCopilot,
    this.stories,
    this.onReorder,
    this.onOpenProduct,
    this.onShoppingLists,
    this.onInbox,
    this.inboxUnread,
    this.activeOrder,
    this.floating,
    this.favorites,
    this.onFavorites,
    this.savedPlaces,
    this.onPlaceChanged,
  });

  /// Adresses enregistrées, proposées dans « On livre où ? » ; nul : visite.
  final Future<Result<List<CustomerAddress>>> Function()? savedPlaces;

  /// Lieu changé : le panier se relit.
  final VoidCallback? onPlaceChanged;

  /// Favoris de la cliente (spec 030) : rangée « Tes favoris » ; nul : rien.
  final Future<Result<Favorites>> Function()? favorites;

  /// Tous les favoris ; nul : pas de lien « Tout voir ».
  final VoidCallback? onFavorites;

  /// Prénom de la cliente (« Bonjour Awa ») ; visiteuse : « Bonjour ».
  final String? firstName;

  /// Boîte de réception (messages et notifications) ; absente : masquée.
  final VoidCallback? onInbox;

  /// Non-lus de la boîte de réception (pastille).
  final ValueListenable<int>? inboxUnread;

  /// Bandeau « Commande en cours ».
  final Widget? activeOrder;

  /// Mes courses (spec 029) ; absent : lien masqué.
  final VoidCallback? onShoppingLists;

  /// Recommander une commande livrée (spec 027) ; absent : carte masquée.
  final ValueChanged<String>? onReorder;

  /// Fiche produit, depuis les rangées du fil personnel.
  final ValueChanged<String>? onOpenProduct;

  /// Rangée des stories du quartier (spec 020), si le flag est actif.
  final Widget? stories;

  /// Copilote d'intention (spec 019), proposé si le flag est actif.
  final VoidCallback? onCopilot;

  /// Élément flottant en bas (mini-panier).
  final Widget? floating;

  final DiscoveryService service;
  final VoidCallback onSearch;

  /// Micro de la barre : écouter tout de suite ; nul : micro masqué.
  final VoidCallback? onVoice;
  final ValueChanged<String> onOpenStore;

  @override
  DiscoveryHomeViewModel viewModelBuilder(BuildContext context) =>
      DiscoveryHomeViewModel(service: service, favoritesLoader: favorites);

  @override
  void onViewModelReady(DiscoveryHomeViewModel viewModel) =>
      unawaited(viewModel.load().then((_) => viewModel.suggestOnStart()));

  @override
  Widget builder(
    BuildContext context,
    DiscoveryHomeViewModel viewModel,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final name = firstName?.trim() ?? '';
    final title = name.isEmpty
        ? l10n.homeGreetingAnon
        : l10n.homeGreeting(name);
    final inbox = onInbox;
    final actions = [
      if (inbox != null) _InboxButton(onPressed: inbox, unread: inboxUnread),
    ];
    if (!vm.ready) {
      return DymShowcasePage(
        title: title,
        actions: actions,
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
    final open = vm.result.openStores;
    final closed = vm.result.stores.where((s) => !s.openNow).toList();
    final copilot = onCopilot;
    final copilotOn =
        copilot != null && (vm.config?.isEnabled('intent_copilot') ?? false);
    final last = onReorder == null ? null : vm.feed.lastOrder;
    // Dernière commande et favoris répondent à la même question (« ce que je
    // reprends ») : une seule rangée, sans doublon.
    final again = {
      for (final item in [...?last?.items, ...vm.favorites]) item.id: item,
    }.values.toList();
    Future<void> changePlace() =>
        showPlaceSheet(context, vm, saved: savedPlaces, onDone: onPlaceChanged);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);

    Widget shelf(
      String title,
      List<CatalogItem> items,
      ValueChanged<String> go, {
      String? actionLabel,
      VoidCallback? onAction,
    }) => DymShowcaseBlock(
      title: title,
      actionLabel: actionLabel,
      onAction: onAction,
      bleed: true,
      child: DymShelf(
        height: 256 * scale,
        itemCount: items.length,
        itemBuilder: (context, i) => SizedBox(
          width: 148,
          child: ProductTile(
            item: items[i],
            service: vm.service,
            config: vm.config,
            onTap: () => go(items[i].id),
          ),
        ),
      ),
    );

    return DymShowcasePage(
      eyebrow: PlaceButton(viewModel: vm, onTap: changePlace),
      title: title,
      actions: actions,
      onRefresh: vm.load,
      floating: floating,
      header: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DymPageMetrics.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DymSearchBar(
              hint: l10n.homeSearchHint,
              onTap: onSearch,
              onMic: onVoice,
              micLabel: l10n.voiceSearchAction,
            ),
            // Ailleurs que le lieu du profil (autre ville, autre pays).
            if (vm.suggestion case final here?)
              _ElsewhereBanner(
                city: here.city ?? '',
                onMove: () =>
                    moveToPlace(context, vm, here, onDone: onPlaceChanged),
                onDismiss: vm.dismissSuggestion,
              ),
          ],
        ),
      ),
      blocks: [
        if (activeOrder case final banner?) DymShowcaseBlock(child: banner),
        if (stories case final row?) DymShowcaseBlock(bleed: true, child: row),
        // Sans boutique, rien à composer : l'action est « Changer de lieu ».
        if (copilotOn && vm.result.stores.isNotEmpty)
          DymShowcaseBlock(child: _WhatToEat(onTap: copilot)),
        // Produits de la commande disparus du catalogue : on la refait entière.
        if (last != null && (last.items.isEmpty || onOpenProduct == null))
          DymShowcaseBlock(
            title: l10n.homeRebuy,
            actionLabel: onShoppingLists == null ? null : l10n.homeMyShopping,
            onAction: onShoppingLists,
            child: _ReorderCard(
              order: last,
              onReorder: () => onReorder!(last.orderId),
            ),
          ),
        if (again.isNotEmpty && onOpenProduct != null)
          shelf(
            last == null || last.items.isEmpty
                ? l10n.homeFavorites
                : l10n.homeRebuy,
            again,
            onOpenProduct!,
            actionLabel:
                onShoppingLists == null || (last != null && last.items.isEmpty)
                ? null
                : l10n.homeMyShopping,
            onAction: onShoppingLists,
          )
        else if (onShoppingLists case final lists? when last == null)
          DymShowcaseBlock(child: _ListsRow(onTap: lists)),
        // En lignes, pas une rangée de plus : trois produits suffisent.
        if (onOpenProduct case final openProduct?
            when vm.feed.popular.isNotEmpty)
          DymShowcaseBlock(
            title: l10n.homePopular,
            child: Column(
              children: [
                for (final (i, item) in vm.feed.popular.take(3).indexed) ...[
                  if (i > 0)
                    Divider(height: 1, color: context.dym.colors.hairline),
                  ProductRow(
                    item: item,
                    service: vm.service,
                    config: vm.config,
                    showStore: true,
                    onTap: () => openProduct(item.id),
                  ),
                ],
              ],
            ),
          ),
        if (vm.result.sponsored.isNotEmpty)
          DymShowcaseBlock(
            title: l10n.homeSponsored,
            subtitle: l10n.homeSponsoredLabel,
            child: Column(
              children: [
                for (final (i, store) in vm.result.sponsored.indexed) ...[
                  if (i > 0) const SizedBox(height: 20),
                  _StoreCover(
                    store: store,
                    service: vm.service,
                    config: vm.config,
                    sponsored: true,
                    onTap: () => onOpenStore(store.id),
                  ),
                ],
              ],
            ),
          ),
        if (vm.result.stores.isEmpty)
          DymShowcaseBlock(
            child: NoStoreHere(
              viewModel: vm,
              onChange: changePlace,
              onOpenStore: onOpenStore,
            ),
          )
        else
          DymShowcaseBlock(
            title: l10n.homeOpenStores,
            child: Column(
              children: [
                // Ouvertes : grande photo, note et délai ; fermées : ligne.
                for (final (i, store) in open.indexed) ...[
                  if (i > 0) const SizedBox(height: 20),
                  _StoreCover(
                    store: store,
                    service: vm.service,
                    config: vm.config,
                    onTap: () => onOpenStore(store.id),
                  ),
                ],
                if (open.isNotEmpty && closed.isNotEmpty)
                  const SizedBox(height: 12),
                for (final store in closed)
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
