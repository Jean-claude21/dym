part of 'delivery_admin_views.dart';

int? _int(String text) => int.tryParse(text.replaceAll(RegExp(r'\s'), ''));

class _NumberField extends StatelessWidget {
  const new({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 220,
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label),
    ),
  );
}

class _DeliveryForms extends StatefulWidget {
  const new({required this.vm, required this.config, super.key});

  final AdminDeliveryViewModel vm;
  final DeliveryConfig config;

  @override
  State<_DeliveryForms> createState() => _DeliveryFormsState();
}

class _DeliveryFormsState extends State<_DeliveryForms> {
  late final DeliveryPricing _p =
      widget.config.pricing ?? const DeliveryPricing();
  late String _mode = _p.mode;
  late final _base = TextEditingController(text: '${_p.baseFeeMinor}');
  late final _included = TextEditingController(text: '${_p.includedM}');
  late final _perKm = TextEditingController(text: '${_p.perKmMinor}');
  late final _min = TextEditingController(text: '${_p.minFeeMinor}');
  late final _max = TextEditingController(
    text: _p.maxFeeMinor?.toString() ?? '',
  );
  late final _rounding = TextEditingController(text: '${_p.roundingMinor}');
  late final _long = TextEditingController(
    text: '${_p.longDistanceSurchargeMinor}',
  );
  late final _maxDistance = TextEditingController(
    text: '${widget.config.maxDistanceM}',
  );
  late final List<DeliverySurcharge> _surcharges = [
    ...widget.config.surcharges,
  ];
  late final List<FeeBand> _bands = [...widget.config.bands];
  late final Map<String, TextEditingController> _cities = {
    for (final c in widget.config.cities)
      c.cityId: TextEditingController(text: c.meters?.toString() ?? ''),
  };
  final _simDistance = TextEditingController(text: '3000');
  bool _simLong = false;

