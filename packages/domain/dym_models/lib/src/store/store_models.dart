import 'package:dym_core/dym_core.dart';
import 'package:dym_models/src/json.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'store_models.g.dart';

/// Statut d'administration d'une boutique.
enum StoreStatus { draft, review, active, rejected, suspended }

/// Adresse de ramassage (privée : propriétaire, équipe, livreur de la
/// commande).
@immutable
@JsonSerializable()
class PickupAddress {
  const new({
    required this.address,
    this.landmark,
    this.latitude,
    this.longitude,
    this.contactPhone,
  });

  factory fromJson(Map<String, dynamic> json) => _$PickupAddressFromJson(json);

  final String address;
  final String? landmark;
  final double? latitude;
  final double? longitude;
  final String? contactPhone;
}

/// Horaires d'un jour (1 = lundi, ISO), heures locales `HH:MM`.
@immutable
@JsonSerializable(createToJson: true)
class StoreHours {
  const new({
    required this.weekday,
    required this.opensAt,
    required this.closesAt,
  });

  factory fromJson(Map<String, dynamic> json) => _$StoreHoursFromJson(json);

  final int weekday;
  final String opensAt;
  final String closesAt;

  Map<String, dynamic> toJson() => _$StoreHoursToJson(this);

  StoreHours copyWith({String? opensAt, String? closesAt}) => StoreHours(
    weekday: weekday,
    opensAt: opensAt ?? this.opensAt,
    closesAt: closesAt ?? this.closesAt,
  );
}

/// Moyen de paiement proposé à la boutique (`store_payment_options()`) :
/// disponible, ou « Bientôt » tant qu'il n'est pas activé dans le pays.
@immutable
@JsonSerializable()
class PaymentOption {
  const new({
    required this.id,
    required this.providerCode,
    required this.kind,
    required this.label,
    required this.isAvailable,
    this.operatorCode,
    this.sort = 0,
  });

  factory fromJson(Map<String, dynamic> json) => _$PaymentOptionFromJson(json);

  final String id;
  final String providerCode;
  final String? operatorCode;

  /// `cash`, `mobile_money`, `card` ou `digital`.
  final String kind;
  @LocalizedTextConverter()
  final LocalizedText label;
  final int sort;
  final bool isAvailable;
}

/// La boutique de la vendeuse connectée (`public.my_store()`), adresse
/// comprise, avec ce qui manque pour l'ouvrir.
@immutable
@JsonSerializable()
class MyStore {
  const new({
    required this.id,
    required this.name,
    required this.status,
    required this.isOpen,
    required this.onboardingStep,
    required this.prepTimeMinutes,
    required this.offersPickup,
    this.description,
    this.origin,
    this.zoneId,
    this.countryCode,
    this.currencyCode,
    this.mainCategoryId,
    this.deliveryFeeMinor,
    this.pickupAddress,
    this.deliveryZoneIds = const [],
    this.deliveryRadiusM = 5000,
    this.paymentMethodIds = const [],
    this.hours = const [],
    this.missing = const [],
    this.staffRole = 'owner',
    this.staffPermissions = const [],
    this.portraitKey,
  });

  factory fromJson(Map<String, dynamic> json) => _$MyStoreFromJson(json);

  /// Portrait de la vendeuse (spec 113), montré aux clientes ; nul : aucun.
  final String? portraitKey;

  final String id;
  final String name;
  final String? description;
  final String? origin;
  final String? zoneId;
  final String? countryCode;
  final String? currencyCode;
  final String? mainCategoryId;
  final int prepTimeMinutes;
  final bool offersPickup;
  @JsonKey(fromJson: nullableMinorFromJson)
  final int? deliveryFeeMinor;
  final StoreStatus status;
  final bool isOpen;
  final int onboardingStep;
  final PickupAddress? pickupAddress;
  final List<String> deliveryZoneIds;

  /// Rayon de livraison autour de la boutique, en mètres (spec 094).
  final int deliveryRadiusM;
  final List<String> paymentMethodIds;
  final List<StoreHours> hours;

  /// Éléments manquants pour ouvrir (`origin`, `zone`, `category`,
  /// `pickup_address`, `delivery_zones`, `payment_methods`, `hours`).
  final List<String> missing;

  /// Rôle de la personne connectée (spec 087) : `owner`, `manager`,
  /// `preparer` ou `cashier`.
  @JsonKey(defaultValue: 'owner')
  final String staffRole;

  /// Permissions de la personne connectée dans cette boutique.
  @JsonKey(defaultValue: <String>[])
  final List<String> staffPermissions;

  bool get isActive => status == StoreStatus.active;
  bool get isComplete => missing.isEmpty;
  bool get isOwner => staffRole == 'owner';

  /// La propriétaire peut tout ; le personnel, ce que son rôle ouvre.
  bool can(String permission) =>
      isOwner || staffPermissions.contains(permission);
}

/// Boutique où la personne travaille (spec 087) : la sienne ou une autre.
class StoreAccess {
  const new({
    required this.id,
    required this.name,
    required this.role,
    this.active = false,
  });

  factory fromJson(Map<String, Object?> json) => StoreAccess(
    id: json['id']! as String,
    name: json['name'] as String? ?? '',
    role: json['role'] as String? ?? 'owner',
    active: json['active'] == true,
  );

  final String id;
  final String name;
  final String role;
  final bool active;
}

/// Membre du personnel d'une boutique, ou invitation en attente.
class StoreStaffMember {
  const new({
    required this.email,
    required this.role,
    this.firstName,
    this.invited = false,
  });

  factory fromJson(Map<String, Object?> json) => StoreStaffMember(
    email: json['email']! as String,
    role: json['role'] as String? ?? 'preparer',
    firstName: json['first_name'] as String?,
    invited: json['status'] == 'invited',
  );

  final String email;
  final String role;
  final String? firstName;

  /// Invitation envoyée, compte pas encore créé.
  final bool invited;
}
