import 'package:dym_core/dym_core.dart';
import 'package:dym_models/src/cart/slot_models.dart';
import 'package:dym_models/src/json.dart';
import 'package:dym_models/src/reference/reference_models.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'cart_models.g.dart';
part 'purchase_models.dart';

/// Livraison par DYM ou retrait sur place.
@JsonEnum(fieldRename: FieldRename.snake)
enum Fulfillment { delivery, pickup }

/// Problème d'une ligne. Les deux premiers bloquent la commande.
@JsonEnum(fieldRename: FieldRename.snake)
enum CartLineIssue { unavailable, stock, priceChanged, unknown }

/// Problème d'une boutique : tous bloquent la commande.
@JsonEnum(fieldRename: FieldRename.snake)
enum CartStoreIssue {
  suspended,
  closed,
  notDelivered,
  pickupUnavailable,
  paymentNotAccepted,
  unknown,
}

/// Ligne du panier, au prix courant calculé par la base.
@immutable
@JsonSerializable()
class CartLine {
  const new({
    required this.variantId,
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPriceMinor,
    required this.amountMinor,
    this.variantLabel,
    this.unitLabel,
    this.photoKey,
    this.stockQuantity,
    this.issues = const [],
    this.listPriceMinor,
    this.priceSource,
  });

  factory fromJson(Map<String, dynamic> json) => _$CartLineFromJson(json);

  final String variantId;
  final String productId;
  final String name;
  final String? variantLabel;
  @NullableLocalizedTextConverter()
  final LocalizedText? unitLabel;
  final String? photoKey;
  final int quantity;
  @JsonKey(fromJson: minorFromJson)
  final int unitPriceMinor;
  @JsonKey(fromJson: minorFromJson)
  final int amountMinor;

  /// Stock suivi (nul : non suivi).
  final int? stockQuantity;
  @JsonKey(unknownEnumValue: CartLineIssue.unknown)
  final List<CartLineIssue> issues;

  bool get blocking =>
      issues.contains(CartLineIssue.unavailable) ||
      issues.contains(CartLineIssue.stock);

  /// Prix du jour, quand la ligne porte un prix marchandé (spec 050).
  @JsonKey(fromJson: nullableMinorFromJson)
  final int? listPriceMinor;

  /// Source du prix réduit : `haggle` (marché conclu, spec 050) ou `group`
  /// (achat groupé débloqué, spec 051) ; nulle sinon.
  final String? priceSource;

  bool get haggled =>
      (listPriceMinor ?? 0) > unitPriceMinor && priceSource != 'group';

  /// Prix de groupe appliqué (spec 051).
  bool get groupPriced =>
      (listPriceMinor ?? 0) > unitPriceMinor && priceSource == 'group';
}

/// Sous-panier d'une boutique.
@immutable
@JsonSerializable()
class CartStoreGroup {
  const new({
    required this.id,
    required this.name,
    required this.zoneName,
    required this.fulfillment,
    required this.subtotalMinor,
    required this.deliveryFeeMinor,
    required this.lines,
    this.origin,
    this.offersPickup = false,
    this.isOpen = true,
    this.prepTimeMinutes = 0,
    this.issues = const [],
    this.distanceM,
    this.longDistance = false,
  });

  factory fromJson(Map<String, dynamic> json) => _$CartStoreGroupFromJson(json);

  /// Distance de la boutique à la porte, en mètres (spec 096).
  final int? distanceM;

  /// Au-delà du rayon de la boutique : livraison à confirmer par elle.
  final bool longDistance;

  final String id;
  final String name;
  final String? origin;
  final String zoneName;
  final Fulfillment fulfillment;
  final bool offersPickup;
  final bool isOpen;
  final int prepTimeMinutes;
  @JsonKey(unknownEnumValue: CartStoreIssue.unknown)
  final List<CartStoreIssue> issues;
  @JsonKey(fromJson: minorFromJson)
  final int subtotalMinor;
  @JsonKey(fromJson: minorFromJson)
  final int deliveryFeeMinor;
  final List<CartLine> lines;

  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);

  bool get blocking => issues.isNotEmpty || lines.any((l) => l.blocking);
}

