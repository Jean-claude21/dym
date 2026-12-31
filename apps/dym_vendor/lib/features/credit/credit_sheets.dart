part of 'credit_views.dart';

Future<void> _sheet(BuildContext context, Widget child) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => child,
    );

class _NewCredit extends StatefulWidget {
  const new({required this.vm});

  final CreditViewModel vm;

  @override
  State<_NewCredit> createState() => _NewCreditState();
}

class _NewCreditState extends State<_NewCredit> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _limit = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _limit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return _SheetBody(
      title: l10n.creditNew,
      fields: [
        DymTextField(
          label: l10n.creditName,
          controller: _name,
          autofocus: true,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymTextField(
          label: l10n.courierPhone,
          controller: _phone,
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymTextField(
          label: l10n.creditLimitField,
          controller: _limit,
          keyboardType: TextInputType.number,
        ),
      ],
      action: l10n.creditCreate,
      problem: widget.vm.problem == null
          ? null
          : creditProblem(l10n, widget.vm.problem!),
      onConfirm: () => widget.vm.create(_name.text, _phone.text, _limit.text),
    );
  }
}

class _Entry extends StatefulWidget {
  const new({required this.vm, required this.debt});

  final CreditViewModel vm;
  final bool debt;

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> {
  final _amount = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return _SheetBody(
      title: widget.debt ? l10n.creditAddDebt : l10n.creditAddPayment,
      fields: [
        DymTextField(
          label: l10n.tillAmount,
          controller: _amount,
          keyboardType: TextInputType.number,
          autofocus: true,
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymTextField(label: l10n.creditNote, controller: _note),
      ],
      action: l10n.tillSave,
      problem: widget.vm.problem == null
          ? null
          : creditProblem(l10n, widget.vm.problem!),
      onConfirm: () => widget.vm.add(
        debt: widget.debt,
        amountText: _amount.text,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }
}

class _SheetBody extends StatefulWidget {
  const new({
    required this.title,
    required this.fields,
    required this.action,
    required this.onConfirm,
    this.problem,
  });

  final String title;
  final List<Widget> fields;
  final String action;
  final Future<bool> Function() onConfirm;
  final String? problem;

  @override
  State<_SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<_SheetBody> {
  bool _busy = false;
  bool _failed = false;

  @override
  Widget build(BuildContext context) => SafeArea(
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
          Text(widget.title, style: context.dym.text.title),
          for (final f in widget.fields) ...[
            const SizedBox(height: DymTokenSpace.s3),
            f,
          ],
          const SizedBox(height: DymTokenSpace.s3),
          DymButton(
            label: widget.action,
            loading: _busy,
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    final ok = await widget.onConfirm();
                    if (!context.mounted) return;
                    setState(() {
                      _busy = false;
                      _failed = !ok;
                    });
                    if (ok) Navigator.pop(context);
                  },
          ),
          if (_failed && widget.problem != null)
            Padding(
              padding: const EdgeInsets.only(top: DymTokenSpace.s2),
              child: Text(widget.problem!),
            ),
        ],
      ),
    ),
  );
}
