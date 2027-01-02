import 'dart:async';

import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/discovery_viewmodels.dart';
import 'package:dym_client/features/discovery/search/voice_search_view.dart';
import 'package:dym_client/features/discovery/search_ai_service.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

part 'search_filters_sheet.dart';
part 'search_results.dart';
part 'search_start.dart';

/// Écran 29 : recherche de produits et de boutiques.
class SearchView extends StackedView<SearchViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onOpenProduct,
    required this.onOpenStore,
    super.key,
    this.debounce = const Duration(milliseconds: 350),
    this.initialText = '',
    this.listen = false,
    this.ai,
    this.initialPhoto,
  });

  /// Recherche par photo lancée à l'ouverture (raccourci, galerie).
  final PhotoSource? initialPhoto;

  final DiscoveryService service;

  /// Historique, suggestions, voix et photo (spec 018).
  final SearchAiService? ai;
  final VoidCallback onBack;
  final ValueChanged<String> onOpenProduct;
  final ValueChanged<String> onOpenStore;
  final Duration debounce;

  /// Recherche lancée à l'ouverture (texte d'un rayon, d'une suggestion).
  final String initialText;

  /// Ouvre l'écoute dès l'arrivée (micro de l'accueil et du marché).
  final bool listen;

  @override
  SearchViewModel viewModelBuilder(BuildContext context) =>
      SearchViewModel(service: service, debounce: debounce, ai: ai);

  @override
  void onViewModelReady(SearchViewModel viewModel) =>
      viewModel.init(initialText: initialText, photo: initialPhoto);

  @override
  Widget builder(
    BuildContext context,
    SearchViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    if (listen && vm.takeListening()) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!await vm.ai!.aiEnabled() || !context.mounted) return;
        await _openVoice(context, vm);
      });
    }
    final results = vm.results;
    final filtersLabel = vm.activeFilters == 0
        ? l10n.searchFilters
        : l10n.searchFiltersActive(vm.activeFilters);
    final Widget body;
    if (vm.analyzingPhoto) {
      body = _Message(text: l10n.photoSearchAnalyzing, busy: true);
    } else if (vm.photoOutcome case final outcome?) {
      body = _Message(
        text: switch (outcome) {
          Err(:final failure) => voiceFailureLabel(l10n, failure),
          Ok() => l10n.photoSearchNothing,
        },
      );
    } else if (vm.tooShort) {
      body = _Start(viewModel: vm);
    } else if (vm.isBusy && results == null) {
      body = const DiscoveryState(failure: null, onRetry: _noop);
    } else if (vm.failure != null) {
      body = DiscoveryState(failure: vm.failure, onRetry: vm.submit);
    } else if (results == null || results.isEmpty) {
      body = vm.isBusy
          ? const DiscoveryState(failure: null, onRetry: _noop)
          : _Message(text: l10n.searchEmpty);
    } else {
      body = _Results(
        viewModel: vm,
        onOpenProduct: (id) {
          unawaited(vm.openedResult());
          onOpenProduct(id);
        },
        onOpenStore: onOpenStore,
        header: switch (vm.photo) {
          final photo? => _PhotoHeader(
            bytes: photo.bytes,
            query: photo.query,
            onEdit: vm.editPhotoQuery,
            onNewPhoto: () => _choosePhoto(context, vm),
          ),
          null => null,
        },
      );
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(4, 8, DymLayout.gutter(context), 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.authBack,
                    onPressed: onBack,
                    icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
                  ),
                  Expanded(
                    child: _SearchField(viewModel: vm, initial: initialText),
                  ),
                ],
              ),
            ),
            if (vm.suggestions.isNotEmpty && !vm.tooShort)
              _Suggestions(viewModel: vm),

            Container(
              alignment: Alignment.centerLeft,
              padding: EdgeInsets.symmetric(
                horizontal: DymLayout.gutter(context),
                vertical: DymTokenSpace.s2,
              ),
              child: Wrap(
                spacing: DymTokenSpace.s2,
                runSpacing: DymTokenSpace.s1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final (tab, label) in [
                    (SearchTab.all, l10n.searchTabAll),
                    (SearchTab.products, l10n.searchTabProducts),
                    (SearchTab.stores, l10n.searchTabStores),
                  ])
                    DymFilterChip(
                      label: label,
                      selected: vm.tab == tab,
                      onTap: () => vm.selectTab(tab),
                    ),
                  Semantics(
                    button: true,
                    label: filtersLabel,
                    excludeSemantics: true,
                    child: ActionChip(
                      avatar: Icon(Icons.tune_rounded, color: c.brandDeep),
                      label: Text(
                        vm.activeFilters == 0
                            ? l10n.searchFilters
                            : '${l10n.searchFilters} · ${vm.activeFilters}',
                      ),
                      onPressed: () async {
                        final applied = await showFiltersSheet(
                          context,
                          config: vm.config,
                          current: vm.filters,
                        );
                        if (applied != null) await vm.applyFilters(applied);
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (results != null && !vm.tooShort)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: DymLayout.gutter(context),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      [
                        // Trouvé malgré une faute : on le dit (spec 079).
                        if (results.fuzzy) l10n.searchFuzzy(vm.text.trim()),
                        l10n.searchResultCount(results.total),
                        _sortLabel(l10n, vm.filters.sort),
                      ].join(' · '),
                      style: t.label.copyWith(
                        color: results.fuzzy ? c.brandDeep : c.textSecondary,
                        fontWeight: results.fuzzy ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

void _noop() {}

String _sortLabel(DymLocalizations l10n, SearchSort sort) => switch (sort) {
  SearchSort.relevance => l10n.sortRelevance,
  SearchSort.priceAsc => l10n.sortPriceAsc,
  SearchSort.priceDesc => l10n.sortPriceDesc,
};
