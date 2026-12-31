import 'dart:async';

import 'package:dym_chat/src/call_service.dart';
import 'package:dym_core/dym_core.dart';
import 'package:dym_models/dym_models.dart';
import 'package:dym_platform/dym_platform.dart';
import 'package:stacked/stacked.dart';

/// Appel en cours (specs 035 et 118) : sonnerie, décroché, fin. L'état vient
/// de la base (sondage court) ; le média passe par le fournisseur ; le
/// téléphone (tonalité, écran, service actif) par [CallDevice].
class CallViewModel extends BaseViewModel {
  new({
    required this.service,
    this.conversationId,
    this.kind = CallKind.audio,
    CallSession? session,
    this.autoAnswer = false,
    this.title = '',
    this.ongoingLabel = '',
    this.onClosed,
    this.pollEvery = const Duration(seconds: 2),
    this.closeAfter = const Duration(seconds: 3),
  }) : call = session;

  final CallService service;
  final String? conversationId;
  final CallKind kind;

  /// « Décrocher » touché dans la notification : l'appel est pris d'office.
  final bool autoAnswer;

  /// Notification affichée quand l'appel continue hors de l'app.
  final String title;
  final String ongoingLabel;

  /// Appelé un peu après la fin : l'écran se ferme seul.
  final void Function()? onClosed;
  final Duration pollEvery;
  final Duration closeAfter;

  /// Appels affichés en ce moment : une notification ne les rouvre pas.
  static final Set<String> open = {};

  CallSession? call;
  Failure? failure;
  bool joined = false;

  /// Pourquoi il n'y a pas de son (nul : tout va bien) ; l'appel reste ouvert.
  Failure? mediaFailure;
  bool get mediaFailed => mediaFailure != null;
  bool get microphoneDenied => mediaFailure is ForbiddenFailure;

  Timer? _poll;
  Timer? _clock;
  Timer? _closing;
  DateTime? _since;
  CallProvider? _media;
  bool _disposed = false;
  bool _ending = false;

  CallDevice get _device => service.device;

  /// Durée de la communication.
  Duration get elapsed =>
      _since == null ? Duration.zero : DateTime.now().difference(_since!);

  /// Fournisseur de l'appel (choisi par la base), `null` avant sa création.
  CallProvider? get media =>
      _media ?? (call == null ? null : service.providerFor(call!));

  bool get simulated => media?.simulated ?? false;
  bool get finished => call != null && !call!.active;
  bool get ongoing => call?.status == CallStatus.ongoing;
  bool get video => (call?.kind ?? kind) == CallKind.video;
  bool get microphoneOn => media?.microphoneOn ?? true;
  bool get speakerOn => media?.speakerOn ?? false;
  bool get cameraOn => media?.cameraOn ?? false;
  bool get cameraBlocked => media?.cameraBlocked ?? false;
  bool get reconnecting => media?.reconnecting ?? false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    if (call == null) {
      switch (await service.start(conversationId!, kind)) {
        case Ok(:final value):
          call = value;
        case Err(failure: final f):
          failure = f;
          _notify();
          return;
      }
    }
    // Écran quitté pendant la création : l'appel ne sonne pas dans le vide.
    if (_disposed) {
      unawaited(service.end(call!.id));
      return;
    }
    open.add(call!.id);
    unawaited(_device.window(open: true, video: video));
    _notify();
    if (autoAnswer && call!.status == CallStatus.ringing && !call!.outgoing) {
      await answer(accept: true);
    } else {
      await _onState();
    }
    if (_disposed || finished) return;
    _poll = Timer.periodic(pollEvery, (_) => unawaited(_tick()));
  }

  Future<void> _tick() async {
    final current = call;
    if (current == null || _ending) return;
    if (await service.state(current.id) case Ok(:final value)) {
      if (_disposed || _ending) return;
      call = value;
      await _onState();
    }
    _notify();
  }

  void _onMedia() {
    // L'autre personne n'est plus là : l'appel est fini pour les deux.
    if (ongoing && (_media?.peerLeft ?? false)) unawaited(hangUp());
    _notify();
  }

  Future<void> _onState() async {
    final current = call;
    if (current == null || _disposed) return;
    await _device.ringback(
      on: current.outgoing && current.status == CallStatus.ringing,
    );
    if (current.status == CallStatus.ongoing && !joined) {
      joined = true;
      _since = DateTime.now().subtract(
        Duration(seconds: current.durationS ?? 0),
      );
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _notify());
      unawaited(_device.stopRinging(current.id));
      final provider = service.providerFor(current);
      _media = provider..changes.addListener(_onMedia);
      final result = await provider.join(current.id, video: video);
      if (result case Err(:final failure)) mediaFailure = failure;
      if (_disposed || finished) {
        await provider.leave();
        return;
      }
      if (result is Ok) {
        await _device.keepAlive(
          title: title,
          body: ongoingLabel,
          video: video && !cameraBlocked,
        );
      }
    }
    if (!current.active) await _finish(current);
  }

  Future<void> _finish(CallSession current) async {
    if (_closing != null) return;
    _closing = Timer(closeAfter, () => onClosed?.call());
    _poll?.cancel();
    _clock?.cancel();
    unawaited(_device.stopRinging(current.id));
    await _device.release();
    if (joined) await _media?.leave();
    // Personne n'a répondu : clos en base, « Appel manqué » part aussitôt.
    if (current.outgoing && current.status == CallStatus.missed) {
      unawaited(service.end(current.id));
    }
  }

  Future<void> answer({required bool accept}) async {
    final current = call;
    if (current == null) return;
    unawaited(_device.stopRinging(current.id));
    switch (await service.answer(current.id, accept: accept)) {
      case Ok(:final value):
        call = value;
      case Err():
        // Raccroché entre-temps, ou pris sur un autre téléphone.
        if (await service.state(current.id) case Ok(:final value)) {
          call = value;
        }
    }
    await _onState();
    _notify();
  }

  Future<void> hangUp() async {
    final current = call;
    if (current == null || _ending || finished) return;
    _ending = true;
    if (await service.end(current.id) case Ok(:final value)) call = value;
    _ending = false;
    await _onState();
    _notify();
  }

  Future<void> toggleMicrophone() async =>
      await media?.setMicrophone(on: !microphoneOn);

  Future<void> toggleSpeaker() async => await media?.setSpeaker(on: !speakerOn);

  Future<void> toggleCamera() async => await media?.setCamera(on: !cameraOn);

  Future<void> flipCamera() async => await media?.flipCamera();

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _clock?.cancel();
    _closing?.cancel();
    _media?.changes.removeListener(_onMedia);
    if (call case final current?) {
      open.remove(current.id);
      unawaited(_device.release());
      if (joined && !finished) unawaited(_media?.leave());
      // Écran fermé sans raccrocher : l'appel ne reste pas ouvert.
      if (current.active && (joined || current.outgoing)) {
        unawaited(service.end(current.id));
      }
    }
    super.dispose();
  }
}
