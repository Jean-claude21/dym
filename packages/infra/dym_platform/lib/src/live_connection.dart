import 'dart:async';

import 'package:dym_core/dym_core.dart';
import 'package:dym_platform/src/presence_watcher.dart';
import 'package:neon_kit/neon_kit.dart';

/// Connexion temps réel pilotée par l'écoute et le cycle de vie (spec 067).
///
/// - ouverte tant qu'au moins un écran écoute [signals] ;
/// - fermée en arrière-plan (le push prend le relais), rouverte au retour ;
/// - fermée quand l'app est au repos ([AppPresence], spec 115) : la passerelle
///   lit la base chaque seconde pour chaque personne connectée ;
/// - aucune connexion sans écran qui écoute : rien ne reste ouvert pour rien.
class LiveConnection implements LiveFeed {
  new(this._client) {
    _controller = StreamController<LiveSignal>.broadcast(
      onListen: _sync,
      onCancel: _sync,
    );
  }

  final NeonLiveClient _client;
  late final StreamController<LiveSignal> _controller;
  StreamSubscription<LiveSignal>? _forward;
  StreamSubscription<bool>? _presence;

  @override
  Stream<LiveSignal> get signals => _controller.stream;

  /// Suit la présence de la personne (à appeler une fois l'app lancée).
  void attach() {
    watchPresence();
    _presence ??= AppPresence.instance.changes.listen((_) => _sync());
  }

  void _sync() {
    final wanted = AppPresence.instance.active && _controller.hasListener;
    if (wanted) {
      _forward ??= _client.signals.listen(_controller.add);
      _client.start();
    } else {
      unawaited(_client.stop());
    }
  }

  Future<void> dispose() async {
    await _presence?.cancel();
    await _forward?.cancel();
    await _client.stop();
    await _controller.close();
  }
}
