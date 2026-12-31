part of 'content_models.dart';

/// Motif d'un signalement.
enum ReportReason { misleading, offensive, forbidden, spam, other }

/// Cible d'un signalement.
enum ReportTarget { content, product, review, comment }

/// Ligne de la file de modération (écran 76) : une cible signalée.
@immutable
class ModerationItem {
  const new({
    required this.target,
    required this.targetId,
    required this.count,
    required this.firstAt,
    this.reasons = const [],
    this.notes = const [],
    this.status = 'open',
    this.decisionReason,
    this.title = '',
    this.storeName,
    this.mediaKey,
    this.isVideo = false,
    this.contentKind,
    this.tags = const [],
    this.rating,
    this.aiVerdict,
    this.aiReason,
  });

  factory fromJson(Map<String, dynamic> json) {
    final preview = (json['preview'] as Map?)?.cast<String, dynamic>() ?? {};
    final ai = (json['ai'] as Map?)?.cast<String, dynamic>();
    return ModerationItem(
      target: ReportTarget.values.byName(json['target_type'] as String),
      targetId: json['target_id'] as String,
      count: (json['count'] as num).toInt(),
      firstAt: DateTime.parse(json['first_at'] as String),
      reasons: [
        for (final r in json['reasons'] as List? ?? const [])
          ReportReason.values.byName(r as String),
      ],
      notes: [for (final n in json['notes'] as List? ?? const []) n as String],
      status: json['status'] as String? ?? 'open',
      decisionReason: json['decision_reason'] as String?,
      title: preview['title'] as String? ?? '',
      storeName: preview['store_name'] as String?,
      mediaKey: preview['media_key'] as String?,
      isVideo: preview['media_type'] == 'video',
      contentKind: preview['kind'] == null
          ? null
          : ContentKind.fromCode(preview['kind'] as String),
      tags: [for (final t in preview['tags'] as List? ?? const []) t as String],
      rating: (preview['rating'] as num?)?.toInt(),
      aiVerdict: ai?['verdict'] as String?,
      aiReason: ai?['reason'] as String?,
    );
  }

  final ReportTarget target;
  final String targetId;
  final int count;
  final DateTime firstAt;
  final List<ReportReason> reasons;
  final List<String> notes;

  /// `open`, `kept` ou `removed`.
  final String status;
  final String? decisionReason;
  final String title;
  final String? storeName;
  final String? mediaKey;
  final bool isVideo;
  final ContentKind? contentKind;
  final List<String> tags;
  final int? rating;

  /// Avis de l'IA (spec 054) : `keep`, `remove` ou `unsure` ; l'équipe décide.
  final String? aiVerdict;
  final String? aiReason;
}
