part of 'cart_widgets.dart';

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
