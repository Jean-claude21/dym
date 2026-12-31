import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

part 'wholesale_sheets.dart';
part 'wholesale_viewmodel.dart';

class WholesaleView extends StackedView<WholesaleViewModel> {
  const new({required this.service, required this.onBack, super.key});

  final WholesaleService service;
  final VoidCallback onBack;

  @override
  WholesaleViewModel viewModelBuilder(BuildContext context) =>
      WholesaleViewModel(service: service);

  @override
  void onViewModelReady(WholesaleViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(BuildContext context, WholesaleViewModel vm, Widget? child) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final board = vm.board;
    return Scaffold(
      backgroundColor: c.background,
      appBar: DymPageAppBar(
        title: l10n.wholesaleTitle,
        onBack: onBack,
        backLabel: l10n.authBack,
      ),
      bottomNavigationBar: board?.isWholesaler ?? false
          ? DymBottomAction(
              label: l10n.wholesaleNewOffer,
              icon: Icons.add_rounded,
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _NewOffer(vm: vm),
              ),
            )
          : null,
      body: SafeArea(
        child: board == null
            ? Center(
                child: vm.failure == null
                    ? const CircularProgressIndicator()
                    : TextButton(onPressed: vm.load, child: Text(l10n.retry)),
              )
            : RefreshIndicator(
                onRefresh: vm.load,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    DymLayout.gutter(context),
                    DymTokenSpace.s2,
                    DymLayout.gutter(context),
                    DymTokenSpace.s4,
                  ),
                  children: [
                    DymContentWidth(
                      child: Text(
                        l10n.wholesaleHint,
                        style: t.body.copyWith(color: c.textSecondary),
                      ),
                    ),
                    if (vm.problem case final p?)
                      DymContentWidth(
                        child: Text(
                          wholesaleProblem(l10n, p),
                          style: t.body.copyWith(color: c.pimentStrong),
                        ),
                      ),
                    const SizedBox(height: DymTokenSpace.s3),
                    DymContentWidth(
                      child: DymSectionHeader(title: l10n.wholesaleOpen),
                    ),
                    if (board.open.isEmpty)
                      DymContentWidth(
                        child: Text(
                          l10n.wholesaleNoOffer,
                          style: t.body.copyWith(color: c.textSecondary),
                        ),
                      ),
                    for (final o in board.open)
                      DymContentWidth(
                        child: _OfferCard(vm: vm, offer: o),
                      ),
                    const SizedBox(height: DymTokenSpace.s4),
                    DymContentWidth(
                      child: DymSectionHeader(title: l10n.wholesaleMine),
                    ),
                    if (!board.isWholesaler)
                      DymContentWidth(
                        child: DymButton(
                          label: l10n.wholesaleBecome,
                          icon: Icons.warehouse_rounded,
                          variant: DymButtonVariant.secondary,
                          onPressed: vm.becomeWholesaler,
                        ),
                      ),
                    for (final o in board.mine)
                      DymContentWidth(
                        child: _OfferCard(vm: vm, offer: o),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

String _status(BuildContext context, WholesaleOffer o) {
  final l10n = DymLocalizations.of(context);
  return switch (o.status) {
    'confirmed' => l10n.wholesaleConfirmed,
    'cancelled' => l10n.wholesaleCancelled,
    'closed' => l10n.wholesaleClosed,
    _ => l10n.wholesaleUntil(
      MaterialLocalizations.of(context).formatShortDate(o.closesAt.toLocal()),
    ),
  };
}

class _OfferCard extends StatelessWidget {
  const new({required this.vm, required this.offer});

  final WholesaleViewModel vm;
  final WholesaleOffer offer;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s4),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(offer.productName, style: t.title),
          Text(
            [
              offer.storeName,
              l10n.wholesaleUnitPrice(vm.money(offer.unitPriceMinor)),
            ].join(' · '),
            style: t.label.copyWith(color: c.textSecondary),
          ),
          if (offer.note case final note?) Text(note),
          const SizedBox(height: DymTokenSpace.s2),
          // Jauge déjà dite en texte.
          ExcludeSemantics(
            child: LinearProgressIndicator(value: offer.progress, minHeight: 4),
          ),
          const SizedBox(height: DymTokenSpace.s1),
          Text(
            l10n.wholesaleProgress(
              offer.committed,
              offer.minQuantity,
              offer.buyers,
            ),
          ),
          Text(_status(context, offer), style: t.label),
          if (offer.myQuantity case final q?)
            Text(l10n.wholesaleMyQuantity(q), style: t.body),
          for (final b in offer.commitments)
            Text('${b.storeName} · ${b.quantity}'),
          if (offer.open && !offer.mine) ...[
            const SizedBox(height: DymTokenSpace.s2),
            DymButton(
              label: offer.myQuantity == null
                  ? l10n.wholesaleCommit
                  : l10n.wholesaleChange,
              variant: DymButtonVariant.secondary,
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _Quantity(vm: vm, offer: offer),
              ),
            ),
          ],
          if (offer.open && offer.mine) ...[
            const SizedBox(height: DymTokenSpace.s2),
            Row(
              children: [
                Expanded(
                  child: DymButton(
                    label: l10n.wholesaleConfirm,
                    icon: Icons.check_rounded,
                    onPressed: offer.reached
                        ? () => vm.decide(offer, confirm: true)
                        : null,
                  ),
                ),
                const SizedBox(width: DymTokenSpace.s2),
                Expanded(
                  child: DymButton(
                    label: l10n.wholesaleCancel,
                    variant: DymButtonVariant.secondary,
                    onPressed: () => vm.decide(offer, confirm: false),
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
