import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/store/onboarding/store_onboarding_viewmodel.dart';
import 'package:dym_vendor/features/store/store_format.dart';
import 'package:dym_vendor/features/store/widgets/store_widgets.dart';
import 'package:flutter/material.dart';

/// Titre et sous-titre d'une étape.
(String, String) storeStepTexts(
  DymLocalizations l10n,
  StoreStep step,
) => switch (step) {
  StoreStep.name => (l10n.storeNameTitle, l10n.storeNameSubtitle),
  StoreStep.origin => (l10n.storeOriginTitle, l10n.storeOriginSubtitle),
  StoreStep.address => (l10n.storeAddressTitle, l10n.storeAddressSubtitle),
  StoreStep.category => (l10n.storeCategoryTitle, l10n.storeCategorySubtitle),
  StoreStep.delivery => (l10n.storeDeliveryTitle, l10n.storeDeliverySubtitle),
  StoreStep.payment => (l10n.storePaymentTitle, l10n.storePaymentSubtitle),
  StoreStep.hours => (l10n.storeHoursTitle, l10n.storeHoursSubtitle),
};

/// Titre d'une page de l'ouverture.
String storePageTitle(DymLocalizations l10n, StorePage page) => switch (page) {
  StorePage.shop => l10n.storePageShopTitle,
  StorePage.place => l10n.storePagePlaceTitle,
  StorePage.opening => l10n.storePageOpeningTitle,
};

/// Contenu d'un réglage.
Widget storeStepBody(StoreOnboardingViewModel vm, StoreStep step) =>
    switch (step) {
      StoreStep.name => _NameStep(vm: vm),
      StoreStep.origin => _OriginStep(vm: vm),
      StoreStep.address => _AddressStep(vm: vm),
      StoreStep.category => _CategoryStep(vm: vm),
      StoreStep.delivery => _DeliveryStep(vm: vm),
      StoreStep.payment => _PaymentStep(vm: vm),
      StoreStep.hours => _HoursStep(vm: vm),
    };

const _gap = SizedBox(height: DymTokenSpace.s4);

/// Choix en ligne à filet : titre, précision, coche verte.
class _ChoiceRow extends StatelessWidget {
  const new({
    required this.title,
    required this.selected,
    required this.onTap,
    required this.first,
    this.hint,
    this.multiple = false,
  });

  final String title;
  final String? hint;
  final bool selected;

