part of 'cart_models.dart';

/// Adresse copiée dans un achat.
@immutable
@JsonSerializable()
class PurchaseAddress {
  const new({
    required this.kind,
    required this.zoneName,
    required this.cityName,
    required this.landmark,
    this.label,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$PurchaseAddressFromJson(json);

  final AddressKind kind;
  final String? label;
  final String zoneName;
  final String cityName;
  final String landmark;
}

/// Boutique d'une commande.
@immutable
@JsonSerializable()
class OrderStoreRef {
  const new({
    required this.id,
    required this.name,
    this.origin,
    this.zoneName,
    this.portraitKey,
  });

  factory fromJson(Map<String, dynamic> json) => _$OrderStoreRefFromJson(json);

  final String id;
  final String name;
  final String? origin;
  final String? zoneName;

  /// Portrait de la vendeuse (spec 113) ; nul : illustration de l'origine.
  final String? portraitKey;
}

/// Ligne figée d'une commande.
@immutable
@JsonSerializable()
class OrderLine {
  const new({
    required this.productId,
    required this.variantId,
    required this.name,
    required this.unitPriceMinor,
    required this.quantity,
    required this.amountMinor,
    this.variantLabel,
    this.unitLabel,
    this.photoKey,
  });

  factory fromJson(Map<String, dynamic> json) => _$OrderLineFromJson(json);

  final String productId;
  final String variantId;
  final String name;

  /// Photo du produit aujourd'hui (0105) ; nulle : pas de photo.
  final String? photoKey;
  final String? variantLabel;
  @NullableLocalizedTextConverter()
  final LocalizedText? unitLabel;
  @JsonKey(fromJson: minorFromJson)
  final int unitPriceMinor;
  final int quantity;
  @JsonKey(fromJson: minorFromJson)
  final int amountMinor;
}

/// État de paiement d'un achat, décidé par la base.
@JsonEnum(fieldRename: FieldRename.snake)
enum PaymentStatus { cashOnDelivery, awaitingPayment, paid, failed, unknown }

/// État d'une tentative de paiement.
@JsonEnum(fieldRename: FieldRename.snake)
enum PaymentAttemptStatus { pending, succeeded, failed, cancelled, unknown }

/// Tentative de paiement courante d'un achat (moyen en ligne).
@immutable
@JsonSerializable()
class PurchasePayment {
  const new({
    required this.id,
    required this.status,
    required this.providerCode,
    required this.amountMinor,
    required this.reference,
    this.checkoutUrl,
    this.completedAt,
  });

  factory fromJson(Map<String, dynamic> json) =>
      _$PurchasePaymentFromJson(json);

  final String id;
  @JsonKey(unknownEnumValue: PaymentAttemptStatus.unknown)
  final PaymentAttemptStatus status;
  final String providerCode;

  /// Page de paiement du fournisseur (nulle tant qu'elle n'est pas créée).
  final String? checkoutUrl;
  @JsonKey(fromJson: minorFromJson)
  final int amountMinor;

  /// Référence courte (PA-XXXXXX).
  final String reference;
  final DateTime? completedAt;
}

/// Commande d'une boutique dans un achat.
@immutable
@JsonSerializable()
class PurchaseOrder {
  const new({
    required this.id,
    required this.status,
    required this.fulfillment,
    required this.store,
    required this.subtotalMinor,
    required this.deliveryFeeMinor,
    required this.totalMinor,
    this.itemCount = 0,
    this.items = const [],
    this.scheduledStart,
    this.scheduledEnd,
    this.etaAt,
  });

  factory fromJson(Map<String, dynamic> json) => _$PurchaseOrderFromJson(json);

  final String id;

  /// `pending` : en attente d'acceptation (la suite : order-lifecycle).
  final String status;
  final Fulfillment fulfillment;
  final OrderStoreRef store;
  @JsonKey(fromJson: minorFromJson)
  final int subtotalMinor;
  @JsonKey(fromJson: minorFromJson)
  final int deliveryFeeMinor;
  @JsonKey(fromJson: minorFromJson)
  final int totalMinor;
  final int itemCount;
  final List<OrderLine> items;

  /// Créneau choisi (spec 033), rappelé à la confirmation (spec 056) ;
  /// nul : dès que possible.
  final DateTime? scheduledStart;
  final DateTime? scheduledEnd;

  /// Heure estimée par la base dès l'envoi (préparation, puis trajet).
  final DateTime? etaAt;
}

/// Achat : une commande par boutique, un paiement.
@immutable
@JsonSerializable()
class Purchase {
  const new({
    required this.id,
    required this.createdAt,
    required this.currencyCode,
    required this.paymentMethod,
    required this.subtotalMinor,
    required this.deliveryFeeMinor,
    required this.totalMinor,
    required this.orders,
    this.countryCode,
    this.address,
    this.substitutionAllowed = true,
    this.paymentStatus = PaymentStatus.cashOnDelivery,
    this.payment,
  });

  factory fromJson(Map<String, dynamic> json) => _$PurchaseFromJson(json);

  final String id;
  final DateTime createdAt;
  final String? countryCode;
  final String currencyCode;
  final PaymentMethod paymentMethod;
  final PurchaseAddress? address;
  final bool substitutionAllowed;
  @JsonKey(fromJson: minorFromJson)
  final int subtotalMinor;
  @JsonKey(fromJson: minorFromJson)
  final int deliveryFeeMinor;
  @JsonKey(fromJson: minorFromJson)
  final int totalMinor;
  final List<PurchaseOrder> orders;
  @JsonKey(unknownEnumValue: PaymentStatus.unknown)
  final PaymentStatus paymentStatus;

  /// Tentative courante (moyen en ligne seulement).
  final PurchasePayment? payment;

  bool get isPaid => paymentStatus == PaymentStatus.paid;
  bool get awaitingPayment => paymentStatus == PaymentStatus.awaitingPayment;
  bool get paymentFailed => paymentStatus == PaymentStatus.failed;
}

/// Demande de commande (`POST /v1/orders`). Aucun montant n'est pris en
/// compte : [expectedTotalMinor] sert seulement de garde (total vu).
@immutable
class OrderRequest {
  const new({
    required this.paymentMethodId,
    required this.modes,
    this.addressId,
    this.substitutionAllowed = true,
    this.expectedTotalMinor,
    this.slot,
  });

  final String? addressId;
  final Map<String, Fulfillment> modes;
  final String paymentMethodId;
  final bool substitutionAllowed;
  final int? expectedTotalMinor;

  /// Créneau choisi (spec 033) ; nul : dès que possible.
  final SlotChoice? slot;

  Map<String, Object?> toJson() => {
    'address_id': addressId,
    'modes': {for (final e in modes.entries) e.key: e.value.name},
    'payment_method_id': paymentMethodId,
    'substitution_allowed': substitutionAllowed,
    'expected_total_minor': expectedTotalMinor,
    'slot': slot?.toJson(),
  };
}
