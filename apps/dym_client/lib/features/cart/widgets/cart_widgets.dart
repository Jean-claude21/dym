import 'dart:async';

import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/cart/cart_viewmodels.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Rend le panier accessible aux écrans de découverte (ajout, mini-panier).
/// Absent (galerie, tests de découverte) : pas d'ajout ni de mini-panier.
class CartScope extends InheritedWidget {
  const new({
    required this.service,
    required this.onOpenCart,
    required super.child,
    super.key,
  });

  final CartService service;

  /// Ouvre le panier (écran 05).
  final VoidCallback onOpenCart;

  static CartScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CartScope>();

  @override
  bool updateShouldNotify(CartScope oldWidget) =>
      service != oldWidget.service || onOpenCart != oldWidget.onOpenCart;
}

/// Bouton panier de l'en-tête (spec 026) : nombre d'articles, ouverture en
/// un geste. Absent hors de la portée du panier.
class CartButton extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = CartScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    return ValueListenableBuilder<CartView>(
      valueListenable: scope.service.cart,
      builder: (context, cart, _) {
        final count = cart.itemCount;
        return IconButton(
          tooltip: l10n.cartTitle,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: scope.onOpenCart,
          icon: Badge(
            isLabelVisible: count > 0,
            backgroundColor: c.piment,
            label: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Text('$count', key: ValueKey(count)),
            ),
            child: Icon(Icons.shopping_basket_rounded, color: c.brandDeep),
          ),
        );
      },
    );
  }
}

/// Ajoute une variante depuis un écran de découverte ; message en cas de
/// refus (rupture, autre pays, hors ligne).
Future<void> addToCart(
  BuildContext context,
  String variantId, {
  int quantity = 1,
  bool confirm = false,
}) async {
  final scope = CartScope.maybeOf(context);
  if (scope == null) return;
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final result = await scope.service.add(variantId, quantity: quantity);
  if (result.isOk) unawaited(HapticFeedback.lightImpact());
  final message = switch (result) {
    Ok() => confirm ? l10n.cartAdded : null,
    // Visiteuse : la connexion s'ouvre, sans message.
    Err(failure: UnauthenticatedFailure()) => null,
    Err(failure: NetworkFailure()) => l10n.errorOffline,
    Err(failure: ValidationFailure(message: 'other_country')) =>
      l10n.cartOtherCountry,
    Err(failure: ValidationFailure()) => l10n.cartUnavailable,
    Err() => l10n.errorGeneric,
  };
  if (message != null) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Quantité d'une variante dans le panier courant.
int cartQuantityOf(CartView cart, String? variantId) {
  if (variantId == null) return 0;
  for (final store in cart.stores) {
    for (final line in store.lines) {
      if (line.variantId == variantId) return line.quantity;
    }
  }
  return 0;
}

/// Mini-panier flottant (caché à 0 article), borné par `DymMiniCartBar`.
class MiniCart extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = CartScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    final l10n = DymLocalizations.of(context);
    return ValueListenableBuilder<CartView>(
      valueListenable: scope.service.cart,
      builder: (context, cart, _) {
        final currency = cart.currency?.toCurrency();
        if (currency == null) return const SizedBox.shrink();
        return DymMiniCartBar(
          itemCount: cart.itemCount,
          total: Money(cart.totalMinor, currency),
          summary: l10n.shoppingItemsCount(cart.itemCount),
          actionLabel: l10n.cartView,
          onTap: scope.onOpenCart,
        );
      },
    );
  }
}

/// Mini-panier sur un pied blanc : rien ne dépasse sous la barre.
class DockedMiniCart extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = CartScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    final c = context.dym.colors;
    return ValueListenableBuilder<CartView>(
      valueListenable: scope.service.cart,
      child: const MiniCart(),
      builder: (context, cart, child) => cart.itemCount == 0
          ? child!
          : DecoratedBox(
              decoration: BoxDecoration(
                color: c.background,
                border: Border(top: BorderSide(color: c.hairline)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: child,
              ),
            ),
    );
  }
}

