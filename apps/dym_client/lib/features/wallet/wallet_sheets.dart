import 'package:dym_client/features/orders/order_texts.dart';
import 'package:dym_client/features/wallet/wallet_viewmodel.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Nouvelle poche.
Future<void> showPocketSheet(BuildContext context, WalletViewModel vm) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PocketSheet(vm: vm),
    );

/// Déplacer entre le wallet et les poches.
Future<void> showTransferSheet(BuildContext context, WalletViewModel vm) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TransferSheet(vm: vm),
    );

/// « Recharger » : en ligne ou en cash. Sans recharge en ligne, le code cash
/// s'ouvre directement.
Future<void> showTopupSheet(BuildContext context, WalletViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  if (!(vm.wallet?.simulatedTopup ?? false)) {
    await showCashCodeSheet(context, vm);
    return;
  }
  final online = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(l10n.walletTopup, style: sheet.dym.text.title),
            ),
            ListTile(
              leading: const Icon(Icons.smartphone_rounded),
              title: Text(l10n.walletTopupOnline),
              subtitle: Text(l10n.walletTopupFrom),
              onTap: () => Navigator.pop(sheet, true),
            ),
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: Text(l10n.walletTopupCash),
              onTap: () => Navigator.pop(sheet, false),
            ),
          ],
        ),
      ),
    ),
  );
  if (online == null || !context.mounted) return;
  await (online
      ? showAmountSheet(
          context,
          title: l10n.walletTopup,
          note: l10n.walletTopupSimulated,
          onConfirm: vm.topup,
        )
      : showCashCodeSheet(context, vm));
}

/// Montant à saisir, puis à valider.
Future<void> showAmountSheet(
  BuildContext context, {
  required String title,
  required Future<bool> Function(String amount) onConfirm,
  String? note,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _AmountSheet(title: title, note: note, onConfirm: onConfirm),
);

class _SheetFrame extends StatelessWidget {
  const new({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      16 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: context.dym.text.title),
        const SizedBox(height: DymTokenSpace.s4),
        ...children,
      ],
    ),
  );
}

class _AmountSheet extends StatefulWidget {
  const new({required this.title, required this.onConfirm, this.note});

  final String title;
  final String? note;
  final Future<bool> Function(String amount) onConfirm;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final done = await widget.onConfirm(_amount.text);
    if (done && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return _SheetFrame(
      title: widget.title,
      children: [
        if (widget.note != null) ...[
          Text(widget.note!, style: context.dym.text.label),
          const SizedBox(height: DymTokenSpace.s3),
        ],
        DymTextField(
          label: l10n.walletAmount,
          controller: _amount,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => _confirm(),
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymButton(label: l10n.walletConfirm, onPressed: _confirm),
      ],
    );
  }
}

class _PocketSheet extends StatefulWidget {
  const new({required this.vm});

  final WalletViewModel vm;

  @override
  State<_PocketSheet> createState() => _PocketSheetState();
}

class _PocketSheetState extends State<_PocketSheet> {
  final _name = TextEditingController();
  final _goal = TextEditingController();
  final _roundUp = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    _roundUp.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final done = await widget.vm.createPocket(
      name: _name.text,
      goalText: _goal.text,
      roundUpText: _roundUp.text,
    );
    if (done && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    const amount = TextInputType.numberWithOptions(decimal: true);
    return _SheetFrame(
      title: l10n.walletNewPocket,
      children: [
        DymTextField(
          label: l10n.walletPocketName,
          controller: _name,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymTextField(
          label: l10n.walletPocketGoalField,
          controller: _goal,
          keyboardType: amount,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymTextField(
          label: l10n.walletPocketRoundUpField,
          controller: _roundUp,
          keyboardType: amount,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymButton(label: l10n.walletConfirm, onPressed: _confirm),
      ],
    );
  }
}

class _TransferSheet extends StatefulWidget {
  const new({required this.vm});

  final WalletViewModel vm;

  @override
  State<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<_TransferSheet> {
  final _amount = TextEditingController();
  String? _from;
  String? _to;

  @override
  void initState() {
    super.initState();
    _to = widget.vm.wallet?.pockets.firstOrNull?.id;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final done = await widget.vm.transfer(
      amountText: _amount.text,
      fromPocket: _from,
      toPocket: _to,
    );
    if (done && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final pockets = widget.vm.wallet?.pockets ?? const <WalletPocket>[];
    List<DropdownMenuItem<String?>> items() => [
      DropdownMenuItem<String?>(child: Text(l10n.walletMain)),
      for (final p in pockets)
        DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
    ];
    return _SheetFrame(
      title: l10n.walletMove,
      children: [
        DropdownButtonFormField<String?>(
          initialValue: _from,
          decoration: InputDecoration(labelText: l10n.walletFrom),
          items: items(),
          onChanged: (v) => setState(() => _from = v),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        DropdownButtonFormField<String?>(
          initialValue: _to,
          decoration: InputDecoration(labelText: l10n.walletTo),
          items: items(),
          onChanged: (v) => setState(() => _to = v),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        DymTextField(
          label: l10n.walletAmount,
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onSubmitted: (_) => _confirm(),
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymButton(label: l10n.walletConfirm, onPressed: _confirm),
      ],
    );
  }
}

/// Code à montrer au livreur : il prend le cash et crédite le wallet.
Future<void> showCashCodeSheet(BuildContext context, WalletViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final code = await vm.cashCode();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.walletCashTopup, style: sheet.dym.text.title),
            const SizedBox(height: DymTokenSpace.s2),
            if (code == null)
              Text(l10n.errorGeneric)
            else ...[
              Text(l10n.walletCashTopupHint),
              const SizedBox(height: DymTokenSpace.s3),
              Text(
                code.code,
                textAlign: TextAlign.center,
                style: sheet.dym.text.display.copyWith(
                  fontSize: 40,
                  letterSpacing: 8,
                ),
              ),
              Text(
                l10n.walletCashTopupExpires(shortTime(sheet, code.expiresAt)),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
