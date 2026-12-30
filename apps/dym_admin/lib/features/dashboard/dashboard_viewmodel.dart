import 'package:dym_admin/features/ops/admin_service.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';

/// Chiffre clé du pilotage (spec 073).
enum KpiKind { sales, orders, basket, deliveries, payments, signups }

/// Série affichée sur la courbe.
enum TrendMetric { orders, sales, delivered }

/// Destination ouverte depuis le tableau de bord.
enum DashboardLink {
  stuckOrders,
  disputes,
  tickets,
  drafts,
  orders,
  finance,
  clients,
  stores,
  live,
}

/// Chiffre prêt à afficher : valeur, valeur précédente, évolution.
class DashboardKpi {
  const new({
    required this.kind,
    required this.value,
    required this.previous,
    required this.spark,
    required this.link,
    this.delta,
    this.higherIsBetter = true,
  });

  final KpiKind kind;

  /// Texte de la valeur (montant, nombre, pourcentage) ; nul : pas de donnée.
  final String? value;
  final String? previous;

  /// Évolution en points de pourcentage ou en pour cent ; nulle : pas de
  /// comparaison possible.
  final int? delta;
  final List<double> spark;
  final DashboardLink link;
  final bool higherIsBetter;

  /// Nouveau : rien sur la période précédente.
  bool get isNew => delta == null && previous == null && value != null;
}

/// Tableau de bord de l'équipe (écran 67, refait par la spec 073).
class AdminDashboardViewModel extends AdminViewModel {
  new({required this.service, this.ai = false});

  final AdminService service;

  String period = 'day';
  AdminDashboard? data;

  /// Période comparée, courbe, entonnoir (spec 073).
  AdminOverview? overview;

  /// Positions hors zone (spec 065) ; absente si l'appel échoue.
  AdminCoverage? coverage;

  /// Livreurs et relances (spec 066) ; absente si l'appel échoue.
  AdminDispatch? dispatch;

  /// Messages, boutiques par origine, notifications (specs 070 à 072).
  AdminExchanges? exchanges;

  /// Section affichée : vue générale ou IA et paiements (77).
  bool ai;

  TrendMetric metric = TrendMetric.orders;

  void selectAi({required bool value}) {
    ai = value;
    notifyListeners();
  }

  void selectMetric(TrendMetric value) {
    metric = value;
    notifyListeners();
  }

  bool get ready => data != null && !failed;

  Future<void> load() => run(service.currencies, () async {
    final (result, over, cover, delivery, talk) = await (
      service.dashboard(period),
      service.overview(period),
      service.coverage(period),
      service.dispatch(period),
      service.exchanges(period),
    ).wait;
    if (result case Ok(:final value)) data = value;
    overview = over.valueOrNull;
    coverage = cover.valueOrNull;
    dispatch = delivery.valueOrNull;
    exchanges = talk.valueOrNull;
    return result.failureOrNull;
  });

  Future<void> selectPeriod(String value) async {
    period = value;
    await load();
  }

  /// Devise des montants du pilotage.
  String? get currency =>
      overview?.mainCurrency ?? data?.revenue.firstOrNull?.currencyCode;

  /// Unités d'une unité de compte dans la devise (100 pour deux décimales).
  int get _scale {
    final c = currencies[currency];
    if (c == null) return 1;
    var s = 1;
    for (var i = 0; i < c.minorUnits; i++) {
      s *= 10;
    }
    return s;
  }

  /// Évolution en % entre deux valeurs (nulle sans base).
  static int? change(num current, num previous) =>
      previous == 0 ? null : ((current - previous) * 100 / previous).round();

