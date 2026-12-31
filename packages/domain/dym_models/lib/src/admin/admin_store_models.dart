part of 'admin_models.dart';

// ------------------------------------------------------------------ boutiques

/// Statut d'une boutique.
@JsonEnum(fieldRename: FieldRename.snake)
enum AdminStoreStatus {
  active,
  draft,
  suspended,
  unknown;

  String get code => name;
}

/// Ligne de la liste des boutiques (écran 55).
@immutable
@JsonSerializable()
class AdminStoreRow {
  const new({
    required this.id,
    required this.name,
    required this.status,
    required this.createdAt,
    this.isOpen = false,
    this.origin,
    this.originLabel,
    this.ownerFirstName,
    this.zoneName,
    this.cityName,
    this.countryCode,
    this.publishedAt,
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminStoreRowFromJson(json);

  final String id;
  final String name;
  @JsonKey(unknownEnumValue: AdminStoreStatus.unknown)
  final AdminStoreStatus status;
  final bool isOpen;
  final String? origin;

  /// Libellé de l'origine (référentiel).
  @NullableLocalizedTextConverter()
  final LocalizedText? originLabel;
  final String? ownerFirstName;
  final String? zoneName;
  final String? cityName;
  final String? countryCode;
  final DateTime createdAt;
  final DateTime? publishedAt;
}

/// Page de la liste des boutiques.
@immutable
@JsonSerializable()
class AdminStorePage {
  const new({required this.counts, required this.stores});

  factory fromJson(Map<String, dynamic> json) => _$AdminStorePageFromJson(json);

  final Map<String, int> counts;
  final List<AdminStoreRow> stores;

  int count(AdminStoreStatus s) => counts[s.code] ?? 0;
}

/// Profil d'une boutique (écran 55).
@immutable
@JsonSerializable()
class AdminStore {
  const new({
    required this.row,
    this.description,
    this.zoneId,
    this.currencyCode,
    this.prepTimeMinutes = 30,
    this.offersPickup = false,
    this.orders7d = 0,
    this.sales7dMinor = 0,
    this.publishedProducts = 0,
    this.openDisputes = 0,
    this.audit = const [],
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminStoreFromJson(json);

  @JsonKey(readValue: _self)
  final AdminStoreRow row;
  final String? description;
  final String? zoneId;
  final String? currencyCode;
  final int prepTimeMinutes;
  final bool offersPickup;
  @JsonKey(name: 'orders_7d')
  final int orders7d;
  @JsonKey(name: 'sales_7d_minor', fromJson: minorFromJson)
  final int sales7dMinor;
  final int publishedProducts;
  final int openDisputes;
  final List<AdminAuditEntry> audit;

  String get id => row.id;
}

/// Ligne de la liste des clientes.
@immutable
@JsonSerializable()
class AdminClientRow {
  const new({
    required this.id,
    required this.firstName,
    required this.createdAt,
    this.orders = 0,
  });

  factory fromJson(Map<String, dynamic> json) => _$AdminClientRowFromJson(json);

  final String id;
  final String firstName;
  final DateTime createdAt;
  final int orders;
}

/// Adresse d'une cliente (vue équipe).
@immutable
@JsonSerializable()
class AdminClientAddress {
  const new({
    required this.kind,
    required this.zoneName,
    required this.landmark,
    this.label,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminClientAddressFromJson(json);

  final String kind;
  final String? label;
  final String zoneName;
  final String landmark;
}

/// Profil d'une cliente (écran 68).
@immutable
class AdminClient {
  const new({
    required this.id,
    required this.firstName,
    required this.createdAt,
    this.email,
    this.countryCode,
    this.zoneName,
    this.cityName,
    this.orders = const [],
    this.spent = const [],
    this.orderCount = 0,
    this.disputeCount = 0,
    this.ticketCount = 0,
    this.addresses = const [],
    this.reviews = const [],
  });

  factory fromJson(Map<String, dynamic> json) => AdminClient(
    id: json['id'] as String,
    firstName: json['first_name'] as String,
    email: json['email'] as String?,
    countryCode: json['country_code'] as String?,
    zoneName: json['zone_name'] as String?,
    cityName: json['city_name'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    orders: [
      for (final o in json['orders'] as List? ?? const [])
        AdminOrderRow.fromJson(o as Map<String, dynamic>),
    ],
    spent: [
      for (final s in json['spent'] as List? ?? const [])
        CurrencyAmount.fromJson(s as Map<String, dynamic>),
    ],
    orderCount: (json['order_count'] as num?)?.toInt() ?? 0,
    disputeCount: (json['dispute_count'] as num?)?.toInt() ?? 0,
    ticketCount: (json['ticket_count'] as num?)?.toInt() ?? 0,
    addresses: [
      for (final a in json['addresses'] as List? ?? const [])
        AdminClientAddress.fromJson(a as Map<String, dynamic>),
    ],
    reviews: [
      for (final r in json['reviews'] as List? ?? const [])
        AdminClientReview(
          storeName: (r as Map)['store_name'] as String? ?? '',
          rating: (r['rating'] as num).toInt(),
          comment: r['comment'] as String?,
        ),
    ],
  );

  final String id;
  final String firstName;
  final String? email;
  final String? countryCode;
  final String? zoneName;
  final String? cityName;
  final DateTime createdAt;
  final List<AdminOrderRow> orders;
  final List<CurrencyAmount> spent;
  final int orderCount;
  final int disputeCount;
  final int ticketCount;
  final List<AdminClientAddress> addresses;
  final List<AdminClientReview> reviews;
}

/// Avis laissé par une cliente (vue équipe).
@immutable
class AdminClientReview {
  const new({required this.storeName, required this.rating, this.comment});

  final String storeName;
  final int rating;
  final String? comment;
}

/// Produit vu par l'équipe (vue de l'app d'une vendeuse).
@immutable
@JsonSerializable()
class AdminVendorProduct {
  const new({
    required this.id,
    required this.name,
    required this.status,
    this.priceMinor,
    this.isAvailable = true,
    this.stock,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$AdminVendorProductFromJson(json);

  final String id;
  final String name;
  final String status;
  @JsonKey(fromJson: nullableMinorFromJson)
  final int? priceMinor;
  final bool isAvailable;
  final int? stock;
}

/// Vue de l'app d'une vendeuse (A-VEN-07), en lecture.
@immutable
class AdminVendorView {
  const new({
    required this.store,
    this.products = const [],
    this.recentOrders = const [],
    this.rating,
    this.reviewCount = 0,
  });

  factory fromJson(Map<String, dynamic> json) => AdminVendorView(
    store: AdminStore.fromJson(json),
    products: [
      for (final p in json['products'] as List? ?? const [])
        AdminVendorProduct.fromJson(p as Map<String, dynamic>),
    ],
    recentOrders: [
      for (final o in json['recent_orders'] as List? ?? const [])
        AdminOrderRow.fromJson(o as Map<String, dynamic>),
    ],
    rating: ((json['rating'] as Map?)?['rating'] as num?)?.toDouble(),
    reviewCount:
        ((json['rating'] as Map?)?['review_count'] as num?)?.toInt() ?? 0,
  );

  final AdminStore store;
  final List<AdminVendorProduct> products;
  final List<AdminOrderRow> recentOrders;
  final double? rating;
  final int reviewCount;
}
