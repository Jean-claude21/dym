import 'package:dym_ui/src/tokens/dym_tokens.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Logo DYM (sac sur fond vert, `docs/design/marque/icone-dym.svg`), coins
/// arrondis comme une icône d'app.
class DymLogoMark extends StatelessWidget {
  const new({super.key, this.size = 32, this.semanticLabel});

  final double size;

  /// Nom lu par le lecteur d'écran ; `null` : décoratif.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final mark = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: SvgPicture.asset(
        'assets/brand/icone.svg',
        package: 'dym_ui',
        width: size,
        height: size,
      ),
    );
    return semanticLabel == null
        ? ExcludeSemantics(child: mark)
        : Semantics(image: true, label: semanticLabel, child: mark);
  }
}

/// Logo DYM au trait (décision 0024) : le sac sans les feuilles, en vert,
/// suivi du mot « DYM ». Pour fond blanc (splash, en-têtes).
class DymLogo extends StatelessWidget {
  const new({super.key, this.height = 32, this.color, this.wordmark = true});

  /// Hauteur du sac ; le mot suit la même hauteur.
  final double height;

  /// Couleur du trait et du mot ; par défaut le vert DYM.
  final Color? color;

  /// Affiche le mot « DYM » à droite du sac.
  final bool wordmark;

  static String _svg(String hex) =>
      '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="44 0 196 216">
  <g fill="none" stroke="$hex" stroke-linecap="round" stroke-linejoin="round" stroke-width="11">
    <polygon points="89,50 194,50 230,208 53,208"/>
    <polyline points="89,50 142,111 194,50"/>
    <polyline points="142,111 142,208"/>
    <path d="M116,65 L116,36 C116,6 168,6 168,36 L168,65"/>
  </g>
</svg>''';

  @override
  Widget build(BuildContext context) {
    final c = color ?? DymTokenColors.brandPrimary;
    final hex =
        '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final bag = SvgPicture.string(_svg(hex), height: height);
    return Semantics(
      label: 'DYM',
      image: true,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            bag,
            if (wordmark) ...[
              SizedBox(width: height * 0.28),
              Text(
                'DYM',
                style: TextStyle(
                  fontFamily: DymTokenFonts.display,
                  package: DymTokenFonts.package,
                  fontWeight: FontWeight.w700,
                  fontSize: height * 0.92,
                  height: 1,
                  letterSpacing: -height * 0.02,
                  color: c,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
