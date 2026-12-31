import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:flutter/widgets.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:record/record.dart';

/// Accès au média d'un appel, émis par la Function (spec 084).
typedef CallMediaCredentials = ({String url, String token});

/// Demande l'accès au média d'un appel décroché.
typedef CallCredentialsFetcher = Future<Result<CallMediaCredentials>> Function(
  String callId,
);

/// Fournisseur média d'un appel (spec 035). La base tient l'état de l'appel ;
/// le fournisseur transporte la voix et l'image.
abstract interface class CallProvider {
  /// `true` : aucun média réel ne circule (affiché à l'écran).
  bool get simulated;

  /// Change quand le média change (vidéo reçue, micro coupé…).
  Listenable get changes;

  bool get microphoneOn;
  bool get speakerOn;

  /// Rejoint le canal média de l'appel décroché.
  Future<Result<void>> join(String callId, {required bool video});

  Future<void> setMicrophone({required bool on});
  Future<void> setSpeaker({required bool on});

  /// Caméra de la personne (appel vidéo).
  bool get cameraOn;

  /// Caméra refusée ou absente : l'appel continue en voix.
  bool get cameraBlocked;
  Future<void> setCamera({required bool on});

  /// Passe de la caméra avant à la caméra arrière, et retour.
  Future<void> flipCamera();

  /// L'autre personne était là et n'y est plus (raccroché, app tuée, réseau
  /// perdu pour de bon) : l'appel est fini.
  bool get peerLeft;

  /// Connexion perdue, en cours de rétablissement.
  bool get reconnecting;

  /// Vidéo de l'autre personne et la sienne ; `null` sans vidéo.
  Widget? remoteVideo();
  Widget? localVideo();

  Future<void> leave();
}

/// Simulation : l'appel « se connecte » sans média réel.
class SimulatedCallProvider implements CallProvider {
  new();

  final _changes = _Changes();
  bool _mic = true;
  bool _speaker = false;

  @override
  bool get simulated => true;

  @override
  Listenable get changes => _changes;

  @override
  bool get microphoneOn => _mic;

  @override
  bool get speakerOn => _speaker;

  @override
  Future<Result<void>> join(String callId, {required bool video}) async =>
      const Ok(null);

  @override
  Future<void> setMicrophone({required bool on}) async {
    _mic = on;
    _changes.ping();
  }

  @override
  Future<void> setSpeaker({required bool on}) async {
    _speaker = on;
    _changes.ping();
  }

  @override
  bool get cameraOn => false;

  @override
  bool get cameraBlocked => false;

  @override
  Future<void> setCamera({required bool on}) async {}

  @override
  Future<void> flipCamera() async {}

  @override
  bool get peerLeft => false;

  @override
  bool get reconnecting => false;

  @override
  Widget? remoteVideo() => null;

  @override
  Widget? localVideo() => null;

  @override
  Future<void> leave() async {}
}

/// Appels réels par LiveKit (spec 084) : voix (Opus, faible débit, pauses
/// non transmises) et vidéo adaptée au réseau. Le jeton vient de la Function,
/// jamais de l'app.
class LiveKitCallProvider implements CallProvider {
  new({required this._credentials});

  final CallCredentialsFetcher _credentials;
  final _changes = _Changes();
  lk.Room? _room;
  lk.EventsListener<lk.RoomEvent>? _events;
  bool _mic = true;
  bool _speaker = false;

  @override
  bool get simulated => false;

  @override
  Listenable get changes => _changes;

  @override
  bool get microphoneOn => _mic;

  @override
  bool get speakerOn => _speaker;

  bool _camera = false;
  bool _cameraBlocked = false;
  bool _front = true;
  bool _peerLeft = false;
  bool _reconnecting = false;

  @override
  bool get cameraOn => _camera;

  @override
  bool get cameraBlocked => _cameraBlocked;

  @override
  bool get peerLeft => _peerLeft;

  @override
  bool get reconnecting => _reconnecting;

