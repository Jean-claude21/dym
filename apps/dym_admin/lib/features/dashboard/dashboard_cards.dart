import 'package:dym_admin/features/dashboard/admin_charts.dart';
import 'package:dym_admin/features/dashboard/dashboard_viewmodel.dart';
import 'package:dym_admin/features/ops/admin_metric.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_admin/ui/admin_theme.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

part 'dashboard_details.dart';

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