/// Panier tel que calculé par la base (`my_cart`) : les montants ne sont
/// jamais recalculés dans l'app.
@immutable
@JsonSerializable()
class CartView {
  const new({
    this.countryCode,
    this.currencyCode,
    this.currency,
    this.stores = const [],
    this.paymentMethods = const [],
    this.paymentMethodId,
    this.itemCount = 0,
    this.pickupCount = 0,
    this.deliveryMinutes = 0,
    this.subtotalMinor = 0,
    this.deliveryFeeMinor = 0,
    this.totalMinor = 0,
    this.freeThresholdMinor,
    this.remainingForFreeMinor,
    this.blocking = false,
    this.addressId,
    this.zoneId,
  });

  factory fromJson(Map<String, dynamic> json) => _$CartViewFromJson(json);

  static const empty = CartView();

  final String? countryCode;
  final String? currencyCode;

  /// Devise du référentiel (décimales et symbole).
  final CurrencyInfo? currency;
  final List<CartStoreGroup> stores;

  /// Moyens actifs du pays acceptés par toutes les boutiques du panier.
  final List<PaymentMethod> paymentMethods;
  final String? paymentMethodId;
  final int itemCount;

  /// Ramassages : boutiques livrées.
  final int pickupCount;
  final int deliveryMinutes;
  @JsonKey(fromJson: minorFromJson)
  final int subtotalMinor;
  @JsonKey(fromJson: minorFromJson)
  final int deliveryFeeMinor;
  @JsonKey(fromJson: minorFromJson)
  final int totalMinor;
  @JsonKey(fromJson: nullableMinorFromJson)
  final int? freeThresholdMinor;
  @JsonKey(fromJson: nullableMinorFromJson)
  final int? remainingForFreeMinor;
  final bool blocking;

  /// Adresse retenue pour le devis (choisie, sinon par défaut).
  final String? addressId;
  final String? zoneId;

  bool get isEmpty => stores.isEmpty;
  int get storeCount => stores.length;
  bool get hasDelivery =>
      stores.any((s) => s.fulfillment == Fulfillment.delivery);

  PaymentMethod? get paymentMethod =>
      paymentMethods.where((m) => m.id == paymentMethodId).firstOrNull;

  /// Modes choisis, pour relire le devis ou commander.
  Map<String, Fulfillment> get modes => {
    for (final s in stores) s.id: s.fulfillment,
  };
}

/// Nom d'une adresse.
@JsonEnum(fieldRename: FieldRename.snake)
enum AddressKind { home, work, other }

/// Adresse de livraison d'une cliente (privée).
@immutable
@JsonSerializable()
class CustomerAddress {
  const new({
    required this.id,
    required this.kind,
    required this.zoneId,
    required this.zoneName,
    required this.cityName,
    required this.landmark,
    required this.phone,
    this.label,
    this.countryCode,
    this.latitude,
    this.longitude,
    this.isDefault = false,
    this.recipientName,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$CustomerAddressFromJson(json);

  final String id;
  final AddressKind kind;
  final String? label;
  final String zoneId;
  final String zoneName;
  final String cityName;
  final String? countryCode;
  final String landmark;
  final String phone;
  final double? latitude;
  final double? longitude;

  /// Personne qui reçoit quand ce n'est pas la cliente (spec 117) ; [phone]
  /// est alors le sien.
  final String? recipientName;
  final bool isDefault;

  bool get hasPosition => latitude != null && longitude != null;
}

/// Adresse à enregistrer (`save_address`) ; l'identifiant vient de l'app.
@immutable
class AddressInput {
  const new({
    required this.id,
    required this.kind,
    required this.zoneId,
    required this.landmark,
    required this.phone,
    this.label,
    this.latitude,
    this.longitude,
    this.isDefault = false,
    this.recipientName,
  });

  final String id;
  final AddressKind kind;
  final String? label;
  final String zoneId;
  final String landmark;
  final String phone;
  final double? latitude;
  final double? longitude;

  /// Personne qui reçoit, quand ce n'est pas la cliente (spec 117).
  final String? recipientName;
  final bool isDefault;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'label': label,
    'zone_id': zoneId,
    'landmark': landmark,
    'phone': phone,
    'latitude': latitude,
    'longitude': longitude,
    'is_default': isDefault,
    'recipient_name': ?recipientName,
  };
}
