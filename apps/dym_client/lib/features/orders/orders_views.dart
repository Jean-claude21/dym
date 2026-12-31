import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/cart/widgets/product_photos.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/orders/orders_service.dart';
import 'package:dym_client/features/orders/orders_viewmodels.dart';
import 'package:dym_client/features/orders/tracking/order_progress.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

export 'tracking/tracking_view.dart';

part 'notifications_views.dart';

/// Pastille de statut (en cours : menthe ; acceptée : vert ; livrée :
/// neutre ; refusée ou annulée : piment clair).
class OrderStatusPill extends StatelessWidget {
  const new({required this.status, required this.fulfillment, super.key});

  final OrderStatus status;
  final Fulfillment fulfillment;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    // Même poids pour tous les statuts (revue O6) : teinte pâle, texte foncé.
    final (fill, ink) = switch (status) {
      OrderStatus.delivered => (c.muted, c.textSecondary),
      OrderStatus.refused || OrderStatus.cancelled => (
        c.pimentStrong.withValues(alpha: 0.12),
        c.pimentStrong,
      ),
      _ => (c.tintVertTendre, c.brandDeep),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DymTokenSpace.s2,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(DymTokenRadius.chip),
      ),
      child: Text(
        orderStatusLabel(l10n, status, fulfillment: fulfillment),
        style: context.dym.text.label.copyWith(
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
    );
  }
}

/// Cloche avec le nombre de non-lues.
class NotificationsBell extends StatelessWidget {
  const new({required this.service, required this.onOpen, super.key});

