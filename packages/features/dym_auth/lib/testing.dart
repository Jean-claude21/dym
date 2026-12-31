/// Choix du lieu en mémoire (tests et captures). Jamais branché dans une app.
library;

import 'package:dym_auth/src/place/place_finder.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';

class MemoryPlaceFinder implements PlaceFinder {
  new({
    this.position = const Ok(GeoPoint(6.153, 1.219)),
    this.place = tokoin,
    this.known = const [],
  });

  static const tokoin = DeliveryPlace(
    zoneId: 'tokoin',
    countryCode: 'TG',
    latitude: 6.153,
    longitude: 1.219,
    name: 'Tokoin',
    city: 'Lomé',
    storeCount: 12,
  );

  /// Réponse de l'appareil.
  Result<GeoPoint?> position;

  /// Lieu nommé pour tout point ; nul : nom introuvable.
  DeliveryPlace? place;
  List<KnownPlace> known;
  final calls = <String>[];

  @override
  Future<Result<GeoPoint?>> locate({bool ask = true}) async {
    calls.add(ask ? 'locate' : 'locate:silent');
    return position;
  }

  @override
  Future<Result<DeliveryPlace?>> describe(GeoPoint point) async {
    calls.add('describe:${point.latitude},${point.longitude}');
    return Ok(place);
  }

  @override
  Future<Result<List<KnownPlace>>> search(String query) async {
    calls.add('search:$query');
    return Ok(known);
  }

  @override
  Future<GeoPoint?> start() async => const GeoPoint(6.137, 1.212);

  @override
  void chosen(DeliveryPlace place, PlaceWay way) =>
      calls.add('chosen:${way.name}');
}
