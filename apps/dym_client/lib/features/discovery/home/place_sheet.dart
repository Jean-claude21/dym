import 'dart:async';

import 'package:dym_auth/dym_auth.dart';
import 'package:dym_client/features/cart/widgets/cart_widgets.dart';
import 'package:dym_client/features/discovery/discovery_viewmodels.dart';
import 'package:dym_client/features/discovery/widgets/discovery_widgets.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_l10n/dym_l10n.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:dym_ui/dym_ui.dart';
import 'package:flutter/material.dart';

/// Une adresse enregistrée est aussi un lieu de livraison.
DeliveryPlace placeOfAddress(CustomerAddress a, String fallbackCountry) =>
    DeliveryPlace(
      zoneId: a.zoneId,
      countryCode: a.countryCode ?? fallbackCountry,
      latitude: a.latitude,
      longitude: a.longitude,
      name: a.zoneName,
      city: a.cityName,
    );

/// « Livraison à Tokoin, Lomé · 35 min ⌄ », en haut de l'accueil.
class PlaceButton extends StatelessWidget {
  const new({required this.viewModel, required this.onTap, super.key});

  final DiscoveryHomeViewModel viewModel;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final place = viewModel.place;
    final label = place == null ? '' : placeLabel(l10n, place);
    final minutes = viewModel.result.estimateMinutes;
    return Semantics(
      button: true,
      label: '${l10n.homeDeliverTo} $label. ${l10n.placeChange}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(DymTokenRadius.button),
        onTap: () => unawaited(onTap()),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.place_outlined, size: 16, color: c.brand),
              const SizedBox(width: 4),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${l10n.homeDeliverTo} '),
                      TextSpan(
                        text: label,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (minutes != null)
                        TextSpan(text: ' · ${l10n.homeMinutes(minutes)}'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.label.copyWith(color: c.textSecondary),
                ),
              ),
              Icon(Icons.expand_more_rounded, size: 18, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// « On livre où ? » : lieux enregistrés, ma position ou la carte.
Future<void> showPlaceSheet(
  BuildContext context,
  DiscoveryHomeViewModel viewModel, {
  Future<Result<List<CustomerAddress>>> Function()? saved,
  VoidCallback? onDone,
}) async {
  final chosen = await showModalBottomSheet<DeliveryPlace>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PlaceSheet(viewModel: viewModel, saved: saved),
  );
  if (chosen == null || !context.mounted) return;
  await moveToPlace(context, viewModel, chosen, onDone: onDone);
}

/// Change de lieu ; si des boutiques du panier n'y livrent pas, la cliente
/// décide avant que quoi que ce soit ne change.
Future<void> moveToPlace(
  BuildContext context,
  DiscoveryHomeViewModel viewModel,
  DeliveryPlace place, {
  VoidCallback? onDone,
}) async {
  final unserved = await viewModel.unservedAt(place);
  if (!context.mounted) return;
  if (unserved.isNotEmpty) {
    final leave = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _UnservedSheet(
        stores: unserved,
        place: place,
        current: viewModel.place,
      ),
    );
    if (leave != true || !context.mounted) return;
  }
  final messenger = ScaffoldMessenger.of(context);
  final failed = DymLocalizations.of(context).placeChangeFailed;
  if (await viewModel.choosePlace(place, without: unserved)) {
    onDone?.call();
  } else {
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}

class _PlaceSheet extends StatefulWidget {
  const new({required this.viewModel, this.saved});

  final DiscoveryHomeViewModel viewModel;
  final Future<Result<List<CustomerAddress>>> Function()? saved;

  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  List<CustomerAddress> _saved = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final saved = (await widget.saved?.call())?.valueOrNull;
    if (saved != null && mounted) setState(() => _saved = saved);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final current = widget.viewModel.place;
    final country = current?.countryCode ?? '';
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.placeQuestion,
                style: t.title.copyWith(fontSize: 22),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.placeLead,
              style: t.body.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            for (final a in _saved) ...[
              InkWell(
                onTap: () => Navigator.pop(context, placeOfAddress(a, country)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 60),
                  child: Row(
                    children: [
                      Icon(addressIcon(a.kind), color: c.textSecondary),
                      const SizedBox(width: DymTokenSpace.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              addressTitle(
                                l10n,
                                a.kind,
                                a.label ?? a.recipientName,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l10n.placeAndMeta(a.zoneName, a.landmark),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.label.copyWith(color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (a.zoneId == current?.zoneId &&
                          a.latitude == current?.latitude)
                        Icon(Icons.check_rounded, color: c.brand),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: c.hairline),
            ],
            const SizedBox(height: DymTokenSpace.s4),
            PlaceChoice(
              finder: widget.viewModel.service.places,
              current: current,
              onChosen: (place) => Navigator.pop(context, place),
            ),
          ],
        ),
      ),
    );
  }
}

/// Boutiques du panier qui ne livrent pas le nouveau lieu.
class _UnservedSheet extends StatelessWidget {
  const new({required this.stores, required this.place, required this.current});

  final List<UnservedStore> stores;
  final DeliveryPlace place;
  final DeliveryPlace? current;

  @override
  Widget build(BuildContext context) {
    final c = context.dym.colors;
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    String short(DeliveryPlace p) => p.name ?? placeLabel(l10n, p);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.placeUnserved(stores.length, short(place)),
                style: t.title.copyWith(fontSize: 22),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.placeUnservedLead,
              style: t.body.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: DymTokenSpace.s3),
            for (final store in stores)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        store.name,
                        style: t.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      l10n.orderItems(store.itemCount),
                      style: t.label.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: DymTokenSpace.s3),
            DymButton(
              label: l10n.placeKeep(current == null ? '' : short(current!)),
              onPressed: () => Navigator.pop(context, false),
            ),
            const SizedBox(height: DymTokenSpace.s2),
            DymButton(
              label: l10n.placeRemoveProducts,
              variant: DymButtonVariant.secondary,
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aucune boutique ne livre ce point : le dire, proposer un autre lieu et
/// montrer les plus proches avec leur distance.
class NoStoreHere extends StatelessWidget {
  const new({
    required this.viewModel,
    required this.onOpenStore,
    super.key,
    this.onChange,
  });

  final DiscoveryHomeViewModel viewModel;
  final ValueChanged<String> onOpenStore;
  final Future<void> Function()? onChange;

  @override
  Widget build(BuildContext context) {
    final t = context.dym.text;
    final l10n = DymLocalizations.of(context);
    final nearby = viewModel.result.nearby;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.placeNone, style: t.title),
        if (onChange case final change?) ...[
          const SizedBox(height: DymTokenSpace.s3),
          DymButton(
            label: l10n.placeChange,
            icon: Icons.place_outlined,
            onPressed: () => unawaited(change()),
          ),
        ],
        if (nearby.isNotEmpty) ...[
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text(l10n.placeNearby, style: t.title),
          ),
          const SizedBox(height: DymTokenSpace.s2),
          for (final store in nearby)
            StoreRow(
              store: store,
              service: viewModel.service,
              config: viewModel.config,
              onTap: () => onOpenStore(store.id),
            ),
        ],
      ],
    );
  }
}
