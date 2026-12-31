part of 'admin_models.dart';

// ------------------------------------------------------------------ réglages

/// Pays et ce qui lui manque pour être activé (écran 56).
@immutable
@JsonSerializable()
class AdminCountry {
  const new({
    required this.code,
    required this.name,
    required this.currencyCode,
    required this.dialCode,
    required this.timezone,
    required this.isActive,
    this.missing = const [],
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminCountryFromJson(json);

  final String code;
  @LocalizedTextConverter()
  final LocalizedText name;
  final String currencyCode;
  final String dialCode;
  final String timezone;
  final bool isActive;

  /// `zones`, `payment_methods`, `delivery_fees`.
  final List<String> missing;

  bool get ready => missing.isEmpty;
}

/// Quartier (saisi par l'équipe).
@immutable
@JsonSerializable()
class AdminZone {
  const new({
    required this.id,
    required this.name,
    required this.isActive,
    this.latitude,
    this.longitude,
    this.storeCount = 0,
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminZoneFromJson(json);

  final String id;
  final String name;
  final bool isActive;
  final double? latitude;
  final double? longitude;
  final int storeCount;
}

/// Ville et ses quartiers.
@immutable
@JsonSerializable()
class AdminCity {
  const new({
    required this.id,
    required this.name,
    required this.isActive,
    this.deliveryMinutes = 30,
    this.serviceRadiusM = 15000,
    this.zones = const [],
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminCityFromJson(json);

  final String id;
  final String name;
  final bool isActive;
  final int deliveryMinutes;

  /// Distance maximale à un quartier pour être desservi (spec 065).
  final int serviceRadiusM;
  final List<AdminZone> zones;
}

/// Livraisons sur une période (spec 066) : livreurs, courses sans livreur,
/// délai de prise, relances, refus automatiques, alertes « prête ».
@immutable
@JsonSerializable()
class AdminDispatch {
  const new({
    this.couriersActive = 0,
    this.couriersOnline = 0,
    this.waiting = 0,
    this.medianAcceptMinutes,
    this.relaunches = 0,
    this.widened = 0,
    this.autoRefused = 0,
    this.readyAlerts = 0,
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminDispatchFromJson(json);

  final int couriersActive;
  final int couriersOnline;
  final int waiting;
  final int? medianAcceptMinutes;
  final int relaunches;
  final int widened;
  final int autoRefused;
  final int readyAlerts;
}

/// Boutiques actives d'une origine (marché, maison, boutique, supermarché…).
@immutable
@JsonSerializable()
class AdminOriginCount {
  const new({required this.code, required this.label, this.stores = 0});

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminOriginCountFromJson(json);

  final String code;
  @LocalizedTextConverter()
  final LocalizedText label;
  final int stores;
}

/// Positions hors zone sur une période, par pays le plus proche (spec 065).
@immutable
@JsonSerializable()
class AdminCoverage {
  const new({required this.total, this.countries = const []});

  factory fromJson(Map<String, dynamic> json) => _$AdminCoverageFromJson(json);

  final int total;
  final List<AdminCoverageCountry> countries;
}

/// Positions hors zone d'un pays et distance médiane au quartier desservi.
@immutable
@JsonSerializable()
class AdminCoverageCountry {
  const new({required this.countryCode, required this.misses, this.medianKm});

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminCoverageCountryFromJson(json);

  final String countryCode;
  final int misses;
  final int? medianKm;
}

/// Fournisseur de paiement.
@immutable
@JsonSerializable()
class AdminPaymentProvider {
  const new({
    required this.code,
    required this.label,
    required this.kind,
    required this.isActive,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminPaymentProviderFromJson(json);

  final String code;
  @LocalizedTextConverter()
  final LocalizedText label;
  final String kind;
  final bool isActive;
}

/// Moyen de paiement d'un pays.
@immutable
@JsonSerializable()
class AdminPaymentMethod {
  const new({
    required this.id,
    required this.countryCode,
    required this.providerCode,
    required this.label,
    required this.isActive,
    this.operatorCode,
    this.sort = 0,
    this.providerActive = true,
    this.kind,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminPaymentMethodFromJson(json);

  final String id;
  final String countryCode;
  final String providerCode;
  final String? operatorCode;
  @LocalizedTextConverter()
  final LocalizedText label;
  final int sort;
  final bool isActive;
  final bool providerActive;
  final String? kind;
}

/// Moyens d'un pays et fournisseurs disponibles.
@immutable
@JsonSerializable()
class AdminPaymentSettings {
  const new({required this.methods, required this.providers});

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminPaymentSettingsFromJson(json);

  final List<AdminPaymentMethod> methods;
  final List<AdminPaymentProvider> providers;
}

/// Commission en vigueur (pays, ou catégorie).
@immutable
@JsonSerializable()
class AdminCommission {
  const new({
    required this.id,
    required this.rateBps,
    this.categoryId,
    this.categoryLabel,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminCommissionFromJson(json);

  final String id;
  final String? categoryId;
  @NullableLocalizedTextConverter()
  final LocalizedText? categoryLabel;
  final int rateBps;
}

/// Frais de livraison par défaut en vigueur (pays, ou ville).
@immutable
@JsonSerializable()
class AdminDeliveryFee {
  const new({
    required this.id,
    required this.baseFeeMinor,
    required this.extraPickupFeeMinor,
    this.cityId,
    this.cityName,
    this.freeThresholdMinor,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminDeliveryFeeFromJson(json);

  final String id;
  final String? cityId;
  final String? cityName;
  @JsonKey(fromJson: minorFromJson)
  final int baseFeeMinor;
  @JsonKey(fromJson: minorFromJson)
  final int extraPickupFeeMinor;
  @JsonKey(fromJson: nullableMinorFromJson)
  final int? freeThresholdMinor;
}

/// Commission et frais d'un pays.
@immutable
@JsonSerializable()
class AdminPricing {
  const new({
    required this.currencyCode,
    this.commissions = const [],
    this.deliveryFees = const [],
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminPricingFromJson(json);

  final String currencyCode;
  final List<AdminCommission> commissions;
  final List<AdminDeliveryFee> deliveryFees;
}

/// Catégorie générale.
@immutable
@JsonSerializable()
class AdminCategory {
  const new({
    required this.id,
    required this.slug,
    required this.label,
    required this.isActive,
    this.parentId,
    this.icon,
    this.sort = 0,
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminCategoryFromJson(json);

  final String id;
  final String? parentId;
  final String slug;
  @LocalizedTextConverter()
  final LocalizedText label;
  final String? icon;
  final int sort;
  final bool isActive;
}

/// Feature flag (pays nul : tous les pays).
@immutable
@JsonSerializable()
class AdminFeatureFlag {
  const new({
    required this.id,
    required this.key,
    required this.isEnabled,
    required this.description,
    this.countryCode,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminFeatureFlagFromJson(json);

  final String id;
  final String key;
  final String? countryCode;
  final bool isEnabled;
  final String description;
}

/// Poids de classement d'un pays (nul : défaut), réglés par l'équipe.
@immutable
class RankingRule {
  const new({required this.weights, this.countryCode});

  factory fromJson(Map<String, dynamic> json) => RankingRule(
    countryCode: json['country_code'] as String?,
    weights: {for (final key in keys) key: (json[key] as num?)?.toInt() ?? 0},
  );

  /// Clés des poids, dans l'ordre d'affichage.
  static const keys = [
    'weight_text',
    'weight_same_store',
    'weight_open',
    'weight_rating',
    'weight_price',
    'weight_same_zone',
  ];

  final String? countryCode;
  final Map<String, int> weights;
}

/// Nom local et ses équivalents (« gboma » → épinard, feuille).
@immutable
class SearchSynonym {
  const new({
    required this.id,
    required this.term,
    required this.synonyms,
    this.countryCode,
  });

  factory fromJson(Map<String, dynamic> json) => SearchSynonym(
    id: json['id']! as String,
    countryCode: json['country_code'] as String?,
    term: json['term']! as String,
    synonyms: [for (final s in json['synonyms'] as List? ?? const []) '$s'],
  );

  final String id;
  final String? countryCode;
  final String term;
  final List<String> synonyms;
}

/// Réglages de la recherche (`public.admin_search_settings`).
@immutable
class AdminSearchSettings {
  const new({this.rules = const [], this.synonyms = const []});

  factory fromJson(Map<String, dynamic> json) => AdminSearchSettings(
    rules: [
      for (final r
          in (json['rules'] as List? ?? const []).cast<Map<String, dynamic>>())
        RankingRule.fromJson(r),
    ],
    synonyms: [
      for (final s
          in (json['synonyms'] as List? ?? const [])
              .cast<Map<String, dynamic>>())
        SearchSynonym.fromJson(s),
    ],
  );

  final List<RankingRule> rules;
  final List<SearchSynonym> synonyms;

  /// Poids effectifs d'un pays : les siens, sinon ceux par défaut.
  RankingRule ruleFor(String? country) =>
      rules.where((r) => r.countryCode == country).firstOrNull ??
      rules.where((r) => r.countryCode == null).firstOrNull ??
      const RankingRule(weights: {});
}