  @override
  void dispose() {
    for (final c in [
      _base,
      _included,
      _perKm,
      _min,
      _max,
      _rounding,
      _long,
      _maxDistance,
      _simDistance,
      ..._cities.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done(bool ok) {
    if (!mounted) return;
    final l10n = DymLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? l10n.adminSaved : l10n.errorGeneric)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final vm = widget.vm;
    final config = widget.config;
    final currency = vm.countries
        .where((c) => c.code == config.countryCode)
        .firstOrNull
        ?.currencyCode;
    const gap = SizedBox(height: DymTokenSpace.s4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          title: l10n.adminDeliveryMode,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'per_km',
                    label: Text(l10n.adminDeliveryPerKm),
                  ),
                  ButtonSegment(
                    value: 'bands',
                    label: Text(l10n.adminDeliveryBands),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: DymTokenSpace.s3),
              Wrap(
                spacing: DymTokenSpace.s3,
                runSpacing: DymTokenSpace.s2,
                children: [
                  if (_mode == 'per_km') ...[
                    _NumberField(
                      label: l10n.adminDeliveryBase,
                      controller: _base,
                    ),
                    _NumberField(
                      label: l10n.adminDeliveryIncluded,
                      controller: _included,
                    ),
                    _NumberField(
                      label: l10n.adminDeliveryPerKmFee,
                      controller: _perKm,
                    ),
                  ],
                  _NumberField(label: l10n.adminDeliveryMin, controller: _min),
                  _NumberField(
                    label: l10n.adminDeliveryMaxFee,
                    controller: _max,
                  ),
                  _NumberField(
                    label: l10n.adminDeliveryRounding,
                    controller: _rounding,
                  ),
                  _NumberField(
                    label: l10n.adminDeliveryLongSurcharge,
                    controller: _long,
                  ),
                ],
              ),
              if (_mode == 'bands') ...[
                const SizedBox(height: DymTokenSpace.s3),
                for (final (i, b) in _bands.indexed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '≤ ${b.maxDistanceM} m · ${b.feeMinor} ${currency ?? ''}',
                    ),
                    trailing: IconButton(
                      tooltip: l10n.storeCourierRemove,
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => setState(() => _bands.removeAt(i)),
                    ),
                  ),
                TextButton.icon(
                  onPressed: _addBand,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.adminFeeBandAdd),
                ),
              ],
              const SizedBox(height: DymTokenSpace.s3),
              FilledButton.icon(
                onPressed: vm.isBusy ? null : _savePricing,
                icon: const Icon(Icons.save_outlined),
                label: Text(l10n.adminSave),
              ),
            ],
          ),
        ),
        gap,
        AdminCard(
          title: l10n.adminDeliverySurcharges,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, s) in _surcharges.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${s.label} · +${s.percent} %'),
                  subtitle: Text(
                    '${s.startsAt} → ${s.endsAt} · ${s.weekdays.join(', ')}',
                  ),
                  trailing: IconButton(
                    tooltip: l10n.storeCourierRemove,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => setState(() => _surcharges.removeAt(i)),
                  ),
                ),
              Wrap(
                spacing: DymTokenSpace.s2,
                children: [
                  TextButton.icon(
                    onPressed: _addSurcharge,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(l10n.adminDeliverySurchargeAdd),
                  ),
                  FilledButton.icon(
                    onPressed: vm.isBusy
                        ? null
                        : () async =>
                              _done(await vm.saveSurcharges(_surcharges)),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(l10n.adminSave),
                  ),
                ],
              ),
            ],
          ),
        ),
        gap,
        AdminCard(
          title: l10n.adminDeliveryMaxDistance,
          child: Wrap(
            spacing: DymTokenSpace.s3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _NumberField(
                label: l10n.adminDeliveryMaxDistance,
                controller: _maxDistance,
              ),
              FilledButton.icon(
                onPressed: vm.isBusy
                    ? null
                    : () async {
                        final m = _int(_maxDistance.text);
                        if (m != null) _done(await vm.saveMaxDistance(m));
                      },
                icon: const Icon(Icons.save_outlined),
                label: Text(l10n.adminSave),
              ),
            ],
          ),
        ),
        gap,
        AdminCard(
          title: l10n.adminDeliveryCityRadius,
          child: Column(
            children: [
              for (final c in config.cities)
                Padding(
                  padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
                  child: Row(
                    children: [
                      Expanded(child: Text(c.name)),
                      _NumberField(
                        label: l10n.adminFeeBandUpTo,
                        controller: _cities[c.cityId]!,
                      ),
                      IconButton(
                        tooltip: l10n.adminSave,
                        icon: const Icon(Icons.save_outlined),
                        onPressed: () async {
                          final m = _int(_cities[c.cityId]!.text);
                          if (m != null) {
                            _done(await vm.saveCityRadius(c.cityId, m));
                          }
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        gap,
        AdminCard(
          title: l10n.adminDeliverySimulator,
          child: Wrap(
            spacing: DymTokenSpace.s3,
            runSpacing: DymTokenSpace.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _NumberField(
                label: l10n.adminDeliverySimDistance,
                controller: _simDistance,
              ),
              FilterChip(
                label: Text(l10n.adminDeliverySimLong),
                selected: _simLong,
                onSelected: (v) => setState(() => _simLong = v),
              ),
              FilledButton.icon(
                onPressed: () {
                  final m = _int(_simDistance.text);
                  if (m != null) {
                    unawaited(vm.simulate(m, longDistance: _simLong));
                  }
                },
                icon: const Icon(Icons.calculate_outlined),
                label: Text(l10n.adminDeliverySimulate),
              ),
              if (vm.simulation case (final fee, final percent))
                Text(
                  l10n.adminDeliverySimResult(
                    fee == null
                        ? '—'
                        : '$fee ${currency ?? ''}'
                              '${percent > 0 ? ' (+$percent %)' : ''}',
                  ),
                  style: context.dym.text.title,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _savePricing() async {
    final p = DeliveryPricing(
      mode: _mode,
      baseFeeMinor: _int(_base.text) ?? 0,
      includedM: _int(_included.text) ?? 0,
      perKmMinor: _int(_perKm.text) ?? 0,
      minFeeMinor: _int(_min.text) ?? 0,
      maxFeeMinor: _int(_max.text),
      roundingMinor: (_int(_rounding.text) ?? 1).clamp(1, 1000000),
      longDistanceSurchargeMinor: _int(_long.text) ?? 0,
    );
    var ok = await widget.vm.savePricing(p);
    if (ok && _mode == 'bands') ok = await widget.vm.saveBands(_bands);
    _done(ok);
  }

  Future<void> _addBand() async {
    final l10n = DymLocalizations.of(context);
    final upTo = TextEditingController();
    final fee = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l10n.adminFeeBandAdd),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _NumberField(label: l10n.adminFeeBandUpTo, controller: upTo),
            _NumberField(label: l10n.adminFeeBandFee, controller: fee),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(l10n.adminFeeBandAdd),
          ),
        ],
      ),
    );
    final m = _int(upTo.text);
    final f = _int(fee.text);
    upTo.dispose();
    fee.dispose();
    if (ok != true || m == null || f == null) return;
    setState(() {
      _bands
        ..add(FeeBand(maxDistanceM: m, feeMinor: f))
        ..sort((a, b) => a.maxDistanceM.compareTo(b.maxDistanceM));
    });
  }

  Future<void> _addSurcharge() async {
    final l10n = DymLocalizations.of(context);
    final label = TextEditingController();
    final start = TextEditingController(text: '20:00');
    final end = TextEditingController(text: '23:00');
    final percent = TextEditingController(text: '20');
    final days = <int>{1, 2, 3, 4, 5, 6, 7};
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text(l10n.adminDeliverySurchargeAdd),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: label,
                decoration: InputDecoration(
                  labelText: l10n.adminDeliverySurcharges,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: start,
                      decoration: const InputDecoration(labelText: 'HH:MM'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: end,
                      decoration: const InputDecoration(labelText: 'HH:MM'),
                    ),
                  ),
                ],
              ),
              _NumberField(label: '%', controller: percent),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                children: [
                  for (var day = 1; day <= 7; day++)
                    FilterChip(
                      label: Text('$day'),
                      selected: days.contains(day),
                      onSelected: (v) =>
                          set(() => v ? days.add(day) : days.remove(day)),
                    ),
                ],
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
              child: Text(l10n.adminDeliverySurchargeAdd),
            ),
          ],
        ),
      ),
    );
    final p = _int(percent.text);
    final time = RegExp(r'^\d{2}:\d{2}$');
    if (ok == true &&
        p != null &&
        label.text.trim().length >= 2 &&
        time.hasMatch(start.text) &&
        time.hasMatch(end.text) &&
        days.isNotEmpty) {
      setState(
        () => _surcharges.add(
          DeliverySurcharge(
            label: label.text.trim(),
            startsAt: start.text,
            endsAt: end.text,
            percent: p,
            weekdays: days.toList()..sort(),
          ),
        ),
      );
    }
    for (final c in [label, start, end, percent]) {
      c.dispose();
    }
  }
}
