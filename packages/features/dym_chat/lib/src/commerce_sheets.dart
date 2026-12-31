part of 'commerce_views.dart';

/// Montant saisi (« 2,50 », « 1500 ») en unités mineures, sans flottant.
int? minorFromText(String text, int minorUnits) {
  final m = RegExp(r'^(\d{1,9})(?:[.,](\d{1,3}))?$')
      .firstMatch(text.replaceAll(RegExp(r'\s'), ''));
  if (m == null) return null;
  final decimals = (m.group(2) ?? '').padRight(minorUnits, '0');
  if (decimals.length > minorUnits) return null;
  return int.parse('${m.group(1)}${decimals.substring(0, minorUnits)}');
}

/// Montant en unités mineures affiché pour la saisie (« 2,50 »).
String textFromMinor(int minor, int minorUnits) {
  if (minorUnits == 0) return '$minor';
  final s = minor.toString().padLeft(minorUnits + 1, '0');
  return '${s.substring(0, s.length - minorUnits)},'
      '${s.substring(s.length - minorUnits)}';
}

Future<void> _paymentSheet(BuildContext context, ChatViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final amount = TextEditingController();
  final label = TextEditingController();
  final config = vm.config;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(l10n.chatPaymentRequestSend),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.chatAmount(config?.currency.symbol ?? ''),
            ),
          ),
          TextField(
            controller: label,
            maxLength: 80,
            decoration: InputDecoration(labelText: l10n.chatPaymentLabel),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: Text(l10n.chatSend),
        ),
      ],
    ),
  );
  final minor = config == null
      ? null
      : minorFromText(amount.text, config.currency.minorUnits);
  final text = label.text.trim();
  amount.dispose();
  label.dispose();
  if (ok != true || minor == null || minor <= 0) return;
  await vm.sendPaymentRequest(minor, label: text.isEmpty ? null : text);
}

Future<void> _couponSheet(BuildContext context, ChatViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  var percent = 10.0;
  var days = 7.0;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => AlertDialog(
        title: Text(l10n.chatCouponSend),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.chatCoupon(percent.round())),
            Slider(
              value: percent,
              min: 5,
              max: 50,
              divisions: 9,
              label: '${percent.round()} %',
              onChanged: (v) => set(() => percent = v),
            ),
            Text(l10n.chatCouponDays(days.round())),
            Slider(
              value: days,
              min: 1,
              max: 30,
              divisions: 29,
              label: '${days.round()}',
              onChanged: (v) => set(() => days = v),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(l10n.chatSend),
          ),
        ],
      ),
    ),
  );
  if (ok ?? false) await vm.sendCoupon(percent.round(), days.round());
}

Future<void> _quoteSheet(BuildContext context, ChatViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final choices = await vm.quoteChoices();
  if (!context.mounted) return;
  if (choices.isEmpty) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(l10n.chatQuoteEmpty)));
    return;
  }
  final lines = await showModalBottomSheet<List<QuoteLine>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _QuoteEditor(choices: choices, vm: vm),
  );
  if (lines != null && lines.isNotEmpty) await vm.sendQuote(lines);
}

class _QuoteEditor extends StatefulWidget {
  const new({required this.choices, required this.vm});

  final List<QuoteChoice> choices;
  final ChatViewModel vm;

  @override
  State<_QuoteEditor> createState() => _QuoteEditorState();
}

class _QuoteEditorState extends State<_QuoteEditor> {
  final _qty = <String, int>{};
  final _price = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final c in _price.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _units => widget.vm.config?.currency.minorUnits ?? 0;

  TextEditingController _priceOf(QuoteChoice c) => _price.putIfAbsent(
    c.variantId,
    () => TextEditingController(text: textFromMinor(c.priceMinor, _units)),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final money = widget.vm.config;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          children: [
            Text(l10n.chatQuoteSend, style: t.title),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(DymTokenSpace.s3),
                children: [
                  for (final c in widget.choices)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(c.label),
                      subtitle: (_qty[c.variantId] ?? 0) > 0
                          ? TextField(
                              controller: _priceOf(c),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: l10n.chatQuoteUnitPrice(
                                  money?.money(c.priceMinor).format() ?? '',
                                ),
                              ),
                            )
                          : Text(money?.money(c.priceMinor).format() ?? ''),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: l10n.chatQuoteLess,
                            onPressed: (_qty[c.variantId] ?? 0) == 0
                                ? null
                                : () => setState(
                                    () => _qty[c.variantId] =
                                        _qty[c.variantId]! - 1,
                                  ),
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          Text('${_qty[c.variantId] ?? 0}'),
                          IconButton(
                            tooltip: l10n.chatQuoteMore,
                            onPressed: () => setState(
                              () => _qty[c.variantId] =
                                  (_qty[c.variantId] ?? 0) + 1,
                            ),
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(DymTokenSpace.s3),
              child: DymButton(
                label: l10n.chatSend,
                icon: Icons.send_rounded,
                onPressed: () => Navigator.pop(context, [
                  for (final c in widget.choices)
                    if ((_qty[c.variantId] ?? 0) > 0)
                      QuoteLine(
                        choice: c,
                        quantity: _qty[c.variantId]!,
                        priceMinor:
                            minorFromText(_priceOf(c).text, _units) ??
                            c.priceMinor,
                      ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
