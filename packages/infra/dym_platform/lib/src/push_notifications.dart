import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dym_core/dym_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

part 'push_display.dart';

const _storageKey = 'dym.push.texts';

/// Autorisation « plein écran » déjà demandée : une seule fois, sinon les
/// réglages s'ouvriraient à chaque lancement chez qui a refusé.
const _fullScreenKey = 'dym.push.fullscreen.asked';

/// Notification d'appel : un seul appel sonne à la fois.
const _callNotificationId = 97001;

const _android = AndroidInitializationSettings('@mipmap/ic_launcher');

/// Réception en arrière-plan (app fermée ou en fond) : les notifications à
/// boutons arrivent en données seules ; l'app les affiche elle-même.
@pragma('vm:entry-point')
Future<void> dymPushBackground(RemoteMessage message) async {
  if (message.data['kind'] == _callClosed) {
    await cancelCallRing('${message.data['call_id']}');
    return;
  }
  if (message.notification != null || message.data['title'] == null) return;
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(const InitializationSettings(android: _android));
  final (names, labels) = await _readTexts();
  await _display(
    plugin,
    message.data,
    names,
    labels,
    DateTime.now().millisecondsSinceEpoch ~/ 1000,
  );
}

/// Bouton « Refuser » touché sans ouvrir l'app (spec 118) : la Function
/// refuse l'appel avec le jeton reçu dans la notification. Sans réseau,
/// l'appel sonne 60 s au plus chez l'autre personne.
@pragma('vm:entry-point')
Future<void> dymPushActionBackground(NotificationResponse response) async {
  if (response.actionId != 'decline' || response.payload == null) return;
  try {
    final data = (jsonDecode(response.payload!) as Map).cast<String, dynamic>();
    final raw = await const FlutterSecureStorage().read(key: _storageKey);
    final base = raw == null
        ? null
        : (jsonDecode(raw) as Map)['functions_url'] as String?;
    if (base == null || data['decline_token'] == null) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.postUrl(
        Uri.parse('$base/v1/calls/${data['call_id']}/decline'),
      );
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({'token': data['decline_token']}));
      await (await request.close()).drain<void>();
    } finally {
      client.close();
    }
  } on Object catch (error) {
    debugPrint('[push] refus non transmis : $error');
  }
}

