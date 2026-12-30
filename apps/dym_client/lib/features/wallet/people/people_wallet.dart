import 'dart:async';

import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/wallet/people/family_view.dart';
import 'package:dym_client/features/wallet/people/people_code_sheet.dart';
import 'package:dym_client/features/wallet/people/people_wallet_model.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

export 'family_view.dart';
export 'people_wallet_model.dart';

/// Entre proches (principes : la réponse d'abord) : ce qu'on me demande,
/// envoyer ou demander, mon code, la famille, les derniers échanges.
class PeopleWalletView extends StackedView<PeopleWalletViewModel> {
  const new({required this.service, super.key});

  final PeopleWalletService service;

  @override
  PeopleWalletViewModel viewModelBuilder(BuildContext context) =>
      PeopleWalletViewModel(service: service);

  @override
  void onViewModelReady(PeopleWalletViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(
    BuildContext context,
    PeopleWalletViewModel vm,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    final wallet = vm.wallet;
    final asked = wallet?.requests.any((r) => r.toPay) ?? false;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(
              title: l10n.peopleTitle,
              onBack: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: wallet == null
                  ? (vm.failure == null
                        ? const Center(child: CircularProgressIndicator())
                        : DymStateView(
                            kind: DymStateKind.error,
                            title: peopleErrorText(l10n, vm.failure),
                            message: '',
                            actionLabel: l10n.retry,
                            onAction: vm.load,
                          ))
                  : RefreshIndicator(
                      onRefresh: vm.load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                        children: [
                          for (final block in [
                            // Quelqu'un attend : avant tout le reste.
                            for (final r in wallet.requests)
                              _RequestRow(vm: vm, request: r),
                            if (vm.actionFailure != null)
                              CartIssue(
                                label: peopleErrorText(l10n, vm.actionFailure),
                              ),
                            DymButton(
                              label: l10n.peopleSend,
                              variant: asked
                                  ? DymButtonVariant.secondary
                                  : DymButtonVariant.primary,
                              onPressed: vm.isBusy
                                  ? null
                                  : () => _flow(context, vm, PeopleAction.send),
                            ),
                            const SizedBox(height: 8),
                            DymButton(
                              label: l10n.peopleRequest,
                              variant: DymButtonVariant.secondary,
                              onPressed: vm.isBusy
                                  ? null
                                  : () => _flow(
                                      context,
                                      vm,
                                      PeopleAction.request,
                                    ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              l10n.peopleSimulatedNote,
                              style: t.label.copyWith(color: c.textSecondary),
                            ),
                            const SizedBox(height: 20),
                            Divider(height: 1, color: c.hairline),
                            _MyCode(wallet: wallet),
                            Divider(height: 1, color: c.hairline),
                            DymMenuRow(
                              icon: Icons.volunteer_activism_outlined,
                              label: l10n.peopleTopupFor,
                              onTap: vm.isBusy
                                  ? null
                                  : () => _flow(
                                      context,
                                      vm,
                                      PeopleAction.topupFor,
                                    ),
                            ),
                            DymMenuRow(
                              icon: Icons.family_restroom_rounded,
                              label: l10n.familyTitle,
                              value: switch (vm.family?.children.length ?? 0) {
                                0 => null,
                                final n => '$n',
                              },
                              onTap: () => Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                  builder: (_) => FamilyView(vm: vm),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            DymSectionHeader(title: l10n.peopleHistory),
                            if (wallet.transfers.isEmpty)
                              Text(
                                l10n.peopleHistoryEmpty,
                                style: t.body.copyWith(color: c.textSecondary),
                              ),
                            for (final (i, tr) in wallet.transfers.indexed) ...[
                              if (i > 0) Divider(height: 1, color: c.hairline),
                              _TransferRow(vm: vm, transfer: tr),
                            ],
                          ])
                            DymContentWidth.form(child: block),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Code (saisi ou scanné), confirmation du prénom, montant.
  Future<void> _flow(
    BuildContext context,
    PeopleWalletViewModel vm,
    PeopleAction action,
  ) async {
    final l10n = DymLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final code = await askPersonCode(context);
    if (code == null || !context.mounted) return;
    final name = (await vm.service.recipient(code)).valueOrNull;
    if (!context.mounted) return;
    if (name == null) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.peopleUnknownCode)));
      return;
    }
    final values = await showDymInputSheet(
      context,
      title: switch (action) {
        PeopleAction.send => l10n.peopleSendTo(name),
        PeopleAction.request => l10n.peopleRequestFrom(name),
        PeopleAction.topupFor => l10n.peopleTopupForName(name),
      },
      action: switch (action) {
        PeopleAction.send => l10n.peopleSend,
        PeopleAction.request => l10n.peopleRequest,
        PeopleAction.topupFor => l10n.walletTopup,
      },
      fields: [
        DymSheetField(
          label: l10n.chatAmount(vm.config?.currency.symbol ?? ''),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        if (action != PeopleAction.topupFor)
          DymSheetField(label: l10n.peopleNote, maxLength: 140),
      ],
    );
    if (values == null) return;
    final minor = vm.minor(values.first);
    final text = values.length > 1 ? values[1].trim() : '';
    if (minor == null || minor <= 0) return;
    final done = await vm.run(
      action,
      code,
      minor,
      note: text.isEmpty ? null : text,
    );
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          done ? l10n.peopleDone : peopleErrorText(l10n, vm.actionFailure),
        ),
      ),
    );
  }
}

/// Une demande : payer ou refuser, sans chercher.
class _RequestRow extends StatelessWidget {
  const new({required this.vm, required this.request});

