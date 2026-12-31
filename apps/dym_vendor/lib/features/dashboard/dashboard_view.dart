import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/dashboard/dashboard_service.dart';
import 'package:dym_vendor/features/dashboard/dashboard_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'dashboard_insights.dart';

/// « Aujourd'hui » de la vendeuse (design « Épuré », planche 04) : encaisser
/// en premier, ventes de la période, ce qui demande une action.
class DashboardView extends StackedView<DashboardViewModel> {
  const new({
    required this.service,
    required this.onOrders,
    required this.onProducts,
    super.key,
    this.onMessages,
    this.onTill,
    this.onCharge,
    this.onPublish,
    this.greeting,
    this.bell,
    this.openTile,
  });

  /// « Ouverte / Fermée », sous le salut ; nul : masqué.
  final Widget? openTile;

  /// Cloche des notifications (spec 097) ; nulle : masquée.
  final Widget? bell;

  final DashboardService service;
  final VoidCallback onOrders;
  final VoidCallback onProducts;

  /// Messages (V-DASH-04) ; nul : non affiché.
  final VoidCallback? onMessages;

  /// « Vente cash » : la caisse (spec 045), ventes hors app.
  final VoidCallback? onTill;

  /// « Encaisser » : QR ou code pour la cliente (spec 046).
  final VoidCallback? onCharge;

  /// Publier un statut (statuts actifs seulement, spec 077).
  final VoidCallback? onPublish;

  /// « Bonjour Fatou » ; nul : titre de la page.
  final String? greeting;

  @override
  DashboardViewModel viewModelBuilder(BuildContext context) =>
      DashboardViewModel(service: service);

  @override
  void onViewModelReady(DashboardViewModel viewModel) => viewModel.load();

