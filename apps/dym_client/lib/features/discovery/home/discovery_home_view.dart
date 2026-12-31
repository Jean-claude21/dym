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
              onMic: onSearch,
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
        if (copilotOn) DymShowcaseBlock(child: _WhatToEat(onTap: copilot)),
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
