part of 'stores_view.dart';

class _Profile extends StatelessWidget {
  const new({required this.vm});

  final AdminStoresViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final s = vm.store!;
    final row = s.row;
    final suspended = row.status == AdminStoreStatus.suspended;
    final origin =
        row.originLabel?.resolve(
          Localizations.localeOf(context).languageCode,
        ) ??
        '';
    Future<void> toggle() async {
      final reason = await showReasonDialog(
        context,
        title: suspended ? l10n.adminReactivateStore : l10n.adminSuspendStore,
        confirmLabel: suspended
            ? l10n.adminReactivateStore
            : l10n.adminSuspendStore,
        destructive: !suspended,
      );
      if (reason != null) await vm.setSuspended(reason, suspended: !suspended);
    }

    Future<void> remove() async {
      final reason = await showReasonDialog(
        context,
        title: l10n.adminDeleteVendor,
        confirmLabel: l10n.adminDeleteVendor,
        destructive: true,
      );
      if (reason != null) await vm.deleteVendor(reason);
    }

    Future<void> asVendor() => showDialog<void>(
      context: context,
      builder: (_) => _VendorViewDialog(vm: vm),
    );

    Future<void> edit() async {
      unawaitedZones();
      await showDialog<void>(
        context: context,
        builder: (_) => _EditDialog(vm: vm),
      );
    }