/// Un même geste sur une notification, signalé deux fois par Android (au
/// lancement de l'app puis par le plugin), ne compte qu'une fois : sinon un
/// appel est pris en double ou une réponse envoyée deux fois.
class PushGestures {
  new({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  String? _last;
  DateTime? _at;

  bool accept(String gesture) {
    final now = _clock();
    final at = _at;
    final again =
        gesture == _last &&
        at != null &&
        now.difference(at) < const Duration(seconds: 10);
    _last = gesture;
    _at = now;
    return !again;
  }
}

/// Notifications du téléphone (FCM, spec 069 ; sons et boutons, spec 097).
///
/// - [start] après la connexion : autorisation (Android 13+), canaux avec
///   leur son, jeton enregistré puis réenregistré à chaque renouvellement ;
/// - app ouverte ou fermée : les notifications à boutons sont affichées par
///   l'app (données seules), les autres par le système ;
/// - toucher ou bouton : [onOpened] reçoit les données et l'action.
///
/// Sans configuration Firebase (web, tests), rien ne se passe.
class PushNotifications {
  new({
    required this._register,
    required this.onOpened,
    this.channels,
    this.labels,
    this.functionsUrl,
  });

  final PushRegister _register;

  /// Adresse des Functions, gardée pour refuser un appel app fermée.
  final Uri? functionsUrl;

  /// Ouverture d'une notification touchée (ou d'un bouton).
  final PushOpened onOpened;
  final _gestures = PushGestures();

  /// Noms des canaux Android, demandés au démarrage (langue du moment).
  final PushChannels Function()? channels;

  /// Libellés des boutons, demandés au démarrage (langue du moment).
  final PushLabels Function()? labels;

  PushChannels _names = const PushChannels();
  PushLabels _labels = const PushLabels();

  final _local = FlutterLocalNotificationsPlugin();
  final _subs = <StreamSubscription<Object?>>[];
  bool _ready = false;
  int _shown = 0;

  /// Plateforme reconnue par `register_push_token`.
  static String get platform => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    _ => 'android',
  };

  /// L'app vient d'être ouverte par un appel (sonnerie plein écran, bouton
  /// « Décrocher ») : le démarrage va droit à l'appel, sans animation.
  static Future<bool> launchedByCall() async {
    if (kIsWeb) return false;
    try {
      final launch = await FlutterLocalNotificationsPlugin()
          .getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      return (launch?.didNotificationLaunchApp ?? false) &&
          payload != null &&
          payload.isNotEmpty &&
          _isCall('${(jsonDecode(payload) as Map)['kind']}');
    } on Object {
      return false;
    }
  }

  void _respond(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    if (!_gestures.accept('${response.actionId}|${response.input}|$payload')) {
      return;
    }
    final data = (jsonDecode(payload) as Map).map(
      (k, v) => MapEntry('$k', '$v'),
    );
    if (response.actionId case final action? when action.isNotEmpty) {
      data['action'] = action;
    }
    if (response.input case final input? when input.trim().isNotEmpty) {
      data['reply'] = input.trim();
    }
    onOpened(data);
  }

  /// Démarre (une seule fois) ; sans erreur si Firebase n'est pas configuré.
  Future<void> start() async {
    if (_ready || kIsWeb) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    } on Object catch (error) {
      debugPrint('[push] Firebase absent : $error');
      return;
    }
    _ready = true;
    // App fermée : les notifications à boutons et les appels sont affichés
    // par l'app elle-même (spec 097).
    FirebaseMessaging.onBackgroundMessage(dymPushBackground);
    final messaging = FirebaseMessaging.instance;
    final permission = await messaging.requestPermission();
    await _local.initialize(
      const InitializationSettings(
        android: _android,
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: _respond,
      onDidReceiveBackgroundNotificationResponse: dymPushActionBackground,
    );
    // Ouverte depuis une notification de l'app (ou un bouton) alors qu'elle
    // était fermée : traité tout de suite, un appel n'attend pas.
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      if (launch?.notificationResponse case final response?) {
        _respond(response);
      }
    }
    _names = channels?.call() ?? const PushChannels();
    _labels = labels?.call() ?? const PushLabels();
    // Libellés gardés pour l'affichage en arrière-plan (autre isolat).
    try {
      await const FlutterSecureStorage().write(
        key: _storageKey,
        value: jsonEncode({
          'channels': _names.toJson(),
          'labels': _labels.toJson(),
          'functions_url': ?functionsUrl?.toString(),
        }),
      );
    } on Object {
      // Stockage indisponible : libellés par défaut en arrière-plan.
    }
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final id in PushChannels.legacyIds) {
      await android?.deleteNotificationChannel(id);
    }
    for (final (id, sound, importance) in _channelSpecs) {
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          id,
          _names.nameOf(id),
          importance: importance,
          sound: sound == null
              ? null
              : RawResourceAndroidNotificationSound(sound),
          audioAttributesUsage: id == PushChannels.callsId
              ? AudioAttributesUsage.notificationRingtone
              : AudioAttributesUsage.notification,
        ),
      );
    }
    // Plein écran pour les appels (Android 14+ : autorisation demandée).
    await _askFullScreenOnce(android);

    // Jeton d'enregistrement classique : cible de l'envoi FCM v1.
    // ignore: deprecated_member_use
    if (await messaging.getToken() case final token?) {
      final saved = await _register(token, platform);
      // Le push peut prendre le relais : l'app a le droit de se reposer.
      if (saved &&
          permission.authorizationStatus == AuthorizationStatus.authorized) {
        AppPresence.instance.canRest = true;
      }
    }
    _subs
      ..add(
        // Même raison que getToken ci-dessus.
        // ignore: deprecated_member_use
        messaging.onTokenRefresh.listen(
          (t) => unawaited(_register(t, platform)),
        ),
      )
      ..add(FirebaseMessaging.onMessage.listen(_showForeground))
      ..add(
        FirebaseMessaging.onMessageOpenedApp.listen(
          (m) => onOpened(m.data.cast()),
        ),
      );
    // Ouverte depuis une notification affichée par le système.
    if (await messaging.getInitialMessage() case final message?) {
      onOpened(message.data.cast());
    }
  }

  Future<void> _askFullScreenOnce(
    AndroidFlutterLocalNotificationsPlugin? android,
  ) async {
    const storage = FlutterSecureStorage();
    try {
      if (await storage.read(key: _fullScreenKey) != null) return;
      await storage.write(key: _fullScreenKey, value: '1');
    } on Object {
      return;
    }
    await android?.requestFullScreenIntentPermission();
  }

  /// App au premier plan : FCM n'affiche rien, on le fait.
  Future<void> _showForeground(RemoteMessage message) async {
    // Quelque chose est arrivé : temps réel et relectures repartent.
    AppPresence.instance.touch();
    if (message.data['kind'] == _callClosed) {
      await cancelCallRing('${message.data['call_id']}');
      return;
    }
    if (message.data['call_id'] case final String id) callsAnnounced.add(id);
    final n = message.notification;
    if (n == null) {
      // Données seules (boutons, appel) : affichées par l'app.
      if (message.data['title'] != null) {
        await _display(_local, message.data, _names, _labels, _shown++);
      }
      return;
    }
    final channel = n.android?.channelId ?? PushChannels.ordersId;
    final spec = _channelSpecs.where((c) => c.$1 == channel).firstOrNull;
    // Même sujet (commande, conversation) : la notification est remplacée.
    final tag = n.android?.tag;
    await _local.show(
      tag?.hashCode ?? _shown++,
      n.title,
      n.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          _names.nameOf(channel),
          importance: spec?.$3 ?? Importance.high,
          priority: channel == PushChannels.generalId
              ? Priority.defaultPriority
              : Priority.high,
          sound: spec?.$2 == null
              ? null
              : RawResourceAndroidNotificationSound(spec!.$2),
          tag: tag,
        ),
        iOS: DarwinNotificationDetails(
          sound: spec?.$2 == null ? null : '${spec!.$2}.wav',
          threadIdentifier: tag,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }
}
