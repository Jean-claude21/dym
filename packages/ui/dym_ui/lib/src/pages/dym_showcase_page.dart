import 'package:dym_ui/src/pages/dym_page_frame.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:dym_ui/src/tokens/dym_tokens.g.dart';
import 'package:flutter/material.dart';

/// Modèle « Vitrine » (Accueil, Marché, Aujourd'hui) : une ligne de contexte,
/// le titre, des actions à droite, puis l'urgent et des blocs qui défilent.
/// Un élément peut flotter en bas (mini-panier).
class DymShowcasePage extends StatelessWidget {
  const new({
    required this.title,
    required this.blocks,
    super.key,
    this.eyebrow,
    this.actions = const [],
    this.header,
    this.floating,
    this.status = const DymPageReady(),
    this.offlineMessage,
    this.onRefresh,
  });

  /// Titre de la page (« Bonjour Awa », « Marché »).
  final String title;

  /// Ligne au-dessus du titre (livraison à…, date).
  final Widget? eyebrow;

  /// Boutons d'icône à droite du titre (boîte de réception…).
  final List<Widget> actions;

  /// Sous le titre, avant les blocs : recherche, alerte urgente.
  final Widget? header;

  /// Blocs de la page, séparés par [DymPageMetrics.sectionGap].
  final List<Widget> blocks;

  /// Élément flottant en bas (mini-panier) ; le contenu lui laisse la place.
  final Widget? floating;

  final DymPageStatus status;

  /// Hors ligne : bandeau fin en haut.
  final String? offlineMessage;

  /// Tirer pour rafraîchir.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final top = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
          DymPageMetrics.gutter,
          12,
          DymPageMetrics.gutter - 8,
          16,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow != null) ...[eyebrow!, const SizedBox(height: 6)],
                  Semantics(header: true, child: Text(title, style: t.display)),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      ),
      ?header,
    ];
    // Tablette et bureau : le contenu reste centré, borné à `contentMax`.
    Widget list(double side) => ListView(
      padding: EdgeInsets.fromLTRB(
        side,
        0,
        side,
        floating == null
            ? DymPageMetrics.sectionGap
            : DymPageMetrics.floatingClearance,
      ),
      children: [
        ...top,
        if (status is DymPageReady)
          for (final (i, b) in blocks.indexed) ...[
            SizedBox(height: i == 0 ? 20 : DymPageMetrics.sectionGap),
            b,
          ]
        else
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: DymPageBody(status: status, child: const SizedBox()),
          ),
      ],
    );
    Widget scroll(double width) {
      final side = width > DymTokenLayout.contentMax
          ? (width - DymTokenLayout.contentMax) / 2
          : 0.0;
      return onRefresh == null
          ? list(side)
          : RefreshIndicator(onRefresh: onRefresh!, child: list(side));
    }

    return ColoredBox(
      color: c.card,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (offlineMessage != null)
              DymOfflineBanner(message: offlineMessage!),
            Expanded(
              child: Stack(
                children: [
                  LayoutBuilder(builder: (_, box) => scroll(box.maxWidth)),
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

/// Bloc de vitrine : titre (et lien) puis contenu, aux marges de la page.
/// [bleed] : le contenu va jusqu'aux bords (rangée qui défile).
class DymShowcaseBlock extends StatelessWidget {
  const new({
    required this.child,
    super.key,
    this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.bleed = false,
  });

  final String? title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget child;
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          DymBlockHeader(
            title: title!,
            subtitle: subtitle,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
        if (bleed)
          child
        else
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DymPageMetrics.gutter,
            ),
            child: child,
          ),
      ],
    );
  }
}

/// Rangée horizontale qui défile, alignée sur la marge de la page.
class DymShelf extends StatelessWidget {
  const new({
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    super.key,
    this.spacing = 12,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double height;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: DymPageMetrics.gutter),
        itemCount: itemCount,
        separatorBuilder: (_, _) => SizedBox(width: spacing),
        itemBuilder: itemBuilder,
      ),
    );
  }
}
