import 'dart:async';

import 'package:dym_platform/dym_platform.dart';

/// Envoie la position du livreur tant qu'une course est en cours (spec 121).
///
/// Vit avec le service et non avec un écran : ouvrir « Gains » ou une app de
/// cartes ne fait pas disparaître le livreur chez la cliente.
class RunTracker {
  new({
    required this._watch,
    required this._send,
    this._onCheck,
    this._now = DateTime.now,
  });

  /// Envoi régulier (spec 096) ; le premier point part tout de suite.
  static const sendEvery = Duration(seconds: 30);

  /// Relecture des courses : une course annulée arrête le suivi.
  static const checkEvery = Duration(minutes: 5);

  /// Nouvel essai quand le GPS est éteint ou s'arrête.
  static const retryAfter = Duration(seconds: 30);

  final Stream<GeoPoint> Function() _watch;

  /// Vrai si le serveur a reçu le point ; sinon le suivant est essayé.
  final Future<bool> Function(GeoPoint point) _send;
  final Future<void> Function()? _onCheck;
  final DateTime Function() _now;

  StreamSubscription<GeoPoint>? _points;
  Timer? _retry;
  DateTime? _sentAt;
  DateTime? _checkedAt;
  bool _sending = false;
  bool _active = false;

  bool get active => _active;

  void follow({required bool active}) {
    if (active == _active) return;
    _active = active;
    if (active) {
      _checkedAt = _now();
      _listen();
    } else {
      _retry?.cancel();
      _sentAt = null;
      unawaited(_points?.cancel());
      _points = null;
    }
  }

  void _listen() {
    _points = _watch().listen(
      (point) => unawaited(_onPoint(point)),
      onError: (Object _) => _later(),
      onDone: _later,
      cancelOnError: true,
    );
  }

  void _later() {
    _points = null;
    _retry?.cancel();
    if (!_active) return;
    _retry = Timer(retryAfter, _listen);
  }

  Future<void> _onPoint(GeoPoint point) async {
    final now = _now();
    final sent = _sentAt;
    if (_sending || (sent != null && now.difference(sent) < sendEvery)) return;
    _sending = true;
    try {
      if (await _send(point) && _active) _sentAt = now;
      final checked = _checkedAt;
      if (checked != null && now.difference(checked) >= checkEvery) {
        _checkedAt = now;
        await _onCheck?.call();
      }
    } finally {
      _sending = false;
    }
  }
}
