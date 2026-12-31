import 'dart:async';

import 'package:dym_auth/src/place/place_finder.dart';
import 'package:dym_auth/src/place/place_viewmodels.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_map/dym_map.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

/// « Tokoin, Lomé », ou « Près de Kara » loin des villes servies.
String placeLabel(DymLocalizations l10n, DeliveryPlace place) =>
    !place.covered && place.city != null
    ? l10n.placeNear(place.city!)
    : place.label ?? '';

/// Les deux façons de dire où l'on livre : ma position ou la carte.
class PlaceChoice extends StackedView<PlaceChoiceViewModel> {
  const new({
    required this.finder,
    required this.onChosen,
    super.key,
    this.current,
    this.confirmLabel,
    this.showStores = true,
    this.primary = true,
  });

  /// Faux quand l'écran a déjà son action principale (« Enregistrer »).
  final bool primary;

  final PlaceFinder finder;
  final ValueChanged<DeliveryPlace> onChosen;

  /// Lieu actuel : la carte s'y ouvre.
  final DeliveryPlace? current;

  /// Bouton de la carte ; par défaut « Livrer ici ».
  final String? confirmLabel;

  /// Dire combien de boutiques livrent ce point.
  final bool showStores;

  @override
  PlaceChoiceViewModel viewModelBuilder(BuildContext context) =>
      PlaceChoiceViewModel(finder: finder);

  @override
  Widget builder(
    BuildContext context,
    PlaceChoiceViewModel viewModel,
    Widget? child,
  ) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final issue = viewModel.issue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DymButton(
          label: viewModel.isBusy ? l10n.zoneLocating : l10n.zoneUseLocation,
          icon: Icons.my_location_rounded,
          loading: viewModel.isBusy,
          variant: primary
              ? DymButtonVariant.primary
              : DymButtonVariant.secondary,
          onPressed: () async {
            final place = await viewModel.useMyPosition();
            if (place != null && context.mounted) onChosen(place);
          },
        ),
        const SizedBox(height: DymTokenSpace.s2),
        DymButton(
          label: l10n.placeOnMap,
          icon: Icons.map_outlined,
          variant: DymButtonVariant.secondary,
          onPressed: viewModel.isBusy
              ? null
              : () async {
                  final place = await showPlaceMap(
                    context,
                    finder: finder,
                    initial: current?.point,
                    confirmLabel: confirmLabel,
                    showStores: showStores,
                  );
                  if (place != null && context.mounted) onChosen(place);
                },
        ),
        if (issue != null)
          Padding(
            padding: const EdgeInsets.only(top: DymTokenSpace.s3),
            child: Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_off_outlined,
                    size: 20,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: DymTokenSpace.s2),
                  Expanded(
                    child: Text(switch (issue) {
                      PlaceIssue.refused => l10n.placeRefused,
                      PlaceIssue.off => l10n.placeOff,
                      PlaceIssue.failed => l10n.placeFailed,
                    }, style: t.body),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Carte plein écran ; rend le lieu validé, nul si on revient.
Future<DeliveryPlace?> showPlaceMap(
  BuildContext context, {
  required PlaceFinder finder,
  GeoPoint? initial,
  String? confirmLabel,
  bool showStores = true,
}) => Navigator.of(context).push<DeliveryPlace>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => PlaceMapView(
      finder: finder,
      initial: initial,
      confirmLabel: confirmLabel,
      showStores: showStores,
    ),
  ),
);

/// Recherche en haut, épingle fixe, nom du lieu et un seul bouton en bas.
class PlaceMapView extends StatefulWidget {
  const new({
    required this.finder,
    super.key,
    this.initial,
    this.confirmLabel,
    this.showStores = true,
  });

  final PlaceFinder finder;
  final GeoPoint? initial;
  final String? confirmLabel;

  /// Dire combien de boutiques livrent ce point.
  final bool showStores;

  @override
  State<PlaceMapView> createState() => _PlaceMapViewState();
}

