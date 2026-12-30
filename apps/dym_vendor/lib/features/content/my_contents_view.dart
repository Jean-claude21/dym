import 'dart:async';

import 'package:dym_account/dym_account.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/content/content_service.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

class MyContentsViewModel extends BaseViewModel {
  new({required this.service});

  final VendorContentService service;

  List<ContentItem>? items;
  Failure? failure;

  /// Pays (devise des ventes générées).
  CountryConfig? config;

  String money(int minor) => config?.money(minor).format() ?? '';

  /// Miniature choisie (spec 103) : 0 = image par défaut.
  Future<void> chooseCover(ContentItem content, int frame) async {
    final result = await service.setCover(
      content.id,
      frame == 0 ? null : frame,
    );
    if (result case Ok(:final value)) {
      ContentItem merge(ContentItem c) => c.id != value.id
          ? c
          : c.copyWith(
              coverFrame: value.coverFrame,
              clearCover: value.coverFrame == null,
            );
      items = (items ?? const <ContentItem>[]).map(merge).toList();
      notifyListeners();
    }
  }

  /// Taux d'affiliation ; null : non chargé (réglage masqué).
  AffiliateRate? rate;
  bool savingRate = false;

  /// Choix proposés : minimum du pays, puis paliers jusqu'à 30 %.
  List<int> get rateChoices {
    final min = rate?.minRateBps;
    if (min == null) return const [];
    return {
      for (final step in const [0, 200, 500, 1000])
        if (min + step <= 3000) min + step,
    }.toList();
  }

  Future<void> chooseRate(int bps) async {
    final current = rate;
    if (current == null || savingRate || bps == current.effectiveBps) return;
    savingRate = true;
    notifyListeners();
    final result = await service.setAffiliateRate(
      bps == current.minRateBps ? null : bps,
    );
    if (result case Ok(:final value)) rate = value;
    savingRate = false;
    notifyListeners();
  }

  /// Produit au taux propre, en cours de réglage.
  Product? rateProduct;
  AffiliateRate? productRate;
  List<Product> catalog = const [];

  Future<void> pickRateProduct(Product product) async {
    rateProduct = product;
    productRate = null;
    notifyListeners();
    productRate = (await service.affiliateRate(productId: product.id))
        .valueOrNull;
    notifyListeners();
  }

  /// Taux du produit ; null : comme la boutique.
  Future<void> chooseProductRate(int? bps) async {
    final product = rateProduct;
    final current = productRate;
    if (product == null || current == null || savingRate) return;
    if (bps == current.rateBps) return;
    savingRate = true;
    notifyListeners();
    final result = await service.setAffiliateRate(bps, productId: product.id);
    if (result case Ok(:final value)) productRate = value;
    savingRate = false;
    notifyListeners();
  }

