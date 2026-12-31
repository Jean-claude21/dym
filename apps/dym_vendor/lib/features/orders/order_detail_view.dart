part of 'orders_views.dart';

// ------------------------------------------------------------------ 42

/// Écran 42 : détail d'une commande et de son paiement (V-PAY-04).
class OrderDetailView extends StackedView<OrderDetailViewModel> {
  const new({
    required this.service,
    required this.orderId,
    required this.onBack,
    super.key,
    this.clock = DateTime.now,
    this.adjustments,
    this.live,
    this.onOrderChat,
    this.onCall,
  });

  /// Appelle la cliente ou le livreur ; nul : le numéro seul.
  final ValueChanged<String>? onCall;

  /// Remplacement validé par photo (spec 034) ; absent : masqué.
  final VendorAdjustmentsService? adjustments;

  /// Livraison en direct avec itinéraire (spec 109) ; nulle : masquée.
  final OrderLiveService? live;

  /// Fil de la commande (cliente, boutique, livreur), par la commande.
  final ValueChanged<String>? onOrderChat;

  final OrdersService service;

  /// Heure courante (compte à rebours) ; fixée en test.
  final DateTime Function() clock;
  final String orderId;
  final VoidCallback onBack;

  @override
  OrderDetailViewModel viewModelBuilder(BuildContext context) =>
      OrderDetailViewModel(service: service, orderId: orderId)..clock = clock;