  final PeopleWalletViewModel vm;
  final PeopleRequest request;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final r = request;
    final amount = vm.money(r.amountMinor);
    final busy = vm.isBusy;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            r.toPay
                ? l10n.peopleAsksYou(r.otherName, amount)
                : l10n.peopleYouAsked(r.otherName, amount),
            style: r.toPay ? t.title : t.body,
          ),
          if (r.note case final note?)
            Text(note, style: t.label.copyWith(color: c.textSecondary)),
          if (r.toPay) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DymButton(
                    label: l10n.pushActionDecline,
                    variant: DymButtonVariant.secondary,
                    onPressed: busy ? null : () => vm.answer(r, pay: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DymButton(
                    label: l10n.peoplePay,
                    onPressed: busy ? null : () => vm.answer(r, pay: true),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Mon code ; le QR s'ouvre en grand pour être lu.
class _MyCode extends StatelessWidget {
  const new({required this.wallet});

  final PeopleWallet wallet;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.peopleMyCodeHint,
                  style: t.label.copyWith(color: c.textSecondary),
                ),
                SelectableText(
                  wallet.handle,
                  style: t.title.copyWith(letterSpacing: 2),
                ),
              ],
            ),
          ),
          DymButton(
            label: l10n.peopleShowCode,
            icon: Icons.qr_code_rounded,
            variant: DymButtonVariant.secondary,
            expanded: false,
            compact: true,
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              builder: (sheet) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.peopleMyCodeHint, style: t.title),
                      const SizedBox(height: 16),
                      DymQrImage(data: wallet.qr, size: 240),
                      const SizedBox(height: 12),
                      Text(
                        wallet.handle,
                        style: t.display.copyWith(
                          fontSize: 26,
                          letterSpacing: 4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un échange : avec qui, combien, dans quel sens.
class _TransferRow extends StatelessWidget {
  const new({required this.vm, required this.transfer});

  final PeopleWalletViewModel vm;
  final PeopleTransfer transfer;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final tr = transfer;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.incoming
                      ? l10n.peopleFrom(tr.otherName)
                      : l10n.peopleTo(tr.otherName),
                  style: t.body,
                ),
                if (tr.note case final note?)
                  Text(note, style: t.label.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${tr.incoming ? '+' : '−'}${vm.money(tr.amountMinor)}',
            style: t.body.copyWith(
              fontWeight: FontWeight.w600,
              color: tr.incoming ? c.brand : c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
