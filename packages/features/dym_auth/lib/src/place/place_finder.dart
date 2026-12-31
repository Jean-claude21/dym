import 'dart:async';
import 'dart:ui';

import 'package:dym_core/dym_core.dart';
import 'package:dym_data/dym_data.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';

/// Moyen utilisé pour choisir un lieu (événement `place_chosen`).
enum PlaceWay { position, map }

/// Ce qu'il faut pour choisir un lieu de livraison (spec 117) : le point
/// décide, le quartier le plus proche sert à le nommer.
abstract interface class PlaceFinder {
  /// Position de l'appareil ; voir [LocationProvider.current].
  Future<Result<GeoPoint?>> locate({bool ask = true});

  /// Nom du point et nombre de boutiques qui y livrent ; nul : aucun pays
  /// ouvert.
  Future<Result<DeliveryPlace?>> describe(GeoPoint point);

  /// Quartiers et villes connus, par leur nom.
  Future<Result<List<KnownPlace>>> search(String query);

  /// Où ouvrir la carte sans aucun repère : un lieu servi.
  Future<GeoPoint?> start();

  /// Lieu retenu : moyen et nombre de boutiques, jamais la position.
  void chosen(DeliveryPlace place, PlaceWay way);
}

class NeonPlaceFinder implements PlaceFinder {
  const new({
    required this._discovery,
    required this._reference,
    required this._events,
    this._location = const PluginLocationProvider(),
  });

  final DiscoveryRepository _discovery;
  final ReferenceRepository _reference;
  final EventsRepository _events;
  final LocationProvider _location;

  @override
  Future<Result<GeoPoint?>> locate({bool ask = true}) =>
      _location.current(ask: ask);

  @override
  Future<Result<DeliveryPlace?>> describe(GeoPoint point) async {
    final result = await _discovery.placePreview(
      point.latitude,
      point.longitude,
    );
    return result.map((match) {
      if (match == null) return null;
      if (!match.covered) unawaited(trackOutsideCoverage(_events, match));
      return DeliveryPlace(
        zoneId: match.zoneId,
        countryCode: match.countryCode,
        latitude: point.latitude,
        longitude: point.longitude,
        name: match.covered ? match.zoneName : null,
        city: match.cityName,
        covered: match.covered,
        storeCount: match.storeCount,
      );
    });
  }

  @override
  Future<Result<List<KnownPlace>>> search(String query) =>
      _discovery.searchPlaces(query);

  @override
  Future<GeoPoint?> start() async {
    final countries = (await _reference.countries()).valueOrNull ?? const [];
    if (countries.isEmpty) return null;
    final local = PlatformDispatcher.instance.locale.countryCode;
    final country =
        countries.where((c) => c.code == local).firstOrNull ?? countries.first;
    final config = (await _reference.countryConfig(country.code)).valueOrNull;
    final zone = config?.zones.where((z) => z.latitude != null).firstOrNull;
    return switch ((zone?.latitude, zone?.longitude)) {
      (final lat?, final lng?) => GeoPoint(lat, lng),
      _ => null,
    };
  }

  @override
  void chosen(DeliveryPlace place, PlaceWay way) {
    // Vendeuse et livreur disent où ils sont, pas où livrer.
    if (_events.app != EventApp.client) return;
    unawaited(
      _events.track(
        'place_chosen',
        countryCode: place.countryCode,
        props: {'way': way.name, 'stores': ?place.storeCount},
      ),
    );
  }
}
