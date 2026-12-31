part of 'orders_views.dart';

// ------------------------------------------------------------------ 53

/// Écran 53 : détail d'une commande, chronologie et actions de l'équipe.
class AdminOrderView extends StackedView<AdminOrderViewModel> {
  const new({
    required this.service,
    required this.orderId,
    required this.onBack,
    super.key,
    this.clock = DateTime.now,
  });

  final AdminService service;
  final String orderId;
  final VoidCallback onBack;
  final DateTime Function() clock;

  @override
  AdminOrderViewModel viewModelBuilder(BuildContext context) =>
      AdminOrderViewModel(service: service, orderId: orderId);

  @override
  void onViewModelReady(AdminOrderViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    AdminOrderViewModel viewModel,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final o = vm.order;
    final back = IconButton(
      tooltip: l10n.authBack,
      onPressed: onBack,
      icon: const Icon(Icons.arrow_back_rounded),
    );
    if (!vm.ready || o == null) {
      return AdminPage(
        title: l10n.navOrders,
        leading: back,
        child: AdminState(
          failure: vm.isBusy ? null : vm.failure,
          onRetry: vm.load,
        ),
      );
    }
    final now = clock();
    final address = o.order.address;
    final main = [
      _Timeline(order: o, vm: vm, now: now),
      const SizedBox(height: DymTokenSpace.s3),
      _Items(order: o, vm: vm),
      const SizedBox(height: DymTokenSpace.s3),
      AdminCard(
        title: l10n.adminActorClient,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminField(l10n.adminFirstName, o.customer.firstName ?? ''),
            if (o.customer.phone case final phone?)
              AdminField(l10n.adminPhone, phone),
            if (address != null)
              AdminField(
                l10n.adminAddress,
                '${address.zoneName}, ${address.cityName} · '
                '${address.landmark}',
              ),
            AdminField(
              l10n.adminColPayment,
              o.order.paymentMethod?.label.resolve(
                    Localizations.localeOf(context).languageCode,
                  ) ??
                  '',
            ),
          ],
        ),
      ),
    ];
    final actions = _Actions(vm: vm, order: o);
    final wide = DymWindowClass.of(context) >= DymWindowClass.expanded;
    return AdminPage(
      title: l10n.adminOrderTitle(o.reference),
      subtitle: [
        o.storeName,
        ?o.customer.firstName,
        if (address != null) '${address.zoneName}, ${address.cityName}',
      ].join(' · '),
      leading: back,
      actions: [
        AdminPill(
          orderStatusLabel(l10n, o.order.status),
          tone: AdminTone.success,
        ),
        if (o.stuck)
          AdminPill(
            l10n.adminStuckSince(sinceLabel(l10n, o.lastChangeAt, now)),
            tone: AdminTone.danger,
            icon: Icons.block_rounded,
          ),
        if (o.dispute?.isOpen ?? false)
          AdminPill(
            l10n.adminOpenDispute,
            tone: AdminTone.warning,
            icon: Icons.forum_rounded,
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: Column(children: main)),
                const SizedBox(width: DymTokenSpace.s4),
                Expanded(flex: 2, child: actions),
              ],
            )
          else ...[
            actions,
            const SizedBox(height: DymTokenSpace.s3),
            ...main,
          ],
        ],
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const new({required this.order, required this.vm, required this.now});

  final AdminOrder order;
  final AdminOrderViewModel vm;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final method = order.order.paymentMethod?.label.resolve(locale) ?? '';
    final entries = <(DateTime, String, String)>[
      (order.order.createdAt, l10n.adminActorClient, l10n.adminOrderPlaced),
      for (final p in order.payments)
        if (p.completedAt != null || p.status != 'pending')
          (
            p.completedAt ?? p.createdAt,
            l10n.adminActorPayment,
            l10n.adminPaymentLine(
              p.status == 'succeeded'
                  ? l10n.adminPaid
                  : l10n.paymentFailedTitle,
              method,
              p.reference,
            ),
          ),
      for (final e in order.timeline)
        (
          e.occurredAt,
          actorLabel(l10n, e.actorRole),
          [orderStatusLabel(l10n, e.toStatus), ?e.note].join(' — '),
        ),
      if (order.courier case final courier?)
        (
          courier.assignedAt ?? now,
          l10n.adminActorTeam,
          l10n.adminCourierLine(courier.name, courier.phone),
        ),
      for (final r in order.refunds)
        (
          r.completedAt ?? r.createdAt,
          l10n.adminEntityRefund,
          l10n.adminRefundLine(
            vm.money(r.amountMinor, r.currencyCode ?? order.order.currencyCode),
            _refundStatus(l10n, r.status),
          ),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return AdminCard(
      title: l10n.adminTimeline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (at, actor, text)) in entries.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      const SizedBox(height: 4),
                      Icon(Icons.circle, size: 10, color: c.brand),
                      if (i < entries.length - 1 || order.stuck)
                        Expanded(child: Container(width: 1, color: c.hairline)),
                    ],
                  ),
                  const SizedBox(width: DymTokenSpace.s2),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${timeLabel(context, at)} · $actor',
                            style: t.title.copyWith(fontSize: 15),
                          ),
                          Text(
                            text,
                            style: t.body.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (order.stuck)
            Row(
              children: [
                Icon(
                  Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: c.pimentStrong,
                ),
                const SizedBox(width: DymTokenSpace.s2),
                Flexible(
                  child: AdminPill(
                    l10n.adminNoStepSince(
                      sinceLabel(l10n, order.lastChangeAt, now),
                    ),
                    tone: AdminTone.danger,
                  ),
                ),
              ],
            ),
          if (order.statusNote case final note?
              when order.status == OrderStatus.cancelled)
            Padding(
              padding: const EdgeInsets.only(top: DymTokenSpace.s2),
              child: AdminAlert(l10n.adminCancelledNote(note)),
            ),
        ],
      ),
    );
  }
}

String _refundStatus(DymLocalizations l10n, RefundStatus s) => switch (s) {
  RefundStatus.pending => l10n.adminRefundPending,
  RefundStatus.processing => l10n.adminRefundProcessing,
  RefundStatus.succeeded => l10n.adminRefundSucceeded,
  RefundStatus.failed => l10n.adminRefundFailed,
  RefundStatus.unknown => l10n.errorGeneric,
};

class _Items extends StatelessWidget {
  const new({required this.order, required this.vm});

  final AdminOrder order;
  final AdminOrderViewModel vm;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final code = order.order.currencyCode;
    Widget line(String label, String amount, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: strong ? t.title.copyWith(fontSize: 18) : t.body,
            ),
          ),
          Text(amount, style: t.title.copyWith(fontSize: strong ? 20 : 15)),
        ],
      ),
    );
    return AdminCard(
      title: l10n.vendorItems,
      child: Column(
        children: [
          for (final i in order.order.items)
            line(
              [
                i.name,
                ?i.variantLabel,
                ?i.unitLabel?.resolve(locale),
                '× ${i.quantity}',
              ].join(' · '),
              vm.money(i.amountMinor, code),
            ),
          const Divider(),
          if (order.order.fulfillment == Fulfillment.delivery)
            line(
              l10n.vendorDelivery,
              vm.money(order.order.deliveryFeeMinor, code),
            ),
          line(
            l10n.adminTotal,
            vm.money(order.order.totalMinor, code),
            strong: true,
          ),
        ],
      ),
    );
  }
}
