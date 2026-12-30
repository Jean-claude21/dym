import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Façons de commencer une liste.
enum ShoppingStart { blank, habits, describe }

/// Les façons de commencer une liste : dans la page quand elle est vide,
/// sinon dans une feuille du bas.
class ShoppingStartRows extends StatelessWidget {
  const new({required this.aiEnabled, required this.onStart, super.key});

  final bool aiEnabled;

  /// Nul : une action est déjà en cours.
  final ValueChanged<ShoppingStart>? onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final rows = [
      (ShoppingStart.blank, Icons.add_rounded, l10n.shoppingNew, null),
      (
        ShoppingStart.habits,
        Icons.history_rounded,
        l10n.shoppingFromHabits,
        l10n.shoppingFromHabitsHint,
      ),
      if (aiEnabled)
        (
          ShoppingStart.describe,
          Icons.auto_awesome_outlined,
          l10n.shoppingDescribe,
          l10n.shoppingDescribeHint,
        ),
    ];
    return Column(
      children: [
        for (final (i, (start, icon, title, hint)) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: c.hairline),
          _StartRow(
            icon: icon,
            title: title,
            hint: hint,
            onTap: onStart == null ? null : () => onStart!(start),
          ),
        ],
      ],
    );
  }
}

class _StartRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.onTap,
    this.hint,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Icon(icon, color: c.textPrimary, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: t.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (hint case final h?)
                        Text(
                          h,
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
      ),
    );
  }
}

/// Feuille « Nouvelle liste » ; nul : fermée sans choix.
Future<ShoppingStart?> askShoppingStart(
  BuildContext context, {
  required bool aiEnabled,
}) => showModalBottomSheet<ShoppingStart>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
  builder: (sheet) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DymLocalizations.of(sheet).shoppingCreateSection,
            style: sheet.dym.text.title,
          ),
          const SizedBox(height: 4),
          ShoppingStartRows(
            aiEnabled: aiEnabled,
            onStart: (start) => Navigator.pop(sheet, start),
          ),
        ],
      ),
    ),
  ),
);

/// Description libre des courses ; nul : fermée.
Future<String?> askShoppingDescription(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _DescribeSheet(),
    );

/// Confirmation d'une suppression, en feuille du bas.
Future<bool> confirmShoppingDelete(
  BuildContext context, {
  required String title,
  required String action,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: sheet.dym.text.title),
              const SizedBox(height: 16),
              DymButton(
                label: action,
                variant: DymButtonVariant.destructive,
                onPressed: () => Navigator.pop(sheet, true),
              ),
              const SizedBox(height: 8),
              DymButton(
                label: DymLocalizations.of(sheet).cancel,
                variant: DymButtonVariant.secondary,
                onPressed: () => Navigator.pop(sheet, false),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;

class _DescribeSheet extends StatefulWidget {
  const new();

  @override
  State<_DescribeSheet> createState() => _DescribeSheetState();
}

class _DescribeSheetState extends State<_DescribeSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    if (_text.text.trim().length >= 2) Navigator.of(context).pop(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DymTextField(
            label: l10n.shoppingDescribe,
            hint: l10n.shoppingDescribeHint,
            controller: _text,
            autofocus: true,
            maxLength: 300,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
          ),
          const SizedBox(height: DymTokenSpace.s4),
          DymButton(
            label: l10n.shoppingDescribeAction,
            icon: Icons.auto_awesome_rounded,
            onPressed: _send,
          ),
        ],
      ),
    );
  }
}
