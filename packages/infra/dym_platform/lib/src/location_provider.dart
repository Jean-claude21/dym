import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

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

/// Notification affichée tant que la position est suivie en continu.
@immutable
class LocationNotice {
  const new({required this.title, required this.text, required this.channel});

  final String title;
  final String text;

  /// Nom du canal dans les réglages du téléphone.
  final String channel;
}

/// Position suivie en continu (course du livreur) : le GPS reste allumé d'un
/// bout à l'autre au lieu d'être rallumé à chaque envoi.
abstract interface class LocationWatcher {
  /// Suite de points, app au second plan comprise. Se termine par une erreur si
  /// la position est refusée ou éteinte.
  Stream<GeoPoint> watch({required LocationNotice notice});
}

/// Implémentation `geolocator` : point exact (spec 117), délais courts,
/// dernière position connue si rien ne répond.
class PluginLocationProvider implements LocationProvider, LocationWatcher {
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

  @override
  Stream<GeoPoint> watch({required LocationNotice notice}) async* {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.always &&
        permission != LocationPermission.whileInUse) {
      throw const PermissionDeniedException('position refusée');
    }
    yield* Geolocator.getPositionStream(
      locationSettings: !kIsWeb && defaultTargetPlatform == .android
          ? AndroidSettings(
              intervalDuration: const Duration(seconds: 10),
              // Service visible : Android laisse la position active quand le
              // livreur ouvre son app de cartes ou éteint l'écran.
              foregroundNotificationConfig: ForegroundNotificationConfig(
                notificationTitle: notice.title,
                notificationText: notice.text,
                notificationChannelName: notice.channel,
                enableWakeLock: true,
                setOngoing: true,
              ),
            )
          : const LocationSettings(),
    ).map((p) => GeoPoint(p.latitude, p.longitude));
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