  /// Les six chiffres clés, comparés à la période précédente.
  List<DashboardKpi> get kpis {
    final o = overview;
    final code = currency;
    if (o == null) return const [];
    final cur = o.current;
    final prev = o.previous;
    final series = o.series;
    String? money(int? minor) =>
        minor == null || code == null ? null : this.money(minor, code);
    final salesCur = code == null ? 0 : cur.salesIn(code);
    final salesPrev = code == null ? 0 : prev.salesIn(code);
    final basketCur = code == null ? null : cur.basketIn(code);
    final basketPrev = code == null ? null : prev.basketIn(code);
    final delivCur = cur.deliveries.percent;
    final delivPrev = prev.deliveries.percent;
    final payCur = cur.payments.percent;
    final payPrev = prev.payments.percent;
    return [
      DashboardKpi(
        kind: KpiKind.sales,
        value: money(salesCur),
        previous: salesPrev == 0 ? null : money(salesPrev),
        delta: change(salesCur, salesPrev),
        spark: [
          if (code != null)
            for (final p in series) p.salesIn(code) / _scale,
        ],
        link: DashboardLink.finance,
      ),
      DashboardKpi(
        kind: KpiKind.orders,
        value: '${cur.orders}',
        previous: prev.orders == 0 ? null : '${prev.orders}',
        delta: change(cur.orders, prev.orders),
        spark: [for (final p in series) p.orders.toDouble()],
        link: DashboardLink.orders,
      ),
      DashboardKpi(
        kind: KpiKind.basket,
        value: money(basketCur),
        previous: money(basketPrev),
        delta: basketCur == null || basketPrev == null
            ? null
            : change(basketCur, basketPrev),
        spark: const [],
        link: DashboardLink.finance,
      ),
      DashboardKpi(
        kind: KpiKind.deliveries,
        value: delivCur?.toString(),
        previous: delivPrev?.toString(),
        // Taux : écart en points.
        delta: delivCur == null || delivPrev == null
            ? null
            : delivCur - delivPrev,
        spark: [for (final p in series) p.delivered.toDouble()],
        link: DashboardLink.orders,
      ),
      DashboardKpi(
        kind: KpiKind.payments,
        value: payCur?.toString(),
        previous: payPrev?.toString(),
        delta: payCur == null || payPrev == null ? null : payCur - payPrev,
        spark: const [],
        link: DashboardLink.finance,
      ),
      DashboardKpi(
        kind: KpiKind.signups,
        value: '${cur.signups}',
        previous: prev.signups == 0 ? null : '${prev.signups}',
        delta: change(cur.signups, prev.signups),
        spark: const [],
        link: DashboardLink.clients,
      ),
    ];
  }

  /// Valeurs de la courbe (ventes en unités de la devise).
  List<double> get trend {
    final o = overview;
    final code = currency;
    if (o == null) return const [];
    return [
      for (final p in o.series)
        switch (metric) {
          TrendMetric.orders => p.orders.toDouble(),
          TrendMetric.delivered => p.delivered.toDouble(),
          TrendMetric.sales => code == null ? 0 : p.salesIn(code) / _scale,
        },
    ];
  }

  /// Valeur d'un point formatée (info-bulle).
  String trendValue(int i) {
    final o = overview;
    final code = currency;
    if (o == null || i >= o.series.length) return '';
    final p = o.series[i];
    return switch (metric) {
      TrendMetric.orders => '${p.orders}',
      TrendMetric.delivered => '${p.delivered}',
      TrendMetric.sales => code == null ? '' : money(p.salesIn(code), code),
    };
  }

  /// Nombre compact pour l'axe (1 200 → 1,2 k).
  static String compact(double v) {
    if (v >= 1000000) return '${_trim(v / 1000000)} M';
    if (v >= 1000) return '${_trim(v / 1000)} k';
    return _trim(v);
  }

  static String _trim(double v) {
    final s = v >= 10 || v == v.roundToDouble()
        ? v.round().toString()
        : v.toStringAsFixed(1).replaceAll('.', ',');
    return s;
  }

  /// Rien à traiter (aucune alerte ouverte).
  bool get nothingToDo {
    final d = data;
    return d != null &&
        d.stuckOrders == 0 &&
        d.openDisputes == 0 &&
        d.openTickets == 0 &&
        d.draftStores == 0 &&
        (dispatch?.waiting ?? 0) == 0;
  }
}
