import 'package:dym_client/features/cart/cart_service.dart';
import 'package:dym_client/features/cart/cart_viewmodels.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// Écrans 39 (en attente du paiement) et 40 (paiement échoué). La réussite
/// ou le passage au cash mènent à l'écran 37 ([onSettled]).
class PaymentView extends StackedView<PaymentViewModel> {
  const new({
    required this.service,
    required this.purchase,
    required this.onSettled,
    required this.onBack,
    super.key,
    this.openAtStart = true,
  });

  final CartService service;
  final Purchase purchase;
  final void Function(Purchase purchase) onSettled;
  final VoidCallback onBack;
  final bool openAtStart;

  @override
  PaymentViewModel viewModelBuilder(BuildContext context) => PaymentViewModel(
    service: service,
    purchase: purchase,
    onSettled: onSettled,
    openAtStart: openAtStart,
  );

  @override
  void onViewModelReady(PaymentViewModel viewModel) => viewModel.load();

  @override
  Widget builder(
    BuildContext context,
    PaymentViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final vm = viewModel;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            CartHeader(title: l10n.paymentTitle, onBack: onBack),
            Expanded(
              child: !vm.ready
                  ? DiscoveryState(
                      failure: vm.isBusy ? null : vm.failure,
                      onRetry: vm.load,
                    )
                  : vm.failedPayment
                  ? _Failed(vm: vm)
                  : _Waiting(vm: vm),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ce qu'il y a à payer, en grand, puis comment.
class _Amount extends StatelessWidget {
  const new({required this.vm});

  final PaymentViewModel vm;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final p = vm.purchase;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: l10n.paymentAmount,
          child: Text(
            vm.money(p.totalMinor)?.format() ?? '',
            style: t.display.copyWith(fontSize: 36),
          ),
        ),
        Text(
          [
            p.paymentMethod.label.resolve(locale),
            if (p.payment case final payment?) payment.reference,
          ].join(' · '),
          style: t.body.copyWith(color: context.dym.colors.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s5),
      ],
    );
  }
}

class _Layout extends StatelessWidget {
  const new({required this.content, required this.actions});

  final List<Widget> content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          children: [for (final w in content) DymContentWidth.form(child: w)],
        ),
      ),
      DymContentWidth.form(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: actions,
          ),
        ),
      ),
    ],
  );
}

class _Waiting extends StatelessWidget {
  const new({required this.vm});

  final PaymentViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final p = vm.purchase;
    return _Layout(
      content: [
        _Amount(vm: vm),
        Text(l10n.paymentWaitingTitle, style: t.title),
        const SizedBox(height: DymTokenSpace.s1),
        Text(
          l10n.paymentWaitingBody,
          style: t.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        if (vm.stalled) ...[
          // Après quelques minutes (revue O9) : dire quoi faire.
          Text(
            l10n.paymentNotYetTitle,
            style: t.body.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: DymTokenSpace.s1),
          Text(
            l10n.paymentNotYetBody,
            style: t.label.copyWith(color: c.textSecondary),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: vm.checkNow,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: Icon(Icons.refresh_rounded, color: c.brand),
              label: Text(l10n.paymentCheckNow),
            ),
          ),
        ] else
          Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.brand,
                ),
              ),
              const SizedBox(width: DymTokenSpace.s2),
              Flexible(
                child: Text(
                  vm.checkOffline ? l10n.errorOffline : l10n.paymentChecking,
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
        if (vm.openFailed) CartIssue(label: l10n.paymentOpenFailed),
        if (vm.cashRefused) CartIssue(label: l10n.paymentCashNotAccepted),
        if (vm.actionFailure != null)
          CartIssue(
            label: vm.actionFailure is NetworkFailure
                ? l10n.errorOffline
                : l10n.errorGeneric,
          ),
      ],
      actions: [
        DymButton(
          label: l10n.paymentOpenPage,
          icon: Icons.open_in_new_rounded,
          onPressed: p.payment?.checkoutUrl == null ? null : vm.openPage,
        ),
        const SizedBox(height: DymTokenSpace.s3),
        DymButton(
          label: l10n.paymentPayOnDeliveryInstead,
          variant: DymButtonVariant.secondary,
          loading: vm.acting,
          onPressed: vm.acting ? null : vm.payOnDelivery,
        ),
      ],
    );
  }
}

class _Failed extends StatelessWidget {
  const new({required this.vm});

  final PaymentViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final p = vm.purchase;
    return _Layout(
      content: [
        _Amount(vm: vm),
        Row(
          children: [
            Icon(Icons.error_outline_rounded, color: c.pimentStrong),
            const SizedBox(width: DymTokenSpace.s2),
            Expanded(child: Text(l10n.paymentFailedTitle, style: t.title)),
          ],
        ),
        const SizedBox(height: DymTokenSpace.s1),
        Text(
          l10n.paymentFailedBody,
          style: t.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s4),
        CartCard(
          child: Column(
            children: [
              for (final o in p.orders)
                SumRow(label: o.store.name, amount: vm.money(o.totalMinor)),
              const Divider(height: 20),
              SumRow(
                label: l10n.cartTotal,
                amount: vm.money(p.totalMinor),
                strong: true,
              ),
            ],
          ),
        ),
        if (vm.cashRefused) CartIssue(label: l10n.paymentCashNotAccepted),
        if (vm.actionFailure != null)
          CartIssue(
            label: vm.actionFailure is NetworkFailure
                ? l10n.errorOffline
                : l10n.errorGeneric,
          ),
      ],
      actions: [
        DymButton(
          label: l10n.paymentRetry,
          icon: Icons.refresh_rounded,
          loading: vm.acting,
          onPressed: vm.acting ? null : vm.retry,
        ),
        const SizedBox(height: DymTokenSpace.s3),
        DymButton(
          label: l10n.paymentPayOnDelivery,
          icon: Icons.payments_rounded,
          variant: DymButtonVariant.secondary,
          onPressed: vm.acting ? null : vm.payOnDelivery,
        ),
      ],
    );
  }
}
