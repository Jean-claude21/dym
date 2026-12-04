import 'package:dym_ui/src/pages/dym_page_frame.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// Modèle « Liste » (rayon, résultats, mes commandes, catalogue, messages) :
/// retour et titre, recherche ou filtres, puis des lignes de même forme
/// séparées par un filet. Barre ou élément flottant en bas, au choix.
class DymListPage extends StatelessWidget {
  const new({
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    super.key,
    this.onBack,
    this.backLabel,
    this.subtitle,
    this.actions = const [],
    this.header,
    this.bottom,
    this.floating,
    this.status = const DymPageReady(),
    this.offlineMessage,
    this.divided = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;

  /// Libellé lu du bouton retour.
  final String? backLabel;
  final List<Widget> actions;

  /// Sous le titre : recherche, filtres.
  final Widget? header;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Barre collée en bas (action principale).
  final Widget? bottom;

  /// Élément qui flotte au-dessus du contenu (mini-panier).
  final Widget? floating;
  final DymPageStatus status;
  final String? offlineMessage;

  /// Filet entre les lignes.
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final list = ListView.separated(
      padding: EdgeInsets.only(
        top: 4,
        bottom: floating == null ? 24 : DymPageMetrics.floatingClearance,
      ),
      itemCount: itemCount,
      separatorBuilder: (_, _) => divided
          ? Divider(
              height: 1,
              indent: DymPageMetrics.gutter,
              endIndent: DymPageMetrics.gutter,
              color: c.hairline,
            )
          : const SizedBox.shrink(),
      itemBuilder: itemBuilder,
    );
    return Scaffold(
      backgroundColor: c.card,
      bottomNavigationBar: bottom,
      body: SafeArea(
        bottom: bottom == null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (offlineMessage != null)
              DymOfflineBanner(message: offlineMessage!),
            Padding(
              padding: EdgeInsets.fromLTRB(
                onBack == null ? DymPageMetrics.gutter : 4,
                8,
                DymPageMetrics.gutter - 8,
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: t.display.copyWith(fontSize: 24),
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: t.label.copyWith(color: c.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            ?header,
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DymPageBody(status: status, child: list),
                  ),
                  if (floating != null)
                    Positioned(left: 0, right: 0, bottom: 0, child: floating!),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ligne de liste : vignette à gauche, texte au milieu, fin (prix, « + »,
/// chevron) alignée à droite sur la dernière ligne de texte.
class DymListRow extends StatelessWidget {
  const new({
    required this.title,
    super.key,
    this.leading,
    this.overline,
    this.subtitle,
    this.detail,
    this.trailing,
    this.onTap,
  });

  final Widget? leading;

  /// Petite ligne au-dessus du titre (boutique, statut).
  final Widget? overline;
  final String title;
  final String? subtitle;

  /// Dernière ligne du texte : prix, montant, heure.
  final Widget? detail;

  /// À droite, aligné sur [detail] : « + », pastille, chevron.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DymPageMetrics.gutter,
          12,
          DymPageMetrics.gutter - 6,
          12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ?overline,
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  if (detail != null) ...[const SizedBox(height: 6), detail!],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Transform.translate(offset: const Offset(0, 6), child: trailing),
            ],
          ],
        ),
      ),
    );
  }
}
