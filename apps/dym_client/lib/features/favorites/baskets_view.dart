import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/cart/widgets/product_photos.dart';
import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/favorites/favorites_service.dart';
import 'package:dym_client/features/shopping/shopping_create_sheet.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Erreurs des paniers enregistrés.
enum BasketError { empty, tooMany, name, offline, generic }

BasketError basketErrorOf(Failure failure) => switch (failure) {
  NetworkFailure() => BasketError.offline,
  ValidationFailure(message: 'cart_empty') => BasketError.empty,
  ValidationFailure(message: 'too_many_baskets' || 'too_many_items') =>
    BasketError.tooMany,
  ValidationFailure(message: 'invalid_name') => BasketError.name,
  _ => BasketError.generic,
};

String basketErrorLabel(DymLocalizations l10n, BasketError error) =>
    switch (error) {
      BasketError.empty => l10n.basketErrorEmpty,
      BasketError.tooMany => l10n.basketErrorTooMany,
      BasketError.name => l10n.basketErrorName,
      BasketError.offline => l10n.errorOffline,
      BasketError.generic => l10n.errorGeneric,
    };

class BasketsViewModel extends BaseViewModel {
  new({required this.service, required this.discovery});

  final FavoritesService service;
  final DiscoveryService discovery;
  List<SavedBasket> baskets = const [];
  CountryConfig? config;
  bool ready = false;
  Failure? failure;

  /// Panier en cours d'action.
  String? acting;
  BasketError? problem;

  /// Articles non ajoutés à la dernière remise au panier.
  List<String> skipped = const [];

  Future<void> load() async {
    failure = null;
    setBusy(true);
    config = (await discovery.countryConfig()).valueOrNull;
    switch (await service.baskets()) {
      case Ok(:final value):
        baskets = value;
        ready = true;
      case Err(failure: final f):
        failure = f;
    }
    setBusy(false);
  }

  String? money(int minor) => moneyOf(config, minor)?.format();

  /// `true` : au moins un article est au panier.
  Future<bool> toCart(SavedBasket basket) async {
    if (acting != null) return false;
    acting = basket.id;
    problem = null;
    skipped = const [];
    notifyListeners();
    final result = await service.toCart(basket.id);
    acting = null;
    var ok = false;
    switch (result) {
      case Ok(:final value):
        skipped = value.skipped;
        ok = value.added > 0;
      case Err(failure: final f):
        problem = basketErrorOf(f);
    }
    notifyListeners();
    return ok;
  }

  Future<void> rename(SavedBasket basket, String name) async {
    if (name.trim().isEmpty) return;
    problem = null;
    switch (await service.rename(basket.id, name)) {
      case Ok(:final value):
        baskets = [
          for (final b in baskets)
            if (b.id == basket.id) value else b,
        ];
      case Err(failure: final f):
        problem = basketErrorOf(f);
    }
    notifyListeners();
  }

  Future<void> delete(SavedBasket basket) async {
    problem = null;
    switch (await service.delete(basket.id)) {
      case Ok():
        baskets = [
          for (final b in baskets)
            if (b.id != basket.id) b,
        ];
      case Err(failure: final f):
        problem = basketErrorOf(f);
    }
    notifyListeners();
  }
}

/// Section « Paniers gardés » de « Mes courses » : chaque panier avec les
/// photos de ses produits, remis au panier d'un geste. Rien sans panier.
class BasketsView extends StackedView<BasketsViewModel> {
  const new({
    required this.service,
    required this.discovery,
    required this.onAdded,
    super.key,
  });

  final FavoritesService service;
  final DiscoveryService discovery;

  /// Articles au panier : ouvrir le panier.
  final VoidCallback onAdded;

  @override
  BasketsViewModel viewModelBuilder(BuildContext context) =>
      BasketsViewModel(service: service, discovery: discovery);

  @override
  void onViewModelReady(BasketsViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, BasketsViewModel vm, Widget? child) {
    if (!vm.ready || vm.baskets.isEmpty) return const SizedBox.shrink();
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: Text(l10n.basketsTitle, style: context.dym.text.title),
        ),
        if (vm.problem case final p?)
          CartIssue(label: basketErrorLabel(l10n, p)),
        if (vm.skipped.isNotEmpty)
          CartIssue(
            label: l10n.basketSkipped(vm.skipped.join(', ')),
            blocking: false,
          ),
        for (final (i, basket) in vm.baskets.indexed) ...[
          if (i > 0) Divider(height: 1, color: c.hairline),
          _row(context, vm, basket),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, BasketsViewModel vm, SavedBasket basket) {
    final l10n = DymLocalizations.of(context);
    final missing = basket.items.length - basket.availableCount;
    return ProductSetRow(
      name: basket.name,
      meta: l10n.basketMeta(
        basket.items.length,
        vm.money(basket.totalMinor) ?? '',
      ),
      note: missing > 0 ? l10n.basketUnavailable(missing) : null,
      photos: [
        for (final item in basket.items)
          if (item.photoKey case final key?) discovery.photo(key),
      ],
      total: basket.items.length,
      fallback: basket.items.map((i) => '${i.quantity} × ${i.name}').join(', '),
      actionLabel: l10n.basketToCartShort,
      loading: vm.acting == basket.id,
      onAction: vm.acting == null && basket.availableCount > 0
          ? () async {
              if (await vm.toCart(basket) && vm.skipped.isEmpty) onAdded();
            }
          : null,
      menu: PopupMenuButton<bool>(
        tooltip: l10n.basketMore(basket.name),
        onSelected: (rename) async {
          if (rename) {
            final name = await askBasketName(context, initial: basket.name);
            if (name != null) await vm.rename(basket, name);
          } else if (await confirmShoppingDelete(
            context,
            title: l10n.basketDeleteConfirm(basket.name),
            action: l10n.basketDelete,
          )) {
            await vm.delete(basket);
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: true, child: Text(l10n.basketRename)),
          PopupMenuItem(
            value: false,
            child: Text(
              l10n.basketDelete,
              style: TextStyle(color: context.dym.colors.pimentStrong),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nom d'un panier, en feuille du bas ; `null` : fermée.
Future<String?> askBasketName(BuildContext context, {String initial = ''}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _NameSheet(initial: initial),
    );

class _NameSheet extends StatefulWidget {
  const new({required this.initial});

  final String initial;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    if (_text.text.trim().isNotEmpty) Navigator.of(context).pop(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DymTextField(
            label: l10n.basketName,
            hint: l10n.basketNameHint,
            controller: _text,
            autofocus: true,
            maxLength: SavedBasket.maxNameLength,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _done(),
          ),
          const SizedBox(height: 16),
          DymButton(label: l10n.basketSaveAction, onPressed: _done),
        ],
      ),
    );
  }
}

/// « Enregistrer ce panier » depuis le panier : nom, puis message.
Future<void> saveCartAsBasket(
  BuildContext context,
  FavoritesService service,
) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final name = await askBasketName(context);
  if (name == null) return;
  final result = await service.saveCart(name);
  messenger?.showSnackBar(
    SnackBar(
      content: Text(switch (result) {
        Ok() => l10n.basketSaved,
        Err(:final failure) => basketErrorLabel(l10n, basketErrorOf(failure)),
      }),
    ),
  );
}
