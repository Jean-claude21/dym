import 'dart:convert';

import 'package:dym_platform/src/location_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Lieu où l'on livre (spec 117) : un point sur la carte, et le quartier le
/// plus proche pour le nommer. Gardé sur l'appareil seulement.
@immutable
class DeliveryPlace {
  const new({
    required this.zoneId,
    required this.countryCode,
    this.latitude,
    this.longitude,
    this.name,
    this.city,
    this.covered = true,
    this.storeCount,
    this.owner,
  });

  final String zoneId;
  final String countryCode;

  /// Point choisi ; nul pour un lieu enregistré avant la spec 117 : le centre
  /// du quartier sert alors de repère.
  final double? latitude;
  final double? longitude;

  /// Nom affiché : le quartier, ou la ville quand il est trop loin.
  final String? name;
  final String? city;

  /// Faux : le point est loin de toute ville servie ; [city] n'est que la
  /// plus proche.
  final bool covered;

  /// Boutiques qui livrent ce point (au moment du choix).
  final int? storeCount;

  /// Compte qui a choisi ce lieu ; nul : visite sans compte.
  final String? owner;

  GeoPoint? get point => switch ((latitude, longitude)) {
    (final lat?, final lng?) => GeoPoint(lat, lng),
    _ => null,
  };

  /// « Tokoin, Lomé » ; la ville seule n'est pas répétée.
  String? get label => switch ((name, city)) {
    (final n?, final c?) when n != c => '$n, $c',
    (final n, final c) => n ?? c,
  };

  DeliveryPlace ownedBy(String? userId) => DeliveryPlace(
    zoneId: zoneId,
    countryCode: countryCode,
    latitude: latitude,
    longitude: longitude,
    name: name,
    city: city,
    covered: covered,
    storeCount: storeCount,
    owner: userId,
  );

  @override
  bool operator ==(Object other) =>
      other is DeliveryPlace &&
      other.zoneId == zoneId &&
      other.countryCode == countryCode &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.name == name &&
      other.covered == covered &&
      other.owner == owner;

  @override
  int get hashCode => Object.hash(
    zoneId,
    countryCode,
    latitude,
    longitude,
    name,
    covered,
    owner,
  );
}

/// Lieu choisi, écouté par l'app ; nul : aucun lieu choisi sur ce téléphone.
class DeliveryPlaceStore extends ValueNotifier<DeliveryPlace?> {
  new({FlutterSecureStorage? storage, this.persist = true})
    : _storage = storage ?? const FlutterSecureStorage(),
      super(null);

  /// Faux en test : rien n'est écrit sur l'appareil.
  final bool persist;
  final FlutterSecureStorage _storage;

  static const _key = 'dym.visitor.place';

  /// Relit le lieu enregistré (au démarrage) ; illisible : rien.
  Future<DeliveryPlace?> load() async {
    if (!persist) return value;
    try {
      final raw = await _storage.read(key: _key);
      if (raw != null) value = decode(raw);
    } on Object {
      // Stockage indisponible : le lieu sera rechoisi.
    }
    return value;
  }

  /// Retient le lieu choisi.
  Future<void> save(DeliveryPlace place) async {
    value = place;
    if (!persist) return;
    try {
      await _storage.write(key: _key, value: encode(place));
    } on Object {
      // Gardé en mémoire pour la session.
    }
  }

  @visibleForTesting
  static String encode(DeliveryPlace p) => jsonEncode({
    'zone': p.zoneId,
    'country': p.countryCode,
    'lat': ?p.latitude,
    'lng': ?p.longitude,
    'name': ?p.name,
    'city': ?p.city,
    'covered': p.covered,
    'owner': ?p.owner,
  });

  /// Ancien format « quartier|pays » (spec 093) accepté.
  @visibleForTesting
  static DeliveryPlace? decode(String raw) {
    if (!raw.startsWith('{')) {
      final parts = raw.split('|');
      return parts.length == 2
          ? DeliveryPlace(zoneId: parts[0], countryCode: parts[1])
          : null;
    }
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return DeliveryPlace(
      zoneId: json['zone'] as String,
      countryCode: json['country'] as String,
      latitude: (json['lat'] as num?)?.toDouble(),
      longitude: (json['lng'] as num?)?.toDouble(),
      name: json['name'] as String?,
      city: json['city'] as String?,
      covered: json['covered'] as bool? ?? true,
      owner: json['owner'] as String?,
    );
  }
}
