part of 'admin_widgets.dart';

/// Demande une raison (3 caractères au moins) avant un geste.
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  bool destructive = false,
}) {
  // Un champ de la page qui garde la main recevrait la raison à la place de la
  // fenêtre, pour qui utilise un lecteur d'écran (spec 122).
  FocusManager.instance.primaryFocus?.unfocus();
  return showDialog<String>(
    context: context,
    builder: (_) => _ReasonDialog(
      title: title,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
  );
}

class _ReasonDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.confirmLabel,
    required this.destructive,
  });

  final String title;
  final String confirmLabel;
  final bool destructive;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return AlertDialog(
      backgroundColor: context.dym.colors.card,
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: DymTextField(
          label: l10n.adminReasonLabel,
          controller: _text,
          autofocus: true,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) => DymButton(
            label: widget.confirmLabel,
            expanded: false,
            variant: widget.destructive
                ? DymButtonVariant.destructive
                : DymButtonVariant.primary,
            onPressed: _text.text.trim().length < 3
                ? null
                : () => Navigator.pop(context, _text.text.trim()),
          ),
        ),
      ],
    );
  }
}
