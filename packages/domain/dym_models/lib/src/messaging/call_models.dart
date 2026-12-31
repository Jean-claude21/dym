part of 'messaging_models.dart';

/// Type d'appel (spec 035).
enum CallKind { audio, video }

/// État d'un appel, tenu par la base.
enum CallStatus { ringing, ongoing, declined, missed, ended, unknown }

CallStatus _callStatus(Object? value) => switch (value) {
  'ringing' => CallStatus.ringing,
  'ongoing' => CallStatus.ongoing,
  'declined' => CallStatus.declined,
  'missed' => CallStatus.missed,
  'ended' => CallStatus.ended,
  _ => CallStatus.unknown,
};

/// Résumé d'appel affiché dans la conversation.
@immutable
class CallSummary {
  const new({required this.kind, required this.status, this.durationS});

  static CallSummary? maybeFromJson(Object? json) => switch (json) {
    final Map<dynamic, dynamic> m => CallSummary(
      kind: m['kind'] == 'video' ? CallKind.video : CallKind.audio,
      status: _callStatus(m['status']),
      durationS: (m['duration_s'] as num?)?.toInt(),
    ),
    _ => null,
  };

  final CallKind kind;
  final CallStatus status;
  final int? durationS;
}

/// Appel en cours ou entrant (spec 035).
@immutable
class CallSession {
  const new({
    required this.id,
    required this.conversationId,
    required this.kind,
    required this.status,
    this.outgoing = false,
    this.callerName,
    this.provider = 'simulated',
    this.durationS,
  });

  factory fromJson(Map<String, dynamic> json) => CallSession(
    id: json['id'] as String,
    conversationId: json['conversation_id'] as String,
    kind: json['kind'] == 'video' ? CallKind.video : CallKind.audio,
    status: _callStatus(json['status']),
    outgoing: json['outgoing'] as bool? ?? false,
    callerName: json['caller_name'] as String?,
    provider: json['provider'] as String? ?? 'simulated',
    durationS: (json['duration_s'] as num?)?.toInt(),
  );

  final String id;
  final String conversationId;
  final CallKind kind;
  final CallStatus status;

  /// Appel lancé par la personne qui regarde.
  final bool outgoing;
  final String? callerName;

  /// Fournisseur média (`simulated` tant que le vrai n'est pas branché).
  final String provider;
  final int? durationS;

  bool get active =>
      status == CallStatus.ringing || status == CallStatus.ongoing;
  bool get simulated => provider == 'simulated';
}
