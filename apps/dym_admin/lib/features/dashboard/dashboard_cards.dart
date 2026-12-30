import 'package:dym_admin/features/dashboard/admin_charts.dart';
import 'package:dym_admin/features/dashboard/dashboard_viewmodel.dart';
import 'package:dym_admin/features/ops/admin_metric.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_admin/ui/admin_theme.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

typedef _Todo = ({int count, String label, String? late, DashboardLink link});

/// Titre d'un bloc, avec un lien facultatif.
class _Section extends StatelessWidget {
  const new({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: DymTokenSpace.s3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: context.dym.text.title),
                ),
              ),
              ?action,
            ],
          ),
        ),
        child,
      ],
    ),
  );
}

/// À traiter : chaque ligne ouvre l'écran où agir.
class DashboardTodo extends StatelessWidget {
  const new({required this.vm, required this.onOpen, super.key});

  final AdminDashboardViewModel vm;
  final ValueChanged<DashboardLink> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final d = vm.data!;
    final waiting = vm.dispatch?.waiting ?? 0;
    final rows = <_Todo>[
      if (d.stuckOrders > 0)
        (
          count: d.stuckOrders,
          label: l10n.adminStuckOrders,
          late: null,
          link: DashboardLink.stuckOrders,
        ),
      if (waiting > 0)
        (
          count: waiting,
          label: l10n.adminMissionsWaiting,
          late: null,
          link: DashboardLink.live,
        ),
      if (d.openDisputes > 0)
        (
          count: d.openDisputes,
          label: l10n.adminPendingDisputes,
          late: d.lateDisputes > 0
              ? l10n.adminLateDisputes(d.lateDisputes)
              : null,
          link: DashboardLink.disputes,
        ),
      if (d.openTickets > 0)
        (
          count: d.openTickets,
          label: l10n.adminOpenTickets,
          late: d.lateTickets > 0 ? l10n.adminLateTickets(d.lateTickets) : null,
          link: DashboardLink.tickets,
        ),
      if (d.draftStores > 0)
        (
          count: d.draftStores,
          label: l10n.adminDraftStores,
          late: null,
          link: DashboardLink.drafts,
        ),
    ];
    return AdminCard(
      title: l10n.adminTodoTitle,
      child: rows.isEmpty
          ? Text(l10n.adminTodoNone, style: t.body)
          : Column(
              children: [
                for (final (i, row) in rows.indexed)
                  InkWell(
                    onTap: () => onOpen(row.link),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 52),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : Border(top: BorderSide(color: c.hairline)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text(
                              '${row.count}',
                              style: t.display.copyWith(fontSize: 20),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(row.label, style: t.body),
                                if (row.late case final late?)
                                  Text(
                                    late,
                                    style: t.label.copyWith(
                                      color: c.pimentStrong,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: c.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Les six chiffres du moment et leur évolution ; chacun ouvre son écran.
class DashboardFigures extends StatelessWidget {
  const new({required this.vm, required this.onOpen, super.key});

  final AdminDashboardViewModel vm;
  final ValueChanged<DashboardLink> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    String name(KpiKind k) => switch (k) {
      KpiKind.sales => l10n.adminKpiSales,
      KpiKind.orders => l10n.adminKpiOrders,
      KpiKind.basket => l10n.adminKpiBasket,
      KpiKind.deliveries => l10n.adminKpiDeliveries,
      KpiKind.payments => l10n.adminKpiPayments,
      KpiKind.signups => l10n.adminKpiSignups,
    };
    Widget figure(DashboardKpi k) {
      final rate = k.kind == KpiKind.deliveries || k.kind == KpiKind.payments;
      final value = switch (k.value) {
        null => '—',
        final v when rate => '$v %',
        final v => v,
      };
      final delta = k.delta;
      final signed = delta == null ? null : '${delta > 0 ? '+' : ''}$delta';
      return InkWell(
        onTap: () => onOpen(k.link),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name(k.kind),
                style: t.label.copyWith(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(value, style: t.display.copyWith(fontSize: 26)),
              ),
              Text(
                k.isNew
                    ? l10n.adminDeltaNew
                    : signed == null
                    ? ''
                    : rate
                    ? l10n.adminDeltaPoints(signed)
                    : '$signed %',
                style: t.label.copyWith(
                  color: switch (delta ?? 0) {
                    0 => c.textSecondary,
                    < 0 => c.pimentStrong,
                    _ => c.brand,
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return Padding(
      padding: EdgeInsets.only(left: wide ? DymTokenSpace.s5 : 0),
      child: _Section(
        title: l10n.adminFiguresTitle,
        action: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Text(
            switch (vm.period) {
              'week' => l10n.adminVsWeek,
              'month' => l10n.adminVsMonth,
              _ => l10n.adminVsDay,
            },
            textAlign: TextAlign.end,
            style: t.label.copyWith(
              color: c.textSecondary,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        child: AdminCells(children: [for (final k in vm.kpis) figure(k)]),
      ),
    );
  }
}

/// Cellules en trois colonnes ([columns]), deux sur téléphone.
class AdminCells extends StatelessWidget {
  const new({required this.children, super.key, this.columns = 3});

  final List<Widget> children;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final cols = MediaQuery.sizeOf(context).width < 600 ? 2 : columns;
    return Column(
      children: [
        for (var i = 0; i < children.length; i += cols)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: DymTokenSpace.s4,
            children: [
              for (var j = i; j < i + cols; j++)
                Expanded(
                  child: j < children.length
                      ? children[j]
                      : const SizedBox.shrink(),
                ),
            ],
          ),
      ],
    );
  }
}

/// Commandes, ventes ou livraisons dans le temps.
class DashboardTrend extends StatelessWidget {
  const new({required this.vm, super.key});

  final AdminDashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    final series = vm.overview!.series;
    final hourly = vm.period == 'day';
    String at(int i) {
      final d = series[i].at.toLocal();
      return hourly
          ? material.formatTimeOfDay(TimeOfDay.fromDateTime(d))
          : material.formatShortMonthDay(d);
    }

    final label = switch (vm.metric) {
      TrendMetric.orders => l10n.adminTrendOrders,
      TrendMetric.sales => l10n.adminTrendSales,
      TrendMetric.delivered => l10n.adminTrendDelivered,
    };
    return _Section(
      title: l10n.adminTrendTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminSegmented(
            options: [
              (TrendMetric.orders, l10n.adminTrendOrders),
              (TrendMetric.sales, l10n.adminTrendSales),
              (TrendMetric.delivered, l10n.adminTrendDelivered),
            ],
            selected: vm.metric,
            onSelect: vm.selectMetric,
          ),
          const SizedBox(height: DymTokenSpace.s3),
          AdminTrendChart(
            values: vm.trend,
            semanticLabel: '${l10n.adminTrendTitle} · $label',
            xLabel: at,
            yLabel: AdminDashboardViewModel.compact,
            tooltip: (i) => '${at(i)} · $label : ${vm.trendValue(i)}',
          ),
        ],
      ),
    );
  }
}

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
