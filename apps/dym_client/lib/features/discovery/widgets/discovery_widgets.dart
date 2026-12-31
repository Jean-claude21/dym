import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/discovery_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

part 'discovery_labels.dart';
part 'store_widgets.dart';

/// Carte produit d'une grille (rayon, page boutique).
class ProductTile extends StatelessWidget {
  const new({
    required this.item,
    required this.service,
    required this.config,
    required this.onTap,
    super.key,
    this.tint,
    this.showStore = true,
  });

  final CatalogItem item;
  final DiscoveryService service;
  final CountryConfig? config;
  final VoidCallback onTap;
  final Color? tint;
  final bool showStore;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final price = moneyOf(config, item.displayPriceMinor);
    final unit = item.unitLabel?.resolve(locale) ?? '';
    final cart = CartScope.maybeOf(context);
    if (cart == null || !item.available) return _card(context, price, unit, 0);
    return ValueListenableBuilder(
      valueListenable: cart.service.cart,
      builder: (context, view, _) {
        // « + » ajoute toujours directement (première variante) ; toucher la
        // carte ouvre la fiche pour choisir une autre variante.
        final variant = item.defaultVariantId;
        return _card(
          context,
          price,
          unit,
          cartQuantityOf(view, variant),
          onQuantity: (q) {
            if (variant == null) {
              onTap(); // variante inconnue : choix sur la fiche
            } else if (cartQuantityOf(view, variant) == 0) {
              unawaited(addToCart(context, variant, quantity: q));
            } else {
              unawaited(cart.service.setQuantity(variant, q));
            }
          },
        );
      },
    );
  }

  Widget _card(
    BuildContext context,
    Money? price,
    String unit,
    int quantity, {
    ValueChanged<int>? onQuantity,
  }) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final origin = originOf(item.store.origin);
    return DymProductCard(
      quantity: quantity,
      onQuantityChanged: onQuantity,
      addLabel: l10n.cartAddShort,
      image: item.photoKey == null
          ? storeFallback(item.store.origin)
          : service.photo(item.photoKey!),
      name: item.name,
      // Plusieurs formats : « 2 formats », puis « dès 400 F CFA » (une fois).
      unit: item.variantCount > 1
          ? l10n.productFormats(item.variantCount)
          : unit,
      pricePrefix: item.variantCount > 1 ? l10n.productFromShort : null,
      price: price ?? Money.zero(config!.currency),
      decreaseLabel: l10n.productStockDecrease,
      increaseLabel: l10n.productStockIncrease,
      tint: tint,
      onTap: onTap,
      badge: switch ((item.available, item.endOfMarketPercent)) {
        (false, _) => DymPromoBadge(label: l10n.productOutOfStock),
        (true, final int percent) => DymPromoBadge(
          label: l10n.endOfMarketBadge(percent),
          tone: DymPromoTone.highlight,
        ),
        // Pré-commande : la date d'arrivage, connue de la boutique.
        _ => switch (arrivalLabel(context, item.arrivalOn)) {
          final label? => DymPromoBadge(label: label, tone: DymPromoTone.fresh),
          null => null,
        },
      },
      store: !showStore || origin == null
          ? null
          : DymProductStore(
              name: item.store.name,
              origin: origin,
              originLabel: originLabel(config, item.store.origin, locale),
              avatar: storeFallback(item.store.origin),
            ),
    );
  }
}

/// Produit en ligne (design « Épuré », planche 09) : photo carrée sur menthe,
/// nom, unité, prix à droite, « + » ou quantité au panier ; « Rupture » à la
/// place du « + ». Posé sur le fond, séparé par des filets.
class ProductRow extends StatelessWidget {
  const new({
    required this.item,
    required this.service,
    required this.config,
    required this.onTap,
    super.key,
    this.showStore = false,
  });

  final CatalogItem item;
  final DiscoveryService service;
  final CountryConfig? config;
  final VoidCallback onTap;
  final bool showStore;

  @override
  Widget build(BuildContext context) {
    final cart = CartScope.maybeOf(context);
    if (cart == null || !item.available) return _row(context, null, 0);
    return ValueListenableBuilder(
      valueListenable: cart.service.cart,
      builder: (context, view, _) {
        final variant = item.defaultVariantId;
        return _row(context, (q) {
          if (variant == null) {
            onTap(); // variante inconnue : choix sur la fiche
          } else if (cartQuantityOf(view, variant) == 0) {
            unawaited(addToCart(context, variant, quantity: q));
          } else {
            unawaited(cart.service.setQuantity(variant, q));
          }
        }, cartQuantityOf(view, variant));
      },
    );
  }

