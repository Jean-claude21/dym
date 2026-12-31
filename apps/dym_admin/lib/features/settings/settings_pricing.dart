part of 'settings_view.dart';

class _Commission extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final pricing = vm.pricing;
    Future<void> edit() async {
      final values = await showSettingDialog(
        context,
        title: l10n.adminEditCommission,
        fields: [
          SettingField(
            'category',
            l10n.adminEntityCategory,
            required: false,
            options: [
              (null, l10n.adminWholeCountry),
              for (final c in vm.categories)
                if (c.parentId == null) (c.id, c.label.resolve(locale)),
            ],
          ),
          SettingField(
            'rate',
            l10n.adminRatePercent,
            keyboard: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
      );
      if (values == null) return;
      final bps = percentToBps(values['rate'] ?? '');
      if (bps == null) return;
      await vm.setCommission(bps, categoryId: values['category']);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (pricing == null || pricing.commissions.isEmpty)
                AdminEmpty(l10n.adminNoCommission),
              for (final r in pricing?.commissions ?? const <AdminCommission>[])
                AdminField(
                  r.categoryLabel?.resolve(locale) ?? l10n.adminWholeCountry,
                  l10n.adminRateValue(bpsToPercent(r.rateBps)),
                ),
            ],
          ),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: DymButton(
            label: l10n.adminEditCommission,
            icon: Icons.percent_rounded,
            expanded: false,
            onPressed: vm.acting ? null : edit,
          ),
        ),
      ],
    );
  }
}

class _Fees extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final pricing = vm.pricing;
    final currency = vm.currency;
    String money(int? minor) => minor == null || currency == null
        ? '—'
        : Money(minor, currency).format();
    Future<void> edit() async {
      if (currency == null) return;
      final values = await showSettingDialog(
        context,
        title: l10n.adminEditFees,
        fields: [
          SettingField(
            'city',
            l10n.adminEntityCity,
            required: false,
            options: [
              (null, l10n.adminWholeCountry),
              for (final c in vm.cities) (c.id, c.name),
            ],
          ),
          SettingField(
            'base',
            l10n.adminBaseFee(currency.symbol),
            keyboard: TextInputType.number,
          ),
          SettingField(
            'extra',
            l10n.adminExtraPickupFee(currency.symbol),
            keyboard: TextInputType.number,
          ),
          SettingField(
            'free',
            l10n.adminFreeThreshold(currency.symbol),
            keyboard: TextInputType.number,
            required: false,
          ),
        ],
      );
      if (values == null) return;
      final base = Money.parseMajor(values['base'] ?? '', currency);
      final extra = Money.parseMajor(values['extra'] ?? '', currency);
      if (base == null || extra == null) return;
      await vm.setDeliveryFee(
        baseFeeMinor: base,
        extraPickupFeeMinor: extra,
        freeThresholdMinor: values['free'] == null
            ? null
            : Money.parseMajor(values['free']!, currency),
        cityId: values['city'],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pricing == null || pricing.deliveryFees.isEmpty)
          AdminEmpty(l10n.adminNoFees),
        for (final f in pricing?.deliveryFees ?? const <AdminDeliveryFee>[])
          Padding(
            padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
            child: AdminCard(
              title: f.cityName ?? l10n.adminWholeCountry,
              child: Column(
                children: [
                  AdminField(l10n.adminBaseFee(''), money(f.baseFeeMinor)),
                  AdminField(
                    l10n.adminExtraPickupFee(''),
                    money(f.extraPickupFeeMinor),
                  ),
                  AdminField(
                    l10n.adminFreeThreshold(''),
                    money(f.freeThresholdMinor),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: DymTokenSpace.s2),
        Align(
          alignment: Alignment.centerLeft,
          child: DymButton(
            label: l10n.adminEditFees,
            icon: Icons.local_shipping_rounded,
            expanded: false,
            onPressed: vm.acting || currency == null ? null : edit,
          ),
        ),
      ],
    );
  }
}

class _Categories extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    Future<void> edit([AdminCategory? current]) async {
      final values = await showSettingDialog(
        context,
        title: current == null ? l10n.adminAddCategory : l10n.adminEditCategory,
        fields: [
          if (current == null)
            SettingField(
              'parent',
              l10n.adminParentCategory,
              required: false,
              options: [
                (null, l10n.adminNoParent),
                for (final c in vm.categories)
                  if (c.parentId == null) (c.id, c.label.resolve(locale)),
              ],
            ),
          SettingField(
            'fr',
            l10n.adminLabelFr,
            initial: current?.label.resolve('fr'),
          ),
          SettingField(
            'en',
            l10n.adminLabelEn,
            initial: current?.label.resolve('en'),
          ),
        ],
      );
      if (values == null) return;
      await vm.saveCategory({
        'id': ?current?.id,
        'parent_id': ?values['parent'],
        'label': {'fr': values['fr'], 'en': values['en']},
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Column(
            children: [
              for (final cat in vm.categories)
                Padding(
                  padding: EdgeInsets.only(
                    left: cat.parentId == null ? 0 : DymTokenSpace.s5,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: DymSwitchTile(
                          title: cat.label.resolve(locale),
                          subtitle: cat.slug,
                          value: cat.isActive,
                          onChanged: vm.acting
                              ? null
                              : (v) => vm.saveCategory({
                                  'id': cat.id,
                                  'is_active': v,
                                }),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.adminEditCategory,
                        onPressed: () => edit(cat),
                        icon: const Icon(Icons.edit_rounded),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: DymTokenSpace.s3),
        Align(
          alignment: Alignment.centerLeft,
          child: DymButton(
            label: l10n.adminAddCategory,
            icon: Icons.add_rounded,
            expanded: false,
            onPressed: vm.acting ? null : edit,
          ),
        ),
      ],
    );
  }
}

/// Fonctionnalités (A-CFG-07) : les fonctions de la phase 4 restent coupées
/// tant que l'équipe ne les ouvre pas.
class _Flags extends StatelessWidget {
  const new({required this.vm});

  final AdminSettingsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    String scope(String? code) {
      if (code == null) return l10n.adminFlagEverywhere;
      final country = vm.countries.where((x) => x.code == code).firstOrNull;
      return country?.name.resolve(locale) ?? code;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.adminFlagsHelp,
          style: t.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: DymTokenSpace.s2),
        AdminCard(
          child: Column(
            children: [
              if (vm.flags.isEmpty) AdminEmpty(l10n.adminNoData),
              for (final f in vm.flags)
                DymSwitchTile(
                  title: f.key,
                  subtitle: [scope(f.countryCode), f.description].join(' · '),
                  value: f.isEnabled,
                  onChanged: vm.acting
                      ? null
                      : (v) => vm.setFlag(f, enabled: v),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
