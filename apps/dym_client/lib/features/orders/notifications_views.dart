part of 'orders_views.dart';

// ------------------------------------------------------------------ 44

/// Écran 44 : centre de notifications.
class NotificationsView extends StackedView<NotificationsViewModel> {
  const new({
    required this.service,
    required this.onBack,
    required this.onOpenOrder,
    this.onOpenConversation,
    this.onOpenShoppingList,
    this.onOpenSpace,
    this.onOpenCart,
    super.key,
    this.clock = DateTime.now,
    this.embedded = false,
    this.onRetryPayment,
    this.onReview,
  });

  final OrdersService service;
  final VoidCallback onBack;

  /// Dans la boîte de réception : ni retour ni titre, l'onglet les porte.
  final bool embedded;
  final ValueChanged<String> onOpenOrder;

  /// Rappel de panier (spec 080) : ouvrir le panier.
  final VoidCallback? onOpenCart;

  /// Notification de message : ouvrir la conversation (spec 015).
  final ValueChanged<String>? onOpenConversation;

  /// Rappel de courses : ouvrir la liste (spec 029).
  final ValueChanged<String>? onOpenShoppingList;

  /// Panier commun validé : ouvrir l'espace (spec 031).
  final ValueChanged<String>? onOpenSpace;
  final DateTime Function() clock;

  /// Paiement refusé : « Réessayer le paiement » (achat) ; nul : pas de bouton.
  final ValueChanged<String>? onRetryPayment;

  /// Commande livrée : « Noter » (commande, boutique) ; nul : pas de bouton.
  final void Function(String orderId, String storeName)? onReview;

  @override
  NotificationsViewModel viewModelBuilder(BuildContext context) =>
      NotificationsViewModel(service: service, clock: clock);

