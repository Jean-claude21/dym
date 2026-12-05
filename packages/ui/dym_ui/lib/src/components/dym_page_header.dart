import 'package:dym_ui/src/layout/dym_content_width.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// En-tête d'écran « Raffiné » : retour seul sur sa ligne, grand titre
/// aligné à gauche dessous (maquettes m1 à m5).
class DymPageHeader extends StatelessWidget {
  const new({
    required this.title,
    required this.onBack,
    required this.backLabel,
    super.key,
  });

  final String title;
  final VoidCallback onBack;

  /// Libellé lu du bouton retour.
  final String backLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return DymContentWidth(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              tooltip: backLabel,
              onPressed: onBack,
              icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Semantics(
                header: true,
                child: Text(title, style: t.display.copyWith(fontSize: 26)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
