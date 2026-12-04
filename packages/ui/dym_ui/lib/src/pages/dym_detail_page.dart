import 'package:dym_ui/src/pages/dym_page_frame.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:flutter/material.dart';

/// Un fait de la ligne de faits d'une fiche (« 4,8 · 126 avis »).
@immutable
class DymFact {
  const new({required this.value, required this.label, this.icon});

  final String value;
  final String label;
  final IconData? icon;
}

/// Modèle « Fiche » (boutique, produit, recette, commande) : grande image,
/// portrait de la vendeuse qui la chevauche, titre, ligne de faits, contenu,
/// une seule action en bas.
class DymDetailPage extends StatelessWidget {
  const new({
    required this.title,
    required this.children,
    super.key,
    this.cover,
    this.portrait,
    this.meta,
    this.facts = const [],
    this.headerAction,
    this.onBack,
    this.backLabel,
    this.coverActions = const [],
    this.bottom,
    this.floating,
    this.status = const DymPageReady(),
    this.coverAspectRatio = 16 / 9,
  });

  /// Grande image ; nulle : la page commence au titre.
  final ImageProvider? cover;
  final double coverAspectRatio;

  /// Portrait rond de la vendeuse, à cheval sur l'image.
  final ImageProvider? portrait;
  final String title;

  /// Ligne sous le titre (origine · quartier · horaires).
  final String? meta;
  final List<DymFact> facts;

  /// Action secondaire à droite, face au portrait (« Suivre »).
  final Widget? headerAction;
  final VoidCallback? onBack;
  final String? backLabel;

  /// Boutons ronds posés en haut à droite de l'image (chercher, partager).
  final List<Widget> coverActions;
  final List<Widget> children;
  final Widget? bottom;
  final Widget? floating;
  final DymPageStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final top = MediaQuery.paddingOf(context).top;
    final hasCover = cover != null;
    const portraitSize = 76.0;
    final head = <Widget>[
      if (hasCover)
        Stack(
          clipBehavior: Clip.none,
          children: [
            AspectRatio(
              aspectRatio: coverAspectRatio,
              child: Image(image: cover!, fit: BoxFit.cover),
            ),
            if (onBack != null)
              Positioned(
                left: 12,
                top: top + 8,
                child: DymRoundIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: backLabel,
                  onPressed: onBack!,
                ),
              ),
            Positioned(
              right: 12,
              top: top + 8,
              child: Row(
                children: [
                  for (final (i, a) in coverActions.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    a,
                  ],
                ],
              ),
            ),
            if (portrait != null)
              Positioned(
                left: DymPageMetrics.gutter,
                bottom: -portraitSize / 2,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: c.card,
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(
                    child: Image(
                      image: portrait!,
                      width: portraitSize,
                      height: portraitSize,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
          ],
        )
      else if (onBack != null)
        Padding(
          padding: EdgeInsets.only(top: top + 8, left: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: onBack,
              tooltip: backLabel,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          DymPageMetrics.gutter,
          8,
          DymPageMetrics.gutter,
          0,
        ),
        child: SizedBox(
          height: hasCover && portrait != null ? 48 : 0,
          child: Align(alignment: Alignment.centerRight, child: headerAction),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          DymPageMetrics.gutter,
          4,
          DymPageMetrics.gutter,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(title, style: t.display)),
            if (meta != null) ...[
              const SizedBox(height: 4),
              Text(
                meta!,
                style: t.label.copyWith(color: c.textSecondary, fontSize: 14),
              ),
            ],
            if (!hasCover && headerAction != null) ...[
              const SizedBox(height: 12),
              headerAction!,
            ],
            if (facts.isNotEmpty) ...[
              const SizedBox(height: 16),
              _Facts(facts: facts),
            ],
          ],
        ),
      ),
    ];
    final body = ListView(
      padding: EdgeInsets.only(
        bottom: floating == null ? 24 : DymPageMetrics.floatingClearance,
      ),
      children: [
        ...head,
        const SizedBox(height: 20),
        DymPageBody(
          status: status,
          child: Column(children: children),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: c.card,
      bottomNavigationBar: bottom,
      body: Stack(
        children: [
          Positioned.fill(child: body),
          if (floating != null)
            Positioned(left: 0, right: 0, bottom: 0, child: floating!),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const new({required this.facts});

  final List<DymFact> facts;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: [
          for (final f in facts)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (f.icon != null) ...[
                        Icon(f.icon, size: 16, color: c.textPrimary),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          f.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.price,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    f.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Bouton rond blanc posé sur une image (retour, chercher, partager).
class DymRoundIconButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.onPressed,
    super.key,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Material(
      color: c.card,
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, size: 22, color: c.textPrimary),
      ),
    );
  }
}
