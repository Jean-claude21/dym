part of 'push_notifications.dart';

/// Données d'une notification ouverte : `kind` (`new_order`,
/// `mission_available`…), `order_id`, `purchase_id` ; avec un bouton
/// d'action (spec 097) : `action` (`accept`, `view`, `reply`, `answer`,
/// `decline`) et, pour une réponse, `reply`.
typedef PushOpened = void Function(Map<String, String> data);

/// Enregistre le jeton du téléphone (sous la session de la personne).
typedef PushRegister = Future<bool> Function(String token, String platform);

/// Noms des canaux Android (visibles dans les réglages du téléphone),
/// traduits par l'app (spec 072).
class PushChannels {
  const new({
    this.orders = 'DYM',
    this.messages = 'DYM',
    this.missions = 'DYM',
    this.general = 'DYM',
    this.calls = 'DYM',
  });

  factory fromJson(Map<String, dynamic> j) => PushChannels(
    orders: j['orders'] as String? ?? 'DYM',
    messages: j['messages'] as String? ?? 'DYM',
    missions: j['missions'] as String? ?? 'DYM',
    general: j['general'] as String? ?? 'DYM',
    calls: j['calls'] as String? ?? 'DYM',
  );

  final String orders;
  final String messages;
  final String missions;
  final String general;
  final String calls;

  /// Identifiants partagés avec la Function (`pushChannel`). Spec 097 :
  /// nouveaux canaux, chacun avec son son (un canal ne change pas de son).
  static const ordersId = 'dym_orders_v2';
  static const messagesId = 'dym_messages_v2';
  static const missionsId = 'dym_missions_v2';
  static const generalId = 'dym_general_v2';
  static const callsId = 'dym_calls_v2';

  /// Canaux d'avant la spec 097, retirés au démarrage.
  static const legacyIds = [
    'dym_orders',
    'dym_messages',
    'dym_missions',
    'dym_general',
  ];

  String nameOf(String id) => switch (id) {
    messagesId => messages,
    missionsId => missions,
    generalId => general,
    callsId => calls,
    _ => orders,
  };

  Map<String, String> toJson() => {
    'orders': orders,
    'messages': messages,
    'missions': missions,
    'general': general,
    'calls': calls,
  };
}

/// Libellés des boutons d'action, traduits par l'app (spec 097). Gardés sur
/// le téléphone pour l'affichage en arrière-plan.
class PushLabels {
  const new({
    this.accept = 'Accepter',
    this.view = 'Voir',
    this.reply = 'Répondre',
    this.replyHint = 'Message',
    this.answer = 'Répondre',
    this.decline = 'Refuser',
  });

  factory fromJson(Map<String, dynamic> j) => PushLabels(
    accept: j['accept'] as String? ?? 'Accepter',
    view: j['view'] as String? ?? 'Voir',
    reply: j['reply'] as String? ?? 'Répondre',
    replyHint: j['reply_hint'] as String? ?? 'Message',
    answer: j['answer'] as String? ?? 'Répondre',
    decline: j['decline'] as String? ?? 'Refuser',
  );

  final String accept;
  final String view;
  final String reply;
  final String replyHint;
  final String answer;
  final String decline;

  Map<String, String> toJson() => {
    'accept': accept,
    'view': view,
    'reply': reply,
    'reply_hint': replyHint,
    'answer': answer,
    'decline': decline,
  };
}

/// Son et importance de chaque canal (sons dans `res/raw` des apps).
const List<(String, String?, Importance)> _channelSpecs = [
  (PushChannels.ordersId, 'dym_order', Importance.high),
  (PushChannels.messagesId, 'dym_message', Importance.high),
  (PushChannels.missionsId, 'dym_mission', Importance.max),
  (PushChannels.generalId, null, Importance.defaultImportance),
  (PushChannels.callsId, 'dym_ring', Importance.max),
];

/// Boutons proposés pour un type de notification (spec 097).
@visibleForTesting
List<String> pushActionsFor(String kind) => switch (kind) {
  'new_order' || 'mission_available' => const ['accept', 'view'],
  'incoming_call' || 'incoming_call_vendor' => const ['answer', 'decline'],
  final k when k.startsWith('new_message') => const ['reply', 'view'],
  _ => const [],
};

bool _isCall(String kind) => kind.startsWith('incoming_call');

