import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_client/features/wallet/people/people_wallet.dart';
import 'package:dym_client/features/wallet/qr_pay_view.dart';
import 'package:dym_client/features/wallet/wallet_rows.dart';
import 'package:dym_client/features/wallet/wallet_service.dart';
import 'package:dym_client/features/wallet/wallet_sheets.dart';
import 'package:dym_client/features/wallet/wallet_viewmodel.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// « Mon wallet » (spec 025) : solde, poches, mouvements ; recharge simulée en
/// test, transferts, poches libres.
class WalletView extends StackedView<WalletViewModel> {
  const new({
    required this.service,
    required this.onBack,
    super.key,
    this.people,
  });

  final WalletService service;
  final VoidCallback onBack;

  /// Avoir entre personnes (spec 100) ; absent : bouton masqué.
  final PeopleWalletService? people;

  @override
  WalletViewModel viewModelBuilder(BuildContext context) =>
      WalletViewModel(service: service);

  @override
  void onViewModelReady(WalletViewModel viewModel) => viewModel.load();

  @override
  Widget builder(BuildContext context, WalletViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final wallet = vm.wallet;
    final Widget body;
    if (!vm.ready || wallet == null) {
      body = DiscoveryState(
        failure: vm.isBusy ? null : vm.failure,
        onRetry: vm.load,
      );
    } else {
      body = RefreshIndicator(
        onRefresh: vm.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            DymContentWidth.form(
              child: _Balance(vm: vm, wallet: wallet, people: people),
            ),
            if (vm.walletError != null)
              DymContentWidth.form(
                child: CartIssue(
                  label: walletErrorLabel(l10n, vm.walletError!),
                ),
              ),
            const SizedBox(height: DymTokenSpace.s5),
            DymContentWidth.form(
              child: DymSectionHeader(
                title: l10n.walletPockets,
                actionLabel: l10n.walletNewPocket,
                onAction: vm.acting ? null : () => showPocketSheet(context, vm),
              ),
            ),
            if (wallet.pockets.isEmpty)
              DymContentWidth.form(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: DymTokenSpace.s2,
                  ),
                  child: Text(
                    l10n.walletPocketsEmpty,
                    style: context.dym.text.body.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
            for (final (i, pocket) in wallet.pockets.indexed)
              DymContentWidth.form(
                child: Column(
                  children: [
                    if (i > 0) Divider(height: 1, color: c.hairline),
                    PocketRow(
                      pocket: pocket,
                      vm: vm,
                      onArchive: vm.acting ? null : () => vm.archive(pocket.id),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: DymTokenSpace.s4),
            DymContentWidth.form(
              child: DymSectionHeader(title: l10n.walletMovements),
            ),
            if (wallet.movements.isEmpty)
              DymContentWidth.form(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: DymTokenSpace.s2,
                  ),
                  child: Text(
                    l10n.walletMovementsEmpty,
                    style: context.dym.text.body.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
            for (final (i, m) in wallet.movements.indexed)
              DymContentWidth.form(
                child: Column(
                  children: [
                    if (i > 0) Divider(height: 1, color: c.hairline),
                    MovementRow(movement: m, vm: vm),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: l10n.walletTitle, onBack: onBack),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

String walletErrorLabel(DymLocalizations l10n, WalletError error) =>
    switch (error) {
      WalletError.insufficient => l10n.walletErrorInsufficient,
      WalletError.received => l10n.walletErrorReceived,
      WalletError.amount => l10n.walletErrorAmount,
      WalletError.topupDisabled => l10n.walletErrorTopupDisabled,
      WalletError.pocketLimit => l10n.walletErrorPocketLimit,
      WalletError.offline => l10n.errorOffline,
      WalletError.generic => l10n.errorGeneric,
    };

/// La réponse : ce que j'ai, « Recharger », puis les gestes de tous les jours.
class _Balance extends StatelessWidget {
  const new({required this.vm, required this.wallet, this.people});

  /// Avoir entre personnes (spec 100).
  final PeopleWalletService? people;

  final WalletViewModel vm;
  final Wallet wallet;

  Future<void> _open(BuildContext context, WidgetBuilder page) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: page));
    await vm.load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final total = vm.money(wallet.totalMinor)?.format() ?? '';
    final actions = <(IconData, String, VoidCallback?)>[
      // Paiement chez une vendeuse par QR (spec 046).
      (
        Icons.qr_code_scanner_rounded,
        l10n.walletQrPay,
        () => _open(
          context,
          (route) => QrPayView(
            service: vm.service,
            onDone: () => Navigator.of(route).pop(),
          ),
        ),
      ),
      if (people case final p?)
        (
          Icons.people_alt_outlined,
          l10n.walletPeople,
          () => _open(context, (_) => PeopleWalletView(service: p)),
        ),
      if (wallet.pockets.isNotEmpty)
        (
          Icons.swap_horiz_rounded,
          l10n.walletMove,
          vm.acting ? null : () => showTransferSheet(context, vm),
        ),
      if (wallet.simulatedWithdrawal)
        (
          Icons.account_balance_outlined,
          l10n.walletWithdraw,
          vm.acting
              ? null
              : () => showAmountSheet(
                  context,
                  title: l10n.walletWithdraw,
                  note: l10n.walletWithdrawSimulated,
                  onConfirm: vm.withdraw,
                ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            vm.money(wallet.balanceMinor)?.format() ?? '',
            style: t.display.copyWith(fontSize: 44, letterSpacing: -1),
          ),
        ),
        Text(
          [
            l10n.walletAvailable,
            if (wallet.pockets.isNotEmpty) l10n.walletTotal(total),
          ].join(' · '),
          style: t.label.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 20),
        DymButton(
          label: l10n.walletTopup,
          icon: Icons.add_rounded,
          onPressed: vm.acting ? null : () => showTopupSheet(context, vm),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (icon, label, onTap) in actions)
              Expanded(
                child: _Shortcut(icon: icon, label: label, onTap: onTap),
              ),
          ],
        ),
      ],
    );
  }
}

/// Geste du wallet : une icône et son nom, sans cadre.
class _Shortcut extends StatelessWidget {
  const new({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final color = onTap == null ? c.textSecondary : c.textPrimary;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Icon(icon, size: 26, color: color),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: context.dym.text.label.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
