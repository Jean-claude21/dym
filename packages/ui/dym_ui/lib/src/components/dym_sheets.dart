import 'package:dym_ui/src/components/dym_button.dart';
import 'package:dym_ui/src/components/dym_text_field.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:dym_ui/src/tokens/dym_tokens.g.dart';
import 'package:flutter/material.dart';

const _padding = EdgeInsets.fromLTRB(20, 0, 20, 16);

/// Confirme un geste en feuille du bas ; `false` : renoncé ou fermée.
Future<bool> showDymConfirmSheet(
  BuildContext context, {
  required String title,
  required String action,
  required String cancel,
  bool destructive = true,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: _padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: sheet.dym.text.title),
              const SizedBox(height: 16),
              DymButton(
                label: action,
                variant: destructive
                    ? DymButtonVariant.destructive
                    : DymButtonVariant.primary,
                onPressed: () => Navigator.pop(sheet, true),
              ),
              const SizedBox(height: 8),
              DymButton(
                label: cancel,
                variant: DymButtonVariant.secondary,
                onPressed: () => Navigator.pop(sheet, false),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;

/// Un champ d'une feuille de saisie.
class DymSheetField {
  /// Crée le champ.
  const new({
    required this.label,
    this.hint,
    this.initial = '',
    this.maxLength,
    this.keyboardType,
    this.capitalization = TextCapitalization.sentences,
  });

  /// Libellé.
  final String label;

  /// Exemple.
  final String? hint;

  /// Valeur de départ.
  final String initial;

  /// Longueur maximale.
  final int? maxLength;

  /// Clavier.
  final TextInputType? keyboardType;

  /// Majuscules automatiques.
  final TextCapitalization capitalization;
}

/// Une ou deux saisies courtes en feuille du bas ; nul : fermée. Le premier
/// champ est obligatoire.
Future<List<String>?> showDymInputSheet(
  BuildContext context, {
  required String title,
  required String action,
  required List<DymSheetField> fields,
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
  builder: (_) => _InputSheet(title: title, action: action, fields: fields),
);

class _InputSheet extends StatefulWidget {
  const new({required this.title, required this.action, required this.fields});

  final String title;
  final String action;
  final List<DymSheetField> fields;

  @override
  State<_InputSheet> createState() => _InputSheetState();
}

class _InputSheetState extends State<_InputSheet> {
  late final List<TextEditingController> _texts = [
    for (final f in widget.fields) TextEditingController(text: f.initial),
  ];

  @override
  void dispose() {
    for (final t in _texts) {
      t.dispose();
    }
    super.dispose();
  }

  void _done() {
    if (_texts.first.text.trim().isEmpty) return;
    Navigator.pop(context, [for (final t in _texts) t.text]);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: _padding.copyWith(
        bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: context.dym.text.title),
          const SizedBox(height: 16),
          for (final (i, f) in widget.fields.indexed) ...[
            DymTextField(
              label: f.label,
              hint: f.hint,
              controller: _texts[i],
              autofocus: i == 0,
              maxLength: f.maxLength,
              keyboardType: f.keyboardType,
              textCapitalization: f.capitalization,
              onSubmitted: (_) => _done(),
            ),
            const SizedBox(height: 16),
          ],
          DymButton(label: widget.action, onPressed: _done),
        ],
      ),
    ),
  );
}
