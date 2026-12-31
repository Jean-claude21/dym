part of 'settings_view.dart';

class _Countries extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    String missing(String m) => switch (m) {
      'zones' => l10n.adminTabGeography,
      'payment_methods' => l10n.adminEntityPaymentMethod,
      _ => l10n.adminTabFees,
    };
    return AdminCard(
      child: Column(
        children: [
          for (final (i, country) in vm.countries.indexed) ...[
            if (i > 0) Divider(height: 1, color: c.hairline),
            DymSwitchTile(
              title: country.name.resolve(locale),
              // Ce qui manque se lit sur la ligne du pays.
              subtitle: !country.isActive && country.missing.isNotEmpty
                  ? l10n.adminCountryMissing(
                      country.missing.map(missing).join(', '),
                    )
                  : [
                      country.currencyCode,
                      country.dialCode,
                      country.timezone,
                    ].join(' · '),
              value: country.isActive,
              onChanged: vm.acting
                  ? null
                  : (v) => vm.setCountryActive(country.code, active: v),
            ),
          ],
        ],
      ),
    );
  }
}

class _Geography extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    Future<void> editCity([AdminCity? current]) async {
      final values = await showSettingDialog(
        context,
        title: current == null ? l10n.adminAddCity : l10n.adminEditCity,
        fields: [
          SettingField('name', l10n.adminCityName, initial: current?.name),
          SettingField(
            'delivery_minutes',
            l10n.adminDeliveryMinutes,
            initial: '${current?.deliveryMinutes ?? 30}',
            keyboard: TextInputType.number,
          ),
          SettingField(
            'service_radius_km',
            l10n.adminServiceRadiusKm,
            initial: '${((current?.serviceRadiusM ?? 15000) / 1000).round()}',
            keyboard: TextInputType.number,
          ),
        ],
      );
      if (values == null) return;
      final radiusKm = int.tryParse(values['service_radius_km'] ?? '');
      await vm.saveCity({
        'id': ?current?.id,
        'name': values['name'],
        'delivery_minutes': int.tryParse(values['delivery_minutes'] ?? ''),
        'service_radius_m': ?(radiusKm == null ? null : radiusKm * 1000),
      });
    }

    Future<void> zone(AdminCity city, [AdminZone? current]) async {
      final values = await showSettingDialog(
        context,
        title: current == null ? l10n.adminAddZone : l10n.adminEditZone,
        fields: [
          SettingField('name', l10n.adminZoneName, initial: current?.name),
          SettingField(
            'latitude',
            l10n.adminLatitude,
            initial: current?.latitude?.toString(),
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            required: false,
          ),
          SettingField(
            'longitude',
            l10n.adminLongitude,
            initial: current?.longitude?.toString(),
            keyboard: const TextInputType.numberWithOptions(decimal: true),
            required: false,
          ),
        ],
      );
      if (values == null) return;
      double? number(String? s) =>
          double.tryParse((s ?? '').replaceAll(',', '.'));
      final lat = number(values['latitude']);
      final lng = number(values['longitude']);
      await vm.saveZone({
        'id': ?current?.id,
        'city_id': city.id,
        'name': values['name'],
        if (lat != null && lng != null) ...{'latitude': lat, 'longitude': lng},
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.adminGeographyHelp,
          style: t.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s2),
        if (vm.cities.isEmpty) AdminEmpty(l10n.adminNoCities),
        for (final city in vm.cities)
          Padding(
            padding: const EdgeInsets.only(bottom: DymTokenSpace.s3),
            child: AdminCard(
              title: city.name,
              trailing: IconButton(
                tooltip: l10n.adminEditCity,
                onPressed: () => editCity(city),
                icon: const Icon(Icons.edit_rounded),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DymSwitchTile(
                    title: l10n.adminActive,
                    subtitle: [
                      l10n.adminDeliveryMinutesValue(city.deliveryMinutes),
                      l10n.adminServiceRadiusValue(
                        (city.serviceRadiusM / 1000).round(),
                      ),
                    ].join(' · '),
                    value: city.isActive,
                    onChanged: vm.acting
                        ? null
                        : (v) => vm.saveCity({'id': city.id, 'is_active': v}),
                  ),
                  const Divider(),
                  for (final z in city.zones)
                    Row(
                      children: [
                        Expanded(
                          child: DymSwitchTile(
                            title: z.name,
                            subtitle: l10n.adminZoneStores(z.storeCount),
                            value: z.isActive,
                            onChanged: vm.acting
                                ? null
                                : (v) =>
                                      vm.saveZone({'id': z.id, 'is_active': v}),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.adminEditZone,
                          onPressed: () => zone(city, z),
                          icon: const Icon(Icons.edit_rounded),
                        ),
                      ],
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: vm.acting ? null : () => zone(city),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l10n.adminAddZone),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: DymButton(
            label: l10n.adminAddCity,
            icon: Icons.add_location_alt_rounded,
            expanded: false,
            onPressed: vm.acting ? null : editCity,
          ),
        ),
      ],
    );
  }
}

class _Payments extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final settings = vm.payments;
    Future<void> add() async {
      final values = await showSettingDialog(
        context,
        title: l10n.adminAddPaymentMethod,
        fields: [
          SettingField(
            'provider_code',
            l10n.adminProvider,
            options: [
              for (final p
                  in settings?.providers ?? const <AdminPaymentProvider>[])
                if (p.isActive) (p.code, p.label.resolve(locale)),
            ],
          ),
          SettingField('operator_code', l10n.adminOperator, required: false),
          SettingField('label_fr', l10n.adminLabelFr),
          SettingField('label_en', l10n.adminLabelEn),
        ],
      );
      if (values == null) return;
      await vm.savePaymentMethod({
        'provider_code': values['provider_code'],
        'operator_code': values['operator_code'],
        'label': {'fr': values['label_fr'], 'en': values['label_en']},
        'is_active': true,
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Column(
            children: [
              if (settings == null || settings.methods.isEmpty)
                AdminEmpty(l10n.adminNoPaymentMethods),
              for (final m
                  in settings?.methods ?? const <AdminPaymentMethod>[]) ...[
                DymSwitchTile(
                  title: m.label.resolve(locale),
                  subtitle: [m.providerCode, ?m.operatorCode].join(' · '),
                  value: m.isActive,
                  onChanged: vm.acting
                      ? null
                      : (v) =>
                            vm.savePaymentMethod({'id': m.id, 'is_active': v}),
                ),
                // Fournisseur de la même famille (spec 088) : par exemple
                // Mobile Money par simulation ou par Moneroo.
                if (_alternatives(settings!, m).length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: DropdownButtonFormField<String>(
                      initialValue: m.providerCode,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.adminProvider,
                      ),
                      items: [
                        for (final p in _alternatives(settings, m))
                          DropdownMenuItem(
                            value: p.code,
                            child: Text(p.label.resolve(locale)),
                          ),
                      ],
                      onChanged: vm.acting
                          ? null
                          : (code) {
                              if (code != null && code != m.providerCode) {
                                unawaited(
                                  vm.savePaymentMethod({
                                    'id': m.id,
                                    'provider_code': code,
                                  }),
                                );
                              }
                            },
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: DymButton(
            label: l10n.adminAddPaymentMethod,
            icon: Icons.add_card_rounded,
            expanded: false,
            onPressed: vm.acting || settings == null ? null : add,
          ),
        ),
      ],
    );
  }
}

/// Fournisseurs actifs de la même famille qu'un moyen de paiement.
List<AdminPaymentProvider> _alternatives(
  AdminPaymentSettings settings,
  AdminPaymentMethod method,
) => [
  for (final p in settings.providers)
    if (p.isActive && p.kind == method.kind) p,
];
