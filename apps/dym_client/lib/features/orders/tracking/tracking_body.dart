import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/orders/adjustments_view.dart';
import 'package:dym_client/features/orders/live_map_card.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/orders/orders_viewmodels.dart';
import 'package:dym_client/features/orders/tracking/tracking_order.dart';
import 'package:dym_client/features/orders/tracking/tracking_parts.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_order_live/dym_order_live.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Contenu du suivi, dans l'ordre des questions de la personne.
class TrackingBody extends StatelessWidget {
  const new({
    required this.vm,
    required this.order,
    this.live,
    this.onOrderChat,
    this.onReport,
    this.onDispute,
    this.onReview,
    this.onReordered,
    this.onChat,
    this.onCall,
    super.key,
    this.adjustments,
  });

  final TrackingViewModel vm;
  final CustomerOrder order;
  final OrderLiveService? live;
  final ValueChanged<String>? onOrderChat;
  final ValueChanged<String>? onChat;
  final ValueChanged<String>? onCall;
  final AdjustmentsService? adjustments;
  final Future<bool> Function(String orderId, String storeName)? onReport;
  final ValueChanged<String>? onDispute;
  final Future<bool> Function(String orderId, String storeName)? onReview;
  final VoidCallback? onReordered;

  Future<void> _confirmCancel(BuildContext context) async {
    final l10n = DymLocalizations.of(context);
    final yes = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.dym.colors.card,
      constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.trackCancelTitle,
                style: sheet.dym.text.title.copyWith(fontSize: 22),
              ),
              const SizedBox(height: DymTokenSpace.s2),
              Text(l10n.trackCancelBody),
              const SizedBox(height: DymTokenSpace.s4),
              DymButton(
                label: l10n.trackCancel,
                icon: Icons.close_rounded,
                variant: DymButtonVariant.destructive,
                onPressed: () => Navigator.pop(sheet, true),
              ),
              const SizedBox(height: DymTokenSpace.s3),
              DymButton(
                label: l10n.trackCancelKeep,
                variant: DymButtonVariant.secondary,
                onPressed: () => Navigator.pop(sheet, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (yes ?? false) await vm.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final active = order.status.isActive;
    final service = live;
    const gap = SizedBox(height: 20);
    final blocks = <Widget>[
      TrackingHeadline(vm: vm, order: order),
      if (order.status == OrderStatus.refused)
        CartIssue(
          label: l10n.trackRefused(
            refusalReasonLabel(l10n, order.statusReason),
          ),
        ),
      if (order.status == OrderStatus.cancelled &&
          order.cancelledBy == 'client')
        CartIssue(label: l10n.trackCancelledByYou, blocking: false),
      if (order.refundDue)
        CartIssue(label: l10n.trackRefundDue, blocking: false),
      if (vm.statusChanged)
        CartIssue(label: l10n.orderStatusChanged, blocking: false),
      if (vm.offline) CartIssue(label: l10n.errorOffline, blocking: false),
      ..._afterDelivery(context),
      if (HandoverCard.needed(vm, order)) ...[
        gap,
        HandoverCard(vm: vm, order: order, onCall: onCall),
      ],
      if (vm.showMap) ...[
        gap,
        if (service != null)
          // La clé garde la carte quand un message s'insère au-dessus d'elle :
          // sans réseau, une carte recréée resterait vide (spec 121).
          OrderLiveCard(
            key: const ValueKey('order-live'),
            service: service,
            orderId: order.id,
            stage: order.status,
            bare: true,
          )
        else
          LiveMapCard(key: const ValueKey('order-map'), vm: vm),
      ],
      const SizedBox(height: 28),
      TrackingOrder(
        vm: vm,
        order: order,
        photo: vm.service.storePhoto,
        onChat: active ? onChat : null,
      ),
      if (adjustments case final service?)
        OrderAdjustmentsPanel(
          key: ValueKey('adjust-${order.id}-${order.status.name}'),
          service: service,
          order: order,
          money: (minor) => vm.money(minor)?.format(),
        ),
      const SizedBox(height: 20),
      ..._more(context),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        // La clé du bloc passe à son enveloppe : c'est elle que la liste suit.
        for (final w in blocks) DymContentWidth.form(key: w.key, child: w),
      ],
    );
  }

  /// Commande finie : l'avis d'abord (action forte), puis refaire.
  List<Widget> _afterDelivery(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final review = onReview;
    final reordered = onReordered;
    final askReview = vm.canReview && review != null;
    return [
      if (askReview) ...[
        const SizedBox(height: 20),
        DymButton(
          label: l10n.reviewGive,
          icon: Icons.star_outline_rounded,
          onPressed: () async {
            if (await review(order.id, order.store.name)) await vm.refresh();
          },
        ),
      ] else if (vm.review case final given?)
        CartIssue(label: l10n.reviewThanks(given.rating), blocking: false),
      if (vm.canReorder && reordered != null) ...[
        SizedBox(height: askReview ? 10 : 20),
        DymButton(
          label: l10n.reorder,
          icon: Icons.replay_rounded,
          variant: askReview
              ? DymButtonVariant.secondary
              : DymButtonVariant.primary,
          loading: vm.reordering,
          onPressed: vm.reordering
              ? null
              : () async {
                  if (await vm.reorder()) reordered();
                },
        ),
        if (vm.reordered case ReorderResult(:final skipped)
            when skipped.isNotEmpty)
          CartIssue(
            label: l10n.reorderSkipped(skipped.join(', ')),
            blocking: false,
          ),
        if (vm.reordered case ReorderResult(added: 0))
          CartIssue(label: l10n.reorderNothing, blocking: false),
        if (vm.reorderFailure != null)
          CartIssue(
            label: vm.reorderFailure is NetworkFailure
                ? l10n.errorOffline
                : l10n.errorGeneric,
          ),
      ],
    ];
  }

  /// Étapes et gestes rares, en lignes.
  List<Widget> _more(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final active = order.status.isActive;
    final rows = <Widget>[
      if (active || order.status == OrderStatus.delivered)
        TrackingSteps(order: order),
      if (onOrderChat case final chat? when active && live != null)
        TrackingAction(
          icon: Icons.forum_outlined,
          label: l10n.orderLiveChat,
          onTap: () => chat(order.id),
        ),
      if (vm.showMap)
        TrackingAction(
          icon: Icons.ios_share_rounded,
          label: l10n.trackShare,
          onTap: vm.sharing
              ? null
              : () => unawaited(shareLiveTracking(context, vm)),
        ),
      if (vm.dispute != null && onDispute != null)
        TrackingAction(
          icon: Icons.report_problem_outlined,
          label: l10n.disputeSeeThread,
          onTap: () => onDispute!(order.id),
        )
      else if (vm.canReport && onReport != null)
        TrackingAction(
          icon: Icons.report_problem_outlined,
          label: l10n.disputeReport,
          onTap: () async {
            if (await onReport!(order.id, order.store.name)) await vm.refresh();
          },
        ),
      if (order.canCancel)
        TrackingAction(
          icon: Icons.close_rounded,
          label: l10n.trackCancel,
          destructive: true,
          onTap: vm.cancelling
              ? null
              : () => unawaited(_confirmCancel(context)),
        ),
    ];
    return [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) Divider(height: 1, color: c.hairline),
        row,
      ],
    ];
  }
}
