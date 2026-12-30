import 'dart:async';

import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_map/dym_map.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:dym_vendor/features/store/my_store/my_store_viewmodel.dart';
import 'package:dym_vendor/features/store/onboarding/store_onboarding_viewmodel.dart';
import 'package:dym_vendor/features/store/store_format.dart';
import 'package:dym_vendor/features/store/store_summary.dart';
import 'package:flutter/material.dart';

/// « Ma fiche » : ce que les clientes lisent de la boutique, une ligne par
/// réglage avec sa valeur.
class StoreProfileView extends StatelessWidget {
  const new({required this.viewModel, super.key});

  final MyStoreViewModel viewModel;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final store = viewModel.store!;
    final config = viewModel.config!;
    final summary = StoreSummary(
      store,
      config,
      Localizations.localeOf(context).languageCode,
    );
    final rows = [
      (Icons.edit_note_outlined, l10n.storeSummaryName, null, StoreStep.name),
      (
        Icons.storefront_outlined,
        l10n.myStoreRowOrigin,
        summary.originLabel,
        StoreStep.origin,
      ),
      (
        Icons.location_on_outlined,
        l10n.storeAddressLabel,
        l10n.myStoreAddressPrivate,
        StoreStep.address,
      ),
      (
        Icons.category_outlined,
        l10n.myStoreRowCategory,
        config.categories
            .where((cat) => cat.id == store.mainCategoryId)
            .firstOrNull
            ?.label
            .resolve(summary.locale),
        StoreStep.category,
      ),
      (
        Icons.delivery_dining_outlined,
        l10n.myStoreRowDelivery,
        l10n.myStoreDeliveryValue(
          summary.deliveryZoneCount,
          prepLabel(l10n, store.prepTimeMinutes),
        ),
        StoreStep.delivery,
      ),
      (
        Icons.account_balance_wallet_outlined,
        l10n.myStoreRowPayment,
        summary.paymentLabels.isEmpty ? null : summary.paymentLabels,
        StoreStep.payment,
      ),
      (
        Icons.schedule_outlined,
        l10n.myStoreRowHours,
        hoursSummary(context, store.hours),
        StoreStep.hours,
      ),
    ];
    return Scaffold(
      backgroundColor: context.dym.colors.background,
      appBar: DymPageAppBar(
        title: l10n.storeProfileTitle,
        backLabel: l10n.authBack,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(DymLayout.gutter(context)),
          children: [
            DymContentWidth.form(
              child: DymMenuGroup(
                children: [
                  for (final (icon, label, value, step) in rows)
                    DymMenuRow(
                      icon: icon,
                      label: label,
                      value: value,
                      onTap: () => viewModel.edit(step),
                    ),
                  DymMenuRow(
                    icon: Icons.radar_outlined,
                    label: l10n.storeDeliveryRadius,
                    value: l10n.distanceKilometers(
                      '${(store.deliveryRadiusM / 1000).round()}',
                    ),
                    onTap: () => _editRadius(context, viewModel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rayon de livraison (spec 094) : de 1 à 30 km autour de la boutique.
Future<void> _editRadius(BuildContext context, MyStoreViewModel vm) async {
  final l10n = DymLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final chosen = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _RadiusSheet(
      initialKm: vm.store!.deliveryRadiusM ~/ 1000,
      center: vm.storePoint,
      // Borne du pays (spec 096), 50 km au plus.
      maxKm: ((vm.config?.maxDeliveryDistanceM ?? 30000) ~/ 1000).clamp(1, 50),
    ),
  );
  if (chosen == null) return;
  final ok = await vm.setDeliveryRadius(chosen * 1000);
  messenger?.showSnackBar(
    SnackBar(
      content: Text(ok ? l10n.storeDeliveryRadiusSaved : l10n.errorGeneric),
    ),
  );
}

class _RadiusSheet extends StatefulWidget {
  const new({required this.initialKm, this.center, this.maxKm = 30});

  final int initialKm;

  /// Rayon maximal en km (distance maximale du pays).
  final int maxKm;

  /// Point de la boutique ; sans lui, pas de carte (le rayon reste réglable).
  final DymLatLng? center;

  @override
  State<_RadiusSheet> createState() => _RadiusSheetState();
}

class _RadiusSheetState extends State<_RadiusSheet> {
  late double _km = widget.initialKm.clamp(1, widget.maxKm).toDouble();
  DymMapControls? _controls;
  static const _mapHeight = 220.0;

  double _zoom(double width) =>
      zoomForRadius(_km * 1000, width, widget.center?.latitude ?? 0);

  @override
  Widget build(BuildContext context) {
    final l10n = DymLocalizations.of(context);
    final t = context.dym.text;
    final c = context.dym.colors;
    final label = l10n.distanceKilometers('${_km.round()}');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DymTokenSpace.s4,
          0,
          DymTokenSpace.s4,
          DymTokenSpace.s4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.storeDeliveryRadius, style: t.title),
            const SizedBox(height: DymTokenSpace.s2),
            Text(
              l10n.storeDeliveryRadiusHint,
              style: t.body.copyWith(color: c.textSecondary),
            ),
            if (widget.center case final center?) ...[
              const SizedBox(height: DymTokenSpace.s3),
              ClipRRect(
                borderRadius: BorderRadius.circular(DymTokenRadius.card),
                child: SizedBox(
                  height: _mapHeight,
                  child: LayoutBuilder(
                    builder: (context, box) => DymMap(
                      initialCenter: center,
                      initialZoom: _zoom(box.maxWidth),
                      interactive: false,
                      semanticLabel: l10n.storeDeliveryMapHint,
                      areas: [
                        DymMapArea(
                          id: 'radius',
                          center: center,
                          radiusM: _km * 1000,
                        ),
                      ],
                      onReady: (controls) => _controls = controls,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: DymTokenSpace.s1),
              Text(
                l10n.storeDeliveryMapHint,
                style: t.label.copyWith(color: c.textSecondary),
              ),
            ],
            const SizedBox(height: DymTokenSpace.s3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: t.display.copyWith(color: c.brand),
            ),
            Slider(
              value: _km,
              min: 1,
              max: widget.maxKm.toDouble(),
              divisions: widget.maxKm > 1 ? widget.maxKm - 1 : null,
              label: label,
              onChanged: (v) => setState(() => _km = v),
              onChangeEnd: (_) {
                final center = widget.center;
                if (center == null) return;
                final width = MediaQuery.sizeOf(context).width;
                unawaited(_controls?.moveTo(center, zoom: _zoom(width)));
              },
            ),
            const SizedBox(height: DymTokenSpace.s3),
            DymButton(
              label: l10n.adminSave,
              onPressed: () => Navigator.of(context).pop(_km.round()),
            ),
          ],
        ),
      ),
    );
  }
}
