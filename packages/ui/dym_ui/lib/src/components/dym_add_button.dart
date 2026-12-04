import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:dym_ui/src/tokens/dym_tokens.g.dart';
import 'package:flutter/material.dart';

/// Bouton « + » d'ajout au panier (décision 0024) : carré de 36, coins 6,
/// contour vert 1,5 px, toujours à droite et aligné sur le prix. Zone de
/// toucher 48. [count] > 0 : plein vert avec la quantité.
class DymAddButton extends StatelessWidget {
  const new({
    required this.onPressed,
    required this.semanticLabel,
    super.key,
    this.count = 0,
  });

  /// Ajout ; nul : désactivé (rupture).
  final VoidCallback? onPressed;

  /// Libellé lu, ex. « Ajouter Tomates ».
  final String semanticLabel;

  /// Quantité déjà au panier.
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final filled = count > 0;
    final enabled = onPressed != null;
    final fg = !enabled ? c.textSecondary : (filled ? c.onBrand : c.brand);
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: DymTokenSize.touchMin,
        child: Center(
          child: Material(
            color: filled ? c.brand : c.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DymTokenRadius.button),
              side: filled
                  ? BorderSide.none
                  : BorderSide(
                      color: enabled ? c.brand : c.lineStrong,
                      width: DymTokenSize.borderControl,
                    ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox.square(
                dimension: DymTokenSize.addButton,
                child: Center(
                  child: filled
                      ? Text(
                          '$count',
                          style: context.dym.text.price.copyWith(
                            fontSize: 15,
                            color: fg,
                          ),
                        )
                      : Icon(Icons.add_rounded, size: 22, color: fg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
