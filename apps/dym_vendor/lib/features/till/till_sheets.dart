part of 'till_view.dart';

Future<void> _saleSheet(BuildContext context, TillViewModel vm) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SaleSheet(vm: vm),
    );

Future<void> _payoutSheet(BuildContext context, TillViewModel vm) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PayoutSheet(vm: vm),
    );

/// Nouvelle vente : dictée ou saisie, puis montant et moyen.
class _SaleSheet extends StatefulWidget {
  const new({required this.vm});

  final TillViewModel vm;

  @override
  State<_SaleSheet> createState() => _SaleSheetState();
}

class _SaleSheetState extends State<_SaleSheet> {
  final _label = TextEditingController();
  final _amount = TextEditingController();
  TillMethod _method = TillMethod.cash;
  String? _variantId;
  int _quantity = 1;
  bool _listening = false;
  bool _busy = false;

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _apply(TillDraft? draft) {
    if (draft == null) return;
    setState(() {
      if (draft.label case final label?) _label.text = label;
      if (draft.amountMinor case final amount?) {
        _amount.text = widget.vm.amountText(amount);
      }
      _variantId = draft.variantId;
      _quantity = draft.quantity;
    });
  }

  Future<void> _voice() async {
    if (_listening) {
      setState(() => _listening = false);
      _apply(await widget.vm.dictate());
      return;
    }
    if ((await widget.vm.service.recorder.start()).isOk) {
      setState(() => _listening = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          DymTokenSpace.s4,
          0,
          DymTokenSpace.s4,
          DymTokenSpace.s4 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.tillNewSale, style: context.dym.text.title),
            const SizedBox(height: DymTokenSpace.s2),
            DymButton(
              label: _listening ? l10n.tillVoiceStop : l10n.tillVoice,
              icon: _listening ? Icons.stop_rounded : Icons.mic_rounded,
              variant: DymButtonVariant.secondary,
              onPressed: _voice,
            ),
            const SizedBox(height: DymTokenSpace.s3),
            DymTextField(
              label: l10n.tillLabel,
              hint: l10n.tillLabelHint,
              controller: _label,
              textInputAction: TextInputAction.next,
              onSubmitted: (text) async => _apply(await vm.read(text)),
            ),
            const SizedBox(height: DymTokenSpace.s4),
            DymTextField(
              label: l10n.tillAmount,
              controller: _amount,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: DymTokenSpace.s3),
            Wrap(
              runSpacing: DymTokenSpace.s2,
              spacing: DymTokenSpace.s2,
              children: [
                for (final m in TillMethod.manual)
                  ChoiceChip(
                    label: Text(tillMethodLabel(l10n, m)),
                    selected: _method == m,
                    onSelected: (_) => setState(() => _method = m),
                  ),
              ],
            ),
            const SizedBox(height: DymTokenSpace.s4),
            DymButton(
              label: l10n.tillSave,
              icon: Icons.check_rounded,
              loading: _busy,
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await vm.record(
                        label: _label.text,
                        amountText: _amount.text,
                        method: _method,
                        variantId: _variantId,
                        quantity: _quantity,
                      );
                      if (!context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) Navigator.pop(context);
                    },
            ),
            if (vm.problem case final p?)
              Padding(
                padding: const EdgeInsets.only(top: DymTokenSpace.s2),
                child: Text(tillProblem(l10n, p)),
              ),
          ],
        ),
      ),
    );
  }
}

class _PayoutSheet extends StatefulWidget {
  const new({required this.vm});

  final TillViewModel vm;

  @override
  State<_PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends State<_PayoutSheet> {
  final _amount = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          DymTokenSpace.s4,
          0,
          DymTokenSpace.s4,
          DymTokenSpace.s4 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.tillPayout, style: context.dym.text.title),
            const SizedBox(height: DymTokenSpace.s2),
            Text(l10n.tillPayoutSimulated),
            const SizedBox(height: DymTokenSpace.s3),
            DymTextField(
              label: l10n.tillAmount,
              controller: _amount,
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: DymTokenSpace.s4),
            DymButton(
              label: l10n.tillPayout,
              loading: _busy,
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      final ok = await widget.vm.payout(_amount.text);
                      if (!context.mounted) return;
                      setState(() => _busy = false);
                      if (ok) Navigator.pop(context);
                    },
            ),
          ],
        ),
      ),
    );
  }
}