  Future<void> load() async {
    failure = null;
    config ??= (await service.countryConfig()).valueOrNull;
    rate ??= (await service.affiliateRate()).valueOrNull;
    if (rate != null && catalog.isEmpty) {
      catalog = (await service.products()).valueOrNull ?? const [];
    }
    switch (await service.mine()) {
      case Ok(:final value):
        items = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  Future<void> archive(ContentItem content) async {
    if ((await service.archive(content.id)).isOk) await load();
  }

  Future<void> delete(ContentItem content) async {
    if ((await service.delete(content.id)).isOk) await load();
  }
}

/// Mes contenus : statistiques (V-CONT-05), archiver, supprimer (V-CONT-06).
class MyContentsView extends StackedView<MyContentsViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onPublish,
    super.key,
  });

  final VendorContentService service;
  final VoidCallback onBack;

  /// Ouvre la publication ; la liste est relue au retour.
  final Future<void> Function() onPublish;

  @override
  MyContentsViewModel viewModelBuilder(BuildContext context) =>
      MyContentsViewModel(service: service);

  @override
  void onViewModelReady(MyContentsViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(
    BuildContext context,
    MyContentsViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final items = vm.items;
    return Scaffold(
      backgroundColor: c.background,
      appBar: DymPageAppBar(
        title: l10n.contentMine,
        onBack: onBack,
        backLabel: l10n.authBack,
      ),
      bottomNavigationBar: DymBottomAction(
        label: l10n.contentPublishTitle,
        icon: Icons.add_rounded,
        onPressed: () async {
          await onPublish();
          await vm.load();
        },
      ),
      body: SafeArea(
        child: DymContentWidth(
          child: items == null
              ? Center(
                  child: vm.failure == null
                      ? const CircularProgressIndicator()
                      : TextButton(onPressed: vm.load, child: Text(l10n.retry)),
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(
                    DymLayout.gutter(context),
                    DymTokenSpace.s2,
                    DymLayout.gutter(context),
                    DymTokenSpace.s4,
                  ),
                  children: [
                    if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(DymTokenSpace.s5),
                        child: Text(
                          l10n.contentNone,
                          textAlign: TextAlign.center,
                          style: t.body.copyWith(color: c.textSecondary),
                        ),
                      ),
                    for (final (i, item) in items.indexed) ...[
                      if (i > 0) Divider(height: 1, color: c.hairline),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: 72,
                        leading: _Thumb(item: item, service: service),
                        title: Text(
                          [
                            if (item.kind == ContentKind.story)
                              l10n.contentStory
                            else
                              l10n.contentVideo,
                            if (item.status == 'archived') l10n.contentArchived,
                          ].join(' · '),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.contentStats(
                                item.viewCount,
                                item.clickCount,
                                item.likeCount,
                              ),
                            ),
                            ContentStatsLine(item: item, money: vm.money),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          tooltip: l10n.contentActions,
                          onSelected: (action) async {
                            switch (action) {
                              case 'archive':
                                await vm.archive(item);
                              case 'cover':
                                final frame = await showCoverPicker(
                                  context,
                                  item,
                                );
                                if (frame != null) {
                                  await vm.chooseCover(item, frame);
                                }
                              default:
                                await vm.delete(item);
                            }
                          },
                          itemBuilder: (_) => [
                            if (item.isVideo)
                              PopupMenuItem(
                                value: 'cover',
                                child: Text(l10n.contentCoverChoose),
                              ),
                            if (item.status == 'published')
                              PopupMenuItem(
                                value: 'archive',
                                child: Text(l10n.contentArchive),
                              ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(l10n.contentDelete),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Le réglage vient après ce qui vit.
                    if (vm.rate case final rate?) ...[
                      const SizedBox(height: DymTokenSpace.s4),
                      DymMenuGroup(
                        children: [
                          DymMenuRow(
                            icon: Icons.percent_rounded,
                            label: l10n.affiliateRateTitle,
                            value: _percent(l10n, rate.effectiveBps),
                            onTap: () => unawaited(
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                showDragHandle: true,
                                builder: (_) => _RateSheet(vm: vm),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Points de base en pourcentage lisible (250 → « 2,5 % »), affichage seul.
String _percent(DymLocalizations l10n, int bps) =>
    l10n.affiliatePercent(bps / 100);

/// Vignette d'un contenu : affiche de la vidéo, photo ou texte.
class _Thumb extends StatelessWidget {
  const new({required this.item, required this.service});

  final ContentItem item;
  final VendorContentService service;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final image = switch (item.posterUrl) {
      final poster? when item.isVideo => NetworkImage(poster) as ImageProvider,
      _ =>
        item.mediaKey == null || item.isVideo
            ? null
            : service.photo(item.mediaKey!),
    };
    final placeholder = Center(
      child: item.isText
          ? Text('Aa', style: context.dym.text.title)
          : Icon(
              item.isVideo ? Icons.play_arrow_rounded : Icons.image_outlined,
              color: c.brandDeep,
            ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(DymTokenRadius.tile),
      child: ColoredBox(
        color: c.muted,
        child: SizedBox(
          width: 52,
          height: 64,
          child: image == null
              ? placeholder
              : Image(
                  image: image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => placeholder,
                ),
        ),
      ),
    );
  }
}

/// Commission des créatrices : la boutique, puis un produit au besoin.
class _RateSheet extends StatelessWidget {
  const new({required this.vm});

  final MyContentsViewModel vm;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: vm,
    builder: (context, _) {
      final c = context.dym.colors;
      final t = context.dym.text;
      final l10n = DymLocalizations.of(context);
      final rate = vm.rate!;
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            DymLayout.gutter(context),
            0,
            DymLayout.gutter(context),
            DymTokenSpace.s5,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.affiliateRateTitle, style: t.title),
              const SizedBox(height: DymTokenSpace.s1),
              Text(
                l10n.affiliateRateHint(_percent(l10n, rate.minRateBps)),
                style: t.label.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: DymTokenSpace.s2),
              Wrap(
                spacing: DymTokenSpace.s2,
                runSpacing: DymTokenSpace.s2,
                children: [
                  for (final bps in vm.rateChoices)
                    ChoiceChip(
                      label: Text(_percent(l10n, bps)),
                      selected: bps == rate.effectiveBps,
                      onSelected: vm.savingRate
                          ? null
                          : (_) => vm.chooseRate(bps),
                    ),
                ],
              ),
              if (vm.catalog.isNotEmpty) ...[
                const SizedBox(height: DymTokenSpace.s2),
                PopupMenuButton<Product>(
                  tooltip: l10n.affiliateProductRate,
                  onSelected: vm.pickRateProduct,
                  itemBuilder: (_) => [
                    for (final p in vm.catalog)
                      PopupMenuItem(value: p, child: Text(p.name)),
                  ],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        Icon(Icons.sell_rounded, color: c.brandDeep),
                        const SizedBox(width: DymTokenSpace.s2),
                        Expanded(
                          child: Text(
                            vm.rateProduct?.name ?? l10n.affiliateProductRate,
                            style: t.body,
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down_rounded),
                      ],
                    ),
                  ),
                ),
                if (vm.productRate case final pr?)
                  Wrap(
                    spacing: DymTokenSpace.s2,
                    runSpacing: DymTokenSpace.s2,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.affiliateLikeStore),
                        selected: pr.rateBps == null,
                        onSelected: vm.savingRate
                            ? null
                            : (_) => vm.chooseProductRate(null),
                      ),
                      for (final bps in vm.rateChoices)
                        ChoiceChip(
                          label: Text(_percent(l10n, bps)),
                          selected: bps == pr.rateBps,
                          onSelected: vm.savingRate
                              ? null
                              : (_) => vm.chooseProductRate(bps),
                        ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