  /// Nul : choix pas encore proposé.
  final VoidCallback? onTap;
  final bool first;
  final bool multiple;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final ink = onTap == null ? c.textSecondary : c.textPrimary;
    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      label: [title, ?hint].join('. '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: DymTokenSpace.s3),
          decoration: BoxDecoration(
            border: first ? null : Border(top: BorderSide(color: c.hairline)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: t.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                    if (hint case final text? when text.isNotEmpty)
                      Text(
                        text,
                        style: t.label.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: DymTokenSpace.s3),
              if (onTap != null)
                Icon(switch ((multiple, selected)) {
                  (true, true) => Icons.check_box_rounded,
                  (true, false) => Icons.check_box_outline_blank_rounded,
                  (false, true) => Icons.radio_button_checked_rounded,
                  (false, false) => Icons.radio_button_unchecked_rounded,
                }, color: selected ? c.brand : c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- 1. nom

class _NameStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final showInvalid = vm.name.isNotEmpty && !vm.nameValid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StoreTextField(
          label: l10n.storeNameLabel,
          initialValue: vm.name,
          onChanged: vm.setName,
          maxLength: StoreOnboardingViewModel.nameMax,
          status: showInvalid ? DymFieldStatus.error : DymFieldStatus.none,
          message: showInvalid ? l10n.storeNameInvalid : null,
        ),
        // La description, facultative, se remplit ensuite dans « Ma fiche ».
        if (vm.isEditing) ...[
          _gap,
          StoreTextField(
            label: l10n.storeDescriptionLabel,
            hint: l10n.storeDescriptionHint,
            initialValue: vm.description,
            onChanged: vm.setDescription,
            maxLength: StoreOnboardingViewModel.descriptionMax,
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: DymTokenSpace.s2),
          Text(
            l10n.storeCharCount(
              vm.description.length,
              StoreOnboardingViewModel.descriptionMax,
            ),
            textAlign: TextAlign.end,
            style: context.dym.text.label.copyWith(color: c.textSecondary),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------- 2. origine

class _OriginStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final origins = vm.config?.storeOrigins ?? const <StoreOriginInfo>[];
    return Column(
      children: [
        for (final (i, origin) in origins.indexed)
          _ChoiceRow(
            first: i == 0,
            title: origin.label.resolve(locale),
            hint: origin.description?.resolve(locale),
            selected: vm.origin == origin.code,
            onTap: () => vm.selectOrigin(origin.code),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------- 3. adresse

class _AddressStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final zones = vm.config?.zones ?? const <Zone>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StoreFieldLabel(l10n.storeZoneLabel, suffix: l10n.storeZoneVisible),
        Wrap(
          runSpacing: DymTokenSpace.s2,
          spacing: DymTokenSpace.s2,
          children: [
            for (final zone in zones)
              DymFilterChip(
                label: zone.name,
                selected: vm.zoneId == zone.id,
                onTap: () => vm.selectZone(zone.id),
              ),
          ],
        ),
        _gap,
        StoreTextField(
          label: l10n.storeAddressLabel,
          hint: l10n.storeAddressHint,
          initialValue: vm.address,
          onChanged: vm.setAddress,
          maxLength: StoreOnboardingViewModel.addressMax,
        ),
        _gap,
        StoreTextField(
          label: l10n.storeLandmarkLabel,
          hint: l10n.storeLandmarkHint,
          initialValue: vm.landmark,
          onChanged: vm.setLandmark,
          maxLength: StoreOnboardingViewModel.addressMax,
        ),
        const SizedBox(height: DymTokenSpace.s3),
        StorePrivacyNote(text: l10n.storeAddressPrivacy),
      ],
    );
  }
}

// ---------------------------------------------------------- 4. rayon

class _CategoryStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final categories = vm.config?.topCategories ?? const <Category>[];
    return Wrap(
      spacing: DymTokenSpace.s2,
      runSpacing: DymTokenSpace.s2,
      children: [
        for (final category in categories)
          DymFilterChip(
            label: category.label.resolve(locale),
            selected: vm.categoryId == category.id,
            onTap: () => vm.selectCategory(category.id),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------- 5. livraison

class _DeliveryStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: StoreFieldLabel(l10n.storeDeliveryZonesTitle)),
            TextButton(
              onPressed: vm.selectAllDeliveryZones,
              style: TextButton.styleFrom(
                minimumSize: const Size(DymTokenSize.touchMin, 48),
              ),
              child: Text(l10n.storeSelectAll),
            ),
          ],
        ),
        Wrap(
          runSpacing: DymTokenSpace.s2,
          spacing: DymTokenSpace.s2,
          children: [
            for (final zone in vm.cityZones)
              DymFilterChip(
                label: zone.name,
                multiple: true,
                selected: vm.deliveryZoneIds.contains(zone.id),
                onTap: () => vm.toggleDeliveryZone(zone.id),
              ),
          ],
        ),
        _gap,
        StoreFieldLabel(l10n.storePrepTitle),
        Wrap(
          runSpacing: DymTokenSpace.s2,
          spacing: DymTokenSpace.s2,
          children: [
            for (final minutes in vm.prepChoices)
              DymFilterChip(
                label: prepLabel(l10n, minutes),
                selected: vm.prepTimeMinutes == minutes,
                onTap: () => vm.setPrepTime(minutes),
              ),
          ],
        ),
        _gap,
        DymSwitchTile(
          title: l10n.storePickupTitle,
          subtitle: l10n.storePickupSubtitle,
          value: vm.offersPickup,
          onChanged: (value) => vm.setPickup(value: value),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------- 6. paiement

class _PaymentStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    return Column(
      children: [
        for (final (i, option) in vm.paymentOptions.indexed)
          _ChoiceRow(
            first: i == 0,
            multiple: true,
            title: option.label.resolve(locale),
            hint: !option.isAvailable
                ? l10n.storePaymentSoon
                : option.kind == 'cash'
                ? l10n.storePaymentCashHint
                : null,
            selected: vm.paymentMethodIds.contains(option.id),
            onTap: option.isAvailable
                ? () => vm.togglePaymentMethod(option)
                : null,
          ),
      ],
    );
  }
}

// ---------------------------------------------------------- 7. horaires

class _HoursStep extends StatelessWidget {
  const new({required this.vm});

  final StoreOnboardingViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final l10n = DymLocalizations.of(context);
    final invalid = vm.hours.any((h) => !h.isValid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...[
          for (final day in vm.hours) ...[
            if (day.weekday > 1)
              Divider(
                height: DymTokenSpace.s3,
                color: c.textSecondary.withValues(alpha: 0.12),
              ),
            _DayRow(vm: vm, day: day),
          ],
        ],
        if (invalid) ...[
          const SizedBox(height: DymTokenSpace.s3),
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Icon(Icons.error_rounded, color: c.pimentStrong),
                const SizedBox(width: DymTokenSpace.s2),
                Expanded(
                  child: Text(
                    l10n.storeHoursInvalid,
                    style: context.dym.text.label.copyWith(
                      color: c.pimentStrong,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: DymTokenSpace.s2),
        Center(
          child: TextButton(
            onPressed: vm.applyFirstDayToAll,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(
              l10n.storeHoursSameEveryDay,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const new({required this.vm, required this.day});

  final StoreOnboardingViewModel vm;
  final DayHours day;

  Future<void> _pick(BuildContext context, {required bool opens}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: parseTime(opens ? day.opensAt : day.closesAt),
    );
    if (picked == null) return;
    final value = formatTime(picked);
    opens
        ? vm.setOpensAt(day.weekday, value)
        : vm.setClosesAt(day.weekday, value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final name = weekdayName(l10n, day.weekday);
    final times = day.open
        ? Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s2,
            children: [
              _TimeButton(
                label: l10n.storeHoursOpens,
                value: displayTime(context, day.opensAt),
                error: !day.isValid,
                onTap: () => _pick(context, opens: true),
              ),
              _TimeButton(
                label: l10n.storeHoursCloses,
                value: displayTime(context, day.closesAt),
                error: !day.isValid,
                onTap: () => _pick(context, opens: false),
              ),
            ],
          )
        // Même largeur que les heures : les interrupteurs restent alignés.
        : ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 2 * 88 + 8),
            child: Text(
              l10n.storeHoursClosed,
              style: t.body.copyWith(color: c.textSecondary),
            ),
          );
    final toggle = Semantics(
      label: name,
      child: Switch(
        value: day.open,
        activeTrackColor: c.brand,
        onChanged: (open) => vm.setDayOpen(day.weekday, open: open),
      ),
    );
    final title = Text(
      name,
      style: t.body.copyWith(fontWeight: FontWeight.w600),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        // Ligne unique si la place suffit, sinon heures sous le jour.
        // Jour (~90) + interrupteur (60) + heures (2 × 88 + 8) + marges.
        if (box.maxWidth / scale >= 344) {
          return Row(
            children: [
              Expanded(child: title),
              toggle,
              const SizedBox(width: DymTokenSpace.s3),
              times,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: title),
                toggle,
              ],
            ),
            times,
          ],
        );
      },
    );
  }
}

class _TimeButton extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.error,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    return Semantics(
      button: true,
      label: '$label $value',
      excludeSemantics: true,
      child: Material(
        color: error ? c.tintPimentClair : c.muted,
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DymTokenRadius.button),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 88),
            child: Center(
              widthFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DymTokenSpace.s3,
                ),
                child: Text(
                  value,
                  style: context.dym.text.body.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: error ? c.pimentStrong : c.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
