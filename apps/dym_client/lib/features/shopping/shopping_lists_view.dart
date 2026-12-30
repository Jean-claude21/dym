import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/cart/widgets/product_photos.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/shopping/shopping_create_sheet.dart';
import 'package:dym_client/features/shopping/shopping_labels.dart';
import 'package:dym_client/features/shopping/shopping_service.dart';
import 'package:dym_client/features/shopping/shopping_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// « Mes courses » (spec 029, principes : la réponse d'abord). La prochaine
/// liste s'ouvre avec les photos de ses produits et le geste qui compose le
/// panier ; les autres listes et les paniers gardés suivent, en lignes.
class ShoppingListsView extends StackedView<ShoppingListsViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onEdit,
    required this.onOpen,
    super.key,
    this.saved,
  });

  /// Paniers gardés, sous les listes.
  final Widget? saved;

  final ShoppingService service;
  final VoidCallback onBack;

  /// Ouvre l'édition ; `true` si la liste a été enregistrée.
  final Future<bool> Function(ShoppingDraft draft) onEdit;

  /// Panier proposé pour la liste.
  final ValueChanged<ShoppingList> onOpen;

  @override
  ShoppingListsViewModel viewModelBuilder(BuildContext context) =>
      ShoppingListsViewModel(service: service);

  @override
  void onViewModelReady(ShoppingListsViewModel viewModel) =>
      unawaited(viewModel.load());

  Future<void> _edit(ShoppingListsViewModel vm, ShoppingDraft draft) async {
    if (await onEdit(draft)) await vm.load();
  }

  Future<void> _start(
    BuildContext context,
    ShoppingListsViewModel vm,
    ShoppingStart start,
  ) async {
    final l10n = DymLocalizations.of(context);
    // La feuille s'ouvre avant toute attente : le contexte est encore là.
    final described = start == ShoppingStart.describe
        ? askShoppingDescription(context)
        : null;
    final draft = switch (start) {
      ShoppingStart.blank => const ShoppingDraft(),
      ShoppingStart.habits => await vm.fromHabits(l10n.shoppingFromHabits),
      ShoppingStart.describe => switch (await described) {
        final text? => await vm.describe(text),
        null => null,
      },
    };
    if (draft != null) await _edit(vm, draft);
  }

  @override
  Widget builder(
    BuildContext context,
    ShoppingListsViewModel vm,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final next = vm.next;
    Widget menu(ShoppingList list) => _ListMenu(
      list: list,
      onEdit: vm.acting ? null : () => _edit(vm, ShoppingDraft(list: list)),
      onDelete: () async {
        if (await showDymConfirmSheet(
          context,
          cancel: l10n.cancel,
          title: l10n.shoppingDeleteConfirm(list.name),
          action: l10n.shoppingDelete,
        )) {
          await vm.delete(list);
        }
      },
    );
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(
              title: l10n.shoppingTitle,
              onBack: onBack,
              trailing: next == null
                  ? null
                  : TextButton.icon(
                      onPressed: vm.acting
                          ? null
                          : () async {
                              final start = await askShoppingStart(
                                context,
                                aiEnabled: vm.aiEnabled,
                              );
                              if (start != null && context.mounted) {
                                await _start(context, vm, start);
                              }
                            },
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: Text(l10n.shoppingNew),
                    ),
            ),
            Expanded(
              child: !vm.ready
                  ? DiscoveryState(
                      failure: vm.isBusy ? null : vm.failure,
                      onRetry: vm.load,
                    )
                  : RefreshIndicator(
                      onRefresh: vm.load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        children: [
                          for (final block in [
                            if (vm.acting) const LinearProgressIndicator(),
                            if (_message(l10n, vm) case final message?)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: CartIssue(
                                  label: message,
                                  blocking: false,
                                ),
                              ),
                            if (next == null) ...[
                              Text(
                                l10n.shoppingEmpty,
                                style: context.dym.text.body.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ShoppingStartRows(
                                aiEnabled: vm.aiEnabled,
                                onStart: vm.acting
                                    ? null
                                    : (s) => unawaited(_start(context, vm, s)),
                              ),
                            ] else ...[
                              _NextList(
                                list: next,
                                photo: service.photo,
                                menu: menu(next),
                                onOpen: () => onOpen(next),
                              ),
                              const SizedBox(height: 12),
                              for (final (i, list) in vm.others.indexed) ...[
                                if (i > 0)
                                  Divider(height: 1, color: c.hairline),
                                ProductSetRow(
                                  name: list.name,
                                  meta: _meta(context, list),
                                  photos: _photos(list),
                                  total: list.items.length,
                                  fallback: list.items
                                      .map((i) => i.label)
                                      .join(', '),
                                  actionLabel: l10n.shoppingComposeShort,
                                  onAction: () => onOpen(list),
                                  menu: menu(list),
                                ),
                              ],
                            ],
                            ?saved,
                          ])
                            DymContentWidth.form(child: block),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<ImageProvider> _photos(ShoppingList list) => [
    for (final item in list.items)
      if (item.photoKey case final key?) service.photo(key),
  ];

  static String? _message(DymLocalizations l10n, ShoppingListsViewModel vm) {
    if (vm.noHabits) return l10n.shoppingNoHabits;
    if (vm.aiNothing) return l10n.shoppingAiNothing;
    if (vm.aiFailed) return l10n.shoppingAiUnavailable;
    if (vm.problem case final e?) return shoppingErrorLabel(l10n, e);
    return null;
  }
}

/// « 3 articles · Chaque semaine · Prochain rappel : … ».
String _meta(BuildContext context, ShoppingList list) {
  final l10n = DymLocalizations.of(context);
  return [
    l10n.shoppingItemsCount(list.items.length),
    if (list.nextDueOn case final due?)
      l10n.shoppingNextOn(shoppingDate(context, due))
    else if (list.period case final p?)
      shoppingPeriodLabel(l10n, p),
  ].join(' · ');
}

/// Prochaine liste : le seul cadre et la seule action forte de la page.
class _NextList extends StatelessWidget {
  const new({
    required this.list,
    required this.photo,
    required this.menu,
    required this.onOpen,
  });

  static const _shown = 4;

  final ShoppingList list;
  final ImageProvider Function(String key) photo;
  final Widget menu;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final items = list.items.take(_shown).toList();
    final rest = list.items.length - items.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(list.name, style: t.title),
                      const SizedBox(height: 2),
                      Text(
                        _meta(context, list),
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              Transform.translate(offset: const Offset(10, 0), child: menu),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < _shown; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: i < items.length
                      ? _Item(
                          item: items[i],
                          image: switch (items[i].photoKey) {
                            final key? => photo(key),
                            null => null,
                          },
                          more: i == _shown - 1 ? rest : 0,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          DymButton(
            label: l10n.shoppingOpen,
            icon: Icons.auto_awesome_outlined,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

/// Un article de la liste : photo, quantité au-delà de 1, nom.
class _Item extends StatelessWidget {
  const new({required this.item, required this.image, required this.more});

  final ShoppingItem item;
  final ImageProvider? image;

  /// Articles non montrés, comptés sur la dernière photo.
  final int more;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, box) =>
                ProductThumb(image: image, size: box.maxWidth),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          item.quantity > 1 ? '${item.quantity} × ${item.label}' : item.label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: t.label,
        ),
        if (more > 0)
          Text('+$more', style: t.label.copyWith(color: c.textSecondary)),
      ],
    );
  }
}

class _ListMenu extends StatelessWidget {
  const new({required this.list, required this.onEdit, required this.onDelete});

  final ShoppingList list;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return PopupMenuButton<bool>(
      tooltip: l10n.shoppingMore(list.name),
      enabled: onEdit != null,
      onSelected: (edit) => edit ? onEdit?.call() : onDelete(),
      itemBuilder: (_) => [
        PopupMenuItem(value: true, child: Text(l10n.shoppingEdit)),
        PopupMenuItem(
          value: false,
          child: Text(
            l10n.shoppingDelete,
            style: TextStyle(color: context.dym.colors.pimentStrong),
          ),
        ),
      ],
    );
  }
}
