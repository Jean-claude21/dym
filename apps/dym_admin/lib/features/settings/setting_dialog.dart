part of 'settings_view.dart';

/// « 10,5 » → 1 050 points de base (nul : invalide).
int? percentToBps(String text) {
  final m = RegExp(r'^(\d{1,3})(?:[.,](\d{1,2}))?$').firstMatch(text.trim());
  if (m == null) return null;
  final bps =
      int.parse(m.group(1)!) * 100 +
      int.parse((m.group(2) ?? '').padRight(2, '0'));
  return bps <= 10000 ? bps : null;
}

String bpsToPercent(int bps) {
  final whole = bps ~/ 100;
  final cents = bps % 100;
  if (cents == 0) return '$whole';
  final decimals = cents
      .toString()
      .padLeft(2, '0')
      .replaceAll(RegExp(r'0$'), '');
  return '$whole,$decimals';
}

/// Champ d'un formulaire de réglage (texte, ou liste si [options]).
class SettingField {
  const new(
    this.key,
    this.label, {
    this.initial,
    this.keyboard,
    this.required = true,
    this.options,
  });

  final String key;
  final String label;
  final String? initial;
  final TextInputType? keyboard;
  final bool required;

  /// Choix (valeur, libellé) ; une valeur nulle vaut « aucun ».
  final List<(String?, String)>? options;
}

/// Formulaire de réglage ; renvoie les valeurs saisies par clé.
Future<Map<String, String?>?> showSettingDialog(
  BuildContext context, {
  required String title,
  required List<SettingField> fields,
}) => showDialog<Map<String, String?>>(
  context: context,
  builder: (_) => _SettingDialog(title: title, fields: fields),
);

class _SettingDialog extends StatefulWidget {
  const new({required this.title, required this.fields});

  final String title;
  final List<SettingField> fields;

  @override
  State<_SettingDialog> createState() => _SettingDialogState();
}

class _SettingDialogState extends State<_SettingDialog> {
  late final Map<String, TextEditingController> _text = {
    for (final f in widget.fields)
      if (f.options == null) f.key: TextEditingController(text: f.initial),
  };
  late final Map<String, String?> _choice = {
    for (final f in widget.fields)
      if (f.options != null) f.key: f.initial,
  };

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _valid => widget.fields.every(
    (f) =>
        !f.required ||
        (f.options == null
            ? _text[f.key]!.text.trim().isNotEmpty
            : _choice[f.key] != null),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge(_text.values.toList()),
      builder: (context, _) => AlertDialog(
        backgroundColor: context.dym.colors.card,
        title: Text(widget.title),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in widget.fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
                    child: f.options == null
                        ? DymTextField(
                            label: f.label,
                            controller: _text[f.key],
                            keyboardType: f.keyboard,
                          )
                        : DropdownButtonFormField<String?>(
                            initialValue: _choice[f.key],
                            isExpanded: true,
                            decoration: InputDecoration(labelText: f.label),
                            items: [
                              for (final (value, label) in f.options!)
                                DropdownMenuItem(
                                  value: value,
                                  child: Text(label),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _choice[f.key] = v),
                          ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          DymButton(
            label: l10n.adminSave,
            expanded: false,
            onPressed: _valid
                ? () => Navigator.pop(context, {
                    for (final e in _text.entries)
                      e.key: e.value.text.trim().isEmpty
                          ? null
                          : e.value.text.trim(),
                    ..._choice,
                  })
                : null,
          ),
        ],
      ),
    );
  }
}
