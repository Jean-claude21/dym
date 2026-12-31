part of 'discovery_models.dart';

/// Quartier proposé à partir d'une position.
@immutable
@JsonSerializable()
class ZoneMatch {
  const new({
    required this.zoneId,
    required this.zoneName,
    required this.cityId,
    required this.cityName,
    required this.countryCode,
    required this.distanceM,
    this.covered = true,
    this.storeCount,
  });

  factory fromJson(Map<String, dynamic> json) => _$ZoneMatchFromJson(json);

  /// Boutiques qui livrent ce point (`place_preview`, spec 117).
  final int? storeCount;

  final String zoneId;
  final String zoneName;
  final String cityId;
  final String cityName;
  final String countryCode;
  final int distanceM;

  /// La position tient dans le rayon de service de la ville (spec 065) :
  /// sinon, le quartier n'est qu'une indication, jamais choisi d'office.
  @JsonKey(defaultValue: true)
  final bool covered;

  /// Distance arrondie au kilomètre (événement « hors zone », sans position).
  int get distanceKm => (distanceM / 1000).round();
}

/// Lieu connu trouvé par son nom (`search_places`, spec 117) : la carte s'y
/// ouvre.
@immutable
class KnownPlace {
  const new({
    required this.name,
    required this.cityName,
    required this.latitude,
    required this.longitude,
  });

  factory fromJson(Map<String, dynamic> json) => KnownPlace(
    name: json['name']! as String,
    cityName: json['city_name']! as String,
    latitude: (json['latitude']! as num).toDouble(),
    longitude: (json['longitude']! as num).toDouble(),
  );

  final String name;
  final String cityName;
  final double latitude;
  final double longitude;
}

/// Boutique du panier qui ne livre pas un nouveau lieu (`cart_unserved`).
@immutable
class UnservedStore {
  const new({required this.id, required this.name, this.itemCount = 0});

  factory fromJson(Map<String, dynamic> json) => UnservedStore(
    id: json['id']! as String,
    name: json['name']! as String,
    itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String name;
  final int itemCount;
}

/// Lieu changé (spec 110) : pays, et panier d'un autre pays à garder ou vider.
@immutable
class PlaceChange {
  const new({
    required this.countryCode,
    this.countryChanged = false,
    this.cartCountry,
    this.cartItems = 0,
  });

  factory fromJson(Map<String, dynamic> json) => PlaceChange(
    countryCode: json['country_code']! as String,
    countryChanged: json['country_changed'] as bool? ?? false,
    cartCountry: json['cart_country'] as String?,
    cartItems: (json['cart_items'] as num?)?.toInt() ?? 0,
  );

  final String countryCode;
  final bool countryChanged;
  final String? cartCountry;
  final int cartItems;

  /// Panier rempli dans un autre pays que le nouveau lieu.
  bool get cartElsewhere =>
      cartItems > 0 && cartCountry != null && cartCountry != countryCode;
}
