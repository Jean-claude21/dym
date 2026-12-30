import 'package:dym_ui/src/components/dym_text_field.dart';
import 'package:flutter/material.dart';

/// Mot de passe, avec « afficher / masquer » dans le champ.
class DymPasswordField extends StatefulWidget {
  /// Crée le champ.
  const new({
    required this.label,
    required this.showLabel,
    required this.hideLabel,
    super.key,
    this.onChanged,
    this.onSubmitted,
    this.icon,
    this.error,
    this.isNew = false,
  });

  final String label;
  final String showLabel;
  final String hideLabel;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final IconData? icon;

  /// Message d'erreur sous le champ ; nul : aucun.
  final String? error;

  /// Mot de passe à créer (le téléphone en propose un).
  final bool isNew;

  @override
  State<DymPasswordField> createState() => _DymPasswordFieldState();
}

class _DymPasswordFieldState extends State<DymPasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => DymTextField(
    label: widget.label,
    icon: widget.icon,
    obscureText: _hidden,
    autofillHints: [
      if (widget.isNew) AutofillHints.newPassword else AutofillHints.password,
    ],
    status: widget.error == null ? DymFieldStatus.none : DymFieldStatus.error,
    message: widget.error,
    textInputAction: TextInputAction.go,
    onChanged: widget.onChanged,
    onSubmitted: widget.onSubmitted,
    suffixIcon: IconButton(
      tooltip: _hidden ? widget.showLabel : widget.hideLabel,
      icon: Icon(
        _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );
}
