import 'dart:async';

import 'package:dym_admin/features/ops/admin_texts.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_admin/features/ops_center/ops_settings_panel.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'ops_center_viewmodel.dart';

String _problemLabel(DymLocalizations l10n, String code) => switch (code) {
  'invalid' => l10n.opsInvalid,
  'country_out_of_scope' => l10n.opsOutOfScope,
  'nothing_owed' => l10n.opsNothingOwed,
  'not_admin' => l10n.opsNotAdmin,
  'offline' => l10n.errorOffline,
  _ => l10n.errorGeneric,
};

/// Onglet « Opérations » de l'admin.
class OpsCenterView extends StackedView<OpsCenterViewModel> {
  const new({
    required this.service,
    required this.onOpenOrder,
    super.key,
    this.refresh,
  });

  final OpsCenterService service;
  final ValueChanged<String> onOpenOrder;

  /// Rafraîchissement de la vue en direct (30 s par défaut).
  final Duration? refresh;

  @override
  OpsCenterViewModel viewModelBuilder(BuildContext context) =>
      OpsCenterViewModel(service: service, refresh: refresh);

  @override
  void onViewModelReady(OpsCenterViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, OpsCenterViewModel vm, Widget? child) {
    final l10n = DymLocalizations.of(context);
    final live = vm.live;
    if (live == null) {
      return AdminPage(
        title: l10n.opsTitle,
        child: vm.failure != null
            ? AdminState(failure: vm.failure, onRetry: vm.load)
            : vm.isBusy || vm.country != null
            ? const Center(child: CircularProgressIndicator())
            : AdminEmpty(l10n.opsNoCountry),
      );
    }
    final settings = vm.showSettings;
    return AdminPage(
      title: settings ? l10n.opsSettingsTitle : l10n.opsTitle,
      leading: settings
          ? IconButton(
              tooltip: l10n.authBack,
              onPressed: vm.toggleSettings,
              icon: const Icon(Icons.arrow_back_rounded),
            )
          : null,
      actions: [
        if (vm.countries.length > 1)
          Wrap(
            runSpacing: DymTokenSpace.s2,
            spacing: DymTokenSpace.s2,
            children: [
              for (final code in vm.countries)
                ChoiceChip(
                  label: Text(code),
                  selected: vm.country == code,
                  onSelected: (_) => vm.selectCountry(code),
                ),
            ],
          ),
        if (!settings)
          TextButton.icon(
            onPressed: vm.toggleSettings,
            icon: const Icon(Icons.tune_rounded),
            label: Text(l10n.opsSettingsTab),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vm.problem case final p?) AdminAlert(_problemLabel(l10n, p)),
          if (settings)
            OpsSettingsPanel(key: ValueKey(vm.country), vm: vm)
          else
            _Live(vm: vm, live: live, onOpenOrder: onOpenOrder),
        ],
      ),
    );
  }
}

class _Live extends StatelessWidget {
  const new({required this.vm, required this.live, required this.onOpenOrder});

