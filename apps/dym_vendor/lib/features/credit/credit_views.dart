import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/credit/credit_service.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'credit_sheets.dart';
part 'credit_viewmodel.dart';

class CreditView extends StackedView<CreditViewModel> {
  const new({
    required this.service,
    required this.onBack,
    super.key,
    this.header,
  });

  /// En-tête de « Mon argent » ; nul : la page porte le sien.
  final PreferredSizeWidget? header;

  final CreditService service;
  final VoidCallback onBack;

  @override
  CreditViewModel viewModelBuilder(BuildContext context) =>
      CreditViewModel(service: service);

  @override
  void onViewModelReady(CreditViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, CreditViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final open = vm.open;
    final credits = vm.credits;
    return PopScope(
      canPop: open == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) vm.close();
      },
      child: Scaffold(
        backgroundColor: c.background,
        appBar: open == null && header != null
            ? header
            : DymPageAppBar(
                title: open?.customerName ?? l10n.creditTitle,
                onBack: open == null ? onBack : vm.close,
                backLabel: l10n.authBack,
              ),
        body: SafeArea(
          // La barre change de hauteur entre la liste et une ardoise : une page
          // neuve, lue au bon endroit par les lecteurs d'écran, et en haut.
          key: ValueKey(open?.id),
          child: credits == null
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
                          message: l10n.creditLoadError,
                          actionLabel: l10n.retry,
                          onAction: vm.load,
                        ),
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(
                    DymLayout.gutter(context),
                    DymTokenSpace.s2,
                    DymLayout.gutter(context),
                    96,
                  ),
                  children: [
                    if (open == null) ...[
                      // Total dû en grand, puis une ligne par cliente.
                      DymContentWidth(
                        child: Text(
                          l10n.creditOwedLabel,
                          style: t.body.copyWith(color: c.textSecondary),
                        ),
                      ),
                      DymContentWidth(
                        child: Text(
                          vm.money(credits.totalMinor),
                          style: t.display.copyWith(
                            fontSize: 40,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                      const SizedBox(height: DymTokenSpace.s3),
                      DymContentWidth(
                        child: DymButton(
                          label: l10n.creditNew,
                          icon: Icons.person_add_alt_1_outlined,
                          variant: DymButtonVariant.secondary,
                          onPressed: () => _sheet(context, _NewCredit(vm: vm)),
                        ),
                      ),
                      const SizedBox(height: DymTokenSpace.s3),
                      if (credits.credits.isEmpty)
                        DymStateView(
                          kind: DymStateKind.empty,
                          icon: Icons.menu_book_outlined,
                          title: l10n.creditNone,
                          message: l10n.creditNoneHint,
                        ),
                      for (final (i, cr) in credits.credits.indexed)
                        DymContentWidth(
                          child: Column(
                            children: [
                              if (i > 0) Divider(height: 1, color: c.hairline),
                              InkWell(
                                onTap: () => vm.select(cr),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 68,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 20,
                                        backgroundColor: c.tintVertTendre,
                                        child: Text(
                                          cr.customerName.characters.first
                                              .toUpperCase(),
                                          style: t.body.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: c.brandDeep,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: DymTokenSpace.s3),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              cr.customerName,
                                              style: t.body,
                                            ),
                                            if (cr.limitMinor case final l?)
                                              Text(
                                                l10n.creditLimit(vm.money(l)),
                                                style: t.label.copyWith(
                                                  color: c.textSecondary,
                                                  fontWeight: FontWeight.w400,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        vm.money(cr.balanceMinor),
                                        style: t.body.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: cr.balanceMinor > 0
                                              ? c.pimentStrong
                                              : c.textSecondary,
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: c.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ] else ...[
                      DymContentWidth(
                        child: Text(
                          l10n.creditOwes(vm.money(open.balanceMinor)),
                          style: t.display.copyWith(fontSize: 30),
                        ),
                      ),
                      const SizedBox(height: DymTokenSpace.s3),
                      DymContentWidth(
                        // Côte à côte, les libellés sont coupés.
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DymButton(
                              label: l10n.creditAddDebt,
                              icon: Icons.add_rounded,
                              onPressed: () =>
                                  _sheet(context, _Entry(vm: vm, debt: true)),
                            ),
                            const SizedBox(height: DymTokenSpace.s3),
                            DymButton(
                              label: l10n.creditAddPayment,
                              icon: Icons.payments_rounded,
                              variant: DymButtonVariant.secondary,
                              onPressed: open.balanceMinor <= 0
                                  ? null
                                  : () => _sheet(
                                      context,
                                      _Entry(vm: vm, debt: false),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: DymTokenSpace.s3),
                      DymContentWidth(
                        child: DymButton(
                          label: l10n.creditRemind,
                          icon: Icons.chat_outlined,
                          variant: DymButtonVariant.secondary,
                          onPressed: open.canRemind
                              ? () => vm.remind(
                                  (r) => l10n.creditReminderText(
                                    r.customerName,
                                    vm.money(r.balanceMinor),
                                    r.storeName ?? '',
                                  ),
                                )
                              : null,
                        ),
                      ),
                      if (open.balanceMinor == 0)
                        DymContentWidth(
                          child: TextButton(
                            onPressed: vm.archive,
                            child: Text(l10n.creditArchive),
                          ),
                        ),
                      if (vm.problem case final p?)
                        DymContentWidth(
                          child: Text(
                            creditProblem(l10n, p),
                            style: t.body.copyWith(color: c.pimentStrong),
                          ),
                        ),
                      const SizedBox(height: DymTokenSpace.s3),
                      for (final e in open.entries)
                        DymContentWidth(
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              e.isDebt
                                  ? Icons.north_east_rounded
                                  : Icons.south_west_rounded,
                              color: e.isDebt ? c.pimentStrong : c.brand,
                            ),
                            title: Text(
                              e.isDebt ? l10n.creditDebt : l10n.creditPayment,
                            ),
                            subtitle: Text(
                              [
                                MaterialLocalizations.of(context)
                                    .formatShortDate(e.at.toLocal()),
                                ?e.note,
                              ].join(' · '),
                            ),
                            trailing: Text(vm.money(e.amountMinor)),
                          ),
                        ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
