import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_order_live/dym_order_live.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/orders/adjustments_panel.dart';
import 'package:dym_vendor/features/orders/couriers_view.dart';
import 'package:dym_vendor/features/orders/orders_service.dart';
import 'package:dym_vendor/features/orders/orders_viewmodels.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'order_detail_view.dart';
part 'order_disputes.dart';
part 'order_labels.dart';
part 'order_sheets.dart';

/// Chargement, échec ou hors ligne d'un écran de commandes.
class _State extends StatelessWidget {
  const new({required this.failure, required this.onRetry});

  final Failure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final current = failure;
    if (current == null) {
      return Center(
        child: Semantics(
          label: l10n.startupPreparing,
          child: CircularProgressIndicator(color: c.brand),
        ),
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

/// « Réponds avant 13:35 · 18 min restantes » (spec 075) ; rouge
/// sous 5 minutes.
class RespondCountdown extends StatelessWidget {
  const new({required this.respondBy, required this.minutesLeft, super.key});

  final DateTime respondBy;
  final int? minutesLeft;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final left = minutesLeft;
    final urgent = left != null && left <= 5;
    final fg = urgent ? c.pimentStrong : c.originMaisonFg;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.timer_outlined, size: 16, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              [
                l10n.vendorRespondBefore(_time(context, respondBy)),
                if (left != null) l10n.vendorMinutesLeft(left),
              ].join(' · '),
              style: t.label.copyWith(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ 41

/// Écran 41 : commandes de la boutique (payées ou en cash), les plus récentes
/// d'abord ; relues toutes les 20 s.
class OrdersView extends StackedView<OrdersViewModel> {
  const new({
    required this.service,
    required this.onOpen,
    super.key,
    this.clock = DateTime.now,
  });

  final OrdersService service;
  final ValueChanged<String> onOpen;

  /// Heure courante (compte à rebours) ; fixée en test.
  final DateTime Function() clock;

  @override
  OrdersViewModel viewModelBuilder(BuildContext context) =>
      OrdersViewModel(service: service)..clock = clock;

  @override
  void onViewModelReady(OrdersViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    OrdersViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    // Nouvelle commande : alerte plein écran sur tous les onglets
    // (`NewOrderAlertHost`, spec 075).
    final vm = viewModel;
    if (!vm.ready) {
      return SafeArea(
        child: _State(failure: vm.isBusy ? null : vm.failure, onRetry: vm.load),
      );
    }
    return SafeArea(
      child: RefreshIndicator(
        color: c.brand,
        onRefresh: vm.refresh,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            DymLayout.gutter(context),
            16,
            DymLayout.gutter(context),
            24,
          ),
          children: [
            DymContentWidth.form(
              child: Text(
                l10n.navOrders,
                style: t.display.copyWith(fontSize: 30),
              ),
            ),
            if (vm.offline)
              DymContentWidth.form(
                child: Padding(
                  padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                  child: Text(
                    l10n.errorOffline,
                    style: t.label.copyWith(color: c.textSecondary),
                  ),
                ),
              ),
            const SizedBox(height: DymTokenSpace.s2),
            DymContentWidth.form(
              child: Wrap(
                runSpacing: DymTokenSpace.s2,
                spacing: DymTokenSpace.s2,
                children: [
                  for (final (scope, label) in [
                    (
                      VendorOrderScope.newOrders,
                      vm.newCount == 0
                          ? l10n.vendorScopeNew
                          : '${l10n.vendorScopeNew} (${vm.newCount})',
                    ),
                    (VendorOrderScope.active, l10n.vendorScopeActive),
                    (VendorOrderScope.done, l10n.vendorScopeDone),
                  ])
                    DymFilterChip(
                      label: label,
                      selected: vm.scope == scope,
                      onTap: () => vm.selectScope(scope),
                    ),
                ],
              ),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            if (vm.orders.isEmpty)
              DymContentWidth.form(
                child: DymStateView(
                  kind: DymStateKind.empty,
                  title: l10n.ordersEmptyTitle,
                  message: l10n.ordersEmptyMessage,
                ),
              ),
            for (final (i, o) in vm.orders.indexed) ...[
              if (i > 0)
                DymContentWidth.form(
                  child: Divider(height: 1, color: c.hairline),
                ),
              DymContentWidth.form(
                child: _OrderCard(
                  order: o,
                  total: vm.money(o.totalMinor),
                  now: vm.clock(),
                  onTap: () => onOpen(o.id),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const new({
    required this.order,
    required this.total,
    required this.now,
    required this.onTap,
  });

  final VendorOrder order;
  final Money? total;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final mode = order.fulfillment == Fulfillment.delivery
        ? l10n.deliveryModeDelivery
        : l10n.deliveryModePickup;
    final place = [
      ?order.zoneName,
      l10n.vendorOrderReceivedAt(_time(context, order.createdAt)),
      if ((order.scheduledStart, order.scheduledEnd) case (
        final start?,
        final end?,
      ))
        l10n.vendorOrderScheduled(
          MaterialLocalizations.of(context).formatShortDate(start.toLocal()),
          _time(context, start),
          _time(context, end),
        ),
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Une réponse attendue se lit en premier.
            if (order.respondBy case final by?)
              RespondCountdown(
                respondBy: by,
                minutesLeft: order.minutesToRespond(now),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(_title(l10n, order), style: t.title)),
                if (total != null)
                  MoneyText(total!, size: 18, color: c.textPrimary),
              ],
            ),
            Text(
              [
                l10n.orderItems(order.itemCount),
                mode,
                if (order.status != OrderStatus.pending)
                  vendorStatusLabel(l10n, order),
              ].join(' · '),
              style: t.body.copyWith(color: c.textSecondary),
            ),
            Text(place, style: t.label.copyWith(color: c.textSecondary)),
            const SizedBox(height: DymTokenSpace.s1),
            PaymentPill(paid: order.isPaid),
          ],
        ),
      ),
    );
  }
}
