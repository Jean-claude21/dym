import 'dart:async';

import 'package:dym_admin/features/delivery/delivery_admin_service.dart';
import 'package:dym_admin/features/ops/admin_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stacked/stacked.dart';

part 'delivery_accounts_views.dart';
part 'delivery_forms.dart';

// ------------------------------------------------------------------ livraison

/// Réglages de livraison d'un pays (spec 096) : tarif au km ou par tranches,
/// minimum, plafond, arrondi, longue distance, majorations horaires,
/// distance maximale, rayon proposé par ville, simulateur.
class AdminDeliveryViewModel extends BaseViewModel {
  new({required this.service});

  final DeliveryAdminService service;
  List<Country> countries = const [];
  String? country;
  DeliveryConfig? config;
  Failure? failure;
  String? saved;
  (int?, int)? simulation;

  Future<void> load() async {
    failure = null;
    setBusy(true);
    switch (await service.countries()) {
      case Ok(:final value):
        countries = value;
        country ??= value.firstOrNull?.code;
      case Err(failure: final f):
        failure = f;
    }
    if (country case final c?) await _read(c);
    setBusy(false);
  }

  Future<void> _read(String code) async {
    switch (await service.config(code)) {
      case Ok(:final value):
        config = value;
      case Err(failure: final f):
        failure = f;
    }
    notifyListeners();
  }

  Future<void> selectCountry(String code) async {
    country = code;
    config = null;
    simulation = null;
    notifyListeners();
    await _read(code);
  }

  Future<bool> _save(Future<Result<void>> Function(String c) work) async {
    final c = country;
    if (c == null) return false;
    final result = await runBusyFuture(work(c));
    if (result case Err(failure: final f)) failure = f;
    if (result.isOk) await _read(c);
    return result.isOk;
  }

  Future<bool> savePricing(DeliveryPricing p) =>
      _save((c) => service.savePricing(c, p));

  Future<bool> saveSurcharges(List<DeliverySurcharge> list) =>
      _save((c) => service.saveSurcharges(c, list));

  Future<bool> saveBands(List<FeeBand> bands) =>
      _save((c) => service.saveBands(c, bands));

  Future<bool> saveMaxDistance(int meters) =>
      _save((c) => service.saveMaxDistance(c, meters));

  Future<bool> saveCityRadius(String cityId, int meters) =>
      _save((_) => service.saveCityRadius(cityId, meters));

  Future<void> simulate(int meters, {required bool longDistance}) async {
    final c = country;
    if (c == null) return;
    if (await service.preview(c, meters: meters, longDistance: longDistance)
        case Ok(:final value)) {
      simulation = value;
      notifyListeners();
    }
  }
}

class AdminDeliveryView extends StackedView<AdminDeliveryViewModel> {
  const new({required this.service, super.key});

  final DeliveryAdminService service;

  @override
  AdminDeliveryViewModel viewModelBuilder(BuildContext context) =>
      AdminDeliveryViewModel(service: service);

  @override
  void onViewModelReady(AdminDeliveryViewModel viewModel) =>
      unawaited(viewModel.load());

  @override
  Widget builder(
    BuildContext context,
    AdminDeliveryViewModel vm,
    Widget? child,
  ) {
    final l10n = DymLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final config = vm.config;
    return AdminPage(
      title: l10n.adminDeliveryTitle,
      subtitle: l10n.adminFeeBandsHint,
      actions: [
        if (vm.countries.isNotEmpty)
          DropdownButton<String>(
            value: vm.country,
            items: [
              for (final c in vm.countries)
                DropdownMenuItem(
                  value: c.code,
                  child: Text(c.name.resolve(locale)),
                ),
            ],
            onChanged: (c) => c == null ? null : vm.selectCountry(c),
          ),
      ],
      child: config == null
          ? (vm.failure == null
                ? const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : AdminState(failure: vm.failure, onRetry: vm.load))
          : _DeliveryForms(
              key: ValueKey(config.countryCode),
              vm: vm,
              config: config,
            ),
    );
  }
}