  @override
  Future<Result<void>> join(String callId, {required bool video}) async {
    // Un appel repart de zéro : le fournisseur sert à tous les appels.
    if (_room != null) await leave();
    _mic = true;
    _camera = false;
    _cameraBlocked = false;
    _front = true;
    _peerLeft = false;
    _reconnecting = false;
    if (!await _microphoneAllowed()) {
      return const Err(ForbiddenFailure('micro'));
    }
    final access = await _credentials(callId);
    switch (access) {
      case Err(:final failure):
        return Err(failure);
      case Ok(:final value):
        final room = lk.Room(
          roomOptions: const lk.RoomOptions(
            adaptiveStream: true,
            dynacast: true,
            // Voix : Opus avec pauses non transmises (dtx, par défaut).
            defaultCameraCaptureOptions: lk.CameraCaptureOptions(
              params: lk.VideoParametersPresets.h360_169,
            ),
          ),
        );
        final events = room.createListener()..listen(_onEvent);
        try {
          // Sortie choisie avant le premier son : écouteur, ou haut-parleur
          // en vidéo (le téléphone est devant soi).
          _speaker = video;
          await lk.AudioManager.instance.setSpeakerOutputPreferred(_speaker);
          await room.connect(value.url, value.token);
          _room = room;
          _events = events;
          await room.localParticipant?.setMicrophoneEnabled(true);
        } on Object catch (error) {
          // Seulement cette connexion : une autre a pu prendre la suite.
          if (identical(_room, room)) {
            _room = null;
            _events = null;
          }
          await events.dispose();
          await room.dispose();
          return Err(NetworkFailure('appel : $error'));
        }
        if (video) await setCamera(on: true);
        _changes.ping();
        return const Ok(null);
    }
  }

  Future<bool> _microphoneAllowed() async {
    final recorder = AudioRecorder();
    try {
      return await recorder.hasPermission();
    } finally {
      await recorder.dispose();
    }
  }

  void _onEvent(lk.RoomEvent event) {
    switch (event) {
      case lk.ParticipantDisconnectedEvent():
        _peerLeft = _room?.remoteParticipants.isEmpty ?? true;
      case lk.ParticipantConnectedEvent():
        _peerLeft = false;
      case lk.RoomReconnectingEvent():
        _reconnecting = true;
      case lk.RoomReconnectedEvent():
        _reconnecting = false;
      default:
    }
    _changes.ping();
  }

  @override
  Future<void> setCamera({required bool on}) async {
    try {
      await _room?.localParticipant?.setCameraEnabled(on);
      _camera = on;
      _cameraBlocked = false;
    } on Object {
      // Refusée ou prise par une autre app : la voix continue.
      _camera = false;
      _cameraBlocked = on;
    }
    _changes.ping();
  }

  @override
  Future<void> flipCamera() async {
    final track = _track(_room?.localParticipant);
    if (track is! lk.LocalVideoTrack) return;
    try {
      await track.setCameraPosition(
        _front ? lk.CameraPosition.back : lk.CameraPosition.front,
      );
      _front = !_front;
    } on Object {
      // Une seule caméra : on garde celle-ci.
    }
    _changes.ping();
  }

  @override
  Future<void> setMicrophone({required bool on}) async {
    _mic = on;
    await _room?.localParticipant?.setMicrophoneEnabled(on);
    _changes.ping();
  }

  @override
  Future<void> setSpeaker({required bool on}) async {
    _speaker = on;
    await lk.AudioManager.instance.setSpeakerOutputPreferred(on);
    _changes.ping();
  }

  lk.VideoTrack? _track(lk.Participant? participant) {
    if (participant == null) return null;
    for (final publication in participant.videoTrackPublications) {
      final track = publication.track;
      if (track is lk.VideoTrack && !publication.muted) return track;
    }
    return null;
  }

  @override
  Widget? remoteVideo() {
    final remote = _room?.remoteParticipants.values;
    final track = remote == null || remote.isEmpty
        ? null
        : _track(remote.first);
    return track == null
        ? null
        : lk.VideoTrackRenderer(track, fit: lk.VideoViewFit.cover);
  }

  @override
  Widget? localVideo() {
    final track = _track(_room?.localParticipant);
    return track == null
        ? null
        : lk.VideoTrackRenderer(
            track,
            fit: lk.VideoViewFit.cover,
            // Miroir pour la caméra avant seulement : l'arrière montre un
            // produit, il doit rester lisible.
            mirrorMode: _front
                ? lk.VideoViewMirrorMode.mirror
                : lk.VideoViewMirrorMode.off,
          );
  }

  @override
  Future<void> leave() async {
    final room = _room;
    _room = null;
    await _events?.dispose();
    _events = null;
    if (room != null) {
      await room.disconnect();
      await room.dispose();
    }
    _changes.ping();
  }
}

class _Changes extends ChangeNotifier {
  void ping() => notifyListeners();
}
