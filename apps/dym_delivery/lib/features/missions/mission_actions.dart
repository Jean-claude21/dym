part of 'missions_views.dart';

/// Code de remise demandé à la cliente ; la base le vérifie.
Future<void> _askCode(
  BuildContext context,
  MyRunsViewModel vm,
  Mission m,
) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final code = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CodeSheet(
      cash: m.cashToCollectMinor > 0 ? vm.money(m.cashToCollectMinor) : null,
    ),
  );
  if (code == null || code.trim().isEmpty) return;
  final left = await vm.deliver(m, code);
  if (left != null && vm.problem == null) {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.handoverWrong(left))));
  }
}

/// Remise (planche 05) : quatre cases, clavier géant, cash à encaisser.
class _CodeSheet extends StatefulWidget {
  const new({this.cash});

  /// Cash à encaisser auprès de la cliente, formaté ; nul : déjà payé.
  final String? cash;

  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  static const _length = 4;
  String _code = '';

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DymTokenSpace.s4,
          0,
          DymTokenSpace.s4,
          DymTokenSpace.s4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.handoverTitle, style: t.title),
            const SizedBox(height: DymTokenSpace.s1),
            Text(
              l10n.handoverBody,
              style: t.label.copyWith(
                color: c.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            Semantics(
              label: l10n.handoverCode,
              value: _code,
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _length; i++)
                    Container(
                      width: 56,
                      height: 60,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(
                          DymTokenRadius.field,
                        ),
                        border: Border.all(
                          color: i == _code.length ? c.brand : c.lineStrong,
                          width: i == _code.length ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        i < _code.length ? _code[i] : '',
                        style: t.display.copyWith(fontSize: 28),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            DymKeypad(
              onDigit: (d) => setState(() {
                if (_code.length < _length) _code += d;
              }),
              onErase: () => setState(() {
                if (_code.isNotEmpty) {
                  _code = _code.substring(0, _code.length - 1);
                }
              }),
              eraseLabel: l10n.tillErase,
            ),
            if (widget.cash case final cash?) ...[
              const SizedBox(height: DymTokenSpace.s1),
              // Jaune : réservé au cash.
              Container(
                padding: const EdgeInsets.all(DymTokenSpace.s3),
                decoration: BoxDecoration(
                  color: c.plantain,
                  borderRadius: BorderRadius.circular(DymTokenRadius.button),
                ),
                child: Row(
                  children: [
                    Icon(Icons.payments_outlined, color: c.textPrimary),
                    const SizedBox(width: DymTokenSpace.s2),
                    Expanded(
                      child: Text(
                        l10n.missionCashToCollect(cash),
                        style: t.body.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: DymTokenSpace.s3),
            DymButton(
              label: l10n.handoverConfirm,
              icon: Icons.task_alt_rounded,
              onPressed: _code.length == _length
                  ? () => Navigator.pop(context, _code)
                  : null,
            ),
            const SizedBox(height: DymTokenSpace.s3),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.handoverCancel),
            ),
          ],
        ),
      ),
    );
  }
}

/// QR de récupération (spec 096) : la vendeuse le scanne, la commande part.
Future<void> _showPickupCode(
  BuildContext context,
  MyRunsViewModel vm,
  Mission m,
) async {
  final code = await vm.pickupCode(m);
  if (code == null || !context.mounted) return;
  final l10n = DymLocalizations.of(context);
  final t = context.dym.text;
  final c = context.dym.colors;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.pickupCodeTitle, style: t.title),
            const SizedBox(height: DymTokenSpace.s2),
            Text(
              l10n.pickupCodeHint,
              textAlign: TextAlign.center,
              style: t.body.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: DymTokenSpace.s4),
            DymQrImage(data: 'dym-pickup:$code'),
            const SizedBox(height: DymTokenSpace.s3),
            Text(
              code,
              style: t.display.copyWith(fontSize: 32, letterSpacing: 6),
            ),
          ],
        ),
      ),
    ),
  );
  await vm.load();
}

Future<void> _reportUnreachable(
  BuildContext context,
  MyRunsViewModel vm,
  Mission m,
) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final minutes = await vm.reportUnreachable(m);
  if (minutes == null) return;
  messenger?.showSnackBar(
    SnackBar(content: Text(l10n.courierUnreachableSent(minutes))),
  );
}

/// Partage de la course avec un proche (sécurité) : WhatsApp, sinon copié.
Future<void> _shareRun(BuildContext context, MyRunsViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final url = await vm.shareRun();
  if (url == null) {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.shareFailed)));
    return;
  }
  final text = l10n.courierShareRunText(url.toString());
  final opened =
      (await const PluginExternalPageOpener().open(
        Uri.https('wa.me', '/', {'text': text}),
      )).valueOrNull ??
      false;
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: text));
  messenger?.showSnackBar(SnackBar(content: Text(l10n.shareCopied)));
}

Future<void> _sos(BuildContext context, MyRunsViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final yes = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.courierSosTitle, style: sheet.dym.text.title),
            const SizedBox(height: DymTokenSpace.s2),
            Text(l10n.courierSosBody),
            const SizedBox(height: DymTokenSpace.s4),
            DymButton(
              label: l10n.courierSosSend,
              icon: Icons.sos_rounded,
              variant: DymButtonVariant.destructive,
              onPressed: () => Navigator.pop(sheet, true),
            ),
          ],
        ),
      ),
    ),
  );
  if (yes != true) return;
  final ok = await vm.sos();
  messenger?.showSnackBar(
    SnackBar(content: Text(ok ? l10n.courierSosSent : l10n.errorGeneric)),
  );
}
