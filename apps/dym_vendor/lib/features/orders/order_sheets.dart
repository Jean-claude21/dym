part of 'orders_views.dart';

/// Écran 45 : refus avec une raison (et une précision facultative).
Future<(RefusalReason, String?)?> showRefusalSheet(BuildContext context) =>
    showModalBottomSheet<(RefusalReason, String?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.dym.colors.card,
      constraints: const BoxConstraints(maxWidth: DymTokenLayout.formMax),
      builder: (_) => const RefusalSheet(),
    );

/// Contenu de la feuille de refus (écran 45).
class RefusalSheet extends StatefulWidget {
  const new({super.key});

  @override
  State<RefusalSheet> createState() => _RefusalSheetState();
}

class _RefusalSheetState extends State<RefusalSheet> {
  RefusalReason _reason = RefusalReason.outOfStock;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.vendorRefuseTitle,
                textAlign: TextAlign.center,
                style: t.title.copyWith(fontSize: 22),
              ),
              Text(
                l10n.vendorRefuseBody,
                textAlign: TextAlign.center,
                style: t.label.copyWith(color: c.textSecondary, fontSize: 15),
              ),
              const SizedBox(height: DymTokenSpace.s3),
              RadioGroup<RefusalReason>(
                groupValue: _reason,
                onChanged: (r) => setState(() => _reason = r ?? _reason),
                child: Column(
                  children: [
                    for (final r in const [
                      RefusalReason.outOfStock,
                      RefusalReason.tooBusy,
                      RefusalReason.areaNotServed,
                      RefusalReason.other,
                    ])
                      RadioListTile<RefusalReason>(
                        value: r,
                        title: Text(reasonLabel(l10n, r)),
                        activeColor: c.brand,
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              DymTextField(
                label: l10n.vendorRefuseNote,
                controller: _note,
                maxLength: 200,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: DymTokenSpace.s4),
              DymButton(
                label: l10n.vendorRefuseConfirm,
                icon: Icons.close_rounded,
                variant: DymButtonVariant.destructive,
                onPressed: () => Navigator.pop(context, (
                  _reason,
                  _note.text.trim().isEmpty ? null : _note.text.trim(),
                )),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scan du code du livreur DYM (spec 096).
Future<void> _scanPickup(BuildContext context, OrderDetailViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final code = await scanPickupCode(context);
  if (code == null) return;
  final check = await vm.confirmPickup(code);
  if (check == null) return;
  messenger?.showSnackBar(
    SnackBar(
      content: Text(
        check.ok
            ? l10n.pickupConfirmed
            : l10n.pickupCodeWrong(check.attemptsLeft),
      ),
    ),
  );
}

/// Confier la commande à un livreur de la boutique (spec 096).
Future<void> _assignCourier(
  BuildContext context,
  OrderDetailViewModel vm,
) async {
  final l10n = DymLocalizations.of(context);
  final couriers = await vm.couriers();
  if (!context.mounted) return;
  final chosen = await showModalBottomSheet<StoreCourierInfo>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: couriers.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Text(l10n.storeCouriersEmpty),
            )
          : ListView(
              shrinkWrap: true,
              children: [
                for (final c in couriers)
                  ListTile(
                    leading: const Icon(Icons.two_wheeler_rounded),
                    title: Text(c.name),
                    subtitle: Text(
                      c.busy
                          ? l10n.storeCourierBusy
                          : (c.isOnline
                                ? l10n.courierOnline
                                : l10n.courierOffline),
                    ),
                    onTap: () => Navigator.pop(sheet, c),
                  ),
              ],
            ),
    ),
  );
  if (chosen != null) await vm.assignCourier(chosen.courierId);
}