  @override
  void onViewModelReady(OrderDetailViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    OrderDetailViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final vm = viewModel;
    final order = vm.order;
    final header = DymPageAppBar(
      title: order == null ? l10n.navOrders : _title(l10n, order),
      onBack: onBack,
      backLabel: l10n.authBack,
    );
    if (!vm.ready || order == null) {
      return Scaffold(
        backgroundColor: c.background,
        appBar: header,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: _State(
                  failure: vm.isBusy ? null : vm.failure,
                  onRetry: vm.load,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final pending = order.status == OrderStatus.pending;
    final next = vm.nextStep;
    Future<void> refuse() async {
      final choice = await showRefusalSheet(context);
      if (choice != null) await vm.refuse(choice.$1, choice.$2);
    }

    final actions = <Widget>[
      if (vm.statusChanged)
        _Note(text: l10n.orderStatusChanged, icon: Icons.sync_rounded),
      if (vm.actionFailure != null && !vm.statusChanged)
        _Note(
          text: vm.actionFailure is NetworkFailure
              ? l10n.errorOffline
              : l10n.errorGeneric,
          icon: Icons.error_outline_rounded,
        ),
      if (pending)
        Row(
          children: [
            Expanded(
              child: DymButton(
                label: l10n.vendorRefuse,
                icon: Icons.close_rounded,
                variant: DymButtonVariant.secondary,
                onPressed: vm.acting ? null : refuse,
              ),
            ),
            const SizedBox(width: DymTokenSpace.s2),
            Expanded(
              child: DymButton(
                label: l10n.vendorAccept,
                icon: Icons.check_rounded,
                loading: vm.acting,
                onPressed: vm.acting
                    ? null
                    : () => vm.advance(OrderStatus.accepted),
              ),
            ),
          ],
        )
      else if (vm.awaitsPickupScan)
        DymButton(
          label: l10n.pickupScan,
          icon: Icons.qr_code_scanner_rounded,
          loading: vm.acting,
          onPressed: vm.acting ? null : () => _scanPickup(context, vm),
        )
      else if (next != null)
        DymButton(
          label: stepLabel(l10n, next, order.fulfillment),
          icon: stepIcon(next),
          loading: vm.acting,
          onPressed: vm.acting ? null : () => vm.advance(next),
        )
      else if (order.awaitsCash)
        DymButton(
          label: l10n.vendorConfirmCash(
            vm.money(order.totalMinor)?.format() ?? '',
          ),
          icon: Icons.payments_rounded,
          loading: vm.acting,
          onPressed: vm.acting ? null : vm.confirmCash,
        ),
    ];
    if (vm.canAssignCourier) {
      actions.add(
        Padding(
          padding: const EdgeInsets.only(top: DymTokenSpace.s2),
          child: DymButton(
            label: l10n.storeCourierAssign,
            icon: Icons.two_wheeler_rounded,
            variant: DymButtonVariant.secondary,
            onPressed: vm.acting ? null : () => _assignCourier(context, vm),
          ),
        ),
      );
    }
    final payment = order.payment;
    final delivery = order.delivery;
    Widget card(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, color: c.hairline),
          const SizedBox(height: DymTokenSpace.s4),
          Text(title, style: t.title),
          const SizedBox(height: DymTokenSpace.s1),
          ...children,
        ],
      ),
    );
    Widget call(String phone) => switch (onCall) {
      final onCall? => DymButton(
        label: l10n.vendorCall,
        icon: Icons.phone_outlined,
        variant: DymButtonVariant.secondary,
        expanded: false,
        onPressed: () => onCall(phone),
      ),
      null => SelectableText(phone, style: t.body),
    };
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: t.label.copyWith(fontSize: 15, color: c.textSecondary),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: t.title.copyWith(fontSize: 15),
            ),
          ),
        ],
      ),
    );
    final total = vm.money(order.totalMinor)?.format() ?? '';
    final dispute = vm.dispute;
    Future<void> reply() async {
      final body = await showDisputeReplySheet(context);
      if (body != null) await vm.replyDispute(body);
    }

    final children = <Widget>[
      if (dispute != null) ...[
        DisputeBanner(
          dispute: dispute,
          onReply: dispute.isOpen && !vm.acting ? reply : null,
          photos: switch (adjustments) {
            final service? when dispute.photoKeys.isNotEmpty => DisputePhotos(
              keys: dispute.photoKeys,
              load: () => service.photoUrls(order.id),
            ),
            _ => null,
          },
        ),
        const SizedBox(height: DymTokenSpace.s3),
      ],
      // Combien, comment c'est payé, et jusqu'à quand répondre.
      Text(total, style: t.display.copyWith(fontSize: 36)),
      const SizedBox(height: 2),
      PaymentPill(paid: order.isPaid),
      const SizedBox(height: DymTokenSpace.s1),
      Text(
        order.isPaid
            ? l10n.vendorPaidBody
            : (order.courier?.isDym ?? false)
            // Livreur DYM : c'est lui qui encaisse (spec 068).
            ? l10n.vendorCashBodyCourier(
                total,
                vm.money(order.subtotalMinor)?.format() ?? '',
              )
            : l10n.vendorCashBody(total),
        style: t.body.copyWith(color: c.textSecondary),
      ),
      Text(
        [
          l10n.vendorOrderReceivedAt(_time(context, order.createdAt)),
          if ((order.scheduledStart, order.scheduledEnd) case (
            final start?,
            final end?,
          ))
            l10n.vendorOrderScheduled(
              MaterialLocalizations.of(context)
                  .formatShortDate(start.toLocal()),
              _time(context, start),
              _time(context, end),
            ),
        ].join(' · '),
        style: t.label.copyWith(color: c.textSecondary),
      ),
      const SizedBox(height: DymTokenSpace.s3),
      if (order.respondBy case final by? when pending)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(DymTokenSpace.s3),
          decoration: BoxDecoration(
            color: c.tintPeche,
            borderRadius: BorderRadius.circular(DymTokenRadius.tile),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RespondCountdown(
                respondBy: by,
                minutesLeft: order.minutesToRespond(vm.clock()),
              ),
              Text(
                l10n.vendorAutoRefuseAt(_time(context, by)),
                style: t.label.copyWith(
                  color: c.originMaisonFg,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      if (order.status == OrderStatus.refused)
        _Note(
          text: l10n.vendorOrderRefusedReason(
            reasonLabel(l10n, order.statusReason),
          ),
          icon: Icons.cancel_rounded,
        ),
      if (order.status == OrderStatus.cancelled)
        _Note(
          text: l10n.notifCancelledByClientBody,
          icon: Icons.cancel_rounded,
        ),
      if (order.refundDue)
        _Note(text: l10n.vendorRefundDue, icon: Icons.info_rounded),
      if (order.cashCollectedAt != null)
        _Note(text: l10n.vendorCashCollected, icon: Icons.verified_rounded),
      card(l10n.vendorItems, [
        for (final line in order.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      '${line.quantity} × ${line.name}',
                      ?line.variantLabel,
                      ?line.unitLabel?.resolve(locale),
                    ].join(' · '),
                    style: t.body,
                  ),
                ),
                if (vm.money(line.amountMinor) case final amount?)
                  MoneyText(amount, size: 15, color: c.textPrimary),
              ],
            ),
          ),
      ]),
      if (adjustments case final service?)
        VendorAdjustmentsPanel(
          key: ValueKey('adjust-${order.id}-${order.status.name}'),
          service: service,
          order: order,
        ),
      card(
        order.fulfillment == Fulfillment.delivery
            ? l10n.vendorDelivery
            : l10n.vendorPickup,
        [
          if (delivery != null) ...[
            Text(
              [?delivery.zoneName, ?delivery.cityName].join(', '),
              style: t.body.copyWith(fontWeight: FontWeight.w600),
            ),
            if (delivery.recipientName case final name?)
              Text(l10n.deliveryRecipient(name), style: t.body),
            if (delivery.landmark case final landmark?)
              Text(
                l10n.vendorLandmark(landmark),
                style: t.body.copyWith(color: c.textSecondary),
              ),
            if (delivery.phone case final phone?)
              Padding(
                padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: call(phone),
                ),
              ),
          ],
          // Livreur assigné (spec 068) : la vendeuse sait à qui remettre.
          if (order.courier case final courier?)
            Padding(
              padding: const EdgeInsets.only(top: DymTokenSpace.s3),
              child: Row(
                children: [
                  Icon(Icons.two_wheeler_outlined, color: c.textPrimary),
                  const SizedBox(width: DymTokenSpace.s2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          courier.isDym
                              ? l10n.vendorCourierDym(courier.name)
                              : l10n.vendorCourierExternal(courier.name),
                          style: t.body.copyWith(fontWeight: FontWeight.w600),
                        ),
                        SelectableText(
                          courier.phone,
                          style: t.label.copyWith(fontSize: 15),
                        ),
                        if (onCall case final onCall?)
                          IconButton.outlined(
                            tooltip: l10n.vendorCall,
                            onPressed: () => onCall(courier.phone),
                            icon: const Icon(Icons.phone_outlined),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      // Livraison en direct (spec 109) : la vendeuse voit le livreur venir,
      // repartir, puis la remise confirmée.
      if ((live, order.courier) case (final service?, final courier?)
          when courier.isDym &&
              order.status != OrderStatus.refused &&
              order.status != OrderStatus.cancelled) ...[
        const SizedBox(height: DymTokenSpace.s4),
        OrderLiveCard(
          service: service,
          orderId: order.id,
          actions: [
            if (onOrderChat case final chat?)
              DymButton(
                label: l10n.orderLiveChatVendor,
                icon: Icons.forum_rounded,
                variant: DymButtonVariant.secondary,
                onPressed: () => chat(order.id),
              ),
          ],
        ),
      ],
      if (payment != null)
        card(l10n.vendorPayment, [
          row(
            l10n.vendorPaymentMethod,
            order.paymentMethod.label.resolve(locale),
          ),
          if (payment.completedAt case final at?)
            row(
              l10n.vendorPaymentDate,
              [
                MaterialLocalizations.of(context).formatShortDate(at.toLocal()),
                _time(context, at),
              ].join(' · '),
            ),
          row(l10n.paymentReference, payment.reference),
        ]),
      if (order.history.isNotEmpty) ...[
        const SizedBox(height: DymTokenSpace.s4),
        DymSectionHeader(title: l10n.orderTimeline),
        for (final e in order.history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(Icons.circle, size: 12, color: c.brand),
            title: Text(statusOnlyLabel(l10n, e.toStatus, order.fulfillment)),
            subtitle: Text(
              actorLabel(l10n, e.actorRole),
              style: t.label.copyWith(color: c.textSecondary),
            ),
            trailing: Text(
              TimeOfDay.fromDateTime(e.occurredAt.toLocal()).format(context),
            ),
          ),
      ],
    ];
    return Scaffold(
      backgroundColor: c.background,
      appBar: header,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  for (final w in children) DymContentWidth.form(child: w),
                ],
              ),
            ),
            if (actions.isNotEmpty)
              DymContentWidth.form(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: actions,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
