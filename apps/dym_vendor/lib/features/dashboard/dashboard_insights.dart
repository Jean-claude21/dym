part of 'dashboard_view.dart';

/// Évolution « ▲ 12 % vs hier à la même heure ».
class _Delta extends StatelessWidget {
  const new({required this.change, required this.vs});

  final int change;
  final String vs;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l = DymLocalizations.of(context);
    final fg = change < 0 ? c.pimentStrong : c.brandDeep;
    return Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          [
            if (change > 0) '+' else if (change < 0) '−',
            l.adminPercent(change.abs()),
          ].join(),
          style: t.label.copyWith(color: fg, fontWeight: FontWeight.w700),
        ),
        Text(vs, style: t.label.copyWith(color: c.textSecondary)),
      ],
    );
  }
}

/// Jour · semaine · mois : puces au rayon des boutons.
class _Periods extends StatelessWidget {
  const new({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l = DymLocalizations.of(context);
    return Wrap(
      runSpacing: DymTokenSpace.s2,
      spacing: DymTokenSpace.s2,
      children: [
        for (final period in DashboardPeriod.values)
          DymFilterChip(
            label: switch (period) {
              DashboardPeriod.day => l.dashboardDay,
              DashboardPeriod.week => l.dashboardWeek,
              DashboardPeriod.month => l.dashboardMonth,
            },
            selected: vm.period == period,
            onTap: () => vm.selectPeriod(period),
          ),
      ],
    );
  }
}

/// Ligne « À traiter » : icône au trait et texte.
class _Row extends StatelessWidget {
  const new({required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            Icon(icon, color: c.textPrimary),
            const SizedBox(width: DymTokenSpace.s3),
            Expanded(child: Text(title, style: t.body)),
            Icon(Icons.chevron_right_rounded, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Accueil poussé (spec 098) : tendance jour par jour, panier moyen,
/// clientes, meilleurs produits, clientes fidèles, alertes de stock.
class _Insights extends StatelessWidget {
  const new({
    required this.insights,
    required this.money,
    required this.onProducts,
  });

  final VendorInsights insights;
  final String Function(int minor) money;
  final VoidCallback onProducts;

  @override
  Widget build(BuildContext context) {
    final l = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    final days = insights.days;
    final peak = days.fold<int>(
      0,
      (m, d) => d.revenueMinor > m ? d.revenueMinor : m,
    );
    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(
        top: DymTokenSpace.s4,
        bottom: DymTokenSpace.s1,
      ),
      child: Text(title, style: t.body.copyWith(fontWeight: FontWeight.w600)),
    );
    Widget tile(String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: t.title),
          ),
          Text(label, style: t.label.copyWith(color: c.textSecondary)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (days.length > 1) ...[
          section(l.insightsTrend),
          SizedBox(
            height: 96,
            child: Semantics(
              label: l.insightsTrend,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final d in days)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              height: peak == 0
                                  ? 2
                                  : 4 + 68 * d.revenueMinor / peak,
                              decoration: BoxDecoration(
                                color: d.revenueMinor == 0
                                    ? c.hairline
                                    : c.brand,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              days.length <= 7
                                  ? MaterialLocalizations.of(context)
                                        .narrowWeekdays[d.day.weekday % 7]
                                  : '',
                              style: t.label.copyWith(
                                color: c.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        if (insights.customers > 0) ...[
          const SizedBox(height: DymTokenSpace.s4),
          Row(
            children: [
              tile(money(insights.averageBasketMinor), l.insightsAverageBasket),
              const SizedBox(width: DymTokenSpace.s2),
              tile(
                '${insights.customers}',
                l.insightsCustomers(insights.newCustomers),
              ),
            ],
          ),
        ],
        if (insights.lowStock.isNotEmpty) ...[
          section(l.insightsLowStock),
          for (final item in insights.lowStock.take(5))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.inventory_2_outlined, color: c.piment),
              title: Text(
                [item.name, ?item.variant].join(' · '),
                style: t.body,
              ),
              trailing: Text(
                l.insightsStockLeft('${item.stock}'),
                style: t.label.copyWith(color: c.pimentStrong),
              ),
              onTap: onProducts,
            ),
        ],
        if (insights.topProducts.isNotEmpty) ...[
          section(l.insightsTopProducts),
          for (final (i, p) in insights.topProducts.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: c.tintVertTendre,
                child: Text('${i + 1}', style: t.label),
              ),
              title: Text(p.name, style: t.body),
              trailing: Text(
                l.insightsSold('${p.quantity}', money(p.revenueMinor)),
                style: t.label.copyWith(color: c.textSecondary),
              ),
            ),
        ],
        if (insights.loyalCustomers.isNotEmpty) ...[
          section(l.insightsLoyal),
          Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s1,
            children: [
              for (final cust in insights.loyalCustomers)
                Chip(
                  avatar: Icon(
                    Icons.favorite_rounded,
                    size: 16,
                    color: c.piment,
                  ),
                  label: Text(l.insightsLoyalChip(cust.firstName, cust.orders)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
