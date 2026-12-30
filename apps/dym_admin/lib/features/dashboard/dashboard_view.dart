import 'package:dym_admin/features/dashboard/admin_charts.dart';
import 'package:dym_admin/features/dashboard/ai_health_view.dart';
import 'package:dym_admin/features/dashboard/dashboard_cards.dart';
import 'package:dym_admin/features/dashboard/dashboard_viewmodel.dart';
import 'package:dym_admin/features/ops/admin_metric.dart';
import 'package:dym_admin/features/ops/admin_service.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

export 'dashboard_viewmodel.dart';

class AdminDashboardView extends StackedView<AdminDashboardViewModel> {
  const new({
    required this.service,
    required this.onOpen,
    super.key,
    this.initialAi = false,
  });

  /// Ouvre sur « IA et paiements » (lien d'alerte, galerie).
  final bool initialAi;

  final AdminService service;
  final ValueChanged<DashboardLink> onOpen;

  @override
  AdminDashboardViewModel viewModelBuilder(BuildContext context) =>
      AdminDashboardViewModel(service: service, ai: initialAi);

  @override
  void onViewModelReady(AdminDashboardViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    AdminDashboardViewModel viewModel,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final d = vm.data;
    final actions = [
      AdminSegmented(
        options: [
          (false, l10n.adminDashboardOverview),
          (true, l10n.adminDashboardAi),
        ],
        selected: vm.ai,
        onSelect: (v) => vm.selectAi(value: v),
      ),
      if (!vm.ai)
        AdminSegmented(
          options: [
            ('day', l10n.dashboardDay),
            ('week', l10n.dashboardWeek),
            ('month', l10n.dashboardMonth),
          ],
          selected: vm.period,
          onSelect: vm.selectPeriod,
        ),
    ];
    AdminPage page(Widget child) => AdminPage(
      title: l10n.adminNavDashboard,
      actions: actions,
      child: child,
    );
    if (vm.ai) return page(AdminAiHealthView(service: service));
    if (!vm.ready || d == null) {
      return page(
        AdminState(failure: vm.isBusy ? null : vm.failure, onRetry: vm.load),
      );
    }
    const gap = SizedBox(height: DymTokenSpace.s5);
    final o = vm.overview;
    return page(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // D'abord ce qui attend l'équipe, à côté des chiffres du moment.
          AdminRow(
            items: [
              (5, DashboardTodo(vm: vm, onOpen: onOpen)),
              if (o != null) (7, DashboardFigures(vm: vm, onOpen: onOpen)),
            ],
          ),
          gap,
          if (o != null) ...[
            AdminRow(
              items: [
                (8, DashboardTrend(vm: vm)),
                (4, DashboardOutcomes(outcomes: o.outcomes)),
              ],
            ),
            gap,
          ],
          AdminRow(
            items: [
              (4, DashboardTopStores(vm: vm, onOpen: onOpen)),
              (4, DashboardAisles(vm: vm)),
              if (o != null) (4, DashboardJourney(funnel: o.funnel)),
            ],
          ),
          gap,
          AdminRow(
            items: [
              (4, DashboardDelivery(vm: vm)),
              if (vm.exchanges case final x?) (4, DashboardExchanges(x: x)),
              (4, DashboardAudience(data: d, coverage: vm.coverage)),
            ],
          ),
        ],
      ),
    );
  }
}
