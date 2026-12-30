import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/shopping/shopping_labels.dart';
import 'package:dym_client/features/shopping/shopping_service.dart';
import 'package:dym_client/features/shopping/shopping_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Édition d'une liste : nom libre, articles et quantités, rappel.
class ShoppingEditView extends StackedView<ShoppingEditViewModel> {
  const new({
    required this.service,
    required this.draft,
    required this.onBack,
    required this.onSaved,
    super.key,
    this.today,
  });

  final ShoppingService service;
  final ShoppingDraft draft;
  final VoidCallback onBack;
  final ValueChanged<ShoppingList> onSaved;

  /// Date du jour (tests).
  final DateTime? today;

  @override
  ShoppingEditViewModel viewModelBuilder(BuildContext context) =>
      ShoppingEditViewModel(service: service, draft: draft, today: today);

  @override
  Widget builder(
    BuildContext context,
    ShoppingEditViewModel vm,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final first = vm.firstReminder;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: l10n.shoppingEditTitle, onBack: onBack),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  DymContentWidth.form(child: _NameField(vm: vm)),
                  const SizedBox(height: DymTokenSpace.s4),
                  DymContentWidth.form(
                    child: DymSectionHeader(
                      title:
                          '${l10n.shoppingItemsTitle} · '
                          '${l10n.shoppingItemsCount(vm.items.length)}',
                    ),
                  ),
                  if (vm.items.isNotEmpty)
                    DymContentWidth.form(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          bottom: DymTokenSpace.s2,
                        ),
                        child: Text(
                          l10n.shoppingQuantityHint,
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ),
                    ),
                  for (final (i, item) in vm.items.indexed)
                    DymContentWidth.form(
                      child: _ItemRow(vm: vm, index: i, item: item),
                    ),
                  if (vm.canAdd) DymContentWidth.form(child: _AddItem(vm: vm)),
                  const SizedBox(height: DymTokenSpace.s4),
                  DymContentWidth.form(
                    child: DymSectionHeader(title: l10n.shoppingRepeatTitle),
                  ),
                  DymContentWidth.form(
                    child: Wrap(
                      spacing: DymTokenSpace.s2,
                      runSpacing: DymTokenSpace.s2,
                      children: [
                        for (final p in [null, ...ShoppingPeriod.values])
                          DymFilterChip(
                            label: shoppingPeriodLabel(l10n, p),
                            selected: vm.period == p,
                            onTap: () => vm.setPeriod(p),
                          ),
                      ],
                    ),
                  ),
                  if (first != null) ...[
                    const SizedBox(height: DymTokenSpace.s2),
                    DymContentWidth.form(
                      child: Row(
                        children: [
                          Icon(Icons.event_rounded, color: c.brandDeep),
                          const SizedBox(width: DymTokenSpace.s2),
                          Expanded(
                            child: Text(
                              l10n.shoppingStartsOn(
                                shoppingDate(context, first),
                              ),
                              style: t.body,
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: first,
                                firstDate: vm.today,
                                lastDate: vm.today.add(
                                  const Duration(days: 60),
                                ),
                              );
                              if (picked != null) vm.setStartsOn(picked);
                            },
                            child: Text(l10n.shoppingPickDate),
                          ),
                        ],
                      ),
                    ),
                    DymContentWidth.form(
                      child: Text(
                        l10n.shoppingRepeatNote,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ),
                  ],
                  if (vm.problem case final e?) ...[
                    const SizedBox(height: DymTokenSpace.s3),
                    DymContentWidth.form(
                      child: CartIssue(label: shoppingErrorLabel(l10n, e)),
                    ),
                  ],
                  const SizedBox(height: DymTokenSpace.s4),
                  DymContentWidth.form(
                    child: DymButton(
                      label: l10n.shoppingSave,
                      icon: Icons.check_rounded,
                      loading: vm.saving,
                      onPressed: vm.saving
                          ? null
                          : () async {
                              if (await vm.save() case final saved?) {
                                onSaved(saved);
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NameField extends StatefulWidget {
  const new({required this.vm});

  final ShoppingEditViewModel vm;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _text = TextEditingController(text: widget.vm.name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return DymTextField(
      label: l10n.shoppingName,
      hint: l10n.shoppingNameHint,
      controller: _text,
      maxLength: ShoppingList.maxNameLength,
      textCapitalization: TextCapitalization.sentences,
      onChanged: widget.vm.setName,
    );
  }
}

class _ItemRow extends StatelessWidget {
  const new({required this.vm, required this.index, required this.item});

  final ShoppingEditViewModel vm;
  final int index;
  final ShoppingItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: DymTokenSpace.s1),
      child: Row(
        children: [
          Expanded(child: Text(item.label, style: t.body)),
          DymQuantityStepper(
            quantity: item.quantity,
            min: ShoppingItem.minQuantity,
            max: ShoppingItem.maxQuantity,
            dense: true,
            decreaseLabel: l10n.shoppingLess(item.label),
            increaseLabel: l10n.shoppingMoreQty(item.label),
            onChanged: (q) => vm.setQuantity(index, q),
          ),
          IconButton(
            tooltip: l10n.shoppingRemoveItem(item.label),
            onPressed: () => vm.remove(index),
            icon: Icon(Icons.close_rounded, color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _AddItem extends StatefulWidget {
  const new({required this.vm});

  final ShoppingEditViewModel vm;

  @override
  State<_AddItem> createState() => _AddItemState();
}

class _AddItemState extends State<_AddItem> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add() {
    widget.vm.add(_text.text);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DymTextField(
            label: l10n.shoppingItemHint,
            controller: _text,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _add(),
          ),
        ),
        const SizedBox(width: DymTokenSpace.s2),
        Padding(
          padding: const EdgeInsets.only(top: DymTokenSpace.s1),
          child: DymButton(
            label: l10n.shoppingAddItem,
            icon: Icons.add_rounded,
            expanded: false,
            compact: true,
            onPressed: _add,
          ),
        ),
      ],
    );
  }
}
