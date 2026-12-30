import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

const List<OrderStatus> _sequence = [
  OrderStatus.pending,
  OrderStatus.accepted,
  OrderStatus.preparing,
  OrderStatus.ready,
  OrderStatus.outForDelivery,
  OrderStatus.delivered,
];

/// Étapes montrées à la cliente, selon la livraison ou le retrait.
List<OrderStatus> orderSteps(CustomerOrder order) =>
    order.fulfillment == Fulfillment.pickup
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

/// [step] est franchie.
bool orderReached(CustomerOrder order, OrderStatus step) =>
    _sequence.indexOf(step) <= _sequence.indexOf(order.status);

/// Avancement en segments : Accueil et suivi montrent la même chose.
class OrderSegments extends StatelessWidget {
  const new({required this.order, super.key});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final steps = orderSteps(order);
    final done = steps.where((s) => orderReached(order, s)).length;
    return Semantics(
      label: '$done / ${steps.length}',
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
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
    );
  }
}
