import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_delivery/features/missions/missions_service.dart';
import 'package:dym_delivery/features/missions/missions_views.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

class CourierOnboardingViewModel extends BaseViewModel {
  new({required this.service, String? firstName})
    : nameController = TextEditingController(text: firstName ?? '');

  final MissionsService service;
  final TextEditingController nameController;
  final phoneController = TextEditingController();
  CourierVehicle vehicle = CourierVehicle.moto;
  final zoneIds = <String>{};
  CountryConfig? config;
  Failure? failure;
  MissionError? problem;
  bool saving = false;

  Future<void> load() async {
    failure = null;
    setBusy(true);
    switch (await service.countryConfig()) {
      case Ok(:final value):
        config = value;
      case Err(failure: final f):
        failure = f;
    }
    setBusy(false);
  }

  void chooseVehicle(CourierVehicle v) {
    vehicle = v;
    notifyListeners();
  }

  void toggleZone(String id) {
    zoneIds.contains(id) ? zoneIds.remove(id) : zoneIds.add(id);
    notifyListeners();
  }

  String get name => nameController.text;
  String get phone => phoneController.text;

  /// Champ modifié : le bouton suit.
  void edited() => notifyListeners();

  bool get canSave =>
      name.trim().length >= 2 && phone.trim().length >= 8 && zoneIds.isNotEmpty;

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  Future<bool> save() async {
    if (saving || !canSave) return false;
    saving = true;
    problem = null;
    notifyListeners();
    final result = await service.become(
      name: name.trim(),
      phone: phone.trim(),
      vehicle: vehicle,
      zoneIds: zoneIds.toList(),
    );
    saving = false;
    if (result case Err(failure: final f)) problem = missionErrorOf(f);
    notifyListeners();
    return result.isOk;
  }
}

/// Devenir livreur : nom, téléphone, moyen, zones.
class CourierOnboardingView extends StackedView<CourierOnboardingViewModel> {
  const new({
    required this.service,
    required this.onDone,
    this.firstName,
    super.key,
  });

  final MissionsService service;
  final VoidCallback onDone;
  final String? firstName;

  @override
  CourierOnboardingViewModel viewModelBuilder(BuildContext context) =>
      CourierOnboardingViewModel(service: service, firstName: firstName);

  @override
  void onViewModelReady(CourierOnboardingViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(
    BuildContext context,
    CourierOnboardingViewModel vm,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final config = vm.config;
    if (config == null) {
      return Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: LoadState(
            failure: vm.isBusy ? null : vm.failure,
            onRetry: vm.load,
          ),
        ),
      );
    }
    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(top: DymTokenSpace.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.title),
          const SizedBox(height: DymTokenSpace.s3),
          child,
        ],
      ),
    );
    return DymFormScaffold(
      title: l10n.courierBecomeTitle,
      subtitle: Text(l10n.courierBecomeBody),
      backLabel: l10n.authBack,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vm.problem case final p?)
            Padding(
              padding: const EdgeInsets.only(bottom: DymTokenSpace.s2),
              child: Text(
                missionErrorText(l10n, p),
                style: t.body.copyWith(color: c.pimentStrong),
              ),
            ),
          DymButton(
            label: l10n.courierBecomeAction,
            loading: vm.saving,
            onPressed: vm.canSave
                ? () async {
                    if (await vm.save()) onDone();
                  }
                : null,
          ),
        ],
      ),
      children: [
        DymTextField(
          label: l10n.courierName,
          controller: vm.nameController,
          onChanged: (_) => vm.edited(),
        ),
        const SizedBox(height: DymTokenSpace.s4),
        DymTextField(
          label: l10n.courierPhone,
          keyboardType: TextInputType.phone,
          controller: vm.phoneController,
          onChanged: (_) => vm.edited(),
        ),
        section(
          l10n.courierVehicle,
          Wrap(
            spacing: DymTokenSpace.s2,
            runSpacing: DymTokenSpace.s2,
            children: [
              for (final v in CourierVehicle.values)
                DymFilterChip(
                  label: vehicleLabel(l10n, v),
                  selected: vm.vehicle == v,
                  onTap: () => vm.chooseVehicle(v),
                ),
            ],
          ),
        ),
        section(
          l10n.courierZones,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final city in config.cities) ...[
                Text(city.name, style: t.body.copyWith(color: c.textSecondary)),
                const SizedBox(height: DymTokenSpace.s2),
                Wrap(
                  spacing: DymTokenSpace.s2,
                  runSpacing: DymTokenSpace.s2,
                  children: [
                    for (final z in config.zonesOf(city.id))
                      DymFilterChip(
                        label: z.name,
                        multiple: true,
                        selected: vm.zoneIds.contains(z.id),
                        onTap: () => vm.toggleZone(z.id),
                      ),
                  ],
                ),
                const SizedBox(height: DymTokenSpace.s3),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
