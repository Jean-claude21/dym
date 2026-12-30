import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Ingrédients d'une recette : repérés dans la légende, retirés d'un geste.
class IngredientPicker extends StatelessWidget {
  const new({
    required this.items,
    required this.finding,
    required this.onFind,
    required this.onRemove,
    super.key,
  });

  final List<ShoppingItem> items;
  final bool finding;
  final VoidCallback onFind;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DymSectionHeader(
          title: l10n.recipeIngredients,
          actionLabel: finding ? null : l10n.recipeFindIngredients,
          onAction: finding ? null : onFind,
        ),
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, item) in items.indexed)
                  InputChip(
                    label: Text('${item.label} × ${item.quantity}'),
                    onDeleted: () => onRemove(i),
                    deleteButtonTooltipMessage: l10n.shoppingRemoveItem(
                      item.label,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