  @override
  Widget builder(BuildContext context, DashboardViewModel vm, Widget? child) {
    final l = DymLocalizations.of(context);
    final c = context.dym.colors;
    final t = context.dym.text;
    if (!vm.ready) {
      return SafeArea(
        child: vm.failure == null
            ? Center(child: CircularProgressIndicator(color: c.brand))
            : DymStateView(
                kind: vm.offline ? DymStateKind.offline : DymStateKind.error,
                title: vm.offline ? l.errorOffline : l.errorGeneric,
                message: l.errorLoadMessage,
                actionLabel: l.retry,
                onAction: vm.load,
              ),
      );
    }
    final summary = vm.summary!;
    // Seulement ce qui demande un geste : une ligne à zéro ne dit rien.
    final todo = <Widget>[
      if (summary.activeOrders > 0)
        _Row(
          icon: Icons.inventory_2_outlined,
          title: l.dashboardActiveOrders(summary.activeOrders),
          onTap: onOrders,
        ),
      if (onMessages case final messages? when vm.unreadMessages > 0)
        _Row(
          icon: Icons.chat_bubble_outline_rounded,
          title: l.dashboardUnreadMessages(vm.unreadMessages),
          onTap: messages,
        ),
      if (summary.outOfStock > 0)
        _Row(
          icon: Icons.remove_shopping_cart_outlined,
          title: l.dashboardStock(summary.outOfStock),
          onTap: onProducts,
        ),
    ];
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            DymLayout.gutter(context),
            16,
            DymLayout.gutter(context),
            24,
          ),
          children: [
            DymContentWidth.form(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(greeting ?? l.navToday, style: t.display),
                        ),
                      ),
                      ?bell,
                    ],
                  ),
                  ?openTile,
                  // Commandes en attente : d'abord, et en couleur (spec 076).
                  if (summary.pendingOrders > 0) ...[
                    const SizedBox(height: DymTokenSpace.s3),
                    _Urgent(
                      count: summary.pendingOrders,
                      respondBy: summary.respondBy,
                      onTap: onOrders,
                    ),
                  ],
                  const SizedBox(height: DymTokenSpace.s4),
                  // Encaisser en premier (PARCOURS, Fatou).
                  Row(
                    children: [
                      if (onCharge case final charge?)
                        Expanded(
                          child: DymButton(
                            label: l.vendorCharge,
                            icon: Icons.qr_code_2_rounded,
                            onPressed: charge,
                          ),
                        ),
                      if (onCharge != null && onTill != null)
                        const SizedBox(width: DymTokenSpace.s2),
                      if (onTill case final till?)
                        Expanded(
                          child: DymButton(
                            label: l.vendorCashSale,
                            icon: Icons.payments_outlined,
                            variant: DymButtonVariant.secondary,
                            onPressed: till,
                          ),
                        ),
                    ],
                  ),
                  if (onPublish case final publish?) ...[
                    const SizedBox(height: DymTokenSpace.s2),
                    DymButton(
                      label: l.vendorPublishStatus,
                      icon: Icons.add_a_photo_outlined,
                      variant: DymButtonVariant.secondary,
                      onPressed: publish,
                    ),
                  ],
                  if (vm.failure != null)
                    Padding(
                      padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                      child: Text(
                        vm.offline
                            ? l.dashboardOffline
                            : l.dashboardRefreshFailed,
                        style: t.label.copyWith(color: c.textSecondary),
                      ),
                    ),
                  if (todo.isNotEmpty) ...[
                    const SizedBox(height: DymTokenSpace.s4),
                    Text(l.dashboardToDo, style: t.title),
                    for (final (i, row) in todo.indexed) ...[
                      if (i > 0) Divider(height: 1, color: c.hairline),
                      row,
                    ],
                  ],
                  const SizedBox(height: DymTokenSpace.s5),
                  _Periods(vm: vm),
                  const SizedBox(height: DymTokenSpace.s3),
                  Text(
                    l.dashboardRevenue,
                    style: t.body.copyWith(color: c.textSecondary),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      vm.revenue?.format() ?? '',
                      style: t.display.copyWith(
                        fontSize: 38,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                  if (summary.revenueChange case final change?) ...[
                    const SizedBox(height: 4),
                    _Delta(
                      change: change,
                      vs: switch (vm.period) {
                        DashboardPeriod.week => l.vendorVsWeek,
                        DashboardPeriod.month => l.vendorVsMonth,
                        DashboardPeriod.day => l.vendorVsDay,
                      },
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    l.dashboardTotals(
                      summary.orderCount,
                      summary.pendingPayments,
                    ),
                    style: t.label.copyWith(
                      color: c.textSecondary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  if (summary.orderCount == 0) ...[
                    const SizedBox(height: DymTokenSpace.s1),
                    Text(
                      l.dashboardEmpty,
                      style: t.label.copyWith(
                        color: c.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                  if (vm.insights case final insights?)
                    _Insights(
                      insights: insights,
                      money: (minor) => vm.config?.money(minor).format() ?? '',
                      onProducts: onProducts,
                    ),
                  const SizedBox(height: DymTokenSpace.s3),
                  Text(
                    l.dashboardRecapHint,
                    style: t.label.copyWith(
                      color: c.textSecondary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Commandes qui attendent une réponse : carte pêche, heure limite, bouton.
class _Urgent extends StatelessWidget {
  const new({required this.count, required this.respondBy, this.onTap});

  final int count;
  final DateTime? respondBy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l = DymLocalizations.of(context);
    final by = respondBy;
    return Material(
      color: c.tintPeche,
      borderRadius: BorderRadius.circular(DymTokenRadius.tile),
      child: InkWell(
        borderRadius: BorderRadius.circular(DymTokenRadius.tile),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(DymTokenSpace.s3),
          child: Row(
            children: [
              Icon(
                Icons.notifications_active_rounded,
                color: c.originMaisonFg,
                size: 30,
              ),
              const SizedBox(width: DymTokenSpace.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.vendorUrgentTitle(count),
                      style: t.title.copyWith(
                        fontSize: 18,
                        color: c.originMaisonFg,
                      ),
                    ),
                    if (by != null)
                      Text(
                        l.vendorRespondBefore(
                          TimeOfDay.fromDateTime(by.toLocal()).format(context),
                        ),
                        style: t.label.copyWith(color: c.originMaisonFg),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: DymTokenSpace.s2),
              Text(
                l.vendorUrgentAction,
                style: t.label.copyWith(
                  color: c.originMaisonFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: c.originMaisonFg),
            ],
          ),
        ),
      ),
    );
  }
}