class _PlaceMapViewState extends State<PlaceMapView> {
  final _search = TextEditingController();
  DymMapControls? _controls;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ViewModelBuilder<PlaceMapViewModel>.reactive(
        viewModelBuilder: () =>
            PlaceMapViewModel(finder: widget.finder, initial: widget.initial),
        onViewModelReady: (vm) => unawaited(vm.load()),
        builder: (context, vm, _) {
          final c = context.dym.colors;
          final l10n = DymLocalizations.of(context);
          final start = vm.start;
          return Scaffold(
            backgroundColor: c.card,
            resizeToAvoidBottomInset: false,
            body: Column(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (start != null)
                        DymPinPlacer(
                          initial: DymLatLng(start.latitude, start.longitude),
                          initialZoom: vm.close ? 16 : 12,
                          semanticLabel: l10n.placeMapLabel,
                          onReady: (controls) => _controls = controls,
                          onChanged: (p) => unawaited(
                            vm.moved(GeoPoint(p.latitude, p.longitude)),
                          ),
                        )
                      else if (vm.isBusy)
                        Center(child: CircularProgressIndicator(color: c.brand))
                      else
                        DymPageBody(
                          status: DymPageError(
                            title: l10n.errorGeneric,
                            message: l10n.placeUnknown,
                            retryLabel: l10n.retry,
                            onRetry: () => unawaited(vm.load()),
                          ),
                          child: const SizedBox.shrink(),
                        ),
                      SafeArea(
                        bottom: false,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: const EdgeInsets.all(DymTokenSpace.s3),
                            child: DymContentWidth.form(
                              child: _SearchPanel(
                                vm: vm,
                                controller: _search,
                                onPick: (point) {
                                  FocusScope.of(context).unfocus();
                                  _search.clear();
                                  vm.closeSearch();
                                  unawaited(
                                    _controls?.moveTo(
                                      DymLatLng(
                                        point.latitude,
                                        point.longitude,
                                      ),
                                      zoom: 15,
                                    ),
                                  );
                                  unawaited(vm.moved(point));
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _PlaceBar(
                  vm: vm,
                  showStores: widget.showStores,
                  confirmLabel: widget.confirmLabel ?? l10n.placeConfirm,
                ),
              ],
            ),
          );
        },
      );
}

class _SearchPanel extends StatelessWidget {
  const new({required this.vm, required this.controller, required this.onPick});

  final PlaceMapViewModel vm;
  final TextEditingController controller;
  final ValueChanged<GeoPoint> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    return Material(
      color: c.card,
      elevation: 3,
      shadowColor: c.textPrimary.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(DymTokenRadius.field),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.authBack,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: vm.searchChanged,
                  textInputAction: TextInputAction.search,
                  textCapitalization: TextCapitalization.words,
                  style: t.body,
                  cursorColor: c.brand,
                  decoration: InputDecoration(
                    hintText: l10n.placeSearchHint,
                    hintStyle: t.body.copyWith(color: c.textSecondary),
                    // Le cadre est celui du panneau, pas du champ.
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              const SizedBox(width: DymTokenSpace.s3),
            ],
          ),
          for (final place in vm.results.take(5)) ...[
            Divider(height: 1, color: c.hairline),
            InkWell(
              onTap: () => onPick(GeoPoint(place.latitude, place.longitude)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DymTokenSpace.s4,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.place_outlined, color: c.textSecondary),
                      const SizedBox(width: DymTokenSpace.s3),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: place.name,
                            style: t.body.copyWith(fontWeight: FontWeight.w600),
                            children: [
                              if (place.cityName != place.name)
                                TextSpan(
                                  text: ' · ${place.cityName}',
                                  style: t.body.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (vm.noResult)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                l10n.placeNoResult,
                style: t.label.copyWith(color: c.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlaceBar extends StatelessWidget {
  const new({
    required this.vm,
    required this.confirmLabel,
    required this.showStores,
  });

  final bool showStores;

  final PlaceMapViewModel vm;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final place = vm.place;
    final count = showStores ? place?.storeCount : null;
    return Material(
      color: c.card,
      child: SafeArea(
        top: false,
        child: DymContentWidth.form(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: AnimatedOpacity(
                    duration: DymMotion.of(context, DymMotion.fast),
                    opacity: vm.naming ? 0.5 : 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          vm.unnamed
                              ? l10n.placeUnknown
                              : place == null
                              ? l10n.placeQuestion
                              : placeLabel(l10n, place),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.title,
                        ),
                        const SizedBox(height: 2),
                        // Place gardée : la barre ne saute pas.
                        Text(
                          vm.unnamed || count == null
                              ? ' '
                              : count == 0
                              ? l10n.placeNone
                              : l10n.placeStores(count),
                          style: t.label.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: DymTokenSpace.s3),
                if (vm.unnamed)
                  DymButton(
                    label: l10n.retry,
                    variant: DymButtonVariant.secondary,
                    onPressed: () => unawaited(vm.retry()),
                  )
                else
                  DymButton(
                    label: confirmLabel,
                    loading: vm.naming,
                    onPressed: place == null || vm.naming
                        ? null
                        : () => Navigator.of(context).pop(vm.confirm()),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