  Widget _row(BuildContext context, ValueChanged<int>? onQuantity, int inCart) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final price = moneyOf(config, item.displayPriceMinor);
    // Plusieurs formats : « 2 formats » à la place de l'unité, « dès » devant
    // le prix ; le prix et l'unité ne se contredisent plus.
    final formats = item.variantCount > 1;
    final unit = formats
        ? l10n.productFormats(item.variantCount)
        : item.unitLabel?.resolve(locale);
    final meta = [?unit, if (showStore) item.store.name].join(' · ');
    // Maquette m2 : nom, « le tas · boutique », prix ; « + » ou quantité.
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 88),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
          child: Row(
            children: [
              ProductThumb(
                image: item.photoKey == null
                    ? null
                    : service.photo(item.photoKey!),
                size: 72,
              ),
              const SizedBox(width: DymTokenSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.body.copyWith(fontWeight: FontWeight.w500),
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.label.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    if (item.endOfMarketPercent case final percent?)
                      Text(
                        l10n.endOfMarketBadge(percent),
                        style: t.label.copyWith(color: c.pimentStrong),
                      ),
                    if (price != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          if (formats) ...[
                            Text(
                              l10n.productFromShort,
                              style: t.label.copyWith(color: c.textSecondary),
                            ),
                            const SizedBox(width: 4),
                          ],
                          MoneyText(price, size: 16, color: c.textPrimary),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DymTokenSpace.s2),
              if (!item.available)
                DymPromoBadge(label: l10n.productOutOfStock)
              else if (onQuantity != null)
                DymCartControl(
                  quantity: inCart,
                  onChanged: onQuantity,
                  addLabel: '${l10n.cartAddShort} ${item.name}',
                  decreaseLabel: l10n.productStockDecrease,
                  increaseLabel: l10n.productStockIncrease,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// « + » carré à contour vert (décision 0024) dans une zone tactile de 48.
class RoundAddButton extends StatelessWidget {
  const new({required this.tooltip, required this.onPressed, super.key});

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: DymAddButton(onPressed: onPressed, semanticLabel: tooltip),
  );
}

/// Liste de produits à filets.
class ProductList extends StatelessWidget {
  const new({
    required this.items,
    required this.service,
    required this.config,
    required this.onOpen,
    super.key,
    this.showStore = false,
  });

  final List<CatalogItem> items;
  final DiscoveryService service;
  final CountryConfig? config;
  final ValueChanged<String> onOpen;
  final bool showStore;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Column(
      children: [
        for (final (i, item) in items.indexed) ...[
          if (i > 0) Divider(height: 1, color: c.hairline),
          ProductRow(
            item: item,
            service: service,
            config: config,
            showStore: showStore,
            onTap: () => onOpen(item.id),
          ),
        ],
      ],
    );
  }
}

/// Grille responsive de cartes produit.
class ProductGrid extends StatelessWidget {
  const new({
    required this.items,
    required this.service,
    required this.config,
    required this.onOpen,
    super.key,
    this.showStore = true,
  });

  final List<CatalogItem> items;
  final DiscoveryService service;
  final CountryConfig? config;
  final ValueChanged<String> onOpen;
  final bool showStore;

  @override
  Widget build(BuildContext context) {
    // Photos sur gris doux, toutes pareilles (design « Raffiné »).
    return LayoutBuilder(
      builder: (context, box) {
        const spacing = DymTokenSpace.s3;
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = DymLayout.columns(
          box.maxWidth,
          minTileWidth: 160 * scale,
          spacing: spacing,
          max: 5,
        );
        final width = (box.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: ProductTile(
                  item: item,
                  service: service,
                  config: config,
                  showStore: showStore,
                  onTap: () => onOpen(item.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Chargement, échec ou hors ligne d'un écran de découverte.
class DiscoveryState extends StatelessWidget {
  const new({
    required this.failure,
    required this.onRetry,
    super.key,
    this.goneMessage,
  });

  final Failure? failure;
  final VoidCallback onRetry;

  /// Message si la ressource n'existe plus (`NotFoundFailure`).
  final String? goneMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final current = failure;
    if (current == null) {
      return DymSkeleton(label: l10n.startupPreparing);
    }
    if (current is NotFoundFailure && goneMessage != null) {
      return DymStateView(
        kind: DymStateKind.empty,
        title: goneMessage!,
        message: '',
      );
    }
    final offline = current is NetworkFailure;
    return DymStateView(
      kind: offline ? DymStateKind.offline : DymStateKind.error,
      title: offline ? l10n.errorOffline : l10n.errorGeneric,
      message: l10n.errorLoadMessage,
      actionLabel: l10n.retry,
      onAction: onRetry,
    );
  }
}

/// Bouton rond blanc posé sur une photo (retour).
class PhotoButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Material(
      color: c.card,
      shape: const CircleBorder(),
      elevation: 1,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: c.textPrimary),
      ),
    );
  }
}
