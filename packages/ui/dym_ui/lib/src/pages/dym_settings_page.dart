import 'package:dym_ui/src/pages/dym_page_frame.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:dym_ui/src/tokens/dym_tokens.g.dart';
import 'package:flutter/material.dart';

/// Groupe titré de [DymSettingsPage].
@immutable
class DymSettingsGroup {
  const new({required this.title, required this.rows});

  final String title;

  /// Lignes ; les nulles sont ignorées (fonction absente).
  final List<Widget?> rows;
}

/// Modèle « Réglages » (Moi, Boutique, Réglages) : un en-tête (profil,
/// commande en cours), puis des groupes titrés de lignes simples, sans
/// couleur. Un groupe vide disparaît.
class DymSettingsPage extends StatelessWidget {
  const new({
    required this.title,
    required this.groups,
    super.key,
    this.header,
    this.onBack,
    this.backLabel,
    this.footer,
  });

  final String title;
  final VoidCallback? onBack;
  final String? backLabel;

  /// Sous le titre : profil, bandeau.
  final Widget? header;
  final List<DymSettingsGroup> groups;

  /// Après les groupes : déconnexion, version.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final shown = [
      for (final g in groups)
        if (g.rows.nonNulls.isNotEmpty) g,
    ];
    return ColoredBox(
      color: c.card,
      child: SafeArea(
        bottom: false,
        // Tablette et bureau : une colonne centrée, bornée à `formMax`.
        child: LayoutBuilder(
          builder: (context, box) {
            final side = box.maxWidth > DymTokenLayout.formMax
                ? (box.maxWidth - DymTokenLayout.formMax) / 2
                : 0.0;
            return ListView(
              padding: EdgeInsets.fromLTRB(side, 0, side, 32),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    onBack == null ? DymPageMetrics.gutter : 4,
                    12,
                    DymPageMetrics.gutter,
                    12,
                  ),
                  child: Row(
                    children: [
                      if (onBack != null)
                        IconButton(
                          onPressed: onBack,
                          tooltip: backLabel,
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                      Semantics(
                        header: true,
                        child: Text(title, style: t.display),
                      ),
                    ],
                  ),
                ),
                if (header != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DymPageMetrics.gutter,
                    ),
                    child: header,
                  ),
                for (final g in shown) ...[
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      DymPageMetrics.gutter,
                      0,
                      DymPageMetrics.gutter,
                      4,
                    ),
                    child: Semantics(
                      header: true,
                      child: Text(
                        g.title,
                        style: t.label.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  for (final (i, row) in g.rows.nonNulls.indexed) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: DymPageMetrics.gutter + 38,
                        endIndent: DymPageMetrics.gutter,
                        color: c.hairline,
                      ),
                    row,
                  ],
                ],
                if (footer != null) ...[const SizedBox(height: 24), footer!],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Ligne de réglage : icône au trait, libellé, valeur grise, chevron.
class DymSettingsRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
    this.value,
    this.badge,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String? value;

  /// Pastille chiffrée (messages non lus…).
  final int? badge;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final color = destructive ? c.pimentStrong : c.textPrimary;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DymPageMetrics.gutter,
            vertical: 10,
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: destructive ? color : c.textPrimary),
              const SizedBox(width: 16),
              Expanded(
                child: Text(label, style: t.body.copyWith(color: color)),
              ),
              if (value != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    value!,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ),
              if ((badge ?? 0) > 0)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.brand,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badge',
                    style: t.label.copyWith(
                      color: c.onBrand,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (!destructive) ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: c.textSecondary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