    final stats = [
      (l10n.adminOrders7d, '${s.orders7d}', false),
      (l10n.adminSales7d, vm.money(s.sales7dMinor, s.currencyCode), false),
      (l10n.adminPublishedProducts, '${s.publishedProducts}', false),
      (l10n.adminOpenDisputesCount, '${s.openDisputes}', s.openDisputes > 0),
    ];
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _Avatar(name: row.name, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            [
                              if (origin.isNotEmpty) origin,
                              [?row.zoneName, ?row.cityName].join(', '),
                            ].where((x) => x.isNotEmpty).join(' · '),
                            style: t.label.copyWith(
                              fontSize: 12,
                              color: AdminPalette.ink3,
                            ),
                          ),
                          Text(
                            row.name,
                            style: t.display.copyWith(fontSize: 18),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AdminPill(
                      _statusLabel(l10n, row.status),
                      tone: _statusTone(row.status),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AdminField(l10n.adminActorVendor, row.ownerFirstName ?? ''),
                AdminField(
                  l10n.adminAddress,
                  [?row.zoneName, ?row.cityName].join(', '),
                ),
                if (row.publishedAt case final at?)
                  AdminField(
                    l10n.adminOpenedOn,
                    MaterialLocalizations.of(context)
                        .formatMediumDate(at.toLocal()),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Column(
            children: [
              for (final pair in [stats.sublist(0, 2), stats.sublist(2)])
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, (label, value, alert)) in pair.indexed)
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border(
                                left: i == 0
                                    ? BorderSide.none
                                    : const BorderSide(
                                        color: AdminPalette.line,
                                      ),
                                top: pair == stats.sublist(0, 2)
                                    ? BorderSide.none
                                    : const BorderSide(
                                        color: AdminPalette.line,
                                      ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: t.label.copyWith(
                                    fontSize: 12,
                                    color: AdminPalette.ink3,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    value,
                                    style: t.display.copyWith(
                                      fontSize: 18,
                                      color: alert
                                          ? AdminPalette.rose.$1
                                          : c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          if (vm.actionFailure case final failure?)
            AdminAlert(adminFailureLabel(l10n, failure)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DymButton(
                label: l10n.adminViewAsVendor,
                icon: Icons.visibility_rounded,
                variant: DymButtonVariant.secondary,
                expanded: false,
                compact: true,
                onPressed: asVendor,
              ),
              DymButton(
                label: l10n.adminEditStore,
                icon: Icons.edit_rounded,
                variant: DymButtonVariant.secondary,
                expanded: false,
                compact: true,
                onPressed: vm.acting ? null : edit,
              ),
              if (suspended)
                DymButton(
                  label: l10n.adminReactivateStore,
                  expanded: false,
                  compact: true,
                  loading: vm.acting,
                  onPressed: vm.acting ? null : toggle,
                )
              else
                AdminQuietDanger(
                  label: l10n.adminSuspendStore,
                  onPressed: vm.acting ? null : toggle,
                ),
              if (row.publishedAt == null)
                AdminQuietDanger(
                  label: l10n.adminDeleteVendor,
                  onPressed: vm.acting ? null : remove,
                ),
            ],
          ),
          if (!suspended)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.adminSuspendHelp,
                style: t.label.copyWith(fontSize: 12, color: AdminPalette.ink3),
              ),
            ),
          // Après les actions : il s'allonge à chaque geste et les repoussait
          // sous l'écran (spec 122).
          const SizedBox(height: 16),
          Text(l10n.adminTeamHistory, style: t.title),
          const SizedBox(height: 6),
          if (s.audit.isEmpty) AdminEmpty(l10n.adminNoHistory),
          for (final e in s.audit)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AdminPalette.line)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.history_rounded,
                    size: 16,
                    color: AdminPalette.ink3,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [
                        MaterialLocalizations.of(context)
                            .formatShortMonthDay(e.occurredAt.toLocal()),
                        auditActionLabel(l10n, e.action),
                        ?e.reason,
                        ?e.actorFirstName,
                      ].join(' · '),
                      style: t.label,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void unawaitedZones() {
    // Les quartiers arrivent pendant que le dialogue s'ouvre.
    // ignore: discarded_futures
    vm.loadZones();
  }
}

/// Ce que voit la vendeuse (A-VEN-06) : produits, prix, stock et dernières
/// commandes, en lecture seule.
class _VendorViewDialog extends StatefulWidget {
  const new({required this.vm});

  final AdminStoresViewModel vm;

  @override
  State<_VendorViewDialog> createState() => _VendorViewDialogState();
}

class _VendorViewDialogState extends State<_VendorViewDialog> {
  late Future<Result<AdminVendorView>> _view = widget.vm.vendorView();

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: FutureBuilder(
          future: _view,
          builder: (context, snapshot) {
            final result = snapshot.data;
            final Widget content;
            switch (result) {
              case null:
                content = AdminState(failure: null, onRetry: () {});
              case Err(:final failure):
                content = AdminState(
                  failure: failure,
                  onRetry: () => setState(() => _view = vm.vendorView()),
                );
              case Ok(:final value):
                final v = value;
                content = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      v.store.row.name,
                      style: t.display.copyWith(fontSize: 24),
                    ),
                    Text(
                      [
                        if (v.rating case final r?)
                          l10n.reviewAverage(r.toStringAsFixed(1)),
                        l10n.reviewCount(v.reviewCount),
                      ].join(' · '),
                      style: t.body.copyWith(color: c.textSecondary),
                    ),
                    const Divider(height: DymTokenSpace.s4),
                    Text(
                      l10n.navProducts,
                      style: t.title.copyWith(fontSize: 18),
                    ),
                    if (v.products.isEmpty) AdminEmpty(l10n.adminNoData),
                    for (final p in v.products)
                      AdminField(
                        p.name,
                        [
                          if ((p.priceMinor, v.store.currencyCode) case (
                            final m?,
                            final code?,
                          ))
                            vm.money(m, code),
                          if (!p.isAvailable) l10n.adminOutOfStock,
                          if (p.stock case final n?) l10n.adminStock(n),
                        ].join(' · '),
                      ),
                    const SizedBox(height: DymTokenSpace.s3),
                    Text(
                      l10n.adminLastOrders,
                      style: t.title.copyWith(fontSize: 18),
                    ),
                    if (v.recentOrders.isEmpty) AdminEmpty(l10n.adminNoOrders),
                    for (final o in v.recentOrders)
                      AdminField(
                        o.reference,
                        '${orderStatusLabel(l10n, o.status)} · '
                        '${vm.money(o.totalMinor, o.currencyCode)}',
                      ),
                    const SizedBox(height: DymTokenSpace.s2),
                    Text(
                      l10n.adminReadOnlyAudited,
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  ],
                );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(DymTokenSpace.s4),
                    child: content,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(DymTokenSpace.s3),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: DymButton(
                      label: l10n.adminClose,
                      variant: DymButtonVariant.secondary,
                      expanded: false,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
