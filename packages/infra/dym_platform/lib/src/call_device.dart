import 'dart:async';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:dym_platform/src/push_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Ce que le téléphone fait pendant un appel (spec 118) : tonalité, sonnerie,
/// écran, appel gardé vivant hors de l'app.
abstract interface class CallDevice {
  /// Tonalité entendue par la personne qui appelle, jusqu'à la réponse.
  Future<void> ringback({required bool on});

  /// Fait taire la notification qui sonne.
  Future<void> stopRinging(String callId);

  /// Appel visible au-dessus de l'écran verrouillé ; en vidéo, l'écran ne
  /// s'éteint pas.
  Future<void> window({required bool open, bool video = false});

  /// Garde le micro (et la caméra) actifs hors de l'app, avec une
  /// notification qui ramène à l'appel. À appeler une fois le micro ouvert.
  Future<void> keepAlive({
    required String title,
    required String body,
    required bool video,
  });

  Future<void> release();
}

/// Rien à piloter (tests, web).
class NoCallDevice implements CallDevice {
  const new();

  @override
  Future<void> ringback({required bool on}) async {}

  @override
  Future<void> stopRinging(String callId) async {}

  @override
  Future<void> window({required bool open, bool video = false}) async {}

  @override
  Future<void> keepAlive({
    required String title,
    required String body,
    required bool video,
  }) async {}

  @override
  Future<void> release() async {}
}

/// Téléphone réel. Chaque geste est « au mieux » : aucun ne doit faire
/// échouer l'appel.
class PluginCallDevice implements CallDevice {
  new();

  static const _window = MethodChannel('dym/call_window');
  static const _serviceId = 97002;
  ap.AudioPlayer? _tone;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  Future<void> _quietly(Future<void> Function() run) async {
    try {
      await run();
    } on Object catch (error) {
      debugPrint('[appel] $error');
    }
  }

  @override
  Future<void> ringback({required bool on}) => _quietly(() async {
    if (!on) {
      final tone = _tone;
      _tone = null;
      await tone?.dispose();
      return;
    }
    if (_tone != null) return;
    final tone = _tone = ap.AudioPlayer()
      ..audioCache = ap.AudioCache(prefix: 'packages/dym_platform/assets/');
    await tone.setAudioContext(
      ap.AudioContext(
        android: const ap.AudioContextAndroid(
          contentType: ap.AndroidContentType.sonification,
          usageType: ap.AndroidUsageType.voiceCommunicationSignalling,
          audioFocus: ap.AndroidAudioFocus.gainTransient,
        ),
      ),
    );
    await tone.setReleaseMode(ap.ReleaseMode.loop);
    await tone.play(ap.AssetSource('call_ringback.wav'));
  });

  @override
  Future<void> stopRinging(String callId) => cancelCallRing(callId);

  @override
  Future<void> window({required bool open, bool video = false}) async {
    if (!_isAndroid) return;
    await _quietly(
      () => _window.invokeMethod<void>('set', {'open': open, 'video': video}),
    );
  }

  @override
  Future<void> keepAlive({
    required String title,
    required String body,
    required bool video,
  }) async {
    if (!_isAndroid) return;
    await _quietly(() async {
      await _android?.startForegroundService(
        _serviceId,
        title,
        body,
        payload: '{"kind":"call_ongoing"}',
        // Un appel tué ne redémarre pas tout seul.
        startType: AndroidServiceStartType.startNotSticky,
        foregroundServiceTypes: {
          AndroidServiceForegroundType.foregroundServiceTypeMicrophone,
          if (video) AndroidServiceForegroundType.foregroundServiceTypeCamera,
        },
        notificationDetails: const AndroidNotificationDetails(
          PushChannels.generalId,
          'DYM',
          category: AndroidNotificationCategory.call,
          ongoing: true,
          playSound: false,
          usesChronometer: true,
        ),
      );
    });
  }

  @override
  Future<void> release() async {
    await ringback(on: false);
    await window(open: false);
    if (_isAndroid) {
      await _quietly(() async => await _android?.stopForegroundService());
    }
  }
}
