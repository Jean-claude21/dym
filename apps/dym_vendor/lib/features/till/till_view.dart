import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/till/till_service.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'till_sheets.dart';
part 'till_viewmodel.dart';

/// « Ma caisse » : jour (en app, hors app, par moyen), solde, versements,
/// ventes hors app à la main ou à la voix.
class TillView extends StackedView<TillViewModel> {
  const new({
    required this.service,
    required this.onBack,
    super.key,
    this.onQr,
    this.header,
  });

  /// En-tête de « Mon argent » ; nul : la page porte le sien.
  final PreferredSizeWidget? header;

  final TillService service;
  final VoidCallback onBack;

  /// Encaisser par QR (spec 046) ; la caisse est relue au retour.
  final Future<void> Function()? onQr;

  @override
  TillViewModel viewModelBuilder(BuildContext context) =>
      TillViewModel(service: service);

  @override
  void onViewModelReady(TillViewModel viewModel) => unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, TillViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final till = vm.till;
    return Scaffold(
      backgroundColor: c.background,
      appBar:
          header ??
          DymPageAppBar(
            title: l10n.tillTitle,
            onBack: onBack,
            backLabel: l10n.authBack,
          ),
      body: SafeArea(
        child: till == null
            ? Center(
                child: vm.failure == null
                    ? const CircularProgressIndicator()
                    : DymStateView(
                        kind: vm.failure is NetworkFailure
                            ? DymStateKind.offline
                            : DymStateKind.error,
                        title: vm.failure is NetworkFailure
                            ? l10n.errorOffline
                            : l10n.errorGeneric,
                        message: l10n.tillLoadError,
                        actionLabel: l10n.retry,
                        onAction: vm.load,
                      ),
              )
            : RefreshIndicator(
                onRefresh: vm.load,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    DymLayout.gutter(context),
                    DymTokenSpace.s2,
                    DymLayout.gutter(context),
                    DymTokenSpace.s5,
                  ),
                  children: [
                    for (final w in <Widget>[
                      // Total du jour en grand, comme l'encaissement.
                      Text(
                        l10n.tillTodayLabel,
                        style: t.body.copyWith(color: c.textSecondary),
                      ),
                      Text(
                        vm.money(till.todayMinor),
                        style: t.display.copyWith(
                          fontSize: 40,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: DymTokenSpace.s2),
                      _Split(
                        left: (
                          l10n.tillInApp(till.todayAppCount),
                          vm.money(till.todayAppMinor),
                        ),
                        right: (
                          l10n.tillOffApp(till.todayOffAppCount),
                          vm.money(till.todayOffAppMinor),
                        ),
                      ),
                      if (till.byMethod.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                          child: Text(
                            [
                              for (final e in till.byMethod.entries)
                                [
                                  tillMethodLabel(l10n, e.key),
                                  vm.money(e.value),
                                ].join(' '),
                            ].join(' · '),
                            style: t.label.copyWith(
                              color: c.textSecondary,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      const SizedBox(height: DymTokenSpace.s4),
                      // Vendre d'abord : vente cash (dictée possible), QR.
                      Row(
                        children: [
                          Expanded(
                            child: DymButton(
                              label: l10n.vendorCashSale,
                              icon: Icons.add_rounded,
                              onPressed: () => _saleSheet(context, vm),
                            ),
                          ),
                          if (onQr case final qr?) ...[
                            const SizedBox(width: DymTokenSpace.s2),
                            Expanded(
                              child: DymButton(
                                label: l10n.vendorCharge,
                                icon: Icons.qr_code_2_rounded,
                                variant: DymButtonVariant.secondary,
                                onPressed: () async {
                                  await qr();
                                  await vm.load();
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (vm.problem case final p?)
                        Padding(
                          padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                          child: Text(
                            tillProblem(l10n, p),
                            style: t.body.copyWith(color: c.pimentStrong),
                          ),
                        ),
                      const SizedBox(height: DymTokenSpace.s4),
                      Text(
                        l10n.tillSales,
                        style: t.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (till.sales.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: DymTokenSpace.s2,
                          ),
                          child: Text(
                            l10n.tillNoSale,
                            style: t.body.copyWith(color: c.textSecondary),
                          ),
                        ),
                      for (final (i, s) in till.sales.indexed) ...[
                        if (i > 0) Divider(height: 1, color: c.hairline),
                        _SaleRow(
                          label: s.label,
                          method: tillMethodLabel(l10n, s.method),
                          amount: vm.money(s.amountMinor),
                          voided: s.voided,
                          voidLabel: l10n.tillVoid,
                          onVoid: s.voided ? null : () => vm.voidSale(s),
                        ),
                      ],
                      const SizedBox(height: DymTokenSpace.s4),
                      Divider(height: 1, color: c.hairline),
                      // Solde chez DYM et versement.
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              color: c.textPrimary,
                            ),
                            const SizedBox(width: DymTokenSpace.s3),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(l10n.tillBalance, style: t.body),
                                  Text(
                                    vm.money(till.balanceMinor),
                                    style: t.body.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed:
                                  till.balanceMinor <= 0 ||
                                      !till.simulatedPayout ||
                                      vm.acting
                                  ? null
                                  : () => _payoutSheet(context, vm),
                              icon: const Icon(Icons.account_balance_outlined),
                              label: Text(l10n.tillPayout),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: c.hairline),
                      if (till.payouts.isNotEmpty) ...[
                        const SizedBox(height: DymTokenSpace.s4),
                        Text(
                          l10n.tillPayouts,
                          style: t.body.copyWith(fontWeight: FontWeight.w600),
                        ),
                        for (final (i, p) in till.payouts.indexed) ...[
                          if (i > 0) Divider(height: 1, color: c.hairline),
                          _SaleRow(
                            label: MaterialLocalizations.of(context)
                                .formatShortDate(p.at.toLocal()),
                            method: l10n.tillPayout,
                            amount: vm.money(p.amountMinor),
                          ),
                        ],
                      ],
                    ])
                      DymContentWidth(child: w),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Deux montants côte à côte, séparés par un filet (en app · hors app).
class _Split extends StatelessWidget {
  const new({required this.left, required this.right});

  final (String, String) left;
  final (String, String) right;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    Widget half((String, String) v) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            v.$1,
            style: t.label.copyWith(
              color: c.textSecondary,
              fontWeight: FontWeight.w400,
            ),
          ),
          Text(v.$2, style: t.body.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s2),
      decoration: BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: c.hairline)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            half(left),
            VerticalDivider(width: DymTokenSpace.s4, color: c.hairline),
            half(right),
          ],
        ),
      ),
    );
  }
}

/// Vente (ou versement) en ligne à filet ; annulation discrète.
class _SaleRow extends StatelessWidget {
  const new({
    required this.label,
    required this.method,
    required this.amount,
    this.voided = false,
    this.voidLabel,
    this.onVoid,
  });

  final String label;
  final String method;
  final String amount;
  final bool voided;
  final String? voidLabel;
  final VoidCallback? onVoid;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: t.body.copyWith(
                    decoration: voided ? TextDecoration.lineThrough : null,
                    color: voided ? c.textSecondary : c.textPrimary,
                  ),
                ),
                Text(
                  method,
                  style: t.label.copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: t.body.copyWith(
              fontWeight: FontWeight.w700,
              color: voided ? c.textSecondary : c.textPrimary,
            ),
          ),
          if (onVoid case final undo?)
            IconButton(
              tooltip: voidLabel,
              onPressed: undo,
              icon: Icon(Icons.undo_rounded, color: c.textSecondary),
            ),
        ],
      ),
    );
  }
}
