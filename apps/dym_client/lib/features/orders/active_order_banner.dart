import 'dart:async';

import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Commande en cours (design « Raffiné », maquette d'accueil) : la commande
/// active la plus récente, son statut, l'heure prévue, les étapes franchies,
/// le code de remise à donner au livreur DYM et l'appel du livreur. Un toucher
/// ouvre le suivi. Rien n'est affiché sans commande active ni en cas d'échec.
class ActiveOrderBanner extends StatefulWidget {
  const new({
    required this.service,
    required this.onOpen,
    super.key,
    this.onCall,
    this.orderId,
  });

  /// Commande précise (fil d'une commande) ; nulle : la plus récente active.
  final String? orderId;

  final OrdersService service;
  final ValueChanged<String> onOpen;

  /// Appel du livreur (numéro) ; absent : pas de bouton.
  final ValueChanged<String>? onCall;

  @override
  State<ActiveOrderBanner> createState() => _ActiveOrderBannerState();
}

class _ActiveOrderBannerState extends State<ActiveOrderBanner> {
  CustomerOrder? _order;
  String? _code;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final result = await widget.service.orders();
    if (!mounted) return;
    if (result case Ok(:final value)) {
      final active =
          value
              .where(
                (o) =>
                    o.status.isActive &&
                    (widget.orderId == null || o.id == widget.orderId),
              )
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final order = active.firstOrNull;
      // Code de remise (spec 042) : livraison seulement.
      final code = order != null && order.fulfillment == Fulfillment.delivery
          ? (await widget.service.handoverCode(order.id)).valueOrNull
          : null;
      if (mounted) {
        setState(() {
          _order = order;
          _code = code;
        });
      }
    }
  }

  /// Étapes du suivi (mêmes que l'écran de suivi) et nombre de franchies.
  (int, int) _steps(CustomerOrder order) {
    const sequence = [
      OrderStatus.pending,
      OrderStatus.accepted,
      OrderStatus.preparing,
      OrderStatus.ready,
      OrderStatus.outForDelivery,
      OrderStatus.delivered,
    ];
    final steps = order.fulfillment == Fulfillment.pickup
        ? const [
            OrderStatus.pending,
            OrderStatus.accepted,
            OrderStatus.ready,
            OrderStatus.delivered,
          ]
        : const [
            OrderStatus.pending,
            OrderStatus.accepted,
            OrderStatus.ready,
            OrderStatus.outForDelivery,
            OrderStatus.delivered,
          ];
    final reached = sequence.indexOf(order.status);
    final done = steps.where((s) => sequence.indexOf(s) <= reached).length;
    return (done, steps.length);
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    if (order == null) return const SizedBox.shrink();
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final eta = order.scheduledStart ?? order.etaAt;
    final status = orderStatusLabel(
      l10n,
      order.status,
      fulfillment: order.fulfillment,
    );
    // Maquette m1 de la galerie : le statut en titre, puis boutique et heure.
    // En route avec un livreur connu : « Kossi arrive ».
    final title =
        order.status == OrderStatus.outForDelivery &&
            (order.courier?.name.isNotEmpty ?? false)
        ? l10n.homeCourierComing(order.courier!.name)
        : status;
    final meta = [
      order.store.name,
      if (eta != null) l10n.orderEtaAt(shortTime(context, eta)),
    ].join(' · ');
    final (done, total) = _steps(order);
    final code = _code;
    final spaced = code?.split('').join(' ') ?? '';
    final courier = order.courier;
    final call = widget.onCall;
    final canCall =
        call != null &&
        courier != null &&
        courier.phone.isNotEmpty &&
        order.fulfillment == Fulfillment.delivery;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            container: true,
            label: '${l10n.homeActiveOrder}. $title. $meta',
            excludeSemantics: true,
            child: InkWell(
              onTap: () => widget.onOpen(order.id),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(DymTokenRadius.card),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 0),
                child: Row(
                  children: [
                    ClipOval(
                      child: ColoredBox(
                        color: c.muted,
                        child: Image(
                          image: DymSizedImage.sized(
                            context,
                            storeFallback(order.store.origin),
                            44,
                          ),
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.body.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.label.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.textSecondary),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Semantics(
              label: '$done / $total',
              child: Row(
                children: [
                  for (var i = 0; i < total; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: i < done ? c.brand : c.hairline,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (code != null || canCall)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Row(
                children: [
                  if (code != null)
                    Semantics(
                      label: '${l10n.trackHandoverCode} $spaced',
                      excludeSemantics: true,
                      child: Row(
                        children: [
                          Text(l10n.trackHandoverCode, style: t.label),
                          const SizedBox(width: 8),
                          Text(
                            spaced,
                            style: t.price.copyWith(
                              color: c.brand,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  if (canCall)
                    DymButton(
                      label: l10n.trackCallCourier,
                      icon: Icons.call_outlined,
                      variant: DymButtonVariant.secondary,
                      expanded: false,
                      compact: true,
                      onPressed: () => call(courier.phone),
                    ),
                ],
              ),
            )
          else
            const SizedBox(height: 16),
        ],
      ),
    );
  }
}