/// Donnée silencieuse : l'appel ne sonne plus (raccroché, pris ailleurs).
const _callClosed = 'call_closed';

/// Identifiant et sujet d'une notification : l'appel a les siens, pour être
/// arrêté sans effacer les messages de la conversation (spec 118).
@visibleForTesting
(int, String?) pushIdFor(Map<String, dynamic> data, int fallback) {
  if (_isCall('${data['kind'] ?? ''}')) {
    return (_callNotificationId, 'call-${data['call_id']}');
  }
  final tag = data['tag'] is String ? data['tag'] as String : null;
  return (tag?.hashCode ?? fallback, tag);
}

/// Fait taire la sonnerie d'un appel.
Future<void> cancelCallRing(String callId) async {
  if (kIsWeb) return;
  try {
    await FlutterLocalNotificationsPlugin().cancel(
      _callNotificationId,
      tag: 'call-$callId',
    );
  } on Object {
    // Rien n'était affiché, ou pas de notifications sur cet appareil.
  }
}

/// Appels déjà annoncés par une notification : l'app n'ajoute pas de bandeau.
final Set<String> callsAnnounced = {};

/// Affiche une notification construite par l'app (données seules) :
/// boutons d'action, son du canal, appel en plein écran qui sonne.
Future<void> _display(
  FlutterLocalNotificationsPlugin plugin,
  Map<String, dynamic> data,
  PushChannels names,
  PushLabels labels,
  int id,
) async {
  final kind = '${data['kind'] ?? ''}';
  final channel = '${data['channel'] ?? PushChannels.ordersId}';
  final spec = _channelSpecs.where((c) => c.$1 == channel).firstOrNull;
  final call = _isCall(kind);
  final (notificationId, tag) = pushIdFor(data, id);
  final actions = [
    for (final a in pushActionsFor(kind))
      AndroidNotificationAction(
        a,
        switch (a) {
          'accept' => labels.accept,
          'reply' => labels.reply,
          'answer' => labels.answer,
          'decline' => labels.decline,
          _ => labels.view,
        },
        // Le geste se termine dans l'app (session, confirmation) ; un refus
        // d'appel se fait sans l'ouvrir, avec le jeton de l'appel.
        showsUserInterface: a != 'decline',
        inputs: a == 'reply'
            ? [AndroidNotificationActionInput(label: labels.replyHint)]
            : const [],
      ),
  ];
  await plugin.show(
    notificationId,
    data['title'] as String?,
    data['body'] as String?,
    NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        names.nameOf(channel),
        importance: spec?.$3 ?? Importance.high,
        priority: call ? Priority.max : Priority.high,
        sound: spec?.$2 == null
            ? null
            : RawResourceAndroidNotificationSound(spec!.$2),
        tag: tag,
        actions: actions,
        category: call
            ? AndroidNotificationCategory.call
            : AndroidNotificationCategory.message,
        // Appel : plein écran même verrouillé, sonne jusqu'à la réponse
        // (60 s au plus, comme l'appel côté serveur).
        fullScreenIntent: call,
        ongoing: call,
        timeoutAfter: call ? 60000 : null,
        audioAttributesUsage: call
            ? AudioAttributesUsage.notificationRingtone
            : AudioAttributesUsage.notification,
        additionalFlags: call ? Int32List.fromList(const [4]) : null,
      ),
      // iPhone (spec 108) : son de l'événement (WAV de l'app), sujet.
      iOS: DarwinNotificationDetails(
        sound: spec?.$2 == null ? null : '${spec!.$2}.wav',
        threadIdentifier: tag,
        interruptionLevel: call
            ? InterruptionLevel.timeSensitive
            : InterruptionLevel.active,
      ),
    ),
    payload: jsonEncode(data),
  );
}

Future<(PushChannels, PushLabels)> _readTexts() async {
  try {
    final raw = await const FlutterSecureStorage().read(key: _storageKey);
    if (raw != null) {
      final j = (jsonDecode(raw) as Map).cast<String, dynamic>();
      return (
        PushChannels.fromJson((j['channels'] as Map).cast()),
        PushLabels.fromJson((j['labels'] as Map).cast()),
      );
    }
  } on Object {
    // Rien de gardé : libellés par défaut.
  }
  return (const PushChannels(), const PushLabels());
}
