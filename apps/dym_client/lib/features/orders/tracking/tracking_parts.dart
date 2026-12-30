import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/orders/orders_viewmodels.dart';
import 'package:dym_client/features/orders/tracking/order_progress.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// La réponse : quand la commande arrive ; sans heure, où elle en est.
class TrackingHeadline extends StatelessWidget {
  const new({required this.vm, required this.order, super.key});

  final TrackingViewModel vm;
  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final store = order.store.name;
    final pickup = order.fulfillment == Fulfillment.pickup;
    final (phase, hint) = switch (vm.phase) {
      TrackPhase.waiting => (
        l10n.trackPhaseWaiting,
        l10n.trackPhaseWaitingHint(store),
      ),
      TrackPhase.preparing => (
        l10n.trackPhasePreparing,
        l10n.trackPhasePreparingHint(store),
      ),
      TrackPhase.ready => (
        l10n.trackPhaseReady,
        pickup
            ? l10n.trackPhaseReadyPickupHint(store)
            : l10n.trackPhaseReadyHint,
      ),
      TrackPhase.onTheWay => (l10n.trackPhaseOnTheWay, null),
      TrackPhase.delivered => (
        pickup ? l10n.trackPhaseCollected : l10n.trackPhaseDelivered,
        l10n.trackPhaseDeliveredHint,
      ),
      TrackPhase.ended => (
        orderStatusLabel(l10n, order.status, fulfillment: order.fulfillment),
        null,
      ),
    };
    final eta = order.status.isActive ? order.etaAt : null;
    final left = vm.minutesLeft;
    // Avant l'accord de la boutique, l'heure n'est qu'une estimation : la
    // réponse est l'attente. Prête à retirer : c'est l'état qui compte.
    final timed =
        eta != null &&
        vm.phase != TrackPhase.waiting &&
        !(pickup && vm.phase == TrackPhase.ready);
    final time = eta == null ? '' : shortTime(context, eta);
    final when = pickup ? l10n.trackReadyAt(time) : l10n.trackArrives(time);
    final detail = timed
        ? [phase, if (left != null) l10n.trackInMinutes(left)].join(' · ')
        : [?hint, if (eta != null && !pickup) when].join('\n');
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              timed ? when : phase,
              style: t.display.copyWith(fontSize: 30),
            ),
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(detail, style: t.body.copyWith(color: c.textSecondary)),
          ],
          if (order.status.isActive) ...[
            const SizedBox(height: 16),
            OrderSegments(order: order),
          ],
        ],
      ),
    );
  }
}

/// La remise : qui livre, comment l'appeler, et le code à lui donner.
class HandoverCard extends StatelessWidget {
  const new({required this.vm, required this.order, super.key, this.onCall});

  final TrackingViewModel vm;
  final CustomerOrder order;
  final ValueChanged<String>? onCall;

  static OrderCourier? _courier(CustomerOrder order) =>
      order.status.isActive && order.fulfillment == Fulfillment.delivery
      ? order.courier
      : null;

  static bool needed(TrackingViewModel vm, CustomerOrder order) =>
      vm.handoverCode != null || _courier(order) != null;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final courier = _courier(order);
    final code = vm.handoverCode;
    final call = onCall;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(DymTokenRadius.card),
      ),
      child: Column(
        children: [
          if (courier != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: c.muted,
                    child: courier.name.isEmpty
                        ? Icon(Icons.two_wheeler_rounded, color: c.textPrimary)
                        : Text(
                            courier.name.characters.first.toUpperCase(),
                            style: t.title,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.trackCourier(courier.name),
                          style: t.body.copyWith(fontWeight: FontWeight.w700),
                        ),
                        SelectableText(
                          courier.phone,
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (call != null && courier.phone.isNotEmpty)
                    DymButton(
                      label: l10n.trackCallCourier,
                      icon: Icons.call_outlined,
                      compact: true,
                      expanded: false,
                      onPressed: () => call(courier.phone),
                    ),
                ],
              ),
            ),
          if (courier != null && code != null)
            Divider(height: 1, color: c.hairline),
          if (code != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.trackHandoverCode,
                          style: t.body.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          l10n.trackHandoverHint,
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    code,
                    style: t.display.copyWith(
                      fontSize: 28,
                      letterSpacing: 4,
                      color: c.brand,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Étapes datées, repliées : l'avancement est déjà en haut.
class TrackingSteps extends StatelessWidget {
  const new({required this.order, super.key});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final pickup = order.fulfillment == Fulfillment.pickup;
    final preparing =
        order.status == OrderStatus.accepted ||
        order.status == OrderStatus.preparing;
    String label(OrderStatus s) => switch (s) {
      OrderStatus.pending => l10n.trackSent,
      OrderStatus.accepted => l10n.trackConfirmed,
      OrderStatus.ready when pickup => l10n.orderStatusReady,
      OrderStatus.ready when preparing => l10n.orderStatusPreparing,
      OrderStatus.ready => l10n.trackPrepared,
      OrderStatus.outForDelivery => l10n.orderStatusOutForDelivery,
      _ => pickup ? l10n.orderStatusCollected : l10n.orderStatusDelivered,
    };
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(left: 36, bottom: 12),
        iconColor: c.textSecondary,
        collapsedIconColor: c.textSecondary,
        leading: Icon(Icons.schedule_rounded, color: c.textPrimary, size: 22),
        title: Transform.translate(
          offset: const Offset(-2, 0),
          child: Text(
            l10n.trackSeeSteps,
            style: t.body.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
        children: [
          for (final step in orderSteps(order))
            _Step(
              label: label(step),
              done: orderReached(order, step),
              at: step == OrderStatus.pending
                  ? order.createdAt
                  : order.reachedAt(step),
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const new({required this.label, required this.done, this.at});

  final String label;
  final bool done;
  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_rounded : Icons.remove_rounded,
            size: 18,
            color: done ? c.brand : c.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: t.body.copyWith(
                color: done ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
          if (at case final time?)
            Text(
              shortTime(context, time),
              style: t.label.copyWith(color: c.textSecondary),
            ),
        ],
      ),
    );
  }
}

/// Geste rare : une ligne.
class TrackingAction extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final color = destructive ? c.pimentStrong : c.textPrimary;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: context.dym.text.body.copyWith(
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
