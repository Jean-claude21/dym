import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/orders/orders_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Ce qui a été commandé : la boutique (et lui écrire), les articles avec
/// leur photo, les montants de la base.
class TrackingOrder extends StatelessWidget {
  const new({
    required this.vm,
    required this.order,
    required this.photo,
    super.key,
    this.onChat,
  });

  final TrackingViewModel vm;
  final CustomerOrder order;

  /// Photo publique d'une clé ; nulle : pas de photo.
  final ImageProvider? Function(String? key) photo;

  /// Écrire à la boutique (son identifiant) ; nul : masqué.
  final ValueChanged<String>? onChat;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final store = order.store;
    final small = t.label.copyWith(color: c.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            StoreAvatar(
              origin: store.origin,
              size: 44,
              photo: photo(store.portraitKey),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(store.name, style: t.title),
                  Text(
                    l10n.trackOrderedOn(
                      MaterialLocalizations.of(context)
                          .formatShortMonthDay(order.createdAt.toLocal()),
                      shortTime(context, order.createdAt),
                    ),
                    style: small,
                  ),
                ],
              ),
            ),
            if (onChat case final chat?)
              IconButton(
                tooltip: l10n.chatWriteToStore,
                onPressed: () => chat(store.id),
                icon: Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: c.textPrimary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final line in order.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ProductThumb(image: photo(line.photoKey), size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.name, style: t.body),
                      Text(
                        [
                          '${line.quantity} ×',
                          line.variantLabel ??
                              line.unitLabel?.resolve(locale) ??
                              vm.money(line.unitPriceMinor)?.format() ??
                              '',
                        ].join(' '),
                        style: small,
                      ),
                    ],
                  ),
                ),
                if (vm.money(line.amountMinor) case final amount?)
                  MoneyText(amount, size: 15, color: c.textPrimary),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Divider(height: 1, color: c.hairline),
        const SizedBox(height: 10),
        SumRow(label: l10n.cartSubtotal, amount: vm.money(order.subtotalMinor)),
        if (order.fulfillment == Fulfillment.pickup)
          SumRow(label: l10n.trackPickupFee, text: l10n.trackFree)
        else if (order.deliveryFeeMinor == 0)
          SumRow(label: l10n.cartDelivery, text: l10n.trackFree)
        else
          SumRow(
            label: l10n.cartDelivery,
            amount: vm.money(order.deliveryFeeMinor),
          ),
        const SizedBox(height: 4),
        // Une seule ligne forte : le total, ou ce qu'il faut préparer.
        SumRow(
          label: order.payOnDelivery ? l10n.trackPayOnDelivery : l10n.cartTotal,
          amount: vm.money(order.totalMinor),
          strong: true,
        ),
        if (order.paymentMethod case final method? when !order.payOnDelivery)
          Text(
            order.paymentStatus == PaymentStatus.paid
                ? l10n.trackPaidWith(method.label.resolve(locale))
                : l10n.trackPayWith(method.label.resolve(locale)),
            style: small,
          ),
      ],
    );
  }
}
