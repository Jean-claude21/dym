part of 'orders_views.dart';

/// « Paiement confirmé » ou « Cash à la livraison » : icône et texte.
class PaymentPill extends StatelessWidget {
  const new({required this.paid, super.key});

  final bool paid;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          paid ? Icons.check_circle_outline_rounded : Icons.payments_outlined,
          size: 18,
          color: c.textPrimary,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            paid ? l10n.paymentConfirmed : l10n.paymentCashOnDelivery,
            style: context.dym.text.label.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// Libellé d'un statut (retrait : « Récupérée »).
String vendorStatusLabel(DymLocalizations l10n, VendorOrder o) =>
    switch (o.status) {
      OrderStatus.pending => l10n.orderStatusPending,
      OrderStatus.accepted => l10n.orderStatusAccepted,
      OrderStatus.preparing => l10n.orderStatusPreparing,
      OrderStatus.ready => l10n.orderStatusReady,
      OrderStatus.outForDelivery => l10n.orderStatusOutForDelivery,
      OrderStatus.delivered =>
        o.fulfillment == Fulfillment.pickup
            ? l10n.orderStatusCollected
            : l10n.orderStatusDelivered,
      OrderStatus.refused => l10n.orderStatusRefused,
      OrderStatus.cancelled => l10n.orderStatusCancelled,
      OrderStatus.unknown => l10n.errorGeneric,
    };

/// Libellé d'un statut de la frise.
String statusOnlyLabel(
  DymLocalizations l10n,
  OrderStatus status,
  Fulfillment fulfillment,
) => switch (status) {
  OrderStatus.pending => l10n.orderStatusPending,
  OrderStatus.accepted => l10n.orderStatusAccepted,
  OrderStatus.preparing => l10n.orderStatusPreparing,
  OrderStatus.ready => l10n.orderStatusReady,
  OrderStatus.outForDelivery => l10n.orderStatusOutForDelivery,
  OrderStatus.delivered =>
    fulfillment == Fulfillment.pickup
        ? l10n.orderStatusCollected
        : l10n.orderStatusDelivered,
  OrderStatus.refused => l10n.orderStatusRefused,
  OrderStatus.cancelled => l10n.orderStatusCancelled,
  OrderStatus.unknown => l10n.errorGeneric,
};

/// Qui a fait le geste.
String actorLabel(DymLocalizations l10n, String role) => switch (role) {
  'vendor' => l10n.actorVendor,
  'client' => l10n.actorClient,
  'courier' => l10n.actorCourier,
  'admin' => l10n.actorAdmin,
  _ => l10n.actorSystem,
};

String reasonLabel(DymLocalizations l10n, RefusalReason? r) => switch (r) {
  RefusalReason.outOfStock => l10n.reasonOutOfStock,
  RefusalReason.tooBusy => l10n.reasonTooBusy,
  RefusalReason.noResponse => l10n.reasonNoResponse,
  RefusalReason.areaNotServed => l10n.reasonAreaNotServed,
  _ => l10n.reasonOther,
};

/// Libellé du geste qui mène à [to].
String stepLabel(DymLocalizations l10n, OrderStatus to, Fulfillment mode) =>
    switch (to) {
      OrderStatus.accepted => l10n.vendorAccept,
      OrderStatus.preparing => l10n.vendorStartPreparing,
      OrderStatus.ready => l10n.vendorMarkReady,
      OrderStatus.outForDelivery => l10n.vendorOutForDelivery,
      OrderStatus.delivered =>
        mode == Fulfillment.pickup
            ? l10n.vendorMarkCollected
            : l10n.vendorMarkDelivered,
      _ => l10n.vendorRefuse,
    };

IconData stepIcon(OrderStatus to) => switch (to) {
  OrderStatus.accepted => Icons.check_rounded,
  OrderStatus.preparing => Icons.soup_kitchen_rounded,
  OrderStatus.ready => Icons.shopping_bag_rounded,
  OrderStatus.outForDelivery => Icons.two_wheeler_rounded,
  OrderStatus.delivered => Icons.task_alt_rounded,
  _ => Icons.close_rounded,
};

String _title(DymLocalizations l10n, VendorOrder o) =>
    l10n.vendorOrderOf(o.customerFirstName ?? '…');

String _time(BuildContext context, DateTime at) =>
    TimeOfDay.fromDateTime(at.toLocal()).format(context);