  final OpsCenterViewModel vm;
  final OpsLive live;
  final ValueChanged<String> onOpenOrder;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    // Chiffres-clés en ligne, sans cadre.
    Widget stat(String value, String label) => ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 112),
      child: Container(
        padding: const EdgeInsets.only(right: DymTokenSpace.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: t.display.copyWith(fontSize: 26, color: c.textPrimary),
            ),
            Text(
              label,
              style: t.label.copyWith(
                color: c.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
    int count(OrderStatus s) => live.ordersByStatus[s] ?? 0;
    final figures = [
      for (final status in const [
        OrderStatus.pending,
        OrderStatus.ready,
        OrderStatus.outForDelivery,
        OrderStatus.delivered,
      ])
        stat('${count(status)}', orderStatusLabel(l10n, status)),
      stat(
        '${count(OrderStatus.accepted) + count(OrderStatus.preparing)}',
        orderStatusLabel(l10n, OrderStatus.preparing),
      ),
      stat(vm.money(live.deliveredMinor, live.currencyCode), l10n.opsDelivered),
      stat('${live.couriersOnline}', l10n.opsCouriersOnline),
    ];
    // Dans l'ordre de la commande : en préparation suit en attente.
    figures.insert(1, figures.removeAt(4));
    final waiting = [
      (l10n.opsMissionsWaiting, live.missionsWaiting),
      (l10n.adminNavDisputes, live.openDisputes),
      (l10n.adminNavSupport, live.openTickets),
      (l10n.adminNavModeration, live.openReports),
    ].where((e) => e.$2 > 0);
    final stranded = live.missionsWaiting > 0 && live.couriersOnline == 0;
    const gap = SizedBox(height: DymTokenSpace.s4);
    // D'abord ce qui demande un geste ; une rubrique vide ne s'affiche pas.
    final todo = [
      if (live.alerts.isNotEmpty)
        AdminCard(
          title: l10n.opsAlerts,
          child: Column(
            children: [
              for (final (i, a) in live.alerts.indexed)
                _OpsLine(
                  first: i == 0,
                  title: a.storeName,
                  subtitle: [
                    orderStatusLabel(l10n, a.status),
                    if (a.delivery && !a.hasCourier) l10n.opsNoCourier,
                  ].join(' · '),
                  onTap: () => onOpenOrder(a.orderId),
                  trailing: [
                    Text(
                      opsDelayLabel(l10n, a.minutes),
                      style: t.title.copyWith(color: c.pimentStrong),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.textSecondary),
                  ],
                ),
            ],
          ),
        ),
      if (vm.signals.isNotEmpty)
        AdminCard(
          title: l10n.opsFraud,
          child: Column(
            children: [
              for (final (i, f) in vm.signals.indexed)
                _OpsLine(
                  first: i == 0,
                  title: '${fraudKindLabel(l10n, f.kind)} · ${f.count}',
                  subtitle: f.subject ?? '',
                  trailing: [
                    TextButton(
                      onPressed: () => vm.decideFraud(f, confirm: false),
                      child: Text(l10n.opsFraudDismiss),
                    ),
                    OutlinedButton(
                      onPressed: () => vm.decideFraud(f, confirm: true),
                      child: Text(l10n.opsFraudConfirm),
                    ),
                  ],
                ),
            ],
          ),
        ),
      if (live.courierCash.isNotEmpty)
        AdminCard(
          title: l10n.opsCourierCash,
          child: Column(
            children: [
              for (final (i, d) in live.courierCash.indexed)
                _OpsLine(
                  first: i == 0,
                  title: vm.money(d.amountMinor, d.currencyCode),
                  subtitle: '${d.name} · ${d.phone}',
                  trailing: [
                    OutlinedButton(
                      onPressed: () => vm.confirmCash(d),
                      child: Text(l10n.opsCashReceived),
                    ),
                  ],
                ),
            ],
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (waiting.isNotEmpty) ...[
          Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s2,
            children: [
              for (final (label, n) in waiting)
                AdminPill(
                  '$label · $n',
                  tone: stranded && label == l10n.opsMissionsWaiting
                      ? AdminTone.danger
                      : AdminTone.warning,
                ),
            ],
          ),
          gap,
        ],
        if (todo.isEmpty)
          AdminCard(child: AdminEmpty(l10n.adminTodoNone))
        else
          for (final (i, card) in todo.indexed) ...[if (i > 0) gap, card],
        const SizedBox(height: DymTokenSpace.s5),
        Text(l10n.opsLast24h, style: t.title),
        const SizedBox(height: DymTokenSpace.s3),
        Wrap(runSpacing: DymTokenSpace.s4, children: figures),
      ],
    );
  }
}

/// Une chose à traiter : ce que c'est, puis le geste (dessous sur téléphone).
class _OpsLine extends StatelessWidget {
  const new({
    required this.first,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
  });

  final bool first;
  final String title;
  final String subtitle;
  final List<Widget> trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final narrow = MediaQuery.sizeOf(context).width < 600 && onTap == null;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: t.body.copyWith(fontWeight: FontWeight.w600)),
        if (subtitle.isNotEmpty)
          Text(subtitle, style: t.label.copyWith(color: c.textSecondary)),
      ],
    );
    final actions = Wrap(
      spacing: DymTokenSpace.s2,
      runSpacing: DymTokenSpace.s1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: trailing,
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: c.hairline)),
        ),
        child: narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [text, actions],
              )
            : Row(
                children: [
                  Expanded(child: text),
                  const SizedBox(width: DymTokenSpace.s3),
                  actions,
                ],
              ),
      ),
    );
  }
}

/// Retard lisible : minutes, puis heures, puis jours.
String opsDelayLabel(DymLocalizations l10n, int minutes) => switch (minutes) {
  >= 1440 => l10n.opsDelayDays(minutes ~/ 1440, minutes % 1440 ~/ 60),
  >= 60 => l10n.opsDelayHours(minutes ~/ 60, minutes % 60),
  _ => l10n.opsMinutes(minutes),
};
