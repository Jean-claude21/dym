part of 'content_models.dart';

/// Autrice d'un post (spec 036).
@immutable
class ContentAuthor {
  const new({required this.id, required this.displayName, this.bio});

  factory fromJson(Map<String, dynamic> json) => ContentAuthor(
    id: json['id'] as String,
    displayName: json['display_name'] as String,
    bio: json['bio'] as String?,
  );

  final String id;
  final String displayName;
  final String? bio;
}

/// Profil créateur de la personne (spec 036).
@immutable
class CreatorProfile {
  const new({required this.displayName, this.bio, this.tiktokHandle});

  factory fromJson(Map<String, dynamic> json) => CreatorProfile(
    displayName: json['display_name'] as String,
    bio: json['bio'] as String?,
    tiktokHandle: json['tiktok_handle'] as String?,
  );

  final String displayName;
  final String? bio;

  /// Compte TikTok déclaré (spec 040), sans « @ ».
  final String? tiktokHandle;
}

/// État d'une commission d'affiliation.
enum CommissionStatus {
  pending,
  paid,
  cancelled;

  static CommissionStatus parse(Object? value) => switch (value) {
    'paid' => paid,
    'cancelled' => cancelled,
    _ => pending,
  };
}

/// Une commission gagnée grâce à un contenu (spec 039).
@immutable
class CreatorCommission {
  const new({
    required this.id,
    required this.status,
    required this.amountMinor,
    required this.rateBps,
    required this.createdAt,
    this.productName,
    this.contentCaption,
  });

  factory fromJson(Map<String, dynamic> json) => CreatorCommission(
    id: json['id']! as String,
    status: CommissionStatus.parse(json['status']),
    amountMinor: minorFromJson(json['amount_minor']),
    rateBps: (json['rate_bps']! as num).toInt(),
    createdAt: DateTime.parse(json['created_at']! as String),
    productName: json['product_name'] as String?,
    contentCaption: json['content_caption'] as String?,
  );

  final String id;
  final CommissionStatus status;
  final int amountMinor;

  /// Taux en points de base (500 = 5 %).
  final int rateBps;
  final DateTime createdAt;
  final String? productName;
  final String? contentCaption;
}

/// Gains d'affiliation de la créatrice (`public.my_commissions()`).
@immutable
class CreatorCommissions {
  const new({this.pendingMinor = 0, this.paidMinor = 0, this.items = const []});

  factory fromJson(Map<String, dynamic> json) => CreatorCommissions(
    pendingMinor: minorFromJson(json['pending_minor']),
    paidMinor: minorFromJson(json['paid_minor']),
    items: [
      for (final i in json['items'] as List? ?? const [])
        CreatorCommission.fromJson((i as Map).cast<String, dynamic>()),
    ],
  );

  final int pendingMinor;
  final int paidMinor;
  final List<CreatorCommission> items;
}

/// Taux d'affiliation d'une boutique (`public.my_affiliate_rate()`).
@immutable
class AffiliateRate {
  const new({required this.minRateBps, this.rateBps, this.storeRateBps});

  factory fromJson(Map<String, dynamic> json) => AffiliateRate(
    rateBps: (json['affiliate_rate_bps'] as num?)?.toInt(),
    storeRateBps: (json['store_rate_bps'] as num?)?.toInt(),
    minRateBps: (json['min_rate_bps']! as num).toInt(),
  );

  /// Taux choisi ; null : celui du niveau au-dessus (boutique, puis pays).
  final int? rateBps;

  /// Taux de la boutique ; null : minimum du pays.
  final int? storeRateBps;
  final int minRateBps;

  int get effectiveBps => rateBps ?? storeRateBps ?? minRateBps;
}

/// Profil public d'une créatrice ou d'une boutique (spec 101).
@immutable
class ContentProfile {
  const new({
    required this.kind,
    required this.id,
    required this.name,
    this.bio,
    this.followers = 0,
    this.following = false,
    this.contents = const [],
  });

  factory fromJson(Map<String, dynamic> json) => ContentProfile(
    kind: json['kind'] as String? ?? 'creator',
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    bio: json['bio'] as String?,
    followers: (json['followers'] as num?)?.toInt() ?? 0,
    following: json['following'] as bool? ?? false,
    contents: [
      for (final c in json['contents'] as List? ?? const [])
        ContentItem.fromJson((c as Map).cast<String, dynamic>()),
    ],
  );

  /// `creator` ou `store`.
  final String kind;
  final String id;
  final String name;
  final String? bio;
  final int followers;
  final bool following;
  final List<ContentItem> contents;
}

/// Statistiques d'une vidéo pour sa propriétaire (spec 103) : temps moyen,
/// fin de lecture, ventes générées (commandes livrées des produits tagués,
/// passées dans les 7 jours après avoir regardé la vidéo).
@immutable
class ContentStats {
  const new({
    this.avgWatchMs = 0,
    this.completionRate = 0,
    this.salesOrders = 0,
    this.salesMinor = 0,
    this.salesCurrency,
  });

  factory fromJson(Map<String, dynamic> json) => ContentStats(
    avgWatchMs: (json['avg_watch_ms'] as num?)?.toInt() ?? 0,
    completionRate: (json['completion_rate'] as num?)?.toDouble() ?? 0,
    salesOrders: (json['sales_orders'] as num?)?.toInt() ?? 0,
    salesMinor: (json['sales_minor'] as num?)?.toInt() ?? 0,
    salesCurrency: json['sales_currency'] as String?,
  );

  final int avgWatchMs;

  /// Part des vues regardées jusqu'au bout (0..1).
  final double completionRate;
  final int salesOrders;
  final int salesMinor;
  final String? salesCurrency;
}
