part of 'dashboard_cards.dart';

/// Issue des commandes de la période.
class DashboardOutcomes extends StatelessWidget {
  const new({required this.outcomes, super.key});

  final AdminOutcomes outcomes;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final parts = [
      (l10n.adminOutcomeDelivered, outcomes.delivered, AdminPalette.green),
      (l10n.adminOutcomeInProgress, outcomes.inProgress, AdminPalette.green),
      (l10n.adminOutcomeRefused, outcomes.refused, AdminPalette.rose),
      (l10n.adminOutcomeCancelled, outcomes.cancelled, AdminPalette.rose),
    ];
    final sum = parts.fold(0, (s, p) => s + p.$2);
    return _Section(
      title: l10n.adminOutcomesTitle,
      child: sum == 0
          ? AdminEmpty(l10n.adminNoData)
          : Column(
              children: [
                for (final (label, n, hue) in parts)
                  AdminBarRow(
                    label: label,
                    value: '$n',
                    extra: l10n.adminPercent((n * 100 / sum).round()),
                    fraction: n / sum,
                    hue: hue,
                  ),
              ],
            ),
    );
  }
}

/// Boutiques qui vendent le plus sur la période.
class DashboardTopStores extends StatelessWidget {
  const new({required this.vm, required this.onOpen, super.key});

  final AdminDashboardViewModel vm;
  final ValueChanged<DashboardLink> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final d = vm.data!;
    final top = d.topStores.fold(
      1,
      (m, s) => s.salesMinor > m ? s.salesMinor : m,
    );
    final types = vm.exchanges?.storesByOrigin ?? const [];
    return _Section(
      title: l10n.adminTopStores,
      action: TextButton(
        onPressed: () => onOpen(DashboardLink.stores),
        child: Text(l10n.adminSeeAll),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (d.topStores.isEmpty) AdminEmpty(l10n.adminNoData),
          for (final s in d.topStores.take(5))
            AdminBarRow(
              label: s.name,
              value: vm.money(s.salesMinor, s.currencyCode),
              extra: l10n.adminOrdersCount(s.orders),
              extraWidth: 96,
              fraction: s.salesMinor / top,
              hue: AdminPalette.green,
            ),
          _Note(
            [
              l10n.adminActiveStoresCount(d.activeVendors),
              for (final o in types) '${o.label.resolve(locale)} ${o.stores}',
            ].join(' · '),
          ),
        ],
      ),
    );
  }
}

/// Rayons les plus vendus.
class DashboardAisles extends StatelessWidget {
  const new({required this.vm, super.key});

  final AdminDashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final aisles = vm.data!.topCategories;
    final total = aisles.fold(0, (s, x) => s + x.quantity);
    final top = aisles.fold(1, (m, x) => x.quantity > m ? x.quantity : m);
    return _Section(
      title: l10n.adminTopAisles,
      child: aisles.isEmpty
          ? AdminEmpty(l10n.adminNoData)
          : Column(
              children: [
                for (final a in aisles.take(5))
                  AdminBarRow(
                    label: a.label.resolve(locale),
                    value: '${a.quantity}',
                    extra: l10n.adminPercent(
                      total == 0 ? 0 : (a.quantity * 100 / total).round(),
                    ),
                    fraction: a.quantity / top,
                    hue: AdminPalette.green,
                  ),
              ],
            ),
    );
  }
}

/// Parcours des clientes : de la visite à la livraison.
class DashboardJourney extends StatelessWidget {
  const new({required this.funnel, super.key});

  final AdminFunnel funnel;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final steps = [
      (l10n.adminFunnelActive, funnel.active),
      (l10n.adminFunnelViewed, funnel.viewed),
      (l10n.adminFunnelAdded, funnel.added),
      (l10n.adminFunnelOrdered, funnel.ordered),
      (l10n.adminFunnelDelivered, funnel.delivered),
    ];
    final top = steps.fold(1, (m, s) => s.$2 > m ? s.$2 : m);
    return _Section(
      title: l10n.adminCardJourney,
      child: Column(
        children: [
          for (final (label, n) in steps)
            AdminBarRow(
              label: label,
              value: '$n',
              extra: l10n.adminPercent((n * 100 / top).round()),
              fraction: n / top,
              hue: AdminPalette.green,
            ),
        ],
      ),
    );
  }
}

/// Livreurs : présents, délai de prise en charge, relances.
class DashboardDelivery extends StatelessWidget {
  const new({required this.vm, super.key});

  final AdminDashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final x = vm.dispatch;
    return _Section(
      title: l10n.adminCardDelivery,
      child: x == null
          ? AdminEmpty(l10n.adminNoData)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminField(
                  l10n.adminMetricCouriers,
                  '${x.couriersOnline} / ${x.couriersActive}',
                ),
                AdminField(
                  l10n.adminMetricAccept,
                  switch (x.medianAcceptMinutes) {
                    null => '—',
                    final m when m < 120 => '$m ${l10n.adminUnitMinutes}',
                    final m when m < 2880 =>
                      '${(m / 60).round()} ${l10n.adminUnitHours}',
                    final m => '${(m / 1440).round()} ${l10n.adminUnitDays}',
                  },
                ),
                AdminField(l10n.adminAutoRelaunches, '${x.relaunches}'),
                AdminField(l10n.adminAutoRefusals, '${x.autoRefused}'),
              ],
            ),
    );
  }
}

/// Messages et notifications de la période.
class DashboardExchanges extends StatelessWidget {
  const new({required this.x, super.key});

  final AdminExchanges x;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return _Section(
      title: l10n.adminExchangesTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminField(l10n.adminStatMessages, '${x.messages}'),
          AdminField(l10n.adminMessagesWithOrder, '${x.messagesWithOrder}'),
          AdminField(l10n.adminStatConversations, '${x.conversationsActive}'),
          _Note(l10n.adminPushSent),
          AdminField(l10n.adminPushLegendSent, '${x.pushSent}'),
          AdminField(l10n.adminPushLegendHeld, '${x.pushSkipped}'),
          AdminField(l10n.adminPushLegendFailed, '${x.pushFailed}'),
          AdminField(l10n.adminQuietNightUsers, '${x.quietNightUsers}'),
        ],
      ),
    );
  }
}

/// Personnes actives et positions hors de la zone desservie.
class DashboardAudience extends StatelessWidget {
  const new({required this.data, required this.coverage, super.key});

  final AdminDashboard data;
  final AdminCoverage? coverage;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final cover = coverage;
    return _Section(
      title: l10n.adminActiveUsers7d,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminField(l10n.adminNavClients, '${data.activeClients}'),
          AdminField(l10n.adminVendors, '${data.activeVendors}'),
          if (cover != null) ...[
            _Note(l10n.adminCoverageTitle),
            AdminField(l10n.adminCoverageTotal, '${cover.total}'),
            for (final country in cover.countries)
              AdminField(
                country.countryCode,
                [
                  l10n.adminCoverageMisses(country.misses),
                  if (country.medianKm case final km?)
                    l10n.adminCoverageMedianKm(km),
                ].join(' · '),
              ),
          ],
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: DymTokenSpace.s2, bottom: 4),
    child: Text(
      text,
      style: context.dym.text.label.copyWith(
        color: context.dym.colors.textSecondary,
        fontWeight: FontWeight.w400,
      ),
    ),
  );
}
