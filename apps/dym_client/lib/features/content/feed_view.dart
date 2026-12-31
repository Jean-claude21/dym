import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/content/content_service.dart';
import 'package:dym_client/features/content/data_saver.dart';
import 'package:dym_client/features/content/recipe_sheets.dart';
import 'package:dym_client/features/content/report_sheet.dart';
import 'package:dym_client/features/content/share_content.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:stacked/stacked.dart';
import 'package:video_player/video_player.dart';

part 'comments_sheet.dart';
part 'content_profile_view.dart';
part 'feed_actions.dart';
part 'feed_chrome.dart';
part 'feed_page.dart';
part 'feed_viewmodel.dart';

/// Écran 74.
class FeedView extends StackedView<FeedViewModel> {
  const new({
    required this.service,
    super.key,
    this.productId,
    this.onBack,
    this.onOpenStore,
    this.videoBuilder = networkVideo,
    this.sections,
  });

  /// Onglets de la Cuisine (Composer · Vidéos · Recettes, maquette m6) à la
  /// place de « Pour toi · Abonnements · Près de moi », qui passent en puces.
  final Widget? sections;

  final ContentService service;
  final String? productId;

  /// Présent quand le fil est ouvert depuis une fiche produit.
  final VoidCallback? onBack;
  final ValueChanged<String>? onOpenStore;
  final VideoBuilder videoBuilder;

  @override
  FeedViewModel viewModelBuilder(BuildContext context) =>
      FeedViewModel(service: service, productId: productId);

  @override
  void onViewModelReady(FeedViewModel viewModel) => unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, FeedViewModel viewModel, Widget? child) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final items = vm.items;
    final Widget body;
    if (items == null && vm.failure != null) {
      // Sur fond noir : message lisible, hors ligne dit en clair (revue C7).
      body = _FeedFailure(failure: vm.failure!, onRetry: vm.load);
    } else if (items == null) {
      body = DiscoveryState(failure: vm.failure, onRetry: vm.load);
    } else if (items.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(DymTokenSpace.s5),
          child: Text(
            vm.following ? l10n.feedEmptyFollowing : l10n.feedEmpty,
            textAlign: TextAlign.center,
            style: context.dym.text.body.copyWith(color: Colors.white),
          ),
        ),
      );
    } else if (vm.grid) {
      body = SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 104),
          child: GridView.builder(
            padding: const EdgeInsets.all(DymTokenSpace.s1),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              childAspectRatio: 9 / 14,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemCount: items.length,
            itemBuilder: (context, i) => _GridTile(
              content: items[i],
              service: service,
              onTap: () => vm.openFromGrid(i),
            ),
          ),
        ),
      );
    } else {
      body = PageView.builder(
        key: ValueKey('feed-${vm.pageEpoch}'),
        controller: PageController(initialPage: vm.index),
        scrollDirection: Axis.vertical,
        // La vidéo suivante se prépare d'avance, sauf en économie de données.
        allowImplicitScrolling: !dataSaverOn(),
        itemCount: items.length,
        onPageChanged: vm.onPage,
        itemBuilder: (context, i) => _ContentPage(
          vm: vm,
          content: items[i],
          active: i == vm.index,
          videoBuilder: videoBuilder,
          onOpenStore: onOpenStore,
        ),
      );
    }
    final c = context.dym.colors;
    final t = context.dym.text;
    final locale = Localizations.localeOf(context).languageCode;
    final cart = CartScope.maybeOf(context);
    final addedText = switch ((vm.added, vm.addedCount)) {
      (final String name, _) => l10n.feedAdded(name),
      (_, final int n) when n > 0 => l10n.recipeAddedLines(n),
      _ => null,
    };
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: body),
          // Haut : Pour toi · Abonnements, grille ; catégories en puces.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (onBack case final back?)
                          IconButton(
                            tooltip: l10n.authBack,
                            onPressed: back,
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                              shadows: _shadow,
                            ),
                          )
                        else
                          const SizedBox(width: DymTokenSpace.s2),
                        if (productId == null && sections != null) ...[
                          // Composer · Vidéos · Recettes au centre (m6).
                          const SizedBox(width: 40),
                          Expanded(child: Center(child: sections)),
                          _GridToggle(vm: vm),
                        ] else if (productId == null) ...[
                          // Onglets défilables : trois onglets tiennent sur
                          // un petit téléphone, texte agrandi compris.
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final (i, (following, near, label)) in [
                                    (false, false, l10n.feedForYou),
                                    (true, false, l10n.feedFollowing),
                                    (false, true, l10n.feedNear),
                                  ].indexed) ...[
                                    if (i > 0) const _Dot(),
                                    _Tab(
                                      label: label,
                                      selected:
                                          vm.following == following &&
                                          vm.near == near,
                                      onTap: () => vm.selectTab(
                                        following: following,
                                        near: near,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          // « Mes recettes » (spec 101).
                          IconButton(
                            tooltip: l10n.savedRecipesTitle,
                            onPressed: () => Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) => SavedRecipesView(
                                  service: vm.service,
                                  onSeeVideos: () =>
                                      Navigator.of(context).pop(),
                                ),
                              ),
                            ),
                            icon: const Icon(
                              Icons.bookmarks_outlined,
                              color: Colors.white,
                              shadows: _shadow,
                            ),
                          ),
                          _GridToggle(vm: vm),
                        ],
                      ],
                    ),
                    // Sous les onglets : Pour toi · Abonnements · Près de
                    // moi, puis les catégories s'il y en a.
                    if (productId == null &&
                        (vm.categories.isNotEmpty || sections != null))
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(
                            horizontal: DymTokenSpace.s2,
                          ),
                          children: [
                            // Une seule puce « Pour toi ▾ » : une rangée de
                            // moins sur la vidéo (revue C5).
                            if (sections != null) _FeedFilter(vm: vm),
                            if (vm.categories.isNotEmpty) ...[
                              if (sections != null)
                                const SizedBox(width: DymTokenSpace.s2),
                              for (final (slug, label) in [
                                (null, l10n.feedAllCategories),
                                for (final cat in vm.categories)
                                  (cat.slug, cat.label.resolve(locale)),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(
                                    right: 6,
                                    top: 6,
                                    bottom: 6,
                                  ),
                                  child: _DarkChip(
                                    label: label,
                                    selected: vm.category == slug,
                                    onTap: () => vm.selectCategory(slug),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // « 5 articles ajoutés au panier · Voir » (planche 02, étape 4).
          if (addedText != null)
            Positioned(
              left: DymTokenSpace.s3,
              right: DymTokenSpace.s3,
              top: MediaQuery.paddingOf(context).top + 104,
              child: Semantics(
                liveRegion: true,
                child: Material(
                  color: c.card,
                  elevation: 2,
                  shadowColor: DymTokenShadows.floating.color,
                  borderRadius: BorderRadius.circular(DymTokenRadius.card),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_rounded, color: c.brand),
                        const SizedBox(width: DymTokenSpace.s2),
                        Expanded(
                          child: Text(
                            addedText,
                            style: t.label.copyWith(color: c.textPrimary),
                          ),
                        ),
                        if (cart != null)
                          TextButton(
                            onPressed: cart.onOpenCart,
                            child: Text(l10n.feedSeeCart),
                          )
                        else
                          const SizedBox(height: 48),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
