import 'package:dym_admin/features/ops/admin_service.dart';
import 'package:dym_admin/features/ops/admin_texts.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_admin/features/orders/orders_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'order_actions.dart';
part 'order_detail_view.dart';

AdminTone _statusTone(OrderStatus s) => switch (s) {
  OrderStatus.pending || OrderStatus.preparing => AdminTone.warning,
  OrderStatus.accepted ||
  OrderStatus.ready ||
  OrderStatus.outForDelivery ||
  OrderStatus.delivered => AdminTone.success,
  _ => AdminTone.neutral,
};

AdminTone _paymentTone(PaymentStatus s) => switch (s) {
  PaymentStatus.paid => AdminTone.success,
  PaymentStatus.failed => AdminTone.danger,
  PaymentStatus.awaitingPayment => AdminTone.warning,
  _ => AdminTone.neutral,
};

// ------------------------------------------------------------------ 52

/// Écran 52 : commandes (filtres, recherche, bloquées en tête de lecture).
class AdminOrdersView extends StackedView<AdminOrdersViewModel> {
  const new({
    required this.service,
    required this.onOpen,
    super.key,
    this.clock = DateTime.now,
  });

  final AdminService service;
  final ValueChanged<String> onOpen;
  final DateTime Function() clock;

  @override
  AdminOrdersViewModel viewModelBuilder(BuildContext context) =>
      AdminOrdersViewModel(service: service);

  @override
  void onViewModelReady(AdminOrdersViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    AdminOrdersViewModel viewModel,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    final page = vm.page;
    final now = clock();
    return AdminPage(
      title: l10n.navOrders,
      actions: [
        SizedBox(
          width: 420,
          child: DymTextField(
            label: l10n.adminOrderSearch,
            icon: Icons.search_rounded,
            textInputAction: TextInputAction.search,
            onSubmitted: vm.search,
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s2,
            children: [
              for (final f in AdminOrderFilter.values)
                DymFilterChip(
                  label: switch (f) {
                    AdminOrderFilter.all => l10n.adminFilterAll,
                    AdminOrderFilter.pending => l10n.orderStatusPending,
                    AdminOrderFilter.active => l10n.adminFilterActive,
                    AdminOrderFilter.stuck => l10n.adminFilterStuck(
                      page?.stuckCount ?? 0,
                    ),
                    AdminOrderFilter.delivered => l10n.adminFilterDelivered,
                    AdminOrderFilter.closed => l10n.adminFilterClosed,
                  },
                  icon: f == AdminOrderFilter.stuck
                      ? Icons.report_rounded
                      : null,
                  selected: vm.filter == f,
                  onTap: () => vm.selectFilter(f),
                ),
            ],
          ),
          const SizedBox(height: DymTokenSpace.s3),
          if (!vm.ready || page == null)
            AdminState(failure: vm.isBusy ? null : vm.failure, onRetry: vm.load)
          else
            AdminCard(
              padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (page.orders.isEmpty)
                    AdminEmpty(l10n.adminNoOrders)
                  else ...[
                    if (DymWindowClass.of(context) >= DymWindowClass.expanded)
                      const _OrderHeader(),
                    for (final o in page.orders)
                      _OrderRow(
                        row: o,
                        amount: vm.money(o.totalMinor, o.currencyCode),
                        now: now,
                        onTap: () => onOpen(o.id),
                      ),
                  ],
                  _Pager(vm: vm, total: page.total, shown: page.orders.length),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OrderHeader extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final style = context.dym.text.label.copyWith(
      color: context.dym.colors.textSecondary,
      fontWeight: FontWeight.w700,
    );
    Widget cell(String text, int flex, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: flex,
          child: Text(text, style: style, textAlign: align),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DymTokenSpace.s4,
        DymTokenSpace.s2,
        DymTokenSpace.s4,
        DymTokenSpace.s2,
      ),
      child: Row(
        children: [
          cell(l10n.adminColNumber, 2),
          cell(l10n.adminColStore, 3),
          cell(l10n.adminColCustomer, 2),
          cell(l10n.adminColStatus, 3),
          cell(l10n.adminColPayment, 3),
          cell(l10n.adminColAmount, 2, align: TextAlign.end),
          cell(l10n.adminColSince, 2, align: TextAlign.end),
        ],
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const new({
    required this.row,
    required this.amount,
    required this.now,
    required this.onTap,
  });

  final AdminOrderRow row;
  final String amount;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final wide = DymWindowClass.of(context) >= DymWindowClass.expanded;
    final status = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AdminPill(
          orderStatusLabel(l10n, row.status),
          tone: _statusTone(row.status),
        ),
        if (row.stuck)
          Text(
            l10n.adminStuck,
            style: t.label.copyWith(
              color: c.pimentStrong,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
    final payment = AdminPill(
      paymentStatusLabel(l10n, row.paymentStatus),
      tone: _paymentTone(row.paymentStatus),
    );
    final since = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.schedule_rounded,
          size: 18,
          color: row.stuck ? c.pimentStrong : c.textSecondary,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            sinceLabel(l10n, row.lastChangeAt, now),
            style: t.label.copyWith(
              color: row.stuck ? c.pimentStrong : c.textSecondary,
            ),
          ),
        ),
      ],
    );
    final content = wide
        ? Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  row.reference,
                  style: t.title.copyWith(fontSize: 15),
                ),
              ),
              Expanded(flex: 3, child: Text(row.storeName, style: t.body)),
              Expanded(
                flex: 2,
                child: Text(row.customerFirstName ?? '', style: t.body),
              ),
              Expanded(
                flex: 3,
                child: Align(alignment: Alignment.centerLeft, child: status),
              ),
              Expanded(
                flex: 3,
                child: Align(alignment: Alignment.centerLeft, child: payment),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  amount,
                  textAlign: TextAlign.end,
                  style: t.title.copyWith(fontSize: 15),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(alignment: Alignment.centerRight, child: since),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${row.reference} · ${row.storeName}',
                      style: t.title.copyWith(fontSize: 15),
                    ),
                  ),
                  Text(amount, style: t.title.copyWith(fontSize: 15)),
                ],
              ),
              Text(row.customerFirstName ?? '', style: t.label),
              const SizedBox(height: 4),
              Wrap(
                spacing: DymTokenSpace.s2,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [status, payment, since],
              ),
            ],
          );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.hairline)),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: DymTokenSpace.s4,
            vertical: DymTokenSpace.s2,
          ),
          child: content,
        ),
      ),
    );
  }
}

class _Pager extends StatelessWidget {
  const new({required this.vm, required this.total, required this.shown});

  final AdminOrdersViewModel vm;
  final int total;
  final int shown;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final from = total == 0 ? 0 : vm.offset + 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DymTokenSpace.s4,
        DymTokenSpace.s2,
        DymTokenSpace.s2,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.adminPageRange(from, vm.offset + shown, total),
              style: context.dym.text.label.copyWith(
                color: context.dym.colors.textSecondary,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.adminPrevious,
            onPressed: vm.hasPrevious ? vm.previousPage : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          IconButton(
            tooltip: l10n.adminNext,
            onPressed: vm.hasNext ? vm.nextPage : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}
