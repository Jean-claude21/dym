part of 'orders_views.dart';

class _Actions extends StatefulWidget {
  const new({required this.vm, required this.order});

  final AdminOrderViewModel vm;
  final AdminOrder order;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  final _reason = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  /// Formulaires repliés : ouverts sur demande (« forcer » l'est d'emblée
  /// quand la commande est bloquée).
  bool? _force;
  bool _external = false;

  @override
  void dispose() {
    _reason.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    final o = widget.order;
    final paid = o.order.paymentStatus == PaymentStatus.paid;
    Future<void> cancel() async {
      final reason = await showReasonDialog(
        context,
        title: l10n.adminCancelTitle(o.reference),
        confirmLabel: paid ? l10n.adminCancelRefund : l10n.adminCancelOrder,
        destructive: true,
      );
      if (reason != null) await vm.cancel(reason);
    }

    return AdminCard(
      title: l10n.adminActions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vm.actionFailure case final failure?)
            AdminAlert(adminFailureLabel(l10n, failure)),
          if (o.forceableStatuses.isEmpty && !o.canCancel)
            Text(
              l10n.adminOrderClosed,
              style: t.body.copyWith(color: c.textSecondary),
            ),
          if (o.forceableStatuses.isNotEmpty) ...[
            _Fold(
              label: l10n.adminForceStatus,
              open: _force ?? o.stuck,
              onToggle: () => setState(() => _force = !(_force ?? o.stuck)),
            ),
          ],
          if (o.forceableStatuses.isNotEmpty && (_force ?? o.stuck)) ...[
            DropdownButtonFormField<OrderStatus>(
              initialValue: vm.target,
              isExpanded: true,
              hint: Text(l10n.adminChooseStatus),
              items: [
                for (final s in o.forceableStatuses)
                  DropdownMenuItem(
                    value: s,
                    child: Text(orderStatusLabel(l10n, s)),
                  ),
              ],
              onChanged: vm.acting ? null : vm.selectTarget,
            ),
            const SizedBox(height: DymTokenSpace.s2),
            DymTextField(
              label: l10n.adminReasonLabel,
              controller: _reason,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: DymTokenSpace.s2),
            ListenableBuilder(
              listenable: _reason,
              builder: (context, _) => DymButton(
                label: l10n.adminApply,
                icon: Icons.check_rounded,
                loading: vm.acting,
                onPressed:
                    vm.acting ||
                        vm.target == null ||
                        _reason.text.trim().length < 3
                    ? null
                    : () async {
                        if (await vm.forceStatus(_reason.text)) {
                          _reason.clear();
                        }
                      },
              ),
            ),
          ],
          if (o.canAssignCourier) ...[
            _Fold(
              label: l10n.adminExternalDelivery,
              open: _external,
              onToggle: () => setState(() => _external = !_external),
            ),
            if (o.courier case final courier?)
              Text(
                l10n.adminCourierLine(courier.name, courier.phone),
                style: t.body.copyWith(color: c.textSecondary),
              ),
          ],
          if (o.canAssignCourier && _external) ...[
            const SizedBox(height: DymTokenSpace.s1),
            DymTextField(label: l10n.adminCourierName, controller: _name),
            const SizedBox(height: DymTokenSpace.s4),
            DymTextField(
              label: l10n.adminPhone,
              controller: _phone,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: DymTokenSpace.s4),
            ListenableBuilder(
              listenable: Listenable.merge([_name, _phone]),
              builder: (context, _) => DymButton(
                label: l10n.adminAssign,
                icon: Icons.two_wheeler_rounded,
                variant: DymButtonVariant.secondary,
                onPressed:
                    vm.acting ||
                        _name.text.trim().length < 2 ||
                        _phone.text.trim().length < 6
                    ? null
                    : () async {
                        if (await vm.assignCourier(_name.text, _phone.text)) {
                          _name.clear();
                          _phone.clear();
                        }
                      },
              ),
            ),
          ],
          if (o.canCancel) ...[
            const SizedBox(height: DymTokenSpace.s3),
            AdminQuietDanger(
              label: paid ? l10n.adminCancelRefund : l10n.adminCancelOrder,
              onPressed: vm.acting ? null : cancel,
            ),
          ],
          const SizedBox(height: DymTokenSpace.s2),
          Text(
            l10n.adminAuditNote,
            style: t.label.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Intitulé d'un geste qui ouvre ou replie son formulaire.
class _Fold extends StatelessWidget {
  const new({required this.label, required this.open, required this.onToggle});

  final String label;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    expanded: open,
    child: InkWell(
      onTap: onToggle,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: context.dym.text.body.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              color: context.dym.colors.textSecondary,
            ),
          ],
        ),
      ),
    ),
  );
}
