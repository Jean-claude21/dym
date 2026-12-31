part of 'feed_view.dart';

class _ContentPage extends StatelessWidget {
  const new({
    required this.vm,
    required this.content,
    required this.active,
    required this.videoBuilder,
    this.onOpenStore,
  });

  final FeedViewModel vm;
  final ContentItem content;
  final bool active;
  final VideoBuilder videoBuilder;
  final ValueChanged<String>? onOpenStore;

  Future<void> _openProducts(BuildContext context) async {
    final recipe = await showVideoProducts(
      context,
      service: vm.service,
      content: content,
      config: vm.config,
      onAdd: (p) => vm.add(content, p),
    );
    if (recipe && context.mounted) await _openRecipe(context);
  }

  Future<void> _openRecipe(BuildContext context) async {
    final count = await showRecipeSheet(
      context,
      service: vm.service,
      content: content,
      config: vm.config,
    );
    vm.recipeAdded(count);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final service = vm.service;
    final products = content.products;
    final store = content.store;
    final author = content.author;
    final name = store?.name ?? author?.displayName;
    final storeOrigin = store == null
        ? null
        : originLabel(vm.config, store.origin, locale);
    final white = t.body.copyWith(color: Colors.white, shadows: _shadow);
    String countOr(int count, String label) =>
        count > 0 ? compactCount(count, locale) : label;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (content.isVideo) ...[
          // Miniature tout de suite, sous la vidéo qui se prépare (spec 103).
          if (contentPoster(content, service) case final poster?)
            Image(
              image: poster,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          if (identical(videoBuilder, networkVideo))
            _NetworkVideo(
              key: ValueKey('video-${content.id}'),
              url: videoSource(content, service, dataSaver: dataSaverOn()),
              fallback: switch (content.streamUrl) {
                final hls? => Uri.parse(hls),
                _ => null,
              },
              cacheFile: dataSaverOn(),
              active: active,
              onWatched: (ms, {required completed}) =>
                  service.watched(content, ms: ms, completed: completed),
            )
          else
            videoBuilder(
              context,
              videoSource(content, service, dataSaver: false),
              active: active,
            ),
        ] else
          Image(
            image: service.photo(content.mediaKey!),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => ColoredBox(color: c.brandDeep),
          ),
        Positioned(
          left: DymTokenSpace.s3,
          right: DymTokenSpace.s2,
          bottom: DymTokenSpace.s3,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Autrice, mention, légende.
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (name != null)
                            InkWell(
                              // Créatrice : son profil public (spec 101).
                              onTap: store == null
                                  ? (author == null
                                        ? null
                                        : () => openContentProfile(
                                            context,
                                            service,
                                            'creator',
                                            author.id,
                                          ))
                                  : onOpenStore == null
                                  ? null
                                  : () => onOpenStore!(store.id),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: name,
                                      style: white.copyWith(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (store == null)
                                      TextSpan(
                                        text: ' · ${l10n.feedCreator}',
                                        style: white,
                                      )
                                    else if (originOf(store.origin) != null)
                                      TextSpan(
                                        text: ' · $storeOrigin',
                                        style: white,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          if (content.hasRecipe && author != null) ...[
                            const SizedBox(height: 4),
                            // Transparence (spec 039) : l'autrice touche une
                            // commission sur ces achats.
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                l10n.paidContent,
                                style: t.label.copyWith(
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                          if (content.caption case final caption?) ...[
                            const SizedBox(height: 4),
                            Text(
                              caption,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: white,
                            ),
                          ],
                          if (content.category case final cat?)
                            Text(
                              '# ${cat.label.resolve(locale)}',
                              style: white.copyWith(fontSize: 14),
                            ),
                          if (content.sourceUrl != null)
                            TextButton.icon(
                              onPressed: () => service.openSource(content),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(48, 40),
                              ),
                              icon: const Icon(Icons.open_in_new_rounded),
                              label: Text(l10n.tiktokSeeOriginal),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: DymTokenSpace.s2),
                    // Actions : abonnement, j'aime, commentaires, partage,
                    // signalement.
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (name != null)
                          _FollowAvatar(
                            initial: name.characters.first,
                            followed: content.followed,
                            label: content.followed
                                ? l10n.feedFollowingOne
                                : l10n.feedFollow,
                            onTap: () => vm.toggleFollow(content),
                          ),
                        // Libellé écrit tant que le compteur est à 0.
                        _SideAction(
                          icon: content.liked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: content.liked ? c.piment : Colors.white,
                          label: countOr(content.likeCount, l10n.feedLike),
                          tooltip: l10n.feedLike,
                          onTap: () => vm.toggleLike(content),
                        ),
                        _SideAction(
                          icon: content.saved
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          color: content.saved ? c.plantain : Colors.white,
                          label: countOr(content.saveCount, l10n.feedSaveShort),
                          tooltip: l10n.feedSave,
                          onTap: () => vm.toggleSave(content),
                        ),
                        if (content.hasRecipe)
                          _SideAction(
                            icon: content.cooked
                                ? Icons.restaurant_rounded
                                : Icons.restaurant_menu_rounded,
                            color: content.cooked ? c.plantain : Colors.white,
                            label: countOr(
                              content.cookCount,
                              l10n.feedCookedShort,
                            ),
                            tooltip: l10n.feedCooked,
                            onTap: () => _cooked(context, vm, content),
                          ),
                        _SideAction(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: countOr(
                            content.commentCount,
                            l10n.feedCommentShort,
                          ),
                          tooltip: l10n.feedComments,
                          onTap: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            showDragHandle: true,
                            builder: (_) => CommentsSheet(
                              service: service,
                              content: content,
                              onCount: (n) => vm.commentsChanged(content, n),
                            ),
                          ),
                        ),
                        _SideAction(
                          icon: Icons.reply_rounded,
                          mirror: true,
                          label: l10n.shareAction,
                          tooltip: l10n.shareAction,
                          onTap: () => shareContent(context, vm.share, content),
                        ),
                        _SideAction(
                          icon: Icons.flag_outlined,
                          label: l10n.reportAction,
                          tooltip: l10n.reportAction,
                          onTap: () async {
                            final reason = await showReportSheet(context);
                            if (reason != null) {
                              await vm.report(content, reason);
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                // Recette : « Tout pour la recette » tout de suite (maquette
                // m6, revue C1) ; les produits un par un dans « N ».
                // Seulement une vraie recette (des ingrédients) : une vidéo de
                // produits garde ses vignettes.
                if (content.ingredients.isNotEmpty) ...[
                  const SizedBox(height: DymTokenSpace.s3),
                  Row(
                    children: [
                      Expanded(
                        child: DymButton(
                          label: l10n.recipeAllForIt,
                          icon: Icons.shopping_basket_outlined,
                          onPressed: () => _openRecipe(context),
                        ),
                      ),
                      if (products.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        SizedBox(
                          height: DymTokenSize.touchMin,
                          child: _MorePill(
                            label: '${products.length}',
                            icon: Icons.inventory_2_outlined,
                            tooltip: l10n.feedInThisVideo,
                            onTap: () => _openProducts(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ]
                // Produits de la vidéo : deux vignettes, « +N ».
                else if (products.isNotEmpty) ...[
                  const SizedBox(height: DymTokenSpace.s3),
                  SizedBox(
                    // Deux lignes de texte : la hauteur suit le texte agrandi.
                    height:
                        56 *
                        MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.5),
                    child: Row(
                      children: [
                        for (final p in products.take(2))
                          Flexible(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _ProductPill(
                                product: p,
                                image: switch (p.photoKey) {
                                  final key? => service.photo(key),
                                  null => null,
                                },
                                price: moneyOf(
                                  vm.config,
                                  p.minPriceMinor ?? p.priceMinor,
                                ),
                                onTap: () => _openProducts(context),
                              ),
                            ),
                          ),
                        if (products.length > 2)
                          _MorePill(
                            label: '+${products.length - 2}',
                            tooltip: l10n.feedInThisVideo,
                            onTap: () => _openProducts(context),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Avatar de l'autrice ou de la boutique, « + » vert pour s'abonner.
class _FollowAvatar extends StatelessWidget {
  const new({
    required this.initial,
    required this.followed,
    required this.label,
    required this.onTap,
  });

  final String initial;
  final bool followed;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 56,
          height: 64,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.tintVertTendre,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  initial.toUpperCase(),
                  style: context.dym.text.title.copyWith(color: c.brandDeep),
                ),
              ),
              Positioned(
                bottom: 4,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: followed ? Colors.white : c.brand,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    followed ? Icons.check_rounded : Icons.add_rounded,
                    size: 16,
                    color: followed ? c.brand : c.onBrand,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
