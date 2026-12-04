import 'package:dym_ui/src/pages/dym_page_frame.dart';
import 'package:flutter/material.dart';

/// Modèle « Plein écran » (vidéo, story, encaisser, nouvelle commande) : le
/// contenu prend tout l'écran ; une barre en haut, des actions sur le côté
/// et un bloc en bas, à portée du pouce. Un dégradé sombre garde les textes
/// lisibles sur l'image.
class DymImmersivePage extends StatelessWidget {
  const new({
    required this.background,
    super.key,
    this.top,
    this.side,
    this.bottom,
    this.scrim = true,
  });

  /// Vidéo, photo ou aplat.
  final Widget background;

  /// Barre du haut (onglets du fil, fermer).
  final Widget? top;

  /// Colonne d'actions à droite (j'aime, partager).
  final Widget? side;

  /// Bloc du bas (auteur, légende, produits, bouton).
  final Widget? bottom;

  /// Dégradés sombres en haut et en bas pour la lisibilité.
  final bool scrim;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          background,
          if (scrim) ...[
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 140,
              child: _Scrim(top: true),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 320,
              child: _Scrim(top: false),
            ),
          ],
          if (top != null)
            Positioned(
              left: 0,
              right: 0,
              top: pad.top + 4,
              child: IconTheme(
                data: const IconThemeData(color: Colors.white),
                child: top!,
              ),
            ),
          if (side != null)
            Positioned(
              right: 8,
              bottom: pad.bottom + 180,
              child: IconTheme(
                data: const IconThemeData(color: Colors.white, size: 28),
                child: side!,
              ),
            ),
          if (bottom != null)
            Positioned(
              left: DymPageMetrics.gutter,
              right: DymPageMetrics.gutter,
              bottom: pad.bottom + 16,
              child: bottom!,
            ),
        ],
      ),
    );
  }
}

class _Scrim extends StatelessWidget {
  const new({required this.top});

  final bool top;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: const [Color(0x99000000), Color(0x00000000)],
          ),
        ),
      ),
    );
  }
}
