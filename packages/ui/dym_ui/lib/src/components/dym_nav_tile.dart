import 'package:dym_ui/src/components/dym_bottom_nav.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// Tuile de navigation partagée par [DymBottomNav] et le rail : icône,
/// libellé, trait sous l'élément actif. Interne à dym_ui.
class DymNavTile extends StatelessWidget {
  /// Crée la tuile.
  const new({
    required this.item,
    required this.active,
    super.key,
    this.dark = false,
  });

  /// Élément affiché.
  final DymNavItem item;

  /// Élément actif.
  final bool active;

  /// Sur fond noir (lecture vidéo) : blanc et gris clair.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final color = dark
        ? (active ? Colors.white : Colors.white70)
        : (active ? c.brand : c.textSecondary);
    // Actif : simplement vert, sans trait ni pastille (décision 0024).
    final badge = item.badge ?? 0;
    final icon = Icon(item.icon, color: color, size: 24);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 4),
        if (badge > 0)
          Badge(
            label: Text('$badge'),
            backgroundColor: dark ? Colors.white : c.brand,
            textColor: dark ? Colors.black : c.onBrand,
            offset: const Offset(8, -6),
            child: icon,
          )
        else
          icon,
        const SizedBox(height: 3),
        Text(
          item.label,
          textAlign: TextAlign.center,
          style: context.dym.text.label.copyWith(
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}
