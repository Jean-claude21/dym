import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Photos d'un ensemble de produits, côte à côte ; au-delà de [max], le
/// nombre restant. Rien sans photo.
class ProductPhotoRow extends StatelessWidget {
  const new({
    required this.photos,
    required this.total,
    super.key,
    this.size = 44,
    this.max = 4,
  });

  final List<ImageProvider> photos;

  /// Nombre d'articles de l'ensemble.
  final int total;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    final shown = photos.take(max).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final c = context.dym.colors;
    final rest = total - shown.length;
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in shown)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ProductThumb(image: p, size: size),
              ),
            if (rest > 0)
              Text(
                '+$rest',
                style: context.dym.text.label.copyWith(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Un ensemble de produits à refaire (liste, panier gardé) : nom, détail,
/// photos et le geste, sans cadre.
class ProductSetRow extends StatelessWidget {
  const new({
    required this.name,
    required this.meta,
    required this.photos,
    required this.total,
    required this.actionLabel,
    required this.onAction,
    required this.menu,
    super.key,
    this.fallback,
    this.note,
    this.loading = false,
  });

  final String name;
  final String meta;
  final List<ImageProvider> photos;
  final int total;

  /// Noms des articles, quand aucune photo n'existe.
  final String? fallback;

  /// Ce qui ne va pas (articles indisponibles).
  final String? note;
  final String actionLabel;
  final VoidCallback? onAction;
  final bool loading;
  final Widget menu;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: t.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(meta, style: t.label.copyWith(color: c.textSecondary)),
                    if (note case final n?)
                      Text(n, style: t.label.copyWith(color: c.pimentStrong)),
                  ],
                ),
              ),
              menu,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: photos.isEmpty
                    ? Text(
                        fallback ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(color: c.textSecondary),
                      )
                    : ProductPhotoRow(photos: photos, total: total),
              ),
              const SizedBox(width: 12),
              DymButton(
                label: actionLabel,
                variant: DymButtonVariant.secondary,
                compact: true,
                expanded: false,
                loading: loading,
                onPressed: onAction,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
