import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:geolocator/geolocator.dart';
import 'package:meta/meta.dart';

/// Position ponctuelle (jamais conservée).
@immutable
class GeoPoint {
  const new(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

/// Position actuelle. `Ok(null)` : service de position éteint ;
/// `Err(ForbiddenFailure)` : refusée ; autre `Err` : introuvable.
abstract interface class LocationProvider {
  /// [ask] faux : ne demande jamais l'autorisation (geste de l'app, pas de la
  /// personne) ; sans accord déjà donné, la réponse est un refus.
  Future<Result<GeoPoint?>> current({bool ask = true});
}

/// Implémentation `geolocator` : point exact (spec 117), délais courts,
/// dernière position connue si rien ne répond.
class PluginLocationProvider implements LocationProvider {
  const new();

  @override
  Future<Result<GeoPoint?>> current({bool ask = true}) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return const Err(ForbiddenFailure('position refusée'));
      }
      if (!await Geolocator.isLocationServiceEnabled()) return const Ok(null);
      final position = await _position();
      return Ok(GeoPoint(position.latitude, position.longitude));
    } on Object catch (error) {
      return Err(
        UnknownFailure('position indisponible : ${error.runtimeType}'),
      );
    }
  }

  Future<Position> _position() async {
    // Le GPS d'abord : une précision moyenne se passe de lui et ne trouve rien
    // sans réseau de position. Puis le réseau, puis le dernier point connu.
    for (final (accuracy, seconds) in [
      (LocationAccuracy.high, 12),
      (LocationAccuracy.medium, 6),
    ]) {
      try {
        return await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: accuracy,
            timeLimit: Duration(seconds: seconds),
          ),
        );
      } on TimeoutException {
        continue;
      }
    }
    return await Geolocator.getLastKnownPosition() ??
        (throw TimeoutException('aucune position'));
  }
}
