import 'package:dym_core/dym_core.dart';
import 'package:dym_models/src/json.dart';
import 'package:meta/meta.dart';

/// Formule (spec 052) : DYM+, vendeuse Pro, visibilité. Avantages lus en base.
@immutable
class MembershipPlan {
  const new({
    required this.id,
    required this.code,
    required this.name,
    required this.priceMinor,
    required this.periodDays,
    this.description,
    this.benefits = const {},
    this.activeUntil,
    this.estimate,
  });

  factory fromJson(Map<String, dynamic> json) => MembershipPlan(
    id: json['id']! as String,
    code: json['code']! as String,
    name: LocalizedText.fromJson(json['name']),
    description: json['description'] == null
        ? null
        : LocalizedText.fromJson(json['description']),
    priceMinor: minorFromJson(json['price_minor']),
    periodDays: (json['period_days']! as num).toInt(),
    benefits: (json['benefits'] as Map?)?.cast<String, Object?>() ?? const {},
    activeUntil: switch (json['active_until']) {
      final String s => DateTime.parse(s),
      _ => null,
    },
    estimate: switch (json['estimate']) {
      final Map<dynamic, dynamic> e => MembershipEstimate.fromJson(
        e.cast<String, dynamic>(),
      ),
      _ => null,
    },
  );

  final String id;
  final String code;
  final LocalizedText name;
  final LocalizedText? description;
  final int priceMinor;
  final int periodDays;

  /// `delivery_refund`, `cashback_bonus_bps`, `commission_discount_bps`,
  /// `sponsored`.
  final Map<String, Object?> benefits;

  /// Fin de la formule en cours (nulle : pas abonnée).
  final DateTime? activeUntil;

  /// Ce que la formule aurait rendu sur la dernière période (cliente).
  final MembershipEstimate? estimate;

  bool get active => activeUntil != null;

  bool flag(String key) => benefits[key] == true;

  /// Avantage en points de base (0 : aucun).
  int bps(String key) => (benefits[key] as num?)?.toInt() ?? 0;
}

/// Calcul de la base sur les `days` derniers jours : commandes livrées,
/// frais de livraison payés, montant que la formule aurait rendu.
@immutable
class MembershipEstimate {
  const new({
    required this.days,
    this.orderCount = 0,
    this.deliveryCount = 0,
    this.deliveryFeesMinor = 0,
    this.valueMinor = 0,
  });

  factory fromJson(Map<String, dynamic> json) => MembershipEstimate(
    days: (json['days'] as num?)?.toInt() ?? 0,
    orderCount: (json['order_count'] as num?)?.toInt() ?? 0,
    deliveryCount: (json['delivery_count'] as num?)?.toInt() ?? 0,
    deliveryFeesMinor: minorFromJson(json['delivery_fees_minor'] ?? 0),
    valueMinor: minorFromJson(json['value_minor'] ?? 0),
  );

  final int days;
  final int orderCount;
  final int deliveryCount;
  final int deliveryFeesMinor;
  final int valueMinor;
}

/// Formules proposées et solde du wallet (`membership_offer()`).
@immutable
class MembershipOffer {
  const new({
    this.plans = const [],
    this.walletBalanceMinor = 0,
    this.storeBalanceMinor,
  });

  factory fromJson(Map<String, dynamic> json) => MembershipOffer(
    plans: [
      for (final p in json['plans'] as List? ?? const [])
        MembershipPlan.fromJson((p as Map).cast<String, dynamic>()),
    ],
    walletBalanceMinor: minorFromJson(json['wallet_balance_minor'] ?? 0),
    storeBalanceMinor: nullableMinorFromJson(json['store_balance_minor']),
  );

  final List<MembershipPlan> plans;
  final int walletBalanceMinor;

  /// Formules vendeuse : solde de la boutique, utilisé en premier.
  final int? storeBalanceMinor;
}