  @override
  void onViewModelReady(NotificationsViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    NotificationsViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final now = vm.clock();
    final readAll = TextButton(
      onPressed: vm.readAll,
      child: Text(
        l10n.notificationsReadAll,
        style: t.label.copyWith(
          fontWeight: FontWeight.w700,
          color: c.brandDeep,
        ),
      ),
    );
    final body = Column(
      children: [
        if (embedded)
          if (vm.hasUnread)
            DymContentWidth(
              child: Align(alignment: Alignment.centerRight, child: readAll),
            )
          else
            const SizedBox.shrink()
        else
          DymContentWidth(
            child: Row(
              children: [
                IconButton(
                  tooltip: l10n.authBack,
                  onPressed: onBack,
                  icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
                ),
                Expanded(
                  child: Text(
                    l10n.notificationsTitle,
                    style: t.display.copyWith(fontSize: 26),
                  ),
                ),
                if (vm.hasUnread) readAll,
              ],
            ),
          ),
        Expanded(
          child: !vm.ready
              ? DiscoveryState(
                  failure: vm.isBusy ? null : vm.failure,
                  onRetry: vm.load,
                )
              : vm.items.isEmpty
              ? DymStateView(
                  kind: DymStateKind.empty,
                  icon: Icons.notifications_none_rounded,
                  title: l10n.notificationsEmptyTitle,
                  message: l10n.notificationsEmptyMessage,
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  children: [
                    for (final (i, (n, older)) in _grouped(vm.items).indexed)
                      DymContentWidth.form(
                        child: Padding(
                          padding: EdgeInsets.zero,
                          child: _NotificationRow(
                            first: i == 0,
                            notification: n,
                            ago: older.isEmpty
                                ? timeAgo(l10n, n.createdAt, now)
                                : '${timeAgo(l10n, n.createdAt, now)} · '
                                      '${l10n.notifUpdates(older.length + 1)}',
                            unread: n.unread || older.any((o) => o.unread),
                            action: _actionFor(l10n, vm, n),
                            onTap: () async {
                              for (final o in older.where((o) => o.unread)) {
                                await vm.open(o);
                              }
                              await vm.open(n);
                              if (n.kind == 'cart_reminder') {
                                onOpenCart?.call();
                              } else if (n.orderId case final id?) {
                                onOpenOrder(id);
                              } else if (n.param('conversation_id')
                                  case final conv?) {
                                onOpenConversation?.call(conv);
                              } else if (n.param('list_id') case final list?) {
                                onOpenShoppingList?.call(list);
                              } else if (n.param('space_id')
                                  case final space?) {
                                onOpenSpace?.call(space);
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
    if (embedded) return body;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(child: body),
    );
  }

  /// Une ligne par commande : la notification la plus récente, et les
  /// précédentes de la même commande repliées (le suivi les montre toutes).
  /// Le paiement refusé reste seul : il attend un geste.
  static List<(AppNotification, List<AppNotification>)> _grouped(
    List<AppNotification> items,
  ) {
    final rows = <(AppNotification, List<AppNotification>)>[];
    final byOrder = <String, int>{};
    for (final n in items) {
      final order = n.kind == 'payment_failed' ? null : n.orderId;
      final at = order == null ? null : byOrder[order];
      if (at != null) {
        rows[at].$2.add(n);
      } else {
        if (order != null) byOrder[order] = rows.length;
        rows.add((n, <AppNotification>[]));
      }
    }
    return rows;
  }

  /// Bouton d'une notification qui attend un geste ; nul sinon.
  (String, IconData, VoidCallback)? _actionFor(
    DymLocalizations l10n,
    NotificationsViewModel vm,
    AppNotification n,
  ) {
    switch (n.kind) {
      case 'payment_failed':
        final retry = onRetryPayment;
        final purchase = n.purchaseId;
        if (retry == null || purchase == null) return null;
        return (
          l10n.paymentRetry,
          Icons.refresh_rounded,
          () {
            unawaited(vm.open(n));
            retry(purchase);
          },
        );
      case 'order_delivered':
        final review = onReview;
        final order = n.orderId;
        if (review == null || order == null) return null;
        return (
          l10n.notifReviewAction,
          Icons.star_outline_rounded,
          () {
            unawaited(vm.open(n));
            review(order, n.param('store_name') ?? '');
          },
        );
    }
    return null;
  }
}

class _NotificationRow extends StatelessWidget {
  const new({
    required this.notification,
    required this.ago,
    required this.onTap,
    this.first = false,
    this.action,
    this.unread,
  });

  /// Non lue (le groupe) ; nul : celle de la notification.
  final bool? unread;

  final AppNotification notification;
  final String ago;
  final VoidCallback onTap;

  /// Geste attendu (payer, noter) : bouton sous le texte.
  final (String, IconData, VoidCallback)? action;

  /// Pas de filet au-dessus de la première ligne.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final (title, body) = notificationText(l10n, notification);
    final unread = this.unread ?? notification.unread;
    // Ligne à filet (design « Épuré ») ; non lue : titre plus marqué et point.
    return DecoratedBox(
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: c.hairline)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.muted,
                  borderRadius: BorderRadius.circular(DymTokenRadius.field),
                ),
                child: Icon(
                  notificationIcon(notification.kind),
                  color: unread ? c.brand : c.textSecondary,
                  size: 22,
                ),
              ),
              const SizedBox(width: DymTokenSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: t.body.copyWith(
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    if (body.isNotEmpty)
                      Text(
                        body,
                        style: t.label.copyWith(
                          fontWeight: FontWeight.w400,
                          color: c.textSecondary,
                        ),
                      ),
                    if (action case (final label, final icon, final go)) ...[
                      const SizedBox(height: 8),
                      DymButton(
                        label: label,
                        icon: icon,
                        variant: DymButtonVariant.secondary,
                        expanded: false,
                        compact: true,
                        onPressed: go,
                      ),
                      const SizedBox(height: 4),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      ago,
                      style: t.label.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (unread)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: c.brand,
                      shape: BoxShape.circle,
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

// ------------------------------------------------------------------ 46

/// Écran 46 : réglages des notifications (push par catégorie).
class NotificationSettingsView
    extends StackedView<NotificationSettingsViewModel> {
  const new({required this.service, required this.onBack, super.key});

  final OrdersService service;
  final VoidCallback onBack;

  @override
  NotificationSettingsViewModel viewModelBuilder(BuildContext context) =>
      NotificationSettingsViewModel(service: service);

  @override
  void onViewModelReady(NotificationSettingsViewModel viewModel) =>
      viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    NotificationSettingsViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    (String, String) texts(NotificationCategory cat) => switch (cat) {
      NotificationCategory.orders => (
        l10n.prefOrdersTitle,
        l10n.prefOrdersBody,
      ),
      NotificationCategory.payments => (
        l10n.prefPaymentsTitle,
        l10n.prefPaymentsBody,
      ),
      NotificationCategory.messages => (
        l10n.prefMessagesTitle,
        l10n.prefMessagesBody,
      ),
      NotificationCategory.quietNight => (
        l10n.prefQuietNightTitle,
        l10n.prefQuietNightBody,
      ),
      _ => (l10n.prefPromotionsTitle, l10n.prefPromotionsBody),
    };
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: l10n.notifSettingsTitle, onBack: onBack),
            Expanded(
              child: !vm.ready
                  ? DiscoveryState(
                      failure: vm.isBusy ? null : vm.failure,
                      onRetry: vm.load,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                      children: [
                        for (final block in [
                          for (final (i, p) in vm.preferences.indexed) ...[
                            if (i > 0) Divider(height: 1, color: c.hairline),
                            SwitchListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 6,
                              ),
                              title: Text(
                                texts(p.category).$1,
                                style: t.body.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                texts(p.category).$2,
                                style: t.label.copyWith(color: c.textSecondary),
                              ),
                              value: p.pushEnabled,
                              onChanged: (on) => vm.toggle(p.category, on: on),
                            ),
                          ],
                          if (vm.saveFailure != null)
                            CartIssue(label: l10n.errorGeneric),
                          const SizedBox(height: 16),
                          Text(
                            l10n.notifSettingsNote,
                            style: t.label.copyWith(color: c.textSecondary),
                          ),
                        ])
                          DymContentWidth.form(child: block),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
