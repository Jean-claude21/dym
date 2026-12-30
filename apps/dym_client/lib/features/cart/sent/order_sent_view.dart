import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/cart/cart_viewmodels.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Écran 37 : commande envoyée (une commande par boutique, en attente
/// d'acceptation). Le suivi arrive avec order-lifecycle.
class OrderSentView extends StackedView<OrderSentViewModel> {
  const new({
    required this.service,
    required this.purchase,
    required this.onHome,
    super.key,
    this.onTrack,
  });

  final CartService service;
  final Purchase purchase;
  final VoidCallback onHome;

  /// Onglet « Commandes » (suivi).
  final VoidCallback? onTrack;

  @override
  OrderSentViewModel viewModelBuilder(BuildContext context) =>
      OrderSentViewModel(service: service, purchase: purchase);

  @override
  void onViewModelReady(OrderSentViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    OrderSentViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = viewModel;
    final p = vm.purchase;
    final address = p.address;
    final small = t.label.copyWith(color: c.textSecondary);
    final estimated = p.orders.any(
      (o) => o.etaAt != null && o.scheduledStart == null,
    );
    final children = <Widget>[
      const SizedBox(height: 40),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle),
          child: Icon(Icons.check_rounded, color: c.onBrand, size: 32),
        ),
      ),
      const SizedBox(height: 20),
      Semantics(
        header: true,
        liveRegion: true,
        child: Text(
          l10n.orderSentTitle,
          style: t.display.copyWith(fontSize: 30),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        l10n.orderSentSubtitle,
        style: t.body.copyWith(color: c.textSecondary),
      ),
      const SizedBox(height: 24),
      for (final (i, order) in p.orders.indexed) ...[
        if (i > 0) Divider(height: 1, color: c.hairline),
        _OrderRow(
          order: order,
          photo: switch (order.store.portraitKey) {
            final key? => service.photo(key),
            null => null,
          },
          total: vm.money(order.totalMinor),
        ),
      ],
      Divider(height: 1, color: c.hairline),
      const SizedBox(height: 12),
      SumRow(
        label: l10n.cartTotal,
        amount: vm.money(p.totalMinor),
        strong: true,
      ),
      Text(
        [
          if (p.isPaid)
            l10n.trackPaidWith(p.paymentMethod.label.resolve(locale))
          else
            p.paymentMethod.label.resolve(locale),
          if (address != null)
            l10n.orderDeliveryTo(
              addressTitle(l10n, address.kind, address.label),
            ),
        ].join(' · '),
        style: small,
      ),
      if (estimated) ...[
        const SizedBox(height: 12),
        Text(l10n.orderEtaEstimate, style: small),
      ],
    ];
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  for (final w in children) DymContentWidth.form(child: w),
                ],
              ),
            ),
            DymContentWidth.form(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (onTrack != null) ...[
                      DymButton(
                        label: l10n.orderTrackAction,
                        onPressed: onTrack,
                      ),
                      const SizedBox(height: 8),
                    ],
                    DymButton(
                      label: l10n.orderBackHome,
                      variant: onTrack == null
                          ? DymButtonVariant.primary
                          : DymButtonVariant.secondary,
                      onPressed: onHome,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une boutique de l'achat : quand elle livre, combien.
class _OrderRow extends StatelessWidget {
  const new({required this.order, required this.total, this.photo});

  final PurchaseOrder order;
  final ImageProvider? photo;
  final Money? total;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final pickup = order.fulfillment == Fulfillment.pickup;
    final start = order.scheduledStart;
    final end = order.scheduledEnd;
    final eta = order.etaAt;
    final when = start != null && end != null
        ? l10n.orderScheduled(
            shortDate(context, start),
            shortTime(context, start),
            shortTime(context, end),
          )
        : eta == null
        ? (pickup ? l10n.deliveryModePickup : l10n.deliveryModeDelivery)
        : pickup
        ? l10n.orderPickupAt(shortTime(context, eta))
        : l10n.orderEtaAt(shortTime(context, eta));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          StoreAvatar(origin: order.store.origin, size: 44, photo: photo),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(when, style: t.body.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  '${order.store.name} · ${l10n.orderItems(order.itemCount)}',
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (total case final amount?)
            MoneyText(amount, size: 16, color: c.textPrimary),
        ],
      ),
    );
  }
}