  final OrdersService service;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: service.unread,
      builder: (context, count, _) => IconButton(
        tooltip: count == 0
            ? l10n.notificationsTitle
            : '${l10n.notificationsTitle} · ${l10n.notificationsUnread(count)}',
        onPressed: onOpen,
        icon: Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          backgroundColor: c.pimentStrong,
          child: Icon(Icons.notifications_rounded, color: c.textPrimary),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ 43

/// Écran 43 : mes commandes (en cours, puis terminées).
class MyOrdersView extends StackedView<MyOrdersViewModel> {
  const new({
    required this.service,
    required this.onOpen,
    required this.onNotifications,
    super.key,
    this.onBack,
    this.onReordered,
  });

  final OrdersService service;
  final ValueChanged<String> onOpen;
  final VoidCallback onNotifications;

  /// Articles remis au panier depuis une commande livrée : ouvrir le panier.
  final VoidCallback? onReordered;

  /// Retour (page ouverte depuis « Moi ») ; nul : pas de bouton.
  final VoidCallback? onBack;

  @override
  MyOrdersViewModel viewModelBuilder(BuildContext context) =>
      MyOrdersViewModel(service: service);

  @override
  void onViewModelReady(MyOrdersViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    MyOrdersViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    // En-tête « Raffiné » comme les autres pages (revue O6) : retour seul
    // sur sa ligne avec la cloche, grand titre dessous.
    final header = DymContentWidth.form(
      child: Padding(
        padding: EdgeInsets.fromLTRB(4, onBack == null ? 12 : 0, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (onBack case final back?)
                  IconButton(
                    tooltip: l10n.authBack,
                    onPressed: back,
                    icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
                  ),
                const Spacer(),
                NotificationsBell(service: service, onOpen: onNotifications),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.ordersMineTitle,
                  style: t.display.copyWith(fontSize: 26),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    Widget section(String title, List<CustomerOrder> orders) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Semantics(header: true, child: Text(title, style: t.title)),
        for (final (i, o) in orders.indexed) ...[
          if (i > 0) Divider(height: 1, color: c.hairline),
          _OrderRow(
            order: o,
            vm: vm,
            photo: service.storePhoto,
            onTap: () => onOpen(o.id),
            onReorder: onReordered == null || o.status != OrderStatus.delivered
                ? null
                : () async {
                    final ok = await vm.reorder(
                      o,
                      describe: (result, failure) =>
                          switch ((result, failure)) {
                            (_, NetworkFailure()) => l10n.errorOffline,
                            (_, _?) => l10n.errorGeneric,
                            (ReorderResult(added: 0), _) => l10n.reorderNothing,
                            (final r?, _) => l10n.reorderSkipped(
                              r.skipped.join(', '),
                            ),
                            _ => l10n.errorGeneric,
                          },
                    );
                    if (ok) onReordered!();
                  },
          ),
        ],
      ],
    );
    // Page à part entière depuis « Moi » : son propre Scaffold.
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            header,
            Expanded(
              child: !vm.ready
                  ? DiscoveryState(
                      failure: vm.isBusy ? null : vm.failure,
                      onRetry: vm.load,
                    )
                  : RefreshIndicator(
                      color: c.brand,
                      onRefresh: vm.refresh,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                        children: [
                          if (vm.offline)
                            DymContentWidth.form(
                              child: CartIssue(label: l10n.errorOffline),
                            ),
                          if (vm.isEmpty)
                            DymContentWidth.form(
                              child: DymStateView(
                                kind: DymStateKind.empty,
                                icon: Icons.receipt_long_outlined,
                                title: l10n.ordersEmptyTitle,
                                message: l10n.ordersMineEmptyMessage,
                              ),
                            ),
                          if (vm.active.isNotEmpty)
                            DymContentWidth.form(
                              child: section(l10n.ordersActive, vm.active),
                            ),
                          if (vm.done.isNotEmpty)
                            DymContentWidth.form(
                              child: section(l10n.ordersDone, vm.done),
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

/// Une commande : en cours, où elle en est et quand ; terminée, de quoi la
/// refaire.
class _OrderRow extends StatelessWidget {
  const new({
    required this.order,
    required this.vm,
    required this.onTap,
    required this.photo,
    this.onReorder,
  });

  final CustomerOrder order;
  final MyOrdersViewModel vm;
  final VoidCallback onTap;

  /// Photo publique d'une clé (portrait ou produit).
  final ImageProvider? Function(String? key) photo;

  /// « Recommander » (commande livrée, revue O11).
  final VoidCallback? onReorder;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final active = order.status.isActive;
    final eta = order.etaAt;
    final start = order.scheduledStart;
    final end = order.scheduledEnd;
    final when = active && start != null && end != null
        ? l10n.orderScheduled(
            shortDate(context, start),
            shortTime(context, start),
            shortTime(context, end),
          )
        : active && eta != null
        ? (order.fulfillment == Fulfillment.pickup
              ? l10n.orderPickupAt(shortTime(context, eta))
              : l10n.orderEtaAt(shortTime(context, eta)))
        : l10n.orderOn(shortDate(context, order.createdAt));
    final small = t.label.copyWith(color: c.textSecondary);
    final strong = t.body.copyWith(fontWeight: FontWeight.w600);
    final status = orderStatusLabel(
      l10n,
      order.status,
      fulfillment: order.fulfillment,
    );
    final photos = [for (final key in order.photoKeys) ?photo(key)];
    final total = vm.money(order.totalMinor);
    final items = l10n.orderItems(order.itemCount);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  StoreAvatar(
                    origin: order.store.origin,
                    size: 44,
                    photo: photo(order.store.portraitKey),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: active
                          ? [
                              Text(status, style: strong),
                              Text('${order.store.name} · $when', style: small),
                            ]
                          : [
                              Text(order.store.name, style: strong),
                              Text(when, style: small),
                              // Livrée : c'est la règle, on ne le redit pas.
                              if (order.status != OrderStatus.delivered)
                                Text(
                                  status,
                                  style: t.label.copyWith(
                                    color: c.pimentStrong,
                                  ),
                                ),
                            ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (total != null)
                    MoneyText(total, size: 15, color: c.textPrimary),
                ],
              ),
              if (active) ...[
                const SizedBox(height: 12),
                OrderSegments(order: order),
              ],
              if (photos.isNotEmpty || onReorder != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: photos.isEmpty
                          ? Text(items, style: small)
                          : ProductPhotoRow(
                              photos: photos,
                              total: photos.length,
                            ),
                    ),
                    if (onReorder != null) ...[
                      const SizedBox(width: 12),
                      DymButton(
                        label: l10n.homeReorderAction,
                        variant: DymButtonVariant.secondary,
                        compact: true,
                        expanded: false,
                        loading: vm.reordering == order.id,
                        onPressed: vm.reordering == null ? onReorder : null,
                      ),
                    ],
                  ],
                ),
              ],
              if (vm.reorderNotes[order.id] case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(note, style: small),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
