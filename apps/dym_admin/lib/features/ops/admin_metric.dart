import 'package:dym_admin/ui/admin_theme.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Famille de couleur d'une carte (couleur, fond teinté).
typedef AdminHue = (Color, Color);

/// Ligne avec barre de proportion : libellé, valeur, complément.
class AdminBarRow extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.fraction,
    required this.hue,
    super.key,
    this.extra,
    this.extraWidth = 58,
    this.onTap,
  });

  final String label;
  final String value;
  final String? extra;

  /// Largeur réservée au complément (pourcentage, nombre de commandes).
  final double extraWidth;

  /// Part de la barre (0 à 1).
  final double fraction;
  final AdminHue hue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    final row = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(width: 8),
              Text(value, style: t.label.copyWith(fontWeight: FontWeight.w600)),
              if (extra case final e?)
                SizedBox(
                  width: extraWidth,
                  child: Text(
                    e,
                    textAlign: TextAlign.end,
                    style: t.label.copyWith(
                      fontSize: 12,
                      color: AdminPalette.ink3,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: SizedBox(
              height: 6,
              child: ColoredBox(
                color: hue.$2,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: fraction.clamp(0, 1).toDouble(),
                    heightFactor: 1,
                    child: ColoredBox(color: hue.$1),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(DymTokenRadius.chip),
      child: row,
    );
  }
}

/// Choix exclusif compact (période, section), façon onglets segmentés.
class AdminSegmented<T> extends StatelessWidget {
  const new({
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AdminPalette.muted,
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
        border: Border.all(color: AdminPalette.line),
      ),
      child: Wrap(
        children: [
          for (final (value, label) in options)
            Semantics(
              selected: value == selected,
              button: true,
              child: Material(
                color: value == selected
                    ? AdminPalette.panel
                    : Colors.transparent,
                elevation: value == selected ? 1 : 0,
                shadowColor: const Color(0x22000000),
                borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                child: InkWell(
                  borderRadius: BorderRadius.circular(DymTokenRadius.chip),
                  onTap: () => onSelect(value),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 36),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        label,
                        style: t.label.copyWith(
                          fontWeight: value == selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: value == selected
                              ? context.dym.colors.textPrimary
                              : AdminPalette.ink2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