/// Écran avec le mini-panier posé en bas du contenu.
class WithMiniCart extends StatelessWidget {
  const new({required this.child, super.key, this.hidden});

  final Widget child;

  /// `true` : mini-panier caché (une autre action verte est à l'écran).
  final ValueListenable<bool>? hidden;

  @override
  Widget build(BuildContext context) {
    const cart = Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: DockedMiniCart(),
    );
    return Stack(
      children: [
        Positioned.fill(child: child),
        if (hidden case final hidden?)
          ValueListenableBuilder<bool>(
            valueListenable: hidden,
            // Caché : un enfant positionné aussi, sinon la pile prend la
            // taille de cet enfant vide (0 × 0) et cache l'écran.
            builder: (context, value, _) => value
                ? const Positioned(left: 0, bottom: 0, child: SizedBox.shrink())
                : cart,
          )
        else
          cart,
      ],
    );
  }
}

/// En-tête des écrans du panier : retour, titre, sous-titre.
class CartHeader extends StatelessWidget {
  const new({
    required this.title,
    required this.onBack,
    super.key,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;

  /// Action à droite du titre (menu « ⋯ » du panier).
  final Widget? trailing;

  /// Retour ; nul dans l'onglet « Panier » (pas de bouton).
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    // Design « Épuré » : retour seul sur sa ligne, titre aligné à gauche.
    return DymContentWidth(
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, onBack == null ? 16 : 0, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (onBack case final back?)
              IconButton(
                tooltip: l10n.authBack,
                onPressed: back,
                icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: onBack == null
                                ? t.display
                                : t.display.copyWith(fontSize: 26),
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: t.label.copyWith(
                              color: c.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte blanche à filet des écrans du panier (design « Épuré »).
class CartCard extends StatelessWidget {
  const new({required this.child, super.key, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(DymTokenSpace.s3),
    decoration: BoxDecoration(
      color: color ?? context.dym.colors.card,
      borderRadius: BorderRadius.circular(DymTokenRadius.tile),
      border: color == null
          ? Border.all(color: context.dym.colors.hairline)
          : null,
    ),
    child: child,
  );
}

/// Rond d'une boutique (maquettes « Raffiné ») : illustration de son
/// origine, comme dans le panier.
class StoreAvatar extends StatelessWidget {
  const new({required this.origin, super.key, this.size = 36, this.photo});

  final String? origin;
  final double size;

  /// Portrait de la vendeuse (revue O7) ; absent ou en échec : illustration.
  final ImageProvider? photo;

  @override
  Widget build(BuildContext context) {
    final fallback = Image(
      image: DymSizedImage.sized(context, storeFallback(origin), size),
      width: size,
      height: size,
      fit: BoxFit.cover,
    );
    return ClipOval(
      child: ColoredBox(
        color: context.dym.colors.muted,
        child: switch (photo) {
          final p? => Image(
            image: p,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          ),
          null => fallback,
        },
      ),
    );
  }
}

/// Vignette produit carrée sur menthe (rayon 10) ; icône si pas de photo.
class ProductThumb extends StatelessWidget {
  const new({required this.image, super.key, this.size = 56});

  final ImageProvider? image;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final placeholder = Icon(
      Icons.eco_outlined,
      color: c.textSecondary,
      size: size * 0.42,
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.muted,
        borderRadius: BorderRadius.circular(DymTokenRadius.image),
      ),
      child: switch (image) {
        // Décodée à sa taille d'affichage (vignette ≤ 64 px).
        final img? => Image(
          image: DymSizedImage.sized(context, img, size),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => placeholder,
        ),
        null => placeholder,
      },
    );
  }
}

/// Pastille d'alerte (rupture, boutique fermée…) : icône + texte.
class CartIssue extends StatelessWidget {
  const new({required this.label, super.key, this.blocking = true});

  final String label;
  final bool blocking;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final color = blocking ? c.pimentStrong : c.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            blocking ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: DymTokenSpace.s1),
          Expanded(
            child: Text(
              label,
              style: context.dym.text.label.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Libellé d'un problème de ligne.
String lineIssueLabel(DymLocalizations l10n, CartLine line, CartLineIssue i) =>
    switch (i) {
      CartLineIssue.unavailable => l10n.cartIssueUnavailable,
      CartLineIssue.stock => l10n.cartIssueStock(line.stockQuantity ?? 0),
      CartLineIssue.priceChanged => l10n.cartIssuePriceChanged,
      CartLineIssue.unknown => l10n.errorGeneric,
    };

/// Libellé d'un problème de boutique.
String storeIssueLabel(DymLocalizations l10n, CartStoreIssue i) => switch (i) {
  CartStoreIssue.suspended => l10n.cartIssueSuspended,
  CartStoreIssue.closed => l10n.cartIssueClosed,
  CartStoreIssue.notDelivered => l10n.cartIssueNotDelivered,
  CartStoreIssue.pickupUnavailable => l10n.cartIssuePickupUnavailable,
  CartStoreIssue.paymentNotAccepted => l10n.cartIssuePaymentNotAccepted,
  CartStoreIssue.unknown => l10n.errorGeneric,
};

/// Message d'un refus de commande.
String orderErrorLabel(DymLocalizations l10n, OrderError error) =>
    switch (error) {
      OrderError.empty => l10n.orderErrorEmpty,
      OrderError.blocked => l10n.cartBlocked,
      OrderError.addressRequired => l10n.orderErrorAddressRequired,
      OrderError.totalChanged => l10n.orderErrorTotalChanged,
      OrderError.paymentUnavailable => l10n.orderErrorPaymentUnavailable,
      OrderError.ownStore => l10n.orderErrorOwnStore,
      OrderError.walletInsufficient => l10n.orderErrorWalletInsufficient,
      OrderError.childLimit => l10n.peopleChildLimit,
      OrderError.childCategory => l10n.peopleChildCategory,
      OrderError.slotRequired => l10n.orderErrorSlotRequired,
      OrderError.slotInvalid => l10n.orderErrorSlotInvalid,
      OrderError.slotClosed => l10n.orderErrorSlotClosed,
      OrderError.offline => l10n.errorOffline,
      OrderError.generic => l10n.errorGeneric,
    };

/// Nom affiché d'une adresse (libellé libre, sinon son type).
String addressTitle(DymLocalizations l10n, AddressKind kind, String? label) =>
    label ??
    switch (kind) {
      AddressKind.home => l10n.addressKindHome,
      AddressKind.work => l10n.addressKindWork,
      AddressKind.other => l10n.addressKindOther,
    };

/// Icône d'un type d'adresse.
IconData addressIcon(AddressKind kind) => switch (kind) {
  AddressKind.home => Icons.home_rounded,
  AddressKind.work => Icons.work_rounded,
  AddressKind.other => Icons.location_on_rounded,
};

/// Ligne « libellé … montant » d'un récapitulatif.
class SumRow extends StatelessWidget {
  const new({
    required this.label,
    this.amount,
    super.key,
    this.strong = false,
    this.text,
  });

  final String label;
  final Money? amount;
  final bool strong;

  /// Valeur en toutes lettres (« Gratuit ») à la place d'un montant.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: strong
                  ? t.body.copyWith(fontWeight: FontWeight.w700)
                  : t.body.copyWith(color: c.textSecondary),
            ),
          ),
          if (amount != null)
            MoneyText(amount!, size: strong ? 18 : 15, color: c.textPrimary)
          else if (text case final value?)
            Text(
              value,
              style: t.label.copyWith(
                fontSize: 15,
                color: c.brandDeep,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}
