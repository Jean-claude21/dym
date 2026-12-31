part of 'stores_view.dart';

class _EditDialog extends StatefulWidget {
  const new({required this.vm});

  final AdminStoresViewModel vm;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final AdminStore _s = widget.vm.store!;
  late final _name = TextEditingController(text: _s.row.name);
  late final _description = TextEditingController(text: _s.description);
  late final _prep = TextEditingController(text: '${_s.prepTimeMinutes}');
  final _reason = TextEditingController();
  late String? _zone = _s.zoneId;
  late bool _pickup = _s.offersPickup;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _prep.dispose();
    _reason.dispose();
    super.dispose();
  }

  Map<String, Object?> get _patch => {
    if (_name.text.trim() != _s.row.name) 'name': _name.text.trim(),
    if (_description.text.trim() != (_s.description ?? ''))
      'description': _description.text.trim(),
    if (_zone != _s.zoneId) 'zone_id': _zone,
    if (int.tryParse(_prep.text.trim()) case final p?
        when p != _s.prepTimeMinutes)
      'prep_time_minutes': p,
    if (_pickup != _s.offersPickup) 'offers_pickup': _pickup,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.vm,
        _name,
        _description,
        _prep,
        _reason,
      ]),
      builder: (context, _) {
        final zones = widget.vm.zones;
        return AlertDialog(
          backgroundColor: context.dym.colors.card,
          title: Text(l10n.adminEditStore),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DymTextField(label: l10n.adminStoreName, controller: _name),
                  const SizedBox(height: DymTokenSpace.s4),
                  DymTextField(
                    label: l10n.adminStoreDescription,
                    controller: _description,
                    maxLines: 3,
                    maxLength: 280,
                  ),
                  if (zones.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: zones.any((z) => z.id == _zone)
                          ? _zone
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.adminEntityZone,
                      ),
                      items: [
                        for (final z in zones)
                          DropdownMenuItem(value: z.id, child: Text(z.name)),
                      ],
                      onChanged: (v) => setState(() => _zone = v),
                    ),
                  const SizedBox(height: DymTokenSpace.s4),
                  DymTextField(
                    label: l10n.adminPrepMinutes,
                    controller: _prep,
                    keyboardType: TextInputType.number,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _pickup,
                    title: Text(l10n.adminOffersPickup),
                    onChanged: (v) => setState(() => _pickup = v),
                  ),
                  const SizedBox(height: DymTokenSpace.s4),
                  DymTextField(
                    label: l10n.adminReasonLabel,
                    controller: _reason,
                    maxLength: 200,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            DymButton(
              label: l10n.adminSave,
              expanded: false,
              loading: widget.vm.acting,
              onPressed:
                  _patch.isEmpty ||
                      _reason.text.trim().length < 3 ||
                      widget.vm.acting
                  ? null
                  : () async {
                      final ok = await widget.vm.update(
                        _patch,
                        _reason.text.trim(),
                      );
                      if (ok && context.mounted) Navigator.pop(context);
                    },
            ),
          ],
        );
      },
    );
  }
}
