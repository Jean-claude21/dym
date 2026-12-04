import 'package:dym_core/dym_core.dart';
import 'package:dym_ui/src/foundation/money_text.dart';
import 'package:dym_ui/src/theme/dym_motion.dart';
import 'package:dym_ui/src/theme/dym_theme.dart';
import 'package:dym_ui/src/tokens/dym_tokens.g.dart';
import 'package:flutter/material.dart';

/// Mini-panier flottant vert profond, borné à `layout.floating-max`.
///
/// Caché à 0 article (glisse vers le bas), visible sinon (glisse vers le
/// haut). Le compteur rebondit à chaque changement du nombre d'articles.
class DymMiniCartBar extends StatefulWidget {
  /// Crée le mini-panier. [summary] est construit par l'appelant
  /// (ex. « 3 articles · 2 boutiques · 1 800 F CFA »).
  const new({
    required this.itemCount,
    required this.total,
    required this.summary,
    required this.actionLabel,
    required this.onTap,
    super.key,
    this.thumbnail,
  });

  /// Nombre d'articles (0 : caché).
  final int itemCount;

  /// Total affiché.
  final Money total;

  /// Résumé affiché.
  final String summary;

  /// Libellé de l'action (« Voir le panier »).
  final String actionLabel;

  /// Ouvre le panier.
  final VoidCallback onTap;

  /// Vignette (panier tressé).
  final ImageProvider? thumbnail;

  @override
  State<DymMiniCartBar> createState() => _DymMiniCartBarState();
}

class _DymMiniCartBarState extends State<DymMiniCartBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: DymMotion.medium,
  );

  @override
  void didUpdateWidget(DymMiniCartBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount &&
        widget.itemCount > 0 &&
        DymMotion.enabled(context)) {
      _bump.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.itemCount > 0;
    final duration = DymMotion.of(context, DymMotion.medium);
    // Ne s'étire pas sur grand écran : borné et centré (spec 002, FR-006).
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: DymTokenLayout.floatingMax),
        child: _bar(context, visible, duration),
      ),
    );
  }

  Widget _bar(BuildContext context, bool visible, Duration duration) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return AnimatedSlide(
      offset: visible ? Offset.zero : const Offset(0, 1.4),
      duration: duration,
      curve: visible ? DymMotion.emphasized : DymMotion.standard,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        child: IgnorePointer(
          ignoring: !visible,
          child: Semantics(
            container: true,
            onTap: widget.onTap,
            button: true,
            label: '${widget.summary}. ${widget.actionLabel}',
            excludeSemantics: true,
            child: Material(
              color: c.brand,
              borderRadius: BorderRadius.circular(DymTokenRadius.button),
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(DymTokenRadius.button),
                // Design « Raffiné » : une barre plate de 52, le résumé à
                // gauche, l'action et le total à droite.
                child: SizedBox(
                  height: 52,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: ScaleTransition(
                            // Rebond : 1 → 1,06 → 1, en un seul aller.
                            scale: TweenSequence<double>([
                              TweenSequenceItem(
                                tween: Tween(begin: 1, end: 1.06),
                                weight: 1,
                              ),
                              TweenSequenceItem(
                                tween: Tween(begin: 1.06, end: 1),
                                weight: 1,
                              ),
                            ]).animate(_bump),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              widget.summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.label.copyWith(
                                color: c.onBrand.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: DymTokenSpace.s2),
                        // Écran étroit ou gros total : l'action se réduit
                        // plutôt que de déborder.
                        Flexible(
                          flex: 2,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.actionLabel,
                                  style: t.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: c.onBrand,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                MoneyText(
                                  widget.total,
                                  size: 15,
                                  color: c.onBrand,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
